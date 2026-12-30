# Last Watch add-on: plan

The guild's own add-on for World of Warcraft: Forever. One add-on for everyone in Last Watch.
It's recommended, not required: nothing in the guild needs it, but it powers the website's
profiles, stats and crafting list. Downloads come from this repository's releases, and the
**Download** button on lastwatch.gg/addon/ always points at the newest one.

## Started and not finished: the whole list (checked against the code, Dec 25, 2026)

Dave asked for everything we ever started and didn't finish, across every plan and chat. Tick things off here, and nowhere else.

**Finished, waiting to go out**
- [ ] 1.29.0 (build-129), then 1.30.0 (build-130). Dave says when.
- [ ] (inside the branches below) Tendwell and Stashwise: their own section in Keybindings; Stashwise leaves hearthstones and simple tools off tooltips.

**Last Watch add-on**
- [x] Safety pass (chat B, test3): Captains and the Raid Leader look after loot points and announcements (Trust.lua, picked on the Raid tab), Eastern time for raid night, limits on what one person can send. After updating: Dave picks the Raid Leader once.
- [x] 1.30.0, the pieces below (test7). What was left out, and why, is noted next to each one.
- [ ] The guide on the website for everything new in 1.30.0: written and hidden. On release day set NEXT_IS_OUT to True in the site's tools/guide/build.py and rebuild.
- [x] (test6: people were matched by first name, now by ID; wrong sheets are thrown out) Some guildies' saved gear showed a level far above their real one (found Dec 23). Find out why and fix it.
- [ ] The officer pages are still on the public GitHub wiki, though the guide on the website replaced them. The website guide covers everything in them (checked Dec 25). Waiting on Dave's OK to take them down.

**Tendwell**
- [ ] Built, not released (branch damage-coach, 2.12.0): the damage coach for warrior, rogue, hunter, mage, shaman, priest, paladin and Cat Form. Needs trying in the game.

**Handiwork**
- [ ] Built, not released (branch connect, 0.7.0): joins Test all, its own Keybindings section, and says when the guild bank has an item. Camp buffs are in Last Watch now. Still to do: tracking shared with Tendwell.

**All the smaller add-ons**
- [ ] Built, not released: errors page wording in all five (See You Soon: branch errors-page), and Chat Scribe's debug report (branch debugger, 1.5.0).
- [ ] Worthwhile, Layover and Always Logging have no GitHub copy, so no updates and no backup.
- [ ] Worthwhile and Stashwise: share what sold and for how much. Stashwise's half is built (branch sales-door, 0.6.2: StashwiseAPI.Sales and OnSold). Worthwhile's half needs its files.

**Website and Discord**
- [ ] Facebook group link on the Community page.
- [ ] Discord: raid, PvP and dungeon voice for guests, and the groups card. Both wait on the bot being let into those channels.
- [x] Picture descriptions written for every red page that shares a background and for the member pages. The new race's stand-ins and the "officially live" post already have theirs. Next: Dave makes the pictures.
- [ ] 38 drawn pictures in the guide to swap for real screenshots (the site's tools/guide/drawn.txt).

## Next update (saved up, not built yet)

Rule (Dec 22, 2026): don't release small changes one at a time. Add them here, and build and release them together.

- [x] **Alts from the officer notes** (Dave, Dec 27, 2026; 1.30.0-test25, Core.lua `ReadNoteAlts`). Officer notes, then guild notes, say whose alt someone is; the website reads them the same way (app/alts.php). Showing and counting only: loot points and orders still need the main's own add-on (`ClaimedMain`), because not everybody can read officer notes.
- [x] **Class and level at the cursor** (Dave, Dec 27, 2026; 1.30.0-test27, CursorInfo.lua). Just words over the sword (test27: above, and no guild; test29: the blue box behind it was our own Skin.lua, gone), players, mobs and NPCs; elite and rare, difficulty colors, an off switch and hide in fights. To check in game: whether the game hides an enemy's level in a fight (Debug report, "Class and level at the cursor").
- [x] **Where to go tonight** (Dave, Dec 30, 2026; 1.30.0-test36, Tonight.lua and DungeonLoot.lua). Every dungeon with an upgrade in it for you, against who's on and needs it too: a box (Invite them, Ask in guild chat, Show me), a page under Guild life and a switch. It works with the add-on alone: what drops where ships with it (`php tools/loot.php` makes that file from the website's list) and everybody's gear is already shared, so guildies on an older version count too. No app, no website. Tests: the "tonight" part of tools/sim/test.py. To check in game: the first box, and Invite with more than one person on.
- [ ] **Darkmoon Faire and reputations: who needs what** (Dave, Dec 26, 2026). The add-on half is built (1.30.0-test24, Needs.lua): lists, tooltips, pick-up and vendor
  lines, mail filled in, and it goes along with the website upload (`needs`). Still to do:
  - The website pages, desktop, phone and red Hardcore: what everyone needs for the Faire, and the same for reputations. Nothing typed in by hand.
  - Stashwise and Worthwhile ask `LastWatchAPI.Keep(itemID)` before selling everything, and leave out what it says to keep.
  - Reputations added so far: Gelkis, Magram, Timbermaw, Barkskin Burrow, Argent Dawn, Thorium Brotherhood, Ravenholdt, High Order and our cities' runecloth. More go in REPS.
  - The 2028 Faire dates, once the game shows them (DATES).

