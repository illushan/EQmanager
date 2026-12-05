--[[
  Look & feel - how EQmanager looks, all in one place.
    - Three looks: Clean (the 1.8 look), Bold (the 1.9 look) and Compact.
      Pick one, try them in turn (the banner's Look button does the same), and
      say which you like - it is easy to keep improving the one you choose.
    - Then change any part of it by hand: colour, opacity, rounding, spacing,
      the banner, icons on tabs, icons and colours in lists, folded
      explanations, the first tab, the Use bar icon size. "Back to the look's
      own settings" undoes your changes.
    - "Put every window back on screen" (also /eqmanager reset) brings back a
      window that started off screen.
]]

local st = {}     -- the EQ art picker's search and choices
local function esc(s) return (tostring(s or ''):gsub('%%', '%%%%')) end

local function custom(cfg)
    if type(cfg.ui.custom) ~= 'table' then cfg.ui.custom = {} end
    return cfg.ui.custom
end

local function setC(core, cfg, name, value)
    custom(cfg)[name] = value
    core.markDirty()
end

local function drawLooks(cfg, core)
    local cur = core.currentLook()
    ImGui.TextColored(0.52, 0.86, 0.62, 1, esc(core.withIcon('FA_PAINT_BRUSH', 'Pick a look')))
    for i, L in ipairs(core.looks) do
        ImGui.PushID('look' .. i)
        local on = L.id == cur.id
        local pushed = 0
        if on and ImGuiCol and pcall(ImGui.PushStyleColor, ImGuiCol.Button, 0.85, 0.62, 0.20, 0.95) then pushed = 1 end
        if ImGui.Button((on and '> ' or '') .. L.label .. '##lk', 150, 34) then cfg.ui.look = L.id; core.markDirty() end
        if pushed > 0 then pcall(ImGui.PopStyleColor, pushed) end
        ImGui.SameLine()
        ImGui.TextWrapped(esc(L.what))
        ImGui.PopID()
    end
    ImGui.TextDisabled('Try each for a while and tell Claude which one you like - that one gets the next improvements.')
end

local function onOff(core, cfg, label, name, help)
    local v = core.lookOpt(name)
    local nv = ImGui.Checkbox(label .. '##lo_' .. name, v ~= false)
    if type(nv) == 'boolean' and nv ~= (v ~= false) then setC(core, cfg, name, nv) end
    if help and ImGui.IsItemHovered() then ImGui.SetTooltip(esc(help)) end
end

local function draw(ctx)
    local cfg, core = ctx.cfg, ctx.core
    drawLooks(cfg, core)
    ImGui.Separator()
    ImGui.TextColored(0.52, 0.86, 0.62, 1, esc(core.withIcon('FA_SLIDERS', 'Change any part of it')))

    -- colour (or your own)
    local names = {}
    for n in pairs(core.themes) do names[#names + 1] = n end
    table.sort(names)
    names[#names + 1] = 'Your own'
    local ti = 1
    for i, n in ipairs(names) do if n == cfg.ui.theme then ti = i end end
    ImGui.SetNextItemWidth(140)
    local nt = ImGui.Combo('Colour##lo_theme', ti, names, #names)
    if type(nt) == 'number' and names[nt] and nt ~= ti then cfg.ui.theme = names[nt]; core.markDirty() end
    if cfg.ui.theme == 'Your own' then
        ImGui.SameLine()
        local c = cfg.ui.customRGB or { 0.95, 0.55, 0.20 }
        local okC, nc = pcall(ImGui.ColorEdit3, '##lo_custom', { c[1], c[2], c[3] })
        if okC and type(nc) == 'table' and tonumber(nc[1]) and (nc[1] ~= c[1] or nc[2] ~= c[2] or nc[3] ~= c[3]) then
            cfg.ui.customRGB = { nc[1], nc[2], nc[3] }; core.markDirty()
        end
    end
    ImGui.SameLine()
    ImGui.Text(esc(string.format('   Text size %d%%', math.floor((cfg.ui.scale or 1) * 100 + 0.5))))
    ImGui.SameLine()
    if ImGui.SmallButton(' - ##lo_tsdown') then cfg.ui.scale = math.max(0.7, (cfg.ui.scale or 1) - 0.1); core.markDirty() end
    ImGui.SameLine()
    if ImGui.SmallButton(' + ##lo_tsup') then cfg.ui.scale = math.min(1.8, (cfg.ui.scale or 1) + 0.1); core.markDirty() end

    -- opacity and rounding
    ImGui.SetNextItemWidth(200)
    local op = ImGui.SliderFloat('See-through (window opacity)##lo_op', tonumber(cfg.ui.opacity) or 0.98, 0.55, 1.0, '%.2f')
    if type(op) == 'number' and math.abs(op - (tonumber(cfg.ui.opacity) or 0.98)) > 0.001 then cfg.ui.opacity = op; core.markDirty() end
    ImGui.SetNextItemWidth(200)
    local ro = ImGui.SliderInt('Rounded corners##lo_round', math.floor(tonumber(core.lookOpt('rounding')) or 6), 0, 14)
    if type(ro) == 'number' and ro ~= math.floor(tonumber(core.lookOpt('rounding')) or 6) then
        setC(core, cfg, 'rounding', ro)
        setC(core, cfg, 'winRounding', math.min(16, ro + 4))
    end

    -- spacing
    local spacings = { 'Tight', 'Normal', 'Roomy' }
    local SP = {
        { padding = { 6, 3 }, spacing = { 6, 4 }, winPadding = { 8, 6 } },
        { padding = { 9, 5 }, spacing = { 8, 7 }, winPadding = { 12, 10 } },
        { padding = { 11, 7 }, spacing = { 10, 9 }, winPadding = { 16, 14 } },
    }
    local p = core.lookOpt('padding') or { 9, 5 }
    local si = (p[1] <= 6 and 1) or (p[1] >= 11 and 3) or 2
    ImGui.SetNextItemWidth(140)
    local ns = ImGui.Combo('Spacing##lo_sp', si, spacings, 3)
    if type(ns) == 'number' and SP[ns] and ns ~= si then
        for k, v in pairs(SP[ns]) do setC(core, cfg, k, v) end
    end

    -- banner
    local banners, bids = { 'Big', 'Full (1.8)', 'One line', 'Off' }, { 'big', 'full', 'line', 'off' }
    local bi = 2
    for i, b in ipairs(bids) do if b == core.lookOpt('banner') then bi = i end end
    ImGui.SameLine()
    ImGui.SetNextItemWidth(130)
    local nb = ImGui.Combo('Banner##lo_banner', bi, banners, 4)
    if type(nb) == 'number' and bids[nb] and nb ~= bi then setC(core, cfg, 'banner', bids[nb]) end

    -- background
    local bgs = core.backgrounds or {}
    local bnames, bi2 = {}, 1
    for i, b in ipairs(bgs) do bnames[i] = b.label; if b.id == (cfg.ui.background or 'look') then bi2 = i end end
    if #bnames > 0 then
        ImGui.SetNextItemWidth(150)
        local nbg = ImGui.Combo('Background##lo_bg', bi2, bnames, #bnames)
        if type(nbg) == 'number' and bgs[nbg] and nbg ~= bi2 then cfg.ui.background = bgs[nbg].id; core.markDirty() end
    end
    -- headings
    local heads, hids = { 'Each part\'s colour', 'The main colour', 'Green', 'Gold', 'White' }, { 'group', 'accent', 'green', 'gold', 'white' }
    local hi = 1
    for i, h in ipairs(hids) do if h == (cfg.ui.heading or core.lookOpt('heading') or 'green') then hi = i end end
    ImGui.SameLine()
    ImGui.SetNextItemWidth(160)
    local nh = ImGui.Combo('Headings##lo_head', hi, heads, #heads)
    if type(nh) == 'number' and hids[nh] and nh ~= hi then cfg.ui.heading = hids[nh]; core.markDirty() end
    if ImGui.IsItemHovered() then ImGui.SetTooltip('The colour of the section titles in every tab.') end
    -- border glow and bar thickness
    local glows, gvals = { 'No glow', 'Thin glow', 'Thick glow' }, { 0, 1, 2 }
    local gi = 1
    local gnow = tonumber(cfg.ui.glow ~= nil and cfg.ui.glow or core.lookOpt('glow')) or 0
    for i, v in ipairs(gvals) do if v == gnow then gi = i end end
    ImGui.SetNextItemWidth(130)
    local ng = ImGui.Combo('Window border##lo_glow', gi, glows, #glows)
    if type(ng) == 'number' and gvals[ng] and ng ~= gi then cfg.ui.glow = gvals[ng]; core.markDirty() end
    if ImGui.IsItemHovered() then ImGui.SetTooltip('A border around the window in the main colour.') end
    local bars, bvals = { 'Thin', 'Normal', 'Thick' }, { 0.8, 1.0, 1.35 }
    local bsi = 2
    local bnow = tonumber(cfg.ui.barScale or core.lookOpt('barScale')) or 1
    for i, v in ipairs(bvals) do if math.abs(v - bnow) < 0.2 then bsi = i end end
    ImGui.SameLine()
    ImGui.SetNextItemWidth(110)
    local nbs2 = ImGui.Combo('Bars##lo_bars', bsi, bars, #bars)
    if type(nbs2) == 'number' and bvals[nbs2] and nbs2 ~= bsi then cfg.ui.barScale = bvals[nbs2]; core.markDirty() end
    -- EverQuest's own art: the banner's emblem and twinkle, each part's emblem, a window background
    if ImGui.CollapsingHeader(core.withIcon('FA_PICTURE_O', 'EQ art (EverQuest\'s spell pictures, and your own)') .. '###lk_art') then
        local A = core.art
        if not A then ImGui.TextDisabled('lib/art.lua is missing.')
        else
            local on = ImGui.Checkbox('Use EQ art##lk_arton', cfg.ui.art ~= false)
            if type(on) == 'boolean' and on ~= (cfg.ui.art ~= false) then cfg.ui.art = on; core.markDirty() end
            ImGui.SameLine()
            local pp = ImGui.Checkbox('An emblem for each part##lk_artparts', cfg.ui.artParts ~= false)
            if type(pp) == 'boolean' and pp ~= (cfg.ui.artParts ~= false) then cfg.ui.artParts = pp; core.markDirty() end
            local all = A.all(core)
            local mine = 0
            for _, x in ipairs(all) do if x.mine then mine = mine + 1 end end
            ImGui.TextDisabled(string.format('%d pictures: %d of yours (lua\\EQmanager\\art) and %d from EverQuest\\SpellEffects.', #all, mine, #all - mine))
            local function row(label, key, def, framesKey, defFrames)
                ImGui.Text(label)
                ImGui.SameLine(120)
                local cur = cfg.ui[key]
                if cur == nil then cur = def end
                if cur ~= '' then pcall(A.image, core, cur, 24, framesKey and (tonumber(cfg.ui[framesKey]) or defFrames) or 1, 12); ImGui.SameLine() end
                ImGui.Text(cur ~= '' and cur or '(none)')
                ImGui.SameLine()
                if cur ~= '' and ImGui.SmallButton('None##lk_none_' .. key) then cfg.ui[key] = ''; core.markDirty() end
                if framesKey then
                    ImGui.SameLine()
                    local F = { 'Still', '2 x 2 frames', '4 x 4 frames', '8 x 8 frames' }
                    local V = { 1, 2, 4, 8 }
                    local fi = 1
                    for i, v in ipairs(V) do if v == (tonumber(cfg.ui[framesKey]) or defFrames) then fi = i end end
                    ImGui.SetNextItemWidth(120)
                    local nf = ImGui.Combo('##lk_frames_' .. key, fi, F, #F)
                    if type(nf) == 'number' and V[nf] and nf ~= fi then cfg.ui[framesKey] = V[nf]; core.markDirty() end
                    if ImGui.IsItemHovered() then ImGui.SetTooltip('Many spell pictures are a sheet of animation frames: pick how many to play it.') end
                end
            end
            row('Banner emblem', 'artEmblem', 'quellious.dds', 'artEmblemFrames', 1)
            row('Twinkle', 'artTwinkle', 'speloa.png', 'artTwinkleFrames', 4)
            row('Background', 'artBack', '', nil)
            if (cfg.ui.artBack or '') ~= '' then
                ImGui.SetNextItemWidth(160)
                local nv = ImGui.SliderFloat('Strength##lk_artalpha', tonumber(cfg.ui.artBackAlpha) or 0.12, 0.03, 0.4)
                if type(nv) == 'number' and math.abs(nv - (tonumber(cfg.ui.artBackAlpha) or 0.12)) > 0.001 then cfg.ui.artBackAlpha = nv; core.markDirty() end
            end
            -- the picker: search, see them, choose
            ImGui.SetNextItemWidth(200)
            st.artFind = ImGui.InputText(core.withIcon('FA_SEARCH', 'Find a picture') .. '##lk_artfind', st.artFind or '') or st.artFind
            local needle = tostring(st.artFind or ''):lower()
            local shown = 0
            local parts = { 'Home', 'Fix', 'Play', 'DPS', 'Toons', 'Inventory', 'BiS', 'Maps', 'E3', 'Hotkeys', 'UI', 'Tools', 'Files', 'Help', 'Setup' }
            st.artPartIdx = st.artPartIdx or 1
            for _, x in ipairs(all) do
                if needle == '' or x.name:lower():find(needle, 1, true) then
                    shown = shown + 1
                    if shown > 18 then ImGui.TextDisabled('(search to see others)'); break end
                    ImGui.PushID('art' .. shown)
                    if not pcall(A.image, core, x.name, 40, 1) then ImGui.Text('   ') end
                    ImGui.SameLine()
                    ImGui.Text((x.mine and '* ' or '') .. x.name)
                    ImGui.SameLine()
                    if ImGui.SmallButton('Emblem##e') then cfg.ui.artEmblem = x.name; core.markDirty() end
                    ImGui.SameLine()
                    if ImGui.SmallButton('Twinkle##t') then cfg.ui.artTwinkle = x.name; core.markDirty() end
                    ImGui.SameLine()
                    if ImGui.SmallButton('Background##b') then cfg.ui.artBack = x.name; core.markDirty() end
                    ImGui.SameLine()
                    if ImGui.SmallButton('This part##p') then
                        cfg.ui.artPart = type(cfg.ui.artPart) == 'table' and cfg.ui.artPart or {}
                        cfg.ui.artPart[parts[st.artPartIdx]] = x.name; core.markDirty()
                    end
                    ImGui.PopID()
                end
            end
            ImGui.SetNextItemWidth(140)
            local np = ImGui.Combo('"This part" sets the emblem of##lk_artpart', st.artPartIdx, parts, #parts)
            if type(np) == 'number' and parts[np] then st.artPartIdx = np end
            ImGui.TextDisabled('Put your own pictures in lua\\EQmanager\\art (png, tga, dds, jpg) - they show here first, marked *.')
        end
    end
    local th = ImGui.Checkbox('How-to box at the top of every tab##lk_tabhelp', cfg.ui.tabHelp ~= false)
    if type(th) == 'boolean' and th ~= (cfg.ui.tabHelp ~= false) then cfg.ui.tabHelp = th; core.markDirty() end
    if ImGui.IsItemHovered() then ImGui.SetTooltip('One line on every tab saying what it is for, with How to use (the steps, and what it means for your game). Column headers explain themselves when you hover them either way.') end
    local hc = ImGui.Checkbox('Dropdown sections start closed##lk_hclosed', cfg.ui.headersClosed ~= false)
    if type(hc) == 'boolean' and hc ~= (cfg.ui.headersClosed ~= false) then cfg.ui.headersClosed = hc; core.markDirty() end
    if ImGui.IsItemHovered() then ImGui.SetTooltip('Every time EQmanager starts, its dropdown sections are closed. Off: they open as you left them last time.') end
    -- minimized windows as icons (as TurboGear's mini icon)
    local ic = ImGui.Checkbox('Minimize windows to an icon##lk_icons', cfg.ui.collapseToIcon ~= false)
    if type(ic) == 'boolean' and ic ~= (cfg.ui.collapseToIcon ~= false) then cfg.ui.collapseToIcon = ic; core.markDirty() end
    if ImGui.IsItemHovered() then ImGui.SetTooltip('Collapse a window (the arrow on its title bar) or press Mini: it becomes a small picture you can drag anywhere. Click it to open the window again.') end
    ImGui.SameLine()
    local sm = ImGui.Checkbox('Small icons##lk_iconsmall', cfg.ui.iconSmall == true)
    if type(sm) == 'boolean' and sm ~= (cfg.ui.iconSmall == true) then cfg.ui.iconSmall = sm; core.markDirty() end
    if ImGui.IsItemHovered() then ImGui.SetTooltip('How thick the bars are (Toons, Troubleshoot, the group on Home).') end
    -- on/off
    onOff(core, cfg, 'Each part in its own colour', 'groupColors', 'Home blue, Troubleshoot red, Play green, DPS orange, Toons purple, Inventory gold, E3 teal, Hotkeys pink... on its tab, buttons, headers and headings.')
    ImGui.SameLine()
    local ch = ImGui.Checkbox('Status chips in the banner##lo_chips', cfg.ui.chips ~= false and core.lookOpt('chips') ~= false)
    if type(ch) == 'boolean' and ch ~= (cfg.ui.chips ~= false and core.lookOpt('chips') ~= false) then cfg.ui.chips = ch; setC(core, cfg, 'chips', ch) end
    if ImGui.IsItemHovered() then ImGui.SetTooltip('Coloured buttons for your toon, the network, E3, DPS and what Troubleshoot found - click one to go there.') end
    ImGui.SameLine()
    onOff(core, cfg, 'Your group on Home', 'crew', 'Each toon in the group with its class colour and icon, and bars for HP, mana and endurance, live.')
    onOff(core, cfg, 'Icons on the tabs', 'tabIcons', 'The little pictures before each tab name.')
    ImGui.SameLine()
    onOff(core, cfg, 'Icons in the lists', 'rowIcons', 'Item and spell icons beside each line in Play > Database.')
    ImGui.SameLine()
    onOff(core, cfg, 'A colour for each kind', 'rowColors', 'Items gold, spells blue, discs red, AAs purple in Play > Database.')
    local fold = ImGui.Checkbox('Fold long explanations into one line##lo_fold', not cfg.ui.details)
    if type(fold) == 'boolean' and fold == (cfg.ui.details == true) then cfg.ui.details = not fold; core.markDirty() end
    if ImGui.IsItemHovered() then ImGui.SetTooltip('Hover a folded line to read it, click it to open it. The banner\'s Details button does the same.') end
    ImGui.SameLine()
    local rem = ImGui.Checkbox('Open on the tab I used last##lo_rem', cfg.ui.rememberTab ~= false)
    if type(rem) == 'boolean' and rem ~= (cfg.ui.rememberTab ~= false) then cfg.ui.rememberTab = rem; core.markDirty() end

    -- Use bars
    local sizes, svals = { 'Small', 'Medium', 'Large', 'Huge' }, { 28, 36, 44, 56 }
    local bs = 2
    for i, v in ipairs(svals) do if v == tonumber(cfg.ui.barSize) then bs = i end end
    ImGui.SetNextItemWidth(130)
    local nbs = ImGui.Combo('Icon size for new Use bars##lo_barsize', bs, sizes, 4)
    if type(nbs) == 'number' and svals[nbs] and nbs ~= bs then cfg.ui.barSize = svals[nbs]; core.markDirty() end

    -- each part's own colour, changed one by one
    if core.groups and core.groupColors and ImGui.CollapsingHeader(core.withIcon('FA_TINT', 'Each part\'s colour') .. '###lo_parts') then
        cfg.ui.partColors = type(cfg.ui.partColors) == 'table' and cfg.ui.partColors or {}
        local shown = 0
        for _, g in ipairs(core.groups) do
            local c = core.groupColors[g]
            if c then
                if shown % 3 ~= 0 then ImGui.SameLine(shown % 3 * 210) end
                shown = shown + 1
                ImGui.SetNextItemWidth(110)
                local okC, nc = pcall(ImGui.ColorEdit3, (core.groupLabels[g] or g) .. '##lo_pc_' .. g, { c[1], c[2], c[3] })
                if okC and type(nc) == 'table' and tonumber(nc[1]) and (math.abs(nc[1] - c[1]) + math.abs(nc[2] - c[2]) + math.abs(nc[3] - c[3]) > 0.001) then
                    cfg.ui.partColors[g] = { nc[1], nc[2], nc[3] }; core.markDirty()
                end
            end
        end
        if ImGui.SmallButton('Back to the shipped colours##lo_pc_reset') then cfg.ui.partColors = {}; core.markDirty() end
    end
    -- your own looks: save everything above in a slot, and use it again later
    ImGui.Separator()
    ImGui.TextColored(0.52, 0.86, 0.62, 1, esc(core.withIcon('FA_FLOPPY_O', 'Your own looks')))
    local KEYS = { 'look', 'theme', 'customRGB', 'custom', 'opacity', 'scale', 'background', 'heading', 'glow', 'barScale', 'chips', 'details', 'barSize', 'partColors' }
    cfg.ui.saved = type(cfg.ui.saved) == 'table' and cfg.ui.saved or {}
    for slot = 1, 3 do
        if slot > 1 then ImGui.SameLine() end
        local have = type(cfg.ui.saved[slot]) == 'table'
        if ImGui.SmallButton(core.withIcon('FA_FLOPPY_O', 'Save as look ' .. slot) .. '##lo_save' .. slot) then
            local t = {}
            for _, k in ipairs(KEYS) do
                local v = cfg.ui[k]
                if type(v) == 'table' then local c2 = {}; for a, b in pairs(v) do c2[a] = b end; v = c2 end
                t[k] = v
            end
            t.at = os.date('%Y-%m-%d %H:%M')
            cfg.ui.saved[slot] = t
            core.markDirty()
        end
        if have then
            ImGui.SameLine()
            if ImGui.SmallButton(core.withIcon('FA_CHECK', 'Use look ' .. slot) .. '##lo_use' .. slot) then
                for _, k in ipairs(KEYS) do cfg.ui[k] = cfg.ui.saved[slot][k] end
                core.markDirty()
            end
            if ImGui.IsItemHovered() then ImGui.SetTooltip(esc('Saved ' .. tostring(cfg.ui.saved[slot].at) .. ' (' .. tostring(cfg.ui.saved[slot].look) .. ', ' .. tostring(cfg.ui.saved[slot].theme) .. ')')) end
        end
    end
    ImGui.Separator()
    if ImGui.Button(core.withIcon('FA_UNDO', 'Back to the look\'s own settings') .. '##lo_reset') then
        cfg.ui.custom = {}; cfg.ui.background, cfg.ui.heading, cfg.ui.glow, cfg.ui.barScale, cfg.ui.chips = nil, nil, nil, nil, nil
        core.markDirty()
    end
    if ImGui.IsItemHovered() then ImGui.SetTooltip('Undoes every change above except colour, text size, opacity, folding, the first tab and your saved looks.') end
    ImGui.SameLine()
    if ImGui.Button(core.withIcon('FA_ARROWS', 'Put every window back on screen') .. '##lo_onscreen') then core.resetWindows() end
    if ImGui.IsItemHovered() then ImGui.SetTooltip('The main window, the mini button and every pop-out (also /eqmanager reset). A window found off screen comes back by itself too.') end
    local n = 0
    for _ in pairs(custom(cfg)) do n = n + 1 end
    ImGui.TextDisabled(esc(string.format('Look: %s%s.', core.currentLook().label, n > 0 and string.format(', with %d of your own changes', n) or '')))
end

return {
    id = 'look',
    label = 'Look & feel',
    group = 'Setup',
    icon = 'FA_PAINT_BRUSH',
    order = 20,
    version = '1.13',
    draw = draw,
}
