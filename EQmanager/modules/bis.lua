--[[
  BiS - lazbisalt's checklists inside EQmanager, for every scanned toon at once (online or not).
    Checklist   pick a list (Anguish, DSK, DoN, FUKU, Sebilis, Veksar, Pre-Anguish, HC items,
                quest, vendor and focus items...): every slot for every toon - green has it,
                teal has a later upgrade (an upgrade chain), amber has only the visible ornament,
                red is missing. Hover for the item, its alternatives, where it drops and where the
                toon has it. "Missing only", "My group only", a search, and a progress bar per toon.
                When a toon is missing something another toon has in its bags: "from <toon>" gives it.
    Who needs   type an item (or paste a link's name): who needs it, who has it, and a button
                that tells the group.
    Spells      each toon's missing spells from lazbisalt's list (levels 66-71) and where they come from.
    Lockouts    each toon's raid lockouts from its scan, side by side.
    Info        lazbisalt's notes (visible priority, focus effects...) and links.
  The data is lazbisalt's own (its folder when installed, else EQmanager's copy); the toons are
  EQmanager's scans (Toons > Scan "Send to").
]]

local mq = require('mq')

local st = { list = nil, toons = {}, order = {}, stamps = {}, nextLoad = 0, missing = false, groupOnly = false, find = '',
    showWhere = true, need = '', ix = {}, res = {}, msg = '' }

local function esc(s) return (tostring(s or ''):gsub('%%', '%%%%')) end
local function trim(s) return (tostring(s or ''):gsub('^%s+', ''):gsub('%s+$', '')) end

local E, BARS = nil, nil
local function eng(core)
    if E == nil then
        local f = loadfile(core.scriptDir .. '/lib/bisengine.lua')
        local ok, m = false, nil
        if f then ok, m = pcall(f) end
        E = (ok and type(m) == 'table') and m or false
    end
    return E or nil
end
local function bars(core)
    if BARS == nil then
        local f = loadfile(core.scriptDir .. '/lib/bars.lua')
        local ok, m = false, nil
        if f then ok, m = pcall(f) end
        BARS = (ok and type(m) == 'table') and m or false
    end
    return BARS or nil
end

local COL = { have = { 0.40, 0.86, 0.52 }, later = { 0.30, 0.80, 0.85 }, visible = { 0.96, 0.78, 0.35 }, missing = { 0.96, 0.42, 0.42 }, none = { 0.45, 0.47, 0.52 } }
local MARK = { have = 'OK', later = 'UP', visible = '~', missing = 'X', none = '-' }

