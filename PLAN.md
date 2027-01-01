# Last Watch add-on: plan

The guild's own add-on for World of Warcraft: Forever. One add-on for everyone in Last Watch.
It's recommended, not required: nothing in the guild needs it, but it powers the website's
profiles, stats and crafting list. Downloads come from this repository's releases, and the
**Download** button on lastwatch.gg/addon/ always points at the newest one.

## Next update (saved up, not built yet)

Rule (Dec 22, 2026): don't release small changes one at a time. Add them here, and build and release them together.

- **Guild achievements** (Dave asked Dec 31, 2026: put it in the plans). Achievements the guild earns together, like the later games had and Forever
  doesn't: part of bringing back features WoW added over the years, for Last Watch. Not designed yet: go over it with Dave before building.
  - Build on what's there instead of starting a second system: Milestones.lua (running totals from everyone's stats), the runs the add-ons write
    down (Together.lua), and the website's Hall of Heroes and badges. Game, website and phone app show the same list.
  - Counts for guildies without the add-on as far as the website and the guild roster can tell.
  - **Single members earn them too**, and guild chat gets a line so everybody can say congratulations, like it used to be (Dave, Dec 31, 2026).
    Recreate WoW's own achievements wherever our numbers can prove them.
  - What there is to count with (looked up Dec 31, 2026):
    - The game's Statistics: 197 of them, read by GameStats.lua. Blizzard's armory has statistics too (`/achievements/statistics`), so level 10+ members without
      the add-on count. In there: quests, creatures, critters, fish, flights, hearths, gold, auctions, deaths by kind, food, drinks, potions, emotes,
      dungeons entered, kills of each dungeon's last boss, honorable kills, duels, skills and recipes known, times camped.
    - Blizzard: level, gear, professions, reputations, PvP rank, and every finished quest by number (the site keeps only the attunement ones today).
    - The game's own Legacy challenges, and a hidden "Explore <zone>" for each zone: GetAchievementInfo and GetAchievementCriteriaInfo. Not read
      yet. Check in game first that add-ons get the criteria.
    - Only from our add-on: miles, jumps, guild groups (Together.lua), contests, Horde kills on the map, crafting orders, gifts to the bank.
  - Don't trust: "Most Alliance factions at Exalted" (says 4 for somebody with 4 at Honored) and the "per day" averages. Use the reputations themselves.
  - Not possible: anything that needs the combat log (it's closed to add-ons), such as winning a boss without anybody dying to one thing.
  - Forever's Legacy has 65 challenges (classes, trades, PvP ranks, dungeon tiers, raids). Ours shouldn't repeat those; show them beside ours.
  - What somebody already did counts when this starts, quietly: no flood of chat lines on the first day.
  - **Settled (Dave, Dec 31, 2026):** they're part of the website's badges, one system, and they're worth points.
    The whole list stays, nothing cut, the silly ones included (falling deaths, drownings, hugs, food eaten): leveling, quests, dungeons, exploring,
    fishing and cooking, reputation, PvP, gold, gear, just for fun, and our own (miles, jumps, guild runs, crafting orders, contests, whole-guild totals).
    **They show on the website too**, desktop and phone (Dave, Dec 31, 2026), not only in game.
    **Alts aren't added together.** His rule: do what Blizzard's original achievements did. Those (patch 3.0.2, 2008) were per character; Blizzard
    only shared them across a player's characters in patch 5.0.4 (2012). So each character has its own achievements and its own score.
    **Points are just for bragging**, kept completely apart from raid loot points. All they bring is a place on the leaderboard and titles.
    **"First in the guild" ones**, like Blizzard's Realm Firsts (first to 60, first to clear a dungeon): one person only, kept for good.
    Somebody who already did it gets it, if the date can be proved.
    **Guild chat announces every one**, as Blizzard did, except what people had already done on the first day.
    **Its own window in the add-on, laid out like WoW's old achievement window, in our colors** (Dave, Dec 31, 2026: "keep the old layout in my
    colors"): categories down the left, a row for each achievement with its icon, its points in a shield, the date earned and a progress bar, and
    a summary page with the newest ones and a bar for each category. Deep blue-purple panels and gold, like the rest of the add-on.
    Earning one shows a banner on screen, as it used to. **Icons, not paintings, in the add-on** (Dave, Dec 31, 2026: "I just
    want icons"): every achievement gets its own, from the game's own icons. What the website shows beside them isn't settled.
  - **Built Dec 31, 2026** (1.30.0-test48, on his computer only; not on GitHub): Achieve.lua, AchieveList.lua, AchieveUI.lua. The list is the website repo's
    `tools/achievements/achievements.py`; its make.py writes AchieveList.lua and Media/Achievements.blp. Since then he also said: what only the
    add-on counts has no points and never shows as a zero, and the window looks like the picture he sent of WoW's own, with a box to choose a character.
  - Left to do: see it in the real game (exploring from the Legacy page, the icons, the line in guild chat), and his painted shields.

- **Guild Bank tab like the game's own bank window** (Dave asked Dec 29, 2026, with a screenshot). Instead of a list going down: small square
  item icons side by side in rows of 8, the count in the corner, the border in the item's quality color, empty slots drawn as dark boxes, a Search
  box at the top right and the gold along the bottom right. Hover shows the game's tooltip; clicking asks for the item, as now. It keeps our deep
  blue-purple and gold window. The website's Guild Bank page has the same layout (`assets/css/gbank.css` in lastwatch-site): match it.
- **Character page like the game's own character window** (same day, with a screenshot). Icon slots down the left and right with the character
  between them (a DressUpModel or PlayerModel, their portrait when they aren't near), weapons along the bottom, and a panel on the right with item
  level and attributes. Tooltips on hover. The website's character sheets have the same layout.
- **Debugger**: say which items had no icon yet (GetItemInfo not loaded) and which characters had no model.

- **The true emblem** (Dec 26, 2026, waiting on the `true-emblem` branch: merge it when building the release; pushing Media to main would release it). `Crest.tga` and `CrestRound.tga` are now the
  gold sword and blades with blue between, no outer shield, at 128x128 so they stay sharp. New pictures need a game restart. After release: set the
  "emblem" test's `changed` to that version, and redo the site guide's minimap picture (`assets/img/guide/minimap-shield.webp`).

- **New recruiting ad** (Dec 25, 2026). The guild only brings people in when a spot opens up, so the ad says that:
  `<Last Watch> is a tight group of good friends. We only bring people in when a spot opens up, and one just did. If you want to be involved, whisper me or visit lastwatch.gg`
  - Announce.lua: rename today's `AD_TEXT` to `AD_12`, add it to the list of old ads that get swapped (an ad an officer wrote stays), and make this the new `AD_TEXT`.
  - The starter lines that say "recruiting all classes" (note 1, motd 5, ad 6) go the same way: "Know a good one? When a spot opens up, send them to the waitlist at lastwatch.gg".

- **Guild messages and my own, side by side** (Dave asked Dec 25, 2026: notes, messages of the day and the ad should match his without
  overwriting what people wrote themselves). Today `S` (Announce.lua) already sends Dave's list to everyone, but it replaces the whole list
  (`a.messages = msgs`), so anything someone added on their own is lost.
  - Two lists: **From the guild** (the shared one, as now) and **Mine** (saved apart, never sent, never touched by `S` or an update).
    The Announcements tab shows both under those headings. Officers who can't change the guild's list can still write their own.
  - Copy to mine: a button on a guild message, to make your own version of it. The guild's stays as it is.
  - Each person switches a guild message off for themselves without changing it for anyone else.
  - First run: messages in the list that aren't from the latest shared revision can't be told apart, so keep a copy of the old list once.
  - Catching up at login (`Q`) only gets an answer from someone allowed to change them (`MayRunName`). Check it still works when only
    Corporals and members are on; if they pass it along, the receiver must be able to tell it's really a Captain's.
  - Tests: own messages survive a new revision, an update and a reload. Debugger: which revision, from whom, and how many are mine.
  - Add-ons can't go online, so nothing is fetched from the website.

- **Calendar reminders say whose clock it is** (Dec 30, 2026, from Dave's screenshot). A reminder said "starts at 8:00 PM, invites going out at
  7:45 PM" at 8:30 PM Eastern. It wasn't late: `TryCalendar` (Announce.lua) goes by the game's clock, which read 7:30, an hour behind Eastern.
  The words left out which clock, so it looked like the event had already started.
  - Say Eastern first: "starts at 9:00 PM Eastern (8:00 PM game time), in 30 minutes. Invites at 8:45 PM Eastern". All three lines: soon, tonight, tomorrow.
  - Don't hard-code the hour. Work out the gap between the game's clock and Eastern (from `GetServerTime()`, minding daylight saving),
    and get the day right when the gap crosses midnight.
  - Check the website and Discord turn the same calendar event into the same Eastern time.
  - Before posting, tidy known misspellings in the title ("Dunegon" went out as typed on the calendar event).
  - Debugger: the game's clock, Eastern, the gap, and the event time in both. Tests: gap of 0 and 1 hour, an event near midnight, a daylight saving change.

- **Plain rank names** (Dec 24, 2026): Guild Leader, Captain, Sergeant, Corporal, Raider, Member, Alt, Recruit. The site and Discord already use them.
  - Officer.lua `O.Suggestions`: "Ready for Vanguard" looks for the rank `sentinel`, which is gone, so nobody will ever be suggested. Look for
    `member` instead and call it Raider. Same words in OfficerSuiteUI.lua (the Recruit tooltip and that list) and Officer.lua's digest line.
  - Core.lua `OFFICER_RANKS`: add `guild leader` in place of `watch commander` (rank index 0 already counts, so nothing is broken meanwhile).
  - Old names in wiki/*.md and README.md.

- **Group ping** (asked for Dec 24, 2026: "automatically ping that so that everyone gets a ping, a notification that you have someone that
  wants a party"). Someone asks for a group in guild chat, and everyone online with the add-on gets a small box with a sound.
  - No typing and nothing to press for the person asking. They don't need the add-on: each add-on reads the guild chat line itself
    (`CHAT_MSG_GUILD`), so nothing extra is sent. Also a **Find me a group** button on Party up (role and dungeon), which says it in guild chat.
  - The box: who, their level and class, what they said. Buttons: **I'll come** (whispers them level and role, like Party up's Ask),
    **Invite**, **Not now**. Goes away by itself after a minute.
  - **It has to be really smart** (his words, Dec 24, 2026). What that means here:
    - Reads the request: which dungeon or quest (short names and typos too: dm, bfd, "deamnines", "tnak"), which roles are still needed and
      how many ("need 2 dps"), or that they're offering to help. Quest zones count as well as dungeons.
    - Knows who fits: the dungeon's level range, your level, and the roles you ticked on Party up (guessed from class if none). If you fit, the
      box says why: "They need a healer, and you're the right level." If you don't, it's a quiet line in your own chat, no sound.
    - Too low or too high for that dungeon: says so, instead of asking you to come.
    - Knows who's busy: held for anyone in a fight, dungeon, raid, battleground, full group or marked away.
    - Follows it to the end: "2 of 5, still need a tank" as people join (the asker's add-on knows their party; without it, from chat). Stops for
      everybody once it's full, they log off, or they say never mind.
    - Two people asking for the same thing at once: tells each about the other.
    - Nobody has answered after 5 minutes: one more ping, only to people who fit and are free. Then it stops.
    - Learns from a wrong guess: **Not a group request** on the box, shared with officers in the debugger so the wording rules get fixed.
  - Everyone with the add-on is told, box or quiet line as above. In a fight, a dungeon, a raid or a battleground it waits, and shows afterwards only if it's
    under 10 minutes old and they haven't found a group.
  - One ping per person per 10 minutes, however often they ask, and never for your own line. "Got a group" or "full" from them stops it.
  - On for everybody, with a switch on Party up: box and sound, box only, or off.
  - What counts as asking: port `ak_is_ask` from app/asks.php in dev-vulx/lastwatch-site, with the same wrong-guess checks. Test it
    against the requests in app/asks_first.php. Same check as the "what everyone was doing" item below: build them together.
  - Our own rotating notes and recruiting ads must never set it off ("Dungeon groups go every day at 6 PM").
  - Debugger: each ping shown, held or skipped, and why. A test button that shows the box, and a Tests checklist entry.

- **What everyone was doing when someone asked for a group** (asked for Dec 24, 2026: "What were they doing? Were they in a dungeon at that
  time? This stuff needs to be said"). The site's Group requests page shows it for requests up to Dec 24, worked out by hand. New requests
  only get who signed off and when, until this is built.
  - When a guild chat line looks like a group request, save the time and each online member's zone (`GetGuildRosterInfo`, the zone value),
    from an officer's add-on. Ask for a fresh roster first, and keep only the last couple of weeks.
  - Goes out in the saved file, officers only, never public. Site half in dev-vulx/lastwatch-site: fill `doing` and `busy` in
    `lw_asks.after` (app/asks.php), busy when the zone is a dungeon, raid or battleground.
  - Debugger line for each one saved, and a Tests checklist entry. To check in game: that Forever gives dungeon names as the zone.

- **Anyone kicked from the guild goes on the blacklist by itself** (asked for Dec 23, 2026: "It should just happen"). No box, no click.
  - Notice it live from the guild's kick message (`ERR_GUILD_REMOVE_SS`: who was kicked, who did it). Someone leaving on their own
    (`ERR_GUILD_LEAVE_S`) never counts.
  - Catch up from the guild's event log (`QueryGuildEventLog` / `GetGuildEventInfo`, type "remove") when an officer logs in, for kicks
    while no officer's add-on was on. Only kicks from after this version is installed, so old clean-ups don't land on the list.
  - Reason filled in: "Kicked from the guild by <name>, <date>". An officer can change it later. If they're already on the list, keep the
    reason that's there.
  - `B.Add` looks up the ID and alts from the roster: read them before the roster drops the person. Several officers will see the same
    kick, so all of them must end up with one entry.
  - Taken off the list by an officer stays off: the event log must not put them back for the same kick.
  - Debugger: log each kick seen, where it came from (message or event log) and what was done. Add a Tests checklist entry.
  - To check in game: that Forever sends both the message and the event log, and how a surname looks in them.
- **Every kick is saved, the Watch Commander gets a private message in game, and it's posted in the officers' Discord channel** (asked for
  Dec 23, 2026; no Discord DM, the officers' channel is for all officers to see). Officers don't have to report it.
  - Kick record, kept apart from the blacklist so taking someone off the list doesn't erase it: who, level, class, rank, who kicked them,
    when. Shared officer to officer like the blacklist, one record per kick. Shown under Officers > Activity.
  - **Kick records can't be deleted or changed by anyone** (asked for Dec 23, 2026: officers can delete a post in the Discord channel, so
    the add-on's copy is the one he checks against). No delete or edit button, and no message that removes or rewrites one: sharing only
    ever adds, and a copy missing a record gets it back from the others. If two copies of a record differ, keep the first one
    received and log it in the debugger. Old records aren't trimmed. Taking someone off the blacklist leaves the kick record alone, and the
    blacklist removal is recorded too (who took them off, when).
  - In game: the add-on of whoever did the kick (or the first officer's add-on that saw it) whispers the Watch Commander by rank, never by
    name: "Last Watch: <kicker> removed <name> from the guild." If nobody of that rank is online, their own add-on shows it as a private line and a box at
    next login, from the shared record or the guild's event log. Told once per kick, never about their own kicks.
  - In Discord: an add-on can't reach the internet, so this goes through the website. Kicks since the last upload go in the saved file
    (never public, not on the activity feed), and the site posts each one once in the private officers' channel, the same one applications
    go to: who, who kicked them, when. No pings. The Windows uploader makes that automatic, but only once the owner's own game saves
    (reload or logout). So it isn't instant, and nothing posts while the owner is offline.
  - Website half goes in dev-vulx/lastwatch-site (app/addon.php, app/lib.php). Debugger lines on both halves, and a Tests checklist entry.
- **Notes keep their old versions** (asked for Dec 23, 2026: "If someone edits a member's or officer's note, the old version is kept").
  - The guild's own notes on the roster, public and officer: compare at each roster look, keep old text, new text and when. The game
    doesn't say who changed one. An officer's add-on can note its own change (hook the set-note calls), otherwise "someone".
  - The private notes in the Last Watch window (Watch Commander and Captains only): `O.DeleteNote` wipes the text today. Keep it, with who
    deleted it and when. Old versions follow the same rule as the note: officer notes never reach a rank that can't read them.
  - The notes on Officers > Announcements too, which nothing covered yet: officer notes (`N.SetText` and `N.Remove` drop the old text) and
    the guild's rotating notes. Keep the old text, who changed or deleted it and when. Officer notes' history stays officer to officer.

- **Someone leaves the guild: say so in officer chat** (asked for Dec 23, 2026: "We're managing the guild better. We're not just mass
  recruiting"). In the game's officer chat, one line, from one add-on only (the same highest-rank-online rule OfficerNotes.lua uses):
  "<name> left the guild. Level 24 priest, with us 9 days, Recruit." Add when they were last on if it's known. A kick says who did it instead.
  - Also posted in the officers' Discord channel, the same way and with the same timing as the kicks.
  - Several leave at once: one line with all the names. Someone's alt: say whose. Left while no officer was on: the next officer's
    add-on says it, once.
  - The join, leave and rank log is kept for good (it stops at 500 entries today). Check how much that adds to the saved file.

- **The paper trail** (agreed Dec 23, 2026: "write them all in"). One permanent record that every part below writes to, shared officer to
  officer. Same rules as the kick records: it only ever adds, nobody can edit or delete, a missing entry comes back from another officer.
  - **One history per member, built first.** Click someone (they can have left): joined, who invited them, promotions, demotions, note
    changes, loot points, donations, left or kicked, blacklist. In order, with dates. A new name keeps the old history (character ID),
    and alts link to their main. A list of past members too, so someone who comes back is one click away.
  - **Who invited who**, from the guild's event log (type "invite", then "join"). Also a list by inviter: who they brought in, who stayed.
  - **Rank changes say who did it**, from the event log or the game's promote and demote messages.
  - **Loot points:** every change by hand, award, taken-back award and decay, with who, why, before and after. `R.Adjust` already saves
    who and why, but only in that officer's copy: share it, and check what else changes points without a line.
  - **Guild bank:** withdrawals, repairs and tab purchases from the Money Log are kept for good, and each change of who gets credit
    keeps the credit before it, who changed it and when (`M.Fix` overwrites today).
  - **Message of the day:** the old text is kept whenever it changes. The game doesn't say who changed it, unless the add-on did.
  - Existing log entries are carried over, marked as from before (no "who").
  - Note text that only some ranks can read keeps that limit inside the history.
  - Officers' Discord channel: kicks and leaves only (his pick, Dec 23, 2026). Everything else, rank changes included, stays in the add-on.
  - Never in the public website data. The event log is short, so read it often while an officer is on. Watch the size of the saved file.
  - Build and test in stages: 1) the record, member history, joins, leaves, kicks, blacklist and ranks; 2) notes and message of the
    day; 3) loot points and bank. One release to members at the end. Checklist entries and debugger lines for each.

- **Who plays together** (asked for Dec 23, 2026: "if we've got five people in Sunken Temple, they're probably in our guild. Can we keep
  up with who plays together?"). Not started. Two sources, kept apart:
  - **Sure:** a member with the add-on is in a group with guildies. Their add-on knows the exact group (`GROUP_ROSTER_UPDATE`,
    `GetInstanceInfo`), so it records who, where and how long. One person with the add-on covers everyone in that group. Two
    add-ons in the same group must end up as one entry.
  - **Likely:** the guild roster gives each online member's zone (`GetGuildRosterInfo`, field 7, not read today). Two or more guildies in
    the same dungeon at the same time, seen on at least two looks a few minutes apart, counts as probably together. Dungeons and raids
    only: sharing an open zone or a city means nothing. More than five in a five-person dungeon is more than one group. Needs one
    officer's add-on online. A sure record replaces a likely one for the same people and time.
  - Shows: recent dungeon groups, who each person plays with most (alts count as their main), and members who haven't grouped with
    anyone in the guild yet. That last list is for officers only. Always say "probably" on likely ones.
  - Website: could go in the Monday officer report later (groups that ran, people who haven't found a group).
  - To check in game: that Forever's roster gives the zone, what it says inside a dungeon, and how often it refreshes. Debugger line for
    each group seen and which source it came from. Tests checklist entry.
  - Added Dec 24, 2026, from the look at other guild add-ons (ForeverGuild+ has both): each member's recent runs, and who is saved to
    which raid until it resets (`GetSavedInstanceInfo`; check that Forever answers it).

- **Save the combat log by itself** (asked for Dec 24, 2026: "put that in Last Watch to make that happen"). The game only writes
  `Logs/WoWCombatLog*.txt` after `/combatlog`, and it has to be turned on again after logging in.
  - A switch, "Save my combat log", off until someone turns it on, then remembered for all their characters. While it's on, the add-on
    calls `LoggingCombat(true)` after login and again after each loading screen if `C_ChatInfo.IsLoggingCombat()` says it stopped. One line in
    their own chat says it's on. Turning the switch off stops it.
  - The file can get big. Offer "Dungeons and raids only" or "Always".
  - The add-on only turns the file on. It can't read it: WoW Forever doesn't let add-ons see combat log events.
  - Debugger: log each time it's turned on, and whether the game says it took. Add a Tests checklist entry.
  - To check in game: that Forever lets an add-on call `LoggingCombat` (it's in the game's own code for `/combatlog`), and that it doesn't
    pop up the "blocked from an action" window.
- **Ideas from other guild add-ons** (compared Dec 24, 2026 with ForeverGuild+, GuildFlow, Guild Manager, Guild Paragon,
  ForeverGuildManager and Guild Roster Manager). Not started, in this order. Each needs a debugger line and a Tests checklist entry.
  - **Who can make this, on item tooltips:** mouse over an item in bags, the auction house or a chat link and see which guildies can
    make it, online first. From the recipe lists we already share. Must work with BetterBags and stay light.
  - **Main names in chat:** when an alt talks in guild chat, show whose alt it is. Only known for people who have the add-on.
  - **Guildies on the world map:** name, level and class on mouse-over. A switch to stop sharing your place (PvP server). Nothing sent
    from dungeons, raids or battlegrounds.
  - **A map pin on calls for help:** Help and Getting ganked send the spot too, and put a pin on the map of whoever sees the call.
  - Left out: a shared herb and ore map (his pick, Dec 24, 2026: other add-ons already do that).

DON'T BUILD YET (Dec 23, 2026): he said stop and talk first. Wait for him to say go.

## 1.28.0 (Dec 24, 2026)

- **Items from the real guild bank** (GuildTabs.lua). Released on its own, with his go: the bank character is deleted and everything moved.
  Walks every tab when the bank opens (`QueryGuildBankTab`), saves a count only if every tab was read, and puts each tab's item log in
  the ledger (`via = "bank"`). Log entries have no ID, so they're matched like the Money Log. What the old bank character put in is
  skipped: it was only moved. Shelves carry `src = "bank"`; that always beats an older add-on's bank character.
- Export: `guildBank.src = "bank"`, `bankRead` = when it was counted. The site keeps the newest count and matches log entries again,
  since two officers' copies have different IDs.
- To test in game: the three 1.28.0 entries on the Tests checklist. Not known yet: whether Forever gives add-ons the item functions
  (Debug report and Checkup say), and how surnames look in the item log.

## 1.27.0 (Dec 23, 2026)

- Ad boxes only come up while the guild has fewer than 80 people (`adGoal`, shared). Announce.lua `A.People`, `A.NeedPeople`: one
  player's characters are one person, the bank character is nobody. Alts of someone without the add-on can't be told apart. Advertise
  now still works at any number. If the roster isn't loaded, no box.
- The ad box switch is each officer's own now (`PERSONAL`): not sent, and ignored from older versions.
- Everything starts off on a new install. Saved notes, messages and switches are never changed by an update (`KeepSaved`).
- To test in game: "Ad box only when we need people" and "Your settings survive the update" on the Tests checklist.

## 1.26.0 (Dec 23, 2026)

- **Officer notes** (OfficerNotes.lua, Officers > Announcements).
  Reminders posted in officer chat. Kept out of the shared `messages` list on purpose: that goes to every member, and older versions post
  kinds they don't know in guild chat. Own message `o`, officer to officer by whisper. Highest rank online with 1.26.0 posts. To check in
  game: that the game lets the add-on post in officer chat without a click.

## 1.25.0 (Dec 23, 2026)

- **A more useful blacklist.** A regular member's add-on asks officers
  online about anyone they invite (`c`, answer `v`; only that name, no reason, 12 a member per 10 minutes). Alts and changed names, from what was
  seen while they were in the guild. "Open guild window" on the box. "Blacklist" button on the member card. Warnings before the
  invite: whisper (sender only), target, mouseover, group, and typing /ginvite (members ask with `c` and a `?`). To check in game: what
  UnitName, the tooltip and the whisper's sender give for a surname.
- To test in game: the 1.25.0 blacklist entries on the Tests checklist.

## 1.24.0 (Dec 23, 2026)

- **Officers' blacklist** (Blacklist.lua, Officers > Blacklist). Any officer adds, changes or takes off; a reason is required. Shared officer
  to officer by whisper (message `k`), never to members, never in the website export. A box when someone on it is in the guild, a chat line
  if you invite one, a line on the member card. No automatic removal. Names never go in this repository: it's public.
- To test in game: the three blacklist entries on the Tests checklist.

## 1.23.1 (Dec 23, 2026)

- **Guild emblem** (Media/Crest.tga, Media/CrestRound.tga, Core.lua `ns.SetCrest`) on the minimap button, window headers and
  AddOns list. Made from the website's crest.png. New files need a full game restart; the stock shield stands in until then.

## 1.23.0 (Dec 23, 2026)

- **Race and gender for every guildie** (Inspect.lua `ns.Looks`), for the website's stand-in pictures. From the roster's
  player ID (`GetPlayerInfoByGUID`) and from anyone standing nearby. Kept in `db.looks`, apart from members' own sheets.
  Exported on the roster (`race`, `gender`). The site keeps the last known value if a later upload has a blank.
- To test in game: "Stand-in pictures for everyone" on the Tests checklist. The Debug report shows what the game answers.

## 1.22.0 (Dec 22, 2026)

- **Only works in Last Watch** (Core.lua `ns.InGuild`, `ns.GuildCount`) and **only listens to guildies** (Comm.lua `Trusted`).
- **Called Last Watch Guild**, because another public add-on is called Last Watch. The folder stays LastWatch-Guild.
- **Posting order by guild rank** (Announce.lua `Priority`, `OrderList`): nothing to set up, no names anywhere. Same rank:
  alphabetical. Versions before 1.22.0 still have a saved list, so a top-two-rank add-on sends everyone an empty one
  (`ClearOldOrder`); they then go by rank too, and old and new pick the same poster.
- **One officer rule** (Core.lua `ns.IsOfficerRank`): Watch Commander, Captain, Sergeant, Corporal, by rank. Everything that
  checks an officer uses it. Officer notes, join dates and donation amounts stay Captains and up.
- **Guild bank gold** (MoneyLog.lua): balance and Money Log from the real guild bank. Entries have no ID in the game, so
  they're matched by name, kind, amount and time. Officers fix who gets the credit and where it came from. Shared with
  messages `g` and `y`, exported as `guildMoney = { gold, read, tabs, log: [ { id, date, kind, type, who, by, money, from } ] }`.
  The fund is the balance; the bank character's gold no longer counts. Buying the first tab ends the fund.
- **Automatic whispers close their window** (AutoWhisper.lua): the game's pop-out windows and WIM's.
- **Activity:** a leave drops off once the person rejoins.
- To test in game: the 1.22.0 entries on the Tests checklist.

## Ground rules

- Add-ons can't go online. Everything reaches the website through an officer's export.
- Shares only with Last Watch members. Never reads chat or whispers (the game's own loot notices aren't chat).
- Light on performance. Nothing that slows the game down.
- Forever restricts some add-on features inside dungeons and raids. Test everything there.

## Test checklist (1.5.10, Dec 11)

- Every feature is on a checklist in the add-on (Tests button, or `/lw tests`), grouped the way the window is.
- It keeps itself up to date: when the add-on's activity log shows a feature doing its job, the feature is marked
  Seen working; when it errors, it's marked Error. you can click Works or Broken (Broken saves the last few log lines).
- Each feature lists the version that last changed it. A result from an older version goes back to Retest.
- Results are saved in LastWatch-Guild.lua and added to the Debug report, so we can go through it together.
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
  - **Game statistics (1.18.0, Dec 20):** everything on the game's own Statistics page, read by name
    (no fixed list of statistic numbers), lifetime: gold acquired and from where, most gold ever owned, gold
    spent, quests, kills, deaths, professions and more, plus gold carried. Gold goes in the Stats boxes on the
    website; the full list sits folded under them (All game statistics). Idea from Forever IRS (wowplayer95).
- **New version notice (1.21.0, Dec 22):** guildies' add-ons compare versions; anyone behind gets one line in
  their own chat per login. Versions before 1.21.0 get a whisper from the posting officer's add-on (max every 3 days).
- **Character sheet numbers (1.20.0, Dec 21):** Strength, Agility, Stamina, Intellect, Spirit, armor, health,
  mana, regen, melee, ranged, spell, defense and resistances, read from the game for your own character (inspecting
  can't see them). Least-buffed reading kept until gear, level or talents change; skipped in druid forms and combat.
  Exported as `sheet: [ { group, label, value, key, n } ]` plus `sheetAt`, shown on the website's character sheet.
- **Character sheets on the website (Dec 10):** click a name on the Roster page for a sheet laid out like the
  in-game character panel: gear in its slots (names, quality colors and item levels from the add-on; icons and
  tooltips from Wowhead's WoW Forever database), professions with skill bars, main and alts. Stats join the sheet
  once they're tracked.
- **Inspecting members without the add-on (Dec 10):** when one is close enough to inspect (group, target, mouse-over,
  or nearby name plate), the add-on quietly inspects them and saves their gear with the date and who saw it.
  Out of combat only, never while you're inspecting someone yourself, at most once every 6 hours per person.
  Their own add-on always takes over once they install it. Professions can't be seen by inspecting.
- **Stat sync:** members' stats quietly sync to any officer online at the same time, so nobody uploads anything.
- **Officer relay (1.7.0, Dec 13):** officers' add-ons trade everything each has collected, so the uploader has the whole guild. Officer = Corporal and up, by rank only, never by name; new officers join automatically. Members only ever send their own data.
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
- **Smart timing (Dec 10):** the add-on watches who's online and decides how often each message goes out.
  - Keeps a memory of each member: when they came online, how long they've been on, and how many times each
    message was posted while they were online ("seen" means they were online for it; the game can't tell if
    someone actually read it).
  - Before posting, it checks who's online right now. If nearly everyone online has already seen that message
    several times, it holds back, down to once every 24 hours at most. If several people online haven't seen it,
    it posts it sooner.
  - Someone who just logged in gets a few minutes to settle in before a message goes out for them.
  - Officers' add-ons share the memory, so it doesn't reset when a different officer is the one posting.
  - Officers can set the limits (how many times is "seen enough", the shortest and longest wait) in the officer window.
  - **Hard timer, no matter what (Dec 10):** a fixed minimum wait between messages that nothing can override,
    not the smart timing, not a room full of people who haven't seen it. Rotating notes: at least 1 hour apart.
    Announcements (rotating notes, calendar reminders, donation thank-yous) never go out within 5 minutes of anything
    else the add-on posted; if one is due, it waits. Officers can change both timers in the officer window.
  - **Welcomes and shout-outs are on time, not queued:** they answer someone being there, so they never wait behind
    the timer. Instead they're bundled: after the first new arrival (or level 60, anniversary, epic) the add-on waits
    a minute or two to collect anyone else, then sends one line for all of them. Nobody is welcomed late or twice.
- **Officer window:** add, edit, reorder and switch off messages in game. Officers' add-ons share the list with each other.
- **Only one poster:** when several officers are online, their add-ons agree on one of them to post,
  so nothing appears twice. Who posts goes by guild rank, highest first. Ties go alphabetically by name, so every
  add-on picks the same person.
- **Automatic hand-off:** the highest rank online takes over. If someone higher logs in, they take over right away.
  If the poster logs off, the next person picks it up with no gap and no repeats. Nothing to set up anywhere.
- **Needs someone online:** posting only happens while an officer with the add-on is logged in.
- **Private pop-ups (option):** reminders can show privately to members who have the add-on instead of in guild chat.

## Officer suite (all in: recommended options unless noted in the decisions below)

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
  - The welcome comes from whoever is posting announcements (highest guild rank online).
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
- **Epic loot (Dec 10):** the add-on keeps track of who wins epics, and is smart about cheering.
  - Each member's add-on counts the epics they already own (worn and in bags) the first time it runs, so someone
    who is already "epicked out" never gets a "first epic!" cheer.
  - Only gear counts: weapons, armor, rings, trinkets and the like. Mounts, recipes, quest items and bags don't.
  - Their **first and second** epic get a congratulations in guild chat ("grats on your first epic, Pip!").
    After that it stays quiet. Officers can change how many get cheered.
  - Counted from the game's own loot notices ("You receive loot: ..."), never from anyone's chat. In raids the
    officer's add-on also sees who looted what, so members without the add-on are counted there too.
  - **Fully epicked out (Dec 10):** one big celebration the moment someone's last slot turns epic
    ("Pip is officially epicked out! every slot purple"). Counts every armor, jewelry and weapon slot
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
2. **1.1 Stats:** kills, deaths, miles traveled and the rest of the stats list. *(built, being tested)*
   - Every stat has its own source and a backup when the game blocks one (combat log, map position); the
     debugger records which sources work.
   - **Compare by hours with the add-on (Dec 10):** the add-on counts hours played with it installed and saves
     snapshots (every hour for the first day, then every 5, then every 25). The Compare window (Members tab) shows
     you and another member side by side after the same number of hours, with a slider, or both right now.
     Only counts since install, so it's fair; the game only gives lifetime totals for honorable kills, quests,
     time played and level.
3. **1.2 Guild announcements:** message of the day rotation, calendar reminders, welcomes and shout-outs, the posting order. *(built, waiting for an in-game test)*
   - Officers tab in the window: messages (add, edit, switch on/off, reorder, note or message of the day), switches,
     and timers. Shared with officers' add-ons by revision.
   - Poster: highest guild rank among officers online with the add-on; listens 90 seconds after login before
     posting; hand-off within about 2 minutes when the poster leaves. Every post is announced to the other
     officers' add-ons so cheers, reminders and seen counts are never repeated.
   - Epic cheers use each member's own add-on data (epics owned at install, epics won since, fully epicked out).
   - Guild anniversaries count from the day the add-on first saw someone on the roster (the game doesn't give join dates).
4. **1.3 Raids:** attendance, bosses, loot and EP/GP standings, following the Loot Rules page. *(built, being tested)*
   - Starts on its own when an officer who leads or assists the raid zones in; Start raid / End raid on the Raid tab.
   - On-time check at 5:50 PM (the raid leader's clock), late without notice marked automatically, no-shows and standby by drop-down, swapped out keeps everything.
   - Boss EP by instance (Barrow Deeps 75, Hyjal 45, Onyxia 200), stayed-to-end 50, progression 100 per full hour on never-killed bosses when called, tanks and healers +20%.
   - Bidding: item box (shift-click or the loot window list), first-call row guessed from the item's stats, 20-second bids read from raid chat (exact words only, only while open), bid pop-up with buttons for add-on users, manual bid entry, winner by first call and tie-breakers, award with editable GP.
   - Weekly 10% decay on Tuesdays (GP floor 100). Standings shared with officers (newest revision wins, never over a raid in progress) and a summary to everyone, so raiders see their own points.
   - Adjustments with reasons, change log, past raids; standings and raids in the website export.
   - If the game hides raid chat in combat, the Raid tab says so and bids can be added by hand.
5. **1.4 Officer suite:** *(built, being tested)* in the Officers tab, with sections Roster, Ranks & trials, Donations, Activity and Announcements.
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

6. **1.6 Crafting orders (Dec 13):** like Dragonflight's crafting orders, inside Last Watch. *(built, waiting for an in-game test)*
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

- **1.8.0 (Dec 14):** crafting requests ("wanted"): post a need in your own words, optional profession; crafters with it are told and answer with I can make it (pick a recipe or Something else), then it's a normal order; Let go turns it back into a request. Also: question boxes (MOTD, recruiting ad, invite, donation, officers' summary) queue so only one shows at a time (MOTD and the recruiting ad used to open on top of each other).

## Guild bank page (1.10.0, Dec 15)

- The guild bank has no tab for items yet, so one character holds the guild's items. Gold is in the real guild bank (1.22.0).
- Stashwise (0.4+) already tracks every character's bags, bank, mail and gold. It has a small read-only door,
  `StashwiseAPI`, that Last Watch uses: which character is the bank, everything it holds, when its bank was last read.
- Pick the bank character in Last Watch (Officers > Donations) or in Stashwise (Settings). It's one setting.
- The officers' export adds `guildBank = { name, class, level, items: [ { id, name, n, bags, bank, mail, quality, type, sub, ilvl, req } ], bankRead, ... }`.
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
