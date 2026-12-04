--[[
  EQ settings - eqclient.ini, EverQuest's own settings file (one for every
  game window, in the EverQuest folder): skin for everyone, screen size,
  frame rates, view distance, sound, models, chat text size and colours,
  key bindings.
    - Sections down the left, settings on the right, each explained
      (RedGuides' EverQuest docs), with buttons where it is on/off.
    - "UI and screen" shows only the settings that change how the UI looks.
    - Suggestions for boxing (frame rate in the background, sound...), each
      with a button to set it.
  Every game window reads this file when it starts and writes it when it
  closes. So a change shows in game windows started after you save - and a
  window that closes later can write its own settings back. EQmanager
  remembers the changes you saved and offers to put them back if that
  happens. Every save backs the old file up to <dump folder>\Backups\EQ settings.
]]

local st = { D = nil, sec = nil, uiOnly = false, search = '', msg = '', err = '' }

local SUGGEST = {
    { section = 'Options', key = 'MaxBGFPS', value = '20', why = 'Background game windows draw at most 20 frames a second - the bots use far less of the PC.' },
    { section = 'Options', key = 'MaxFPS', value = '60', why = 'The window you play in stays smooth without working the PC harder than the screen can show.' },
    { section = 'Defaults', key = 'Sound', value = '0', why = 'No sound from any game window (turn it back on with 1). Many boxers play with sound off.' },
    { section = 'Defaults', key = 'UISkin', value = 'Default', why = 'Each toon uses its own skin (set per toon in UI > Skins and Layouts).' },
    { section = 'Defaults', key = 'AllLuclinPcModelsOff', value = '1', why = 'Old, simpler models for every race - lighter on the PC in busy zones.' },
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

local function path(core)
    local game = core.path('game')
    return game and (game .. '/eqclient.ini') or nil
end

local function load(core, I)
    local p = path(core)
    local text = p and core.readFile(p)
    if not text then
        st.D = { path = p, err = 'eqclient.ini not found in the EQ game folder (' .. core.winPath(core.path('game') or 'not set') .. ').' }
        return
    end
    st.D = { doc = I.parse(text), loadedTime = core.modTime(p), path = p, err = '' }
end

local function find(I, doc, section, key)
    local sec = I.find(doc, section)
    if not sec then return nil end
    for _, i in ipairs(I.entries(doc, sec)) do
        local ln = doc.lines[i]
        if ln.on and trim(ln.key):lower() == key:lower() then return i, ln end
    end
    return nil
end

local function setOrAdd(I, doc, section, key, value)
    local i = find(I, doc, section, key)
    if i then
        if doc.lines[i].value ~= value then I.setValue(doc, i, value) end
        return
    end
    local sec = I.find(doc, section)
    if not sec then
        I.snapshot(doc)
        local last = doc.lines[#doc.lines]
        if last and last.term == '' then last.term = doc.eol end
        doc.nextId = (doc.nextId or 0) + 1
        doc.lines[#doc.lines + 1] = { kind = 'section', name = section, raw = '[' .. section .. ']', term = doc.eol, id = doc.nextId }
        sec = I.find(doc, section)
    end
    local ents = I.entries(doc, sec)
    I.insertAfter(doc, ents[#ents] or sec.first, key, value, true)
end

-- the changes you saved, remembered so they can be put back
local function wanted(cfg)
    if type(cfg.eqclientWanted) ~= 'table' then cfg.eqclientWanted = {} end
    return cfg.eqclientWanted
end

local function rememberChanges(cfg, I, before, after)
    local W = wanted(cfg)
    local old = {}
    for _, sec in ipairs(I.sections(before)) do
        for _, i in ipairs(I.entries(before, sec)) do
            local ln = before.lines[i]
            old[sec.name:lower() .. '|' .. trim(ln.key):lower()] = ln.value
        end
    end
    for _, sec in ipairs(I.sections(after)) do
        for _, i in ipairs(I.entries(after, sec)) do
            local ln = after.lines[i]
            local k = sec.name:lower() .. '|' .. trim(ln.key):lower()
            if ln.on and old[k] ~= ln.value then W[k] = { section = sec.name, key = trim(ln.key), value = ln.value } end
        end
    end
end

local function missingWanted(cfg, I, doc)
    local out = {}
    for _, w in pairs(wanted(cfg)) do
        local _, ln = find(I, doc, w.section, w.key)
        if not ln or ln.value ~= w.value then out[#out + 1] = w end
    end
    table.sort(out, function(a, b) return (a.section .. a.key) < (b.section .. b.key) end)
    return out
end

local function save(cfg, core, I, force)
    local D = st.D
    local now = core.modTime(D.path)
    if not force and D.loadedTime and now and now ~= D.loadedTime then D.askOverwrite = true; return false end
    local beforeText = core.readFile(D.path) or ''
    local ok, info = core.safeWrite(D.path, I.serialize(D.doc), 'EQ settings')
    if not ok then D.err = tostring(info); return false end
    rememberChanges(cfg, I, I.parse(beforeText), D.doc)
    core.markDirty()
    D.doc.undo, D.doc.dirty, D.doc.dirtyBase = {}, false, false
    D.loadedTime, D.askOverwrite, D.err = core.modTime(D.path), false, ''
    st.msg = 'Saved. Game windows started from now on use it.' .. (info and (' The copy from before is in ' .. core.winPath(info)) or '')
    core.log('Saved eqclient.ini')
    return true
end

local function explain(U, section, key)
    local S = U.eqclient[section]
    local k = S and S.keys and S.keys[key]
    if k then return k end
    for _, p in ipairs(U.eqclientPatterns) do
        if tostring(key):match(p.pattern) then return { what = p.what } end
    end
    return nil
end

local function drawLines(cfg, core, I, U, sec)
    local doc = st.D.doc
    local S = U.eqclient[sec.name]
    ImGui.Text(esc('[' .. sec.name .. ']'))
    if S then ImGui.TextWrapped(esc(S.what)) end
    ImGui.Separator()
    local needle = trim(st.search):lower()
    local shown = 0
    for _, i in ipairs(I.entries(doc, sec)) do
        local ln = doc.lines[i]
        local k = trim(ln.key)
        local know = explain(U, sec.name, k)
        local okUi = (not st.uiOnly) or (know and know.ui)
        local okSearch = needle == '' or (k .. ' ' .. ln.value .. ' ' .. (know and know.what or '')):lower():find(needle, 1, true)
        if okUi and okSearch then
            shown = shown + 1
            if shown > 300 then ImGui.TextDisabled('Showing 300 - search to find the rest.'); break end
            ImGui.PushID('ec' .. ln.id)
            local ok, err = pcall(function()
                ImGui.Text(esc(k))
                if ImGui.IsItemHovered() then
                    ImGui.SetTooltip(esc(know and (know.what .. ((know.sure == false) and '  (check this)' or '') .. (know.tip and ('  Tip: ' .. know.tip) or '')) or 'A setting EQmanager has no notes for.'))
                end
                ImGui.SameLine()
                if know and know.values then
                    for vi, v in ipairs(know.values) do
                        local mark = (trim(ln.value):upper() == v:upper()) and ('[' .. v .. ']') or v
                        if ImGui.SmallButton(mark .. '##v' .. vi) and trim(ln.value):upper() ~= v:upper() then
                            local idx = I.indexOf(doc, ln.id)
                            if idx then I.setValue(doc, idx, v) end
                        end
                        ImGui.SameLine()
                    end
                else
                    ImGui.SetNextItemWidth(140)
                    local nv = ImGui.InputText('##val', ln.value)
                    if type(nv) == 'string' and nv ~= ln.value then
                        local idx = I.indexOf(doc, ln.id)
                        if idx then I.setValue(doc, idx, nv, os.time()) end
                    end
                    ImGui.SameLine()
                end
                if know then ImGui.TextDisabled(esc(know.what)) else ImGui.NewLine() end
            end)
            if not ok then ImGui.TextColored(0.96, 0.46, 0.46, 1, esc(tostring(err))) end
            ImGui.PopID()
        end
    end
    if shown == 0 then ImGui.TextDisabled('Nothing to show with that search or filter.') end
end

local function draw(ctx)
    local cfg, core = ctx.cfg, ctx.core
    local I, U = lib(core, 'inifile'), lib(core, 'uiknowledge')
    if not (I and U) then ImGui.TextColored(0.96, 0.46, 0.46, 1, 'lib/inifile.lua or lib/uiknowledge.lua is missing.'); return end
    local p = path(core)
    if st.D == nil or st.D.path ~= p then load(core, I) end   -- first time, or the game folder changed
    local D = st.D
    if D.err ~= '' and not D.doc then
        ImGui.TextWrapped(esc(D.err .. ' Set the game folder in Files > Locations.'))
        if ImGui.SmallButton('Look again##es_r0') then st.D = nil end
        return
    end
    local doc = D.doc
    ImGui.TextDisabled(esc(core.winPath(D.path)))
    ImGui.SameLine()
    if ImGui.SmallButton('Show it in Explorer##es_show') then core.showFile(D.path) end
    ImGui.TextWrapped('Every game window reads this file when it starts and writes it when it closes: a change shows in windows started after you save.')

    -- changes that a closing window wrote over
    local missing = missingWanted(cfg, I, doc)
    if #missing > 0 then
        local names = {}
        for i, w in ipairs(missing) do if i <= 6 then names[#names + 1] = w.key .. '=' .. w.value end end
        ImGui.TextColored(0.96, 0.78, 0.35, 1, esc(string.format('%d change%s you saved %s not in the file now (a game window that closed wrote its own): %s',
            #missing, #missing == 1 and '' or 's', #missing == 1 and 'is' or 'are', table.concat(names, ', '))))
        if ImGui.SmallButton('Put them back##es_putback') then
            for _, w in ipairs(missing) do setOrAdd(I, doc, w.section, w.key, w.value) end
            save(cfg, core, I, true)
        end
        ImGui.SameLine()
        if ImGui.SmallButton('Forget them##es_forget') then
            for _, w in ipairs(missing) do wanted(cfg)[w.section:lower() .. '|' .. w.key:lower()] = nil end
            core.markDirty()
        end
    end

    -- save bar
    local n = (doc.dirty and math.max(1, #(doc.undo or {}))) or 0
    if n > 0 then ImGui.TextColored(0.96, 0.78, 0.35, 1, esc(string.format('%d unsaved change%s', n, n == 1 and '' or 's'))) else ImGui.TextDisabled('No unsaved changes.') end
    ImGui.SameLine()
    if ImGui.SmallButton('Save##es_save') then save(cfg, core, I) end
    ImGui.SameLine()
    if ImGui.SmallButton('Undo##es_undo') then I.undo(doc) end
    ImGui.SameLine()
    if ImGui.SmallButton('Discard changes##es_discard') then load(core, I); return end
    if D.askOverwrite then
        ImGui.TextColored(0.96, 0.78, 0.35, 1, 'A game window wrote this file after you opened it.')
        if ImGui.SmallButton('Save mine over it##es_force') then save(cfg, core, I, true) end
        ImGui.SameLine()
        if ImGui.SmallButton('Load the new one##es_reload') then load(core, I); return end
    end
    if D.err ~= '' then ImGui.TextColored(0.96, 0.46, 0.46, 1, esc(D.err)) end
    if st.msg ~= '' then ImGui.TextColored(0.52, 0.86, 0.62, 1, esc(st.msg)) end

    -- suggestions
    if ImGui.CollapsingHeader('Suggestions###es_suggest') then
        for i, sg in ipairs(SUGGEST) do
            local _, ln = find(I, doc, sg.section, sg.key)
            local cur = ln and ln.value or '(not set)'
            ImGui.PushID('sg' .. i)
            if cur ~= sg.value then
                if ImGui.SmallButton('Set it') then setOrAdd(I, doc, sg.section, sg.key, sg.value) end
                ImGui.SameLine()
            else
                ImGui.TextDisabled('(set)')
                ImGui.SameLine()
            end
            ImGui.Text(esc(sg.key .. '=' .. sg.value .. '  (now ' .. cur .. ')'))
            ImGui.TextDisabled(esc('      ' .. sg.why))
            ImGui.PopID()
        end
        ImGui.TextDisabled('Suggestions only - press Save to keep any you set.')
    end

    ImGui.SetNextItemWidth(200)
    st.search = ImGui.InputText('Search##es_search', st.search) or st.search
    ImGui.SameLine()
    local v = ImGui.Checkbox('UI and screen only##es_ui', st.uiOnly)
    if type(v) == 'boolean' then st.uiOnly = v end

    local secs = {}
    for _, sec in ipairs(I.sections(doc)) do if sec.name ~= '' then secs[#secs + 1] = sec end end
    local sel = nil
    for _, sec in ipairs(secs) do if sec.name == st.sec then sel = sec end end
    if not sel then
        for _, sec in ipairs(secs) do if sec.name == 'Defaults' then sel = sec end end
        sel = sel or secs[1]
    end
    local flags = ((ImGuiTableFlags and ImGuiTableFlags.Resizable) or 0) + ((ImGuiTableFlags and ImGuiTableFlags.BordersInnerV) or 0)
    if ImGui.BeginTable('es_layout', 2, flags) then
        pcall(ImGui.TableSetupColumn, 'Sections', (ImGuiTableColumnFlags and ImGuiTableColumnFlags.WidthFixed) or 0, 150)
        pcall(ImGui.TableSetupColumn, 'Settings', (ImGuiTableColumnFlags and ImGuiTableColumnFlags.WidthStretch) or 0)
        ImGui.TableNextRow()
        ImGui.TableNextColumn()
        for si, sec in ipairs(secs) do
            local count = #I.entries(doc, sec)
            if ImGui.Selectable(string.format('%s (%d)##es_sec%d', sec.name, count, si), sel and sec.name == sel.name) then
                st.sec = sec.name
                sel = sec
            end
            local S = U.eqclient[sec.name]
            if S and ImGui.IsItemHovered() then ImGui.SetTooltip(esc(S.what)) end
        end
        ImGui.TableNextColumn()
        if sel then
            local ok, err = pcall(drawLines, cfg, core, I, U, sel)
            if not ok then ImGui.TextColored(0.96, 0.46, 0.46, 1, esc(tostring(err))) end
        end
        ImGui.EndTable()
    end
    ImGui.TextDisabled(esc('Notes from: ' .. U.sources))
end

return {
    id = 'eqsettings',
    label = 'EQ settings',
    group = 'UI',
    order = 30,
    version = '1.5',
    draw = draw,
}
