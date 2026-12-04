-- lib/art.lua : EverQuest's own art in EQmanager - the banner's emblem and twinkle, each part's emblem, a window
-- background. The pictures come from <EverQuest>\SpellEffects (the game's spell art: dds, tga, png) and from
-- lua\EQmanager\art, where you can put your own (png, tga, dds, jpg, bmp). Many SpellEffects pictures are sheets
-- of animation frames (2x2, 4x4 or 8x8): "frames" plays them one after another.
local mq = require('mq')
local A = { tex = {}, list = nil, listAt = 0 }

local EXT = { png = true, tga = true, dds = true, jpg = true, jpeg = true, bmp = true }

function A.dirs(core)
    local d = { core.scriptDir .. '/art' }
    local game = core.path('game')
    if game then d[#d + 1] = game .. '/SpellEffects' end
    return d
end

-- every picture there is: { {name, path, mine} }, yours first
function A.all(core)
    if A.list and os.time() - A.listAt < 30 then return A.list end
    local out, seen = {}, {}
    for i, dir in ipairs(A.dirs(core)) do
        local names = core.listDir(dir)
        table.sort(names, function(a, b) return a:lower() < b:lower() end)
        for _, f in ipairs(names) do
            local ext = f:lower():match('%.(%w+)$')
            if ext and EXT[ext] and not seen[f:lower()] then
                seen[f:lower()] = true
                out[#out + 1] = { name = f, path = dir .. '/' .. f, mine = (i == 1) }
            end
        end
    end
    A.list, A.listAt = out, os.time()
    return out
end

function A.find(core, name)
    if not name or name == '' then return nil end
    for _, x in ipairs(A.all(core)) do if x.name:lower() == tostring(name):lower() then return x.path end end
    return nil
end

function A.texture(path)
    if not path then return nil end
    if A.tex[path] ~= nil then return A.tex[path] or nil end
    A.tex[path] = false
    if mq.CreateTexture then
        local ok, t = pcall(mq.CreateTexture, path)
        if ok and t then A.tex[path] = t end
    end
    return A.tex[path] or nil
end

local function v2(x, y) if ImVec2 then return ImVec2(x, y) end; return nil end

-- draw a picture (size x size); frames = 1, 2, 4 or 8 (a sheet of n x n frames, played at fps)
function A.image(core, name, size, frames, fps, tint)
    local t = A.texture(A.find(core, name))
    if not t or not ImVec2 then return false end
    local n = tonumber(frames) or 1
    local u0, v0, u1, v1 = 0, 0, 1, 1
    if n > 1 then
        local i = math.floor(os.clock() * (fps or 12)) % (n * n)
        local c, r = i % n, math.floor(i / n)
        u0, v0, u1, v1 = c / n, r / n, (c + 1) / n, (r + 1) / n
    end
    local ok = false
    if tint and ImVec4 then
        ok = pcall(ImGui.Image, t:GetTextureID(), v2(size, size), v2(u0, v0), v2(u1, v1), ImVec4(tint[1], tint[2], tint[3], tint[4] or 1))
    end
    if not ok then ok = pcall(ImGui.Image, t:GetTextureID(), v2(size, size), v2(u0, v0), v2(u1, v1)) end
    return ok
end

-- a faint picture across the whole window, behind what is in it
function A.background(core, name, alpha)
    local t = A.texture(A.find(core, name))
    if not t or not ImVec2 then return false end
    return pcall(function()
        local dl = ImGui.GetWindowDrawList()
        local x, y = ImGui.GetWindowPos()
        local w, h = ImGui.GetWindowSize()
        if type(x) == 'table' then x, y = x.x, x.y end
        if type(w) == 'table' then w, h = w.x, w.y end
        local col = 0xFFFFFFFF
        local okC, c = pcall(ImGui.GetColorU32, 1, 1, 1, alpha or 0.12)
        if okC and c then col = c elseif ImVec4 then col = ImGui.GetColorU32(ImVec4(1, 1, 1, alpha or 0.12)) end
        -- keep the picture square, centred
        local s = math.max(w, h)
        dl:AddImage(t:GetTextureID(), ImVec2(x + (w - s) / 2, y + (h - s) / 2), ImVec2(x + (w + s) / 2, y + (h + s) / 2), ImVec2(0, 0), ImVec2(1, 1), col)
    end)
end

-- the art each part gets unless you choose (from EverQuest's SpellEffects)
A.PARTS = { Home = 'quellious.dds', Fix = 'rodcetnife.dds', Play = 'proc_mana01.dds', DPS = 'proc_fire01.dds', Toons = 'prexus.dds',
    Inventory = 'gemshsp601.dds', BiS = 'gemshsp601.dds', Maps = 'portal_felwithe.dds', E3 = 'gears02.dds', Hotkeys = 'proc_magic03.dds',
    UI = 'proc_chromatic01.dds', Tools = 'hammersp601.dds', Files = 'proc_banish01.dds', Help = 'fullmoon01.dds', Setup = 'gears01.dds' }

return A
