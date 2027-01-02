# Rules, and the mistakes they came from

Read this before you build, change or advise anything. Every line is something that really went wrong.

## Before anything is built or changed

- **Look what the tools he has already know (their databases too) before fetching it from somewhere.**
  Because: Before a program for the epics was made it turned out that laznewb, which he has, holds exact steps for eleven classes.
- **Read how the tools he has do the job (EZInventory, TurboGive, AdventureTime, LazCraft...) and copy the steps that work. Write down where they come from.**
  Because: Bank and trade code was written from scratch and failed in the game, although three of the player’s tools did it already.
- **Look into EQmanager’s own files and the lessons first: grep for the item, the NPC, the zone. Then the web.**
  Because: Three hand-ins were refused over two evenings for want of faction. EQmanager’s own lib/itemuses.lua had said “Dranik Loyalists: Ally” for weeks.
- **Search before saying that something does not exist. For Project Lazarus: lazaruseq.com/alla (NPCs, items, factions), lazaruseq.com/magelo (characters; a person has to open it, the site forbids programs).**
  Because: The player was told that nothing lists the factions of NPCs. The server has its own database, and he had to point to it.
- **An address from the web is checked on a page of today, and never stands alone: have a second and a third. The message names what really happened.**
  Because: The download of the world data used an address from an old page. It did not exist any more, and the message blamed the player’s internet.
- **His rule, 30 Dec 2026: when a problem is found and fixed, look right away where else the same kind of problem can be (all classes, all toons, all lists) and fix it there too. For the epics: one engine for all, and every list of every class is played through in the test.**
  Because: A fault was found with one class. The same fault lay in the lists of the others: three of them would have sent a toon in circles for ever.
- **Two failures at the same place: stop and find the cause. A repeat without a change is not a fix.**
  Because: A hand-in, a trip and a swap were each tried again and again with the same result.
- **Say “seen in the dump” or “I think”. Check the number that proves it before giving the reason.**
  Because: A cause was called certain (“his bags are full”) and was wrong: 60 slots were free. It was in the dump.
- **Look at the rules of the server before a new automatic job (lib/facts.lua, topic rules). Where a feature can be used against a rule, it says so, on the page and in the public README. Nothing is hidden from the people who download it: it is their toon that gets banned.**
  Because: Dozens of automatic jobs were built before anybody read the rules of the server: no killing while away, six toons at most.
- **Before giving up on a place, look at every column of the table. A way that somebody has really walked beats every way from data: X.proven.**
  Because: For many old zones the public data says that two zones are neighbours, but not where: the number is 999999. The place where one lands was in the same table all the time and had been left out.
- **Compare names without capitals. A line without a place is the last choice: first what was walked, then what has both numbers, never a ship.**
  Because: The planner took ways whose place nobody knows (0|0|0 in the data), and missed the stones of the Plane of Knowledge because they are written PoKnowledge.
- **A lesson is only learned when the whole program was searched for the same mistake. After each new lesson: grep for it everywhere, epics, runs, armor trips and the scripts of the toons, and put the cure into ONE file that all of them use (A.stand, lib/comeback.lua, lib/lootpause.lua).**
  Because: The safe way of fighting and the coming back after a death had been built for the library run only. The epics and the armor trips went on with the old mistakes: running after mobs, and "not there any more" = dead.
- **Before a list is run: ask the data who really drops it, and go for him first (W.drops, I.best). tests/audit_epics.lua checks all lists against the data.**
  Because: At 104 of 134 farm steps the toons killed whatever was nearest, although the public data says who has the piece, sometimes one kind five times as often as the others.
- **Everything that is seen in the game is worth keeping (lib/collect.lua, Config/EQmanager/Seen data). What was seen here goes before the public data, and the public data before the guides.**
  Because: The public data is from another server version: zones, places and drops can be different here. What the toons see every day was thrown away.
- **Before something is searched far away: look what the tools on his computer have brought along (lib/toolread.lua). Old logs and the maps of the game are data, too (win/scan.ps1).**
  Because: Respawn times and placeholders were missing everywhere, and they lay on his computer all the time: TurboMobs had brought them along (alla_seeds).
- **Two commands that name the same thing need not count the same way: try it once with a value where it makes a difference (east, not north). X.face() in lib/crossing.lua is the only place where it is turned round.**
  Because: At every zone line to the east he ran west, for two minutes and more, and the group stayed behind. The direction was read with the clock (Me.Heading.Degrees) and given to /face heading, which counts against it. South and north were right by chance, so it was not seen for weeks.
- **Read the old logs first (Home > Scans), before guides for another server.**
  Because: Nobody knew how to raise the Dranik Loyalists, how the Tormentors are started, or that there is a nightmare in the Nightveil. All of it stood in his own old logs.
- **What only helps may never stop what it helps: pcall around it, one line into the log, and on.**
  Because: A slip in the search for Call of the Hero would have stopped a whole armor trip.
- **In a dump take the FIRST section with a name, or the one with the latest time in it.**
  Because: I read an old copy of a log: in the dump the newest comes first, and older ones are rolled in at the end.
- **What stands in a pcall is run once in a test exactly as it stands in the program.**
  Because: A name that does not exist at that place, inside a pcall: it would have failed without a word, and the records would have been without damage.
- **What learns from a player is tested with a REAL recording of a player, not only with one that I made up. The recording stays as a test (tests/data_tacvi_401.txt).**
  Because: The builder was right with my own example, and with the first real recording (Tacvi) it would have tried to kill the quest NPC, taken a boss who comes back for dead, and made four bosses out of four helpers.
- **A running script is stopped by a word in a file, and the word is left by ANOTHER script (stopit.lua).**
  Because: Stop the orbs, Stop the scout and the stop of the second group never arrived: MacroQuest does not start a script that is running already.
- **Not to be seen is not dead. Dead is who stays away for longer than he ever does, and only one place in the program decides it.**
  Because: A boss who vanishes or makes copies of himself was written down as dead in the first moment without him. After Stop and GO ON the run would have left him out.
- **Before something is handed in, sold or destroyed: is it attuned, and does the ini of this toon use it? Then it stays. And the first piece is a test: no reward to be seen, not one more.**
  Because: Everything of Tacvi was to be handed in, by a ready command. The toon who was to carry the second pieces heals the tank with just such a piece out of his bags: it would have been gone.
- **What the program has made for him carries the number of the maker. A newer maker makes it anew from the recording, keeps his own words, and says so.**
  Because: His saved Tacvi run came from the first builder: kill the quest NPC, four helpers as bosses, four questions. I had said that saved runs get better by themselves, but only single fields were added.
- **Before an ini is changed: which folder is it from ("e3 Bot Inis" is the one in use), and when was it changed last? Then compare it with the other copy.**
  Because: The dump holds two inis of the same name: the one in use, and an old one in another folder. The old one was read first and would have been the base of a new ini.
- **One switch can kill a whole section. After a change look at everything that hangs on it. The ini check says it now.**
  Because: A healer was set back to Assist Type=Off, and two of his click items stayed behind in Melee Abilities. They did not fire once for three days, and nobody was told.
