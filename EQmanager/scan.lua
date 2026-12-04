--[[
  scan.lua - one toon looks at what it can use and saves it for the
  Database tab, then stops by itself. Nothing in the game changes.

    /lua run EQmanager/scan            on one toon
    the Database tab's scan button     on everyone in "Send to"

  It writes <dump folder>\Scans\<Name>.lua (the dump folder is set in the
  Folders tab; the usual one is <MacroQuest>\config\EQmanager dumps) with:
    - for the Toons tab: every stat now (buffs included), its naked base, what
      the gear gives (augments too) and the rest (buffs and AAs); heroic stats,
      resists, regen and every bonus MacroQuest reports; AA points spent and
      unspent and every AA owned (rank, reuse, its spell's cast, duration and
      description); every spell and disc with level, cost, cast, recast,
      duration, target and school; skills with their caps; buffs and songs with
      time left; clicky cast and recast; and the #mystats text (sent as
      /say #mystats, captured for 3 seconds - EQmanager's settings can turn it off);
    - the whole inventory for the Inventory tab: worn slots, bags and what is
      in them, the bank and shared bank, coin and free slots - each item with
      its icon, stack, NO DROP / LORE and its AC, HP and mana;
    - every worn or carried item that has a click effect (bank items are
      left out: E3 cannot use them);
    - every disc in the toon's disc list;
    - the spells memorized right now, and every spell in the spellbook (for
      the E3 ini editor's suggestions and checks).
  Each new scan of a toon replaces its old file.
]]

local mq = require('mq')

local function safe(f)
    local ok, v = pcall(f)
    if ok then return v end
    return nil
end

local function text(v)
    if v == nil then return '' end
    local s = tostring(v)
    if s == 'NULL' then return '' end
    return s
end

local name = text(safe(function() return mq.TLO.Me.CleanName() end))
if name == '' then
    print('\ar[EQmanager scan]\ax not in game - nothing scanned.')
    return
end

local out = {
    version = 5,
    name = name,
    class = text(safe(function() return mq.TLO.Me.Class.Name() end)),
    level = tonumber(safe(function() return mq.TLO.Me.Level() end)) or 0,
    server = text(safe(function() return mq.TLO.EverQuest.Server() end)),
    time = os.date('%Y-%m-%d %H:%M:%S'),
    items = {},
    discs = {},
    gems = {},
    book = {},
    numGems = 0,
    icons = {},       -- 'item|name' / 'disc|name' / 'spell|name' -> the game's icon number (for Use bars)
}

-- Items with a click effect: worn slots 0-22, carried bags 23-32 and what is in them.
local seen = {}
local function addItem(item, where)
    local itemName = text(safe(function() return item.Name() end))
    if itemName == '' or seen[itemName:lower()] then return end
    local effect = text(safe(function() return item.Clicky.Spell.Name() end))
    if effect == '' then effect = text(safe(function() return item.Clicky() end)) end
    if effect ~= '' then
        seen[itemName:lower()] = true
        local icon = tonumber(safe(function() return item.Icon() end)) or 0
        out.items[#out.items + 1] = { name = itemName, effect = effect, where = where, icon = icon }
        if icon > 0 then out.icons['item|' .. itemName:lower()] = icon end
    end
end

for slot = 0, 32 do
    local item = mq.TLO.Me.Inventory(slot)
    if text(safe(function() return item() end)) ~= '' then
        addItem(item, slot <= 22 and 'worn' or 'carried')
        local size = tonumber(safe(function() return item.Container() end)) or 0
        for j = 1, size do
            local inside = item.Item(j)
            if text(safe(function() return inside() end)) ~= '' then addItem(inside, 'in a bag') end
        end
    end
end

-- Discs, in the order of the disc window.
for i = 1, 300 do
    local disc = text(safe(function() return mq.TLO.Me.CombatAbility(i).Name() end))
    if disc == '' then break end
    out.discs[#out.discs + 1] = disc
    local icon = tonumber(safe(function() return mq.TLO.Spell(disc).SpellIcon() end)) or 0
    if icon > 0 then out.icons['disc|' .. disc:lower()] = icon end
end

-- Spells memorized right now.
local gems = tonumber(safe(function() return mq.TLO.Me.NumGems() end)) or 8
out.numGems = gems
for i = 1, gems do
    local spell = text(safe(function() return mq.TLO.Me.Gem(i).Name() end))
    if spell ~= '' then
        out.gems[#out.gems + 1] = { gem = i, name = spell }
        local icon = tonumber(safe(function() return mq.TLO.Spell(spell).SpellIcon() end)) or 0
        if icon > 0 then out.icons['spell|' .. spell:lower()] = icon end
    end
end

-- Every spell in the spellbook (720 pages of slots on this client), names only.
local seenBook = {}
for i = 1, 720 do
    local spell = text(safe(function() return mq.TLO.Me.Book(i).Name() end))
    if spell ~= '' and not seenBook[spell:lower()] then
        seenBook[spell:lower()] = true
        out.book[#out.book + 1] = spell
    end
end

-- The whole inventory (for the Inventory tab): one small record per item.
local function rec(item)
    local n = text(safe(function() return item.Name() end))
    if n == '' then return nil end
    local function num(f) return tonumber(safe(f)) or 0 end
    local r = {
        n = n,
        id = num(function() return item.ID() end),
        i = num(function() return item.Icon() end),
        c = math.max(1, num(function() return item.Stack() end)),
        sz = num(function() return item.Container() end),
        t = text(safe(function() return item.Type() end)),
    }
    -- No Drop: true or false as the game says (nothing when it did not answer - then the item is NOT offered for trade)
    local ndv = safe(function() return item.NoDrop() end)
    if ndv == true then r.nd = true elseif ndv == false then r.nd = false end
    if safe(function() return item.Lore() end) == true then r.lo = true end
    local ac, hp, ma = num(function() return item.AC() end), num(function() return item.HP() end), num(function() return item.Mana() end)
    if ac ~= 0 then r.ac = ac end
    if hp ~= 0 then r.hp = hp end
    if ma ~= 0 then r.ma = ma end
    return r
end
local function bagOf(item, slot)
    local r = rec(item)
    if not r then return nil end
    local b = { slot = slot, bag = r, items = {} }
    for j = 1, r.sz do
        local inside = rec(item.Item(j))
        if inside then b.items[j] = inside end
    end
    return b
end
local inv = { equipped = {}, bags = {}, bank = {}, shared = {}, coin = {} }
for slot = 0, 22 do
    local r = rec(mq.TLO.Me.Inventory(slot))
    if r then r.slot = slot; inv.equipped[#inv.equipped + 1] = r end
end
for slot = 23, 32 do
    local b = bagOf(mq.TLO.Me.Inventory(slot), slot)
    if b then inv.bags[#inv.bags + 1] = b end
end
for i = 1, 24 do
    local b = bagOf(mq.TLO.Me.Bank(i), i)
    if b then inv.bank[#inv.bank + 1] = b end
end
for i = 1, 6 do      -- shared bank, where the client has one (a miss is skipped)
    local b = safe(function() return bagOf(mq.TLO.Me.SharedBank(i), i) end)
    if b then inv.shared[#inv.shared + 1] = b end
end
inv.coin = {
    plat = tonumber(safe(function() return mq.TLO.Me.Platinum() end)) or 0,
    gold = tonumber(safe(function() return mq.TLO.Me.Gold() end)) or 0,
    silver = tonumber(safe(function() return mq.TLO.Me.Silver() end)) or 0,
    copper = tonumber(safe(function() return mq.TLO.Me.Copper() end)) or 0,
    bank = tonumber(safe(function() return mq.TLO.Me.PlatinumBank() end)) or 0,
}
inv.free = tonumber(safe(function() return mq.TLO.Me.FreeInventory() end)) or 0
out.inv = inv

-- ===================== the Toons tab =====================
local Me = mq.TLO.Me
local function num(f) local v = safe(f); return tonumber(v) end
local function put(t, k, f) local v = num(f); if v ~= nil then t[k] = v end end
local saved = (function()
    local f = loadfile(mq.configDir .. '/EQmanager.lua')
    local ok, t = false, nil
    if f then ok, t = pcall(f) end
    return (ok and type(t) == 'table') and t or {}
end)()
-- parts of the scan that can be turned off (Toons > Scan options) - if one ever crashes a toon
local parts = type(saved.scanParts) == 'table' and saved.scanParts or {}
local function partOn(k) return parts[k] ~= false end
-- how far the scan got, written as it goes: if a toon ever crashes during a scan, this file says in which
-- part (Troubleshoot reads it), so that part can be switched off
local progressPath = nil
do
    local d = (type(saved.dumpDir) == 'string' and saved.dumpDir:gsub('^%s+', ''):gsub('%s+$', '') ~= '') and saved.dumpDir or (mq.configDir .. '/EQmanager dumps')
    local okL, lfs = pcall(require, 'lfs')
    if okL and lfs and lfs.mkdir then pcall(lfs.mkdir, d); pcall(lfs.mkdir, d .. '/Scans'); pcall(lfs.mkdir, d .. '/Scans/progress') end
    progressPath = d .. '/Scans/progress/' .. tostring(Me.CleanName() or 'unknown') .. '.txt'
end
function stage(what)
    local f = progressPath and io.open(progressPath, 'wb')
    if f then f:write('scan ' .. tostring(what) .. ' at ' .. os.date('%Y-%m-%d %H:%M:%S') .. '\n'); f:close() end
end
stage('started')

stage('stats')
-- stats: now (gear, buffs and AAs), the naked base, the gear (with augments), heroic
local STATS = { 'STR', 'STA', 'AGI', 'DEX', 'WIS', 'INT', 'CHA' }
local RES = { 'svMagic', 'svFire', 'svCold', 'svPoison', 'svDisease', 'svCorruption', 'svPrismatic', 'svChromatic' }
local st = { now = {}, base = {}, heroic = {}, gear = {}, gearHeroic = {}, res = {}, gearRes = {}, pools = {}, regen = {}, bonus = {} }
for _, k in ipairs(STATS) do
    put(st.now, k, function() return Me[k]() end)
    put(st.base, k, function() return Me['Base' .. k]() end)
    put(st.heroic, k, function() return Me['Heroic' .. k]() end)
end
for _, k in ipairs(RES) do put(st.res, k, function() return Me[k]() end) end
put(st.pools, 'HP', function() return Me.MaxHPs() end)
put(st.pools, 'Mana', function() return Me.MaxMana() end)
put(st.pools, 'Endurance', function() return Me.MaxEndurance() end)
put(st.pools, 'AC', function() return Me.AC() end)
put(st.pools, 'Attack', function() return Me.ATK() end)
put(st.pools, 'Haste', function() return Me.Haste() end)
put(st.regen, 'HP', function() return Me.HPRegen() end)
put(st.regen, 'Mana', function() return Me.ManaRegen() end)
put(st.regen, 'Endurance', function() return Me.EnduranceRegen() end)
for _, k in ipairs({ 'HPBonus', 'ManaBonus', 'EnduranceBonus', 'AttackBonus', 'AttackSpeed', 'CombatEffectsBonus', 'ShieldingBonus',
    'SpellShieldBonus', 'DoTShieldBonus', 'AvoidanceBonus', 'AccuracyBonus', 'StunResistBonus', 'StrikeThroughBonus',
    'DamageShieldBonus', 'DamageShieldMitigationBonus', 'HealAmountBonus', 'SpellDamageBonus', 'ClairvoyanceBonus' }) do
    put(st.bonus, k, function() return Me[k]() end)
end
-- the gear's own totals, augments included: regen and every item mod too (to see their caps against the bonuses)
local GEAR = { 'AC', 'HP', 'Mana', 'Endurance', 'Haste', 'HPRegen', 'ManaRegen', 'EnduranceRegen', 'Shielding', 'SpellShield',
    'DoTShielding', 'StunResist', 'StrikeThrough', 'Avoidance', 'Accuracy', 'CombatEffects', 'DamShield', 'HealAmount', 'SpellDamage',
    'Clairvoyance', 'Attack' }
local function addGear(it)
    for _, k in ipairs(STATS) do
        local v = num(function() return it[k]() end); if v and v ~= 0 then st.gear[k] = (st.gear[k] or 0) + v end
        local h = num(function() return it['Heroic' .. k]() end); if h and h ~= 0 then st.gearHeroic[k] = (st.gearHeroic[k] or 0) + h end
    end
    for _, k in ipairs(GEAR) do
        local v = num(function() return it[k]() end); if v and v ~= 0 and k ~= 'Haste' then st.gear[k] = (st.gear[k] or 0) + v end
        if k == 'Haste' and v and v > (st.gear.Haste or 0) then st.gear.Haste = v end   -- worn haste: the best item counts, not the sum
    end
    for _, k in ipairs(RES) do
        local v = num(function() return it[k]() end); if v and v ~= 0 then st.gearRes[k] = (st.gearRes[k] or 0) + v end
    end
end
for slot = 0, 22 do
    local it = safe(function() return Me.Inventory(slot) end)
    if it and text(safe(function() return it() end)) ~= '' then
        pcall(addGear, it)
        local augs = num(function() return it.Augs() end) or 0
        for a = 1, 6 do
            if augs <= 0 then break end
            local ag = safe(function() return it.AugSlot(a).Item end) or safe(function() return it.Item(a) end)
            if ag and text(safe(function() return ag() end)) ~= '' then pcall(addGear, ag) end
        end
    end
end
out.stats = st
-- each worn item's own STA/HP/AC and its augments', to settle whether an item's numbers already include its augments
out.gearDetail = {}
for slot = 0, 22 do
    local it = safe(function() return Me.Inventory(slot) end)
    local nm = it and text(safe(function() return it.Name() end)) or ''
    if nm ~= '' then
        local r = { slot = slot, name = nm, augs = {} }
        for _, k in ipairs({ 'STA', 'WIS', 'INT', 'HP', 'Mana', 'AC' }) do put(r, k, function() return it[k]() end) end
        for a = 1, 6 do
            local ag = safe(function() return it.AugSlot(a).Item end) or safe(function() return it.Item(a) end)
            local an = ag and text(safe(function() return ag.Name() end)) or ''
            if an ~= '' then
                local ar = { name = an }
                for _, k in ipairs({ 'STA', 'WIS', 'INT', 'HP', 'Mana', 'AC' }) do put(ar, k, function() return ag[k]() end) end
                r.augs[#r.augs + 1] = ar
            end
        end
        out.gearDetail[#out.gearDetail + 1] = r
    end
end
out.aaPoints = { unspent = num(function() return Me.AAPoints() end), spent = num(function() return Me.AAPointsSpent() end),
                 total = num(function() return Me.AAPointsTotal() end) }

-- one spell's numbers (for AAs, spells, discs and clickies)
local function spellInfo(sp, into)
    into = into or {}
    put(into, 'level', function() return sp.Level() end)
    put(into, 'mana', function() return sp.Mana() end)
    put(into, 'endurance', function() return sp.EnduranceCost() end)
    put(into, 'cast', function() return sp.CastTime() end)
    put(into, 'recast', function() return sp.RecastTime() end)
    put(into, 'duration', function() return sp.Duration.TotalSeconds() end)
    put(into, 'range', function() return sp.Range() end)
    local t = text(safe(function() return sp.TargetType() end)); if t ~= '' then into.target = t end
    local sk = text(safe(function() return sp.Skill() end)); if sk ~= '' then into.school = sk end
    local d = text(safe(function() return sp.Description() end)); if d ~= '' then into.desc = d:sub(1, 400) end
    return into
end

stage('AAs')
-- every AA owned (1..25000, as DPS and Bot watcher's dump does; a pause every 500 so the game never stalls)
out.aas = {}
for id = 1, (partOn('aas') and 25000 or 0) do
    local aa = safe(function() return Me.AltAbility(id) end)
    local n = aa and text(safe(function() return aa.Name() end)) or ''
    if n ~= '' then
        local r = { name = n, id = id }
        put(r, 'rank', function() return aa.Rank() end)
        put(r, 'maxRank', function() return aa.MaxRank() end)
        put(r, 'reuse', function() return aa.ReuseTime() end)
        put(r, 'cost', function() return aa.Cost() end)
        local d = text(safe(function() return aa.Description() end)); if d ~= '' then r.desc = d:sub(1, 400) end
        local spn = text(safe(function() return aa.Spell.Name() end))
        if spn ~= '' then r.spell = spn; spellInfo(aa.Spell, r) end
        out.aas[#out.aas + 1] = r
    end
    if id % 500 == 0 then mq.delay(1) end
end

stage('spells and discs')
-- every spell in the book and every disc, with their numbers
out.spells = {}
for _, name in ipairs(partOn('spells') and out.book or {}) do
    local sp = safe(function() return mq.TLO.Spell(name) end)
    out.spells[#out.spells + 1] = sp and spellInfo(sp, { name = name }) or { name = name }
end
out.discList = {}
for _, name in ipairs(partOn('spells') and out.discs or {}) do
    local sp = safe(function() return mq.TLO.Spell(name) end)
    out.discList[#out.discList + 1] = sp and spellInfo(sp, { name = name }) or { name = name }
end
-- clickies: cast and recast
for _, it in ipairs(out.items) do
    local f = safe(function() return mq.TLO.FindItem('=' .. it.name) end)
    if f then put(it, 'cast', function() return f.Clicky.CastTime() end)
    put(it, 'recast', function() return f.Clicky.RecastTime() end)
    put(it, 'timer', function() return f.Clicky.TimerID() end)        -- in game this looked like the recast in seconds (check this)
    put(it, 'group', function() return f.Clicky.RecastType() end)     -- items in one timer group block each other
    put(it, 'ready', function() return f.TimerReady() end) end
end
stage('skills')
-- skills with their caps (each name once)
out.skills = {}
local seenSkill = {}
for id = 0, 100 do
    local n = text(safe(function() return mq.TLO.Skill(id).Name() end))
    if n ~= '' and not seenSkill[n:lower()] then
        seenSkill[n:lower()] = true
        local v = num(function() return Me.Skill(n)() end)
        if v and v > 0 then out.skills[#out.skills + 1] = { name = n, value = v, cap = num(function() return Me.SkillCap(n)() end) } end
    end
end
stage('buffs and songs')
-- buffs and songs with time left
out.buffs = {}
for i = 1, 42 do
    local b = safe(function() return Me.Buff(i) end)
    local n = b and text(safe(function() return b.Name() end)) or ''
    if n ~= '' then out.buffs[#out.buffs + 1] = { name = n, left = num(function() return b.Duration.TotalSeconds() end), kind = 'buff' } end
end
for i = 1, 30 do
    local b = safe(function() return Me.Song(i) end)
    local n = b and text(safe(function() return b.Name() end)) or ''
    if n ~= '' then out.buffs[#out.buffs + 1] = { name = n, left = num(function() return b.Duration.TotalSeconds() end), kind = 'song' } end
end
stage('alternate currencies')
-- ===================== alternate currencies, for Inventory > Currency =====================
-- by name: the usual ones from this era of the game, any you add in Inventory > Currency, the crystals,
-- and items that work as a currency (counted with FindItemCount)
local CURRENCIES = { "Winter's Gratitude", 'Doubloons', 'Orux', 'Phosphenes', 'Phosphites', 'Faycites', 'Chronobines',
    'Silver Tokens', 'Gold Tokens', "McKenzie's Special Brew", 'Bathezid Trade Gems', 'Ancient Sebilisian Coins',
    'Bellikos Runestones', 'Ancient Draconic Coins', 'Fists of Bayle', 'Medals of Heroism', 'Commemorative Coins',
    'Marks of Valor', 'Pieces of Eight', 'Mercenary Writ', 'LDoN Points', 'Shalowain\'s Private Reserve' }
local ITEM_CURRENCIES = { 'Nightveil Scrip' }
local inv2 = type(saved.inventory) == 'table' and saved.inventory or {}
for _, n in ipairs(type(inv2.currencies) == 'table' and inv2.currencies or {}) do CURRENCIES[#CURRENCIES + 1] = tostring(n) end
for _, n in ipairs(type(inv2.itemCurrencies) == 'table' and inv2.itemCurrencies or {}) do ITEM_CURRENCIES[#ITEM_CURRENCIES + 1] = tostring(n) end
out.currency = { alt = {}, items = {} }
local seenCur = {}
for _, n in ipairs(partOn('currency') and CURRENCIES or {}) do
    if not seenCur[n:lower()] then
        seenCur[n:lower()] = true
        local c = num(function() return Me.AltCurrency(n)() end)
        if c and c > 0 then out.currency.alt[n] = c end
    end
end
-- the game's own list: every currency number with a count, and the inventory window's currency rows (name and count)
out.currency.byId = {}
if partOn('currency') then
    for id = 1, 80 do
        local c = num(function() return Me.AltCurrency(id)() end)
        if c and c > 0 then out.currency.byId[id] = c end
    end
    out.currency.window = {}
    pcall(function()
        local list = mq.TLO.Window('InventoryWindow/IW_AltCurr_PointList')
        local n = tonumber(list.Items()) or 0
        for i = 1, math.min(n, 80) do
            local row = {}
            for col = 1, 4 do row[col] = text(safe(function() return list.List(i, col)() end)) end
            out.currency.window[#out.currency.window + 1] = row
        end
    end)
end
put(out.currency, 'radiant', function() return Me.RadiantCrystals() end)
put(out.currency, 'ebon', function() return Me.EbonCrystals() end)
for _, n in ipairs(ITEM_CURRENCIES) do
    local c = num(function() return mq.TLO.FindItemCount('=' .. n)() end)
    if c and c > 0 then out.currency.items[n] = c end
end

stage('gear in full')
-- ===================== where the toon is (Maps: checks the map's way round from a dump) =====================
out.where = {}
pcall(function()
    out.where.zone = text(safe(function() return mq.TLO.Zone.ShortName() end))
    out.where.zoneName = text(safe(function() return mq.TLO.Zone.Name() end))
    out.where.y = num(function() return Me.Y() end)
    out.where.x = num(function() return Me.X() end)
    out.where.z = num(function() return Me.Z() end)
    out.where.heading = num(function() return Me.Heading.Degrees() end)
end)

-- ===================== raid lockouts, for BiS > Lockouts (read as lazbisalt does: DynamicZone timers) =====================
out.lockouts = {}
if partOn('lockouts') then
    pcall(function()
        local dz = mq.TLO.DynamicZone
        local max = tonumber(dz.MaxTimers())
        if not max then return end
        for i = 1, math.min(max, 64) do
            pcall(function()
                local t = dz.Timer(i)
                local exp = text(safe(function() return t.ExpeditionName() end))
                local ev = text(safe(function() return t.EventName() end))
                local sec = num(function() return t.Timer.TotalSeconds() end)
                if sec and sec > 0 and (exp ~= '' or ev ~= '') then out.lockouts[#out.lockouts + 1] = { expedition = exp, event = ev, left = math.floor(sec) } end
            end)
        end
    end)
end

-- ===================== gear in full, for Toons > Upgrades =====================
-- every worn item and every wearable item in bags: all its numbers, its effects (focus decoded the way
-- FocusEffects does it: SPA 124-133 and 167 with the level limit from SPA 134), the slots it fits, whether
-- this toon can use it, two-handed or not, and its augments - so an upgrade is weighed with caps and effects.
local ITEM_STATS = { 'AC', 'HP', 'Mana', 'Endurance', 'Attack', 'Haste', 'HPRegen', 'ManaRegen', 'EnduranceRegen', 'Shielding',
    'SpellShield', 'DoTShielding', 'StrikeThrough', 'StunResist', 'CombatEffects', 'Avoidance', 'Accuracy', 'DamShield',
    'Clairvoyance', 'HealAmount', 'SpellDamage', 'STR', 'STA', 'AGI', 'DEX', 'WIS', 'INT', 'CHA',
    'HeroicSTR', 'HeroicSTA', 'HeroicAGI', 'HeroicDEX', 'HeroicWIS', 'HeroicINT', 'HeroicCHA',
    'svMagic', 'svFire', 'svCold', 'svPoison', 'svDisease', 'svCorruption', 'Damage', 'ItemDelay' }
local FOCUS_SPA = { [124] = 'damage', [125] = 'heal', [126] = 'resist', [127] = 'casttime', [128] = 'duration', [129] = 'range',
    [130] = 'hate', [131] = 'reagent', [132] = 'manacost', [133] = 'stuntime', [167] = 'petpower', [174] = 'spa174', [175] = 'spa175' }
local RESISTS = { 'Magic', 'Fire', 'Cold', 'Poison', 'Disease', 'Chromatic', 'Prismatic', 'Physical', 'Corruption' }
local function focusOf(sp)
    local r = nil
    pcall(function()
        local n = tonumber(sp.NumEffects()) or 0
        for e = 1, n do
            local a = tonumber(sp.Attrib(e)()) or 0
            if a == 134 then r = r or {}; r.level = tonumber(sp.Base(e)()) end
            -- as FocusEffects reads them: 135 the resist type it is limited to, 138 beneficial or detrimental
            if a == 135 then r = r or {}; r.resist = RESISTS[tonumber(sp.Base(e)()) or 0] end
            if a == 138 then r = r or {}; local b = tonumber(sp.Base(e)()); r.kind = (b == 0 and 'detrimental') or (b == 1 and 'beneficial') or nil end
            if FOCUS_SPA[a] then
                r = r or {}
                r.type = FOCUS_SPA[a]
                local b2 = tonumber(sp.Base2(e)()) or 0
                r.value = (b2 ~= 0) and b2 or (tonumber(sp.Base(e)()) or 0)
            end
        end
    end)
    return r
end
local function itemDetail(it, where, slot)
    local r = { where = where, slot = slot, stats = {}, fx = {} }
    r.name = text(safe(function() return it.Name() end))
    if r.name == '' then return nil end
    for _, m in ipairs(ITEM_STATS) do
        local v = num(function() return it[m]() end)
        if v and v ~= 0 then r.stats[m] = v end
    end
    for _, e in ipairs({ { 'Focus', 'focus' }, { 'Focus2', 'focus2' }, { 'Worn', 'worn' }, { 'Clicky', 'click' }, { 'Proc', 'proc' } }) do
        local nm = text(safe(function() return it[e[1]].Spell.Name() end))
        if nm ~= '' then
            r.fx[e[2]] = nm
            if e[1]:find('^Focus') then
                local f = safe(function() return focusOf(it[e[1]].Spell) end)
                if f then f.name = nm; r.focus = r.focus or {}; r.focus[#r.focus + 1] = f end
                -- the raw effects too (attribute, base, base2), so more kinds of focus can be read later
                local raw = {}
                pcall(function()
                    local sp = it[e[1]].Spell
                    for k = 1, math.min(12, tonumber(sp.NumEffects()) or 0) do
                        raw[#raw + 1] = { tonumber(sp.Attrib(k)()) or 0, tonumber(sp.Base(k)()) or 0, tonumber(sp.Base2(k)()) or 0 }
                    end
                end)
                if #raw > 0 then r.focusRaw = r.focusRaw or {}; r.focusRaw[nm] = raw end
            end
        end
    end
    r.slots = {}
    local ns = num(function() return it.WornSlots() end) or 0
    for i = 1, ns do
        local sl = num(function() return it.WornSlot(i)() end)
        if sl then r.slots[#r.slots + 1] = sl end
    end
    r.canUse = safe(function() return it.CanUse() end) ~= false
    r.reqLevel = num(function() return it.RequiredLevel() end)
    r.itype = text(safe(function() return it.Type() end))
    r.twoHand = r.itype:find('^2H') ~= nil
    r.augs = {}
    for a = 1, 6 do
        local ty = num(function() return it.AugSlot(a).Type() end)
        if ty and ty > 0 and ty < 99 and ty ~= 20 then
            local inside = text(safe(function() return it.Item(a).Name() end))
            r.augs[#r.augs + 1] = { type = ty, name = inside ~= '' and inside or nil }
            -- an augment's own focus and worn effect (FocusEffects reads these too)
            if inside ~= '' then
                local ag = safe(function() return it.AugSlot(a).Item end)
                for _, e in ipairs({ 'Focus', 'Focus2' }) do
                    local fn = ag and text(safe(function() return ag[e].Spell.Name() end)) or ''
                    if fn ~= '' then
                        local f = safe(function() return focusOf(ag[e].Spell) end) or {}
                        f.name, f.aug = fn, inside
                        r.augFocus = r.augFocus or {}
                        r.augFocus[#r.augFocus + 1] = f
                    end
                end
                local wn = ag and text(safe(function() return ag.Worn.Spell.Name() end)) or ''
                if wn ~= '' then r.augWorn = r.augWorn or {}; r.augWorn[#r.augWorn + 1] = { aug = inside, name = wn } end
            end
        end
    end
    return r
end
out.gear = { worn = {}, bags = {} }
for slot = 0, (partOn('gear') and 22 or -1) do
    local it = safe(function() return Me.Inventory(slot) end)
    if it and text(safe(function() return it() end)) ~= '' then
        local r = itemDetail(it, 'worn', slot)
        if r then out.gear.worn[tostring(slot)] = r end
    end
end
do
    local seen = 0
    for b = 1, (partOn('gear') and 10 or 0) do
        local bag = safe(function() return Me.Inventory('pack' .. b) end)
        local size = bag and num(function() return bag.Container() end) or 0
        for s2 = 1, size do
            local it = safe(function() return bag.Item(s2) end)
            local wearable = it and (num(function() return it.WornSlots() end) or 0) > 0
            local isAug = it and text(safe(function() return it.Type() end)) == 'Augmentation'
            if wearable and not isAug then
                local r = itemDetail(it, string.format('bag %d slot %d', b, s2))
                if r then out.gear.bags[#out.gear.bags + 1] = r end
                seen = seen + 1
                if seen % 40 == 0 then mq.delay(1) end
            end
        end
    end
end

stage('#mystats')
-- #mystats: the same capture as Toons > #mystats (lib/mystats.lua): the toon targets itself, says
-- #mystats, keeps the readout from the chat (or the chat window), then the pet's, and the target goes back.
out.mystats = { lines = {}, at = os.date('%Y-%m-%d %H:%M:%S') }
out.petMystats = { lines = {} }
if saved.scanMystats == true then      -- off unless turned on: Toons > #mystats has its own button
    pcall(function()
        local info = debug.getinfo(1, 'S') or {}
        local dir = tostring(info.source or ''):gsub('^@', ''):match('^(.*)[/\\][^/\\]+$') or (mq.luaDir .. '/EQmanager')
        local f = loadfile(dir .. '/lib/mystats.lua')
        local M = f and f()
        if type(M) == 'table' then
            local r = M.run(mq)
            if r.skipped then out.mystats = { lines = {}, at = r.at, skipped = r.skipped }; return end
            out.mystats = { lines = r.lines, at = r.at, from = r.from, raw = r.raw }
            out.petMystats = { lines = r.pet.lines, name = r.pet.name }
        end
    end)
end

stage('done collecting')
-- Where to save: the dump folder from EQmanager's settings (shared by every toon on this PC).
local function dumpDir()
    local f = loadfile(mq.configDir .. '/EQmanager.lua')
    local okS, saved = false, nil
    if f then okS, saved = pcall(f) end
    local d = (okS and type(saved) == 'table' and type(saved.dumpDir) == 'string') and saved.dumpDir or ''
    d = d:gsub('^%s+', ''):gsub('%s+$', '')
    if d == '' then d = mq.configDir .. '/EQmanager dumps' end
    return d
end

local function ensureDir(path)
    local okL, lfs = pcall(require, 'lfs')
    if not (okL and type(lfs) == 'table' and lfs.mkdir and lfs.attributes) then return false end
    local function isDir(p)
        local okA, mode = pcall(lfs.attributes, p, 'mode')
        return okA and mode == 'directory'
    end
    if isDir(path) then return true end
    local prefix, rest = '', path
    local drive, after = path:match('^(%a:)[/\\](.*)$')
    if drive then prefix, rest = drive .. '/', after elseif path:match('^[/\\]') then prefix, rest = '/', path:sub(2) end
    local cur = nil
    for part in rest:gmatch('[^/\\]+') do
        cur = cur and (cur .. '/' .. part) or (prefix .. part)
        if not isDir(cur) then pcall(lfs.mkdir, cur) end
    end
    return cur ~= nil and isDir(cur)
end

local folder = dumpDir() .. '/Scans'
local path = folder .. '/' .. name .. '.lua'
if not ensureDir(folder) then
    path = mq.configDir .. '/EQmanager_scan_' .. name .. '.lua'   -- the folder could not be made: save in config
end
stage('saving the scan')
local ok, err = pcall(mq.pickle, path, out)
if ok then
    local count = #inv.equipped
    for _, b in ipairs(inv.bags) do count = count + 1; for _ in pairs(b.items) do count = count + 1 end end
    for _, b in ipairs(inv.bank) do count = count + 1; for _ in pairs(b.items) do count = count + 1 end end
    stage('done')
    print(string.format('\ag[EQmanager scan]\ax %s: %d items, %d clickies, %d discs, %d memorized and %d spellbook spells saved to %s',
        name, count, #out.items, #out.discs, #out.gems, #out.book, path))
else
    print('\ar[EQmanager scan]\ax could not save ' .. path .. ': ' .. tostring(err))
end
