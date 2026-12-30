-- Last Watch: the quick menu. (1.29.0)
-- Right-click the shield by the minimap: the things you want in a hurry, one click each. Left-click still opens the whole window.
-- It closes when you pick something, click somewhere else, press Escape or right-click the shield again.
local _, ns = ...
local IsInGuild = ns.InGuild              -- Last Watch only (Core.lua)
local Q = {}
ns.QuickMenu = Q

local WIDE, GAP, EDGE = 154, 6, 14        -- one button, between two, around the outside
local f

local function Tab(i)
  if not (LastWatchFrame and LastWatchFrame:IsShown()) then ns.ToggleWindow() end
  if ns.UI.ShowTab then ns.UI.ShowTab(i) end
end
local function Asking() return ns.Help and ns.Help.Asking() end
local function Officer() return ns.IsOfficer and ns.IsOfficer() end

-- { heading, show = when, items = { { label or function, what it does, tip, show = when, wide = true } } }
local PARTS = {
  { "I need help", items = {
    { "I'm okay now", function() ns.Help.Okay() end, "Takes your pin off everyone's map and tells the guild you're fine.", show = Asking, wide = true },
    { "Need a hand", function() ns.Help.Ask("hand") end, "Tells every guildie with the add-on where you are and puts a pin on their map. It goes right away." },
    { "Getting ganked!", function() ns.Help.Ask("gank") end, "The same, and puts the enemy you have targeted on the Grudge List. It goes right away." },
    { "Elite quest", function() ns.Help.Ask("elite") end, "Asks for help with a tough quest. It goes right away." },
    { "Guildies on the map", function() Q.Map() end, "Opens your map with everyone who's sharing on it." },
    { "Add my target to the Grudge List", function() ns.Help.AddGrudge("target") end, "Click on the Horde player first. This only puts them on the list, it doesn't call for help. Already on it? It counts them again.", wide = true },
  } },
  { "Get a group", items = {
    { "Where to go tonight", function() ns.GuildLife.Show("tonight") end, "Which dungeon helps you and whoever is on right now.", show = function() return ns.Tonight and ns.Tonight.Has() end, wide = true },
    { "Find me a group", function() ns.Ping.Find() end, "Pick a dungeon and who you need. You see the words before anything is sent." },
    { "Who's near my level", function() Tab(9) end, "Who's on, close to your level, and what they play." },
    { "Runs", function() ns.GuildLife.Show("runs") end, "Sign up for a dungeon or raid, or post one." },
    { "Dungeon guide", function() ns.GuildLife.Show("dungeons") end, "Levels, where the door is, and what has dropped there." },
    { "Camp", function() ns.GuildLife.Show("camp") end, "Who brings what to a campfire." },
    { "Who I play with", function() ns.GuildLife.Show("together") end, "Recent groups, who you play with most, and who's saved to which raid." },
  } },
  { "Take me to", items = {
    { "Find anything", function() ns.Find.Open() end, "Type a guildie, an item or a place, and go straight to it.", wide = true },
    { "My class trainer", function() ns.Places.GoNearest("trainer") end, "The closest one, marked on your map." },
    { "Nearest mailbox", function() ns.Places.GoNearest("mail") end, "Marked on your map." },
    { "Nearest inn", function() ns.Places.GoNearest("inn") end, "Marked on your map." },
    { "Nearest flight master", function() ns.Places.GoNearest("flight") end, "Marked on your map." },
  } },
  { "Get something", items = {
    { "Upgrades for me", function() ns.GuildLife.Show("upgrades") end, "Better gear you can get through the guild, and how long it stays the best.", wide = true },
    { "Darkmoon Faire and reps", function() ns.GuildLife.Show("needs") end, "What to hang on to, what you need, and who needs what you've got.", wide = true },
    { "Find a crafter", function() Tab(1) end, "Who in the guild can make it?" },
    { "Orders", function() Tab(6) end, "Ask for something, or make something for a guildie." },
    { "Guild bank", function() Tab(7) end, "What's in it, and ask for what you can use." },
    { "Members", function() Tab(2) end, "Everybody in the guild." },
  } },
  { "Officers", show = Officer, items = {
    { "Advertise now", function() ns.Announce.AdvertiseNow() end, "Brings up the recruiting ad box. Nothing is posted until you click there." },
    { "Officer tools", function() Tab(5) end, "The Officers tab." },
  } },
}

function Q.Map()
  local s = ns.GuildMap.Settings()
  if not s.show then
    s.show = true
    if ns.GuildMap.toggle then ns.GuildMap.toggle.Sync() end
  end
  local map = ns.GuildMap.Where()
  if map then ns.GuildMap.Open(map)
  elseif InCombatLockdown and InCombatLockdown() then ns.Print("Not in a fight. Try again when you're out of it.")
  elseif ToggleWorldMap and not (WorldMapFrame and WorldMapFrame:IsShown()) then pcall(ToggleWorldMap) end
end

