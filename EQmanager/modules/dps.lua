--[[
  DPS & bots - DPS and Bot watcher, now part of EQmanager (its files are in
  lua\EQmanager\dbw). It is the DPS window, the bot watcher on every toon of
  the group and every toon's dump, with the one running file to upload:
      <dump folder>\DPS and Bot watcher\Dumps\Progressive dumps\Progressive file.txt
  It runs as its own script (/lua run EQmanager/dbw), so a problem in one
  never freezes the other. EQmanager starts it when EQmanager starts (untick
  "Start it with EQmanager" to stop that). Its commands are the same as
  before: /dbw, /dbw dump, /dbw stop, /dbw stopall, /e3watch gui, /dbw help.
  The first start copies the old dumps from lua\dpsbotwatcher\Dumps over.
]]

local st = { msg = '', next = 0, running = false, watch = false, old = false, started = false, startAt = nil, confirm = nil, files = {} }

local SCRIPT, WATCH = 'EQmanager/dbw', 'EQmanager/dbw/watch'

local function esc(s) return (tostring(s or ''):gsub('%%', '%%%%')) end

local function dir(core) return core.dumpDir() .. '/DPS and Bot watcher' end
local function files(core)
    local d = dir(core) .. '/Dumps'
    return {
        { key = 'prog', label = 'Progressive file (the one file to upload)', path = d .. '/Progressive dumps/Progressive file.txt' },
        { key = 'report', label = 'Bot watcher report (every minute)', path = d .. '/Bot watcher report.txt' },
        { key = 'fights', label = 'Saved fight details (the Save button)', path = d .. '/Fight details', folder = true },
    }
end

local function size(path)
    local ok, lfs = pcall(require, 'lfs')
    if not ok or type(lfs) ~= 'table' then return nil end
    return lfs.attributes(path, 'size')
end
local function fmtSize(n)
    if not n then return '?' end
    if n < 1024 then return n .. ' B' end
    if n < 1048576 then return string.format('%.1f KB', n / 1024) end
    return string.format('%.1f MB', n / 1048576)
end

local function tick(ctx)
    local cfg, core = ctx.cfg, ctx.core
    local now = os.time()
    if now < st.next then return end
    st.next = now + 3
    st.running = core.scriptRunning(SCRIPT)
    st.watch = core.scriptRunning(WATCH)
    st.old = core.scriptRunning('dpsbotwatcher') or core.scriptRunning('dpsbotwatcher/watch')
    for _, f in ipairs(files(core)) do
        st.files[f.key] = { at = core.modTime(f.path), size = (not f.folder) and size(f.path) or nil, here = f.folder and core.isDir(f.path) or core.fileExists(f.path) }
    end
    -- start it with EQmanager, once, a few seconds after EQmanager starts (not over the old copy)
    st.startAt = st.startAt or (now + 5)
    st.installed = core.fileExists(core.scriptDir .. '/dbw/init.lua')
    if not st.started and st.installed and cfg.dbwAuto ~= false and now >= st.startAt then
        st.started = true
        if not st.running and not st.old then
            core.runHere('/lua run ' .. SCRIPT)
            st.msg = 'Started DPS and Bot watcher with EQmanager.'
        end
    end
end

local function cmd(core, text, msg)
    core.runHere(text)
    st.msg = msg or ('Ran ' .. text)
    st.next = 0
end

