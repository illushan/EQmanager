-- lib/uiknowledge.lua : what EverQuest's UI files and settings mean, for EQmanager's UI tabs.
--   eqclient.ini settings: RedGuides' annotated eqclient.ini (EverQuest configuration docs), reworded.
--   Window settings: the UI_<toon>_<server>.ini files players post (window sections with
--   XPosWindowed, Alpha, Fades...). Skins: EverQuest's own help and UI makers' install notes.
--   sure = false marks a guess; the window shows those as "check this".
local U = {}

U.sources = 'RedGuides EverQuest configuration docs, EverQuest help, UI makers\' install notes, players\' UI files.'

---------------------------------------------------------------------------
-- eqclient.ini (one file in the EverQuest folder, shared by every game window)
---------------------------------------------------------------------------
local ONOFF = { '1', '0' }
local TF = { 'TRUE', 'FALSE' }
U.eqclient = {
    Defaults = {
        what = 'General game settings.',
        keys = {
            UISkin = { what = 'Default: each toon uses its own UI skin. Put a skin name here and every toon uses that skin.', ui = true },
            UseNewUIEngine = { what = 'The newer UI engine (1) or the old one (0). Not on every client.', values = ONOFF, sure = false },
            ChatFontSize = { what = 'Size of chat text.', ui = true },
            ShowNamesLevel = { what = 'How much of people\'s names shows over their heads (higher shows more).', ui = true, sure = false },
            StickFigures = { what = 'Draw everyone as stick figures (much less work for slow PCs). Applies to every game window.', values = ONOFF },
            HidePlayers = { what = 'Hide other players.', values = ONOFF },
            HidePets = { what = 'Hide pets.', values = ONOFF },
            HideMercs = { what = 'Hide mercenaries.', values = ONOFF },
            AllLuclinPcModelsOff = { what = 'Use the old (pre-Luclin) models for every race (lighter on the PC).', values = ONOFF },
            Sound = { what = 'All sound on (1) or off (0).', values = ONOFF, tip = 'Boxers often switch sound off on the bot windows.' },
            Music = { what = 'Music volume (0 = off).' },
            SoundVolume = { what = 'Sound effects volume.' },
            EnableSystemCommand = { what = 'Allows the /system command. Off by default, for safety - leave it off.', values = ONOFF },
            ClientCore0 = { what = 'Which processor core the first game window may use (-1 = any). ClientCore1 is the second window, and so on.' },
            TextureQuality = { what = 'Texture detail.' },
            SpellParticleOpacity = { what = 'How solid spell effects look (0.0 to 1.0). Lower = lighter on the PC.' },
            EnvironmentParticleOpacity = { what = 'How solid weather and world effects look (0.0 to 1.0).' },
            ActorParticleOpacity = { what = 'How solid effects on people and mobs look (0.0 to 1.0).' },
            LastCharSel = { what = 'The toon picked last at character select.' },
            DefaultChannel = { what = 'The chat channel your typing goes to by default.' },
            AllowResize = { what = 'Let the game window be resized by dragging.', values = ONOFF },
            Maximized = { what = 'Start the game window maximized.', values = ONOFF },
            AlwaysOnTop = { what = 'Keep the game window above other windows.', values = ONOFF },
            WindowedModeXOffset = { what = 'Fine adjustment of the window\'s position, left/right.' },
            WindowedModeYOffset = { what = 'Fine adjustment of the window\'s position, up/down.' },
            ShowSpellEffects = { what = 'Show spell effects.', values = ONOFF },
            TrackPlayers = { what = 'Show players in the tracking list.', values = ONOFF },
        },
    },
    Options = {
        what = 'Camera, frame rate and view distance.',
        keys = {
            MaxFPS = { what = 'Highest frames per second for the window you are playing in.', tip = 'Around 60 is plenty for most screens.' },
            MaxBGFPS = { what = 'Highest frames per second for game windows in the background.', tip = 'Boxers often set this low (10 to 30) so the bots use less of the PC.' },
            ClipPlane = { what = 'How far you can see. Lower = less to draw, faster.' },
            LODBias = { what = 'How soon far-away things switch to simpler models.' },
            XMouseSensitivity = { what = 'Mouse speed left/right.' },
            YMouseSensitivity = { what = 'Mouse speed up/down.' },
            NameFlashSpeed = { what = 'How fast a name flashes when targeted.' },
            ClickThroughMask = { what = 'Which windows mouse clicks pass through.' },
        },
    },
    VideoMode = {
        what = 'Screen size. Window positions in each toon\'s UI file belong to a screen size, so keep it the same on every toon you copy layouts between.',
        keys = {
            Width = { what = 'Full-screen width in pixels.', ui = true },
            Height = { what = 'Full-screen height in pixels.', ui = true },
            WindowedWidth = { what = 'Width of the game window when windowed.', ui = true },
            WindowedHeight = { what = 'Height of the game window when windowed.', ui = true },
            FullscreenRefreshRate = { what = 'Screen refresh rate for full screen (0 = the default).' },
            FullscreenBitsPerPixel = { what = 'Colour depth for full screen.' },
        },
    },
    TextColors = { what = 'Chat text colours: User_N_Red, _Green, _Blue (0-255) for each kind of chat line. Easiest to change in game: Options > Colors.', keys = {} },
    Keymaps = { what = 'Your key bindings. The numbers are the game\'s own key codes - change keys in game (Options > Keys) rather than here.', keys = {} },
    News = { what = 'Which news you have read.', keys = {} },
}

