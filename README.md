# EQmanager

One window that runs your whole EverQuest box crew. Built for MacroQuest + E3Next on the Project Lazarus emulator server, and made to be useful on any E3Next setup.

Instead of juggling a dozen Lua tools, EQmanager puts them in one place: a database of everything your crew can use, burn buttons, toggles, DPS and bot watching, inventory and gear, E3 ini editing, maps, hotkeys, and troubleshooting — with the whole crew driven from one window.

## Install

1. Copy the `EQmanager` folder into MacroQuest's `lua` folder.
2. In game, type `/lua run EQmanager`.
3. The first-run setup wizard walks you through finding your E3 ini folder, your group, and your server. Your own settings live in `personal.lua` and are never overwritten by updates.

Needs: MacroQuest (with Lua), E3Next, and MQ2Nav for the map's navigation buttons. The BiS lists come from [lazbisalt](https://github.com/aquietone/lazbis) (MIT licensed, included in `lib/bis`).

## What it does

- **Database** — one shared list of items, spells, AAs, discs and commands, searchable, with a Use button that fires it on the whole crew or one toon.
- **Commands, Burns, Toggles** — the E3 commands and burn buttons you reach for, and crew-wide on/off switches.
- **DPS & bots** — live DPS, fight stats with a drill-down into a single fight or a single mob, and a bot watcher that reports on every toon.
- **Inventory** — what every toon carries, with a search bar and Trade buttons to move tradable items (and alt currency, via Create and Reclaim) between toons.
- **E3 inis** — edit your E3 inis in game, the safe way: lines are switched off, never deleted.
- **Maps** — your EverQuest maps and the World Atlas, with you, your group, your target and live mobs on them.
- **BiS** — best-in-slot lists per class with upgrade suggestions, and epic step tracking.
- **Troubleshoot** — every problem it can find, in one list, with a fix button where the fix is safe.

## Updating

In game: **Setup > Updates > Check for updates**. It downloads the release, checks its SHA-256 and version, backs up your whole EQmanager folder first, and can roll back. It never touches `personal.lua`.

## Contributing

Issues and pull requests are welcome. Keep it plain: the player is not a programmer, so explain what a change does in the game, not in code. Never invent a spell, AA or item name, and never change another tool's E3 ini lines (Turbo's loot hooks, ToggleMeleeDist's melee distance).

## License

MIT. See [LICENSE](LICENSE).
