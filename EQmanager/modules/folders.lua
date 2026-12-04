--[[
  Folders - your folders and files, from inside the game. Everything here
  only looks, except buttons that say they make, copy or move something
  (and those only touch EQmanager's own files).

    Dump folder  where EQmanager saves its scans, its report and folder maps.
                 Point it anywhere - a OneDrive folder, for example.
    Browse       look through any folder (buttons for the usual places) and
                 open it in Windows Explorer.
    Scan         go through a folder and everything in it: how much is there,
                 where the space goes, the newest and biggest files, look-alike
                 copies (file (1).ini, "- Copy", OneDrive conflict copies, old
                 backups) and files with the same name in several places.
                 "Write the folder map" saves all of it as one text file.
    Compare      two folders side by side: what is only in one of them, what
                 differs, and which copy is newer.

  Long jobs run a little at a time in the background, so the game keeps
  running smoothly; Stop ends one at any time.
]]

local MAX_LIST = 400          -- entries shown when browsing one folder
local MAX_ENTRIES = 150000    -- a scan stops after this many files and folders
local MAX_DEPTH = 40          -- and never goes deeper than this
local MAX_SHOWN = 60          -- lines shown per result list in the window
local MAX_INDEX = 150000      -- files remembered per folder when comparing (same as MAX_ENTRIES, so a cut-off is always flagged)
local MAX_MAP_LINES = 60000   -- lines in one folder map
local LIST_PER_FOLDER = 100   -- folders with more files than this are summed, not listed
local TIME_BUDGET = 0.012     -- seconds of work per background step
local MAX_LISTED = 30000      -- file names kept for the map, over all folders

local st = {
    ready = false,
    path = '', pathBox = '', listing = nil, listErr = '', listPending = false,
    places = {}, nextPlaces = 0,
    dumpBox = nil, dumpMsg = '', oldDump = nil, legacy = { scans = {}, report = false }, nextLegacy = 0,
    walk = nil, scanMsg = '', mapPending = false, mapMsg = '', mapPath = nil,
    cmp = nil, cmpMsg = '', cmpWritePending = false, cmpPath = nil,
    msg = '',
}

local function trim(s) return (tostring(s or ''):gsub('^%s+', ''):gsub('%s+$', '')) end
local function esc(s) return (tostring(s or ''):gsub('%%', '%%%%')) end

local function getLfs()
    local ok, lfs = pcall(require, 'lfs')
    if ok and type(lfs) == 'table' then return lfs end
    return nil
end

local function attrs(path)
    local lfs = getLfs()
    if not (lfs and lfs.attributes) then return nil end
    local ok, a = pcall(lfs.attributes, path)
    if ok and type(a) == 'table' then return a end
    return nil
end

local function isLink(path)
    local lfs = getLfs()
    if not (lfs and lfs.symlinkattributes) then return false end
    local ok, mode = pcall(lfs.symlinkattributes, path, 'mode')
    return ok and mode == 'link'
end

-- Paths are kept with forward slashes (Windows accepts them); shown with backslashes.
local function normPath(p)
    p = trim(p):gsub('^"(.*)"$', '%1')
    p = p:gsub('\\', '/')
    if p:match('^%a:$') then p = p .. '/' end
    if not p:match('^%a:/$') and p ~= '/' then p = p:gsub('/+$', '') end
    return p
end

local function join(a, b)
    a = tostring(a)
    if a:sub(-1) == '/' then return a .. b end
    return a .. '/' .. b
end

local function parent(p)
    p = normPath(p)
    if p:match('^%a:/$') or p == '/' or p == '' then return nil end
    local up = p:match('^(.*)/[^/]+$')
    if not up then return nil end
    if up:match('^%a:$') then return up .. '/' end
    if up == '' then return '/' end
    return up
end

local function fmtSize(n)
    n = math.floor(tonumber(n) or 0)
    if n < 1024 then return string.format('%d B', n) end
    if n < 1048576 then return string.format('%.1f KB', n / 1024) end
    if n < 1073741824 then return string.format('%.1f MB', n / 1048576) end
    return string.format('%.2f GB', n / 1073741824)
end

local function fmtTime(t)
    t = tonumber(t)
    if not t or t <= 0 then return '?' end
    return os.date('%Y-%m-%d %H:%M', math.floor(t))
end

local function fileName(rel) return tostring(rel):match('([^/]+)$') or tostring(rel) end
-- folder/file inside a scanned folder, shown the Windows way: folder\file
local function showRel(rel) return (tostring(rel):gsub('/', '\\')) end
local function plural(n, one, many) return string.format('%d %s', n, n == 1 and one or many) end
local function showList(list)
    local out = {}
    for i, x in ipairs(list) do out[i] = showRel(x) end
    return out
end

---------------------------------------------------------------------------
-- Places: the usual folders, shown as buttons (only the ones that exist)
---------------------------------------------------------------------------
local function computePlaces(cfg, core)
    local list, seen = {}, {}
    local function add(label, path)
        if type(path) ~= 'string' or trim(path) == '' then return end
        path = normPath(path)
        local key = path:lower()
        if seen[key] or not core.isDir(path) then return end
        seen[key] = true
        list[#list + 1] = { label = label, path = path }
    end
    local mqRoot = parent(core.luaDir)
    add('MacroQuest', mqRoot)
    add('lua', core.luaDir)
    add('config', core.configDir)
    add('E3 inis', trim(cfg.iniDir) ~= '' and cfg.iniDir or (core.configDir .. '/e3 Bot Inis'))
    if mqRoot then
        add('Macros', join(mqRoot, 'Macros'))
        add('MQ logs', join(mqRoot, 'Logs'))
    end
    local lfs = getLfs()
    if lfs and lfs.currentdir then
        local ok, eq = pcall(lfs.currentdir)
        if ok and type(eq) == 'string' then
            add('EQ client', eq)
            add('EQ logs', join(normPath(eq), 'Logs'))
        end
    end
    add('Dump folder', core.dumpDir())
    add('OneDrive', os.getenv('OneDrive') or os.getenv('OneDriveConsumer'))
    local home = os.getenv('USERPROFILE')
    if home then
        add('Documents', join(normPath(home), 'Documents'))
        add('Desktop', join(normPath(home), 'Desktop'))
        add('Downloads', join(normPath(home), 'Downloads'))
    end
    local mine = core.personal and core.personal.places
    if type(mine) == 'table' then
        for _, p in ipairs(mine) do
            if type(p) == 'table' then add(tostring(p.label or p.path), p.path) end
        end
    end
    return list
end

---------------------------------------------------------------------------
-- Browse: one folder's contents
---------------------------------------------------------------------------
local function listFolder(path)
    local lfs = getLfs()
    if not (lfs and lfs.dir) then return nil, 'This MacroQuest has no folder tools (lfs).' end
    local ok, iter, obj = pcall(lfs.dir, path)
    if not ok or not iter then return nil, 'That folder cannot be opened - check the path.' end
    local dirs, files, bytes = {}, {}, 0
    local okLoop, err = pcall(function()
        for name in iter, obj do
            if name ~= '.' and name ~= '..' then
                local a = attrs(join(path, name))
                if a and a.mode == 'directory' then
                    dirs[#dirs + 1] = { name = name }
                else
                    local size = a and tonumber(a.size) or 0
                    bytes = bytes + size
                    files[#files + 1] = { name = name, size = size, time = a and a.modification }
                end
            end
        end
    end)
    table.sort(dirs, function(a, b) return a.name:lower() < b.name:lower() end)
    table.sort(files, function(a, b) return a.name:lower() < b.name:lower() end)
    return { path = path, dirs = dirs, files = files, bytes = bytes }, (not okLoop) and tostring(err) or nil
end

---------------------------------------------------------------------------
-- Look-alike copies
---------------------------------------------------------------------------
local function patEsc(s) return (s:gsub('[%^%$%(%)%%%.%[%]%*%+%-%?]', '%%%0')) end
local COMPUTER = (os.getenv('COMPUTERNAME') or ''):lower()
local COMPUTER_PAT = (COMPUTER ~= '') and ('^(.-)%-' .. patEsc(COMPUTER) .. '$') or nil
local DOC_EXT = { ['.ini'] = true, ['.lua'] = true, ['.txt'] = true, ['.md'] = true, ['.zip'] = true, ['.7z'] = true,
    ['.docx'] = true, ['.xlsx'] = true, ['.cfg'] = true, ['.json'] = true, ['.mac'] = true, ['.inc'] = true, ['.csv'] = true }
local SAME_NAME_SKIP = { ['init.lua'] = true, ['readme.md'] = true, ['readme.txt'] = true, ['readme'] = true,
    ['license'] = true, ['license.txt'] = true, ['license.md'] = true, ['changelog.md'] = true,
    ['desktop.ini'] = true, ['thumbs.db'] = true, ['.gitignore'] = true, ['.ds_store'] = true }

-- Returns: kind, the original's name (lower case) or nil, and whether it is only a copy if the original is there.
local function copyKind(name)
    local low = name:lower()
    local base, ext = low:match('^(.+)(%.[^%.]+)$')
    if not base then base, ext = low, '' end
    if low:match('%.dps%-backup$') then return 'dpsparser backup' end
    if low:match('%.ezburns%.bak$') then return 'EZburns backup', (low:gsub('%.ezburns%.bak$', '')) end
    if ext == '.bak' or ext == '.old' or ext == '.orig' or ext == '.backup' then return 'backup', base end
    local b = base:match('^(.-) %(%d+%)$')
    if b and b ~= '' then return 'numbered copy', b .. ext end
    b = base:match('^(.-) %- copy$') or base:match('^(.-) %- copy %(%d+%)$')
    if b and b ~= '' then return 'Windows copy', b .. ext end
    if COMPUTER_PAT then
        b = base:match(COMPUTER_PAT)
        if b and b ~= '' then return 'OneDrive conflict copy', b .. ext end
    end
    b = base:match('^(.-)%-desktop%-%w+$') or base:match('^(.-)%-laptop%-%w+$')
    if b and b ~= '' then return 'OneDrive conflict copy', b .. ext end
    b = base:match('^(.-)[%-_ ]v%d+$')
    if b and b ~= '' then return 'version copy', b .. ext, true end
    for _, word in ipairs({ 'final', 'old', 'backup', 'copy', 'new', 'orig' }) do
        b = base:match('^(.-)[%-_ ]' .. word .. '$')
        if b and b ~= '' then return 'version copy', b .. ext, true end
    end
    if DOC_EXT[ext] and base:match('20%d%d[%-_]?%d%d[%-_]?%d%d') then return 'dated copy' end
    return nil
end

---------------------------------------------------------------------------
-- The background walker (used by Scan and Compare)
---------------------------------------------------------------------------
local function newWalk(root, wantIndex)
    return {
        root = root, stack = { { path = root, rel = '', depth = 0 } }, cur = nil,
        files = 0, dirs = 0, bytes = 0, skipped = 0, capped = false, done = false, finished = false, listed = 0,
        folders = {}, ext = {}, biggest = {}, newest = {}, copies = {}, names = {}, nameCount = 0,
        index = wantIndex and {} or nil, indexCount = 0, started = os.time(),
        markers = { game = {}, mq = {}, e3inis = {}, e3general = {} },
    }
end

local function keepTop(list, item, key, n)
    if #list < n or item[key] > list[#list][key] then
        list[#list + 1] = item
        table.sort(list, function(a, b) return a[key] > b[key] end)
        if #list > n then list[#list] = nil end
    end
end

local function addFile(w, c, name, a)
    local size = tonumber(a.size) or 0
    local t = tonumber(a.modification) or 0
    w.files = w.files + 1
    w.bytes = w.bytes + size
    local f = c.folder
    f.files = f.files + 1
    f.bytes = f.bytes + size
    c.names[name:lower()] = { name = name, size = size, time = t }
    if f.list then
        if w.listed >= MAX_LISTED then
            f.overBudget = true
        elseif #f.list <= LIST_PER_FOLDER then
            f.list[#f.list + 1] = { name = name, size = size, time = t }
            w.listed = w.listed + 1
        end
    end
    local rel = (c.rel == '') and name or (c.rel .. '/' .. name)
    local ext = name:lower():match('(%.[^%.]+)$') or '(none)'
    local e = w.ext[ext]
    if not e then e = { ext = ext, count = 0, bytes = 0 }; w.ext[ext] = e end
    e.count = e.count + 1
    e.bytes = e.bytes + size
    keepTop(w.biggest, { rel = rel, size = size, time = t }, 'size', 15)
    keepTop(w.newest, { rel = rel, size = size, time = t }, 'time', 15)
    local low = name:lower()
    if low == 'eqgame.exe' and #w.markers.game < 5 then w.markers.game[#w.markers.game + 1] = c.path end
    if low == 'macroquest.exe' and #w.markers.mq < 5 then w.markers.mq[#w.markers.mq + 1] = c.path end
    if DOC_EXT[ext] and not SAME_NAME_SKIP[low] then
        local places = w.names[low]
        if not places then
            if w.nameCount < 50000 then
                places = { name = name }
                w.names[low] = places
                w.nameCount = w.nameCount + 1
            end
        end
        if places then
            places.count = (places.count or 0) + 1
            if #places < 12 then places[#places + 1] = (c.rel == '') and '.' or c.rel end
        end
    end
    if w.index and w.indexCount < MAX_INDEX then
        w.index[rel:lower()] = { rel = rel, size = size, time = t }
        w.indexCount = w.indexCount + 1
    end
end

local function finishFolder(w, c)
    local f = c.folder
    if f.list then
        if #f.list > LIST_PER_FOLDER or f.overBudget then
            w.listed = w.listed - #f.list
            f.list = nil
        else
            table.sort(f.list, function(a, b) return a.name:lower() < b.name:lower() end)
        end
    end
    for low, info in pairs(c.names) do
        local kind, orig, needsOriginal = copyKind(info.name)
        if kind and #w.copies < 2000 then
            local o = orig and c.names[orig]
            if o or not needsOriginal then
                local rel = (c.rel == '') and info.name or (c.rel .. '/' .. info.name)
                local item = { rel = rel, kind = kind, time = info.time }
                if o then
                    item.original = o.name
                    item.newer = (info.time > o.time) and 'the copy' or ((info.time < o.time) and 'the original' or 'same time')
                end
                w.copies[#w.copies + 1] = item
            end
        end
    end
    if c.depth < MAX_DEPTH then
        table.sort(c.subdirs, function(a, b) return a.rel:lower() > b.rel:lower() end)
        for _, d in ipairs(c.subdirs) do w.stack[#w.stack + 1] = d end
    else
        w.skipped = w.skipped + #c.subdirs
    end
end

local function finishWalk(w)
    if w.finished then return end
    w.finished = true
    w.secs = os.time() - w.started
    -- totals with subfolders
    local byRel = {}
    for _, f in ipairs(w.folders) do
        byRel[f.rel] = f
        f.allFiles, f.allBytes = f.files, f.bytes
    end
    for _, f in ipairs(w.folders) do
        local rel = f.rel
        while rel ~= '' do
            rel = rel:match('^(.*)/[^/]+$') or ''
            local up = byRel[rel]
            if up then
                up.allFiles = up.allFiles + f.files
                up.allBytes = up.allBytes + f.bytes
            end
        end
    end
    table.sort(w.copies, function(a, b) return a.rel:lower() < b.rel:lower() end)
    w.sameName = {}
    for _, places in pairs(w.names) do
        if (places.count or #places) >= 2 then w.sameName[#w.sameName + 1] = places end
    end
    table.sort(w.sameName, function(a, b)
        local ca, cb = a.count or #a, b.count or #b
        if ca ~= cb then return ca > cb end
        return a.name:lower() < b.name:lower()
    end)
    w.extList = {}
    for _, e in pairs(w.ext) do w.extList[#w.extList + 1] = e end
    table.sort(w.extList, function(a, b) return a.bytes > b.bytes end)
    w.names = nil
end

local function closeCurrent(w)
    if w.cur and w.cur.obj then
        local o = w.cur.obj
        pcall(function() o:close() end)
    end
    w.cur = nil
end

local function walkStep(w)
    if w.done then return end
    local lfs = getLfs()
    if not (lfs and lfs.dir) then
        w.done, w.err = true, 'This MacroQuest has no folder tools (lfs).'
        finishWalk(w)
        return
    end
    local t0 = os.clock()
    while not w.done and (os.clock() - t0) < TIME_BUDGET do
        if not w.cur then
            local nxt = table.remove(w.stack)
            if not nxt then
                w.done = true
            else
                local folder = { rel = nxt.rel, depth = nxt.depth, files = 0, bytes = 0, list = {} }
                w.folders[#w.folders + 1] = folder
                w.dirs = w.dirs + 1
                local ok, iter, obj = pcall(lfs.dir, nxt.path)
                if ok and iter then
                    w.cur = { path = nxt.path, rel = nxt.rel, depth = nxt.depth, iter = iter, obj = obj,
                              folder = folder, subdirs = {}, names = {} }
                else
                    folder.unreadable = true
                    folder.list = nil
                    w.skipped = w.skipped + 1
                end
            end
        else
            local c = w.cur
            local okN, name = pcall(c.iter, c.obj)
            if not okN then
                name = nil
                c.folder.unreadable = true
                w.skipped = w.skipped + 1
            end
            if name == nil then
                finishFolder(w, c)
                w.cur = nil
            elseif name ~= '.' and name ~= '..' then
                local full = join(c.path, name)
                local a = attrs(full)
                local mode = a and a.mode
                if mode == 'directory' then
                    local dl = name:lower()
                    if dl == 'e3 bot inis' and #w.markers.e3inis < 5 then w.markers.e3inis[#w.markers.e3inis + 1] = full end
                    if dl == 'e3 macro inis' and #w.markers.e3general < 5 then w.markers.e3general[#w.markers.e3general + 1] = full end
                    if isLink(full) then
                        w.skipped = w.skipped + 1
                    else
                        c.subdirs[#c.subdirs + 1] = { path = full, rel = (c.rel == '') and name or (c.rel .. '/' .. name), depth = c.depth + 1 }
                    end
                elseif a then
                    addFile(w, c, name, a)
                end
                if w.files + w.dirs >= MAX_ENTRIES then
                    w.capped = true
                    finishFolder(w, c)
                    closeCurrent(w)
                    w.stack = {}
                    w.done = true
                end
            end
        end
    end
    if w.done then finishWalk(w) end
end

local function stopWalk(w)
    if not w or w.done then return end
    closeCurrent(w)
    w.stack = {}
    w.done = true
    w.stopped = true
    finishWalk(w)
end

---------------------------------------------------------------------------
-- Folder map and comparison files
---------------------------------------------------------------------------
local function safeName(path, core)
    local s = core.winPath(path):gsub('^%a:', ''):gsub('[\\/:%*%?"<>|]', '_'):gsub('^_+', ''):gsub('_+$', '')
    if s == '' then s = 'drive' end
    if #s > 120 then s = s:sub(-120) end
    return s
end

local function mapLines(w, core)
    local L = {}
    local cut = false
    local function add(s)
        if #L < MAX_MAP_LINES then L[#L + 1] = s else cut = true end
    end
    add('Folder map - ' .. core.winPath(w.root))
    add('Made by EQmanager ' .. tostring(core.version) .. ' on ' .. os.date('%Y-%m-%d %H:%M'))
    add(string.format('%d folders, %d files, %s', w.dirs, w.files, fmtSize(w.bytes)))
    if w.skipped > 0 then add(string.format('%d folders could not be read or were left out (links, too deep).', w.skipped)) end
    if w.capped then add(string.format('Stopped at %d files and folders - map a smaller folder for the rest.', MAX_ENTRIES)) end
    if w.stopped then add('Stopped by hand before the end.') end
    add('')
    add('== Folders and files ==')
    add('(each folder: files directly in it; "with subfolders" counts everything under it)')
    for _, f in ipairs(w.folders) do
        local pad = string.rep('  ', f.depth)
        local label = (f.rel == '') and core.winPath(w.root) or fileName(f.rel)
        local line = string.format('%s%s\\   %s, %s', pad, label, plural(f.files, 'file', 'files'), fmtSize(f.bytes))
        if f.allFiles and f.allFiles ~= f.files then
            line = line .. string.format('   (with subfolders: %s, %s)', plural(f.allFiles, 'file', 'files'), fmtSize(f.allBytes))
        end
        if f.unreadable then line = line .. '   (could not be read)' end
        add(line)
        if f.list then
            for _, x in ipairs(f.list) do
                add(string.format('%s    %s   %s   %s', pad, x.name, fmtSize(x.size), fmtTime(x.time)))
            end
        elseif f.files > 0 then
            if f.overBudget then
                add(pad .. '    (' .. f.files .. ' files - not listed, the map is long enough already)')
            else
                add(pad .. '    (' .. f.files .. ' files - too many to list one by one)')
            end
        end
    end
    add('')
    add('== Look-alike copies ==')
    if #w.copies == 0 then add('None found.') end
    for _, c in ipairs(w.copies) do
        local line = showRel(c.rel) .. '   - ' .. c.kind
        if c.original then line = line .. '; original: ' .. c.original .. ', newer: ' .. c.newer end
        add(line)
    end
    add('')
    add('== Same name in more than one place ==')
    if #(w.sameName or {}) == 0 then add('None found.') end
    for _, p in ipairs(w.sameName or {}) do
        local n = p.count or #p
        add(string.format('%s   (%d places): %s%s', p.name, n, table.concat(showList(p), ', '), n > #p and string.format(' and %d more', n - #p) or ''))
    end
    add('')
    add('== Biggest files ==')
    for _, b in ipairs(w.biggest) do add(string.format('%s   %s', fmtSize(b.size), showRel(b.rel))) end
    add('')
    add('== Newest files ==')
    for _, b in ipairs(w.newest) do add(string.format('%s   %s', fmtTime(b.time), showRel(b.rel))) end
    add('')
    add('== File types ==')
    for _, e in ipairs(w.extList or {}) do add(string.format('%s   %s, %s', e.ext, plural(e.count, 'file', 'files'), fmtSize(e.bytes))) end
    if cut then L[#L + 1] = '(map cut short at ' .. MAX_MAP_LINES .. ' lines)' end
    return L
end

local function writeLines(core, sub, fileName, lines)
    local dir = core.dumpDir() .. '/' .. sub
    local ok, err = core.ensureDir(dir)
    if not ok then return nil, err end
    local path = dir .. '/' .. fileName
    local okW, errW = core.writeFile(path, table.concat(lines, '\n') .. '\n')
    if not okW then return nil, errW end
    return path
end

---------------------------------------------------------------------------
-- Compare
---------------------------------------------------------------------------
local function sameContent(core, pa, pb)
    local a = core.readFile(pa, 600000)
    local b = core.readFile(pb, 600000)
    return a ~= nil and a == b
end

local function startDiff(c)
    c.onlyA, c.onlyB, c.diff, c.same, c.check = {}, {}, {}, 0, {}
    for rel, fa in pairs(c.wa.index) do
        local fb = c.wb.index[rel]
        if not fb then
            c.onlyA[#c.onlyA + 1] = fa
        elseif fa.size ~= fb.size then
            c.diff[#c.diff + 1] = { rel = fa.rel, why = 'size', newer = (fa.time >= fb.time) and 'A' or 'B', a = fa, b = fb }
        elseif math.abs(fa.time - fb.time) > 2 then
            c.check[#c.check + 1] = { rel = fa.rel, a = fa, b = fb }
        else
            c.same = c.same + 1
        end
    end
    for rel, fb in pairs(c.wb.index) do
        if not c.wa.index[rel] then c.onlyB[#c.onlyB + 1] = fb end
    end
    c.phase = 'content'
end

local function contentStep(core, c)
    local n = 0
    while #c.check > 0 and n < 25 do
        local x = table.remove(c.check)
        n = n + 1
        if x.a.size > 600000 then
            c.diff[#c.diff + 1] = { rel = x.rel, why = 'unchecked', newer = (x.a.time >= x.b.time) and 'A' or 'B', a = x.a, b = x.b }
        elseif sameContent(core, join(c.a, x.rel), join(c.b, x.rel)) then
            c.same = c.same + 1
        else
            c.diff[#c.diff + 1] = { rel = x.rel, why = 'content', newer = (x.a.time >= x.b.time) and 'A' or 'B', a = x.a, b = x.b }
        end
    end
    if #c.check == 0 then
        local byRel = function(p, q) return p.rel:lower() < q.rel:lower() end
        table.sort(c.onlyA, byRel)
        table.sort(c.onlyB, byRel)
        table.sort(c.diff, byRel)
        c.phase = 'done'
    end
end

local function compareLines(core, c)
    local L = {}
    L[#L + 1] = 'Folder comparison - made by EQmanager on ' .. os.date('%Y-%m-%d %H:%M')
    L[#L + 1] = 'A: ' .. core.winPath(c.a)
    L[#L + 1] = 'B: ' .. core.winPath(c.b)
    L[#L + 1] = string.format('Only in A: %d   Only in B: %d   Different: %d   Same: %d   (files in A or B: %d)', #c.onlyA, #c.onlyB, #c.diff, c.same,
        #c.onlyA + #c.onlyB + #c.diff + c.same)
    L[#L + 1] = 'Same size and time counts as the same without opening the files; same size with a new date is opened and compared (up to 600 KB).'
    if c.wa.capped or c.wb.capped then L[#L + 1] = 'One folder was too big to go through completely.' end
    L[#L + 1] = ''
    L[#L + 1] = '== Only in A =='
    for _, f in ipairs(c.onlyA) do L[#L + 1] = string.format('%s   %s   %s', showRel(f.rel), fmtSize(f.size), fmtTime(f.time)) end
    L[#L + 1] = ''
    L[#L + 1] = '== Only in B =='
    for _, f in ipairs(c.onlyB) do L[#L + 1] = string.format('%s   %s   %s', showRel(f.rel), fmtSize(f.size), fmtTime(f.time)) end
    L[#L + 1] = ''
    L[#L + 1] = '== Different (newer copy shown) =='
    for _, d in ipairs(c.diff) do
        local why = (d.why == 'size' and 'sizes differ') or (d.why == 'unchecked' and 'same size, new date, too big to open') or 'contents differ'
        L[#L + 1] = string.format('%s   newer in %s - %s   (A: %s %s, B: %s %s)', showRel(d.rel), d.newer, why,
            fmtSize(d.a.size), fmtTime(d.a.time), fmtSize(d.b.size), fmtTime(d.b.time))
    end
    return L
end

---------------------------------------------------------------------------
-- The dump folder: old EQmanager files, copying from an old dump folder
---------------------------------------------------------------------------
local function findLegacy(core)
    local scans, report = {}, false
    for _, f in ipairs(core.listDir(core.configDir)) do
        local who = f:match('^EQmanager_scan_(.+)%.lua$')
        if who then scans[#scans + 1] = { who = who, file = f } end
        if f == 'EQmanager-report.txt' then report = true end
    end
    return { scans = scans, report = report }
end

local function newerOrMissing(src, dst)
    local a, b = attrs(src), attrs(dst)
    if not b then return true end
    return a and (tonumber(a.modification) or 0) > (tonumber(b.modification) or 0)
end

local function moveLegacy(core)
    local dump = core.dumpDir()
    local moved = 0
    core.ensureDir(dump .. '/Scans')
    for _, s in ipairs(st.legacy.scans) do
        local src = core.configDir .. '/' .. s.file
        local dst = dump .. '/Scans/' .. s.who .. '.lua'
        if newerOrMissing(src, dst) then core.copyFile(src, dst) end
        if attrs(dst) then os.remove(src); moved = moved + 1 end
    end
    if st.legacy.report then
        local src = core.configDir .. '/EQmanager-report.txt'
        local dst = dump .. '/EQmanager-report.txt'
        core.ensureDir(dump)
        if newerOrMissing(src, dst) then core.copyFile(src, dst) end
        if attrs(dst) then os.remove(src); moved = moved + 1 end
    end
    st.nextLegacy = 0
    return moved
end

local function copyOldDump(core, old)
    local new = core.dumpDir()
    local copied = 0
    local function copyIn(sub)
        local from = (sub == '') and old or (old .. '/' .. sub)
        local to = (sub == '') and new or (new .. '/' .. sub)
        for _, f in ipairs(core.listDir(from)) do
            local src, dst = from .. '/' .. f, to .. '/' .. f
            local a = attrs(src)
            if a and a.mode == 'file' and newerOrMissing(src, dst) then
                core.ensureDir(to)
                if core.copyFile(src, dst) then copied = copied + 1 end
            end
        end
    end
    copyIn('')
    copyIn('Scans')
    copyIn('Folder maps')
    return copied
end

---------------------------------------------------------------------------
-- Background work
---------------------------------------------------------------------------
local function tick(ctx)
    local cfg, core = ctx.cfg, ctx.core
    local now = os.time()
    if now >= st.nextPlaces then
        st.nextPlaces = now + 15
        st.places = computePlaces(cfg, core)
    end
    if now >= st.nextLegacy then
        st.nextLegacy = now + 10
        st.legacy = findLegacy(core)
    end
    if st.listPending then
        st.listPending = false
        local listing, err = listFolder(st.path)
        st.listing = listing
        st.listErr = err or ''
    end
    if st.walk and not st.walk.done then
        walkStep(st.walk)
        if st.walk.done then
            local w = st.walk
            st.scanMsg = string.format('Done: %d folders, %d files, %s in %d s.', w.dirs, w.files, fmtSize(w.bytes), w.secs or 0)
        end
    end
    if st.mapPending and st.walk and st.walk.done then
        st.mapPending = false
        local path, err = writeLines(core, 'Folder maps', safeName(st.walk.root, core) .. '.txt', mapLines(st.walk, core))
        if path then
            st.mapPath = path
            st.mapMsg = 'Saved the folder map: ' .. core.winPath(path)
            core.log(st.mapMsg)
        else
            st.mapMsg = 'Could not save the folder map: ' .. tostring(err)
        end
    end
    local c = st.cmp
    if c and c.phase ~= 'done' and not c.stopped then
        if c.phase == 'a' then
            walkStep(c.wa)
            if c.wa.done then c.wb = newWalk(c.b, true); c.phase = 'b' end
        elseif c.phase == 'b' then
            walkStep(c.wb)
            if c.wb.done then startDiff(c) end
        elseif c.phase == 'content' then
            contentStep(core, c)
            if c.phase == 'done' then
                st.cmpMsg = string.format('Done: %d only in A, %d only in B, %d different, %d the same.', #c.onlyA, #c.onlyB, #c.diff, c.same)
            end
        end
    end
    if st.cmpWritePending and c and c.phase == 'done' then
        st.cmpWritePending = false
        local path, err = writeLines(core, 'Folder maps', 'Comparison.txt', compareLines(core, c))
        if path then
            st.cmpPath = path
            st.cmpMsg = 'Saved the comparison: ' .. core.winPath(path)
        else
            st.cmpMsg = 'Could not save the comparison: ' .. tostring(err)
        end
    end
end

---------------------------------------------------------------------------
-- Drawing
---------------------------------------------------------------------------
local function goTo(cfg, core, path)
    path = normPath(path)
    if path == '' then return end
    st.path = path
    st.pathBox = core.winPath(path)
    st.listing = nil
    st.listErr = ''
    st.listPending = true
    if type(cfg.folders) ~= 'table' then cfg.folders = {} end
    cfg.folders.last = path
    core.markDirty()
end

local function openHere(core, path)
    local ok, err = core.openFolder(path)
    if not ok then st.msg = tostring(err) end
end

local function rows(list, maxN, fn)
    for i, x in ipairs(list) do
        if i > maxN then
            ImGui.TextDisabled(esc(string.format('... and %d more - write the file to see them all.', #list - maxN)))
            break
        end
        ImGui.PushID('row' .. i)
        local ok, err = pcall(fn, x, i)
        if not ok then ImGui.TextColored(0.96, 0.46, 0.46, 1, esc(tostring(err))) end
        ImGui.PopID()
    end
end

local function drawDump(cfg, core)
    local dump = core.dumpDir()
    local usual = (trim(cfg.dumpDir) == '')
    ImGui.Text(esc('Dump folder: ' .. core.winPath(dump) .. (usual and '   (the usual one)' or '')))
    ImGui.TextDisabled('It holds: Scans\\ (one file per toon), EQmanager-report.txt and Folder maps\\.')
    ImGui.TextDisabled('Files > One dump for the AI has quick picks for it, copies what is there, and keeps just one dump in it.')
    if st.dumpBox == nil then st.dumpBox = core.winPath(dump) end
    local dw = core.dumpWarning()
    if dw then ImGui.TextColored(0.96, 0.78, 0.35, 1, esc(dw)) end
    ImGui.SetNextItemWidth(430)
    st.dumpBox = ImGui.InputText('##fd_dumpbox', st.dumpBox) or st.dumpBox
    if ImGui.Button('Use this folder##fd_dumpuse') then
        local old = dump
        local ok, err = core.setDumpDir(st.dumpBox)
        if ok then
            local new = core.dumpDir()
            st.dumpBox = core.winPath(new)
            st.dumpMsg = 'Dump folder set: ' .. core.winPath(new) .. '. Scans on every toon go there from now on.'
            if normPath(old):lower() ~= normPath(new):lower() and #core.listDir(old) > 0 then st.oldDump = old end
            st.nextPlaces = 0
        else
            st.dumpMsg = 'Could not use that folder: ' .. tostring(err)
        end
    end
    ImGui.SameLine()
    if ImGui.Button('Use the usual folder##fd_dumpusual') then
        st.dumpBox = core.winPath(core.defaultDumpDir)
        local old = dump
        local ok, err = core.setDumpDir('')
        if ok then
            st.dumpMsg = 'Back to the usual dump folder.'
            if normPath(old):lower() ~= normPath(core.dumpDir()):lower() and #core.listDir(old) > 0 then st.oldDump = old end
        else
            st.dumpMsg = 'Could not use the usual folder: ' .. tostring(err)
        end
    end
    ImGui.SameLine()
    if ImGui.Button('Put the Browse folder in the box##fd_dumpfrombrowse') then st.dumpBox = core.winPath(st.path) end
    ImGui.SameLine()
    if ImGui.Button('Open it##fd_dumpopen') then
        core.ensureDir(dump)
        openHere(core, dump)
    end
    if st.dumpMsg ~= '' then ImGui.TextColored(0.52, 0.86, 0.62, 1, esc(st.dumpMsg)) end
    if st.oldDump then
        ImGui.TextDisabled(esc('The old dump folder still has files: ' .. core.winPath(st.oldDump)))
        if ImGui.SmallButton('Copy them into the new dump folder##fd_copyold') then
            local n = copyOldDump(core, st.oldDump)
            st.dumpMsg = string.format('Copied %d files. The old folder is left as it was.', n)
            st.oldDump = nil
        end
        ImGui.SameLine()
        if ImGui.SmallButton('Leave them##fd_leaveold') then st.oldDump = nil end
    end
    local nLegacy = #st.legacy.scans + (st.legacy.report and 1 or 0)
    if nLegacy > 0 then
        ImGui.TextDisabled(esc(string.format('%d EQmanager files from version 1.1 are loose in the config folder.', nLegacy)))
        if ImGui.SmallButton('Move them into the dump folder##fd_movelegacy') then
            local n = moveLegacy(core)
            st.dumpMsg = string.format('Moved %d of EQmanager\'s own files into the dump folder.', n)
        end
    end
end

local function drawBrowse(cfg, core)
    if #st.places > 0 then
        for i, p in ipairs(st.places) do
            if i > 1 and (i - 1) % 6 ~= 0 then ImGui.SameLine() end
            if ImGui.SmallButton(p.label .. '##place' .. i) then goTo(cfg, core, p.path) end
            if ImGui.IsItemHovered() then ImGui.SetTooltip(esc(core.winPath(p.path))) end
        end
    end
    ImGui.SetNextItemWidth(400)
    local enterFlag = (ImGuiInputTextFlags and ImGuiInputTextFlags.EnterReturnsTrue) or 0
    local text, entered = ImGui.InputText('##fd_path', st.pathBox, enterFlag)
    if type(text) == 'string' then st.pathBox = text end
    ImGui.SameLine()
    if ImGui.Button('Go##fd_go') or entered == true then goTo(cfg, core, st.pathBox) end
    ImGui.SameLine()
    if ImGui.Button('Up##fd_up') then
        local up = parent(st.path)
        if up then goTo(cfg, core, up) end
    end
    ImGui.SameLine()
    if ImGui.Button('Open in Explorer##fd_open') then openHere(core, st.path) end
    if st.msg ~= '' then ImGui.TextColored(0.96, 0.78, 0.35, 1, esc(st.msg)) end
    if st.listErr ~= '' then ImGui.TextColored(0.96, 0.46, 0.46, 1, esc(st.listErr)) end
    local L = st.listing
    if not L then
        ImGui.TextDisabled('Reading the folder...')
        return
    end
    ImGui.TextDisabled(esc(string.format('%d folders, %d files (%s) in %s', #L.dirs, #L.files, fmtSize(L.bytes), core.winPath(L.path))))
    if ImGui.SmallButton('Scan this folder and everything in it##fd_scanthis') then
        st.walk = newWalk(st.path, false)
        st.scanMsg, st.mapMsg, st.mapPath = '', '', nil
    end
    ImGui.SameLine()
    if ImGui.SmallButton('Compare: make this A##fd_seta') then
        if type(cfg.folders) ~= 'table' then cfg.folders = {} end
        cfg.folders.cmpA = core.winPath(st.path); core.markDirty()
    end
    ImGui.SameLine()
    if ImGui.SmallButton('make this B##fd_setb') then
        if type(cfg.folders) ~= 'table' then cfg.folders = {} end
        cfg.folders.cmpB = core.winPath(st.path); core.markDirty()
    end
    ImGui.Separator()
    local shown = 0
    for i, d in ipairs(L.dirs) do
        if shown >= MAX_LIST then break end
        shown = shown + 1
        if ImGui.SmallButton(d.name .. '\\##dir' .. i) then
            goTo(cfg, core, join(L.path, d.name))
            return
        end
    end
    for i, f in ipairs(L.files) do
        if shown >= MAX_LIST then break end
        shown = shown + 1
        ImGui.PushID('file' .. i)
        local ok, err = pcall(function()
            if ImGui.SmallButton('Show') then
                local okS, errS = core.showFile(join(L.path, f.name))
                if not okS then st.msg = tostring(errS) end
            end
            if ImGui.IsItemHovered() then ImGui.SetTooltip('Opens Explorer with this file picked.') end
            ImGui.SameLine()
            ImGui.Text(esc(f.name))
            ImGui.SameLine()
            ImGui.TextDisabled(esc(fmtSize(f.size) .. '   ' .. fmtTime(f.time)))
        end)
        if not ok then ImGui.TextColored(0.96, 0.46, 0.46, 1, esc(tostring(err))) end
        ImGui.PopID()
    end
    if #L.dirs + #L.files > shown then
        ImGui.TextDisabled(esc(string.format('Showing %d of %d - scan the folder or open it in Explorer for the rest.', shown, #L.dirs + #L.files)))
    end
end

local function drawScan(cfg, core)
    local w = st.walk
    if not w then
        ImGui.TextWrapped('Pick a folder in Browse, then press "Scan this folder and everything in it". You get how much is there, where the space goes, the newest and biggest files, look-alike copies and files with the same name in several places.')
        return
    end
    ImGui.Text(esc('Folder: ' .. core.winPath(w.root)))
    if not w.done then
        ImGui.TextColored(0.96, 0.78, 0.35, 1, esc(string.format('Scanning... %d folders, %d files, %s so far', w.dirs, w.files, fmtSize(w.bytes))))
        ImGui.SameLine()
        if ImGui.SmallButton('Stop##fd_stopscan') then
            stopWalk(w)
            st.scanMsg = 'Stopped by hand - the results cover what was scanned so far.'
        end
        return
    end
    if st.scanMsg ~= '' then ImGui.TextColored(0.52, 0.86, 0.62, 1, esc(st.scanMsg)) end
    if w.skipped > 0 then ImGui.TextDisabled(esc(string.format('%d folders could not be read or were left out.', w.skipped))) end
    if w.capped then ImGui.TextDisabled(esc(string.format('Stopped at %d files and folders - scan a smaller folder for the rest.', MAX_ENTRIES))) end
    if ImGui.Button('Write the folder map##fd_writemap') then
        st.mapPending = true
        st.mapMsg = 'Writing...'
    end
    if ImGui.IsItemHovered() then ImGui.SetTooltip('Saves every folder, its files and the findings below as one text file in the dump folder, to read yourself or upload to an AI helper.') end
    if st.mapPath then
        ImGui.SameLine()
        if ImGui.SmallButton('Show it in Explorer##fd_showmap') then core.showFile(st.mapPath) end
    end
    if st.mapMsg ~= '' then ImGui.TextColored(0.52, 0.86, 0.62, 1, esc(st.mapMsg)) end

    -- special folders met on the way: offer them to Files > Locations
    local KINDS = { { 'game', 'your EQ game folder' }, { 'mq', 'your MacroQuest folder' },
                    { 'e3inis', 'your E3 character inis' }, { 'e3general', 'your E3 general settings' } }
    for _, kd in ipairs(KINDS) do
        for i, p in ipairs((w.markers and w.markers[kd[1]]) or {}) do
            local cur = core.path(kd[1])
            local same = cur and (cur:gsub('\\', '/'):lower() == p:gsub('\\', '/'):lower())
            if same then
                ImGui.TextDisabled(esc('Found ' .. kd[2] .. ': ' .. core.winPath(p) .. ' (already in use)'))
            else
                ImGui.Text(esc('Found ' .. kd[2] .. ': ' .. core.winPath(p)))
                ImGui.SameLine()
                if ImGui.SmallButton('Use it##mk_' .. kd[1] .. i) then
                    local ok, err = core.setPath(kd[1], p)
                    st.scanMsg = ok and ('Now using ' .. core.winPath(p) .. ' as ' .. kd[2] .. '.') or tostring(err)
                end
            end
        end
    end

    local flags = (ImGuiTreeNodeFlags and ImGuiTreeNodeFlags.DefaultOpen) or 0
    if ImGui.CollapsingHeader(string.format('Look-alike copies (%d)###fd_copies', #w.copies), flags) then
        if #w.copies == 0 then ImGui.TextDisabled('None found.') end
        rows(w.copies, MAX_SHOWN, function(c)
            local line = showRel(c.rel) .. '   - ' .. c.kind
            if c.original then line = line .. '; newer: ' .. c.newer end
            ImGui.Text(esc(line))
            if ImGui.IsItemHovered() and c.original then ImGui.SetTooltip(esc('The original is next to it: ' .. c.original)) end
        end)
        ImGui.TextDisabled('Nothing is deleted here. Keep the newest copy, record what you drop, then remove the rest yourself.')
    end
    if ImGui.CollapsingHeader(string.format('Same name in more than one place (%d)###fd_same', #(w.sameName or {}))) then
        if #(w.sameName or {}) == 0 then ImGui.TextDisabled('None found.') end
        rows(w.sameName or {}, MAX_SHOWN, function(p)
            ImGui.Text(esc(string.format('%s   - %d places', p.name, p.count or #p)))
            if ImGui.IsItemHovered() then ImGui.SetTooltip(esc(table.concat(showList(p), '\n'))) end
        end)
    end
    if ImGui.CollapsingHeader('Biggest files##fd_big') then
        rows(w.biggest, MAX_SHOWN, function(b) ImGui.Text(esc(string.format('%10s   %s', fmtSize(b.size), showRel(b.rel)))) end)
    end
    if ImGui.CollapsingHeader('Newest files##fd_new') then
        rows(w.newest, MAX_SHOWN, function(b) ImGui.Text(esc(string.format('%s   %s', fmtTime(b.time), showRel(b.rel)))) end)
    end
    if ImGui.CollapsingHeader('Where the space goes##fd_space') then
        local top = {}
        for _, f in ipairs(w.folders) do
            if f.depth == 1 then top[#top + 1] = f end
        end
        local rootF = w.folders[1]
        if rootF and rootF.files > 0 then
            top[#top + 1] = { rel = '(files directly in this folder)', depth = 1, files = rootF.files, bytes = rootF.bytes,
                allFiles = rootF.files, allBytes = rootF.bytes, loose = true }
        end
        table.sort(top, function(a, b) return (a.allBytes or 0) > (b.allBytes or 0) end)
        if #top == 0 then ImGui.TextDisabled('No subfolders.') end
        rows(top, MAX_SHOWN, function(f)
            ImGui.Text(esc(string.format('%10s   %s%s   (%s)', fmtSize(f.allBytes or f.bytes), f.loose and f.rel or fileName(f.rel),
                f.loose and '' or '\\', plural(f.allFiles or f.files, 'file', 'files'))))
        end)
        ImGui.TextDisabled(esc('Together: ' .. fmtSize(w.bytes) .. ' in ' .. plural(w.files, 'file', 'files') .. '.'))
    end
    if ImGui.CollapsingHeader('File types##fd_types') then
        rows(w.extList or {}, MAX_SHOWN, function(e)
            ImGui.Text(esc(string.format('%-10s %s   %s', e.ext, plural(e.count, 'file', 'files'), fmtSize(e.bytes))))
        end)
    end
end

local function drawCompare(cfg, core)
    if type(cfg.folders) ~= 'table' then cfg.folders = {} end
    local F = cfg.folders
    ImGui.TextWrapped('Pick two folders - say your MacroQuest config and a copy of it in OneDrive - and see what is only in one, what differs, and which copy is newer. Subfolders count too. Files with the same size but different dates are opened and compared, so only real differences show.')
    ImGui.SetNextItemWidth(400)
    F.cmpA = ImGui.InputText('A##fd_cmpa', F.cmpA or '') or F.cmpA
    ImGui.SetNextItemWidth(400)
    F.cmpB = ImGui.InputText('B##fd_cmpb', F.cmpB or '') or F.cmpB
    local c = st.cmp
    if c and c.phase ~= 'done' and not c.stopped then
        local w = (c.phase == 'a') and c.wa or c.wb
        local label = (c.phase == 'a') and 'A' or ((c.phase == 'b') and 'B' or 'files that look alike')
        ImGui.TextColored(0.96, 0.78, 0.35, 1, esc(string.format('Comparing... going through %s (%d files so far)', label, w and w.files or 0)))
        ImGui.SameLine()
        if ImGui.SmallButton('Stop##fd_stopcmp') then
            stopWalk(c.wa)
            if c.wb then stopWalk(c.wb) end
            c.stopped = true
            st.cmpMsg = 'Stopped by hand.'
        end
        return
    end
    if ImGui.Button('Compare##fd_compare') then
        local a, b = normPath(F.cmpA or ''), normPath(F.cmpB or '')
        if a == '' or b == '' then
            st.cmpMsg = 'Fill in both folders first (Browse has buttons for this).'
        elseif not core.isDir(a) or not core.isDir(b) then
            st.cmpMsg = 'One of those folders does not exist - check both paths.'
        elseif a:lower() == b:lower() then
            st.cmpMsg = 'A and B are the same folder.'
        else
            st.cmp = { a = a, b = b, wa = newWalk(a, true), phase = 'a' }
            st.cmpMsg, st.cmpPath = '', nil
            core.markDirty()
        end
    end
    if st.cmpMsg ~= '' then ImGui.TextColored(0.52, 0.86, 0.62, 1, esc(st.cmpMsg)) end
    if not (c and c.phase == 'done') then return end
    ImGui.SameLine()
    if ImGui.Button('Write the comparison##fd_writecmp') then st.cmpWritePending = true end
    if st.cmpPath then
        ImGui.SameLine()
        if ImGui.SmallButton('Show it in Explorer##fd_showcmp') then core.showFile(st.cmpPath) end
    end
    local function list(title, items, fn)
        if ImGui.CollapsingHeader(string.format('%s (%d)###fd_%s', title, #items, title)) then
            if #items == 0 then ImGui.TextDisabled('None.') end
            rows(items, MAX_SHOWN, fn)
        end
    end
    list('Only in A', c.onlyA, function(f) ImGui.Text(esc(string.format('%s   %s', showRel(f.rel), fmtSize(f.size)))) end)
    list('Only in B', c.onlyB, function(f) ImGui.Text(esc(string.format('%s   %s', showRel(f.rel), fmtSize(f.size)))) end)
    list('Different', c.diff, function(d)
        local why = (d.why == 'size' and '  (sizes differ)') or (d.why == 'unchecked' and '  (same size, new date - too big to open and compare)') or '  (contents differ)'
        ImGui.Text(esc(string.format('%s   newer in %s%s', showRel(d.rel), d.newer, why)))
        if ImGui.IsItemHovered() then
            ImGui.SetTooltip(esc(string.format('A: %s, %s\nB: %s, %s', fmtSize(d.a.size), fmtTime(d.a.time), fmtSize(d.b.size), fmtTime(d.b.time))))
        end
    end)
    ImGui.TextDisabled(esc(string.format('%d files are the same in both. Files with the same size and time count as the same without being opened.', c.same)))
    if c.wa.capped or (c.wb and c.wb.capped) then
        ImGui.TextColored(0.96, 0.78, 0.35, 1, 'One folder was too big to go through completely, so these lists are not complete.')
    end
end

local function draw(ctx)
    local cfg, core = ctx.cfg, ctx.core
    if not st.ready then
        st.ready = true
        if type(cfg.folders) ~= 'table' then cfg.folders = {} end
        local start = cfg.folders.last
        if type(start) ~= 'string' or not core.isDir(start) then start = parent(core.luaDir) or core.configDir end
        st.path = normPath(start)
        st.pathBox = core.winPath(st.path)
        st.listPending = true
        st.nextPlaces = 0
    end
    ImGui.TextWrapped('Your folders, from inside the game. It only looks, except buttons that say they make, copy or move something - and those only touch EQmanager\'s own files.')
    local open = (ImGuiTreeNodeFlags and ImGuiTreeNodeFlags.DefaultOpen) or 0
    if ImGui.CollapsingHeader('Dump folder - where EQmanager saves its files##fd_h_dump', open) then
        ImGui.PushID('fd_dump')
        local ok, err = pcall(drawDump, cfg, core)
        if not ok then ImGui.TextColored(0.96, 0.46, 0.46, 1, esc(tostring(err))) end
        ImGui.PopID()
    end
    if ImGui.CollapsingHeader('Browse##fd_h_browse', open) then
        ImGui.PushID('fd_browse')
        local ok, err = pcall(drawBrowse, cfg, core)
        if not ok then ImGui.TextColored(0.96, 0.46, 0.46, 1, esc(tostring(err))) end
        ImGui.PopID()
    end
    if ImGui.CollapsingHeader('Scan a folder and everything in it##fd_h_scan', open) then
        ImGui.PushID('fd_scan')
        local ok, err = pcall(drawScan, cfg, core)
        if not ok then ImGui.TextColored(0.96, 0.46, 0.46, 1, esc(tostring(err))) end
        ImGui.PopID()
    end
    if ImGui.CollapsingHeader('Compare two folders##fd_h_cmp') then
        ImGui.PushID('fd_cmp')
        local ok, err = pcall(drawCompare, cfg, core)
        if not ok then ImGui.TextColored(0.96, 0.46, 0.46, 1, esc(tostring(err))) end
        ImGui.PopID()
    end
end

local function onDisable()
    if st.walk then stopWalk(st.walk) end
    if st.cmp then
        stopWalk(st.cmp.wa)
        if st.cmp.wb then stopWalk(st.cmp.wb) end
        st.cmp.stopped = true
    end
end

return {
    id = 'folders',
    label = 'Folders',
    group = 'Files',
    order = 20,
    version = '1.3',
    draw = draw,
    tick = tick,
    onDisable = onDisable,
}
