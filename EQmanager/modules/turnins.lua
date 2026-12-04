--[[
  Turn-ins - hand items to an NPC from any toon (the Nightveil tool, built in, for any NPC).
    A preset is an NPC and the items it takes (Nightveil Scrip from Wimbie Litto is ready; add your own).
    For each toon: how many of those items its scan shows in bags, and "Turn them in on <toon>": that
    toon targets the NPC, hands each item in one at a time and puts anything left back in its bags
    (lua\EQmanager\turnin.lua). Not in a fight; the NPC must be within 20; No Drop items only when the
    preset allows them.
]]

local st = { preset = 1, msg = '', waiting = nil, newName = '', newNpc = '', newItems = '', nextLoad = 0, toons = {}, stamps = {} }

local function esc(s) return (tostring(s or ''):gsub('%%', '%%%%')) end
local function trim(s) return (tostring(s or ''):gsub('^%s+', ''):gsub('%s+$', '')) end

local DEFAULTS = {
    { name = 'Nightveil Scrip', npc = 'Wimbie Litto', reward = 'Nightveil Scrip', noDropOk = { 'Remains of the Ancient Lich' }, items = {
        'Charred Obulus Relic', 'Glass Key to the Nowhere Door', 'Blacksalt Compass', 'Coldfire Lantern', 'Fragment of the Maestra', 'The Bone Violin',
        "Phantom's Bride Doll", 'Eternal Jack-o-Lantern', 'Shroud of the Forgotten King', 'Withered Rose', 'Map of Midnight', 'The Ash Crown',
        "The Witch's Bell", 'Fragment of Vzith', 'Crown of Radiant Dominion', 'Hat of the Forsaken Jester', 'Obsidian Chalice', 'The Crimson Dice',
        'Death Quill', 'Mirror of the Last Gaze', 'Scythe of Silence', 'Remains of the Ancient Lich', 'Sword of the Celestial Dawn', 'Quill of Tomorrow',
        'Ancient Alpha Skull' } },
}

