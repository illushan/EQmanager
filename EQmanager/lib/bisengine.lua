-- lib/bisengine.lua : lazbisalt's BiS checklists worked out from EQmanager's scans, for the BiS tab.
-- The data (lists, chains, loot droppers, spells, info) is lazbisalt's own: read from its folder when it is
-- installed (lua\lazbisalt or lua\lazbis - always the newest), else EQmanager's copy in lib\bis.
-- The rules are lazbisalt's (searchItemsInList and its upgrade chains), on every scanned toon at once:
--   an entry is "Name/ID/Other Name/ID..." - any part counts; "Real Name|ID" shows the real name;
--   a part is found like FindItemCount: by ID, or by name (a name inside a longer name counts, as in MQ);
--   bags, bank and worn all count (and augments inside gear, from the scan's gear detail);
--   "Wrists" is Wrist1/Wrist2 from what is worn on each wrist;
--   a list's Visible item (an ornament) counts as half-done when the real one is missing;
--   a later item in an upgrade chain (Chains) completes the earlier rows.
local E = {}

local function trim(s) return (tostring(s or ''):gsub('^%s+', ''):gsub('%s+$', '')) end

-- the data, from lazbisalt when it is installed
local cache = { stamp = nil }
function E.load(core)
    local cands = {}
    for _, d in ipairs({ 'lazbisalt', 'lazbis', 'lazbis-main', 'lazarus_bis' }) do
        cands[#cands + 1] = { bis = core.luaDir .. '/' .. d .. '/bis.lua', spells = core.luaDir .. '/' .. d .. '/spells.lua', from = 'lua\\' .. d }
    end
    cands[#cands + 1] = { bis = core.scriptDir .. '/lib/bis/bis.lua', spells = core.scriptDir .. '/lib/bis/spells.lua', from = 'EQmanager\'s copy (lib\\bis)' }
    for _, c in ipairs(cands) do
        local stamp = core.modTime(c.bis)
        if stamp then
            if cache.stamp == stamp and cache.path == c.bis then return cache end
            local f = loadfile(c.bis)
            local ok, data = false, nil
            if f then ok, data = pcall(f) end
            if ok and type(data) == 'table' and data.ItemLists then
                local sp = nil
                local f2 = loadfile(c.spells)
                if f2 then local ok2, t2 = pcall(f2); if ok2 and type(t2) == 'table' then sp = t2 end end
                cache = { stamp = stamp, path = c.bis, from = c.from, data = data, spells = sp or {}, results = {} }
                return cache
            end
        end
    end
    cache = { stamp = false, data = nil, from = 'nothing found', spells = {}, results = {} }
    return cache
end

-- the lists as one menu: { {group, index, id, name, label} }
function E.lists(data)
    local out = {}
    for _, g in ipairs(data.Groups or {}) do
        for i, l in ipairs((data.ItemLists or {})[g] or {}) do
            out[#out + 1] = { group = g, index = i, id = l.id, name = l.name, label = l.name .. '   (' .. g .. ')' }
        end
    end
    return out
end
function E.defaultList(data, zoneShort)
    local lists = E.lists(data)
    local want = (zoneShort and data.ZoneMap and data.ZoneMap[tostring(zoneShort):lower()]) or data.DefaultItemList
    if want then for i, l in ipairs(lists) do if l.group == want.group and l.index == want.index then return i end end end
    return 1
end

-- an entry: the item string (a table entry keeps it in .item)
local function entryString(v)
    if type(v) == 'table' then return v.item or v[1], v.notes end
    return v, nil
end
-- "Name/ID/Other/ID" -> { display, parts = { {name=, id=, real=} } }
function E.parse(s)
    s = tostring(s or '')
    local out = { display = trim(s:match('^[^/|]+') or s), parts = {} }
    for part in s:gmatch('[^/]+') do
        local real, id = part:match('^(.-)|(.+)$')
        if real then
            out.parts[#out.parts + 1] = { id = tonumber(id), name = (not tonumber(id)) and trim(id) or nil, real = trim(real) }
        elseif tonumber(part) then
            out.parts[#out.parts + 1] = { id = tonumber(part) }
        else
            out.parts[#out.parts + 1] = { name = trim(part) }
        end
    end
    return out
end

-- one toon's scan as something to search: names and ids with where they are
function E.index(scan)
    local ix = { names = {}, ids = {}, list = {}, wrist = {} }
    local function add(it, where)
        if type(it) ~= 'table' or not it.n then return end
        local key = tostring(it.n):lower()
        local c = tonumber(it.c) or 1
        local e = ix.names[key]
        if not e then e = { name = it.n, count = 0, where = where }; ix.names[key] = e; ix.list[#ix.list + 1] = e end
        e.count = e.count + c
        -- No Drop: any copy that is No Drop makes it No Drop; "not No Drop" only when the scan said so
        if it.nd == true then e.nd = true elseif it.nd == false and e.nd == nil then e.nd = false end
        if it.id then
            local id = tonumber(it.id)
            if id then
                ix.ids[id] = ix.ids[id] or { name = it.n, count = 0, where = where }
                local d = ix.ids[id]
                d.count = d.count + c
                if it.nd == true then d.nd = true elseif it.nd == false and d.nd == nil then d.nd = false end
            end
        end
    end
    local inv = type(scan) == 'table' and scan.inv or nil
    if type(inv) == 'table' then
        for _, it in ipairs(inv.equipped or {}) do
            add(it, 'worn')
            if tonumber(it.slot) == 9 then ix.wrist[1] = it end
            if tonumber(it.slot) == 10 then ix.wrist[2] = it end
        end
        for _, area in ipairs({ { 'bags', 'bags' }, { 'bank', 'bank' }, { 'shared', 'shared bank' } }) do
            for _, b in ipairs(inv[area[1]] or {}) do
                add(b.bag, area[2])
                for _, it in pairs(b.items or {}) do add(it, area[2]) end
            end
        end
    end
    -- augments inside worn and bag items (from the scan's gear detail)
    local g = type(scan) == 'table' and scan.gear or nil
    if type(g) == 'table' then
        local function augs(it, where) for _, a in ipairs(it.augs or {}) do if a.name then add({ n = a.name, c = 1 }, where .. ' (in ' .. tostring(it.name) .. ')') end end end
        for _, it in pairs(g.worn or {}) do augs(it, 'worn') end
        for _, it in ipairs(g.bags or {}) do augs(it, 'bags') end
    end
    return ix
end

-- how many of one part a toon has, like FindItemCount + FindItemBankCount
local function countPart(ix, p)
    if p.id then
        local e = ix.ids[p.id]
        if e and e.count > 0 then return e.count, e.where, p.real or e.name end
        return 0
    end
    if not p.name or p.name == '' then return 0 end
    local key = p.name:lower()
    local e = ix.names[key]
    if e and e.count > 0 then return e.count, e.where, e.name end
    -- a name inside a longer name counts (as MacroQuest's FindItem does without "=")
    local total, where, actual = 0, nil, nil
    for _, x in ipairs(ix.list) do
        if x.count > 0 and x.name:lower():find(key, 1, true) then total = total + x.count; where = where or x.where; actual = actual or x.name end
    end
    return total, where, actual
end

local function hasEntry(ix, s)
    local p = E.parse(s)
    local total, where, actual = 0, nil, nil
    for _, part in ipairs(p.parts) do
        local n, w, a = countPart(ix, part)
        if n > 0 then total = total + n; where = where or w; actual = actual or a end
    end
    return total, where, actual, p
end

-- the upgrade chains: { [slot] = { later = { {label, name, ids} } } } for a list and class (lazbisalt's chains.info)
local function chainRows(data, list, class)
    local rows = {}
    local function stageRow(stage)
        local lc = data[stage.list]
        if type(lc) ~= 'table' then return nil end
        local ci, ti = lc[class] or {}, lc.Template or {}
        if stage.item then
            for _, bucket in ipairs({ ci, ti }) do
                for slot, item in pairs(bucket) do
                    local s = entryString(item)
                    if type(s) == 'string' and s:match('^[^/|]+') == stage.item then return slot, s end
                end
            end
            return nil
        end
        local slot = (stage.slots and stage.slots[class]) or stage.slot
        local s = entryString(ci[slot] or ti[slot])
        if type(s) ~= 'string' then return nil end
        return slot, s
    end
    for _, chain in ipairs(data.Chains or {}) do
        for rank, stage in ipairs(chain) do
            local slot = stage.list == list and stageRow(stage)
            if slot then
                rows[slot] = rows[slot] or { later = {} }
                for i = #chain, rank + 1, -1 do
                    local _, item = stageRow(chain[i])
                    item = item or chain[i].item
                    if item then rows[slot].later[#rows[slot].later + 1] = { label = chain[i].label, entry = item } end
                end
            end
        end
    end
    return rows
end

-- every row of a list for one toon: { slot = { want = parsed, status = 'have'|'later'|'visible'|'missing', count, where, actual, notes } }
function E.check(data, list, class, ix)
    local lc = data[list]
    if type(lc) ~= 'table' then return {} end
    local out = {}
    for _, bucket in ipairs({ lc.Template or {}, lc[class] or {} }) do
        for slot, v in pairs(bucket) do
            local s, notes = entryString(v)
            if type(s) == 'string' and slot ~= 'Slots' then
                if slot == 'Wrists' then
                    -- each wrist from what is worn there
                    local p = E.parse(s)
                    for w = 1, 2 do
                        local worn = ix.wrist[w]
                        local hit = false
                        if worn then
                            for _, part in ipairs(p.parts) do
                                if (part.id and tonumber(worn.id) == part.id) or (part.name and tostring(worn.n):lower() == part.name:lower()) then hit = true end
                            end
                        end
                        out['Wrist' .. w] = { want = p, status = hit and 'have' or 'missing', count = hit and 1 or 0, where = hit and 'worn' or nil, actual = hit and worn.n or nil, notes = notes }
                    end
                else
                    local n, where, actual, p = hasEntry(ix, s)
                    out[slot] = { want = p, status = n > 0 and 'have' or 'missing', count = n, where = where, actual = actual, notes = notes }
                end
            end
        end
    end
    -- an ornament (Visible) counts as half when the real item is missing
    if type(lc.Visible) == 'table' then
        for slot, r in pairs(out) do
            local vis = lc.Visible[slot] or ((slot == 'Wrist1' or slot == 'Wrist2') and lc.Visible.Wrists)
            if r.status == 'missing' and type(vis) == 'string' then
                local n, where, actual = hasEntry(ix, vis)
                if n > 0 then r.status, r.where, r.actual, r.visible = 'visible', where, actual, vis end
            end
        end
    end
    -- a later item in an upgrade chain completes the row
    for slot, row in pairs(chainRows(data, list, class)) do
        local r = out[slot]
        if r and r.status ~= 'have' then
            for _, later in ipairs(row.later) do
                local n, where, actual = hasEntry(ix, later.entry)
                if n > 0 then r.status, r.where, r.actual, r.chain = 'later', where, actual, later.label; break end
            end
        end
    end
    return out
end

-- the slots of a list in lazbisalt's order (its Main.Slots groups), then any others
function E.slotGroups(data, list, results)
    local lc = data[list] or {}
    local groups, seen = {}, {}
    local main = lc.Main and lc.Main.Slots
    if type(main) == 'table' then
        for _, g in ipairs(main) do
            local slots = {}
            for _, sl in ipairs(g.Slots or {}) do
                if sl == 'Wrists' then
                    for _, w in ipairs({ 'Wrist1', 'Wrist2' }) do if not seen[w] then slots[#slots + 1] = w; seen[w] = true end end
                elseif sl ~= '' and not seen[sl] then slots[#slots + 1] = sl; seen[sl] = true end
            end
            groups[#groups + 1] = { name = g.Name or '', slots = slots }
        end
    end
    local rest = {}
    for _, r in ipairs(results or {}) do for slot in pairs(r) do if not seen[slot] then seen[slot] = true; rest[#rest + 1] = slot end end end
    table.sort(rest)
    if #rest > 0 then groups[#groups + 1] = { name = (#groups > 0) and 'Other' or 'Slots', slots = rest } end
    return groups
end

-- the spells a toon is missing, from lazbisalt's spell list (levels 66 to 71) and the scan's spellbook
function E.missingSpells(spells, class, scan)
    local book = {}
    for _, n in ipairs(type(scan) == 'table' and scan.book or {}) do book[tostring(n):lower()] = true end
    for _, sp in ipairs(type(scan) == 'table' and scan.spells or {}) do if sp.name then book[tostring(sp.name):lower()] = true end end
    local cl = (spells or {})[class]
    local out = {}
    if type(cl) ~= 'table' then return out, 0 end
    local total = 0
    for level = 71, 60, -1 do
        for _, s in ipairs(cl[level] or {}) do
            total = total + 1
            local name, source = tostring(s):match('^(.-)|(.*)$')
            name = name or s
            if not book[tostring(name):lower()] then out[#out + 1] = { level = level, name = name, source = source } end
        end
    end
    return out, total
end

return E
