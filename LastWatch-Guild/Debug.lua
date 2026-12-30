-- Last Watch: the debugger.
-- Always running, very light. It keeps:
--   * every add-on error, with where it happened and how many times
--   * a running log of what the add-on did (last 400 lines)
--   * a check of which game features WoW Forever gives add-ons, including the ones later steps need
-- All of it is saved in LastWatch-Guild.lua (WTF\Account\<account>\SavedVariables) whenever you log out or
-- /reload, so the whole report can be sent as that one file. The Debug window shows it in game too.

local ADDON, ns = ...
local D = {}
ns.DebugLog = D

local MAX_LOG, MAX_ERRORS = 400, 60
local function Store()
  ns.db.debug = ns.db.debug or {}
  local s = ns.db.debug
  s.log = s.log or {}; s.errors = s.errors or {}
  return s
end

local function Stamp() return date("%m-%d %H:%M:%S") end

-- ns.Log("inspect", "asked for Pip's gear")
function ns.Log(cat, ...)
  if not ns.db then return end
  local parts = {}
  for i = 1, select("#", ...) do parts[#parts + 1] = tostring((select(i, ...))) end
  local line = Stamp() .. " [" .. tostring(cat) .. "] " .. table.concat(parts, " ")
  local log = Store().log
  log[#log + 1] = line
  do local R = _G.DevVulxErrors; if R and R.Note then pcall(R.Note, "LastWatch-Guild", line) end end
  if #log > MAX_LOG then table.remove(log, 1) end
  if ns.db.settings and ns.db.settings.debug then DEFAULT_CHAT_FRAME:AddMessage("|cff888888LW " .. line .. "|r") end
end

-- Every error gets a number, so the add-on checkup can tell which errors happened during each of its steps.
D.serial, D.recent = 0, {}

-- Record an error once, counting repeats.
function ns.LogError(where, err)
  do local R = _G.DevVulxErrors; if R and R.Caught then pcall(R.Caught, "LastWatch-Guild", "[" .. tostring(where) .. "] " .. tostring(err)) end end
  if not ns.db then return end
  local text = tostring(err)
  D.serial = D.serial + 1
  D.recent[#D.recent + 1] = { n = D.serial, text = "[" .. tostring(where) .. "] " .. text }
  if #D.recent > 40 then table.remove(D.recent, 1) end
  local errors = Store().errors
  for _, e in ipairs(errors) do
    if e.text == text then e.count = (e.count or 1) + 1; e.last = Stamp(); return end
  end
  errors[#errors + 1] = { where = tostring(where), text = text, first = Stamp(), last = Stamp(), count = 1,
                          v = ns.VERSION, stack = debugstack and debugstack(3, 6, 0) or nil }
  if #errors > MAX_ERRORS then table.remove(errors, 1) end
  ns.Log("error", where, text)
end

-- Run fn safely; if it breaks, the error is recorded instead of lost.
function ns.Safe(where, fn, ...)
  local ok, a, b, c = pcall(fn, ...)
  if not ok then ns.LogError(where, a); return nil end
  return a, b, c
end

-- Catch errors from our files that slip past everything else (button clicks, game callbacks).
do
  local old = geterrorhandler and geterrorhandler()
  if old and seterrorhandler then
    seterrorhandler(function(msg, ...)
      -- 1.30.0: the folder has been LastWatch-Guild since 1.13.0, and this still looked for the old one, so it missed them all.
      if type(msg) == "string" and msg:find("AddOns[/\\]LastWatch%-Guild[/\\]") then pcall(ns.LogError, "uncaught", msg) end
      return old(msg, ...)
    end)
  end
end

---------------------------------------------------------------------------
-- What the game lets add-ons do. Checked at login and when you click Run checks.
---------------------------------------------------------------------------
local function Has(path)
  local t = _G
  for part in path:gmatch("[^%.]+") do
    if type(t) ~= "table" then return false end
    t = t[part]
  end
  return t ~= nil
end

-- Functions this step uses, and ones later steps (stats, announcements, raids, officer tools) will need.
local FUNCTIONS = {
  "C_Item.GetItemInfo", "GetItemInfo", "GetInventoryItemLink", "C_TradeSkillUI.GetAllRecipeIDs", "C_TradeSkillUI.GetRecipeInfo",
  "C_TradeSkillUI.GetBaseProfessionInfo", "C_TradeSkillUI.GetChildProfessionInfo", "C_TradeSkillUI.OpenTradeSkill",
  "C_TradeSkillUI.GetRecipeOutputItemData", "GetTradeSkillLine", "GetNumTradeSkills", "GetCraftInfo",
  "GetProfessions", "GetProfessionInfo", "GetNumSkillLines", "NotifyInspect", "CanInspect", "ClearInspectPlayer",
  "C_ChatInfo.SendAddonMessage", "C_ChatInfo.RegisterAddonMessagePrefix", "SendChatMessage", "C_ChatInfo.SendChatMessage",
  "C_GuildInfo.GuildRoster", "C_GuildInfo.CanViewOfficerNote", "C_GuildInfo.CanEditOfficerNote", "C_GuildInfo.SetMOTD",
  "GuildSetMOTD", "GetGuildRosterMOTD", "CanEditMOTD", "GuildRosterSetOfficerNote", "GuildRosterSetPublicNote",
  "GuildInvite", "C_GuildInfo.Invite", "GuildPromote", "GuildDemote", "GuildUninvite", "C_GuildInfo.RemoveFromGuild",
  "GetGuildRosterLastOnline", "GetGuildBankTransaction", "GetNumGuildBankTransactions", "GetGuildBankMoneyTransaction",
  "GetNumGuildBankMoneyTransactions", "GetGuildBankMoney", "GetNumGuildBankTabs", "GetGuildBankTabInfo", "QueryGuildBankTab", "GetGuildBankItemInfo", "GetGuildBankItemLink", "QueryGuildBankLog", "FCF_Close", "QueryGuildEventLog", "GetNumGuildEvents", "GetGuildEventInfo", "GetServerTime", "C_GuildInfo.SetNote",
  "C_Calendar.OpenCalendar", "C_Calendar.GetNumDayEvents", "C_Calendar.GetDayEvent", "C_Calendar.OpenEvent", "C_Calendar.GetNumInvites", "C_Calendar.EventGetInvite", "C_Calendar.CloseEvent", "C_DateAndTime.GetCurrentCalendarTime",
  "CombatLogGetCurrentEventInfo", "C_CombatLog.GetCurrentEventInfo", "issecretvalue", "GetStatistic", "GetComparisonStatistic",
  "ChatFrameUtil.AddMessageEventFilter", "ChatFrame_AddMessageEventFilter", "TooltipDataProcessor.AddTooltipPostCall", "C_Map.GetWorldPosFromMapPos", "C_Map.GetMapPosFromWorldPos",
  "C_Map.GetMapInfo", "OpenWorldMap", "GetInstanceInfo", "GetNumSavedInstances", "GetSavedInstanceInfo", "RequestRaidInfo", "UnitIsAFK", "C_PartyInfo.InviteUnit",
  "UnitPosition", "C_Map.GetBestMapForUnit", "C_Map.GetPlayerMapPosition", "IsFlying", "UnitOnTaxi", "IsMounted", "IsSwimming",
  "GetNumGroupMembers", "IsInRaid", "GetRaidRosterInfo", "C_PartyInfo.GetLootMethod", "GetLootMethod", "GetMasterLootCandidate",
  "C_LootHistory.GetItem", "GetLootSlotLink", "C_TooltipInfo.GetHyperlink", "GetTargetTradeMoney", "GetTradeTargetItemInfo", "GetTradeTargetItemLink", "C_GuildInfo.Promote", "GuildPromote", "GuildControlGetNumRanks", "GetGuildRosterMOTD", "C_Item.GetItemCount", "C_Item.GetItemIconByID", "UnitResistance", "C_Item.GetItemInfoInstant", "SendChatMessage", "C_ChatInfo.SendChatMessage", "IsInInstance", "GetInstanceInfo", "C_EncounterJournal.GetEncounterInfo",
  -- Character sheet (1.20.0)
  "UnitStat", "UnitArmor", "UnitHealthMax", "UnitPowerMax", "UnitPowerType", "GetManaRegen", "UnitDamage", "UnitAttackSpeed",
  "UnitAttackPower", "UnitRangedAttackPower", "GetHitModifier", "GetCritChance", "GetRangedCritChance", "GetSpellBonusDamage",
  "GetSpellBonusHealing", "GetSpellHitModifier", "GetSpellCritChance", "UnitDefense", "GetDodgeChance", "GetParryChance",
  "GetBlockChance", "GetShapeshiftForm", "UnitCharacterPoints", "C_UnitAuras.GetAuraDataByIndex", "UnitBuff",
  "GetMoney", "GetPVPLifetimeStats", "GetQuestsCompleted", "C_QuestLog.GetAllCompletedQuestIDs", "RequestTimePlayed",
  "CopyToClipboard", "C_AddOns.GetAddOnMetadata", "UnitGUID", "GetPlayerInfoByGUID", "UnitSex", "UnitRace", "UnitIsInMyGuild", "CheckInteractDistance",
  -- Crafting orders (1.6.0)
  "MailFrameTab_OnClick", "SendMailNameEditBox", "SendMailSubjectEditBox", "ClickSendMailItemButton",
  "C_Container.PickupContainerItem", "C_Container.GetContainerItemID", "C_Container.GetContainerNumSlots", "ChatFrame_SendTell", "C_Item.GetItemIconByID",
}

-- Events this step uses, and ones later steps will need. Some may be blocked for add-ons in WoW Forever.
local EVENTS = {
  "TRADE_SKILL_SHOW", "TRADE_SKILL_LIST_UPDATE", "INSPECT_READY", "GUILD_ROSTER_UPDATE", "CHAT_MSG_ADDON",
  "GET_ITEM_INFO_RECEIVED", "PLAYER_EQUIPMENT_CHANGED", "SKILL_LINES_CHANGED",
  "PLAYER_DEAD", "CHAT_MSG_COMBAT_HONOR_GAIN", "CHAT_MSG_LOOT", "CHAT_MSG_MONEY",
  "QUEST_TURNED_IN", "TAXIMAP_OPENED", "PLAYER_CONTROL_LOST", "PLAYER_CONTROL_GAINED", "DUEL_FINISHED",
  "ENCOUNTER_START", "ENCOUNTER_END", "BOSS_KILL", "LOOT_OPENED", "TRADE_SHOW", "TRADE_ACCEPT_UPDATE", "UI_INFO_MESSAGE", "START_LOOT_ROLL", "GROUP_ROSTER_UPDATE",
  "GUILD_MOTD", "PARTY_KILL", "CHAT_MSG_COMBAT_HONOR_GAIN", "CALENDAR_UPDATE_EVENT_LIST", "CALENDAR_UPDATE_GUILD_EVENTS", "CALENDAR_OPEN_EVENT", "GUILDBANKLOG_UPDATE", "GUILDBANKBAGSLOTS_CHANGED", "TRADE_ACCEPT_UPDATE", "TRADE_MONEY_CHANGED", "GUILD_EVENT_LOG_UPDATE",
  "CHAT_MSG_GUILD", "CHAT_MSG_OFFICER", "UPDATE_INSTANCE_INFO",
  "CHAT_MSG_SYSTEM", "TIME_PLAYED_MSG", "UNIT_SPELLCAST_SUCCEEDED", "PLAYER_LEVEL_UP", "CHARACTER_POINTS_CHANGED", "UPDATE_SHAPESHIFT_FORM", "PLAYER_REGEN_ENABLED", "MAIL_SHOW", "MAIL_CLOSED", "BAG_UPDATE_DELAYED",
}

function D.RunChecks()
  local r = { when = date("%Y-%m-%d %H:%M:%S"), version = ns.VERSION }
  if GetBuildInfo then
    local v, build, d, toc = GetBuildInfo()
    r.game = tostring(v) .. " build " .. tostring(build) .. " (" .. tostring(d) .. ") interface " .. tostring(toc)
  end
  r.missing, r.present = {}, 0
  for _, f in ipairs(FUNCTIONS) do
    if Has(f) then r.present = r.present + 1 else r.missing[#r.missing + 1] = f end
  end
  r.blockedEvents = {}
  local probe = CreateFrame("Frame")
  for _, e in ipairs(EVENTS) do
    local ok, err = pcall(probe.RegisterEvent, probe, e)
    if not ok then r.blockedEvents[#r.blockedEvents + 1] = e .. ": " .. tostring(err) end
  end
  probe:UnregisterAllEvents()

  -- A few live readings that tell us how WoW Forever behaves.
  local facts = {}
  local function Fact(label, fn) local ok, v = pcall(fn); facts[#facts + 1] = label .. " = " .. (ok and tostring(v) or ("error: " .. tostring(v))) end
  Fact("UnitName(player)", function() return UnitName("player") end)
  Fact("full name on roster", function() return ns.Me() end)
  Fact("in guild / officer / can export", function() return tostring(IsInGuild()) .. " (Last Watch: " .. tostring(ns.InGuild()) .. ") / " .. tostring(ns.IsOfficer()) .. " / " .. tostring(ns.CanExport()) end)
  Fact("roster size", function() return GetNumGuildMembers() end)
  Fact("officer relay (offers / records sent / received)", function()
    local r = ns.Sync and ns.Sync.relay
    local who = ns.Announce and ns.Announce.OfficersOnline and table.concat(ns.Announce.OfficersOnline(), ", ") or "?"
    return r and (r.offered .. " / " .. r.sent .. " / " .. r.got .. "; officers online with the add-on: " .. (who ~= "" and who or "none")) or "not loaded"
  end)
  Fact("roster row 1 field 17 (id)", function() local t = { GetGuildRosterInfo(1) }; return type(t[17]) .. ":" .. tostring(t[17]) end)
  Fact("race and gender from an ID", function()
    local t = { GetGuildRosterInfo(1) }
    if not GetPlayerInfoByGUID then return "GetPlayerInfoByGUID is missing" end
    if type(t[17]) ~= "string" then return "no ID to ask with" end
    local _, _, race, _, sex = GetPlayerInfoByGUID(t[17])
    return tostring(race) .. " / " .. tostring(sex)
  end)
  Fact("race and gender known", function() local k = ns.Looks; return k.known .. " of " .. k.total .. " (no ID: " .. k.noId .. ", not seen yet: " .. k.unseen .. ")" end)
  Fact("roster row 1 field 11 (class)", function() local t = { GetGuildRosterInfo(1) }; return tostring(t[11]) end)
  Fact("UnitGUID(player)", function() return UnitGUID("player") end)
  Fact("professions", function()
    local out = {}
    if GetProfessions then for _, i in ipairs({ GetProfessions() }) do local n, _, s, m = GetProfessionInfo(i); out[#out + 1] = tostring(n) .. " " .. tostring(s) .. "/" .. tostring(m) end end
    return table.concat(out, ", ")
  end)
  Fact("UnitPosition(player)", function() local y, x, z, map = UnitPosition("player"); return tostring(x) .. "," .. tostring(y) .. " map " .. tostring(map) end)
  Fact("issecretvalue exists", function() return issecretvalue ~= nil end)
  Fact("message of the day heard from the game", function() return ns.motd ~= nil end)
  Fact("can edit MOTD", function() return CanEditMOTD and CanEditMOTD() end)
  Fact("in instance", function() return IsInInstance() end)
  -- 1.29.0
  Fact("your spot on the map", function() local m, x, y = ns.GuildMap.Where(); return m and (m .. ": " .. x .. "," .. y) or ("none: " .. tostring(x)) end)
  Fact("guildies on the map", function()
    local n, h = 0, #ns.GuildMap.calls
    for _ in pairs(ns.GuildMap.people) do n = n + 1 end
    return n .. " known, " .. ns.GuildMap.sentCount .. " spots sent, " .. ns.GuildMap.gotCount .. " heard, " .. ns.Comm.Pending() .. " messages waiting, " .. ns.Comm.stats.held .. " held back (" .. tostring(ns.Comm.stats.last) .. "), " .. tostring(ns.GuildMap.drawn or 0) .. " icons drawn last, map layer " .. (ns.GuildMap.layer and "ready" or "missing") .. ", help calls " .. h
  end)
  Fact("Horde kills", function() return ns.Kills.Status() end)
  Fact("Reputation", function() return ns.Standing.Status() end)
  Fact("Dungeon drops", function() return ns.Dungeons.Status() end)
  Fact("Tonight", function() return ns.Tonight.Status() end)
  Fact("Upgrades", function() return ns.Upgrades.Status() end)
  Fact("Faire and reps", function() return ns.Needs.Status() end)
  Fact("Camp", function() return ns.Camp.Status() end)
  Fact("Class trainer", function() return ns.Trainer.Status() end)
  Fact("Flight times", function() return ns.Flights.Status() end)
  Fact("Notes left in the world", function() return ns.LeftNotes.Status() end)
  Fact("Guild bank repairs", function() return ns.BankRepair.Status() end)
  Fact("Class and level at the cursor", function() return ns.CursorInfo.Status() end)
  Fact("Small helpers", function() return ns.Helpers.Status() end)
  Fact("Raid Leader / may change points", function() return tostring(ns.Trust.RaidLeader()) .. " / " .. tostring(ns.MayRun()) end)
  Fact("Places on the map", function() return ns.Places.Status() end)
  Fact("your zone on the roster", function() local r = ns.Announce.Roster()[ns.Me()]; return r and tostring(r.zone) end)
  Fact("group pings", function()
    local n = 0
    for _ in pairs(ns.Ping.open) do n = n + 1 end
    return ns.Ping.Mode() .. ", " .. n .. " open, " .. ns.Ping.stats.boxes .. " boxes, " .. ns.Ping.stats.lines .. " lines, " .. ns.Ping.stats.held .. " held, " .. (ns.Ping.hidden or 0) .. " chat lines hidden by the game"
  end)
  Fact("errors from other people", function() return ns.ErrorShare.Status() end)
  Fact("catching up", function() return ns.CatchUp.Status() end)
  Fact("talking to other add-ons", function()
    local s, n, big = ns.Comm.stats, 0, 0
    for _ in pairs(ns.db.members) do n = n + 1 end
    return s.sent .. " sent, " .. s.held .. " told to wait, " .. s.gaveUp .. " given up on, " .. ns.Comm.Pending() .. " waiting, " .. string.format("%.1f", ns.Comm.Pace()) .. " a second, " .. ns.OnlineCount() .. " guildies on, "
      .. n .. " sheets saved, website copy " .. math.floor(#(ns.db.upload or "") / 1024) .. " KB"
  end)
  Fact("runs written down / likely / group requests noted", function() return #ns.Board.List("ran") .. " / " .. #(ns.db.likelyRuns or {}) .. " / " .. #(ns.db.asked or {}) end)
  r.facts = facts
  Store().checks = r
  ns.Log("checks", r.present .. "/" .. #FUNCTIONS .. " functions present, " .. #r.missing .. " missing, " .. #r.blockedEvents .. " events blocked")
  return r
end

---------------------------------------------------------------------------
-- The report (shown in the Debug window, and the same as what's in the saved file)
---------------------------------------------------------------------------
function D.Report()
  local s = Store()
  local r = s.checks or D.RunChecks()
  local out = {}
  local function Add(t) out[#out + 1] = t end
  Add("LAST WATCH DEBUG REPORT  ·  add-on " .. ns.VERSION .. "  ·  " .. date("%Y-%m-%d %H:%M:%S"))
  Add("Game: " .. tostring(r.game))
  Add("")
  Add("ERRORS (" .. #s.errors .. ")")
  if #s.errors == 0 then Add("  none") end
  for _, e in ipairs(s.errors) do
    Add("  " .. e.last .. "  x" .. e.count .. "  [" .. e.where .. "] " .. e.text)
    if e.stack then Add("    " .. e.stack:gsub("\n", "\n    ")) end
  end
  if ns.ErrorShare and ns.IsOfficer() then Add(""); ns.Safe("guild errors", ns.ErrorShare.Report, Add) end
  local ck = ns.db.checkup
  if ck and ck.history and ck.history[1] then
    local h = ck.history[1]
    Add("")
    Add(string.format("LAST CHECKUP (%s): %d checks, %d OK, %d problems, %d skipped. Full text is in the saved file under checkup.",
      tostring(h.when), h.total or 0, h.ok or 0, (h.fail or 0) + (h.error or 0) + (h.blocked or 0), h.skip or 0))
  end
  Add("")
  Add("GAME CHECKS (" .. tostring(r.when) .. ")")
  Add("  functions present: " .. r.present .. "; missing: " .. (#r.missing > 0 and table.concat(r.missing, ", ") or "none"))
  Add("  events blocked: " .. (#r.blockedEvents > 0 and table.concat(r.blockedEvents, "; ") or "none"))
  for _, f in ipairs(r.facts or {}) do Add("  " .. f) end
  Add("")
  Add("ANNOUNCEMENTS")
  local okA, whyA = pcall(function()
    local A = ns.Announce
    local set, on = A.DB().set, {}
    for _, k in ipairs({ "ads", "notes", "privateNotes", "motd", "calendar", "welcomes", "welcomeWhisper", "shoutouts" }) do on[#on + 1] = k .. " " .. (set[k] and "on" or "off") end
    Add("  switches: " .. table.concat(on, ", ") .. "; settings revision " .. tostring(A.DB().rev))
    if ns.Calendar then Add("  calendar for the website: " .. ns.Calendar.Status()) end
    local need, people, goal, alts = A.NeedPeople()
    Add("  people: " .. (people and (people .. ", alts not counted: " .. alts) or "roster not loaded") .. "; goal " .. tostring(goal) .. "; ad boxes allowed: " .. tostring(need))
    local noted, from = ns.NoteAlts()
    local l = {}
    for alt, main in pairs(noted) do l[#l + 1] = "    " .. alt .. " > " .. main .. "  (" .. tostring(from[alt] or "through another alt") .. ")" end
    table.sort(l)
    Add("  alts from the guild's notes: " .. #l)
    for _, x in ipairs(l) do Add(x) end
  end)
  if not okA then Add("  couldn't read: " .. tostring(whyA)) end
  Add("")
  Add("PROFESSION WINDOWS")
  local any = false
  for k, n in pairs(ns.Profile.scanNote or {}) do any = true; Add("  " .. k .. ": " .. tostring(n.text or "read fine")) end
  if not any then Add("  none opened since login") end
  Add("")
  if ns.db.pingWrong and #ns.db.pingWrong > 0 then
    Add("GROUP PINGS MARKED NOT A REQUEST")
    for _, w in ipairs(ns.db.pingWrong) do Add("  " .. date("%m-%d %H:%M", w.t) .. "  " .. w.x) end
    Add("")
  end
  Add("RECENT ACTIVITY (newest last)")
  local from = math.max(1, #s.log - 150)
  for i = from, #s.log do Add("  " .. s.log[i]) end
  if s.past and #s.past > 0 then
    Add("")
    Add("FROM BEFORE THIS VERSION (" .. #s.past .. ")")
    for _, e in ipairs(s.past) do Add("  " .. tostring(e.last) .. "  x" .. tostring(e.count) .. "  " .. (e.v and (e.v .. "  ") or "") .. "[" .. tostring(e.where) .. "] " .. (tostring(e.text):match("^[^\n]*") or "")) end
  end
  return table.concat(out, "\n")
end

function D.Clear()
  local s = Store()
  s.log, s.errors, s.past = {}, {}, nil
  ns.Log("debug", "cleared")
end

-- Errors belong to the version they happened in. After an update they're set aside, so the list, the red mark and the
-- website only show what this version did. The last 30 set aside stay in the saved file and at the end of the report.
function D.NewVersion()
  local s = Store()
  if s.version == ns.VERSION then return end
  local n, was = #s.errors, s.version
  s.past = s.past or {}
  for _, e in ipairs(s.errors) do e.stack = nil; e.v = e.v or was; s.past[#s.past + 1] = e end
  while #s.past > 30 do table.remove(s.past, 1) end
  s.errors, s.version = {}, ns.VERSION
  if n > 0 then ns.Log("debug", "updated to " .. ns.VERSION .. ": set aside " .. n .. " errors from before") end
end

ns.OnReady(function()
  D.NewVersion()
  ns.Log("login", "version", ns.VERSION, "character", UnitName("player"))
  ns.After(8, function() ns.Safe("checks", D.RunChecks) end)
end)

-- When the game blocks this add-on from something only Blizzard's own code may do, record which function,
-- with the last few things the add-on did, so the report says exactly what to fix.
local function Blocked(event, addon, fn)
  if addon ~= ADDON and addon ~= nil then return end
  ns.lastBlocked = { fn = tostring(fn or "?"), t = GetTime() }
  local recent = {}
  local log = Store().log
  for i = math.max(1, #log - 8), #log do recent[#recent + 1] = log[i] end
  ns.LogError("blocked by the game (" .. event .. ")", "the game blocked " .. tostring(fn or "?") .. "\nlast steps:\n" .. table.concat(recent, "\n"))
end
local bf = CreateFrame("Frame")
bf:RegisterEvent("ADDON_ACTION_BLOCKED")
bf:RegisterEvent("ADDON_ACTION_FORBIDDEN")
bf:SetScript("OnEvent", function(_, event, addon, fn) pcall(Blocked, event, addon, fn) end)
