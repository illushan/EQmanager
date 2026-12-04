-- lib/inipanel.lua : the ini editor panel EQmanager's tabs use (E3 inis, tool settings).
--   - The file stays exactly as it is except the lines you change: its BOM and
--     Windows line endings are kept (lib/inifile.lua does this).
--   - A line is switched off with ';' in front - nothing is ever deleted.
--   - Before every save the old file is copied to <dump folder>\Backups\...,
--     and the save is read back to check it.
--   - If the file changed on disk after you opened it (E3, another tool, or
--     you in Notepad++), Save stops and asks first.
--   - Lines the caller marks as protected are shown but cannot be changed.
local P = {}

local function trim(s) return (tostring(s or ''):gsub('^%s+', ''):gsub('%s+$', '')) end
local function esc(s) return (tostring(s or ''):gsub('%%', '%%%%')) end

local I = nil
local function lib(core)
    if not I then
        local f = loadfile(core.scriptDir .. '/lib/inifile.lua')
        local ok, m = false, nil
        if f then ok, m = pcall(f) end
        I = (ok and type(m) == 'table') and m or false
    end
    return I or nil
end

-- opts: { backupWhere = 'E3 inis', protected = function(line, sectionName) return reason or nil end,
--         saveAndLabel = 'Save and reload E3 on X', afterSave = function() end }
function P.new(core, path, opts)
    local st = {
        path = path, opts = opts or {}, search = '', showOff = true, showNotes = false,
        msg = '', err = '', addSection = 1, addKey = '', addValue = '', askOverwrite = false,
    }
    P.load(st, core)
    return st
end

function P.load(st, core)
    local Ilib = lib(core)
    st.err, st.msg, st.askOverwrite = '', '', false
    if not Ilib then st.err = 'lib/inifile.lua is missing.'; st.doc = nil; return end
    local text = core.readFile(st.path)
    if not text then st.err = 'Could not read ' .. core.winPath(st.path); st.doc = nil; return end
    st.doc = Ilib.parse(text)
    st.loadedTime = core.modTime(st.path)
end

