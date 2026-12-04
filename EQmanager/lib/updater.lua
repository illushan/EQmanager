-- lib/updater.lua : EQmanager updates itself from a published release (Setup > Updates).
--
-- A release is two files on the web (a GitHub release, for example):
--   latest.json        { "name": "EQmanager", "version": "1.32", "zip": "<url of the zip>", "sha256": "<64 hex>",
--                        "notes": "what changed", "date": "2026-12-05", "minVersion": "1.31" (optional) }
--   EQmanager-1.32.zip the EQmanager folder (EQmanager\init.lua ... inside)
-- How it runs, step by step:
--   1. Check: latest.json is downloaded (curl.exe, part of Windows 10/11) and read as DATA - it is never run.
--   2. Update: the zip is downloaded, its SHA-256 checked against latest.json (certutil), unpacked (tar.exe)
--      into <dump folder>\Updates\staging, and its init.lua must say the version latest.json promised.
--   3. The EQmanager folder is copied whole to <dump folder>\Updates\Backups\EQmanager <old version> <time>.
--   4. The new files are copied over it. personal.lua (and personal*.lua) is never overwritten, and nothing
--      is deleted, so your own pictures in art\ and anything else you added stay.
--   5. EQmanager restarts itself (and DPS and Bot watcher if it was running); the other toons' EQmanager
--      can be restarted with one button. Roll back copies a backup back the same way.
-- The downloads and unpacking run in a small minimized window, so the game does not freeze; EQmanager
-- watches a status file for the result.
local U = {}

local function trim(s) return (tostring(s or ''):gsub('^%s+', ''):gsub('%s+$', '')) end

U.WINDOWS = package.config:sub(1, 1) == '\\'
-- the commands (Windows 10/11 built-ins); tests swap these for their own
U.CMD = {
    download = 'curl.exe -fsSL --retry 2 --connect-timeout 20 -o "%s" "%s"',
    hash = 'certutil -hashfile "%s" SHA256',
    unzip = 'tar.exe -xf "%s" -C "%s"',
}
-- off Windows (tests): the same steps with the usual tools
if not U.WINDOWS then
    U.CMD = { download = 'curl -fsSL -o "%s" "%s"', hash = 'sha256sum "%s"', unzip = 'unzip -q -o "%s" -d "%s"' }
end
-- run a script without waiting (Windows: a minimized window); tests run it straight away
U.launch = function(script)
    if U.WINDOWS then return pcall(os.execute, 'start "" /min cmd /c ""' .. script .. '""') end
    return pcall(os.execute, 'sh "' .. script .. '"')
end