- **What may be there twice is looked up place by place, and picked up from that place.**
  Because: An item looked up by its name is only the first one of that name. A toon who wears one and has a second one in his bag seemed to have none.
- **What our own watchers can see with their own eyes (the open corpse) is taken from there. The other tool only has to leave the thing where it is.**
  Because: Loot for the right toon hung on a line in the log of another tool, and on a rule in its list. With the rule IGNORE there is no line at all.
- **Something that takes loot by itself looks first whether everybody there is his. Somebody else there: only when he says so.**
  Because: His toons were in a raid with other players when the jars dropped.
- **Bank means both: his own and the shared one.**
  Because: The bank of a toon was searched, and the thing lay in the shared bank.
- **Each ini is checked for double sections with the mark taken off, also each ini that is given out (lib/inifix.lua). Who does not answer: look first whether E3 runs on him at all.**
  Because: E3 quit on the mule at every login: [Misc] stood twice in his ini. 29 inis had it, seven of them were made by the AI out of such a file. Nobody saw it: the check did not know the mark (BOM) at the beginning of the file, so the first [Misc] did not count.
- **A window that is minimized or covered is not drawn. Then the number of the game itself counts.**
  Because: One toon had 1 picture a second for hours and nobody was slow.
- **First: is there a crash file of that time? All in the same moment without one is the connection (lib/wentoff.lua). What he says about it counts more.**
  Because: Toons that go off look like a crash.
- **A share of the time is divided by real time. A number that is told to him is worked out a second way first.**
  Because: It was said that drawing takes 17% of the time on the laptop. It was 5%, and 24% on the desktop: one look had lasted several seconds and was counted as one.
- **Whether the GAME stands still is seen at its pictures, not at a script. Before something is blamed: did anybody else feel it at that moment?**
  Because: A page worked for 14 seconds, and it was said that the game had stood still. The other script of the same toon had felt nothing: the game went on.
- **A number from outside is checked before anything is learned from it. None is none, not zero and not the worst.**
  Because: The number of MacroQuest was "infinite" on one computer, and every job was held back eight times longer because of it.
- **What is checked for one computer is checked for the other one, too, before it is called done.**
  Because: The picture of the bots was checked on the desktop and was fine. On the laptop all 28 newer race models were on.
- **What costs speed is found by comparing the seconds with it and the seconds without it, not by how long it takes.**
  Because: A job that took long looked guilty and cost nothing. One that took 5 ms cost half the speed.
- **Whoever looks for what is missing begins with the whole list, never with what is there.**
  Because: In the library the Shaman lay dead, and the group went to the boss without him and wiped. The list of the group had only those who stand in the zone, and a dead one does not stand.
- **What is running keeps its old version until it ends. A button asks whether the other side can do it, and says so when it cannot.**
  Because: PAUSE did nothing: EQmanager had been updated while a run was going on, and the run was still the old script.
- **Before something is recommended: can he get it, and what does it need first?**
  Because: An AA was recommended for two healers. One of them cannot buy it: it needs ten ranks of another one first.
- **Count all coins. And when a number does not change where it should, look for where the change is, before it is called a display error.**
  Because: The symbol maker borrowed 36,539 platinum from another toon. He had 797,000 in gold, and the merchant took the gold.
- **Before something is recommended: is there a cheaper way to the same thing?**
  Because: Planar Power was recommended for more wisdom. An AA for wisdom alone does the same for a fraction of the points.
- **Everybody has it: look into the AAs before it is called a buff. A number that is left over has a name somewhere.**
  Because: The +25 to the caps was called a buff, because every main toon had it. It is an AA (Gift of the Keepers), and its words stood in the scan.
- **Do not build a program that reads those pages by itself. What is free to download: the database of EQEmulator (github.com/peqarchive/peqdatabase), which the server is built on; it does not have the server’s own changes. For the characters: he opens and copies the page. Fully automatic only when the staff allows it.**
  Because: The website of the server asks programs to stay away from all its pages (characters and the item and NPC lists).
- **Keep what he has to upload under 30 MB. Leave out what both halves have, and the code of other tools.**
  Because: Two dumps glued together would have been 58 MB: too big to upload.

## How the game really behaves

- **No argument may begin with a minus sign. Write m709 and turn it back.**
  Because: /lua run with an argument like -709 never started the script. Four trips stopped there, no error was shown.
- **In a fight = COMBAT and an NPC on the extended target within 200.**
  Because: Me.CombatState stays COMBAT for minutes while a mob far away still hates the toon. Toons refused to travel and were left behind.
- **Take the nearest one with Navigation.PathExists.**
  Because: The nearest banker stood on another floor, with no way to him.
- **Put the new piece straight onto the slot, the old one comes onto the cursor, then into a bag.**
  Because: Taking worn armor off first left it stuck on the cursor.
- **Pick up with a /shift click; part of a stack by the quantity window (EZInventory, TurboGive).**
  Because: A /ctrl click takes nothing out of the bank.
- **Try three times with a wait, then count the item. The count decides, not the cursor.**
  Because: One /autoinventory was not always enough, and “are the bags full?” was a false alarm.
- **A MacroQuest command is proven only when it was seen to work here. Have a second way, and write down what the game answers.**
  Because: /removeaug did nothing in the player’s MacroQuest. It has been broken and mended in several versions.
- **A place from the web is a guess until a toon has been there. Keep what worked (Session/zone lines.txt); let the player teach it by walking.**
  Because: The label of a zone line on a map site led nowhere, tried in five directions on five trips.
- **After every gear change: list what the new pieces do when clicked, see how others use exactly these, and put it in.**
  Because: New armor with clicks was worn, and no ini used them.
- **A way is only learned where one can walk. From the zones with the port NPCs nobody walks out.**
  Because: A port from the Plane of Knowledge was remembered as a way on foot, because the toon was moving when it began.
- **The public data has the new zones, the server the old ones. Compare zones by their key (lib/zonealias.lua), and look at the ports under both names. A way that was planned is only a plan: when he stands somewhere else, make a new one from there.**
  Because: The way to East Freeport went through a new Commonlands that this server does not have. The port NPC had a zone right beside it, under its other name.
- **mq.doevents, a short wait, and again, before what was heard is judged.**
  Because: What an NPC said was read one step too late: one call of mq.doevents was not enough.
- **Look each special fight up (guides, quest scripts) and give it a plan of its own: lib/epicfights.lua, with the source. Nothing known: adds first, then back to the boss, and when they never end, the boss alone. What the player sees in the game corrects it.**
  Because: One rule for all bosses was in the program. The guides say very different things: with one the adds vanish when he dies, with another the room has to be cleared first, a third begins with a hand-in.
- **Consider him before every hand-in. The standing counts the race too: some start 500 lower.**
  Because: An NPC gives everything back when the standing is too low, without a word.
- **The game has little memory to spare. Big files are written, checked and copied in pieces; let go of what is not needed and call collectgarbage().**
  Because: A dump of 29 MB was built in one piece, read back twice and loaded once more to copy it. The game on the other computer went down at that moment (likely, not proven: memory).
- **Never load a big file to learn its size or its end. Ask for the size, read in pieces, and only when the file has changed.**
  Because: The page of the dump loaded the whole old dump, 29 MB, each time it was drawn, only to know a size.

