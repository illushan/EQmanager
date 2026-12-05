-- lib/statsguide.lua : what every stat means, in plain words, for the Toons tab (Stats explained).
-- In groups: health/mana/endurance, regen, not getting hurt, hurting them,
-- spells, the seven stats, resists, moving and aggro. For each: what it is, what it does in a fight, which way is
-- better, how much it matters for this toon's kind of class, and - where the scan has it - the toon's own number.
-- Caps are only given where they are well known on EQEmu servers, and marked as guesses for this server.
local G = {}

-- the kind of class: what a stat matters for
G.ROLE = {
    Warrior = 'tank', Paladin = 'tank', ['Shadow Knight'] = 'tank',
    Cleric = 'healer', Druid = 'healer', Shaman = 'healer',
    Rogue = 'melee', Monk = 'melee', Berserker = 'melee', Ranger = 'melee', Beastlord = 'melee', Bard = 'melee',
    Wizard = 'caster', Magician = 'caster', Necromancer = 'caster', Enchanter = 'caster',
}
G.ROLE_NAME = { tank = 'a tank', healer = 'a healer', melee = 'a melee damage dealer', caster = 'a caster' }

local function n(t, k) return t and tonumber(t[k]) or nil end
local function commas(v)
    v = math.floor((tonumber(v) or 0) + 0.5)
    local s = tostring(math.abs(v)):reverse():gsub('(%d%d%d)', '%1,'):reverse():gsub('^,', '')
    return (v < 0 and '-' or '') .. s
end
G.commas = commas

-- value(raw scan) -> text, or nil when the scan does not have it
local function pool(k) return function(r) local v = n(r.stats and r.stats.pools, k); return v and commas(v) end end
local function regen(k) return function(r) local v = n(r.stats and r.stats.regen, k); return v and (commas(v) .. ' a tick') end end
local function bonus(k) return function(r) local v = n(r.stats and r.stats.bonus, k); return v and commas(v) end end
local function stat(k)
    return function(r)
        local s = r.stats or {}
        local now, base, her = n(s.now, k), n(s.base, k), n(s.heroic, k)
        if not now then return nil end
        local t = commas(now)
        if base then t = t .. '  (born with ' .. base .. ')' end
        if her and her > 0 then t = t .. '  + ' .. her .. ' heroic' end
        return t
    end
end
local function res(k) return function(r) local v = n(r.stats and r.stats.res, k); return v and commas(v) end end

-- the groups, in order
G.groups = {
    { id = 'pools', title = 'Health, mana and endurance' },
    { id = 'regen', title = 'What comes back every tick (6 seconds)' },
    { id = 'defense', title = 'Not getting hurt' },
    { id = 'offense', title = 'Hurting them' },
    { id = 'spells', title = 'Spells' },
    { id = 'stats', title = 'Your seven stats' },
    { id = 'resists', title = 'Resists' },
    { id = 'moving', title = 'Moving and aggro' },
}

