-- lib/sorttable.lua : click a column's header to sort the table by it (again to turn it around).
-- Used by every table in EQmanager that lists things (Toons, Inventory, BiS, Fight stats...).
-- Numbers sort as numbers - "12,345", "45%", "1m 30s", "2.5s", "3d 4h" included - and words as words;
-- an empty cell or "-" goes last. Each table keeps its own sort for as long as EQmanager runs.
-- The order holds between clicks: a table whose numbers move every second (Live DPS) is sorted
-- once, when you click a header, and the rows stay put while the numbers update in place.
-- It only re-sorts when you click a header again, or when rows appear or disappear.
local T = { state = {}, order = {} }

local UNIT = { s = 1, m = 60, h = 3600, d = 86400 }
-- the value a cell sorts by
function T.key(v)
    if type(v) == 'number' then return v end
    if type(v) == 'boolean' then return v and 1 or 0 end
    local s = tostring(v or ''):gsub('^%s+', ''):gsub('%s+$', '')
    if s == '' or s == '-' or s == '?' then return nil end
    -- times: "3d 4h", "1m 30s", "2.5s", "1.2h"
    if s:match('^%d+%.?%d*[smhd]') then
        local total, any = 0, false
        for n, u in s:gmatch('(%d+%.?%d*)%s*([smhd])') do total = total + tonumber(n) * UNIT[u]; any = true end
        if any then return total end
    end
    local n = s:gsub(',', ''):match('^%-?%d+%.?%d*')
    if n and tonumber(n) then return tonumber(n) end
    return s:lower()
end

local function less(a, b, asc)
    if a == nil and b == nil then return false end
    if a == nil then return false end         -- empty last, either way
    if b == nil then return true end
    local ta, tb = type(a), type(b)
    if ta ~= tb then return ta == 'number' end  -- numbers before words
    if asc then return a < b end
    return a > b
end

-- a row's stable identity: its own id when it has one, else the first text in it (a name).
-- Never a number: numbers move (live DPS, a growing age), and an identity built from them
-- would change every second and the rows would reshuffle. Rows with no text have no
-- identity and are sorted fresh every time, as before.
local function rowId(r)
    if type(r) ~= 'table' then return nil end
    if type(r.id) == 'string' then return r.id end
    if type(r.keys) == 'table' then
        for _, kv in ipairs(r.keys) do if type(kv) == 'string' then return kv end end
    end
    for _, v in ipairs(r) do if type(v) == 'string' then return v end end
    return nil
end

