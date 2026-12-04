-- lib/classvalue.lua : what each stat, effect and focus is worth to each class - for weighing upgrades.
-- These are judgements from how the classes play in this era of EverQuest (RoF2 client, EQEmu server),
-- not numbers from the server: they rank things, they do not promise exact gains. Weights are per point,
-- in "HP-equivalents": 1 = worth about as much as 1 hit point to that class.
local C = {}

-- what one point of each is worth to a class that cares about it fully (weight 1)
C.BASE = {
    HP = 1, Mana = 1, Endurance = 0.6, AC = 6, Attack = 4, Haste = 40,
    HPRegen = 25, ManaRegen = 30, EnduranceRegen = 15,
    Shielding = 35, SpellShield = 30, DoTShielding = 20, StrikeThrough = 30, StunResist = 18,
    CombatEffects = 25, Avoidance = 20, Accuracy = 18, DamShield = 2, Clairvoyance = 12,
    HealAmount = 4, SpellDamage = 4,
    STR = 3, STA = 3, AGI = 3, DEX = 3, WIS = 3, INT = 3, CHA = 2,
    HeroicSTR = 10, HeroicSTA = 12, HeroicAGI = 10, HeroicDEX = 10, HeroicWIS = 12, HeroicINT = 12, HeroicCHA = 5,
    svMagic = 1.5, svFire = 1.5, svCold = 1.5, svPoison = 1.5, svDisease = 1.5, svCorruption = 1.5,
    weapon = 600,    -- per point of damage / delay x 10 (melee ratio)
}
-- a focus: worth this much per percent of effect, before the class's own weight
C.FOCUS = { damage = 120, heal = 120, casttime = 90, duration = 60, manacost = 90, hate = 70, petpower = 60, range = 15, resist = 40, stuntime = 20, reagent = 5 }
C.FOCUS_NAMES = { damage = 'spell damage', heal = 'healing', casttime = 'casting speed', duration = 'buff and DoT duration', manacost = 'mana cost',
    hate = 'hate (aggro)', petpower = 'pet power', range = 'spell range', resist = 'resist chance', stuntime = 'stun time', reagent = 'reagent use' }

local MELEE = { STR = 1, DEX = 1, AGI = 0.8, STA = 1, HP = 1, Endurance = 1, Attack = 1.3, Haste = 1.4, Accuracy = 1.3, StrikeThrough = 1.1,
    CombatEffects = 1.1, AC = 0.5, Avoidance = 0.7, Shielding = 0.6, HeroicSTR = 1.3, HeroicDEX = 1.1, HeroicSTA = 1, HeroicAGI = 0.8,
    weapon = 1.4, EnduranceRegen = 1, HPRegen = 0.6, StunResist = 0.5, DoTShielding = 0.5, SpellShield = 0.5 }
local TANK = { HP = 1.4, AC = 1.8, STA = 1.3, AGI = 1, STR = 0.8, DEX = 0.7, Endurance = 0.8, Attack = 0.8, Haste = 1, Shielding = 1.5,
    Avoidance = 1.5, Accuracy = 0.9, StrikeThrough = 0.7, StunResist = 1.2, SpellShield = 1.1, DoTShielding = 1, HPRegen = 1.2,
    HeroicSTA = 1.5, HeroicAGI = 1.2, HeroicSTR = 0.8, HeroicDEX = 0.6, weapon = 0.6, CombatEffects = 0.6 }
local PRIEST = { HP = 1, Mana = 1.4, WIS = 1.3, STA = 0.7, AC = 0.5, HealAmount = 1.8, ManaRegen = 1.6, Clairvoyance = 1, SpellShield = 0.9,
    StunResist = 1.1, DoTShielding = 0.7, HeroicWIS = 1.5, HeroicSTA = 1, HPRegen = 0.6, Haste = 0.1 }
