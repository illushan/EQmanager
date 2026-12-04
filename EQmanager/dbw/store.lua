-- store.lua : the ONE running file:  lua\dpsbotwatcher\Dumps\Progressive dumps\Progressive file.txt
-- It holds every session so far AND the one being played, and it is rewritten every 5 minutes, on "Dump session", and when
-- the script stops: everything that was in it, plus everything since. A crash or link-dead loses at most 5 minutes.
-- It also keeps the latest copy of every file worth knowing (each toon's E3 ini, the E3 settings and global ifs, the MQ2Events
-- files, MacroQuest.ini, the EQ client's eqclient.ini, each toon's hotkeys/socials and UI files), each toon's latest dump, and
-- a dated list of what changed in any of them (lines added and removed, gear, AAs, spells, discs, gems).
-- Big texts are kept once, in the file's text between "######## KIND: key ########" markers; the DATA block at the end keeps
-- the numbers (so sessions add up exactly) and says which texts exist. Dumps\ itself only holds working files (the bot
-- watcher's parts, its report, each toon's dump), which are folded in and cleared when the script starts.
local St = {}

St.DUMPS = 'Dumps'
St.PROG = 'Progressive dumps'
St.PROGFILE = 'Progressive file.txt'
St.BEGIN, St.END = '--DBWDATA-BEGIN', '--DBWDATA-END'
St.KEEP_FULL = 3          -- sessions kept in full text (session report + bot watcher report); older ones live on in the totals

local SEP = package.config:sub(1, 1)
local function join(...) return table.concat({ ... }, SEP) end

-- ---- folders and files ------------------------------------------------------------------------------------------------------------
local function lfsLib() local ok, l = pcall(require, 'lfs'); if ok and type(l) == 'table' and l.dir then return l end end
local function isDir(p)
  local lfs = lfsLib()
  if lfs then return lfs.attributes(p, 'mode') == 'directory' end
  local f = io.open(join(p, '.dbwprobe'), 'w')
  if f then f:close(); os.remove(join(p, '.dbwprobe')); return true end
  return false
end
local function mkdir(p)
  if isDir(p) then return true end
  local lfs = lfsLib()
  if lfs then pcall(lfs.mkdir, p) end
  if not isDir(p) then
    if SEP == '\\' then os.execute(('mkdir "%s" >nul 2>nul'):format(p)) else os.execute(('mkdir -p "%s"'):format(p)) end
  end
  return isDir(p)
