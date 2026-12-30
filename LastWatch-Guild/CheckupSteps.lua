-- Last Watch: its part of the add-on checkup (Checkup.lua runs it).
-- Every feature, tried one at a time. Nothing here posts in chat, invites, promotes, sets the message
-- of the day or touches mail: those only ever happen from your own clicks. The two steps that send
-- add-on messages to the guild (sharing your data, sharing the bank shelves) are marked server = true,
-- so the checkup spaces them out and waits for the send queue to empty first.

local _, ns = ...
local IsInGuild = ns.InGuild              -- Last Watch only (Core.lua)
local GetNumGuildMembers = ns.GuildCount   -- Last Watch only (Core.lua)
local CU = _G.DevVulxCheckup
if not CU then return end

local function Count(t) local n = 0; for _ in pairs(t or {}) do n = n + 1 end; return n end
local function Officer() return ns.IsOfficer and ns.IsOfficer() end
local function NotOfficer() return "SKIP", "officers only (this character isn't a Captain or above)" end

local function Steps()
  local S = {}
  local function Add(name, fn, opts)
    local st = { name = name, fn = fn }
    for k, v in pairs(opts or {}) do st[k] = v end
    S[#S + 1] = st
  end
  local U = ns.UI
  local wasOpen, wasTab

  -- Getting started
  Add("Saved data loaded", function()
    if not ns.db then return false, "LastWatchGuildDB isn't loaded" end
    return Count(ns.db.members) .. " characters known"
  end)
  Add("Your full name from the guild roster", function()
    if not IsInGuild() then return "SKIP", "not in a guild" end
    ns.LearnFullName()
    local me = ns.Me()
    if not me:find(" ") then return false, "only have the first name (" .. me .. "); the roster didn't match" end
    return me
  end)
  Add("Guild and rank", function()
    return tostring(ns.GuildName() or "no guild") .. ", officer " .. tostring(Officer()) .. ", can export " .. tostring(ns.CanExport())
  end)
  Add("Ask the server for the guild roster", function()
    if not IsInGuild() then return "SKIP", "not in a guild" end
    ns.RequestRoster()
  end, { server = true, wait = 3, check = function()
    local n = GetNumGuildMembers() or 0
    if n == 0 then return false, "the roster came back empty" end
    return true, n .. " members"
  end })
  Add("What the game lets add-ons do", function()
    local r = ns.DebugLog.RunChecks()
    return r.present .. " functions present, " .. #r.missing .. " missing, " .. #r.blockedEvents .. " events blocked"
  end)
  Add("Saving format (pack and unpack)", function()
    local sample = { name = "Pip Longname", level = 27, profs = { Alchemy = { skill = 104 } }, list = { 1, 2, 3 } }
    local back = ns.Serialize.Decode(ns.Serialize.Encode(sample))
    if type(back) ~= "table" or back.name ~= sample.name or back.level ~= 27 or not (back.profs and back.profs.Alchemy) then
      return false, "the data didn't come back the same"
    end
  end)
  Add("Website format (JSON)", function()
    local text = ns.Json.Encode({ a = 1, b = "x\"y", c = ns.Json.Array({ 1, 2 }) })
    if not (text:find('"a"') and text:find('%[')) then return false, "unexpected output: " .. text end
  end)

  -- Your character
  Add("Read your level, gear and professions", function()
    ns.Profile.UpdateAll()
    local r = ns.Profile.Mine()
    local gear = Count(r.gear)
    return "level " .. tostring(r.level) .. ", " .. gear .. " gear slots, " .. Count(r.profs) .. " professions"
  end)
  Add("Your characters and your main", function()
    local mine = ns.Profile.MyCharacters()
    return Count(mine) .. " characters on this account, main " .. tostring(ns.Profile.Main())
  end)
  Add("Stats", function()
    ns.Stats.Refresh()
    local r = ns.Profile.Mine()
    local rows = ns.Stats.Rows(r.stats)
    ns.Stats.Now(r)
    local src = {}
    for k, v in pairs(ns.Stats.sources or {}) do src[#src + 1] = k .. " " .. v end
    table.sort(src)
    return #rows .. " stat rows; " .. table.concat(src, "; ")
  end)
  Add("Game statistics (Statistics page)", function()
    local G = ns.GameStats
    local ok = G.Read()
    local r = ns.Profile.Mine()
    local n, money = 0, 0
    for id in pairs((r.stats and r.stats.game) or {}) do n = n + 1; if r.stats.gameMoney and r.stats.gameMoney[id] then money = money + 1 end end
    if not ok then return false, G.status end
    if n == 0 then return false, "the game listed its statistics but none had a number: " .. G.status end
    local sample = G.All(r.stats)[1]
    return n .. " statistics read, " .. money .. " of them gold" .. (sample and (" (first: " .. sample.label .. " = " .. sample.value .. ")") or "")
  end)
  Add("Character sheet (Strength, armor, crit...)", function()
    local v, miss = ns.Sheet.ReadNow()
    local n = 0
    for _ in pairs(v) do n = n + 1 end
    ns.Sheet.Read("checkup")
    if n == 0 then return false, "the game gave no character sheet numbers" end
    return n .. " numbers (Strength " .. tostring(v.str) .. ", Stamina " .. tostring(v.sta) .. ", armor " .. tostring(v.armor) .. ", health " .. tostring(v.hp) .. ")" ..
      (#miss > 0 and ("; couldn't read: " .. table.concat(miss, ", ")) or "") .. "; " .. ns.Sheet.status
  end)
  Add("Item details from the game", function()
    local name = ns.ItemInfo(6948)
    if not name then return false, "no name for the Hearthstone yet (the game may still be loading item data)" end
    return name
  end)

  -- The guild
  Add("Professions list for Find a crafter", function()
    local profs = U.KnownProfessions()
    return #profs .. " professions: " .. table.concat(profs, ", ")
  end)
  Add("Find a crafter search", function()
    local profs = U.KnownProfessions()
    if #profs == 0 then return "SKIP", "nobody's recipes are known yet" end
    local hits = U.Search("", profs[1])
    if #U.Search("", nil, true) < #hits then return false, "All professions lists less than one profession does" end
    local named = U.Search(((hits[1] and hits[1].recipe) or "xx"):sub(1, 4))
    return #hits .. " " .. profs[1] .. " recipes; searching a name found " .. #named
  end)
  Add("Members list", function() return #U.Roster() .. " rows" end)
  Add("Quiet inspect", function() return tostring(ns.Inspect.StatusFor(ns.Me()) or "nothing to report") end)
  Add("Share your data with the guild (one message)", function()
    if not IsInGuild() then return "SKIP", "not in a guild" end
    ns.Sync.BroadcastNow()
  end, { server = true, wait = 6, check = function()
    local left = ns.Comm.Pending()
    if left > 0 then return true, "sent; " .. left .. " pieces still going out, slowly on purpose" end
    return true, "sent"
  end })
  Add("Officer relay", function()
    if not Officer() then return NotOfficer() end
    local r = ns.Sync.relay or {}
    local who = ns.Announce.OfficersOnline()
    return "offered " .. (r.offered or 0) .. ", sent " .. (r.sent or 0) .. ", received " .. (r.got or 0) ..
      "; officers online with the add-on: " .. (#who > 0 and table.concat(who, ", ") or "none")
  end)

  -- Announcements
  Add("Who posts the guild notes", function()
    if not Officer() then return NotOfficer() end
    return "poster: " .. tostring(ns.Announce.Poster()) .. (ns.Announce.AmPoster() and " (you)" or "")
  end)
  Add("Posting order by guild rank", function()
    if not Officer() then return NotOfficer() end
    local names = {}
    for _, p in ipairs(ns.Announce.OrderList()) do names[#names + 1] = p.name .. " (" .. tostring(p.rank) .. (p.posting and ", posting" or "") .. ")" end
    return #names .. " officers: " .. table.concat(names, ", ", 1, math.min(6, #names))
  end)
  Add("Count the people in the guild", function()
    local need, people, goal, alts = ns.Announce.NeedPeople()
    if not people then return false, "the guild roster isn't loaded" end
    return people .. " people, " .. alts .. " alts not counted, goal " .. goal .. ": ad boxes " .. (need and "allowed" or "held off")
  end)
  Add("Match alts to their mains from the notes", function()
    local n, lost, t = 0, {}, 0
    for _ in pairs(ns.NoteAlts()) do n = n + 1 end
    for _, m in ipairs(ns.Officer.Roster()) do
      t = t + 1
      if (m.rank or ""):lower() == "alt" and not ns.MainOf(m.name) then lost[#lost + 1] = m.name end
    end
    if t == 0 then return false, "the guild roster isn't loaded" end
    return n .. " from the notes" .. (#lost > 0 and ("; Alt rank but no main named: " .. table.concat(lost, ", ")) or "; everyone with the Alt rank has a main")
  end)
  Add("Read the guild calendar", function()
    if not (C_Calendar and C_DateAndTime and C_DateAndTime.GetCurrentCalendarTime) then return "SKIP", "no calendar for add-ons" end
    local now = C_DateAndTime.GetCurrentCalendarTime()
    local before = ns.Announce.calendarHidden or 0
    local today = ns.Announce.ReadCalendar(0, now.monthDay)
    if not today then return "SKIP", "the calendar window is on another month" end
    local hidden = (ns.Announce.calendarHidden or 0) - before
    return #today .. " guild events today" .. (hidden > 0 and ("; " .. hidden .. " hidden by the game (left out)") or "")
  end)
  Add("Guild calendar for the website", function()
    if not ns.IsOfficer() then return NotOfficer() end
    ns.Calendar.Update("checkup")
    ns.Calendar.LookAtGuests(true)
    if not ns.Calendar.DB().last then return false, ns.Calendar.Status() end
    return ns.Calendar.Status()
  end)
  Add("Read the message of the day", function()
    local motd = ns.motd
    if motd == nil then return "SKIP", "the game hasn't sent it since this login" end
    local canSet = CanEditMOTD and CanEditMOTD()
    local d = ns.db.announce
    return "\"" .. motd:sub(1, 60) .. "\"; can set it: " .. tostring(canSet) ..
      ((d and d.motdByChat) and " (the game blocks add-ons, so Set it types /gmotd for you)" or "")
  end)

  -- The website
  Add("Build the website export", function()
    if not ns.CanExport() then return NotOfficer() end
    local text, total, withAddon = ns.Export.Build()
    return string.format("%.0f KB, %d members, %d with the add-on", #text / 1024, total or 0, withAddon or 0)
  end)
  Add("Save the website copy", function()
    if not ns.CanExport() then return NotOfficer() end
    if not ns.Export.SaveUpload("checkup") then return false, ns.db.uploadError or "roster not readable" end
  end)
  Add("Guild bank items", function()
    if not ns.Tabs.Supported() then return false, "the game doesn't give add-ons the guild bank's tabs" end
    if not ns.GuildBank.Real() then return "SKIP", "nobody has opened the guild bank with 1.28.0 yet" end
    local gb = ns.GuildBank.Export()
    return #gb.items .. " kinds of items for the website, " .. #gb.ledger .. " ledger entries, counted " .. tostring(gb.bankRead)
  end)
  Add("Guild bank character (Stashwise)", function()
    if ns.GuildBank.Real() then return "SKIP", "not used anymore: the items are in the real guild bank" end
    if not ns.GuildBank.API() then return "SKIP", "Stashwise isn't installed or is too old" end
    local key = ns.GuildBank.PickedKey()
    if not key then return "SKIP", "no guild bank character picked" end
    local gb = ns.GuildBank.Export()
    return tostring(key) .. ": " .. (gb and (#gb.items .. " kinds of items") or "nothing read yet")
  end)

  -- Guild bank
  Add("Guild bank shelves and requests", function()
    local s = ns.Bank.Shelves()
    return (s and (#(s.items or {}) .. " kinds of items on the shelves") or "no shelves yet") ..
      "; " .. Count(ns.Bank.All()) .. " requests, " .. ns.Bank.OpenCount(ns.Me()) .. " open of yours"
  end)
  Add("Ledger", function()
    local recent = ns.Ledger.Recent(5)
    local first = recent[1] and ns.Ledger.Describe(recent[1])
    return #recent .. " recent entries" .. (first and ("; newest: " .. tostring(first)) or "")
  end)
  Add("Guild bank gold and Money Log", function()
    local M = ns.Money
    if not (GetNumGuildBankMoneyTransactions and GetGuildBankMoneyTransaction and QueryGuildBankLog) then return false, "the game doesn't give add-ons the Money Log" end
    if not M.Known() then return "SKIP", "nobody has opened the guild bank with this version yet" end
    return ns.Ledger.MoneyText(M.Gold()) .. " in the bank, " .. #M.All() .. " log entries, " .. #M.Givers() .. " givers, read " .. date("%b %d %H:%M", M.DB().read)
  end)
  Add("Whisper windows the add-on can close", function()
    ns.Whispers._Windows("nobody")
    return "the game's setting is " .. tostring(GetCVar and GetCVar("whisperMode")) .. (_G.WIM and "; WIM is on" or "")
  end)
  Add("Share the bank shelves with the guild (one message)", function()
    if not Officer() then return NotOfficer() end
    if not ns.GuildBank.Real() and not ns.GuildBank.API() then return "SKIP", "nothing counted yet" end
    ns.Bank.ShareShelves("checkup")
  end, { server = true, wait = 4 })

  -- Crafting orders
  Add("Crafting orders", function()
    return Count(ns.Orders.All()) .. " orders, " .. ns.Orders.OpenCount(ns.Me()) .. " open of yours, " ..
      tostring(ns.Orders.WaitingOnMe() or 0) .. " waiting on you"
  end)
  Add("Your recipes for orders", function()
    local prof = next(ns.Profile.Mine().profs or {})
    if not prof then return "SKIP", "no professions on this character" end
    local mine = ns.Orders.MyRecipes(prof)
    return prof .. ": has it " .. tostring(ns.Orders.HasProf(prof)) .. ", " .. Count(mine) .. " recipes"
  end)
  Add("Who can make it, and what it takes", function()
    for _, r in pairs(ns.db.members) do
      for prof, p in pairs(r.profs or {}) do
        local recipe = next(p.recipes or {})
        if recipe then
          local crafters = ns.Orders.CraftersFor(recipe, prof)
          local needs = ns.Orders.Needs(recipe, prof, 1)
          ns.Orders.ItemFor(recipe, prof)
          return recipe .. ": " .. #crafters .. " crafters, " .. (needs and (#needs .. " materials") or "materials not shared yet")
        end
      end
    end
    return "SKIP", "nobody's recipes are known yet"
  end)

  -- Raids
  Add("Your raid standing", function()
    local ep, gp = ns.Raid.Mine()
    local me = ns.Me()
    return "EP " .. tostring(ep or 0) .. ", GP " .. tostring(gp or 0) .. ", priority " .. string.format("%.2f", ns.Raid.Priority(me) or 0) ..
      ", role " .. tostring(ns.Raid.Role(me)) .. ", raid running " .. tostring(ns.Raid.Current() ~= nil)
  end)

  -- Officer tools
  Add("Officer tools: roster, ranks and trials", function()
    if not Officer() then return NotOfficer() end
    local O = ns.Officer
    local sug, n = O.Suggestions() or {}, 0
    for _, list in pairs(sug) do if type(list) == "table" then n = n + #list end end
    return #O.Roster() .. " on the roster, " .. n .. " rank suggestions and flags, attendance " ..
      tostring(O.Attendance(ns.Me())) .. ", notes visible " .. tostring(O.CanSeeNotes())
  end)
  Add("Officer tools: donations, activity, summary", function()
    if not Officer() then return NotOfficer() end
    local O = ns.Officer
    O.PlayByHour()
    return "bank fund " .. tostring(O.Money(O.BankFund())) .. ", " .. #(O.DigestItems() or {}) .. " summary items"
  end)

  Add("Officer tools: officer notes", function()
    if not Officer() then return NotOfficer() end
    return #ns.OfficerNotes.List() .. " notes, posting: " .. tostring(ns.OfficerNotes.Poster())
  end)
  Add("Officer tools: blacklist", function()
    if not Officer() then return NotOfficer() end
    return #ns.Blacklist.List() .. " on the list, " .. #ns.Blacklist.InGuild() .. " of them in the guild"
  end)

  Add("Officer tools: permanent record", function()
    if not Officer() then return NotOfficer() end
    local R = ns.Records
    local lines = R._Lines()
    R.For(ns.Me())
    return R.Count() .. " entries, " .. #R.Unsaid() .. " to say in officer chat, posting: " .. tostring(R.Poster()) ..
      ", event log " .. (GetNumGuildEvents and (tostring(GetNumGuildEvents()) .. " lines") or "NOT AVAILABLE") .. ", " .. #lines .. " game lines known"
  end)

  Add("Officer tools: who left while you were away", function()
    if not Officer() then return NotOfficer() end
    return ns.Records.LeftStatus()
  end)

  -- Every window and tab
  Add("Main window opens", function()
    local f = _G.LastWatchFrame
    wasOpen = f and f:IsShown()
    if not wasOpen then ns.ToggleWindow() end
    if not (_G.LastWatchFrame and _G.LastWatchFrame:IsShown()) then return false, "it didn't open" end
  end, { wait = 0.3 })
  local tabs = { "Find a crafter", "Members", "My character", "Raid", "Officers", "Orders", "Guild bank", "Rules" }
  for i, label in ipairs(tabs) do
    Add("Tab: " .. label, function() U.ShowTab(i) end, { wait = 0.4 })
  end
  for i, label in pairs({ "Roster", "Ranks & trials", "Donations", "Activity", "Announcements", [7] = "Blacklist" }) do
    Add("Officers tab: " .. label, function()
      if not Officer() then return NotOfficer() end
      U.ShowTab(5); U.OfficerSection(i)
    end, { wait = 0.4 })
  end
  Add("Test checklist window", function()
    ns.Tests.Show()
    local c = ns.Tests.Counts()
    if _G.LastWatchTestsFrame then _G.LastWatchTestsFrame:Hide() end
    return (c.works + c.seen) .. " working, " .. (c.broken + c.error) .. " broken, " .. c.untested .. " not tested yet"
  end, { wait = 0.3 })
  Add("Compare window", function()
    local other
    for name in pairs(ns.db.members) do if name ~= ns.Me() and ns.Sync.InGuild(name) then other = name; break end end
    if not other then return "SKIP", "no other member's data yet" end
    U.ShowCompare(other)
    if _G.LastWatchCompareFrame then _G.LastWatchCompareFrame:Hide() end
    return "with " .. other
  end, { wait = 0.3 })
  Add("Detailed debug report builds", function() return #ns.DebugLog.Report() .. " characters" end)
  Add("Main window back the way it was", function()
    U.ShowTab(1)
    if not wasOpen and _G.LastWatchFrame then _G.LastWatchFrame:Hide() end
  end)
  Add("Send queue empty at the end", function()
    local n = ns.Comm.Pending()
    if n > 0 then return true, n .. " pieces still going out (normal right after sharing)" end
  end, { wait = 1 })
  -- 1.29.0. Nothing here is posted, whispered or sent.
  Add("Your spot on the map", function()
    local m, x, y = ns.GuildMap.Where()
    if not m then return "SKIP", tostring(x) end
    return (ns.GuildMap.MapName(m) or ("map " .. m)) .. " " .. math.floor(x / 100) .. ", " .. math.floor(y / 100)
  end)
  Add("The layer on the world map", function()
    if not ns.GuildMap.Build() then return false, "the world map isn't there to draw on" end
    ns.GuildMap.Draw()
    return (ns.GuildMap.drawn or 0) .. " icons drawn"
  end)
  Add("Horde kills on the map", function()
    if ns.Kills.HonorName("Grukk Skullsplitter dies, honorable kill Rank: Scout (Estimated Honor Points: 12)") ~= "Grukk Skullsplitter" then return false, "it didn't read the honorable kill line" end
    if not ns.Kills.button then return false, "the skull button isn't on the map" end
    return ns.Kills.Status()
  end)
  Add("Places on the map", function()
    if not ns.Places.button then return false, "the signpost isn't on the map" end
    if #ns.Places.All() < 1000 then return false, "only " .. #ns.Places.All() .. " places loaded" end
    local p, far = ns.Places.Nearest(function(p) return p.kind == "flight" and ns.Places.Fits(p, true) end)
    return ns.Places.Status() .. (p and (", nearest flight master: " .. p.name .. ", " .. far .. " yards") or (", nearest: " .. tostring(far)))
  end)
  Add("Zone levels on the map", function()
    if not ns.ZoneLevels.Build() then return false, "couldn't find the zone name at the top of the map" end
    if ns.ZoneLevels.For("Wetlands") ~= "Level 20 to 30" then return false, "Wetlands came back wrong" end
    return ns.ZoneLevels.Status()
  end)
  Add("Reputation", function()
    local _, n = ns.Standing.Read()
    if n == 0 then return false, "the game didn't list any factions" end
    return n .. " factions read"
  end)
  Add("Find anything", function()
    local n = select(2, ns.Find.Look("mailbox"))
    if n < 1 then return false, "it couldn't find a mailbox" end
    return n .. " answers for mailbox"
  end)
  Add("Busy hours", function()
    local h, total = ns.BusyHours.Unpack((ns.BusyHours.Pack()))
    ns.BusyHours.Hours()
    if select(2, ns.BusyHours.Pack()) ~= total then return false, "what it would send doesn't read back the same" end
    local text, week = ns.BusyHours.PackWeek()
    if select(2, ns.BusyHours.Unpack(text, 167)) ~= week then return false, "the days of the week don't read back the same" end
    for d = 0, 6 do ns.BusyHours.Day(d) end
    ns.BusyHours.BestEvening()
    return ns.BusyHours.Status()
  end)
  Add("Understanding a group request", function()
    local r = ns.Reader.Read("anyone wanan tnak stocks for me", 25)
    if not r or r.d ~= "The Stockade" or not r.needs.tank then return false, "it didn't recognize a request it should" end
    if ns.Reader.Read("we will always need tanks", 25) then return false, "it took ordinary chat for a request" end
    return "reads requests, leaves chat alone"
  end)
  Add("Group ping box", function()
    if not ns.Ping.Busy() then ns.Ping.Test(); if LastWatchPingFrame then LastWatchPingFrame:Hide() end return "opened and closed" end
    return "SKIP", "you're " .. ns.Ping.Busy()
  end)
  Add("Who can make this", function()
    ns.ChatNames.Forget()
    for _, r in pairs(ns.db.members) do
      for _, p in pairs(r.profs or {}) do
        for name, item in pairs(p.recipes or {}) do
          if type(item) == "number" and item > 0 and ns.Sync.InGuild(r.name or "") then return name .. ": " .. #ns.ChatNames.Makers(item) .. " can make it" end
        end
      end
    end
    return "SKIP", "nobody's recipes are known yet"
  end)
  Add("Level and class in chat", function() ns.ChatNames.LevelFor(ns.Me()); ns.ChatNames.ClassFor(ns.Me()); return ns.ChatNames.LevelStatus() end)
  Add("Dungeon guide", function() for _, d in ipairs(ns.Dungeons.All()) do ns.Dungeons.Drops(d.name) end; return ns.Dungeons.Status() end)
  Add("Upgrades", function() local l, wait = ns.Upgrades.List(); return #l .. " found, " .. (wait and "still looking some up, " or "") .. ns.Upgrades.Status() end)
  Add("Faire and reps", function() ns.Needs._FaireRows(); ns.Needs._RepRows(); ns.Needs.Spare(); ns.Needs.ForExport(ns.Json); return ns.Needs.Status() end)
  Add("Camp helper", function() return ns.Camp.Status() end)
  Add("Where to go tonight", function() if not ns.Tonight.Has() then return "SKIP", ns.Tonight.Status() end return ns.Tonight.Status() end)
  Add("Class trainer", function() ns.Trainer.Lines(); return ns.Trainer.Status() end)
  Add("Flight times", function() return ns.Flights.Status() end)
  Add("Notes left in the world", function() ns.LeftNotes._Look(); return ns.LeftNotes.Status() end)
  Add("Info bar", function()
    local n = 0
    for _, p in ipairs(ns.InfoBar.PARTS) do p[3](); n = n + 1 end
    return n .. " things read, " .. (ns.InfoBar.On() and "on" or "off")
  end)
  Add("Class and level at the cursor", function()
    if not ns.CursorInfo.Read("target") and UnitExists("target") and not UnitIsUnit("target", "player") then return false, "the game gave no level or class for your target" end
    return ns.CursorInfo.Status()
  end)
  Add("Guild bank repairs", function() return ns.BankRepair.Status() end)
  Add("Settings page", function() local n = 0; for _, p in ipairs(ns.Helpers._Parts()) do for _, it in ipairs(p[2]) do it[2](); n = n + 1 end end; return n .. " switches, helpers: " .. ns.Helpers.Status() end)
  Add("What a run brings", function() local n = 0; for _, o in ipairs(ns.Runs.List()) do ns.Runs.Brings(o); ns.Runs.Groups(o); n = n + 1 end; return n .. " runs looked at" end)
  Add("Raid Leader and Eastern time", function() local e = ns.Eastern(); return "Raid Leader " .. tostring(ns.Trust.RaidLeader()) .. ", you may change points: " .. tostring(ns.MayRun()) .. (", Eastern %s %d:%02d"):format(e.day, e.h, e.m) end)
  Add("Errors from other people", function() ns.ErrorShare.List(); return ns.ErrorShare.Status() end)
  Add("Catching up", function() return ns.CatchUp.Status() end)
  Add("Your character in parts", function()
    local r = ns.Profile.Mine()
    local back = ns.Sync._Join(ns.Sync._Split(r))
    for _, k in ipairs({ "gear", "gearInfo", "profs", "stats", "sheet", "rep" }) do
      if r[k] and ns.Serialize.Encode(r[k]) ~= ns.Serialize.Encode(back[k]) and next(r[k]) then return false, k .. " didn't come back the same" end
    end
    return "every part comes back the same"
  end)
  Add("Groups that played together", function() return #ns.Together.Runs() .. " runs, " .. #ns.Together.Locks() .. " raids with someone saved" end)
  return S
end

CU.Register({
  id = "LastWatch", title = "Last Watch Guild", order = 1, addon = "LastWatch-Guild", logsUncaught = true,
  version = function() return ns.VERSION end,
  steps = Steps,
  store = function() if not ns.db then return nil end ns.db.checkup = ns.db.checkup or {}; return ns.db.checkup end,
  errorMark = function() return ns.DebugLog.serial or 0 end,
  errorsSince = function(mark)
    local out = {}
    for _, e in ipairs(ns.DebugLog.recent or {}) do if e.n > mark then out[#out + 1] = e.text end end
    return out
  end,
  busy = function()
    local n = ns.Comm and ns.Comm.Pending() or 0
    if n > 0 then return true, n .. " add-on message pieces waiting" end
  end,
  report = function() return ns.DebugLog.Report() end,
  onDone = function(e)
    ns.Log("checkup", string.format("finished: %d checks, %d OK, %d problems, %d skipped", e.total, e.ok, e.fail + e.error + e.blocked, e.skip))
  end,
  -- 1.12.22: no Test all button on pop-ups or other windows ; it lives in the main window and Officers > Tests.
  frames = {},
})