## Automatic jobs

- **A warning stands where the button is, before it does something. The words and the sums are in lib/serverrules.lua: every new button that sends toons out or lets them fight uses it, and a job that can run long asks whether somebody is there.**
  Because: The rule about being away stood only in a help text that nobody opens.
- **Count EVERYBODY who is after us (A.hunted). Begin only when each one has said that he is ready. In a run the driver stands still and fights with the group around him (A.stand), he never runs after a mob. More than 90 apart = stop.**
  Because: The first library run was a wipe. The driver counted only the mobs within 80 or 200: 3 instead of 13. He had set out while E3 of the others was still paused, was 308 ahead, and in the fight he ran after a mob, away from the healers.
- **"Not there any more" is only true in the same zone and alive. After a death: say WIPE, let the player get everybody up, then the same step again.**
  Because: After the wipe the driver woke up in another zone, the named was not there, and so he counted as dead.
- **START means: look first what is there already, and go on from it. What was reached (the open expedition, who is dead, how many buffs) is kept in a file, not only in the memory of a script. Something is thrown away only when he says so, with a button of its own.**
  Because: After a wipe, a STOP and an update he started the library run again, and it began by quitting the library that was open.
- **What the player does every time in the same way after a mishap, the program does itself. It asks only when it did not help several times.**
  Because: After a death he had to press buttons, although it is always the same: Temple of Marr, buff, return, go on.
- **Save where it REALLY goes on.**
  Because: The place in the list was saved as step + 1, also where the list jumps. After a crash he began at a wrong step.
- **A job does what its name says and nothing after it. Each test runs a job TWICE, with the things where they lie in his game. What a job needs is never given away by another one (lib/itemrules.lua, for the bank vaults).**
  Because: The vault job gave the hammer, the file and the ore to the mule at its end, and the next one had no hammer. For two days. The tests never ran it twice in a row, and never with the tools where his tools lie.
- **HIS WORDS: a button above the DO IT buttons, and then resume. Each job keeps what is done, says why it stands still, and RESUME goes on with what is left (lib/todolist.lua, L.stopped, L.resume). A new job needs: a state in cfg, a reason, a resume.**
  Because: Whatever stopped could only be begun again from the start.
- **His press comes first. What only collects is stopped for it. Busy is what works, not what has worked. And a press is never refused: it waits in the line.**
  Because: Not yet, something is going on: it was over for minutes, or it was only a price check.
- **What waits for him never holds up an update, and ends by itself after twenty minutes. Nothing may wait for something that waits. lib/peerup.lua frees the other computer.**
  Because: An update waited for a job, the job waited for him, and he could not see it: the laptop stood still for hours.
- **Not seen is not the same as full. Nothing done is never "done": it says what it could not see.**
  Because: No bank could be read, and it said: all done, 0 vaults made.
- **A script that draws or counts pictures takes its hook out before it ends. Nobody is killed who can be asked to go.**
  Because: An update killed the scripts with their hook into the picture of the game still in. One game went down two and a half minutes after an update (not proven that it was this).
- **A job for his toons means the toons of BOTH computers (lib/scanshare.lua, X.all). Where it can only begin on one of them, it says on the other one where to press.**
  Because: He wanted one toon to make vaults for the toons of the other computer. The job saw only its own computer, and said nothing about it.
- **Each job says at the top what it is for and what it does right now (lib/statusline.lua). A new job gives its page doing = function(), or a tag in L.TAGS. Waiting for him is never called in progress.**
  Because: He could stop everything, and did not see whether anything was going on.
- **An update waits until no job is going on. And whether something is done is read from the game (his points, his bags), not from what was remembered.**
  Because: EQmanager started itself again for a new version in the middle of a job, forgot who was through, and one toon gave 200 coins a second time.
- **Jobs of a town go in a row (lib/townline.lua): all look first, one sum, one yes. The yes covers what he has seen, never more. A new job of this kind gives its page a town = { ... }.**
  Because: Tribute and vaults each wanted a START, a wait and a YES. They were asked for in four updates and never done.
- **A job that is going on is written down. The next start offers GO ON, it looks again and does only the rest. Nothing begins without his press.**
  Because: The internet was gone while jobs were running.
- **What needs the game closed waits for it by itself (lib/autofix.lua, crash.ps1 -Auto) and is done when he closes it anyway. He is told once, afterwards.**
  Because: He was asked four times to close the game and press an icon on the other computer, and it was never done.
- **What is drawn is only shown, not worked out: the answer is kept until its scan or its filter changes. Files: lib/drawcache.lua. Before a page is given out it goes through the measuring rig with real files.**
  Because: Toons > Suggestions weighed every thing in the bags again for each picture, Turn-ins opened 17 files for each picture, sixty times a second.
- **A page that is not open rests (LAZY in init.lua). Work is done again when its files are new, not because time has passed.**
  Because: Most pages did all their work again every 10 to 60 seconds, also when nothing was new and nobody had them open.
- **ONE STOP FOR ALL (lib/halt.lua): each new job keeps its state in st.job, st.q, st.mv or st.flow of its _t.st, or has halt(). Each thing that begins by itself asks H.held(cfg) first.**
  Because: The old STOP knew the jobs of its time. Newer ones went on, and some began again by themselves.
- **ONE TOON, ONE JOB (lib/onejob.lua). What he has started goes first, work for the database makes way and never begins while something goes on. What belongs to a run is never held up. The toon he drives is never sent away.**
  Because: While the toons gave tribute, the database sent the same toons to read prices and to talk to NPCs. Four of six did not get their tribute done.
- **A task keeps who is through with what. Pressed again, it does only the rest.**
  Because: A task was pressed again because half of it had failed, and the one who was through gave 200 coins a second time.
- **What is short makes the job smaller. The rest is brought to its end, and it says what is missing.**
  Because: One thing was short, and the whole job stopped: nothing was handed out or sorted of what was ready.
- **HIS RULE (1 Jan 2027): EQmanager never makes a fight harder. Each new background job goes through lib/perf.lua with its kind: encounter (about the fight), live, light, upkeep (not in a fight), heavy (only in a town). No dump, scan or Bazaar by itself outside of a town. Only what is about the fight itself goes on. He is not asked: what needs an answer goes into ASK HIM THIS of the dump (core.askHim).**
  Because: Every toon looked through all his bags every five minutes and wrote it down, also in the middle of a boss. Nobody had measured what EQmanager costs.
- **Before something is switched on: with which numbers does it start?**
  Because: The advice was: switch the frame limiter on. All toons had 1 picture a second saved for the background, and would have gone down to that.
- **In a shop the thing is chosen again before each press, and one empty press is not the end.**
  Because: The crates: 20 of 39 were bought, then the buying stopped. After a purchase nothing was chosen in the shop any more.
- **Before something is made: what is there already, the finished ones too? They go out first.**
  Because: The vaults: he had ten ready in his bags, and the task wanted to make all 81.
- **A file that nobody has seen from the inside is put into the dump as it is. So the next look settles it.**
  Because: The price file of the trader was read by names of things. It has only their numbers, and the page stayed empty.
