-- lib/autostart.lua : the "Starts at login" button for a Lua tool.
-- MacroQuest runs every line of two files when a toon enters the game (MacroQuest's own way to
-- start Lua at login, as its Lua docs describe):
--   config\ingame.cfg                  for EVERY toon
--   config\<server>_<Toon>.cfg         for ONE toon (server = the server's short name)
-- A line "/lua run <tool>" in one of them starts that tool. E3 can also start tools from each
-- toon's E3 ini ([Startup Commands] Command=/lua run <tool>); those lines are shown, and turning
-- the tool off switches them off with ";" (never deleted; Turbo's own lines are left alone).
-- Every change backs the file up first (<dump folder>\Backups\Startup, \E3 inis).
local A = {}
local mq = require('mq')

local cache = { e3 = {}, at = -100, cfg = {} }

local function trim(s) return (tostring(s or ''):gsub('^%s+', ''):gsub('%s+$', '')) end
local function norm(s) return trim(s):gsub('%s+', ' '):lower() end

-- does this line start the tool? "/lua run name" or "/lua run name args"
local function starts(line, name)
    local l, n = norm(line), norm(name)
    return l == '/lua run ' .. n or l:sub(1, #n + 10) == '/lua run ' .. n .. ' '
end

local function lib(core, name)
    local f = loadfile(core.scriptDir .. '/lib/' .. name .. '.lua')
    local ok, m = false, nil
    if f then ok, m = pcall(f) end
    return (ok and type(m) == 'table') and m or nil
end

-- this toon's own cfg: the server short name from an existing <server>_<Toon>.cfg, else MacroQuest's
function A.toonCfg(core)
    local me = core.me()
    if cache.cfg[me] then return cache.cfg[me].path, cache.cfg[me].guess end
    local short, guess = nil, true
    for _, f in ipairs(core.listDir(core.configDir)) do
        local srv, who = f:match('^(.+)_([^_]+)%.[cC][fF][gG]$')
        if srv and who:lower() == me:lower() then short, guess = srv, false end
    end
    if not short then
        local ok, v = pcall(function() return mq.TLO.MacroQuest.Server() end)
        if ok and type(v) == 'string' and v ~= '' then short = v end
    end
    if not short then
        local ok, v = pcall(function() return mq.TLO.EverQuest.Server() end)
        short = (ok and type(v) == 'string' and v ~= '') and v:lower():gsub('%s+', '') or 'server'
    end
    local path = core.configDir .. '/' .. short .. '_' .. me .. '.cfg'
    cache.cfg[me] = { path = path, guess = guess }
    return path, guess
end

function A.allCfg(core) return core.configDir .. '/ingame.cfg' end

local function hasLine(core, path, name)
    local text = core.readFile(path)
    if not text then return false end
    for line in (text .. '\n'):gmatch('([^\n]*)\n') do
        if starts(line, name) then return true end
    end
    return false
end

-- E3 inis whose [Startup Commands] start the tool (active lines only), read at most every 15 seconds
local function e3Lines(core, name)
    local now = os.time()
    if now - cache.at >= 15 then
        cache.at = now
        cache.e3 = {}
        local I = lib(core, 'inifile')
        local dir = core.path('e3inis')
        if I and dir then
            local suffix = trim(core.iniSuffix())
            for _, f in ipairs(core.listDir(dir)) do
                local base = f:match('^(.+)%.[iI][nN][iI]$')
                if base and (suffix == '' or base:sub(-#suffix):lower() == suffix:lower()) and not base:find('[%s%(%)]') then
                    local toon = suffix ~= '' and base:sub(1, #base - #suffix) or base
                    local path = dir .. '/' .. f
                    local text = core.readFile(path)
                    if text and text:lower():find('/lua run', 1, true) then
                        local doc = I.parse(text)
                        local sec = I.find(doc, 'Startup Commands')
                        if sec then
                            for _, i in ipairs(I.entries(doc, sec)) do
                                local ln = doc.lines[i]
                                if ln.on then cache.e3[#cache.e3 + 1] = { toon = toon, path = path, value = ln.value } end
                            end
                        end
                    end
                end
            end
        end
    end
    local out = {}
    for _, e in ipairs(cache.e3) do if starts(e.value, name) then out[#out + 1] = e end end
    return out
end

function A.state(core, name)
    local mePath, guess = A.toonCfg(core)
    return {
        all = hasLine(core, A.allCfg(core), name),
        me = hasLine(core, mePath, name),
        e3 = e3Lines(core, name),
        allPath = A.allCfg(core), mePath = mePath, meGuess = guess,
    }
end

-- add or remove "/lua run name" in one cfg file
function A.setCfg(core, path, name, on)
    local text = core.readFile(path) or ''
    local eol = text:find('\r\n', 1, true) and '\r\n' or '\r\n'
    local lines, found = {}, false
    for line in (text:gsub('\r\n', '\n') .. '\n'):gmatch('([^\n]*)\n') do
        if starts(line, name) then
            found = true
            if on then lines[#lines + 1] = line end
        else
            lines[#lines + 1] = line
        end
    end
    while #lines > 0 and trim(lines[#lines]) == '' do lines[#lines] = nil end
    if on and not found then lines[#lines + 1] = '/lua run ' .. name end
    if (on and found) or (not on and not found) then return true end
    local out = table.concat(lines, eol)
    if out ~= '' then out = out .. eol end
    local ok, err = core.safeWrite(path, out, 'Startup')
    return ok, err
end

-- switch off (with ;) the E3 [Startup Commands] lines that start the tool
function A.e3Off(core, name)
    local I, TP = lib(core, 'inifile'), lib(core, 'toolprofiles')
    if not I then return 0 end
    local done, byPath = 0, {}
    for _, e in ipairs(e3Lines(core, name)) do byPath[e.path] = true end
    for path in pairs(byPath) do
        local doc = I.parse(core.readFile(path) or '')
        local sec = I.find(doc, 'Startup Commands')
        local changed = false
        if sec then
            for _, i in ipairs(I.entries(doc, sec)) do
                local ln = doc.lines[i]
                local owned = TP and TP.owner('Startup Commands', trim(ln.key), ln.value)
                if ln.on and starts(ln.value, name) and not owned then
                    I.toggle(doc, i)
                    changed, done = true, done + 1
                end
            end
        end
        if changed then core.safeWrite(path, I.serialize(doc), 'E3 inis') end
    end
    cache.at = -100
    return done
end

-- The button: "Starts at login: On / Off", with who it is for
function A.draw(core, cfg, name, prof, id)
    local okS, s = pcall(A.state, core, name)
    if not okS then return end
    local on = s.all or s.me or #s.e3 > 0
    if type(cfg.autostartFor) ~= 'table' then cfg.autostartFor = {} end
    local scope = cfg.autostartFor[name:lower()] or ((prof and prof.runs == 'every') and 'all' or 'me')
    local label = core.withIcon(on and 'FA_TOGGLE_ON' or 'FA_TOGGLE_OFF', on and 'Starts at login: On' or 'Starts at login: Off')
    local pushed = 0
    if on and ImGuiCol then
        if pcall(ImGui.PushStyleColor, ImGuiCol.Button, 0.20, 0.55, 0.32, 0.95) then pushed = 1 end
    end
    local clicked = ImGui.SmallButton(label .. '##as_' .. id)
    if pushed > 0 then pcall(ImGui.PopStyleColor, pushed) end
    if ImGui.IsItemHovered() then
        local where = {}
        if s.all then where[#where + 1] = 'every toon (' .. core.winPath(s.allPath) .. ')' end
        if s.me then where[#where + 1] = 'this toon (' .. core.winPath(s.mePath) .. ')' end
        if #s.e3 > 0 then
            local t = {}
            for _, e in ipairs(s.e3) do t[#t + 1] = e.toon end
            where[#where + 1] = 'E3 Startup Commands on ' .. table.concat(t, ', ')
        end
        ImGui.SetTooltip(on and ('Starts at login from: ' .. table.concat(where, '; ') .. '. Click to turn it off everywhere.')
            or ('Click to start it at login for ' .. (scope == 'all' and 'every toon (ingame.cfg)' or ('this toon (' .. core.winPath(s.mePath) .. ')')) .. '.'))
    end
    local msg = nil
    if clicked then
        if on then
            local okA = A.setCfg(core, s.allPath, name, false)
            local okM = A.setCfg(core, s.mePath, name, false)
            local n = A.e3Off(core, name)
            msg = name .. ' no longer starts at login' .. (n > 0 and (' (' .. n .. ' E3 Startup Commands line' .. (n == 1 and '' or 's') .. ' switched off with ;)') or '') .. '.'
            if not (okA and okM) then msg = 'Could not change a startup file for ' .. name .. '.' end
        else
            local ok, err = A.setCfg(core, scope == 'all' and s.allPath or s.mePath, name, true)
            msg = ok and (name .. ' now starts at login on ' .. (scope == 'all' and 'every toon.' or 'this toon.')) or ('Could not save: ' .. tostring(err))
        end
        core.log(msg)
    end
    -- who it is for (when turning it on)
    if not on then
        ImGui.SameLine()
        local items = { 'this toon', 'every toon' }
        ImGui.SetNextItemWidth(110)
        local idx = ImGui.Combo('##asfor_' .. id, scope == 'all' and 2 or 1, items, 2)
        if type(idx) == 'number' and items[idx] then
            local want = idx == 2 and 'all' or 'me'
            if want ~= scope then cfg.autostartFor[name:lower()] = want; core.markDirty() end
        end
        if ImGui.IsItemHovered() then
            ImGui.SetTooltip((prof and prof.runs == 'driver') and (name .. ' starts itself on the other toons - start it on one toon only.')
                or 'Every toon uses config\\ingame.cfg; this toon uses its own <server>_<Toon>.cfg.')
        end
    end
    return msg
end

return A
