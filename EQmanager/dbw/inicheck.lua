-- inicheck.lua : reads a toon's E3 ini (Config\e3 Bot Inis\<Name>_<Server>.ini) and, after a battle, lists what in it looks wrong for
-- that battle: lines that were never used, spells that kept being interrupted or fizzling, red-text problems that point at a line
-- (stacking, mana, range, a missing target), two combat spells fighting over one gem, and a toon that took the mobs' hits.
-- Each finding has a description and a suggestion. Nothing here touches the game or the screen.
local M = {}

-- ---- reading --------------------------------------------------------------------------------------------------------------------
local function trim(s) return (tostring(s or ''):gsub('^%s+', ''):gsub('%s+$', '')) end

-- the ini as sections of lines (E3 repeats keys, so every line is kept, in order)
function M.parse(text)
  local doc = { sections = {}, order = {} }
  local cur
  for raw in (tostring(text or '') .. '\n'):gmatch('([^\n]*)\n') do
    local l = trim(raw:gsub('\r', ''))
    if l ~= '' and not l:match('^;') and not l:match('^#') then
      local sec = l:match('^%[(.-)%]$')
      if sec then
        local key = sec:lower()
        cur = doc.sections[key]
        if not cur then cur = { name = sec, lines = {} }; doc.sections[key] = cur; doc.order[#doc.order + 1] = key end
      elseif cur then
        local k, v = l:match('^(.-)=(.*)$')
        if k then cur.lines[#cur.lines + 1] = { key = trim(k), value = trim(v), text = l } end
      end
    end
  end
  return doc
end

-- "Frostfall Boon/Gem|1/AfterSpell|Word of Reconstitution/Ifs|ManaOK" -> name, options (lower-case keys; flags are true)
function M.options(value)
  local parts = {}
  for p in (tostring(value or '') .. '/'):gmatch('([^/]*)/') do parts[#parts + 1] = trim(p) end
  local name, opt = parts[1] or '', {}
  for k = 2, #parts do
    local a, b = parts[k]:match('^(.-)|(.*)$')
    if a then opt[a:lower()] = b elseif parts[k] ~= '' then opt[parts[k]:lower()] = true end
  end
  return name, opt
end

-- the file of a toon: tries the names E3 uses (the server's short name, its full name, ...), or any "<Name>_*.ini" there
function M.find(configDir, name, server)
  if not configDir or not name then return nil end
  local sep = package.config:sub(1, 1)
  local dir = configDir:gsub('[/\\]+$', '') .. sep .. 'e3 Bot Inis'
  local cands = {}
  local sv = tostring(server or '')
  for _, v in ipairs({ sv:match('(%S+)$'), sv, (sv:gsub(' ', '')), (sv:gsub(' ', '_')) }) do
    if v and v ~= '' then cands[#cands + 1] = dir .. sep .. name .. '_' .. v .. '.ini' end
  end
  for _, p in ipairs(cands) do local h = io.open(p, 'r'); if h then h:close(); return p end end
  local ok, lfs = pcall(require, 'lfs')
  if ok and type(lfs) == 'table' and lfs.dir then
    local found
    pcall(function()
      for fn in lfs.dir(dir) do
        if not found and fn:lower():sub(1, #name + 1) == (name .. '_'):lower() and fn:lower():match('%.ini$') then found = dir .. sep .. fn end
      end
    end)
    return found
  end
  return nil
end

function M.read(path)
  local h = path and io.open(path, 'r')
  if not h then return nil end
  local text = h:read('*a')
  h:close()
  return text
end

-- the sections that matter for a battle, as plain rows (what a helper sends to the main window)
M.SECTIONS = { 'nukes', 'dots on assist', 'dots on command', 'debuffs', 'stuns', 'burn', 'melee abilities', 'heals', 'buffs',
  'life support', 'pets', 'ifs', 'assist settings', 'cures' }
function M.rows(doc)
  local out = {}
  for _, key in ipairs(M.SECTIONS) do
    local sec = doc.sections[key]
    for _, l in ipairs(sec and sec.lines or {}) do
      if #out < 600 then out[#out + 1] = { s = sec.name, k = l.key, v = l.value } end
    end
  end
  return out
end
function M.fromRows(rows)
  local doc = { sections = {}, order = {} }
  for _, r in ipairs(rows or {}) do
    local key = tostring(r.s):lower()
    local sec = doc.sections[key]
    if not sec then sec = { name = r.s, lines = {} }; doc.sections[key] = sec; doc.order[#doc.order + 1] = key end
    sec.lines[#sec.lines + 1] = { key = r.k, value = r.v, text = tostring(r.k) .. '=' .. tostring(r.v) }
  end
  return doc
end

-- ---- checking a battle -------------------------------------------------------------------------------------------------------------
local COMBAT = { ['nukes'] = true, ['dots on assist'] = true, ['dots on command'] = true, ['debuffs'] = true, ['stuns'] = true, ['melee abilities'] = true, ['heals'] = true }
local DAMAGE = { ['nukes'] = true, ['dots on assist'] = true, ['dots on command'] = true, ['melee abilities'] = true }

local function ifsOf(doc, opt)
  local ifs = opt.ifs
  if not ifs or ifs == true then return nil end
  local sec = doc.sections['ifs']
  local parts = {}
  for name in tostring(ifs):gmatch('[^,]+') do
    name = trim(name)
    local expr
    for _, l in ipairs(sec and sec.lines or {}) do if l.key:lower() == name:lower() then expr = l.value end end
    parts[#parts + 1] = expr and (name .. ' = ' .. expr) or name
  end
  return table.concat(parts, '; ')
end

-- data: { name, isMe, fightSecs, active, used = set of lower-case spell/ability names it cast or damaged with, effects = item -> effect,
--         gems = { [n] = spell }, casting = tracker:castingOf(...), problems = list for this toon, burned = bool,
--         hitShare = share of the mobs' damage this toon took, tankName }
function M.check(doc, data)
  local out = {}
  local function add(sev, title, why, suggest, line)
    out[#out + 1] = { severity = sev, title = title, why = why, suggest = suggest, line = line }
  end
  local used = data.used or {}
  local function wasUsed(name, opt)
    local n = tostring(name):lower()
    if used[n] then return true end
    local eff = data.effects and data.effects[name]
    if eff and used[tostring(eff):lower()] then return true end
    -- "Bash" is logged as Bash, "Kick" as Kick: abilities by their own name; spells with a rank "Rk. II" by the name before it
    if used[(n:gsub(' rk%. [ivx]+$', ''))] then return true end
    return false
  end
  -- every combat spell, and the lines that use it
  local spellLines = {}
  for key, sec in pairs(doc.sections) do
    for _, l in ipairs(sec.lines) do
      local name, opt = M.options(l.value)
      if name ~= '' then
        spellLines[name:lower()] = spellLines[name:lower()] or {}
        table.insert(spellLines[name:lower()], { section = sec.name, key = key, line = l, opt = opt, name = name })
      end
    end
  end
  -- 1. lines that were never used in this battle, grouped so a long ini does not flood the report:
  --    plain lines (check), item clickies (check), lines with a condition (idea), and lines whose gem holds another spell
  if (data.fightSecs or 0) >= 30 and (data.active or 0) >= 20 then
    local plain, items, conds, gems = {}, {}, {}, {}
    for _, key in ipairs(doc.order) do
      local sec = doc.sections[key]
      if DAMAGE[key] or (key == 'burn' and data.burned) then
        for _, l in ipairs(sec.lines) do
          local name, opt = M.options(l.value)
          if name ~= '' and not wasUsed(name, opt) then
            local ref = name .. ' [' .. sec.name .. ']'
            local ifs = ifsOf(doc, opt)
            local g = tonumber(opt.gem)
            if ifs then conds[#conds + 1] = name .. ' (' .. ifs .. ')'
            elseif (opt.casttype or ''):lower() == 'item' or (data.effects and data.effects[name]) then items[#items + 1] = ref
            elseif g and data.gems and data.gems[g] and data.gems[g]:lower() ~= name:lower() then gems[#gems + 1] = ('%s (Gem|%d holds %s)'):format(ref, g, data.gems[g])
            else plain[#plain + 1] = ref end
          end
        end
      end
    end
    local secs = data.fightSecs
    if data.isMe then
      local all = {}
      for _, t in ipairs({ plain, items, gems }) do for _, x in ipairs(t) do all[#all + 1] = x end end
      for _, x in ipairs(conds) do all[#all + 1] = x end
      if #all > 0 then
        add('idea', ('%d of your lines were not used'):format(#all), ('In this %d-second battle these did not cast or do damage: %s. You play this toon by hand, so E3 may not run them.'):format(secs, table.concat(all, ', ')),
          'Nothing to change if you cast them yourself.', nil)
      end
    else
      if #plain > 0 then
        add('check', ('%d line%s never used'):format(#plain, #plain == 1 and '' or 's'), ('In this %d-second battle these did not cast or do damage: %s.'):format(secs, table.concat(plain, ', ')),
          'Check each spell name (and its rank: "Rk. II"), that the toon has it memorized or can memorize it, and that E3 is assisting.', nil)
      end
      if #items > 0 then
        add('check', ('%d item clicky line%s never used'):format(#items, #items == 1 and '' or 's'), ('These items were not clicked in this battle: %s.'):format(table.concat(items, ', ')),
          'Check that each item is on the toon (not in the bank), and that its click is ready during fights (shared timers).', nil)
      end
      if #gems > 0 then
        add('check', ('%d line%s waiting for a gem'):format(#gems, #gems == 1 and '' or 's'), ('Their gem holds another spell, so E3 must memorize first: %s.'):format(table.concat(gems, ', ')),
          'Give them a gem of their own if you want them used in fights.', nil)
      end
      if #conds > 0 then
        add('idea', ('%d line%s with a condition did not fire'):format(#conds, #conds == 1 and '' or 's'), ('Their condition was never true in this battle: %s.'):format(table.concat(conds, '; ')),
          'That can be right (only on undead, only with 3+ mobs, only on named). If one should have fired, loosen its condition in [Ifs].', nil)
      end
    end
  end
  -- 2. spells interrupted or fizzling again and again
  for _, sp in ipairs(data.casting and data.casting.spells or {}) do
    local lines = spellLines[tostring(sp.name):lower()] or {}
    local where = lines[1] and ('[' .. lines[1].section .. '] ' .. lines[1].line.text) or nil
    if sp.interrupts >= 2 then
      local by = sp.by
      local main, mn = 'other', by.other
      for _, k in ipairs({ 'purpose', 'moving', 'stunned', 'unknown' }) do if (by[k] or 0) > mn then main, mn = k, by[k] end end
      local why = ('%s was interrupted %d times in this battle (%d on purpose, %d moving, %d stunned, %d by hits or else, %d cause unknown).'):format(
        sp.name, sp.interrupts, by.purpose, by.moving, by.stunned, by.other, by.unknown)
      local sug
      local hasNoInt = lines[1] and lines[1].opt.nointerrupt
      local hp = lines[1] and lines[1].opt.healpct
      if main == 'purpose' then
        if hp then sug = ('E3 stopped it, most likely because the target healed above HealPct|%s before it landed. Lower HealPct a little, or add /NoInterrupt if it must always finish.'):format(hp)
        elseif hasNoInt then sug = 'It already has /NoInterrupt, so something else stopped it: you, or another script (a /stopcast or a duck).'
        else sug = 'E3 (or you) stopped it on purpose. If it should finish, add /NoInterrupt to its line.' end
      elseif main == 'moving' then
        sug = 'The toon was moving. Add a "not moving" condition to the line (your inis use Ifs|NotMoving), or let it finish before moving.'
      elseif main == 'stunned' then
        sug = 'The toon was stunned by the mob. Nothing in the ini fixes that: stun resist (AAs, buffs) or keeping the mob on the tank helps.'
      elseif main == 'unknown' then
        sug = 'Tick "Helpers" so the bot can tell why (stunned, moving, on purpose, or hits).'
      else
        sug = 'Hits pushed it off (spell interruption). Casting it from further back, or a channeling buff/AA, helps; heals with /NoInterrupt are not stopped by E3 but hits can still break them.'
      end
      add(sp.interrupts >= 4 and 'problem' or 'check', sp.name .. ' kept being interrupted', why, sug, where)
    end
    if sp.fizzles >= 2 then
      add('check', sp.name .. ' fizzled ' .. sp.fizzles .. ' times', sp.name .. ' fizzled ' .. sp.fizzles .. ' times in this battle.',
        'Fizzles come from the casting skill of that spell school: it rises with use; a focus or AA that lowers fizzles helps.', where)
    end
  end
  -- 3. red-text problems that point at a line
  for _, p in ipairs(data.problems or {}) do
    local t = p.text
    local spell, target, other = t:match("[Cc]an't cast spell (.-) on (%S+).-stacking issues with (.-)%.")
    if spell then
      local best
      for _, x in ipairs(spellLines[spell:lower()] or {}) do if not best or (x.line.value:find(target, 1, true)) then best = x end end
      local cf = best and best.opt.checkfor
      local newLine = best and best.line.text:gsub('/CheckFor|([^/]*)', function(list) return '/CheckFor|' .. list .. ',' .. other end) or nil
      if best and not cf then newLine = best.line.text .. '/CheckFor|' .. other end
      add('problem', spell .. ' on ' .. target .. ' does not stack with ' .. other,
        ('%dx "%s". E3 keeps trying and failing every few seconds.'):format(p.count, t),
        ('Add %s to its CheckFor, so E3 skips it while %s is up%s'):format(other, other, newLine and (': ' .. newLine) or '.'),
        best and ('[' .. best.section .. '] ' .. best.line.text) or nil)
    else
      local low = t:lower()
      local burn = t:match('[Nn]eed a target to (.+)$')
      if burn then
        add('idea', burn .. ' was called without a target', ('%dx "%s".'):format(p.count, t),
          'E3 needs a target for a burn: call it after the assist, or target the mob first (EZburns / your hotkey).', nil)
      elseif low:find('not enough mana', 1, true) or low:find('insufficient mana', 1, true) or low:find('out of mana', 1, true) then
        add('check', 'Out of mana', ('%dx "%s".'):format(p.count, t),
          'Give the mana-hungry lines a mana condition (your inis use Ifs|ManaOK), or more mana regen (click a manastone, slower nukes).', nil)
      elseif low:find('out of range', 1, true) or low:find('too far', 1, true) or low:find("can't see", 1, true) or low:find('cannot see', 1, true) or low:find('line of sight', 1, true) then
        add('check', 'Out of range or out of sight', ('%dx "%s".'):format(p.count, t),
          'The toon stands too far or behind something: check its Melee Distance / stick settings, or a range condition on the line.', nil)
      elseif p.count >= 3 then
        add('check', 'Repeated problem: ' .. t:sub(1, 60), ('%dx "%s".'):format(p.count, t), 'Look at the line this is about in the ini, or /dbw ignore it if it is harmless.', nil)
      end
    end
  end
  -- 4. two combat spells sharing one gem: E3 re-memorizes between them in the battle
  local gemUse = {}
  for key, sec in pairs(doc.sections) do
    if COMBAT[key] then
      for _, l in ipairs(sec.lines) do
        local name, opt = M.options(l.value)
        local g = tonumber(opt.gem)
        if g and name ~= '' then
          gemUse[g] = gemUse[g] or {}
          local seen = false
          for _, x in ipairs(gemUse[g]) do if x.name:lower() == name:lower() then seen = true end end
          if not seen then table.insert(gemUse[g], { name = name, section = sec.name, text = l.text }) end
        end
      end
    end
  end
  for g, list in pairs(gemUse) do
    if #list >= 2 then
      local names = {}
      for _, x in ipairs(list) do names[#names + 1] = x.name .. ' [' .. x.section .. ']' end
      local bothUsed = 0
      for _, x in ipairs(list) do if wasUsed(x.name) then bothUsed = bothUsed + 1 end end
      if bothUsed >= 2 then                       -- both were cast in this battle: the swapping really happened
        add('idea', 'Gem ' .. g .. ' is shared: ' .. table.concat(names, ', '),
          ('Gem|%d is set for %d different combat spells, so E3 has to re-memorize between them in a fight (each swap costs seconds).'):format(g, #list),
          'Give each a gem of its own where you can, or keep only the more useful one in combat.', nil)
      end
    end
  end
  -- 5. a toon that is not the tank took the mobs' hits
  if data.hitShare and data.hitShare >= 0.3 and data.tankName and data.tankName ~= data.name then
    add('check', ('%s took %d%% of the mobs\' damage'):format(data.name, math.floor(100 * data.hitShare + 0.5)),
      ('%s is not the toon that took the most hits (%s), yet %d%% of the damage the mobs did landed on it.'):format(data.name, data.tankName, math.floor(100 * data.hitShare + 0.5)),
      'Aggro is slipping: more hate on the tank (taunt, hate procs), hate reduction on this toon, or let the tank hold the mob a moment before it starts.', nil)
  end
  local rank = { problem = 1, check = 2, idea = 3 }
  table.sort(out, function(a, b) if rank[a.severity] == rank[b.severity] then return a.title < b.title end return rank[a.severity] < rank[b.severity] end)
  return out
end

return M
