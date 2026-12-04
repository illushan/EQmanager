-- lib/statsinfo.lua : what each stat means and what it does in game, in plain words, for the Toons tab.
-- General EverQuest knowledge for this era of the game (RoF2 client on an EQEmu server). Exact numbers
-- (caps, how much per point) depend on the server's own rules, so they are not stated here; where a line
-- is less certain it says "check this". #mystats is the server's own breakdown: its lines are matched to
-- these notes by keyword.
local S = {}

S.stats = {
    STR = { name = 'Strength', what = 'Melee damage and how much you can carry; it feeds your attack (ATK).' },
    STA = { name = 'Stamina', what = 'Hit points (and endurance): more STA, more HP.' },
    AGI = { name = 'Agility', what = 'Avoiding hits (dodge and avoidance), and some armor class; low AGI makes you easier to hit.' },
    DEX = { name = 'Dexterity', what = 'How often weapon effects proc, and riposte, parry and block; also ranged hits.' },
    WIS = { name = 'Wisdom', what = 'Mana for wisdom casters (cleric, druid, shaman, paladin, ranger, beastlord) and their mana regen.' },
    INT = { name = 'Intelligence', what = 'Mana for intelligence casters (wizard, magician, enchanter, necromancer, shadow knight, bard).' },
    CHA = { name = 'Charisma', what = 'Charm, lull and mez checks, and merchant prices.' },
}
S.heroic = 'Heroic stats count on top of the normal ones and are not stopped by the normal stat cap; each also gives an extra bonus of its own kind (heroic STA more HP and endurance, heroic WIS/INT more mana, heroic AGI more avoidance, heroic DEX more procs, heroic STR more damage). Check this: how much they give is set by the server.'
S.cap = 'Normal stats stop counting at a cap (raised by some AAs); gear and buffs above the cap do nothing until it rises. #mystats shows the values the server really uses.'

S.resists = {
    svMagic = { name = 'Magic', what = 'Chance to resist (or partly resist) magic-based spells - many nukes, stuns and roots.' },
    svFire = { name = 'Fire', what = 'Chance to resist fire spells and damage.' },
    svCold = { name = 'Cold', what = 'Chance to resist cold spells and damage.' },
    svPoison = { name = 'Poison', what = 'Chance to resist poison spells, and to shrug off poison DoTs.' },
    svDisease = { name = 'Disease', what = 'Chance to resist disease spells, and to shrug off disease DoTs.' },
    svCorruption = { name = 'Corruption', what = 'Chance to resist corruption spells - common in later raid content.' },
    svPrismatic = { name = 'Prismatic', what = 'The average of your resists.' },
    svChromatic = { name = 'Chromatic', what = 'Your lowest resist - what a mob aiming for your weak spot meets.' },
}

S.pools = {
    HP = { name = 'Hit points', what = 'How much damage you can take. From STA, gear and buffs.' },
    Mana = { name = 'Mana', what = 'What spells cost. From WIS or INT, gear and buffs.' },
    Endurance = { name = 'Endurance', what = 'What discs and combat abilities cost. From STR, STA, AGI and DEX, gear and buffs.' },
    AC = { name = 'Armor class', what = 'Less damage from each hit (mitigation) and fewer hits landing (avoidance). MacroQuest does not report it on this server - #mystats does.' },
    Attack = { name = 'Attack (ATK)', what = 'Melee offense: raises how hard your melee hits. MacroQuest does not report it here - #mystats does.' },
    Haste = { name = 'Haste', what = 'Faster melee swings. Worn haste and spell haste each have a cap and do not add past it; bard overhaste counts on top. MacroQuest reports the total.' },
}

S.regen = {
    HP = { name = 'HP regen', what = 'Hit points back every tick (6 seconds), more while sitting.' },
    Mana = { name = 'Mana regen', what = 'Mana back every tick, more while sitting (medding).' },
    Endurance = { name = 'Endurance regen', what = 'Endurance back every tick.' },
}

