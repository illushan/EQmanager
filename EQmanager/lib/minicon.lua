-- lib/minicon.lua : a window shown as a small icon instead of a collapsed title bar - as TurboGear's mini icon:
-- a picture (icons\<name>.png, loaded with mq.CreateTexture) in a borderless window with a gold border.
-- Click the picture to open the window again; drag the border to move it; right-click for Open, a smaller or
-- bigger icon, and Close. Where the picture cannot be loaded, a coloured button with the part's sign shows.
-- Used by EQmanager (its main window and every popped-out part) and by DPS and Bot watcher.
local mq = require('mq')
local M = { tex = {}, tried = {} }

-- EQmanager's folder (this file is EQmanager\lib\minicon.lua)
local src = (debug.getinfo(1, 'S').source or ''):gsub('^@', '')
M.DIR = src:gsub('[/\\][^/\\]*$', ''):gsub('[/\\]lib$', '')

local function texture(name)
    if M.tried[name] then return M.tex[name] end
    M.tried[name] = true
    if mq.CreateTexture then
        local ok, t = pcall(mq.CreateTexture, M.DIR .. '/icons/' .. name .. '.png')
        if ok and t then M.tex[name] = t end
    end
    return M.tex[name]
end
M.texture = texture

local function nextPos(x, y)
    local cond = ImGuiCond and ImGuiCond.Appearing or 0
    if not ImGui.SetNextWindowPos then return end
    if pcall(ImGui.SetNextWindowPos, x, y, cond) then return end
    if ImVec2 then pcall(ImGui.SetNextWindowPos, ImVec2(x, y), cond) end
end
local function pushVar(id, a, b)
    if not (ImGuiStyleVar and id) then return 0 end
    if b ~= nil then
        if pcall(ImGui.PushStyleVar, id, a, b) then return 1 end
        if ImVec2 and pcall(ImGui.PushStyleVar, id, ImVec2(a, b)) then return 1 end
        return 0
    end
    return pcall(ImGui.PushStyleVar, id, a) and 1 or 0
end
local function pushCol(id, c)
    if not (ImGuiCol and id) then return 0 end
    return pcall(ImGui.PushStyleColor, id, c[1], c[2], c[3], c[4] or 1) and 1 or 0
end

-- draw the icon for one window. o = { icon, title, tip, small, pos = {x, y}, color, glyph, onMoved, onSmall, onClose }
-- returns true when it was clicked (open the window again)
function M.draw(key, o)
    o = o or {}
    local size = o.small and 28 or 48
    local pad = o.small and 4 or 8
    local F = ImGuiWindowFlags or {}
    local flags = (F.NoTitleBar or 0) + (F.AlwaysAutoResize or 0) + (F.NoResize or 0) + (F.NoScrollbar or 0) + (F.NoCollapse or 0)
    if type(o.pos) == 'table' and o.pos.x then nextPos(o.pos.x, o.pos.y) end
    local V = ImGuiStyleVar or {}
    local nv = pushVar(V.WindowBorderSize, 2.5) + pushVar(V.WindowPadding, pad, pad) + pushVar(V.FramePadding, 0, 0) + pushVar(V.ItemSpacing, 0, 0)
        + pushVar(V.WindowRounding, 10)
    local C = ImGuiCol or {}
    local border = o.color or { 1.00, 0.74, 0.28, 0.94 }
    local nc = pushCol(C.WindowBg, { 0.060, 0.075, 0.115, 0.98 }) + pushCol(C.Border, border)
    local clicked = false
    local open, vis = ImGui.Begin(tostring(o.title or key) .. '###eqm_icon_' .. key, true, flags)
    if vis ~= false then
        local tex = texture(o.icon or 'default')
        local drew = false
        if tex and ImVec2 and ImGui.Image then
            drew = pcall(ImGui.Image, tex:GetTextureID(), ImVec2(size, size))
            if drew and ImGui.IsItemClicked(0) then
                local dragging = false
                pcall(function() dragging = ImGui.IsMouseDragging(0, 4) end)
                if not dragging then clicked = true end
            end
        end
        if not drew then
            -- no picture: a coloured button with the part's sign
            local bc = o.color or { 0.25, 0.45, 0.75 }
            local n2 = pushCol(C.Button, { bc[1] * 0.75, bc[2] * 0.75, bc[3] * 0.75, 1 }) + pushCol(C.ButtonHovered, { bc[1], bc[2], bc[3], 1 })
                + pushCol(C.ButtonActive, { bc[1] * 0.6, bc[2] * 0.6, bc[3] * 0.6, 1 })
            pcall(ImGui.SetWindowFontScale, o.small and 1.0 or 1.6)
            local lab = tostring(o.glyph or 'EQ') .. '##eqm_iconbtn_' .. key
            local ok, r = pcall(ImGui.Button, lab, size, size)
            if not ok and ImVec2 then ok, r = pcall(ImGui.Button, lab, ImVec2(size, size)) end
            if not ok then r = ImGui.Button(lab) end
            clicked = clicked or r == true
            pcall(ImGui.SetWindowFontScale, 1)
            if n2 > 0 then pcall(ImGui.PopStyleColor, n2) end
        end
        if ImGui.IsItemHovered() then
            ImGui.SetTooltip((tostring(o.tip or (tostring(o.title or key) .. '\nClick to open.')) .. '\nRight-click: icon size. Drag the border to move it.'):gsub('%%', '%%%%'))
        end
        if ImGui.IsItemClicked(1) then pcall(ImGui.OpenPopup, '##eqm_iconmenu_' .. key) end
        if ImGui.BeginPopup('##eqm_iconmenu_' .. key) then
            if ImGui.Selectable('Open##eqm_iconopen_' .. key) then clicked = true end
            if o.onSmall and ImGui.Selectable((o.small and 'Bigger icon' or 'Smaller icon') .. '##eqm_iconsize_' .. key) then o.onSmall(not o.small) end
            if o.onClose and ImGui.Selectable('Close it##eqm_iconclose_' .. key) then o.onClose() end
            ImGui.EndPopup()
        end
        -- remember where it is
        if type(o.pos) == 'table' then
            local okP, x, y = pcall(function() return ImGui.GetWindowPos() end)
            if okP and type(x) == 'table' then x, y = x.x, x.y end
            if okP and tonumber(x) and tonumber(y) and (math.abs((o.pos.x or -1e9) - x) > 0.5 or math.abs((o.pos.y or -1e9) - y) > 0.5) then
                o.pos.x, o.pos.y = x, y
                if o.onMoved then o.onMoved() end
            end
        end
    end
    ImGui.End()
    if nc > 0 then pcall(ImGui.PopStyleColor, nc) end
    if nv > 0 then pcall(ImGui.PopStyleVar, nv) end
    return clicked
end

return M
