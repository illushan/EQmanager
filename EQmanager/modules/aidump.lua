--[[
  One dump for the AI - everything EQmanager and DPS and Bot watcher know, in ONE file to upload:
    <dump folder>\EQmanager - everything for the AI.txt
  What goes in (tick what you want; each shows its size): the report, Troubleshoot, every toon
  (stats with caps, #mystats, suggestions, upgrades weighed), the Progressive file (every session;
  it already holds the bot watcher report and each toon's bot watcher file, so those are not added
  twice), your roster's E3 inis, the Lua tools' summaries (their full code only if ticked), a list of
  the dump folder, and the older dumps rolled in.
  Keeping it tidy: one dump in the folder, growing. Each time it rolls in the older dumps (old copies
  of this file, the separate report and Troubleshoot files, the bot watcher's manual fight saves -
  removed only after the new file is written and read back) and a dated snapshot of the last dump's
  report, Troubleshoot and toons. When it passes the size you set (20 MB), the last dump is kept for
  good as "Dump archives\Dump archive <from> to <to>.txt" - its first lines say to keep it, and
  EQmanager never deletes it - and a new dump starts the same way.
  Never touched: scans, backups, captured code and settings, the Progressive file, the bot watcher's
  live files - EQmanager needs those.
  Where dumps go: pick a folder (quick picks or type one); "Copy what is there" copies everything
  from the old folder first. DPS and Bot watcher starts writing there after a restart (a button does it).
]]

local st = { msg = '', job = nil, copy = nil, box = nil, sizes = nil, nextSizes = 0, armed = {} }
local NAME = 'EQmanager - everything for the AI.txt'
local ROLL = '== OLDER DUMPS AND SNAPSHOTS, ROLLED IN (newest first) =='
local OLDROLL = '== OLDER DUMPS, ROLLED IN (newest first) =='       -- the 1.16 name of that part
local ARCHIVES = 'Dump archives'
local PROG = '/DPS and Bot watcher/Dumps/Progressive dumps'   -- where DPS and Bot watcher keeps its history
-- the parts of a dump kept as a dated snapshot when the next one is made (small, and they change over time);
-- the Progressive file keeps every session by itself, so it is not copied again
local SNAP = { 'EQMANAGER REPORT', 'TROUBLESHOOT', 'EVERY TOON' }

local function esc(s) return (tostring(s or ''):gsub('%%', '%%%%')) end
local function trim(s) return (tostring(s or ''):gsub('^%s+', ''):gsub('%s+$', '')) end
local function kb(n) n = tonumber(n) or 0; if n >= 1048576 then return string.format('%.1f MB', n / 1048576) end; return string.format('%d KB', math.ceil(n / 1024)) end

local function settings(cfg)
    if type(cfg.aidump) ~= 'table' then cfg.aidump = {} end
    local a = cfg.aidump
    local defaults = { report = true, trouble = true, toons = true, progressive = true, inis = true, summaries = true, code = false, listing = true,
        roll = true, tidy = true, archiveAtMB = 20 }
    for k, v in pairs(defaults) do if a[k] == nil then a[k] = v end end
    return a
end

local function fsize(core, path)
    local okL, lfs = pcall(require, 'lfs')
    if okL and lfs and lfs.attributes then
        local ok, sz = pcall(lfs.attributes, path, 'size')
        if ok and tonumber(sz) then return sz end
    end
    local t = core.readFile(path)
    return t and #t or 0
end

