--[[
  Home - everything EQmanager found, at a glance:
    - your folders (found, set by you, or missing - fix them in Files > Locations);
    - every toon it knows (from Setup, the E3 inis, the scans and the EQ logs)
      with what each one has: an E3 ini, a scan, an EQ log (size and when it
      was last written), UI settings, and whether it is in your group now;
    - how many Lua tools, plugins, macros, E3 inis and Database entries there are;
    - where each kind of job lives in the window.
]]

local mq = require('mq')

local st = { data = nil, nextRefresh = 0 }

local function trim(s) return (tostring(s or ''):gsub('^%s+', ''):gsub('%s+$', '')) end
local function esc(s) return (tostring(s or ''):gsub('%%', '%%%%')) end

local function getLfs()
    local ok, lfs = pcall(require, 'lfs')
    if ok and type(lfs) == 'table' then return lfs end
    return nil
end

local function attrs(path)
    local lfs = getLfs()
    if not (lfs and lfs.attributes) then return nil end
    local ok, a = pcall(lfs.attributes, path)
    return (ok and type(a) == 'table') and a or nil
end

local function fmtSize(n)
    n = math.floor(tonumber(n) or 0)
    if n < 1024 then return n .. ' B' end
    if n < 1048576 then return string.format('%.0f KB', n / 1024) end
    if n < 1073741824 then return string.format('%.1f MB', n / 1048576) end
    return string.format('%.2f GB', n / 1073741824)
end

local function ago(t)
    t = tonumber(t)
    if not t then return '?' end
    local s = os.time() - t
    if s < 120 then return 'just now' end
    if s < 7200 then return math.floor(s / 60) .. ' min ago' end
    if s < 172800 then return math.floor(s / 3600) .. ' h ago' end
    return math.floor(s / 86400) .. ' days ago'
end

