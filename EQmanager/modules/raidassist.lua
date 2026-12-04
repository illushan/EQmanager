--[[
  Raid assist - choose E3's raid assist (RaidAssistPicker, built into Play).
  Lists the raid's members outside your own group (or everyone), and sets the RaidAssist variable as the
  picker does: /declare RaidAssist string outer (once), /e3varset RaidAssist <name>, /varset RaidAssist
  <name>, and says it in /rs if you want. E3 shares it when your ini has
  [E3BotsPublishData] RaidAssistName=${RaidAssist} - this tab tells you if that line is missing.
]]

local mq = require('mq')

local st = { names = {}, sel = 1, announce = true, all = false, msg = '', nextList = 0 }

local function esc(s) return (tostring(s or ''):gsub('%%', '%%%%')) end

local function load()
    local mine = {}
    pcall(function()
        mine[tostring(mq.TLO.Me.Name() or '')] = true
        for i = 0, tonumber(mq.TLO.Group.Members()) or 0 do
            local m = mq.TLO.Group.Member(i)
            if m and m.Name() then mine[tostring(m.Name())] = true end
        end
    end)
    local names = {}
    pcall(function()
        for i = 1, tonumber(mq.TLO.Raid.Members()) or 0 do
            local m = mq.TLO.Raid.Member(i)
            local n = m and m.Name() and tostring(m.Name())
            if n and (st.all or not mine[n]) then names[#names + 1] = n end
        end
    end)
    table.sort(names, function(a, b) return a:lower() < b:lower() end)
    st.names = names
    if st.sel > #names then st.sel = 1 end
end

local function current()
    local ok, v = pcall(function() return mq.parse('${If[${Defined[RaidAssist]},${RaidAssist},]}') end)
    return ok and tostring(v or '') or ''
end

local function set(core, who, everyone)
    local cmds = {}
    local okD, def = pcall(function() return mq.parse('${Defined[RaidAssist]}') end)
    if not okD or tostring(def) ~= 'TRUE' then cmds[#cmds + 1] = '/declare RaidAssist string outer' end
    cmds[#cmds + 1] = '/e3varset RaidAssist ' .. who
    cmds[#cmds + 1] = '/varset RaidAssist ' .. who
    for _, c in ipairs(cmds) do core.runHere(c) end
    if everyone then core.send('/declare RaidAssist string outer'); core.send('/e3varset RaidAssist ' .. who); core.send('/varset RaidAssist ' .. who) end
    if st.announce and who ~= 'NOBODY' then core.runHere(string.format('/rs FYI: I have just set my ~[RaidAssist]~ to: *[%s]* !!!', who)) end
    st.msg = 'RaidAssist is now ' .. who .. (everyone and ' (on every toon)' or '') .. '.'
end

-- does this toon's E3 ini publish it?
local function publishes(core)
    local dir = core.path('e3inis') or (core.configDir .. '/e3 Bot Inis')
    local p = nil
    local me = tostring(core.me()):lower()
    for _, f in ipairs(core.listDir(dir)) do
        local low = f:lower()
        if low:sub(1, #me + 1) == me .. '_' and low:find('%.ini$') and not low:find(' %(') then p = dir .. '/' .. f; break end
    end
    if not p then return nil, dir end
    local t = core.readFile(p)
    if not t then return nil, p end
    local inSec = false
    for line in (t .. '\n'):gmatch('([^\n]*)\n') do
        line = line:gsub('\r', '')
        local s = line:match('^%s*%[(.-)%]')
        if s then inSec = (s:lower() == 'e3botspublishdata (key/value)' or s:lower():find('^e3botspublishdata') ~= nil)
        elseif inSec and line:lower():find('^%s*raidassistname%s*=') then return true, p end
    end
    return false, p
end

local function draw(ctx)
    local core = ctx.core
    if os.clock() >= st.nextList then st.nextList = os.clock() + 3; pcall(load) end
    local cur = current()
    ImGui.TextColored(0.52, 0.86, 0.62, 1, esc(core.withIcon('FA_USER_PLUS', 'Raid assist now: ' .. (cur ~= '' and cur or '(not set)'))))
    local a = ImGui.Checkbox('Everyone in the raid (my group too)##ra_all', st.all); if type(a) == 'boolean' and a ~= st.all then st.all = a; pcall(load) end
    ImGui.SameLine()
    local b = ImGui.Checkbox('Say it in /rs##ra_say', st.announce); if type(b) == 'boolean' then st.announce = b end
    if #st.names == 0 then
        ImGui.TextDisabled('No raid members found (join a raid, or tick Everyone).')
    else
        ImGui.SetNextItemWidth(200)
        local n = ImGui.Combo('##ra_pick', st.sel, st.names, #st.names)
        if type(n) == 'number' and st.names[n] then st.sel = n end
        ImGui.SameLine()
        if ImGui.Button('Set it##ra_set') then set(core, st.names[st.sel], false) end
        ImGui.SameLine()
        if ImGui.Button('Set it on every toon##ra_setall') then set(core, st.names[st.sel], true) end
    end
    if ImGui.SmallButton('Nobody##ra_none') then set(core, 'NOBODY', false) end
    if st.msg ~= '' then ImGui.TextColored(0.52, 0.86, 0.62, 1, esc(st.msg)) end
    local okP, p = publishes(core)
    if okP == false then
        ImGui.TextColored(0.96, 0.78, 0.35, 1, 'Your E3 ini does not publish it yet. Add this line to [E3BotsPublishData (key/value)]:')
        ImGui.Text('    RaidAssistName=${RaidAssist}')
        ImGui.TextDisabled(esc(core.winPath(p) .. '  (E3 > E3 inis)'))
    elseif okP == true then
        ImGui.TextDisabled('Your E3 ini publishes it (RaidAssistName=${RaidAssist}).')
    end
end

return {
    id = 'raidassist',
    label = 'Raid assist',
    group = 'Play',
    icon = 'FA_USER_PLUS',
    order = 60,
    version = '1.30',
    draw = draw,
}
