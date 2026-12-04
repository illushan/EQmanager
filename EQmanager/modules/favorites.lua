--[[
  Favorites - the Lua tools players use most, each with its own commands as
  buttons, explained in plain words, from the tool's own help text and code
  (lib/toolprofiles.lua): AdventureTime, Turbo, ButtonMaster, EZInventory,
  Lazcraft and LRA.
    - Started the way each tool expects: AdventureTime, Turbo, EZInventory and
      Lazcraft on one toon (they reach the others themselves); ButtonMaster and
      LRA on every toon that uses them.
    - Commands that need a word typed (a burn, a page, a toon) get a box.
    - Copy puts a command on the clipboard for a hotkey or a social.
    - Turbo shows its "/lua run Turbo ..." words only while its window is
      closed: MacroQuest will not start a script that is already running.
    - LRA's saved pages each get a Send button.
    - Every tool can be popped out as a small panel of its main buttons.
]]

local st = { list = {}, missing = {}, nextList = 0, toTarget = {}, asks = {}, msg = '', pages = {} }

local function trim(s) return (tostring(s or ''):gsub('^%s+', ''):gsub('%s+$', '')) end
local function esc(s) return (tostring(s or ''):gsub('%%', '%%%%')) end

local libs = {}
local function lib(core, name)
    if libs[name] == nil then
        local f = loadfile(core.scriptDir .. '/lib/' .. name .. '.lua')
        local ok, m = false, nil
        if f then ok, m = pcall(f) end
        libs[name] = (ok and type(m) == 'table') and m or false
    end
    return libs[name] or nil
end

local function toolDir(core, t)
    return (t.kind == 'folder') and t.path or core.luaDir
end