local function gather(cfg, core)
    local D = { locs = {}, toons = {}, order = {}, counts = {} }
    for _, L in ipairs(core.locations or {}) do
        D.locs[#D.locs + 1] = { label = L.label, info = core.pathInfo(L.key) }
    end
    local function toon(name)
        local k = name:lower()
        if not D.toons[k] then
            D.toons[k] = { name = name }
            D.order[#D.order + 1] = k
        end
        return D.toons[k]
    end
    for _, t in ipairs(cfg.roster or {}) do
        if t.name and trim(t.name) ~= '' then toon(trim(t.name)).roster = true end
    end
    local suffix = trim(cfg.iniSuffix)
    local iniDir = core.path('e3inis')
    local inis = 0
    if iniDir then
        for _, f in ipairs(core.listDir(iniDir)) do
            if f:lower():match('%.ini$') then
                inis = inis + 1
                local base = (f:gsub('%.[iI][nN][iI]$', ''))
                if suffix ~= '' and base:sub(-#suffix):lower() == suffix:lower() then base = base:sub(1, #base - #suffix) end
                if not base:find('[%s_]') then toon(base).ini = true end
            end
        end
    end
    D.counts.inis = inis
    local general = 0
    local gdir = core.path('e3general')
    if gdir then
        for _, f in ipairs(core.listDir(gdir)) do if f:lower():match('%.ini$') then general = general + 1 end end
    end
    D.counts.general = general
    for _, f in ipairs(core.listDir(core.dumpDir() .. '/Scans')) do
        local who = f:match('^(.+)%.lua$')
        if who then
            local a = attrs(core.dumpDir() .. '/Scans/' .. f)
            toon(who).scan = a and a.modification or true
        end
    end
    local logs = core.path('gamelogs')
    if logs then
        for _, f in ipairs(core.listDir(logs)) do
            local who = f:match('^eqlog_([^_]+)_.*%.txt$')
            if who then
                local a = attrs(logs .. '/' .. f)
                local t = toon(who)
                t.log = { size = a and a.size or 0, time = a and a.modification }
            end
        end
    end
    local game = core.path('game')
    if game then
        for _, f in ipairs(core.listDir(game)) do
            local who = f:match('^UI_([^_]+)_.*%.ini$')
            if who and D.toons[who:lower()] then D.toons[who:lower()].ui = true end
        end
    end
    for _, n in ipairs(core.groupNames()) do
        local t = D.toons[n:lower()]
        if t then t.group = true end
    end
    table.sort(D.order, function(a, b)
        local ta, tb = D.toons[a], D.toons[b]
        if (ta.group or false) ~= (tb.group or false) then return ta.group == true end
        return a < b
    end)
    -- tools, plugins, macros, database
    local tools, running = 0, 0
    for _, name in ipairs(core.listDir(core.luaDir)) do
        if name:lower():match('%.lua$') or core.fileExists(core.luaDir .. '/' .. name .. '/init.lua') then tools = tools + 1 end
    end
    pcall(function()
        local pids = tostring(mq.TLO.Lua.PIDs() or '')
        for _ in pids:gmatch('%d+') do running = running + 1 end
    end)
    D.counts.tools, D.counts.running = tools, running
    local plugins, loaded = 0, 0
    local text = core.readFile(core.configDir .. '/MacroQuest.ini')
    if text then
        local inSec = false
        for line in (text .. '\n'):gmatch('([^\n]*)\n') do
            local sec = line:match('^%s*%[(.-)%]')
            if sec then
                inSec = sec:lower() == 'plugins'
            elseif inSec then
                local k = line:match('^%s*([^;=][^=]*)=')
                if k then
                    plugins = plugins + 1
                    local ok, v = pcall(function() return mq.TLO.Plugin(trim(k)).IsLoaded() end)
                    if ok and v == true then loaded = loaded + 1 end
                end
            end
        end
    end
    D.counts.plugins, D.counts.loaded = plugins, loaded
    local macros = 0
    local mdir = core.path('macros')
    if mdir then
        for _, f in ipairs(core.listDir(mdir)) do if f:lower():match('%.mac$') then macros = macros + 1 end end
    end
    D.counts.macros = macros
    D.counts.database = #(cfg.database or {})
    D.at = os.date('%H:%M:%S')
    return D
end

local function tick(ctx)
    local now = os.time()
    if now >= st.nextRefresh then
        st.nextRefresh = now + 30
        local ok, D = pcall(gather, ctx.cfg, ctx.core)
        if ok then st.data = D else st.err = tostring(D) end
    end
end

local function yes(b) return b and 'yes' or '-' end

-- Your group, live: each toon in its class colour and icon, with HP, mana and endurance bars (click a name to target it)
local BARS = nil
local function crewPanel(core)
    if core.lookOpt('crew') == false then return end
    if BARS == nil then
        local f = loadfile(core.scriptDir .. '/lib/bars.lua')
        local ok, m = false, nil
        if f then ok, m = pcall(f) end
        BARS = (ok and type(m) == 'table') and m or false
    end
    local B = BARS or nil
    local members = {}
    local function one(spawn, isMe)
        local r = {}
        pcall(function() r.name = spawn.CleanName and spawn.CleanName() or spawn.Name() end)
        if not r.name or r.name == '' then pcall(function() r.name = spawn.Name() end) end
        if not r.name or r.name == '' then return end
        pcall(function() r.cls = spawn.Class.ShortName() end)
        pcall(function() r.lvl = spawn.Level() end)
        pcall(function() r.hp = spawn.PctHPs() end)
        pcall(function() r.mana = spawn.PctMana() end)
        pcall(function() r.endu = spawn.PctEndurance() end)
        if not isMe then pcall(function() r.away = spawn.OtherZone() end) end
        members[#members + 1] = r
    end
    pcall(function()
        local n = tonumber(mq.TLO.Group.Members()) or 0
        for i = 0, n do
            local m = mq.TLO.Group.Member(i)
            if m and m() then one(m, i == 0) end
        end
    end)
    if #members == 0 then pcall(function() one(mq.TLO.Me, true) end) end
    if #members == 0 then return end
    ImGui.TextColored(0.52, 0.86, 0.62, 1, esc(core.withIcon('FA_USERS', 'Your group right now')))
    for i, r in ipairs(members) do
        ImGui.PushID('crew' .. i)
        if core.toonButton(r.name, r.cls, 'crew_t' .. i, false) then core.runHere('/target ' .. r.name) end
        if ImGui.IsItemHovered() then ImGui.SetTooltip(esc(string.format('%s, level %s %s. Click to target.', r.name, tostring(r.lvl or '?'), tostring(r.cls or '')))) end
        if B then
            local hp = tonumber(r.hp)
            ImGui.SameLine(150)
            if r.away then
                ImGui.TextDisabled('in another zone')
            elseif hp then
                local col = (hp < 35 and B.RED) or (hp < 70 and B.ORANGE) or B.GREEN
                B.bar(hp / 100, 170, 12, col, string.format('HP %d%%', hp))
                local mana = tonumber(r.mana)
                if mana and mana > 0 then ImGui.SameLine(); B.bar(mana / 100, 130, 12, B.BLUE, string.format('Mana %d%%', mana)) end
                local endu = tonumber(r.endu)
                if endu and endu > 0 then ImGui.SameLine(); B.bar(endu / 100, 110, 12, { 0.85, 0.72, 0.25 }, string.format('End %d%%', endu)) end
            end
        end
        ImGui.PopID()
    end
    ImGui.Separator()
end

-- the best suggestions across every toon (worked out in Toons every 30 seconds)
local function suggestPanel(core, cfg)
    local all = core.shared.suggestions
    local LV = core.shared.suggestLevels
    if type(all) ~= 'table' or not LV then return end
    local rows = {}
    for _, t in ipairs(all) do
        for _, g in ipairs(t.list or {}) do
            if g.level ~= 'idea' or cfg.home.ideas then rows[#rows + 1] = { toon = t, g = g } end
        end
    end
    local RANK = { ['do'] = 1, look = 2, idea = 3 }
    table.sort(rows, function(a, b) return RANK[a.g.level] < RANK[b.g.level] end)
    ImGui.TextColored(0.52, 0.86, 0.62, 1, esc(core.withIcon('FA_LIGHTBULB_O', string.format('Suggestions for your crew (%d)', #rows))))
    if #rows == 0 then ImGui.TextDisabled('Nothing to suggest right now - or no scans yet (Toons > Scan "Send to").'); ImGui.Separator(); return end
    local max = tonumber(cfg.home.maxSuggest) or 8
    for i, r in ipairs(rows) do
        if i > max then ImGui.TextDisabled(esc(string.format('... and %d more in Toons > Suggestions.', #rows - max))); break end
        ImGui.PushID('sg' .. i)
        local L = LV[r.g.level] or LV.idea
        if core.toonButton(r.toon.name, r.toon.class, 'sg_t' .. i, false) then
            core.shared.toonsPick, core.shared.toonsView = r.toon.name, r.g.view or 'Suggestions'
            core.goTab('toons')
        end
        if ImGui.IsItemHovered() then ImGui.SetTooltip('Open this toon in Toons.') end
        ImGui.SameLine()
        ImGui.TextColored(L.color[1], L.color[2], L.color[3], 1, esc(core.withIcon(L.icon, '')))
        ImGui.SameLine()
        ImGui.Text(esc(r.g.text))
        if ImGui.IsItemHovered() then ImGui.SetTooltip(esc(r.g.why)) end
        ImGui.PopID()
    end
    ImGui.Separator()
end

local function draw(ctx)
    local core, cfg = ctx.core, ctx.cfg
    if type(cfg.home) ~= 'table' then cfg.home = {} end
    local H = cfg.home
    if H.crew ~= false then pcall(crewPanel, core) end
    if H.suggest ~= false then pcall(suggestPanel, core, cfg) end
    -- what Home shows (your choice)
    if ImGui.CollapsingHeader(core.withIcon('FA_SLIDERS', 'Customize Home') .. '###ov_custom') then
        local function tick(label, key, default, tip)
            local v = H[key]; if v == nil then v = default end
            local nv = ImGui.Checkbox(label .. '##ov_' .. key, v)
            if type(nv) == 'boolean' and nv ~= v then H[key] = nv; core.markDirty() end
            if tip and ImGui.IsItemHovered() then ImGui.SetTooltip(tip) end
        end
        tick('Your group, live', 'crew', true, 'Each toon with HP, mana and endurance bars.')
        ImGui.SameLine()
        tick('Suggestions', 'suggest', true, 'The most useful suggestions across your toons.')
        ImGui.SameLine()
        tick('Ideas too', 'ideas', false, 'Also the smaller ideas (skills to raise, scans to redo).')
        ImGui.SameLine()
        tick('Everything EQmanager found', 'found', true, 'Your folders, tools and plugins, below.')
        ImGui.SetNextItemWidth(110)
        local mx = ImGui.InputInt('Suggestions to show##ov_max', tonumber(H.maxSuggest) or 8)
        if type(mx) == 'number' and mx ~= (tonumber(H.maxSuggest) or 8) then H.maxSuggest = math.max(1, math.min(40, mx)); core.markDirty() end
    end
    if H.found == false then return end
    local D = st.data
    if st.err then ImGui.TextColored(0.96, 0.46, 0.46, 1, esc(st.err)) end
    if not D then
        ImGui.TextDisabled('Gathering...')
        return
    end
    ImGui.TextDisabled(esc('Everything EQmanager found, as of ' .. D.at .. '.'))
    ImGui.SameLine()
    if ImGui.SmallButton('Look again##ov_refresh') then st.nextRefresh = 0 end
    local e3 = core.e3State()
    ImGui.Text(esc('Talking to your other toons through ' .. core.networkLabel() .. '.  E3 here: ' ..
        (e3 == 'running' and 'running' or (e3 == 'paused' and 'paused' or 'not answering')) .. '.'))
    if ImGui.IsItemHovered() then ImGui.SetTooltip('Change it in Setup (Auto uses E3 when it answers, then DanNet, then EQBC).') end

    local open = (ImGuiTreeNodeFlags and ImGuiTreeNodeFlags.DefaultOpen) or 0
    if ImGui.CollapsingHeader('Your folders###ov_locs', open) then
        local missing = 0
        for _, l in ipairs(D.locs) do
            local i = l.info
            if i.ok then
                ImGui.TextColored(0.52, 0.86, 0.62, 1, esc('found  '))
            elseif i.path and i.exists then
                ImGui.TextColored(0.96, 0.78, 0.35, 1, esc('check  '))
            else
                ImGui.TextColored(0.96, 0.46, 0.46, 1, esc('missing'))
                missing = missing + 1
            end
            ImGui.SameLine()
            ImGui.Text(esc(l.label))
            ImGui.SameLine()
            ImGui.TextDisabled(esc(i.path and core.winPath(i.path) or 'not found'))
        end
        if missing > 0 then ImGui.TextColored(0.96, 0.78, 0.35, 1, 'Set the missing ones in Files > Locations.') end
    end

    if ImGui.CollapsingHeader(string.format('Your toons (%d)###ov_toons', #D.order), open) then
        ImGui.TextDisabled('toon            E3 ini   scan   EQ log                          UI file  in group')
        for i, k in ipairs(D.order) do
            local t = D.toons[k]
            local scan = (type(t.scan) == 'number') and ago(t.scan) or (t.scan and 'yes' or '-')
            local log = t.log and (fmtSize(t.log.size) .. ', ' .. ago(t.log.time)) or '-'
            local line = string.format('%-15s %-8s %-6s %-31s %-8s %s', t.name, yes(t.ini), scan, log, yes(t.ui), yes(t.group))
            if t.group then ImGui.TextColored(0.52, 0.86, 0.62, 1, esc(line)) else ImGui.Text(esc(line)) end
            if i >= 40 then
                ImGui.TextDisabled(esc(string.format('... and %d more', #D.order - i)))
                break
            end
        end
        ImGui.TextDisabled('No scan yet? Play > Database > Scan. No EQ log? Type /log on in game on that toon.')
    end

    if ImGui.CollapsingHeader('At a glance###ov_counts', open) then
        local c = D.counts
        ImGui.Text(esc(string.format('Lua tools: %d (%d scripts running)', c.tools, c.running)))
        ImGui.Text(esc(string.format('Plugins: %d listed, %d loaded', c.plugins, c.loaded)))
        ImGui.Text(esc(string.format('Macros: %d', c.macros)))
        ImGui.Text(esc(string.format('E3 inis: %d toon files, %d general files', c.inis, c.general)))
        ImGui.Text(esc(string.format('Database entries: %d', c.database)))
        ImGui.Text(esc('Dump folder: ' .. core.winPath(core.dumpDir())))
        local dw = core.dumpWarning()
        if dw then ImGui.TextColored(0.96, 0.78, 0.35, 1, esc(dw)) end
    end

    if ImGui.CollapsingHeader('Where things are###ov_map') then
        ImGui.TextWrapped('Play: commands, burns, switches and the Database of everything your toons can use.')
        ImGui.TextWrapped('E3 inis: every toon\'s E3 ini and the general E3 files, to read and change safely.')
        ImGui.TextWrapped('Tools: your Lua tools (run, commands, settings), plugins and macros.')
        ImGui.TextWrapped('Files: where your folders are, browsing and scanning folders, and the report.')
        ImGui.TextWrapped('Setup: your toons, which tabs show, colour and text size.')
    end
end

return {
    id = 'overview',
    label = 'Home',
    group = 'Home',
    order = 1,
    version = '1.6',
    draw = draw,
    tick = tick,
}
