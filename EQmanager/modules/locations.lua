--[[
  Locations - the folders EQmanager works with, in one list:
    EQ game folder, EQ logs, MacroQuest folder, lua, config, macros,
    MacroQuest logs, E3 character inis, E3 general settings, OneDrive, and
    the dump folder.
  Each is found by itself when it can be. If one is not found (or is wrong),
  type or paste the right folder and press "Use this". For the EQ game folder
  and the MacroQuest folder, "Look for it" searches your drives for
  eqgame.exe or MacroQuest.exe. The Folders tab's scan offers what it finds
  too. A folder you set here wins over what was found; "Use the one found"
  goes back.
]]

local st = { boxes = {}, msg = {}, search = nil, results = {} }

local function trim(s) return (tostring(s or ''):gsub('^%s+', ''):gsub('%s+$', '')) end
local function esc(s) return (tostring(s or ''):gsub('%%', '%%%%')) end

local function getLfs()
    local ok, lfs = pcall(require, 'lfs')
    if ok and type(lfs) == 'table' then return lfs end
    return nil
end

local SKIP = { ['windows'] = true, ['$recycle.bin'] = true, ['system volume information'] = true, ['appdata'] = true,
    ['programdata'] = true, ['node_modules'] = true, ['.git'] = true, ['winsxs'] = true, ['recovery'] = true }

