--[[
  Skins - EverQuest's UI skins (folders in <EverQuest>\uifiles).
    - Every skin, how many files it changes, and which toons use it.
    - Load one now (/loadskin <name> 1), or put the default back.
    - Check one: every XML file is read to see it closes its tags, and every
      file its EQUI.xml lists is looked for - the usual reasons a skin fails.
    - Make a new skin: pick a name and a skin to start from, tick the windows
      you want to change, and EQmanager copies those files into a new folder.
      Anything you do not copy still comes from default, so a skin only needs
      the files it changes.
  Nothing here changes the default folder: patches put those files back.
]]

local st = {
    skins = nil, users = {}, global = nil, nextScan = 0, msg = '', err = '',
    open = {}, check = nil, results = {},
    newName = '', baseIdx = 1, pick = {}, withPics = false, withEqui = false,
}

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

local function scan(core)
    local root = core.path('uifiles')
    local skins = {}
    if root then
        for _, n in ipairs(core.listDir(root)) do
            local p = root .. '/' .. n
            if core.isDir(p) then
                local files = core.listDir(p)
                local xml, pics, equi = 0, 0, false
                for _, f in ipairs(files) do
                    local low = f:lower()
                    if low:match('%.xml$') then xml = xml + 1 end
                    if low:match('%.tga$') or low:match('%.dds$') then pics = pics + 1 end
                    if low == 'equi.xml' then equi = true end
                end
                skins[#skins + 1] = { name = n, path = p, files = files, xml = xml, pics = pics, equi = equi, isDefault = n:lower() == 'default' }
            end
        end
    end
    table.sort(skins, function(a, b)
        if a.isDefault ~= b.isDefault then return a.isDefault end
        return a.name:lower() < b.name:lower()
    end)
    st.skins = skins
    -- who uses what: each toon's UI file has a UISkin line
    local S = lib(core, 'socials')
    st.users = {}
    if S then
        for _, f in ipairs(S.uiFiles(core)) do
            local text = core.readFile(f.path, 400000)
            local skin = S.skinOf(text) or 'Default'
            local k = skin:lower()
            st.users[k] = st.users[k] or {}
            table.insert(st.users[k], f.name)
        end
    end
    -- eqclient.ini can set one skin for everyone
    st.global = nil
    local game = core.path('game')
    local text = game and core.readFile(game .. '/eqclient.ini', 400000)
    if text then
        local inDefaults = false
        for line in (text .. '\n'):gmatch('([^\n]*)\n') do
            line = line:gsub('\r', '')
            local sec = line:match('^%s*%[(.-)%]')
            if sec then
                inDefaults = sec:lower() == 'defaults'
            elseif inDefaults then
                local v = line:match('^%s*[Uu][Ii][Ss][Kk][Ii][Nn]%s*=%s*(.-)%s*$')
                if v then st.global = v end
            end
        end
    end
end

local function startCheck(core, skin)
    local list = {}
    for _, f in ipairs(skin.files) do
        if f:lower():match('%.xml$') then list[#list + 1] = f end
    end
    st.check = { skin = skin, list = list, i = 1, problems = {}, checked = 0 }
end

local function tick(ctx)
    local core = ctx.core
    local now = os.time()
    local root = core.path('uifiles')
    if root ~= st.lastRoot then st.lastRoot, st.nextScan = root, 0 end
    if now >= st.nextScan then
        st.nextScan = now + 60
        pcall(scan, core)
    end
    -- check one file per step so a big skin does not stall the game
    local c = st.check
    if c and c.i <= #c.list then
        local X = lib(core, 'xmlcheck')
        local f = c.list[c.i]
        c.i = c.i + 1
        local text = core.readFile(c.skin.path .. '/' .. f)
        if X and text then
            local ok, problem = X.check(text)
            c.checked = c.checked + 1
            if not ok then c.problems[#c.problems + 1] = f .. ': ' .. tostring(problem) end
            if f:lower() == 'equi.xml' then
                local default = root and (root .. '/default') or nil
                for _, inc in ipairs(X.includes(text)) do
                    local here = core.fileExists(c.skin.path .. '/' .. inc)
                    local there = default and core.fileExists(default .. '/' .. inc)
                    if not (here or there) then c.problems[#c.problems + 1] = 'EQUI.xml lists ' .. inc .. ', but it is not in this skin or in default.' end
                end
            end
        end
        if c.i > #c.list then
            st.results[c.skin.name:lower()] = { problems = c.problems, checked = c.checked, at = os.date('%H:%M') }
            st.check = nil
        end
    end
end

local function validName(n)
    n = trim(n)
    if n == '' then return false, 'Give the new skin a name.' end
    if n:find('[\\/:%*%?"<>|]') then return false, 'A skin name cannot have \\ / : * ? " < > or |.' end
    if n:find('%s') then return false, 'Use a name without spaces, so /loadskin can find it.' end
    if n:lower() == 'default' then return false, 'Default is EverQuest\'s own skin - pick another name.' end
    return true
end

local function makeSkin(core, base)
    local ok, why = validName(st.newName)
    if not ok then st.err = why; return end
    local root = core.path('uifiles')
    local dest = root .. '/' .. trim(st.newName)
    if core.isDir(dest) then st.err = 'A skin called ' .. trim(st.newName) .. ' already exists.'; return end
    local okD, err = core.ensureDir(dest)
    if not okD then st.err = 'Could not make the folder: ' .. tostring(err); return end
    local copied, failed = 0, {}
    for _, f in ipairs(base.files) do
        local low = f:lower()
        local want = st.pick[low]
            or (st.withPics and (low:match('%.tga$') or low:match('%.dds$')))
            or (st.withEqui and low == 'equi.xml')
        if want then
            if core.copyFile(base.path .. '/' .. f, dest .. '/' .. f) then copied = copied + 1 else failed[#failed + 1] = f end
        end
    end
    st.err = ''
    st.msg = string.format('Made the skin %s with %d files%s. Load it to see it, change the copies in its folder, and load it again.',
        trim(st.newName), copied, #failed > 0 and (' (could not copy: ' .. table.concat(failed, ', ') .. ')') or '')
    core.log('Made UI skin ' .. trim(st.newName))
    st.lastMade = trim(st.newName)
    st.newName, st.pick = '', {}
    st.nextScan = 0
end

local function drawNew(core, U)
    local skins = st.skins or {}
    if #skins == 0 then return end
    local names = {}
    for i, s in ipairs(skins) do names[i] = s.name end
    if st.baseIdx > #names then st.baseIdx = 1 end
    ImGui.SetNextItemWidth(160)
    st.newName = ImGui.InputText('New skin name##sk_name', st.newName) or st.newName
    ImGui.SameLine()
    ImGui.SetNextItemWidth(160)
    local bi = ImGui.Combo('Start from##sk_base', st.baseIdx, names, #names)
    if type(bi) == 'number' and names[bi] then
        if bi ~= st.baseIdx then st.pick = {} end
        st.baseIdx = bi
    end
    local base = skins[st.baseIdx]
    ImGui.TextWrapped('Tick the windows you want to change. Only those files are copied; the rest still come from default.')
    if ImGui.SmallButton('Tick them all##sk_all') then
        for _, f in ipairs(base.files) do
            local low = f:lower()
            if low:match('^equi_.*%.xml$') then st.pick[low] = true end
        end
    end
    ImGui.SameLine()
    if ImGui.SmallButton('Untick them all##sk_none') then st.pick = {} end
    local n = 0
    for _, f in ipairs(base.files) do
        local low = f:lower()
        if low:match('^equi_.*%.xml$') then
            n = n + 1
            if n > 1 and (n - 1) % 2 ~= 0 then ImGui.SameLine() end
            local label = (U and U.skinFileLabel(f)) or f
            local v = ImGui.Checkbox(f .. '##sk_pk' .. n, st.pick[low] == true)
            if type(v) == 'boolean' then st.pick[low] = v or nil end
            if ImGui.IsItemHovered() then ImGui.SetTooltip(esc(label)) end
        end
    end
    if n == 0 then ImGui.TextDisabled('That skin has no window files to copy.') end
    local v = ImGui.Checkbox('Also copy its pictures (.tga) - for a whole new look##sk_pics', st.withPics)
    if type(v) == 'boolean' then st.withPics = v end
    v = ImGui.Checkbox('Also copy EQUI.xml - only if you will add new window files##sk_equi', st.withEqui)
    if type(v) == 'boolean' then st.withEqui = v end
    if ImGui.Button('Make the new skin##sk_make') then makeSkin(core, base) end
    if st.lastMade then
        ImGui.SameLine()
        if ImGui.SmallButton('Load ' .. st.lastMade .. ' now##sk_loadnew') then core.runHere('/loadskin ' .. st.lastMade .. ' 1') end
    end
end

local function drawSkin(core, U, s, i)
    local users = st.users[s.name:lower()] or {}
    local line = s.name .. (s.isDefault and '  (EverQuest\'s own)' or '') ..
        string.format('  - %d XML files, %d pictures', s.xml, s.pics)
    ImGui.Text(esc(line))
    ImGui.TextDisabled(esc('     used by: ' .. (#users > 0 and table.concat(users, ', ') or 'nobody')))
    ImGui.PushID('skin' .. i)
    if ImGui.SmallButton('Load it now') then
        core.runHere('/loadskin ' .. s.name .. ' 1')
        st.msg = 'Loading ' .. s.name .. ' on this toon.'
    end
    if ImGui.IsItemHovered() then ImGui.SetTooltip(esc('/loadskin ' .. s.name .. ' 1 - on this toon only.')) end
    ImGui.SameLine()
    if ImGui.SmallButton('Open its folder') then core.openFolder(s.path) end
    ImGui.SameLine()
    if st.check and st.check.skin.name == s.name then
        ImGui.TextColored(0.96, 0.78, 0.35, 1, esc(string.format('checking %d of %d...', st.check.i - 1, #st.check.list)))
    elseif ImGui.SmallButton('Check it') then
        startCheck(core, s)
    end
    ImGui.SameLine()
    if ImGui.SmallButton('Its files') then st.open[s.name] = not st.open[s.name] end
    local r = st.results[s.name:lower()]
    if r then
        if #r.problems == 0 then
            ImGui.TextColored(0.52, 0.86, 0.62, 1, esc(string.format('     Checked %d files at %s - all close their tags.', r.checked, r.at)))
        else
            ImGui.TextColored(0.96, 0.78, 0.35, 1, esc(string.format('     Checked %d files at %s - %d problems:', r.checked, r.at, #r.problems)))
            for pi, p in ipairs(r.problems) do
                if pi > 30 then ImGui.TextDisabled('     ...'); break end
                ImGui.TextColored(0.96, 0.78, 0.35, 1, esc('       ' .. p))
            end
        end
    end
    if st.open[s.name] then
        local shown = 0
        for _, f in ipairs(s.files) do
            shown = shown + 1
            if shown > 200 then ImGui.TextDisabled('     ...'); break end
            local label = U and U.skinFileLabel(f)
            ImGui.TextDisabled(esc('     ' .. f .. (label and ('  - ' .. label) or '')))
        end
    end
    ImGui.PopID()
end

local function draw(ctx)
    local core = ctx.core
    local U = lib(core, 'uiknowledge')
    local root = core.path('uifiles')
    if not root or not core.isDir(root) then
        ImGui.TextWrapped(esc('No uifiles folder found (' .. core.winPath(root or 'the EQ game folder is not set') ..
            '). Set the EQ game folder in Files > Locations.'))
        return
    end
    ImGui.TextDisabled(esc(core.winPath(root)))
    ImGui.SameLine()
    if ImGui.SmallButton('Open##sk_root') then core.openFolder(root) end
    ImGui.SameLine()
    if ImGui.SmallButton('Look again##sk_r') then st.nextScan = 0 end
    if st.global and st.global:lower() ~= 'default' then
        ImGui.TextColored(0.96, 0.78, 0.35, 1, esc('eqclient.ini sets every toon to use the skin ' .. st.global ..
            '. Put Default there (UI > EQ settings) to let each toon pick its own.'))
    end
    if ImGui.Button('Put the default UI back (/loadskin default 1)##sk_def') then
        core.runHere('/loadskin default 1')
        st.msg = 'Loading the default UI on this toon.'
    end
    if ImGui.IsItemHovered() then ImGui.SetTooltip('The fix when a skin breaks or windows go missing.') end
    if st.err ~= '' then ImGui.TextColored(0.96, 0.46, 0.46, 1, esc(st.err)) end
    if st.msg ~= '' then ImGui.TextColored(0.52, 0.86, 0.62, 1, esc(st.msg)) end
    ImGui.Separator()
    if not st.skins then ImGui.TextDisabled('Looking...'); return end
    if #st.skins == 0 then ImGui.TextDisabled('No skins in that folder.') end
    for i, s in ipairs(st.skins) do
        local ok, err = pcall(drawSkin, core, U, s, i)
        if not ok then ImGui.TextColored(0.96, 0.46, 0.46, 1, esc(tostring(err))) end
        ImGui.Separator()
    end
    local open = (ImGuiTreeNodeFlags and ImGuiTreeNodeFlags.DefaultOpen) or 0
    if ImGui.CollapsingHeader('Make a new skin###sk_new', open) then
        ImGui.PushID('sk_new')
        local ok, err = pcall(drawNew, core, U)
        if not ok then ImGui.TextColored(0.96, 0.46, 0.46, 1, esc(tostring(err))) end
        ImGui.PopID()
    end
    if U and ImGui.CollapsingHeader('How skins work###sk_tips') then
        for _, t in ipairs(U.tips) do
            ImGui.TextColored(0.52, 0.86, 0.62, 1, esc(t.title))
            ImGui.TextWrapped(esc(t.text))
        end
    end
end

return {
    id = 'skins',
    label = 'Skins',
    group = 'UI',
    order = 10,
    version = '1.5',
    draw = draw,
    tick = tick,
}
