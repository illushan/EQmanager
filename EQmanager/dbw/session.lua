-- session.lua : remembers the whole session (not only the last 10 fights) and writes it as one text file to upload to Claude:
--   lua\dpsbotwatcher\Dumps\Session report <date time> <toon>.txt   the "Dump session" button  (or /dbw dump)
--   lua\dpsbotwatcher\Dumps\Session report (current) <toon>.txt     rewritten every 5 minutes and when the script stops
-- Each file ends with a DATA block (the same numbers, for the script): store.lua folds it into the Progressive file.
-- What it keeps: every fight (short), each toon over the day (damage by ability, heals by spell, damage taken, deaths, misses,
-- interrupts, resists), every mob met (its attacks and spells, who it hit, what it cast and whether anyone interrupted it, its
-- rampages/flurries/enrage, what it said), the lines before each death, the red-text problems, the ini check findings, and every
-- line the parser did not understand (counted, numbers replaced by #) so missing formats and boss emotes can be found.
-- Nothing in here touches the game; the main script feeds it.
local Sess = {}
Sess.__index = Sess

Sess.FOLDER = 'Dumps'
local MAXKEYS = 400        -- distinct unparsed lines kept per list
local RING = 900           -- recent lines kept for the "before each death" part

local function commas(n)
  local s = ('%d'):format(math.floor((n or 0) + 0.5))
  local out = s:reverse():gsub('(%d%d%d)', '%1,'):reverse()
  return (out:gsub('^,', ''):gsub('^%-,', '-'))
end
local function clock(sec)
  sec = math.floor(sec or 0)
  if sec >= 3600 then return ('%d:%02d:%02d'):format(math.floor(sec / 3600), math.floor((sec % 3600) / 60), sec % 60) end
  return ('%d:%02d'):format(math.floor(sec / 60), sec % 60)
end
local function hms(t) return t and os.date('%H:%M:%S', t) or '--:--:--' end
local function pct(a, b) if not b or b <= 0 then return 0 end return math.floor(100 * a / b + 0.5) end
local function pad(s, n) s = tostring(s); if #s >= n then return s:sub(1, n) end return s .. (' '):rep(n - #s) end
local function rpad(s, n) s = tostring(s); if #s >= n then return s end return (' '):rep(n - #s) .. s end
local function sortedBy(tab, field)
  local list = {}
  for _, v in pairs(tab) do list[#list + 1] = v end
  table.sort(list, function(a, b) return (a[field] or 0) > (b[field] or 0) end)
  return list
end

-- env: { resolver, tracker, me = fn, version, cfg }
function Sess.new(env)
  local self = setmetatable({}, Sess)
  self.env = env
  self.startWall = os.time()
  self.firstT, self.lastT = nil, nil
  self.lines, self.parsedN, self.byType = 0, 0, {}
  self.zones = {}
  self.fights = {}
  self.toons = {}
  self.mobs = {}
  self.deaths = {}
  self.ring, self.ringPos = {}, 0
  self.unparsedCombat, self.nCombatKeys = {}, 0
  self.unparsedOther, self.nOtherKeys = {}, 0
  self.problems = {}
  self.ini = {}
  self.burns = {}
  return self
end

-- ---- who is who ---------------------------------------------------------------------------------------------------------------
function Sess:me() return (self.env.me and self.env.me()) or 'You' end
function Sess:norm(name)
  if name == 'You' or name == 'YOU' or name == 'you' or name == 'YOUR' or name == 'Your' then return self:me() end
  return name
end
function Sess:isOurs(name)
  if not name or name == '?' then return false end
  name = self:norm(name)
  if name == self:me() then return true end
  local r = self.env.resolver
  r:refreshGroup()
  if r.group[name] then return true end
  local a = r:classify(name)
  return (a.kind == 'pet' or a.kind == 'merc') and r.group[a.owner] == true
end
function Sess:isNpc(name)
  if not name or name == '?' or name == 'You' or name == 'YOU' then return false end
  return self.env.resolver:classify(name).kind == 'npc'
end

function Sess:toon(name)
  local x = self.toons[name]
  if not x then
    x = { name = name, total = 0, active = 0, fights = 0, hits = 0, max = 0, crits = 0, ab = {}, heal = { total = 0, count = 0, max = 0, bySpell = {}, byTarget = {} },
      taken = 0, takenHits = 0, takenMax = 0, takenBy = {}, deaths = {}, casts = 0, interrupts = 0, fizzles = 0, resisted = {}, missed = 0,
      defense = { hit = 0, miss = 0, dodge = 0, parry = 0, riposte = 0, block = 0, rune = 0, invulnerable = 0, other = 0 } }
    self.toons[name] = x
  end
  return x
end
function Sess:mob(name)
  local m = self.mobs[name]
  if not m then
    m = { name = name, fought = 0, kills = 0, secs = 0, boss = false, dealt = 0, taken = 0, hits = 0, max = 0, ab = {}, victims = {},
      casts = {}, castN = 0, interrupted = 0, specials = {}, speech = {}, speechN = 0, killedToons = {}, firstT = nil, lastT = nil, ttk = {} }
    self.mobs[name] = m
  end
  return m
end

-- ---- every line -------------------------------------------------------------------------------------------------------------
local function remember(self, t, body, info)
  self.ringPos = self.ringPos % RING + 1
  local r = info or {}
  r.t, r.body = t, body
  self.ring[self.ringPos] = r
end

-- chat between players is not part of the fight: these lines are never counted as "not understood"
local CHATTER = { ' tells you, ', ' tells the group', ' tells the guild', ' tells the raid', ' says out of character', ' auctions, ',
  ' shouts, ', ' tells ', 'You told ', 'You say', 'You tell', '[MQ2]', 'dbw-check', 'Your Location is', 'channel ',
  'party experience', 'experience!', 'ability point', 'You receive ', ' from the corpse', 'Making all existing corpses visible',
  ' feeds you with power', ' begins to glow', ' flickers with a pale light', ' sparkles', ' feels alive with power', 'You have gained' }
local function noise(body)
  if body:match('^%s*<[^>]*>%s*$') then return true end            -- a bare spell name (a proc or song with no message of its own)
  for _, w in ipairs(CHATTER) do if body:find(w, 1, true) then return true end end
  return false
end

function Sess:line(t, body, ev, inFight)
  self.lines = self.lines + 1
  if t then
    if not self.firstT or t < self.firstT then self.firstT = t end
    if not self.lastT or t > self.lastT then self.lastT = t end
  end
  if ev then
    self.parsedN = self.parsedN + 1
    self.byType[ev.type] = (self.byType[ev.type] or 0) + 1
    local ok, err = pcall(self.event, self, ev, body)
    if not ok and not self.err then self.err = tostring(err) end
    return
  end
  -- not understood
  if noise(body) then return end
  local key = body:gsub('%d+', '#'):sub(1, 160)
  local combat = self.env.parser and self.env.parser.looksLikeCombat(body)
  local tab, countField = combat and self.unparsedCombat or self.unparsedOther, combat and 'nCombatKeys' or 'nOtherKeys'
  if not combat and not inFight then return end           -- outside fights only damage-like lines matter
  local x = tab[key]
  if not x then
    if self[countField] >= MAXKEYS then return end
    self[countField] = self[countField] + 1
    x = { key = key, n = 0, example = body:sub(1, 200), first = t }
    tab[key] = x
  end
  x.n = x.n + 1
  if inFight then remember(self, t, body) end
end

function Sess:event(ev, body)
  local ty, t = ev.type, ev.t
  if ty == 'zone' then
    self.zones[#self.zones + 1] = { t = t, zone = ev.zone }
    return
  end
  if ty == 'dmg' then
    local tgtOurs = self:isOurs(ev.tgt)
    if tgtOurs then
      local victim = self:norm(ev.tgt)
      remember(self, t, body, { k = 'dmg', tgt = victim, src = (ev.src and ev.src ~= '?') and ev.src or (ev.ability or 'no caster named'), amt = ev.amount or 0 })
      local d = self:toon(victim).defense
      d.hit = d.hit + 1
    end
    return
  end
  if ty == 'heal' then
    if self:isOurs(ev.tgt) then
      local tg = self:norm(ev.tgt)
      remember(self, t, body, { k = 'heal', tgt = tg, src = (ev.src and ev.src ~= '?') and self:norm(ev.src) or (ev.ability or '?'), amt = ev.amount or 0 })
      if ev.divine then
        local x = self:toon(tg)
        x.divine = x.divine or {}
        x.divine[#x.divine + 1] = t
      end
    end
    return
  end
  if ty == 'absorb' then
    local x = self:toon(self:me())
    x.absorbed, x.absorbedN = (x.absorbed or 0) + (ev.amount or 0), (x.absorbedN or 0) + 1
    return
  end
  if ty == 'ocast' or ty == 'cast' then
    local who = self:norm(ev.src)
    if self:isNpc(who) then
      local m = self:mob(who)
      local sp = ev.ability or '(a spell)'
      local c = m.casts[sp]
      if not c then c = { name = sp, n = 0, interrupted = 0, times = {} }; m.casts[sp] = c end
      local dup = m.lastSeen and m.lastSeen.spell == sp and math.abs(t - m.lastSeen.t) <= 3
      if not dup then
        c.n = c.n + 1
        if #c.times < 40 then c.times[#c.times + 1] = t end
        m.castN = m.castN + 1
      end
      m.lastCast = { spell = sp, t = t }
      remember(self, t, body)
    elseif self:isOurs(who) then
      local x = self:toon(who)
      x.casts = x.casts + 1
    end
    return
  end
  if ty == 'interrupt' or ty == 'fizzle' then
    local who = self:norm(ev.src)
    if self:isNpc(who) and ty == 'interrupt' then
      local m = self:mob(who)
      m.interrupted = m.interrupted + 1
      if m.lastCast and t - m.lastCast.t <= 12 then
        local c = m.casts[m.lastCast.spell]; if c then c.interrupted = c.interrupted + 1 end
      end
      remember(self, t, body)
    elseif self:isOurs(who) then
      local x = self:toon(who)
      if ty == 'interrupt' then x.interrupts = x.interrupts + 1 else x.fizzles = x.fizzles + 1 end
    end
    return
  end
  if ty == 'resist' then
    local x = self:toon(self:me())
    local sp = ev.ability or '?'
    x.resisted[sp] = (x.resisted[sp] or 0) + 1
    return
  end
  if ty == 'special' then
    local who = ev.src
    if self:isOurs(who) then return end
    if who and who ~= '?' then
      local m = self:mob(who)
      m.specials[ev.what] = (m.specials[ev.what] or 0) + 1
    end
    remember(self, t, body)
    return
  end
  if ty == 'defend' then
    if self:isOurs(ev.tgt) then
      local d = self:toon(self:norm(ev.tgt)).defense
      d[ev.how] = (d[ev.how] or 0) + 1
    elseif self:isOurs(ev.src) then
      local x = self:toon(self:norm(ev.src))
      x.missed = x.missed + 1
    end
    return
  end
  if ty == 'say' then
    if self:isNpc(ev.src) and not tostring(ev.text):find('Master', 1, true) then
      local m = self:mob(ev.src)
      local k = ev.how .. ": '" .. tostring(ev.text):sub(1, 140) .. "'"
      if m.speech[k] then m.speech[k].n = m.speech[k].n + 1
      elseif m.speechN < 12 then m.speechN = m.speechN + 1; m.speech[k] = { text = k, n = 1, first = t } end
      remember(self, t, body)
    end
    return
  end
  if ty == 'slain' then
    local victim = self:norm(ev.tgt)
    if self:isOurs(victim) and self.env.resolver:classify(victim).kind == 'pc' or victim == self:me() then
      local killer = (ev.src and ev.src ~= '?') and self:norm(ev.src) or nil
      local d = { t = t, toon = victim, killer = killer, lines = {}, summary = {} }
      -- the 20 seconds before it: what hit this toon (by source), what healed it (by healer), what else happened, then the last lines
      local list = {}
      for i = 1, #self.ring do
        local r = self.ring[i]
        if r and r.t and r.t >= t - 20 and r.t <= t then list[#list + 1] = r end
      end
      table.sort(list, function(a, b) return a.t < b.t end)
      local dmgBy, healBy, dmgT, healT, slices, events, seenEv = {}, {}, 0, 0, {}, {}, {}
      for _, r in ipairs(list) do
        local slot = math.floor((t - r.t) / 4)           -- 0 = the last 4 seconds, 4 = 16-20 seconds before
        if r.k == 'dmg' and r.tgt == victim then
          dmgT = dmgT + r.amt; dmgBy[r.src] = (dmgBy[r.src] or 0) + r.amt
          slices[slot] = slices[slot] or { d = 0, h = 0 }; slices[slot].d = slices[slot].d + r.amt
        elseif r.k == 'heal' and r.tgt == victim then
          healT = healT + r.amt; healBy[r.src] = (healBy[r.src] or 0) + r.amt
          slices[slot] = slices[slot] or { d = 0, h = 0 }; slices[slot].h = slices[slot].h + r.amt
        elseif not r.k then
          local key = r.body:gsub('%d+', '#')
          if not seenEv[key] and #events < 14 then seenEv[key] = true; events[#events + 1] = hms(r.t) .. '  ' .. r.body:sub(1, 150) end
        end
      end
      local function top(tab)
        local l = {}
        for n, v in pairs(tab) do l[#l + 1] = { n, v } end
        table.sort(l, function(a, b) return a[2] > b[2] end)
        local o = {}
        for i = 1, math.min(6, #l) do o[#o + 1] = l[i][1] .. ' ' .. commas(l[i][2]) end
        return table.concat(o, ', ')
      end
      d.summary[#d.summary + 1] = ('Damage taken in those 20 s: %s (%s)'):format(commas(dmgT), top(dmgBy))
      d.summary[#d.summary + 1] = ('Heals received in those 20 s: %s (%s)'):format(commas(healT), healT > 0 and top(healBy) or 'none')
      local sl = {}
      for k = 4, 0, -1 do local x = slices[k]; sl[#sl + 1] = ('%d-%ds: -%s +%s'):format(k * 4 + 4, k * 4, commas(x and x.d or 0), commas(x and x.h or 0)) end
      d.summary[#d.summary + 1] = 'By 4 seconds (seconds before death: damage taken, healing received): ' .. table.concat(sl, ' | ')
      for _, e in ipairs(events) do d.summary[#d.summary + 1] = 'Event ' .. e end
      for i = math.max(1, #list - 9), #list do d.lines[#d.lines + 1] = hms(list[i].t) .. '  ' .. list[i].body:sub(1, 170) end
      self.deaths[#self.deaths + 1] = d
      local x = self:toon(victim)
      x.deaths[#x.deaths + 1] = { t = t, killer = killer }
      if killer and self:isNpc(killer) then
        local m = self:mob(killer)
        m.killedToons[#m.killedToons + 1] = victim .. ' at ' .. hms(t)
      end
    elseif self:isNpc(victim) then
      local m = self:mob(victim)
      m.kills = m.kills + 1
    end
    return
  end
end

-- ---- each fight, when it ends -----------------------------------------------------------------------------------------------
-- sh: what the fight detail shows for the whole fight (window.lua's detailData)
function Sess:fight(f, sh)
  if not f or not sh then return end
  local group = sh.group or 0
  local incTotal = (sh.inc and sh.inc.total) or 0
  if group <= 0 and incTotal <= 0 then return end
  local dur = sh.fightDur or sh.dur or 1
  local rec = { id = f.id, startT = f.startT, endT = f.endT, dur = dur, name = f.name or '?', mobs = f.mobCount or 0, group = group, taken = incTotal,
    top = {}, deaths = {}, burn = f.burn and true or false, bosses = {} }
  local people = {}
  for _, r in ipairs(sh.people or {}) do if r.cat == nil or r.cat == 'group' or r.cat == 'unknown' then people[#people + 1] = r end end
  table.sort(people, function(a, b) return (a.total or 0) > (b.total or 0) end)
  for i = 1, math.min(6, #people) do
    local r = people[i]
    if (r.total or 0) > 0 then rec.top[#rec.top + 1] = ('%s %s'):format(r.name, commas((r.total or 0) / math.max(1, dur))) end
  end
  for _, d in ipairs(self.deaths) do if d.t >= f.startT - 2 and d.t <= (f.endT or f.startT) + 15 then rec.deaths[#rec.deaths + 1] = d.toon end end
  -- each toon over the day
  for _, r in ipairs(people) do
    local x = self:toon(r.name)
    x.class = x.class or r.class
    if (r.total or 0) > 0 or r.heal then x.fights = x.fights + 1 end
    x.total = x.total + (r.total or 0)
    x.active = x.active + ((r.total or 0) > 0 and (r.active or 0) or 0)
    x.hits = x.hits + (r.hits or 0)
    if (r.max or 0) > x.max then x.max = r.max end
    for _, a in pairs(r.ab or {}) do
      if (a.total or 0) > 0 then
        local y = x.ab[a.name]
        if not y then y = { name = a.name, total = 0, hits = 0, max = 0, crits = 0 }; x.ab[a.name] = y end
        y.total, y.hits, y.crits = y.total + a.total, y.hits + (a.hits or 0), y.crits + (a.crits or 0)
        if (a.max or 0) > y.max then y.max = a.max end
      end
    end
    local h = r.heal
    if h then
      local xh = x.heal
      xh.total, xh.count = xh.total + (h.total or 0), xh.count + (h.count or 0)
      if (h.max or 0) > xh.max then xh.max = h.max end
      for _, sp in pairs(h.bySpell or {}) do
        local y = xh.bySpell[sp.name]
        if not y then y = { name = sp.name, total = 0, count = 0, max = 0 }; xh.bySpell[sp.name] = y end
        y.total, y.count = y.total + sp.total, y.count + sp.count
        if sp.max > y.max then y.max = sp.max end
      end
      for tg, v in pairs(h.byTarget or {}) do xh.byTarget[tg] = (xh.byTarget[tg] or 0) + v end
    end
  end
  -- the mobs: their damage to your side, and how long they lasted
  for _, m in ipairs((sh.inc and sh.inc.mobs) or {}) do
    local name = m.name
    local y = self:mob(name)
    y.boss = y.boss or (m.boss == true)
    if m.boss then rec.bosses[#rec.bosses + 1] = name end
    y.taken = y.taken + (m.total or 0)
    y.hits = y.hits + (m.hits or 0)
    if (m.max or 0) > y.max then y.max = m.max end
    for _, a in pairs(m.ab or {}) do
      local z = y.ab[a.name]
      if not z then z = { name = a.name, total = 0, hits = 0, max = 0 }; y.ab[a.name] = z end
      z.total, z.hits = z.total + a.total, z.hits + a.hits
      if a.max > z.max then z.max = a.max end
    end
    for _, v in pairs(m.byTarget or {}) do
      local z = y.victims[v.name]
      if not z then z = { name = v.name, total = 0, hits = 0, max = 0 }; y.victims[v.name] = z end
      z.total, z.hits = z.total + v.total, z.hits + v.hits
      if v.max > z.max then z.max = v.max end
      local tx = self:toon(v.name)
      tx.taken, tx.takenHits = tx.taken + v.total, tx.takenHits + v.hits
      if v.max > tx.takenMax then tx.takenMax = v.max end
      tx.takenBy[name] = (tx.takenBy[name] or 0) + v.total
    end
  end
  for _, m in ipairs(f.mobList or {}) do
    local y = self:mob(m.name)
    y.fought = y.fought + 1
    y.dealt = y.dealt + (m.total or 0)
    y.boss = y.boss or (m.boss == true)
    local s0, s1 = m.startT or f.startT, m.deadT or m.endT or f.endT
    if s0 and s1 and s1 >= s0 then y.secs = y.secs + (s1 - s0 + 1); if m.dead and #y.ttk < 30 then y.ttk[#y.ttk + 1] = s1 - s0 + 1 end end
    if not y.firstT or (s0 and s0 < y.firstT) then y.firstT = s0 end
    if not y.lastT or (s1 and s1 > y.lastT) then y.lastT = s1 end
  end
  if f.burn then self.burns[#self.burns + 1] = { t = f.burn.startT, why = f.burn.why, fight = f.name } end
  for _, x in ipairs(sh.ini or {}) do
    local k = tostring(x.toon) .. '|' .. tostring(x.title)
    local y = self.ini[k]
    if not y then y = { toon = x.toon, severity = x.severity, title = x.title, why = x.why, suggest = x.suggest, line = x.line, n = 0 }; self.ini[k] = y end
    y.n = y.n + 1
  end
  self.fights[#self.fights + 1] = rec
end

-- a spell a mob on extended target was seen casting (read from the game every half second, so the chat filters do not matter)
function Sess:mobCast(name, spell, t)
  if not name or name == '' or not spell or spell == '' then return end
  name = (self.env.parser and self.env.parser.article) and self.env.parser.article(name) or name
  local m = self:mob(name)
  local c = m.casts[spell]
  if not c then c = { name = spell, n = 0, interrupted = 0, times = {} }; m.casts[spell] = c end
  c.seen = (c.seen or 0) + 1
  m.lastSeen = { spell = spell, t = t }
  -- the same cast already counted from the log (its "begins to cast" line) is not counted twice
  if m.lastCast and m.lastCast.spell == spell and math.abs(t - m.lastCast.t) <= 3 then return end
  c.n = c.n + 1
  if #c.times < 40 then c.times[#c.times + 1] = t end
  m.castN = m.castN + 1
end

-- each group member's HP, mana and endurance, once a second (lowest, and the seconds spent low while fighting)
function Sess:groupSample(name, hp, mana, endu, inFight)
  if not name or not hp then return end
  local x = self:toon(name)
  x.samples = (x.samples or 0) + 1
  if not x.lowHP or hp < x.lowHP then x.lowHP = hp end
  if inFight then
    x.fightSamples = (x.fightSamples or 0) + 1
    if hp < 30 then x.under30 = (x.under30 or 0) + 1 end
    if mana and mana > 0 then
      if not x.lowMana or mana < x.lowMana then x.lowMana = mana end
      if mana < 20 then x.underMana20 = (x.underMana20 or 0) + 1 end
      x.hasMana = true
    end
    if endu and endu < 20 then x.underEnd20 = (x.underEnd20 or 0) + 1 end
  end
end

-- the zone's short name (what MQ2Nav's maps are named after), noted by the main script when you zone
function Sess:zoneShort(short)
  if not short or short == '' then return end
  self.zoneShorts = self.zoneShorts or {}
  for _, z in ipairs(self.zoneShorts) do if z == short then return end end
  self.zoneShorts[#self.zoneShorts + 1] = short
end

function Sess:problem(toon, text)
  local k = tostring(toon) .. '|' .. tostring(text):gsub('%d+', '#'):sub(1, 140)
  local p = self.problems[k]
  if not p then p = { toon = toon, text = tostring(text):sub(1, 160), n = 0 }; self.problems[k] = p end
  p.n = p.n + 1
end

-- ---- the numbers, for store.lua (plain tables: no functions, nothing that points back) ---------------------------------------------
function Sess:id() return os.date('%Y-%m-%d %H:%M:%S', self.firstT or self.startWall) .. ' ' .. self:me() end
function Sess:data()
  local function copy(v, depth)
    if type(v) ~= 'table' then return v end
    if depth > 8 then return nil end
    local o = {}
    for k, x in pairs(v) do if k ~= 'lastCast' and k ~= 'lastSeen' then o[k] = copy(x, depth + 1) end end
    return o
  end
  local deaths = {}
  for _, d in ipairs(self.deaths) do
    local last = {}
    for i = math.max(1, #d.lines - 5), #d.lines do last[#last + 1] = d.lines[i] end
    deaths[#deaths + 1] = { t = d.t, toon = d.toon, killer = d.killer, summary = copy(d.summary or {}, 0), lines = last }
  end
  local fightSecs, groupTotal, takenTotal = 0, 0, 0
  for _, f in ipairs(self.fights) do fightSecs = fightSecs + f.dur; groupTotal = groupTotal + f.group; takenTotal = takenTotal + f.taken end
  return {
    v = 1, id = self:id(), me = self:me(), version = tostring(self.env.version), written = os.time(),
    session = { zoneShorts = copy(self.zoneShorts or {}, 0), first = self.firstT or self.startWall, last = self.lastT or os.time(), fights = #self.fights, combat = fightSecs, group = groupTotal,
      taken = takenTotal, deaths = #self.deaths, burns = #self.burns, lines = self.lines, parsed = self.parsedN, zones = copy(self.zones, 0) },
    toons = copy(self.toons, 0), mobs = copy(self.mobs, 0), fights = copy(self.fights, 0), deaths = deaths, burns = copy(self.burns, 0),
    problems = copy(self.problems, 0), ini = copy(self.ini, 0), unparsedCombat = copy(self.unparsedCombat, 0), unparsedOther = copy(self.unparsedOther, 0),
    byType = copy(self.byType, 0),
  }
end
-- a session object around numbers from a DATA block (store.lua uses it to print the totals of every session)
function Sess.fromData(env, d)
  local self = Sess.new(env)
  for _, k in ipairs({ 'toons', 'mobs', 'fights', 'deaths', 'burns', 'problems', 'ini', 'unparsedCombat', 'unparsedOther', 'byType' }) do
    if type(d[k]) == 'table' then self[k] = d[k] end
  end
  for _, dd in ipairs(self.deaths) do dd.lines = dd.lines or {}; dd.summary = dd.summary or {} end
  self.zones = (d.session and d.session.zones) or {}
  return self
end

-- ---- the file -----------------------------------------------------------------------------------------------------------------
function Sess:text(extra)
  extra = extra or {}
  local out = {}
  local function A(s) out[#out + 1] = s or '' end
  local function want(part) return not extra.only or extra.only[part] == true end
  local realA = A
  if extra.only and not extra.only.header then A = function() end end      -- the header's own lines are left out
  local now = os.time()
  local fightSecs, groupTotal, takenTotal = 0, 0, 0
  for _, f in ipairs(self.fights) do fightSecs = fightSecs + f.dur; groupTotal = groupTotal + f.group; takenTotal = takenTotal + f.taken end
  A(('SESSION REPORT - DPS and Bot watcher  (version %s)  written %s by %s'):format(tostring(self.env.version), os.date('%Y-%m-%d %H:%M:%S', now), self:me()))
  A(('Session: %s to %s (%s).  Fights: %d, %s in combat.  Log lines read: %s, understood: %s.'):format(hms(self.firstT or self.startWall), hms(self.lastT or now),
    clock((self.lastT or now) - (self.firstT or self.startWall)), #self.fights, clock(fightSecs), commas(self.lines), commas(self.parsedN)))
  if #self.zones > 0 then
    local z = {}
    for _, x in ipairs(self.zones) do z[#z + 1] = hms(x.t) .. ' ' .. x.zone end
    A('Zones: ' .. table.concat(z, ', '))
  end
  A(('Group damage %s (%s dps over the time in combat), damage taken %s, deaths %d, burns %d.'):format(commas(groupTotal), commas(groupTotal / math.max(1, fightSecs)),
    commas(takenTotal), #self.deaths, #self.burns))
  A('Upload this whole file to Claude for a breakdown of the day and suggestions.')
  A = realA

  if want('toons') then
  -- each toon
  A(''); A('== EACH TOON OVER THE SESSION (damage, healing, damage taken, defence, deaths)')
  local toons = sortedBy(self.toons, 'total')
  for _, x in ipairs(toons) do
    if x.total > 0 or x.heal.total > 0 or x.taken > 0 or #x.deaths > 0 then
      A('')
      A(('%s%s   damage %s (%d%% of group), %s dps while fighting, %s dps over all combat, biggest hit %s, fights %d'):format(x.name, x.class and (' (' .. x.class .. ')') or '',
        commas(x.total), pct(x.total, groupTotal), commas(x.total / math.max(1, x.active)), commas(x.total / math.max(1, fightSecs)), commas(x.max), x.fights))
      local abs = sortedBy(x.ab, 'total')
      if #abs > 0 then
        A('   ' .. pad('Ability', 34) .. rpad('Damage', 13) .. rpad('%', 5) .. rpad('Hits', 7) .. rpad('Avg', 9) .. rpad('Max', 9) .. rpad('Crit', 6))
        for i = 1, math.min(14, #abs) do
          local a = abs[i]
          A('   ' .. pad(a.name, 34) .. rpad(commas(a.total), 13) .. rpad(pct(a.total, x.total) .. '%', 5) .. rpad(a.hits, 7) .. rpad(commas(a.total / math.max(1, a.hits)), 9)
            .. rpad(commas(a.max), 9) .. rpad(pct(a.crits, a.hits) .. '%', 6))
        end
        if #abs > 14 then A(('   ... and %d more abilities'):format(#abs - 14)) end
      end
      if x.heal.total > 0 then
        local tg = {}
        for n, v in pairs(x.heal.byTarget) do tg[#tg + 1] = { n, v } end
        table.sort(tg, function(a, b) return a[2] > b[2] end)
        local tp = {}
        for i = 1, math.min(6, #tg) do tp[#tp + 1] = tg[i][1] .. ' ' .. commas(tg[i][2]) end
        A(('   Healed %s in %d heals (biggest %s), on %s'):format(commas(x.heal.total), x.heal.count, commas(x.heal.max), table.concat(tp, ', ')))
        local sp = sortedBy(x.heal.bySpell, 'total')
        for i = 1, math.min(10, #sp) do
          local s = sp[i]
          A(('     %-32s %12s  %3d%%  %5d heals  avg %8s  max %8s'):format(s.name:sub(1, 32), commas(s.total), pct(s.total, x.heal.total), s.count, commas(s.total / math.max(1, s.count)), commas(s.max)))
        end
      end
      if x.taken > 0 then
        local by = {}
        for n, v in pairs(x.takenBy) do by[#by + 1] = { n, v } end
        table.sort(by, function(a, b) return a[2] > b[2] end)
        local bp = {}
        for i = 1, math.min(5, #by) do bp[#bp + 1] = by[i][1] .. ' ' .. commas(by[i][2]) end
        A(('   Took %s in %d hits (biggest %s), most from %s'):format(commas(x.taken), x.takenHits, commas(x.takenMax), table.concat(bp, ', ')))
      end
      local d = x.defense
      local swings = d.hit + d.miss + d.dodge + d.parry + d.riposte + d.block + d.rune + d.invulnerable + d.other
      if swings > 20 then
        A(('   Attacks on it: %d, hit %d%%, missed %d%%, dodged %d%%, parried %d%%, riposted %d%%, blocked %d%%, rune %d%%'):format(swings, pct(d.hit, swings), pct(d.miss, swings),
          pct(d.dodge, swings), pct(d.parry, swings), pct(d.riposte, swings), pct(d.block, swings), pct(d.rune, swings)))
      end
      local bits = {}
      if x.casts > 0 then bits[#bits + 1] = x.casts .. ' casts seen' end
      if x.interrupts > 0 then bits[#bits + 1] = x.interrupts .. ' interrupted' end
      if x.fizzles > 0 then bits[#bits + 1] = x.fizzles .. ' fizzled' end
      if x.missed > 0 then bits[#bits + 1] = x.missed .. ' of its swings missed' end
      local rs = {}
      for sp, n in pairs(x.resisted) do rs[#rs + 1] = sp .. ' x' .. n end
      if #rs > 0 then bits[#bits + 1] = 'resisted: ' .. table.concat(rs, ', ') end
      if #bits > 0 then A('   ' .. table.concat(bits, '; ')) end
      if (x.absorbed or 0) > 0 then A(('   A rune (Spellshield) absorbed %s in %d hits'):format(commas(x.absorbed), x.absorbedN or 0)) end
      if x.lowHP then
        local fs = math.max(1, x.fightSamples or 0)
        A(('   Lowest HP %d%%; under 30%% HP for %ds of fighting (%d%%)%s%s'):format(x.lowHP, x.under30 or 0, pct(x.under30 or 0, fs),
          x.hasMana and (('; lowest mana %d%%, under 20%% mana for %ds'):format(x.lowMana or 0, x.underMana20 or 0)) or '',
          (x.underEnd20 or 0) > 0 and ('; under 20% endurance for ' .. x.underEnd20 .. 's') or ''))
      end
      if x.divine and #x.divine > 0 then
        local dl = {}
        for _, tt in ipairs(x.divine) do dl[#dl + 1] = hms(tt) end
        A(('   Saved by the gods (a divine heal) %dx: %s'):format(#x.divine, table.concat(dl, ', ')))
      end
      if #x.deaths > 0 then
        local dl = {}
        for _, dd in ipairs(x.deaths) do dl[#dl + 1] = hms(dd.t) .. (dd.killer and (' by ' .. dd.killer) or '') end
        A('   Died ' .. #x.deaths .. 'x: ' .. table.concat(dl, ', '))
      end
    end
  end

  end
  if want('mobs') then
  -- each mob
  A(''); A('== MOB ENCOUNTERS (most damage to your side first): what each mob did, and what your toons did about it')
  local mobs = {}
  for _, m in pairs(self.mobs) do
    local corpse = m.name:find('`s corpse', 1, true) or m.name:find("'s corpse", 1, true)
    if not corpse and (m.fought > 0 or m.taken > 0 or m.castN > 0 or next(m.specials)) then mobs[#mobs + 1] = m end
  end
  table.sort(mobs, function(a, b) if a.taken == b.taken then return a.castN > b.castN end return a.taken > b.taken end)
  for i, m in ipairs(mobs) do
    if i > 60 then A(('... and %d more mobs'):format(#mobs - 60)); break end
    A('')
    local ttk = ''
    if #m.ttk > 0 then local s = 0; for _, v in ipairs(m.ttk) do s = s + v end; ttk = ', average kill ' .. clock(s / #m.ttk) end
    A(('%s%s   fought %d, killed %d, %s engaged%s, your damage to it %s'):format(m.name, m.boss and '  [BOSS/named]' or '', m.fought, m.kills, clock(m.secs), ttk, commas(m.dealt)))
    if m.taken > 0 then
      A(('   Its damage to your side: %s in %d hits (biggest %s)'):format(commas(m.taken), m.hits, commas(m.max)))
      local abs = sortedBy(m.ab, 'total')
      for k = 1, math.min(10, #abs) do
        local a = abs[k]
        A(('     %-32s %12s  %3d%%  %5d hits  max %8s'):format(a.name:sub(1, 32), commas(a.total), pct(a.total, m.taken), a.hits, commas(a.max)))
      end
      local vs = sortedBy(m.victims, 'total')
      local vp = {}
      for k = 1, math.min(6, #vs) do vp[#vp + 1] = ('%s %s (%d hits, max %s)'):format(vs[k].name, commas(vs[k].total), vs[k].hits, commas(vs[k].max)) end
      if #vp > 0 then A('   Hit: ' .. table.concat(vp, ', ')) end
    end
    if m.castN > 0 then
      A(('   Cast %d spell%s, interrupted %d time%s:'):format(m.castN, m.castN == 1 and '' or 's', m.interrupted, m.interrupted == 1 and '' or 's'))
      local cs = sortedBy(m.casts, 'n')
      for k = 1, math.min(12, #cs) do
        local c = cs[k]
        local hit = m.ab[c.name]
        local tl = {}
        for q = 1, math.min(6, #c.times) do tl[#tl + 1] = hms(c.times[q]) end
        A(('     %-32s cast %3d%s, interrupted %3d%s   at %s%s'):format(c.name:sub(1, 32), c.n, (c.seen and c.seen > 0) and (' (' .. c.seen .. ' seen on extended target)') or '', c.interrupted,
          hit and (', did ' .. commas(hit.total) .. ' damage') or ', no damage line seen (a debuff, heal or buff?)', table.concat(tl, ' '), #c.times > 6 and ' ...' or ''))
      end
      if m.interrupted == 0 and m.castN >= 3 then A('   -> nobody interrupted or stunned any of its casts') end
    end
    local sp = {}
    for what, n in pairs(m.specials) do sp[#sp + 1] = what .. ' x' .. n end
    if #sp > 0 then A('   Special: ' .. table.concat(sp, ', ')) end
    if m.speechN > 0 then
      local list = {}
      for _, s in pairs(m.speech) do list[#list + 1] = s end
      table.sort(list, function(a, b) return (a.first or 0) < (b.first or 0) end)
      for _, s in ipairs(list) do A(('   Said (%dx) %s'):format(s.n, s.text)) end
    end
    if #m.killedToons > 0 then A('   Killed: ' .. table.concat(m.killedToons, ', ')) end
  end

  end
  if want('deaths') then
  -- deaths
  A(''); A(('== DEATHS (%d): the 20 seconds before each one'):format(#self.deaths))
  for _, d in ipairs(self.deaths) do
    A('')
    A(('%s died at %s%s'):format(d.toon, hms(d.t), d.killer and (', killed by ' .. d.killer) or ''))
    for _, l in ipairs(d.summary or {}) do A('   ' .. l) end
    if #d.lines > 0 then A('   The last lines:') end
    for _, l in ipairs(d.lines) do A('     ' .. l) end
  end

  end
  if want('fights') then
  -- fights
  A(''); A(('== FIGHTS (%d, oldest first): start, length, mobs, group dps, damage taken, top dps'):format(#self.fights))
  for _, f in ipairs(self.fights) do
    A(('%s %6s  %-34s %3d mob%s  group %8s dps  taken %10s%s%s%s   %s'):format(hms(f.startT), clock(f.dur), f.name:sub(1, 34), f.mobs, f.mobs == 1 and ' ' or 's',
      commas(f.group / math.max(1, f.dur)), commas(f.taken), f.burn and '  BURN' or '', #f.bosses > 0 and ('  boss: ' .. table.concat(f.bosses, ', ')) or '',
      #f.deaths > 0 and ('  DIED: ' .. table.concat(f.deaths, ', ')) or '', table.concat(f.top, ', ')))
  end
  if #self.burns > 0 then
    A('')
    A('Burns:')
    for _, b in ipairs(self.burns) do A(('   %s  %s  (%s)'):format(hms(b.t), tostring(b.fight), tostring(b.why or ''))) end
  end

  end
  if want('problems') then
  -- problems and ini check
  local probs = sortedBy(self.problems, 'n')
  A(''); A(('== PROBLEMS (red text in the MQ windows, %d kinds, most frequent first)'):format(#probs))
  for i = 1, math.min(50, #probs) do local p = probs[i]; A(('%6dx  %-12s %s'):format(p.n, tostring(p.toon), p.text)) end
  local inis = sortedBy(self.ini, 'n')
  A(''); A(('== INI CHECK FINDINGS (%d, with how many fights each was found in)'):format(#inis))
  for i = 1, math.min(60, #inis) do
    local x = inis[i]
    A(('%4dx  %-12s [%s] %s'):format(x.n, tostring(x.toon), tostring(x.severity), tostring(x.title)))
    if x.why then A('          ' .. tostring(x.why)) end
    if x.suggest then A('          Suggestion: ' .. tostring(x.suggest)) end
    if x.line then A('          ' .. tostring(x.line)) end
  end

  end
  if want('coverage') then
  -- what the parser did not understand
  A(''); A('== PARSER COVERAGE')
  local ty = {}
  for k, v in pairs(self.byType) do ty[#ty + 1] = k .. ' ' .. commas(v) end
  table.sort(ty)
  A('Understood, by kind: ' .. table.concat(ty, ', '))
  local function dumpList(title, tab)
    local list = sortedBy(tab, 'n')
    A('')
    A(('%s (%d kinds; numbers shown as #)'):format(title, #list))
    for i = 1, math.min(80, #list) do local x = list[i]; A(('%6dx  %s'):format(x.n, x.example)) end
  end
  dumpList('Lines that look like damage but were NOT understood', self.unparsedCombat)
  dumpList('Other lines during fights that were not understood (emotes, mechanics, messages)', self.unparsedOther)
  end
  for _, l in ipairs(extra.lines or {}) do A(l) end
  if self.err then A(''); A('(session recorder problem: ' .. self.err .. ')') end
  A('')
  return table.concat(out, '\n')
end

-- lua\dpsbotwatcher\Dumps\<name>.txt
function Sess:write(luaDir, name, extra)
  local sep = package.config:sub(1, 1)
  local base = (luaDir or '.'):gsub('[/\\]+$', '')
  local dir = base .. sep .. 'DPS and Bot watcher' .. sep .. Sess.FOLDER
  local okLfs, lfs = pcall(require, 'lfs')
  if okLfs and type(lfs) == 'table' and lfs.attributes then
    local parent = dir:match('^(.*)[/\\][^/\\]+$')
    if parent and lfs.attributes(parent, 'mode') ~= 'directory' then pcall(lfs.mkdir, parent) end
    if lfs.attributes(dir, 'mode') ~= 'directory' then pcall(lfs.mkdir, dir) end
  else
    local probe = io.open(dir .. sep .. '.probe', 'w')
    if probe then probe:close(); os.remove(dir .. sep .. '.probe')
    elseif sep == '\\' then os.execute(('mkdir "%s" >nul 2>nul'):format(dir)) else os.execute(('mkdir -p "%s"'):format(dir)) end
  end
  local path = dir .. sep .. name
  local fh, err = io.open(path, 'w')
  if not fh then return nil, tostring(err) end
  local ok, text = pcall(self.text, self, extra)
  if not ok then fh:write('Could not build the session dump: ' .. tostring(text) .. '\n'); fh:close(); return nil, tostring(text) end
  fh:write(text)
  fh:close()
  return path
end

return Sess
