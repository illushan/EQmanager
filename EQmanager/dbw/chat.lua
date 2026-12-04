-- chat.lua : what the chat window and the MacroQuest window show, used three ways:
--   1. burn announcements (E3, EZburns, a /g "burn" call...) start the fire bars
--   2. every damage line the chat shows is checked against the log: a line the log never had is added from the chat,
--      and a log line that was already added from the chat is not counted twice
--   3. a pet speaking to its "Master" in your chat is your pet: its owner is filled in
-- It uses MacroQuest events (mq.event), which see the game's chat and MacroQuest's own window.
local C = {}
C.__index = C

local function clean(s)
  s = tostring(s or '')
  s = s:gsub('\a#%x%x%x%x%x%x', ''):gsub('\a%-?%a', ''):gsub('\a', '')
  s = s:gsub('[%c]', ' ')
  return (s:gsub('^%s+', ''):gsub('%s+$', ''))
end
C.clean = clean

local function words(list)
  local out = {}
  for w in tostring(list or ''):gmatch('[^,]+') do
    w = w:gsub('^%s+', ''):gsub('%s+$', ''):lower()
    if w ~= '' then out[#out + 1] = w end
  end
  return out
end
local function hasAny(low, list) for _, w in ipairs(list) do if low:find(w, 1, true) then return w end end return nil end

-- env: { mq, cfg, tracker, parser, say, burn = function(why) ... end, me = function() end }
function C.new(env)
  local self = setmetatable({}, C)
  self.env, self.cfg = env, env.cfg
  self.pending = {}      -- damage lines from the chat, waiting a few seconds for the same line in the log
  self.logBag = {}       -- log damage lines not matched by a chat line yet: text -> list of clock times
  self.fromChat = {}     -- lines added from the chat: text -> list of clock times (so the log copy, if it comes late, is skipped)
  self.stats = { chat = 0, matched = 0, chatOnly = 0, logOnly = 0, skippedLate = 0 }
  self.samples = {}      -- the last few damage lines that were only in the chat
  self.burnLines = {}    -- the last few lines that mention a burn, and what was done with each
  self.names = {}
  return self
end

function C:attach()
  local mq = self.env.mq
  if not mq.event then return false end
  local function ev(name, pattern, fn)
    pcall(mq.unevent, name)
    local ok = pcall(mq.event, name, pattern, function(line) local ok2, err = pcall(fn, self, line); if not ok2 then self.err = tostring(err) end end)
    if ok then self.names[#self.names + 1] = name end
  end
  ev('dbw_dmg1', '#*# points of #*#', C.onDamage)
  ev('dbw_dmg2', '#*# point of #*#', C.onDamage)
  ev('dbw_dmg3', '#*# has taken #*# damage #*#', C.onDamage)
  ev('dbw_burn1', '#*#burn#*#', C.onBurn)
  ev('dbw_burn2', '#*#Burn#*#', C.onBurn)
  ev('dbw_burn3', '#*#BURN#*#', C.onBurn)
  ev('dbw_pet', "#*# says, '#*#Master#*#", C.onPetTalk)
  ev('dbw_red', '#*#', C.onAny)                       -- every line: only the red ones are kept (cheap: one find per line)
  ev('dbw_purpose1', '#*#nterrupt#*#', C.onPurpose)
  ev('dbw_purpose2', '#*#topcast#*#', C.onPurpose)
  ev('dbw_purpose3', '#*#top cast#*#', C.onPurpose)
  return true
end

function C:detach()
  for _, n in ipairs(self.names) do pcall(self.env.mq.unevent, n) end
  self.names = {}
end

-- ---- 2. damage lines ------------------------------------------------------------------------------------------------------------
function C:onDamage(line)
  if not self.cfg.chatCheck then return end
  local body = clean(line)
  if body == '' or body:find('[DPS', 1, true) then return end
  -- MacroQuest hands the same line to every pattern that matches: keep one
  local last = self.pending[#self.pending]
  if last and last.body == body and last.at == os.clock() then return end
  self.stats.chat = self.stats.chat + 1
  self.pending[#self.pending + 1] = { body = body, at = os.clock(), wall = os.time() }
  if #self.pending > 3000 then table.remove(self.pending, 1) end
end

-- the main loop calls this for every damage line read from the log. Returns true when that line was already counted from the chat.
function C:logLine(body)
  if not self.cfg.chatCheck then return false end
  local fc = self.fromChat[body]
  if fc and #fc > 0 then table.remove(fc, 1); self.stats.skippedLate = self.stats.skippedLate + 1; return true end
  local bag = self.logBag[body]
  if not bag then bag = {}; self.logBag[body] = bag end
  bag[#bag + 1] = os.clock()
  return false
end

-- once a loop: pair chat lines with log lines; a chat line still unpaired after `chatWait` seconds is added from the chat
function C:service()
  if not self.cfg.chatCheck then self.pending = {}; return end
  local now, wait = os.clock(), self.cfg.chatWait or 4
  local keep = {}
  for _, p in ipairs(self.pending) do
    local bag = self.logBag[p.body]
    if bag and #bag > 0 then
      table.remove(bag, 1); self.stats.matched = self.stats.matched + 1
    elseif now - p.at >= wait then
      local ev = self.env.parser.parse(p.body, p.wall)
      if ev and ev.type == 'dmg' then
        ev.raw = '(chat) ' .. p.body
        pcall(self.env.tracker.feed, self.env.tracker, ev)
        self.stats.chatOnly = self.stats.chatOnly + 1
        local fc = self.fromChat[p.body]; if not fc then fc = {}; self.fromChat[p.body] = fc end
        fc[#fc + 1] = now
        self.samples[#self.samples + 1] = p.body:sub(1, 150)
        if #self.samples > 5 then table.remove(self.samples, 1) end
      end
    else
      keep[#keep + 1] = p
    end
  end
  self.pending = keep
  -- forget old leftovers: log lines no chat line matched (10 s), and chat-added lines whose log copy never came (30 s)
  if now - (self.lastSweep or 0) >= 2 then
    self.lastSweep = now
    for body, bag in pairs(self.logBag) do
      while bag[1] and now - bag[1] > 10 do table.remove(bag, 1); self.stats.logOnly = self.stats.logOnly + 1 end
      if #bag == 0 then self.logBag[body] = nil end
    end
    for body, fc in pairs(self.fromChat) do
      while fc[1] and now - fc[1] > 30 do table.remove(fc, 1) end
      if #fc == 0 then self.fromChat[body] = nil end
    end
  end
end

-- ---- 1. burn announcements -----------------------------------------------------------------------------------------------------
function C:onBurn(line)
  local text = clean(line)
  local low = text:lower()
  if text == '' or text:find('[DPS', 1, true) or (text:find('/dbw', 1, true) or text:find('/dbw', 1, true)) then return end   -- not our own messages
  if self.lastBurnText == text and os.clock() - (self.lastBurnAt or 0) < 2 then return end
  self.lastBurnText, self.lastBurnAt = text, os.clock()
  local did
  local off = hasAny(low, words(self.cfg.burnOff))
  if off then did = 'ignored ("' .. off .. '")'
  elseif hasAny(low, words(self.cfg.burnOn)) then
    if not self.cfg.chatBurn then did = 'would start a burn, but "Burns from chat" is off'
    else did = self.env.burn('chat: ' .. text:sub(1, 60)) end
  else did = 'not a burn word: ignored' end
  self.burnLines[#self.burnLines + 1] = { text = text:sub(1, 120), did = did, at = os.date('%H:%M:%S') }
  if #self.burnLines > 6 then table.remove(self.burnLines, 1) end
end

-- ---- 5. red text: a toon's problem ---------------------------------------------------------------------------------------------
-- E3 and MacroQuest print problems in red ("Need a target to 5 Min Burn", "Can't cast ... stacking issues", "<Cleric> DAMAGE! ...").
-- A line is red when it carries MacroQuest's red colour (\ar, \a-r, or a red \a#rrggbb). Should this MacroQuest hand the lines over
-- without their colours, E3 lines with the usual problem words are taken instead (C.PROBLEM_WORDS).
C.PROBLEM_WORDS = { 'need a target', "can't cast", 'cannot cast', 'not enough mana', 'out of range', "can't see", 'cannot see', 'not in line of sight',
  'stacking issues', 'failed', 'fizzle', 'interrupted', 'no target', 'error', 'not memorized', 'missing', 'could not', "couldn't", 'too far' }

local function isRed(line)
  if line:find('\ar', 1, true) or line:find('\a-r', 1, true) then return true end
  for hx in line:gmatch('\a#(%x%x%x%x%x%x)') do
    local r, g, b = tonumber(hx:sub(1, 2), 16), tonumber(hx:sub(3, 4), 16), tonumber(hx:sub(5, 6), 16)
    if r >= 0xC0 and g <= 0x70 and b <= 0x70 then return true end
  end
  return false
end
C.isRed = isRed

function C:onAny(line)
  if type(line) ~= 'string' or line == '' then return end
  local coloured = line:find('\a', 1, true) ~= nil
  if coloured then self.sawColour = true end
  local red = coloured and isRed(line)
  local text = (coloured or red) and clean(line) or line
  if text == '' or text:find('[DPS', 1, true) then return end
  -- red, but not a problem: E3's "DAMAGE! for 1825 damage from ..." alerts, and any words you add (/dbw ignore <words>)
  local lowAll = text:lower()
  for w in tostring(self.cfg.problemIgnore or ''):gmatch('[^,]+') do
    w = w:gsub('^%s+', ''):gsub('%s+$', ''):lower()
    if w ~= '' and lowAll:find(w, 1, true) then return end
  end
  if not red then
    -- no colours at all from this MacroQuest: E3 lines with problem words count instead
    if self.sawColour or not text:find('^%[E3%]') then return end
    local low = text:lower()
    local hit = false
    for _, w in ipairs(C.PROBLEM_WORDS) do if low:find(w, 1, true) then hit = true; break end end
    if not hit then return end
  end
  self.redSeen = (self.redSeen or 0) + 1
  if self.env.problem then self.env.problem(text) end
end

-- ---- 4. a spell stopped on purpose ---------------------------------------------------------------------------------------------
-- E3 (or you) stopping a cast says so in the MacroQuest window ("interrupt", "stopcast"). The game's own interrupt messages are not
-- that. The time is noted, and an interrupt of your own spell within 2 seconds of it counts as "on purpose".
function C:onPurpose(line)
  local text = clean(line)
  local low = text:lower()
  if text == '' or text:find('[DPS', 1, true) then return end
  if low:find('casting is interrupted', 1, true) or low:find('spell is interrupted', 1, true) or low:find('has been interrupted', 1, true)
    or low:find('dismount on interrupt', 1, true) or low:find('nointerrupt', 1, true) then return end
  self.env.tracker.purposeAt = os.time()
  self.purposeLines = self.purposeLines or {}
  self.purposeLines[#self.purposeLines + 1] = { at = os.date('%H:%M:%S'), text = text:sub(1, 120) }
  if #self.purposeLines > 4 then table.remove(self.purposeLines, 1) end
end

-- ---- 3. a pet talking to you ----------------------------------------------------------------------------------------------------
function C:onPetTalk(line)
  local text = clean(line)
  local pet = text:match("^(.-) says, '.-Master")
  if pet and pet ~= '' and not pet:find(' ', 1, true) then
    local me = self.env.me()
    if me and self.env.tracker:learnPet(pet, me) then self.learned = (self.learned or 0) + 1 end
  end
end

return C
