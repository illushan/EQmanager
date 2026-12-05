# EQmanager

One window that runs your whole EverQuest crew, for MacroQuest with E3Next.
Version 1.51 (2026-12-04).

## Install

1. Find your MacroQuest folder (the one with `MacroQuest.exe` in it).
2. If a `lua\EQmanager` folder is already there, stop it in game
   (`/lua stop EQmanager`), move out anything you want to keep (for example
   a `Dumps` folder), then delete the old folder, so no old files mix in.
3. Copy this `EQmanager` folder into the `lua` folder, so you have
   `<MacroQuest>\lua\EQmanager\init.lua`.
4. In game, on the toon you drive from: `/lua run EQmanager`

`/eqmanager` shows or hides the window (hidden is not stopped).
`/eqmanager quit` (or `/lua stop EQmanager`) stops it. Your settings, the
dump folder and the backups live outside the EQmanager folder, so an update
keeps them.

## The window

Across the top: EQmanager, its version, the toon, the network and whether E3
answers. **Details** folds long explanations into one grey line (hover to read
one, click to open it) or shows them all. Every tab has an icon, and the text
is one step bigger than before (Setup > Text size changes it).

At the top, **Send to** picks who commands go to:
- **Whole crew** - every toon, you too.
- **My group** - whoever is in your in-game group right now, you too.
  Swap a toon in or out and it follows by itself.
- **One toon** - just that toon (on yourself it just runs).

Commands reach the other toons through E3, DanNet or EQBC. **Auto** (the
default, in Setup) uses E3 when it answers, then DanNet, then EQBC:

|        | Whole crew   | My group     | One toon            |
|---|---|---|---|
| E3     | `/e3bcaa`    | `/e3bcga`    | `/e3bct <name>`     |
| DanNet | `/dgae`      | `/dgga`      | `/dex <name>`       |
| EQBC   | `/bcaa //`   | `/bcga //`   | `/bct <name> //`    |

**Mini** (next to Send to), or `/eqmanager mini`, shrinks the window to one
small button you can drag anywhere; click it to open the window again.

Below it, one row of tabs. Some open a second row inside:

| Tab | What is in it |
|---|---|
| Home | Everything EQmanager found, at a glance |
| Play | Commands, Burns, Toggles, Database |
| E3 inis | The E3 ini editor, with explanations, suggestions and checks |
| Hotkeys | Socials (EverQuest hotkeys), Hotbars, ButtonMaster |
| UI | Skins, Layouts, EQ settings (eqclient.ini), Game files |
| Tools | Lua tools, Plugins, Macros |
| Files | Locations, Folders, Report |
| Help | Every command, variable, hotkey tip and E3 ini setting, explained |
| Setup | Setup, Modules (tabs, colour, text size, activity) |

**Pop out**: command groups, Burns, Toggles, a page of socials and Help's
command groups each have a **Pop out** button. That part opens in its own
little window you can move anywhere; it stays when the main window is
hidden, and comes back at the next start. Close it with its X (or
**Put back**) to return it.

## DPS & bots

DPS and Bot watcher is part of EQmanager now (its files are in
`lua\EQmanager\dbw`): the DPS window, the bot watcher on every toon of the
group, and every toon's dump, all in one running file to upload:
`<dump folder>\DPS and Bot watcher\Dumps\Progressive dumps\Progressive file.txt`.
- EQmanager starts it a few seconds after it starts (untick **Start it with
  EQmanager** to stop that). It runs as its own script (`/lua run EQmanager/dbw`),
  so a problem in one never freezes the other.
- **Start it**, **Stop here**, **Stop on all toons** (press twice), **Dump
  now**, **Show or hide the DPS window**, **Bot watcher window**, **Put the
  window back on screen**, **All its commands** - the same as `/dbw`,
  `/dbw stop`, `/dbw stopall`, `/dbw dump`, `/e3watch gui`, `/dbw reset`, `/dbw help`.
- Its files: the Progressive file (Show, Copy the path), the bot watcher
  report and the fight details.
- The first start copies the old `lua\dpsbotwatcher\Dumps` over, so nothing
  is lost. Stop the old copy first (the tab offers it if it is running); after
  checking the Progressive file has your earlier sessions, `lua\dpsbotwatcher`
  can be deleted. Its settings (`config\dpsbotwatcher.lua`) carry on.
- The full guide: `lua\EQmanager\dbw\README - DPS and Bot watcher.txt`.

## Inventory

Every toon's worn gear, bags, bank and shared bank, with the game's own item
icons, laid out like EZInventory, from EQmanager's scan (no extra Lua on the
other toons):
- **Scan this toon** / **Scan "Send to"** fills it (the same scan the
  Database uses; each toon shows its scan time).
- A row of toon buttons; each toon has **Worn** (the slots in rows), **Bags**
  and **Bank** (each bag as a grid, with stack counts), and **Everything** (a
  list), plus coin and free slots.
- Hover an item for its details (NO DROP, LORE, AC, HP, mana, stack); click it
  to find it on every toon.
- **Find an item on every toon** searches the whole crew at once: how many,
  on whom, and where.
- Items on the toon you are playing can be **Inspect**ed.

## Home

- **Your folders**: each folder EQmanager works with, found or missing.
- **Your toons**: every toon it knows (from Setup, the E3 inis, the scans and
  the EQ logs), with an E3 ini, a scan, an EQ log (size and when it was last
  written), UI settings, and whether it is in your group now.
- **At a glance**: how many Lua tools (and how many running), plugins,
  macros, E3 inis and Database entries there are.

## Play

**Commands** - your E3 hotkey commands as buttons (moving, fighting, buffs
and pets, utility), plus a box for any command. A clicked command runs on
this toon, like a hotkey; E3 passes it on. Commands ending in `...` go into
the box first so you can change them. **Run here** (or Enter) runs the box
on this toon; **Send to ...** sends it out. Add your own under My buttons.
The list itself is `lib\e3commands.lua`.

**Burns** - Quick, Long and Full burn (`/quickburns`, `/longburns`,
`/fullburns`), "stop the burn after N seconds" (`timeout=N`), and which
burns are on cooldown (`/e3burnreport`).

**Toggles** - pause or resume E3 (`/e3p`) and reload the inis (`/e3reload`)
on "Send to", and your E3 switches (`/e3varset`) with On and Off. A switch
never set counts as off; after an E3 reload, set it again (or relog).

**Database** - everything the crew can use. **Scan what ... owns** makes
each toon look through its worn gear, bags, discs and memorized spells
(bank items are left out); the list fills in by itself. **Use** fires an
entry on its owners, or on the one toon picked. AAs go in by hand (the name
as your AA window shows it). Remove / Hide never touch an ini.

## E3 inis

An editor for every toon's E3 ini and E3's general files, made to go with
E3's own `/e3config` (a button opens that too).
- **Sections** down the left with how many lines each has; the chosen
  section's lines on the right, each with a tick (on, or switched off with
  `;` - nothing is ever deleted), its name and its value.
- **Every section and setting is explained** (from the E3Next wiki), with its
  default; settings with fixed choices (On/Off, behind/front...) get buttons.
- **The line helper**: click a line's name. It shows what the line fires and
  explains each `/Tag|value` part, with **remove** buttons; lists warnings for
  that line; adds tags from E3's list for that section (with the If names you
  have, for `/Ifs|`); and finds names in the toon's own spells, discs and
  clickies (from its scan) to **Use**.
- **Check this ini** lists anything that looks wrong: tags E3 does not list
  for that section, `/Ifs` or event names that do not exist, a gem past the
  toon's gem count, `CastType|Item` on a spell, names the toon does not own,
  settings not on E3's list, and the same line twice. **Go** jumps to each.
