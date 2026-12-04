-- where.lua : where DPS and Bot watcher keeps its files now that it lives inside EQmanager.
--   <EQmanager dump folder>\DPS and Bot watcher\Dumps\...                       working files, fight details
--   <EQmanager dump folder>\DPS and Bot watcher\Dumps\Progressive dumps\Progressive file.txt   the one file to upload
-- The dump folder is EQmanager's (Files > Folders; the usual one is <MacroQuest>\config\EQmanager dumps),
-- so updating EQmanager (replacing lua\EQmanager) never touches them.
-- The first time, everything from the old place (lua\dpsbotwatcher\Dumps) is copied over, so nothing is lost.
local W = {}
W.FOLDER = 'DPS and Bot watcher'

function W.base(mq)
  local f = loadfile(mq.configDir .. '/EQmanager.lua')
  local okS, saved = false, nil
  if f then okS, saved = pcall(f) end
  local d = (okS and type(saved) == 'table' and type(saved.dumpDir) == 'string') and saved.dumpDir or ''
  d = d:gsub('^%s+', ''):gsub('%s+$', ''):gsub('[/\\]+$', '')
  if d == '' then d = mq.configDir .. '/EQmanager dumps' end
  return d
end

function W.dir(mq) return W.base(mq) .. '/' .. W.FOLDER end

local function lfsLib()
  local ok, lfs = pcall(require, 'lfs')
  if ok and type(lfs) == 'table' and lfs.attributes then return lfs end
  return nil
end

local function mkdirs(lfs, path)
  local prefix, rest = '', path
  local drive, after = path:match('^(%a:)[/\\](.*)$')
  if drive then prefix, rest = drive .. '/', after elseif path:match('^[/\\]') then prefix, rest = '/', path:sub(2) end
  local cur = nil
  for part in rest:gmatch('[^/\\]+') do
    cur = cur and (cur .. '/' .. part) or (prefix .. part)
    if lfs.attributes(cur, 'mode') ~= 'directory' then pcall(lfs.mkdir, cur) end
  end
end

local function copyTree(lfs, from, to, n)
  mkdirs(lfs, to)
  for name in lfs.dir(from) do
    if name ~= '.' and name ~= '..' then
      local a, b = from .. '/' .. name, to .. '/' .. name
      local mode = lfs.attributes(a, 'mode')
      if mode == 'directory' then
        n = copyTree(lfs, a, b, n)
      elseif mode == 'file' and lfs.attributes(b, 'mode') ~= 'file' then
        local fi = io.open(a, 'rb')
        if fi then
          local data = fi:read('*a'); fi:close()
          local fo = io.open(b, 'wb')
          if fo then fo:write(data); fo:close(); n = n + 1 end
        end
      end
    end
  end
  return n
end

-- Make <dump folder>\DPS and Bot watcher\Dumps (and every folder above it) if missing.
function W.ensure(mq)
  local lfs = lfsLib()
  if lfs then pcall(mkdirs, lfs, W.dir(mq) .. '/Dumps') end
end

-- Copy the old dumps over once (only files the new place does not have yet). Returns how many.
function W.migrate(mq)
  local lfs = lfsLib()
  if not lfs then return 0 end
  local old = (mq.luaDir or '.') .. '/dpsbotwatcher/Dumps'
  if lfs.attributes(old, 'mode') ~= 'directory' then return 0 end
  local new = W.dir(mq) .. '/Dumps'
  if lfs.attributes(new .. '/.moved from dpsbotwatcher', 'mode') == 'file' then return 0 end
  local ok, n = pcall(copyTree, lfs, old, new, 0)
  local mark = io.open(new .. '/.moved from dpsbotwatcher', 'w')
  if mark then mark:write(os.date('%Y-%m-%d %H:%M:%S')); mark:close() end
  return ok and n or 0
end

return W
