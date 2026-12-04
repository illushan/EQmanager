--[[
  Live DPS - DPS and Bot watcher's meter inside EQmanager (so its own window can stay closed).
  DPS and Bot watcher writes the fight now - or the last one - once a second
  (<dump folder>\DPS and Bot watcher\Dumps\live dps.lua): each toon's DPS over the last seconds (Live), over
  the fight (Avg), its damage, hits, crits and biggest hit. Bars in class colours; click a header to sort.
  Every fight after it ends: DPS & bots > Fight stats.
]]

local st = { d = nil, stamp = nil, next = 0, classes = nil, classAt = 0 }

local function esc(s) return (tostring(s or ''):gsub('%%', '%%%%')) end
local function commas(n)
    n = math.floor((tonumber(n) or 0) + 0.5)
    local s = tostring(math.abs(n)):reverse():gsub('(%d%d%d)', '%1,'):reverse():gsub('^,', '')
    return (n < 0 and '-' or '') .. s
end
local function clock(sec)
    sec = math.floor(tonumber(sec) or 0)
    if sec >= 60 then return string.format('%dm %02ds', math.floor(sec / 60), sec % 60) end
    return sec .. 's'
end

local function path(core) return core.dumpDir() .. '/DPS and Bot watcher/Dumps/live dps.lua' end

local function load(core)
    local now = os.clock()
    if now < st.next then return st.d end
    st.next = now + 0.5
    local p = path(core)
    local stamp = core.modTime(p)
    if stamp and stamp ~= st.stamp then
        st.stamp = stamp
        local d = core.loadData(p)
        if type(d) == 'table' then st.d = d end
    end
    if os.time() - st.classAt > 60 then
        st.classAt = os.time()
        st.classes = {}
        for _, f in ipairs(core.listDir(core.dumpDir() .. '/Scans')) do
            local s = f:match('%.lua$') and core.loadData(core.dumpDir() .. '/Scans/' .. f)
            if type(s) == 'table' and s.name then st.classes[tostring(s.name):lower()] = s.class end
        end
    end
    return st.d
end

local function draw(ctx)
    local core = ctx.core
    local d = load(core)
    local running = core.scriptRunning and core.scriptRunning((core.folder or 'EQmanager'):lower() .. '/dbw')
    if not d then
        if running then ImGui.TextColored(0.96, 0.78, 0.35, 1, 'Waiting for DPS and Bot watcher\'s first numbers (it writes them once a second once it has seen a fight).')
        else ImGui.TextColored(0.96, 0.78, 0.35, 1, 'DPS and Bot watcher is not running here - start it on DPS & bots.') end
        return
    end
    local age = os.time() - (tonumber(d.at) or 0)
    if age > 10 then
        ImGui.TextColored(0.96, 0.62, 0.30, 1, esc(string.format('These numbers are %s old - DPS and Bot watcher is %s.', clock(age), running and 'not writing them (restart it on DPS & bots)' or 'not running')))
    end
    if not d.dur then ImGui.TextDisabled('No fight yet this session.'); return end
    local hdr = string.format('%s  %s  -  %s%s  -  group %s DPS (%s damage)', d.live and 'NOW' or 'Last fight', clock(d.dur),
        (tonumber(d.mobs) or 1) > 1 and (d.mobs .. ' mobs') or tostring(d.name or '1 mob'), d.burn and '   burning' or '', commas(d.groupDps), commas(d.group))
    if d.live then ImGui.TextColored(1.0, 0.55, 0.25, 1, esc(core.withIcon('FA_FIRE', hdr))) else ImGui.TextColored(0.70, 0.74, 0.82, 1, esc(core.withIcon('FA_HISTORY', hdr))) end
    local B = nil
    pcall(function() local f = loadfile(core.scriptDir .. '/lib/bars.lua'); B = f and f() end)
    local people = d.people or {}
    local top = 0
    for _, p in ipairs(people) do local v = (d.live and p.live) or p.dps or 0; if v > top then top = v end end
    -- the bars: live while the fight runs, the fight's average after
    for i, p in ipairs(people) do
        if i > 12 then break end
        local cls = p.class or (st.classes and st.classes[tostring(p.name):lower()])
        local v = (d.live and p.live) or p.dps or 0
        core.toonButton(tostring(p.name), cls, 'ld_' .. i, false)
        ImGui.SameLine(150)
        if B then B.bar(top > 0 and v / top or 0, 300, 14, core.classColor(cls) or B.BLUE,
            string.format('%s %s   (avg %s, %d%%)', commas(v), d.live and 'now' or 'DPS', commas(p.dps), math.floor((p.total or 0) / math.max(1, d.group or 1) * 100 + 0.5)))
        else ImGui.Text(commas(v)) end
    end
    -- the table
    local rows = {}
    for _, p in ipairs(people) do
        rows[#rows + 1] = { tostring(p.name), p.live and commas(p.live) or '-', commas(p.dps), commas(p.total), tostring(p.hits or 0), string.format('%.0f%%', tonumber(p.crit) or 0), commas(p.max),
            keys = { tostring(p.name):lower(), p.live or 0, p.dps or 0, p.total or 0, p.hits or 0, p.crit or 0, p.max or 0 },
            color = core.classColor(p.class or (st.classes and st.classes[tostring(p.name):lower()])) }
    end
    if core.sortTable then core.sortTable.table('ld_tbl', { 'Toon', 'Live', 'Avg', 'Damage', 'Hits', 'Crit', 'Biggest' }, rows) end
    ImGui.TextDisabled('From DPS and Bot watcher, once a second. The order holds until you click a header again. Every finished fight: Fight stats.')
end

return {
    id = 'livedps',
    label = 'Live DPS',
    group = 'DPS',
    icon = 'FA_TACHOMETER',
    order = 5,
    version = '1.35',
    draw = draw,
}
