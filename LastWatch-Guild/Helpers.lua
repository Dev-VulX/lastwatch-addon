-- Last Watch: one page of switches, small helpers and the tour. (1.30.0)
-- Guild life > Settings has every on/off switch the add-on has, in one place. The small helpers all start off, and they stand down
-- when Leatrix Plus is running, since it does the same things.
local _, ns = ...
local IsInGuild = ns.InGuild              -- Last Watch only (Core.lua)
local GL = ns.GuildLife
local GOLD, GREY = GL.GOLD, GL.GREY
local Hp = {}
ns.Helpers = Hp

local function Set() local s = ns.db.settings; s.helpers = s.helpers or {}; return s.helpers end
local function Leatrix()
  local f = (C_AddOns and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded
  local ok, v = pcall(f or function() return false end, "Leatrix_Plus")
  return ok and v and true or false
end
local function Uses(key) return Set()[key] == true and not Leatrix() end
Hp.Uses = Uses
local function Hidden(v) return issecretvalue and issecretvalue(v) end
local function InGuild(name) return type(name) == "string" and not Hidden(name) and ns.Sync.InGuild(ns.Short(name)) end

-- Say yes to party invites from guildies. The game may give a first name only: then it has to be the only guildie with that name.
local function Guildie(name)
  if type(name) ~= "string" or Hidden(name) or not IsInGuild() then return nil end
  name = ns.Short(name)
  local hit, n = nil, 0
  for who in pairs(ns.Announce.Roster()) do
    if who == name then return who end
    if not name:find(" ") and who:match("^(%S+)") == name then hit, n = who, n + 1 end
  end
  return n == 1 and hit or nil
end
Hp._Guildie = Guildie
ns.On("PARTY_INVITE_REQUEST", function(from)
  if not Uses("invites") then return end
  local who = Guildie(from)
  if not who or not AcceptGroup then return end
  AcceptGroup()
  if StaticPopup_Hide then StaticPopup_Hide("PARTY_INVITE") end
  ns.Print("Joined " .. who .. "'s group.")
  ns.Log("helpers", "said yes to " .. who .. "'s party invite")
end)

-- Quests: take them, and hand in the ones with nothing to choose. Hold Shift to do it yourself.
-- In a group it doesn't rush off (test21): a quest that starts something the moment it's taken (an escort walking away) is left for
-- you to click, and so is the next quest in a chain while somebody near you still has the last one to hand in. Alone, nothing changes.
local function Skip() return not Uses("quests") or (IsShiftKeyDown and IsShiftKeyDown()) end
-- The classic quests the game marks as "ask the whole party to join" (quest flag 2): the escorts, and others where something starts at once.
local LIVE = {}
for id in ([[
  28 29 155 219 309 434 435 452 590 648 660 665 667 731 754 758 760 836 863 898 938 945 976 994 995 1086 1090 1144 1173 1222 1249
  1270 1273 1324 1393 1440 1447 1560 1640 1651 1950 2278 2460 2480 2520 2561 2608 2742 2744 2755 2765 2767 2784 2801 2843 2845 2904
  2932 2936 2954 2969 2992 3141 3321 3367 3377 3382 3441 3453 3525 3625 3702 3982 4001 4022 4121 4185 4224 4245 4261 4265 4285 4287
  4288 4322 4342 4491 4506 4734 4770 4771 4786 4866 4901 4904 4941 4964 4966 4975 5088 5096 5126 5203 5321 5713 5727 5742 5821 5929
  5930 5943 5944 6001 6002 6061 6062 6063 6064 6082 6083 6084 6085 6087 6088 6101 6102 6132 6403 6482 6523 6544 6566 6622 6624 6627
  6628 6641 6847 6848 6981 7001 7027 7046 7141 7142 7481 7482 7622 7843 8114 8115 8121 8122 8149 8150 8240 8353 8354 8355 8356 8357
  8358 8359 8360 8373 8447 8519 8736 8868 9051]]):gmatch("%d+") do LIVE[tonumber(id)] = true end
local WORDS = { "escort", "to safety", "safely", "%f[%a]protect%f[%A]", "%f[%a]defend%f[%A]" }   -- quests new in Forever aren't on that list
local function Call(fn, ...)                                       -- what the game says, or nil if it can't or won't
  if type(fn) ~= "function" then return nil end
  local ok, v = pcall(fn, ...)
  if not ok or Hidden(v) then return nil end
  return v
end
local function Grouped() return (Call(IsInGroup) and true) or (Call(GetNumGroupMembers) or 0) > 1 end
local function StartsAtOnce(id)
  if id and LIVE[id] then return true end
  local text = Call(GetObjectiveText)
  if type(text) ~= "string" then return false end
  text = text:lower()
  for _, w in ipairs(WORDS) do if text:find(w) then return true end end
  return false
end
-- Who near me still has this quest?
local function StillHave(id)
  local l = {}
  local has = (C_QuestLog and C_QuestLog.IsUnitOnQuest) or IsUnitOnQuestByQuestID
  if not id or not has then return l end
  local raid = Call(IsInRaid)
  for i = 1, raid and 40 or 4 do
    local u = (raid and "raid" or "party") .. i
    if Call(UnitExists, u) and not Call(UnitIsUnit, u, "player") and Call(UnitIsVisible, u) and Call(has, u, id) then
      l[#l + 1] = Call(UnitName, u) or "someone"
    end
  end
  return l
end
local turned, turnedAt, reading                                    -- the quest I just handed in, and when
local function Fresh() return turned and GetTime() - turnedAt < 10 and turned or nil end
local function TurnedIn(id) if type(id) == "number" and not Hidden(id) and id > 0 then turned, turnedAt = id, GetTime() end end
if hooksecurefunc and GetQuestReward then hooksecurefunc("GetQuestReward", function() TurnedIn(reading) end) end   -- by hand counts too
ns.On("QUEST_TURNED_IN", TurnedIn)
Hp.held = 0
-- Why this quest is left for you to take, or nil to take it.
local function Wait()
  if not Grouped() then return nil end
  local id = Call(GetQuestID)
  local behind = StillHave(Fresh())
  local who = #behind > 0 and (table.concat(behind, ", ") .. " still " .. (#behind == 1 and "has" or "have") .. " the last one to hand in.") or nil
  if StartsAtOnce(id) then return "This one can start right away, so I left it for you. " .. (who or "Click Accept when your group is ready."), id, "starts at once" end
  if who then return "I left this one for you. " .. who, id, "group still handing in" end
end
Hp._Wait, Hp._LIVE = Wait, LIVE
ns.On("QUEST_DETAIL", function()
  if Skip() or not AcceptQuest then return end
  local why, id, short = Wait()
  if why then
    Hp.held = Hp.held + 1
    ns.Print(why)
    ns.Log("helpers", "left quest " .. tostring(id) .. " for you: " .. short)
    return
  end
  AcceptQuest(); ns.Log("helpers", "took quest " .. tostring(Call(GetQuestID)) .. (Grouped() and " (in a group)" or ""))
end)
ns.On("QUEST_PROGRESS", function()
  if not Skip() and IsQuestCompletable and IsQuestCompletable() and CompleteQuest and not (GetQuestMoneyToGet and (GetQuestMoneyToGet() or 0) > 0) then CompleteQuest() end
end)
ns.On("QUEST_COMPLETE", function()
  reading = Call(GetQuestID)
  if Skip() or not GetQuestReward or not GetNumQuestChoices then return end
  local n = GetNumQuestChoices() or 0
  if n > 1 then return end                                          -- yours to pick
  GetQuestReward(n); ns.Log("helpers", "handed in a quest")
end)

-- Faster looting: only when the game is already looting by itself, never with a loot master or on a full bag.
ns.On("LOOT_READY", function(auto)
  if not Uses("loot") or not LootSlot or not GetNumLootItems then return end
  if auto == nil and GetCVarBool then auto = GetCVarBool("autoLootDefault") ~= (IsModifiedClick and IsModifiedClick("AUTOLOOTTOGGLE") or false) end
  if not auto then return end
  local how = GetLootMethod and GetLootMethod() or (C_PartyInfo and C_PartyInfo.GetLootMethod and C_PartyInfo.GetLootMethod())
  if how == "master" or how == 2 then return end
  for i = GetNumLootItems(), 1, -1 do LootSlot(i) end
end)

ns.On("DUEL_REQUESTED", function(who)
  if not Uses("duels") or InGuild(who) or not CancelDuel then return end
  CancelDuel()
  if StaticPopup_Hide then StaticPopup_Hide("DUEL_REQUESTED") end
  ns.Print("Turned down a duel with " .. (Hidden(who) and "somebody" or tostring(who)) .. ".")
end)

---------------------------------------------------------------------------
-- The page
---------------------------------------------------------------------------
local function Flip(tbl, key, start)          -- a plain saved switch
  return function() local v = tbl()[key]; if v == nil then return start end return v end, function(v) tbl()[key] = v and true or false end
end
local function S() return ns.db.settings end
local function Life() return S().life or S() end
-- { heading, { { label, get, set, tip } } }
local function Parts()
  local P = {}
  local function Head(t) P[#P + 1] = { t, {} } end
  local function Add(label, get, set, tip) local l = P[#P][2]; l[#l + 1] = { label, get, set, tip } end
  Head("On your screen and at vendors")
  Add("Info bar across the top", ns.InfoBar.On, function(v) ns.InfoBar.SetOn(v) end, "Guildies online, the next run, armor, bags, gold and more, on one thin line.")
  Add("Countdown while you fly", ns.Flights.On, ns.Flights.SetOn, "A small box with how long until you land.")
  Add("Minimap button", function() return not S().hideMinimap end, function(v) S().hideMinimap = not v; ns.UI.UpdateMinimapButton() end)
  Add("Never repair with guild bank gold", ns.BankRepair.On, ns.BankRepair.SetOn, "Covers the guild bank repair button at vendors and stops add-ons from using the guild's gold for your repairs. Your own gold still works. Only changes it for you.")
  Add("Faire and rep notes on items", function() return ns.Needs.On("tips") end, function(v) ns.Needs.SetOn("tips", v) end, "Pointing at an item says if the Darkmoon Faire or a reputation takes it, and who needs it.")
  Add("Tell me when I pick one up or sell one", function() return ns.Needs.On("chat") end, function(v) ns.Needs.SetOn("chat", v) end, "Something the Darkmoon Faire takes, or a reputation a guildie is working on. Once for each thing until you log out.")
  Add("Class and level at my cursor", ns.CursorInfo.On, ns.CursorInfo.SetOn, "Point at anybody and it's written right over your sword: level and class, and elite or rare for mobs.")
  Add("Hide that while I'm fighting", ns.CursorInfo.QuietInFights, ns.CursorInfo.SetQuiet, "Keeps the text at your cursor out of the way until the fight is over.")
  Add("Send this add-on's errors to its author", ns.ErrorShare.On, ns.ErrorShare.Set, "If it breaks, the error and where in the code it happened go to the person who makes it, with your character's name. Nothing else is sent.")
  Head("On the map")
  Add("Share where I am with the guild", function() return ns.GuildMap.Settings().share end, ns.GuildMap.SetShare, "Only guildies with the add-on see it. Never from inside a dungeon, raid or battleground.")
  Add("Show guildies", function() return ns.GuildMap.Settings().show end, function(v) ns.GuildMap.Settings().show = v; if ns.GuildMap.toggle then ns.GuildMap.toggle.Sync() end; ns.GuildMap.dirty = true end)
  Add("Show places", function() return ns.Places.Settings().show end, function(v) ns.Places.Settings().show = v; ns.Places.Sync(); ns.GuildMap.dirty = true end, "The signpost on the map picks which kinds.")
  Add("Read guild notes when I walk by", ns.LeftNotes.On, ns.LeftNotes.SetOn, "Notes guildies left in the world.")
  Head("Groups and chat")
  Add("Tell me when someone wants a group", function() return ns.Ping.Mode() ~= "off" end, function(on)
    if on then ns.Ping.SetMode(S().pingWas or "sound") else S().pingWas = ns.Ping.Mode(); ns.Ping.SetMode("off") end
    if ns.Ping.SyncControls then ns.Ping.SyncControls() end
  end)
  if ns.Tonight.Has() then Add("Tell me when somebody needs the same dungeon as me", ns.Tonight.On, ns.Tonight.SetOn, "A small box when you and a guildie who's on both need something from the same place. At most one every ten minutes, never in a fight or a dungeon.") end
  Add("Show level and class in chat", ns.ChatNames.LevelsOn, function(v) ns.ChatNames.SetLevels(v); if v then ns.ChatNames._LookAtGroup() end end,
    "Puts someone's level and class in front of what they say, in their class color. A stranger's level shows once you've targeted them, pointed at them or found them with /who.")
  Head(Leatrix() and "Small helpers (Leatrix Plus is on, so these are resting)" or "Small helpers")
  Add("Say yes to party invites from guildies", Flip(Set, "invites", false), nil, "Anybody else still gets the usual box.")
  Add("Take and hand in quests for me", Flip(Set, "quests", false), nil, "When there's a reward to pick, you pick it. In a group, escorts are left for you to take, and so is the next quest while someone near you still has the last one to hand in. Hold Shift to do it all yourself.")
  Add("Loot faster", Flip(Set, "loot", false), nil, "Only when auto loot is on, and never with a loot master.")
  Add("Turn down duels from strangers", Flip(Set, "duels", false), nil, "Guildies can still ask.")
  return P
end
Hp._Parts = Parts

local ui = {}
GL.Add("settings", "Settings", "Interface\\Icons\\INV_Misc_Gear_01", function(p)
  local h = GL.Text(p, "GameFontNormalLarge"); h:SetPoint("TOPLEFT", 4, -4); h:SetText("Settings")
  local tour = ns.UI.Button(p, "Show me around", 130, function() Hp.Tour() end)
  tour:SetPoint("TOPRIGHT", -6, -2); tour.tip = "A quick look at what's in here, one step at a time."
  ui.checks = {}
  local y = -34
  local KEY = { "invites", "quests", "loot", "duels" }
  local k = 0
  for _, part in ipairs(Parts()) do
    local t = GL.Text(p, "GameFontNormal"); t:SetPoint("TOPLEFT", 6, y); t:SetText(part[1]); y = y - 20
    for i, it in ipairs(part[2]) do
      local get, set = it[2], it[3]
      if type(set) ~= "function" then k = k + 1; local key = KEY[k]; get = function() return Set()[key] == true end; set = function(v) Set()[key] = v end end
      local c = GL.Check(p, it[1], get, set, it[4])
      c:SetPoint("TOPLEFT", 4 + ((i - 1) % 2) * 300, y - math.floor((i - 1) / 2) * 22)
      ui.checks[#ui.checks + 1] = c
    end
    y = y - math.ceil(#part[2] / 2) * 22 - 7
  end
  local t = GL.Text(p, "GameFontNormal"); t:SetPoint("TOPLEFT", 6, y); t:SetText("On the info bar"); y = y - 20
  for i, part in ipairs(ns.InfoBar.PARTS) do
    local c = GL.Check(p, part[2], function() return ns.InfoBar.Shows(part[1]) end, function(v) ns.InfoBar.SetShows(part[1], v) end)
    c:SetPoint("TOPLEFT", 4 + ((i - 1) % 4) * 150, y - math.floor((i - 1) / 4) * 22)
    ui.checks[#ui.checks + 1] = c
  end
end, function() for _, c in ipairs(ui.checks) do c.Sync() end end, 99)

---------------------------------------------------------------------------
-- The tour
---------------------------------------------------------------------------
local function Tab(i) return function() if not (LastWatchFrame and LastWatchFrame:IsShown()) then ns.ToggleWindow() end ns.UI.ShowTab(i) end end
local STEPS = {
  { "Welcome to Last Watch", "This is where the guild keeps everything. Left-click the shield by the minimap to open it, right-click for the quick menu.", Tab(3) },
  { "Who can make it?", "Type an item and see which guildies can make it. Click one to ask for it.", Tab(1) },
  { "The guild bank", "See what we have and ask for what you can use. An officer mails it to you.", Tab(7) },
  { "Find a group", "See who's on near your level, or ask the guild with one click. Tick what you can play so people find you too.", Tab(9) },
  { "Everything we do together", "Sign up for runs, call for help, join a contest, or add somebody to the Grudge List.", function() GL.Show("runs") end },
  { "Make it yours", "Every switch is on this page. Nothing here changes anything for anybody else.", function() GL.Show("settings") end },
}
local box
function Hp.Tour(at)
  local U = ns.UI
  if not box then
    box = CreateFrame("Frame", "LastWatchTourFrame", UIParent, U.BT)
    box:SetSize(420, 150); box:SetPoint("BOTTOM", 0, 120); box:SetFrameStrata("DIALOG"); box:SetToplevel(true); box:SetClampedToScreen(true)
    U.Skin(box, U.NAVY, U.GOLDC, 16)
    box:SetMovable(true); box:EnableMouse(true); box:RegisterForDrag("LeftButton"); box:SetScript("OnDragStart", box.StartMoving); box:SetScript("OnDragStop", box.StopMovingOrSizing)
    tinsert(UISpecialFrames, "LastWatchTourFrame")
    box.head = GL.Text(box, "GameFontNormalLarge"); box.head:SetPoint("TOPLEFT", 18, -16)
    box.text = GL.Text(box, "GameFontHighlight"); box.text:SetPoint("TOPLEFT", box.head, "BOTTOMLEFT", 0, -10); box.text:SetWidth(384)
    box.count = GL.Text(box, "GameFontDisableSmall"); box.count:SetPoint("BOTTOMLEFT", 18, 20)
    box.next = U.Button(box, "Next", 90, function() if box.at >= #STEPS then box:Hide() else Hp.Tour(box.at + 1) end end); box.next:SetPoint("BOTTOMRIGHT", -16, 14)
    box.back = U.Button(box, "Back", 70, function() Hp.Tour(box.at - 1) end); box.back:SetPoint("RIGHT", box.next, "LEFT", -6, 0)
    local x = CreateFrame("Button", nil, box, "UIPanelCloseButton"); x:SetPoint("TOPRIGHT", -4, -4)
  end
  at = math.max(1, math.min(#STEPS, at or 1))
  box.at = at
  local s = STEPS[at]
  box.head:SetText(s[1]); box.text:SetText(s[2]); box.count:SetText(at .. " of " .. #STEPS)
  box.next.label:SetText(at == #STEPS and "Done" or "Next"); box.back:SetShown(at > 1)
  ns.Safe("tour", s[3])
  box:Show()
  if box.Raise then box:Raise() end
  ns.db.settings.toured = true
  ns.Log("tour", "step " .. at)
end
-- Somebody brand new gets it once, a little after logging in. Everybody else finds it on the Settings page.
ns.OnReady(function()
  if not ns.freshStart or ns.db.settings.toured then return end
  local function Try()
    if ns.db.settings.toured or not IsInGuild() then return end
    if (InCombatLockdown and InCombatLockdown()) or (IsInInstance and IsInInstance()) then return ns.After(60, Try) end
    Hp.Tour(1)
  end
  ns.After(60, Try)
end)
function Hp.Status()
  local l = {}
  for k, v in pairs(Set()) do if v then l[#l + 1] = k end end
  table.sort(l)
  return (#l > 0 and table.concat(l, ", ") or "all off") .. (Leatrix() and " (resting: Leatrix Plus is on)" or "") .. "; quests left for you this session: " .. Hp.held .. ((C_QuestLog and C_QuestLog.IsUnitOnQuest or IsUnitOnQuestByQuestID) and "" or " (the game won't say who still has a quest)")
end
