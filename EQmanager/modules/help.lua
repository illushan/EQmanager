--[[
  Help - everything EQmanager knows, in one searchable place:
    - commands: E3 (sending to toons, moving, fighting, utility), EverQuest,
      MacroQuest - each with what it does and an example;
    - variables for hotkeys and commands (${Target.ID}, %T ...);
    - hotkey tips (socials, /pause, ButtonMaster);
    - every E3 ini section, setting and /Tag|value, explained.
  Buttons on each command: Run (on this toon, when it needs nothing filled in),
  Box (into Play > Commands to change first), Hotkey (into the social you have
  open in Hotkeys > Socials). Pop out any command group as a little window.
  Lines marked "check this" are guesses or only seen in other players' inis.
]]

local st = { search = '', msg = '' }

local function trim(s) return (tostring(s or ''):gsub('^%s+', ''):gsub('%s+$', '')) end
local function esc(s) return (tostring(s or ''):gsub('%%', '%%%%')) end

local UK = nil
local function uiKnow(core)
    if UK == nil then
        local f = loadfile(core.scriptDir .. '/lib/uiknowledge.lua')
        local ok, m = false, nil
        if f then ok, m = pcall(f) end
        UK = (ok and type(m) == 'table') and m or false
    end
    return UK or nil
end

local K = nil
local function know(core)
    if K == nil then
        local f = loadfile(core.scriptDir .. '/lib/knowledge.lua')
        local ok, m = false, nil
        if f then ok, m = pcall(f) end
        K = (ok and type(m) == 'table') and m or false
    end
    return K or nil
end

local function matches(needle, ...)
    if needle == '' then return true end
    for _, t in ipairs({ ... }) do
        if tostring(t or ''):lower():find(needle, 1, true) then return true end
    end
    return false
end

local function drawCommand(core, c, id)
    ImGui.PushID(id)
    local ok, err = pcall(function()
        if c.run then
            if ImGui.SmallButton('Run') then
                core.runHere(c.cmd)
                st.msg = 'Ran: ' .. c.cmd
            end
            if ImGui.IsItemHovered() then ImGui.SetTooltip('Run it on this toon now.') end
            ImGui.SameLine()
        end
        if ImGui.SmallButton('Box') then
            core.shared.cmdbox = c.example or c.cmd
            st.msg = 'Put in Play > Commands: ' .. (c.example or c.cmd)
        end
        if ImGui.IsItemHovered() then ImGui.SetTooltip('Put it in the Commands box to change and run or send.') end
        ImGui.SameLine()
        if ImGui.SmallButton('Hotkey') then
            core.shared.hotkeyAppend = c.example or c.cmd
            st.msg = 'Sent to the social you have open in Hotkeys > Socials.'
        end
        if ImGui.IsItemHovered() then ImGui.SetTooltip('Add it to the social you are editing (Hotkeys > Socials).') end
        ImGui.SameLine()
        if ImGui.SmallButton('Copy') then
            local okC = pcall(function() ImGui.SetClipboardText(c.example or c.cmd) end)
            st.msg = okC and ('Copied: ' .. (c.example or c.cmd)) or 'Could not use the clipboard here.'
        end
        if ImGui.IsItemHovered() then ImGui.SetTooltip('Copy it, to paste into a hotkey, a ButtonMaster button or chat.') end
        ImGui.SameLine()
        ImGui.Text(esc(c.cmd))
        ImGui.SameLine()
        ImGui.TextDisabled(esc('- ' .. c.what))
        if c.example and c.example ~= c.cmd then ImGui.TextDisabled(esc('        e.g. ' .. c.example)) end
    end)
    if not ok then ImGui.TextColored(0.96, 0.46, 0.46, 1, esc(tostring(err))) end
    ImGui.PopID()
end

