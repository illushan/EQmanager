-- lib/statsinfo.lua : what each stat means and what it does in game, in plain words, for the Toons tab.
-- General EverQuest knowledge for this era of the game (RoF2 client on an EQEmu server). Exact numbers
-- (caps, how much per point) depend on the server's own rules, so they are not stated here; where a line
-- is less certain it says "check this".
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
S.cap = 'Normal stats stop counting at a cap (raised by some AAs); gear and buffs above the cap do nothing until it rises.'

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
    AC = { name = 'Armor class', what = 'Less damage from each hit (mitigation) and fewer hits landing (avoidance). MacroQuest does not report it on this server; the inventory window in game shows it.' },
    Attack = { name = 'Attack (ATK)', what = 'Melee offense: raises how hard your melee hits. MacroQuest does not report the total here; the attack bonus from gear is in Bonuses.' },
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

S.timeNote = 'Cast, recast, duration and reuse come from the game on the toon that was scanned; 0 means instant or none.'

return S
