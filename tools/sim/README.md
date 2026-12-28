# A pretend game

Runs the whole add-on outside WoW, with as many players as you like. Needs Python with `lupa` (`pip install lupa`), and Playwright for the pictures.

- `python3 test.py [OLD_LASTWATCH-GUILD_FOLDER]`: checks that have to hold before a release. With an old version's folder, it also checks the two get along.
- `python3 scale.py 1000 60 30`: a guild of 1,000 with 60 on for 30 minutes. How much everybody hears, sends and waits. About 12 MB of memory a player, and more while they log in.
- `python3 look.py OUT_DIR [MEMBERS]`: a picture of every page. Icons are brown squares, and the font isn't the game's.

`game.lua` is the game. When the add-on starts using something new from the game, add it there. The names in `guild.lua` are made up.
It can't tell you whether the real game allows something, only whether our own code does what we meant.
