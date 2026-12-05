-- DPS and Bot watcher (folder dpsbotwatcher): the DPS overlay, the bot watcher (e3watch) and the toon dumps (claudedump) in one.
--   /lua run dpsbotwatcher   start it on your driver: the window, the bot watcher and the dumps on every toon start by themselves
--   /dbw help                the commands (/dpso still works too, when the old DPS overlay is not running)
-- Everything it writes goes into  lua\dpsbotwatcher\Dumps\  (one session), and when it starts, the last
-- session is folded into  Dumps\Progressive dumps\Progressive file.txt  (every session so far).
-- Optional helpers on your bots.
-- Files: init.lua (this) | parser.lua (log line -> event) | tracker.lua (fights and totals) | resolver.lua (who is a pet / player / monster)
--        logtail.lua (finds and reads the log) | window.lua (the window) | chat.lua (burn calls, the chat-vs-log check, pet owners)
--        helper.lua (runs on a bot) | helpers.lua (the main script's side of the helpers) | net.lua (messages between them)
--        save.lua (the fight detail's Save button: lua\dpsbotwatcher\Dumps\Fight details\)
--        session.lua (the whole session in one file to upload: the "Dump session" button, lua\dpsbotwatcher\Dumps\)
--        store.lua (folds the last session into the Progressive file when the script starts)
--        watch.lua (the bot watcher: runs on every toon as  /lua run EQmanager/dbw/watch ), dump.lua (each toon's dump)
local VERSION = 'DBW 2026.12.01.1'
local ARGS = { ... }        -- /lua run EQmanager/dbw helper  runs the background helper (on a bot) instead of the window
local M = {}

local function safe(fn, default)
  local ok, v = pcall(fn)
  if ok and v ~= nil then return v end
  return default
end

-- settings: saved only when you change one (or 2 seconds after you stop moving the window), never on a timer
local DEFAULTS = {
  open = true, perMob = false, mode = 'live', scope = 'group', seconds = 10, rows = 8, bars = true, titleBar = true, locked = false,
  alpha = 0.75, barBrightness = 0.6, mergePets = true, timeMode = 'personal',
  idleSeconds = 12, fightsKept = 10, autoLog = true, logPath = '',
  showRaid = false,      -- in a raid: also a row for each raid member outside your group (not always accurate for them)
  burnBars = false, autoBurn = true, burnRatio = 1.6,  -- fire bars (off at every start); a burn is found when DPS jumps to 1.6x the fight average
  assign = {},           -- unknown damage you gave to a toon: source name -> toon
  knownPets = {},        -- pets seen with their owner in earlier sessions (only used as a best guess for unknown damage)
  mobsBar = true, bossBar = true,   -- the bars for the mobs' damage to you (all as one) and the bosses' part of it
  bossMarks = {},        -- mobs you marked as a boss (true) or not (false) in the fight detail
  dsAuto = false,        -- "no caster named" hits right after a mob hit one of you count as that toon's damage shield
  detailView = 'normal', detailRect = {},   -- the fight detail window: normal / max / min, and its normal place and size
  hideBloat = true,      -- "Hide the bloat": only the DPS meters and that box (on at every start)
  helpers = false,       -- run a helper on each bot of the group that reports its own damage (log, chat, MacroQuest window)
  problemIgnore = 'damage!',   -- red MQ-window lines that are not problems (E3's DAMAGE! alerts); /dbw ignore <words> adds more
  autoSave = false,      -- off: the session report already has every fight (tick it to also save each fight's detail to Dumps\Fight details)
  chatCheck = true, chatWait = 4,   -- compare every damage line in the chat with the log; add what the log never had
  chatBurn = true,                  -- a burn announcement in the chat or the MacroQuest window starts the fire bars
  -- E3 prints  command received:/e3burns "5 Min Burn"  when a burn is called, and  Need a target to 5 Min Burn  when it could not
  -- (seen in the MacroQuest window, 2026-11-23). Your burn names (5/10/15/30 Min Burn, Quick/Long/Full Burn) count as burn words too.
  burnOn = 'e3burns, min burn, enabling burn, burn enabled, burn activated, activating burn, burns on, burn on, burn now, burn!, start burn, starting burn, burn started, burning, quick burn, long burn, full burn',
  burnOff = 'need a target, disabl, not assisting, burn off, burns off, stop burn, stopping burn, burn ended, end burn, no burn',
  x = 80, y = 80, w = 300, h = 200,
}

local function settingsPath(mq) return (mq.configDir or '.') .. '/dpsbotwatcher.lua' end

local function load(mq)
  local cfg = {}
  for k, v in pairs(DEFAULTS) do cfg[k] = v end
  cfg.assign, cfg.knownPets, cfg.bossMarks = {}, {}, {}
  -- the settings file; the first time, the one the DPS overlay (and before it basicdps) left behind: pets and settings carry over
  local own = loadfile(settingsPath(mq))
  local f = own or loadfile((mq.configDir or '.') .. '/dpsoverlay.lua') or loadfile((mq.configDir or '.') .. '/basicdps.lua')
  if f then
    local ok, saved = pcall(f)
    if ok and type(saved) == 'table' then
      for k, v in pairs(saved) do if DEFAULTS[k] ~= nil and type(v) == type(DEFAULTS[k]) then cfg[k] = v end end
      -- older versions: everything outside the group was left out; the raid is now always counted in a raid
      if saved.scope == 'raid' then cfg.scope = 'group' end
      -- burn words saved by an older version: add the ones learned since (your own added words are kept)
      local function ensure(key, words)
        for w in words:gmatch('[^,]+') do
          w = w:gsub('^%s+', ''):gsub('%s+$', '')
          if not cfg[key]:lower():find(w, 1, true) then cfg[key] = w .. ', ' .. cfg[key] end
        end
      end
      ensure('burnOn', 'e3burns, min burn')
      ensure('burnOff', 'need a target')
      -- settings brought over from the DPS overlay: no separate fight-detail autosaves (the session report has every fight)
      if not own then cfg.autoSave = false end
    end
  end
  return cfg
end

function M.main(mq)
  local parser = require('EQmanager.dbw.parser')
  local Resolver = require('EQmanager.dbw.resolver')
  local Tracker = require('EQmanager.dbw.tracker')
  local Tail = require('EQmanager.dbw.logtail')
  local Window = require('EQmanager.dbw.window')
  local Chat = require('EQmanager.dbw.chat')
  local Helpers = require('EQmanager.dbw.helpers')
  local Save = require('EQmanager.dbw.save')
  local IniCheck = require('EQmanager.dbw.inicheck')
  local Session = require('EQmanager.dbw.session')
  local Store = require('EQmanager.dbw.store')
  -- everything it writes goes to EQmanager's dump folder (where.lua); the old dumps come over once
  local Where = require('EQmanager.dbw.where')
  local function DBW_BASE() return Where.base(mq) end
  do
    pcall(Where.ensure, mq)
    local okM, moved = pcall(Where.migrate, mq)
    if okM and (moved or 0) > 0 then
      print(('\ay[DPS and Bot watcher]\ax copied %d files from lua\\dpsbotwatcher\\Dumps to %s'):format(moved, Where.dir(mq)))
    end
  end
  if not rawget(_G, 'ImGui') then pcall(require, 'ImGui') end

  local TLO = mq.TLO
  local cfg = load(mq)
  -- EQmanager shows the DPS meter and the bots itself (DPS & bots > Live DPS / Bots): this window opens only when
  -- "Show DPS and Bot watcher's own windows" is ticked in EQmanager (dbwWindows). /dbw still shows or hides it.
  local function eqmSetting(key)
    local v = nil
    pcall(function() local f = loadfile(mq.configDir .. '/EQmanager.lua'); local t = f and f(); if type(t) == 'table' then v = t[key] end end)
    return v
  end
  cfg.open = (eqmSetting('dbwWindows') == true)
  cfg.hideBloat = true                    -- ...with the bloat hidden (only the DPS meters): untick it for everything else
  cfg.burnBars = false                    -- ...and the burn bars off: tick "Burn bars" (or /dbw burnbars) to show them
  local function say(msg) print('\ay[DPS and Bot watcher]\ax ' .. msg) end
  local function save()
    if not mq.pickle then return end
    local ok, err = pcall(mq.pickle, settingsPath(mq), cfg)
    if not ok then say('could not save the settings: ' .. tostring(err)) end
  end

  -- the only place that talks to the game
  local api = {
    clock = function() return os.clock() end,
    me = function() return safe(function() return TLO.Me.CleanName() end, nil) end,
    myClass = function() return safe(function() return TLO.Me.Class.ShortName() end, nil) end,
    spawn = function(name)
      return safe(function()
        local sp = TLO.Spawn('=' .. name)
        if not sp.ID() then return nil end
        local info = { type = sp.Type(), class = sp.Class.ShortName() }
        local okN, named = pcall(function() return sp.Named() end)
        if okN and type(named) == 'boolean' then info.named = named end     -- the game's own "named" test (bosses)
        if info.type == 'Pet' or info.type == 'Mercenary' then info.master = sp.Master.CleanName() end
        return info
      end, nil)
    end,
    petOf = function(name)
      return safe(function()
        local p = TLO.Spawn('=' .. name).Pet.CleanName()
        if p and p ~= 'NULL' then return p end
        return nil
      end, nil)
    end,
    groupSet = function()
      local set = {}
      safe(function()
        local n = TLO.Group.Members() or 0
        for i = 0, n do local nm = TLO.Group.Member(i).CleanName(); if nm then set[nm] = true end end
        local me = TLO.Me.CleanName(); if me then set[me] = true end
      end)
      return set
    end,
    -- right now: stunned? moving? (why your own spell was interrupted)
    myState = function()
      return { stunned = safe(function() return TLO.Me.Stunned() end, false) == true, moving = safe(function() return TLO.Me.Moving() end, false) == true }
    end,
    raidSet = function()
      local set = {}
      safe(function()
        local n = TLO.Raid.Members() or 0
        for i = 1, n do local nm = TLO.Raid.Member(i).Name(); if nm and nm ~= '' then set[nm] = true end end
      end)
      return set
    end,
  }
  local resolver = Resolver.new(api, cfg)
  local tracker = Tracker.new(cfg, resolver, nil, api.raidSet)
  local tail = Tail.new({
    me = api.me, cmd = function(c) mq.cmd(c) end, clock = os.clock,
    server = function() return safe(function() return TLO.EverQuest.Server() end, '') end,
    eqPath = function() return safe(function() return TLO.EverQuest.Path() end, nil) end,
    mqLogs = function() return safe(function() return TLO.MacroQuest.Path('logs')() end, nil) end,
  })

  local S = { cfg = cfg, tracker = tracker, resolver = resolver, tail = tail, running = true, version = VERSION }
  S.session = Session.new({ resolver = resolver, tracker = tracker, me = api.me, version = VERSION, parser = parser, cfg = cfg })
  -- the ONE running file (Dumps\Progressive dumps\Progressive file.txt): what was left in Dumps, and any session cut short, go in first
  S.storeEnv = { Session = Session, version = VERSION }
  S.dirs = function() return { config = mq.configDir, eq = safe(function() return TLO.EverQuest.Path() end, nil) } end
  -- every toon worth keeping files for: the E3 bot inis' names, and the group
  S.toonNames = function()
    local seen, out = {}, {}
    local function add(n) if n and n ~= '' and not seen[n:lower()] then seen[n:lower()] = true; out[#out + 1] = n end end
    for _, fn in ipairs(Store.list((mq.configDir or '.') .. '\\e3 Bot Inis')) do add(fn:match('^([%a]+)_')) end
    add(api.me())
    safe(function() local n = TLO.Group.Members() or 0; for i = 1, n do add(TLO.Group.Member(i).CleanName()) end end)
    return out
  end
  S.fileList, S.fileListAt = nil, -1e9
  S.files = function()
    if not S.fileList or os.clock() - S.fileListAt > 1800 then S.fileList, S.fileListAt = Store.configFiles(S.dirs(), S.toonNames()), os.clock() end
    return S.fileList
  end
  do
    local ok, P, paths, okS, msg = pcall(Store.start, DBW_BASE(), S.storeEnv, S.dirs(), S.toonNames())
    if ok then S.P, S.paths = P, paths; say('running file: ' .. tostring(msg)) else say('running file problem: ' .. tostring(P)) end
    if not S.paths then S.paths = Store.ensure(DBW_BASE()) end
    if not S.P then S.P = Store.load(S.paths) end
  end
  -- the bot watcher (was e3watch): here as the driver, and it starts itself on every other toon of the group
  S.watchRunning = function()
    local st = safe(function() return TLO.Lua.Script('EQmanager/dbw/watch').Status() end, nil)
    return st and tostring(st):upper() == 'RUNNING'
  end
  if not S.watchRunning() then mq.cmd('/lua run EQmanager/dbw/watch driver') end
  S.sessionQueue = {}
  S.hooks = {
    save = save,
    burn = function()
      if tracker:startBurn(nil, 'by hand') then say('burn started: fire bars every 30 seconds for up to 3 minutes') else say('no fight running, so no burn to start') end
    end,
    -- a burn call seen in the chat: starts the bars unless a burn of this fight is still running (its 3 minutes)
    burnFrom = function(why)
      local f = tracker.cur
      if not f then return 'no fight running: not started' end
      local now = tracker:nowT() or f.endT
      if f.burn and now - f.burn.startT < Tracker.BURN_SEG * Tracker.BURN_SEGS then return 'a burn is already running' end
      tracker:startBurn(nil, why)
      return 'burn started'
    end,
    -- the fight detail's Save button: what it shows, to  lua\dpsbotwatcher\Dumps\Fight details\<date time>  <fight>.txt
    saveDetail = function()
      local sh = Window.detailData(S)
      if not sh then S.savedMsg = { ok = false, text = 'No fight to save yet.', at = os.clock() }; return end
      local path, err = Save.write(DBW_BASE(), sh)
      if path then
        S.savedMsg = { ok = true, text = 'Saved: fight details\\' .. Save.MANUAL .. '\\' .. path:match('[^/\\]+$'), at = os.clock() }
        say('saved the fight detail: ' .. path)
      else
        S.savedMsg = { ok = false, text = 'Could not save: ' .. tostring(err), at = os.clock() }
        say('could not save the fight detail: ' .. tostring(err))
      end
    end,
    -- a toon's E3 ini (nil when none was found). Your own is read here, with your item effects and gems; a bot's comes from its
    -- helper, or (no helper) is read from the shared Config folder. Read again after 5 minutes.
    iniFor = function(name)
      local x = S.inis[name]
      if x and (x.source == 'helper' or os.clock() - x.at < 300) then return (not x.missing) and x or nil end
      local server = safe(function() return TLO.EverQuest.Server() end, '')
      local path = IniCheck.find(mq.configDir, name, server)
      local text = path and IniCheck.read(path)
      if not text then S.inis[name] = { missing = true, at = os.clock(), source = 'file' }; return nil end
      local doc = IniCheck.parse(text)
      local effects, gems = {}, {}
      if name == api.me() then
        local want = { nukes = true, ['dots on assist'] = true, ['dots on command'] = true, burn = true, ['melee abilities'] = true, ['life support'] = true, heals = true }
        local asked = 0
        for key, sec in pairs(doc.sections) do
          if want[key] then
            for _, l in ipairs(sec.lines) do
              local nm = IniCheck.options(l.value)
              if nm ~= '' and effects[nm] == nil and asked < 120 then
                asked = asked + 1
                local eff = safe(function() return TLO.FindItem('=' .. nm).Clicky.Spell.Name() end, nil)
                effects[nm] = (eff and eff ~= '' and eff ~= 'NULL') and eff or false
              end
            end
          end
        end
        for k, v in pairs(effects) do if v == false then effects[k] = nil end end
        for g = 1, 14 do local nm = safe(function() return TLO.Me.Gem(g).Name() end, nil); if nm and nm ~= '' and nm ~= 'NULL' then gems[g] = nm end end
      end
      x = { doc = doc, effects = effects, gems = (name == api.me()) and gems or nil, path = path, at = os.clock(), source = 'file' }
      S.inis[name] = x
      return x
    end,
    -- the ini check of a battle: for each toon of the group with an ini, what in it looked wrong (kept for 2 seconds)
    iniFindings = function(f)
      if not f then return {} end
      local c = S.iniCache
      if c and c.id == f.id and os.clock() - c.at < 2 then return c.list end
      local list = {}
      resolver:refreshGroup()
      local names = {}
      for n in pairs(resolver.group) do names[#names + 1] = n end
      table.sort(names)
      local hitBy, hitTotal = {}, 0
      for _, m in pairs(f.incoming and f.incoming.byMob or {}) do
        for v, x in pairs(m.byTarget) do hitBy[v] = (hitBy[v] or 0) + x.total; hitTotal = hitTotal + x.total end
      end
      -- the tank: the group's main tank when the group window says so, else the tank-class toon (WAR, PAL, SHD) hit the most,
      -- else whoever was hit the most
      local tank = safe(function() local n = TLO.Group.MainTank.CleanName(); if n and n ~= '' and n ~= 'NULL' then return n end end, nil)
      if not tank then
        local tb, any, ab = 0, nil, 0
        for v, a in pairs(hitBy) do
          local cls = resolver:classify(v).class
          if (cls == 'WAR' or cls == 'PAL' or cls == 'SHD') and a > tb then tank, tb = v, a end
          if a > ab then any, ab = v, a end
        end
        tank = tank or any
      end
      local act = {}
      for _, r in ipairs(tracker:rows(f, cfg.timeMode)) do act[r.name] = r.active end
      local probs = tracker:problemsOf(f)
      for _, n in ipairs(names) do
        local ini = S.hooks.iniFor(n)
        if ini and ini.doc then
          local mine = {}
          for _, p in ipairs(probs) do if p.toon == n then mine[#mine + 1] = p end end
          local data = { name = n, isMe = (n == api.me()), fightSecs = tracker.duration(f), active = act[n] or 0, used = tracker:usedSet(f, n),
            effects = ini.effects, gems = ini.gems, casting = tracker:castingOf(f, n), problems = mine, burned = f.burn ~= nil,
            hitShare = hitTotal > 0 and (hitBy[n] or 0) / hitTotal or nil, tankName = tank }
          local ok, found = pcall(IniCheck.check, ini.doc, data)
          if ok then for _, x in ipairs(found) do x.toon = n; x.source = ini.source; list[#list + 1] = x end end
        end
      end
      local rank = { problem = 1, check = 2, idea = 3 }
      table.sort(list, function(a, b) if rank[a.severity] == rank[b.severity] then if a.toon == b.toon then return a.title < b.title end return a.toon < b.toon end return rank[a.severity] < rank[b.severity] end)
      S.iniCache = { id = f.id, at = os.clock(), list = list }
      return list
    end,
    -- the fights that just ended, written to the autosaves folder (and the ones older than 24 hours deleted)
    autosaveNow = function()
      local list = S.toAutosave
      S.toAutosave = nil
      for _, f in ipairs(list or {}) do
        local worth = (f.total or 0) > 0 or ((f.incoming and f.incoming.total) or 0) > 0
        if worth then
          local ok, err = pcall(function()
            local sh = Window.detailData(S, f, 'follow')
            sh.live = false
            local path, why = Save.write(DBW_BASE(), sh, os.time(), Save.AUTO, f.startT)
            if not path then error(why, 0) end
          end)
          if not ok and not S.autoSaveErr then S.autoSaveErr = tostring(err); say('could not autosave a fight: ' .. S.autoSaveErr) end
        end
      end
      pcall(Save.prune, DBW_BASE())
    end,
    -- the whole session in ONE file (the "Dump session" button, /dbw dump):  lua\dpsbotwatcher\Dumps\Session report <date time> <toon>.txt
    -- = the session (every fight, toon and mob) + the bot watcher's report + a DATA block for the Progressive file
    -- the running file, now: every session so far + this one (with the bot watcher's report and the toons' dumps)
    writeReport = function()
      S.hooks.sessionFights()
      local cs = S.chat and S.chat.stats or {}
      local extra = { lines = { '', ('Chat check: %d damage lines in the chat, %d also in the log, %d only in the chat (added), %d only in the log.'):format(cs.chat or 0, cs.matched or 0, cs.chatOnly or 0, cs.logOnly or 0),
        'Helpers: ' .. (S.helpers and S.helpers:summary() or 'off'), 'Log: ' .. tostring(tail.msg or tail.state) } }
      local okT, text = pcall(S.session.text, S.session, extra)
      if not okT then text = 'Could not build the session report: ' .. tostring(text) end
      local bf = io.open(S.paths.dumps .. '\\Bot watcher report.txt', 'rb')
      local bot = bf and bf:read('*a') or nil
      if bf then bf:close() end
      local okD, data = pcall(S.session.data, S.session)
      local cur = { id = S.session:id(), data = okD and data or nil, text = text, bot = bot }
      local ok, path, err = pcall(Store.update, S.P, S.paths, cur, S.storeEnv, S.dirs(), S.toonNames(), S.files())
      if not ok then return nil, tostring(path) end
      return path, err
    end,
    botWatcherGui = function() if S.watchRunning() then mq.cmd('/e3watch gui') else mq.cmd('/lua run EQmanager/dbw/watch driver') end end,
    dumpSession = function(quiet)
      local path, err = S.hooks.writeReport()
      if path then
        S.dumpMsg = { ok = true, text = 'Saved: Dumps\\Progressive dumps\\Progressive file.txt', at = os.clock() }
        if not quiet then say('running file written: ' .. path .. '  (upload it to Claude)') end
      else
        S.dumpMsg = { ok = false, text = 'Could not write the running file: ' .. tostring(err), at = os.clock() }
        say('could not write the running file: ' .. tostring(err))
      end
      return path
    end,
    -- the fights that ended, into the session (what the fight detail would show for each)
    sessionFights = function()
      local q = S.sessionQueue
      if not q or #q == 0 then return end
      S.sessionQueue = {}
      for _, f in ipairs(q) do
        local ok, err = pcall(function() S.session:fight(f, Window.detailData(S, f, 'follow')) end)
        if not ok and not S.sessionErr then S.sessionErr = tostring(err); say('session: a fight could not be added: ' .. S.sessionErr) end
      end
    end,
    -- stop the script on every toon of the group (helpers, bot watchers and windows alike), then here
    stopAll = function()
      local n = S.helpers:stopEverywhere()
      say(('stopping on %d other toon%s, then here'):format(n, n == 1 and '' or 's'))
      S.running = false
    end,
    targetName = function() return safe(function() return TLO.Target.CleanName() end, nil) end,
    report = function(channel)
      channel = tostring(channel or '/g')
      if channel:sub(1, 1) ~= '/' then channel = '/' .. channel end            -- /dbw report rs  works as well as  /rs
      local f = tracker.cur or tracker.history[1]
      if f and cfg.perMob then f = tracker:mob(f, S.hooks.targetName()) or f end   -- with "Per mob" ticked, report that mob
      local text = f and tracker:report(f, 6)
      if text then mq.cmd(channel .. ' ' .. text) else say('no fight to report yet') end
    end,
  }
  S.chat = Chat.new({ mq = mq, cfg = cfg, tracker = tracker, parser = parser, say = say, me = api.me, burn = function(why) return S.hooks.burnFrom(why) end,
    problem = function(text) tracker:addProblem(api.me(), text, os.time(), false) end })   -- red text in your MQ window
  S.chat:attach()
  -- every fight, saved by itself when it ends (the whole fight, every mob, everything opened up); autosaves older than 24 hours go
  local FightFile = nil
  pcall(function() FightFile = require('EQmanager.dbw.fightfile') end)
  tracker.onClose = function(f)
    -- the whole fight for EQmanager's Fight stats (every toon, ability, mob, heal, the timeline)
    if FightFile then pcall(FightFile.write, mq, DBW_BASE(), f) end
    if cfg.autoSave then S.toAutosave = S.toAutosave or {}; S.toAutosave[#S.toAutosave + 1] = f end
    S.sessionQueue[#S.sessionQueue + 1] = f        -- and into the whole session (added from the loop)
  end
  do  -- every red-text problem goes into the session too
    local addProblem = tracker.addProblem
    tracker.addProblem = function(self2, toon, text, t, fromHelper)
      pcall(S.session.problem, S.session, toon, text)
      return addProblem(self2, toon, text, t, fromHelper)
    end
  end
  pcall(Save.prune, DBW_BASE())
  -- the toons' E3 inis: from each bot's helper (with its item effects and gems), else read from the shared Config folder
  S.inis = {}
  local function gemsMap(list) local g = {}; for _, x in ipairs(list or {}) do g[tonumber(x.g)] = x.name end; return g end
  S.helpers = Helpers.new({ mq = mq, cfg = cfg, tracker = tracker, resolver = resolver, say = say, me = api.me, actors = rawget(_G, '_DPSO_ACTORS'),
    onIni = function(name, c)
      if c.missing then S.inis[name] = { missing = true, at = os.clock(), source = 'helper' }; return end
      S.inis[name] = { doc = IniCheck.fromRows(c.rows), effects = c.effects or {}, gems = gemsMap(c.gems), path = c.path, at = os.clock(), source = 'helper' }
    end,
    pluginLoaded = function(name) return safe(function() return TLO.Plugin(name).IsLoaded() end, nil) end })
  if rawget(_G, '_DPSO_TEST') then _G._DPSO_S = S end

  local HELP = {
    '/dbw                 show or hide the window',
    '/dbw live | fight    sort and size the bars by Live DPS or by the fight Avg (both are always shown)',
    '/dbw group | all     count your group (and the raid when in one), or everyone',
    '/dbw mob | combat    per mob (your target), or every mob until combat ends (the "Per mob" check mark)',
    '/dbw report [/g|/rs|/say]   put the last fight in chat (default /g)',
    '/dbw check           what went to Unknown, and what was seen but NOT counted (and why)',
    '/dbw unknown         open or close the list of unknown damage',
    '/dbw detail          open or close the fight detail (each toon, every ability)',
    '/dbw detail max|min|normal   maximize, minimize or restore the fight detail',
    '/dbw save            save the fight detail to <EQmanager dump folder>\\DPS and Bot watcher\\Dumps\\Fight details\\ (dated file)',
    '/dbw dump            write the running file now: Dumps\\Progressive dumps\\Progressive file.txt (upload it to Claude)',
    '/dbw burn            start the burn bars now (EZburns or a hotkey can send this)',
    '/dbw burnbars        show or hide the burn bars (the "Burn bars" box)',
    '/dbw raid            in a raid: show raid members outside your group too (on/off)',
    '/dbw burnword <words>   also start the fire bars when the chat shows these words',
    '/dbw chatcheck       compare damage in the chat with the log (on/off)',
    '/dbw ds              damage shields: count no-caster hits right after a mob hits one of you for that toon (on/off)',
    '/dbw ignore <words>  red MQ-window lines with these words are not counted as problems (now: E3 DAMAGE! alerts)',
    '/dbw helpers         start (or stop) the helpers on your bots that report their own damage',
    '/dbw bloat           hide the bloat (only the DPS meters) or show everything again',
    '/dbw clear           forget the fights',
    '/dbw reset           put the window back at the top left',
    '/dbw log <path>      use this log file (if it is not found by itself)',
    '/dbw stop            close the script',
    '/dbw stopall         close the script on every toon of the group, then here',
  }
  local function command(...)
    local args = { ... }
    local c = (args[1] or ''):lower()
    if c == '' then cfg.open = not cfg.open; save()
    elseif c == 'live' or c == 'fight' then cfg.mode = c; save(); say('sorting by ' .. (c == 'live' and 'Live DPS' or 'fight Avg DPS'))
    elseif c == 'group' or c == 'all' then cfg.scope = c; resolver.cache = {}; save(); say('counting ' .. (c == 'all' and 'everyone' or 'your group'))
    elseif c == 'mob' or c == 'combat' then cfg.perMob = (c == 'mob'); save(); say(c == 'mob' and 'showing your target mob only' or 'showing every mob until combat ends')
    elseif c == 'report' then S.hooks.report(args[2] or '/g')
    elseif c == 'burn' then S.hooks.burn()
    elseif c == 'burnbars' then cfg.burnBars = not cfg.burnBars; save(); say('burn bars: ' .. (cfg.burnBars and 'shown' or 'hidden (burns are still tracked)'))
    elseif c == 'burnword' then
      local w = table.concat(args, ' ', 2)
      if w ~= '' then cfg.burnOn = cfg.burnOn .. ', ' .. w:lower(); save(); say('the fire bars now also start on: ' .. w) else say('burn words: ' .. cfg.burnOn) end
    elseif c == 'bloat' then cfg.hideBloat = not cfg.hideBloat; save()
    elseif c == 'helpers' then cfg.helpers = not cfg.helpers; save()
    elseif c == 'ignore' then
      local w = table.concat(args, ' ', 2)
      if w ~= '' then cfg.problemIgnore = cfg.problemIgnore .. ', ' .. w:lower(); save(); say('red lines with "' .. w .. '" are no longer problems') else say('not counted as problems: ' .. cfg.problemIgnore) end
    elseif c == 'ds' then cfg.dsAuto = not cfg.dsAuto; save(); say('damage shields: ' .. (cfg.dsAuto and 'no-caster hits right after a mob hits one of you now count for that toon' or 'off: those hits go to Unknown'))
    elseif c == 'chatcheck' then cfg.chatCheck = not cfg.chatCheck; save(); say('checking damage against the chat: ' .. (cfg.chatCheck and 'on' or 'off'))
    elseif c == 'detail' then
      local a = (args[2] or ''):lower()
      if a == 'max' or a == 'min' or a == 'normal' then
        if cfg.detailView == 'normal' and S.detailRect then cfg.detailRect = S.detailRect end
        cfg.detailView, S.showDetail, S.detailApply = a, true, true; save()
      else S.showDetail = not S.showDetail; S.detailPlaced = false end
    elseif c == 'save' then S.hooks.saveDetail()
    elseif c == 'dump' then S.hooks.dumpSession()
    elseif c == 'unknown' then S.showUnknown = not S.showUnknown; S.unknownPlaced = false
    elseif c == 'raid' then cfg.showRaid = not cfg.showRaid; save(); say('raid members outside the group: ' .. (cfg.showRaid and 'shown (not always accurate for them)' or 'hidden'))
    elseif c == 'check' then
      local m, short = tracker.missed, tracker.short
      local f = tracker.cur or tracker.history[1]
      say(('counting: %s. Log: %s'):format(cfg.scope == 'all' and 'everyone' or 'your group (and the raid when in one)', tail.msg or tail.state))
      if f then
        local rows = tracker:rows(f, cfg.timeMode)
        local parts = {}
        for i = 1, math.min(6, #rows) do parts[#parts + 1] = ('%s %s'):format(rows[i].name, short(rows[i].total)) end
        say('counted in the ' .. (tracker.cur and 'current' or 'last') .. ' fight: ' .. table.concat(parts, ', '))
      end
      if f and #f.unknownOrder > 0 then
        say('in the Unknown row (no owner found), with the best guess for each:')
        for _, k in ipairs(f.unknownOrder) do
          local u = f.unknowns[k]
          if u then
            local bg = tracker:bestGuess(u)
            say(('   %s %s in %d hits: %s'):format(u.key, short(u.total), u.hits, (bg and bg.name) and ('probably ' .. bg.name .. ' (' .. bg.why .. ')') or ('no guess (' .. tostring(bg and bg.why) .. ')')))
          end
        end
        say('   Press "List unknown" to see what the log said and give them to a toon.')
      end
      local names = {}
      for n, a in pairs(m.scope) do names[#names + 1] = { n, a } end
      table.sort(names, function(a, b) return a[2] > b[2] end)
      if #names > 0 then
        local parts = {}
        for i = 1, math.min(8, #names) do parts[#parts + 1] = ('%s %s'):format(names[i][1], short(names[i][2])) end
        say('NOT counted, outside your group and raid: ' .. table.concat(parts, ', ') .. (cfg.scope ~= 'all' and '. /dbw all counts everyone.' or ''))
      end
      if S.feedErrors then say(('%d log line(s) could not be counted; the first problem: %s'):format(S.feedErrors, tostring(S.feedError))) end
      if S.chat.err then say('chat problem: ' .. S.chat.err) end
      say('helpers: ' .. S.helpers:summary())
      for _, h in pairs(S.helpers.toons) do
        if h.state ~= 'off' then say(('   %s: %s, %d hits reported, %d matched your log, %d added, %d moved from Unknown'):format(h.name, h.state, h.recv, h.matched, h.added, h.moved)) end
      end
      local f2 = tracker.cur or tracker.history[1]
      local probs = f2 and tracker:problemsOf(f2) or {}
      if #probs > 0 then
        say(('problems (red text in the MQ windows) in the %s fight, most frequent first:'):format(tracker.cur and 'current' or 'last'))
        for k = 1, math.min(8, #probs) do local p = probs[k]; say(('   %dx  %s: %s'):format(p.count, p.toon, p.text)) end
      elseif not S.chat.sawColour then
        say('problems: no coloured text seen from this MacroQuest yet, so E3 lines with problem words are used instead of red text')
      end
      local cs = S.chat.stats
      if cfg.chatCheck then say(('chat check: %d damage lines in the chat, %d also in the log, %d ONLY in the chat (added), %d only in the log.'):format(cs.chat, cs.matched, cs.chatOnly, cs.logOnly)) end
      for _, b in ipairs(S.chat.samples) do say('   only in the chat: ' .. b) end
      for _, b in ipairs(S.chat.burnLines) do say(('   burn call %s: %s -> %s'):format(b.at, b.text, b.did)) end
      if m.unread > 0 then
        say(('NOT understood: %d line(s) that look like damage. The last ones:'):format(m.unread))
        for _, b in ipairs(m.samples) do say('   ' .. b) end
      end
      if not (f and #f.unknownOrder > 0) and #names == 0 and m.unread == 0 then say('nothing was skipped. If damage still seems missing, it is not in the log at all: check the chat filters (below).') end
      say('Only what your chat window shows is written to the log: in Options > Chat filters, show your own spells, damage over time, damage shields, pet hits and other players\' hits.')
    elseif c == 'clear' then tracker:reset(); say('fights cleared')
    elseif c == 'reset' then cfg.x, cfg.y, cfg.w, cfg.h, cfg.open, cfg.locked = DEFAULTS.x, DEFAULTS.y, DEFAULTS.w, DEFAULTS.h, true, false; S.forcePlace = true; save(); say('window moved back to the top left')
    elseif c == 'log' then
      local p = table.concat(args, ' ', 2)
      cfg.logPath = p; tail:close(); tail.state, tail.nextSearch = 'searching', 0; save()
      say(p ~= '' and ('using the log file ' .. p) or 'finding the log file by itself again')
    elseif c == 'stop' or c == 'quit' then S.running = false
    elseif c == 'stopall' then S.hooks.stopAll()
    else for _, l in ipairs(HELP) do say(l) end end
  end
  mq.bind('/dbw', command)
  -- the old name's command keeps working (hotkeys, EZburns), unless another script already has it
  S.oldBind = pcall(mq.bind, '/dpso', command)          -- the old name keeps working (hotkeys, EZburns) when it is free
  mq.imgui.init('dpsbotwatcher', function() Window.draw(S) end)
  say(('started (version %s). Type /dbw help for the commands.'):format(VERSION))

  while S.running do
    local now = os.clock()
    tail:service(now, cfg)
    local lines = tail:poll(262144)
    for i = 1, #lines do
      local line = lines[i]
      if not line:find('dbw-check-', 1, true) then
        local t, body = parser.timestamp(line)
        if t then
          local ev = parser.parse(body, t)
          pcall(S.session.line, S.session, t, body, ev, tracker.cur ~= nil)   -- the whole session (and what was not understood)
          if ev then
            ev.raw = body                      -- what the log said (shown in the unknown list)
            -- a damage line already counted from the chat (the log was late) is not counted again
            if not (ev.type == 'dmg' and S.chat:logLine(body)) then
              local ok, err = pcall(tracker.feed, tracker, ev)
              if not ok then S.feedErrors = (S.feedErrors or 0) + 1; if not S.feedError then S.feedError = tostring(err); say('a log line could not be counted: ' .. S.feedError .. ' (line: ' .. body:sub(1, 100) .. ')') end end
            end
          elseif parser.looksLikeCombat(body) then tracker:unread(body) end
        end
      end
    end
    if mq.doevents then pcall(mq.doevents) end
    S.chat:service()
    S.helpers:service()
    -- the pets of your group and raid, while they are up, so their damage keeps its owner after they are gone
    if now - (S.lastPetScan or -100) >= 3 then
      S.lastPetScan = now
      resolver:refreshGroup()
      local seen = {}
      for n in pairs(resolver.group) do seen[n] = true end
      for n in pairs(tracker:raidSet(now)) do seen[n] = true end
      for n in pairs(seen) do local pet = api.petOf(n); if pet then tracker:learnPet(pet, n) end end
    end
    tracker:tick(os.time())
    -- the meter, once a second, for EQmanager (DPS & bots > Live DPS): the fight now, or the last one
    if now - (S.liveDpsAt or -100) >= 1 then
      S.liveDpsAt = now
      pcall(function()
        local f = tracker.cur or tracker.history[1]
        local out = { at = os.time(), live = tracker.cur ~= nil, people = {} }
        if f then
          local rr, dur = tracker:rows(f, cfg.timeMode)
          local live = tracker.cur and tracker:live(cfg.seconds, nil, f) or nil
          local g = 0
          for _, r in ipairs(rr) do
            local mine = r.cat == 'group' or r.cat == 'unknown'
            if mine then g = g + (r.total or 0) end
            if (mine or r.cat == 'raid') and #out.people < 24 then
              out.people[#out.people + 1] = { name = r.name or r.key, class = r.class, cat = r.cat, total = r.total, dps = r.dps,
                live = live and live[r.key] or nil, hits = r.hits, crit = r.critPct, max = r.max }
            end
          end
          out.dur, out.mobs, out.name, out.group, out.groupDps = dur, f.mobCount or 1, f.name, g, g / math.max(1, dur)
          out.burn = f.burn and true or false
        end
        mq.pickle(DBW_BASE() .. '/Dumps/live dps.lua', out)
      end)
    end
    if S.toAutosave then S.hooks.autosaveNow() end
    if #S.sessionQueue > 0 then S.hooks.sessionFights() end
    -- the session so far, rewritten every 5 minutes (so a crash or a closed game loses at most 5 minutes)
    S.sessionSaveAt = S.sessionSaveAt or now
    if now - S.sessionSaveAt >= 300 then
      S.sessionSaveAt = now
      pcall(S.hooks.writeReport)
    end
    -- what the mobs on extended target are casting (twice a second: the chat filters do not matter), and the group's HP/mana
    -- (guarded: a game value that is not there never stops the script)
    local okS, errS = pcall(function()
      if now - (S.xtAt or 0) >= 0.5 then
        S.xtAt = now
        S.xtCast = S.xtCast or {}
        for i = 1, 20 do
          local x = TLO.Me.XTarget(i)
          local id = safe(function() return x.ID() end, nil)
          if id and id > 0 then
            local sp = safe(function() return x.Casting.Name() end, nil)
            if sp and sp ~= '' and sp ~= 'NULL' then
              if S.xtCast[id] ~= sp then
                S.xtCast[id] = sp
                local nm = safe(function() return x.CleanName() end, nil)
                local isNpc = safe(function() return x.Type() end, nil)
                if nm and (isNpc == 'NPC' or isNpc == nil) then pcall(S.session.mobCast, S.session, nm, sp, os.time()) end
              end
            else S.xtCast[id] = nil end
          end
        end
      end
      if now - (S.grpAt or 0) >= 1 then
        S.grpAt = now
        local fighting = tracker.cur ~= nil
        safe(function()
          local n = TLO.Group.Members() or 0
          for i = 0, n do
            local m = TLO.Group.Member(i)
            local nm = m.CleanName()
            if nm then pcall(S.session.groupSample, S.session, nm, m.PctHPs(), m.PctMana(), m.PctEndurance(), fighting) end
          end
        end)
      end
    end)
    if not okS and not S.sampleErr then S.sampleErr = tostring(errS); say('sampling problem (ignored): ' .. S.sampleErr) end
    -- the zone's short name (MQ2Nav's maps are named after it), and every half hour the list of MQ2Nav maps
    pcall(function()
      if now - (S.zoneAt or -100) >= 5 then
        S.zoneAt = now
        S.session:zoneShort(safe(function() return TLO.Zone.ShortName() end, nil))
      end
      if now - (S.navAt or -1e9) >= 1800 then
        S.navAt = now
        local root = safe(function() return TLO.MacroQuest.Path() end, nil) or ((mq.luaDir or '.'):gsub('[/\\][^/\\]*$', ''))
        local folder = root .. '\\resources\\MQ2Nav'
        local zones = {}
        for _, fn in ipairs(Store.list(folder)) do local z = fn:match('^(.-)%.navmesh$'); if z then zones[#zones + 1] = z end end
        Store.setNav(S.P, zones, folder)
      end
    end)
    -- pets learned with their owner: kept for next time (saved at most every 30 seconds)
    if tracker.petsChanged and now - (S.petSaveAt or -100) >= 30 then tracker.petsChanged = false; S.petSaveAt = now; save() end
    -- the window was moved or resized: save once it has been still for 2 seconds
    if S.placeDirtyAt and now - S.placeDirtyAt > 2 then S.placeDirtyAt = nil; save() end
    if S.lastError and S.lastError ~= S.saidError then S.saidError = S.lastError; say('window problem: ' .. S.lastError) end
    mq.delay(100)
  end
  -- a fight still going when the script stops is saved too
  if cfg.autoSave and tracker.cur then pcall(tracker.closeFight, tracker); pcall(S.hooks.autosaveNow) end
  -- the bot watcher stops everywhere (it writes its last report first), then the whole session once more
  pcall(mq.cmd, '/e3watch stop')          -- the driver's bot watcher stops the others, writes its last report and stops (5 s)
  mq.delay(6000)
  pcall(S.hooks.sessionFights)
  pcall(S.hooks.dumpSession, true)
  S.chat:detach()
  if cfg.helpers then S.helpers:stopAll() end      -- the helpers stop with the main script
  S.helpers:close()
  mq.unbind('/dbw')
  if S.oldBind then pcall(mq.unbind, '/dpso') end
  if mq.imgui.destroy then pcall(mq.imgui.destroy, 'dpsbotwatcher') end
  save()
  say('stopped')
end

if not rawget(_G, '_DPSO_TEST') then
  if (ARGS[1] or ''):lower() == 'helper' then require('EQmanager.dbw.helper').run(require('mq')) else M.main(require('mq')) end
end
return M