local CASTER = { HP = 1, Mana = 1.4, INT = 1.3, STA = 0.6, AC = 0.4, SpellDamage = 1.8, ManaRegen = 1.6, Clairvoyance = 1, StunResist = 1,
    SpellShield = 0.9, DoTShielding = 0.6, HeroicINT = 1.5, HeroicSTA = 0.9, Haste = 0.05 }
local function mix(a, b) local t = {}; for k, v in pairs(a) do t[k] = v end; for k, v in pairs(b or {}) do t[k] = v end; return t end

C.CLASSES = {
    WAR = { role = 'tank', name = 'Warrior', w = mix(TANK, { HP = 1.5, AC = 2 }), focus = { hate = 1.6 },
        why = 'Holds the mob: armor class, hit points and heroic stamina come first, then shielding, avoidance and stun resist. Hate focus keeps aggro.' },
    PAL = { role = 'tank', name = 'Paladin', w = mix(TANK, { Mana = 0.5, WIS = 0.5, HeroicWIS = 0.5, HealAmount = 0.6, ManaRegen = 0.4 }),
        focus = { hate = 1.5, heal = 0.6, manacost = 0.4, casttime = 0.4, duration = 0.4 },
        why = 'Your main tank: armor class, hit points, heroic stamina, shielding and avoidance; hate focus keeps aggro. Wisdom, mana and heal focus matter less than for a priest - only for its own heals and stuns.' },
    SHD = { role = 'tank', name = 'Shadow Knight', w = mix(TANK, { Mana = 0.5, INT = 0.5, HeroicINT = 0.5, SpellDamage = 0.5 }),
        focus = { hate = 1.5, damage = 0.6, manacost = 0.4, duration = 0.4 },
        why = 'Tank: armor class, hit points, heroic stamina, shielding, avoidance; hate focus. Intelligence and spell damage help its lifetaps and DoTs.' },
    CLR = { role = 'healer', name = 'Cleric', w = PRIEST, focus = { heal = 2, manacost = 1.6, casttime = 1.6, duration = 0.8, range = 0.3 },
        why = 'Your main healer: mana, wisdom (up to its cap), heroic wisdom, heal amount and mana regen; heal, mana-cost and casting-speed focus. Melee stats and haste do almost nothing.' },
    DRU = { role = 'healer', name = 'Druid', w = mix(PRIEST, { SpellDamage = 1 }), focus = { heal = 1.5, damage = 1, manacost = 1.5, casttime = 1.3, duration = 1 },
        why = 'Heals and nukes: mana, wisdom, heroic wisdom, heal amount, spell damage; heal and damage focus, mana cost and casting speed.' },
    SHM = { role = 'healer', name = 'Shaman', w = mix(PRIEST, { SpellDamage = 0.9, Haste = 0.15 }), focus = { heal = 1.4, duration = 1.6, manacost = 1.5, casttime = 1, damage = 0.9 },
        why = 'Slows, buffs, heals and DoTs: mana, wisdom, heroic wisdom, heal amount; buff duration and mana-cost focus count most, then heal and damage. Worn haste matters little.' },
    RNG = { role = 'melee', name = 'Ranger', w = mix(MELEE, { DEX = 1.2, Mana = 0.4, WIS = 0.4 }), focus = { damage = 0.4, manacost = 0.3 },
        why = 'Melee and archery: dexterity, strength, attack, haste, accuracy and procs; a little mana for its spells.' },
    ROG = { role = 'melee', name = 'Rogue', w = mix(MELEE, { DEX = 1.4, Accuracy = 1.5, Attack = 1.5, HeroicDEX = 1.4 }), focus = {},
        why = 'Damage from behind: dexterity, strength, attack, haste, accuracy, strikethrough, procs and weapon damage-to-delay. Armor class matters little; no spell focus.' },
    MNK = { role = 'melee', name = 'Monk', w = mix(MELEE, { AGI = 1.2, Avoidance = 1.1, AC = 0.6 }), focus = {},
        why = 'Hand-to-hand damage and pulling: agility, dexterity, strength, attack, haste, avoidance.' },
    BRD = { role = 'support', name = 'Bard', w = mix(MELEE, { CHA = 1, Mana = 0.5, INT = 0.4, AC = 0.6, Haste = 1 }), focus = { duration = 1, manacost = 0.3 },
        why = 'Songs for the whole group (haste, regen, resists, damage): charisma for its charms and mez, then melee stats. Its instrument mods (not read by EQmanager yet) matter most of all.' },
    BER = { role = 'melee', name = 'Berserker', w = mix(MELEE, { STR = 1.4, HeroicSTR = 1.5, Attack = 1.6, weapon = 1.6 }), focus = {},
        why = 'Two-handed damage: strength, heroic strength, attack, haste, accuracy, strikethrough, procs and its weapon\'s damage-to-delay. No spell focus.' },
    BST = { role = 'melee', name = 'Beastlord', w = mix(MELEE, { WIS = 0.6, Mana = 0.6, HeroicWIS = 0.5 }), focus = { petpower = 1.5, duration = 0.6, heal = 0.3 },
        why = 'Melee with a warder: melee stats, haste, attack; pet power focus; some wisdom and mana.' },
    WIZ = { role = 'caster', name = 'Wizard', w = CASTER, focus = { damage = 2, manacost = 1.5, casttime = 1.3, resist = 1, range = 0.5 },
        why = 'Nukes: mana, intelligence, heroic intelligence, spell damage, mana regen; damage, mana-cost and casting-speed focus.' },
    MAG = { role = 'caster', name = 'Magician', w = CASTER, focus = { damage = 1.8, petpower = 1.5, manacost = 1.5, casttime = 1 },
        why = 'Nukes and a pet: intelligence, mana, spell damage; damage and pet-power focus.' },
    ENC = { role = 'caster', name = 'Enchanter', w = mix(CASTER, { CHA = 0.8, SpellDamage = 0.6 }), focus = { duration = 2, manacost = 1.5, casttime = 1.3, resist = 1, damage = 0.5 },
        why = 'Mez, slow, haste and mana for the group: intelligence, mana, charisma; duration focus above all, then mana cost and casting speed.' },
    NEC = { role = 'caster', name = 'Necromancer', w = CASTER, focus = { damage = 1.8, duration = 1.5, manacost = 1.5, petpower = 1 },
        why = 'DoTs and a pet: intelligence, mana, spell damage; damage and duration focus.' },
}
local FULL = { warrior = 'WAR', paladin = 'PAL', ['shadow knight'] = 'SHD', cleric = 'CLR', druid = 'DRU', shaman = 'SHM', ranger = 'RNG',
    rogue = 'ROG', monk = 'MNK', bard = 'BRD', berserker = 'BER', beastlord = 'BST', wizard = 'WIZ', magician = 'MAG', enchanter = 'ENC', necromancer = 'NEC' }
function C.short(class)
    local c = tostring(class or '')
    if C.CLASSES[c:upper()] then return c:upper() end
    return FULL[c:lower()]
end
function C.of(class)
    local c = tostring(class or '')
    return C.CLASSES[c:upper()] or C.CLASSES[FULL[c:lower()] or ''] or nil
end
-- the weight of one point of a stat for a class (0 = no use to it)
function C.weight(prof, stat)
    if not prof then return 0 end
    if stat:find('^sv') then return 1 end           -- resists count for everyone (raised where one is weak)
    return prof.w[stat] or 0
end

-- what the group as a whole gets from each class (for "how it fits your group")
C.SYNERGY = {
    tank = 'Takes the hits: the group\'s survival rests on its armor class, hit points and aggro.',
    healer = 'Keeps everyone up: its mana and heal power decide how long fights can go.',
    melee = 'Damage: haste, attack and accuracy turn straight into faster kills.',
    caster = 'Damage or control from range: mana and spell power decide how much it can do.',
    support = 'Makes everyone better: its songs and buffs lift the whole group.',
}

return C
