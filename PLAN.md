# Last Watch add-on: plan

The guild's own add-on for World of Warcraft: Forever. One add-on for everyone in Last Watch.
It's recommended, not required: nothing in the guild needs it, but it powers the website's
profiles, stats and crafting list. Downloads come from this repository's releases, and the
**Download** button on lastwatch.gg/addon/ always points at the newest one.

## Next update (saved up, not built yet)

Rule (Dave, Dec 22, 2026): don't release small changes one at a time. Add them here, and build and release
them together when Dave says so.

- **Close the whisper window after automatic whispers:** Dave uses messenger-style whisper windows. When the add-on
  whispers someone by itself (the update notice), the window shouldn't stay open on his screen; it should open
  normally if they answer. To check: which whisper-window add-on or game setting he uses. The game's own pop-out
  whisper windows open from CHAT_MSG_WHISPER_INFORM without asking the chat filters.
- **Posting order by guild rank, all automatic (Dave, Dec 22):** no personal names anywhere in the add-on, and nothing
  to set up. The highest guild rank online with the add-on posts; the next rank down takes over automatically.
  Same rank: alphabetical by character name, so every add-on picks the same person (as it does now).
  - Announce.lua: drop the built-in list of people (`DEFAULTS.order`), `Priority` goes by the roster's rank only,
    remove `ApplyCode` (LWORDER). Delete the order already saved on people's computers, and ignore one sent by an
    older version, or the old names come back.
  - OfficerUI.lua: remove the name boxes, Add a person and Paste from the website. Show the order as a read-only
    list (character and rank, who's posting now).
  - Export.lua: stop sending `postOrder`. Website, same day: remove the posting order editor and its code from
    Officers' Quarters > In game, desktop and phone.
  - Tests.lua: retire "Posting order from the website", add a rank order check. Take the personal names out of its
    how-to text ("Laura works") too, and out of the code comments.
  - Test with old and new versions online together: both must pick the same poster, so nothing posts twice.
  - Replaces the "Only one poster" order and "Dave manages it" further down.
- **BUILT on the `next-update` branch as 1.22.0, not released yet (Dec 22):**
  - Only works in Last Watch (Core.lua `ns.InGuild`, `ns.GuildCount`): in any other guild it sends, hears and saves nothing.
  - Only listens to guildies (Comm.lua `Trusted`), and keeps at most 20 half-received messages per person.
  - Now called Last Watch Guild, because another public add-on is called Last Watch. The folder stays LastWatch-Guild.
  - When it's released: change the add-on's name on the website's Guild add-on page, desktop and phone.
  - Officers > Activity: a leave drops off once the person rejoins, and a join, quit and rejoin on the same day is all
    recorded (Officer.lua `O.LogShown`, `AddLog`). The website already does this (live Dec 22).
  - To test in game: window opens in the guild; whispered data still arrives (Members tab fills in); a character in
    another guild gets the "only works for Last Watch" line. Debug shows "Last Watch: true/false".
- **No personal names in this file either:** it's public. Goes with the posting order change above, and covers the
  copy inside the add-on folder.

- **Guild bank gold comes from the real guild bank (Dave, Dec 22; wants to build this that night):**
  - The bank character stays, with its link and its items. It no longer holds gold, so stop counting or showing its
    gold as the guild's.
  - No bank tab has been bought yet, so there are no guild bank items to track. For now it's gold only: the balance,
    and the game's own Money Log (who put in or took out how much). Tabs and items come later.
  - Opening the Money Log is what updates it: the add-on then saves who gave how much and how much gold is in the bank,
    and keeps a running total for each giver. Opening it again must not count the same entry twice.
  - An officer can fix a log entry: change who gets the credit, and add a note saying where the gold came from
    (for example, a blue sold from a guild run). Fixes stay put when the log is read again.
  - The website updates from this with the regular upload.
  - The first entries and fixes to check against are in Dave's private notes, not here (this file is public).
  - Show it in the bank tab and on the website's Guild Bank page, desktop and phone. Donor thanks and the bank fund
    total should use these numbers too, without counting gold twice that was already credited through the bank character.
  - To check in game first: whether WoW Forever lets add-ons read the balance and Money Log, and whether that only
    works with the guild bank window open. The game keeps only recent entries, so save them as they're seen.

- **Officer ranks don't match (found Dec 22):** the Officers tab and buttons show for any rank that can read officer
  notes, but other add-ons only accept shared changes from the top two ranks (Watch Commander, Captain). If Sergeants or
  Corporals can read officer notes, what they do in the tab stays on their own computer: raid points, bounties, contests,
  mentor pairs, bank answers and announcement settings. That matters for a raid leader who's a Sergeant. Use one rule in both places
  (Core.lua `IsOfficer`; Announce, Board, Bank, Orders and Officer check rank 0-1 on their own). Officer notes stay Captains and up.
- **Wiki:** update the pages in `wiki/` in the same update as any button, box or tab that changes. They go to the Wiki tab by themselves, except pages edited there (to add pictures), which are left alone.

## Ground rules

- Add-ons can't go online. Everything reaches the website through an officer's export.
- Shares only with Last Watch members. Never reads chat or whispers (the game's own loot notices aren't chat).
- Light on performance. Nothing that slows the game down.
- Forever restricts some add-on features inside dungeons and raids. Test everything there.

## Test checklist (1.5.10, Dave, Dec 11)

- Every feature is on a checklist in the add-on (Tests button, or `/lw tests`), grouped the way the window is.
- It keeps itself up to date: when the add-on's activity log shows a feature doing its job, the feature is marked
  Seen working; when it errors, it's marked Error. Dave can click Works or Broken (Broken saves the last few log lines).
- Each feature lists the version that last changed it. A result from an older version goes back to Retest.
- Results are saved in LastWatch-Guild.lua and added to the Debug report, so Dave and Claude can go through it together.
- New features get a checklist entry when they're added, and a feature's version is bumped whenever it changes.

## For every member

- **Profile data:** level, equipped gear and professions for the website's character sheet.
- **Everything you can make:** reads every recipe you know each time a profession window is opened
  (Alchemy, Blacksmithing, Cooking, First Aid, Enchanting and the rest), and keeps the list for each character.
- **Crafters page on the website:** built from everyone's lists. Search for an item ("Elixir of Water Breathing")
  and see who can make it, or browse by profession and by person. Shows each crafter's skill level and when
  their list was last updated. Links to Wowhead for the item's details.
- **Export format for the Crafters page:** the officer export writes `data/crafters.json` on the website:
  `{ updated, crafters: [ { name, class, picture, professions: [ { name, skill, max, recipes: [...], notes } ] } ] }`.
  The page shows each crafter's character picture with their Discord picture, skill bars, and every recipe.
- **Only what we can make:** the add-on keeps track of recipes guild members actually know. There's no master list
  of every recipe in the game. If a search on the website finds nothing, the answer is simply "we don't have that one."
- **On the website:** professions are collapsible; tapping a crafter under a profession opens a window with
  everything they can make in it. Alts are marked with their main. Every crafter of a profession is shown;
  there is no "still open" flag.
- **Mains and alts (automatic):** the add-on's saved data is shared by every character on a WoW account, so it
  knows which characters belong to the same player. Your highest level character counts as your main until you
  pick one with `/lw main` (or `/lw main Name`). Alts carry "alt of <main>" in the export, so the website marks
  them by itself; nothing about alts is typed into the website by hand.
- **In game:** officers' and members' add-ons share the lists, so you can look up "who can make this?" without leaving the game.
- **Stats** (counted from the day it's installed):
  - Kills: killing blows on players, honorable kills, mobs by type, critters
  - Deaths: to players, mobs, falling, drowning, lava
  - Distance traveled in miles: on foot, mounted, flight paths, boats. Teleports and hearthstones are ignored.
    May not count inside dungeons and raids.
  - PvP: honorable kills (lifetime, from the game), duels won and lost
  - Also: time played, quests completed, gold looted, potions drunk, fish caught, flight paths taken,
    hearthstone uses, jumps, times resurrected, dungeon clears
  - **Game statistics (1.18.0, Dave Dec 20):** everything on the game's own Statistics page, read by name
    (no fixed list of statistic numbers), lifetime: gold acquired and from where, most gold ever owned, gold
    spent, quests, kills, deaths, professions and more, plus gold carried. Gold goes in the Stats boxes on the
    website; the full list sits folded under them (All game statistics). Idea from Forever IRS (wowplayer95).
- **New version notice (1.21.0, Dave Dec 22):** guildies' add-ons compare versions; anyone behind gets one line in
  their own chat per login. Versions before 1.21.0 get a whisper from the posting officer's add-on (max every 3 days).
- **Character sheet numbers (1.20.0, Dave Dec 21):** Strength, Agility, Stamina, Intellect, Spirit, armor, health,
  mana, regen, melee, ranged, spell, defense and resistances, read from the game for your own character (inspecting
  can't see them). Least-buffed reading kept until gear, level or talents change; skipped in druid forms and combat.
  Exported as `sheet: [ { group, label, value, key, n } ]` plus `sheetAt`, shown on the website's character sheet.
- **Character sheets on the website (Dec 10):** click a name on the Roster page for a sheet laid out like the
  in-game character panel: gear in its slots (names, quality colors and item levels from the add-on; icons and
  tooltips from Wowhead's WoW Forever database), professions with skill bars, main and alts. Stats join the sheet
  once they're tracked. Dave shares everything on his own sheet, stats included.
- **Inspecting members without the add-on (Dec 10):** when one is close enough to inspect (group, target, mouse-over,
  or nearby name plate), the add-on quietly inspects them and saves their gear with the date and who saw it.
  Out of combat only, never while you're inspecting someone yourself, at most once every 6 hours per person.
  Their own add-on always takes over once they install it. Professions can't be seen by inspecting.
- **Stat sync:** members' stats quietly sync to any officer online at the same time, so nobody uploads anything.
- **Officer relay (1.7.0, Dave, Dec 13):** officers' add-ons trade everything each has collected, so the uploader has the whole guild. Officer = Captain rank and up, by rank only, never by name; new officers join automatically. Members only ever send their own data.
- **Raid standing:** see your own attendance and loot points in game.

## For officers

- **Guild export:** one export carries the roster, professions, recipes, gear and everyone's stats to the website.
- **Raid tracking:** attendance, join and leave times, who was present for each boss, and loot received.
- **Loot points (EP/GP):** keeps the guild's standings in one shared pool across all raids, with an in-game window.
  Follows the written loot rules: tanks and healers first, no rolling on ties, late without notice costs points.

## Guild announcements

- **Rotating message of the day:** sets the guild message of the day automatically, rotating through a list
  (raid night reminders, newest news, recruiting notes, requirements). Changes every few hours.
  Only works for ranks allowed to edit the message of the day.
- **Calendar reminders:** reads the in-game guild calendar and posts reminders in guild chat, for example
  "Raid tonight at 6 PM Eastern, invites at 5:45" a few hours ahead, and "Dungeon night tomorrow."
- **Rotating guild chat notes:** one note about once an hour at most: news, requirements, links to the website.
- **Smart timing (Dave, Dec 10):** the add-on watches who's online and decides how often each message goes out.
  - Keeps a memory of each member: when they came online, how long they've been on, and how many times each
    message was posted while they were online ("seen" means they were online for it; the game can't tell if
    someone actually read it).
  - Before posting, it checks who's online right now. If nearly everyone online has already seen that message
    several times, it holds back, down to once every 24 hours at most. If several people online haven't seen it,
    it posts it sooner.
  - Someone who just logged in gets a few minutes to settle in before a message goes out for them.
  - Officers' add-ons share the memory, so it doesn't reset when a different officer is the one posting.
  - Officers can set the limits (how many times is "seen enough", the shortest and longest wait) in the officer window.
  - **Hard timer, no matter what (Dave, Dec 10):** a fixed minimum wait between messages that nothing can override,
    not the smart timing, not a room full of people who haven't seen it. Rotating notes: at least 1 hour apart.
    Announcements (rotating notes, calendar reminders, donation thank-yous) never go out within 5 minutes of anything
    else the add-on posted; if one is due, it waits. Dave can change both timers in the officer window.
  - **Welcomes and shout-outs are on time, not queued:** they answer someone being there, so they never wait behind
    the timer. Instead they're bundled: after the first new arrival (or level 60, anniversary, epic) the add-on waits
    a minute or two to collect anyone else, then sends one line for all of them. Nobody is welcomed late or twice.
- **Officer window:** add, edit, reorder and switch off messages in game. Officers' add-ons share the list with each other.
- **Only one poster:** when several officers are online, their add-ons agree on one of them to post,
  so nothing appears twice. Who posts follows a set order:
  1. Dave
  2. Laura
  3. Ron
  4. Everyone else, by guild rank, highest first. Ties go alphabetically by name, so every add-on picks the same person.
- **Automatic hand-off:** the highest person in that order who is online takes over. If someone higher logs in,
  they take over right away. If the poster logs off, the next person in line picks it up with no gap and no repeats.
  The order is not built into the add-on. Dave manages it, with each person's characters grouped together so
  alts count for the right person, either in the add-on's officer window or in Officers' Quarters on the website.
  Changes made in game ride along in the officer export to the website. Changes made on the website come back
  to the game as a short settings code you copy from the website and paste into the officer window.
- **Needs someone online:** posting only happens while an officer with the add-on is logged in.
- **Private pop-ups (option):** reminders can show privately to members who have the add-on instead of in guild chat.

## Officer suite (all in, per Dave: recommended options unless noted in the decisions below)

One officer window that makes running the guild easier. Officer data is shared between officers'
add-ons, so nothing lives on one computer and nothing is lost if someone quits.
Some actions (inviting, promoting, removing) may need an officer's click because of Blizzard's rules;
the add-on does the prep and the officer confirms.

### Roster
- **Roster manager:** search and filter by rank, class, level, last online, profession, main or alt.
- **Alt linking:** comes from the add-on (see Mains and alts above), so points, attendance and stats follow the person. Officers can correct a link if needed.
- **Join and leave log:** who joined, left, was promoted or removed, and when. Feeds the website.
- **Inactivity list:** anyone not seen for a set number of days, with one-click follow-up.
- **Rank helper:** checks your rank rules (time in guild, attendance, level) and suggests who's ready to move up.
- **Officer notes and warnings:** a private, shared log per player ("warned about loot drama, Dec 10").
- **Add-on check:** who has the add-on and which version, with a nudge for anyone out of date.

### Recruiting and new members
- **Applicants and trials:** track invite dates and trial periods; remind officers when a trial is due for review.
- **New member welcome (decided):**
  - The add-on notices new names on the roster and marks them "not welcomed yet."
  - The welcome comes from whoever is posting announcements (same order: Dave, Laura, Ron, then by rank).
  - Only members who are online get welcomed. Offline new members wait until they first log in.
  - One to three online: welcomed by name ("Hey, I see we've got some new members. Welcome, Pip and Vael!").
  - More than three: no names ("Hey, I see we've got some new members. Welcome to Last Watch!").
  - Everyone is welcomed exactly once; officers' add-ons share the list so nobody is welcomed twice.
  - Must read like a person typed it: short, casual, varied. Picked at random from the lists below,
    never the same line twice in a row, with a short random delay so it doesn't fire the instant they log in.
    Officers can add their own lines in the officer window.
  - With names ({names} becomes "Pip", "Pip and Vael" or "Pip, Vael and Nix"):
    - hey {names}, welcome in! holler if you need anything
    - welcome to the family {names} :)
    - {names}! glad you found us
    - oh hey, new faces. welcome {names}
    - welcome aboard {names}, grab a seat by the fire
    - {names} welcome! don't be shy in here
    - hey hey, welcome {names}! good to have you
    - welcome {names}! ask us anything, we don't bite (much)
    - glad you're here {names}
    - {names}, welcome! we're a chatty bunch, jump in
    - welcome in {names}, you picked a good one ;)
    - look who's here. welcome {names}!
  - Without names (more than three online):
    - hey, I see we've got some new members. welcome!
    - lots of new faces tonight. welcome everybody!
    - welcome to all our new folks, say hi in here
    - hey new people! glad you're here
    - big welcome to everyone who just joined :)
    - whole bunch of new names on the roster. welcome all!
    - welcome everyone, don't be strangers
    - the guild's growing! welcome in, all of you
    - hi new friends, holler if you need anything
- **Welcome kit:** whispers new members the website, Discord, handbook and raid times.
- **Join anniversaries:** a guild chat shout-out on each member's guild anniversary.

### Raids and events
- **Sign-ups and group builder:** balances tanks, healers and damage; tracks the bench (bench still earns points).
- **Raid readiness:** attunements (like the Drakefire Amulet for Onyxia), consumables and resistance gear, reported by members' add-ons.
- **Running late:** notices given in game count the same as the website button.
- **Play-time chart:** when the guild is most often online, to help pick event times. Officers only.

### Guild treasury
- **Donations ledger:** records materials and gold given to the guild through trades, for raid consumables and crafting.

### Officer reminders
- A daily officer digest when you log in: trials due, inactive members, people ready to promote,
  out-of-date add-ons, and a message of the day that hasn't changed in a while.

### Website sync
- All of it rides along in the one officer export, so the website's roster, profiles, events and
  Officers' Quarters stay in step with the game.

## Officer suite decisions (Dec 10, 2026)

- **Inactivity:** members show on the inactive list after 30 days without logging in. Flag only; nobody is moved or removed automatically.
- **Trials:** 2 weeks. Officers get a reminder when a recruit's trial is up for review.
- **Rank helper** (suggests only; an officer always decides), following the Ranks page:
  - Recruit to Sentinel: trial finished (2 weeks). Officers may choose Watchman instead for social members.
  - Sentinel to Vanguard: automatically recommended once a member is level 60 and has been in the guild 30 days.
    Level 60 is required no matter how long they've been in the guild. Attendance is shown alongside, but isn't required.
  - Corporal and up: officers decide together; the helper only shows attendance and time in the guild.
- **Officer notes and warnings:** visible to all officers (Captains and up). Never shown to the member.
- **Shout-outs** (same casual, human style as the welcomes, only while the person is online):
  guild anniversaries, hitting level 60, and early epics (below).
- **Epic loot (Dave, Dec 10):** the add-on keeps track of who wins epics, and is smart about cheering.
  - Each member's add-on counts the epics they already own (worn and in bags) the first time it runs, so someone
    who is already "epicked out" never gets a "first epic!" cheer.
  - Only gear counts: weapons, armor, rings, trinkets and the like. Mounts, recipes, quest items and bags don't.
  - Their **first and second** epic get a congratulations in guild chat ("grats on your first epic, Pip!").
    After that it stays quiet. Officers can change how many get cheered.
  - Counted from the game's own loot notices ("You receive loot: ..."), never from anyone's chat. In raids the
    officer's add-on also sees who looted what, so members without the add-on are counted there too.
  - **Fully epicked out (Dave, Dec 10):** one big celebration the moment someone's last slot turns epic
    ("Mack is officially epicked out! every slot purple"). Counts every armor, jewelry and weapon slot
    (a two-hander covers the off hand). Shirt and tabard don't count. The ranged/relic slot counts for hunters only,
    since other classes rarely find an epic one. Celebrated once per character, never again.
    Needs the member's own add-on, since only it can see what they're wearing.
  - Every epic is still recorded for the website (who, what, when, where), feeding profiles and raid loot history.
- **Welcome kit:** one short whisper a minute after the guild chat welcome: website, Discord, handbook, raid times.
- **Donations and guild bank:**
  - Until the guild bank is bought (100 gold), the add-on records gold and materials traded to officers for the guild.
  - A guild bank fund counts toward the 100 gold; progress shows on the website and in the message of the day rotation.
  - Once the bank exists, deposits are read from the guild bank's own log.
  - Donors get a casual thank-you in guild chat while online, and their names (no amounts) on a thank-you list on the website.
- **Officer digest:** a small window at login, only when something needs attention, easy to close.
- **Play-time chart:** officers only.
- **Raid readiness:** each raider sees their own checklist; officers see everyone's.
- **Join and leave log:** officers only.

## Debugger (Dec 10, always on)

- Records every add-on error (where, how often, the code path), a running log of what the add-on did
  (last 400 lines), and a check of which game features WoW Forever lets add-ons use, including the ones later
  steps need (combat log, message of the day, calendar, guild bank, loot, map position and so on).
- **Debug** button at the top of the Last Watch window; it turns red-dotted when there's an error.
- Everything is saved in LastWatch-Guild.lua at logout or /reload, so the report can be sent as that one file.
- Every new feature logs its key steps and reports its own failures, so problems can be found from one report
  instead of another round of installing test versions.

## Build steps

Built one step at a time; each step is tested in game before the next one starts.

1. **1.0 Foundation:** character, gear and professions; every recipe known; sharing between members' add-ons;
   "who can make this?" in game; the officer website export. *(done, tested in game Dec 10)*
2. **1.1 Stats:** kills, deaths, miles traveled and the rest of the stats list. *(built, Dave testing)*
   - Every stat has its own source and a backup when the game blocks one (combat log, map position); the
     debugger records which sources work.
   - **Compare by hours with the add-on (Dave, Dec 10):** the add-on counts hours played with it installed and saves
     snapshots (every hour for the first day, then every 5, then every 25). The Compare window (Members tab) shows
     you and another member side by side after the same number of hours, with a slider, or both right now.
     Only counts since install, so it's fair; the game only gives lifetime totals for honorable kills, quests,
     time played and level.
3. **1.2 Guild announcements:** message of the day rotation, calendar reminders, welcomes and shout-outs, the posting order. *(built, waiting for Dave's in-game test)*
   - Officers tab in the window: messages (add, edit, switch on/off, reorder, note or message of the day), switches,
     timers, and the posting order (only the guild leader edits the order). Shared with officers' add-ons by revision.
   - Poster: highest in the order among officers online with the add-on; listens 90 seconds after login before
     posting; hand-off within about 2 minutes when the poster leaves. Every post is announced to the other
     officers' add-ons so cheers, reminders and seen counts are never repeated.
   - Epic cheers use each member's own add-on data (epics owned at install, epics won since, fully epicked out).
   - Guild anniversaries count from the day the add-on first saw someone on the roster (the game doesn't give join dates).
   - Not yet: setting the posting order from the website's Officers' Quarters (planned with the officer suite).
4. **1.3 Raids:** attendance, bosses, loot and EP/GP standings, following the Loot Rules page. *(built, Dave testing)*
   - Starts on its own when an officer who leads or assists the raid zones in; Start raid / End raid on the Raid tab.
   - On-time check at 5:50 PM (the raid leader's clock), late without notice marked automatically, no-shows and standby by drop-down, swapped out keeps everything.
   - Boss EP by instance (Barrow Deeps 75, Hyjal 45, Onyxia 200), stayed-to-end 50, progression 100 per full hour on never-killed bosses when called, tanks and healers +20%.
   - Bidding: item box (shift-click or the loot window list), first-call row guessed from the item's stats, 20-second bids read from raid chat (exact words only, only while open), bid pop-up with buttons for add-on users, manual bid entry, winner by first call and tie-breakers, award with editable GP.
   - Weekly 10% decay on Tuesdays (GP floor 100). Standings shared with officers (newest revision wins, never over a raid in progress) and a summary to everyone, so raiders see their own points.
   - Adjustments with reasons, change log, past raids; standings and raids in the website export.
   - If the game hides raid chat in combat, the Raid tab says so and bids can be added by hand.
5. **1.4 Officer suite:** *(built, Dave testing)* in the Officers tab, with sections Roster, Ranks & trials, Donations, Activity and Announcements.
   - Roster manager: search, rank, class, away 30+ days, mains only, no add-on; sort by rank, name, level or last online; add-on version in red when old.
   - Member card for officers: time in the guild (join date editable, since the game doesn't tell add-ons), trial status, raids in the last 4 weeks, alt of, add-on version, raid readiness (Drakefire Amulet, fire resistance), promote and demote buttons, officer notes (Captains and up only).
   - Ranks & trials: trials up for review (14 days), ready for Vanguard (60 + 30 days, attendance shown), away 30+ days (flag only), older add-ons with a whisper nudge.
   - Join, leave, promote and demote log from roster changes.
   - Donations: after a trade from a guild member, the officer is asked "for the guild?"; guild bank fund toward 100g, bank-bought switch, thank-you in guild chat (names only), thank-you list.
   - Play-time chart: average online by hour, sampled every 10 minutes while an officer is on.
   - Daily digest at login, only when something needs attention.
   - Officer data goes only to Captains and up, by whisper; members' add-ons never receive it. Notes never go in the export.
   - Members: "I'll be late tonight" button on the Raid tab (counts as late with notice).
   - Not yet: sign-ups and group builder (the game calendar covers sign-ups for now), guild bank log (no bank yet), website pages for standings, donors and the bank fund (the data is already in the export).

6. **1.6 Crafting orders (Dave, Dec 13):** like Dragonflight's crafting orders, inside Last Watch. *(built, waiting for Dave's in-game test)*
   - Find a crafter results are clickable. Clicking one opens the order window: the item (with its tooltip), what it takes for
     the amount you pick, with how many you have in bags and bank (green enough, red short), and who can make it.
   - The order: how many (1 to 20), who makes it (anyone who can, or one crafter by name, online dot shown),
     materials (I'll send them, or the crafter uses their own), an optional tip in gold, and a note.
   - Orders go to every guildie with the add-on. Crafters who can make it (on any of their characters) hear a sound and
     get one line in chat; the Orders tab shows a green count of what's waiting on you.
   - Steps: Open, Being made (Take it), Made (Made it), Done (Got it). Also Let go, Cancel (the person who ordered, or any
     officer) and Whisper. Two crafters taking it at once: every add-on picks the same winner and the other is told.
   - Mailbox help: Mail it fills in the mail to the person who ordered and attaches a stack from your bags;
     Mail mats fills in the mail to the crafter. Trading works too; nothing is sent automatically.
   - Limits: 10 open orders per person; unfinished orders end after 14 days; finished ones clear after 7 days
     (or right away with Clear finished).
   - Orders placed while you're offline reach you after you log in: the add-on lists what it knows and other
     add-ons fill in what's missing, a few seconds apart, without repeating each other.
   - Not yet: orders on the website (they're not in the export yet), and counting each crafter's finished orders.

## Releases

- Each finished version is published as a GitHub release with a zip file.
- The website's Download button links to the newest release, so it never needs updating by hand.

- **1.8.0 (Dave, Dec 14):** crafting requests ("wanted"): post a need in your own words, optional profession; crafters with it are told and answer with I can make it (pick a recipe or Something else), then it's a normal order; Let go turns it back into a request. Also: question boxes (MOTD, recruiting ad, invite, donation, officers' summary) queue so only one shows at a time (Dave saw MOTD and the recruiting ad open on top of each other).

## Guild bank page (1.10.0, Dec 15)

- Blizzard's guild bank isn't something Last Watch has, so one character is the guild bank.
- Stashwise (0.4+) already tracks every character's bags, bank, mail and gold. It has a small read-only door,
  `StashwiseAPI`, that Last Watch uses: which character is the bank, everything it holds, when its bank was last read.
- Pick the bank character in Last Watch (Officers > Donations) or in Stashwise (Settings). It's one setting.
- The officers' export adds `guildBank = { name, class, level, gold, items: [ { id, name, n, bags, bank, mail, quality, type, sub, ilvl, req } ], bankRead, ... }`.
- The website's Guild Bank page shows it with Wowhead icons and tooltips (hover on a computer, tap for a pop-up on a phone).
- Only officers' uploads update it. Without Stashwise, nothing changes and the page says it hasn't been stocked yet.

## Guild life tab (1.15.0, Dec 17): finishing the guild tool list

One new tab, Guild life, with a section per feature down the left. Shared lists ride on one small
system (Board.lua): every add-on keeps a copy, changes go to the guild at once, and after logging in
the add-ons fill each other in. Each list says which fields it has and who may change it.

- **Help:** Need a hand, Elite quest, Getting ganked! Guildies with the add-on see it on screen with a
  sound; also said in guild chat (switchable). Key Bindings > Last Watch. *(built)*
- **Grudge List:** add your target; shared; a Grudge spotted (target, mouseover, nameplate) warns you and
  tells the guild where. Remove: whoever added it or an officer. *(built)*
- **Mentors:** volunteer checkbox; officers pick a mentor for each Recruit; both are told. *(built)*
- **Onyxia tracker:** the Alliance chain, 16 steps, from the game's quest history; your step is shared;
  guild list of everyone 50+. *(built)*
- **Raid prep check:** your potions, flasks, elixirs, protection potions, resistances and durability;
  officers check the whole raid by add-on whisper. *(built)*
- Also fixed: every chat line now uses C_ChatInfo.SendChatMessage (Forever has no plain SendChatMessage),
  which also fixes Party up's Ask, raid bid calls, the welcome whisper and the old-version nudge.

### 1.16.0 (Dec 17): the rest of the shared boards
- **Bounties:** officers post a job (reward text, optional loot points); members click I'll do it; an officer
  picks who did it under Mark done: thank-you in guild chat, points on their standing. *(built)*
- **Runs (dungeon and raid sign-ups, group builder):** anyone posts a run (dungeon list with level ranges,
  Forever raids, size, day and time, note). Tank / Healer / Damage buttons; spots fill leader first, then first
  come first served; extras are backups. Reminder 10 minutes before; the leader's Invite everyone sends the
  party invites (raid when more than five). *(built)*
- **Contests:** fishing derby (fish counted from fishing loot), scavenger hunt (items checked in bags),
  officer-scored (+1/-1). Live leaderboard; Announce winner posts it in guild chat. *(built)*
