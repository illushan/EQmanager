--[[
  Toggles - E3 on and off, and your E3 switches.

  Top: pause/resume E3 and reload the inis, on whoever "Send to" says.
  Switches: E3 variables your inis check (set with /e3varset). Each switch
  says who it is for:
    who = 'crew'    every toon:            /e3bcaa /e3varset <Name> true|false
    who = 'group'   your in-game group:    /e3bcga /e3varset <Name> true|false
    who = '<toon>'  that one toon only:    /e3varset <Name> true|false on that toon
  The personal file lists switches (switches = {...}); you can add your own
  here too. A switch that was never set counts as off. Startup commands only
  run when E3 starts, so after an E3 reload set a switch again here (or relog).
]]

local ui = { msg = '', last = {}, newLabel = '', newVar = '', newWho = 'crew', newWhat = '', err = '' }

local function trim(s) return (tostring(s or ''):gsub('^%s+', ''):gsub('%s+$', '')) end
local function esc(s) return (tostring(s or ''):gsub('%%', '%%%%')) end

local function setSwitch(core, sw, on)
    local var = trim(sw.var)
    if var == '' then return end
    local cmd = '/e3varset ' .. var .. ' ' .. (on and 'true' or 'false')
    local who = trim(sw.who)
    local lw = who:lower()
    if lw == '' or lw == 'crew' or lw == 'all' then
        core.runHere(core.crewText(cmd))
        who = 'every toon'
    elseif lw == 'group' then
        core.runHere(core.groupText(cmd))
        who = 'your group'
    else
        core.sendTo(who, cmd)
    end
    local key = var .. '|' .. lw
    ui.last[key] = string.format('%s at %s', on and 'On' or 'Off', os.date('%H:%M'))
    ui.msg = string.format('%s set %s for %s.', var, on and 'on' or 'off', who)
    core.log(ui.msg)
end

local function drawSwitch(core, sw, id, removable)
    local removed = false
    ImGui.PushID(id)
    local ok, err = pcall(function()
        if ImGui.SmallButton('On') then setSwitch(core, sw, true) end
        ImGui.SameLine()
        if ImGui.SmallButton('Off') then setSwitch(core, sw, false) end
        ImGui.SameLine()
        local who = trim(sw.who)
        if who == '' then who = 'crew' end
        local line = trim(sw.label ~= nil and sw.label or sw.var) .. '  (' .. trim(sw.var) .. ', ' .. who .. ')'
        local last = ui.last[trim(sw.var) .. '|' .. trim(sw.who):lower()]
        if last then line = line .. '  - last sent: ' .. last end
        ImGui.Text(esc(line))
        if removable then
            ImGui.SameLine()
            if ImGui.SmallButton('Remove') then removed = true end
        end
        if trim(sw.what) ~= '' then ImGui.TextDisabled(esc('      ' .. trim(sw.what))) end
    end)
    if not ok then ImGui.TextColored(0.96, 0.46, 0.46, 1, esc(tostring(err))) end
    ImGui.PopID()
    return removed
end

