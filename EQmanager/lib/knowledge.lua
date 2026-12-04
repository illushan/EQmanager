-- lib/knowledge.lua : EQmanager's help database.
--   E3 ini sections, settings and tags come from the E3Next wiki (pages "Sectional Data"
--   and "Tag Data", Nov 2025), reworded. E3 commands come from the E3 hotkey sheet.
--   EverQuest social facts come from EverQuest's own help and player guides.
--   sure = false marks anything that is a guess or only seen in other players' inis:
--   the window shows those as "check this".
local K = {}

K.sources = 'E3Next wiki (Sectional Data, Tag Data), the E3 hotkey sheet, EverQuest and MacroQuest basics.'

---------------------------------------------------------------------------
-- E3 ini tags (the /Name|value parts after a spell, item, AA or disc)
---------------------------------------------------------------------------
K.tags = {
    -- seen in many players' working inis (yours, friends' teams and others) but not on the wiki pages EQmanager read:
    -- real E3Next tags, what each does exactly is marked "check this"
    AfterCastDelay = { what = 'Wait this long after the cast before E3 moves on.', example = '/AfterCastDelay|1000', value = 'milliseconds (check this)', sure = false, anywhere = true },
    AfterCastCompletedDelay = { what = 'Wait this long after the cast has fully finished before E3 moves on.', example = '/AfterCastCompletedDelay|500', value = 'milliseconds (check this)', sure = false, anywhere = true },
    AfterEventDelay = { what = 'Wait this long after the AfterEvent has run.', example = '/AfterEventDelay|1000', value = 'milliseconds (check this)', sure = false, anywhere = true },
    RecastDelay = { what = 'Do not cast it again until this long has passed.', example = '/RecastDelay|30s', value = 'a time (check this)', sure = false, anywhere = true },
    ExcludedClasses = { what = 'Do not cast it on these classes.', example = '/ExcludedClasses|WAR,PAL', value = 'class short names, by commas (check this)', sure = false, anywhere = true },
    TriggerSpell = { what = 'Tied to another spell: fire it when that one is used (check this).', example = '/TriggerSpell|Name', value = 'spell name (check this)', sure = false, anywhere = true },
    Gem = { what = 'The spell gem to memorize it in if it is not memorized yet.', example = '/Gem|3', value = 'number 1-12', sure = true },
    Ifs = { what = 'Only fire when the named If is true. The If is written in this ini\'s [Ifs] section (or the global Ifs file).', example = '/Ifs|NotInSafeZone', value = 'If name', sure = true },
    CheckFor = { what = 'Do NOT fire if the target already has this buff or debuff. Several names can be split by commas.', example = '/CheckFor|Infusion of Thunder', value = 'buff name(s)', sure = true },
    CastIf = { what = 'Only fire if the target HAS this buff or debuff.', example = '/CastIf|Malosinia', value = 'buff name', sure = true },
    HealPct = { what = 'Fire when the target\'s health is below this percent.', example = '/HealPct|60', value = 'percent', sure = true },
    HealthMax = { what = 'Stop the heal mid-cast if the target\'s health goes above this percent.', example = '/HealthMax|90', value = 'percent', sure = true },
    MinMana = { what = 'Only cast while your mana is at least this percent.', example = '/MinMana|40', value = 'percent', sure = true },
    MinEnd = { what = 'Only use it while your endurance is at least this percent.', example = '/MinEnd|10', value = 'percent', sure = true },
    PctAggro = { what = 'Use it once your threat on the mob is above this percent (good for threat-drop abilities).', example = '/PctAggro|80', value = 'percent', sure = true },
    NoAggro = { what = 'Do not use it while the mob is targeting you.', example = '/NoAggro', flag = true, sure = true },
    NoInterrupt = { what = 'Never cancel this cast to do something more urgent.', example = '/NoInterrupt', flag = true, sure = true },
    MaxTries = { what = 'Give up after this many tries and move on.', example = '/MaxTries|3', value = 'number', sure = true },
    MinDurationBeforeRecast = { what = 'Recast the buff when this many seconds are left on it.', example = '/MinDurationBeforeRecast|60', value = 'seconds', sure = true },
    BeforeSpell = { what = 'Cast this other spell first.', example = '/BeforeSpell|Languid Bite', value = 'spell name', sure = true },
    AfterSpell = { what = 'Cast this other spell right after.', example = '/AfterSpell|Group Shrink', value = 'spell name', sure = true },
    BeforeEvent = { what = 'Run an event from this ini\'s [Events] section first. Not for E3\'s own commands like /backoff.', example = '/BeforeEvent|WellBye', value = 'event name', sure = true },
    AfterEvent = { what = 'Run an event from this ini\'s [Events] section right after.', example = '/AfterEvent|Dismount', value = 'event name', sure = true },
    Reagent = { what = 'Only use it if you carry this item (arrows, components).', example = '/Reagent|CLASS 3 Wood Silver Tip Arrow', value = 'item name', sure = true },
    GoM = { what = 'Use it when Gift of Mana (a free-spell proc) is up.', example = '/GoM', flag = true, sure = true },
    Delay = { what = 'Wait this long between casts.', example = '/Delay|6s', value = 'time, e.g. 6s', sure = false },
    MinSick = { what = 'Cures: how many people must have the debuff before it fires.', example = '/MinSick|1', value = 'number', sure = true },
    Zone = { what = 'Only in these zones (short names, split by commas).', example = '/Zone|anguish,txevu', value = 'zone short names', sure = true },
    StackRequestTargets = { what = 'Stack Buff Request: the toons who can give this buff.', example = '/StackRequestTargets|Name1,Name2', value = 'names', sure = true },
    StackRecastDelay = { what = 'Stack Buff Request: how long to wait before asking again.', example = '/StackRecastDelay|60', value = 'seconds', sure = true },
    StackCheckInterval = { what = 'Stack Buff Request: how often to check you still have it.', example = '/StackCheckInterval|10', value = 'seconds', sure = true },
    StackRequestItem = { what = 'Stack Buff Request: the item to click, if the buff comes from one.', example = '/StackRequestItem|Item Name', value = 'item name', sure = true },
    CastType = { what = 'Tells E3 what kind of thing it is (Item, AA, Spell, Disc). CastType|Item goes on item clicks only, never on a spell or an AA.', example = '/CastType|Item', value = 'Item, AA, Spell or Disc', sure = true },
    Rotate = { what = 'Seen in other players\' nuke lines; not on the E3Next wiki list. Check before relying on it.', example = '/Rotate', flag = true, sure = false },
}