local function scan(core)
    local P, T = lib(core, 'toolprofiles'), lib(core, 'toolinfo')
    local list, have = {}, {}
    if P and T then
        for _, t in ipairs(T.list(core)) do
            local prof = P.find(t.name)
            if prof and not have[prof.key] then
                have[prof.key] = true
                list[#list + 1] = { tool = t, prof = prof }
            end
        end
    end
    table.sort(list, function(a, b) return a.prof.title:lower() < b.prof.title:lower() end)
    local missing = {}
    if P then
        for _, prof in ipairs(P.tools) do
            if not have[prof.key] then missing[#missing + 1] = prof end
        end
    end
    st.list, st.missing = list, missing
end

local function loadPages(core, path)
    local c = st.pages[path]
    local now = os.time()
    if c and now - c.at < 30 then return c.pages end
    local pages = {}
    local f = core.fileExists(path) and loadfile(path)
    if f then
        local ok, t = pcall(f)
        if ok and type(t) == 'table' then
            for _, p in ipairs(t) do
                if type(p) == 'table' and trim(p.name) ~= '' then pages[#pages + 1] = { name = trim(p.name), lines = p.lines } end
            end
        end
    end
    st.pages[path] = { at = now, pages = pages }
    return pages
end

local function tick(ctx)
    local now = os.time()
    if now >= st.nextList then
        st.nextList = now + 30
        pcall(scan, ctx.core)
    end
end

local function run(core, key, cmd)
    cmd = trim(cmd)
    if cmd == '' then return end
    if st.toTarget[key] then
        core.send(cmd)
        st.msg = 'Sent to ' .. core.targetLabel() .. ': ' .. cmd
    else
        core.runHere(cmd)
        st.msg = 'Ran here: ' .. cmd
    end
end

local function copy(cmd)
    local ok = pcall(function() ImGui.SetClipboardText(cmd) end)
    st.msg = ok and ('Copied: ' .. cmd) or 'Could not use the clipboard here.'
end

local function startStop(core, e, small)
    local t, prof = e.tool, e.prof
    local on = core.scriptRunning(t.name)
    -- start it at login, on or off (lib/autostart.lua)
    local AS = lib(core, 'autostart')
    if AS and st.cfg then
        local okA, m = pcall(AS.draw, core, st.cfg, t.name, prof, 'fv_' .. prof.key)
        if okA and m then st.msg = m end
        ImGui.SameLine()
    end
    local B = small and ImGui.SmallButton or ImGui.SmallButton
    if on then
        if B('Stop here##fv_stop') then core.runHere('/lua stop ' .. t.name); st.msg = 'Stopped ' .. prof.title .. ' here.' end
        ImGui.SameLine()
        if B('Restart here##fv_restart') then
            core.runHere('/lua stop ' .. t.name)
            core.runHere('/timed 10 ' .. prof.start)
            st.msg = 'Restarting ' .. prof.title .. ' here.'
        end
    else
        if B('Start here##fv_start') then core.runHere(prof.start); st.msg = 'Started ' .. prof.title .. ' here.' end
    end
    if prof.runs == 'every' then
        ImGui.SameLine()
        if B('Start on every toon##fv_startall') then core.runHere(core.crewText(prof.startEvery or prof.start)); st.msg = 'Starting ' .. prof.title .. ' on every toon.' end
        ImGui.SameLine()
        if B('Stop on every toon##fv_stopall') then core.runHere(core.crewText('/lua stop ' .. t.name)); st.msg = 'Stopping ' .. prof.title .. ' on every toon.' end
    end
    return on
end

local function drawItems(core, P, e, on)
    local prof = e.prof
    for gi, g in ipairs(prof.groups or {}) do
        local show = (g.when == nil) or (g.when == 'running' and on) or (g.when == 'stopped' and not on)
        if show then
            ImGui.TextColored(0.52, 0.86, 0.62, 1, esc(g.title))
            for ii, it in ipairs(g.items) do
                local cmd, what = it[1], it[2]
                ImGui.PushID('fi' .. gi .. '_' .. ii)
                local ok, err = pcall(function()
                    if it.ask then
                        local k = prof.key .. '|' .. cmd
                        ImGui.SetNextItemWidth(150)
                        st.asks[k] = ImGui.InputText('##ask', st.asks[k] or '') or st.asks[k]
                        if ImGui.IsItemHovered() then ImGui.SetTooltip(esc('Type the ' .. it.ask .. ': ' .. P.shape(cmd))) end
                        ImGui.SameLine()
                        local full = P.fill(cmd, st.asks[k])
                        if ImGui.SmallButton(cmd) then
                            if full then run(core, prof.key, full) else st.msg = 'Type the ' .. it.ask .. ' in the box first.' end
                        end
                        ImGui.SameLine()
                        if ImGui.SmallButton('Copy') then copy(full or cmd) end
                    else
                        if ImGui.SmallButton(cmd) then run(core, prof.key, cmd) end
                        ImGui.SameLine()
                        if ImGui.SmallButton('Copy') then copy(cmd) end
                    end
                    ImGui.SameLine()
                    ImGui.TextDisabled(esc(what))
                end)
                if not ok then ImGui.TextColored(0.96, 0.46, 0.46, 1, esc(tostring(err))) end
                ImGui.PopID()
            end
        end
    end
end

local function drawTool(core, P, e)
    local t, prof = e.tool, e.prof
    local on = startStop(core, e)
    ImGui.SameLine()
    if ImGui.SmallButton('Its code and settings##fv_tools') then
        core.shared.toolSelect = t.name
        core.goTab('tools')
    end
    if ImGui.IsItemHovered() then ImGui.SetTooltip('Open it in Tools > Lua tools: every command in its code, and its settings files to change.') end
    ImGui.SameLine()
    core.popoutButton('favorites', prof.key, prof.title)
    ImGui.TextWrapped(esc(prof.what))
    ImGui.TextDisabled(esc(prof.runsText))
    -- keep it separate, or build it in: said plainly
    if prof.separate then
        ImGui.TextColored(0.96, 0.70, 0.36, 1, esc(core.withIcon('FA_EXCLAMATION_TRIANGLE', 'Better kept separate: ') .. prof.separate))
    elseif prof.buildIn then
        ImGui.TextColored(0.45, 0.86, 0.55, 1, esc(core.withIcon('FA_CHECK_CIRCLE', 'Good to build in: ') .. prof.buildIn))
    end
    if #(prof.groups or {}) > 0 then
        local v = ImGui.Checkbox('Send its commands to "Send to" (otherwise they run here)##fv_tt', st.toTarget[prof.key] == true)
        if type(v) == 'boolean' then st.toTarget[prof.key] = v or nil end
        drawItems(core, P, e, on)
    end
    -- LRA: a Send button for every saved page
    if prof.pagesFile then
        local pages = loadPages(core, P.expand(core, prof.pagesFile, toolDir(core, t)))
        ImGui.TextColored(0.52, 0.86, 0.62, 1, esc(string.format('Saved pages (%d)', #pages)))
        if #pages == 0 then ImGui.TextDisabled('No pages saved yet - write one in its control window.') end
        for pi, p in ipairs(pages) do
            if pi > 1 and (pi - 1) % 3 ~= 0 then ImGui.SameLine() end
            if ImGui.SmallButton('Send ' .. p.name .. '##fv_pg' .. pi) then run(core, prof.key, '/lra send ' .. p.name) end
            if ImGui.IsItemHovered() and type(p.lines) == 'table' then
                local lines = {}
                for li, l in ipairs(p.lines) do if li <= 8 then lines[#lines + 1] = tostring(l) end end
                ImGui.SetTooltip(esc(table.concat(lines, '\n')))
            end
        end
    end
    -- its files
    local files = {}
    for _, f in ipairs(prof.files or {}) do
        local path = P.expand(core, f.path, toolDir(core, t))
        if core.fileExists(path) or core.isDir(path) then files[#files + 1] = { path = path, what = f.what } end
    end
    if #files > 0 then
        ImGui.TextColored(0.52, 0.86, 0.62, 1, 'Its files')
        for fi, f in ipairs(files) do
            ImGui.PushID('ff' .. fi)
            if ImGui.SmallButton('Show') then
                if core.isDir(f.path) then core.openFolder(f.path) else core.showFile(f.path) end
            end
            ImGui.SameLine()
            ImGui.TextDisabled(esc(core.winPath(f.path) .. '  - ' .. f.what))
            ImGui.PopID()
        end
    end
    if prof.e3vars then
        ImGui.TextColored(0.52, 0.86, 0.62, 1, 'The E3 switches it uses')
        local keys = {}
        for k in pairs(prof.e3vars) do keys[#keys + 1] = k end
        table.sort(keys)
        for _, k in ipairs(keys) do ImGui.TextDisabled(esc('  ' .. k .. ' - ' .. prof.e3vars[k])) end
    end
    if prof.iniLines then
        ImGui.TextDisabled('The lines its setup writes into the E3 inis are left alone by E3 inis.')
    end
    for _, tip in ipairs(prof.tips or {}) do ImGui.TextWrapped(esc('- ' .. tip)) end
end

local function draw(ctx)
    local core = ctx.core
    st.cfg = ctx.cfg
    local P = lib(core, 'toolprofiles')
    if not P then ImGui.TextColored(0.96, 0.46, 0.46, 1, 'lib/toolprofiles.lua is missing.'); return end
    ImGui.TextWrapped(esc(string.format('The tools players use most, with their own commands explained. %d of the %d EQmanager knows are in your lua folder.',
        #st.list, #P.tools)))
    if ImGui.SmallButton('Look again##fv_r') then st.nextList = 0 end
    if st.msg ~= '' then ImGui.TextColored(0.52, 0.86, 0.62, 1, esc(st.msg)) end
    for i, e in ipairs(st.list) do
        local on = core.scriptRunning(e.tool.name)
        local label = string.format('%s  -  %s###fv_%s', core.withIcon(e.prof.icon or 'FA_CUBE', e.prof.title), on and 'running here' or 'not running here', e.prof.key)
        local flags = on and ((ImGuiTreeNodeFlags and ImGuiTreeNodeFlags.DefaultOpen) or 0) or 0
        if ImGui.CollapsingHeader(label, flags) then
            ImGui.PushID('fv' .. i)
            local ok, err = pcall(drawTool, core, P, e)
            if not ok then ImGui.TextColored(0.96, 0.46, 0.46, 1, esc(tostring(err))) end
            ImGui.PopID()
        end
    end
    if #st.missing > 0 and ImGui.CollapsingHeader(string.format('Other tools EQmanager knows (%d)###fv_missing', #st.missing)) then
        for _, prof in ipairs(st.missing) do
            ImGui.Text(esc(prof.title))
            ImGui.TextDisabled(esc('  ' .. prof.what))
            ImGui.TextDisabled(esc('  Put it in ' .. core.winPath(core.luaDir .. '/' .. prof.names[1]) .. ' and it shows here.'))
        end
    end
    ImGui.TextDisabled(esc('From: ' .. P.sources))
end

local function drawPopout(ctx, part)
    local core = ctx.core
    local P = lib(core, 'toolprofiles')
    local e = nil
    for _, x in ipairs(st.list) do if x.prof.key == part then e = x end end
    if not (P and e) then ImGui.TextDisabled('That tool is not in your lua folder any more.'); return end
    local on = core.scriptRunning(e.tool.name)
    ImGui.Text(esc(e.prof.title .. (on and '  - running' or '  - stopped')))
    ImGui.PushID('fvp_' .. part)
    startStop(core, e, true)
    local n = 0
    for _, cmd in ipairs(e.prof.quick or {}) do
        local needsRun = cmd:match('^/lua run ') ~= nil
        if not (needsRun and on) then
            if n % 3 ~= 0 then ImGui.SameLine() end
            n = n + 1
            if ImGui.SmallButton(cmd .. '##fq' .. n) then run(core, e.prof.key, cmd) end
        end
    end
    ImGui.PopID()
    if st.msg ~= '' then ImGui.TextDisabled(esc(st.msg)) end
end

return {
    id = 'favorites',
    label = 'Favorites',
    group = 'Tools',
    order = 5,
    version = '1.6',
    draw = draw,
    tick = tick,
    drawPopout = drawPopout,
}
