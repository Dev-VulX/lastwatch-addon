-- Last Watch: places on the world map. (1.30.0)
-- Trainers, flight masters, inns, mailboxes, banks, forges, dungeon entrances and rare monsters, on the game's own map with the
-- guildies and the skulls. The signpost next to the skull in the corner of the map picks what shows. Click a place to have the
-- game point you there.
--   * PlacesData.lua is the starting list (tools/places.py). It's from the old game, so your add-on also learns: talk to a trainer,
--     flight master, innkeeper, banker or the like, or walk into a dungeon, and if nobody had that spot it's added for the whole guild.
--   * PL.Nearest finds the closest one of a kind. The quick menu, Find anything and the runs use it, so they all agree.
local _, ns = ...
local IsInGuild = ns.InGuild              -- Last Watch only (Core.lua)
local GL, GM, Bd = ns.GuildLife, ns.GuildMap, ns.Board
local PL = {}
ns.Places = PL

local I = "Interface\\Icons\\"
local TR = "Interface\\Minimap\\Tracking\\"
local OWN = "Interface\\AddOns\\LastWatch-Guild\\Media\\"        -- drawn by us with nothing behind them (tools/map_icons.py, dungeon_key.py)
-- key, what it's called, one of them, icon, spare icon, on at first, also on the continent map
local KINDS = {
  { "class", "Class trainers", "class trainer", TR .. "Class", I .. "INV_Misc_Book_11", true },
  { "prof", "Profession trainers", "profession trainer", TR .. "Profession", I .. "INV_Misc_Book_09", true },
  { "flight", "Flight masters", "flight master", TR .. "FlightMaster", I .. "Ability_Hunter_EagleEye", true, true },
  { "inn", "Inns", "inn", TR .. "Innkeeper", I .. "INV_Misc_Rune_01", true },
  { "mail", "Mailboxes", "mailbox", TR .. "Mailbox", I .. "INV_Letter_15", true },
  { "bank", "Banks", "bank", TR .. "Banker", I .. "INV_Misc_Bag_10_Blue", true },
  { "auction", "Auction houses", "auction house", TR .. "Auctioneer", I .. "INV_Misc_Coin_01", true },
  { "stable", "Stable masters", "stable master", TR .. "StableMaster", I .. "Ability_Hunter_BeastCall", false },
  { "repair", "Repairs", "repair vendor", TR .. "Repair", OWN .. "Anvil", false },
  { "forge", "Forges and anvils", "forge", OWN .. "Anvil", nil, false },
  { "dungeon", "Dungeons and raids", "dungeon", OWN .. "Key", nil, true, true },
  { "rare", "Rare monsters", "rare monster", OWN .. "Dragon", nil, false },
  { "left", "Notes from guildies", "note", OWN .. "Note", nil, true },
}
local KIND = {}
for _, k in ipairs(KINDS) do KIND[k[1]] = { key = k[1], label = k[2], one = k[3], icon = k[4], spare = k[5], on = k[6], far = k[7] } end
PL.KINDS, PL.KIND = KINDS, KIND

local function Set()
  local s = ns.db.settings
  s.places = s.places or { show = true, mine = true, kinds = {} }
  return s.places
end
PL.Settings = Set
function PL.On(kind)
  local v = Set().kinds[kind]
  if v == nil then return KIND[kind] and KIND[kind].on or false end
  return v
end

local function Side() local f = UnitFactionGroup and UnitFactionGroup("player"); return f == "Horde" and 2 or 1 end
local function MyClass() return (select(2, UnitClass("player"))) end
local function MyProfs() return (ns.Profile.Mine() or {}).profs or {} end
local function ClassName(c) return (LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[c]) or (c:sub(1, 1) .. c:sub(2):lower()) end

---------------------------------------------------------------------------
-- What the guild has found since
---------------------------------------------------------------------------
Bd.Define("place", {
  fields = { kind = { "s", 10 }, name = { "s", 60 }, what = { "s", 30 }, side = { "n", 0, 2 }, m = { "n", 1, 100000 }, x = { "n", 0, 10000 }, y = { "n", 0, 10000 } },
  may = function(new, old, who)
    if not (KIND[new.kind or ""] and new.name and new.m and new.x and new.y) then return false end
    if new.gone then return Bd.IsOfficerName(who) or (old ~= nil and old.by == who) end
    return old == nil and new.by == who
  end,
  keepDays = 30,
  onChange = function() PL.Changed() end,
})

