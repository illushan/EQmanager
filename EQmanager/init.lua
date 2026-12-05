--[[
  EQmanager - one window that runs your whole EverQuest crew.

    /lua run EQmanager      start it, on the toon you drive from
    /eqmanager              show or hide the window (hidden is not stopped)
    /eqmanager setup        open the Setup tab again
    /eqmanager quit         stop it (same as /lua stop EQmanager)

  Every tab is its own file in the modules folder, so tabs can be added,
  switched off or reloaded without touching this file.

  This folder holds no toon names, no server and no paths. Everything
  personal lives in personal.lua, which only the personal zip has. This
  code loads it when it is there and works fine without it.

  Version 1.44 - 2026-12-04.
]]

local mq = require('mq')
local okImGui, ImGuiLib = pcall(require, 'ImGui')
local ImGui = (okImGui and type(ImGuiLib) == 'table') and ImGuiLib or _G.ImGui

local VERSION = '1.51'

---------------------------------------------------------------------------
-- Where things are
---------------------------------------------------------------------------
local function scriptDir()
    local info = debug.getinfo(1, 'S') or {}
    local src = tostring(info.source or ''):gsub('^@', '')
    local dir = src:match('^(.*)[/\\][^/\\]+$')
    if dir and dir ~= '' then return dir end
    return (mq.luaDir or (mq.configDir .. '/../lua')) .. '/EQmanager'
end
local SCRIPT_DIR = scriptDir()
local FOLDER = SCRIPT_DIR:match('([^/\\]+)$') or 'EQmanager'
local LUA_DIR = mq.luaDir or SCRIPT_DIR:match('^(.*)[/\\][^/\\]+$') or (mq.configDir .. '/../lua')
local MODULES_DIR = SCRIPT_DIR .. '/modules'
local CONFIG_FILE = mq.configDir .. '/EQmanager.lua'
local PERSONAL_FILES = {
    SCRIPT_DIR .. '/personal.lua',
    mq.configDir .. '/EQmanager-personal.lua',
}

---------------------------------------------------------------------------
-- Small helpers
---------------------------------------------------------------------------
local function trim(s) return (tostring(s or ''):gsub('^%s+', ''):gsub('%s+$', '')) end
-- ImGui text is formatted like printf, so a literal % in game text must be doubled
local function esc(s) return (tostring(s or ''):gsub('%%', '%%%%')) end

local function deepcopy(t)
    if type(t) ~= 'table' then return t end
    local c = {}
    for k, v in pairs(t) do c[k] = deepcopy(v) end
    return c
end

local function merge(base, saved)
    if type(saved) ~= 'table' then return base end
    for k, v in pairs(saved) do
        if type(v) == 'table' and type(base[k]) == 'table' then
            merge(base[k], v)
        else
            base[k] = deepcopy(v)
        end
    end
    return base
end

local function getLfs()
    local ok, lfs = pcall(require, 'lfs')
    if ok and type(lfs) == 'table' then return lfs end
    return nil
end

