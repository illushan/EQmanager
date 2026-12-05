--[[ Bot watcher (part of DPS and Bot watcher)  -  was e3watch v15                (Claude, 2026-11-30)

  You don't start this yourself: /lua run EQmanager/dbw  (EQmanager starts it) on the driver starts it as
        /lua run EQmanager/dbw/watch driver      (here)  and
        /lua run EQmanager/dbw/watch bot         (on every other toon in the group).
  Every toon records what it does; the driver writes ONE report, rewritten every minute:
        <EQmanager dump folder>\DPS and Bot watcher\Dumps\Bot watcher report.txt
  and every toon writes its dump to  Dumps\<Toon> dump.txt  (when it starts and every 30 minutes).
  The "Dump session" button folds the bot watcher report into the session report, and when the
  script starts again everything is folded into  Dumps\Progressive dumps\Progressive file.txt.
  New in this version: what each toon's own chat shows it used ("<Selo's Kick>", "You begin casting ..."), with the
  ini line each belongs to and the damage right after; and every 5 seconds in combat, for each ini line, whether it was
  ready and whether its Ifs condition was true - so a line that never fires shows WHY. Each toon's part also lists
  the Lua scripts running on its own box, so the driver can tell which toon is missing one (Turbo, TurboGear,
  AdventureTime).

  It only reads and writes its own files. It never casts, targets or changes anything in game.
]]
local mq = require('mq')
local args = { ... }
local ROLE = string.lower(args[1] or 'driver')
local VERSION = 'Bot watcher v16 (DPS and Bot watcher, 2026-11-30)'

local function safe(f) local ok, v = pcall(f) if ok then return v end return nil end
local ME = safe(function() return mq.TLO.Me.CleanName() end) or 'Unknown'
local CLASS = safe(function() return mq.TLO.Me.Class.Name() end) or '?'
local START = os.time()

-- ---------- folders and files ----------
pcall(require('EQmanager.dbw.where').ensure, mq)
local REPORT_DIR = (require('EQmanager.dbw.where').dir(mq):gsub('/', '\\')) .. '\\Dumps'
local PARTS_DIR = REPORT_DIR .. '\\parts'
local okLfs, lfs = pcall(require, 'lfs')
for _, d in ipairs({ REPORT_DIR, PARTS_DIR }) do
    if okLfs and lfs then pcall(lfs.mkdir, d) else os.execute('mkdir "' .. d .. '" 2>nul') end
end
local REPORT_FILE = REPORT_DIR .. '\\Bot watcher report.txt'
local function readAll(p) local f = io.open(p, 'rb') if not f then return nil end local s = f:read('*a') f:close() return s end
local function writeReplace(path, text)          -- write a temp file, then swap it in, so readers never see half a file
    local tmp = path .. '.tmp'
    local f = io.open(tmp, 'wb')
    if not f then return false end
    f:write(text); f:close()
    os.remove(path)
    if not os.rename(tmp, path) then local g = io.open(path, 'wb') if g then g:write(text) g:close() end os.remove(tmp) end
    return true
end
local function say(s) print('\ag[e3watch]\ax ' .. s) end

