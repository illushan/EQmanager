-- lib/toolprofiles.lua : what EQmanager knows about popular Lua tools, taken from each tool's own
-- help text and code: AdventureTime 1.24, Turbo 3.9.88, ButtonMaster 2.3, EZInventory, Lazcraft, LRA.
--
-- Each profile:
--   names     the folder or file names the tool goes by in lua\ (lowercase)
--   runs      'driver' = start it on one toon (it starts itself on the others, or only needs one)
--             'every'  = every toon that uses it runs its own copy
--   groups    its commands: { cmd, what, ask = 'word to type' } - <...> in cmd is filled from the box
--             when = 'running' / 'stopped' shows a group only then
--   files     its settings files (<tool> its folder, <config>, <lua>, <macros>)
--   quick     the commands for its pop-out panel
local P = {}

P.sources = 'Each tool\'s own help text and code: AdventureTime 1.24, Turbo 3.9.88, ButtonMaster 2.3, EZInventory, Lazcraft, LRA.'

P.tools = {
    {
        key = 'adventuretime', names = { 'adventuretime' }, title = 'AdventureTime', icon = 'FA_COMPASS',
        separate = 'Over 1 MB of code its author keeps updating (its folder holds 7 dated backups), and it runs its own workers on every toon. A copy inside EQmanager would stop getting those updates - EQmanager runs it, explains it and gives you its commands instead.',
        what = 'Group helper: rezzing, the DI staff, a burn check, invis and group-potion combos, Call of the Hero ' ..
               'gathers, pacify queues, raid tools, and sharing out consumables (Draught potions, Orb of Shadows, Emerald).',
        runs = 'driver',
        runsText = 'Start it on your driver (usually the tank). It starts itself on the rest of the group, with no window there.',
        start = '/lua run adventuretime',
        tips = {
            'The board colours: green = at target, red = short, grey = has some but will not use them.',
            'Sections of its small window can be popped out: /atpop <name> (rez, di, raid, running, burns...). /atui reset puts them back.',
            'RGMercs groups use /lua run adventuretime/rg instead.',
            'It pauses E3 on a toon while trading, and hands control back after (/atresume does it by hand).',
            'Its burn check reads each toon\'s E3 ini [Burn] lines; it never writes E3 inis (checked in its whole code, 2026-12-02).',
        },
        groups = {
            { title = 'Windows', items = {
                { '/at', 'Show or hide the window' },
                { '/atui', 'Open the small window' },
                { '/atuie', 'Open the full window' },
                { '/atui reset', 'Put every popped-out section back' },
                { '/atcommand', 'List its commands in chat' },
            } },
            { title = 'Group actions', items = {
                { '/atcoth', 'Gather the group to where you stand (Call of the Hero)' },
                { '/atcoth off', 'Stop the gather' },
                { '/atwipe', 'Hold all rezzes until the group zones' },
                { '/atwipe off', 'Release the hold' },
                { '/atresume', 'Give bot control back to the whole group after a hold' },
                { '/atinvis', 'Fire the invis combo' },
                { '/atshimmer', 'Group Shimmering Reflection' },
                { '/atfleeting', 'Group Fleeting Fortitude' },
                { '/atinferno', 'Group Inferno Ward' },
                { '/atreclaim', 'Reclaim currency from the group' },
                { '/atburncheck <burn>', 'After /e3burns on a burn hotkey: show what has not fired yet', ask = 'burn name' },
                { '/atburncheck off', 'Clear the burn check' },
            } },
            { title = 'Pacify and rez', items = {
                { '/atpacify', 'Add your target to the placate queue' },
                { '/atpacify <name>', 'Add a mob by name to the placate queue', ask = 'mob name' },
                { '/atpac', 'Re-announce your pacify ceiling after memming a new rank' },
                { '/atrange', 'Set the pacify range' },
                { '/atrezclear', 'Let retired corpses be rezzed again before 20 minutes' },
            } },
            { title = 'Gear and ports', items = {
                { '/atregear', 'Put weapons back on after a placate strip' },
                { '/atportlist', 'List the ports you can cast' },
                { '/atburnpoll', 'Read your burn ini again and report' },
            } },
        },
        files = {
            { path = '<config>/adventuretime_settings.txt', what = 'Its settings (the driver writes them)' },
            { path = '<tool>/Settings/adventuretime_settings.txt', what = 'Its settings (newer place)' },
            { path = '<config>/adventuretime_rezorder.txt', what = 'Who gets rezzed first' },
            { path = '<config>/adventuretime_rezpriority.txt', what = 'Rez priority' },
            { path = '<config>/adventuretime_combos.txt', what = 'Its invis and potion combos' },
            { path = '<tool>/AdventureTime_targets.ini', what = 'How many of each item every toon should carry' },
            { path = '<tool>/AdventureTime_icons.ini', what = 'Its icons' },
        },
        quick = { '/at', '/atcoth', '/atwipe', '/atwipe off', '/atinvis', '/atresume' },
    },
    {
        key = 'turbo', names = { 'turbo', 'turboloot' }, title = 'Turbo (TurboLoot)', icon = 'FA_DIAMOND',
        separate = 'A suite of its own (about 13 MB with TurboLoot, TurboWares and its helpers) that writes its own lines into your E3 inis and is updated often. Folded in, it would be frozen at today\'s version.',
        what = 'Group looting: picks who loots, loots corpses through E3 events and TurboLoot, keeps loot rules ' ..
               '(turboloot.ini), and has merchant (TurboWares), gains and review windows.',
        runs = 'driver',
        runsText = 'Run its window on your driver. Its setup writes loot hooks into every toon\'s E3 ini.',
        start = '/lua run Turbo',
        tips = {
            'MacroQuest will not start a script that is already running, so the "/lua run Turbo ..." words only work while Turbo\'s window is closed. With it open, use its window or the /turbo... commands.',
            '"/lua run Turbo setup" adds Turbo\'s lines to the E3 inis and reloads E3 about 8 seconds later. EQmanager never changes those lines.',
        },
        groups = {
            { title = 'Looting (while its window is closed)', when = 'stopped', items = {
                { '/lua run Turbo on', 'Turn group looting on (picks a looter if needed)' },
                { '/lua run Turbo off', 'Turn looting off (looter: nobody)' },
                { '/lua run Turbo cycle', 'The next group member becomes the looter' },
                { '/lua run Turbo toggle', 'On/off, keeping the same looter - good for a hotkey' },
                { '/lua run Turbo <name>', 'Make one toon the looter', ask = 'toon' },
                { '/lua run Turbo all', 'Everyone loots (on/off)' },
                { '/lua run Turbo combatloot', 'Loot during combat (on/off)' },
                { '/lua run Turbo loot', 'Loot the corpses nearby now' },
            } },
            { title = 'Setup and checks (while its window is closed)', when = 'stopped', items = {
                { '/lua run Turbo setup', 'Write the loot hooks into the E3 inis and reload E3 (the whole group)' },
                { '/lua run Turbo setup driver', 'The same, for this toon only' },
                { '/lua run Turbo setup noreload', 'Write the hooks without reloading E3' },
                { '/lua run Turbo backup all', 'Backup copies of Turbo\'s and E3\'s inis' },
                { '/lua run Turbo doctor', 'Check the install' },
                { '/lua run Turbo doctor loot', 'Why a kill did not start looting' },
                { '/lua run Turbo mini', 'Open the window small' },
            } },
            { title = 'Its windows (while it is running)', when = 'running', items = {
                { '/turbomain', 'Show or hide the main window' },
                { '/turbosettings', 'Show or hide the loot settings (turboloot.ini)' },
                { '/turborulepacks', 'Show or hide the rule packs' },
                { '/turbogainswin', 'Show or hide the gains window' },
                { '/turboreview', 'Show or hide the review window' },
                { '/turbowares', 'Show or hide TurboWares at merchants' },
                { '/turbosetup', 'Open its Setup tab' },
            } },
            { title = 'Tracking (while it is running)', when = 'running', items = {
                { '/turbogains help', 'What the gains tracker can show' },
                { '/turbomoney report', 'Money made, reported' },
                { '/turbostats status', 'Loot stats' },
                { '/txp status', 'Experience tracker' },
            } },
            { title = 'Checks (while it is running)', when = 'running', items = {
                { '/turbosnapshot', 'Print the active turboloot.ini settings, explained' },
                { '/tlootwhy', 'Why a kill did not start looting' },
                { '/turbodoctor', 'Check the install' },
                { '/turboe3setup', 'Repair the E3 corpse hooks without restarting' },
            } },
        },
        files = {
            { path = '<config>/turbo_settings.lua', what = 'Turbo\'s settings (each toon also has turbo_settings_<Name>.lua)' },
            { path = '<config>/turbo_profiles.lua', what = 'Its saved profiles' },
            { path = '<config>/Turbo_hunting.ini', what = 'Hunting settings' },
            { path = '<config>/TurboLoot_skip_queue.ini', what = 'Corpses it skipped' },
            { path = '<config>/turboloot.ini', what = 'Loot rules' },
            { path = '<macros>/turboloot.ini', what = 'Loot rules' },
            { path = '<config>/Turbo.ini', what = 'Turbo\'s own settings' },
        },
        -- the E3 ini lines its setup writes (Turbo 3.9.88, SETUP_ENTRIES)
        iniLines = {
            { section = 'EventRegMatches', keyPattern = '^Tloot', why = 'Turbo\'s loot hook (the chat text that starts looting)' },
            { section = 'Events', keyPattern = '^Tloot', why = 'Turbo\'s loot hook (what runs when that text shows)' },
            { section = 'E3BotsPublishData (key/value)', keyPattern = '^GrpMainLooterName$', why = 'Turbo shares who the looter is' },
            { section = 'Startup Commands', keyPattern = '^Turbo_', why = 'Turbo\'s start-up switches' },
            { section = 'Startup Commands', match = 'turbo/startup_tool', why = 'A Turbo start-up tool' },
        },
        e3vars = {
            GrpLootMode = 'single, all or multi', GrpMainLooter = 'who loots (NOBODY = no one)', Turbo = 'looting on or off',
            CombatLoot = 'loot during combat', GrpLootAll = 'everyone loots', LootRadius = 'how far looters reach',
        },
        quick = { '/lua run Turbo on', '/lua run Turbo off', '/lua run Turbo cycle', '/turbomain' },
    },
    {
        key = 'buttonmaster', names = { 'buttonmaster' }, title = 'ButtonMaster', icon = 'FA_TH_LARGE',
        separate = 'Your hotbars live in its file and its author updates it. EQmanager already reads it and adds buttons to it, and its own Use bars (Play > Database) cover EQmanager\'s side.',
        what = 'Hotbars of your own buttons in their own windows, shared between toons from one settings file.',
        runs = 'every',
        runsText = 'Each toon that should show bars runs its own copy.',
        start = '/lua run buttonmaster',
        tips = {
            'If it says it needs an upgrade, run /lua run buttonmaster upgrade on one toon only, then start it again.',
            'Changes made in one copy are sent to the copies running on your other toons.',
            'Hotkeys > ButtonMaster in EQmanager reads and changes its sets and buttons.',
        },
        groups = {
            { title = 'Bars', items = {
                { '/btn', 'Show or hide hotbar 1' },
                { '/btn <number>', 'Show or hide another hotbar', ask = 'bar number' },
                { '/btnexec "<set>" <number>', 'Press a button of a set (for a hotkey)', ask = 'set and number' },
                { '/btncopy <server> <toon>', 'Copy another toon\'s bars to this toon', ask = 'server and toon' },
            } },
            { title = 'Once', when = 'stopped', items = {
                { '/lua run buttonmaster upgrade', 'Upgrade its settings when it asks (on one toon only)' },
            } },
        },
        files = { { path = '<config>/ButtonMaster.lua', what = 'Every set, button and toon\'s bars' } },
        quick = { '/btn', '/btn 2' },
    },
    {
        key = 'ezinventory', names = { 'ezinventory' }, title = 'EZInventory', icon = 'FA_SHOPPING_BAG',
        buildIn = 'Being built into the Inventory tab: its layout is there already; its capture (taken on the next EQmanager start) brings the rest.',
        what = 'Every toon\'s inventory in one window: equipped, bags and bank, search across the crew, item ' ..
               'suggestions, which toon an item should go to, banking and collectibles.',
        runs = 'driver',
        runsText = 'Start it on the toon you are playing. It starts itself on your other toons (E3, DanNet or EQBC).',
        start = '/lua run ezinventory',
        tips = {
            'EQmanager\'s own Inventory tab shows every toon\'s worn gear, bags and bank with icons and a search across the crew, from its scan - EZInventory is not needed for that.',
            'What each command does is read from its name (its own help lists them: /ezinventory_help).',
        },
        groups = {
            { title = 'Window and help', items = {
                { '/ezinventory_ui', 'Show or hide its window' },
                { '/ezinventory_help', 'List its commands in chat' },
            } },
            { title = 'Assignments and banking', items = {
                { '/ezinvassign show', 'Show which toon each item is assigned to' },
                { '/ezinvassign execute', 'Hand items to the toons they are assigned to' },
                { '/ezinvbank', 'Bank items' },
            } },
        },
        files = { { path = '<config>/EZInventory', what = 'Its settings, one file per server and toon' } },
        quick = { '/ezinventory_ui', '/ezinvassign show' },
    },
    {
        key = 'lazcraft', names = { 'lazcraft' }, title = 'Lazcraft', icon = 'FA_GAVEL',
        separate = 'About 19,000 lines that start helpers on other toons to buy and hand over; it stays its own script, and EQmanager controls it from here.',
        what = 'Tradeskills: recipes, buying ingredients, making, leveling a skill, selling, and asking the group for supplies.',
        runs = 'driver',
        runsText = 'Start it on your crafter. Other toons are started for a moment when they need to buy or hand over things.',
        start = '/lua run Lazcraft',
        tips = { 'Recipes and vendor fixes live in tradeskills.ini in its folder.' },
        groups = {
            { title = 'Window', items = {
                { '/tsui show', 'Show the window' },
                { '/tsui hide', 'Hide the window' },
                { '/tsui toggle', 'Show or hide the window' },
                { '/tsui stop', 'Stop what it is doing' },
            } },
            { title = 'Supplies', items = {
                { '/tsreq stack <item>', 'Ask the group for a stack of an item', ask = 'item' },
                { '/tsreq all <item>', 'Ask the group for all of an item', ask = 'item' },
            } },
        },
        files = {
            { path = '<tool>/tradeskills.ini', what = 'Recipes, vendors and its settings' },
            { path = '<config>/tradeskills.ini', what = 'Recipes, vendors and its settings' },
            { path = '<tool>/merchants.ini', what = 'Which merchant sells what' },
        },
        quick = { '/tsui toggle', '/tsui stop' },
    },
    {
        key = 'turbogear', names = { 'turbogear', 'turbogear_bg' }, title = 'TurboGear', icon = 'FA_SHIELD',
        what = 'Live gear for every toon, shared between your boxes, with BiS upgrades and who needs an item when it is linked in chat.',
        runs = 'every',
        runsText = 'Each box runs its background helper (turbogear_bg), which shares that box\'s gear; the window (/lua run turbogear) starts the helper too.',
        start = '/lua run turbogear', startEvery = '/lua run turbogear_bg',
        separate = 'It already shares every toon\'s gear live, with one background helper per box owning that traffic and its own SQLite store. A second copy inside EQmanager would fight it for that, and it is about 13 MB of code updated often. EQmanager can read what it knows later instead.',
        tips = {
            'From its own README: one owner per box (turbogear_bg); every window is only a viewer, so a crashed helper is restarted rather than replaced.',
            'Its first run installs lsqlite3 for its store (that is also what the BiS epic step list needs).',
        },
        groups = {
            { title = 'Its window', items = {
                { '/tgear show', 'Show the window' },
                { '/tgear hide', 'Hide the window' },
                { '/tgear status', 'Its status in chat' },
                { '/tgear sync', 'Ask every box for its gear again' },
                { '/tgear perfdiag', 'A performance check' },
                { '/tgear stop', 'Stop it' },
            } },
        },
        files = {
            { path = '<config>/TurboGear_shared.lua', what = 'Gear shared between your boxes' },
            { path = '<config>/TurboGear_cache.lua', what = 'Its cache' },
        },
        quick = { '/tgear show', '/tgear sync', '/tgear status' },
    },
    {
        key = 'turbowares', names = { 'turbowares' }, title = 'TurboWares', icon = 'FA_SHOPPING_CART',
        what = 'Turbo\'s merchant helper on its own: selling and watch lists at a merchant, without Turbo\'s main window.',
        runs = 'every',
        runsText = 'For toons that do not run Turbo\'s window. While Turbo\'s window runs it draws nothing (Turbo has it built in).',
        start = '/lua run turbowares',
        separate = 'Part of Turbo: it uses Turbo\'s own files, so it belongs with Turbo.',
        groups = {
            { title = 'At a merchant', items = {
                { '/turbowares', 'Turn showing it at merchants on or off' },
                { '/turbowares status', 'Its status in chat' },
                { '/turbowares help', 'Its commands' },
                { '/turbowares stop', 'Stop it' },
            } },
        },
        files = {},
        quick = { '/turbowares', '/turbowares status' },
    },
    {
        key = 'lra', names = { 'lra' }, title = 'LRA (raid assignments)', icon = 'FA_FLAG',
        buildIn = 'Small (about 1,500 lines) with one window and raid chat - a good one to build in later.',
        what = 'Kill orders and raid assignments: write named pages, send one, and it shows as a banner on every raider ' ..
               'running LRA. Mark buttons for the kill order.',
        runs = 'every',
        runsText = 'Every raider who should see the pages runs it. Only the raid leader (master) sends.',
        start = '/lua run LRA',
        tips = {
            'Pages travel over raid chat (group chat outside a raid), so everyone who should see them needs LRA running.',
            'If a page does not show for someone, /lra debug on prints the raw chat lines to see why.',
        },
        groups = {
            { title = 'Windows', items = {
                { '/lra panel show', 'Show the control window' },
                { '/lra panel hide', 'Hide the control window' },
                { '/lra show', 'Show the banner' },
                { '/lra hide', 'Hide the banner' },
            } },
            { title = 'Sending', items = {
                { '/lra send <page>', 'Send a saved page to every raider', ask = 'page name' },
                { '/lra master on', 'This toon is the raid leader (can send)' },
                { '/lra master off', 'This toon only receives' },
                { '/lra announce on', 'Turn sending on' },
                { '/lra announce off', 'Turn sending off' },
            } },
            { title = 'Checks', items = {
                { '/lra debug on', 'Print every raw chat line' },
                { '/lra debug off', 'Stop printing them' },
                { '/lra exit', 'Stop LRA' },
            } },
        },
        files = {
            { path = '<config>/LRA_pages.lua', what = 'Your saved pages' },
            { path = '<config>/LRA_settings.lua', what = 'Its settings and window places' },
        },
        pagesFile = '<config>/LRA_pages.lua',
        quick = { '/lra panel show', '/lra show', '/lra hide' },
    },
}