-- Search a few likely places, a little at a time, for a folder holding `marker`.
local function newSearch(core, key, marker)
    local roots = {}
    local function add(p, depth)
        if p and core.isDir(p) then roots[#roots + 1] = { path = p, depth = 0, max = depth } end
    end
    -- the likeliest places first (searched deeper), then each drive
    for _, p in ipairs({ 'C:/EQ', 'C:/EQ stuff', 'C:/Games', 'C:/Program Files', 'C:/Program Files (x86)',
                         'C:/Users/Public', 'C:/Users/Public/Daybreak Game Company' }) do add(p, 4) end
    local home = os.getenv('USERPROFILE')
    if home then
        home = home:gsub('\\', '/')
        for _, sub in ipairs({ 'Desktop', 'Documents', 'Downloads', 'OneDrive', 'Games' }) do add(home .. '/' .. sub, 4) end
    end
    local od = os.getenv('OneDrive')
    if od then add((od:gsub('\\', '/')), 4) end
    for _, d in ipairs({ 'C', 'D', 'E', 'F', 'G' }) do add(d .. ':/', 3) end
    return { key = key, marker = marker:lower(), queue = roots, head = 1, tail = #roots, seen = {}, found = {}, looked = 0, done = false }
end

local function searchStep(core, S)
    local lfs = getLfs()
    if not (lfs and lfs.dir) then S.done = true; return end
    local t0 = os.clock()
    while not S.done and os.clock() - t0 < 0.012 do
        local cur = S.queue[S.head]
        if not cur then S.done = true; break end
        S.queue[S.head] = nil
        S.head = S.head + 1
        local k = cur.path:lower()
        if not S.seen[k] then
            S.seen[k] = true
            S.looked = S.looked + 1
            local ok, iter, obj = pcall(lfs.dir, cur.path)
            if ok and iter then
                pcall(function()
                    for name in iter, obj do
                        if name ~= '.' and name ~= '..' then
                            local low = name:lower()
                            local full = cur.path:gsub('/+$', '') .. '/' .. name
                            if low == S.marker then
                                if #S.found < 10 then S.found[#S.found + 1] = cur.path:gsub('/+$', '') end
                            elseif cur.depth < cur.max and not SKIP[low] and core.isDir(full) then
                                S.tail = S.tail + 1
                                S.queue[S.tail] = { path = full, depth = cur.depth + 1, max = cur.max }
                            end
                        end
                    end
                end)
            end
        end
        if S.looked > 20000 then S.done = true end
    end
end

local function tick(ctx)
    local S = st.search
    if S and not S.done then
        searchStep(ctx.core, S)
        if S.done then st.results[S.key] = S.found end
    end
end

local function statusText(info, L)
    if not info.path then return 'not found', 0.96, 0.46, 0.46 end
    if not info.exists then return 'folder missing', 0.96, 0.46, 0.46 end
    if L.marker and not info.ok then return 'no ' .. L.marker .. ' in it', 0.96, 0.78, 0.35 end
    if info.how == 'typed' then return 'set by you', 0.52, 0.86, 0.62 end
    return 'found', 0.52, 0.86, 0.62
end

local function drawRow(cfg, core, L)
    local info = core.pathInfo(L.key)
    local text, r, g, b = statusText(info, L)
    ImGui.Text(esc(L.label))
    ImGui.SameLine()
    ImGui.TextColored(r, g, b, 1, esc('(' .. text .. ')'))
    ImGui.SameLine()
    ImGui.TextDisabled(esc(info.path and core.winPath(info.path) or '-'))
    if info.exists then
        ImGui.SameLine()
        if ImGui.SmallButton('Open') then core.openFolder(info.path) end
    end
    if L.fixed then
        ImGui.TextDisabled(esc('      ' .. L.what))
        return
    end
    local box = st.boxes[L.key]
    if box == nil then box = info.path and core.winPath(info.path) or '' end
    ImGui.SetNextItemWidth(360)
    box = ImGui.InputText('##box', box) or box
    st.boxes[L.key] = box
    ImGui.SameLine()
    if ImGui.SmallButton('Use this') then
        local ok, err = core.setPath(L.key, box)
        st.msg[L.key] = ok and 'Set.' or tostring(err)
        if ok then st.boxes[L.key] = nil end
    end
    if info.how == 'typed' then
        ImGui.SameLine()
        if ImGui.SmallButton('Use the one found') then
            core.setPath(L.key, '')
            st.boxes[L.key] = nil
            st.msg[L.key] = 'Back to the folder EQmanager finds by itself.'
        end
    end
    if L.marker then
        ImGui.SameLine()
        local S = st.search
        if S and not S.done and S.key == L.key then
            ImGui.TextColored(0.96, 0.78, 0.35, 1, esc(string.format('looking... %d folders', S.looked)))
            ImGui.SameLine()
            if ImGui.SmallButton('Stop') then S.done = true; st.results[L.key] = S.found end
        elseif ImGui.SmallButton('Look for it') then
            st.search = newSearch(core, L.key, L.marker)
            st.results[L.key] = nil
        end
    end
    ImGui.TextDisabled(esc('      ' .. L.what))
    if st.msg[L.key] then ImGui.TextColored(0.52, 0.86, 0.62, 1, esc('      ' .. st.msg[L.key])) end
    local res = st.results[L.key]
    if res then
        if #res == 0 then
            ImGui.TextDisabled(esc('      Not found in the usual places - type the folder in the box.'))
        end
        for i, p in ipairs(res) do
            if ImGui.SmallButton('Use ' .. core.winPath(p) .. '##res' .. i) then
                local ok, err = core.setPath(L.key, p)
                st.msg[L.key] = ok and 'Set.' or tostring(err)
                st.results[L.key] = nil
                st.boxes[L.key] = nil
            end
        end
    end
end

local function draw(ctx)
    local cfg, core = ctx.cfg, ctx.core
    ImGui.TextWrapped('The folders EQmanager works with. Found ones are filled in by themselves. If one is not found or is wrong, paste the right folder and press "Use this".')
    ImGui.Separator()
    for i, L in ipairs(core.locations or {}) do
        ImGui.PushID('loc_' .. L.key)
        local ok, err = pcall(drawRow, cfg, core, L)
        if not ok then ImGui.TextColored(0.96, 0.46, 0.46, 1, esc(tostring(err))) end
        ImGui.PopID()
        if i < #(core.locations or {}) then ImGui.Separator() end
    end
    ImGui.Separator()
    ImGui.Text(esc('Dump folder'))
    ImGui.SameLine()
    ImGui.TextDisabled(esc(core.winPath(core.dumpDir()) .. '   (change it in Files > Folders)'))
end

return {
    id = 'locations',
    label = 'Locations',
    group = 'Files',
    order = 10,
    version = '1.3',
    draw = draw,
    tick = tick,
}
