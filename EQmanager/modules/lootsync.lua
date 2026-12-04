--[[
  Loot sync - TurboLoot's item rules into E3's loot file (Sync_TurboLoot_ToE3, built into E3).
  Reads config\turboloot.ini [ItemLimits] (it stops at [GiveList]: give-away rules are not loot) and
  config\e3 Macro Inis\Loot Settings.ini, and shows what would change:
    new items          not in Loot Settings yet - added under their letter ([A].., [0]..)
    status changes     in Loot Settings with another status - the status is changed in place
    already the same   nothing to do
    numbers            "loot until I have N" - E3 has no such status, so they stay out (listed)
  TurboLoot -> E3: SELL Sell, KEEP Keep, ALL Keep, BANK Keep, TRIBUTE Keep, IGNORE Skip, DESTROY Destroy.
  Matching is by item name, any case, whatever letter it is filed under.
  Untick what you do not want; "Save the ticked ones" backs the file up first, changes only those lines
  (every other line, the BOM and the line ends stay exactly as they were) and reads it back.
  turboloot.ini is only read - TurboLoot's own rules are never touched.
]]

local st = { plan = nil, msg = '', pick = {} }

local function esc(s) return (tostring(s or ''):gsub('%%', '%%%%')) end
local function trim(s) return (tostring(s or ''):gsub('^%s+', ''):gsub('%s+$', '')) end

local MAP = { SELL = 'Sell', KEEP = 'Keep', ALL = 'Keep', BANK = 'Keep', TRIBUTE = 'Keep', IGNORE = 'Skip', DESTROY = 'Destroy' }

local I = nil
local function ini(core)
    if I == nil then
        local f = loadfile(core.scriptDir .. '/lib/inifile.lua')
        local ok, m = false, nil
        if f then ok, m = pcall(f) end
        I = (ok and type(m) == 'table') and m or false
    end
    return I or nil
end

local function paths(core, cfg)
    cfg.lootsync = type(cfg.lootsync) == 'table' and cfg.lootsync or {}
    local t = trim(cfg.lootsync.turbo or '')
    local l = trim(cfg.lootsync.loot or '')
    if t == '' then t = core.configDir .. '/turboloot.ini' end
    if l == '' then
        l = core.configDir .. '/e3 Macro Inis/Loot Settings.ini'
        if not core.fileExists(l) and core.fileExists(core.configDir .. '/Loot Settings.ini') then l = core.configDir .. '/Loot Settings.ini' end
    end
    return t, l
end

local function letter(name)
    local c = tostring(name):match('%w')
    return c and c:upper() or '0'
end

