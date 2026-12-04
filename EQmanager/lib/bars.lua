-- lib/bars.lua : small bar charts for EQmanager's tabs, following chart rules (the data-visualization skill):
-- bars start at zero, colours carry meaning and are colourblind-safe (blue, orange, green, red, grey),
-- every bar also has its number in text, so colour is never the only clue.
local B = {}

B.BLUE   = { 0.30, 0.45, 0.69 }   -- #4C72B0  gear, spent, the normal case
B.ORANGE = { 0.87, 0.52, 0.32 }   -- #DD8452  buffs, still to go, worth a look
B.GREEN  = { 0.33, 0.66, 0.41 }   -- #55A868  done, maxed
B.RED    = { 0.77, 0.31, 0.32 }   -- #C44E52  the weak spot, a problem
B.GREY   = { 0.55, 0.58, 0.65 }   -- base, background parts
B.TRACK  = { 0.14, 0.155, 0.19 }

-- one bar: fraction 0..1 of width, in a colour, with text on it
function B.bar(frac, width, height, rgb, overlay)
    frac = math.max(0, math.min(1, tonumber(frac) or 0))
    height = math.floor((height or 14) * (tonumber(EQM_BAR_SCALE) or 1) + 0.5)   -- thin, normal or thick (Look & feel)
    local pushed = 0
    if ImGuiCol then
        if pcall(ImGui.PushStyleColor, ImGuiCol.PlotHistogram, rgb[1], rgb[2], rgb[3], 1) then pushed = pushed + 1 end
        if pcall(ImGui.PushStyleColor, ImGuiCol.FrameBg, B.TRACK[1], B.TRACK[2], B.TRACK[3], 1) then pushed = pushed + 1 end
    end
    pcall(ImGui.ProgressBar, frac, width or -1, height or 14, overlay or '')
    if pushed > 0 then pcall(ImGui.PopStyleColor, pushed) end
end

-- parts side by side: { { value, rgb, label }, ... } over fullWidth (scaled by scaleMax so rows compare)
function B.stack(parts, fullWidth, height, scaleMax)
    local total = 0
    for _, p in ipairs(parts) do total = total + math.max(0, tonumber(p[1]) or 0) end
    local max = math.max(tonumber(scaleMax) or total, 1)
    local first = true
    for _, p in ipairs(parts) do
        local v = math.max(0, tonumber(p[1]) or 0)
        if v > 0 then
            if not first then ImGui.SameLine(0, 1) end
            first = false
            B.bar(1, math.max(2, fullWidth * v / max), height or 12, p[2], '')
            if p[3] and ImGui.IsItemHovered() then ImGui.SetTooltip(tostring(p[3]) .. ': ' .. tostring(v)) end
        end
    end
    return total
end

-- the legend under a stacked bar
function B.legend(items)
    for i, it in ipairs(items) do
        if i > 1 then ImGui.SameLine(0, 14) end
        B.bar(1, 12, 10, it[2], '')
        ImGui.SameLine(0, 4)
        ImGui.TextDisabled(it[1])
    end
end

return B