-- Which tags the wiki lists for each kind of section. Added to the wiki's lists: Gem where the wiki's
-- own examples or players' inis use it, MinMana on nukes (seen in players' nuke lines), and CastType
-- (the item-clicks rule). The ini check uses these lists, so an addition only means one less warning.
local HEAL = { 'Gem', 'HealPct', 'Ifs', 'MinMana', 'CheckFor', 'CastIf', 'HealthMax', 'BeforeSpell', 'AfterSpell', 'BeforeEvent', 'AfterEvent', 'Reagent', 'NoInterrupt', 'CastType' }
local NUKE = { 'Gem', 'Ifs', 'Delay', 'GoM', 'NoAggro', 'PctAggro', 'CastIf', 'MinMana', 'BeforeSpell', 'AfterSpell', 'BeforeEvent', 'AfterEvent', 'Reagent', 'NoInterrupt', 'CastType' }
local DOT = { 'Gem', 'Ifs', 'MaxTries', 'CheckFor', 'CastIf', 'BeforeSpell', 'AfterSpell', 'BeforeEvent', 'AfterEvent', 'Reagent', 'NoInterrupt', 'CastType' }
local OFFASSIST = { 'Gem', 'Ifs', 'MaxTries', 'CheckFor', 'CastIf', 'BeforeSpell', 'AfterSpell', 'BeforeEvent', 'AfterEvent', 'Reagent', 'NoInterrupt', 'MinDurationBeforeRecast', 'CastType' }
local MELEE = { 'Ifs', 'CastIf', 'CheckFor', 'PctAggro', 'MinEnd', 'BeforeSpell', 'AfterSpell', 'BeforeEvent', 'AfterEvent', 'Reagent' }
local BUFF = { 'Gem', 'Ifs', 'CheckFor', 'MinDurationBeforeRecast', 'MinEnd', 'BeforeSpell', 'AfterSpell', 'BeforeEvent', 'AfterEvent', 'Reagent', 'NoInterrupt', 'CastType',
    'StackRequestTargets', 'StackRecastDelay', 'StackCheckInterval', 'StackRequestItem' }
local LIFE = { 'Ifs', 'HealPct', 'BeforeSpell', 'AfterSpell', 'BeforeEvent', 'AfterEvent', 'NoInterrupt', 'CastType' }
local BURN = { 'Ifs', 'MaxTries', 'CheckFor', 'CastIf', 'BeforeSpell', 'AfterSpell', 'BeforeEvent', 'AfterEvent', 'Reagent', 'NoInterrupt', 'CastType' }
local PET = { 'Gem', 'Ifs', 'CheckFor', 'CastIf', 'HealPct', 'BeforeSpell', 'AfterSpell', 'BeforeEvent', 'AfterEvent', 'Reagent', 'NoInterrupt', 'CastType' }
local CURE = { 'CheckFor', 'MinSick', 'Zone', 'Gem' }

