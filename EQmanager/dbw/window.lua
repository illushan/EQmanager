-- window.lua : the one window. Names and DPS, with class-coloured bars. "Options" opens a few settings under the list.
local W = {}

-- ImGui's named constants, with the numbers built in: a missing constant reading as 0 once made windows impossible to move
local FALLBACK = {
  ImGuiCond = { Always = 1, FirstUseEver = 4 },
  ImGuiWindowFlags = { NoTitleBar = 1, NoResize = 2, NoMove = 4 },
  ImGuiTableFlags = { SizingStretchProp = 24576 },
  ImGuiCol = { Text = 0, FrameBg = 7, PlotHistogram = 45 },
}
local function enum(name, key)
  local ok, e = pcall(function() return _G[name] end)
  if ok and type(e) == 'table' and type(e[key]) == 'number' then return e[key] end
  return (FALLBACK[name] and FALLBACK[name][key]) or 0
end

local COLORS = {
  WAR = { .78, .61, .43 }, PAL = { .96, .55, .73 }, SHD = { .55, .35, .70 }, CLR = { .90, .90, .90 }, DRU = { 1, .49, .04 }, SHM = { .0, .44, .87 },
  RNG = { .67, .83, .45 }, ROG = { 1, .96, .41 }, MNK = { .0, 1, .60 }, BRD = { .85, .55, .20 }, BER = { .75, .20, .20 }, BST = { .60, .45, .25 },
  WIZ = { .41, .80, .94 }, MAG = { .90, .50, .50 }, ENC = { .70, .60, .90 }, NEC = { .45, .70, .35 },
}
local function color(class) return COLORS[class or ''] or { .55, .60, .68 } end
local function clock(sec) sec = math.floor(sec); return ('%d:%02d'):format(math.floor(sec / 60), sec % 60) end

-- a tooltip. Not ImGui.SetTooltip: in MacroQuest it reads its text as a format, so a "%" in it ("4% crits") stopped it with
-- "bad argument #2 (value expected)". BeginTooltip + Text shows the text as it is.
local function tooltip(text)
  local ok, open = pcall(ImGui.BeginTooltip)
  if not ok or open == false then return end
  pcall(ImGui.Text, tostring(text))
  pcall(ImGui.EndTooltip)
end

-- the window's cursor and text size, when this MacroQuest has them (else nil: everything falls back to plain drawing)
local function cursor() local ok, x = pcall(ImGui.GetCursorPosX); local ok2, y = pcall(ImGui.GetCursorPosY); if ok and ok2 and type(x) == 'number' and type(y) == 'number' then return x, y end end
local function textW(s) local ok, w = pcall(ImGui.CalcTextSize, s); if ok then if type(w) == 'number' then return w elseif type(w) == 'table' then return w.x end end end
local function availW() local ok, w = pcall(ImGui.GetContentRegionAvail); if ok then if type(w) == 'number' then return w elseif type(w) == 'table' then return w.x end end end
local function lineH() local ok, h = pcall(ImGui.GetTextLineHeight); if ok and type(h) == 'number' then return h end return 13 end

-- a meter: a coloured bar with the name at its left and a small figure (share of the group) at its right, always in the same
-- place whatever the bar's length. Falls back to ImGui's own bar text where the cursor calls are missing.
local function bar(frac, h, text, class, bright, alpha, rgb, right)
  local c = rgb or color(class)
  if frac ~= frac or frac < 0 then frac = 0 elseif frac > 1 then frac = 1 end      -- never a broken fraction
  local x0, y0 = cursor()
  local w = x0 and availW()
  local fancy = x0 and w and w > 20
  ImGui.PushStyleColor(enum('ImGuiCol', 'PlotHistogram'), c[1] * bright, c[2] * bright, c[3] * bright, alpha)
  ImGui.PushStyleColor(enum('ImGuiCol', 'FrameBg'), .08, .08, .10, math.min(alpha, .55))
  ImGui.PushStyleColor(enum('ImGuiCol', 'Text'), 1, 1, 1, 1)
  local ok, err = pcall(ImGui.ProgressBar, frac, -1, h, fancy and '' or text)
  local hovered = ok and ImGui.IsItemHovered() or false
  ImGui.PopStyleColor(3)                     -- always popped, even if the bar failed: an unbalanced style stack stops the game's UI
  if not ok then error(err, 0) end
  if fancy then
    -- the texts go on top of the bar. Every SetCursorPos is followed by an item (the text itself): ImGui stops with an
    -- assertion when the cursor is moved and nothing is drawn after it (that is what hid every bar after "Group" in 2026.11.25.1)
    local ty = y0 + math.max(0, (h - lineH()) / 2)
    local drawn = pcall(function()
      ImGui.SetCursorPosX(x0 + 5); ImGui.SetCursorPosY(ty); ImGui.Text(text)
      if right and right ~= '' then
        local rw, lw = textW(right), textW(text)
        if rw and lw and rw + lw + 16 < w then
          ImGui.SetCursorPosX(x0 + w - rw - 5); ImGui.SetCursorPosY(ty); ImGui.TextColored(1, 1, 1, .6, right)
        end
      end
    end)
    if not drawn then pcall(ImGui.Dummy, 0, 0) end   -- the cursor was moved but a text failed: an empty item keeps ImGui happy
  end
  return hovered
end

-- a number pushed to the right edge of its column, so the columns line up
local function textRight(s, dim)
  local w, tw, x = availW(), textW(s), cursor()
  if w and tw and x and w > tw then pcall(ImGui.SetCursorPosX, x + w - tw) end
  if dim then ImGui.TextDisabled(s) else ImGui.Text(s) end
end

