--[[
  Report - one button writes a plain text file describing your setup, to
  upload to an AI helper instead of answering questions about it:
    - this toon, the server, the zone, your group right now;
    - MacroQuest's folders and which plugins are loaded;
    - every Lua tool installed, and which ones are running;
    - the E3 ini files found;
    - ButtonMaster's settings file, if there is one (what its buttons do);
    - EQmanager's own roster, Database counts and scans;
    - every folder in Files > Locations, found or set by hand;
    - every Lua tool's slash commands and settings files (read from its code);
    - the plugins in MacroQuest.ini (loaded or not) and the macros;
    - any extra file checks the personal file lists (reportChecks = {...}).
  It only reads. The file is <dump folder>\EQmanager-report.txt (the dump
  folder is set in the Folders tab) and each new report replaces the old one.
]]

local mq = require('mq')

local st = { pending = false, msg = '', path = nil, lines = 0 }

local function trim(s) return (tostring(s or ''):gsub('^%s+', ''):gsub('%s+$', '')) end
local function esc(s) return (tostring(s or ''):gsub('%%', '%%%%')) end

local function safe(f)
    local ok, v = pcall(f)
    if ok and v ~= nil then return tostring(v) end
    return '?'
end

local PLUGINS = { 'MQ2Mono', 'MQ2Nav', 'MQ2DanNet', 'MQ2EQBC', 'MQ2Events', 'MQ2Cast', 'MQ2Melee', 'MQ2AutoLoot' }

local function expand(core, path)
    path = tostring(path or '')
    path = path:gsub('<lua>', core.luaDir):gsub('<config>', core.configDir)
    return path
end