- Left out on purpose: saving the combat log (Dec 24, 2026: it doesn't belong in Last Watch).
- Left out on purpose: anything that needs the Last Watch Windows app (Dave, Dec 30, 2026). He won't ask members to install an exe, so everything has to work with the add-on alone.
- Left out on purpose: a shared herb and ore map (Dec 24, 2026: other add-ons already do that).

## Ready for a thousand people (Dave, Dec 27, 2026; 1.30.0-test30)

He's growing the guild over two years and wants a big recruiting push at the next expansion, so this is the first release he really pushes. Treat it like a major release.

- **Only what changed is sent** (Sync.lua, message `i`): a character is parts with a stamp each. A change went from about 26 KB to under 2 KB. Whoever misses a part asks for that part; three or more asking get one answer to the guild. The gap between sends grows with how many are on.
- **Officers compare sums first** (message `j`), 64 piles, and only send what differs. The permanent record compares days, not months.
- **Catching up after login** (CatchUp.lua, message `s`): one short sum instead of reading out every order, request and board entry.
- **Sending** (Comm.lua): three lines (now, normal, background). Learns how fast the game lets it talk. A piece the game turns away waits instead of being lost.
- **Saved file:** one recipe book for everybody instead of a copy each; sheets of people gone 60 days are put away; members don't keep everybody's statistics page. The permanent record is NOT trimmed: the website doesn't store it, so it would be gone for good.
- **Website copy has a size** (Export.lua `Choose`, about 3.5 MB): new sheets first, the rest take turns. The site merges one person at a time, so nobody drops off.
- **Sending errors to the author** (ErrorSharing.lua, the same file in every add-on, prefix `DVErrors`; ErrorShare.lua only shows them): opt-in, off by default, nothing pops up about it. Goes only to Teren Featherbrow, one at a time, each error once with a count. A copy with `## X-Share-Errors: on` in its .toc starts switched on: only for the copies made by hand for Dave and Laura, NEVER in a release.
- Debug.lua looked for uncaught errors in the old folder name (`LastWatch`), so it missed them since 1.13.0. Fixed.
- **Look:** gold only for titles, the page you're on and the main button; thin pale edges; Guild life in five groups; gear beside the member; one-line bottom bar.
- **tools/sim:** a pretend game. `test.py` (checks, also against an old version), `scale.py MEMBERS ONLINE MINUTES`, `look.py DIR` (pictures of every page). Run them before a release.
- [ ] Before the guild is much past 300 with the add-on: lastwatch.gg refuses files over 8 MB (`api/upload/index.php`, `app/pages/upload.php`). Raise it, and check PHP's `post_max_size` on the server.
- [ ] A roster of 1,000 is the game's own limit as far as we know. `adGoal` is 0 since Dec 28, 2026 (Dave: we do not stop at 80); a saved 80 is lifted once (`noGoal130`).
- [ ] To check in game: the real speed limit (Debug report, "talking to other add-ons").

## 1.30.0 and after: the big one (Dave, Dec 25, 2026; branch build-130, starts from build-129)

"Add everything they have" (another guild's Forever add-on), only ever upgrade ours, keep our look and feel, and make it all intuitive and linked: everything
talks to everything. Written by us from scratch: their code is GPL, so ideas only, never their code or data files. 1.29.0 stays on its own branch and can go out by itself.

**How it stays one add-on:** one list of places, one search, one map with one signpost, one quick menu, one window. A new feature joins those (Places kinds,
`ns.Find.Add`, quick menu items, a Guild life section) instead of bringing a window of its own. Everything has an off switch, and what somebody doesn't need stays hidden.

**We already have it:** find a crafter and who can make it on tooltips, crafting orders (they don't), guild bank with ledger, member gear and character sheets, compare,
guildies on the map, raid sign-ups, attendance and points, raid prep, ranks helper, online roster, activity log, update notice, a debugger, milestones, help calls, Grudge List,
Horde kills, contests, bounties, mentors, group pings, website link (none of these last ones are in theirs).

**Built in 1.30.0:**
1. Places on the map (Places.lua, PlacesData.lua): trainers, flights, inns, mailboxes, banks, auction houses, stables, repairs, forges, dungeons, rares. Nearest, take me there, and it learns new ones for the whole guild.
2. Find anything (Find.lua): guildies, recipes, guild bank, places, Grudge List, runs and every page, in one box.
3. Faction reputation (Standing.lua): on My character, on each member's page, in Find anything, and in Milestones (every faction, and who's furthest along).

4. Flight times (Flights.lua): timed by whoever flies, shared, countdown in the air. Boats and zeppelins are left out: the game doesn't tell add-ons when they leave.
5. Notes left in the world (LeftNotes.lua): on the map, read when you walk by, ten each.
6. Info bar (InfoBar.lua): off at first, eight parts to pick from.
7. Runs say who brings which buff, what's missing, and the raid groups (Runs.lua).
8. Settings page with every switch, small helpers, and the tour (Helpers.lua).
9. (test10, asked for Dec 25, 2026) At login, a list in your own chat of everyone who left or was kicked since you were last on (Records.lua `SayLeft`). Each officer's own switch, on for the Guild Leader. To check in game: Tests, "Who left while you were away".
10. (test11, Dec 25, 2026) The guild rank Alt counts as an alt in the number of people, and so in when the ad boxes come up (Announce.lua `A.People`).
11. (test14, asked for Dec 25, 2026) Someone's level and class, in words and in the class color, in front of what they say in chat (ChatNames.lua `AddLevel`). Off at first, switch under Guild life > Settings. Strangers only once you've met them: no /who is ever sent by itself.
12. (test16, asked for Dec 25, 2026) The info bar in three groups: guild on the left, where you are in the middle, your own things on the right. Each part keeps a space of its own, so nothing slides when the words change (InfoBar.lua `ROOM`, `LayOut`).
13. (test18, asked for Dec 25, 2026) Map icons with nothing behind them: our own anvil, folded map, dragon and note (tools/map_icons.py). Guildies on the map went from 30 to 20, and the corner buttons sit above the coordinates.
14. (test19, asked for Dec 25, 2026) The guild emblem in the left corner of the info bar; click it for the Last Watch window (InfoBar.lua `CREST`).
15. (test20, asked for Dec 26, 2026) Never repair with guild bank gold: a switch for your own repairs, since the game has none for the Guild Leader's rank (BankRepair.lua). On for the Guild Leader, off for everyone else.
16. (test21, asked for Dec 26, 2026) Quests wait for the group: in a group, escorts are never taken by themselves, and neither is the next quest in a chain while somebody near you still has the last one (Helpers.lua `Wait`). Escorts go by the game's own "ask the party" mark on classic quests, and by the words in the quest for new ones. To check in game: that `IsUnitOnQuest` answers for the party.
20. (test35, asked for Dec 28, 2026) The guild calendar's sign-ups go to the website and the Discord card with the upload (Calendar.lua `LookAtGuests`; site: app/calendar.php `gc_guests`, app/features.php `lw_game_signups`). The add-on opens each event of the next two weeks out of sight to read who's going. To check in game: that Forever lets add-ons read it (Debug report, "sign-ups"). Times on the calendar are Eastern as typed; the site no longer converts them.
19. (test33, asked for Dec 28, 2026) The button by the minimap is just the shield, twice the size, with no ring around it (UI.lua `MakeMinimapButton`). Trimmed a little in test34 (42 to 35).
18. (test32, asked for Dec 28, 2026) Busy hours one day at a time, and the best evening by name (BusyHours.lua `Day`, `BestEvening`). It uses the counts by hour of the week everybody already has, so past weeks show right away. Message `t`: `#` is the whole week; `!` still goes out for older versions.
17. (test23, asked for Dec 26, 2026) The guild repair button is gone from the BetterBags vendor window. The true emblem (no outer shield) is in as well.

**Next, in this order (each one linked to the ones before):**
4. *(done, test7: levels, door, drops the guild has seen, who's the right level; no quest list, since we have no reliable list for WoW Forever)* Dungeon guide: pick a dungeon and see its quests, who gives them, the door, who's near your level and a run, on one page.
5. *(done, test7: costs and what's next, on My character; weapon skills left)* Training: what your trainer has for you now, what it costs, what comes next, weapon skills. Links to Nearest trainer.
6. *(done, test7)* Gear advisor: better gear for your level, where it comes from, how long it stays best, which guildie can make it (Order it) or if it's in the guild bank (Ask).
7. *(left out for now: Questie and the game's own map do this, and it would add a very big list to the add-on)* Quests to pick up on the map. Stands down when Questie is on.
8. *(done, test4)* Flight times, boats and zeppelins; a countdown while you fly. Learned and shared by the guild.
9. *(done, test4)* Guild notes left in the world; library books.
10. *(done, test7)* Camp helper: what each person in the group can add to the campfire.
11. *(belongs in Handiwork: it's a profession tool)* Crafting plan: cheapest way to level a profession, a shopping list, what sells. Prices from Auctionator. Links to Orders.
12. *(done, test4)* Info bar across the top (off at first): online guildies, next run, durability, bags, gold, XP.
13. *(done, test4)* Raid planner extras: groups, who can bring which buff, availability.
14. *(left for Dave to decide: mail costs gold and reaches people who didn't ask; the games would add a lot for little)* Guild mail for officers. Games between guildies: chess, five in a row, paper soccer, play-money poker.
15. *(done, test4)* A welcome tour, one page of switches, small helpers (auto accept, quest hand-in, fast loot, chat links, class colors), each off at first and standing down for Leatrix.

**Belongs in his other add-ons, so it goes there and Last Watch talks to them:** full-bags helper, sell grey, restock, repair, mail to alts: Stashwise. Buff reminder,
nameplates, resource bars, aggro colors, glow: Tendwell. Ore and herb places, tracking, leveling plan details: Handiwork. Prices, disenchant value: Worthwhile. Minimap button drawer: See You Soon.

**Left out unless he asks:** the giant stitched map (430 MB), Zygor skins, the chat window makeover, their homemade guild points (Dave said no, Dec 25: they'd compete with our milestones and loot points).

## 1.29.0 (built Dec 24, 2026, on the build-129 branch; he said release, then asked for the quick menu, so more test copies first)

He said go on Dec 24, 2026. Test copies are versioned 1.29.0-test1 and so on, so nobody's add-on tells members an update is out.

- **Quick menu** (QuickMenu.lua): right-click the shield. **I'm okay now** ends a call for help (message `h`).
- **The paper trail, stage three** (test7): loot point changes (`points`: by hand, raid, items; `decay`), gold out of the guild bank (`gold`, from the
  Money Log) and changes of credit (`credit`), all in Records.lua. Points and credit are the same entry only by id; gold is matched by who, what, amount and time.
- **The guild calendar on the website and Discord** (Calendar.lua, test7; site: app/calendar.php). Officers' files carry the guild events of the next
  four weeks, and lastwatch.gg adds, moves and cancels its own to match. Sign-ups, reminders and the Discord events card follow. To check in game:
  that Forever fills the calendar for add-ons, that an event's id stays when it's changed, and the clock (the debug report says how far from UTC).
- Party up lists you under the roles you checked.
- **Blacklisted people marked in chat** (test9, asked for Dec 24, 2026): ChatNames.lua `Mark`, officers only, in every chat.
- **Moving things in the guild bank isn't taking and giving** (test8, asked for Dec 24, 2026). The ledger keeps the game's lines; `L.Net` (Ledger.lua) cancels what one
  person took out and put back within three hours. When a big reshuffle pushed lines off the game's log (25 a tab), `T.Moved` (GuildTabs.lua) holds the new
  lines against the last count and marks the rest (`back`). The site does the same (`lw_ledger_net` in app/addon.php). Gold isn't touched.
- **Security and speed pass** (test3): a cap per person on the quick messages (Comm.lua `LIMIT`); an alt's main only counts when the
  main's own add-on lists that alt (`alts` in the record, `ns.MainOf`); line breaks taken out of what's sent; the website copy is built
  a sliver a frame (Export.lua `Background`); the who-can-make list is kept up to date a person at a time. A zone can have two map
  numbers, so the map goes by where a spot falls, not by the number.
- **Guildies on the world map** (GuildMap.lua). Messages `q` (I have the map open) and `l` (my spot, `0` = take me off). Nobody sends unless someone looked in the last
  45 seconds; then every 5 to 20 seconds, only if they moved. Nothing from instances. Own frames over the map's canvas: no game code hooked, clicks pass through.
- **Horde kills on the world map** (Kills.lua, test11, asked for Dec 24, 2026). Message `x`. A very small skull (10 across) for each kill, growing and turning red where there are many
  (his idea: hotspots, from 10 kills, biggest at 50, Southshore for one; never over 22 across and a little see-through, so the map isn't hidden), name, level, race and class on
  mouse-over, its own on/off button next to the shield. Noticed from `PARTY_KILL` and the honorable kill line, since the combat log is off
  limits. To check in game: that both arrive, whether the game hides the names in a fight, and how a surname looks in them.
- **Keys have their own section** (test20): the game doesn't show add-on names inside its AddOns section, so nobody could find them.
- **Raid tab uses the whole window** (test20). Rules and My character too (test21).
- **Full names on the Grudge List and the kill skulls** (test23, he asked): in Forever the second return of UnitName is the last name. First-name entries move over when that player is seen again.
- **Milestones are a competition** (test27, he asked): click one for the leaderboard. Watch.lua: every add-on remembers what it heard from everybody, and marks jumps nobody could make in the time they played ("Worth a look", shared list `oddity`, with who saw it). Officers can say it's fine, never for themselves. Also checks your own saved file at login against what it was at logout.
- **Race check-ins** (test27, he asked): up to 12 spots; racers' add-ons check them in within 25 yards, in order, with times.
- **Two scores at the same moment** (test27, found testing): the shared board turned one away for good. Now both are kept (Board.lua Merge).
- **Contests: Race, and a place for rules** (test26, he asked). "Officer-scored" is now "Other contest", with a line that says how each kind works.
- **Edit name** on every Grudge, for whoever added them or an officer (test25, he asked).
- **A key for the Grudge List** (test23, he asked): your target, or whoever you're pointing at.
- **Add to the Grudge List from the quick menu** (test22, he asked): puts your target on the list without calling for help.
- **Saved errors page** (test21) says to send errors to us on Discord, not to Claude. Same change for the other add-ons' copies next time.
- **Shorter key name** (test21): "Getting ganked!" was cut off in Keybindings.
- **Rows use the whole window** (test19) on Find a crafter, Orders and Guild bank.
- **Nameless gold log lines** (test19, found in his screenshots): the game sometimes leaves the name off, which saved a second copy as "Someone". Matched now, and old copies are taken out at login.
- **Tips under a gold** (test18, asked for Dec 24, 2026): `OU.ReadTip` takes 0.10, 10s, 1g 50s. The upload carries `tipc`, in copper; `tip` stays whole gold for the site as it was.
- **All professions means all of them** (test17, he found it Dec 24, 2026): Find a crafter lists everything with nothing typed, 60 rows at a time as you scroll. New order says what to do there.
- **Busy hours for everybody** (BusyHours.lua, test15, asked for Dec 24, 2026: he loves it and it shouldn't be officers only). Guild life > Busy hours. Message `t`: `?` asks,
  `!` is an officer's answer, 24 hours in UTC. Every add-on counts now; each hour uses whichever count saw it more. Averages only, never names. The rest of
  Officers > Activity stays with officers.
- **Pins on calls for help.** Message `a` carries the spot (`m`, `x`, `y`); older versions ignore it.
- **Group ping** (Ping.lua, GroupReader.lua). `f` progress from the one who asked, `w` what's open, `d` the answer. The game hides chat from add-ons in fights and
  instances, so after an instance the add-on asks the others. The reader caught 50 of 51 real requests and took none of about 4,900 other guild chat lines for one by mistake.
- **What everyone was doing** (Together.lua `T.Snapshot`, `ns.db.asked`, export `askZones`). Site half: branch `ask-zones` in lastwatch-site, merge it when this is released.
- **Who ran what** (Together.lua): sure runs on the board (kind `ran`), likely ones on officers' computers only. Saved raids: message `m`.
- **Who can make this** and **whose alt is talking** (ChatNames.lua).
- **Dungeon list** for WoW Forever, new dungeons and level ranges included (GroupReader.lua `RD.DUNGEONS`), used by Runs too.
- **Plain rank names.**
- Tested in a pretend game with four players (96 checks). To check in game: that the map gives a spot and other zones convert to the continent map, that the
  map still drags and zooms with the icons on it, that nothing brings up the "blocked from an action" window, that chat lines can be read outside
  instances, zone names of the new dungeons on the roster, and that `GetSavedInstanceInfo` answers. All of it shows in the debug report.
- The paper trail, stages one and two, is in here too:

- **The permanent record** (Records.lua, message `r`). Joins with who invited them, leaves, kicks, rank changes, renames, public and
  officer notes, deleted private notes, blacklist changes, message of the day. From the game's lines, the guild event log, and the roster
  compared with the last look. Only ever adds: no edit, no delete, no message for either. Two copies of one event merge (time overlap),
  each keeps its own where they disagree on who. Officers swap one sum per month and send only the months that differ.
- Officer notes and private notes go to Captains and up only. A Sergeant's or Corporal's copy never has them.
- **People, not characters** (asked for Dec 23, 2026): officers see how many people are in the guild, alts and the bank character left
  out, on top of Officers > Roster and at the bottom of the window. `U.PeopleLine`, from `A.People`.
- Kicked = on the blacklist by itself (`B.Kicked`). Not when it was the alt of someone who's still in the guild. Taken off stays off.
- Kicks and leaves: one line in officer chat from the highest rank online with 1.28.0, once another officer is on to read it.
  The Watch Commander gets a private pink line, a sound and a box, on any of his characters, not for his own kicks.
- **A box when someone leaves** (asked for Dec 24, 2026). `R.LeaveBox`, `R.SetLeaveBox`, `ns.db.leaveBox`: each officer's own, on for the Watch
  Commander, off for others. Waits 20 seconds in case it was a kick, waits out a fight, and catches up after login. Never your own alts.
  The kick box and this one share `NewsBox`.
- Officers' Discord channel: `departures` in officers' files, posted once by the site (app/departures.php in lastwatch-site, live).
- Officers > Activity searches everything, past members too. Click for one person's history. History button on the member card.
- A roster with a lot of people missing for no reason isn't believed for 30 minutes (the game loads it in pieces).
- Tested in a pretend game with three officers (39 checks). To check in game: that Forever has the event log and gives full names in
  it, the wording of the five game lines, and that the add-on may post in officer chat. All of it shows in the debug report.
- Test copies are versioned 1.28.0-test1 and so on, so nobody's add-on tells members an update is out.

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
- Shares only with Last Watch members. Never reads whispers or party chat. Guild chat only to spot someone asking for a group (since 1.29.0).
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