local ONOFF = { 'On', 'Off' }

---------------------------------------------------------------------------
-- E3 ini sections and their settings
--   spell = true: its lines name a spell, item, AA or disc (the line builder helps there)
---------------------------------------------------------------------------
K.sections = {
    { name = 'Misc', what = 'Everyday behaviour: medding, looting, food, anchoring.', keys = {
        { key = 'AutoMedBreak (On/Off)', default = 'Off', values = ONOFF, what = 'Sit and med when mana drops below the percent set in General Settings.' },
        { key = 'End MedBreak in Combat(On/Off)', default = 'Off', values = ONOFF, what = 'Stand up from medding to join a fight even if mana is not back yet.' },
        { key = 'Auto-Loot (On/Off)', default = 'Off', values = ONOFF, what = 'Loot after combat. Looting during combat is a General Settings option.' },
        { key = 'Autofood', default = 'Off', values = ONOFF, what = 'Eat and drink the Food= and Drink= items below.' },
        { key = 'Food', what = 'The food to eat (keeps stat food from being eaten).' },
        { key = 'Drink', what = 'The drink to drink.' },
        { key = 'Anchor (Char to Anchor to)', what = 'Stick to this toon: go fight (and loot, if on), then come back to it.' },
        { key = 'Remove Torpor After Combat', default = 'On', values = ONOFF, what = 'Click off Torpor when the fight ends.' },
        { key = 'Auto-Forage (On/Off)', default = 'Off', values = ONOFF, what = 'Forage by itself. [Cursor Delete] can bin the junk.' },
        { key = 'Dismount On Interrupt (On/Off)', default = 'On', values = ONOFF, what = 'Get off a mount when a cast must be interrupted for something more urgent.' },
        { key = 'Delay in MS After CastWindow Drops For Spell Completion', default = '0', what = 'Wait this many milliseconds after a cast before moving, so lag does not cancel the spell.' },
        { key = 'If FD stay down (true/false)', default = 'False', values = { 'True', 'False' }, what = 'Stay feigned when an assist command comes in.' },
    } },
    { name = 'Assist Settings', what = 'How the toon fights: melee or ranged, where it stands, how far away.', keys = {
        { key = 'Assist Type (Melee/Ranged/Off)', default = 'Melee', values = { 'Melee', 'AutoAttack', 'Ranged', 'Autofire', 'Off' },
          what = 'Melee: melee and stick. AutoAttack: melee, no moving. Ranged: shoot and stick. Autofire: shoot, no moving. Off: no moving or facing, only the ini.' },
        { key = 'Melee Stick Point', default = 'behind', values = { 'behind', 'behindonce', 'front', 'pin', '!front' },
          what = 'Where to stand: behind (keeps moving behind), behindonce (moves behind once), front (tanks), pin (the side), !front (anywhere but the front).' },
        { key = 'Delayed Strafe Enabled (On/Off)', default = 'On', values = ONOFF, what = 'Wait a moment before moving after the mob moves.' },
        { key = 'Melee Distance', default = 'MaxMelee', what = 'How far from the mob to stand. MaxMelee works out the furthest spot that still hits (25 to 33).' },
        { key = 'Ranged Distance', default = '100', what = 'For Ranged: how far to stay away. Clamped = anywhere from 30 to 200.' },
        { key = 'Auto-Assist Engage Percent', default = '98', what = 'With auto-assist on in General Settings: when THIS toon\'s target drops to this percent, it tells the others to assist. Many people use /assistme instead.' },
        { key = 'Back off on Enrage (On/Off)', default = 'Off', values = ONOFF, what = 'Stop attacking when the mob enrages.' },
        { key = 'Pet back off on Enrage (On/Off)', default = 'Off', values = ONOFF, what = 'Pull the pet back when the mob enrages.' },
        { key = 'Taunt(On/Off)', values = ONOFF, what = 'Taunt (tanks). Seen in other players\' inis.', sure = false },
        { key = 'SmartTaunt(On/Off)', values = ONOFF, what = 'Only taunt when needed. /e3smarttaunt on also sets it.', sure = false },
    } },
    { name = 'Melee Abilities', spell = true, tags = MELEE, what = 'Skills and discs used in melee, in order.', keys = {
        { key = 'Ability', what = 'A melee ability, skill or disc, e.g. Kick, Flying Kick.' },
    } },
    { name = 'Buffs', spell = true, tags = BUFF, what = 'Buffs on yourself, your bots and anyone who asks.', keys = {
        { key = 'Instant Buff', what = 'Self buffs that cast in under a tenth of a second; kept up in and out of combat.' },
        { key = 'Self Buff', what = 'Buffs you can cast on yourself; only out of combat.' },
        { key = 'Bot Buff', what = 'Buffs on your other toons, out of combat: Spell Name/ToonName.' },
        { key = 'Combat Buff', what = 'Buffs only during combat: Spell Name, or Spell Name/ToonName.' },
        { key = 'Group Buff', what = 'Despite the name: buffs anyone who says "Buff Me" or "Buff my Pet". /tgb on may be needed for people outside your group.' },
        { key = 'Pet Buff', what = 'Buffs on pets of toons in your bot network: Spell Name/PetOwner.' },
        { key = 'Group Buff Request', what = 'Ask someone running E3 outside your network for a buff: Buff/Name. Add an Ifs so it does not spam them.' },
        { key = 'Raid Buff Request', what = 'Like Group Buff Request, for raid buffs.' },
        { key = 'Stack Buff Request', what = 'Ask several toons for the same buff, first one free gives it (see the Stack... tags).' },
        { key = 'Cast Aura(On/Off)', values = ONOFF, what = 'Cast your class\'s best aura.' },
        { key = 'Cast Aura Combat (On/Off)', values = ONOFF, what = 'Recast the aura during combat. Seen in other players\' inis.', sure = false },
    } },
    { name = 'Nukes', spell = true, tags = NUKE, what = 'Damage spells, in order. Order matters: E3 fires the first one that is ready.', keys = {
        { key = 'Main', what = 'A nuke to cast on assist.' },
    } },
    { name = 'Stuns', spell = true, tags = NUKE, what = 'Stun spells, set up like nukes.', keys = { { key = 'Main', what = 'A stun.' } } },
    { name = 'PBAE', spell = true, tags = NUKE, what = 'Point-blank area spells. Off until /pbaeon.', keys = { { key = 'PBAE', what = 'A point-blank area spell.' } } },
    { name = 'DoTs on Assist', spell = true, tags = DOT, what = 'Damage-over-time spells cast as soon as an assist command comes.', keys = { { key = 'Main', what = 'A DoT.' } } },
    { name = 'DoTs on Command', spell = true, tags = DOT, what = 'DoTs that only run after /dotson (off by default).', keys = { { key = 'Main', what = 'A DoT.' } } },
    { name = 'Debuffs', spell = true, tags = DOT, what = 'Slows, tashes and other debuffs.', keys = {
        { key = 'Debuff on Assist', what = 'Cast as soon as an assist command comes.' },
        { key = 'Debuff on Command', what = 'Only after /debuffson (off by default).' },
    } },
    { name = 'Off Assist Spells', spell = true, tags = OFFASSIST, what = 'Spells put on every mob in your extended target list when an assist starts.', keys = {
        { key = 'Debuff on Assist', what = 'A spell for every mob on XTarget.' },
    } },
    { name = 'Dispel', spell = true, tags = DOT, what = 'Dispelling the target\'s buffs.', keys = {
        { key = 'Main', what = 'The dispel spell or item.' },
        { key = 'Ignore', what = 'A buff on the target to leave alone (one per line).' },
    } },
    { name = 'Life Support', spell = true, tags = LIFE, what = 'Top priority: saves YOUR life based on your health (self heals, mitigation, evasion).', keys = {
        { key = 'Life Support', what = 'Use with /HealPct|N: fires below N percent of your health.' },
    } },
    { name = 'Rez', spell = true, what = 'Resurrection.', keys = {
        { key = 'AutoRez', default = 'Off', values = ONOFF, what = 'Rez by itself, in and out of combat.' },
        { key = 'Auto Rez Spells', what = 'The rez used by AutoRez.' },
        { key = 'Rez Spells', what = 'The rez spells used by the rez commands (several for long cooldowns).' },
    } },
    { name = 'Burn', spell = true, tags = BURN, what = 'What /quickburns, /longburns and /fullburns fire.', keys = {
        { key = 'Quick Burn', what = 'Short-cooldown things, fired by /quickburns.' },
        { key = 'Long Burn', what = 'Long-cooldown things, fired by /longburns.' },
        { key = 'Full Burn', what = 'Everything for an all-out moment, fired by /fullburns.' },
    } },
    { name = 'Pets', spell = true, tags = PET, what = 'Your own pet.', keys = {
        { key = 'Pet Spell', what = 'The pet to summon.' },
        { key = 'Pet Heal', what = 'Heals for your pet, with /HealPct|N.' },
        { key = 'Pet Buff', what = 'Buffs for your pet (one per line).' },
        { key = 'Pet Mend (Pct)', what = 'Use Mend Companion when the pet drops below this percent.' },
        { key = 'Pet Taunt (On/Off)', default = 'On', values = ONOFF, what = 'Whether the pet taunts.' },
        { key = 'Pet Auto-Shrink (On/Off)', default = 'Off', values = ONOFF, what = 'Shrink the pet when summoned or illusioned.' },
        { key = 'Pet Summon Combat (On/Off)', default = 'Off', values = ONOFF, what = 'Resummon during combat if it dies.' },
        { key = 'Pet Buff Combat (On/Off)', default = 'On', values = ONOFF, what = 'Rebuff the pet during combat.' },
    } },
    { name = 'Cures', spell = true, tags = CURE, what = 'Curing debuffs. Order: RadiantCure, Cure, the Counters lines, CureAll.', keys = {
        { key = 'AutoRadiant (On/Off)', default = 'On', values = ONOFF, what = 'Use Radiant Cure when a RadiantCure line matches.' },
        { key = 'Cure', what = 'Cure one debuff on one toon: Spell/Toon/CheckFor|Debuff.' },
        { key = 'CureAll', what = 'Cure one debuff on anyone in the group: Spell/CheckFor|Debuff.' },
        { key = 'RadiantCure', what = 'Use Radiant Cure for this debuff when at least MinSick people have it.' },
        { key = 'CurseCounters', what = 'Catch-all: cure curse counters with this spell.' },
        { key = 'PoisonCounters', what = 'Catch-all: cure poison counters.' },
        { key = 'DiseaseCounters', what = 'Catch-all: cure disease counters.' },
        { key = 'CorruptedCounters', what = 'Catch-all: cure corruption counters.' },
        { key = 'CurseCountersIgnore', what = 'Do not cure curse counters while this debuff is on.' },
        { key = 'PoisonCountersIgnore', what = 'Do not cure poison counters while this debuff is on.' },
        { key = 'DiseaseCountersIgnore', what = 'Do not cure disease counters while this debuff is on.' },
    } },
    { name = 'Heals', spell = true, tags = HEAL, what = 'Healing: who gets healed first and with what.', keys = {
        { key = 'Who to Heal', what = 'Which lists to heal: Tanks/ImportantBots/XTargets/Pets/Party. Remove one to switch it off.' },
        { key = 'Who to HoT', what = 'The same, for the Heal Over Time Spell.' },
        { key = 'Tank', what = 'Your tank(s), healed first. Must be in your bot network.' },
        { key = 'Tank Heal', what = 'Heals for the tanks. Put the lowest /HealPct first.' },
        { key = 'Important Bot', what = 'Toons watched right after the tanks (healers, off-tanks).' },
        { key = 'Important Heal', what = 'Heals for the important bots.' },
        { key = 'Group Heal', what = 'Fires on the group\'s average missing health.' },
        { key = 'Number Of Injured Members For Group Heal', default = '3', what = 'How many must be hurt before a group heal.' },
        { key = 'Party Heal', what = 'Heals any group member, in your network or not.' },
        { key = 'Heal Over Time Spell', what = 'The HoT for the Who to HoT lists.' },
        { key = 'All Heal', what = 'Heals every bot in your network, grouped or not.' },
        { key = 'XTarget Heal', what = 'Heals people on your extended target window (outside your network).' },
        { key = 'Pet Owner', what = 'A bot whose pet you heal.' },
        { key = 'Pet Heal', what = 'The heal for those pets.' },
        { key = 'Emergency Heal', what = 'Cancels whatever is casting and heals now, below /HealPct: Spell/Toon/HealPct|N.' },
        { key = 'Emergency Group Heal', what = 'Cancels and fires when anyone drops below /HealPct.' },
    } },
    { name = 'Bando Buff', what = 'Swapping bandoliers depending on a buff or debuff (needs 3 bandoliers made in game).', keys = {
        { key = 'Enabled', default = 'On', values = ONOFF, what = 'Switch this on or off.' },
        { key = 'BuffName', what = 'The buff on you to watch.' },
        { key = 'DebuffName', what = 'The debuff on the mob to watch.' },
        { key = 'BandoNameWithBuff', what = 'Bandolier to use with the buff.' },
        { key = 'BandoNameWithoutBuff', what = 'Bandolier to use without it.' },
        { key = 'BandoNameWithoutDeBuff', what = 'Bandolier when the mob lacks the debuff.' },
    } },
    { name = 'Events', what = 'Your own named commands, run by /BeforeEvent, /AfterEvent or [EventLoop]: Name=/command.', keys = {} },
    { name = 'EventLoop', what = 'Conditions checked about once a second: EventName=condition. When true, that event from [Events] runs.', keys = {} },
    { name = 'Ifs', what = 'Named conditions used by /Ifs|Name: Name=${MacroQuest condition}.', keys = {} },
    { name = 'Startup Commands', what = 'Commands run when E3 starts. Seen in your inis.', keys = { { key = 'Command', what = 'A command run when E3 starts.' } }, sure = false },
    { name = 'Swap Items', what = 'Named weapon sets to swap to: Name=Item|slot/Item|slot.', keys = {}, sure = false },
    { name = 'Use Items', what = 'Items to click by name. Seen in other players\' inis.', keys = {}, sure = false },
    { name = 'Cursor Delete', what = 'Junk to destroy from your cursor (with Auto-Forage).', keys = {}, sure = false },
    { name = 'EventRegMatches', what = 'Chat text that fires an event: EventName=text to look for. The [Events] line with the same name says what to run. Turbo\'s loot hooks use it (Tloot=slain).', sure = false, keys = {} },
    { name = 'E3BotsPublishData (key/value)', what = 'Values this toon shares with the other bots: Name=${something}. Turbo shares the looter this way (GrpMainLooterName).', sure = false, keys = {} },
}