-- the scans (same files as Toons and Inventory)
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
                if type(d) == 'table' and d.class then
                    local key = tostring(d.name or who):lower()
                    st.toons[key] = d
                    st.ix[key] = nil
                    st.res = {}
                end
            end
        end
    end
    local order = {}
    for _, d in pairs(st.toons) do order[#order + 1] = d end
    table.sort(order, function(a, b) return tostring(a.name):lower() < tostring(b.name):lower() end)
    st.order = order
end

local function tick(ctx)
    local now = os.time()
    if now >= st.nextLoad then
        st.nextLoad = now + 15
        pcall(load, ctx.core)
    end
end

local function shown(core)
    if not st.groupOnly then return st.order end
    local inGroup = {}
    pcall(function()
        local n = tonumber(mq.TLO.Group.Members()) or 0
        for i = 0, n do local m = mq.TLO.Group.Member(i); local nm = m and m.CleanName and m.CleanName() or (m and m.Name()); if nm then inGroup[tostring(nm):lower()] = true end end
    end)
    inGroup[core.me():lower()] = true
    local out = {}
    for _, d in ipairs(st.order) do if inGroup[tostring(d.name):lower()] then out[#out + 1] = d end end
    return out
end

local function results(core, C, list, d)
    local key = tostring(d.name):lower()
    st.res[list] = st.res[list] or {}
    if st.res[list][key] then return st.res[list][key] end
    st.ix[key] = st.ix[key] or E.index(d)
    local ok, r = pcall(E.check, C.data, list, d.class, st.ix[key])
    st.res[list][key] = ok and r or {}
    return st.res[list][key]
end

---------------------------------------------------------------------------
-- Checklist
---------------------------------------------------------------------------
local function cellTip(C, list, slot, d, r, spare)
    local L = {}
    local function A(x) L[#L + 1] = x end
    A(tostring(d.name) .. ' - ' .. slot)
    if not r then A('Nothing in this list for a ' .. tostring(d.class) .. '.'); return table.concat(L, '\n') end
    A('Wants: ' .. r.want.display)
    local alts = {}
    for _, p in ipairs(r.want.parts) do if p.name and p.name ~= r.want.display then alts[#alts + 1] = p.name end end
    if #alts > 0 then A('Also counts: ' .. table.concat(alts, ', ')) end
    if r.notes then A('Notes: ' .. tostring(r.notes)) end
    local drop = C.data.LootDroppers and C.data.LootDroppers[r.want.display]
    if drop then A('Drops from: ' .. tostring(drop)) end
    if r.status == 'have' then A('Has it: ' .. tostring(r.actual) .. ' (' .. tostring(r.where) .. ')')
    elseif r.status == 'later' then A('Has a later upgrade (' .. tostring(r.chain) .. '): ' .. tostring(r.actual) .. ' (' .. tostring(r.where) .. ')')
    elseif r.status == 'visible' then A('Has only the visible ornament: ' .. tostring(r.actual) .. ' (' .. tostring(r.where) .. ')')
    else A('Missing.') end
    if spare then A(spare.owner .. ' has ' .. tostring(spare.name) .. ' in ' .. tostring(spare.where) .. '.') end
    return table.concat(L, '\n')
end

-- another toon with the wanted item in its bags (to give)
local function findSpare(core, C, r, toons, needer)
    for _, o in ipairs(toons) do
        if o.name ~= needer.name then
            local key = tostring(o.name):lower()
            st.ix[key] = st.ix[key] or E.index(o)
            local ix = st.ix[key]
            for _, p in ipairs(r.want.parts) do
                local hit = (p.id and ix.ids[p.id]) or (p.name and ix.names[p.name:lower()])
                -- only a copy known not to be No Drop is offered (this toon: the game is asked)
                local tradable = hit and hit.nd == false
                if hit and tostring(o.name):lower() == tostring(core.me()):lower() then
                    local okL, nd = pcall(function() local f = mq.TLO.FindItem('=' .. hit.name); if f() then return f.NoDrop() end end)
                    tradable = okL and nd == false
                end
                if hit and hit.count > 0 and hit.where == 'bags' and tradable then return { owner = o.name, name = hit.name, where = hit.where } end
                -- the hint "<toon> has it in its bank": never for a copy known to be No Drop (banking does not make it tradable)
                if hit and hit.count > 0 and hit.nd ~= true and not st.spareBank then st.spareBank = { owner = o.name, name = hit.name, where = hit.where, unknown = hit.nd == nil } end
                if hit and hit.count > 0 and hit.nd == true and not st.spareNoDrop then st.spareNoDrop = { owner = o.name, name = hit.name } end
            end
        end
    end
    return nil
end

local function drawChecklist(core, C)
    local lists = E.lists(C.data)
    if #lists == 0 then ImGui.TextDisabled('No lists in the BiS data.'); return end
    if not st.list then
        local z = nil
        pcall(function() z = mq.TLO.Zone.ShortName() end)
        st.list = E.defaultList(C.data, z)
    end
    local labels = {}
    for i, l in ipairs(lists) do labels[i] = l.label end
    ImGui.SetNextItemWidth(330)
    local nl = ImGui.Combo('##bis_list', st.list, labels, #labels)
    if type(nl) == 'number' and lists[nl] then st.list = nl end
    local L = lists[st.list] or lists[1]
    ImGui.SameLine()
    local v1 = ImGui.Checkbox('Missing only##bis_miss', st.missing); if type(v1) == 'boolean' then st.missing = v1 end
    ImGui.SameLine()
    local v2 = ImGui.Checkbox('My group only##bis_grp', st.groupOnly); if type(v2) == 'boolean' then st.groupOnly = v2 end
    ImGui.SameLine()
    local v3 = ImGui.Checkbox('Show where##bis_where', st.showWhere); if type(v3) == 'boolean' then st.showWhere = v3 end
    ImGui.SetNextItemWidth(220)
    st.find = ImGui.InputText(core.withIcon('FA_SEARCH', 'Search the list') .. '##bis_find', st.find) or st.find
    local toons = shown(core)
    if #toons == 0 then ImGui.TextDisabled('No scanned toons (Toons > Scan "Send to").'); return end
    -- each toon's progress on this list
    local B = bars(core)
    local all = {}
    for _, d in ipairs(toons) do all[#all + 1] = results(core, C, L.id, d) end
    ImGui.TextColored(0.52, 0.86, 0.62, 1, esc(core.withIcon('FA_TROPHY', L.name)))
    for i, d in ipairs(toons) do
        local have, half, total = 0, 0, 0
        for _, r in pairs(all[i]) do total = total + 1; if r.status == 'have' or r.status == 'later' then have = have + 1 elseif r.status == 'visible' then half = half + 1 end end
        if (i - 1) % 3 ~= 0 then ImGui.SameLine() end
        core.toonButton(d.name, d.class, 'bis_t' .. i, false)
        if B and total > 0 then
            ImGui.SameLine()
            B.bar((have + half * 0.5) / total, 120, 12, have == total and B.GREEN or B.BLUE, string.format('%d of %d%s', have, total, half > 0 and string.format(' +%d~', half) or ''))
        end
    end
    -- the table: slot groups in lazbisalt's order, a column per toon
    local groups = E.slotGroups(C.data, L.id, all)
    local needle = trim(st.find):lower()
    local cols = #toons + 1
    local flags = ((ImGuiTableFlags and ImGuiTableFlags.RowBg) or 0) + ((ImGuiTableFlags and ImGuiTableFlags.BordersInnerH) or 0) + ((ImGuiTableFlags and ImGuiTableFlags.ScrollX) or 0)
    if not ImGui.BeginTable('bis_tbl', cols, flags) then return end
    local okT, errT = pcall(function()
        pcall(ImGui.TableSetupColumn, 'Slot')
        for _, d in ipairs(toons) do pcall(ImGui.TableSetupColumn, tostring(d.name)) end
        local heads = { 'Slot' }
        for _, d in ipairs(toons) do heads[#heads + 1] = tostring(d.name) end
        local ST = core.sortTable
        if ST then ST.headers('bis_tbl', heads) else pcall(ImGui.TableHeadersRow) end
        local RANK = { missing = 0, visible = 1, later = 2, have = 3 }
        local ri = 0
        for _, g in ipairs(groups) do
            local rows = {}
            for _, slot in ipairs(g.slots) do
                local any, allHave, match = false, true, needle == ''
                for i in ipairs(toons) do
                    local r = all[i][slot]
                    if r then
                        any = true
                        if r.status == 'missing' or r.status == 'visible' then allHave = false end
                        if needle ~= '' then
                            if r.want.display:lower():find(needle, 1, true) or tostring(r.actual or ''):lower():find(needle, 1, true) then match = true end
                            for _, p in ipairs(r.want.parts) do if p.name and p.name:lower():find(needle, 1, true) then match = true end end
                        end
                    end
                end
                if any and match and not (st.missing and allHave) then rows[#rows + 1] = slot end
            end
            -- sorted within the group by the clicked column: a slot's name, or a toon's state (missing first)
            if ST then
                local objs = {}
                for _, slot in ipairs(rows) do
                    local o = { slot, slot = slot, keys = { slot:lower() } }
                    for i in ipairs(toons) do local r = all[i][slot]; o.keys[i + 1] = r and RANK[r.status] or 4 end
                    objs[#objs + 1] = o
                end
                ST.sort('bis_tbl', objs)
                rows = {}
                for _, o in ipairs(objs) do rows[#rows + 1] = o.slot end
            end
            if #rows > 0 then
                ImGui.TableNextRow(); ImGui.TableNextColumn()
                ImGui.TextColored(0.97, 0.83, 0.42, 1, esc(g.name))
                for _ = 1, #toons do ImGui.TableNextColumn() end
                for _, slot in ipairs(rows) do
                    ri = ri + 1
                    ImGui.TableNextRow(); ImGui.TableNextColumn()
                    ImGui.Text(esc(slot))
                    for i, d in ipairs(toons) do
                        ImGui.TableNextColumn()
                        local r = all[i][slot]
                        local status = r and r.status or 'none'
                        local c = COL[status]
                        local text = MARK[status]
                        if r and st.showWhere then
                            local nm = (status == 'missing') and r.want.display or tostring(r.actual or r.want.display)
                            text = text .. ' ' .. (#nm > 22 and (nm:sub(1, 21) .. '.') or nm)
                        end
                        ImGui.TextColored(c[1], c[2], c[3], 1, esc(text))
                        local spare = nil
                        if r and status == 'missing' then st.spareBank, st.spareNoDrop = nil, nil; spare = findSpare(core, C, r, toons, d) end
                        if ImGui.IsItemHovered() then
                            local tip = cellTip(C, L.id, slot, d, r, spare or st.spareBank)
                            if not spare and st.spareBank and st.spareBank.unknown then tip = tip .. '\n(Whether it is No Drop is not known yet: scan ' .. tostring(st.spareBank.owner) .. ' again.)' end
                            if not spare and not st.spareBank and st.spareNoDrop then tip = tip .. '\n' .. tostring(st.spareNoDrop.owner) .. ' has ' .. tostring(st.spareNoDrop.name) .. ', but it is No Drop - it cannot be traded.' end
                            ImGui.SetTooltip(esc(tip))
                        end
                        if spare and core.shared.giveItem then
                            ImGui.SameLine()
                            if ImGui.SmallButton(core.withIcon('FA_GIFT', 'from ' .. spare.owner) .. '##bis_g' .. ri .. '_' .. i) then
                                core.shared.giveItem(spare.owner, spare.name, tostring(d.name))
                                st.msg = string.format('%s is giving %s to %s.', spare.owner, spare.name, tostring(d.name))
                            end
                        end
                    end
                end
            end
        end
    end)
    ImGui.EndTable()
    if not okT then ImGui.TextColored(0.96, 0.46, 0.46, 1, esc(tostring(errT))) end
    ImGui.TextDisabled('OK has it   UP has a later upgrade   ~ only the visible ornament   X missing   - not in this list for that class. Hover a cell for more.')
end

---------------------------------------------------------------------------
-- Who needs it
---------------------------------------------------------------------------
local function drawWhoNeeds(core, C)
    ImGui.SetNextItemWidth(320)
    st.need = ImGui.InputText(core.withIcon('FA_SEARCH', 'Item') .. '##bis_need', st.need) or st.need
    local needle = trim(st.need):lower()
    if needle == '' then ImGui.TextDisabled('Type an item name (or part of it): who needs it in any list, and who has it.'); return end
    local lists = E.lists(C.data)
    local needs, has = {}, {}
    for _, d in ipairs(st.order) do
        for _, L in ipairs(lists) do
            for slot, r in pairs(results(core, C, L.id, d)) do
                local hit = r.want.display:lower():find(needle, 1, true)
                for _, p in ipairs(r.want.parts) do if p.name and p.name:lower():find(needle, 1, true) then hit = true end end
                if hit then
                    local row = { toon = d, list = L.name, slot = slot, item = r.want.display, where = r.where, parts = r.want.parts }
                    if r.status == 'have' or r.status == 'later' then has[#has + 1] = row else needs[#needs + 1] = row end
                end
            end
        end
    end
    ImGui.TextColored(0.96, 0.42, 0.42, 1, esc(string.format('Needed by %d', #needs)))
    local names = {}
    for i, r in ipairs(needs) do
        if i > 60 then break end
        core.toonButton(r.toon.name, r.toon.class, 'bis_n' .. i, false)
        ImGui.SameLine()
        ImGui.Text(esc(string.format('%s   (%s, %s)', r.item, r.list, r.slot)))
        names[#names + 1] = tostring(r.toon.name)
    end
    ImGui.TextColored(0.40, 0.86, 0.52, 1, esc(string.format('Had by %d', #has)))
    -- can that toon's copy be traded? (the same rule as everywhere: only when known not to be No Drop)
    local function tradeOf(holder, item, parts)
        local key = tostring(holder.name):lower()
        st.ix[key] = st.ix[key] or E.index(holder)
        local ix = st.ix[key]
        -- the copy the toon really has: one of the line's items (a line can list several)
        local hit, name = nil, tostring(item)
        for _, p in ipairs(parts or {}) do
            local h = (p.id and ix.ids[p.id]) or (p.name and ix.names[p.name:lower()])
            if h then hit, name = h, h.name or p.name; break end
        end
        hit = hit or ix.names[tostring(item):lower()]
        if tostring(holder.name):lower() == tostring(core.me()):lower() then
            local okL, nd = pcall(function() local f = mq.TLO.FindItem('=' .. name); if f() then return f.NoDrop() end end)
            if okL and nd == true then return 'nodrop' elseif okL and nd == false then return 'tradable', hit, name end
        end
        if not hit then return 'worn' end
        if hit.nd == true then return 'nodrop' end
        if hit.nd == false then return (hit.where == 'bags') and 'tradable' or 'banked', hit, name end
        return 'unknown', hit, name
    end
    local giveable = 0
    for i, r in ipairs(has) do
        if i > 60 then break end
        ImGui.Text(esc(string.format('   %s - %s   (%s, %s)', tostring(r.toon.name), r.item, r.list, tostring(r.where))))
        ImGui.SameLine()
        local how, _, realName = tradeOf(r.toon, r.item, r.parts)
        if how == 'nodrop' then ImGui.TextColored(0.96, 0.46, 0.46, 1, 'No Drop - cannot be traded')
        elseif how == 'worn' then ImGui.TextDisabled('worn')
        elseif how == 'banked' then ImGui.TextDisabled('can be traded - take it out of the bank first')
        elseif how == 'unknown' then ImGui.TextDisabled(esc('No Drop not known yet - scan ' .. tostring(r.toon.name) .. ' again'))
        else
            giveable = giveable + 1
            ImGui.TextColored(0.40, 0.86, 0.52, 1, 'can be traded')
            if needs[1] and core.shared.giveItem then
                ImGui.SameLine()
                if ImGui.SmallButton(esc('Give it to ' .. tostring(needs[1].toon.name)) .. '##bis_wgive' .. i) then
                    core.shared.giveItem(r.toon.name, realName or r.item, tostring(needs[1].toon.name))
                end
            end
        end
    end
    if #needs > 0 and #has > 0 and giveable == 0 then
        ImGui.TextColored(0.96, 0.78, 0.35, 1, 'Nobody who has it can trade it (No Drop, worn or banked) - it has to be got another way.')
    end
    if #needs > 0 then
        local seen, uniq = {}, {}
        for _, n in ipairs(names) do if not seen[n] then seen[n] = true; uniq[#uniq + 1] = n end end
        if ImGui.Button(core.withIcon('FA_BULLHORN', 'Tell the group who needs it') .. '##bis_tell') then
            core.runHere(string.format('/g %s - needed by: %s', needs[1].item, table.concat(uniq, ', ')))
        end
    end
end

---------------------------------------------------------------------------
-- Spells, lockouts, info
---------------------------------------------------------------------------
local function drawSpells(core, C)
    local B = bars(core)
    for i, d in ipairs(st.order) do
        local miss, total = E.missingSpells(C.spells, d.class, d)
        ImGui.PushID('bsp' .. i)
        core.toonButton(d.name, d.class, 'bis_s' .. i, false)
        if B and total > 0 then ImGui.SameLine(); B.bar((total - #miss) / total, 160, 12, #miss == 0 and B.GREEN or B.ORANGE, string.format('%d of %d spells', total - #miss, total)) end
        if total == 0 then ImGui.SameLine(); ImGui.TextDisabled('no spell list for this class') end
        for k, m in ipairs(miss) do
            if k > 30 then ImGui.TextDisabled('      ...'); break end
            ImGui.TextColored(0.96, 0.70, 0.36, 1, esc(string.format('      %d  %s', m.level, m.name)))
            if m.source and m.source ~= '' then ImGui.SameLine(); ImGui.TextDisabled(esc('  - ' .. m.source)) end
        end
        ImGui.PopID()
    end
    ImGui.TextDisabled('From lazbisalt\'s spell list (levels 66-71) against each toon\'s spellbook in its scan.')
end

local function scanTime(d)
    local y, mo, da, h, mi, se = tostring(d.time or ''):match('(%d+)%-(%d+)%-(%d+) (%d+):(%d+):(%d+)')
    if not y then return nil end
    return os.time({ year = tonumber(y), month = tonumber(mo), day = tonumber(da), hour = tonumber(h), min = tonumber(mi), sec = tonumber(se) })
end
local function fmtLeft(s)
    s = math.max(0, math.floor(s))
    local d, h, m = math.floor(s / 86400), math.floor(s % 86400 / 3600), math.floor(s % 3600 / 60)
    if d > 0 then return string.format('%dd %dh', d, h) end
    if h > 0 then return string.format('%dh %dm', h, m) end
    return string.format('%dm', m)
end
local function drawLockouts(core)
    local events, seen = {}, {}
    for _, d in ipairs(st.order) do
        for _, l in ipairs(d.lockouts or {}) do
            local k = l.expedition .. ' - ' .. l.event
            if not seen[k] then seen[k] = true; events[#events + 1] = k end
        end
    end
    table.sort(events)
    if #events == 0 then ImGui.TextDisabled('No lockouts in the scans (scan again with EQmanager 1.20 or newer; a toon with none has none).'); return end
    local flags = ((ImGuiTableFlags and ImGuiTableFlags.RowBg) or 0) + ((ImGuiTableFlags and ImGuiTableFlags.BordersInnerH) or 0)
    if ImGui.BeginTable('bis_lock', #st.order + 1, flags) then
        local ok, err = pcall(function()
            pcall(ImGui.TableSetupColumn, 'Lockout')
            for _, d in ipairs(st.order) do pcall(ImGui.TableSetupColumn, tostring(d.name)) end
            local heads = { 'Lockout' }
            for _, d in ipairs(st.order) do heads[#heads + 1] = tostring(d.name) end
            local ST = core.sortTable
            if ST then ST.headers('bis_lock', heads) else pcall(ImGui.TableHeadersRow) end
            local now = os.time()
            local rowsL = {}
            for _, ev in ipairs(events) do
                local r = { ev, keys = { ev:lower() }, left = {} }
                for di, d in ipairs(st.order) do
                    local left = nil
                    for _, l in ipairs(d.lockouts or {}) do if (l.expedition .. ' - ' .. l.event) == ev then left = l.left end end
                    local t0 = scanTime(d)
                    if left and t0 then left = left - (now - t0) end
                    r.left[di] = left
                    r.keys[di + 1] = (left and left > 0) and left or 0
                end
                rowsL[#rowsL + 1] = r
            end
            if ST then ST.sort('bis_lock', rowsL) end
            for _, r in ipairs(rowsL) do
                ImGui.TableNextRow(); ImGui.TableNextColumn(); ImGui.Text(esc(r[1]))
                for di = 1, #st.order do
                    ImGui.TableNextColumn()
                    local left = r.left[di]
                    if left and left > 0 then ImGui.TextColored(0.96, 0.70, 0.36, 1, fmtLeft(left)) else ImGui.TextColored(0.40, 0.86, 0.52, 1, 'free') end
                end
            end
        end)
        ImGui.EndTable()
        if not ok then ImGui.TextColored(0.96, 0.46, 0.46, 1, esc(tostring(err))) end
    end
    ImGui.TextDisabled('Time left counted from each toon\'s scan; scan again for the newest.')
end

---------------------------------------------------------------------------
-- Epics: laznewb's epic tracker for every toon (its progress files, and its steps from its database)
---------------------------------------------------------------------------
local EPIC_SHORT = { bard = 'brd', beastlord = 'bst', berserker = 'ber', cleric = 'clr', druid = 'dru', enchanter = 'enc', magician = 'mag', monk = 'mnk',
    necromancer = 'nec', paladin = 'pal', ['shadow knight'] = 'shd', shadowknight = 'shd', ranger = 'rng', rogue = 'rog', shaman = 'shm', warrior = 'war', wizard = 'wiz' }
-- the epic tiers. laznewb's step lists only cover Pre-1.5 to 2.0; lazbisalt's
-- upgrade chain covers 1.5, 2.0, 2.5 and 2.75, and its don list has the Legendary
-- shadow for each class. A tier is done when the toon owns its weapon (from the
-- scan) or a later tier's weapon, or when laznewb has all its steps ticked.
-- 'list' is the BiS list the weapon comes from; 'slot' is that list's slot for it
-- (nil: read it from the chain, which has the per-class slot).
local EPIC_TIERS = {
    { label = 'Pre-1.5', suffix = 'pre15' },
    { label = '1.0', suffix = '10' },
    { label = '1.5', suffix = '15', list = 'preanguish' },
    { label = '2.0', suffix = '20', list = 'anguish' },
    { label = '2.5', list = 'sebilis' },
    { label = '2.75', list = 'don', slot = '2.75' },
    { label = 'Legendary', list = 'don', slot = 'Shadow' },
}
local ACTION = { AUTO_INV = 'Check for an item', CAST_ALT = 'Use the ability', COMBINE_CONTAINER = 'Combine in', COMBINE_ITEM = 'Add to the combine',
    COMBINE_DO = 'Combine', FARM_CHECK = 'Have the item', FARM_RADIUS = 'Farm around', GIVE = 'Give', HAIL = 'Hail', KILL = 'Kill', LOOT = 'Loot',
    SAY = 'Say', TRAVEL = 'Travel to', ZONE = 'Go to', NAV = 'Go to', FORAGE = 'Forage', FISH = 'Fish', TALK = 'Talk to' }
local epic = { steps = {}, dbTried = false, db = nil, dir = nil }
local function laznewbDir(core)
    if epic.dir ~= nil then return epic.dir or nil end
    epic.dir = false
    for _, d in ipairs({ 'laznewb', 'LAZNEWB', 'LazNewb' }) do
        if core.isDir(core.luaDir .. '/' .. d) then epic.dir = core.luaDir .. '/' .. d; break end
    end
    return epic.dir or nil
end
local function epicSteps(core, short, suffix)
    local key = short .. '_' .. suffix
    if epic.steps[key] ~= nil then return epic.steps[key] or nil end
    epic.steps[key] = false
    local dir = laznewbDir(core)
    if not dir then return nil end
    local ok, sqlite3 = pcall(require, 'lsqlite3')
    if not ok or not sqlite3 then return nil end
    pcall(function()
        local db = sqlite3.open(dir .. '/data/epic_tracker.db', sqlite3.OPEN_READONLY)
        if not db then return end
        local rows = {}
        local okQ = pcall(function()
            for r in db:nrows('SELECT step, type, zone, npc, what, count FROM "' .. key .. '" ORDER BY step') do rows[#rows + 1] = r end
        end)
        pcall(function() db:close() end)
        if okQ and #rows > 0 then epic.steps[key] = rows end
    end)
    return epic.steps[key] or nil
end
local function epicProgress(core, name)
    local dir = laznewbDir(core)
    if not dir then return nil end
    local d = core.loadData(dir .. '/epic_progress_' .. tostring(name):lower():gsub('[^%w_-]', '_') .. '.lua')
    return type(d) == 'table' and d or nil -- nil: no progress file for this toon, not an empty one
end
-- the weapon for one epic tier and class, from lazbisalt's data: the chain has the
-- per-class slot (Cleric 1.5/2.0 is Secondary, Ranger 2.0 is Ranged); 'Legendary'
-- is the don list's Shadow slot. Only the first name of the entry counts: an entry
-- is "Name/Other Name/ID", and the other parts are alternatives for the BiS slot,
-- not the epic itself.
local function epicWeapon(C, tier, class)
    if not tier.list or not C or not C.data then return nil end
    local slot = tier.slot
    if not slot then
        for _, chain in ipairs(C.data.Chains or {}) do
            for _, stage in ipairs(chain) do
                if stage.list == tier.list and tostring(stage.label or ''):find('Epic') then
                    slot = (stage.slots and stage.slots[class]) or stage.slot
                    break
                end
            end
            if slot then break end
        end
    end
    if not slot then return nil end
    local lc = C.data[tier.list]
    if type(lc) ~= 'table' then return nil end
    local entry = (lc[class] or {})[slot] or (lc.Template or {})[slot]
    if type(entry) == 'table' then entry = entry.item or entry[1] end
    if type(entry) ~= 'string' then return nil end
    return trim(entry:match('^[^/|]+') or entry)
end
-- does this toon's scan have this exact item (worn, bags or bank)? The name must
-- match whole: a BiS entry's other parts ("Globe of Discordant Energy") are
-- alternatives for the slot, and owning one does not mean owning the epic.
local function epicHas(core, d, weapon)
    if not E or not weapon or weapon == '' then return nil end
    local key = tostring(d.name):lower()
    st.ix[key] = st.ix[key] or E.index(d)
    local e = st.ix[key].names[weapon:lower()]
    if e and (e.count or 0) > 0 then return e end
    return nil
end
local function drawEpics(core, C)
    local dir = laznewbDir(core)
    local B = bars(core)
    st.epicOpen = st.epicOpen or {}
    if not dir then ImGui.TextDisabled('laznewb is not installed (lua\\laznewb) - its step lists are missing; owned epics below still come from the scans.') end
    for i, d in ipairs(st.order) do
        local cls = tostring(d.class or ''):lower()
        local short = EPIC_SHORT[cls]
        local prog = epicProgress(core, d.name)
        ImGui.PushID('ep' .. i)
        core.toonButton(d.name, d.class, 'bis_ep' .. i, false)
        if not short then ImGui.SameLine(); ImGui.TextDisabled('no epic list for this class') end
        -- the weapons for this toon's BiS tiers; owning a later epic counts for the
        -- earlier ones, so work down from the top (Legendary is its own line)
        local weapons, owned = {}, {}
        for ti, t in ipairs(EPIC_TIERS) do if t.list then weapons[ti] = epicWeapon(C, t, d.class) end end
        local best = nil
        for ti = #EPIC_TIERS, 1, -1 do
            local t = EPIC_TIERS[ti]
            if t.list and t.label ~= 'Legendary' then
                if weapons[ti] then local e = epicHas(core, d, weapons[ti]); if e and not best then best = { weapon = weapons[ti], where = e.where } end end
                owned[ti] = best
            elseif t.label == 'Legendary' then
                local e = epicHas(core, d, weapons[ti])
                owned[ti] = e and { weapon = weapons[ti], where = e.where } or nil
            end
        end
        for ti, t in ipairs(EPIC_TIERS) do
            if short then
                local saved = (prog and prog[(tostring(d.name) .. '|' .. cls .. '|' .. t.label):lower()]) or {}
                local done = 0
                for _, v in pairs(saved) do if v == true then done = done + 1 end end
                local steps = (t.suffix and epicSteps(core, short, t.suffix)) or nil
                local total = steps and #steps or nil
                local own = owned[ti]
                if own or done > 0 or total then
                    ImGui.Text(esc('    ' .. t.label))
                    ImGui.SameLine(110)
                    if own then
                        if B and total and total > 0 then
                            B.bar(1, 220, 12, B.GREEN, 'have it')
                        else
                            ImGui.TextColored(0.40, 0.86, 0.52, 1, esc('have it: ' .. own.weapon .. (own.where and (' (' .. own.where .. ')') or '')))
                        end
                    elseif B and total and total > 0 then
                        B.bar(done / total, 220, 12, done >= total and B.GREEN or B.BLUE, string.format('%d of %d steps', done, total))
                    else
                        ImGui.TextDisabled(esc(string.format('%d step%s done%s', done, done == 1 and '' or 's', total and '' or ' (the step list needs lsqlite3 - TurboGear installs it on its first run)')))
                    end
                    if steps then
                        ImGui.SameLine()
                        local k = d.name .. t.label
                        if ImGui.SmallButton((st.epicOpen[k] and 'Hide steps' or 'Steps') .. '##bis_eps' .. ti) then st.epicOpen[k] = not st.epicOpen[k] end
                        if st.epicOpen[k] then
                            local nextShown = false
                            for _, r in ipairs(steps) do
                                local isDone = saved[tostring(r.step)] == true
                                local what = (ACTION[tostring(r.type or '')] or tostring(r.type or 'Step'):gsub('_', ' '):lower())
                                local txt = string.format('      %s %d. %s%s%s%s', isDone and 'OK' or '  ', tonumber(r.step) or 0, what,
                                    (r.what and r.what ~= '') and (': ' .. r.what) or '', (r.npc and r.npc ~= '') and ('  - ' .. r.npc) or '', (r.zone and r.zone ~= '') and ('  (' .. r.zone .. ')') or '')
                                if isDone then ImGui.TextDisabled(esc(txt))
                                elseif not nextShown then ImGui.TextColored(0.97, 0.83, 0.42, 1, esc(txt .. '   <- next')); nextShown = true
                                else ImGui.Text(esc(txt)) end
                            end
                        end
                    end
                elseif t.list and weapons[ti] then
                    -- the scan says this tier is not owned, and laznewb has nothing on it
                    ImGui.Text(esc('    ' .. t.label))
                    ImGui.SameLine(110)
                    ImGui.TextDisabled(esc('not owned - ' .. weapons[ti]))
                end
            end
        end
        if dir and not prog then
            ImGui.TextDisabled(esc('    no progress file for this toon (lua\\laznewb\\epic_progress_' .. tostring(d.name):lower() .. '.lua) - laznewb has not recorded steps for this toon; owned epics still show from the scan.'))
        end
        ImGui.PopID()
    end
    ImGui.TextDisabled('Epics from the scans (lazbisalt\'s lists) and laznewb\'s step lists (lua\\laznewb). Tick steps off in laznewb; this only reads them.')
end

local function drawInfo(core, C)
    for i, inf in ipairs(C.data.Info or {}) do
        if ImGui.CollapsingHeader(esc(tostring(inf.Name or ('Note ' .. i))) .. '###bis_info' .. i) then
            for line in (tostring(inf.Text or '') .. '\n'):gmatch('([^\n]*)\n') do ImGui.Text(esc(line)) end
        end
    end
    ImGui.Separator()
    for i, l in ipairs(C.data.Links or {}) do
        ImGui.Text(esc(tostring(l.label)))
        ImGui.SameLine()
        if ImGui.SmallButton('Copy the link##bis_link' .. i) then pcall(ImGui.SetClipboardText, tostring(l.url)); st.msg = 'Copied: ' .. tostring(l.url) end
        if ImGui.IsItemHovered() then ImGui.SetTooltip(esc(tostring(l.url))) end
    end
end

local function draw(ctx)
    local core = ctx.core
    if not eng(core) then ImGui.TextColored(0.96, 0.46, 0.46, 1, 'lib/bisengine.lua is missing.'); return end
    local C = E.load(core)
    if not C.data then ImGui.TextColored(0.96, 0.46, 0.46, 1, 'No BiS data: lazbisalt\'s bis.lua was not found and EQmanager\'s copy (lib\\bis\\bis.lua) is missing.'); return end
    ImGui.TextDisabled(esc('Lists from ' .. tostring(C.from) .. '   -   ' .. #st.order .. ' scanned toon' .. (#st.order == 1 and '' or 's')))
    ImGui.SameLine()
    if ImGui.SmallButton(core.withIcon('FA_USERS', 'Scan "Send to"') .. '##bis_scan') then core.send('/lua run EQmanager/scan'); st.nextLoad = os.time() + 5; st.msg = 'Scanning - each toon shows its new gear here when saved.' end
    if st.msg ~= '' then ImGui.TextColored(0.52, 0.86, 0.62, 1, esc(st.msg)) end
    local gm = core.shared.giveStatus and select(1, core.shared.giveStatus())
    if gm and gm ~= '' and gm ~= st.msg then ImGui.TextDisabled(esc(gm)) end
    if ImGui.BeginTabBar('bis_views') then
        local views = {
            { 'FA_CHECK_SQUARE_O', 'Checklist', function() drawChecklist(core, C) end },
            { 'FA_SEARCH', 'Who needs it', function() drawWhoNeeds(core, C) end },
            { 'FA_MAGIC', 'Spells', function() drawSpells(core, C) end },
            { 'FA_CLOCK_O', 'Lockouts', function() drawLockouts(core) end },
            { 'FA_FLAG_CHECKERED', 'Epics', function() drawEpics(core, C) end },
            { 'FA_INFO_CIRCLE', 'Info', function() drawInfo(core, C) end },
        }
        for i, v in ipairs(views) do
            if ImGui.BeginTabItem(core.withIcon(v[1], v[2]) .. '##bis_v' .. i) then
                local ok, err = pcall(v[3])
                if not ok then ImGui.TextColored(0.96, 0.46, 0.46, 1, esc(tostring(err))) end
                ImGui.EndTabItem()
            end
        end
        ImGui.EndTabBar()
    end
end

return {
    id = 'bis',
    label = 'BiS',
    group = 'BiS',
    icon = 'FA_TROPHY',
    order = 10,
    version = '1.20',
    draw = draw,
    tick = tick,
}