local function draw(ctx)
    local core = ctx.core
    local K = know(core)
    if not K then
        ImGui.TextColored(0.96, 0.46, 0.46, 1, 'lib/knowledge.lua is missing - copy the whole EQmanager folder again.')
        return
    end
    ImGui.SetNextItemWidth(260)
    st.search = ImGui.InputText('Search##help_search', st.search) or st.search
    ImGui.SameLine()
    ImGui.TextDisabled('a command, a setting, a tag, a word')
    if st.msg ~= '' then ImGui.TextColored(0.52, 0.86, 0.62, 1, esc(st.msg)) end
    local needle = trim(st.search):lower()
    local open = (needle ~= '' and ImGuiTreeNodeFlags and ImGuiTreeNodeFlags.DefaultOpen) or 0

    -- commands, a header per group
    for ci, cat in ipairs(K.commands) do
        local items = {}
        for _, c in ipairs(cat.items) do
            if matches(needle, c.cmd, c.what, c.example, cat.cat) then items[#items + 1] = c end
        end
        if #items > 0 and ImGui.CollapsingHeader(string.format('%s (%d)###help_cat%d', cat.cat, #items, ci), open) then
            core.popoutButton('help', 'cat' .. ci, cat.cat)
            for i, c in ipairs(items) do drawCommand(core, c, 'c' .. ci .. '_' .. i) end
        end
    end

    -- variables
    local vars = {}
    for _, v in ipairs(K.variables) do
        if matches(needle, v.name, v.what) then vars[#vars + 1] = v end
    end
    if #vars > 0 and ImGui.CollapsingHeader(string.format('Variables for hotkeys and commands (%d)###help_vars', #vars), open) then
        for i, v in ipairs(vars) do
            ImGui.PushID('v' .. i)
            if ImGui.SmallButton('Box') then core.shared.cmdbox = '/echo ' .. v.name; st.msg = 'Put /echo ' .. v.name .. ' in the Commands box.' end
            ImGui.SameLine()
            if ImGui.SmallButton('Hotkey') then core.shared.hotkeyAppend = v.name; st.msg = 'Sent ' .. v.name .. ' to the social you have open.' end
            ImGui.SameLine()
            ImGui.Text(esc(v.name))
            ImGui.SameLine()
            ImGui.TextDisabled(esc('- ' .. v.what))
            ImGui.PopID()
        end
    end

    -- hotkey tips
    local tips = {}
    for _, t in ipairs(K.tips) do
        if matches(needle, t.title, t.text) then tips[#tips + 1] = t end
    end
    if #tips > 0 and ImGui.CollapsingHeader(string.format('Hotkey tips (%d)###help_tips', #tips), open) then
        for _, t in ipairs(tips) do
            ImGui.TextColored(0.52, 0.86, 0.62, 1, esc(t.title))
            ImGui.TextWrapped(esc(t.text))
        end
    end

    -- E3 ini sections and their settings
    local secs = {}
    for _, sec in ipairs(K.sections) do
        local hit = matches(needle, sec.name, sec.what)
        local keys = {}
        for _, k in ipairs(sec.keys or {}) do
            if hit or matches(needle, k.key, k.what) then keys[#keys + 1] = k end
        end
        if hit or #keys > 0 then secs[#secs + 1] = { sec = sec, keys = keys } end
    end
    if #secs > 0 and ImGui.CollapsingHeader(string.format('E3 ini sections and settings (%d)###help_secs', #secs), open) then
        for _, x in ipairs(secs) do
            local sec = x.sec
            ImGui.TextColored(0.52, 0.86, 0.62, 1, esc('[' .. sec.name .. ']' .. ((sec.sure == false) and '  (check this)' or '')))
            ImGui.TextWrapped(esc(sec.what))
            for _, k in ipairs(x.keys) do
                local extra = ''
                if k.default then extra = extra .. '  default ' .. k.default end
                if k.values then extra = extra .. '  (' .. table.concat(k.values, ' / ') .. ')' end
                ImGui.Text(esc('   ' .. k.key .. '=' .. extra .. ((k.sure == false) and '  (check this)' or '')))
                ImGui.TextDisabled(esc('      ' .. k.what))
            end
            if sec.tags then ImGui.TextDisabled(esc('   Tags: /' .. table.concat(sec.tags, '  /'))) end
        end
    end

    -- E3 ini tags
    local tags = {}
    for name, t in pairs(K.tags) do
        if matches(needle, name, t.what, t.example) then tags[#tags + 1] = { name = name, t = t } end
    end
    table.sort(tags, function(a, b) return a.name:lower() < b.name:lower() end)
    if #tags > 0 and ImGui.CollapsingHeader(string.format('E3 ini tags (the /Tag|value parts) (%d)###help_tags', #tags), open) then
        for _, x in ipairs(tags) do
            ImGui.Text(esc('/' .. x.name .. (x.t.flag and '' or ('|' .. tostring(x.t.value or 'value'))) .. ((x.t.sure == false) and '  (check this)' or '')))
            ImGui.TextDisabled(esc('      ' .. x.t.what .. '  e.g. ' .. x.t.example))
        end
    end
    -- the favorite tools' own commands (lib/toolprofiles.lua)
    local tpf = loadfile(core.scriptDir .. '/lib/toolprofiles.lua')
    local okTP, TP = false, nil
    if tpf then okTP, TP = pcall(tpf) end
    if okTP and type(TP) == 'table' then
        local rows = {}
        for _, prof in ipairs(TP.tools) do
            for _, g in ipairs(prof.groups or {}) do
                for _, it in ipairs(g.items) do
                    if matches(needle, it[1], it[2], prof.title, g.title) then
                        rows[#rows + 1] = { cmd = it[1], what = prof.title .. ': ' .. it[2] .. (it.ask and ('  (type the ' .. it.ask .. ')') or ''), run = (not it.ask) and (g.when ~= 'stopped') }
                    end
                end
            end
        end
        if #rows > 0 and ImGui.CollapsingHeader(string.format('Favorite tools\' commands (%d)###help_fav', #rows), open) then
            for i, c in ipairs(rows) do
                if i > 200 then ImGui.TextDisabled('Search to see more.'); break end
                drawCommand(core, c, 'hf' .. i)
            end
            ImGui.TextDisabled('Each tool, with start and stop, is in Tools > Favorites.')
        end
    end
    -- the UI: eqclient.ini, window settings, UI tips
    local U = uiKnow(core)
    if U then
        local rows = {}
        for secName, S in pairs(U.eqclient) do
            for key, k in pairs(S.keys or {}) do
                if matches(needle, key, k.what, secName) then rows[#rows + 1] = { sec = secName, key = key, k = k } end
            end
        end
        table.sort(rows, function(a, b) return (a.sec .. a.key) < (b.sec .. b.key) end)
        if #rows > 0 and ImGui.CollapsingHeader(string.format('EverQuest settings (eqclient.ini) (%d)###help_eqc', #rows), open) then
            for _, r in ipairs(rows) do
                ImGui.Text(esc('[' .. r.sec .. '] ' .. r.key .. ((r.k.sure == false) and '  (check this)' or '')))
                ImGui.TextDisabled(esc('      ' .. r.k.what .. (r.k.tip and ('  Tip: ' .. r.k.tip) or '')))
            end
            ImGui.TextDisabled('Change these in UI > EQ settings.')
        end
        local wrows = {}
        for key, k in pairs(U.windowKeys) do
            if matches(needle, key, k.what) then wrows[#wrows + 1] = { key = key, k = k } end
        end
        table.sort(wrows, function(a, b) return a.key < b.key end)
        if #wrows > 0 and ImGui.CollapsingHeader(string.format('Window settings (each toon\'s UI file) (%d)###help_win', #wrows), open) then
            for _, r in ipairs(wrows) do
                ImGui.Text(esc(r.key .. ((r.k.sure == false) and '  (check this)' or '')))
                ImGui.TextDisabled(esc('      ' .. r.k.what))
            end
            ImGui.TextDisabled('Change these in UI > Layouts.')
        end
        local utips = {}
        for _, t in ipairs(U.tips) do
            if matches(needle, t.title, t.text) then utips[#utips + 1] = t end
        end
        if #utips > 0 and ImGui.CollapsingHeader(string.format('UI tips (%d)###help_uitips', #utips), open) then
            for _, t in ipairs(utips) do
                ImGui.TextColored(0.52, 0.86, 0.62, 1, esc(t.title))
                ImGui.TextWrapped(esc(t.text))
            end
        end
    end
    ImGui.Separator()
    ImGui.TextDisabled(esc('From: ' .. K.sources .. (U and (' ' .. U.sources) or '')))
end

-- A popped-out command group: Run buttons for the ones that need nothing filled in.
local function drawPopout(ctx, part)
    local core = ctx.core
    local K = know(core)
    local ci = tonumber(tostring(part):match('^cat(%d+)$'))
    local cat = K and ci and K.commands[ci]
    if not cat then ImGui.TextDisabled('Nothing to show.'); return end
    local shown = 0
    for i, c in ipairs(cat.items) do
        if c.run then
            if shown % 3 ~= 0 then ImGui.SameLine() end
            shown = shown + 1
            if ImGui.SmallButton(c.cmd .. '##hp' .. i) then core.runHere(c.cmd) end
            if ImGui.IsItemHovered() then ImGui.SetTooltip(esc(c.what)) end
        end
    end
    if shown == 0 then ImGui.TextDisabled('These all need a name or number filled in - use the Help tab.') end
end

return {
    id = 'help',
    label = 'Help',
    group = 'Help',
    order = 10,
    version = '1.6',
    draw = draw,
    drawPopout = drawPopout,
}
