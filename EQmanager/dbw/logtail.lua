-- logtail.lua : finds your EverQuest log file, makes sure logging is on, and reads new lines as the game writes them.
-- It also proves logging works by writing a harmless marker line and waiting to see it come back.
local L = {}
L.__index = L

local EMPTY = {}

local function join(a, b) return (a:gsub('[/\\]+$', '')) .. '/' .. b end

function L.new(env)
  local self = setmetatable({}, L)
  self.env = env                 -- { me, server, eqPath, mqLogs, cmd, clock, open = io.open }
  self.open_ = env.open or io.open
  self.state = 'searching'       -- searching | following | unverified | error
  self.msg = 'Looking for the log file...'
  self.path, self.fh, self.pos, self.buf = nil, nil, 0, ''
  self.nextSearch, self.nextEnable = 0, 0
  self.enableCount, self.markerSeq = 0, 0
  self.verified, self.marker, self.deadline = false, nil, 0
  self.char = nil
  self.skipPartial = false
  self.replayEnd = nil
  return self
end

-- every place the log could be, best guess first
function L:candidates(override)
  local env, out, seen = self.env, {}, {}
  local function add(p) if p and not seen[p] then seen[p] = true; out[#out + 1] = p end end
  if override and override ~= '' then add(override) end
  local me = env.me()
  local server = env.server() or ''
  if not me or me == '' then return out end
  local variants = { server, server:gsub(' ', '_'), (server:gsub(' ', '')) }
  local dirs = {}
  local eq = env.eqPath and env.eqPath() or nil
  if eq and eq ~= '' then dirs[#dirs + 1] = join(eq, 'Logs'); dirs[#dirs + 1] = join(eq, 'logs') end
  local mql = env.mqLogs and env.mqLogs() or nil
  if mql and mql ~= '' then dirs[#dirs + 1] = (mql:gsub('[/\\][^/\\]*$', '')) .. '/Logs' end   -- a Logs folder next to MacroQuest's own logs folder
  for _, d in ipairs(dirs) do
    for _, v in ipairs(variants) do
      if v ~= '' then add(join(d, 'eqlog_' .. me .. '_' .. v .. '.txt')) end
    end
  end
  return out
end

function L:exists(p)
  local f = self.open_(p, 'rb')
  if f then f:close(); return true end
  return false
end

function L:enableLogging(now)
  if now < self.nextEnable then return false end
  self.nextEnable = now + 20
  self.enableCount = self.enableCount + 1
  if self.env.cmd then self.env.cmd('/squelch /log on') end     -- "on" only, so it can never switch logging back off
  return true
end

function L:sendMarker(now)
  self.markerSeq = self.markerSeq + 1
  self.marker = 'dbw-check-' .. self.markerSeq
  self.deadline = now + 12
  if self.env.cmd then self.env.cmd('/echo ' .. self.marker) end
end

function L:close()
  if self.fh then pcall(function() self.fh:close() end) end
  self.fh, self.pos, self.buf = nil, 0, ''
end

function L:openPath(p, now)
  self:close()
  local fh = self.open_(p, 'rb')
  if not fh then return false end
  pcall(function() fh:setvbuf('no') end)   -- no read-ahead cache, so every read sees what the game has just written
  self.fh, self.path = fh, p
  self.pos = fh:seek('end') or 0
  self.state, self.verified = 'following', false
  self.msg = 'Reading ' .. p:match('[^/\\]+$')
  self:sendMarker(now)
  return true
end

-- called every step: finds the file, switches logging on if needed, confirms it is alive
function L:service(now, cfg)
  local me = self.env.me()
  if self.char ~= me then self.char = me; self:close(); self.state = 'searching'; self.nextSearch = 0; self.enableCount = 0 end
  if self.state == 'searching' or self.state == 'error' then
    if now >= self.nextSearch then
      self.nextSearch = now + 3
      local found
      if self.env.find then found = self.env.find(cfg.logPath)
      else for _, p in ipairs(self:candidates(cfg.logPath)) do if self:exists(p) then found = p; break end end end
      if found then self:openPath(found, now)
      else
        local first = self:candidates(cfg.logPath)[1]
        if cfg.autoLog and self.enableCount < 3 and self:enableLogging(now) then self.msg = 'Log file not found yet. Turned logging on (/log on), waiting... If it does not appear, type /dbw log <full path of your eqlog file>.'
        elseif cfg.autoLog and self.enableCount >= 3 then self.msg = 'Could not find the log file' .. (first and (' (looked for ' .. first .. ')') or '') .. '. Type /dbw log <full path of your eqlog file>.'
        elseif not cfg.autoLog then self.msg = 'Log file not found. Turn logging on with /log on, or type /dbw log <full path>.' end
      end
    end
  elseif self.state == 'following' and not self.verified and now > self.deadline then
    if cfg.autoLog and self.enableCount < 3 then
      self:enableLogging(now); self:sendMarker(now); self.msg = 'No sign of new log lines yet, sent /log on and checking again...'
    else
      self.state = 'unverified'; self.msg = 'Reading the log, but it is not updating. Is logging on? Try /log on.'
    end
  end
end

-- returns a list of new complete lines (may be empty)
function L:poll(maxBytes)
  local fh = self.fh
  if not fh then return EMPTY end
  local size = fh:seek('end') or 0
  if size < self.pos then                                               -- file was emptied or replaced: start over on a fresh handle
    self.pos, self.buf = 0, ''
    local again = self.open_(self.path, 'rb')
    if again then pcall(function() fh:close() end); pcall(function() again:setvbuf('no') end); self.fh, fh = again, again end
  end
  if size == self.pos then return EMPTY end
  fh:seek('set', self.pos)                                              -- seeking each time also clears end-of-file
  local want = math.min(maxBytes or 262144, size - self.pos)
  local chunk = fh:read(want)
  if not chunk or #chunk == 0 then return EMPTY end
  self.pos = self.pos + #chunk
  local data = self.buf .. chunk
  local lines, start = {}, 1
  if self.skipPartial then
    local nl = data:find('\n', 1, true)
    if not nl then self.buf = ''; return EMPTY end
    start, self.skipPartial = nl + 1, false
  end
  while true do
    local nl = data:find('\n', start, true)
    if not nl then break end
    local line = data:sub(start, nl - 1)
    if line:byte(-1) == 13 then line = line:sub(1, -2) end
    lines[#lines + 1] = line
    start = nl + 1
  end
  self.buf = data:sub(start)
  if #self.buf > 65536 then self.buf = '' end
  if #lines > 0 and not self.verified and self.state == 'following' then
    self.verified = true; self.msg = 'Reading ' .. (self.path or ''):match('[^/\\]+$')
  end
  if self.marker and not self.verified then
    for i = #lines, 1, -1 do
      if lines[i]:find(self.marker, 1, true) then self.verified = true; self.state = 'following'; self.msg = 'Reading ' .. (self.path or ''):match('[^/\\]+$'); break end
    end
  end
  if self.replayEnd and self.pos >= self.replayEnd then self.replayEnd = nil end
  return lines
end

-- read the last N megabytes again (to test patterns against real fights)
function L:startReplay(mb)
  if not self.fh then return false end
  local size = self.fh:seek('end') or 0
  self.replayEnd = size
  self.pos = math.max(0, size - math.floor(mb * 1048576))
  self.buf, self.skipPartial = '', self.pos > 0
  return true
end

function L:replaying() return self.replayEnd ~= nil end

-- how many bytes the game has written that we have not read yet (a measure of falling behind)
function L:behind()
  if not self.fh then return nil end
  local size = self.fh:seek('end')
  if not size then return nil end
  return math.max(0, size - self.pos)
end
function L:progress()
  return nil
end

return L