local function presets(cfg)
    if type(cfg.turnins) ~= 'table' then cfg.turnins = {} end
    local list = {}
    for _, p in ipairs(DEFAULTS) do list[#list + 1] = p end
    for _, p in ipairs(cfg.turnins) do if type(p) == 'table' and p.npc then list[#list + 1] = p end end
    return list
end

local function ser(t)
    local function v(x)
        if type(x) == 'table' then local o = {}; for _, y in ipairs(x) do o[#o + 1] = v(y) end; return '{ ' .. table.concat(o, ', ') .. ' }' end
        if type(x) == 'number' then return tostring(x) end
        return string.format('%q', tostring(x))
    end
    local o = {}
    for k, x in pairs(t) do o[#o + 1] = string.format('[%q] = %s', k, v(x)) end
    return 'return { ' .. table.concat(o, ', ') .. ' }\n'
end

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
                if type(d) == 'table' and d.inv then st.toons[tostring(d.name or who)] = d end
            end
        end
    end
end

-- how many of the preset's items a toon has in bags (from its scan)
local function counts(d, p)
    local want = {}
    for _, n in ipairs(p.items) do want[n:lower()] = true end
    local total, by = 0, {}
    for _, b in ipairs((d.inv or {}).bags or {}) do
        for _, it in pairs(b.items or {}) do
            local k = tostring(it.n or ''):lower()
            if want[k] then
                local c = tonumber(it.c) or 1
                total = total + c
                by[it.n] = (by[it.n] or 0) + c
            end
        end
    end
    return total, by
end

local function tick(ctx)
    if os.time() >= st.nextLoad then st.nextLoad = os.time() + 15; pcall(load, ctx.core) end
    local w = st.waiting
    if w then
        local d = ctx.core.loadData(ctx.core.dumpDir() .. '/Turn-in requests/' .. w.toon .. ' result.lua')
        if type(d) == 'table' and d.at then st.msg = (d.ok and 'Done: ' or 'Not done: ') .. w.toon .. ' ' .. tostring(d.msg); st.waiting = nil; st.nextLoad = 0
        elseif os.time() - w.at > 120 then st.msg = 'No answer from ' .. w.toon .. ' in two minutes.'; st.waiting = nil end
    end
end

local function draw(ctx)
    local cfg, core = ctx.cfg, ctx.core
    local list = presets(cfg)
    local names = {}
    for i, p in ipairs(list) do names[i] = p.name .. '  (' .. p.npc .. ')' end
    if st.preset > #list then st.preset = 1 end
    ImGui.SetNextItemWidth(300)
    local np = ImGui.Combo('Preset##ti_preset', st.preset, names, #names)
    if type(np) == 'number' and list[np] then st.preset = np end
    local p = list[st.preset]
    ImGui.TextDisabled(esc(string.format('%d items, handed to %s.%s', #p.items, p.npc, p.noDropOk and #p.noDropOk > 0 and (' No Drop allowed: ' .. table.concat(p.noDropOk, ', ')) or '')))
    if st.msg ~= '' then ImGui.TextColored(0.52, 0.86, 0.62, 1, esc(st.msg)) end
    ImGui.Separator()
    -- each toon: what it has, and the button
    local B = nil
    pcall(function() local f = loadfile(core.scriptDir .. '/lib/bars.lua'); B = f and f() end)
    local toons = {}
    for n, d in pairs(st.toons) do toons[#toons + 1] = d end
    table.sort(toons, function(a, b) return tostring(a.name) < tostring(b.name) end)
    if #toons == 0 then ImGui.TextDisabled('No scans with bags yet (Toons > Scan "Send to").') end
    for i, d in ipairs(toons) do
        ImGui.PushID('ti' .. i)
        local total, by = counts(d, p)
        core.toonButton(d.name, d.class, 'ti_t' .. i, false)
        ImGui.SameLine(150)
        if total > 0 then
            ImGui.TextColored(0.97, 0.83, 0.42, 1, esc(string.format('%d item%s to hand in', total, total == 1 and '' or 's')))
            if ImGui.IsItemHovered() then
                local l = {}
                for n, c in pairs(by) do l[#l + 1] = string.format('%s x%d', n, c) end
                table.sort(l)
                ImGui.SetTooltip(esc(table.concat(l, '\n')))
            end
            ImGui.SameLine()
            if ImGui.SmallButton(core.withIcon('FA_HANDSHAKE_O', 'Turn them in on ' .. tostring(d.name)) .. '##ti_go') then
                local dir = core.dumpDir() .. '/Turn-in requests'
                core.ensureDir(dir)
                os.remove(dir .. '/' .. d.name .. ' result.lua')
                core.writeFile(dir .. '/' .. d.name .. '.lua', ser({ npc = p.npc, items = p.items, noDropOk = p.noDropOk or {}, reward = p.reward or '', at = os.time() }))
                core.sendTo(d.name, '/lua run EQmanager/turnin')
                st.waiting = { toon = d.name, at = os.time() }
                st.msg = string.format('%s is handing items to %s (it must be standing near).', d.name, p.npc)
            end
        else
            ImGui.TextDisabled('nothing for this NPC in its bags')
        end
        ImGui.PopID()
    end
    ImGui.TextDisabled('Counts come from each toon\'s last scan. The toon must be near the NPC; not in a fight.')
    -- the other turn-in tools you have (they do what presets do not: coin, players, barter windows)
    local MORE = {
        { 'Handins', 'items or coin to an NPC or a player, again and again (faction, donations, stacks)' },
        { 'BarterHandIn', 'sells items into an NPC\'s Barter window' },
    }
    local shown = false
    for _, m in ipairs(MORE) do
        local dir, file = core.luaDir .. '/' .. m[1], core.luaDir .. '/' .. m[1] .. '.lua'
        if core.isDir(dir) or core.fileExists(file) then
            if not shown then ImGui.Separator(); ImGui.TextColored(0.52, 0.86, 0.62, 1, 'More turn-in tools you have'); shown = true end
            ImGui.Text(esc(m[1])); ImGui.SameLine(130); ImGui.TextDisabled(esc(m[2])); ImGui.SameLine()
            if ImGui.SmallButton('Run it here##ti_more_' .. m[1]) then core.runHere('/lua run ' .. m[1]) end
            if ImGui.IsItemHovered() then ImGui.SetTooltip('It opens its own window. Tools > Lua tools can start it on another toon.') end
        end
    end
    -- your own presets
    ImGui.Separator()
    if ImGui.CollapsingHeader(core.withIcon('FA_PLUS', 'Add a preset (an NPC and the items it takes)') .. '###ti_add') then
        ImGui.SetNextItemWidth(200); st.newName = ImGui.InputText('Name##ti_nn', st.newName) or st.newName
        ImGui.SetNextItemWidth(200); st.newNpc = ImGui.InputText('NPC##ti_npc', st.newNpc) or st.newNpc
        ImGui.SetNextItemWidth(420); st.newItems = ImGui.InputText('Items (separated by commas)##ti_items', st.newItems) or st.newItems
        if ImGui.SmallButton('Add it##ti_addgo') and trim(st.newNpc) ~= '' and trim(st.newItems) ~= '' then
            local items = {}
            for x in st.newItems:gmatch('[^,]+') do if trim(x) ~= '' then items[#items + 1] = trim(x) end end
            cfg.turnins = type(cfg.turnins) == 'table' and cfg.turnins or {}
            cfg.turnins[#cfg.turnins + 1] = { name = trim(st.newName) ~= '' and trim(st.newName) or trim(st.newNpc), npc = trim(st.newNpc), items = items }
            core.markDirty(); core.save()
            st.newName, st.newNpc, st.newItems = '', '', ''
            st.msg = 'Preset added.'
        end
    end
    if #(cfg.turnins or {}) > 0 and ImGui.SmallButton('Remove my last preset##ti_rm') then table.remove(cfg.turnins); core.markDirty(); core.save() end
end

return {
    id = 'turnins',
    label = 'Turn-ins',
    group = 'Tools',
    icon = 'FA_HANDSHAKE_O',
    order = 40,
    version = '1.23',
    draw = draw,
    tick = tick,
}
