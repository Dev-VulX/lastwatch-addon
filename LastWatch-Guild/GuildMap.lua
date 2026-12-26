-- Last Watch: guildies on the world map, and pins for calls for help. (1.29.0)
--
-- Where people are: everyone with the add-on who's sharing shows as their class icon. Point at one for name, level and class.
--   * Traffic stays light: nobody sends their spot unless a guildie has the map open. Opening it sends "I'm looking" (message q); add-ons
--     answer with their spot (l), then again only if they've moved, until nobody has looked for 45 seconds.
--   * Nothing is ever sent from a dungeon, raid or battleground. Going in takes you off the map.
--   * Share where I am: your own switch. Turning it off takes you off everyone's map right away.
--   * Only the guild channel is used, so only Last Watch gets it.
-- Help pins: Help and Getting ganked (Grudge.lua) send the spot with the call. The pin stays for five minutes.
--
-- The icons are plain frames of our own laid over the map. Nothing of the game's map code is changed or hooked, and the
-- icons let every click through, so dragging, zooming and quest pins work as before.
local _, ns = ...
local IsInGuild = ns.InGuild              -- Last Watch only (Core.lua)
local C = ns.Comm
local GL = ns.GuildLife
local GM = {}
ns.GuildMap = GM

local LOOK_FOR, ASK_AGAIN, STALE, HELP_FOR = 45, 25, 180, 300
local layer, tip, toggle, pins, used
local people, calls = {}, {}              -- name -> { m, x, y, t }; list of help calls, newest first
GM.people, GM.calls = people, calls

local function Set()
  local s = ns.db.settings
  s.map = s.map or { share = true, show = true, help = true }
  return s.map
end
GM.Settings = Set
local function Secret(v) return issecretvalue and issecretvalue(v) end

---------------------------------------------------------------------------
-- Where I am
---------------------------------------------------------------------------
-- map id, x, y (0 to 10000), or nil when the game doesn't say or we're somewhere private.
function GM.Where()
  if IsInInstance and IsInInstance() then return nil, "in a dungeon, raid or battleground" end
  if not (C_Map and C_Map.GetBestMapForUnit and C_Map.GetPlayerMapPosition) then return nil, "no map functions" end
  local ok, map = pcall(C_Map.GetBestMapForUnit, "player")
  if not ok or Secret(map) or type(map) ~= "number" then return nil, "the game didn't say which map" end
  local ok2, pos = pcall(C_Map.GetPlayerMapPosition, map, "player")
  if not ok2 or not pos then return nil, "the game didn't give a spot" end
  local x, y = pos.x, pos.y
  if pos.GetXY then x, y = pos:GetXY() end
  if Secret(x) or Secret(y) or type(x) ~= "number" or type(y) ~= "number" or (x == 0 and y == 0) then return nil, "the game didn't give a spot" end
  return map, math.floor(x * 10000 + 0.5), math.floor(y * 10000 + 0.5)
end

---------------------------------------------------------------------------
-- Sending
---------------------------------------------------------------------------
local lookedAt, sent, sentAt, onMap = -999, nil, 0, false
local told = {}                           -- already written in the debug log this session
GM.sentCount, GM.gotCount = 0, 0

local function Hide(why)
  if not onMap then return end
  onMap, sent = false, nil
  C.Send("l", "0", "GUILD")
  ns.Log("map", "off the guild's map: " .. why)
end

-- force: someone just started looking, so send even if we haven't moved.
local function SendSpot(force)
  if not IsInGuild() then return end
  if not Set().share then return Hide("sharing is off") end
  local m, x, y = GM.Where()
  if not m then return Hide(x or "no spot") end
  if not force and GetTime() - lookedAt > LOOK_FOR then return end
  if C.Queued and C.Queued("l") then return end        -- the last one hasn't gone out yet (in a fight, for one)
  local moved = not sent or sent.m ~= m or math.abs(sent.x - x) + math.abs(sent.y - y) > 40
  if not force and not moved and GetTime() - sentAt < 60 then return end
  sent, sentAt = { m = m, x = x, y = y }, GetTime()
  C.Send("l", m .. "," .. x .. "," .. y, "GUILD")
  GM.sentCount = GM.sentCount + 1
  if not onMap then ns.Log("map", "on the guild's map (map " .. m .. ")") end
  onMap = true