---------------------------------------------------------------------------
-- The list
---------------------------------------------------------------------------
-- A place: { kind, m, x (0 to 1), y, name, side, what }
local all, byMap
local function Build()
  all, byMap = {}, {}
  local function Add(p)
    all[#all + 1] = p
    byMap[p.m] = byMap[p.m] or {}
    table.insert(byMap[p.m], p)
  end
  for m, l in pairs(ns.PlacesData or {}) do
    for _, e in ipairs(l) do Add({ kind = e[1], m = m, x = e[2] / 100, y = e[3] / 100, name = e[4], side = e[5], what = e[6] }) end
  end
  if ns.LeftNotes then for _, o in ipairs(ns.LeftNotes.List()) do Add(ns.LeftNotes.Place(o)) end end
  for _, o in ipairs(Bd.List("place")) do
    if KIND[o.kind] then Add({ kind = o.kind, m = o.m, x = o.x / 10000, y = o.y / 10000, name = o.name, side = o.side or 0, what = o.what or "", by = o.by }) end
  end
end
function PL.All() if not all then Build() end return all end
function PL.Changed()
  all, byMap = nil, nil
  GM.dirty = true
end

-- The game can number the same zone twice (GuildMap.lua), so a map with nothing on it borrows from the one with the same name.
local sameAs = {}
local function OnMap(map)
  PL.All()
  if byMap[map] then return byMap[map], map end
  if sameAs[map] == nil then
    sameAs[map] = false
    local n = GM.MapName(map)
    if n then for m in pairs(byMap) do if GM.MapName(m) == n then sameAs[map] = m end end end
  end
  local m = sameAs[map]
  return m and byMap[m], m or nil
end

-- Would this one be any use to me? Trainers of my class and professions, and nothing that belongs to the other side.
function PL.Fits(p, everyone)
  if p.side and p.side ~= 0 and p.side ~= Side() then return false end
  if everyone or not Set().mine then return true end
  if p.kind == "class" then return p.what == MyClass() end
  if p.kind == "prof" then return p.what == "Weapons" or p.what == "Riding" or MyProfs()[p.what] ~= nil end
  return true
end

function PL.Title(p)
  if p.kind == "class" then return ClassName(p.what) .. " trainer" end
  if p.kind == "prof" then return p.what == "Weapons" and "Weapon master" or (p.what .. " trainer") end
  local one = KIND[p.kind].one
  return one:sub(1, 1):upper() .. one:sub(2)
end
function PL.Label(p)
  if p.note then return "The note from " .. p.by end
  if p.kind == "dungeon" then return p.name .. (p.what ~= "" and (" (" .. p.what .. ")") or "") end
  if p.kind == "rare" then return p.name .. (p.what ~= "" and (", level " .. p.what) or "") end
  if p.name == "" or p.kind == "forge" then return PL.Title(p) end
  return p.name .. ", " .. PL.Title(p):lower()
end

---------------------------------------------------------------------------
-- How far, and take me there
---------------------------------------------------------------------------
local function World(m, x, y)
  if not (C_Map and C_Map.GetWorldPosFromMapPos and CreateVector2D) then return nil end
  local ok, continent, pos = pcall(C_Map.GetWorldPosFromMapPos, m, CreateVector2D(x, y))
  if not ok or not continent or not pos then return nil end
  local wx, wy = pos.x, pos.y
  if pos.GetXY then wx, wy = pos:GetXY() end
  if issecretvalue and (issecretvalue(wx) or issecretvalue(continent)) then return nil end
  return continent, wx, wy
end
PL._World = World

-- The closest place that passes `want`, and how many yards. Only on the land you're standing on.
function PL.Nearest(want)
  local m, x, y = GM.Where()
  if not m then return nil, x end
  local c, wx, wy = PL._World(m, x / 10000, y / 10000)
  local best, far
  for _, p in ipairs(PL.All()) do
    if want(p) then
      if p.w == nil then local a, b, d = PL._World(p.m, p.x, p.y); p.w = a and { a, b, d } or false end
      local d
      if c and p.w and p.w[1] == c then d = math.sqrt((p.w[2] - wx) ^ 2 + (p.w[3] - wy) ^ 2) end
      if d and (not far or d < far) then best, far = p, d end
    end
  end
  if not best then return nil, "none on this side of the sea" end
  return best, math.floor(far + 0.5)
end

-- The game's own marker and arrow, and the map opened on it. Never in a fight.
function PL.Go(p)
  if not p then return end
  if InCombatLockdown and InCombatLockdown() then return ns.Print("Not in a fight. Try again when you're out of it.") end
  local marked = false
  if C_Map and C_Map.SetUserWaypoint and UiMapPoint and UiMapPoint.CreateFromCoordinates and (not C_Map.CanSetUserWaypointOnMap or C_Map.CanSetUserWaypointOnMap(p.m)) then
    marked = pcall(function()
      C_Map.SetUserWaypoint(UiMapPoint.CreateFromCoordinates(p.m, p.x, p.y))
      if C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then C_SuperTrack.SetSuperTrackedUserWaypoint(true) end
    end)
  end
  PL.lit = { p = p, till = GetTime() + 60 }           -- it shows on the map even if its kind is switched off
  GM.dirty = true
  GM.Open(p.m)
  ns.Print("|cffd4af37" .. PL.Label(p) .. "|r" .. (GM.MapName(p.m) and (" in " .. GM.MapName(p.m)) or "") .. (" (%.0f, %.0f)."):format(p.x * 100, p.y * 100) .. (marked and " Follow the marker." or " It's lit up on your map."))
  ns.Log("places", "take me to " .. PL.Label(p) .. " on map " .. p.m .. (marked and "" or " (the game wouldn't set its marker)"))
  return true
end

local NEAR = {
  trainer = function(p) return p.kind == "class" and p.what == MyClass() end,
  prof = function(p) return p.kind == "prof" and MyProfs()[p.what] ~= nil end,
}
function PL.GoNearest(kind, what)
  local p, far = PL.Nearest(function(p)
    if not PL.Fits(p, true) then return false end
    if NEAR[kind] then return NEAR[kind](p) end
    return p.kind == kind and (not what or p.what == what)
  end)
  if not p then return ns.Print("I can't find one from here: " .. tostring(far or "none known") .. ".") end
  PL.Go(p)
  ns.Print("That's about " .. (far >= 1000 and (math.floor(far / 100) / 10 .. " thousand") or far) .. " yards away.")
  return p, far
end

-- A run or a group ping names a dungeon: where's the door?
function PL.Dungeon(name)
  if type(name) ~= "string" or #name < 4 then return nil end
  local function Plain(s) return (s:lower():gsub("^the ", ""):gsub("[^%a]", "")) end
  local want = Plain(name)
  for _, p in ipairs(PL.All()) do
    if p.kind == "dungeon" then
      local have = Plain(p.name)
      if have == want or have:find(want, 1, true) or want:find(have, 1, true) then return p end
    end
  end
  if want:find("^blackrock") or want:find("^moltencore") or want:find("^blackwing") or want:find("^lowerblackrock") or want:find("^upperblackrock") then
    for _, p in ipairs(PL.All()) do if p.name == "Blackrock Mountain" then return p end end
  end
end

---------------------------------------------------------------------------
-- Drawing (called by GuildMap.lua with the pins everything shares)
---------------------------------------------------------------------------
local picture = {}
local function Picture(k)
  if picture[k.key] == nil then
    local use = k.icon
    if k.spare and GetFileIDFromPath then
      local ok, id = pcall(GetFileIDFromPath, k.icon)
      if not ok or not id or id == 0 then use = k.spare end
    end
    picture[k.key] = use
  end
  return picture[k.key]
end
PL.Picture = function(kind) return Picture(KIND[kind]) end

function PL.Draw(map, w, h, scale, level, Pin, Place)
  PL.shown = 0
  if PL.lit and GetTime() > PL.lit.till then PL.lit = nil end
  local lit = PL.lit and PL.lit.p
  local function Put(p, x, y, big)
    local k, pin = KIND[p.kind], Pin()
    pin.who, pin.call, pin.kills, pin.place = nil, nil, nil, p
    pin.ring:SetShown(big and true or false)
    pin.icon:SetVertexColor(1, 1, 1)
    local t = Picture(k)
    pin.icon:SetTexture(t)
    if t:find("Icons\\", 1, true) then pin.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) else pin.icon:SetTexCoord(0, 1, 0, 1) end
    pin:SetAlpha(1)
    local size = big and 30 or p.kind == "dungeon" and 24 or 18
    pin:SetSize(size, size); pin:SetFrameLevel(level); pin:SetHitRectInsets(0, 0, 0, 0)
    Place(pin, x, y, w, h, scale)
    PL.shown = PL.shown + 1
  end
  local list, home = OnMap(map)
  if Set().show then
    if list then
      for _, p in ipairs(list) do
        if p ~= lit and PL.On(p.kind) and PL.Fits(p) then Put(p, p.x, p.y) end
      end
    else
      -- a continent: only what you'd travel for
      for _, p in ipairs(PL.All()) do
        if p ~= lit and KIND[p.kind].far and PL.On(p.kind) and PL.Fits(p) then
          local x, y = GM.Convert(p.m, p.x, p.y, map)
          if x then Put(p, x, y) end
        end
      end
    end
  end
  if lit then
    local x, y
    if lit.m == map or lit.m == home then x, y = lit.x, lit.y else x, y = GM.Convert(lit.m, lit.x, lit.y, map) end
    if x then Put(lit, x, y, true) end
  end