-- settings that are numbers in the Options section start with "Camera"
U.eqclientPatterns = {
    { pattern = '^Camera%d+%-', what = 'A saved camera view (distance, height, angle, zoom).' },
    { pattern = '^UseLuclin', what = 'Use the newer (Luclin) model for this race and sex (1) or the old one (0).' },
    { pattern = '^LoadArmor', what = 'Use old (Velious) armor textures on old models.' },
    { pattern = '^User_%d+_', what = 'One part (red, green or blue, 0-255) of a chat text colour.' },
    { pattern = '^KEYMAPPING_', what = 'A key binding (the game\'s own key code).' },
}

---------------------------------------------------------------------------
-- UI_<toon>_<server>.ini (one per toon): window settings, one section per window
---------------------------------------------------------------------------
U.windowKeys = {
    Show = { what = 'Whether the window is open (1) or closed (0).', values = ONOFF },
    Locked = { what = 'Whether the window is locked in place (1) or can be moved (0).', values = ONOFF },
    XPosWindowed = { what = 'Left edge of the window, in pixels from the left of the game window (windowed mode).' },
    YPosWindowed = { what = 'Top edge of the window, in pixels from the top (windowed mode).' },
    WidthWindowed = { what = 'Window width in pixels (windowed mode).' },
    HeightWindowed = { what = 'Window height in pixels (windowed mode).' },
    RestoreXPosWindowed = { what = 'Where it goes back to after being minimized or maximized (left edge).', sure = false },
    RestoreYPosWindowed = { what = 'Where it goes back to after being minimized or maximized (top edge).', sure = false },
    RestoreWidthWindowed = { what = 'The width it goes back to after being minimized or maximized.', sure = false },
    RestoreHeightWindowed = { what = 'The height it goes back to after being minimized or maximized.', sure = false },
    MinimizedWindowed = { what = 'Whether the window is minimized to its title bar.', values = ONOFF },
    Alpha = { what = 'How solid the window is while your mouse is over it (0 = see-through, 255 = solid).' },
    FadeToAlpha = { what = 'How solid it fades to when the mouse leaves (0 = vanishes, 255 = stays solid).' },
    Fades = { what = 'Whether the window fades when the mouse leaves it.', values = ONOFF },
    Delay = { what = 'Milliseconds before it starts fading (2000 = 2 seconds).' },
    Duration = { what = 'Milliseconds the fade takes.' },
    BGType = { what = 'The window\'s background style (0 = none).', sure = false },
    ['BGTint.red'] = { what = 'Red part of the window background tint (0-255).' },
    ['BGTint.green'] = { what = 'Green part of the window background tint (0-255).' },
    ['BGTint.blue'] = { what = 'Blue part of the window background tint (0-255).' },
    Escapable = { what = 'Whether Esc closes this window.', values = ONOFF, sure = false },
    ShowKeyMap = { what = 'Hotbars: show the key each button is bound to.', values = ONOFF },
    ShowSpinner = { what = 'Hotbars: show the page arrows.', values = ONOFF },
    INIVersion = { what = 'The game\'s own version number for this window\'s settings - leave it alone.' },
    FirstTimeAlert = { what = 'Whether the game already showed this window\'s first-time help.', sure = false },
    UISkin = { what = 'The UI skin this toon uses (a folder in uifiles). Put Default here to fix a toon whose skin will not load.' },
}

