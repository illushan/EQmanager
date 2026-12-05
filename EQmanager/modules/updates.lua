--[[
  Updates - get the newest EQmanager from where it is published, in a few clicks (lib/updater.lua).
    Check for updates   reads the release's latest.json (what the newest version is and what changed)
    Update to <version> downloads it, checks it is the right file (SHA-256), backs up your EQmanager
                        folder, copies the new files in (your personal.lua and your own pictures stay)
    Restart             EQmanager here, or on every toon (they share the lua folder, but each keeps the
                        old code until it restarts)
    Backups             every update keeps the folder from before; Roll back puts one back
  Where it looks: update-source.txt in the EQmanager folder (the publisher sets it), or the address
  typed here. It checks by itself once a day when that is on.
]]

local st = { want = nil, job = nil, phase = 'idle', m = nil, msg = '', err = '', confirm = false, nextAuto = os.time() + 60, done = nil }

local function esc(s) return (tostring(s or ''):gsub('%%', '%%%%')) end
local function trim(s) return (tostring(s or ''):gsub('^%s+', ''):gsub('%s+$', '')) end

local U = nil
local function upd(core)
    if U == nil then
        local f = loadfile(core.scriptDir .. '/lib/updater.lua')
        local ok, m = false, nil
        if f then ok, m = pcall(f) end
        U = (ok and type(m) == 'table') and m or false
    end
    return U or nil
end

local function opts(cfg)
    cfg.update = type(cfg.update) == 'table' and cfg.update or {}
    if cfg.update.auto == nil then cfg.update.auto = true end
    return cfg.update
end

-- the address: typed here, else update-source.txt (shipped with EQmanager by whoever publishes it)
local function source(core, cfg)
    local o = opts(cfg)
    if trim(o.source or '') ~= '' then return trim(o.source), 'typed here' end
    local t = core.readFile(core.scriptDir .. '/update-source.txt')
    if t then
        for line in t:gmatch('[^\r\n]+') do
            local l = trim(line)
            if l ~= '' and not l:find('^#') then return l, 'update-source.txt' end
        end
    end
    return '', nil
end

local function tick(ctx)
    local core, cfg = ctx.core, ctx.cfg
    local Uu = upd(core)
    if not Uu then return end
    local o = opts(cfg)
    -- the newest version found last time shows straight away (the chip in the banner), until it is installed
    if not st.seeded then
        st.seeded = true
        if o.latest and Uu.cmp(core.version, o.latest) < 0 then core.shared.updateAvailable = o.latest end
    end
    -- the daily check
    if not st.want and st.phase == 'idle' and o.auto and os.time() >= st.nextAuto then
        st.nextAuto = os.time() + 3600
        if os.time() - (tonumber(o.lastCheck) or 0) > 86400 and source(core, cfg) ~= '' then st.want, st.quiet = 'check', true end
    end
    -- start what was asked (here, in the main loop - never while drawing)
    -- "Update now" from the banner in the main window: one click starts
    -- the update (the banner is the confirmation). If the newest version
    -- is already known, fetch it straight away; if not, check first and
    -- fetch as soon as the check says it is newer.
    if core.shared.updateGo then
        core.shared.updateGo = nil
        if st.job then
            st.autoFetch = true -- a check or download is already running; fetch when it lands
        elseif st.m and Uu.cmp(core.version, st.m.version) < 0 then
            st.want, st.confirm, st.err = 'fetch', false, ''
        else
            st.want, st.autoFetch, st.err = 'check', true, ''
        end
    end
    if st.want == 'check' then
        st.want = nil
        local job, err = Uu.check(core, (source(core, cfg)))
        if job then st.job, st.phase, st.err = job, 'checking', '' else st.err, st.phase = err, 'idle' end
    elseif st.want == 'fetch' and st.m then
        st.want = nil
        local job, err = Uu.fetch(core, st.m)
        if job then st.job, st.phase, st.err = job, 'downloading', '' else st.err, st.phase = err, 'checked' end
    end
    -- follow the running job
    if st.job then
        local res, log = Uu.poll(core, st.job)
        if res then
            local job = st.job
            st.job = nil
            if res ~= 'OK' then
                st.autoFetch = nil
                st.err = 'It did not work (' .. res .. '). ' .. (trim(log):sub(-300))
                st.phase = (job.name == 'check') and 'idle' or 'checked'
            elseif job.name == 'check' then
                local m, err = Uu.manifest(core)
                o.lastCheck = os.time(); core.markDirty()
                if not m then st.err, st.phase = err, 'idle'
                else
                    st.m, st.phase = m, 'checked'
                    local newer = Uu.cmp(core.version, m.version) < 0
                    core.shared.updateAvailable = newer and m.version or nil
                    o.latest = m.version
                    st.msg = newer and ('EQmanager ' .. m.version .. ' is out (you have ' .. core.version .. ').') or ('You have the newest (' .. core.version .. ').')
                    if st.autoFetch then
                        st.autoFetch = nil
                        if newer then st.want, st.confirm, st.err = 'fetch', false, '' end
                    end
                end
                st.quiet = nil
            elseif job.name == 'update' then
                st.phase = 'installing'
                local res2, err = Uu.install(core, st.m)
                if res2 then
                    st.done, st.phase = res2, 'installed'
                    core.shared.updateAvailable = nil
                    st.msg = string.format('EQmanager %s is in (%d files). Restart it to use it.', st.m.version, res2.files)
                else
                    st.err, st.phase = err, 'checked'
                end
            end
        elseif os.time() - st.job.started > 300 then
            st.err, st.job, st.phase = 'No answer in 5 minutes - the download window may have been closed.', nil, st.m and 'checked' or 'idle'
        end
    end
