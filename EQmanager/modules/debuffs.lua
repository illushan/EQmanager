--[[
  Debuffs - the effects on this toon right now (DeBuffWatch, built into DPS & bots):
  every buff slot (1-42) and song slot (1-15); the harmful ones shown by default, the helpful ones when
  you tick them. Name, who cast it, its resist, buff or song, the slot, and how long is left - click a
  header to sort. Each new harmful effect goes to <dump folder>\Debuffs\Debuff log.txt (the last ones
  are shown here). While anything harmful is on you, EQmanager's icon (when minimized) pulses red.
  This toon only - every toon's EQmanager watches its own.
]]

local mq = require('mq')

local st = { list = {}, next = 0, seen = {}, recent = {}, showBad = true, showGood = false }

local function esc(s) return (tostring(s or ''):gsub('%%', '%%%%')) end

local function logPath(core) return core.dumpDir() .. '/Debuffs/Debuff log.txt' end

local function scan(core)
    local out, bad = {}, 0
    local function slots(get, n, source)
        for i = 1, n do
            local ok, b = pcall(get, i)
            if ok and b then
                local okN, name = pcall(function() return b.Name() end)
                if okN and name and name ~= '' then
                    local good, caster, left, resist = true, '?', -1, '-'
                    pcall(function() good = b.Beneficial() and true or false end)
                    pcall(function() caster = tostring(b.Caster() or '?') end)
                    pcall(function() left = tonumber(b.Duration.TotalSeconds()) or -1 end)
                    pcall(function() resist = tostring(b.Spell.ResistType() or '-') end)
                    if not good then bad = bad + 1 end
                    out[#out + 1] = { name = tostring(name), good = good, caster = caster, left = left, resist = resist, source = source, slot = i }
                end
            end
        end
    end
    slots(function(i) return mq.TLO.Me.Buff(i) end, 42, 'Buff')
    slots(function(i) return mq.TLO.Me.Song(i) end, 15, 'Song')
    -- each new harmful effect goes to the log
    local now = {}
    for _, e in ipairs(out) do
        if not e.good then
            local key = e.name .. '|' .. e.caster
            now[key] = true
            if not st.seen[key] then
                local line = string.format('%s | %s | from %s | %s | %s %d', os.date('%Y-%m-%d %H:%M:%S'), e.name, e.caster, e.resist, e.source, e.slot)
                table.insert(st.recent, 1, line)
                while #st.recent > 40 do table.remove(st.recent) end
                pcall(function()
                    core.ensureDir(core.dumpDir() .. '/Debuffs')
                    local f = io.open(logPath(core), 'ab')
                    if f then f:write(line .. '\r\n'); f:close() end
                end)
            end
        end
    end
    st.seen = now
    st.list = out
    core.shared.debuffed = bad
end

local function tick(ctx)
    local t = os.clock()
    if t < st.next then return end
    st.next = t + 0.5
    pcall(scan, ctx.core)
end

local function left(sec)
    if not sec or sec < 0 then return 'permanent' end
    if sec >= 3600 then return string.format('%dh %dm', math.floor(sec / 3600), math.floor(sec % 3600 / 60)) end
    if sec >= 60 then return string.format('%dm %ds', math.floor(sec / 60), sec % 60) end
    return sec .. 's'
end

local function draw(ctx)
    local core = ctx.core
    local bad = core.shared.debuffed or 0
    if bad > 0 then ImGui.TextColored(0.96, 0.42, 0.42, 1, esc(core.withIcon('FA_EXCLAMATION_TRIANGLE', string.format('%d harmful effect%s on %s', bad, bad == 1 and '' or 's', core.me()))))
    else ImGui.TextColored(0.40, 0.86, 0.52, 1, esc(core.withIcon('FA_CHECK_CIRCLE', 'Nothing harmful on ' .. core.me()))) end
    local v1 = ImGui.Checkbox('Harmful##db_bad', st.showBad); if type(v1) == 'boolean' then st.showBad = v1 end
    ImGui.SameLine()
    local v2 = ImGui.Checkbox('Helpful##db_good', st.showGood); if type(v2) == 'boolean' then st.showGood = v2 end
    ImGui.SameLine()
    local cfg = ctx.cfg
    local al = ImGui.Checkbox('Red icon when something harmful is on me##db_alert', cfg.ui.debuffAlert ~= false)
    if type(al) == 'boolean' and al ~= (cfg.ui.debuffAlert ~= false) then cfg.ui.debuffAlert = al; core.markDirty() end
    local rows = {}
    for _, e in ipairs(st.list) do
        if (e.good and st.showGood) or (not e.good and st.showBad) then
            rows[#rows + 1] = { e.good and 'helpful' or 'harmful', e.name, e.caster, e.resist, e.source, e.slot, left(e.left),
                keys = { e.good and 1 or 0, e.name:lower(), e.caster:lower(), e.resist, e.source, e.slot, e.left < 0 and 1e9 or e.left },
                colors = { e.good and { 0.40, 0.86, 0.52 } or { 0.96, 0.42, 0.42 } } }
        end
    end
    if core.sortTable then core.sortTable.table('db_tbl', { 'Type', 'Effect', 'Cast by', 'Resist', 'Slot type', 'Slot', 'Left' }, rows) end
    if #rows == 0 then ImGui.TextDisabled('Nothing to show.') end
    if #st.recent > 0 and ImGui.CollapsingHeader(core.withIcon('FA_LIST', string.format('Harmful effects seen (%d)', #st.recent)) .. '###db_log') then
        for _, l in ipairs(st.recent) do ImGui.TextDisabled(esc(l)) end
        ImGui.TextDisabled(esc('All of them: ' .. core.winPath(logPath(core))))
    end
end

return {
    id = 'debuffs',
    label = 'Debuffs',
    group = 'DPS',
    icon = 'FA_EXCLAMATION_TRIANGLE',
    order = 30,
    version = '1.30',
    draw = draw,
    tick = tick,
}