local function Make()
  local U, GL = ns.UI, ns.GuildLife
  f = CreateFrame("Frame", "LastWatchQuickMenu", UIParent, U.BT)
  f:SetFrameStrata("DIALOG"); f:SetToplevel(true); f:SetClampedToScreen(true); f:EnableMouse(true)
  U.Skin(f, U.NAVY, U.GOLDC, 16)
  tinsert(UISpecialFrames, "LastWatchQuickMenu")
  local crest = f:CreateTexture(nil, "ARTWORK"); ns.SetCrest(crest); crest:SetSize(24, 24); crest:SetPoint("TOPLEFT", EDGE, -10)
  local h = GL.Text(f, "GameFontNormalLarge"); h:SetPoint("LEFT", crest, "RIGHT", 8, 0); h:SetText("Last Watch")
  local x = CreateFrame("Button", nil, f, "UIPanelCloseButton"); x:SetPoint("TOPRIGHT", -2, -2)
  f.parts = {}
  for i, part in ipairs(PARTS) do
    local row = { head = GL.Text(f, "GameFontNormal"), buttons = {} }
    row.head:SetText(part[1])
    for j, it in ipairs(part.items) do
      local b = U.Button(f, it[1], it.wide and WIDE * 2 + GAP or WIDE, function() f:Hide(); ns.Log("quick", it[1]); it[2]() end)
      b.tip = it[3]
      row.buttons[j] = b
    end
    f.parts[i] = row
  end
  f.share = GL.Check(f, "Share where I am with the guild", function() return ns.GuildMap.Settings().share end, ns.GuildMap.SetShare,
    "Only guildies with the add-on see it. Never from inside a dungeon, raid or battleground.")
  f.ping = GL.Check(f, "Tell me when someone wants a group", function() return ns.Ping.Mode() ~= "off" end, function(on)
    local s = ns.db.settings
    if on then ns.Ping.SetMode(s.pingWas or "sound") else s.pingWas = ns.Ping.Mode(); ns.Ping.SetMode("off") end
    if ns.Ping.SyncControls then ns.Ping.SyncControls() end
  end, "A box when a guildie asks for a group you fit. Sound or no sound is on the Party up tab.")
  f.all = U.Button(f, "Open the whole window", WIDE * 2 + GAP, function() f:Hide(); if not (LastWatchFrame and LastWatchFrame:IsShown()) then ns.ToggleWindow() end end)
  -- a click anywhere else closes it
  f:SetScript("OnShow", function(self) pcall(self.RegisterEvent, self, "GLOBAL_MOUSE_DOWN") end)
  f:SetScript("OnHide", function(self) pcall(self.UnregisterEvent, self, "GLOBAL_MOUSE_DOWN"); GameTooltip:Hide() end)
  f:SetScript("OnEvent", function(self)
    if self:IsMouseOver() or (self.from and self.from.IsMouseOver and self.from:IsMouseOver()) then return end
    self:Hide()
  end)
  f:Hide()
end

local function Lay()
  local y = -44
  for i, part in ipairs(PARTS) do
    local row, on = f.parts[i], not part.show or part.show()
    row.head:SetShown(on)
    if on then row.head:ClearAllPoints(); row.head:SetPoint("TOPLEFT", EDGE, y); y = y - 20 end
    local col = 0
    for j, it in ipairs(part.items) do
      local b = row.buttons[j]
      local see = on and (not it.show or it.show())
      b:SetShown(see and true or false)
      if see then
        b:ClearAllPoints(); b:SetPoint("TOPLEFT", EDGE + col * (WIDE + GAP), y)
        if it.wide or col == 1 then col = 0; y = y - 30 else col = 1 end
      end
    end
    if col == 1 then y = y - 30 end
    if on then y = y - 8 end
  end
  f.share:ClearAllPoints(); f.share:SetPoint("TOPLEFT", EDGE - 4, y); f.share.Sync(); y = y - 24
  f.ping:ClearAllPoints(); f.ping:SetPoint("TOPLEFT", EDGE - 4, y); f.ping.Sync(); y = y - 32
  f.all:ClearAllPoints(); f.all:SetPoint("TOPLEFT", EDGE, y); y = y - 26
  f:SetSize(EDGE * 2 + WIDE * 2 + GAP, -y + EDGE)
end

-- from: what was clicked, so it opens next to it
function Q.Toggle(from)
  if not f then
    if ns.InOtherGuild() or not IsInGuild() then return ns.ToggleWindow() end      -- that says why
    Make()
  end
  if f:IsShown() then return f:Hide() end
  if ns.InOtherGuild() or not IsInGuild() then return ns.ToggleWindow() end
  GameTooltip:Hide()
  f.from = from
  Lay()
  f:ClearAllPoints()
  -- open toward the middle of the screen
  local at = from or Minimap
  local x, y = at:GetCenter()
  local mx, my = UIParent:GetCenter()
  local s = (at:GetEffectiveScale() or 1) / (UIParent:GetEffectiveScale() or 1)
  local left = not x or not mx or x * s > mx
  local down = not y or not my or y * s > my
  f:SetPoint((down and "TOP" or "BOTTOM") .. (left and "RIGHT" or "LEFT"), at, (down and "BOTTOM" or "TOP") .. (left and "LEFT" or "RIGHT"), 0, 0)
  f:Show()
  ns.Log("quick", "opened the quick menu")
end
ns.Command("menu", "the quick menu (same as right-clicking the shield)", function() Q.Toggle() end)
BINDING_NAME_LASTWATCH_MENU = "Quick menu"