-- Names in a folder (files and folders), sorted, without . and ..
local function listDir(dir)
    local out = {}
    local lfs = getLfs()
    if lfs and lfs.dir then
        local ok, iter, obj = pcall(lfs.dir, dir)
        if ok and iter then
            for name in iter, obj do
                if name ~= '.' and name ~= '..' then out[#out + 1] = name end
            end
        end
    end
    table.sort(out, function(a, b) return a:lower() < b:lower() end)
    return out
end

local function fileExists(path)
    local f = io.open(path, 'r')
    if f then f:close() return true end
    return false
end

local function isDir(path)
    local lfs = getLfs()
    if not (lfs and lfs.attributes) then return false end
    local ok, mode = pcall(lfs.attributes, path, 'mode')
    return ok and mode == 'directory'
end

local function modTime(path)
    local lfs = getLfs()
    if not (lfs and lfs.attributes) then return nil end
    local ok, t = pcall(lfs.attributes, path, 'modification')
    if ok then return t end
    return nil
end

local function readFile(path, maxBytes)
    local f = io.open(path, 'rb')
    if not f then return nil end
    local text = f:read('*a') or ''
    f:close()
    if maxBytes and #text > maxBytes then
        return text:sub(1, maxBytes), true
    end
    return text, false
end

local function writeFile(path, text)
    -- byte for byte: in text mode Windows turns each \n into \r\n, so a \r\n became \r\r\n and
    -- nothing written that way read back the same (the one dump failed its check and was never saved)
    local f, err = io.open(path, 'wb')
    if not f then return false, err end
    f:write(text)
    f:close()
    return true
end

local function copyFile(src, dst)
    local fin, err = io.open(src, 'rb')
    if not fin then return false, err end
    local data = fin:read('*a') or ''
    fin:close()
    local fout, err2 = io.open(dst, 'wb')
    if not fout then return false, err2 end
    fout:write(data)
    fout:close()
    return true
end

-- Make a folder and any missing folders above it. Returns true when it exists.
local function ensureDir(path)
    path = trim(path):gsub('[/\\]+$', '')
    if path == '' then return false, 'no folder given' end
    if isDir(path) then return true end
    local lfs = getLfs()
    if not (lfs and lfs.mkdir) then return false, 'no folder tools in this MacroQuest' end
    local prefix, rest = '', path
    local drive, after = path:match('^(%a:)[/\\](.*)$')
    if drive then
        prefix, rest = drive .. '/', after
    elseif path:match('^[/\\]') then
        prefix, rest = '/', path:sub(2)
    end
    local cur = nil
    for part in rest:gmatch('[^/\\]+') do
        cur = cur and (cur .. '/' .. part) or (prefix .. part)
        if not isDir(cur) then
            local ok, err = pcall(lfs.mkdir, cur)
            if not isDir(cur) then return false, tostring(err or ok) end
        end
    end
    return cur ~= nil and isDir(cur), 'could not make ' .. path
end

-- C:/EQ/config -> C:\EQ\config, for showing paths the way Windows does
local function winPath(path)
    path = tostring(path or '')
    if path:match('^%a:') then return (path:gsub('/', '\\')) end
    return path
end

-- Opening Explorer runs a Windows command, so it waits for the main loop
-- (never inside drawing) and refuses paths with characters a command could misread.
local shellQueue = {}
local function shellSafe(path) return not tostring(path):find('["&|<>%^%%]') end
local function openFolder(path)
    if not shellSafe(path) then return false, 'That path has a character Explorer cannot be sent from here.' end
    shellQueue[#shellQueue + 1] = 'start "" explorer "' .. winPath(path) .. '"'
    return true
end
local function showFile(path)
    if not shellSafe(path) then return false, 'That path has a character Explorer cannot be sent from here.' end
    shellQueue[#shellQueue + 1] = 'start "" explorer /select,"' .. winPath(path) .. '"'
    return true
end

---------------------------------------------------------------------------
-- Settings (saved to <MacroQuest>\config\EQmanager.lua)
---------------------------------------------------------------------------
local defaults = {
    version = 2,
    setupDone = false,
    iniDir = '',        -- folder that holds the E3 ini files, e.g. ...\config\e3 Bot Inis
    iniSuffix = '',     -- the bit after the toon name in the ini file, e.g. _MyServer
    server = '',        -- optional label
    roster = {},        -- { { name = '', class = '', group = 1, enabled = true, note = '' }, ... }
    target = 'all',     -- 'all' = whole crew, 'group' = my in-game group, or one toon's name
    network = 'auto',   -- how commands reach the other toons: 'auto', 'e3', 'dannet' or 'eqbc'
    database = {},      -- Database tab entries
    dbHidden = {},      -- scanned Database entries you hid
    myButtons = {},     -- Commands tab: your own buttons
    mySwitches = {},    -- Toggles tab: your own switches
    burns = { useTimeout = false, timeout = 60 },
    modules = {},       -- module id -> true/false (switched on)
    ui = { theme = 'Teal', scale = 1.1, sizeStep = 1, details = false, look = 'bold', lookV = 2 },   -- details: show every explanation in full
    dumpDir = '',       -- where EQmanager saves scans, the report and folder maps ('' = the usual one)
    paths = {},         -- folders you typed in yourself (Files > Locations); they win over what was found
    popouts = {},       -- parts of tabs popped out into their own small windows: 'tab:part' -> { title = '' }
    folders = {},       -- Folders tab: last folder, compare folders
}

local cfg = deepcopy(defaults)
do
    local f = loadfile(CONFIG_FILE)
    if f then
        local ok, saved = pcall(f)
        if ok then cfg = merge(cfg, saved) end
    end
end

-- The personal file (only in the personal zip) sets the roster, the ini
-- suffix, the server and the ini folder. It wins over the saved settings,
-- so if your group changes, edit personal.lua - Setup will not overwrite it.
local personal = {}
local personalLoaded = false
for _, path in ipairs(PERSONAL_FILES) do
    local f = loadfile(path)
    if f then
        local ok, p = pcall(f)
        if ok and type(p) == 'table' then
            personal = p
            if type(p.roster) == 'table' and #p.roster > 0 then cfg.roster = deepcopy(p.roster) end
            if p.iniSuffix and trim(p.iniSuffix) ~= '' then cfg.iniSuffix = trim(p.iniSuffix) end
            if p.server and trim(p.server) ~= '' then cfg.server = trim(p.server) end
            if p.iniDir and trim(p.iniDir) ~= '' then cfg.iniDir = trim(p.iniDir) end
            -- the seed fills the Database the first time only; what you add in game wins afterwards
            if type(p.databaseSeed) == 'table' and #p.databaseSeed > 0 then
                if type(cfg.database) ~= 'table' or #cfg.database == 0 then
                    cfg.database = deepcopy(p.databaseSeed)
                end
            end
            if #cfg.roster > 0 then cfg.setupDone = true end
            personalLoaded = true
            break
        end
    end
end

-- No ini folder set yet (e.g. the personal file skipped Setup): use E3's usual one if it is there.
if trim(cfg.iniDir) == '' and isDir(mq.configDir .. '/e3 Bot Inis') then
    cfg.iniDir = mq.configDir .. '/e3 Bot Inis'
end

---------------------------------------------------------------------------
-- State
---------------------------------------------------------------------------
local state = {
    running = true,
    open = true,
    dirty = false,
    dirtyAt = 0,
    log = {},
    setupRerun = false,   -- "Run setup again" was pressed: show the wizard only
    modules = {},         -- id -> { def, enabled, err, skipped, tickErr }
    moduleOrder = {},     -- ids in tab order
    drawErr = nil,
}

local function markDirty()
    state.dirty = true
    state.dirtyAt = os.time()
end

local function saveConfig()
    if mq.pickle then pcall(mq.pickle, CONFIG_FILE, cfg) end
    state.dirty = false
end

local function addLog(msg)
    table.insert(state.log, 1, string.format('[%s] %s', os.date('%H:%M:%S'), tostring(msg)))
    while #state.log > 25 do table.remove(state.log) end
end

local function echo(msg)
    print('\ag[EQmanager]\ax ' .. tostring(msg))   -- \a starts a MacroQuest colour code
end

---------------------------------------------------------------------------
-- Who am I, who is in my group
---------------------------------------------------------------------------
local function me()
    local ok, n = pcall(function() return mq.TLO.Me.CleanName() end)
    if ok and type(n) == 'string' then return n end
    return ''
end

local groupCache = { names = {}, at = -1 }
local function groupNames()
    local now = os.time()
    if now ~= groupCache.at then
        groupCache.at = now
        local names = {}
        pcall(function()
            local n = tonumber(mq.TLO.Group.Members()) or 0
            for i = 0, n do
                local m = mq.TLO.Group.Member(i)
                local nm = m.Name()
                local merc = m.Mercenary and m.Mercenary()
                -- a dead toon reads "Name's corpse103" - keep the name (learned from AdventureTime)
                if type(nm) == 'string' then nm = nm:match("^(.-)'s? corpse%d*$") or nm end
                if type(nm) == 'string' and nm ~= '' and merc ~= true then names[#names + 1] = nm end
            end
        end)
        if #names == 0 and me() ~= '' then names = { me() } end
        groupCache.names = names
    end
    return groupCache.names
end

---------------------------------------------------------------------------
-- How commands reach the other toons. Auto picks E3 when it answers, then
-- DanNet, then EQBC - the same checks AdventureTime and EZInventory make.
--                 Whole crew      My group        one toon
--   E3            /e3bcaa cmd     /e3bcga cmd     /e3bct <name> cmd
--   DanNet        /dgae cmd       /dgga cmd       /dex <name> cmd
--   EQBC          /bcaa //cmd     /bcga //cmd     /bct <name> //cmd
-- (EQBC only runs a command that starts with //; a single / arrives as chat.)
---------------------------------------------------------------------------
local NETWORKS = {
    e3     = { label = 'E3',     all = '/e3bcaa %s', group = '/e3bcga %s', one = '/e3bct %s %s' },
    dannet = { label = 'DanNet', all = '/dgae %s',   group = '/dgga %s',   one = '/dex %s %s' },
    eqbc   = { label = 'EQBC',   all = '/bcaa /%s',  group = '/bcga /%s',  one = '/bct %s /%s' },
}
local netCache = { kind = nil, at = -100 }

local function pluginLoaded(name)
    local ok, v = pcall(function() return mq.TLO.Plugin(name).IsLoaded() end)
    return ok and v == true
end

-- E3 on this toon: 'running', 'paused', or nil when E3 does not answer
local function e3State()
    local ok, v = pcall(function() return mq.TLO.MQ2Mono.Query('e3', 'E3N.State.Basics.IsPaused')() end)
    if not ok or v == nil then return nil end
    local s = tostring(v):lower()
    if s == 'true' then return 'paused' end
    if s == 'false' then return 'running' end
    return nil
end

local function network()
    local want = cfg.network or 'auto'
    if NETWORKS[want] then return want end
    local now = os.time()
    if netCache.kind and now - netCache.at < 15 then return netCache.kind end
    local kind = 'e3'   -- nothing found keeps E3's commands, as before
    if pluginLoaded('MQ2Mono') and e3State() ~= nil then kind = 'e3'
    elseif pluginLoaded('MQ2DanNet') then kind = 'dannet'
    elseif pluginLoaded('MQ2EQBC') then kind = 'eqbc'
    elseif pluginLoaded('MQ2Mono') then kind = 'e3' end
    netCache.kind, netCache.at = kind, now
    return kind
end
local function netLabel() return NETWORKS[network()].label end
-- the text that runs a command on every toon / on the in-game group, over whichever network is in use
local function crewText(cmd) return string.format(NETWORKS[network()].all, trim(cmd)) end
local function groupText(cmd) return string.format(NETWORKS[network()].group, trim(cmd)) end

---------------------------------------------------------------------------
-- Sending commands
--   runHere(cmd)       run it on this toon
--   sendTo(name, cmd)  run it on one toon (on this one directly, others over the network)
--   send(cmd)          run it on whoever "Send to" says: Whole crew, My group, or one toon
---------------------------------------------------------------------------
local function runHere(cmd)
    cmd = trim(cmd)
    if cmd == '' then return end
    mq.cmd(cmd)
end

local function sendTo(name, cmd)
    name, cmd = trim(name), trim(cmd)
    if name == '' or cmd == '' then return end
    if name:lower() == me():lower() then
        mq.cmd(cmd)
    else
        mq.cmd(string.format(NETWORKS[network()].one, name, cmd))
    end
end

local function toonText(name, cmd)
    name, cmd = trim(name), trim(cmd)
    if name:lower() == me():lower() then return cmd end
    return string.format(NETWORKS[network()].one, name, cmd)
end

local function routeText(cmd)
    cmd = trim(cmd)
    local N = NETWORKS[network()]
    if cfg.target == 'all' then return string.format(N.all, cmd) end
    if cfg.target == 'group' then return string.format(N.group, cmd) end
    if trim(cfg.target):lower() == me():lower() then return cmd end
    return string.format(N.one, trim(cfg.target), cmd)
end

local function targetLabel()
    if cfg.target == 'all' then return 'the whole crew' end
    if cfg.target == 'group' then return 'my group' end
    return trim(cfg.target)
end

-- the whole crew, whatever "Send to" says (for repairs that must reach every toon), over your network setting
local function sendAll(cmd)
    cmd = trim(cmd)
    if cmd == '' then return end
    local old = cfg.target
    cfg.target = 'all'
    local ok, line = pcall(routeText, cmd)
    cfg.target = old
    if ok and line then mq.cmd(line) end
    addLog('Whole crew: ' .. cmd)
end

local function send(cmd)
    cmd = trim(cmd)
    if cmd == '' then return end
    if cfg.target == 'all' or cfg.target == 'group' then
        mq.cmd(routeText(cmd))
    else
        sendTo(cfg.target, cmd)
    end
    addLog(targetLabel() .. ': ' .. cmd)
end

---------------------------------------------------------------------------
-- The "Send to" picker
---------------------------------------------------------------------------
local function rosterNames(includeParked)
    local names = {}
    for _, t in ipairs(cfg.roster or {}) do
        if t.name and trim(t.name) ~= '' and (includeParked or t.enabled ~= false) then
            names[#names + 1] = trim(t.name)
        end
    end
    return names
end

local function targetList()
    local items = { 'Whole crew', 'My group' }
    for _, n in ipairs(rosterNames(false)) do items[#items + 1] = n end
    return items
end

local function drawTargetBar()
    local items = targetList()
    local cur = 1
    if cfg.target == 'group' then
        cur = 2
    elseif cfg.target ~= 'all' then
        cur = nil
        for i = 3, #items do
            if items[i]:lower() == trim(cfg.target):lower() then cur = i end
        end
        if not cur then cfg.target = 'all'; cur = 1; markDirty() end
    end
    ImGui.Text('Send to:')
    ImGui.SameLine()
    ImGui.SetNextItemWidth(190)
    local idx = ImGui.Combo('##eqm_target', cur, items, #items)
    if type(idx) == 'number' and idx ~= cur and items[idx] then
        if idx == 1 then cfg.target = 'all'
        elseif idx == 2 then cfg.target = 'group'
        else cfg.target = items[idx] end
        markDirty()
    end
    ImGui.SameLine()
    if cfg.target == 'all' then
        ImGui.TextDisabled(esc('every toon on ' .. netLabel() .. ', you too'))
    elseif cfg.target == 'group' then
        ImGui.TextDisabled(esc('your in-game group right now (' .. #groupNames() .. ')'))
    elseif trim(cfg.target):lower() == me():lower() then
        ImGui.TextDisabled('just you')
    else
        ImGui.TextDisabled('just that toon')
    end
end

---------------------------------------------------------------------------
-- Which Lua scripts are running here (name -> status), read at most every 2 seconds
---------------------------------------------------------------------------
local runCache = { at = -100, map = {}, ok = false }
local function runningScripts()
    local now = os.time()
    if now - runCache.at >= 2 then
        runCache.at = now
        local map = {}
        local ok = pcall(function()
            local pids = tostring(mq.TLO.Lua.PIDs() or '')
            for pid in pids:gmatch('%d+') do
                local info = mq.TLO.Lua.Script(tonumber(pid))
                local n = info.Name()
                if type(n) == 'string' and n ~= '' then map[n:lower()] = tostring(info.Status() or 'RUNNING') end
            end
        end)
        runCache.map, runCache.ok = map, ok
    end
    return runCache.map, runCache.ok
end
local function scriptRunning(name)
    local s = tostring(runningScripts()[tostring(name or ''):lower()] or ''):upper()
    return s == 'RUNNING' or s == 'PAUSED'
end

---------------------------------------------------------------------------
-- What modules get: the settings and these tools
---------------------------------------------------------------------------
local core = {
    version = VERSION,
    folder = FOLDER,
    scriptDir = SCRIPT_DIR,
    luaDir = LUA_DIR,
    configDir = mq.configDir,
    configFile = CONFIG_FILE,
    personal = personal,
    personalLoaded = personalLoaded,
    -- commands
    send = send,
    sendAll = sendAll,
    sendTo = sendTo,
    toonText = toonText,
    runHere = runHere,
    routeText = routeText,
    targetLabel = targetLabel,
    network = network,
    networkLabel = netLabel,
    crewText = crewText,
    groupText = groupText,
    networks = NETWORKS,
    e3State = e3State,
    pluginLoaded = pluginLoaded,
    runningScripts = runningScripts,
    scriptRunning = scriptRunning,
    me = me,
    groupNames = groupNames,
    rosterNames = rosterNames,
    -- how each kind of thing is fired
    kindCmd = {
        aa       = '/aa act %s',          -- by name: each toon looks up its own AA
        aaNumber = '/alt activate %s',    -- by the AA's number
        disc     = '/disc %s',
        item     = '/useitem "%s"',
        spell    = '/cast "%s"',
        cmd      = '%s',
    },
    -- settings and messages
    save = saveConfig,
    markDirty = markDirty,
    log = addLog,
    echo = echo,
    iniDir = function() return cfg.iniDir end,
    iniSuffix = function() return cfg.iniSuffix end,
    server = function() return cfg.server end,
    -- files
    listDir = listDir,
    fileExists = fileExists,
    isDir = isDir,
    modTime = modTime,
    readFile = readFile,
    writeFile = writeFile,
    -- text
    trim = trim,
    esc = esc,
    -- setup
    openSetup = function() state.setupRerun = true end,
    goTab = function(id) state.jumpTo = id; state.open = true; state.mini = false end,
    isSetupOpen = function() return state.setupRerun end,
    closeSetup = function() state.setupRerun = false end,
    stop = function() state.running = false end,
}

-- The dump folder: where EQmanager saves the scans, the report and folder maps.
local DEFAULT_DUMP = mq.configDir .. '/EQmanager dumps'
core.defaultDumpDir = DEFAULT_DUMP
core.dumpDir = function()
    local d = trim(cfg.dumpDir)
    if d == '' then return DEFAULT_DUMP end
    return d
end
core.setDumpDir = function(path)
    path = trim(path):gsub('^"(.*)"$', '%1'):gsub('[/\\]+$', '')
    if path == '' then path = DEFAULT_DUMP end
    local ok, err = ensureDir(path)
    if not ok then return false, err end
    local test = path .. '/eqmanager-write-test.tmp'
    local okW = writeFile(test, 'test')
    if not okW then return false, 'EQmanager cannot write in that folder.' end
    os.remove(test)
    -- remember the folders moved away from (the history left there can be brought over).
    -- Compare folders tidied first (same slashes, no trailing slash): the same folder
    -- spelled two ways (backslashes / forward slashes) is not a move, and must not be
    -- recorded as an old folder - it made Troubleshoot report the current history as
    -- if it were left behind in an old folder.
    local function norm(p) return (tostring(p or ''):gsub('\\', '/'):gsub('/+$', ''):lower()) end
    local before = core.dumpDir()
    if norm(before) ~= norm(path) then
        cfg.dumpOld = type(cfg.dumpOld) == 'table' and cfg.dumpOld or {}
        local known = false
        for _, o in ipairs(cfg.dumpOld) do if norm(o) == norm(before) then known = true end end
        if not known then table.insert(cfg.dumpOld, before) end
    end
    cfg.dumpDir = (path == DEFAULT_DUMP) and '' or path
    saveConfig()            -- right away, so scans on the other toons use it at once
    addLog('Dump folder: ' .. winPath(path))
    return true
end
-- A dump folder at the top of OneDrive, your user folder or a drive would scatter EQmanager's
-- Scans, Backups, maps and report among your own files: say so.
core.dumpWarning = function()
    local d = trim(core.dumpDir()):gsub('\\', '/'):gsub('/+$', ''):lower()
    local function same(v)
        v = trim(v):gsub('\\', '/'):gsub('/+$', ''):lower()
        return v ~= '' and v == d
    end
    local where = nil
    if d:match('^%a:$') then where = 'the top of a drive'
    elseif same(os.getenv('OneDrive')) or same(os.getenv('OneDriveConsumer')) then where = 'the top of your OneDrive'
    elseif same(os.getenv('USERPROFILE')) then where = 'your user folder' end
    if where then
        return 'The dump folder is ' .. where .. ', so EQmanager\'s Scans, Backups, Folder maps and report land loose there. ' ..
            'A folder of its own is tidier, for example ' .. winPath(DEFAULT_DUMP) .. ' (Files > One dump for the AI).'
    end
    if core.inOneDrive(d) then
        return 'The dump folder is inside OneDrive. DPS and Bot watcher rewrites its files every minute; OneDrive can lock a file while it syncs it ' ..
            '(a write then fails) and makes "-' .. tostring(os.getenv('COMPUTERNAME') or 'PC') .. '" conflict copies, and if your other PC plays at the same time ' ..
            'both write the same files. A folder on this PC is safer: ' .. winPath(DEFAULT_DUMP) .. ' - upload the one dump from there.'
    end
    return nil
end
-- is a path inside OneDrive (its own folder or any folder called OneDrive)?
core.inOneDrive = function(path)
    local d = trim(path or core.dumpDir()):gsub('\\', '/'):lower()
    for _, e in ipairs({ os.getenv('OneDrive'), os.getenv('OneDriveConsumer'), os.getenv('OneDriveCommercial') }) do
        local v = trim(e or ''):gsub('\\', '/'):lower()
        if v ~= '' and d:sub(1, #v) == v then return true end
    end
    return d:find('/onedrive[^/]*/') ~= nil or d:find('/onedrive[^/]*$') ~= nil
end
core.ensureDir = ensureDir
core.copyFile = copyFile
core.winPath = winPath
core.openFolder = openFolder
core.showFile = showFile

---------------------------------------------------------------------------
-- Locations: the folders EQmanager works with. Each is found by itself when
-- it can be; a path typed in Files > Locations wins over what was found.
---------------------------------------------------------------------------
local function upOne(p)
    p = tostring(p or ''):gsub('[/\\]+$', '')
    local up = p:match('^(.*)[/\\][^/\\]+$')
    if up and up:match('^%a:$') then up = up .. '/' end
    return up
end
local function sub(base, name)
    if not base then return nil end
    base = tostring(base):gsub('[/\\]+$', '')
    return base .. '/' .. name
end
local function gameDir()
    local lfs = getLfs()
    if lfs and lfs.currentdir then
        local ok, d = pcall(lfs.currentdir)
        if ok and type(d) == 'string' and fileExists(sub(d, 'eqgame.exe')) then return d end
    end
    return nil
end
local LOCATIONS = {
    { key = 'game',      label = 'EQ game folder',         marker = 'eqgame.exe',
      what = 'The EverQuest folder (has eqgame.exe).',     auto = function() return gameDir() end },
    { key = 'gamelogs',  label = 'EQ logs',                what = 'EverQuest\'s chat and combat logs.',
      auto = function(P) return P('game') and sub(P('game'), 'Logs') end },
    { key = 'uifiles',   label = 'EQ UI skins (uifiles)',  what = 'One folder per UI skin; default is EverQuest\'s own.',
      auto = function(P) return P('game') and sub(P('game'), 'uifiles') end },
    { key = 'mq',        label = 'MacroQuest folder',      marker = 'MacroQuest.exe',
      what = 'The MacroQuest folder (has MacroQuest.exe).', auto = function() return upOne(LUA_DIR) end },
    { key = 'lua',       label = 'MacroQuest lua folder',  fixed = true,
      what = 'Where Lua tools live. Set by MacroQuest.',   auto = function() return LUA_DIR end },
    { key = 'config',    label = 'MacroQuest config folder', fixed = true,
      what = 'Settings files. Set by MacroQuest.',         auto = function() return mq.configDir end },
    { key = 'macros',    label = 'Macros',                 what = 'MacroQuest macros (.mac).',
      auto = function(P) return P('mq') and sub(P('mq'), 'Macros') end },
    { key = 'mqlogs',    label = 'MacroQuest logs',        what = 'MacroQuest\'s own logs.',
      auto = function(P) return P('mq') and sub(P('mq'), 'Logs') end },
    { key = 'e3inis',    label = 'E3 character inis',      markerExt = '.ini',
      what = 'One E3 ini per toon.',
      auto = function() return (trim(cfg.iniDir) ~= '' and cfg.iniDir) or sub(mq.configDir, 'e3 Bot Inis') end },
    { key = 'e3general', label = 'E3 general settings',    markerExt = '.ini',
      what = 'General Settings.ini and the other E3-wide inis.',
      auto = function() return sub(mq.configDir, 'e3 Macro Inis') end },
    { key = 'onedrive',  label = 'OneDrive',               what = 'Your OneDrive folder on this PC.',
      auto = function() return os.getenv('OneDrive') or os.getenv('OneDriveConsumer') end },
}
local LOCATION_BY_KEY = {}
for _, L in ipairs(LOCATIONS) do LOCATION_BY_KEY[L.key] = L end

local function pathOf(key, depth)
    depth = depth or 0
    if key == 'dump' then return core.dumpDir() end
    local L = LOCATION_BY_KEY[key]
    if not L then return nil end
    local typed = type(cfg.paths) == 'table' and trim(cfg.paths[key] or '') or ''
    if typed ~= '' and not L.fixed then return typed, 'typed' end
    if depth > 3 then return nil end
    local ok, p = pcall(L.auto, function(k) return (pathOf(k, depth + 1)) end)
    if ok and type(p) == 'string' and trim(p) ~= '' then return p, 'found' end
    return nil
end
core.locations = LOCATIONS
core.path = function(key) return (pathOf(key)) end
core.pathInfo = function(key)
    local p, how = pathOf(key)
    local L = LOCATION_BY_KEY[key]
    local ok = p ~= nil and isDir(p)
    if ok and L and L.marker then ok = fileExists(sub(p, L.marker)) end
    return { path = p, how = how, exists = p ~= nil and isDir(p), ok = ok }
end
-- Set (or with '' clear) a folder you typed in. Returns true, or false and why.
core.setPath = function(key, path)
    local L = LOCATION_BY_KEY[key]
    if not L or L.fixed then return false, 'That folder is set by MacroQuest.' end
    path = trim(path):gsub('^"(.*)"$', '%1'):gsub('[/\\]+$', '')
    if type(cfg.paths) ~= 'table' then cfg.paths = {} end
    if path == '' then
        cfg.paths[key] = nil
        saveConfig()
        return true
    end
    if path:match('^%a:$') then path = path .. '/' end
    if not isDir(path) then return false, 'There is no folder at ' .. winPath(path) .. '.' end
    if L.marker and not fileExists(sub(path, L.marker)) then
        return false, string.format('%s has no %s in it.', winPath(path), L.marker)
    end
    cfg.paths[key] = path
    if key == 'e3inis' then cfg.iniDir = path end
    saveConfig()
    addLog(L.label .. ': ' .. winPath(path))
    return true
end
core.iniDir = function() return core.path('e3inis') end

---------------------------------------------------------------------------
-- Pop-outs: a tab can let any part of itself pop out into its own small
-- window, like AdventureTime does. The tab gives a drawPopout(ctx, part)
-- function; popped-out windows stay open when the main window is hidden,
-- and come back at the next start. Close one with its X to put it back.
---------------------------------------------------------------------------
core.isPopped = function(moduleId, part)
    return type(cfg.popouts) == 'table' and cfg.popouts[moduleId .. ':' .. part] ~= nil
end
core.popOut = function(moduleId, part, title)
    if type(cfg.popouts) ~= 'table' then cfg.popouts = {} end
    if cfg.ui and cfg.ui.mini then state.mini = true; state.open = false end
    if cfg.ui and cfg.ui.rememberTab ~= false and cfg.ui.lastTab then state.jumpTo = cfg.ui.lastTab end
    -- you picked Bold (2026-12-02): it becomes your look once; Look & feel can still change it
    if cfg.ui and cfg.ui.lookV ~= 2 then cfg.ui.look = 'bold'; cfg.ui.lookV = 2; markDirty() end
    -- someone new (no tab used yet): open on Start here
    if cfg.ui and not cfg.ui.lastTab then state.jumpTo = 'start' end
    -- text one step bigger (1.7): once, for settings saved before it
    if cfg.ui and not cfg.ui.sizeStep then
        cfg.ui.scale = math.min(1.8, (tonumber(cfg.ui.scale) or 1) + 0.1)
        cfg.ui.sizeStep = 1
        state.sizeBumped = true
    end
    cfg.popouts[moduleId .. ':' .. part] = { title = tostring(title or part) }
    markDirty()
end
core.popIn = function(moduleId, part)
    if type(cfg.popouts) == 'table' then cfg.popouts[moduleId .. ':' .. part] = nil end
    markDirty()
end
-- A small "Pop out" / "Put back" button for a part of a tab.
core.popoutButton = function(moduleId, part, title)
    if core.isPopped(moduleId, part) then
        if ImGui.SmallButton('Put back##pob_' .. moduleId .. part) then core.popIn(moduleId, part) end
        if ImGui.IsItemHovered() then ImGui.SetTooltip('Close its little window.') end
    else
        if ImGui.SmallButton('Pop out##pob_' .. moduleId .. part) then core.popOut(moduleId, part, title) end
        if ImGui.IsItemHovered() then ImGui.SetTooltip('Open this in its own little window you can move anywhere. It stays when the main window is hidden.') end
    end
end
-- A mailbox between tabs (e.g. the Help tab putting a command into the Commands box).
core.shared = {}

---------------------------------------------------------------------------
-- Writing other files safely: a copy of the old file goes to
-- <dump folder>\Backups\<where>\<file name> first (one per file, replaced by
-- the next save), and every write is read back to check it.
---------------------------------------------------------------------------
local function backupFor(path, where)
    local dir = core.dumpDir() .. '/Backups' .. ((where and where ~= '') and ('/' .. where) or '')
    return dir, dir .. '/' .. (tostring(path):match('([^/\\]+)$') or 'file')
end
core.backupFor = backupFor
core.safeWrite = function(path, text, where)
    local old = readFile(path)
    local backup = nil
    if old then
        local dir
        dir, backup = backupFor(path, where)
        if not ensureDir(dir) then return false, 'Could not make the backup folder ' .. winPath(dir) .. ' - nothing was changed.' end
        local b = io.open(backup, 'wb')
        if not b then return false, 'Could not write the backup - nothing was changed.' end
        b:write(old)
        b:close()
        if readFile(backup) ~= old then return false, 'The backup did not read back the same - nothing was changed.' end
    end
    local f, err = io.open(path, 'wb')
    if not f then return false, 'Could not write ' .. winPath(path) .. ': ' .. tostring(err) end
    f:write(text)
    f:close()
    if readFile(path) ~= text then
        return false, 'The file did not read back the same. The copy from before is ' .. winPath(backup or '(none)')
    end
    return true, backup
end
-- Read a settings file that is a Lua table ("return { ... }") without letting it run anything.
core.loadData = function(path)
    local fn, err = loadfile(path)
    if not fn then return nil, tostring(err) end
    if setfenv then setfenv(fn, {}) end
    local ok, v = pcall(fn)
    if not ok then return nil, tostring(v) end
    return v
end
-- Save a Lua table settings file the way MacroQuest tools do (mq.pickle), after a backup.
core.saveTable = function(path, t, where)
    local old = readFile(path)
    local backup = nil
    if old then
        local dir
        dir, backup = backupFor(path, where)
        if not ensureDir(dir) then return false, 'Could not make the backup folder - nothing was changed.' end
        local b = io.open(backup, 'wb')
        if not b then return false, 'Could not write the backup - nothing was changed.' end
        b:write(old)
        b:close()
    end
    if not mq.pickle then return false, 'This MacroQuest cannot save Lua tables.' end
    local ok, err = pcall(mq.pickle, path, t)
    if not ok then return false, 'Could not save: ' .. tostring(err) end
    local back = core.loadData(path)
    if type(back) ~= 'table' then
        return false, 'The saved file does not read back. The copy from before is ' .. winPath(backup or '(none)')
    end
    return true, backup
end

local ctx = { cfg = cfg, core = core }

---------------------------------------------------------------------------
-- Modules: find them, load them, switch them on/off, reload them
---------------------------------------------------------------------------
-- template.lua is an example, not a tab: it is never loaded.
local function discoverModules()
    local found = {}
    for _, name in ipairs(listDir(MODULES_DIR)) do
        local id = name:match('^(.-)%.lua$')
        if id and id ~= '' and id ~= 'template' then found[#found + 1] = id end
    end
    if #found == 0 then found = { 'setup' } end -- no folder listing: fall back to Setup
    return found
end

local function loadModule(id)
    local key = FOLDER .. '.modules.' .. id
    package.loaded[key] = nil
    local ok, def = pcall(require, key)
    if not ok then return nil, 'could not load: ' .. tostring(def), false end
    if type(def) ~= 'table' or type(def.draw) ~= 'function' then
        return nil, 'not a tab (it needs a draw function)', false
    end
    if type(def.label) ~= 'string' then
        return nil, 'skipped: this file is not an EQmanager 1.x tab', true
    end
    def.id = def.id or id
    def.order = tonumber(def.order) or 100
    return def, nil, false
end

local function refreshModules()
    state.modules = {}
    state.moduleOrder = {}
    for _, id in ipairs(discoverModules()) do
        local def, err, skipped = loadModule(id)
        local enabled = cfg.modules[id]
        if enabled == nil then enabled = true end
        state.modules[id] = { def = def, enabled = enabled, err = err, skipped = skipped }
        state.moduleOrder[#state.moduleOrder + 1] = id
    end
    table.sort(state.moduleOrder, function(a, b)
        local da, db = state.modules[a].def, state.modules[b].def
        local oa, ob = da and da.order or 1000, db and db.order or 1000
        if oa ~= ob then return oa < ob end
        return a < b
    end)
end

local function setModuleEnabled(id, on)
    local m = state.modules[id]
    if not m or m.enabled == on then return end
    m.enabled = on
    cfg.modules[id] = on
    markDirty()
    if m.def then
        if on and type(m.def.onEnable) == 'function' then pcall(m.def.onEnable, ctx) end
        if not on and type(m.def.onDisable) == 'function' then pcall(m.def.onDisable, ctx) end
    end
    addLog(string.format('Tab %s %s', id, on and 'on' or 'off'))
end

local function reloadModule(id)
    local m = state.modules[id]
    if not m then return end
    local def, err, skipped = loadModule(id)
    m.def, m.err, m.skipped, m.tickErr = def, err, skipped, nil
    if def and m.enabled and type(def.onEnable) == 'function' then pcall(def.onEnable, ctx) end
    addLog(err and ('Reload of ' .. id .. ' failed: ' .. err) or ('Reloaded ' .. id))
end

---------------------------------------------------------------------------
-- Look and feel (every push is counted, so the pops always match)
---------------------------------------------------------------------------
local THEME_NAMES = { 'Teal', 'Steel', 'Violet', 'Ember', 'Crimson' }
local THEMES = {
    Teal    = { 0.10, 0.68, 0.66 },
    Steel   = { 0.30, 0.58, 0.92 },
    Violet  = { 0.58, 0.42, 0.92 },
    Ember   = { 0.92, 0.47, 0.14 },
    Crimson = { 0.86, 0.24, 0.32 },
    Gold    = { 0.90, 0.72, 0.20 },
    Forest  = { 0.25, 0.66, 0.35 },
    Slate   = { 0.55, 0.60, 0.68 },
}

-- your own accent colour (Setup > Look & feel)
local function customRGB()
    local c = cfg.ui.customRGB
    if type(c) == 'table' and tonumber(c[1]) then return { tonumber(c[1]), tonumber(c[2]) or 0.5, tonumber(c[3]) or 0.5 } end
    return { 0.95, 0.55, 0.20 }
end
-- backgrounds behind everything (Setup > Look & feel); "Look's own" uses the look's grey
local BACKGROUNDS = {
    { id = 'look', label = "The look's own" },
    { id = 'night', label = 'Night', rgb = { 0.070, 0.080, 0.105 } },
    { id = 'midnight', label = 'Midnight blue', rgb = { 0.045, 0.065, 0.135 } },
    { id = 'charcoal', label = 'Charcoal', rgb = { 0.100, 0.100, 0.105 } },
    { id = 'plum', label = 'Plum', rgb = { 0.100, 0.055, 0.115 } },
    { id = 'forest', label = 'Forest', rgb = { 0.045, 0.095, 0.070 } },
    { id = 'ember', label = 'Ember', rgb = { 0.115, 0.060, 0.045 } },
    { id = 'black', label = 'Black', rgb = { 0.015, 0.015, 0.020 } },
}
-- each part of EQmanager in its own colour (its tab, buttons, headers and headings)
local GROUP_COLORS = {
    Home = { 0.30, 0.58, 0.92 }, Fix = { 0.88, 0.32, 0.34 }, Play = { 0.30, 0.74, 0.44 }, DPS = { 0.94, 0.50, 0.16 },
    Toons = { 0.64, 0.46, 0.94 }, Inventory = { 0.90, 0.72, 0.20 }, BiS = { 0.98, 0.86, 0.36 }, Maps = { 0.30, 0.78, 0.60 }, E3 = { 0.10, 0.70, 0.68 }, Hotkeys = { 0.90, 0.40, 0.64 },
    UI = { 0.25, 0.76, 0.90 }, Tools = { 0.52, 0.60, 0.82 }, Files = { 0.74, 0.55, 0.36 }, Help = { 0.58, 0.82, 0.42 },
    Setup = { 0.62, 0.64, 0.72 }, More = { 0.56, 0.56, 0.62 },
}
-- EverQuest classes: a colour and an icon each (MacroQuest's icon font; a missing icon just leaves the name)
local CLASS_SHORT = { warrior = 'WAR', paladin = 'PAL', ['shadow knight'] = 'SHD', cleric = 'CLR', druid = 'DRU', shaman = 'SHM',
    ranger = 'RNG', rogue = 'ROG', monk = 'MNK', bard = 'BRD', berserker = 'BER', beastlord = 'BST', wizard = 'WIZ',
    magician = 'MAG', enchanter = 'ENC', necromancer = 'NEC' }
local CLASS_COLORS = {
    WAR = { .78, .61, .43 }, PAL = { .96, .55, .73 }, SHD = { .62, .42, .80 }, CLR = { .92, .92, .95 }, DRU = { 1, .55, .10 }, SHM = { .20, .55, .95 },
    RNG = { .67, .83, .45 }, ROG = { 1, .93, .41 }, MNK = { .20, .95, .62 }, BRD = { .90, .60, .25 }, BER = { .86, .28, .28 }, BST = { .70, .52, .30 },
    WIZ = { .41, .80, .94 }, MAG = { .95, .52, .52 }, ENC = { .74, .62, .95 }, NEC = { .50, .76, .38 },
}
local CLASS_ICONS = {
    WAR = 'FA_SHIELD', PAL = 'FA_SHIELD', SHD = 'FA_SHIELD', CLR = 'FA_PLUS_SQUARE', DRU = 'FA_LEAF', SHM = 'FA_TINT',
    RNG = 'FA_TREE', ROG = 'FA_USER_SECRET', MNK = 'FA_HAND_ROCK_O', BRD = 'FA_MUSIC', BER = 'FA_GAVEL', BST = 'FA_PAW',
    WIZ = 'FA_FIRE', MAG = 'FA_PAW', ENC = 'FA_MAGIC', NEC = 'FA_BOLT',
}
-- the parts' colours as shipped; Look & feel can change each (cfg.ui.partColors), applied every frame
local GROUP_DEFAULTS = {}
for g, c in pairs(GROUP_COLORS) do GROUP_DEFAULTS[g] = { c[1], c[2], c[3] } end
local function applyPartColors()
    local pc = type(cfg.ui.partColors) == 'table' and cfg.ui.partColors or {}
    for g, c in pairs(GROUP_DEFAULTS) do
        local o = pc[g]
        GROUP_COLORS[g] = (type(o) == 'table' and tonumber(o[1])) and { o[1], o[2], o[3] } or c
    end
end

local function classShort(c)
    c = tostring(c or '')
    if CLASS_COLORS[c:upper()] then return c:upper() end
    return CLASS_SHORT[c:lower()]
end

-- Three looks (Setup > Look & feel). Each sets these; any of them can be changed by hand (cfg.ui.custom).
local LOOKS = {
    { id = 'clean', label = 'Clean', what = 'The 1.8 look: calm, rounded, plain lists.',
      rounding = 6, winRounding = 10, padding = { 9, 5 }, spacing = { 8, 7 }, winPadding = { 12, 10 }, border = 0,
      banner = 'full', tabIcons = true, rowIcons = false, rowColors = false, bg = 0.075, buttons = 0.50,
      groupColors = false, heading = 'green', chips = false, glow = 0, crew = true, barScale = 1 },
    { id = 'bold', label = 'Bold', what = 'Your pick: every part of EQmanager in its own colour, status chips, icons and colours in the lists, a big banner, framed buttons.',
      rounding = 8, winRounding = 12, padding = { 10, 6 }, spacing = { 9, 8 }, winPadding = { 14, 12 }, border = 1,
      banner = 'big', tabIcons = true, rowIcons = true, rowColors = true, bg = 0.060, buttons = 0.62,
      groupColors = true, heading = 'group', chips = true, glow = 1, crew = true, barScale = 1.25 },
    { id = 'compact', label = 'Compact', what = 'Fits the most on screen: tight spacing, a one-line banner, no icons on tabs.',
      rounding = 3, winRounding = 4, padding = { 6, 3 }, spacing = { 6, 4 }, winPadding = { 8, 6 }, border = 0,
      banner = 'line', tabIcons = false, rowIcons = true, rowColors = false, bg = 0.090, buttons = 0.46,
      groupColors = true, heading = 'accent', chips = true, glow = 0, crew = true, barScale = 0.85 },
}
local function currentLook()
    for _, L in ipairs(LOOKS) do if L.id == cfg.ui.look then return L end end
    return LOOKS[1]
end
local function lookOpt(name)
    local c = type(cfg.ui.custom) == 'table' and cfg.ui.custom[name]
    if c ~= nil then return c end
    return currentLook()[name]
end

local function bgRGB()
    for _, b in ipairs(BACKGROUNDS) do if b.id == cfg.ui.background and b.rgb then return b.rgb end end
    local bg = tonumber(lookOpt('bg')) or 0.075
    return { bg, bg + 0.008, bg + 0.028 }
end

local function pushTheme()
    local a = (cfg.ui.theme == 'Your own' and customRGB()) or THEMES[cfg.ui.theme] or THEMES.Teal
    local nc, nv = 0, 0
    local function col(name, r, g, b, al)
        local idx = ImGuiCol and ImGuiCol[name]
        if idx ~= nil and pcall(ImGui.PushStyleColor, idx, r, g, b, al or 1) then nc = nc + 1 end
    end
    local function var(name, x, y)
        local idx = ImGuiStyleVar and ImGuiStyleVar[name]
        if idx == nil then return end
        local ok
        if y ~= nil then ok = pcall(ImGui.PushStyleVar, idx, x, y) else ok = pcall(ImGui.PushStyleVar, idx, x) end
        if ok then nv = nv + 1 end
    end
    local function m(f, al) return math.min(a[1] * f, 1), math.min(a[2] * f, 1), math.min(a[3] * f, 1), al or 1 end
    col('Text', 0.92, 0.93, 0.96)
    col('TextDisabled', 0.55, 0.58, 0.65)
    local bgc = bgRGB()
    col('WindowBg', bgc[1], bgc[2], bgc[3], tonumber(cfg.ui.opacity) or 0.98)
    col('ChildBg', bgc[1] + 0.015, bgc[2] + 0.015, bgc[3] + 0.020, 0.55)
    col('PopupBg', 0.085, 0.095, 0.120, 0.98)
    local glow = tonumber(cfg.ui.glow ~= nil and cfg.ui.glow or lookOpt('glow')) or 0
    if glow > 0 then col('Border', m(0.85, 0.80)) else col('Border', 0.20, 0.23, 0.29) end
    col('FrameBg', 0.14, 0.155, 0.19)
    col('FrameBgHovered', 0.18, 0.20, 0.25)
    col('FrameBgActive', 0.22, 0.245, 0.31)
    col('TitleBg', 0.055, 0.062, 0.080)
    col('TitleBgActive', m(0.30))
    col('Button', m(tonumber(lookOpt('buttons')) or 0.50, 0.90))
    col('ButtonHovered', m(0.72))
    col('ButtonActive', m(0.95))
    col('Header', m(0.35, 0.85))
    col('HeaderHovered', m(0.52, 0.95))
    col('HeaderActive', m(0.68))
    col('Tab', 0.11, 0.12, 0.15)
    col('TabHovered', m(0.65))
    col('TabActive', m(0.55))
    col('CheckMark', m(1.35))
    col('SliderGrab', m(0.95))
    col('SliderGrabActive', m(1.25))
    col('Separator', m(0.32, 0.85))
    col('ScrollbarGrab', m(0.40, 0.70))
    col('ScrollbarGrabHovered', m(0.60))
    col('TableHeaderBg', m(0.22, 0.90))
    local r, wr = tonumber(lookOpt('rounding')) or 6, tonumber(lookOpt('winRounding')) or 10
    local pad, sp, wp = lookOpt('padding') or { 9, 5 }, lookOpt('spacing') or { 8, 7 }, lookOpt('winPadding') or { 12, 10 }
    var('WindowRounding', wr)
    var('FrameRounding', r)
    var('TabRounding', r)
    var('GrabRounding', math.max(0, r - 1))
    var('PopupRounding', wr)
    var('ChildRounding', wr)
    var('ScrollbarRounding', wr)
    var('WindowPadding', wp[1], wp[2])
    var('FramePadding', pad[1], pad[2])
    var('ItemSpacing', sp[1], sp[2])
    var('FrameBorderSize', tonumber(lookOpt('border')) or 0)
    var('WindowBorderSize', glow > 0 and glow or 1)
    return nc, nv
end

local function popTheme(nc, nv)
    if nv and nv > 0 then pcall(ImGui.PopStyleVar, nv) end
    if nc and nc > 0 then pcall(ImGui.PopStyleColor, nc) end
end

---------------------------------------------------------------------------
-- The window
---------------------------------------------------------------------------
-- The top row of tabs. Each tab file says which group it belongs to
-- (group = 'Play' and so on); a group with one tab shows it directly, a group
-- with more shows its own row of tabs inside. Tabs without a group go in More.
local GROUPS = { 'Home', 'Fix', 'Play', 'DPS', 'Toons', 'Inventory', 'BiS', 'Maps', 'E3', 'Hotkeys', 'UI', 'Tools', 'Files', 'Help', 'Setup', 'More' }
local GROUP_LABELS = { Home = 'Home', Play = 'Play', DPS = 'DPS & bots', Toons = 'Toons', Fix = 'Troubleshoot', Inventory = 'Inventory', BiS = 'BiS', Maps = 'Maps', E3 = 'E3 inis', Hotkeys = 'Hotkeys', UI = 'UI', Tools = 'Tools',
    Files = 'Files', Help = 'Help', Setup = 'Setup', More = 'More' }

local ICONS = nil
local function icon(name)
    if ICONS == nil then
        local ok, m = pcall(require, 'mq.Icons')
        ICONS = (ok and type(m) == 'table') and m or false
    end
    local g = ICONS and ICONS[name]
    return type(g) == 'string' and g or ''
end
core.icon = icon
local function withIcon(name, label)
    local g = icon(name)
    return (g ~= '' and (g .. '  ') or '') .. label
end
core.withIcon = withIcon
local function tabLabel(name, label)
    if lookOpt('tabIcons') == false then return label end
    return withIcon(name, label)
end
core.lookOpt = lookOpt
core.looks = LOOKS
core.currentLook = currentLook
core.themes = THEMES
core.backgrounds = BACKGROUNDS
core.groupColors = GROUP_COLORS
core.groupDefaults = GROUP_DEFAULTS
core.groupLabels = GROUP_LABELS
core.groups = GROUPS
core.classColor = function(c) return CLASS_COLORS[classShort(c) or ''] end
core.classIcon = function(c) return CLASS_ICONS[classShort(c) or ''] end
core.classShort = classShort
-- a toon's button: its class icon, in its class colour (gold when it is the one picked); true when clicked
core.toonButton = function(name, class, id, selected)
    local c = CLASS_COLORS[classShort(class) or ''] or { 0.45, 0.55, 0.75 }
    local n = 0
    if ImGuiCol and lookOpt('groupColors') ~= false then
        local f = selected and 1.0 or 0.50
        local base = selected and { 0.90, 0.66, 0.22 } or c
        for _, x in ipairs({ { ImGuiCol.Button, f }, { ImGuiCol.ButtonHovered, math.min(f + 0.25, 1) }, { ImGuiCol.ButtonActive, 1 } }) do
            if pcall(ImGui.PushStyleColor, x[1], math.min(base[1] * x[2], 1), math.min(base[2] * x[2], 1), math.min(base[3] * x[2], 1), 0.95) then n = n + 1 end
        end
        if pcall(ImGui.PushStyleColor, ImGuiCol.Text, 1, 1, 1, 1) then n = n + 1 end
    elseif selected and ImGuiCol then
        if pcall(ImGui.PushStyleColor, ImGuiCol.Button, 0.85, 0.62, 0.20, 0.95) then n = n + 1 end
    end
    local clicked = ImGui.SmallButton(withIcon(CLASS_ICONS[classShort(class) or ''] or 'FA_USER', tostring(name)):gsub('%%', '%%%%') .. '##' .. id)
    if n > 0 then pcall(ImGui.PopStyleColor, n) end
    return clicked
end

-- a coloured chip (a small button in a colour, white text); true when clicked
core.chip = function(label, rgb, id, tip)
    rgb = rgb or { 0.5, 0.5, 0.6 }
    local n = 0
    if ImGuiCol then
        for _, c in ipairs({ { ImGuiCol.Button, 0.55 }, { ImGuiCol.ButtonHovered, 0.78 }, { ImGuiCol.ButtonActive, 1.0 } }) do
            if pcall(ImGui.PushStyleColor, c[1], math.min(rgb[1] * c[2], 1), math.min(rgb[2] * c[2], 1), math.min(rgb[3] * c[2], 1), 0.92) then n = n + 1 end
        end
        if pcall(ImGui.PushStyleColor, ImGuiCol.Text, 1, 1, 1, 1) then n = n + 1 end
    end
    local clicked = ImGui.SmallButton(label .. '##chip_' .. tostring(id))
    if n > 0 then pcall(ImGui.PopStyleColor, n) end
    if tip and ImGui.IsItemHovered() then ImGui.SetTooltip(tip) end
    return clicked
end
local GROUP_ICONS = { Home = 'FA_HOME', Play = 'FA_PLAY_CIRCLE', DPS = 'FA_BAR_CHART', Toons = 'FA_ID_CARD', Fix = 'FA_MEDKIT', Inventory = 'FA_SHOPPING_BAG', BiS = 'FA_TROPHY', Maps = 'FA_MAP', E3 = 'FA_SHIELD', Hotkeys = 'FA_KEYBOARD_O',
    UI = 'FA_PAINT_BRUSH', Tools = 'FA_WRENCH', Files = 'FA_FOLDER_OPEN', Help = 'FA_LIFE_RING', Setup = 'FA_SLIDERS', More = 'FA_ELLIPSIS_H' }
local TAB_ICONS = {
    overview = 'FA_HOME', commands = 'FA_TERMINAL', burns = 'FA_FIRE', toggles = 'FA_TOGGLE_ON', scripts = 'FA_CODE', database = 'FA_DATABASE',
    inventory = 'FA_SHOPPING_BAG', e3inis = 'FA_SHIELD', socials = 'FA_COMMENTS', hotbars = 'FA_TH', buttonmaster = 'FA_TH_LARGE',
    skins = 'FA_PAINT_BRUSH', layouts = 'FA_COLUMNS', eqsettings = 'FA_DESKTOP', gamefiles = 'FA_FILES_O', favorites = 'FA_STAR',
    tools = 'FA_CODE', plugins = 'FA_PUZZLE_PIECE', macros = 'FA_LIST', folders = 'FA_FOLDER', locations = 'FA_MAP_MARKER',
    report = 'FA_FILE_TEXT_O', help = 'FA_QUESTION_CIRCLE', setup = 'FA_USERS', modules = 'FA_CUBES', dps = 'FA_BAR_CHART', captures = 'FA_CAMERA', look = 'FA_PAINT_BRUSH', toons = 'FA_ID_CARD', troubleshoot = 'FA_MEDKIT', start = 'FA_FLAG', aidump = 'FA_ARCHIVE', bis = 'FA_TROPHY', fightstats = 'FA_LINE_CHART', debuffs = 'FA_EXCLAMATION_TRIANGLE', livedps = 'FA_TACHOMETER', bots = 'FA_USERS', windows = 'FA_WINDOW_RESTORE', turnins = 'FA_HANDSHAKE_O', updates = 'FA_REFRESH', maps = 'FA_MAP',
}

-- Long explanations fold into one grey line: hover to read, click to open (Details shows them all)
local function wrapTip(text)
    local ok = pcall(ImGui.BeginTooltip)
    if ok then
        pcall(ImGui.PushTextWrapPos, 460)
        ImGui.Text(text)
        pcall(ImGui.PopTextWrapPos)
        pcall(ImGui.EndTooltip)
    end
end
state.openInfo = state.openInfo or {}
local function folded(orig, text, limit)
    text = tostring(text or '')
    if #text <= limit then return orig(text) end
    if state.openInfo[text] then
        orig(text)
        if ImGui.IsItemHovered() then ImGui.SetTooltip('Click to fold it again.') end
        if ImGui.IsItemClicked and ImGui.IsItemClicked() then state.openInfo[text] = nil end
        return
    end
    local teaser = text:sub(1, 60):gsub('%s+%S*$', ''):gsub('%%+$', '')
    local g = icon('FA_INFO_CIRCLE')
    state.plainDisabled((g ~= '' and (g .. ' ') or '(i) ') .. teaser .. ' ...')
    if ImGui.IsItemHovered() then wrapTip(text) end
    if ImGui.IsItemClicked and ImGui.IsItemClicked() then state.openInfo[text] = true end
end
local function compactDraw(fn)
    if cfg.ui.details or state.noFold then return pcall(fn) end
    local W, D = ImGui.TextWrapped, ImGui.TextDisabled
    state.plainDisabled = D
    ImGui.TextWrapped = function(t, ...) if select('#', ...) > 0 then return W(t, ...) end folded(W, t, 72) end
    ImGui.TextDisabled = function(t, ...) if select('#', ...) > 0 then return D(t, ...) end folded(D, t, 140) end
    local ok, err = pcall(fn)
    ImGui.TextWrapped, ImGui.TextDisabled = W, D
    return ok, err
end

local function groupOf(m)
    local g = m.def and m.def.group
    if type(g) == 'string' and GROUP_LABELS[g] then return g end
    return 'More'
end

local function beginTab(label, select)
    if select and ImGuiTabItemFlags and ImGuiTabItemFlags.SetSelected then
        local ok, r = pcall(ImGui.BeginTabItem, label, nil, ImGuiTabItemFlags.SetSelected)
        if ok then return r end
    end
    return ImGui.BeginTabItem(label)
end

local function tab(label, fn, select)
    if beginTab(label, select) then
        local ok, err = compactDraw(fn)
        if not ok then
            ImGui.TextColored(0.96, 0.46, 0.46, 1, esc('Something went wrong in this tab: ' .. tostring(err)))
        end
        ImGui.EndTabItem()
    end
end

local function drawModulesTab()
    ImGui.TextWrapped('Each tab is a file in the modules folder. Untick one and its tab goes away - the rest keeps working. Reload re-reads the file, so you can change a tab in Notepad++ and reload it here without restarting.')
    ImGui.Separator()
    for _, id in ipairs(state.moduleOrder) do
        local m = state.modules[id]
        ImGui.PushID('mod_' .. id)
        local ok, err = pcall(function()
            if m.skipped then
                ImGui.TextDisabled(esc(id .. '.lua - ' .. tostring(m.err)))
                return
            end
            local nv = ImGui.Checkbox('##on', m.enabled)
            if type(nv) == 'boolean' and nv ~= m.enabled then setModuleEnabled(id, nv) end
            ImGui.SameLine()
            ImGui.Text(esc(m.def and m.def.label or (id .. ' (broken)')))
            if m.def then
                ImGui.SameLine()
                ImGui.TextDisabled(esc('(' .. GROUP_LABELS[groupOf(m)] .. ')'))
            end
            ImGui.SameLine()
            if ImGui.SmallButton('Reload') then reloadModule(id) end
            if m.err then
                ImGui.SameLine()
                ImGui.TextColored(0.96, 0.46, 0.46, 1, esc(m.err))
            elseif m.tickErr then
                ImGui.SameLine()
                ImGui.TextColored(0.96, 0.78, 0.35, 1, esc('background work hit a problem: ' .. m.tickErr))
            elseif m.def and m.def.version then
                ImGui.SameLine()
                ImGui.TextDisabled(esc('v' .. tostring(m.def.version)))
            end
        end)
        if not ok then ImGui.TextColored(0.96, 0.46, 0.46, 1, esc(tostring(err))) end
        ImGui.PopID()
    end
    ImGui.Separator()
    if ImGui.Button('Run setup again') then
        state.setupRerun = true
        addLog('Setup opened again')
    end
    ImGui.SameLine()
    if ImGui.Button('Save settings now') then
        saveConfig()
        addLog('Settings saved')
    end
    ImGui.SameLine()
    if ImGui.Button('Find new tabs') then
        refreshModules()
        addLog('Looked for new tabs')
    end
    ImGui.Separator()
    ImGui.Text('Look:')
    ImGui.SameLine()
    local ti = 1
    for i, n in ipairs(THEME_NAMES) do if n == cfg.ui.theme then ti = i end end
    ImGui.SetNextItemWidth(120)
    local nt = ImGui.Combo('Colour##eqm_theme', ti, THEME_NAMES, #THEME_NAMES)
    if type(nt) == 'number' and nt ~= ti and THEME_NAMES[nt] then cfg.ui.theme = THEME_NAMES[nt]; markDirty() end
    ImGui.SameLine()
    ImGui.Text(esc(string.format('Text size %d%%', math.floor((cfg.ui.scale or 1) * 100 + 0.5))))
    ImGui.SameLine()
    if ImGui.SmallButton(' - ') then cfg.ui.scale = math.max(0.7, (cfg.ui.scale or 1) - 0.1); markDirty() end
    ImGui.SameLine()
    if ImGui.SmallButton(' + ') then cfg.ui.scale = math.min(1.8, (cfg.ui.scale or 1) + 0.1); markDirty() end
    local popped = {}
    for k, v in pairs(cfg.popouts or {}) do popped[#popped + 1] = { key = k, title = v.title } end
    table.sort(popped, function(a, b) return a.key < b.key end)
    if #popped > 0 then
        ImGui.Separator()
        ImGui.Text('Popped-out windows:')
        for i, p in ipairs(popped) do
            ImGui.SameLine()
            if ImGui.SmallButton(tostring(p.title) .. ' (put back)##popin' .. i) then
                cfg.popouts[p.key] = nil
                markDirty()
            end
        end
    end
    ImGui.Separator()
    ImGui.Text(esc(string.format('EQmanager %s%s', VERSION, personalLoaded and ' - personal settings loaded' or '')))
    ImGui.Text('Recent activity:')
    if #state.log == 0 then ImGui.TextDisabled('Nothing yet.') end
    for _, line in ipairs(state.log) do ImGui.TextDisabled(esc(line)) end
end

local function lighten(c, f) return { c[1] + (1 - c[1]) * f, c[2] + (1 - c[2]) * f, c[3] + (1 - c[3]) * f } end
local function headingFor(g)
    local mode = cfg.ui.heading or lookOpt('heading') or 'green'
    if mode == 'group' and GROUP_COLORS[g] and lookOpt('groupColors') ~= false then return lighten(GROUP_COLORS[g], 0.35) end
    if mode == 'group' or mode == 'accent' then
        local a = (cfg.ui.theme == 'Your own' and customRGB()) or THEMES[cfg.ui.theme] or THEMES.Teal
        return lighten(a, 0.35)
    end
    if mode == 'gold' then return { 0.97, 0.83, 0.42 } end
    if mode == 'white' then return { 0.96, 0.97, 0.99 } end
    return nil
end
if not state.realTextColored then
    state.realTextColored = ImGui.TextColored
    pcall(function()
        ImGui.TextColored = function(r, g, b, a, ...)
            local h = state.headingRGB
            if h and r == 0.52 and g == 0.86 and b == 0.62 then return state.realTextColored(h[1], h[2], h[3], a, ...) end
            return state.realTextColored(r, g, b, a, ...)
        end
    end)
end
-- push a group's colour onto tabs (for its own tab) or onto everything inside it
local function pushGroupColors(g, inside)
    local c = GROUP_COLORS[g]
    if not (c and ImGuiCol and lookOpt('groupColors') ~= false) then return 0 end
    local n = 0
    local function col(idx, f, al)
        if idx ~= nil and pcall(ImGui.PushStyleColor, idx, math.min(c[1] * f, 1), math.min(c[2] * f, 1), math.min(c[3] * f, 1), al or 1) then n = n + 1 end
    end
    col(ImGuiCol.Tab, 0.30, 0.85); col(ImGuiCol.TabHovered, 0.75); col(ImGuiCol.TabActive, 0.62)
    if inside then
        col(ImGuiCol.Button, tonumber(lookOpt('buttons')) or 0.55, 0.90); col(ImGuiCol.ButtonHovered, 0.78); col(ImGuiCol.ButtonActive, 1.0)
        col(ImGuiCol.Header, 0.40, 0.85); col(ImGuiCol.HeaderHovered, 0.58, 0.95); col(ImGuiCol.HeaderActive, 0.72)
        col(ImGuiCol.CheckMark, 1.35); col(ImGuiCol.SliderGrab, 0.95); col(ImGuiCol.SliderGrabActive, 1.25)
        col(ImGuiCol.Separator, 0.45, 0.80); col(ImGuiCol.TableHeaderBg, 0.26, 0.90); col(ImGuiCol.FrameBgActive, 0.30, 0.90)
    end
    return n
end
local function popN(n) if n and n > 0 then pcall(ImGui.PopStyleColor, n) end end

-- EverQuest's art on? (core.art is lib/art.lua, loaded with the other libraries)
local function artOn() return cfg.ui.art ~= false and core.art ~= nil end

-- dropdown sections (CollapsingHeader) start closed every time EQmanager starts - ImGui would otherwise reopen
-- the ones that were open last time. Once per section per run; opened after that, a section stays open.
-- (Each Lua script has its own ImGui table, so this changes EQmanager's windows only.) Look & feel can turn it off.
do
    local orig = ImGui.CollapsingHeader
    if type(orig) == 'function' and not rawget(ImGui, '__eqmHeadersClosed') then
        rawset(ImGui, '__eqmHeadersClosed', true)
        ImGui.CollapsingHeader = function(label, ...)
            if cfg.ui.headersClosed ~= false then
                local cond = (ImGuiCond and ImGuiCond.Once) or 2
                if not pcall(function() ImGui.SetNextItemOpen(false, cond) end) then
                    pcall(function() ImGui.SetNextTreeNodeOpen(false, cond) end)
                end
            end
            return orig(label, ...)
        end
    end
end

-- how to use each tab, and what it means for your game (lib/tabhelp.lua): one line at the top of every tab,
-- "How to use" opens the steps. Look & feel can turn the boxes off. Column help is shown on table headers.
local TABHELP = nil
local function tabHelp()
    if TABHELP == nil then
        local f = loadfile(core.scriptDir .. '/lib/tabhelp.lua')
        local ok, m = false, nil
        if f then ok, m = pcall(f) end
        TABHELP = (ok and type(m) == 'table') and m or false
        if TABHELP and core.sortTable then core.sortTable.help = function(id, h) return TABHELP.column(id, h) end end
    end
    return TABHELP or nil
end
local function drawTabHelp(id)
    local H = tabHelp()
    if cfg.ui.tabHelp == false then return end
    local h = H and H.tabs[id]
    if not h then return end
    cfg.ui.helpOpen = type(cfg.ui.helpOpen) == 'table' and cfg.ui.helpOpen or {}
    local open = cfg.ui.helpOpen[id] == true
    if ImGui.SmallButton((open and withIcon('FA_QUESTION_CIRCLE', 'Hide how to use') or withIcon('FA_QUESTION_CIRCLE', 'How to use')) .. '##th_' .. id) then
        cfg.ui.helpOpen[id] = not open; markDirty()
    end
    ImGui.SameLine()
    ImGui.TextColored(0.62, 0.78, 0.95, 1, esc(h.tip or ''))
    if open then
        for i, line in ipairs(h.use or {}) do ImGui.TextColored(0.85, 0.88, 0.95, 1, esc('  ' .. i .. '. ' .. line)) end
        if h.game then ImGui.TextColored(0.52, 0.86, 0.62, 1, esc('  What it means for your game: ' .. h.game)) end
    end
    ImGui.Separator()
end

local function drawGroups()
    local byGroup = {}
    for _, id in ipairs(state.moduleOrder) do
        local m = state.modules[id]
        local entry = nil
        if m.enabled and m.def then
            entry = { id = id, label = m.def.label, fn = function()
                if cfg.ui.lastTab ~= id then cfg.ui.lastTab = id; markDirty() end
                pcall(drawTabHelp, id)
                m.def.draw(ctx)
            end }
        elseif m.enabled and m.err and not m.skipped then
            entry = { id = id, label = id, fn = function()
                ImGui.TextColored(0.96, 0.46, 0.46, 1, esc('This tab could not load: ' .. m.err))
                if ImGui.Button('Try loading it again') then reloadModule(id) end
            end }
        end
        if entry then
            local g = groupOf(m)
            byGroup[g] = byGroup[g] or {}
            table.insert(byGroup[g], entry)
        end
    end
    byGroup.Setup = byGroup.Setup or {}
    table.insert(byGroup.Setup, { id = 'modules', label = 'Modules', fn = drawModulesTab })
    -- a tab asked for from code (core.goTab): select its group and itself this frame
    local jump, jumpGroup = state.jumpTo, nil
    if jump then
        for g, items in pairs(byGroup) do
            for _, e in ipairs(items) do if e.id == jump then jumpGroup = g end end
        end
    end
    for _, g in ipairs(GROUPS) do
        local items = byGroup[g]
        if items and #items >= 1 then
            local single = #items == 1
            local label = single and (tabLabel(TAB_ICONS[items[1].id] or GROUP_ICONS[g], items[1].label) .. '##top_' .. items[1].id)
                or (tabLabel(GROUP_ICONS[g], GROUP_LABELS[g]) .. '##grp_' .. g)
            local nTab = pushGroupColors(g, false)
            local open = beginTab(label, jumpGroup == g)
            popN(nTab)
            if open then
                local nIn = pushGroupColors(g, true)
                state.headingRGB = headingFor(g)
                if artOn() and cfg.ui.artParts ~= false then
                    local nm = (type(cfg.ui.artPart) == 'table' and cfg.ui.artPart[g]) or core.art.PARTS[g]
                    local okP, drew = pcall(core.art.image, core, nm, 22, 1)
                    if okP and drew then
                        ImGui.SameLine()
                        local c = GROUP_COLORS[g] or { 0.8, 0.8, 0.8 }
                        ImGui.TextColored(c[1], c[2], c[3], 1, esc(GROUP_LABELS[g] or g))
                    end
                end
                if single then
                    local ok, err = compactDraw(items[1].fn)
                    if not ok then ImGui.TextColored(0.96, 0.46, 0.46, 1, esc('Something went wrong in this tab: ' .. tostring(err))) end
                elseif ImGui.BeginTabBar('eqm_sub_' .. g) then
                    for _, e in ipairs(items) do tab(tabLabel(TAB_ICONS[e.id] or (state.modules[e.id] and state.modules[e.id].def and state.modules[e.id].def.icon), e.label) .. '##sub_' .. e.id, e.fn, jump == e.id) end
                    ImGui.EndTabBar()
                end
                state.headingRGB = nil
                popN(nIn)
                ImGui.EndTabItem()
            end
        end
    end
    if jump then state.jumpTo = nil end
end

local function drawBanner()
    local mode = lookOpt('banner') or 'full'
    if mode == 'off' then return end
    local a = THEMES[cfg.ui.theme] or THEMES.Teal
    local base = cfg.ui.scale or 1
    if artOn() and (cfg.ui.artEmblem or 'quellious.dds') ~= '' then
        local okA, drew = pcall(core.art.image, core, cfg.ui.artEmblem or 'quellious.dds', math.floor(32 * base), tonumber(cfg.ui.artEmblemFrames) or 1, 10)
        if okA and drew then ImGui.SameLine() end
    end
    pcall(ImGui.SetWindowFontScale, base * ((mode == 'big' and 1.7) or (mode == 'line' and 1.0) or 1.45))
    ImGui.TextColored(math.min(a[1] * 1.25, 1), math.min(a[2] * 1.25, 1), math.min(a[3] * 1.25, 1), 1, esc(withIcon('FA_CUBES', 'EQmanager')))
    pcall(ImGui.SetWindowFontScale, base)
    ImGui.SameLine()
    ImGui.TextDisabled(esc('v' .. VERSION))
    ImGui.SameLine()
    if artOn() and (cfg.ui.artTwinkle or 'speloa.png') ~= '' then
        local okT, drew = pcall(core.art.image, core, cfg.ui.artTwinkle or 'speloa.png', math.floor(20 * base), tonumber(cfg.ui.artTwinkleFrames) or 4, 14)
        if okT and drew then ImGui.SameLine() end
    end
    local e3 = e3State()
    local dot = icon('FA_CIRCLE')
    if lookOpt('chips') ~= false and cfg.ui.chips ~= false then
        -- status chips: your toon in its class colour, the network, E3, DPS and Bot watcher, and what Troubleshoot found
        local cls = nil
        pcall(function() cls = mq.TLO.Me.Class.ShortName() end)
        if core.chip(withIcon(CLASS_ICONS[classShort(cls) or ''] or 'FA_USER', me()), CLASS_COLORS[classShort(cls) or ''] or { 0.5, 0.6, 0.8 }, 'me', 'This toon (' .. tostring(cls or '?') .. '). Click: Toons.') then core.goTab('toons') end
        ImGui.SameLine()
        if core.chip(withIcon('FA_SITEMAP', netLabel()), { 0.35, 0.55, 0.90 }, 'net', 'How commands reach the other toons. Click: Setup.') then core.goTab('setup') end
        ImGui.SameLine()
        local e3c = (e3 == 'running' and { 0.30, 0.80, 0.45 }) or (e3 == 'paused' and { 0.95, 0.72, 0.25 }) or { 0.55, 0.57, 0.62 }
        if core.chip(withIcon('FA_CIRCLE', (e3 == 'running' and 'E3 running') or (e3 == 'paused' and 'E3 paused') or 'E3 not answering'), e3c, 'e3', 'Click: Play > Toggles.') then core.goTab('toggles') end
        ImGui.SameLine()
        local dbwOn = core.scriptRunning('eqmanager/dbw')
        if core.chip(withIcon('FA_BAR_CHART', dbwOn and 'DPS on' or 'DPS off'), dbwOn and { 0.94, 0.50, 0.16 } or { 0.50, 0.50, 0.55 }, 'dps', 'DPS and Bot watcher. Click: DPS & bots.') then core.goTab('dps') end
        local tc = core.shared.tsCounts
        if tc and (tc.error or 0) + (tc.warn or 0) > 0 then
            ImGui.SameLine()
            local txt = (tc.error or 0) > 0 and string.format('%d to fix', tc.error) or string.format('%d to look at', tc.warn)
            if core.chip(withIcon('FA_MEDKIT', txt), (tc.error or 0) > 0 and { 0.88, 0.30, 0.32 } or { 0.92, 0.62, 0.25 }, 'ts', 'What Troubleshoot found. Click to see it.') then core.goTab('troubleshoot') end
        end
        -- the bot watchers: how many toons report (DPS & bots > Bots)
        local bw = core.shared.bots
        if bw and (bw.total or 0) > 0 then
            ImGui.SameLine()
            local good = bw.ok == bw.total
            if core.chip(withIcon('FA_USERS', string.format('Bots %d/%d', bw.ok, bw.total)), good and { 0.30, 0.72, 0.42 } or { 0.92, 0.55, 0.22 }, 'bots',
                good and 'Every toon\'s bot watcher is reporting. Click: DPS & bots > Bots.' or 'Not every toon\'s bot watcher is reporting. Click: DPS & bots > Bots (Start).') then core.goTab('bots') end
        end
        -- a newer EQmanager is out (Setup > Updates found it)
        if core.shared.updateAvailable then
            ImGui.SameLine()
            local p = 0.75 + 0.25 * math.abs(math.sin(os.clock() * 2.5))
            if core.chip(withIcon('FA_ARROW_CIRCLE_UP', 'Update ' .. tostring(core.shared.updateAvailable)), { 0.25 * p, 0.78 * p, 0.42 * p }, 'upd',
                'EQmanager ' .. tostring(core.shared.updateAvailable) .. ' is out (you have ' .. VERSION .. '). Click: Setup > Updates.') then core.goTab('updates') end
        end
    else
        ImGui.TextColored(0.80, 0.84, 0.92, 1, esc('   ' .. withIcon('FA_USER', me())))
        ImGui.SameLine()
        ImGui.TextColored(0.62, 0.70, 0.85, 1, esc('   ' .. withIcon('FA_SITEMAP', netLabel())))
        ImGui.SameLine()
        if e3 == 'running' then ImGui.TextColored(0.40, 0.86, 0.52, 1, esc('   ' .. (dot ~= '' and dot .. ' ' or '') .. 'E3 running'))
        elseif e3 == 'paused' then ImGui.TextColored(0.96, 0.78, 0.35, 1, esc('   ' .. (dot ~= '' and dot .. ' ' or '') .. 'E3 paused'))
        else ImGui.TextColored(0.60, 0.62, 0.68, 1, esc('   ' .. (dot ~= '' and dot .. ' ' or '') .. 'E3 not answering')) end
    end
    ImGui.SameLine()
    local label = withIcon('FA_INFO_CIRCLE', cfg.ui.details and 'Details: shown' or 'Details: folded')
    if ImGui.SmallButton(label .. '##eqm_details') then cfg.ui.details = not cfg.ui.details; markDirty() end
    if ImGui.IsItemHovered() then ImGui.SetTooltip('Long explanations are folded into one grey line: hover to read one, click to open it. This shows them all.') end
    ImGui.SameLine()
    -- try the next look (Setup > Look & feel has them all, and every setting)
    local L = currentLook()
    if ImGui.SmallButton(withIcon('FA_PAINT_BRUSH', 'Look: ' .. L.label) .. '##eqm_lookcycle') then
        local idx = 1
        for i, x in ipairs(LOOKS) do if x.id == L.id then idx = i end end
        cfg.ui.look = LOOKS[(idx % #LOOKS) + 1].id
        markDirty()
    end
    if ImGui.IsItemHovered() then ImGui.SetTooltip(esc(L.what .. '  Click for the next look; Setup > Look & feel has every setting.')) end
    if mode == 'big' then
        -- a rainbow of the parts' colours under the big banner
        local okW, avail = pcall(function() return ImGui.GetContentRegionAvail() end)
        local width = (okW and type(avail) == 'number' and avail) or (okW and type(avail) == 'table' and avail.x) or 600
        if lookOpt('groupColors') ~= false and width > 100 then
            local B = state.barsLib
            if B == nil then
                local f = loadfile(core.scriptDir .. '/lib/bars.lua')
                local okB, m2 = false, nil
                if f then okB, m2 = pcall(f) end
                B = (okB and type(m2) == 'table') and m2 or false
                state.barsLib = B
            end
            if B then
                local parts = {}
                for _, g in ipairs(GROUPS) do if GROUP_COLORS[g] then parts[#parts + 1] = { 1, GROUP_COLORS[g] } end end
                B.stack(parts, width - 4, 4)
            else
                ImGui.Separator()
            end
        else
            pcall(ImGui.PushStyleColor, ImGuiCol.Separator, a[1], a[2], a[3], 0.9)
            ImGui.Separator()
            pcall(ImGui.PopStyleColor, 1)
        end
    else
        ImGui.Separator()
    end
end

local function drawBody()
    if state.drawErr then
        ImGui.TextColored(0.96, 0.46, 0.46, 1, esc('Problem drawing the window: ' .. state.drawErr))
    end
    pcall(drawBanner)
    -- a newer EQmanager is out: say so across the top of the window, on
    -- every tab, with one click to update. "Not now" hides it until a
    -- still-newer version comes out (the dismissed version is remembered).
    local ua = core.shared.updateAvailable
    if ua then
        cfg.update = type(cfg.update) == 'table' and cfg.update or {}
        if cfg.update.dismissed ~= tostring(ua) then
            ImGui.TextColored(0.97, 0.83, 0.42, 1, esc('EQmanager ' .. tostring(ua) .. ' is out - you have ' .. VERSION .. '.'))
            ImGui.SameLine()
            local pushed = 0
            if ImGuiCol and pcall(ImGui.PushStyleColor, ImGuiCol.Button, 0.85, 0.65, 0.15, 1) then pushed = pushed + 1 end
            if ImGuiCol and pcall(ImGui.PushStyleColor, ImGuiCol.ButtonHovered, 0.95, 0.75, 0.25, 1) then pushed = pushed + 1 end
            if ImGui.Button(core.withIcon('FA_DOWNLOAD', 'Update now') .. '##eqm_updatenow') then
                core.shared.updateGo = true
                core.goTab('updates')
            end
            if pushed > 0 then pcall(ImGui.PopStyleColor, pushed) end
            ImGui.SameLine()
            if ImGui.SmallButton('Not now##eqm_updatenotnow') then cfg.update.dismissed = tostring(ua); markDirty() end
            if ImGui.IsItemHovered() then ImGui.SetTooltip('Hides this until a newer version than ' .. tostring(ua) .. ' comes out.') end
            ImGui.Separator()
        end
    end
    drawTargetBar()
    ImGui.SameLine()
    if ImGui.SmallButton(withIcon('FA_COMPRESS', 'Mini') .. '##eqm_mini') then state.mini = true; state.open = false; cfg.ui.mini = true; markDirty() end
    if ImGui.IsItemHovered() then ImGui.SetTooltip('Shrink EQmanager to a small button you can drag anywhere.') end
    ImGui.Separator()
    local wizardOnly = (not cfg.setupDone) or state.setupRerun
    state.noFold = wizardOnly           -- first-run setup keeps every word
    if state.sizeBumped then state.sizeBumped = nil; markDirty() end
    if ImGui.BeginTabBar('eqmtabs') then
        if wizardOnly then
            -- First run (or "Run setup again"): only Setup, so nobody stares at empty tabs.
            local m = state.modules['setup']
            if m and m.def and m.enabled then
                tab('Setup##tab_setup', function() pcall(drawTabHelp, 'setup'); m.def.draw(ctx) end)
            else
                tab('Setup##tab_setup', function()
                    ImGui.TextWrapped(esc('Setup could not load: ' .. tostring(m and m.err or 'modules/setup.lua is missing')))
                end)
            end
        else
            drawGroups()
        end
        ImGui.EndTabBar()
    end
end

-- the icon for a popped-out part
local POP_ICONS = { burns = 'burns', bars = 'bars', usebars = 'bars', favorites = 'tools', tools = 'tools', bis = 'bis', toons = 'toons', dps = 'dps', fightstats = 'dps', database = 'database', commands = 'commands', toggles = 'toggles', e3inis = 'e3inis', inventory = 'inventory', maps = 'maps', report = 'report', overview = 'overview' , debuffs = 'debuff'}
local function iconsOn() return cfg.ui.collapseToIcon ~= false and core.minicon ~= nil end

local function drawPopouts()
    if type(cfg.popouts) ~= 'table' then return end
    local keys = {}
    for k in pairs(cfg.popouts) do keys[#keys + 1] = k end
    table.sort(keys)
    local flags = (ImGuiWindowFlags and ImGuiWindowFlags.AlwaysAutoResize) or 0
    for _, key in ipairs(keys) do
        local info = cfg.popouts[key]
        local mid, part = key:match('^([^:]+):(.*)$')
        local m = mid and state.modules[mid]
        if type(info) == 'table' and info.icon and iconsOn() then
            info.iconPos = type(info.iconPos) == 'table' and info.iconPos or { x = 100 + (state.popN or 0) * 60, y = 100 }
            state.popN = (state.popN or 0) + 1
            local gc = (m and m.def and GROUP_COLORS[m.def.group or '']) or nil
            local picon = POP_ICONS[mid or ''] or (key:find(':bar') and 'bars') or 'default'
            if picon == 'debuff' and (tonumber(core.shared.debuffed) or 0) > 0 then picon = 'debuff_alert' end
            local clicked = core.minicon.draw('pop_' .. key, { icon = picon, title = tostring(info.title or key),
                glyph = tostring(info.title or key):sub(1, 2), small = info.iconSmall == true, pos = info.iconPos, color = gc and { gc[1], gc[2], gc[3], 0.95 } or nil,
                tip = tostring(info.title or key) .. '\nClick to open it again.', onMoved = markDirty,
                onSmall = function(v) info.iconSmall = v; markDirty() end, onClose = function() cfg.popouts[key] = nil; markDirty() end })
            if clicked then info.icon = false; info.uncollapse = true; markDirty() end
            goto nextPop
        end
        local nc, nv = pushTheme()
        if state.applyPops then setNextPos(100 + (state.popN or 0) * 30, 100 + (state.popN or 0) * 30, ImGuiCond.Always) end
        state.popN = (state.popN or 0) + 1
        if type(info) == 'table' and info.uncollapse then pcall(ImGui.SetNextWindowCollapsed, false, ImGuiCond.Always); info.uncollapse = false end
        local open, show = ImGui.Begin(tostring(info and info.title or key) .. '##pop_' .. key, true, flags)
        if offScreen() then state.resetPops = true end
        if type(info) == 'table' and iconsOn() and ImGui.IsWindowCollapsed and ImGui.IsWindowCollapsed() then info.icon = true; markDirty() end
        if show then
            pcall(ImGui.SetWindowFontScale, cfg.ui.scale or 1)
            if m and m.enabled and m.def and type(m.def.drawPopout) == 'function' then
                local ok, err = pcall(m.def.drawPopout, ctx, part)
                if not ok then ImGui.TextColored(0.96, 0.46, 0.46, 1, esc(tostring(err))) end
            else
                ImGui.TextDisabled('This part is not there any more (its tab is off or gone). Close this window.')
            end
            pcall(ImGui.SetWindowFontScale, 1)
        end
        ImGui.End()
        popTheme(nc, nv)
        if open == false then
            cfg.popouts[key] = nil
            markDirty()
        end
        ::nextPop::
    end
end

-- place the next window: MacroQuest takes (x, y, cond) or (ImVec2, cond)
function setNextPos(x, y, cond)
    if not ImGui.SetNextWindowPos then return end
    if pcall(ImGui.SetNextWindowPos, x, y, cond) then return end
    if ImVec2 then pcall(ImGui.SetNextWindowPos, ImVec2(x, y), cond) end
end

-- is the window being drawn mostly off the screen? (a different screen size, or a moved setup)
function offScreen()
    local ok, res = pcall(function()
        local x, y = ImGui.GetWindowPos()
        local w = ImGui.GetWindowWidth()
        if type(x) == 'table' then x, y = x.x, x.y end
        local dw, dh
        local okIO, io = pcall(ImGui.GetIO)
        if okIO and io and io.DisplaySize then dw, dh = io.DisplaySize.x, io.DisplaySize.y end
        if not dw then
            local vp = ImGui.GetMainViewport()
            dw, dh = vp.Size.x, vp.Size.y
        end
        if not (dw and dh and dw > 100 and dh > 100 and x and y) then return false end
        return x > dw - 40 or y > dh - 30 or x + (w or 200) < 40 or y < -20
    end)
    return ok and res == true
end
core.resetWindows = function() state.resetPos = true; state.resetPops = true end
-- tables you can sort by clicking a header (lib/sorttable.lua), for every tab
do
    local f = loadfile(SCRIPT_DIR .. '/lib/sorttable.lua')
    local ok, m = false, nil
    if f then ok, m = pcall(f) end
    if ok and type(m) == 'table' then core.sortTable = m end
end
-- minimized windows as icons (lib/minicon.lua), as TurboGear's mini icon
do
    local f = loadfile(SCRIPT_DIR .. '/lib/minicon.lua')
    local ok, m = false, nil
    if f then ok, m = pcall(f) end
    if ok and type(m) == 'table' then core.minicon = m end
end
-- EverQuest's own art (lib/art.lua): the banner's emblem and twinkle, each part's emblem, a window background
do
    local f = loadfile(SCRIPT_DIR .. '/lib/art.lua')
    local ok, m = false, nil
    if f then ok, m = pcall(f) end
    if ok and type(m) == 'table' then core.art = m end
end



local function drawMini()
    if core.minicon then
        cfg.ui.iconPos = type(cfg.ui.iconPos) == 'table' and cfg.ui.iconPos or { x = 80, y = 80 }
        if state.applyPops then cfg.ui.iconPos.x, cfg.ui.iconPos.y = 80, 80; setNextPos(80, 80, ImGuiCond.Always) end
        -- something harmful on you (DPS & bots > Debuffs): the border pulses red
        local bad = (cfg.ui.debuffAlert ~= false) and (tonumber(core.shared.debuffed) or 0) or 0
        local border = { 1.00, 0.74, 0.28, 0.94 }
        if bad > 0 then
            local p = 0.55 + 0.45 * math.abs(math.sin(os.clock() * 4))
            border = { 0.95 * p + 0.05, 0.20 * p, 0.20 * p, 1 }
        end
        local clicked = core.minicon.draw('main', { icon = 'eqmanager', title = 'EQmanager', glyph = 'EQ', small = cfg.ui.iconSmall == true, pos = cfg.ui.iconPos,
            color = border,
            tip = 'EQmanager ' .. VERSION .. ' is running.' .. (core.shared.updateAvailable and ('\nUpdate ' .. tostring(core.shared.updateAvailable) .. ' is out (Setup > Updates).') or '') .. (bad > 0 and string.format('\n%d harmful effect%s on you (DPS & bots > Debuffs).', bad, bad == 1 and '' or 's') or '') .. '\nClick to open the full window.',
            onMoved = markDirty, onSmall = function(v) cfg.ui.iconSmall = v; markDirty() end })
        if clicked then state.mini = false; state.open = true; cfg.ui.mini = false; state.uncollapse = true; markDirty() end
        return
    end
    local nc, nv = pushTheme()
    local flags = ((ImGuiWindowFlags and ImGuiWindowFlags.NoTitleBar) or 0) + ((ImGuiWindowFlags and ImGuiWindowFlags.AlwaysAutoResize) or 0)
    if state.applyPops then setNextPos(80, 80, ImGuiCond.Always) end
    local _, show = ImGui.Begin('EQmanager mini##EQmanager_mini', true, flags)
    if offScreen() then state.resetPops = true end
    if show then
        if ImGui.Button('EQmanager##eqm_unmini') then state.mini = false; state.open = true; cfg.ui.mini = false; markDirty() end
        if ImGui.IsItemHovered() then ImGui.SetTooltip('Open the full window. Drag here to move it.') end
    end
    ImGui.End()
    popTheme(nc, nv)
end

local function drawGUI()
    EQM_BAR_SCALE = tonumber(cfg.ui.barScale or lookOpt('barScale')) or 1     -- lib/bars.lua reads it
    applyPartColors()
    -- windows asked back on screen last frame are placed this frame
    state.applyPops, state.resetPops, state.popN = state.resetPops, false, 0
    if not state.open then
        if state.mini then pcall(drawMini) end
        drawPopouts()                          -- hidden main window: the popped-out parts stay
        return
    end
    local nc, nv = pushTheme()
    if state.resetPos then
        setNextPos(60, 60, ImGuiCond.Always)
        pcall(ImGui.SetNextWindowSize, 820, 620, ImGuiCond.Always)
        state.resetPos = false
    else
        setNextPos(60, 60, ImGuiCond.FirstUseEver)
        ImGui.SetNextWindowSize(820, 620, ImGuiCond.FirstUseEver)
    end
    if state.uncollapse then pcall(ImGui.SetNextWindowCollapsed, false, ImGuiCond.Always); state.uncollapse = false end
    local open, show = ImGui.Begin('EQmanager##EQmanager_main', state.open)
    state.open = open
    if offScreen() then state.resetPos = true end
    if show and artOn() and (cfg.ui.artBack or '') ~= '' then pcall(core.art.background, core, cfg.ui.artBack, tonumber(cfg.ui.artBackAlpha) or 0.12) end
    if iconsOn() and ImGui.IsWindowCollapsed and ImGui.IsWindowCollapsed() then
        -- collapsed: show the EQmanager icon instead of a title bar
        state.mini, state.open, cfg.ui.mini, state.uncollapse = true, false, true, true
        markDirty()
    end
    if show then
        pcall(ImGui.SetWindowFontScale, cfg.ui.scale or 1)
        local ok, err = pcall(drawBody)
        if ok then state.drawErr = nil else state.drawErr = tostring(err) end
        pcall(ImGui.SetWindowFontScale, 1)
    end
    ImGui.End()
    popTheme(nc, nv)
    drawPopouts()
end

mq.imgui.init('EQmanager', drawGUI)

---------------------------------------------------------------------------
-- /eqmanager
---------------------------------------------------------------------------
local function onCommand(arg)
    arg = trim(arg):lower()
    if arg == 'show' then
        state.open = true
    elseif arg == 'hide' then
        state.open = false
    elseif arg == 'quit' or arg == 'exit' or arg == 'stop' then
        state.running = false
    elseif arg == 'setup' then
        state.setupRerun = true
        state.open = true
    elseif arg == 'reset' then
        state.resetPos, state.resetPops, state.open, state.mini = true, true, true, false
        echo('Every EQmanager window is back on screen.')
    elseif arg == 'mini' then
        state.mini = not state.mini
        state.open = not state.mini
        cfg.ui.mini = state.mini
        markDirty()
    else
        state.open = not state.open
        if state.open then state.mini = false end
    end
end
mq.bind('/eqmanager', onCommand)

---------------------------------------------------------------------------
-- Main loop: save settings a moment after they change, and let the tabs do
-- their background work (reading files, scanning) here, not while drawing.
---------------------------------------------------------------------------
refreshModules()
addLog(string.format('EQmanager %s started. /eqmanager shows or hides the window.', VERSION))
if personalLoaded then addLog('Personal settings loaded.') end
if not cfg.setupDone then addLog('First run: the Setup tab walks you through it.') end
echo(string.format('v%s started. Type \ay/eqmanager\ax to show or hide the window.', VERSION))

while state.running do
    pcall(mq.doevents)           -- EQmanager's own chat events (the tool-error collector)
    if state.dirty and os.time() - state.dirtyAt >= 2 then saveConfig() end
    while #shellQueue > 0 do
        local c = table.remove(shellQueue, 1)
        pcall(os.execute, c)
    end
    for _, id in ipairs(state.moduleOrder) do
        local m = state.modules[id]
        if m and m.enabled and m.def and type(m.def.tick) == 'function' then
            local ok, err = pcall(m.def.tick, ctx)
            if not ok then m.tickErr = tostring(err) end
        end
    end
    mq.delay(100)
end

if state.dirty then saveConfig() end
mq.unbind('/eqmanager')
mq.imgui.destroy('EQmanager')
echo('stopped.')