-- Class sections (for example [Paladin] Auto-Yaulp, [Cleric] Divine Arbitration) hold that class's own automation.
K.classSections = { Bard = true, Beastlord = true, Berserker = true, Cleric = true, Druid = true, Enchanter = true, Magician = true,
    Monk = true, Necromancer = true, Paladin = true, Ranger = true, Rogue = true, ['Shadow Knight'] = true, Shaman = true, Warrior = true, Wizard = true }

---------------------------------------------------------------------------
-- Commands, variables and tips (the Help tab, Commands, and the hotkey editor)
--   run = true: safe to run as written (no names or numbers to fill in)
---------------------------------------------------------------------------
K.commands = {
    { cat = 'E3: sending to toons', items = {
        { cmd = '/e3bcaa <command>', what = 'Every toon running E3 does it, you too.', example = '/e3bcaa /e3reload' },
        { cmd = '/e3bcga <command>', what = 'Everyone in your group does it, you too.', example = '/e3bcga /nav target' },
        { cmd = '/e3bcg <command>', what = 'Your group does it (without you).', example = '/e3bcg /sit' },
        { cmd = '/e3bct <toon> <command>', what = 'One toon does it.', example = '/e3bct Toonname /e3reload' },
        { cmd = '/nowcast <toon> "<spell>" <target id>', what = 'Make one toon cast a spell on a target right now.', example = '/nowcast Toonname "Spell Name" ${Target.ID}' },
    } },
    { cat = 'E3: moving', items = {
        { cmd = '/followme', what = 'Group follows you.', run = true },
        { cmd = '/followoff', what = 'Group stops following.', run = true },
        { cmd = '/chaseme', what = 'Follow using navigation (needs MQ2Nav).', run = true },
        { cmd = '/chaseme off', what = 'Stop chasing.', run = true },
        { cmd = '/mtm', what = 'Move to me.', run = true },
        { cmd = '/anchoron', what = 'Set a camp spot the group returns to.', run = true },
        { cmd = '/anchoroff', what = 'Clear the camp spot.', run = true },
        { cmd = '/rtz', what = 'Everyone runs through a zone line.', run = true },
        { cmd = '/clickit', what = 'Everyone clicks the nearest door or device.', run = true },
    } },
    { cat = 'E3: fighting', items = {
        { cmd = '/assistme', what = 'Everyone assists your target.', run = true },
        { cmd = '/backoff', what = 'Everyone stops attacking.', run = true },
        { cmd = '/cleartargets', what = 'Kill everything on extended targets, starting with yours.', run = true },
        { cmd = '/dotson', what = 'DoTs on Command: on.', run = true },
        { cmd = '/dotsoff', what = 'DoTs on Command: off.', run = true },
        { cmd = '/debuffson', what = 'Debuffs on Command: on.', run = true },
        { cmd = '/debuffoff', what = 'Debuffs on Command: off.', run = true },
        { cmd = '/pbaeon', what = 'Point-blank area spells on.', run = true },
        { cmd = '/pbaeoff', what = 'Point-blank area spells off.', run = true },
        { cmd = '/quickburns', what = 'Fire every Quick Burn line.', run = true },
        { cmd = '/longburns', what = 'Fire every Long Burn line.', run = true },
        { cmd = '/fullburns', what = 'Fire every Full Burn line.', run = true },
        { cmd = '/tgb on', what = 'Let Group Buff reach people outside your group.', run = true },
    } },
    { cat = 'E3: utility', items = {
        { cmd = '/e3reload', what = 'Reload this toon\'s ini.', run = true },
        { cmd = '/e3p', what = 'Pause or resume E3 on this toon.', run = true },
        { cmd = '/e3config', what = 'E3\'s own ini editor.', run = true },
        { cmd = '/e3varset <Name> true|false', what = 'Set an E3 switch your inis check.', example = '/e3varset MySwitch true' },
        { cmd = '/e3botreport', what = 'Group health, mana and AA summary.', run = true },
        { cmd = '/buffme', what = 'Your bots buff you.', run = true },
        { cmd = '/dropinvis', what = 'Drop invisibility on everyone.', run = true },
    } },
    { cat = 'EverQuest', items = {
        { cmd = '/pause <tenths>, <command>', what = 'In a social: wait, then do the command. 10 = one second.', example = '/pause 5, /attack on' },
        { cmd = '/target <name>', what = 'Target someone by name.', example = '/target Toonname' },
        { cmd = '/assist <name>', what = 'Target what that person is targeting.', example = '/assist Tankname' },
        { cmd = '/attack on', what = 'Turn melee on.', run = true },
        { cmd = '/attack off', what = 'Turn melee off.', run = true },
        { cmd = '/cast <gem>', what = 'Cast the spell in that gem (1-12).', example = '/cast 1' },
        { cmd = '/alt activate <number>', what = 'Use an AA by its number.', example = '/alt activate 1215' },
        { cmd = '/disc <name>', what = 'Use a discipline by name.', example = '/disc Fortitude Discipline' },
        { cmd = '/doability <name or slot>', what = 'Use a skill (Kick, Taunt...) by name or ability slot.', example = '/doability Taunt' },
        { cmd = '/stand', what = 'Stand up.', run = true },
        { cmd = '/sit', what = 'Sit down.', run = true },
        { cmd = '/stopsong', what = 'Bards: stop singing.', run = true },
        { cmd = '/pet attack', what = 'Send your pet in.', run = true },
        { cmd = '/pet back off', what = 'Pull your pet back.', run = true },
        { cmd = '/hidecorpse all', what = 'Hide all corpses.', run = true },
        { cmd = '/g <text>', what = 'Say something in group chat. %T is your target, %M your pet.', example = '/g Incoming %T!' },
        { cmd = '/camp desktop', what = 'Camp out to the desktop.', example = '/camp desktop' },
    } },
    { cat = 'MacroQuest', items = {
        { cmd = '/lua run <name>', what = 'Start a Lua tool.', example = '/lua run EQmanager' },
        { cmd = '/lua stop <name>', what = 'Stop a Lua tool.', example = '/lua stop ezburns' },
        { cmd = '/mac <name>', what = 'Start a macro.', example = '/mac mymacro' },
        { cmd = '/endmac', what = 'End the running macro.', run = true },
        { cmd = '/plugin <name> load', what = 'Load a plugin.', example = '/plugin MQ2Nav load' },
        { cmd = '/echo <text>', what = 'Print a line in your MQ chat window.', example = '/echo ${Target.Name}' },
        { cmd = '/timed <tenths> <command>', what = 'Run a command after a delay (10 = one second). Works where /pause does not.', example = '/timed 20 /attack on' },
        { cmd = '/noparse <command>', what = 'Send a command without filling in ${...} first.', example = '/noparse /e3bcaa /echo ${Me.Name}' },
        { cmd = '/if (<condition>) <command>', what = 'Run a command only when the condition is true.', example = '/if (${Target.ID}) /attack on' },
        { cmd = '/nav target', what = 'Walk to your target (needs MQ2Nav).', run = true },
        { cmd = '/nav stop', what = 'Stop walking.', run = true },
        { cmd = '/useitem "<item>"', what = 'Click an item by name.', example = '/useitem "Shrink Tube"' },
        { cmd = '/aa act <name>', what = 'Use an AA by its name.', example = '/aa act Mass Group Buff' },
    } },
}