- **Look at the time of a status before you believe it. And what is no work is not written down as work.**
  Because: A log said that the monk worked on step 1 of an epic. It was a status from two days before, and he only walked about in the Plane of Knowledge.
- **Whether a toon went through is told by the line "You have entered", not by the name of the zone.**
  Because: The button HC portal waited for the name of the zone to change. The Hardcore version is the same zone, so it thought that it had failed when he was in.
- **Whoever brings things together uses lib/mover.lua: bank, Plane of Knowledge, trade.**
  Because: The page of the soul augments could only bring what lay in bags. Both ossuaries lay in a bank.
- **A mistake that is fixed in the runs is looked for in the epics the same day, and the other way round (lib/epicready.lua).**
  Because: The runs learned to wait for the dead, the sick and the mana before a named, to ask for exact names and to look for room in the bags. The epic runner next to them never got it.
- **Every automation writes down its steps, its time and each time that it needed him. What needed him most is built next (lib/epichow.lua).**
  Because: Nobody could say where the epics lose time and where he has to help: only the runs wrote it down.
- **A long look sets a sign when it begins and takes it away at its end, and the page waits for that (st.busy in modules/farm.lua).**
  Because: MacroQuest draws the window also while a script is in the middle of a long job. A page showed what was half done: 62 errors in two seconds.
- **A test asks for what it wants to know: are there rows at all? And what works is tried alone the next time.**
  Because: The search in the Bazaar was called broken, because nothing had exactly the name of the test word. There were 82 rows.
- **When something is in front of a toon, read everything that is free to read: later nobody can look.**
  Because: Of each thing on a corpse only the name was kept, though the game tells its numbers, its slot and its value at that moment.
- **What the leader does with his body (jump, door, lift), the group does after him. Look for it in every new step.**
  Because: Seven epic steps go forward over an edge. Only the one who does the epic would have jumped.
- **Zones are compared by lib/zonealias.lua, never letter by letter. A new list: run every zone name against those that Valium and laznewb use.**
  Because: Valium says oot and nro, another tool says oceanoftears and northro. A toon in the right zone would have waited for ever to arrive.
- **A stop is a stop for everything. Every automatic starter asks PL.halt and st.stopped.**
  Because: After “STOPPED” the next pieces were handed in all the same: another part of the program did it.
- **Fix goes on where the toons stand. Bringing them home is a button of its own.**
  Because: Fix brought everybody back to the city and started from the beginning.
- **Never more than 250 ahead, wait until all are within 50. Somebody died: all to the corpse, resurrect, wait until he is buffed, go on.**
  Because: The leader ran ahead and lost the others.
- **Never leave a toon or an item out in silence. Say who and why, also when the list is empty.**
  Because: A missing “.ini” in a file name left every toon out of a job, and nothing said so.
- **One driver at a time (lib/wheel.lua), one list. Before giving, look whether he has it.**
  Because: The same thing was given twice, because two programs worked on one list.
- **Every script that a toon runs stands in JOBS (modules/nextsession.lua) and works with STOP, Fix and Take over.**
  Because: A new job script that STOP does not know goes on running.
- **Whoever was there and comes back is taken in by himself (lib/rollcall.lua). Say who is gone and since when.**
  Because: A toon crashed, was logged on again and stood there unknown: the roll was called only every ten minutes, and nobody started his watcher.
- **Whoever comes along stands on the page with ticks. Nobody is there: do not start. A thing that is missing stops the start, it does not go into small print.**
  Because: A toon went to a boss alone: his group was not found, and that stood only in small grey words.
- **Every script that runs renews its sign of life each second. No sign for 25 seconds: say that it stopped without a word, and offer to go on.**
  Because: The game crashed, and the page said “your turn” for twenty minutes, because the last note of the dead script still lay there.
- **Whatever costs money in a loop has a limit. After five times it stops and asks.**
  Because: A toon whose skill is too low would have bought and combined again and again.
- **It hands over instead: say in plain words what he has to do, go on by itself when it can see that it is done, and offer “I did it” and “Skip”. The first time each step is done one at a time.**
  Because: An automatic job that meets something it cannot do used to stop with an error.
- **Zero results are an answer only after a real wait. Test it with something that surely is for sale.**
  Because: The Bazaar search gave up after two seconds and reported “no sellers”.
- **Whatever starts by itself writes down that it was tried, and tries once.**
  Because: A program that starts itself again when it sees a newer version would do that for ever, if the new version did not come in whole.

## Two computers

- **While waiting look whether the other one still lives. In every case hand over what there is, and say what is missing.**
  Because: One computer waited five minutes for an answer from a game that had crashed, and then had nothing.
- **Every order has a number, is confirmed, and is sent again. What is lost is said on the screen.**
  Because: Orders to the other computer got lost and nobody noticed.
- **Whatever is known here and needed there goes every way there is. Show how old it is.**
  Because: Orders went two ways, the news about the toons only one. That one was dead: the screen showed the state of five hours ago.
- **Test a message from both sides, with the real names, not only the side that sends.**
  Because: The dump of both computers never worked: the one who was asked checked the name the wrong way round.
- **Long work is done in small steps, so the sign of life goes on. Silence has more than one reason: say “gives no sign”, wait longer, and take in what comes late.**
  Because: The other computer was given up as crashed after 40 seconds without a sign. It was only busy: building its half held everything up.
- **Never compare a time of one with a time of the other. Count, or stamp it anew when it arrives.**
  Because: Two computers have two clocks.
- **One file with a fixed name for each computer, opened by its name. Not a folder synced by OneDrive: that is slow and makes copies.**
  Because: Windows remembers the list of a network folder for about ten seconds, so new files were seen late.
- **Only the one with the wheel writes settings and lists.**
  Because: Two EQmanagers on one computer wrote over each other’s settings.
- **Look at what really arrived in the last seconds, never at what should be connected.**
  Because: E3 and MacroQuest’s own network were taken to be connected. They were not, or not any more after a restart.

## Gear, bags and hand-ins

- **What is over the cap is worth nothing and is not named as a gain. lib/upgrade.lua knows the caps: ask it.**
  Because: A staff was praised for 15 INT more, and the wizard is 131 over the cap.
- **Is there something better? also means: is there an empty place? (lib/augshare.lua)**
  Because: Upgrades were looked for among armor, and more than a hundred places for augments stood empty while 115 that can be traded lay in bags.
- **A two-hander counts against both hands. And an effect counts for what the class casts: Vengeance of Eternity makes only damage over time stronger, and a wizard wore it.**
  Because: Two-handers were called better because they have more health than the one thing in the right hand.
- **A list of things to destroy is read by NAME with his real bags before it is given out. What is not known is kept and said to be not known. Anguish armor is the base of the Ascendant one: it goes only when that one is worn.**
  Because: An audit of old gear had 350 things to destroy: epics, pieces of quests, augments, and things the task list protects were among them. Read by name, 114 were left.
- **Before a piece is called spare: what does its owner wear in that place, and what do his other toons wear?**
  Because: The Drape of the Merciless Slaver and the Cudgel of the Watchful Dragorn were called spare gear to sell. Their owners wear worse.