S.bonus = {
    HPBonus = { name = 'HP bonus', what = 'Extra hit points from gear and effects.' },
    ManaBonus = { name = 'Mana bonus', what = 'Extra mana from gear and effects.' },
    EnduranceBonus = { name = 'Endurance bonus', what = 'Extra endurance from gear and effects.' },
    AttackBonus = { name = 'Attack bonus', what = 'Extra attack (melee offense) from gear and effects.' },
    AttackSpeed = { name = 'Attack speed', what = 'How fast you swing, as MacroQuest counts it.' },
    CombatEffectsBonus = { name = 'Combat Effects', what = 'Raises the chance of weapon and spell procs.' },
    ShieldingBonus = { name = 'Shielding', what = 'Less damage taken from melee hits.' },
    SpellShieldBonus = { name = 'Spell Shield', what = 'Less damage taken from direct damage spells.' },
    DoTShieldBonus = { name = 'DoT Shielding', what = 'Less damage taken from damage-over-time spells.' },
    AvoidanceBonus = { name = 'Avoidance', what = 'More melee hits miss you.' },
    AccuracyBonus = { name = 'Accuracy', what = 'More of your melee hits land.' },
    StunResistBonus = { name = 'Stun Resist', what = 'More stuns fail on you - important for casters and tanks.' },
    StrikeThroughBonus = { name = 'Strikethrough', what = 'Your hits get through the mob\'s parry, riposte, block and dodge more often.' },
    DamageShieldBonus = { name = 'Damage Shield', what = 'Damage dealt back to whatever hits you in melee.' },
    DamageShieldMitigationBonus = { name = 'DS Mitigation', what = 'Less damage taken from a mob\'s damage shield when you hit it.' },
    HealAmountBonus = { name = 'Heal Amount', what = 'Extra healing added to your heals.' },
    SpellDamageBonus = { name = 'Spell Damage', what = 'Extra damage added to your damage spells.' },
    ClairvoyanceBonus = { name = 'Clairvoyance', what = 'A caster stat that adds to spell effectiveness. Check this: what it does on this server.' },
}

-- #mystats lines: the first keyword that matches explains the line
S.mystats = {
    { k = 'mitigation', what = 'How much each hit is reduced - the armor-class part that takes damage off.' },
    { k = 'avoidance', what = 'How often hits miss you - the armor-class part that makes them miss.' },
    { k = 'armor class', what = 'Armor class: mitigation (less per hit) plus avoidance (fewer hits).' },
    { k = 'ac', what = 'Armor class: mitigation (less per hit) plus avoidance (fewer hits).' },
    { k = 'attack', what = 'Melee offense: how hard your hits land. From STR, the offense skill, gear and buffs.' },
    { k = 'atk', what = 'Melee offense: how hard your hits land. From STR, the offense skill, gear and buffs.' },
    { k = 'haste', what = 'Faster melee swings; worn and spell haste have caps, bard overhaste adds on top.' },
    { k = 'regen', what = 'What comes back every tick (6 seconds).' },
    { k = 'hp', what = 'Hit points: from STA, gear and buffs.' },
    { k = 'mana', what = 'Mana: from WIS or INT, gear and buffs.' },
    { k = 'endur', what = 'Endurance: what discs and combat abilities cost.' },
    { k = 'accuracy', what = 'More of your hits land.' },
    { k = 'strikethrough', what = 'Hits that get through parry, riposte, block and dodge.' },
    { k = 'shield', what = 'Less damage taken (shielding: melee; spell shield: spells; DoT shielding: DoTs).' },
    { k = 'stun', what = 'Resisting stuns.' },
    { k = 'damage shield', what = 'Damage dealt back to attackers.' },
    { k = 'heal', what = 'Extra healing on your heals.' },
    { k = 'spell dmg', what = 'Extra damage on your damage spells.' },
    { k = 'spell damage', what = 'Extra damage on your damage spells.' },
    { k = 'combat effects', what = 'More procs.' },
    { k = 'crit', what = 'Critical hits: chance and how big they are.' },
    { k = 'resist', what = 'Chance to resist that kind of spell.' },
    { k = 'str', what = S.stats.STR.what }, { k = 'sta', what = S.stats.STA.what }, { k = 'agi', what = S.stats.AGI.what },
    { k = 'dex', what = S.stats.DEX.what }, { k = 'wis', what = S.stats.WIS.what }, { k = 'int', what = S.stats.INT.what },
    { k = 'cha', what = S.stats.CHA.what },
}
function S.explainLine(line)
    local l = ' ' .. tostring(line or ''):lower() .. ' '
    for _, m in ipairs(S.mystats) do
        if #m.k <= 3 then
            if l:find('[^%a]' .. m.k .. '[^%a]') then return m.what end
        elseif l:find(m.k, 1, true) then
            return m.what
        end
    end
    return nil
