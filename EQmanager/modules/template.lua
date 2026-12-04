--[[
  template.lua - HOW TO ADD A NEW TAB. This file is an example, not a tab:
  EQmanager never loads a file called template.lua.

  To add a tab of your own:
    1. Copy this file to a new name in the same folder, e.g. modules/mytab.lua
       (the file name becomes the tab's id).
    2. Change the label below to the name you want on the tab.
    3. Put your window code in the draw function. Keep it plain language -
       every label should say what the button DOES in the game.
    4. Press "Find new tabs" in the Modules tab (or restart EQmanager).
       Your tab appears on its own. You never have to touch init.lua.

  What you get in draw(ctx) and tick(ctx):
    ctx.cfg   - the saved settings: cfg.roster (your toons), cfg.iniDir,
                cfg.iniSuffix, cfg.server, cfg.target (who "Send to" is).
    ctx.core  - the core's tools. The useful ones:
      core.send(cmd)          send a command to whoever "Send to" says
                              (whole crew, my group, or one toon)
      core.sendTo(name, cmd)  send a command to one toon by name
      core.runHere(cmd)       run a command on this toon only
      core.targetLabel()      "whole crew", "my group" or the toon's name
      core.me()               this toon's name
      core.groupNames()       who is in your in-game group right now
      core.rosterNames()      the toons from Setup / the personal file
      core.log(msg)           add a line to the Modules tab's activity list
      core.markDirty()        your settings changed: they save in a moment
      core.kindCmd            how each kind of thing is fired:
                                item  -> /useitem "<name>"
                                spell -> /cast "<name>"
                                aa    -> /aa act <name>
                                disc  -> /disc <name>
      core.listDir, core.fileExists, core.isDir, core.readFile,
      core.writeFile, core.copyFile, core.ensureDir
                              small file helpers
      core.dumpDir()          the dump folder: save your tab's files in it
      core.winPath(path)      a path shown the Windows way (backslashes)
      core.openFolder(path), core.showFile(path)
                              open Windows Explorer there
      core.popoutButton(tabId, part, title)
                              a "Pop out" button: that part of your tab opens
                              in its own little window. Give your tab a
                              drawPopout(ctx, part) function that draws it.
      core.shared             a mailbox between tabs: core.shared.cmdbox =
                              text puts it in the Commands box,
                              core.shared.hotkeyAppend = text adds it to the
                              social being edited.
      core.personal           the personal file's table ({} if there is none)

  Rules that keep the window tidy (see README.md for the full list):
    - Never write a toon name, server or path into a tab. Read them from
      ctx.cfg or core.personal instead, so the same code works for anyone.
    - If you change an ini file, use lib/inifile.lua. It keeps every line's
      own text and line endings. Switch a line off with ';' - never delete it.
    - Never touch lines owned by another tool (Turbo's loot hooks, the
      berserker's melee distance lines, AdventureTime's rez lines).
    - Slow work (reading files, scanning) goes in tick(ctx), which runs in
      the background every tenth of a second. draw(ctx) only shows things.
    - Use only plain letters and symbols in labels: the game's font may not
      have fancy dashes or accents.
]]

local function draw(ctx)
    local core = ctx.core
    ImGui.TextWrapped('This is the example tab. Copy this file to make your own - see the comments at the top.')
    ImGui.Separator()
    ImGui.Text('Your toons:')
    local names = core.rosterNames()
    if #names == 0 then
        ImGui.TextDisabled('No toons yet - run Setup first.')
    else
        for _, n in ipairs(names) do ImGui.Text('  ' .. n) end
    end
    ImGui.Separator()
    ImGui.TextWrapped('Pick someone in "Send to" at the top, then press the button. It sends "/echo hello from EQmanager" to them.')
    if ImGui.Button('Say hello') then
        core.send('/echo hello from EQmanager')
        core.log('The example tab sent a hello.')
    end
end

-- Optional: background work, called every tenth of a second.
-- local function tick(ctx) end

return {
    id = 'template',
    label = 'Example',
    -- group: which tab on the top row it sits under:
    --   'Home', 'Play', 'E3', 'Hotkeys', 'UI', 'Tools', 'Files', 'Help', 'Setup' - or leave it out for 'More'
    group = 'More',
    order = 900,
    version = '1.3',
    draw = draw,
    -- tick = tick,
    -- Optional: called when the tab is switched on or off in the Modules tab.
    -- onEnable = function(ctx) end,
    -- onDisable = function(ctx) end,
}
