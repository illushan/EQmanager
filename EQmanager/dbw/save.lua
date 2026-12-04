-- save.lua : fight details as text files in  lua\dpsbotwatcher\Dumps\Fight details\
--   manual saves\               the fight detail's Save button: what it shows, kept until you delete them
--   autosaves (last 24 hours)\  every fight, written by itself when it ends; files older than 24 hours are deleted
-- named with the date and time and the fight, e.g.  2026-11-23 18-42-05  a moss snake.txt
local M = {}

M.FOLDER = 'fight details'

local function commas(n)
  local s = ('%d'):format(math.floor((n or 0) + 0.5))
  local out = s:reverse():gsub('(%d%d%d)', '%1,'):reverse()
  return (out:gsub('^,', ''):gsub('^%-,', '-'))
end
M.commas = commas
local function clock(sec) sec = math.floor(sec or 0); return ('%d:%02d'):format(math.floor(sec / 60), sec % 60) end
local function pad(s, n) s = tostring(s); if #s >= n then return s:sub(1, n) end return s .. (' '):rep(n - #s) end
local function rpad(s, n) s = tostring(s); if #s >= n then return s end return (' '):rep(n - #s) .. s end

M.MANUAL = 'manual saves'                -- the Save button: kept until you delete them
M.AUTO = 'autosaves (last 24 hours)'     -- every fight, saved by itself when it ends: older than 24 hours are deleted
M.KEEP = 24 * 3600

local function lfsLib() local ok, lfs = pcall(require, 'lfs'); if ok and type(lfs) == 'table' and lfs.attributes then return lfs end end

-- make a folder (and its parent) when missing. LuaFileSystem when MacroQuest has it, else the system's mkdir.
local function ensure(dir)
  local sep = package.config:sub(1, 1)
  local lfs = lfsLib()
  if lfs then
    if lfs.attributes(dir, 'mode') == 'directory' then return dir end
    local parent = dir:match('^(.*)[/\\][^/\\]+$')
    if parent and lfs.attributes(parent, 'mode') ~= 'directory' then pcall(lfs.mkdir, parent) end
    pcall(lfs.mkdir, dir)
    if lfs.attributes(dir, 'mode') == 'directory' then return dir end
  end
  -- no LuaFileSystem: try writing a file there first, and make the folder only when that fails
  local probe = io.open(dir .. sep .. '.dpsbotwatcher', 'w')
  if probe then probe:close(); os.remove(dir .. sep .. '.dpsbotwatcher'); return dir end
  if sep == '\\' then os.execute(('mkdir "%s" >nul 2>nul'):format(dir)) else os.execute(('mkdir -p "%s"'):format(dir)) end
  return dir
end

-- lua\dpsbotwatcher\Dumps\Fight details\<sub>
function M.folder(luaDir, sub)
  local sep = package.config:sub(1, 1)
  local base = (luaDir or '.'):gsub('[/\\]+$', '')
  local dir = base .. sep .. 'DPS and Bot watcher' .. sep .. 'Dumps' .. sep .. M.FOLDER
  if sub then dir = dir .. sep .. sub end
  return ensure(dir)
end

-- the time in a file name like "2026-11-23 18-42-05  a moss snake.txt"
local function nameTime(name)
  local y, mo, d, h, mi, se = tostring(name):match('^(%d%d%d%d)%-(%d%d)%-(%d%d) (%d%d)%-(%d%d)%-(%d%d)')
  if not y then return nil end
  return os.time({ year = tonumber(y), month = tonumber(mo), day = tonumber(d), hour = tonumber(h), min = tonumber(mi), sec = tonumber(se) })
end
M.nameTime = nameTime

