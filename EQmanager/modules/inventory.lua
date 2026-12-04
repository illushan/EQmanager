--[[
  Inventory - every toon's worn gear, bags, bank and shared bank, coin and free
  slots, with the game's own item icons; and a search across every toon at
  once ("who has a Fine Silk?"). The layout follows EZInventory's (Worn,
  Bags, Bank, all toons) but the data comes from EQmanager's scan, so no
  extra Lua has to run on the other toons.
    - Scan this toon / Scan "Send to" fills it (Play > Database uses the same scan).
    - Hover an item for its details; click it to see who else has one.
    - Items on this toon can be inspected (the game's item window).
    - Tradable items in bags can be traded to another toon (Trade button, or right-click
      the row): give it away, or ask the owner to send it to you. Alt currency travels
      the same way as an item: Create it on the Alt. Currency tab, trade the item,
      Reclaim it on the other toon (Coin and currency, below the table).
  Each toon's view is as of its last scan; the time shows at the top.
]]

local mq = require('mq')

local st = { toons = {}, order = {}, sel = nil, find = '', nextLoad = 0, stamps = {}, msg = '', view = 1, sortBy = 1 }

local CELL = 40
local SLOT_NAMES = {
    [0] = 'Charm', [1] = 'Left Ear', [2] = 'Head', [3] = 'Face', [4] = 'Right Ear', [5] = 'Neck', [6] = 'Shoulders',
    [7] = 'Arms', [8] = 'Back', [9] = 'Left Wrist', [10] = 'Right Wrist', [11] = 'Range', [12] = 'Hands', [13] = 'Primary',
    [14] = 'Secondary', [15] = 'Left Ring', [16] = 'Right Ring', [17] = 'Chest', [18] = 'Legs', [19] = 'Feet', [20] = 'Waist',
    [21] = 'Power Source', [22] = 'Ammo',
}
-- the worn slots in rows, roughly as the inventory window has them
local WORN_ROWS = {
    { 1, 2, 3, 4, 5 },
    { 6, 7, 8, 9, 10 },
    { 12, 17, 20, 18, 19 },
    { 15, 16, 0, 21 },
    { 13, 14, 11, 22 },
}

local function trim(s) return (tostring(s or ''):gsub('^%s+', ''):gsub('%s+$', '')) end
local function esc(s) return (tostring(s or ''):gsub('%%', '%%%%')) end