- **Right before each single thing the toon looks at it once more himself: is it the one, does he wear it, is there an augment in it. And he stops at the first one that goes wrong.**
  Because: Crushing, destroying, tribute: nothing of it comes back.
- **A thing that nobody knows: look at the things with the numbers next to it, and at who has it. Two shamans only: a shaman quest.**
  Because: The Lunch List was unknown everywhere. The things with the numbers next to it were all from the Radix quest, and so was the list.
- **Before a rule goes to another program: what does it mean THERE? No Drop things never get a loot rule from a decision about the bank.**
  Because: A decision "bank" was told to TurboLoot for No Drop things, too. The looter would have picked up armor that is meant for somebody else.
- **Before something is called good for selling: look what else it is good for (lib/itemuses.lua, S.NVS in lib/sorter.lua).**
  Because: Withered Rose, The Crimson Dice and the like were called worth 45,000 in the Bazaar. They are also what Wimbie Litto takes for Nightveil Scrip.
- **Before the Bazaar and before farming: does one of his own toons have it, the trader and the mule too (lib/worth.lua W.own)?**
  Because: His trader sold sleeves that three of his own casters need.
- **A real sale counts before an asked price. One single offer says little.**
  Because: A Stuffed Christmas Stocking was called worth 25,000, because one seller asks that. He had sold 100 of them for 14,400 each.
- **Before an item goes into an ini: does the scan say that he can use it? And what do the Discord inis of his class have there? EQmanager looks for it in every ini now (lib/cannotuse.lua).**
  Because: A click item was put into the burns of two toons whose class cannot use it, and what worked before was taken out for it. It was skipped in every burn for a week. The scan had known it all the time (canUse).
- **For a tank read the whole effect of a click, also what it takes away.**
  Because: The tank had a burn click that takes 3,000 armor away for a minute. It was on him when he died in the next pull.
- **Judge the whole piece: health, mana, AC, focus, the augments in the old one, and what the class needs.**
  Because: A hat was refused for 2 AC although it had 130 health, 210 mana and a focus more.
- **Before a task is proposed: does he have the result already, worn, in the bags or in the bank?**
  Because: A piece was planned that the toon had made already.
- **What must be kept lies in a bag of its own and is on the protected list, before any hand-in.**
  Because: An NPC took keepsakes and turn-ins of other zones along with his own.
- **Categories, then groups inside (armor type, tradeskill, type of augment), then by name. Boss pieces stand with their trash pieces.**
  Because: “Organized” meant only the category; the player expected order inside it too.
- **Do not sell or destroy an old piece until its augments are out.**
  Because: Augments can stay behind in the old piece.

## Reading a dump

- **Before a line is added to an ini: read the notes about it, and compare mana, length and side effects with what it replaces. Counting others is the start, not the end.**
  Because: Numbers of other players said: put this line into the ini. The notes said why it had been taken out. And a spell that 16 of 16 others use costs more than twice the mana, for the only healer of the team.
- **Before you say that somebody has a thing or does not have it: go through bags, bank and worn, item by item. Never judge from the first hit of a search.**
  Because: The Globe of Discordant Energy was searched for. The first hit was the name of a lockout, so he was told that nobody owns one. All seven had one in their bags: the third hit.
- **Name the toon by the DUMP heading above the line. The section TASK CHECK of the dump says who really has each piece.**
  Because: An item was read from the bags of the wrong toon, and the plan was built on it.
- **Read every note = line of the task list first. A strange way of writing is a hint at a fault.**
  Because: Three notes of the player were overlooked: he had typed dashes because the spacebar did not work.
- **A name is only a hint. Look at a real value before building on it.**
  Because: A field called data_group looked like the members of a group. It was the damage of each toon.
- **When a list says “nobody has it” and that is surprising, look at the real gear before believing it.**
  Because: The page said that the main team has no epics. They have the later stages (2.5 and 2.75), under other names.
- **Look at the result itself: the bags, the worn gear, the faction. A log only says what was tried.**
  Because: “It worked” was said from a log that said done.
- **Check a success as hard as a failure: the first line, the sizes, what is missing. Then say plainly what worked and what did not.**
  Because: “Everything worked” was the impression, but the first line of the file said that one computer was missing in it.
- **Say what the dump does not hold, before drawing a conclusion from it.**
  Because: The banks of the second team were not in the dump, and it was not noticed at first.
- **Read the first line of each dump: when, by whom, which version.**
  Because: Two dumps of one evening can come from different versions and times.

## Working with the player

- **Before he is asked to look something up: can EQmanager check it with what it has already fetched? Then it does so by itself, and puts right what is sure.**
  Because: He offered to copy many pages, to confirm what was written from guides. The names were on his computer already, in the public database.
- **A rule for a No Drop thing needs a WHO, not only a WHAT. A rule of his that is changed for a while is written down first and put back afterwards.**
  Because: Over a hundred epic pieces stood on KEEP: the looter took them, whatever class he was, and most of them are No Drop.
- **HIS RULE: when the player takes over a step, look what he did (Session/<toon> by hand.txt in the dump: where he went, what he killed, what he got), learn from it, and build it in: for this step, and for the same kind of step in every epic. A step is done when its result is there, whoever did it: EQmanager notices that by itself.**
  Because: He did an epic step by hand, had the piece, and EQmanager still stood at the old step. What he had done was nowhere written down.
- **Read what the NPC says, not only what lies on the cursor. A refusal is no success.**
  Because: An NPC gave an item back and the list expected it back, so it counted as done. But he had said "I have no need for this".
- **A run is a list in lib/runlist.lua, on the engine of the epics. Read "Session/<driver> run log.txt" in every dump: compare what he did by hand with what the runner did (where he stopped to fight, how many, how low, how long), and change the list or lib/runhands.lua. What is only believed stands in "sure" of the run.**
  Because: He wants the things that he does again and again done by EQmanager, and made better from dump to dump.
- **Whenever it is his turn on a way: the others follow, line by line, and the way is remembered.**
  Because: The group followed him only at a danger stop. At every other "your turn" on a way he walked alone, and nothing was learned.
- **A mob that has a piece for somebody: TurboLoot off on EVERY toon before the fight (E3 switch Turbo, lootpause.lua), only the toon who needs it opens the corpse, then each switch back to its old value. Also when he plays by hand.**
  Because: Drevlon died, TurboLoot opened the corpse and left the sword there, and he had to loot it by hand. With a KEEP rule the wrong class would have taken it.
- **A button does something whole: the next PART = the way, the fight and the looting. One little step is for testing.**
  Because: Do ONE step stopped after waiting for the mob. He walked, fought and looted himself, because he did not know that it was over.
- **HIS RULE: before a piece is farmed: his own bank, then every other toon on both computers (never No Drop, never what that toon needs himself), then the Bazaar with a SUBTOTAL and his permission, and only then farming.**
  Because: Things were farmed for hours that another toon had in his bank, or that were for sale.
- **HIS RULE: second.lua is only in his own package, never in the public one. The page looks whether the file is there.**
  Because: He plays two groups on two computers. Other players get a version for one group.
