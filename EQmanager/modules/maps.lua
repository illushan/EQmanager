--[[
  Maps - EverQuest's own maps and World Atlas inside EQmanager, and Nav to (MQ2Nav).
               clickies as suggestions (from its scan), and buttons to add or remove tags;
    Zone map   the zone's map (EverQuest\maps\<zone>.txt and its layers) with you, your group (class
               colours) and your target live on it; mouse wheel, + / - buttons, + / - keys and
               double-click to zoom, drag (any button) to move, Follow me, Center on me,
               This floor only, places' names. Live mobs near you (red dots, named ones as
               diamonds) with a Target button. Click a spot: "Nav me here", "Nav everyone here"
               (Send to) or one toon - /nav locyxz. Click a mob: its name, level and distance.
    Atlas      the World Atlas pages (EverQuest\Atlas\Default) with their zones: click a zone for its
               map, a link for another page. Right-click a zone: travel there (needs MQ2EasyFind).
    Nav to     the map's places (search them), your own waypoints for this zone (save where you
               stand), a spawn by name, your target; who goes (you, everyone, one toon); Stop.
               Whether this zone has a nav mesh (MQ2Nav needs one).
  A map's x and y are the negatives of /loc (the usual rule): if your dot is not where you stand,
  tick "Flip" (Maps settings) and tell the AI.
]]

local mq = require('mq')

local st = { view = 1, zone = nil, zoom = nil, cx = 0, cy = 0, follow = true, floor = false, labels = true, pick = nil, find = '', page = 'Default',
    spawnName = '', wpName = '', msg = '', nextPos = 0, pos = {}, zoneList = nil, zoneFind = '', nextSpawn = 0, spawnList = {}, spawnNote = nil,
    mobPick = nil, mobScreen = {}, hoverPlace = nil, hoverPlaceD = nil, hoverMob = nil, hoverMobD = nil, justDbl = false, mobRadiusTxt = nil }

local function esc(s) return (tostring(s or ''):gsub('%%', '%%%%')) end
local function trim(s) return (tostring(s or ''):gsub('^%s+', ''):gsub('%s+$', '')) end

local D = nil
local function data(core)
    if D == nil then
        local f = loadfile(core.scriptDir .. '/lib/mapdata.lua')
        local ok, m = false, nil
        if f then ok, m = pcall(f) end
        D = (ok and type(m) == 'table') and m or false
    end
    return D or nil
end

local SW = nil
local function watch(core)
    if SW == nil then
        local f = loadfile(core.scriptDir .. '/lib/spawnwatch.lua')
        local ok, m = false, nil
        if f then ok, m = pcall(f) end
        SW = (ok and type(m) == 'table') and m or false
    end
    return SW or nil
end

local function opts(cfg)
    cfg.maps = type(cfg.maps) == 'table' and cfg.maps or {}
    return cfg.maps
end

local function v2(x, y) if ImVec2 then return ImVec2(x, y) end; return { x = x, y = y } end
local function U32(r, g, b, a)
    local ok, c = pcall(ImGui.GetColorU32, r, g, b, a or 1)
    if ok and c then return c end
    if ImVec4 then ok, c = pcall(ImGui.GetColorU32, ImVec4(r, g, b, a or 1)); if ok then return c end end
    return 0xFFFFFFFF
end
local function xy(v, w) if type(v) == 'table' then return v.x, v.y end; return v, w end

-- where everyone is (map coordinates), read a few times a second
local function positions(core, M)
    local now = os.clock()
    if now < st.nextPos then return st.pos end
    st.nextPos = now + 0.2
    local flip = M.flip and -1 or 1
    local out = {}
    local function add(sp, kind)
        local ok, X, Y, Z, name, class, heading = pcall(function() return sp.X(), sp.Y(), sp.Z(), sp.CleanName(), sp.Class.Name(), sp.Heading.Degrees() end)
        if ok and tonumber(X) and tonumber(Y) then
            out[#out + 1] = { x = -X * flip, y = -Y * flip, z = tonumber(Z) or 0, name = tostring(name or '?'), class = class, kind = kind, heading = tonumber(heading) }
        end
    end
    pcall(function() add(mq.TLO.Me, 'me') end)
    pcall(function()
        local n = tonumber(mq.TLO.Group.Members()) or 0
        for i = 1, n do local m = mq.TLO.Group.Member(i); if m and m.Spawn and m.Spawn() then add(m.Spawn, 'group') end end
    end)
    pcall(function() if mq.TLO.Target() then add(mq.TLO.Target, 'target') end end)
    st.pos = out
    return out
end

-- place-marker look by kind (DD.kind in lib/mapdata.lua): a colour and a shape each, so kinds read at a glance
local KIND_STYLE = {
    ['Zone lines'] = { c = { 1.00, 0.38, 0.38 }, shape = 'diamond' },
    ['Banks'] = { c = { 1.00, 0.85, 0.30 }, shape = 'square' },
    ['Merchants'] = { c = { 0.45, 0.90, 0.50 }, shape = 'circle' },
    ['Guildmasters'] = { c = { 0.75, 0.60, 1.00 }, shape = 'triangle' },
    ['Tradeskill'] = { c = { 1.00, 0.50, 0.85 }, shape = 'square' },
    ['Ground spawns'] = { c = { 0.35, 0.85, 0.90 }, shape = 'circle' },
    ['Quests'] = { c = { 1.00, 0.62, 0.25 }, shape = 'diamond' },
    ['Soulbinders'] = { c = { 0.70, 0.82, 1.00 }, shape = 'cross' },
}

-- the map's backgrounds: Parchment (EQmanager's parchment, art\parchment.png, tiled; a warm gradient if it cannot load),
-- Light, and the old Dark. Each has its colours for walls without one, text, the halo behind names, the grid,
-- the little panels (scale bar, compass) and the frame.
local THEMES = {
    Parchment = { light = true, bg = { 0.89, 0.83, 0.69 }, bg2 = { 0.80, 0.71, 0.54 }, tex = 'parchment.png', wall = { 0.32, 0.25, 0.16 },
        text = { 0.22, 0.15, 0.08 }, halo = { 0.99, 0.96, 0.88 }, grid = { 0.45, 0.34, 0.18, 0.25 }, panel = { 0.99, 0.96, 0.88, 0.82 }, frame = { 0.46, 0.32, 0.15 } },
    Light = { light = true, bg = { 0.95, 0.96, 0.98 }, bg2 = { 0.86, 0.89, 0.93 }, wall = { 0.24, 0.28, 0.36 },
        text = { 0.12, 0.15, 0.22 }, halo = { 1, 1, 1 }, grid = { 0.30, 0.36, 0.48, 0.20 }, panel = { 1, 1, 1, 0.85 }, frame = { 0.52, 0.58, 0.70 } },
    Dark = { light = false, bg = { 0.05, 0.06, 0.09 }, bg2 = { 0.08, 0.10, 0.15 }, wall = { 0.62, 0.66, 0.74 },
        text = { 0.95, 0.93, 0.85 }, halo = { 0, 0, 0 }, grid = { 0.70, 0.75, 0.85, 0.16 }, panel = { 0.05, 0.06, 0.09, 0.65 }, frame = { 0.30, 0.36, 0.48 } },
}
local THEME_NAMES = { 'Parchment', 'Light', 'Dark' }
local function theme(M) return THEMES[M.bg or 'Parchment'] or THEMES.Parchment end
-- a wall's colour on this background: the map's own (Brewall drew them for a light map); too pale ones darkened
local function wallColour(T, r, g, b)
    local sum = r + g + b
    if T.light then
        if sum < 0.12 then return T.wall[1], T.wall[2], T.wall[3] end
        local lum = 0.3 * r + 0.59 * g + 0.11 * b
        if lum > 0.62 then local k = 0.45 / lum; return r * k, g * k, b * k end
        return r, g, b
    end
    if sum < 0.6 then return T.wall[1], T.wall[2], T.wall[3] end
    return r, g, b
end
-- text with a soft halo, so names read over walls and parchment
local function haloText(dl, x, y, col, haloCol, txt)
    for _, o in ipairs({ { -1, 0 }, { 1, 0 }, { 0, -1 }, { 0, 1 } }) do pcall(function() dl:AddText(v2(x + o[1], y + o[2]), haloCol, txt) end) end
    pcall(function() dl:AddText(v2(x, y), col, txt) end)
end

-- one place marker: a shape in its kind's colour (with a drop shadow). The filled-shape calls are tried first;
-- if this MQ2Lua build does not have them, plain lines draw the same shape instead.
local drawMarkerFlat
local function drawMarker(dl, shape, sx, sy, col, r)
    drawMarkerFlat(dl, shape, sx + 1.4, sy + 1.6, U32(0, 0, 0, 0.38), r)
    drawMarkerFlat(dl, shape, sx, sy, col, r)
end
drawMarkerFlat = function(dl, shape, sx, sy, col, r)
    if shape == 'square' then
        pcall(function() dl:AddRectFilled(v2(sx - r, sy - r), v2(sx + r, sy + r), col, 1) end)
    elseif shape == 'diamond' then
        local ok = pcall(function() dl:AddQuadFilled(v2(sx, sy - r - 1), v2(sx + r + 1, sy), v2(sx, sy + r + 1), v2(sx - r - 1, sy), col) end)
        if not ok then
            pcall(function() dl:AddLine(v2(sx, sy - r - 1), v2(sx + r + 1, sy), col, 1.5) end)
            pcall(function() dl:AddLine(v2(sx + r + 1, sy), v2(sx, sy + r + 1), col, 1.5) end)
            pcall(function() dl:AddLine(v2(sx, sy + r + 1), v2(sx - r - 1, sy), col, 1.5) end)
            pcall(function() dl:AddLine(v2(sx - r - 1, sy), v2(sx, sy - r - 1), col, 1.5) end)
        end
    elseif shape == 'triangle' then
        local ok = pcall(function() dl:AddTriangleFilled(v2(sx, sy - r - 1), v2(sx + r + 1, sy + r), v2(sx - r - 1, sy + r), col) end)
        if not ok then
            pcall(function() dl:AddLine(v2(sx, sy - r - 1), v2(sx + r + 1, sy + r), col, 1.5) end)
            pcall(function() dl:AddLine(v2(sx + r + 1, sy + r), v2(sx - r - 1, sy + r), col, 1.5) end)
            pcall(function() dl:AddLine(v2(sx - r - 1, sy + r), v2(sx, sy - r - 1), col, 1.5) end)
        end
    elseif shape == 'cross' then
        pcall(function() dl:AddLine(v2(sx - r, sy), v2(sx + r, sy), col, 2) end)
        pcall(function() dl:AddLine(v2(sx, sy - r), v2(sx, sy + r), col, 2) end)
    else
        pcall(function() dl:AddCircleFilled(v2(sx, sy), r, col) end)
    end
