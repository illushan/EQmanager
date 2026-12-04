--[[
  Macros - the MacroQuest macros (.mac) in your Macros folder, Run buttons,
  and End for the one running now. Macros run on this toon only; send
  /mac <name> with the Commands tab's box to start one on other toons.
]]

local mq = require('mq')

local st = { list = {}, nextList = 0, args = '', msg = '' }

local function trim(s) return (tostring(s or ''):gsub('^%s+', ''):gsub('%s+$', '')) end
local function esc(s) return (tostring(s or ''):gsub('%%', '%%%%')) end

local function findMacros(core)
    local out = {}
    local root = core.path('macros')
    if not root then return out end
    local function walk(dir, rel, depth)
        for _, n in ipairs(core.listDir(dir)) do
            if #out >= 300 then return end
            local p = dir .. '/' .. n
            if n:lower():match('%.mac$') then
                local name = (rel == '' and '' or (rel .. '/')) .. (n:gsub('%.[mM][aA][cC]$', ''))
                out[#out + 1] = { name = name, path = p }
            elseif depth < 1 and core.isDir(p) then
                walk(p, (rel == '' and n or (rel .. '/' .. n)), depth + 1)
            end
        end
    end
    walk(root, '', 0)
    return out
end

local function tick(ctx)
    local now = os.time()
    if now >= st.nextList then
        st.nextList = now + 30
        st.list = findMacros(ctx.core)
    end
end

local function draw(ctx)
    local core = ctx.core
    local root = core.path('macros')
    ImGui.TextDisabled(esc('Macros folder: ' .. (root and core.winPath(root) or 'not found - set it in Files > Locations')))
    local running = nil
    pcall(function() running = mq.TLO.Macro.Name() end)
    if running and running ~= '' and running ~= 'NULL' then
        ImGui.TextColored(0.52, 0.86, 0.62, 1, esc('Running now: ' .. tostring(running)))
        ImGui.SameLine()
        if ImGui.SmallButton('End it##mc_end') then core.runHere('/endmac'); st.msg = 'Ended the macro.' end
    else
        ImGui.TextDisabled('No macro running.')
    end
    ImGui.SetNextItemWidth(220)
    st.args = ImGui.InputText('Words to add after the name##mc_args', st.args) or st.args
    if st.msg ~= '' then ImGui.TextColored(0.52, 0.86, 0.62, 1, esc(st.msg)) end
    ImGui.Separator()
    if #st.list == 0 then ImGui.TextDisabled('No macros found.') end
    for i, m in ipairs(st.list) do
        ImGui.PushID('mc_' .. i)
        if ImGui.SmallButton('Run') then
            local cmd = '/mac ' .. m.name .. (trim(st.args) ~= '' and (' ' .. trim(st.args)) or '')
            core.runHere(cmd)
            st.msg = 'Ran: ' .. cmd
        end
        ImGui.SameLine()
        ImGui.Text(esc(m.name))
        ImGui.PopID()
    end
end

return {
    id = 'macros',
    label = 'Macros',
    group = 'Tools',
    order = 30,
    version = '1.3',
    draw = draw,
    tick = tick,
}
