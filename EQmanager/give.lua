--[[
  give.lua - this toon gives an item to another toon, the way EZInventory does it.
    Inventory > an item in bags > Give - EQmanager writes the request
    (<dump folder>\Give requests\<this toon>.lua) and runs this on the toon that has the item.
  Steps: not in a fight; the item is here, in bags (not worn), and not No Drop; it is picked up
  (the whole stack, or one); the other toon must be in this zone - if it is further than 15, this
  toon walks there with MQ2Nav (30 seconds at most); it is targeted and clicked to open the trade
  window; the item goes in; the other toon is told to press Trade, then this one does. If anything
  fails the item goes back into the bags and the trade is cancelled. The result is saved next to the
  request for the Inventory tab.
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
local dir = dumpDir() .. '/Give requests'
ensureDir(dir)
local reqPath = dir .. '/' .. me .. '.lua'
local req = nil
do
    local f = loadfile(reqPath)
    local ok, t = false, nil
    if f then ok, t = pcall(f) end
    if ok and type(t) == 'table' then req = t end
end
os.remove(reqPath)            -- a request is done once

local function say(msg) print('\ag[EQmanager give]\ax ' .. msg) end
local function finish(ok, msg)
    say(msg)
    pcall(mq.pickle, dir .. '/' .. me .. ' result.lua', { ok = ok, msg = msg, at = os.date('%Y-%m-%d %H:%M:%S'), item = req and req.item, to = req and req.to })
end
local function putBack()
    for _ = 1, 5 do
        if not mq.TLO.Cursor.ID() then return end
        mq.cmd('/autoinventory')
        mq.delay(300)
    end
end
local function tradeOpen() local ok, v = pcall(function() return mq.TLO.Window('TradeWnd').Open() end); return ok and v == true end

if not req or not req.item or not req.to then finish(false, 'no request found for ' .. me .. '.'); return end
if (req.at or 0) > 0 and os.time() - req.at > 120 then finish(false, 'the request was older than 2 minutes - nothing was done.'); return end
-- not in a fight
local fight = false
pcall(function()
    if mq.TLO.Me.Combat() then fight = true end
    if tostring(mq.TLO.Me.CombatState() or '') == 'COMBAT' then fight = true end
end)
if fight then finish(false, 'in a fight - try again after it.'); return end
if mq.TLO.Cursor.ID() then finish(false, 'something is already on the cursor - put it away first.'); return end
local it = mq.TLO.FindItem('=' .. req.item)
if not it() then finish(false, req.item .. ' is not on ' .. me .. '.'); return end
if it.NoDrop() then finish(false, req.item .. ' is No Drop - it cannot be traded.'); return end
local slot = tonumber(it.ItemSlot()) or 0
if slot <= 22 then finish(false, req.item .. ' is worn - take it off first (only items in bags are given).'); return end
-- pick it up: the whole stack (shift) or one (ctrl), as EZInventory and Nightveil do
if req.mode == 'one' then mq.cmdf('/nomodkey /ctrl /itemnotify "%s" leftmouseup', req.item)
else mq.cmdf('/nomodkey /shift /itemnotify "%s" leftmouseup', req.item) end
mq.delay(800, function() return mq.TLO.Cursor.ID() ~= nil end)
if not mq.TLO.Cursor.ID() then finish(false, 'could not pick up ' .. req.item .. '.'); return end
-- the other toon: here, and near
local sp = mq.TLO.Spawn('pc =' .. req.to)
if not sp() then putBack(); finish(false, req.to .. ' is not in this zone.'); return end
if (tonumber(sp.Distance3D()) or 999) > 15 then
    local nav = false
    pcall(function() nav = mq.TLO.Plugin('MQ2Nav').IsLoaded() end)
    if not nav then putBack(); finish(false, req.to .. ' is too far away and MQ2Nav is not loaded.'); return end
    mq.cmdf('/nav id %d', sp.ID())
    local t0 = os.time()
    while (tonumber(sp.Distance3D()) or 999) > 15 and os.time() - t0 < 30 do
        mq.delay(500)
        if not mq.TLO.Spawn('pc =' .. req.to).ID() then break end
    end
    mq.cmd('/nav stop')
    if (tonumber(sp.Distance3D()) or 999) > 15 then putBack(); finish(false, 'could not reach ' .. req.to .. '.'); return end
end
-- the trade window
mq.cmdf('/tar pc %s', req.to)
mq.delay(500)
mq.cmd('/click left target')
local t1 = os.time() + 5
while not tradeOpen() and os.time() < t1 do mq.delay(200) end
if not tradeOpen() then putBack(); finish(false, 'the trade window did not open with ' .. req.to .. '.'); return end
mq.delay(1000)
if mq.TLO.Cursor.ID() then mq.cmd('/nomodkey /itemnotify trade leftmouseup'); mq.delay(500) end
-- the other toon presses Trade (told over the network EQmanager uses), then this one
if req.accept and req.accept ~= '' then mq.cmd(req.accept) end
mq.delay(700)
mq.cmd('/notify TradeWnd TRDW_Trade_Button leftmouseup')
local t2 = os.time() + 10
local asked = os.time()
while tradeOpen() and os.time() < t2 do
    mq.delay(500)
    if os.time() - asked >= 3 and req.accept and req.accept ~= '' then mq.cmd(req.accept); asked = os.time() end
end
if tradeOpen() then
    mq.cmd('/notify TradeWnd TRDW_Cancel_Button leftmouseup')
    mq.delay(500)
    putBack()
    finish(false, 'the trade did not finish (is ' .. req.to .. '\'s inventory full?) - it was cancelled.')
    return
end
finish(true, 'gave ' .. req.item .. (req.mode == 'one' and ' (one)' or '') .. ' to ' .. req.to .. '.')
