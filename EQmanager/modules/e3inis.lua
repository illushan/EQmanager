--[[
  E3 inis - an editor for every toon's E3 ini (and E3's general files),
  built to go with E3's own /e3config:
    - sections down the left, the chosen section's lines on the right;
    - every section and setting explained (E3Next wiki), with its default, the
      values it takes as buttons, and what goes wrong if it is wrong;
    - click a line's name to open the line helper: the spell/item/AA/disc and
      each /Tag|value explained, what goes wrong if each is wrong, warnings, the toon's own spells, discs and
      clickies as suggestions (from its scan), and buttons to add or remove tags;
    - "Check this ini" lists anything that looks wrong: tags E3 does not list
      for that section, /Ifs names that do not exist, gems past the toon's gem
      count, CastType|Item on a spell, names the toon does not own;
    - add settings and sections from E3's own list.
  Saving follows the ini rules: the file stays exactly as it is except the
  lines changed (BOM and Windows line endings too), lines are switched off
  with ';' and never deleted, the old file is backed up to
  <dump folder>\Backups\E3 inis first, and a file changed on disk since you
  opened it is never saved over without asking. Protected lines (personal
  file, protectedLines) are shown but locked.
]]

local st = {
    files = {}, nextList = 0, sel = 1, docs = {}, secSel = {}, lineSel = {}, checks = {},
    search = '', showOff = true, showNotes = false,
    addKeyIdx = 1, addKeyValue = '', addSecIdx = 1, tagIdx = 1, tagValue = '', nameFilter = nil,
    scans = {}, msg = '',
}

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

