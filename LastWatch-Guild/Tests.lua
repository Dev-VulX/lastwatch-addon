-- Last Watch: the test checklist.
-- Every feature of the add-on, what to do to try it, and whether it has been tried.
-- It keeps itself up to date:
--   * When a feature does its job, the add-on's own activity log shows it, and the checklist marks it
--     "Seen working" by itself, with the date and the version.
--   * When a feature hits an error, it's marked "Error" with the error text.
--   * You can mark anything Works or Broken yourself (Broken keeps the last few log lines with it).
--   * When a newer version changes a feature that was already tested, it goes back to "Retest".
-- Results are saved in LastWatch-Guild.lua with everything else, and show in the Debug report,
-- so one file tells Claude exactly what has been tested and what hasn't.

local _, ns = ...
local T = {}
ns.Tests = T

-- Each test: id, group, what it is, what to do, the version that last changed it,
-- log lines that prove it worked (Lua patterns on "[category] text"), and errors that count against it.
-- officer = true: only officers can try it.
T.LIST = {
  -- Getting started
  { id = "load", group = "Getting started", title = "The add-on loads", how = "Log in. Chat says \"Last Watch: loaded.\"", changed = "1.0.0",
    seen = { "^%[login%] version" }, err = { "startup" } },
  { id = "minimap", group = "Getting started", title = "Minimap shield opens the window", how = "Click the shield by the minimap. The window opens every time, including the very first click after you log in.", changed = "1.13.1",
    seen = { "^%[minimap%] .* click: window was closed, now open" } },
  { id = "quick", group = "Getting started", title = "Right-click the shield for the quick menu", how = "Right-click the shield by the minimap. A small menu opens with help, groups, the bank and two switches. With a Horde player targeted, Add my target to the Grudge List puts them on it. It closes when you pick something or click somewhere else.", changed = "1.29.0",
    seen = { "^%[quick%] opened" } },
  { id = "fullname", group = "Getting started", title = "Knows your full name", how = "Log in while in the guild. The window shows your full name (with surname).", changed = "1.0.10",
    seen = { "^%[name%] full name is" } },
  { id = "tests", group = "Getting started", title = "This checklist", how = "Open it from the Tests button in the window, or type /lw tests.", changed = "1.5.10" },
  { id = "checkup", group = "Getting started", title = "Add-on checkup", how = "Click Test all on any Last Watch, Tendwell or Stashwise window. It goes through every feature, then Save for Claude reloads and saves the report.", changed = "1.12.2",
    seen = { "^%[checkup%] finished" } },

  -- Your character
  { id = "mychar", group = "Your character", title = "My character tab", how = "Open My character. Your level, gear and professions are right.", changed = "1.0.17" },
  { id = "recipes", group = "Your character", title = "Recipes are saved", how = "Open each profession window once. My character lists the recipes.", changed = "1.5.0",
    seen = { "^%[recipes%] .*recipe ids from the game, %d+ learned" }, err = { "recipe", "Profession", "TRADE_SKILL" } },
  { id = "materials", group = "Your character", title = "Recipe materials", how = "Open a profession window. The website's Crafters page shows what each recipe needs after your next upload.", changed = "1.5.0" },
  { id = "main", group = "Your character", title = "Main and alts", how = "Type /lw main on your main. Your alts show \"alt of\" your main in Members.", changed = "1.0.0" },
  { id = "stats", group = "Your character", title = "Stats counting", how = "Play a while: kill things, travel, die once. My character shows the counts going up.", changed = "1.4.3",
    seen = { "^%[stats%] .* working" }, err = { "stats", "combat log", "potion" } },
  { id = "gamestats", group = "Your character", title = "Game statistics and gold", how = "Open My character and scroll down. A Gold section and a Game statistics list show numbers that match the Statistics tab of your Achievements window.", changed = "1.18.0",
    seen = { "^%[gamestats%] working" }, err = { "gamestats", "game stats", "GetStatistic" } },
  { id = "sheet", group = "Your character", title = "Character sheet numbers", how = "Open My character. A Character sheet section shows Strength, Agility, Stamina, Intellect, Spirit, armor, health, mana, attack power, crit, defense and resistances that match the game's own character panel (C). Swap a piece of gear: they update within a few seconds. After your next upload they show on your character sheet on lastwatch.gg.", changed = "1.20.0",
    seen = { "^%[sheet%] read %d+ numbers" }, err = { "sheet", "character sheet" } },
  { id = "emblem", group = "Getting started", title = "Guild emblem", how = "Restart the game after updating (a reload isn't enough for new pictures). The minimap button, the top of the Last Watch windows and the game's AddOns list show the guild's emblem: a gold sword inside swept gold blades, blue between them, with no shield rim around it.", changed = "1.23.1",
    err = { "emblem" } },
  { id = "look", group = "Getting started", title = "New look on every window", how = "Open the Last Watch window, the debug window and a pop-up. They're deep blue-purple with a thin pale edge and a gold title, flat buttons, square check boxes and a plain X to close. Everything still clicks and types the same.", changed = "1.19.0",
    seen = { "^%[skin%] styled" }, err = { "skin" } },
  { id = "gender", group = "The website", title = "Stand-in pictures for everyone", how = "Stay logged in for a minute, then open the debug window: a [looks] line says how many guildies' race and gender are known. Upload your saved file on lastwatch.gg. Guildies with no picture of their own show the stand-in for their race and gender, even without the add-on.", changed = "1.23.0",
    seen = { "^%[looks%] race and gender known for [1-9]" }, err = { "looks" } },
  { id = "ordersender", group = "Crafting orders", title = "Orders and bank requests still sync", how = "Place a crafting order or ask the guild bank for something. Another member or officer sees it, and when they change it you see the change.", changed = "1.18.3",
    err = { "but sent by" } },
  { id = "epics", group = "Your character", title = "Epic loot noticed", how = "Win an epic. The add-on notes it (and cheers, if shout-outs are on).", changed = "1.1.0",
    seen = { "^%[stats%] won an epic" } },

  -- The guild
  { id = "crafter", group = "The guild", title = "Find a crafter", how = "On Find a crafter, type part of an item name. It lists who can make it.", changed = "1.0.0" },
  { id = "members", group = "The guild", title = "Members tab", how = "Open Members and click a name. Their gear and professions show, with when their data was last updated (and which officer passed it along, if one did).", changed = "1.7.1" },
  { id = "compare", group = "The guild", title = "Compare with me", how = "In Members, pick someone and click Compare with me.", changed = "1.1.0" },
  { id = "inspect", group = "The guild", title = "Quiet inspect", how = "Stand near a guildie who doesn't have the add-on. Their gear gets saved by itself.", changed = "1.0.15",
    seen = { "^%[inspect%] saved %d+ items" }, err = { "inspect", "INSPECT" } },
  { id = "syncsend", group = "The guild", title = "Share with guild (send)", how = "Click Share with guild.", changed = "1.0.0",
    seen = { "^%[sync%] sent your character data" }, err = { "sync" } },
  { id = "syncget", group = "The guild", title = "Share with guild (receive)", how = "Have a guildie with the add-on click Share with guild. You get their data.", changed = "1.0.0",
    seen = { "^%[sync%] got character data from" } },
  { id = "errorshare", group = "The guild", title = "Errors get to the author", how = "On another computer: Options > AddOns > Add-on errors, tick an add-on, click Send a test error. A few minutes later it's under Officers > Tests on Teren.", changed = "1.30.0",
    seen = { "^%[errors%] got one from", "^%[errors%] sent an error" }, err = { "share errors", "guild errors" } },
  { id = "catchup", group = "The guild", title = "Catching up after you log in", how = "Log in while a guildie with this version is on. Orders, bank requests and runs they changed meanwhile show up within a couple of minutes.", changed = "1.30.0",
    seen = { "^%[catchup%] .+ helped us catch up", "^%[catchup%] told" }, err = { "catchup" } },
  { id = "relaysend", group = "The guild", title = "Officer relay (send)", how = "Officer: be online with another officer who has the add-on. Within a few minutes the Debug log shows \"offered ... members' data\".", changed = "1.7.0", officer = true,
    seen = { "^%[relay%] offered %d+ members' data" }, err = { "relay" } },
  { id = "relayget", group = "The guild", title = "Officer relay (receive)", how = "Officer: another officer has seen a member you haven't. After you're both online a few minutes, that member shows in Members (and in your next upload).", changed = "1.7.0", officer = true,
    seen = { "^%[relay%] got .+'s data from" } },

  -- Crafting orders
  { id = "reqpost", group = "Crafting orders", title = "Post a request", how = "On the Orders tab click Post a request, type what you need (like \"pre-raid chest for a rogue\"), pick a profession or leave it on any, and click Post request.", changed = "1.8.0",
    seen = { "^%[orders%] posted request" }, err = { "orders" } },
  { id = "reqget", group = "Crafting orders", title = "Request reaches crafters", how = "Have a guildie post a request for a profession you have. You hear a sound and get a \"crafting request\" line in chat.", changed = "1.8.0",
    seen = { "^%[orders%] told you about request" } },
  { id = "reqoffer", group = "Crafting orders", title = "I can make it", how = "On a request, click I can make it, then pick one of your recipes (or Something else). The person who asked gets told.", changed = "1.8.0",
    seen = { "^%[orders%] offered on" } },
  { id = "dungeons", group = "Guild life", title = "Dungeon guide", how = "Kill a boss in a dungeon and let somebody loot it. Then Guild life > Dungeon guide: the piece is listed under that dungeon with the boss.", changed = "1.30.0",
    seen = { "^%[drops%]" }, err = { "build dungeons", "refresh dungeons", "board drop" } },
  { id = "upgrades", group = "Guild life", title = "Upgrades", how = "Guild life > Upgrades. Pick how you play, point at a piece, and click Get it.", changed = "1.30.0",
    seen = { "^%[upgrades%]" }, err = { "build upgrades", "refresh upgrades" } },
  { id = "camp", group = "Guild life", title = "Camp helper", how = "Guild life > Camp, on your own and in a group. It says who brings what.", changed = "1.30.0",
    seen = { "^%[camp%]" }, err = { "build camp", "refresh camp" } },
  { id = "needstip", group = "Guild life", title = "Faire and reps on item tooltips", how = "Point at a Small Furry Paw, a Vibrant Plume or anything else the Darkmoon Faire takes. The tooltip says how many make a set, what they're worth and to hang on to it.", changed = "1.30.0",
    seen = { "^%[needs%] added to an item tooltip" }, err = { "needs" } },
  { id = "needslist", group = "Guild life", title = "Faire and reps list", how = "Guild life > Faire and reps. Pick how many you need of something. A guildie with the add-on points at that item and sees your name.", changed = "1.30.0",
    seen = { "^%[needs%] shared what you need" }, err = { "build needs", "refresh needs", "board need" } },
  { id = "needspick", group = "Guild life", title = "Told when you pick up or sell a Faire item", how = "Loot something the Faire takes: chat says to hang on to it, or who needs it. Sell one to a vendor: chat says you can still buy it back.", changed = "1.30.0",
    seen = { "^%[needs%] told you about", "^%[needs%] warned about selling" }, err = { "needs sell", "needs bags" } },
  { id = "trainer", group = "Guild life", title = "Trainer costs", how = "Talk to your class trainer, then look at My character. It says what's next and what it costs.", changed = "1.30.0",
    seen = { "^%[trainer%]" }, err = { "trainer" } },
  { id = "flights", group = "Guild life", title = "Flight times", how = "Take a flight. A small box counts down (or up, the first time). Next time, pointing at that path at the flight master shows how long it takes.", changed = "1.30.0",
    seen = { "^%[flights%] .*seconds" }, err = { "flight", "flight tip" } },
  { id = "leftnotes", group = "Guild life", title = "Notes left in the world", how = "Guild life > Notes, write one and click Leave it here. It's on your map, and a guildie who walks by gets to read it.", changed = "1.30.0",
    seen = { "^%[leftnotes%]" }, err = { "left notes", "board left" } },
  { id = "infobar", group = "Guild life", title = "Info bar", how = "Guild life > Settings, tick Info bar across the top. The guild emblem sits in the left corner and opens this window. Point at each thing and click it. Walk around: every part stays in its own space.", changed = "1.30.0",
    seen = { "^%[infobar%] on" }, err = { "info bar" } },
  { id = "cursorinfo", group = "Guild life", title = "Class and level at your cursor", how = "Point your sword at a player, a mob and an NPC. Right over it you see something like 23 Druid, or 24 Elite Beast. Just words, no box. Turn it off, or hide it in fights, under Guild life > Settings.", changed = "1.30.0",
    seen = { "^%[cursor%] showing" }, err = { "cursor info" } },
  { id = "bankrepair", group = "Guild bank", title = "No repairs with guild bank gold", how = "Guild life > Settings: Never repair with guild bank gold is ticked for the Guild Leader. At a repair vendor the guild bank button is dark, and clicking it only says it's off. In the BetterBags vendor window the hammer with the shield isn't there at all. The normal repair button still uses your own gold.", changed = "1.30.0",
    seen = { "^%[bankrepair%] stopped" }, err = { "MERCHANT_SHOW", "BankRepair.lua" } },
  { id = "helpers", group = "Guild life", title = "Small helpers", how = "Guild life > Settings. Tick one of the small helpers and try it: a guildie's party invite, a quest, looting.", changed = "1.30.0",
    seen = { "^%[helpers%]" }, err = { "PARTY_INVITE_REQUEST", "QUEST_DETAIL", "QUEST_COMPLETE", "LOOT_READY" } },
  { id = "questwait", group = "Guild life", title = "Quests wait for your group", how = "Guild life > Settings, tick Take and hand in quests for me. In a group, open an escort quest: it stays open for you to click Accept, and a line in chat says so. Hand in a quest before the others do: the next one in the chain waits too, and names who still has it.", changed = "1.30.0",
    seen = { "^%[helpers%] left quest" }, err = { "QUEST_DETAIL", "QUEST_TURNED_IN" } },
  { id = "chatlevel", group = "Guild life", title = "Level and class in chat", how = "Guild life > Settings, tick Show level and class in chat. When a guildie talks, you see something like [39 Priest] before the words. A stranger shows their class, and their level after you've targeted them.", changed = "1.30.0",
    seen = { "^%[chatlevel%] showing" }, err = { "chat levels", "WHO_LIST_UPDATE" } },
  { id = "tour", group = "Guild life", title = "Show me around", how = "Guild life > Settings, Show me around. Next goes through six steps and opens each page.", changed = "1.30.0",
    seen = { "^%[tour%] step 6" }, err = { "tour" } },
  { id = "runbrings", group = "Guild life", title = "What a run brings", how = "Guild life > Runs, point at a run. It says who brings which buff, what's missing, and the groups for a raid.", changed = "1.30.0",
    seen = { "^%[runs%]" }, err = { "runs" } },
  { id = "help", group = "Guild life", title = "Help button", how = "Guild life > Help: click Need a hand. Guildies online with the add-on see it on screen with a sound, and it's said in guild chat too (switchable). Getting ganked! adds your target to the Grudge List. Both can go on keys (Options > Keybindings > Last Watch Guild).", changed = "1.15.0",
    seen = { "^%[help%] asked the guild" }, err = { "help" } },
  { id = "grudge", group = "Guild life", title = "Grudge List", how = "Guild life > Grudge List: target a Horde player and click Add my target, or use the key (Options > Keybindings > Last Watch Guild > Add to the Grudge List). It shows their first and last name. Every guildie's add-on gets the list. When a Grudge is targeted, moused over or their nameplate shows, you get a warning and the guild is told where.", changed = "1.15.0",
    seen = { "^%[board%] grudge " }, err = { "grudge", "board grudge" } },
  { id = "mentors", group = "Guild life", title = "Mentors", how = "Guild life > Mentors: tick I'll mentor new members. Officers pick a mentor for each Recruit from the drop-down. The recruit is told who their mentor is; the mentor hears when their recruit logs in.", changed = "1.15.0",
    seen = { "^%[board%] mentor " }, err = { "board mentor" } },
  { id = "onyxia", group = "Guild life", title = "Onyxia tracker", how = "Guild life > Onyxia: your step in the attunement chain (from your quest history), what to do next, and everyone 50+ with how far they are.", changed = "1.15.0" },
  { id = "prep", group = "Guild life", title = "Raid prep check", how = "Guild life > Raid prep shows your potions, flasks, elixirs, resistances and durability. Officers in a raid click Check the raid; everyone with the add-on answers within a few seconds.", changed = "1.15.0", officer = true,
    seen = { "^%[prep%] asked the" }, err = { "prep" } },
  { id = "bounty", group = "Guild life", title = "Bounty board", how = "Officers: Guild life > Bounties, type a job, pick loot points if any, Post it. Members click I'll do it. When done, an officer picks the name under Mark done: a thank-you goes in guild chat and the points go on their standing.", changed = "1.16.0",
    seen = { "^%[board%] bounty " }, err = { "board bounty" } },
  { id = "errorrecorder", group = "Getting started", title = "Error recorder", how = "Shared by all your add-ons. When one hits an error, a notice pops up near the top of the screen; Show errors opens the list (click in it, Ctrl+A, Ctrl+C to copy; Clear all) with what each add-on was doing just before. Any time: Escape > Options > AddOns > Add-on errors > Show errors. Errors you haven't looked at get a notice again at your next login.", changed = "1.17.5" },
  { id = "milestones", group = "Guild life", title = "Guild milestones", how = "Guild life > Milestones shows the guild's running totals: Horde slain, quests, bosses, epics, fish, miles and more. Click one to see who's done the most, and point at a name to see what your add-on has seen. A number that jumped more than it could have says Worth a look. After an officer's upload they show on the website's Hall of Heroes too.", changed = "1.17.0",
    err = { "milestones", "watch" } },
  { id = "runs", group = "Guild life", title = "Dungeon and raid sign-ups", how = "Guild life > Runs: pick a dungeon or raid, a day and time, Post the run. Guildies click Tank, Healer or Damage (click again to drop). Ten minutes before, everyone signed up is reminded; the leader's Invite everyone sends the party invites.", changed = "1.16.0",
    seen = { "^%[board%] run " }, err = { "board run", "run reminders" } },
  { id = "contests", group = "Guild life", title = "Contests", how = "Officers: Guild life > Contests, pick Fishing derby, Scavenger hunt (list the items), Race or Other contest, add rules if you like, then Start it. For a race, stand at each spot and click Add a check-in here (the last one is the finish), then Start it. Run the route: you're checked in by yourself at each one, with a sound and your time. Fish and found items count themselves; the leaderboard updates live. Announce winner posts the result in guild chat.", changed = "1.16.0",
    seen = { "^%[board%] contest " }, err = { "board contest", "contest" } },
  { id = "partyask", group = "The guild", title = "Party up: Ask", how = "On Party up, click Ask next to someone. They get a whisper asking to group (fixed in 1.15.0: Forever needs the newer chat function).", changed = "1.15.0",
    seen = { "^%[party%] asked " }, err = { "party" } },
  { id = "partyup", group = "The guild", title = "Party up", how = "Open the Party up tab. Tick what you can play (Tank, Healer, Damage). Guildies online within 2 levels show up under Tanks, Healers and Damage, with their zone (green when it's yours). Ask whispers them to group; Invite sends a party invite. When someone near your level logs in, chat tells you.", changed = "1.14.0",
    seen = { "^%[party%] " }, err = { "party" } },
  { id = "newfolder", group = "The guild", title = "New folder: LastWatch-Guild", how = "Update the add-on. It now sits in AddOns\\LastWatch-Guild (still called Last Watch in game). Your settings and guild data are all still there. If the old AddOns\\LastWatch folder is still around, a box asks to turn it off; click Turn it off and reload. On the website, upload LastWatch-Guild.lua.", changed = "1.13.0" },
  { id = "flightad", group = "The guild", title = "Ad box in every new zone", how = "Officer: walk, ride, fly or port into a new zone. The ad box for that zone's General pops up; click Post it. A zone advertised in the last 30 minutes (by any officer) isn't asked again.", changed = "1.9.0", officer = true,
    seen = { "^%[announce%] .+: offering the ad" } },
  { id = "adwait", group = "The guild", title = "Ad waits for General to move over", how = "Officer: fly into a new zone and click Post it as soon as the box shows. If General hasn't moved yet, the button says Wait... and wakes up (with a click sound) once it has. The ad goes to the new zone, not the last one.", changed = "1.9.3", officer = true,
    seen = { "^%[announce%] General is now " } },
  { id = "adtoday", group = "The guild", title = "Done for today ends at midnight", how = "Officer: click Done for today on an ad box. No ad boxes come up on foot until midnight. Then log off for 6 hours or more (or wait past midnight) and log back in: the ad boxes come back.", changed = "1.17.7", officer = true },
  { id = "adstilldone", group = "The guild", title = "Still done for today?", how = "Officer: click Done for today, then post an ad anyway (Advertise now, or a box while flying). A box asks: Still done for today? Turn ads back on brings the ad boxes back; Still done keeps them off and doesn't ask again that day. Without Done for today, it never asks.", changed = "1.17.7", officer = true },
  { id = "adretry", group = "The guild", title = "Dropped ad comes back", how = "Officer: if the game drops a posted ad, the box comes straight back saying it didn't go through, and the zone isn't counted as advertised. (Hard to cause on purpose; tick it if you ever see it.)", changed = "1.9.3", officer = true },
  { id = "adlevel", group = "The guild", title = "No ads in zones too high for us", how = "Officer: fly over a zone far above the guild's highest level (Searing Gorge, Burning Steppes). No ad box. Zones up to 5 levels above the guild's top level still ask.", changed = "1.9.3", officer = true,
    seen = { "too high for us" } },
  { id = "onebox", group = "The guild", title = "One question box at a time", how = "Officer: when the message of the day and a recruiting ad (or the daily summary) come due together, only one box shows; the next appears after you answer it.", changed = "1.8.0", officer = true,
    seen = { "^%[ui%] question box waiting its turn" } },
  { id = "orderform", group = "Crafting orders", title = "Order window", how = "On Find a crafter, search something a guildie makes and click it. A window shows what it takes and how much you have.", changed = "1.6.0",
    seen = { "^%[orders%] opened order window" }, err = { "orders" } },
  { id = "orderplace", group = "Crafting orders", title = "Place an order", how = "In the order window pick how many, who makes it and the materials, then click Place order. It shows on the Orders tab under My orders.", changed = "1.6.0",
    seen = { "^%[orders%] placed" } },
  { id = "orderget", group = "Crafting orders", title = "Order reaches crafters", how = "Have a guildie order something you can make. You hear a sound, get a line in chat, and the Orders tab shows (1).", changed = "1.6.0",
    seen = { "^%[orders%] told you about order", "^%[orders%] got order" } },
  { id = "ordertake", group = "Crafting orders", title = "Take it", how = "On Orders I can make, click Take it. The person who ordered gets told.", changed = "1.6.0",
    seen = { "^%[orders%] took" } },
  { id = "ordermade", group = "Crafting orders", title = "Made it", how = "After crafting, click Made it. The person who ordered gets told it's on its way.", changed = "1.6.0",
    seen = { "^%[orders%] made" } },
  { id = "ordermail", group = "Crafting orders", title = "Mail it / Mail mats", how = "At a mailbox, click Mail it (crafter) or Mail mats (person who ordered). The mail fills itself in.", changed = "1.6.0",
    seen = { "^%[orders%] filled mail" }, err = { "orders mail" } },
  { id = "orderdone", group = "Crafting orders", title = "Got it", how = "Once it's in your bags, click Got it. The order shows Done and the crafter gets a thank-you.", changed = "1.6.0",
    seen = { "^%[orders%] done" } },
  { id = "ordercancel", group = "Crafting orders", title = "Cancel and Let go", how = "Cancel an order you placed, or Let go of one you took. Everyone's list updates.", changed = "1.6.0",
    seen = { "^%[orders%] cancelled", "^%[orders%] let go of" } },
  { id = "ordercatchup", group = "Crafting orders", title = "Orders after logging in", how = "Log in after a guildie placed an order while you were away. Within a minute or two it's on your Orders tab.", changed = "1.6.0",
    seen = { "^%[orders%] catch%-up" } },

  -- The website
  { id = "weborders", group = "The website", title = "Crafting orders on the website", how = "Officer: /reload, then upload the add-on file on lastwatch.gg. The Crafters page now lists open crafting orders and how many orders each crafter has finished.", changed = "1.17.0", officer = true,
    err = { "export" } },
  { id = "autosave", group = "The website", title = "Website copy kept fresh", how = "Just play. Every 5 minutes and when the roster changes, the website copy is saved.", changed = "1.5.2",
    seen = { "^%[upload%] .*saved website copy" }, err = { "upload" } },
  { id = "exportfile", group = "The website", title = "Export to file", how = "Click Export to file. The game reloads and the file is ready.", changed = "1.5.11",
    seen = { "^%[upload%] save button: saved website copy" } },
  { id = "exportwin", group = "The website", title = "Website export window", how = "Click Website export. The text is already selected; Ctrl+C copies it.", changed = "1.5.4" },
  { id = "upload", group = "The website", title = "Upload on the website", how = "On lastwatch.gg, Member Hall > Upload add-on file, pick LastWatch-Guild.lua. Roster and Crafters update.", changed = "1.5.3" },
  { id = "tabscount", group = "Guild bank", title = "Items from the real guild bank", how = "Open the guild bank and wait a few seconds. Chat says how many kinds of items were counted. Guild bank tab > Shelves shows the same things as the game's bank.", changed = "1.28.0", officer = true,
    seen = { "^%[tabs%] counted the guild bank" }, err = { "tabs" } },
  { id = "tabslog", group = "Guild bank", title = "Ledger from the bank's own log", how = "Put an item in the guild bank and take one out. A few seconds later both are on Guild bank tab > Ledger, with the right names. Close the bank and open it again: nothing is added twice.", changed = "1.28.0", officer = true,
    seen = { "^%[tabs%] item log: %d+ entries, [1-9]" }, err = { "tabs" } },
  { id = "tabsweb", group = "The website", title = "Guild bank on the website", how = "Open the guild bank, then /reload and upload LastWatch-Guild.lua. The Guild Bank page on lastwatch.gg shows the same items.", changed = "1.28.0", officer = true,
    seen = { "^%[gbank%] export: Guild bank" }, err = { "gbank" } },
  { id = "gbshelves", group = "Guild bank", title = "Guild bank tab shows the shelves", how = "Open the Guild bank tab on any character. It shows every item and the gold in the guild bank. Hover an item for its tooltip.", changed = "1.28.0",
    seen = { "^%[gbank%] got the shelves from", "^%[gbank%] shared the shelves" }, err = { "gbank", "bank ui" } },
  { id = "gbask", group = "Guild bank", title = "Ask for something", how = "Guild bank tab: click Ask on an item, pick how many, click Ask an officer. It shows under Requests.", changed = "1.11.0",
    seen = { "^%[gbank%] asked for " } },
  { id = "gbtold", group = "Guild bank", title = "Officers hear about requests", how = "Someone asks while you're on an officer. A green line in chat and a sound; the tab says Guild bank (1).", changed = "1.11.0", officer = true,
    seen = { "^%[gbank%] told you about request" } },
  { id = "gbanswer", group = "Guild bank", title = "Sent it and Can't", how = "Officers: on Requests, click Sent it (or Can't). The person who asked gets a message.", changed = "1.11.0", officer = true,
    seen = { "^%[gbank%] sent ", "^%[gbank%] declined " } },
  { id = "moneylog", group = "Guild bank", title = "Gold from the Money Log", how = "Open the guild bank and click Money Log. Chat says how much is in the bank and how many entries were saved. Guild bank tab > Gold log shows the same names and amounts as the game. Open it again: nothing is added twice.", changed = "1.22.0", officer = true,
    seen = { "^%[money%] read the guild bank" }, err = { "money" } },
  { id = "moneyfix", group = "Guild bank", title = "Fix a gold entry", how = "Guild bank tab > Gold log: click Fix, type whose gold it was and where it came from, Save. Gold givers moves the gold to them. Open the Money Log again: the fix is still there.", changed = "1.22.0", officer = true,
    seen = { "^%[money%] fixed an entry" }, err = { "money" } },
  { id = "moneyshare", group = "Guild bank", title = "Gold reaches everyone", how = "After an officer opens the Money Log, anyone with the add-on sees Guild bank tab > Gold log and Gold givers.", changed = "1.22.0",
    seen = { "^%[money%] got the guild bank's gold from", "^%[money%] shared the guild bank's gold" } },
  { id = "gbmail", group = "Guild bank", title = "Mail it", how = "Take the item out of the guild bank. At a mailbox, Requests > Mail it fills in the mail and attaches a stack.", changed = "1.28.0", officer = true,
    seen = { "^%[orders%] filled mail to .*#" } },
  { id = "update", group = "The website", title = "New version notice", how = "Be on an older version while a guildie has a newer one. Within a minute of logging in, one line in your chat says a new version is out.", changed = "1.21.0",
    seen = { "^%[update%] told" }, err = { "update" } },
  { id = "updatewhisper", group = "The website", title = "Whisper to older versions", how = "Be the officer who posts for the guild, out of dungeons. A guildie online with a version before 1.21.0 gets one whisper about the update, at most every 3 days.", changed = "1.21.0", officer = true,
    seen = { "^%[update%] whispered" } },
  { id = "autowhisper", group = "The website", title = "No leftover whisper windows", how = "With messenger-style whisper windows on, let the add-on whisper someone by itself (Officers > Ranks & trials > Older add-on > Whisper does the same thing). The window it opened closes again. If they answer, it opens as usual.", changed = "1.22.0", officer = true,
    seen = { "^%[whisper%] closed the" }, err = { "whisper" } },
  { id = "wowup", group = "The website", title = "WowUp updates", how = "Install from github.com/Dev-VulX/lastwatch-addon in WowUp. It sees new versions.", changed = "1.5.5" },

  -- Raids
  { id = "seat", group = "Raids", officer = true, title = "Pick the Raid Leader", how = "Guild Leader or a Captain: Raid tab, the Raid Leader drop-down at the top. That person can then change loot points and announcements. Other officers can read them.", changed = "1.30.0",
    seen = { "^%[trust%] raid leader" }, err = { "seat", "board seat" } },
  { id = "lateeastern", group = "Raids", title = "Late notice goes by Eastern time", how = "Raid tab, I'll be late tonight. Before 5:00 PM Eastern it counts. After that it tells you to say so in guild chat.", changed = "1.30.0",
    seen = { "^%[raid%] told officers I'll be late" } },
  { id = "raidtab", group = "Raids", title = "Raid tab", how = "Open the Raid tab. Your EP, GP and priority show.", changed = "1.3.0" },
  { id = "late", group = "Raids", title = "Running late", how = "On the Raid tab, click the running late button. Officers get told.", changed = "1.3.0",
    seen = { "^%[raid%] told officers I'll be late" } },
  { id = "bid", group = "Raids", title = "Bidding on loot", how = "In a raid, bid MS or OS on an item from the Raid tab.", changed = "1.3.0",
    seen = { "^%[raid%] bid:" } },
  { id = "raidstart", group = "Raids", title = "Raid tracking starts", how = "Officer: start a raid in the Raid tab when the group forms.", changed = "1.3.0", officer = true,
    seen = { "^%[raid%] raid started" }, err = { "raid" } },
  { id = "ontime", group = "Raids", title = "On-time points", how = "At the first pull, everyone there gets on-time EP.", changed = "1.3.0", officer = true,
    seen = { "^%[raid%] on%-time check done" } },
  { id = "bosskill", group = "Raids", title = "Boss kill points", how = "Kill a boss. Everyone present gets its EP.", changed = "1.3.0", officer = true,
    seen = { "^%[raid%] kill:" }, err = { "kill", "pull" } },
  { id = "raidend", group = "Raids", title = "Raid ends and saves", how = "Officer: end the raid. Attendance and loot are saved.", changed = "1.3.0", officer = true,
    seen = { "^%[raid%] raid ended" } },
  { id = "standshare", group = "Raids", title = "Standings shared", how = "Two officers online: standings match on both.", changed = "1.3.0", officer = true,
    seen = { "^%[raid%] got standings revision" } },

  -- Announcements (officers)
  { id = "rankorder", group = "Announcements", title = "Posting order by guild rank", how = "Officers > Announcements, scroll to Posting order. Every officer is listed by guild rank with nothing to type in, and the highest one online with the add-on says posting now.", changed = "1.22.0", officer = true },
  { id = "adgoal", group = "Announcements", title = "Ad box only when we need people", how = "Officers > Announcements > Recruiting ads. It shows how many people we have, alts not counted. Check the number looks right. Put in a number lower than that: no ad box comes up by itself. Put in a higher one, tick the ad box switch, and the box comes up again. Set it back to 0 (no limit).", changed = "1.27.0", officer = true,
    seen = { "^%[announce%] guild has %d+ people" } },
  { id = "keepsettings", group = "Announcements", title = "Your settings survive the update", how = "After updating to 1.27.0, look at Officers > Announcements. Your notes, messages of the day and ads are all there, and the switches are how you left them.", changed = "1.27.0", officer = true },
  { id = "notetest", group = "Announcements", title = "Test button", how = "Officers tab: click Test. A note goes to guild chat every 5 seconds until you stop it.", changed = "1.5.9", officer = true,
    seen = { "^%[announce%] TEST posted" } },
  { id = "officernotes", group = "Announcements", title = "Officer notes", how = "Officers > Announcements > Officer notes: type one, click Add officer note, then Post now. It shows in officer chat and nowhere else. Another officer on 1.26.0 sees it in their list. Leave it ticked and it posts again by itself another day.", changed = "1.26.0", officer = true,
    seen = { "^%[officernotes%] posted: " }, err = { "officernotes" } },
  { id = "notes", group = "Announcements", title = "Rotating notes", how = "Leave it running. A note goes to guild chat about once an hour at most.", changed = "1.5.11", officer = true,
    seen = { "^%[announce%] posted note" }, err = { "notes" } },
  { id = "motd", group = "Announcements", title = "Message of the day", how = "Officers tab: click Set it. The guild message of the day changes.", changed = "1.12.20", officer = true,
    seen = { "^%[announce%] set message of the day" }, err = { "motd" } },
  { id = "ads", group = "Announcements", title = "Recruiting ads", how = "Officers tab: click Advertise now and Post it. It works even if the ad went out here in the last 30 minutes (the box says when). General gets the ad, Guild Recruitment 5 minutes later, then a 30-minute break. Nothing goes to Trade. With two officers on, each channel gets it only once (each city's General counts on its own).", changed = "1.12.13", officer = true },
  { id = "calendar", group = "Announcements", title = "Calendar reminders", how = "Put an event on the guild calendar. A reminder goes out ahead of it.", changed = "1.2.0", officer = true,
    seen = { "^%[announce%] posted calendar" }, err = { "calendar" } },
  { id = "calendarsite", group = "The website", title = "Guild calendar on the website", how = "Put a guild event on the calendar in game, wait a minute, then /reload. It shows on lastwatch.gg/events once the file is uploaded. Change its time and do it again: it moves. Delete it: it comes off.", changed = "1.28.0", officer = true,
    seen = { "^%[gcal%] calendar: [1-9]" }, err = { "gcal", "gcal export" } },
  { id = "welcome", group = "Announcements", title = "Welcome new members", how = "Invite someone. When they're online, they're welcomed once, by name.", changed = "1.5.1", officer = true,
    seen = { "^%[announce%] posted welcome", "^%[announce%] whispered welcome kit" }, err = { "welcomes" } },
  { id = "shoutouts", group = "Announcements", title = "Shout-outs", how = "Someone hits 60, an anniversary or an epic. One cheer goes out.", changed = "1.2.0", officer = true,
    seen = { "^%[announce%] posted sixty", "^%[announce%] posted anniversary", "^%[announce%] posted epic" }, err = { "cheers" } },
  { id = "handoff", group = "Announcements", title = "Only one poster", how = "Two officers online: only the higher guild rank posts (same rank: alphabetical). They log off; the other takes over.", changed = "1.22.0", officer = true },
  { id = "annshare", group = "Announcements", title = "Settings shared", how = "Change a note on one officer. Another officer's add-on gets it.", changed = "1.2.0", officer = true,
    seen = { "^%[announce%] got settings revision" } },

  -- Officer suite
  { id = "roster", group = "Officer suite", title = "Roster manager", how = "Officers tab: search and filter the roster by rank, class, level and last online.", changed = "1.4.0", officer = true },
  { id = "ranks", group = "Officer suite", title = "Promote and demote", how = "Click Promote or Demote. The game's guild window opens on top.", changed = "1.5.8", officer = true,
    seen = { "^%[officer%] rank change for" } },
  { id = "joinlog", group = "Officer suite", title = "Join and leave log", how = "Someone joins, leaves or changes rank. It shows in the log.", changed = "1.4.0", officer = true,
    seen = { "^%[officer%] join:", "^%[officer%] leave:", "^%[officer%] promote:", "^%[officer%] demote:" } },
  { id = "donations", group = "Officer suite", title = "Donations", how = "A guildie trades you gold or items. The box adds up stacks of the same item (60 Conjured Bread, not 20, 20, 20) and is tall enough that no words run under the buttons. Yes records it as a donation.", changed = "1.12.14", officer = true,
    seen = { "^%[officer%] donation recorded" } },
  { id = "offshare", group = "Officer suite", title = "Officer data shared", how = "Two officers online: notes and logs reach both, once each (no second copy right behind the first).", changed = "1.17.4", officer = true,
    seen = { "^%[officer%] officer data from" }, err = { "officer merge" } },
  { id = "offlinestop", group = "Officer suite", title = "No \"not online\" spam when someone logs off", how = "Be online with another officer. Right after you log in, have them log off or switch characters. Your chat shows no \"... is not online\" lines, and the Debug log says \"went offline, dropped N pieces\".", changed = "1.17.4", officer = true,
    seen = { "^%[comm%] .+ went offline" }, err = { "comm" } },
  { id = "blacklist", group = "Officer suite", title = "Blacklist: add and take off", how = "Officers > Blacklist: type a first and last name and click Add with no reason: it says no and asks why. Give a reason and click Add. They show in the list. Click them to change the reason. Click Remove twice and they're gone.", changed = "1.24.0", officer = true,
    seen = { "^%[blacklist%] added " }, err = { "blacklist" } },
  { id = "blackshare", group = "Officer suite", title = "Blacklist reaches the other officers", how = "Two officers online with 1.24.0: one adds a name, the other sees it within a minute. A regular member never sees a Blacklist button.", changed = "1.24.0", officer = true,
    seen = { "^%[blacklist%] got the list from" } },
  { id = "blackalert", group = "Officer suite", title = "Told when someone on the blacklist joins", how = "Put a guildie who isn't an officer on the list for a minute (let them know). A box says they're in the guild. Take them off again afterward.", changed = "1.24.0", officer = true,
    seen = { "^%[blacklist%] in the guild: " } },
  { id = "blackbefore", group = "Officer suite", title = "Blacklist warns before the invite", how = "With a friend on the list for a minute: type /ginvite and their full name but don't press Enter, have them whisper you, put your mouse on them, target them, and group up. Each one warns you on screen and in chat (once every 10 minutes for the same one).", changed = "1.25.0", officer = true,
    seen = { "^%[blacklist%] warned " } },
  { id = "blackinvite", group = "Officer suite", title = "Blacklist: a member invites someone on it", how = "With an officer online, a regular member (both on 1.25.0) invites someone on the list. The officer's chat says who invited whom and why they're on it. The member's chat only says the officers asked that they not be invited.", changed = "1.25.0", officer = true,
    seen = { "^%[blacklist%] .+ invited .+, who's on the list" } },
  { id = "peoplecount", group = "Officer suite", title = "People in the guild, alts left out", how = "Officers > Roster: the top line says how many people are in the guild, how many alts aren't counted (the guild rank Alt counts too), and how many to go to the goal. The bottom of the window says it on every tab. Regular members don't see it.", changed = "1.28.0", officer = true },
  { id = "record", group = "Officer suite", title = "The record: who did it", how = "As an officer, promote someone in the guild window and demote them again. Officers > Activity shows both within a few seconds, with who did it. When someone new joins, it says who invited them.", changed = "1.28.0", officer = true,
    seen = { "^%[records%] promote: .+ by ", "^%[records%] demote: .+ by ", "^%[records%] join: .+ by " }, err = { "records" } },
  { id = "recordkick", group = "Officer suite", title = "Kicked: blacklist, private message, officer chat", how = "Invite a friend's spare character, then have another officer remove it in the guild window. It's on the blacklist by itself with who kicked them, the Guild Leader gets a private pink line and a box, and one line shows in officer chat within a minute. Take them off the blacklist after.", changed = "1.28.0", officer = true,
    seen = { "^%[blacklist%] added by itself: ", "^%[records%] told the Guild Leader" }, err = { "records blacklist" } },
  { id = "recordleave", group = "Officer suite", title = "Someone leaves: a line in officer chat", how = "With two officers on, a spare character leaves the guild on its own. Within a minute officer chat says so once, with level, class, how long they were here and rank. They don't go on the blacklist.", changed = "1.28.0", officer = true,
    seen = { "^%[records%] officer chat: " } },
  { id = "leavebox", group = "Officer suite", title = "Someone leaves: a box on your screen", how = "Officers > Activity: check Show me a box when someone leaves the guild (it starts on for the Guild Leader). A spare character leaves the guild on its own. About half a minute later a box says who, with level, class, how long they were here and rank. People who left while you were away are in one box a couple of minutes after you log in.", changed = "1.28.0", officer = true,
    seen = { "^%[records%] box: " }, err = { "records left" } },
  { id = "leftlist", group = "Officer suite", title = "Who left while you were away, in your chat", how = "Officers > Activity: check When I log in, list in my chat everyone who left (it starts on for the Guild Leader). Log out, have a spare character leave the guild, and log back in more than five minutes later. In about a minute your own chat lists them, with level, class, how long they were here and rank. If nobody left, it says so. A reload doesn't show it again.", changed = "1.30.0", officer = true,
    seen = { "^%[records%] left list: " }, err = { "records left list" } },
  { id = "recordnotes", group = "Officer suite", title = "Old notes are kept", how = "Change someone's public note and officer note in the guild window. Officers > Activity > Notes shows the old and new words and your name.", changed = "1.28.0", officer = true,
    seen = { "^%[records%] note: .+", "^%[records%] onote: .+" } },
  { id = "recordhistory", group = "Officer suite", title = "One person's history", how = "Officers > Activity: type someone's name, past members too, and click a line. Their history opens. It also opens with History on their member card.", changed = "1.28.0", officer = true },
  { id = "recordshare", group = "Officer suite", title = "The record reaches every officer", how = "Two officers online with 1.28.0: what one add-on writes down shows in the other's Activity page within a minute, once.", changed = "1.28.0", officer = true,
    seen = { "^%[records%] got %d+ from " } },
  { id = "blackcard", group = "Officer suite", title = "Blacklist from a member card", how = "Officers > Roster, click a regular member, click Blacklist. The blacklist opens with their name filled in and waits for a reason. (Don't click Add.)", changed = "1.25.0", officer = true },
  { id = "officerranks", group = "Officer suite", title = "Sergeants and Corporals count", how = "On a Sergeant or Corporal: the Officers tab shows. Change an announcement or award raid points; a Captain's add-on gets it. Officer notes stay Captains and up.", changed = "1.22.0", officer = true },
  { id = "digest", group = "Officer suite", title = "Officer digest", how = "Log in as an officer. A short list of what needs attention shows in chat.", changed = "1.4.0", officer = true,
    seen = { "^%[officer%] digest" }, err = { "digest" } },
  { id = "nudge", group = "Officer suite", title = "Add-on nudge", how = "Officers tab: nudge someone with an old version. They get a whisper.", changed = "1.4.0", officer = true,
    seen = { "^%[officer%] nudged" } },
  { id = "trials", group = "Officer suite", title = "Trials and rank helper", how = "Officers tab: trials show their review date; the rank helper suggests who's ready.", changed = "1.4.0", officer = true },
  -- 1.29.0
  { id = "guildmap", group = "Guild life", title = "Guildies on the world map", how = "With another guildie on who has this version, open your map. Their class icon shows within a few seconds. Point at it: name, level and class. Drag and zoom the map; it works as before. The shield in the corner hides and shows them.", changed = "1.29.0",
    seen = { "^%[map%] on your map now" }, err = { "map draw", "map build", "map spot" } },
  { id = "mapshare", group = "Guild life", title = "Stop sharing where you are", how = "Guild life > Map: uncheck Share where I am. You disappear from the other person's map. Going into a dungeon does the same.", changed = "1.29.0",
    seen = { "^%[map%] off the guild's map" }, err = { "map spot" } },
  { id = "helppin", group = "Guild life", title = "Help calls put a pin on the map", how = "Have a guildie click Need a hand under Guild life > Help. A pin shows on your map for five minutes, and the call is listed under Help with Show on map.", changed = "1.29.0",
    seen = { "^%[map%] help pin for" }, err = { "map draw" } },
  { id = "hordekill", group = "Guild life", title = "Horde kills leave a skull on the map", how = "Kill a Horde player out in the world. A couple of seconds later a small skull is on your map where it happened. Point at it: name, level, race, class, who got them and when. Guild life > Horde kills lists it too.", changed = "1.29.0",
    seen = { "^%[kills%] saved " }, err = { "PARTY_KILL", "CHAT_MSG_COMBAT_HONOR_GAIN", "kills draw" } },
  { id = "killshare", group = "Guild life", title = "Guildies' Horde kills show up too", how = "When a guildie with this version kills a Horde player, the skull shows on your map as well.", changed = "1.29.0",
    seen = { "^%[kills%] .* new from" } },
  { id = "killhot", group = "Guild life", title = "Hotspots grow and turn red", how = "Where ten or more Horde have been killed close together, one bigger red skull shows. The more kills, the bigger and redder. Zoom in and it comes apart.", changed = "1.29.0", err = { "kills draw" } },
  { id = "killtoggle", group = "Guild life", title = "Turn the skulls off and on", how = "Click the skull in the bottom left corner of the map, next to the shield. The skulls go away; click again and they're back. The guildies stay either way.", changed = "1.29.0",
    seen = { "^%[kills%] skulls on the map" }, err = { "kills button" } },
  { id = "places", group = "Guild life", title = "Places on the map", how = "Open your map. Your trainers, flight masters, inns, mailboxes and dungeons show as small icons. Click the folded map at the bottom left, next to the skull, to pick what shows.", changed = "1.30.0", err = { "places draw", "places button" } },
  { id = "mapicons", group = "Guild life", title = "Map icons with nothing behind them", how = "Open the map of Ironforge with Forges and anvils ticked. The anvils and the folded map in the corner have no square behind them. On Eastern Kingdoms, guildies are smaller and the three buttons sit above your coordinates. New pictures only load after closing the game and starting it again.", changed = "1.30.0", err = { "places draw", "places button" } },
  { id = "zonelevels", group = "Guild life", title = "Zone levels on the map", how = "Open the map of a whole continent and point at a zone. Its levels show right under its name at the top, like Level 20 to 30 for Wetlands.", changed = "1.30.0",
    seen = { "^%[map%] zone levels ready" }, err = { "zone levels" } },
  { id = "placego", group = "Guild life", title = "Take me to the nearest one", how = "Right-click the shield and click Nearest mailbox. The map opens on it, it's lit up with a gold ring, and the game's own marker points the way.", changed = "1.30.0",
    seen = { "^%[places%] take me to" } },
  { id = "placelearn", group = "Guild life", title = "It learns new places", how = "Talk to a flight master, innkeeper or trainer that isn't on the map yet, like in one of Forever's new zones. It's added for the whole guild.", changed = "1.30.0",
    seen = { "^%[places%] learned a" } },
  { id = "rep", group = "Guild life", title = "Faction reputation", how = "My character lists where you stand with each faction, and Members shows other people's. Guild life > Milestones: click Exalted with a faction, then any faction, to see who's furthest along.", changed = "1.30.0",
    seen = { "^%[standing%] %d+ factions read" }, err = { "standing" } },
  { id = "find", group = "Guild life", title = "Find anything", how = "Click Find anything at the top of the window, or right-click the shield. Type a guildie, something you want made, or \"mailbox\". Click a line or press Enter and it takes you there.", changed = "1.30.0",
    seen = { "^%[find%] picked" }, err = { "find " } },
  { id = "nameless", group = "Guild bank", title = "No gold from \"Someone\" twice", how = "Open the guild bank and its Money Log a few times. Guild bank > Gold log: nothing shows twice, and Gold givers has no Someone.", changed = "1.29.0", officer = true, err = { "MoneyLog.lua", "money" } },
  { id = "smalltip", group = "Crafting orders", title = "Tip less than a gold", how = "Order something and type 0.10 as the tip. Next to the box it says that's 10s, and the order on the Orders tab says tip 10s. Typing 10s does the same.", changed = "1.29.0", err = { "OrdersUI.lua" } },
  { id = "neworder", group = "Crafting orders", title = "New order shows everything", how = "Orders > New order. Find a crafter opens and says New order: click what you'd like made, with everything the guild can make under it. Scroll to the bottom and more keeps coming. Click one and the order window opens.", changed = "1.29.0",
    seen = { "^%[orders%] new order: picking" }, err = { "UI.lua" } },
  { id = "busydays", group = "Guild life", title = "Busy hours, one day at a time", how = "Open Guild life > Busy hours and click each day along the top. The bars change to that day only, and the line above says when it's busiest. All days also names the best evening.", changed = "1.30.0",
    seen = { "^%[busy%] days of the week from", "^%[busy%] told the guild" }, err = { "build busy", "refresh busy" } },
  { id = "busyhours", group = "Guild life", title = "Busy hours for everybody", how = "Open Guild life > Busy hours. A bar for every hour shows how many people are usually on, and this hour is green. Have someone who isn't an officer open it with you on: theirs fills in within about 15 seconds.", changed = "1.29.0",
    seen = { "^%[busy%] busy hours from", "^%[busy%] told the guild" }, err = { "build busy", "refresh busy" } },
  { id = "blackchat", group = "Officer suite", title = "Blacklisted people are marked in chat", how = "When someone on the blacklist talks in any chat, (Blacklisted) shows in red before their words. Only officers see it. The switch is on Officers > Blacklist.", changed = "1.29.0", officer = true,
    seen = { "^%[names%] marked someone" } },
  { id = "bankmove", group = "Guild bank", title = "Moving things around isn't taking and giving", how = "In the guild bank, take a stack out and put it back in another spot or tab. Wait a minute. Guild bank > Ledger doesn't list it. Take something out for real and it does.", changed = "1.29.0", officer = true,
    seen = { "^%[tabs%] item log: .* [1-9]%d* new" }, err = { "tabs" } },
  { id = "recpoints", group = "Officer suite", title = "Loot point changes are written down for good", how = "Raid tab, Adjust points: give someone 1 EP with a reason, then take it away. Officers > Activity, Loot points shows both, with before, after and your name.", changed = "1.29.0", officer = true,
    seen = { "^%[records%] points:" }, err = { "records" } },
  { id = "recgold", group = "Officer suite", title = "Gold out of the guild bank is written down for good", how = "Open the guild bank. Officers > Activity, Guild bank gold lists repairs, withdrawals and tabs from the Money Log. Fix who gets credit for a gift: that shows too.", changed = "1.29.0", officer = true,
    seen = { "^%[records%] gold:", "^%[records%] credit:" }, err = { "records gold" } },
  { id = "helpokay", group = "Guild life", title = "I'm okay now takes the pin off", how = "After a call for help, the one who asked clicks I'm okay now at the top right of Guild life > Help. The pin goes away for everyone and they get a line in chat.", changed = "1.29.0",
    seen = { "^%[help%] .* okay now" } },
  { id = "makers", group = "The guild", title = "Who can make this, on item tooltips", how = "Point at something a guildie can craft, in your bags, the auction house or a chat link. The tooltip ends with Can make this and their names, green if they're on.", changed = "1.29.0",
    seen = { "^%[makers%] added to an item tooltip" }, err = { "makers" } },
  { id = "notealts", group = "The guild", title = "Alts from the officer notes", how = "Put a main's full name in an alt's officer note (or guild note). Click the alt in Members or Officers > Roster: it says Alt of, and the main lists them under Alts.", changed = "1.30.0",
    seen = { "^%[alts%] %d+ alts known" } },
  { id = "mainnames", group = "The guild", title = "Whose alt is talking", how = "When someone's alt talks in guild chat, their main's name shows in grey before the words. Turn it off on My character.", changed = "1.29.0",
    seen = { "^%[names%] showing an alt's main" } },
  { id = "ping", group = "The guild", title = "Group ping", how = "Party up: click Test to see the box. Then have a guildie ask for a dungeon you fit in guild chat. The box comes up with a sound and says why it's for you. I'll come whispers them.", changed = "1.29.0",
    seen = { "^%[ping%] box: " }, err = { "ping", "CHAT_MSG_GUILD" } },
  { id = "pinghold", group = "The guild", title = "Group ping waits while you're busy", how = "Be in a fight or a dungeon when someone asks. Nothing pops up. When you're out, and they're still looking, it does.", changed = "1.29.0",
    seen = { "^%[ping%] held ", "^%[ping%] heard about " }, err = { "ping" } },
  { id = "findgroup", group = "The guild", title = "Find me a group", how = "Party up > Find me a group: pick a dungeon and who you need, then Ask the guild. It says it in guild chat once.", changed = "1.29.0",
    seen = { "^%[ping%] your own request" }, err = { "ping" } },
  { id = "groups", group = "Guild life", title = "Who's been playing together", how = "Run a dungeon with a guildie for at least ten minutes and leave. About a quarter hour later it's under Guild life > Groups, with who was there.", changed = "1.29.0",
    seen = { "^%[runs%] wrote down", "^%[runs%] .* is already written down" }, err = { "runs" } },
  { id = "likely", group = "Officer suite", title = "Probably together", how = "While two guildies are in the same dungeon, stay on for ten minutes. Guild life > Groups lists it with Probably in front.", changed = "1.29.0", officer = true,
    seen = { "^%[runs%] probably together" }, err = { "roster zones" } },
  { id = "locks", group = "Guild life", title = "Saved to raids", how = "After a raid, Guild life > Groups > Saved to raids shows who's saved and when it resets.", changed = "1.29.0",
    seen = { "^%[locks%] you're saved to" }, err = { "locks" } },
  { id = "asked", group = "Officer suite", title = "What people were doing when someone asked for a group", how = "Be on when someone asks for a group in guild chat, then upload. Officers' Quarters > Group requests on the website says where everyone near their level was.", changed = "1.29.0", officer = true,
    seen = { "^%[asked%] noted where" }, err = { "snapshot", "asked export" } },
}

