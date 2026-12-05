--[[
  Troubleshoot - every problem EQmanager can find, in one list:
    E3 inis     each toon's ini check (duplicate sections, tags E3 does not
                list, gems past the toon's gems, spells it does not own...)
    Bots        toons whose bot watcher stopped reporting; red text the
                MacroQuest windows showed (DPS and Bot watcher's Problems list)
    Scripts     conflicts between Lua tools you run: the old DPS and Bot
                watcher beside the new one, two copies of one tool, a tool
                whose folder says "not to be used at the same time as" another
    Setup       E3 not answering, a network that is not loaded, ButtonMaster
                buttons and hotkeys that use EQBC when EQBC is not loaded,
                folders not found, settings files that will not load
    Files       stray copies (E3 ini copies, settings saved under a corpse's
                name), the dump folder at the top of OneDrive
  Each says what it means and what to do; where a fix is safe there is a
  button (moving a stray file puts it in Backups\Stray files, nothing is
  deleted). "Write the file for the AI" puts every problem and what is
  around it in one file to upload: <dump folder>\Troubleshooting\Troubleshooting for the AI.txt
]]

local mq = require('mq')

local st = { list = nil, at = nil, area = 1, armed = {}, msg = '', aiPath = nil }

local AREAS = { 'Everything', 'E3 inis', 'Bots', 'Scripts', 'Setup', 'Files' }
local LEVEL = { error = 1, warn = 2, info = 3 }

local function trim(s) return (tostring(s or ''):gsub('^%s+', ''):gsub('%s+$', '')) end
local function esc(s) return (tostring(s or ''):gsub('%%', '%%%%')) end

local function add(list, p) list[#list + 1] = p end

-- move a stray file into <dump>\Backups\Stray files (never deleted)
local function moveAside(core, path)
    local dir = core.dumpDir() .. '/Backups/Stray files'
    core.ensureDir(dir)
    local name = path:match('([^/\\]+)$') or 'file'
    local dest = dir .. '/' .. name
    if os.rename(path, dest) then return true, dest end
    if core.copyFile(path, dest) and os.remove(path) then return true, dest end
    return false, 'could not move it'
end

local function readLines(core, path, from, max)
    local text = core.readFile(path)
    if not text then return nil end
    local out, on = {}, from == nil
    for line in (text .. '\n'):gmatch('([^\n]*)\n') do
        line = line:gsub('\r', '')
        if not on and line:find(from, 1, true) then on = true
        elseif on then
            if from and line:match('^== ') then break end
            if trim(line) ~= '' then out[#out + 1] = line end
            if #out >= (max or 60) then break end
        end
    end
    return out
end

---------------------------------------------------------------------------
-- Finding the problems
---------------------------------------------------------------------------
-- TurboGear's repair, step by step from the tick: stop TurboGear and its helper on every toon (they all use the
-- one database file, and Windows will not delete a file another toon has open), wait, back up the database and its
-- -wal/-shm/-journal files, delete them and check they are gone, then start TurboGear here (it builds a new one)
local tgfix = nil
local function tgFiles(core)
    local db = core.configDir .. '/turbogear_cache.db'
    return { db, db .. '-wal', db .. '-shm', db .. '-journal' }
end
local function tgRepairStart(core)
    tgfix = { step = 1, at = os.time(), log = {}, failed = {} }
end
local function tgRepairTick(core)
    if not tgfix or tgfix.step == 0 then return end
    if tgfix.step == 1 then tgfix.changed = true end
    local function say(t) tgfix.log[#tgfix.log + 1] = os.date('%H:%M:%S ') .. t end
    tgfix.changed = true
    if tgfix.step == 1 then
        core.sendAll('/lua stop turbogear')
        core.sendAll('/lua stop turbogear_bg')
        say('Stopped TurboGear and its helper on every toon.')
        tgfix.step, tgfix.at = 2, os.time()
    elseif tgfix.step == 2 and os.time() - tgfix.at < 6 then
        tgfix.changed = nil
    elseif tgfix.step == 2 and os.time() - tgfix.at >= 6 then
        local dir = core.dumpDir() .. '/Backups/TurboGear/' .. os.date('%Y-%m-%d %H-%M-%S')
        core.ensureDir(dir)
        for _, f in ipairs(tgFiles(core)) do
            if core.fileExists(f) then
                local name = f:match('[^/\\]+$')
                core.copyFile(f, dir .. '/' .. name)
                os.remove(f)
                if core.fileExists(f) then tgfix.failed[#tgfix.failed + 1] = name else say('Backed up and removed ' .. name .. '.') end
            end
        end
        tgfix.backup = dir
        if #tgfix.failed > 0 then
            say('Could not remove ' .. table.concat(tgfix.failed, ', ') .. ': something still has it open - a toon EQmanager could not reach, or TurboGear on your other PC if both use this folder. Close it there and press the button again.')
            tgfix.step = 0; tgfix.done = false
        else
            core.runHere('/lua run turbogear')
            say('Started TurboGear here: it builds a new database. The old one is in ' .. core.winPath(dir) .. '.')
            tgfix.step = 0; tgfix.done = true
        end
    end
end

-- what TurboGear prints when it fails (MacroQuest's chat), kept for Troubleshoot and the one dump
local tgSaid = {}
local function tgCollector()
    if tgSaid.on then return end
    tgSaid.on = true
    local mq = require('mq')
    local words = { 'error', 'malformed', 'failed', 'cannot', 'could not', 'attempt to', 'stack traceback', 'not open', 'locked', 'corrupt', 'no such' }
    local function seen(line)
        line = tostring(line or '')
        local l = line:lower()
        if not l:find('turbogear', 1, true) and not l:find('turbo gear', 1, true) and not l:find('store_backend_sqlite', 1, true) then return end
        local last = tgSaid[#tgSaid]
        if last and last.line == line:sub(1, 300) and os.time() - last.t <= 2 then return end   -- the same line through two patterns
        for _, w in ipairs(words) do
            if l:find(w, 1, true) then
                tgSaid[#tgSaid + 1] = { t = os.time(), line = line:sub(1, 300) }
                tgSaid.changed = true
                while #tgSaid > 15 do table.remove(tgSaid, 1) end
                return
            end
        end
    end
    for i, pat in ipairs({ '#1#turbogear#2#', '#1#TurboGear#2#', '#1#Turbogear#2#', '#1#store_backend_sqlite#2#' }) do
        pcall(mq.unevent, 'eqm_tg' .. i)
        pcall(mq.event, 'eqm_tg' .. i, pat, function(line) seen(line) end)
    end
end

local function findAll(cfg, core)
    local L = {}
    -- E3 inis: each toon's own check (the E3 inis tab's "Check this ini")
    if core.shared.e3CheckAll then
        local ok, res = pcall(core.shared.e3CheckAll)
        if ok then
            local mine = {}
            for _, t in ipairs(cfg.roster or {}) do if t.name then mine[trim(t.name):lower()] = true end end
            local skipped = 0
            for _, r in ipairs(res) do
                local isMine = mine[tostring(r.entry.toon):lower()] or not next(mine)
                if not isMine and not st.allInis then
                    skipped = skipped + 1
                else
                    -- the same finding on several lines of one section becomes one problem with a count
                    local groups, order = {}, {}
                    for _, c in ipairs(r.list or {}) do
                        if c.level == 'warn' then
                            local key = tostring(c.section) .. '|' .. c.text
                            if not groups[key] then groups[key] = { c = c, n = 0 }; order[#order + 1] = key end
                            groups[key].n = groups[key].n + 1
                        end
                    end
                    for _, key in ipairs(order) do
                        local g = groups[key]
                        local c = g.c
                        add(L, { level = 'warn', area = 'E3 inis', title = r.entry.toon .. (c.section ~= '' and (' [' .. c.section .. ']') or '') .. ': ' .. c.text ..
                                (g.n > 1 and string.format('  (%d lines)', g.n) or ''),
                            detail = 'From the E3 inis tab\'s check of ' .. r.entry.file .. (isMine and '.' or ' (not one of your roster\'s toons).'),
                            fixes = { { label = 'Open it there', fn = function() core.shared.e3Open = { path = r.entry.path, section = c.section }; core.goTab('e3inis') end } } })
                    end
                end
            end
            st.skippedInis = skipped
        end
    else
        add(L, { level = 'info', area = 'E3 inis', title = 'The ini check is not ready yet', detail = 'Open the E3 inis tab once (it gets the check ready), then check again.' })
    end

    -- Bots: the bot watcher's report and the red-text list
    local dbw = core.dumpDir() .. '/DPS and Bot watcher/Dumps'
    local running = core.runningScripts()
    -- each toon's own bot watcher file: its FLAGS (things that look wrong) and how fresh its live file is
    local parts = dbw .. '/parts'
    local reported = {}
    for _, f in ipairs(core.listDir(parts)) do
        local who = f:match('^(.+)_live%.txt$')
        if who then
            local text = core.readFile(parts .. '/' .. f) or ''
            local upd = tonumber(text:match('updated=(%d+)'))
            local age = upd and (os.time() - upd) or nil
            if age and age > 300 and running['eqmanager/dbw'] then   -- only while a session runs (else "not running" says it)
                reported[who:lower()] = true
                add(L, { level = 'warn', area = 'Bots', title = string.format('%s\'s bot watcher has not updated for %d minutes', who, math.floor(age / 60)),
                    detail = 'Its live file is old: the bot watcher on that toon stopped (or the toon is gone). Starting it again is safe.',
                    fixes = { { label = 'Start its bot watcher', fn = function() core.sendTo(who, '/lua run EQmanager/dbw/watch bot') end } } })
            end
        end
        local who2 = f:match('^(.+)%.txt$')
        if who2 and not f:find('_live%.txt$') then
            local lines = readLines(core, parts .. '/' .. f, '-- FLAGS', 12)
            for _, line in ipairs(lines or {}) do
                if line:match('^%-%- ') then break end
                local t = trim(line)
                if t ~= '' and t:lower() ~= 'none' then
                    add(L, { level = 'warn', area = 'Bots', title = who2 .. ': ' .. t, detail = 'The bot watcher on ' .. who2 .. ' flagged this (things that look wrong).' })
                end
            end
        end
    end
    local rep = core.readFile(dbw .. '/Bot watcher report.txt')
    if rep then
        local missing = rep:match('not reporting right now:%s*([^\r\n]*)')
        if missing and trim(missing) ~= '' and trim(missing):lower() ~= 'none' then
            -- only words that are toons EQmanager knows (roster, scans, E3 inis), so "Hero (12 min)" gives Hero only
            local known = {}
            for _, t in ipairs(cfg.roster or {}) do if t.name then known[trim(t.name):lower()] = true end end
            for _, f in ipairs(core.listDir(core.dumpDir() .. '/Scans')) do local w = f:match('^(.+)%.lua$'); if w then known[w:lower()] = true end end
            local any = next(known) ~= nil
            local STOP = { none = true, min = true, mins = true, sec = true, secs = true, ago = true, ['and'] = true, ['for'] = true }
            for name in missing:gmatch('([%a]+)') do
                if not reported[name:lower()] and ((any and known[name:lower()]) or (not any and #name >= 3 and not STOP[name:lower()] and name:match('^%u'))) then
                add(L, { level = 'warn', area = 'Bots', title = name .. ' is not reporting to the bot watcher',
                    detail = 'Its bot watcher stopped or never started, so its part of the session is missing. Starting it again is safe.',
                    fixes = { { label = 'Start its bot watcher', fn = function() core.sendTo(name, '/lua run EQmanager/dbw/watch bot') end } } })
                end
            end
        end
    end
    -- each toon's Lua scripts, as its own bot watcher reported them in its part: flag the
    -- tools that should be running on every toon but are not on that one. The list comes
    -- from the session being played in the Progressive file (the live report while it is
    -- not there yet); it is only read while DPS and Bot watcher is running here, and a
    -- toon whose part is old is not flagged here at all - "not reporting" above already
    -- says it, and its script list is out of date (a toon that crashed on load keeps its
    -- last part, getting older every minute, so its list is what ran before the crash).
    -- Turbo and TurboGear on this toon are already covered in Scripts above, so they are
    -- only flagged here on the other toons; the bot watcher itself needs no flag of its
    -- own - a toon whose watcher is down has no fresh part, which is the "not reporting"
    -- warning above. A toon on an older watcher (no script line in its part) is skipped.
    if running['eqmanager/dbw'] then
        local botText = nil
        local prog = core.readFile(dbw .. '/Progressive dumps/Progressive file.txt')
        if prog then
            local playAt = prog:find('== THE SESSION BEING PLAYED, IN FULL', 1, true)
            if playAt then
                local b0, b1 = prog:find('######## BOTREPORT: [^\n]- ########\r?\n', playAt)
                if b0 then
                    local e0 = prog:find('######## END BOTREPORT:', b1, true)
                    if e0 then botText = prog:sub(b1 + 1, e0 - 1) end
                end
            end
        end
        if not botText then botText = rep end
        if botText then
            local wy, wmo, wd, wh, wmi, ws = botText:match('written (%d+)-(%d+)-(%d+) (%d+):(%d+):(%d+)')
            local writtenAt = (wy and os.time({ year = tonumber(wy), month = tonumber(wmo), day = tonumber(wd), hour = tonumber(wh), min = tonumber(wmi), sec = tonumber(ws) })) or nil
            local function hasScript(list, want)
                for name in (list or ''):gmatch('[^,]+') do
                    local n = trim(name:lower())
                    local seg = n:match('([^/]+)$') or n
                    if want == 'watch' then
                        if seg == 'watch' then return true end
                    elseif want == 'adventuretime' then
                        if n:match('^adventuretime') then return true end
                    elseif want == 'turbo' then
                        if seg == 'turbo' or seg:match('^turbo%s') or n:match('^turbo/') then return true end
                    elseif want == 'turbogear' then
                        if seg == 'turbogear' or seg:match('^turbogear[_ ]') then return true end
                    end
                end
                return false
            end
            local meLow = (core.me() and core.me():lower()) or ''
            local who, at, scripts = nil, nil, nil
            local function checkToon()
                if not who or not scripts or scripts == '' then return end
                if reported[who:lower()] then return end        -- its live file is old: "not reporting" already says it
                if writtenAt and at then
                    local ph, pm, ps = at:match('(%d+):(%d+):(%d+)')
                    if ph then
                        local partAt = os.time({ year = tonumber(wy), month = tonumber(wmo), day = tonumber(wd), hour = tonumber(ph), min = tonumber(pm), sec = tonumber(ps) })
                        if partAt > writtenAt then partAt = partAt - 86400 end   -- the part is from before midnight
                        if writtenAt - partAt > 300 then return end  -- its part is old: a crashed toon's last list, not what runs now
                    end
                end
                local isMe = who:lower() == meLow
                if not hasScript(scripts, 'adventuretime') then
                    add(L, { level = 'warn', area = 'Bots', title = who .. ': AdventureTime is not running on this toon',
                        detail = 'AdventureTime is the one that rezzes the group and hands out death saves. Without it on this toon, a death here means running back or a rez by hand.',
                        fixes = { { label = 'Start AdventureTime there', fn = function() core.sendTo(who, '/lua run adventuretime') end } } })
                end
                -- (no Turbo check on bots: bots run only TurboGear's helper, turbogear_bg - Turbo itself runs on the driver,
                -- where its windows are. The crew's dump of 2026-12-04: every bot ran turbogear_bg, one ran turbo too.)
                if not isMe and not hasScript(scripts, 'turbogear') then
                    add(L, { level = 'warn', area = 'Bots', title = who .. ': TurboGear\'s helper is not running on this toon',
                        detail = 'Neither TurboGear nor its helper (turbogear_bg) is running here. The helper shares this toon\'s gear with the group, so without it this toon\'s gear is not shared and its best-in-slot list is not kept. Starting the helper again is safe.',
                        fixes = { { label = 'Start TurboGear\'s helper there', fn = function() core.sendTo(who, '/lua run turbogear_bg') end } } })
                end
            end
            for line in (botText .. '\n'):gmatch('([^\n]*)\n') do
                line = line:gsub('\r$', '')
                local n, t = line:match('^### (%S+) %([^)]*%)%s+%S+%s+reported (%d+:%d+:%d+)')
                if n then checkToon(); who, at, scripts = n, t, nil
                elseif line:match('^### ') then checkToon(); who, at, scripts = nil, nil, nil
                else
                    local list = line:match('^%-%- LUA SCRIPTS RUNNING HERE: (.*)$')
                    if list and who then scripts = list end
                end
            end
            checkToon()
        end
    end
    -- a scan that never got to "done": the toon most likely crashed in that part
    local prog = core.dumpDir() .. '/Scans/progress'
    for _, f in ipairs(core.listDir(prog)) do
        local text = core.readFile(prog .. '/' .. f) or ''
        local who = f:match('^(.-)%.txt$') or f
        local what = text:match('^(.-) at ') or text
        local at = core.modTime(prog .. '/' .. f) or os.time()
        -- (old #mystats runs left "<toon> mystats.txt" here: #mystats is gone, so those are not problems any more)
        local old = who:lower():find(' mystats$') ~= nil or tostring(what):lower():find('mystats', 1, true) ~= nil
        if not old and not text:find(' done at ', 1, true) and not text:find('saving the scan', 1, true) and os.time() - at > 120 then
            add(L, { level = 'error', area = 'Bots', title = string.format('%s stopped during %s (%s)', who, what, os.date('%m-%d %H:%M', at)),
                detail = 'That toon most likely crashed or was closed in that part. Turn the part off in Toons > Scan options, and upload the one dump so the AI can look at it.',
                fixes = { { label = 'Open Toons', fn = function() core.goTab('toons') end } } })
        end
    end
    -- red text the bot watchers collected: one problem per message (every toon's watcher sees the group's E3
    -- lines, so the same message came once per toon - 6 times), with how many toons saw it; "ifs failed,
    -- skipping" is E3 skipping a buff because its Ifs were false (a switch that is off), not an error
    local probs = readLines(core, dbw .. '/Progressive dumps/Progressive file.txt', '== PROBLEMS', 60)
    local groups, order = {}, {}
    for _, line in ipairs(probs or {}) do
        if not line:find('^%s*%(') then
            local count, who, msg = trim(line):match('^(%d+)x%s+(%S+)%s+(.*)$')
            msg = msg or trim(line)
            local key = msg:gsub('^%[E3%]%d+:%d+:%d+[%.%d]*', ''):gsub('^%s*%-%s*', ''):gsub('%s+', ' ')
            local g = groups[key]
            if not g then g = { msg = msg, key = key, count = 0, who = {} }; groups[key] = g; order[#order + 1] = g end
            g.count = math.max(g.count, tonumber(count) or 1)
            if who then g.who[#g.who + 1] = who end
        end
    end
    for _, g in ipairs(order) do
        local seen = #g.who > 1 and string.format(' (seen by %d toons)', #g.who) or ''
        if g.key:lower():find('ifs failed, skipping', 1, true) then
            add(L, { level = 'info', area = 'Bots', title = string.format('E3 skipped a buff %dx: %s', g.count, g.key:gsub('%s*ifs failed, skipping%.?', '')),
                detail = 'Its Ifs were false each time E3 looked (a switch that is off - for example death saves while UseDeathSaves is false), so E3 skipped it and said so in red. Not an error.' .. seen })
        else
            add(L, { level = 'warn', area = 'Bots', title = 'Red text in a MacroQuest window: ' .. string.format('%dx  %s', g.count, g.msg),
                detail = 'Collected by DPS and Bot watcher this session' .. seen .. '. Put it in the file for the AI to find out why.' })
        end
    end

    -- Scripts: conflicts between the Lua tools that are running
    if running['dpsbotwatcher'] or running['dpsbotwatcher/watch'] then
        add(L, { level = 'error', area = 'Scripts', title = 'The old DPS and Bot watcher is running beside EQmanager\'s',
            detail = 'Both answer /dbw and write their own files. Stop the old one everywhere.',
            fixes = { { label = 'Stop the old one everywhere', fn = function()
                core.runHere('/lua stop dpsbotwatcher'); core.runHere(core.crewText('/lua stop dpsbotwatcher/watch')); core.runHere(core.crewText('/lua stop dpsbotwatcher')) end } } })
    end
    if cfg.dbwAuto ~= false and not running['eqmanager/dbw'] and core.fileExists(core.scriptDir .. '/dbw/init.lua') then
        add(L, { level = 'info', area = 'Scripts', title = 'DPS and Bot watcher is not running',
            detail = 'EQmanager starts it a few seconds after it starts; if it stopped, start it again.',
            fixes = { { label = 'Start it', fn = function() core.runHere('/lua run EQmanager/dbw') end } } })
    end
    local T = (function()
        local f = loadfile(core.scriptDir .. '/lib/toolinfo.lua')
        local ok, m = false, nil
        if f then ok, m = pcall(f) end
        return (ok and type(m) == 'table') and m or nil
    end)()
    local tools = T and T.list(core) or {}
    local byName = {}
    for _, t in ipairs(tools) do byName[t.name:lower()] = t end
    local bases = {}
    for name in pairs(running) do
        local top = name:match('^([^/]+)') or name
        -- a folder that says it must not run beside another tool
        local t = byName[top]
        if t and t.kind == 'folder' then
            for _, f in ipairs(core.listDir(t.path)) do
                local other = f:lower():match('not to be used same time as%s+([%w_%- ]+)')
                if other then
                    other = trim(other:gsub('[#%.]+.*$', ''))
                    if running[other] then
                        add(L, { level = 'error', area = 'Scripts', title = t.name .. ' and ' .. other .. ' are running at the same time',
                            detail = t.name .. '\'s folder says: "' .. f .. '". Stop one of them.',
                            fixes = { { label = 'Stop ' .. t.name, fn = function() core.runHere('/lua stop ' .. t.name) end },
                                      { label = 'Stop ' .. other, fn = function() core.runHere('/lua stop ' .. other) end } } })
                    end
                end
            end
        end
        -- two copies of one tool (lazbis and lazbis-main)
        local base = top:gsub('%-main$', ''):gsub('%-master$', ''):gsub('alt$', ''):gsub('%d+$', '')
        bases[base] = bases[base] or {}
        table.insert(bases[base], top)
    end
    for base, names in pairs(bases) do
        local seen, uniq = {}, {}
        for _, x in ipairs(names) do if not seen[x] then seen[x] = true; uniq[#uniq + 1] = x end end
        if #uniq > 1 and base ~= 'eqmanager' and base ~= 'turbogear' then
            local fixes = {}
            for _, x in ipairs(uniq) do fixes[#fixes + 1] = { label = 'Stop ' .. x, fn = function() core.runHere('/lua stop ' .. x) end } end
            add(L, { level = 'warn', area = 'Scripts', title = 'Two copies of one tool are running: ' .. table.concat(uniq, ' and '),
                detail = 'They usually fight over the same commands and windows. Keep one.', fixes = fixes })
        end
    end

    -- the repair, while it runs and after
    if tgfix then
        local lvl = (tgfix.step ~= 0) and 'info' or (tgfix.done and 'info' or 'error')
        add(L, { level = lvl, area = 'Scripts', title = (tgfix.step ~= 0) and 'Repairing TurboGear\'s database...' or (tgfix.done and 'TurboGear\'s database was rebuilt' or 'TurboGear\'s repair could not finish'),
            detail = table.concat(tgfix.log, '\n'),
            fixes = tgfix.done and { { label = 'Start TurboGear\'s helper on the other toons', fn = function() core.sendAll('/lua run turbogear_bg') end } } or nil })
    end
    -- what TurboGear printed when it failed (caught from MacroQuest's chat)
    if #tgSaid > 0 then
        local lines = {}
        for i = math.max(1, #tgSaid - 4), #tgSaid do lines[#lines + 1] = os.date('%H:%M ', tgSaid[i].t) .. tgSaid[i].line end
        local corrupt = false
        for _, x in ipairs(tgSaid) do if x.line:lower():find('malformed', 1, true) or x.line:lower():find('corrupt', 1, true) then corrupt = true end end
        add(L, { level = 'error', area = 'Scripts', title = 'TurboGear reported a problem (' .. #tgSaid .. ' line' .. (#tgSaid == 1 and '' or 's') .. ')',
            detail = table.concat(lines, '\n') .. (corrupt and '\nIts database is damaged: Repair it rebuilds it.' or '\nPut it in the file for the AI to find out why.'),
            fixes = corrupt and { { label = 'Repair it (stop TurboGear everywhere, back up, rebuild)', fn = function() tgRepairStart(core) end } } or nil })
    end
    -- TurboGear: its folder, the library it cannot load without, its files, and whether it is running.
    -- (It is a separate tool, not part of EQmanager; Troubleshoot only exempted it from the duplicate warning before.)
    local tgDir = core.luaDir .. '/turbogear'
    if not core.isDir(tgDir) or not core.fileExists(tgDir .. '/init.lua') then
        add(L, { level = 'error', area = 'Scripts', title = 'TurboGear is not installed here (no lua\\turbogear\\init.lua)',
            detail = 'Its folder is missing or half-updated. TurboPatcher backs it up before updating; reinstall it from the Turbo suite.',
            fixes = { { label = 'Open the lua folder', fn = function() core.openFolder(core.luaDir) end } } })
    else
        local okSql, sqlite3 = pcall(require, 'lsqlite3')
        if not okSql then
            add(L, { level = 'error', area = 'Scripts', title = 'TurboGear cannot load: lsqlite3 is missing',
                detail = 'Its first run installs lsqlite3 for its store; an MQ update can wipe it. Run TurboPatcher to repair it.',
                fixes = { { label = 'Start TurboPatcher', fn = function() core.runHere('/lua run Turbo patcher') end } } })
        else
            -- the database itself: open it read-only and read from it. A corrupt one
            -- fails here with "database disk image is malformed" - TurboGear's own start
            -- dies the same way (store_backend_sqlite.lua 'load').
            local dbPath = core.configDir .. '/turbogear_cache.db'
            if core.fileExists(dbPath) then
                local bad, why = false, ''
                local okDb, db = pcall(function() return sqlite3.open(dbPath, sqlite3.OPEN_READONLY) end)
                if not okDb or not db then
                    bad, why = true, 'could not be opened'
                else
                    local okQ, first = pcall(function()
                        local r = nil
                        for row in db:nrows('PRAGMA integrity_check') do r = row.integrity_check or row[1] break end
                        return r
                    end)
                    pcall(function() db:close() end)
                    if not okQ then bad, why = true, tostring(first)
                    elseif type(first) == 'string' and first ~= 'ok' then bad, why = true, first end
                end
                if bad then
                    add(L, { level = 'error', area = 'Scripts', title = 'TurboGear\'s gear database is corrupt (database disk image is malformed)',
                        detail = 'TurboGear dies at start reading ' .. dbPath .. ' (' .. tostring(why) .. '). Back it up, delete the .db (not TurboGear_cache.lua), and start TurboGear again - it rebuilds the database from the helpers on each box.',
                        fixes = { { label = 'Repair it (stop TurboGear everywhere, back up, rebuild)', fn = function() tgRepairStart(core) end } } })
                end
            end
        end
        for _, f in ipairs({ 'TurboGear_shared.lua', 'TurboGear_cache.lua' }) do
            local path = core.configDir .. '/' .. f
            if not core.fileExists(path) then
                add(L, { level = 'warn', area = 'Scripts', title = 'TurboGear file missing: ' .. f,
                    detail = 'It should be in the config folder. TurboGear may start without it, or fail.',
                    fixes = { { label = 'Open the config folder', fn = function() core.openFolder(core.configDir) end } } })
            else
                local fn2, err = loadfile(path)
                if not fn2 then
                    add(L, { level = 'error', area = 'Scripts', title = 'TurboGear file will not load: ' .. f,
                        detail = 'Lua says: ' .. tostring(err), fixes = { { label = 'Show it', fn = function() core.showFile(path) end } } })
                end
            end
        end
        if not core.fileExists(core.configDir .. '/turbogear_cache.db') then
            add(L, { level = 'warn', area = 'Scripts', title = 'TurboGear has no gear database yet (no turbogear_cache.db)',
                detail = 'It is created on its first run. If TurboGear ran before and the file is gone, its shared gear is gone with it.' })
        end
        if not running['turbogear'] and not running['turbogear_bg'] then
            add(L, { level = 'info', area = 'Scripts', title = 'TurboGear is not running',
                detail = 'It starts at login from ' .. tostring(core.me()) .. '\'s E3 ini (Turbo/startup_tool), about 15 seconds in. Starting it by hand is safe.',
                fixes = { { label = 'Start it', fn = function() core.runHere('/lua run turbogear') end },
                          { label = 'Start its background helper', fn = function() core.runHere('/lua run turbogear_bg') end } } })
        elseif running['turbogear_bg'] and not running['turbogear'] then
            add(L, { level = 'info', area = 'Scripts', title = 'TurboGear\'s background helper is running, but not its window',
                detail = 'The helper shares this box\'s gear; the window is only a viewer. If the window will not open, the fault is in the window side.',
                fixes = { { label = 'Show its window', fn = function() core.runHere('/tgear show') end } } })
        end
        if not running['turbo'] then
            add(L, { level = 'warn', area = 'Scripts', title = 'Turbo is not running, so its startup tools never started',
                detail = 'TurboGear, TurboMobs and TurboWares all start through Turbo/startup_tool at login. If Turbo failed, they all stay down.',
                fixes = { { label = 'Start Turbo', fn = function() core.runHere('/lua run Turbo mini') end } } })
        end
    end

    -- tools EQmanager has built in, running as well (two windows for one job; FocusEffects also prints debug lines)
    local BUILTIN = {
        focuseffects = { 'Toons > Focus effects', 'look', 'It runs with its debug printing on, so it fills the MacroQuest console with lines.' },
        nightveil = { 'Tools > Turn-ins', 'info' }, ezinventory = { 'Inventory', 'info' }, clickylist = { 'Toons > Clickies and Play > Database', 'info' },
        debuffwatch = { 'DPS & bots > Debuffs', 'info' }, npcspawnlog = { 'Maps > Spawn watch', 'info' }, mobmonitor = { 'Maps > Spawn watch', 'info' },
        e3hunter_target_logger = { 'Maps > Nav to (e3Hunter spots)', 'info' }, raidassistpicker = { 'Play > Raid assist', 'info' },
        sync_turboloot_toe3 = { 'E3 > Loot sync', 'info' }, pluginmanager = { 'Tools > Plugins', 'info' },
        menu_bar = { 'Tools > Lua tools', 'info' }, ['launch_lua_menu2/menu_bar'] = { 'Tools > Lua tools', 'info' },
    }
    for name, b in pairs(BUILTIN) do
        if core.scriptRunning(name) then
            add(L, { level = b[2], area = 'Scripts', title = name .. ' is running - EQmanager has it built in (' .. b[1] .. ')',
                detail = (b[3] and (b[3] .. ' ') or '') .. 'You can stop it here and use EQmanager\'s; nothing is lost (it is not deleted).',
                fixes = { { label = 'Stop it here', fn = function() core.runHere('/lua stop ' .. name) end },
                          { label = 'Stop it on every toon', fn = function() core.send('/lua stop ' .. name) end } } })
        end
    end

    -- where Fight stats found its fights (every history file, and what is in each) - for the one dump
    local fsrc = core.shared.fightSources
    if type(fsrc) == 'table' and type(fsrc.sources) == 'table' then
        local lines = {}
        for _, x in ipairs(fsrc.sources) do
            lines[#lines + 1] = string.format('%s: %d session(s), %d fight(s) in it, %d new', tostring(x.label), x.sessions or 0, x.inFile or x.fights or 0, x.fights or 0)
        end
        add(L, { level = 'info', area = 'Bots', title = string.format('Fight history: %d fight(s) from %d file(s)', fsrc.total or 0, #fsrc.sources),
            detail = (#lines > 0 and table.concat(lines, '\n') or 'No history file found.') .. '\n(Fight stats > History files found has the same list.)',
            fixes = { { label = 'Open Fight stats', fn = function() core.goTab('fightstats') end } } })
    end

    -- a newer EQmanager is out (Setup > Updates found it)
    if core.shared.updateAvailable then
        add(L, { level = 'info', area = 'Setup', title = 'EQmanager ' .. tostring(core.shared.updateAvailable) .. ' is out (you have ' .. tostring(core.version) .. ')',
            detail = 'Setup > Updates: see what is in it, and update in two clicks (your folder is backed up first).',
            fixes = { { label = 'Open Updates', fn = function() core.goTab('updates') end } } })
    end

    -- Setup: E3, network, EQBC use, folders, settings files
    local e3 = core.e3State()
    if e3 == nil then
        add(L, { level = 'warn', area = 'Setup', title = 'E3 is not answering on this toon',
            detail = 'E3 runs inside MQ2Mono. If MQ2Mono is not loaded, load it; if it is, E3 may still be starting.',
            fixes = core.pluginLoaded('MQ2Mono') and nil or { { label = 'Load MQ2Mono', fn = function() core.runHere('/plugin MQ2Mono load') end } } })
    elseif e3 == 'paused' then
        add(L, { level = 'info', area = 'Setup', title = 'E3 is paused on this toon', detail = 'Nothing E3 does will happen here until it is resumed (Play > Toggles).' })
    end
    local eqbc = core.pluginLoaded('MQ2EQBC')
    if cfg.network == 'eqbc' and not eqbc then
        add(L, { level = 'error', area = 'Setup', title = 'Commands go out over EQBC, but EQBC is not loaded',
            detail = 'Nothing reaches the other toons this way. Auto picks what is loaded.',
            fixes = { { label = 'Use Auto', fn = function() cfg.network = 'auto'; core.markDirty() end } } })
    end
    if not eqbc then
        local bm = core.loadData(core.configDir .. '/ButtonMaster.lua')
        local hits = {}
        if type(bm) == 'table' and type(bm.Buttons) == 'table' then
            for _, b in pairs(bm.Buttons) do
                if type(b) == 'table' and tostring(b.Cmd or ''):find('/bc[agt]', 1) then hits[#hits + 1] = tostring(b.Label or '?') end
            end
        end
        if #hits > 0 then
            table.sort(hits)
            add(L, { level = 'warn', area = 'Setup', title = 'ButtonMaster buttons use EQBC, which is not loaded: ' .. table.concat(hits, ', '),
                detail = '/bcaa, /bcga and /bct only work with MQ2EQBC loaded. Change them to E3\'s /e3bcaa, /e3bcga, /e3bct (Hotkeys > ButtonMaster), or load MQ2EQBC.',
                fixes = { { label = 'Switch them to E3 (/e3bcaa ...)', confirm = true, fn = function() st.bmFix = { phase = 'stop', at = os.time() } end },
                          { label = 'Open ButtonMaster', fn = function() core.goTab('buttonmaster') end },
                          { label = 'Load MQ2EQBC', fn = function() core.runHere('/plugin MQ2EQBC load') end } } })
        end
        local game = core.path('game')
        if game then
            for _, f in ipairs(core.listDir(game)) do
                local who = f:match('^(%a+)_[^_]+%.ini$')
                if who and who:lower() == core.me():lower() then
                    local text = core.readFile(game .. '/' .. f) or ''
                    local n = 0
                    for _ in text:gmatch('Line%d=/bc[agt]') do n = n + 1 end
                    if n > 0 then
                        add(L, { level = 'warn', area = 'Setup', title = string.format('%d of this toon\'s hotkeys (socials) use EQBC, which is not loaded', n),
                            detail = 'Change them to /e3bcga and the like (Hotkeys > Socials), or load MQ2EQBC.',
                            fixes = { { label = 'Open Socials', fn = function() core.goTab('socials') end } } })
                    end
                end
            end
        end
    end
    for _, key in ipairs({ 'game', 'e3inis' }) do
        if not core.path(key) then
            add(L, { level = 'warn', area = 'Setup', title = (key == 'game' and 'The EverQuest folder' or 'The E3 inis folder') .. ' is not found',
                detail = 'Several tabs need it.', fixes = { { label = 'Open Locations', fn = function() core.goTab('locations') end } } })
        end
    end
    for _, f in ipairs({ 'EQmanager.lua', 'ButtonMaster.lua', 'dpsbotwatcher.lua', 'LRA_settings.lua', 'LRA_pages.lua', 'turbo_settings.lua' }) do
        local path = core.configDir .. '/' .. f
        if core.fileExists(path) then
            local fn, err = loadfile(path)
            if not fn then
                local text = core.readFile(path) or ''
                if load('return ' .. text) then fn = true end     -- a bare table, the way some tools save: fine
            end
            if not fn then
                add(L, { level = 'error', area = 'Setup', title = 'A settings file will not load: ' .. f,
                    detail = 'Lua says: ' .. tostring(err) .. '. The tool that owns it may start with its defaults. An earlier copy may be in Backups.',
                    fixes = { { label = 'Show it', fn = function() core.showFile(path) end } } })
            end
        end
    end

    -- Files: strays, and the dump folder
    for _, f in ipairs(core.listDir(core.configDir)) do
        if f:lower():find("'s corpse", 1, true) then
            local path = core.configDir .. '/' .. f
            add(L, { level = 'info', area = 'Files', title = 'Saved under a corpse\'s name: ' .. f,
                detail = 'A tool saved this toon\'s file while it was dead. Nothing reads it; it can go.',
                fixes = { { label = 'Move it to Backups', confirm = true, fn = function() local ok, d = moveAside(core, path); st.msg = ok and ('Moved to ' .. core.winPath(d)) or d end } } })
        end
    end
    local iniDir = core.path('e3inis')
    for _, f in ipairs(iniDir and core.listDir(iniDir) or {}) do
        if f:lower():match('%.ini$') and f:find('%(%d+%)') then
            local path = iniDir .. '/' .. f
            add(L, { level = 'info', area = 'Files', title = 'An E3 ini copy: ' .. f,
                detail = 'E3 only reads <Name>_<server>.ini, so this copy does nothing - but it is easy to edit the wrong one.',
                fixes = { { label = 'Move it to Backups', confirm = true, fn = function() local ok, d = moveAside(core, path); st.msg = ok and ('Moved to ' .. core.winPath(d)) or d end } } })
        end
    end
    local dw = core.dumpWarning and core.dumpWarning()
    if dw then
        add(L, { level = 'warn', area = 'Files', title = 'The dump folder is in an awkward place', detail = dw,
            fixes = { { label = 'Use the usual folder', fn = function() core.setDumpDir('') end }, { label = 'Open Folders', fn = function() core.goTab('folders') end } } })
    end
    -- DPS and Bot watcher history left behind in a dump folder moved away from.
    -- Compare folders tidied first (same slashes, no trailing slash): the same folder
    -- spelled two ways is not an old folder, and an entry recorded that way must not
    -- report the current history as if it were left behind.
    local function normPath(p) return (tostring(p or ''):gsub('\\', '/'):gsub('/+$', ''):lower()) end
    local olds = {}
    for _, o in ipairs(type(cfg.dumpOld) == 'table' and cfg.dumpOld or {}) do olds[#olds + 1] = o end
    if core.defaultDumpDir and normPath(core.defaultDumpDir) ~= normPath(core.dumpDir()) then olds[#olds + 1] = core.defaultDumpDir end
    local PROG = '/DPS and Bot watcher/Dumps/Progressive dumps'
    local hereSide = false
    for _, f in ipairs(core.listDir(core.dumpDir() .. PROG)) do if f:find('^Progressive file %- before the move') then hereSide = true end end
    local seenOld = {}
    for _, o in ipairs(olds) do
        local key = normPath(o)
        if not seenOld[key] and key ~= normPath(core.dumpDir()) then
            seenOld[key] = true
            local text = core.readFile(o .. PROG .. '/Progressive file.txt', 4096)
            local n = text and tonumber(text:match('so far, with the one being played: (%d+) session')) or 0
            if n > 0 and not hereSide and not st.broughtOver then
                add(L, { level = 'warn', area = 'Files', title = string.format('%d session%s of DPS and Bot watcher history are in an old dump folder', n, n == 1 and '' or 's'),
                    detail = core.winPath(o) .. ' still has them; the dump folder now is ' .. core.winPath(core.dumpDir()) .. '. Bring them over so the one dump has them (nothing is deleted).',
                    fixes = { { label = 'Bring them over', fn = function()
                        local okH, msg = pcall(function() return core_bringHistory(core, o, core.dumpDir()) end)
                        st.broughtOver = okH and msg ~= nil
                        st.msg = (okH and msg) or 'Could not copy it.'
                    end } } })
            end
        end
    end
    -- OneDrive's conflict copies ("name-PCNAME.txt") in the dump folder
    local pc = tostring(os.getenv('COMPUTERNAME') or ''):lower()
    local conflicts = {}
    local function look(dir, depth)
        if depth > 4 then return end
        for _, f in ipairs(core.listDir(dir)) do
            local p2 = dir .. '/' .. f
            if core.isDir(p2) then look(p2, depth + 1)
            else
                local low = f:lower()
                if (pc ~= '' and low:find('%-' .. pc:gsub('%-', '%%-'), 1)) or low:find('%-desktop%-%w+') or low:find('%-laptop%-%w+') then conflicts[#conflicts + 1] = p2 end
            end
        end
    end
    pcall(look, core.dumpDir(), 0)
    if #conflicts > 0 then
        local names = {}
        for i = 1, math.min(5, #conflicts) do names[#names + 1] = conflicts[i]:match('([^/\\]+)$') end
        add(L, { level = 'warn', area = 'Files', title = string.format('%d OneDrive conflict cop%s in the dump folder', #conflicts, #conflicts == 1 and 'y' or 'ies'),
            detail = 'Like ' .. table.concat(names, ', ') .. '. OneDrive made them when two copies of a file changed at once. A dump folder outside OneDrive stops this.',
            fixes = { { label = 'Open the dump folder', fn = function() core.openFolder(core.dumpDir()) end }, { label = 'Choose another folder', fn = function() core.goTab('aidump') end } } })
    end
    -- scans that are missing or old
    local old = {}
    for _, f in ipairs(core.listDir(core.dumpDir() .. '/Scans')) do
        local d = core.loadData(core.dumpDir() .. '/Scans/' .. f)
        if type(d) == 'table' and (tonumber(d.version) or 1) < 3 then old[#old + 1] = tostring(d.name or f) end
    end
    if #old > 0 then
        add(L, { level = 'info', area = 'Setup', title = 'Old scans (no stats or AAs): ' .. table.concat(old, ', '),
            detail = 'Scan them again for the Toons and Inventory tabs.', fixes = { { label = 'Scan "Send to"', fn = function() core.send('/lua run EQmanager/scan') end } } })
    end

    table.sort(L, function(a, b)
        if LEVEL[a.level] ~= LEVEL[b.level] then return LEVEL[a.level] < LEVEL[b.level] end
        if a.area ~= b.area then return a.area < b.area end
        return a.title < b.title
    end)
    return L
end

-- /bcaa //x -> /e3bcaa /x and the like (EQBC needs //, E3 one /)
local function toE3(cmd)
    local c = tostring(cmd or '')
    c = c:gsub('/bcaa%s+//', '/e3bcaa /'):gsub('/bcga%s+//', '/e3bcga /'):gsub('/bca%s+//', '/e3bca /'):gsub('/bcg%s+//', '/e3bcg /')
    c = c:gsub('/bct%s+(%S+)%s+//', '/e3bct %1 /')
    return c
end

local function count(core)
    local c = { error = 0, warn = 0, info = 0 }
    for _, p in ipairs(st.list or {}) do c[p.level] = (c[p.level] or 0) + 1 end
    core.shared.tsCounts = c
end

local function tick(ctx)
    pcall(tgCollector)
    pcall(tgRepairTick, ctx.core)
    -- show what TurboGear said and how the repair is going straight away (the list is otherwise kept until Check again)
    if ctx.core.shared.tsRefresh then ctx.core.shared.tsRefresh = nil; st.list = nil end
    if tgSaid.changed or (tgfix and tgfix.changed) then
        tgSaid.changed = nil
        if tgfix then tgfix.changed = nil end
        st.list = nil
    end
    local core = ctx.core
    if not core.shared.troubleText then core.shared.troubleText = function() return st.aiText(ctx.cfg, core) end end
    -- every 5 minutes in the background, so the banner's chip can show what was found
    if not st.list or os.time() >= (st.nextAuto or 0) then
        if os.time() >= (st.nextAuto or 0) then
            st.nextAuto = os.time() + 300
            local ok, res = pcall(findAll, ctx.cfg, core)
            if ok then st.list, st.at = res, os.date('%H:%M:%S') end
        end
    end
    if st.list then count(core) end
    local q = st.bmFix
    if not q then return end
    local now = os.time()
    if q.phase == 'stop' then
        q.was = core.scriptRunning('buttonmaster')
        if q.was then core.runHere('/lua stop buttonmaster') end
        q.phase, q.at = 'write', now
    elseif q.phase == 'write' and now - q.at >= 2 then
        local path = core.configDir .. '/ButtonMaster.lua'
        local d = core.loadData(path)
        local n = 0
        if type(d) == 'table' and type(d.Buttons) == 'table' then
            for _, b in pairs(d.Buttons) do
                if type(b) == 'table' and type(b.Cmd) == 'string' then
                    local c = toE3(b.Cmd)
                    if c ~= b.Cmd then b.Cmd = c; n = n + 1 end
                end
            end
            if n > 0 then
                local ok, info = core.saveTable(path, d, 'ButtonMaster')
                st.msg = ok and string.format('Switched %d ButtonMaster button%s to E3 (the copy from before is in Backups\\ButtonMaster).', n, n == 1 and '' or 's')
                    or ('Could not save: ' .. tostring(info))
            else
                st.msg = 'No ButtonMaster button needed changing.'
            end
        end
        q.phase = 'start'
    elseif q.phase == 'start' then
        if q.was then core.runHere('/lua run buttonmaster') end
        st.bmFix, st.list = nil, nil
    end
end

---------------------------------------------------------------------------
-- The file for the AI
---------------------------------------------------------------------------
local function aiText(cfg, core)
    if not st.list then
        local ok, res = pcall(findAll, cfg, core)
        if ok then st.list, st.at = res, os.date('%H:%M:%S') end
    end
    local L = st.list or {}
    local out = {}
    local function A(s) out[#out + 1] = s or '' end
    A('EQmanager troubleshooting - ' .. os.date('%Y-%m-%d %H:%M:%S') .. ' - ' .. core.me())
    A('Upload this to an AI with what you were doing when it went wrong.')
    A('')
    A(string.format('== %d problems found ==', #L))
    for i, p in ipairs(L) do
        A(string.format('%d. [%s] [%s] %s', i, p.level, p.area, p.title))
        if p.detail then A('     ' .. p.detail) end
    end
    A('')
    A('== Around it ==')
    local names = {}
    for n in pairs(core.runningScripts()) do names[#names + 1] = n end
    table.sort(names)
    A('Lua running here: ' .. table.concat(names, ', '))
    A('Network: ' .. core.networkLabel() .. ' (setting ' .. tostring(cfg.network or 'auto') .. ')   E3 here: ' .. tostring(core.e3State() or 'not answering'))
    local plugs = {}
    for _, p in ipairs({ 'MQ2Mono', 'MQ2DanNet', 'MQ2EQBC', 'MQ2Nav', 'MQ2Events', 'MQ2Cast', 'MQ2Melee', 'MQ2AutoLoot' }) do
        plugs[#plugs + 1] = p .. '=' .. (core.pluginLoaded(p) and 'loaded' or 'no')
    end
    A('Plugins: ' .. table.concat(plugs, ', '))
    A('Folders: game ' .. core.winPath(core.path('game') or '?') .. ', E3 inis ' .. core.winPath(core.path('e3inis') or '?') .. ', dump ' .. core.winPath(core.dumpDir()))
    local rep = core.readFile(core.dumpDir() .. '/DPS and Bot watcher/Dumps/Bot watcher report.txt')
    if rep then
        A('')
        A('== Bot watcher report (start) ==')
        local n = 0
        for line in rep:gmatch('([^\n]*)\n') do n = n + 1; if n > 60 then break end; A(line:gsub('\r', '')) end
    end
    A('')
    A('Also useful to upload: EQmanager-report.txt (Files > Report), the Progressive file, and Lua captures of any tool involved.')
    return table.concat(out, '\r\n') .. '\r\n'
end

st.aiText = aiText

local function writeAI(cfg, core)
    local text = aiText(cfg, core)
    local dir = core.dumpDir() .. '/Troubleshooting'
    core.ensureDir(dir)
    local path = dir .. '/Troubleshooting for the AI.txt'
    core.writeFile(path, text)
    st.aiPath = path
    st.msg = 'Written: ' .. core.winPath(path)
    core.log(st.msg)
end

---------------------------------------------------------------------------
-- Drawing
---------------------------------------------------------------------------
local function draw(ctx)
    local cfg, core = ctx.cfg, ctx.core
    if st.recheck and os.time() >= st.recheck then st.recheck = nil; st.list = nil end
    if not st.list then
        local ok, res = pcall(findAll, cfg, core)
        st.list = ok and res or { { level = 'error', area = 'Setup', title = 'The checks failed: ' .. tostring(res) } }
        st.at = os.date('%H:%M:%S')
        st.nextAuto = os.time() + 300
    end
    if ImGui.Button(core.withIcon('FA_REFRESH', 'Check everything again') .. '##ts_again') then st.list = nil; return end
    ImGui.SameLine()
    -- with the one dump (Files > One dump for the AI) and tidying on, there is no separate file to make
    local oneOnly = core.shared.makeOneDump and not (type(cfg.aidump) == 'table' and cfg.aidump.tidy == false)
    if not oneOnly and ImGui.Button(core.withIcon('FA_FILE_TEXT_O', 'Write the file for the AI') .. '##ts_ai') then pcall(writeAI, cfg, core) end
    if core.shared.makeOneDump then
        if not oneOnly then ImGui.SameLine() end
        if ImGui.Button(core.withIcon('FA_ARCHIVE', 'Make the one dump for the AI') .. '##ts_one') then core.shared.makeOneDump(); st.msg = 'Making the one dump (everything, Troubleshoot included) - see Files > One dump for the AI.' end
        if ImGui.IsItemHovered() then ImGui.SetTooltip('One file with everything: <dump folder>\\EQmanager - everything for the AI.txt') end
    end
    if ImGui.IsItemHovered() then ImGui.SetTooltip('Every problem and what is around it, in one file to upload: <dump folder>\\Troubleshooting\\Troubleshooting for the AI.txt') end
    if st.aiPath then
        ImGui.SameLine()
        if ImGui.SmallButton('Show it##ts_aishow') then core.showFile(st.aiPath) end
    end
    if st.msg ~= '' then ImGui.TextColored(0.52, 0.86, 0.62, 1, esc(st.msg)) end
    local counts = { error = 0, warn = 0, info = 0 }
    for _, p in ipairs(st.list) do counts[p.level] = (counts[p.level] or 0) + 1 end
    -- one bar of everything found: red to fix, orange worth a look, blue for your information
    local f = loadfile(core.scriptDir .. '/lib/bars.lua')
    local okB, B = false, nil
    if f then okB, B = pcall(f) end
    if okB and type(B) == 'table' and #st.list > 0 then
        B.stack({ { counts.error, B.RED, 'To fix' }, { counts.warn, B.ORANGE, 'Worth a look' }, { counts.info, B.BLUE, 'For your information' } }, 420, 14)
    end
    ImGui.TextColored(0.96, 0.46, 0.46, 1, esc(string.format('%d to fix', counts.error)))
    ImGui.SameLine()
    ImGui.TextColored(0.96, 0.70, 0.36, 1, esc(string.format('   %d worth a look', counts.warn)))
    ImGui.SameLine()
    ImGui.TextDisabled(esc(string.format('   %d for your information   (checked %s)', counts.info, tostring(st.at))))
    ImGui.SetNextItemWidth(150)
    local na = ImGui.Combo('Show##ts_area', st.area, AREAS, #AREAS)
    if type(na) == 'number' and AREAS[na] then st.area = na end
    ImGui.SameLine()
    local ai = ImGui.Checkbox(string.format('Also check inis of toons not in my roster (%d)##ts_allinis', st.skippedInis or 0), st.allInis == true)
    if type(ai) == 'boolean' and ai ~= (st.allInis == true) then st.allInis = ai; st.list = nil end
    if ImGui.IsItemHovered() then ImGui.SetTooltip('Your E3 folder also holds other players\' inis (friends\' teams and others); they are left out unless you tick this.') end
    ImGui.Separator()
    local shown = 0
    for i, p in ipairs(st.list) do
        if st.area == 1 or p.area == AREAS[st.area] then
            shown = shown + 1
            ImGui.PushID('ts' .. i)
            local col = (p.level == 'error' and { 0.96, 0.46, 0.46 }) or (p.level == 'warn' and { 0.96, 0.70, 0.36 }) or { 0.60, 0.75, 0.95 }
            local ic = (p.level == 'error' and 'FA_TIMES_CIRCLE') or (p.level == 'warn' and 'FA_EXCLAMATION_TRIANGLE') or 'FA_INFO_CIRCLE'
            ImGui.TextColored(col[1], col[2], col[3], 1, esc(core.withIcon(ic, '[' .. p.area .. '] ' .. p.title)))
            if p.detail then ImGui.TextWrapped(esc('      ' .. p.detail)) end
            for fi, f in ipairs(p.fixes or {}) do
                if fi == 1 then ImGui.Text('      ') ; ImGui.SameLine() else ImGui.SameLine() end
                local key = i .. '_' .. fi
                local armed = st.armed[key] and os.time() - st.armed[key] <= 5
                local label = (f.confirm and armed) and ('Press again: ' .. f.label) or f.label
                if ImGui.SmallButton(core.withIcon('FA_WRENCH', label) .. '##fx' .. fi) then
                    if f.confirm and not armed then st.armed[key] = os.time()
                    else
                        local before = st.msg
                        local ok, err = pcall(f.fn)
                        if ok then
                            if st.msg == before then st.msg = 'Done: ' .. f.label end
                            st.recheck = os.time() + 3     -- look again shortly, to show what the fix changed
                        else
                            st.msg = tostring(err)
                        end
                        st.armed[key] = nil
                    end
                end
            end
            ImGui.PopID()
        end
    end
    if shown == 0 then ImGui.TextColored(0.52, 0.86, 0.62, 1, esc(core.withIcon('FA_CHECK_CIRCLE', 'Nothing found here.'))) end
end

return {
    id = 'troubleshoot',
    label = 'Troubleshoot',
    group = 'Fix',
    icon = 'FA_MEDKIT',
    order = 10,
    version = '1.12.4',
    draw = draw,
    tick = tick,
}
