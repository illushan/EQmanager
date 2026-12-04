-- lib/upgrade.lua : is an item in your bags really better than what you wear? Weighed for this toon's class
-- (lib/classvalue.lua), with its caps and every effect - not a rough score. For each wearable item in bags
-- and each slot it fits, against what is in that slot now:
--   * normal stats count only up to the cap EQmanager saw (a stat over its cap: more does nothing);
--     a stat not seen at its cap counts in full, with a note that the cap may be close;
--   * heroic stats, hit points, mana, endurance, AC and the rest count in full, by the class's weights;
--   * worn haste: only the best worn haste counts, so it is the change in that best;
--   * resists count three times where this toon is weak (under half its middle resist);
--   * focus effects: the best of each kind across all worn gear, before and after (by the class's weights);
--   * weapons: damage-to-delay for classes that melee; a two-hander in the main hand loses the off-hand;
--   * what is lost: a worn, click or proc effect, a focus, augments that may not fit.
-- Verdicts: upgrade, upgrade with a catch, side-grade, not better. "rough" is the bot watcher's own score,
-- to show where the two disagree.
local U = {}

local NORMAL = { STR = true, STA = true, AGI = true, DEX = true, WIS = true, INT = true, CHA = true }
-- item "mods" and regen stop counting at a cap too. These are EQEmu's usual item caps (a guess for this server,
-- raised by some AAs) - but a toon whose bonus sits exactly on one is AT it (seen: shielding, spell shield, DoT
-- shielding and stun resist all exactly 35, avoidance exactly 100), so that is used as proof where it shows.
U.MODCAP = { Shielding = 35, SpellShield = 35, DoTShielding = 35, StunResist = 35, StrikeThrough = 35, Avoidance = 100,
    Accuracy = 150, CombatEffects = 100, DamShield = 30, HealAmount = 250, SpellDamage = 250, Clairvoyance = 250, Attack = 250,
    HPRegen = 30, ManaRegen = 15, EnduranceRegen = 15 }
local BONUS = { Shielding = 'ShieldingBonus', SpellShield = 'SpellShieldBonus', DoTShielding = 'DoTShieldBonus', StunResist = 'StunResistBonus',
    StrikeThrough = 'StrikeThroughBonus', Avoidance = 'AvoidanceBonus', Accuracy = 'AccuracyBonus', CombatEffects = 'CombatEffectsBonus',
    DamShield = 'DamageShieldBonus', HealAmount = 'HealAmountBonus', SpellDamage = 'SpellDamageBonus', Clairvoyance = 'ClairvoyanceBonus', Attack = 'AttackBonus' }
local RES = { 'svMagic', 'svFire', 'svCold', 'svPoison', 'svDisease', 'svCorruption' }
local SLOTN = { [0] = 'charm', 'left ear', 'head', 'face', 'right ear', 'neck', 'shoulders', 'arms', 'back', 'left wrist', 'right wrist',
    'range', 'hands', 'main hand', 'off hand', 'left finger', 'right finger', 'chest', 'legs', 'feet', 'waist', 'power source', 'ammo' }
U.SLOTS = SLOTN

local function rough(it)
    if not it then return 0 end
    local s, st = 0, it.stats or {}
    s = (st.HP or 0) + (st.Mana or 0) + (st.Endurance or 0) + 5 * (st.AC or 0) + 10 * (st.Haste or 0)
    for k, v in pairs(st) do if k:find('^Heroic') then s = s + 5 * v end end
    return s
end

local function bestFocus(worn, skip, extra)
    local best = {}
    local function add(it)
        for _, list in ipairs({ it and it.focus or {}, it and it.augFocus or {} }) do
            for _, f in ipairs(list) do
                if f.type and tonumber(f.value) and (not best[f.type] or f.value > best[f.type].value) then best[f.type] = { value = f.value, name = f.name, item = it.name } end
            end
        end
    end
    for k, it in pairs(worn) do if k ~= skip then add(it) end end
    if extra then add(extra) end
    return best
end

local function wornHaste(worn, skip, extra)
    local m = 0
    for k, it in pairs(worn) do if k ~= skip then m = math.max(m, (it.stats or {}).Haste or 0) end end
    if extra then m = math.max(m, (extra.stats or {}).Haste or 0) end
    return m
end

-- the value of an item's own numbers to this class (used for a lost off-hand)
local function plainValue(C, prof, it)
    local v = 0
    for k, n in pairs(it and it.stats or {}) do
        if C.BASE[k] and k ~= 'Haste' then v = v + n * C.BASE[k] * C.weight(prof, k) end
    end
    return v
