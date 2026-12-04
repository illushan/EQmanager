# Publishing EQmanager, and how players get your fixes

## How it works

```
   you                                  GitHub (free)                      a player's EQmanager
   ---                                  -------------                      --------------------
   fix something, raise VERSION   ->    a release v1.33 with two files:    Setup > Updates (or once a day by itself)
   run Make-Release (one command)       EQmanager-1.33.zip                   reads latest.json: "1.33 is out, here is what changed"
   upload the two files                 latest.json  (version, notes,      Update to 1.33 -> download, check the SHA-256,
                                                      zip address, SHA-256)   back up, copy in, restart
```

The player installs EQmanager once by hand. After that, **Setup > Updates** does the rest. The address it looks at is in `update-source.txt` inside the release, and `Make-Release` writes it for you.

What the updater does for safety:
- **Addresses:** it only uses `https://` addresses. `latest.json` is read as data and never run.
- **Checking the zip:** the zip must match the SHA-256 in `latest.json`, and its `init.lua` must say the promised version. Otherwise nothing changes.
- **Backups:** the whole EQmanager folder is backed up before anything is copied. Setup > Updates > Backups > **Roll back** puts it back.
- **Your files:** `personal.lua` is never overwritten, and nothing is deleted except files you list as removed (see "Removing a file"). Those go into the backup.
- **No freezing:** downloads and unpacking use Windows' own `curl.exe`, `certutil` and `tar.exe` in a minimized window, so the game doesn't freeze.

## Where to publish: GitHub, or RedGuides, or both

| | GitHub releases | RedGuides resource |
|---|---|---|
| Cost | free | free (players need a RedGuides account) |
| Updating | EQmanager's own Setup > Updates | the RedGuides Launcher updates "watched" resources by itself |
| Needs this updater | yes (it is built for this) | no |
| Good for | anyone, any MacroQuest | players who already use the RedGuides Launcher |

Start with GitHub: the updater is made for it. You can post the same zip on RedGuides later, and its players then update through the Launcher.

## One time: set up GitHub (web pages only, no command line)

1. Make an account at **github.com**.
2. Make a repository: **+** (top right) > **New repository**. Name it `EQmanager`, choose **Public**, and tick **Add a README**.
3. Choose how you'll upload:
   - **The website:** in the repository, **Add file > Upload files**. You drag in the files you need for releases, which are just the two release files (see below).
   - **GitHub Desktop**, the easiest way to keep the code itself in the repository. Install it from desktop.github.com and clone your repository to a folder. Copy your `lua\EQmanager` folder into it as `EQmanager`, without `personal.lua`, plus the `For publishing` folder and `.gitignore`. Then **Commit** and **Push**. The `.gitignore` keeps `personal*.lua` out even if you forget.
4. Write down your address. Players' EQmanager will read:
   `https://github.com/YOUR-NAME/EQmanager/releases/latest/download/latest.json`
   (Make-Release writes this into `update-source.txt` for you).

## Every release (about five minutes)

1. **Version:** in `lua\EQmanager\init.lua`, change `local VERSION = '1.32'` to the new number, for example `'1.33'`. Write what changed at the top of README.md.
2. **Make the two files.** In PowerShell, in the `For publishing` folder:
   ```
   .\Make-Release.ps1 -Version 1.33 -Owner YOUR-NAME -Source "C:\EQ\...\lua\EQmanager" -Notes "Fixed the map zoom; trade checks No Drop"
   ```
   If Windows blocks scripts, run this instead:
   `powershell -ExecutionPolicy Bypass -File .\Make-Release.ps1 -Version 1.33 -Owner YOUR-NAME -Source "..."`.
   You get `release\EQmanager-1.33.zip` and `release\latest.json`. It also lists any of your toons' names it found; see the checklist below.
   With Python installed, `python make_release.py --version 1.33 --owner YOUR-NAME --source "C:\...\lua\EQmanager" --notes "..."` does the same.
3. **On GitHub:**
   - Go to your repository, then **Releases** > **Draft a new release**.
   - Under **Choose a tag**, type `v1.33` and pick **Create new tag**.
   - Fill in **Title** (`EQmanager 1.33`) and paste the notes.
   - Drag in **EQmanager-1.33.zip** and **latest.json**, then **Publish release**.
4. **Done.** Players see it in Setup > Updates when they press Check, or within a day by itself. Troubleshoot tells them too.

**Or let GitHub build it.** If the repository holds the `EQmanager` folder and `For publishing` (step 3 of the setup), copy `.github/workflows/release.yml` into the repository too. Then you only raise VERSION, write `RELEASE_NOTES.md`, push, and make the release with the tag `v1.33`. GitHub runs `make_release.py` and attaches the two files itself.

## Testing a release before players get it

- Tick **Set as a pre-release** when you publish. `releases/latest/...` skips pre-releases, so players won't get it.
- On your own PC, in Setup > Updates, type the pre-release's own address and press **Use this address**, then **Check for updates**:
  `https://github.com/YOUR-NAME/EQmanager/releases/download/v1.33/latest.json`
- If it works, edit the release on GitHub, untick pre-release, and tick **Set as the latest release**. Then clear the address box in Setup > Updates so `update-source.txt` decides again.

## Removing a file in a new version

EQmanager loads every file in `modules`, so a deleted tab would keep loading for players unless the update removes it. List each removed file when you make the release:
```
python make_release.py ... --remove modules/oldtab.lua --remove lib/oldthing.lua
```
The updater moves them out, keeping them in the backup. It only accepts plain paths inside the EQmanager folder, never `personal.lua`.

## Numbers

- **Version numbers:** `1.33` for a normal release and `1.33.1` for a quick fix; the updater compares them number by number.
- **`minVersion`:** if a release needs an older one first, add `"minVersion": "1.30"` to `latest.json` (edit it before uploading). Older installs are then told to update by hand.

## Before your first public release: checklist

- [ ] **Your toons' names.** Make-Release lists every file with a word from `private-words.txt`. Today that is the README (your own story) and DPS and Bot watcher:
  - examples in comments in `dbw\parser.lua`, `resolver.lua`, `tracker.lua`, `chat.lua` and `watch.lua`
  - two real crew-specific pieces in `dbw\watch.lua`: the "double cures" check names Stuben and Beefyshm, and the E3 variable list has `StubenSavesDown` and `CakesTank`

  Ask the AI to make those general first. They do nothing for other players, but they shouldn't be there.
- [ ] **A public README:** what EQmanager is, how to install it (copy `EQmanager` into `lua`, then `/lua run EQmanager`), what it needs (MacroQuest, E3Next, MQ2Nav for nav), and how to update (Setup > Updates).
- [ ] **Other people's work.** EQmanager includes:
  - lazbisalt's BiS lists, which are MIT licensed. The license is included in `lib\bis`; keep it.
  - DeBuffWatch's two pictures (`icons\debuff.png`, `icons\debuff_alert.png`). Ask its author, or have the AI draw new ones.
  - `lib\inifile.lua` from dpsparser, which is your own.

  Ideas taken from other tools are fine. The spell art and maps are read from each player's own EverQuest folder, not shipped.
- [ ] **A license for EQmanager,** so people know what they may do with it. MIT is the usual choice for MacroQuest Lua: on GitHub, **Add file > Create new file**, name it `LICENSE`, then **Choose a license template**.
- [ ] **Leave out:** `personal.lua`, your dumps, scans and E3 inis, "For Bingle", "AI consolidation" and "Fixes for your tools". Only the `EQmanager` folder goes in a release.
