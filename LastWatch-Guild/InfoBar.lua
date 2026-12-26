-- Last Watch: the info bar. (1.30.0)
-- A thin line across the top of the screen with what you'd otherwise open five windows for. Off until you switch it on (Guild life >
-- Settings), and you pick what's on it. Point at something for more, click it to go there.
local _, ns = ...
local IsInGuild = ns.InGuild              -- Last Watch only (Core.lua)
local GL = ns.GuildLife
local GOLD, GREY, GREEN, RED = GL.GOLD, GL.GREY, GL.GREEN, GL.RED
local IB = {}
ns.InfoBar = IB

local function Set()
  local s = ns.db.settings
  s.infoBar = s.infoBar or { on = false, off = {} }
  s.infoBar.off = s.infoBar.off or {}
  return s.infoBar
end
local function Hidden(v) return issecretvalue and issecretvalue(v) end
local function Tab(i)
  if not (LastWatchFrame and LastWatchFrame:IsShown()) then ns.ToggleWindow() end
  ns.UI.ShowTab(i)
end

local function Online()
  local l = {}
  for name, r in pairs(ns.Announce.Roster()) do if r.online and name ~= ns.Me() then l[#l + 1] = { name = name, r = r } end end
  table.sort(l, function(a, b) return a.name < b.name end)
  return l
end
local function Durability()
  local worst, list = nil, {}
  for slot = 1, 18 do
    local ok, cur, most = pcall(GetInventoryItemDurability or function() end, slot)
    if ok and cur and most and not Hidden(cur) and most > 0 then
      local pct = math.floor(cur / most * 100 + 0.5)
      if not worst or pct < worst then worst = pct end
      if pct < 100 then list[#list + 1] = { slot = slot, pct = pct } end
    end
  end
  return worst, list
end
local function Bags()
  local Free, Slots = (C_Container and C_Container.GetContainerNumFreeSlots) or GetContainerNumFreeSlots, (C_Container and C_Container.GetContainerNumSlots) or GetContainerNumSlots
  if not Free then return nil end
  local free, all = 0, 0
  for bag = 0, 4 do
    local n, kind = Free(bag)
    if n and (kind == nil or kind == 0) then free = free + n; all = all + (Slots(bag) or 0) end    -- quivers and herb bags don't count
  end
  return free, all
end
local start = {}
-- key, what it's called, text(), tip(tooltip), click
local PARTS = {
  { "guild", "Guildies online", function() return #Online() .. " online" end, function(t)
      local l = Online()
      t:AddLine(#l == 0 and "Nobody else is on" or #l .. (#l == 1 and " guildie on" or " guildies on"), 0.83, 0.69, 0.22)
      for i, e in ipairs(l) do
        if i > 25 then t:AddLine("and " .. (#l - 25) .. " more", 0.6, 0.6, 0.6); break end
        t:AddDoubleLine(GL.ClassColor(e.r.class) .. e.name .. "|r " .. GREY .. (e.r.level or "") .. "|r", e.r.zone or "", 1, 1, 1, 0.8, 0.8, 0.8)
      end
    end, function() Tab(9) end },
  { "run", "Next run", function()
      local o = ns.Runs.List()[1]
      return o and (o.what .. " " .. ns.Runs.When(o.at)) or "none yet"
    end, function(t)
      t:AddLine("Dungeon and raid sign-ups", 0.83, 0.69, 0.22)
      for i, o in ipairs(ns.Runs.List()) do
        if i > 8 then break end
        local n = 0
        for _ in pairs(o.signups or {}) do n = n + 1 end
        t:AddDoubleLine(o.what, ns.Runs.When(o.at) .. ", " .. n .. " of " .. o.size, 1, 1, 1, 0.8, 0.8, 0.8)
      end
      t:AddLine("Click to sign up or post one.", 0.6, 0.6, 0.6)
    end, function() GL.Show("runs") end },
  { "armor", "Durability", function()
      local w = Durability()
      return w and ((w < 25 and RED or w < 50 and GOLD or "|cffffffff") .. w .. "%|r") or "?"
    end, function(t)
      local _, l = Durability()
      t:AddLine("Durability", 0.83, 0.69, 0.22)
      if #l == 0 then t:AddLine("Everything's good as new.", 1, 1, 1) end
      for _, e in ipairs(l) do t:AddDoubleLine((GetInventoryItemLink and GetInventoryItemLink("player", e.slot)) or "?", e.pct .. "%", 1, 1, 1, 1, 1, 1) end
      t:AddLine("Click for the nearest repair vendor.", 0.6, 0.6, 0.6)
    end, function() ns.Places.GoNearest("repair") end },
  { "bags", "Bag space", function() local f = Bags(); return f and ((f < 4 and RED or "|cffffffff") .. f .. "|r free") or "?" end, function(t)
      local f, a = Bags()
      t:AddLine("Bags", 0.83, 0.69, 0.22); t:AddLine((f or "?") .. " of " .. (a or "?") .. " spaces free", 1, 1, 1)
    end, function() if ToggleAllBags then pcall(ToggleAllBags) end end },
  { "gold", "Gold", function() local g = GetMoney and GetMoney(); return g and not Hidden(g) and ns.Ledger.MoneyText(g) or "?" end, function(t)
      t:AddLine("Gold", 0.83, 0.69, 0.22)
      local g = GetMoney and GetMoney() or 0
      if start.gold and not Hidden(g) then
        local d = g - start.gold
        t:AddLine(d == 0 and "Same as when you logged in" or (d > 0 and "Up " or "Down ") .. ns.Ledger.MoneyText(math.abs(d)) .. " since you logged in", 1, 1, 1)
      end
      if ns.Money and ns.Money.Known() then t:AddLine("The guild bank has " .. ns.Ledger.MoneyText(ns.Money.Gold()), 0.8, 0.8, 0.8) end
    end, function() Tab(7) end },
  { "xp", "Experience", function()
      local x, m = UnitXP and UnitXP("player"), UnitXPMax and UnitXPMax("player")
      if Hidden(x) or Hidden(m) then return false end            -- the game is hiding it for now: leave what's there
      if not x or not m or m == 0 then return nil end
      return math.floor(x / m * 100) .. "% to " .. ((UnitLevel("player") or 0) + 1)
    end, function(t)
      local x, m, r = UnitXP("player"), UnitXPMax("player"), GetXPExhaustion and GetXPExhaustion()
      t:AddLine("Experience", 0.83, 0.69, 0.22)
      if x and not Hidden(x) and m and m > 0 then t:AddLine(x .. " of " .. m, 1, 1, 1) end
      if r and not Hidden(r) and m and m > 0 then t:AddLine("Rested for another " .. math.floor(r / m * 100) .. "% of a level", 0.4, 0.7, 1) end
    end, function() Tab(3) end },
  { "spot", "Where you are", function()
      local m, x, y = ns.GuildMap.Where()
      local z = GetSubZoneText and GetSubZoneText() or ""
      if Hidden(z) then z = "" end
      if z == "" then z = GetRealZoneText and GetRealZoneText() or "" end
      if Hidden(z) then z = "" end
      return z, m and ("%d, %d"):format(math.floor(x / 100), math.floor(y / 100)) or ""
    end, function(t) t:AddLine("Where you are", 0.83, 0.69, 0.22)
      local z, sub = GetRealZoneText and GetRealZoneText() or "", GetSubZoneText and GetSubZoneText() or ""
      if not Hidden(z) and z ~= "" then t:AddLine((not Hidden(sub) and sub ~= "" and sub ~= z) and sub .. ", " .. z or z, 1, 1, 1) end
      t:AddLine("Click to see who's around on the map.", 0.6, 0.6, 0.6) end, function() ns.QuickMenu.Map() end },
  { "clock", "Clock", function() return (date("%I:%M %p"):gsub("^0", "")) end, function(t)
      local e = ns.Eastern()
      t:AddLine("Clock", 0.83, 0.69, 0.22)
      t:AddLine(("Raid night time (Eastern): %d:%02d %s"):format((e.h - 1) % 12 + 1, e.m, e.h < 12 and "AM" or "PM"), 1, 1, 1)
    end, function() if ToggleCalendar then pcall(ToggleCalendar) end end },
}
IB.PARTS = PARTS
-- Three groups: the guild on the left, where you are in the middle, and your own things on the right. Every part has a space of its own,
-- as wide as the longest thing it normally says, so nothing slides around when the words change. A name that's longer than its space
-- is cut short with dots, and the full thing is in the tooltip.
local LEFT, RIGHT = { "guild", "run" }, { "xp", "armor", "bags", "gold", "clock" }
local LABEL = { guild = "Guild", run = "Next run", xp = "XP", armor = "Armor", bags = "Bags", gold = "Gold" }
local ROOM = {
  guild = "88 online", run = "Blackfathom Deeps tomorrow 8:00 PM", armor = "100%", bags = "88 free", gold = "88g 88s 88c",
  xp = "88% to 88", clock = "10:08 PM",
}
local PLACE, SPOT = "Northshire Valley Vineyards", "88, 88"
local PAD, GAP, LEAST = 11, 8, 110
local CREST = 26                             -- the corner kept for the guild emblem
local function Say(key, text) return LABEL[key] and GOLD .. LABEL[key] .. "|r  " .. text or text end

local bar
local function Make()
  local U = ns.UI
  bar = CreateFrame("Frame", "LastWatchInfoBar", UIParent, U.BT)
  bar:SetHeight(24); bar:SetPoint("TOPLEFT", 0, 0); bar:SetPoint("TOPRIGHT", 0, 0); bar:SetFrameStrata("LOW")
  bar.bg = bar:CreateTexture(nil, "BACKGROUND"); bar.bg:SetAllPoints(); bar.bg:SetColorTexture(0.055, 0.060, 0.170, 0.88)
  bar.line = bar:CreateTexture(nil, "BORDER"); bar.line:SetHeight(1); bar.line:SetPoint("BOTTOMLEFT"); bar.line:SetPoint("BOTTOMRIGHT"); bar.line:SetColorTexture(U.GOLDC[1], U.GOLDC[2], U.GOLDC[3], 0.7)
  -- The guild emblem in the corner. Click it for the Last Watch window.
  local c = CreateFrame("Button", nil, bar)
  c:SetSize(CREST, 24); c:SetPoint("LEFT")
  c.icon = c:CreateTexture(nil, "ARTWORK"); ns.SetCrest(c.icon); c.icon:SetSize(21, 21); c.icon:SetPoint("CENTER", 2, 0.5)
  local glow = c:CreateTexture(nil, "HIGHLIGHT"); glow:SetAllPoints(); glow:SetColorTexture(1, 1, 1, 0.08)
  c:SetScript("OnClick", function() GameTooltip:Hide(); ns.Safe("info bar emblem", ns.ToggleWindow) end)
  c:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM", 0, -2); GameTooltip:ClearLines()
    GameTooltip:AddLine("Last Watch", 0.83, 0.69, 0.22); GameTooltip:AddLine("Click to open or close the window.", 0.6, 0.6, 0.6); GameTooltip:Show()
  end)
  c:SetScript("OnLeave", function() GameTooltip:Hide() end)
  bar.crest = c
  bar.parts = {}
  for i, part in ipairs(PARTS) do
    local b = CreateFrame("Button", nil, bar)
    b:SetHeight(24)
    b.text = GL.Text(b, "GameFontHighlightSmall"); b.text:SetPoint("LEFT", PAD, 0); b.text:SetJustifyH("LEFT")
    if b.text.SetWordWrap then b.text:SetWordWrap(false) end
    if part[1] == "spot" then         -- the place ends and the numbers start at the same spot, so walking doesn't move either
      b.text:ClearAllPoints(); b.text:SetJustifyH("RIGHT")
      b.at = GL.Text(b, "GameFontHighlightSmall"); b.at:SetTextColor(0.62, 0.62, 0.62); b.at:SetPoint("LEFT", b.text, "RIGHT", GAP, 0)
    end
    b.edge = b:CreateTexture(nil, "BORDER"); b.edge:SetSize(1, 12); b.edge:SetPoint("RIGHT"); b.edge:SetColorTexture(U.GOLDC[1], U.GOLDC[2], U.GOLDC[3], 0.35)
    local hl = b:CreateTexture(nil, "HIGHLIGHT"); hl:SetAllPoints(); hl:SetColorTexture(1, 1, 1, 0.08)
    b:SetScript("OnClick", function() GameTooltip:Hide(); ns.Safe("info bar " .. part[1], part[5]) end)
    b:SetScript("OnEnter", function(self) GameTooltip:SetOwner(self, "ANCHOR_BOTTOM", 0, -2); GameTooltip:ClearLines(); ns.Safe("info bar tip " .. part[1], part[4], GameTooltip); GameTooltip:Show() end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    bar.parts[i] = b
  end
end
-- How wide these words are, measured on a line nobody sees.
local function Wide(text)
  if not bar.ruler then bar.ruler = GL.Text(bar, "GameFontHighlightSmall"); bar.ruler:Hide() end
  bar.ruler:SetText(text)
  local w = bar.ruler:GetStringWidth()
  return type(w) == "number" and not Hidden(w) and w > 0 and math.ceil(w) or nil
end
local laid                                    -- what the line looked like when it was last laid out
local function LayOut()
  local screen, by = math.floor(bar:GetWidth() or 0), {}
  for _, b in ipairs(bar.parts) do if b:IsShown() then by[b.key] = b end end
  local left, right, all, mine, yours = {}, {}, {}, CREST, 0
  for _, k in ipairs(LEFT) do local b = by[k]; if b then left[#left + 1] = b; all[#all + 1] = b; b.wide = b.room; mine = mine + b.wide end end
  for _, k in ipairs(RIGHT) do local b = by[k]; if b then right[#right + 1] = b; all[#all + 1] = b; b.wide = b.room; yours = yours + b.wide end end
  local spot, place, spotAt = by.spot, 0, 0
  if spot then
    local num = Wide(SPOT) or 40
    place = Wide(PLACE) or 160
    local both = PAD * 2 + place + GAP + num
    -- A place name of the usual length sits in the middle of the screen, or as near to it as there's room for.
    spotAt = math.max(mine, math.min(math.floor(screen / 2) + 24 - place - PAD, screen - yours - both))
    if by.run and mine + both + yours > screen then           -- a narrow screen: the run gives up space first, then the place
      local cut = math.min(mine + both + yours - screen, by.run.wide - LEAST)
      if cut > 0 then by.run.wide = by.run.wide - cut; mine = mine - cut end
      spotAt = mine
    end
    local over = spotAt + both + yours - screen
    if over > 0 then place = math.max(50, place - over) end
    spot.wide = PAD * 2 + place + GAP + num
  elseif by.run and mine + yours > screen then
    by.run.wide = math.max(LEAST, by.run.wide - (mine + yours - screen))
  end
  local key = { screen, spotAt, place }
  for _, b in ipairs(all) do key[#key + 1] = b.key .. b.wide end
  key = table.concat(key, ",")
  if key == laid then return end
  laid = key
  local x = CREST
  for i, b in ipairs(left) do
    b:SetWidth(b.wide); b.text:SetWidth(b.wide - PAD * 2 + 4)
    b:ClearAllPoints(); b:SetPoint("LEFT", bar, "LEFT", x, 0); b.edge:SetShown(i < #left)
    x = x + b.wide
  end
  x = 0
  for i = #right, 1, -1 do
    local b = right[i]
    b:SetWidth(b.wide); b.text:SetWidth(b.wide - PAD * 2 + 4)
    b:ClearAllPoints(); b:SetPoint("RIGHT", bar, "RIGHT", -x, 0); b.edge:SetShown(i < #right)
    x = x + b.wide
  end
  if spot then
    spot:SetWidth(spot.wide); spot.text:SetWidth(place)
    spot:ClearAllPoints(); spot:SetPoint("LEFT", bar, "LEFT", spotAt, 0); spot.edge:Hide()
    spot.text:ClearAllPoints(); spot.text:SetPoint("LEFT", spot, "LEFT", PAD, 0)
  end
  ns.Log("infobar", "laid out: guild " .. mine .. ", place at " .. spotAt .. ", you " .. yours .. ", screen " .. screen)
end
function IB.Refresh()
  if not bar or not bar:IsShown() then return end
  for i, part in ipairs(PARTS) do
    local b, text, extra = bar.parts[i], nil, nil
    b.key = part[1]
    if not Set().off[part[1]] then
      local ok, v, more = pcall(part[3])
      if ok then text, extra = v, more end
      if text == false then text = b.said end
      if not ok and not b.told then b.told = true; ns.LogError("info bar " .. part[1], v) end
    end
    b:SetShown(text ~= nil)
    if text then
      local line = Say(b.key, text)
      if ROOM[b.key] then
        if not b.room then local w = Wide(Say(b.key, ROOM[b.key])); if w then b.room = w + PAD * 2 end end
        -- More than usual (100 gold, say): the space grows once and stays that way.
        local need = b.key ~= "run" and Wide(line)
        if need and need + PAD * 2 > (b.room or 0) then b.room = need + PAD * 2 end
        b.room = b.room or 100
      end
      if text ~= b.said then b.text:SetText(line) end
      if b.at then b.at:SetText(extra or "") end
    end
    b.said = text
  end
  LayOut()
end
function IB.On() return Set().on end
function IB.Shows(key) return not Set().off[key] end
function IB.SetShows(key, v) Set().off[key] = (not v) and true or nil; IB.Refresh() end
function IB.SetOn(v)
  Set().on = v and true or false
  if v and not bar then Make() end
  if bar then bar:SetShown(v and IsInGuild() and true or false) end
  IB.Refresh()
  ns.Log("infobar", v and "on" or "off")
end
ns.OnReady(function()
  ns.After(3, function() start.gold = GetMoney and GetMoney(); if Hidden(start.gold) then start.gold = nil end; if Set().on then IB.SetOn(true) end end)
  C_Timer.NewTicker(2, ns.Guard("info bar", IB.Refresh))
end)