end

-- is a line from the 3 seconds after #mystats part of the readout (not chat or combat)?
local NOT_STATS = { ' tells ', ' says', ' shouts', ' auctions', 'out of character', ' begins to ', ' hits ', ' misses ', ' points of ',
    ' slashes ', ' crushes ', ' pierces ', ' bashes ', ' kicks ', ' bites ', ' has been slain', ' was slain', 'you have been ',
    ' experience', ' looted ', ' casts ', ' spell fizzles', ' is interrupted', ' resisted ', ' gains ', ' joins ', ' has left ' }
function S.isMystatsLine(line)
    if tostring(line or ''):match('^%s*%[') then return false end      -- [E3] and [MQ2] echoes
    local l = ' ' .. tostring(line or ''):lower() .. ' '
    for _, w in ipairs(NOT_STATS) do if l:find(w, 1, true) then return false end end
    return l:find('%d') ~= nil and (l:find(':', 1, true) ~= nil or l:find('=', 1, true) ~= nil)
end

-- the keys of a #mystats readout, as the server writes them ("Combat Stats | Accuracy: 175 Armor Class: 650 Attack: 1063")
S.mystatsKeys = {
    ['accuracy'] = 'Added chance to hit, from gear, AAs and spells.',
    ['armor class'] = 'The armor class the server counts.',
    ['mitigation armor class'] = 'The part of armor class that takes damage off each hit.',
    ['attack'] = 'Total attack (melee offense): how hard hits land.',
    ['avoidance'] = 'How often melee hits miss.',
    ['slow mitigation'] = 'How much of a slow is shrugged off (percent).',
    ['to hit'] = 'The base chance-to-hit number.',
    ['total to hit'] = 'Chance to hit with every bonus counted.',
    ['defense'] = 'The defense skill\'s part of avoiding hits.',
    ['total defense'] = 'Avoiding hits with every bonus counted.',
    ['offense'] = 'The offense skill\'s part of attack.',
    ['haste'] = 'Total attack speed, percent (worn and spell haste capped, bard overhaste on top).',
    ['health'] = 'Hit points now / most (percent).',
    ['regen'] = 'Hit points back every tick (6 seconds).',
    ['min'] = 'The smallest melee hit.', ['max'] = 'The biggest melee hit.',
    ['count'] = 'Melee attacks per round (-1: the normal number).',
    ['delay'] = 'Time between swings (lower is faster).',
    ['agility'] = S.stats.AGI.what, ['charisma'] = S.stats.CHA.what, ['dexterity'] = S.stats.DEX.what, ['intelligence'] = S.stats.INT.what,
    ['stamina'] = S.stats.STA.what, ['strength'] = S.stats.STR.what, ['wisdom'] = S.stats.WIS.what,
    ['cold'] = S.resists.svCold.what, ['disease'] = S.resists.svDisease.what, ['fire'] = S.resists.svFire.what, ['magic'] = S.resists.svMagic.what,
    ['poison'] = S.resists.svPoison.what, ['corruption'] = S.resists.svCorruption.what, ['physical'] = 'Resisting physical (non-magic) effects.',
    ['heal'] = 'Heal scaling, percent (100 = normal).', ['spell'] = 'Spell damage scaling, percent (100 = normal).',
    ['aggro'] = 'How close something must come before it aggroes.', ['assist'] = 'How far it calls for help.',
    ['run'] = 'Run speed.', ['walk'] = 'Walk speed.',
}
-- "Combat Stats | Accuracy: 175 Armor Class: 650" -> section 'Combat Stats', { {key, value}, ... }
function S.pairs(line)
    line = tostring(line or '')
    local section, rest = line:match('^([^|]+)|%s*(.*)$')
    if not section then section, rest = '', line end
    section = section:gsub('^%s+', ''):gsub('%s+$', '')
    local out = {}
    for key, value in rest:gmatch('([%a][%a %-]-):%s*([%-%d%.%%/,() ]-[%d%)%%])%f[%s%z]') do
        out[#out + 1] = { key = key:gsub('^%s+', ''):gsub('%s+$', ''), value = value:gsub('%s+$', '') }
    end
    return section, out
end
function S.explainKey(key)
    return S.mystatsKeys[tostring(key or ''):lower()]
end

S.timeNote = 'Cast, recast, duration and reuse come from the game on the toon that was scanned; 0 means instant or none.'

return S