local function draw(ctx)
    local cfg, core = ctx.cfg, ctx.core
    ImGui.TextColored(0.95, 0.85, 0.45, 1, esc(core.withIcon('FA_BAR_CHART', 'DPS and Bot watcher')))
    ImGui.SameLine()
    local function chip(on, yes, no)
        local dot = core.icon('FA_CIRCLE')
        dot = dot ~= '' and (dot .. ' ') or ''
        if on then ImGui.TextColored(0.40, 0.86, 0.52, 1, esc('   ' .. dot .. yes)) else ImGui.TextColored(0.60, 0.62, 0.68, 1, esc('   ' .. dot .. no)) end
        ImGui.SameLine()
    end
    chip(st.running, 'DPS window running', 'DPS window stopped')
    chip(st.watch, 'bot watcher running here', 'bot watcher not running here')
    ImGui.NewLine()
    if st.installed == false then
        ImGui.TextColored(0.96, 0.78, 0.35, 1, 'DPS and Bot watcher is not in this copy of EQmanager (lua\\EQmanager\\dbw is missing).')
        return
    end
    ImGui.TextWrapped('The DPS window, the bot watcher on every toon and every toon\'s dump, in one running file to upload. It runs as its own script, so it never freezes EQmanager.')

    if st.old then
        ImGui.TextColored(0.96, 0.78, 0.35, 1, 'The old DPS and Bot watcher (lua\\dpsbotwatcher) is running. Stop it, then start this one - both at once would fight over /dbw.')
        if ImGui.SmallButton(core.withIcon('FA_STOP', 'Stop the old one everywhere') .. '##dps_oldstop') then
            core.runHere('/lua stop dpsbotwatcher')
            core.runHere(core.crewText('/lua stop dpsbotwatcher/watch'))
            core.runHere(core.crewText('/lua stop dpsbotwatcher'))
            st.msg = 'Stopping the old DPS and Bot watcher here and on every toon.'
            st.next = 0
        end
    end

    -- the main buttons
    if st.running then
        if ImGui.Button(core.withIcon('FA_STOP', 'Stop here') .. '##dps_stop') then cmd(core, '/dbw stop', 'Stopping it here (the last reports are written).') end
        ImGui.SameLine()
        local armed = st.confirm and os.time() - st.confirm <= 5
        if ImGui.Button(core.withIcon('FA_POWER_OFF', armed and 'Press again to stop on all toons' or 'Stop on all toons') .. '##dps_stopall') then
            if armed then cmd(core, '/dbw stopall', 'Stopping it on every toon, then here.'); st.confirm = nil else st.confirm = os.time() end
        end
    else
        if ImGui.Button(core.withIcon('FA_PLAY', 'Start it') .. '##dps_start') then
            if st.old then st.msg = 'Stop the old one first.' else cmd(core, '/lua run ' .. SCRIPT, 'Starting DPS and Bot watcher: the window here, the bot watcher on every toon.') end
        end
    end
    ImGui.SameLine()
    if ImGui.Button(core.withIcon('FA_FLOPPY_O', 'Dump now') .. '##dps_dump') then cmd(core, '/dbw dump', 'Writing the running file now.') end
    if ImGui.IsItemHovered() then ImGui.SetTooltip('/dbw dump - the Progressive file is also rewritten every 5 minutes and when it stops.') end
    if st.running then
        if ImGui.SmallButton(core.withIcon('FA_EYE', 'Show or hide the DPS window') .. '##dps_win') then cmd(core, '/dbw') end
        ImGui.SameLine()
        if ImGui.SmallButton(core.withIcon('FA_USERS', 'Bot watcher window') .. '##dps_bw') then cmd(core, '/e3watch gui') end
        ImGui.SameLine()
        if ImGui.SmallButton(core.withIcon('FA_ARROWS', 'Put the window back on screen') .. '##dps_reset') then cmd(core, '/dbw reset') end
        ImGui.SameLine()
        if ImGui.SmallButton(core.withIcon('FA_QUESTION', 'All its commands') .. '##dps_help') then cmd(core, '/dbw help', 'Its commands are in the MacroQuest window.') end
    end
    -- its own windows (the meter and the bot watcher): EQmanager shows both itself (Live DPS, Bots), so they stay closed
    local wv = ImGui.Checkbox('Show DPS and Bot watcher\'s own windows##dps_win', cfg.dbwWindows == true)
    if type(wv) == 'boolean' and wv ~= (cfg.dbwWindows == true) then cfg.dbwWindows = wv; core.markDirty(); core.save() end
    if ImGui.IsItemHovered() then ImGui.SetTooltip('Off: its DPS window and Bot watcher window stay closed - Live DPS and Bots here show the same. Read when it starts.') end
    ImGui.SameLine()
    if ImGui.SmallButton('Show / hide its DPS window now##dps_wtog') then core.runHere('/dbw') end
    ImGui.SameLine()
    if ImGui.SmallButton('Show / hide its Bot watcher window now##dps_btog') then core.runHere('/e3watch gui') end
    local v = ImGui.Checkbox('Start it with EQmanager##dps_auto', cfg.dbwAuto ~= false)
    if type(v) == 'boolean' and v ~= (cfg.dbwAuto ~= false) then cfg.dbwAuto = v; core.markDirty() end
    if st.msg ~= '' then ImGui.TextColored(0.52, 0.86, 0.62, 1, esc(st.msg)) end

    -- its files
    ImGui.Separator()
    ImGui.TextColored(0.52, 0.86, 0.62, 1, esc(core.withIcon('FA_FOLDER_OPEN', 'Its files')))
    for i, f in ipairs(files(core)) do
        local info = st.files[f.key] or {}
        ImGui.PushID('dpsf' .. i)
        if info.here then
            if ImGui.SmallButton(f.folder and 'Open' or 'Show') then
                if f.folder then core.openFolder(f.path) else core.showFile(f.path) end
            end
            if not f.folder then
                ImGui.SameLine()
                if ImGui.SmallButton('Copy the path') then pcall(function() ImGui.SetClipboardText(core.winPath(f.path)) end) end
            end
            ImGui.SameLine()
            ImGui.Text(esc(f.label))
            ImGui.SameLine()
            ImGui.TextDisabled(esc((info.size and (fmtSize(info.size) .. ', ') or '') .. (info.at and ('updated ' .. os.date('%Y-%m-%d %H:%M', info.at)) or '')))
        else
            if f.key == 'fights' then
                ImGui.TextDisabled('Saved fight details: none (only the Save button writes them) - every fight is in Fight stats:')
                ImGui.SameLine()
                if ImGui.SmallButton('Open Fight stats##dps_fs') then core.goTab('fightstats') end
            else
                ImGui.TextDisabled(esc(f.label .. ': not written yet'))
            end
        end
        ImGui.PopID()
    end
    ImGui.TextDisabled(esc(core.winPath(dir(core))))
    if core.isDir(core.luaDir .. '/dpsbotwatcher') then
        ImGui.TextWrapped('The old lua\\dpsbotwatcher folder is still there. Its dumps are copied here on the first start; once the Progressive file above shows your earlier sessions, the old folder can be deleted.')
    end
    ImGui.TextWrapped('Upload the Progressive file to Claude: it holds every session, every toon\'s dump, and the latest copy of every E3 ini, MQ2Events file, E3 setting and EQ client file. The full guide is lua\\EQmanager\\dbw\\README - DPS and Bot watcher.txt.')
end

return {
    id = 'dps',
    label = 'DPS & bots',
    group = 'DPS',
    icon = 'FA_BAR_CHART',
    order = 10,
    version = '1.8',
    draw = draw,
    tick = tick,
}
