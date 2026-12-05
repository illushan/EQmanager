-- dbw/fightfile.lua : every fight in full, for EQmanager's Fight stats (click a fight, then a toon or a mob).
-- When a fight ends, its whole record goes to <dump folder>\DPS and Bot watcher\Dumps\Fights\<date time> #<id>.lua:
-- each toon and every ability it used (damage, hits, crits, biggest), each mob (its time to kill, who hit it with
-- what), the damage you took (by mob, by toon hit, by ability), heals (by healer, spell and target), interrupts and
-- fizzles, unknown damage, and the timeline (the group's damage each second, each toon's each 5 seconds).
-- The newest 500 fights are kept. Read by EQmanager only - DPS and Bot watcher does not need them.
local F = {}

local function list(map, fn)
    local out = {}
    for _, v in pairs(map or {}) do out[#out + 1] = fn(v) end
    table.sort(out, function(a, b) return (a.total or 0) > (b.total or 0) end)
    return out
end
local function abil(map)
    return list(map, function(a) return { name = a.name, total = a.total or 0, hits = a.hits or 0, crits = a.crits or 0, max = a.max or 0 } end)
end
local function people(rec)
    return list(rec.players, function(p)
        return { name = p.name, class = p.class, cat = p.cat, total = p.total or 0, hits = p.hits or 0, crits = p.crits or 0, max = p.max or 0,
            firstT = p.firstT, lastT = p.lastT, ab = abil(p.ab), tl5 = p.tl5 }
    end)
end

function F.build(f)
    local d = { v = 1, id = f.id, startT = f.startT, endT = f.endT, dur = math.max(1, (f.endT or f.startT) - f.startT + 1), name = f.name,
        mobCount = f.mobCount, total = f.total or 0, burn = f.burn and true or false, tl = f.tl }
    d.players = people(f)
    d.mobs = {}
    for _, m in ipairs(f.mobList or {}) do
        d.mobs[#d.mobs + 1] = { name = m.name, startT = m.startT, endT = m.endT, dead = m.dead == true, boss = m.boss == true, total = m.total or 0, players = people(m) }
    end
    local inc = f.incoming or {}
    d.incoming = { total = inc.total or 0, hits = inc.hits or 0, max = inc.max or 0, byMob = list(inc.byMob, function(m)
        return { name = m.name, total = m.total or 0, hits = m.hits or 0, max = m.max or 0, crits = m.crits or 0, boss = m.boss == true,
            byTarget = list(m.byTarget, function(v) return { name = v.name, total = v.total or 0, hits = v.hits or 0, max = v.max or 0 } end),
            ab = abil(m.ab) }
    end) }
    d.heals = list(f.heals, function(h)
        local spells = list(h.bySpell, function(x) return { name = x.name or x.spell, total = x.total or 0, count = x.count or x.casts or 0, max = x.max or 0 } end)
        local targets = list(h.byTarget, function(x) return { name = x.name or x.target, total = x.total or 0, count = x.count or 0 } end)
        return { name = h.name, total = h.total or 0, count = h.count or 0, max = h.max or 0, bySpell = spells, byTarget = targets }
    end)
    d.casting = {}
    for name, c in pairs(f.casting or {}) do
        d.casting[#d.casting + 1] = { name = name, interrupts = #(c.interrupts or {}), fizzles = #(c.fizzles or {}),
            what = (function() local t = {}; for i, x in ipairs(c.interrupts or {}) do if i <= 10 then t[#t + 1] = tostring(x.spell or '?') .. ' (' .. tostring(x.cause or '?') .. ')' end end; return t end)() }
    end
    d.unknowns = list(f.unknowns, function(u) return { name = u.key, total = u.total or 0, hits = u.hits or 0, guess = u.guess } end)
    return d
end

function F.write(mq, base, f)
    local dir = base .. '/Dumps/Fights'
    pcall(function() local lfs = require('lfs'); lfs.mkdir(base .. '/Dumps'); lfs.mkdir(dir) end)
    local name = os.date('%Y-%m-%d %H-%M-%S', f.startT) .. ' #' .. tostring(f.id) .. '.lua'
    local ok = pcall(mq.pickle, dir .. '/' .. name, F.build(f))
    -- keep the newest 500
    pcall(function()
        local lfs = require('lfs')
        local files = {}
        for x in lfs.dir(dir) do if x:find('%.lua$') then files[#files + 1] = x end end
        table.sort(files)
        for i = 1, #files - 500 do os.remove(dir .. '/' .. files[i]) end
    end)
    return ok
end

return F