-- version compare: '1.31' < '1.31.2' < '1.32' < '1.40' < '2.0'
function U.cmp(a, b)
    local function parts(v) local t = {}; for n in tostring(v or ''):gmatch('%d+') do t[#t + 1] = tonumber(n) end; return t end
    local x, y = parts(a), parts(b)
    for i = 1, math.max(#x, #y) do
        local p, q = x[i] or 0, y[i] or 0
        if p ~= q then return p < q and -1 or 1 end
    end
    return 0
end

-- a small JSON reader (objects, arrays, strings, numbers, true/false/null) - data only, nothing is run
function U.json(text)
    local s, i = tostring(text or ''), 1
    if s:sub(1, 3) == '\239\187\191' then i = 4 end          -- a BOM (Windows PowerShell writes one)
    local function ws() i = s:find('[^ \t\r\n]', i) or (#s + 1) end
    local value
    local function str()
        i = i + 1
        local out = {}
        while i <= #s do
            local c = s:sub(i, i)
            if c == '"' then i = i + 1; return table.concat(out) end
            if c == '\\' then
                local n = s:sub(i + 1, i + 1)
                local map = { n = '\n', t = '\t', r = '\r', b = '\b', f = '\f', ['"'] = '"', ['\\'] = '\\', ['/'] = '/' }
                if n == 'u' then
                    local code = tonumber(s:sub(i + 2, i + 5), 16) or 63
                    out[#out + 1] = code < 128 and string.char(code) or '?'
                    i = i + 6
                else
                    out[#out + 1] = map[n] or n
                    i = i + 2
                end
            else
                out[#out + 1] = c
                i = i + 1
            end
        end
        error('unfinished text')
    end
    value = function()
        ws()
        local c = s:sub(i, i)
        if c == '{' then
            i = i + 1
            local t = {}
            ws()
            if s:sub(i, i) == '}' then i = i + 1; return t end
            while true do
                ws()
                if s:sub(i, i) ~= '"' then error('a name was expected') end
                local k = str()
                ws()
                if s:sub(i, i) ~= ':' then error('":" was expected') end
                i = i + 1
                t[k] = value()
                ws()
                local d = s:sub(i, i)
                i = i + 1
                if d == '}' then return t end
                if d ~= ',' then error('"," was expected') end
            end
        elseif c == '[' then
            i = i + 1
            local t = {}
            ws()
            if s:sub(i, i) == ']' then i = i + 1; return t end
            while true do
                t[#t + 1] = value()
                ws()
                local d = s:sub(i, i)
                i = i + 1
                if d == ']' then return t end
                if d ~= ',' then error('"," was expected') end
            end
        elseif c == '"' then return str()
        elseif s:sub(i, i + 3) == 'true' then i = i + 4; return true
        elseif s:sub(i, i + 4) == 'false' then i = i + 5; return false
        elseif s:sub(i, i + 3) == 'null' then i = i + 4; return nil
        else
            local num = s:match('^-?%d+%.?%d*[eE]?[-+]?%d*', i)
            if not num or num == '' then error('unexpected "' .. c .. '"') end
            i = i + #num
            return tonumber(num)
        end
    end
    local ok, v = pcall(value)
    if not ok then return nil, v end
    return v
end

function U.dir(core) return core.dumpDir() .. '/Updates' end
local function win(p) return U.WINDOWS and tostring(p):gsub('/', '\\') or tostring(p) end

-- a job: a script of steps run one after another; the first that fails stops it (status file: OK / FAIL n).
-- A step is a command, or { cmd, out = file } when its output is wanted in a file of its own (then only its
-- error messages go to the log - two ">" on one command would send the output to the last one only).
function U.start(core, name, steps)
    local d = U.dir(core)
    core.ensureDir(d)
    local script = d .. '/' .. name .. (U.WINDOWS and '.cmd' or '.sh')
    local status, log = d .. '/' .. name .. ' status.txt', d .. '/' .. name .. ' log.txt'
    os.remove(status); os.remove(log)
    local L = {}
    if U.WINDOWS then
        L[#L + 1] = '@echo off'
        for n, c in ipairs(steps) do
            if type(c) == 'table' then L[#L + 1] = c[1] .. ' > "' .. win(c.out) .. '" 2>> "' .. win(log) .. '"'
            else L[#L + 1] = c .. ' >> "' .. win(log) .. '" 2>&1' end
            L[#L + 1] = 'if errorlevel 1 ( echo FAIL ' .. n .. '> "' .. win(status) .. '" & exit /b 1 )'
        end
        L[#L + 1] = 'echo OK> "' .. win(status) .. '"'
    else
        for n, c in ipairs(steps) do
            local line = (type(c) == 'table') and (c[1] .. ' > "' .. c.out .. '" 2>> "' .. log .. '"') or (c .. ' >> "' .. log .. '" 2>&1')
            L[#L + 1] = line .. ' || { echo "FAIL ' .. n .. '" > "' .. status .. '"; exit 1; }'
        end
        L[#L + 1] = 'echo OK > "' .. status .. '"'
    end
    local f = io.open(script, 'wb')
    if not f then return nil, 'Could not write ' .. script end
    f:write(table.concat(L, U.WINDOWS and '\r\n' or '\n') .. (U.WINDOWS and '\r\n' or '\n'))
    f:close()
    local ok = U.launch(script)
    if not ok then return nil, 'Could not start the download window.' end
    return { status = status, log = log, started = os.time(), name = name }
end

-- nil while it runs, else 'OK' or 'FAIL <step>' (and the log's text)
function U.poll(core, job)
    local t = core.readFile(job.status)
    if not t then return nil end
    return trim(t), core.readFile(job.log) or ''
end

-- the paths and URLs that go into a command must not carry characters cmd could misread
function U.safe(s) return not tostring(s or ''):find('["&|<>%^%%\r\n]') end

-- step 1: fetch latest.json
function U.check(core, source)
    source = trim(source)
    if source == '' then return nil, 'No update source set yet (the person who publishes EQmanager sets it).' end
    if not (source:find('^https://') or source:find('^file://')) then return nil, 'The update source must start with https://' end
    if not U.safe(source) then return nil, 'The update source has a character that cannot be used.' end
    local d = U.dir(core)
    core.ensureDir(d)
    local out = d .. '/latest.json'
    os.remove(out)
    return U.start(core, 'check', { string.format(U.CMD.download, win(out), source) })
end

-- read latest.json after the check job
function U.manifest(core)
    local text = core.readFile(U.dir(core) .. '/latest.json')
    if not text then return nil, 'latest.json did not arrive.' end
    local m, err = U.json(text)
    if type(m) ~= 'table' then return nil, 'latest.json could not be read: ' .. tostring(err) end
    if not m.version or not m.zip or not m.sha256 then return nil, 'latest.json lacks version, zip or sha256.' end
    if not tostring(m.sha256):lower():match('^%x+$') or #tostring(m.sha256) ~= 64 then return nil, 'latest.json\'s sha256 is not a SHA-256.' end
    if not (tostring(m.zip):find('^https://') or tostring(m.zip):find('^file://')) or not U.safe(m.zip) then return nil, 'latest.json\'s zip address cannot be used.' end
    return m
end

-- step 2: download, hash, unpack
function U.fetch(core, m)
    local d = U.dir(core)
    local zip, staging, hash = d .. '/download.zip', d .. '/staging', d .. '/download sha256.txt'
    os.remove(zip); os.remove(hash)
    U.removeTree(core, staging)
    core.ensureDir(staging)
    return U.start(core, 'update', {
        string.format(U.CMD.download, win(zip), m.zip),
        { string.format(U.CMD.hash, win(zip)), out = hash },
        string.format(U.CMD.unzip, win(zip), win(staging)),
    })
end

-- the SHA-256 the hash step printed (certutil prints it with or without spaces)
function U.readHash(core)
    local t = core.readFile(U.dir(core) .. '/download sha256.txt') or ''
    for line in t:gmatch('[^\r\n]+') do
        local h = line:gsub('%s', ''):lower()
        local hex = h:match('^(%x+)')
        if hex and #hex == 64 then return hex end
    end
    return nil
end

-- files and folders, for the copies
local function walk(core, root, rel, out)
    out = out or {}
    local here = rel and (root .. '/' .. rel) or root
    for _, f in ipairs(core.listDir(here)) do
        if f ~= '.' and f ~= '..' then
            local r = rel and (rel .. '/' .. f) or f
            if core.isDir(root .. '/' .. r) then walk(core, root, r, out) else out[#out + 1] = r end
        end
    end
    return out
end
U.walk = walk

function U.removeTree(core, root)
    if not core.isDir(root) then return end
    local files = walk(core, root)
    for _, r in ipairs(files) do os.remove(root .. '/' .. r) end
    -- folders, deepest first
    local dirs = {}
    local function dwalk(rel)
        local here = rel and (root .. '/' .. rel) or root
        for _, f in ipairs(core.listDir(here)) do
            if f ~= '.' and f ~= '..' then
                local r = rel and (rel .. '/' .. f) or f
                if core.isDir(root .. '/' .. r) then dwalk(r); dirs[#dirs + 1] = r end
            end
        end
    end
    dwalk(nil)
    for _, r in ipairs(dirs) do os.remove(root .. '/' .. r) end
    os.remove(root)
end

local function copyTree(core, from, to, skip)
    local n = 0
    for _, r in ipairs(walk(core, from)) do
        if not (skip and skip(r)) then
            local dest = to .. '/' .. r
            core.ensureDir((dest:gsub('/[^/]*$', '')))
            if core.copyFile(from .. '/' .. r, dest) then n = n + 1 else return nil, 'Could not copy ' .. r end
        end
    end
    return n
end
U.copyTree = copyTree

-- the EQmanager folder inside the unpacked zip (EQmanager\ or straight at the top), and its version
function U.staged(core)
    local s = U.dir(core) .. '/staging'
    for _, cand in ipairs({ s .. '/EQmanager', s }) do
        local init = core.readFile(cand .. '/init.lua')
        if init then return cand, init:match("local VERSION%s*=%s*'([^']+)'") end
    end
    return nil
end

-- personal files are never overwritten
function U.keep(rel)
    local low = tostring(rel):lower()
    return low:match('^personal[^/]*%.lua$') ~= nil
end

-- steps 3 and 4: back up, then copy the new files in
function U.install(core, m)
    local hash = U.readHash(core)
    if not hash then return nil, 'The download\'s SHA-256 could not be read.' end
    if hash ~= tostring(m.sha256):lower() then return nil, 'The download does not match latest.json (SHA-256 differs) - nothing was changed.' end
    local src, ver = U.staged(core)
    if not src then return nil, 'The zip has no EQmanager folder with an init.lua - nothing was changed.' end
    if ver and U.cmp(ver, m.version) ~= 0 then return nil, string.format('The zip is version %s, latest.json says %s - nothing was changed.', tostring(ver), tostring(m.version)) end
    local live = core.scriptDir
    local backup = U.dir(core) .. '/Backups/EQmanager ' .. tostring(core.version) .. ' ' .. os.date('%Y-%m-%d %H-%M')
    local nb, e1 = copyTree(core, live, backup)
    if not nb then return nil, 'The backup failed (' .. tostring(e1) .. ') - nothing was changed.' end
    local ni, e2 = copyTree(core, src, live, U.keep)
    if not ni then return nil, 'Copying the new files failed part way (' .. tostring(e2) .. '). Roll back with the backup: ' .. backup end
    -- files the new version no longer has (latest.json "remove"): taken out - they are in the backup already -
    -- so a removed tab does not keep loading. Only plain paths inside the EQmanager folder, never personal files.
    local removed = 0
    for _, rel in ipairs(type(m.remove) == 'table' and m.remove or {}) do
        rel = tostring(rel):gsub('\\', '/')
        if rel ~= '' and not rel:find('%.%.') and not rel:find('^/') and not rel:find(':') and not U.keep(rel) then
            local p = live .. '/' .. rel
            if core.readFile(p) and core.readFile(backup .. '/' .. rel) then
                if os.remove(p) then removed = removed + 1 end
            end
        end
    end
    local f = io.open(U.dir(core) .. '/installed.txt', 'ab')
    if f then f:write(string.format('%s  %s -> %s  %d files, %d removed  (backup: %s)\r\n', os.date('%Y-%m-%d %H:%M:%S'), tostring(core.version), tostring(m.version), ni, removed, backup)); f:close() end
    return { files = ni, removed = removed, backup = backup }
end

-- the backups there are, newest first
function U.backups(core)
    local d = U.dir(core) .. '/Backups'
    local out = {}
    for _, f in ipairs(core.listDir(d)) do if core.isDir(d .. '/' .. f) then out[#out + 1] = { name = f, path = d .. '/' .. f } end end
    table.sort(out, function(a, b) return a.name > b.name end)
    return out
end

function U.rollback(core, b)
    if not core.readFile(b.path .. '/init.lua') then return nil, 'That backup has no init.lua.' end
    local n, e = copyTree(core, b.path, core.scriptDir, U.keep)
    if not n then return nil, e end
    return n
end

-- restart: this toon's EQmanager (and DPS and Bot watcher if it ran), after a moment
function U.restart(core, everyone)
    local folder = core.folder or 'EQmanager'
    local dbw = core.scriptRunning and core.scriptRunning(folder:lower() .. '/dbw')
    if everyone then
        core.send('/timed 30 /lua run ' .. folder)
        core.send('/lua stop ' .. folder)
        return
    end
    if dbw then core.runHere('/lua stop ' .. folder .. '/dbw'); core.runHere('/timed 40 /lua run ' .. folder .. '/dbw') end
    core.runHere('/timed 20 /lua run ' .. folder)
    core.runHere('/lua stop ' .. folder)
end

return U
