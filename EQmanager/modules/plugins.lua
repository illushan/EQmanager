--[[
  Plugins - the MacroQuest plugins listed in MacroQuest.ini, which ones are
  loaded right now, and Load / Unload buttons for this toon.
  Unloading MQ2Lua would stop EQmanager itself, so it has no Unload button.
  Unloading MQ2Mono stops E3 on this toon, so it asks first.
  Normally a Load or Unload here is for now only; tick the box to also
  change whether the plugin loads when the game starts (MacroQuest.ini).
]]

local mq = require('mq')

local st = { list = nil, path = '', nextList = 0, loaded = {}, nextStatus = 0, msg = '', name = '', changeIni = false, okMono = false }

local function trim(s) return (tostring(s or ''):gsub('^%s+', ''):gsub('%s+$', '')) end
local function esc(s) return (tostring(s or ''):gsub('%%', '%%%%')) end

local function readIni(core)
    local path = core.configDir .. '/MacroQuest.ini'
    local text = core.readFile(path)
    if not text then return nil, path end
    local list, inSec = {}, false
    for line in (text .. '\n'):gmatch('([^\n]*)\n') do
        line = line:gsub('\r', '')
        local sec = line:match('^%s*%[(.-)%]')
        if sec then
            inSec = (sec:lower() == 'plugins')
        elseif inSec then
            local k, v = line:match('^%s*([^;=][^=]*)=(.*)$')
            if k then list[#list + 1] = { name = trim(k), auto = trim(v) == '1' } end
        end
    end
    table.sort(list, function(a, b) return a.name:lower() < b.name:lower() end)
    return list, path
end

local function isLoaded(name)
    local ok, v = pcall(function() return mq.TLO.Plugin(name).IsLoaded() end)
    return ok and v == true
end

-- what EQmanager uses a plugin for
local USES = { mq2nav = 'Maps and Nav to (/nav)', mq2easyfind = 'travel to another zone (/travelto)', mq2mono = 'E3 (unloading it stops E3)',
    mq2dannet = 'DanNet: talking to the other toons', mq2eqbc = 'EQBC (/bcaa) - E3 does this here', mq2lua = 'EQmanager itself' }

-- every plugin in MacroQuest's plugins folder, also those MacroQuest.ini does not list (PluginManager's idea)
local function folderPlugins(core)
    local dirs = { core.configDir .. '/../plugins' }
    pcall(function() local p = mq.TLO.MacroQuest.Path(); if p and p ~= '' then dirs[#dirs + 1] = tostring(p) .. '/plugins' end end)
    local out, seen = {}, {}
    for _, d in ipairs(dirs) do
        for _, f in ipairs(core.listDir(d)) do
            local n = f:match('^(.-)%.[dD][lL][lL]$')
            if n and n:lower():find('^mq2') and not seen[n:lower()] then seen[n:lower()] = true; out[#out + 1] = n end
        end
    end
    return out
end

local function tick(ctx)
    local now = os.time()
    if now >= st.nextList then
        st.nextList = now + 30
        st.list, st.path = readIni(ctx.core)
        if st.list then
            local have = {}
            for _, p in ipairs(st.list) do have[p.name:lower()] = true end
            for _, n in ipairs(folderPlugins(ctx.core)) do
                if not have[n:lower()] then st.list[#st.list + 1] = { name = n, auto = false, notInIni = true } end
            end
        end
    end
    if now >= st.nextStatus and st.list then
        st.nextStatus = now + 2
        for _, p in ipairs(st.list) do st.loaded[p.name:lower()] = isLoaded(p.name) end
    end
end

local function command(name, verb)
    return string.format('/plugin %s %s%s', name, verb, st.changeIni and '' or ' noauto')
end

local function draw(ctx)
    local core = ctx.core
    if not st.list then
        ImGui.TextWrapped(esc('MacroQuest.ini was not found at ' .. core.winPath(st.path) .. '.'))
        return
    end
    local n = 0
    for _, p in ipairs(st.list) do if st.loaded[p.name:lower()] then n = n + 1 end end
    local extra = 0
    for _, p in ipairs(st.list) do if p.notInIni then extra = extra + 1 end end
    ImGui.Text(esc(string.format('%d plugins (%d in MacroQuest.ini, %d more in the plugins folder), %d loaded now.', #st.list, #st.list - extra, extra, n)))
    local v = ImGui.Checkbox('Also change whether it loads when the game starts##pl_ini', st.changeIni)
    if type(v) == 'boolean' then st.changeIni = v end
    if st.msg ~= '' then ImGui.TextColored(0.52, 0.86, 0.62, 1, esc(st.msg)) end
    ImGui.Separator()
    for i, p in ipairs(st.list) do
        ImGui.PushID('pl_' .. i)
        local ok, err = pcall(function()
            local low = p.name:lower()
            local on = st.loaded[low]
            if low == 'mq2lua' then
                ImGui.TextDisabled('(EQmanager runs on it)')
            elseif on then
                local canUnload = (low ~= 'mq2mono') or st.okMono
                if ImGui.SmallButton('Unload') and canUnload then
                    core.runHere(command(p.name, 'unload'))
                    st.msg = 'Unloaded ' .. p.name .. ' on this toon.'
                    st.nextStatus = 0
                end
            else
                if ImGui.SmallButton('Load') then
                    core.runHere(command(p.name, 'load'))
                    st.msg = 'Loaded ' .. p.name .. ' on this toon.'
                    st.nextStatus = 0
                end
            end
            -- the same on every toon
            if low ~= 'mq2lua' then
                ImGui.SameLine()
                if on then
                    if ((low ~= 'mq2mono') or st.okMono) and ImGui.SmallButton('everywhere##pl_unall') then
                        core.send(command(p.name, 'unload')); st.msg = 'Unloading ' .. p.name .. ' on every toon.'; st.nextStatus = 0
                    end
                    if ImGui.IsItemHovered() then ImGui.SetTooltip('Unload it on every toon.') end
                else
                    if ImGui.SmallButton('everywhere##pl_ldall') then core.send(command(p.name, 'load')); st.msg = 'Loading ' .. p.name .. ' on every toon.'; st.nextStatus = 0 end
                    if ImGui.IsItemHovered() then ImGui.SetTooltip('Load it on every toon.') end
                end
            end
            ImGui.SameLine()
            if on then ImGui.TextColored(0.52, 0.86, 0.62, 1, esc(p.name)) else ImGui.Text(esc(p.name)) end
            ImGui.SameLine()
            ImGui.TextDisabled(esc((on and 'loaded' or 'not loaded') .. (p.notInIni and ', not in MacroQuest.ini' or (p.auto and ', loads at start' or ', off at start'))
                .. (USES[low] and ('  -  ' .. USES[low]) or '')))
            if low == 'mq2mono' and on then
                ImGui.SameLine()
                local c = ImGui.Checkbox('unloading it stops E3 here##pl_mono', st.okMono)
                if type(c) == 'boolean' then st.okMono = c end
            end
        end)
        if not ok then ImGui.TextColored(0.96, 0.46, 0.46, 1, esc(tostring(err))) end
        ImGui.PopID()
    end
    ImGui.Separator()
    ImGui.SetNextItemWidth(180)
    st.name = ImGui.InputText('##pl_name', st.name) or st.name
    ImGui.SameLine()
    if ImGui.SmallButton('Load this plugin##pl_loadany') and trim(st.name) ~= '' then
        core.runHere(command(trim(st.name), 'load'))
        st.msg = 'Asked MacroQuest to load ' .. trim(st.name) .. '.'
        st.nextList = 0
    end
    ImGui.TextDisabled('Load and Unload act on this toon; "everywhere" on every toon (Send to).')
end

return {
    id = 'plugins',
    label = 'Plugins',
    group = 'Tools',
    order = 20,
    version = '1.3',
    draw = draw,
    tick = tick,
}