U.windows = {
    BuffWindow = 'Your long buffs', ShortDurationBuffWindow = 'Your short buffs and songs', TargetWindow = 'Your target',
    PlayerWindow = 'Your health, mana and endurance', GroupWindow = 'Your group', CastSpellWnd = 'Your spell gems',
    SpellBookWnd = 'The spellbook', HotButtonWnd = 'The main hotbar', InventoryWindow = 'Your inventory',
    ActionsWindow = 'Actions (abilities, socials, combat)', CombatAbilityWnd = 'Combat abilities', BandolierWnd = 'Bandolier',
    MapViewWnd = 'The map', CompassWnd = 'The compass', ExtendedTargetWnd = 'Extended targets (XTarget)',
    PetInfoWindow = 'Your pet', RaidWindow = 'The raid window', TrackingWnd = 'Tracking', AAWindow = 'Alternate abilities',
    OptionsWindow = 'Options', SelectorWindow = 'The window selector bar', HelpWindow = 'Help', ZonePathWnd = 'Zone path (Find)',
    PvPStatsWnd = 'PvP stats', MerchantWnd = 'Merchants', LootWnd = 'Looting', BankWnd = 'The bank', TradeWnd = 'Trading',
    GiveWnd = 'Giving to NPCs', ChatWindow = 'A chat window', MainChat = 'The main chat window', MusicPlayerWnd = 'The music player',
    TaskWnd = 'Tasks', TaskSelectWnd = 'Picking a task', FindLocationWnd = 'Find', InspectWnd = 'Inspecting someone',
    BazaarWnd = 'The bazaar', AdvancedLootWnd = 'Advanced loot', MainWindow = 'The main window',
}

-- "HotButtonWnd3" -> "The main hotbar (number 3)"
function U.windowLabel(section)
    local base, num = tostring(section):match('^(.-)(%d*)$')
    local what = U.windows[base]
    if what and num ~= '' then return what .. ' (number ' .. num .. ')' end
    if what then return what end
    if tostring(section):match('^HotButtonWnd%d+$') then return 'An extra hotbar' end
    return nil
end

function U.isWindowSection(doc, I, sec)
    for _, i in ipairs(I.entries(doc, sec)) do
        local k = doc.lines[i].key
        if k == 'XPosWindowed' or k == 'Show' or k == 'Alpha' then return true end
    end
    return false
end

---------------------------------------------------------------------------
-- Skins (folders in <EverQuest>\uifiles)
---------------------------------------------------------------------------
U.skinFiles = {
    ['equi.xml'] = 'The list of every file the skin loads. Only needed in your skin if you add new windows.',
    ['sidl.xml'] = 'The definitions every UI file is built on - never change it.',
    ['equi_animations.xml'] = 'The pictures (textures and animations) the windows use.',
    ['equi_templates.xml'] = 'Shared window styles (borders, title bars) other files use.',
}

-- EQUI_TargetWindow.xml -> "Your target"
function U.skinFileLabel(name)
    local low = tostring(name):lower()
    if U.skinFiles[low] then return U.skinFiles[low] end
    local base = tostring(name):match('^[Ee][Qq][Uu][Ii]_(.-)%.[xX][mM][lL]$')
    if base then
        local w = U.windows[base] or U.windows[base:gsub('Wnd$', 'Window')] or U.windows[base:gsub('Window$', 'Wnd')]
        if w then return w end
        local words = base:gsub('Wnd$', ''):gsub('Window$', ''):gsub('(%l)(%u)', '%1 %2')
        return 'The ' .. words .. ' window'
    end
    if low:match('^mqui_') then return 'A MacroQuest window - these belong in the default folder.' end
    if low:match('%.tga$') or low:match('%.dds$') then return 'A picture used by the windows.' end
    return nil
end

U.tips = {
    { title = 'What a skin is', text = 'A skin is a folder in EverQuest\\uifiles. It only needs the files it changes: anything missing comes from the default folder.' },
    { title = 'Never change the default folder', text = 'Patches put the default files back. Make your own skin folder and change the copies there.' },
    { title = 'Loading a skin', text = '/loadskin <name> 1 loads a skin (Options > General > Load UI Skin does the same). /loadskin default 1 puts the default back if a skin breaks.' },
    { title = 'A skin that will not load', text = 'Usually a broken XML file. "Check it" finds files that do not close their tags. If a toon cannot even log in, set its UISkin line to Default in Layouts.' },
    { title = 'MacroQuest windows', text = 'MacroQuest\'s own window files (MQUI_...) go in the default folder; MacroQuest adds them to every skin.' },
    { title = 'Window layouts and screen size', text = 'Window positions belong to a screen size. A layout copied to a toon that plays at a different size puts windows in odd places.' },
    { title = 'Edit layouts while logged out', text = 'EverQuest writes a toon\'s UI file when it camps. Change or copy layouts for toons that are logged out, then log them in.' },
    { title = 'eqclient.ini', text = 'One file for every game window. Each window reads it when it starts and writes it when it closes - so a change shows in game windows started afterwards.' },
}

return U