-- sort rows in place: a row's sort keys come from row.keys[col], else its cells (row[col]).
-- Ties are broken by the row's own words (its name), never by its numbers: a tie-break built
-- from numbers moves as the numbers move, so tied rows would reshuffle on every reload.
-- And the order is sticky: once a table is sorted, the same rows in the same sort stay in
-- that order while their numbers update. It only re-sorts when you click a header (the sort
-- itself changes) or when rows appear or disappear.
function T.sort(id, rows)
    local s = T.state[id]
    if not s or not s.col then return rows end
    local col, asc = s.col, s.asc
    -- the signature of this table right now: which sort, and which rows (by identity, in any order)
    local ids = {}
    for _, r in ipairs(rows) do local v = rowId(r); if not v then ids = nil; break end ids[#ids + 1] = v end
    local sig = nil
    if ids then
        local sorted = {}
        for _, v in ipairs(ids) do sorted[#sorted + 1] = v end
        table.sort(sorted)
        sig = tostring(col) .. '|' .. tostring(asc) .. '|' .. table.concat(sorted, '\1')
    end
    local saved = sig and T.order[id]
    if saved and saved.sig == sig then
        -- same rows, same sort: put them back in the order they were, values and all
        local pos = {}
        for i, ident in ipairs(saved.order) do pos[ident] = pos[ident] or {}; pos[ident][#pos[ident] + 1] = i end
        local used, out, ok = {}, {}, true
        for _, r in ipairs(rows) do
            local ident = rowId(r)
            local q = ident and pos[ident]
            local p = q and q[(used[ident] or 0) + 1]
            if not p then ok = false; break end
            used[ident] = (used[ident] or 0) + 1
            out[p] = r
        end
        if ok then for i = 1, #rows do rows[i] = out[i] end return rows end
    end
    local decorated = {}
    for i, r in ipairs(rows) do
        local k = (type(r.keys) == 'table' and r.keys[col] ~= nil) and r.keys[col] or T.key(r[col])
        if type(k) == 'string' then k = k:lower() end
        local tb = {}
        if type(r.keys) == 'table' then
            for _, kv in ipairs(r.keys) do if type(kv) == 'string' then tb[#tb + 1] = kv:lower() end end
        else
            for _, v in ipairs(r) do if type(v) == 'string' then tb[#tb + 1] = v:lower() end end
        end
        decorated[i] = { k = k, tb = table.concat(tb, '\1'), i = i, r = r }
    end
    table.sort(decorated, function(x, y)
        if x.k == y.k or (x.k ~= nil and y.k ~= nil and type(x.k) == type(y.k) and not (x.k < y.k) and not (y.k < x.k)) then
            if x.tb ~= y.tb then return x.tb < y.tb end
            return x.i < y.i
        end
        return less(x.k, y.k, asc)
    end)
    for i, d in ipairs(decorated) do rows[i] = d.r end
    if sig then
        local order = {}
        for _, r in ipairs(rows) do order[#order + 1] = rowId(r) end
        T.order[id] = { sig = sig, order = order }
    end
    return rows
end

-- the header row: one clickable cell per column (inside BeginTable, before the rows)
function T.headers(id, headers, tips)
    local s = T.state[id] or {}
    T.state[id] = s
    pcall(ImGui.TableNextRow)
    for ci, h in ipairs(headers) do
        ImGui.TableNextColumn()
        local arrow = (s.col == ci) and (s.asc and '  ^' or '  v') or ''
        local label = tostring(h):gsub('%%', '%%%%') .. arrow .. '##sort_' .. id .. '_' .. ci
        -- Selectable(label, selected) returns the NEW selected state in MacroQuest (true every frame for a
        -- selected one), so asking it with the sorted column's state made that column report a click every
        -- frame and flip its order - the shimmer (with the sticky order above, the flip also reset the order).
        -- It is always asked with false, so it is true only on a real click; the sorted column shows in gold.
        local clicked = false
        local pushed = 0
        if s.col == ci and ImGuiCol then if pcall(ImGui.PushStyleColor, ImGuiCol.Text, 0.97, 0.83, 0.42, 1) then pushed = 1 end end
        local okS, r = pcall(ImGui.Selectable, label, false)
        if pushed > 0 then pcall(ImGui.PopStyleColor, pushed) end
        if okS then clicked = (r == true) or (type(r) == 'table' and r[1] == true) end
        if clicked then
            if s.col == ci then s.asc = not s.asc else s.col, s.asc = ci, (ci == 1) end
        end
        if ImGui.IsItemHovered() then
            -- what the column means: the table's own tip, else EQmanager's column help (lib/tabhelp.lua)
            local tip = (tips and tips[ci]) or (T.help and T.help(id, h)) or nil
            ImGui.SetTooltip((tip and (tostring(tip):gsub('%%', '%%%%') .. '\n') or '') .. 'Click to sort by this; again to turn it around.')
        end
    end
end

-- a column that holds sentences ("What it means"): opts.wrapCol is that column's number, or a set
-- of column numbers. It gets a stretch width, and its text wraps at the cell's edge instead of
-- running off the screen in one line. opts.widths[ci] is a fixed width in pixels for a plain
-- column, or a stretch weight for a wrapped one.
local function isWrapCol(opts, ci)
    local w = opts.wrapCol
    return w == ci or (type(w) == 'table' and w[ci] == true)
end
local function setupColumn(h, ci, opts)
    local w = opts.widths and opts.widths[ci]
    if isWrapCol(opts, ci) then
        local f = (ImGuiTableColumnFlags and ImGuiTableColumnFlags.WidthStretch) or 0
        if w then pcall(ImGui.TableSetupColumn, tostring(h), f, w) else pcall(ImGui.TableSetupColumn, tostring(h), f) end
    elseif w then
        local f = (ImGuiTableColumnFlags and ImGuiTableColumnFlags.WidthFixed) or 0
        pcall(ImGui.TableSetupColumn, tostring(h), f, w)
    else
        pcall(ImGui.TableSetupColumn, tostring(h))
    end
end
-- wrapped text in a cell: TextWrapped on its own wraps at the window's edge, so push the wrap
-- point to the cell's right edge first (how far is left in the cell; the binding answers a
-- number or a table with .x). Coloured text has no wrapped form, so push the colour instead.
local function wrappedText(text, c)
    local okA, avail = pcall(ImGui.GetContentRegionAvail)
    local w = nil
    if okA then
        if type(avail) == 'number' then w = avail
        elseif type(avail) == 'table' and tonumber(avail.x) then w = avail.x end
    end
    local pushed = false
    if w and w > 40 then
        local okX, cx = pcall(ImGui.GetCursorPosX)
        if okX and tonumber(cx) then pushed = pcall(ImGui.PushTextWrapPos, cx + w) end
    end
    local pushedColor = false
    if c and ImGuiCol then pushedColor = pcall(ImGui.PushStyleColor, ImGuiCol.Text, c[1], c[2], c[3], 1) end
    ImGui.TextWrapped(text)
    if pushedColor then pcall(ImGui.PopStyleColor, 1) end
    if pushed then pcall(ImGui.PopTextWrapPos) end
end

-- a whole simple table: headers, sorted rows, each cell drawn by draw(row, col) or as text
function T.table(id, headers, rows, opts)
    opts = opts or {}
    local flags = ((ImGuiTableFlags and ImGuiTableFlags.RowBg) or 0) + ((ImGuiTableFlags and ImGuiTableFlags.BordersInnerH) or 0)
        + ((ImGuiTableFlags and ImGuiTableFlags.Resizable) or 0)
    -- a table with long-text columns shares the width by weight, not equally, so the
    -- explanation column gets the room and the narrow ones stay narrow
    if (opts.widths or opts.wrapCol) and ImGuiTableFlags and ImGuiTableFlags.SizingStretchProp then
        flags = flags + ImGuiTableFlags.SizingStretchProp
    end
    if not ImGui.BeginTable(id, #headers, flags) then return end
    local ok, err = pcall(function()
        for ci, h in ipairs(headers) do setupColumn(h, ci, opts) end
        T.headers(id, headers, opts.tips)
        T.sort(id, rows)
        for ri, r in ipairs(rows) do
            if opts.max and ri > opts.max then break end
            ImGui.TableNextRow()
            for ci = 1, #headers do
                ImGui.TableNextColumn()
                if opts.draw then opts.draw(r, ci, ri)
                else
                    local v = r[ci]
                    local c = (type(r.colors) == 'table' and r.colors[ci]) or (ci == 1 and r.color) or nil
                    local text = tostring(v == nil and '' or v):gsub('%%', '%%%%')
                    if isWrapCol(opts, ci) then wrappedText(text, c)
                    elseif c then ImGui.TextColored(c[1], c[2], c[3], 1, text) else ImGui.Text(text) end
                    if r.tip and (ci == (opts.tipCol or 1)) and ImGui.IsItemHovered() then
                        if pcall(ImGui.BeginTooltip) then
                            pcall(ImGui.PushTextWrapPos, 420)
                            ImGui.Text((tostring(r.tip):gsub('%%', '%%%%')))
                            pcall(ImGui.PopTextWrapPos)
                            pcall(ImGui.EndTooltip)
                        end
                    end
                end
            end
        end
    end)
    ImGui.EndTable()
    if not ok then ImGui.TextColored(0.96, 0.46, 0.46, 1, (tostring(err):gsub('%%', '%%%%'))) end
    if opts.max and #rows > opts.max then ImGui.TextDisabled(string.format('Showing %d of %d - search or sort to see others.', opts.max, #rows)) end
end

return T
