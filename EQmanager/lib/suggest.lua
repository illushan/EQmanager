-- lib/suggest.lua : suggestions for a toon, from its scan (Toons) and its bot watcher file.
-- Each is { level = 'do' | 'look' | 'idea', text, why, view } - "do" first: things that cost nothing to fix.
-- They are worked out from numbers EQmanager has; where they rest on a guess, the "why" says so.
local G = {}

local TRADE = { baking = true, brewing = true, fishing = true, fletching = true, ['jewelry making'] = true, pottery = true,
    tailoring = true, tinkering = true, blacksmithing = true, research = true, ['make poison'] = true, alchemy = true,
    begging = true, ['alcohol tolerance'] = true, ['sense heading'] = true, swimming = true, ['bind wound'] = true,
    ['pick lock'] = true, ['disarm traps'] = true, ['sense traps'] = true, ['safe fall'] = true, forage = true, hide = true,
    sneak = true, ['pick pockets'] = true, tracking = true, ['apply poison'] = true, ['instill doubt'] = true, intimidation = true }
local RES_NAMES = { svMagic = 'Magic', svFire = 'Fire', svCold = 'Cold', svPoison = 'Poison', svDisease = 'Disease', svCorruption = 'Corruption' }
local ORDER = { ['do'] = 1, look = 2, idea = 3 }