end
GM._SendSpot = SendSpot

-- The more people online with the add-on, the further apart the updates.
local function Gap()
  local n = 0
  for _ in pairs(people) do n = n + 1 end
  return 5 + math.min(15, math.floor(n / 4))
end

C.On("q", function(sender)
  if not ns.Sync.InGuild(sender) then return end
  local fresh = GetTime() - lookedAt > LOOK_FOR
  lookedAt = GetTime()
  GM.askedBy, GM.askedAt = sender, GetTime()
  -- asked again: answer again, in case the first one didn't make it
  if fresh or GetTime() - sentAt > 45 then ns.After(0.2 + math.random() * 2, function() SendSpot(true) end) end
end)

C.On("l", function(sender, payload)
  if not ns.Sync.InGuild(sender) then return end
  GM.gotCount = GM.gotCount + 1
  if payload == "0" then people[sender] = nil; GM.dirty = true; return end
  local m, x, y = tostring(payload):match("^(%d+),(%d+),(%d+)$")
  m, x, y = tonumber(m), tonumber(x), tonumber(y)
  if not m or m > 100000 or x > 10000 or y > 10000 then return end
  if not told[sender] then told[sender] = true; ns.Log("map", "on your map now: " .. sender .. " (map " .. m .. ")") end
  people[sender] = { m = m, x = x / 10000, y = y / 10000, t = GetTime() }
  GM.dirty = true
end)

local lastAsk = -999
function GM.Look()
  if not IsInGuild() or not Set().show or GetTime() - lastAsk < ASK_AGAIN then return end
  if C.Queued and C.Queued("q") then return end
  lastAsk = GetTime()
  C.Send("q", "1", "GUILD")
  GM.lookAt = GetTime()
end