end

function PL.Tip(tip, p)
  if p.note then
    tip:AddLine(ns.LeftNotes.KINDS[p.note.kind] or "Note", 0.83, 0.69, 0.22); tip:AddLine(p.name, 1, 1, 1, true)
    tip:AddLine("Left by " .. p.by .. ", " .. GL.Ago(p.note.made), 0.65, 0.65, 0.65); return
  end
  tip:AddLine(p.name ~= "" and p.kind ~= "forge" and p.name or PL.Title(p), 0.83, 0.69, 0.22)
  if p.kind == "dungeon" or p.kind == "rare" then tip:AddLine((p.kind == "rare" and "Rare monster" or "Dungeon entrance") .. (p.what ~= "" and (", level " .. p.what) or ""), 1, 1, 1)
  elseif p.name ~= "" and p.kind ~= "forge" then tip:AddLine(PL.Title(p), 1, 1, 1) end
  if p.by then tip:AddLine("Found by " .. p.by, 0.65, 0.65, 0.65) end
end

---------------------------------------------------------------------------
-- The signpost on the map: pick what shows
---------------------------------------------------------------------------
local button, menu
local function Menu()
  local U = ns.UI
  menu = CreateFrame("Frame", "LastWatchPlacesMenu", WorldMapFrame, U.BT)
  menu:SetFrameStrata("DIALOG"); menu:EnableMouse(true); menu:SetClampedToScreen(true)
  U.Skin(menu, U.NAVY, U.GOLDC, 14)
  local h = GL.Text(menu, "GameFontNormalLarge"); h:SetPoint("TOPLEFT", 14, -12); h:SetText("Places on the map")
  local x = CreateFrame("Button", nil, menu, "UIPanelCloseButton"); x:SetPoint("TOPRIGHT", -2, -2)
  menu.checks = {}
  local function Check(label, get, set, tip, y, col)
    local c = GL.Check(menu, label, get, function(v) set(v); PL.Sync(); GM.dirty = true end, tip)
    c:SetPoint("TOPLEFT", 10 + (col or 0) * 176, y)
    menu.checks[#menu.checks + 1] = c
  end
  Check("Show places", function() return Set().show end, function(v) Set().show = v end, "Turns them all on or off. Your picks below are kept.", -36)
  Check("Only trainers I can use", function() return Set().mine end, function(v) Set().mine = v end, "Your class and your professions, plus weapon masters and riding.", -36, 1)
  for i, k in ipairs(KINDS) do
    Check(k[2], function() return PL.On(k[1]) end, function(v) Set().kinds[k[1]] = v; if v then Set().show = true end end, nil, -66 - math.floor((i - 1) / 2) * 24, (i - 1) % 2)
  end
  local rows = math.ceil(#KINDS / 2)
  local b = U.Button(menu, "Find anything", 344, function() menu:Hide(); if ns.Find then ns.Find.Open() end end)
  b.tip = "Type a name, an item or a place, and go straight to it."
  b:SetPoint("TOPLEFT", 14, -72 - rows * 24)
  menu:SetSize(372, 112 + rows * 24)
  menu:Hide()
end
function PL.Sync()
  if button then button.icon:SetDesaturated(not Set().show); button.icon:SetAlpha(Set().show and 1 or 0.45) end
  if menu then for _, c in ipairs(menu.checks) do c.Sync() end end
end
function PL.MapButton(after)
  if button or not after then return end
  button = CreateFrame("Button", nil, WorldMapFrame)
  button:SetSize(26, 26)
  button:SetPoint("LEFT", after, "RIGHT", 6, 0)
  button:SetFrameLevel(after:GetFrameLevel())
  button.icon = button:CreateTexture(nil, "ARTWORK"); button.icon:SetAllPoints(); button.icon:SetTexture(OWN .. "MapSheet")
  button:SetScript("OnClick", function()
    GameTooltip:Hide()
    if not menu then Menu() end
    if menu:IsShown() then return menu:Hide() end
    menu:ClearAllPoints(); menu:SetPoint("BOTTOMLEFT", button, "TOPLEFT", 0, 6)
    PL.Sync(); menu:Show()
  end)
  button:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:AddLine("Places on the map", 0.83, 0.69, 0.22)
    GameTooltip:AddLine("Trainers, flight masters, inns, mailboxes, dungeons and more. Click to pick what shows.", 1, 1, 1, true)
    GameTooltip:Show()
  end)
  button:SetScript("OnLeave", function() GameTooltip:Hide() end)
  button:SetScript("OnShow", PL.Sync)
  button:SetScript("OnHide", function() if menu then menu:Hide() end end)
  PL.Sync()
  PL.button = button
end

---------------------------------------------------------------------------
-- Learning new ones
---------------------------------------------------------------------------
-- Already have one of these about here (or this very person)? Then there's nothing to learn.
local function Known(kind, m, x, y, name)
  for _, p in ipairs(OnMap(m) or {}) do
    if p.kind == kind and ((name ~= "" and p.name == name) or math.abs(p.x - x) + math.abs(p.y - y) < (kind == "mail" and 0.02 or 0.012)) then return true end
  end
  return false
end
function PL.Learn(kind, name, what, side, m, x, y)
  if not IsInGuild() or not KIND[kind] then return end
  if not m then m, x, y = GM.Where() end
  if not m then return end
  name = type(name) == "string" and not (issecretvalue and issecretvalue(name)) and ns.Line(name):sub(1, 60) or ""
  if name == "" and kind ~= "mail" then return end
  if Known(kind, m, x / 10000, y / 10000, name) then return end
  local id = kind .. "#" .. m .. "#" .. math.floor(x / 100) .. "#" .. math.floor(y / 100)
  if Bd.Get("place", id) then return end
  local ok, why = Bd.Write("place", id, { kind = kind, name = name ~= "" and name or "Mailbox", what = what, side = side or 0, m = m, x = x, y = y })
  ns.Log("places", ok and ("learned a " .. KIND[kind].one .. ": " .. name .. " on map " .. m) or ("couldn't save a " .. kind .. ": " .. tostring(why)))
  return ok
end

local function Npc() return UnitName and UnitName("npc") end
local function Mine() return Side() end           -- if they'll deal with me, they're on my side or on nobody's
ns.On("TAXIMAP_OPENED", function() PL.Learn("flight", Npc(), nil, Mine()) end)
ns.On("BANKFRAME_OPENED", function() PL.Learn("bank", Npc(), nil, Mine()) end)
ns.On("AUCTION_HOUSE_SHOW", function() PL.Learn("auction", Npc(), nil, Mine()) end)
ns.On("PET_STABLE_SHOW", function() PL.Learn("stable", Npc(), nil, Mine()) end)
ns.On("CONFIRM_BINDER", function() PL.Learn("inn", Npc(), nil, Mine()) end)
ns.On("MAIL_SHOW", function() PL.Learn("mail", "", nil, 0) end)
ns.On("MERCHANT_SHOW", function() if CanMerchantRepair and CanMerchantRepair() then PL.Learn("repair", Npc(), nil, Mine()) end end)
ns.On("TRAINER_SHOW", function()
  local who = Npc()
  if not who then return end
  if IsTradeskillTrainer and IsTradeskillTrainer() then
    local line = GetTrainerServiceSkillLine and select(2, pcall(GetTrainerServiceSkillLine, 1))
    if type(line) == "string" and ns.Profile.PROFESSIONS[line] then PL.Learn("prof", who, line, Mine()) end
  elseif IsTradeskillTrainer then PL.Learn("class", who, MyClass(), Mine()) end
end)

-- Walking into a dungeon: the door is where you last stood outside.
local door
ns.On("PLAYER_ENTERING_WORLD", function()
  ns.After(1.5, function()
    local ok, inside, kind = pcall(IsInInstance or function() end)
    if ok and inside and (kind == "party" or kind == "raid") and door and GetTime() - door.t < 45 then
      local name = GetInstanceInfo and GetInstanceInfo()
      if type(name) == "string" and name ~= "" and not PL.Dungeon(name) then PL.Learn("dungeon", name, nil, 0, door.m, door.x, door.y) end
    end
  end)
end)
ns.OnReady(function()
  C_Timer.NewTicker(3, ns.Guard("dungeon door", function()
    local m, x, y = GM.Where()
    if m then door = { m = m, x = x, y = y, t = GetTime() } end
  end))
end)

function PL.Status()
  local found = #Bd.List("place")
  return #PL.All() .. " places known (" .. found .. " found by the guild), " .. (PL.shown or 0) .. " drawn last"
end