function P.changes(st)
    if not (st.doc and st.doc.dirty) then return 0 end
    return math.max(1, (st.doc.undo and #st.doc.undo) or 0)
end

function P.isDirty(st) return P.changes(st) > 0 end

function P.save(st, core, force)
    local Ilib = lib(core)
    if not (Ilib and st.doc) then return false end
    local now = core.modTime(st.path)
    if not force and st.loadedTime and now and now ~= st.loadedTime then
        st.askOverwrite = true
        return false
    end
    local ok, info = core.safeWrite(st.path, Ilib.serialize(st.doc), st.opts.backupWhere)
    if not ok then
        st.err = tostring(info)
        return false
    end
    st.doc.undo, st.doc.dirty, st.doc.dirtyBase = {}, false, false
    st.loadedTime = core.modTime(st.path)
    st.askOverwrite, st.err = false, ''
    st.msg = 'Saved at ' .. os.date('%H:%M:%S') .. (info and ('. The copy from before is in ' .. core.winPath(info)) or '.')
    core.log('Saved ' .. core.winPath(st.path))
    return true
end

-- Put back the copy saved just before the last save.
function P.restore(st, core)
    local _, backup = core.backupFor(st.path, st.opts.backupWhere)
    local text = core.readFile(backup)
    if not text then
        st.err = 'There is no copy from before a save yet.'
        return false
    end
    local f = io.open(st.path, 'wb')
    if not f then st.err = 'Could not write ' .. core.winPath(st.path); return false end
    f:write(text)
    f:close()
    P.load(st, core)
    st.msg = 'Put back the copy from before your last save.'
    core.log('Restored ' .. core.winPath(st.path))
    return true
end

local function drawEntry(st, core, Ilib, ln, secName)
    if not st.showOff and not ln.on then return end
    local why = st.opts.protected and st.opts.protected(ln, secName)
    ImGui.PushID('ln' .. tostring(ln.id))
    local ok, err = pcall(function()
        if why then
            ImGui.TextDisabled(esc((ln.on and '' or ';') .. ln.key .. '=' .. ln.value))
            ImGui.SameLine()
            ImGui.TextDisabled(esc('  (left alone: ' .. why .. ')'))
            return
        end
        local v = ImGui.Checkbox('##on', ln.on)
        if type(v) == 'boolean' and v ~= ln.on then
            local i = Ilib.indexOf(st.doc, ln.id)
            if i then Ilib.toggle(st.doc, i) end
        end
        if ImGui.IsItemHovered() then
            ImGui.SetTooltip(ln.on and 'On. Untick to switch this line off: it gets a ; in front, nothing is deleted.'
                or 'Switched off (;). Tick to switch it back on.')
        end
        ImGui.SameLine()
        if ln.on then ImGui.Text(esc(ln.key .. ' =')) else ImGui.TextDisabled(esc(';' .. ln.key .. ' =')) end
        ImGui.SameLine()
        ImGui.SetNextItemWidth(-1)
        local nv = ImGui.InputText('##val', ln.value)
        if type(nv) == 'string' and nv ~= ln.value then
            local i = Ilib.indexOf(st.doc, ln.id)
            if i then Ilib.setValue(st.doc, i, nv, os.time()) end
        end
    end)
    if not ok then ImGui.TextColored(0.96, 0.46, 0.46, 1, esc(tostring(err))) end
    ImGui.PopID()
end

local function drawLine(st, core, Ilib, ln, secName)
    if ln.kind == 'entry' then
        drawEntry(st, core, Ilib, ln, secName)
    elseif ln.kind == 'comment' and st.showNotes then
        ImGui.TextDisabled(esc(ln.raw))
    end
end

function P.draw(st, core)
    local Ilib = lib(core)
    if st.err ~= '' then ImGui.TextColored(0.96, 0.46, 0.46, 1, esc(st.err)) end
    if not (Ilib and st.doc) then
        if ImGui.SmallButton('Try reading it again##ip_retry') then P.load(st, core) end
        return
    end
    local doc = st.doc

    -- save bar
    local n = P.changes(st)
    if n > 0 then
        ImGui.TextColored(0.96, 0.78, 0.35, 1, esc(string.format('%d unsaved change%s', n, n == 1 and '' or 's')))
    else
        ImGui.TextDisabled('No unsaved changes.')
    end
    ImGui.SameLine()
    if ImGui.SmallButton('Save##ip_save') then P.save(st, core) end
    if st.opts.saveAndLabel then
        ImGui.SameLine()
        if ImGui.SmallButton(st.opts.saveAndLabel .. '##ip_saveand') then
            if P.save(st, core) and st.opts.afterSave then pcall(st.opts.afterSave) end
        end
    end
    ImGui.SameLine()
    if ImGui.SmallButton('Undo##ip_undo') then Ilib.undo(doc) end
    ImGui.SameLine()
    if ImGui.SmallButton('Discard changes##ip_discard') then P.load(st, core) end
    local _, backup = core.backupFor(st.path, st.opts.backupWhere)
    if core.fileExists(backup) then
        ImGui.SameLine()
        if ImGui.SmallButton('Put back the copy from before my last save##ip_restore') then P.restore(st, core) end
    end
    if st.askOverwrite then
        ImGui.TextColored(0.96, 0.78, 0.35, 1, 'This file changed on disk after you opened it (E3, another tool, or Notepad++).')
        if ImGui.SmallButton('Save mine over it##ip_force') then P.save(st, core, true) end
        ImGui.SameLine()
        if ImGui.SmallButton('Load the new one (drops my changes)##ip_reload') then P.load(st, core) end
    end
    if st.msg ~= '' then ImGui.TextColored(0.52, 0.86, 0.62, 1, esc(st.msg)) end

    -- filters
    ImGui.SetNextItemWidth(200)
    st.search = ImGui.InputText('Search##ip_search', st.search) or st.search
    ImGui.SameLine()
    local v = ImGui.Checkbox('Switched-off lines##ip_off', st.showOff)
    if type(v) == 'boolean' then st.showOff = v end
    ImGui.SameLine()
    v = ImGui.Checkbox('Notes (;comments)##ip_notes', st.showNotes)
    if type(v) == 'boolean' then st.showNotes = v end

    local secs = Ilib.sections(doc)
    local needle = trim(st.search):lower()
    if needle ~= '' then
        local found = 0
        for _, sec in ipairs(secs) do
            for i = math.max(1, sec.first), sec.last do
                local ln = doc.lines[i]
                if ln and ln.kind == 'entry' and (ln.key .. '=' .. ln.value):lower():find(needle, 1, true) then
                    found = found + 1
                    if found <= 200 then
                        ImGui.TextDisabled(esc('[' .. (sec.name ~= '' and sec.name or 'top') .. ']'))
                        ImGui.SameLine()
                        drawLine(st, core, Ilib, ln, sec.name)
                    end
                end
            end
        end
        if found == 0 then ImGui.TextDisabled('Nothing matches.') end
        if found > 200 then ImGui.TextDisabled(esc(string.format('Showing 200 of %d matches.', found))) end
    else
        for si, sec in ipairs(secs) do
            local count = 0
            for i = math.max(1, sec.first), sec.last do
                local ln = doc.lines[i]
                if ln and ln.kind == 'entry' then count = count + 1 end
            end
            if sec.name ~= '' or count > 0 then
                local title = (sec.name ~= '' and ('[' .. sec.name .. ']') or '(top of the file)')
                if ImGui.CollapsingHeader(string.format('%s  (%d)###ipsec_%d_%s', title, count, si, sec.name)) then
                    for i = math.max(1, sec.first), sec.last do
                        local ln = doc.lines[i]
                        if ln then drawLine(st, core, Ilib, ln, sec.name) end
                    end
                end
            end
        end
    end

    -- add a line
    if ImGui.CollapsingHeader('Add a line###ip_add') then
        local names = {}
        local list = {}
        for _, sec in ipairs(secs) do
            if sec.name ~= '' then names[#names + 1] = sec.name; list[#list + 1] = sec end
        end
        if #names == 0 then
            ImGui.TextDisabled('This file has no [sections] to add to.')
        else
            if st.addSection > #names then st.addSection = 1 end
            ImGui.SetNextItemWidth(180)
            local si = ImGui.Combo('Section##ip_addsec', st.addSection, names, #names)
            if type(si) == 'number' and names[si] then st.addSection = si end
            ImGui.SetNextItemWidth(180)
            st.addKey = ImGui.InputText('Name (before =)##ip_addkey', st.addKey) or st.addKey
            ImGui.SetNextItemWidth(-1)
            st.addValue = ImGui.InputText('##ip_addval', st.addValue) or st.addValue
            if ImGui.SmallButton('Add the line##ip_addbtn') then
                local key = trim(st.addKey)
                if key == '' or key:find('=', 1, true) then
                    st.err = 'Type the part before the = sign first (no = in it).'
                else
                    local sec = list[st.addSection]
                    local ents = Ilib.entries(doc, sec)
                    local after = ents[#ents] or sec.first
                    Ilib.insertAfter(doc, after, key, st.addValue, true)
                    st.msg = 'Added ' .. key .. ' to [' .. sec.name .. ']. Save to keep it.'
                    st.err, st.addKey, st.addValue = '', '', ''
                end
            end
        end
    end
end

return P
