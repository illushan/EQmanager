--[[
  Captures - everything EQmanager can gather about the Lua tools you run, so
  they can be built into EQmanager. It works by itself: every Lua script that
  is running (EZInventory, Turbo, AdventureTime...) is captured once per
  session, a few seconds after EQmanager sees it start. "Capture it again"
  redoes one; Tools > Lua tools has "Capture everything about it" for one
  that is not running.

  For each tool, in <dump folder>\Lua captures\<tool>\:
    code\        a copy of every file in its folder (pictures and programs are
                 listed but not copied)
    settings\    its settings files (from its code, its profile, and any
                 config file or folder named after it)
    <tool> - capture.txt     what it is: running state, its commands, the
                 windows it opens, the messages it sends between toons (actors),
                 the events it listens for, the TLOs and plugins it uses, the
                 files it reads and writes, every file with its size
    <tool> - summary for the AI.txt     small enough to upload anywhere: the
                 capture, each code file's own notes at its top and the
                 functions it has, and its settings
    <tool> - everything (one file for the AI).txt    the capture plus every
                 code and settings file in one file
  Old backups, logs and shortcuts in a tool's folder are listed, not copied
  (AdventureTime's backups and logs made its first capture 11 MB).
  Favorite tools that are installed but not running are captured too, once.
  Each capture replaces the last one of that tool.
]]

local mq = require('mq')

local st = { done = {}, queue = {}, job = nil, nextLook = 0, seenAt = {}, msg = '', list = {} }

local BINARY = { png = 1, jpg = 1, jpeg = 1, tga = 1, dds = 1, bmp = 1, gif = 1, ico = 1, dll = 1, exe = 1, zip = 1, ['7z'] = 1, rar = 1, wav = 1, mp3 = 1, ogg = 1 }
local MAX_FILE = 3 * 1048576        -- bigger files are listed, not copied
local MAX_ONE = 12 * 1048576        -- the one-file version stops adding code past this
local PER_STEP = 20                 -- files copied per step, so the game never stalls

local function trim(s) return (tostring(s or ''):gsub('^%s+', ''):gsub('%s+$', '')) end
local function esc(s) return (tostring(s or ''):gsub('%%', '%%%%')) end

local libs = {}
local function lib(core, name)
    if libs[name] == nil then
        local f = loadfile(core.scriptDir .. '/lib/' .. name .. '.lua')
        local ok, m = false, nil
        if f then ok, m = pcall(f) end
        libs[name] = (ok and type(m) == 'table') and m or false
    end
    return libs[name] or nil
end

local function lfsLib()
    local ok, lfs = pcall(require, 'lfs')
    return (ok and type(lfs) == 'table' and lfs.attributes) and lfs or nil
end
local function size(path)
    local lfs = lfsLib()
    return lfs and lfs.attributes(path, 'size') or nil
end
local function ext(name) return (tostring(name):lower():match('%.([%w]+)$')) or '' end

-- backups, logs and shortcuts: listed, not copied
local function skipDir(n)
    local l = tostring(n):lower()
    return l == '.git' or l == 'logs' or l == 'log' or l == 'cache' or l == 'old' or l == 'archive'
        or l:find('^backup') ~= nil or l:find('backups?$') ~= nil
end
local function skipFile(n)
    local l = tostring(n):lower()
    local e = ext(l)
    return e == 'log' or e == 'bak' or e == 'lnk' or l:find('_log%.txt$') ~= nil or l:find('_lastphase%.txt$') ~= nil
end

-- every file under a folder: { rel, path, size }
local function walk(core, root, out, rel, depth)
    out = out or {}
    depth = depth or 0
    if depth > 8 or #out > 3000 then return out end
    for _, n in ipairs(core.listDir(root)) do
        local p = root .. '/' .. n
        local r = rel and (rel .. '/' .. n) or n
        if core.isDir(p) then
            if skipDir(n) then
                out[#out + 1] = { rel = r .. '/', path = p, size = 0, skip = '(a backup or log folder: not copied)' }
            else
                walk(core, p, out, r, depth + 1)
            end
        elseif skipFile(n) then
            out[#out + 1] = { rel = r, path = p, size = size(p) or 0, skip = '(a log, backup or shortcut: not copied)' }
        else
            out[#out + 1] = { rel = r, path = p, size = size(p) or 0 }
        end
    end
    return out
end

local function safeName(s) return (tostring(s):gsub('[\\/:%*%?"<>|]', '_')) end

-- the running script's own details, where MacroQuest has them
local function scriptInfo(name)
    local info = {}
    pcall(function()
        local s = mq.TLO.Lua.Script(name)
        for _, k in ipairs({ 'Name', 'Status', 'PID', 'StartTime', 'EndTime', 'Arguments', 'ReturnCount' }) do
            local ok, v = pcall(function() return s[k]() end)
            if ok and v ~= nil and tostring(v) ~= '' and tostring(v) ~= 'NULL' then info[#info + 1] = k .. ': ' .. tostring(v) end
        end
    end)
    return info
end

-- what the code says about itself
local function analyse(text, found)
    local function add(kind, v)
        v = trim(v)
        if v == '' then return end
        found[kind] = found[kind] or {}
        found[kind][v] = (found[kind][v] or 0) + 1
    end
    for v in text:gmatch('mq%.bind%(%s*[\'"]([^\'"]+)[\'"]') do add('Commands it adds (mq.bind)', v) end
    for v in text:gmatch('actors%.register%(%s*[\'"]([^\'"]+)[\'"]') do add('Its message boxes between toons (actors.register)', v) end
    for v in text:gmatch('mailbox%s*=%s*[\'"]([^\'"]+)[\'"]') do add('Message boxes it sends to (mailbox =)', v) end
    for v in text:gmatch('ImGui%.Begin%(%s*[\'"]([^\'"]+)[\'"]') do add('Windows it opens (ImGui.Begin)', v) end
    for v in text:gmatch('mq%.imgui%.init%(%s*[\'"]([^\'"]+)[\'"]') do add('Its drawing callbacks (mq.imgui.init)', v) end
    for n, pat in text:gmatch('mq%.event%(%s*[\'"]([^\'"]+)[\'"]%s*,%s*[\'"]([^\'"]+)[\'"]') do add('Chat events it listens for (mq.event)', n .. ' = ' .. pat) end
    for v in text:gmatch('mq%.TLO%.([%a_]+)') do add('TLOs it reads (mq.TLO.*)', v) end
    for v in text:gmatch('Plugin%(%s*[\'"]([^\'"]+)[\'"]') do add('Plugins it checks', v) end
    for v in text:gmatch('require%(%s*[\'"]([^\'"]+)[\'"]') do add('Modules it loads (require)', v) end
    for v in text:gmatch('configDir%s*%.%.%s*[\'"]([^\'"]+)[\'"]') do add('Files it uses in config (configDir ..)', v) end
    for v in text:gmatch('[\'"]([%w_%-%. ]+%.ini)[\'"]') do add('Ini files it names', v) end
    for v in text:gmatch('mq%.pickle%(%s*([^,%)]+)') do add('Files it saves with mq.pickle', v) end
    for v in text:gmatch('mq%.cmdf?%(%s*[\'"](/[%w_]+)') do add('Commands it sends (mq.cmd)', v) end
end

local function startJob(core, name, why)
    local key = tostring(name):lower()
    local top = key:match('^([^/]+)') or key
    local T, P = lib(core, 'toolinfo'), lib(core, 'toolprofiles')
    local tool = nil
    if T then
        for _, t in ipairs(T.list(core)) do if t.name:lower() == top then tool = t end end
    end
    if not tool then st.msg = 'Could not find ' .. name .. ' in the lua folder.'; return end
    local outDir = core.dumpDir() .. '/Lua captures/' .. safeName(tool.name)
    core.ensureDir(outDir)
    local job = { name = tool.name, script = name, tool = tool, outDir = outDir, why = why, files = {}, i = 1, copied = 0, skipped = {}, found = {}, texts = {} }
    -- its code
    if tool.kind == 'folder' then
        for _, f in ipairs(walk(core, tool.path)) do f.kind = 'code'; job.files[#job.files + 1] = f end
    else
        job.files[1] = { rel = tool.name .. '.lua', path = tool.path, size = size(tool.path) or 0, kind = 'code' }
    end
    -- its settings: from its code and profile, plus anything in config named after it
    local seen = {}
    local function addSetting(path, rel)
        if not path or seen[path:lower()] then return end
        seen[path:lower()] = true
        if core.isDir(path) then
            for _, f in ipairs(walk(core, path, nil, rel)) do f.kind = 'settings'; job.files[#job.files + 1] = f end
        elseif core.fileExists(path) then
            job.files[#job.files + 1] = { rel = rel or (path:match('([^/\\]+)$')), path = path, size = size(path) or 0, kind = 'settings' }
        end
    end
    if T then
        local ok, info = pcall(T.analyze, core, tool)
        if ok and info then
            job.commands = info.commands
            for _, x in ipairs(info.settings or {}) do addSetting(x.path) end
        end
    end
    local prof = P and P.find(tool.name)
    if prof then
        local d = (tool.kind == 'folder') and tool.path or core.luaDir
        for _, f in ipairs(prof.files or {}) do addSetting(P.expand(core, f.path, d)) end
    end
    for _, n in ipairs(core.listDir(core.configDir)) do
        if n:lower():find(top, 1, true) == 1 then addSetting(core.configDir .. '/' .. n, n) end
    end
    job.info = scriptInfo(name)
    job.running = core.scriptRunning(name)
    job.prof = prof
    st.job = job
    st.msg = 'Capturing ' .. tool.name .. ' (' .. #job.files .. ' files)...'
end

local function finish(core, job)
    local L = {}
    local function add(s) L[#L + 1] = s end
    add('EQmanager capture of ' .. job.name .. ' - ' .. os.date('%Y-%m-%d %H:%M:%S') .. ' - on ' .. core.me())
    add('Why: ' .. tostring(job.why))
    add('Where it lives: ' .. core.winPath(job.tool.path) .. '  (' .. job.tool.kind .. ')')
    add('Running here when captured: ' .. (job.running and 'yes' or 'no') .. '   (script name: ' .. tostring(job.script) .. ')')
    for _, l in ipairs(job.info or {}) do add('  ' .. l) end
    if job.prof then
        add('')
        add('What EQmanager already knows (lib/toolprofiles.lua): ' .. job.prof.what)
        add('How it runs: ' .. job.prof.runsText)
    end
    if job.commands and #job.commands > 0 then
        add('')
        add('== Its commands, read from its code ==')
        for _, c in ipairs(job.commands) do
            local words = (c.words and #c.words > 0) and ('   (' .. table.concat(c.words, ', ') .. ')') or ''
            add('  ' .. tostring(c.cmd or c.name or c) .. words)
        end
    end
    local kinds = {}
    for k in pairs(job.found) do kinds[#kinds + 1] = k end
    table.sort(kinds)
    for _, k in ipairs(kinds) do
        add('')
        add('== ' .. k .. ' ==')
        local vals = {}
        for v, n in pairs(job.found[k]) do vals[#vals + 1] = { v = v, n = n } end
        table.sort(vals, function(a, b) if a.n ~= b.n then return a.n > b.n end return a.v < b.v end)
        for i, x in ipairs(vals) do
            if i > 150 then add('  ...'); break end
            add('  ' .. x.v .. (x.n > 1 and ('   (x' .. x.n .. ')') or ''))
        end
    end
    add('')
    add('== Every file ==')
    for _, f in ipairs(job.files) do
        add(string.format('  [%s] %s   %d bytes%s', f.kind, f.rel, f.size or 0, f.note and ('   ' .. f.note) or ''))
    end
    local summary = table.concat(L, '\r\n')
    core.writeFile(job.outDir .. '/' .. safeName(job.name) .. ' - capture.txt', summary .. '\r\n')
    -- where every copied file came from, so Home > Start here > Starting over can put the tool back
    local back = { tool = job.name, at = os.date('%Y-%m-%d %H:%M:%S'), files = {} }
    for _, f in ipairs(job.files) do
        if not f.skip and f.path and f.rel and not tostring(f.rel):match('/$') then back.files[#back.files + 1] = { kind = f.kind, rel = f.rel, path = f.path } end
    end
    -- written straight (no backup of it: every capture's list has the same name)
    if not pcall(mq.pickle, job.outDir .. '/restore list.lua', back) then pcall(core.saveTable, job.outDir .. '/restore list.lua', back, 'Lua captures') end
    -- one readable file: the capture, then every text file
    local parts, total = { summary, '' }, #summary
    for _, t in ipairs(job.texts) do
        if total > MAX_ONE then parts[#parts + 1] = '(stopped here: the rest is in the code and settings folders)'; break end
        parts[#parts + 1] = '=============================================================================='
        parts[#parts + 1] = '== [' .. t.kind .. '] ' .. t.rel
        parts[#parts + 1] = '=============================================================================='
        parts[#parts + 1] = t.text
        total = total + #t.text
    end
    core.writeFile(job.outDir .. '/' .. safeName(job.name) .. ' - everything (one file for the AI).txt', table.concat(parts, '\r\n'))
    -- the small one: each code file's own notes and its functions, and the settings (under about 600 KB)
    local S, sizeS = { summary, '', '== Each code file: its notes and its functions ==' }, #summary
    for _, t in ipairs(job.texts) do
        if sizeS > 600000 then S[#S + 1] = '(the rest is in the everything file)'; break end
        if t.kind == 'code' and ext(t.rel) == 'lua' then
            local head, fns, n = {}, {}, 0
            for line in (t.text .. '\n'):gmatch('([^\n]*)\n') do
                n = n + 1
                local l = line:gsub('\r', '')
                if #head < 60 and (n <= 80) and (l:match('^%s*%-%-') or (#head > 0 and l:match('^%s*$') and #head < 60)) then head[#head + 1] = l end
                local fn = l:match('^%s*local%s+function%s+([%w_.:]+)') or l:match('^%s*function%s+([%w_.:]+)')
                if fn then fns[#fns + 1] = fn end
            end
            S[#S + 1] = ''
            S[#S + 1] = string.format('---- %s   (%d lines, %d functions)', t.rel, n, #fns)
            for _, l in ipairs(head) do S[#S + 1] = l end
            if #fns > 0 then S[#S + 1] = 'functions: ' .. table.concat(fns, ', ') end
            sizeS = sizeS + 200 + #table.concat(head, '\n') + #table.concat(fns, ', ')
        end
    end
    S[#S + 1] = ''
    S[#S + 1] = '== Its settings files =='
    for _, t in ipairs(job.texts) do
        if t.kind == 'settings' and sizeS < 600000 and #t.text < 60000 then
            S[#S + 1] = '---- ' .. t.rel
            S[#S + 1] = t.text
            sizeS = sizeS + #t.text
        end
    end
    core.writeFile(job.outDir .. '/' .. safeName(job.name) .. ' - summary for the AI.txt', table.concat(S, '\r\n'))
    st.list[job.name:lower()] = { name = job.name, at = os.time(), files = #job.files, copied = job.copied, dir = job.outDir }
    st.msg = string.format('Captured %s: %d files copied to %s.', job.name, job.copied, core.winPath(job.outDir))
    core.log(st.msg)
end

local function step(core)
    local job = st.job
    if not job then return end
    local n = 0
    while job.i <= #job.files and n < PER_STEP do
        local f = job.files[job.i]
        job.i = job.i + 1
        n = n + 1
        local e = ext(f.rel)
        if f.skip then
            f.note = f.skip
        elseif BINARY[e] then
            f.note = '(not copied: a picture or program)'
        elseif (f.size or 0) > MAX_FILE then
            f.note = '(not copied: too big)'
        else
            local dest = job.outDir .. '/' .. f.kind .. '/' .. f.rel
            local d = dest:match('^(.*)/[^/]+$')
            if d then core.ensureDir(d) end
            local text = core.readFile(f.path)
            if text then
                core.writeFile(dest, text)
                job.copied = job.copied + 1
                job.texts[#job.texts + 1] = { kind = f.kind, rel = f.rel, text = text }
                if f.kind == 'code' and e == 'lua' then pcall(analyse, text, job.found) end
            end
        end
    end
    if job.i > #job.files then
        st.job = nil
        pcall(finish, core, job)
    end
end

local function tick(ctx)
    local core = ctx.core
    if core.shared.captureNow then
        st.queue[#st.queue + 1] = { name = core.shared.captureNow, why = 'asked for in Tools > Lua tools' }
        core.shared.captureNow = nil
    end
    if st.job then pcall(step, core); return end
    if #st.queue > 0 then
        local q = table.remove(st.queue, 1)
        local ok, err = pcall(startJob, core, q.name, q.why)
        if not ok then st.msg = 'Could not capture ' .. tostring(q.name) .. ': ' .. tostring(err) end
        return
    end
    local now = os.time()
    if now < st.nextLook or ctx.cfg.captureAuto == false then return end
    st.nextLook = now + 10
    if not st.favoritesQueued then
        st.favoritesQueued = true
        local T, P = lib(core, 'toolinfo'), lib(core, 'toolprofiles')
        if T and P then
            for _, t in ipairs(T.list(core)) do
                local prof = P.find(t.name)
                local top = t.name:lower()
                local dir = core.dumpDir() .. '/Lua captures/' .. safeName(t.name)
                if prof and not st.done[top] and not core.isDir(dir) then
                    st.done[top] = true
                    st.queue[#st.queue + 1] = { name = t.name, why = 'a favorite tool that was not captured yet (not running)' }
                end
            end
        end
    end
    -- every running script but EQmanager's own, once per session, after it has run a few seconds
    local running = core.runningScripts()
    for name in pairs(running) do
        local top = name:match('^([^/]+)') or name
        if top ~= 'eqmanager' and not st.done[top] then
            st.seenAt[top] = st.seenAt[top] or now
            if now - st.seenAt[top] >= 8 then
                st.done[top] = true
                st.queue[#st.queue + 1] = { name = name, why = 'it was running when EQmanager looked' }
            end
        end
    end
end

local function draw(ctx)
    local cfg, core = ctx.cfg, ctx.core
    ImGui.TextWrapped('Everything EQmanager can gather about the Lua tools you run - their code, settings, commands, windows and messages - so they can be built into EQmanager. Every running script is captured once per session, by itself.')
    local v = ImGui.Checkbox('Capture running scripts by themselves##cap_auto', cfg.captureAuto ~= false)
    if type(v) == 'boolean' and v ~= (cfg.captureAuto ~= false) then cfg.captureAuto = v; core.markDirty() end
    ImGui.SameLine()
    if ImGui.SmallButton(core.withIcon('FA_FOLDER_OPEN', 'Open the captures folder') .. '##cap_open') then
        core.ensureDir(core.dumpDir() .. '/Lua captures')
        core.openFolder(core.dumpDir() .. '/Lua captures')
    end
    if st.msg ~= '' then ImGui.TextColored(0.52, 0.86, 0.62, 1, esc(st.msg)) end
    if st.job then
        ImGui.TextColored(0.96, 0.78, 0.35, 1, esc(string.format('Capturing %s: %d of %d files...', st.job.name, st.job.i - 1, #st.job.files)))
    end
    ImGui.Separator()
    local running = core.runningScripts()
    local names = {}
    for name in pairs(running) do names[#names + 1] = name end
    table.sort(names)
    ImGui.TextColored(0.52, 0.86, 0.62, 1, esc(core.withIcon('FA_PLAY_CIRCLE', 'Running now')))
    for i, name in ipairs(names) do
        local top = name:match('^([^/]+)') or name
        local done = nil
        for k, c in pairs(st.list) do if k == top then done = c end end
        ImGui.PushID('cap' .. i)
        ImGui.Text(esc(name))
        ImGui.SameLine()
        if top == 'eqmanager' then
            ImGui.TextDisabled('(EQmanager itself)')
        else
            local P = lib(core, 'toolprofiles')
            local prof = P and P.find(top)
            if prof and prof.separate then
                ImGui.TextColored(0.96, 0.70, 0.36, 1, esc('  ' .. core.withIcon('FA_EXCLAMATION_TRIANGLE', 'better kept separate')))
                if ImGui.IsItemHovered() then ImGui.SetTooltip(esc(prof.separate)) end
                ImGui.SameLine()
            elseif prof and prof.buildIn then
                ImGui.TextColored(0.45, 0.86, 0.55, 1, esc('  ' .. core.withIcon('FA_CHECK_CIRCLE', 'good to build in')))
                if ImGui.IsItemHovered() then ImGui.SetTooltip(esc(prof.buildIn)) end
                ImGui.SameLine()
            elseif done and done.copied and done.copied > 150 then
                ImGui.TextColored(0.96, 0.70, 0.36, 1, '  big - probably better kept separate')
                ImGui.SameLine()
            end
            if done then
                ImGui.TextDisabled(esc(string.format('captured %s, %d files', os.date('%H:%M', done.at), done.copied)))
                ImGui.SameLine()
                if ImGui.SmallButton('Open') then core.openFolder(done.dir) end
                ImGui.SameLine()
            elseif st.done[top] then
                ImGui.TextDisabled('(waiting its turn)')
                ImGui.SameLine()
            end
            if ImGui.SmallButton('Capture it again') then st.queue[#st.queue + 1] = { name = name, why = 'Capture it again' } end
        end
        ImGui.PopID()
    end
    if #names == 0 then ImGui.TextDisabled('No Lua scripts running.') end
    ImGui.TextWrapped('Upload "<tool> - summary for the AI.txt" (small) or "<tool> - everything (one file for the AI).txt" (all of it) from the captures folder to work on building that tool into EQmanager.')
end

return {
    id = 'captures',
    label = 'Captures',
    group = 'Tools',
    icon = 'FA_CAMERA',
    order = 40,
    version = '1.8.2',
    draw = draw,
    tick = tick,
}
