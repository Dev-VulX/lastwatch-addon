# Last Watch Guild

The guild add-on for Last Watch (lastwatch.gg) in World of Warcraft: Forever. It only works on characters in
Last Watch: in any other guild it sends nothing, listens to nothing and saves nothing for the website.

## Install

1. Close WoW.
2. Unzip into `World of Warcraft\_forever_\Interface\AddOns` so you have `AddOns\LastWatch-Guild\LastWatch-Guild.toc`.
3. Start WoW and make sure **Last Watch Guild** is ticked on the AddOns screen.
4. In game, open each of your profession windows once so your recipes are saved.

## Using it

Click the shield by your minimap (or the game's add-on button) to open the Last Watch window. Its tabs:

- **Find a crafter:** type what you need, or pick a profession from the drop-down. Click anything in the list to
  open its order window: what it takes (with how many you have in your bags and bank), who can make it, and a
  **Place order** button.
- **Orders:** crafting orders, like the work orders from Dragonflight but just for Last Watch. Pick **Orders I can make**,
  **My orders** or **Everything in the guild**. Each order has the buttons that fit it: **Take it**, **Made it**,
  **Mail it** (fills in the mail at a mailbox), **Mail mats**, **Got it**, **Let go**, **Cancel** and **Whisper**.
  You hear a sound and get a line in chat when someone orders something you can make, takes your order, or finishes it.
  The tab shows a green count when something is waiting on you.
- **Requests:** not sure exactly what to order? Click **Post a request** on the Orders tab and say what you need in
  your own words, like "pre-raid chest for our new rogue", optionally picking a profession. Crafters with that
  profession hear a sound and see it; one clicks **I can make it**, picks which of their recipes answers it (or
  **Something else**), and from there it works like any other order.
- **Send errors to the author (1.30.0):** off unless you switch it on, under **Guild life > Settings**. If the add-on breaks, the error, where in the code it happened, the version and your character's name go to the person who makes it. Nothing else.
- **Ad box in every new zone:** walk, ride, fly or port into a new zone and the recruiting ad box pops up for that zone's General chat. One click posts it. Once any officer posts in a zone, every officer's add-on leaves that zone alone for 30 minutes; **Skip this one** also leaves it for 30 minutes. In a fight it waits until the fight's over. **Done for today** (or **Not this flight** on a flight path) stops the boxes.
- **Only zones at our level:** no ad box in zones whose lowest level is more than 5 above the guild's highest-level member (with the top at 27, Searing Gorge and Burning Steppes are skipped; Stranglethorn still asks). It goes up by itself as the guild levels.
- **Waits for General:** if you click Post it before the game has moved General to the new zone, the button says Wait... and wakes up once it has. If the game drops the ad, the box comes back and the zone isn't counted.
- **Only when we need people (1.27.0):** the ad box stays away once the guild has 80 people, and comes back when it drops below that. Alts the add-on knows of don't count. Officers can change the number under Officers > Announcements > Recruiting ads. The ad box switch there is each officer's own.
- **Everything starts off (1.27.0):** on a new install no announcements or ad boxes are on until switched on. Updating keeps all your notes, messages and switches.
- **Advertise now always works:** a deliberate click isn't blocked by the 30-minute rule; the box tells you when the ad last went out there.
- **One question box at a time:** the message of the day, recruiting ads, invites, donations and the officers' summary
  never pile on top of each other. The next one shows after you answer the first.
- **Gold and game statistics (1.18.0):** My character shows a **Gold** section (gold carried, total gold acquired,
  most gold ever owned, gold from quests, looting, auctions and the rest the game keeps) and, further down, every
  number on the game's own Statistics page (Achievements window), grouped the way the game groups them. Each
  member's add-on reads only its own character, and the numbers go to officers and onto each member's character
  sheet on lastwatch.gg (Stats, then **All game statistics**). Inspired by the Forever IRS add-on by wowplayer95.
- **Character sheet (1.20.0):** My character shows the numbers from the game's own character panel: Strength,
  Agility, Stamina, Intellect, Spirit, armor, health, mana and mana regen, melee damage, speed, attack power, hit
  and crit, ranged attack power and crit, spell damage, healing, hit and crit, defense, dodge, parry, block and
  resistances. They're read at login, whenever your gear, level or talents change, and every 5 minutes. Buffs
  change the numbers, so the add-on keeps your least-buffed reading until your gear changes. Druid forms and
  combat are skipped. They go to officers and onto your character sheet on lastwatch.gg with the next upload.
- **New version notice (1.21.0):** when a guildie has a newer version than you, one line in your own chat says so, with
  where to get it. Once per login. People on versions before 1.21.0 get one whisper instead, sent by the add-on of
  the officer who's posting for the guild, at most once every 3 days.
- **Members:** everyone in the guild, with **Compare with me** to see your stats side by side at the same hours played. Click a name to see their level, rank, main or alts, professions and gear
  (hover an item for its tooltip). Members without the add-on show their roster info.
- **Officers** (officers only): guild announcements: rotating notes, message of the day, calendar reminders,
  welcomes and shout-outs, and timers. The highest guild rank online with the add-on does the posting, all by itself.
  Officers are Guild Leader, Captain, Sergeant and Corporal. Officer notes are for Captains and up.
- **Officer notes (1.26.0, officers only):** Officers > Announcements > Officer notes. Reminders that post in officer chat, never guild
  chat. Any officer can add, change, switch off or delete one, and **Post now** says it right away. Only officers' add-ons have them.
- **The record (1.28.0, officers only):** Officers > Activity keeps everything that happens in the guild for good: who joined and
  who invited them, who left, who was kicked and by whom, rank changes, old versions of notes and the message of the day, and
  blacklist changes. Type any name, past members too, and click for their whole history. Nobody can change or delete any of it.
  Someone kicked goes on the blacklist by themselves, and officer chat says when someone leaves or is kicked.
- **Blacklist (1.24.0, officers only):** Officers > Blacklist. Type a first and last name and why (a reason is required), click **Add**. Every officer's add-on
  gets the same list, and any officer can change it. If someone on it joins the guild, a box tells officers; if you invite one, your chat
  says so. Since 1.25.0 officers are also warned before that: when they whisper you, stand under your mouse, are targeted, join your group,
  or you type `/ginvite` and their name. It also knows alts and new names it saw while they were in the guild, and if a regular member invites one, officers
  online are told and the member gets a line saying the officers asked not to (no reason given). Nobody is removed automatically. It never goes to members or to the website.
- **Guildies on the world map (1.29.0):** everyone with the add-on who's sharing shows as their class icon while you have the map open. Point at one for
  name, level and class. Guild life > **Map** has a switch to stop sharing where you are. Never from inside a dungeon, raid or battleground.
- **Horde kills on the map (1.29.0):** every Horde player a guildie kills out in the world leaves a tiny skull, and hotspots grow and turn red. Point at it for the name, level, race and class,
  who got them and when. The skull in the corner of the map turns them on and off; Guild life > **Horde kills** lists them all.
- **Busy hours (1.29.0):** Guild life > **Busy hours** shows everybody how many guildies are usually on at each hour of the day. It used to be for officers only. Averages, never names. Since 1.30.0 you can pick one day of the week, and it names the best evening.
- **Pins on calls for help (1.29.0):** Help and Getting ganked put a pin on everyone's map for five minutes. Recent calls are listed under Guild life > Help.
- **A smarter guild bank ledger (1.29.0):** rearranging the bank doesn't look like taking and giving. What someone takes out and puts back within three hours cancels out, and only the difference is listed.
- **Blacklisted people marked in chat (1.29.0, officers only):** (Blacklisted) in red before what they say, in any chat. Officers > Blacklist has the switch.
- **Guild calendar (1.29.0):** guild events on the in-game calendar go to the website's Events page and the Discord events card with an officer's upload.
- **Points and bank gold on the record (1.29.0, officers only):** Officers > Activity keeps every loot point change, every bit of gold taken out of the guild bank, and every change to who gets credit.
- **Milestones as a competition, race check-ins and contest rules (1.29.0).**
- **Quick menu (1.29.0):** right-click the shield by the minimap for the things you want in a hurry: help, adding your target to the Grudge List, a group, the map, the bank, crafters and orders.
- **I'm okay now (1.29.0):** after a call for help, one click on the same page takes the pin off everyone's map and says you're fine.
- **Group ping (1.29.0):** when someone asks for a group in guild chat, everyone with the add-on who fits (level and role) gets a box with a sound that says why.
  Everyone else gets one line in their own chat. It waits while you're busy and stops when the group is full. Party up has the switch, a **Test** button and **Find me a group**.
- **Who can make this (1.29.0):** item tooltips say which guildies can make it, green if they're on.
- **Whose alt is talking (1.29.0):** in guild chat, an alt's line starts with their main's name.
- **Class and level at your cursor (1.30.0):** point at anybody and it's written right over your sword. Players: level and class in their class color. Mobs and NPCs: level, elite or rare, and what kind of creature. Gray is easy, red will wreck you. Guild life > Settings turns it off or hides it while you're fighting.
- **Zone levels (1.30.0):** point at a zone on the world map and its levels show under its name at the top.
- **Faire and reps (1.30.0):** point at anything the Darkmoon Faire takes and the tooltip says so, what it's worth and which guildies need it. Pick what you need under Guild life > **Faire and reps**; it counts down as you collect. Works the same for reputations you're working on. Chat tells you when you pick one up or sell one, and at a mailbox it fills in the letter to whoever needs it.
- **Never repair with guild bank gold (1.30.0):** covers the guild bank repair button at vendors, for you only. Starts on for the Guild Leader. Switch under Guild life > Settings.
- **Level and class in chat (1.30.0):** shows something like [39 Priest] before what someone says. Off until you tick it under Guild life > Settings.
- **Groups (1.29.0):** Guild life > Groups: who ran what with whom in the last three weeks, who you play with most, and who's saved to which raid.
- **Rules tab:** the Last Watch guild rules, word for word from the Handbook on lastwatch.gg: the code, guild chat and Discord, out in the world, the guild bank, and how problems are handled.
- **Guild bank tab:** everything in the guild bank, for everyone in Last Watch with the add-on: search it, pick a shelf, hover an item for its tooltip. Click **Ask** to request some: every officer online gets told right away (or as soon as one logs in), and you get a message when it's on its way. Officers answer on **Requests** with **Sent it**, **Can't** or **Mail it** (fills in the mail at a mailbox, once the item is out of the guild bank).
- **Guild bank ledger (1.28.0):** when an officer opens the guild bank, the add-on reads the bank's own item log: who put what in, and who took what out. The game keeps only the newest entries; the add-on keeps them for good and never counts one twice. Officers see the whole ledger on Guild bank > Ledger; everyone else sees Gifts, the thank-you list of who put things in. It goes up to lastwatch.gg with your next upload.
- **Guild bank gold (1.22.0):** open the guild bank and its Money Log, and the add-on saves how much gold is in the bank and who put in how much. It never counts an entry twice, however often you open it. **Guild bank > Gold log** shows every entry and **Gold givers** adds it all up. Wrong name, or worth saying where the gold came from? Officers click **Fix**; fixes stay put. It goes to everyone with the add-on, and to lastwatch.gg with the next upload.
- **Stand-in pictures (1.23.0):** officers' add-ons read each guildie's race and gender from the guild roster, so lastwatch.gg can show the right stand-in for anyone without a picture. Nobody has to do anything.
- **Guild bank page (1.28.0):** open the guild bank and wait a few seconds. The add-on counts every tab by itself, shares it with the guild, and puts it on the Guild Bank page of lastwatch.gg with your next upload. No bank character and no Stashwise needed. Your rank has to be able to see every tab; otherwise nothing is saved.
- **My character:** your professions and recipes, **Update my character**, and a **Main character** drop-down
  that marks your other characters as alts.

Along the bottom: **Share with guild**, **Website export** (officers, on any of their characters) and a
**Minimap button** tick box. Drag the shield to move it around the minimap.

## Test all: the add-on checkup

In Last Watch it's under **Officers > Tests > Run all** (officers only). Tendwell and Stashwise windows have a small **Test all** button. It opens the add-on checkup
and starts right away: it tries every feature of all three add-ons, one at a time, spaced out so the game never
throttles you or drops you: anything that talks to the server waits at least 4 seconds after the last one and
until the send queues are empty. It pauses in combat, and it never posts in chat, invites, mails or moves items.
Any error is caught: a step breaking, an error an add-on records while it runs, or the game blocking an action.
When it's done, click **Save for Claude**. The game reloads and writes the report into
`WTF\Account\<account>\SavedVariables`. Send any one of `LastWatch-Guild.lua`, `Tendwell.lua` or `Stashwise.lua`:
each holds the whole report, and the last 10 runs are kept. `/checkup` opens it too.

**Officers > Tests > Test checklist** (officers only): the test checklist. Every feature, what to do to try it, and where it stands:
**Seen working** (the add-on saw it do its job and marked it by itself), **Works** or **Broken** (you clicked it),
**Error** (it failed), **Retest** (a newer version changed it after it was tested) or **Not tested**. The results are saved in
`LastWatch-Guild.lua` and printed at the bottom of the Debug report, so one file shows exactly what has been tested.

**Officers pass data along:** every member's add-on sends their own character (level, gear, professions, recipes, stats)
to the guild. Officers' add-ons (Corporal rank and up, decided by rank alone, so new officers are included the moment
they're promoted) also trade everything they've collected with each other in the background. A member's data reaches
whoever uploads as long as any officer was online with them once. Only officers pass along other people's data, so a
member can't send in someone else's. It's spread out slowly so it never gets in the way.

**Updating the website:** log out or type `/reload`, then use **Upload add-on file** in the Member Hall on lastwatch.gg. No copying or pasting.

Typed commands still work for anyone who likes them: `/lw`, `/lw craft <item>`, `/lw main`, `/lw sync`, `/lw export`, `/lw tests`.

See [PLAN.md](PLAN.md) for everything planned.

## Errors get saved

An error recorder ships in the whole family of add-ons (Last Watch, Tendwell, Stashwise, Handiwork, See You Soon, Chat Scribe). Any error one of them hits is saved with the add-on, version, message, where it happened and how often, in that add-on's own file in `WTF\Account\<account>\SavedVariables`. The first time a new error happens, a small notice pops up with a **Show errors** button; to copy the list, click in the window and press Ctrl+A, then Ctrl+C.

**Sending them in:** off unless you switch it on, in this add-on's settings or under Options > AddOns > Add-on errors. Errors then go to the person who makes the add-on: one at a time, slowly, each different one once, with a count and your character's name. Nothing else is sent.
