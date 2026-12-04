-- lib/socials.lua : EverQuest socials (the game's own hotkeys) for EQmanager's Hotkeys tabs.
--   Each toon's socials live in the EverQuest folder, in <Name>_<server>.ini, under [Socials]:
--     Page#Button#Name=, Page#Button#Color=, Page#Button#Line1= ... Line5=
--   10 pages of 12 socials, 5 lines each. Hotbars ([HotButtons...] sections) point to a
--   social as E<number>, counting from 0 at page 1 button 1.
--   EverQuest reads the file when the toon logs in and writes its own copy when it camps,
--   so a toon's socials are edited while it is logged out.
local S = {}

S.PAGES, S.BUTTONS, S.LINES = 10, 12, 5

local function trim(s) return (tostring(s or ''):gsub('^%s+', ''):gsub('%s+$', '')) end

-- Each toon's settings file in the EverQuest folder: <Name>_<server>.ini (names are letters only).
function S.charFiles(core)
    local out = {}
    local game = core.path('game')
    if not game then return out end
    for _, f in ipairs(core.listDir(game)) do
        local name, server = f:match('^(%a+)_(.+)%.[iI][nN][iI]$')
        if name and name:upper() ~= 'UI' and not server:lower():match('_lo%d*$') then
            out[#out + 1] = { name = name, server = server, file = f, path = game .. '/' .. f }
        end
    end
    table.sort(out, function(a, b) return a.name:lower() < b.name:lower() end)
    return out
end

-- Each toon's UI file in the EverQuest folder: UI_<Name>_<server>.ini (window layout, skin).
function S.uiFiles(core)
    local out = {}
    local game = core.path('game')
    if not game then return out end
    for _, f in ipairs(core.listDir(game)) do
        local name, server = f:match('^[Uu][Ii]_(%a+)_(.+)%.[iI][nN][iI]$')
        if name then out[#out + 1] = { name = name, server = server, file = f, path = game .. '/' .. f } end
    end
    table.sort(out, function(a, b) return (a.name .. a.server):lower() < (b.name .. b.server):lower() end)
    return out
end

-- The UISkin= line of a UI file (any section), or nil
function S.skinOf(text)
    for line in (tostring(text or '') .. '\n'):gmatch('([^\n]*)\n') do
        local v = line:gsub('\r', ''):match('^%s*[Uu][Ii][Ss][Kk][Ii][Nn]%s*=%s*(.-)%s*$')
        if v then return v end
    end
    return nil
end

function S.key(page, button, field) return string.format('Page%dButton%d%s', page, button, field) end
function S.index(page, button) return (page - 1) * S.BUTTONS + (button - 1) end
function S.fromIndex(n)
    n = tonumber(n) or 0
    return math.floor(n / S.BUTTONS) + 1, (n % S.BUTTONS) + 1
end

-- All of [Socials] at once: lowercase key -> line index
local function socialsIndex(I, doc)
    local sec = I.find(doc, 'Socials')
    local map = {}
    if not sec then return map, nil end
    for _, i in ipairs(I.entries(doc, sec)) do
        local ln = doc.lines[i]
        if ln.on then map[trim(ln.key):lower()] = i end
    end
    return map, sec
end

function S.get(I, doc, page, button)
    local map = socialsIndex(I, doc)
    local function val(field)
        local i = map[S.key(page, button, field):lower()]
        return i and doc.lines[i].value or ''
    end
    local s = { name = val('Name'), color = val('Color'), lines = {} }
    for l = 1, S.LINES do s.lines[l] = val('Line' .. l) end
    return s
end

function S.isEmpty(s)
    if trim(s.name) ~= '' then return false end
    for _, l in ipairs(s.lines or {}) do if trim(l) ~= '' then return false end end
    return true
end

-- Write one social into the doc (the file is saved by the caller).
function S.put(I, doc, page, button, s)
    local map, sec = socialsIndex(I, doc)
    if not sec then
        I.snapshot(doc)
        local last = doc.lines[#doc.lines]
        if last and last.term == '' then last.term = doc.eol end
        doc.nextId = (doc.nextId or 0) + 1
        doc.lines[#doc.lines + 1] = { kind = 'section', name = 'Socials', raw = '[Socials]', term = doc.eol, id = doc.nextId }
        map, sec = socialsIndex(I, doc)
    end
    local function set(field, value)
        value = tostring(value or '')
        local k = S.key(page, button, field)
        local i = map[k:lower()]
        if i then
            if doc.lines[i].value ~= value then I.setValue(doc, i, value) end
        elseif value ~= '' then
            local secNow = I.find(doc, 'Socials')
            local ents = I.entries(doc, secNow)
            local after = ents[#ents] or secNow.first
            I.insertAfter(doc, after, k, value, true)
            map = socialsIndex(I, doc)
        end
    end
    set('Name', s.name)
    set('Color', (trim(s.color) ~= '' and s.color) or (map[S.key(page, button, 'Color'):lower()] and s.color) or '')
    for l = 1, S.LINES do set('Line' .. l, (s.lines or {})[l] or '') end
end

-- Hotbars: every [HotButtons...] line, with socials named
function S.hotbars(I, doc)
    local out = {}
    for _, sec in ipairs(I.sections(doc)) do
        if sec.name:lower():match('^hotbuttons') then
            for _, i in ipairs(I.entries(doc, sec)) do
                local ln = doc.lines[i]
                local page, button = trim(ln.key):match('^Page(%d+)Button(%d+)$')
                if page then
                    local parts = {}
                    for p in (ln.value .. ','):gmatch('([^,]*),') do parts[#parts + 1] = p end
                    local first = parts[1] or ''
                    local kind, num = first:match('^(%a)(%-?%d+)$')
                    local item = { section = sec.name, page = tonumber(page), button = tonumber(button), raw = ln.value,
                        label = trim(parts[#parts] or ''), kind = kind, num = tonumber(num) }
                    if kind == 'E' and item.num then
                        item.socialPage, item.socialButton = S.fromIndex(item.num)
                    end
                    out[#out + 1] = item
                end
            end
        end
    end
    return out
end

-- "/pause 5, /cast 1" -> 0.5, "/cast 1";   "/pause 5" -> 0.5, ''
function S.splitPause(line)
    line = trim(line)
    local n, rest = line:match('^/[pP][aA][uU][sS][eE]%s+(%d+)%s*,%s*(.*)$')
    if n then return tonumber(n) / 10, trim(rest) end
    n = line:match('^/[pP][aA][uU][sS][eE]%s+(%d+)%s*$')
    if n then return tonumber(n) / 10, '' end
    return 0, line
end

-- Steps for trying a social here: { { wait = seconds, cmd = '/...' }, ... }
function S.steps(lines)
    local out = {}
    for _, l in ipairs(lines or {}) do
        local wait, cmd = S.splitPause(l)
        if wait > 0 or cmd ~= '' then out[#out + 1] = { wait = wait, cmd = cmd } end
    end
    return out
end

-- A social as a ButtonMaster command: one command per line, /pause turned into /timed
-- (ButtonMaster does not wait on /pause).
function S.toButtonMaster(lines)
    local out, acc = {}, 0
    for _, l in ipairs(lines or {}) do
        local wait, cmd = S.splitPause(l)
        acc = acc + math.floor(wait * 10 + 0.5)
        if cmd ~= '' then
            if acc > 0 then out[#out + 1] = string.format('/timed %d %s', acc, cmd) else out[#out + 1] = cmd end
        end
    end
    return table.concat(out, '\n')
end

-- A ButtonMaster command as social lines (at most 5; /timed N turned back into /pause).
function S.fromButtonMaster(cmd)
    local lines, notes, last = {}, {}, 0
    cmd = tostring(cmd or '')
    if cmd:match('^%s*%-%-%s*lua') then
        notes[#notes + 1] = 'This button is Lua code, not commands - it cannot be a social.'
        return lines, notes
    end
    for raw in (cmd .. '\n'):gmatch('([^\n]*)\n') do
        local l = trim(raw)
        if l ~= '' then
            local n, rest = l:match('^/[tT][iI][mM][eE][dD]%s+(%d+)%s+(.*)$')
            if n then
                local wait = tonumber(n) - last
                last = tonumber(n)
                if wait > 0 then l = string.format('/pause %d, %s', wait, trim(rest)) else l = trim(rest) end
            end
            lines[#lines + 1] = l
        end
    end
    if #lines > S.LINES then
        notes[#notes + 1] = string.format('It has %d lines; a social holds 5, so only the first 5 came over.', #lines)
        while #lines > S.LINES do table.remove(lines) end
    end
    return lines, notes
end

-- Plain-language notes about a social's lines.
function S.notes(s)
    local out = {}
    if trim(s.name) == '' and not S.isEmpty(s) then out[#out + 1] = 'It has no name - the button would be blank.' end
    for i, l in ipairs(s.lines or {}) do
        local t = trim(l)
        if t ~= '' and t:sub(1, 1) ~= '/' then
            out[#out + 1] = string.format('Line %d does not start with / - the game would say it out loud in your chat channel.', i)
        end
        if #t > 100 then out[#out + 1] = string.format('Line %d is very long (%d characters) - the game may cut it off.', i, #t) end
    end
    return out
end

return S
