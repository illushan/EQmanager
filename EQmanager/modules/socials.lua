--[[
  Socials - make and edit EverQuest's own hotkeys (socials) for any toon.
    - Pick a toon and a page; its 12 socials show as buttons. Click one to edit
      its name, colour and 5 lines.
    - Helpers put in /pause, %T (your target), %M (your pet), ${Target.ID}, or
      any command from the Help tab; notes say when a line will not work.
    - "Try it here" runs the lines on this toon now, waiting on each /pause.
    - "Copy to other toons" puts the same social on the same button for them.
    - "Send to ButtonMaster" turns it into a ButtonMaster button
      (Hotkeys > ButtonMaster saves it there).
    - "Pop out this page" gives a little window of that page's socials to click.
  Saving keeps the file exactly as it is except the social's own lines, and
  backs the old file up to <dump folder>\Backups\Socials first.
  EverQuest reads a toon's socials when it logs in and writes its own copy
  when it camps: edit a toon while it is logged out, then log it in.
]]

local st = {
    files = {}, nextList = 0, sel = 1, docs = {}, page = 1, button = 1, drafts = {},
    insertLine = 1, insertIdx = 1, copyTo = {}, msg = '', err = '', run = nil,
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
    return { doc = I.parse(text), loadedTime = core.modTime(path), err = '' }
end

local function docFor(core, I, entry)
    local D = st.docs[entry.path]
    if not D then
        D = openDoc(core, I, entry.path)
        st.docs[entry.path] = D
    end
    return D
end

local function draftKey(entry, page, button) return entry.path .. '|' .. page .. ':' .. button end

local function draftFor(core, I, S, entry, page, button)
    local k = draftKey(entry, page, button)
    if not st.drafts[k] then
        local D = docFor(core, I, entry)
        if not D.doc then return nil end
        local s = S.get(I, D.doc, page, button)
        s.saved = { name = s.name, color = s.color, lines = { s.lines[1], s.lines[2], s.lines[3], s.lines[4], s.lines[5] } }
        st.drafts[k] = s
    end
    return st.drafts[k]
end

local function changed(s)
    if not (s and s.saved) then return false end
    if s.name ~= s.saved.name or s.color ~= s.saved.color then return true end
    for l = 1, 5 do if (s.lines[l] or '') ~= (s.saved.lines[l] or '') then return true end end
    return false
end

-- Write one social to a toon's file (backing it up first).
local function writeSocial(core, I, S, entry, page, button, s)
    local D = openDoc(core, I, entry.path)       -- fresh from disk, so nothing else in the file is lost
    if not D.doc then return false, D.err end
    S.put(I, D.doc, page, button, s)
    local ok, info = core.safeWrite(entry.path, I.serialize(D.doc), 'Socials')
    if ok then
        st.docs[entry.path] = openDoc(core, I, entry.path)
        core.log(string.format('Saved social page %d button %d for %s', page, button, entry.name))
    end
    return ok, info
end

local function startRun(S, lines, name)
    local steps = S.steps(lines)
    if #steps == 0 then st.msg = 'That social has nothing to run.'; return end
    st.run = { steps = steps, i = 1, nextAt = os.clock() + steps[1].wait, name = name }
    st.msg = 'Running ' .. (name ~= '' and name or 'the social') .. '...'
end

local function tick(ctx)
    local core = ctx.core
    local now = os.time()
    local game = core.path('game')
    if game ~= st.lastGame then st.lastGame, st.nextList, st.docs = game, 0, {} end   -- the folder changed: look now
    if now >= st.nextList then
        st.nextList = now + 30
        local S = lib(core, 'socials')
        if S then st.files = S.charFiles(core) end
        if st.sel > #st.files then st.sel = 1 end
    end
    -- trying a social: one step at a time, waiting on /pause
    local r = st.run
    if r then
        if os.clock() >= r.nextAt then
            local step = r.steps[r.i]
            if step and step.cmd ~= '' then core.runHere(step.cmd) end
            r.i = r.i + 1
            local nxt = r.steps[r.i]
            if nxt then
                r.nextAt = os.clock() + nxt.wait
            else
                st.msg = 'Ran ' .. ((r.name and r.name ~= '') and r.name or 'the social') .. '.'
                st.run = nil
            end
        end
    end
    -- the Help tab can hand over a command for the social being edited
    if core.shared.hotkeyAppend then
        st.pendingAppend = core.shared.hotkeyAppend
        core.shared.hotkeyAppend = nil
    end
    -- and ButtonMaster can hand over a whole button
    if core.shared.socialDraft then
        st.pendingDraft = core.shared.socialDraft
        core.shared.socialDraft = nil
    end
end

local function allCommands(K)
    local out = {}
    for _, cat in ipairs(K and K.commands or {}) do
        for _, c in ipairs(cat.items) do out[#out + 1] = c.example or c.cmd end
    end
    for _, v in ipairs(K and K.variables or {}) do out[#out + 1] = v.name end
    return out
end

local function drawEditor(cfg, core, I, S, K, entry, s)
    local p, b = st.page, st.button
    ImGui.Text(esc(string.format('Page %d, button %d', p, b)))
    if changed(s) then
        ImGui.SameLine()
        ImGui.TextColored(0.96, 0.78, 0.35, 1, '(not saved)')
    end
    ImGui.SetNextItemWidth(160)
    s.name = ImGui.InputText('Name##soc_name', s.name) or s.name
    ImGui.SameLine()
    ImGui.SetNextItemWidth(60)
    s.color = ImGui.InputText('Colour number##soc_color', s.color) or s.color
    for l = 1, 5 do
        ImGui.SetNextItemWidth(-60)
        s.lines[l] = ImGui.InputText(string.format('##soc_line%d', l), s.lines[l] or '') or s.lines[l]
        ImGui.SameLine()
        ImGui.TextDisabled(esc(string.format('%d: %d', l, #(s.lines[l] or ''))))
    end
    -- handed over from ButtonMaster
    if st.pendingDraft then
        s.name = tostring(st.pendingDraft.name or '')
        for l = 1, 5 do s.lines[l] = (st.pendingDraft.lines or {})[l] or '' end
        st.msg = 'Filled in from ButtonMaster - check it and press Save this social.'
        st.pendingDraft = nil
    end
    -- handed over from the Help tab
    if st.pendingAppend then
        for l = 1, 5 do
            if trim(s.lines[l]) == '' then s.lines[l] = st.pendingAppend; break end
        end
        st.msg = 'Put ' .. st.pendingAppend .. ' in the first empty line.'
        st.pendingAppend = nil
    end
    -- helpers
    ImGui.Text('Add to line')
    ImGui.SameLine()
    ImGui.SetNextItemWidth(50)
    local lines = { '1', '2', '3', '4', '5' }
    local li = ImGui.Combo('##soc_inline', st.insertLine, lines, 5)
    if type(li) == 'number' and lines[li] then st.insertLine = li end
    local function addText(t, front)
        local cur = s.lines[st.insertLine] or ''
        if front then s.lines[st.insertLine] = t .. cur else s.lines[st.insertLine] = (cur ~= '' and (cur .. ' ') or '') .. t end
    end
    ImGui.SameLine()
    if ImGui.SmallButton('/pause 5, (in front)##soc_pause') then addText('/pause 5, ', true) end
    if ImGui.IsItemHovered() then ImGui.SetTooltip('Wait half a second before this line (10 = one second).') end
    ImGui.SameLine()
    if ImGui.SmallButton('%T##soc_t') then addText('%T') end
    if ImGui.IsItemHovered() then ImGui.SetTooltip('Your target\'s name.') end
    ImGui.SameLine()
    if ImGui.SmallButton('%M##soc_m') then addText('%M') end
    if ImGui.IsItemHovered() then ImGui.SetTooltip('Your pet\'s name.') end
    ImGui.SameLine()
    if ImGui.SmallButton('${Target.ID}##soc_tid') then addText('${Target.ID}') end
    local cmds = allCommands(K)
    if #cmds > 0 then
        if st.insertIdx > #cmds then st.insertIdx = 1 end
        ImGui.SetNextItemWidth(280)
        local ci = ImGui.Combo('##soc_cmds', st.insertIdx, cmds, #cmds)
        if type(ci) == 'number' and cmds[ci] then st.insertIdx = ci end
        ImGui.SameLine()
        if ImGui.SmallButton('Put this in the line##soc_putcmd') then
            if trim(s.lines[st.insertLine]) == '' then s.lines[st.insertLine] = cmds[st.insertIdx] else addText(cmds[st.insertIdx]) end
        end
        ImGui.TextDisabled('Change the names and numbers in it to yours. The Help tab explains every command.')
    end
    for _, n in ipairs(S.notes(s)) do ImGui.TextColored(0.96, 0.78, 0.35, 1, esc('! ' .. n)) end

    -- actions
    if ImGui.Button('Save this social##soc_save') then
        local ok, info = writeSocial(core, I, S, entry, p, b, s)
        if ok then
            s.saved = { name = s.name, color = s.color, lines = { s.lines[1], s.lines[2], s.lines[3], s.lines[4], s.lines[5] } }
            st.msg = 'Saved' .. (info and ('. The copy from before is in ' .. core.winPath(info)) or '.') .. ' Log ' .. entry.name .. ' in to see it.'
            st.err = ''
        else
            st.err = tostring(info)
        end
    end
    ImGui.SameLine()
    if ImGui.Button('Try it here##soc_try') then startRun(S, s.lines, s.name) end
    if ImGui.IsItemHovered() then ImGui.SetTooltip('Runs the lines on this toon now, waiting on each /pause.') end
    ImGui.SameLine()
    if ImGui.Button('Put it back as saved##soc_revert') and s.saved then
        s.name, s.color = s.saved.name, s.saved.color
        for l = 1, 5 do s.lines[l] = s.saved.lines[l] or '' end
    end
    ImGui.SameLine()
    if ImGui.Button('Empty it##soc_clear') then
        s.name = ''
        for l = 1, 5 do s.lines[l] = '' end
    end
    if ImGui.Button('Send to ButtonMaster##soc_bm') then
        core.shared.bmAdd = { label = trim(s.name) ~= '' and trim(s.name) or 'Social', cmd = S.toButtonMaster(s.lines) }
        st.msg = 'Sent to Hotkeys > ButtonMaster - pick its set there and save.'
    end
    if ImGui.IsItemHovered() then ImGui.SetTooltip('ButtonMaster does not wait on /pause, so pauses become /timed.') end

    -- copy to other toons
    if ImGui.CollapsingHeader('Copy to other toons###soc_copy') then
        local any = false
        for i, f in ipairs(st.files) do
            if f.path ~= entry.path then
                any = true
                if (i - 1) % 4 ~= 0 then ImGui.SameLine() end
                local v = ImGui.Checkbox(f.name .. '##soc_cp' .. i, st.copyTo[f.path] == true)
                if type(v) == 'boolean' then st.copyTo[f.path] = v or nil end
            end
        end
        if not any then ImGui.TextDisabled('No other toons found.') end
        if ImGui.SmallButton(string.format('Copy to page %d button %d of the ticked toons##soc_docopy', p, b)) then
            local done, failed = 0, {}
            for _, f in ipairs(st.files) do
                if st.copyTo[f.path] then
                    local ok, info = writeSocial(core, I, S, f, p, b, s)
                    if ok then done = done + 1 else failed[#failed + 1] = f.name .. ' (' .. tostring(info) .. ')' end
                    st.drafts[draftKey(f, p, b)] = nil
                end
            end
            st.msg = string.format('Copied to %d toons.', done) .. (#failed > 0 and (' Failed: ' .. table.concat(failed, ', ')) or '')
        end
    end
end

local function draw(ctx)
    local cfg, core = ctx.cfg, ctx.core
    local I, S, K = lib(core, 'inifile'), lib(core, 'socials'), lib(core, 'knowledge')
    if not (I and S) then
        ImGui.TextColored(0.96, 0.46, 0.46, 1, 'lib/inifile.lua or lib/socials.lua is missing - copy the whole EQmanager folder again.')
        return
    end
    if #st.files == 0 then
        ImGui.TextWrapped(esc('No toon settings files found in the EQ game folder (' .. core.winPath(core.path('game') or 'not found') ..
            '). Set the game folder in Files > Locations.'))
        if ImGui.SmallButton('Look again##soc_r0') then st.nextList = 0 end
        return
    end
    local names = {}
    for i, f in ipairs(st.files) do names[i] = f.name .. '  (' .. f.server .. ')' end
    ImGui.SetNextItemWidth(220)
    local ns = ImGui.Combo('Toon##soc_pick', st.sel, names, #names)
    if type(ns) == 'number' and st.files[ns] then st.sel = ns end
    ImGui.SameLine()
    if ImGui.SmallButton('Look again##soc_r') then st.nextList = 0; st.docs = {} end
    local entry = st.files[st.sel]
    if not entry then return end
    ImGui.SameLine()
    if ImGui.SmallButton('Show it in Explorer##soc_show') then core.showFile(entry.path) end
    if entry.name:lower() == core.me():lower() then
        ImGui.TextColored(0.96, 0.46, 0.46, 1, esc('You are logged in on ' .. entry.name .. ': EverQuest will write its own socials over these when you camp. Edit another toon, or camp this one and edit it from another.'))
    else
        ImGui.TextDisabled(esc('Edit ' .. entry.name .. '\'s socials while it is logged out; EverQuest reads them at login and writes its own when it camps.'))
    end
    if st.err ~= '' then ImGui.TextColored(0.96, 0.46, 0.46, 1, esc(st.err)) end
    if st.msg ~= '' then ImGui.TextColored(0.52, 0.86, 0.62, 1, esc(st.msg)) end
    local D = docFor(core, I, entry)
    if not D.doc then
        ImGui.TextColored(0.96, 0.46, 0.46, 1, esc(D.err or 'Could not read the file.'))
        return
    end

    -- pages
    ImGui.Text('Page:')
    for pg = 1, S.PAGES do
        ImGui.SameLine()
        local label = (pg == st.page) and ('[' .. pg .. ']') or tostring(pg)
        if ImGui.SmallButton(label .. '##soc_pg' .. pg) then st.page = pg end
    end
    ImGui.SameLine()
    core.popoutButton('socials', 'page' .. st.page .. '@' .. entry.name, entry.name .. ' socials ' .. st.page)

    -- the 12 buttons of this page, 4 to a row
    for bt = 1, S.BUTTONS do
        local s = draftFor(core, I, S, entry, st.page, bt)
        local label = s and (trim(s.name) ~= '' and trim(s.name) or (S.isEmpty(s) and '(empty)' or '(no name)')) or '?'
        if changed(s) then label = label .. ' *' end
        if (bt - 1) % 4 ~= 0 then ImGui.SameLine() end
        local pick = (bt == st.button) and ('> ' .. label .. ' <') or label
        if ImGui.Button(pick .. '##soc_b' .. bt, 130, 0) then st.button = bt end
        if s and ImGui.IsItemHovered() and not S.isEmpty(s) then
            local tip = {}
            for l = 1, 5 do if trim(s.lines[l]) ~= '' then tip[#tip + 1] = s.lines[l] end end
            ImGui.SetTooltip(esc(table.concat(tip, '\n')))
        end
    end
    ImGui.Separator()
    local s = draftFor(core, I, S, entry, st.page, st.button)
    if s then
        local ok, err = pcall(drawEditor, cfg, core, I, S, K, entry, s)
        if not ok then ImGui.TextColored(0.96, 0.46, 0.46, 1, esc(tostring(err))) end
    end
end

-- A popped-out page: its socials as buttons that run on this toon.
local function drawPopout(ctx, part)
    local core = ctx.core
    local I, S = lib(core, 'inifile'), lib(core, 'socials')
    local pg, name = tostring(part):match('^page(%d+)@(.+)$')
    pg = tonumber(pg)
    if not (I and S and pg) then ImGui.TextDisabled('Nothing to show.'); return end
    local entry = nil
    for _, f in ipairs(st.files) do if f.name:lower() == name:lower() then entry = f end end
    if not entry then ImGui.TextDisabled('Looking for ' .. name .. '...'); return end
    local D = docFor(core, I, entry)
    if not D.doc then ImGui.TextDisabled('Could not read ' .. name .. '\'s file.'); return end
    -- read the page once per file load, not every frame
    D.pages = D.pages or {}
    if not D.pages[pg] then
        D.pages[pg] = {}
        for bt = 1, S.BUTTONS do D.pages[pg][bt] = S.get(I, D.doc, pg, bt) end
    end
    local shown = 0
    for bt = 1, S.BUTTONS do
        local s = D.pages[pg][bt]
        if not S.isEmpty(s) then
            if shown % 4 ~= 0 then ImGui.SameLine() end
            shown = shown + 1
            if ImGui.Button((trim(s.name) ~= '' and trim(s.name) or ('#' .. bt)) .. '##pop_soc' .. bt, 90, 0) then startRun(S, s.lines, s.name) end
        end
    end
    if shown == 0 then ImGui.TextDisabled('This page is empty.') end
    if st.run then ImGui.TextDisabled('Running...') end
end

return {
    id = 'socials',
    label = 'Socials',
    group = 'Hotkeys',
    order = 10,
    version = '1.4',
    draw = draw,
    tick = tick,
    drawPopout = drawPopout,
}
