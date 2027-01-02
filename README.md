<div align="center">

# EQmanager

<a href="https://github.com/illushan/EQmanager/releases/latest"><img src="https://img.shields.io/github/v/release/illushan/EQmanager?style=for-the-badge&label=CLICK%20HERE%20TO%20DOWNLOAD&color=2ea44f&labelColor=1f6feb" alt="Click here to download the latest version of EQmanager" height="60"></a>

</div>

> [!IMPORTANT]
> **Download EQmanager with the button above, not from the file list.**
> On the page that opens, look under **Assets** and click the file named **EQmanager-** with the version number, ending in **.zip**.
> The green *Code* button and the folders on this page give you a very old version.

**One window that runs your whole EverQuest box crew.**
For MacroQuest with E3Next. Made and tested on Project Lazarus; most of it works on any E3Next setup.

Instead of juggling a dozen Lua tools, you get one place for your crew: a control panel, burns and toggles, gear and bags, DPS and bot watching, E3 ini help, maps, hotkeys and troubleshooting.

## What's new

<!-- NEW: made by tests/make_readme.lua, do not write here -->
Newest version: **4.77** (2027-01-02)

**4.77, RESUME, and vaults the simple way**

- Home > Next session: RESUME, PAUSE and TRY THIS STEP AGAIN stand above the list. What stops says why, keeps what is done, and goes on with what is left. It survives a reload.
- A second press waits in a line. Price checks and the like make way for a button.
- Bank vaults: get what is missing (hammer, file, ore, from whoever has it), make, hand over, bank. Nothing is sorted and nothing goes to the mule any more: that had taken the hammer away from the next job.
- Measure the Avarice charms: what each one really gives with the platinum its toon has.

Before that:

- **4.76:** better gear goes on with one button
- **4.75:** old gear
- **4.74:** Next session is a list now
- **4.73:** the other computer cannot get stuck any more
- **4.72:** bank vaults for both computers
<!-- end of NEW -->

## Install