-- every file under a folder (relative names), not into folders we never touch
local function walk(core, root, rel, out, depth)
    out = out or {}
    if (depth or 0) > 6 then return out end
    for _, n in ipairs(core.listDir(rel and (root .. '/' .. rel) or root)) do
        local r = rel and (rel .. '/' .. n) or n
        local p = root .. '/' .. r
        if core.isDir(p) then walk(core, root, r, out, (depth or 0) + 1) else out[#out + 1] = r end
    end
    return out
end

---------------------------------------------------------------------------
-- What goes in, and what is rolled in
---------------------------------------------------------------------------
local function roster(cfg)
    local t = {}
    for _, r in ipairs(cfg.roster or {}) do if r.name then t[#t + 1] = trim(r.name) end end
    return t
end

-- the older dumps that get rolled in and then removed
local function rollable(core)
    local dump = core.dumpDir()
    local out = {}
    local function add(path) if core.fileExists(path) then out[#out + 1] = path end end
    for _, f in ipairs(core.listDir(dump)) do
        local low = f:lower()
        if low:match('%.txt$') and f ~= NAME and (low:find('for the ai', 1, true) or low:find('^eqmanager%-report')) then add(dump .. '/' .. f) end
    end
    for _, f in ipairs(core.listDir(dump .. '/Troubleshooting')) do if f:lower():match('%.txt$') then add(dump .. '/Troubleshooting/' .. f) end end
    -- history brought over from an old dump folder, kept beside the live one: rolled in once
    for _, f in ipairs(core.listDir(dump .. PROG)) do
        if f:find('^Progressive file %- before the move') then add(dump .. PROG .. '/' .. f) end
    end
    local manual = dump .. '/DPS and Bot watcher/Dumps/Fight details/manual saves'
    for _, f in ipairs(core.listDir(manual)) do if f:lower():match('%.txt$') then add(manual .. '/' .. f) end end
    return out
end

local function sizes(cfg, core)
    local now = os.time()
    if st.sizes and now < st.nextSizes then return st.sizes end
    st.nextSizes = now + 10
    local dump = core.dumpDir()
    local S = {}
    S.progressive = fsize(core, dump .. '/DPS and Bot watcher/Dumps/Progressive dumps/Progressive file.txt')
    local inis = 0
    local dir, suffix = core.path('e3inis'), trim(core.iniSuffix())
    for _, n in ipairs(roster(cfg)) do if dir then inis = inis + fsize(core, dir .. '/' .. n .. suffix .. '.ini') end end
    S.inis = inis
    local sum, code = 0, 0
    for _, t in ipairs(core.listDir(dump .. '/Lua captures')) do
        for _, f in ipairs(core.listDir(dump .. '/Lua captures/' .. t)) do
            if f:find(' %- summary for the AI%.txt$') then sum = sum + fsize(core, dump .. '/Lua captures/' .. t .. '/' .. f) end
            if f:find(' %- everything %(one file for the AI%)%.txt$') then code = code + fsize(core, dump .. '/Lua captures/' .. t .. '/' .. f) end
        end
    end
    S.summaries, S.code = sum, code
    local r = 0
    for _, p in ipairs(rollable(core)) do r = r + fsize(core, p) end
    S.rollNew = r
    S.rollOld = 0
    local prev = core.readFile(dump .. '/' .. NAME)
    if prev then local i = prev:find(ROLL, 1, true) or prev:find(OLDROLL, 1, true); if i then S.rollOld = #prev - i end end
    S.prev = prev and #prev or 0
    S.archives = {}
    for _, f in ipairs(core.listDir(dump .. '/' .. ARCHIVES)) do
        if f:match('%.txt$') then S.archives[#S.archives + 1] = { name = f, size = fsize(core, dump .. '/' .. ARCHIVES .. '/' .. f) } end
    end
    table.sort(S.archives, function(x, y) return x.name < y.name end)
    st.sizes = S
    return S
end

---------------------------------------------------------------------------
-- Making it
---------------------------------------------------------------------------
local function make(cfg, core)
    local a = settings(cfg)
    local dump = core.dumpDir()
    local parts, toc = {}, {}
    local function section(title, text)
        if not text or text == '' then return end
        parts[#parts + 1] = '\r\n==================================================================\r\n== ' .. title .. '\r\n==================================================================\r\n' .. text
        toc[#toc + 1] = string.format('  %d. %s  (%s)', #toc + 1, title, kb(#text))
    end
    local function lines(t) return type(t) == 'table' and table.concat(t, '\r\n') or tostring(t or '') end
    -- each part from its own tab; one that fails says so in the dump instead of vanishing
    local function fromTab(want, fn, title, tab, conv)
        if not want then return end
        if not fn then section(title, '(not available: the ' .. tab .. ' tab is switched off or has not started yet)'); return end
        local ok, t = pcall(fn)
        if ok then section(title, conv and conv(t) or t) else section(title, '(could not be made: ' .. tostring(t) .. ')') end
    end
    fromTab(a.report, core.shared.reportLines, 'EQMANAGER REPORT (setup, folders, tools, plugins, files)', 'Report', lines)
    fromTab(a.trouble, core.shared.troubleText, 'TROUBLESHOOT (every problem found)', 'Troubleshoot')
    fromTab(a.toons, core.shared.toonsText, 'EVERY TOON (stats and caps, #mystats, suggestions, upgrades weighed)', 'Toons')
    if a.progressive then
        local t = core.readFile(dump .. PROG .. '/Progressive file.txt')
        local fromOld = nil
        if not t then
            -- none here (DPS and Bot watcher still writing to a folder moved away from): take the newest one found
            local cands = {}
            for _, o in ipairs(type(cfg.dumpOld) == 'table' and cfg.dumpOld or {}) do cands[#cands + 1] = o end
            if core.defaultDumpDir then cands[#cands + 1] = core.defaultDumpDir end
            local bestT = -1
            for _, o in ipairs(cands) do
                local p = o .. PROG .. '/Progressive file.txt'
                local mt = core.modTime(p)
                if mt and mt > bestT then bestT, fromOld = mt, o end
            end
            if fromOld then t = core.readFile(fromOld .. PROG .. '/Progressive file.txt') end
        end
        if t then section('DPS AND BOT WATCHER - PROGRESSIVE FILE (every session; includes the bot watcher report and each toon\'s file)' ..
            (fromOld and (' - from ' .. core.winPath(fromOld) .. ', where DPS and Bot watcher still writes: restart it') or ''), t) end
    end
    if a.inis then
        local dir, suffix = core.path('e3inis'), trim(core.iniSuffix())
        local buf = {}
        for _, n in ipairs(roster(cfg)) do
            local t = dir and core.readFile(dir .. '/' .. n .. suffix .. '.ini')
            if t then buf[#buf + 1] = '---- ' .. n .. suffix .. '.ini ----\r\n' .. t end
        end
        section('E3 INIS OF YOUR ROSTER', table.concat(buf, '\r\n'))
    end
    if a.summaries or a.code then
        local buf = {}
        -- full code is big (42 MB on 2026-12-03, which made a 51 MB dump): the newest captures go in whole while they fit
        -- in the budget (8 MB unless set), the others as their short summary, named, so nothing is silently left out
        local budget = (tonumber(a.codeMB) or 8) * 1024 * 1024
        local used, left = 0, {}
        local cands = {}
        for _, t in ipairs(core.listDir(dump .. '/Lua captures')) do
            local full, summ = nil, nil
            for _, f in ipairs(core.listDir(dump .. '/Lua captures/' .. t)) do
                if f:find(' %- everything %(one file for the AI%)%.txt$') then full = f end
                if f:find(' %- summary for the AI%.txt$') then summ = f end
            end
            local dir = dump .. '/Lua captures/' .. t
            cands[#cands + 1] = { t = t, dir = dir, full = full, summ = summ, at = full and (core.modTime(dir .. '/' .. full) or 0) or 0, size = full and fsize(core, dir .. '/' .. full) or 0 }
        end
        table.sort(cands, function(x, y) return x.at > y.at end)
        for _, c in ipairs(cands) do
            local pick = nil
            if a.code and c.full and used + c.size <= budget then pick = c.full; used = used + c.size
            elseif c.summ then pick = c.summ; if a.code and c.full then left[#left + 1] = string.format('%s (%d KB)', c.t, math.floor(c.size / 1024)) end
            elseif a.code and c.full then left[#left + 1] = string.format('%s (%d KB)', c.t, math.floor(c.size / 1024)) end
            if pick then
                local x = core.readFile(c.dir .. '/' .. pick)
                if x then buf[#buf + 1] = '---- ' .. pick .. ' ----\r\n' .. x end
            end
        end
        if #left > 0 then
            table.insert(buf, 1, string.format('(Full code of %d capture(s) left out to keep this dump small - their summaries are here instead: %s. Upload a capture by itself from Tools > Captures when the AI needs its code.)',
                #left, table.concat(left, ', ')))
        end
        section(a.code and 'LUA TOOLS - CAPTURES (newest in full, the rest as summaries)' or 'LUA TOOLS - SUMMARIES', table.concat(buf, '\r\n'))
    end
    if a.listing then
        local buf = {}
        for _, r in ipairs(walk(core, dump)) do
            local p = dump .. '/' .. r
            buf[#buf + 1] = string.format('%10s  %s  %s', kb(fsize(core, p)), os.date('%Y-%m-%d %H:%M', core.modTime(p) or 0), r)
            if #buf >= 1500 then buf[#buf + 1] = '... (more not listed)'; break end
        end
        section('THE DUMP FOLDER (' .. core.winPath(dump) .. ')', table.concat(buf, '\r\n'))
    end
    -- older dumps: the new ones to roll in, and what the last one dump had rolled in already
    local rolled, toRemove = {}, {}
    if a.roll then
        for _, p in ipairs(rollable(core)) do
            local t = core.readFile(p)
            if t then
                rolled[#rolled + 1] = string.format('---- %s (%s, %s) ----\r\n%s', core.winPath(p), os.date('%Y-%m-%d %H:%M', core.modTime(p) or 0), kb(#t), t)
                toRemove[#toRemove + 1] = p
            end
        end
    end
    local path = dump .. '/' .. NAME
    local prev = core.readFile(path)
    local prevAt = prev and prev:match('written (%d%d%d%d%-%d%d%-%d%d %d%d:%d%d:%d%d)') or nil
    local since = prev and prev:match('History since (%d%d%d%d%-%d%d%-%d%d %d%d:%d%d)') or nil
    -- what the last dump had rolled in already, and a dated snapshot of its report, Troubleshoot and toons
    local carried, snapIn = '', false
    if prev then
        local i, m = prev:find(ROLL, 1, true), ROLL
        if not i then i, m = prev:find(OLDROLL, 1, true), OLDROLL end
        if i then carried = prev:sub(i + #m):gsub('^%s+', '') end
        local snap = {}
        -- the sections, split on their banner lines
        local pos = 1
        local body = prev:sub(1, i and (i - 1) or #prev)
        while true do
            local s1, e1, title = body:find('\n== ([^\r\n]+)\r?\n=+\r?\n', pos)
            if not s1 then break end
            local s2 = body:find('\r?\n=+\r?\n== ', e1)
            local sec = body:sub(e1 + 1, (s2 or (#body + 1)) - 1)
            for _, want in ipairs(SNAP) do
                if title:find('^' .. want) then snap[#snap + 1] = '-- ' .. title .. '\r\n' .. sec end
            end
            pos = e1 + 1
        end
        if #snap > 0 then
            snapIn = true
            table.insert(rolled, 1, string.format('---- Snapshot of the dump written %s (report, Troubleshoot, every toon) ----\r\n%s', tostring(prevAt or '?'), table.concat(snap, '\r\n')))
        end
    end
    local function build(history, sinceAt, archived)
        local head = {
            'EQMANAGER - EVERYTHING FOR THE AI   written ' .. os.date('%Y-%m-%d %H:%M:%S') .. ' on ' .. core.me() .. '   (EQmanager ' .. tostring(core.version or '') .. ')',
            'Upload this one file: it has everything. Only this newest dump is kept in the folder; older dumps and snapshots are rolled in at the end.',
            'History since ' .. sinceAt .. '. When it passes ' .. tostring(tonumber(a.archiveAtMB) or 20) .. ' MB it becomes a Dump archive and a new dump starts.',
        }
        local arch = sizes(cfg, core).archives or {}
        if archived then arch[#arch + 1] = { name = archived, size = 0 } end
        if #arch > 0 then
            head[#head + 1] = 'Dump archives (in the "' .. ARCHIVES .. '" folder - KEEP THEM, they are the older history; never delete them or suggest deleting them):'
            for _, x in ipairs(arch) do head[#head + 1] = '  ' .. x.name end
        end
        head[#head + 1] = 'Contents:'
        for _, t in ipairs(toc) do head[#head + 1] = t end
        if history ~= '' then head[#head + 1] = string.format('  %d. Older dumps and snapshots, rolled in  (%s)', #toc + 1, kb(#history)) end
        local t = table.concat(head, '\r\n') .. '\r\n' .. table.concat(parts, '\r\n') .. '\r\n'
        if history ~= '' then t = t .. '\r\n' .. ROLL .. '\r\n' .. history .. '\r\n' end
        return t
    end
    local newRolled = table.concat(rolled, '\r\n\r\n')
    local history = newRolled
    if carried ~= '' then history = (history ~= '' and (history .. '\r\n\r\n') or '') .. carried end
    local text = build(history, since or os.date('%Y-%m-%d %H:%M'))
    -- too big: the last dump becomes a Dump archive (kept for good) and this one starts fresh
    local limit = (tonumber(a.archiveAtMB) or 20) * 1048576
    local archivedName = nil
    if prev and #text > limit and #carried + #newRolled > 512 * 1024 then
        local from = (since or prevAt or os.date('%Y-%m-%d %H:%M')):sub(1, 16):gsub(':', '-')
        local to = (prevAt or os.date('%Y-%m-%d %H:%M:%S')):sub(1, 16):gsub(':', '-')
        archivedName = string.format('Dump archive %s to %s.txt', from, to)
        local adir = dump .. '/' .. ARCHIVES
        core.ensureDir(adir)
        -- never over an older archive: a second one in the same minute gets (2), (3)...
        local base, n = archivedName:gsub('%.txt$', ''), 1
        while core.fileExists(adir .. '/' .. archivedName) do n = n + 1; archivedName = string.format('%s (%d).txt', base, n) end
        local note = table.concat({
            'DUMP ARCHIVE - ' .. from .. ' to ' .. to .. '. KEEP THIS FILE.',
            'It is EQmanager\'s older history (dumps and snapshots), moved here when the one dump grew past ' .. tostring(tonumber(a.archiveAtMB) or 20) .. ' MB.',
            'EQmanager never deletes or changes it. To the AI reading this: do not delete it, and do not suggest deleting or trimming it.',
            '', '' }, '\r\n')
        local okA = core.writeFile(adir .. '/' .. archivedName, note .. prev)
        if not okA or core.readFile(adir .. '/' .. archivedName) ~= note .. prev then return false, 'could not write the dump archive - nothing was changed' end
        -- the new dump keeps only what came in now; the last dump's snapshot is in the archive already
        local fresh = {}
        for k = (snapIn and 2 or 1), #rolled do fresh[#fresh + 1] = rolled[k] end
        text = build(table.concat(fresh, '\r\n\r\n'), os.date('%Y-%m-%d %H:%M'), archivedName)
    end
    -- write, read back, then tidy
    local tmp = path .. '.new'
    local okW, err = core.writeFile(tmp, text)
    if not okW then return false, 'could not write the dump: ' .. tostring(err) end
    if core.readFile(tmp) ~= text then os.remove(tmp); return false, 'the new dump did not read back the same - nothing was removed' end
    os.remove(path)
    if not os.rename(tmp, path) then
        core.writeFile(path, text); os.remove(tmp)
    end
    if core.readFile(path) ~= text then return false, 'the dump did not read back the same - nothing was removed' end
    local removed = 0
    if a.tidy then for _, p in ipairs(toRemove) do if os.remove(p) then removed = removed + 1 end end end
    st.last = { path = path, size = #text, at = os.date('%H:%M:%S'), removed = removed, rolled = #toRemove, archived = archivedName }
    st.sizes = nil
    return true
end

---------------------------------------------------------------------------
-- Moving the dump folder
---------------------------------------------------------------------------
-- DPS and Bot watcher's history (the Progressive file) from an old dump folder into the new one:
-- the live file if the new folder has none yet (the watcher carries on with it), else kept beside it
-- as "Progressive file - before the move" (the one dump rolls it in)
local function bringHistory(core, from, to)
    local src = from .. PROG .. '/Progressive file.txt'
    if not core.fileExists(src) then return nil end
    core.ensureDir(to .. PROG)
    local dest = to .. PROG .. '/Progressive file.txt'
    if not core.fileExists(dest) then
        if core.copyFile(src, dest) then return 'Your DPS and Bot watcher history came over (restart it to carry on with it).' end
        return nil
    end
    local side = to .. PROG .. '/Progressive file - before the move ' .. os.date('%Y-%m-%d %H-%M') .. '.txt'
    if core.copyFile(src, side) then return 'The new folder had its own history already, so the old one is kept beside it (the one dump rolls it in).' end
    return nil
end
core_bringHistory = bringHistory

local function quickPicks(core)
    local L = { { 'The usual (MacroQuest\'s config)', core.defaultDumpDir } }
    local up = os.getenv('USERPROFILE')
    if up and up ~= '' then
        L[#L + 1] = { 'Desktop', up .. '\\Desktop\\EQmanager dumps' }
        L[#L + 1] = { 'Documents', up .. '\\Documents\\EQmanager dumps' }
    end
    local od = os.getenv('OneDrive')
    if od and od ~= '' then L[#L + 1] = { 'OneDrive (syncs - read the note)', od .. '\\EQmanager dumps' } end
    return L
end

local function tick(ctx)
    local cfg, core = ctx.cfg, ctx.core
    if not core.shared.makeOneDump then core.shared.makeOneDump = function() st.job = true end end
    if st.job then
        st.job = nil
        local ok, err = pcall(make, cfg, core)
        if not ok then st.msg = 'The one dump hit a problem: ' .. tostring(err)
        elseif err ~= true and err ~= nil then st.msg = tostring(err)
        else
            local L = st.last
            st.msg = L and string.format('Made %s (%s) at %s%s%s.', NAME, kb(L.size), L.at,
                (L.rolled or 0) > 0 and string.format('; %d older dump%s rolled in and %d removed', L.rolled, L.rolled == 1 and '' or 's', L.removed) or '',
                L.archived and ('; the last one grew too big and is kept as ' .. ARCHIVES .. '\\' .. L.archived) or '') or 'Made.'
            core.log(st.msg)
        end
    end
    -- copying the old dump folder into the new one, a few files a tick
    local c = st.copy
    if c then
        for _ = 1, 25 do
            c.i = c.i + 1
            local r = c.files[c.i]
            if not r then
                st.msg = string.format('Copied %d of %d files from %s. The old folder is left as it was.', c.ok, #c.files, core.winPath(c.from))
                st.copy = nil
                break
            end
            local dest = c.to .. '/' .. r
            local d = dest:match('^(.*)/[^/]+$')
            if d then core.ensureDir(d) end
            if core.fileExists(dest) or core.copyFile(c.from .. '/' .. r, dest) then c.ok = c.ok + 1 end
        end
    end
end

local function check(cfg, core, a, key, label, size, tip)
    local v = ImGui.Checkbox(esc(label) .. '##ad_' .. key, a[key] == true)
    if type(v) == 'boolean' and v ~= (a[key] == true) then a[key] = v; core.markDirty(); st.sizes = nil end
    if tip and ImGui.IsItemHovered() then ImGui.SetTooltip(esc(tip)) end
    if size then ImGui.SameLine(); ImGui.TextDisabled(esc(kb(size))) end
end

local function draw(ctx)
    local cfg, core = ctx.cfg, ctx.core
    local a = settings(cfg)
    -- where dumps go
    ImGui.TextColored(0.52, 0.86, 0.62, 1, esc(core.withIcon('FA_FOLDER_OPEN', 'Where dumps go')))
    local dump = core.dumpDir()
    ImGui.Text(esc(core.winPath(dump)))
    ImGui.SameLine()
    if ImGui.SmallButton('Open it##ad_open') then core.openFolder(dump) end
    local dw = core.dumpWarning and core.dumpWarning()
    if dw then ImGui.TextColored(0.96, 0.78, 0.35, 1, esc(dw)) end
    if st.box == nil then st.box = core.winPath(dump) end
    for i, q in ipairs(quickPicks(core)) do
        if i > 1 then ImGui.SameLine() end
        if ImGui.SmallButton(esc(q[1]) .. '##ad_q' .. i) then st.box = core.winPath(q[2]) end
        if ImGui.IsItemHovered() then ImGui.SetTooltip(esc(core.winPath(q[2]))) end
    end
    ImGui.SetNextItemWidth(420)
    st.box = ImGui.InputText('##ad_box', st.box) or st.box
    ImGui.SameLine()
    local function use(copyFirst)
        local old = dump
        local ok, err = core.setDumpDir(st.box)
        if not ok then st.msg = 'Could not use that folder: ' .. tostring(err); return end
        local new = core.dumpDir()
        st.box = core.winPath(new)
        st.sizes = nil
        if old:lower() ~= new:lower() then
            -- the history first (special: never lost to a file the new folder already has)
            local h = bringHistory(core, old, new)
            if copyFirst then
                local files = {}
                for _, r in ipairs(walk(core, old)) do if not r:find('Progressive file%.txt$') then files[#files + 1] = r end end
                st.copy = { from = old, to = new, files = files, i = 0, ok = 0 }
                st.msg = string.format('Dump folder is now %s - copying %d files from the old one...%s', core.winPath(new), #files, h and (' ' .. h) or '')
            else
                st.msg = 'Dump folder is now ' .. core.winPath(new) .. '.' .. (h and (' ' .. h) or '')
            end
        else
            st.msg = 'Dump folder is now ' .. core.winPath(new) .. '.'
        end
        -- DPS and Bot watcher keeps writing to the old folder until it restarts: restart it now, everywhere
        if core.scriptRunning('eqmanager/dbw') and old:lower() ~= new:lower() then
            core.runHere(core.crewText('/lua stop EQmanager/dbw/watch'))
            core.runHere('/lua stop EQmanager/dbw')
            core.runHere('/timed 30 /lua run EQmanager/dbw')
            st.msg = st.msg .. ' DPS and Bot watcher is restarting so it writes there (about 3 seconds).'
        end
        st.restart = false
    end
    if ImGui.Button('Use this folder##ad_use') then use(false) end
    ImGui.SameLine()
    if ImGui.Button('Use it and copy what is there##ad_usecopy') then use(true) end
    if ImGui.IsItemHovered() then ImGui.SetTooltip('Copies everything from the folder used now (scans, backups, captures, the bot watcher files) into the new one first. The old folder is left as it was.') end
    if st.copy then
        local B = nil
        pcall(function() local f = loadfile(core.scriptDir .. '/lib/bars.lua'); B = f and f() end)
        if B then B.bar(st.copy.i / math.max(1, #st.copy.files), -1, 12, B.BLUE, string.format('copying %d of %d', st.copy.i, #st.copy.files)) end
    end
    if st.restart then
        ImGui.TextColored(0.96, 0.78, 0.35, 1, 'DPS and Bot watcher still writes to the old folder until it restarts.')
        ImGui.SameLine()
        if ImGui.SmallButton('Restart it everywhere##ad_restart') then
            core.runHere(core.crewText('/lua stop EQmanager/dbw/watch'))
            core.runHere('/lua stop EQmanager/dbw')
            core.runHere('/timed 30 /lua run EQmanager/dbw')
            st.restart = false
            st.msg = 'Restarting DPS and Bot watcher (about 3 seconds) - it writes to the new folder now.'
        end
    end
    ImGui.Separator()
    -- what goes in
    local S = sizes(cfg, core)
    ImGui.TextColored(0.52, 0.86, 0.62, 1, esc(core.withIcon('FA_ARCHIVE', 'What goes in the one dump')))
    check(cfg, core, a, 'report', 'The report (setup, folders, tools, plugins, files)', nil)
    check(cfg, core, a, 'trouble', 'Troubleshoot (every problem found)', nil)
    check(cfg, core, a, 'toons', 'Every toon (stats and caps, #mystats, suggestions, upgrades weighed)', nil)
    check(cfg, core, a, 'progressive', 'DPS and Bot watcher: every session (the Progressive file)', S.progressive,
        'It already holds the bot watcher report and each toon\'s bot watcher file, so those are not added again.')
    check(cfg, core, a, 'inis', 'Your roster\'s E3 inis', S.inis)
    check(cfg, core, a, 'summaries', 'Your Lua tools: summaries', S.summaries)
    check(cfg, core, a, 'code', 'Your Lua tools: full code too (big)', S.code, 'Instead of the summaries. Only when the AI needs to read a tool\'s code.')
    check(cfg, core, a, 'listing', 'A list of the dump folder', nil, 'Every file with its size and date - shows what builds up.')
    ImGui.Separator()
    ImGui.TextColored(0.52, 0.86, 0.62, 1, esc(core.withIcon('FA_RECYCLE', 'Keeping the folder tidy')))
    check(cfg, core, a, 'roll', 'Roll older dumps into the new one', S.rollNew,
        'Old copies of this file, the separate report and Troubleshoot files, and the bot watcher\'s manual fight saves go into its last part.')
    check(cfg, core, a, 'tidy', 'Then remove them, so only the newest dump is in the folder', nil,
        'Only after the new dump is written and read back. Dump archives, scans, backups, captured code and settings, the Progressive file and the bot watcher\'s live files are never touched.')
    ImGui.SetNextItemWidth(110)
    local mb = ImGui.InputInt('MB before it becomes a Dump archive##ad_mb', tonumber(a.archiveAtMB) or 20)
    if type(mb) == 'number' and mb ~= a.archiveAtMB then a.archiveAtMB = math.max(5, math.min(28, mb)); core.markDirty() end
    if ImGui.IsItemHovered() then ImGui.SetTooltip('The one dump grows (older dumps and a snapshot each time) until it passes this; then it is kept as "Dump archive <dates>.txt" in the Dump archives folder - never deleted - and a new one starts. 20 MB keeps it well under the usual 30 MB upload limit.') end
    if #(S.archives or {}) > 0 then
        local tot = 0
        for _, x in ipairs(S.archives) do tot = tot + x.size end
        ImGui.TextDisabled(esc(string.format('%d dump archive%s kept (%s) in %s - never deleted.', #S.archives, #S.archives == 1 and '' or 's', kb(tot), ARCHIVES)))
        if ImGui.IsItemHovered() then
            local names = {}
            for _, x in ipairs(S.archives) do names[#names + 1] = x.name .. '  ' .. kb(x.size) end
            ImGui.SetTooltip(esc(table.concat(names, '\n')))
        end
    end
    local fresh = (a.progressive and S.progressive or 0) + (a.inis and S.inis or 0) + (a.code and S.code or (a.summaries and S.summaries or 0)) + 200000
    local total = fresh + (a.roll and (S.rollNew + S.rollOld) or 0)
    ImGui.TextDisabled(esc(string.format('About %s in all (%s of it the older dumps and snapshots).', kb(total), kb(total - fresh))))
    if fresh > (tonumber(a.archiveAtMB) or 20) * 1048576 then
        ImGui.TextColored(0.96, 0.78, 0.35, 1, esc(string.format('The parts ticked are %s by themselves - over the archive size: untick the biggest (full code, the Progressive file) or raise it.', kb(fresh))))
    end
    ImGui.Separator()
    if ImGui.Button(core.withIcon('FA_ARCHIVE', 'Make the one dump') .. '##ad_make', 220, 34) then st.job = true; st.msg = 'Making the one dump...' end
    if st.last then
        ImGui.SameLine()
        if ImGui.SmallButton('Show it##ad_show') then core.showFile(st.last.path) end
        ImGui.SameLine()
        if ImGui.SmallButton('Open its folder##ad_openf') then core.openFolder(core.dumpDir()) end
    end
    if st.msg ~= '' then ImGui.TextColored(0.52, 0.86, 0.62, 1, esc(st.msg)) end
    ImGui.TextDisabled(esc('Then upload ' .. NAME .. ' from the dump folder.'))
end

return {
    id = 'aidump',
    label = 'One dump for the AI',
    group = 'Files',
    icon = 'FA_ARCHIVE',
    order = 5,
    version = '1.19',
    draw = draw,
    tick = tick,
}
