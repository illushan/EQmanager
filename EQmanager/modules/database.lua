--[[
  Database - everything the crew can use, in one list: clicky items, discs,
  memorized spells, AAs and plain commands, with who owns each one.

  Where the entries come from:
    - The scan. "Scan what ... owns" makes each toon look through its own
      worn gear, bags, discs and memorized spells (EQmanager/scan.lua) and
      save what it found in <dump folder>\Scans. The list fills in by itself
      as the scans come back.
    - "Add an entry by hand", for anything the scan cannot see (AAs, or a
      command you want as a button).
    - The personal file's databaseSeed, the first time only.

  Use fires the entry:
    - on the toons that own it, when "Send to" is the whole crew or my group
      (for my group: only the owners who are in your group right now);
    - on the one toon picked in "Send to", when you picked one.
  Remove takes an entry you added off the list; Hide does the same for a
  scanned one. Neither ever touches an E3 settings file.
]]

local TYPE_IDS = { 'item', 'spell', 'aa', 'disc', 'cmd' }
local TYPE_LABELS = { 'Item', 'Spell', 'AA', 'Disc', 'Command' }
local mq = require('mq')
local FILTER_IDS = { 'all', 'item', 'spell', 'aa', 'disc', 'cmd' }
local FILTER_LABELS = { 'All kinds', 'Items', 'Spells', 'AAs', 'Discs', 'Commands' }
local SCAN_PREFIX = 'EQmanager_scan_'
local MAX_ROWS = 150      -- rows drawn at once; search or filter to see the rest

local ui = {
    search = '', filter = 1, showHidden = false, msg = '',
    newName = '', newType = 1, newWhat = '', newCooldown = '', newToons = '', newCommand = '', err = '',
}
local scan = { sig = nil, nextCheck = 0, toons = {}, count = 0 }

local function trim(s) return (tostring(s or ''):gsub('^%s+', ''):gsub('%s+$', '')) end
local function esc(s) return (tostring(s or ''):gsub('%%', '%%%%')) end

