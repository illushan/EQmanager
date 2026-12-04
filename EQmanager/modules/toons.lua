--[[
  Toons - everything about each toon, from its scan (Scan this toon / Scan "Send to").
    Stats       every stat now (gear, buffs and AAs), its naked base, what the
                gear gives (augments too), and the rest - buffs and AAs; heroic
                stats, resists, hit points, mana, endurance, haste, regen and
                every bonus; each one explained (hover a name).
    #mystats    the server's own breakdown, line by line, explained where
                EQmanager knows the words (AC and attack only show here).
    AAs         points spent and unspent, and every AA bought: rank of max,
                reuse, cast, duration and what it does.
    Spells, Discs, Skills, Clickies, Buffs   the same kind of detail.
  Times: cast and recast in seconds, durations and reuse in minutes and
  seconds; 0 means instant or none. Each list can be searched and sorted.
]]

local mq = require('mq')

local st = { toons = {}, order = {}, sel = nil, nextLoad = 0, stamps = {}, find = '', sortLevel = false, msg = '' }

local function trim(s) return (tostring(s or ''):gsub('^%s+', ''):gsub('%s+$', '')) end
local function esc(s) return (tostring(s or ''):gsub('%%', '%%%%')) end

local BARS = nil
local function bars(core)
    if BARS == nil then
        local f = loadfile(core.scriptDir .. '/lib/bars.lua')
        local ok, m = false, nil
        if f then ok, m = pcall(f) end
        BARS = (ok and type(m) == 'table') and m or false
    end
    return BARS or nil
end

local INFO = nil
local function info(core)
    if INFO == nil then
        local f = loadfile(core.scriptDir .. '/lib/statsinfo.lua')
        local ok, m = false, nil
        if f then ok, m = pcall(f) end
        INFO = (ok and type(m) == 'table') and m or false
    end
    return INFO or nil
end

local function secs(v) -- seconds -> "1m 30s"
    v = tonumber(v)
    if not v then return '' end
    if v <= 0 then return '-' end
    if v >= 3600 then return string.format('%.1fh', v / 3600) end
    if v >= 60 then
        local m, s = math.floor(v / 60), math.floor(v % 60)
        return s > 0 and string.format('%dm %ds', m, s) or string.format('%dm', m)
    end
    return string.format('%ds', math.floor(v))
end
local function ms(v) -- milliseconds (spell cast and recast) -> "2.5s"
    v = tonumber(v)
    if not v then return '' end
    if v <= 0 then return '-' end
    if v >= 60000 then return secs(v / 1000) end
    return string.format('%.1fs', v / 1000)
end
local function n(v) return v ~= nil and tostring(v) or '' end