local function draw(ctx)
    local cfg, core = ctx.cfg, ctx.core
    if type(cfg.mySwitches) ~= 'table' then cfg.mySwitches = {} end
    core.popoutButton('toggles', 'switches', 'Switches')
    -- is E3 running here? (asked the way AdventureTime does: E3's own IsPaused value)
    local e3 = core.e3State()
    ImGui.SameLine()
    if e3 == 'running' then ImGui.TextColored(0.52, 0.86, 0.62, 1, 'E3 here: running')
    elseif e3 == 'paused' then ImGui.TextColored(0.96, 0.78, 0.35, 1, 'E3 here: paused')
    else ImGui.TextDisabled('E3 here: not answering') end

    ImGui.Text(esc('E3 on ' .. core.targetLabel() .. ':'))
    ImGui.SameLine()
    if ImGui.Button('Pause / resume E3##tg_pause') then
        core.send('/e3p')
        ui.msg = 'Paused or resumed E3 on ' .. core.targetLabel() .. ' (/e3p switches it each time).'
    end
    ImGui.SameLine()
    if ImGui.Button('Reload E3 inis##tg_reload') then
        core.send('/e3reload')
        ui.msg = 'Reloaded E3 on ' .. core.targetLabel() .. '. Set your switches again below if you use them.'
    end
    if ui.msg ~= '' then ImGui.TextColored(0.52, 0.86, 0.62, 1, esc(ui.msg)) end
    ImGui.Separator()

    ImGui.Text('Switches')
    local listed = core.personal and core.personal.switches
    local any = false
    if type(listed) == 'table' then
        for i, sw in ipairs(listed) do
            if type(sw) == 'table' then
                any = true
                drawSwitch(core, sw, 'psw_' .. i, false)
            end
        end
    end
    local removeAt = nil
    for i, sw in ipairs(cfg.mySwitches) do
        if type(sw) == 'table' then
            any = true
            if drawSwitch(core, sw, 'msw_' .. i, true) then removeAt = i end
        end
    end
    if removeAt then
        table.remove(cfg.mySwitches, removeAt)
        core.markDirty()
    end
    if not any then ImGui.TextDisabled('No switches yet - add one below if your inis check an E3 variable.') end
    ImGui.TextDisabled('A switch never set counts as off. After an E3 reload, set it again here (or relog).')
    ImGui.Separator()

    if ImGui.CollapsingHeader('Add a switch##tg_add') then
        ImGui.SetNextItemWidth(170)
        ui.newLabel = ImGui.InputText('Name on the button##tg_label', ui.newLabel) or ''
        ImGui.SameLine()
        ImGui.SetNextItemWidth(150)
        ui.newVar = ImGui.InputText('E3 variable##tg_var', ui.newVar) or ''
        ImGui.SetNextItemWidth(170)
        ui.newWho = ImGui.InputText('Who (crew, group or a name)##tg_who', ui.newWho) or ''
        ImGui.SetNextItemWidth(330)
        ui.newWhat = ImGui.InputText('What it does##tg_what', ui.newWhat) or ''
        if ui.err ~= '' then ImGui.TextColored(0.96, 0.46, 0.46, 1, esc(ui.err)) end
        if ImGui.Button('Add switch##tg_addbtn', 120, 0) then
            if trim(ui.newVar) == '' or trim(ui.newVar):find('%s') then
                ui.err = 'Type the E3 variable name, in one word, exactly as your ini uses it.'
            else
                cfg.mySwitches[#cfg.mySwitches + 1] = {
                    label = trim(ui.newLabel) ~= '' and trim(ui.newLabel) or trim(ui.newVar),
                    var = trim(ui.newVar),
                    who = trim(ui.newWho) ~= '' and trim(ui.newWho) or 'crew',
                    what = trim(ui.newWhat),
                }
                core.markDirty()
                ui.newLabel, ui.newVar, ui.newWho, ui.newWhat, ui.err = '', '', 'crew', '', ''
            end
        end
    end
end

-- A popped-out list of switches: name, On, Off.
local function drawPopout(ctx)
    local cfg, core = ctx.cfg, ctx.core
    if ImGui.SmallButton('Pause/resume E3##pop_p') then core.send('/e3p') end
    ImGui.SameLine()
    if ImGui.SmallButton('Reload E3##pop_r') then core.send('/e3reload') end
    local list = {}
    for _, sw in ipairs((core.personal and core.personal.switches) or {}) do list[#list + 1] = sw end
    for _, sw in ipairs(cfg.mySwitches or {}) do list[#list + 1] = sw end
    for i, sw in ipairs(list) do
        if type(sw) == 'table' then
            ImGui.PushID('popsw' .. i)
            if ImGui.SmallButton('On') then setSwitch(core, sw, true) end
            ImGui.SameLine()
            if ImGui.SmallButton('Off') then setSwitch(core, sw, false) end
            ImGui.SameLine()
            ImGui.Text(esc(trim(sw.label ~= nil and sw.label or sw.var)))
            ImGui.PopID()
        end
    end
    if #list == 0 then ImGui.TextDisabled('No switches.') end
end

return {
    drawPopout = drawPopout,
    id = 'toggles',
    label = 'Toggles',
    group = 'Play',
    order = 30,
    version = '1.3',
    draw = draw,
}