-- One line on Guild life > Map that says what's happening, so a photo of it is enough to find a problem.
function GM.Status()
  local m, x, y = GM.Where()
  local n = 0
  for _ in pairs(people) do n = n + 1 end
  local function Ago(t) return t and (math.floor(GetTime() - t) .. "s ago") or "not yet" end
  local wait = C.Pending()
  local ids = {}
  for name, s in pairs(people) do if #ids < 3 then ids[#ids + 1] = (name:match("^(%S+)") or name) .. " " .. s.m end end
  -- where the first icon really ended up on the screen, next to the map itself
  local spot = ""
  local p = pins[1]
  if p and (GM.drawn or 0) > 0 then
    local function N(v) return type(v) == "number" and not Secret(v) and math.floor(v + 0.5) or "?" end
    pcall(function()
      local e, c = p:GetEffectiveScale(), WorldMapFrame.ScrollContainer
      local x, y = p:GetCenter()
      spot = ", icon " .. (p:IsVisible() and "on" or "off") .. " at " .. N(x and x * e) .. "," .. N(y and y * e) .. " size " .. N(p:GetWidth() * e) .. " level " .. N(p:GetFrameLevel()) .. " " .. tostring(p:GetFrameStrata())
      local l, b, w, h = c:GetRect(); local ce = c:GetEffectiveScale()
      spot = spot .. " map " .. N(l and l * ce) .. "," .. N(b and b * ce) .. " " .. N(w and w * ce) .. "x" .. N(h and h * ce)
    end)
  end
  return "Last map open: " .. tostring(GM.lastMap or "none") .. ", " .. (GM.drawn or 0) .. " drawn" .. (#ids > 0 and (" (" .. table.concat(ids, ", ") .. ")") or "") .. spot .. "  ·  You: " .. (not Set().share and "not sharing" or m and ((GM.MapName(m) or ("map " .. m)) .. string.format(" %.0f, %.0f", x / 100, y / 100)) or tostring(x))
    .. "  ·  asked " .. Ago(GM.lookAt) .. (C.Queued("q") and " (waiting to go out)" or "") .. "  ·  heard " .. GM.gotCount .. " spots, " .. n .. " people"
    .. "  ·  last asked by " .. (GM.askedBy and (GM.askedBy .. " " .. Ago(GM.askedAt)) or "nobody") .. "  ·  sent " .. GM.sentCount
    .. "  ·  " .. wait .. " messages waiting, " .. C.stats.held .. " held back" .. (C.stats.last and (" (" .. C.stats.last .. ")") or "")
    .. ((InCombatLockdown and InCombatLockdown()) and "  ·  in a fight, nothing goes out until it's over" or "")
end

function GM.SetShare(on)
  Set().share = on
  ns.Log("map", "share where I am: " .. (on and "on" or "off"))
  if on then SendSpot(false) else Hide("you turned sharing off") end
end

---------------------------------------------------------------------------
-- Calls for help
---------------------------------------------------------------------------
function GM.AddCall(call)
  call.t = GetTime()
  for i = #calls, 1, -1 do if calls[i].who == call.who then table.remove(calls, i) end end
  table.insert(calls, 1, call)
  while #calls > 10 do table.remove(calls) end
  GM.dirty = true
  if call.m then ns.Log("map", "help pin for " .. call.who .. " on map " .. call.m) else ns.Log("map", "help call from " .. call.who .. " came without a spot") end
end
function GM.EndCall(who)
  local had = false
  for i = #calls, 1, -1 do if calls[i].who == who then table.remove(calls, i); had = true end end
  if had then GM.dirty = true end
  return had
end
function GM.Calls()
  for i = #calls, 1, -1 do if GetTime() - calls[i].t > 1800 then table.remove(calls, i) end end
  return calls
end

---------------------------------------------------------------------------
-- From one map to another
---------------------------------------------------------------------------
-- Where a spot on map `from` is on the map being looked at, or nil if it isn't on it. A zone only shows its own
-- people; a continent or the whole world shows everyone it can place.
local kindOf = {}
local function MapType(id)
  if kindOf[id] == nil then
    local ok, info = pcall(C_Map.GetMapInfo, id)
    kindOf[id] = ok and info and { type = info.mapType or 9, name = info.name, parent = info.parentMapID } or false
  end
  return kindOf[id]
end
function GM.MapName(id) local i = id and C_Map and C_Map.GetMapInfo and MapType(id); return i and i.name or nil end
local function Inside(child, parent)
  for _ = 1, 8 do
    local i = MapType(child)
    if not i or not i.parent or i.parent == 0 then return false end
    if i.parent == parent then return true end
    child = i.parent
  end
  return false
end
function GM.Convert(from, x, y, to)
  if from == to then return x, y end
  local info, home = MapType(to), MapType(from)
  if not info then return nil end
  -- The game can have two map numbers for one zone (the one you're standing on, and the one you click through to), so the
  -- number alone can't settle it. A zone shows anyone whose spot falls on it; a cave or a floor only its own people.
  local same = home and home.name and home.name ~= "" and home.name == info.name and info.type >= 3
  if info.type > 3 and not same and not Inside(from, to) then return nil end
  local px, py = GM._World(from, x, y, to)
  if px then return px, py end
  if same then return x, y end
  return nil
end
function GM._World(from, x, y, to)
  if not (C_Map.GetWorldPosFromMapPos and C_Map.GetMapPosFromWorldPos and CreateVector2D) then return nil end
  local ok, continent, world = pcall(C_Map.GetWorldPosFromMapPos, from, CreateVector2D(x, y))
  if not ok or not continent or not world or Secret(continent) then return nil end
  local ok2, map, pos = pcall(C_Map.GetMapPosFromWorldPos, continent, world, to)
  if not ok2 or map ~= to or not pos then return nil end
  local px, py = pos.x, pos.y
  if pos.GetXY then px, py = pos:GetXY() end
  if Secret(px) or type(px) ~= "number" or px < 0 or px > 1 or py < 0 or py > 1 then return nil end
  return px, py
end

---------------------------------------------------------------------------
-- The icons
---------------------------------------------------------------------------
layer, tip, toggle, pins, used = nil, nil, nil, {}, 0

local function Pin()
  used = used + 1
  local p = pins[used]
  if p then return p end
  p = CreateFrame("Frame", nil, layer)
  p:SetSize(24, 24)
  p.ring = p:CreateTexture(nil, "BACKGROUND"); p.ring:SetAllPoints()
  p.ring:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask"); p.ring:SetVertexColor(0.83, 0.69, 0.22)
  p.icon = p:CreateTexture(nil, "ARTWORK"); p.icon:SetPoint("TOPLEFT", 2, -2); p.icon:SetPoint("BOTTOMRIGHT", -2, 2)
  p:EnableMouse(true)
  if p.SetMouseClickEnabled then p:SetMouseClickEnabled(false) end        -- clicks belong to the map
  if p.SetMouseMotionEnabled then p:SetMouseMotionEnabled(true) end
  p:SetScript("OnEnter", function(self) GM.ShowTip(self) end)
  p:SetScript("OnLeave", function() if tip then tip:Hide() end end)
  pins[used] = p
  return p
end

local function LineFor(name)
  local r = ns.Announce and ns.Announce.Roster and ns.Announce.Roster()[name] or {}
  local rec = ns.db.members[name] or {}
  local class = r.classFile or r.class or rec.class
  local level = r.level or rec.level
  return GL.ClassColor(class) .. name .. "|r", (level and (level .. " ") or "") .. (rec.className or (class and class:sub(1, 1) .. class:sub(2):lower()) or "")
end

-- Several icons can sit on top of each other, so the tooltip lists everyone under the mouse.
function GM.ShowTip(self)
  tip = tip or CreateFrame("GameTooltip", "LastWatchMapTooltip", UIParent, "GameTooltipTemplate")
  tip:SetOwner(self, "ANCHOR_RIGHT")
  tip:ClearLines()
  for i = 1, used do
    local p = pins[i]
    if p:IsShown() and math.abs(p.px - self.px) < 12 and math.abs(p.py - self.py) < 12 then
      if p.kills then ns.Kills.Tip(tip, p.kills)
      elseif p.place then ns.Places.Tip(tip, p.place)
      elseif p.call then
        local c = p.call
        tip:AddLine(c.text, 1, 0.4, 0.3, true)
        tip:AddLine(math.max(0, math.floor((GetTime() - c.t) / 60)) .. " min ago. Whisper them to help.", 0.7, 0.7, 0.7)
      else
        local a, b = LineFor(p.who)
        tip:AddDoubleLine(a, b, 1, 1, 1, 0.85, 0.85, 0.85)
      end
    end
  end
  tip:Show()
end

local function Place(p, x, y, w, h, scale)
  p:SetScale(1 / scale)
  p.px, p.py = x * w * scale, y * h * scale               -- in screen terms, to tell which ones overlap
  p:ClearAllPoints()
  p:SetPoint("CENTER", layer, "TOPLEFT", x * w * scale, -y * h * scale)
  p:Show()
end

-- Above everything the game draws on a zone (its own pins start around 2000 and the number moves), but under the arrows for
-- you and your group. Set again on every draw, because the game moves its own pins' levels around when the map changes.
local function Levels()
  local people_, help
  local ok, m = pcall(function() return WorldMapFrame:GetPinFrameLevelsManager() end)
  if ok and type(m) == "table" and m.GetFrameLevelStart then
    pcall(function()
      people_ = m:GetFrameLevelStart("PIN_FRAME_LEVEL_GROUP_MEMBER") - 1
      help = m:GetValidFrameLevel("PIN_FRAME_LEVEL_TOPMOST") + 5
    end)
  end
  if type(people_) ~= "number" or people_ < 1000 then people_ = 2900 end
  if type(help) ~= "number" or help <= people_ then help = people_ + 50 end
  return math.min(people_, 9000), math.min(help, 9100)
end

function GM.Draw()
  if not layer then return end
  used = 0
  local low, high = Levels()
  if layer.SetFrameStrata and WorldMapFrame.GetCanvas then
    local st = WorldMapFrame:GetCanvas():GetFrameStrata()
    if st and layer:GetFrameStrata() ~= st then layer:SetFrameStrata(st) end
  end
  local ok, map = pcall(WorldMapFrame.GetMapID, WorldMapFrame)
  if ok and type(map) == "number" and IsInGuild() then
    local w, h = layer:GetSize()
    local sc = WorldMapFrame.GetCanvasScale and WorldMapFrame:GetCanvasScale() or 1
    if not sc or sc <= 0 then sc = 1 end
    if Set().show then
      for name, s in pairs(people) do
        local age = GetTime() - s.t
        if age > STALE * 2 or not ns.Sync.InGuild(name) then people[name] = nil
        else
          local x, y = GM.Convert(s.m, s.x, s.y, map)
          if x then
            local p = Pin()
            p.who, p.call, p.kills, p.place = name, nil, nil, nil
            p.ring:Show(); p:SetHitRectInsets(0, 0, 0, 0); p.icon:SetVertexColor(1, 1, 1)
            local r = ns.Announce and ns.Announce.Roster and ns.Announce.Roster()[name] or {}
            local class = r.classFile or r.class or (ns.db.members[name] or {}).class
            local t = class and CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[class]
            if t then p.icon:SetTexture("Interface\\TargetingFrame\\UI-Classes-Circles"); p.icon:SetTexCoord(t[1], t[2], t[3], t[4])
            else ns.SetCrest(p.icon, true); p.icon:SetTexCoord(0, 1, 0, 1) end
            p:SetAlpha(age > STALE and 0.45 or 1)
            p:SetSize(20, 20); p:SetFrameLevel(low)       -- small, so it never hides the zone or a quest pin
            Place(p, x, y, w, h, sc)
          end
        end
      end
    end
    if Set().help then
      for _, c in ipairs(calls) do
        if c.m and GetTime() - c.t < HELP_FOR then
          local x, y = GM.Convert(c.m, c.x, c.y, map)
          if x then
            local p = Pin()
            p.who, p.call, p.kills, p.place = c.who, c, nil, nil
            p.ring:Show(); p:SetHitRectInsets(0, 0, 0, 0); p.icon:SetVertexColor(1, 1, 1)
            p.icon:SetTexture(c.k == "gank" and "Interface\\Icons\\Ability_DualWield" or "Interface\\Icons\\Ability_Warrior_BattleShout")
            p.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
            p:SetAlpha(1); p:SetSize(34, 34); p:SetFrameLevel(high)
            Place(p, x, y, w, h, sc)
          end
        end
      end
    end
    if ns.Kills then ns.Safe("kills draw", ns.Kills.Draw, map, w, h, sc, math.max(1, low - 1), Pin, Place) end
    if ns.Places then ns.Safe("places draw", ns.Places.Draw, map, w, h, sc, math.max(1, low - 2), Pin, Place) end
    GM.drawn, GM.lastMap, GM.lastScale = used, map, sc
  end
  for i = used + 1, #pins do pins[i]:Hide() end
  GM.dirty = false
end

local function Toggle()
  toggle = CreateFrame("Button", nil, WorldMapFrame)
  toggle:SetSize(30, 30)
  toggle:SetPoint("BOTTOMLEFT", WorldMapFrame.ScrollContainer, "BOTTOMLEFT", 8, 17)          -- leaves the bottom line free for the "Player: x, y" some add-ons write there
  toggle:SetFrameLevel(layer:GetFrameLevel() + 20)
  toggle.icon = toggle:CreateTexture(nil, "ARTWORK"); toggle.icon:SetAllPoints(); ns.SetCrest(toggle.icon, true)
  toggle.Sync = function() toggle.icon:SetDesaturated(not Set().show); toggle.icon:SetAlpha(Set().show and 1 or 0.6) end
  toggle:SetScript("OnClick", function()
    Set().show = not Set().show
    ns.Log("map", "guildies on the map: " .. (Set().show and "shown" or "hidden"))
    toggle.Sync(); lastAsk = -999; GM.Look(); GM.Draw()
    ns.Print(Set().show and "Guildies are showing on your map." or "Guildies are hidden on your map. Click the shield again to bring them back.")
    if ns.RefreshWindow then ns.RefreshWindow() end
  end)
  toggle:SetScript("OnEnter", function(self)
    tip = tip or CreateFrame("GameTooltip", "LastWatchMapTooltip", UIParent, "GameTooltipTemplate")
    tip:SetOwner(self, "ANCHOR_RIGHT"); tip:ClearLines()
    tip:AddLine(Set().show and "Guildies are on the map" or "Guildies are hidden", 0.83, 0.69, 0.22)
    tip:AddLine("Click to " .. (Set().show and "hide" or "show") .. " them. To stop sharing your own spot: Last Watch window, Guild life, Map.", 1, 1, 1, true)
    -- Everyone sharing, wherever they are: a zone map only shows its own people.
    local n = 0
    for name, s in pairs(people) do
      if n < 15 then local a = LineFor(name); tip:AddDoubleLine(a, GM.MapName(s.m) or "", 1, 1, 1, 0.8, 0.8, 0.8) end
      n = n + 1
    end
    if n == 0 then tip:AddLine("Nobody else is sharing right now.", 0.7, 0.7, 0.7) end
    tip:Show()
  end)
  toggle:SetScript("OnLeave", function() if tip then tip:Hide() end end)
end

local shownAt
local function Build()
  if layer or not (WorldMapFrame and WorldMapFrame.GetCanvas and WorldMapFrame.ScrollContainer) then return layer ~= nil end
  layer = CreateFrame("Frame", nil, WorldMapFrame:GetCanvas())
  layer:SetAllPoints()
  layer:SetFrameLevel(math.min(9000, (WorldMapFrame:GetCanvas():GetFrameLevel() or 0) + 2500))
  layer:EnableMouse(false)
  Toggle()
  if ns.Kills then ns.Safe("kills button", ns.Kills.MapButton, toggle) end
  if ns.ZoneLevels then
    local got = ns.Safe("zone levels", ns.ZoneLevels.Build)
    if got == false then ns.Log("map", "couldn't find the zone name at the top of the map, so no zone levels") end
  end
  if ns.Places then ns.Safe("places button", ns.Places.MapButton, ns.Kills and ns.Kills.button or toggle) end
  layer:SetScript("OnShow", function() shownAt = GetTime(); toggle.Sync(); GM.Look(); GM.Draw() end)
  layer:SetScript("OnHide", function() if tip then tip:Hide() end end)
  local since = 0
  layer:SetScript("OnUpdate", function(_, dt)
    since = since + dt
    if since < 0.25 then return end
    since = 0
    local ok, map = pcall(WorldMapFrame.GetMapID, WorldMapFrame)
    local sc = WorldMapFrame.GetCanvasScale and WorldMapFrame:GetCanvasScale() or 1
    if GM.dirty or (ok and map ~= GM.lastMap) or sc ~= GM.lastScale or GetTime() - (GM.drewAt or 0) > 5 then
      GM.drewAt = GetTime()
      ns.Safe("map draw", GM.Draw)
    end
    GM.Look()
  end)
  GM.layer, GM.toggle = layer, toggle
  ns.Log("map", "map layer ready")
  if layer:IsVisible() then toggle.Sync(); GM.Look(); GM.Draw() end
  return true
end
GM.Build = Build

-- Opens the world map on someone's spot. Not in a fight: the game doesn't let add-ons touch the map then.
function GM.Open(map)
  if not map then return ns.Print("There's no exact spot for that one.") end
  if InCombatLockdown and InCombatLockdown() then return ns.Print("Not in a fight. Try again when you're out of it.") end
  -- C_Map's version opens the game's own map without add-on code running inside it, which can upset the map afterwards.
  if C_Map and C_Map.OpenWorldMap and pcall(C_Map.OpenWorldMap, map) and WorldMapFrame and WorldMapFrame:IsShown() then return end
  if OpenWorldMap then pcall(OpenWorldMap, map)
  elseif WorldMapFrame then
    if not WorldMapFrame:IsShown() and ToggleWorldMap then pcall(ToggleWorldMap) end
    pcall(WorldMapFrame.SetMapID, WorldMapFrame, map)
  end
end

ns.On("ADDON_LOADED", function(name) if name == "Blizzard_WorldMap" and ns.db then ns.Safe("map build", Build) end end)
ns.On("PLAYER_ENTERING_WORLD", function() ns.After(2, function() SendSpot(false) end) end)
ns.OnReady(function()
  if not Build() then ns.Log("map", "the world map isn't loaded yet; waiting for it") end
  local wait = 0
  C_Timer.NewTicker(1, ns.Guard("map spot", function()
    wait = wait - 1
    if wait > 0 then return end
    wait = Gap()
    SendSpot(false)
  end))
  if not ns.db.settings.mapTold then
    ns.After(25, function()
      if not IsInGuild() then return end
      ns.db.settings.mapTold = true
      ns.Print("New: guildies with the add-on show on each other's world map, never from inside dungeons or battlegrounds. Don't want to be on it? Guild life > Map.")
    end)
  end
end)
ns.On("GUILD_ROSTER_UPDATE", function()
  local roster = ns.Announce and ns.Announce.Roster and ns.Announce.Roster()
  if not roster then return end
  for name in pairs(people) do if roster[name] and roster[name].online == false then people[name] = nil; GM.dirty = true end end
  for i = #calls, 1, -1 do local r = roster[calls[i].who]; if r and r.online == false and GetTime() - calls[i].t > 90 then table.remove(calls, i); GM.dirty = true end end
end)

---------------------------------------------------------------------------
-- Guild life > Map
---------------------------------------------------------------------------
local ui = {}
GL.Add("map", "Map", "Interface\\Icons\\INV_Misc_Map_01", function(p)
  local h = GL.Text(p, "GameFontNormalLarge"); h:SetPoint("TOPLEFT", 4, -4); h:SetText("Guildies on the world map")
  local t = GL.Text(p, "GameFontHighlight"); t:SetPoint("TOPLEFT", h, "BOTTOMLEFT", 0, -8); t:SetPoint("RIGHT", -6, 0)
  t:SetText("Open your map and everyone sharing shows as their class icon. Point at one to see who it is.")
  ui.show = GL.Check(p, "Show guildies on my map", function() return Set().show end, function(v) Set().show = v; if toggle then toggle.Sync() end; lastAsk = -999; GM.dirty = true end,
    "The shield in the corner of the map does the same thing.")
  ui.show:SetPoint("TOPLEFT", t, "BOTTOMLEFT", -4, -12)
  ui.share = GL.Check(p, "Share where I am with the guild", function() return Set().share end, GM.SetShare,
    "Only guildies with the add-on see it. Never from inside a dungeon, raid or battleground.")
  ui.share:SetPoint("TOPLEFT", ui.show, "BOTTOMLEFT", 0, -4)
  ui.help = GL.Check(p, "Put a pin on my map when a guildie calls for help", function() return Set().help end, function(v) Set().help = v; GM.dirty = true end)
  ui.help:SetPoint("TOPLEFT", ui.share, "BOTTOMLEFT", 0, -4)
  ui.look = ns.UI.Button(p, "Who's out there?", 150, function() lastAsk = -999; lookedAt = GetTime(); if Set().show then GM.Look() else C.Send("q", "1", "GUILD") end; ns.After(4, function() if ns.RefreshWindow then ns.RefreshWindow() end end) end)
  ui.look:SetPoint("TOPRIGHT", -4, -2)
  ui.look.tip = "Asks everyone's add-on for their spot. Takes a few seconds."
  ui.status = GL.Text(p, "GameFontDisableSmall"); ui.status:SetPoint("BOTTOMLEFT", 6, 2); ui.status:SetPoint("BOTTOMRIGHT", -6, 2)
  if ui.status.SetWordWrap then ui.status:SetWordWrap(true) end
  local tick = 0
  p:SetScript("OnUpdate", function(_, dt) tick = tick + dt; if tick > 1 then tick = 0; ui.status:SetText((ns.db.settings.debug or tostring(ns.VERSION):find("test")) and GM.Status() or "") end end)
  ui.list = GL.List(p, 34, function(r)
    r.name = GL.Text(r, "GameFontNormal"); r.name:SetPoint("LEFT", 6, 0); r.name:SetWidth(230); r.name:SetWordWrap(false)
    r.where = GL.Text(r, "GameFontHighlightSmall"); r.where:SetPoint("LEFT", r.name, "RIGHT", 6, 0); r.where:SetPoint("RIGHT", -110, 0); r.where:SetWordWrap(false)
    r.go = ns.UI.Button(r, "Show on map", 96, function() GM.Open(r.item.m) end)
    r.go:SetHeight(22); r.go:SetPoint("RIGHT", -6, 0)
  end, function(r, e)
    local a, b = LineFor(e.who)
    r.name:SetText(a .. "  " .. GL.GREY .. b .. "|r")
    r.where:SetText(GM.MapName(e.m) or "")
  end)
  ui.list.panel:SetPoint("TOPLEFT", ui.help, "BOTTOMLEFT", 4, -10)
  ui.list.panel:SetPoint("BOTTOMRIGHT", 0, 46)
end, function()
  ui.show.Sync(); ui.share.Sync(); ui.help.Sync()
  local l = {}
  for name, s in pairs(people) do if GetTime() - s.t < STALE * 2 then l[#l + 1] = { who = name, m = s.m } end end
  table.sort(l, function(a, b) return a.who < b.who end)
  ui.list:SetData(l, "Nobody yet. Open your map or click Who's out there, and give it a few seconds.")
end, 12)