local function build(cfg, core)
    local L = {}
    local function add(s) L[#L + 1] = s or '' end
    local function head(s) add(''); add('== ' .. s .. ' ==') end

    add('EQmanager report - ' .. os.date('%Y-%m-%d %H:%M:%S'))
    add('EQmanager version: ' .. tostring(core.version) .. (core.personalLoaded and ' (personal settings loaded)' or ''))

    head('This toon')
    add('Name: ' .. safe(function() return mq.TLO.Me.CleanName() end))
    add('Class: ' .. safe(function() return mq.TLO.Me.Class.Name() end) .. ', level ' .. safe(function() return mq.TLO.Me.Level() end))
    add('Server: ' .. safe(function() return mq.TLO.EverQuest.Server() end))
    add('Zone: ' .. safe(function() return mq.TLO.Zone.ShortName() end))
    add('Macro running: ' .. safe(function() return mq.TLO.Macro.Name() or 'none' end))

    head('Group right now')
    pcall(function()
        local n = tonumber(mq.TLO.Group.Members()) or 0
        if n == 0 then add('Not in a group.') end
        for i = 0, n do
            local m = mq.TLO.Group.Member(i)
            local nm = m.Name()
            if nm then
                add(string.format('%d. %s - %s, level %s', i, tostring(nm), safe(function() return m.Class.Name() end), safe(function() return m.Level() end)))
            end
        end
    end)

    head('Locations')
    for _, L in ipairs(core.locations or {}) do
        local i = core.pathInfo(L.key)
        add(string.format('%-26s %-10s %s', L.label, i.ok and 'found' or (i.exists and 'check' or 'MISSING'),
            i.path and core.winPath(i.path) or '-') .. ((i.how == 'typed') and '   (set by hand)' or ''))
    end

    head('MacroQuest')
    add('lua folder: ' .. tostring(core.luaDir))
    add('config folder: ' .. tostring(core.configDir))
    for _, p in ipairs(PLUGINS) do
        add(string.format('%s loaded: %s', p, safe(function() return mq.TLO.Plugin(p).IsLoaded() end)))
    end

    head('Lua tools installed (lua folder)')
    local running = {}
    pcall(function()
        local pids = tostring(mq.TLO.Lua.PIDs() or '')
        for pid in pids:gmatch('%d+') do
            local info = mq.TLO.Lua.Script(tonumber(pid))
            local n = info.Name()
            if n then running[tostring(n):lower()] = tostring(info.Status() or 'RUNNING') end
        end
    end)
    local runningNames = {}
    for n, s in pairs(running) do runningNames[#runningNames + 1] = n .. ' (' .. s:lower() .. ')' end
    table.sort(runningNames)
    for _, name in ipairs(core.listDir(core.luaDir)) do
        local low = name:lower()
        if low:match('%.lua$') then
            local n = (name:gsub('%.lua$', ''))
            add(string.format('%-24s file    %s', n, running[n:lower()] and 'RUNNING' or ''))
        elseif core.isDir(core.luaDir .. '/' .. name) then
            local hasInit = core.fileExists(core.luaDir .. '/' .. name .. '/init.lua')
            local files = core.listDir(core.luaDir .. '/' .. name)
            add(string.format('%-24s folder  %s%s  files: %s', name, hasInit and '' or '(no init.lua) ',
                running[low] and 'RUNNING' or '', table.concat(files, ', ')))
        end
    end
    head('Lua scripts running now')
    add(#runningNames > 0 and table.concat(runningNames, ', ') or 'MacroQuest did not report a list.')

    head('Lua tools: commands and settings files (read from their code)')
    local f = loadfile(core.scriptDir .. '/lib/toolinfo.lua')
    local okT, TI = false, nil
    if f then okT, TI = pcall(f) end
    if okT and type(TI) == 'table' then
        for _, tool in ipairs(TI.list(core)) do
            local okA, info = pcall(TI.analyze, core, tool)
            if okA then
                add(tool.name .. ':')
                local cmds = {}
                for _, c in ipairs(info.commands) do
                    local h = info.hints[c] or {}
                    cmds[#cmds + 1] = c .. ((#h > 0) and (' (' .. table.concat(h, ', ') .. ')') or '')
                end
                add('   commands: ' .. (#cmds > 0 and table.concat(cmds, '; ') or 'none found'))
                local sets = {}
                for _, st2 in ipairs(info.settings) do sets[#sets + 1] = core.winPath(st2.path) end
                add('   settings: ' .. (#sets > 0 and table.concat(sets, ', ') or 'none found'))
            else
                add(tool.name .. ': could not read its code (' .. tostring(info) .. ')')
            end
        end
    else
        add('lib/toolinfo.lua is missing.')
    end

    head('Plugins in MacroQuest.ini')
    local mqi = core.readFile(core.configDir .. '/MacroQuest.ini')
    if mqi then
        local inSec, plist = false, {}
        for line in (mqi .. '\n'):gmatch('([^\n]*)\n') do
            line = line:gsub('\r', '')
            local sec = line:match('^%s*%[(.-)%]')
            if sec then
                inSec = sec:lower() == 'plugins'
            elseif inSec then
                local k, v = line:match('^%s*([^;=][^=]*)=(.*)$')
                if k then
                    k = trim(k)
                    plist[#plist + 1] = string.format('%s (%s, %s)', k, safe(function() return mq.TLO.Plugin(k).IsLoaded() end) == 'true' and 'loaded' or 'not loaded',
                        trim(v) == '1' and 'loads at start' or 'off at start')
                end
            end
        end
        add(#plist > 0 and table.concat(plist, ', ') or 'The [Plugins] section is empty.')
    else
        add('MacroQuest.ini not found in the config folder.')
    end

    head('Macros')
    local mdir = core.path('macros')
    local macs = {}
    if mdir then
        for _, m in ipairs(core.listDir(mdir)) do if m:lower():match('%.mac$') then macs[#macs + 1] = m end end
    end
    add((mdir and core.winPath(mdir) or 'Macros folder not found') .. ': ' .. (#macs > 0 and table.concat(macs, ', ') or 'none'))

    head('E3 ini files')
    local iniDir = core.path('e3inis') or (core.configDir .. '/e3 Bot Inis')
    add('Folder: ' .. iniDir)
    local inis = {}
    for _, f in ipairs(core.listDir(iniDir)) do
        if f:lower():match('%.ini$') then inis[#inis + 1] = f end
    end
    add(#inis > 0 and table.concat(inis, ', ') or 'No .ini files found there.')

    -- files that look like a mistake: settings saved under a corpse's name (a tool saved while
    -- the toon was dead), and copies of E3 inis that E3 does not read
    head('Odd files')
    local odd = {}
    for _, f in ipairs(core.listDir(core.configDir)) do
        if f:lower():find("'s corpse", 1, true) then odd[#odd + 1] = core.winPath(core.configDir .. '/' .. f) .. '  (saved under a corpse\'s name)' end
    end
    for _, f in ipairs(core.listDir(iniDir)) do
        if f:lower():match('%.ini$') and f:find('%(%d+%)') then odd[#odd + 1] = core.winPath(iniDir .. '/' .. f) .. '  (a copy - E3 does not read it)' end
    end
    add(#odd > 0 and table.concat(odd, '\n') or 'None.')

    -- DPS and Bot watcher (lua\EQmanager\dbw) and the Lua captures
    head('DPS and Bot watcher')
    add('Running here: ' .. (core.scriptRunning('EQmanager/dbw') and 'yes' or 'no') .. '   bot watcher here: ' .. (core.scriptRunning('EQmanager/dbw/watch') and 'yes' or 'no') ..
        '   old copy running: ' .. ((core.scriptRunning('dpsbotwatcher') or core.scriptRunning('dpsbotwatcher/watch')) and 'YES' or 'no') ..
        '   start with EQmanager: ' .. tostring(cfg.dbwAuto ~= false))
    local prog = core.dumpDir() .. '/DPS and Bot watcher/Dumps/Progressive dumps/Progressive file.txt'
    add('Progressive file: ' .. (core.fileExists(prog) and ('here, updated ' .. os.date('%Y-%m-%d %H:%M', core.modTime(prog) or 0)) or 'not written yet') .. '  (' .. core.winPath(prog) .. ')')
    head('Lua captures')
    local capDir = core.dumpDir() .. '/Lua captures'
    local caps = {}
    for _, n in ipairs(core.listDir(capDir)) do
        if core.isDir(capDir .. '/' .. n) then caps[#caps + 1] = n end
    end
    add(#caps > 0 and (table.concat(caps, ', ') .. '  (' .. core.winPath(capDir) .. ')') or 'None yet.')

    head('Extra checks')
    local checks = core.personal and core.personal.reportChecks
    if type(checks) == 'table' and #checks > 0 then
        for _, c in ipairs(checks) do
            if type(c) == 'table' and c.path then
                local p = expand(core, c.path)
                local dir = p:match('^(.*)[/\\][^/\\]+$')
                if dir and not core.isDir(dir) then
                    add(string.format('%s: skipped - %s is not here', tostring(c.label or c.path), core.winPath(dir)))
                else
                    add(string.format('%s: %s  (%s)', tostring(c.label or c.path), core.fileExists(p) and 'YES' or 'NO', p))
                end
            end
        end
    else
        add('None listed.')
    end

    head('ButtonMaster settings')
    local foundBM = false
    for _, f in ipairs(core.listDir(core.configDir)) do
        if f:lower():find('buttonmaster', 1, true) then
            foundBM = true
            local p = core.configDir .. '/' .. f
            if core.isDir(p) then
                add('Folder ' .. f .. ': ' .. table.concat(core.listDir(p), ', '))
            else
                local text, cut = core.readFile(p, 40000)
                add('--- ' .. f .. (cut and ' (first 40000 characters)' or '') .. ' ---')
                add(text or '(could not read it)')
                add('--- end of ' .. f .. ' ---')
            end
        end
    end
    if not foundBM then add('No ButtonMaster file in the config folder.') end

    head('EQmanager files')
    local dump = core.dumpDir()
    add('Dump folder: ' .. core.winPath(dump))
    if core.dumpWarning() then add('  Note: ' .. core.dumpWarning()) end
    local maps = {}
    for _, f in ipairs(core.listDir(dump .. '/Folder maps')) do
        if f:lower():match('%.txt$') then maps[#maps + 1] = f end
    end
    add('Folder maps: ' .. (#maps > 0 and table.concat(maps, ', ') or 'none yet'))

    head('EQmanager settings')
    add('Ini folder: ' .. tostring(cfg.iniDir) .. '   ini suffix: ' .. tostring(cfg.iniSuffix) .. '   server: ' .. tostring(cfg.server))
    add('Send to: ' .. core.targetLabel() .. '   network: ' .. core.networkLabel() .. ' (setting: ' .. tostring(cfg.network or 'auto') .. ')' ..
        '   E3 here: ' .. tostring(core.e3State() or 'not answering'))
    -- the favorite tools EQmanager knows, and whether each is here and running
    do
        local f = loadfile(core.scriptDir .. '/lib/toolprofiles.lua')
        local okP, TP = false, nil
        if f then okP, TP = pcall(f) end
        if okP and type(TP) == 'table' then
            local here = {}
            for _, n in ipairs(core.listDir(core.luaDir)) do here[n:lower():gsub('%.lua$', '')] = true end
            for _, prof in ipairs(TP.tools) do
                local name = nil
                for _, k in ipairs(prof.names) do if here[k] then name = k end end
                add(string.format('Favorite tool: %s - %s', prof.title,
                    name and (core.scriptRunning(name) and 'installed, running here' or 'installed, not running here') or 'not installed'))
            end
        end
    end
    for _, t in ipairs(cfg.roster or {}) do
        add(string.format('Roster: %s (%s) group %s%s%s', tostring(t.name), tostring(t.class or ''), tostring(t.group or ''),
            t.enabled == false and ' parked' or '', (t.note and t.note ~= '') and (' - ' .. t.note) or ''))
    end
    local counts, scanned = {}, 0
    for _, e in ipairs(cfg.database or {}) do
        if type(e) == 'table' then
            local k = tostring(e.type or 'item')
            counts[k] = (counts[k] or 0) + 1
            if e.from == 'scan' then scanned = scanned + 1 end
        end
    end
    local parts = {}
    for k, n in pairs(counts) do parts[#parts + 1] = k .. ' ' .. n end
    table.sort(parts)
    add('Database: ' .. (#parts > 0 and table.concat(parts, ', ') or 'empty') .. string.format(' (%d from scans)', scanned))
    local scans = {}
    for _, f in ipairs(core.listDir(core.dumpDir() .. '/Scans')) do
        local who = f:match('^(.+)%.lua$')
        if who then scans[#scans + 1] = who end
    end
    add('Scans: ' .. (#scans > 0 and table.concat(scans, ', ') or 'none yet'))
    add('')
    add('End of report.')
    return L
end

-- the one dump for the AI asks for the report's lines (Files > One dump for the AI)
local function expose(ctx)
    if ctx.core.shared.reportLines then return end
    ctx.core.shared.reportLines = function() return build(ctx.cfg, ctx.core) end
end

local function tick(ctx)
    expose(ctx)
    if not st.pending then return end
    st.pending = false
    local cfg, core = ctx.cfg, ctx.core
    local ok, lines = pcall(build, cfg, core)
    if not ok then
        st.msg = 'The report hit a problem: ' .. tostring(lines)
        return
    end
    local dir = core.dumpDir()
    core.ensureDir(dir)
    local path = dir .. '/EQmanager-report.txt'
    local okW, err = core.writeFile(path, table.concat(lines, '\n') .. '\n')
    if okW then
        st.path, st.lines = path, #lines
        st.msg = string.format('Saved %d lines at %s.', #lines, os.date('%H:%M:%S'))
        core.log('Report saved: ' .. core.winPath(path))
    else
        st.msg = 'Could not save the report: ' .. tostring(err)
    end
end

local function draw(ctx)
    ImGui.TextWrapped('Writes one text file describing your setup - what is installed and running, your E3 ini files, ButtonMaster\'s settings, your group - so an AI helper can read it instead of asking you. It only reads; nothing changes.')
    ImGui.Separator()
    if ImGui.Button('Write the report##rp_write', 180, 32) then
        st.pending = true
        st.msg = 'Writing...'
    end
    if st.msg ~= '' then ImGui.TextColored(0.52, 0.86, 0.62, 1, esc(st.msg)) end
    if st.path then
        ImGui.Text(esc('File: ' .. ctx.core.winPath(st.path)))
        if ImGui.SmallButton('Copy the path##rp_copy') then
            if pcall(ImGui.SetClipboardText, ctx.core.winPath(st.path)) then st.msg = 'Path copied.' end
        end
        ImGui.SameLine()
        if ImGui.SmallButton('Show it in Explorer##rp_show') then ctx.core.showFile(st.path) end
        ImGui.SameLine()
        ImGui.TextDisabled('Upload that file to your AI helper.')
    end
end

return {
    id = 'report',
    label = 'Report',
    group = 'Files',
    order = 30,
    version = '1.3',
    draw = draw,
    tick = tick,
}