-- every term. words: the names it goes by in the game (for looking a word up).
-- matters: how much it counts for tank / healer / melee / caster (3 a lot, 2 some, 1 little, 0 not at all)
G.terms = {
    -- pools
    { g = 'pools', name = 'Hit points (HP, Health)', words = { 'hp', 'health', 'hit points' }, good = 'higher', value = pool('HP'), matters = { 3, 2, 2, 2 },
      what = 'How much damage you can take before you die. Shown as now / most.',
      why = 'From stamina (STA), gear and buffs. The tank needs the most: more HP means more time for the healers.' },
    { g = 'pools', name = 'Mana', words = { 'mana' }, good = 'higher', value = pool('Mana'), matters = { 1, 3, 0, 3 },
      what = 'What spells cost.', why = 'From wisdom (healers, paladins) or intelligence (wizards, enchanters...), gear and buffs. Running out of mana is what ends long fights for healers and casters.' },
    { g = 'pools', name = 'Endurance', words = { 'endurance', 'endur' }, good = 'higher', value = pool('Endurance'), matters = { 2, 0, 3, 0 },
      what = 'What discs and combat abilities cost.', why = 'From strength, stamina, agility and dexterity, and gear. Melee classes spend it on discs and kicks.' },
    { g = 'pools', name = 'HP bonus / Mana bonus / Endurance bonus', words = { 'hp bonus', 'mana bonus', 'endurance bonus' }, good = 'higher',
      value = function(r) local b = r.stats and r.stats.bonus or {}; if not b.HPBonus then return nil end; return commas(b.HPBonus) .. ' / ' .. commas(b.ManaBonus) .. ' / ' .. commas(b.EnduranceBonus) end,
      what = 'How much of your hit points, mana and endurance comes from gear and effects (not from stats).', why = 'It shows how much your gear carries you: most of a geared toon\'s HP and mana is here.' },
    -- regen
    { g = 'regen', name = 'HP regen', words = { 'hp regen', 'regen' }, good = 'higher', value = regen('HP'), matters = { 2, 1, 2, 1 },
      what = 'Hit points back every tick (6 seconds), more while sitting.', why = 'Helps between fights; in a fight it is small next to heals.',
      cap = 'Gear regen stops counting at a cap that rises with level (about 30 at your level on many EQEmu servers - a guess here); buffs and AAs add on top.' },
    { g = 'regen', name = 'Mana regen', words = { 'mana regen' }, good = 'higher', value = regen('Mana'), matters = { 1, 3, 0, 3 },
      what = 'Mana back every tick, more while sitting (medding).', why = 'For healers and casters it decides how long they can keep going.',
      cap = 'Gear mana regen has a cap too (about 15 on many EQEmu servers - a guess here); buffs like Clarity add on top.' },
    { g = 'regen', name = 'Endurance regen', words = { 'endurance regen' }, good = 'higher', value = regen('Endurance'), matters = { 2, 0, 3, 0 },
      what = 'Endurance back every tick.', why = 'How often melee can use their discs.', cap = 'Gear endurance regen has a cap (about 15 on many EQEmu servers - a guess here).' },
    -- not getting hurt
    { g = 'defense', name = 'Armor class (AC)', words = { 'armor class', 'ac' }, good = 'higher', matters = { 3, 1, 2, 1 },
      what = 'One number for two things: mitigation (each hit does less) and avoidance (fewer hits land).',
      why = 'The most important defensive number for a tank. It has two parts, below.' },
    { g = 'defense', name = 'Mitigation armor class', words = { 'mitigation', 'mitigation armor class' }, good = 'higher', matters = { 3, 1, 2, 1 },
      what = 'The part of AC that takes damage off every hit that lands.', why = 'Mostly from armor on your body. Shown separately because it works differently from avoidance.' },
    { g = 'defense', name = 'Avoidance', words = { 'avoidance' }, good = 'higher', value = bonus('AvoidanceBonus'), matters = { 3, 1, 2, 1 },
      what = 'How often melee hits miss you.', why = 'From agility, the defense skill and gear. The number EQmanager shows is the gear and effect bonus.',
      cap = 'The gear bonus has a cap (100 on many EQEmu servers - a guess here).' },
    { g = 'defense', name = 'Defense / Total defense', words = { 'defense', 'total defense' }, good = 'higher', matters = { 3, 1, 2, 1 },
      what = 'The defense skill\'s part of avoiding hits; "total" counts every bonus.', why = 'Rises with level up to its skill cap - train it at your guildmaster if it is behind.' },
    { g = 'defense', name = 'Shielding', words = { 'shielding' }, good = 'higher', value = bonus('ShieldingBonus'), matters = { 3, 1, 2, 1 },
      what = 'Takes a percent off the damage of melee hits on you.', why = 'A straight cut in incoming damage.',
      cap = 'Gear shielding stops at a cap (35 on many EQEmu servers - a guess here; if yours sits at exactly 35 while gear would give more, that is the cap).' },
    { g = 'defense', name = 'Spell Shielding', words = { 'spell shielding', 'spell shield' }, good = 'higher', value = bonus('SpellShieldBonus'), matters = { 2, 2, 1, 2 },
      what = 'Takes a percent off the damage of direct damage spells on you.', why = 'Helps against casters and raid bosses that nuke.', cap = 'Gear cap like Shielding (35 on many EQEmu servers - a guess here).' },
    { g = 'defense', name = 'DoT Shielding', words = { 'dot shielding', 'dot shield' }, good = 'higher', value = bonus('DoTShieldBonus'), matters = { 2, 2, 1, 1 },
      what = 'Takes a percent off damage-over-time spells on you.', why = 'Helps against poisons and diseases that tick.', cap = 'Gear cap like Shielding (35 on many EQEmu servers - a guess here).' },
    { g = 'defense', name = 'Damage shield mitigation', words = { 'damage shield mitigation', 'ds mitigation', 'ds mit' }, good = 'higher', value = bonus('DamageShieldMitigationBonus'), matters = { 1, 0, 2, 0 },
      what = 'Takes damage off what a mob\'s damage shield does back to you when you hit it.', why = 'Matters for melee on mobs with a damage shield.', cap = 'Gear cap like Shielding (a guess here).' },
    { g = 'defense', name = 'Stun resist', words = { 'stun resist', 'stun' }, good = 'higher', value = bonus('StunResistBonus'), matters = { 2, 3, 1, 3 },
      what = 'The chance a stun fails on you.', why = 'A stunned healer cannot heal and a stunned caster cannot cast - very useful for them; tanks get stunned by bash-happy mobs.',
      cap = 'Gear cap like Shielding (35 on many EQEmu servers - a guess here).' },
    { g = 'defense', name = 'Slow mitigation', words = { 'slow mitigation' }, good = 'higher', matters = { 1, 1, 1, 1 },
      what = 'How much of a slow on you is shrugged off, in percent.', why = 'Mobs that slow you make you swing slower; this cuts that.' },
    -- hurting them
    { g = 'offense', name = 'Attack (ATK)', words = { 'attack', 'atk' }, good = 'higher', value = bonus('AttackBonus'), matters = { 2, 0, 3, 0 },
      what = 'How hard your melee hits land. From strength, the offense skill, gear and buffs.', why = 'More attack, bigger hits. The number EQmanager shows is the gear and effect bonus.',
      cap = 'Gear attack has a cap (250 on many EQEmu servers - a guess here, and your bonus can show more because buffs add on top).' },
    { g = 'offense', name = 'Offense', words = { 'offense' }, good = 'higher', matters = { 2, 0, 3, 0 },
      what = 'The offense skill\'s part of attack.', why = 'Rises with level up to its skill cap - train it if it is behind.' },
    { g = 'offense', name = 'Accuracy / To hit / Total to hit', words = { 'accuracy', 'to hit', 'total to hit' }, good = 'higher', value = bonus('AccuracyBonus'), matters = { 2, 0, 3, 0 },
      what = 'How often your hits land instead of missing. "To hit" is the base number, "total" counts every bonus; accuracy is the part from gear, AAs and spells.',
      why = 'Misses do nothing - more landed hits is more damage (and more threat for a tank).', cap = 'Gear accuracy has a cap (150 on many EQEmu servers - a guess here).' },
    { g = 'offense', name = 'Strikethrough', words = { 'strikethrough', 'strike through' }, good = 'higher', value = bonus('StrikeThroughBonus'), matters = { 2, 0, 3, 0 },
      what = 'The chance your hit gets through the mob\'s parry, riposte, block and dodge.', why = 'Mobs that dodge a lot are where this pays.', cap = 'Gear cap like Shielding (35 on many EQEmu servers - a guess here).' },
    { g = 'offense', name = 'Haste', words = { 'haste' }, good = 'higher', value = pool('Haste'), matters = { 3, 0, 3, 0 },
      what = 'How much faster you swing. Worn haste (gear) and spell haste (buffs) each have a cap and the best of each counts; bard "overhaste" goes on top.',
      why = 'More swings, more damage and more threat. One of the biggest numbers for melee and tanks. MacroQuest\'s number counts 100 as no haste.' },
    { g = 'offense', name = 'Min / Max hit', words = { 'min', 'max' }, good = 'higher', matters = { 2, 0, 3, 0 },
      what = 'Your smallest and biggest normal melee hit with the weapons you hold.', why = 'Shows your weapon damage before crits.' },
    { g = 'offense', name = 'Delay', words = { 'delay' }, good = 'lower', matters = { 2, 0, 3, 0 },
      what = 'Time between swings of your weapon (lower is faster).', why = 'Damage per second comes from damage divided by delay - a slower weapon has to hit harder.' },
    { g = 'offense', name = 'Count', words = { 'count' }, good = 'higher', matters = { 1, 0, 2, 0 },
      what = 'Melee attacks per round. -1 means the normal number for your class (double and triple attack add more).', why = 'Mostly fixed by class and level.' },
    { g = 'offense', name = 'Combat effects', words = { 'combat effects' }, good = 'higher', value = bonus('CombatEffectsBonus'), matters = { 2, 1, 3, 1 },
      what = 'Raises the chance your weapon and spell procs fire.', why = 'More procs, more damage (and more threat from tank procs).', cap = 'Gear cap (100 on many EQEmu servers - a guess here).' },
    { g = 'offense', name = 'Damage shield', words = { 'damage shield' }, good = 'higher', value = bonus('DamageShieldBonus'), matters = { 2, 0, 1, 0 },
      what = 'Damage dealt back to whatever hits you in melee.', why = 'Free damage on a tank that is hit a lot.' },
    -- spells
    { g = 'spells', name = 'Spell damage', words = { 'spell damage', 'spell dmg', 'spell' }, good = 'higher', value = bonus('SpellDamageBonus'), matters = { 1, 1, 0, 3 },
      what = 'Extra damage added to your damage spells. As a percent ("Spell: 100") it is how hard spells scale, 100 being normal.',
      why = 'Most of a caster\'s damage boost from gear. Low-level spells only get part of it.' },
    { g = 'spells', name = 'Heal amount', words = { 'heal amount', 'heal amt', 'heal' }, good = 'higher', value = bonus('HealAmountBonus'), matters = { 1, 3, 0, 0 },
      what = 'Extra healing added to your heals. As a percent ("Heal: 100") it is how heals scale, 100 being normal.', why = 'Bigger heals for the same mana.' },
    { g = 'spells', name = 'Clairvoyance', words = { 'clairvoyance' }, good = 'higher', value = bonus('ClairvoyanceBonus'), matters = { 0, 2, 0, 2 },
      what = 'A caster stat from later expansions that adds to spell effectiveness.', why = 'Usually 0 at this level of gear - nothing to chase yet.' },
    -- stats
    { g = 'stats', name = 'Strength (STR)', words = { 'strength', 'str' }, good = 'higher', value = stat('STR'), matters = { 2, 0, 3, 0 }, what = 'Melee damage (it feeds attack) and how much you can carry.', why = 'For melee and tanks.' },
    { g = 'stats', name = 'Stamina (STA)', words = { 'stamina', 'sta' }, good = 'higher', value = stat('STA'), matters = { 3, 2, 2, 2 }, what = 'Hit points, and some endurance.', why = 'More STA, more HP - the tank\'s main stat.' },
    { g = 'stats', name = 'Agility (AGI)', words = { 'agility', 'agi' }, good = 'higher', value = stat('AGI'), matters = { 3, 1, 2, 1 }, what = 'Avoiding hits, and some armor class. Very low agility makes you easier to hit.', why = 'For tanks above all.' },
    { g = 'stats', name = 'Dexterity (DEX)', words = { 'dexterity', 'dex' }, good = 'higher', value = stat('DEX'), matters = { 2, 0, 3, 0 }, what = 'How often weapon procs fire, and riposte, parry and block; also ranged hits.', why = 'For melee.' },
    { g = 'stats', name = 'Wisdom (WIS)', words = { 'wisdom', 'wis' }, good = 'higher', value = stat('WIS'), matters = { 1, 3, 0, 0 }, what = 'Mana for clerics, druids, shamans, paladins, rangers and beastlords.', why = 'Their mana pool.' },
    { g = 'stats', name = 'Intelligence (INT)', words = { 'intelligence', 'int' }, good = 'higher', value = stat('INT'), matters = { 0, 0, 0, 3 }, what = 'Mana for wizards, magicians, enchanters, necromancers and shadow knights.', why = 'Their mana pool.' },
    { g = 'stats', name = 'Charisma (CHA)', words = { 'charisma', 'cha' }, good = 'higher', value = stat('CHA'), matters = { 0, 0, 0, 1 }, what = 'Charm, lull and mez checks, and merchant prices.', why = 'For enchanters and bards; little for the rest.' },
    { g = 'stats', name = 'Heroic stats', words = { 'heroic' }, good = 'higher', matters = { 2, 2, 2, 2 },
      what = 'Extra stats from gear that count on top of the normal ones and are not stopped by the stat cap.', why = 'Each also adds a bonus of its own (heroic STA adds HP regen, heroic WIS mana regen...).' },
    { g = 'stats', name = 'Stat cap', words = { 'cap' }, good = '-',
      what = 'Normal stats stop counting at a cap (about 255 at this level on many EQEmu servers, raised by some AAs - a guess here).',
      why = 'Gear and buffs that push a stat above its cap do nothing for that stat - swap them for something you still need.' },
    -- resists
    { g = 'resists', name = 'Magic resist', words = { 'magic', 'mr' }, good = 'higher', value = res('svMagic'), matters = { 2, 2, 1, 2 }, what = 'The chance to resist (or take less from) magic spells - many nukes, stuns and charms.', why = 'Raid content leans on it.' },
    { g = 'resists', name = 'Fire resist', words = { 'fire', 'fr' }, good = 'higher', value = res('svFire'), matters = { 2, 2, 1, 2 }, what = 'Resisting fire spells and fire damage.', why = 'Dragons, fire zones.' },
    { g = 'resists', name = 'Cold resist', words = { 'cold', 'cr' }, good = 'higher', value = res('svCold'), matters = { 2, 2, 1, 2 }, what = 'Resisting cold spells and cold damage.', why = 'Ice zones and cold bosses.' },
    { g = 'resists', name = 'Poison resist', words = { 'poison', 'pr' }, good = 'higher', value = res('svPoison'), matters = { 2, 2, 1, 2 }, what = 'Resisting poison spells, and shrugging off poison damage over time.', why = 'Snakes, spiders and many raid DoTs.' },
    { g = 'resists', name = 'Disease resist', words = { 'disease', 'dr' }, good = 'higher', value = res('svDisease'), matters = { 2, 2, 1, 2 }, what = 'Resisting disease spells, and shrugging off disease damage over time.', why = 'Undead and plague mobs.' },
    { g = 'resists', name = 'Corruption resist', words = { 'corruption' }, good = 'higher', value = res('svCorruption'), matters = { 2, 2, 1, 2 },
      what = 'Resisting corruption spells - common in later raids.', why = 'Low on most toons (gear rarely adds it). Fine until a boss uses corruption.' },
    { g = 'resists', name = 'Physical resist', words = { 'physical' }, good = 'higher', matters = { 1, 1, 1, 1 }, what = 'Resisting physical (not magic) effects.', why = 'Rarely matters.' },
    { g = 'resists', name = 'Prismatic / Chromatic', words = { 'prismatic', 'chromatic' }, good = 'higher', value = function(r) local x = r.stats and r.stats.res or {}; if not x.svPrismatic then return nil end; return commas(x.svPrismatic) .. ' / ' .. commas(x.svChromatic) end, matters = { 1, 1, 1, 1 },
      what = 'Prismatic is the average of your resists; chromatic is your lowest one - what a mob aiming for your weak spot meets.', why = 'A quick look at how even your resists are.' },
    -- moving and aggro
    { g = 'moving', name = 'Run / Walk speed', words = { 'run', 'walk', 'speed' }, good = 'higher', matters = { 1, 1, 1, 1 }, what = 'How fast you move.', why = 'Run speed buffs (Spirit of Wolf, bard songs) raise it.' },
    { g = 'moving', name = 'Aggro range', words = { 'aggro' }, good = '-', what = 'How close something has to come before it attacks.', why = 'Shown for mobs; on you it is how far mobs notice you.' },
    { g = 'moving', name = 'Assist range', words = { 'assist' }, good = '-', what = 'How far a mob calls its friends for help.', why = 'Shown for mobs - why pulling one can bring three.' },
}

