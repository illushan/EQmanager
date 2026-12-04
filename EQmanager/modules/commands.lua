--[[
  Commands - your E3 hotkey commands as buttons, a box to type any command,
  your own buttons, and the commands you ran lately.

  Clicked commands run on this toon, the way your hotkeys do; E3 passes them
  on to the group. The box can also send what you typed to whoever "Send to"
  says. The button list lives in lib/e3commands.lua (edit it to change the
  buttons); the personal file can add groups of its own (commands = {...}).
]]

local ui = {
    cmd = '', msg = '', history = {},
    newLabel = '', newCmd = '', newRoute = false, err = '',
}
local data = nil

local function trim(s) return (tostring(s or ''):gsub('^%s+', ''):gsub('%s+$', '')) end
local function esc(s) return (tostring(s or ''):gsub('%%', '%%%%')) end

local function loadData(core)
    if data == nil then
        local f = loadfile(core.scriptDir .. '/lib/e3commands.lua')
        local ok, d = false, nil
        if f then ok, d = pcall(f) end
        data = (ok and type(d) == 'table') and d or { groups = {}, note = 'lib/e3commands.lua is missing or broken.' }
    end
    return data
end

local function remember(cmd)
    cmd = trim(cmd)
    if cmd == '' then return end
    for i = #ui.history, 1, -1 do
        if ui.history[i] == cmd then table.remove(ui.history, i) end
    end
    table.insert(ui.history, 1, cmd)
    while #ui.history > 15 do table.remove(ui.history) end
end

local function runHere(core, cmd)
    cmd = trim(cmd)
    if cmd == '' then return end
    core.runHere(cmd)
    remember(cmd)
    ui.msg = 'Ran: ' .. cmd
    core.log('Ran here: ' .. cmd)
end

local function sendOut(core, cmd)
    cmd = trim(cmd)
    if cmd == '' then return end
    core.send(cmd)
    remember(cmd)
    ui.msg = 'Sent to ' .. core.targetLabel() .. ': ' .. cmd
end

local function drawCommand(core, e, id)
    local cmd = trim(e.cmd)
    if cmd == '' then return end
    local label = cmd
    if e.edit then label = label .. ' ...' end
    if ImGui.SmallButton(label .. '##' .. id) then
        if e.edit then
            ui.cmd = cmd
            ui.msg = 'Put in the box above - change it, then press Run here.'
        else
            runHere(core, cmd)
        end
    end
    if ImGui.IsItemHovered() then
        ImGui.SetTooltip(esc(e.edit and 'Puts this in the box so you can change it first.' or 'Runs this on this toon, like a hotkey.'))
    end
    if trim(e.what) ~= '' then
        ImGui.SameLine()
        ImGui.TextDisabled(esc(trim(e.what)))
    end
end

local function drawGroup(core, g, gid, defaultOpen)
    local flags = 0
    if defaultOpen and ImGuiTreeNodeFlags and ImGuiTreeNodeFlags.DefaultOpen then flags = ImGuiTreeNodeFlags.DefaultOpen end
    if ImGui.CollapsingHeader(tostring(g.title or 'Commands') .. '##' .. gid, flags) then
        ImGui.PushID(gid)
        local ok, err = pcall(function()
            core.popoutButton('commands', gid, tostring(g.title or 'Commands'))
            for i, e in ipairs(g.items or {}) do
                if type(e) == 'table' then drawCommand(core, e, gid .. '_' .. i) end
            end
        end)
        if not ok then ImGui.TextColored(0.96, 0.46, 0.46, 1, esc(tostring(err))) end
        ImGui.PopID()
    end
end

local function drawMyButtons(cfg, core)
    if type(cfg.myButtons) ~= 'table' then cfg.myButtons = {} end
    local list = cfg.myButtons
    if ImGui.CollapsingHeader('My buttons##cmd_mine') then
        core.popoutButton('commands', 'mine', 'My buttons')
        local removeAt = nil
        if #list == 0 then ImGui.TextDisabled('None yet - add one below.') end
        for i, b in ipairs(list) do
            ImGui.PushID('mybtn_' .. i)
            local ok, err = pcall(function()
                if ImGui.SmallButton(tostring(b.label or b.cmd or '?')) then
                    if b.route == 'target' then sendOut(core, b.cmd) else runHere(core, b.cmd) end
                end
                if ImGui.IsItemHovered() then
                    ImGui.SetTooltip(esc((b.route == 'target' and 'Sends to Send to: ' or 'Runs here: ') .. tostring(b.cmd)))
                end
                ImGui.SameLine()
                ImGui.TextDisabled(esc(tostring(b.cmd) .. (b.route == 'target' and '  (to Send to)' or '')))
                ImGui.SameLine()
                if ImGui.SmallButton('Remove') then removeAt = i end
            end)
            if not ok then ImGui.TextColored(0.96, 0.46, 0.46, 1, esc(tostring(err))) end
            ImGui.PopID()
        end
        if removeAt then
            table.remove(list, removeAt)
            core.markDirty()
        end
        ImGui.Separator()
        ImGui.SetNextItemWidth(150)
        ui.newLabel = ImGui.InputText('Button name##cmd_newlabel', ui.newLabel) or ''
        ImGui.SameLine()
        ImGui.SetNextItemWidth(220)
        ui.newCmd = ImGui.InputText('Command##cmd_newcmd', ui.newCmd) or ''
        local v = ImGui.Checkbox('Send it to "Send to" instead of running it here##cmd_newroute', ui.newRoute)
        if type(v) == 'boolean' then ui.newRoute = v end
        if ui.err ~= '' then ImGui.TextColored(0.96, 0.46, 0.46, 1, esc(ui.err)) end
        if ImGui.Button('Add button##cmd_add', 120, 0) then
            if trim(ui.newCmd) == '' then
                ui.err = 'Type the command the button should run.'
            else
                list[#list + 1] = {
                    label = trim(ui.newLabel) ~= '' and trim(ui.newLabel) or trim(ui.newCmd),
                    cmd = trim(ui.newCmd),
                    route = ui.newRoute and 'target' or 'here',
                }
                core.markDirty()
                ui.newLabel, ui.newCmd, ui.err = '', '', ''
            end
        end
    end