- **Add this setting** (from E3's list for the section) and **Add this
  section** (from E3's list of sections).
- **Search** finds a line anywhere in the file and jumps to it.
- **Save** keeps the file exactly as it was except your changes (BOM and
  Windows line endings too) and copies the old file to
  `<dump folder>\Backups\E3 inis` first. **Save and reload E3 on <toon>**,
  **Undo**, **Discard changes** and **Put back the copy from before my last
  save** are there too. If E3, e3config or anything else changed the file
  after you opened it, Save stops and asks first.
- Lines the personal file protects are shown greyed out and cannot be
  changed.

## Hotkeys

**Socials** - EverQuest's own hotkeys, for any toon:
- Pick a toon and a page; its 12 socials show as buttons. Click one to edit
  its name, colour and 5 lines (each line shows how long it is).
- Helpers: `/pause 5,` in front of a line, `%T` (your target), `%M` (your
  pet), `${Target.ID}`, or any command from the Help list; notes warn about
  a line that would be said out loud or is very long.
- **Try it here** runs the lines on this toon now, waiting on each `/pause`.
- **Copy to other toons** puts the same social on the same button for them.
- **Send to ButtonMaster** turns it into a ButtonMaster button (`/pause`
  becomes `/timed`, because ButtonMaster does not wait on `/pause`).
- **Pop out** gives a little window of that page's socials to click.
- EverQuest reads a toon's socials at login and writes its own copy when it
  camps: edit a toon while it is logged out, then log it in. Every save backs
  the old file up to `<dump folder>\Backups\Socials`.

**Hotbars** - what is on each toon's EverQuest hotbars, socials shown by
name and page. It only reads; drag a social onto a bar in game (Actions
window, Ctrl+A, Socials tab).

**ButtonMaster** - ButtonMaster's sets and buttons: **Run here**, **To the
Commands box**, **Make it a social**. **Make a new button** (or take one
sent from a social), pick its set (or a new one), then **Save to
ButtonMaster**: EQmanager stops ButtonMaster, adds the buttons to a fresh
read of its file, saves (backup in `<dump folder>\Backups\ButtonMaster`)
and starts it again. Tick the box if ButtonMaster runs on your other toons
too. If its file does not look as expected, EQmanager only reads it.

## UI

Change the EverQuest UI you use, or make new ones.

**Skins** - every UI skin in `<EverQuest>\uifiles`, how many files each
changes, and which toons use it.
- **Load it now** (`/loadskin <name> 1`, this toon) and **Put the default UI
  back** (`/loadskin default 1`, the fix when a skin breaks).
- **Check it** reads every XML file in the skin to see it closes its tags, and
  looks for every file its EQUI.xml lists - the usual reasons a skin fails.
- **Make a new skin**: a name, a skin to start from, and tick the windows you
  want to change (each explained). Only those files are copied - anything a
  skin does not have comes from default - then change the copies and load it.
- **How skins work** has the rules: never change the default folder (patches
  put it back), MacroQuest's own MQUI files go in default, and more.

**Layouts** - each toon's UI file (`UI_<Name>_<server>.ini`): windows down the
left with plain names, the chosen window's settings on the right, each
explained (position, size, open, locked, fading, background), with buttons
for on/off settings.
- On the toon you are playing: **Open it now** / **Close it now**.
- **Copy this layout to other toons**: only the windows (where they sit, size,
  fading) or the whole file (chat channels and skin too).
- **This toon's skin will not load: use Default** fixes a toon stuck on a
  broken skin.
- EverQuest writes a toon's UI file when it camps: change and copy layouts
  for toons that are logged out. Positions belong to a screen size - copy
  between toons that play at the same size. Backups go to
  `<dump folder>\Backups\UI layouts`.

**EQ settings** - `eqclient.ini`, shared by every game window: one skin for
everyone, screen size, frame rates, view distance, sound, models, chat text,
colours and key bindings. Every setting EQmanager knows is explained (from
RedGuides' EverQuest docs); **UI and screen only** narrows the list;
**Suggestions** (background frame rate, sound...) each have **Set it**.
Every game window reads this file when it starts and writes it when it
closes, so a change shows in windows started after you save. EQmanager
remembers what you saved and offers **Put them back** if a closing window
wrote over it.

**Game files** - every EverQuest file and folder that holds UI, toon and game
settings, explained, with where each is changed in EQmanager. **Back up
every toon's files now** copies them to `<dump folder>\Backups\EQ files`.

## Tools

**Favorites** - the tools players use most, with their own commands as
buttons, explained, taken from each tool's own help text and code:
AdventureTime, Turbo, ButtonMaster, EZInventory, Lazcraft and LRA.
- Started the way each expects: AdventureTime, Turbo, EZInventory and
  Lazcraft on one toon (they reach the others themselves); ButtonMaster and
  LRA also have **Start on every toon**.
- Commands that need a word (a burn, a page, a toon) get a box. **Copy**
  puts a command on the clipboard for a hotkey or social.
- Turbo's `/lua run Turbo ...` words show only while its window is closed:
  MacroQuest will not start a script that is already running (Turbo's own
  code says so). With it open you get its `/turbo...` window commands.
- LRA's saved pages each get a **Send** button.
- **Its code and settings** opens it in Lua tools; **Pop out** makes a small
  panel of its main buttons.
- Tools EQmanager knows but you do not have are listed with what they do.

**Captures** - everything EQmanager can gather about the Lua tools you run,
so they can be built into EQmanager. Every running script (EZInventory,
Turbo, AdventureTime...) is captured once per session, by itself, a few
seconds after EQmanager sees it. In `<dump folder>\Lua captures\<tool>\`:
`code\` (a copy of its files), `settings\` (its settings files and any
config file or folder named after it), `<tool> - capture.txt` (running
state, commands, windows, messages between toons, chat events, TLOs, plugins,
files it uses, every file with its size) and `<tool> - everything (one file
for the AI).txt` (all of it in one file to upload). **Capture it again** redoes
one; Lua tools has **Capture everything about it** for one that is not running.

**Starts at login: On / Off** - on every tool in Lua tools and on every
Favorites card. It uses MacroQuest's own way to start Lua when a toon enters
the game: a `/lua run <tool>` line in `config\ingame.cfg` (every toon) or in
`config\<server>_<Toon>.cfg` (one toon).
- Off: pick **this toon** or **every toon** beside it, then click to turn it on.
  Tools that start themselves on the other toons (AdventureTime, Turbo,
  EZInventory, Lazcraft) default to this toon; ButtonMaster and LRA to every toon.
- On: hover to see where it starts from; click to turn it off everywhere -
  the cfg lines are removed, and any E3 `[Startup Commands]` line that starts
  it is switched off with `;` (never deleted; Turbo's own lines are left alone).
- Every change backs the file up first (`Backups\Startup`, `Backups\E3 inis`).
- EQmanager itself has the button too (Lua tools > EQmanager).

**Lua tools** - every Lua tool in your lua folder. Pick one:
- **Start**, **Stop**, **Restart** (on this toon) and **Open its folder**.
- **Commands**: its slash commands, read from its own code, as buttons, plus
  the words its code writes after them (`/ezburns scan`...) as more buttons.
  Type extra words to add after a command, or tick to send it to "Send to".
- **Settings**: its settings files, found by reading its code and the config
  folder. Lua settings show as ticks, numbers and text boxes; ini settings
  line by line. Every save backs the old file up to
  `<dump folder>\Backups\Tool settings\<tool>` first. Use **Stop, save and
  start again** while a tool runs, so it does not save its old settings
  over yours.
- **All tools at a glance**: every tool with Start / Stop.
Each tool still runs as its own script - MacroQuest runs every Lua tool on
its own - and this is the one place to control them all.

**Plugins** - the plugins in MacroQuest.ini, which are loaded, and Load /
Unload for this toon. MQ2Lua (which EQmanager runs on) cannot be unloaded
here; MQ2Mono (E3) asks first. A tick also changes whether a plugin loads
when the game starts.

**Macros** - the `.mac` files in your Macros folder with Run, and End for
the one running.

## Files

**Locations** - the folders EQmanager works with: EQ game folder, EQ logs,
MacroQuest folder, lua, config, macros, MacroQuest logs, E3 character inis,
E3 general settings and OneDrive. Each one is found by itself when it can
be. If one is not found or is wrong, paste the right folder and press
**Use this**. For the EQ game folder and the MacroQuest folder, **Look for
it** searches your drives for `eqgame.exe` or `MacroQuest.exe`. A folder you
set wins; **Use the one found** goes back.

**Folders**
- **Dump folder**: where EQmanager saves its scans, report, folder maps and
  backups (the usual one is `config\EQmanager dumps`). Point it anywhere, a
  OneDrive folder for example.
- **Browse**: buttons for the usual places, any path typed in, and Open in
  Explorer.
- **Scan a folder and everything in it**: where the space goes, the biggest
  and newest files, look-alike copies (`(1)`, `- Copy`, OneDrive conflict
  copies, `_v2`/`_old` next to the original, backups), the same name in
  several places - and any EQ game, MacroQuest or E3 folder it meets, with
  a **Use it** button for Locations. **Write the folder map** saves it all.
- **Compare two folders**: only in A, only in B, different (and which is
  newer), and the same.
- It never deletes, renames or changes your files.

**Help** (its own tab) - search everything: E3 commands (sending to toons,
moving, fighting, utility), EverQuest and MacroQuest commands with examples,
variables (`${Target.ID}`, `%T`...), hotkey tips, and every E3 ini section,
setting and tag explained. **Run** (when nothing needs filling in), **Box**
(into Play > Commands) and **Hotkey** (into the social you are editing) on
each command; **Pop out** a group as a little window. Lines marked "check
this" are guesses or only seen in other players' inis.

**Report** - one file describing your setup for an AI helper: this toon, your
group, your folders, plugins, every Lua tool with its commands and settings
files, macros, E3 ini files, ButtonMaster's settings and EQmanager's own
settings. It only reads.

## Setup

**Setup** - the first-run wizard, then a summary of your toons and folders.
**Modules** - switch tabs on and off, reload one after editing it, find new
tabs, change the colour and text size, and see recent activity.

## Checks to do once in game

These were tested offline, not in the game yet:

1. **AA buttons** in the Database send `/aa act <name>`. Try one once.
2. **The scan**: scan yourself first and check the Database fills in, and
   that your spells show in the E3 ini editor's line helper.
3. **Stop the burn after N seconds**: try it once on Long and Full.
4. **Running scripts** show green in Tools. If everything shows stopped while
   scripts run, say so.
5. **Open in Explorer** should open Explorer.
6. **Scanning a big folder** should keep the game smooth (Stop if not).
7. **Plugins**: Load and Unload send `/plugin <name> load noauto`. Try one
   harmless plugin once.
8. **Tool commands** are read from each tool's code; the extra-word buttons
   are guesses from its text. Try each once.
9. **The protected E3 lines** are matched by text (see the personal file).
   If a line that should be locked is not, or the other way round, say which.
10. **Socials**: edit a toon that is logged out, log it in, and check the
    social shows and works.
11. **ButtonMaster**: add one test button and check it shows after the
    restart. `/pause` was turned into `/timed` for it - check the timing.
12. **Pop-out windows**: pop one out, hide the main window (`/eqmanager`),
    and check it stays.
13. **Layouts > Open it now / Close it now** use MacroQuest's window
    commands; not every window opens that way.
14. **EQ settings**: save one change, start a second game window, and check
    it has the change.
15. **A few UI notes are marked "check this"**: what Restore... and BGType
    settings do in a toon's UI file, and how ShowNamesLevel counts.
29. **Toons**: scan, then check Stats, #mystats (is the answer captured?),
    AAs, Spells, Discs and Skills for one toon.
30. **Troubleshoot**: look through the list; try a fix; write the AI file.
31. **Your own burns**: press 5 Min Burn and check every toon fires it; if E3
    wants the name in quotes, change the command in Burns.
27. **Look & feel**: try the three looks; check the window starts on screen
    (and that /eqmanager reset brings everything back).
28. **Burns editor**: switch one line off, add one, save, and check the ini
    (and that the custom burn buttons fire your 5/10/15/30 Min burns).
26. **Use bars**: scan, add a few things to a bar, pop it out, hide the main
    window (/eqmanager) and click the icons; check the icons show (items and
    spells) and fire on the right toons; make a Hotkey and a BM button.
25. **Starts at login**: turn one tool on for this toon, camp and log back in,
    and check it starts; the toon's cfg name (`<server>_<Toon>.cfg`) is a
    guess until one exists - hover the button to see it.
23. **DPS & bots**: EQmanager starts it; the DPS window opens; the bot
    watcher starts on the bots; /dbw dump writes the Progressive file in the
    dump folder (with your old sessions copied in).
24. **Captures**: run EZInventory, wait a few seconds, and check Tools >
    Captures shows it captured; upload its "everything" file.
21. **Inventory**: scan this toon; check the item icons, a bag's grid, the
    bank (on some clients only after visiting a bank), and Inspect.
22. **Icons**: the tab icons come from MacroQuest's icon font; a missing one
    is just left out.
16. **Favorites**: start and stop each tool; try a few commands; Send one
    LRA page.
17. **ButtonMaster**: with it running, Run here presses through ButtonMaster
    (`/btnexec`); try Show or hide bar 1 and Copy to this toon.
18. **Network**: Home says which network is in use and whether E3 answers
    (running or paused). With E3 running it should say E3.
19. **Mini**: shrink, drag, and open again.
20. **Its code and settings** in Favorites jumps to Lua tools with that tool
    picked.

## Your files

- Settings: `<MacroQuest>\config\EQmanager.lua`.
- Dump folder (Files > Folders; the usual one is `config\EQmanager dumps`):
  - `Scans\<Name>.lua` - one per toon, replaced by each new scan
  - `EQmanager-report.txt` - replaced by each new report
  - `Folder maps\<folder>.txt` and `Folder maps\Comparison.txt`
  - `Backups\E3 inis\<file>`, `Backups\Socials\<file>`,
    `Backups\UI layouts\<file>`, `Backups\EQ settings\eqclient.ini`,
    `Backups\ButtonMaster\ButtonMaster.lua` and
    `Backups\Tool settings\<tool>\<file>` - the copy from before the last
    save of each file
  - `Backups\EQ files\` - the last "Back up every toon's files now"
- Each file has one name; a new one replaces the old in place.

## Adding a tab

1. Copy `modules\template.lua` to a new name, e.g. `modules\mytab.lua`.
2. Change its `label`, its `group` (Home, Play, E3, Tools, Files, Setup -
   or leave it out for More), and put your window code in `draw`.
3. Press **Find new tabs** in Setup > Modules.

Rules: no toon names, server or paths in a tab (read them from the settings
or the personal file); slow work goes in `tick`, not `draw`; plain letters
in labels.

## The E3 ini rules EQmanager follows

- The file stays exactly as it is (BOM, Windows line endings) except the
  lines changed.
- A line is switched off with `;` - never deleted.
- `CastType|Item` goes on item clicks only, never on a spell or an AA.
- Lines owned by another tool are left alone (the personal file lists them).
- A backup is made before every save.

## The personal file

`personal.lua` holds one player's toons, switches, extra command buttons,
script notes, protected ini lines, Browse places and report checks.
EQmanager loads it when it is there and works fine without it. The generic
EQmanager (for a friend) is the same folder without `personal.lua`.

## Troubleshooting

- **The window does not open:** check `<MacroQuest>\lua\EQmanager\init.lua`
  exists, then `/lua run EQmanager` again. MacroQuest names the file and line.
- **The window is hidden:** `/eqmanager show`.
- **A tab says it hit a problem:** that tab's file has a mistake. The other
  tabs keep working. Fix it and press Reload in Setup > Modules.
- **A line in Modules says "skipped":** that file in `modules` is from a
  different version of EQmanager. Delete it.
- **A folder shows as missing:** set it in Files > Locations.
- **Commands go to the wrong toons:** check "Send to" at the top.

## What changed in 1.51

- **Troubleshoot no longer says "Turbo is not running" on every bot.** The bots run only TurboGear's helper
  (turbogear_bg); Turbo itself runs on the driver, where its windows are (the crew's dump of 2026-12-04: every bot ran
  turbogear_bg, one ran turbo too). Now a bot is flagged only when neither TurboGear nor its helper is running there,
  with "Start TurboGear's helper there". The driver's Turbo and TurboGear checks are as before.

## What changed in 1.50

- **Fight stats says why there are no fights.** With none, it shows what this PC's sessions were - how many, the
  zones, the seconds in combat ("7 sessions in potranquility, 0 seconds in combat - no fighting was seen") - so an
  empty list is not mistaken for a broken one. (The laptop's dump of 2026-12-04 showed exactly that: every session
  in the Plane of Tranquility; the 20 real fights were played on the desktop.)
- **Another PC's fights:** each PC keeps its own dump folder. Copy the other PC's Progressive file into this PC's
  Progressive dumps folder under another name ("Progressive file - from my desktop.txt") and Fight stats reads it
  too, each fight counted once. A button opens the folder.

## What changed in 1.49

- **#mystats is gone, all of it.** Running it made each toon target itself, say #mystats and open the server's popup -
  on every toon at once when scans included it - and it kept crashing toons. The Get #mystats button, the "Also
  #mystats in every scan" option (a saved "on" is ignored), the scripts that ran it (mystats.lua, lib/mystats.lua -
  an update takes them out), its readouts and its part of the one dump are removed. Toons > **Stats explained** keeps
  every number in plain words - from MacroQuest's own data only, nothing sent to the server, no window read.
  Troubleshoot no longer reports old stopped #mystats runs.
- **Old fights from other sessions are found.** Fight stats now looks for every "Progressive file" a few folders
  down from the dump folder, every dump folder used before, the **lua folder** (DPS and Bot watcher's old standalone
  copy kept its history in lua\dpsbotwatcher\Dumps - those fights were never read), MacroQuest's config folder and
  OneDrive. **History files found** in Fight stats lists every file with its sessions and fights, and Troubleshoot's
  "Fight history" item has the same list (so it is in the one dump). Fight stats loads in the background now, so
  the fights are ready when you open it.

## What changed in 1.48

- **Fight stats reads every dump file by itself when it loads**, so earlier sessions are in the trends: every
  Progressive file in the folder (the one now and the "before the move" copies), the Progressive files in your
  earlier dump folders (MacroQuest's config\EQmanager dumps, OneDrive\EQmanager dumps, DPS and Bot watcher's old
  folder, and every dump folder EQmanager has used from now on), and the Fights folder's full records (1.36 on) for
  fights none of them has. A fight that is in several files counts once. Hover "From N files" beside the fight
  count to see how many fights came from each. It looks again every few seconds and reads only files that changed.

## What changed in 1.47

- **A zone dropdown on the Zone map**: every zone with a map, by part of the world (EverQuest's own World Atlas
  pages: Antonica, Faydwer, Odus, Kunark, Velious, Luclin, Planes...; zones on no Atlas page under Other zones),
  with your zone and your recent zones at the top. Pick one to look at it. The filter at the top of the list takes
  part of a zone's name (crescent) or a part of the world (luclin shows all of Luclin). The search box is still
  there too.

## What changed in 1.46

Built on Muse's 1.45 (1.43-1.45: expanded ini help and suggestions, per-toon script checks, the map mouse rebuilt,
the gold update banner), checked against the crew's real inis and scans:
- **Ini suggestions no longer offer emergency buttons that are not.** Life Support is only for what takes damage
  off you (absorbs, blocks, guards, a heal on you): not Resistant, Fearless or Indomitable Discipline (resists, fear
  and stun immunity), not Focused Will Discipline (any attack breaks it). Those situational discs are not put in a
  burn either - only one disc runs at a time, so one fired in a burn would block a damage disc like Deadeye.
- **Never suggested:** snares (Halt the Dead, Poison Spikes Trap), and abilities whose description the game data
  does not have ("Unknown DB String" - Act of Valor, Projection of Piety, Marr's Salvation, Counterattack
  Discipline): nothing can say what they do, so E3 should not fire them on its own.
- An AA that makes your heals stronger (Fundament: Second Spire of Divinity) goes to Burn, not to Life Support.
- Note: the "Read the #mystats popup" switch does not exist any more (1.39 took it out - reading the popup crashed
  the game). #mystats explains itself in Toons > What #mystats means.

## What changed in 1.45

- **The map mouse is rebuilt, so it works in this build.** Dragging and the wheel used to depend on two calls (IsMouseDragging, IsItemHovered) that return nothing here, so the map would not move and the wheel would not zoom. Now the map works out where the mouse is from its position alone: drag with the left, right or middle button to move it, the wheel zooms where the mouse is, and clicking a spot centres the map on it as well as dropping the pick pin. Clicking a mob dot still selects the mob. The + / - buttons and keys still zoom if the wheel ever reports nothing.
- **A new update is impossible to miss.** When a newer version is out, a gold banner sits across the top of the window on every tab saying the new version is out and which version you have, with a big **Update now** button and a smaller **Not now**. Update now starts the update straight away (same check, backup and restart as before); Not now hides the banner until a still-newer version comes out. The small green chip in the banner is still there, and the daily check is unchanged.

## What changed in 1.44

- **The map moves with the mouse now, and says so.** Drag with the left, right or middle button to move the map; a hand cursor shows while you hover it, and a short line under the buttons says what the mouse does. Dragging turns Follow me off (the box unticks and a note says so), and Follow no longer snaps the map back while you are dragging. Clicking without dragging still picks a spot or a mob, as before.
- **The map looks better.** Walls now have a soft wide underlay under a crisp line, so they read with depth; the canvas has a soft-edged rounded frame and the zone's name as a small title on it; your arrow is brighter, with a dark outline and a soft ring, so it reads at any zoom; place names have a touch more contrast. The background choice (Parchment, Light or Dark) is still on the toolbar.

## What changed in 1.43

- **Ini editor help, much bigger.** Every section now says in plain words what it does in the game, and what
  goes wrong if it is wrong. Clicking a line's name now explains the thing on it, each `/Tag|value` on it, and
  warns when a line is missing `/CastType|Item` (item click) or `/Gem|N` (memorized spell). The suggestions
  now cover far more of what a toon is missing: taunt, emergency heal and heal-over-time for healers, cure
  lines, stuns, buff kinds, pet spells, burn lines, defensive discs moved to Life Support, and wrong gem
  numbers fixed from the toon's own scan. Every suggestion still only uses what the toon's scan proves it
  owns - nothing is invented - and nothing writes until you press Save (backup first).
- **#mystats words fit on the screen now.** The long "What it means" explanations wrap inside their column
  instead of running off the right edge, in every #mystats table. "Look up a word" works as before.
- **Troubleshoot now checks each toon's own scripts.** The bot watcher on every toon reports which Lua scripts
  are running on its box, so Troubleshoot can say plainly, per toon, when AdventureTime, Turbo or TurboGear
  is not running on that toon - instead of only checking the driver, whose scripts can be fine while a bot
  that crashed loading in has lost them. A toon that crashed still just shows as "not reporting"; its
  last-known script list is stale, so no script warnings are made for it.

## What changed in 1.42

- **How to use, on every tab.** One line at the top of each of the 41 tabs says what it is for; **How to use** opens
  the steps and **what it means for your game** (why it matters in a fight or for the crew). Look & feel can turn
  the boxes off.
- **Every column explains itself**: hover a table's header for what that column means (DPS, Taken/s, Share, Timer
  group, Heroic...), then click to sort as before. Every header in every table has its text.
- All of it lives in one file, lib/tabhelp.lua, in plain words - easy to add to.

## What changed in 1.41

- **What #mystats means** (Toons, under Get #mystats): every line of the #mystats window in plain words, laid out
  like the window - who you are (the first line, part by part: race, gender, texture), health/mana/endurance, regen,
  not getting hurt, hurting them, spells, the seven stats, resists, moving and aggro. Each row: the toon's own number
  (from MacroQuest), which way is better, how much it matters for that toon's kind of class (tank, healer, melee,
  caster) and what it means; hover for why it matters and any cap (caps marked as guesses for this server).
  **Look up a word from the #mystats window**: type anything you see there and get its meaning.

## What changed in 1.40

- **Suggestions under the E3 ini editor** (E3 > E3 inis), for the toon whose ini is open, from its scan. Each says
  what, why, and - when it is a guess - what would settle it:
  - **Change**: an item click without /CastType|Item (or a spell with it); a lower rank when the toon has a higher
    one in its book; an older spell of the same kind when a much newer one is in the book (a guess).
  - **Take out** - switched off with ;, never deleted: spells, discs or items the toon does not have (not settings,
    toon names, debuffs to cure, potions you carry only sometimes, or Life Support items), and the same line twice.
  - **Put in**: active AAs and discs the toon has that the ini never uses (burns by their reuse time, quick
    abilities in Melee Abilities; not travel, illusions, movement or invulnerability), worn clickies whose buff is on
    you now, and what the class needs and lacks - a healer with no Tank Heal or Group Heal, a slower with no slow
    (it checks slowing AAs and CheckFor too).
  **Do it** makes the change in the open ini only; nothing is written until you press Save (the backup, BOM and
  CRLF as always). **Go** jumps to the line, **Not this one** hides it for that toon. Turbo's, AdventureTime's rez
  and ToggleMeleeDist lines are never part of a suggestion. Checked on the crew's real inis and scans.

## What changed in 1.39

- **#mystats no longer reads its popup window - reading it crashed the game.** The "Read the #mystats popup"
  switch is gone, and a saved "on" from 1.33-1.38 is ignored, so neither Get #mystats nor a scan with #mystats
  can crash a toon. EQmanager keeps what reaches the chat (the first line); the numbers the popup shows - stats,
  caps, bonuses, resists, regen - come from MacroQuest itself in Toons.

## What changed in 1.38

- **TurboGear's repair really repairs.** Every toon runs TurboGear's helper on the same gear database file, and
  Windows does not delete a file another toon has open - so the old "Back it up and rebuild it" could leave the
  broken file in place. Repair it now stops TurboGear and its helper on every toon, waits, backs up the database
  and its -wal/-shm/-journal files (Backups\TurboGear\<date time>), removes them and checks they are gone (it
  says which one is still held open, and by what, if one is), then starts TurboGear here; a button starts its
  helper on the other toons.
- **What TurboGear says when it fails is kept.** EQmanager listens for TurboGear's error lines in MacroQuest's chat
  ("database disk image is malformed" and the like): Troubleshoot shows them (with Repair it when the database is
  damaged) and they go in the one dump - so the reason is known, not guessed.
- **No Drop items are never suggested for trading.** BiS > Who needs it says for each toon that has the item
  whether it can be traded (can be traded - with Give it to <toon> -, No Drop, worn, in the bank, or not known yet:
  scan that toon again), and when nobody can trade it. The checklist's "<toon> has it in the bank" hint is never
  given for a No Drop copy; it says "<toon> has one, but it is No Drop" instead. (Inventory, the Trade panel and
  "from <toon>" have only offered tradable items since 1.31.)
- **Tools > Windows: TurboGear has Show and Hide** (/tgear show, /tgear hide - 1.34 said it had none; it does).
- Fixed before release: Troubleshoot's checks would all have failed with this version's first build (the new
  TurboGear lines were read before they were set up).

## What changed in 1.37

Two builds of 1.36 were made the same day (Muse's - the one published on GitHub - and Claude's). 1.37 is both together:
- **Sorting holds still, really.** Muse's sticky order (a table is sorted when you click, and its rows stay put
  while their numbers change) and Claude's fix for the header itself: in MacroQuest a header asked "is this
  column selected?" answers yes every frame, which flipped the sorted column's order every frame. Headers now
  count only real clicks; the sorted one shows in gold.
- **Fight details, as deep as you like** (Fight stats > Fights, click a fight): Summary, Toons (click one for every
  ability it used and its DPS every 5 seconds), Mobs (each mob's damage taken, time to kill, killed, boss, top toon -
  click one for every toon on it and their abilities on it, then the same mob across all sessions), Taken (who
  each mob hit and with what), Heals (by healer, spell and who was healed), Casting (interrupts and why, fizzles)
  and Timeline (the group's damage each second). DPS and Bot watcher writes every fight in full as it ends
  (Dumps\Fights, the newest 500), so damage taken per toon and healing per fight are recorded now - fights from
  before have their summary and their first mob across all sessions.
- **Your crew's E3 switches are back in the bot watcher's report**, from your own personal.lua (its switches, and
  watchSwitches for HealySavesDown) instead of the shared code. Double cures are checked for every pair of toons
  that cured.
- Kept from Muse's 1.36: the Troubleshoot fix for one dump folder written two ways, the debuff icons, the trends,
  Break it down, Toons and Problems & fixes.

## What changed in 1.36

- **Sorting finally holds still** - the tables were re-sorted every frame on numbers that change every second, so every column reshuffled no matter what you clicked. The order is now sticky: it sorts once when you click a header and the rows stay put while their numbers update. It re-sorts only when you click again, or when rows appear or disappear. Ties are broken by the row's name, never by numbers.
- **Fight drill-down** - click a fight's name for the full breakdown: per-toon damage, DPS and share, deaths in the fight, and the mobs in it. Click a mob for its detail across all recorded sessions: fought/killed, damage both ways, per-ability and who-it-hit tables. Back buttons at each level. Two honest gaps: a single fight does not record healing or damage-taken-per-toon, and only the first mob in a fight is named - the rest are a count.
- **Fixed: Troubleshoot cried wolf about the dump folder** - the same folder spelled two ways (backslashes vs forward slashes) counted as a move. Paths are compared the same way now.
- **Publishing prep** - the bot watcher's "double cures" check named two of your toons; it now takes the two toons curing the most, whoever they are.

## What changed in 1.35

- **#mystats: the popup window is read properly** - you confirmed a #mystats window pops up (so only its first
  line ever reached chat or the log). With "Read the #mystats popup" on (Toons, next to Get #mystats):
  the popup's tables become "Label: value" lines (a cell ending in ":" goes with the next one, a two-cell row is
  "first: second"), the chat's "Base Race:" line is kept in front, and the popup is closed (its OK button, else
  the window). The pet's #mystats too. When a popup came up but the switch is off, Toons says so, with
  "Turn it on and get #mystats again".

## What changed in 1.34

From the dump of 2026-12-03 17:55 (20 fights, 6 sessions):
- **Fight stats showed no fights - fixed.** DPS and Bot watcher keeps the running session's fights in the
  session itself; Fight stats looked one level down. Now all 20 show (and the numbers match the
  Progressive file's own: 51,437 group DPS, 15:17 in combat). **Click a fight** for its details: each toon's
  DPS as bars, who died and to what, the burn and why, the bosses. (The DPS tab's "Fight details" folder is
  only for the Save button's files - it now says so and opens Fight stats.)
- **The Bot watcher window is in EQmanager: DPS & bots > Bots** - every toon of your group (and any heard
  from in the last 15 minutes): reporting or not, its ini, its last report, Start (one or all that are not
  reporting), Stop all; and a **"Bots 6/6" chip** in the banner (orange when one is missing).
- **The DPS meter is in EQmanager: DPS & bots > Live DPS** - DPS and Bot watcher writes the fight now (or the
  last one) once a second; bars and a sortable table (live, average, damage, hits, crits, biggest hit).
- **DPS and Bot watcher's own windows stay closed** - "Show DPS and Bot watcher's own windows" on DPS & bots
  (off), with buttons to show or hide them now (/dbw, /e3watch gui).
- **Tools > Windows** - every Lua tool running here and how to put its window away: AdventureTime's /at
  and TurboWares' /turbowares (read from their code - /at_close is not a hide, it stops AdventureTime), the
  ones EQmanager has built in, Stop it here for the rest. (EQmanager cannot draw another tool's window
  inside its own - every Lua tool runs by itself.)
- **Troubleshoot** - the same red line collected by every toon's watcher is one problem now ("seen by 6
  toons"), and "ifs failed, skipping" is explained as E3 skipping a buff because its switch is off (the cleric's
  death saves while UseDeathSaves is false: 1,836 lines), not an error.
- **The one dump stays small** - it was 51.7 MB (42 MB of Lua tool code): the newest captures go in whole
  within 8 MB, the rest as their summaries, named.

## What changed in 1.33

- **Maps of zones you are not in** - "Show another zone" searches every zone with a map by its real
  name (from the Atlas: Plane of Knowledge, Crescent Reach...) or its short name; Recent zones are one
  click; the Atlas opens them too. On another zone's map it says so ("another zone: you are in ...",
  Back to my zone), you, your group, mobs and watched spawns are not drawn on it (they were, in the
  wrong places), and a picked spot offers Travel to this zone (/travelto, MQ2EasyFind) - nav works once
  you are in the zone.
- **Dropdown sections start closed** every time EQmanager starts (ImGui used to reopen the ones you had
  open); opened after that, they stay open. Setup > Look & feel can turn it off.
- **An update is out: a pulsing green "Update 1.xx" chip in the banner** (click: Setup > Updates), a line
  in the minimized icon's tooltip, and Troubleshoot - shown straight away at start once a check has
  found it.
- **#mystats** - only one line ever came through chat or the log: on some servers the rest is in a popup
  window. EQmanager now notes which popup opened (the one dump shows it), and Toons has "Read the
  #mystats popup": it reads the popup (LargeDialogWindow) and closes it. Try it on one toon first -
  reading a window's text is what crashed toons before (that was the chat window, far bigger).

## What changed in 1.32

- **Setup > Updates** - EQmanager can update itself from a published release: Check for updates
  (reads the release's latest.json: the newest version and what changed), Update to <version> (it
  downloads, checks the SHA-256, backs up your EQmanager folder, copies the new files in - personal.lua
  and your own files stay - and can take out files a release no longer has), Restart here or on every
  toon, and Roll back from any backup. It checks once a day by itself (Troubleshoot says when an update
  is out). The address is in update-source.txt (empty until you publish). How to publish:
  "For publishing\PUBLISHING.md" in the install zip, with Make-Release.ps1 / make_release.py and an
  optional GitHub release workflow.

## What changed in 1.31

- **The zone map is not black any more** - pick its background next to Fit: **Parchment** (the new
  default: EQmanager's own parchment, art\parchment.png, tiled), **Light**, or **Dark** (the old one).
  Walls use the map's own colours (Brewall drew them for a light map; too pale ones are darkened).
- **Better graphics** - names have a soft halo so they read over walls; markers have a drop shadow; a
  faint vignette and a frame round the map; a compass ring with a red north; the scale bar, grid and
  compass take the background's colours.
- **Better zoom** - smooth (it glides instead of jumping) and keeps the point under the mouse still;
  finer wheel steps (Ctrl + wheel: finer still); limits that fit the map (a third of Fit to 80 times
  it, so small and huge zones both work); a zoom slider with its %; - and + buttons; Zoom to me;
  Center on me glides; double-click zooms in twice as far; zooming while following you keeps
  following (it zooms around you).
- **No Drop items are never shown as tradable** (Inventory, the Trade panel, BiS "from <toon>"):
  - Trade shows only for items known NOT to be No Drop. Scans before this one marked only the No Drop
    items, so an item with no mark is now "unknown" (scan that toon again) instead of tradable.
  - The scan now records No Drop as yes or no; for the toon you are on, the game is asked directly.
  - A bag with things in it says "empty it first"; banked and worn items say so.
  - The Trade panel checks again however it was opened, and give.lua checks again before it trades.
  Checked on a real scan: 150 No Drop items, none of the 69 Trade buttons is one of them.

## What changed in 1.30

Twenty Lua tools looked at (2026-12-03); what each does is now in EQmanager where it fits, or
EQmanager runs it for you:
- **DPS & bots > Debuffs** (DeBuffWatch): every effect on this toon - harmful ones by default,
  helpful ones when ticked - with who cast it, its resist, the slot and the time left; a log of the
  harmful ones; EQmanager's minimized icon pulses red while one is on you (the Debuffs pop-out uses
  DeBuffWatch's own pictures).
- **Maps > Spawn watch** (NPCSpawnLog / MobMonitor): names to watch for, even with the tab closed - when
  one comes up: where it came up, where it is now, how far it moved, a beep and a chat line; a log
  (Maps\Spawn log.txt) and how long it takes to come back. Watched spawns that are up get an orange ring
  on the Zone map; Target and Nav buttons.
- **Maps > Nav to > e3Hunter spots** (e3Hunter Target Logger): save your target for E3's Hunter in its
  own file and lines (config\e3Hunter_ZoneData.ini - the numbering goes on from the file, it does not
  start again at 1), this zone's spots with Nav buttons, target a mob by name.
- **Play > Raid assist** (RaidAssistPicker): pick a raid member (outside your group, or anyone) and set
  RaidAssist as the picker does (/declare, /e3varset, /varset), here or on every toon, /rs if you want,
  Nobody; it says if your E3 ini lacks RaidAssistName=${RaidAssist}.
- **E3 > Loot sync** (Sync_TurboLoot_ToE3): TurboLoot's [ItemLimits] into E3's Loot Settings.ini -
  see what would change (new, other status, the same, numbers left out), untick what you do not want,
  save: a backup first, only those lines change (no re-sort; the BOM and line ends stay), read back.
  turboloot.ini is only read.
- **Tools > Plugins** (PluginManager): every plugin in the plugins folder, also those not in
  MacroQuest.ini; load or unload on every toon; what EQmanager uses each one for.
- **Tools > Lua tools** (Launch LUA Menu): tools in groups (Gathering, Turn-ins & trade, Movement &
  pulling, Missions & quests, Buffs & healing, Loot & gear, Spawns & targets, Raid, Chat & HUD,
  Launchers); Start / Stop on every toon or one toon; the ones EQmanager has built in say where; a
  warning for KeepToonBuffed (E3 buffs and heals too).
- **Tools > Turn-ins**: Handins and BarterHandIn, when you have them (coin, players, barter windows).
- **Troubleshoot** names the new built-in ones when they run as well.
- Kept as their own tools (EQmanager starts them): Fishing, Forage, Gambler, GuildBankMaint, BardKite,
  luachase, LazClue (clue), KeepToonBuffed, MyChat, boxhud, Handins, BarterHandIn.

## What changed in 1.29

- **Trade from Inventory** - tradable items in the search now have a Trade button (right-click on a row works too). Pick a toon, give it to them or ask them to send it to you, and confirm it first - nothing moves without the second click. It warns you if the two toons are in different zones. No Drop items say so; banked items say to take them out of the bank first.
- **Money and alt currency** - gold, silver and copper now show next to platinum, per toon. There is a Send alt currency section: pick the currency and amount and it walks you through Create (turns it into a tradeable item), Trade the item, Reclaim on the other side. The Create/Reclaim clicks are by hand - their exact button names are in no MQ doc - the trade in the middle is automatic. Coin goes into the trade window by hand too: there is no verified way to put coin in automatically, so the panel says so instead of pretending.
- **Troubleshoot checks TurboGear's database itself** - it opens the gear database read-only and runs an integrity check. If it is corrupt it says so and offers a "Back it up and rebuild it" button (backs the .db up, deletes only the .db, restarts TurboGear).

## What changed in 1.28

- **Sorting stopped shimmering** - columns with a lot of equal numbers (Deaths, Burn, Fights, a column of 0s) used to shuffle their rows whenever the data reloaded, because ties were broken by the order the rows happened to load in. Ties are now broken by the row itself, so the order stays put.
- **Epic tab: all the tiers, and done means done** - the tab stopped at 2.0 and only counted laznewb's step ticks, and only one toon even had a progress file. It now lists Pre-1.5, 1.0, 1.5, 2.0, 2.5, 2.75 and Legendary, and a tier shows as done when the toon actually owns its weapon (or a later tier's). Your 2.0s, 2.5s and 2.75s show up. There is no 3.0 row: there is no 3.0 in the data - the Draconic set is the 2.75 row. If a toon has no progress file it says so instead of showing 0.

## What changed in 1.27

- **Zone map: pan and zoom you can see** - + and - buttons and a zoom % next to Fit, Center on me, keyboard zoom (+ / - while the mouse is over the map), double-click to zoom in, right-drag to move as well as left-drag.
- **Zone map: better picture** - walls get thicker as you zoom in, places are marked by kind (zone lines, banks, merchants, guildmasters, tradeskill, ground spawns, quests, soulbinders) in their own colours and shapes, you are a heading arrow instead of a dot, and there is a scale bar, a north arrow, a faint grid, and fainter walls on other floors.
- **Zone map: mobs** - live NPCs, named mobs (bigger, with names), player characters and corpses on the map. Mobs and Named only switches, a distance to look in, click a mob to pick it and Target it.
- **Troubleshoot watches TurboGear now** - it says if its folder, its lsqlite3 library, its files or its database are missing, if it is not running, and if Turbo never started it. Start it from there.
- **More icons** - pop-outs for Database, Commands, Toggles, E3 inis, Inventory, Maps, Report and Overview have their own pictures now, and the art folder has a banner emblem and a dim background to pick in Setup > Look & feel > EQ art.
- **Fixes from a code review** - the BiS epic list said lsqlite3 came from laznewb; it comes from TurboGear's first run. Two files found their own folder by name, so renaming the EQmanager folder broke #mystats; they find it themselves now. The bot watcher's old ini fingerprints (your toons' names and numbers) are out of the shared code.

## What changed in 1.26

From a review of the maps, Atlas, spell art and scans (AI consolidation\Data review 2026-12-03.md):
- **Nav to: one click for a kind of place** - Zone lines, Banks, Merchants, Guildmasters,
  Tradeskill, Ground spawns, Quests, Soulbinders. The kind comes from the map's own colour code
  (Brewall's legend: checked on all 545 maps - the name agrees for banks 100%, guildmasters and quests
  98%, tradeskill 95%, merchants 94%, zone lines 87%), else from the name.
- **The map's way round is checked where you stand**: the Zone map measures the nearest wall as drawn
  and flipped, and says when Flip fits better. The scan saves zone, /loc and heading, so a dump can check it too.
- **Fixed: the zone list** took a zone's last digit for a layer (arena2, phinterior1a1 and 12 more).
- Maps read lines with a missing comma (2 places in the Plane of Torment), and skip zero-length and
  repeated walls (0.75%).

## What changed in 1.25

- **Maps** (new, top row) - EverQuest's own maps and World Atlas, read from
  your EverQuest folder (maps\, Atlas\Default\):
  - **Zone map**: the zone's map and its layers, with you (and which way you
    face), your group in their class colours and your target live on it;
    wheel to zoom, drag to move, Follow me, This floor only, place names.
    Click a spot: Nav me, Nav everyone (Send to), or one toon.
  - **Atlas**: the World Atlas pages - click a zone for its map, a link for
    another page; right-click a zone to travel there (needs MQ2EasyFind).
  - **Nav to**: the map's places (search them, nearest first), your own
    waypoints for each zone (Save where I stand), a spawn by name, your
    target; you, everyone or one toon; Stop me / everyone; whether the zone
    has a nav mesh.
  - A map's x and y are the negatives of /loc (the usual rule) - if your dot
    is not where you stand, tick Flip and tell the AI.
- **EQ art** (Setup > Look & feel): EverQuest's spell pictures
  (EverQuest\SpellEffects) and your own (lua\EQmanager\art) as the banner's
  emblem (the golden eye, Quellious), an animated twinkle beside the version
  (gold sparkles, a 4 x 4 sheet of frames), an emblem for each part (Rodcet
  Nife's hand for Troubleshoot, fire for DPS, gears for E3...) and a faint
  window background - a picker with previews, frames for animated sheets, and
  the background's strength.

## What changed in 1.24

- **Minimized windows are icons now** (as TurboGear's mini icon): collapse a
  window (the arrow on its title bar) or press Mini and it becomes a small
  picture with a gold border - EQmanager's shield, a flame for Burns, a bolt
  for Use bars, bars for DPS, a trophy for BiS, a wrench for Tools. Click it
  to open the window again (not collapsed); drag the border to move it;
  right-click for Open, a smaller or bigger icon, and Close. Every popped-out
  part and DPS and Bot watcher's window do the same. Look & feel: "Minimize
  windows to an icon" and "Small icons". The pictures are in
  lua\EQmanager\icons (a coloured button stands in if one cannot load).
- **BiS > Epics** (laznewb built in): every toon's epic progress (Pre-1.5,
  1.0, 1.5, 2.0) from laznewb's own files, with its step list - what to do,
  the NPC, the zone, done steps ticked and the next one in gold.
- **Toons > Clickies**: Inspect buttons for this toon's clickies (as
  ClickyList's item links).
- **Troubleshoot** lists tools EQmanager has built in that are running as
  well (FocusEffects - which prints debug lines to the console -, Nightveil,
  EZInventory, ClickyList), with "Stop it here" and "Stop it on every toon".

## What changed in 1.23

From your captures of 2026-12-03 06:44:
- **FocusEffects, built in**: Toons > **Focus effects** - every focus on worn
  gear AND its augments (the scan now reads augments' focus, as FocusEffects
  does, which is why so few were read before), with its value, the spell level
  it works up to, the resist it is limited to, beneficial or detrimental, and
  where it comes from; the worn effects FocusEffects watches (Cleave, Ferocity,
  Dodge, Parry) in gold; focus effects it cannot read yet, with their raw
  numbers; and the crew's best of each kind. Upgrades counts augments' focus.
- **The Nightveil tool, built in as Tools > Turn-ins**: a preset is an NPC and
  the items it takes (Nightveil Scrip from Wimbie Litto is ready; add your
  own); each toon's count from its scan; "Turn them in on <toon>"
  (lua\EQmanager\turnin.lua) hands them in one at a time. Not in a fight, the
  NPC within 20, only bag items, No Drop only where the preset allows.
- **stocking's corpse files - a fix for your copy** (in the zip: Fixes for
  your tools\stocking): while dead, Me.CleanName() is "<Name>'s corpse", so
  stocking wrote stocking_report_<Name>'s corpse.lua and listed a phantom toon.

## What changed in 1.22

From your first one dump (2026-12-03 06:48) and the scans of 06:42:
- **Upgrades gave wrong advice on real gear - fixed**:
  - an off-hand weapon counted for the paladin (a paladin cannot dual wield) and
    beside the berserker's two-hander: off-hand damage now counts only with the
    Dual Wield skill, and nothing goes in the off hand beside a two-hander;
  - focus effects: the scan could read only a few kinds, so "0% healing
    focus" made a pet-heal focus (Globe of Voltage) look like +12,000 for
    the cleric. Focus effects are now compared only when every one involved was
    read; otherwise the upgrade says so ("check them by hand"). The scan saves
    each focus's raw effects so more kinds can be read next time;
  - a guessed item cap your bonus is already past (Attack 295 against 250,
    spell damage 368 against 250) is not used;
  - throwing weapons count little (bots seldom throw), archery for rangers.
- Suggestions leave out skills a class does not use (a paladin's Hand to Hand).
- **#mystats** finds this toon's log in your EverQuest folder's Logs (any
  eqlog_<Name>_*.txt), and when EverQuest was not logging it turns the log on
  for the one readout and off again. The one dump shows everything that came
  back.
- **DPS and Bot watcher was still writing to the old dump folder** (the top
  of OneDrive): changing the folder now restarts it everywhere, and the one
  dump takes the history from an old folder until then.
- Currency: the scan also reads the game's own list (by number, and the
  inventory window's currency rows).
- Captures no longer leave a backup of their restore list.

## What changed in 1.21

- **DPS & bots > Fight stats** (new): every fight DPS and Bot watcher has
  recorded, every session:
  - **Overview**: fights, time in combat, group DPS (average, middle, best),
    damage, damage taken a second, deaths, burns; trend lines for group DPS
    and damage taken (with the trend in percent, said to be worse when it
    is), how long fights take, and each toon's DPS and share of the damage.
  - **Fights**: every fight in a table (when, fight, length, mobs, group
    DPS, taken a second, deaths, burn, best toon) - bosses in gold.
  - **Break it down**: by mob, day, hour of the day, fight length, boss or
    trash, burn or not, deaths or not - with bars.
  - **Toons**: each toon's fights, average/best/worst DPS, share, deaths and
    its own trend line.
  - **Problems & fixes**: deaths (tank or not), a damage dealer far behind or
    missing from fights, DPS falling, damage taken rising, burns that add
    little, long trash fights - each with what to do and the evidence.
  - Filters: all, this session, today, the last 7 days; bosses only; burns
    only; fights longer than N seconds; a mob name.
- **Sort any table by clicking its header** (again to turn it around):
  Toons (stats, AAs, spells, discs, skills, clickies, buffs, #mystats),
  Inventory (the item list, currency), BiS (the checklist within each part,
  lockouts), Fight stats (every table). Numbers sort as numbers (commas,
  percent and times too).

## What changed in 1.20

- **BiS** (new, top row): lazbisalt's best-in-slot lists inside EQmanager, for
  every scanned toon at once (offline ones too):
  - **Checklist**: pick a list (Anguish, DSK, Dragons of Norrath, FUKU, Sebilis,
    Veksar, Pre-Anguish, HC items, Nightveil, quest, vendor, focus and bag
    items); every slot for every toon, coloured - has it, has a later upgrade
    (lazbisalt's upgrade chains), has only the visible ornament, missing - with
    a progress bar per toon; hover for the item, what else counts, its notes,
    where it drops and where the toon has it; missing only, my group only,
    search. When another toon has the missing item in its bags: "from <toon>"
    gives it (Inventory's Give).
  - **Who needs it**: type an item - who needs it, who has it (and where), and
    a button that tells the group.
  - **Spells**: each toon's missing spells (levels 66-71) and where they come from.
  - **Lockouts**: every toon's raid lockouts side by side (from its scan).
  - **Info**: lazbisalt's notes and links.
  The lists are lazbisalt's own: read from lua\lazbisalt when it is installed
  (always its newest), else EQmanager's copy (lib\bis). It reads the same
  rules lazbisalt uses: IDs and other names that count, wrists from what is
  worn, visible ornaments, upgrade chains.
- The scan saves raid lockouts (Toons > Scan options can turn them off).

## What changed in 1.19

From your files of 2026-12-02 22:35 (dump folder I:\OneDrive\EQmanager dumps):
- **Your DPS and Bot watcher history was split**: after the dump folder moved,
  the watcher started a new Progressive file (1 session); the 3 earlier
  sessions stayed in the old folder. Changing the folder now brings the
  history over by itself (the live file if the new folder has none, else
  kept beside it and rolled into the one dump), and Troubleshoot offers
  **Bring them over** for history left in an old folder.
- **A dump folder inside OneDrive is warned about**: the watcher rewrites its
  files every minute; OneDrive can lock a file while it syncs (a write then
  fails), makes "-PCNAME" conflict copies (Troubleshoot lists them), and two
  PCs playing at once write the same files. A folder on the PC is safer.

## What changed in 1.18

Fixes:
- **The one dump was never saved on Windows**: files were written in text
  mode, which turned every \r\n into \r\r\n, so the read-back check failed
  and the dump was not kept (a .new file was left). Every file is now written
  byte for byte. (The same bug had added blank lines to some other files.)
- **Toons crashed on #mystats and scans**: the fallback that read the chat
  WINDOW's text could crash the client (Lua cannot catch that). It is gone.
  #mystats now keeps every line of a message that holds several, and if too
  few came through, reads the new lines of EverQuest's own log file (plain
  file reading; turn the log on with /log on). Scans no longer run #mystats
  by themselves (Toons > Scan options can turn it back on).
- Scans and #mystats write how far they got (Scans\progress): if a toon ever
  crashes during one, Troubleshoot says in which part, and Toons > Scan
  options can switch that part off (AAs, spells and discs, gear, currency).

New:
- **Give items**: Inventory > an item in bags > **Give** - pick the toon, the
  whole stack or one, Give it. The toon with the item trades it the way
  EZInventory does (it walks over with MQ2Nav if needed, the other toon
  presses Trade, and the item goes back to the bags if anything fails).
  Not in a fight; not No Drop or worn items.
- **Coin and currency, every toon** (Inventory): platinum, crystals and
  alternate currencies side by side with totals; add any currency name (or
  an item that is a currency, like Nightveil Scrip) and scan again.
- **Toons > Compare the crew**: every toon side by side - AA spent and
  unspent, HP, mana and haste bars on one scale, resists coloured (red: a
  weak spot), points wasted over caps, AC and attack from #mystats, and how
  many suggestions each has.

## What changed in 1.17

- **The one dump grows, then becomes an archive**: each time it is made it
  rolls in the older dumps and a dated snapshot of the last dump's report,
  Troubleshoot and toons (the Progressive file keeps every session by itself,
  so it is not copied again). When it passes the size set (20 MB, well under
  the usual 30 MB upload limit) the last dump is kept for good as
  Dump archives\Dump archive <from> to <to>.txt - its first lines say to keep
  it, and EQmanager never deletes or changes it - and a new dump starts the
  same way. The dump's header lists the archives and tells the AI to keep them.

## What changed in 1.16

- **Files > One dump for the AI**: everything in ONE file to upload -
  <dump folder>\EQmanager - everything for the AI.txt - with a contents list:
  the report, Troubleshoot, every toon (stats and caps, #mystats, suggestions,
  upgrades weighed), every DPS and Bot watcher session (the Progressive file,
  which already holds the bot watcher report and each toon's file, so those
  are not added twice), your roster's E3 inis, your Lua tools' summaries (or
  their full code), and a list of the dump folder. Tick what goes in; sizes
  are shown, with a warning past 25 MB.
- **Only the newest dump is kept**: older dumps (old copies of it, the
  separate report and Troubleshoot files, the bot watcher's manual fight
  saves) are rolled into the new one's last part, then removed - only after
  the new file is written and read back. The rolled-in part keeps the size you
  set (4 MB; the oldest drop off). Never touched: scans, backups, captured code
  and settings, the Progressive file, the bot watcher's live files.
- **Choose the dump folder** there too: quick picks (the usual, Desktop,
  Documents, OneDrive), or type one; "Use it and copy what is there" copies
  everything over first; a button restarts DPS and Bot watcher so it writes
  there.
- Troubleshoot's button makes the one dump (the separate file only when
  tidying is off).

## What changed in 1.15

From checking everything (validate-data):
- **Toons > Upgrades**: every wearable item in bags against what it would
  replace, weighed for the toon's class - stats over their cap and item mods
  and regen over theirs count for nothing (your shielding, spell shield, DoT
  shielding and stun resist sit exactly at 35, avoidance at 100: their caps),
  worn haste counts only the best, a weak resist counts three times, focus
  effects (decoded like FocusEffects), weapons and two-handers are counted, and
  what you would lose is listed: a focus, a worn/click/proc effect, augments to
  move, an off-hand, a clicky your E3 ini uses. For the cleric, 7 of the bot
  watcher's 12 rough "upgrades" were not better.
- **Toons > What counts**: what each stat, heroic stat and focus is worth to
  the toon's class, and how the class fits the group (lib/classvalue.lua).
- Suggestions use it ("N real upgrades", "N the rough list calls upgrades are
  not"); rough lists say they are rough; "15 or more" aug swaps (the list
  stops at 15); a missing worn haste item is named, weighed by class.
- **#mystats waits for the fight to end** (it changes the target for a few
  seconds - a healer must not lose its target).
- **Starting over** puts back only what is missing by default (kept copies are
  from before EQmanager's last change and can be older); "Put back all" warns
  how many are older; a running ButtonMaster or tool must be stopped first.
- The scan (version 5) saves every worn and wearable bag item in full, and the
  gear's regen and mod totals.

## What changed in 1.14

- **#mystats into the Toons tab**: Toons > #mystats > **Get #mystats for
  <toon>** runs on that toon (any toon): it targets itself, says #mystats,
  takes the readout off the chat (or reads the chat window itself if lines
  went missing), does the same for its pet, puts its target back, and the
  table shows here a few seconds later (lua\EQmanager\mystats.lua; saved in
  Scans\mystats). "Everything that came back" shows the raw lines.
- **Suggestions**: Toons > Suggestions for each toon (spend AA points, a
  resist far below the others, stats over the cap, haste behind the group,
  empty augment slots, upgrades and aug swaps in bags, ini lines that never
  fired, skills to raise, scans to redo), each with why and "Show me"; the
  best ones across your crew on Home.
- **Home > Start here**: a checklist for someone new that ticks itself;
  **Starting over** - for an advanced character whose setup was lost: put back
  E3 inis, hotkeys/socials/window layouts, ButtonMaster, start-at-login lines
  and Lua tools from their captures (what is there is saved first), then the
  rebuild steps; **Where things are** (every tab); **Words you'll see**.
- **Customize**: each part's colour has its own colour picker (Look & feel),
  saved in your looks; Home has "Customize Home" (group panel, suggestions,
  ideas, how many, what EQmanager found).
- Captures now note where each file came from, so a tool can be put back.

## What changed in 1.13

You picked **Bold**: it is your look now, and it got more colour:
- **Each part in its own colour**: Home blue, Troubleshoot red, Play green,
  DPS orange, Toons purple, Inventory gold, E3 teal, Hotkeys pink, UI cyan,
  Tools steel, Files brown, Help lime, Setup slate - on its tab, and on the
  buttons, headers, ticks and headings inside it.
- **Status chips** in the banner, in colour, each one a button: your toon
  (class colour and icon), the network, E3 (green, amber or grey), DPS and Bot
  watcher, and what Troubleshoot found ("3 to fix") - click to go there.
  Troubleshoot now checks by itself every 5 minutes for that chip.
- A **band of the parts' colours** under the big banner.
- **Your group on Home**: each toon in its class colour and icon, with live HP
  (green, orange, red), mana and endurance bars; click a name to target it.
- **Class colours and icons** on the toon buttons in Toons and Inventory.
- Thicker bars in Bold.
- **More options** in Setup > Look & feel: your own colour (a colour picker),
  8 backgrounds (Night, Midnight blue, Charcoal, Plum, Forest, Ember, Black),
  heading colour (each part's, the main colour, green, gold, white), a glowing
  window border, bar thickness, chips on or off, the group panel on or off,
  and **three slots to save your own looks** and use them again.

## What changed in 1.12.4

- DPS and Bot watcher's window no longer saves its size while collapsed to
  its title bar (your file showed it saved at height 22, after the screen went
  from 1366x768 to 1920x1080), and never places itself smaller than 120 x 60.

## What changed in 1.12.3

From your first real scans:
- **Gear totals are right**: an item's own numbers leave its augments out, and
  items plus augments match MacroQuest's own HP and mana bonus totals.
- **#mystats** shows your target when it is your pet, and for yourself the
  server answers in a popup (only its first line reached chat). The scan now
  targets the toon itself, reads the popup (and saves which window it was),
  then also takes the pet's readout, and puts the target back. E3's own echo
  lines are left out.
- **Toons > #mystats** is a table: each stat in each line, its value and what
  it means; the pet has its own table.

## What changed in 1.12.2

From your first Troubleshoot file (207 problems, nearly all EQmanager's own mistakes):
- **E3 inis** in Troubleshoot: only your roster's toons by default (your E3
  folder also holds another player's team's and other players' inis - tick "Also check
  inis of toons not in my roster" to see theirs), and the same finding on
  several lines is one problem with a count.
- Tags used in many working inis are known now: AfterCastDelay,
  AfterCastCompletedDelay, AfterEventDelay, RecastDelay, ExcludedClasses,
  TriggerSpell (what each does exactly is marked "check this").
- A section in an ini twice is a note now, not a warning (many working inis have it).
- Settings files saved as a bare table (Turbo's) are not called broken.
- **ButtonMaster buttons on EQBC**: "Switch them to E3" changes /bcaa // to
  /e3bcaa / (stop, save with a backup, start).
- Troubleshoot reads each toon's bot watcher flags, and a live file that stops
  updating while a session runs.
- **Toons > Bot watcher**: each toon's bot watcher file - worn gear, possible
  upgrades, better aug swaps, every disc, what each ini line does, ini lines
  not used yet, flags. Toons with only a bot watcher file show too, and AA
  points come from it when a scan has none.

## What changed in 1.12.1

From checking 1.12's numbers (validate-data):
- A stat over its cap no longer draws longer than its total: the points that
  do not count show in red ("35 over the cap"), and the table says the same
  instead of a negative number.
- The weakest resist is red only when it is clearly lower (10% or more below
  the highest); otherwise it says they are all within 10% of each other.
- #mystats keeps only lines that look like the stats readout, not chat or
  combat that arrived in the same 3 seconds.
- Troubleshoot names only real toons as not reporting.
- The scan also saves each worn item's own numbers and its augments', to
  settle whether gear is counted twice.

## What changed in 1.12

Bars that show the numbers at a glance (chart rules: bars start at zero,
colours mean something and are colourblind-safe, and the number is always
written on the bar too):
- **Toons > Stats**: where each stat comes from - naked base (grey), gear
  (blue), buffs and AAs (orange) - all on one scale so the stats compare;
  **resists, weakest first**, the weakest in red.
- **Toons > AAs**: points spent and unspent as one bar.
- **Toons > Skills**: each skill against its cap, the ones still to raise
  first (orange), maxed ones green.
- **Troubleshoot**: everything found in one bar - red to fix, orange worth a
  look, blue for your information.
- A drawing of the three looks side by side (eqmanager-looks-preview.png) to
  pick from.

## What changed in 1.11

- **Troubleshoot** (top row): every problem EQmanager can find, in one list -
  each toon's E3 ini check, bots not reporting, red text the MacroQuest
  windows showed, conflicts between the Lua tools you run (the old DPS and Bot
  watcher beside the new one, two copies of one tool, a tool whose folder says
  it must not run beside another), E3 not answering, ButtonMaster buttons and
  hotkeys that use EQBC when EQBC is not loaded, settings files that will not
  load, missing folders, stray files (ini copies, files saved under a corpse's
  name), the dump folder, old scans. Each says what it means; where a fix is
  safe there is a button (stray files move to `Backups\Stray files`, nothing is
  deleted). **Write the file for the AI** puts it all in one file to upload.
- **Toons** (top row): each toon's stats - now (buffs in), naked base, from
  gear (augments too), without buffs, and buffs and AAs - with heroic stats,
  resists, HP, mana, endurance, haste, regen and every bonus, each explained
  (hover a name); its **#mystats** explained line by line (AC and attack only
  show there); AA points spent and unspent and every AA bought (rank of max,
  reuse, cast, duration, what it does); every spell and disc (level, cost,
  cast, recast, duration, target, school); skills with caps; clickies (cast,
  recast, timer group, ready in); buffs and songs with time left. Search and
  sort by level.
- The **scan** collects all of that (it sends `/say #mystats` and keeps the
  answer for 3 seconds; Toons can turn that off). Scan every toon again.
- **Burns**: your own burns go to the whole group (`/e3bcga /e3burns <name>`
  with E3 - your social uses `/bcga`, but EQBC is not loaded on the desktop);
  the command and "to the whole group" can be changed.
- **E3 inis check**: `Ifs|A,B,C` is now checked name by name (it warned about
  lists before).

## What changed in 1.10

- **Three looks** (Setup > **Look & feel**, or the banner's **Look:** button to
  try them in turn): **Clean** (the 1.8 look, now the default), **Bold** (the
  1.9 look) and **Compact** (fits the most). Tell Claude which you like.
- **Change any part of a look**: colour (8 now), text size, see-through,
  rounded corners, spacing, the banner (big, full, one line, off), icons on
  tabs, icons and colours in lists, folded explanations, open on the last tab,
  icon size for new Use bars. **Back to the look's own settings** undoes them.
- **Windows that start off screen come back by themselves**; **Put every
  window back on screen** (also `/eqmanager reset`) does it by hand.
- **Burns** can be edited: pick a toon and a burn (your own burns like
  5 Min Burn get a fire button too, `/e3burns <name>` - check this once).
  Each line shows what it is, its level, reuse and how long it lasts; switch
  it off or on (`;`, never deleted), move it, change it, or add one from the
  toon's own clickies, discs and spells (items get `/CastType|Item`), then
  **Also add it to** the other toons that own it. Warnings follow your burn
  rules (no disc under 65 - changeable -, only the highest rank, highest level
  first, CastType|Item on items). **Which burns are on cooldown?** is kept.

## What changed in 1.9

- **Play > Database**: every row has its icon (the game's own, from the scan)
  and its kind's colour, and three buttons beside Use:
  - **Bar** puts it on a **Use bar** (pick which at the top). Use bars are rows
    of icons you click to fire them, exactly like Use; each bar can be popped
    out (**Pop out**) to keep on screen while the main window is hidden.
    Rename a bar, pick its icon size, how many across, and reorder or remove
    icons in **Use bars**; **New bar** makes another.
  - **Hotkey** makes an EQ social that fires it the same way (one line per
    toon that owns it, up to five; more than five uses the whole crew) - it
    lands in the social you have open in Hotkeys > Socials.
  - **BM** sends it to Hotkeys > ButtonMaster as a new button.
- **Favorites** knows **TurboGear** and **TurboWares** (seen running in your
  captures), every tool has its icon, and each says plainly whether it is
  **better kept separate** (and why) or **good to build in**. Captures shows
  the same next to each tool.
- The scan saves the icons of clickies, discs and memorized spells.

## What changed in 1.8.2

From your second report and the captures:
- **Captures** skip old backups, logs and shortcuts in a tool's folder (they
  are listed instead) and add a small `<tool> - summary for the AI.txt`.
  Installed favorite tools are captured once even when not running, so
  EZInventory gets captured on the next start.
- AdventureTime's profile says what its code does with E3 inis: it reads each
  toon's [Burn] lines for its burn check and never writes E3 inis.

## What changed in 1.8.1

- **Starts at login: On / Off** on every Lua tool and Favorites card.

## What changed in 1.8

- **DPS and Bot watcher** is built in (DPS & bots tab), started with EQmanager,
  its dumps in the dump folder (the old ones copied over once).
- New **Tools > Captures**: everything about every Lua you run, in the dump.
- The zip also holds the **AI consolidation** folder (for the AI files).

## What changed in 1.7

- New **Inventory** tab (EZInventory's idea, built into EQmanager).
- The scan also saves the whole inventory with icons.
- Long explanations fold behind a click (**Details** shows them all).
- Text one step bigger; icons on every tab; a banner; rounder look.

## What changed in 1.6.1

From your first report from the game:
- **ButtonMaster**: your file's toon names read "Project Lazarus_<Toon>", and
  ButtonMaster's /btncopy splits that at the space, so **Copy to this toon**
  now copies the bars in the file itself (stop, save, start, with a backup).
  Sets with an empty slot (your Movement set keeps Stop Nav in slot 2) show
  every slot, and new buttons go after the last one.
- **E3 inis**: copies like `<Toon>_Lazarus (2).ini` and other files like
  `..._UI.ini` are listed after your toons, marked, and never offered a
  reload. Setup finds the `_Lazarus` ending even with them in the folder.
- **Favorites**: AdventureTime's and Turbo's real settings files (in Config),
  Turbo's tracking commands, and EZInventory's commands.
- **Dump folder**: a warning when it is the top of OneDrive, your user folder
  or a drive.
- **Report**: a new **Odd files** part (settings saved under a corpse's name,
  E3 ini copies), and extra checks skip tools that are not installed.

## What changed in 1.6

From reading AdventureTime, Turbo, ButtonMaster, EZInventory, Lazcraft and LRA:
- New **Tools > Favorites** (above), and Lua tools shows what a known tool is
  and its real settings files.
- **E3 inis** locks the exact lines Turbo's setup writes ([EventRegMatches] and
  [Events] Tloot..., [Startup Commands] Turbo_..., GrpMainLooterName); explains
  [EventRegMatches] and [E3BotsPublishData (key/value)]; "Check this ini" warns
  about a section that is in the ini twice, and skips lines a tool owns; a
  section that is in the ini twice can still be opened.
- **ButtonMaster**: Run here presses through ButtonMaster when it is running
  (Lua buttons work too), Copy its hotkey, Show or hide bar N, Copy to this toon.
- Commands go through **E3, DanNet or EQBC** (Setup), and Home, Toggles and the
  Report say which, and whether E3 is running or paused here.
- A dead toon keeps its name in My group (it reads "Name's corpse").
- **Help** has Copy on every command and finds the favorite tools' commands.
- **Mini** mode.

## What changed in 1.5

- New **UI** tab: Skins (load, check, make new ones), Layouts (each toon's
  windows explained, edited and copied to other toons), EQ settings
  (eqclient.ini explained, with suggestions) and Game files (every UI and
  toon file explained, with a backup button).
- Help also covers eqclient.ini, window settings and UI tips.

## What changed in 1.4

- **E3 inis** is a full editor: sections on the left, every setting and tag
  explained, the line helper with the toon's own spells as suggestions, and
  **Check this ini**.
- New **Hotkeys** tab: Socials (make, test, copy and pop out EverQuest
  hotkeys), Hotbars, and ButtonMaster (read, run, convert, add buttons).
- New **Help** tab: every command, variable, hotkey tip and ini setting.
- **Pop out** parts of tabs into little windows.
- Scans also record each toon's spellbook.

## What changed in 1.3

- The tabs are grouped into one tidy row: Home, Play, E3 inis, Tools,
  Files, Setup.
- **Home** shows everything found, including every toon's files.
- **E3 inis**: read and change every toon's ini safely.
- **Tools**: every Lua tool's commands as buttons and its settings in an
  editor; plugins; macros.
- **Files > Locations**: every folder found by itself, typed in by hand
  when not, or searched for; folder scans offer what they find.

## What changed in 1.2

- New **Folders** tab: browse, scan folders, find look-alike copies and
  duplicate names, write folder maps, compare two folders.
- The **dump folder** can be set to any folder.

## What changed in 1.1

- The window hides and closes cleanly, Setup lists the ini folder properly,
  "My group" follows your in-game group, the Database fills itself from
  scans, and Commands, Burns, Toggles, Scripts and Report were added.
