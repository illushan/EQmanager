-- lib/xmlcheck.lua : a quick check that an EverQuest UI XML file closes every tag it opens.
-- A file that does not is the usual reason a skin will not load. It does not judge the
-- contents, only the shape: <Tag> ... </Tag>, <Tag/>, comments, and <?xml ...?>.
local X = {}

-- Returns ok, problem text (with the line number), number of tags seen
function X.check(text)
    text = tostring(text or '')
    local stack = {}
    local pos, count = 1, 0
    local len = #text
    -- line numbers, counted once as the check moves forward (big files stay fast)
    local line, counted = 1, 0
    local function lineAt(_, at)
        if at > counted then
            local _, n = text:sub(counted + 1, at):gsub('\n', '')
            line = line + n
            counted = at
        end
        return line
    end
    while pos <= len do
        local lt = text:find('<', pos, true)
        if not lt then break end
        if text:sub(lt, lt + 3) == '<!--' then
            local e = text:find('-->', lt + 4, true)
            if not e then return false, 'A comment that never ends (line ' .. lineAt(text, lt) .. ').', count end
            pos = e + 3
        elseif text:sub(lt, lt + 8) == '<![CDATA[' then
            local e = text:find(']]>', lt + 9, true)
            if not e then return false, 'A CDATA block that never ends (line ' .. lineAt(text, lt) .. ').', count end
            pos = e + 3
        elseif text:sub(lt, lt + 1) == '<?' or text:sub(lt, lt + 1) == '<!' then
            local e = text:find('>', lt + 2, true)
            if not e then return false, 'An unfinished <? or <! line (line ' .. lineAt(text, lt) .. ').', count end
            pos = e + 1
        else
            local gt = text:find('>', lt + 1, true)
            if not gt then return false, 'A tag that never closes its > (line ' .. lineAt(text, lt) .. ').', count end
            local inner = text:sub(lt + 1, gt - 1)
            count = count + 1
            local closing = inner:match('^%s*/%s*([%w_:%.%-]+)')
            if closing then
                local top = stack[#stack]
                if not top then
                    return false, '</' .. closing .. '> closes a tag that was never opened (line ' .. lineAt(text, lt) .. ').', count
                end
                if top.name:lower() ~= closing:lower() then
                    return false, string.format('</%s> on line %d, but <%s> (line %d) is still open.', closing, lineAt(text, lt), top.name, top.line), count
                end
                stack[#stack] = nil
            elseif not inner:match('/%s*$') then
                local name = inner:match('^%s*([%w_:%.%-]+)')
                if not name then return false, 'A tag with no name (line ' .. lineAt(text, lt) .. ').', count end
                stack[#stack + 1] = { name = name, line = lineAt(text, lt) }
            end
            pos = gt + 1
        end
    end
    if #stack > 0 then
        local top = stack[#stack]
        return false, string.format('<%s> on line %d is never closed.', top.name, top.line), count
    end
    return true, nil, count
end

-- The files EQUI.xml lists (<Include>file.xml</Include>)
function X.includes(text)
    local out = {}
    for f in tostring(text or ''):gmatch('<[Ii]nclude>%s*([^<]-)%s*</[Ii]nclude>') do out[#out + 1] = f end
    return out
end

return X