-- ---------- what happened: a rolling timeline (last 2 minutes) and running totals ----------
local timeline = {}
local function W(s) timeline[#timeline + 1] = { t = os.time(), s = os.date('%H:%M:%S') .. '  ' .. s } end
local function trimTimeline() local cut = os.time() - 120 while timeline[1] and timeline[1].t < cut do table.remove(timeline, 1) end end
local flags, flagOrder, lastFlagText = {}, {}, ''
local function FLAG(k, detail)
    W('!! ' .. k .. (detail and (': ' .. detail) or ''))
    if not flags[k] then flags[k] = { n = 0, ex = {} }; flagOrder[#flagOrder + 1] = k end
    local f = flags[k]; f.n = f.n + 1; lastFlagText = k
    if detail and #f.ex < 5 then f.ex[#f.ex + 1] = os.date('%H:%M:%S') .. ' ' .. detail end
end

-- ---------- read this toon's ini ----------
local function adler(s) local a, b = 1, 0 for i = 1, #s do a = (a + s:byte(i)) % 65521; b = (b + a) % 65521 end return b * 65536 + a end
local iniPath, iniText
local server = safe(function() return mq.TLO.MacroQuest.Server() end) or ''
for _, n in ipairs({ ME .. '_Lazarus.ini', ME .. '_' .. server .. '.ini' }) do
    local p = mq.configDir .. '\\e3 Bot Inis\\' .. n
    local s = readAll(p)
    if s then iniPath, iniText = p, s break end
end
local WANT = { ['Buffs'] = 1, ['Melee Abilities'] = 1, ['Nukes'] = 1, ['Debuffs'] = 1, ['Burn'] = 1, ['Life Support'] = 1,
               ['Heals'] = 1, ['Cures'] = 1, ['Rampage Actions'] = 1, ['Brace Actions'] = 1, ['DoTs on Assist'] = 1,
               ['DoTs on Command'] = 1, ['Stuns'] = 1, ['PBAE'] = 1, ['Pets'] = 1 }
local SKIPKEY = { ['Tank'] = 1, ['Important Bot'] = 1, ['Who to Heal'] = 1, ['Who to HoT'] = 1, ['Pet Owner'] = 1,
                  ['Number Of Injured Members For Group Heal'] = 1, ['RadiantCure'] = 1, ['Pet Mend (Pct)'] = 1,
                  ['Pet Delay on attack'] = 1, ['Blocked Pet Buff'] = 1 }
local track, order, melody, stoppable = {}, {}, {}, {}
local ifsDef = {}                -- [Ifs] name (lower case) -> its condition
local function key(n) return n and string.lower(n) or nil end
if iniText then
    local cur
    local text = iniText:gsub('^\239\187\191', '') .. '\n'
    for line in text:gmatch('(.-)\r?\n') do
        local sec = line:match('^%[(.-)%]%s*$')
        if sec then cur = sec
        elseif cur and not line:match('^%s*;') then
            local k, v = line:match('^(.-)=(.*)$')
            if k and v and v ~= '' then
                local name = v:match('^([^/]+)')
                if name then name = (name:gsub('^%s+', ''):gsub('%s+$', '')) end
                if cur == 'Combat Melody' or cur == 'Travel Melody' then
                    if name and name ~= '' then melody[key(name)] = true end
                elseif cur == 'Events' and k == 'StopDisc' then
                    local lst = v:match('ActiveDisc%.Name%]%},([^%]]+)%]')
                    if lst then for n in lst:gmatch('[^,]+') do stoppable[key(n)] = true end end
                elseif cur == 'Ifs' then
                    ifsDef[key((k:gsub('^%s+', ''):gsub('%s+$', '')))] = v
                elseif WANT[cur] and not SKIPKEY[k] and not k:find('%(On/Off%)') and not k:find('Ignore$') and name and name ~= '' then
                    local kk = key(name)
                    if not track[kk] then track[kk] = { name = name, secs = {}, n = 0, gaps = {}, hpSum = 0, hpN = 0, ifs = {}, sN = 0, rN = 0, iN = 0, iQ = 0, chatN = 0 }; order[#order + 1] = kk end
                    track[kk].secs[cur] = true
                    local ifs = v:match('/[Ii]fs|([^/]+)')
                    if ifs then for nm in ifs:gmatch('[^,]+') do track[kk].ifs[key((nm:gsub('^%s+', ''):gsub('%s+$', '')))] = true end end
                end
            end
        end
    end
end
local burnonly, nburn = {}, 0
for _, kk in ipairs(order) do
    local s = track[kk].secs
    local only = s['Burn'] and true or false
    for sec in pairs(s) do if sec ~= 'Burn' then only = false end end
    if only then burnonly[kk] = true; nburn = nburn + 1 end
end
local iniCheck = 'ini not found'
if iniText then
    local sorted = {}
    for _, kk in ipairs(order) do sorted[#sorted + 1] = kk end
    table.sort(sorted)
    local h, n = adler(table.concat(sorted, '|')), #sorted
    iniCheck = n .. ' ability lines (fingerprint ' .. h .. ')'
end
local function kindOf(n)
    if safe(function() return mq.TLO.Me.AltAbility(n).ID() end) then return 'aa' end
    if safe(function() return mq.TLO.Me.CombatAbility(n)() end) then return 'disc' end
    if safe(function() return mq.TLO.FindItem('=' .. n).ID() end) then return 'item' end
    if safe(function() return mq.TLO.Me.Book(n)() end) then return 'spell' end
    return 'none'
end
for _, kk in ipairs(order) do track[kk].kind = kindOf(track[kk].name) end
local function onCooldown(n, k)
    if k == 'aa' then return (safe(function() return mq.TLO.Me.AltAbilityTimer(n)() end) or 0) > 0 end
    if k == 'disc' then return safe(function() return mq.TLO.Me.CombatAbilityReady(n)() end) == false end
    if k == 'item' then return (safe(function() return mq.TLO.FindItem('=' .. n).TimerReady() end) or 0) > 0 end
    return nil
end
for _, kk in ipairs(order) do track[kk].cd = onCooldown(track[kk].name, track[kk].kind) end
-- the names an ini line shows up under in my own chat: its own name, and for an item or AA the spell it casts
local aliasTo = {}
for _, kk in ipairs(order) do
    local t = track[kk]
    aliasTo[kk] = aliasTo[kk] or kk
    local eff
    if t.kind == 'item' then eff = safe(function() return mq.TLO.FindItem('=' .. t.name).Clicky.Spell.Name() end)
    elseif t.kind == 'aa' then eff = safe(function() return mq.TLO.Me.AltAbility(t.name).Spell.Name() end) end
    if eff and eff ~= '' and eff ~= 'NULL' then t.effect = eff; aliasTo[key(eff)] = aliasTo[key(eff)] or kk end
end
-- what my own chat shows I used: "<Selo's Kick>" lines (an ability or proc with no message of its own) and my casts
local uses, lastBare = {}, nil
local function useOf(nm, how)
    if not nm then return end
    nm = nm:gsub('^%s+', ''):gsub('%s+$', '')
    if nm == '' or #nm > 60 then return end
    local u = uses[nm]
    if not u then u = { n = 0, dmg = 0, hits = 0, how = how }; uses[nm] = u end
    u.n = u.n + 1
    local kk = aliasTo[key(nm)]
    if kk and track[kk] then track[kk].chatN = track[kk].chatN + 1; track[kk].chatLast = os.time() end
    return nm
end
mq.event('e3watch_bare', '#*#<#1#>#*#', function(line, nm)
    if not (line:match('^%s*<') or line:match('^You') or line:match('^Your')) then return end
    local n2 = useOf(nm, 'shown')
    if n2 then lastBare = { name = n2, t = os.clock() } end
end)
mq.event('e3watch_mycast', 'You begin casting #1#.', function(line, nm) useOf(nm, 'cast') end)
mq.event('e3watch_mysing', 'You begin singing #1#.', function(line, nm) useOf(nm, 'cast') end)
-- every 5 seconds in combat: was each line ready, and was its Ifs condition true? (why a line never fires)
local function evalIfs(expr, cache)
    -- E3's own switches (${UseDeathSaves}) are not game data: their values are put in first; any other unknown name: unknown
    local bad = false
    local e = expr:gsub('%${([%a_][%w_]*)}', function(nm)
        if safe(function() return mq.TLO[nm] end) then return nil end
        if cache[nm] == nil then cache[nm] = safe(function() return mq.TLO.MQ2Mono.Query('e3,' .. nm)() end) or false end
        if cache[nm] == false or cache[nm] == '' or cache[nm] == 'NULL' then bad = true; return nil end
        return tostring(cache[nm])
    end)
    if bad then return nil end
    local r = safe(function() return mq.parse('${If[' .. e .. ',1,0]}') end)
    if r == '1' then return true elseif r == '0' then return false end
    return nil
end
local function sampleLines()
    local cache = {}
    for i, kk in ipairs(order) do
        if i > 120 then break end
        local t = track[kk]
        t.sN = t.sN + 1
        local ready
        if t.kind == 'spell' then ready = safe(function() return mq.TLO.Me.SpellReady(t.name)() end)
        else local cd = onCooldown(t.name, t.kind); if cd ~= nil then ready = not cd end end
        if ready == true then t.rN = t.rN + 1 elseif ready == nil then t.rQ = (t.rQ or 0) + 1 end
        if next(t.ifs) then
            local all = true
            for nm in pairs(t.ifs) do
                local expr = ifsDef[nm]
                local r = expr and evalIfs(expr, cache) or nil
                if r == false then all = false; break elseif r == nil then all = nil end
            end
            if all == true then t.iN = t.iN + 1 elseif all == nil then t.iQ = t.iQ + 1 end
        end
    end
end
local lastSample = 0

-- ---------- state ----------
local running = true
local combat, inFight, fightN, fightStart, outSince, minHP = 'RESTING', false, 0, 0, nil, 100
local fights, fightBurns, fightHits = {}, {}, {}
local lastCast, lastDisc, discSince, lastDiscName = nil, nil, 0, nil
local lastPet, petSince, petFlagged, petEvents = 0, 0, false, {}
local buffs, songs, gems, gemChanges = {}, {}, {}, {}
local counters, cnt0, cures, cntFlagged, cntFrom = {}, {}, {}, {}, {}
local msgs, msgOrder, lastMsg = {}, {}, {}
local deaths, deathTimes = 0, {}
local cureCasts, burnUses = {}, {}
local stopDiscSeen = 0
local tickN, lastZone, quietUntil, lastHPlogged = 0, nil, 0, 100
-- parse (from this toon's own chat): damage dealt, healing done, damage taken
local P = { dmg = 0, melee = 0, spell = 0, dot = 0, heal = 0, healIn = 0, taken = 0, crits = 0, bySrc = {}, healTo = {}, healBy = {}, takenBy = {} }
local fightP, fightInfo = {}, {}
local buffSeen, buffSeenOrder = {}, {}
local evars, evarNames = {}, { 'UseDeathSaves', 'ShouldTaunt', 'NoAETaunt', 'AutoSaves', 'NeedOrb' }
-- your crew's own E3 switches come from personal.lua (its switches = { { var = ... } } and watchSwitches = { ... }),
-- so nothing about one crew is written into the shared code
do
    local dir = (debug.getinfo(1, 'S').source or ''):gsub('^@', ''):gsub('[/\\][^/\\]*$', ''):gsub('[/\\]dbw$', '')
    pcall(function()
        local f = loadfile(dir .. '/personal.lua')
        local pers = f and f()
        if type(pers) ~= 'table' then return end
        local seen = {}
        for _, n in ipairs(evarNames) do seen[n] = true end
        local function add(n) n = tostring(n or ''); if n ~= '' and not seen[n] then seen[n] = true; evarNames[#evarNames + 1] = n end end
        for _, sw in ipairs(type(pers.switches) == 'table' and pers.switches or {}) do if type(sw) == 'table' then add(sw.var) end end
        for _, n in ipairs(type(pers.watchSwitches) == 'table' and pers.watchSwitches or {}) do add(n) end
    end)
end
local invText, invAt, spellText = '', 0, ''
local function addTo(t, k, v) t[k] = (t[k] or 0) + v end
-- group parse from MY chat: everyone in the group, as this client sees them (the driver's copy goes in the report)
local members = {}
local G, GF = {}, {}            -- G[name] = {dmg, heal}; GF[fightN][name] = {dmg, heal}
local function gAdd(name, what, amt)
    G[name] = G[name] or { dmg = 0, heal = 0 }; G[name][what] = G[name][what] + amt
    if inFight then
        GF[fightN] = GF[fightN] or {}; GF[fightN][name] = GF[fightN][name] or { dmg = 0, heal = 0 }
        GF[fightN][name][what] = GF[fightN][name][what] + amt
    end
end
local function memberOf(n)
    if not n then return nil end
    if members[n] then return n end
    local base = n:match('^(.-)scorpse$') or n:match("^(.-)'s corpse$")
    if base and members[base] then return base end
    return nil
end
local deathSnaps = {}
-- questions the reports have to answer (Bifold Focus pairing, twincast on AA heals, Ribbon once per pet)
local WATCH_BUFFS = { ['Bifold Focus'] = true, ['Healing Frenzy'] = true, ['Twincast'] = true }
local watchTimes = {}            -- buff name -> times it landed on me
local PAIRED = { 'Quiet Miracle', 'Union of Spirits' }   -- heals that Bifold Focus goes before
local healLog = {}               -- { t, healer, target, spell, amt } from my chat (the driver's copy is used)
local petUps = {}                -- times a pet of mine appeared
-- pets count for their owners in the group parse (like the DPS overlay)
local petOwner = {}            -- pet name -> { owner = name or false, t = when checked, fixed = from the overlay's list }
local noCasterOwner = nil     -- the overlay's "(spell damage, no caster named)" owner (e.g. damage-shield hits)
local overlayReadAt = 0
local function readOverlay()      -- read (never run) the DPS overlay's saved settings, if they are there
    overlayReadAt = os.time()
    local f = io.open(mq.configDir .. '\\dpsbotwatcher.lua', 'rb') or io.open(mq.configDir .. '\\dpsoverlay.lua', 'rb')
    if not f then return end
    local txt = f:read('*a'); f:close()
    local block = txt:match("%['knownPets'%]%s*=%s*(%b{})")
    if block then
        for pet, owner in block:gmatch("%['([^']+)'%]%s*=%s*'([^']+)'") do petOwner[pet] = { owner = owner, t = 0, fixed = true } end
    end
    noCasterOwner = nil
    local assign = txt:match("%['assign'%]%s*=%s*(%b{})")
    if assign then
        for who, owner in assign:gmatch("%['([^']+)'%]%s*=%s*'([^']+)'") do
            if who == '(spell damage, no caster named)' then noCasterOwner = owner
            else petOwner[who] = { owner = owner, t = 0, fixed = true } end
        end
    end
end
readOverlay()
local function ownerOf(name)
    if not name then return nil end
    local m = memberOf(name)
    if m then return m end
    local o = name:match("^(.-)`s ")                       -- "Zerky`s familiar", "Healy`s warder"
    if o and members[o] then return o end
    local now = os.time()
    local c = petOwner[name]
    if c and (c.fixed or now - c.t < 60) then
        if c.owner and members[c.owner] then return c.owner end
        if c.fixed then return nil end
        if c.owner == false then return nil end
    end
    local sp = mq.TLO.Spawn('=' .. name)
    local master = safe(function() return sp.Master.CleanName() end) or safe(function() return sp.Owner.CleanName() end)
    local owner = (master and members[master]) and master or false
    if not (c and c.fixed) then petOwner[name] = { owner = owner, t = now } end
    return owner or nil
end
local function seedGroupPets()
    local now = os.time()
    local function put(owner, pet) if pet and pet ~= '' then petOwner[pet] = { owner = owner, t = now } end end
    put(ME, safe(function() return mq.TLO.Me.Pet.CleanName() end))
    for i = 1, 5 do
        local n = safe(function() return mq.TLO.Group.Member(i).Name() end)
        if n then put(n, safe(function() return mq.TLO.Group.Member(i).Pet.CleanName() end)) end
    end
end
local function curFight() if inFight then fightP[fightN] = fightP[fightN] or { dmg = 0, taken = 0, heal = 0 }; return fightP[fightN] end end
local function seen(name, kind)
    if not buffSeen[name] then buffSeen[name] = { n = 0, kind = kind }; buffSeenOrder[#buffSeenOrder + 1] = name end
    buffSeen[name].n = buffSeen[name].n + 1
end

local function tname() return safe(function() return mq.TLO.Target.CleanName() end) or '-' end
local function thp() return safe(function() return mq.TLO.Target.PctHPs() end) end
local function used(n, how)
    local kk = key(n)
    local t = track[kk]
    local now = os.time()
    if t then
        if t.last and now - t.last <= 2 then return end
        if t.last then t.gaps[#t.gaps + 1] = now - t.last end
        t.last = now; t.n = t.n + 1
        t.times = t.times or {}
        t.times[#t.times + 1] = now
        if #t.times > 40 then table.remove(t.times, 1) end
        local hp = thp()
        if how == 'CAST' and hp then t.hpSum = t.hpSum + hp; t.hpN = t.hpN + 1 end
        if t.secs['Cures'] then cureCasts[#cureCasts + 1] = now; if #cureCasts > 200 then table.remove(cureCasts, 1) end end
    end
    W(string.format('%s %s -> %s (%s%%) [%s, my HP %s%%]', how, n, tname(), thp() or '-', combat,
        safe(function() return mq.TLO.Me.PctHPs() end) or '-'))
    if burnonly[kk] then
        burnUses[#burnUses + 1] = now; if #burnUses > 200 then table.remove(burnUses, 1) end
        if combat ~= 'COMBAT' then FLAG('burn line fired outside combat', n) end
        if inFight then fightBurns[fightN] = fightBurns[fightN] or {}; table.insert(fightBurns[fightN], n) end
    end
    if CLASS == 'Bard' and n:find("Zuriki") and safe(function() return mq.TLO.Target.Buff("Turgur's Swarm").ID() end) then
        FLAG("Zuriki's sung on a mob that already had Turgur's Swarm", tname())
    end
end
local function endFight()
    local d = os.time() - fightStart
    local fpp = fightP[fightN] or { dmg = 0, taken = 0, heal = 0 }
    local fi = fightInfo[fightN] or {}
    fights[#fights + 1] = { n = fightN, start = fightStart, dur = d, minHP = minHP, hits = fightHits[fightN] or 0,
                            burns = fightBurns[fightN] or {}, dmg = fpp.dmg, taken = fpp.taken, heal = fpp.heal,
                            mob = fi.mob or '-', lvl = fi.lvl or '?', named = fi.named or '', xt = fi.xt or 0,
                            mana = fi.mana or 100, endu = fi.endu or 100 }
    W(string.format('== FIGHT %d end: %ds, lowest HP %s%%, hits taken %d', fightN, d, minHP, fightHits[fightN] or 0))
    inFight = false; outSince = nil
end

-- ---------- chat messages ----------
local PATTERNS = {
    { 'not a valid command', 'Unknown command (the /stopdisc test)' }, { 'Spell not memed', 'Spell had to be memorized' },
    { "can't find", 'Item or spell not found' }, { 'cannot find', 'Item or spell not found' }, { 'Could not find', 'Item or spell not found' },
    { 'not found', 'Item or spell not found' }, { 'You do not have', 'Missing item' }, { "You can't use that", 'Could not use' },
    { 'You cannot use', 'Could not use' }, { 'Insufficient Mana', 'Out of mana' }, { 'not have enough endurance', 'Out of endurance' },
    { 'Your spell fizzles', 'Fizzle' }, { 'spell is interrupted', 'Interrupted' }, { 'out of range', 'Out of range' },
    { 'too far away', 'Out of range' }, { 'You must first', 'Needs something first' }, { 'You have been slain', 'DEATH' },
    { 'You died', 'DEATH' }, { 'discipline is not ready', 'Disc not ready' }, { 'another discipline', 'Disc already running' },
}
for i, p in ipairs(PATTERNS) do
    mq.event('e3watch_msg' .. i, '#*#' .. p[1] .. '#*#', function(line)
        local k = p[2]
        local now = os.time()
        if lastMsg[line] and now - lastMsg[line] < 5 then return end
        lastMsg[line] = now
        if not msgs[k] then msgs[k] = { n = 0, ex = {} }; msgOrder[#msgOrder + 1] = k end
        msgs[k].n = msgs[k].n + 1
        if #msgs[k].ex < 4 then msgs[k].ex[#msgs[k].ex + 1] = os.date('%H:%M:%S') .. ' ' .. line end
        W('MSG [' .. k .. '] ' .. line)
        if k == 'DEATH' then
            deaths = deaths + 1; deathTimes[#deathTimes + 1] = os.date('%H:%M:%S'); quietUntil = now + 20; FLAG('died', line)
            local snap = {}
            for _, e in ipairs(timeline) do if e.t >= now - 40 then snap[#snap + 1] = e.s end end
            if #deathSnaps < 6 then deathSnaps[#deathSnaps + 1] = { at = os.date('%H:%M:%S'), line = line, lines = snap } end
        end
        if k == 'Unknown command (the /stopdisc test)' then FLAG('unknown command', line) end
    end)
end
mq.event('e3watch_hitme', '#1# YOU for #2# point#*#', function(line)
    if inFight then fightHits[fightN] = (fightHits[fightN] or 0) + 1 end
    local who, amt = line:match('^(.-) %a+ YOU for (%d+) points?')
    amt = tonumber(amt)
    if amt then P.taken = P.taken + amt; addTo(P.takenBy, who or '?', amt); local f = curFight() if f then f.taken = f.taken + amt end end
end)
-- my own damage and healing, as EQ prints it in my chat
mq.event('e3watch_you', '#*#You #*# for #*# point#*#', function(line)
    local f = curFight()
    local tgt, amt, kind, sp = line:match('^You hit (.-) for (%d+) points? of (%a+) damage by (.-)%.?$')
    if tgt then
        amt = tonumber(amt); P.dmg = P.dmg + amt; P.spell = P.spell + amt; addTo(P.bySrc, sp, amt)
        if f then f.dmg = f.dmg + amt end
        return
    end
    local ht, ha, hs = line:match('^You healed (.-) for (%d+) hit points? by (.-)%.?$')
    if not ht then ht, ha = line:match('^You have healed (.-) for (%d+) points?') end
    if ht then
        ha = tonumber(ha); P.heal = P.heal + ha; addTo(P.healTo, ht, ha); if hs then addTo(P.healBy, hs, ha) end
        if f then f.heal = f.heal + ha end
        return
    end
    local verb, mt, ma = line:match('^You (%a+) (.-) for (%d+) points? of damage')
    if verb and verb ~= 'have' and verb ~= 'were' then
        ma = tonumber(ma); P.dmg = P.dmg + ma; P.melee = P.melee + ma
        local label = 'melee: ' .. verb
        if lastBare and os.clock() - lastBare.t <= 1.5 and uses[lastBare.name] then
            label = lastBare.name .. ' (' .. verb .. ')'
            local u = uses[lastBare.name]; u.dmg = u.dmg + ma; u.hits = u.hits + 1
            lastBare = nil
        end
        addTo(P.bySrc, label, ma)
        if f then f.dmg = f.dmg + ma end
        gAdd(ME, 'dmg', ma)
    end
end)
-- Lazarus prints heals and spell damage in third person with the caster's name, e.g.
--   "Healy has healed Tankard for 6468 points of damage. (Word of Vivification)"
--   "Shammy hit Shammy for 870 points of non-melee damage. (Honed Mana Conversion)"
local function selfName(n) return n == ME or n == 'himself' or n == 'herself' or n == 'itself' end
mq.event('e3watch_healed', '#*# has healed #*# for #*# point#*#', function(line)
    local healer, tgt, amt, sp = line:match('^(%S+) has healed (.-) for (%d+) points? of damage%.?%s*%((.-)%)')
    if not healer then healer, tgt, amt = line:match('^(%S+) has healed (.-) for (%d+) points?') end
    amt = tonumber(amt)
    if not amt then return end
    if healer == ME then
        if selfName(tgt) then tgt = ME end
        gAdd(ME, 'heal', amt)
        P.heal = P.heal + amt; addTo(P.healTo, tgt, amt); if sp then addTo(P.healBy, sp, amt) end
        local f = curFight() if f then f.heal = f.heal + amt end
    elseif tgt == ME then P.healIn = P.healIn + amt end
end)
mq.event('e3watch_nonmelee', '#*# hit #*# for #*# point#*# damage#*#', function(line)
    local caster, tgt, amt, kind, sp = line:match('^(%S+) hit (.-) for (%d+) points? of (.-) damage%.?%s*%((.-)%)')
    amt = tonumber(amt)
    if not amt or caster ~= ME or tgt == ME then return end
    gAdd(ME, 'dmg', amt)
    P.dmg = P.dmg + amt; P.spell = P.spell + amt; addTo(P.bySrc, sp or kind or '?', amt)
    local f = curFight() if f then f.dmg = f.dmg + amt end
end)
mq.event('e3watch_takendot', '#*#You have taken #*# points of damage#*#', function(line)
    local amt = tonumber(line:match('You have taken (%d+) points? of damage'))
    if amt then P.taken = P.taken + amt; addTo(P.takenBy, 'damage over time / AE', amt); local f = curFight() if f then f.taken = f.taken + amt end end
end)
mq.event('e3watch_critheal', '#*#perform#*# an exceptional heal!#*#', function(line)
    if line:find('^You perform') or line:find('^' .. ME .. ' performs') then P.crits = P.crits + 1 end
end)
-- third-person DoTs: "a mob has taken 5300 damage from Shammy by Blood of Yoppa."  /  "Tankard has taken 961 damage from a mob by Blood of Saryrn."
mq.event('e3watch_dot3', '#*# has taken #*# damage from #*# by #*#', function(line)
    local victim, amt, caster, sp = line:match('^(.-) has taken (%d+) damage from (.-) by (.-)%.?$')
    amt = tonumber(amt)
    if not amt then return end
    local cm = memberOf(caster) or ownerOf(caster)
    if cm then gAdd(cm, 'dmg', amt) end
    if cm == ME then P.dmg = P.dmg + amt; P.dot = P.dot + amt; addTo(P.bySrc, (sp or '?') .. ' (dot)', amt); local f = curFight() if f then f.dmg = f.dmg + amt end
    elseif victim == ME then P.taken = P.taken + amt; addTo(P.takenBy, (caster or '?') .. ' (' .. (sp or '?') .. ')', amt); local f = curFight() if f then f.taken = f.taken + amt end end
end)
-- "You have taken 212 damage from a hateful reaver by Ignite Blood"  (a DoT on me, first person)
mq.event('e3watch_dotme', '#*#You have taken #*# damage from #*# by #*#', function(line)
    local amt, who, sp = line:match('You have taken (%d+) damage from (.-) by (.-)%.?$')
    amt = tonumber(amt)
    if amt then P.taken = P.taken + amt; addTo(P.takenBy, (who or '?') .. ' (' .. (sp or '?') .. ')', amt); local f = curFight() if f then f.taken = f.taken + amt end end
end)
mq.event('e3watch_nmhitme', '#*#You were hit by non-melee for #*# damage#*#', function(line)
    local amt = tonumber(line:match('You were hit by non%-melee for (%d+) damage'))
    if amt then P.taken = P.taken + amt; addTo(P.takenBy, 'non-melee', amt); local f = curFight() if f then f.taken = f.taken + amt end end
end)
-- everyone's melee, spells and heals as seen in my chat (for the group parse)
mq.event('e3watch_gmelee', '#*# for #*# points of damage.', function(line)
    -- "<who> <verb> <target> for N points of damage."  (who can be a toon, or a toon's pet with a one-word name)
    local who, verb, tgt, amt = line:match("^(%S+`s %S+) (%a+) (.-) for (%d+) points? of damage%.$")       -- "Healy`s familiar bites ..."
    if not who then who, verb, tgt, amt = line:match('^(%S+) (%a+) (.-) for (%d+) points? of damage%.$') end
    if not who or who == ME then return end                         -- my own melee is counted from "You ..."
    local m = ownerOf(who)
    if m and not ownerOf(tgt) then gAdd(m, 'dmg', tonumber(amt)) end
end)
mq.event('e3watch_gnm', '#*# hit #*# for #*# point#*# damage#*#', function(line)
    local who, tgt, amt = line:match('^(%S+) hit (.-) for (%d+) points? of .- damage')
    if not who or who == ME then return end                         -- my own are added by e3watch_nonmelee
    local m = ownerOf(who)
    if m and not ownerOf(tgt) then gAdd(m, 'dmg', tonumber(amt)) end
end)
mq.event('e3watch_nocaster', '#*# was hit by non-melee for #*# point#*#', function(line)
    local victim, amt = line:match('^(.-) was hit by non%-melee for (%d+) points?')
    amt = tonumber(amt)
    if not amt or not noCasterOwner or not members[noCasterOwner] then return end
    if memberOf(victim) or ownerOf(victim) then return end            -- one of us got hit: not damage we dealt
    if not victim:find(' ') and safe(function() return mq.TLO.Spawn('pc =' .. victim).ID() end) then return end   -- another player got hit
    gAdd(noCasterOwner, 'dmg', amt)
end)
mq.event('e3watch_gheal', '#*# has healed #*# for #*# point#*#', function(line)
    local who, amt = line:match('^(%S+) has healed .- for (%d+) points?')
    local m = memberOf(who)
    if m and m ~= ME then gAdd(m, 'heal', tonumber(amt)) end                            -- my own are added by e3watch_healed
    local h, tg, a2, sp = line:match('^(%S+) has healed (.-) for (%d+) points? of damage%.?%s*%((.-)%)')
    if h and memberOf(h) then
        if selfName(tg) then tg = h end
        healLog[#healLog + 1] = { t = os.time(), healer = h, target = tg, spell = sp, amt = tonumber(a2) }
        if #healLog > 3000 then table.remove(healLog, 1) end
    end
end)
mq.event('e3watch_dot', '#*# has taken #*# damage from your #*#', function(line)
    local tgt, amt, sp = line:match('^(.-) has taken (%d+) damage from your (.-)%.?$')
    amt = tonumber(amt)
    if amt then P.dmg = P.dmg + amt; P.dot = P.dot + amt; addTo(P.bySrc, (sp or '?') .. ' (dot)', amt); gAdd(ME, 'dmg', amt); local f = curFight() if f then f.dmg = f.dmg + amt end end
end)
mq.event('e3watch_healin', '#*# has healed you for #*# point#*#', function(line)
    local who, amt = line:match('^(.-) has healed you for (%d+)')
    amt = tonumber(amt)
    if amt then P.healIn = P.healIn + amt end
end)
mq.event('e3watch_spellhitme', '#*# hit you for #*# point#*# damage by #*#', function(line)
    local who, amt, sp = line:match('^(.-) hit you for (%d+) points? of %a+ damage by (.-)%.?$')
    amt = tonumber(amt)
    if amt then P.taken = P.taken + amt; addTo(P.takenBy, (who or '?') .. ' (' .. (sp or '?') .. ')', amt); local f = curFight() if f then f.taken = f.taken + amt end end
end)
-- samples of damage/heal lines the parse doesn't understand yet, so the patterns can be fixed
local samples, sampleSeen = {}, {}
local function parsedAlready(line)
    return line:match('^You hit .- for %d+ points? of %a+ damage by ') or line:match('^You healed .- for %d+ hit points?')
        or line:match('^You have healed .- for %d+ points?') or line:match('^You %a+ .- for %d+ points? of damage')
        or line:match(' has taken %d+ damage from your ') or line:match(' has healed you for %d+') or line:match(' YOU for %d+ points?')
        or line:match(' hit you for %d+ points? of %a+ damage by ')
        or line:match('^%S+ has healed .- for %d+ points?') or line:match('^%S+ hit .- for %d+ points? of .- damage')
        or line:match('You have taken %d+ points? of damage') or line:match('an exceptional heal!')
        or line:match(' has taken %d+ damage from .- by ') or line:match('You were hit by non%-melee')
        or line:match('You have taken %d+ damage from .- by ') or line:match('^.- has healed .- for %d+ points? of damage')
        or line:match(' was hit by non%-melee for %d+ points?')
        or line:match('^%S+ %a+ .- for %d+ points? of damage%.$')
end
for i, pat in ipairs({ '#*#damage#*#', '#*#heal#*#', '#*#Heal#*#' }) do
    mq.event('e3watch_sample' .. i, pat, function(line)
        if #samples >= 30 or not line:find('%d') or line:find('^%[E3%]') or parsedAlready(line) then return end
        local k = line:gsub('%d+', 'N')
        if sampleSeen[k] then return end
        sampleSeen[k] = true; samples[#samples + 1] = line
    end)
end
for i, pat in ipairs({ '#*#You score a critical hit!#*#', '#*#You deliver a critical blast!#*#', '#*#crippling blow#*#' }) do
    mq.event('e3watch_crit' .. i, pat, function() P.crits = P.crits + 1 end)
end
local function readCounters()
    local c, who = { Curse = 0, Poison = 0, Disease = 0, Corruption = 0 }, { Curse = {}, Poison = {}, Disease = {}, Corruption = {} }
    for i = 1, 42 do
        local n = safe(function() return mq.TLO.Me.Buff(i).CounterNumber() end)
        if n and n > 0 then
            local ty = safe(function() return mq.TLO.Me.Buff(i).CounterType() end) or ''
            local bn = safe(function() return mq.TLO.Me.Buff(i)() end) or '?'
            for k in pairs(c) do if ty:lower():find(k:lower()) then c[k] = c[k] + n; table.insert(who[k], bn) end end
        end
    end
    return c, who
end

-- ---------- one tick (every 250 ms) ----------
local function tick()
    tickN = tickN + 1
    local now = os.time()
    local zone = safe(function() return mq.TLO.Zone.ID() end)
    if zone ~= lastZone then
        if lastZone then W('ZONE changed to ' .. (safe(function() return mq.TLO.Zone.ShortName() end) or '?')) end
        lastZone = zone; quietUntil = now + 15
    end
    local cs = safe(function() return mq.TLO.Me.CombatState() end) or '?'
    if cs ~= combat then W('combat: ' .. combat .. ' -> ' .. cs); combat = cs end
    if cs == 'COMBAT' and now - lastSample >= 5 then lastSample = now; pcall(sampleLines) end
    if cs == 'COMBAT' then
        outSince = nil
        if not inFight then
            inFight = true; fightN = fightN + 1; fightStart = now; minHP = 100; lastHPlogged = 100
            fightInfo[fightN] = { mob = tname(), lvl = safe(function() return mq.TLO.Target.Level() end) or '?',
                named = safe(function() return mq.TLO.Target.Named() end) and 'named' or '', xt = 0, mana = 100, endu = 100 }
            W(string.format('== FIGHT %d start on %s (level %s %s)', fightN, tname(), fightInfo[fightN].lvl, fightInfo[fightN].named))
        end
    elseif inFight then
        outSince = outSince or now
        if now - outSince >= 3 then endFight() end
    end
    local hp = safe(function() return mq.TLO.Me.PctHPs() end)
    if inFight and fightInfo[fightN] then
        local fi = fightInfo[fightN]
        local xt = safe(function() return mq.TLO.Me.XTarget() end) or 0
        if xt > fi.xt then fi.xt = xt end
        local m = safe(function() return mq.TLO.Me.PctMana() end) or 100
        local e = safe(function() return mq.TLO.Me.PctEndurance() end) or 100
        if m < fi.mana then fi.mana = m end
        if e < fi.endu then fi.endu = e end
    end
    if inFight and hp then
        if hp < minHP then minHP = hp end
        if math.abs(hp - lastHPlogged) >= 15 then W(string.format('hp %d%%', hp)); lastHPlogged = hp end
    end
    local c = safe(function() return mq.TLO.Me.Casting() end)
    if c and c ~= lastCast and not melody[key(c)] then used(c, 'CAST') end
    lastCast = c
    local d = safe(function() return mq.TLO.Me.ActiveDisc.Name() end)
    if d ~= lastDisc then
        if lastDisc then W(string.format('DISC off: %s after %ds', lastDisc, now - discSince)) end
        if d then
            W('DISC on: ' .. d)
            if track[key(d)] then used(d, 'DISC') end
            if lastDiscName and stoppable[key(lastDiscName)] and now - discSince <= 3 and burnonly[key(d)] then
                stopDiscSeen = stopDiscSeen + 1
                W('   (StopDisc clicked off ' .. lastDiscName .. ' for this burn disc)')
            end
        end
        lastDiscName = lastDisc or lastDiscName
        discSince = now; lastDisc = d
    end
    if tickN % 2 == 0 then
        local stateNow = safe(function() return mq.TLO.Me.State() end) or 'STAND'
        local quiet = now < quietUntil or stateNow ~= 'STAND'
        local flips = {}
        for _, kk in ipairs(order) do
            local t = track[kk]
            if t.kind == 'aa' or t.kind == 'disc' or t.kind == 'item' then
                local cd = onCooldown(t.name, t.kind)
                if cd and t.cd == false then flips[#flips + 1] = t.name end
                t.cd = cd
            end
        end
        if not (#flips >= 3 or (quiet and #flips > 0)) then for _, n in ipairs(flips) do used(n, 'USED') end end
    end
    if tickN % 8 == 0 then
        for _, v in ipairs(evarNames) do
            local val = safe(function() return mq.TLO.MQ2Mono.Query('e3,' .. v)() end)
            if val ~= nil and tostring(val) ~= tostring(evars[v]) then
                if evars[v] ~= nil then W(string.format('E3 switch %s: %s -> %s', v, tostring(evars[v]), tostring(val))) end
                evars[v] = val
            end
        end
    end
    if tickN % 4 == 0 then
        local nb = {}
        for i = 1, 42 do local b = safe(function() return mq.TLO.Me.Buff(i)() end) if b then nb[b] = true end end
        for b in pairs(nb) do if not buffs[b] then
            W('+buff ' .. b); seen(b, 'buff')
            if WATCH_BUFFS[b] then watchTimes[b] = watchTimes[b] or {}; table.insert(watchTimes[b], now); if #watchTimes[b] > 40 then table.remove(watchTimes[b], 1) end end
        end end
        for b in pairs(buffs) do if not nb[b] then W('-buff ' .. b) end end
        buffs = nb
        local ns = {}
        for i = 1, 30 do local s = safe(function() return mq.TLO.Me.Song(i)() end) if s then ns[s] = true end end
        for s in pairs(ns) do if not songs[s] then
            W('+song ' .. s); seen(s, 'song')
            if WATCH_BUFFS[s] then watchTimes[s] = watchTimes[s] or {}; table.insert(watchTimes[s], now); if #watchTimes[s] > 40 then table.remove(watchTimes[s], 1) end end
        end end
        for s in pairs(songs) do if not ns[s] then W('-song ' .. s) end end
        songs = ns
        for i = 1, 12 do
            local g = safe(function() return mq.TLO.Me.Gem(i)() end) or '(empty)'
            if gems[i] and gems[i] ~= g then
                W(string.format('GEM %d: %s -> %s', i, gems[i], g)); gemChanges[i] = (gemChanges[i] or 0) + 1
            end
            gems[i] = g
        end
        local cc, who = readCounters()
        for _, typ in ipairs({ 'Curse', 'Poison', 'Disease', 'Corruption' }) do
            local v = cc[typ] or 0
            local was = counters[typ] or 0
            local from = table.concat(who[typ], ', ')
            if v > 0 and was == 0 then cnt0[typ] = now; cntFlagged[typ] = false; W(string.format('COUNTERS %s: %d from %s', typ, v, from)) end
            if v == 0 and was > 0 and cnt0[typ] then
                local dt = now - cnt0[typ]
                cures[#cures + 1] = { typ = typ, dt = dt, at = os.date('%H:%M:%S'), from = cntFrom[typ] or '?' }
                W(string.format('CURED %s after %ds', typ, dt)); cnt0[typ] = nil
            end
            if v > 0 then cntFrom[typ] = from end
            if v > 0 and cnt0[typ] and not cntFlagged[typ] and now - cnt0[typ] >= 30 and from ~= "Marr's Divine Offering" then
                FLAG('not cured within 30s', typ .. ' x' .. v .. ' from ' .. from); cntFlagged[typ] = true
            end
            counters[typ] = v
        end
        local pid = safe(function() return mq.TLO.Me.Pet.ID() end) or 0
        if pid ~= lastPet then
            if pid > 0 then
                petSince = now; petFlagged = false
                petUps[#petUps + 1] = now
                local e = string.format('%s pet up: %s level %s', os.date('%H:%M:%S'), safe(function() return mq.TLO.Me.Pet.CleanName() end) or '?',
                    safe(function() return mq.TLO.Me.Pet.Level() end) or '?')
                W(e); petEvents[#petEvents + 1] = e
            else
                local e = string.format('%s pet gone after %ds', os.date('%H:%M:%S'), now - petSince)
                W(e); petEvents[#petEvents + 1] = e
            end
            if #petEvents > 20 then table.remove(petEvents, 1) end
            lastPet = pid
        end
        if pid > 0 and not petFlagged and now - petSince > 10 then
            local lvl = safe(function() return mq.TLO.Me.Pet.Level() end) or 99
            local cls = safe(function() return mq.TLO.Me.Pet.Class.Name() end) or ''
            if lvl <= 5 and cls ~= 'Merchant' and cls ~= 'Banker' then
                FLAG('familiar still out after 10s', (safe(function() return mq.TLO.Me.Pet.CleanName() end) or '?') .. ' lvl ' .. lvl)
                petFlagged = true
            end
        end
    end
end

-- ---------- what every ini line actually does (spell effects), and every item carried ----------
local SPA = { [0] = 'HP', [1] = 'AC', [2] = 'ATK', [3] = 'move', [11] = 'haste', [15] = 'mana', [21] = 'stun', [22] = 'charm',
    [23] = 'fear', [31] = 'mez', [35] = 'cure disease', [36] = 'cure poison', [55] = 'rune', [59] = 'dmg shield', [79] = 'heal now',
    [85] = 'proc', [97] = 'mana pool', [98] = 'haste v2', [100] = 'heal over time', [116] = 'cure curse', [119] = 'haste v3',
    [147] = '% heal', [150] = 'death save', [161] = 'spell rune', [162] = 'melee rune', [168] = 'mitigation', [169] = 'melee crit',
    [170] = 'spell crit', [171] = 'crippling blow', [172] = 'avoid melee', [173] = 'riposte', [174] = 'dodge', [175] = 'parry',
    [177] = 'double attack', [184] = 'hit chance', [185] = 'melee dmg', [189] = 'endurance', [192] = 'hate', [211] = 'AE melee',
    [271] = 'run speed', [323] = 'defensive proc', [335] = 'block next spell', [369] = 'cure corruption', [383] = 'cast proc' }
local function num(x) if type(x) == 'number' then return x end return nil end
local function spellOf(n, kind)
    if kind == 'aa' then return mq.TLO.Me.AltAbility(n).Spell end
    if kind == 'item' then return mq.TLO.FindItem('=' .. n).Clicky.Spell end
    return mq.TLO.Spell(n)
end
local function spellInfo(n, kind)
    local sp = safe(function() return spellOf(n, kind) end)
    if not sp then return nil end
    local sn = safe(function() return sp.Name() end)
    if not sn then return nil end
    local eff = {}
    for i = 1, 12 do
        local a = num(safe(function() return sp.Attrib(i)() end)) or num(safe(function() return sp.Attrib(i) end))
        if a and a ~= 254 and a ~= 10 then
            local b = num(safe(function() return sp.Base(i)() end)) or num(safe(function() return sp.Base(i) end)) or 0
            eff[#eff + 1] = (SPA[a] or ('spa ' .. a)) .. ' ' .. b
        end
    end
    local dur = safe(function() return sp.Duration.TotalSeconds() end)
    local rec = num(safe(function() return sp.RecastTime() end))
    if rec then rec = math.floor(rec / 100 + 0.5) / 10 end          -- MQ gives milliseconds
    local tt = safe(function() return sp.TargetType() end) or '?'
    local lvl = num(safe(function() return sp.Level() end))
    local desc = (kind == 'aa') and safe(function() return mq.TLO.Me.AltAbility(n).Description() end) or safe(function() return sp.Description() end)
    return string.format('%s -> spell "%s" | level %s | target %s | lasts %ss | recast %ss | %s%s', n, sn, lvl or '?', tt, dur or '?', rec or '?',
        (#eff > 0) and table.concat(eff, ', ') or 'no effects read',
        desc and ('\r\n        "' .. tostring(desc):gsub('[\r\n]+', ' ') .. '"') or '')
end
local discText = ''
local function buildDiscText()
    local L = {}
    for i = 1, 300 do
        local n = safe(function() return mq.TLO.Me.CombatAbility(i)() end)
        if n then
            local sp = mq.TLO.Spell(n)
            local lvl = num(safe(function() return sp.Level() end))
            local rec = num(safe(function() return sp.RecastTime() end))
            local dur = num(safe(function() return sp.Duration.TotalSeconds() end))
            local tmr = num(safe(function() return sp.ReuseTimerIndex() end)) or num(safe(function() return sp.TimerIndex() end))
            local eff = {}
            for e = 1, 12 do
                local a = num(safe(function() return sp.Attrib(e)() end))
                if a and a ~= 254 and a ~= 10 then eff[#eff + 1] = (SPA[a] or ('spa ' .. a)) .. ' ' .. (num(safe(function() return sp.Base(e)() end)) or 0) end
            end
            L[#L + 1] = string.format('   %-32s level %-3s reuse %-7s lasts %-5s timer %-3s | %s', n, lvl or '?',
                rec and (math.floor(rec / 1000) .. 's') or '?', dur and (dur .. 's') or '?', tmr or '?', table.concat(eff, ', '))
        end
    end
    discText = table.concat(L, '\r\n')
end
-- every area-damage spell in the spellbook (so AE / PBAE lines can be picked from facts, not guesses)
local aeText = ''
local function buildAEText()
    local rows = {}
    for i = 1, 960 do
        local n = safe(function() return mq.TLO.Me.Book(i)() end)
        if n and n ~= '' then
            local sp = mq.TLO.Spell(n)
            local tt = safe(function() return sp.TargetType() end) or ''
            local tl = tt:lower()
            if tl:find('ae') or tl:find('beam') or tl:find('cone') or tl:find('directional') or tl:find('rain') then
                local dmg = 0
                for e = 1, 12 do
                    local a = num(safe(function() return sp.Attrib(e)() end))
                    local b = num(safe(function() return sp.Base(e)() end)) or 0
                    if a == 0 and b < 0 then dmg = dmg - b end
                end
                if dmg > 0 then
                    rows[#rows + 1] = { lvl = num(safe(function() return sp.Level() end)) or 0, text = string.format('   %-32s level %-3s %-14s AE range %-4s damage %d per hit  recast %ss', n,
                        safe(function() return sp.Level() end) or '?', tt, safe(function() return sp.AERange() end) or '?', dmg,
                        (num(safe(function() return sp.RecastTime() end)) or 0) / 1000) }
                end
            end
        end
    end
    table.sort(rows, function(a, b) return a.lvl > b.lvl end)
    local L = {}
    for i = 1, math.min(25, #rows) do L[#L + 1] = rows[i].text end
    aeText = table.concat(L, '\r\n')
end
local function buildSpellText()
    local L = {}
    for _, kk in ipairs(order) do
        local t = track[kk]
        if t.kind ~= 'none' then L[#L + 1] = '   ' .. (spellInfo(t.name, t.kind) or (t.name .. ' -> (no spell info)')) end
    end
    spellText = table.concat(L, '\r\n')
end
local curSlotAugs, slotAugsAll = nil, {}       -- filled while reading worn gear, so aug swaps can be compared
local STATS = { 'AC', 'HP', 'Mana', 'Endurance', 'Attack', 'Haste', 'HPRegen', 'ManaRegen', 'EnduranceRegen', 'Shielding',
    'SpellShield', 'DoTShielding', 'StrikeThrough', 'StunResist', 'CombatEffects', 'Avoidance', 'Accuracy', 'DamShield',
    'Clairvoyance', 'HealAmount', 'SpellDamage', 'STR', 'STA', 'AGI', 'DEX', 'WIS', 'INT', 'CHA',
    'HeroicSTR', 'HeroicSTA', 'HeroicAGI', 'HeroicDEX', 'HeroicWIS', 'HeroicINT', 'HeroicCHA',
    'svMagic', 'svFire', 'svCold', 'svPoison', 'svDisease', 'svCorruption', 'Damage', 'ItemDelay' }
local function itemStats(it)
    local parts, score = {}, 0
    for _, m in ipairs(STATS) do
        local v = num(safe(function() return it[m]() end))
        if v and v ~= 0 then
            parts[#parts + 1] = m .. ' ' .. v
            if m == 'HP' or m == 'Mana' or m == 'Endurance' then score = score + v
            elseif m == 'AC' then score = score + v * 5
            elseif m:find('^Heroic') then score = score + v * 5
            elseif m == 'Haste' then score = score + v * 10 end
        end
    end
    local fx = {}
    for _, e in ipairs({ { 'Clicky', 'click' }, { 'Worn', 'worn' }, { 'Focus', 'focus' }, { 'Focus2', 'focus2' }, { 'Proc', 'proc' } }) do
        local n = safe(function() return it[e[1]].Spell.Name() end)
        if n then fx[#fx + 1] = e[2] .. ': ' .. n end
    end
    local augs = {}
    for a = 1, 6 do
        local ty = num(safe(function() return it.AugSlot(a).Type() end))
        if ty and ty > 0 and ty < 99 then
            local inside = safe(function() return it.AugSlot(a).Name() end) or safe(function() return it.Item(a).Name() end)
            local as = 0
            if inside then
                local ai = safe(function() return it.Item(a) end)
                if ai then for _, m in ipairs({ 'HP', 'Mana', 'Endurance' }) do as = as + (num(safe(function() return ai[m]() end)) or 0) end
                    as = as + 5 * (num(safe(function() return ai.AC() end)) or 0) end
            end
            augs[#augs + 1] = string.format('[type %d: %s%s]', ty, inside or 'EMPTY', inside and (' (score ' .. as .. ')') or '')
            if curSlotAugs then curSlotAugs[#curSlotAugs + 1] = { ty = ty, aug = inside, score = as } end
        end
    end
    local tags = {}
    if safe(function() return it.NoDrop() end) then tags[#tags + 1] = 'no drop' end
    if safe(function() return it.Lore() end) then tags[#tags + 1] = 'lore' end
    if safe(function() return it.Attuneable() end) then tags[#tags + 1] = 'attuneable' end
    local tagText = (#tags > 0) and (' [' .. table.concat(tags, ', ') .. ']') or ''
    return table.concat(parts, ', ') .. tagText, table.concat(fx, ' | '), table.concat(augs, ' '), score
end
local function slotName(i) return safe(function() return mq.TLO.InvSlot(i).Name() end) or ('slot ' .. i) end
local function snapshotInventory()
    local L, equipped, worn, bagItems = {}, {}, {}, {}
    slotAugsAll = {}
    for i = 0, 22 do
        local it = mq.TLO.Me.Inventory(i)
        local n = safe(function() return it.Name() end)
        if n then
            curSlotAugs = {}
            local st, fx, augs, score = itemStats(it)
            local sn = slotName(i)
            for _, sa in ipairs(curSlotAugs) do sa.slot = sn; sa.item = n; slotAugsAll[#slotAugsAll + 1] = sa end
            curSlotAugs = nil
            equipped[sn] = { name = n, score = score }
            worn[#worn + 1] = string.format('   %-10s %s | %s%s%s', sn, n, st, (fx ~= '') and (' | ' .. fx) or '', (augs ~= '') and (' | augs ' .. augs) or '')
        end
    end
    for b = 23, 32 do
        local bag = mq.TLO.Me.Inventory(b)
        local size = num(safe(function() return bag.Container() end)) or 0
        for j = 1, size do
            local it = bag.Item(j)
            local n = safe(function() return it.Name() end)
            if n then bagItems[#bagItems + 1] = { it = it, n = n, where = 'bag ' .. (b - 22) .. ' slot ' .. j } end
        end
    end
    local AUG, WEAR, upg, fits, augUp = {}, {}, {}, {}, {}
    local empties = {}
    for i = 0, 22 do
        local it = mq.TLO.Me.Inventory(i)
        local n = safe(function() return it.Name() end)
        if n then
            for a = 1, 6 do
                local ty = num(safe(function() return it.AugSlot(a).Type() end))
                local inside = safe(function() return it.AugSlot(a).Name() end) or safe(function() return it.Item(a).Name() end)
                if ty and ty > 0 and ty < 99 and ty ~= 20 and not inside then empties[#empties + 1] = { slot = slotName(i), item = n, ty = ty } end
            end
        end
    end
    local function fitsType(mask, ty) return math.floor(mask / (2 ^ (ty - 1))) % 2 == 1 end
    for _, e in ipairs(bagItems) do
        local it = e.it
        local typ = safe(function() return it.Type() end) or ''
        local augType = num(safe(function() return it.AugType() end)) or 0
        local slots = num(safe(function() return it.WornSlots() end)) or 0
        local canUse = safe(function() return it.CanUse() end)
        if typ == 'Augmentation' or augType > 0 then
            local st, fx = itemStats(it)
            AUG[#AUG + 1] = string.format('   %s (%s) aug type mask %s | %s%s', e.n, e.where, augType, st, (fx ~= '') and (' | ' .. fx) or '')
            local bs = 0
            for _, m in ipairs({ 'HP', 'Mana', 'Endurance' }) do bs = bs + (num(safe(function() return it[m]() end)) or 0) end
            bs = bs + 5 * (num(safe(function() return it.AC() end)) or 0)
            for _, sa in ipairs(slotAugsAll) do
                if sa.ty ~= 20 and sa.aug and augType > 0 and fitsType(augType, sa.ty) and bs > sa.score + 20 then
                    augUp[#augUp + 1] = { gain = bs - sa.score, text = string.format('   %s (%s, score %d) could replace %s (score %d) in your %s %s (type %d)',
                        e.n, e.where, bs, sa.aug, sa.score, sa.slot, sa.item, sa.ty) }
                end
            end
            for _, em in ipairs(empties) do
                if augType > 0 and fitsType(augType, em.ty) then
                    fits[#fits + 1] = string.format('   %s (%s) may fit the empty type-%d slot in your %s %s', e.n, e.where, em.ty, em.slot, em.item)
                end
            end
        elseif slots > 0 then
            local st, fx, augs, score = itemStats(it)
            local s1 = safe(function() return mq.TLO.InvSlot(it.WornSlot(1)()).Name() end) or '?'
            WEAR[#WEAR + 1] = string.format('   %s (%s) slot %s%s | %s%s', e.n, e.where, s1, canUse and '' or ' [CAN\'T USE]',
                st, (fx ~= '') and (' | ' .. fx) or '')
            local eq = equipped[s1]
            if canUse and eq and score > eq.score then
                upg[#upg + 1] = string.format('   %s (%s) rough score %d vs your %s %s (%d)', e.n, e.where, score, s1, eq.name, eq.score)
            end
        end
    end
    L[#L + 1] = '-- WORN GEAR (stats | effects | aug slots)'
    for _, x in ipairs(worn) do L[#L + 1] = x end
    L[#L + 1] = '-- POSSIBLE UPGRADES IN BAGS (rough score: HP+Mana+End + 5xAC + 5xHeroics + 10xHaste - check before swapping)'
    if #upg == 0 then L[#L + 1] = '   none found' end
    for _, x in ipairs(upg) do L[#L + 1] = x end
    L[#L + 1] = '-- AUGMENTS IN BAGS'
    if #AUG == 0 then L[#L + 1] = '   none' end
    for _, x in ipairs(AUG) do L[#L + 1] = x end
    table.sort(augUp, function(a, b) return a.gain > b.gain end)
    L[#L + 1] = '-- AUG SWAPS THAT LOOK BETTER (rough score: HP+Mana+End + 5xAC; check the full stats before swapping)'
    if #augUp == 0 then L[#L + 1] = '   none found' end
    for i = 1, math.min(15, #augUp) do L[#L + 1] = augUp[i].text end
    L[#L + 1] = '-- EMPTY AUG SLOTS ON WORN GEAR (ornament slots, type 20, left out)'
    if #empties == 0 then L[#L + 1] = '   none' end
    for _, em in ipairs(empties) do L[#L + 1] = string.format('   %s %s: type %d', em.slot, em.item, em.ty) end
    L[#L + 1] = '-- AUGS IN BAGS THAT MAY FIT AN EMPTY SLOT'
    if #fits == 0 then L[#L + 1] = '   none found' end
    for _, x in ipairs(fits) do L[#L + 1] = x end
    L[#L + 1] = '-- WEARABLE ITEMS IN BAGS'
    for _, x in ipairs(WEAR) do L[#L + 1] = x end
    L[#L + 1] = string.format('-- AA: %s spent, %s unspent', safe(function() return mq.TLO.Me.AAPointsSpent() end) or '?',
        safe(function() return mq.TLO.Me.AAPoints() end) or '?')
    invText = table.concat(L, '\r\n'); invAt = os.time()
end

-- ---------- this toon's part of the report ----------
-- the Lua scripts running on this box right now (its own /lua ps list), lower case and sorted,
-- so the driver can tell which toon is missing one. Only scripts actually running (or paused) count.
local function runningScripts()
    local names, seen = {}, {}
    local pids = safe(function() return mq.TLO.Lua.PIDs() end)
    if pids then
        for pid in tostring(pids):gmatch('%d+') do
            local n = safe(function() return mq.TLO.Lua.Script(tonumber(pid)).Name() end)
            local st = safe(function() return mq.TLO.Lua.Script(tonumber(pid)).Status() end)
            if n and n ~= '' and st and (tostring(st):upper() == 'RUNNING' or tostring(st):upper() == 'PAUSED') then
                local low = n:lower()
                if not seen[low] then seen[low] = true; names[#names + 1] = low end
            end
        end
    end
    table.sort(names)
    return names
end
local function partText()
    if inFight then -- show the fight in progress without ending it
    end
    local L = {}
    local function A(s) L[#L + 1] = s end
    local now = os.time()
    A('############################################################')
    A(string.format('### %s (%s)   %s   reported %s', ME, CLASS, ROLE, os.date('%H:%M:%S')))
    A(string.format('logging since %s (%d min)   fights %d   deaths %d   flags %d   in combat now: %s',
        os.date('%H:%M', START), math.floor((now - START) / 60), fightN, deaths, #flagOrder, combat))
    A('ini: ' .. iniCheck)
    A('-- LUA SCRIPTS RUNNING HERE: ' .. table.concat(runningScripts(), ', '))
    A('-- FLAGS (things that look wrong)')
    if #flagOrder == 0 then A('   none') end
    for _, k in ipairs(flagOrder) do
        A(string.format('   %dx %s', flags[k].n, k)); for _, e in ipairs(flags[k].ex) do A('        ' .. e) end
    end
    local csecs = 0
    for _, f in ipairs(fights) do csecs = csecs + f.dur end
    A(string.format('-- PARSE (my own chat): damage %d (DPS %d over %ds in combat: melee %d, spells %d, dots %d), crits %d',
        P.dmg, (csecs > 0) and math.floor(P.dmg / csecs) or 0, csecs, P.melee, P.spell, P.dot, P.crits))
    A(string.format('   healing done %d (HPS %d), healing received %d, damage taken %d', P.heal,
        (csecs > 0) and math.floor(P.heal / csecs) or 0, P.healIn, P.taken))
    local function top(t, n, label)
        local a = {}
        for k, v in pairs(t) do a[#a + 1] = { k, v } end
        table.sort(a, function(x, y) return x[2] > y[2] end)
        local o = {}
        for i = 1, math.min(n, #a) do o[#o + 1] = a[i][1] .. ' ' .. a[i][2] end
        if #o > 0 then A('   ' .. label .. ': ' .. table.concat(o, ', ')) end
    end
    top(P.bySrc, 10, 'damage by source'); top(P.healBy, 8, 'healing by spell'); top(P.healTo, 8, 'healing to'); top(P.takenBy, 6, 'damage taken from')
    A('-- FIGHTS (start, length, mob, my lowest HP/mana/end, hits taken, my damage and DPS, max mobs on XTarget, burn lines)')
    for _, f in ipairs(fights) do
        A(string.format('   #%d %s %3ds  %s (lvl %s %s)  low HP %s%% mana %s%% end %s%%  hits %d  dmg %d (dps %d)  heal %d  xt %d  %s',
            f.n, os.date('%H:%M:%S', f.start), f.dur, f.mob, f.lvl, f.named, f.minHP, f.mana, f.endu, f.hits, f.dmg,
            (f.dur > 0) and math.floor(f.dmg / f.dur) or 0, f.heal, f.xt, (#f.burns > 0) and ('burns: ' .. table.concat(f.burns, ', ')) or ''))
    end
    if inFight then A(string.format('   #%d %s  (still going)', fightN, os.date('%H:%M:%S', fightStart))) end
    if deaths > 0 then A('-- DEATHS at ' .. table.concat(deathTimes, ', ')) end
    for _, d in ipairs(deathSnaps) do
        A('-- LAST 40 SECONDS BEFORE DEATH at ' .. d.at .. ' (' .. d.line .. ')')
        for _, x in ipairs(d.lines) do A('      ' .. x) end
    end
    A('-- CURES (curse/poison/disease/corruption on me, and how long until it was cured)')
    if #cures == 0 then A('   none seen') end
    for _, c in ipairs(cures) do A(string.format('   %s %s (%s) cured after %ds', c.at, c.typ, c.from, c.dt)) end
    A('-- MESSAGES')
    if #msgOrder == 0 then A('   none') end
    for _, k in ipairs(msgOrder) do
        A(string.format('   %dx %s', msgs[k].n, k)); for _, e in ipairs(msgs[k].ex) do A('        ' .. e) end
    end
    local g = {}
    for i = 1, 12 do if (gemChanges[i] or 0) > 0 then g[#g + 1] = string.format('gem %d changed %dx (now %s)', i, gemChanges[i], gems[i]) end end
    if #g > 0 then A('-- GEM SWAPS: ' .. table.concat(g, '; ')) end
    if #petEvents > 0 then A('-- PETS: ' .. table.concat(petEvents, ' | ')) end
    if stopDiscSeen > 0 then A('-- StopDisc clicked off a Life Support disc for a burn ' .. stopDiscSeen .. 'x') end
    A('-- INI LINES USED  (times | shortest gap | average target HP when cast | burn-only)')
    for _, kk in ipairs(order) do
        local t = track[kk]
        if t.n > 0 then
            local mg
            for _, x in ipairs(t.gaps) do if not mg or x < mg then mg = x end end
            A(string.format('   %3dx  %-45s %-6s %-6s %s', t.n, t.name, mg and (mg .. 's') or '-',
                (t.hpN > 0) and (math.floor(t.hpSum / t.hpN) .. '%') or '-', burnonly[kk] and 'burn' or ''))
        end
    end
    local nu = {}
    for _, kk in ipairs(order) do local t = track[kk] if t.n == 0 then nu[#nu + 1] = t.name .. ' (' .. t.kind .. ')' end end
    if #nu > 0 then A('-- NOT USED YET: ' .. table.concat(nu, ', ')) end
    local ul = {}
    for nm, u in pairs(uses) do ul[#ul + 1] = { nm, u } end
    table.sort(ul, function(a, b) return a[2].n > b[2].n end)
    if #ul > 0 then
        A('-- USED, AS MY OWN CHAT SHOWED IT ("<Ability>" lines and my casts), with the ini line it belongs to and the melee hit right after')
        for i = 1, math.min(60, #ul) do
            local nm, u = ul[i][1], ul[i][2]
            local kk = aliasTo[key(nm)]
            A(string.format('   %4dx  %-36s %-6s %s%s', u.n, nm:sub(1, 36), u.how, kk and ('ini: ' .. track[kk].name) or 'not an ini line',
                u.hits > 0 and string.format('   hits right after: %d for %d', u.hits, u.dmg) or ''))
        end
    end
    A('-- EACH INI LINE IN COMBAT (checked every 5 s): fired | seen in my chat | ready | its Ifs true | the verdict')
    for _, kk in ipairs(order) do
        local t = track[kk]
        if t.sN > 0 then
            local function pc(a) return t.sN > 0 and (math.floor(100 * a / t.sN + 0.5) .. '%') or '-' end
            local ready = (t.kind == 'none' or (t.rQ or 0) >= t.sN) and '?' or pc(t.rN)
            local ifs = next(t.ifs) and ((t.iQ >= t.sN) and '?' or pc(t.iN)) or 'none'
            local verdict = ''
            if t.n == 0 and t.chatN == 0 then
                if ready ~= '?' and t.rN == 0 then verdict = 'never ready: on cooldown the whole time (a shared timer?)'
                elseif next(t.ifs) and t.iN == 0 and t.iQ < t.sN then verdict = 'its condition was never true'
                elseif ready ~= '?' and t.rN > 0 and (not next(t.ifs) or t.iN > 0) then verdict = 'ready and allowed, but E3 never used it (order, section, gem, range?)'
                else verdict = 'never fired' end
            end
            A(string.format('   %-40s %4d | %4d | %5s | %5s | %s', t.name:sub(1, 40), t.n, t.chatN, ready, ifs, verdict))
        end
    end
    local ev = {}
    for _, v in ipairs(evarNames) do if evars[v] ~= nil then ev[#ev + 1] = v .. '=' .. tostring(evars[v]) end end
    if #ev > 0 then A('-- E3 SWITCHES: ' .. table.concat(ev, ', ')) end
    local bs = {}
    for _, b in ipairs(buffSeenOrder) do bs[#bs + 1] = b .. ' x' .. buffSeen[b].n end
    if #bs > 0 then A('-- BUFFS/SONGS GAINED THIS SESSION: ' .. table.concat(bs, ', ')) end
    if #samples > 0 then A('-- CHAT LINES THE PARSE DID NOT UNDERSTAND (samples, so I can fix the parse)'); for _, x in ipairs(samples) do A('   ' .. x) end end
    -- answers for the open questions
    local function near(list, t0, before, after)
        for _, x in ipairs(list or {}) do if x >= t0 - before and x <= t0 + after then return true end end
        return false
    end
    for _, name in ipairs(PAIRED) do
        local t = track[key(name)]
        if t and t.times and #t.times > 0 then
            A('-- CHECK: ' .. name .. ' uses, and what fired just before it (Bifold Focus / Healing Frenzy buff within 10 s)')
            for _, u in ipairs(t.times) do
                A(string.format('   %s  Bifold Focus: %s   Healing Frenzy: %s', os.date('%H:%M:%S', u),
                    near(watchTimes['Bifold Focus'], u, 10, 2) and 'yes' or 'no', near(watchTimes['Healing Frenzy'], u, 10, 2) and 'yes' or 'no'))
            end
        end
    end
    for b, list in pairs(watchTimes) do
        local ts = {}
        for _, x in ipairs(list) do ts[#ts + 1] = os.date('%H:%M:%S', x) end
        A('-- CHECK: ' .. b .. ' landed at ' .. table.concat(ts, ', '))
    end
    local rib = track[key('Forgotten Ribbon of Empathy')]
    if rib then
        local ups = {}
        for _, x in ipairs(petUps) do ups[#ups + 1] = os.date('%H:%M:%S', x) end
        local us = {}
        for _, x in ipairs(rib.times or {}) do us[#us + 1] = os.date('%H:%M:%S', x) end
        A(string.format('-- CHECK: Forgotten Ribbon of Empathy clicked %d times; pet summoned %d times', rib.n, #petUps))
        A('   clicks at: ' .. ((#us > 0) and table.concat(us, ', ') or 'none'))
        A('   pets at:   ' .. ((#ups > 0) and table.concat(ups, ', ') or 'none'))
    end
    if invText ~= '' then A(invText) end
    if spellText ~= '' then A('-- WHAT EACH INI LINE DOES (its spell, target, duration, recast, effects)'); A(spellText) end
    if discText ~= '' then A('-- EVERY DISC I OWN (level, reuse, duration, timer group, effects)'); A(discText) end
    if aeText ~= '' then A('-- AREA DAMAGE SPELLS IN MY SPELLBOOK (highest level first)'); A(aeText) end
    A(string.format('-- LAST MINUTE (%s to %s)', os.date('%H:%M:%S', now - 60), os.date('%H:%M:%S', now)))
    local any = false
    for _, e in ipairs(timeline) do if e.t >= now - 60 then A('   ' .. e.s); any = true end end
    if not any then A('   nothing happened') end
    -- data the driver uses for group checks
    local cc, bb = {}, {}
    for _, x in ipairs(cureCasts) do cc[#cc + 1] = tostring(x) end
    for _, x in ipairs(burnUses) do bb[#bb + 1] = tostring(x) end
    A('data_curecasts=' .. table.concat(cc, ','))
    A('data_burns=' .. table.concat(bb, ','))
    A('data_deaths=' .. deaths)
    local fd = {}
    for _, f in ipairs(fights) do fd[#fd + 1] = string.format('%d:%d:%d:%d:%d', f.start, f.dur, f.dmg, f.taken, f.heal) end
    A('data_fights=' .. table.concat(fd, ';'))
    local gp = {}
    for n, v in pairs(G) do gp[#gp + 1] = string.format('%s:%d:%d', n, v.dmg, v.heal) end
    A('data_group=' .. table.concat(gp, ';'))
    return table.concat(L, '\r\n') .. '\r\n'
end
local function writePart() writeReplace(PARTS_DIR .. '\\' .. ME .. '.txt', partText()) end

-- ---------- heartbeat (every 3 s) so the driver's window can show who is reporting ----------
local function livePath(name) return PARTS_DIR .. '\\' .. name .. '_live.txt' end
local function writeLive(state)
    writeReplace(livePath(ME), table.concat({ 'name=' .. ME, 'class=' .. CLASS, 'role=' .. ROLE, 'state=' .. state,
        'version=' .. VERSION, 'updated=' .. os.time(), 'started=' .. START, 'ini=' .. iniCheck, 'fights=' .. fightN,
        'deaths=' .. deaths, 'flags=' .. #flagOrder, 'lastflag=' .. lastFlagText, 'combat=' .. combat }, '\n') .. '\n')
end
local function readLive(name)
    local s = readAll(livePath(name))
    if not s then return nil end
    local t = {}
    for line in s:gmatch('[^\r\n]+') do local k, v = line:match('^(.-)=(.*)$') if k then t[k] = v end end
    if not t.updated then return nil end
    return t
end

-- ---------- the driver puts every toon's part into ONE report file ----------
local function groupNames()
    local t = {}
    for i = 1, 5 do local n = safe(function() return mq.TLO.Group.Member(i).Name() end) if n then t[#t + 1] = n end end
    return t
end
local roster, rosterNames, partCache = {}, {}, {}
local lastReportAt = 0
local function statusOf(t)
    if not t then return 'not reporting', 1, 0.4, 0.4 end
    local age = os.time() - (tonumber(t.updated) or 0)
    if t.state == 'stopped' then return 'stopped', 1, 0.85, 0.3 end
    if age <= 10 then return 'reporting', 0.3, 1, 0.3 end
    return 'not reporting (' .. age .. 's)', 1, 0.4, 0.4
end
local function nums(s) local t = {} for x in (s or ''):gmatch('%d+') do t[#t + 1] = tonumber(x) end return t end
local function writeReport()
    writePart()
    local now = os.time()
    local L = {}
    local function A(s) L[#L + 1] = s end
    A('CLAUDE REPORT - ' .. VERSION)
    A(string.format('written %s   session started %s (%d min ago)   driver: %s', os.date('%Y-%m-%d %H:%M:%S'),
        os.date('%H:%M', START), math.floor((now - START) / 60), ME))
    A('This file is rewritten every minute with everything since the start, plus the last minute in detail.')
    A('')
    A('== WHO IS REPORTING')
    local parts, data = {}, {}
    for _, n in ipairs(rosterNames) do
        local st = statusOf(roster[n])
        local t = roster[n]
        A(string.format('   %-11s %-22s ini: %s', n, st, t and t.ini or '-'))
        local p = readAll(PARTS_DIR .. '\\' .. n .. '.txt')
        if p then partCache[n] = p end
        parts[n] = partCache[n]
        if parts[n] then
            data[n] = { cures = nums(parts[n]:match('data_curecasts=([^\r\n]*)')), burns = nums(parts[n]:match('data_burns=([^\r\n]*)')) }
        end
    end
    A('')
    A('== GROUP CHECKS')
    -- burn calls: burn-only lines firing on 2+ toons within 15 seconds
    local ev = {}
    for n, d in pairs(data) do for _, x in ipairs(d.burns) do ev[#ev + 1] = { t = x, n = n } end end
    table.sort(ev, function(a, b) return a.t < b.t end)
    local calls, i = {}, 1
    while i <= #ev do
        local j, who = i, {}
        while j <= #ev and ev[j].t - ev[i].t <= 15 do who[ev[j].n] = true; j = j + 1 end
        local names = {}
        for n in pairs(who) do names[#names + 1] = n end
        table.sort(names)
        calls[#calls + 1] = os.date('%H:%M:%S', ev[i].t) .. ' (' .. table.concat(names, ', ') .. ')'
        i = j
    end
    A('   burns seen (burn-only lines, grouped within 15s): ' .. ((#calls > 0) and table.concat(calls, '; ') or 'none'))
    -- double cures: any two toons that cast cures, curing within 3 seconds of each other (wasted cures)
    local curers = {}
    for _, n in ipairs(rosterNames) do
        local c = data[n] and data[n].cures or {}
        if #c > 0 then curers[#curers + 1] = { name = n, list = c } end
    end
    if #curers == 0 then A('   cures: none cast') end
    if #curers == 1 then A(string.format('   cures: %s %d', curers[1].name, #curers[1].list)) end
    for i = 1, #curers do
        for j = i + 1, #curers do
            local a, b = curers[i], curers[j]
            local dbl = {}
            for _, x in ipairs(a.list) do for _, y in ipairs(b.list) do if math.abs(x - y) <= 3 then dbl[#dbl + 1] = os.date('%H:%M:%S', x) break end end end
            A(string.format('   cures: %s %d, %s %d, both within 3s of each other %d%s', a.name, #a.list, b.name, #b.list, #dbl,
                (#dbl > 0) and (' at ' .. table.concat(dbl, ', ')) or ''))
        end
    end
    local dd = {}
    for _, n in ipairs(rosterNames) do local t = roster[n] if t and tonumber(t.deaths or 0) > 0 then dd[#dd + 1] = n .. ' x' .. t.deaths end end
    A('   deaths: ' .. ((#dd > 0) and table.concat(dd, ', ') or 'none'))
    -- group parse: every toon's damage in the driver's fights (matched by start time within 15 s)
    local fl = {}
    for _, n in ipairs(rosterNames) do
        fl[n] = {}
        local raw = parts[n] and parts[n]:match('data_fights=([^\r\n]*)') or ''
        for st, du, dm, tk, he in raw:gmatch('(%d+):(%d+):(%d+):(%d+):(%d+)') do
            table.insert(fl[n], { st = tonumber(st), du = tonumber(du), dm = tonumber(dm), tk = tonumber(tk), he = tonumber(he) })
        end
    end
    A('')
    A('== PARSE (damage each toon dealt; DPS = damage / that toon\'s fight length)')
    local tot = {}
    local hdr = '   fight     len '
    for _, n in ipairs(rosterNames) do hdr = hdr .. string.format('| %-16s', n) end
    A(hdr .. '| group')
    local dfl = fl[ME] or {}
    for i = math.max(1, #dfl - 19), #dfl do
        local d = dfl[i]
        local row, gsum = string.format('   %s %4ds ', os.date('%H:%M:%S', d.st), d.du), 0
        for _, n in ipairs(rosterNames) do
            local best
            for _, f in ipairs(fl[n]) do if math.abs(f.st - d.st) <= 15 then best = f break end end
            if best then
                gsum = gsum + best.dm
                row = row .. string.format('| %7d (%5d) ', best.dm, (best.du > 0) and math.floor(best.dm / best.du) or 0)
            else row = row .. '| -                ' end
        end
        A(row .. '| ' .. gsum .. ((d.du > 0) and (' (' .. math.floor(gsum / d.du) .. ' dps)') or ''))
    end
    for _, n in ipairs(rosterNames) do
        local dm, du, he, tk = 0, 0, 0, 0
        for _, f in ipairs(fl[n]) do dm = dm + f.dm; du = du + f.du; he = he + f.he; tk = tk + f.tk end
        tot[#tot + 1] = string.format('%s %d dmg (%d dps), %d healed, %d taken', n, dm, (du > 0) and math.floor(dm / du) or 0, he, tk)
    end
    A('   session: ' .. table.concat(tot, ' | '))
    -- twincast check from the driver's chat
    do
        local casts = {}       -- key healer|spell -> { casts = n, twinned = n }
        local last = {}        -- key healer|spell|target -> time of the previous line
        for _, h in ipairs(healLog) do
            local ks = h.healer .. '|' .. (h.spell or '?')
            local kt = ks .. '|' .. (h.target or '?')
            casts[ks] = casts[ks] or { casts = 0, twinned = 0, healer = h.healer, spell = h.spell or '?' }
            if last[kt] and h.t - last[kt] <= 2 then casts[ks].twinned = casts[ks].twinned + 1
            else casts[ks].casts = casts[ks].casts + 1 end
            last[kt] = h.t
        end
        local rows = {}
        for _, v in pairs(casts) do rows[#rows + 1] = v end
        table.sort(rows, function(a, b) return a.twinned > b.twinned or (a.twinned == b.twinned and a.casts > b.casts) end)
        A('')
        A('== TWINCAST CHECK (from ' .. ME .. '\'s chat: the same heal landing on the same target twice within 2 s = twincast)')
        local shown = 0
        for _, v in ipairs(rows) do
            local paired = false
            for _, n in ipairs(PAIRED) do if v.spell:find(n, 1, true) then paired = true end end
            if paired or v.twinned > 0 then
                A(string.format('   %-10s %-30s heals %3d, landed twice %3d%s', v.healer, v.spell, v.casts, v.twinned, paired and '   <- paired with Bifold Focus' or ''))
                shown = shown + 1
                if shown >= 25 then break end
            end
        end
        if shown == 0 then A('   no Quiet Miracle or Union of Spirits heals seen, and nothing landed twice') end
    end
    -- group parse from the driver's own chat (sees everyone's melee, spells, DoTs and heals)
    A('')
    A('== GROUP PARSE (from ' .. ME .. '\'s chat: everyone\'s melee, spells, DoTs and heals in each fight; pets count for their owners)')
    local names = {}
    for _, n in ipairs(rosterNames) do names[#names + 1] = n end
    local h2 = '   fight     len '
    for _, n in ipairs(names) do h2 = h2 .. string.format('| %-21s', n .. ' dmg/heal') end
    A(h2)
    local first = math.max(1, #fights - 24)
    for i = first, #fights do
        local f = fights[i]
        local row = string.format('   %s %4ds ', os.date('%H:%M:%S', f.start), f.dur)
        for _, n in ipairs(names) do
            local v = GF[f.n] and GF[f.n][n]
            row = row .. (v and string.format('| %8d / %-10d ', v.dmg, v.heal) or '| -                    ')
        end
        A(row)
    end
    local csecs = 0
    for _, f in ipairs(fights) do csecs = csecs + f.dur end
    local tot2 = {}
    for _, n in ipairs(names) do
        local v = G[n] or { dmg = 0, heal = 0 }
        tot2[#tot2 + 1] = string.format('%s %d dmg (%d dps) %d healed (%d hps)', n, v.dmg, (csecs > 0) and math.floor(v.dmg / csecs) or 0,
            v.heal, (csecs > 0) and math.floor(v.heal / csecs) or 0)
    end
    A('   session (over ' .. csecs .. 's of ' .. ME .. '\'s combat): ' .. table.concat(tot2, ' | '))
    local nr = {}
    for _, n in ipairs(rosterNames) do if statusOf(roster[n]) ~= 'reporting' then nr[#nr + 1] = n end end
    A('   not reporting right now: ' .. ((#nr > 0) and table.concat(nr, ', ') or 'none'))
    A('')
    for _, n in ipairs(rosterNames) do
        if parts[n] then A((parts[n]:gsub('data_[^\r\n]*\r?\n', ''):gsub('\r?\n$', '')))
        else A('### ' .. n .. ': no data yet') end
        A('')
    end
    writeReplace(REPORT_FILE, table.concat(L, '\r\n') .. '\r\n')
    lastReportAt = now
end

-- ---------- commands (used by the window; also typeable) ----------
local stopAt
local function toGroup(cmd) for _, n in ipairs(groupNames()) do mq.cmdf('/e3bct %s %s', n, cmd) end end
-- the driver's window: EQmanager shows the bots itself (DPS & bots > Bots, and the banner); this window opens
-- only when "Show DPS and Bot watcher's own windows" is ticked in EQmanager (dbwWindows). /e3watch gui shows it.
local function eqmWindows()
    local v = false
    pcall(function() local f = loadfile(mq.configDir .. '/EQmanager.lua'); local t = f and f(); v = type(t) == 'table' and t.dbwWindows == true end)
    return v
end
local showGUI = (ROLE == 'driver') and eqmWindows()
mq.bind('/e3watch', function(...)
    local a = { ... }
    local sub = string.lower(a[1] or '')
    if sub == 'stop' then
        if ROLE == 'driver' then toGroup('/e3watch stop'); stopAt = os.time() + 5 else writePart(); running = false end
    elseif sub == 'write' then writePart()
    elseif sub == 'gui' then showGUI = not showGUI
    else say('running. Report: ' .. REPORT_FILE) end
end)

-- ---------- the driver's window ----------
local actions = {}
local function queue(f) actions[#actions + 1] = f end
local function refreshRoster()
    rosterNames = { ME }
    for _, n in ipairs(groupNames()) do rosterNames[#rosterNames + 1] = n end
    for _, n in ipairs(rosterNames) do roster[n] = readLive(n) end
end
local okImGui, ImGui = pcall(require, 'ImGui')
local function colored(r, g, b, text) if ImGui.TextColored then ImGui.TextColored(r, g, b, 1, text) else ImGui.Text(text) end end
local function drawWindow()
    if not showGUI then return end
    local open, draw = ImGui.Begin('Bot watcher###dbw_botwatcher', true)
    if open == false then showGUI = false end
    if draw then
        ImGui.Text('Every toon should say "reporting". If one doesn\'t, press its Start button.')
        local tflags = 0
        if ImGuiTableFlags then tflags = (ImGuiTableFlags.Borders or 0) + (ImGuiTableFlags.RowBg or 0) end
        if ImGui.BeginTable('e3watch_roster', 5, tflags) then
            for _, h in ipairs({ 'Toon', 'Status', 'Ini is today\'s', 'Last report', '' }) do ImGui.TableSetupColumn(h) end
            ImGui.TableHeadersRow()
            for _, n in ipairs(rosterNames) do
                local t = roster[n]
                local st, r, g, b = statusOf(t)
                ImGui.TableNextRow()
                ImGui.TableNextColumn(); ImGui.Text(n)
                ImGui.TableNextColumn(); colored(r, g, b, st)
                ImGui.TableNextColumn()
                if t and t.ini and t.ini:find('^YES') then colored(0.3, 1, 0.3, 'yes')
                elseif t and t.ini and t.ini:find('^NO') then colored(1, 0.4, 0.4, 'no')
                else ImGui.Text('-') end
                ImGui.TableNextColumn(); ImGui.Text(t and ((os.time() - (tonumber(t.updated) or 0)) .. 's ago') or '-')
                ImGui.TableNextColumn()
                if n ~= ME and st ~= 'reporting' then
                    if ImGui.Button('Start##' .. n) then queue(function() mq.cmdf('/e3bct %s /lua run EQmanager/dbw/watch bot', n) end) end
                end
            end
            ImGui.EndTable()
        end
        ImGui.Text(lastReportAt > 0 and ('Report saved ' .. (os.time() - lastReportAt) .. 's ago:  ' .. REPORT_FILE)
            or ('First report in under a minute:  ' .. REPORT_FILE))
        if ImGui.Button('Start all that are not reporting') then
            queue(function()
                for _, n in ipairs(rosterNames) do
                    if n ~= ME and statusOf(roster[n]) ~= 'reporting' then mq.cmdf('/e3bct %s /lua run EQmanager/dbw/watch bot', n) end
                end
            end)
        end
        ImGui.SameLine()
        if ImGui.Button('Stop all') then queue(function() toGroup('/e3watch stop'); stopAt = os.time() + 5 end) end
    end
    ImGui.End()
end
if ROLE == 'driver' and okImGui and ImGui and mq.imgui then mq.imgui.init('dbw_botwatcher_window', drawWindow) end

-- ---------- start ----------
W(string.format('%s started on %s (%s), role %s; ini: %s', VERSION, ME, CLASS, ROLE, iniCheck))
say(ROLE == 'driver' and ('started. One report, rewritten every minute: ' .. REPORT_FILE) or 'started, reporting to the driver')
if ROLE == 'driver' then toGroup('/lua run EQmanager/dbw/watch bot') end
local lastLive, lastPart, lastRoster = 0, os.time(), 0
pcall(buildSpellText)
pcall(buildDiscText)
pcall(buildAEText)
pcall(snapshotInventory)
writeLive('running')
local okDump, Dump = pcall(require, 'EQmanager.dbw.dump')
local lastDump = 0
local function writeDump()
    if not okDump then return end
    local ok2, path, err = pcall(Dump.write, REPORT_DIR, ME)
    if ok2 and path then W('dump written: ' .. path) else W('dump problem: ' .. tostring(err or path)) end
end
while running do
    local ok, err = pcall(tick)
    if not ok then W('script error: ' .. tostring(err)) end
    mq.doevents()
    while #actions > 0 do local f = table.remove(actions, 1); local ok2, e2 = pcall(f) if not ok2 then W('action error: ' .. tostring(e2)) end end
    local now = os.time()
    if now - lastLive >= 3 then
        writeLive('running'); lastLive = now
        members = { [ME] = true }
        for _, n in ipairs(groupNames()) do members[n] = true end
        pcall(seedGroupPets)
    end
    if now - invAt >= 300 then pcall(snapshotInventory) end     -- inventory every 5 minutes (catches new loot)
    if now - lastDump >= 1800 and (now - START >= 20 or lastDump > 0) and combat ~= 'COMBAT' then lastDump = now; pcall(writeDump) end
    if now - overlayReadAt >= 300 then pcall(readOverlay) end   -- your overlay settings may have changed
    if ROLE == 'driver' then
        if now - lastRoster >= 2 then refreshRoster(); lastRoster = now end
        if now - lastPart >= 60 then writeReport(); lastPart = now; trimTimeline() end
        if stopAt and now >= stopAt then running = false end
    else
        if now - lastPart >= 60 then writePart(); lastPart = now; trimTimeline() end
    end
    mq.delay(250)
end
if ROLE == 'driver' then refreshRoster(); writeReport() else writePart() end
writeLive('stopped')
say('stopped.' .. (ROLE == 'driver' and (' Final report: ' .. REPORT_FILE) or ''))