K.variables = {
    { name = '${Target.ID}', what = 'Your target\'s number (for /nowcast, /target id).' },
    { name = '${Target.Name}', what = 'Your target\'s name.' },
    { name = '${Target.PctHPs}', what = 'Your target\'s health percent.' },
    { name = '${Me.Name}', what = 'This toon\'s name.' },
    { name = '${Me.PctHPs}', what = 'Your health percent.' },
    { name = '${Me.PctMana}', what = 'Your mana percent.' },
    { name = '${Me.Pet.ID}', what = 'Your pet\'s number (0 when you have none).' },
    { name = '${Group.Member[1].Name}', what = 'The first person in your group after you.' },
    { name = '${Zone.ShortName}', what = 'The zone you are in, short name (poknowledge...).' },
    { name = '%T', what = 'In an EverQuest social: your target\'s name.' },
    { name = '%M', what = 'In an EverQuest social: your pet\'s name.' },
}

K.tips = {
    { title = 'Socials (EverQuest hotkeys)', text = 'There are 10 pages of 12 socials. Each has a name and 5 lines. Open them in game with the Actions window (Ctrl+A), Socials tab; right-click one to edit it, and drag it onto a hotbar.' },
    { title = 'Pausing inside a social', text = 'Start a line with /pause 5, and then the command: the game waits half a second first. Use it between casts so each one lands.' },
    { title = 'Edit socials while logged out', text = 'EverQuest reads a toon\'s socials when it logs in and writes its own copy when it camps. Camp the toon first, save here, then log it back in.' },
    { title = 'Where socials are saved', text = 'In the EverQuest folder, in <Name>_<server>.ini, under [Socials], as Page#Button#Name, Color and Line1 to Line5.' },
    { title = 'Social or ButtonMaster button?', text = 'A social lives in EverQuest and works on a hotbar and with a key. A ButtonMaster button lives in MacroQuest, can run any number of lines, but /pause does not work there - use /timed instead.' },
    { title = 'One action per line', text = 'Each social line does one thing. Long lines may be cut off, so keep them short.' },
    { title = 'Sending a hotkey to every toon', text = 'Put /e3bcaa (everyone) or /e3bcga (your group) in front of a command to run it on the others, e.g. /e3bcga /useitem "Shrink Tube".' },
}

