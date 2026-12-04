-- ============================================================================
-- inifile.lua — copied verbatim into EQmanager (only this header was added).
-- Source: dpsparser's inifile.lua, copied 2026-12-01. It reads and edits E3 ini files line by line, keeping
-- every line's own text and line ending, so a file opened and saved with no
-- changes comes back byte for byte identical. It is the piece EQmanager uses
-- whenever it has to change an ini.
-- ============================================================================
-- inifile.lua : reads and edits an E3 ini (character ini, General Settings, GlobalIfs...) without disturbing anything you do not touch.
-- Every line keeps its own text and its own line ending (including E3's doubled carriage returns), so a file that is opened and saved
-- with no changes comes back byte for byte identical. Edits are made on the line objects; only edited lines are rewritten.
local I = {}

-- line kinds: section | entry | comment | blank | other      (a disabled entry is kind 'entry' with on = false)
local function classify(text)
  local sec = text:match('^%[(.-)%]%s*$')
  if sec then return { kind = 'section', name = sec, raw = text } end
  if text:match('^%s*$') then return { kind = 'blank', raw = text } end
  local k, v = text:match('^([^;#=%[][^=]*)=(.*)$')
  if k then return { kind = 'entry', on = true, key = k, value = v, raw = text } end
  k, v = text:match('^;([^%s;=#%[][^=]*)=(.*)$')              -- ;Key=Value  is a switched-off entry
  if k then return { kind = 'entry', on = false, key = k, value = v, raw = text } end
  if text:match('^[;#]') then return { kind = 'comment', raw = text } end
  return { kind = 'other', raw = text }
end

function I.parse(text)
  local doc = { lines = {}, bom = '' }
  if text:sub(1, 3) == '\239\187\191' then doc.bom = text:sub(1, 3); text = text:sub(4) end
  local pos, n = 1, #text
  while pos <= n do
    local nl = text:find('\n', pos, true)
    local body, term
    if nl then body = text:sub(pos, nl - 1); term = '\n'; pos = nl + 1 else body = text:sub(pos); term = ''; pos = n + 1 end
    local cr = body:match('(\r+)$')
    if cr then body = body:sub(1, #body - #cr); term = cr .. term end
    local ln = classify(body)
    ln.term = term
    doc.nextId = (doc.nextId or 0) + 1; ln.id = doc.nextId       -- a number that follows the line around, even when it moves
    doc.lines[#doc.lines + 1] = ln
  end
  -- the usual line ending in this file, for lines we add
  local eol = '\n'
  for _, ln in ipairs(doc.lines) do if ln.term ~= '' then eol = ln.term; break end end
  doc.eol = eol
  return doc
end

local function rebuild(ln)
  if ln.kind == 'entry' then ln.raw = (ln.on and '' or ';') .. ln.key .. '=' .. ln.value end
end

function I.serialize(doc)
  local out = { doc.bom }
  for _, ln in ipairs(doc.lines) do out[#out + 1] = ln.raw; out[#out + 1] = ln.term end
  return table.concat(out)
end

-- sections: list of { name, first = header line index (0 for text before the first header), last = final line index }
function I.sections(doc)
  local out, cur = {}, { name = '', first = 0, last = 0 }
  for i, ln in ipairs(doc.lines) do
    if ln.kind == 'section' then
      cur.last = i - 1
      if cur.first > 0 or cur.last >= 1 then out[#out + 1] = cur end
      cur = { name = ln.name, first = i, last = i }
    end
  end
  cur.last = #doc.lines
  out[#out + 1] = cur
  return out
end

function I.entries(doc, sec)
  local out = {}
  for i = sec.first + 1, sec.last do local ln = doc.lines[i]; if ln and ln.kind == 'entry' then out[#out + 1] = i end end
  return out
end

function I.find(doc, name)
  for _, s in ipairs(I.sections(doc)) do if s.name:lower() == name:lower() then return s end end
end

-- undo -----------------------------------------------------------------------------------------
function I.snapshot(doc)
  doc.undo = doc.undo or {}
  local copy = {}
  for i, ln in ipairs(doc.lines) do local c = {}; for k, v in pairs(ln) do c[k] = v end; copy[i] = c end
  doc.undo[#doc.undo + 1] = copy
  if #doc.undo > 40 then table.remove(doc.undo, 1) end
  doc.dirty = true
end
function I.undo(doc)
  local s = doc.undo and table.remove(doc.undo)
  if not s then return false end
  doc.lines = s
  doc.dirty = #doc.undo > 0 or doc.dirtyBase
  return true
end

-- edits ------------------------------------------------------------------------------------------
function I.toggle(doc, i)
  local ln = doc.lines[i]; if not ln or ln.kind ~= 'entry' then return false end
  I.snapshot(doc); ln.on = not ln.on; rebuild(ln); return true
end
-- `now` (seconds) lets typing in one box count as a single undo step
function I.setValue(doc, i, value, now)
  local ln = doc.lines[i]; if not ln or ln.kind ~= 'entry' or ln.value == value then return false end
  if now and doc.lastEditId == ln.id and doc.lastEditAt and now - doc.lastEditAt < 3 then
    doc.dirty = true
  else
    I.snapshot(doc)
  end
  doc.lastEditId, doc.lastEditAt = ln.id, now
  ln.value = value; rebuild(ln); return true
end
function I.setKey(doc, i, key)
  local ln = doc.lines[i]; if not ln or ln.kind ~= 'entry' or ln.key == key or key == '' then return false end
  I.snapshot(doc); ln.key = key; rebuild(ln); return true
end

-- move line i to the position of line j (before it when moving up, after it when moving down); only the text moves, line endings stay in place
function I.moveTo(doc, i, j)
  if i == j or not doc.lines[i] or not doc.lines[j] then return false end
  I.snapshot(doc)
  local L = doc.lines
  local terms = {}
  local lo, hi = math.min(i, j), math.max(i, j)
  for k = lo, hi do terms[k] = L[k].term end
  local moved = table.remove(L, i)
  table.insert(L, j, moved)
  for k = lo, hi do L[k].term = terms[k] end
  return true
end

function I.insertAfter(doc, i, key, value, on)
  I.snapshot(doc)
  doc.nextId = (doc.nextId or 0) + 1
  local ln = { kind = 'entry', on = on ~= false, key = key, value = value, term = doc.eol, id = doc.nextId }
  rebuild(ln)
  -- the last line of a file may have no ending: give it one first
  local prev = doc.lines[i]
  if prev and prev.term == '' then prev.term = doc.eol; ln.term = '' end
  table.insert(doc.lines, i + 1, ln)
  return i + 1
end

function I.delete(doc, i)
  if not doc.lines[i] then return false end
  I.snapshot(doc)
  local gone = table.remove(doc.lines, i)
  if gone.term == '' and doc.lines[i - 1] then doc.lines[i - 1].term = '' end
  return true
end

function I.indexOf(doc, id)
  for i, ln in ipairs(doc.lines) do if ln.id == id then return i end end
end

-- the spell, ability or item named by an E3 line:  "Burst of Fire/Gem|3/Ifs|Named"  ->  "Burst of Fire"
function I.abilityName(value)
  local name = value:match('^%s*([^/]+)')
  if not name then return nil end
  name = name:gsub('%s+$', ''):gsub(' Rk%. [IVX]+$', '')
  return name
end
function I.options(value)
  local o = {}
  for part in value:gmatch('/([^/]+)') do
    local k, v = part:match('^([^|]+)|?(.*)$')
    if k then o[k:lower()] = v end
  end
  return o
end

-- files ---------------------------------------------------------------------------------------------
function I.read(path, open)
  local f = (open or io.open)(path, 'rb')
  if not f then return nil end
  local s = f:read('*a'); f:close()
  return s
end

-- writes the file, after copying the old one beside it as  <name>.<stamp>.dps-backup  . Returns true or false, message
function I.write(path, text, stamp, open, altDir)
  open = open or io.open
  local old = I.read(path, open)
  local backup
  if old then
    stamp = stamp or os.date('%Y%m%d-%H%M%S')
    backup = path .. '.' .. stamp .. '.dps-backup'
    local b = open(backup, 'wb')
    if not b and altDir then                       -- the ini's own folder will not take a new file: keep the backup somewhere we can write
      backup = altDir:gsub('[/\\]+$', '') .. '/' .. (path:match('[^/\\]+$') or 'ini') .. '.' .. stamp .. '.dps-backup'
      b = open(backup, 'wb')
    end
    if not b then return false, 'could not write the backup next to the ini' end
    b:write(old); b:close()
    if I.read(backup, open) ~= old then return false, 'the backup did not match; nothing was changed' end
  end
  local f = open(path, 'wb'); if not f then return false, 'could not write ' .. path end
  f:write(text); f:close()
  if I.read(path, open) ~= text then return false, 'the saved file did not read back the same; restore from ' .. tostring(backup) end
  return true, backup
end

return I

