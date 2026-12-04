--[[
  Lua tools - every Lua tool in your lua folder, run and tuned from here.

  Pick a tool and you get:
    - Start, Stop and Restart (on this toon), and whether it is running;
    - its slash commands as buttons, read from its own code, with the extra
      words its code mentions (like /ezburns scan) as more buttons;
    - its settings files, found by reading its code and the config folder,
      in an editor: Lua settings as ticks, numbers and text; ini settings
      line by line. Every save backs the old file up first, and
      "Stop, save and start again" makes sure the tool picks the change up
      and does not save its old settings over yours.

  Each tool still runs as its own script (MacroQuest runs every Lua tool on
  its own); EQmanager is the one place to control them all.
]]

local mq = require('mq')

local st = {
    tools = {}, nextList = 0, running = {}, extra = {}, nextStatus = 0, statusOk = nil,
    sel = 1, info = {}, analyzePending = nil,
    args = '', toTarget = false, msg = '',
    setSel = {}, panels = {}, tables = {},
    seq = nil,                      -- stop -> save -> start, run a step at a time in tick
}

local function trim(s) return (tostring(s or ''):gsub('^%s+', ''):gsub('%s+$', '')) end
local function esc(s) return (tostring(s or ''):gsub('%%', '%%%%')) end

-- what kind of tool it is (the launchers' idea: tools in groups), and the ones EQmanager has built in
local KIND = {
    fishing = 'Gathering', forage = 'Gathering', autoforage = 'Gathering',
    handins = 'Turn-ins & trade', barterhandin = 'Turn-ins & trade', nightveil = 'Turn-ins & trade', ezinventory = 'Turn-ins & trade',
    guildbankmaint = 'Turn-ins & trade', guildbankmaintainance = 'Turn-ins & trade', gambler = 'Turn-ins & trade',
    luachase = 'Movement & pulling', chase = 'Movement & pulling', bardkite = 'Movement & pulling', adventuretime = 'Movement & pulling',
    clue = 'Missions & quests', lazclue = 'Missions & quests', laznewb = 'Missions & quests',
    keeptoonbuffed = 'Buffs & healing', buffhealer = 'Buffs & healing',
    turbo = 'Loot & gear', turboloot = 'Loot & gear', turbogear = 'Loot & gear', turbogear_bg = 'Loot & gear', turbowares = 'Loot & gear',
    lazbisalt = 'Loot & gear', lazbis = 'Loot & gear', sync_turboloot_toe3 = 'Loot & gear', stocking = 'Loot & gear', squire = 'Loot & gear',
    npcspawnlog = 'Spawns & targets', mobmonitor = 'Spawns & targets', e3hunter_target_logger = 'Spawns & targets', turbomobs = 'Spawns & targets',
    raidassistpicker = 'Raid',
    mychat = 'Chat & HUD', boxhud = 'Chat & HUD', buttonmaster = 'Chat & HUD', clickylist = 'Chat & HUD', focuseffects = 'Chat & HUD', debuffwatch = 'Chat & HUD',
    launch_lua_menu = 'Launchers', launch_lua_menu2 = 'Launchers', menu_bar = 'Launchers', pluginmanager = 'Launchers',
}
local KIND_ORDER = { 'Gathering', 'Turn-ins & trade', 'Movement & pulling', 'Missions & quests', 'Buffs & healing', 'Loot & gear',
    'Spawns & targets', 'Raid', 'Chat & HUD', 'Launchers', 'Other' }
local BUILT_IN = {
    debuffwatch = 'DPS & bots > Debuffs', npcspawnlog = 'Maps > Spawn watch', mobmonitor = 'Maps > Spawn watch',
    e3hunter_target_logger = 'Maps > Nav to (e3Hunter spots)', raidassistpicker = 'Play > Raid assist', sync_turboloot_toe3 = 'E3 > Loot sync',
    pluginmanager = 'Tools > Plugins', launch_lua_menu = 'Tools > Lua tools', launch_lua_menu2 = 'Tools > Lua tools', menu_bar = 'Tools > Lua tools',
    focuseffects = 'Toons > Focus effects', nightveil = 'Tools > Turn-ins', ezinventory = 'Inventory', clickylist = 'Toons > Clickies',
    lazbisalt = 'BiS', lazbis = 'BiS', laznewb = 'BiS > Epics (reads its files)',
}
local WARN = { keeptoonbuffed = 'E3 buffs and heals too - run one or the other, or they fight over the same spells.' }
local function kindOf(name) return KIND[tostring(name):lower()] or 'Other' end

local lib = {}
local function getLib(core, name)
    if lib[name] == nil then
        local f = loadfile(core.scriptDir .. '/lib/' .. name .. '.lua')
        local ok, m = false, nil
        if f then ok, m = pcall(f) end
        lib[name] = (ok and type(m) == 'table') and m or false
    end
    return lib[name] or nil
end

local function isRunning(status)
    status = tostring(status or ''):upper()
    return status == 'RUNNING' or status == 'PAUSED'
end

local function readRunning()
    local running, names = {}, {}
    local ok = pcall(function()
        local pids = tostring(mq.TLO.Lua.PIDs() or '')
        for pid in pids:gmatch('%d+') do
            local info = mq.TLO.Lua.Script(tonumber(pid))
            local n = info.Name()
            if type(n) == 'string' and n ~= '' then
                running[n:lower()] = tostring(info.Status() or 'RUNNING')
                names[#names + 1] = n
            end
        end
        if #names == 0 then error('no running scripts reported') end
    end)
    return ok, running, names
end

local function note(core, name)
    local notes = core.personal and core.personal.scriptNotes
    if type(notes) ~= 'table' then return '' end
    return trim(notes[name:lower()] or notes[name] or '')
end

---------------------------------------------------------------------------
-- Lua settings: a table shown as rows you can change
---------------------------------------------------------------------------
local function countKeys(t)
    local n = 0
    for _ in pairs(t) do n = n + 1 end
    return n
end

local function flatten(t, depth, prefix, out, budget)
    local keys = {}
    for k in pairs(t) do keys[#keys + 1] = k end
    table.sort(keys, function(a, b)
        local ta, tb = type(a), type(b)
        if ta ~= tb then return ta == 'number' end
        if ta == 'number' then return a < b end
        return tostring(a):lower() < tostring(b):lower()
    end)
    for _, k in ipairs(keys) do
        if #out >= budget then return end
        local v = t[k]
        local label = (type(k) == 'number') and ('[' .. k .. ']') or tostring(k)
        local path = (prefix == '') and label or (prefix .. '.' .. label)
        if type(v) == 'table' then
            out[#out + 1] = { kind = 'table', depth = depth, label = label, path = path, count = countKeys(v) }
            if depth < 8 then flatten(v, depth + 1, path, out, budget) end
        else
            out[#out + 1] = { kind = type(v), depth = depth, label = label, path = path, parent = t, key = k }
        end
    end
end

local function openTable(core, path)
    local T = { path = path, msg = '', err = '', search = '', numText = {}, dirty = false, okNoNotes = false }
    local text = core.readFile(path) or ''
    T.hasNotes = text:find('%-%-') ~= nil
    local data, err = core.loadData(path)
    if type(data) ~= 'table' then
        T.err = 'Could not read it as Lua settings: ' .. tostring(err)
        return T
    end
    T.data = data
    T.rows = {}
    flatten(data, 0, '', T.rows, 2000)
    T.loadedTime = core.modTime(path)
    return T
end

local function saveTable(core, tool, T)
    local ok, info = core.saveTable(T.path, T.data, 'Tool settings/' .. tool.name)
    if ok then
        T.dirty = false
        T.loadedTime = core.modTime(T.path)
        T.msg = 'Saved at ' .. os.date('%H:%M:%S') .. (info and ('. The copy from before is in ' .. core.winPath(info)) or '.')
        T.err = ''
        core.log('Saved ' .. core.winPath(T.path))
    else
        T.err = tostring(info)
    end
    return ok
end

local function drawTable(core, tool, T, running)
    if T.err ~= '' then ImGui.TextColored(0.96, 0.46, 0.46, 1, esc(T.err)) end
    if not T.data then return end
    if T.dirty then
        ImGui.TextColored(0.96, 0.78, 0.35, 1, 'Unsaved changes.')
    else
        ImGui.TextDisabled('No unsaved changes.')
    end
    local canSave = (not T.hasNotes) or T.okNoNotes
    ImGui.SameLine()
    if ImGui.SmallButton('Save##tb_save') and canSave then saveTable(core, tool, T) end
    ImGui.SameLine()
    if ImGui.SmallButton('Stop, save and start again##tb_seq') and canSave then
        st.seq = { tool = tool, phase = 'stop', at = os.time(), save = function() return saveTable(core, tool, T) end }
    end
    ImGui.SameLine()
    if ImGui.SmallButton('Discard changes##tb_discard') then
        local fresh = openTable(core, T.path)
        for k, v in pairs(fresh) do T[k] = v end
    end
    local _, backup = core.backupFor(T.path, 'Tool settings/' .. tool.name)
    if core.fileExists(backup) then
        ImGui.SameLine()
        if ImGui.SmallButton('Put back the copy from before my last save##tb_restore') then
            local text = core.readFile(backup)
            local f = text and io.open(T.path, 'wb')
            if f then
                f:write(text)
                f:close()
                local fresh = openTable(core, T.path)
                for k, v in pairs(fresh) do T[k] = v end
                T.msg = 'Put back the copy from before your last save.'
            end
        end
    end
    if running then
        ImGui.TextColored(0.96, 0.78, 0.35, 1, esc(tool.name .. ' is running: it may save its own settings over yours. Use "Stop, save and start again".'))
    end
    if T.hasNotes then
        local v = ImGui.Checkbox('This file has notes (-- comments) in it. Saving writes the values back without them - that is fine##tb_notes', T.okNoNotes)
        if type(v) == 'boolean' then T.okNoNotes = v end
    end
    if T.msg ~= '' then ImGui.TextColored(0.52, 0.86, 0.62, 1, esc(T.msg)) end
    ImGui.SetNextItemWidth(200)
    T.search = ImGui.InputText('Search##tb_search', T.search) or T.search
    local needle = trim(T.search):lower()
    local shown = 0
    for i, r in ipairs(T.rows) do
        if needle == '' or r.path:lower():find(needle, 1, true) then
            shown = shown + 1
            if shown > 400 then
                ImGui.TextDisabled('Showing the first 400 - search to find the rest.')
                break
            end
            ImGui.PushID('tr' .. i)
            local ok, err = pcall(function()
                local pad = string.rep('   ', r.depth)
                if r.kind == 'table' then
                    ImGui.TextDisabled(esc(pad .. r.label .. string.format('  (%d)', r.count)))
                    return
                end
                ImGui.Text(esc(pad .. r.label))
                ImGui.SameLine()
                local cur = r.parent[r.key]
                if r.kind == 'boolean' then
                    local v = ImGui.Checkbox('##b', cur == true)
                    if type(v) == 'boolean' and v ~= cur then r.parent[r.key] = v; T.dirty = true end
                elseif r.kind == 'number' then
                    ImGui.SetNextItemWidth(140)
                    local txt = T.numText[i] or tostring(cur)
                    local nt = ImGui.InputText('##n', txt) or txt
                    if nt ~= txt then
                        T.numText[i] = nt
                        local num = tonumber(nt)
                        if num then r.parent[r.key] = num; T.dirty = true end
                    end
                    if T.numText[i] and not tonumber(T.numText[i]) then
                        ImGui.SameLine()
                        ImGui.TextColored(0.96, 0.46, 0.46, 1, 'not a number - not changed')
                    end
                elseif r.kind == 'string' then
                    ImGui.SetNextItemWidth(-1)
                    local nv = ImGui.InputText('##s', cur)
                    if type(nv) == 'string' and nv ~= cur then r.parent[r.key] = nv; T.dirty = true end
                else
                    ImGui.TextDisabled(esc('(' .. r.kind .. ')'))
                end
            end)
            if not ok then ImGui.TextColored(0.96, 0.46, 0.46, 1, esc(tostring(err))) end
            ImGui.PopID()
        end
    end
    if #T.rows == 0 then ImGui.TextDisabled('This file holds no settings.') end
end

---------------------------------------------------------------------------
-- Background work
---------------------------------------------------------------------------
local function tick(ctx)
    local core = ctx.core
    local now = os.time()
    local TI = getLib(core, 'toolinfo')
    if now >= st.nextList and TI then
        st.nextList = now + 30
        st.tools = TI.list(core)
        if st.sel > #st.tools then st.sel = 1 end
    end
    if now >= st.nextStatus then
        st.nextStatus = now + 2
        local ok, running, names = readRunning()
        if not ok then
            running, names = {}, {}
            for _, t in ipairs(st.tools) do
                local okS, s = pcall(function() return mq.TLO.Lua.Script(t.name).Status() end)
                if okS and type(s) == 'string' and s ~= '' then running[t.name:lower()] = s end
            end
        end
        st.running, st.statusOk = running, ok
        local known = {}
        for _, t in ipairs(st.tools) do known[t.name:lower()] = true end
        st.extra = {}
        for _, n in ipairs(names) do
            if not known[n:lower()] then st.extra[#st.extra + 1] = n end
        end
    end
    if st.analyzePending and TI then
        local tool = st.analyzePending
        st.analyzePending = nil
        local ok, info = pcall(TI.analyze, core, tool)
        info = ok and info or { commands = {}, hints = {}, settings = {}, files = {}, err = tostring(info) }
        -- the settings files its profile names (from the tool's own code), when they exist
        local TP = getLib(core, 'toolprofiles')
        local prof = TP and TP.find(tool.name)
        if prof then
            local seen = {}
            for _, x in ipairs(info.settings) do seen[tostring(x.path):lower()] = true end
            local dir = (tool.kind == 'folder') and tool.path or core.luaDir
            for _, f in ipairs(prof.files or {}) do
                local path = TP.expand(core, f.path, dir)
                if not seen[path:lower()] and core.fileExists(path) and not core.isDir(path) then
                    local low = path:lower()
                    local kind = (low:match('%.ini$') and 'ini') or (low:match('%.lua$') and 'lua') or 'text'
                    table.insert(info.settings, 1, { name = path:match('([^/\\]+)$') or path, path = path, kind = kind, why = f.what })
                    seen[low] = true
                end
            end
        end
        st.info[tool.name:lower()] = info
    end
    -- stop -> save -> start
    local q = st.seq
    if q then
        local name = q.tool.name
        if q.phase == 'stop' then
            q.wasRunning = isRunning(st.running[name:lower()])
            if q.wasRunning then core.runHere('/lua stop ' .. name) end
            q.phase, q.at = 'save', now
        elseif q.phase == 'save' and now - q.at >= 2 then
            local ok = q.save()
            q.phase, q.at = ok and 'start' or 'done', now
            if not ok then st.msg = 'The save did not work, so ' .. name .. ' was not started again.' end
        elseif q.phase == 'start' then
            if q.wasRunning or q.forceStart then
                core.runHere('/lua run ' .. name)
                st.msg = q.restartOnly and ('Restarted ' .. name .. '.') or ('Stopped ' .. name .. ', saved its settings and started it again.')
            else
                st.msg = 'Saved. ' .. name .. ' was not running, so it was left stopped.'
            end
            core.log(st.msg)
            st.seq, st.nextStatus = nil, 0
        elseif q.phase == 'done' then
            st.seq = nil
        end
    end
end

---------------------------------------------------------------------------
-- Drawing
---------------------------------------------------------------------------
local function runCmd(core, cmd)
    cmd = trim(cmd)
    if cmd == '' then return end
    if st.toTarget then core.send(cmd) else core.runHere(cmd) end
    st.msg = (st.toTarget and ('Sent to ' .. core.targetLabel() .. ': ') or 'Ran: ') .. cmd
end

local function drawCommands(core, tool, info)
    if #info.commands == 0 then
        ImGui.TextDisabled('Its code has no slash commands (it may only have a window).')
        return
    end
    ImGui.SetNextItemWidth(220)
    st.args = ImGui.InputText('Words to add after the command##tl_args', st.args) or st.args
    local v = ImGui.Checkbox('Send to "Send to" instead of running it here##tl_totarget', st.toTarget)
    if type(v) == 'boolean' then st.toTarget = v end
    local n = 0
    for ci, cmd in ipairs(info.commands) do
        local list = { cmd }
        for _, h in ipairs(info.hints[cmd] or {}) do list[#list + 1] = h end
        for hi, c in ipairs(list) do
            if n % 4 ~= 0 then ImGui.SameLine() end
            n = n + 1
            if ImGui.SmallButton(c .. '##tl_c' .. ci .. '_' .. hi) then
                local full = c
                if trim(st.args) ~= '' then full = c .. ' ' .. trim(st.args) end
                runCmd(core, full)
            end
        end
    end
    ImGui.TextDisabled('The extra buttons are words its code writes after the command. Try them once.')
end

local function drawSettings(cfg, core, tool, info, running)
    if tool.name:lower() == core.folder:lower() then
        ImGui.TextDisabled('This is EQmanager itself - its settings are in the other tabs.')
        return
    end
    if #info.settings == 0 then
        ImGui.TextDisabled('No settings files found for it. If it has some, they may be named in a way EQmanager cannot see.')
        return
    end
    local key = tool.name:lower()
    local names = {}
    for i, s in ipairs(info.settings) do
        local P = st.panels[s.path] or st.tables[s.path]
        local dirty = P and (P.dirty or (P.doc and P.doc.dirty))
        names[i] = s.name .. (dirty and ' (unsaved)' or '')
    end
    local sel = st.setSel[key] or 1
    if sel > #names then sel = 1 end
    ImGui.SetNextItemWidth(300)
    local ns = ImGui.Combo('Settings file##tl_setfile', sel, names, #names)
    if type(ns) == 'number' and names[ns] then sel = ns end
    st.setSel[key] = sel
    local s = info.settings[sel]
    ImGui.SameLine()
    if ImGui.SmallButton('Show it in Explorer##tl_showset') then core.showFile(s.path) end
    ImGui.TextDisabled(esc(core.winPath(s.path) .. '   (' .. s.why .. ')'))
    if s.kind == 'lua' then
        local T = st.tables[s.path]
        if not T then T = openTable(core, s.path); st.tables[s.path] = T end
        drawTable(core, tool, T, running)
    elseif s.kind == 'ini' then
        local IP = getLib(core, 'inipanel')
        if not IP then ImGui.TextColored(0.96, 0.46, 0.46, 1, 'lib/inipanel.lua is missing.'); return end
        local P = st.panels[s.path]
        if not P then
            P = IP.new(core, s.path, { backupWhere = 'Tool settings/' .. tool.name })
            st.panels[s.path] = P
        end
        if running then
            ImGui.TextColored(0.96, 0.78, 0.35, 1, esc(tool.name .. ' is running: it may save its own settings over yours.'))
            if ImGui.SmallButton('Stop, save and start again##tl_iniseq') then
                st.seq = { tool = tool, phase = 'stop', at = os.time(), save = function() return IP.save(P, core, true) end }
            end
        end
        IP.draw(P, core)
    else
        local text = core.readFile(s.path, 4000) or '(could not read it)'
        ImGui.TextDisabled('This kind of file is shown, not changed here:')
        ImGui.TextWrapped(esc(text))
    end
end

local function drawTool(cfg, core, tool)
    local key = tool.name:lower()
    local status = st.running[key]
    local on = isRunning(status)
    local isSelf = key == core.folder:lower()
    if on or isSelf then
        ImGui.TextColored(0.52, 0.86, 0.62, 1, esc(tool.name .. '  -  running'))
    else
        ImGui.Text(esc(tool.name .. '  -  stopped'))
    end
    if not isSelf then
        ImGui.SameLine()
        if on then
            if ImGui.SmallButton('Stop##tl_stop') then core.runHere('/lua stop ' .. tool.name); st.nextStatus = 0 end
            ImGui.SameLine()
            if ImGui.SmallButton('Restart##tl_restart') then
                st.seq = { tool = tool, phase = 'stop', at = os.time(), save = function() return true end, forceStart = true, restartOnly = true }
            end
        else
            if ImGui.SmallButton('Start##tl_start') then core.runHere('/lua run ' .. tool.name); st.nextStatus = 0 end
        end
    end
    if not isSelf then
        ImGui.SameLine()
        if ImGui.SmallButton('Start on every toon##tl_startall') then core.send('/lua run ' .. tool.name); st.msg = 'Starting ' .. tool.name .. ' on every toon.' end
        ImGui.SameLine()
        if ImGui.SmallButton('Stop on every toon##tl_stopall') then core.send('/lua stop ' .. tool.name); st.msg = 'Stopping ' .. tool.name .. ' on every toon.' end
        local roster = core.rosterNames and core.rosterNames() or {}
        if #roster > 0 then
            ImGui.SameLine()
            ImGui.TextDisabled('Start on:')
            for i, n in ipairs(roster) do
                if tostring(n):lower() ~= core.me():lower() then
                    ImGui.SameLine()
                    if ImGui.SmallButton(esc(n) .. '##tl_on' .. i) then core.sendTo(n, '/lua run ' .. tool.name); st.msg = 'Starting ' .. tool.name .. ' on ' .. n .. '.' end
                end
            end
        end
    end
    local bi, wn = BUILT_IN[key], WARN[key]
    if bi then ImGui.TextColored(0.52, 0.86, 0.62, 1, esc('EQmanager has this built in: ' .. bi .. ' (no need to run it as well).')) end
    if wn then ImGui.TextColored(0.96, 0.78, 0.35, 1, esc(wn)) end
    ImGui.SameLine()
    if ImGui.SmallButton('Open its folder##tl_open') then
        if tool.kind == 'folder' then core.openFolder(tool.path) else core.showFile(tool.path) end
    end
    -- start it at login (MacroQuest's ingame.cfg / <server>_<Toon>.cfg), on or off
    local AS = getLib(core, 'autostart')
    if AS then
        local TPa = getLib(core, 'toolprofiles')
        local okA, m = pcall(AS.draw, core, cfg, tool.name, TPa and TPa.find(tool.name), 'tl')
        if okA and m then st.asMsg = m elseif not okA then st.asMsg = tostring(m) end
        if st.asMsg then ImGui.TextColored(0.52, 0.86, 0.62, 1, esc(st.asMsg)) end
    end
    local n = note(core, tool.name)
    if n ~= '' then ImGui.TextDisabled(esc(n)) end
    local TP = getLib(core, 'toolprofiles')
    local prof = TP and TP.find(tool.name)
    if prof then
        ImGui.TextWrapped(esc(prof.what))
        ImGui.TextDisabled(esc(prof.runsText))
        if ImGui.SmallButton('Its commands, explained (Tools > Favorites)##tl_fav') then core.goTab('favorites') end
    end
    if ImGui.SmallButton(core.withIcon('FA_CAMERA', 'Capture everything about it') .. '##tl_capture') then
        core.shared.captureNow = tool.name
        core.goTab('captures')
    end
    if ImGui.IsItemHovered() then ImGui.SetTooltip('Copies its code and settings to <dump folder>\\Lua captures, with one readable file for the AI.') end
    if st.msg ~= '' then ImGui.TextColored(0.52, 0.86, 0.62, 1, esc(st.msg)) end
    if st.seq then ImGui.TextColored(0.96, 0.78, 0.35, 1, esc('Working on ' .. st.seq.tool.name .. ' (stop, save, start)...')) end

    local info = st.info[key]
    if not info then
        if not st.analyzePending then st.analyzePending = tool end
        ImGui.TextDisabled('Reading its code...')
        return
    end
    if info.err then ImGui.TextColored(0.96, 0.46, 0.46, 1, esc('Could not read its code: ' .. info.err)) end
    if ImGui.SmallButton('Read its code again##tl_reread') then st.info[key] = nil end
    ImGui.SameLine()
    ImGui.TextDisabled(esc(string.format('%d code files, %d KB', info.codeFiles or 0, math.floor((info.codeBytes or 0) / 1024))))

    local open = (ImGuiTreeNodeFlags and ImGuiTreeNodeFlags.DefaultOpen) or 0
    if ImGui.CollapsingHeader(string.format('Commands (%d)###tl_h_cmds', #info.commands), open) then
        ImGui.PushID('tl_cmds')
        local ok, err = pcall(drawCommands, core, tool, info)
        if not ok then ImGui.TextColored(0.96, 0.46, 0.46, 1, esc(tostring(err))) end
        ImGui.PopID()
    end
    if ImGui.CollapsingHeader(string.format('Settings (%d)###tl_h_set', #info.settings), open) then
        ImGui.PushID('tl_set')
        local ok, err = pcall(drawSettings, cfg, core, tool, info, on)
        if not ok then ImGui.TextColored(0.96, 0.46, 0.46, 1, esc(tostring(err))) end
        ImGui.PopID()
    end
    if tool.kind == 'folder' and ImGui.CollapsingHeader(string.format('Files in its folder (%d)###tl_h_files', #info.files)) then
        ImGui.TextWrapped(esc(table.concat(info.files, ', ')))
    end
end

local function draw(ctx)
    local cfg, core = ctx.cfg, ctx.core
    if core.shared.toolSelect then
        for i, t in ipairs(st.tools) do
            if t.name:lower() == tostring(core.shared.toolSelect):lower() then st.sel = i end
        end
        core.shared.toolSelect = nil
    end
    if #st.tools == 0 then
        ImGui.TextDisabled('Looking in your lua folder...')
        return
    end
    local names = {}
    for i, t in ipairs(st.tools) do
        local on = isRunning(st.running[t.name:lower()]) or t.name:lower() == core.folder:lower()
        names[i] = t.name .. (on and '  (running)' or '')
    end
    ImGui.SetNextItemWidth(260)
    local ns = ImGui.Combo('Tool##tl_pick', st.sel, names, #names)
    if type(ns) == 'number' and st.tools[ns] then st.sel = ns end
    ImGui.SameLine()
    if ImGui.SmallButton('Look again##tl_refresh') then st.nextList, st.nextStatus = 0, 0; st.info = {} end
    ImGui.Separator()
    local tool = st.tools[st.sel]
    if tool then
        ImGui.PushID('tool_' .. tool.name)
        local ok, err = pcall(drawTool, cfg, core, tool)
        if not ok then ImGui.TextColored(0.96, 0.46, 0.46, 1, esc(tostring(err))) end
        ImGui.PopID()
    end
    ImGui.Separator()
    if ImGui.CollapsingHeader(string.format('All tools at a glance (%d)###tl_h_all', #st.tools)) then
        local order = {}
        for i, t in ipairs(st.tools) do order[#order + 1] = { i = i, t = t, k = kindOf(t.name) } end
        local rank = {}
        for n, k in ipairs(KIND_ORDER) do rank[k] = n end
        table.sort(order, function(a, b)
            if rank[a.k] ~= rank[b.k] then return (rank[a.k] or 99) < (rank[b.k] or 99) end
            return a.t.name:lower() < b.t.name:lower()
        end)
        local lastKind = nil
        for _, o in ipairs(order) do
            local i, t = o.i, o.t
            if o.k ~= lastKind then
                lastKind = o.k
                ImGui.TextColored(0.97, 0.83, 0.42, 1, esc(o.k))
            end
            ImGui.PushID('all_' .. i)
            local ok, err = pcall(function()
                local key = t.name:lower()
                local on = isRunning(st.running[key])
                if key == core.folder:lower() then
                    ImGui.TextDisabled('(this window)')
                elseif on then
                    if ImGui.SmallButton('Stop') then core.runHere('/lua stop ' .. t.name); st.nextStatus = 0 end
                else
                    if ImGui.SmallButton('Start') then core.runHere('/lua run ' .. t.name); st.nextStatus = 0 end
                end
                ImGui.SameLine()
                if on then ImGui.TextColored(0.52, 0.86, 0.62, 1, esc(t.name)) else ImGui.Text(esc(t.name)) end
                local n = note(core, t.name)
                if BUILT_IN[key] then n = 'built into EQmanager: ' .. BUILT_IN[key] .. (n ~= '' and ('; ' .. n) or '') end
                if WARN[key] then n = WARN[key] .. (n ~= '' and ('; ' .. n) or '') end
                if n ~= '' then
                    ImGui.SameLine()
                    ImGui.TextDisabled(esc('- ' .. n))
                end
                ImGui.SameLine()
                if ImGui.SmallButton('Details') then st.sel = i end
            end)
            if not ok then ImGui.TextColored(0.96, 0.46, 0.46, 1, esc(tostring(err))) end
            ImGui.PopID()
        end
        if #st.extra > 0 then ImGui.TextDisabled(esc('Also running: ' .. table.concat(st.extra, ', '))) end
        if st.statusOk == false then ImGui.TextDisabled('MacroQuest did not give the list of running scripts, so each one was asked by name.') end
    end
end

return {
    id = 'tools',
    label = 'Lua tools',
    group = 'Tools',
    order = 10,
    version = '1.6',
    draw = draw,
    tick = tick,
}
