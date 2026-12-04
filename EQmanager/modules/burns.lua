--[[
  Burns - fire E3's burns, and edit what is in them.

  Fire: Quick / Long / Full (/quickburns /longburns /fullburns, passed to the
  group by E3), with "stop the burn after N seconds" (timeout=N), and "Which
  burns are on cooldown?" (/e3burnreport). Other burn names found in your inis'
  [Burn] sections get a button too: /e3burns <name> sent to the whole group
  (your own social does it with /bcga /e3burns <name>; EQmanager sends it over
  E3, DanNet or EQBC, whichever is in use, because EQBC is not loaded on every PC).

  Edit: pick a toon and one of its burns; every line of that burn is listed in
  the order E3 fires them, with what it is (from the toon's scan) and its
  level, reuse and duration where the game knows them.
    - Switch a line off or on (";" - lines are never deleted), move it up or
      down, change it, or add one from the toon's own clickies, discs and
      spells (items get /CastType|Item by themselves).
    - "Also add it to" puts the same line on the other toons that own it.
    - Checks follow your burn rules: no disc under level 65 (changeable),
      only the highest rank of a disc, the highest-level disc first, and
      CastType|Item on every item click.
  Saving keeps each file's BOM and CRLF, backs it up first (Backups\E3 inis),
  reads it back, and never touches protected lines (Turbo's, your own).
]]

local mq = require('mq')

local ui = { msg = '', toon = 1, burn = nil, docs = {}, addPick = 1, addText = '', copyTo = {}, files = nil, nextFiles = 0, info = {} }

local STANDARD = { 'Quick Burn', 'Long Burn', 'Full Burn' }
local FIRE = { ['quick burn'] = '/quickburns', ['long burn'] = '/longburns', ['full burn'] = '/fullburns' }

local function trim(s) return (tostring(s or ''):gsub('^%s+', ''):gsub('%s+$', '')) end
local function esc(s) return (tostring(s or ''):gsub('%%', '%%%%')) end

local libs = {}
local function lib(core, name)
    if libs[name] == nil then
        local f = loadfile(core.scriptDir .. '/lib/' .. name .. '.lua')
        local ok, m = false, nil
        if f then ok, m = pcall(f) end
        libs[name] = (ok and type(m) == 'table') and m or false
    end
    return libs[name] or nil
end

local function settings(cfg)
    if type(cfg.burns) ~= 'table' then cfg.burns = {} end
    local b = cfg.burns
    if type(b.useTimeout) ~= 'boolean' then b.useTimeout = false end
    b.timeout = tonumber(b.timeout) or 60
    b.minDiscLevel = tonumber(b.minDiscLevel) or 65
    return b
end

local function fire(core, b, base)
    local cmd = base
    if b.useTimeout and b.timeout > 0 then cmd = cmd .. ' timeout=' .. tostring(math.floor(b.timeout)) end
    core.runHere(cmd)
    ui.msg = 'Ran ' .. cmd .. ' at ' .. os.date('%H:%M:%S')
    core.log(ui.msg)
end

---------------------------------------------------------------------------
-- The toons' inis and scans
---------------------------------------------------------------------------
local function toonFiles(core)
    local now = os.time()
    if ui.files and now < ui.nextFiles then return ui.files end
    ui.nextFiles = now + 15
    local out = {}
    local dir = core.path('e3inis')
    local suffix = trim(core.iniSuffix())
    if dir then
        for _, f in ipairs(core.listDir(dir)) do
            local base = f:match('^(.+)%.[iI][nN][iI]$')
            if base and (suffix == '' or base:sub(-#suffix):lower() == suffix:lower()) then
                local toon = suffix ~= '' and base:sub(1, #base - #suffix) or base
                if not toon:find('[%s%(%)_]') then out[#out + 1] = { toon = toon, path = dir .. '/' .. f } end
            end
        end
    end
    table.sort(out, function(a, b) return a.toon:lower() < b.toon:lower() end)
    ui.files = out
    return out
end

local scans = {}
local function scanOf(core, toon)
    local path = core.dumpDir() .. '/Scans/' .. toon .. '.lua'
    local stamp = core.modTime(path)
    local c = scans[toon:lower()]
    if c and c.stamp == stamp then return c.data end
    local d = stamp and core.loadData(path) or nil
    scans[toon:lower()] = { stamp = stamp, data = type(d) == 'table' and d or nil }
    return scans[toon:lower()].data
end

-- what a name is for this toon: item / disc / spell, from its scan
local function kindOf(core, toon, name)
    local d = scanOf(core, toon)
    if not d then return nil end
    local n = trim(name):lower()
    for _, it in ipairs(d.items or {}) do if type(it) == 'table' and tostring(it.name):lower() == n then return 'item', it.effect end end
    for _, x in ipairs(d.discs or {}) do if tostring(x):lower() == n then return 'disc' end end
    for _, x in ipairs(d.book or {}) do if tostring(x):lower() == n then return 'spell' end end
    for _, g in ipairs(d.gems or {}) do if type(g) == 'table' and tostring(g.name):lower() == n then return 'spell' end end
    return nil
end

local function owners(core, name)
    local out = {}
    for _, f in ipairs(toonFiles(core)) do
        if kindOf(core, f.toon, name) then out[#out + 1] = f.toon end
    end
    return out
end

-- the game's own numbers where it has them (level, reuse, duration), cached
local function gameInfo(name, kind)
    local key = tostring(kind) .. '|' .. tostring(name):lower()
    if ui.info[key] then return ui.info[key] end
    local info = {}
    pcall(function()
        local spellName = name
        if kind == 'item' then
            local it = mq.TLO.FindItem('=' .. name)
            local sp = it.Clicky.Spell.Name()
            if sp and sp ~= '' then spellName = sp end
            local rt = tonumber(it.Clicky.RecastTime() or 0)
            if rt and rt > 0 then info.reuse = rt end
        end
        local s = mq.TLO.Spell(spellName)
        local lvl = tonumber(s.Level() or 0)
        if lvl and lvl > 0 then info.level = lvl end
        local rec = tonumber(s.RecastTime() or 0)
        if not info.reuse and rec and rec > 0 then info.reuse = rec end
        local dur = tonumber(s.Duration.TotalSeconds() or 0)
        if dur and dur > 0 then info.duration = dur end
    end)
    if not info.level then
        pcall(function()
            local aa = mq.TLO.Me.AltAbility(name)
            if aa.ID() then
                info.aa = true
                local r = tonumber(aa.ReuseTime() or 0)
                if r and r > 0 then info.reuse = r end
            end
        end)
    end
    ui.info[key] = info
    return info
end

local function fmtTime(sec)
    sec = tonumber(sec) or 0
    if sec >= 3600 then return string.format('%.1fh', sec / 3600) end
    if sec >= 60 then
        local m, s = math.floor(sec / 60), math.floor(sec % 60)
        return s > 0 and string.format('%dm %ds', m, s) or string.format('%dm', m)
    end
    return string.format('%ds', math.floor(sec))
end

local function abilityOf(I, value)
    local n = I and I.abilityName and I.abilityName(value)
    if not n or trim(n) == '' then n = tostring(value):match('^([^/]*)') or value end
    return trim(n)
end

-- "Frenzied Resolve Discipline Rk. II" and "... Discipline" are ranks of one thing
local function baseName(n)
    n = trim(n):gsub('%s+Rk%.%s*[IVX]+$', ''):gsub('%s+[IVX]+$', '')
    return n:lower()
end

---------------------------------------------------------------------------
-- Opening, protecting and saving an ini
---------------------------------------------------------------------------
local function openDoc(core, I, entry)
    local text = core.readFile(entry.path)
    if not text then return { err = 'Could not read ' .. core.winPath(entry.path), entry = entry } end
    return { doc = I.parse(text), stamp = core.modTime(entry.path), entry = entry, err = '' }
end

local function protector(core)
    local TP = lib(core, 'toolprofiles')
    local rules = (core.personal and type(core.personal.protectedLines) == 'table') and core.personal.protectedLines or {}
    return function(entry, secName, ln)
        if TP then
            local why = TP.owner(secName, trim(ln.key), ln.value)
            if why then return why end
        end
        local raw = (tostring(ln.key) .. '=' .. tostring(ln.value)):lower()
        for _, r in ipairs(rules) do
            local who = r.file and tostring(r.file):lower()
            if (not who) or entry.toon:lower() == who or entry.path:lower():find(who, 1, true) then
                if r.key and trim(ln.key):lower() == tostring(r.key):lower() then return r.why or 'protected' end
                if r.match and raw:find(tostring(r.match):lower(), 1, true) then return r.why or 'protected' end
            end
        end
        return nil
    end
end

local function saveDoc(core, I, D, force)
    local now = core.modTime(D.entry.path)
    if not force and D.stamp and now and now ~= D.stamp then D.ask = true; return false end
    local text = I.serialize(D.doc)
    local ok, info = core.safeWrite(D.entry.path, text, 'E3 inis')
    if not ok then D.err = tostring(info); return false end
    local back = core.readFile(D.entry.path)
    if back ~= text then D.err = 'Saved, but reading it back did not match - check the file.'; return false end
    D.doc.undo, D.doc.dirty = {}, false
    D.stamp, D.ask, D.err = core.modTime(D.entry.path), false, ''
    return true
end

local function burnSection(I, doc)
    local sec = I.find(doc, 'Burn')
    if sec then return sec end
    I.snapshot(doc)
    local last = doc.lines[#doc.lines]
    if last and last.term == '' then last.term = doc.eol end
    doc.nextId = (doc.nextId or 0) + 1
    doc.lines[#doc.lines + 1] = { kind = 'section', name = 'Burn', raw = '[Burn]', term = doc.eol, id = doc.nextId }
    return I.find(doc, 'Burn')
end

-- the burn names in a toon's [Burn] (the three standard ones always)
local function burnNames(I, doc)
    local names, seen = {}, {}
    for _, n in ipairs(STANDARD) do names[#names + 1] = n; seen[n:lower()] = true end
    local sec = I.find(doc, 'Burn')
    if sec then
        for _, i in ipairs(I.entries(doc, sec)) do
            local k = trim(doc.lines[i].key)
            if k ~= '' and not seen[k:lower()] then seen[k:lower()] = true; names[#names + 1] = k end
        end
    end
    return names
end

-- add a line to a burn: after that burn's last line, or at the end of [Burn]
local function addLine(I, doc, burn, value)
    local sec = burnSection(I, doc)
    local after, lastOfBurn = sec.first, nil
    for _, i in ipairs(I.entries(doc, sec)) do
        after = i
        if trim(doc.lines[i].key):lower() == burn:lower() then lastOfBurn = i end
    end
    I.insertAfter(doc, lastOfBurn or after, burn, value, true)
end

---------------------------------------------------------------------------
-- Checks: your burn rules
---------------------------------------------------------------------------
local function checks(core, I, b, toon, lines)
    local out = {}
    local seenBase, lastDiscLevel = {}, nil
    for _, x in ipairs(lines) do
        local ln = x.ln
        if ln.on then
            local name = abilityOf(I, ln.value)
            local kind = kindOf(core, toon, name)
            local info = gameInfo(name, kind)
            local w = {}
            if kind == 'disc' and info.level and info.level < b.minDiscLevel then
                w[#w + 1] = string.format('a level %d disc - your rule is none under %d in burns', info.level, b.minDiscLevel)
            end
            local base = baseName(name)
            if seenBase[base] then w[#w + 1] = 'another rank of ' .. seenBase[base] .. ' is in this burn - keep only the highest' end
            seenBase[base] = seenBase[base] or name
            if kind == 'disc' and info.level then
                if lastDiscLevel and info.level > lastDiscLevel then w[#w + 1] = 'higher level than the disc above it - your rule is highest first' end
                lastDiscLevel = info.level
            end
            if kind == 'item' and not tostring(ln.value):lower():find('casttype|item', 1, true) then
                w[#w + 1] = 'an item without /CastType|Item - your rule keeps it on every item click'
            end
            if not kind and scanOf(core, toon) and not info.aa then w[#w + 1] = 'not in ' .. toon .. '\'s scan - an AA, or something it does not own?' end
            out[x.i] = w
        end
    end
    return out
end

---------------------------------------------------------------------------
-- Drawing
---------------------------------------------------------------------------
local function drawFire(cfg, core, b, names)
    if ImGui.Button(core.withIcon('FA_BOLT', 'Quick burn') .. '##burn_q', 150, 42) then fire(core, b, '/quickburns') end
    if ImGui.IsItemHovered() then ImGui.SetTooltip('Runs every Quick Burn line (/quickburns).') end
    ImGui.SameLine()
    if ImGui.Button(core.withIcon('FA_FIRE', 'Long burn') .. '##burn_l', 150, 42) then fire(core, b, '/longburns') end
    if ImGui.IsItemHovered() then ImGui.SetTooltip('Runs every Long Burn line (/longburns).') end
    ImGui.SameLine()
    if ImGui.Button(core.withIcon('FA_ROCKET', 'Full burn') .. '##burn_f', 150, 42) then fire(core, b, '/fullburns') end
    if ImGui.IsItemHovered() then ImGui.SetTooltip('Runs every Full Burn line (/fullburns).') end
    local extra = 0
    for _, n in ipairs(names or {}) do
        if not FIRE[n:lower()] then
            if extra % 4 ~= 0 then ImGui.SameLine() end
            extra = extra + 1
            -- /e3burns runs on the toon that types it, so it goes to the group (like your social: /bcga /e3burns <name>),
            -- over E3, DanNet or EQBC, whichever EQmanager is using (EQBC is not loaded on every PC)
            local tmpl = trim(b.namedCmd ~= nil and b.namedCmd or '/e3burns %s')
            local cmd = tmpl:find('%%s') and tmpl:gsub('%%s', (n:gsub('%%', '%%%%'))) or (tmpl .. ' ' .. n)
            if b.toGroup ~= false then cmd = core.groupText(cmd) end
            if ImGui.Button(esc(n) .. '##burn_x' .. extra, 150, 30) then core.runHere(cmd); ui.msg = 'Ran ' .. cmd .. ' at ' .. os.date('%H:%M:%S'); core.log(ui.msg) end
            if ImGui.IsItemHovered() then ImGui.SetTooltip(esc(cmd .. ' - fires that burn on every toon in your group (you included).')) end
        end
    end
    if extra > 0 then
        ImGui.SetNextItemWidth(200)
        local nc = ImGui.InputText('Command for your own burns (%s = its name)##burn_namedcmd', b.namedCmd ~= nil and b.namedCmd or '/e3burns %s')
        if type(nc) == 'string' and nc ~= (b.namedCmd or '/e3burns %s') then b.namedCmd = nc; core.markDirty() end
        if ImGui.IsItemHovered() then ImGui.SetTooltip(esc('If E3 wants the name in quotes, make it: /e3burns "%s"')) end
        ImGui.SameLine()
        local tg = ImGui.Checkbox('to the whole group##burn_togroup', b.toGroup ~= false)
        if type(tg) == 'boolean' and tg ~= (b.toGroup ~= false) then b.toGroup = tg; core.markDirty() end
        if ImGui.IsItemHovered() then ImGui.SetTooltip(esc('Sent with ' .. core.groupText('...') .. ' so every toon in the group fires it (your social does /bcga /e3burns <name>).')) end
    end
    local v = ImGui.Checkbox('Stop the burn after##burn_usetimeout', b.useTimeout)
    if type(v) == 'boolean' and v ~= b.useTimeout then b.useTimeout = v; core.markDirty() end
    ImGui.SameLine()
    ImGui.SetNextItemWidth(110)
    local t = ImGui.InputInt('seconds##burn_secs', math.floor(b.timeout))
    if type(t) == 'number' and t ~= math.floor(b.timeout) then b.timeout = math.max(5, math.min(600, t)); core.markDirty() end
    ImGui.SameLine()
    if ImGui.SmallButton('Which burns are on cooldown?##burn_report') then
        core.runHere('/e3burnreport')
        ui.msg = 'Asked E3 for the burn report - it shows in your chat window.'
    end
end

local function drawEditor(cfg, core, b)
    local I = lib(core, 'inifile')
    if not I then ImGui.TextColored(0.96, 0.46, 0.46, 1, 'lib/inifile.lua is missing.'); return end
    local files = toonFiles(core)
    if #files == 0 then ImGui.TextDisabled('No toon inis found (E3 inis tab, or Setup).'); return end
    local names = {}
    for i, f in ipairs(files) do names[i] = f.toon end
    if not ui.toonPicked then
        for i, f in ipairs(files) do if f.toon:lower() == core.me():lower() then ui.toon = i end end
        ui.toonPicked = true
    end
    if ui.toon > #files then ui.toon = 1 end
    ImGui.SetNextItemWidth(150)
    local nt = ImGui.Combo('Toon##burn_toon', ui.toon, names, #names)
    if type(nt) == 'number' and files[nt] then ui.toon = nt end
    local entry = files[ui.toon]
    local D = ui.docs[entry.path]
    if not D then D = openDoc(core, I, entry); ui.docs[entry.path] = D end
    if not D.doc then ImGui.TextColored(0.96, 0.46, 0.46, 1, esc(D.err)); return end
    local doc = D.doc

    -- which burn
    local bnames = burnNames(I, doc)
    if not ui.burn then ui.burn = bnames[1] end
    for i, n in ipairs(bnames) do
        ImGui.SameLine()
        local on = ui.burn:lower() == n:lower()
        local pushed = 0
        if on and ImGuiCol and pcall(ImGui.PushStyleColor, ImGuiCol.Button, 0.85, 0.62, 0.20, 0.95) then pushed = 1 end
        if ImGui.SmallButton(esc(n) .. '##burn_pick' .. i) then ui.burn = n end
        if pushed > 0 then pcall(ImGui.PopStyleColor, pushed) end
    end

    -- save bar
    if doc.dirty then ImGui.TextColored(0.96, 0.78, 0.35, 1, 'Unsaved changes') else ImGui.TextDisabled('No unsaved changes.') end
    ImGui.SameLine()
    if ImGui.SmallButton('Save##burn_save') then
        if saveDoc(core, I, D) then ui.msg = 'Saved ' .. entry.toon .. '\'s burns (the copy from before is in Backups\\E3 inis).' end
    end
    ImGui.SameLine()
    if ImGui.SmallButton('Save and reload E3 on ' .. entry.toon .. '##burn_savere') then
        if saveDoc(core, I, D) then core.sendTo(entry.toon, '/e3reload'); ui.msg = 'Saved and reloaded E3 on ' .. entry.toon .. '.' end
    end
    ImGui.SameLine()
    if ImGui.SmallButton('Undo##burn_undo') then I.undo(doc) end
    ImGui.SameLine()
    if ImGui.SmallButton('Discard##burn_discard') then ui.docs[entry.path] = nil; return end
    if D.ask then
        ImGui.TextColored(0.96, 0.78, 0.35, 1, 'This file changed on disk after you opened it.')
        if ImGui.SmallButton('Save mine over it##burn_force') then saveDoc(core, I, D, true) end
        ImGui.SameLine()
        if ImGui.SmallButton('Load the new one##burn_reload') then ui.docs[entry.path] = nil; return end
    end
    if D.err ~= '' then ImGui.TextColored(0.96, 0.46, 0.46, 1, esc(D.err)) end

    -- the lines of this burn, in firing order
    local sec = I.find(doc, 'Burn')
    local lines = {}
    if sec then
        for _, i in ipairs(I.entries(doc, sec)) do
            if trim(doc.lines[i].key):lower() == ui.burn:lower() then lines[#lines + 1] = { i = i, ln = doc.lines[i] } end
        end
    end
    local protect = protector(core)
    local warn = checks(core, I, b, entry.toon, lines)
    ImGui.TextColored(0.52, 0.86, 0.62, 1, esc(string.format('%s - %s: %d line%s, fired top to bottom', entry.toon, ui.burn, #lines, #lines == 1 and '' or 's')))
    if #lines == 0 then ImGui.TextDisabled('Nothing in this burn yet - add a line below.') end
    local moveFrom, moveTo = nil, nil
    for n, x in ipairs(lines) do
        local ln = x.ln
        ImGui.PushID('bl' .. ln.id)
        local okL, errL = pcall(function()
            local why = protect(entry, 'Burn', ln)
            if why then
                ImGui.TextDisabled(esc((ln.on and '' or ';') .. ln.key .. '=' .. ln.value .. '   (left alone: ' .. why .. ')'))
                return
            end
            local v = ImGui.Checkbox('##on', ln.on)
            if type(v) == 'boolean' and v ~= ln.on then
                local idx = I.indexOf(doc, ln.id)
                if idx then I.toggle(doc, idx) end
            end
            if ImGui.IsItemHovered() then ImGui.SetTooltip('Ticked: E3 fires it. Unticked: switched off with ; (never deleted).') end
            ImGui.SameLine()
            if ImGui.SmallButton('^') and n > 1 then moveFrom, moveTo = x.i, lines[n - 1].i end
            ImGui.SameLine()
            if ImGui.SmallButton('v') and n < #lines then moveFrom, moveTo = x.i, lines[n + 1].i end
            ImGui.SameLine()
            ImGui.SetNextItemWidth(300)
            local nv = ImGui.InputText('##val', ln.value)
            if type(nv) == 'string' and nv ~= ln.value then
                local idx = I.indexOf(doc, ln.id)
                if idx then I.setValue(doc, idx, nv, os.time()) end
            end
            local name = abilityOf(I, ln.value)
            local kind, effect = kindOf(core, entry.toon, name)
            local info = gameInfo(name, kind)
            local bits = { kind or (info.aa and 'AA') or '?' }
            if info.level then bits[#bits + 1] = 'level ' .. info.level end
            if info.reuse then bits[#bits + 1] = 'reuse ' .. fmtTime(info.reuse) end
            if info.duration then bits[#bits + 1] = 'lasts ' .. fmtTime(info.duration) end
            ImGui.SameLine()
            ImGui.TextDisabled(esc(table.concat(bits, ', ')))
            if ImGui.IsItemHovered() then
                ImGui.SetTooltip(esc(name .. (effect and ('  - ' .. effect) or '') ..
                    '\nLevel, reuse and duration come from the game on this toon, where it knows them.'))
            end
            for _, w in ipairs(warn[x.i] or {}) do
                ImGui.TextColored(0.96, 0.70, 0.36, 1, esc('      ' .. core.withIcon('FA_EXCLAMATION_TRIANGLE', w)))
            end
        end)
        if not okL then ImGui.TextColored(0.96, 0.46, 0.46, 1, esc(tostring(errL))) end
        ImGui.PopID()
    end
    if moveFrom then I.moveTo(doc, moveFrom, moveTo) end

    -- add a line: from the toon's own clickies, discs and spells, or typed
    ImGui.Separator()
    local d = scanOf(core, entry.toon)
    local picks, pickKinds = { '(pick one, or type in the box)' }, { false }
    if d then
        for _, it in ipairs(d.items or {}) do if type(it) == 'table' then picks[#picks + 1] = tostring(it.name); pickKinds[#picks] = 'item' end end
        for _, x in ipairs(d.discs or {}) do picks[#picks + 1] = tostring(x); pickKinds[#picks] = 'disc' end
        for _, g in ipairs(d.gems or {}) do if type(g) == 'table' then picks[#picks + 1] = tostring(g.name); pickKinds[#picks] = 'spell' end end
    end
    if ui.addPick > #picks then ui.addPick = 1 end
    ImGui.SetNextItemWidth(260)
    local np = ImGui.Combo('##burn_addpick', ui.addPick, picks, #picks)
    if type(np) == 'number' and picks[np] then
        if np ~= ui.addPick and np > 1 then ui.addText = picks[np] .. (pickKinds[np] == 'item' and '/CastType|Item' or '') end
        ui.addPick = np
    end
    if ImGui.IsItemHovered() then
        ImGui.SetTooltip(esc(d and (entry.toon .. '\'s clickies, discs and memorized spells, from its scan.') or ('Scan ' .. entry.toon .. ' (Play > Database) to pick from its own things.')))
    end
    ImGui.SameLine()
    ImGui.SetNextItemWidth(260)
    ui.addText = ImGui.InputText('##burn_addtext', ui.addText) or ui.addText
    ImGui.SameLine()
    if ImGui.SmallButton(core.withIcon('FA_PLUS', 'Add to ' .. ui.burn) .. '##burn_add') and trim(ui.addText) ~= '' then
        addLine(I, doc, ui.burn, trim(ui.addText))
        ui.msg = 'Added to ' .. entry.toon .. '\'s ' .. ui.burn .. ' - press Save.'
        ui.lastAdded, ui.lastBurn, ui.lastToon = trim(ui.addText), ui.burn, entry.toon
        ui.addText, ui.addPick = '', 1
    end

    -- the same line on the other toons that own it
    if ui.lastAdded and ui.lastToon == entry.toon then
        local name = abilityOf(I, ui.lastAdded)
        local others = {}
        for _, t in ipairs(owners(core, name)) do if t:lower() ~= entry.toon:lower() then others[#others + 1] = t end end
        if #others > 0 then
            ImGui.Text(esc('Also add "' .. name .. '" to ' .. ui.lastBurn .. ' on:'))
            for i, t in ipairs(others) do
                ImGui.SameLine()
                local v = ImGui.Checkbox(t .. '##burn_cp' .. i, ui.copyTo[t] == true)
                if type(v) == 'boolean' then ui.copyTo[t] = v or nil end
            end
            ImGui.SameLine()
            if ImGui.SmallButton('Add and save on them##burn_cpdo') then
                local done = {}
                for _, f in ipairs(files) do
                    if ui.copyTo[f.toon] then
                        local O = openDoc(core, I, f)
                        if O.doc then
                            addLine(I, O.doc, ui.lastBurn, ui.lastAdded)
                            if saveDoc(core, I, O, true) then done[#done + 1] = f.toon end
                        end
                        ui.docs[f.path] = nil
                    end
                end
                ui.msg = #done > 0 and ('Added and saved on ' .. table.concat(done, ', ') .. ' (each backed up first).') or 'Nothing saved.'
                ui.copyTo, ui.lastAdded = {}, nil
            end
        end
    end

    -- the rules the checks follow
    ImGui.Separator()
    ImGui.SetNextItemWidth(110)
    local ml = ImGui.InputInt('Lowest disc level a burn may hold##burn_minlvl', b.minDiscLevel)
    if type(ml) == 'number' and ml ~= b.minDiscLevel then b.minDiscLevel = math.max(1, ml); core.markDirty() end
    ImGui.TextWrapped('Your burn rules: no disc under that level; only the highest rank of a disc; the highest-level disc fires first and the rest follow in order; nothing in a burn fires once the fight stops. The warnings above follow them.')
end

local function draw(ctx)
    local cfg, core = ctx.cfg, ctx.core
    local b = settings(cfg)
    core.popoutButton('burns', 'burns', 'Burns')
    ImGui.SameLine()
    ImGui.TextWrapped('These run on this toon and E3 passes them to your group. Burn lines in your inis only fire in combat, and nothing in a burn fires after the fight ends.')
    ImGui.Separator()
    -- every burn name any toon uses gets a fire button
    local I = lib(core, 'inifile')
    local names, seen = {}, {}
    if I then
        ui.allNamesAt = ui.allNamesAt or 0
        if os.time() - ui.allNamesAt >= 15 or not ui.allNames then
            ui.allNamesAt = os.time()
            for _, f in ipairs(toonFiles(core)) do
                local D = ui.docs[f.path]
                local doc = D and D.doc
                if not doc then
                    local text = core.readFile(f.path)
                    doc = text and I.parse(text)
                end
                if doc then
                    for _, n in ipairs(burnNames(I, doc)) do
                        if not seen[n:lower()] then seen[n:lower()] = true; names[#names + 1] = n end
                    end
                end
            end
            ui.allNames = names
        end
    end
    drawFire(cfg, core, b, ui.allNames or STANDARD)
    if ui.msg ~= '' then ImGui.TextColored(0.52, 0.86, 0.62, 1, esc(ui.msg)) end
    ImGui.Separator()
    local open = (ImGuiTreeNodeFlags and ImGuiTreeNodeFlags.DefaultOpen) or 0
    if ImGui.CollapsingHeader(core.withIcon('FA_PENCIL', 'Edit the burns') .. '###burn_edit', open) then
        local ok, err = pcall(drawEditor, cfg, core, b)
        if not ok then ImGui.TextColored(0.96, 0.46, 0.46, 1, esc(tostring(err))) end
    end
end

local function drawPopout(ctx)
    local cfg, core = ctx.cfg, ctx.core
    local b = settings(cfg)
    if ImGui.Button('Quick##pop_q', 70, 30) then fire(core, b, '/quickburns') end
    ImGui.SameLine()
    if ImGui.Button('Long##pop_l', 70, 30) then fire(core, b, '/longburns') end
    ImGui.SameLine()
    if ImGui.Button('Full##pop_f', 70, 30) then fire(core, b, '/fullburns') end
    if b.useTimeout then ImGui.TextDisabled(esc('stops after ' .. tostring(math.floor(b.timeout)) .. ' s')) end
end

return {
    id = 'burns',
    label = 'Burns',
    group = 'Play',
    order = 20,
    version = '1.10',
    draw = draw,
    drawPopout = drawPopout,
}
