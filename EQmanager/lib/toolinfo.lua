-- lib/toolinfo.lua : finds the Lua tools in the lua folder and learns about each one
-- by reading its code (it never runs it):
--   - its slash commands: every mq.bind('/name', ...) in its files, plus the words the
--     code writes after them (/ezburns scan, /ezburns show ...) as suggestions;
--   - its settings files: files its code names after mq.configDir, files in the config
--     folder named after the tool, a config subfolder with its name, and data files
--     (ini, json, or Lua files that only hold a table) in its own folder;
--   - the files in its folder.
local T = {}

local MAX_CODE = 1500000     -- characters of code read per tool
local SETTINGS_EXT = { lua = 'lua', ini = 'ini', json = 'other', txt = 'other', cfg = 'other', yaml = 'other', yml = 'other' }

local function patEsc(s) return (s:gsub('[%^%$%(%)%%%.%[%]%*%+%-%?]', '%%%0')) end
local function ext(name) return (tostring(name):lower():match('%.([%w]+)$')) end

function T.list(core)
    local out = {}
    for _, name in ipairs(core.listDir(core.luaDir)) do
        local low = name:lower()
        local path = core.luaDir .. '/' .. name
        if low:match('%.lua$') then
            out[#out + 1] = { name = (name:gsub('%.lua$', '')), kind = 'file', path = path, main = path }
        elseif core.fileExists(path .. '/init.lua') then
            out[#out + 1] = { name = name, kind = 'folder', path = path, main = path .. '/init.lua' }
        end
    end
    table.sort(out, function(a, b) return a.name:lower() < b.name:lower() end)
    return out
end

local function codeFiles(core, tool)
    if tool.kind == 'file' then return { tool.main } end
    local out = {}
    local function walk(dir, depth)
        for _, n in ipairs(core.listDir(dir)) do
            if #out >= 80 then return end
            local p = dir .. '/' .. n
            if n:lower():match('%.lua$') then
                out[#out + 1] = p
            elseif depth < 2 and core.isDir(p) then
                walk(p, depth + 1)
            end
        end
    end
    walk(tool.path, 0)
    return out
end

function T.analyze(core, tool)
    local info = { commands = {}, hints = {}, settings = {}, files = {}, codeBytes = 0, codeFiles = 0 }
    local seenSetting = {}
    local function addSetting(path, why)
        local key = tostring(path):lower():gsub('[/\\]+', '/')
        if seenSetting[key] or #info.settings >= 25 then return end
        local e = ext(path)
        local kind = e and SETTINGS_EXT[e]
        if not kind or not core.fileExists(path) then return end
        seenSetting[key] = true
        info.settings[#info.settings + 1] = { path = path, kind = kind, why = why,
            name = tostring(path):match('([^/\\]+)$') or tostring(path) }
    end

    local code = {}
    for _, p in ipairs(codeFiles(core, tool)) do
        local text = core.readFile(p, 400000)
        if text then
            info.codeBytes = info.codeBytes + #text
            if tool.kind == 'folder' and text:sub(1, 400):match('^%s*return%s*{') and not text:find('function', 1, true) then
                addSetting(p, 'a settings file in its folder')
            else
                code[#code + 1] = text
                info.codeFiles = info.codeFiles + 1
            end
            if info.codeBytes > MAX_CODE then break end
        end
    end
    local all = table.concat(code, '\n')

    -- slash commands
    local seen = {}
    for cmd in all:gmatch([=[bind%s*%(%s*['"](/[%w_%-]+)['"]]=]) do
        local k = cmd:lower()
        if not seen[k] then
            seen[k] = true
            info.commands[#info.commands + 1] = cmd
        end
    end
    table.sort(info.commands, function(a, b) return a:lower() < b:lower() end)
    for _, cmd in ipairs(info.commands) do
        local words, hs = {}, {}
        for w in all:gmatch(patEsc(cmd) .. '%s+([%a][%w_%-]*)') do
            local lw = w:lower()
            if not words[lw] and #hs < 12 then
                words[lw] = true
                hs[#hs + 1] = cmd .. ' ' .. w
            end
        end
        info.hints[cmd] = hs
    end

    -- settings files the code names after mq.configDir
    for rel in all:gmatch([=[configDir%s*%.%.%s*['"]([^'"]+)['"]]=]) do
        rel = rel:gsub('^[/\\]+', '')
        local path = core.configDir .. '/' .. rel
        if rel == '' then
            -- the whole config folder, not a settings file
        elseif ext(rel) then
            addSetting(path, 'named in its code')
        elseif core.isDir(path) then
            for _, f in ipairs(core.listDir(path)) do addSetting(path .. '/' .. f, 'in a folder its code names') end
        end
    end
    -- files in the config folder named after the tool, and a config folder with its name
    local low = tool.name:lower()
    if #low >= 4 then
        for _, f in ipairs(core.listDir(core.configDir)) do
            local fl = f:lower()
            local p = core.configDir .. '/' .. f
            if fl:find(low, 1, true) then
                if core.isDir(p) then
                    for _, g in ipairs(core.listDir(p)) do addSetting(p .. '/' .. g, 'in config\\' .. f) end
                else
                    addSetting(p, 'named after it')
                end
            end
        end
    end
    -- ini and json files in its own folder
    if tool.kind == 'folder' then
        for _, f in ipairs(core.listDir(tool.path)) do
            local e = ext(f)
            if e == 'ini' or e == 'json' then addSetting(tool.path .. '/' .. f, 'in its folder') end
        end
        for _, f in ipairs(core.listDir(tool.path)) do
            if #info.files >= 60 then break end
            info.files[#info.files + 1] = f
        end
    end
    return info
end

return T
