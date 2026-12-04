-- lib/mystats.lua : get a toon's #mystats readout out of the chat and into EQmanager.
-- The server answers #mystats in the chat window (for yourself when you target yourself; for your pet
-- when you target it). This targets the toon itself, says #mystats, keeps every line that comes back
-- for a few seconds, and - if too few came through - reads the chat window itself and takes the block
-- that starts at the newest "Base Race:" line. The pet's readout is taken the same way, and the target
-- is put back. Everything received is kept as "raw" too, so a new format can be read later.
local M = {}

local CHAT = { ' tells ', ' says', ' shouts', ' auctions', 'out of character', ' begins to ', ' hits ', ' misses ',
    ' points of ', ' slashes ', ' crushes ', ' pierces ', ' bashes ', ' kicks ', ' bites ', ' has been slain', ' was slain',
    ' looted ', ' spell fizzles', ' is interrupted', ' joins ', ' has left ', ' has fallen ', ' tells the ' }

-- does a line look like part of a stats readout (and not chat, combat or an [E3] echo)?
function M.isStats(line)
    line = tostring(line or '')
    if line:match('^%s*%[') or not line:find(':', 1, true) then return false end
    local l = ' ' .. line:lower() .. ' '
    for _, w in ipairs(CHAT) do if l:find(w, 1, true) then return false end end
    return true
end

