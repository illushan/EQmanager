--[[
  mystats.lua - put this toon's #mystats in EQmanager's Toons tab.
    /lua run EQmanager/mystats        (Toons > #mystats > the button runs it for you, on any toon)
  It targets this toon, says #mystats, keeps the readout the server writes in the chat window
  (reading the chat window itself if the lines did not all come through), does the same for the
  pet if there is one, puts the target back, and saves it to <dump folder>\Scans\mystats\<Name>.lua.
  Nothing else in the game changes.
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

local M = nil
do
    local info = debug.getinfo(1, 'S') or {}
    local dir = tostring(info.source or ''):gsub('^@', ''):match('^(.*)[/\\][^/\\]+$') or (mq.luaDir .. '/EQmanager')
    local f = loadfile(dir .. '/lib/mystats.lua')
    local ok, m = false, nil
    if f then ok, m = pcall(f) end
    if ok and type(m) == 'table' then M = m end
end
if not M then print('\ar[EQmanager #mystats]\ax lib/mystats.lua is missing - copy the whole EQmanager folder again.'); return end

local name = tostring(mq.TLO.Me.CleanName() or 'unknown')
-- how far it got (Troubleshoot reads it if a toon ever crashes here)
local progress = dumpDir() .. '/Scans/progress'
ensureDir(progress)
local function stage(what)
    local f = io.open(progress .. '/' .. name .. ' mystats.txt', 'wb')
    if f then f:write('#mystats ' .. what .. ' at ' .. os.date('%Y-%m-%d %H:%M:%S') .. '\n'); f:close() end
end
stage('started')
local res = M.run(mq)
stage('saving')
res.name = name
if res.skipped then
    print('\ay[EQmanager #mystats]\ax ' .. name .. ': not now - ' .. res.skipped .. '.')
    -- tell the Toons tab why (the last good readout stays)
    local folder = dumpDir() .. '/Scans/mystats'
    if ensureDir(folder) then pcall(mq.pickle, folder .. '/' .. name .. '.skip.lua', { at = res.at, skipped = res.skipped }) end
    return
end
local folder = dumpDir() .. '/Scans/mystats'
local path = folder .. '/' .. name .. '.lua'
if not ensureDir(folder) then path = mq.configDir .. '/EQmanager_mystats_' .. name .. '.lua' end
local ok, err = pcall(mq.pickle, path, res)
if ok then
    stage('done')
    print(string.format('\ag[EQmanager #mystats]\ax %s: %d lines kept from %s%s - see Toons > #mystats.', name, #res.lines, tostring(res.from),
        (#(res.pet.lines or {}) > 0) and string.format(', and %d for the pet', #res.pet.lines) or ''))
else
    print('\ar[EQmanager #mystats]\ax could not save ' .. path .. ': ' .. tostring(err))
end