end
-- the files (not folders) in a folder
local function list(dir)
  local out = {}
  local lfs = lfsLib()
  if lfs then
    pcall(function()
      for fn in lfs.dir(dir) do
        if fn ~= '.' and fn ~= '..' and lfs.attributes(join(dir, fn), 'mode') == 'file' then out[#out + 1] = fn end
      end
    end)
  elseif io.popen then
    local cmd = (SEP == '\\') and ('dir /b /a-d "%s" 2>nul'):format(dir) or ('ls -p "%s" 2>/dev/null | grep -v /'):format(dir)
    local ok, h = pcall(io.popen, cmd)
    if ok and h then for l in h:lines() do l = l:gsub('\r$', ''); if l ~= '' then out[#out + 1] = l end end; h:close() end
  end
  table.sort(out)
  return out
end
St.list = list
local function readAll(p) local f = io.open(p, 'rb'); if not f then return nil end; local s = f:read('*a'); f:close(); return s end
local function writeAll(p, s)
  local tmp = p .. '.tmp'
  local f, err = io.open(tmp, 'wb')
  if not f then return nil, err end
  f:write(s); f:close()
  os.remove(p)
  local ok, e2 = os.rename(tmp, p)
  if not ok then return nil, e2 end
  return true
end

-- where everything goes (the working files, and the running file), and how the running file introduces itself
St.LAYOUT = { folder = 'DPS and Bot watcher', work = { 'Dumps' }, prog = { 'Dumps', 'Progressive dumps' }, progFile = 'Progressive file.txt',
  title = 'PROGRESSIVE FILE - DPS and Bot watcher', send = 'Upload this file to Claude: it has everything.' }
local unpack = table.unpack or unpack
function St.paths(luaDir)
  local L = St.LAYOUT
  local base = join((luaDir or '.'):gsub('[/\\]+$', ''), L.folder)
  local dumps = join(base, unpack(L.work))
  local prog = join(base, unpack(L.prog))
  return { base = base, dumps = dumps, prog = prog, progFile = join(prog, L.progFile), parts = join(dumps, 'parts'),
    fights = join(dumps, 'Fight details'), manual = join(dumps, 'Fight details', 'manual saves') }
end
function St.ensure(luaDir)
  local L = St.LAYOUT
  local p = St.paths(luaDir)
  mkdir(p.base)
  local cur = p.base
  for _, d in ipairs(L.work) do cur = join(cur, d); mkdir(cur) end
  cur = p.base
  for _, d in ipairs(L.prog) do cur = join(cur, d); mkdir(cur) end
  mkdir(p.parts)
  return p
end

-- ---- DATA blocks (a Lua table written as text, and read back) ------------------------------------------------------------------
local KEYWORDS = {}
for w in ('and break do else elseif end false for function goto if in local nil not or repeat return then true until while'):gmatch('%S+') do KEYWORDS[w] = true end
local function ser(v, out, depth)
  local t = type(v)
  if t == 'number' then
    if v ~= v or v == math.huge or v == -math.huge then out[#out + 1] = '0'
    elseif v == math.floor(v) then out[#out + 1] = ('%.0f'):format(v)
    else out[#out + 1] = ('%.4f'):format(v) end
  elseif t == 'string' then out[#out + 1] = ('%q'):format(v)
  elseif t == 'boolean' then out[#out + 1] = v and 'true' or 'false'
  elseif t == 'table' then
    if depth > 12 then out[#out + 1] = '{}'; return end
    out[#out + 1] = '{'
    local n = #v
    for i = 1, n do ser(v[i], out, depth + 1); out[#out + 1] = ',' end
    for k, x in pairs(v) do
      local arrayKey = type(k) == 'number' and k >= 1 and k <= n and k == math.floor(k)
      local okKey = type(k) == 'string' or type(k) == 'number'
      if not arrayKey and okKey and type(x) ~= 'function' and type(x) ~= 'userdata' then
        if type(k) == 'string' and k:match('^[%a_][%w_]*$') and not KEYWORDS[k] then out[#out + 1] = k .. '='
        else out[#out + 1] = '['; ser(k, out, depth + 1); out[#out + 1] = ']=' end
        ser(x, out, depth + 1); out[#out + 1] = ','
      end
    end
    out[#out + 1] = '}'
  else out[#out + 1] = 'nil' end
end
function St.serialize(v) local out = {}; ser(v, out, 0); return table.concat(out) end
function St.dataBlock(v) return '\n\n==== DATA for the script (do not edit) ====\n' .. St.BEGIN .. '\nreturn ' .. St.serialize(v) .. '\n' .. St.END .. '\n' end
-- the text before the DATA block, and the table in it (nil when there is none, or it does not load)
function St.split(text)
  if not text then return nil, nil end
  local a = text:find(St.BEGIN, 1, true)
  if not a then return text, nil end
  local b = text:find(St.END, a, true)
  local body = text:sub(a + #St.BEGIN, (b or (#text + 1)) - 1)
  local head = text:sub(1, a - 1):gsub('\n*==== DATA for the script %(do not edit%) ====\n*$', '')
  local fn
  if loadstring then fn = loadstring(body); if fn and setfenv then setfenv(fn, {}) end
  else fn = load(body, 'data', 't', {}) end
  if not fn then return head, nil end
  local ok, v = pcall(fn)
  if ok and type(v) == 'table' then return head, v end
  return head, nil
end

-- ---- adding sessions up -----------------------------------------------------------------------------------------------------------
-- numbers are added, except the ones below; lists are joined (capped); tables are merged key by key; text keeps the first value
local MAXK = { max = true, takenMax = true, last = true, lastT = true, written = true }
local MINK = { lowHP = true, lowMana = true, first = true, firstT = true }
local LISTCAP = 60
local function isList(t) return type(t) == 'table' and (#t > 0 or next(t) == nil) end
local function merge(dst, src)
  for k, v in pairs(src) do
    local d = dst[k]
    if type(v) == 'number' then
      if d == nil then dst[k] = v
      elseif type(d) == 'number' then
        if MAXK[k] then dst[k] = math.max(d, v) elseif MINK[k] then dst[k] = math.min(d, v) else dst[k] = d + v end
      end
    elseif type(v) == 'boolean' then dst[k] = (d == true) or v
    elseif type(v) == 'string' then if d == nil then dst[k] = v end
    elseif type(v) == 'table' then
      if type(d) ~= 'table' then
        dst[k] = {}
        d = dst[k]
      end
      if #v > 0 and (#d > 0 or next(d) == nil) then
        for _, x in ipairs(v) do if #d < LISTCAP then d[#d + 1] = x end end
      else
        merge(d, v)
      end
    end
  end
  return dst
end
St.merge = merge
-- a map that grew too big (lines not understood, problems): keep the most frequent
local function capMap(m, n, field)
  local l = {}
  for k, v in pairs(m) do l[#l + 1] = { k, v } end
  if #l <= n then return m end
  table.sort(l, function(a, b) return (a[2][field] or 0) > (b[2][field] or 0) end)
  local o = {}
  for i = 1, n do o[l[i][1]] = l[i][2] end
  return o
end

-- ---- a toon's dump (the claudedump format), read back to see what changed between dumps -----------------------------------------
function St.parseDump(text)
  local d = { name = text:match('Character:%s*(%S+)'), class = text:match('Class:%s*(.-)%s%s'), level = tonumber(text:match('Level:%s*(%d+)')),
    aa = tonumber(text:match('AA points spent:%s*(%d+)')), dumped = text:match('Dumped:%s*([^\r\n]+)'),
    gems = {}, spells = {}, discs = {}, aas = {}, items = {}, buffs = {}, worn = {}, skills = {} }
  local sec
  for l in (text .. '\n'):gmatch('([^\n]*)\n') do
    l = l:gsub('\r$', '')
    if l:match('^== ') then sec = l
    elseif l ~= '' and sec then
      if sec:find('MEMORIZED', 1, true) then local g, n = l:match('^Gem (%d+): (.+)$'); if g then d.gems[tonumber(g)] = n end
      elseif sec:find('SPELLBOOK', 1, true) then d.spells[l] = true
      elseif sec:find('DISCIPLINES', 1, true) then d.discs[l] = true
      elseif sec:find('ALT ABILITIES', 1, true) then local n, r = l:match('^(.-) | (%d+) |'); if n then d.aas[n] = tonumber(r) end
      elseif sec:find('ITEMS WITH EFFECTS', 1, true) then local n = l:match('^(.-) | '); if n then d.items[n] = true end
      elseif sec:find('CURRENT BUFFS', 1, true) then d.buffs[l] = true
      elseif sec:find('EQUIPPED', 1, true) then local sl, it = l:match('^(.-) | (.-) |'); if sl then d.worn[sl] = it end
      elseif sec:find('SKILLS', 1, true) then local n, v = l:match('^(.-) | (%d+) |'); if n then d.skills[n] = tonumber(v) end end
    end
  end
  return d
end
local function diffDump(old, new)
  local ch = {}
  local function sets(a, b, what)
    for k in pairs(b or {}) do if not (a or {})[k] then ch[#ch + 1] = '+ ' .. what .. ': ' .. k end end
    for k in pairs(a or {}) do if not (b or {})[k] then ch[#ch + 1] = '- ' .. what .. ': ' .. k end end
  end
  if old.level ~= new.level and new.level then ch[#ch + 1] = ('level %s -> %s'):format(tostring(old.level), tostring(new.level)) end
  if old.aa ~= new.aa and new.aa then ch[#ch + 1] = ('AA points spent %s -> %s'):format(tostring(old.aa), tostring(new.aa)) end
  sets(old.items, new.items, 'item')
  sets(old.discs, new.discs, 'disc')
  sets(old.spells, new.spells, 'spell')
  for n, r in pairs(new.aas or {}) do
    local o = (old.aas or {})[n]
    if not o then ch[#ch + 1] = ('+ AA: %s (rank %d)'):format(n, r) elseif o ~= r then ch[#ch + 1] = ('~ AA: %s rank %d -> %d'):format(n, o, r) end
  end
  for g, n in pairs(new.gems or {}) do if (old.gems or {})[g] ~= n then ch[#ch + 1] = ('~ gem %d: %s -> %s'):format(g, tostring((old.gems or {})[g]), n) end end
  for sl, it in pairs(new.worn or {}) do
    local o = (old.worn or {})[sl]
    if next(old.worn or {}) and o ~= it then ch[#ch + 1] = ('~ equipped %s: %s -> %s'):format(sl, tostring(o or 'nothing'), it) end
  end
  for n, v in pairs(new.skills or {}) do
    local o = (old.skills or {})[n]
    if o and v > o then ch[#ch + 1] = ('~ skill %s: %d -> %d'):format(n, o, v) end
  end
  table.sort(ch)
  return ch
end


-- ---- small helpers ---------------------------------------------------------------------------------------------------------------
local function commas(n)
  local s = ('%d'):format(math.floor((n or 0) + 0.5))
  local out = s:reverse():gsub('(%d%d%d)', '%1,'):reverse()
  return (out:gsub('^,', ''):gsub('^%-,', '-'))
end
local function clock(sec)
  sec = math.floor(sec or 0)
  if sec >= 3600 then return ('%d:%02d:%02d'):format(math.floor(sec / 3600), math.floor((sec % 3600) / 60), sec % 60) end
  return ('%d:%02d'):format(math.floor(sec / 60), sec % 60)
end
local function stamp(t) return t and os.date('%Y-%m-%d %H:%M', t) or '?' end
local function adler(s)
  local a, b = 1, 0
  for i = 1, #s do a = (a + s:byte(i)) % 65521; b = (b + a) % 65521 end
  return b * 65536 + a
end
St.adler = adler
local function deepcopy(v, depth)
  if type(v) ~= 'table' then return v end
  depth = depth or 0
  if depth > 14 then return {} end
  local o = {}
  for k, x in pairs(v) do o[k] = deepcopy(x, depth + 1) end
  return o
end

-- ---- text blocks: "######## KIND: key ########" ... "######## END KIND: key ########" --------------------------------------
local function bStart(kind, key) return ('######## %s: %s ########'):format(kind, key) end
local function bEnd(kind, key) return ('######## END %s: %s ########'):format(kind, key) end
function St.extractBlocks(text)
  local out = { SESSION = {}, BOTREPORT = {}, DUMP = {}, FILE = {}, SAVED = {} }
  if not text then return out end
  local data = text:find(St.BEGIN, 1, true)
  local pos = 1
  while true do
    local s0, e0, kind, key = text:find('\n######## (%u+): ([^\n]-) ########\r?\n', pos)
    if not s0 or (data and s0 > data) then break end
    local endMark = '\n' .. bEnd(kind, key)
    local s1 = text:find(endMark, e0, true)
    if not s1 then pos = e0; else
      if out[kind] then out[kind][key] = text:sub(e0 + 1, s1 - 1) end
      pos = s1 + #endMark
    end
  end
  return out
end

-- ---- the running file in memory ---------------------------------------------------------------------------------------------------
local function newP()
  return { v = 2, created = os.time(), archive = {}, sessions = {}, fights = {}, deaths = {}, burns = {}, open = {}, recent = {},
    dumpMeta = {}, changes = {}, fileMeta = {}, fileChanges = {}, saved = {} }
end
-- reads the running file (or starts a new one). P._t holds the big texts (not part of the DATA)
function St.load(paths)
  local text = readAll(paths.progFile)
  local _, P = St.split(text)
  local blocks = St.extractBlocks(text)
  P = P or newP()
  P._t = { sessions = blocks.SESSION, bots = blocks.BOTREPORT, dumps = blocks.DUMP, files = blocks.FILE, saved = blocks.SAVED }
  if (P.v or 1) < 2 then
    -- the first version kept the texts in the DATA: move them out
    P.archive = P.total or {}
    P.total = nil
    local ids = {}
    for _, r in ipairs(P.recent or {}) do
      if type(r) == 'table' then
        ids[#ids + 1] = r.id
        if r.text then P._t.sessions[r.id] = r.text end
        if r.bot then P._t.bots[r.id] = r.bot end
      end
    end
    P.recent = ids
    P.dumpMeta = {}
    for n, d in pairs(P.dumps or {}) do P._t.dumps[n] = d.text; P.dumpMeta[n] = { when = d.when, hash = d.text and adler(d.text) or 0 } end
    P.dumps = nil
    local saved = {}
    for _, x in ipairs(P.saved or {}) do saved[#saved + 1] = { name = x.name, when = os.time() }; P._t.saved[x.name] = x.text end
    P.saved = saved
    for _, x in ipairs(P.others or {}) do P._t.files['(old file) ' .. tostring(x.name)] = x.text end
    P.others = nil
    P.v = 2
  end
  for _, k in ipairs({ 'archive', 'sessions', 'fights', 'deaths', 'burns', 'open', 'recent', 'dumpMeta', 'changes', 'fileMeta', 'fileChanges', 'saved' }) do P[k] = P[k] or {} end
  return P
end

-- a toon's dump: kept when it changed, with what changed
function St.updateDump(P, text)
  local d = St.parseDump(text)
  if not d.name then return false end
  local h = adler(text)
  local meta = P.dumpMeta[d.name]
  if meta and meta.hash == h then return false end
  local old = P._t.dumps[d.name]
  if old then
    local ch = diffDump(St.parseDump(old), d)
    if #ch > 0 then P.changes[#P.changes + 1] = { when = os.time(), toon = d.name, lines = ch }; while #P.changes > 400 do table.remove(P.changes, 1) end end
  end
  P.dumpMeta[d.name] = { when = os.time(), hash = h }
  P._t.dumps[d.name] = text
  return true
end

-- a file worth keeping (inis, settings, event files, the EQ client's files): the latest copy, and what changed since the last one
local function lines(text)
  local t = {}
  for l in (text .. '\n'):gmatch('([^\n]*)\n') do l = l:gsub('\r$', ''); if l ~= '' then t[#t + 1] = l end end
  return t
end
local function lineDiff(old, new)
  local count = {}
  for _, l in ipairs(lines(old)) do count[l] = (count[l] or 0) + 1 end
  local added = {}
  for _, l in ipairs(lines(new)) do
    if (count[l] or 0) > 0 then count[l] = count[l] - 1 else added[#added + 1] = l end
  end
  local removed = {}
  for l, n in pairs(count) do for _ = 1, n do removed[#removed + 1] = l end end
  table.sort(removed)
  return added, removed
end
function St.scanFiles(P, files)
  local lfs = lfsLib()
  local changed = 0
  for _, f in ipairs(files) do
    local meta = P.fileMeta[f.key]
    local mtime, size
    if lfs then mtime, size = lfs.attributes(f.path, 'modification'), lfs.attributes(f.path, 'size') end
    local skip = meta and mtime and meta.mtime == mtime and meta.size == size and P._t.files[f.key]
    if not skip and (not size or size < 3000000) then
      local text = readAll(f.path)
      if text then
        -- never keep a password, should a settings file hold one
        text = text:gsub('([Pp][Aa][Ss][Ss][Ww][Oo][Rr][Dd][%w_]*%s*=)[^\r\n]*', '%1(hidden)')
        local h = adler(text)
        if not meta or meta.hash ~= h or not P._t.files[f.key] then
          local old = P._t.files[f.key]
          if old then
            local added, removed = lineDiff(old, text)
            local a2, r2 = {}, {}
            for i = 1, math.min(40, #added) do a2[i] = added[i] end
            for i = 1, math.min(40, #removed) do r2[i] = removed[i] end
            P.fileChanges[#P.fileChanges + 1] = { when = os.time(), key = f.key, nAdded = #added, nRemoved = #removed, added = a2, removed = r2 }
            while #P.fileChanges > 400 do table.remove(P.fileChanges, 1) end
          end
          P._t.files[f.key] = text
          changed = changed + 1
        end
        P.fileMeta[f.key] = { when = (meta and meta.hash == h) and meta.when or os.time(), hash = h, size = size or #text, mtime = mtime, path = f.path }
      end
    end
  end
  return changed
end

-- the files to keep. dirs: { config = MQ's config folder, eq = the EverQuest folder }; names: the toons
function St.configFiles(dirs, names)
  local out, seen = {}, {}
  local function add(key, path) if not seen[key] then seen[key] = true; out[#out + 1] = { key = key, path = path } end end
  local cfg = dirs.config
  if cfg then
    for _, fn in ipairs(list(join(cfg, 'e3 Bot Inis'))) do if fn:lower():match('%.ini$') then add('E3 bot ini: ' .. fn, join(cfg, 'e3 Bot Inis', fn)) end end
    for _, fn in ipairs(list(join(cfg, 'e3 Macro Inis'))) do if fn:lower():match('%.ini$') then add('E3 settings: ' .. fn, join(cfg, 'e3 Macro Inis', fn)) end end
    for _, fn in ipairs(list(cfg)) do
      local low = fn:lower()
      if low:match('^mq2events.*%.ini$') then add('MQ2Events: ' .. fn, join(cfg, fn))
      elseif low == 'macroquest.ini' then add('MacroQuest settings: ' .. fn, join(cfg, fn))
      elseif low == 'dpsbotwatcher.lua' then add('DPS and Bot watcher settings: ' .. fn, join(cfg, fn))
      elseif low:match('^mq2melee.*%.ini$') or low:match('^mq2nav.*%.ini$') or low:match('^mq2autoloot.*%.ini$') or low:match('^mq2dannet.*%.ini$') then add('MQ plugin settings: ' .. fn, join(cfg, fn)) end
    end
  end
  local eq = dirs.eq
  if eq then
    local want = {}
    for _, n in ipairs(names or {}) do want[n:lower()] = true end
    for _, fn in ipairs(list(eq)) do
      local low = fn:lower()
      if low == 'eqclient.ini' then add('EQ client: ' .. fn, join(eq, fn))
      elseif low:match('%.ini$') then
        local who = low:match('^ui_([%w]+)_') or low:match('^([%w]+)_')
        if who and want[who] then add('EQ client: ' .. fn, join(eq, fn)) end
      end
    end
  end
  table.sort(out, function(a, b) return a.key < b.key end)
  return out
end

-- the leftovers in Dumps when the script starts: earlier versions' session reports, the bot watcher's report, each toon's dump,
-- saved fight details. Returns the files to delete once the running file is written.
function St.ingestLeftovers(P, paths)
  local toDelete, bots = {}, {}
  for _, fn in ipairs(list(paths.dumps)) do
    local path = join(paths.dumps, fn)
    if fn:match('%.txt$') then
      local text = readAll(path)
      if text then
        local head, data = St.split(text)
        if data and data.id and data.toons then
          local finalized = false
          for _, s in ipairs(P.sessions) do if s.id == data.id then finalized = true end end
          local cur = P.open[data.id]
          if not finalized and (not cur or (data.written or 0) > (cur.written or 0)) then P.open[data.id] = data; P._t.sessions[data.id] = head end
        elseif fn:match('^Bot watcher report') then bots[#bots + 1] = text
        elseif fn:match(' dump%.txt$') then St.updateDump(P, text)
        else P._t.files['(left in Dumps) ' .. fn] = text:sub(1, 300000) end
      end
      toDelete[#toDelete + 1] = path
    elseif fn:match('%.tmp$') then toDelete[#toDelete + 1] = path end
  end
  -- the bot watcher's report belongs to the newest session not finished yet (or is kept by its own name)
  if #bots > 0 then
    local newest
    for id, d in pairs(P.open) do if not newest or ((d.session or {}).first or 0) > ((P.open[newest].session or {}).first or 0) then newest = id end end
    if newest then P._t.bots[newest] = bots[#bots] else P._t.files['(left in Dumps) Bot watcher report.txt'] = bots[#bots] end
  end
  for _, fn in ipairs(list(paths.manual)) do
    local path = join(paths.manual, fn)
    local text = readAll(path)
    if text then P.saved[#P.saved + 1] = { name = fn, when = os.time() }; P._t.saved[fn] = text end
    while #P.saved > 30 do local x = table.remove(P.saved, 1); P._t.saved[x.name] = nil end
    toDelete[#toDelete + 1] = path
  end
  for _, fn in ipairs(list(paths.parts)) do toDelete[#toDelete + 1] = join(paths.parts, fn) end
  return toDelete
end

-- every session not finished yet (cut off by a crash, or from an earlier run) is added to the totals
function St.finalize(P, env)
  local ids = {}
  for id in pairs(P.open) do ids[#ids + 1] = id end
  table.sort(ids, function(a, b) return ((P.open[a].session or {}).first or 0) < ((P.open[b].session or {}).first or 0) end)
  for _, id in ipairs(ids) do
    local d = P.open[id]
    local meta = {}
    for k, v in pairs(d.session or {}) do meta[k] = v end
    meta.id, meta.me, meta.version = d.id, d.me, d.version
    P.sessions[#P.sessions + 1] = meta
    merge(P.archive, { toons = d.toons or {}, mobs = d.mobs or {}, problems = d.problems or {}, ini = d.ini or {}, unparsedCombat = d.unparsedCombat or {},
      unparsedOther = d.unparsedOther or {}, byType = d.byType or {} })
    local date = os.date('%Y-%m-%d', meta.first or os.time())
    for _, f in ipairs(d.fights or {}) do f.date = date; P.fights[#P.fights + 1] = f end
    for _, dd in ipairs(d.deaths or {}) do dd.date = date; P.deaths[#P.deaths + 1] = dd end
    for _, b in ipairs(d.burns or {}) do P.burns[#P.burns + 1] = b end
    if not P._t.sessions[id] and env and env.Session then
      local okS, S = pcall(env.Session.fromData, { me = function() return d.me end, version = d.version }, d)
      if okS then local ok2, txt = pcall(S.text, S); if ok2 then P._t.sessions[id] = txt end end
    end
    P.recent[#P.recent + 1] = id
    while #P.recent > St.KEEP_FULL do local old = table.remove(P.recent, 1); P._t.sessions[old] = nil; P._t.bots[old] = nil end
  end
  P.open = {}
  local a = P.archive
  if a.unparsedCombat then a.unparsedCombat = capMap(a.unparsedCombat, 600, 'n') end
  if a.unparsedOther then a.unparsedOther = capMap(a.unparsedOther, 600, 'n') end
  if a.problems then a.problems = capMap(a.problems, 300, 'n') end
  if a.ini then a.ini = capMap(a.ini, 300, 'n') end
  return #ids
end

-- ---- the file's text ----------------------------------------------------------------------------------------------------------------
-- cur (optional): the session being played: { id, data, text, bot }
function St.render(P, cur, env)
  local out = {}
  local function A(s) out[#out + 1] = s or '' end
  local function block(kind, key, text)
    if not text then return end
    A(bStart(kind, key)); A((text:gsub('\n+$', ''))); A(bEnd(kind, key))
  end
  local all = {}
  for _, s in ipairs(P.sessions) do all[#all + 1] = s end
  local cs = cur and cur.data and cur.data.session or nil
  if cs then local m = {}; for k, v in pairs(cs) do m[k] = v end; m.me, m.current = cur.data.me, true; all[#all + 1] = m end
  local combat, dmg, taken, deaths, fights = 0, 0, 0, 0, 0
  for _, s in ipairs(all) do combat = combat + (s.combat or 0); dmg = dmg + (s.group or 0); taken = taken + (s.taken or 0); deaths = deaths + (s.deaths or 0); fights = fights + (s.fights or 0) end
  A(('%s   written %s   (the one running file: rewritten every 5 minutes)'):format(St.LAYOUT.title, os.date('%Y-%m-%d %H:%M:%S')))
  A(('Every session so far%s: %d session(s), %s to %s. %d fights, %s in combat, %s damage (%s dps), %s taken, %d deaths.'):format(cur and ', with the one being played' or '',
    #all, all[1] and stamp(all[1].first) or '-', all[#all] and stamp(all[#all].last) or '-', fights, clock(combat), commas(dmg), commas(dmg / math.max(1, combat)), commas(taken), deaths))
  A(St.LAYOUT.send .. ' Sections: sessions, all sessions added up (each toon, each mob), every death and fight,')
  A('what changed in gear/AAs/spells and in the files, this session in full, the last sessions in full, each toon\'s dump, the files.')
  A('')
  A('== SESSIONS (oldest first)')
  for _, s in ipairs(all) do
    local z = {}
    for _, x in ipairs(s.zones or {}) do if x.zone and z[#z] ~= x.zone then z[#z + 1] = x.zone end end
    A(('%s to %s (%s)  %s: %d fights, %s in combat, %s dps, %s damage, %s taken, %d deaths, %d burns%s   %s'):format(stamp(s.first), os.date('%H:%M', s.last or s.first or 0),
      clock((s.last or 0) - (s.first or 0)), tostring(s.me), s.fights or 0, clock(s.combat), commas((s.group or 0) / math.max(1, s.combat or 0)), commas(s.group),
      commas(s.taken), s.deaths or 0, s.burns or 0, s.current and '   (BEING PLAYED NOW)' or '', table.concat(z, ', ')))
  end
  -- all sessions added up, this one included
  if env and env.Session then
    local tot = deepcopy(P.archive)
    if cur and cur.data then
      merge(tot, { toons = deepcopy(cur.data.toons or {}), mobs = deepcopy(cur.data.mobs or {}), problems = deepcopy(cur.data.problems or {}), ini = deepcopy(cur.data.ini or {}),
        unparsedCombat = deepcopy(cur.data.unparsedCombat or {}), unparsedOther = deepcopy(cur.data.unparsedOther or {}), byType = deepcopy(cur.data.byType or {}) })
    end
    local fl = {}
    for _, f in ipairs(P.fights) do fl[#fl + 1] = f end
    for _, f in ipairs((cur and cur.data and cur.data.fights) or {}) do fl[#fl + 1] = f end
    local me = (cur and cur.data and cur.data.me) or (all[#all] and all[#all].me) or 'You'
    local okS, S = pcall(env.Session.fromData, { me = function() return me end, version = env.version },
      { toons = tot.toons or {}, mobs = tot.mobs or {}, fights = fl, deaths = {}, burns = {}, problems = tot.problems or {}, ini = tot.ini or {},
        unparsedCombat = tot.unparsedCombat or {}, unparsedOther = tot.unparsedOther or {}, byType = tot.byType or {} })
    local ok, text = false, 'no data'
    if okS then ok, text = pcall(S.text, S, { only = { toons = true, mobs = true, problems = true, coverage = true } }) end
    A('')
    A('########## ALL SESSIONS TOGETHER' .. (cur and ' (this one included, so far)' or '') .. ' ##########')
    A(ok and text or ('(could not add the sessions up: ' .. tostring(text) .. ')'))
  end
  local dl = {}
  for _, d in ipairs(P.deaths) do dl[#dl + 1] = d end
  for _, d in ipairs((cur and cur.data and cur.data.deaths) or {}) do d.date = d.date or os.date('%Y-%m-%d', d.t or os.time()); dl[#dl + 1] = d end
  A('')
  A(('== EVERY DEATH (%d, all sessions)'):format(#dl))
  for _, d in ipairs(dl) do
    A(('%s %s  %s died%s'):format(d.date or '', os.date('%H:%M:%S', d.t or 0), tostring(d.toon), d.killer and (', killed by ' .. d.killer) or ''))
    for _, l in ipairs(d.summary or {}) do A('   ' .. l) end
  end
  local fl2 = {}
  for _, f in ipairs(P.fights) do fl2[#fl2 + 1] = f end
  for _, f in ipairs((cur and cur.data and cur.data.fights) or {}) do f.date = f.date or os.date('%Y-%m-%d', f.startT or os.time()); fl2[#fl2 + 1] = f end
  A('')
  A(('== EVERY FIGHT (%d, all sessions, oldest first)'):format(#fl2))
  for _, f in ipairs(fl2) do
    A(('%s %s %6s  %-34s %3d mobs  group %8s dps  taken %10s%s%s%s   %s'):format(f.date or '', os.date('%H:%M:%S', f.startT or 0), clock(f.dur), tostring(f.name):sub(1, 34),
      f.mobs or 0, commas((f.group or 0) / math.max(1, f.dur or 1)), commas(f.taken), f.burn and '  BURN' or '',
      (f.bosses and #f.bosses > 0) and ('  boss: ' .. table.concat(f.bosses, ', ')) or '', (f.deaths and #f.deaths > 0) and ('  DIED: ' .. table.concat(f.deaths, ', ')) or '',
      table.concat(f.top or {}, ', ')))
  end
  A('')
  A(('== CHANGES IN GEAR, AAs, DISCS, SPELLS AND GEMS (from the toons\' dumps, %d)'):format(#P.changes))
  for _, c in ipairs(P.changes) do
    A(('%s  %s'):format(stamp(c.when), tostring(c.toon)))
    for _, l in ipairs(c.lines or {}) do A('   ' .. l) end
  end
  A('')
  A(('== CHANGES IN THE FILES (%d: lines added + and removed -, up to 40 of each)'):format(#P.fileChanges))
  for _, c in ipairs(P.fileChanges) do
    A(('%s  %s   (%d line(s) added, %d removed)'):format(stamp(c.when), tostring(c.key), c.nAdded or 0, c.nRemoved or 0))
    for _, l in ipairs(c.removed or {}) do A('   - ' .. l) end
    for _, l in ipairs(c.added or {}) do A('   + ' .. l) end
  end
  if cur then
    A('')
    A('== THE SESSION BEING PLAYED, IN FULL (session report, then the bot watcher report)')
    block('SESSION', cur.id, cur.text)
    block('BOTREPORT', cur.id, cur.bot)
  end
  A('')
  A(('== THE LAST %d FINISHED SESSION(S) IN FULL'):format(#P.recent))
  for i = #P.recent, 1, -1 do
    local id = P.recent[i]
    block('SESSION', id, P._t.sessions[id])
    block('BOTREPORT', id, P._t.bots[id])
  end
  St.navSection(P, cur, A)
  local names = {}
  for n in pairs(P._t.dumps) do names[#names + 1] = n end
  table.sort(names)
  A('')
  A(('== EACH TOON\'S LATEST DUMP (%d)'):format(#names))
  for _, n in ipairs(names) do block('DUMP', n, P._t.dumps[n]) end
  local keys = {}
  for k in pairs(P._t.files) do keys[#keys + 1] = k end
  table.sort(keys)
  A('')
  A(('== THE FILES (%d: the latest copy of each, as it was when it was last read)'):format(#keys))
  for _, k in ipairs(keys) do
    local m = P.fileMeta[k]
    if m then A(('(%s, %s bytes, read %s)'):format(tostring(m.path), commas(m.size), stamp(m.when))) end
    block('FILE', k, P._t.files[k])
  end
  if #P.saved > 0 then
    A('')
    A(('== SAVED FIGHT DETAILS (%d)'):format(#P.saved))
    for _, x in ipairs(P.saved) do block('SAVED', x.name, P._t.saved[x.name]) end
  end
  return table.concat(out, '\n')
end

-- MQ2Nav maps: the zones that have one (the .navmesh files), read now and then by the main script
function St.setNav(P, zones, folder)
  P.nav = { zones = zones or {}, folder = folder, when = os.time() }
end
local function navSection(P, cur, A)
  if not P.nav then return end
  local have = {}
  for _, z in ipairs(P.nav.zones or {}) do have[z:lower()] = true end
  local played, order = {}, {}
  local function seen(list) for _, z in ipairs(list or {}) do if z and z ~= '' and not played[z:lower()] then played[z:lower()] = true; order[#order + 1] = z end end end
  for _, s in ipairs(P.sessions) do seen(s.zoneShorts) end
  if cur and cur.data and cur.data.session then seen(cur.data.session.zoneShorts) end
  local missing = {}
  for _, z in ipairs(order) do if not have[z:lower()] then missing[#missing + 1] = z end end
  A('')
  A(('== MQ2NAV MAPS (%d zones have a map, read %s from %s)'):format(#(P.nav.zones or {}), stamp(P.nav.when), tostring(P.nav.folder)))
  A('Zones played with no map: ' .. ((#missing > 0) and table.concat(missing, ', ') or 'none'))
  A('Zones played: ' .. ((#order > 0) and table.concat(order, ', ') or '-'))
  A('Every zone with a map: ' .. table.concat(P.nav.zones or {}, ', '))
end
St.navSection = navSection

-- writes the running file: everything in P, and the session being played (as not finished yet)
function St.write(P, paths, cur, env)
  local okR, text = pcall(St.render, P, cur, env)
  if not okR then return nil, 'could not build the running file: ' .. tostring(text) end
  local D = {}
  for k, v in pairs(P) do if k ~= '_t' then D[k] = v end end
  if cur and cur.data then
    local open = {}
    for k, v in pairs(P.open) do open[k] = v end
    open[cur.id] = cur.data
    D.open = open
  end
  D.updated = os.time()
  local ok, err = writeAll(paths.progFile, text .. St.dataBlock(D))
  if not ok then return nil, err end
  return paths.progFile
end

-- when the script starts: the leftovers and any session cut short go into the running file; the leftovers are deleted only
-- once the file has been written and read back
function St.start(luaDir, env, dirs, names)
  local paths = St.ensure(luaDir)
  local P = St.load(paths)
  local toDelete = St.ingestLeftovers(P, paths)
  local n = St.finalize(P, env)
  local files = St.configFiles(dirs or {}, names or {})
  pcall(St.scanFiles, P, files)
  local okW, err = St.write(P, paths, nil, env)
  if not okW then return P, paths, false, 'could not write the running file: ' .. tostring(err) .. ' (the old files were kept)' end
  local _, back = St.split(readAll(paths.progFile))
  if not back or #(back.sessions or {}) ~= #P.sessions then return P, paths, false, 'the running file did not read back correctly: the old files were kept' end
  for _, f in ipairs(toDelete) do os.remove(f) end
  return P, paths, true, ('%d session(s) added, %d old file(s) folded in and cleared, %d file(s) kept'):format(n, #toDelete, #files)
end

-- every 5 minutes, on "Dump session" and on stop: the toons' dumps and the files, then the whole running file again
function St.update(P, paths, cur, env, dirs, names, files)
  for _, fn in ipairs(list(paths.dumps)) do
    if fn:match(' dump%.txt$') then local t = readAll(join(paths.dumps, fn)); if t then pcall(St.updateDump, P, t) end end
  end
  pcall(St.scanFiles, P, files or St.configFiles(dirs or {}, names or {}))
  return St.write(P, paths, cur, env)
end

return St
