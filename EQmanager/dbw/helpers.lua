-- helpers.lua : the main script's side of the bot helpers ("Helpers" check box).
--   ticked:   starts the helper on every bot in your group (DanNet, else E3, else EQBC) and takes their
--             reports: each hit a bot says it did is matched with your own log; a hit your log never had is added to that bot, and a hit
--             your log had under Unknown is moved to the bot (with its pet's name learned)
--   unticked: tells every helper still running on your bots to stop
-- The bots are checked only when the script starts and when the box is ticked or unticked: no pings or restarts in between.
local Net = require('EQmanager.dbw.net')
local M = {}
M.__index = M

M.START = '/lua run EQmanager/dbw helper'
M.TEMPLATES = { dannet = '/dex {name} {cmd}', e3 = '/e3bct {name} {cmd}', eqbc = '/bct {name} //{cmd}' }
M.WAIT = 5            -- seconds a bot's hit waits for the same hit in your log before it is added
local KEEP = 20       -- seconds a counted hit is kept for matching

-- env: { mq, cfg, tracker, resolver, say, me = fn, pluginLoaded = fn(name), actors (optional, for tests), clock (optional) }
function M.new(env)
  local self = setmetatable({}, M)
  self.env, self.cfg, self.tracker = env, env.cfg, env.tracker
  self.clock = env.clock or os.clock
  self.toons = {}                 -- name -> { state, startedAt, tries, heardAt, recv, matched, added, moved }
  self.seen = {}                  -- your counted hits: "target|amount" -> list of { t, key, srcKey, at, used }
  self.added = {}                 -- hits added from a bot: "target|amount" -> list of { t, toon, at }
  self.pending = {}               -- a bot's hits still waiting for a match
  self.stats = { recv = 0, matched = 0, added = 0, moved = 0, lateSkipped = 0 }
  local actors = env.actors or Net.load()
  self.net, self.netWhy = Net.open(actors, Net.DRIVER, function(c, m) self:onMessage(c, m) end, function(e) self.err = tostring(e) end)
  -- the tracker tells us about every hit it counts, and asks before counting one a bot already reported
  local tr = self.tracker
  tr.onCounted = function(key, ev, src) self:counted(key, ev, src) end
  tr.skip = function(key, ev) return self:alreadyAdded(key, ev) end
  return self
end

local function sig(tgt, amount) return tostring(tgt) .. '|' .. tostring(amount) end

function M:toon(name)
  local h = self.toons[name]
  if not h then h = { name = name, state = 'off', tries = 0, recv = 0, matched = 0, added = 0, moved = 0 }; self.toons[name] = h end
  return h
end

function M:send(name, payload)
  if not self.net then return false end
  payload.driver = self.env.me()
  if name then return self.net:toToon(name, Net.HELPER, payload) end
  return self.net:send({ mailbox = Net.HELPER }, payload)
end

function M:bots()
  local r = self.env.resolver
  r.groupAt = -100; r:refreshGroup()
  local me, out = self.env.me(), {}
  for n in pairs(r.group) do if n ~= me then out[#out + 1] = n end end
  table.sort(out)
  return out
end

-- the command that runs `cmd` on another toon: DanNet, else EQBC (when E3 is not running), else E3
function M:remote(name, cmd)
  local pl = self.env.pluginLoaded
  local how = (pl and pl('MQ2DanNet')) and 'dannet' or ((pl and pl('MQ2EQBC')) and not (pl and pl('MQ2Mono')) and 'eqbc') or 'e3'
  return (M.TEMPLATES[how]:gsub('{name}', name):gsub('{cmd}', cmd)), how
end
function M:startCommand(name) return self:remote(name, M.START) end

-- "Stop on all toons": every helper hears "stop", and every toon in the group is told /lua stop dpsbotwatcher (and the bot watcher)
-- (that also stops the script on a toon that runs the window itself). The main script then stops too (init.lua).
M.STOP = '/lua stop EQmanager/dbw'
function M:stopEverywhere()
  self:send(nil, { cmd = 'stop' })
  local n = 0
  for _, name in ipairs(self:bots()) do
    pcall(self.env.mq.cmd, (self:remote(name, M.STOP)))
    pcall(self.env.mq.cmd, (self:remote(name, '/lua stop EQmanager/dbw/watch')))
    pcall(self.env.mq.cmd, (self:remote(name, '/lua stop dpsbotwatcher/watch')))   -- the old name, in case it is still running there
    pcall(self.env.mq.cmd, (self:remote(name, '/lua stop dpsbotwatcher')))
    self:toon(name).state = 'stopping'
    n = n + 1
  end
  return n
end

function M:start(name)
  local h = self:toon(name)
  if h.state == 'running' then return end
  self:send(name, { cmd = 'ping' })          -- it may be running already: its answer is enough
  local cmd, how = self:startCommand(name)
  pcall(self.env.mq.cmd, cmd)
  h.state, h.startedAt, h.tries, h.how = 'starting', self.clock(), h.tries + 1, how
end

function M:stopAll()
  self:send(nil, { cmd = 'stop' })            -- every helper still running on a bot, known or not
  for _, h in pairs(self.toons) do
    if h.state == 'running' or h.state == 'starting' then self:send(h.name, { cmd = 'stop' }); h.state = 'stopping' end
  end
end

function M:onMessage(c, m)
  local name = c.name
  if not name then return end
  local h = self:toon(name)
  if c.type == 'hello' or c.type == 'pong' then
    h.heardAt, h.log = self.clock(), c.log or h.log
    if not self.cfg.helpers then pcall(m.send, m, { cmd = 'stop' }); h.state = 'stopping'; return end
    if h.state ~= 'running' then h.state = 'running'; self.env.say(name .. "'s helper is running") end
    -- its E3 ini (for the battle report's ini check): asked for once
    if not h.iniAsked then h.iniAsked = true; pcall(m.send, m, { cmd = 'ini', driver = self.env.me() }) end
    if c.type == 'hello' then pcall(m.send, m, { cmd = 'ping', driver = self.env.me() }) end
  elseif c.type == 'dmg' then
    h.heardAt = self.clock()
    if h.state ~= 'running' and self.cfg.helpers then h.state = 'running' end
    if not self.cfg.helpers then return end
    for _, e in ipairs(c.events or {}) do self:fromBot(name, e) end
  elseif c.type == 'ini' then
    -- the bot's E3 ini, read by its helper: kept for the ini check of each battle
    if self.env.onIni then pcall(self.env.onIni, name, c) end
  elseif c.type == 'bye' then
    h.state = 'stopped'
  end
end

-- a hit a bot reported: does your log have it (under that bot, or under Unknown)?
function M:match(name, e)
  local list = self.seen[sig(e.tgt, e.amount)]
  if not list then return false end
  for _, x in ipairs(list) do
    if not x.used and math.abs((x.t or 0) - (e.t or 0)) <= 3 and (x.key == name or x.key == self.tracker.UNKNOWN) then
      x.used = true
      local h = self:toon(name)
      h.matched = h.matched + 1; self.stats.matched = self.stats.matched + 1
      if x.key == self.tracker.UNKNOWN then
        -- your log had it, but not whose: now you know
        local label = e.pet and ('Pet: ' .. (e.ability or 'Melee')) or (e.ability or 'Melee')
        self.tracker:moveHit(x.srcKey, name, e.amount, x.t, e.tgt, label)
        if e.pet then self.tracker:learnPet(e.pet, name) end
        h.moved = h.moved + 1; self.stats.moved = self.stats.moved + 1
      end
      return true
    end
  end
  return false
end

function M:fromBot(name, e)
  if type(e) ~= 'table' then return end
  -- the bot's own interrupts (with their cause) and fizzles
  if e.ev == 'int' then self.tracker:addInterrupt(name, e.t, e.cause, true, e.spell); return end
  if e.ev == 'fiz' then self.tracker:addFizzle(name, e.t, true, e.spell); return end
  if e.ev == 'prob' then self.tracker:addProblem(name, e.text, e.t, true); return end
  if e.ev == 'cast' then self.tracker:addCast(name, e.spell, true); return end
  if not e.tgt or not e.amount then return end
  local h = self:toon(name)
  h.recv = h.recv + 1; self.stats.recv = self.stats.recv + 1
  if not self:match(name, e) then self.pending[#self.pending + 1] = { name = name, e = e, at = self.clock() } end
end

-- the tracker counted a hit (from your log or your chat): remember it, and see whether a bot's hit was waiting for it
function M:counted(key, ev, src)
  if ev.fromHelper then return end
  local k = sig(ev.tgt, ev.amount)
  local list = self.seen[k]
  if not list then list = {}; self.seen[k] = list end
  list[#list + 1] = { t = ev.t, key = key, srcKey = src and src.key or nil, at = self.clock() }
  if #self.pending > 0 then
    for i = #self.pending, 1, -1 do
      local p = self.pending[i]
      if sig(p.e.tgt, p.e.amount) == k and self:match(p.name, p.e) then table.remove(self.pending, i) end
    end
  end
end

-- a hit in your log that a bot already reported and that was added: do not count it twice
function M:alreadyAdded(key, ev)
  if ev.fromHelper then return false end
  local list = self.added[sig(ev.tgt, ev.amount)]
  if not list then return false end
  for i, x in ipairs(list) do
    if math.abs((x.t or 0) - (ev.t or 0)) <= 3 and (x.toon == key or key == self.tracker.UNKNOWN) then
      table.remove(list, i); self.stats.lateSkipped = self.stats.lateSkipped + 1
      return true
    end
  end
  return false
end

-- once a loop
function M:service()
  local now, cfg = self.clock(), self.cfg
  if cfg.helpers ~= self.wasOn then
    if cfg.helpers then
      self.env.say('starting the helpers on your bots')
      for _, n in ipairs(self:bots()) do self:toon(n).tries = 0; self:start(n) end
    elseif self.wasOn ~= nil or not self.checkedLeftovers then
      if self.wasOn ~= nil then self.env.say('stopping the helpers on your bots') end
      self:stopAll()
    end
    self.wasOn, self.checkedLeftovers = cfg.helpers, true
  end
  -- the bots are only checked when the script starts and when the box is ticked or unticked (above), never on a timer
  if cfg.helpers then
    -- a bot's hit that waited long enough without your log having it: add it to that bot
    if #self.pending > 0 then
      local keep = {}
      for _, p in ipairs(self.pending) do
        if now - p.at >= M.WAIT then
          local e = p.e
          local ev = { type = 'dmg', kind = e.kind, t = e.t, src = p.name, tgt = e.tgt, amount = e.amount, ability = e.ability or 'Melee',
            tags = e.crit and { crit = true } or nil, fromHelper = true, label = e.pet and ('Pet: ' .. (e.ability or 'Melee')) or nil }
          pcall(self.tracker.feed, self.tracker, ev, os.time())
          local k = sig(e.tgt, e.amount)
          local list = self.added[k]; if not list then list = {}; self.added[k] = list end
          list[#list + 1] = { t = e.t, toon = p.name, at = now }
          local h = self:toon(p.name); h.added = h.added + 1; self.stats.added = self.stats.added + 1
        else keep[#keep + 1] = p end
      end
      self.pending = keep
    end
  else
    self.pending = {}
  end
  if now - (self.lastSweep or -100) >= 2 then
    self.lastSweep = now
    for _, tab in ipairs({ self.seen, self.added }) do
      for k, list in pairs(tab) do
        local i = 1
        while i <= #list do if now - list[i].at > KEEP then table.remove(list, i) else i = i + 1 end end
        if #list == 0 then tab[k] = nil end
      end
    end
  end
end

function M:close() if self.net then self.net:close() end end

-- one line for the window: "Helpers: 4/4 running"
function M:summary()
  local n, run = 0, 0
  for _, h in pairs(self.toons) do if h.state ~= 'off' then n = n + 1 end; if h.state == 'running' then run = run + 1 end end
  if not self.net then return 'not available: ' .. tostring(self.netWhy) end
  if not self.cfg.helpers then return run > 0 and (run .. ' still stopping') or 'off' end
  return ('%d of %d running, %d of their hits matched your log, %d added, %d moved from Unknown'):format(run, n, self.stats.matched, self.stats.added, self.stats.moved)
end

return M
