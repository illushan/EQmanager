# Runs: how they are written, and how to make one better

A run is a list of steps that EQmanager does with the group while the player looks on. This is how it is written. Give the player the WHOLE run back in this form: he copies it and presses Home > Runs > Take in a run > From the clipboard. Do not write Lua for it.

EQMANAGER RUN 1
title: a name
about: one or two sentences
zone: short name of the main zone
dz: exact name of the expedition, when there is one
step: KIND | field=value | field=value

The kinds, with the fields each one needs:
- RUN_QUIT (what): Always first when there is an expedition. what = its exact name. Open already: the run goes on in it. Another one is left.
- ZONE_TRAVEL (zone): All go to a zone (short name): by port when there is one, else on foot.
- ZONE_CONTINUE_TRAVEL (zone): All go on foot into the next zone.
- RUN_MARR: All go to the Temple of Marr with /throne, and wait for each other. zone=freeporttemple
- RUN_PORT (what, npc, zone): The driver uses his AA to port. what = the name of the AA, npc = the name behind "Port - ". Who stands near him goes along.
- RUN_OPEN (npc, phrase): The driver says the phrase to the npc until the expedition is open.
- RUN_BACK (npc, phrase, zone): All go to the Temple of Marr and say the phrase (return) to Klonopin: into the open expedition. npc=Klonopin
- RUN_ALLSAY (npc, phrase, zone): Everybody walks to the npc in this zone, says the phrase, and is moved to zone.
- RUN_TALK (npc, phrase, zone): The driver walks to the npc, hails him and says the phrase.
- RUN_NAMED (npc, zone): All walk to him and kill him. count = so many may be after us on the way before all stop and fight (3 to 8). adds = names; divided; by; semicolons: they die first. back = seconds to wait whether he comes back, or whether a copy of him is still up; then he is killed again. times = how often he comes back: after that it only waits 15 seconds. calls = names; divided; by; semicolons: mobs that come when he vanishes. All of them are hunted down first, he comes back when the last one is dead (needs back). patience = seconds to stay with one who cannot be hit all the time. order = adds or boss: whom to hit first in the fight. ask = what the player reads before the fight; he has to press READY.
- RUN_GO (zone, whereX, whereY, whereZ): All go to a place and fight what comes. count as above.
- RUN_LOOT: Wait until everything is looted. Behind each boss.
- RUN_CLEAR (zone): Kill everything that is still up, when the player has ticked it. count as above.
- RUN_ASK (text): It stops and asks the player to do something himself: handing things in, clicking a door.
- RUN_GEAR (npc, zone): Only for Tacvi and Txevu: the driver loots the gear of the boss npc, what he has already goes to a second toon. Behind RUN_LOOT.
- RUN_POK: All go home to the Plane of Knowledge with Origin. zone=poknowledge
- RUN_SYMBOLS: Everybody hands his gear of Tacvi and Txevu to Zenma for Taelosian Symbols. Attuned things and what his ini uses he keeps. npc=Zenma | zone=poknowledge
- RUN_LEAVE: Leave the expedition, when the player has ticked it. Last step. zone=freeporttemple

text = what is done, in words (the player sees it). Every kind can have it. No quotes, no | and no slash in a value.
After a wipe all come back by themselves and the boss is tried again, with fewer mobs along. You need no steps for that.
How to make it better: look at what was SEEN (section "what was seen": kills with place and time, how many were after him, what the NPCs said) and at HOW IT WENT (each step with its time, wipes, "yours" = it could not do it). Ask the player about what you do not know. Say what is a guess.