local function plan(core, cfg)
    local tp, lp = paths(core, cfg)
    local ttext, ltext = core.readFile(tp), core.readFile(lp)
    if not ttext then return nil, 'TurboLoot\'s file was not found: ' .. core.winPath(tp) end
    if not ltext then return nil, 'E3\'s Loot Settings was not found: ' .. core.winPath(lp) end
    local Ii = ini(core)
    if not Ii then return nil, 'lib/inifile.lua is missing.' end
    -- TurboLoot: [ItemLimits] only, up to [GiveList]
    local want, numeric, inLimits = {}, {}, false
    for line in (ttext .. '\n'):gmatch('([^\n]*)\n') do
        line = line:gsub('\r', '')
        local sec = line:match('^%s*%[(.-)%]')
        if sec then
            if sec:lower() == 'givelist' then break end
            inLimits = (sec:lower() == 'itemlimits')
        elseif inLimits and not line:match('^%s*;') then
            local k, v = line:match('^%s*(.-)%s*=%s*(.-)%s*$')
            if k and k ~= '' then
                local up = v:upper()
                if MAP[up] then want[#want + 1] = { name = k, from = up, to = MAP[up] }
                elseif v:match('^%d+$') then numeric[#numeric + 1] = { name = k, value = v } end
            end
        end
    end
    -- E3: every item wherever it is filed
    local doc = Ii.parse(ltext)
    local have, sec = {}, nil
    for i, ln in ipairs(doc.lines) do
        if ln.kind == 'section' then sec = ln.name
        elseif ln.kind == 'entry' and ln.on and sec then have[ln.key:lower()] = { i = i, sec = sec, status = ln.value } end
    end
    local adds, changes, same = {}, {}, 0
    local seenAdd = {}
    for _, w in ipairs(want) do
        local h = have[w.name:lower()]
        if h then
            if trim(h.status):lower() == w.to:lower() then same = same + 1
            else changes[#changes + 1] = { name = w.name, from = h.status, to = w.to, i = h.i, sec = h.sec } end
        elseif not seenAdd[w.name:lower()] then
            seenAdd[w.name:lower()] = true
            adds[#adds + 1] = { name = w.name, to = w.to, sec = letter(w.name) }
        end
    end
    local byName = function(a, b) return a.name:lower() < b.name:lower() end
    table.sort(adds, byName); table.sort(changes, byName); table.sort(numeric, byName)
    st.pick = {}
    for _, a in ipairs(adds) do st.pick['a|' .. a.name] = true end
    for _, c in ipairs(changes) do st.pick['c|' .. c.name] = true end
    return { tp = tp, lp = lp, text = ltext, adds = adds, changes = changes, same = same, numeric = numeric, turboCount = #want + #numeric }
end

local function commit(core, P)
    local Ii = ini(core)
    local doc = Ii.parse(P.text)
    -- status changes in place
    local changed = 0
    for _, c in ipairs(P.changes) do
        if st.pick['c|' .. c.name] then
            local ln = doc.lines[c.i]
            if ln and ln.kind == 'entry' and ln.key:lower() == c.name:lower() then Ii.setValue(doc, c.i, c.to); changed = changed + 1 end
        end
    end
    -- new items at the end of their letter's section (a missing section is added at the end of the file)
    local added = 0
    for _, a in ipairs(P.adds) do
        if st.pick['a|' .. a.name] then
            local first, last = nil, nil
            for i, ln in ipairs(doc.lines) do
                if ln.kind == 'section' then
                    if first and not last then last = i - 1 end
                    if ln.name:upper() == a.sec then first = i; last = nil end
                end
            end
            if first and not last then last = #doc.lines end
            if not first then
                doc.nextId = (doc.nextId or 0) + 1
                local prev = doc.lines[#doc.lines]
                if prev and prev.term == '' then prev.term = doc.eol end
                doc.lines[#doc.lines + 1] = { kind = 'section', name = a.sec, raw = '[' .. a.sec .. ']', term = doc.eol, id = doc.nextId }
                last = #doc.lines
            else
                -- after the section's last entry, not after blank lines that end it
                while last > first and doc.lines[last].kind == 'blank' do last = last - 1 end
            end
            Ii.insertAfter(doc, last, a.name, a.to, true)
            added = added + 1
        end
    end
    if changed + added == 0 then return false, 'Nothing ticked.' end
    local ok, info = core.safeWrite(P.lp, Ii.serialize(doc), 'E3')
    if not ok then return false, info end
    return true, string.format('Saved: %d added, %d changed. The copy from before: %s', added, changed, core.winPath(info or '(new file)'))
end

local function draw(ctx)
    local core, cfg = ctx.core, ctx.cfg
    local tp, lp = paths(core, cfg)
    ImGui.TextDisabled(esc('From  ' .. core.winPath(tp) .. '   (read only)'))
    ImGui.TextDisabled(esc('Into  ' .. core.winPath(lp)))
    if ImGui.Button(core.withIcon('FA_SEARCH', 'See what would change') .. '##ls_plan') then
        local P, err = plan(core, cfg)
        st.plan, st.msg = P, err or ''
    end
    if st.msg ~= '' then ImGui.TextColored(0.96, 0.78, 0.35, 1, esc(st.msg)) end
    local P = st.plan
    if not P then ImGui.TextDisabled('Nothing is written until you press Save.'); return end
    ImGui.TextColored(0.52, 0.86, 0.62, 1, esc(string.format('%d TurboLoot items: %d new, %d with another status, %d already the same, %d numbers (left out)',
        P.turboCount, #P.adds, #P.changes, P.same, #P.numeric)))
    local function list(title, items, kind, fmt)
        if #items == 0 then return end
        if ImGui.CollapsingHeader(esc(string.format('%s (%d)', title, #items)) .. '###ls_' .. kind) then
            if kind ~= 'n' then
                if ImGui.SmallButton('Tick all##ls_all' .. kind) then for _, x in ipairs(items) do st.pick[kind .. '|' .. x.name] = true end end
                ImGui.SameLine()
                if ImGui.SmallButton('Untick all##ls_none' .. kind) then for _, x in ipairs(items) do st.pick[kind .. '|' .. x.name] = false end end
            end
            for i, x in ipairs(items) do
                if i > 300 then ImGui.TextDisabled('(and more)'); break end
                if kind == 'n' then ImGui.TextDisabled(esc(fmt(x)))
                else
                    local v = ImGui.Checkbox(esc(fmt(x)) .. '##ls_' .. kind .. i, st.pick[kind .. '|' .. x.name] == true)
                    if type(v) == 'boolean' then st.pick[kind .. '|' .. x.name] = v end
                end
            end
        end
    end
    list('New items', P.adds, 'a', function(x) return string.format('%s = %s   [%s]', x.name, x.to, x.sec) end)
    list('Status changes', P.changes, 'c', function(x) return string.format('%s: %s -> %s   [%s]', x.name, x.from, x.to, x.sec) end)
    list('Numbers, left out (E3 has no "keep N")', P.numeric, 'n', function(x) return string.format('%s = %s', x.name, x.value) end)
    local n = 0
    for k, v in pairs(st.pick) do if v then n = n + 1 end end
    if n > 0 and ImGui.Button(core.withIcon('FA_FLOPPY_O', string.format('Save the ticked ones (%d)', n)) .. '##ls_save') then
        local ok, info = commit(core, P)
        st.msg = info
        if ok then st.plan = nil end
    end
    ImGui.TextDisabled('E3 reads Loot Settings when it starts looting: /e3reload (or restart E3) after saving.')
end

return {
    id = 'lootsync',
    label = 'Loot sync',
    group = 'E3',
    icon = 'FA_RANDOM',
    order = 60,
    version = '1.30',
    draw = draw,
}