---------------------------------------------------------------------------
-- Reading the scans
---------------------------------------------------------------------------
local function scanFiles(core)
    local list = {}
    local folder = core.dumpDir() .. '/Scans'
    for _, f in ipairs(core.listDir(folder)) do
        local who = f:match('^(.+)%.lua$')
        if who then list[#list + 1] = { who = who, path = folder .. '/' .. f } end
    end
    return list
end

local function whereText(kind, b, j)
    local function bagName() return b and b.bag and b.bag.n or '?' end
    if kind == 'worn' then return SLOT_NAMES[j] or ('slot ' .. tostring(j)) end
    local base = (kind == 'bags' and ('bag ' .. (b.slot - 22))) or (kind == 'bank' and ('bank ' .. b.slot)) or ('shared bank ' .. b.slot)
    if j then return 'In ' .. bagName() .. ' (' .. base .. '), slot ' .. j end
    return (kind == 'bags' and 'Pack slot ' .. (b.slot - 22)) or (kind == 'bank' and 'Bank slot ' .. b.slot) or ('Shared bank slot ' .. b.slot)
end

-- one flat list of everything a toon has, for the list view and the search
local function flatten(name, inv)
    local all = {}
    for _, it in ipairs(inv.equipped or {}) do all[#all + 1] = { it = it, toon = name, where = whereText('worn', nil, it.slot), area = 'Worn' } end
    for _, kind in ipairs({ 'bags', 'bank', 'shared' }) do
        local area = (kind == 'bags' and 'Bags') or (kind == 'bank' and 'Bank') or 'Shared bank'
        for _, b in ipairs(inv[kind] or {}) do
            local used = 0
            for _ in pairs(b.items or {}) do used = used + 1 end
            all[#all + 1] = { it = b.bag, toon = name, where = whereText(kind, b, nil), area = area, bagUsed = used }
            for j, it in pairs(b.items or {}) do
                all[#all + 1] = { it = it, toon = name, where = whereText(kind, b, j), area = area }
            end
        end
    end
    return all
end

local function load(core)
    for _, f in ipairs(scanFiles(core)) do
        local stamp = core.modTime(f.path)
        if stamp ~= st.stamps[f.path] then
            st.stamps[f.path] = stamp
            local d = core.loadData(f.path)
            if type(d) == 'table' then
                local name = tostring(d.name or f.who)
                st.toons[name:lower()] = {
                    name = name, class = d.class, level = d.level, time = d.time, inv = d.inv, currency = d.currency,
                    zone = d.where and d.where.zone, zoneName = d.where and d.where.zoneName,
                    all = type(d.inv) == 'table' and flatten(name, d.inv) or {},
                }
            end
        end
    end
    local order = {}
    for _, t in pairs(st.toons) do order[#order + 1] = t end
    table.sort(order, function(a, b) return a.name:lower() < b.name:lower() end)
    st.order = order
    if not st.sel or not st.toons[st.sel] then
        local me = core.me():lower()
        st.sel = st.toons[me] and me or (order[1] and order[1].name:lower()) or nil
    end
end

local function tick(ctx)
    -- Give for other tabs (BiS), and its answer, even with this tab closed
    local core0 = ctx.core
    if not core0.shared.giveItem then
        core0.shared.giveItem = function(owner, item, to) if st.giveVia then st.giveVia(core0, owner, item, to) end end
        core0.shared.giveStatus = function() return st.msg, st.giving end
    end
    if st.giving and st.giveResult then pcall(st.giveResult, core0) end
    local now = os.time()
    if now >= st.nextLoad then
        st.nextLoad = now + 10
        pcall(load, ctx.core)
    end
end

---------------------------------------------------------------------------
-- Drawing items: the game's own icons (A_DragItem), on the recessed slot picture
---------------------------------------------------------------------------
local anims = nil
local function textures()
    if anims == nil then
        anims = false
        local ok1, items = pcall(function() return mq.FindTextureAnimation('A_DragItem') end)
        local ok2, box = pcall(function() return mq.FindTextureAnimation('A_RecessedBox') end)
        if ok1 and items then anims = { items = items, box = (ok2 and box) or nil } end
    end
    return anims or nil
end

local function tooltip(core, e)
    local it = e.it
    local ok = pcall(ImGui.BeginTooltip)
    if not ok then return end
    ImGui.TextColored(0.95, 0.85, 0.45, 1, esc(it.n))
    if e.toon then ImGui.Text(esc(e.toon .. ' - ' .. e.where)) end
    local flags = {}
    if it.nd then flags[#flags + 1] = 'NO DROP' end
    if it.lo then flags[#flags + 1] = 'LORE' end
    if (it.sz or 0) > 0 then flags[#flags + 1] = it.sz .. '-slot bag' end
    if #flags > 0 then ImGui.TextColored(0.96, 0.60, 0.40, 1, esc(table.concat(flags, '   '))) end
    local stats = {}
    if it.ac then stats[#stats + 1] = 'AC ' .. it.ac end
    if it.hp then stats[#stats + 1] = 'HP ' .. it.hp end
    if it.ma then stats[#stats + 1] = 'Mana ' .. it.ma end
    if #stats > 0 then ImGui.Text(esc(table.concat(stats, '   '))) end
    if (it.c or 1) > 1 then ImGui.Text(esc('Stack of ' .. it.c)) end
    if trim(it.t) ~= '' then ImGui.TextDisabled(esc(it.t .. (it.id and it.id > 0 and ('   ID ' .. it.id) or ''))) end
    ImGui.TextDisabled('Click: who else has one')
    pcall(ImGui.EndTooltip)
end

-- one 40x40 slot; nil item draws an empty slot with its name on hover
-- can this be traded? Only when it is known not to be No Drop:
--   this toon: the game is asked (FindItem.NoDrop, kept 15 seconds); another toon: its scan must say nd = false
--   (scans from before 1.31 only marked No Drop items, so for those an item is "unknown" until scanned again);
--   only items in bags; not a bag with things in it. give.lua checks No Drop again before it trades.
local ndLive = {}
local function canTrade(core, e)
    if not e or not e.it then return false, '' end
    if e.area ~= 'Bags' then return false, (e.area == 'Bank' or e.area == 'Shared bank') and 'Banked' or 'Worn' end
    if e.it.nd == true then return false, 'No Drop' end
    if (e.bagUsed or 0) > 0 then return false, 'A bag with things in it - empty it first' end
    if tostring(e.toon):lower() == tostring(core.me()):lower() then
        local key = tostring(e.it.n)
        local c = ndLive[key]
        if not c or os.time() - c.at > 15 then
            local ok, v = pcall(function() local f = mq.TLO.FindItem('=' .. key); if f() then return f.NoDrop() end; return nil end)
            c = { at = os.time() }
            if ok then c.v = v end          -- (not "ok and v or nil": v is false for a tradable item)
            ndLive[key] = c
        end
        if c.v == true then return false, 'No Drop' end
        if c.v == false then return true end
        return false, 'Not found in your bags now'
    end
    if e.it.nd == false then return true end
    return false, 'No Drop unknown - scan ' .. tostring(e.toon) .. ' again to trade it'
end

local function cell(core, e, id, emptyName)
    local T = textures()
    pcall(ImGui.BeginGroup)
    local okPos, x, y = pcall(ImGui.GetCursorPos)
    if not okPos or type(x) ~= 'number' then x, y = nil, nil end
    if T and T.box and x then
        pcall(ImGui.DrawTextureAnimation, T.box, CELL, CELL)
        pcall(ImGui.SetCursorPos, x, y)
    end
    local clicked, hovered = false, false
    local clickedR = false
    if e and T and x and (e.it.i or 0) > 0 then
        pcall(function() T.items:SetTextureCell(e.it.i - 500) end)
        pcall(ImGui.DrawTextureAnimation, T.items, CELL, CELL)
        pcall(ImGui.SetCursorPos, x, y)
        clicked = ImGui.InvisibleButton('##' .. id, CELL, CELL)
        hovered = ImGui.IsItemHovered()
        clickedR = ImGui.IsItemClicked(1)
        if (e.it.c or 1) > 1 then
            pcall(ImGui.SetCursorPos, x + 2, y + CELL - 16)
            ImGui.TextColored(1, 1, 1, 1, tostring(e.it.c))
        end
    elseif e then
        local short = tostring(e.it.n):gsub('[^%w ]', ''):sub(1, 5)
        clicked = ImGui.Button(esc(short) .. '##' .. id, CELL, CELL)
        hovered = ImGui.IsItemHovered()
        clickedR = ImGui.IsItemClicked(1)
    else
        ImGui.Button('##' .. id, CELL, CELL)
        if emptyName and ImGui.IsItemHovered() then ImGui.SetTooltip(esc(emptyName .. ' (empty)')) end
    end
    pcall(ImGui.EndGroup)
    if e and hovered then tooltip(core, e) end
    if e and clicked then st.find = e.it.n end
    -- right-click a tradable item in bags: open the Trade panel for it
    if e and clickedR and canTrade(core, e) then
        st.give = { owner = e.toon, item = e.it.n, count = e.it.c or 1, mode = 'all', dir = 'give', e = e }
    end
end

---------------------------------------------------------------------------
-- Views
---------------------------------------------------------------------------
local function drawWorn(core, t)
    local bySlot = {}
    for _, it in ipairs(t.inv.equipped or {}) do bySlot[it.slot] = it end
    for ri, row in ipairs(WORN_ROWS) do
        for ci, slot in ipairs(row) do
            if ci > 1 then ImGui.SameLine() end
            local it = bySlot[slot]
            cell(core, it and { it = it, toon = t.name, where = SLOT_NAMES[slot], area = 'Worn' } or nil, 'w' .. ri .. '_' .. ci, SLOT_NAMES[slot])
        end
    end
end

local function drawBags(core, t, kind)
    local list = t.inv[kind] or {}
    if #list == 0 then
        ImGui.TextDisabled(kind == 'bags' and 'Nothing in the pack slots.' or 'Nothing here (the bank shows after the toon has been to a bank this session, on some clients).')
        return
    end
    local perRow = 8
    for bi, b in ipairs(list) do
        ImGui.PushID(kind .. bi)
        cell(core, { it = b.bag, toon = t.name, where = whereText(kind, b, nil) }, 'bag', nil)
        ImGui.SameLine()
        local used = 0
        for _ in pairs(b.items or {}) do used = used + 1 end
        if (b.bag.sz or 0) > 0 then
            ImGui.TextColored(0.95, 0.85, 0.45, 1, esc(b.bag.n))
            ImGui.SameLine()
            ImGui.TextDisabled(esc(string.format('%d of %d slots used', used, b.bag.sz)))
            for j = 1, b.bag.sz do
                if (j - 1) % perRow ~= 0 then ImGui.SameLine() end
                local it = b.items and b.items[j]
                cell(core, it and { it = it, toon = t.name, where = whereText(kind, b, j), area = (kind == 'bags' and 'Bags') or (kind == 'bank' and 'Bank') or 'Shared bank' } or nil, 's' .. j, 'Slot ' .. j)
            end
        else
            ImGui.Text(esc(b.bag.n))
        end
        ImGui.PopID()
        ImGui.Separator()
    end
end

local function drawList(core, rows, showToon)
    local flags = ((ImGuiTableFlags and ImGuiTableFlags.RowBg) or 0) + ((ImGuiTableFlags and ImGuiTableFlags.BordersInnerH) or 0)
    local cols = showToon and 5 or 4
    if not ImGui.BeginTable('inv_list', cols, flags) then return end
    local okRows, errRows = pcall(function()
    pcall(ImGui.TableSetupColumn, '', (ImGuiTableColumnFlags and ImGuiTableColumnFlags.WidthFixed) or 0, 26)
    pcall(ImGui.TableSetupColumn, 'Item')
    pcall(ImGui.TableSetupColumn, 'Count', (ImGuiTableColumnFlags and ImGuiTableColumnFlags.WidthFixed) or 0, 50)
    if showToon then pcall(ImGui.TableSetupColumn, 'Toon', (ImGuiTableColumnFlags and ImGuiTableColumnFlags.WidthFixed) or 0, 100) end
    pcall(ImGui.TableSetupColumn, 'Where')
    -- click a header to sort (icon column: by item value; Item, Count, Toon, Where)
    local ST = core.sortTable
    local id = showToon and 'inv_list_all' or 'inv_list_one'
    if ST then
        local heads = showToon and { '', 'Item', 'Count', 'Toon', 'Where' } or { '', 'Item', 'Count', 'Where' }
        ST.headers(id, heads)
        for _, e in ipairs(rows) do
            e.keys = showToon and { tonumber(e.it.i) or 0, tostring(e.it.n):lower(), tonumber(e.it.c) or 1, tostring(e.toon):lower(), tostring(e.where):lower() }
                or { tonumber(e.it.i) or 0, tostring(e.it.n):lower(), tonumber(e.it.c) or 1, tostring(e.where):lower() }
        end
        ST.sort(id, rows)
    else
        pcall(ImGui.TableHeadersRow)
    end
    local T = textures()
    for ri, e in ipairs(rows) do
        if ri > 400 then break end
        ImGui.TableNextRow()
        ImGui.TableNextColumn()
        if T and (e.it.i or 0) > 0 then
            pcall(function() T.items:SetTextureCell(e.it.i - 500) end)
            pcall(ImGui.DrawTextureAnimation, T.items, 20, 20)
        end
        ImGui.TableNextColumn()
        if ImGui.Selectable(esc(e.it.n) .. '##r' .. ri, false) then st.find = e.it.n end
        if ImGui.IsItemHovered() then tooltip(core, e) end
        if ImGui.IsItemClicked(1) and canTrade(core, e) then
            st.give = { owner = e.toon, item = e.it.n, count = e.it.c or 1, mode = 'all', dir = 'give', e = e }
        end
        ImGui.TableNextColumn()
        ImGui.Text(tostring(e.it.c or 1))
        if showToon then
            ImGui.TableNextColumn()
            ImGui.Text(esc(e.toon))
        end
        ImGui.TableNextColumn()
        ImGui.TextDisabled(esc(e.where))
        if e.area == 'Bags' then
            ImGui.SameLine()
            local okT, why = canTrade(core, e)
            if okT then
                if ImGui.SmallButton(core.withIcon('FA_GIFT', 'Trade') .. '##trade' .. ri) then st.give = { owner = e.toon, item = e.it.n, count = e.it.c or 1, mode = 'all', dir = 'give', e = e } end
                if ImGui.IsItemHovered() then ImGui.SetTooltip('Trade this to another toon, or ask them to send it to you. Right-click the row does the same.') end
            else
                if why == 'No Drop' then ImGui.TextColored(0.96, 0.46, 0.46, 1, 'No Drop') else ImGui.TextDisabled(esc(why)) end
            end
        elseif e.area == 'Bank' or e.area == 'Shared bank' then
            ImGui.SameLine()
            ImGui.TextDisabled('Banked')
            if ImGui.IsItemHovered() then ImGui.SetTooltip('Take it out of the bank first - only items in bags can be traded.') end
        end
        if e.toon:lower() == core.me():lower() then
            ImGui.SameLine()
            if ImGui.SmallButton('Inspect##ins' .. ri) then
                pcall(function() mq.TLO.FindItem('=' .. e.it.n).Inspect() end)
            end
        end
    end
    end)
    ImGui.EndTable()          -- always closed, even when a row went wrong
    if not okRows then ImGui.TextColored(0.96, 0.46, 0.46, 1, esc(tostring(errRows))) end
    if #rows > 400 then ImGui.TextDisabled(esc(string.format('Showing 400 of %d - search to narrow it.', #rows))) end
end

local function drawSearch(core)
    local needle = trim(st.find):lower()
    local rows, owners, total = {}, {}, 0
    for _, t in ipairs(st.order) do
        for _, e in ipairs(t.all) do
            if tostring(e.it.n):lower():find(needle, 1, true) then
                rows[#rows + 1] = e
                owners[e.toon] = (owners[e.toon] or 0) + (e.it.c or 1)
                total = total + (e.it.c or 1)
            end
        end
    end
    table.sort(rows, function(a, b)
        if a.it.n:lower() ~= b.it.n:lower() then return a.it.n:lower() < b.it.n:lower() end
        return a.toon:lower() < b.toon:lower()
    end)
    local who = {}
    for n, c in pairs(owners) do who[#who + 1] = string.format('%s (%d)', n, c) end
    table.sort(who)
    ImGui.TextColored(0.52, 0.86, 0.62, 1, esc(string.format('%d found, %d in all, on %d toons', #rows, total, #who)))
    if #who > 0 then ImGui.TextDisabled(esc(table.concat(who, ', '))) end
    drawList(core, rows, true)
end

-- the request file for the toon that has the item, then give.lua on that toon.
-- dir 'give': the owner gives it to 'to'. dir 'request': the owner sends it to me.
local function ser(t)
    local o = {}
    for k, v in pairs(t) do
        local val = (type(v) == 'number' and tostring(v)) or (type(v) == 'boolean' and tostring(v)) or string.format('%q', tostring(v))
        o[#o + 1] = string.format('[%q] = %s', tostring(k), val)
    end
    return 'return { ' .. table.concat(o, ', ') .. ' }\n'
end
local function sendTradeRequest(core, g, to)
    local dir = core.dumpDir() .. '/Give requests'
    core.ensureDir(dir)
    os.remove(dir .. '/' .. g.owner .. ' result.lua')
    core.writeFile(dir .. '/' .. g.owner .. '.lua', ser({ item = g.item, to = to, mode = g.mode, at = os.time(),
        accept = core.toonText(to, '/notify TradeWnd TRDW_Trade_Button leftmouseup') }))
    core.sendTo(g.owner, '/lua run EQmanager/give')
    st.giving = { owner = g.owner, to = to, item = g.item, at = os.time() }
    st.give = nil
    st.msg = (g.dir == 'request' and string.format('%s is sending %s to you...', g.owner, g.item)
        or string.format('%s is giving %s to %s...', g.owner, g.item, to))
end
local function drawGive(ctx)
    local core, cfg = ctx.core, ctx.cfg
    local g = st.give
    if not g then return end
    local me = core.me()
    local canRequest = g.owner:lower() ~= me:lower()
    if not canRequest then g.dir = 'give' end
    ImGui.TextColored(0.52, 0.86, 0.62, 1, esc(core.withIcon('FA_GIFT', string.format('Trade %s (%s on %s)', g.item, g.count > 1 and ('a stack of ' .. g.count) or 'one', g.owner))))
    -- however the panel was opened, the item must pass the same check (never a No Drop item)
    local okT, why = canTrade(core, g.e or { it = { n = g.item }, toon = g.owner, area = 'Bags' })
    if not okT then
        ImGui.TextColored(0.96, 0.46, 0.46, 1, esc('It cannot be traded: ' .. tostring(why) .. '.'))
        if ImGui.SmallButton('Cancel##give_cancel_nd') then st.give = nil end
        ImGui.Separator()
        return
    end
    -- direction: give it away, or ask the owner to send it to me
    if canRequest then
        g.dir = g.dir or 'give'
        local dirNames = { 'Give it to a toon', 'Ask them to send it to me' }
        local dirSel = g.dir == 'request' and 2 or 1
        ImGui.SetNextItemWidth(220)
        local nd = ImGui.Combo('##trade_dir', dirSel, dirNames, #dirNames)
        if type(nd) == 'number' then g.dir = nd == 2 and 'request' or 'give' end
    end
    local names = {}
    for _, r in ipairs(cfg.roster or {}) do if r.name and r.name:lower() ~= g.owner:lower() then names[#names + 1] = r.name end end
    for _, t in ipairs(st.order) do
        local dup = false
        for _, n in ipairs(names) do if n:lower() == t.name:lower() then dup = true end end
        if not dup and t.name:lower() ~= g.owner:lower() then names[#names + 1] = t.name end
    end
    local to = nil
    if g.dir == 'request' then
        to = me
        ImGui.Text(esc('To: ' .. me .. ' (you)'))
    else
        if #names == 0 then ImGui.TextDisabled('No other toon to give it to.'); return end
        if g.presetTo then
            for i, n in ipairs(names) do if n:lower() == tostring(g.presetTo):lower() then g.to = i break end end
            g.presetTo = nil
        end
        g.to = g.to or 1
        if g.to > #names then g.to = 1 end
        ImGui.SetNextItemWidth(150)
        local nt = ImGui.Combo('to##give_to', g.to, names, #names)
        if type(nt) == 'number' and names[nt] then g.to = nt end
        to = names[g.to]
    end
    if g.count > 1 then
        ImGui.SameLine()
        local one = ImGui.Checkbox('only one##give_one', g.mode == 'one')
        if type(one) == 'boolean' then g.mode = one and 'one' or 'all' end
    end
    -- same zone? the owner's zone comes from its last scan; give.lua checks it live too
    local myZone = nil
    pcall(function() myZone = mq.TLO.Zone.ShortName() end)
    local oToon = st.toons[g.owner:lower()]
    local oZone = oToon and oToon.zone
    if myZone and oZone then
        if tostring(myZone):lower() == tostring(oZone):lower() then
            ImGui.TextColored(0.52, 0.86, 0.62, 1, esc('Both in ' .. tostring(myZone) .. ' (from ' .. g.owner .. '\'s last scan).'))
        else
            ImGui.TextColored(0.96, 0.46, 0.46, 1, esc('Different zones: you are in ' .. tostring(myZone) .. ', ' .. g.owner .. ' was last scanned in ' .. tostring(oZone) .. '. The trade cannot start until both are in the same zone.'))
        end
    elseif not oZone then
        ImGui.TextDisabled('Zone check: ' .. g.owner .. '\'s zone is unknown from the scan - it will be checked when the trade runs.')
    end
    if not g.confirm then
        ImGui.SameLine()
        if ImGui.Button(core.withIcon('FA_HANDSHAKE_O', g.dir == 'request' and 'Ask for it' or 'Give it') .. '##give_go') then g.confirm = true end
        ImGui.SameLine()
        if ImGui.SmallButton('Cancel##give_cancel') then st.give = nil end
    else
        local summary = g.dir == 'request' and string.format('%s sends %s to you?', g.owner, g.item)
            or string.format('%s gives %s to %s?', g.owner, g.item, to)
        ImGui.TextColored(1, 0.85, 0.3, 1, esc('Send it? ' .. summary))
        if ImGui.Button(core.withIcon('FA_HANDSHAKE_O', 'Yes, send it') .. '##trade_yes') then sendTradeRequest(core, g, to) end
        ImGui.SameLine()
        if ImGui.SmallButton('Back##trade_back') then g.confirm = false end
    end
    ImGui.TextDisabled('Both toons must be in the same zone. The giver walks over with MQ2Nav if it is further than 15. No Drop, worn and banked items cannot be given; nothing happens in a fight. Coin is not moved by this - type it into the trade window by hand while it is open. Alt currency moves as an item: Create it on the Alt. Currency tab, trade the item, then Reclaim it (see Coin and currency).')
    ImGui.Separator()
end
-- other tabs (BiS) trade through the same panel: open it here and jump to this tab
local function giveVia(core, owner, item, to)
    -- the owner's own row for it (a tradable one first), so the panel can check it like any other
    local t = st.toons[tostring(owner):lower()]
    local pick = nil
    for _, e in ipairs(t and t.all or {}) do
        if e.it and tostring(e.it.n):lower() == tostring(item):lower() then
            if canTrade(core, e) then pick = e; break end
            pick = pick or e
        end
    end
    st.give = { owner = owner, item = item, count = 1, mode = 'one', dir = 'give', presetTo = to,
        e = pick or { it = { n = item }, toon = owner, area = 'Bags' } }
    core.goTab('inventory')
end

st.giveVia = giveVia

local function giveResult(core)
    local gv = st.giving
    if not gv then return end
    local d = core.loadData(core.dumpDir() .. '/Give requests/' .. gv.owner .. ' result.lua')
    if type(d) == 'table' and d.at then
        st.msg = (d.ok and 'Done: ' or 'Not done: ') .. gv.owner .. ' ' .. tostring(d.msg)
        st.giving = nil
        if d.ok then st.nextLoad = 0 end
    elseif os.time() - gv.at > 60 then
        st.msg = 'No answer from ' .. gv.owner .. ' in a minute - is EQmanager\'s folder on that toon, and is it in the game?'
        st.giving = nil
    end
end

-- every toon's coin and alternate currencies side by side
st.giveResult = giveResult

local function drawCurrency(ctx)
    local core, cfg = ctx.core, ctx.cfg
    local names, seen = {}, {}
    for _, t in ipairs(st.order) do
        local cur = t.currency or {}
        for n in pairs(cur.alt or {}) do if not seen[n] then seen[n] = true; names[#names + 1] = n end end
        for n in pairs(cur.items or {}) do if not seen[n .. '|item'] then seen[n .. '|item'] = true; names[#names + 1] = n .. ' (item)' end end
    end
    table.sort(names)
    local toons = {}
    for _, t in ipairs(st.order) do toons[#toons + 1] = t end
    if #toons == 0 then ImGui.TextDisabled('No scans yet.'); return end
    local cols = #toons + 2
    local flags = ((ImGuiTableFlags and ImGuiTableFlags.RowBg) or 0) + ((ImGuiTableFlags and ImGuiTableFlags.BordersInnerH) or 0)
    if ImGui.BeginTable('inv_cur', cols, flags) then
        local ok, err = pcall(function()
            pcall(ImGui.TableSetupColumn, 'Currency')
            for _, t in ipairs(toons) do pcall(ImGui.TableSetupColumn, t.name) end
            pcall(ImGui.TableSetupColumn, 'All')
            local heads = { 'Currency' }
            for _, t in ipairs(toons) do heads[#heads + 1] = t.name end
            heads[#heads + 1] = 'All'
            local ST = core.sortTable
            if ST then ST.headers('inv_cur', heads) else pcall(ImGui.TableHeadersRow) end
            local rowsC = {}
            local function row(label, get)
                local r = { label, keys = { label:lower() } }
                local total = 0
                for ti, t in ipairs(toons) do
                    local v = tonumber(get(t)) or 0
                    total = total + v
                    r[ti + 1] = v; r.keys[ti + 1] = v
                end
                r[#toons + 2] = total; r.keys[#toons + 2] = total
                rowsC[#rowsC + 1] = r
            end
            local function drawRows()
                if ST then ST.sort('inv_cur', rowsC) end
                for _, r in ipairs(rowsC) do
                    ImGui.TableNextRow(); ImGui.TableNextColumn(); ImGui.Text(esc(r[1]))
                    for ti = 1, #toons do
                        ImGui.TableNextColumn()
                        local v = r[ti + 1]
                        if v > 0 then ImGui.Text(tostring(v)) else ImGui.TextDisabled('-') end
                    end
                    ImGui.TableNextColumn(); ImGui.TextColored(0.97, 0.83, 0.42, 1, tostring(r[#toons + 2]))
                end
            end
            row('Platinum (on you)', function(t) return t.inv and t.inv.coin and t.inv.coin.plat end)
            row('Platinum (bank)', function(t) return t.inv and t.inv.coin and t.inv.coin.bank end)
            row('Gold (on you)', function(t) return t.inv and t.inv.coin and t.inv.coin.gold end)
            row('Silver (on you)', function(t) return t.inv and t.inv.coin and t.inv.coin.silver end)
            row('Copper (on you)', function(t) return t.inv and t.inv.coin and t.inv.coin.copper end)
            row('Radiant crystals', function(t) return t.currency and t.currency.radiant end)
            row('Ebon crystals', function(t) return t.currency and t.currency.ebon end)
            for _, n in ipairs(names) do
                local item = n:match('^(.-) %(item%)$')
                row(n, function(t) local c = t.currency or {}; if item then return (c.items or {})[item] end; return (c.alt or {})[n] end)
            end
            drawRows()
        end)
        ImGui.EndTable()
        if not ok then ImGui.TextColored(0.96, 0.46, 0.46, 1, esc(tostring(err))) end
    end
    -- send alt currency: Create the item on one toon, trade the item, Reclaim it on the other.
    -- The Create and Reclaim clicks are done by hand in the game's Alt. Currency tab
    -- (their button names in the window are not in any MQ doc EQmanager could check,
    -- so it will not guess them - the steps below name the buttons as the game labels them).
    ImGui.Separator()
    ImGui.TextColored(0.95, 0.85, 0.45, 1, 'Send alt currency to another toon')
    ImGui.TextDisabled('Alt currency travels as an item: Create it, trade the item, Reclaim it. Currencies you already hold as items (like Nightveil Scrip) trade straight from the search - no Create step.')
    local curNames, curSeen = {}, {}
    for _, n in ipairs({ 'Radiant crystals', 'Ebon crystals' }) do if not curSeen[n] then curSeen[n] = true; curNames[#curNames + 1] = n end end
    for _, n in ipairs(names) do if not n:match(' %(item%)$') and not curSeen[n] then curSeen[n] = true; curNames[#curNames + 1] = n end end
    table.sort(curNames)
    local CT = st.curTrade or { cur = 1, amount = 1, from = 1, to = 1, show = false }
    st.curTrade = CT
    local function curGet(label)
        if label == 'Radiant crystals' then return function(t) return (t.currency and t.currency.radiant) or 0 end end
        if label == 'Ebon crystals' then return function(t) return (t.currency and t.currency.ebon) or 0 end end
        return function(t) return ((t.currency and t.currency.alt) or {})[label] or 0 end
    end
    if #curNames == 0 then
        ImGui.TextDisabled('No alt currency on any scanned toon yet.')
    else
        if CT.cur > #curNames then CT.cur = 1 end
        ImGui.SetNextItemWidth(200)
        local nc = ImGui.Combo('Currency##cur_trade_cur', CT.cur, curNames, #curNames)
        if type(nc) == 'number' and curNames[nc] then CT.cur = nc end
        local label = curNames[CT.cur]
        local get = curGet(label)
        local holders = {}
        for _, t in ipairs(toons) do if get(t) > 0 then holders[#holders + 1] = t end end
        ImGui.SameLine()
        local av = ImGui.InputInt('How many##cur_trade_amt', CT.amount or 1)
        if type(av) == 'number' then CT.amount = math.max(1, math.floor(av)) end
        if #holders == 0 then
            ImGui.TextDisabled(esc('Nobody scanned has any ' .. label .. '.'))
        else
            local fromNames = {}
            for _, t in ipairs(holders) do fromNames[#fromNames + 1] = string.format('%s (%d)', t.name, get(t)) end
            if CT.from > #fromNames then CT.from = 1 end
            ImGui.SetNextItemWidth(200)
            local nf = ImGui.Combo('From##cur_trade_from', CT.from, fromNames, #fromNames)
            if type(nf) == 'number' then CT.from = nf end
            local from = holders[CT.from]
            local toNames = {}
            for _, t in ipairs(toons) do if t.name:lower() ~= from.name:lower() then toNames[#toNames + 1] = t.name end end
            if #toNames == 0 then
                ImGui.TextDisabled('No other toon to send it to.')
            else
                if CT.to > #toNames then CT.to = 1 end
                ImGui.SetNextItemWidth(150)
                local nt = ImGui.Combo('To##cur_trade_to', CT.to, toNames, #toNames)
                if type(nt) == 'number' then CT.to = nt end
                local to = toNames[CT.to]
                local amount = math.min(CT.amount or 1, get(from))
                ImGui.SameLine()
                if ImGui.Button('Show the steps##cur_trade_go') then CT.show = true end
                if CT.show then
                    ImGui.TextColored(0.52, 0.86, 0.62, 1, esc(string.format('%s sends %d %s to %s:', from.name, amount, label, to)))
                    ImGui.TextWrapped(esc('1. On ' .. from.name .. ': press i, open the Alt. Currency tab, highlight ' .. label .. ', press Create, choose ' .. amount .. ', press Accept. The item lands in the bags.'))
                    ImGui.TextWrapped(esc('2. Press Scan this toon (top of this tab), then find the item in the search and Trade it to ' .. to .. ' with the Trade button - the trade itself is automatic.'))
                    ImGui.TextWrapped(esc('3. On ' .. to .. ': press i, open the Alt. Currency tab, press Reclaim (or Reclaim All) to turn the item back into currency.'))
                    ImGui.TextDisabled('If Create stays greyed out for this one, it cannot be made into an item and cannot be sent this way.')
                    if ImGui.SmallButton('Hide##cur_trade_hide') then CT.show = false end
                end
            end
        end
    end
    -- your own currency names
    if type(cfg.inventory) ~= 'table' then cfg.inventory = {} end
    local I = cfg.inventory
    I.currencies = type(I.currencies) == 'table' and I.currencies or {}
    I.itemCurrencies = type(I.itemCurrencies) == 'table' and I.itemCurrencies or {}
    ImGui.TextDisabled('Missing one? Add its name exactly as the game shows it, then scan again.')
    ImGui.SetNextItemWidth(220)
    st.curName = ImGui.InputText('##inv_curname', st.curName or '') or st.curName
    ImGui.SameLine()
    if ImGui.SmallButton('Add as a currency##inv_curadd') and trim(st.curName) ~= '' then I.currencies[#I.currencies + 1] = trim(st.curName); st.curName = ''; core.markDirty(); core.save() end
    ImGui.SameLine()
    if ImGui.SmallButton('Add as an item that is a currency##inv_curitem') and trim(st.curName) ~= '' then I.itemCurrencies[#I.itemCurrencies + 1] = trim(st.curName); st.curName = ''; core.markDirty(); core.save() end
    if #I.currencies + #I.itemCurrencies > 0 then
        local all = {}
        for _, n in ipairs(I.currencies) do all[#all + 1] = n end
        for _, n in ipairs(I.itemCurrencies) do all[#all + 1] = n .. ' (item)' end
        ImGui.TextDisabled(esc('Yours: ' .. table.concat(all, ', ')))
    end
end

local function drawToon(core, t)
    local age = t.time and (' - scanned ' .. tostring(t.time)) or ''
    ImGui.TextColored(0.95, 0.85, 0.45, 1, esc(core.withIcon('FA_USER', t.name)))
    ImGui.SameLine()
    ImGui.TextDisabled(esc(string.format('%s %s%s', tostring(t.class or ''), t.level and ('level ' .. t.level) or '', age)))
    if type(t.inv) ~= 'table' then
        ImGui.TextColored(0.96, 0.78, 0.35, 1, 'This scan is from before EQmanager 1.7 and has no inventory - scan this toon again.')
        return
    end
    local c = t.inv.coin or {}
    local coins = string.format('%s plat', tostring(c.plat or 0))
    if (c.gold or 0) > 0 then coins = coins .. string.format(', %s gold', tostring(c.gold)) end
    if (c.silver or 0) > 0 then coins = coins .. string.format(', %s silver', tostring(c.silver)) end
    if (c.copper or 0) > 0 then coins = coins .. string.format(', %s copper', tostring(c.copper)) end
    ImGui.Text(esc(string.format('%s  %s on hand, %s plat in the bank      %s  %d free slots',
        core.icon('FA_DATABASE'), coins, tostring(c.bank or 0), core.icon('FA_SHOPPING_BAG'), tonumber(t.inv.free) or 0)))
    if ImGui.BeginTabBar('inv_views') then
        local views = {
            { 'FA_USER_CIRCLE', 'Worn', function() drawWorn(core, t) end },
            { 'FA_SHOPPING_BAG', 'Bags', function() drawBags(core, t, 'bags') end },
            { 'FA_UNIVERSITY', 'Bank', function()
                drawBags(core, t, 'bank')
                if #(t.inv.shared or {}) > 0 then
                    ImGui.TextColored(0.52, 0.86, 0.62, 1, 'Shared bank')
                    drawBags(core, t, 'shared')
                end
            end },
            { 'FA_LIST', 'Everything', function()
                local rows = {}
                for _, e in ipairs(t.all) do rows[#rows + 1] = e end
                table.sort(rows, function(a, b) return a.it.n:lower() < b.it.n:lower() end)
                drawList(core, rows, false)
            end },
        }
        for vi, v in ipairs(views) do
            if ImGui.BeginTabItem(core.withIcon(v[1], v[2]) .. '##inv_v' .. vi) then
                local ok, err = pcall(v[3])
                if not ok then ImGui.TextColored(0.96, 0.46, 0.46, 1, esc(tostring(err))) end
                ImGui.EndTabItem()
            end
        end
        ImGui.EndTabBar()
    end
end

local function draw(ctx)
    local core = ctx.core
    pcall(giveResult, core)
    pcall(drawGive, ctx)
    if ImGui.SmallButton(core.withIcon('FA_MONEY', st.showCurrency and 'Back to the toons' or 'Coin and currency, every toon') .. '##inv_curtoggle') then st.showCurrency = not st.showCurrency end
    if st.showCurrency then
        if st.msg ~= '' then ImGui.TextColored(0.52, 0.86, 0.62, 1, esc(st.msg)) end
        pcall(drawCurrency, ctx)
        return
    end
    -- search across every toon
    ImGui.SetNextItemWidth(260)
    st.find = ImGui.InputText(core.withIcon('FA_SEARCH', 'Find an item on every toon') .. '##inv_find', st.find) or st.find
    if trim(st.find) ~= '' then
        ImGui.SameLine()
        if ImGui.SmallButton(core.withIcon('FA_TIMES', 'Clear') .. '##inv_clear') then st.find = '' end
    end
    ImGui.SameLine()
    if ImGui.SmallButton(core.withIcon('FA_REFRESH', 'Scan this toon') .. '##inv_scanme') then
        core.runHere('/lua run EQmanager/scan')
        st.msg = 'Scanning this toon - it shows here in a few seconds.'
        st.nextLoad = os.time() + 3
    end
    ImGui.SameLine()
    if ImGui.SmallButton(core.withIcon('FA_USERS', 'Scan "Send to"') .. '##inv_scanall') then
        core.send('/lua run EQmanager/scan')
        st.msg = 'Scanning ' .. core.targetLabel() .. ' - each toon shows here when its scan is saved.'
        st.nextLoad = os.time() + 3
    end
    if st.msg ~= '' then ImGui.TextColored(0.52, 0.86, 0.62, 1, esc(st.msg)) end
    if #st.order == 0 then
        ImGui.TextWrapped('No scans yet. Press "Scan this toon", or "Scan Send to" for the whole crew; every toon\'s inventory shows here after.')
        return
    end
    if trim(st.find) ~= '' then
        drawSearch(core)
        return
    end
    -- the toons, as a row of buttons
    for i, t in ipairs(st.order) do
        if i > 1 and (i - 1) % 7 ~= 0 then ImGui.SameLine() end
        local on = st.sel == t.name:lower()
        if ctx.core.toonButton(t.name, t.class, 'inv_t' .. i, on) then st.sel = t.name:lower() end
        if ImGui.IsItemHovered() then ImGui.SetTooltip(esc(string.format('%s %s - %d items', tostring(t.class or ''), tostring(t.level or ''), #t.all))) end
    end
    ImGui.Separator()
    local t = st.sel and st.toons[st.sel]
    if t then drawToon(core, t) end
end

return {
    id = 'inventory',
    label = 'Inventory',
    group = 'Inventory',
    icon = 'FA_SHOPPING_BAG',
    order = 10,
    version = '1.18',
    draw = draw,
    tick = tick,
}