-- the profile for a tool name (folder or file name), or nil
function P.find(name)
    local n = tostring(name or ''):lower():gsub('%.lua$', '')
    for _, t in ipairs(P.tools) do
        for _, k in ipairs(t.names) do
            if k == n then return t end
        end
    end
    return nil
end

-- <tool> <config> <lua> <macros> filled in
local function lit(x) return (tostring(x or ''):gsub('%%', '%%%%')) end
function P.expand(core, path, toolPath)
    local mqRoot = (tostring(core.luaDir or ''):gsub('[/\\][Ll][Uu][Aa]$', ''))
    local macros = (type(core.path) == 'function' and core.path('macros')) or (mqRoot .. '/Macros')
    local out = tostring(path)
    out = out:gsub('<config>', lit(core.configDir))
    out = out:gsub('<lua>', lit(core.luaDir))
    out = out:gsub('<macros>', lit(macros))
    if toolPath then out = out:gsub('<tool>', lit(toolPath)) end
    return out
end

-- A command with a part to type: "/btnexec "<set>" <number>" -> "/btnexec", plus the typed words
function P.fill(cmd, typed)
    local prefix = tostring(cmd):match('^(.-)%s*"?<') or tostring(cmd)
    typed = tostring(typed or ''):gsub('^%s+', ''):gsub('%s+$', '')
    if typed == '' then return nil end
    return prefix .. ' ' .. typed
end

-- what to type for a command: "<set>" <number>
function P.shape(cmd)
    return tostring(cmd):match('%s("?<.*)$') or ''
end

-- every E3 ini line any profiled tool owns
function P.iniLines()
    local out = {}
    for _, t in ipairs(P.tools) do
        for _, r in ipairs(t.iniLines or {}) do
            out[#out + 1] = { section = r.section, keyPattern = r.keyPattern, match = r.match, why = r.why, tool = t.title }
        end
    end
    return out
end

-- does an E3 ini line belong to a profiled tool? returns the reason or nil
function P.owner(section, key, value)
    local sec = tostring(section or ''):lower()
    local k = tostring(key or '')
    local text = (k .. '=' .. tostring(value or '')):lower()
    for _, r in ipairs(P.iniLines()) do
        if (not r.section) or r.section:lower() == sec then
            if r.keyPattern and k:match(r.keyPattern) then return r.why end
            if r.match and text:find(r.match:lower(), 1, true) then return r.why end
        end
    end
    return nil
end

return P