local byId = {}
for i, t in ipairs(T.LIST) do t.order = i; byId[t.id] = t end

---------------------------------------------------------------------------
-- Versions: "1.5.10" is newer than "1.5.9"
---------------------------------------------------------------------------
local function Ver(v)
  local a, b, c = tostring(v or "0"):match("^(%d+)%.?(%d*)%.?(%d*)")
  return { tonumber(a) or 0, tonumber(b) or 0, tonumber(c) or 0 }
end
function T.Older(v1, v2) -- is v1 older than v2?
  local a, b = Ver(v1), Ver(v2)
  for i = 1, 3 do if a[i] ~= b[i] then return a[i] < b[i] end end
  return false
end

---------------------------------------------------------------------------
-- Saved results: LastWatchDB.tests[id] = { status, when, ver, who, auto, note }
--   status: "works", "seen", "broken", "error"
---------------------------------------------------------------------------
local function Store()
  ns.db.tests = ns.db.tests or {}
  return ns.db.tests
end

local function RecentLog(n)
  local log = (ns.db.debug and ns.db.debug.log) or {}
  local out = {}
  for i = math.max(1, #log - (n or 6) + 1), #log do out[#out + 1] = log[i] end
  return table.concat(out, "\n")
end

local function Set(id, status, note)
  local t = byId[id]
  if not t or not ns.db then return end
  local s = Store()
  local r = s[id]
  -- Automatic results never overwrite your own Works or Broken for the same version.
  if (status == "seen") and r and (r.status == "works" or r.status == "broken") and not T.Older(r.ver, ns.VERSION) then return end
  if status == "seen" and r and r.status == "seen" and r.ver == ns.VERSION then r.count = (r.count or 1) + 1; r.last = date("%Y-%m-%d %H:%M"); return end
  s[id] = { status = status, when = date("%Y-%m-%d %H:%M"), ver = ns.VERSION, who = ns.Me and ns.Me() or UnitName("player"),
            auto = (status == "seen" or status == "error") or nil, note = note, count = 1 }
  if T.Refresh then T.Refresh() end
end
T.Set = Set

-- What a test's state is right now, for showing.
function T.State(t)
  local r = Store()[t.id]
  if not r then return "untested" end
  if T.Older(r.ver, t.changed) then return "retest", r end
  return r.status, r
end

local LABEL = {
  untested = { "Not tested", 0.62, 0.62, 0.62 },
  retest = { "Retest", 1.0, 0.72, 0.25 },
  seen = { "Seen working", 0.45, 0.85, 0.45 },
  works = { "Works", 0.30, 1.0, 0.30 },
  broken = { "Broken", 1.0, 0.35, 0.35 },
  error = { "Error", 1.0, 0.35, 0.35 },
}
T.LABEL = LABEL

---------------------------------------------------------------------------
-- Watching the add-on's own log and errors
---------------------------------------------------------------------------
local function Watch(line)
  for _, t in ipairs(T.LIST) do
    if t.seen then
      for _, pat in ipairs(t.seen) do
        if line:find(pat) then Set(t.id, "seen"); break end
      end
    end
  end
end

local function WatchError(where, text)
  local hay = tostring(where) .. " " .. tostring(text)
  for _, t in ipairs(T.LIST) do
    if t.err then
      for _, key in ipairs(t.err) do
        if hay:find(key, 1, true) then Set(t.id, "error", (tostring(where) .. ": " .. tostring(text)):sub(1, 300)); break end
      end
    end
  end
end

-- Wrap the debugger's log and error functions (they're defined in Debug.lua, which loads first).
do
  local log, logError = ns.Log, ns.LogError
  if log then
    ns.Log = function(cat, ...)
      log(cat, ...)
      if not ns.db then return end
      local parts = {}
      for i = 1, select("#", ...) do parts[#parts + 1] = tostring((select(i, ...))) end
      pcall(Watch, "[" .. tostring(cat) .. "] " .. table.concat(parts, " "))
    end
  end
  if logError then
    ns.LogError = function(where, err)
      logError(where, err)
      if ns.db then pcall(WatchError, where, err) end
    end
  end
end

---------------------------------------------------------------------------
-- Counts and the report
---------------------------------------------------------------------------
function T.Counts()
  local c = { untested = 0, retest = 0, seen = 0, works = 0, broken = 0, error = 0 }
  for _, t in ipairs(T.LIST) do local s = T.State(t); c[s] = (c[s] or 0) + 1 end
  return c
end

function T.Report()
  local out = {}
  local c = T.Counts()
  out[#out + 1] = "TESTS (" .. (c.works + c.seen) .. " working, " .. (c.broken + c.error) .. " broken, " .. c.retest .. " to retest, " .. c.untested .. " not tested)"
  local group
  for _, t in ipairs(T.LIST) do
    if t.group ~= group then group = t.group; out[#out + 1] = "  " .. group end
    local s, r = T.State(t)
    local line = "    [" .. LABEL[s][1] .. "] " .. t.title .. " (changed " .. t.changed .. ")"
    if r then line = line .. " - " .. r.when .. " on " .. tostring(r.ver) .. (r.count and r.count > 1 and (", seen " .. r.count .. "x") or "") .. (r.who and (", " .. r.who) or "") end
    out[#out + 1] = line
    if r and r.note and (s == "broken" or s == "error") then out[#out + 1] = "      " .. tostring(r.note):gsub("\n", "\n      ") end
  end
  return table.concat(out, "\n")
end

-- Add the checklist to the Debug report, so the saved file and the report box carry it.
ns.OnReady(function()
  local D = ns.DebugLog
  if D and D.Report and not D.testsAdded then
    local base = D.Report
    D.Report = function() return base() .. "\n\n" .. T.Report() end
    D.testsAdded = true
  end
  Set("tests", "seen")
end)

---------------------------------------------------------------------------
-- The checklist window
---------------------------------------------------------------------------
local FILTERS = { { "all", "Showing: everything" }, { "todo", "Showing: still to test" }, { "bad", "Showing: broken" }, { "done", "Showing: working" } }
local filter = 1
local win

local function Wanted(t)
  local s = T.State(t)
  local f = FILTERS[filter][1]
  if f == "todo" then return s == "untested" or s == "retest" end
  if f == "bad" then return s == "broken" or s == "error" end
  if f == "done" then return s == "works" or s == "seen" end
  return true
end

local ROW_H = 54

local function MakeRow(parent, U)
  local r = CreateFrame("Frame", nil, parent)
  r:SetHeight(ROW_H)
  r.bg = r:CreateTexture(nil, "BACKGROUND")
  r.bg:SetAllPoints(); r.bg:SetColorTexture(1, 1, 1, 0.03)
  r.state = r:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  r.state:SetPoint("TOPLEFT", 8, -8); r.state:SetWidth(96); r.state:SetJustifyH("LEFT")
  r.title = r:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  r.title:SetPoint("TOPLEFT", 108, -7); r.title:SetPoint("RIGHT", -190, 0); r.title:SetJustifyH("LEFT"); r.title:SetWordWrap(false)
  r.how = r:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  r.how:SetPoint("TOPLEFT", r.title, "BOTTOMLEFT", 0, -4); r.how:SetPoint("RIGHT", -190, 0)
  r.how:SetJustifyH("LEFT"); r.how:SetJustifyV("TOP"); r.how:SetHeight(26)
  r.when = r:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  r.when:SetPoint("TOPLEFT", r.state, "BOTTOMLEFT", 0, -4); r.when:SetWidth(100); r.when:SetJustifyH("LEFT")
  r.ok = U.Button(r, "Works", 84, function() if r.test then Set(r.test.id, "works") end end)
  r.ok:SetPoint("RIGHT", -96, 0)
  r.ok.tip = "You tried it and it does what it should."
  r.bad = U.Button(r, "Broken", 84, function() if r.test then Set(r.test.id, "broken", RecentLog(6)) end end)
  r.bad:SetPoint("RIGHT", -6, 0)
  r.bad.tip = "It didn't work. The last few things the add-on did are saved with it, so Claude can see what happened."
  return r
end

local function Fill()
  if not win then return end
  local y, shown = 0, 0
  local isOfficer = ns.CanExport and ns.CanExport()
  local group
  for _, row in ipairs(win.rows) do row:Hide() end
  for _, h in ipairs(win.heads) do h:Hide() end
  local ri, hi = 0, 0
  for _, t in ipairs(T.LIST) do
    if Wanted(t) then
      if t.group ~= group then
        group = t.group
        hi = hi + 1
        local h = win.heads[hi]
        if not h then
          h = win.child:CreateFontString(nil, "OVERLAY", "GameFontNormal")
          h:SetJustifyH("LEFT")
          win.heads[hi] = h
        end
        h:ClearAllPoints(); h:SetPoint("TOPLEFT", 6, -y - 6)
        h:SetText(group); h:Show()
        y = y + 26
      end
      ri = ri + 1
      local r = win.rows[ri]
      if not r then r = MakeRow(win.child, ns.UI); win.rows[ri] = r end
      r:ClearAllPoints(); r:SetPoint("TOPLEFT", 0, -y); r:SetPoint("RIGHT", win.child, "RIGHT", 0, 0)
      r.test = t
      local s, rec = T.State(t)
      local L = LABEL[s]
      r.state:SetText(L[1]); r.state:SetTextColor(L[2], L[3], L[4])
      r.title:SetText(t.title .. (t.officer and "|cff9d9d9d  (officers)|r" or "") .. "|cff9d9d9d  ·  " .. t.changed .. "|r")
      local how = t.how
      if s == "retest" then how = "|cffffb840Changed in " .. t.changed .. " after it was tested on " .. tostring(rec and rec.ver) .. ".|r " .. how end
      if (s == "broken" or s == "error") and rec and rec.note and s == "error" then how = "|cffff6060" .. tostring(rec.note):gsub("\n.*", "") .. "|r" end
      r.how:SetText(how)
      r.when:SetText(rec and ((rec.auto and "auto · " or "") .. (rec.when or ""):sub(6)) or "")
      local dim = t.officer and not isOfficer
      r:SetAlpha(dim and 0.55 or 1)
      r:Show()
      y = y + ROW_H + 4
      shown = shown + 1
    end
  end
  if shown == 0 then
    hi = hi + 1
    local h = win.heads[hi] or win.child:CreateFontString(nil, "OVERLAY", "GameFontDisable")
    win.heads[hi] = h
    h:ClearAllPoints(); h:SetPoint("TOPLEFT", 6, -10); h:SetText("Nothing here."); h:Show()
    y = 40
  end
  win.child:SetHeight(math.max(y, 10))
  local c = T.Counts()
  win.sub:SetText("version " .. ns.VERSION .. "  ·  |cff4dd94d" .. (c.works + c.seen) .. " working|r  ·  |cffff6060" .. (c.broken + c.error) ..
    " broken|r  ·  |cffffb840" .. c.retest .. " to retest|r  ·  " .. c.untested .. " not tested")
  win.filterB.label:SetText(FILTERS[filter][2])
end
T.Refresh = function() if win and win:IsShown() then Fill() end end

local function MakeWindow()
  local U = ns.UI
  local f = CreateFrame("Frame", "LastWatchTestsFrame", UIParent, U.BT)
  f:SetSize(760, 600)
  f:SetPoint("CENTER")
  f:SetFrameStrata("DIALOG")
  f:SetToplevel(true)
  U.Skin(f, U.NAVY, U.GOLDC, 16)
  f:SetMovable(true); f:EnableMouse(true); f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", f.StartMoving); f:SetScript("OnDragStop", f.StopMovingOrSizing)
  f:SetClampedToScreen(true)
  tinsert(UISpecialFrames, "LastWatchTestsFrame")

  local crest = f:CreateTexture(nil, "ARTWORK")
  ns.SetCrest(crest)
  crest:SetSize(40, 40); crest:SetPoint("TOPLEFT", 18, -14)
  local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
  title:SetPoint("TOPLEFT", crest, "TOPRIGHT", 12, -2)
  title:SetTextColor(U.GOLDC[1], U.GOLDC[2], U.GOLDC[3])
  title:SetText("Test checklist")
  local sub = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  sub:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 1, -4)
  f.sub = sub
  local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
  close:SetPoint("TOPRIGHT", -6, -6)
  U.Divider(f, -68)

  local how = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  how:SetPoint("TOPLEFT", 22, -78); how:SetPoint("RIGHT", -22, 0)
  how:SetJustifyH("LEFT"); how:SetSpacing(2)
  how:SetText("Features mark themselves |cff73d973Seen working|r when the add-on sees them do their job, and |cffff6060Error|r if they fail. " ..
    "Click |cffd4af37Works|r or |cffd4af37Broken|r after you try one. Anything changed in a newer version goes back to |cffffb840Retest|r.")

  local panel = CreateFrame("Frame", nil, f, U.BT)
  panel:SetPoint("TOPLEFT", 18, -112); panel:SetPoint("BOTTOMRIGHT", -18, 58)
  U.Skin(panel, { 0, 0, 0, 0.55 }, U.GOLDC, 12)
  local scroll = CreateFrame("ScrollFrame", nil, panel, "UIPanelScrollFrameTemplate")
  scroll:SetPoint("TOPLEFT", 8, -8); scroll:SetPoint("BOTTOMRIGHT", -30, 8)
  local child = CreateFrame("Frame", nil, scroll)
  child:SetSize(680, 10)
  scroll:SetScrollChild(child)
  f.child, f.rows, f.heads = child, {}, {}

  local fb = U.Button(f, "", 220, function() filter = filter % #FILTERS + 1; Fill() end)
  fb:SetPoint("BOTTOMLEFT", 18, 18)
  fb.tip = "Click to switch between everything, what's still to test, what's broken, and what works."
  f.filterB = fb
  local rep = U.Button(f, "Report for Claude", 170, function() if ns.UI.ShowDebug then ns.UI.ShowDebug() end end)
  rep:SetPoint("BOTTOMRIGHT", -18, 18)
  rep.tip = "Opens the Debug report. The checklist is at the bottom of it, and it's saved in LastWatch-Guild.lua at every /reload."
  f:SetScript("OnShow", Fill)
  return f
end

function T.Show()
  if not ns.UI or not ns.UI.Button then return end
  win = win or MakeWindow()
  win:Show()
  Fill()
end

ns.Command("tests", "open the test checklist", T.Show)
