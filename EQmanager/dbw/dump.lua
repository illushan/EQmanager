-- dump.lua : one toon's dump, in the same layout as the old claudedump files (so they read the same), with more in it:
-- gems, spell book, discs, AAs (rank, effect, reuse), every item with an effect (where it is, click, worn, focus,
-- description), each clicky's cast time, recast and timer group (items on one timer group block each other), buffs,
-- songs, stats, progress and money, skills, what is equipped (stats and augs), everything in the bags, the bank, gems in
-- detail (mana, cast time, recast, target), buffs with time left, the group and its roles, MacroQuest's build, plugins
-- and running Lua scripts, location, and the pet. Written by the bot watcher on every toon to  Dumps\<Toon> dump.txt  when it starts and every 30 minutes.
local mq = require('mq')
local D = {}

local function safe(f) local ok, v = pcall(f); if ok then return v end; return nil end
local function str(v) if v == nil or v == 'NULL' then return nil end; return tostring(v) end
local function yield(i) if i % 1500 == 0 then mq.delay(1) end end      -- long loops give the game a frame now and then

local function itemLine(it, where)
  local name = str(safe(function() return it.Name() end))
  if not name then return nil end
  local click = str(safe(function() return it.Clicky.Spell.Name() end))
  local worn = str(safe(function() return it.Worn.Spell.Name() end))
  local focus = str(safe(function() return it.Focus.Spell.Name() end))
  if not (click or worn or focus) then return nil end
  local desc = click and str(safe(function() return it.Clicky.Spell.Description() end)) or ''
  desc = (desc or ''):gsub('[\r\n]+', ' ')
  if #desc > 250 then desc = desc:sub(1, 247) .. '...' end
  local line = ('%s | %s | %s | %s | %s | %s'):format(name, where, click or '-', worn or '-', focus or '-', desc)
  local timer
  if click then
    local cast = safe(function() return it.Clicky.CastTime() end)
    local recast = safe(function() return it.Clicky.RecastTime() end)
    local rtype = safe(function() return it.Clicky.RecastType() end)
    local tid = safe(function() return it.Clicky.TimerID() end)
    local ready = safe(function() return it.TimerReady() end)
    local charges = safe(function() return it.Charges() end)
    timer = ('%s | %s | cast %s | recast %s | timer group %s | timer id %s | ready in %s | charges %s'):format(name, click, tostring(cast or '?'), tostring(recast or '?'),
      tostring(rtype or '?'), tostring(tid or '?'), tostring(ready or '?'), tostring(charges or '?'))
  end
  return line, timer
end

