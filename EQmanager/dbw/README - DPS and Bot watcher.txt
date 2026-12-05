=============================================================================
  NOW PART OF EQMANAGER (2026-12-02)
  This script lives in lua\EQmanager\dbw and EQmanager starts it (DPS & bots tab).
  Everything it writes is in EQmanager's dump folder:
     <EQmanager dump folder>\DPS and Bot watcher\Dumps\Progressive dumps\Progressive file.txt
  The first start copies the old lua\dpsbotwatcher\Dumps over. Its settings
  (config\dpsbotwatcher.lua) and commands (/dbw, /e3watch, /dpso, /bdps) are the same.
  Where this guide says "lua\dpsbotwatcher" for the program, read "lua\EQmanager\dbw".

=============================================================================
  DPS and Bot watcher  -  the DPS overlay, the bot watcher (e3watch) and the
  toon dumps (claudedump) in ONE script for MacroQuest      version DBW 2026.12.01.1
=============================================================================

WHAT IT IS
One folder, one command. On your driver (Tankard):
    /lua run dpsbotwatcher
and everything starts by itself:
  - the DPS window (what the DPS overlay was), reading Tankard's log;
  - the bot watcher (what e3watch was) here and on every other toon of the
    group (it runs as  /lua run EQmanager/dbw/watch  on each toon, so a problem
    in one part never freezes the other);
  - a dump of every toon (what claudedump was): gems, spell book, discs, AAs,
    every item with an effect, buffs, songs - and new: each clicky's cast time,
    recast and timer group, stats and pet. Written when the bot watcher starts
    on a toon and every 30 minutes.