- **In a raid: both computers, the corpse that is open, what others call out, and the raid chat.**
  Because: Who gets it knew only the TurboLoot of one computer and said it only to the group.
- **Everything he has to notice must be SEEN: lib/bigalert.lua, put(). A sound may come with it, never alone.**
  Because: The alert for named mobs was a sound. He plays without sound, so he would never have noticed it. "Your turn" and four other calls were only sounds, too.
- **The double-click is the yes. A question is only for something he has not asked for. Where a question falls away, a check takes its place: published only when it was installed, and never with a private file in the zip.**
  Because: Update EQmanager asked three times for Y and Enter, although he had just double-clicked it.
- **An order is not done because it was given: look whether it is DONE, and give it again. Each toon has a helper that walks and looks whether he fights (lib/keepup.lua). The driver waits a little and often, not far ahead and late.**
  Because: The group did not keep up, and sometimes stood there when they were attacked. The follow of E3 lost the driver on stairs, and assist me was said once, when they were 180 away.
- **After /nav wait at least 1.5 seconds before looking whether somebody walks, and do not give the order again before that. Use B.walk, which is proven in the game, instead of a walk of its own.**
  Because: Go get orbs: "cannot get to Orbs", and he had to walk there himself. The order to walk was given, looked at after 0.7 seconds, and taken back, because nobody walked yet: the way was still being worked out. The same haste was in the new helper of the group.
- **A file from somebody else is only READ, line by line, with a list of what is allowed. It is never run as a program, and he sees all of it before it is taken in.**
  Because: Runs are shared between players.
- **The function in mq.delay answers true or false, never nil: lib/safedelay.lua sees to it in every script. A pretend world in a test is as strict as the real one.**
  Because: Go get orbs died right beside Orbs: "mq.delay callback result: expected bool, got nil" (his photo). My tests let an answer of nothing pass, MacroQuest does not.
- **Do not only measure WHEN something happens, look for what happened just BEFORE it, every time. Then ask him.**
  Because: A boss comes back: the builder had only measured how long it takes. He said that the hatchlings have to die first, and the recording showed it to the second.
- **Do not keep a list by hand of what has to be stopped: ask what is running, stop it, and LOOK AGAIN. Everything that starts something by itself has to know that it was turned off on purpose.**
  Because: Stop all left the bot watcher running on his own toon (his photo), and a friend went on getting distance warnings. The button had a list of three names, one toon was forgotten, and what it had stopped was started again after five seconds.
- **A new automatic thing judges itself: it writes down what it did, compares it with what should have come out (a symbol for each piece), says it in big letters, and the dump puts it before the AI.**
  Because: "Make sure you watch for if it works the next time."
- **What only one player may know stands in personal.lua (secrets, ownWatch) and in his Ini lessons. The package is searched for its words before anything is published.**
  Because: "Keep it a secret just for me."
- **Before an ini is blamed: is EVERY toon down? Then look for one shared cause, fight by fight. Judge the inis by the fights in which the group really fought, by the same rule for each night.**
  Because: A whole night looked a third worse in every toon. Six fights in which the group stood about and did not attack had pulled the average down; without them it was the best night of all.
- **Judge a whole burn, not a press of a button (presses with less than 45 seconds between them are one), and give the REASON: no target, not attacking yet, another disc, another burn first, one disc place. Only what E3 passed over with nothing in its way is a miss. Ask the player how he plays before a number is called a fault.**
  Because: A disc was reported as "did not fire" again and again. He told us why part of it was no fault: he hits the burn button twice by accident, and on a raid boss he hits all burns so that everything that is left goes off.
- **Two boosts of the same kind: the one that is passed over goes FIRST. When something does not fire, look at what went off right before it.**
  Because: Assailant was passed over in 8 of 8 burns one or two seconds behind an AA that raises the same two values, and fired when the AA was not up. By hand both go off together.
- **A new thing goes where the same kind of thing is already, not beside it.**
  Because: The turn-in for the gear was built as a section of its own, and he did not find it. He looked in the pull-down where his other turn-in is.
- **Worn: never offered. Attuned: never by itself, only with his tick, and say what the ini tells about it. Do not decide for him, show him what he needs to decide.**
  Because: Everything attuned was kept for good by the turn-in. He knows better: attuned and in the ini (by its name or its click effect) is most likely still used, attuned and not in the ini is most likely replaced and can go.
- **The YES is a limit. He reads the real price right before he buys, and when it is more, nothing is bought. What is not known is asked for first, never put into the sum as a guess.**
  Because: Things are bought by itself, with a subtotal and one YES.
- **Before something is called missing: is it part of something better? Names that are not in the list are looked at, not passed over.**
  Because: A toon was called short of an augment that he had: it was inside of a combined one, whose name no list knew.
- **Before something is called unknown: search the code of all his tools for it.**
  Because: EQmanager told him to make currency into things by hand, because the names of the buttons were not known. A tool he runs every day had them, and had used them.
- **First what he knows and likes: one icon, one double-click. And say plainly what stays for him to do.**
  Because: For sending the dump he was told about another program, a new chat and his phone. He wanted one icon on the desktop, like Update EQmanager.
- **Each thing is decided once (lib/itemrules.lua), by him, with what is known about it in front of him. What is decided is never asked again.**
  Because: Every sort asked the same questions about the same things again, or left them in the bags.
- **Missing in a list and needed are two things. Look at the tier in that slot, at what he knows already, and at what a thing is used for (lib/needrank.lua). Show the important ones, keep the rest behind a button.**
  Because: What to farm called everything that was missing in a BiS list "needed": 311 things for a tank in Tier 3 gear. Ten of them were real upgrades.
- **What is needed one time shows itself at that time and goes away when it is done.**
  Because: Setup and Start here stood in the bar for good, though they are needed once.
- **Each dump lists both folders against the list of files of this version (lib/cleanup.lua). The AI says what can go, and sends a pack with [clean]. It is moved, not deleted, and goes for good after 14 days.**
  Because: Files of old versions and old tries stayed in the folders of EQmanager, and nobody looked.
- **Backups go into ONE folder, by date inside it, and a folder is only left when something is in it.**
  Because: The installer laid a folder "Ini backup <date>" beside everything else each time, also when no ini had changed.
- **When something better is built the older try goes in the same version. An audit asks of every page and button: does it need to be here, does it make sense, is it still true?**
  Because: Three ways to do an epic stood side by side ("Do this step" in BiS, the program epicrun, and Home > Epics). The first was never used once, and nobody noticed for weeks.
- **A list of problems has only problems. A goal that is not reached yet is a goal.**
  Because: Setup Check counted AAs that are not bought yet as FAIL, and Troubleshoot listed "410 fights found" among the problems.
- **A time counts when ALL named of the run have died in that try, and then it counts however the run ends. What has no dead named in it is no run.**
  Because: A finished library was started once more, had nothing left to do, and that minute was about to be the record. And the real run, cancelled six seconds after its last named, had no time at all.
- **What went well is green and says so. A repair button is only there while something is broken.**
  Because: He pressed Fix it, it did its work, and the page said STOPPED: Fixed, with the button still there. He thought that it had done nothing.