-- returns the text of the dump
function D.text()
  local Me = mq.TLO.Me
  local out = {}
  local function A(s) out[#out + 1] = s or '' end
  A('Character: ' .. tostring(safe(function() return Me.CleanName() end) or '?'))
  A(('Class: %s   Level: %s'):format(tostring(safe(function() return Me.Class.Name() end) or '?'), tostring(safe(function() return Me.Level() end) or '?')))
  A('AA points spent: ' .. tostring(safe(function() return Me.AAPointsSpent() end) or '?'))
  A('Dumped: ' .. os.date('%Y-%m-%d %H:%M'))
  A('')
  A('== MEMORIZED GEMS ==')
  for g = 1, 14 do local n = str(safe(function() return Me.Gem(g).Name() end)); if n then A(('Gem %d: %s'):format(g, n)) end end
  A('')
  A('== SPELLBOOK ==')
  for i = 1, 1120 do local n = str(safe(function() return Me.Book(i)() end)); if n and n ~= '' then A(n) end; yield(i) end
  A('')
  A('== DISCIPLINES / COMBAT ABILITIES ==')
  for i = 1, 300 do local n = str(safe(function() return Me.CombatAbility(i)() end)); if n and n ~= '' then A(n) end end
  A('')
  A('== ALT ABILITIES OWNED (name | rank | spell effect | reuse seconds) ==')
  for id = 1, 25000 do
    local aa = Me.AltAbility(id)
    local n = str(safe(function() return aa.Name() end))
    if n then
      A(('%s | %s | %s | %s'):format(n, tostring(safe(function() return aa.Rank() end) or '?'), str(safe(function() return aa.Spell.Name() end)) or '-',
        tostring(safe(function() return aa.ReuseTime() end) or 0)))
    end
    yield(id)
  end
  A('')
  A('== ITEMS WITH EFFECTS (item | where | click effect | worn effect | focus | click description) ==')
  local timers = {}
  for slot = 0, 22 do
    local it = Me.Inventory(slot)
    local l, tm = itemLine(it, 'slot ' .. slot)
    if l then A(l) end
    if tm then timers[#timers + 1] = tm end
  end
  for b = 1, 10 do
    local bag = Me.Inventory('pack' .. b)
    local size = safe(function() return bag.Container() end) or 0
    if size > 0 then
      for s = 1, size do
        local l, tm = itemLine(bag.Item(s), ('bag %d slot %d'):format(b, s))
        if l then A(l) end
        if tm then timers[#timers + 1] = tm end
      end
    else
      local l, tm = itemLine(bag, 'bag slot ' .. b)
      if l then A(l) end
      if tm then timers[#timers + 1] = tm end
    end
  end
  A('')
  A('== CURRENT BUFFS ==')
  for i = 1, 42 do local n = str(safe(function() return Me.Buff(i).Name() end)); if n then A(n) end end
  A('== CURRENT SONGS ==')
  for i = 1, 30 do local n = str(safe(function() return Me.Song(i).Name() end)); if n then A(n) end end
  A('')
  -- more than the old claudedump had
  A('== ITEM CLICK TIMERS (item | click | cast time | recast | timer group: items in one group share a timer | timer id | ready in seconds | charges) ==')
  for _, l in ipairs(timers) do A(l) end
  A('')
  A('== STATS ==')
  local function stat(label, f) A(('%s: %s'):format(label, tostring(safe(f) or '?'))) end
  stat('HP', function() return Me.MaxHPs() end); stat('Mana', function() return Me.MaxMana() end); stat('Endurance', function() return Me.MaxEndurance() end)
  stat('AC', function() return Me.AC() end); stat('Attack', function() return Me.ATK() end); stat('Haste', function() return Me.Haste() end)
  stat('Unspent AA', function() return Me.AAPoints() end)
  stat('Resists (magic/fire/cold/poison/disease/corruption)', function()
    return ('%s/%s/%s/%s/%s/%s'):format(Me.svMagic(), Me.svFire(), Me.svCold(), Me.svPoison(), Me.svDisease(), Me.svCorruption()) end)
  stat('Zone', function() return mq.TLO.Zone.Name() end)
  -- everything else worth knowing later
  A('')
  A('== PROGRESS AND MONEY ==')
  stat('Level', function() return Me.Level() end); stat('Experience %', function() return Me.PctExp() end); stat('AA experience %', function() return Me.PctAAExp() end)
  stat('AA points (unspent / spent / total)', function() return ('%s / %s / %s'):format(Me.AAPoints(), Me.AAPointsSpent(), Me.AAPointsTotal()) end)
  stat('Platinum (on you)', function() return Me.Platinum() end)
  stat('Radiant / Ebon crystals', function() return ('%s / %s'):format(Me.RadiantCrystals(), Me.EbonCrystals()) end)
  for _, cur in ipairs({ "Winter's Gratitude" }) do stat(cur, function() return Me.AltCurrency(cur)() end) end
  A('')
  A('== SKILLS (name | value | cap) ==')
  for id = 0, 100 do
    local n = str(safe(function() return mq.TLO.Skill(id).Name() end))
    if n then
      local v = safe(function() return Me.Skill(n)() end)
      if v and v > 0 then A(('%s | %s | %s'):format(n, tostring(v), tostring(safe(function() return Me.SkillCap(n)() end) or '?'))) end
    end
  end
  A('')
  A('== EQUIPPED (slot | item | AC | HP | mana | endurance | haste | damage/delay | augs) ==')
  for slot = 0, 22 do
    local it = Me.Inventory(slot)
    local n = str(safe(function() return it.Name() end))
    if n then
      local augs = {}
      for a = 1, 6 do local an = str(safe(function() return it.Item(a).Name() end)); if an then augs[#augs + 1] = an end end
      A(('%s | %s | %s | %s | %s | %s | %s | %s/%s | %s'):format(str(safe(function() return mq.TLO.InvSlot(slot).Name() end)) or ('slot ' .. slot), n,
        tostring(safe(function() return it.AC() end) or 0), tostring(safe(function() return it.HP() end) or 0), tostring(safe(function() return it.Mana() end) or 0),
        tostring(safe(function() return it.Endurance() end) or 0), tostring(safe(function() return it.Haste() end) or 0),
        tostring(safe(function() return it.Damage() end) or 0), tostring(safe(function() return it.ItemDelay() end) or 0), table.concat(augs, ', ')))
    end
  end
  A('')
  A('== EVERYTHING IN THE BAGS (where | item | count) ==')
  for b = 1, 10 do
    local bag = Me.Inventory('pack' .. b)
    local bn = str(safe(function() return bag.Name() end))
    local size = safe(function() return bag.Container() end) or 0
    if bn and size > 0 then
      for sl = 1, size do
        local it = bag.Item(sl)
        local n = str(safe(function() return it.Name() end))
        if n then A(('bag %d slot %d | %s | %s'):format(b, sl, n, tostring(safe(function() return it.Stack() end) or 1))) end
      end
    elseif bn then A(('bag slot %d | %s | %s'):format(b, bn, tostring(safe(function() return bag.Stack() end) or 1))) end
  end
  A('')
  A('== BANK (as the game last showed it) ==')
  for i = 1, 30 do
    local it = Me.Bank(i)
    local n = str(safe(function() return it.Name() end))
    if n then
      local size = safe(function() return it.Container() end) or 0
      A(('bank %d | %s%s'):format(i, n, size > 0 and (' (bag of ' .. size .. ')') or ''))
      for sl = 1, size do
        local x = it.Item(sl)
        local xn = str(safe(function() return x.Name() end))
        if xn then A(('   bank %d slot %d | %s | %s'):format(i, sl, xn, tostring(safe(function() return x.Stack() end) or 1))) end
      end
    end
  end
  A('')
  A('== GEMS IN DETAIL (gem | spell | level | mana | cast time | recast | target) ==')
  for g = 1, 14 do
    local sp = Me.Gem(g)
    local n = str(safe(function() return sp.Name() end))
    if n then
      A(('%d | %s | %s | %s | %s | %s | %s'):format(g, n, tostring(safe(function() return sp.Level() end) or '?'), tostring(safe(function() return sp.Mana() end) or '?'),
        tostring(safe(function() return sp.MyCastTime() end) or safe(function() return sp.CastTime() end) or '?'), tostring(safe(function() return sp.RecastTime() end) or '?'),
        tostring(safe(function() return sp.TargetType() end) or '?')))
    end
  end
  A('')
  A('== BUFFS AND SONGS WITH TIME LEFT (seconds) ==')
  for i = 1, 42 do
    local n = str(safe(function() return Me.Buff(i).Name() end))
    if n then A(('buff | %s | %s'):format(n, tostring(safe(function() return Me.Buff(i).Duration.TotalSeconds() end) or '?'))) end
  end
  for i = 1, 30 do
    local n = str(safe(function() return Me.Song(i).Name() end))
    if n then A(('song | %s | %s'):format(n, tostring(safe(function() return Me.Song(i).Duration.TotalSeconds() end) or '?'))) end
  end
  A('')
  A('== GROUP ==')
  for i = 0, 5 do
    local m = mq.TLO.Group.Member(i)
    local n = str(safe(function() return m.CleanName() end))
    if n then A(('%s | %s | level %s'):format(n, tostring(safe(function() return m.Class.Name() end) or '?'), tostring(safe(function() return m.Level() end) or '?'))) end
  end
  for _, role in ipairs({ 'MainTank', 'MainAssist', 'Puller' }) do
    local n = str(safe(function() return mq.TLO.Group[role].CleanName() end))
    if n then A(role .. ': ' .. n) end
  end
  A('')
  A('== MACROQUEST ON THIS TOON ==')
  stat('MacroQuest build', function() return mq.TLO.MacroQuest.BuildDate() end)
  local plugins = {}
  for i = 1, 120 do local n = str(safe(function() return mq.TLO.Plugin(i).Name() end)); if n then plugins[#plugins + 1] = n end end
  A('Plugins loaded: ' .. table.concat(plugins, ', '))
  local pids = str(safe(function() return mq.TLO.Lua.PIDs() end))
  if pids then
    local scripts = {}
    for pid in pids:gmatch('%d+') do
      local n = str(safe(function() return mq.TLO.Lua.Script(tonumber(pid)).Name() end))
      if n then scripts[#scripts + 1] = n .. ' (' .. tostring(safe(function() return mq.TLO.Lua.Script(tonumber(pid)).Status() end) or '?') .. ')' end
    end
    A('Lua scripts running: ' .. table.concat(scripts, ', '))
  end
  stat('Location', function() return ('%s  %.0f, %.0f, %.0f'):format(mq.TLO.Zone.ShortName(), Me.X(), Me.Y(), Me.Z()) end)
  local pet = str(safe(function() return Me.Pet.CleanName() end))
  A('')
  A('== PET ==')
  if pet then
    A(('%s, level %s, %s'):format(pet, tostring(safe(function() return Me.Pet.Level() end) or '?'), tostring(safe(function() return Me.Pet.Race.Name() end) or '?')))
    for i = 1, 30 do local n = str(safe(function() return Me.Pet.Buff(i)() end)); if n then A('  buff: ' .. n) end end
  else A('no pet') end
  return table.concat(out, '\n')
end

-- writes  <dir>\<Toon> dump.txt  (dir: the Dumps folder). Returns the path, or nil and why.
function D.write(dir, me)
  local ok, text = pcall(D.text)
  if not ok then return nil, tostring(text) end
  local path = dir .. '\\' .. tostring(me) .. ' dump.txt'
  local f, err = io.open(path .. '.tmp', 'wb')
  if not f then return nil, tostring(err) end
  f:write(text); f:close()
  os.remove(path)
  os.rename(path .. '.tmp', path)
  return path
end

return D