-- delete the autosaves older than 24 hours (by the time in their name). Returns how many were deleted.
-- With LuaFileSystem the folder is listed; without it, the list of autosaves kept in "index.txt" there is used.
function M.prune(luaDir, now)
  now = now or os.time()
  local dir = M.folder(luaDir, M.AUTO)
  local sep = package.config:sub(1, 1)
  local n = 0
  local lfs = lfsLib()
  local names = {}
  if lfs and lfs.dir then
    pcall(function() for fn in lfs.dir(dir) do names[#names + 1] = fn end end)
  else
    local fh = io.open(dir .. sep .. 'index.txt', 'r')
    if fh then for l in fh:lines() do if l ~= '' then names[#names + 1] = l end end; fh:close() end
  end
  local keep = {}
  for _, fn in ipairs(names) do
    local t = fn:match('%.txt$') and nameTime(fn)
    if t and now - t > M.KEEP then
      if os.remove(dir .. sep .. fn) then n = n + 1 end
    elseif t then keep[#keep + 1] = fn end
  end
  if not (lfs and lfs.dir) then
    local fh = io.open(dir .. sep .. 'index.txt', 'w')
    if fh then fh:write(table.concat(keep, '\n'), '\n'); fh:close() end
  end
  return n
end

-- the text of the fight detail. sh = { rec, people, dur, group, perMob, live } (what the fight detail window shows)
function M.text(sh, now)
  local rec = sh.rec
  local out = {}
  local function add(s) out[#out + 1] = s end
  local f = sh.fight or rec
  local title = sh.label or f.name or (((f.mobCount or 0) > 1) and ('%d mobs'):format(f.mobCount)) or (f.lastMob and f.lastMob.name) or 'Fight'
  add(('Fight detail, saved %s'):format(os.date('%Y-%m-%d %H:%M:%S', now)))
  add(('%s: %s'):format((sh.which == 'bosses') and 'Bosses' or (sh.perMob and 'Mob' or 'Fight'), title))
  add(('%s %s long (%s to %s)%s'):format(sh.live and 'Still running,' or 'Ended,', clock(sh.dur), os.date('%H:%M:%S', rec.startT), os.date('%H:%M:%S', rec.endT or rec.startT),
    sh.perMob and '' or (((rec.mobCount or 0) > 1) and (', ' .. rec.mobCount .. ' mobs') or '')))
  add(('Group: %s damage, %s dps'):format(commas(sh.group), commas(sh.group / math.max(1, sh.dur))))
  add((sh.which == 'bosses') and 'Every boss of the fight.' or (sh.perMob and ('Only ' .. tostring(sh.label) .. '.') or 'Every mob of the fight until combat ended.'))
  local list = {}
  for _, r in ipairs(sh.people) do list[#list + 1] = r end
  table.sort(list, function(a, b) return a.total > b.total end)
  for _, r in ipairs(list) do
    add('')
    add(('%s%s   %s damage   %s dps   %d%% of group'):format(r.name, r.class and (' (' .. r.class .. ')') or '', commas(r.total), commas(r.dps),
      sh.group > 0 and math.floor(100 * r.total / sh.group + 0.5) or 0))
    add(('  %d hits, %d%% crits, biggest %s, active %s of %s'):format(r.hits, math.floor((r.critPct or 0) + 0.5), commas(r.max), clock(r.active), clock(sh.dur)))
    -- healing and casting (whole fight)
    local h = r.heal
    if h then
      local tl = {}
      for n, v in pairs(h.byTarget or {}) do tl[#tl + 1] = { n, v } end
      table.sort(tl, function(a, b) return a[2] > b[2] end)
      local tp = {}
      for k = 1, math.min(6, #tl) do tp[#tp + 1] = ('%s %s'):format(tl[k][1], commas(tl[k][2])) end
      add(('  Healed %s, %s hps, %d heal%s, biggest %s; on %s'):format(commas(h.total), commas(h.total / math.max(1, sh.fightDur or sh.dur)), h.count, h.count == 1 and '' or 's', commas(h.max), table.concat(tp, ', ')))
      local sp = {}
      for _, x in pairs(h.bySpell or {}) do sp[#sp + 1] = x end
      table.sort(sp, function(a, b) return a.total > b.total end)
      add('  ' .. pad('Heal', 34) .. rpad('Healed', 12) .. rpad('%', 6) .. rpad('Heals', 7) .. rpad('Avg', 10) .. rpad('Max', 10))
      for _, x in ipairs(sp) do
        add('  ' .. pad(x.name, 34) .. rpad(commas(x.total), 12) .. rpad((h.total > 0 and math.floor(100 * x.total / h.total + 0.5) or 0) .. '%', 6)
          .. rpad(x.count, 7) .. rpad(commas(x.total / math.max(1, x.count)), 10) .. rpad(commas(x.max), 10))
      end
    end
    if r.castText then
      add('  ' .. r.castText)
      for _, x in ipairs(r.cast and r.cast.spells or {}) do
        local tl = {}
        for k = 1, #x.times do tl[#tl + 1] = os.date('%H:%M:%S', x.times[k]) end
        add(('    %-32s interrupted %d, fizzled %d%s   at %s'):format(x.name, x.interrupts, x.fizzles,
          (x.interrupts > 0) and ('  (' .. (r.whyOf and r.whyOf(x.by) or '') .. ')') or '', table.concat(tl, ' ')))
      end
    end
    local abs = {}
    for _, a in pairs(r.ab or {}) do if a.total > 0 then abs[#abs + 1] = a end end
    table.sort(abs, function(a, b) return a.total > b.total end)
    if #abs > 0 then
      add('  ' .. pad('Ability', 34) .. rpad('Damage', 12) .. rpad('%', 6) .. rpad('Hits', 7) .. rpad('Avg', 10) .. rpad('Max', 10) .. rpad('Crit', 6))
      for _, a in ipairs(abs) do
        add('  ' .. pad(a.name, 34) .. rpad(commas(a.total), 12) .. rpad((r.total > 0 and math.floor(100 * a.total / r.total + 0.5) or 0) .. '%', 6)
          .. rpad(a.hits, 7) .. rpad(commas(a.total / math.max(1, a.hits)), 10) .. rpad(commas(a.max), 10)
          .. rpad((a.hits > 0 and math.floor(100 * a.crits / a.hits + 0.5) or 0) .. '%', 6))
      end
    end
  end
  -- the mobs' damage to you: all of them, then each mob with who it hit and with what
  local inc = sh.inc
  if inc then
    add('')
    add(('%s: %s damage, %s dps, %d hits, biggest %s'):format((sh.which == 'all') and 'Mob damage to you' or ((sh.which == 'bosses') and 'Boss damage to you' or (tostring(sh.label) .. "'s damage to you")),
      commas(inc.total), commas(inc.total / math.max(1, sh.dur)), inc.hits, commas(inc.max)))
    for _, m in ipairs(inc.mobs or {}) do
      add('')
      local act = math.max(1, (m.lastT or 0) - (m.firstT or 0) + 1)
      add(('  %s%s   %s damage   %s dps   %d hits   %d%% crits   biggest %s'):format(m.name, m.boss and '  [boss]' or '', commas(m.total), commas(m.total / act), m.hits,
        m.hits > 0 and math.floor(100 * m.crits / m.hits + 0.5) or 0, commas(m.max)))
      local hit = {}
      for _, v in pairs(m.byTarget or {}) do hit[#hit + 1] = v end
      table.sort(hit, function(a, b) return a.total > b.total end)
      for _, v in ipairs(hit) do add(('    hit %s for %s (%d hits, biggest %s)'):format(v.name, commas(v.total), v.hits, commas(v.max))) end
      local abs = {}
      for _, a in pairs(m.ab or {}) do abs[#abs + 1] = a end
      table.sort(abs, function(a, b) return a.total > b.total end)
      if #abs > 0 then
        add('    ' .. pad('Attack', 32) .. rpad('Damage', 12) .. rpad('%', 6) .. rpad('Hits', 7) .. rpad('Max', 10) .. rpad('Crit', 6))
        for _, a in ipairs(abs) do
          add('    ' .. pad(a.name, 32) .. rpad(commas(a.total), 12) .. rpad((m.total > 0 and math.floor(100 * a.total / m.total + 0.5) or 0) .. '%', 6)
            .. rpad(a.hits, 7) .. rpad(commas(a.max), 10) .. rpad((a.hits > 0 and math.floor(100 * a.crits / a.hits + 0.5) or 0) .. '%', 6))
        end
      end
    end
  end
  -- the ini check of the battle
  if sh.ini and #sh.ini > 0 then
    add('')
    add('Ini check (this battle):')
    local last
    for _, x in ipairs(sh.ini) do
      if x.toon ~= last then last = x.toon; add('  ' .. x.toon .. ((x.source == 'helper') and '' or '   (ini read from the Config folder)')) end
      add(('    [%s] %s'):format(x.severity, x.title))
      add('        ' .. x.why)
      if x.suggest then add('        Suggestion: ' .. x.suggest) end
      if x.line then add('        ' .. x.line) end
    end
  end
  -- problems: red text in the MQ windows, most frequent first
  if sh.problems and #sh.problems > 0 then
    local total = 0
    for _, p in ipairs(sh.problems) do total = total + p.count end
    add('')
    add(('Problems (red text in the MQ windows): %d'):format(total))
    for _, p in ipairs(sh.problems) do add(('  %5dx  %-12s %s'):format(p.count, p.toon, p.text)) end
  end
  add('')
  return table.concat(out, '\n'), title
end

-- write it. Returns the file's full path, or nil and why.
-- write it. sub: M.MANUAL (default) or M.AUTO; stamp: the time in the file name (default now). Returns the path, or nil and why.
function M.write(luaDir, sh, now, sub, stamp)
  now = now or os.time()
  sub = sub or M.MANUAL
  local dir = M.folder(luaDir, sub)
  local text, title = M.text(sh, now)
  local safeTitle = tostring(title):gsub('[\\/:%*%?"<>|]', ''):gsub('%s+', ' '):sub(1, 40)
  local sep = package.config:sub(1, 1)
  local base = ('%s  %s'):format(os.date('%Y-%m-%d %H-%M-%S', stamp or now), safeTitle)
  local path = dir .. sep .. base .. '.txt'
  local k = 2
  local function exists(p) local h = io.open(p, 'r'); if h then h:close(); return true end return false end
  while exists(path) and k < 50 do path = dir .. sep .. base .. ' (' .. k .. ').txt'; k = k + 1 end   -- never over another file
  local fh, err = io.open(path, 'w')
  if not fh then return nil, tostring(err) end
  fh:write(text)
  fh:close()
  if sub == M.AUTO and not (lfsLib() and lfsLib().dir) then          -- no folder listing: remember it in the index
    local ih = io.open(dir .. sep .. 'index.txt', 'a')
    if ih then ih:write(path:match('[^/\\]+$'), '\n'); ih:close() end
  end
  return path
end

return M
