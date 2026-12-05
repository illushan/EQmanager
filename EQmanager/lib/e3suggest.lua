-- lib/e3suggest.lua : suggestions for one toon's E3 ini, shown under the E3 ini editor.
-- Three kinds, each with why, whether it is a guess (and what would settle it), and the change to make:
--   change   - an item click without /CastType|Item, a spell with it; a spell memorized in a gem
--              without (or with the wrong) /Gem|; a lower rank when a higher one is in the
--              book; an older spell of the same kind when a newer one is in the book (a guess);
--              a tank's taunt switched off
--   take out - switch a line off with ; (never deleted): spells, discs or items the toon does not have,
--              the same line twice
--   put in   - active AAs, discs and clicky items the toon has that the ini never uses; what the class needs
--              and does not have (a healer without Tank Heal, a slower without a slow, a tank without
--              taunt, a healer without an emergency heal, a cure or a heal-over-time, a caster with
--              no nuke, a dotter with no DoT, a stunner with no stun, a toon with a whole buff kind
--              missing, a pet class with no pet spell, a Radiant Cure the ini never calls)
-- Read from: the ini, the toon's scan (spellbook with descriptions, AAs with reuse times, discs, clickies,
-- buffs, skills, memorized gems), E3's sections and keys (lib/knowledge.lua). Protected lines (Turbo's,
-- AdventureTime's rez lines, ToggleMeleeDist) are never part of a suggestion. Every name in a suggestion
-- comes from the toon's own scan or its own ini - never invented.
local S = {}

local function trim(s) return (tostring(s or ''):gsub('^%s+', ''):gsub('%s+$', '')) end
local function low(s) return trim(s):lower() end
local function hasAny(d, words)
    for _, w in ipairs(words) do if d:find(w, 1, true) then return true end end
    return false
end

-- a buff candidate that is really aimed at an enemy (a debuff, a mez, a slow): never suggested as a buff
local HOSTILE = { 'enemy', 'opponent', 'susceptible', 'vulnerable', 'lowers', 'weaken', 'afflicts', 'inflicts',
    'plague', 'sleep', 'cease actions', 'slow their', 'slows their', 'stun', 'mesmeriz', 'fear', 'your target\'s attack' }

-- what kind of spell, from its description, target and duration (a guess from the words: the server's own
-- spell categories are not in the scan). Descriptions lie by omission, so the checks below are narrow:
-- a death save is not a heal-over-time, a twincast or a healing boost is not a heal, a dispel is not
-- a cure, a damage shield or a spell-damage buff is not a DoT - a DoT has to say the damage comes
-- over time, every few seconds.
function S.kind(sp)
    local d = ' ' .. tostring(sp.desc or ''):lower() .. ' '
    local tgt = tostring(sp.target or ''):lower()
    local dur = tonumber(sp.duration) or 0
    local group = tgt:find('group', 1, true) ~= nil
    -- no description, or one the scan could not read ("Unknown DB String"): it cannot be classified, so say so (nil)
    if trim(sp.desc or '') == '' or d:find('unknown db string', 1, true) then return nil end
    local deathSave = hasAny(d, { 'second chance', 'fall in battle', 'should they fall', 'when you die', 'upon your death' })
    local notAHeal = deathSave or d:find('twincast', 1, true) or d:find('potency of healing', 1, true)
        or d:find('effectiveness of your healing', 1, true) or d:find('effectiveness of healing', 1, true)
    if d:find('mesmeriz', 1, true) or d:find('enchanted sleep', 1, true) or d:find('cease actions', 1, true) then return 'mez' end
    if d:find(' slow', 1, true) and (d:find('attack speed', 1, true) or d:find('attack rate', 1, true) or d:find('slows', 1, true)) then return 'slow' end
    -- a cure takes a bad thing off someone; a dispel takes a good thing off an enemy and only reads the same
    if d:find('counteract', 1, true) or d:find('cleans', 1, true) or d:find('purif', 1, true) or d:find('cure', 1, true)
        or (d:find('remov', 1, true) and hasAny(d, { 'curse', 'poison', 'disease', 'corruption', 'toxin', 'ailment' })) then return 'cure' end
    if not notAHeal and (d:find('heal', 1, true) or d:find('mends', 1, true) or d:find('restores', 1, true)
        or (d:find('hit points', 1, true) and d:find('every', 1, true) and d:find('second', 1, true)))
        and not (d:find('damage to', 1, true) or d:find('deals damage', 1, true) or d:find('damage on', 1, true)
        or d:find('hits your target', 1, true) or d:find('strikes your target', 1, true)) then
        if dur > 0 then return group and 'group hot' or 'hot' end
        return group and 'group heal' or 'heal'
    end
    if d:find('stun', 1, true) and not d:find('damage', 1, true) then return 'stun' end
    if d:find('damage', 1, true) or d:find('strikes', 1, true) or d:find('blasts', 1, true) or d:find('hits your target', 1, true) then
        if dur > 0 and (d:find('every six seconds', 1, true) or d:find('every 6 seconds', 1, true)
            or d:find('over time', 1, true) or d:find('periodic', 1, true)) then return 'dot' end
        if dur > 0 and not hasAny(d, HOSTILE) then return group and 'group buff' or 'buff' end
        if dur == 0 then return 'nuke' end
        return nil
    end
    if deathSave then return nil end
    if dur > 0 and not hasAny(d, HOSTILE) then return group and 'group buff' or 'buff' end
    return nil
end

-- plain words for what a kind of spell does in the game (the line helper shows these)
local KINDTEXT = {
    heal = 'It heals one person.',
    ['group heal'] = 'It heals the whole group at once.',
    hot = 'It heals one person a little at a time, over a while.',
    ['group hot'] = 'It heals the whole group a little at a time, over a while.',
    nuke = 'It does damage to the target, all at once.',
    dot = 'It does damage to the target a little at a time, over a while.',
    buff = 'It is a buff: it makes someone stronger or tougher for a while.',
    ['group buff'] = 'It is a buff for the whole group: it makes everyone stronger or tougher for a while.',
    cure = 'It takes a poison, curse, disease or other bad effect off someone.',
    slow = 'It slows the mob down, so it hits less often.',
    stun = 'It stuns the target, so it stops for a moment.',
    mez = 'It puts the target to sleep (mez).',
}
function S.kindText(kind) return KINDTEXT[kind] end