-- the readout out of a list of lines: from the newest "Base Race:" line on, else every stats-looking line
function M.extract(lines)
    local start = nil
    for i = #lines, 1, -1 do
        if tostring(lines[i]):find('Base Race:', 1, true) then start = i; break end
    end
    local out = {}
    if start then
        local misses = 0
        for i = start, #lines do
            if M.isStats(lines[i]) then out[#out + 1] = lines[i]; misses = 0
            else misses = misses + 1; if misses > 3 then break end end
            if #out >= 90 then break end
        end
    else
        for _, l in ipairs(lines) do if M.isStats(l) and #out < 90 then out[#out + 1] = l end end
    end
    return out
end

-- text as lines (a message can hold several lines; tags and MacroQuest colour codes dropped)
function M.splitWindow(text)
    text = tostring(text or ''):gsub('<[Bb][Rr]%s*/?>', '\n'):gsub('<[^>]->', '')
    text = text:gsub('\a#%x%x%x%x%x%x', ''):gsub('\a[%a%-]', '')
    local out = {}
    for line in (text .. '\n'):gmatch('([^\n]*)\n') do
        line = line:gsub('\r', ''):gsub('^%s+', ''):gsub('%s+$', '')
        if line ~= '' then out[#out + 1] = line end
    end
    return out
end

-- EverQuest's own log of this toon (eqlog_<Name>_<server>.txt in its Logs folder): plain file reading,
-- nothing in the game is touched. Reading a chat WINDOW's text crashed toons (1.15/1.16) and is not done.
local function logPath(mq)
    local name = tostring(mq.TLO.Me.CleanName() or '')
    local dirs = {}
    -- the EverQuest folder EQmanager found (saved in its settings), then MacroQuest's idea of it
    pcall(function()
        local f = loadfile(mq.configDir .. '/EQmanager.lua')
        local t = f and f()
        if type(t) == 'table' and type(t.resolvedGame) == 'string' and t.resolvedGame ~= '' then dirs[#dirs + 1] = t.resolvedGame .. '/Logs' end
        if type(t) == 'table' and type(t.paths) == 'table' and type(t.paths.game) == 'string' and t.paths.game ~= '' then dirs[#dirs + 1] = t.paths.game .. '/Logs' end
    end)
    pcall(function() local p = mq.TLO.EverQuest.Path(); if p and p ~= '' then dirs[#dirs + 1] = tostring(p) .. '/Logs' end end)
    -- this toon's newest eqlog_<Name>_<anything>.txt in any of them
    local okL, lfs = pcall(require, 'lfs')
    local best, bestT = nil, -1
    for _, d in ipairs(dirs) do
        if okL and lfs and lfs.dir then
            pcall(function()
                for f in lfs.dir(d) do
                    if f:lower():find('^eqlog_' .. name:lower() .. '_') and f:lower():find('%.txt$') then
                        local t = lfs.attributes(d .. '/' .. f, 'modification') or 0
                        if t > bestT then best, bestT = d .. '/' .. f, t end
                    end
                end
            end)
        end
    end
    return best, dirs[1]
end
local function fileSize(p)
    local f = p and io.open(p, 'rb')
    if not f then return nil end
    local n = f:seek('end')
    f:close()
    return n
end
-- the lines written to the log since a byte position (the timestamp "[Wed Dec 03 01:23:45 2026] " taken off)
local function logSince(p, pos)
    local f = p and io.open(p, 'rb')
    if not f then return {} end
    f:seek('set', pos or 0)
    local t = f:read('*a') or ''
    f:close()
    local out = {}
    for line in (t .. '\n'):gmatch('([^\n]*)\n') do
        line = line:gsub('\r', ''):gsub('^%[[^%]]+%]%s*', '')
        if line ~= '' then out[#out + 1] = line end
    end
    return out
end

-- say #mystats with the given target and keep what comes back
local function ask(mq, targetCmd, seconds)
    local got = {}
    local okE = pcall(function()
        mq.event('eqm_mystats_any', '#*#', function(line)
            -- one message can hold many lines: keep each
            for _, l in ipairs(M.splitWindow(line)) do if #got < 300 then got[#got + 1] = l end end
        end)
    end)
    if targetCmd then mq.cmd(targetCmd); mq.delay(300) end
    mq.cmd('/say #mystats')
    for _ = 1, math.floor((seconds or 3.5) * 10) do mq.delay(100); pcall(mq.doevents) end
    if okE then pcall(function() mq.unevent('eqm_mystats_any') end) end
    return got
end

-- which popup windows are open now (only asked whether they are open - that is safe), for the dump:
-- on some servers #mystats shows its numbers in a popup window, which chat events and the log never see
local POPUPS = { 'LargeDialogWindow', 'ConfirmationDialogBox', 'PopupWnd', 'HtmlWnd', 'MinorDialogWnd' }
local function popupsOpen(mq)
    local open = {}
    for _, w in ipairs(POPUPS) do
        local ok, v = pcall(function() return mq.TLO.Window(w).Open() end)
        if ok and v == true then open[#open + 1] = w end
    end
    return open
end
-- a popup's text (STML, EverQuest's HTML) as "Label: value" lines. EQEmu servers build #mystats as tables:
-- every row its own line, a cell that ends in ":" goes with the next cell, a row of two cells is "first: second"
function M.stmlLines(text)
    text = tostring(text or ''):gsub('\r', '')
    text = text:gsub('<[bB][rR]%s*/?>', '\n'):gsub('</?[pP][^>]*>', '\n'):gsub('</?[tT][rR][^>]*>', '\n')
        :gsub('</[tT][dDhH]>', '\t'):gsub('<[tT][dDhH][^>]*>', ''):gsub('</?[tT][aA][bB][lL][eE][^>]*>', '\n')
        :gsub('<[^>]->', '')
        :gsub('&nbsp;', ' '):gsub('&amp;', '&'):gsub('&lt;', '<'):gsub('&gt;', '>'):gsub('&quot;', '"')
    local out = {}
    for row in (text .. '\n'):gmatch('([^\n]*)\n') do
        local cells = {}
        for c in (row .. '\t'):gmatch('([^\t]*)\t') do
            c = c:gsub('^%s+', ''):gsub('%s+$', ''):gsub('%s%s+', ' ')
            if c ~= '' then cells[#cells + 1] = c end
        end
        if #cells == 1 then
            out[#out + 1] = cells[1]
        elseif #cells >= 2 then
            local i, any = 1, false
            while i <= #cells do
                local c = cells[i]
                if c:find(':%s*$') and cells[i + 1] and not cells[i + 1]:find(':%s*$') then
                    out[#out + 1] = c:gsub(':%s*$', '') .. ': ' .. cells[i + 1]; i = i + 2; any = true
                else
                    if c:find(':', 1, true) then out[#out + 1] = c; any = true end
                    i = i + 1
                end
            end
            if not any then out[#out + 1] = cells[1] .. ': ' .. table.concat(cells, ' / ', 2) end
        end
    end
    return out
end

-- reading the popup (only when the switch is on: reading a window's text is what crashed toons before, though that
-- was the chat window, far bigger than this popup), then closing it - its OK button, else the window itself
local function readPopup(mq)
    local text = nil
    local ok = pcall(function() text = mq.TLO.Window('LargeDialogWindow').Child('LDW_TextBox').Text() end)
    local lines = nil
    if ok and type(text) == 'string' and text ~= '' then lines = M.stmlLines(text) end
    pcall(function() mq.cmd('/notify LargeDialogWindow LDW_OkButton leftmouseup') end)
    pcall(function()
        mq.delay(300)
        if mq.TLO.Window('LargeDialogWindow').Open() then mq.cmd('/windowstate LargeDialogWindow close') end
    end)
    return lines
end
local function popupSwitch(mq)
    local on = false
    pcall(function()
        local f = loadfile(mq.configDir .. '/EQmanager.lua')
        local t = f and f()
        on = type(t) == 'table' and t.mystatsPopup == true
    end)
    return on
end

-- in a fight? (#mystats changes the target for a few seconds: a healer or tank must not lose its target mid-fight)
function M.inCombat(mq)
    local fight = false
    pcall(function()
        if mq.TLO.Me.Combat() then fight = true end
        if (tonumber(mq.TLO.Me.XTarget()) or 0) > 0 then
            for i = 1, 13 do
                local x = mq.TLO.Me.XTarget(i)
                if x and (tonumber(x.ID()) or 0) > 0 and tostring(x.Type()) == 'NPC' then fight = true end
            end
        end
        local cs = tostring(mq.TLO.Me.CombatState() or '')
        if cs == 'COMBAT' then fight = true end
    end)
    return fight
end

function M.run(mq, opts)
    opts = opts or {}
    local res = { at = os.date('%Y-%m-%d %H:%M:%S'), lines = {}, raw = {}, pet = { lines = {}, raw = {} } }
    if M.inCombat(mq) and not opts.force then
        res.skipped = 'in a fight - #mystats changes the target for a few seconds, so it waits until the fight is over'
        return res
    end
    local prev = 0
    pcall(function() prev = tonumber(mq.TLO.Target.ID()) or 0 end)
    -- 1. this toon (its log file's size first, to read just what #mystats adds to it)
    local lp = opts.useLog ~= false and logPath(mq) or nil
    local before = fileSize(lp)
    res.raw = ask(mq, '/target myself', opts.seconds or 3.5)
    res.lines = M.extract(res.raw)
    res.from = 'chat (as it came in)'
    -- a popup? (recorded always; read only when the switch is on)
    res.popups = popupsOpen(mq)
    for _, w in ipairs(res.popups) do
        if w == 'LargeDialogWindow' and (opts.readPopup or popupSwitch(mq)) then
            local pl = readPopup(mq)
            if pl and #pl > 0 then
                res.popupLines = #pl
                res.popupRaw = pl
                local ex = {}
                for _, l in ipairs(pl) do if M.isStats(l) then ex[#ex + 1] = l end end
                if #ex > 0 then
                    -- the chat's lines first when the popup does not have them (the "Base Race:" line came in chat)
                    local merged, seen = {}, {}
                    local hasBase = false
                    for _, l in ipairs(ex) do if l:find('Base Race:', 1, true) then hasBase = true end end
                    if not hasBase then for _, l in ipairs(res.lines) do merged[#merged + 1] = l; seen[l] = true end end
                    for _, l in ipairs(ex) do if not seen[l] then merged[#merged + 1] = l end end
                    if #merged > #res.lines then res.lines, res.from = merged, 'the #mystats popup window' .. (hasBase and '' or ' (and the chat line)') end
                end
            end
        end
    end
    if #res.lines < 5 and opts.useLog ~= false then
        -- too little came through as chat events: the log file has every line the chat window got
        local grew = lp and before and (fileSize(lp) or 0) > before
        local turnedOn = false
        if not grew then
            -- EverQuest was not logging: log just for this, then put it back
            mq.cmd('/log on')
            turnedOn = true
            mq.delay(700)
            lp = logPath(mq)
            before = fileSize(lp) or 0
            res.raw = ask(mq, nil, opts.seconds or 3.5)
        end
        if lp then
            local fromLog = M.extract(logSince(lp, before))
            res.logFile = lp
            if #fromLog > #res.lines then res.lines, res.from = fromLog, 'EverQuest\'s log file' .. (turnedOn and ' (logging turned on for this, then off)' or '') end
        end
        if turnedOn then mq.cmd('/log off') end
        if #res.lines < 5 then
            local pop = ''
            for _, w in ipairs(res.popups or {}) do if w == 'LargeDialogWindow' then pop = ' A popup window opened (LargeDialogWindow): the rest is probably there - tick "Read the #mystats popup" in Toons and try it on one toon.' end end
            res.note = 'Only ' .. #res.lines .. ' line(s) came through, ' .. (lp and ('and the log (' .. lp .. ') had no more') or 'and no EverQuest log file was found (looked in the Logs folder of your EverQuest folder)') ..
                '.' .. pop .. ' Upload the one dump: its #mystats part shows everything that came back.'
        end
    end
    -- 2. the pet, if there is one
    local pet = 0
    pcall(function() pet = tonumber(mq.TLO.Me.Pet.ID()) or 0 end)
    if pet > 0 and opts.pet ~= false then
        pcall(function() res.pet.name = mq.TLO.Me.Pet.CleanName() end)
        res.pet.raw = ask(mq, '/target id ' .. pet, 3)
        res.pet.lines = M.extract(res.pet.raw)
        for _, w in ipairs(popupsOpen(mq)) do
            if w == 'LargeDialogWindow' and (opts.readPopup or popupSwitch(mq)) then
                local pl = readPopup(mq)
                if pl and #pl > #res.pet.lines then res.pet.lines, res.pet.from = pl, 'the #mystats popup window' end
            end
        end
    end
    -- 3. the target back as it was
    if prev > 0 then mq.cmd('/target id ' .. prev) else mq.cmd('/target clear') end
    return res
end

return M
