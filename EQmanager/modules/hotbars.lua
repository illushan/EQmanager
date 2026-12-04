--[[
  Hotbars - what is on each toon's EverQuest hotbars, read from its settings
  file ([HotButtons...] sections). Socials show by name and where they are
  (page and button), so you can see which social a hotbar key runs.
  It only reads: to put a social on a hotbar, open the Actions window in game
  (Ctrl+A), Socials tab, and drag the social onto the bar.
]]

local st = { files = {}, nextList = 0, sel = 1, cache = {} }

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

local function tick(ctx)
    local now = os.time()
    local game = ctx.core.path('game')
    if game ~= st.lastGame then st.lastGame, st.nextList = game, 0 end   -- the folder changed: look now
    if now >= st.nextList then
        st.nextList = now + 30
        local S = lib(ctx.core, 'socials')
        if S then st.files = S.charFiles(ctx.core) end
        if st.sel > #st.files then st.sel = 1 end
        st.cache = {}
    end
end

local function draw(ctx)
    local core = ctx.core
    local I, S = lib(core, 'inifile'), lib(core, 'socials')
    if not (I and S) then ImGui.TextColored(0.96, 0.46, 0.46, 1, 'lib/socials.lua is missing.'); return end
    if #st.files == 0 then
        ImGui.TextWrapped('No toon settings files found in the EQ game folder. Set it in Files > Locations.')
        return
    end
    local names = {}
    for i, f in ipairs(st.files) do names[i] = f.name .. '  (' .. f.server .. ')' end
    ImGui.SetNextItemWidth(220)
    local ns = ImGui.Combo('Toon##hb_pick', st.sel, names, #names)
    if type(ns) == 'number' and st.files[ns] then st.sel = ns end
    ImGui.SameLine()
    if ImGui.SmallButton('Look again##hb_r') then st.nextList = 0 end
    local entry = st.files[st.sel]
    if not entry then return end
    local C = st.cache[entry.path]
    if not C then
        local text = core.readFile(entry.path)
        C = { bars = {}, doc = nil }
        if text then
            C.doc = I.parse(text)
            C.bars = S.hotbars(I, C.doc)
        end
        st.cache[entry.path] = C
    end
    ImGui.TextWrapped('To put a social on a hotbar: in game open the Actions window (Ctrl+A), Socials tab, and drag it onto the bar. This list only reads.')
    if #C.bars == 0 then
        ImGui.TextDisabled('No hotbar buttons found in this toon\'s file.')
        return
    end
    local lastSec = nil
    for i, h in ipairs(C.bars) do
        if h.section ~= lastSec then
            ImGui.Separator()
            ImGui.Text(esc('[' .. h.section .. ']'))
            lastSec = h.section
        end
        local what = h.kind and ('type ' .. h.kind .. ' (the game\'s own code)') or 'other'
        local line = string.format('  Page %d button %d: %s', h.page, h.button, h.label ~= '' and h.label or '(no name)')
        if h.kind == 'E' and h.socialPage then
            local s = C.doc and S.get(I, C.doc, h.socialPage, h.socialButton)
            line = line .. string.format('  - social, page %d button %d', h.socialPage, h.socialButton)
            if s and trim(s.name) ~= '' then line = line .. ' (' .. trim(s.name) .. ')' end
        else
            line = line .. '  - ' .. what
        end
        ImGui.Text(esc(line))
        if ImGui.IsItemHovered() then ImGui.SetTooltip(esc(h.raw)) end
        if i >= 300 then ImGui.TextDisabled('...'); break end
    end
    ImGui.TextDisabled('The kind letters (E, S, P...) are read from the file; E is a social. Hover a line to see it as saved.')
end

return {
    id = 'hotbars',
    label = 'Hotbars',
    group = 'Hotkeys',
    order = 20,
    version = '1.4',
    draw = draw,
    tick = tick,
}