1. **[Download the latest version](https://github.com/illushan/EQmanager/releases/latest)**: under **Assets**, click `EQmanager-<version>.zip`.
2. If you already have a `lua\EQmanager` folder, stop it in game with `/lua stop EQmanager` and delete the old folder.
3. Unzip, and copy the `EQmanager` folder into MacroQuest's `lua` folder, so you have `<MacroQuest>\lua\EQmanager\init.lua`.
4. In game, on the toon you drive from: `/lua run EQmanager`

The setup helps you find your E3 ini folder, your group and your server. Your settings and dumps are kept in `<MacroQuest Config>\EQmanager`, outside the program folder.

**You need:** MacroQuest with Lua, E3Next, and MQ2Nav for anything that walks. LazCraft is optional: with it, bags are sorted by tradeskill.

| Command | What it does |
|---|---|
| `/lua run EQmanager` | start |
| `/eqmanager` | show or hide the window |
| `/eqmanager reset` | bring lost windows back onto the screen |
| `/lua stop EQmanager` | stop |

**How do I use it?** All directions are [further down on this page](#directions). In the game, open **Help > Instructions**: the same text, with a search.

## What it does

**Drive everyone from one toon**
- **Control panel:** move, follow, assist, port, groups, burns, a ready check, and your own buttons.
- **Fail-safes:** STOP stops every toon. Fix clears stuck windows and cursors, then goes on where everyone stands.

**Epics**
- **Every class, from Pre-1.5 to 2.75:** the steps one by one, with what each needs. For most classes the 1.0 as well.
- **It does the steps for you:** goes there with your group, talks, hands in, buys, combines and fights. One step at a time, or on by itself.
- **Every toon loots his own epic pieces:** with TurboLoot, a piece stays in the corpse for the toon who needs it, and is never sold while he still needs it.
- **Your own toons first, then the Bazaar:** before anything is farmed, it looks whether another toon can give it, or whether it is for sale. It shows the subtotal and buys only when you say so.
- **It hunts the right mob:** it knows who drops a piece and how often, and goes for the best one.
- **No wrong looter:** TurboLoot stops on the whole group while you fight a mob that has your piece. Only the toon who needs it opens the corpse.
- **It learns from you:** do a step by hand, and it notices what you got, goes on with the right step, and remembers how you did it.
- **It asks when it matters:** before a dangerous zone, a boss or a big payment. Then you say go, or do that step yourself.

**Runs**
- **The Citadel of Anguish:** boss by boss, with the plan for each. New and not tried yet. The way in and the last two bosses are still yours.
- **A timer and records:** every run is timed against your best one. Fastest run and most damage a second are kept.
- **Build your own run:** press a button, do something once, and EQmanager makes a run of it. After each try it asks what to do better, and your AI can help.
- **Share runs:** one small text file for Discord. Take in the runs of others, and see every step before you do.
- **The group keeps up:** each toon finds his own way to the driver and looks whether he really fights. Somebody is stuck? Whoever has Call of the Hero pulls him in.
- **The Nightveil spires:** the Kaesora Library and Kaesora. EQmanager opens it, brings everybody in, and fights its way to the three named while you look on. Everybody died? They buff, go back in and go on. The library was done from beginning to end; Kaesora is not tried yet.

**Gear, bags and items**
- **Where is it:** find any item on any toon, bags and bank, even when the toon is logged off. Pick it up, or give it to another toon.
- **Organize inventory:** sorts bags and bank by kind, and inside that by armor type, tradeskill or augment type.
- **Inventory, BiS and loot** for the whole crew.
- **Food and water:** every toon keeps 1,000 of each and fills up in a safe zone. The best food of the class for toons that never use it up.
- **Who gets it:** what is left in the corpses, which toon needs it, and one click to send him. Works in raids too.
- **Gear for symbols:** hands the gear of Tacvi, Txevu and the Plane of Time to Zenma and Klorg, for every toon. Attuned things and click items in use stay. A run through Tacvi does it at the end by itself.
- **Symbols from insignias:** the other toons bring what is missing, the rest is bought, with a subtotal first, and one toon makes the symbols.
- **Run control:** pause a run, play by hand, and resume: it goes on behind what you have done.
- **Send dump to AI:** an icon on your desktop. It copies the newest dump and opens your chat, you press Ctrl+V.
- **Packs:** your AI gives you a small file, EQmanager finds it in Downloads, and you say yes or no. No new EQmanager needed.
- **A line that blinks:** when there is something to press it stands at the very top, with its button. Also when your tribute is off where you fight.
- **Two scans at the top:** one for you, one for your AI. It says when your AI wants to know something from the game.
- **Hideous Hexes:** the group goes to Hardcore Cazic Thule and makes them, each toon his own, and EQmanager gets better at it with each trip.
- **Items and stats in full:** every item with its augments, click and focus, and the stats of each toon with the caps.
- **Currencies:** what every toon has of each, and they hand them to each other by themselves.
- **Type 12 augments:** which toon has which, who needs one, and which Anguish item makes it.
- **Research Jars:** the toons that still need jars for their type 12 augments take turns by themselves, until each has 25.
- **Go get orbs:** one button, and every toon gets his own stack of Orbs of Shadows from the player Orbs in the Temple of Marr.
- **What to farm:** which zone has the most pieces and upgrades that your toons still miss, and big letters on the screen when a named you need is up.
- **A notebook of the bosses and the usual prices:** written down by itself, shown when you need it. Swap your data with friends, without names.
- **Scans:** it reads your old logs, the maps of the game and TurboMobs' data, and can send one toon to look at every zone, merchant and NPC.
- **A database that grows by itself:** your toons write down the NPCs, drops, prices and sentences they see on your server. It stays on your computer, and no names are in it.
- **Soul augments:** who has The Sated Soul or The Tranquil Soul, who has the parts, and one button to make it.
- **Bazaar shopping:** search, see the total, then buy. Never more than that total.
- **Factions:** remembers how NPCs feel about each toon, read from the game as you play.
- **NPCs and factions:** look up where an NPC stands and what raises a faction, from the public EQEmulator data.

**Fights**
- A small DPS overlay, fight history, and a bot watcher that shows who is not doing his job and why.
- Burns, toggles, hotbars and raid tools.

**When something is wrong**
- **Troubleshoot** and **Setup Check** list the problems found, many with a button that fixes them.
- **One dump for the AI** puts your whole setup into a single file. Give it to the AI you use and ask what to improve.
- **What we learned:** the mistakes made while building this, and the rules that came out of them.

**New, and still being tested in the game**
- **The epic steps, food and water, soul augments and Bazaar shopping.** Do one step first and watch.
- **Session tasks:** a list that you approve and EQmanager carries out, like handing out items, putting on new gear, and the Anguish armor turn-ins with travel.
- **Two computers as one:** run it on one toon of each computer, and both teams show up on one panel.

## All pages

<!-- PAGES: made by tests/make_readme.lua, do not write here -->
**Home**

- **Control panel**: Drive every toon from the one you play, on this computer and the other one.
- **Epics**: Who of the team has which epic, and the way to the next one.
- **Fill the database**: Programs that fill the database of this server: old logs, maps, other tools, and tours of one toon.
- **Home**: Everything EQmanager found, at a glance: your folders, your toons and what each one has.
- **NPCs and factions**: Where an NPC stands, what raises a faction, and how NPCs feel about each of your toons.
- **Next session**: The task list, the armor trip, and sorting the bags.
- **Runs**: Runs that you do again and again: EQmanager does them while you look on.
- **Search**: One box for everything: who has an item, mobs you fought, spells, AAs, guides and facts.
- **Setup Check**: Is the game set up the way the Optimization guide says?
- **Troubleshoot**: Every problem EQmanager can find, worst first, with a fix button where it can.
- **Where is it**: Find any item on any toon, pick it up or give it away.

**Play**

- **Burns**: Fire E3's burns, and edit what is in each one.
- **ButtonMaster**: Your ButtonMaster bars and buttons, and what each runs.
- **Commands**: Your E3 commands as buttons, a box for any command, and what you ran lately.
- **Hotbars**: What is on each toon's EverQuest hotbars.
- **Raid**: Choose who the raid assists (E3's RaidAssist).
- **Socials**: Make and edit EverQuest socials (hotkeys) for any toon.
- **Toggles**: E3 on and off, and the E3 switches your inis check.
- **Triggers**: A line in the log shows a text on the screen or starts a timer.

**Toons**

- **Bots**: Is every toon's bot watcher reporting?
- **Corruption**: Corruption resistance of each toon, and where it comes from.
- **Fight details**: One fight at a time, in full - pick it from the dropdown or step through them.
- **Fights & DPS**: Every fight from every dump file (earlier sessions too), with trends - and each fight broken down to the last ability.
- **Group setup**: Buffs, gems, augments, reagents, bags and hotkeys of the group at a glance.
- **Live DPS**: The fight now (or the last one): everyone's damage, live.
- **Progress & raids**: Are the toons ready for a raid? AAs, health, armor class, and how far each one is.
- **Toons**: Everything about each toon from its scan: stats, gear, AAs, spells, focus.

**Gear & loot**

- **BiS**: Best-in-slot checklists for every toon at once.
- **Epic pieces**: Every toon loots the pieces of his own epic, and nobody else takes them.
- **Food and water**: Food and water of the team: what everyone has, and where it goes.
- **Inventory**: Every toon's gear, bags and bank, laid out like EZInventory - and trading between toons (never No Drop items).
- **Loot**: What your toons have looted and sold.
- **Loot sync**: Copy TurboLoot's item rules into E3's loot file.
- **Mule & trader**: One toon holds the things of all, and supplies the one who has the shop in the Bazaar.
- **Old gear**: Everything in the bags and banks that is not worn: what is it good for, and what shall become of it? You choose, piece by piece or a whole group.
- **Soul augments**: The Sated Soul for tanks, The Tranquil Soul for everybody else: who has one, and how to make one.
- **Turn-ins**: Hand items to an NPC from any toon.
- **Type 12 augments**: The type 12 augments (hexes): who has which, who needs one, and which Anguish item makes it. Below: the Research Jars.
- **What to farm**: What your toons really need and what sells well: where it drops, its numbers, and what lies right here.
- **Who gets it**: What was left in the corpses, who needs it, and one click to send him.

**Tools**

- **Captures**: What EQmanager gathered about the Lua tools you run.
- **Database**: Everything your crew can use - clickies, discs, spells, AAs - and who has each.
- **Discord**: Posts to your own Discord channel.
- **Favorites**: The Lua tools players use most, with their commands as buttons.
- **Lua tools**: Every Lua tool in your lua folder: start, stop and tune it.
- **Macros**: Your MacroQuest macros, with Run and End.
- **Plugins**: MacroQuest plugins: which are loaded, and load or unload them.
- **Windows**: Fewer windows: how to put each tool's window away.

**Game & UI**

- **EQ settings**: EverQuest's own settings (eqclient.ini), each explained.
- **Game files**: Every EverQuest file that holds your UI and settings, in plain words.
- **Layouts**: Each toon's window layout (where every window sits).
- **Skins**: EverQuest's UI skins: which toons use which, load or check one.

**Setup**

- **Folders**: Your folders and files, from inside the game.
- **Look & feel**: How EQmanager looks: its style, colours, text size, icons and what starts closed.
- **Setup**: The first-run steps: where your E3 inis are, which toons are your crew, your server.
- **Updates**: Get the newest EQmanager in two clicks.

**Help**

- **From your AI**: What your AI sends to EQmanager: a small file, found in Downloads by itself. You say yes or no, and there is Undo.
- **Guides**: Guides and links for Project Lazarus.
- **Help**: Every command, variable and E3 setting, searchable.
- **Instructions**: How to use every part of EQmanager, step by step.
- **Maps**: EverQuest's maps and World Atlas, you and your group on them, and Nav to.
- **One dump for the AI**: One file with everything, to upload to the AI.
- **Report a problem**: Tell the author about a fault, or keep it for your own AI.
- **What we know**: What was found out about Project Lazarus and its tools, and how sure each fact is.
- **What we learned**: The mistakes that were made, and the rules from them.

<!-- end of PAGES -->

## Directions

<details>
<summary><b>Click here: every feature, step by step</b></summary>

<!-- DIRECTIONS: made by tests/make_readme.lua, do not write here -->
The same text is in the game: **Help > Instructions**, with a button that opens the right page. Buttons are written in **bold**.

### Getting started

#### Start EQmanager for the first time
EQmanager has to know where your files are and who your toons are. You do this once.

1. Log in the toon you play yourself, and the others.
2. In the chat line of that toon type  /lua run EQmanager  and press Enter.
3. The first time only Setup shows. It asks for your E3 inis, your toons and your server, one after the other.
4. Press **SCAN MY TOONS** at the top when it is done.

*It worked when:* Setup is gone from the window, and **Home > Home** shows your toons.

If not:
- A folder is red: open **Setup > Folders** and press **Look for it**.

#### Hide, show or find the window again
The window can be hidden while you play. Hidden is not stopped: it goes on working.

1. /eqmanager  hides it or shows it.
2. /eqmanager mini  makes one small button out of it. Click that to open it again.
3. A window or icon is gone from the screen:  /eqmanager reset  puts them all back.
4. /lua stop EQmanager  really stops it.

*It worked when:* The window is on the screen again.

If not:
- Nothing happens: it is not running. Type  /lua run EQmanager .

#### Send a command to all toons
At the top of the window stands "Send to". It decides who gets what you send.

1. Choose at the top: Whole crew, My group or one toon.
2. Open **Play > Commands**.
3. Type the command into the box, for example  /sit .
4. Press the button beside it that begins with **Send to**.

*It worked when:* The toons do it. Your last commands stay under **Recent commands**.

If not:
- Nobody reacts: look at the chip "E3" at the top. E3 has to be running on every toon.

### Driving all toons from one

#### Drive everybody from the toon you play
You never have to go to another window. You choose who, then press what they do.

1. Open **Home > Control panel**.
2. Tick **Show the control panel**. A small window opens that stays on the screen.
3. At the top of it choose who: everyone, a team, or single toons.
4. Press what they shall do: **Follow me**, **Come here**, **Stop**, **Assist me**, **Back off** ...
5. The rows Move, Fight, Portal, Travel, Groups, Boss and More hold the other buttons.

*It worked when:* A line under the buttons says who has done it and who has not.

If not:
- A toon is missing: press **Find my toons**.
- Everything has to stop at once: press **STOP**.

#### Bring everyone to you, from any zone
All toons of both computers come to where you stand. Each one finds his own best way.

1. Stand where they shall come to.
2. In the control panel choose who: everyone.
3. Open the row Move and press **Come to me, any zone**.

*It worked when:* Below the buttons stands how each one does it: he walks, ports, or ports close to you and walks the rest. Then it says that he is with you.

If not:
- It says that he waits in another zone: the way from there is dangerous. Go and fetch him.
- It says that you are in an instance: nobody can port in there. Let them come to the entrance.
- The world data is missing: fetch it once in **Home > NPCs and factions**.

#### Let everyone speak to an NPC
For flags and quests, where every toon has to say something himself.

1. Target the NPC.
2. In **Home > Control panel** choose who, and open the row More.
3. Only hail him: press **Hail my target**.
4. Say words: type them into the box and press **Everyone says this to my target**.

*It worked when:* Each toon walks to him, targets him and says it.

If not:
- A question comes up on their screens: **Click Yes**.

#### Port everyone somewhere
All chosen toons go to the port NPC, target him and say the word. EQmanager checks that he is really targeted first.

1. Bring everyone to the Plane of Knowledge.
2. In the control panel open the row Portal.
3. Type a part of the zone name. Every zone that fits shows as a button.
4. Click the zone, then press the button to port.
5. Back to your active zone: **Return**.   HC portal: **HC portal: enter 1**.

*It worked when:* The toons stand in the new zone.

If not:
- "does not go there": the port NPC has no spell for that zone. Port next to it and walk.
- For the HC portal save the spot once: stand in it and press **Save this spot as the HC portal**.

#### Bring everyone home
For the end of the evening, or when they are spread out.

1. In the control panel choose who.
2. Press **Everyone to Marr**.

*It worked when:* They stand in the Temple of Marr. When every one of them has Origin ready, they go straight to the Plane of Knowledge.

If not:
- A toon stays behind: he is in a fight, or his Marr's Calling is not ready yet.

#### Move toons between groups
You set who belongs into which group, EQmanager invites them.

1. In the control panel open the row Groups.
2. Press **As it is now** to begin with the groups you have.
3. Click a toon to put him into another group. The letter L marks the leader.
4. Press **Make these groups**.

*It worked when:* Only the toons that changed leave and are invited anew. It says who did not join.

If not:
- Somebody did not join: press **Make these groups** again.

#### Remember a place and send everyone there
For a camp or a safe corner.

1. Stand where they shall stand.
2. In the control panel press **Save where I stand** and give it a name.
3. Later, in the same zone: choose who, and click the name.

*It worked when:* They walk there.

If not:
- They do not walk: MacroQuest has no Nav map of this zone.

#### A toon crashed or was logged off
You only log him on again. EQmanager does the rest.

1. The control panel says in red who is gone and since when.
2. Log that toon on, as always.
3. Wait up to a minute.

*It worked when:* The red line goes away and it says that he is back. He is in his group again.

If not:
- He does not come: look whether E3 runs on him, then press **Find my toons**.
- He shall stay away tonight: **Forget him**.

#### Your own buttons
Any command as a button of the control panel.

1. Open **Home > Control panel**.
2. Go down to your own buttons.
3. Write a name and the command, choose who does it, and press **Add**.

*It worked when:* It stands on the page **Mine** of the small window.

If not:
- Take it away again with **Remove**.

#### Run control: pause, take over, go on, cancel
A little window comes by itself when a run or an epic is going on.

1. The light: green, all are ready, and it goes on. Red, the group waits, and below it stands who is busy with what. **GO NOW** goes all the same.
2. The line "GM buff" says how many toons have it, for how long, and how many mobs at once are safe now. When it comes or goes the run changes by itself.
3. Press **PAUSE**. Within a few seconds you have your toon, and the others follow you. On a hotkey: /eqmpause
4. Do by hand what you want: kill, loot, walk. The window says which steps you have done.
5. Press **RESUME**. It goes on by itself behind what you have done.
6. **CANCEL RUN** asks whether you are sure. Cancel forgets your place in the run, **Only stop, keep my place** does not.

*It worked when:* The window says RUNNING, PAUSED or YOUR TURN.

If not:
- You closed it: open EQmanager, the line at the top has **Show run control**.
- It wants to do a step again that you have done: press **PAUSE**, and then **STOP**; on **Home > Runs** you can go on from any step.

#### Records and the history of your runs
The record is the time until the last boss is dead. Clearing the rest and leaving do not count.

1. Open **Home > Runs** and press **Show history** under a run.
2. Each try stands there, also those that were not finished. Press **Look at it**.
3. Open what you want to see: overview, bosses, toons, steps, every fight, waiting, time line, loot. Each has its own Show and Hide.
4. **Delete this try** takes one out for good, also out of the records.
5. In the little run window **Show numbers** has the run that is going on.

*It worked when:* The line in yellow has the record, the average, the wipes and the deaths of all tries.

If not:
- It is empty: runs are written down from version 4.36 on.

#### The spots of a run, and your map
Where the group stands and fights, from spot to spot.

1. Open **Home > Runs** and press **Show the spots** under a run.
2. Go into that zone, open your map, and press **Put them into my map**. Green: a spot. Orange: a hard one. Red: there the group died.
3. Every run makes them better. Your AI can send better ones as a pack.

*It worked when:* The X marks are on the map, each with its number.

If not:
- No spots yet: do the run one time, every fight is written down.

### Two computers

#### Connect two computers
Both teams on one panel, wherever they are logged on.

1. Start EQmanager on ONE toon of each computer.
2. On both, open **Home > Control panel** and wait a minute.
3. Look for the green word LINKED and the green line SHARED FOLDER.
4. The folder line is not green: press **Look for it**.

*It worked when:* Both lines are green on both computers. The toons of the other computer stand on your panel.

If not:
- LINKED stays red: press **Fix the link** on both computers and do what it says.
- The shared folder lies on one of the computers: that one has to be switched on.

#### Change the driver in the middle
EQmanager may run on several toons. One of them has the wheel, the others look on.

1. Click into the window of the toon you want to drive from, or press any button on his panel.
2. Something is running already: press **Take over**. It goes on from here and does not start again.

*It worked when:* The other one shows who has the wheel now and what is running.

If not:
- You are not sure who drives: the control panel says it at the top.

### Tasks and armor turn-ins

#### Let EQmanager do the task list
Things to hand out, buy, put on or turn in. You decide what may be done.

1. Open **Home > Next session**.
2. Look through the groups. The box in front of a task: ticked = it gets done, not ticked = it is left alone.
3. **More** shows the details, and has a box for a note to the AI.
4. Press **START**.
5. Want to watch it while you play? Tick **Small task window on the screen** under **Tools**.

*It worked when:* The top line says WORKING and what. Finished tasks move down to **Finished**.

If not:
- A task stands under "Needs you": the reason is written below it. Fix that, then **Try again**.
- It stopped: see "When a task or a trip stops".

#### Turn in armor pieces, with the whole trip
The group ports, walks, fights on the way, hands in, and comes back. Nobody is left behind.

1. Check that the pieces are there: **Home > Next session**, the group "Turn-ins".
2. Everyone who hands in is logged on and in the Plane of Knowledge.
3. Press **Go hand in the armor**.
4. Leave **I lead it, my group comes along** off: then the leader of the group that hands in goes in front.

*It worked when:* It says where they are. The new pieces are put on afterwards, with the augments of the old ones.

If not:
- The NPC refuses: the toon is not an Ally yet, see "Check the faction for the Anguish armor".
- Somebody died: they wait at the corpse, resurrect him, and go on. You do not have to do anything.

#### When a task or a trip stops
Do not start all over. Fix goes on where everybody stands.

1. Read the reason: it stands at the top of **Home > Next session**.
2. Somebody is dead or in a fight: help him first.
3. Press **Fix it**.
4. It closes windows that hang, clears cursors, turns E3 on again, and goes on.

*It worked when:* It says WORKING again.

If not:
- It stops at the same place twice: make a dump (see "Make one file for the AI") and send it.
- Everybody shall go home instead: **Everyone to Marr** in the control panel.

#### Get the Radix
The best power source. A long tradeskill quest, one step at a time.

1. Open **Quests & keys > Radix** and click the toon who does it.
2. The golden line says what comes next. **TAKE US THERE** brings everybody who is logged in.
3. Pick it up, and press **Look again** after a scan.
4. The chamber: LazCraft, Craft, Radix.

*It worked when:* Each part turns green when it is done.

If not:
- Three things have the same name. They are not the same: one from a boss, one foraged, one from the ground.
- The next element only counts when the one before is given back.

#### Put a big vault into every place of every bank
For the team that is logged in, with one button. Made, handed out, put in, sorted.

1. Log in the team, and the mule too: he has the ore.
2. Open **Home > Next session**. BANK VAULTS stands on top. Look at who makes them.
3. Press **START: COUNT THE PLACES**. Everybody looks into his bank.
4. It shows how many are missing and what the crates cost. Press **YES, MAKE THEM**.
5. Leave them alone until it says ALL DONE. **STOP** stops it at any time.

*It worked when:* The line says which of the nine steps it is at. Show what was done has all of it.

If not:
- There is not enough ore: it says how much, and who has it but is not logged in.
- Done with all toons: **Take this task away**.

#### Do the steps of an epic
The toon goes, talks, hands in and comes back by himself, his group comes along and fights. What cannot be done by itself is your turn.

1. The toon and his whole group are logged on. You can start it from either computer.
2. Open **Home > Epics** and open the toon.
3. Look at "Goes along and fights": everybody who shall come has a tick.
4. Open the line that begins with **DO IT:**. The blue step is the next one.
5. Press **Do ONE step** and watch. Do that for the first few steps.
6. It works: press **Do the next PART**. It goes there, fights and loots until he has the next piece. Or **Go on by itself** for everything.

*It worked when:* The window says WORKING and the step, with everything about it. Finished steps turn grey.

If not:
- BAZAAR? he needs a thing that is farmed next, and none of your toons has one to give. **LOOK in the Bazaar** looks for it. Then it says the SUBTOTAL, and only **BUY it for that** buys. **No, farm it**: he farms, and does not ask again today.
- THEY DIED: you need not press anything. All go to the Temple of Marr, buff, go back and do the same step again. After the third time it is your turn.
- THE PIECE: before a mob that has one dies, TurboLoot is off on all toons, and only this toon loots. You need not do anything, also when you fight by hand. It is on again when he has it.
- HE DOES NOT FIND THE WAY into the next zone: just walk there. The others follow you, and it is remembered for ever. On top of the page there may be a yellow line **Fetch the new travel data**: press it once, then he knows many more.
- THE GROUP GOT SEPARATED: press **BRING US TOGETHER**. Everybody meets again in the nearest zone that has a port, and he goes on from there. In a run: Temple of Marr, and in again.
- You did a step by hand and have the piece: you need not press anything. After a few seconds it says FOUND BY ITSELF and stands at the right step. Press **Go on by itself** or **Do ONE step**.
- ARE YOU STILL THERE: after 20 minutes without a sign of you he asks. Press **I AM HERE**. Without an answer in five minutes he brings everybody to the Plane of Knowledge and stops. Moving the mouse over the game counts as a sign.
- DANGER: everybody stands as near as it is safe. Press **GO ANYWAY**: he looks for the way and all walk in. Or just walk there yourself: the others follow you, and EQmanager remembers the way for the next time.
- A toon does not come: the text says who, and what he is doing. Nobody leaves before all have started.
- YOUR TURN: do what stands under "By hand", then press **I did it, go on**. Often it sees by itself that he has the item.
- You want to do some steps by hand: press **STOP**. Do them, open the step where it shall go on, and press **Everything before this is done: begin here**.
- IT STOPPED WITHOUT A WORD: the game crashed. Log him on, and press **Go on by itself**.
- WAITING for a mob that is not up: leave it, or press **Do not wait**.
- It did something wrong: make a dump. What the NPC said and what was tried is in it, also after a crash.

#### Let EQmanager do a run: the Nightveil spires and Anguish
The Kaesora Library (second spire), Kaesora (first spire) and the Citadel of Anguish. Kaesora and Anguish are new and not tried yet.

1. Play the toon who drives. He has the AA "Port - Nightveil Dream Catcher", and TurboLoot is set up as always.
2. Open **Home > Runs** and tick who goes along: five toons.
3. Tick what comes when all three are dead: **Kill everything that is still up**, **Quit the DZ and go to Marr**, both, or nothing.
4. Press **Start, only one step**. Look whether it was right, and press **Do ONE step** for each next one.
5. It works: next time press **START**, and stay at the computer.

*It worked when:* On top it says OPEN, who is dead and who is still to do. Up to six mobs are taken along on the way, with more he stops and the group fights.

If not:
- ANGUISH: before each boss it stops and says what matters. Buff, then press **READY, go**. The way in, Arch Magus Vangl and Overlord Mata Muram you do yourself for now: it looks on and writes down how.
- THE CLOCK runs from the start to the last step, also over a stop, a death and an update. A new run begins a new time. The records stand at the top of each run: the fastest one, and the most damage a second (only the seconds of fighting count). A new record comes in big letters. "Tell the group" says them.
- SOMEBODY IS STUCK: he tries a door and a step to the side first. Then whoever in the group has Call of the Hero pulls him in: a magician, or a toon with the Wayfarers Brotherhood Emblem in a charm. Nobody has it: big letters say who is stuck.
- YOU PRESSED STOP, or there was an update: press **GO ON with this one**. Nobody quits it, and the dead named are skipped.
- EVERYBODY DIED: you need not press anything. All go to the Temple of Marr, buff, go in again and go on. After each death fewer mobs are taken along. After the fourth one he asks you.
- You really want a new one: press **Leave it and open a NEW one**. That only works when the two hours are over.
- You know a better way: press **STOP** and do it your way. A named that you kill yourself counts, too. Make a dump afterwards and give it to the AI.

#### Build a run of your own
Do something once, and EQmanager makes a run of it: it looks on, then goes through it with you, step by step.

1. Open **Home > Runs** and press "Build a run". Give it a name and press "Look at what I do".
2. Play it as you always do, with your group. A small window shows what is written down. Something matters? Type it in and press "Write it down": it belongs to the next thing you do.
3. Press "I am finished". On **Home > Runs** it shows each step: right, leave it out, or I do this myself. Then "Save it".
4. It asks what matters at each boss. Answer, or press "Nothing special". Then "Save it".
5. Begin with **Start, only one step**.

*It worked when:* Your run is in the list below the others.

If not:
- You forgot to press "I am finished": press it later. What you did after leaving the expedition is not taken.
- It understands: ports, words to NPCs, expeditions, walking into other zones, named mobs, bosses who come back, helpers with a name of their own, places where you fought. Handing things in and clicking doors it asks you to do.
- Nothing is written down: the bot watcher has to run on the toon you play.

#### Make your run better
After each try it asks about what did not work, and an AI can go through it with you.

1. Let the run go. It stops, or you had to help: open **Home > Runs** and your run, and press "Make it better".
2. Answer the questions. "Look on while I do this step again": do only this step by hand, then press "I am finished".
3. Press "Save it", and try it again.
4. For more: press **Give it to my AI**, then "Copy it for my AI", and paste it into a chat (Ctrl+V). The AI asks you, too, and gives you the run back. Copy its answer, and press "Take in a run", then "From the clipboard".

*It worked when:* Each try it needs less help.

If not:
- The dump has everything as well: your runs, what was seen, how each try went, and how an AI has to write a run.

#### Share a run, or take one in
A run is one small text file. Give it to others, or use theirs.

1. Share: open your run on **Home > Runs** and press **SHARE this run**. The folder opens with the file "EQmanager run - name.txt". Put it into Discord.
2. Take in: save the file into your Downloads, press "Take in a run", and click its name. Or copy its text and press "From the clipboard".
3. Look at the steps: this is all that it will do. Then "Take it in".

*It worked when:* It is in your list. Begin with **Start, only one step**: it was made for another group.

If not:
- No names of your toons are in the file. Look at your own notes all the same before you give it away.
- It is only read, never run: there can be no program in it. A line that is not understood is left out, and it says so.

### Items, bags and faction

#### Find an item on any toon
Bags and banks of all toons, logged on or not, on both computers.

1. Open **Home > Where is it**.
2. Type a part of the name. A group works too, like  blacksmithing  or  leather .

*It worked when:* A list: the item, who has it, in which bag or bank place.

If not:
- It is not up to date: it shows the last scan. Make a dump, that scans everybody.
- A toon is missing: he was never scanned. Log him on once and make a dump.

#### Pick an item up, or give it to another toon
Without going to the other window. The toons meet and trade by themselves.

1. Find the item (see above).
2. **Pick up** puts it on the cursor of the toon who has it.
3. **Give to...** asks how many, then to whom. Click the name.

*It worked when:* The line at the top says DONE and what was given.

If not:
- Red "No Drop": it cannot be given.
- It is in the bank, or they are in different zones: both walk to the bank in the Plane of Knowledge first. That takes a moment.
- To break it off press **Stop**.

#### Sort the bags and the bank
Same things together: turn-ins by armor type, tradeskill items by tradeskill, augments by type.

1. Bring the toons to the Plane of Knowledge.
2. Open **Home > Next session** and go down to **Organize inventory by itself**.
3. Tick the toons.
4. Choose **Sort bags and bank**.
5. For the first time press **Try 5 moves first**, and look whether you like it.
6. Press **START** in this part of the page.

*It worked when:* Each toon says done and how many moves. A full bank takes less than a minute.

If not:
- Want to see it before anything moves: **Preview (moves nothing)**.
- Things that a hand-in NPC must not take: write them under **Keep these away from Wimbie Litto**.

#### See how NPCs feel about each toon
EQmanager remembers it while you play. A toon also looks by himself when he targets a new NPC.

1. Open **Home > NPCs and factions**.
2. Type a part of the faction or of the NPC.
3. Click the name to open it.

*It worked when:* Every toon with his level: green is enough, red is not.

If not:
- Nothing is there yet: target the NPC once with that toon, outside a fight.

#### Get every faction with exact numbers
From your toons' pages on the Lazarus website. About a minute for all of them, on ONE computer.

1. Log both teams on.
2. Open **Home > NPCs and factions** and press **Show how NPCs feel about each of your toons**.
3. Click the line that begins with **Exact numbers from the website**.
4. Press **ALL toons at once**. A tab opens in the browser for every toon.
5. Click once into the page in the browser. Then on each tab:  Ctrl+A , then  Ctrl+C , and wait for the beep in the game.
6. Ctrl+W  closes the tab and the next one comes. Do the same until no tab is left.

*It worked when:* EQmanager says who is done and who is missing.

If not:
- No beep: press **Read what I copied**. If that does not work either, paste the page into the box that opens.
- The page of EQmanager has to stay open meanwhile.

#### Look up an NPC, or what raises a faction
Where he stands, whose side he is on, and what you have to kill.

1. Open **Home > NPCs and factions**.
2. Only the first time: press **Get the world data**. A window opens and does everything by itself. Go on playing.
3. Type at least three letters of the NPC or of the faction.
4. Open a faction: what raises it is green, what lowers it is red.

*It worked when:* How each toon stands there, and a list with the zone, the level and the faction. The other computer gets the data by itself.

If not:
- It did not work: the window says why. Press **Fetch it anew** later.
- It is not as in the game: the server has changed it. The data is the public one of the EQEmulator project.

#### Where do I get this item?
Who drops it, who sells it, which quest gives it, and what it is made from.

1. Open **Home > NPCs and factions**.
2. Was the data fetched before version 3.63? Press **Fetch it anew** once.
3. Type a part of the name of the item.
4. Open it: the best place stands first, with the chance in percent.

*It worked when:* A list of mobs and merchants with their zones. Quests and recipes stand below.

If not:
- It is not there: the server has made this item itself. The data is the public one.

#### The list of things to do
One row, one button for each thing. RESUME stands above them.

1. Open **Home > Next session**.
2. Press **DO IT** in the row of what you want. It does that one. Press a second one: it waits in the line.
3. It stopped and needs something: do what it says, then press **RESUME**. It goes on with what is left.
4. Nothing moves: **TRY THIS STEP AGAIN** comes by itself after a minute and a half.

*It worked when:* NOW stands at the top as long as it works, and DONE when it is over.

If not:
- STOPPED: the reason stands under it.
- You want to do something yourself: press **PAUSE**, later **RESUME**.
- Hold the mouse over a row: it says more.

#### Gear of Tacvi, Txevu and the Plane of Time for symbols
Zenma takes the gear of Tacvi and Txevu for Taelosian Symbols, Klorg the gear of the Plane of Time for Planar Symbols. One symbol for each piece.

1. Open **Gear & loot > Turn-ins**.
2. Open the pull-down "Preset", where the NVS turn-in is, and choose "Tacvi and Txevu gear" (Zenma) or "Plane of Time gear" (Klorg).
3. Every toon looks into his bags. A few seconds later you see who has what. Take the tick away from what he shall keep.
4. Press **Hand in** beside one toon, or "EVERYBODY hands in" and then "YES".
5. He runs to the NPC in the Plane of Knowledge himself, stands close, and hands in piece by piece. With everybody they go one after the other.

*It worked when:* It says how many pieces were handed in and how many symbols came.

If not:
- Not in the list although he has it: press "Look into the bags again". It has to be in one of the ten big bag places, not in the bank.
- Attuned pieces have no tick and never go by themselves. Beside each it says whether his ini uses it (he most likely still needs it) or not (most likely replaced, it can probably go). Tick it when it shall go.
- What a toon wears is not in the list. Has he a second one in the bag, it needs your tick, too.
- "I see no symbol for it": it has stopped after the first piece. Look into his bags and his currency. It is right? Press it again.
- A run through Tacvi does all this by itself at the end.

#### Make the Hideous Hexes in Hardcore Cazic Thule
The group goes there, each toon gets his essence, buys the vessel and combines. EQmanager writes down how it went and gets better with each trip.

1. Open **Gear & loot > Type 12 augments** and there "What to do", number 2.
2. Look at "Is it worth it?" and tick what you want. Each vessel costs 25,000 platinum and cannot be sold back.
3. Tick who comes along, and press START.
4. When it asks you to go through the rift: do it with everybody. It looks on and does it by itself the next time.
5. Afterwards make an AI dump and upload it.

*It worked when:* It says how many are made, in big letters. The table above shows DSK for them.

If not:
- It says "did not work": press "I did it" when you have done that step by hand, it goes on from there.
- He has not enough platinum: Gear & loot > Inventory > Coin & currency hands it over.
- The researcher sells him nothing: his 25 Research Jars are not done yet.

#### Make a Hideous Hex with one button
The whole trip: Cazic Thule, the rift, the researcher, the vessel, the combine, and home.

1. Open **Gear & loot > Type 12 augments**, and there To do.
2. Each line is a hex that would help that toon. Press **MAKE IT**.
3. It says what it costs and what will happen. Press **YES, GO**.
4. Is there no button? Then it says how many bag places he has to free first.
5. The rift is the one part that it has not seen. If it stops there: go through it once, and it remembers how.

*It worked when:* In big letters: THE HEXES ARE MADE.

If not:
- It says NOT STARTED: too few free bag places. Sell something or bring it to the bank, and press again.

#### The two scans at the top
SCAN MY TOONS is for you: it brings the pages of EQmanager up to date. SCAN FOR THE AI is for what the AI wants to know one time.

1. Press **SCAN MY TOONS** when somebody has new gear, or when a page says that it needs a scan. With the tick "their banks, too" each walks to a banker near by.
2. Look at the words beside **SCAN FOR THE AI**. "the AI asks for nothing": leave it alone.
3. Orange, "THE AI ASKS FOR SOMETHING": hold the mouse over it to see what for, and press it.
4. Then press **Make the AI dump now**, and upload the dump.
5. Did the AI give you a request in the chat? Copy it, and press **Paste a request**.

*It worked when:* It says "DONE" or "answered" beside the button.

If not:
- A toon did not answer: he has to be on, with E3 running.
- It says REFUSED: the request wanted to do something, not only look. Tell the AI.

#### See everything about an item, and the numbers of a toon
The tooltip shows an item with its augments, its click, its focus and what they do. The tab Stats shows the numbers without buffs next to the ones he has now.

1. Press **SCAN MY TOONS** at the top, and open **Gear & loot > Inventory**.
2. Choose a toon and hold the mouse over an item. The first number is with its augments, the one in brackets is the item alone.
3. Orange "EMPTY": a place for an augment with nothing in it.
4. Open the tab "Stats". BASE is without buffs: what he is born with, gear, augments and AAs. NOW is with everything. Orange: more than the cap, that part does nothing.
5. Tick "All toons side by side" to compare them.

*It worked when:* The tooltip has the parts Effects and Augments.

If not:
- It says that numbers come with the next scan: that toon was not scanned since this update. Scan him.

#### Currencies: who has how many, and trade them
Diamond Coins, Radiant Crystals, symbols and all other currencies of the toons, and platinum. They hand them to each other by themselves.

1. Open **Gear & loot > Inventory** and there "Coin & currency". Every toon who is on reports.
2. Choose what, and how: one toon to another, everybody to one toon, one toon fills up the others, or share evenly.
3. Choose who and how many. Below you see who gives what to whom.
4. Press START. Each makes things out of his currency, walks to the other one and trades, and the other one turns them back into currency.

*It worked when:* Each hand-over stands below, with its time. At the end they report again.

If not:
- They have to be in the same zone.
- It is in the bags as things now and was not turned back: press "Everybody: things in the bags back into currency".
- It says that it is not in the list: tick "Show currencies that you don't have" in the Alt. Currency tab of that toon.
- It says No Drop: this one can not be traded.

#### Type 12 augments: what is needed, who has what, what can be crushed
The page has five parts. It says what to do now, and it never lets a toon buy a vessel for something he has.

1. Open **Gear & loot > Type 12 augments**. "What to do" is the first part: free upgrades, hexes that can be made, free places, and what to get next.
2. Under "Is it worth it?" stands WORTH IT, YOU DECIDE or NO, and beside it everything that was checked. A tick is there by itself only for WORTH IT.
3. "Who has what": all toons side by side. Hold the mouse over a word to see where the thing is.
4. "One toon": DO THIS, STILL MISSING, what helps him, what he wears for nothing, and what is not for him. Each with one sentence, what it does for him.
5. "Crush": every Anguish piece, who has it, in which bag or bank place, and whether it is free.

*It worked when:* Each line has a word in green, orange or red.

If not:
- A toon is missing: he has to be on, with E3 running. Then press "Look again".
- It says "looked too long ago": press "Look again".

#### Research Jars for the type 12 augments
Each toon needs 25 of them, once. The toons that still need some take turns, all by themselves.

1. Open **Gear & loot > Type 12 augments**. You see who still needs how many.
2. Leave the tick at "They take the jars by themselves".
3. Play in Hardcore zones from tier 3 on. When TurboLoot opens a corpse with a jar in it, the toon with the fewest jars takes it, and comes back to you.
4. Has a toon all 25, big letters say so. He takes no more.

*It worked when:* The page counts up, and says who went last.

If not:
- He has handed his in already, and has no hex yet: press "He has handed them in".
- With other players in the group or raid nobody goes by himself. Press **Take them this time**, or set the second tick.
- He does not follow you afterwards: press your Follow Me button.
- Nobody has counted yet: the bot watchers have to run. Press "Start all".

#### Get orbs for the whole group
Every toon gets a stack (1,000) of Orb of Shadows from the player Orbs in the Temple of Marr.

1. Press "Go get orbs" at the very top of the window, beside Mini. With two computers both groups go.
2. The driver goes first. Then the group comes, and one after the other hails Orbs and takes a stack.
3. Leave them alone until big letters say EVERYBODY HAS ORBS.

*It worked when:* It says how many each one has.

If not:
- Orbs is not there: he is a player, and not always on. Try it later.
- Somebody got none: the big letters say who and why. Press it again: who has 1,000 already is left out.
- Each toon needs a free slot in his bags.
- To stop: the same button says "Stop the orbs" while they are at it.
- The orbs are gone the next day: do it again every day.

#### Find out what to farm, and what to take along
What your toons really need, what sells well, and what lies right where you are.

1. Open **Gear & loot > What to farm** and press **LOOK**.
2. RIGHT HERE has what your zone drops for you. Below it the zones, the best one on top.
3. Hold the mouse over a thing: its numbers, and what is better or worse than what your toon wears now.
4. **MOST IMPORTANT** leaves out what somebody has outgrown. **Extras** and **Outgrown** still have all of it.
5. **FOR SALE** has on top what one of your own toons has and another one needs: **Hand it over**. Below it what somebody sells. **LOOK UP** searches the Bazaar for more. **Buy for** shows the sum first, buys when you say **YES, buy it**, and hands it over.
6. **Sells well** has the prices. Type a thing you know and its price, and press **Add it**. The small x takes one out.
7. **Show alerts**: what you want to see in big letters, and how big. **Show me how it looks** tries it.

*It worked when:* Big letters come when a piece lies on a corpse that a toon opens, and when a named mob of the list is up.

If not:
- A thing has no numbers: nobody of yours has seen it yet. They come by themselves, or press **Numbers** for the page of the server.
- Nothing in the list: **Home > NPCs and factions** Get the world data, and **Home > Fill the database** Read all of it.

#### Decide who gets a thing from a corpse
Shows what was left in the corpses and which of your toons needs it. One click sends him.

1. Open **Gear & loot > Who gets it**.
2. Hold the mouse over a name: it says for which list or epic he needs it.
3. Click the name. He goes and loots it.

*It worked when:* It says what he has looted, and the thing is gone from the list.

If not:
- IN A RAID: open the corpse, or wait until somebody calls the thing out in the raid chat. It is in the list with everybody of yours who needs it, on both computers. **Tell the raid** says it. **Somebody else** shows the players of the raid.
- Nobody is named: it is in no BiS list and in no epic. Tick **Show also what nobody needs**, then **Somebody else**.
- It is not in the list at all: TurboLoot took it already, or has a rule for it.

#### Let every toon loot his own epic pieces
TurboLoot leaves a piece in the corpse while somebody who is on still needs it, and EQmanager sends that toon to loot it.

1. EQmanager runs on the computer where these toons play, and every toon was scanned once.
2. Open **Gear & loot > Epic pieces**. The tick is on **Do this by itself**.
3. Open a toon: what he still has to loot, and for which epic.
4. Play and use TurboLoot as always. About ten seconds after it was found, the toon who needs it goes and takes it.

*It worked when:* The page says who loots what. A piece he carries for a later step is neither looted again nor sold. When it is used up, TurboLoot has its old rule again.

If not:
- A toon wants a piece he does not need any more: do the epic with EQmanager, or open the step where he is and press **Everything before this is done: begin here**.
- You want your own rules back: take the tick away.

#### Use a mule, and supply your trader
One toon holds the things of all. The trader gets his goods from him.

1. Log the mule and the trader in, with E3. Open **Gear & loot > Mule & trader**, write in their names, and press **Scan** next to each.
2. Open **Gear & loot > What to farm** and press **LOOK**, so that it is known what the epics need.
3. Under **GIVE TO THE MULE** tick what everybody should give away. Press **ALL GIVE IT TO** and **YES, GO**.
4. **THE TRADER** shows his prices and whether somebody asks less. **RESTOCK** brings him goods from the mule.
5. Under **What the mule has** tick what else the trader should sell.

*It worked when:* The line on top says who hands what to whom, and at the end how much was handed over.

If not:
- Somebody does not answer: he has to be logged in, with E3 running, on this computer.
- The trader has to put the goods into his trader satchels and set the price himself.

#### Get rid of old gear
A check list of everything in the bags and banks that nobody wears.

1. Open **Gear & loot > Old gear**.
2. Press + at a group, and choose for each thing. Or press **Take your suggestion for all**.
3. Press DO WHAT I CHOSE, then **YES, DO IT**.

*It worked when:* It says for each toon what was sold, turned in or destroyed.

If not:
- LEFT ALONE: there is an augment in it. Take it out first.
- Bank not seen yet: press Look into their banks.
- A thing with more health than what is worn: look at it first, maybe he should wear it.

#### Crush old Anguish gear
Each piece becomes an Essence of the Void. It is gone for good.

1. Log in the toons who have the pieces, and press **SCAN MY TOONS**.
2. Open **Gear & loot > Type 12 augments**, the part Crush.
3. Look at the ticks. LOOK FIRST means: better than what he wears, can be clicked, or you decided that it stays. Those have no tick.
4. Press CRUSH, then **YES, CRUSH THEM**.

*It worked when:* Each toon says how many he has crushed, and what he left alone.

If not:
- A piece was left alone: there is an augment in it. Take it out first.
- Nobody is logged in who has one: log him in, the button comes by itself.

#### Set up a bank mule
A character who only holds things. Your own bags stay free.

1. Open **Gear & loot > Mule & trader**. SET UP A BANK MULE HERE explains it.
2. Bring the character to the Plane of Knowledge. His level does not matter. He needs E3.
3. Write in his name, tick what he gets, and press **THIS IS MY MULE**.
4. Log him in and press **Scan** next to his name.
5. From now on, whenever he is logged in: **EVERYBODY GIVES**.

*It worked when:* They meet in the Plane of Knowledge and hand it over. Then he joins the stacks and sorts everything into his bank.

If not:
- There is no big button: the mule is not logged in, or EQmanager does not run on him.
- More things for him: **TO DECIDE**, the button **Mule**. Or **What he gets**.

#### Decide what becomes of your things, once for each
Stays, bank, mule or sell. After that it is sorted by itself.

1. Open **Gear & loot > Mule & trader** and press **TO DECIDE**.
2. Press **Stays**, **Bank**, **Mule** or **Sell** in front of a thing.
3. Or make the AI dump and go through them with the AI: the dump says what each one is good for. The AI gives you a pack, and you say yes to it.

*It worked when:* The number behind To decide gets smaller. TurboLoot gets the same rules and picks such things up.

If not:
- You changed your mind: press Show what is decided, and there the small x.

#### Make a Sated Soul or a Tranquil Soul
Feeds The Ravenous Shadow in the Ossuary of Blighted Fates: 25 Radiant Morsels for a tank, 5 Placid Voids for everybody else.

1. Open **Gear & loot > Soul augments** and open the toon who shall have it.
2. Others have parts in their bags: press the button that brings him the parts. All stand in one zone.
3. He has one of each: press **Make it, as far as it goes**.
4. Parts are missing: press **Search the Bazaar**, look at the total, then press the Buy button.

*It worked when:* He says how many were fed, or that he has the soul.

If not:
- "all ten are full": the ossuary has to be a bag of its own. Make one of the ten big places free.
- "Take it out first": the shadow is inside a piece of armor. Take it out, then press the button again.

#### Keep food and water on everyone
Every toon keeps 1,000 Iron Rations and 1,000 Water Flasks in his last bag. With a soul on, the best food of his class lies first.

1. Open **Gear & loot > Food and water**.
2. **Fill up by himself** has a tick: below 100 of either he goes and buys, when he stands still in a safe zone.
3. At once: press **Fill up everyone now**.
4. The best food of the class: press **Search the Bazaar**, look at the total, then press the Buy button. After that press **Put food and water in their places**.
5. Too much of it: press **Sell everything over 1,000** twice.

*It worked when:* The table shows how much everyone has, and what each toon says.

If not:
- "none of the merchants can be reached": stand in the open in the Plane of Knowledge, then press the button again.
- "the last bag has no room": make two places free in it, then press **Put food and water in their places**.

#### What does a toon need for his epic?
The way to each epic, traced backwards from the finished weapon.

1. Fetch the world data once, see "Look up an NPC, or what raises a faction".
2. Open **Home > Epics** and wait until it stops tracing.
3. Open a toon, then the epic.

*It worked when:* A numbered list. What is needed first stands first.

If not:
- "NOT FOUND": the public data does not know it, look at the wiki of the server.

#### Make Planar and Taelosian Symbols
Shattered Ornate Insignias into symbols, 5 for each. What is missing the others bring, or it is bought.

1. Open **Gear & loot > Turn-ins**. In the pull-down "Preset" choose "Shattered Ornate Insignias into symbols".
2. Choose who makes them, which kind, and how many.
3. The prices are not known yet: press the button that sends him to read them.
4. Look at the list: what the others bring, what is bought, the SUBTOTAL, and who gives platinum. Then press the YES button.
5. Leave them alone: the others bring their things to the Plane of Knowledge, he buys the rest and makes the symbols.

*It worked when:* It says how many symbols were made. Each step stands below, with its time.

If not:
- It costs more than the subtotal when he stands at the merchant: nothing is bought. Read the prices again.
- It stopped: the last line says who and why. Mend it, press "Look again who has what", and press YES again. What is there already is not bought twice.
- Platinum did not come out of his bank: take it out by hand.
- The chamber needs one of the ten big bag places. Make one free.

#### Check the faction for the Anguish armor
The four armor NPCs only deal with an Ally of the Dranik Loyalists. Vilria the Keeper and Grenlok the Converter in Anguish give 75 points each.

1. In the control panel choose the toons.
2. Open the row More and press **Check faction**.
3. They port to Dranik's Scar and look at Tibor.
4. Afterwards press **Everyone to Marr**.

*It worked when:* **Home > NPCs and factions** shows for each toon whether he is an Ally.

If not:
- Not an Ally yet: kill nocs, ukuns and kyvs in Dranik's Scar, and have that toon hit every mob himself.

#### Look at the gear of a toon
What he wears, with augments, his bags and his bank, with pictures.

1. Open **Gear & loot > Inventory**.
2. Choose the toon at the top.
3. Hold the mouse over an item: it says what it does and what it is for.
4. A right-click on an item offers a trade.

*It worked when:* The gear as in the game.

If not:
- The bank is empty: tick **Go to the bank first** and scan him again.

### Fights

#### What does this boss do?
Adds at a certain health, spells, who comes after him, and whether the adds or the boss die first.

1. Was the world data fetched before version 3.67? Open **Home > NPCs and factions** and press **Fetch it anew** once.
2. Type the name of the boss and open him.
3. For a boss of an epic: open the step in **Home > Epics**. The same stands there, with what the guides say.

*It worked when:* "By the script" says what happens at which health. "My plan" says whom the group hits in an epic fight.

If not:
- Nothing special stands there: then adds die first, then the boss again. That is the rule when nothing is known.
- It was different here: write it down in **Help > What we learned**, **Add one yourself**. It is in your next dump.

#### Burn
All the big abilities at once, for the whole group.

1. Everyone hits the mob already.
2. Press **Quick**, **Long** or **Full** on **Play > Burns**, or **Quick burn**, **Long burn**, **Full burn** in the control panel.

*It worked when:* The toons use their discs and clickies.

If not:
- Nothing happens: they were not fighting yet. Press it again when everyone is hitting.

#### See the damage while you fight
A small window with one bar for each toon.

1. Open **Toons > Live DPS**. Is that page hidden, use the chip "DPS on" at the top.
2. Press **DPS overlay**.
3. Drag the small window where you want it.

*It worked when:* A bar for each toon, and it moves in a fight.

If not:
- It stays empty: open **Toons > Bots** and press **Start all that are not reporting**.

#### A warning on the screen for a line in the log
For boss calls and timers.

1. Open **Play > Triggers**.
2. Press **New trigger** and fill in what the line says and what you want to read.
3. Try it with **Test this line**.

*It worked when:* The text stands on the screen when the line comes.

If not:
- Nothing comes: **Trigger actions ON (untick to stop every actio** may be off, or the text of the line is not exactly the same.

### When something is wrong

#### See what EQmanager is doing, and on which computer
Right of the red button at the very top: one card for each computer.

1. Behind the name of the computer: in progress, paused, waits for you, or no active automation.
2. Under it, only when something goes on: what it is, which step, and what is done right now.
3. Then its toons. A full green light works for EQmanager right now, an empty grey one does not. Yellow is paused.
4. Group stands over those who are grouped, Alone over the others.

*It worked when:* Hold the mouse over the job or over a toon: it says more.

If not:
- LAPTOP, not connected: EQmanager does not run there, or the two computers do not see each other.

#### Stop all automation
The red button at the very top of the window. Everything EQmanager does on any toon stops, on both computers.

1. Press **STOP ALL AUTOMATION** at the very top.
2. Tick the box beside it before, if everybody should go to the Temple of Marr with /throne.
3. Wait for the green words: you are in control.

*It worked when:* Nothing begins by itself again until you press **Allow it again**. What you start with a button works in any case.

If not:
- Your toons still fight, heal and follow: that is E3.
- NOT SURE ABOUT a toon: he did not answer. Is he zoning? Press it again.
- For a hotkey: /eqmanager halt, or /eqmanager halt throne.

#### Turn everything of EQmanager off
On every toon, on both computers: the window, the watchers, the helpers, runs, orbs, all of it.

1. Press "Stop all" at the top left of the window.
2. Choose "Close this too" to turn off everything, or "Keep this window" to keep only the window.
3. Wait a few seconds. It says EVERYTHING IS OFF and on which toons.

*It worked when:* It says EVERYTHING IS OFF, with the names. With "Keep this window" it stands in the window, else in the MacroQuest window.

If not:
- STILL RUNNING on somebody: press it once more. It says which script it is.
- No answer from somebody: he was zoning, or has an older EQmanager. He was told to stop in the old way.
- Turn it on again: "Start all", or /lua run EQmanager.
- Other tools (TurboGear, AdventureTime, ButtonMaster and so on) stay on: they are not a part of EQmanager.

#### More room: fold the top part away
The logo, Send to and the two scans take a good part of the window. One click hides them.

1. Press **Hide the top**, just above the Home tab.
2. The thin line that stays has **Show the top**, **Stop all** and **Mini**.
3. Something to press for you blinks above it all the same.

*It worked when:* The pages begin at the very top of the window.

If not:
- At every start EQmanager opens in full again, with the top part.

#### The dump into your chat
With the icon Send dump to AI on your desktop.

1. Make the dump as always.
2. Double-click the icon Send dump to AI on your desktop. In the game it is the button **Copy it and open my chat**.
3. Only the first time: open your chat in the browser, click the address at the very top, press Ctrl+C, go back to the black window and press Enter.
4. Your chat opens. Click into the message box and press Ctrl+V. Then send it.

*It worked when:* The file stands in the message box of the chat.

If not:
- Nothing comes with Ctrl+V: the folder is open, too, drag the marked file into the chat.
- You have a new chat: copy its address first, then double-click the icon.

#### Your AI sends something to EQmanager
A small file from the chat, and no new EQmanager.

1. Download the file that your AI gives you. Leave it in Downloads.
2. The line at the very top blinks: "YOUR AI HAS SENT SOMETHING". Press **Look at it**.
3. Read what it will do, and press **YES, take it in** or **NO**.
4. Your AI does not know how? Open **Help > From your AI**, press **Tell my AI how to do it (copies a text)**, and paste it into the chat.

*It worked when:* It says TAKEN IN, and what was done. **Help > From your AI** has the list, each with **Undo**.

If not:
- Nothing blinks: the name of the file has to begin with "EQmanager pack". Press **Look for a file now**.
- It cannot be read: press **Copy this for my AI** and paste it into the chat.
- Your AI can give you no file: copy its text and press **No file? Paste the text**.

#### The line that blinks at the very top
It comes when there is something to press, with the button for it, and goes away when it is done.

1. Orange: the AI needs something. Press the button, then the next one that takes its place.
2. Red, "TRIBUTE IS OFF": some toons have none in a zone with fighting. Press "Turn it on", or "None in this zone" when you do not want any here.
3. "Later" sends a line away for half an hour.
4. With the small button (Mini) the line stands beside it. What is for the AI waits there until you are in a safe zone.

*It worked when:* No line at the top: there is nothing to press.

If not:
- It says that tribute is off, but it is on: that toon needs the bot watcher running, it looks every few seconds.

#### Troubleshoot: is there anything for me to do?
It sorts what it finds: what is yours, what the AI repairs, and what is harmless.

1. Look at the first line. "NOTHING FOR YOU TO DO" means just that.
2. Does it say "1 THING FOR YOU"? Press "DO IT FOR ME", or the button below the thing.
3. The two closed lists below are not for you. Open them only when you want to know.

*It worked when:* The red button at the top of EQmanager counts only what is yours. No button: nothing.

If not:
- You cannot get along with a thing in the list: make the AI dump and upload it, the AI does it.

#### Make the game faster and stop crashes
What the optimization guide of the server says, mostly by itself.

1. Open **Home > Setup Check**. On top: press **FIX IT ON ALL TOONS**.
2. Close every EverQuest window.
3. Double-click Fix crashes on your desktop and read what it says. It gives the bots the lowest picture. For your own folder it asks: n is the nicer one. At the end it locks your settings: press Enter for yes.
4. Start the game again.

*It worked when:* Each toon answers with 60 in front, 30 in the background. Those who log in later get it, too.

If not:
- You want it as it was: **Put it back**. The desktop icon keeps a copy of each file it changes, next to it, with .bak at the end.
- What you change in the game under Options is gone after the next start: eqclient.ini is locked. Start Fix crashes again and type u.
- The pictures of the other toons are too slow for you: a higher number behind In the background, and press the button again.

#### Make one file for the AI
Everything about your setup in ONE file. You never need to upload anything else.

1. Log on the toons it is about.
2. Open **Help > One dump for the AI**.
3. Two computers: press **BOTH computers in one**.   One computer: press **Make the one dump**.
4. Wait until it says DONE. It can take a few minutes.
5. Press **Show me the file**. The folder opens and the file is marked already.
6. Drag that file into the chat with the AI.

*It worked when:* A green line with the name and the time of the file.

If not:
- The other computer stops answering: you get the file with your half all the same. It says so in the first line.
- The button for both is not there: both computers have to be LINKED and have the SHARED FOLDER, see "Connect two computers".
- The file is full of your own setup. Do not post it in public.

#### Something does not work
EQmanager looks for faults by itself and can mend many of them.

1. Open **Home > Troubleshoot**.
2. Begin at the top: red is broken, amber is worth a look, grey is only information.
3. Press the button beside it. It says what it will do, and makes a backup first.

*It worked when:* The line is gone when you look again.

If not:
- It is not in the list: make a dump and describe what you did and what happened.

#### Make the game itself run better
Compares your settings with the Optimization guide.

1. Open **Home > Setup Check**.
2. Read what is marked. Each line says what it does.
3. Press **Set** or **On** beside a line. Nothing is written before you confirm it.

*It worked when:* The marks turn green.

If not:
- You want it back: **Revert this change**.

#### Fill the database
Reads your old logs, the maps of the game and the data of TurboMobs, and sends one toon to look around.

1. Open **Home > Fill the database**. On top stands what is due: press **DO IT**. Once a week is enough; when it is time, it is said in red at the top of EQmanager.
2. Or tick Let my toons do these by themselves.
3. Merchants: press the name of a toon who stands in the Plane of Knowledge, then **Read all merchants here**.
4. Words of NPCs: bring him into a peaceful city, then **Talk to the NPCs here**.
5. New zones: **Scout tour through all zones**. He is ported from zone to zone, looks, and goes on.

*It worked when:* It says READY and what was found. The green line in **Home > NPCs and factions** grows.

If not:
- No answer: PowerShell is blocked on this computer.
- The scout died: he goes on with the next zone when you start the tour again. Zones of this week are left out.
- Press **STOP** at any time: he goes to the Temple of Marr.
- FRIENDS: **Make a file for a friend** makes one zip, no names of toons are in it. His file belongs into your Downloads folder, then **Read the file of a friend**.

#### The database that grows by itself
While you play, all toons write down what they see: NPCs, corpses and what was in them, merchants with prices, and what NPCs say. It is the truth about this server.

1. You need not do anything. EQmanager and the bot watcher have to run.
2. Open **Home > NPCs and factions**: the green line says how much there is.
3. Want it to grow faster? Open corpses and merchants, and hail NPCs.

*It worked when:* The numbers in the green line grow. The epics believe it more than the public data.

If not:
- It is in every dump, and in the zip of **Database for my AI**. No names of your toons are in it.

#### Give your AI the big database
NPCs, drops, quests and zone lines, with everything we know, in one zip. For an AI that can open files.

1. Only once: fetch the database, see "Look up an NPC, or what raises a faction".
2. Open **Help > One dump for the AI**.
3. Press **Database for my AI** and wait until it says Ready.
4. Give the zip to your AI, together with your dump.

*It worked when:* It says where the zip is and how big it is. Nothing of your toons is in it.

If not:
- "The public database is not on this computer yet": open **Home > NPCs and factions** and press **Get the world data**.
- Your AI can only open web pages: give it the folder "ai" on the GitHub page of EQmanager.

#### Look up what we know, and add to it
A small database of facts about Project Lazarus and its tools, each with how sure it is. The AI reads it in every dump.

1. Open **Help > What we know**.
2. Type a word into the search, or open a topic.
3. You know something new: open the line **Add a fact yourself**, write it, and press **Save the fact**.

*It worked when:* Your fact is in the list and in your next dump.

If not:
- A fact is wrong: add the right one, and say in it what is wrong. The AI corrects it.

#### Write down a rule, so that a mistake never comes back
Every AI that works on this reads these rules first.

1. Open **Help > What we learned**.
2. Click **Add one yourself**.
3. Write what went wrong and what the rule is from now on.
4. Press **Save it**.

*It worked when:* It stands at the top of the list and in your next dump.

If not:
- Only the rule is needed, the first box may stay empty.

### Keeping it up to date

#### Keep your own pages: My additions
A folder that no update ever touches.

1. Put your own page (a .lua file) into Config, EQmanager, My additions.
2. Start EQmanager again. The page stands in the group Home.
3. Did you change a file of EQmanager itself? After an update your version lies in My additions, Files I changed.

*It worked when:* Your page is in the menu.

If not:
- The page does not show: look at the list of modules in Setup, it says what is wrong with it.

#### Get the newest version
For everybody who has EQmanager from GitHub. A backup is made before anything is changed.

1. Open **Setup > Updates**.
2. Press the button to check for updates.
3. Something new is there: press the button with the new version on it.
4. Press **Restart it on every toon**.

*It worked when:* The new version number stands at the top of the window.

If not:
- Something is worse than before: **Roll back** brings the old one back.

#### Put in a version that you got from the chat with the AI
One download and one double-click, for both computers.

1. On the computer that has the shared folder: click the file  EQmanager-  with the number in the chat. It lands in your Downloads folder. Do NOT unpack it.
2. Go to the Windows desktop and double-click the icon  Update EQmanager .
3. Type  Y  and press Enter.
4. Wait for  ALL DONE , and press a key.

*It worked when:* The game does not have to run. The other computer gets it by itself about a minute after you log in there.

If not:
- You want it on the other computer before you log in: double-click the icon  Update EQmanager  there, too. It takes the new version from the first computer, which has to be switched on. Nothing to download.
- There is no icon yet: the first time you unpack the zip and double-click  1 - INSTALL on this computer , on both computers.
- EQmanager does not start again by itself: something is still running. It waits for that. Or type  /lua stop EQmanager  and then  /lua run EQmanager .
- The other computer does not follow: EQmanager has to run there, and the line SHARED FOLDER has to be green.

#### Bigger text, other colours
Only how EQmanager looks. Nothing in the game changes.

1. Open **Setup > Look & feel**.
2. Text size: the **100%** row with - and + .
3. Choose a look, or change single colours.

*It worked when:* It changes at once.

If not:
- Too much changed: **Back to the shipped colours**.

### Every page in short

#### Bank vaults
For a while: a big vault into every place of every bank of the team that is logged in.

- It stands on top of Home > Next session. Press START: COUNT THE PLACES.
- It shows the sum first. Nothing is bought before you press YES, MAKE THEM.
- Vaults that lie in his bags already are handed out first.
- Log the mule in, too: he has the ore, and he gets the tradeskill things afterwards.

#### BiS
Best-in-slot checklists for every toon at once.

- Checklist: pick a list (a zone or tier) - green has it, teal has a later upgrade, red missing.
- from <toon> gives a spare from another toon (tradable ones only).
- Who needs it: type an item to see who needs it and who has it.
- Spells: a column per toon like lazbis - a green check for each spell it has, a red cross for each missing, where to get it; Missing only hides the rest.
- Lockouts have their own view. The epics are on Home > Epics.

#### Bots
Is every toon's bot watcher reporting?

- Green: reporting. Red: not - press Start for that toon (or Start all).
- The banner's Bots chip shows the same at a glance.

#### Burns
Fire E3's burns, and edit what is in each one.

- Quick, Long and Full fire those burns on the group.
- "Stop after N seconds" ends the burn on time.
- Which burns are on cooldown? asks E3.
- Edit a burn to change what it fires.

#### ButtonMaster
Your ButtonMaster bars and buttons, and what each runs.

- Pick a set to see its buttons and commands.
- Run one here, copy it to Commands, or make it a social.

#### Captures
What EQmanager gathered about the Lua tools you run.

- Every running tool is captured once a session by itself.
- Capture it again redoes one; the summaries go in the one dump.

#### Clean up
A clean-up that is done once: tribute, selling, old quest things.

- It stands on top of Home > Next session. START: SHOW ME FIRST looks and shows all of it.
- Nothing happens before YES, DO IT.

#### Commands
Your E3 commands as buttons, a box for any command, and what you ran lately.

- Click a button to run it (E3 passes it to the group the way your hotkeys do).
- Type any command in the box and send it to whoever "Send to" says.
- Add your own buttons.

#### Control panel
Drive every toon from the one you play, on this computer and the other one.

- Tick Show the control panel: a small window stays on the screen.
- Choose who, then press what they do. STOP stops everyone.
- Two computers: LINKED and SHARED FOLDER have to be green here.

#### Corruption
Corruption resistance of each toon, and where it comes from.

- Open a toon to see each piece that gives it.

#### Database
Everything your crew can use - clickies, discs, spells, AAs - and who has each.

- SCAN MY TOONS (at the top) makes the toons look through their gear, bags, discs and spells.
- Search for an effect (haste, a buff, a cure) to see who has it.
- Use fires it on that toon; Use bars puts favourites on a bar.

#### Discord
Posts to your own Discord channel.

- Paste the link of your own webhook and press Save the link.
- Send a test message, then tick what shall be posted.

#### EQ settings
EverQuest's own settings (eqclient.ini), each explained.

- Sections on the left, settings on the right with buttons for their values.
- Save writes it (a backup first); EverQuest reads it at start.

#### Epic pieces
Every toon loots the pieces of his own epic, and nobody else takes them.

- It works by itself while the tick is on. Open a toon to see what he still has to loot.
- Take the tick away: every rule of TurboLoot goes back to what it was.

#### Epics
Who of the team has which epic, and the way to the next one.

- It fills itself after the world data was fetched (Home > NPCs and factions).
- Open a toon, then an epic: what is needed first stands first.
- DO IT: laznewb's steps, done by themselves. Begin with Do ONE step, and watch.
- YOUR TURN says what you have to do. Then I did it, go on.

#### Favorites
The Lua tools players use most, with their commands as buttons.

- Pick a tool: start it, and press its commands.

#### Fight details
One fight at a time, in full - pick it from the dropdown or step through them.

- Pick a fight in the dropdown (newest first; type part of a mob's name in its filter), or use Older / Newer.
- All fights, This session or Today keeps the list short.
- Underneath: Summary, Toons (click one for every ability), Mobs (click one for who hit it and how), Taken, Heals, Casting, Timeline.
- In Fight stats, Show in Fight details opens a fight here.

#### Fights & DPS
Every fight from every dump file (earlier sessions too), with trends - and each fight broken down to the last ability.

- Overview: trends over time (is the group getting better?).
- Fights: every fight - click one for its details (Toons, Mobs, Taken, Heals, Casting, Timeline).
- Break it down: by zone, mob, hour...; Toons: each toon over all fights.
- Filters at the top: session, today, 7 days, bosses, burns, a mob.

#### Fill the database
Programs that fill the database of this server: old logs, maps, other tools, and tours of one toon.

- On top: what would fill the database now. DO IT does one of them. Or let your toons do them by themselves while you stand in a town.
- Press Read all of it, once on each computer. It takes a while, go on playing.
- Tours: press the name of a toon first. Merchants and talking: bring him into a peaceful city.
- Scout tour: he visits every zone that has a port, alone. Stay at the computer.

#### Folders
Your folders and files, from inside the game.

- Set the dump folder; browse and open folders.

#### Food and water
Food and water of the team: what everyone has, and where it goes.

- It works by itself: below 100 rations or flasks a toon fills up to 1,000 when he stands still in a safe zone.
- Fill up everyone now: the same at once.
- The best food of the class: Search the Bazaar, look at the total, then Buy.
- Too much of it: Sell everything over 1,000.

#### From your AI
What your AI sends to EQmanager: a small file, found in Downloads by itself. You say yes or no, and there is Undo.

- Download the file your AI gives you. The top line blinks: press Look at it, then YES or NO.
- Tell my AI how to do it: copies a text for the chat with your AI.
- Undo takes a pack back.

#### Game files
Every EverQuest file that holds your UI and settings, in plain words.

- Read what each file is and where EQmanager changes it.
- Back up every toon's files now before big changes.

#### Group setup
Buffs, gems, augments, reagents, bags and hotkeys of the group at a glance.

- Choose a view at the top.
- Red marks what is missing.

#### Guides
Guides and links for Project Lazarus.

- Copy the link puts it onto the clipboard: paste it into your browser.

#### Help
Every command, variable and E3 setting, searchable.

- Type in the search box; each command has what it does and an example.

#### Home
Everything EQmanager found, at a glance: your folders, your toons and what each one has.

- Look down the list of toons: each says whether it has an E3 ini, a scan and an EQ log.
- A missing folder shows red: fix it in Setup > Folders.
- Click a toon to open it in Toons.

#### Hotbars
What is on each toon's EverQuest hotbars.

- Pick a toon: each bar and its buttons, socials by name.
- To change a hotbar, use the Actions window in game (Ctrl+A).

#### Instructions
How to use every part of EQmanager, step by step.

- Type what you want to do, or open a heading.
- Take me there opens the page it is about.

#### Inventory
Every toon's gear, bags and bank, laid out like EZInventory - and trading between toons (never No Drop items).

- SCAN MY TOONS (at the top) scans every toon; with the tick "their banks, too", each walks to the nearest banker, opens the bank and walks back (EverQuest shows a bank only after it is opened). Last scans says how old each toon's scan is - hover one for what is missing.
- Pick a toon in the dropdown at the top; Search narrows its Bags and Bank to matching items.
- Equipped: the paper doll. Bags and Bank: Table View (each bag a section, a Trade button per item) or Visual View (the icons).
- All Characters: search every toon at once; Hide No Drop, where it is (worn, bags, bank) and which toon narrow it.
- Right-click any item: Trade To a toon, Ask them to send it to you, Who else has it, Copy name, Add a note. No Drop shows greyed.
- Hover an item for what it is for: quest turn-ins (Tier 2 armor so far), which of your toons it helps, and your own note. Rows marked [T2 armor] or [note] have more in the tooltip.

#### Layouts
Each toon's window layout (where every window sits).

- Pick a toon and a window: position, size, open, locked.
- Save writes it (a backup first) - log the toon out first so EverQuest does not overwrite it.

#### Live DPS
The fight now (or the last one): everyone's damage, live.

- Watch it during a pull - bars are each toon's damage per second.
- Click a header to sort; Live is the last few seconds, Avg the whole fight.

#### Look & feel
How EQmanager looks: its style, colours, text size, icons and what starts closed.

- Pick a look (Clean, Bold, Compact) and change any colour or size by hand.
- Switches here: dropdown sections start closed, minimized windows become icons, these how-to boxes.

#### Loot
What your toons have looted and sold.

- Choose a session.
- Income shows what it was worth, by zone and by toon.

#### Loot sync
Copy TurboLoot's item rules into E3's loot file.

- Look at the plan: new items, changed ones, the same.
- Untick any you do not want, then Save (a backup first).

#### Lua tools
Every Lua tool in your lua folder: start, stop and tune it.

- Pick a tool: Start, Stop, Restart, its commands as buttons, its settings files.
- Groups by kind (gathering, movement, loot...).

#### Macros
Your MacroQuest macros, with Run and End.

- Run one here; send /mac <name> from Commands to start it on other toons.

#### Maps
EverQuest's maps and World Atlas, you and your group on them, and Nav to.

- Zone map: +/- (buttons or keys) and the slider to zoom, drag to move, click a spot then Nav me / Nav everyone.
- The zone dropdown lists every zone by part of the world - pick one to look at it (type in its filter to narrow it); the search box and the Atlas open zones too.
- Nav to lists places (banks, merchants, quests) and named mobs; Spawn watch tells you when a named pops.

#### Mule & trader
One toon holds the things of all, and supplies the one who has the shop in the Bazaar.

- Write in who the mule and the trader are. Both have to be scanned once: log them in, press Scan.
- The big button on top: everybody who is on gives the mule his tradeskill things and what you decided for him. He puts it into his bank, sorted.
- TO DECIDE: what nobody has decided yet. Once for each thing: stays, bank, mule or sell.
- GIVE TO THE MULE: single things, ticked by hand.
- What an ini uses, an epic needs or armor is made from is not offered. Show what they keep tells why.
- THE TRADER: his prices, and whether somebody asks less. RESTOCK brings him things from the mule.

#### NPCs and factions
Where an NPC stands, what raises a faction, and how NPCs feel about each of your toons.

- The first time: press Get the world data, and wait until its window says ALL DONE.
- Type a part of the name of an NPC or of a faction.
- Open a faction: green raises it, red lowers it.
- Walk there goes to an NPC in the zone you are in.

#### Next session
The task list, the armor trip, and sorting the bags.

- Ticked tasks get done, the others are left alone.
- START does the ready ones, Go hand in the armor makes the trip.
- Something stopped: read why at the top, then Fix it.
- Further down: Organize inventory by itself.

#### Old gear
Everything in the bags and banks that is not worn: what is it good for, and what shall become of it? You choose, piece by piece or a whole group.

- + opens a group.
- Press what shall become of a thing: Keep, To the mule, Sell, Turn in, Destroy.
- DO WHAT I CHOSE does it, after one more yes. What you did not choose stays.

#### One dump for the AI
One file with everything, to upload to the AI.

- Tick what goes in (each shows its size).
- Make it, then upload "EQmanager - everything for the AI.txt".

#### Plugins
MacroQuest plugins: which are loaded, and load or unload them.

- Load or Unload on this toon, or on every toon.
- Tick to keep the change after a restart.

#### Progress & raids
Are the toons ready for a raid? AAs, health, armor class, and how far each one is.

- Compare the toons in the table.
- Click a header to sort.

#### Radix
The Radix, step by step: where he stands, what is missing, and the way there.

- The golden line says what comes next. TAKE US THERE brings everybody who is logged in.
- Get it from: another toon of yours has it and hands it over.
- The whole way: all steps, to read.

#### Raid
Choose who the raid assists (E3's RaidAssist).

- Pick the raid member to assist; Nobody clears it.
- Tell the raid if you like (/rs).

#### Report
A plain text description of your setup, for the AI.

- Write it, then upload it.

#### Report a problem
Tell the author about a fault, or keep it for your own AI.

- Write what happened.
- Look over the report: names and folders are taken out.
- Send it, or keep it for yourself.

#### Runs
Runs that you do again and again: EQmanager does them while you look on.

- Tick who goes along, and what comes after the last named.
- Press START. The first time better "only one step", again and again.
- You stopped, everybody died, or there was an update: press GO ON. It knows what is open and who is dead.
- Something goes wrong: do that step by hand, and make a dump. What you did is written down for the AI.

#### Search
One box for everything: who has an item, mobs you fought, spells, AAs, guides and facts.

- Type a word: pages, items, spells, commands and settings that fit are listed.
- Click a hit to go there.

#### Setup
The first-run steps: where your E3 inis are, which toons are your crew, your server.

- Find the folder with the E3 inis (it usually finds it).
- Tick the toons in your crew.
- Save.

#### Setup Check
Is the game set up the way the Optimization guide says?

- Read what is marked: each line says what it does.
- Set or On changes it, after you confirm.
- Revert this change brings the old value back.

#### Skins
EverQuest's UI skins: which toons use which, load or check one.

- Load one now, or put the default back.
- Check one finds the usual reasons a skin fails to load.

#### Socials
Make and edit EverQuest socials (hotkeys) for any toon.

- Pick a toon and a page; click a social to edit it.
- Helpers add /pause, %T (target), %M (pet) and commands.
- Save writes it to that toon's file (a backup first).

#### Soul augments
The Sated Soul for tanks, The Tranquil Soul for everybody else: who has one, and how to make one.

- Open a toon: what he has of the parts, and who else has some.
- Bring him the parts, then press Make it. It works with what is there, more can be fed later.
- What is missing: Search the Bazaar, look at the total, then Buy.

#### Toggles
E3 on and off, and the E3 switches your inis check.

- Pause or resume E3, reload the inis.
- Flip a switch (on/off) for whoever it is for - the crew, the group or one toon.

#### Toons
Everything about each toon from its scan: stats, gear, AAs, spells, focus.

- Pick a toon; SCAN MY TOONS (at the top) refreshes all of them.
- Each view (Stats, AAs, Spells, Clickies, Focus effects, Upgrades...) explains its own numbers - hover a name.
- Stats explained says what every number means for that toon's class.

#### Triggers
A line in the log shows a text on the screen or starts a timer.

- New trigger makes one. Test this line tries it.
- Triggers of EQLogParser can be brought in.

#### Troubleshoot
Every problem EQmanager can find, worst first, with a fix button where it can.

- "NOTHING FOR YOU TO DO": then there is nothing. Else your things stand below it, and "DO IT FOR ME" does what can be done by a button.
- Press a fix button to fix it (it says what it will do, and backs up first).
- Check everything again after you change something in game.

#### Turn-ins
Hand items to an NPC from any toon.

- Pick a preset (an NPC and its items) or make one.
- Turn them in on <toon> does it on that toon.

#### Type 12 augments
The type 12 augments (hexes): who has which, who needs one, and which Anguish item makes it. Below: the Research Jars.

- The table: a colour and a word for each toon and each augment. MAKE = he has the item, take it to the NPC in Hardcore CT. NEEDS = he has no item yet.
- Click a name: his whole list, what is missing on top, with the Anguish item for it. Take the tick away from what he shall not have.
- Leave the tick at "They take the jars by themselves".
- Play in Hardcore zones from tier 3 on: the toon with the fewest jars takes the next one.
- Has a toon handed his in already and has no hex yet: press "He has handed them in".

#### Updates
Get the newest EQmanager in two clicks.

- Check for updates shows what is new.
- Update to <version> downloads it, checks it, backs up your folder and puts it in.
- Restart EQmanager here, or on every toon.
- Something wrong after an update? Roll back from Backups.

#### What to farm
What your toons really need and what sells well: where it drops, its numbers, and what lies right here.

- Press LOOK. Hold the mouse over a thing: its numbers, and against what your toon wears now.
- RIGHT HERE has what this zone drops for you, One zone away what is next door.
- MOST IMPORTANT leaves out what somebody has outgrown. Extras and Outgrown still have it all.
- FOR SALE: first what one of your own toons has and another one needs, then what somebody sells. It shows the sum before it buys.
- Sells well: what a vendor or the Bazaar pays. Add what you know yourself, x takes one out.
- Show alerts: big letters when a piece lies on a corpse or a named mob is up.

#### What we know
What was found out about Project Lazarus and its tools, and how sure each fact is.

- Search for a word, or press how sure it has to be.
- You know something that is missing or wrong? Add a fact yourself. It is in your next dump, and the AI builds it in.

#### What we learned
The mistakes that were made, and the rules from them.

- Search, or open a heading.
- Add one yourself: it is in your next dump.

#### Where is it
Find any item on any toon, pick it up or give it away.

- Type a part of the name, or a group like blacksmithing.
- Pick up puts it on that toon's cursor. Give to... hands it to another toon.
- Click a toon below to look into his bags.

#### Who gets it
What was left in the corpses, who needs it, and one click to send him.

- Look who needs a thing: a green name is in the zone.
- Click a name: this toon goes to the corpse and loots it.
- Somebody else: every toon who is in the zone.
- Tell the group, or the raid: says in the chat who needs it and for what.
- In a raid: a thing that somebody calls out in the raid chat, and a corpse that you have open, are in the list too. Somebody else shows the players of the raid.

#### Windows
Fewer windows: how to put each tool's window away.

- Show / hide for tools that have it; Stop it here for the rest.
<!-- end of DIRECTIONS -->

</details>

## Two computers

Start EQmanager on one toon of each computer. They look for each other over MacroQuest's own network, and the Control panel says **LINKED** when it works.

A shared Windows folder makes it more reliable. Create `lua\EQmanager\personal.lua` on both computers with the folder in it:

```lua
return { sharePaths = { 'C:\\EQshare', '\\\\YOUR-PC\\EQshare' } }
```

Don't use a folder that OneDrive or another cloud service syncs.

## Updates

In EQmanager, open **Updates** and press **Check for updates**. It downloads the release, checks that it is the right file, backs up your EQmanager folder first, and can roll back. Your `personal.lua` is left alone.

## Using an AI with EQmanager

EQmanager is made so that any AI can help you with it, without starting from zero:

- **The rules and our mistakes** are in it, so that yours doesn't repeat them.
- **What we know** is a small database of facts about Project Lazarus and its tools. Each fact says how sure it is, from "seen in the game" to "only guessed".
- **Your own notes and facts** are added to it in the game (**Help > What we learned** and **Help > What we know**).

**Three ways to give it to your AI:**

1. **Your setup:** in EQmanager, press **One dump for the AI** and give it that one file. The rules and the facts are at the top.
2. **Everything we know:** give it this link, if it can open web pages: `https://github.com/illushan/EQmanager/tree/HEAD/ai`. The [facts](ai/FACTS.md), [rules and mistakes](ai/LESSONS.md), [epics step by step](ai/EPICS.md) and [boss plans](ai/BOSSES.md) are there.
3. **The big database:** NPCs, drops, quests and zone lines. Fetch it once in EQmanager (**Home > NPCs and factions**), then press **Database for my AI** on the page **One dump for the AI**. You get one zip for an AI that can open files. It is your own copy and is sent nowhere.

If your AI works on the code itself, `AGENTS.md` and `CLAUDE.md` in the EQmanager folder tell it where to begin.

## Play by the rules of your server

EQmanager does a lot by itself, so know the rules where you play. On Project Lazarus ([server rules](https://www.lazaruseq.com/pages/server-rules)):

- **No AFK killing.** Stay at the computer and watch while your toons fight, also when an epic goes "on by itself". After 20 minutes without a sign of you it asks, and without an answer it brings everybody to safety and stops.
- **Six toons at most** may be out questing or fighting. The others stay in a zone without fights.
- **No warping, no speed hacks, no ghost killing.** EQmanager has none of that: your toons walk, or use the server's own port NPCs.

Where a button could break one of these, EQmanager says so before it does it. It can't see everything: you are responsible for your toons.

## Your privacy

- The update check only downloads one small file from GitHub.
- A bug report is sent only when you send it. Toon names, computer names, Windows folders, emails and IP addresses are taken out first. Look it over before you send it.
- **The AI dump is different: it is full of your own setup,** including toon names and inis. It stays on your computer, so be careful where you post it.

## Something broken?

Use **Report a problem** inside EQmanager, or open an [issue](https://github.com/illushan/EQmanager/issues). Say what you pressed, what happened, and which version you have.

## Thanks

- The BiS lists come from lazbisalt (MIT licensed, included in `lib/bis`).
- Several features follow the way EZInventory, TurboLoot, AdventureTime and LazCraft do things. Thank you to their authors.

The full list of changes is in `README.md` inside the EQmanager folder.
