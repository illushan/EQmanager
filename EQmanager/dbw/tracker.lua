-- tracker.lua : keeps score. Groups damage events into fights (all the mobs of one combat) and totals damage per player
-- (pets under their owner). Damage it cannot put to an owner goes into one "Unknown" row; you can assign it to a toon.
-- It also keeps burn segments: 30-second slices from the moment a burn starts, up to 3 minutes.
-- Nothing in here touches the game or the screen.
local T = {}
T.__index = T

T.UNKNOWN = 'Unknown'                         -- the row for damage with no known owner
T.UNNAMED = '(spell damage, no caster named)'  -- the unknown source for "a mob was hit by non-melee for X points of damage."
T.BURN_SEG, T.BURN_SEGS = 30, 6               -- burn slices: 30 seconds each, 6 of them = 3 minutes
T.UNNAMED_MOB = '(a spell, no caster named)'  -- a mob's spell that hit one of you without naming the mob

-- what each player row is: 'group' (your group, assigned sources too), 'unknown', 'raid' (raid, not group), 'other' (anyone else)
function T.new(cfg, resolver, wallFn, raidFn)
  local self = setmetatable({}, T)
  self.cfg, self.resolver = cfg, resolver
  self.wall = wallFn or os.time
  self.raidFn = raidFn                          -- returns the raid's names as a set (empty when not in a raid)
  self.raid, self.raidAt = {}, -100
  self.cur, self.history, self.seq = nil, {}, 0
  self.lastHit, self.pendingCrit = {}, {}       -- crit announcements can arrive just before or just after the hit they belong to
  self.latestT, self.latestWall = nil, 0
  self.confirmedPC = {}                         -- names the game once showed as players outside the group: best guess for unknowns
  self.petOwner = {}                            -- pet name -> owner, learned while the pet was up (or from its owner's chat)
  self.casts = {}                               -- player -> { t, spell } of the last "X begins to cast a spell" line (for guesses)
  self.hitsOn = {}                              -- mob -> { t, victim }: the last time it hit one of you (damage shields answer those hits)
  self.bossCache = {}                           -- mob name -> true/false: is it a boss (a named mob)?
  self:clearMissed()
  return self
end

-- seen but NOT counted at all (/dbw check): damage by people outside the group and raid, and lines no pattern understood
function T:clearMissed() self.missed = { scope = {}, unread = 0, samples = {} } end
function T:unread(body)
  local m = self.missed
  m.unread = m.unread + 1
  local b = body:sub(1, 150)
  for _, x in ipairs(m.samples) do if x == b then return end end
  m.samples[#m.samples + 1] = b
  if #m.samples > 5 then table.remove(m.samples, 1) end
end

local function duration(f) return math.max(1, (f.endT or f.startT) - f.startT + 1) end
T.duration = duration

function T:raidSet(clock)
  if not self.raidFn then return self.raid end
  if clock - self.raidAt >= 4 then self.raidAt = clock; self.raid = self.raidFn() or {} end
  return self.raid
end
function T:inRaid() return next(self:raidSet(os.clock())) ~= nil end

local function newRec(t, name)
  return { name = name, startT = t, endT = t, total = 0, players = {}, order = {}, unknowns = {}, unknownOrder = {} }
end

function T:ensureFight(t, wall)
  if not self.cur then
    self.seq = self.seq + 1
    local f = newRec(t, nil)
    f.id, f.lastWall, f.targets, f.mobs, f.mobCount, f.lastMob, f.burn = self.seq, wall, {}, {}, 0, nil, nil
    f.mobList = {}                              -- every mob record of the fight, in order (two mobs of one name are two records)
    f.incoming = { total = 0, hits = 0, max = 0, byMob = {}, order = {}, rb = { t = {}, v = {} } }   -- the mobs' damage to you
    self.cur = f
  end
  return self.cur
end

function T:closeFight()
  local f = self.cur
  if not f then return end
  self.cur = nil
  local best, bd = nil, -1
  for n, d in pairs(f.targets) do if d > bd then best, bd = n, d end end
  f.name = (f.mobCount > 1) and ('%d mobs (%s...)'):format(f.mobCount, best or '?') or (best or 'Fight')
  table.insert(self.history, 1, f)
  self.pendingCrit = {}
  if self.onClose then pcall(self.onClose, f) end
  while #self.history > (self.cfg.fightsKept or 10) do table.remove(self.history) end
end

-- called every loop: the fight ends after idleSeconds without damage (a kill does not end it), and burns are looked for
function T:tick(wall)
  local f = self.cur
  if not f then return end
  if wall - f.lastWall >= self.cfg.idleSeconds then self:closeFight(); return end
  if self.cfg.autoBurn and not f.burn then self:detectBurn(f, wall) end
end

function T:reset() self.cur = nil; self.history = {}; self.lastHit = {}; self.pendingCrit = {}; self:clearMissed() end

-- one hit into a record (the fight or one mob): the record's total and the player's row, with the last 32 seconds for live numbers
local function addTo(rec, key, info, amt, t, crit, label)
  local p = rec.players[key]
  if not p then
    p = { name = key, class = info.class, cat = info.cat, total = 0, hits = 0, crits = 0, max = 0, firstT = nil, lastT = nil, rb = { t = {}, v = {} }, ab = {} }
    rec.players[key] = p
    rec.order[#rec.order + 1] = key
  end
  -- the "Fight detail" window: the same numbers per ability
  local a
  if label then
    p.ab = p.ab or {}
    a = p.ab[label]
    if not a then a = { name = label, total = 0, hits = 0, crits = 0, max = 0 }; p.ab[label] = a end
    a.total, a.hits = a.total + amt, a.hits + 1
    if crit then a.crits = a.crits + 1 end
    if amt > a.max then a.max = amt end
  end
  if info.class and not p.class then p.class = info.class end
  if info.cat == 'group' then p.cat = 'group' end
  p.total, p.hits = p.total + amt, p.hits + 1
  if crit then p.crits = p.crits + 1 end
  if amt > p.max then p.max = amt end
  if not p.firstT or t < p.firstT then p.firstT = t end
  if not p.lastT or t > p.lastT then p.lastT = t end
  rec.total = rec.total + amt
  if t > rec.endT then rec.endT = t end
  local rb, slot = p.rb, t % 32 + 1
  if rb.t[slot] == t then rb.v[slot] = rb.v[slot] + amt else rb.t[slot] = t; rb.v[slot] = amt end
  return p, a
end

-- the unknown source inside a record: how much, how many hits, and the best guess about it
local function addUnknown(rec, src, amt, t, ev, votes)
  local u = rec.unknowns[src.key]
  if not u then
    u = { key = src.key, total = 0, hits = 0, guess = src.guess, firstT = t, lastT = t, rb = { t = {}, v = {} },
          samples = {}, targets = {}, abilities = {}, votes = {}, voted = 0, ds = {}, dsHits = {}, amounts = {} }
    rec.unknowns[src.key] = u
    rec.unknownOrder[#rec.unknownOrder + 1] = src.key
  end
  u.total, u.hits, u.lastT, u.guess = u.total + amt, u.hits + 1, t, src.guess
  -- what the script saw: the last few lines, the mobs it hit, and how
  if ev then
    local smp = u.samples
    smp[#smp + 1] = { t = t, text = (ev.raw or ('%s hit %s for %d (%s)'):format(tostring(ev.src), tostring(ev.tgt), amt, tostring(ev.ability))):sub(1, 140) }
    if #smp > 3 then table.remove(smp, 1) end
    u.targets[ev.tgt] = (u.targets[ev.tgt] or 0) + 1
    local ab = ev.ability or 'Melee'
    u.abilities[ab] = (u.abilities[ab] or 0) + 1
    u.amounts[amt] = (u.amounts[amt] or 0) + 1                 -- a damage shield hits for the same amount every time
    if ev.dsVictim then
      u.ds[ev.dsVictim] = (u.ds[ev.dsVictim] or 0) + 1
      if #u.dsHits < 400 then u.dsHits[#u.dsHits + 1] = { t = t, amt = amt, tgt = ev.tgt, victim = ev.dsVictim } end
    end
  end
  -- clues for the best guess: whose spell casts lined up with these hits
  if votes and #votes > 0 then
    u.voted = u.voted + 1
    for _, name in ipairs(votes) do u.votes[name] = (u.votes[name] or 0) + 1 / #votes end
  end
  -- its own last 32 seconds, so its live numbers can move to a toon later
  local slot = t % 32 + 1
  if u.rb.t[slot] == t then u.rb.v[slot] = u.rb.v[slot] + amt else u.rb.t[slot] = t; u.rb.v[slot] = amt end
end

-- who gets this damage. Returns key (row), info { cat, class }, and for unknowns the source { key, guess }.
--   guess: 'outside' = the Lua's best guess is someone outside the group (the game once showed this name as a player outside it)
--          'pet'     = a pet or merc whose owner the game could not tell
--          'maybe'   = a name the game could not find (a pet that is gone, or a player out of range)
--          'spell'   = spell damage with no caster named
function T:owner(ev)
  local assign = self.cfg.assign or {}
  if ev.src == '?' then
    -- in the same second (or the next) the mob hit one of you: that is how a damage shield shows up
    local h = self.hitsOn[ev.tgt]
    if h and ev.t - h.t >= 0 and ev.t - h.t <= 1 then ev.dsVictim = h.victim end
    if ev.dsVictim and self.cfg.dsAuto then return ev.dsVictim, { cat = 'group' } end
    local to = assign[T.UNNAMED]
    if to then return to, { cat = 'group' } end
    return T.UNKNOWN, { cat = 'unknown' }, { key = T.UNNAMED, guess = 'spell' }
  end
  local r = self.resolver
  local a = r:classify(ev.src)
  if a.kind == 'npc' then return nil end
  local to = assign[a.name] or assign[a.owner]
  if to then return to, { cat = 'group' } end
  if a.me then return a.owner, { cat = 'group', class = a.class } end
  r:refreshGroup()
  if r.group[a.owner] then return a.owner, { cat = 'group', class = a.class } end
  -- a pet the game cannot find any more, but whose owner was seen earlier (its owner's pet while it was up, or in chat)
  local po = (a.kind ~= 'pc' or not a.class) and self.petOwner[a.name]
  if po then
    if r.group[po] or po == r:meName() then return po, { cat = 'group' } end
    if self:raidSet(os.clock())[po] then return po, { cat = 'raid' } end
    return po, { cat = 'other' }
  end
  if a.orphan then return T.UNKNOWN, { cat = 'unknown' }, { key = a.name, guess = 'pet' } end
  if self:raidSet(os.clock())[a.owner] then return a.owner, { cat = 'raid', class = a.class } end
  if a.kind == 'pc' and a.class then                -- the game says: a player, outside the group and raid
    self.confirmedPC[a.name] = true
    return a.owner, { cat = 'other', class = a.class }
  end
  if a.kind == 'pc' and self.cfg.scope == 'all' then return a.owner, { cat = 'other' } end   -- "Everyone": a name is a person
  if a.kind == 'pc' then                            -- the game could not find this name: a gone pet, or someone out of range
    return T.UNKNOWN, { cat = 'unknown' }, { key = a.name, guess = self.confirmedPC[a.name] and 'outside' or 'maybe' }
  end
  return a.owner, { cat = 'other', class = a.class } -- a pet or merc of someone outside the group
end

function T:addDamage(ev, wall, key, info, src)
  local amt, t = ev.amount, ev.t
  -- only your side starts or keeps a fight: your group, the raid when you are in one, or everyone with "Everyone" chosen.
  -- Unknown damage and outsiders are added to a running fight but never start one (other people fighting nearby).
  local everyone = self.cfg.scope == 'all'
  local starts = info.cat == 'group' or info.cat == 'raid' or (everyone and info.cat == 'other')
  if not self.cur and not starts then
    if info.cat == 'other' then self.missed.scope[key] = (self.missed.scope[key] or 0) + amt end
    return
  end
  if info.cat == 'other' and not everyone then self.missed.scope[key] = (self.missed.scope[key] or 0) + amt; return end
  local f = self:ensureFight(t, wall)
  local crit = ev.tags and ev.tags.crit
  local label = ev.label or ev.ability or 'Melee'
  local p, pa = addTo(f, key, info, amt, t, crit, label)
  -- the timeline (for EQmanager's fight details): the group's damage each second, each toon's each 5 seconds
  do
    local sec = math.max(0, t - f.startT)
    f.tl = f.tl or {}
    f.tl[sec + 1] = (f.tl[sec + 1] or 0) + amt
    if p then p.tl5 = p.tl5 or {}; local b = math.floor(sec / 5) + 1; p.tl5[b] = (p.tl5[b] or 0) + amt end
  end
  local votes = (src and src.guess == 'spell') and self:castVotes(t) or nil
  if src then addUnknown(f, src, amt, t, ev, votes) end
  local m = f.mobs[ev.tgt]
  if not m or m.dead then
    m = newRec(t, ev.tgt); m.dead = false; m.boss = self:isBoss(ev.tgt)
    f.mobs[ev.tgt] = m
    f.mobList[#f.mobList + 1] = m
    f.mobCount = f.mobCount + 1
  end
  local mp, ma = addTo(m, key, info, amt, t, crit, label)
  if src then addUnknown(m, src, amt, t, ev, votes) end
  f.lastMob = m
  if starts then f.lastWall = wall end
  f.targets[ev.tgt] = (f.targets[ev.tgt] or 0) + amt
  -- burn slices
  local b = f.burn
  if b and t >= b.startT and t < b.startT + T.BURN_SEG * T.BURN_SEGS then
    local k = math.floor((t - b.startT) / T.BURN_SEG) + 1
    local seg = b.segs[k]
    if not seg then seg = { players = {}, total = 0 }; b.segs[k] = seg end
    seg.players[key] = (seg.players[key] or 0) + amt
    if info.cat == 'group' or info.cat == 'unknown' then seg.total = seg.total + amt end
    if src then seg.unk = seg.unk or {}; seg.unk[src.key] = (seg.unk[src.key] or 0) + amt end
  end
  if not self.latestT or t >= self.latestT then self.latestT, self.latestWall = t, wall end
  self.lastHit[key] = { amount = amt, t = t, player = p, mobPlayer = mp, ab = pa, mobAb = ma }
  -- also under the name in the log line, so a crit note of an Unknown source ("Kabober scores a critical hit!") finds its hit
  if ev.src and ev.src ~= '?' and ev.src ~= key then self.lastHit[ev.src] = self.lastHit[key] end
  return p, mp
end

function T:feed(ev, wall)
  wall = wall or self.wall()
  local ty = ev.type
  if ty == 'dmg' then
    local tgt = self.resolver:classify(ev.tgt)                 -- never count hits on players or pets
    -- a monster hitting one of you: a damage shield answers that hit at once, so this is what "no caster named" damage is matched with
    if ev.src ~= '?' and (tgt.me or tgt.kind == 'pc') then
      local a = self.resolver:classify(ev.src)
      if a.kind == 'npc' then
        local r = self.resolver
        r:refreshGroup()
        local victim = tgt.me and r:meName() or tgt.owner
        if tgt.me or r.group[victim] then self.hitsOn[ev.src] = { t = ev.t, victim = victim } end
      end
    end
    -- a monster's damage to one of you: the "Mobs" bar and the mob part of the fight detail (never counted as your damage)
    if tgt.me or tgt.kind == 'pc' then
      local r = self.resolver
      r:refreshGroup()
      local victim = tgt.me and r:meName() or tgt.owner
      if tgt.me or r.group[victim] then
        local mobName
        if ev.src == '?' then mobName = T.UNNAMED_MOB
        else local a = r:classify(ev.src); if a.kind == 'npc' then mobName = ev.src end end
        if mobName then self:addIncoming(ev, mobName, victim, wall) end
        return
      end
    elseif (tgt.kind == 'pet' or tgt.kind == 'merc') and ev.src ~= '?' then
      -- a mob hitting the pet or merc of one of you: counted with the mobs' damage, as "<owner>'s pet"
      local r = self.resolver
      r:refreshGroup()
      if r.group[tgt.owner] then
        local a = r:classify(ev.src)
        if a.kind == 'npc' then self:addIncoming(ev, ev.src, tgt.owner .. "'s " .. tgt.kind, wall) end
        return
      end
    end
    if tgt.kind ~= 'npc' and tgt.kind ~= 'pc' then return end
    if tgt.kind == 'pc' and not (ev.tgt:find(' ', 1, true) or ev.tgt:lower():match('^an? ')) then
      -- a one-word name: a player or a pet is skipped, a monster (a named like "Vox") is counted
      if tgt.me then return end
      local sp = self.resolver.api.spawn and self.resolver.api.spawn(ev.tgt)
      if sp and (sp.type or ''):lower() ~= 'npc' then return end
    end
    local key, info, src = self:owner(ev)
    if not key then return end                                -- a monster hitting something
    -- the helpers' cross-check (by the owner, even when pets get rows of their own): a hit a helper already reported is not counted twice
    local ownerKey = key
    if self.skip and self.skip(ownerKey, ev) then return end
    if not self.cfg.mergePets and info.cat ~= 'unknown' and ev.src ~= '?' then
      local a = self.resolver:classify(ev.src)
      if a.kind ~= 'pc' then key = a.name end
    end
    -- the ability's name in the detail window: a pet's hits say so, an unknown source's say whose they are
    if ev.src == '?' then ev.label = (ev.dsVictim and self.cfg.dsAuto) and 'Damage Shield' or 'Spell, no caster named'
    elseif src then ev.label = src.key .. ': ' .. (ev.ability or 'Melee')
    else
      local a = self.resolver:classify(ev.src)
      if a.kind ~= 'pc' and a.name ~= key then ev.label = 'Pet: ' .. (ev.ability or 'Melee') end
    end
    local p, mp = self:addDamage(ev, wall, key, info, src)
    if not p then return end
    if self.onCounted then self.onCounted(ownerKey, ev, src) end
    local pk = key .. ':' .. ev.amount
    local pt = self.pendingCrit[pk]
    if pt and ev.t - pt <= 2 and not (ev.tags and ev.tags.crit) then
      p.crits = p.crits + 1; mp.crits = mp.crits + 1; self.pendingCrit[pk] = nil
      local lh = self.lastHit[key]
      if lh.ab then lh.ab.crits = lh.ab.crits + 1 end
      if lh.mobAb then lh.mobAb.crits = lh.mobAb.crits + 1 end
    end
  elseif ty == 'critnote' then
    local actor = self.resolver:classify(ev.src)
    local lh = self.lastHit[actor.owner]
    if not (lh and lh.amount == ev.amount) then lh = self.lastHit[ev.src] or lh end
    if lh and lh.amount == ev.amount and ev.t - lh.t <= 2 then
      lh.player.crits = lh.player.crits + 1; lh.mobPlayer.crits = lh.mobPlayer.crits + 1
      if lh.ab then lh.ab.crits = lh.ab.crits + 1 end
      if lh.mobAb then lh.mobAb.crits = lh.mobAb.crits + 1 end
    else
      local pc = self.pendingCrit
      pc[actor.owner .. ':' .. ev.amount] = ev.t
      -- crit notes of people outside the group never find their hit: keep only the last few seconds of them
      self.pendingCount = (self.pendingCount or 0) + 1
      if self.pendingCount > 200 then
        self.pendingCount = 0
        for k, t in pairs(pc) do if ev.t - t > 5 then pc[k] = nil else self.pendingCount = self.pendingCount + 1 end end
      end
    end
  elseif ty == 'slain' then
    local m = self.cur and self.cur.mobs[ev.tgt]
    if m then m.dead, m.deadT = true, ev.t end
  elseif ty == 'heal' then
    self:addHeal(ev)
  elseif ty == 'interrupt' or ty == 'fizzle' then
    local name, mine = self:who(ev.src)
    if not name or not mine then return end
    if ty == 'fizzle' then self:addFizzle(name, ev.t, false); return end
    -- your own: its cause can be told here; another toon's: only its helper can tell (else it stays "cause unknown")
    self:addInterrupt(name, ev.t, (name == self.resolver:meName()) and self:causeNow(ev.t) or nil, false)
  elseif ty == 'stunned' then
    if ev.src == 'You' then self.stunnedAt = ev.t end
  elseif ty == 'ocast' then
    -- since 2026-11-30 the parser also reads the mobs' casts (names of several words): those are for the session's
    -- encounter report only, never a player's cast (they would show as rows in the fight detail and in the guesses)
    local a = self.resolver:classify(ev.src)
    if a.kind ~= 'pc' then return end
    self.casts[ev.src] = { t = ev.t, spell = ev.ability }
    if ev.ability then self:addCast(ev.src, ev.ability, false) end
  elseif ty == 'cast' then
    self.casts[self.resolver:meName()] = { t = ev.t, spell = ev.ability }
    if ev.ability then self:addCast(self.resolver:meName(), ev.ability, false) end
  end
end

-- move what an unknown source did in the current fight (and the last one shown) onto a toon's row
function T:moveUnknown(srcKey, toon, cat)
  local function move(rec)
    local u = rec and rec.unknowns[srcKey]
    if not u then return end
    local unk = rec.players[T.UNKNOWN]
    if unk then unk.total = unk.total - u.total; unk.hits = math.max(0, unk.hits - u.hits) end
    local p = rec.players[toon]
    if not p then
      p = { name = toon, cat = cat or 'group', total = 0, hits = 0, crits = 0, max = 0, firstT = u.firstT, lastT = u.lastT, rb = { t = {}, v = {} } }
      rec.players[toon] = p; rec.order[#rec.order + 1] = toon
    end
    if (cat or 'group') == 'group' then p.cat = 'group' end
    p.total, p.hits = p.total + u.total, p.hits + u.hits
    -- its live numbers move too
    if unk and u.rb then
      p.rb = p.rb or { t = {}, v = {} }
      for slot = 1, 32 do
        local tt, v = u.rb.t[slot], u.rb.v[slot]
        if tt and v and unk.rb.t[slot] == tt then
          unk.rb.v[slot] = math.max(0, unk.rb.v[slot] - v)
          if p.rb.t[slot] == tt then p.rb.v[slot] = p.rb.v[slot] + v else p.rb.t[slot] = tt; p.rb.v[slot] = v end
        end
      end
    end
    -- its abilities ("Kabober: Melee") move with it
    p.ab = p.ab or {}
    if unk and unk.ab then
      local prefix = srcKey .. ': '
      local moved = {}
      for name, a in pairs(unk.ab) do
        if name:sub(1, #prefix) == prefix or (srcKey == T.UNNAMED and name == 'Spell, no caster named') then moved[#moved + 1] = name end
      end
      for _, name in ipairs(moved) do
        local a = unk.ab[name]; unk.ab[name] = nil
        local nn = (srcKey == T.UNNAMED) and name or ('Pet ' .. name)
        local b = p.ab[nn]
        if b then b.total, b.hits, b.crits, b.max = b.total + a.total, b.hits + a.hits, b.crits + a.crits, math.max(b.max, a.max)
        else a.name = nn; p.ab[nn] = a end
      end
    end
    if u.firstT < (p.firstT or u.firstT) then p.firstT = u.firstT end
    if u.lastT > (p.lastT or u.lastT) then p.lastT = u.lastT end
    rec.unknowns[srcKey] = nil
    for i, k in ipairs(rec.unknownOrder) do if k == srcKey then table.remove(rec.unknownOrder, i); break end end
  end
  for _, f in ipairs({ self.cur, self.history[1] }) do
    if f then
      move(f); for _, m in pairs(f.mobs) do move(m) end
      -- the fire bars: that source's part of Unknown moves too
      if f.burn then
        for _, seg in pairs(f.burn.segs) do
          local a = seg.unk and seg.unk[srcKey]
          if a and a > 0 then
            seg.unk[srcKey] = nil
            seg.players[T.UNKNOWN] = math.max(0, (seg.players[T.UNKNOWN] or 0) - a)
            seg.players[toon] = (seg.players[toon] or 0) + a
          end
        end
      end
    end
  end
end

-- you pressed a toon's button beside an unknown source: from now on that source is that toon's, and what it already did in
-- this fight (and the last one shown) moves onto that toon's row. The choice is kept in the settings.
function T:assign(srcKey, toon)
  self.cfg.assign = self.cfg.assign or {}
  self.cfg.assign[srcKey] = toon
  self:moveUnknown(srcKey, toon, 'group')
end

-- the owner of a pet was found (the game showed it while the pet was up, or its owner's chat): remember it, and move what
-- that pet already did out of Unknown. Returns true when it was new.
function T:learnPet(pet, owner)
  if not pet or pet == '' or not owner or owner == '' or self.petOwner[pet] == owner then return false end
  self.petOwner[pet] = owner
  -- kept in the settings too, for next time: then it is only a guess (pet names come back, but not always for the same owner)
  local kp = self.cfg.knownPets
  if type(kp) == 'table' and kp[pet] ~= owner then
    local n = 0; for _ in pairs(kp) do n = n + 1 end
    if n >= 300 then for k in pairs(kp) do kp[k] = nil; break end end
    kp[pet] = owner; self.petsChanged = true
  end
  self.resolver.cache[pet] = nil
  local r = self.resolver
  r:refreshGroup()
  local cat = (r.group[owner] or owner == r:meName()) and 'group' or (self:raidSet(os.clock())[owner] and 'raid' or 'other')
  if cat ~= 'other' or self.cfg.scope == 'all' then self:moveUnknown(pet, owner, cat) end
  return true
end

-- one hit counted under Unknown turned out to be a toon's (its helper reported the same hit): move just that hit
function T:moveHit(srcKey, toon, amt, t, tgt, label)
  local function mv(rec)
    if not rec then return end
    local unk = rec.players[T.UNKNOWN]
    if not unk or unk.total < amt then return end
    unk.total, unk.hits = unk.total - amt, math.max(0, unk.hits - 1)
    local u = srcKey and rec.unknowns[srcKey]
    if u then
      u.total, u.hits = u.total - amt, u.hits - 1
      local us = t % 32 + 1
      if u.rb and u.rb.t[us] == t then u.rb.v[us] = math.max(0, u.rb.v[us] - amt) end
      if u.hits <= 0 or u.total <= 0 then
        rec.unknowns[srcKey] = nil
        for i, k in ipairs(rec.unknownOrder) do if k == srcKey then table.remove(rec.unknownOrder, i); break end end
      end
    end
    -- the Unknown ability line it was in
    if unk.ab and srcKey then
      local want = (srcKey == T.UNNAMED) and 'Spell, no caster named' or nil
      local prefix = srcKey .. ': '
      for name, ab in pairs(unk.ab) do
        if (want and name == want) or (not want and name:sub(1, #prefix) == prefix) then
          if ab.total >= amt then
            ab.total, ab.hits = ab.total - amt, math.max(0, ab.hits - 1)
            if ab.hits == 0 then unk.ab[name] = nil end
            break
          end
        end
      end
    end
    local p = rec.players[toon]
    if not p then
      p = { name = toon, cat = 'group', total = 0, hits = 0, crits = 0, max = 0, firstT = t, lastT = t, rb = { t = {}, v = {} }, ab = {} }
      rec.players[toon] = p; rec.order[#rec.order + 1] = toon
    end
    -- the live numbers: that second's amount moves from Unknown to the toon
    local slot = t % 32 + 1
    if unk.rb.t[slot] == t and unk.rb.v[slot] >= amt then
      unk.rb.v[slot] = unk.rb.v[slot] - amt
      if p.rb.t[slot] == t then p.rb.v[slot] = p.rb.v[slot] + amt else p.rb.t[slot] = t; p.rb.v[slot] = amt end
    end
    p.cat = 'group'
    p.total, p.hits = p.total + amt, p.hits + 1
    if amt > p.max then p.max = amt end
    if not p.firstT or t < p.firstT then p.firstT = t end
    if not p.lastT or t > p.lastT then p.lastT = t end
    p.ab = p.ab or {}
    local lab = label or 'Melee'
    local a = p.ab[lab]
    if not a then a = { name = lab, total = 0, hits = 0, crits = 0, max = 0 }; p.ab[lab] = a end
    a.total, a.hits = a.total + amt, a.hits + 1
    if amt > a.max then a.max = amt end
  end
  local f = self.cur or self.history[1]
  if not f then return end
  mv(f)
  if tgt and f.mobs[tgt] then mv(f.mobs[tgt]) end
  local b = f.burn
  if b and t >= b.startT and t < b.startT + T.BURN_SEG * T.BURN_SEGS then
    local seg = b.segs[math.floor((t - b.startT) / T.BURN_SEG) + 1]
    if seg and (seg.players[T.UNKNOWN] or 0) >= amt then
      seg.players[T.UNKNOWN] = seg.players[T.UNKNOWN] - amt
      seg.players[toon] = (seg.players[toon] or 0) + amt
      if srcKey and seg.unk and seg.unk[srcKey] then seg.unk[srcKey] = math.max(0, seg.unk[srcKey] - amt) end
    end
  end
end

-- you confirmed it is a damage shield: the matched hits move to that toon as "Damage Shield", and from now on such hits count for
-- whoever the mob just hit (cfg.dsAuto). Returns how many hits moved.
function T:confirmDS(u)
  self.cfg.dsAuto = true
  local n = 0
  for _, h in ipairs(u and u.dsHits or {}) do self:moveHit(T.UNNAMED, h.victim, h.amt, h.t, h.tgt, 'Damage Shield'); n = n + 1 end
  if u then u.dsHits = {} end
  return n
end

-- ---- healing, interrupts and fizzles ------------------------------------------------------------------------------------------
-- who a name in the log is: you, a toon of your group (a pet counts for its owner), or nobody of yours. Returns name, isYours, isPet
function T:who(src)
  local r = self.resolver
  local a = r:classify(src)
  if a.kind == 'npc' then return nil end
  local name = a.me and r:meName() or a.owner
  r:refreshGroup()
  return name, (a.me or r.group[name] or name == r:meName()) and true or false, a.kind ~= 'pc'
end

-- a heal by one of you during a fight: per healer its total, heals, biggest, each spell and who it healed
function T:addHeal(ev)
  local f = self.cur
  if not f then return end                      -- heals outside a fight (buffs ticking) are not counted
  local name, mine, isPet = self:who(ev.src)
  if not name or (not mine and self.cfg.scope ~= 'all') then return end
  local tgt = ev.tgt
  if tgt == 'you' or tgt == 'You' or tgt == 'YOU' then tgt = self.resolver:meName() end
  f.heals = f.heals or {}
  local h = f.heals[name]
  if not h then h = { name = name, total = 0, count = 0, max = 0, bySpell = {}, byTarget = {}, firstT = ev.t, lastT = ev.t }; f.heals[name] = h end
  local amt = ev.amount or 0
  h.total, h.count, h.lastT = h.total + amt, h.count + 1, ev.t
  if amt > h.max then h.max = amt end
  local spell = (isPet and 'Pet: ' or '') .. (ev.ability or 'Heal')
  local s = h.bySpell[spell]
  if not s then s = { name = spell, total = 0, count = 0, max = 0 }; h.bySpell[spell] = s end
  s.total, s.count = s.total + amt, s.count + 1
  if amt > s.max then s.max = amt end
  h.byTarget[tgt] = (h.byTarget[tgt] or 0) + amt
end

-- why your own spell was just interrupted: stunned (a stun line, or the game says so), on purpose (E3 or you stopped it: a line
-- with "interrupt" or "stopcast" in the MacroQuest window just before), moving, or anything else (a hit, ...)
function T:causeNow(t)
  local st = self.resolver.api.myState and self.resolver.api.myState() or {}
  if (self.stunnedAt and t - self.stunnedAt <= 3) or st.stunned then return 'stunned' end
  if self.purposeAt and math.abs(t - self.purposeAt) <= 2 then return 'purpose' end
  if st.moving then return 'moving' end
  return 'other'
end

local function castRec(f, name)
  f.casting = f.casting or {}
  local c = f.casting[name]
  if not c then c = { name = name, interrupts = {}, fizzles = {} }; f.casting[name] = c end
  return c
end

-- the spell a toon was casting at second t: its last "begins to cast a spell. <Spell>" (or your "You begin casting Spell.") within 12 s
function T:spellAt(name, t)
  local c = self.casts[name]
  if c and c.spell and t - c.t >= 0 and t - c.t <= 12 then return c.spell end
  return nil
end

-- a cast in this battle (for the ini check: which lines were used). Two sources: your log (your own casts, and other toons'
-- "begins to cast a spell" lines when your chat shows them) and each bot's helper (its own log): the helper's count wins.
function T:addCast(name, spell, fromHelper)
  local f = self.cur
  if not f or not name or not spell then return end
  f.castLog = f.castLog or {}
  local c = f.castLog[name]
  if not c then c = { log = {}, helper = {} }; f.castLog[name] = c end
  local t = fromHelper and c.helper or c.log
  t[spell] = (t[spell] or 0) + 1
end

-- everything a toon used in a battle, as a set of lower-case names: its casts, the abilities it did damage with, its heal spells
function T:usedSet(f, name)
  local set = {}
  local cl = f and f.castLog and f.castLog[name]
  if cl then
    local src = next(cl.helper) and cl.helper or cl.log
    for sp in pairs(src) do set[sp:lower()] = true end
    for sp in pairs(cl.log) do set[sp:lower()] = true end
  end
  local p = f and f.players and f.players[name]
  for ab in pairs(p and p.ab or {}) do set[(ab:gsub('^Pet: ', '')):lower()] = true end
  local h = f and f.heals and f.heals[name]
  for sp in pairs(h and h.bySpell or {}) do set[(sp:gsub('^Pet: ', '')):lower()] = true end
  return set
end

-- one interrupt of a toon, with the spell it stopped. The same interrupt can come twice: from your log ("Healy's casting is
-- interrupted!", cause unknown) and from that toon's helper (with its cause and spell): within 3 seconds they are one, and the
-- helper's cause and spell are kept.
function T:addInterrupt(name, t, cause, fromHelper, spell)
  local f = self.cur
  if not f then return end
  spell = spell or self:spellAt(name, t)
  local c = castRec(f, name)
  for _, x in ipairs(c.interrupts) do
    if not x.paired and (x.fromHelper and true or false) ~= (fromHelper and true or false) and math.abs(x.t - t) <= 3 then
      x.paired = true
      if fromHelper or not x.cause then x.cause = cause or x.cause end
      if spell and (fromHelper or not x.spell) then x.spell = spell end
      return
    end
  end
  c.interrupts[#c.interrupts + 1] = { t = t, cause = cause, fromHelper = fromHelper, spell = spell }
end

function T:addFizzle(name, t, fromHelper, spell)
  local f = self.cur
  if not f then return end
  spell = spell or self:spellAt(name, t)
  local c = castRec(f, name)
  for _, x in ipairs(c.fizzles) do
    if not x.paired and (x.fromHelper and true or false) ~= (fromHelper and true or false) and math.abs(x.t - t) <= 3 then
      x.paired = true
      if spell and (fromHelper or not x.spell) then x.spell = spell end
      return
    end
  end
  c.fizzles[#c.fizzles + 1] = { t = t, fromHelper = fromHelper, spell = spell }
end

-- a toon's casting summary: interrupts by cause, fizzles. nil when there is nothing to tell
function T:castingOf(f, name)
  local c = f and f.casting and f.casting[name]
  if not c then return nil end
  local by = { purpose = 0, stunned = 0, moving = 0, other = 0, unknown = 0 }
  -- per spell: how often it was interrupted (and why) or fizzled, and when
  local spells, list = {}, {}
  local function sp(n)
    n = n or '(spell unknown)'
    local x = spells[n]
    if not x then x = { name = n, interrupts = 0, fizzles = 0, by = { purpose = 0, stunned = 0, moving = 0, other = 0, unknown = 0 }, times = {} }; spells[n] = x; list[#list + 1] = x end
    return x
  end
  for _, x in ipairs(c.interrupts) do
    local k = x.cause or 'unknown'
    by[k] = (by[k] or 0) + 1
    local s = sp(x.spell); s.interrupts = s.interrupts + 1; s.by[k] = (s.by[k] or 0) + 1
    s.times[#s.times + 1] = x.t
  end
  for _, x in ipairs(c.fizzles) do local s = sp(x.spell); s.fizzles = s.fizzles + 1; s.times[#s.times + 1] = x.t end
  table.sort(list, function(a, b) return (a.interrupts + a.fizzles) > (b.interrupts + b.fizzles) end)
  return { interrupts = #c.interrupts, fizzles = #c.fizzles, by = by, spells = list }
end

-- ---- problems: red text in the MacroQuest windows ------------------------------------------------------------------------------
-- "[E3]12:41:10<Healy> DAMAGE! for 5616 damage from ..." -> toon Healy, "DAMAGE! for # damage from ..." (numbers count as one)
function T.problemKey(text, toon)
  local s = tostring(text or '')
  s = s:gsub('\a#%x%x%x%x%x%x', ''):gsub('\a%-?%a', ''):gsub('\a', ''):gsub('[%c]', ' ')   -- MacroQuest's colour codes
  s = s:gsub('^%s+', ''):gsub('%s+$', '')
  s = s:gsub('^%[E3%]%s*[%d:%.]*%s*%-?%s*', '')              -- E3's "[E3]12:41:09.082 - " in front
  local who, rest = s:match('^<([%w`\']+)>%s*(.*)$')         -- "<Healy> ..." : said by (or about) that toon
  if who then s = rest end
  local key = s:gsub('%d+', '#'):gsub('%s+', ' '):sub(1, 200)
  return key, (who or toon), s
end

-- one problem line, during a fight. The same line can arrive twice (your window shows a bot's E3 line, and that bot's helper sends
-- it too): within 3 seconds, the same toon and the same words are one.
function T:addProblem(toon, text, t, fromHelper)
  local f = self.cur
  if not f then return end
  local key, who, shown = T.problemKey(text, toon)
  if key == '' then return end
  -- red, but not a problem (E3's DAMAGE! alerts, and your own /dbw ignore words): also for what the bots' helpers send
  local low = shown:lower()
  for w in tostring(self.cfg.problemIgnore or ''):gmatch('[^,]+') do
    w = w:gsub('^%s+', ''):gsub('%s+$', ''):lower()
    if w ~= '' and low:find(w, 1, true) then return end
  end
  who = who or self.resolver:meName()
  local id = who .. '|' .. key
  self.recentProblems = self.recentProblems or {}
  self.recentCount = (self.recentCount or 0) + 1
  if self.recentCount > 600 then self.recentProblems, self.recentCount = {}, 0 end   -- only the last moments matter here
  local r = self.recentProblems[id]
  if r and math.abs(r.t - t) <= 3 and r.fromHelper ~= (fromHelper and true or false) and not r.paired then r.paired = true; return end
  self.recentProblems[id] = { t = t, fromHelper = fromHelper and true or false }
  f.problems = f.problems or {}
  local p = f.problems[id]
  if not p then p = { toon = who, key = key, text = shown:sub(1, 200), count = 0, firstT = t, lastT = t }; f.problems[id] = p end
  p.count, p.lastT = p.count + 1, t
  f.problemCount = (f.problemCount or 0) + 1
end

-- the fight's problems, most frequent first
function T:problemsOf(f)
  local out = {}
  for _, p in pairs(f and f.problems or {}) do out[#out + 1] = p end
  table.sort(out, function(a, b) if a.count == b.count then return a.lastT > b.lastT end return a.count > b.count end)
  return out
end

-- ---- the mobs: their damage to you, and bosses ---------------------------------------------------------------------------------
-- is this mob a boss? Your own mark first (fight detail), then the game's "named" (Spawn.Named, the same test E3's IsNamed uses),
-- and when the game cannot see it any more: a name without "a", "an" or "the" in front (that is what "named" means in EverQuest).
function T:isBoss(name)
  if not name or name == T.UNNAMED_MOB then return false end
  local marks = self.cfg.bossMarks
  if type(marks) == 'table' and marks[name] ~= nil then return marks[name] == true end
  local c = self.bossCache[name]
  if c ~= nil then return c end
  local sp = self.resolver.api.spawn and self.resolver.api.spawn(name)
  local v
  if sp and sp.named ~= nil then v = sp.named == true
  else v = name:match('^%u') ~= nil and not name:lower():match('^an? ') and not name:lower():match('^the ') end
  self.bossCache[name] = v
  return v
end

-- you marked a mob as a boss (or not): kept in the settings, and the fight's records follow at once
function T:markBoss(name, yes)
  self.cfg.bossMarks = self.cfg.bossMarks or {}
  self.cfg.bossMarks[name] = yes and true or false
  self.bossCache[name] = nil
  for _, f in ipairs({ self.cur, self.history[1] }) do
    if f then
      for _, m in ipairs(f.mobList or {}) do if m.name == name then m.boss = yes and true or false end end
      local im = f.incoming and f.incoming.byMob[name]
      if im then im.boss = yes and true or false end
    end
  end
end

function T:addIncoming(ev, mob, victim, wall)
  local amt, t = ev.amount, ev.t
  local f = self:ensureFight(t, wall)          -- being hit is combat too: it starts a fight and keeps it going
  f.lastWall = wall
  if t > f.endT then f.endT = t end
  local inc = f.incoming
  local m = inc.byMob[mob]
  if not m then
    m = { name = mob, total = 0, hits = 0, max = 0, crits = 0, firstT = t, lastT = t, byTarget = {}, ab = {}, boss = self:isBoss(mob) }
    inc.byMob[mob] = m; inc.order[#inc.order + 1] = mob
  end
  local crit = ev.tags and ev.tags.crit
  inc.total, inc.hits = inc.total + amt, inc.hits + 1
  if amt > inc.max then inc.max = amt end
  m.total, m.hits, m.lastT = m.total + amt, m.hits + 1, t
  if amt > m.max then m.max = amt end
  if crit then m.crits = m.crits + 1 end
  local v = m.byTarget[victim]
  if not v then v = { name = victim, total = 0, hits = 0, max = 0 }; m.byTarget[victim] = v end
  v.total, v.hits = v.total + amt, v.hits + 1
  if amt > v.max then v.max = amt end
  local label = ev.ability or 'Melee'
  local a = m.ab[label]
  if not a then a = { name = label, total = 0, hits = 0, crits = 0, max = 0 }; m.ab[label] = a end
  a.total, a.hits = a.total + amt, a.hits + 1
  if crit then a.crits = a.crits + 1 end
  if amt > a.max then a.max = amt end
  local slot = t % 32 + 1
  local rb = inc.rb
  if rb.t[slot] == t then rb.v[slot] = rb.v[slot] + amt else rb.t[slot] = t; rb.v[slot] = amt end
  m.rb = m.rb or { t = {}, v = {} }
  if m.rb.t[slot] == t then m.rb.v[slot] = m.rb.v[slot] + amt else m.rb.t[slot] = t; m.rb.v[slot] = amt end
  if not self.latestT or t >= self.latestT then self.latestT, self.latestWall = t, wall end
end

-- the mobs' damage to you in a fight: total, live DPS over `window` seconds, and the mobs it came from (all of them, only bosses,
-- or one mob by name). Returns { total, hits, max, live, mobs = { sorted list } }.
function T:incomingOf(f, which, window, wall)
  local inc = f and f.incoming
  local out = { total = 0, hits = 0, max = 0, live = 0, mobs = {} }
  if not inc then return out end
  local now = (self.cur == f) and self:nowT(wall) or nil
  window = math.min(window or 10, 30)
  for _, name in ipairs(inc.order) do
    local m = inc.byMob[name]
    if which == 'all' or (which == 'bosses' and m.boss) or which == name then
      out.total, out.hits = out.total + m.total, out.hits + m.hits
      if m.max > out.max then out.max = m.max end
      out.mobs[#out.mobs + 1] = m
      if now and m.rb then
        for i = 1, 32 do local tt = m.rb.t[i]; if tt and tt > now - window and tt <= now then out.live = out.live + m.rb.v[i] end end
      end
    end
  end
  if now then out.live = out.live / math.min(window, math.max(1, now - f.startT + 1)) else out.live = nil end
  table.sort(out.mobs, function(a, b) return a.total > b.total end)
  return out
end

-- the mobs of a fight for the fight detail's list: name, damage your side did to it, its damage to you, boss or not
function T:mobChoices(f)
  local byName, list = {}, {}
  local function get(name)
    local c = byName[name]
    if not c then c = { name = name, taken = 0, dealt = 0, boss = self:isBoss(name), count = 0 }; byName[name] = c; list[#list + 1] = c end
    return c
  end
  for _, m in ipairs(f and f.mobList or {}) do local c = get(m.name); c.taken = c.taken + m.total; c.count = c.count + 1; if m.boss ~= nil then c.boss = m.boss end end
  for name, m in pairs(f and f.incoming and f.incoming.byMob or {}) do if name ~= T.UNNAMED_MOB then local c = get(name); c.dealt = c.dealt + m.total end end
  table.sort(list, function(a, b) return (a.taken + a.dealt) > (b.taken + b.dealt) end)
  return list
end

-- several mob records (every mob of one name, or every boss) added up into one record the window can show like a fight
function T:combine(f, pick)
  local out = { name = nil, startT = nil, endT = nil, total = 0, players = {}, order = {}, unknowns = {}, unknownOrder = {}, combined = true, count = 0 }
  for _, m in ipairs(f and f.mobList or {}) do
    if pick(m) then
      out.count = out.count + 1
      out.name = out.name or m.name
      if not out.startT or m.startT < out.startT then out.startT = m.startT end
      if not out.endT or (m.endT or m.startT) > out.endT then out.endT = m.endT or m.startT end
      out.total = out.total + m.total
      for _, key in ipairs(m.order) do
        local p, q = m.players[key], out.players[key]
        if not q then
          q = { name = p.name, class = p.class, cat = p.cat, total = 0, hits = 0, crits = 0, max = 0, firstT = p.firstT, lastT = p.lastT, ab = {}, rb = { t = {}, v = {} } }
          out.players[key] = q; out.order[#out.order + 1] = key
        end
        q.total, q.hits, q.crits = q.total + p.total, q.hits + p.hits, q.crits + p.crits
        if p.max > q.max then q.max = p.max end
        if p.firstT and (not q.firstT or p.firstT < q.firstT) then q.firstT = p.firstT end
        if p.lastT and (not q.lastT or p.lastT > q.lastT) then q.lastT = p.lastT end
        if p.cat == 'group' then q.cat = 'group' end
        for an, a in pairs(p.ab or {}) do
          local b = q.ab[an]
          if not b then b = { name = an, total = 0, hits = 0, crits = 0, max = 0 }; q.ab[an] = b end
          b.total, b.hits, b.crits = b.total + a.total, b.hits + a.hits, b.crits + a.crits
          if a.max > b.max then b.max = a.max end
        end
      end
    end
  end
  if not out.startT then return nil end
  return out
end

-- ---- best guesses for unknown damage -------------------------------------------------------------------------------------------
-- the group members (not you) who began casting a spell in the 8 seconds before second t
function T:castVotes(t)
  local r = self.resolver
  r:refreshGroup()
  local me, out = r:meName(), {}
  for name in pairs(r.group) do
    local c = self.casts[name]
    if name ~= me and c and t - c.t >= 0 and t - c.t <= 8 then out[#out + 1] = name end
  end
  return out
end

-- how likely each class is to have a pet fighting: 3 = its main pet, 1 = only now and then (swarm pets)
local PET_CLASS = { MAG = 3, NEC = 3, BST = 3, SHM = 2, ENC = 2, SHD = 2, DRU = 1, RNG = 1, CLR = 1, BRD = 1, WIZ = 1 }

-- the Lua's best guess for one unknown source: { name, why, sure = 0..1, outside = true when it is someone outside the group }
function T:bestGuess(u)
  if not u then return nil end
  if u.guess == 'outside' then
    return { name = u.key, why = 'the game showed this name as a player outside your group earlier', sure = 0.8, outside = true }
  end
  local kp = self.cfg.knownPets
  if type(kp) == 'table' and kp[u.key] then
    return { name = kp[u.key], why = ('%s was %s\'s pet in an earlier session'):format(u.key, kp[u.key]), sure = 0.7 }
  end
  local r = self.resolver
  r:refreshGroup()
  if u.guess == 'spell' then
    -- most of these hits came in the same second a mob hit one of you: that toon's damage shield
    local dv, dn = nil, 0
    for name, n in pairs(u.ds or {}) do if n > dn then dv, dn = name, n end end
    if dv and u.hits >= 3 and dn / u.hits >= 0.6 then
      return { name = dv, ds = true, sure = math.min(1, dn / u.hits),
        why = ('%d of its %d hits came in the same second a mob hit %s: that is how a damage shield shows up'):format(dn, u.hits, dv) }
    end
    local best, bv, total = nil, 0, 0
    for name, v in pairs(u.votes or {}) do total = total + v; if v > bv then best, bv = name, v end end
    if best and u.hits > 0 and bv / u.hits >= 0.3 then
      return { name = best, why = ('%d of its %d hits came within 8 seconds after %s began casting'):format(math.floor(bv + 0.5), u.hits, best), sure = math.min(1, bv / u.hits) }
    end
    return { why = 'no one in your group was casting right before these hits (their cast messages may be filtered out)', sure = 0 }
  end
  -- a pet or a name the game could not find: the group members most likely to have a pet out
  local best, bs, second = nil, 0, 0
  for name in pairs(r.group) do
    local a = r:classify(name)
    local w = PET_CLASS[a.class or ''] or 0
    if w > 0 then
      local up = r:petFor(name)
      local score = w + ((not up) and 2 or ((up == u.key) and 10 or 0))
      if score > bs then best, second, bs = name, bs, score elseif score > second then second = score end
    end
  end
  if best then
    local a = r:classify(best)
    local up = r:petFor(best)
    local why = ('%s plays a class with pets (%s)%s'):format(best, a.class or '?', (not up) and ', and no pet of theirs is up right now' or ((up == u.key) and (' and this is their pet') or ''))
    return { name = best, why = why, sure = (bs > second) and math.min(1, bs / 6) or 0.2 }
  end
  return { why = 'no one in your group plays a class with pets: probably someone outside the group', sure = 0, outside = true }
end

-- ---- burns ------------------------------------------------------------------------------------------------------------------------
-- start the burn slices at log second t (default: now). Seeds the first slice from the last seconds already counted.
function T:startBurn(t, why)
  local f = self.cur
  if not f then return false end
  t = t or self:nowT() or f.endT
  local b = { startT = t, segs = {}, why = why or 'by hand' }
  f.burn = b
  local seg = { players = {}, total = 0 }
  for key, p in pairs(f.players) do
    for i = 1, 32 do
      local tt = p.rb.t[i]
      if tt and tt >= t and tt < t + T.BURN_SEG then
        seg.players[key] = (seg.players[key] or 0) + p.rb.v[i]
        if p.cat == 'group' or p.cat == 'unknown' then seg.total = seg.total + p.rb.v[i] end
      end
    end
  end
  b.segs[1] = seg
  return true
end

-- a burn shows as a jump: your side's DPS over the last 6 seconds at least burnRatio times its fight average so far,
-- for 3 seconds in a row, once the fight is 15 seconds old
function T:detectBurn(f, wall)
  local now = self:nowT(wall)
  if not now or now - f.startT < 15 then return end
  if f.lastCheckT == now then return end
  f.lastCheckT = now
  local recent, all = 0, 0
  for _, p in pairs(f.players) do
    if p.cat == 'group' or p.cat == 'unknown' then
      all = all + p.total
      for i = 1, 32 do local tt = p.rb.t[i]; if tt and tt > now - 6 and tt <= now then recent = recent + p.rb.v[i] end end
    end
  end
  local avg = all / math.max(1, now - f.startT + 1)
  if avg > 0 and recent / 6 >= (self.cfg.burnRatio or 1.6) * avg then f.burnHot = (f.burnHot or 0) + 1 else f.burnHot = 0 end
  if f.burnHot >= 3 then
    -- start it at the first of the last 10 seconds that already ran hot, so the opening of the burn is in the first fire bar
    local per = {}
    for _, p in pairs(f.players) do
      if p.cat == 'group' or p.cat == 'unknown' then
        for i = 1, 32 do local tt = p.rb.t[i]; if tt and tt > now - 10 and tt <= now then per[tt] = (per[tt] or 0) + p.rb.v[i] end end
      end
    end
    local first = now
    for tt = now - 9, now do if (per[tt] or 0) >= (self.cfg.burnRatio or 1.6) * avg then first = tt; break end end
    self:startBurn(first, 'detected')
  end
end

-- the burn slices as numbers: for each slice its seconds so far and, per row key, its DPS and the burn average up to its end
function T:burnRows(f, wall)
  local b = f and f.burn
  if not b then return nil end
  local now = (self.cur == f) and (self:nowT(wall) or f.endT) or math.min(f.endT, b.startT + T.BURN_SEG * T.BURN_SEGS - 1)
  local out, sums = {}, {}
  local sumTotal = 0
  for k = 1, T.BURN_SEGS do
    local segStart = b.startT + (k - 1) * T.BURN_SEG
    if segStart > now then break end
    local secs = math.max(1, math.min(T.BURN_SEG, now - segStart + 1))
    local seg = b.segs[k] or { players = {}, total = 0 }
    local elapsed = (k - 1) * T.BURN_SEG + secs
    local row = { k = k, secs = secs, frozen = secs >= T.BURN_SEG or self.cur ~= f, players = {} }
    for key, amt in pairs(seg.players) do sums[key] = (sums[key] or 0) + amt end
    for key, s in pairs(sums) do row.players[key] = { dps = (seg.players[key] or 0) / secs, avg = s / elapsed } end
    sumTotal = sumTotal + seg.total
    row.group = { dps = seg.total / secs, avg = sumTotal / elapsed }
    out[#out + 1] = row
  end
  return out, b
end

-- ---- numbers for the window -------------------------------------------------------------------------------------------------------
function T:nowT(wall)
  if not self.latestT then return nil end
  return self.latestT + math.max(0, (wall or self.wall()) - self.latestWall)
end

function T:mob(f, targetName)
  if not f then return nil end
  return (targetName and f.mobs[targetName]) or f.lastMob
end

-- live DPS over the last `window` seconds (of the running fight, or one mob of it), per row key
function T:live(window, wall, rec)
  local f = rec or self.cur
  if not f or not self.cur then return nil end
  window = math.min(window or 10, 30)
  local now = self:nowT(wall)
  if not now then return nil end
  local span = math.min(window, math.max(1, now - f.startT + 1))
  local out = {}
  for key, p in pairs(f.players) do
    local s = 0
    for i = 1, 32 do local tt = p.rb.t[i]; if tt and tt > now - window and tt <= now then s = s + p.rb.v[i] end end
    out[key] = s / span
  end
  return out
end

-- whole-record numbers. timeMode 'personal': each row's DPS over the time from its first to its last hit
function T:rows(f, timeMode)
  local rows, dur = {}, duration(f)
  for _, key in ipairs(f.order) do
    local p = f.players[key]
    if p.total > 0 or p.cat ~= 'unknown' then
      local pd = (timeMode == 'personal') and math.max(1, (p.lastT or 0) - (p.firstT or 0) + 1) or dur
      rows[#rows + 1] = { key = key, name = p.name, class = p.class, cat = p.cat, total = p.total, dps = p.total / pd, hits = p.hits,
        critPct = p.hits > 0 and (100 * p.crits / p.hits) or 0, max = p.max, ab = p.ab,
        active = math.max(1, (p.lastT or 0) - (p.firstT or 0) + 1) }
    end
  end
  table.sort(rows, function(a, b) if a.total == b.total then return a.name < b.name end return a.total > b.total end)
  return rows, dur
end

local function short(n)
  if n >= 1e9 then return ('%.2fb'):format(n / 1e9) end
  if n >= 1e6 then return ('%.2fm'):format(n / 1e6) end
  if n >= 1e3 then return ('%.1fk'):format(n / 1e3) end
  return ('%d'):format(math.floor(n + 0.5))
end
T.short = short

-- one line for chat (a fight or one mob): your group and Unknown only
function T:report(f, n)
  if not f then return nil end
  local rows, dur = self:rows(f, self.cfg.timeMode)
  local parts, sum = {}, 0
  for _, r in ipairs(rows) do
    if r.cat == 'group' or r.cat == 'unknown' then
      sum = sum + r.total
      if #parts < (n or 6) then parts[#parts + 1] = ('%s %s (%s dps)'):format(r.name, short(r.total), short(r.dps)) end
    end
  end
  local name = f.name or (((f.mobCount or 0) > 1) and ('%d mobs'):format(f.mobCount)) or (f.lastMob and f.lastMob.name) or 'Fight'
  return ('%s %d:%02d %s (%s dps) | %s'):format(name, math.floor(dur / 60), dur % 60, short(sum), short(sum / dur), table.concat(parts, ', '))
end

return T