end

local function draw(ctx)
    local core, cfg = ctx.core, ctx.cfg
    local Uu = upd(core)
    if not Uu then ImGui.TextColored(0.96, 0.46, 0.46, 1, 'lib/updater.lua is missing.'); return end
    local o = opts(cfg)
    ImGui.TextColored(0.52, 0.86, 0.62, 1, esc(core.withIcon('FA_REFRESH', 'You have EQmanager ' .. tostring(core.version))))
    local src, from = source(core, cfg)
    ImGui.TextDisabled(esc('Updates from: ' .. (src ~= '' and (src .. '  (' .. tostring(from) .. ')') or '(not set yet)')))
    ImGui.SetNextItemWidth(420)
    st.srcEdit = st.srcEdit or (o.source or '')
    st.srcEdit = ImGui.InputText('##up_src', st.srcEdit) or st.srcEdit
    ImGui.SameLine()
    if ImGui.SmallButton('Use this address##up_setsrc') then o.source = trim(st.srcEdit); core.markDirty(); core.save() end
    if ImGui.IsItemHovered() then ImGui.SetTooltip('Only if you get EQmanager from somewhere else. Empty: update-source.txt decides.') end
    local a = ImGui.Checkbox('Check once a day by itself##up_auto', o.auto == true)
    if type(a) == 'boolean' and a ~= (o.auto == true) then o.auto = a; core.markDirty() end
    ImGui.Separator()
    -- what it is doing
    local busy = st.job ~= nil
    if busy then
        ImGui.TextColored(0.97, 0.83, 0.42, 1, esc(({ checking = 'Looking for a newer version...', downloading = 'Downloading, checking and unpacking...' })[st.phase] or 'Working...'))
    elseif ImGui.Button(core.withIcon('FA_SEARCH', 'Check for updates') .. '##up_check') then
        st.want, st.err, st.msg, st.confirm = 'check', '', '', false
    end
    if st.msg ~= '' then ImGui.TextColored(0.52, 0.86, 0.62, 1, esc(st.msg)) end
    if st.err ~= '' then ImGui.TextColored(0.96, 0.46, 0.46, 1, esc(st.err)) end
    local m = st.m
    if m and st.phase ~= 'installed' then
        local newer = Uu.cmp(core.version, m.version) < 0
        if m.notes and m.notes ~= '' then
            ImGui.TextColored(0.52, 0.86, 0.62, 1, esc('What is in ' .. tostring(m.version) .. (m.date and (' (' .. m.date .. ')') or '') .. ':'))
            ImGui.TextWrapped(esc(m.notes))
        end
        if m.minVersion and Uu.cmp(core.version, m.minVersion) < 0 then
            ImGui.TextColored(0.96, 0.78, 0.35, 1, esc('This update needs EQmanager ' .. m.minVersion .. ' or newer first - install that by hand.'))
        elseif newer and not busy then
            if not st.confirm then
                if ImGui.Button(core.withIcon('FA_DOWNLOAD', 'Update to ' .. tostring(m.version)) .. '##up_go') then st.confirm = true end
            else
                ImGui.TextColored(1, 0.85, 0.3, 1, 'Your EQmanager folder is backed up first; personal.lua and your own files stay.')
                if ImGui.Button(core.withIcon('FA_CHECK', 'Yes, update it') .. '##up_yes') then st.want, st.confirm, st.err = 'fetch', false, '' end
                ImGui.SameLine()
                if ImGui.SmallButton('Not now##up_no') then st.confirm = false end
            end
        end
    end
    if st.phase == 'installed' and st.done then
        ImGui.TextDisabled(esc('Backup of the old one: ' .. core.winPath(st.done.backup)))
        if ImGui.Button(core.withIcon('FA_REFRESH', 'Restart EQmanager here') .. '##up_restart') then Uu.restart(core, false) end
        ImGui.SameLine()
        if ImGui.Button('Restart it on every toon##up_restartall') then Uu.restart(core, true) end
        if ImGui.IsItemHovered() then ImGui.SetTooltip('Every toon on this PC uses the same lua folder, but each keeps running the old code until it restarts. Another PC needs its own update.') end
    end
    -- backups
    local bs = Uu.backups(core)
    if #bs > 0 and ImGui.CollapsingHeader(core.withIcon('FA_HISTORY', string.format('Backups (%d)', #bs)) .. '###up_backups') then
        for i, b in ipairs(bs) do
            if i > 10 then break end
            ImGui.PushID('upb' .. i)
            ImGui.Text(esc(b.name))
            ImGui.SameLine()
            if st.rollConfirm == b.name then
                if ImGui.SmallButton('Yes, put this one back##up_rbyes') then
                    local n, err = Uu.rollback(core, b)
                    st.rollConfirm = nil
                    if n then st.msg = string.format('Put back %s (%d files). Restart EQmanager to use it.', b.name, n); st.phase = 'installed'; st.done = { backup = b.path }
                    else st.err = tostring(err) end
                end
                ImGui.SameLine()
                if ImGui.SmallButton('No##up_rbno') then st.rollConfirm = nil end
            elseif ImGui.SmallButton('Roll back##up_rb') then st.rollConfirm = b.name end
            ImGui.PopID()
        end
    end
    ImGui.TextDisabled('Downloads with curl.exe and unpacks with tar.exe (both part of Windows 10 and 11), in a small minimized window.')
end

return {
    id = 'updates',
    label = 'Updates',
    group = 'Setup',
    icon = 'FA_REFRESH',
    order = 30,
    version = '1.32',
    draw = draw,
    tick = tick,
}
