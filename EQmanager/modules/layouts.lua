--[[
  Layouts - each toon's UI file (UI_<Name>_<server>.ini in the EverQuest
  folder): where every window sits, its size, whether it is open, locked or
  fades, and which skin the toon uses.
    - Windows down the left with plain names; the chosen window's settings
      on the right, each explained, with buttons for on/off settings.
    - On the toon you are playing, open or close a window right now.
    - Copy a layout to other toons: the whole file, or only the windows.
    - "This toon's skin will not load": sets its skin back to Default.
  EverQuest writes a toon's UI file when it camps, so change or copy layouts
  for toons that are logged out, then log them in. Window positions belong to
  a screen size: copy between toons that play at the same size. Every save
  backs the old file up to <dump folder>\Backups\UI layouts first.
]]

local mq = require('mq')

local st = {
    files = {}, nextList = 0, sel = 1, docs = {}, secSel = {}, showOther = false, copyTo = {}, copyMode = 1,
    openNow = {}, nextOpen = 0, msg = '', err = '', search = '',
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

local function openDoc(core, I, path)
    local text = core.readFile(path)
    if not text then return { err = 'Could not read ' .. core.winPath(path) } end
    return { doc = I.parse(text), loadedTime = core.modTime(path), err = '', msg = '' }
end

local function changes(D)
    if not (D and D.doc and D.doc.dirty) then return 0 end
    return math.max(1, (D.doc.undo and #D.doc.undo) or 0)
end

local function save(core, I, entry, D, force)
    local now = core.modTime(entry.path)
    if not force and D.loadedTime and now and now ~= D.loadedTime then D.askOverwrite = true; return false end
    local ok, info = core.safeWrite(entry.path, I.serialize(D.doc), 'UI layouts')
    if not ok then D.err = tostring(info); return false end
    D.doc.undo, D.doc.dirty, D.doc.dirtyBase = {}, false, false
    D.loadedTime, D.askOverwrite, D.err = core.modTime(entry.path), false, ''
    D.msg = 'Saved' .. (info and ('. The copy from before is in ' .. core.winPath(info) .. '.') or '.') .. ' Log ' .. entry.name .. ' in to see it.'
    core.log('Saved the UI layout of ' .. entry.name)
    return true
end

-- the UISkin line, wherever it is
local function skinLine(I, doc)
    for i, ln in ipairs(doc.lines) do
        if ln.kind == 'entry' and ln.on and trim(ln.key):lower() == 'uiskin' then return i, ln end
    end
    return nil
end

-- Copy windows (sections that look like windows) from one doc into another
local function copyWindows(I, U, from, into)
    local n = 0
    for _, sec in ipairs(I.sections(from)) do
        if sec.name ~= '' and U.isWindowSection(from, I, sec) then
            local target = I.find(into, sec.name)
            if not target then
                I.snapshot(into)
                local last = into.lines[#into.lines]
                if last and last.term == '' then last.term = into.eol end
                into.nextId = (into.nextId or 0) + 1
                into.lines[#into.lines + 1] = { kind = 'section', name = sec.name, raw = '[' .. sec.name .. ']', term = into.eol, id = into.nextId }
                target = I.find(into, sec.name)
            end
            for _, i in ipairs(I.entries(from, sec)) do
                local ln = from.lines[i]
                local found = nil
                for _, j in ipairs(I.entries(into, target)) do
                    if into.lines[j].key == ln.key then found = j end
                end
                if found then
                    if into.lines[found].value ~= ln.value then I.setValue(into, found, ln.value) end
                else
                    local ents = I.entries(into, target)
                    I.insertAfter(into, ents[#ents] or target.first, ln.key, ln.value, true)
                    target = I.find(into, sec.name)
                end
            end
            n = n + 1
        end
    end
    return n
end

local function tick(ctx)
    local core = ctx.core
    local now = os.time()
    local game = core.path('game')
    if game ~= st.lastGame then st.lastGame, st.nextList, st.docs = game, 0, {} end
    if now >= st.nextList then
        st.nextList = now + 30
        local S = lib(core, 'socials')
        if S then st.files = S.uiFiles(core) end
        if st.sel > #st.files then st.sel = 1 end
    end
    -- which windows are open right now (only for the toon you are playing)
    if now >= st.nextOpen and st.wantOpen then
        st.nextOpen = now + 2
        st.openNow = {}
        for _, name in ipairs(st.wantOpen) do
            local ok, v = pcall(function() return mq.TLO.Window(name).Open() end)
            if ok then st.openNow[name] = v == true end
        end
    end
end

local function drawSettings(core, I, U, entry, D, sec, isMe)
    local doc = D.doc
    local label = U.windowLabel(sec.name)
    ImGui.Text(esc('[' .. sec.name .. ']' .. (label and ('  - ' .. label) or '')))
    if isMe and U.isWindowSection(doc, I, sec) then
        local open = st.openNow[sec.name]
        ImGui.TextDisabled(esc('Right now: ' .. ((open == true) and 'open' or ((open == false) and 'closed' or 'unknown'))))
        ImGui.SameLine()
        if ImGui.SmallButton('Open it now##ly_open') then
            pcall(function() mq.TLO.Window(sec.name).DoOpen() end)
            st.nextOpen = 0
        end
        ImGui.SameLine()
        if ImGui.SmallButton('Close it now##ly_close') then
            pcall(function() mq.TLO.Window(sec.name).DoClose() end)
            st.nextOpen = 0
        end
        if ImGui.IsItemHovered() then ImGui.SetTooltip('Opens or closes it in the game now. Not every window can be opened this way.') end
    end
    ImGui.Separator()
    for _, i in ipairs(I.entries(doc, sec)) do
        local ln = doc.lines[i]
        ImGui.PushID('lk' .. ln.id)
        local ok, err = pcall(function()
            local k = trim(ln.key)
            local know = U.windowKeys[k]
            ImGui.Text(esc(k))
            if ImGui.IsItemHovered() then
                ImGui.SetTooltip(esc(know and (know.what .. ((know.sure == false) and '  (check this)' or '')) or 'A setting EQmanager has no notes for.'))
            end
            ImGui.SameLine()
            if know and know.values then
                for vi, v in ipairs(know.values) do
                    local mark = (trim(ln.value) == v) and ('[' .. v .. ']') or v
                    if ImGui.SmallButton(mark .. '##v' .. vi) and trim(ln.value) ~= v then
                        local idx = I.indexOf(doc, ln.id)
                        if idx then I.setValue(doc, idx, v) end
                    end
                    ImGui.SameLine()
                end
                ImGui.TextDisabled(esc(know.what))
            else
                ImGui.SetNextItemWidth(120)
                local nv = ImGui.InputText('##val', ln.value)
                if type(nv) == 'string' and nv ~= ln.value then
                    local idx = I.indexOf(doc, ln.id)
                    if idx then I.setValue(doc, idx, nv, os.time()) end
                end
                if know then
                    ImGui.SameLine()
                    ImGui.TextDisabled(esc(know.what))
                end
            end
        end)
        if not ok then ImGui.TextColored(0.96, 0.46, 0.46, 1, esc(tostring(err))) end
        ImGui.PopID()
    end
end

local function drawCopy(core, I, U, entry, D)
    ImGui.TextWrapped('Copy this layout to toons that are logged out and play at the same screen size.')
    local modes = { 'Only the windows (where they sit, size, fading)', 'The whole file (windows, chat channels, skin - everything)' }
    ImGui.SetNextItemWidth(360)
    local mi = ImGui.Combo('##ly_mode', st.copyMode, modes, 2)
    if type(mi) == 'number' and modes[mi] then st.copyMode = mi end
    local any = false
    for i, f in ipairs(st.files) do
        if f.path ~= entry.path then
            any = true
            if (i - 1) % 4 ~= 0 then ImGui.SameLine() end
            local v = ImGui.Checkbox(f.name .. '##ly_cp' .. i, st.copyTo[f.path] == true)
            if type(v) == 'boolean' then st.copyTo[f.path] = v or nil end
        end
    end
    if not any then ImGui.TextDisabled('No other toons\' UI files found.'); return end
    if ImGui.SmallButton('Copy to the ticked toons##ly_docopy') then
        local done, failed = 0, {}
        local source = I.serialize(D.doc)
        for _, f in ipairs(st.files) do
            if st.copyTo[f.path] then
                local ok, info
                if st.copyMode == 2 then
                    ok, info = core.safeWrite(f.path, source, 'UI layouts')
                else
                    local T = openDoc(core, I, f.path)
                    if T.doc then
                        copyWindows(I, U, D.doc, T.doc)
                        ok, info = core.safeWrite(f.path, I.serialize(T.doc), 'UI layouts')
                    else
                        ok, info = false, T.err
                    end
                end
                if ok then done = done + 1 else failed[#failed + 1] = f.name .. ' (' .. tostring(info) .. ')' end
                st.docs[f.path] = nil
            end
        end
        st.msg = string.format('Copied to %d toon%s. Each one\'s old file is in Backups\\UI layouts.', done, done == 1 and '' or 's') ..
            (#failed > 0 and (' Failed: ' .. table.concat(failed, ', ')) or '')
        core.log(st.msg)
    end
end

local function draw(ctx)
    local cfg, core = ctx.cfg, ctx.core
    local I, U = lib(core, 'inifile'), lib(core, 'uiknowledge')
    if not (I and U) then ImGui.TextColored(0.96, 0.46, 0.46, 1, 'lib/inifile.lua or lib/uiknowledge.lua is missing.'); return end
    if #st.files == 0 then
        ImGui.TextWrapped(esc('No toon UI files (UI_<Name>_<server>.ini) found in the EQ game folder (' ..
            core.winPath(core.path('game') or 'not set') .. '). Set it in Files > Locations.'))
        if ImGui.SmallButton('Look again##ly_r0') then st.nextList = 0 end
        return
    end
    local names = {}
    for i, f in ipairs(st.files) do
        local D = st.docs[f.path]
        names[i] = f.name .. '  (' .. f.server .. ')' .. ((changes(D) > 0) and '  (unsaved)' or '')
    end
    ImGui.SetNextItemWidth(240)
    local ns = ImGui.Combo('Toon##ly_pick', st.sel, names, #names)
    if type(ns) == 'number' and st.files[ns] then st.sel = ns end
    ImGui.SameLine()
    if ImGui.SmallButton('Look again##ly_r') then st.nextList = 0; st.docs = {} end
    local entry = st.files[st.sel]
    if not entry then return end
    ImGui.SameLine()
    if ImGui.SmallButton('Show it in Explorer##ly_show') then core.showFile(entry.path) end
    local D = st.docs[entry.path]
    if not D then D = openDoc(core, I, entry.path); st.docs[entry.path] = D end
    if not D.doc then ImGui.TextColored(0.96, 0.46, 0.46, 1, esc(D.err or 'Could not read it.')); return end
    local doc = D.doc
    local isMe = entry.name:lower() == core.me():lower()
    if isMe then
        ImGui.TextColored(0.96, 0.78, 0.35, 1, esc('You are playing ' .. entry.name .. ': EverQuest will write its own layout over this file when you camp. ' ..
            'Use the open/close buttons for now, or change it from another toon while this one is logged out.'))
    else
        ImGui.TextDisabled(esc('Change ' .. entry.name .. '\'s layout while it is logged out, then log it in.'))
    end

    -- skin line
    local si, sln = skinLine(I, doc)
    ImGui.Text(esc('Skin: ' .. (sln and trim(sln.value) or 'Default (no UISkin line)')))
    if sln and trim(sln.value):lower() ~= 'default' then
        ImGui.SameLine()
        if ImGui.SmallButton('This toon\'s skin will not load: use Default##ly_fixskin') then
            I.setValue(doc, si, 'Default')
            D.msg = 'Skin set to Default - press Save.'
        end
    end

    -- save bar
    local n = changes(D)
    if n > 0 then ImGui.TextColored(0.96, 0.78, 0.35, 1, esc(string.format('%d unsaved change%s', n, n == 1 and '' or 's'))) else ImGui.TextDisabled('No unsaved changes.') end
    ImGui.SameLine()
    if ImGui.SmallButton('Save##ly_save') then save(core, I, entry, D) end
    ImGui.SameLine()
    if ImGui.SmallButton('Undo##ly_undo') then I.undo(doc) end
    ImGui.SameLine()
    if ImGui.SmallButton('Discard changes##ly_discard') then st.docs[entry.path] = openDoc(core, I, entry.path); return end
    if D.askOverwrite then
        ImGui.TextColored(0.96, 0.78, 0.35, 1, 'This file changed on disk after you opened it (the game may have saved it).')
        if ImGui.SmallButton('Save mine over it##ly_force') then save(core, I, entry, D, true) end
        ImGui.SameLine()
        if ImGui.SmallButton('Load the new one##ly_reload') then st.docs[entry.path] = openDoc(core, I, entry.path); return end
    end
    if D.err ~= '' then ImGui.TextColored(0.96, 0.46, 0.46, 1, esc(D.err)) end
    if D.msg ~= '' then ImGui.TextColored(0.52, 0.86, 0.62, 1, esc(D.msg)) end
    if st.msg ~= '' then ImGui.TextColored(0.52, 0.86, 0.62, 1, esc(st.msg)) end

    -- windows on the left, settings on the right
    local secs = I.sections(doc)
    local windows, other = {}, {}
    for _, sec in ipairs(secs) do
        if sec.name ~= '' then
            if U.isWindowSection(doc, I, sec) then windows[#windows + 1] = sec else other[#other + 1] = sec end
        end
    end
    if isMe then
        st.wantOpen = {}
        for _, sec in ipairs(windows) do st.wantOpen[#st.wantOpen + 1] = sec.name end
    else
        st.wantOpen = nil
    end
    local selName = st.secSel[entry.path]
    local selSec = nil
    for _, sec in ipairs(secs) do if sec.name == selName then selSec = sec end end
    if not selSec then selSec = windows[1] or other[1] end
    local flags = ((ImGuiTableFlags and ImGuiTableFlags.Resizable) or 0) + ((ImGuiTableFlags and ImGuiTableFlags.BordersInnerV) or 0)
    if ImGui.BeginTable('ly_layout', 2, flags) then
        pcall(ImGui.TableSetupColumn, 'Windows', (ImGuiTableColumnFlags and ImGuiTableColumnFlags.WidthFixed) or 0, 220)
        pcall(ImGui.TableSetupColumn, 'Settings', (ImGuiTableColumnFlags and ImGuiTableColumnFlags.WidthStretch) or 0)
        ImGui.TableNextRow()
        ImGui.TableNextColumn()
        local ok, err = pcall(function()
            ImGui.SetNextItemWidth(200)
            st.search = ImGui.InputText('##ly_search', st.search) or st.search
            if ImGui.IsItemHovered() then ImGui.SetTooltip('Find a window by name.') end
            local needle = trim(st.search):lower()
            for wi, sec in ipairs(windows) do
                local label = U.windowLabel(sec.name)
                local text = (label or sec.name)
                if needle == '' or (sec.name .. ' ' .. (label or '')):lower():find(needle, 1, true) then
                    local shown = st.openNow[sec.name]
                    local mark = (shown == true) and ' *' or ''
                    if ImGui.Selectable(text .. mark .. '##w' .. wi, selSec and sec.name == selSec.name) then
                        st.secSel[entry.path] = sec.name
                        selSec = sec
                    end
                    if ImGui.IsItemHovered() then ImGui.SetTooltip(esc('[' .. sec.name .. ']')) end
                end
            end
            local v = ImGui.Checkbox('Other sections##ly_other', st.showOther)
            if type(v) == 'boolean' then st.showOther = v end
            if st.showOther then
                for oi, sec in ipairs(other) do
                    if ImGui.Selectable(sec.name .. '##o' .. oi, selSec and sec.name == selSec.name) then
                        st.secSel[entry.path] = sec.name
                        selSec = sec
                    end
                end
            end
        end)
        if not ok then ImGui.TextColored(0.96, 0.46, 0.46, 1, esc(tostring(err))) end
        ImGui.TableNextColumn()
        if selSec then
            local ok2, err2 = pcall(drawSettings, core, I, U, entry, D, selSec, isMe)
            if not ok2 then ImGui.TextColored(0.96, 0.46, 0.46, 1, esc(tostring(err2))) end
        end
        ImGui.EndTable()
    end
    if ImGui.CollapsingHeader('Copy this layout to other toons###ly_copy') then
        ImGui.PushID('ly_copy')
        local ok, err = pcall(drawCopy, core, I, U, entry, D)
        if not ok then ImGui.TextColored(0.96, 0.46, 0.46, 1, esc(tostring(err))) end
        ImGui.PopID()
    end
    ImGui.TextDisabled(esc(string.format('%d windows, %d other sections. A * marks windows open right now.', #windows, #other)))
end

return {
    id = 'layouts',
    label = 'Layouts',
    group = 'UI',
    order = 20,
    version = '1.5',
    draw = draw,
    tick = tick,
}
