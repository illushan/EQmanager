-- lib/spawnwatch.lua : watch the zone for spawns by name (NPCSpawnLog / MobMonitor, built into Maps > Spawn watch).
-- For each name on the list: the moment it is up, where it first stood (kept), where it is now (live) and how
-- far it has moved; when it is gone. Every "up" and "gone" goes to <dump folder>\Maps\Spawn log.txt, a history
-- over sessions, from which the time it takes to come back is worked out (the middle of the gaps).
local mq = require('mq')
local W = { live = {}, nextScan = 0, events = {} }

local function trim(s) return (tostring(s or ''):gsub('^%s+', ''):gsub('%s+$', '')) end

function W.opts(cfg)
    cfg.maps = type(cfg.maps) == 'table' and cfg.maps or {}
    local o = cfg.maps.watch
    if type(o) ~= 'table' then o = { names = {}, npcs = true, pcs = false, exact = false, log = true, alert = true }; cfg.maps.watch = o end
    o.names = type(o.names) == 'table' and o.names or {}
    return o
end

function W.logPath(core) return core.dumpDir() .. '/Maps/Spawn log.txt' end

local function zoneShort()
    local ok, z = pcall(function() return mq.TLO.Zone.ShortName() end)
    return ok and z and tostring(z):lower() or '?'
end

-- the first spawn matching a name (NPCs and/or PCs, exact or part of the name)
local function find(name, o)
    local kinds = {}
    if o.npcs ~= false then kinds[#kinds + 1] = 'npc' end
    if o.pcs == true then kinds[#kinds + 1] = 'pc' end
    local low = name:lower()
    for _, k in ipairs(kinds) do
        local search = k .. ' "' .. name .. '"'
        local okN, n = pcall(function() return mq.TLO.SpawnCount(search)() end)
        for i = 1, math.min(tonumber(okN and n or 0) or 0, 20) do
            local okS, sp = pcall(function() return mq.TLO.NearestSpawn(i .. ', ' .. search) end)
            if okS and sp then
                local okD, id, nm, Y, X, Z, typ = pcall(function() return sp.ID(), sp.CleanName(), sp.Y(), sp.X(), sp.Z(), sp.Type() end)
                if okD and id and tostring(typ or '') ~= 'Corpse' then
                    local clean = tostring(nm or ''):lower()
                    if (o.exact and clean == low) or (not o.exact and clean:find(low, 1, true)) then
                        return { id = id, name = tostring(nm), y = tonumber(Y) or 0, x = tonumber(X) or 0, z = tonumber(Z) or 0, sp = sp }
                    end
                end
            end
        end
    end
    return nil
end

local function writeLog(core, line)
    core.ensureDir(core.dumpDir() .. '/Maps')
    local p = W.logPath(core)
    local f = io.open(p, 'ab')
    if f then f:write(line .. '\r\n'); f:close() end
end

-- look for every watched name (every 2 seconds); a new "up" is logged and, if asked, announced
function W.tick(core, cfg)
    local o = W.opts(cfg)
    local now = os.time()
    if now < W.nextScan then return end
    W.nextScan = now + 2
    local zone = zoneShort()
    for _, raw in ipairs(o.names) do
        local name = trim(raw)
        if name ~= '' then
            local key = zone .. '|' .. name:lower()
            local L = W.live[key] or { name = name, zone = zone }
            W.live[key] = L
            local s = find(name, o)
            if s then
                if not L.up or L.id ~= s.id then
                    L.up, L.id, L.first, L.upAt = true, s.id, { y = s.y, x = s.x, z = s.z }, now
                    L.shown = s.name
                    if o.log ~= false then writeLog(core, string.format('%s | up | %s | %s | %.1f, %.1f, %.1f | id %s', os.date('%Y-%m-%d %H:%M:%S', now), zone, s.name, s.y, s.x, s.z, tostring(s.id))) end
                    if o.alert ~= false then
                        print(string.format('\ag[EQmanager]\ax \ay%s\ax is up in %s at %.0f, %.0f', s.name, zone, s.y, s.x))
                        pcall(mq.cmd, '/beep')
                    end
                    W.events[#W.events + 1] = { t = now, kind = 'up', zone = zone, name = s.name }
                end
                L.now = { y = s.y, x = s.x, z = s.z }
                L.lastSeen = now
                L.moved = math.sqrt((s.y - L.first.y) ^ 2 + (s.x - L.first.x) ^ 2)
            elseif L.up then
                L.up = false
                L.goneAt = now
                local mins = math.floor((now - (L.upAt or now)) / 60)
                if o.log ~= false then writeLog(core, string.format('%s | gone | %s | %s | after %dm', os.date('%Y-%m-%d %H:%M:%S', now), zone, L.shown or name, mins)) end
                W.events[#W.events + 1] = { t = now, kind = 'gone', zone = zone, name = L.shown or name }
            end
        end
    end
end

local function stamp(s)
    local y, mo, d, h, mi, se = tostring(s):match('(%d+)%-(%d+)%-(%d+) (%d+):(%d+):(%d+)')
    if not y then return nil end
    return os.time({ year = tonumber(y), month = tonumber(mo), day = tonumber(d), hour = tonumber(h), min = tonumber(mi), sec = tonumber(se) })
end

-- the history for one name in one zone: { ups = n, lastUp, respawn = middle gap in seconds or nil, spots = {...} }
function W.history(core, zone, name)
    local text = core.readFile(W.logPath(core)) or ''
    local low, zl = tostring(name):lower(), tostring(zone):lower()
    local ups, gones, spots = {}, {}, {}
    for line in text:gmatch('[^\r\n]+') do
        local t, kind, z, n, rest = line:match('^(.-) | (%a+) | (.-) | (.-) | (.*)$')
        if t and z:lower() == zl and n:lower():find(low, 1, true) then
            local ts = stamp(t)
            if kind == 'up' and ts then
                ups[#ups + 1] = ts
                local y, x = rest:match('^([%-%d%.]+), ([%-%d%.]+)')
                if y then spots[#spots + 1] = { y = tonumber(y), x = tonumber(x), t = ts } end
            elseif kind == 'gone' and ts then gones[#gones + 1] = ts end
        end
    end
    -- the time from each "gone" to the next "up"
    local gaps = {}
    for _, g in ipairs(gones) do
        for _, u in ipairs(ups) do if u > g then gaps[#gaps + 1] = u - g; break end end
    end
    table.sort(gaps)
    local mid = nil
    if #gaps > 0 then mid = gaps[math.floor((#gaps + 1) / 2)] end
    return { ups = #ups, lastUp = ups[#ups], respawn = mid, gaps = #gaps, spots = spots }
end

return W