- **Before something is fetched, bought or made: bags AND bank, and what the scans know. What is there already is done, whoever did it.**
  Because: He bought the hides himself, they lay in his bank, a scan had seen them, and the list still wanted to buy them. Only the bags were counted.
- **One dump, one button. When a tool becomes part of EQmanager its own dump buttons go.**
  Because: The DPS window had a button "Dump session" from the time when it was a program of its own. What it wrote is in the one AI dump. He had to ask whether he needs it.
- **Each walks to the spot himself, and nobody gets in front of the tank (lib/keepup.lua K.spot). A mob that is on somebody else is fetched by the tank.**
  Because: The others ran after the driver, 100 behind, and the train he had pulled went to the healers.
- **A list says what exists for a class, not what helps. X where it does nothing (lib/hexworth.lua W.mark), on every page that shows it.**
  Because: The grid said MAKE for a rogue and a berserker: LazBiS lists the augment for them, and they carried the item. It does nothing for them, and it costs 25,000.
- **What is needed at the end is checked before the first step: room, money, items. And it says how much is missing.**
  Because: A trip for a hex could fail at its end, in front of the researcher, for want of a bag place.
- **What is not needed every time stands behind Show and Hide (lib/showhide.lua), and there it gets all the detail there is.**
  Because: Pages were full of things he needs once in a while, and for the same reason they had too little detail.
- **A record ends when the goal is reached. What comes after is counted apart.**
  Because: The record of a run went on while the rest was cleared and everybody left.
- **How strong is the group NOW? The buff is looked at before each stretch, what is safe is learned apart for both (lib/spots.lua S.safe), and a wipe counts only when the group was whole.**
  Because: With the GM buff the group takes many more mobs at once, without it fewer. The run did the same in both cases.
- **First look what is in the zone he stands in. A port NPC here comes before any AA (lib/porter.lua, used by every trip).**
  Because: After a wipe all stood in the Plane of Tranquility, beside Klonopin, and EQmanager sent them to the Temple of Marr with an AA that was not ready for 18 minutes, again and again.
- **Before each stretch: is everybody ready? Red: wait, and say who and why. Green: go (lib/runhands.lua, H.light).**
  Because: The group walked on while somebody traded, buffed or lay dead. The tank went to a named with two buffs.
- **Run to a spot, fight here, on to the next. What comes is fought at once. Each fight is written down with its place, and the way gets better with every run (lib/spots.lua).**
  Because: The driver ran until six or nine were after him, and fought where he happened to stand.
- **A button answers at the click. It shows what was wanted, and then what is; it never waits for the other side before it changes.**
  Because: He pressed PAUSE, and the button went on saying PAUSE while the run was still letting go. He could not see whether it was paused.
- **What the toons can do themselves they try again themselves, three times, before he is asked. And the driver is checked like everybody else.**
  Because: In the library all six were in, then the driver was brought out again. EQmanager waited for him, gave up after two minutes, and he had to run to Klonopin and say it himself.
- **A heal or a buff that hurts outside of a fight needs the condition for a fight (InFight). When one setting takes something off, look who puts it on.**
  Because: E3 clicked Torpor off the tank after each fight, and the Shaman put it on again: his heal had no word about a fight in it.
- **Everything that plays by itself has PAUSE and RESUME at hand, sees what he does meanwhile, and goes on behind it. What ends something asks first.**
  Because: In the middle of a run he wanted the wheel for a moment. There was only STOP, and afterwards the list had to be put right by hand.
- **Is it a question, a fact, a list or a run? Then it is a PACK (lib/packs.lua), one small file. A new EQmanager only when EQmanager itself changes.**
  Because: For every small thing (a question to the game, a corrected list) there was a whole new EQmanager to download and install.
- **No tick for something that is not his choice. A word says what is, a sentence says what it does for him, and the groups are what he can do about it.**
  Because: A list had ticks. They said whether a list names the thing for the class. He read them as: helps, does not help.
- **Before something is called off or missing: does it have to be on HERE? A warning comes only where it counts.**
  Because: He was told that tribute is off on all six toons. They stood in the Plane of Knowledge, where it has to be off: he switches it on by zone.
- **What he has to press blinks at the very top, with its button, until it is pressed (lib/notice.lua). One thing after the other, and nothing when there is nothing.**
  Because: A request of the AI stood in small letters beside a button, and he had to look for it.
- **A finding names whose job it is. What the AI can repair or find out is never put before him. What is his has one button. An old list is thrown out when it is no longer needed.**
  Because: Troubleshoot showed 24 things, and the AI still "needed" 10. He did not know what to do. Not one of the 24 was his to do, and the 10 were tests of our own pages from weeks ago.
- **One thing to do has one button, with a name that says what it does. Beside it stands whether it is needed now.**
  Because: There were fourteen scan buttons on eight pages, and one was called Scan "Send to". He did not know what it means, or whether he should press it.
- **What is needed ONE time is a request (lib/aiask.lua, SCAN FOR THE AI). What is needed all the time is built in, and he never sees it. Both end up in the one AI dump, and nothing for an AI is put anywhere else.**
  Because: For each question the AI had, a collector was built in for good.
- **What cannot be undone is looked at twice: before the start, and on the toon himself right before the click. The click comes once and is written down first. A doubt has no tick.**
  Because: The hexes were ticked by themselves because a list names them for the class. The vessel costs 25,000 and cannot be sold back.
- **Every thing in a list says who has it and in which bag.**
  Because: The list of what can be crushed did not say who has it.
- **Before something is called missing: look at every picture he sent once more.**
  Because: The caps of the attributes were said to be lost, and they stood in his picture. With it and the scans they could be worked out for everybody.
- **What can stop the last step is looked at before the first one costs anything; and it is solved, not only reported.**
  Because: The symbol maker fetched, collected platinum and bought for 157,500, and only then found that the chamber had no place to be opened.
- **Before the game is made to do something: can it be worked out from what is there?**
  Because: The game's own page was opened on every toon for numbers that could be added up from what was scanned already. He saw that at once.
- **What is collected is shown, or it is not collected. Look at a page with his eyes: what would he look for there?**
  Because: The scan had read the click, the focus and the augments of every item for weeks, and the tooltip showed three numbers.
- **A verdict names its source: a list, his own tick, or what the toon really does.**
  Because: A page said "not wanted" about augments, and he asked who had decided that.
- **Follow the whole chain from the finger to the toon: was it pressed, sent, received, read, done? The first link without a trace is the place. One cause found does not mean it is the only one.**
  Because: They stood still after a button. One cause was found and fixed, and called THE cause. The log did not even have the press in it: the button had never reached the other computer.
- **A fact goes into lib/facts.lua with a status and a source, in the same delivery in which it was learned. A wrong one is corrected there. His standing rules stand in his notes as well, not only in the memory of an AI.**
  Because: Facts were spread over a dozen files and the memory of one AI. Another AI had to find everything out again, and could not see what was sure.
- **Before a command of a plugin is used: is the plugin loaded, on every toon who runs it? If not: another way, or say it. Use what has worked in his game first (A.cross, zone lines.txt), and let him teach a way by walking it.**
  Because: GO ANYWAY sent /travelto to everybody. That belongs to MQ2EasyFind, which is switched off on both of his computers: the game said nothing and all stood there. The dump had it (MQ2EasyFind=0), and the armor trips had crossed a zone line without it.