end

local function draw(ctx)
    local cfg, core = ctx.cfg, ctx.core
    local d = loadData(core)
    if core.shared.cmdbox then
        ui.cmd = tostring(core.shared.cmdbox)
        core.shared.cmdbox = nil
        ui.msg = 'Put in the box from another tab - change it if needed, then Run here or Send to.'
    end

    ImGui.TextWrapped('Type any command, or click one below. Clicked commands run on this toon, the way your hotkeys do - E3 passes them on to the group.')
    ImGui.SetNextItemWidth(330)
    local enterFlag = (ImGuiInputTextFlags and ImGuiInputTextFlags.EnterReturnsTrue) or 0
    local text, entered = ImGui.InputText('##cmd_box', ui.cmd, enterFlag)
    if type(text) == 'string' then ui.cmd = text end
    ImGui.SameLine()
    if ImGui.Button('Run here##cmd_run') or entered == true then runHere(core, ui.cmd) end
    ImGui.SameLine()
    if ImGui.Button('Send to ' .. core.targetLabel() .. '##cmd_send') then sendOut(core, ui.cmd) end
    if trim(ui.cmd) ~= '' then
        ImGui.TextDisabled(esc('Run here: ' .. trim(ui.cmd) .. '     Send: ' .. core.routeText(ui.cmd)))
    end
    if ui.msg ~= '' then ImGui.TextColored(0.52, 0.86, 0.62, 1, esc(ui.msg)) end
    ImGui.Separator()

    for gi, g in ipairs(d.groups or {}) do
        if type(g) == 'table' then drawGroup(core, g, 'g' .. gi, g.open) end
    end
    local mine = core.personal and core.personal.commands
    if type(mine) == 'table' then
        for gi, g in ipairs(mine) do
            if type(g) == 'table' then drawGroup(core, g, 'p' .. gi, g.open) end
        end
    end
    drawMyButtons(cfg, core)

    if ImGui.CollapsingHeader('Recent commands##cmd_hist') then
        if #ui.history == 0 then ImGui.TextDisabled('Nothing yet this session.') end
        for i, c in ipairs(ui.history) do
            if ImGui.SmallButton(c .. '##hist' .. i) then ui.cmd = c end
            if ImGui.IsItemHovered() then ImGui.SetTooltip('Puts it back in the box.') end
        end
    end
    if d.note then
        ImGui.Separator()
        ImGui.TextDisabled(esc(d.note))
    end
end

-- A popped-out group: its commands as compact buttons.
local function drawPopout(ctx, part)
    local cfg, core = ctx.cfg, ctx.core
    local d = loadData(core)
    local list = nil
    local kind, num = tostring(part):match('^(%a)(%d+)$')
    if part == 'mine' then
        for i, b in ipairs(cfg.myButtons or {}) do
            if (i - 1) % 3 ~= 0 then ImGui.SameLine() end
            if ImGui.SmallButton(tostring(b.label or b.cmd) .. '##popmine' .. i) then
                if b.route == 'target' then sendOut(core, b.cmd) else runHere(core, b.cmd) end
            end
        end
        if #(cfg.myButtons or {}) == 0 then ImGui.TextDisabled('No buttons yet.') end
        return
    elseif kind == 'g' then
        list = d.groups and d.groups[tonumber(num)]
    elseif kind == 'p' then
        list = core.personal and core.personal.commands and core.personal.commands[tonumber(num)]
    end
    if not list then ImGui.TextDisabled('This group is not there any more.'); return end
    local shown = 0
    for i, e in ipairs(list.items or {}) do
        if type(e) == 'table' and not e.edit then
            if shown % 3 ~= 0 then ImGui.SameLine() end
            shown = shown + 1
            if ImGui.SmallButton(tostring(e.cmd) .. '##pop' .. i) then runHere(core, e.cmd) end
            if ImGui.IsItemHovered() and e.what then ImGui.SetTooltip(esc(e.what)) end
        end
    end
end

return {
    drawPopout = drawPopout,
    id = 'commands',
    label = 'Commands',
    group = 'Play',
    order = 10,
    version = '1.3',
    draw = draw,
}
