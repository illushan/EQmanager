-- lib/charts.lua : small charts for EQmanager's tabs - a trend line, a histogram, and the trend in numbers.
-- Uses ImGui's own PlotLines / PlotHistogram (a line through every value, bars of a spread), in the part's
-- colour; where that call is not there it falls back to rows of bars (lib/bars.lua), so a chart always shows.
local Ch = {}

local function bars(core)
    if Ch._bars == nil then
        local f = loadfile(core.scriptDir .. '/lib/bars.lua')
        local ok, m = false, nil
        if f then ok, m = pcall(f) end
        Ch._bars = (ok and type(m) == 'table') and m or false
    end
    return Ch._bars or nil
end

local function range(values, mn, mx)
    local lo, hi = math.huge, -math.huge
    for _, v in ipairs(values) do if v < lo then lo = v end; if v > hi then hi = v end end
    if lo == math.huge then lo, hi = 0, 1 end
    return mn or math.min(0, lo), mx or (hi > (mn or 0) and hi * 1.1 or 1)
end

local function plot(fn, id, values, opts)
    opts = opts or {}
    local w, h = opts.w or -1, opts.h or 60
    local mn, mx = range(values, opts.min, opts.max)
    local pushed = 0
    if opts.color and ImGuiCol then
        local idx = (fn == 'PlotLines') and ImGuiCol.PlotLines or ImGuiCol.PlotHistogram
        if idx and pcall(ImGui.PushStyleColor, idx, opts.color[1], opts.color[2], opts.color[3], 1) then pushed = 1 end
    end
    local ok = false
    if ImGui[fn] then
        if ImVec2 then ok = pcall(ImGui[fn], id, values, #values, 0, opts.overlay or '', mn, mx, ImVec2(w, h)) end
        if not ok then ok = pcall(ImGui[fn], id, values, #values, 0, opts.overlay or '', mn, mx) end
        if not ok then ok = pcall(ImGui[fn], id, values, #values) end
    end
    if pushed > 0 then pcall(ImGui.PopStyleColor, pushed) end
    return ok, mn, mx
end

-- a trend line through the values (oldest first)
function Ch.line(core, id, values, opts)
    if #values == 0 then ImGui.TextDisabled('(nothing yet)'); return end
    local ok, mn, mx = plot('PlotLines', id, values, opts)
    if not ok then Ch.barRows(core, values, opts) end
end

-- bars of a spread (counts per bucket, or values side by side)
function Ch.hist(core, id, values, opts)
    if #values == 0 then ImGui.TextDisabled('(nothing yet)'); return end
    local ok = plot('PlotHistogram', id, values, opts)
    if not ok then Ch.barRows(core, values, opts) end
end

-- the fallback: the last values as one bar each
function Ch.barRows(core, values, opts)
    local B = bars(core)
    local mn, mx = range(values, opts and opts.min, opts and opts.max)
    local from = math.max(1, #values - 24)
    for i = from, #values do
        local v = values[i]
        if B then B.bar((v - mn) / math.max(1e-9, mx - mn), 260, 8, (opts and opts.color) or B.BLUE, '')
        else ImGui.Text(tostring(v)) end
    end
end

-- the trend in numbers: the second half's average against the first half's (percent), nil with fewer than 4 values
function Ch.trend(values)
    if #values < 4 then return nil end
    local half = math.floor(#values / 2)
    local a, b = 0, 0
    for i = 1, half do a = a + values[i] end
    for i = #values - half + 1, #values do b = b + values[i] end
    a, b = a / half, b / half
    if a == 0 then return nil end
    return (b - a) / a * 100
end

function Ch.median(values)
    if #values == 0 then return 0 end
    local t = {}
    for i, v in ipairs(values) do t[i] = v end
    table.sort(t)
    local m = math.floor((#t + 1) / 2)
    if #t % 2 == 1 then return t[m] end
    return (t[m] + t[m + 1]) / 2
end

return Ch
