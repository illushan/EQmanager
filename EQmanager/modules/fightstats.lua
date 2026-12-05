--[[
  Fight stats - every fight DPS and Bot watcher has recorded (all sessions in the Progressive file,
  this session included), with ways to break it down, charts and trends, and what looks wrong:
    Overview          the numbers (fights, time in combat, group DPS - average, middle, best - damage
                      taken a second, deaths, burns), trend lines (group DPS, damage taken, fight
                      length, oldest first) with the trend in percent, and each toon's DPS
    Fights            every fight in a table: click a header to sort (when, fight, length, mobs,
                      group DPS, taken a second, deaths, burn, best toon)
    Break it down     by mob, by day, by hour of the day, by fight length, boss or trash, burn or
                      not, deaths or not: fights, average and best DPS, length, taken, deaths
    Toons             each toon: fights it did damage in, average/best/worst DPS, its share of the
                      group's damage, its deaths, and its own trend line
    Problems & fixes  what the numbers say is wrong, with the evidence and what to do
  Filters (all views): when (all, this session, today, the last 7 days), bosses only, burns only,
  fights longer than N seconds, a mob name.
  Data: <dump folder>\DPS and Bot watcher\Dumps\Progressive dumps\Progressive file.txt (its DATA part,
  read with DPS and Bot watcher's own reader). Per-toon DPS comes from each fight's top six.
]]

local mq = require('mq')

local st = { view = 1, range = 1, bosses = false, burns = false, minLen = 0, mob = '', dim = 1, data = nil, stamp = nil, nextLoad = 0, msg = '' }

local function esc(s) return (tostring(s or ''):gsub('%%', '%%%%')) end
local function trim(s) return (tostring(s or ''):gsub('^%s+', ''):gsub('%s+$', '')) end
local function commas(n)
    n = math.floor((tonumber(n) or 0) + 0.5)
    local s = tostring(math.abs(n)):reverse():gsub('(%d%d%d)', '%1,'):reverse():gsub('^,', '')
    return (n < 0 and '-' or '') .. s
end
-- (from Muse's 1.36) ---------------------------------------------------------------
-- mob names, tidied for looking them up: lower case, trimmed. Only the spelling is
-- tidied, never the name itself: "Hateful Revenant" (the boss) and "a hateful revenant"
-- (the trash mob) are different mobs and stay apart. What does merge is the same mob
-- under two spellings that differ only in case ("An Imperial sentry" / "an Imperial sentry").
local function normMob(s)
    s = tostring(s or ''):lower():gsub('^%s+', ''):gsub('%s+$', '')
    return s
end

-- fold one mob record into another (same mob under two spellings): add the counts,
-- merge the per-ability and per-toon splits, join the kill times and kills.
local function mergeMob(dst, src)
    for _, k in ipairs({ 'fought', 'kills', 'secs', 'dealt', 'taken', 'hits', 'castN', 'max' }) do dst[k] = (dst[k] or 0) + (src[k] or 0) end
    for _, sub in ipairs({ 'victims', 'ab' }) do
        dst[sub] = dst[sub] or {}
        for name, v in pairs(src[sub] or {}) do
            local d = dst[sub][name] or { name = name, hits = 0, total = 0, max = 0 }
            dst[sub][name] = d
            d.hits = (d.hits or 0) + (v.hits or 0)
            d.total = (d.total or 0) + (v.total or 0)
            d.max = math.max(d.max or 0, v.max or 0)
        end
    end
    for _, t in ipairs(src.ttk or {}) do dst.ttk = dst.ttk or {}; dst.ttk[#dst.ttk + 1] = t end
    for k, v in pairs(src.specials or {}) do dst.specials = dst.specials or {}; dst.specials[k] = (dst.specials[k] or 0) + (v or 0) end
    for _, s in ipairs(src.killedToons or {}) do
        dst.killedToons = dst.killedToons or {}
        local found = false
        for _, x in ipairs(dst.killedToons) do if x == s then found = true; break end end
        if not found then dst.killedToons[#dst.killedToons + 1] = s end
    end
    if src.firstT and (not dst.firstT or src.firstT < dst.firstT) then dst.firstT = src.firstT end
    if src.lastT and (not dst.lastT or src.lastT > dst.lastT) then dst.lastT = src.lastT end
    if src.boss then dst.boss = true end
end

-- the first mob of a fight, from its name ("7 mobs (a stonefist cenobite...)")
local function firstMobName(name)
    local m = tostring(name or ''):match('%((.-)%.%.%.%)')
    if m and trim(m) ~= '' then return trim(m) end
    return tostring(name or '?')
end

local function clock(sec)
    sec = math.floor(tonumber(sec) or 0)
    if sec >= 3600 then return string.format('%dh %dm', math.floor(sec / 3600), math.floor(sec % 3600 / 60)) end
    if sec >= 60 then return string.format('%dm %ds', math.floor(sec / 60), sec % 60) end
    return string.format('%ds', sec)
end

local LIBS = {}
local function lib(core, path)
    if LIBS[path] == nil then
        local f = loadfile(core.scriptDir .. '/' .. path)
        local ok, m = false, nil
        if f then ok, m = pcall(f) end
        LIBS[path] = (ok and type(m) == 'table') and m or false
    end
    return LIBS[path] or nil
end

---------------------------------------------------------------------------
-- The data
---------------------------------------------------------------------------
local function progPath(core) return core.dumpDir() .. '/DPS and Bot watcher/Dumps/Progressive dumps/Progressive file.txt' end

local function classes(core)
    local out = {}
    for _, f in ipairs(core.listDir(core.dumpDir() .. '/Scans')) do
        local d = f:match('%.lua$') and core.loadData(core.dumpDir() .. '/Scans/' .. f)
        if type(d) == 'table' and d.name then out[tostring(d.name):lower()] = d.class end
    end
    return out
end

-- every fight from every dump file, on load: each Progressive file (the one now, "before the move" copies, the ones
-- in older dump folders), and the Fights folder's full records (1.36 on) for fights no Progressive file has. A fight
-- in several files counts once (its id and start time). Files are read again only when they change.
-- every history file there is: any "Progressive file...txt" a few folders down from the dump folder (and every dump
-- folder used before), the lua folder (DPS and Bot watcher's old standalone copy kept its own: lua\\dpsbotwatcher\\Dumps),
-- MacroQuest's config folder and OneDrive\\EQmanager dumps. Looked for once a minute.
local SKIPDIRS = { maps = true, spelleffects = true, uifiles = true, ['.git'] = true, updates = true, atlas = true, logs = true, resources = true,
    sounds = true, music = true, ['lua captures'] = true, scans = true, ['fight details'] = true, fights = true }
local function sourceFiles(core)
    if st.found and os.time() - (st.foundAt or 0) < 60 then return st.found end
    local mq = require('mq')
    local roots, seenRoot = {}, {}
    local function addRoot(d) if d and d ~= '' then local k = tostring(d):gsub('\\', '/'):gsub('/+$', ''):lower(); if not seenRoot[k] then seenRoot[k] = true; roots[#roots + 1] = d end end end
    addRoot(core.dumpDir())
    for _, d in ipairs(st.extraDumpDirs or {}) do addRoot(d) end
    addRoot(mq.luaDir); addRoot(mq.configDir)
    local od = os.getenv('OneDrive'); if od and od ~= '' then addRoot(od .. '/EQmanager dumps') end
    local files, seenFile, visited = {}, {}, 0
    local current = progPath(core)
    local function walk(dir, depth)
        visited = visited + 1
        if visited > 4000 then return end
        for _, f in ipairs(core.listDir(dir)) do
            local full = dir .. '/' .. f
            if f:find('^Progressive[ _]file.*%.txt$') then
                local k = full:gsub('\\', '/'):lower()
                if not seenFile[k] then seenFile[k] = true; files[#files + 1] = full end
            elseif depth < 6 and not f:find('%.') and not SKIPDIRS[f:lower()] and core.isDir(full) then
                walk(full, depth + 1)
            end
        end
    end
    for _, r in ipairs(roots) do walk(r, 0) end
    local out = {}
    local function label(p)
        local q = tostring(p):gsub('\\', '/')
        for _, r in ipairs(roots) do local rr = tostring(r):gsub('\\', '/'); if q:sub(1, #rr):lower() == rr:lower() then return (r == core.dumpDir() and '' or (core.winPath(r) .. ': ')) .. q:sub(#rr + 2) end end
        return core.winPath(p)
    end
    if core.fileExists(current) then out[#out + 1] = { path = current, label = 'Progressive file (now)', current = true } end
    for _, p in ipairs(files) do
        if p:gsub('\\', '/'):lower() ~= current:gsub('\\', '/'):lower() then out[#out + 1] = { path = p, label = label(p) } end
    end
    st.found, st.foundAt = out, os.time()
    return out
end

local function load(core)
    -- look again every 5 seconds at most: the files, their times and the Fights folder
    if st.data and os.time() < (st.nextCheck or 0) then return st.data end
    st.nextCheck = os.time() + 5
    local files = sourceFiles(core)
    local ffDir = core.dumpDir() .. '/DPS and Bot watcher/Dumps/Fights'
    local ffList = core.listDir(ffDir)
    local sig = {}
    for _, f in ipairs(files) do sig[#sig + 1] = f.path .. '@' .. tostring(core.modTime(f.path)) end
    sig[#sig + 1] = 'fights:' .. #ffList .. ':' .. tostring(ffList[#ffList])
    sig = table.concat(sig, '|')
    if st.data and sig == st.sig then return st.data end
    st.sig = sig
    local St = lib(core, 'dbw/store.lua')
    st.pcache = st.pcache or {}
    local Ps = {}
    for _, f in ipairs(files) do
        local mt = core.modTime(f.path)
        local c = st.pcache[f.path]
        if not c or c.mt ~= mt then
            local text = core.readFile(f.path)
            local P0 = nil
            if St and text then local ok, _, v = pcall(St.split, text); if ok then P0 = v end end
            c = { mt = mt, P = P0 }
            st.pcache[f.path] = c
        end
        if c.P then Ps[#Ps + 1] = { P = c.P, file = f } end
    end
    local text = (#Ps > 0 and Ps[1].file.current) and true or nil
    local P = (#Ps > 0 and Ps[1].file.current) and Ps[1].P or nil      -- this session and its history
    local fights, seen, deaths = {}, {}, {}
    local sources = {}
    local function addFight(f, date)
        if type(f) ~= 'table' or not f.startT then return end
        local key = tostring(f.id) .. '|' .. tostring(f.startT)
        if seen[key] then return end
        seen[key] = true
        local dur = math.max(1, tonumber(f.dur) or ((f.endT or f.startT) - f.startT + 1))
        local r = { id = f.id, t = f.startT, dur = dur, name = tostring(f.name or '?'), mobs = tonumber(f.mobs) or 0, group = tonumber(f.group) or 0,
            taken = tonumber(f.taken) or 0, deaths = f.deaths or {}, burn = f.burn == true, bosses = f.bosses or {}, date = f.date or os.date('%Y-%m-%d', f.startT), toons = {} }
        r.dps = r.group / dur
        r.tps = r.taken / dur
        r.boss = #r.bosses > 0
        for _, s in ipairs(f.top or {}) do
            local who, v = tostring(s):match('^(%S+)%s+([%d,]+)')
            if who then r.toons[who] = tonumber((v:gsub(',', ''))) or 0 end
        end
        fights[#fights + 1] = r
    end
    local seenDeath = {}
    local function addDeath(d) local k = tostring(d.t) .. '|' .. tostring(d.toon); if not seenDeath[k] then seenDeath[k] = true; deaths[#deaths + 1] = d end end
    for _, x in ipairs(Ps) do
        local P1 = x.P
        local before = #fights
        for _, f in ipairs(P1.fights or {}) do addFight(f) end
        -- the running session keeps its fights and deaths itself (o.fights, o.deaths - checked on the real file of
        -- 2026-12-03: 20 fights there); an older layout had them under o.data
        for _, o in pairs(P1.open or {}) do
            for _, f in ipairs(o.fights or (o.data or {}).fights or {}) do addFight(f) end
            for _, d in ipairs(o.deaths or (o.data or {}).deaths or {}) do addDeath(d) end
        end
        for _, d in ipairs(P1.deaths or {}) do addDeath(d) end
        local inFile, sessions = #(P1.fights or {}), #(P1.sessions or {})
        for _, o in pairs(P1.open or {}) do inFile = inFile + #(o.fights or (o.data or {}).fights or {}); sessions = sessions + 1 end
        sources[#sources + 1] = { label = x.file.label, path = x.file.path, fights = #fights - before, inFile = inFile, sessions = sessions }
    end
    -- the Fights folder's full records, for fights no Progressive file has
    local ffBefore = #fights
    for _, fn in ipairs(ffList) do
        local id, rest = fn:match('#(%d+)%.lua$')
        if id then
            local key0 = nil
            local d = core.loadData(ffDir .. '/' .. fn)
            if type(d) == 'table' and d.startT then
                local top = {}
                for _, pl in ipairs(d.players or {}) do top[#top + 1] = string.format('%s %d', tostring(pl.name), math.floor((pl.total or 0) / math.max(1, d.dur or 1))) end
                local bosses = {}
                for _, m in ipairs(d.mobs or {}) do if m.boss then bosses[#bosses + 1] = m.name end end
                addFight({ id = d.id, startT = d.startT, endT = d.endT, dur = d.dur, name = d.name, mobs = d.mobCount, group = d.total,
                    taken = d.incoming and d.incoming.total or 0, burn = d.burn, bosses = bosses, top = top, deaths = {} })
            end
        end
    end
    if #fights > ffBefore then sources[#sources + 1] = { label = 'Fights folder (full records)', fights = #fights - ffBefore } end
    table.sort(fights, function(a, b) if a.t ~= b.t then return a.t < b.t end return tostring(a.id) < tostring(b.id) end)
    -- each death and burn with its fight (by time)
    local burns = {}
    for _, x in ipairs(Ps) do
        for _, o in pairs(x.P.open or {}) do for _, b in ipairs(o.burns or (o.data or {}).burns or {}) do burns[#burns + 1] = b end end
        for _, b in ipairs(x.P.burns or {}) do burns[#burns + 1] = b end
    end
    for _, f in ipairs(fights) do
        f.deathInfo, f.burnWhy = {}, nil
        for _, d in ipairs(deaths) do
            if tonumber(d.t) and d.t >= f.t - 2 and d.t <= f.t + f.dur + 5 then f.deathInfo[#f.deathInfo + 1] = { toon = d.toon, killer = d.killer, t = d.t } end
        end
        for _, b in ipairs(burns) do
            if tonumber(b.t) and b.t >= f.t - 5 and b.t <= f.t + f.dur then f.burnWhy = b.why; break end
        end
    end
    local sessionStart = nil
    if P then for _, o in pairs(P.open or {}) do local f0 = (o.session or {}).first; if f0 and (not sessionStart or f0 > sessionStart) then sessionStart = f0 end end end
    -- the mobs, all sessions added up (P.archive.mobs): your damage to each, its damage
    -- to your side, per-ability and per-toon splits, kill times. Same mob under two
    -- spellings is merged (see normMob), so the numbers are not split in two.
    local mobIndex = {}
    if P then
        for _, m in pairs((P.archive or {}).mobs or {}) do
            if type(m) == 'table' and m.name then
                local key = normMob(m.name)
                local old = mobIndex[key]
                if not old then mobIndex[key] = m else mergeMob(old, m) end
            end
        end
    end
    local sess, seenS = {}, {}
    for _, x in ipairs(Ps) do
        local function addS(s0, nf)
            if type(s0) ~= 'table' or not s0.first then return end
            local k = tostring(s0.first)
            if seenS[k] then return end
            seenS[k] = true
            sess[#sess + 1] = { first = s0.first, last = s0.last, zones = s0.zoneShorts or s0.zones or {}, combat = tonumber(s0.combat) or 0, fights = nf or tonumber(s0.fights) or 0 }
        end
        for _, s0 in ipairs(x.P.sessions or {}) do addS(s0) end
        for _, o in pairs(x.P.open or {}) do addS(o.session, #(o.fights or {})) end
    end
    table.sort(sess, function(a, b) return a.first < b.first end)
    core.shared.fightSources = { sources = sources, total = #fights, files = #files }
    core.shared.tsRefresh = true          -- Troubleshoot's "Fight history" item shows the new list
    st.data = { sessions = sess, fights = fights, deaths = deaths, found = (text ~= nil) or #fights > 0, sessionStart = sessionStart, classes = classes(core), mobIndex = mobIndex, sources = sources }
    return st.data
end

local function tick(ctx)
    if os.time() >= st.nextLoad then st.nextLoad = os.time() + 30; pcall(load, ctx.core) end
end

local RANGES = { 'All of it', 'This session', 'Today', 'The last 7 days' }
local function filtered(D)
    local out = {}
    local now = os.time()
    local today = os.date('%Y-%m-%d')
    local needle = trim(st.mob):lower()
    for _, f in ipairs(D.fights) do
        local keep = true
        if st.range == 2 and D.sessionStart and f.t < D.sessionStart then keep = false end
        if st.range == 3 and f.date ~= today then keep = false end
        if st.range == 4 and f.t < now - 7 * 86400 then keep = false end
        if st.bosses and not f.boss then keep = false end
        if st.burns and not f.burn then keep = false end
        if (st.minLen or 0) > 0 and f.dur < st.minLen then keep = false end
        if needle ~= '' and not f.name:lower():find(needle, 1, true) then keep = false end
        if keep then out[#out + 1] = f end
    end
    return out
end

---------------------------------------------------------------------------
-- Numbers worked out from the fights
---------------------------------------------------------------------------
local function toonStats(fights)
    local T = {}
    local total = 0
    for _, f in ipairs(fights) do
        total = total + f.group
        for who, dps in pairs(f.toons) do
            local x = T[who] or { name = who, fights = 0, sum = 0, best = 0, worst = math.huge, series = {}, damage = 0, deaths = 0 }
            T[who] = x
            x.fights = x.fights + 1
            x.sum = x.sum + dps
            x.damage = x.damage + dps * f.dur
            if dps > x.best then x.best = dps end
            if dps < x.worst then x.worst = dps end
            x.series[#x.series + 1] = dps
        end
        for _, d in ipairs(f.deaths) do
            local x = T[d] or { name = d, fights = 0, sum = 0, best = 0, worst = math.huge, series = {}, damage = 0, deaths = 0 }
            T[d] = x
            x.deaths = x.deaths + 1
        end
    end
    local list = {}
    for _, x in pairs(T) do
        x.avg = x.fights > 0 and (x.sum / x.fights) or 0
        if x.worst == math.huge then x.worst = 0 end
        x.share = total > 0 and (x.damage / total * 100) or 0
        list[#list + 1] = x
    end
    table.sort(list, function(a, b) if a.avg ~= b.avg then return a.avg > b.avg end return a.name:lower() < b.name:lower() end)
    return list, total
end

local DIMS = { 'Mob', 'Day', 'Hour of the day', 'Fight length', 'Boss or trash', 'Burn or not', 'Deaths or not' }
local function bucket(f, dim)
    if dim == 1 then return f.name end
    if dim == 2 then return f.date end
    if dim == 3 then return os.date('%H:00', f.t) end
    if dim == 4 then return (f.dur < 30 and 'short (under 30s)') or (f.dur < 90 and 'medium (30-90s)') or 'long (90s and more)' end
    if dim == 5 then return f.boss and 'boss' or 'trash' end
    if dim == 6 then return f.burn and 'burn' or 'no burn' end
    return (#f.deaths > 0) and 'someone died' or 'nobody died'
end

---------------------------------------------------------------------------
-- Problems and what to do
---------------------------------------------------------------------------
local ROLE = nil
local function roleOf(core, class)
    ROLE = ROLE or lib(core, 'lib/classvalue.lua')
    local p = ROLE and ROLE.of(class)
    return p and p.role or nil
end
local function problems(core, D, fights)
    local Ch = lib(core, 'lib/charts.lua')
    local out = {}
    local function add(level, title, fix, evidence) out[#out + 1] = { level = level, title = title, fix = fix, evidence = evidence } end
    if #fights == 0 then return out end
    local list = toonStats(fights)
    -- 1. deaths
    for _, x in ipairs(list) do
        if x.deaths >= 2 then
            local role = roleOf(core, D.classes[x.name:lower()])
            add('do', string.format('%s died %d times', x.name, x.deaths),
                (role == 'tank') and 'The tank dying: more armor class and hit points, the healers healing earlier (their heal % lines), and slows landing first (the shaman).'
                    or 'Not the tank: it is pulling aggro. Let the tank build hate first (assist a little later), use hate-reducing abilities, or watch the AE.',
                string.format('%d deaths in %d fights', x.deaths, #fights))
        end
    end
    -- 2. a damage dealer far behind the others
    local dealers = {}
    for _, x in ipairs(list) do
        local role = roleOf(core, D.classes[x.name:lower()])
        if role == 'melee' or role == 'caster' then dealers[#dealers + 1] = x end
    end
    if #dealers >= 2 and Ch then
        local avgs = {}
        for _, x in ipairs(dealers) do avgs[#avgs + 1] = x.avg end
        local mid = Ch.median(avgs)
        for _, x in ipairs(dealers) do
            if mid > 0 and x.avg < mid * 0.5 then
                add('look', string.format('%s does less than half the damage of the other damage dealers', x.name),
                    'Check it attacks at all (E3 assist on, in melee range, not stuck), its weapons and burns, and its buffs. Toons > Upgrades and Bot watcher show what it uses.',
                    string.format('%s DPS against a middle of %s', commas(x.avg), commas(mid)))
            end
        end
    end
    -- 3. a damage dealer missing from many fights
    for _, x in ipairs(dealers) do
        if #fights >= 6 and x.fights < #fights * 0.5 then
            add('look', string.format('%s did no damage in %d of %d fights', x.name, #fights - x.fights, #fights),
                'It was not attacking: dead, out of range, not assisting (E3 assist settings), or busy (pulling, buffing, meditating).',
                string.format('in the top damage of %d fights only', x.fights))
        end
    end
    -- 4. trends
    if Ch then
        local dps, tps = {}, {}
        for _, f in ipairs(fights) do dps[#dps + 1] = f.dps; tps[#tps + 1] = f.tps end
        local td, tt = Ch.trend(dps), Ch.trend(tps)
        if td and td < -20 then
            add('look', string.format('Group DPS fell %d%% from the first half of these fights to the second', math.floor(-td + 0.5)),
                'Lower mana or endurance later on, buffs that ran out, burns used up early, or harder mobs. Compare by day or by mob (Break it down).', 'the trend line in Overview')
        end
        if tt and tt > 25 then
            add('look', string.format('Damage taken went up %d%%', math.floor(tt + 0.5)),
                'Bigger pulls, harder mobs, or slows not landing (the shaman\'s slow lines) - check the slows fire first in a fight.', 'the damage-taken trend in Overview')
        end
    end
    -- 5. burns
    local bossBurn, bossPlain = {}, {}
    for _, f in ipairs(fights) do if f.boss then if f.burn then bossBurn[#bossBurn + 1] = f.dps else bossPlain[#bossPlain + 1] = f.dps end end end
    local allBurn, allPlain = {}, {}
    for _, f in ipairs(fights) do if f.burn then allBurn[#allBurn + 1] = f.dps else allPlain[#allPlain + 1] = f.dps end end
    local A, Bn = (#bossBurn >= 2 and #bossPlain >= 2) and bossBurn or allBurn, (#bossBurn >= 2 and #bossPlain >= 2) and bossPlain or allPlain
    if Ch and #A >= 2 and #Bn >= 2 then
        local mb, mp = Ch.median(A), Ch.median(Bn)
        if mp > 0 and mb < mp * 1.15 then
            add('look', string.format('Burns add only %d%%', math.floor((mb / mp - 1) * 100 + 0.5)),
                'A burn should lift DPS a lot. Check the burn lines really fire (Toons > Bot watcher: NOT USED YET), that they are not on cooldown when you burn (Play > Burns: Which burns are on cooldown?), and that every toon gets the command.',
                string.format('middle DPS %s with a burn, %s without', commas(mb), commas(mp)))
        end
    end
    -- 6. long trash fights
    local trashLen = {}
    for _, f in ipairs(fights) do if not f.boss then trashLen[#trashLen + 1] = f.dur end end
    if Ch and #trashLen >= 5 and Ch.median(trashLen) > 60 then
        add('idea', string.format('Trash fights take %s in the middle', clock(Ch.median(trashLen))),
            'More area damage on groups (AE lines), fewer mobs per pull, or better damage gear (BiS and Toons > Upgrades).', string.format('%d trash fights', #trashLen))
    end
    -- 7. nobody died, DPS steady: say so
    if #out == 0 then add('ok', 'Nothing looks wrong in these fights', 'Keep going - more fights make the trends surer.', string.format('%d fights', #fights)) end
    return out
end

---------------------------------------------------------------------------
-- Drawing
---------------------------------------------------------------------------
local function chip(core, label, value, color)
    ImGui.TextColored(color[1], color[2], color[3], 1, esc(label))
    ImGui.SameLine()
    ImGui.Text(esc(value))
end

local function drawOverview(core, D, fights)
    local Ch, B = lib(core, 'lib/charts.lua'), lib(core, 'lib/bars.lua')
    local n, combat, dmg, taken, deathsN, burnsN = #fights, 0, 0, 0, 0, 0
    local dps, tps, len = {}, {}, {}
    for _, f in ipairs(fights) do
        combat = combat + f.dur; dmg = dmg + f.group; taken = taken + f.taken; deathsN = deathsN + #f.deaths
        if f.burn then burnsN = burnsN + 1 end
        dps[#dps + 1] = f.dps; tps[#tps + 1] = f.tps; len[#len + 1] = f.dur
    end
    local best = 0
    for _, v in ipairs(dps) do if v > best then best = v end end
    chip(core, 'Fights', tostring(n), { 0.60, 0.75, 0.95 }); ImGui.SameLine(0, 24)
    chip(core, 'In combat', clock(combat), { 0.60, 0.75, 0.95 }); ImGui.SameLine(0, 24)
    chip(core, 'Group DPS', commas(combat > 0 and dmg / combat or 0) .. ' (middle ' .. commas(Ch and Ch.median(dps) or 0) .. ', best ' .. commas(best) .. ')', { 0.94, 0.62, 0.30 })
    chip(core, 'Damage', commas(dmg), { 0.94, 0.62, 0.30 }); ImGui.SameLine(0, 24)
    chip(core, 'Taken a second', commas(combat > 0 and taken / combat or 0), { 0.96, 0.46, 0.46 }); ImGui.SameLine(0, 24)
    chip(core, 'Deaths', tostring(deathsN), { 0.96, 0.46, 0.46 }); ImGui.SameLine(0, 24)
    chip(core, 'Burns', tostring(burnsN), { 0.97, 0.83, 0.42 })
    if not Ch then return end
    local function trendText(v, goodUp)
        local t = Ch.trend(v)
        if not t then return '' end
        local up = t >= 0
        return string.format('  %s %d%%%s', up and 'up' or 'down', math.floor(math.abs(t) + 0.5), ((up == goodUp) and '' or '  (worse)'))
    end
    ImGui.TextColored(0.52, 0.86, 0.62, 1, esc('Group DPS, each fight (oldest first)' .. trendText(dps, true)))
    Ch.line(core, '##fs_dps', dps, { h = 70, color = { 0.94, 0.62, 0.30 }, overlay = 'group DPS' })
    ImGui.TextColored(0.52, 0.86, 0.62, 1, esc('Damage taken a second, each fight' .. trendText(tps, false)))
    Ch.line(core, '##fs_tps', tps, { h = 60, color = { 0.96, 0.46, 0.46 }, overlay = 'taken a second' })
    -- fight lengths, counted in 15-second buckets
    local buckets = {}
    for _, v in ipairs(len) do local i = math.min(12, math.floor(v / 15) + 1); buckets[i] = (buckets[i] or 0) + 1 end
    local hb = {}
    for i = 1, 12 do hb[i] = buckets[i] or 0 end
    ImGui.TextColored(0.52, 0.86, 0.62, 1, 'How long fights take (bars of 15 seconds, the last one 165s and more)')
    Ch.hist(core, '##fs_len', hb, { h = 60, color = { 0.30, 0.58, 0.92 }, min = 0 })
    -- each toon's DPS
    local list = toonStats(fights)
    if #list > 0 and B then
        ImGui.TextColored(0.52, 0.86, 0.62, 1, 'Each toon\'s average DPS (the fights it did damage in) and its share of the group\'s damage')
        local top = list[1].avg > 0 and list[1].avg or 1
        for _, x in ipairs(list) do
            local c = core.classColor(D.classes[x.name:lower()]) or { 0.55, 0.60, 0.80 }
            core.toonButton(x.name, D.classes[x.name:lower()], 'fs_ov_' .. x.name, false)
            ImGui.SameLine(150)
            B.bar(x.avg / top, 260, 12, c, string.format('%s DPS  |  %d%% of the damage', commas(x.avg), math.floor(x.share + 0.5)))
        end
    end
end

-- the whole fight as DPS and Bot watcher wrote it when it ended (Dumps\Fights\<date time> #<id>.lua), from 1.36 on
local FF = {}
local function fightFile(core, f)
    local path = core.dumpDir() .. '/DPS and Bot watcher/Dumps/Fights/' .. os.date('%Y-%m-%d %H-%M-%S', f.t) .. ' #' .. tostring(f.id) .. '.lua'
    local c = FF[path]
    if c ~= nil then return c or nil end
    local d = core.loadData(path)
    FF[path] = (type(d) == 'table') and d or false
    return FF[path] or nil
end
local function pct(a, b) return string.format('%d%%', math.floor((tonumber(a) or 0) / math.max(1, tonumber(b) or 1) * 100 + 0.5)) end
local function critPct(x) return string.format('%d%%', math.floor((x.crits or 0) / math.max(1, x.hits or 1) * 100 + 0.5)) end
-- a table of names that can be clicked (the first column), the chosen one in gold; returns the clicked row
local function pickTable(core, id, headers, rows, chosen)
    local clicked = nil
    if not core.sortTable then return nil end
    core.sortTable.table(id, headers, rows, { max = 300, draw = function(r, ci, ri)
        local text = tostring(r[ci] == nil and '' or r[ci])
        if ci == 1 and r.pick ~= nil then
            local on = chosen == r.pick
            local pushed = 0
            if on and ImGuiCol then if pcall(ImGui.PushStyleColor, ImGuiCol.Text, 0.97, 0.83, 0.42, 1) then pushed = 1 end end
            if ImGui.Selectable(esc(text) .. '##' .. id .. '_p' .. ri, false) then clicked = r.pick end
            if pushed > 0 then pcall(ImGui.PopStyleColor, pushed) end
        else
            local c = r.colors and r.colors[ci]
            if c then ImGui.TextColored(c[1], c[2], c[3], 1, esc(text)) else ImGui.Text(esc(text)) end
        end
    end })
    return clicked
end
local function abilityTable(core, id, ab, total)
    local rows = {}
    for _, a in ipairs(ab or {}) do
        rows[#rows + 1] = { a.name, commas(a.total), a.hits, critPct(a), commas(a.max), commas((a.total or 0) / math.max(1, a.hits or 1)), pct(a.total, total),
            keys = { tostring(a.name):lower(), a.total or 0, a.hits or 0, (a.crits or 0) / math.max(1, a.hits or 1), a.max or 0, (a.total or 0) / math.max(1, a.hits or 1), a.total or 0 } }
    end
    if #rows == 0 then ImGui.TextDisabled('No abilities recorded.'); return end
    if core.sortTable then core.sortTable.table(id, { 'Ability', 'Damage', 'Hits', 'Crit', 'Biggest', 'Average', 'Share' }, rows, { max = 200 }) end
end
local function toonRows(D, list, dur, total)
    local rows = {}
    for _, p in ipairs(list or {}) do
        local active = (p.firstT and p.lastT) and (p.lastT - p.firstT + 1) or dur
        rows[#rows + 1] = { p.name, commas(p.total), commas((p.total or 0) / math.max(1, dur)), p.hits or 0, critPct(p), commas(p.max), pct(p.total, total), clock(active),
            keys = { tostring(p.name):lower(), p.total or 0, (p.total or 0) / math.max(1, dur), p.hits or 0, (p.crits or 0) / math.max(1, p.hits or 1), p.max or 0, p.total or 0, active },
            pick = p.name, colors = { [2] = nil } }
    end
    return rows
end

local function drawMobDetail(core, D, mob)
    ImGui.TextColored(0.97, 0.83, 0.42, 1, esc('Mob: ' .. tostring(mob.name) .. (mob.boss and '  (boss)' or '')))
    ImGui.TextDisabled('These numbers are for this mob across all recorded sessions, not just this fight.')
    local ttkAvg = 0
    if type(mob.ttk) == 'table' and #mob.ttk > 0 then local s = 0 for _, v in ipairs(mob.ttk) do s = s + (tonumber(v) or 0) end ttkAvg = s / #mob.ttk end
    ImGui.Text(esc(string.format('Fought %d, killed %d   engaged %s   average kill %s   your damage %s   its damage %s   biggest hit %s',
        tonumber(mob.fought) or 0, tonumber(mob.kills) or 0, clock(tonumber(mob.secs) or 0), ttkAvg > 0 and clock(ttkAvg) or '-',
        commas(tonumber(mob.dealt) or 0), commas(tonumber(mob.taken) or 0), commas(tonumber(mob.max) or 0))))
    if mob.firstT then ImGui.TextDisabled(esc('First seen ' .. os.date('%Y-%m-%d %H:%M', mob.firstT) .. (mob.lastT and ('   last seen ' .. os.date('%Y-%m-%d %H:%M', mob.lastT)) or ''))) end
    local ST = core.sortTable
    -- what it did to your side, by ability
    local rows = {}
    for _, a in pairs(mob.ab or {}) do
        rows[#rows + 1] = { tostring(a.name or '?'), commas(tonumber(a.total) or 0),
            string.format('%d%%', math.floor((tonumber(a.total) or 0) / math.max(1, tonumber(mob.taken) or 0) * 100 + 0.5)),
            tostring(tonumber(a.hits) or 0), commas(tonumber(a.max) or 0),
            keys = { tostring(a.name or ''):lower(), tonumber(a.total) or 0, (tonumber(a.total) or 0) / math.max(1, tonumber(mob.taken) or 0), tonumber(a.hits) or 0, tonumber(a.max) or 0 } }
    end
    table.sort(rows, function(a, b) return (a.keys[2] or 0) > (b.keys[2] or 0) end)
    if #rows > 0 then
        ImGui.TextColored(0.52, 0.86, 0.62, 1, 'What it did to your side')
        if ST then ST.table('fs_mab', { 'What it did', 'Damage', 'Share', 'Hits', 'Biggest' }, rows) end
    end
    -- who it hit
    local rows2 = {}
    for _, v in pairs(mob.victims or {}) do
        rows2[#rows2 + 1] = { tostring(v.name or '?'), commas(tonumber(v.total) or 0), tostring(tonumber(v.hits) or 0), commas(tonumber(v.max) or 0),
            keys = { tostring(v.name or ''):lower(), tonumber(v.total) or 0, tonumber(v.hits) or 0, tonumber(v.max) or 0 },
            color = core.classColor(D.classes and D.classes[tostring(v.name or ''):lower()]) }
    end
    table.sort(rows2, function(a, b) return (a.keys[2] or 0) > (b.keys[2] or 0) end)
    if #rows2 > 0 then
        ImGui.TextColored(0.52, 0.86, 0.62, 1, 'Who it hit')
        if ST then ST.table('fs_mvic', { 'Toon', 'Damage taken', 'Hits', 'Biggest' }, rows2) end
    end
    local sp = {}
    for k, v in pairs(mob.specials or {}) do sp[#sp + 1] = tostring(k) .. ' x' .. tostring(v) end
    if #sp > 0 then ImGui.Text(esc('Special: ' .. table.concat(sp, ', '))) end
    if type(mob.killedToons) == 'table' and #mob.killedToons > 0 then
        ImGui.TextColored(0.96, 0.46, 0.46, 1, esc('Killed: ' .. table.concat(mob.killedToons, ', ')))
    end
end

-- the chosen fight, broken down: Summary, Toons (and each one's abilities), Mobs (and each mob's toons and their
-- abilities), Taken (by mob, then who it hit and with what), Heals, Casting, Timeline
local function drawFightDetail(core, D, sel)
    local d = fightFile(core, sel)
    st.fdView = st.fdView or 1
    local views = { 'Summary', 'Toons', 'Mobs', 'Taken', 'Heals', 'Casting', 'Timeline' }
    for i, v in ipairs(views) do
        if i > 1 then ImGui.SameLine() end
        local on = st.fdView == i
        local pushed = 0
        if on and ImGuiCol then
            if pcall(ImGui.PushStyleColor, ImGuiCol.Button, 0.55, 0.40, 0.12, 1) then pushed = pushed + 1 end
        end
        if ImGui.SmallButton(v .. '##fd_v' .. i) then st.fdView = i end
        if pushed > 0 then pcall(ImGui.PopStyleColor, pushed) end
    end
    if st.fdView == 1 then
        local first = firstMobName(sel.name)
        local across = D and D.mobIndex and D.mobIndex[normMob(first)]
        if across then
            if ImGui.SmallButton(esc(first .. ' - across all sessions') .. '##fs_mob1') then st.selMobAcross = (st.selMobAcross == first) and nil or first end
            if st.selMobAcross == first then drawMobDetail(core, D, across) end
        end
    end
    if st.fdView ~= 1 and not d then
        ImGui.TextColored(0.96, 0.78, 0.35, 1, 'The full breakdown is kept for fights from EQmanager 1.36 on: DPS and Bot watcher writes every fight as it ends.')
        ImGui.TextDisabled('Fights before that have their summary only (the Summary view). Restart DPS and Bot watcher after updating.')
        return
    end
    local dur = d and d.dur or sel.dur
    local total = d and d.total or sel.group
    if st.fdView == 2 then
        local rows = toonRows(D, d.players, dur, total)
        local c = pickTable(core, 'fd_toons', { 'Toon', 'Damage', 'DPS', 'Hits', 'Crit', 'Biggest', 'Share', 'Active' }, rows, st.fdToon)
        if c then st.fdToon = c end
        for _, p in ipairs(d.players or {}) do
            if p.name == st.fdToon then
                ImGui.TextColored(0.97, 0.83, 0.42, 1, esc(string.format('%s - every ability (%s damage)', p.name, commas(p.total))))
                abilityTable(core, 'fd_tab', p.ab, p.total)
                if type(p.tl5) == 'table' and #p.tl5 > 1 then
                    local Ch = lib(core, 'lib/charts.lua')
                    local vals = {}
                    for i = 1, #p.tl5 do vals[i] = (p.tl5[i] or 0) / 5 end
                    ImGui.TextDisabled('DPS each 5 seconds')
                    if Ch then Ch.line(core, '##fd_ttl', vals, { h = 50, color = core.classColor(p.class) or { 0.55, 0.60, 0.80 } }) end
                end
            end
        end
        if not st.fdToon then ImGui.TextDisabled('Click a toon for every ability it used.') end
    elseif st.fdView == 3 then
        local rows = {}
        for i, m in ipairs(d.mobs or {}) do
            local alive = math.max(1, (m.endT or m.startT or 0) - (m.startT or 0) + 1)
            local best = m.players and m.players[1]
            rows[#rows + 1] = { m.name, commas(m.total), clock(alive), m.dead and 'yes' or 'no', m.boss and 'boss' or '', best and (best.name .. ' ' .. pct(best.total, m.total)) or '',
                keys = { tostring(m.name):lower(), m.total or 0, alive, m.dead and 1 or 0, m.boss and 1 or 0, best and best.total or 0 }, pick = i,
                colors = m.boss and { [1] = { 0.97, 0.83, 0.42 } } or nil }
        end
        local c = pickTable(core, 'fd_mobs', { 'Mob', 'Damage taken', 'Time to kill', 'Killed', 'Boss', 'Top toon' }, rows, st.fdMob)
        if c then st.fdMob, st.fdMobToon = c, nil end
        local m = st.fdMob and d.mobs and d.mobs[st.fdMob]
        if m then
            ImGui.TextColored(0.97, 0.83, 0.42, 1, esc(string.format('%s - who hit it (%s damage in %s)', m.name, commas(m.total), clock(math.max(1, (m.endT or 0) - (m.startT or 0) + 1)))))
            local mrows = toonRows(D, m.players, math.max(1, (m.endT or 0) - (m.startT or 0) + 1), m.total)
            local c2 = pickTable(core, 'fd_mobtoons', { 'Toon', 'Damage', 'DPS', 'Hits', 'Crit', 'Biggest', 'Share', 'Active' }, mrows, st.fdMobToon)
            if c2 then st.fdMobToon = c2 end
            for _, p in ipairs(m.players or {}) do
                if p.name == st.fdMobToon then
                    ImGui.TextColored(0.97, 0.83, 0.42, 1, esc(p.name .. ' on ' .. m.name .. ' - every ability'))
                    abilityTable(core, 'fd_mobab', p.ab, p.total)
                end
            end
            local across = D and D.mobIndex and D.mobIndex[normMob(m.name)]
            if across then ImGui.Separator(); drawMobDetail(core, D, across) end
        else ImGui.TextDisabled('Click a mob for who hit it, then a toon for its abilities on that mob.') end
    elseif st.fdView == 4 then
        local inc = d.incoming or {}
        ImGui.Text(esc(string.format('Damage taken: %s in %d hits (biggest %s), %s a second', commas(inc.total), inc.hits or 0, commas(inc.max), commas((inc.total or 0) / math.max(1, dur)))))
        local rows = {}
        for i, m in ipairs(inc.byMob or {}) do
            rows[#rows + 1] = { m.name, commas(m.total), m.hits or 0, commas(m.max), critPct(m), pct(m.total, inc.total),
                keys = { tostring(m.name):lower(), m.total or 0, m.hits or 0, m.max or 0, (m.crits or 0) / math.max(1, m.hits or 1), m.total or 0 }, pick = i }
        end
        local c = pickTable(core, 'fd_taken', { 'Mob', 'Damage', 'Hits', 'Biggest', 'Crit', 'Share' }, rows, st.fdTaken)
        if c then st.fdTaken = c end
        local m = st.fdTaken and inc.byMob and inc.byMob[st.fdTaken]
        if m then
            ImGui.TextColored(0.97, 0.83, 0.42, 1, esc(m.name .. ' - who it hit'))
            local r2 = {}
            for _, v in ipairs(m.byTarget or {}) do r2[#r2 + 1] = { v.name, commas(v.total), v.hits or 0, commas(v.max), keys = { tostring(v.name):lower(), v.total or 0, v.hits or 0, v.max or 0 } } end
            if core.sortTable then core.sortTable.table('fd_takentgt', { 'Toon', 'Damage', 'Hits', 'Biggest' }, r2) end
            ImGui.TextColored(0.97, 0.83, 0.42, 1, esc(m.name .. ' - with what'))
            abilityTable(core, 'fd_takenab', m.ab, m.total)
        end
    elseif st.fdView == 5 then
        local rows = {}
        for i, h in ipairs(d.heals or {}) do
            rows[#rows + 1] = { h.name, commas(h.total), h.count or 0, commas(h.max), commas((h.total or 0) / math.max(1, dur)),
                keys = { tostring(h.name):lower(), h.total or 0, h.count or 0, h.max or 0, h.total or 0 }, pick = i }
        end
        if #rows == 0 then ImGui.TextDisabled('No heals recorded in this fight.') end
        local c = pickTable(core, 'fd_heals', { 'Healer', 'Healed', 'Heals', 'Biggest', 'HPS' }, rows, st.fdHeal)
        if c then st.fdHeal = c end
        local h = st.fdHeal and d.heals and d.heals[st.fdHeal]
        if h then
            local r1, r2 = {}, {}
            for _, x in ipairs(h.bySpell or {}) do r1[#r1 + 1] = { x.name, commas(x.total), x.count or 0, commas(x.max), keys = { tostring(x.name):lower(), x.total or 0, x.count or 0, x.max or 0 } } end
            for _, x in ipairs(h.byTarget or {}) do r2[#r2 + 1] = { x.name, commas(x.total), x.count or 0, keys = { tostring(x.name):lower(), x.total or 0, x.count or 0 } } end
            ImGui.TextColored(0.97, 0.83, 0.42, 1, esc(h.name .. ' - spells'))
            if core.sortTable then core.sortTable.table('fd_hspell', { 'Spell', 'Healed', 'Casts', 'Biggest' }, r1) end
            ImGui.TextColored(0.97, 0.83, 0.42, 1, esc(h.name .. ' - who it healed'))
            if core.sortTable then core.sortTable.table('fd_htgt', { 'Toon', 'Healed', 'Heals' }, r2) end
        end
    elseif st.fdView == 6 then
        local rows = {}
        for _, c in ipairs(d.casting or {}) do
            rows[#rows + 1] = { c.name, c.interrupts or 0, c.fizzles or 0, table.concat(c.what or {}, ', '), keys = { tostring(c.name):lower(), c.interrupts or 0, c.fizzles or 0 } }
        end
        if #rows == 0 then ImGui.TextDisabled('No interrupts or fizzles in this fight.')
        elseif core.sortTable then core.sortTable.table('fd_cast', { 'Toon', 'Interrupted', 'Fizzled', 'What was interrupted (why)' }, rows) end
        if #(d.unknowns or {}) > 0 then
            ImGui.TextColored(0.97, 0.83, 0.42, 1, 'Damage whose source was not known')
            local r2 = {}
            for _, u in ipairs(d.unknowns) do r2[#r2 + 1] = { tostring(u.name), commas(u.total), u.hits or 0, tostring(u.guess or ''), keys = { tostring(u.name):lower(), u.total or 0, u.hits or 0 } } end
            if core.sortTable then core.sortTable.table('fd_unknown', { 'Source', 'Damage', 'Hits', 'Best guess' }, r2) end
        end
    elseif st.fdView == 7 then
        local Ch = lib(core, 'lib/charts.lua')
        local vals = {}
        for i = 1, math.max(#(d.tl or {}), 1) do vals[i] = (d.tl and d.tl[i]) or 0 end
        local t = Ch and Ch.trend(vals)
        ImGui.TextColored(0.52, 0.86, 0.62, 1, esc('The group\'s damage each second' .. (t and string.format('  (second half %s %d%%)', t >= 0 and 'up' or 'down', math.floor(math.abs(t) + 0.5)) or '')))
        if Ch then Ch.line(core, '##fd_tl', vals, { h = 80, color = { 0.94, 0.62, 0.30 } }) end
        for _, p in ipairs(d.players or {}) do
            if type(p.tl5) == 'table' and #p.tl5 > 1 then
                local v2 = {}
                for i = 1, #p.tl5 do v2[i] = (p.tl5[i] or 0) / 5 end
                ImGui.TextDisabled(esc(p.name .. ' - DPS each 5 seconds'))
                if Ch then Ch.line(core, '##fd_tl_' .. p.name, v2, { h = 36, color = core.classColor(p.class) or { 0.55, 0.60, 0.80 } }) end
            end
        end
    end
end

local function drawFights(core, fights)
    local ST = core.sortTable
    local rows = {}
    for _, f in ipairs(fights) do
        local bestWho, bestV = '', 0
        for who, v in pairs(f.toons) do if v > bestV or (v == bestV and (bestWho == '' or who < bestWho)) then bestWho, bestV = who, v end end
        rows[#rows + 1] = { os.date('%m-%d %H:%M', f.t), f.name, clock(f.dur), f.mobs, commas(f.dps), commas(f.tps), #f.deaths, f.burn and 'yes' or '', bestWho ~= '' and (bestWho .. ' ' .. commas(bestV)) or '',
            keys = { f.t, f.name:lower(), f.dur, f.mobs, f.dps, f.tps, #f.deaths, f.burn and 1 or 0, bestV },
            tip = (#f.bosses > 0 and ('Boss: ' .. table.concat(f.bosses, ', ') .. '\n') or '') .. (#f.deaths > 0 and ('Died: ' .. table.concat(f.deaths, ', ')) or 'Nobody died.'),
            color = f.boss and { 0.97, 0.83, 0.42 } or nil }
    end
    for i, r in ipairs(rows) do r.fight = fights[i] end
    if ST then
        ST.table('fs_fights', { 'When', 'Fight', 'Length', 'Mobs', 'Group DPS', 'Taken/s', 'Deaths', 'Burn', 'Best toon' }, rows, { max = 400, tipCol = 2,
            draw = function(r, ci, ri)
                local c = (ci == 2 and r.color) or nil
                local text = tostring(r[ci] == nil and '' or r[ci])
                if ci == 2 and r.fight then
                    local on = st.selFight == (r.fight.id .. '|' .. r.fight.t)
                    local pushed = 0
                    if on and ImGuiCol then if pcall(ImGui.PushStyleColor, ImGuiCol.Text, 0.97, 0.83, 0.42, 1) then pushed = 1 end end
                    if ImGui.Selectable(esc(text) .. '##fs_sel' .. ri, false) then st.selFight = r.fight.id .. '|' .. r.fight.t end
                    if pushed > 0 then pcall(ImGui.PopStyleColor, pushed) end
                    if r.tip and ImGui.IsItemHovered() then ImGui.SetTooltip(esc(r.tip .. '\nClick: its details below.')) end
                elseif c then ImGui.TextColored(c[1], c[2], c[3], 1, esc(text))
                else ImGui.Text(esc(text)) end
            end })
    else for _, r in ipairs(rows) do ImGui.Text(esc(table.concat({ r[1], r[2], r[3], r[5] }, '  '))) end end
    ImGui.TextDisabled('Gold: a fight with a boss. Click a fight\'s name for its details.')
    -- the chosen fight in detail (the newest until you pick one)
    local sel = nil
    for _, f in ipairs(fights) do if st.selFight == (f.id .. '|' .. f.t) then sel = f end end
    if not sel and #fights > 0 then sel = fights[#fights] end
    if sel then
        ImGui.Separator()
        ImGui.TextColored(0.97, 0.83, 0.42, 1, esc(core.withIcon('FA_CROSSHAIRS', string.format('Fight details: %s  -  %s, %s', sel.name, os.date('%Y-%m-%d %H:%M', sel.t), clock(sel.dur)))))
        if st.lastSel ~= sel.id .. '|' .. sel.t then st.lastSel = sel.id .. '|' .. sel.t; st.fdToon, st.fdMob, st.fdMobToon, st.fdTaken, st.fdHeal = nil, nil, nil, nil, nil end
        drawFightDetail(core, st.data, sel)
    end
    if sel and (st.fdView or 1) == 1 then
        ImGui.Text(esc(string.format('%d mob%s   group DPS %s   damage %s   taken %s (%s a second)%s', sel.mobs, sel.mobs == 1 and '' or 's', commas(sel.dps), commas(sel.group),
            commas(sel.taken), commas(sel.tps), (#sel.bosses > 0) and ('   boss: ' .. table.concat(sel.bosses, ', ')) or '')))
        if sel.burn then ImGui.TextColored(0.97, 0.62, 0.30, 1, esc('Burn: yes' .. (sel.burnWhy and (' (' .. tostring(sel.burnWhy) .. ')') or ''))) end
        local B = lib(core, 'lib/bars.lua')
        local order = {}
        for who, v in pairs(sel.toons) do order[#order + 1] = { who = who, v = v } end
        table.sort(order, function(a, b) return a.v > b.v end)
        local top = (order[1] and order[1].v > 0) and order[1].v or 1
        for _, o in ipairs(order) do
            local cls = st.data and st.data.classes and st.data.classes[o.who:lower()]
            core.toonButton(o.who, cls, 'fs_d_' .. o.who, false)
            ImGui.SameLine(150)
            if B then B.bar(o.v / top, 280, 12, core.classColor(cls) or B.BLUE, string.format('%s DPS  (%d%% of the group)', commas(o.v), math.floor(o.v / math.max(1, sel.dps) * 100 + 0.5)))
            else ImGui.Text(commas(o.v)) end
        end
        for _, d in ipairs(sel.deathInfo or {}) do
            ImGui.TextColored(0.96, 0.46, 0.46, 1, esc(string.format('%s died at %s%s', tostring(d.toon), os.date('%H:%M:%S', d.t), d.killer and (' - killed by ' .. tostring(d.killer)) or '')))
        end
        if #order == 0 then ImGui.TextDisabled('No per-toon numbers for this fight.') end
    end
end

local function drawBreakdown(core, fights)
    local Ch, B = lib(core, 'lib/charts.lua'), lib(core, 'lib/bars.lua')
    ImGui.SetNextItemWidth(180)
    local nd = ImGui.Combo('Break it down by##fs_dim', st.dim, DIMS, #DIMS)
    if type(nd) == 'number' and DIMS[nd] then st.dim = nd end
    local groups, order = {}, {}
    for _, f in ipairs(fights) do
        local k = bucket(f, st.dim)
        local g = groups[k]
        if not g then g = { name = k, n = 0, dps = {}, len = 0, taken = 0, deaths = 0, burns = 0, combat = 0 }; groups[k] = g; order[#order + 1] = g end
        g.n = g.n + 1; g.dps[#g.dps + 1] = f.dps; g.len = g.len + f.dur; g.taken = g.taken + f.taken; g.deaths = g.deaths + #f.deaths; g.combat = g.combat + f.dur
        if f.burn then g.burns = g.burns + 1 end
    end
    local rows, top = {}, 1
    for _, g in ipairs(order) do
        local sum, best = 0, 0
        for _, v in ipairs(g.dps) do sum = sum + v; if v > best then best = v end end
        g.avg = sum / math.max(1, #g.dps)
        if g.avg > top then top = g.avg end
        rows[#rows + 1] = { g.name, g.n, commas(g.avg), commas(best), clock(g.len / math.max(1, g.n)), commas(g.taken / math.max(1, g.combat)), g.deaths, g.burns,
            keys = { g.name:lower(), g.n, g.avg, best, g.len / math.max(1, g.n), g.taken / math.max(1, g.combat), g.deaths, g.burns } }
    end
    if core.sortTable then core.sortTable.table('fs_break', { DIMS[st.dim], 'Fights', 'Avg DPS', 'Best DPS', 'Avg length', 'Taken/s', 'Deaths', 'Burns' }, rows, { max = 200 }) end
    if B and #order > 0 then
        ImGui.TextColored(0.52, 0.86, 0.62, 1, 'Average group DPS for each')
        table.sort(order, function(a, b) if a.avg ~= b.avg then return a.avg > b.avg end return a.name:lower() < b.name:lower() end)
        for i, g in ipairs(order) do
            if i > 20 then break end
            ImGui.Text(esc(#g.name > 24 and (g.name:sub(1, 23) .. '.') or g.name))
            ImGui.SameLine(190)
            B.bar(g.avg / top, 260, 11, B.BLUE, string.format('%s  (%d fight%s)', commas(g.avg), g.n, g.n == 1 and '' or 's'))
        end
    end
end

local function drawToons(core, D, fights)
    local Ch = lib(core, 'lib/charts.lua')
    local list = toonStats(fights)
    local rows = {}
    for _, x in ipairs(list) do
        rows[#rows + 1] = { x.name, tostring(D.classes[x.name:lower()] or '?'), x.fights, commas(x.avg), commas(x.best), commas(x.worst), string.format('%d%%', math.floor(x.share + 0.5)), x.deaths,
            keys = { x.name:lower(), tostring(D.classes[x.name:lower()] or ''), x.fights, x.avg, x.best, x.worst, x.share, x.deaths },
            color = core.classColor(D.classes[x.name:lower()]) }
    end
    if core.sortTable then core.sortTable.table('fs_toons', { 'Toon', 'Class', 'Fights', 'Avg DPS', 'Best', 'Worst', 'Share', 'Deaths' }, rows) end
    if Ch then
        for _, x in ipairs(list) do
            local t = Ch.trend(x.series)
            ImGui.TextColored(0.52, 0.86, 0.62, 1, esc(string.format('%s - DPS each fight%s', x.name, t and string.format('  (%s %d%%)', t >= 0 and 'up' or 'down', math.floor(math.abs(t) + 0.5)) or '')))
            Ch.line(core, '##fs_t_' .. x.name, x.series, { h = 40, color = core.classColor(D.classes[x.name:lower()]) or { 0.55, 0.60, 0.80 } })
        end
    end
end

local LV = { ['do'] = { 'Do this', { 0.96, 0.46, 0.46 }, 'FA_EXCLAMATION_TRIANGLE' }, look = { 'Worth a look', { 0.96, 0.70, 0.36 }, 'FA_EYE' },
    idea = { 'An idea', { 0.60, 0.75, 0.95 }, 'FA_LIGHTBULB_O' }, ok = { 'Good', { 0.40, 0.86, 0.52 }, 'FA_CHECK_CIRCLE' } }
local function drawProblems(core, D, fights)
    local list = problems(core, D, fights)
    for i, p in ipairs(list) do
        local L = LV[p.level] or LV.idea
        ImGui.TextColored(L[2][1], L[2][2], L[2][3], 1, esc(core.withIcon(L[3], L[1] .. ': ' .. p.title)))
        ImGui.TextWrapped(esc('      What to do: ' .. p.fix))
        if p.evidence then ImGui.TextDisabled(esc('      From: ' .. p.evidence)) end
    end
    ImGui.TextDisabled('Worked out from the fights shown (the filters above count). More fights make it surer.')
end

local function draw(ctx)
    local core = ctx.core
    -- every dump folder used is remembered, so its old Progressive files are read too after a move
    local cfg = ctx.cfg
    if cfg then
        cfg.dumpDirsSeen = type(cfg.dumpDirsSeen) == 'table' and cfg.dumpDirsSeen or {}
        local now, known = core.dumpDir(), false
        for _, d in ipairs(cfg.dumpDirsSeen) do if tostring(d):lower() == tostring(now):lower() then known = true end end
        if not known then cfg.dumpDirsSeen[#cfg.dumpDirsSeen + 1] = now; core.markDirty() end
        st.extraDumpDirs = cfg.dumpDirsSeen
    end
    local D = load(core)
    if not D.found then
        ImGui.TextColored(0.96, 0.78, 0.35, 1, 'No DPS and Bot watcher history in this dump folder yet - start it (DPS & bots) and fight a little.')
        return
    end
    -- filters
    ImGui.SetNextItemWidth(150)
    local nr = ImGui.Combo('##fs_range', st.range, RANGES, #RANGES)
    if type(nr) == 'number' and RANGES[nr] then st.range = nr end
    ImGui.SameLine()
    local b1 = ImGui.Checkbox('Bosses only##fs_boss', st.bosses); if type(b1) == 'boolean' then st.bosses = b1 end
    ImGui.SameLine()
    local b2 = ImGui.Checkbox('Burns only##fs_burn', st.burns); if type(b2) == 'boolean' then st.burns = b2 end
    ImGui.SameLine()
    ImGui.SetNextItemWidth(90)
    local ml = ImGui.InputInt('s and longer##fs_min', st.minLen or 0)
    if type(ml) == 'number' then st.minLen = math.max(0, ml) end
    ImGui.SameLine()
    ImGui.SetNextItemWidth(150)
    st.mob = ImGui.InputText(core.withIcon('FA_SEARCH', 'Mob') .. '##fs_mob', st.mob) or st.mob
    local fights = filtered(D)
    ImGui.TextDisabled(esc(string.format('%d of %d fights shown.', #fights, #D.fights)))
    -- where they came from (every dump file, read when EQmanager loads)
    if D.sources and #D.sources > 0 then
        local parts = {}
        for _, x in ipairs(D.sources) do parts[#parts + 1] = string.format('%s: %d', x.label, x.fights) end
        ImGui.SameLine()
        ImGui.TextDisabled(esc('  From ' .. #D.sources .. ' file' .. (#D.sources == 1 and '' or 's') .. ' (hover)'))
        if ImGui.IsItemHovered() then ImGui.SetTooltip(esc('Every fight from every dump file, each counted once:\n' .. table.concat(parts, '\n') .. '\n(a fight already in an earlier file counts there, so a later one can show 0)')) end
    end
    -- every history file found, and what is in it (also in Troubleshoot, so in the one dump)
    if D.sources and ImGui.CollapsingHeader(esc(string.format('History files found (%d)', #D.sources)) .. '###fs_hist') then
        for _, x in ipairs(D.sources) do
            ImGui.Bullet(); ImGui.SameLine()
            ImGui.TextWrapped(esc(string.format('%s - %d session%s, %d fight%s in it, %d new here', x.label, x.sessions or 0, (x.sessions or 0) == 1 and '' or 's',
                x.inFile or x.fights, (x.inFile or x.fights) == 1 and '' or 's', x.fights)))
        end
        ImGui.TextDisabled('Looked for under the dump folder, the lua folder (DPS and Bot watcher\'s old copy kept its own there), MacroQuest\'s config folder and OneDrive.')
    end
    if #D.fights == 0 then
        ImGui.TextColored(0.96, 0.78, 0.35, 1, 'No fights recorded yet. DPS and Bot watcher records each fight while it runs; come back after a few.')
        -- why: what this PC's sessions were (a hub like the Plane of Tranquility has no fights)
        local S = D.sessions or {}
        if #S > 0 then
            local combat, zones, zs = 0, {}, {}
            for _, x in ipairs(S) do
                combat = combat + (x.combat or 0)
                for _, z in ipairs(x.zones or {}) do if not zones[z] then zones[z] = true; zs[#zs + 1] = z end end
            end
            ImGui.TextWrapped(esc(string.format('This PC has %d session%s recorded (%s to %s), in %s, with %d seconds in combat%s.', #S, #S == 1 and '' or 's',
                os.date('%m-%d', S[1].first), os.date('%m-%d', S[#S].first), table.concat(zs, ', '), combat,
                combat == 0 and ' - no fighting was seen, so there are no fights to show' or '')))
        end
        ImGui.TextWrapped('Play on another PC too? Each PC keeps its own dump folder. Copy that PC\'s Progressive file (DPS and Bot watcher\\Dumps\\Progressive dumps\\Progressive file.txt) into this PC\'s folder below under another name - "Progressive file - from my desktop.txt" - and Fight stats reads it too (each fight counts once).')
        if ImGui.SmallButton('Open this PC\'s Progressive dumps folder##fs_openprog') then core.openFolder(core.dumpDir() .. '/DPS and Bot watcher/Dumps/Progressive dumps') end
        return
    end
    if ImGui.BeginTabBar('fs_views') then
        local views = {
            { 'FA_TACHOMETER', 'Overview', function() drawOverview(core, D, fights) end },
            { 'FA_LIST', 'Fights', function() drawFights(core, fights) end },
            { 'FA_PIE_CHART', 'Break it down', function() drawBreakdown(core, fights) end },
            { 'FA_USERS', 'Toons', function() drawToons(core, D, fights) end },
            { 'FA_MEDKIT', 'Problems & fixes', function() drawProblems(core, D, fights) end },
        }
        for i, v in ipairs(views) do
            if ImGui.BeginTabItem(core.withIcon(v[1], v[2]) .. '##fs_v' .. i) then
                local ok, err = pcall(v[3])
                if not ok then ImGui.TextColored(0.96, 0.46, 0.46, 1, esc(tostring(err))) end
                ImGui.EndTabItem()
            end
        end
        ImGui.EndTabBar()
    end
end

return {
    id = 'fightstats',
    label = 'Fight stats',
    group = 'DPS',
    icon = 'FA_LINE_CHART',
    order = 20,
    version = '1.21',
    draw = draw,
    tick = tick,
}
