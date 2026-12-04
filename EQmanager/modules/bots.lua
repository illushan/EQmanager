--[[
  Bots - is every toon's bot watcher reporting? (DPS and Bot watcher's "Bot watcher" window, built into
  EQmanager, so that window can stay closed.) You and your group now, and any toon heard from in the last 15
  minutes. Each toon writes a small live file a few times a minute
  (<dump folder>\DPS and Bot watcher\Dumps\parts\<toon>_live.txt); a toon is "reporting" when its file is
  less than 15 seconds old. Start a toon that is not, start all that are not, or stop them all. The banner
  shows "Bots 6/6" (orange when one is missing).
]]

local st = { list = {}, next = 0, msg = '' }

local function esc(s) return (tostring(s or ''):gsub('%%', '%%%%')) end

local function parts(core) return core.dumpDir() .. '/DPS and Bot watcher/Dumps/parts' end

local function readLive(core, name)
    local t = core.readFile(parts(core) .. '/' .. name .. '_live.txt')
    if not t then return nil end
    local r = {}
    for line in t:gmatch('[^\r\n]+') do local k, v = line:match('^(.-)=(.*)$'); if k then r[k] = v end end
    if not r.updated then return nil end
    return r
end

local function status(r)
    if not r then return 'not reporting', { 0.96, 0.42, 0.42 }, false end
    local age = os.time() - (tonumber(r.updated) or 0)
    if r.state == 'stopped' then return 'stopped', { 0.97, 0.78, 0.35 }, false end
    if age <= 15 then return 'reporting', { 0.40, 0.86, 0.52 }, true end
    return string.format('not reporting (%ds)', age), { 0.96, 0.42, 0.42 }, false
end

local function scan(core)
    local names, seen = {}, {}
    local function add(n) n = tostring(n or ''); if n ~= '' and not seen[n:lower()] then seen[n:lower()] = true; names[#names + 1] = n end end
    -- you and your group now (as the bot watcher's own window does), and any toon whose live file is under
    -- 15 minutes old (one that just left the group or crashed shows as not reporting instead of vanishing)
    add(core.me())
    pcall(function()
        local mq = require('mq')
        for i = 1, tonumber(mq.TLO.Group.Members()) or 0 do
            local m = mq.TLO.Group.Member(i)
            local n = m and m.Name and m.Name()
            if n then add(n) end
        end
    end)
    for _, f in ipairs(core.listDir(parts(core))) do
        local n = f:match('^(.+)_live%.txt$')
        if n then
            local r = readLive(core, n)
            if r and os.time() - (tonumber(r.updated) or 0) < 900 then add(n) end
        end
    end
    local list, ok = {}, 0
    for _, n in ipairs(names) do
        local r = readLive(core, n)
        local s, c, good = status(r)
        if good then ok = ok + 1 end
        list[#list + 1] = { name = n, r = r, status = s, color = c, good = good }
    end
    st.list = list
    core.shared.bots = { ok = ok, total = #list }
end

local function tick(ctx)
    if os.time() >= st.next then st.next = os.time() + 3; pcall(scan, ctx.core) end
end

local function draw(ctx)
    local core = ctx.core
    local b = core.shared.bots or { ok = 0, total = 0 }
    if b.total > 0 and b.ok == b.total then ImGui.TextColored(0.40, 0.86, 0.52, 1, esc(core.withIcon('FA_CHECK_CIRCLE', string.format('All %d bot watchers are reporting.', b.total))))
    else ImGui.TextColored(0.96, 0.62, 0.30, 1, esc(core.withIcon('FA_EXCLAMATION_TRIANGLE', string.format('%d of %d reporting.', b.ok, b.total)))) end
    local rows = {}
    for _, t in ipairs(st.list) do
        local r = t.r
        local age = r and (os.time() - (tonumber(r.updated) or 0)) or nil
        rows[#rows + 1] = { t.name, t.status, (r and r.ini) and ((r.ini:find('^YES') and 'yes') or (r.ini:find('^NO') and 'no') or '?') or '-',
            age and (age .. 's ago') or '-', r and tostring(r.class or '') or '', r and tostring(r.combat or '') or '', r and (tostring(r.fights or 0) .. ' / ' .. tostring(r.deaths or 0)) or '',
            keys = { t.name:lower(), t.good and 0 or 1, nil, age or 1e9 }, colors = { nil, t.color }, entry = t }
    end
    if core.sortTable then
        core.sortTable.table('bt_tbl', { 'Toon', 'Status', 'Ini is today\'s', 'Last report', 'Class', 'Now', 'Fights / deaths' }, rows,
            { tips = { nil, 'Reporting: its file is under 15 seconds old.', 'Its ability lines match the inis delivered (the bot watcher\'s check).' } })
    end
    local missing = 0
    for i, t in ipairs(st.list) do
        if not t.good and t.name:lower() ~= core.me():lower() then
            missing = missing + 1
            if missing > 1 then ImGui.SameLine() end
            if ImGui.SmallButton(core.withIcon('FA_PLAY', 'Start ' .. t.name) .. '##bt_start' .. i) then
                core.sendTo(t.name, '/lua run EQmanager/dbw/watch bot'); st.msg = 'Starting the bot watcher on ' .. t.name .. '.'
            end
        end
    end
    if missing > 1 and ImGui.Button('Start all that are not reporting##bt_startall') then
        for _, t in ipairs(st.list) do if not t.good and t.name:lower() ~= core.me():lower() then core.sendTo(t.name, '/lua run EQmanager/dbw/watch bot') end end
        st.msg = 'Starting the bot watcher on every toon that is not reporting.'
    end
    if ImGui.SmallButton('Stop them all##bt_stopall') then core.send('/e3watch stop'); st.msg = 'Stopping every bot watcher.' end
    if st.msg ~= '' then ImGui.TextColored(0.52, 0.86, 0.62, 1, esc(st.msg)) end
    ImGui.TextDisabled('What each bot did, ability by ability: Toons > Bot watcher, and the Bot watcher report on DPS & bots.')
end

return {
    id = 'bots',
    label = 'Bots',
    group = 'DPS',
    icon = 'FA_USERS',
    order = 6,
    version = '1.34',
    draw = draw,
    tick = tick,
}
