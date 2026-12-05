-- lib/mapdata.lua : EverQuest's own maps and World Atlas, read for EQmanager's Maps tab.
-- Maps: <EverQuest>\maps\<zone>.txt and its layers <zone>_1.txt, _2, _3 (Brewall's format, which EverQuest uses):
--   L x1, y1, z1,  x2, y2, z2,  r, g, b          a line
--   P x, y, z,  r, g, b,  size,  Some_Label       a point with a name
-- A map's x and y are the negatives of /loc's X and Y: /loc Y = -y, X = -x (so /nav locyxz -y -x z).
-- Atlas: <EverQuest>\Atlas\Default\<page>.xml - the page's tiles (Image File + Rect), its labels (Label Text X Y)
-- and its links (Link ClickAction 1 = another page, 2 = a zone's map, FileToOpen, ToolTip, Rect) on a 512 x 512 page.
local D = { maps = {}, pages = {} }

local function readAll(p)
    local f = io.open(p, 'rb')
    if not f then return nil end
    local s = f:read('*a')
    f:close()
    return s
end

-- the folders maps can be in (the default set first, then Brewall's)
function D.mapDirs(game, set)
    local dirs = {}
    if not game or game == '' then return dirs end
    if set == 'Brewall' then dirs[#dirs + 1] = game .. '/maps/Brewall' end
    dirs[#dirs + 1] = game .. '/maps'
    if set ~= 'Brewall' then dirs[#dirs + 1] = game .. '/maps/Brewall' end
    return dirs
end

-- one zone's map: { lines = flat array (x1,y1,z1,x2,y2,z2,r,g,b ...), points = { {x,y,z,r,g,b,size,label,layer} }, bounds, files }
function D.load(game, zone, set)
    zone = tostring(zone or ''):lower()
    local key = tostring(set) .. '|' .. zone
    if D.maps[key] ~= nil then return D.maps[key] or nil end
    D.maps[key] = false
    local m = { zone = zone, lines = {}, layerOf = {}, points = {}, files = {}, minX = math.huge, minY = math.huge, maxX = -math.huge, maxY = -math.huge, minZ = math.huge, maxZ = -math.huge }
    for _, dir in ipairs(D.mapDirs(game, set)) do
        local any = false
        for layer = 0, 3 do
            local path = dir .. '/' .. zone .. (layer == 0 and '' or ('_' .. layer)) .. '.txt'
            local text = readAll(path)
            if text then
                any = true
                m.files[#m.files + 1] = path
                local L = m.lines
                m.seen = m.seen or {}
                for line in text:gmatch('[^\r\n]+') do
                    local kind = line:sub(1, 1)
                    if kind == 'L' then
                        -- the numbers, however they are separated (commas and/or spaces)
                        local n9 = {}
                        for v in line:sub(2):gmatch('[%-%d%.]+') do n9[#n9 + 1] = tonumber(v); if #n9 == 9 then break end end
                        local a, b, c, d, e, f, r, g, bl = n9[1], n9[2], n9[3], n9[4], n9[5], n9[6], n9[7], n9[8], n9[9]
                        local key = a and table.concat({ a, b, c, d, e, f }, ',')
                        if a and bl and not (a == d and b == e) and not m.seen[key] then
                            m.seen[key] = true
                            local x1, y1, z1, x2, y2, z2 = a, b, c, d, e, f
                            local n = #L
                            L[n + 1], L[n + 2], L[n + 3], L[n + 4], L[n + 5], L[n + 6] = x1, y1, z1, x2, y2, z2
                            L[n + 7], L[n + 8], L[n + 9] = tonumber(r), tonumber(g), tonumber(bl)
                            m.layerOf[#m.layerOf + 1] = layer
                            if x1 < m.minX then m.minX = x1 end; if x2 < m.minX then m.minX = x2 end
                            if y1 < m.minY then m.minY = y1 end; if y2 < m.minY then m.minY = y2 end
                            if x1 > m.maxX then m.maxX = x1 end; if x2 > m.maxX then m.maxX = x2 end
                            if y1 > m.maxY then m.maxY = y1 end; if y2 > m.maxY then m.maxY = y2 end
                            if z1 < m.minZ then m.minZ = z1 end; if z1 > m.maxZ then m.maxZ = z1 end
                        end
                    elseif kind == 'P' then
                        -- seven numbers, then the name (a missing comma is fine)
                        local nums, rest = {}, line:sub(2)
                        local pos = 1
                        while #nums < 7 do
                            local s0, e0 = rest:find('[%-%d%.]+', pos)
                            if not s0 then break end
                            nums[#nums + 1] = tonumber(rest:sub(s0, e0))
                            pos = e0 + 1
                        end
                        local a, b, c, r, g, bl, sz = nums[1], nums[2], nums[3], nums[4], nums[5], nums[6], nums[7]
                        local label = rest:sub(pos):gsub('^[%s,]+', ''):gsub('%s+$', '')
                        if a and sz then
                            m.points[#m.points + 1] = { x = tonumber(a), y = tonumber(b), z = tonumber(c), r = tonumber(r), g = tonumber(g), b = tonumber(bl),
                                size = tonumber(sz), label = (label:gsub('_', ' ')), layer = layer }
                        end
                    end
                end
            end
        end
        if any then break end            -- the first folder that has this zone
    end
    m.seen = nil
    if #m.files == 0 then return nil end
    if m.minX == math.huge then
        for _, p in ipairs(m.points) do
            m.minX, m.maxX = math.min(m.minX, p.x), math.max(m.maxX, p.x)
            m.minY, m.maxY = math.min(m.minY, p.y), math.max(m.maxY, p.y)
        end
    end
    m.count = #m.lines / 9
    D.maps[key] = m
    return m
end

-- every zone that has a map (for the zone picker)
function D.zones(game, listDir, set)
    local seen, out = {}, {}
    for _, dir in ipairs(D.mapDirs(game, set)) do
        for _, f in ipairs(listDir(dir)) do
            local low = f:lower()
            local z = low:match('^(.-)_%d%.txt$') or low:match('^(.-)%.txt$')
            if z and z ~= '' and not seen[z] then seen[z] = true; out[#out + 1] = z end
        end
    end
    table.sort(out)
    return out
end

-- what kind of place it is. Brewall's maps colour-code their places (their own legend, drawn on the Plane of
-- Knowledge map, and checked on all 545 maps on 2026-12-03: the name agrees with the colour for banks 100%,
-- quests 98%, guildmasters 98%, tradeskill 95%, merchants 94%, zone lines 87%). The colour decides for those;
-- the name decides otherwise (places drawn black, like "Caden (Merchant)"); a ground spawn needs both.
D.KINDS = {
    { 'Zone lines', { ' to ', '^to ', 'zone line', 'zoneline', ' zl ', 'portal', 'translocator', 'teleport', 'succor' } },
    { 'Banks', { 'bank' } },
    { 'Merchants', { 'merchant', 'vendor', ' shop', 'trader', '(general)' } },
    { 'Guildmasters', { 'guildmaster', 'guild master', 'trainer', ' gm ', '(gm ', '(gm)', ' gm)' } },
    { 'Tradeskill', { 'forge', ' oven', 'kiln', ' loom', 'brew barrel', 'brewing', 'pottery wheel', "potter's wheel", 'jeweler', 'fletching', 'tinkering table', 'tradeskill' } },
    { 'Ground spawns', { '^gs ', '^gs:', 'ground spawn' } },
    { 'Quests', { 'quest', 'task master', 'mission' } },
    { 'Soulbinders', { 'soulbinder', 'soul binder', ' bind ' } },
}
local COLOUR = { ['255,0,0'] = 'Zone lines', ['240,0,0'] = 'Zone lines', ['255,210,0'] = 'Banks', ['0,127,0'] = 'Merchants', ['0,128,0'] = 'Merchants',
    ['128,128,128'] = 'Guildmasters', ['127,127,127'] = 'Guildmasters', ['128,0,128'] = 'Tradeskill', ['127,0,127'] = 'Tradeskill',
    ['0,127,127'] = 'Quests', ['0,128,128'] = 'Quests', ['0,240,240'] = 'Quests' }
local BLUE = { ['0,0,240'] = true, ['0,0,255'] = true }
local function byName(low)
    for _, k in ipairs(D.KINDS) do
        for _, w in ipairs(k[2]) do
            if w:sub(1, 1) == '^' then if low:sub(2):find(w) then return k[1] end
            elseif low:find(w, 1, true) then return k[1] end
        end
    end
    return nil
end
function D.kind(label, r, g, b)
    local low = ' ' .. tostring(label or ''):lower() .. ' '
    local key = (r and g and b) and (math.floor(r) .. ',' .. math.floor(g) .. ',' .. math.floor(b)) or nil
    if key and COLOUR[key] then return COLOUR[key] end
    local n = byName(low)
    if n == 'Ground spawns' and key and not BLUE[key] and not low:find('ground spawn', 1, true) then return n end
    return n
end

-- the distance from a point to the nearest wall (to check the map's way round against where you stand)
function D.nearestWall(m, x, y)
    local best = math.huge
    local L = m.lines
    for i = 1, #L, 9 do
        local x1, y1, x2, y2 = L[i], L[i + 1], L[i + 3], L[i + 4]
        local dx, dy = x2 - x1, y2 - y1
        local t = ((x - x1) * dx + (y - y1) * dy) / math.max(1e-9, dx * dx + dy * dy)
        if t < 0 then t = 0 elseif t > 1 then t = 1 end
        local px, py = x1 + t * dx - x, y1 + t * dy - y
        local d = px * px + py * py
        if d < best then best = d end
    end
    return math.sqrt(best)
end

-- a map point -> /loc (Y, X) and back
function D.toLoc(x, y) return -y, -x end
function D.fromLoc(locY, locX) return -locX, -locY end

---------------------------------------------------------------------------
-- The World Atlas
---------------------------------------------------------------------------
function D.atlasDir(game)
    if not game or game == '' then return nil end
    for _, d in ipairs({ '/Atlas/Default', '/atlas/default', '/Atlas' }) do
        local f = io.open(game .. d .. '/Default.xml', 'rb')
        if f then f:close(); return game .. d end
    end
    return nil
end

local function attr(s, name)
    local v = s:match(name .. '%s*=%s*"([^"]*)"')
    if v then return v end
    return s:match(name .. '%s*=%s*([%-%d%.]+)')
end

-- one page: { name, background, images = { {file, x, y, w, h} }, labels = { {text, x, y} }, links = { {page | zone, tip, x, y, w, h} } }
function D.page(dir, name)
    if not dir then return nil end
    name = tostring(name or 'Default.xml')
    if not name:lower():find('%.xml$') then name = name .. '.xml' end
    local key = dir .. '|' .. name:lower()
    if D.pages[key] ~= nil then return D.pages[key] or nil end
    D.pages[key] = false
    local text = readAll(dir .. '/' .. name)
    if not text then
        -- the file names vary in case (houseofthule.xml): find it without case
        local okL, lfs = pcall(require, 'lfs')
        if okL and lfs and lfs.dir then
            pcall(function() for f in lfs.dir(dir) do if f:lower() == name:lower() then text = readAll(dir .. '/' .. f) end end end)
        end
    end
    if not text then return nil end
    local P = { name = name:gsub('%.xml$', ''), images = {}, labels = {}, links = {} }
    local bg = text:match('<Background[^>]*>')
    if bg then P.background = attr(bg, 'Image') end
    for body in text:gmatch('<Image(.-)</Image>') do
        local file = attr(body, 'File')
        local rect = body:match('<Rect[^>]*>')
        if file and rect then
            P.images[#P.images + 1] = { file = file, x = tonumber(attr(rect, 'X')) or 0, y = tonumber(attr(rect, 'Y')) or 0, w = tonumber(attr(rect, 'CX')) or 0, h = tonumber(attr(rect, 'CY')) or 0 }
        end
    end
    for tag in text:gmatch('<Label[^>]*>') do
        local t = attr(tag, 'Text')
        if t then P.labels[#P.labels + 1] = { text = t, x = tonumber(attr(tag, 'X')) or 0, y = tonumber(attr(tag, 'Y')) or 0 } end
    end
    for head, body in text:gmatch('<Link([^>]*)>(.-)</Link>') do
        local action = tonumber(attr(head, 'ClickAction')) or 0
        local target = attr(head, 'FileToOpen') or ''
        local tip = attr(head, 'ToolTip') or target
        local rect = body:match('<Rect[^>]*>')
        if rect and target ~= '' then
            P.links[#P.links + 1] = { page = (action == 1) and target or nil, zone = (action == 2) and target:lower() or nil, tip = tip,
                x = tonumber(attr(rect, 'X')) or 0, y = tonumber(attr(rect, 'Y')) or 0, w = tonumber(attr(rect, 'CX')) or 0, h = tonumber(attr(rect, 'CY')) or 0 }
        end
    end
    D.pages[key] = P
    return P
end

-- the zones' real names, from the Atlas's links (short name -> "Plane of Knowledge"), for the zone picker
function D.zoneNames(game, listDir)
    if D._names then return D._names end
    local out = {}
    local dir = D.atlasDir(game)
    if dir then
        for _, pg in ipairs(D.pagesIn(dir, listDir)) do
            local P = D.page(dir, pg)
            for _, l in ipairs(P and P.links or {}) do
                if l.zone and l.tip and l.tip ~= '' and not out[l.zone] then out[l.zone] = l.tip end
            end
        end
    end
    D._names = out
    return out
end

-- the zones by part of the world, from the World Atlas pages (Antonica's five pages are one group, Planes and
-- PlanesOther another); a zone on several pages goes in the first. For the zone dropdown.
local ORDER = { 'Antonica', 'Faydwer', 'Odus', 'Kunark', 'Velious', 'Luclin', 'Planes', 'Gates', 'Omens', 'Darkhollow' }
local function groupOf(page)
    local p = tostring(page)
    if p:lower():find('^antonica') then return 'Antonica' end
    if p:lower():find('^planes') then return 'Planes' end
    if p:lower():find('^luclin') then return 'Luclin' end
    if p:lower() == 'houseofthule' then return 'House of Thule' end
    -- "RainofFear" -> "Rain of Fear", "Luclin_Underground" -> "Luclin Underground"
    local t = p:gsub('_', ' '):gsub('(%l)of(%u)', '%1 of %2'):gsub('(%l)(%u)', '%1 %2')
    t = t:gsub('^(%l)', string.upper)
    return t
end
function D.zoneGroups(game, listDir)
    if D._groups then return D._groups end
    local of, groups, byName = {}, {}, {}
    local dir = D.atlasDir(game)
    if dir then
        for _, pg in ipairs(D.pagesIn(dir, listDir)) do
            if pg ~= 'Default' then
                local P = D.page(dir, pg)
                local g = groupOf(pg)
                for _, l in ipairs(P and P.links or {}) do
                    if l.zone and not of[l.zone] then
                        of[l.zone] = g
                        if not byName[g] then byName[g] = { name = g, zones = {} }; groups[#groups + 1] = byName[g] end
                        byName[g].zones[#byName[g].zones + 1] = l.zone
                    end
                end
            end
        end
    end
    local rank = {}
    for i, n in ipairs(ORDER) do rank[n] = i end
    table.sort(groups, function(a, b)
        local ra, rb = rank[a.name] or 100, rank[b.name] or 100
        if ra ~= rb then return ra < rb end
        return a.name < b.name
    end)
    D._groups = { groups = groups, of = of }
    return D._groups
end

-- the pages there are (from the Atlas folder)
function D.pagesIn(dir, listDir)
    local out = {}
    for _, f in ipairs(listDir(dir or '')) do if f:lower():find('%.xml$') then out[#out + 1] = f:gsub('%.[xX][mM][lL]$', '') end end
    table.sort(out, function(a, b) if a == 'Default' then return true end; if b == 'Default' then return false end; return a:lower() < b:lower() end)
    return out
end

return D