---------------------------------------------------------------------------
-- Files
---------------------------------------------------------------------------
local function listFiles(cfg, core)
    local out, others = {}, {}
    local suffix = trim(cfg.iniSuffix)
    local dir = core.path('e3inis')
    if dir then
        for _, f in ipairs(core.listDir(dir)) do
            if f:lower():match('%.ini$') then
                local base = (f:gsub('%.[iI][nN][iI]$', ''))
                if suffix ~= '' and #base > #suffix and base:sub(-#suffix):lower() == suffix:lower() and not base:sub(1, #base - #suffix):find('[%s%(%)_]') then
                    local toon = base:sub(1, #base - #suffix)
                    out[#out + 1] = { label = toon, file = f, path = dir .. '/' .. f, toon = toon, kind = 'toon' }
                elseif suffix == '' then
                    out[#out + 1] = { label = base, file = f, path = dir .. '/' .. f, toon = base, kind = 'toon' }
                else
                    -- not <Name><suffix>.ini: a copy ("Hero_MyServer (2).ini") or another file (..._UI.ini).
                    -- E3 only reads <Name><suffix>.ini, so these are listed apart and never reloaded.
                    local why = base:find('%(%d+%)') and 'a copy - E3 does not read it' or 'not a toon\'s own ini'
                    others[#others + 1] = { label = base .. '  (' .. why .. ')', file = f, path = dir .. '/' .. f, kind = 'other' }
                end
            end
        end
    end
    local gdir = core.path('e3general')
    if gdir then
        for _, f in ipairs(core.listDir(gdir)) do
            if f:lower():match('%.ini$') then
                out[#out + 1] = { label = (f:gsub('%.[iI][nN][iI]$', '')) .. '  (E3 general)', file = f, path = gdir .. '/' .. f, kind = 'general' }
            end
        end
    end
    for _, e in ipairs(others) do out[#out + 1] = e end   -- copies and other files last
    return out
end

local function openDoc(core, entry)
    local I = lib(core, 'inifile')
    local D = { entry = entry, msg = '', err = '' }
    if not I then D.err = 'lib/inifile.lua is missing.'; return D end
    local text = core.readFile(entry.path)
    if not text then D.err = 'Could not read ' .. core.winPath(entry.path); return D end
    D.doc = I.parse(text)
    D.loadedTime = core.modTime(entry.path)
    return D
end

local function changes(D)
    if not (D and D.doc and D.doc.dirty) then return 0 end
    return math.max(1, (D.doc.undo and #D.doc.undo) or 0)
end

local function saveDoc(core, D, force)
    local I = lib(core, 'inifile')
    local now = core.modTime(D.entry.path)
    if not force and D.loadedTime and now and now ~= D.loadedTime then
        D.askOverwrite = true
        return false
    end
    local ok, info = core.safeWrite(D.entry.path, I.serialize(D.doc), 'E3 inis')
    if not ok then D.err = tostring(info); return false end
    D.doc.undo, D.doc.dirty, D.doc.dirtyBase = {}, false, false
    D.loadedTime = core.modTime(D.entry.path)
    D.askOverwrite, D.err = false, ''
    D.msg = 'Saved at ' .. os.date('%H:%M:%S') .. (info and ('. The copy from before is in ' .. core.winPath(info)) or '.')
    core.log('Saved ' .. core.winPath(D.entry.path))
    return true
end

---------------------------------------------------------------------------
-- What the toon owns (from its scan) and the names its ini can refer to
---------------------------------------------------------------------------
local function toonData(core, toon)
    if not toon then return nil end
    local key = toon:lower()
    local c = st.scans[key]
    local now = os.time()
    if c and now < c.next then return c.data end
    local path = core.dumpDir() .. '/Scans/' .. toon .. '.lua'
    local raw = core.loadData(path)
    local data = nil
    if type(raw) == 'table' then
        data = { spells = {}, items = {}, discs = {}, gems = {}, numGems = tonumber(raw.numGems) or 0, hasBook = type(raw.book) == 'table' and #raw.book > 0, names = {} }
        local function add(set, n)
            n = trim(n)
            if n ~= '' then
                set[n:lower()] = n
                data.names[#data.names + 1] = n
            end
        end
        for _, n in ipairs(raw.book or {}) do add(data.spells, n) end
        for _, g in ipairs(raw.gems or {}) do if type(g) == 'table' then add(data.spells, g.name) end end
        for _, d in ipairs(raw.discs or {}) do add(data.discs, d) end
        for _, it in ipairs(raw.items or {}) do if type(it) == 'table' then add(data.items, it.name) end end
        table.sort(data.names, function(a, b) return a:lower() < b:lower() end)
        -- the gem each spell is memorized in, and the full scan detail (for the line helper's plain sentence
        -- about what a spell, AA, disc or item is: lib/e3suggest.lua)
        for _, g in ipairs(raw.gems or {}) do
            if type(g) == 'table' and g.name and tonumber(g.gem) then data.gems[trim(g.name):lower()] = tonumber(g.gem) end
        end
        local SG = lib(core, 'e3suggest')
        if SG then data.sgT = SG.toonOf(raw) end
    end
    st.scans[key] = { data = data, next = now + 10 }
    return data
end

local function sectionNames(I, doc, wanted)
    local out = {}
    local sec = I.find(doc, wanted)
    if not sec then return out end
    for _, i in ipairs(I.entries(doc, sec)) do
        local ln = doc.lines[i]
        if ln.on then out[trim(ln.key):lower()] = trim(ln.key) end
    end
    return out
end

local globalIfs = { at = -1, names = {} }
local function ifsNames(core, I, doc)
    local names = sectionNames(I, doc, 'Ifs')
    -- the global Ifs file is read at most every 5 seconds (this runs while drawing)
    if os.time() - globalIfs.at < 5 then
        for k, v in pairs(globalIfs.names) do names[k] = v end
        return names
    end
    globalIfs.at, globalIfs.names = os.time(), {}
    local gdir = core.path('e3general')
    if gdir then
        for _, f in ipairs(core.listDir(gdir)) do
            if f:lower():find('ifs', 1, true) and f:lower():match('%.ini$') then
                local text = core.readFile(gdir .. '/' .. f)
                if text then
                    for line in (text .. '\n'):gmatch('([^\n]*)\n') do
                        local k = line:gsub('\r', ''):match('^([^;%[=][^=]*)=')
                        if k then
                            names[trim(k):lower()] = trim(k)
                            globalIfs.names[trim(k):lower()] = trim(k)
                        end
                    end
                end
            end
        end
    end
    return names
end

-- Lines EQmanager leaves alone: the lines tools like Turbo write themselves (lib/toolprofiles.lua,
-- read from each tool's own code), and your own rules (personal file, protectedLines).
local profilesLib = nil
local function protector(core, entry)
    if profilesLib == nil then
        local f = loadfile(core.scriptDir .. '/lib/toolprofiles.lua')
        local ok, m = false, nil
        if f then ok, m = pcall(f) end
        profilesLib = (ok and type(m) == 'table') and m or false
    end
    local TP = profilesLib or nil
    local rules = core.personal and core.personal.protectedLines
    if type(rules) ~= 'table' then rules = {} end
    return function(ln, secName)
        if TP and secName then
            local why = TP.owner(secName, trim(ln.key), ln.value)
            if why then return why end
        end
        local raw = (tostring(ln.key) .. '=' .. tostring(ln.value)):lower()
        for _, r in ipairs(rules) do
            if type(r) == 'table' then
                local who = r.file and tostring(r.file):lower()
                local fileOk = (not who) or (entry.toon and entry.toon:lower() == who) or entry.file:lower():find(who, 1, true)
                if fileOk then
                    if r.key and trim(ln.key):lower() == tostring(r.key):lower() then return r.why or 'protected' end
                    if r.match and raw:find(tostring(r.match):lower(), 1, true) then return r.why or 'protected' end
                end
            end
        end
        return nil
    end
end

---------------------------------------------------------------------------
-- Checking a line, and the whole ini
---------------------------------------------------------------------------
local function owned(data, name)
    local n = trim(name):lower()
    return data.spells[n] or data.items[n] or data.discs[n]
end

local function checkLine(core, K, D, secName, ln, data, ifs, events)
    local out = {}
    local sec = K.section(secName)
    local function add(level, text) out[#out + 1] = { level = level, text = text } end
    if sec and not K.key(secName, ln.key) and #(sec.keys or {}) > 0 then
        add('info', '"' .. trim(ln.key) .. '" is not on E3\'s list for [' .. secName .. '] (it may still be fine).')
    end
    if not (sec and sec.spell) then return out end
    local p = K.parseLine(ln.value)
    if p.name == '' then return out end
    for _, t in ipairs(p.tags) do
        local tk = K.tag(t.k)
        if not tk then
            add('warn', '/' .. t.k .. ' is not a tag E3 knows.')
        else
            local _, tinfo = K.tag(tk)
            if sec.tags and not (tinfo and tinfo.anywhere) then
                local listed = false
                for _, x in ipairs(sec.tags) do if x == tk then listed = true end end
                if not listed then add('info', '/' .. tk .. ' is not on E3\'s list for [' .. secName .. '].') end
            end
            local v = trim(t.v)
            -- Ifs|A,B,C names several Ifs (all must be true): check each one
            if tk == 'Ifs' and v ~= '' then
                for one in v:gmatch('[^,]+') do
                    local name = trim(one)
                    if name ~= '' and not ifs[name:lower()] then add('warn', 'No If named "' .. name .. '" in [Ifs] or the global Ifs file.') end
                end
            end
            if (tk == 'BeforeEvent' or tk == 'AfterEvent') and v ~= '' and not events[v:lower()] then add('warn', 'No event named "' .. v .. '" in [Events].') end
            if tk == 'Gem' then
                local g = tonumber(v)
                if not g then add('warn', 'Gem| needs a number.')
                elseif data and data.numGems > 0 and g > data.numGems then add('warn', string.format('Gem %d, but %s has %d gems.', g, D.entry.toon or 'this toon', data.numGems)) end
            end
            if tk == 'CastType' and v:lower() == 'item' and data and data.spells[p.name:lower()] then
                add('warn', 'CastType|Item on a spell. CastType|Item belongs on item clicks only.')
            end
        end
    end
    if data and secName:lower() ~= 'melee abilities' and (data.hasBook or data.items[p.name:lower()]) and not owned(data, p.name) then
        add('info', '"' .. p.name .. '" is not in ' .. (D.entry.toon or 'this toon') .. '\'s scan (spellbook, discs, clickies). It may be an AA, a skill, or not owned.')
    end
    return out
end

local function checkAll(core, K, I, D)
    local doc = D.doc
    local data = D.entry.toon and toonData(core, D.entry.toon)
    local ifs = ifsNames(core, I, doc)
    local events = sectionNames(I, doc, 'Events')
    local list = {}
    local protect = protector(core, D.entry)
    for _, sec in ipairs(I.sections(doc)) do
        local seen = {}
        for _, i in ipairs(I.entries(doc, sec)) do
            local ln = doc.lines[i]
            if ln.on and not protect(ln, sec.name) then
                for _, w in ipairs(checkLine(core, K, D, sec.name, ln, data, ifs, events)) do
                    list[#list + 1] = { section = sec.name, id = ln.id, key = ln.key, level = w.level, text = w.text }
                end
                local sig = (trim(ln.key) .. '=' .. trim(ln.value)):lower()
                if seen[sig] and trim(ln.value) ~= '' then
                    list[#list + 1] = { section = sec.name, id = ln.id, key = ln.key, level = 'info', text = 'The same line is in this section twice.' }
                end
                seen[sig] = true
            end
        end
    end
    -- the same [section] more than once (Turbo's ini check refuses to set up an ini like that)
    local count, firstName = {}, {}
    for _, sec in ipairs(I.sections(doc)) do
        if sec.name ~= '' then
            local k = sec.name:lower()
            count[k] = (count[k] or 0) + 1
            firstName[k] = firstName[k] or sec.name
        end
    end
    for k, n in pairs(count) do
        if n > 1 then
            list[#list + 1] = { section = firstName[k], level = 'info',
                text = string.format('[%s] is in this ini %d times. Many working inis have this (E3 seems to cope), but an editor or Turbo\'s setup may only read one: keep one and move the lines into it when you next edit it.', firstName[k], n) }
        end
    end
    if not data then
        list[#list + 1] = { section = '', level = 'info', text = 'No scan for this toon yet, so its spells could not be checked (Play > Database > Scan).' }
    end
    return list
end

---------------------------------------------------------------------------
-- Drawing
---------------------------------------------------------------------------
local function setValue(I, D, id, value)
    local i = I.indexOf(D.doc, id)
    if i then I.setValue(D.doc, i, value, nil) end
end

local function addSection(I, doc, name)
    I.snapshot(doc)
    local last = doc.lines[#doc.lines]
    if last and last.term == '' then last.term = doc.eol end
    doc.nextId = (doc.nextId or 0) + 1
    doc.lines[#doc.lines + 1] = { kind = 'section', name = name, raw = '[' .. name .. ']', term = doc.eol, id = doc.nextId }
end

local function drawHelper(cfg, core, K, I, D, secName, ln)
    local sec = K.section(secName)
    local know = K.key(secName, ln.key)
    ImGui.Text(esc(trim(ln.key)))
    if know then
        ImGui.TextWrapped(esc(know.what .. ((know.sure == false) and '  (check this: not on the wiki)' or '')))
        local wrong = K.keyWrong and K.keyWrong(secName, ln.key)
        if wrong then ImGui.TextWrapped(esc('If this is wrong: ' .. wrong)) end
        if know.default then ImGui.TextDisabled(esc('Default: ' .. know.default)) end
        if know.values then
            ImGui.Text('Set it to:')
            for vi, v in ipairs(know.values) do
                ImGui.SameLine()
                if ImGui.SmallButton(v .. '##val' .. vi) then setValue(I, D, ln.id, v) end
            end
        end
    elseif sec then
        ImGui.TextDisabled('Not on E3\'s list for this section - it may be a newer or class setting.')
    end
    if not (sec and sec.spell) then return end

    local p = K.parseLine(ln.value)
    local data = D.entry.toon and toonData(core, D.entry.toon)
    ImGui.Separator()
    ImGui.Text(esc('Fires: ' .. (p.name ~= '' and p.name or '(nothing yet)')))
    -- one plain sentence about what the named thing is (from the toon's own scan)
    if p.name ~= '' and data and data.sgT then
        local SG = lib(core, 'e3suggest')
        local sent = SG and SG.describe(data.sgT, p.name)
        if sent then ImGui.TextWrapped(esc(sent)) end
    end
    for oi, o in ipairs(p.others) do
        ImGui.TextDisabled(esc('  /' .. o .. ' - who it is for (a toon or pet owner name)'))
        ImGui.SameLine()
        if ImGui.SmallButton('remove##oth' .. oi) then
            table.remove(p.others, oi)
            setValue(I, D, ln.id, K.joinLine(p))
            return
        end
    end
    for ti, t in ipairs(p.tags) do
        local tk, info = K.tag(t.k)
        local label = '  /' .. t.k .. (t.v ~= nil and ('|' .. t.v) or '')
        ImGui.Text(esc(label))
        ImGui.SameLine()
        ImGui.TextDisabled(esc(info and ('- ' .. info.what .. ((info.sure == false) and ' (check this)' or '')) or '- not a tag E3 knows'))
        ImGui.SameLine()
        if ImGui.SmallButton('remove##tag' .. ti) then
            table.remove(p.tags, ti)
            setValue(I, D, ln.id, K.joinLine(p))
            return
        end
        if info and info.wrong then ImGui.TextWrapped(esc('    If this is wrong: ' .. info.wrong)) end
    end

    -- what is missing from this line (an item click without /CastType|Item, a memorized spell without /Gem|)
    if p.name ~= '' and data then
        local nm = trim(p.name):lower()
        local hasCastType, hasGem = false, false
        for _, t in ipairs(p.tags) do
            if t.k:lower() == 'casttype' then hasCastType = true end
            if t.k:lower() == 'gem' then hasGem = true end
        end
        if data.items[nm] and not hasCastType then
            ImGui.TextColored(0.96, 0.78, 0.35, 1, esc('! This is an item click with no /CastType|Item: E3 may look for a spell of that name first and skip the click.'))
        end
        if data.spells[nm] and not data.items[nm] and data.gems and data.gems[nm] and not hasGem then
            ImGui.TextColored(0.96, 0.78, 0.35, 1, esc('! This spell is in gem ' .. data.gems[nm] .. ' right now. Add /Gem|' .. data.gems[nm] .. ' so E3 puts it back there if it ever drops out of the gems.'))
        end
    end

    -- warnings for this line
    local warns = checkLine(core, K, D, secName, ln, data, ifsNames(core, I, D.doc), sectionNames(I, D.doc, 'Events'))
    for _, w in ipairs(warns) do
        if w.level == 'warn' then ImGui.TextColored(0.96, 0.78, 0.35, 1, esc('! ' .. w.text)) else ImGui.TextDisabled(esc('i ' .. w.text)) end
    end

    -- add a tag
    local tagList = sec.tags or {}
    if #tagList > 0 then
        ImGui.Separator()
        if st.tagIdx > #tagList then st.tagIdx = 1 end
        ImGui.SetNextItemWidth(170)
        local ti = ImGui.Combo('##addtag', st.tagIdx, tagList, #tagList)
        if type(ti) == 'number' and tagList[ti] then st.tagIdx = ti end
        local tk = tagList[st.tagIdx]
        local info = K.tags[tk]
        ImGui.SameLine()
        if info and not info.flag then
            ImGui.SetNextItemWidth(140)
            st.tagValue = ImGui.InputText('##tagval', st.tagValue) or st.tagValue
            ImGui.SameLine()
        end
        if ImGui.SmallButton('Add this tag##addtagbtn') then
            local v = trim(st.tagValue)
            if info and not info.flag and v == '' then
                st.msg = 'Type the value first (' .. tostring(info.value or 'value') .. ').'
            else
                p.tags[#p.tags + 1] = { k = tk, v = (info and info.flag) and nil or v }
                setValue(I, D, ln.id, K.joinLine(p))
                st.tagValue = ''
                st.msg = ''
            end
        end
        if info then ImGui.TextDisabled(esc('/' .. tk .. ': ' .. info.what .. '  e.g. ' .. info.example)) end
        if info and info.wrong then ImGui.TextWrapped(esc('If this is wrong: ' .. info.wrong)) end
        if tk == 'Ifs' then
            local names = {}
            for _, n in pairs(ifsNames(core, I, D.doc)) do names[#names + 1] = n end
            table.sort(names)
            if #names > 0 then
                ImGui.Text('Ifs you have:')
                for ni, n in ipairs(names) do
                    if ni > 1 and (ni - 1) % 4 ~= 0 then ImGui.SameLine() end
                    if ImGui.SmallButton(n .. '##ifs' .. ni) then st.tagValue = n end
                end
            end
        end
    end

    -- the toon's own spells, discs and clickies
    if data then
        ImGui.Separator()
        if st.nameFilter == nil then st.nameFilter = p.name end
        ImGui.SetNextItemWidth(200)
        st.nameFilter = ImGui.InputText('Find in ' .. (D.entry.toon or '') .. '\'s spells, discs and clickies##namefilter', st.nameFilter) or st.nameFilter
        local needle = trim(st.nameFilter):lower()
        local shown = 0
        if needle ~= '' then
            for _, n in ipairs(data.names) do
                if n:lower():find(needle, 1, true) then
                    shown = shown + 1
                    if shown > 12 then break end
                    if ImGui.SmallButton('Use##nm' .. shown) then
                        p.name = n
                        setValue(I, D, ln.id, K.joinLine(p))
                    end
                    ImGui.SameLine()
                    local kind = data.items[n:lower()] and 'clicky' or (data.discs[n:lower()] and 'disc' or 'spell')
                    ImGui.Text(esc(n .. '  (' .. kind .. ')'))
                end
            end
            if shown == 0 then ImGui.TextDisabled('Nothing of theirs matches.') end
        end
    else
        ImGui.TextDisabled('Scan this toon (Play > Database) to get its spells, discs and clickies here.')
    end
end

local function drawLines(cfg, core, K, I, D, secName, sec)
    local doc = D.doc
    local protect = protector(core, D.entry)
    local selId = st.lineSel[D.entry.path]
    for i = math.max(1, sec.first), sec.last do
        local ln = doc.lines[i]
        if ln and ln.kind == 'entry' and (st.showOff or ln.on) then
            ImGui.PushID('l' .. ln.id)
            local ok, err = pcall(function()
                local why = protect(ln, secName)
                if why then
                    ImGui.TextDisabled(esc((ln.on and '' or ';') .. ln.key .. '=' .. ln.value .. '   (left alone: ' .. why .. ')'))
                    return
                end
                local v = ImGui.Checkbox('##on', ln.on)
                if type(v) == 'boolean' and v ~= ln.on then
                    local idx = I.indexOf(doc, ln.id)
                    if idx then I.toggle(doc, idx) end
                end
                if ImGui.IsItemHovered() then ImGui.SetTooltip('Untick to switch the line off (a ; goes in front - nothing is deleted).') end
                ImGui.SameLine()
                local label = trim(ln.key) .. ((selId == ln.id) and ' <' or '')
                if ImGui.SmallButton(label .. '##key') then
                    st.lineSel[D.entry.path] = ln.id
                    st.nameFilter = nil
                end
                local know = K.key(secName, ln.key)
                if ImGui.IsItemHovered() then ImGui.SetTooltip(esc((know and know.what or 'Click to open the line helper.') .. '  (click for help)')) end
                ImGui.SameLine()
                ImGui.SetNextItemWidth(-1)
                local nv = ImGui.InputText('##v', ln.value)
                if type(nv) == 'string' and nv ~= ln.value then
                    local idx = I.indexOf(doc, ln.id)
                    if idx then I.setValue(doc, idx, nv, os.time()) end
                end
            end)
            if not ok then ImGui.TextColored(0.96, 0.46, 0.46, 1, esc(tostring(err))) end
            ImGui.PopID()
        elseif ln and ln.kind == 'comment' and st.showNotes then
            ImGui.TextDisabled(esc(ln.raw))
        end
    end
end

local function drawSection(cfg, core, K, I, D, sec)
    local name = sec.name
    local know = K.section(name)
    ImGui.Text(esc(name ~= '' and ('[' .. name .. ']') or '(top of the file)'))
    if know then
        ImGui.TextWrapped(esc(know.what .. ((know.sure == false) and '  (check this: not on the wiki)' or '')))
        local wrong = K.sectionWrong and K.sectionWrong(name)
        if wrong then ImGui.TextWrapped(esc('If this is wrong: ' .. wrong)) end
    elseif K.isClassSection(name) then
        ImGui.TextWrapped(esc((K.classLine and K.classLine(name)) or 'This class\'s own automation settings.'))
    elseif name ~= '' then
        ImGui.TextDisabled('A section E3\'s list does not cover - fine for your own or newer settings.')
    end
    ImGui.Separator()
    drawLines(cfg, core, K, I, D, name, sec)

    -- add a setting
    if know and #(know.keys or {}) > 0 then
        local names = {}
        for i, k in ipairs(know.keys) do names[i] = k.key end
        if st.addKeyIdx > #names then st.addKeyIdx = 1 end
        ImGui.Separator()
        ImGui.SetNextItemWidth(230)
        local ki = ImGui.Combo('##addkey', st.addKeyIdx, names, #names)
        if type(ki) == 'number' and names[ki] then
            if ki ~= st.addKeyIdx then st.addKeyValue = know.keys[ki].default or '' end
            st.addKeyIdx = ki
        end
        ImGui.SameLine()
        ImGui.SetNextItemWidth(150)
        st.addKeyValue = ImGui.InputText('##addkeyval', st.addKeyValue) or st.addKeyValue
        ImGui.SameLine()
        if ImGui.SmallButton('Add this setting##addkeybtn') then
            local ents = I.entries(D.doc, sec)
            local after = ents[#ents] or sec.first
            local at = I.insertAfter(D.doc, after, names[st.addKeyIdx], trim(st.addKeyValue), true)
            local ln = D.doc.lines[at]
            if ln then st.lineSel[D.entry.path] = ln.id end
            st.addKeyValue = ''
        end
        local k = know.keys[st.addKeyIdx]
        if k then
            ImGui.TextDisabled(esc(k.what))
            local wrong = K.keyWrong and K.keyWrong(name, k.key)
            if wrong then ImGui.TextWrapped(esc('If this is wrong: ' .. wrong)) end
        end
    end

    -- the line helper
    local selId = st.lineSel[D.entry.path]
    local idx = selId and I.indexOf(D.doc, selId)
    if idx and idx > sec.first and idx <= sec.last then
        ImGui.Separator()
        ImGui.TextColored(0.52, 0.86, 0.62, 1, 'Line helper')
        local ok, err = pcall(drawHelper, cfg, core, K, I, D, name, D.doc.lines[idx])
        if not ok then ImGui.TextColored(0.96, 0.46, 0.46, 1, esc(tostring(err))) end
    else
        ImGui.TextDisabled('Click a line\'s name to explain it and get suggestions.')
    end
end

-- For Troubleshoot: check every toon's ini, and open one at a section
-- suggestions underneath the editor (lib/e3suggest.lua): change, take out (switch off with ;), put in - with why,
-- and for guesses what would settle them. Do it changes the open ini only; Save writes it (a backup first, as always).
local function drawSuggestions(cfg, core, K, I, D)
    local SG = lib(core, 'e3suggest')
    if not SG then return end
    local entry = D.entry
    st.sug = st.sug or {}
    local c = st.sug[entry.path]
    local now = os.clock()
    if not c or now - c.at > 2 then
        local raw = entry.toon and core.loadData(core.dumpDir() .. '/Scans/' .. entry.toon .. '.lua') or nil
        local okB, list = pcall(SG.build, I, K, D.doc, SG.toonOf(raw), protector(core, entry))
        c = { at = now, list = okB and list or {}, err = (not okB) and tostring(list) or nil, scan = raw ~= nil }
        st.sug[entry.path] = c
    end
    cfg.e3sugHide = type(cfg.e3sugHide) == 'table' and cfg.e3sugHide or {}
    local hideKey = tostring(entry.toon or entry.path):lower()
    local hidden = cfg.e3sugHide[hideKey] or {}
    local groups = { { kind = 'change', title = 'Change' }, { kind = 'remove', title = 'Take out (switched off with ;, never deleted)' }, { kind = 'add', title = 'Put in' } }
    local total = 0
    for _, x in ipairs(c.list) do if not hidden[x.kind .. '|' .. x.what] then total = total + 1 end end
    ImGui.Separator()
    ImGui.TextColored(0.97, 0.83, 0.42, 1, esc(core.withIcon('FA_LIGHTBULB_O', string.format('Suggestions for %s (%d)', tostring(entry.toon or 'this ini'), total))))
    if c.err then ImGui.TextColored(0.96, 0.46, 0.46, 1, esc('The suggestions could not be worked out: ' .. c.err)) end
    if not c.scan then ImGui.TextDisabled('No scan for this toon yet: only the ini itself is looked at. Scan it (Play > Database > Scan) for spells, AAs, discs and clickies.') end
    ImGui.TextDisabled('Do it changes the ini here; nothing is written until you press Save (a backup is made first). Turbo\'s, AdventureTime\'s rez and ToggleMeleeDist lines are never suggested.')
    for gi, g in ipairs(groups) do
        local items = {}
        for i, x in ipairs(c.list) do if x.kind == g.kind and not hidden[x.kind .. '|' .. x.what] then items[#items + 1] = { i = i, x = x } end end
        if #items > 0 then
            ImGui.TextColored(0.52, 0.86, 0.62, 1, esc(string.format('%s (%d)', g.title, #items)))
            for n, it in ipairs(items) do
                if n > 25 then ImGui.TextDisabled(esc(string.format('... %d more', #items - 25))); break end
                local x = it.x
                ImGui.PushID('sg' .. gi .. '_' .. n)
                ImGui.Bullet()
                ImGui.SameLine()
                ImGui.TextWrapped(esc(x.what))
                ImGui.Indent(18)
                ImGui.TextDisabled(esc('Why: ' .. tostring(x.why or '')))
                if x.guess then ImGui.TextColored(0.96, 0.70, 0.35, 1, esc('A guess - ' .. tostring(x.settle or 'check it in game first.'))) elseif x.settle then ImGui.TextDisabled(esc(x.settle)) end
                if x.action and ImGui.SmallButton('Do it##do') then
                    local okA, done = pcall(SG.apply, I, D.doc, x, addSection)
                    if okA and done then
                        D.msg = 'Done: ' .. x.what .. ' - press Save to write it (a backup is made first).'
                        if x.section and x.section ~= '' then st.secSel[entry.path] = x.section end
                        if x.id then st.lineSel[entry.path] = x.id end
                    else D.msg = 'Could not do it: ' .. tostring(done) end
                    st.sug[entry.path] = nil
                end
                if x.id then
                    ImGui.SameLine()
                    if ImGui.SmallButton('Go##go') then st.secSel[entry.path] = x.section; st.lineSel[entry.path] = x.id; st.nameFilter = nil end
                end
                ImGui.SameLine()
                if ImGui.SmallButton('Not this one##no') then
                    cfg.e3sugHide[hideKey] = cfg.e3sugHide[hideKey] or {}
                    cfg.e3sugHide[hideKey][x.kind .. '|' .. x.what] = true
                    core.markDirty()
                end
                ImGui.Unindent(18)
                ImGui.PopID()
            end
        end
    end
    if total == 0 and c.scan then ImGui.TextDisabled('Nothing to suggest for this ini.') end
    local nh = 0
    for _ in pairs(hidden) do nh = nh + 1 end
    if nh > 0 and ImGui.SmallButton(string.format('Show the %d hidden again##sg_unhide', nh)) then cfg.e3sugHide[hideKey] = nil; core.markDirty() end
end

local function exposeTo(cfg, core)
    if core.shared.e3CheckAll then return end
    core.shared.e3CheckAll = function()
        local K, I = lib(core, 'knowledge'), lib(core, 'inifile')
        local out = {}
        if not (K and I) then return out end
        for _, entry in ipairs(listFiles(cfg, core)) do
            if entry.kind == 'toon' then
                local D = openDoc(core, entry)
                if D.doc then
                    local ok, list = pcall(checkAll, core, K, I, D)
                    if ok then out[#out + 1] = { entry = entry, list = list } end
                end
            end
        end
        return out
    end
end

local function tick(ctx)
    exposeTo(ctx.cfg, ctx.core)
    local now = os.time()
    local where = tostring(ctx.core.path('e3inis')) .. '|' .. tostring(ctx.core.path('e3general'))
    if where ~= st.lastWhere then st.lastWhere, st.nextList = where, 0 end   -- a folder changed: look now
    if now >= st.nextList then
        st.nextList = now + 20
        st.files = listFiles(ctx.cfg, ctx.core)
        if st.sel > #st.files then st.sel = 1 end
    end
end

local function draw(ctx)
    local cfg, core = ctx.cfg, ctx.core
    local K, I = lib(core, 'knowledge'), lib(core, 'inifile')
    if not (K and I) then
        ImGui.TextColored(0.96, 0.46, 0.46, 1, 'lib/knowledge.lua or lib/inifile.lua is missing - copy the whole EQmanager folder again.')
        return
    end
    if #st.files == 0 then
        ImGui.TextWrapped(esc('No E3 inis found in ' .. core.winPath(core.path('e3inis') or '(no folder)') .. '. Set the folder in Files > Locations.'))
        if ImGui.SmallButton('Look again##e3_r0') then st.nextList = 0 end
        return
    end
    -- opened from Troubleshoot at a file and section
    if core.shared.e3Open then
        for i, f in ipairs(st.files) do
            if f.path == core.shared.e3Open.path then
                st.sel = i
                if core.shared.e3Open.section and core.shared.e3Open.section ~= '' then st.secSel[f.path] = core.shared.e3Open.section end
            end
        end
        core.shared.e3Open = nil
    end
    local names = {}
    for i, f in ipairs(st.files) do
        local D = st.docs[f.path]
        names[i] = f.label .. ((changes(D) > 0) and '  (unsaved)' or '')
    end
    ImGui.SetNextItemWidth(240)
    local ns = ImGui.Combo('##e3_pick', st.sel, names, #names)
    if type(ns) == 'number' and st.files[ns] then st.sel = ns end
    ImGui.SameLine()
    if ImGui.SmallButton('Look again##e3_r') then st.nextList = 0 end
    ImGui.SameLine()
    if ImGui.SmallButton('Open E3\'s own editor (/e3config)##e3_cfg') then core.runHere('/e3config') end
    local entry = st.files[st.sel]
    if not entry then return end
    local D = st.docs[entry.path]
    if not D then D = openDoc(core, entry); st.docs[entry.path] = D end
    ImGui.TextDisabled(esc(core.winPath(entry.path)))
    ImGui.SameLine()
    if ImGui.SmallButton('Show it in Explorer##e3_show') then core.showFile(entry.path) end
    if D.err ~= '' then ImGui.TextColored(0.96, 0.46, 0.46, 1, esc(D.err)) end
    if not D.doc then return end
    local doc = D.doc

    -- save bar
    local n = changes(D)
    if n > 0 then
        ImGui.TextColored(0.96, 0.78, 0.35, 1, esc(string.format('%d unsaved change%s', n, n == 1 and '' or 's')))
    else
        ImGui.TextDisabled('No unsaved changes.')
    end
    ImGui.SameLine()
    if ImGui.SmallButton('Save##e3_save') then saveDoc(core, D) end
    ImGui.SameLine()
    local reloadLabel = entry.kind == 'toon' and ('Save and reload E3 on ' .. entry.toon) or 'Save and reload E3 on the whole crew'
    if entry.kind ~= 'other' and ImGui.SmallButton(reloadLabel .. '##e3_saveand') then
        if saveDoc(core, D) then
            if entry.kind == 'toon' then core.sendTo(entry.toon, '/e3reload') else core.runHere(core.crewText('/e3reload')) end
            D.msg = D.msg .. ' E3 reloaded.'
        end
    end
    ImGui.SameLine()
    if ImGui.SmallButton('Undo##e3_undo') then I.undo(doc) end
    ImGui.SameLine()
    if ImGui.SmallButton('Discard changes##e3_discard') then st.docs[entry.path] = openDoc(core, entry); return end
    local _, backup = core.backupFor(entry.path, 'E3 inis')
    if core.fileExists(backup) then
        ImGui.SameLine()
        if ImGui.SmallButton('Put back the copy from before my last save##e3_restore') then
            local text = core.readFile(backup)
            local f = text and io.open(entry.path, 'wb')
            if f then
                f:write(text)
                f:close()
                st.docs[entry.path] = openDoc(core, entry)
                st.docs[entry.path].msg = 'Put back the copy from before your last save.'
                return
            end
        end
    end
    if D.askOverwrite then
        ImGui.TextColored(0.96, 0.78, 0.35, 1, 'This file changed on disk after you opened it (E3, e3config, or Notepad++).')
        if ImGui.SmallButton('Save mine over it##e3_force') then saveDoc(core, D, true) end
        ImGui.SameLine()
        if ImGui.SmallButton('Load the new one (drops my changes)##e3_reload') then st.docs[entry.path] = openDoc(core, entry); return end
    end
    if D.msg ~= '' then ImGui.TextColored(0.52, 0.86, 0.62, 1, esc(D.msg)) end
    if st.msg ~= '' then ImGui.TextColored(0.96, 0.78, 0.35, 1, esc(st.msg)) end

    -- check this ini
    if ImGui.SmallButton('Check this ini##e3_check') then st.checks[entry.path] = checkAll(core, K, I, D) end
    local checks = st.checks[entry.path]
    if checks then
        ImGui.SameLine()
        local warns = 0
        for _, c in ipairs(checks) do if c.level == 'warn' then warns = warns + 1 end end
        ImGui.Text(esc(string.format('%d warnings, %d notes', warns, #checks - warns)))
        ImGui.SameLine()
        if ImGui.SmallButton('Hide##e3_hidechecks') then st.checks[entry.path] = nil; checks = nil end
        if checks and ImGui.CollapsingHeader(string.format('What the check found (%d)###e3_checks', #checks)) then
            for ci, c in ipairs(checks) do
                if ci > 80 then ImGui.TextDisabled('...'); break end
                local text = (c.section ~= '' and ('[' .. c.section .. '] ' .. trim(c.key or '') .. ': ') or '') .. c.text
                if c.level == 'warn' then ImGui.TextColored(0.96, 0.78, 0.35, 1, esc('! ' .. text)) else ImGui.TextDisabled(esc('i ' .. text)) end
                if c.id then
                    ImGui.SameLine()
                    if ImGui.SmallButton('Go##chk' .. ci) then
                        st.secSel[entry.path] = c.section
                        st.lineSel[entry.path] = c.id
                        st.nameFilter = nil
                    end
                end
            end
        end
    end

    ImGui.SetNextItemWidth(200)
    st.search = ImGui.InputText('Search##e3_search', st.search) or st.search
    ImGui.SameLine()
    local v = ImGui.Checkbox('Switched-off lines##e3_off', st.showOff)
    if type(v) == 'boolean' then st.showOff = v end
    ImGui.SameLine()
    v = ImGui.Checkbox('Notes##e3_notes', st.showNotes)
    if type(v) == 'boolean' then st.showNotes = v end

    local secs = I.sections(doc)
    local needle = trim(st.search):lower()
    if needle ~= '' then
        local found = 0
        for _, sec in ipairs(secs) do
            for i = math.max(1, sec.first), sec.last do
                local ln = doc.lines[i]
                if ln and ln.kind == 'entry' and (ln.key .. '=' .. ln.value):lower():find(needle, 1, true) then
                    found = found + 1
                    if found <= 150 then
                        if ImGui.SmallButton('[' .. (sec.name ~= '' and sec.name or 'top') .. '] ' .. trim(ln.key) .. '=' .. ln.value .. '##sr' .. found) then
                            st.secSel[entry.path] = sec.name
                            st.lineSel[entry.path] = ln.id
                            st.search = ''
                            st.nameFilter = nil
                        end
                    end
                end
            end
        end
        if found == 0 then ImGui.TextDisabled('Nothing matches.') end
        return
    end

    -- sections on the left, the chosen one on the right
    -- by place as well as name, so a section that is in the ini twice can still be opened
    local selName = st.secSel[entry.path]
    local selSec = nil
    st.secIdx = st.secIdx or {}
    local idx = st.secIdx[entry.path]
    if idx and secs[idx] and secs[idx].name == selName then selSec = secs[idx] end
    if not selSec then
        for _, sec in ipairs(secs) do
            if sec.name == selName then selSec = sec; break end
        end
    end
    if not selSec then
        for _, sec in ipairs(secs) do
            if sec.name ~= '' then selSec = sec; break end
        end
        selSec = selSec or secs[1]
        if selSec then st.secSel[entry.path] = selSec.name end
    end
    local flags = ((ImGuiTableFlags and ImGuiTableFlags.Resizable) or 0) + ((ImGuiTableFlags and ImGuiTableFlags.BordersInnerV) or 0)
    if ImGui.BeginTable('e3_layout', 2, flags) then
        pcall(ImGui.TableSetupColumn, 'Sections', (ImGuiTableColumnFlags and ImGuiTableColumnFlags.WidthFixed) or 0, 190)
        pcall(ImGui.TableSetupColumn, 'Lines', (ImGuiTableColumnFlags and ImGuiTableColumnFlags.WidthStretch) or 0)
        ImGui.TableNextRow()
        ImGui.TableNextColumn()
        local ok, err = pcall(function()
            for si, sec in ipairs(secs) do
                local count = 0
                for i = math.max(1, sec.first), sec.last do
                    local ln = doc.lines[i]
                    if ln and ln.kind == 'entry' then count = count + 1 end
                end
                if sec.name ~= '' or count > 0 then
                    local label = string.format('%s (%d)##sec%d', sec.name ~= '' and sec.name or '(top)', count, si)
                    if ImGui.Selectable(label, selSec == sec) then
                        st.secSel[entry.path] = sec.name
                        st.secIdx = st.secIdx or {}
                        st.secIdx[entry.path] = si
                        selSec = sec
                    end
                end
            end
            -- add a section from E3's list
            local missing = {}
            for _, k in ipairs(K.sections) do
                if not I.find(doc, k.name) then missing[#missing + 1] = k.name end
            end
            if #missing > 0 then
                ImGui.Separator()
                if st.addSecIdx > #missing then st.addSecIdx = 1 end
                ImGui.SetNextItemWidth(150)
                local mi = ImGui.Combo('##addsec', st.addSecIdx, missing, #missing)
                if type(mi) == 'number' and missing[mi] then st.addSecIdx = mi end
                if ImGui.SmallButton('Add this section##addsecbtn') then
                    addSection(I, doc, missing[st.addSecIdx])
                    st.secSel[entry.path] = missing[st.addSecIdx]
                end
            end
        end)
        if not ok then ImGui.TextColored(0.96, 0.46, 0.46, 1, esc(tostring(err))) end
        ImGui.TableNextColumn()
        if selSec then
            local ok2, err2 = pcall(drawSection, cfg, core, K, I, D, selSec)
            if not ok2 then ImGui.TextColored(0.96, 0.46, 0.46, 1, esc(tostring(err2))) end
        end
        ImGui.EndTable()
    end
    -- the suggestions, underneath
    local ok3, err3 = pcall(drawSuggestions, cfg, core, K, I, D)
    if not ok3 then ImGui.TextColored(0.96, 0.46, 0.46, 1, esc('Suggestions: ' .. tostring(err3))) end
end

return {
    id = 'e3inis',
    label = 'E3 inis',
    group = 'E3',
    order = 10,
    version = '1.6',
    draw = draw,
    tick = tick,
}
