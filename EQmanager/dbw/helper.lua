-- helper.lua : runs quietly on a bot (/lua run EQmanager/dbw helper; the main window starts and stops it with its "Helpers" check box).
-- It turns the bot's log on, reads it, listens to its chat and MacroQuest window, picks out the damage done BY this bot (and its pet),
-- and sends it to the main script, which checks it against its own log and adds what it was missing. No window.
-- It stops when the main script says so (it does when its box is unticked and when it closes), when no main script answered its
-- hello within 2 minutes, or when the main script's character has been out of the zone for 2 minutes. It is never pinged.
local H = {}

local function safe(fn, default)
  local ok, v = pcall(fn)
  if ok and v ~= nil then return v end
  return default
end

-- deps (optional, for tests): { actors, clock, delay, maxSteps }
function H.run(mq, deps)
  deps = deps or {}
  local parser = require('EQmanager.dbw.parser')
  local Resolver = require('EQmanager.dbw.resolver')
  local Tail = require('EQmanager.dbw.logtail')
  local Chat = require('EQmanager.dbw.chat')
  local Net = require('EQmanager.dbw.net')
  local TLO = mq.TLO
  local clock = deps.clock or os.clock
  local delay = deps.delay or function(ms) mq.delay(ms) end
  local function say(msg) print('\ay[DBW helper]\ax ' .. msg) end

  local me = safe(function() return TLO.Me.CleanName() end, nil)
  local cfg = { autoLog = true, logPath = '', chatCheck = true, chatWait = 3, chatBurn = false, burnOn = '', burnOff = '', problemIgnore = 'damage!',
    scope = 'all', mergePets = true, orphanPets = true }
  local api = {
    clock = clock,
    me = function() return me end,
    myClass = function() return safe(function() return TLO.Me.Class.ShortName() end, nil) end,
    spawn = function(name)
      return safe(function()
        local sp = TLO.Spawn('=' .. name)
        if not sp.ID() then return nil end
        local info = { type = sp.Type(), class = sp.Class.ShortName() }
        if info.type == 'Pet' or info.type == 'Mercenary' then info.master = sp.Master.CleanName() end
        return info
      end, nil)
    end,
    petOf = function(name) return safe(function() local p = TLO.Spawn('=' .. name).Pet.CleanName(); if p and p ~= 'NULL' then return p end end, nil) end,
  }
  local resolver = Resolver.new(api, cfg)
  local tail = Tail.new({
    me = api.me, cmd = function(c) mq.cmd(c) end, clock = clock,
    server = function() return safe(function() return TLO.EverQuest.Server() end, '') end,
    eqPath = function() return safe(function() return TLO.EverQuest.Path() end, nil) end,
    mqLogs = function() return safe(function() return TLO.MacroQuest.Path('logs')() end, nil) end,
  })
  local state = { running = true, driver = nil, seenDriver = nil, started = clock(), nextHello = 0, queue = {}, sent = 0, petAt = -100 }

  -- is this hit by me or my pet? -> who, pet name
  local function mine(ev)
    local src = ev.src
    if src == 'You' or src == 'YOU' or src == 'YOUR' or src == me then return me, nil end
    if src == '?' then return nil end
    if clock() - state.petAt > 3 then state.petAt = clock(); state.pet = api.petOf(me) end
    if state.pet and src == state.pet then return me, src end
    local a = resolver:classify(src)
    if a.kind ~= 'npc' and a.owner == me and a.name ~= me then return me, a.name end
    return nil
  end
  local function consider(ev)
    if not ev or ev.type ~= 'dmg' then return end
    local who, pet = mine(ev)
    if not who then return end
    local q = state.queue
    q[#q + 1] = { t = ev.t, tgt = ev.tgt, amount = ev.amount, ability = ev.ability, kind = ev.kind, pet = pet, crit = (ev.tags and ev.tags.crit) and true or nil }
    if #q > 2000 then table.remove(q, 1) end
  end

  local stub = { feed = function(_, ev) consider(ev) end, learnPet = function() return false end }   -- chat.lua notes purposeAt here
  local chat = Chat.new({ mq = mq, cfg = cfg, parser = parser, say = say, me = api.me, burn = function() return 'helper' end, tracker = stub,
    -- red text in this bot's MQ window: sent to the main window (it counts it for this bot)
    problem = function(text) local q = state.queue; q[#q + 1] = { ev = 'prob', t = os.time(), text = tostring(text):sub(1, 200) } end })
  chat:attach()

  local actors = deps.actors or Net.load()
  local box, why = Net.open(actors, Net.HELPER, function(c, m)
    if c.cmd == 'ping' or c.cmd == 'hello' then
      state.seenDriver, state.driver = clock(), c.driver or state.driver
      pcall(m.send, m, { type = 'pong', name = me, sent = state.sent, log = tail.state })
    elseif c.cmd == 'stop' then
      state.running = false
    elseif c.cmd == 'ini' then
      state.driver = c.driver or state.driver
      state.wantIni = true                       -- read and sent from the loop (not inside the message)
    end
  end)
  if not box then say('cannot reach the main script: ' .. tostring(why)); return false end
  local function toDriver(payload)
    if state.driver then return box:toToon(state.driver, Net.DRIVER, payload) end
    return box:toDrivers(payload)
  end
  say(('running for %s: sending its damage to the main window'):format(tostring(me)))

  local steps, nextFlush = 0, 0
  while state.running do
    local now = clock()
    tail:service(now, cfg)
    local lines = tail:poll(262144)
    for i = 1, #lines do
      local line = lines[i]
      if not line:find('dbw-check-', 1, true) then
        local t, body = parser.timestamp(line)
        if t then
          local ev = parser.parse(body, t)
          if ev and ev.type == 'dmg' and not chat:logLine(body) then consider(ev)
          elseif ev and ev.type == 'cast' then
            state.lastCast = { t = ev.t, spell = ev.ability }      -- the spell an interrupt or fizzle would stop
            state.queue[#state.queue + 1] = { ev = 'cast', t = ev.t, spell = ev.ability }   -- which ini lines it really used
          elseif ev and ev.src == 'You' and (ev.type == 'interrupt' or ev.type == 'fizzle' or ev.type == 'stunned') then
            -- this bot's own spell: here the cause can be told (stunned, stopped on purpose, moving, or a hit)
            if ev.type == 'stunned' then state.stunnedAt = ev.t
            elseif ev.type == 'fizzle' then
              local lc = state.lastCast
              state.queue[#state.queue + 1] = { ev = 'fiz', t = ev.t, spell = (lc and ev.t - lc.t <= 12) and lc.spell or nil }
            else
              local stunned = (state.stunnedAt and ev.t - state.stunnedAt <= 3) or safe(function() return TLO.Me.Stunned() end, false) == true
              local cause = stunned and 'stunned' or ((stub.purposeAt and math.abs(ev.t - stub.purposeAt) <= 2) and 'purpose')
                or ((safe(function() return TLO.Me.Moving() end, false) == true) and 'moving') or 'other'
              local lc = state.lastCast
              state.queue[#state.queue + 1] = { ev = 'int', t = ev.t, cause = cause, spell = (lc and ev.t - lc.t <= 12) and lc.spell or nil }
            end
          end
        end
      end
    end
    if mq.doevents then pcall(mq.doevents) end
    chat:service()
    -- the main window asked for this bot's E3 ini: read it, with what its items cast and what is in its gems
    if state.wantIni then
      state.wantIni = false
      local IniCheck = require('EQmanager.dbw.inicheck')
      local server = safe(function() return TLO.EverQuest.Server() end, '')
      local path = IniCheck.find(mq.configDir, me, server)
      local text = path and IniCheck.read(path)
      if text then
        local doc = IniCheck.parse(text)
        local rows = IniCheck.rows(doc)
        -- what its items cast (only the combat sections, at most 120 names: each look-up searches the bags)
        local effects, asked = {}, 0
        local want = { nukes = true, ['dots on assist'] = true, ['dots on command'] = true, burn = true, ['melee abilities'] = true, ['life support'] = true, heals = true }
        for _, r in ipairs(rows) do
          local name = IniCheck.options(r.v)
          if want[tostring(r.s):lower()] and name ~= '' and effects[name] == nil and asked < 120 then
            asked = asked + 1
            local eff = safe(function() return TLO.FindItem('=' .. name).Clicky.Spell.Name() end, nil)
            effects[name] = (eff and eff ~= '' and eff ~= 'NULL') and eff or false
          end
        end
        for k, v in pairs(effects) do if v == false then effects[k] = nil end end
        local gems = {}
        for g = 1, 14 do local nm = safe(function() return TLO.Me.Gem(g).Name() end, nil); if nm and nm ~= '' and nm ~= 'NULL' then gems[#gems + 1] = { g = g, name = nm } end end
        toDriver({ type = 'ini', name = me, path = path, rows = rows, effects = effects, gems = gems })
      else
        toDriver({ type = 'ini', name = me, missing = true })
      end
    end
    -- send what was found, twice a second
    if now >= nextFlush then
      nextFlush = now + 0.5
      if #state.queue > 0 and state.seenDriver then
        local q = state.queue
        state.queue = {}
        for a = 1, #q, 300 do
          local part = {}
          for b = a, math.min(#q, a + 299) do part[#part + 1] = q[b] end
          toDriver({ type = 'dmg', name = me, events = part })
        end
        state.sent = state.sent + #q
      end
    end
    -- say hello until the main script answers (once it has, nothing more is needed)
    if not state.seenDriver and now >= state.nextHello then
      state.nextHello = now + 5
      toDriver({ type = 'hello', name = me, log = tail.state })
    end
    if not state.seenDriver and now - state.started > 120 then say('no main window answered for 2 minutes: stopping'); break end
    -- the main script's character left the zone (camped, zoned, crashed): stop after 2 minutes of that
    if state.seenDriver and state.driver and now - (state.lastLook or -100) >= 10 then
      state.lastLook = now
      if api.spawn(state.driver) then state.driverGoneAt = nil
      elseif not state.driverGoneAt then state.driverGoneAt = now
      elseif now - state.driverGoneAt > 120 then say(state.driver .. ' has been gone for 2 minutes: stopping'); break end
    end
    steps = steps + 1
    if deps.maxSteps and steps >= deps.maxSteps then break end
    delay(100)
  end
  pcall(toDriver, { type = 'bye', name = me })
  chat:detach()
  box:close()
  say('stopped')
  return true, state
end

return H