end

function U.evaluate(d, C)
    local prof = C.of(d.class)
    local g = type(d.gear) == 'table' and d.gear or nil
    if not (prof and g and g.worn) then return nil, (not prof) and 'unknown class' or 'no gear detail in this scan (scan again with EQmanager 1.15)' end
    local s = d.stats or {}
    -- caps seen: a stat whose base + gear is more than its total is held at its cap (the total)
    local cap = {}
    for k in pairs(NORMAL) do
        local now, base, gear = s.now and s.now[k], s.base and s.base[k], s.gear and s.gear[k] or 0
        if now and base and base + gear > now then cap[k] = now end
    end
    -- weak resists
    local vals = {}
    for _, k in ipairs(RES) do if s.res and tonumber(s.res[k]) then vals[#vals + 1] = s.res[k] end end
    table.sort(vals)
    local mid = vals[math.ceil(#vals / 2)] or 0
    local weak = {}
    for _, k in ipairs(RES) do if s.res and tonumber(s.res[k]) and s.res[k] < mid * 0.5 then weak[k] = true end end

    -- where each mod stands: the worn items' sum (augments not counted, so it is low), and at its cap if the bonus says so
    local modTotal, modAtCap, capUnknown = {}, {}, {}
    for k, capv in pairs(U.MODCAP) do
        local t = 0
        for _, it in pairs(g.worn) do t = t + ((it.stats or {})[k] or 0) end
        local whole = s.gear and tonumber(s.gear[k])          -- items and augments together (scans from 1.15)
        if whole and whole > t then t = whole end
        local b = BONUS[k] and s.bonus and tonumber(s.bonus[BONUS[k]])
        if b and b > capv then
            capUnknown[k] = true                      -- e.g. Attack 295 with an assumed 250: not this server's cap
        elseif b and b == capv then
            modAtCap[k] = true; t = math.max(t, capv)
        end
        if b and b > t then t = b end
        modTotal[k] = t
    end
    local canDual = false
    for _, sk in ipairs(d.skills or {}) do if tostring(sk.name):lower() == 'dual wield' and (tonumber(sk.value) or 0) > 0 then canDual = true end end
    local short = C.short and C.short(d.class) or nil
    local RANGED = { RNG = 1, ROG = 0.12, WAR = 0.12, BER = 0.15, MNK = 0.1 }     -- archery is a ranger's; the others throw now and then
    local mainTwoHand = g.worn['13'] and g.worn['13'].twoHand
    -- focus effects are only compared when every one involved could be read (the scan decodes the common kinds)
    local function focusRead(it)
        if not it or not it.fx then return true end
        local named = (it.fx.focus and 1 or 0) + (it.fx.focus2 and 1 or 0) + #(it.augFocus or {})
        local typed = 0
        for _, f in ipairs(it.focus or {}) do if f.type then typed = typed + 1 end end
        for _, f in ipairs(it.augFocus or {}) do if f.type then typed = typed + 1 end end
        return typed >= named
    end
    local wornRead = true
    for _, it in pairs(g.worn) do if not focusRead(it) then wornRead = false end end
    local curFocus = bestFocus(g.worn)
    local curHaste = wornHaste(g.worn)
    local results = {}
    for _, c in ipairs(g.bags or {}) do
        local best = nil
        if c.canUse ~= false then
            for _, slot in ipairs(c.slots or {}) do
                local key = tostring(slot)
                local w = g.worn[key]
                -- nothing can go in the off hand while a two-hander is in the main hand
                if slot == 14 and mainTwoHand then goto nextSlot end
                local delta, parts, risks = 0, {}, {}
                local function addPart(label, val, note) delta = delta + val; parts[#parts + 1] = { label = label, value = val, note = note } end
                -- every number
                local keys = {}
                for k in pairs(c.stats or {}) do keys[k] = true end
                for k in pairs(w and w.stats or {}) do keys[k] = true end
                local nearCap = {}
                for k in pairs(keys) do
                    local dv = ((c.stats or {})[k] or 0) - ((w and w.stats or {})[k] or 0)
                    if dv ~= 0 and k ~= 'Haste' and k ~= 'Damage' and k ~= 'ItemDelay' and C.BASE[k] then
                        local eff = dv
                        if NORMAL[k] then
                            local total = ((s.base and s.base[k]) or 0) + ((s.gear and s.gear[k]) or 0)
                            if cap[k] then
                                eff = math.min(total + dv, cap[k]) - math.min(total, cap[k])
                                if dv > 0 and eff == 0 then risks[#risks + 1] = { level = 'info', text = string.format('+%d %s does nothing: you are %d over its cap', dv, k, total - cap[k]) } end
                            elseif dv > 0 and C.weight(prof, k) > 0 then nearCap[#nearCap + 1] = k end
                        end
                        if U.MODCAP[k] and not capUnknown[k] then
                            local capv, total = U.MODCAP[k], modTotal[k] or 0
                            eff = math.min(total + dv, capv) - math.min(total, capv)
                            if dv > 0 and eff == 0 and C.weight(prof, k) > 0 then
                                risks[#risks + 1] = { level = 'info', text = string.format('+%d %s does nothing: %s %s cap (%d)', dv, k, modAtCap[k] and 'you are at its' or 'you are past its usual', k, capv) }
                            elseif dv < 0 and eff == 0 and C.weight(prof, k) > 0 then
                                risks[#risks + 1] = { level = 'info', text = string.format('%d %s costs nothing: you stay at its cap (%d)', dv, k, capv) }
                            end
                        end
                        local wgt = C.weight(prof, k)
                        if k:find('^sv') and weak[k] then wgt = wgt * 3 end
                        local val = eff * C.BASE[k] * wgt
                        if val ~= 0 then addPart(k .. (dv > 0 and ' +' or ' ') .. dv, val, (eff ~= dv) and string.format('%d of it counts (cap)', eff) or nil) end
                    end
                end
                if #nearCap > 0 then risks[#risks + 1] = { level = 'info', text = 'Not seen at their cap yet: ' .. table.concat(nearCap, ', ') .. ' - if the cap is close, part of the gain will not count.' } end
                -- worn haste: only the best counts
                local newHaste = wornHaste(g.worn, key, c)
                if newHaste ~= curHaste then addPart(string.format('worn haste %d -> %d', curHaste, newHaste), (newHaste - curHaste) * C.BASE.Haste * C.weight(prof, 'Haste')) end
                -- weapons
                if (slot == 13 or slot == 14 or slot == 11) and C.weight(prof, 'weapon') > 0 then
                    local function ratio(it) local st = it and it.stats or {}; return (st.Damage and st.ItemDelay and st.ItemDelay > 0) and (st.Damage / st.ItemDelay * 10) or 0 end
                    -- how much a weapon's damage counts in this slot for this toon
                    local mult = 1
                    if slot == 14 then mult = canDual and 0.6 or 0 end
                    if slot == 11 then mult = RANGED[short or ''] or 0 end
                    local dr = ratio(c) - ratio(w)
                    if mult > 0 and math.abs(dr) > 0.001 and (ratio(c) > 0 or ratio(w) > 0) then
                        addPart(string.format('weapon damage/delay %.2f -> %.2f', ratio(w), ratio(c)), dr * C.BASE.weapon * C.weight(prof, 'weapon') * mult)
                    end
                    if slot == 11 and mult > 0 and mult < 1 and ratio(c) > 0 then
                        risks[#risks + 1] = { level = 'info', text = 'Its damage only counts if this toon throws in fights (bots seldom do) - counted at a small weight.' }
                    end
                    if mult == 0 and ratio(c) > 0 and slot == 14 then
                        risks[#risks + 1] = { level = 'info', text = 'A weapon in the off hand does no damage for this toon (no Dual Wield skill) - only its stats count.' }
                    end
                end
                -- two-handed
                if c.twoHand and slot == 13 and g.worn['14'] then
                    local off = g.worn['14']
                    -- its numbers, and its damage too when it is a weapon you swing (an off-hand counts for less)
                    local st2 = off.stats or {}
                    local offRatio = (st2.Damage and st2.ItemDelay and st2.ItemDelay > 0) and (st2.Damage / st2.ItemDelay * 10) or 0
                    addPart('loses the off-hand (' .. tostring(off.name) .. ')', -plainValue(C, prof, off) - offRatio * C.BASE.weapon * C.weight(prof, 'weapon') * 0.6)
                    local fxs = {}
                    for _, e in ipairs({ 'focus', 'worn', 'click', 'proc' }) do if off.fx and off.fx[e] then fxs[#fxs + 1] = e .. ': ' .. off.fx[e] end end
                    risks[#risks + 1] = { level = 'big', text = 'Two-handed: your off-hand ' .. tostring(off.name) .. ' comes off' ..
                        (#fxs > 0 and (', with its ' .. table.concat(fxs, ', ')) or '') .. '.' }
                end
                if c.twoHand and C.weight(prof, 'weapon') > 0 then
                    risks[#risks + 1] = { level = 'info', text = 'Two-handers also get a damage bonus by level that EQmanager does not count, so this one may be better than it looks - a parse with each settles it.' }
                end
                -- focus effects, across all worn gear - only when every focus involved could be read
                local newFocus = bestFocus(g.worn, key, c)
                local readable = wornRead and focusRead(c)
                if not readable and ((c.fx and (c.fx.focus or c.fx.focus2)) or (w and w.fx and (w.fx.focus or w.fx.focus2))) then
                    local names = {}
                    for _, it in ipairs({ w, c }) do if it and it.fx then for _, e in ipairs({ 'focus', 'focus2' }) do if it.fx[e] then names[#names + 1] = it.fx[e] end end end end
                    risks[#risks + 1] = { level = 'big', text = 'Focus effects not compared (EQmanager could not read them all): ' .. table.concat(names, ', ') .. ' - check them by hand before swapping.' }
                end
                for t, wv in pairs(readable and (prof.focus or {}) or {}) do
                    local before = curFocus[t] and curFocus[t].value or 0
                    local after = newFocus[t] and newFocus[t].value or 0
                    if before ~= after then
                        addPart(string.format('%s focus %d%% -> %d%%', C.FOCUS_NAMES[t] or t, before, after), (after - before) * (C.FOCUS[t] or 0) * wv)
                        if after < before then risks[#risks + 1] = { level = 'big', text = string.format('Loses %s focus (%s, %d%%) and nothing else you wear has as much.', C.FOCUS_NAMES[t] or t, curFocus[t].name, before) } end
                    end
                end
                -- effects lost
                if w then
                    for _, e in ipairs({ { 'worn', 'its worn effect' }, { 'click', 'its click' }, { 'proc', 'its proc' } }) do
                        local a, b = w.fx and w.fx[e[1]], c.fx and c.fx[e[1]]
                        if a and a ~= b then risks[#risks + 1] = { level = (e[1] == 'proc' and C.weight(prof, 'weapon') > 0) and 'big' or 'info', text = string.format('Loses %s: %s%s', e[2], a, b and (' (gets ' .. b .. ')') or '') } end
                    end
                    local inside = 0
                    for _, a in ipairs(w.augs or {}) do if a.name then inside = inside + 1 end end
                    if inside > 0 then
                        risks[#risks + 1] = { level = (#(c.augs or {}) < inside) and 'big' or 'info',
                            text = string.format('%s holds %d augment%s - move %s to the new item (it has %d slot%s; types must match).', tostring(w.name), inside, inside == 1 and '' or 's',
                                inside == 1 and 'it' or 'them', #(c.augs or {}), #(c.augs or {}) == 1 and '' or 's') }
                    end
                end
                -- effects gained (a plus, shown; not given a number)
                local gains = {}
                for _, e in ipairs({ { 'worn', 'a worn effect' }, { 'click', 'a click' }, { 'proc', 'a proc' }, { 'focus', 'a focus' } }) do
                    local b = c.fx and c.fx[e[1]]
                    if b and not (w and w.fx and w.fx[e[1]] == b) then gains[#gains + 1] = 'gets ' .. e[2] .. ': ' .. b end
                end
                local big = 0
                for _, r in ipairs(risks) do if r.level == 'big' then big = big + 1 end end
                local verdict = (delta > 60 and big == 0 and 'upgrade') or (delta > 60 and 'catch') or (delta > -60 and 'side') or 'worse'
                local res = { item = c, slot = slot, slotName = SLOTN[slot] or ('slot ' .. slot), worn = w, delta = delta, parts = parts, risks = risks, gains = gains,
                    verdict = verdict, roughNew = rough(c), roughOld = rough(w) }
                if not best or res.delta > best.delta then best = res end
                ::nextSlot::
            end
        end
        if best then results[#results + 1] = best end
    end
    table.sort(results, function(a, b) return a.delta > b.delta end)
    return results, nil, { caps = cap, weak = weak, prof = prof, modAtCap = modAtCap, capUnknown = capUnknown, focusRead = wornRead, canDual = canDual }
end

U.VERDICTS = {
    upgrade = { label = 'Upgrade', color = { 0.40, 0.86, 0.52 }, icon = 'FA_ARROW_UP' },
    catch = { label = 'Upgrade, with a catch', color = { 0.96, 0.78, 0.35 }, icon = 'FA_EXCLAMATION_TRIANGLE' },
    side = { label = 'About the same', color = { 0.62, 0.66, 0.75 }, icon = 'FA_ARROWS_H' },
    worse = { label = 'Not better', color = { 0.96, 0.46, 0.46 }, icon = 'FA_ARROW_DOWN' },
}

return U
