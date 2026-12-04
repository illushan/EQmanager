--[[
  Start here - for someone new to EQmanager, and for someone starting over.
    New here         a checklist that ticks itself as you go: folders found, toons
                     scanned, #mystats, DPS and Bot watcher, nothing to fix, a backup
                     of your EQ files, a look picked. Each step has its button.
    Starting over    an advanced character whose setup was lost (a new PC, a wiped
                     folder): everything EQmanager kept, and a button to put each
                     back - E3 inis, hotkeys and UI files, ButtonMaster, start-at-login
                     lines, and your Lua tools from their captures. What is there now
                     is saved first (Backups\Before restore); nothing is deleted.
                     Then the steps to rebuild in game.
    Where things are what each tab is for.
    Words you'll see E3, MacroQuest, ini, burn, AA, clicky, scan... in plain words.
]]

local st = { armed = {}, msg = '', cache = nil, nextLook = 0 }

local function esc(s) return (tostring(s or ''):gsub('%%', '%%%%')) end
local function trim(s) return (tostring(s or ''):gsub('^%s+', ''):gsub('%s+$', '')) end

local BARS = nil
local function bars(core)
    if BARS == nil then
        local f = loadfile(core.scriptDir .. '/lib/bars.lua')
        local ok, m = false, nil
        if f then ok, m = pcall(f) end
        BARS = (ok and type(m) == 'table') and m or false
    end
    return BARS or nil
end

-- a button that wants a second press within 5 seconds
local function armed(core, label, key)
    local on = st.armed[key] and os.time() - st.armed[key] <= 5
    if ImGui.SmallButton(core.withIcon('FA_UNDO', on and ('Press again: ' .. label) or label) .. '##st_' .. key) then
        if on then st.armed[key] = nil; return true end
        st.armed[key] = os.time()
    end
    return false
end

---------------------------------------------------------------------------
-- New here
---------------------------------------------------------------------------
local function scanCount(core)
    local n, new = 0, 0
    for _, f in ipairs(core.listDir(core.dumpDir() .. '/Scans')) do
        if f:match('%.lua$') then
            n = n + 1
            local d = core.loadData(core.dumpDir() .. '/Scans/' .. f)
            if type(d) == 'table' and (tonumber(d.version) or 1) >= 4 then new = new + 1 end
        end
    end
    return n, new
end

local function steps(cfg, core)
    local now = os.time()
    if st.cache and now < st.nextLook then return st.cache end
    st.nextLook = now + 5
    local n, new = scanCount(core)
    local ms = 0
    for _, f in ipairs(core.listDir(core.dumpDir() .. '/Scans/mystats')) do if f:match('%.lua$') then ms = ms + 1 end end
    local tc = core.shared.tsCounts or {}
    local L = {
        { done = core.path('game') ~= nil and core.path('e3inis') ~= nil, title = 'EQmanager has found your folders',
          why = 'It needs your EverQuest folder and your E3 inis folder for most tabs.',
          button = 'Open Locations', fn = function() core.goTab('locations') end },
        { done = new > 0, title = string.format('Your toons are scanned (%d scan%s, %d up to date)', n, n == 1 and '' or 's', new),
          why = 'A scan reads a toon\'s gear, clickies, spells, discs, AAs, skills and stats. Toons, Inventory, Database and the suggestions all come from it.',
          button = 'Scan everyone', fn = function() core.send('/lua run EQmanager/scan'); st.msg = 'Scanning - each toon takes about 5 seconds.' end },
        { done = ms > 0, title = 'You have #mystats for a toon',
          why = 'The server\'s own readout of a toon: armor class, attack, haste and more that MacroQuest does not show.',
          button = 'Open Toons', fn = function() core.shared.toonsView = '#mystats'; core.shared.toonsPick = core.me(); core.goTab('toons') end },
        { done = core.scriptRunning('eqmanager/dbw'), title = 'DPS and Bot watcher is running',
          why = 'It counts damage and watches every bot: what fired, what did not, who died and why. It writes the files to upload for help.',
          button = 'Start it', fn = function() core.runHere('/lua run EQmanager/dbw') end },
        { done = (tc.error or 0) == 0 and core.shared.tsCounts ~= nil, title = 'Nothing to fix in Troubleshoot',
          why = 'Troubleshoot looks at your inis, bots, Lua tools and files and says what is wrong, with a fix button where it can.',
          button = 'Open Troubleshoot', fn = function() core.goTab('troubleshoot') end },
        { done = core.isDir(core.dumpDir() .. '/Backups/EQ files'), title = 'Your EQ files are backed up',
          why = 'Hotkeys, socials, key maps and window layouts live in the EverQuest folder. A backup lets you put them back if they are lost.',
          button = 'Open Game files', fn = function() core.goTab('gamefiles') end },
        { done = cfg.ui and cfg.ui.lookV == 2, title = 'You have picked a look',
          why = 'Colours, icons, spacing and more - Setup > Look & feel.',
          button = 'Open Look & feel', fn = function() core.goTab('look') end },
    }
    st.cache = L
    return L