---------------------------------------------------------------------------
-- Scans
---------------------------------------------------------------------------
local function load(core)
    local folder = core.dumpDir() .. '/Scans'
    for _, f in ipairs(core.listDir(folder)) do
        local who = f:match('^(.+)%.lua$')
        if who then
            local path = folder .. '/' .. f
            local stamp = core.modTime(path)
            if stamp ~= st.stamps[path] then
                st.stamps[path] = stamp
                local d = core.loadData(path)
                if type(d) == 'table' then st.toons[tostring(d.name or who):lower()] = d end
            end
        end
    end
    -- #mystats taken by the button (Scans\mystats\<Toon>.lua): newer than the scan's, it wins
    local mdir = folder .. '/mystats'
    st.mys = st.mys or {}
    for _, f in ipairs(core.listDir(mdir)) do
        local who = f:match('^(.+)%.lua$')
        if who then
            local path = mdir .. '/' .. f
            local stamp = core.modTime(path)
            if stamp ~= st.stamps[path] then
                st.stamps[path] = stamp
                local d = core.loadData(path)
                if type(d) == 'table' then
                    st.mys[who:lower()] = d
                    local base = who:lower():gsub('%.skip$', '')
                    if st.waiting and st.waiting.who == base then st.waiting = nil end
                end
            end
        end
    end
    local pdir = core.dumpDir() .. '/DPS and Bot watcher/Dumps/parts'
    for _, f in ipairs(core.listDir(pdir)) do
        local who = f:match('^(.+)%.txt$')
        if who and not who:find('_live$') and not st.toons[who:lower()] then
            st.toons[who:lower()] = { name = who, time = 'no scan yet (bot watcher only)' }
        end
    end
    local order = {}
    for _, d in pairs(st.toons) do order[#order + 1] = d end
    table.sort(order, function(a, b) return tostring(a.name):lower() < tostring(b.name):lower() end)
    st.order = order
    if not st.sel or not st.toons[st.sel] then
        local me = core.me():lower()
        st.sel = st.toons[me] and me or (order[1] and tostring(order[1].name):lower()) or nil
    end
end

local function tick(ctx)
    local now = os.time()
    if now >= st.nextLoad then
        st.nextLoad = now + 10
        pcall(load, ctx.core)
    end
    if not ctx.core.shared.toonsText then ctx.core.shared.toonsText = function() return st.aiText(ctx.core) end end
    local game = ctx.core.path('game')
    if game and ctx.cfg.resolvedGame ~= game then ctx.cfg.resolvedGame = game; ctx.core.markDirty() end
    if now >= (st.nextSuggest or 0) and st.computeSuggestions then
        st.nextSuggest = now + 30
        pcall(st.computeSuggestions, ctx.core)
    end
end

---------------------------------------------------------------------------
-- Tables
---------------------------------------------------------------------------
local function table_(id, headers, rows, tipCol)
    -- click a header to sort (lib/sorttable.lua); the shared helper when there, else plain rows
    local core0 = st.core
    if core0 and core0.sortTable then core0.sortTable.table(id, headers, rows, { tipCol = tipCol, max = 500 }); return end
    local flags = ((ImGuiTableFlags and ImGuiTableFlags.RowBg) or 0) + ((ImGuiTableFlags and ImGuiTableFlags.BordersInnerH) or 0)
    if not ImGui.BeginTable(id, #headers, flags) then return end
    pcall(function()
        for _, h in ipairs(headers) do pcall(ImGui.TableSetupColumn, h) end
        pcall(ImGui.TableHeadersRow)
        for ri, r in ipairs(rows) do
            if ri > 500 then break end
            ImGui.TableNextRow()
            for ci = 1, #headers do ImGui.TableNextColumn(); ImGui.Text(esc(n(r[ci]))) end
        end
    end)
    ImGui.EndTable()
end

local function matches(needle, ...)
    if needle == '' then return true end
    for i = 1, select('#', ...) do
        local v = select(i, ...)
        if v and tostring(v):lower():find(needle, 1, true) then return true end
    end
    return false
end

---------------------------------------------------------------------------
-- Views
---------------------------------------------------------------------------
local function drawStats(core, d)
    local I = info(core)
    local s = d.stats
    if type(s) ~= 'table' then ImGui.TextColored(0.96, 0.78, 0.35, 1, 'This scan has no stats yet - scan this toon again (EQmanager 1.11 or newer).'); return end
    ImGui.TextWrapped('"Without buffs" is the naked base plus the gear (augments included); "buffs and AAs" is everything else in the total. ' .. (I and I.cap or ''))
    local B = bars(core)
    if B then
        ImGui.TextColored(0.52, 0.86, 0.62, 1, 'Where each stat comes from')
        local maxTot = 1
        for _, k in ipairs({ 'STR', 'STA', 'AGI', 'DEX', 'WIS', 'INT', 'CHA' }) do
            local now, base = s.now and s.now[k], s.base and s.base[k]
            local len = math.max(now or 0, (base or 0) + (s.gear and s.gear[k] or 0))
            if len > maxTot then maxTot = len end
        end
        for _, k in ipairs({ 'STR', 'STA', 'AGI', 'DEX', 'WIS', 'INT', 'CHA' }) do
            local now, base = s.now and s.now[k], s.base and s.base[k]
            if now and base then
                local gear = s.gear and s.gear[k] or 0
                local rest = now - base - gear
                ImGui.Text(k)
                ImGui.SameLine(48)
                if rest >= 0 then
                    B.stack({ { base, B.GREY, 'Naked base' }, { gear, B.BLUE, 'From gear' }, { rest, B.ORANGE, 'Buffs and AAs' } }, 320, 12, maxTot)
                    ImGui.SameLine()
                    ImGui.Text(tostring(now))
                else
                    -- base + gear is more than the total: those points are over the cap (or taken by a debuff) and do nothing
                    local over = -rest
                    B.stack({ { base, B.GREY, 'Naked base' }, { math.max(0, gear - over), B.BLUE, 'From gear (counted)' },
                              { over, B.RED, 'Over the cap or taken by a debuff - does not count' } }, 320, 12, maxTot)
                    ImGui.SameLine()
                    ImGui.TextColored(0.96, 0.46, 0.46, 1, string.format('%d  (%d over the cap)', now, over))
                end
            end
        end
        ImGui.Text('')
        ImGui.SameLine(48)
        B.legend({ { 'naked base', B.GREY }, { 'gear', B.BLUE }, { 'buffs and AAs', B.ORANGE }, { 'over the cap', B.RED } })
        -- resists, weakest first, the weakest in red (what a mob aiming at your weak spot meets)
        local res = {}
        for _, k in ipairs({ 'svMagic', 'svFire', 'svCold', 'svPoison', 'svDisease', 'svCorruption' }) do
            local v = s.res and s.res[k]
            if v then res[#res + 1] = { k = k, v = v } end
        end
        if #res > 0 then
            table.sort(res, function(a, b) return a.v < b.v end)
            local top = res[#res].v
            local weak = res[1].v < top * 0.9
            ImGui.TextColored(0.52, 0.86, 0.62, 1, 'Resists, weakest first')
            if not weak then ImGui.SameLine(); ImGui.TextDisabled('(all within 10%% of each other)') end
            for i, r in ipairs(res) do
                local nm = I and I.resists[r.k] and I.resists[r.k].name or r.k
                ImGui.Text(nm)
                ImGui.SameLine(90)
                B.bar(r.v / math.max(top, 1), 300, 12, (i == 1 and weak) and B.RED or B.BLUE, tostring(r.v) .. ((i == 1 and weak) and '   your weak spot' or ''))
                if ImGui.IsItemHovered() and I and I.resists[r.k] then ImGui.SetTooltip(I.resists[r.k].what) end
            end
        end
        ImGui.Separator()
    end
    local rows = {}
    for _, k in ipairs({ 'STR', 'STA', 'AGI', 'DEX', 'WIS', 'INT', 'CHA' }) do
        local now, base, gear = s.now and s.now[k], s.base and s.base[k], s.gear and s.gear[k] or 0
        local without = base and (base + gear) or nil
        local buffs = (now and without) and (now - without) or nil
        local buffsText = (buffs and buffs < 0) and string.format('0 (%d over the cap)', -buffs) or n(buffs)
        rows[#rows + 1] = { k, n(now), n(base), n(gear ~= 0 and gear or ''), n(without), buffsText, n(s.heroic and s.heroic[k]),
            tip = I and I.stats[k] and (I.stats[k].name .. ': ' .. I.stats[k].what .. '\n\nHeroic: ' .. I.heroic) or nil }
    end
    table_('tn_stats', { 'Stat', 'Now (buffs in)', 'Naked base', 'From gear', 'Without buffs', 'Buffs and AAs', 'Heroic' }, rows)
    -- pools
    local prow = {}
    for _, k in ipairs({ 'HP', 'Mana', 'Endurance', 'AC', 'Attack', 'Haste' }) do
        local v = s.pools and s.pools[k]
        local g = s.gear and s.gear[k]
        local p = I and I.pools[k]
        prow[#prow + 1] = { p and p.name or k, v ~= nil and n(v) or 'see #mystats', n(g), tip = p and p.what or nil }
    end
    for _, k in ipairs({ 'HP', 'Mana', 'Endurance' }) do
        local r = I and I.regen[k]
        prow[#prow + 1] = { r and r.name or (k .. ' regen'), n(s.regen and s.regen[k]), '', tip = r and r.what or nil }
    end
    table_('tn_pools', { 'Pool', 'Now (buffs in)', 'From gear' }, prow)
    -- resists
    local rrow = {}
    for _, k in ipairs({ 'svMagic', 'svFire', 'svCold', 'svPoison', 'svDisease', 'svCorruption', 'svPrismatic', 'svChromatic' }) do
        local r = I and I.resists[k]
        local now, gear = s.res and s.res[k], s.gearRes and s.gearRes[k]
        if now or gear then
            rrow[#rrow + 1] = { r and r.name or k, n(now), n(gear), n((now and gear) and (now - gear) or ''), tip = r and r.what or nil }
        end
    end
    table_('tn_res', { 'Resist', 'Now (buffs in)', 'From gear', 'Everything else' }, rrow)
    -- bonuses
    local brow = {}
    for k, v in pairs(s.bonus or {}) do
        local b = I and I.bonus[k]
        brow[#brow + 1] = { b and b.name or k, n(v), tip = b and b.what or nil }
    end
    table.sort(brow, function(a, b) return a[1] < b[1] end)
    if #brow > 0 then table_('tn_bonus', { 'Bonus', 'Now' }, brow) end
    ImGui.TextDisabled('Hover a name for what it does in the game.')
end

local function mystatsTable(core, I, lines, id)
    local rows, loose = {}, {}
    for _, line in ipairs(lines or {}) do
        local sec, P = I.pairs(line)
        if #P > 0 then
            for _, p in ipairs(P) do
                rows[#rows + 1] = { sec ~= '' and sec or '-', p.key, p.value, I.explainKey(p.key) or '', tip = I.explainKey(p.key) }
            end
        else
            loose[#loose + 1] = line
        end
    end
    if #rows > 0 then table_(id, { 'Part', 'Stat', 'Value', 'What it means' }, rows) end
    for _, l in ipairs(loose) do
        ImGui.Text(esc(l))
        local why = I.explainLine(l)
        if why then ImGui.TextDisabled(esc('      ' .. why)) end
    end
end

local function drawMystats(core, d)
    local I = info(core)
    local who = tostring(d.name)
    local C = st.cfg or {}
    local mp = ImGui.Checkbox('Read the #mystats popup##tn_mspop', C.mystatsPopup == true)
    if type(mp) == 'boolean' and mp ~= (C.mystatsPopup == true) then C.mystatsPopup = mp; core.markDirty(); core.save() end
    if ImGui.IsItemHovered() then ImGui.SetTooltip('On some servers #mystats puts its numbers in a popup window, which chat and the log never see.\nOn: EQmanager reads that popup and closes it. Reading a window\'s text crashed toons before (that was the chat window) - try it on one toon first.') end
    ImGui.SameLine()
    if ImGui.Button(core.withIcon('FA_COMMENT', 'Get #mystats for ' .. who) .. '##tn_mystats') then
        -- runs on that toon: it targets itself, says #mystats, takes the readout off the chat and saves it here
        if who:lower() == core.me():lower() then core.runHere('/lua run EQmanager/mystats')
        else core.sendTo(who, '/lua run EQmanager/mystats') end
        st.waiting = { who = who:lower(), at = os.time() }
        st.nextLoad = os.time() + 2
        st.msg = 'Asked ' .. who .. ' for #mystats - it shows here in about 5 seconds.'
    end
    if ImGui.IsItemHovered() then ImGui.SetTooltip(esc(who .. ' targets itself, says #mystats, and the readout from its chat window comes here (its pet too). Its target is put back after.')) end
    if st.waiting and st.waiting.who == who:lower() then
        ImGui.SameLine()
        if os.time() - st.waiting.at < 20 then
            ImGui.TextColored(0.96, 0.78, 0.35, 1, esc(string.format('waiting for %s... %ds', who, os.time() - st.waiting.at)))
            st.nextLoad = math.min(st.nextLoad, os.time() + 1)
        else
            ImGui.TextColored(0.96, 0.46, 0.46, 1, 'Nothing came back in 20 seconds - is EQmanager on that toon, and is it in the game?')
        end
    end
    local sk = st.mys and st.mys[who:lower() .. '.skip']
    if type(sk) == 'table' and sk.skipped then
        local mb0 = st.mys[who:lower()]
        if not (type(mb0) == 'table' and tostring(mb0.at or '') > tostring(sk.at or '')) then
            ImGui.TextColored(0.96, 0.70, 0.36, 1, esc(core.withIcon('FA_PAUSE', who .. ' did not take #mystats at ' .. tostring(sk.at) .. ': ' .. sk.skipped .. '.')))
        end
    end
    -- the newest readout: from the button (Scans\mystats) or from the last scan
    local m = d.mystats
    local mb = st.mys and st.mys[who:lower()]
    if type(mb) == 'table' and (type(m) ~= 'table' or tostring(mb.at or '') >= tostring(m.at or '')) then
        m = { lines = mb.lines, at = mb.at, from = mb.from, raw = mb.raw, note = mb.note, popups = mb.popups, popupLines = mb.popupLines }
        d.petMystats = mb.pet and { lines = mb.pet.lines, name = mb.pet.name } or d.petMystats
    end
    if type(m) ~= 'table' or #(m.lines or {}) == 0 then
        ImGui.TextDisabled('No #mystats in this scan yet - scan this toon again (it targets the toon itself, sends /say #mystats and keeps the answer).')
    elseif I then
        ImGui.TextDisabled(esc('Taken ' .. tostring(m.at) .. (m.from and ('  (from ' .. m.from .. ')') or '')))
        mystatsTable(core, I, m.lines, 'tn_mys')
        if #(m.lines) <= 2 then
            -- the rest is in the #mystats window that pops up: say so, and offer to read it
            local popped = false
            for _, w in ipairs(type(m.popups) == 'table' and m.popups or {}) do if w == 'LargeDialogWindow' then popped = true end end
            local C = st.cfg or {}
            if popped and C.mystatsPopup ~= true then
                ImGui.TextColored(0.96, 0.78, 0.35, 1, 'The rest of #mystats is in the window that pops up. Tick "Read the #mystats popup" (above) and press the button again.')
                if ImGui.SmallButton('Turn it on and get #mystats again##tn_mspopgo') then
                    C.mystatsPopup = true; core.markDirty(); core.save()
                    if who:lower() == core.me():lower() then core.runHere('/lua run EQmanager/mystats') else core.sendTo(who, '/lua run EQmanager/mystats') end
                end
            else
                ImGui.TextColored(0.96, 0.78, 0.35, 1, esc(m.note or 'Only the first line came through: the rest is in the #mystats window that pops up. Tick "Read the #mystats popup" (above) and press the button again.'))
            end
        end
        if type(m.raw) == 'table' and #m.raw > 0 and ImGui.CollapsingHeader(esc(string.format('Everything that came back (%d lines)', #m.raw)) .. '###tn_mysraw') then
            for i, l in ipairs(m.raw) do if i > 200 then break end; ImGui.TextDisabled(esc(l)) end
        end
    end
    local pm = d.petMystats
    if type(pm) == 'table' and #(pm.lines or {}) > 0 and I then
        ImGui.Separator()
        ImGui.TextColored(0.52, 0.86, 0.62, 1, esc(core.withIcon('FA_PAW', 'Your pet' .. (pm.name and pm.name ~= '' and (': ' .. pm.name) or ''))))
        mystatsTable(core, I, pm.lines, 'tn_pmys')
    end
end

local function drawAAs(core, d)
    local p = d.aaPoints or {}
    ImGui.TextColored(0.95, 0.85, 0.45, 1, esc(string.format('AA points: %s unspent, %s spent, %s in all', n(p.unspent), n(p.spent), n(p.total))))
    local B = bars(core)
    if B and p.spent and p.unspent then
        local all = math.max(1, (p.spent or 0) + (p.unspent or 0))
        B.bar(p.spent / all, -1, 14, B.BLUE, string.format('%s spent  |  %s unspent', n(p.spent), n(p.unspent)))
        if (p.unspent or 0) > 0 and ImGui.IsItemHovered() then ImGui.SetTooltip('Unspent points can buy AAs now (Alt + A in game).') end
    end
    local needle = trim(st.find):lower()
    local rows = {}
    for _, a in ipairs(d.aas or {}) do
        if matches(needle, a.name, a.spell, a.desc) then
            local rank = a.maxRank and (n(a.rank) .. ' of ' .. n(a.maxRank)) or n(a.rank)
            rows[#rows + 1] = { a.name, rank, secs(a.reuse), ms(a.cast), secs(a.duration), a.spell or '(passive)', n(a.cost),
                tip = (a.desc and a.desc ~= '') and a.desc or (a.spell and ('Fires ' .. a.spell) or 'A passive ability: always on.') }
        end
    end
    table.sort(rows, function(x, y) return x[1]:lower() < y[1]:lower() end)
    ImGui.TextDisabled(esc(string.format('%d AAs bought%s. Hover a name for what it does.', #(d.aas or {}), needle ~= '' and (', ' .. #rows .. ' match') or '')))
    table_('tn_aas', { 'AA', 'Rank', 'Reuse', 'Cast', 'Lasts', 'Its effect', 'Cost' }, rows)
end

local function drawSpellList(core, list, id, cost)
    local needle = trim(st.find):lower()
    local rows = {}
    for _, sp in ipairs(list or {}) do
        if matches(needle, sp.name, sp.school, sp.target, sp.desc) then
            rows[#rows + 1] = { sp.name, n(sp.level), n(cost == 'end' and sp.endurance or sp.mana), ms(sp.cast), ms(sp.recast), secs(sp.duration),
                n(sp.target), n(sp.school), tip = sp.desc, level = sp.level or 0 }
        end
    end
    if st.sortLevel then
        table.sort(rows, function(x, y) if x.level ~= y.level then return x.level > y.level end return x[1]:lower() < y[1]:lower() end)
    else
        table.sort(rows, function(x, y) return x[1]:lower() < y[1]:lower() end)
    end
    ImGui.TextDisabled(esc(string.format('%d in all%s.', #(list or {}), needle ~= '' and (', ' .. #rows .. ' match') or '')))
    table_(id, { 'Name', 'Level', cost == 'end' and 'Endurance' or 'Mana', 'Cast', 'Recast', 'Lasts', 'Target', 'School' }, rows)
end

-- The bot watcher's own file for this toon (written on that toon all the time):
-- <dump folder>\DPS and Bot watcher\Dumps\parts\<Toon>.txt, in "-- TITLE" sections
local parts = {}
local function readPart(core, name)
    local path = core.dumpDir() .. '/DPS and Bot watcher/Dumps/parts/' .. tostring(name) .. '.txt'
    local stamp = core.modTime(path)
    local c = parts[path]
    if c and c.stamp == stamp then return c end
    local text = stamp and core.readFile(path)
    local out = { stamp = stamp, sections = {}, head = {} }
    if text then
        local cur = nil
        for line in (text .. '\n'):gmatch('([^\n]*)\n') do
            line = line:gsub('\r', '')
            local title = line:match('^%-%- (.*)$')
            if title then
                cur = { title = title, lines = {} }
                out.sections[#out.sections + 1] = cur
                local sp, un = title:match('^AA: (%d+) spent, (%d+) unspent')
                if sp then out.aaSpent, out.aaUnspent = tonumber(sp), tonumber(un) end
            elseif cur then
                if line:match('%S') then cur.lines[#cur.lines + 1] = line end
            elseif line:match('%S') and not line:match('^#+$') then
                out.head[#out.head + 1] = line:gsub('^### ', '')
            end
        end
    end
    parts[path] = out
    return out
end

local OPEN_FIRST = { ['FLAGS'] = true, ['POSSIBLE UPGRADES'] = true, ['AUG SWAPS THAT LOOK BETTER'] = true }
local function drawWatcher(core, d)
    local P = readPart(core, d.name)
    if not P.stamp then
        ImGui.TextDisabled('No bot watcher file for this toon yet - DPS & bots writes one on every toon it runs on.')
        return
    end
    ImGui.TextDisabled(esc('Written by the bot watcher on ' .. tostring(d.name) .. ', ' .. os.date('%Y-%m-%d %H:%M', P.stamp) .. '. It is rewritten every minute while it runs.'))
    for _, h in ipairs(P.head) do ImGui.Text(esc(h)) end
    for i, sec in ipairs(P.sections) do
        local short = sec.title:match('^([^:(]+)') or sec.title
        short = short:gsub('%s+$', '')
        local flags = 0
        for k in pairs(OPEN_FIRST) do if short:find(k, 1, true) then flags = (ImGuiTreeNodeFlags and ImGuiTreeNodeFlags.DefaultOpen) or 0 end end
        local count = #sec.lines
        if ImGui.CollapsingHeader(esc(short .. (count > 0 and string.format('  (%d)', count) or '')) .. '###tn_bw' .. i, flags) then
            if #sec.title > #short then ImGui.TextWrapped(esc(sec.title)) end
            for li, line in ipairs(sec.lines) do
                if li > 300 then ImGui.TextDisabled('...'); break end
                ImGui.TextWrapped(esc(line))
            end
        end
    end
end

-- what the bot watcher file adds to the suggestions
local function partCounts(P)
    local c = { upgrades = 0, augSwaps = 0, emptyAugs = 0, notUsed = 0 }
    for _, sec in ipairs(P.sections or {}) do
        local t = sec.title
        local real = 0
        for _, l in ipairs(sec.lines) do if not l:lower():find('^%s*none') then real = real + 1 end end
        if t:find('^POSSIBLE UPGRADES') then c.upgrades = real
        elseif t:find('^AUG SWAPS THAT LOOK BETTER') then c.augSwaps = real
        elseif t:find('^EMPTY AUG SLOTS') then c.emptyAugs = real
        elseif t:find('^NOT USED YET') then
            local list = t:match('^NOT USED YET:%s*(.*)$') or ''
            for _ in list:gmatch('[^,]+') do c.notUsed = c.notUsed + 1 end
        end
    end
    return c
end

-- items this toon's E3 ini names (its clickies): swapping one in or out can stop an ini line
local iniCache = {}
local function iniText(core, name)
    local dir = core.path('e3inis')
    if not dir then return nil end
    local path = dir .. '/' .. tostring(name) .. tostring(core.iniSuffix() or '') .. '.ini'
    local stamp = core.modTime(path)
    local c = iniCache[path]
    if c and c.stamp == stamp then return c.text end
    local t = stamp and core.readFile(path)
    iniCache[path] = { stamp = stamp, text = t and t:lower() or nil }
    return iniCache[path].text
end
local function iniRisks(core, d, results)
    local t = iniText(core, d.name)
    if not t then return end
    for _, r in ipairs(results or {}) do
        if r.worn and r.worn.name and t:find(r.worn.name:lower(), 1, true) then
            r.risks[#r.risks + 1] = { level = 'big', text = string.format('%s is named in %s\'s E3 ini (a clicky): if its click must be worn, taking it off stops that line.', r.worn.name, tostring(d.name)) }
            if r.verdict == 'upgrade' then r.verdict = 'catch' end
        end
        if r.item and r.item.name and t:find(r.item.name:lower(), 1, true) then
            r.risks[#r.risks + 1] = { level = 'info', text = string.format('%s is already in the E3 ini as a clicky - wearing it is fine; check the line still has /CastType|Item.', r.item.name) }
        end
    end
end

-- the upgrade check's counts for the suggestions (when the scan has the gear), and whether the class melees
local UPC = {}
local function upgradeCounts(core, d, c)
    local function lib(n)
        local f = loadfile(core.scriptDir .. '/lib/' .. n .. '.lua')
        local ok, m = false, nil
        if f then ok, m = pcall(f) end
        return (ok and type(m) == 'table') and m or nil
    end
    UPC.C = UPC.C or lib('classvalue')
    UPC.U = UPC.U or lib('upgrade')
    local prof = UPC.C and UPC.C.of(d.class)
    c.meleeClass = prof and (prof.role == 'melee' or prof.role == 'tank' or prof.role == 'support') or false
    if UPC.C and UPC.U and type(d.gear) == 'table' then
        local ok, res = pcall(UPC.U.evaluate, d, UPC.C)
        if ok and type(res) == 'table' then
            pcall(iniRisks, core, d, res)
            c.realUp, c.catchUp, c.roughOnly = 0, 0, 0
            for _, r in ipairs(res) do
                if r.verdict == 'upgrade' then c.realUp = c.realUp + 1
                elseif r.verdict == 'catch' then c.realUp = c.realUp + 1; c.catchUp = c.catchUp + 1
                elseif r.roughNew > r.roughOld then c.roughOnly = c.roughOnly + 1 end
            end
        end
    end
    return c
end

local SUG = nil
local function suggestLib(core)
    if SUG == nil then
        local f = loadfile(core.scriptDir .. '/lib/suggest.lua')
        local ok, m = false, nil
        if f then ok, m = pcall(f) end
        SUG = (ok and type(m) == 'table') and m or false
    end
    return SUG or nil
end

-- every toon's suggestions, for this tab and for Home (core.shared.suggestions)
st.computeSuggestions = function(core)
    local G = suggestLib(core)
    if not G then return end
    local all, out = {}, {}
    for _, d in ipairs(st.order) do if d.stats then all[#all + 1] = d end end
    for _, d in ipairs(st.order) do
        local mb = st.mys and st.mys[tostring(d.name):lower()]
        d.hasMystats = type(mb) == 'table' and #(mb.lines or {}) > 3
        local ok, list = pcall(G.forToon, d, all, upgradeCounts(core, d, partCounts(readPart(core, d.name))))
        if ok then out[#out + 1] = { name = d.name, class = d.class, list = list } end
    end
    core.shared.suggestions = out
    core.shared.suggestLevels = G.LEVELS
end

local function drawSuggestions(core, d)
    local G = suggestLib(core)
    if not G then ImGui.TextDisabled('lib/suggest.lua is missing.'); return end
    local mb = st.mys and st.mys[tostring(d.name):lower()]
    d.hasMystats = type(mb) == 'table' and #(mb.lines or {}) > 3
    local all = {}
    for _, o in ipairs(st.order) do if o.stats then all[#all + 1] = o end end
    local list = G.forToon(d, all, upgradeCounts(core, d, partCounts(readPart(core, d.name))))
    if #list == 0 then ImGui.TextColored(0.40, 0.86, 0.52, 1, esc(core.withIcon('FA_CHECK_CIRCLE', 'Nothing to suggest for ' .. tostring(d.name) .. ' right now.'))); return end
    ImGui.TextDisabled('Worked out from this toon\'s scan and its bot watcher file. Hover one for why.')
    for i, g in ipairs(list) do
        local L = G.LEVELS[g.level] or G.LEVELS.idea
        ImGui.TextColored(L.color[1], L.color[2], L.color[3], 1, esc(core.withIcon(L.icon, L.label .. ':')))
        ImGui.SameLine()
        ImGui.Text(esc(g.text))
        if ImGui.IsItemHovered() then ImGui.SetTooltip(esc(g.why)) end
        if g.view then
            ImGui.SameLine()
            if ImGui.SmallButton('Show me##tn_sg' .. i) then st.view = g.view end
        end
    end
end

local LIBS = {}
local function libOf(core, name)
    if LIBS[name] == nil then
        local f = loadfile(core.scriptDir .. '/lib/' .. name .. '.lua')
        local ok, m = false, nil
        if f then ok, m = pcall(f) end
        LIBS[name] = (ok and type(m) == 'table') and m or false
    end
    return LIBS[name] or nil
end

-- every wearable item in bags, weighed for this toon (lib/upgrade.lua with lib/classvalue.lua)
local function drawUpgrades(core, d)
    local C, U = libOf(core, 'classvalue'), libOf(core, 'upgrade')
    if not (C and U) then ImGui.TextDisabled('lib/classvalue.lua or lib/upgrade.lua is missing.'); return end
    local res, err, info = U.evaluate(d, C)
    if res then iniRisks(core, d, res) end
    if not res then
        ImGui.TextColored(0.96, 0.78, 0.35, 1, esc('No upgrade check yet: ' .. tostring(err) .. '.'))
        ImGui.TextDisabled('Until then, Toons > Bot watcher has the bot watcher\'s rough list - it ignores caps and effects, so check each one.')
        return
    end
    ImGui.TextWrapped(esc(string.format('Each wearable item in your bags against what it would replace, weighed for a %s (%s). Stats over their cap count for nothing; worn haste only counts the best; a weak resist counts three times; focus effects, weapons and two-handers are counted; what you would lose is listed. These are judgements, not the server\'s numbers - check an item before you swap.',
        info.prof.name, info.prof.role)))
    local caps = {}
    for k, v in pairs(info.caps) do caps[#caps + 1] = k .. ' (' .. v .. ')' end
    if #caps > 0 then ImGui.TextDisabled(esc('At their cap now: ' .. table.concat(caps, ', ') .. ' - more of these does nothing.')) end
    local shown, rough = 0, 0
    for i, r in ipairs(res) do
        local roughSays = r.roughNew > r.roughOld
        if r.verdict == 'upgrade' or r.verdict == 'catch' or (roughSays and st.showRough) then
            shown = shown + 1
            ImGui.PushID('up' .. i)
            local V = U.VERDICTS[r.verdict]
            ImGui.TextColored(V.color[1], V.color[2], V.color[3], 1, esc(core.withIcon(V.icon, V.label)))
            ImGui.SameLine()
            ImGui.Text(esc(string.format('%s  (%s)  for your %s', r.item.name, tostring(r.item.where), r.slotName)))
            if ImGui.IsItemHovered() and pcall(ImGui.BeginTooltip) then
                pcall(ImGui.PushTextWrapPos, 460)
                ImGui.Text(esc(string.format('Replaces %s. Worth %+d (in hit-point terms) to a %s.', r.worn and r.worn.name or 'nothing (the slot is empty)', math.floor(r.delta), info.prof.name)))
                table.sort(r.parts, function(a, b) return math.abs(a.value) > math.abs(b.value) end)
                for k = 1, math.min(8, #r.parts) do
                    local p = r.parts[k]
                    ImGui.Text(esc(string.format('  %+6d  %s%s', math.floor(p.value), p.label, p.note and ('  (' .. p.note .. ')') or '')))
                end
                pcall(ImGui.PopTextWrapPos)
                pcall(ImGui.EndTooltip)
            end
            for _, g in ipairs(r.gains or {}) do ImGui.TextDisabled(esc('      + ' .. g)) end
            for _, k in ipairs(r.risks or {}) do
                if k.level == 'big' then ImGui.TextColored(0.96, 0.46, 0.46, 1, esc('      ' .. core.withIcon('FA_EXCLAMATION_TRIANGLE', k.text)))
                else ImGui.TextDisabled(esc('      ' .. k.text)) end
            end
            if roughSays and r.verdict ~= 'upgrade' and r.verdict ~= 'catch' then ImGui.TextDisabled('      The bot watcher\'s rough score calls this an upgrade; weighed for this class it is not.') end
            ImGui.PopID()
        end
        if roughSays and r.verdict ~= 'upgrade' and r.verdict ~= 'catch' then rough = rough + 1 end
    end
    if shown == 0 then ImGui.TextColored(0.40, 0.86, 0.52, 1, 'Nothing in your bags is better than what you wear, weighed this way.') end
    local v = ImGui.Checkbox(string.format('Also show the %d the rough score calls upgrades but are not##tn_uprough', rough), st.showRough == true)
    if type(v) == 'boolean' then st.showRough = v end
end

-- what counts for this toon's class, and why
local function drawClassValue(core, d)
    local C = libOf(core, 'classvalue')
    local prof = C and C.of(d.class)
    if not prof then ImGui.TextDisabled('No profile for this class.'); return end
    ImGui.TextColored(0.52, 0.86, 0.62, 1, esc(core.withIcon('FA_STAR', 'What counts for a ' .. prof.name)))
    ImGui.TextWrapped(esc(prof.why))
    ImGui.TextDisabled(esc('In your group: ' .. (C.SYNERGY[prof.role] or '')))
    local rows = {}
    for k, wgt in pairs(prof.w) do if wgt > 0 and C.BASE[k] then rows[#rows + 1] = { k, wgt * C.BASE[k], wgt } end end
    table.sort(rows, function(a, b) return a[2] > b[2] end)
    local B = bars(core)
    local top = rows[1] and rows[1][2] or 1
    ImGui.TextColored(0.52, 0.86, 0.62, 1, 'One point of each, worth (in hit-point terms):')
    for i, r in ipairs(rows) do
        if i > 24 then break end
        ImGui.Text(esc(r[1]))
        ImGui.SameLine(150)
        if B then B.bar(r[2] / top, 220, 10, (r[3] >= 1.3 and B.GREEN) or (r[3] >= 0.8 and B.BLUE) or B.GREY, string.format('%.0f', r[2])) else ImGui.Text(string.format('%.0f', r[2])) end
    end
    local foc = {}
    for t, wv in pairs(prof.focus or {}) do foc[#foc + 1] = { t, wv } end
    table.sort(foc, function(a, b) return a[2] > b[2] end)
    if #foc > 0 then
        local names = {}
        for _, f in ipairs(foc) do names[#names + 1] = (C.FOCUS_NAMES[f[1]] or f[1]) .. string.format(' (x%.1f)', f[2]) end
        ImGui.TextWrapped(esc('Focus effects, most useful first: ' .. table.concat(names, ', ') .. '.'))
    else
        ImGui.TextDisabled('No spell focus helps this class much.')
    end
    ImGui.TextDisabled('Heroic stats are worth several normal points and count past the cap. A resist this toon is weak in counts three times. These are judgements from how the class plays, not server numbers.')
end

-- every toon in text, for the one dump for the AI (Files > One dump for the AI)
st.aiText = function(core)
    local out = {}
    local function A(x) out[#out + 1] = x or '' end
    local G = suggestLib(core)
    local C, U = libOf(core, 'classvalue'), libOf(core, 'upgrade')
    local all = {}
    for _, o in ipairs(st.order) do if o.stats then all[#all + 1] = o end end
    for _, d in ipairs(st.order) do
        A(string.format('######## %s - %s %s - scanned %s (scan version %s)', tostring(d.name), tostring(d.class or '?'), tostring(d.level or '?'), tostring(d.time), tostring(d.version or '?')))
        local p = d.aaPoints or {}
        local P = readPart(core, d.name)
        if not (p.spent or p.unspent) and P.aaSpent then p = { spent = P.aaSpent, unspent = P.aaUnspent } end
        A(string.format('AA points: %s unspent, %s spent', tostring(p.unspent or '?'), tostring(p.spent or '?')))
        local sx = d.stats
        if type(sx) == 'table' then
            local row = {}
            for _, k in ipairs({ 'STR', 'STA', 'AGI', 'DEX', 'WIS', 'INT', 'CHA' }) do
                local now, base, gear = sx.now and sx.now[k], sx.base and sx.base[k], sx.gear and sx.gear[k] or 0
                if now then
                    local over = base and (base + gear - now) or 0
                    row[#row + 1] = string.format('%s %d (base %s, gear %d%s)', k, now, tostring(base or '?'), gear, over > 0 and string.format(', %d OVER CAP', over) or '')
                end
            end
            A('Stats: ' .. table.concat(row, '; '))
            local r = {}
            for _, k in ipairs({ 'svMagic', 'svFire', 'svCold', 'svPoison', 'svDisease', 'svCorruption' }) do if sx.res and sx.res[k] then r[#r + 1] = k:sub(3) .. ' ' .. sx.res[k] end end
            A('Resists: ' .. table.concat(r, ', '))
            local pl = {}
            for k, v in pairs(sx.pools or {}) do pl[#pl + 1] = k .. ' ' .. tostring(v) end
            table.sort(pl)
            A('Pools: ' .. table.concat(pl, ', ') .. string.format('   Regen: HP %s, mana %s, end %s', tostring((sx.regen or {}).HP), tostring((sx.regen or {}).Mana), tostring((sx.regen or {}).Endurance)))
            local bo = {}
            for k, v in pairs(sx.bonus or {}) do bo[#bo + 1] = k:gsub('Bonus$', '') .. ' ' .. tostring(v) end
            table.sort(bo)
            A('Bonuses (MacroQuest; 35 / 100 are item caps): ' .. table.concat(bo, ', '))
        end
        local mb = st.mys and st.mys[tostring(d.name):lower()]
        local m = (type(mb) == 'table' and #(mb.lines or {}) > 0) and mb or d.mystats
        if type(m) == 'table' and #(m.lines or {}) > 0 then
            A('#mystats (' .. tostring(m.at) .. (m.from and (', from ' .. m.from) or '') .. '):')
            for _, l in ipairs(m.lines) do A('   ' .. l) end
            if m.note then A('   note: ' .. m.note) end
            if type(m.popups) == 'table' then A('   popup windows open after #mystats: ' .. (#m.popups > 0 and table.concat(m.popups, ', ') or 'none') .. (m.popupLines and (' (read ' .. m.popupLines .. ' lines from it)') or '')) end
            if type(m.raw) == 'table' and #m.raw > 0 then
                A('   everything that came back (' .. #m.raw .. ' lines, the first 40):')
                for i, l in ipairs(m.raw) do if i > 40 then break end; A('      ' .. l) end
            end
        end
        local cur = d.currency
        if type(cur) == 'table' then
            local parts = {}
            for k, v in pairs(cur.alt or {}) do parts[#parts + 1] = k .. ' ' .. v end
            for k, v in pairs(cur.items or {}) do parts[#parts + 1] = k .. ' ' .. v end
            local ids = {}
            for k, v in pairs(cur.byId or {}) do ids[#ids + 1] = '#' .. k .. '=' .. v end
            table.sort(ids)
            A('Currency: ' .. (#parts > 0 and table.concat(parts, ', ') or 'none by name') .. string.format('; radiant %s, ebon %s', tostring(cur.radiant or 0), tostring(cur.ebon or 0)) ..
                (#ids > 0 and ('; by number: ' .. table.concat(ids, ' ')) or ''))
            for i, row in ipairs(cur.window or {}) do if i > 30 then break end; A('   currency window row: ' .. table.concat(row, ' | ')) end
        end
        if type(d.lockouts) == 'table' and #d.lockouts > 0 then
            local L2 = {}
            for _, l in ipairs(d.lockouts) do L2[#L2 + 1] = string.format('%s - %s (%dh left at the scan)', l.expedition, l.event, math.floor((l.left or 0) / 3600)) end
            A('Lockouts: ' .. table.concat(L2, '; '))
        end
        if G then
            local ok, list = pcall(G.forToon, d, all, upgradeCounts(core, d, partCounts(P)))
            if ok and #list > 0 then
                A('Suggestions:')
                for _, g in ipairs(list) do A(string.format('   [%s] %s - %s', g.level, g.text, g.why)) end
            end
        end
        if C and U then
            local ok, res = pcall(U.evaluate, d, C)
            if ok and type(res) == 'table' then
                pcall(iniRisks, core, d, res)
                A('Upgrades in bags (weighed for the class, caps and effects counted; best first):')
                local n = 0
                for _, r in ipairs(res) do
                    if r.verdict == 'upgrade' or r.verdict == 'catch' or r.roughNew > r.roughOld then
                        n = n + 1
                        if n > 25 then break end
                        table.sort(r.parts, function(a, b) return math.abs(a.value) > math.abs(b.value) end)
                        local top = {}
                        for i = 1, math.min(4, #r.parts) do top[#top + 1] = string.format('%s %+d', r.parts[i].label, math.floor(r.parts[i].value)) end
                        A(string.format('   %-22s %s (%s) for %s, replacing %s: %+d [%s]', r.verdict, r.item.name, tostring(r.item.where), r.slotName,
                            r.worn and r.worn.name or 'nothing', math.floor(r.delta), table.concat(top, '; ')))
                        for _, k in ipairs(r.risks or {}) do A('        ' .. k.level .. ': ' .. k.text) end
                    end
                end
                if n == 0 then A('   none') end
            elseif type(res) ~= 'table' then
                A('Upgrades: not checked (' .. tostring(select(2, U.evaluate(d, C))) .. ')')
            end
        end
        A('')
    end
    return table.concat(out, '\r\n')
end

-- focus effects, as FocusEffects shows them, for this toon and the crew (from the scan's gear in full)
local FOCUSNAME = { damage = 'Spell damage', heal = 'Healing', resist = 'Spell resist chance', casttime = 'Casting speed', duration = 'Duration',
    range = 'Range', hate = 'Hate', reagent = 'Reagent use', manacost = 'Mana cost', stuntime = 'Stun time', petpower = 'Pet power', spa174 = 'Focus (174)', spa175 = 'Focus (175)' }
local WARN = { 'Cleave', 'Ferocity', 'Dodge', 'Parry' }
local function focusList(d)
    local out, unread, worn = {}, {}, {}
    local g = type(d.gear) == 'table' and d.gear or {}
    for _, it in pairs(g.worn or {}) do
        local function take(f, from)
            if f.type then out[#out + 1] = { f = f, from = from }
            else unread[#unread + 1] = { name = f.name, from = from, raw = it.focusRaw and it.focusRaw[f.name] } end
        end
        local typedNames = {}
        for _, f in ipairs(it.focus or {}) do take(f, it.name); typedNames[f.name or ''] = true end
        for _, e in ipairs({ 'focus', 'focus2' }) do
            local nm = it.fx and it.fx[e]
            if nm and not typedNames[nm] then unread[#unread + 1] = { name = nm, from = it.name, raw = it.focusRaw and it.focusRaw[nm] } end
        end
        for _, f in ipairs(it.augFocus or {}) do take(f, it.name .. ' (' .. tostring(f.aug) .. ')') end
        if it.fx and it.fx.worn then worn[#worn + 1] = { name = it.fx.worn, from = it.name } end
        for _, w in ipairs(it.augWorn or {}) do worn[#worn + 1] = { name = w.name, from = it.name .. ' (' .. tostring(w.aug) .. ')' } end
    end
    return out, unread, worn
end
local function drawFocus(core, d)
    if type(d.gear) ~= 'table' then ImGui.TextColored(0.96, 0.78, 0.35, 1, 'No gear in this scan yet - scan this toon again (EQmanager 1.15 or newer).'); return end
    local list, unread, worn = focusList(d)
    local rows = {}
    for _, x in ipairs(list) do
        rows[#rows + 1] = { FOCUSNAME[x.f.type] or x.f.type, tostring(x.f.value or '?') .. '%', x.f.level and ('up to ' .. x.f.level) or '', x.f.resist or '', x.f.kind or '', x.f.name or '', x.from,
            keys = { FOCUSNAME[x.f.type] or x.f.type, tonumber(x.f.value) or 0, tonumber(x.f.level) or 0, x.f.resist or '', x.f.kind or '', (x.f.name or ''):lower(), x.from:lower() } }
    end
    ImGui.TextColored(0.52, 0.86, 0.62, 1, esc(core.withIcon('FA_CROSSHAIRS', string.format('%d focus effects on worn gear and its augments', #rows))))
    table_('tn_focus', { 'Effect', 'Value', 'Spell level', 'Resist', 'Kind', 'Focus', 'From' }, rows)
    if #worn > 0 then
        ImGui.TextColored(0.52, 0.86, 0.62, 1, 'Worn effects')
        for _, w in ipairs(worn) do
            local hot = false
            for _, k in ipairs(WARN) do if tostring(w.name):find(k) then hot = true end end
            if hot then ImGui.TextColored(0.97, 0.83, 0.42, 1, esc(string.format('  %s  - %s', w.name, w.from)))
            else ImGui.TextDisabled(esc(string.format('  %s  - %s', w.name, w.from))) end
        end
        ImGui.TextDisabled('Gold: Cleave, Ferocity, Dodge or Parry (the ones FocusEffects watches). Only the best of each kind counts.')
    end
    if #unread > 0 then
        ImGui.TextColored(0.96, 0.78, 0.35, 1, esc(string.format('%d focus effect%s EQmanager cannot read yet (so Upgrades does not compare them):', #unread, #unread == 1 and '' or 's')))
        for _, u in ipairs(unread) do
            local raw = {}
            for _, r in ipairs(u.raw or {}) do raw[#raw + 1] = string.format('%d:%d/%d', r[1], r[2], r[3]) end
            ImGui.TextDisabled(esc(string.format('  %s  - %s%s', tostring(u.name), tostring(u.from), #raw > 0 and ('   [' .. table.concat(raw, ' ') .. ']') or '')))
        end
        ImGui.TextDisabled('The numbers are each effect\'s attribute:base/base2 - send the one dump and these can be taught to EQmanager.')
    end
    -- the crew: each toon's best of each kind
    local types, seen = {}, {}
    local best = {}
    for _, o in ipairs(st.order) do
        local l = focusList(o)
        best[o.name] = {}
        for _, x in ipairs(l) do
            local t = x.f.type
            if not seen[t] then seen[t] = true; types[#types + 1] = t end
            if (tonumber(x.f.value) or 0) > (best[o.name][t] or 0) then best[o.name][t] = tonumber(x.f.value) or 0 end
        end
    end
    if #types > 0 then
        table.sort(types, function(a, b) return (FOCUSNAME[a] or a) < (FOCUSNAME[b] or b) end)
        ImGui.Separator()
        ImGui.TextColored(0.52, 0.86, 0.62, 1, 'The crew: each toon\'s best of each kind (read focus effects only)')
        local heads = { 'Effect' }
        for _, o in ipairs(st.order) do heads[#heads + 1] = o.name end
        local crew = {}
        for _, t in ipairs(types) do
            local r = { FOCUSNAME[t] or t, keys = { FOCUSNAME[t] or t } }
            for i, o in ipairs(st.order) do local v = best[o.name][t]; r[i + 1] = v and (v .. '%') or '-'; r.keys[i + 1] = v or 0 end
            crew[#crew + 1] = r
        end
        table_('tn_focus_crew', heads, crew)
    end
end

-- the whole crew side by side
local function mystatsValue(lines, key)
    for _, l in ipairs(lines or {}) do
        local v = tostring(l):match(key .. ':%s*(%-?%d+)')
        if v then return tonumber(v) end
    end
    return nil
end
local function drawCrew(core)
    local B = bars(core)
    local list = {}
    for _, d in ipairs(st.order) do if d.stats or d.aaPoints then list[#list + 1] = d end end
    if #list == 0 then ImGui.TextDisabled('No scans with stats yet - Scan "Send to".'); return end
    local maxHP, maxMana = 1, 1
    for _, d in ipairs(list) do
        local p = d.stats and d.stats.pools or {}
        maxHP = math.max(maxHP, tonumber(p.HP) or 0); maxMana = math.max(maxMana, tonumber(p.Mana) or 0)
    end
    local sug = {}
    for _, t in ipairs(core.shared.suggestions or {}) do sug[tostring(t.name):lower()] = t.list end
    ImGui.TextColored(0.52, 0.86, 0.62, 1, esc(core.withIcon('FA_USERS', 'Your crew side by side')))
    ImGui.TextDisabled('Bars share one scale across the crew. Resists: red is a weak spot (under half the crew\'s middle), orange is low. Hover for more.')
    local RES = { { 'svMagic', 'Mag' }, { 'svFire', 'Fir' }, { 'svCold', 'Cld' }, { 'svPoison', 'Poi' }, { 'svDisease', 'Dis' }, { 'svCorruption', 'Cor' } }
    -- the crew's middle for each resist
    local mid = {}
    for _, r in ipairs(RES) do
        local v = {}
        for _, d in ipairs(list) do local x = d.stats and d.stats.res and tonumber(d.stats.res[r[1]]); if x then v[#v + 1] = x end end
        table.sort(v)
        mid[r[1]] = v[math.ceil(#v / 2)] or 0
    end
    local allMid = {}
    for _, r in ipairs(RES) do allMid[#allMid + 1] = mid[r[1]] end
    table.sort(allMid)
    local crewMid = allMid[math.ceil(#allMid / 2)] or 0
    for i, d in ipairs(list) do
        ImGui.PushID('crew' .. i)
        if core.toonButton(d.name, d.class, 'crew_pick' .. i, false) then st.sel = tostring(d.name):lower(); st.crew = false end
        if ImGui.IsItemHovered() then ImGui.SetTooltip('Open this toon.') end
        local p = d.aaPoints or {}
        local P = readPart(core, d.name)
        if not (p.spent or p.unspent) and P.aaSpent then p = { spent = P.aaSpent, unspent = P.aaUnspent } end
        local pools = d.stats and d.stats.pools or {}
        if B then
            ImGui.SameLine(150)
            local spent, un = tonumber(p.spent) or 0, tonumber(p.unspent) or 0
            B.bar(spent / math.max(1, spent + un), 120, 12, un >= 50 and B.ORANGE or B.BLUE, string.format('AA %d | %d left', spent, un))
            if ImGui.IsItemHovered() then ImGui.SetTooltip(string.format('%d AA points spent, %d unspent.', spent, un)) end
            ImGui.SameLine()
            B.bar((tonumber(pools.HP) or 0) / maxHP, 110, 12, B.GREEN, string.format('HP %s', tostring(pools.HP or '?')))
            ImGui.SameLine()
            if (tonumber(pools.Mana) or 0) > 0 then B.bar((tonumber(pools.Mana) or 0) / maxMana, 100, 12, B.BLUE, string.format('Mana %s', tostring(pools.Mana)))
            else ImGui.TextDisabled('    no mana    ') end
            ImGui.SameLine()
            local h = tonumber(pools.Haste) or 0
            B.bar(math.min(h, 230) / 230, 70, 12, h >= 220 and B.GREEN or B.ORANGE, string.format('%d%%', h))
            if ImGui.IsItemHovered() then ImGui.SetTooltip(string.format('Haste %d (worn haste %s).', h, tostring(d.stats and d.stats.gear and d.stats.gear.Haste or 'none'))) end
        end
        -- resists, coloured by how weak they are
        ImGui.Text('      ')
        ImGui.SameLine()
        for _, r in ipairs(RES) do
            local v = d.stats and d.stats.res and tonumber(d.stats.res[r[1]])
            local col = { 0.62, 0.66, 0.75 }
            if v then
                if v < crewMid * 0.5 then col = { 0.96, 0.40, 0.40 } elseif v < crewMid * 0.85 then col = { 0.96, 0.70, 0.36 } else col = { 0.55, 0.85, 0.60 } end
            end
            ImGui.TextColored(col[1], col[2], col[3], 1, esc(string.format('%s %s', r[2], v and tostring(v) or '-')))
            ImGui.SameLine()
        end
        -- wasted over caps, #mystats, suggestions, upgrades
        local over = 0
        if d.stats then
            for _, k in ipairs({ 'STR', 'STA', 'AGI', 'DEX', 'WIS', 'INT', 'CHA' }) do
                local now, base, gear = d.stats.now and d.stats.now[k], d.stats.base and d.stats.base[k], d.stats.gear and d.stats.gear[k] or 0
                if now and base and base + gear > now then over = over + (base + gear - now) end
            end
        end
        ImGui.TextColored(over > 100 and 0.96 or 0.62, over > 100 and 0.70 or 0.66, over > 100 and 0.36 or 0.75, 1, esc(string.format('  %d over caps', over)))
        local mb = st.mys and st.mys[tostring(d.name):lower()]
        local ml = (type(mb) == 'table' and mb.lines) or (d.mystats and d.mystats.lines)
        local ac, atk = mystatsValue(ml, 'Armor Class'), mystatsValue(ml, 'Attack')
        if ac or atk then ImGui.SameLine(); ImGui.TextDisabled(esc(string.format('  AC %s  ATK %s', tostring(ac or '?'), tostring(atk or '?')))) end
        local L = sug[tostring(d.name):lower()] or {}
        local cnt = { ['do'] = 0, look = 0, idea = 0 }
        for _, g in ipairs(L) do cnt[g.level] = (cnt[g.level] or 0) + 1 end
        ImGui.SameLine()
        ImGui.TextColored(0.40, 0.86, 0.52, 1, esc(string.format('  %d to do', cnt['do'])))
        ImGui.SameLine()
        ImGui.TextColored(0.96, 0.70, 0.36, 1, esc(string.format('%d to look at', cnt.look)))
        ImGui.PopID()
    end
end

local function drawSkills(core, d)
    local needle = trim(st.find):lower()
    local B = bars(core)
    if B then
        local list = {}
        for _, sk in ipairs(d.skills or {}) do if matches(needle, sk.name) and sk.cap and sk.cap > 0 then list[#list + 1] = sk end end
        -- the ones still to raise first, most to go first; maxed after
        table.sort(list, function(a, b)
            local la, lb = a.cap - a.value, b.cap - b.value
            if (la > 0) ~= (lb > 0) then return la > 0 end
            if la ~= lb then return la > lb end
            return a.name:lower() < b.name:lower()
        end)
        local toGo = 0
        for _, sk in ipairs(list) do if sk.value < sk.cap then toGo = toGo + 1 end end
        ImGui.TextColored(0.52, 0.86, 0.62, 1, esc(string.format('%d of %d skills still to raise', toGo, #list)))
        for i, sk in ipairs(list) do
            if i > 200 then break end
            ImGui.Text(esc(sk.name))
            ImGui.SameLine(150)
            local left = sk.cap - sk.value
            B.bar(sk.value / sk.cap, 260, 12, left <= 0 and B.GREEN or B.ORANGE,
                string.format('%d / %d%s', sk.value, sk.cap, left > 0 and ('   ' .. left .. ' to go') or '   maxed'))
        end
        return
    end
    local rows = {}
    for _, sk in ipairs(d.skills or {}) do
        if matches(needle, sk.name) then
            local left = (sk.cap and sk.value) and (sk.cap - sk.value) or nil
            rows[#rows + 1] = { sk.name, n(sk.value), n(sk.cap), (left == nil and '') or (left <= 0 and 'maxed') or (left .. ' to go'),
                color = (left and left > 0) and { 0.96, 0.78, 0.35 } or nil }
        end
    end
    table.sort(rows, function(x, y) return x[1]:lower() < y[1]:lower() end)
    table_('tn_skills', { 'Skill', 'Now', 'Cap', '' }, rows)
end

local function drawClickies(core, d)
    local rows = {}
    for _, it in ipairs(d.items or {}) do
        rows[#rows + 1] = { it.name, n(it.effect), ms(it.cast), it.timer and secs(it.timer) or '', n(it.group), it.ready and secs(it.ready) or '', n(it.where),
            tip = 'Recast: the item\'s timer, which looked like seconds in game (check this). Items with the same timer group block each other.' }
    end
    table.sort(rows, function(x, y) return x[1]:lower() < y[1]:lower() end)
    table_('tn_click', { 'Item', 'Click effect', 'Cast', 'Recast', 'Timer group', 'Ready in', 'Where' }, rows)
    -- this toon: open the game's inspect window for one (as ClickyList's item links do)
    if tostring(d.name):lower() == core.me():lower() and #rows > 0 then
        ImGui.TextDisabled('Inspect one in the game\'s window:')
        for i, it in ipairs(d.items or {}) do
            if i > 40 then break end
            if (i - 1) % 6 ~= 0 then ImGui.SameLine() end      -- six to a row
            if ImGui.SmallButton(esc(it.name) .. '##tn_insp' .. i) then
                pcall(function() local f = mq.TLO.FindItem('=' .. it.name); if f() then f.Inspect() end end)
            end
        end
    end
end

local function drawBuffs(core, d)
    local rows = {}
    for _, b in ipairs(d.buffs or {}) do rows[#rows + 1] = { b.name, b.kind, secs(b.left) } end
    ImGui.TextDisabled(esc('As of the scan at ' .. tostring(d.time)))
    table_('tn_buffs', { 'Buff', 'Kind', 'Time left' }, rows)
end

local function draw(ctx)
    local core = ctx.core
    st.core = core
    st.cfg = ctx.cfg
    if ImGui.SmallButton(core.withIcon('FA_REFRESH', 'Scan this toon') .. '##tn_scanme') then
        core.runHere('/lua run EQmanager/scan'); st.nextLoad = os.time() + 3
        st.msg = 'Scanning this toon (about 5 seconds: AAs, spells and #mystats).'
    end
    ImGui.SameLine()
    if ImGui.SmallButton(core.withIcon('FA_USERS', 'Scan "Send to"') .. '##tn_scanall') then
        core.send('/lua run EQmanager/scan'); st.nextLoad = os.time() + 3
        st.msg = 'Scanning ' .. core.targetLabel() .. ' - each toon shows here when its scan is saved.'
    end
    ImGui.SameLine()
    local mv = ImGui.Checkbox('Also #mystats in every scan##tn_scanms', ctx.cfg.scanMystats == true)
    if type(mv) == 'boolean' and mv ~= (ctx.cfg.scanMystats == true) then ctx.cfg.scanMystats = mv; core.markDirty(); core.save() end
    if ImGui.IsItemHovered() then ImGui.SetTooltip('Off: #mystats only when you press its button (Toons > #mystats). On: every scan also targets the toon itself for a moment and says #mystats.') end
    ImGui.SameLine()
    if ImGui.SmallButton(core.withIcon('FA_USERS', st.crew and 'One toon at a time' or 'Compare the crew') .. '##tn_crew') then st.crew = not st.crew end
    -- what a scan reads (saved at once: every toon's next scan uses it)
    if ImGui.CollapsingHeader(core.withIcon('FA_SLIDERS', 'Scan options') .. '###tn_scanopts') then
        local cfg = ctx.cfg
        cfg.scanParts = type(cfg.scanParts) == 'table' and cfg.scanParts or {}
        local P = cfg.scanParts
        local function opt(k, label, tip)
            local v = P[k] ~= false
            local nv = ImGui.Checkbox(label .. '##tn_sp_' .. k, v)
            if type(nv) == 'boolean' and nv ~= v then P[k] = nv; core.markDirty(); core.save() end
            if ImGui.IsItemHovered() then ImGui.SetTooltip(tip) end
        end
        opt('aas', 'AAs', 'Every AA bought, with its numbers (the longest part: 25000 checks).')
        ImGui.SameLine()
        opt('spells', 'Spells and discs', 'Every spell and disc with level, cost, cast, recast and duration.')
        ImGui.SameLine()
        opt('gear', 'Gear in full', 'Every worn and bag item in full, for Upgrades.')
        ImGui.SameLine()
        opt('currency', 'Currency', 'Alternate currencies and crystals, for Inventory > Currency.')
        ImGui.SameLine()
        opt('lockouts', 'Lockouts', 'Raid lockout timers, for BiS > Lockouts.')
        ImGui.TextDisabled('If a toon ever crashes during a scan, Troubleshoot says in which part - turn that one off here.')
    end
    if st.msg ~= '' then ImGui.TextColored(0.52, 0.86, 0.62, 1, esc(st.msg)) end
    if st.crew then local okC, errC = pcall(drawCrew, core); if not okC then ImGui.TextColored(0.96, 0.46, 0.46, 1, esc(tostring(errC))) end; return end
    if #st.order == 0 then ImGui.TextWrapped('No scans yet. Press "Scan Send to" for the whole crew.'); return end
    for i, d in ipairs(st.order) do
        if i > 1 and (i - 1) % 7 ~= 0 then ImGui.SameLine() end
        local on = st.sel == tostring(d.name):lower()
        if core.toonButton(d.name, d.class, 'tn_t' .. i, on) then st.sel = tostring(d.name):lower() end
    end
    if core.shared.toonsPick then st.sel = tostring(core.shared.toonsPick):lower(); st.view = core.shared.toonsView; core.shared.toonsPick, core.shared.toonsView = nil, nil end
    local d = st.sel and st.toons[st.sel]
    if not d then return end
    ImGui.Separator()
    local p = d.aaPoints or {}
    if not (p.spent or p.unspent) then
        local P = readPart(core, d.name)
        if P.aaSpent then p = { spent = P.aaSpent, unspent = P.aaUnspent, total = P.aaSpent + P.aaUnspent }; d.aaPoints = p end
    end
    ImGui.TextColored(0.95, 0.85, 0.45, 1, esc(core.withIcon('FA_USER', tostring(d.name))))
    ImGui.SameLine()
    local aaText = (p.unspent or p.spent) and string.format(' - AAs: %s unspent, %s spent', n(p.unspent), n(p.spent)) or ''
    ImGui.TextDisabled(esc(string.format('%s level %s%s - scanned %s', n(d.class), n(d.level), aaText, n(d.time))))
    ImGui.SetNextItemWidth(220)
    st.find = ImGui.InputText(core.withIcon('FA_SEARCH', 'Search the lists') .. '##tn_find', st.find) or st.find
    ImGui.SameLine()
    local v = ImGui.Checkbox('Highest level first##tn_sortlvl', st.sortLevel)
    if type(v) == 'boolean' then st.sortLevel = v end
    if ImGui.BeginTabBar('tn_views') then
        local views = {
            { 'FA_LIGHTBULB_O', 'Suggestions', function() drawSuggestions(core, d) end },
            { 'FA_ARROW_UP', 'Upgrades', function() drawUpgrades(core, d) end },
            { 'FA_CROSSHAIRS', 'Focus effects', function() drawFocus(core, d) end },
            { 'FA_STAR', 'What counts', function() drawClassValue(core, d) end },
            { 'FA_BAR_CHART', 'Stats', function() drawStats(core, d) end },
            { 'FA_COMMENT', '#mystats', function() drawMystats(core, d) end },
            { 'FA_STAR', 'AAs', function() drawAAs(core, d) end },
            { 'FA_MAGIC', 'Spells', function() drawSpellList(core, d.spells, 'tn_spells', 'mana') end },
            { 'FA_BOLT', 'Discs', function() drawSpellList(core, d.discList, 'tn_discs', 'end') end },
            { 'FA_GRADUATION_CAP', 'Skills', function() drawSkills(core, d) end },
            { 'FA_HAND_POINTER_O', 'Clickies', function() drawClickies(core, d) end },
            { 'FA_HEART', 'Buffs', function() drawBuffs(core, d) end },
            { 'FA_EYE', 'Bot watcher', function() drawWatcher(core, d) end },
        }
        local jumpView = st.view
        st.view = nil
        for vi, vw in ipairs(views) do
            local flags = 0
            if jumpView == vw[2] and ImGuiTabItemFlags then flags = ImGuiTabItemFlags.SetSelected or 0 end
            local opened, okT = nil, false
            if flags ~= 0 then okT, opened = pcall(ImGui.BeginTabItem, core.withIcon(vw[1], vw[2]) .. '##tn_v' .. vi, nil, flags) end
            if not okT then opened = ImGui.BeginTabItem(core.withIcon(vw[1], vw[2]) .. '##tn_v' .. vi) end
            if opened then
                local ok, err = pcall(vw[3])
                if not ok then ImGui.TextColored(0.96, 0.46, 0.46, 1, esc(tostring(err))) end
                ImGui.EndTabItem()
            end
        end
        ImGui.EndTabBar()
    end
    local I = info(core)
    if I then ImGui.TextDisabled(esc(I.timeNote)) end
end

return {
    id = 'toons',
    label = 'Toons',
    group = 'Toons',
    icon = 'FA_ID_CARD',
    order = 10,
    version = '1.15',
    draw = draw,
    tick = tick,
}