-- a rounded look for the bars, when this ImGui names the style setting (never guessed: a wrong one stops the game's UI)
local function rounded(fn)
  local sv = rawget(_G, 'ImGuiStyleVar')
  local pushed = type(sv) == 'table' and type(sv.FrameRounding) == 'number' and pcall(ImGui.PushStyleVar, sv.FrameRounding, 3)
  local ok, err = pcall(fn)
  if pushed then ImGui.PopStyleVar(1) end
  if not ok then error(err, 0) end
end

-- an ImGui table whose rows are drawn by fn: EndTable is always called, even when a row fails (an open table stops the game's UI)
local function table_(id, cols, fn)
  if not ImGui.BeginTable(id, cols, enum('ImGuiTableFlags', 'SizingStretchProp')) then return end
  local ok, err = pcall(fn)
  ImGui.EndTable()
  if not ok then error(err, 0) end
end

local function check(label, v)
  local nv, pressed = ImGui.Checkbox(label, v and true or false)
  if type(nv) == 'boolean' then return nv, (pressed == true or nv ~= (v and true or false)) end
  return v, false
end

-- is any of the window (its title bar too) inside the game window?
local function onScreen(x, y, w, h)
  local ok, vp = pcall(ImGui.GetMainViewport)
  if not ok or not vp then return true end
  local ok2, vx, vy, vw, vh = pcall(function() return vp.Pos.x, vp.Pos.y, vp.Size.x, vp.Size.y end)
  if not ok2 or type(vw) ~= 'number' or vw < 100 then return true end
  return x + w > vx + 60 and x < vx + vw - 60 and y > vy - 8 and y < vy + vh - 40, vx, vy
end

-- the fire icon from MacroQuest's icon font when it is there, else a plain mark
local FIRE = '*'
do local ok, Icons = pcall(require, 'mq.Icons'); if ok and type(Icons) == 'table' and Icons.FA_FIRE then FIRE = Icons.FA_FIRE end end

local GROUP_RGB, RAID_RGB, UNKNOWN_RGB = { .85, .85, .85 }, { .65, .75, .95 }, { .45, .42, .55 }
local MOBS_RGB, BOSS_RGB = { .85, .30, .25 }, { .80, .35, .85 }          -- the mobs' damage to you, and the bosses' part of it
local GUESS = {   -- the unknown list: colour and words for the Lua's best guess
  outside = { rgb = { 1, .55, .25 }, text = 'best guess: someone OUTSIDE your group' },
  maybe   = { rgb = { .95, .85, .35 }, text = 'not found by the game: a pet that is gone, or someone out of range' },
  pet     = { rgb = { .70, .85, .55 }, text = 'a pet or merc whose owner the game could not tell' },
  spell   = { rgb = { .70, .70, .70 }, text = 'spell damage with no caster named in the log' },
}
local HELPERS_TIP = "If you think any of your bots' damage is missing, this starts a helper Lua on them\nthat reports their log, chat window and MQ window to this window.\nIf you still think some damage is missing, check the bots' chat filters.\n\nUntick it to stop the helpers on your bots."
local function burnRGB(k) local f = (k - 1) / 5; return { 1, .62 - .45 * f, .12 } end

local function heading(s) ImGui.TextColored(.95, .78, .42, 1, s) end

local function options(S)
  local cfg, changed = S.cfg, false
  local v, ch
  heading('Display')
  local modes = { 'Sort by Live', 'Sort by Avg' }
  ImGui.SetNextItemWidth(170)
  local m = ImGui.Combo('Bars and order', cfg.mode == 'fight' and 2 or 1, modes, 2)
  if type(m) == 'number' and m ~= (cfg.mode == 'fight' and 2 or 1) then cfg.mode = (m == 2) and 'fight' or 'live'; changed = true end
  ImGui.SetNextItemWidth(170)
  local r = ImGui.SliderInt('Rows', cfg.rows, 1, 24); if type(r) == 'number' and r ~= cfg.rows then cfg.rows = r; changed = true end
  ImGui.SetNextItemWidth(170)
  local s = ImGui.SliderInt('Live seconds', cfg.seconds, 3, 30); if type(s) == 'number' and s ~= cfg.seconds then cfg.seconds = s; changed = true end
  ImGui.SetNextItemWidth(170)
  local a = ImGui.SliderFloat('Opacity', cfg.alpha, 0.2, 1.0); if type(a) == 'number' and a ~= cfg.alpha then cfg.alpha = a; changed = true end
  ImGui.SetNextItemWidth(170)
  local br = ImGui.SliderFloat('Bar brightness', cfg.barBrightness, 0.3, 1.0); if type(br) == 'number' and br ~= cfg.barBrightness then cfg.barBrightness = br; changed = true end
  v, ch = check('Bars', cfg.bars); if ch then cfg.bars = v; changed = true end
  ImGui.SameLine(); v, ch = check('Title bar', cfg.titleBar); if ch then cfg.titleBar = v; changed = true end
  ImGui.SameLine(); v, ch = check('Lock', cfg.locked); if ch then cfg.locked = v; changed = true end
  v, ch = check('Save every fight (kept 24 hours)', cfg.autoSave); if ch then cfg.autoSave = v; changed = true end
  if ImGui.IsItemHovered() then tooltip('Every fight is written by itself when it ends to\n<EQmanager dump folder>\\DPS and Bot watcher\\Dumps\\Fight details\\autosaves (last 24 hours)\\\nand those older than 24 hours are deleted.\nThe Save button writes to "manual saves" instead: those stay until you delete them.') end
  v, ch = check('Mob damage bar', cfg.mobsBar); if ch then cfg.mobsBar = v; changed = true end
  ImGui.SameLine(); v, ch = check('A bar for each boss', cfg.bossBar); if ch then cfg.bossBar = v; changed = true end
  heading('Counting')
  local scopes, keys = { 'Group (and raid)', 'Everyone' }, { 'group', 'all' }
  ImGui.SetNextItemWidth(170)
  local si = ImGui.Combo('Whose damage', cfg.scope == 'all' and 2 or 1, scopes, 2)
  if type(si) == 'number' and keys[si] and keys[si] ~= cfg.scope then cfg.scope = keys[si]; S.resolver.cache = {}; changed = true end
  v, ch = check('Pets under owner', cfg.mergePets); if ch then cfg.mergePets = v; changed = true end
  ImGui.SameLine(); v, ch = check('Own time (personal DPS)', cfg.timeMode == 'personal'); if ch then cfg.timeMode = v and 'personal' or 'fight'; changed = true end
  v, ch = check('Count damage shields for the toon that was hit', cfg.dsAuto); if ch then cfg.dsAuto = v; changed = true end
  if ImGui.IsItemHovered() then tooltip('Spell damage with no caster named that comes in the same second a mob hit one of you\nis that toon\'s damage shield: ticked, it counts for that toon as "Damage Shield".') end
  v, ch = check('Raid members outside my group', cfg.showRaid); if ch then cfg.showRaid = v; changed = true end
  ImGui.TextDisabled('  (in a raid; not always accurate for them: their spells, pets and crits may not reach your log)')
  heading('Burns and chat')
  v, ch = check('Burn bars##opt', cfg.burnBars); if ch then cfg.burnBars = v; changed = true end   -- the same setting as the box at the top
  ImGui.SameLine(); v, ch = check('Find burns by themselves', cfg.autoBurn); if ch then cfg.autoBurn = v; changed = true end
  v, ch = check('Check damage against the chat', cfg.chatCheck); if ch then cfg.chatCheck = v; changed = true end
  ImGui.SameLine(); v, ch = check('Burns from chat', cfg.chatBurn); if ch then cfg.chatBurn = v; changed = true end
  if cfg.chatCheck and S.chat then
    local cs = S.chat.stats
    ImGui.TextDisabled(('  chat: %d lines, %d also in the log, %d only in the chat (added), %d only in the log'):format(cs.chat, cs.matched, cs.chatOnly, cs.logOnly))
  end
  local lb = S.chat and S.chat.burnLines[#S.chat.burnLines]
  if lb then ImGui.TextDisabled(('  last burn call %s: %s'):format(lb.at, lb.did)) end
  if ImGui.SmallButton('Clear fights') then S.tracker:reset() end
  ImGui.SameLine()
  if ImGui.SmallButton('Done') then S.showOptions = false end
  ImGui.TextDisabled(S.tail.msg or '')
  local mi = S.tracker.missed
  local nScope = 0; for _ in pairs(mi.scope) do nScope = nScope + 1 end
  if nScope > 0 or mi.unread > 0 then ImGui.TextDisabled(('Not counted: %d names outside group/raid, %d unread lines. /dbw check'):format(nScope, mi.unread)) end
  if changed then S.hooks.save() end
end

-- one row of the table: a bar (or the name), Live and Avg
-- a drawing problem: remembered (shown in the window for a while, and once in the MQ window)
function W.fail(S, err) S.lastError, S.lastErrorAt = tostring(err), os.clock() end

local function rowInner(S, label, frac, live, avg, class, rgb, dim, alpha, right, tip)
  local tr = S.tracker
  ImGui.TableNextRow(); ImGui.TableNextColumn()
  local hovered
  if S.cfg.bars then hovered = bar(frac, 18, label, class, S.cfg.barBrightness, alpha or (dim and 0.45 or 0.95), rgb, right)
  else local c = rgb or color(class); ImGui.TextColored(c[1], c[2], c[3], 1, label); hovered = ImGui.IsItemHovered() end
  if tip and hovered then tooltip(tip) end
  ImGui.TableNextColumn()
  if live then textRight(tr.short(live), false) else textRight('-', true) end
  ImGui.TableNextColumn()
  textRight(tr.short(avg or 0), dim)
end

-- one row; if it fails, only that row is lost (the others are still drawn) and the problem is shown
local function row(S, ...)
  local ok, err = pcall(rowInner, S, ...)
  if not ok then W.fail(S, err) end
end

-- the fire bars under one row: one per 30-second slice of the burn; the current one grows, earlier ones are frozen
local function burnBars(S, burn, pick, top)
  if not burn then return end
  for _, b in ipairs(burn) do
    local x = pick(b)
    if x then
      local lab = ('   %s Burn %d  %d:%02d-%d:%02d%s'):format(FIRE, b.k, math.floor((b.k - 1) * 30 / 60), ((b.k - 1) * 30) % 60,
        math.floor(((b.k - 1) * 30 + b.secs) / 60), ((b.k - 1) * 30 + b.secs) % 60, b.frozen and '' or ' ...')
      row(S, lab, top > 0 and x.dps / top or 0, x.dps, x.avg, nil, burnRGB(b.k), false, b.frozen and 0.6 or 1, b.frozen and '' or 'now')
    end
  end
end

function W.draw(S)
  local cfg = S.cfg
  if not cfg.open then                      -- the main window is closed: the unknown list and the fight detail can stay up
    if S.showUnknown and not cfg.hideBloat then W.unknownWindow(S) end
    if S.showDetail and not cfg.hideBloat then W.detailWindow(S) end
    return
  end
  -- minimized: the DPS icon (EQmanager's lib\minicon.lua, as TurboGear's mini icon) instead of a collapsed title bar
  if cfg.icon then
    if S.minicon == nil then
      local dir = (debug.getinfo(1, 'S').source or ''):gsub('^@', ''):gsub('[/\\][^/\\]*$', ''):gsub('[/\\]dbw$', '')
      local f = loadfile(dir .. '/lib/minicon.lua')
      local ok, m = false, nil
      if f then ok, m = pcall(f) end
      S.minicon = (ok and type(m) == 'table') and m or false
    end
    if S.minicon then
      cfg.iconPos = type(cfg.iconPos) == 'table' and cfg.iconPos or { x = cfg.x or 200, y = cfg.y or 200 }
      local clicked = S.minicon.draw('dbw', { icon = 'dps', title = 'DPS and Bot watcher', glyph = 'DPS', small = cfg.iconSmall == true, pos = cfg.iconPos,
        color = { 0.94, 0.55, 0.20, 0.95 }, tip = 'DPS and Bot watcher is running.\nClick to open its window.',
        onMoved = function() S.placeDirtyAt = os.clock() end, onSmall = function(v) cfg.iconSmall = v; S.hooks.save() end })
      if clicked then cfg.icon = false; S.uncollapse = true; S.hooks.save() end
      return
    end
    cfg.icon = false
  end
  local cond = S.forcePlace and enum('ImGuiCond', 'Always') or enum('ImGuiCond', 'FirstUseEver')
  -- never place it as a sliver: a size saved while the window was collapsed (height 22 seen 2026-12-02) is too small
  if (tonumber(cfg.h) or 0) < 60 then cfg.h = 200 end
  if (tonumber(cfg.w) or 0) < 120 then cfg.w = 300 end
  ImGui.SetNextWindowPos(cfg.x, cfg.y, cond)
  ImGui.SetNextWindowSize(cfg.w, cfg.h, cond)
  S.forcePlace = false
  ImGui.SetNextWindowBgAlpha(cfg.alpha)
  local flags = cfg.titleBar and 0 or enum('ImGuiWindowFlags', 'NoTitleBar')
  if cfg.locked then flags = flags + enum('ImGuiWindowFlags', 'NoMove') + enum('ImGuiWindowFlags', 'NoResize') end
  local title = 'DPS and Bot watcher'
  do
    local tr = S.tracker
    local f = tr.cur or tr.history[1]
    if f then title = ('DPS and Bot watcher   %s%s%s'):format(tr.cur and '' or 'last ', clock(tr.duration(f)), ((f.mobCount or 0) > 1) and ('  ' .. f.mobCount .. ' mobs') or '') end
  end
  if S.uncollapse then pcall(ImGui.SetNextWindowCollapsed, false, enum('ImGuiCond', 'Always')); S.uncollapse = false end
  local open, show = ImGui.Begin(title .. '###dpsbotwatcher', true, flags)
  if open == false then cfg.open = false; S.hooks.save() end
  do
    -- collapsed (the arrow on its title bar): become the DPS icon
    local okC, col = pcall(ImGui.IsWindowCollapsed)
    if okC and col == true and cfg.iconWhenCollapsed ~= false then cfg.icon = true; S.uncollapse = true; S.hooks.save() end
  end
  if show then
    local ok, err = pcall(function()
      local x, y = ImGui.GetWindowPos()
      local w, h = ImGui.GetWindowSize()
      if type(x) == 'number' and type(w) == 'number' then
        S.winX, S.winY, S.winW = x, y, w
        if not S.checkedPlace then
          S.checkedPlace = true
          local inside, vx, vy = onScreen(x, y, w, h)
          if not inside then cfg.x, cfg.y = math.floor(vx + 60), math.floor(vy + 60); S.forcePlace = true; S.hooks.save() end
        end
        -- a collapsed window reports only its title bar: keep its place, not that size
        local okC, collapsed = pcall(ImGui.IsWindowCollapsed)
        collapsed = okC and collapsed == true
        if not S.forcePlace and (math.abs(x - cfg.x) >= 1 or math.abs(y - cfg.y) >= 1 or (not collapsed and (math.abs(w - cfg.w) >= 1 or math.abs(h - cfg.h) >= 1))) then
          cfg.x, cfg.y = math.floor(x + .5), math.floor(y + .5)
          if not collapsed and h >= 60 then cfg.w, cfg.h = math.floor(w + .5), math.floor(h + .5) end
          S.placeDirtyAt = os.clock()
        end
      end
      local tr = S.tracker
      -- "Hide the bloat": only this box and the DPS meters; everything else comes back when it is unticked
      local hb, hbch = check('Hide the bloat', cfg.hideBloat); if hbch then cfg.hideBloat = hb; S.hooks.save() end
      -- the whole session in one file, to upload to Claude (always shown, even with the bloat hidden)
      ImGui.SameLine()
      if ImGui.SmallButton('Dump session') and S.hooks.dumpSession then S.hooks.dumpSession() end
      if ImGui.IsItemHovered() then tooltip('Writes the running file now (it is also written every 5 minutes):\nDumps\\Progressive dumps\\Progressive file.txt\nevery session so far + this one, the bot watcher report, every toon\'s dump,\nthe inis, settings and EQ client files. Upload that one file to Claude.') end
      ImGui.SameLine()
      if ImGui.SmallButton('Bot watcher') and S.hooks.botWatcherGui then S.hooks.botWatcherGui() end
      if ImGui.IsItemHovered() then tooltip('Shows or hides the bot watcher window: is every toon reporting?\n(Starts it again if it was stopped.)') end
      local bloat = not cfg.hideBloat
      if bloat then ImGui.SameLine() end
      -- the buttons
      if bloat then
      if ImGui.SmallButton(S.showOptions and 'Hide' or 'Options') then S.showOptions = not S.showOptions end
      ImGui.SameLine()
      local pm, pch = check('Per mob', cfg.perMob); if pch then cfg.perMob = pm; S.hooks.save() end
      ImGui.SameLine()
      if ImGui.SmallButton(S.showUnknown and 'Hide unknown' or 'List unknown') then S.showUnknown = not S.showUnknown end
      ImGui.SameLine()
      if ImGui.SmallButton(S.showDetail and 'Hide detail' or 'Fight detail') then S.showDetail = not S.showDetail; S.detailPlaced = false end
      ImGui.SameLine()
      -- stops the script on every toon of the group and here: the first press asks, a second press within 4 seconds does it
      local armed = S.stopArmedAt and os.clock() - S.stopArmedAt < 4
      if ImGui.SmallButton(armed and 'Press again to stop all##stopall' or 'Stop on all toons##stopall') then
        if armed then S.stopArmedAt = nil; S.hooks.stopAll() else S.stopArmedAt = os.clock() end
      end
      if ImGui.IsItemHovered() then tooltip('Stops this script on every toon in your group (their helpers too), then here.\nPress twice: the first press only asks.') end

      -- the helpers on your bots, with a (?) that explains them
      local hv, hch = check('Helpers', cfg.helpers); if hch then cfg.helpers = hv; S.hooks.save() end
      if ImGui.IsItemHovered() then tooltip(HELPERS_TIP) end
      ImGui.SameLine(); ImGui.TextDisabled('(?)')
      if ImGui.IsItemHovered() then tooltip(HELPERS_TIP) end
      -- show or hide the fire bars (burns are still tracked while they are hidden, and show again when ticked)
      ImGui.SameLine()
      local bbv, bbch = check('Burn bars', cfg.burnBars); if bbch then cfg.burnBars = bbv; S.hooks.save() end
      if ImGui.IsItemHovered() then tooltip('Show the fire bars during a burn: one per 30 seconds, for up to 3 minutes.\nUnticked, burns are still tracked: tick it again and they show.') end
      if S.helpers and (cfg.helpers or S.helpers:summary() ~= 'off') then ImGui.SameLine(); ImGui.TextDisabled((S.helpers:summary():gsub(', %d+ of their.*$', ''))) end
      end
      if S.dumpMsg and os.clock() - S.dumpMsg.at < 8 then
        if S.dumpMsg.ok then ImGui.TextColored(.4, 1, .4, 1, S.dumpMsg.text) else ImGui.TextColored(1, .5, .3, 1, S.dumpMsg.text) end
      end
      -- what to show: the fight (every mob until combat ends) or, with "Per mob" ticked, the mob you target
      local f = tr.cur or tr.history[1]
      local rec = f
      if f and cfg.perMob then rec = tr:mob(f, S.hooks.targetName()) or f end
      if not rec then
        if S.tail.state ~= 'following' then ImGui.TextColored(1, .6, .3, 1, S.tail.msg or 'looking for the log...') elseif bloat then ImGui.TextDisabled('waiting for a fight') end
      else
        local rr, dur = tr:rows(rec, cfg.timeMode)
        local live = tr.cur and tr:live(cfg.seconds, nil, rec) or nil
        local dim = tr.cur == nil
        local inRaid = tr:inRaid()
        local key = (cfg.mode == 'live' and tr.cur) and 'live' or 'avg'
        local people, gLive, gTot, rLive, rTot = {}, 0, 0, 0, 0
        for _, r in ipairs(rr) do
          r.live = live and live[r.key] or nil
          r.avg = r.dps
          local mine = r.cat == 'group' or r.cat == 'unknown'
          if mine then gTot = gTot + r.total; gLive = gLive + (r.live or 0) end
          if mine or r.cat == 'raid' then rTot = rTot + r.total; rLive = rLive + (r.live or 0) end
          if mine or (r.cat == 'raid' and cfg.showRaid) or (r.cat == 'other' and cfg.scope == 'all') or (r.cat == 'raid' and cfg.scope == 'all') then people[#people + 1] = r end
        end
        table.sort(people, function(a, b) local p, q = a[key] or 0, b[key] or 0; if p == q then return (a.avg or 0) > (b.avg or 0) end return p > q end)
        S.shown = { rec = rec, people = people, dur = dur, group = gTot, perMob = cfg.perMob, live = tr.cur ~= nil }
        local what
        if cfg.perMob then what = (rec.name or '?'):sub(1, 22) .. (rec.dead and ' (dead)' or '')
        elseif (f.mobCount or 0) > 1 then what = ('%d mobs'):format(f.mobCount) end
        local burn = (not cfg.perMob and cfg.burnBars) and tr:burnRows(f) or nil
        local bInfo = burn and f.burn
        if bloat then
          ImGui.Text(('%s%s%s'):format((tr.cur and '' or 'last ') .. clock(dur), what and ('  ' .. what) or '',
            bInfo and (tr.cur and (#burn < 6 or not burn[#burn].frozen)) and ('   ' .. FIRE .. ' burning') or ''))
        end
        local top = 0
        for _, r in ipairs(people) do if (r[key] or 0) > top then top = r[key] end end
        local btop = 0
        if burn then for _, b in ipairs(burn) do for _, x in pairs(b.players) do if x.dps > btop then btop = x.dps end end end end
        rounded(function() table_('dbw_rows', 3, function()
          ImGui.TableSetupColumn('Name', 0, 3.2); ImGui.TableSetupColumn('Live', 0, 1); ImGui.TableSetupColumn('Avg', 0, 1)
          ImGui.TableNextRow(); ImGui.TableNextColumn(); ImGui.TextDisabled('')
          ImGui.TableNextColumn(); textRight('Live', true); ImGui.TableNextColumn(); textRight('Avg', true)
          -- your group (Unknown included), then the raid when you are in one
          row(S, 'Group', 1, live and gLive or nil, gTot / dur, nil, GROUP_RGB, dim, nil, tr.short(gTot),
            ('Your group: %s damage in %s, %s dps%s'):format(tr.short(gTot), clock(dur), tr.short(gTot / dur), what and ('\n' .. what) or ''))
          if burn then
            local gtop = 0; for _, b in ipairs(burn) do if b.group.dps > gtop then gtop = b.group.dps end end
            burnBars(S, burn, function(b) return b.group end, gtop)
          end
          if inRaid then row(S, 'Raid', 1, live and rLive or nil, rTot / dur, nil, RAID_RGB, dim, nil, tr.short(rTot), ('The whole raid: %s damage, %s dps'):format(tr.short(rTot), tr.short(rTot / dur))) end
          -- the mobs' damage to you, all as one bar (and the bosses' part as another); the bar's length compares it with your group's
          local function mobRow(labelText, which, rgb, who)
            local inc = tr:incomingOf(f, which, cfg.seconds)
            if inc.total <= 0 then return end
            local gdps = gTot / dur
            local frac = gdps > 0 and math.min(1, (inc.total / dur) / gdps) or 1
            local tops = {}
            if which == 'all' then
              for k = 1, math.min(3, #inc.mobs) do local m = inc.mobs[k]; tops[#tops + 1] = ('%s %s'):format(m.name, tr.short(m.total)) end
            else
              local m = inc.mobs[1]
              local hit = {}
              for _, v in pairs(m and m.byTarget or {}) do hit[#hit + 1] = v end
              table.sort(hit, function(a, b) return a.total > b.total end)
              for k = 1, math.min(3, #hit) do tops[#tops + 1] = ('%s %s'):format(hit[k].name, tr.short(hit[k].total)) end
            end
            row(S, labelText, frac, live and (inc.live or 0) or nil, inc.total / dur, nil, rgb, dim, nil, tr.short(inc.total),
              ('Damage %s did to your group: %s, %s dps, %d hits, biggest %s\n%s %s\n(Fight detail shows each mob: who it hit and with what)'):format(
                who, tr.short(inc.total), tr.short(inc.total / dur), inc.hits, tr.short(inc.max), (which == 'all') and 'Most from:' or 'Hit most:', table.concat(tops, ', ')))
          end
          -- every mob's damage to your group as ONE bar, and each boss as a bar of its own
          if cfg.mobsBar then mobRow('Mob damage', cfg.perMob and (rec.name or 'all') or 'all', MOBS_RGB, 'the mobs') end
          if cfg.bossBar then
            local bosses = tr:incomingOf(f, 'bosses', cfg.seconds)
            for k = 1, math.min(4, #bosses.mobs) do
              local b = bosses.mobs[k]
              if not cfg.perMob or b.name == rec.name then mobRow(b.name .. '  (boss)', b.name, BOSS_RGB, b.name) end
            end
          end
          for i, r in ipairs(people) do
            if i > cfg.rows then break end
            local isUnk = r.cat == 'unknown'
            local share = (gTot > 0 and (r.cat == 'group' or r.cat == 'unknown')) and ('%d%%'):format(math.floor(100 * r.total / gTot + 0.5)) or ''
            local tip = ('%s%s\n%s damage, %s dps\n%d hits, %d%% crits, biggest %s'):format(r.name, r.class and ('  (' .. r.class .. ')') or '',
              tr.short(r.total), tr.short(r.avg or 0), r.hits or 0, math.floor((r.critPct or 0) + 0.5), tr.short(r.max or 0))
            row(S, r.name .. ((r.cat == 'raid' or r.cat == 'other') and ' *' or ''), top > 0 and (r[key] or 0) / top or 0, r.live, r.avg, r.class, isUnk and UNKNOWN_RGB or nil, dim, nil, share, tip)
            if burn then burnBars(S, burn, function(b) return b.players[r.key] end, btop) end
          end
        end) end)
        local starred = false
        for _, r in ipairs(people) do if r.cat == 'raid' or r.cat == 'other' then starred = true end end
        if starred and bloat then ImGui.TextDisabled('* outside your group: not always accurate') end
      end
      if S.lastError and S.lastErrorAt and os.clock() - S.lastErrorAt < 15 then
        ImGui.TextColored(1, .45, .35, 1, 'Window problem (please send this): ' .. S.lastError:sub(1, 160))
      end
      if S.showOptions and bloat then ImGui.Separator(); options(S) end
    end)
    if not ok then W.fail(S, err) end
  end
  ImGui.End()
  if S.showUnknown and not cfg.hideBloat then W.unknownWindow(S) end
  if S.showDetail and not cfg.hideBloat then W.detailWindow(S) end
end

-- the fight detail: for each toon its numbers, then every ability it did damage with (what the main window shows: the fight, or
-- with "Per mob" ticked the one mob). Press + / - beside a toon to open or close its abilities.
-- what the fight detail shows (and what "Save" writes): the fight going on now (or the last one), or the one mob with "Per mob"
-- the fight the detail shows: the one you picked in its "Fight" list, else the one going on now (or the last one)
function W.pickedFight(S)
  local tr = S.tracker
  if S.detailPick then
    for _, f in ipairs(tr.history) do if f.id == S.detailPick then return f end end
    if tr.cur and tr.cur.id == S.detailPick then return tr.cur end
    S.detailPick = nil                          -- that fight is no longer kept
  end
  return tr.cur or tr.history[1]
end

function W.detailData(S, fight, selOverride)
  local cfg, tr = S.cfg, S.tracker
  local f = fight or W.pickedFight(S)
  if not f then return nil end
  -- which mobs: all of them (or your target with "Per mob"), every boss, or one mob by name (the fight detail's "Show" list)
  local sel = selOverride or S.detailSel or 'follow'
  local rec, label, which = f, nil, 'all'
  if sel == 'bosses' then rec, label, which = tr:combine(f, function(m) return m.boss end), 'Bosses', 'bosses'
  elseif sel ~= 'follow' then rec, label, which = tr:combine(f, function(m) return m.name == sel end), sel, sel
  elseif cfg.perMob and not selOverride then
    local m = tr:mob(f, S.hooks.targetName())
    if m then rec, label, which = m, m.name, m.name end
  end
  rec = rec or { name = label, startT = f.startT, endT = f.endT, total = 0, players = {}, order = {}, unknowns = {}, unknownOrder = {} }
  local rr, dur = tr:rows(rec, cfg.timeMode)
  local people, g = {}, 0
  for _, r in ipairs(rr) do
    local mine = r.cat == 'group' or r.cat == 'unknown'
    if mine then g = g + r.total end
    if mine or (r.cat == 'raid' and (cfg.showRaid or cfg.scope == 'all')) or (r.cat == 'other' and cfg.scope == 'all') then people[#people + 1] = r end
  end
  -- healing and casting (always for the whole fight): on each toon, and a line for a toon that only healed or cast
  local have = {}
  for _, r in ipairs(people) do have[r.name] = r end
  local function extra(name)
    if have[name] then return have[name] end
    local a = tr.resolver:classify(name)
    local r = { key = name, name = name, class = a.class, cat = 'group', total = 0, dps = 0, hits = 0, critPct = 0, max = 0, ab = {}, active = 1 }
    people[#people + 1] = r; have[name] = r
    return r
  end
  for name in pairs(f.heals or {}) do extra(name) end
  for name in pairs(f.casting or {}) do extra(name) end
  for _, r in ipairs(people) do
    r.heal = f.heals and f.heals[r.name] or nil
    r.cast = tr:castingOf(f, r.name)
    r.castText = r.cast and W.castText(r.cast) or nil
    r.castSpells = r.cast and W.castSpellsText(r.cast) or nil
    r.whyOf = W.whyText
  end
  return { rec = rec, fight = f, people = people, dur = dur, fightDur = tr.duration(f), group = g, perMob = which ~= 'all', which = which, label = label,
    problems = tr:problemsOf(f),
    ini = (S.hooks.iniFindings and S.hooks.iniFindings(f)) or {},
    live = tr.cur == f, inc = tr:incomingOf(f, which, cfg.seconds) }
end

-- the problems of the fight: red text in the MQ windows (yours, and your bots' through their helpers), counted, most frequent first.
-- Folded: the total and the top three. With +: every one.
local function problemSection(S, sh)
  local tr = S.tracker
  local list = tr:problemsOf(sh.fight)
  ImGui.Separator()
  local open = S.detailProbOpen == true
  if ImGui.SmallButton((open and '-' or '+') .. '##probs') then S.detailProbOpen = not open; open = not open end
  ImGui.SameLine()
  local total = 0
  for _, p in ipairs(list) do total = total + p.count end
  ImGui.TextColored(1, .42, .35, 1, ('Problems (red text in the MQ windows): %d'):format(total))
  if #list == 0 then ImGui.TextDisabled('   none in this fight'); return end
  local n = open and math.min(60, #list) or math.min(3, #list)
  table_('dpso_probs', 3, function()
    ImGui.TableSetupColumn('Times', 0, 0.6); ImGui.TableSetupColumn('Toon', 0, 1.2); ImGui.TableSetupColumn('Problem', 0, 6)
    for k = 1, n do
      local p = list[k]
      ImGui.TableNextRow()
      ImGui.TableNextColumn(); textRight(p.count .. 'x')
      ImGui.TableNextColumn(); local c = color(tr.resolver:classify(p.toon).class); ImGui.TextColored(c[1], c[2], c[3], 1, p.toon)
      ImGui.TableNextColumn(); ImGui.TextColored(1, .55, .5, 1, p.text)
      if ImGui.IsItemHovered() then tooltip(('%s\nfirst %s, last %s'):format(p.text, os.date('%H:%M:%S', p.firstT), os.date('%H:%M:%S', p.lastT))) end
    end
  end)
  if not open and #list > 3 then ImGui.TextDisabled(('   + to see all %d kinds'):format(#list)) end
end

-- the ini check of the battle: what in each toon's E3 ini looked wrong in it, with why and what to do. Folded: the counts and the
-- first three. With +: every one, by toon.
local SEV = { problem = { 1, .45, .35, 'Problem' }, check = { 1, .82, .35, 'Check' }, idea = { .6, .75, 1, 'Idea' } }
local function iniSection(S, sh)
  local list = sh.ini or {}
  ImGui.Separator()
  local open = S.detailIniOpen == true
  if ImGui.SmallButton((open and '-' or '+') .. '##inicheck') then S.detailIniOpen = not open; open = not open end
  ImGui.SameLine()
  local n = { problem = 0, check = 0, idea = 0 }
  for _, x in ipairs(list) do n[x.severity] = (n[x.severity] or 0) + 1 end
  ImGui.TextColored(.95, .78, .42, 1, ('Ini check (this battle): %d problems, %d to check, %d ideas'):format(n.problem, n.check, n.idea))
  if #list == 0 then
    ImGui.TextDisabled('   nothing found' .. ((S.cfg.helpers and '') or ' (tick "Helpers" so each bot reads its own ini, with its items and gems)'))
    return
  end
  local shown, lastToon = 0, nil
  if open then   -- opened up: by toon, the worst first within each
    local rank = { problem = 1, check = 2, idea = 3 }
    local l2 = {}
    for _, x in ipairs(list) do l2[#l2 + 1] = x end
    table.sort(l2, function(a, b) if a.toon == b.toon then return (rank[a.severity] or 9) < (rank[b.severity] or 9) end return a.toon < b.toon end)
    list = l2
  end
  for _, x in ipairs(list) do
    if not open and shown >= 3 then break end
    shown = shown + 1
    if open and x.toon ~= lastToon then
      lastToon = x.toon
      ImGui.Text('  ' .. x.toon .. ((x.source == 'helper') and '' or '   (ini read from the Config folder)'))
    end
    local c = SEV[x.severity] or SEV.idea
    ImGui.TextColored(c[1], c[2], c[3], 1, ('    %s%s: %s'):format(open and '' or (x.toon .. ' '), c[4], x.title))
    ImGui.TextDisabled('       ' .. x.why)
    if x.suggest then ImGui.TextColored(.45, .9, .55, 1, '       Suggestion: ' .. x.suggest) end
    if x.line then ImGui.TextColored(.85, .75, .45, 1, '       ' .. x.line) end
  end
  if not open and #list > 3 then ImGui.TextDisabled(('   + to see all %d, by toon'):format(#list)) end
end

-- the mobs' part of the fight detail: one line for all of them, and with + every mob: who it hit, how hard, with what
local function mobSection(S, sh)
  local tr, inc = S.tracker, sh.inc
  ImGui.Separator()
  local open = S.detailMobsOpen == true
  if ImGui.SmallButton((open and '-' or '+') .. '##mobs') then S.detailMobsOpen = not open; open = not open end
  ImGui.SameLine()
  local what = (sh.which == 'all') and 'Mob damage to you' or ((sh.which == 'bosses') and 'Boss damage to you' or (sh.label .. "'s damage to you"))
  ImGui.TextColored(MOBS_RGB[1], MOBS_RGB[2], MOBS_RGB[3], 1, what)
  ImGui.SameLine()
  ImGui.Text(('%s  %s dps  %d hits  biggest %s'):format(tr.short(inc.total), tr.short(inc.total / math.max(1, sh.dur)), inc.hits, tr.short(inc.max)))
  if not open then
    ImGui.TextDisabled(inc.hits > 0 and '   + to look at each mob: who it hit, how hard, and with what' or '   nothing hit you')
    return
  end
  for i, m in ipairs(inc.mobs) do
    local c = m.boss and BOSS_RGB or MOBS_RGB
    ImGui.TextColored(c[1], c[2], c[3], 1, ('   %s%s'):format(m.name, m.boss and '  [boss]' or ''))
    ImGui.SameLine()
    local act = math.max(1, (m.lastT or 0) - (m.firstT or 0) + 1)
    ImGui.Text(('%s  %s dps  %d hits  %d%% crits  biggest %s'):format(tr.short(m.total), tr.short(m.total / act), m.hits, m.hits > 0 and math.floor(100 * m.crits / m.hits + 0.5) or 0, tr.short(m.max)))
    if m.name ~= tr.UNNAMED_MOB then
      ImGui.SameLine()
      if ImGui.SmallButton((m.boss and 'not a boss' or 'mark as boss') .. '##boss' .. i) then tr:markBoss(m.name, not m.boss); S.hooks.save() end
    end
    local hit = {}
    for _, v in pairs(m.byTarget) do hit[#hit + 1] = v end
    table.sort(hit, function(a, b) return a.total > b.total end)
    local parts = {}
    for _, v in ipairs(hit) do parts[#parts + 1] = ('%s %s (%d hits, biggest %s)'):format(v.name, tr.short(v.total), v.hits, tr.short(v.max)) end
    ImGui.TextDisabled('      Hit: ' .. table.concat(parts, ', '))
    local abs = {}
    for _, a in pairs(m.ab) do abs[#abs + 1] = a end
    table.sort(abs, function(a, b) return a.total > b.total end)
    if #abs > 0 then table_('dpso_mob' .. i, 6, function()
      ImGui.TableSetupColumn('Attack', 0, 4)
      for _, h in ipairs({ 'Damage', '%', 'Hits', 'Max', 'Crit' }) do ImGui.TableSetupColumn(h, 0, 1) end
      ImGui.TableNextRow(); ImGui.TableNextColumn(); ImGui.TextDisabled('      Attack')
      for _, h in ipairs({ 'Damage', '%', 'Hits', 'Max', 'Crit' }) do ImGui.TableNextColumn(); textRight(h, true) end
      for _, a in ipairs(abs) do
        ImGui.TableNextRow()
        ImGui.TableNextColumn(); ImGui.Text('      ' .. a.name)
        ImGui.TableNextColumn(); textRight(tr.short(a.total))
        ImGui.TableNextColumn(); textRight(('%d%%'):format(m.total > 0 and math.floor(100 * a.total / m.total + 0.5) or 0))
        ImGui.TableNextColumn(); textRight(tostring(a.hits))
        ImGui.TableNextColumn(); textRight(tr.short(a.max))
        ImGui.TableNextColumn(); textRight(('%d%%'):format(a.hits > 0 and math.floor(100 * a.crits / a.hits + 0.5) or 0))
      end
    end) end
  end
end

-- why, in words: "1 moving, 2 hit or other"
local function whyText(by)
  local parts = {}
  if by.purpose > 0 then parts[#parts + 1] = by.purpose .. ' on purpose' end
  if by.stunned > 0 then parts[#parts + 1] = by.stunned .. ' stunned' end
  if by.moving > 0 then parts[#parts + 1] = by.moving .. ' moving' end
  if by.other > 0 then parts[#parts + 1] = by.other .. ' hit or other' end
  if by.unknown > 0 then parts[#parts + 1] = by.unknown .. ' cause unknown' end
  return table.concat(parts, ', ')
end
W.whyText = whyText

-- "Light of Piety 2 (1 moving, 1 hit or other), Ward of Tunare 1 (on purpose); fizzled: Light of Piety 1"
function W.castSpellsText(c)
  local ip, fp = {}, {}
  for _, s in ipairs(c.spells or {}) do
    if s.interrupts > 0 then ip[#ip + 1] = ('%s %d (%s)'):format(s.name, s.interrupts, whyText(s.by)) end
    if s.fizzles > 0 then fp[#fp + 1] = ('%s %d'):format(s.name, s.fizzles) end
  end
  local out = {}
  if #ip > 0 then out[#out + 1] = 'Interrupted: ' .. table.concat(ip, ', ') end
  if #fp > 0 then out[#out + 1] = 'Fizzled: ' .. table.concat(fp, ', ') end
  return table.concat(out, ';  ')
end

-- "interrupted 5 times (2 on purpose, 1 stunned, 1 moving, 1 hit or other), fizzled 2"
function W.castText(c)
  local parts = {}
  local by = c.by
  if by.purpose > 0 then parts[#parts + 1] = by.purpose .. ' on purpose' end
  if by.stunned > 0 then parts[#parts + 1] = by.stunned .. ' stunned' end
  if by.moving > 0 then parts[#parts + 1] = by.moving .. ' moving' end
  if by.other > 0 then parts[#parts + 1] = by.other .. ' hit or other' end
  if by.unknown > 0 then parts[#parts + 1] = by.unknown .. ' cause unknown' end
  local s = ('Casting: interrupted %d time%s'):format(c.interrupts, c.interrupts == 1 and '' or 's')
  if #parts > 0 then s = s .. ' (' .. table.concat(parts, ', ') .. ')' end
  s = s .. (', fizzled %d time%s'):format(c.fizzles, c.fizzles == 1 and '' or 's')
  if by.unknown > 0 then s = s .. '  - its helper can tell the cause (Helpers box)' end
  return s
end

-- the game window's area (for Maximize)
local function screen()
  local ok, vp = pcall(ImGui.GetMainViewport)
  if ok and vp then
    local ok2, x, y, w, h = pcall(function() return vp.Pos.x, vp.Pos.y, vp.Size.x, vp.Size.y end)
    if ok2 and type(w) == 'number' and w > 200 then return x, y, w, h end
  end
  return 0, 0, 1600, 900
end

-- Maximize / Minimize / Restore for the fight detail. cfg.detailView: 'normal', 'max' (fills the game window) or 'min' (one line)
local function detailButtons(S)
  local cfg = S.cfg
  local function set(v)
    if cfg.detailView == 'normal' and S.detailRect then cfg.detailRect = S.detailRect end   -- remember the normal size to come back to
    cfg.detailView = v; S.detailApply = true; S.hooks.save()
  end
  if cfg.detailView ~= 'min' then if ImGui.SmallButton('Minimize') then set('min') end; ImGui.SameLine() end
  if cfg.detailView ~= 'max' then if ImGui.SmallButton('Maximize') then set('max') end; ImGui.SameLine() end
  if cfg.detailView ~= 'normal' then if ImGui.SmallButton('Restore') then set('normal') end; ImGui.SameLine() end
  -- Save: writes what the fight detail shows to  lua\dpsbotwatcher\Dumps\Fight details\<date time>  <fight>.txt
  if ImGui.SmallButton('Save') then S.hooks.saveDetail() end
  if ImGui.IsItemHovered() then tooltip('Save this fight detail to a text file in the "fight details" folder of the script,\nnamed with the date and time it was saved.') end
  ImGui.SameLine()
end

function W.detailWindow(S)
  local cfg, tr = S.cfg, S.tracker
  cfg.detailView = cfg.detailView or 'normal'
  local always = enum('ImGuiCond', 'Always')
  if S.winX and not S.detailPlaced then
    if cfg.detailView == 'normal' and not (cfg.detailRect and cfg.detailRect.x) then
      ImGui.SetNextWindowPos(S.winX + (S.winW or 300) + 6, S.winY + (S.showUnknown and 270 or 0), always)
      ImGui.SetNextWindowSize(560, 420, enum('ImGuiCond', 'FirstUseEver'))
    else S.detailApply = true end
    S.detailPlaced = true
  end
  if S.detailApply then
    S.detailApply = false
    local r = cfg.detailRect
    if r and not r.x then r = nil end
    if cfg.detailView == 'max' then
      local x, y, w, h = screen()
      ImGui.SetNextWindowPos(x + 10, y + 10, always); ImGui.SetNextWindowSize(w - 20, h - 20, always)
    elseif cfg.detailView == 'min' then
      if r then ImGui.SetNextWindowPos(r.x, r.y, always) end
      ImGui.SetNextWindowSize(420, 62, always)
    elseif r then
      ImGui.SetNextWindowPos(r.x, r.y, always); ImGui.SetNextWindowSize(r.w, r.h, always)
    end
  end
  ImGui.SetNextWindowBgAlpha(math.max(cfg.alpha, 0.85))
  local open, show = ImGui.Begin('Fight detail###dbw_detail', true, 0)
  if open == false then S.showDetail = false; S.detailPlaced = false end
  if show then
    -- while it is at its normal size, remember where it is and how big
    if cfg.detailView == 'normal' then
      local x, y = ImGui.GetWindowPos(); local w, h = ImGui.GetWindowSize()
      if type(x) == 'number' and type(w) == 'number' then S.detailRect = { x = math.floor(x), y = math.floor(y), w = math.floor(w), h = math.floor(h) } end
    end
    local ok, err = pcall(function()
      detailButtons(S)
      if S.savedMsg and os.clock() - S.savedMsg.at < 6 then
        ImGui.NewLine()
        if S.savedMsg.ok then ImGui.TextColored(.4, 1, .4, 1, S.savedMsg.text) else ImGui.TextColored(1, .5, .3, 1, S.savedMsg.text) end
      end
      if cfg.detailView == 'min' then
        -- minimized: one line, the fight and the group's numbers
        local f = tr.cur or tr.history[1]
        if not f then ImGui.TextDisabled('No fight yet.'); return end
        local rr, dur = tr:rows(f, cfg.timeMode)
        local g = 0; for _, r in ipairs(rr) do if r.cat == 'group' or r.cat == 'unknown' then g = g + r.total end end
        ImGui.Text(('%s%s  %s  group %s (%s dps)'):format(tr.cur and '' or 'last: ', clock(dur), (f.name or ((f.mobCount or 0) > 1 and (f.mobCount .. ' mobs')) or (f.lastMob and f.lastMob.name) or 'fight'):sub(1, 24), tr.short(g), tr.short(g / dur)))
        return
      end
      ImGui.NewLine()
      -- the fight going on now (or the last one), even when the main window is closed or folded - or one you picked
      local f = W.pickedFight(S)
      if not f then ImGui.TextDisabled('No fight yet.'); return end
      -- "Fight": the fights kept in memory (the last ones; older ones are in the autosaves folder)
      local fl = {}
      if tr.cur then fl[#fl + 1] = tr.cur end
      for _, h in ipairs(tr.history) do fl[#fl + 1] = h end
      local fItems, fIds, fCur = {}, {}, 1
      for k, x in ipairs(fl) do
        local nm = x.name or (((x.mobCount or 0) > 1) and (x.mobCount .. ' mobs')) or (x.lastMob and x.lastMob.name) or 'fight'
        fItems[k] = ('%s  %s  %s%s'):format(os.date('%H:%M', x.startT), clock(tr.duration(x)), nm:sub(1, 28), (x == tr.cur) and '  (now)' or '')
        fIds[k] = x.id
        if x == f then fCur = k end
      end
      ImGui.SetNextItemWidth(300)
      local fp = ImGui.Combo('Fight##dpso_fightpick', fCur, fItems, #fItems)
      if type(fp) == 'number' and fIds[fp] and fp ~= fCur then
        S.detailPick = (fp == 1) and nil or fIds[fp]      -- the first one is "the latest": it follows new fights
        f = W.pickedFight(S)
      end
      -- a new fight began: start the detail over (all toons open, all mobs, back at the top)
      if S.detailFight ~= f.id then
        local first = S.detailFight == nil
        S.detailFight, S.detailOpen, S.detailSel = f.id, {}, nil
        if not first then pcall(ImGui.SetScrollY, 0); S.newFightAt = os.clock() end
      end
      -- "Show": all mobs (or your target with Per mob), every boss, or one mob
      local choices = tr:mobChoices(f)
      local items, keys = { cfg.perMob and 'Your target ("Per mob")' or ('All mobs (%d)'):format(#choices) }, { 'follow' }
      local nb = 0; for _, c in ipairs(choices) do if c.boss then nb = nb + 1 end end
      if nb > 0 then items[#items + 1] = ('Bosses (%d)'):format(nb); keys[#keys + 1] = 'bosses' end
      for _, c in ipairs(choices) do items[#items + 1] = c.name .. (c.boss and '  [boss]' or '') .. (c.count > 1 and ('  x' .. c.count) or ''); keys[#keys + 1] = c.name end
      local curSel = 1
      for k, key in ipairs(keys) do if key == (S.detailSel or 'follow') then curSel = k end end
      if curSel == 1 then S.detailSel = nil end
      ImGui.SetNextItemWidth(260)
      local pick = ImGui.Combo('Show##dpso_detailsel', curSel, items, #items)
      if type(pick) == 'number' and keys[pick] and pick ~= curSel then S.detailSel = (keys[pick] ~= 'follow') and keys[pick] or nil end
      local sh = W.detailData(S)
      local rec = sh.rec
      if S.newFightAt and os.clock() - S.newFightAt < 3 then ImGui.TextColored(.4, 1, .4, 1, 'New fight') ; ImGui.SameLine() end
      local title = sh.label or f.name or (((f.mobCount or 0) > 1) and ('%d mobs'):format(f.mobCount)) or (f.lastMob and f.lastMob.name) or 'Fight'
      ImGui.Text(('%s%s, %s long, group %s (%s dps)'):format(sh.live and '' or 'Last fight: ', title, clock(sh.dur), tr.short(sh.group), tr.short(sh.group / sh.dur)))
      ImGui.TextDisabled((sh.which == 'bosses') and 'Every boss of the fight.' or (sh.perMob and ('Only ' .. tostring(sh.label) .. ((rec.count or 1) > 1 and (' (all ' .. rec.count .. ' of them)') or '') .. '.') or 'Every mob of the fight until combat ended.'))
      S.detailOpen = S.detailOpen or {}
      if ImGui.SmallButton('Open all') then for _, r in ipairs(sh.people) do S.detailOpen[r.name] = true end end
      ImGui.SameLine()
      if ImGui.SmallButton('Close all') then for _, r in ipairs(sh.people) do S.detailOpen[r.name] = false end end
      local list = {}
      for _, r in ipairs(sh.people) do list[#list + 1] = r end
      table.sort(list, function(a, b) return a.total > b.total end)
      for i, r in ipairs(list) do
        ImGui.Separator()
        local isOpen = S.detailOpen[r.name] ~= false
        if ImGui.SmallButton((isOpen and '-' or '+') .. '##d' .. i) then S.detailOpen[r.name] = not isOpen; isOpen = not isOpen end
        ImGui.SameLine()
        local c = (r.cat == 'unknown') and UNKNOWN_RGB or color(r.class)
        ImGui.TextColored(c[1], c[2], c[3], 1, ('%s%s'):format(r.name, r.class and (' (' .. r.class .. ')') or ''))
        ImGui.SameLine()
        ImGui.Text(('%s  %s dps  %d%% of group'):format(tr.short(r.total), tr.short(r.dps), sh.group > 0 and math.floor(100 * r.total / sh.group + 0.5) or 0))
        ImGui.TextDisabled(('   %d hits, %d%% crits, biggest %s, active %s of %s'):format(r.hits, math.floor(r.critPct + 0.5), tr.short(r.max), clock(r.active), clock(sh.dur)))
        -- healing, and interrupts / fizzles (whole fight)
        local h = r.heal
        if h then
          ImGui.TextColored(.45, .9, .55, 1, ('   Healed %s   %s hps   %d heal%s   biggest %s'):format(tr.short(h.total), tr.short(h.total / math.max(1, sh.fightDur or sh.dur)), h.count, h.count == 1 and '' or 's', tr.short(h.max)))
          local tl = {}
          for n, v in pairs(h.byTarget) do tl[#tl + 1] = { n, v } end
          table.sort(tl, function(a, b) return a[2] > b[2] end)
          local tp = {}
          for k = 1, math.min(5, #tl) do tp[#tp + 1] = ('%s %s'):format(tl[k][1], tr.short(tl[k][2])) end
          ImGui.TextDisabled('      on ' .. table.concat(tp, ', '))
        end
        if r.castText then
          ImGui.TextDisabled('   ' .. r.castText)
          if r.castSpells and r.castSpells ~= '' then ImGui.TextColored(.85, .75, .45, 1, '      ' .. r.castSpells) end
        end
        -- opened up: each interrupted or fizzled spell, how often, why, and when
        if isOpen and r.cast and #(r.cast.spells or {}) > 0 then
          table_('dpso_cast' .. i, 5, function()
            ImGui.TableSetupColumn('Spell', 0, 3); ImGui.TableSetupColumn('Interrupted', 0, 1); ImGui.TableSetupColumn('Fizzled', 0, 1)
            ImGui.TableSetupColumn('Why', 0, 3); ImGui.TableSetupColumn('When', 0, 2)
            ImGui.TableNextRow(); ImGui.TableNextColumn(); ImGui.TextDisabled('Interrupted / fizzled spell')
            ImGui.TableNextColumn(); textRight('Interrupted', true); ImGui.TableNextColumn(); textRight('Fizzled', true)
            ImGui.TableNextColumn(); ImGui.TextDisabled('Why'); ImGui.TableNextColumn(); ImGui.TextDisabled('When')
            for _, x in ipairs(r.cast.spells) do
              ImGui.TableNextRow()
              ImGui.TableNextColumn(); ImGui.TextColored(.85, .75, .45, 1, x.name)
              ImGui.TableNextColumn(); textRight(tostring(x.interrupts))
              ImGui.TableNextColumn(); textRight(tostring(x.fizzles))
              ImGui.TableNextColumn(); ImGui.Text(whyText(x.by))
              local tl = {}
              for k = 1, math.min(4, #x.times) do tl[#tl + 1] = os.date('%H:%M:%S', x.times[k]) end
              ImGui.TableNextColumn(); ImGui.TextDisabled(table.concat(tl, ' ') .. ((#x.times > 4) and ' ...' or ''))
            end
          end)
        end
        if isOpen and h then
          local sp = {}
          for _, x in pairs(h.bySpell) do sp[#sp + 1] = x end
          table.sort(sp, function(a, b) return a.total > b.total end)
          table_('dpso_heal' .. i, 6, function()
            ImGui.TableSetupColumn('Heal', 0, 4)
            for _, hd in ipairs({ 'Healed', '%', 'Heals', 'Avg', 'Max' }) do ImGui.TableSetupColumn(hd, 0, 1) end
            ImGui.TableNextRow(); ImGui.TableNextColumn(); ImGui.TextDisabled('Heal')
            for _, hd in ipairs({ 'Healed', '%', 'Heals', 'Avg', 'Max' }) do ImGui.TableNextColumn(); textRight(hd, true) end
            for _, x in ipairs(sp) do
              ImGui.TableNextRow()
              ImGui.TableNextColumn(); ImGui.TextColored(.45, .9, .55, 1, x.name)
              ImGui.TableNextColumn(); textRight(tr.short(x.total))
              ImGui.TableNextColumn(); textRight(('%d%%'):format(h.total > 0 and math.floor(100 * x.total / h.total + 0.5) or 0))
              ImGui.TableNextColumn(); textRight(tostring(x.count))
              ImGui.TableNextColumn(); textRight(tr.short(x.total / math.max(1, x.count)))
              ImGui.TableNextColumn(); textRight(tr.short(x.max))
            end
          end)
        end
        if isOpen and r.ab then
          local abs = {}
          for _, a in pairs(r.ab) do if a.total > 0 then abs[#abs + 1] = a end end
          table.sort(abs, function(a, b) return a.total > b.total end)
          if #abs > 0 then table_('dpso_ab' .. i, 7, function()
            ImGui.TableSetupColumn('Ability', 0, 4)
            for _, h in ipairs({ 'Damage', '%', 'Hits', 'Avg', 'Max', 'Crit' }) do ImGui.TableSetupColumn(h, 0, 1) end
            ImGui.TableNextRow()
            ImGui.TableNextColumn(); ImGui.TextDisabled('Ability')
            for _, h in ipairs({ 'Damage', '%', 'Hits', 'Avg', 'Max', 'Crit' }) do ImGui.TableNextColumn(); textRight(h, true) end
            for _, a in ipairs(abs) do
              ImGui.TableNextRow()
              ImGui.TableNextColumn(); ImGui.Text(a.name)
              ImGui.TableNextColumn(); textRight(tr.short(a.total))
              ImGui.TableNextColumn(); textRight(('%d%%'):format(r.total > 0 and math.floor(100 * a.total / r.total + 0.5) or 0))
              ImGui.TableNextColumn(); textRight(tostring(a.hits))
              ImGui.TableNextColumn(); textRight(tr.short(a.total / math.max(1, a.hits)))
              ImGui.TableNextColumn(); textRight(tr.short(a.max))
              ImGui.TableNextColumn(); textRight(('%d%%'):format(a.hits > 0 and math.floor(100 * a.crits / a.hits + 0.5) or 0))
            end
          end) end
        end
      end
      mobSection(S, sh)
      problemSection(S, sh)
      iniSection(S, sh)
    end)
    if not ok then W.fail(S, err) end
  end
  ImGui.End()
end

-- the unknown list: every source of Unknown damage in the current (or last) fight, with a button per toon to give it to
function W.unknownWindow(S)
  local cfg, tr = S.cfg, S.tracker
  if S.winX and not S.unknownPlaced then
    ImGui.SetNextWindowPos(S.winX + (S.winW or 300) + 6, S.winY, enum('ImGuiCond', 'Always'))
    ImGui.SetNextWindowSize(600, 380, enum('ImGuiCond', 'FirstUseEver'))
    S.unknownPlaced = true
  end
  ImGui.SetNextWindowBgAlpha(math.max(cfg.alpha, 0.85))
  local open, show = ImGui.Begin('Unknown damage###dbw_unknown', true, 0)
  if open == false then S.showUnknown = false; S.unknownPlaced = false end
  if show then
    local ok, err = pcall(function()
      local f = tr.cur or tr.history[1]
      if S.dsMsg then ImGui.TextColored(.45, 1, .45, 1, S.dsMsg) end
      ImGui.TextDisabled(f and ((tr.cur and 'This fight' or 'Last fight') .. ' (the list starts over with every fight). Press a toon to give that damage to it, now and from now on.') or 'No fight yet.')
      if f and #f.unknownOrder > 0 then
        local toons = {}
        S.resolver:refreshGroup()
        for n in pairs(S.resolver.group) do toons[#toons + 1] = n end
        table.sort(toons)
        local list = {}
        for _, k in ipairs(f.unknownOrder) do if f.unknowns[k] then list[#list + 1] = f.unknowns[k] end end
        table.sort(list, function(a, b) return a.total > b.total end)
        S.unkOpen = S.unkOpen or {}
        for i, u in ipairs(list) do
          local g = GUESS[u.guess] or GUESS.maybe
          local open = S.unkOpen[u.key] ~= false
          ImGui.Separator()
          if ImGui.SmallButton((open and '-' or '+') .. '##uo' .. i) then S.unkOpen[u.key] = not open; open = not open end
          ImGui.SameLine()
          ImGui.TextColored(g.rgb[1], g.rgb[2], g.rgb[3], 1, ('%s   %s in %d hits'):format(u.key, tr.short(u.total), u.hits))
          ImGui.TextDisabled('    ' .. g.text)
          -- the Lua's best guess, and why
          local bg = tr:bestGuess(u)
          if bg and bg.name then
            local c = (bg.sure or 0) >= 0.5 and { .45, 1, .45 } or { .95, .85, .35 }
            ImGui.TextColored(c[1], c[2], c[3], 1, ('    Best guess: %s%s'):format(bg.name, bg.outside and ' (outside your group)' or ''))
            ImGui.TextDisabled('      ' .. bg.why)
          elseif bg then
            ImGui.TextColored(.8, .8, .8, 1, '    Best guess: none')
            ImGui.TextDisabled('      ' .. bg.why)
          end
          if open then
            -- what the script saw: when, which mobs, how, and the last lines themselves
            local function top(t, n)
              local l = {}
              for k, v in pairs(t or {}) do l[#l + 1] = { k, v } end
              table.sort(l, function(a, b) return a[2] > b[2] end)
              local o = {}
              for j = 1, math.min(n, #l) do o[#o + 1] = ('%s (%d)'):format(l[j][1], l[j][2]) end
              return table.concat(o, ', ')
            end
            ImGui.TextDisabled(('    Seen %s to %s, hitting %s'):format(os.date('%H:%M:%S', u.firstT), os.date('%H:%M:%S', u.lastT), top(u.targets, 3)))
            ImGui.TextDisabled('    As ' .. top(u.abilities, 4))
            -- the damage-shield check: the same amount every time, right after a mob hit one of you
            ImGui.TextDisabled('    Amounts: ' .. top(u.amounts, 4))
            local dsN = 0; for _, n in pairs(u.ds or {}) do dsN = dsN + n end
            if u.guess == 'spell' then
              ImGui.TextDisabled(('    In the same second a mob hit one of you: %s'):format(dsN > 0 and (top(u.ds, 3) .. (' - %d of %d hits'):format(dsN, u.hits)) or ('none of its %d hits'):format(u.hits)))
            end
            if u.samples and #u.samples > 0 then
              ImGui.TextDisabled('    What the log said:')
              for _, sm in ipairs(u.samples) do ImGui.Text(('      %s  %s'):format(os.date('%H:%M:%S', sm.t), sm.text)) end
            end
          end
          if bg and bg.ds and not cfg.dsAuto then
            if ImGui.SmallButton(('Yes, it is %s\'s damage shield##ds%d'):format(bg.name, i)) then
              local moved = tr:confirmDS(u); S.hooks.save()
              S.dsMsg = ('%d hits moved to %s as Damage Shield; from now on such hits count for whoever the mob just hit.'):format(moved, bg.name)
            end
            if ImGui.IsItemHovered() then tooltip('Moves these hits to ' .. bg.name .. ' as "Damage Shield", and from now on counts every\nno-caster hit that comes right after a mob hit one of you for that toon.\n(Options > Counting > Damage shields, or /dbw ds, turns it off again.)') end
          end
          ImGui.Text('    Give to:')
          for _, n in ipairs(toons) do
            ImGui.SameLine()
            local isGuess = bg and bg.name == n
            if ImGui.SmallButton((isGuess and (n .. ' (guess)') or n) .. '##u' .. i) then tr:assign(u.key, n); S.hooks.save() end
          end
        end
        ImGui.Separator()
        for _, k in ipairs({ 'outside', 'maybe', 'pet', 'spell' }) do local g = GUESS[k]; ImGui.TextColored(g.rgb[1], g.rgb[2], g.rgb[3], 1, '  ' .. g.text) end
      elseif f then
        ImGui.Text('Nothing unknown in this fight.')
      end
      local given = {}
      for k, n in pairs(cfg.assign or {}) do given[#given + 1] = { k, n } end
      if #given > 0 then
        table.sort(given, function(a, b) return a[1] < b[1] end)
        ImGui.Separator()
        ImGui.Text('Given to a toon (kept until you forget them):')
        for i, g in ipairs(given) do
          ImGui.Text(('  %s  ->  %s'):format(g[1], g[2])); ImGui.SameLine()
          if ImGui.SmallButton('forget##a' .. i) then cfg.assign[g[1]] = nil; S.hooks.save() end
        end
        if ImGui.SmallButton('Forget all') then cfg.assign = {}; S.hooks.save() end
      end
    end)
    if not ok then W.fail(S, err) end
  end
  ImGui.End()
end

return W
