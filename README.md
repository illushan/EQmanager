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

**How do I use it?** In the game, open **Help > Instructions**: every feature step by step, with a search. The same text is in `INSTRUCTIONS.md` inside the EQmanager folder.

## What it does

**Drive everyone from one toon**
- **Control panel:** move, follow, assist, port, groups, burns, a ready check, and your own buttons.
- **Fail-safes:** STOP stops every toon. Fix clears stuck windows and cursors, then goes on where everyone stands.

**Gear, bags and items**
- **Where is it:** find any item on any toon, bags and bank, even when the toon is logged off. Pick it up, or give it to another toon.
- **Organize inventory:** sorts bags and bank by kind, and inside that by armor type, tradeskill or augment type.
- **Inventory, BiS and loot** for the whole crew.
- **Factions:** remembers how NPCs feel about each toon, read from the game as you play.

**Fights**
- A small DPS overlay, fight history, and a bot watcher that shows who is not doing his job and why.
- Burns, toggles, hotbars and raid tools.

**When something is wrong**
- **Troubleshoot** and **Setup Check** list the problems found, many with a button that fixes them.
- **One dump for the AI** puts your whole setup into a single file. Give it to the AI you use and ask what to improve.
- **What we learned:** the mistakes made while building this, and the rules that came out of them.

**New, and still being tested in the game**
- **Session tasks:** a list that you approve and EQmanager carries out, like handing out items, putting on new gear, and the Anguish armor turn-ins with travel.
- **Two computers as one:** run it on one toon of each computer, and both teams show up on one panel.

## Two computers

Start EQmanager on one toon of each computer. They look for each other over MacroQuest's own network, and the Control panel says **LINKED** when it works.

A shared Windows folder makes it more reliable. Create `lua\EQmanager\personal.lua` on both computers with the folder in it:

```lua
return { sharePaths = { 'C:\\EQshare', '\\\\YOUR-PC\\EQshare' } }
```

Don't use a folder that OneDrive or another cloud service syncs.

## Updates

In EQmanager, open **Updates** and press **Check for updates**. It downloads the release, checks that it is the right file, backs up your EQmanager folder first, and can roll back. Your `personal.lua` is left alone.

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
