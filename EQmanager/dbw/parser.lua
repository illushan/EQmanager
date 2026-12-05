-- parser.lua : turns one EverQuest log line into an event (from dpsparser, where it was proven on Project Lazarus logs;
-- 2026-11-30: mobs' casts with names of several words, damage YOU take from DoTs and unnamed sources, your own death,
-- zoning, resists, misses/dodges/parries, rampages/flurries/enrage, and NPC speech were added)
-- Every pattern is a plain Lua pattern near the top of its function. If a line from your server is not being
-- understood, the Unparsed tab shows it, and this is the one file to adjust.
local M = {}

local MONTHS = { Jan = 1, Feb = 2, Mar = 3, Apr = 4, May = 5, Jun = 6, Jul = 7, Aug = 8, Sep = 9, Oct = 10, Nov = 11, Dec = 12 }
local dayBase = {}

-- "[Mon Nov 16 04:13:11 2026] text"  ->  seconds, "text"
function M.timestamp(line)
  local mon, day, h, mi, s, yr, rest = line:match('^%[%a+ (%a+) (%d+) (%d+):(%d+):(%d+) (%d+)%] (.*)$')
  if not mon then return nil end
  local m = MONTHS[mon]; if not m then return nil end
  local key = tonumber(yr) * 10000 + m * 100 + tonumber(day)
  local base = dayBase[key]
  if not base then base = os.time({ year = tonumber(yr), month = m, day = tonumber(day), hour = 0, min = 0, sec = 0 }); dayBase[key] = base end
  return base + tonumber(h) * 3600 + tonumber(mi) * 60 + tonumber(s), rest
end

-- melee verbs: "You slash ...", "Name slashes ..."
local VERBS = {}
for _, v in ipairs({ 'hit', 'hits', 'slash', 'slashes', 'pierce', 'pierces', 'crush', 'crushes', 'bash', 'bashes', 'kick', 'kicks',
  'backstab', 'backstabs', 'strike', 'strikes', 'punch', 'punches', 'bite', 'bites', 'claw', 'claws', 'gore', 'gores', 'maul', 'mauls',
  'rend', 'rends', 'sting', 'stings', 'smash', 'smashes', 'slice', 'slices', 'shoot', 'shoots', 'throw', 'throws', 'slam', 'slams',
  'frenzy', 'frenzies', 'burn', 'burns', 'sear', 'sears', 'lash', 'lashes', 'batter', 'batters', 'cleave', 'cleaves',
  'whip', 'whips', 'rake', 'rakes', 'stab', 'stabs', 'slap', 'slaps', 'tear', 'tears', 'gouge', 'gouges' }) do VERBS[v] = true end
-- the ones that name a skill, for the breakdown
local SKILL_VERB = { kick = 'Kick', kicks = 'Kick', bash = 'Bash', bashes = 'Bash', backstab = 'Backstab', backstabs = 'Backstab',
  frenzy = 'Frenzy', frenzies = 'Frenzy', shoot = 'Archery', shoots = 'Archery', throw = 'Throwing', throws = 'Throwing' }
M.VERBS, M.SKILL_VERB = VERBS, SKILL_VERB

-- "(Critical)", "(Lucky Critical)", "(Riposte Strikethrough)" ... after the period
local function tags(tail)
  if not tail or tail == '' then return nil end
  local t
  for inner in tail:gmatch('%(([^)]+)%)') do
    local low = inner:lower()
    t = t or {}
    if low:find('critical', 1, true) then t.crit = true end
    if low:find('crippling', 1, true) then t.crit = true; t.crippling = true end
    if low:find('lucky', 1, true) then t.lucky = true end
    if low:find('twincast', 1, true) then t.twincast = true end
    if low:find('flurry', 1, true) then t.flurry = true end
    if low:find('riposte', 1, true) then t.riposte = true end
    if low:find('strikethrough', 1, true) then t.strikethrough = true end
    if low:find('rampage', 1, true) then t.rampage = true end
    if low:find('finishing', 1, true) then t.finishing = true end
    if low:find('headshot', 1, true) then t.headshot = true end
    if low:find('assassinate', 1, true) then t.assassinate = true end
  end
  return t
end