-- Text from whatever an entry holds: a list of names becomes "A, B", 0 becomes blank.
local function asText(v)
    if v == nil then return '' end
    if type(v) == 'table' then
        local parts = {}
        for _, x in ipairs(v) do
            local t = trim(x)
            if t ~= '' then parts[#parts + 1] = t end
        end
        return table.concat(parts, ', ')
    end
    if type(v) == 'number' then
        if v == 0 then return '' end
        return tostring(v)
    end
    return trim(v)
end

local function splitNames(v)
    local out = {}
    for n in asText(v):gmatch('[^,%s]+') do out[#out + 1] = n end
    return out
end

local function typeLabel(id)
    for i, v in ipairs(TYPE_IDS) do
        if v == id then return TYPE_LABELS[i] end
    end
    return 'Item'
end

local function typeRank(id)
    for i, v in ipairs(TYPE_IDS) do
        if v == id then return i end
    end
    return 9
end

local function keyOf(e) return tostring(e.type or 'item') .. '|' .. asText(e.name):lower() end

local function entries(cfg)
    if type(cfg.database) ~= 'table' then cfg.database = {} end
    return cfg.database
end

local function hiddenSet(cfg)
    if type(cfg.dbHidden) ~= 'table' then cfg.dbHidden = {} end
    return cfg.dbHidden
end

local function commandFor(core, e)
    local custom = asText(e.command)
    if custom ~= '' then return custom end
    local name = asText(e.name)
    if name == '' then return '' end
    local kind = e.type or 'item'
    if kind == 'aa' then
        if name:match('^%d+$') then return string.format(core.kindCmd.aaNumber, name) end
        return string.format(core.kindCmd.aa, name)
    end
    local fmt = core.kindCmd[kind]
    if fmt then return string.format(fmt, name) end
    return name
end

local function inList(list, name)
    name = tostring(name):lower()
    for _, n in ipairs(list) do
        if tostring(n):lower() == name then return true end
    end
    return false
end

local function fire(cfg, core, e)
    local cmd = commandFor(core, e)
    if cmd == '' then
        ui.msg = 'That entry has nothing to fire.'
        return
    end
    local owners = splitNames(e.toons)
    if #owners > 0 and (cfg.target == 'all' or cfg.target == 'group') then
        local targets = owners
        if cfg.target == 'group' then
            local inGroup = core.groupNames()
            targets = {}
            for _, n in ipairs(owners) do
                if inList(inGroup, n) then targets[#targets + 1] = n end
            end
        end
        if #targets == 0 then
            ui.msg = 'Nobody in your group right now owns ' .. asText(e.name) .. '.'
            return
        end
        for _, n in ipairs(targets) do core.sendTo(n, cmd) end
        ui.msg = 'Fired ' .. asText(e.name) .. ' on ' .. table.concat(targets, ', ') .. '.'
    else
        core.send(cmd)
        ui.msg = 'Fired ' .. asText(e.name) .. ' on ' .. core.targetLabel() .. '.'
    end
    core.log(ui.msg)
end

---------------------------------------------------------------------------
-- Scans: each toon writes <dump folder>\Scans\<Name>.lua (scan.lua); this
-- rebuilds the scanned part of the list whenever those files change.
-- Scans saved by version 1.1 (config\EQmanager_scan_<Name>.lua) still count
-- for any toon without a newer one.
---------------------------------------------------------------------------
local function scanFiles(core)
    local list, have = {}, {}
    local folder = core.dumpDir() .. '/Scans'
    for _, f in ipairs(core.listDir(folder)) do
        local who = f:match('^(.+)%.lua$')
        if who then
            list[#list + 1] = { who = who, path = folder .. '/' .. f }
            have[who:lower()] = true
        end
    end
    for _, f in ipairs(core.listDir(core.configDir)) do
        local who = f:match('^' .. SCAN_PREFIX .. '(.+)%.lua$')
        if who and not have[who:lower()] then list[#list + 1] = { who = who, path = core.configDir .. '/' .. f } end
    end
    table.sort(list, function(a, b) return a.who:lower() < b.who:lower() end)
    return list
end

local function rebuild(cfg, core, files)
    local list = entries(cfg)
    for i = #list, 1, -1 do
        if type(list[i]) == 'table' and list[i].from == 'scan' then table.remove(list, i) end
    end
    local merged, order, toons = {}, {}, {}
    local function add(kind, name, what, who, icon)
        name = asText(name)
        if name == '' then return end
        local k = kind .. '|' .. name:lower()
        local e = merged[k]
        if not e then
            e = { name = name, type = kind, what = asText(what), owners = {}, from = 'scan' }
            merged[k] = e
            order[#order + 1] = k
        end
        if (tonumber(icon) or 0) > 0 and not e.icon then e.icon = tonumber(icon) end
        if not inList(e.owners, who) then e.owners[#e.owners + 1] = who end
    end
    for _, f in ipairs(files) do
        local fn = loadfile(f.path)
        local ok, data = false, nil
        if fn then ok, data = pcall(fn) end
        if ok and type(data) == 'table' then
            local who = asText(data.name)
            if who == '' then who = f.who end
            toons[#toons + 1] = { name = who, time = asText(data.time) }
            local icons = type(data.icons) == 'table' and data.icons or {}
            local function ic(kind, n) return icons[kind .. '|' .. asText(n):lower()] end
            for _, it in ipairs(data.items or {}) do
                if type(it) == 'table' then add('item', it.name, it.effect, who, it.icon or ic('item', it.name)) end
            end
            for _, d in ipairs(data.discs or {}) do add('disc', d, '', who, ic('disc', d)) end
            for _, g in ipairs(data.gems or {}) do
                if type(g) == 'table' then add('spell', g.name, 'memorized', who, ic('spell', g.name)) end
            end
        end
    end
    local fresh = {}
    for _, k in ipairs(order) do fresh[#fresh + 1] = merged[k] end
    table.sort(fresh, function(a, b)
        local ra, rb = typeRank(a.type), typeRank(b.type)
        if ra ~= rb then return ra < rb end
        return a.name:lower() < b.name:lower()
    end)
    for _, e in ipairs(fresh) do
        e.toons = table.concat(e.owners, ', ')
        e.owners = nil
        list[#list + 1] = e
    end
    scan.toons = toons
    scan.count = #fresh
    core.markDirty()
end

local function tick(ctx)
    local cfg, core = ctx.cfg, ctx.core
    local now = os.time()
    if now < scan.nextCheck then return end
    scan.nextCheck = now + 3
    local files = scanFiles(core)
    local parts = {}
    for _, f in ipairs(files) do
        parts[#parts + 1] = f.who .. '@' .. tostring(core.modTime(f.path) or '?')
    end
    local sig = core.dumpDir() .. '|' .. table.concat(parts, ';')
    if sig ~= scan.sig then
        scan.sig = sig
        rebuild(cfg, core, files)
    end
end

---------------------------------------------------------------------------
-- Drawing
---------------------------------------------------------------------------
local function drawAddForm(cfg, core, list)
    ImGui.SetNextItemWidth(230)
    ui.newName = ImGui.InputText('Name##dbnewname', ui.newName) or ''
    ImGui.SameLine()
    ImGui.SetNextItemWidth(110)
    local tidx = ImGui.Combo('Kind##dbnewtype', ui.newType, TYPE_LABELS, #TYPE_LABELS)
    if type(tidx) == 'number' and TYPE_IDS[tidx] then ui.newType = tidx end
    ImGui.SetNextItemWidth(230)
    ui.newWhat = ImGui.InputText('What it does##dbnewwhat', ui.newWhat) or ''
    ImGui.SameLine()
    ImGui.SetNextItemWidth(110)
    ui.newCooldown = ImGui.InputText('Cooldown##dbnewcd', ui.newCooldown) or ''
    ImGui.SetNextItemWidth(230)
    ui.newToons = ImGui.InputText('Who owns it##dbnewtoons', ui.newToons) or ''
    ImGui.SameLine()
    ImGui.TextDisabled('(names, or blank)')
    ImGui.SetNextItemWidth(350)
    ui.newCommand = ImGui.InputText('Command (optional)##dbnewcmd', ui.newCommand) or ''
    if ui.err ~= '' then ImGui.TextColored(0.96, 0.46, 0.46, 1, esc(ui.err)) end
    if ImGui.Button('Add entry', 120, 0) then
        if trim(ui.newName) == '' then
            ui.err = 'Give it a name first - for an item, spell, AA or disc that is what gets fired.'
        else
            list[#list + 1] = {
                name = trim(ui.newName),
                type = TYPE_IDS[ui.newType] or 'item',
                what = trim(ui.newWhat),
                cooldown = trim(ui.newCooldown),
                toons = trim(ui.newToons),
                command = trim(ui.newCommand),
            }
            core.markDirty()
            core.log('Added ' .. trim(ui.newName) .. ' to the Database.')
            ui.newName, ui.newWhat, ui.newCooldown, ui.newToons, ui.newCommand = '', '', '', '', ''
            ui.err = ''
        end
    end
    ImGui.SameLine()
    ImGui.TextDisabled('AAs: the name exactly as your AA window shows it.')
end

---------------------------------------------------------------------------
-- Icons (the game's own: items from A_DragItem, spells, discs and AAs from A_SpellIcons),
-- hotkey lines, and Use bars: rows of icons you click, that pop out as their own windows.
---------------------------------------------------------------------------
local tex = nil
local function textures()
    if tex == nil then
        tex = false
        local ok1, items = pcall(function() return mq.FindTextureAnimation('A_DragItem') end)
        local ok2, spells = pcall(function() return mq.FindTextureAnimation('A_SpellIcons') end)
        if (ok1 and items) or (ok2 and spells) then tex = { items = (ok1 and items) or nil, spells = (ok2 and spells) or nil } end
    end
    return tex or nil
end
local liveIcon = {}
local function iconOf(e)
    local kind = (e.type == 'item') and 'item' or 'spell'
    if (tonumber(e.icon) or 0) > 0 then return tonumber(e.icon), kind end
    local key = keyOf(e)
    if liveIcon[key] == nil then
        local n, v = asText(e.name), 0
        local ok, r = pcall(function()
            if e.type == 'item' then return mq.TLO.FindItem('=' .. n).Icon() end
            if e.type == 'aa' then return mq.TLO.Me.AltAbility(n).Spell.SpellIcon() end
            if e.type == 'spell' or e.type == 'disc' then return mq.TLO.Spell(n).SpellIcon() end
            return 0
        end)
        if ok then v = tonumber(r) or 0 end
        liveIcon[key] = v
    end
    return liveIcon[key], kind
end
local function drawIcon(e, size)
    local T = textures()
    if not T then return false end
    local id, kind = iconOf(e)
    if (id or 0) <= 0 then return false end
    local anim = (kind == 'item') and T.items or T.spells
    if not anim then return false end
    return pcall(function()
        anim:SetTextureCell(kind == 'item' and (id - 500) or id)
        ImGui.DrawTextureAnimation(anim, size, size)
    end)
end

-- the lines a hotkey (EQ social) or ButtonMaster button needs to fire it like "Use" does
local function useLines(cfg, core, e)
    local cmd = commandFor(core, e)
    if cmd == '' then return {} end
    local owners = splitNames(e.toons)
    local me = core.me():lower()
    if #owners == 0 or (#owners == 1 and owners[1]:lower() == me) then return { cmd } end
    if #owners <= 5 then
        local lines = {}
        for _, n in ipairs(owners) do
            if n:lower() == me then lines[#lines + 1] = cmd
            else lines[#lines + 1] = string.format(core.networks[core.network()].one, n, cmd) end
        end
        return lines
    end
    return { core.crewText(cmd) }   -- more owners than a social has lines: every toon (the ones without it just say so)
end

local function bars(cfg)
    if type(cfg.useBars) ~= 'table' then cfg.useBars = {} end
    if #cfg.useBars == 0 then cfg.useBars[1] = { name = 'Use bar 1', size = 40, cols = 6, items = {} } end
    return cfg.useBars
end
local function findEntry(cfg, item)
    for _, e in ipairs(entries(cfg)) do
        if type(e) == 'table' and keyOf(e) == item.key then return e end
    end
    return item
end
local function iconButton(cfg, core, e, size, id)
    pcall(ImGui.BeginGroup)
    local okPos, x, y = pcall(ImGui.GetCursorPos)
    local clicked
    if okPos and type(x) == 'number' and drawIcon(e, size) then
        pcall(ImGui.SetCursorPos, x, y)
        clicked = ImGui.InvisibleButton('##ub' .. id, size, size)
    else
        local short = asText(e.name):gsub('[^%w ]', ''):sub(1, 6)
        clicked = ImGui.Button(esc(short) .. '##ub' .. id, size, size)
    end
    local hovered = ImGui.IsItemHovered()
    pcall(ImGui.EndGroup)
    if hovered then
        local tip = asText(e.name) .. '  [' .. typeLabel(e.type) .. ']'
        if asText(e.what) ~= '' then tip = tip .. '\n' .. asText(e.what) end
        if asText(e.toons) ~= '' then tip = tip .. '\nOwned by: ' .. asText(e.toons) end
        ImGui.SetTooltip(esc(tip .. '\nClick: ' .. commandFor(core, e)))
    end
    return clicked
end
local function drawBar(cfg, core, bar, bi)
    local size = tonumber(bar.size) or 40
    local cols = math.max(1, math.floor(tonumber(bar.cols) or 6))
    if #bar.items == 0 then
        ImGui.TextDisabled('Empty - press "Bar" beside anything in the list to add it here.')
        return
    end
    for ii, item in ipairs(bar.items) do
        if (ii - 1) % cols ~= 0 then ImGui.SameLine() end
        local e = findEntry(cfg, item)
        if iconButton(cfg, core, e, size, bi .. '_' .. ii) then fire(cfg, core, e) end
    end
end
local SIZES = { 28, 36, 44, 56 }
local SIZE_LABELS = { 'Small icons', 'Medium icons', 'Large icons', 'Huge icons' }
local function drawBarsEditor(cfg, core)
    local B = bars(cfg)
    for bi, bar in ipairs(B) do
        ImGui.PushID('bar' .. bi)
        ImGui.SetNextItemWidth(150)
        local nn = ImGui.InputText('##barname', bar.name or ('Use bar ' .. bi))
        if type(nn) == 'string' and nn ~= bar.name then bar.name = nn; core.markDirty() end
        ImGui.SameLine()
        local si = 2
        for i, v in ipairs(SIZES) do if v == tonumber(bar.size) then si = i end end
        ImGui.SetNextItemWidth(120)
        local ns = ImGui.Combo('##barsize', si, SIZE_LABELS, #SIZE_LABELS)
        if type(ns) == 'number' and SIZES[ns] and SIZES[ns] ~= bar.size then bar.size = SIZES[ns]; core.markDirty() end
        ImGui.SameLine()
        if ImGui.SmallButton('-##barcolsdown') then bar.cols = math.max(1, (tonumber(bar.cols) or 6) - 1); core.markDirty() end
        ImGui.SameLine()
        ImGui.Text(string.format('%d across', tonumber(bar.cols) or 6))
        ImGui.SameLine()
        if ImGui.SmallButton('+##barcolsup') then bar.cols = math.min(16, (tonumber(bar.cols) or 6) + 1); core.markDirty() end
        ImGui.SameLine()
        core.popoutButton('database', 'bar' .. bi, bar.name or ('Use bar ' .. bi))
        if #B > 1 then
            ImGui.SameLine()
            if ImGui.SmallButton('Remove this bar') then table.remove(B, bi); core.markDirty(); ImGui.PopID(); return end
        end
        drawBar(cfg, core, bar, bi)
        if #bar.items > 0 then
            local moveFrom, moveTo, dropAt = nil, nil, nil
            for ii, item in ipairs(bar.items) do
                ImGui.PushID('bi' .. ii)
                if ImGui.SmallButton('<') and ii > 1 then moveFrom, moveTo = ii, ii - 1 end
                ImGui.SameLine()
                if ImGui.SmallButton('>') and ii < #bar.items then moveFrom, moveTo = ii, ii + 1 end
                ImGui.SameLine()
                if ImGui.SmallButton('x') then dropAt = ii end
                ImGui.SameLine()
                ImGui.TextDisabled(esc(asText(item.name)))
                ImGui.PopID()
            end
            if moveFrom then bar.items[moveFrom], bar.items[moveTo] = bar.items[moveTo], bar.items[moveFrom]; core.markDirty() end
            if dropAt then table.remove(bar.items, dropAt); core.markDirty() end
        end
        ImGui.PopID()
        ImGui.Separator()
    end
    if ImGui.SmallButton(core.withIcon('FA_PLUS', 'New bar') .. '##db_newbar') then
        B[#B + 1] = { name = 'Use bar ' .. (#B + 1), size = tonumber(cfg.ui and cfg.ui.barSize) or 40, cols = 6, items = {} }
        core.markDirty()
    end
end

local function drawPopout(ctx, part)
    local cfg, core = ctx.cfg, ctx.core
    local bi = tonumber(tostring(part):match('^bar(%d+)$'))
    local bar = bi and bars(cfg)[bi]
    if not bar then ImGui.TextDisabled('That bar is gone.'); return end
    drawBar(cfg, core, bar, bi)
end

local function draw(ctx)
    local cfg, core = ctx.cfg, ctx.core
    local list = entries(cfg)
    local hid = hiddenSet(cfg)

    ImGui.TextWrapped('Everything the crew can use. Use fires it on the toons that own it - or on the one toon picked in "Send to".')
    if ImGui.Button('Scan what ' .. core.targetLabel() .. ' owns##dbscan') then
        core.send('/lua run ' .. core.folder .. '/scan')
        ui.msg = 'Asked ' .. core.targetLabel() .. ' to scan. The list fills in by itself as the scans come back.'
        core.log(ui.msg)
        scan.nextCheck = 0
    end
    if ImGui.IsItemHovered() then
        ImGui.SetTooltip(esc('Each toon looks through its own worn gear, bags, discs and memorized spells and saves what it can use. Nothing in the game changes.'))
    end
    ImGui.SameLine()
    if ImGui.SmallButton('Load scans now') then
        scan.sig = nil
        scan.nextCheck = 0
    end
    if #scan.toons > 0 then
        local names = {}
        for _, t in ipairs(scan.toons) do names[#names + 1] = t.name end
        ImGui.TextDisabled(esc(string.format('Scans in from %d toons: %s', #scan.toons, table.concat(names, ', '))))
    else
        ImGui.TextDisabled('No scans yet - press the scan button above.')
    end
    if ui.msg ~= '' then ImGui.TextColored(0.52, 0.86, 0.62, 1, esc(ui.msg)) end
    ImGui.Separator()

    if ImGui.CollapsingHeader('Add an entry by hand') then
        drawAddForm(cfg, core, list)
        ImGui.Separator()
    end

    local B = bars(cfg)
    local anyItems = false
    for _, b in ipairs(B) do if #b.items > 0 then anyItems = true end end
    local openFlag = anyItems and ((ImGuiTreeNodeFlags and ImGuiTreeNodeFlags.DefaultOpen) or 0) or 0
    if ImGui.CollapsingHeader(core.withIcon('FA_TH', 'Use bars - click an icon to fire it; pop a bar out to keep it on screen') .. '###db_bars', openFlag) then
        local okB, errB = pcall(drawBarsEditor, cfg, core)
        if not okB then ImGui.TextColored(0.96, 0.46, 0.46, 1, esc(tostring(errB))) end
    end
    ui.bar = math.min(ui.bar or 1, #B)
    local barNames = {}
    for i, b in ipairs(B) do barNames[i] = tostring(b.name or ('Use bar ' .. i)) end

    ImGui.SetNextItemWidth(230)
    ui.search = ImGui.InputText('Search##dbsearch', ui.search) or ''
    ImGui.SameLine()
    ImGui.SetNextItemWidth(120)
    local fidx = ImGui.Combo('##dbfilter', ui.filter, FILTER_LABELS, #FILTER_LABELS)
    if type(fidx) == 'number' and FILTER_IDS[fidx] then ui.filter = fidx end
    ImGui.SameLine()
    ImGui.SetNextItemWidth(130)
    local bidx = ImGui.Combo('"Bar" adds to##dbbarpick', ui.bar, barNames, #barNames)
    if type(bidx) == 'number' and barNames[bidx] then ui.bar = bidx end
    local nHidden = 0
    for _ in pairs(hid) do nHidden = nHidden + 1 end
    if nHidden > 0 then
        ImGui.SameLine()
        local v = ImGui.Checkbox(string.format('Show hidden (%d)##dbshowhidden', nHidden), ui.showHidden)
        if type(v) == 'boolean' then ui.showHidden = v end
    end

    local needle = trim(ui.search):lower()
    local filterId = FILTER_IDS[ui.filter] or 'all'
    local shown, matched = 0, 0
    local removeAt = nil

    if #list == 0 then
        ImGui.TextDisabled('The list is empty. Scan your toons, or add an entry by hand.')
    end

    for i, e in ipairs(list) do
        if type(e) == 'table' and asText(e.name) ~= '' then
            local key = keyOf(e)
            local isHidden = hid[key] == true
            local okFilter = (filterId == 'all') or (e.type == filterId)
            local hay = (asText(e.name) .. ' ' .. asText(e.what) .. ' ' .. asText(e.toons)):lower()
            local okSearch = (needle == '') or (hay:find(needle, 1, true) ~= nil)
            if okFilter and okSearch and (ui.showHidden or not isHidden) then
                matched = matched + 1
                if shown < MAX_ROWS then
                    shown = shown + 1
                    ImGui.PushID('db_' .. i)
                    local ok, err = pcall(function()
                        if ImGui.SmallButton('Use') then fire(cfg, core, e) end
                        if ImGui.IsItemHovered() then ImGui.SetTooltip(esc('Fires: ' .. commandFor(core, e))) end
                        ImGui.SameLine()
                        if ImGui.SmallButton(core.withIcon('FA_PLUS_SQUARE', 'Bar')) then
                            local bar = B[ui.bar] or B[1]
                            bar.items[#bar.items + 1] = { key = key, name = asText(e.name), type = e.type, what = asText(e.what), toons = e.toons, icon = e.icon, command = e.command }
                            core.markDirty()
                            ui.msg = 'Added ' .. asText(e.name) .. ' to ' .. tostring(bar.name) .. '.'
                        end
                        if ImGui.IsItemHovered() then ImGui.SetTooltip(esc('Add it to ' .. tostring((B[ui.bar] or B[1]).name) .. ' (Use bars, above).')) end
                        ImGui.SameLine()
                        if ImGui.SmallButton(core.withIcon('FA_KEYBOARD_O', 'Hotkey')) then
                            core.shared.socialDraft = { name = asText(e.name):sub(1, 12), lines = useLines(cfg, core, e) }
                            ui.msg = 'Put into the social you have open in Hotkeys > Socials - check it there and save it, then drag it to a hotbar.'
                        end
                        if ImGui.IsItemHovered() then ImGui.SetTooltip(esc('An EQ hotkey that fires it like Use:\n' .. table.concat(useLines(cfg, core, e), '\n'))) end
                        ImGui.SameLine()
                        if ImGui.SmallButton(core.withIcon('FA_TH_LARGE', 'BM')) then
                            core.shared.bmAdd = { label = asText(e.name), cmd = table.concat(useLines(cfg, core, e), '\n') }
                            ui.msg = 'Sent to Hotkeys > ButtonMaster - pick its set there and press "Add this button".'
                        end
                        if ImGui.IsItemHovered() then ImGui.SetTooltip('Make it a ButtonMaster button.') end
                        ImGui.SameLine()
                        if core.lookOpt('rowIcons') ~= false and drawIcon(e, 20) then ImGui.SameLine() end
                        local line = asText(e.name) .. '  [' .. typeLabel(e.type) .. ']'
                        local what = asText(e.what)
                        if what ~= '' then line = line .. '  ' .. what end
                        local cd = asText(e.cooldown)
                        if cd ~= '' then line = line .. '  (cooldown ' .. cd .. ')' end
                        local owners = splitNames(e.toons)
                        if #owners == 1 then
                            line = line .. '  - ' .. owners[1]
                        elseif #owners > 1 then
                            line = line .. string.format('  - %d toons', #owners)
                        end
                        if isHidden then line = line .. '  (hidden)' end
                        local KC = { item = { 0.95, 0.82, 0.45 }, spell = { 0.55, 0.75, 1.0 }, disc = { 1.0, 0.58, 0.48 }, aa = { 0.78, 0.62, 1.0 }, cmd = { 0.65, 0.88, 0.70 } }
                        if core.lookOpt('rowColors') then
                            local c = KC[e.type] or { 0.92, 0.93, 0.96 }
                            ImGui.TextColored(c[1], c[2], c[3], isHidden and 0.55 or 1, esc(line))
                        else
                            ImGui.Text(esc(line))
                        end
                        if #owners > 1 and ImGui.IsItemHovered() then
                            ImGui.SetTooltip(esc('Owned by: ' .. table.concat(owners, ', ')))
                        end
                        ImGui.SameLine()
                        if e.from == 'scan' then
                            if isHidden then
                                if ImGui.SmallButton('Unhide') then hid[key] = nil; core.markDirty() end
                            else
                                if ImGui.SmallButton('Hide') then hid[key] = true; core.markDirty() end
                            end
                        else
                            if ImGui.SmallButton('Remove') then removeAt = i end
                        end
                    end)
                    if not ok then ImGui.TextColored(0.96, 0.46, 0.46, 1, esc(tostring(err))) end
                    ImGui.PopID()
                end
            end
        end
    end

    if removeAt and list[removeAt] then
        local gone = asText(list[removeAt].name)
        table.remove(list, removeAt)
        core.markDirty()
        core.log('Removed ' .. gone .. ' from the Database.')
    end
    if matched > shown then
        ImGui.TextDisabled(esc(string.format('Showing %d of %d - search or pick a kind to narrow it.', shown, matched)))
    elseif #list > 0 and matched == 0 then
        ImGui.TextDisabled('Nothing matches that search or kind.')
    end
end

return {
    id = 'database',
    label = 'Database',
    group = 'Play',
    order = 40,
    version = '1.9',
    draw = draw,
    tick = tick,
    drawPopout = drawPopout,
}
