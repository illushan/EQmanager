--[[
  turnin.lua - this toon hands items to an NPC, as the Nightveil tool does (Tools > Turn-ins).
  EQmanager writes the request (<dump folder>\Turn-in requests\<this toon>.lua: the NPC and the items)
  and runs this on the toon. Not in a fight. The NPC must be in this zone and within 20 (it is targeted
  by name). Only items in bags are handed in; No Drop items only when the preset says so. Each item:
  pick one up (/ctrl), click the NPC, press Give - until there are none left. Anything left on the
  cursor goes back into the bags. The result is saved next to the request for the tab.
]]
local mq = require('mq')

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

local me = tostring(mq.TLO.Me.CleanName() or 'unknown')
local dir = dumpDir() .. '/Turn-in requests'
ensureDir(dir)
local reqPath = dir .. '/' .. me .. '.lua'
local req = nil
do
    local f = loadfile(reqPath)
    local ok, t = false, nil
    if f then ok, t = pcall(f) end
    if ok and type(t) == 'table' then req = t end
end
os.remove(reqPath)
local function say(m) print('\ag[EQmanager turn-in]\ax ' .. m) end
local function finish(ok, msg, given)
    say(msg)
    pcall(mq.pickle, dir .. '/' .. me .. ' result.lua', { ok = ok, msg = msg, given = given or 0, at = os.date('%Y-%m-%d %H:%M:%S') })
end
local function putBack() for _ = 1, 5 do if not mq.TLO.Cursor.ID() then return end; mq.cmd('/autoinventory'); mq.delay(300) end end
if not req or not req.npc or type(req.items) ~= 'table' then finish(false, 'no request found for ' .. me .. '.'); return end
if (req.at or 0) > 0 and os.time() - req.at > 120 then finish(false, 'the request was older than 2 minutes - nothing was done.'); return end
local fight = false
pcall(function() if mq.TLO.Me.Combat() or tostring(mq.TLO.Me.CombatState() or '') == 'COMBAT' then fight = true end end)
if fight then finish(false, 'in a fight - try again after it.'); return end
if mq.TLO.Cursor.ID() then finish(false, 'something is already on the cursor - put it away first.'); return end
-- the NPC: targeted by name, and near
mq.cmdf('/mqt npc %s', req.npc)
mq.delay(1000, function() return tostring(mq.TLO.Target.CleanName() or '') ~= '' end)
local tn = tostring(mq.TLO.Target.CleanName() or '')
if tn:lower() ~= tostring(req.npc):lower() then finish(false, req.npc .. ' is not here (could not target it).'); return end
if (tonumber(mq.TLO.Target.Distance3D()) or 999) > 20 then finish(false, req.npc .. ' is too far away - walk up to it (within 20).'); return end
local exempt = {}
for _, n in ipairs(req.noDropOk or {}) do exempt[tostring(n):lower()] = true end
local given = 0
for _, name in ipairs(req.items) do
    for _ = 1, 200 do
        local it = mq.TLO.FindItem('=' .. name)
        if not it() then break end
        local slot = tonumber(it.ItemSlot()) or 0
        if slot <= 22 or slot > 32 then break end                -- only items in bags
        if it.NoDrop() and not exempt[name:lower()] then break end
        mq.cmdf('/ctrl /itemnotify "%s" leftmouseup', name)
        local t0 = mq.gettime()
        while not mq.TLO.Cursor.ID() and mq.gettime() - t0 < 5000 do mq.delay(10) end
        mq.delay(100)
        if not mq.TLO.Cursor.ID() then break end
        mq.cmd('/click left target')
        t0 = mq.gettime()
        while mq.TLO.Cursor.ID() and mq.gettime() - t0 < 3000 do mq.delay(10) end
        mq.delay(100)
        if mq.TLO.Cursor.ID() then putBack(); break end
        mq.cmd('/notify GiveWnd GVW_Give_Button leftmouseup')
        t0 = mq.gettime()
        while not mq.TLO.Cursor.ID() and mq.gettime() - t0 < 2000 do mq.delay(10) end
        putBack()
        given = given + 1
        mq.delay(300)
    end
end
local scrip = tonumber(mq.TLO.FindItemCount('=' .. tostring(req.reward or 'Nightveil Scrip'))()) or 0
finish(true, string.format('handed in %d item%s to %s%s.', given, given == 1 and '' or 's', req.npc, req.reward and string.format(' - %s now: %d', req.reward, scrip) or ''), given)
