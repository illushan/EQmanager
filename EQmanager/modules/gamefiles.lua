--[[
  Game files - every EverQuest file and folder that holds your UI, your toons'
  settings and the game's own settings, in plain words, with where each one is
  changed in EQmanager and a Show button for Explorer.
  "Back up every toon's files now" copies eqclient.ini and each toon's
  UI_, settings and loot files to <dump folder>\Backups\EQ files (each copy
  replaces the one from the last backup) - worth doing before big UI changes.
]]

local st = { list = nil, nextScan = 0, msg = '' }

local function trim(s) return (tostring(s or ''):gsub('^%s+', ''):gsub('%s+$', '')) end
local function esc(s) return (tostring(s or ''):gsub('%%', '%%%%')) end

local KINDS = {
    { pattern = '^eqclient%.ini$', what = 'EverQuest\'s own settings, shared by every game window: screen size, frame rates, sound, key bindings.', where = 'UI > EQ settings' },
    { pattern = '^ui_%a+_.+%.ini$', what = 'One toon\'s window layout and skin (and its chat channels).', where = 'UI > Layouts' },
    { pattern = '^lf_an_', what = 'One toon\'s advanced-loot "always keep" list.' },
    { pattern = '^lf_nvr_', what = 'One toon\'s advanced-loot "never keep" list.' },
    { pattern = '^%a+_.+%.ini$', what = 'One toon\'s settings: socials, hotbars, blocked buffs, spell sets.', where = 'Hotkeys > Socials, Hotbars' },
    { pattern = '^eqls', what = 'Login screen settings.' },
    { pattern = '^eqgame%.exe$', what = 'The game itself.' },
}
local FOLDERS = {
    { name = 'uifiles', what = 'UI skins: one folder per skin; default is EverQuest\'s own.', where = 'UI > Skins' },
    { name = 'Logs', what = 'Chat and combat logs (eqlog_<Name>_<server>.txt), written while logging is on (/log on).' },
    { name = 'maps', what = 'Map files for the in-game map.' },
    { name = 'userdata', what = 'More per-toon files, such as audio triggers (AT_default_<Name>_<server>.ini).' },
    { name = 'Resources', what = 'Game resources, including Memory.ini (graphics memory tuning).' },
    { name = 'AudioTriggers', what = 'Sound files for audio triggers.' },
}

local function kindOf(name)
    local low = name:lower()
    for _, k in ipairs(KINDS) do
        if low:match(k.pattern) then return k end
    end
    return nil
end

local function scan(core)
    local game = core.path('game')
    local out = { files = {}, folders = {}, game = game }
    if not game then return out end
    for _, f in ipairs(core.listDir(game)) do
        local p = game .. '/' .. f
        if core.isDir(p) then
            for _, d in ipairs(FOLDERS) do
                if d.name:lower() == f:lower() then out.folders[#out.folders + 1] = { name = f, path = p, info = d } end
            end
        else
            local k = kindOf(f)
            if k then out.files[#out.files + 1] = { name = f, path = p, info = k } end
        end
    end
    return out
end

local function backupAll(core)
    local L = st.list
    if not (L and L.game) then return 0 end
    local dir = core.dumpDir() .. '/Backups/EQ files'
    if not core.ensureDir(dir) then st.msg = 'Could not make ' .. core.winPath(dir); return 0 end
    local n = 0
    for _, f in ipairs(L.files) do
        if not f.name:lower():match('%.exe$') and core.copyFile(f.path, dir .. '/' .. f.name) then n = n + 1 end
    end
    return n
end

local function tick(ctx)
    local now = os.time()
    local game = ctx.core.path('game')
    if game ~= st.lastGame then st.lastGame, st.nextScan = game, 0 end
    if now >= st.nextScan then
        st.nextScan = now + 60
        st.list = scan(ctx.core)
    end
end

local function draw(ctx)
    local core = ctx.core
    local L = st.list
    if not L then ImGui.TextDisabled('Looking...'); return end
    if not L.game then
        ImGui.TextWrapped('The EQ game folder is not set - set it in Files > Locations.')
        return
    end
    ImGui.TextDisabled(esc(core.winPath(L.game)))
    ImGui.SameLine()
    if ImGui.SmallButton('Open##gf_open') then core.openFolder(L.game) end
    ImGui.SameLine()
    if ImGui.SmallButton('Look again##gf_r') then st.nextScan = 0 end
    if ImGui.Button('Back up every toon\'s files now##gf_backup') then
        local n = backupAll(core)
        st.msg = string.format('Copied %d files to %s.', n, core.winPath(core.dumpDir() .. '/Backups/EQ files'))
        core.log(st.msg)
    end
    if ImGui.IsItemHovered() then ImGui.SetTooltip('eqclient.ini and every toon\'s UI, settings and loot files. Each copy replaces the one from the last backup.') end
    if st.msg ~= '' then ImGui.TextColored(0.52, 0.86, 0.62, 1, esc(st.msg)) end
    ImGui.TextWrapped('EverQuest writes these files itself: eqclient.ini when a game window closes, a toon\'s own files when it camps. Change them for toons that are logged out.')
    local open = (ImGuiTreeNodeFlags and ImGuiTreeNodeFlags.DefaultOpen) or 0
    if ImGui.CollapsingHeader(string.format('Folders (%d)###gf_folders', #L.folders), open) then
        for i, d in ipairs(L.folders) do
            ImGui.PushID('gfd' .. i)
            if ImGui.SmallButton('Open') then core.openFolder(d.path) end
            ImGui.SameLine()
            ImGui.Text(esc(d.name .. '\\'))
            ImGui.SameLine()
            ImGui.TextDisabled(esc('- ' .. d.info.what .. (d.info.where and ('  (' .. d.info.where .. ')') or '')))
            ImGui.PopID()
        end
    end
    if ImGui.CollapsingHeader(string.format('Files (%d)###gf_files', #L.files), open) then
        local shown = 0
        for i, f in ipairs(L.files) do
            shown = shown + 1
            if shown > 250 then ImGui.TextDisabled('...'); break end
            ImGui.PushID('gff' .. i)
            if ImGui.SmallButton('Show') then core.showFile(f.path) end
            ImGui.SameLine()
            ImGui.Text(esc(f.name))
            if ImGui.IsItemHovered() then ImGui.SetTooltip(esc(f.info.what .. (f.info.where and ('  Changed in: ' .. f.info.where) or ''))) end
            ImGui.SameLine()
            ImGui.TextDisabled(esc('- ' .. f.info.what))
            ImGui.PopID()
        end
    end
end

return {
    id = 'gamefiles',
    label = 'Game files',
    group = 'UI',
    order = 40,
    version = '1.5',
    draw = draw,
    tick = tick,
}