end

local function drawNew(cfg, core)
    local L = steps(cfg, core)
    local done = 0
    for _, s in ipairs(L) do if s.done then done = done + 1 end end
    local B = bars(core)
    ImGui.TextColored(0.52, 0.86, 0.62, 1, esc(core.withIcon('FA_FLAG', string.format('Getting going: %d of %d done', done, #L))))
    if B then B.bar(done / #L, -1, 14, done == #L and B.GREEN or B.BLUE, string.format('%d of %d', done, #L)) end
    for i, s in ipairs(L) do
        ImGui.PushID('step' .. i)
        if s.done then ImGui.TextColored(0.40, 0.86, 0.52, 1, esc(core.withIcon('FA_CHECK_CIRCLE', s.title)))
        else ImGui.TextColored(0.96, 0.78, 0.35, 1, esc(core.withIcon('FA_CIRCLE_O', s.title))) end
        if ImGui.IsItemHovered() then ImGui.SetTooltip(esc(s.why)) end
        if s.button then
            ImGui.SameLine()
            if ImGui.SmallButton(esc(s.button) .. '##do') then pcall(s.fn); st.nextLook = 0 end
        end
        if not s.done then ImGui.TextDisabled(esc('      ' .. s.why)) end
        ImGui.PopID()
    end
    ImGui.Separator()
    ImGui.TextWrapped('Hover anything for what it does. Long explanations fold into one grey line: hover to read, click to open, or use Details in the banner. Nothing EQmanager does in your inis or hotkeys happens without a backup first.')
end

---------------------------------------------------------------------------
-- Starting over
---------------------------------------------------------------------------
-- copy a kept file back over the live one, saving the live one first
local function putBack(core, from, to, kind)
    if core.fileExists(to) then
        local keep = core.dumpDir() .. '/Backups/Before restore/' .. kind
        core.ensureDir(keep)
        core.copyFile(to, keep .. '/' .. (to:match('([^/\\]+)$') or 'file'))
    end
    local dir = to:match('^(.*)[/\\][^/\\]+$')
    if dir then core.ensureDir(dir) end
    return core.copyFile(from, to)
end

local function sources(core)
    local out = {}
    local bk = core.dumpDir() .. '/Backups'
    local suffix = trim(core.iniSuffix())
    -- E3 inis: toon inis to the bot inis folder, the others to the general one
    local e3 = {}
    for _, f in ipairs(core.listDir(bk .. '/E3 inis')) do
        if f:lower():match('%.ini$') then
            local base = f:match('^(.+)%.[iI][nN][iI]$') or f
            local isToon = suffix ~= '' and base:sub(-#suffix):lower() == suffix:lower()
            local dest = isToon and core.path('e3inis') or core.path('e3general') or core.path('e3inis')
            if dest then e3[#e3 + 1] = { from = bk .. '/E3 inis/' .. f, to = dest .. '/' .. f, name = f } end
        end
    end
    out[#out + 1] = { key = 'e3', title = 'E3 inis', what = 'Each toon\'s E3 ini (abilities, burns, buffs, heals) and the shared E3 inis, as EQmanager last saw them before changing one.', files = e3 }
    local eq = {}
    local game = core.path('game')
    for _, f in ipairs(core.listDir(bk .. '/EQ files')) do
        if game and not f:lower():match('%.exe$') then eq[#eq + 1] = { from = bk .. '/EQ files/' .. f, to = game .. '/' .. f, name = f } end
    end
    out[#out + 1] = { key = 'eq', title = 'Hotkeys, socials and window layouts (EQ files)', what = 'Each toon\'s <Name>_<server>.ini (hotkeys, socials, key maps) and UI_<Name>_<server>.ini (window places), from Files > Game files > Back up.', files = eq }
    local bm = {}
    for _, f in ipairs(core.listDir(bk .. '/ButtonMaster')) do bm[#bm + 1] = { from = bk .. '/ButtonMaster/' .. f, to = core.configDir .. '/' .. f, name = f } end
    out[#out + 1] = { key = 'bm', title = 'ButtonMaster (your hotbars)', what = 'The ButtonMaster file with every bar and button.', files = bm, holder = 'buttonmaster' }
    local su = {}
    for _, f in ipairs(core.listDir(bk .. '/Startup')) do su[#su + 1] = { from = bk .. '/Startup/' .. f, to = core.configDir .. '/' .. f, name = f } end
    out[#out + 1] = { key = 'su', title = 'What starts at login', what = 'The MacroQuest .cfg files with the /lua run lines that start your tools.', files = su }
    -- Lua tools from their captures (captures made with 1.14 or newer know where each file goes)
    for _, d in ipairs(core.listDir(core.dumpDir() .. '/Lua captures')) do
        local man = core.loadData(core.dumpDir() .. '/Lua captures/' .. d .. '/restore list.lua')
        if type(man) == 'table' and type(man.files) == 'table' then
            local files = {}
            for _, f in ipairs(man.files) do
                files[#files + 1] = { from = core.dumpDir() .. '/Lua captures/' .. d .. '/' .. f.kind .. '/' .. f.rel, to = f.path, name = f.rel, kind = f.kind }
            end
            out[#out + 1] = { key = 'cap_' .. d, title = 'Lua tool: ' .. tostring(man.tool or d) .. ' (captured ' .. tostring(man.at) .. ')',
                what = 'Its code and its settings, copied by Tools > Captures.', files = files, holder = tostring(man.tool or d):lower() }
        end
    end
    return out
end

local function drawOver(cfg, core)
    ImGui.TextWrapped('For an advanced character whose setup was lost - a new PC, a wiped folder, a bad update. EQmanager keeps a copy of everything it changes and everything you back up or capture. Each button below puts one kind back; what is there now is saved first in Backups\\Before restore, and nothing is deleted.')
    ImGui.TextColored(0.96, 0.70, 0.36, 1, esc(core.withIcon('FA_EXCLAMATION_TRIANGLE', 'The kept copies are from before EQmanager last changed a file - they can be OLDER than what you have. "Put back what is missing" only fills the gaps; "Put back all" also takes files back to the kept copy.')))
    ImGui.Separator()
    local list = sources(core)
    for i, src in ipairs(list) do
        ImGui.PushID('src' .. i)
        local n = #src.files
        if n > 0 then ImGui.TextColored(0.40, 0.86, 0.52, 1, esc(core.withIcon('FA_ARCHIVE', string.format('%s: %d file%s kept', src.title, n, n == 1 and '' or 's'))))
        else ImGui.TextDisabled(esc(core.withIcon('FA_ARCHIVE', src.title .. ': nothing kept yet'))) end
        if ImGui.IsItemHovered() then ImGui.SetTooltip(esc(src.what)) end
        if n > 0 then
            -- which are missing now, and which kept copies are older than the live file
            local missing, older = 0, 0
            for _, f in ipairs(src.files) do
                f.missing = not core.fileExists(f.to)
                local tk, tl = core.modTime(f.from), core.modTime(f.to)
                f.older = (not f.missing) and tk and tl and tk < tl
                if f.missing then missing = missing + 1 end
                if f.older then older = older + 1 end
            end
            local busy = src.holder and core.scriptRunning(src.holder)
            if busy then
                ImGui.SameLine()
                ImGui.TextColored(0.96, 0.70, 0.36, 1, esc(src.holder .. ' is running - it would write over the restored file when it stops.'))
                ImGui.SameLine()
                if ImGui.SmallButton(esc('Stop ' .. src.holder) .. '##st_stop') then core.runHere('/lua stop ' .. src.holder) end
            else
                if missing > 0 then
                    ImGui.SameLine()
                    if armed(core, string.format('Put back what is missing (%d)', missing), src.key .. '_m') then
                        local ok = 0
                        for _, f in ipairs(src.files) do if f.missing and putBack(core, f.from, f.to, src.title:gsub('[^%w ]', '')) then ok = ok + 1 end end
                        st.msg = string.format('Put back %d missing %s file%s.', ok, src.title, ok == 1 and '' or 's')
                        core.log(st.msg)
                    end
                end
                ImGui.SameLine()
                if armed(core, 'Put back all', src.key) then
                    local ok = 0
                    for _, f in ipairs(src.files) do if putBack(core, f.from, f.to, src.title:gsub('[^%w ]', '')) then ok = ok + 1 end end
                    st.msg = string.format('Put back %d of %d %s file%s (what was there is in Backups\\Before restore).', ok, n, src.title, n == 1 and '' or 's')
                    core.log(st.msg)
                end
                if older > 0 and ImGui.IsItemHovered() then ImGui.SetTooltip(esc(string.format('%d of these kept copies are OLDER than the file you have now: "Put back all" would take them back.', older))) end
                if older > 0 then ImGui.SameLine(); ImGui.TextColored(0.96, 0.70, 0.36, 1, esc(string.format('%d older than yours', older))) end
            end
            if ImGui.CollapsingHeader(esc(string.format('The %d file%s', n, n == 1 and '' or 's')) .. '###st_files') then
                for k, f in ipairs(src.files) do
                    if k > 60 then ImGui.TextDisabled('...'); break end
                    ImGui.TextDisabled(esc(f.name .. '  ->  ' .. core.winPath(f.to) .. ((f.missing and '   (missing now)') or (f.older and '   (kept copy is OLDER)') or '')))
                end
            end
        end
        ImGui.PopID()
    end
    if st.msg ~= '' then ImGui.TextColored(0.52, 0.86, 0.62, 1, esc(st.msg)) end
    ImGui.Separator()
    ImGui.TextColored(0.52, 0.86, 0.62, 1, esc(core.withIcon('FA_LIST_OL', 'Rebuilding, step by step')))
    local how = {
        'Put MacroQuest and E3 back, and copy the EQmanager folder into its lua folder (the zip has it). Run /lua run EQmanager on one toon; Setup finds your folders.',
        'Put back what is kept, above. Your inis, hotkeys, windows and tools come back as they were.',
        'Log in each toon. A toon with no E3 ini gets a fresh one from E3: put yours back above, or build it in the E3 inis tab.',
        'Scan everyone (Toons). Toons shows each toon\'s AAs, spells, discs, skills and stats; its Suggestions say what to do first.',
        'Hotkeys: Play > Database lists every clicky, disc and spell each toon has - make Use bars, hotkeys or ButtonMaster buttons from it.',
        'Start DPS and Bot watcher, fight a little, and look at Troubleshoot: it says what is still wrong.',
        'Back up again (Files > Game files) and capture your tools (Tools > Captures), so the next time is easier.',
    }
    for i, h in ipairs(how) do ImGui.TextWrapped(esc(string.format('%d.  %s', i, h))) end
    ImGui.TextDisabled('If it was the character itself that started over (gear and AAs gone), Toons > Suggestions and the bot watcher\'s upgrades list are the place to start.')
end

---------------------------------------------------------------------------
-- Where things are, and words
---------------------------------------------------------------------------
local TOUR = {
    { 'Home', 'FA_HOME', 'Your group live, suggestions for your crew, and everything EQmanager found. Start here is here too.' },
    { 'Troubleshoot', 'FA_MEDKIT', 'Every problem found - inis, bots, Lua tools, files - with fix buttons and a file for the AI.' },
    { 'Play', 'FA_PLAY_CIRCLE', 'Commands, burns (and editing them), toggles, the Database of everything your toons can use, Use bars.' },
    { 'DPS & bots', 'FA_BAR_CHART', 'DPS and Bot watcher: damage, what each bot fired, deaths - and Fight stats: every fight broken down, with trends and problems to fix.' },
    { 'Toons', 'FA_ID_CARD', 'Each toon: suggestions, stats explained, #mystats, AAs, spells, discs, skills, clickies, buffs, bot watcher.' },
    { 'Inventory', 'FA_SHOPPING_BAG', 'Every toon\'s gear, bags and bank, a search across all of them, giving items, and every toon\'s coin and currency.' },
    { 'Maps', 'FA_MAP', 'EverQuest\'s maps and World Atlas, with everyone on them - click a spot or a place and send yourself, everyone or one toon there (MQ2Nav).' },
    { 'BiS', 'FA_TROPHY', 'lazbisalt\'s best-in-slot lists for every toon at once: who has what, who needs what, missing spells, lockouts.' },
    { 'E3 inis', 'FA_FILE_TEXT_O', 'Read, check and change each toon\'s E3 ini safely (a backup first, every time).' },
    { 'Hotkeys', 'FA_KEYBOARD_O', 'Socials, hotbars and ButtonMaster: see them, copy them between toons, make new ones.' },
    { 'UI', 'FA_DESKTOP', 'Skins, window layouts and EQ settings, explained, with fixes.' },
    { 'Tools', 'FA_WRENCH', 'Your Lua tools: start, stop, their commands as buttons, captures, start at login.' },
    { 'Files', 'FA_FOLDER_OPEN', 'Folders, game files and their backups, the report.' },
    { 'Help', 'FA_QUESTION_CIRCLE', 'How everything works, and checks to do in game.' },
    { 'Setup', 'FA_COG', 'Setup again, Look & feel, which tabs show.' },
}
local WORDS = {
    { 'MacroQuest (MQ)', 'The program that adds commands, windows and scripts to EverQuest. EQmanager runs inside it.' },
    { 'E3 (E3Next)', 'The bot program that plays your other toons: it heals, buffs, nukes and follows from each toon\'s ini.' },
    { 'ini', 'A settings file. Each toon has an E3 ini (Name_server.ini) with lines like "Main=Spell Name/Gem|3".' },
    { 'Lua tool', 'A script for MacroQuest (EQmanager, ButtonMaster, Turbo, AdventureTime...). /lua run <name> starts one.' },
    { 'Burn', 'Using your big cooldowns at once: Quick, Long and Full burns, set in each ini\'s [Burn] section.' },
    { 'AA', 'Alternate Advancement: abilities bought with AA points. Unspent points do nothing.' },
    { 'Disc', 'A discipline: a melee class\'s ability with a cooldown, costing endurance.' },
    { 'Clicky', 'An item you right-click for an effect (a buff, a heal, a burn).' },
    { 'Hotkey / social', 'A button in EverQuest\'s own hotbars that runs lines you set. ButtonMaster is a Lua tool for the same, with more room.' },
    { 'Scan', 'EQmanager reading a toon\'s gear, spells, AAs and stats into a file for its tabs. Nothing in the game changes.' },
    { '#mystats', 'The server\'s own readout of a toon\'s stats, including armor class and attack.' },
    { 'Cap', 'The most a stat counts for. Points over it do nothing.' },
    { 'Heroic stats', 'Extra stats on gear that count past the normal cap, each with a bonus of its own.' },
    { 'Resist', 'Your chance to resist a kind of spell (magic, fire, cold, poison, disease, corruption).' },
    { 'Dump folder', 'Where EQmanager keeps scans, backups, captures and reports (Files > Folders says where).' },
    { 'Bot watcher', 'The part of DPS and Bot watcher on each toon that writes what that toon did.' },
}

local function drawTour(core)
    for _, t in ipairs(TOUR) do
        local c = core.groupColors and core.groupColors[({ Home = 'Home', Troubleshoot = 'Fix', Play = 'Play', ['DPS & bots'] = 'DPS', Toons = 'Toons', Inventory = 'Inventory', BiS = 'BiS', Maps = 'Maps',
            ['E3 inis'] = 'E3', Hotkeys = 'Hotkeys', UI = 'UI', Tools = 'Tools', Files = 'Files', Help = 'Help', Setup = 'Setup' })[t[1]]] or { 0.6, 0.7, 0.9 }
        ImGui.TextColored(c[1], c[2], c[3], 1, esc(core.withIcon(t[2], t[1])))
        ImGui.SameLine(150)
        ImGui.TextWrapped(esc(t[3]))
    end
end

local function drawWords()
    for _, w in ipairs(WORDS) do
        ImGui.TextColored(0.97, 0.83, 0.42, 1, esc(w[1]))
        ImGui.SameLine(150)
        ImGui.TextWrapped(esc(w[2]))
    end
end

local function draw(ctx)
    local cfg, core = ctx.cfg, ctx.core
    if st.msg ~= '' then ImGui.TextColored(0.52, 0.86, 0.62, 1, esc(st.msg)) end
    if ImGui.BeginTabBar('st_views') then
        local views = {
            { 'FA_FLAG', 'New here', function() drawNew(cfg, core) end },
            { 'FA_UNDO', 'Starting over', function() drawOver(cfg, core) end },
            { 'FA_MAP_O', 'Where things are', function() drawTour(core) end },
            { 'FA_BOOK', 'Words you\'ll see', function() drawWords() end },
        }
        for i, v in ipairs(views) do
            if ImGui.BeginTabItem(core.withIcon(v[1], v[2]) .. '##st_v' .. i) then
                local ok, err = pcall(v[3])
                if not ok then ImGui.TextColored(0.96, 0.46, 0.46, 1, esc(tostring(err))) end
                ImGui.EndTabItem()
            end
        end
        ImGui.EndTabBar()
    end
end

return {
    id = 'start',
    label = 'Start here',
    group = 'Home',
    icon = 'FA_FLAG',
    order = 5,
    version = '1.14',
    draw = draw,
}