-- toon: its scan; others: every toon's scan (for comparing); part: counts from its bot watcher file
function G.forToon(d, others, part)
    part = part or {}
    local out = {}
    local function add(level, text, why, view) out[#out + 1] = { level = level, text = text, why = why, view = view } end
    local s = type(d.stats) == 'table' and d.stats or nil
    -- AA points waiting
    local p = d.aaPoints or {}
    if (tonumber(p.unspent) or 0) >= 50 then
        add('do', string.format('Spend %d unspent AA points', p.unspent),
            'Unspent points do nothing. Open the AA window in game (Alt + A); Toons > AAs shows what you already have, with what each does.', 'AAs')
    end
    if s then
        -- resists far below the others
        local vals = {}
        for k in pairs(RES_NAMES) do if s.res and tonumber(s.res[k]) then vals[#vals + 1] = s.res[k] end end
        table.sort(vals)
        local mid = vals[math.ceil(#vals / 2)]
        if mid then
            for k, name in pairs(RES_NAMES) do
                local v = s.res and tonumber(s.res[k])
                if v and v < mid * 0.5 then
                    add('do', string.format('%s resist is only %d (your others are about %d)', name, v, mid),
                        'The weak spot a mob aims at. Look for gear, augments or buffs with ' .. name:lower() .. ' resist.', 'Stats')
                end
            end
        end
        -- stats over the cap
        for _, k in ipairs({ 'STR', 'STA', 'AGI', 'DEX', 'WIS', 'INT', 'CHA' }) do
            local now, base, gear = s.now and s.now[k], s.base and s.base[k], s.gear and s.gear[k] or 0
            if now and base and base + gear - now >= 15 then
                add('look', string.format('%s is %d over its cap', k, base + gear - now),
                    'Those points do nothing. Gear or augments that give ' .. k .. ' could be swapped for ones with HP, AC, heroic stats or a resist you lack.', 'Stats')
            end
        end
        -- haste: worn haste (an item) is separate from buffs - say which is missing, and weigh it by class
        local best, bestWorn = 0, 0
        for _, o in ipairs(others or {}) do
            local h = o.stats and o.stats.pools and tonumber(o.stats.pools.Haste)
            if h and h > best then best = h end
            local hw = o.stats and o.stats.gear and tonumber(o.stats.gear.Haste)
            if hw and hw > bestWorn then bestWorn = hw end
        end
        local mine = s.pools and tonumber(s.pools.Haste)
        local myWorn = s.gear and tonumber(s.gear.Haste) or 0
        local melee = part.meleeClass
        if myWorn == 0 and bestWorn > 0 then
            add(melee and 'do' or 'idea', string.format('No worn haste item (your others wear %d%%)', bestWorn),
                melee and 'Worn haste is one of the biggest melee gains: one item with haste on it, anywhere.'
                    or 'Worn haste speeds melee only; for this class it matters little, so only if the item is good otherwise.', 'Stats')
        elseif mine and best - mine >= 10 then
            add(melee and 'look' or 'idea', string.format('Haste is %d; others in your group have %d', mine, best),
                'Worn haste is there, so a haste buff (or a bard\'s overhaste) is what is missing - check the buffs in Toons > Buffs.', 'Buffs')
        end
    end
    -- skills still to raise (fighting and casting skills, not tradeskills)
    local low = {}
    -- skills the class does not lean on are left out (a paladin's Hand to Hand, a cleric's Throwing...)
    local cls = tostring(d.class or ''):lower()
    local ONLY = { ['hand to hand'] = { monk = 1, beastlord = 1 }, ['throwing'] = { rogue = 1, warrior = 1, monk = 1, berserker = 1 },
        ['archery'] = { ranger = 1, rogue = 1, warrior = 1 }, ['disarm'] = { warrior = 1, rogue = 1, monk = 1 }, ['bash'] = { warrior = 1, paladin = 1, ['shadow knight'] = 1 },
        ['frenzy'] = { berserker = 1 }, ['kick'] = { warrior = 1, monk = 1, ranger = 1, berserker = 1 } }
    for _, sk in ipairs(d.skills or {}) do
        local nm = tostring(sk.name):lower()
        local only = ONLY[nm]
        if sk.cap and sk.value and sk.cap > sk.value and not TRADE[nm] and (not only or only[cls]) then low[#low + 1] = sk end
    end
    table.sort(low, function(a, b) return (a.cap - a.value) > (b.cap - b.value) end)
    if #low > 0 then
        local names = {}
        for i = 1, math.min(3, #low) do names[#names + 1] = string.format('%s (%d to go)', low[i].name, low[i].cap - low[i].value) end
        add('idea', string.format('%d skill%s can still go up: %s', #low, #low == 1 and '' or 's', table.concat(names, ', ')),
            'Skills rise by using them. A maxed skill hits, casts or defends at its best.', 'Skills')
    end
    -- upgrades: weighed for the class with caps and effects (Toons > Upgrades) when the scan has the gear;
    -- else the bot watcher's rough list, said to be rough
    part = part or {}
    if part.realUp ~= nil then
        if part.realUp > 0 then
            add('look', string.format('%d real upgrade%s in bags%s', part.realUp, part.realUp == 1 and '' or 's', (part.catchUp or 0) > 0 and string.format(' (%d with a catch)', part.catchUp) or ''),
                'Weighed for this class: caps, worn haste, weak resists, focus effects, weapons, and what would be lost.', 'Upgrades')
        end
        if (part.roughOnly or 0) > 0 then
            add('idea', string.format('%d item%s the rough list calls upgrades are not', part.roughOnly, part.roughOnly == 1 and '' or 's'),
                'The bot watcher\'s rough score counts HP, mana, endurance, AC, heroics and haste only. Weighed with caps, regen, resists and focus for this class, these come out the same or worse - leave them.', 'Upgrades')
        end
    elseif (part.upgrades or 0) > 0 then
        add('idea', string.format('%d possible upgrade%s in bags (rough)', part.upgrades, part.upgrades == 1 and '' or 's'),
            'The bot watcher\'s rough score only: it ignores caps, regen, resists, focus and other effects, and for one of your toons most of its picks were not better. Scan again for the real check (Toons > Upgrades).', 'Bot watcher')
    end
    if (part.augSwaps or 0) > 0 then
        add('idea', string.format('%s augment swap%s that look better (rough)', part.augSwaps >= 15 and '15 or more' or tostring(part.augSwaps), part.augSwaps == 1 and '' or 's'),
            'Rough score (HP + mana + endurance + 5 x AC) - it ignores caps, resists and focus; the bot watcher\'s list stops at 15. Check each before swapping.', 'Bot watcher')
    end
    if (part.emptyAugs or 0) > 0 then
        add('do', string.format('%d empty augment slot%s on worn gear', part.emptyAugs, part.emptyAugs == 1 and '' or 's'),
            'An empty slot gives nothing; even a cheap augment helps. The bot watcher lists augs in bags that may fit.', 'Bot watcher')
    end
    if (part.notUsed or 0) > 0 then
        add('idea', string.format('%d ini line%s never fired this session', part.notUsed, part.notUsed == 1 and '' or 's'),
            'After a few fights: check its Ifs, its gem, or whether it belongs in the ini at all (Toons > Bot watcher, NOT USED YET).', 'Bot watcher')
    end
    -- things to collect
    if (tonumber(d.version) or 1) < 4 then
        add('idea', 'Scan again', 'This scan is from an older EQmanager: a new one adds stats, AAs, spells, skills and #mystats.', nil)
    end
    if not (type(d.mystats) == 'table' and #(d.mystats.lines or {}) > 3) and not d.hasMystats then
        add('idea', 'Get #mystats', 'AC and attack only show in the server\'s #mystats readout (Toons > #mystats, one button).', '#mystats')
    end
    table.sort(out, function(a, b) return ORDER[a.level] < ORDER[b.level] end)
    return out
end

G.LEVELS = {
    ['do'] = { label = 'Do this', color = { 0.40, 0.86, 0.52 }, icon = 'FA_CHECK_CIRCLE' },
    look = { label = 'Worth a look', color = { 0.96, 0.70, 0.36 }, icon = 'FA_EYE' },
    idea = { label = 'An idea', color = { 0.60, 0.75, 0.95 }, icon = 'FA_LIGHTBULB_O' },
}

return G