-- "Spell Name Rk. II. (Critical)"  ->  "Spell Name Rk. II", "(Critical)"
local function splitTail(rest)
  local tail = ''
  while true do
    local base, tg = rest:match('^(.*) (%b())$')
    if not base then break end
    tail = tg .. ' ' .. tail
    rest = base
  end
  rest = rest:gsub('%.%s*$', '')
  return rest, tail
end

-- the first thing in brackets that is not a tag like (Critical): on this server it is the ability name:
--   Bardly hit a training dummy for 4009 points of non-melee damage. (Vainglorious Shout)
local TAG_WORDS = { 'critical', 'crippling', 'lucky', 'twincast', 'flurry', 'riposte', 'strikethrough', 'rampage', 'finishing', 'headshot', 'assassinate' }
local function abilityFromTail(tail)
  if not tail or tail == '' then return nil end
  for inner in tail:gmatch('%(([^)]+)%)') do
    local low, isTag = inner:lower(), false
    for _, w in ipairs(TAG_WORDS) do if low:find(w, 1, true) then isTag = true; break end end
    if not isTag and not inner:match('^%d+$') then return inner end
  end
  return nil
end

local function words(s)
  local w = {}
  for x in s:gmatch('%S+') do w[#w + 1] = x end
  return w
end

-- "Name slashes a gnoll"  ->  "Name", "slashes", "a gnoll"
local function splitMelee(left)
  local w = words(left)
  for i = 2, #w do
    local verb = w[i]:lower()
    if VERBS[verb] then
      local from = i + 1
      if (verb == 'frenzy' or verb == 'frenzies') and w[from] == 'on' then from = from + 1 end
      if from > #w then return nil end
      return table.concat(w, ' ', 1, i - 1), verb, table.concat(w, ' ', from)
    end
  end
  return nil
end

local CRIT_NOTES = { 'scores? a critical hit!', 'delivers? a critical blast!', 'lands? a Crippling Blow!', 'delivers? a crippling blow!' }

local parseLine
-- "A vault sentry hits YOU..." and "...hits a vault sentry...": one mob. EverQuest capitalises the article only at the start of a line.
local function article(name)
  if type(name) == 'string' and name:match('^An? %l') then return name:sub(1, 1):lower() .. name:sub(2) end
  return name
end
function M.parse(body, t)
  local ev = parseLine(body, t)
  if ev then ev.src, ev.tgt = article(ev.src), article(ev.tgt) end
  return ev
end
M.article = article

parseLine = function(body, t)
  -- heals also say "points of", so they are recognised first
  if body:find(' has healed ', 1, true) then
    local src, tgt, amt, rest = body:match('^(.-) has healed (.-) for (%d+) points? of damage%.%s*(.*)$')
    if src then
      local spell = rest:match('^%((.-)%)')
      if tgt == 'himself' or tgt == 'herself' or tgt == 'itself' then tgt = src end
      return { type = 'heal', t = t, src = src, tgt = tgt, amount = tonumber(amt), ability = spell or 'Heal' }
    end
  end
  --   You healed Tankard for 1234 hit points by Light of Life.     Healy healed Tankard for 1234 hit points by Light of Life.
  if body:find(' hit points', 1, true) and body:find('healed ', 1, true) then
    local src, tgt, amt, spell = body:match('^(.-) healed (.-) for (%d+) hit points? by (.-)%.')
    if src then
      if tgt == 'himself' or tgt == 'herself' or tgt == 'itself' or tgt == 'yourself' then tgt = src end
      return { type = 'heal', t = t, src = src, tgt = tgt, amount = tonumber(amt), ability = spell or 'Heal' }
    end
  end
  -- damage lines all carry "points of"
  if body:find(' point', 1, true) and body:find(' of ', 1, true) then
    -- spell:  Name hit a gnoll for 1500 points of fire damage by Burst of Fire.
    local src, tgt, amt, dtype, rest = body:match('^(.-) hit (.-) for (%d+) points? of (.-) damage by (.*)$')
    if src then
      local ability, tail = splitTail(rest)
      return { type = 'dmg', kind = 'spell', t = t, src = src, tgt = tgt, amount = tonumber(amt), dtype = dtype, ability = ability, tags = tags(tail) }
    end
    -- non-spell, non-melee:  Name hit a gnoll for 50 points of non-melee damage.
    local tail                                                     -- (was an accidental global)
    src, tgt, amt, tail = body:match('^(.-) hit (.-) for (%d+) points? of non%-melee damage%.(.*)$')
    if src then
      return { type = 'dmg', kind = 'nonmelee', t = t, src = src, tgt = tgt, amount = tonumber(amt), ability = abilityFromTail(tail) or 'Non-melee', tags = tags(tail) }
    end
    -- damage with no source:  a gnoll was hit by non-melee for 100 points of damage.
    tgt, amt, tail = body:match('^(.-) was hit by non%-melee for (%d+) points? of damage%.(.*)$')
    if tgt then
      return { type = 'dmg', kind = 'unknown', t = t, src = '?', tgt = tgt, amount = tonumber(amt), ability = 'Unknown', tags = tags(tail) }
    end
    -- damage shield:  a gnoll is burned by YOUR flames for 25 points of non-melee damage.
    local tg, _, by, amt2, tail2 = body:match('^(.-) is (%a+) by (.-) for (%d+) points? of non%-melee damage%.(.*)$')
    if tg then
      local who, what = by:match("^(.-)'s (.+)$")
      if not who then who, what = by:match('^(YOUR) (.+)$') end
      if who then
        return { type = 'dmg', kind = 'ds', t = t, src = (who == 'YOUR') and 'You' or who, tgt = tg, amount = tonumber(amt2), ability = 'Damage Shield', detail = what, tags = tags(tail2) }
      end
    end
    -- melee:  You slash a gnoll for 123 points of damage.
    local left, amt3, tail3 = body:match('^(.-) for (%d+) points? of damage%.(.*)$')
    if left then
      local who, verb, target = splitMelee(left)
      if who then
        return { type = 'dmg', kind = 'melee', t = t, src = who, tgt = target, amount = tonumber(amt3), ability = SKILL_VERB[verb] or 'Melee', verb = verb, tags = tags(tail3) }
      end
    end
    -- damage with no source at all:  You have taken 1234 points of damage.   Healy has taken 1234 points of damage.
    -- often with the spell's own message in front (2026-11-30 log):  You shriek as your bones are ablaze.  You have taken 412 points of damage.
    local who2, amt4 = body:match('^(.-) ha[sv]e? taken (%d+) points? of damage')
    if who2 then
      local msg, name = who2:match('^(.-)%s%s+(%S+)$')
      local ability = 'Unknown'
      if msg and name then who2, ability = name, (msg:gsub('%.$', '')) end
      return { type = 'dmg', kind = 'unknown', t = t, src = '?', tgt = (who2 == 'You' or who2 == 'YOU') and 'You' or who2, amount = tonumber(amt4), ability = ability }
    end
    -- a rune taking the hit:  The Spellshield absorbed 394 of 41250 points of damage
    local ab, of = body:match('^The Spellshield absorbed (%d+) of (%d+) points? of damage')
    if ab then return { type = 'absorb', t = t, tgt = 'You', amount = tonumber(ab), of = tonumber(of) } end
    -- heals with no healer named:  You have been healed for 4889 points of damage.   The gods have healed you for 31000 points of damage.
    local amt5 = body:match('^You have been healed for (%d+) points? of damage')
    if amt5 then return { type = 'heal', t = t, src = '?', tgt = 'You', amount = tonumber(amt5), ability = 'Heal, no healer named' } end
    amt5 = body:match('^The gods have healed you for (%d+) points? of damage')
    if amt5 then return { type = 'heal', t = t, src = '?', tgt = 'You', amount = tonumber(amt5), ability = 'The gods (a divine save)', divine = true } end
    return nil
  end

  -- a DoT on YOU, as this server writes it (caster first, like the others' DoTs):
  --   You have taken 212 damage from a hateful reaver by Ignite Blood.
  if body:find('^You have taken ') then
    local amt, rest = body:match('^You have taken (%d+) damage from (.*)$')
    if amt then
      local body2, tail = splitTail(rest)
      local caster, sp = body2:match('^(.-) by (.+)$')
      if caster then return { type = 'dmg', kind = 'dot', t = t, src = caster, tgt = 'You', amount = tonumber(amt), ability = sp, tags = tags(tail) } end
      return { type = 'dmg', kind = 'dot', t = t, src = '?', tgt = 'You', amount = tonumber(amt), ability = body2, tags = tags(tail) }
    end
  end

  -- damage over time, as this server writes it:   a gnoll has taken 345 damage from Shammy by Curse of Emoush.
  --                                               and your own:   a gnoll has taken 345 damage from your Poison Bolt.
  if body:find(' has taken ', 1, true) then
    local tgt, amt, rest = body:match('^(.-) has taken (%d+) damage from (.*)$')
    if tgt then
      local body2, tail = splitTail(rest)
      local spell = body2:match('^your (.+)$')
      if spell then return { type = 'dmg', kind = 'dot', t = t, src = 'You', tgt = tgt, amount = tonumber(amt), ability = spell, tags = tags(tail) } end
      local caster, sp = body2:match('^(.-) by (.+)$')
      if caster then
        -- the other order ("from Spell Name by Caster") is also accepted: a one-word right-hand side after a multi-word left-hand side
        if caster:find(' ', 1, true) and not sp:find(' ', 1, true) and sp:match('^%u') then caster, sp = sp, caster end
        return { type = 'dmg', kind = 'dot', t = t, src = caster, tgt = tgt, amount = tonumber(amt), ability = sp, tags = tags(tail) }
      end
    end
    return nil
  end

  -- kills
  local victim, killer = body:match('^(.-) has been slain by (.-)!$')
  if victim then return { type = 'slain', t = t, tgt = victim, src = killer } end
  victim = body:match('^You have slain (.-)!$')
  if victim then return { type = 'slain', t = t, tgt = victim, src = 'You' } end
  -- your own death, and deaths with nobody named
  killer = body:match('^You have been slain by (.-)!$')
  if killer then return { type = 'slain', t = t, tgt = 'You', src = killer } end
  if body == 'You died.' then return { type = 'slain', t = t, tgt = 'You', src = '?' } end
  victim = body:match('^(.-) died%.$')
  if victim and #victim < 60 and not victim:find('^Your ') then return { type = 'slain', t = t, tgt = victim, src = '?' } end
  -- zoning
  local zone = body:match('^You have entered (.-)%.$')
  if zone then return { type = 'zone', t = t, zone = zone } end

  -- casting (only used to count casts and, later, to find gaps between casts)
  local spell = body:match('^You begin casting (.-)%.$') or body:match('^You begin singing (.-)%.$')
  if spell then return { type = 'cast', t = t, src = 'You', ability = spell } end
  -- interrupted spells, fizzles and stuns (the fight detail's "Casting" line)
  --   Shammy's casting is interrupted!   (seen on this server)     Your spell is interrupted.     Your spell fizzles!
  if body:find('interrupt', 1, true) or body:find('fizzle', 1, true) or body:find('stunned', 1, true) then
    if body:match('^Your spell is interrupted') or body:match('^Your casting has been interrupted') or body:match('^Your spell was interrupted') then
      return { type = 'interrupt', t = t, src = 'You' }
    end
    local who = body:match("^(.-)'s casting is interrupted!?$") or body:match("^(.-)'s spell is interrupted") or body:match("^(.-)`s casting is interrupted!?$")
    if who then return { type = 'interrupt', t = t, src = who } end
    if body:match('^Your spell fizzles') then return { type = 'fizzle', t = t, src = 'You' } end
    who = body:match("^(.-)'s spell fizzles!?$") or body:match("^(.-)`s spell fizzles!?$")
    if who then return { type = 'fizzle', t = t, src = who } end
    if body:match('^You are stunned') or body:match('^You have been stunned') then return { type = 'stunned', t = t, src = 'You' } end
  end
  -- someone else casting, as this server writes it:  Healy begins to cast a spell. <Squall Blade Strike>
  -- (used to guess whose "no caster named" spell damage is)
  if body:find(' begins to ', 1, true) or body:find(' begins casting ', 1, true) then
    -- names of several words too ("a gnoll shaman begins to cast a spell. <Fire Bolt>"): the mobs' spells, for the encounter report
    local who, sp = body:match('^(.-) begins to cast a spell%.%s*<(.-)>')
    if not who then who, sp = body:match('^(.-) begins to sing a song%.%s*<(.-)>') end
    if not who then who, sp = body:match('^(.-) begins casting (.-)%.$') end
    if not who then who = body:match('^(.-) begins to cast a spell%.') or body:match('^(.-) begins to sing a song%.') end
    if who then return { type = 'ocast', t = t, src = who, ability = sp } end
  end

  -- resisted spells:  Your target resisted the Fire Bolt spell.    a gnoll resisted your Fire Bolt!
  local rs = body:match('^Your target resisted the (.-) spell%.?$')
  if rs then return { type = 'resist', t = t, src = 'You', ability = rs } end
  local rt, rsp = body:match('^(.-) resisted your (.-)!$')
  if rt then return { type = 'resist', t = t, src = 'You', tgt = rt, ability = rsp } end

  -- a mob's special attacks and moods:  a gnoll goes on a RAMPAGE!   ... has become ENRAGED.   ... executes a FLURRY of attacks on Tankard!
  if body:find('RAMPAGE', 1, true) or body:find('FLURRY', 1, true) or body:find('ENRAGED', 1, true) or body:find('enraged', 1, true)
    or body:find('berserker frenzy', 1, true) or body:find('infuriated', 1, true) or body:find(' summoned', 1, true) or body:find(' Gates%.') then
    local who, what
    who = body:match('^(.-) goes on a WILD RAMPAGE!') if who then what = 'wild rampage' end
    if not who then who = body:match('^(.-) goes on a RAMPAGE!') if who then what = 'rampage' end end
    if not who then who = body:match('^(.-) goes into a berserker frenzy!') if who then what = 'berserker frenzy' end end
    if not who then who = body:match('^(.-) has become ENRAGED') if who then what = 'enraged' end end
    if not who then who = body:match('^(.-) is no longer enraged') if who then what = 'enrage over' end end
    if not who then who = body:match('^(.-) is infuriated!') if who then what = 'infuriated' end end
    local victim
    if not who then who, victim = body:match('^(.-) executes a FLURRY of attacks on (.-)!') if who then what = 'flurry' end end
    if not who and body:match('^You have been summoned!') then who, what, victim = '?', 'summoned you', 'You' end
    if not who then who = body:match('^(.-) Gates%.$') if who then what = 'gates' end end
    if who then return { type = 'special', t = t, src = who, tgt = victim, what = what } end
  end

  -- misses and defences:  a gnoll tries to hit YOU, but misses!    a gnoll tries to hit Tankard, but Tankard parries!
  if body:find(' tries to ', 1, true) and body:find(', but ', 1, true) then
    local att, verb, def, rest = body:match('^(.-) tries to (%S+) (.-), but (.-)!$')
    if att then
      local low, how = rest:lower(), 'other'
      if low == 'misses' or low == 'miss' then how = 'miss'
      elseif low:find('dodge', 1, true) then how = 'dodge'
      elseif low:find('parr', 1, true) then how = 'parry'
      elseif low:find('ripost', 1, true) then how = 'riposte'
      elseif low:find('block', 1, true) then how = 'block'
      elseif low:find('absorb', 1, true) or low:find('magical skin', 1, true) then how = 'rune'
      elseif low:find('invulnerable', 1, true) then how = 'invulnerable' end
      return { type = 'defend', t = t, src = att, tgt = def, verb = verb, how = how }
    end
  end

  -- someone speaking (a boss's warnings are often said or shouted)
  if body:find(", '", 1, true) then
    local who, how, text = body:match("^(.-) (%a+), '(.*)'$")
    if who and (how == 'says' or how == 'shouts' or how == 'yells' or how == 'screams' or how == 'roars' or how == 'bellows') then
      return { type = 'say', t = t, src = who, how = how, text = text }
    end
  end

  -- old style crit announcements:  You score a critical hit!(1234)
  if body:find('!', 1, true) and body:find('(', 1, true) then
    for _, pat in ipairs(CRIT_NOTES) do
      local who, amt = body:match('^(.-) ' .. pat .. '%s*%((%d+)%)')
      if who then return { type = 'critnote', t = t, src = who, amount = tonumber(amt) } end
    end
  end
  return nil
end

-- does a line look like combat even though we could not read it?  (for the Unparsed tab)
function M.looksLikeCombat(body)
  return body:find(' points of ', 1, true) ~= nil or body:find(' point of ', 1, true) ~= nil or body:find(' has taken ', 1, true) ~= nil
    or body:find(' damage', 1, true) ~= nil and body:find(' for ', 1, true) ~= nil
end

return M