end

-- an ImGuiKey value for a key, if this MQ2Lua build exposes the ImGuiKey table;
-- otherwise Dear ImGui's standard number for it. (Keyboard zoom is best-effort:
-- the + / - buttons always work even if the key calls do not exist here.)
local function keyCode(names, fallback)
    if type(ImGuiKey) == 'table' then
        for _, n in ipairs(names) do if ImGuiKey[n] then return ImGuiKey[n] end end
    end
    return fallback
end

-- a hand cursor over the map canvas, so it is plain the map can be grabbed.
-- Best-effort: if this MQ2Lua build has no mouse-cursor call, nothing happens
-- and the map works as before.
local function setHandCursor()
    if type(ImGui.SetMouseCursor) ~= 'function' then return end
    if type(ImGuiMouseCursor) == 'table' and ImGuiMouseCursor.Hand then
        pcall(ImGui.SetMouseCursor, ImGuiMouseCursor.Hand)
    else
        pcall(ImGui.SetMouseCursor, 7) -- Dear ImGui ImGuiMouseCursor_Hand
    end
end

-- live spawns near you, refreshed twice a second. First try mq.getAllSpawns() (the
-- documented way in newer MQ2Lua); otherwise count + NearestSpawn. Nothing here is
-- trusted: every call is pcall-guarded, and if no spawn call exists at all the list
-- stays empty with a note saying so.
local function spawns(core, M)
    local now = os.clock()
    if now < (st.nextSpawn or 0) then return st.spawnList or {} end
    st.nextSpawn = now + 0.5
    st.spawnList = {}
    st.spawnNote = nil
    if not (M.mobs == true) then return st.spawnList end
    local pos = positions(core, M)
    local me = nil
    for _, p in ipairs(pos) do if p.kind == 'me' then me = p end end
    if not me then return st.spawnList end
    local flip = M.flip and -1 or 1
    local radius = tonumber(M.mobRadius) or 400
    if radius < 50 then radius = 50 elseif radius > 2000 then radius = 2000 end
    local myName = tostring(core.me() or ''):lower()
    local got = {}
    local function add(sp)
        if type(sp) ~= 'table' and type(sp) ~= 'userdata' then return end
        local ok, X, Y, Z, typ, name = pcall(function() return sp.X(), sp.Y(), sp.Z(), sp.Type(), sp.CleanName() end)
        if not ok or not tonumber(X) or not tonumber(Y) then return end
        if tostring(typ or '') == 'Pet' then return end
        local nm = tostring(name or '')
        if tostring(typ or '') == 'PC' and nm:lower() == myName then return end
        local x, y = -tonumber(X) * flip, -tonumber(Y) * flip
        local dist = math.sqrt((x - me.x) ^ 2 + (y - me.y) ^ 2)
        if dist > radius then return end
        local lvl, named, id = nil, false, nil
        pcall(function() lvl = sp.Level() end)
        pcall(function() named = sp.Named() end)
        pcall(function() id = sp.ID() end)
        if (M.namedOnly == true) and named ~= true then return end
        local kind = 'npc'
        if named == true then kind = 'named'
        elseif tostring(typ or '') == 'PC' then kind = 'pc'
        elseif tostring(typ or '') == 'Corpse' then kind = 'corpse' end
        got[#got + 1] = { x = x, y = y, z = tonumber(Z) or 0, name = nm, level = tonumber(lvl), dist = dist, kind = kind, id = id, sp = sp }
    end
    local used = false
    if type(mq.getAllSpawns) == 'function' then
        local ok, all = pcall(mq.getAllSpawns)
        if ok and type(all) == 'table' then
            used = true
            for _, sp in pairs(all) do add(sp) end
        end
    end
    if not used then
        -- older MQ2Lua: walk the nearest spawns of each kind
        local anyCount = false
        for _, search in ipairs({ 'npc', 'pc', 'corpse' }) do
            local okN, n = pcall(function() return mq.TLO.SpawnCount(search)() end)
            if okN and tonumber(n) then
                anyCount = true
                for i = 1, math.min(tonumber(n), 200) do
                    local okS, sp = pcall(function() return mq.TLO.NearestSpawn(i .. ', ' .. search) end)
                    if okS and sp then add(sp) end
                    if #got >= 400 then break end
                end
            end
            if #got >= 400 then break end
        end
        if not anyCount then
            st.spawnNote = 'Live spawns need a newer MQ2Lua (no spawn list call here).'
            return st.spawnList
        end
    end
    table.sort(got, function(a, b) return a.dist < b.dist end)
    while #got > 150 do table.remove(got) end
    st.spawnList = got
    return got
end

-- target a mob from the map: its own DoTarget first, then by spawn ID, then /target by name
local function targetMob(core, mp)
    local done = false
    if mp.sp then done = pcall(function() mp.sp.DoTarget() end) end
    if not done and mp.id then
        done = pcall(function() local s = mq.TLO.Spawn(mp.id); if s then s.DoTarget() end end)
    end
    if not done and mp.name and mp.name ~= '' then core.runHere('/target ' .. mp.name) end
end

-- the nav commands
local function navCmd(locY, locX, z) return string.format('/nav locyxz %.1f %.1f %.1f', locY, locX, z or 0) end
local function navTo(core, who, cmd)
    if who == 'me' then core.runHere(cmd)
    elseif who == 'all' then core.send(cmd)
    else core.sendTo(who, cmd) end
    st.msg = (who == 'me' and 'You' or (who == 'all' and 'Everyone' or who)) .. ': ' .. cmd
end
local function meshLoaded()
    local ok, v = pcall(function() return mq.TLO.Navigation.MeshLoaded() end)
    if ok then return v == true end
    return nil
end
local function easyFind()
    local ok, v = pcall(function() return mq.TLO.Plugin('MQ2EasyFind').IsLoaded() end)
    return ok and v == true
end

local function whoButtons(core, id, cmd)
    if ImGui.SmallButton(core.withIcon('FA_LOCATION_ARROW', 'Nav me') .. '##' .. id .. '_me') then navTo(core, 'me', cmd) end
    ImGui.SameLine()
    if ImGui.SmallButton(core.withIcon('FA_USERS', 'Nav everyone (Send to)') .. '##' .. id .. '_all') then navTo(core, 'all', cmd) end
    for i, n in ipairs(core.rosterNames and core.rosterNames() or {}) do
        if tostring(n):lower() ~= core.me():lower() then
            ImGui.SameLine()
            if ImGui.SmallButton(esc(n) .. '##' .. id .. '_t' .. i) then navTo(core, n, cmd) end
        end
    end
end

---------------------------------------------------------------------------
-- Zone map
---------------------------------------------------------------------------
local function currentZone()
    local ok, z = pcall(function() return mq.TLO.Zone.ShortName() end)
    return ok and z and tostring(z):lower() or nil
end

local TEX = {}
local function tex(path)
    if TEX[path] ~= nil then return TEX[path] or nil end
    TEX[path] = false
    if mq.CreateTexture then
        local ok, t = pcall(mq.CreateTexture, path)
        if ok and t then TEX[path] = t end
    end
    return TEX[path] or nil
end

local function drawZoneMap(core, cfg)
    local DD = data(core)
    local M = opts(cfg)
    local game = core.path('game')
    if not game then ImGui.TextColored(0.96, 0.78, 0.35, 1, 'The EverQuest folder is not known yet (Files > Locations).'); return end
    local here = currentZone()
    st.zone = st.zone or here
    -- which zone: its real name (from the Atlas), any zone with a map can be shown
    local names = DD.zoneNames and DD.zoneNames(game, core.listDir) or {}
    local function long(z) return names[tostring(z or '')] or tostring(z or '?') end
    local function show(z)
        st.zone, st.zoom, st.zoomT, st.panT, st.pick, st.zoneFind, st.followNote = z, nil, nil, nil, nil, '', nil
        M.recent = type(M.recent) == 'table' and M.recent or {}
        for i = #M.recent, 1, -1 do if M.recent[i] == z then table.remove(M.recent, i) end end
        table.insert(M.recent, 1, z)
        while #M.recent > 8 do table.remove(M.recent) end
        core.markDirty()
    end
    local inZone = (here ~= nil and st.zone == here)
    ImGui.TextColored(0.52, 0.86, 0.62, 1, esc(core.withIcon('FA_MAP', long(st.zone) .. (long(st.zone) ~= tostring(st.zone) and ('  (' .. tostring(st.zone) .. ')') or ''))))
    if here and not inZone then
        ImGui.SameLine()
        ImGui.TextColored(0.96, 0.78, 0.35, 1, esc('- another zone: you are in ' .. long(here)))
        ImGui.SameLine()
        if ImGui.SmallButton('Back to my zone##mp_here') then show(here) end
    end
    -- the zone dropdown: every zone with a map, by part of the world (the World Atlas pages), a filter at the top
    st.zoneList = st.zoneList or DD.zones(game, core.listDir, M.set)
    ImGui.SetNextItemWidth(240)
    local comboOpen = ImGui.BeginCombo('##mp_zcombo', esc(long(st.zone)))
    if not comboOpen and ImGui.IsItemHovered() then ImGui.SetTooltip('Every zone with a map, by part of the world. Pick one to look at it.') end
    if comboOpen then
        local hasMap = {}
        for _, z in ipairs(st.zoneList or {}) do hasMap[z] = true end
        ImGui.SetNextItemWidth(220)
        st.zoneComboFind = ImGui.InputText(core.withIcon('FA_SEARCH', 'Filter') .. '##mp_zcf', st.zoneComboFind or '') or st.zoneComboFind
        if ImGui.IsItemHovered() then ImGui.SetTooltip('Part of a zone\'s name (crescent, knowledge...) or a part of the world (Luclin, Kunark, Planes...).') end
        local f = trim(st.zoneComboFind or ''):lower()
        local function matches(z) local ln = long(z); return f == '' or z:find(f, 1, true) or ln:lower():find(f, 1, true) end
        local function item(z, tag, idp)
            local ln = long(z)
            local pushed = 0
            if z == st.zone and ImGuiCol then if pcall(ImGui.PushStyleColor, ImGuiCol.Text, 0.97, 0.83, 0.42, 1) then pushed = 1 end end
            if ImGui.Selectable(esc(ln .. (ln ~= z and ('  (' .. z .. ')') or '') .. (tag or '')) .. '##mp_zc_' .. (idp or '') .. z, false) then
                show(z); pcall(ImGui.CloseCurrentPopup)
            end
            if pushed > 0 then pcall(ImGui.PopStyleColor, pushed) end
        end
        if f == '' and here and hasMap[here] then ImGui.TextDisabled('Your zone'); item(here, '  - you are here', 'me_') end
        if f == '' and type(M.recent) == 'table' and #M.recent > 0 then
            local any = false
            for _, z in ipairs(M.recent) do
                if hasMap[z] and z ~= here then
                    if not any then ImGui.TextDisabled('Recent'); any = true end
                    item(z, nil, 'rec_')
                end
            end
        end
        local G = (DD.zoneGroups and DD.zoneGroups(game, core.listDir)) or { groups = {}, of = {} }
        local count = 0
        local function groupList(title, zones)
            -- the filter matches a zone's name, or a part of the world ("luclin" shows all of Luclin)
            local whole = f ~= '' and tostring(title):lower():find(f, 1, true)
            local list = {}
            for _, z in ipairs(zones) do if hasMap[z] and (whole or matches(z)) then list[#list + 1] = z end end
            if #list == 0 then return end
            table.sort(list, function(a, b) return long(a):lower() < long(b):lower() end)
            ImGui.TextColored(0.52, 0.86, 0.62, 1, esc(string.format('%s (%d)', title, #list)))
            for _, z in ipairs(list) do item(z); count = count + 1 end
        end
        for _, g in ipairs(G.groups) do groupList(g.name, g.zones) end
        local others = {}
        for _, z in ipairs(st.zoneList or {}) do if not G.of[z] then others[#others + 1] = z end end
        groupList('Other zones', others)
        if count == 0 then ImGui.TextDisabled('No zone with a map has that in its name.') end
        ImGui.EndCombo()
    end
    ImGui.SameLine()
    ImGui.SetNextItemWidth(200)
    st.zoneFind = ImGui.InputText(core.withIcon('FA_SEARCH', 'Show another zone') .. '##mp_zfind', st.zoneFind) or st.zoneFind
    if ImGui.IsItemHovered() then ImGui.SetTooltip('Type part of a zone\'s name (Plane of Knowledge, crescent...): every zone with a map can be shown. The Atlas tab is another way in.') end
    local needle = trim(st.zoneFind):lower()
    if needle ~= '' then
        st.zoneList = st.zoneList or DD.zones(game, core.listDir, M.set)
        local hits = {}
        for _, z in ipairs(st.zoneList) do
            local ln = long(z)
            if z:find(needle, 1, true) or ln:lower():find(needle, 1, true) then hits[#hits + 1] = { z = z, ln = ln } end
        end
        table.sort(hits, function(a, b) return a.ln:lower() < b.ln:lower() end)
        for i, h in ipairs(hits) do
            if i > 18 then ImGui.TextDisabled(esc(string.format('(%d more - type more of the name)', #hits - 18))); break end
            if (i - 1) % 3 ~= 0 then ImGui.SameLine() end
            if ImGui.SmallButton(esc(h.ln ~= h.z and (h.ln .. ' (' .. h.z .. ')') or h.z) .. '##mp_z_' .. h.z) then show(h.z) end
        end
        if #hits == 0 then ImGui.TextDisabled('No zone map has that in its name.') end
    elseif type(M.recent) == 'table' and #M.recent > 0 then
        ImGui.SameLine()
        ImGui.TextDisabled('Recent:')
        for i, z in ipairs(M.recent) do
            if z ~= st.zone then
                ImGui.SameLine()
                if ImGui.SmallButton(esc(long(z)) .. '##mp_rec' .. i) then show(z) end
            end
        end
    end
    local m = DD.load(game, st.zone, M.set)
    if not m then ImGui.TextColored(0.96, 0.78, 0.35, 1, esc('No map for ' .. tostring(st.zone) .. ' in ' .. core.winPath(game .. '/maps') .. '.')); return end
    -- canvas size, worked out before the buttons so the zoom % is right
    local availW = 600
    pcall(function() local a, b = ImGui.GetContentRegionAvail(); if type(a) == 'table' then a = a.x end; if tonumber(a) then availW = math.max(240, a) end end)
    local W, H = availW, math.max(260, math.min(560, availW * 0.75))
    local mw, mh = m.maxX - m.minX, m.maxY - m.minY
    local fitZ = math.min(W / math.max(1, mw), H / math.max(1, mh)) * 0.95
    local b1 = ImGui.Checkbox('Follow me##mp_follow', st.follow); if type(b1) == 'boolean' then if b1 then st.followNote = nil end; st.follow = b1 end
    ImGui.SameLine(); local b2 = ImGui.Checkbox('This floor only##mp_floor', st.floor); if type(b2) == 'boolean' then st.floor = b2 end
    ImGui.SameLine(); local b3 = ImGui.Checkbox('Names##mp_labels', st.labels); if type(b3) == 'boolean' then st.labels = b3 end
    ImGui.SameLine(); local b4 = ImGui.Checkbox('Flip##mp_flip', M.flip == true); if type(b4) == 'boolean' and b4 ~= (M.flip == true) then M.flip = b4; core.markDirty() end
    if ImGui.IsItemHovered() then ImGui.SetTooltip('Tick if your dot is not where you stand (the map\'s x and y the other way round from /loc).') end
    -- zoom: limits from this map's size (a third of Fit to 80 times it), smooth steps, a slider
    local minZ, maxZ = fitZ * 0.35, math.min(60, math.max(fitZ * 80, 2))
    st.zoomT = st.zoomT or st.zoom or fitZ
    local function setZoomT(v, keepFollow) st.zoomT = math.max(minZ, math.min(maxZ, v)); st.anchor = 'center'; if not keepFollow then st.follow = st.follow end end
    ImGui.SameLine()
    ImGui.SetNextItemWidth(92)
    local bi = 1
    for i, n in ipairs(THEME_NAMES) do if n == (M.bg or 'Parchment') then bi = i end end
    local nb = ImGui.Combo('##mp_bg', bi, THEME_NAMES, #THEME_NAMES)
    if type(nb) == 'number' and THEME_NAMES[nb] and nb ~= bi then M.bg = THEME_NAMES[nb]; core.markDirty() end
    if ImGui.IsItemHovered() then ImGui.SetTooltip('The map\'s background: Parchment, Light or Dark.') end
    ImGui.SameLine(); if ImGui.SmallButton('Fit##mp_fit') then st.zoomT = fitZ; st.panT = { (m.minX + m.maxX) / 2, (m.minY + m.maxY) / 2 }; st.anchor = nil; st.follow = false end
    ImGui.SameLine(); if ImGui.SmallButton('-##mp_zout') then setZoomT((st.zoomT or fitZ) / 1.5) end
    ImGui.SameLine()
    ImGui.SetNextItemWidth(110)
    local pct = ((st.zoomT or fitZ) / fitZ) * 100
    local okS, np = pcall(ImGui.SliderFloat, '##mp_zslide', pct, minZ / fitZ * 100, maxZ / fitZ * 100, '%.0f%%', (ImGuiSliderFlags and ImGuiSliderFlags.Logarithmic) or 0)
    if not okS then okS, np = pcall(ImGui.SliderFloat, '##mp_zslide', pct, minZ / fitZ * 100, maxZ / fitZ * 100) end
    if okS and type(np) == 'number' and math.abs(np - pct) > 0.5 then setZoomT(fitZ * np / 100) end
    if ImGui.IsItemHovered() then ImGui.SetTooltip(esc('Zoom (100% = the whole map). Mouse wheel over the map: zoom where the mouse is; Ctrl + wheel: finer.')) end
    ImGui.SameLine(); if ImGui.SmallButton('+##mp_zin') then setZoomT((st.zoomT or fitZ) * 1.5) end
    ImGui.SameLine(); if ImGui.SmallButton('Zoom to me##mp_zme') then
        for _, p in ipairs(positions(core, M)) do if p.kind == 'me' then st.panT = { p.x, p.y }; st.zoomT = math.max(minZ, math.min(maxZ, fitZ * 6)); st.anchor = nil end end
    end
    ImGui.SameLine(); if ImGui.SmallButton('Center on me##mp_center') then for _, p in ipairs(positions(core, M)) do if p.kind == 'me' then st.panT = { p.x, p.y }; st.follow = false end end end
    -- live mobs on the map
    local b5 = ImGui.Checkbox('Mobs##mp_mobs', M.mobs == true); if type(b5) == 'boolean' and b5 ~= (M.mobs == true) then M.mobs = b5; core.markDirty() end
    ImGui.SameLine(); local b6 = ImGui.Checkbox('Named only##mp_namedonly', M.namedOnly == true); if type(b6) == 'boolean' and b6 ~= (M.namedOnly == true) then M.namedOnly = b6; core.markDirty() end
    ImGui.SameLine(); ImGui.SetNextItemWidth(64)
    st.mobRadiusTxt = st.mobRadiusTxt or tostring(M.mobRadius or 400)
    st.mobRadiusTxt = ImGui.InputText('radius##mp_mobr', st.mobRadiusTxt) or st.mobRadiusTxt
    local rNum = tonumber(st.mobRadiusTxt)
    if rNum and math.floor(rNum) ~= (M.mobRadius or 400) then M.mobRadius = math.max(50, math.min(2000, math.floor(rNum))); core.markDirty() end
    if ImGui.IsItemHovered() then ImGui.SetTooltip('How far out mobs show, in map units (50 to 2000).') end
    if st.spawnNote then ImGui.SameLine(); ImGui.TextDisabled(esc(st.spawnNote)) end
    -- what the mouse does (right above the canvas, where it is seen) and, when a
    -- drag has just turned Follow off, what happened
    ImGui.TextDisabled('Drag the map to move it  ·  wheel zooms where the mouse is  ·  double-click zooms in  ·  click a spot to centre on it')
    if st.followNote and not st.follow then
        ImGui.TextColored(0.96, 0.78, 0.35, 1, 'Following off - tick Follow me to track you again.')
    end
    -- the canvas
    local ox, oy = xy(ImGui.GetCursorScreenPos())
    ox, oy = tonumber(ox) or 0, tonumber(oy) or 0
    if not st.zoom then
        st.zoom, st.zoomT = fitZ, fitZ
        st.cx, st.cy = (m.minX + m.maxX) / 2, (m.minY + m.maxY) / 2
        st.anchor, st.panT = nil, nil
    end
    -- animate: zoom toward st.zoomT keeping the anchor (the point under the mouse, or the middle) still, pan toward st.panT
    do
        local now = os.clock()
        local dt = math.max(0, math.min(0.1, now - (st.lastFrame or now)))
        st.lastFrame = now
        local k = 1 - math.exp(-dt * 14)
        if dt == 0 then k = 1 end
        local zT = st.zoomT or st.zoom
        if math.abs(math.log(zT / st.zoom)) > 0.002 then
            local a = st.anchor
            local wx, wy, mx, my
            if type(a) == 'table' then wx, wy, mx, my = a.wx, a.wy, a.mx, a.my end
            local newZ = math.exp(math.log(st.zoom) + (math.log(zT) - math.log(st.zoom)) * k)
            st.zoom = newZ
            if wx then st.cx, st.cy = wx - (mx - ox - W / 2) / newZ, wy - (my - oy - H / 2) / newZ end
        else
            st.zoom, st.anchor = zT, nil
        end
        if st.panT then
            st.cx = st.cx + (st.panT[1] - st.cx) * k
            st.cy = st.cy + (st.panT[2] - st.cy) * k
            if math.abs(st.panT[1] - st.cx) < 0.5 and math.abs(st.panT[2] - st.cy) < 0.5 then st.cx, st.cy, st.panT = st.panT[1], st.panT[2], nil end
        end
    end
    local pos = positions(core, M)
    local me = nil
    for _, p in ipairs(pos) do if p.kind == 'me' then me = p end end
    if not inZone then pos, me = {}, nil end          -- another zone's map: nobody of yours is on it
    local z = st.zoom
    local function S(x, y) return ox + W / 2 + (x - st.cx) * z, oy + H / 2 + (y - st.cy) * z end
    local function back(sx, sy) return st.cx + (sx - ox - W / 2) / z, st.cy + (sy - oy - H / 2) / z end
    -- zoom keeping the point under the mouse still (wheel, double-click, + / - keys)
    local function zoomAt(mx, my, factor)
        local minZ2, maxZ2 = fitZ * 0.35, math.min(60, math.max(fitZ * 80, 2))
        st.zoomT = math.max(minZ2, math.min(maxZ2, (st.zoomT or st.zoom) * factor))
        if st.follow and me and st.zone == here then
            st.anchor = 'center'          -- following: zoom around you, and keep following
        else
            local wx, wy = back(mx, my)
            st.anchor = { wx = wx, wy = wy, mx = mx, my = my }
            st.panT = nil
        end
    end
    -- the mouse: worked out from the mouse position and the canvas rectangle
    -- alone. The old path gated everything on the invisible button being
    -- hovered (IsItemHovered) and on IsMouseDragging / GetMouseDragDelta -
    -- in this build both failed silently, so a drag did nothing and the
    -- wheel did nothing. GetMousePos and IsMouseDown are the only mouse
    -- calls used now; the button below only reserves the canvas space.
    local okB = pcall(ImGui.InvisibleButton, '##mp_canvas', W, H)
    if not okB then pcall(ImGui.InvisibleButton, '##mp_canvas', v2(W, H)) end
    local mx, my = xy(ImGui.GetMousePos())
    local hovered = tonumber(mx) and tonumber(my) and mx >= ox and mx <= ox + W and my >= oy and my <= oy + H
    if hovered then setHandCursor() end
    local function mouseDown(btn)
        if type(ImGui.IsMouseDown) ~= 'function' then return false end
        local ok, d = pcall(ImGui.IsMouseDown, btn)
        return ok and d == true
    end
    if hovered then
        -- wheel: zoom where the mouse is (Ctrl: finer). GetIO does not
        -- error here; if this build reports no wheel at all the + / -
        -- buttons and the + / - keys below still zoom.
        local okIO, io = pcall(ImGui.GetIO)
        local wheel = okIO and io and tonumber(io.MouseWheel) or 0
        if wheel ~= 0 then
            local ctrl = false
            pcall(function() ctrl = io.KeyCtrl == true end)
            zoomAt(mx, my, (ctrl and 1.06 or 1.2) ^ wheel)
        end
        -- keyboard zoom (+ / -) while the canvas is hovered, unless typing somewhere
        if type(ImGui.IsKeyPressed) == 'function' then
            local wantText = false
            if okIO and io then pcall(function() wantText = io.WantTextInput == true end) end
            if not wantText then
                local okP, pressedP = pcall(ImGui.IsKeyPressed, keyCode({ 'Equal', 'KeypadAdd' }, 602))
                if okP and pressedP then zoomAt(mx, my, 1.25) end
                local okM, pressedM = pcall(ImGui.IsKeyPressed, keyCode({ 'Minus', 'KeypadSubtract' }, 598))
                if okM and pressedM then zoomAt(mx, my, 0.8) end
            end
        end
        -- double-click zooms in on the cursor (the pick from the first click is cleared)
        if type(ImGui.IsMouseDoubleClicked) == 'function' then
            local okDbl, dbl = pcall(ImGui.IsMouseDoubleClicked, 0)
            if okDbl and dbl then
                zoomAt(mx, my, 2)
                st.justDbl = true
                st.pick = nil
            end
        end
    end
    -- drag, tracked frame to frame from the mouse position alone: a press
    -- that starts inside the canvas starts a drag; while it is held the map
    -- follows the mouse; on release, if the mouse barely moved it was a
    -- click, not a drag. Only one button drags at a time.
    if st.dragBtn == nil then
        if hovered and type(ImGui.IsMouseDown) == 'function' then
            for _, b in ipairs({ 0, 1, 2 }) do
                if mouseDown(b) then
                    st.dragBtn, st.dragLX, st.dragLY, st.dragSX, st.dragSY, st.dragMoved = b, mx, my, mx, my, false
                    if st.follow then st.followNote = true end
                    st.follow = false
                    st.panT = nil
                    if type(st.anchor) == 'table' then st.anchor = 'center' end
                    break
                end
            end
        end
    elseif mouseDown(st.dragBtn) then
        local dx, dy = mx - (st.dragLX or mx), my - (st.dragLY or my)
        if dx ~= 0 or dy ~= 0 then
            st.cx, st.cy = st.cx - dx / z, st.cy - dy / z
            st.dragLX, st.dragLY = mx, my
            if math.abs(mx - (st.dragSX or mx)) + math.abs(my - (st.dragSY or my)) > 3 then st.dragMoved = true end
        end
    else
        -- released: a click (no real movement) picks, a drag does not
        local moved = st.dragMoved
        st.dragBtn, st.dragLX, st.dragLY, st.dragSX, st.dragSY, st.dragMoved = nil, nil, nil, nil, nil, nil
        if not moved and hovered then
            if st.justDbl then
                st.justDbl = false
            else
                -- a mob dot wins over picking a spot
                local best, bestD = nil, 14
                for _, s in ipairs(st.mobScreen or {}) do
                    local d = math.sqrt((s.sx - mx) ^ 2 + (s.sy - my) ^ 2)
                    if d < bestD then best, bestD = s, d end
                end
                if best then
                    st.mobPick = best.mob
                    st.pick = nil
                else
                    local wx, wy = back(mx, my)
                    st.pick = { x = wx, y = wy, z = me and me.z or 0 }
                    st.mobPick = nil
                    -- and the map centres on the spot clicked, so the
                    -- mouse can always move the map even if a drag fails
                    st.cx, st.cy = wx, wy
                    st.panT = nil
                end
            end
        elseif st.justDbl then
            st.justDbl = false
        end
    end
    -- last resort, only if this build has no IsMouseDown at all: a plain
    -- click on the canvas still picks and centres, so the mouse is never
    -- completely dead on the map.
    if type(ImGui.IsMouseDown) ~= 'function' and hovered and type(ImGui.IsItemClicked) == 'function' then
        local okC, clicked = pcall(ImGui.IsItemClicked, 0)
        if okC and clicked then
            local best, bestD = nil, 14
            for _, s in ipairs(st.mobScreen or {}) do
                local d = math.sqrt((s.sx - mx) ^ 2 + (s.sy - my) ^ 2)
                if d < bestD then best, bestD = s, d end
            end
            if best then
                st.mobPick = best.mob
                st.pick = nil
            else
                local wx, wy = back(mx, my)
                st.pick = { x = wx, y = wy, z = me and me.z or 0 }
                st.mobPick = nil
                st.cx, st.cy = wx, wy
                st.panT = nil
            end
        end
    end
    -- Follow me: the map stays on you. It runs here, after the mouse, so a drag
    -- turns Follow off before any snap-back can run that frame.
    if st.follow and me and st.zone == here then st.cx, st.cy = me.x, me.y end
    -- drawing
    local okDL, dl = pcall(ImGui.GetWindowDrawList)
    if okDL and dl then
        local T = theme(M)
        local function C(c, a) return U32(c[1], c[2], c[3], a or c[4] or 1) end
        pcall(function() dl:PushClipRect(v2(ox, oy), v2(ox + W, oy + H), true) end)
        -- the background: EQmanager's parchment tiled (Parchment), else a soft gradient
        local tiled = false
        if T.tex then
            local tx = tex(core.scriptDir .. '/art/' .. T.tex)
            if tx then
                tiled = pcall(function()
                    local id = tx:GetTextureID()
                    for ty = oy, oy + H, 256 do for tx2 = ox, ox + W, 256 do dl:AddImage(id, v2(tx2, ty), v2(tx2 + 256, ty + 256)) end end
                end)
            end
        end
        if not tiled then
            local okG = pcall(function() dl:AddRectFilledMultiColor(v2(ox, oy), v2(ox + W, oy + H), C(T.bg), C(T.bg), C(T.bg2), C(T.bg2)) end)
            if not okG then pcall(function() dl:AddRectFilled(v2(ox, oy), v2(ox + W, oy + H), C(T.bg), 6) end) end
        end
        local L = m.lines
        local myZ = me and me.z or nil
        local minX, minY = back(ox, oy)
        local maxX, maxY = back(ox + W, oy + H)
        local drawn = 0
        local mmx, mmy = nil, nil
        if hovered then mmx, mmy = xy(ImGui.GetMousePos()); if not tonumber(mmx) then mmx, mmy = nil, nil end end
        st.hoverPlace, st.hoverPlaceD, st.hoverMob, st.hoverMobD, st.mobScreen = nil, nil, nil, nil, {}
        -- faint dot grid (spacing picked so dots sit ~40px apart)
        local gstep = nil
        for _, s in ipairs({ 25, 50, 100, 250, 500, 1000, 2500, 5000, 10000 }) do if s * z >= 32 then gstep = s; break end end
        if gstep and (maxX - minX) / gstep <= 80 and (maxY - minY) / gstep <= 80 then
            local gx = math.floor(minX / gstep) * gstep
            while gx <= maxX do
                local gy = math.floor(minY / gstep) * gstep
                while gy <= maxY do
                    local sx, sy = S(gx, gy)
                    pcall(function() dl:AddCircleFilled(v2(sx, sy), 1.1, C(T.grid)) end)
                    gy = gy + gstep
                end
                gx = gx + gstep
            end
        end
        -- walls: thicker when zoomed in, and other floors fade when not filtered out
        local thick = math.max(1, math.min(4, 1 + z * 0.4))
        for i = 1, #L, 9 do
            local x1, y1, z1, x2, y2 = L[i], L[i + 1], L[i + 2], L[i + 3], L[i + 4]
            if not ((x1 < minX and x2 < minX) or (x1 > maxX and x2 > maxX) or (y1 < minY and y2 < minY) or (y1 > maxY and y2 > maxY))
                and (not st.floor or not myZ or math.abs(z1 - myZ) < 40) then
                local r, g, b = L[i + 6] / 255, L[i + 7] / 255, L[i + 8] / 255
                r, g, b = wallColour(T, r, g, b)
                local alpha = 0.9
                if not st.floor and myZ and math.abs(z1 - myZ) >= 40 then alpha = 0.28 end
                local sx1, sy1 = S(x1, y1)
                local sx2, sy2 = S(x2, y2)
                -- depth: a wide soft underlay, then the crisp core line
                pcall(function() dl:AddLine(v2(sx1, sy1), v2(sx2, sy2), U32(r, g, b, alpha * 0.30), thick * 2.6 + 1) end)
                dl:AddLine(v2(sx1, sy1), v2(sx2, sy2), U32(r, g, b, alpha), thick)
                drawn = drawn + 1
            end
        end
        -- places: a shape and colour per kind, labels by zoom
        if st.labels and z > 0.08 then
            for _, p in ipairs(m.points) do
                if p.x >= minX and p.x <= maxX and p.y >= minY and p.y <= maxY then
                    local sx, sy = S(p.x, p.y)
                    local kind = (DD.kind and DD.kind(p.label, p.r, p.g, p.b)) or nil
                    local ks = (kind and KIND_STYLE[kind]) or nil
                    local c = ks and ks.c or { 0.97, 0.83, 0.42 }
                    drawMarker(dl, ks and ks.shape or 'circle', sx, sy, U32(c[1], c[2], c[3], 1), 3.5)
                    if (p.size or 2) >= 3 or z > 0.5 then
                        local lc = T.light and { c[1] * 0.45, c[2] * 0.45, c[3] * 0.45 } or c
                        haloText(dl, sx + 6, sy - 7, U32(lc[1], lc[2], lc[3], 1), C(T.halo, T.light and 0.95 or 0.75), p.label)
                    end
                    if mmx then
                        local d = math.sqrt((sx - mmx) ^ 2 + (sy - mmy) ^ 2)
                        if d < (st.hoverPlaceD or 10) then st.hoverPlaceD = d; st.hoverPlace = { label = p.label, kind = kind, x = p.x, y = p.y } end
                    end
                end
            end
        end
        -- live mobs
        if M.mobs == true and inZone then
            for _, mb in ipairs(spawns(core, M)) do
                if mb.x >= minX and mb.x <= maxX and mb.y >= minY and mb.y <= maxY then
                    local sx, sy = S(mb.x, mb.y)
                    st.mobScreen[#st.mobScreen + 1] = { sx = sx, sy = sy, mob = mb }
                    if mb.kind == 'named' then
                        drawMarker(dl, 'diamond', sx, sy, U32(1.0, 0.45, 0.15, 1), 6)
                        haloText(dl, sx + 8, sy - 7, T.light and U32(0.62, 0.22, 0.04, 1) or U32(1.0, 0.65, 0.4, 1), C(T.halo, 0.8), mb.name)
                    elseif mb.kind == 'pc' then
                        pcall(function() dl:AddCircleFilled(v2(sx, sy), 3.5, U32(0.4, 0.9, 0.45, 1)) end)
                    elseif mb.kind == 'corpse' then
                        pcall(function() dl:AddCircleFilled(v2(sx, sy), 3, U32(0.6, 0.62, 0.66, 1)) end)
                    else
                        pcall(function() dl:AddCircleFilled(v2(sx, sy), 3, U32(0.95, 0.3, 0.3, 1)) end)
                    end
                    if mmx then
                        local d = math.sqrt((sx - mmx) ^ 2 + (sy - mmy) ^ 2)
                        if d < (st.hoverMobD or 10) then st.hoverMobD = d; st.hoverMob = mb end
                    end
                end
            end
        end
        -- people
        for _, p in ipairs(pos) do
            local sx, sy = S(p.x, p.y)
            local c = (p.kind == 'me' and { 1.0, 0.85, 0.30 }) or (p.kind == 'target' and { 0.96, 0.36, 0.36 }) or core.classColor(p.class) or { 0.55, 0.75, 0.95 }
            pcall(function() dl:AddCircleFilled(v2(sx, sy), p.kind == 'me' and 6 or 5, U32(c[1], c[2], c[3], 1)) end)
            pcall(function() dl:AddCircle(v2(sx, sy), p.kind == 'me' and 8 or 6, U32(0, 0, 0, 0.8), 12, 1.5) end)
            if p.kind == 'me' then pcall(function() dl:AddCircle(v2(sx, sy), 12, U32(1, 0.85, 0.3, 0.30), 20, 1.5) end) end
            if p.kind == 'me' and p.heading then
                local a = math.rad(p.heading)
                local f = (M.flip and -1 or 1)
                local dx, dy = -math.sin(a) * f, -math.cos(a) * f
                local tx, ty = sx + dx * 12, sy + dy * 12
                local bx, by = sx - dx * 6, sy - dy * 6
                local px, py = -dy * 5, dx * 5
                -- a dark under-triangle, a touch larger, so the bright arrow reads at any zoom
                pcall(function() dl:AddTriangleFilled(v2(sx + (tx - sx) * 1.35, sy + (ty - sy) * 1.35), v2(sx + (bx + px - sx) * 1.35, sy + (by + py - sy) * 1.35), v2(sx + (bx - px - sx) * 1.35, sy + (by - py - sy) * 1.35), U32(0.15, 0.10, 0.02, 1)) end)
                local okT = pcall(function() dl:AddTriangleFilled(v2(tx, ty), v2(bx + px, by + py), v2(bx - px, by - py), U32(1, 0.85, 0.3, 1)) end)
                if not okT then
                    pcall(function() dl:AddLine(v2(tx, ty), v2(bx + px, by + py), U32(1, 0.85, 0.3, 1), 2) end)
                    pcall(function() dl:AddLine(v2(bx + px, by + py), v2(bx - px, by - py), U32(1, 0.85, 0.3, 1), 2) end)
                    pcall(function() dl:AddLine(v2(bx - px, by - py), v2(tx, ty), U32(1, 0.85, 0.3, 1), 2) end)
                end
            end
            local nc = (T.light and p.kind == 'me') and { 0.55, 0.38, 0.02 } or c
            haloText(dl, sx + 9, sy - 7, U32(nc[1], nc[2], nc[3], 1), C(T.halo, 0.85), p.name)
        end
        -- watched spawns that are up (Spawn watch): an orange ring that pulses, and the name
        local Wl = inZone and watch(core) or nil
        if Wl then
            local pulse = 9 + 3 * math.sin(os.clock() * 5)
            for _, L in pairs(Wl.live) do
                if L.up and L.now and L.zone == (currentZone() or '') then
                    local flip = M.flip and -1 or 1
                    local sx, sy = S(-L.now.x * flip, -L.now.y * flip)
                    pcall(function() dl:AddCircle(v2(sx, sy), pulse, U32(1.0, 0.62, 0.20, 1), 20, 2.5) end)
                    haloText(dl, sx + 12, sy - 8, T.light and U32(0.70, 0.30, 0.02, 1) or U32(1.0, 0.70, 0.30, 1), C(T.halo, 0.85), tostring(L.shown or L.name))
                end
            end
        end
        -- the picked spot
        if st.pick then
            local sx, sy = S(st.pick.x, st.pick.y)
            pcall(function() dl:AddCircle(v2(sx, sy), 7, U32(0.30, 0.86, 0.95, 1), 16, 2) end)
            pcall(function() dl:AddLine(v2(sx - 10, sy), v2(sx + 10, sy), U32(0.30, 0.86, 0.95, 1), 1.5) end)
            pcall(function() dl:AddLine(v2(sx, sy - 10), v2(sx, sy + 10), U32(0.30, 0.86, 0.95, 1), 1.5) end)
        end
        -- scale bar, bottom-left: a round distance about 80px long
        local barDist, barPx, bestDiff = 100, 100 * z, math.huge
        for _, d in ipairs({ 25, 50, 100, 200, 500, 1000, 2000, 5000 }) do
            local diff = math.abs(d * z - 80)
            if diff < bestDiff then bestDiff, barDist, barPx = diff, d, d * z end
        end
        pcall(function() dl:AddRectFilled(v2(ox + 6, oy + H - 26), v2(ox + 86 + barPx, oy + H - 6), C(T.panel), 4) end)
        pcall(function() dl:AddLine(v2(ox + 14, oy + H - 14), v2(ox + 14 + barPx, oy + H - 14), C(T.text), 2) end)
        pcall(function() dl:AddLine(v2(ox + 14, oy + H - 18), v2(ox + 14, oy + H - 10), C(T.text), 1.5) end)
        pcall(function() dl:AddLine(v2(ox + 14 + barPx, oy + H - 18), v2(ox + 14 + barPx, oy + H - 10), C(T.text), 1.5) end)
        pcall(function() dl:AddText(v2(ox + 18 + barPx, oy + H - 21), C(T.text), tostring(barDist) .. ' units') end)
        -- north arrow, top-right (points up, or down when flipped)
        local nx, ny = ox + W - 26, oy + 26
        local ndir = (M.flip and 1 or -1)
        pcall(function() dl:AddCircleFilled(v2(nx, ny), 17, C(T.panel), 24) end)
        pcall(function() dl:AddCircle(v2(nx, ny), 17, C(T.frame, 0.9), 24, 1.5) end)
        local okN = pcall(function() dl:AddTriangleFilled(v2(nx, ny + ndir * 12), v2(nx - 6, ny), v2(nx + 6, ny), U32(0.80, 0.18, 0.15, 1)) end)
        pcall(function() dl:AddTriangleFilled(v2(nx, ny - ndir * 12), v2(nx - 6, ny), v2(nx + 6, ny), C(T.text, 0.55)) end)
        if not okN then pcall(function() dl:AddLine(v2(nx, ny + ndir * 10), v2(nx, ny - ndir * 8), C(T.text), 2) end) end
        pcall(function() dl:AddText(v2(nx - 3, ny + (ndir > 0 and 19 or -33)), C(T.text), 'N') end)
        -- the zone's name, as a small title on the canvas itself
        local title = long(st.zone)
        local okC, tw1, tw2 = pcall(ImGui.CalcTextSize, title)
        local tw, th = xy(tw1, tw2)
        if okC and tonumber(tw) and tonumber(th) then
            pcall(function() dl:AddRectFilled(v2(ox + 8, oy + 8), v2(ox + 16 + tw, oy + 16 + th), C(T.panel, 0.9), 4) end)
            pcall(function() dl:AddText(v2(ox + 12, oy + 12), C(T.text), title) end)
        else
            haloText(dl, ox + 12, oy + 12, C(T.text), C(T.halo, 0.9), title)
        end
        -- a soft dark edge (vignette) and a frame
        local edge = 26
        local e0, e1 = U32(0, 0, 0, T.light and 0.16 or 0.30), U32(0, 0, 0, 0)
        pcall(function()
            dl:AddRectFilledMultiColor(v2(ox, oy), v2(ox + W, oy + edge), e0, e0, e1, e1)
            dl:AddRectFilledMultiColor(v2(ox, oy + H - edge), v2(ox + W, oy + H), e1, e1, e0, e0)
            dl:AddRectFilledMultiColor(v2(ox, oy), v2(ox + edge, oy + H), e0, e1, e1, e0)
            dl:AddRectFilledMultiColor(v2(ox + W - edge, oy), v2(ox + W, oy + H), e1, e0, e0, e1)
        end)
        pcall(function() dl:PopClipRect() end)
        -- a soft outer edge, then the crisp frame
        pcall(function() dl:AddRect(v2(ox, oy), v2(ox + W, oy + H), C(T.frame, 0.35), 6, 0, 5) end)
        pcall(function() dl:AddRect(v2(ox, oy), v2(ox + W, oy + H), C(T.frame), 6, 0, 2) end)
        st.drawn = drawn
    end
    -- hover tooltip: the nearest place or mob under the mouse (nearer one wins)
    if hovered and (st.hoverPlace or st.hoverMob) then
        local hp, hm = st.hoverPlace, st.hoverMob
        local txt = nil
        if hp and (not hm or (st.hoverPlaceD or 99) <= (st.hoverMobD or 99)) then
            local dist = (me and math.sqrt((hp.x - me.x) ^ 2 + (hp.y - me.y) ^ 2)) or 0
            txt = hp.label .. (hp.kind and ('\n' .. hp.kind) or '') .. string.format('\n%.0f away', dist)
        elseif hm then
            txt = hm.name .. (hm.kind == 'named' and '\nNamed' or hm.kind == 'pc' and '\nPlayer' or hm.kind == 'corpse' and '\nCorpse' or '\nMob')
                .. (hm.level and ('  Lvl ' .. tostring(hm.level)) or '') .. string.format('\n%.0f away', hm.dist or 0)
        end
        if txt then ImGui.SetTooltip(esc(txt)) end
    end
    -- the map's way round, checked against where you stand: how near the nearest wall is, as it is and flipped
    if me and st.zone == here then
        st.check = st.check or {}
        local key = st.zone .. '|' .. math.floor(me.x / 50) .. '|' .. math.floor(me.y / 50)
        if st.check.key ~= key then
            local okN, d0 = pcall(DD.nearestWall, m, me.x, me.y)
            local okF, d1 = pcall(DD.nearestWall, m, -me.x, -me.y)
            st.check = { key = key, asIs = okN and d0 or nil, flipped = okF and d1 or nil }
        end
        local c = st.check
        if c.asIs and c.flipped and c.asIs > 150 and c.flipped < 60 then
            ImGui.TextColored(0.96, 0.62, 0.30, 1, esc(string.format('The nearest wall is %.0f away as drawn, but %.0f the other way round - tick Flip (and tell the AI).', c.asIs, c.flipped)))
        elseif c.asIs and c.asIs < 60 then
            ImGui.TextDisabled(esc(string.format('Check: you are %.0f from the nearest wall - the map is the right way round.', c.asIs)))
        end
    end
    -- your dot off the map: probably the map's x and y the other way round
    if me and st.zone == here and (me.x < m.minX - 300 or me.x > m.maxX + 300 or me.y < m.minY - 300 or me.y > m.maxY + 300) then
        ImGui.TextColored(0.96, 0.62, 0.30, 1, 'Your dot is off this map - tick Flip, and tell the AI if that puts it right.')
    end
    ImGui.TextDisabled(esc(string.format('%d lines, %d places, %d drawn%s  -  wheel: zoom, drag: move, click: pick a spot, double-click: zoom in, click a mob: select it', m.count, #m.points, st.drawn or 0, (M.mobs == true) and (', ' .. #(st.spawnList or {}) .. ' mobs') or '')))
    if st.pick then
        local flip = M.flip and -1 or 1
        local locY, locX = -st.pick.y * flip, -st.pick.x * flip
        ImGui.TextColored(0.30, 0.86, 0.95, 1, esc(string.format('Picked: /loc %.0f, %.0f', locY, locX)))
        ImGui.SameLine()
        if inZone then
            whoButtons(core, 'mp_pick', navCmd(locY, locX, st.pick.z))
        else
            -- another zone: nav works inside a zone only; getting there is a /travelto (MQ2EasyFind)
            if ImGui.SmallButton(core.withIcon('FA_PLANE', 'Travel to this zone') .. '##mp_travel') then
                if easyFind() then core.runHere('/travelto ' .. tostring(st.zone)); st.msg = 'Travelling to ' .. long(st.zone) .. ' (/travelto ' .. tostring(st.zone) .. ').'
                else st.msg = 'Travelling between zones needs the MQ2EasyFind plugin (Tools > Plugins).' end
            end
            ImGui.SameLine()
            ImGui.TextDisabled('(Nav to a spot works once you are in this zone.)')
        end
    end
    if st.mobPick then
        local mp = st.mobPick
        ImGui.TextColored(0.96, 0.62, 0.36, 1, esc(string.format('Mob: %s%s  -  %.0f away', mp.name, mp.level and ('  (Lvl ' .. tostring(mp.level) .. ')') or '', mp.dist or 0)))
        ImGui.SameLine()
        if ImGui.SmallButton('Target##mp_mobtarget') then targetMob(core, mp) end
        ImGui.SameLine()
        if ImGui.SmallButton('Clear##mp_mobclear') then st.mobPick = nil end
    end
    if st.msg ~= '' then ImGui.TextColored(0.52, 0.86, 0.62, 1, esc(st.msg)) end
end

---------------------------------------------------------------------------
-- Atlas
---------------------------------------------------------------------------
local function drawAtlas(core, cfg)
    local DD = data(core)
    local game = core.path('game')
    local dir = DD.atlasDir(game)
    if not dir then ImGui.TextColored(0.96, 0.78, 0.35, 1, 'The World Atlas was not found (EverQuest\\Atlas\\Default).'); return end
    local pages = DD.pagesIn(dir, core.listDir)
    local idx = 1
    for i, p in ipairs(pages) do if p:lower() == tostring(st.page):lower() then idx = i end end
    if ImGui.SmallButton(core.withIcon('FA_GLOBE', 'World') .. '##at_world') then st.page = 'Default' end
    ImGui.SameLine()
    ImGui.SetNextItemWidth(200)
    local np = ImGui.Combo('##at_page', idx, pages, #pages)
    if type(np) == 'number' and pages[np] then st.page = pages[np] end
    local P = DD.page(dir, st.page)
    if not P then ImGui.TextDisabled('That page could not be read.'); return end
    -- the page: 512 x 512, fitted to the width
    local availW = 512
    pcall(function() local a = ImGui.GetContentRegionAvail(); if type(a) == 'table' then a = a.x end; if tonumber(a) then availW = math.max(256, math.min(900, a)) end end)
    local sc = availW / 512
    local ox, oy = xy(ImGui.GetCursorScreenPos())
    ox, oy = tonumber(ox) or 0, tonumber(oy) or 0
    local okDL, dl = pcall(ImGui.GetWindowDrawList)
    local drewImages = 0
    if okDL and dl then
        pcall(function() dl:AddRectFilled(v2(ox, oy), v2(ox + 512 * sc, oy + 512 * sc), U32(0.10, 0.09, 0.07, 1), 4) end)
        for _, im in ipairs(P.images) do
            if not im.file:lower():find('map_icon') then
                local t = tex(dir .. '/' .. im.file)
                if t then
                    local ok = pcall(function() dl:AddImage(t:GetTextureID(), v2(ox + im.x * sc, oy + im.y * sc), v2(ox + (im.x + im.w) * sc, oy + (im.y + im.h) * sc)) end)
                    if ok then drewImages = drewImages + 1 end
                end
            end
        end
    end
    local okB = pcall(ImGui.InvisibleButton, '##at_canvas', 512 * sc, 512 * sc)
    if not okB then pcall(ImGui.InvisibleButton, '##at_canvas', v2(512 * sc, 512 * sc)) end
    local hovered = ImGui.IsItemHovered()
    local clickedL, clickedR = ImGui.IsItemClicked(0), ImGui.IsItemClicked(1)
    local mx, my = xy(ImGui.GetMousePos())
    mx, my = (tonumber(mx) or -1) - ox, (tonumber(my) or -1) - oy
    if okDL and dl then
        for _, l in ipairs(P.labels) do pcall(function() dl:AddText(v2(ox + l.x * sc, oy + l.y * sc), U32(1, 0.93, 0.72, 1), l.text) end) end
        for _, k in ipairs(P.links) do
            local x0, y0, x1, y1 = k.x * sc, k.y * sc, (k.x + k.w) * sc, (k.y + k.h) * sc
            local over = hovered and mx >= x0 and mx <= x1 and my >= y0 and my <= y1
            if over then
                pcall(function() dl:AddRect(v2(ox + x0, oy + y0), v2(ox + x1, oy + y1), U32(1, 0.80, 0.30, 1), 4, 0, 2) end)
                ImGui.SetTooltip(esc(k.tip .. (k.zone and '\nClick: its map.  Right-click: travel there (MQ2EasyFind).' or '\nClick: open this page.')))
                if clickedL then
                    if k.page then st.page = k.page:gsub('%.xml$', '')
                    elseif k.zone then st.zone = k.zone; st.zoom = nil; st.follow = false; st.view = 1 end
                end
                if clickedR and k.zone then
                    if easyFind() then core.runHere('/travelto ' .. k.zone); st.msg = 'Travelling to ' .. k.tip .. ' (/travelto ' .. k.zone .. ').'
                    else st.msg = 'Travelling between zones needs the MQ2EasyFind plugin (/plugin MQ2EasyFind).' end
                end
            end
        end
    end
    if #P.images > 0 and drewImages == 0 then ImGui.TextDisabled('(The Atlas pictures did not load here - the zones and links still work.)') end
    ImGui.TextDisabled(esc(string.format('%s: %d zones and links - click one.', P.name, #P.links)))
    if st.msg ~= '' then ImGui.TextColored(0.52, 0.86, 0.62, 1, esc(st.msg)) end
end

---------------------------------------------------------------------------
-- Nav to
---------------------------------------------------------------------------
local function drawNav(core, cfg)
    local DD = data(core)
    local M = opts(cfg)
    local here = currentZone() or '?'
    local mesh = meshLoaded()
    ImGui.TextColored(0.52, 0.86, 0.62, 1, esc(core.withIcon('FA_LOCATION_ARROW', 'Nav to - in ' .. here)))
    ImGui.SameLine()
    if mesh == true then ImGui.TextColored(0.40, 0.86, 0.52, 1, 'nav mesh loaded')
    elseif mesh == false then ImGui.TextColored(0.96, 0.46, 0.46, 1, 'no nav mesh for this zone - MQ2Nav cannot go anywhere here')
    else ImGui.TextDisabled('(MQ2Nav not answering)') end
    if ImGui.SmallButton(core.withIcon('FA_STOP', 'Stop - me') .. '##nv_stop') then core.runHere('/nav stop'); st.msg = 'Stopped.' end
    ImGui.SameLine()
    if ImGui.SmallButton(core.withIcon('FA_STOP', 'Stop - everyone') .. '##nv_stopall') then core.send('/nav stop'); st.msg = 'Everyone stopped.' end
    ImGui.SameLine()
    if ImGui.SmallButton(core.withIcon('FA_CROSSHAIRS', 'To my target') .. '##nv_tgt') then navTo(core, 'me', '/nav target') end
    ImGui.SameLine()
    if ImGui.SmallButton('Everyone to my target##nv_tgtall') then navTo(core, 'all', '/nav id ' .. tostring(mq.TLO.Target.ID() or 0)) end
    -- a spawn by name
    ImGui.SetNextItemWidth(200)
    st.spawnName = ImGui.InputText('Spawn##nv_spawn', st.spawnName) or st.spawnName
    if trim(st.spawnName) ~= '' then ImGui.SameLine(); whoButtons(core, 'nv_sp', '/nav spawn ' .. trim(st.spawnName)) end
    if st.msg ~= '' then ImGui.TextColored(0.52, 0.86, 0.62, 1, esc(st.msg)) end
    ImGui.Separator()
    -- your waypoints in this zone
    cfg.waypoints = type(cfg.waypoints) == 'table' and cfg.waypoints or {}
    local wps = cfg.waypoints[here] or {}
    ImGui.TextColored(0.52, 0.86, 0.62, 1, esc(string.format('Your waypoints here (%d)', #wps)))
    ImGui.SetNextItemWidth(160)
    st.wpName = ImGui.InputText('##nv_wpname', st.wpName) or st.wpName
    ImGui.SameLine()
    if ImGui.SmallButton(core.withIcon('FA_MAP_MARKER', 'Save where I stand') .. '##nv_wpsave') then
        local ok, Y, X, Z = pcall(function() return mq.TLO.Me.Y(), mq.TLO.Me.X(), mq.TLO.Me.Z() end)
        if ok and tonumber(Y) then
            cfg.waypoints[here] = wps
            wps[#wps + 1] = { name = trim(st.wpName) ~= '' and trim(st.wpName) or ('Spot ' .. (#wps + 1)), y = Y, x = X, z = Z }
            st.wpName = ''
            core.markDirty(); core.save()
        end
    end
    for i, w in ipairs(wps) do
        ImGui.PushID('wp' .. i)
        ImGui.Text(esc(string.format('%s  (%.0f, %.0f)', w.name, w.y, w.x)))
        ImGui.SameLine()
        whoButtons(core, 'nv_wp' .. i, navCmd(w.y, w.x, w.z))
        ImGui.SameLine()
        if ImGui.SmallButton('Remove##nv_wprm') then table.remove(wps, i); core.markDirty(); core.save(); ImGui.PopID(); break end
        ImGui.PopID()
    end
    ImGui.Separator()
    -- e3Hunter spots: your target's spot saved for E3's Hunter (config\e3Hunter_ZoneData.ini, the e3Hunter
    -- Target Logger's file and lines: Loc<n>=Y X Z | Target: <name> | Zone: <zone>, then Mob<n>=<name>)
    if ImGui.CollapsingHeader(core.withIcon('FA_CROSSHAIRS', 'e3Hunter spots') .. '###nv_hunter') then
        local hp = core.configDir .. '/e3Hunter_ZoneData.ini'
        local text = core.readFile(hp) or ''
        local zoneLong = ''
        pcall(function() zoneLong = tostring(mq.TLO.Zone.Name() or '') end)
        local maxN, here = 0, {}
        for line in text:gmatch('[^\r\n]+') do
            local n, y, x, z, who, zn = line:match('^Loc(%d+)=([%-%d%.]+) ([%-%d%.]+) ([%-%d%.]+) | Target: (.-) | Zone: (.-)%s*$')
            if n then
                maxN = math.max(maxN, tonumber(n))
                if zn == zoneLong then here[#here + 1] = { n = tonumber(n), y = tonumber(y), x = tonumber(x), z = tonumber(z), who = who } end
            end
        end
        local okT, tname, ttype = pcall(function() return mq.TLO.Target.CleanName(), mq.TLO.Target.Type() end)
        local canSave = okT and tname and tname ~= '' and ttype ~= 'Corpse' and ttype ~= 'PC'
        if ImGui.SmallButton(core.withIcon('FA_PLUS', 'Save my target for e3Hunter') .. '##nv_hsave') then
            if canSave then
                local n = maxN + 1
                local okP, Y, X, Z = pcall(function() return mq.TLO.Target.Y(), mq.TLO.Target.X(), mq.TLO.Target.Z() end)
                if okP and tonumber(Y) then
                    local f = io.open(hp, 'ab')
                    if f then
                        f:write(string.format('\r\nLoc%d=%.2f %.2f %.2f | Target: %s | Zone: %s\r\nMob%d=%s', n, Y, X, Z, tname, zoneLong, n, tname))
                        f:close()
                        st.msg = string.format('Saved %s as Loc%d / Mob%d in e3Hunter_ZoneData.ini.', tname, n, n)
                    end
                end
            else
                st.msg = 'Target an NPC first (not a player or a corpse).'
            end
        end
        if ImGui.IsItemHovered() then ImGui.SetTooltip(esc('Adds Loc' .. (maxN + 1) .. ' and Mob' .. (maxN + 1) .. ' to ' .. core.winPath(hp) .. ' (numbering goes on from the file).')) end
        ImGui.SameLine()
        ImGui.SetNextItemWidth(160)
        st.huntName = ImGui.InputText('##nv_hname', st.huntName or '') or st.huntName
        ImGui.SameLine()
        if ImGui.SmallButton('Target it##nv_htgt') and trim(st.huntName or '') ~= '' then core.runHere('/target npc ' .. trim(st.huntName)) end
        if ImGui.IsItemHovered() then ImGui.SetTooltip('Targets an NPC (never a player or a corpse) by that name, to save it.') end
        ImGui.TextDisabled(esc(string.format('%d saved in all, %d in this zone.', maxN, #here)))
        for i, h in ipairs(here) do
            ImGui.PushID('hs' .. i)
            ImGui.Text(esc(string.format('Loc%d  %s  (%.0f, %.0f)', h.n, h.who, h.y, h.x)))
            ImGui.SameLine()
            whoButtons(core, 'nv_hs' .. i, navCmd(h.y, h.x, h.z))
            ImGui.PopID()
        end
    end
    -- the map's places
    local m = core.path('game') and DD.load(core.path('game'), here, M.set) or nil
    ImGui.SetNextItemWidth(200)
    st.find = ImGui.InputText(core.withIcon('FA_SEARCH', 'Places on the map') .. '##nv_find', st.find) or st.find
    if not m then ImGui.TextDisabled('No map for this zone.'); return end
    -- one click for a kind of place (zone lines, banks, merchants...)
    for i, k in ipairs(DD.KINDS or {}) do
        if i > 1 then ImGui.SameLine() end
        local on = st.kind == k[1]
        if ImGui.SmallButton((on and '> ' or '') .. k[1] .. '##nv_kind' .. i) then st.kind = on and nil or k[1]; st.find = '' end
    end
    local needle = trim(st.find):lower()
    local rows = {}
    local flip = M.flip and -1 or 1
    local meX, meY = nil, nil
    pcall(function() meX, meY = mq.TLO.Me.X(), mq.TLO.Me.Y() end)
    for _, p in ipairs(m.points) do
        if (needle == '' or p.label:lower():find(needle, 1, true)) and (not st.kind or DD.kind(p.label, p.r, p.g, p.b) == st.kind) then
            local locY, locX = -p.y * flip, -p.x * flip
            local dist = (tonumber(meX) and tonumber(meY)) and math.sqrt((locX - meX) ^ 2 + (locY - meY) ^ 2) or 0
            rows[#rows + 1] = { label = p.label, y = locY, x = locX, z = p.z, dist = dist }
        end
    end
    table.sort(rows, function(a, b) return a.dist < b.dist end)
    ImGui.TextDisabled(esc(string.format('%d places%s - nearest first', #rows, needle ~= '' and ' found' or '')))
    for i, r in ipairs(rows) do
        if i > 40 then ImGui.TextDisabled('(search to see others)'); break end
        ImGui.PushID('pl' .. i)
        ImGui.Text(esc(string.format('%s  - %.0f away', r.label, r.dist)))
        ImGui.SameLine()
        whoButtons(core, 'nv_pl' .. i, navCmd(r.y, r.x, r.z))
        ImGui.PopID()
    end
end

local function fmtAgo(sec)
    sec = math.max(0, math.floor(sec or 0))
    if sec >= 3600 then return string.format('%dh %dm', math.floor(sec / 3600), math.floor(sec % 3600 / 60)) end
    if sec >= 60 then return string.format('%dm', math.floor(sec / 60)) end
    return sec .. 's'
end
local function drawWatch(core, cfg)
    local Wl = watch(core)
    if not Wl then ImGui.TextColored(0.96, 0.46, 0.46, 1, 'lib/spawnwatch.lua is missing.'); return end
    local o = Wl.opts(cfg)
    ImGui.TextColored(0.52, 0.86, 0.62, 1, esc(core.withIcon('FA_EYE', 'Spawn watch - in ' .. tostring(currentZone() or '?'))))
    ImGui.SetNextItemWidth(220)
    st.watchNew = ImGui.InputText('##sw_new', st.watchNew or '') or st.watchNew
    ImGui.SameLine()
    if ImGui.SmallButton(core.withIcon('FA_PLUS', 'Watch for it') .. '##sw_add') and trim(st.watchNew or '') ~= '' then
        o.names[#o.names + 1] = trim(st.watchNew); st.watchNew = ''; core.markDirty(); core.save()
    end
    ImGui.SameLine()
    if ImGui.SmallButton('My target##sw_tgt') then
        local okT, n = pcall(function() return mq.TLO.Target.CleanName() end)
        if okT and n and n ~= '' then o.names[#o.names + 1] = tostring(n); core.markDirty(); core.save() end
    end
    local function tick(label, key, tip, last)
        local v = ImGui.Checkbox(label .. '##sw_' .. key, o[key] ~= false and o[key] ~= nil)
        if type(v) == 'boolean' and v ~= (o[key] ~= false and o[key] ~= nil) then o[key] = v; core.markDirty() end
        if tip and ImGui.IsItemHovered() then ImGui.SetTooltip(tip) end
        if not last then ImGui.SameLine() end
    end
    tick('NPCs', 'npcs'); tick('Players', 'pcs'); tick('Exact name', 'exact', 'Off: a part of the name is enough (a_certain_named).')
    tick('Log', 'log', 'Every up and gone goes to Maps\\Spawn log.txt in the dump folder.'); tick('Alert', 'alert', 'A beep and a line in chat when one comes up.', true)
    if #o.names == 0 then ImGui.TextDisabled('Add a name (or your target): EQmanager watches the zone for it, even with this tab closed.'); return end
    local zone = currentZone() or '?'
    local now = os.time()
    local rows = {}
    for i, name in ipairs(o.names) do
        local L = Wl.live[zone .. '|' .. tostring(name):lower()] or {}
        local h = Wl.history(core, zone, name)
        local status = L.up and 'UP' or (L.goneAt and ('gone ' .. fmtAgo(now - L.goneAt) .. ' ago') or 'not seen')
        rows[#rows + 1] = { name, status,
            L.first and string.format('%.0f, %.0f', L.first.y, L.first.x) or '',
            (L.up and L.now) and string.format('%.0f, %.0f', L.now.y, L.now.x) or '',
            (L.up and L.moved) and string.format('%.0f', L.moved) or '',
            h.ups, h.respawn and fmtAgo(h.respawn) or (h.ups > 0 and '(not yet)' or ''),
            keys = { tostring(name):lower(), L.up and 0 or 1, nil, nil, L.moved or 0, h.ups, h.respawn or 1e9 },
            color = L.up and { 1.0, 0.70, 0.30 } or nil, idx = i, L = L }
    end
    if core.sortTable then
        core.sortTable.table('sw_tbl', { 'Name', 'Now', 'Came up at', 'Is at', 'Moved', 'Times up', 'Back after' }, rows,
            { tips = { nil, nil, 'Where it stood when it came up (kept).', 'Where it is now.', 'How far it has gone from where it came up.', 'Times seen coming up (the log, this zone).', 'The middle time from gone to up again (the log).' } })
    end
    for _, r in ipairs(rows) do
        ImGui.PushID('swr' .. r.idx)
        ImGui.Text(esc(r[1])); ImGui.SameLine(160)
        if r.L.up and r.L.id then
            if ImGui.SmallButton('Target##sw_t') then pcall(function() mq.TLO.Spawn(r.L.id).DoTarget() end) end
            ImGui.SameLine()
            if r.L.now then whoButtons(core, 'sw_n' .. r.idx, navCmd(r.L.now.y, r.L.now.x, r.L.now.z)); ImGui.SameLine() end
        end
        if ImGui.SmallButton('Stop watching##sw_rm') then table.remove(o.names, r.idx); core.markDirty(); core.save(); ImGui.PopID(); break end
        ImGui.PopID()
    end
    ImGui.TextDisabled(esc('Log: ' .. core.winPath(Wl.logPath(core)) .. '  -  orange rings on the Zone map show the ones that are up.'))
end

local function tick(ctx)
    local Wl = watch(ctx.core)
    if Wl then
        local o = Wl.opts(ctx.cfg)
        if #o.names > 0 then pcall(Wl.tick, ctx.core, ctx.cfg) end
    end
end

local function draw(ctx)
    local core, cfg = ctx.core, ctx.cfg
    if not data(core) then ImGui.TextColored(0.96, 0.46, 0.46, 1, 'lib/mapdata.lua is missing.'); return end
    local views = {
        { 'FA_MAP', 'Zone map', function() drawZoneMap(core, cfg) end },
        { 'FA_GLOBE', 'Atlas', function() drawAtlas(core, cfg) end },
        { 'FA_LOCATION_ARROW', 'Nav to', function() drawNav(core, cfg) end },
        { 'FA_EYE', 'Spawn watch', function() drawWatch(core, cfg) end },
    }
    for i, v in ipairs(views) do
        if i > 1 then ImGui.SameLine() end
        local on = st.view == i
        local pushed = 0
        if on and ImGuiCol then
            if pcall(ImGui.PushStyleColor, ImGuiCol.Button, 0.20, 0.55, 0.45, 1) then pushed = pushed + 1 end
            if pcall(ImGui.PushStyleColor, ImGuiCol.ButtonHovered, 0.26, 0.64, 0.52, 1) then pushed = pushed + 1 end
        end
        if ImGui.Button(core.withIcon(v[1], v[2]) .. '##mp_v' .. i) then st.view = i end
        if pushed > 0 then pcall(ImGui.PopStyleColor, pushed) end
    end
    ImGui.Separator()
    local v = views[st.view] or views[1]
    local ok, err = pcall(v[3])
    if not ok then ImGui.TextColored(0.96, 0.46, 0.46, 1, esc(tostring(err))) end
end

return {
    id = 'maps',
    label = 'Maps',
    group = 'Maps',
    icon = 'FA_MAP',
    order = 10,
    version = '1.31',
    draw = draw,
    tick = tick,
}