---------------------------------------------------------------------------
-- Lookups
---------------------------------------------------------------------------
-- for matching only: lower case, no spaces ("Taunt(On/Off)" and "Taunt (On/Off)" are the same key)
local function norm(s) return (tostring(s or ''):lower():gsub('%s+', '')) end
K.norm = norm

local bySection, byKey = nil, nil
local function build()
    if bySection then return end
    bySection, byKey = {}, {}
    for _, sec in ipairs(K.sections) do
        bySection[norm(sec.name)] = sec
        byKey[norm(sec.name)] = {}
        for _, k in ipairs(sec.keys or {}) do byKey[norm(sec.name)][norm(k.key)] = k end
    end
end

function K.section(name)
    build()
    return bySection[norm(name)]
end

-- old-style numbered keys (Ability#1) count as their base key
function K.key(sectionName, key)
    build()
    local list = byKey[norm(sectionName)]
    if not list then return nil end
    return list[norm(key)] or list[norm((tostring(key):gsub('#%d+$', '')))]
end

function K.isClassSection(name)
    return K.classSections[tostring(name)] == true
end

-- Split an E3 line into its name and its parts:
--   "Spell Name/Gem|3/Ifs|Named/NoInterrupt/Toonname"
--   -> name = "Spell Name", tags = { {k='Gem',v='3'}, {k='Ifs',v='Named'}, {k='NoInterrupt'} }, others = { 'Toonname' }
function K.parseLine(value)
    local parts = {}
    for p in (tostring(value or '') .. '/'):gmatch('([^/]*)/') do parts[#parts + 1] = p end
    local out = { name = (parts[1] or ''):gsub('^%s+', ''):gsub('%s+$', ''), tags = {}, others = {} }
    for i = 2, #parts do
        local p = parts[i]:gsub('^%s+', ''):gsub('%s+$', '')
        if p ~= '' then
            local k, v = p:match('^([^|]+)|(.*)$')
            if k then
                out.tags[#out.tags + 1] = { k = k, v = v }
            else
                local known = nil
                for tk, t in pairs(K.tags) do
                    if tk:lower() == p:lower() and t.flag then known = tk end
                end
                if known then out.tags[#out.tags + 1] = { k = known } else out.others[#out.others + 1] = p end
            end
        end
    end
    return out
end

function K.joinLine(parsed)
    local s = parsed.name or ''
    for _, o in ipairs(parsed.others or {}) do s = s .. '/' .. o end
    for _, t in ipairs(parsed.tags or {}) do
        s = s .. '/' .. t.k .. (t.v ~= nil and ('|' .. t.v) or '')
    end
    return s
end

function K.tag(name)
    for tk, t in pairs(K.tags) do
        if tk:lower() == tostring(name):lower() then return tk, t end
    end
    return nil
end

return K