Stop it with  /dbw stop  (or the window's "Stop on all toons"): the bot
watchers stop everywhere and the last reports are written.

BEFORE THE FIRST RUN (once)
  1. Stop the old scripts:   /lua stop dpsoverlay     /e3bcaa /lua stop e3watch
                             /e3bcaa /lua stop dpsoverlay   (helpers on bots)
  2. Copy the "dpsbotwatcher" folder into your MacroQuest lua folder:
       C:\EQ\E3NextAndMQNextBinary-main\E3NextAndMQNextBinary-main\lua\dpsbotwatcher\init.lua
  3. You can then delete the old  lua\dpsoverlay\,  lua\e3watch\  and  lua\claudedump
     folders (your pets and settings carry over to the new script by themselves).

WHERE EVERYTHING GOES: ONE RUNNING FILE
  <EQmanager dump folder>\DPS and Bot watcher\Dumps\Progressive dumps\Progressive file.txt     <- the one file to upload
It holds EVERY session so far and the one being played, and it is rewritten
every 5 minutes, when you press "Dump session" (/dbw dump) and when the script
stops: everything that was in it, plus everything since. If you go link-dead
or the game crashes, you lose at most 5 minutes: the next start finishes the
cut-off session from the running file itself.
  <EQmanager dump folder>\DPS and Bot watcher\Dumps\ only holds working files that are overwritten, never
piled up: the bot watcher report (every minute), one dump per toon (every 30
minutes) and the bot watcher's parts. They go into the running file every 5
minutes, and when the script starts they are folded in and cleared.

WHAT THE RUNNING FILE HOLDS
  - every session (date, length, fights, dps, damage, deaths, zones); the one
    being played is marked
  - all sessions added up, this one included: each toon (damage by ability,
    heals by spell, damage taken, defence, HP and mana lows, deaths) and each
    mob (its attacks and spells, who it hit, what it cast and whether anyone
    interrupted it, rampages, enrage, speech, who it killed)
  - every death (with its last-20-seconds summary) and every fight, dated
  - what changed, dated: gear in each slot, AAs and their ranks, discs, spells,
    gems, skill-ups (from the toons' dumps), and every line added or removed
    in any kept file (an ini edit, a new event, a changed setting)
  - the session being played in full (session report + bot watcher report)
  - the last 3 finished sessions in full; older ones live on in the totals,
    deaths, fights and changes
  - each toon's latest dump
  - the latest copy of every file worth knowing:
      every toon's E3 ini (config\e3 Bot Inis), the E3 settings, advanced
      settings and global ifs (config\e3 Macro Inis), every MQ2Events file,
      MacroQuest.ini (plugins), MQ2Melee/MQ2Nav/MQ2DanNet/MQ2AutoLoot settings,
      this script's settings, the EQ client's eqclient.ini (chat filters and
      options), and each toon's own EQ client files: <toon>_<server>.ini
      (hotkeys, socials, key maps) and UI_<toon>_<server>.ini (windows)
  - MQ2Nav maps: every zone that has one, and the zones you played without one
  - saved fight details
  - a DATA block at the end: the numbers for the script (do not edit)
  Any line in a kept file that holds a password is saved as "(hidden)".

EACH TOON'S DUMP (written by the bot watcher on that toon)
  gems (with level, mana, cast time, recast, target), spell book, discs, AAs
  (rank, effect, reuse), every item with an effect (click, worn, focus), each
  clicky's cast time, recast and timer group (items in one group block each
  other), what is equipped (stats and augs), everything in the bags and the
  bank, skills, buffs and songs with time left, stats, resists, level,
  experience, AA points, money and crystals, the group and its roles,
  MacroQuest's build, the plugins loaded and the Lua scripts running,
  location, and the pet with its buffs.

WHAT TO UPLOAD TO CLAUDE
  Progressive file.txt. That's all: everything is in it.

COMMANDS (also /dpso, when the old overlay is not running)
  /dbw dump        write the running file now (the "Dump session" button)
  /dbw stop        stop everything here and on the group
  /e3watch gui     show or hide the bot watcher window (the "Bot watcher" button)
  /dbw help        every other command (the DPS window's, below)

-----------------------------------------------------------------------------
PART 2: THE DPS WINDOW IN DETAIL (what was the DPS overlay)
-----------------------------------------------------------------------------
=============================================================================
  DPS and Bot watcher  -  a small real-time DPS window for EverQuest (MacroQuest Lua)
  Version 2026.11.30.2   (formerly "basicdps")
=============================================================================

It reads your EverQuest log and shows, for every toon in your group, how much
damage it is doing right now (Live) and over the whole fight (Avg). It works
on its own: dpsparser is not needed and is left alone.


-----------------------------------------------------------------------------
1. INSTALL
-----------------------------------------------------------------------------
 1. In the game, stop the old version if it is running:
       /lua stop basicdps        (its old name)   or   /lua stop dpsbotwatcher
 2. Open your MacroQuest lua folder:
       C:\EQ\E3NextAndMQNextBinary-main\E3NextAndMQNextBinary-main\lua
 3. Copy the "dpsbotwatcher" folder from this zip into it (replacing an older
    dpsbotwatcher folder). You should end up with  lua\dpsbotwatcher\init.lua
    (NOT lua\dpsbotwatcher\dpsbotwatcher\init.lua - a folder inside a folder runs
    the old files). It holds 13 .lua files, this readme, "fight details" and "Dumps".
 4. In the game:   /lua run dpsbotwatcher
 5. The MacroQuest window should say
       [DPS and Bot watcher] started (version 2026.11.30.2)
    If it shows an older version, step 3 did not replace the old files.
 Coming from basicdps: your settings carry over by themselves. Once DPS
 overlay runs, you can delete the old  lua\basicdps  folder (move any saved
 fight details out of  lua\basicdps\fight details  first if you want them).
 The old command /bdps still works, so hotkeys and EZburns keep working.

It finds your log file and turns logging on (/log on) by itself.
Your bots use the same lua folder, so nothing needs copying to them when all
your toons share one MacroQuest folder.


-----------------------------------------------------------------------------
2. START AND STOP
-----------------------------------------------------------------------------
  /lua run dpsbotwatcher      start it (on your main toon)
  /dbw stop             stop it here
  /dbw stopall          stop it on every toon of the group, then here
                         (or the "Stop on all toons" button: press it twice)
  /dbw                  show or hide the window

Every start opens the window with "Hide the bloat" ticked (only the DPS
meters) and the burn bars off.


-----------------------------------------------------------------------------
3. THE WINDOW
-----------------------------------------------------------------------------
"Hide the bloat" (top left)
  Ticked:   only the DPS meters and this box.
  Unticked: all the buttons, boxes and options below come back.

The meters (one line each):
  Group     your whole group's DPS (Unknown included); its total damage
            is at the right end of the bar
  Raid      the whole raid, shown by itself when you are in a raid
  <toon>    each toon, in its class colour, with its share of the group's
            damage at the right end of its bar
  Unknown   damage the Lua could not put to an owner (see section 5)
  Mob damage    the damage ALL the mobs did to your group (and its pets),
            as one bar; its length compares it with your group's damage
  <boss> (boss) one bar for each boss of the fight: its damage to your
            group (section 6 says how a boss is recognised)
Hover over a bar for its numbers: damage, DPS, hits, crit % and biggest hit.
Columns:
  Live      DPS over the last few seconds ("-" between fights)
  Avg       DPS over the whole fight so far
The title bar shows the fight's clock (and how many mobs), so you can read it
even with the bloat hidden.
Between fights the last fight stays on screen, dimmed, until the next starts.
A fight lasts until nothing has been hit for 12 seconds: chain-pulled mobs
count as one fight, and kills do not end it.

The top row (with "Hide the bloat" unticked):
  Options            the settings (section 4)
  Per mob            ticked: only the mob you target (or the last one hit)
                     unticked: every mob until combat ends
  List unknown       the list of Unknown damage (section 5)
  Fight detail       each toon and every ability it used (section 6)
  Stop on all toons  stops the script everywhere; press twice (the first
                     press only asks)
  Helpers (?)        background helpers on your bots (section 8); hover (?)
  Burn bars          show or hide the fire bars (section 7)

Move the window by its title bar and size it by its corner; it remembers
where it was. If it ever ends up off screen:  /dbw reset


-----------------------------------------------------------------------------
4. OPTIONS
-----------------------------------------------------------------------------
Display
  Bars and order       sort and size the bars by Live or by Avg
  Rows                 how many toon lines to show
  Live seconds         how many seconds "Live" covers (default 10)
  Opacity              how see-through the window is
  Bar brightness       how bright the class colours of the bars are
  Bars, Title bar, Lock
  Save every fight (kept 24 hours)   the autosaves (section 6)
  Mob damage bar / A bar for each boss   show or hide those bars
Counting
  Whose damage         Group (and raid) / Everyone
  Pets under owner     a pet's damage counts for its owner
  Own time             each toon's Avg over the time it was fighting
  Raid members outside my group   in a raid, a line for each of them, marked
                       * (not always accurate: their spells, pets and crits
                       may not reach your log)
Burns and chat
  Burn bars / Find burns by themselves   (section 7)
  Check damage against the chat / Burns from chat   (section 9)
  Clear fights         forget all fights


-----------------------------------------------------------------------------
5. UNKNOWN DAMAGE
-----------------------------------------------------------------------------
"Unknown" holds damage with no owner the Lua could find: spell damage where
the log names no caster ("a mob was hit by non-melee for ..."), and pets or
names the game could not find. It counts toward the Group bar.

"List unknown" opens a list of where it came from in this fight (it starts
over each fight), coloured with the Lua's best guess:
  orange   probably someone OUTSIDE your group
  yellow   not found by the game: a pet that is gone, or someone out of range
  green    a pet or merc whose owner the game could not tell
  grey     spell damage with no caster named
For each source the list also shows (press - / + to fold it):
  Best guess   whose it probably is, and why:
                 - spell damage with no caster named that comes in the same
                   second a mob hits one of you: that toon's DAMAGE SHIELD
                 - other spell damage with no caster named: the member who
                   began casting a spell right before most of those hits
                   (needs other players' cast messages in your chat filters)
                 - a pet: a group member who plays a pet class and has no pet
                   up right now, or the owner it had in an earlier session
                 - a name the game showed as a player outside your group
               green = fairly sure, yellow = a weaker guess
  Seen         from when to when, and which mobs it hit
  As           how it hit (melee, a spell, ...)
  Amounts      the amounts it hit for (a damage shield hits for the same
               amount every time)
  In the same second a mob hit one of you   who the mob had just hit
  What the log said   the last lines themselves ("(chat)" = from the chat)
The guessed toon's button says "(guess)". /dbw check lists the guesses too.

Is it a damage shield? When most no-caster hits come in the same second a mob
hit one of your toons, for the same amount each time, the list says so and
offers "Yes, it is <toon>'s damage shield". Pressing it moves those hits to
that toon as "Damage Shield" and, from then on, counts every such hit for
whoever the mob just hit (Options > Counting > "Count damage shields for the
toon that was hit", or /dbw ds, turns that on and off).
To check by hand: a training dummy never hits back, so a damage shield never
fires on one - if the unknown spell damage also shows up on a dummy, it is
not a damage shield. Or click the damage-shield buff off the tank for one
fight: if the unknown damage stops, that was it.
Press a toon's name beside a line to give that damage to the toon: it moves
now, and that source counts for the toon from then on. Your choices are kept
and listed at the bottom of the window ("forget" undoes one).
Careful with the grey line: giving it to a toon sends ALL such spell damage
to that toon from then on.

Pets of your group are noted while they are up, so their damage keeps its
owner after they are gone. A pet that calls you "Master" is your pet.


-----------------------------------------------------------------------------
6. FIGHT DETAIL
-----------------------------------------------------------------------------
"Fight detail" (or /dbw detail) opens a window with every toon of the fight
(or of the one mob with "Per mob"), biggest first.
  Fight              which fight: the one going on now (the first in the
                     list, it follows new fights) or one of the last ones
                     kept in memory. Older fights are in the autosaves.
  Show               which mobs: All mobs (the default), Bosses (every boss
                     together), or one mob by name - to look at the battle
                     with one mob or one boss. It starts over at All mobs
                     with every new fight.
Each toon shows:
  total, DPS, share of the group, hits, crit %, biggest hit, time active,
  and under it every ability: damage, %, hits, average, biggest, crit %.
  Healing (toons that healed): healed, HPS, heals, biggest heal, who was
    healed, and (opened up) each heal spell: healed, %, heals, avg, max.
  Casting: how often its spells were interrupted, and why -
      on purpose    E3 (or you) stopped it: a line with "interrupt" or
                    "stopcast" in that toon's MacroQuest window just before
      stunned       a stun just before, or the game says it is stunned
      moving        it was moving
      hit or other  anything else (usually being hit)
    - and how often they fizzled. Under it, WHICH spells: "Interrupted: Light
    of Piety 2 (1 moving, 1 hit or other); Fizzled: Ward of Tunare 1", and
    with the toon opened up a table: each spell, how often it was
    interrupted or fizzled, why, and when. (The spell is the toon's last cast
    before it: your own "You begin casting ...", another toon's "... begins
    to cast a spell. <Spell>" in your log, or what its helper saw.)
    The cause is known for your own toon; for
    a bot only its helper can tell (tick "Helpers"), otherwise it says
    "cause unknown". Healing and casting are always for the whole fight.
  - / +              fold or unfold a toon's abilities (Open all / Close all)
  Minimize           one line: the fight and the group's numbers
  Maximize           fills the game window
  Restore            back to where it was and its size
  Save               saves what it shows to a text file in
                         lua\dpsbotwatcher\fight details\manual saves\
                     named with the date and time it was saved, e.g.
                         2026-11-23 18-42-05  a moss snake.txt
                     These stay until you delete them.
At the bottom: the mobs' damage to you, as ONE line for all of them (or the
bosses, or the one mob chosen in Show). Press + on it to inspect each mob:
its damage, DPS, hits, crit % and biggest hit, WHO it hit (how much, biggest
hit on each toon) and its attacks (melee, spells, DoTs). "mark as boss" /
"not a boss" beside a mob sets it yourself (kept for next time).
Bosses: a mob is a boss when the game calls it "named" (the same test E3's
IsNamed uses: a name without "a", "an" or "the" in front), or when you
marked it so.
Problems: the red text in the MacroQuest windows during the fight - E3's
"Need a target to 5 Min Burn", "Can't cast ... stacking issues", script
errors - counted and sorted, most frequent first, with
the toon it was about ("<Healy> ..." is Healy's; anything else in your MQ
window is your main toon's; with "Helpers" ticked each bot's own red text is
counted for that bot). Numbers do not split them: "... in 15 seconds" and
"... in 12 seconds" are one kind. E3's red "DAMAGE! for ... damage from ..."
alerts are NOT counted as problems; to leave out more red lines:
/dbw ignore <words>. Folded it shows the total and the top
three; + shows them all. /dbw check lists them too.
(If this MacroQuest ever hands the lines over without their colours, E3 lines
with problem words - need a target, can't cast, out of range, ... - are
used instead; /dbw check says so.)
Every fight is also saved BY ITSELF when it ends (and a fight still going when
the script stops), to
    lua\dpsbotwatcher\fight details\autosaves (last 24 hours)\
named with the time the fight started - the whole fight: every toon, every
mob opened up, healing, casting and problems. Autosaves older than 24 hours
are deleted by themselves (when the script starts and after each fight);
move one to "manual saves" to keep it. Turn it off: Options > Display >
"Save every fight (kept 24 hours)".

THE WHOLE SESSION IN ONE FILE ("Dump session" button, or /dbw dump)
The window keeps only the last 10 fights, but the script remembers the whole
session. The "Dump session" button (next to "Hide the bloat", always shown)
writes all of it to ONE file to upload to Claude:
    <EQmanager dump folder>\DPS and Bot watcher\Dumps\<date time>  session <toon>.txt
It holds:
  - the day: time played, zones, fights, group damage, damage taken, deaths
  - each toon: damage by ability (hits, average, biggest, crits), healing by
    spell and on whom, damage taken and from which mobs, how often mobs hit,
    missed, or were dodged, parried, riposted or blocked, casts seen,
    interrupts, fizzles, resisted spells, and each death
  - every mob met: how often, how long it took to kill, its damage to you by
    attack and spell, who it hit, every spell it cast (and whether anyone
    interrupted it, and whether it did damage), its rampages, flurries and
    enrage, what it said or shouted, and which toons it killed
  - the 20 seconds before each death
  - every fight in one line each, and the burns
  - the red-text problems and the ini check findings of the whole session
  - PARSER COVERAGE: every line it did NOT understand, counted (numbers shown
    as #). Lines that look like damage are formats to add; other lines seen
    during fights are often a boss's emotes - what a Lua or an MQ2Events
    trigger can react to.
It is also written by itself: "current session <toon>.txt" every 5 minutes
(so a crash loses at most 5 minutes) and when the script stops, plus a dated
copy when the script stops after any fighting.
2026.11.30.2 (from the first real session dump): "A vault sentry hits YOU" and
"a vault sentry" are now one mob (EverQuest capitalises the article at the
start of a line); spell messages in front of damage you take ("You shriek as
your bones are ablaze.  You have taken ...") count as damage taken, no longer
as a mob; runes (Spellshield), heals with no healer named and divine saves
("The gods have healed you") are read; each death shows the damage taken and
healing received in its last 20 seconds, by source and by 4 seconds; pets'
rampages, corpses, coin, experience and item flavour lines are left out.
Ini check (this battle): each toon's E3 ini (Config\e3 Bot Inis\<Name>_
<server>.ini) checked against what happened in the battle, with a
description, a suggestion and the ini line for each finding:
  - lines that were never used (plain lines, item clickies, lines waiting
    for a gem, and lines whose condition never fired - with that condition)
  - spells that kept being interrupted (why, and what to change: HealPct,
    /NoInterrupt, a not-moving condition) or fizzled
  - red-text problems that point at a line: "Can't cast X on Y ... stacking
    issues with Z" gives the exact fixed line with Z added to its CheckFor;
    out of mana, out of range, a burn called without a target
  - two combat spells sharing one gem (E3 re-memorizes between them)
  - a toon that is not the tank taking a big share of the mobs' hits
Problems first, then things to check, then ideas. With "Helpers" ticked each
bot reads its OWN ini and also tells what its items cast and what is in its
gems (better results); without, the inis are read from the shared Config
folder. Your own toon (played by hand) only gets ideas.
It starts over when a new fight begins. /dbw save also saves it (with the
mob part, every mob opened up, and the problems).


-----------------------------------------------------------------------------
7. BURN BARS
-----------------------------------------------------------------------------
When a burn starts, each toon and the Group bar get fire bars: one for every
30 seconds, up to 6 bars (3 minutes). Each shows the DPS in its 30 seconds
(Live column) and the average since the burn began (Avg column). When its 30
seconds are over it freezes and the next one starts. They clear when a new
fight starts. They show with "Per mob" unticked and "Burn bars" ticked (off
at every start; burns are still tracked while they are hidden).

A burn is found
  - by E3's burn call in the MacroQuest window:
        command received:/e3burns "5 Min Burn"   (any of your burn names)
    ("Need a target to ...", "disabling Burn" and "Not assisting" are
    ignored; a call with no fight running does nothing)
  - by itself, when your group's DPS jumps to 1.6x its fight average for a
    few seconds (turn off: Options > Find burns by themselves)
  - with  /dbw burn  (EZburns or a hotkey can send it)
Add your own trigger words:  /dbw burnword <words>
/dbw check shows the last burn calls seen and what was done with each.


-----------------------------------------------------------------------------
8. HELPERS (for missing bot damage)
-----------------------------------------------------------------------------
Tick "Helpers" if you think some of your bots' damage is missing. A helper
then starts on every bot in your group (/lua run EQmanager/dbw helper, sent with
DanNet, else E3's /e3bct, else EQBC). It has no window. It turns the bot's
log on, reads it, listens to its chat and MacroQuest window, and sends the
damage done by that bot and its pet to your window, where every hit is
checked against your own log:
  - in your log under the bot     counted once
  - in your log under Unknown     moved to the bot (its pet's name learned)
  - not in your log at all        added to the bot (after 5 seconds)
  - in your log later after all   not counted twice
Untick it to stop the helpers. The bots are only checked when the script
starts and when you tick or untick the box - never on a timer. A bot that
joins the group later: untick and tick the box.
A helper stops when told to (unticking, /dbw stopall, or closing your
window), when no window answered it within 2 minutes, or when your main toon
has been out of the zone for 2 minutes.
If damage still seems missing with helpers on, check the bots' chat filters.


-----------------------------------------------------------------------------
9. THE CHAT CHECK
-----------------------------------------------------------------------------
Every damage line your chat window shows is compared with your log. A line
the log never had (after 4 seconds) is added from the chat; if the log copy
turns up later it is not counted twice. Options and /dbw check show how
many lines matched, were added, or were only in the log.
Turn it off: Options > Check damage against the chat, or /dbw chatcheck.


-----------------------------------------------------------------------------
10. ALL COMMANDS
-----------------------------------------------------------------------------
  /dbw                    show or hide the window
  /dbw bloat              hide the bloat (only the meters) / show everything
  /dbw live | fight       sort and size the bars by Live or by Avg
  /dbw group | all        count your group (and raid), or everyone
  /dbw mob | combat       per mob (your target), or every mob of the fight
  /dbw raid               in a raid: show raid members outside your group
  /dbw unknown            open or close the list of unknown damage
  /dbw detail             open or close the fight detail
  /dbw detail max|min|normal   maximize, minimize or restore it
  /dbw save               save the fight detail (dated file)
  /dbw dump               write the WHOLE session to one file to upload
                           (<EQmanager dump folder>\DPS and Bot watcher\Dumps\)
  /dbw burn               start the burn bars now
  /dbw burnbars           show or hide the burn bars
  /dbw burnword <words>   also start the burn bars on these words
  /dbw helpers            start or stop the helpers on your bots
  /dbw chatcheck          compare damage in the chat with the log (on/off)
  /dbw ds                 count damage shields for the toon that was hit
  /dbw ignore <words>     red lines with these words are not problems
  /dbw report [g|rs|say]  put the last fight in chat (default group chat)
  /dbw check              what went to Unknown, and what was NOT counted
  /dbw clear              forget the fights
  /dbw reset              put the window back at the top left
  /dbw log <full path>    use this log file (if it is not found by itself)
  /dbw stop               stop the script here
  /dbw stopall            stop it on every toon of the group, then here
  /dbw help               this list in the game
  (every /dbw command also works as /bdps, the old name)


-----------------------------------------------------------------------------
11. IF SOMETHING LOOKS WRONG
-----------------------------------------------------------------------------
Someone's damage seems missing
  EverQuest writes to the log only what your chat window shows. In the
  Options window's chat filters, show your own spells, damage over time,
  damage shields, pet hits, critical hits and other players' hits - on the
  bots too. Then type /dbw check: it lists what went to Unknown, what was
  outside your group, and any lines it could not read. Still missing: tick
  "Helpers". The session dump's PARSER COVERAGE part lists every line that
  was not understood: upload it to Claude to get those formats added.
"Log file not found"
  Type /log on, or give the path:
      /dbw log C:\EQ\Project Lazarus\Logs\eqlog_Tankard_Project Lazarus.txt
A red "Window problem" line in the window
  Something could not be drawn. Send a screenshot of that line; the other
  bars keep working meanwhile.
The window is gone or off screen
  /dbw  shows it again;  /dbw reset  puts it at the top left.
New buttons or commands are missing
  You are running an older version: see INSTALL, step 3 and 5.


-----------------------------------------------------------------------------
12. FILES
-----------------------------------------------------------------------------
  lua\dpsbotwatcher\                 the script
  lua\dpsbotwatcher\fight details\manual saves\               fight details you
                                                       saved (kept)
  lua\dpsbotwatcher\fight details\autosaves (last 24 hours)\  every fight (24 h)
  <EQmanager dump folder>\DPS and Bot watcher\Dumps\  the whole session, to upload to Claude
                                  ("Dump session"; "current session" is
                                  rewritten every 5 minutes)
  config\dpsbotwatcher.lua           your settings (written only when you change
                                  one or move the window - never on a timer)