local MATTERS = { [3] = 'a lot', [2] = 'some', [1] = 'a little', [0] = 'not at all' }
local ROLEIDX = { tank = 1, healer = 2, melee = 3, caster = 4 }
function G.matters(term, role)
    if not term.matters or not role then return nil end
    local m = term.matters[ROLEIDX[role]]
    return m and MATTERS[m]
end

-- a word -> the terms it may be, best first: an exact name or word, then the longest
-- word it contains (short words like "str" only as whole words, so "strikethrough" is not strength)
function G.lookup(word)
    local w = tostring(word or ''):lower():gsub('^%s+', ''):gsub('%s+$', ''):gsub('%s+', ' ')
    if w == '' then return {} end
    local scored = {}
    for _, t in ipairs(G.terms) do
        local best = 0
        local names = { t.name:lower() }
        for _, x in ipairs(t.words or {}) do names[#names + 1] = x end
        for _, x in ipairs(names) do
            local sc = 0
            if x == w then sc = 1000
            elseif #x >= 4 and w:find(x, 1, true) then sc = 100 + #x
            elseif #x < 4 and (' ' .. w .. ' '):find('[^%a]' .. x .. '[^%a]') then sc = 100 + #x
            elseif #w >= 3 and x:find(w, 1, true) then sc = 50 - math.min(40, #x - #w) end
            if sc > best then best = sc end
        end
        if best > 0 then scored[#scored + 1] = { t = t, s = best } end
    end
    table.sort(scored, function(a, b) if a.s ~= b.s then return a.s > b.s end return a.t.name < b.t.name end)
    local out = {}
    for _, x in ipairs(scored) do out[#out + 1] = x.t end
    return out
end

return G
