--[[
  Setup - the first-run wizard. It walks a new user through four steps:
    1. Find the folder with the E3 ini files.
    2. Pick which toons are in the group (and spot the ini suffix).
    3. Server name (optional).
    4. Save.
  Plain language throughout: this is the first thing a new user sees.

  The core shows ONLY this tab until setup is done (or until "Run setup
  again" is pressed in the Modules tab). After setup it shows a short
  summary of what was saved, with a button to run it again.
]]

local mq = require('mq')

local wiz = {
    step = 1,
    iniDir = '',
    files = {},
    suffix = '',
    picked = {},   -- toon name -> { on = bool, group = 1, class = '' }
    server = '',
    err = '',
    session = '',  -- 'first' or 'rerun'; resets the steps when it changes
}

local function trim(s) return (tostring(s or ''):gsub('^%s+', ''):gsub('%s+$', '')) end
local function esc(s) return (tostring(s or ''):gsub('%%', '%%%%')) end

-- List the .ini files in a folder. Tries the file-system library first,
-- falls back to the Windows dir command.
local function listIniFiles(dir)
    local files = {}
    local ok, lfs = pcall(require, 'lfs')
    if ok and type(lfs) == 'table' and lfs.dir then
        -- lfs.dir gives back the iterator AND its folder handle; the loop needs both
        local okDir, iter, obj = pcall(lfs.dir, dir)
        if okDir and iter then
            pcall(function()
                for name in iter, obj do
                    if name:lower():match('%.ini$') then files[#files + 1] = name end
                end
            end)
        end
    end
    if #files == 0 then
        local okPop, p = pcall(io.popen, 'dir /b "' .. dir .. '\\*.ini" 2>nul')
        if okPop and p then
            for line in p:lines() do
                line = trim(line)
                if line ~= '' then files[#files + 1] = line end
            end
            p:close()
        end
    end
    table.sort(files)
    return files
end

-- The bit every ini file shares at the end of its name, e.g. _MyServer in
-- Hero_MyServer.ini. Only trusted if it starts with _ or -, so two toons
-- whose names happen to end the same way do not fool it.
local function detectSuffix(files)
    if #files == 0 then return '' end
    -- the ending most files share (_MyServer), so a copy ("Name_MyServer (2).ini") or
    -- another file in the folder ("Name_MyServer_UI.ini") does not hide it
    local count, best, bestN = {}, '', 0
    for _, f in ipairs(files) do
        local base = f:gsub('%.[iI][nN][iI]$', '')
        local ending = base:match('^[^_%-%s]+([_%-][^_%-%s%(%)]+)$')
        if ending then
            count[ending] = (count[ending] or 0) + 1
            if count[ending] > bestN then best, bestN = ending, count[ending] end
        end
    end
    if bestN >= 2 or (bestN == 1 and #files == 1) then return best end
    return ''
end

local function toonName(base, suffix)
    if suffix ~= '' and base:sub(-#suffix) == suffix then
        return base:sub(1, #base - #suffix)
    end
    return base
end

-- (Re)read the folder: find the files, spot the suffix, build the tick list.
-- On a first run every toon is ticked; on a re-run, the ones already in the
-- group stay ticked.
local function refreshFiles(cfg)
    wiz.files = listIniFiles(wiz.iniDir)
    wiz.suffix = detectSuffix(wiz.files)
    local old = wiz.picked
    wiz.picked = {}
    local inRoster = {}
    for _, t in ipairs(cfg.roster or {}) do
        if t.name then inRoster[trim(t.name):lower()] = t end
    end
    for _, f in ipairs(wiz.files) do
        local base = f:gsub('%.[iI][nN][iI]$', '')
        local name = toonName(base, wiz.suffix)
        -- with an ending found, only Name<ending>.ini is a toon (copies and other files are skipped)
        local isToon = wiz.suffix == '' or (base:sub(-#wiz.suffix) == wiz.suffix and not name:find('[%s%(%)_]'))
        if not isToon then goto continue end
        local keep = old[name]
        local was = inRoster[name:lower()]
        -- keep what the user already ticked; otherwise tick what is already
        -- in the group; on a first run tick everything.
        local on
        if keep ~= nil then on = keep.on
        elseif was ~= nil then on = (was.enabled ~= false)
        else on = not cfg.setupDone end
        wiz.picked[name] = {
            on = on,
            group = (keep and keep.group) or (was and (was.group or 1)) or 1,
            class = (keep and keep.class) or (was and (was.class or '')) or '',
        }
        ::continue::
    end
    if #wiz.files == 0 then
        wiz.err = 'No ini files in that folder. Check the path and try again.'
    else
        wiz.err = ''
    end
end

local function beginSession(cfg, session)
    if wiz.session == session then return end
    wiz.session = session
    wiz.step = 1
    wiz.iniDir = (cfg.iniDir and trim(cfg.iniDir) ~= '') and cfg.iniDir
        or (mq.configDir .. '/e3 Bot Inis')
    wiz.server = cfg.server or ''
    wiz.err = ''
    refreshFiles(cfg)
end

local function drawStep1(cfg, core)
    ImGui.TextWrapped('Step 1 of 4 - where are your E3 settings files?')
    ImGui.TextWrapped('E3 keeps one settings file per character. They live in a folder called "e3 Bot Inis" inside your MacroQuest config folder. We have guessed the folder below - if it is right, press "Check this folder". If not, paste the right path.')
    ImGui.Separator()
    ImGui.SetNextItemWidth(420)
    wiz.iniDir = ImGui.InputText('Settings folder##inidir', wiz.iniDir)
    if ImGui.Button('Check this folder') then refreshFiles(cfg) end
    ImGui.SameLine()
    ImGui.TextDisabled(esc('Guessed: ' .. mq.configDir .. '/e3 Bot Inis'))
    if wiz.err ~= '' then
        ImGui.TextColored(0.96, 0.46, 0.46, 1, esc(wiz.err))
    elseif #wiz.files > 0 then
        ImGui.TextColored(0.52, 0.86, 0.62, 1, esc(string.format('Found %d settings files.', #wiz.files)))
    end
    ImGui.Separator()
    if ImGui.Button('Next >', 120, 0) and #wiz.files > 0 then wiz.step = 2 end
end

local function drawStep2(cfg, core)
    ImGui.TextWrapped('Step 2 of 4 - who is in your group?')
    ImGui.TextWrapped('These are the characters we found. Tick the ones you play. The group number and the class are labels for your own notes: the "My group" choice at the top of the window always means whoever is in your in-game group right now.')
    ImGui.Separator()
    ImGui.Text('The bit after each name in the file:')
    ImGui.SameLine()
    ImGui.SetNextItemWidth(140)
    local s = ImGui.InputText('##suffix', wiz.suffix)
    if s ~= wiz.suffix then
        wiz.suffix = s
        -- re-derive the toon names from the new suffix
        local old = wiz.picked
        wiz.picked = {}
        for _, f in ipairs(wiz.files) do
            local name = toonName(f:gsub('%.ini$', ''), wiz.suffix)
            wiz.picked[name] = old[name] or { on = true, group = 1, class = '' }
        end
    end
    ImGui.SameLine()
    ImGui.TextDisabled('(leave it blank if your files have no shared ending)')
    ImGui.Separator()
    for _, f in ipairs(wiz.files) do
        local name = toonName(f:gsub('%.ini$', ''), wiz.suffix)
        local p = wiz.picked[name]
        if p then
            ImGui.PushID('pick_' .. name)
            p.on = ImGui.Checkbox('##on', p.on)
            ImGui.SameLine()
            ImGui.Text(esc(name))
            ImGui.SameLine()
            ImGui.SetNextItemWidth(40)
            local g = ImGui.InputInt('Group##g', p.group)
            if g and g ~= p.group then p.group = math.max(1, math.min(9, g)) end
            ImGui.SameLine()
            ImGui.SetNextItemWidth(110)
            p.class = ImGui.InputText('Class (optional)##c', p.class)
            ImGui.PopID()
        end
    end
    ImGui.Separator()
    if ImGui.Button('< Back', 120, 0) then wiz.step = 1 end
    ImGui.SameLine()
    if ImGui.Button('Next >', 120, 0) then wiz.step = 3 end
end

local function drawStep3(cfg, core)
    ImGui.TextWrapped('Step 3 of 4 - which server do you play on?')
    ImGui.TextWrapped('Optional. It is only a label, so the window can show where you play. Leave it blank if you would rather not set it.')
    ImGui.Separator()
    ImGui.SetNextItemWidth(300)
    wiz.server = ImGui.InputText('Server##server', wiz.server)
    ImGui.Separator()
    if ImGui.Button('< Back', 120, 0) then wiz.step = 2 end
    ImGui.SameLine()
    if ImGui.Button('Next >', 120, 0) then wiz.step = 4 end
end

local function drawStep4(cfg, core)
    ImGui.TextWrapped('Step 4 of 4 - check it, then save.')
    ImGui.Separator()
    ImGui.Text(esc('Settings folder: ' .. wiz.iniDir))
    ImGui.Text(esc('File ending: ' .. (wiz.suffix ~= '' and wiz.suffix or '(none)')))
    ImGui.Text(esc('Server: ' .. (trim(wiz.server) ~= '' and wiz.server or '(not set)')))
    ImGui.Separator()
    ImGui.Text('Your group:')
    local count = 0
    for _, f in ipairs(wiz.files) do
        local name = toonName(f:gsub('%.ini$', ''), wiz.suffix)
        local p = wiz.picked[name]
        if p and p.on then
            count = count + 1
            local line = '  ' .. name
            if trim(p.class) ~= '' then line = line .. ' (' .. trim(p.class) .. ')' end
            line = line .. ' - group ' .. tostring(p.group)
            ImGui.Text(esc(line))
        end
    end
    if count == 0 then
        ImGui.TextColored(0.96, 0.78, 0.35, 1, 'No toons ticked - go back and tick at least one.')
    end
    ImGui.Separator()
    if ImGui.Button('< Back', 120, 0) then wiz.step = 3 end
    ImGui.SameLine()
    if cfg.setupDone then
        if ImGui.Button('Cancel', 120, 0) then
            core.closeSetup()
            core.log('Setup cancelled - nothing changed.')
        end
        ImGui.SameLine()
    end
    if ImGui.Button('Save and finish', 160, 0) and count > 0 then
        local roster = {}
        for _, f in ipairs(wiz.files) do
            local name = toonName(f:gsub('%.ini$', ''), wiz.suffix)
            local p = wiz.picked[name]
            if p and p.on then
                roster[#roster + 1] = {
                    name = name,
                    class = trim(p.class),
                    group = p.group or 1,
                    enabled = true,
                }
            end
        end
        cfg.iniDir = trim(wiz.iniDir)
        cfg.iniSuffix = trim(wiz.suffix)
        cfg.server = trim(wiz.server)
        cfg.roster = roster
        cfg.setupDone = true
        core.markDirty()
        core.save()
        core.closeSetup()
        core.log(string.format('Setup saved: %d toons, files in %s', #roster, cfg.iniDir))
    end
end

local function drawSummary(cfg, core)
    ImGui.TextWrapped('Setup is done. This is what the window knows about your group. Press "Run setup again" to change any of it.')
    if core.personalLoaded then
        ImGui.TextColored(0.96, 0.78, 0.35, 1, 'Your personal settings file is loaded - it sets the group, so change that file (not this wizard) if your group changes.')
    end
    ImGui.Separator()
    ImGui.Text(esc('Settings folder: ' .. (cfg.iniDir ~= '' and cfg.iniDir or '(not set)')))
    ImGui.Text(esc('File ending: ' .. (cfg.iniSuffix ~= '' and cfg.iniSuffix or '(none)')))
    ImGui.Text(esc('Server: ' .. (cfg.server ~= '' and cfg.server or '(not set)')))
    ImGui.Text(esc('Dump folder: ' .. core.winPath(core.dumpDir()) .. '  (change it in the Folders tab)'))
    -- how commands reach the other toons
    local nets, keys = { 'Auto', 'E3', 'DanNet', 'EQBC' }, { 'auto', 'e3', 'dannet', 'eqbc' }
    local cur = 1
    for i, k in ipairs(keys) do if (cfg.network or 'auto') == k then cur = i end end
    ImGui.SetNextItemWidth(120)
    local ni = ImGui.Combo('Talk to the other toons with##su_net', cur, nets, #nets)
    if type(ni) == 'number' and keys[ni] and ni ~= cur then cfg.network = keys[ni]; core.markDirty() end
    ImGui.SameLine()
    ImGui.TextDisabled(esc('using ' .. core.networkLabel() .. (((cfg.network or 'auto') == 'auto') and ' (found by itself)' or '')))
    ImGui.TextDisabled('Auto uses E3 when it answers, then DanNet, then EQBC.')
    ImGui.Separator()
    ImGui.Text('Your group:')
    for _, t in ipairs(cfg.roster or {}) do
        local line = '  ' .. t.name
        if t.class and trim(t.class) ~= '' then line = line .. ' (' .. trim(t.class) .. ')' end
        line = line .. ' - group ' .. tostring(t.group or 1)
        if t.note and trim(t.note) ~= '' then line = line .. ' - ' .. trim(t.note) end
        if t.enabled == false then line = line .. ' (parked)' end
        ImGui.Text(esc(line))
    end
    ImGui.Separator()
    if ImGui.Button('Run setup again') then core.openSetup() end
end

local function draw(ctx)
    local cfg, core = ctx.cfg, ctx.core
    if cfg.setupDone and not core.isSetupOpen() then
        drawSummary(cfg, core)
        return
    end
    beginSession(cfg, cfg.setupDone and 'rerun' or 'first')
    if wiz.step == 1 then drawStep1(cfg, core)
    elseif wiz.step == 2 then drawStep2(cfg, core)
    elseif wiz.step == 3 then drawStep3(cfg, core)
    else drawStep4(cfg, core) end
end

return {
    id = 'setup',
    group = 'Setup',
    label = 'Setup',
    order = 1,
    version = '1.6',
    draw = draw,
}
