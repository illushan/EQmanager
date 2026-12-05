--[[
  Windows - fewer windows on screen: every Lua tool running here, and for each how to put its window away.
  EQmanager cannot draw another script's window inside its own (every Lua tool runs by itself), so:
    - DPS and Bot watcher's two windows stay closed: EQmanager shows the same (DPS & bots > Live DPS and Bots);
    - tools whose code has a show/hide command get a button for it (read from their own code - AdventureTime's
      /at, TurboWares' /turbowares at merchants);
    - the rest say so: they have no hide command, so close or minimize their window, or Stop it here.
  Commands checked against the tools' code in the dump of 2026-12-03 - for example /at_close is NOT a hide: it
  stops AdventureTime, so it is not offered.
]]

local st = { msg = '', next = 0, running = {} }

local function esc(s) return (tostring(s or ''):gsub('%%', '%%%%')) end

-- what is known about each tool's window
local KNOWN = {
    adventuretime = { name = 'AdventureTime', toggle = '/at', how = 'shows or hides its window' },
    turbowares = { name = 'TurboWares', toggle = '/turbowares', how = 'turns its window at merchants on or off' },
    ['eqmanager/dbw'] = { name = 'DPS and Bot watcher - DPS window', toggle = '/dbw', how = 'shows or hides it', inEQm = 'DPS & bots > Live DPS', tab = 'livedps' },
    ['eqmanager/dbw/watch'] = { name = 'DPS and Bot watcher - Bot watcher window', toggle = '/e3watch gui', how = 'shows or hides it', inEQm = 'DPS & bots > Bots', tab = 'bots' },
    turbogear = { name = 'TurboGear', show = '/tgear show', hide = '/tgear hide' },
    turbogear_bg = { name = 'TurboGear (background)', note = 'no window - it runs in the background' },
    turbo = { name = 'Turbo', note = 'no hide command in its code (/turbo is its hitch log)' },
    turbomobs = { name = 'TurboMobs', note = 'no hide command found in its code' },
    stocking = { name = 'stocking', note = 'no hide command found (/stockings stop stops it)' },
    buttonmaster = { name = 'ButtonMaster', note = 'its button bars: EQmanager\'s Use bars (Play > Database) can stand in for them', tab = 'database' },
    focuseffects = { name = 'FocusEffects', note = 'built into EQmanager: Toons > Focus effects - stop it here', builtin = true },
    debuffwatch = { name = 'DeBuffWatch', note = 'built into EQmanager: DPS & bots > Debuffs - stop it here', builtin = true },
    npcspawnlog = { name = 'NPCSpawnLog', note = 'built into EQmanager: Maps > Spawn watch - stop it here', builtin = true },
    pluginmanager = { name = 'PluginManager', note = 'built into EQmanager: Tools > Plugins - stop it here', builtin = true },
    raidassistpicker = { name = 'RaidAssistPicker', note = 'built into EQmanager: Play > Raid assist - stop it here', builtin = true },
    clickylist = { name = 'ClickyList', note = 'built into EQmanager: Toons > Clickies - stop it here', builtin = true },
    ezinventory = { name = 'EZInventory', note = 'built into EQmanager: Inventory - stop it here', builtin = true },
}

local function tick(ctx)
    if os.time() < st.next then return end
    st.next = os.time() + 5
    local ok, r = pcall(ctx.core.runningScripts)
    if ok and type(r) == 'table' then st.running = r end
end

local function draw(ctx)
    local core, cfg = ctx.core, ctx.cfg
    local names = {}
    for n in pairs(st.running) do if n ~= (core.folder or 'EQmanager'):lower() then names[#names + 1] = n end end
    table.sort(names)
    ImGui.TextColored(0.52, 0.86, 0.62, 1, esc(core.withIcon('FA_WINDOW_RESTORE', string.format('%d Lua tools running here besides EQmanager', #names))))
    ImGui.TextDisabled('Each tool draws its own window (MacroQuest runs every Lua tool by itself). Here: what can be put away, and how.')
    -- DPS and Bot watcher's windows first (EQmanager shows the same)
    local dw = ImGui.Checkbox('Keep DPS and Bot watcher\'s windows closed (EQmanager shows them)##win_dbw', cfg.dbwWindows ~= true)
    if type(dw) == 'boolean' and dw ~= (cfg.dbwWindows ~= true) then cfg.dbwWindows = not dw; core.markDirty(); core.save() end
    ImGui.Separator()
    for i, n in ipairs(names) do
        local k = KNOWN[n] or KNOWN[n:gsub('^.*/', '')]
        ImGui.PushID('win' .. i)
        ImGui.Text(esc(k and k.name or n))
        ImGui.SameLine(250)
        if k and k.show then
            if ImGui.SmallButton(esc('Show (' .. k.show .. ')')) then core.runHere(k.show); st.msg = (k.name or n) .. ': ' .. k.show end
            ImGui.SameLine()
            if ImGui.SmallButton(esc('Hide (' .. k.hide .. ')')) then core.runHere(k.hide); st.msg = (k.name or n) .. ': ' .. k.hide end
        elseif k and k.toggle then
            if ImGui.SmallButton(esc('Show / hide (' .. k.toggle .. ')')) then core.runHere(k.toggle); st.msg = (k.name or n) .. ': ' .. k.toggle .. ' - ' .. (k.how or '') end
            if ImGui.IsItemHovered() then ImGui.SetTooltip(esc(k.toggle .. ' ' .. (k.how or '') .. ' (read from its code).')) end
            if k.inEQm then
                ImGui.SameLine()
                if ImGui.SmallButton(esc('In EQmanager: ' .. k.inEQm)) then core.goTab(k.tab) end
            end
        elseif k and k.note then
            ImGui.TextDisabled(esc(k.note))
            if k.tab then ImGui.SameLine(); if ImGui.SmallButton('Open it##win_tab') then core.goTab(k.tab) end end
        else
            ImGui.TextDisabled('no hide command known - close or minimize its window, or stop it')
        end
        if not n:find('^eqmanager') then
            ImGui.SameLine()
            if ImGui.SmallButton('Stop it here##win_stop') then core.runHere('/lua stop ' .. n); st.msg = 'Stopped ' .. n .. ' here (it is not deleted; Tools > Lua tools starts it again).'; st.next = 0 end
        end
        ImGui.PopID()
    end
    if #names == 0 then ImGui.TextDisabled('No other Lua tools are running here.') end
    if st.msg ~= '' then ImGui.TextColored(0.52, 0.86, 0.62, 1, esc(st.msg)) end
    ImGui.TextDisabled('A window you close yourself stays closed next time for most tools (MacroQuest remembers it).')
end

return {
    id = 'windows',
    label = 'Windows',
    group = 'Tools',
    icon = 'FA_WINDOW_RESTORE',
    order = 15,
    version = '1.34',
    draw = draw,
    tick = tick,
}
