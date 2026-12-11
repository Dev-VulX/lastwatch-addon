# Last Watch add-on

The Last Watch guild add-on for World of Warcraft: Forever.

## Install

1. Close WoW.
2. Unzip into `World of Warcraft\_forever_\Interface\AddOns` so you have `AddOns\LastWatch\LastWatch.toc`.
3. Start WoW and make sure **Last Watch** is ticked on the AddOns screen.
4. In game, open each of your profession windows once so your recipes are saved.

## Using it

Click the shield by your minimap (or the game's add-on button) to open the Last Watch window. It has three tabs:

- **Find a crafter:** type what you need, or pick a profession from the drop-down.
- **Members:** everyone in the guild, with **Compare with me** to see your stats side by side at the same hours played. Click a name to see their level, rank, main or alts, professions and gear
  (hover an item for its tooltip). Members without the add-on show their roster info.
- **Officers** (officers only): guild announcements: rotating notes, message of the day, calendar reminders,
  welcomes and shout-outs, timers, and the posting order.
- **My character:** your professions and recipes, **Update my character**, and a **Main character** drop-down
  that marks your other characters as alts.

Along the bottom: **Share with guild**, **Website export** (officers, on any of their characters) and a
**Minimap button** tick box. Drag the shield to move it around the minimap.

**Tests** (top right, next to Debug): the test checklist. Every feature, what to do to try it, and where it stands:
**Seen working** (the add-on saw it do its job and marked it by itself), **Works** or **Broken** (you clicked it),
**Error** (it failed), **Retest** (a newer version changed it after it was tested) or **Not tested**. The results are saved in
`LastWatch.lua` and printed at the bottom of the Debug report, so one file shows exactly what has been tested.

**Updating the website:** log out or type `/reload`, then use **Upload add-on file** in the Member Hall on lastwatch.gg. No copying or pasting.

Typed commands still work for anyone who likes them: `/lw`, `/lw craft <item>`, `/lw main`, `/lw sync`, `/lw export`, `/lw tests`.

See [PLAN.md](PLAN.md) for everything planned.