- **HIS RULE: with every version the front page on GitHub (publish/README.md) and README.md in this folder are brought up to date, directions included. After the code: write the manual (lib/manual.lua) and lib/tabhelp.lua, "What changed" in README.md, then texlua tests/make_instructions.lua and texlua tests/make_readme.lua. test_readme_379.lua fails otherwise, and publish.ps1 refuses. A new kind of feature also gets a line under "What it does" on the front page.**
  Because: EQmanager got epics, food and souls, and neither the page on GitHub nor the pages list in the README said a word about them.
- **A command that ANOTHER toon will run is written from HIS computer (core.toonText with the third value). A call that cannot be delivered is never silent. Before anybody leaves, everybody has to have answered.**
  Because: An epic was started from the desktop for a toon on the laptop. The calls to his group were written as seen from the desktop, went nowhere, and nothing said so: he stood alone for minutes.
- **When something stops: first come as near as it is safe, then say why, and give three ways on: do it anyway, I am here, stop.**
  Because: The epic runner stopped in front of a dangerous zone and left him where he was, far away, with nothing to press.
- **Before a rule is built on two items: look up whether both can be worn, and what each does alone. Then say how it was understood.**
  Because: He said that toons with a Sated Soul and a Tranquil Soul need no food. Read as "both at once" the rule would never have been true: only one can be worn, and each of them does it.
- **The steps stay visible, always. Each is explained so that a person can do it: what, where, how by hand, when it is done, what comes next. He can go on from any step.**
  Because: While the automation ran, the list of steps was gone. When it hung he could not take over, because he did not know what to do.
- **One dump is enough: “BOTH computers in one”. If something is missing, add it to the dump and say exactly what to press.**
  Because: He uploaded about a hundred files one by one that were all inside the dump.
- **Few steps, one after the other. Say on which computer, where to click, and what he sees when it worked.**
  Because: He did not know where files were, what to double-click, or whether it had worked.
- **First see whether a program can do it: download, extract, double-click. Publishing to GitHub was done that way and worked at the first try. Steps by hand only when there is no other way, and then few.**
  Because: A job on a website was explained in fifteen clicks. For him that was hard and confusing.
- **A new feature is not finished before its steps stand in lib/manual.lua and its page has a line in lib/tabhelp.lua. tests/test_manual_359.lua checks it.**
  Because: Twenty pages had no instructions at all, every new one among them. He asked where they are.
- **The steps stand on the page where they are needed.**
  Because: How something is used stood in the chat, not in the program.
- **Do not replace his task list when he may have used it. Give it apart: “only if you skipped...”.**
  Because: A new task list would have wiped out what was done since.
- **Say at once what was wrong and what is right instead.**
  Because: Wrong statements were built on for a while.

## Before a new version is handed over

- **The installer carries the fingerprint of the ini the changes were made from. Is his another one: it stays, and he is told.**
  Because: An ini that comes with an update could overwrite what he has changed himself since the last dump.
- **HIS WORDS: list all the things, a button for each, and when I press it, it does that one. No order, no skips, no second START. A press is the yes, up to the price that stands there (lib/todolist.lua). A new job gets a row there. When he says that something does not work, look first WHAT HE PRESSED (Session/todo log.txt).**
  Because: For two days he pressed the START of the task list and not the START of the vaults: both stood on one page. He was told four times what to press, and not asked why it did not happen.
- **Nothing to do is an end, not a question. Each screen that waits for him has a button.**
  Because: A job waited for a yes and showed no button, because nothing was left to do. It blocked every other job for hours.
- **What goes over the link is tested with two EQmanagers and the real lib/link.lua between them (tests/test_twopc_471.lua). Each new order or answer between the computers goes in there, and its file into L.FILES or L.ORDERS.**
  Because: STOP was said to reach both computers. It never did: the list of who is online leaves the other computer out, and the test had a made-up list with everybody in it.
- **HIS TASTE: one card for each computer, its toons with a light, who is grouped. What goes on only where something goes on. Everything else behind the mouse.**
  Because: The status bar said everything in one heap.
- **DONE is said only when each part says so. Else: NOT ALL OF IT, who, and what to press. Who failed tries once more by himself.**
  Because: The task said "done", and four of six had failed.
- **HIS RULE (1 Jan 2027): before a setting of a guide is done: does EQmanager need it? Then it is not done, it goes into lib/conflicts.lua with the reason and a way around, and it is thought of when a problem fits.**
  Because: The advice was to switch the logging of MacroQuest off. The crash report of EQmanager reads it.
- **HIS RULE (1 Jan 2027): every update brings something new that fills the database: a new job in lib/dbneed.lua, a new thing to read, not only watching.**
  Because: The database only grew by what was seen while playing.
- **A program that hands something over remembers what it handed over last, and stops when it is the same.**
  Because: The same dump was sent three times. The icon took the newest one, but there was no newer one, and it did not say so.
- **Inis are compared by the lines that do something. And an ini that is in is not sent along again.**
  Because: The four inis were in, but other programs had moved the lines with a ; in front. Each later install took that for a change of his, and laid copies beside them.
- **Before a page is deleted: who asks for its functions, what does its tick do, what does it write? That part stays, only the page goes.**
  Because: A page that looks unused can do work for others: the DPS page starts the DPS window, the ini editor makes the one-click fixes of Troubleshoot.
- **A test that finds nothing to do has not tested anything. Empty input is counted and named.**
  Because: Two of the epic lists were nearly empty: the steps had no kind. The test ran over them and said that all is well, and he was told that they are there.
- **Logs are written line by line.**
  Because: The log was written at the end. The crash took it along.
- **Say “tested, not yet run in the game”. After each evening make the made-up game behave as the logs show.**
  Because: Everything passed in the made-up game and then failed in the real one.
- **Compare with the last package before going on. When in doubt start again from it.**
  Because: A message of the player broke off a step in the middle: some files were changed, some not.
- **Whatever can fail writes down what it did and what came back, into the folder Session: that is in every dump.**
  Because: A fault could not be explained because its log was not in the dump.
- **After a release look at the page as a stranger does. The readme there is short and sends people to Releases; the long list of changes stays inside the program folder.**
  Because: The front page of the public version told people to copy the folder that lies there. That folder had not changed for months, only the releases had.
- **Every version comes with an installer to double-click: it finds MacroQuest, saves the old version, copies, checks, and never touches his task list.**
  Because: The player had to stop, delete and copy folders on two computers for every new version, and choose which task list to take.
- **PowerShell and Windows do not tell capital letters apart. Look through all names before it goes out.**
  Because: In a PowerShell program $Mq and $mq are the same name: one would have wiped the other.
- **Names belong into personal.lua. tests/static_checks.py looks for them.**
  Because: Names of toons were in files of the public version.
- **Use goto in .bat files. Say that it could not be tried on Windows.**
  Because: A Windows .bat with ( ) blocks breaks when its folder has a bracket in the name, like “file (1)”.