function S.hostile(desc)
    local d = tostring(desc or ''):lower()
    return hasAny(d, HOSTILE)
end

-- a disc that shields you rather than hurts the mob: suggested for Life Support, not for a burn
-- (only what takes damage off you when you are about to die: raising resists, fear or stun immunity are not
-- emergencies - checked against the crew's real disc descriptions, 1.46)
local DEFENSIVE = { 'absorb', 'block', 'mitigat', 'deflect', 'guard of', 'turning aside', 'avoid most attacks',
    'reduces damage', 'less damage', 'incoming melee damage' }
local function defensive(desc)
    return hasAny(tostring(desc or ''):lower(), DEFENSIVE)
end
-- never suggested: no description to judge it by ("Unknown DB String" - Act of Valor, for one), a snare, or a
-- self-heal that any attack breaks (useless at 30% health in a fight)
local function unusable(desc)
    local d = tostring(desc or ''):lower()
    if d == '' or d:find('unknown db string', 1, true) then return true end
    if d:find('snare', 1, true) or d:find('movement rate', 1, true) then return true end
    if d:find('aggressive action', 1, true) or d:find('break your concentration', 1, true) then return true end
    -- situational discs for one kind of fight (fear, resists, stuns): used by hand. Only one disc runs at a time, so
    -- one fired in a burn would block a damage disc like Deadeye
    if d:find('immune to fear', 1, true) or d:find('increasing your resistances', 1, true) or d:find('impossible to stun', 1, true) then return true end
    return false
end
-- discs that are never worth E3 firing on their own: forging an axe, running faster, a second wind, an aura
local function skipDisc(d)
    local desc = tostring(d.desc or ''):lower()
    return desc:find('forges a', 1, true) or desc:find('movement speed', 1, true) or desc:find('run speed', 1, true)
        or desc:find('second wind', 1, true) or desc:find('third wind', 1, true) or desc:find('aura', 1, true)
        or desc:find('rampage', 1, true)
end
-- a disc that buffs the group, not the toon alone: not a melee ability
local function groupDisc(desc)
    local d = tostring(desc or ''):lower()
    return d:find('group', 1, true) or d:find('companions', 1, true) or d:find('allies', 1, true) or d:find('those around you', 1, true)
end
-- seconds -> "30 min" / "45 s" (discs store recast in milliseconds, AAs in seconds)
local function reuseText(sec)
    sec = tonumber(sec) or 0
    if sec >= 3600 then return math.floor(sec / 3600) .. ' hour' .. (sec >= 7200 and 's' or '') end
    if sec >= 60 then return math.floor(sec / 60) .. ' min' end
    return math.floor(sec) .. ' s'
end

-- one plain sentence about what a named thing is, from the toon's own scan (nil when it owns no such thing)
function S.describe(T, name)
    if not T or not name or trim(name) == '' then return nil end
    local n = low(name)
    local sp = T.spells[n]
    if sp then
        local k = S.kind(sp)
        return sp.name .. ' is a spell (level ' .. tostring(sp.level or '?') .. '). '
            .. (k and S.kindText(k) or 'Right-click it in the spellbook to see what it does.')
    end
    local aa = T.aas[n]
    if aa then
        local k = S.kind({ desc = aa.desc })
        local reuse = tonumber(aa.reuse) or 0
        local when = reuse > 0 and (' Ready again after ' .. reuseText(reuse) .. '.') or ''
        return aa.name .. ' is an AA (rank ' .. tostring(aa.rank or '?') .. ').' .. when .. (k and (' ' .. S.kindText(k)) or '')
    end
    local d = T.discs[n]
    if d then
        local recast = (tonumber(d.recast) or 0) / 1000
        local when = recast > 0 and (' Ready again after ' .. reuseText(recast) .. '.') or ''
        return (d.name or name) .. ' is a discipline (a combat move).' .. when
    end
    local it = T.items[n]
    if it then
        local eff = trim(it.effect or '')
        return it.name .. ' is an item you carry (' .. tostring(it.where or 'bags') .. '). Clicking it casts '
            .. (eff ~= '' and eff or 'its effect') .. '.'
    end
    if T.skills[n] then return name .. ' is a skill: something the toon can do without a spell.' end
    return nil
end

-- AAs, discs and items that are never meant for an E3 ini (travel, experience, utility)
local SKIP = { 'gate', 'origin', 'throne of heroes', 'bind', 'mass group buff', 'lesson of the devoted', 'infusion of the faithful',
    'armor of experience', 'intensity of the resolute', 'expedient recovery', 'summon', 'teleport', 'translocate', 'levitat',
    'familiar', 'dismiss', 'feign death', 'hide', 'sneak', 'invisib', 'cloak', 'escape', 'evacuat', 'identify', 'forage', 'fishing',
    'tradeskill', 'harmonious', 'glyph of', 'banestrike', 'pet discipline', 'call of the', 'communion', 'tranquil',
    -- not for E3 to fire by itself: invulnerability that stops you fighting, illusions, movement
    'divine aura', 'inconspicuous', 'sprint', 'leap', 'token of resurrection' }
-- settings, not abilities: On/Off, numbers, and keys E3 knows as settings
local function isSetting(K, secName, key, value)
    local v = trim(value):lower()
    if v == 'on' or v == 'off' or v == 'true' or v == 'false' or v:match('^%-?%d+%.?%d*$') then return true end
    local _, info = K.key(secName, key)
    if type(info) == 'table' and (info.values or info.default) then return true end
    return false
end
-- keys whose value is not this toon's ability: toon names, lists, debuffs to cure, someone else's buff
local NOT_ABILITY = { ['who to heal'] = true, ['who to hot'] = true, ['tank'] = true, ['important bot'] = true, ['pet owner'] = true,
    ['radiantcure'] = true, ['cursecountersignore'] = true, ['poisoncountersignore'] = true, ['diseasecountersignore'] = true,
    ['group buff request'] = true, ['raid buff request'] = true, ['stack buff request'] = true }

-- consumables carried only sometimes (potions, distillates, orbs): E3 skips them when they are not in the bags
local CONSUMABLE = { 'potion', 'distillate', 'elixir', 'orb of', 'draught', 'tonic', 'brew', 'philter', 'serum', 'salve of' }
local function consumable(name)
    local n = tostring(name or ''):lower()
    for _, w in ipairs(CONSUMABLE) do if n:find(w, 1, true) then return true end end
    return false
end
-- not combat abilities, from their descriptions: illusions, mounts, pets for show, travel, experience
local NOTCOMBAT = { 'illusion', 'mount', 'familiar', 'mercenar', 'summon', 'teleport', 'invisib', 'evacuat', 'experience', 'glamour', 'disguise', 'appearance', 'gate ',
    'run speed', 'movement speed', 'sprint', 'leap', 'transports', 'transport you', 'to the guild hall', 'temple' }
local function notCombat(desc)
    local d = tostring(desc or ''):lower()
    for _, w in ipairs(NOTCOMBAT) do if d:find(w, 1, true) then return true end end
    return false
end

local function skipped(name)
    local n = tostring(name or ''):lower()
    for _, w in ipairs(SKIP) do if n:find(w, 1, true) then return true end end
    return false
end

-- the toon, from its scan: what it has, by name
function S.toonOf(raw)
    if type(raw) ~= 'table' then return nil end
    local T = { class = raw.class, level = tonumber(raw.level) or 0, book = {}, spells = {}, aas = {}, discs = {}, items = {}, skills = {}, buffs = {}, gems = {},
        numGems = tonumber(raw.numGems) or 0, hasBook = type(raw.book) == 'table' and #raw.book > 0 }
    for _, n in ipairs(raw.book or {}) do T.book[low(n)] = n end
    for _, sp in ipairs(raw.spells or {}) do if type(sp) == 'table' and sp.name then T.spells[low(sp.name)] = sp; T.book[low(sp.name)] = sp.name end end
    for _, g in ipairs(raw.gems or {}) do if type(g) == 'table' and g.name and tonumber(g.gem) then T.gems[low(g.name)] = tonumber(g.gem) end end
    for _, a in ipairs(raw.aas or {}) do if type(a) == 'table' and a.name then T.aas[low(a.name)] = a end end
    for _, d in ipairs(raw.discList or {}) do if type(d) == 'table' and d.name then T.discs[low(d.name)] = d end end
    for _, d in ipairs(raw.discs or {}) do if type(d) == 'string' and not T.discs[low(d)] then T.discs[low(d)] = { name = d } end end
    for _, it in ipairs(raw.items or {}) do if type(it) == 'table' and it.name then T.items[low(it.name)] = it end end
    for _, sk in ipairs(raw.skills or {}) do local n = type(sk) == 'table' and (sk.name or sk.n) or sk; if n then T.skills[low(n)] = true end end
    for _, b in ipairs(raw.buffs or {}) do local n = type(b) == 'table' and (b.name or b.n) or b; if n then T.buffs[low(n)] = true end end
    return T
end

-- "Name Rk. II" -> "Name", "II"
local function rank(name)
    local base, r = tostring(name):match('^(.-)%s+Rk%.%s*(%u+)$')
    if base then return base, r end
    return name, nil
end
local RANKS = { I = 1, II = 2, III = 3, IV = 4, V = 5 }

local HEALERS = { Cleric = true, Shaman = true, Druid = true }
local SLOWERS = { Shaman = true, Enchanter = true, Beastlord = true }
-- slows the scan cannot read (their descriptions are "Unknown DB String"): from the repo's verified
-- E3 docs (EverQuest/E3.md section 3) - Turgur's Swarm is the shaman's 75% slow, Tigir's is the AE slow
local VERIFIED_SLOW = { ["turgur's swarm"] = true, ["tigir's insect swarm"] = true }
local MELEE = { Warrior = true, Paladin = true, ['Shadow Knight'] = true, Monk = true, Rogue = true, Berserker = true, Ranger = true, Bard = true, Beastlord = true }

-- everything: lines (from inifile), K (knowledge), protect(ln, section) -> true for protected lines
function S.build(I, K, doc, T, protect)
    local out = {}
    local function add(x) out[#out + 1] = x end
    -- every ability named anywhere in the ini (on or off), to know what it already uses
    local used = {}
    local lines = {}
    for _, sec in ipairs(I.sections(doc)) do
        local ks = K.section(sec.name)
        local seen = {}
        for _, i in ipairs(I.entries(doc, sec)) do
            local ln = doc.lines[i]
            local p = (ks and ks.spell) and K.parseLine(ln.value or '') or { name = '', tags = {} }
            if p.name ~= '' then used[low(p.name)] = true end
            used[low(ln.value or '')] = true
            lines[#lines + 1] = { sec = sec.name, ks = ks, ln = ln, p = p, idx = i }
            -- the same line twice: switch the second off
            if ln.on and not (protect and protect(ln, sec.name)) and trim(ln.value) ~= '' then
                local sig = low(ln.key) .. '=' .. low(ln.value)
                if seen[sig] then
                    add({ kind = 'remove', section = sec.name, id = ln.id, what = string.format('[%s] %s=%s is there twice', sec.name, trim(ln.key), trim(ln.value)),
                        why = 'E3 runs the same line twice for nothing. Switching the second one off (;) keeps it in the file.', action = { op = 'off', id = ln.id } })
                end
                seen[sig] = true
            end
        end
    end
    if not T then return out end
    -- how many on-lines in spell sections use this spell without a gem number, or with the wrong one
    -- (one suggestion per spell fixes them all, so the list is not the same line twenty times)
    local function gemCounts(nm, gemNum)
        local missing, wrong = 0, 0
        for _, L in ipairs(lines) do
            if L.ln.on and L.ks and L.ks.spell and low(L.p.name) == nm then
                local gv = nil
                for _, tg in ipairs(L.p.tags or {}) do if tg.k:lower() == 'gem' then gv = trim(tg.v) end end
                if gv == nil then missing = missing + 1 elseif tonumber(gv) ~= gemNum then wrong = wrong + 1 end
            end
        end
        return missing, wrong
    end
    -- 1. line by line: change and take out
    for _, L in ipairs(lines) do
        local ln, p = L.ln, L.p
        if ln.on and L.ks and L.ks.spell and p.name ~= '' and not (protect and protect(ln, L.sec)) and not NOT_ABILITY[low(ln.key)]
            and not low(ln.key):find('ignore$') then          -- ...Ignore keys name debuffs to leave alone, not abilities
            local name = low(p.name)
            local tags = {}
            for _, t in ipairs(p.tags or {}) do tags[low(t.k)] = trim(t.v) end
            local isItem, isSpell, isAA, isDisc = T.items[name], T.spells[name] or T.book[name], T.aas[name], T.discs[name]
            if isItem and not tags.casttype then
                add({ kind = 'change', section = L.sec, id = ln.id, what = string.format('%s: add /CastType|Item', p.name),
                    why = 'It is an item click. Without /CastType|Item, E3 looks for a spell or AA of that name first, and can skip it.',
                    action = { op = 'set', id = ln.id, value = trim(ln.value) .. '/CastType|Item' } })
            elseif tags.casttype and tags.casttype:lower() == 'item' and (isSpell or isAA) and not isItem then
                local v = trim(ln.value):gsub('/[Cc][Aa][Ss][Tt][Tt][Yy][Pp][Ee]|[Ii][Tt][Ee][Mm]', '')
                add({ kind = 'change', section = L.sec, id = ln.id, what = string.format('%s: take /CastType|Item off', p.name),
                    why = (isAA and 'It is an AA' or 'It is a spell') .. ', not an item: /CastType|Item makes E3 look for an item of that name, which it will not find.',
                    action = { op = 'set', id = ln.id, value = v } })
            end
            -- the spell is memorized in a gem and the line does not say which (or says the wrong one).
            -- Only for spells the scan proves are memorized, and never on items (no Gem| on items).
            -- One suggestion per spell: Do it fixes every line that uses it.
            local gem = isSpell and not isItem and T.gems and T.gems[name]
            if gem then
                local g = tags.gem
                if not g then
                    local missing = gemCounts(name, gem)
                    add({ kind = 'change', section = L.sec, id = ln.id, what = string.format('%s: add /Gem|%d', p.name, gem),
                        why = string.format('This spell is in gem %d on this toon right now. If it ever drops out of the gems, E3 puts it back in gem %d instead of guessing.%s', gem, gem,
                            missing > 1 and (' It is in ' .. missing .. ' lines without a gem number - Do it fixes them all.') or ''),
                        action = { op = 'addTag', name = p.name, tag = 'Gem|' .. gem } })
                elseif tonumber(g) ~= gem then
                    local _, wrong = gemCounts(name, gem)
                    add({ kind = 'change', section = L.sec, id = ln.id, what = string.format('%s: fix the gem number to /Gem|%d', p.name, gem),
                        why = string.format('The ini says gem %s, but the toon has this spell in gem %d now. A wrong gem number makes E3 memorize it in the wrong gem, or try to cast a gem that holds a different spell.%s', g, gem,
                            wrong > 1 and (' ' .. wrong .. ' lines say a different gem - Do it fixes them all.') or ''),
                        action = { op = 'setTag', name = p.name, tag = 'Gem', value = tostring(gem) } })
                end
            end
            -- a higher rank of the same spell is in the book
            local base, r = rank(p.name)
            if r and RANKS[r] then
                for _, nr in ipairs({ 'V', 'IV', 'III', 'II' }) do
                    if RANKS[nr] > RANKS[r] and T.book[low(base .. ' Rk. ' .. nr)] then
                        local newName = T.book[low(base .. ' Rk. ' .. nr)]
                        local v = trim(ln.value):gsub('^' .. p.name:gsub('([%^%$%(%)%%%.%[%]%*%+%-%?])', '%%%1'), newName)
                        add({ kind = 'change', section = L.sec, id = ln.id, what = string.format('%s -> %s', p.name, newName),
                            why = 'You have a higher rank of the same spell: it does more for the same cast (it can cost a little more mana).',
                            action = { op = 'set', id = ln.id, value = v } })
                        break
                    end
                end
            end
            -- a newer spell of the same kind is in the book (a guess: newer is usually better, not always).
            -- Cures are left out: a newer cure is not a replacement, it cures a different thing
            -- (a poison cure does not cure a curse).
            local sp = T.spells[name]
            if sp and not r then
                local k = S.kind(sp)
                if k == 'heal' or k == 'group heal' or k == 'nuke' or k == 'dot' or k == 'slow' or k == 'stun' then
                    local best = nil
                    for _, other in pairs(T.spells) do
                        if other ~= sp and S.kind(other) == k and (tonumber(other.level) or 0) >= (tonumber(sp.level) or 0) + 6
                            and not used[low(other.name)] and (not best or (tonumber(other.level) or 0) > (tonumber(best.level) or 0)
                            or ((tonumber(other.level) or 0) == (tonumber(best.level) or 0) and other.name < best.name)) then best = other end
                    end
                    if best then
                        local v = trim(ln.value):gsub('^' .. p.name:gsub('([%^%$%(%)%%%.%[%]%*%+%-%?])', '%%%1'), best.name)
                        add({ kind = 'change', section = L.sec, id = ln.id, guess = true,
                            what = string.format('%s (level %s) -> %s (level %s)?', p.name, tostring(sp.level), best.name, tostring(best.level)),
                            why = string.format('Both read as a %s, and %s is %d levels newer. Newer is usually stronger, but it can cost more mana or cast slower.', k, best.name, (tonumber(best.level) or 0) - (tonumber(sp.level) or 0)),
                            settle = 'Compare the two in game (right-click the spell in the book): mana, cast time and what each does. The scan has only their descriptions.',
                            action = { op = 'set', id = ln.id, value = v } })
                    end
                end
            end
            -- not something the toon has: switch it off
            if T.hasBook and not (isItem or isSpell or isAA or isDisc or T.skills[name]) and L.sec:lower() ~= 'melee abilities'
                and not isSetting(K, L.sec, ln.key, ln.value) and not consumable(p.name) and not (tags.casttype and tags.casttype:lower() == 'item')
                and L.sec:lower() ~= 'life support' then
                add({ kind = 'remove', section = L.sec, id = ln.id, what = string.format('[%s] %s - not something this toon has', L.sec, p.name),
                    why = 'It is not in the spellbook, the AAs, the discs or the clicky items of the last scan. E3 tries it every round and fails, which can hold up the lines after it. Switching it off (;) keeps it in the file for later.',
                    settle = 'If it is a spell you are about to buy, or the scan is old, scan the toon again first (Play > Database > Scan).',
                    guess = false, action = { op = 'off', id = ln.id } })
            end
        end
    end
    -- 2. put in: what the toon has and the ini never uses
    local function secIs(n) return K.section(n) ~= nil end
    -- active AAs
    local aaList = {}
    for _, a in pairs(T.aas) do
        local reuse = tonumber(a.reuse) or 0
        local d = tostring(a.desc or ''):lower()
        local nm = tostring(a.name or ''):lower()
        local cure = d:find('cure', 1, true) or d:find('removes', 1, true) or d:find('purif', 1, true) or nm:find('purif', 1, true) or nm:find('cleans', 1, true) or nm:find('cure', 1, true)
        if reuse > 0 and reuse <= 10800 and not used[low(a.name)] and not skipped(a.name) and not notCombat(a.desc) and not cure and not unusable(a.desc) then aaList[#aaList + 1] = a end
    end
    table.sort(aaList, function(a, b)
        if (tonumber(a.reuse) or 0) ~= (tonumber(b.reuse) or 0) then return (tonumber(a.reuse) or 0) > (tonumber(b.reuse) or 0) end
        return (a.name or '') < (b.name or '')
    end)
    local shown = 0
    for _, a in ipairs(aaList) do
        if shown >= 8 then break end
        local reuse = tonumber(a.reuse) or 0
        local d = tostring(a.desc or ''):lower()
        local sec, key, why
        -- a heal for you (Life Support); one that makes your heals stronger ("power to all heal spells") is a burn instead
        local boost = d:find('power to', 1, true) or d:find('heal spells that you cast', 1, true) or d:find('improve', 1, true)
        if (d:find('heal', 1, true) or d:find('restores', 1, true)) and not d:find('damage', 1, true) and not boost then
            sec, key, why = 'Life Support', 'Life Support', 'a heal (it reads so): E3 can fire it when your health drops - add /HealPct|30 or so.'
        elseif reuse >= 600 then
            sec, key, why = 'Burn', 'Long Burn', string.format('a long-cooldown ability (%d minutes): a burn. /longburns or the Burns tab fires it.', math.floor(reuse / 60))
        elseif reuse >= 60 then
            sec, key, why = 'Burn', 'Quick Burn', string.format('a short-cooldown ability (%d minutes): a quick burn.', math.max(1, math.floor(reuse / 60)))
        elseif MELEE[T.class] then
            sec, key, why = 'Melee Abilities', 'Ability', string.format('used often (every %d seconds): E3 can use it in every fight.', reuse)
        end
        if sec and secIs(sec) then
            shown = shown + 1
            local val = a.name .. ((key == 'Life Support') and '/HealPct|30' or '')
            add({ kind = 'add', section = sec, guess = true, what = string.format('[%s] %s=%s', sec, key, val),
                why = 'You have the AA "' .. a.name .. '" (rank ' .. tostring(a.rank or '?') .. ') and the ini never uses it. It looks like ' .. why,
                settle = 'Whether you want E3 to fire it on its own, and when. Read its description: ' .. tostring(a.desc or ''):sub(1, 160),
                action = { op = 'add', section = sec, key = key, value = val } })
        end
    end
    -- discs: collect first, then show the most useful ones in the same order every time
    -- (Life Support shields first, then long burns, quick burns, then every-fight melee)
    local dCands = {}
    for _, d in pairs(T.discs) do
        if not used[low(d.name)] and not skipped(d.name) and (tonumber(d.recast) or 0) > 0 and not skipDisc(d) and not unusable(d.desc) then
            local recast = (tonumber(d.recast) or 0) / 1000
            local dk = S.kind({ desc = d.desc })
            local sec, key, whyText, settle, val, prio
            if dk == 'heal' or dk == 'hot' or defensive(d.desc) then
                sec, key, val, prio = 'Life Support', 'Life Support', d.name .. '/HealPct|30', 1
                whyText = string.format('You have the disc "%s" (ready again after %s) and the ini never uses it. It is a shield or a self-heal for when you are getting hit hard, so E3 can pop it when your health drops.', d.name, reuseText(recast))
                settle = 'Only if you want E3 to pop it on its own when you are hurt - defensive discs are often saved for the moment you choose.'
            elseif recast >= 600 then
                sec, key, val, prio = 'Burn', 'Long Burn', d.name, 2
                whyText = string.format('You have the disc "%s" (ready again after %s) and the ini never uses it. A disc with a long reuse is a burn.', d.name, reuseText(recast))
                settle = 'Whether it is one you want fired automatically (defensive discs are often kept for emergencies). Its description: ' .. tostring(d.desc or ''):sub(1, 140)
            elseif recast >= 60 then
                sec, key, val, prio = 'Burn', 'Quick Burn', d.name, 3
                whyText = string.format('You have the disc "%s" (ready again after %s) and the ini never uses it. A disc with a short reuse is a quick burn for most fights.', d.name, reuseText(recast))
                settle = 'Whether it is one you want fired automatically (defensive discs are often kept for emergencies). Its description: ' .. tostring(d.desc or ''):sub(1, 140)
            elseif MELEE[T.class] and not groupDisc(d.desc) then
                sec, key, val, prio = 'Melee Abilities', 'Ability', d.name, 4
                whyText = string.format('You have the disc "%s" (ready again after %s) and the ini never uses it. A short reuse can go in every fight.', d.name, reuseText(recast))
                settle = 'Whether it is one you want fired automatically (defensive discs are often kept for emergencies). Its description: ' .. tostring(d.desc or ''):sub(1, 140)
            end
            if sec and secIs(sec) then dCands[#dCands + 1] = { sec = sec, key = key, val = val, prio = prio, name = d.name, why = whyText, settle = settle } end
        end
    end
    table.sort(dCands, function(a, b)
        if a.prio ~= b.prio then return a.prio < b.prio end
        return a.name < b.name
    end)
    for di, c in ipairs(dCands) do
        if di > 10 then break end
        add({ kind = 'add', section = c.sec, guess = true, what = string.format('[%s] %s=%s', c.sec, c.key, c.val),
            why = c.why, settle = c.settle,
            action = { op = 'add', section = c.sec, key = c.key, value = c.val } })
    end
    -- clicky items (same order every time: by name)
    local iList = {}
    for _, it in pairs(T.items) do iList[#iList + 1] = it end
    table.sort(iList, function(a, b) return (a.name or '') < (b.name or '') end)
    local iShown = 0
    for _, it in ipairs(iList) do
        if iShown >= 8 then break end
        -- only worn items whose effect is on you now as a buff: those are worth E3 keeping up (bag clickies are mostly
        -- novelties - masks, mirrors, coins - and guessing their use would be noise)
        if it.effect and trim(it.effect) ~= '' and not used[low(it.name)] and not skipped(it.name) and not skipped(it.effect) and not consumable(it.name)
            and tostring(it.where or ''):lower() == 'worn' and T.buffs[low(it.effect)] then
            iShown = iShown + 1
            local isBuff = true
            local sec, key = 'Buffs', 'Instant Buff'
            add({ kind = 'add', section = sec, guess = true, what = string.format('[%s] %s=%s/CastType|Item', sec, key, it.name),
                why = string.format('%s (%s) clicks "%s" and the ini never uses it. %s', it.name, tostring(it.where or 'bags'), it.effect,
                    isBuff and 'That effect is on you now, so it is a buff: E3 can keep it up.' or 'It is not on you as a buff now, so it is probably a combat effect: a quick burn.'),
                settle = 'What "' .. it.effect .. '" does (hover the item in game). If another item or spell already gives the same buff, skip this one.',
                action = { op = 'add', section = sec, key = key, value = it.name .. '/CastType|Item' } })
        end
    end
    -- 3. what the class needs
    local function hasKey(secName, key)
        for _, L in ipairs(lines) do if L.sec:lower() == secName:lower() and low(L.ln.key) == key:lower() and L.ln.on and trim(L.ln.value) ~= '' then return true end end
        return false
    end
    -- the first line with this key in this section (on or off), for changing a value that is already there
    local function keyLine(secName, key)
        for _, L in ipairs(lines) do if L.sec:lower() == secName:lower() and low(L.ln.key) == key:lower() then return L end end
        return nil
    end
    -- the tank(s) this ini names, for emergency heals (from [Heals] Tank=, the toon's own ini)
    local function tankNames()
        local out = {}
        for _, L in ipairs(lines) do
            if L.sec:lower() == 'heals' and low(L.ln.key) == 'tank' and L.ln.on and trim(L.ln.value) ~= '' then
                out[#out + 1] = trim(L.p.name) ~= '' and trim(L.p.name) or trim(L.ln.value)
            end
        end
        return out
    end
    -- "/Gem|N" when the toon has this spell memorized in gem N (nothing when it is not memorized)
    local function gemSuffix(sp)
        local g = T.gems and T.gems[low(sp.name)]
        return g and ('/Gem|' .. g) or ''
    end
    -- the newest spell of a kind the ini never uses anywhere (a buff kind never picks a spell aimed at an enemy)
    local function newest(kind)
        local best = nil
        for _, sp in pairs(T.spells) do
            if S.kind(sp) == kind and not used[low(sp.name)]
                and not ((kind == 'buff' or kind == 'group buff') and S.hostile(sp.desc))
                and (not best or (tonumber(sp.level) or 0) > (tonumber(best.level) or 0)
                or ((tonumber(sp.level) or 0) == (tonumber(best.level) or 0) and sp.name < best.name)) then best = sp end
        end
        return best
    end
    if HEALERS[T.class] then
        for _, need in ipairs({ { 'Tank Heal', 'heal', 'the tank is healed first and hardest; without it E3 heals the tank only through the other lists' },
                                { 'Group Heal', 'group heal', 'it heals the whole group at once when several are hurt' } }) do
            if not hasKey('Heals', need[1]) then
                local sp = newest(need[2])
                if sp then
                    local val = sp.name .. gemSuffix(sp) .. ((need[1] == 'Tank Heal') and '/HealPct|60' or '/HealPct|70')
                    add({ kind = 'add', section = 'Heals', guess = true, what = string.format('[Heals] %s=%s', need[1], val),
                        why = string.format('A %s with no %s: %s. %s is your newest %s (level %s).', T.class, need[1], need[3], sp.name, need[2], tostring(sp.level)),
                        settle = 'The percent: 60 for the tank and 70 for the group are common starts; lower them if the healer runs out of mana.',
                        action = { op = 'add', section = 'Heals', key = need[1], value = val } })
                end
            end
        end
        -- an emergency heal for when the tank drops fast (cancels whatever is casting and heals now)
        if not hasKey('Heals', 'Emergency Heal') then
            local sp = newest('heal')
            if sp then
                local tanks = tankNames()
                local target = tanks[1]
                local val = sp.name .. gemSuffix(sp) .. (target and ('/' .. target) or '') .. '/HealPct|25'
                add({ kind = 'add', section = 'Heals', guess = true, what = string.format('[Heals] Emergency Heal=%s', val),
                    why = string.format('A %s with no emergency heal: when the tank drops fast, this cancels whatever is casting and heals now. %s is your newest single heal (level %s).', T.class, sp.name, tostring(sp.level)),
                    settle = target and 'The 25 percent is a starting point: lower it if it fires too late, raise it if it fires all the time.'
                        or 'No tank is named in [Heals] Tank=, so no name is filled in: put the tank\'s name after the spell (Spell/TankName/HealPct|25).',
                    action = { op = 'add', section = 'Heals', key = 'Emergency Heal', value = val } })
            end
        end
        -- a heal over time to keep up on the Who to HoT lists
        if not hasKey('Heals', 'Heal Over Time Spell') then
            local sp = newest('hot') or newest('group hot')
            if sp then
                local val = sp.name .. gemSuffix(sp)
                add({ kind = 'add', section = 'Heals', guess = true, what = string.format('[Heals] Heal Over Time Spell=%s', val),
                    why = string.format('A %s with no heal-over-time spell: a HoT keeps topping people up between the big heals. %s is your newest one (level %s).', T.class, sp.name, tostring(sp.level)),
                    settle = 'Only if you want E3 to keep a heal-over-time up on the Who to HoT lists. If another line already gives the same HoT under a different name, skip this one.',
                    action = { op = 'add', section = 'Heals', key = 'Heal Over Time Spell', value = val } })
            end
        end
        -- cures: nothing to cure with at all
        if not hasKey('Cures', 'Cure') and not hasKey('Cures', 'CureAll') then
            local sp = newest('cure')
            if sp then
                local val = sp.name .. gemSuffix(sp)
                add({ kind = 'add', section = 'Cures', guess = true, what = string.format('[Cures] CureAll=%s', val),
                    why = string.format('A %s with no cure line at all: when a mob puts a poison or curse on the group, nobody takes it off. %s is your newest cure (level %s).', T.class, sp.name, tostring(sp.level)),
                    settle = 'Add /CheckFor| with the name of the debuff it cures (right-click the spell in the book to see what it cures). One line per debuff, like the other cure lines.',
                    action = { op = 'add', section = 'Cures', key = 'CureAll', value = val } })
            end
        end
        -- Radiant Cure: the AA that cures the whole group at once (the RadiantCure lines name the debuffs)
        if T.aas['radiant cure'] and not used['radiant cure'] and not hasKey('Cures', 'RadiantCureSpells') then
            add({ kind = 'add', section = 'Cures', guess = true, what = '[Cures] RadiantCureSpells=Radiant Cure',
                why = 'You own the Radiant Cure AA and the ini never uses it. It cures the whole group at once (up to 300 away) instead of one person at a time.',
                settle = 'The [Cures] RadiantCure lines name the debuffs it fires on - add one per debuff you see often, with /MinSick|1.',
                action = { op = 'add', section = 'Cures', key = 'RadiantCureSpells', value = 'Radiant Cure' } })
        end
    end
    if SLOWERS[T.class] then
        local sp = newest('slow')
        -- a slow is already there if any line uses a slowing spell or AA, or names the newest slow anywhere (a CheckFor too)
        local any = false
        for _, L in ipairs(lines) do
            if L.ln.on then
                local nm = low(L.p.name)
                local s1, a1 = T.spells[nm], T.aas[nm]
                if VERIFIED_SLOW[nm] or (s1 and S.kind(s1) == 'slow') or (a1 and S.kind({ desc = a1.desc }) == 'slow') then any = true end
                if sp and low(L.ln.value):find(low(sp.name), 1, true) then any = true end
            end
        end
        if not any and sp then
            local val = sp.name .. gemSuffix(sp)
            add({ kind = 'add', section = 'Debuffs', guess = true, what = string.format('[Debuffs] Debuff on Assist=%s', val),
                why = string.format('A %s with no slow in the ini. A slowed mob hits far less often - the biggest single cut in damage to your tank. %s is your newest slow (level %s).', T.class, sp.name, tostring(sp.level)),
                settle = 'Whether another toon already slows (only one slow lands at a time).',
                action = { op = 'add', section = 'Debuffs', key = 'Debuff on Assist', value = val } })
        end
    end
    -- tanks: hold the mob's attention (SmartTaunt only taunts when the mob turns away)
    local TANKS = { Warrior = true, Paladin = true, ['Shadow Knight'] = true }
    if TANKS[T.class] and T.skills['taunt'] then
        local tauntOn, smartOn, meleeTaunt, smartLine = false, false, false, nil
        for _, L in ipairs(lines) do
            if L.sec:lower() == 'assist settings' and L.ln.on then
                local v = low(L.ln.value)
                if low(L.ln.key) == 'taunt(on/off)' and v == 'on' then tauntOn = true end
                if low(L.ln.key) == 'smarttaunt(on/off)' then
                    if v == 'on' then smartOn = true else smartLine = L end
                end
            end
            if L.sec:lower() == 'melee abilities' and L.ln.on and low(L.p.name) == 'taunt' then meleeTaunt = true end
        end
        if not tauntOn and not smartOn and not meleeTaunt then
            if smartLine then
                add({ kind = 'change', section = 'Assist Settings', id = smartLine.ln.id, guess = true,
                    what = 'SmartTaunt(On/Off): Off -> On',
                    why = 'The tank\'s job is to hold the mob\'s attention. Smart taunt only taunts when the mob turns away from the tank, so it does not spam. Right now it is off, so nothing pulls the mob back when it turns on the healer.',
                    settle = 'If the tank already holds everything fine without it, leave it off. Plain Taunt(On/Off)=On taunts all the time instead.',
                    action = { op = 'set', id = smartLine.ln.id, value = 'On' } })
            else
                add({ kind = 'add', section = 'Assist Settings', guess = true,
                    what = '[Assist Settings] SmartTaunt(On/Off)=On',
                    why = 'The tank\'s job is to hold the mob\'s attention. Smart taunt only taunts when the mob turns away from the tank, so it does not spam. Nothing in the ini taunts at all right now.',
                    settle = 'If the tank already holds everything fine without it, skip this one. Plain Taunt(On/Off)=On taunts all the time instead.',
                    action = { op = 'add', section = 'Assist Settings', key = 'SmartTaunt(On/Off)', value = 'On' } })
            end
        end
    end
    -- casters with no nuke line at all: the toon never casts damage on assist
    local CASTERS = { Wizard = true, Magician = true, Necromancer = true, Druid = true, Shaman = true, Cleric = true }
    if CASTERS[T.class] and not hasKey('Nukes', 'Main') then
        local sp = newest('nuke')
        if sp then
            local val = sp.name .. gemSuffix(sp)
            add({ kind = 'add', section = 'Nukes', guess = true, what = string.format('[Nukes] Main=%s', val),
                why = string.format('A %s with no nuke line at all: the toon never casts damage when the group fights. %s is your newest nuke (level %s).', T.class, sp.name, tostring(sp.level)),
                settle = 'Whether you want this toon casting damage at all (a healer may rather save the mana for heals).',
                action = { op = 'add', section = 'Nukes', key = 'Main', value = val } })
        end
    end
    -- dotters with no DoT on assist
    local DOTTERS = { Necromancer = true, Shaman = true, Druid = true }
    if DOTTERS[T.class] and not hasKey('DoTs on Assist', 'Main') then
        local sp = newest('dot')
        if sp then
            local val = sp.name .. gemSuffix(sp)
            add({ kind = 'add', section = 'DoTs on Assist', guess = true, what = string.format('[DoTs on Assist] Main=%s', val),
                why = string.format('A %s with no damage-over-time line at all: DoTs do a lot of this class\'s damage. %s is your newest one (level %s).', T.class, sp.name, tostring(sp.level)),
                settle = 'Whether you want DoTs on every assist, or only on named mobs (then it belongs in [DoTs on Command] instead, after /dotson).',
                action = { op = 'add', section = 'DoTs on Assist', key = 'Main', value = val } })
        end
    end
    -- stunners with no stun line at all
    local STUNNERS = { Paladin = true, Cleric = true }
    if STUNNERS[T.class] and not hasKey('Stuns', 'Main') then
        local sp = newest('stun')
        if sp then
            local val = sp.name .. gemSuffix(sp)
            add({ kind = 'add', section = 'Stuns', guess = true, what = string.format('[Stuns] Main=%s', val),
                why = string.format('A %s with no stun line at all: a stunned mob stops casting for a moment. %s is your newest stun (level %s).', T.class, sp.name, tostring(sp.level)),
                settle = 'Stuns only work on some mobs (not on high-level named ones). If it never seems to land, take it out again.',
                action = { op = 'add', section = 'Stuns', key = 'Main', value = val } })
        end
    end
    -- buffs: only when a whole kind is missing (one suggestion per kind, never a list of every unused buff).
    -- Bards are left out: their buffs are songs, and E3 does not treat songs like other buffs.
    if T.class ~= 'Bard' then
        if not hasKey('Buffs', 'Self Buff') then
            local sp = newest('buff')
            if sp then
                local val = sp.name .. gemSuffix(sp)
                add({ kind = 'add', section = 'Buffs', guess = true, what = string.format('[Buffs] Self Buff=%s', val),
                    why = string.format('No self-buff line at all: %s is your newest buff you can cast on yourself (level %s).', sp.name, tostring(sp.level)),
                    settle = 'If another line already gives the same buff under a different name (a glyph, a clicky, a lower rank), skip this one.',
                    action = { op = 'add', section = 'Buffs', key = 'Self Buff', value = val } })
            end
        end
        if not hasKey('Buffs', 'Group Buff') then
            local sp = newest('group buff')
            if sp then
                local val = sp.name .. gemSuffix(sp)
                add({ kind = 'add', section = 'Buffs', guess = true, what = string.format('[Buffs] Group Buff=%s', val),
                    why = string.format('No group-buff line at all: %s is your newest buff for the whole group (level %s).', sp.name, tostring(sp.level)),
                    settle = 'If another line already gives the same buff under a different name (a glyph, a clicky, a lower rank), skip this one.',
                    action = { op = 'add', section = 'Buffs', key = 'Group Buff', value = val } })
            end
        end
    end
    -- pet classes with no pet spell: the toon fights without a pet
    local PETTERS = { Magician = true, Necromancer = true, Beastlord = true }
    if PETTERS[T.class] and not hasKey('Pets', 'Pet Spell') then
        local sp = nil
        for _, s in pairs(T.spells) do
            local d = tostring(s.desc or ''):lower()
            if not used[low(s.name)] and d:find('summon', 1, true)
                and (d:find('pet', 1, true) or d:find('companion', 1, true) or d:find('servant', 1, true)) then
                if not sp or (tonumber(s.level) or 0) > (tonumber(sp.level) or 0)
                    or ((tonumber(s.level) or 0) == (tonumber(sp.level) or 0) and s.name < sp.name) then sp = s end
            end
        end
        if sp then
            local val = sp.name .. gemSuffix(sp)
            add({ kind = 'add', section = 'Pets', guess = true, what = string.format('[Pets] Pet Spell=%s', val),
                why = string.format('A %s with no pet spell in the ini: the toon fights without a pet. %s is your newest pet summon (level %s).', T.class, sp.name, tostring(sp.level)),
                settle = 'Right-click the spell in the book: it has to summon a pet that fights, not a familiar or a show pet.',
                action = { op = 'add', section = 'Pets', key = 'Pet Spell', value = val } })
        end
    end
    -- Intensity of the Resolute: the biggest self-only boost, for the big named fights
    if T.aas['intensity of the resolute'] and not used['intensity of the resolute'] then
        add({ kind = 'add', section = 'Burn', guess = true, what = '[Burn] Full Burn=Intensity of the Resolute/Ifs|CheckIntensity',
            why = 'You own Intensity of the Resolute and the ini never uses it. It is your biggest self-only boost (about half again as much damage and healing) for the big named fights.',
            settle = 'Only if your group uses the CheckIntensity guard If (it stops it firing when Fierce Eye or Illusions of Grandeur is up). If there is no If named CheckIntensity in [Ifs], leave the /Ifs|CheckIntensity part off.',
            action = { op = 'add', section = 'Burn', key = 'Full Burn', value = 'Intensity of the Resolute/Ifs|CheckIntensity' } })
    end
    -- the same change worded the same way, twice, is one suggestion (a spell in twenty lines, across
    -- sections, is still one fix: the action fixes every line that names it)
    local seen, deduped = {}, {}
    for _, x in ipairs(out) do
        local sig = x.kind .. '|' .. tostring(x.what or '')
        if not seen[sig] then seen[sig] = true; deduped[#deduped + 1] = x end
    end
    return deduped
end

-- do it: change the line, switch it off (;), or put a new line in (its section made when missing).
-- addTag / setTag change a tag on every on-line that names the same spell (one suggestion, all its lines).
function S.apply(I, doc, x, addSection)
    local a = x.action
    if not a then return false end
    if a.op == 'set' then
        local i = I.indexOf(doc, a.id); if not i then return false end
        I.setValue(doc, i, a.value, nil); return true
    elseif a.op == 'off' then
        local i = I.indexOf(doc, a.id); if not i then return false end
        if doc.lines[i].on then I.toggle(doc, i) end; return true
    elseif a.op == 'addTag' or a.op == 'setTag' then
        local target = low(a.name or '')
        local done = false
        for _, sec in ipairs(I.sections(doc)) do
            for _, i in ipairs(I.entries(doc, sec)) do
                local ln = doc.lines[i]
                if ln and ln.on then
                    local nm = trim((tostring(ln.value or ''):match('^[^/]*') or ''))
                    if low(nm) == target then
                        if a.op == 'addTag' then
                            if not tostring(ln.value):find('/[Gg][Ee][Mm]|') then
                                I.setValue(doc, i, trim(ln.value) .. '/' .. a.tag, nil); done = true
                            end
                        else
                            local v = trim(ln.value)
                            local nv = v:gsub('/[Gg][Ee][Mm]|%d+', '/' .. a.tag .. '|' .. a.value)
                            if nv ~= v then I.setValue(doc, i, nv, nil); done = true end
                        end
                    end
                end
            end
        end
        return done
    elseif a.op == 'add' then
        local sec = I.find(doc, a.section)
        if not sec then addSection(I, doc, a.section); sec = I.find(doc, a.section) end
        if not sec then return false end
        local ents = I.entries(doc, sec)
        local after = ents[#ents] or sec.first
        if not after or after < 1 then return false end
        I.insertAfter(doc, after, a.key, a.value, true); return true
    end
    return false
end

return S
