--[[
  ButtonMaster - works with ButtonMaster (the MacroQuest hotbar tool) and its
  settings file, config\ButtonMaster.lua:
    - every set and its buttons, with what each one runs;
    - Run a button here, copy it into the Commands box, or turn it into a
      social (Hotkeys > Socials);
    - make new buttons (or take one sent from a social) and add them to a set.
  Saving: ButtonMaster saves its own settings, so EQmanager stops it, reads
  the file fresh, adds your new buttons, saves (a backup goes to
  <dump folder>\Backups\ButtonMaster first), and starts it again.
  The file layout (Sets, Buttons with Label and Cmd, Characters) is the one
  ButtonMaster's own users post; if your file looks different, EQmanager
  will say so and not write it.
]]

local mq = require('mq')

local st = {
    data = nil, err = '', nextLoad = 0, running = false, nextStatus = 0, msg = '',
    pending = {}, newLabel = '', newLines = { '', '', '', '', '', '', '', '' }, setIdx = 1, newSet = '',
    crew = false, seq = nil,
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

local function bmPath(core) return core.configDir .. '/ButtonMaster.lua' end

local function looksRight(d)
    return type(d) == 'table' and type(d.Sets) == 'table' and type(d.Buttons) == 'table'
end

-- ButtonMaster sets can leave slots empty (a button in slot 2, nothing in 1), so count to the last slot
local function lastSlot(list)
    local n = 0
    if type(list) == 'table' then
        for k in pairs(list) do if type(k) == 'number' and k > n then n = k end end
    end
    return n
end
local function filled(list)
    local n = 0
    if type(list) == 'table' then
        for k, v in pairs(list) do if type(k) == 'number' and v ~= nil then n = n + 1 end end
    end
    return n
end
local function deepcopy(t)
    if type(t) ~= 'table' then return t end
    local o = {}
    for k, v in pairs(t) do o[k] = deepcopy(v) end
    return o
end

local function setNames(d)
    local out = {}
    if looksRight(d) then
        for k in pairs(d.Sets) do out[#out + 1] = tostring(k) end
        table.sort(out, function(a, b) return a:lower() < b:lower() end)
    end
    return out
end

local function nextButtonKey(d)
    local n = 0
    for k in pairs(d.Buttons) do
        local num = tonumber(tostring(k):match('^Button_(%d+)$'))
        if num and num > n then n = num end
    end
    return 'Button_' .. (n + 1)
end

local function load(core)
    local path = bmPath(core)
    if not core.fileExists(path) then
        st.data, st.err = nil, 'No ButtonMaster settings yet (config\\ButtonMaster.lua). Run ButtonMaster once and make a set first.'
        return
    end
    local d, err = core.loadData(path)
    if type(d) ~= 'table' then
        st.data, st.err = nil, 'Could not read ButtonMaster\'s file: ' .. tostring(err)
    elseif not looksRight(d) then
        st.data, st.err = d, 'ButtonMaster\'s file has no Sets and Buttons lists as expected, so EQmanager will only read it.'
    else
        st.data, st.err = d, ''
    end
end

local function isBmRunning()
    local ok, s = pcall(function() return mq.TLO.Lua.Script('buttonmaster').Status() end)
    s = ok and tostring(s or ''):upper() or ''
    return s == 'RUNNING' or s == 'PAUSED'
end

local function runCmd(core, cmd)
    cmd = tostring(cmd or '')
    if cmd:match('^%s*%-%-%s*lua') then
        st.msg = 'That button is Lua code - press it in ButtonMaster itself.'
        return
    end
    local n = 0
    for line in (cmd .. '\n'):gmatch('([^\n]*)\n') do
        if trim(line) ~= '' then
            core.runHere(trim(line))
            n = n + 1
        end
    end
    st.msg = string.format('Ran %d line%s here.', n, n == 1 and '' or 's')
end

local function tick(ctx)
    local core = ctx.core
    local now = os.time()
    if now >= st.nextLoad then
        st.nextLoad = now + 15
        load(core)
    end
    if now >= st.nextStatus then
        st.nextStatus = now + 3
        st.running = isBmRunning()
    end
    if core.shared.bmAdd then
        local b = core.shared.bmAdd
        core.shared.bmAdd = nil
        st.newLabel = b.label or ''
        local i = 0
        st.newLines = { '', '', '', '', '', '', '', '' }
        for line in (tostring(b.cmd or '') .. '\n'):gmatch('([^\n]*)\n') do
            i = i + 1
            if i <= 8 then st.newLines[i] = line end
        end
        st.msg = 'A button came over (' .. tostring(b.label or '') .. ') - pick its set below and press "Add this button".'
    end
    -- stop ButtonMaster, add the new buttons to a fresh read of its file, save, start it again
    local q = st.seq
    if q then
        if q.phase == 'stop' then
            q.wasRunning = st.running
            if st.running then core.runHere(st.crew and core.crewText('/lua stop buttonmaster') or '/lua stop buttonmaster') end
            q.phase, q.at = 'save', now
        elseif q.phase == 'save' and now - q.at >= 2 then
            local d = core.loadData(bmPath(core))
            if not looksRight(d) then
                st.msg = 'ButtonMaster\'s file did not look as expected, so nothing was saved.'
                q.phase = 'start'
            else
                local added, copied = 0, nil
                for _, p in ipairs(st.pending) do
                    if p.kind == 'copy' then
                        if type(d.Characters) ~= 'table' then d.Characters = {} end
                        local from = d.Characters[p.from]
                        if type(from) == 'table' then
                            -- this toon's own key if it has one, else the same server as the toon copied from
                            local mine = nil
                            for k in pairs(d.Characters) do
                                local nm = tostring(k):match('_([^_]+)$')
                                if nm and nm:lower() == core.me():lower() then mine = k end
                            end
                            mine = mine or ((tostring(p.from):match('^(.*)_[^_]+$') or '') .. '_' .. core.me())
                            d.Characters[mine] = deepcopy(from)
                            copied = tostring(p.from):match('_([^_]+)$') or p.from
                        end
                    else
                        if type(d.Sets[p.set]) ~= 'table' then d.Sets[p.set] = {} end
                        local key = nextButtonKey(d)
                        d.Buttons[key] = { Label = p.label, Cmd = p.cmd }
                        d.Sets[p.set][lastSlot(d.Sets[p.set]) + 1] = key
                        added = added + 1
                    end
                end
                local ok, info = core.saveTable(bmPath(core), d, 'ButtonMaster')
                if ok then
                    st.msg = (added > 0 and string.format('Added %d button%s to ButtonMaster. ', added, added == 1 and '' or 's') or '') ..
                        (copied and (core.me() .. ' now has ' .. copied .. '\'s bars. ') or '') ..
                        (info and ('The copy from before is in ' .. core.winPath(info)) or '')
                    st.pending = {}
                    core.log(st.msg)
                else
                    st.msg = 'Could not save: ' .. tostring(info)
                end
                q.phase = 'start'
            end
            st.nextLoad = 0
        elseif q.phase == 'start' then
            if q.wasRunning then core.runHere(st.crew and core.crewText('/lua run buttonmaster') or '/lua run buttonmaster') end
            st.seq, st.nextStatus = nil, 0
        end
    end
end

local function drawSets(core, S)
    local d = st.data
    local names = setNames(d)
    if #names == 0 then ImGui.TextDisabled('No sets.') return end
    for si, set in ipairs(names) do
        local list = d.Sets[set]
        if ImGui.CollapsingHeader(string.format('%s (%d)###bm_set%d', set, filled(list), si)) then
            for bi = 1, lastSlot(list) do
                local key = list[bi]
                local b = key and d.Buttons[key]
                ImGui.PushID('bm' .. si .. '_' .. bi)
                local ok, err = pcall(function()
                    if key == nil then
                        ImGui.TextDisabled(string.format('slot %d: empty', bi))
                        return
                    end
                    if type(b) ~= 'table' then
                        ImGui.TextDisabled(esc(tostring(key) .. ' (missing)'))
                        return
                    end
                    -- With ButtonMaster running, press it through ButtonMaster itself (/btnexec), so Lua
                    -- buttons and timers work too (ButtonMaster 2.3: /btnexec "<set>" <number>)
                    local exec = string.format('/btnexec "%s" %d', tostring(set), bi)
                    if ImGui.SmallButton('Run here') then
                        if st.running then core.runHere(exec); st.msg = 'Pressed through ButtonMaster: ' .. exec else runCmd(core, b.Cmd) end
                    end
                    if ImGui.IsItemHovered() then
                        ImGui.SetTooltip(st.running and 'Pressed through ButtonMaster, so Lua buttons work too.' or 'ButtonMaster is not running, so EQmanager runs its lines itself (not Lua buttons).')
                    end
                    ImGui.SameLine()
                    if ImGui.SmallButton('Copy its hotkey') then
                        local okC = pcall(function() ImGui.SetClipboardText(exec) end)
                        st.msg = okC and ('Copied ' .. exec .. ' - put it on a social or hotkey (needs ButtonMaster running).') or 'Could not use the clipboard here.'
                    end
                    ImGui.SameLine()
                    if ImGui.SmallButton('To the Commands box') then
                        core.shared.cmdbox = tostring(b.Cmd or ''):match('^([^\n]*)')
                        st.msg = 'Put its first line in Play > Commands.'
                    end
                    ImGui.SameLine()
                    if S and ImGui.SmallButton('Make it a social') then
                        local lines, notes = S.fromButtonMaster(b.Cmd)
                        core.shared.socialDraft = { name = tostring(b.Label or ''), lines = lines }
                        st.msg = (#notes > 0 and (table.concat(notes, ' ') .. ' ') or '') ..
                            'Put into the social you have open in Hotkeys > Socials - check it there and save it.'
                        st.lastSocial = table.concat(lines, '  |  ')
                    end
                    ImGui.SameLine()
                    ImGui.Text(esc(tostring(b.Label or key)))
                    local first = tostring(b.Cmd or ''):match('^([^\n]*)') or ''
                    local more = select(2, tostring(b.Cmd or ''):gsub('\n', '\n'))
                    ImGui.SameLine()
                    ImGui.TextDisabled(esc(first .. (more > 0 and string.format('  (+%d line%s)', more, more == 1 and '' or 's') or '')))
                    if ImGui.IsItemHovered() then ImGui.SetTooltip(esc(tostring(b.Cmd or ''))) end
                end)
                if not ok then ImGui.TextColored(0.96, 0.46, 0.46, 1, esc(tostring(err))) end
                ImGui.PopID()
            end
        end
    end
end

local function draw(ctx)
    local cfg, core = ctx.cfg, ctx.core
    local S = lib(core, 'socials')
    ImGui.TextDisabled(esc(core.winPath(bmPath(core))))
    ImGui.SameLine()
    if ImGui.SmallButton('Look again##bm_r') then st.nextLoad, st.nextStatus = 0, 0 end
    ImGui.SameLine()
    if core.fileExists(bmPath(core)) and ImGui.SmallButton('Show it in Explorer##bm_show') then core.showFile(bmPath(core)) end
    ImGui.Text(esc('ButtonMaster is ' .. (st.running and 'running here.' or 'not running here.')))
    if st.running and st.data and type(st.data.Characters) == 'table' then
        -- show or hide this toon's bars (/btn <number>)
        local bars = 0
        for k, c in pairs(st.data.Characters) do
            local name = tostring(k):match('_([^_]+)$')
            if name and name:lower() == core.me():lower() and type(c) == 'table' and type(c.Windows) == 'table' then bars = #c.Windows end
        end
        for i = 1, math.max(bars, 1) do
            if i > 1 then ImGui.SameLine() end
            if ImGui.SmallButton(string.format('Show or hide bar %d##bm_bar%d', i, i)) then core.runHere('/btn ' .. i) end
        end
    end
    if st.err ~= '' then ImGui.TextColored(0.96, 0.78, 0.35, 1, esc(st.err)) end
    if st.msg ~= '' then ImGui.TextColored(0.52, 0.86, 0.62, 1, esc(st.msg)) end
    if st.lastSocial then ImGui.TextDisabled(esc('Social lines: ' .. st.lastSocial)) end
    if st.data and looksRight(st.data) then
        local open = (ImGuiTreeNodeFlags and ImGuiTreeNodeFlags.DefaultOpen) or 0
        if ImGui.CollapsingHeader('Sets and buttons###bm_sets', open) then
            local ok, err = pcall(drawSets, core, S)
            if not ok then ImGui.TextColored(0.96, 0.46, 0.46, 1, esc(tostring(err))) end
        end
        if type(st.data.Characters) == 'table' and ImGui.CollapsingHeader('Who shows which sets###bm_chars') then
            local keys = {}
            for k in pairs(st.data.Characters) do keys[#keys + 1] = tostring(k) end
            table.sort(keys)
            ImGui.TextDisabled('Copy to this toon gives this toon the same bars (ButtonMaster is stopped, the file saved, and it is started again).')
            for ki, k in ipairs(keys) do
                local c = st.data.Characters[k]
                local name = k:match('_([^_]+)$')
                if name and name:lower() ~= core.me():lower() then
                    if ImGui.SmallButton('Copy to this toon##bm_copy' .. ki) and not st.seq then
                        st.pending[#st.pending + 1] = { kind = 'copy', from = k }
                        st.seq = { phase = 'stop' }
                        st.msg = 'Copying ' .. name .. '\'s bars to this toon...'
                    end
                    ImGui.SameLine()
                end
                local sets = {}
                if type(c) == 'table' and type(c.Windows) == 'table' then
                    for wi, w in ipairs(c.Windows) do
                        if type(w) == 'table' and type(w.Sets) == 'table' then
                            local names = {}
                            for _, n in ipairs(w.Sets) do names[#names + 1] = tostring(n) end
                            sets[#sets + 1] = string.format('window %d: %s', wi, table.concat(names, ', '))
                        end
                    end
                end
                ImGui.Text(esc(k .. ' - ' .. (#sets > 0 and table.concat(sets, '; ') or 'no windows')))
            end
        end

        -- a new button
        if ImGui.CollapsingHeader('Make a new button###bm_new', open) then
            ImGui.SetNextItemWidth(160)
            st.newLabel = ImGui.InputText('Label##bm_label', st.newLabel) or st.newLabel
            for i = 1, 8 do
                ImGui.SetNextItemWidth(-40)
                st.newLines[i] = ImGui.InputText(string.format('%d##bm_line%d', i, i), st.newLines[i] or '') or st.newLines[i]
            end
            ImGui.TextDisabled('One command per line. ButtonMaster does not wait on /pause - use /timed 20 /command instead.')
            local names = setNames(st.data)
            names[#names + 1] = '(a new set)'
            if st.setIdx > #names then st.setIdx = 1 end
            ImGui.SetNextItemWidth(180)
            local si = ImGui.Combo('Set##bm_set', st.setIdx, names, #names)
            if type(si) == 'number' and names[si] then st.setIdx = si end
            if st.setIdx == #names then
                ImGui.SameLine()
                ImGui.SetNextItemWidth(140)
                st.newSet = ImGui.InputText('New set name##bm_newset', st.newSet) or st.newSet
            end
            if ImGui.SmallButton('Add this button##bm_add') then
                local lines = {}
                for i = 1, 8 do if trim(st.newLines[i]) ~= '' then lines[#lines + 1] = trim(st.newLines[i]) end end
                local set = (st.setIdx == #names) and trim(st.newSet) or names[st.setIdx]
                if trim(st.newLabel) == '' or #lines == 0 then
                    st.msg = 'Give it a label and at least one command.'
                elseif set == '' then
                    st.msg = 'Name the new set.'
                else
                    st.pending[#st.pending + 1] = { label = trim(st.newLabel), cmd = table.concat(lines, '\n'), set = set }
                    st.newLabel, st.newSet = '', ''
                    st.newLines = { '', '', '', '', '', '', '', '' }
                    st.msg = 'Added to the list below. Press "Save to ButtonMaster" when ready.'
                end
            end
        end
        if #st.pending > 0 then
            ImGui.Separator()
            ImGui.Text(esc(string.format('%d new button%s waiting:', #st.pending, #st.pending == 1 and '' or 's')))
            local removeAt = nil
            for i, p in ipairs(st.pending) do
                if p.kind == 'copy' then
                    ImGui.Text(esc('  bars from ' .. tostring(p.from) .. ' -> this toon'))
                else
                    ImGui.Text(esc('  ' .. tostring(p.label) .. '  -> set ' .. tostring(p.set)))
                    if ImGui.IsItemHovered() then ImGui.SetTooltip(esc(p.cmd)) end
                end
                ImGui.SameLine()
                if ImGui.SmallButton('remove##bm_pend' .. i) then removeAt = i end
            end
            if removeAt then table.remove(st.pending, removeAt) end
            local v = ImGui.Checkbox('ButtonMaster also runs on my other toons (stop and start it there too)##bm_crew', st.crew)
            if type(v) == 'boolean' then st.crew = v end
            if st.seq then
                ImGui.TextColored(0.96, 0.78, 0.35, 1, 'Saving (stop, save, start)...')
            elseif ImGui.Button('Save to ButtonMaster##bm_save') then
                st.seq = { phase = 'stop', at = os.time() }
            end
            if ImGui.IsItemHovered() then ImGui.SetTooltip('Stops ButtonMaster, adds the buttons to a fresh copy of its file, saves, and starts it again.') end
        end
    end
end

return {
    id = 'buttonmaster',
    label = 'ButtonMaster',
    group = 'Hotkeys',
    order = 30,
    version = '1.6',
    draw = draw,
    tick = tick,
}
