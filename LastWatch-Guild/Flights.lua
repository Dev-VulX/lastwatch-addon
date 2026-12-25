-- Last Watch: flight times. (1.30.0)
-- Point at a flight path to see how long it takes, and a small countdown while you're in the air. Nobody typed these in: your add-on
-- times every flight you take and shares it, so the first guildie to fly somewhere times it for everybody (shared board, kind "flight").
-- What you timed yourself always wins on your own screen. The way back counts as "about" until somebody flies it.
local _, ns = ...
local IsInGuild = ns.InGuild              -- Last Watch only (Core.lua)
local Bd, GL = ns.Board, ns.GuildLife
local Fl = {}
ns.Flights = Fl

local function Set()
  local s = ns.db.settings
  if s.flightBar == nil then s.flightBar = true end
  return s
end
local function Mine() ns.db.flights = ns.db.flights or {}; return ns.db.flights end
local function Side() return UnitFactionGroup and UnitFactionGroup("player") == "Horde" and "h" or "a" end
-- "Lakeshire, Redridge Mountains" -> "Lakeshire". Commas and equals signs would trip up the shared list.
local function Town(s) return type(s) == "string" and not (issecretvalue and issecretvalue(s)) and ns.Line(s):gsub("[,=].*$", ""):gsub("#", ""):sub(1, 34) or nil end
local function Id(from, to) return "f#" .. Side() .. "#" .. from .. "#" .. to end
local LOW, HIGH = 10, 1500                -- seconds a flight can take

Bd.Define("flight", {
  fields = { from = { "s", 34 }, to = { "s", 34 }, side = { "s", 1 }, secs = { "n", LOW, HIGH } },
  may = function(new, old, who)
    if new.gone then return Bd.IsOfficerName(who) or (old or new).by == who end
    if not (new.from and new.to and new.secs and (new.side == "a" or new.side == "h")) or new.id ~= "f#" .. new.side .. "#" .. new.from .. "#" .. new.to then return false end
    return new.by == who or Bd.IsOfficerName(who)
  end,
})

-- Seconds, and "mine", "guild" or "about" (the other way round). nil when nobody has flown it.
function Fl.Time(from, to)
  from, to = Town(from), Town(to)
  if not from or not to then return nil end
  local id, back = Id(from, to), Id(to, from)
  if Mine()[id] then return Mine()[id], "mine" end
  local o = Bd.Get("flight", id)
  if o then return o.secs, "guild" end
  if Mine()[back] then return Mine()[back], "about" end
  o = Bd.Get("flight", back)
  if o then return o.secs, "about" end
end
function Fl.Text(s) s = math.max(0, math.floor(s + 0.5)); return ("%d:%02d"):format(math.floor(s / 60), s % 60) end

---------------------------------------------------------------------------
-- The countdown
---------------------------------------------------------------------------
local bar
local function Bar()
  if bar then return bar end
  local U = ns.UI
  bar = CreateFrame("Frame", "LastWatchFlightBar", UIParent, U.BT)
  bar:SetSize(240, 40); bar:SetFrameStrata("MEDIUM"); bar:SetClampedToScreen(true)
  local p = Set().flightPos
  if p then bar:SetPoint("CENTER", UIParent, "BOTTOMLEFT", p[1], p[2]) else bar:SetPoint("TOP", 0, -120) end
  U.Skin(bar, U.NAVY, U.GOLDC, 12)
  bar.fill = bar:CreateTexture(nil, "ARTWORK"); bar.fill:SetColorTexture(U.GOLDC[1], U.GOLDC[2], U.GOLDC[3], 0.28)
  bar.fill:SetPoint("TOPLEFT", 4, -4); bar.fill:SetPoint("BOTTOMLEFT", 4, 4); bar.fill:SetWidth(1)
  bar.text = GL.Text(bar, "GameFontNormal"); bar.text:SetPoint("LEFT", 12, 0); bar.text:SetWidth(160); bar.text:SetWordWrap(false)
  bar.left = GL.Text(bar, "GameFontHighlight"); bar.left:SetPoint("RIGHT", -12, 0)
  bar:SetMovable(true); bar:EnableMouse(true); bar:RegisterForDrag("LeftButton")
  bar:SetScript("OnDragStart", bar.StartMoving)
  bar:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local x, y = self:GetCenter()
    if x then Set().flightPos = { x, y } end
  end)
  bar:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM"); GameTooltip:SetText("Drag to move it. Turn it off under Guild life > Settings.", 1, 1, 1, 1, true); GameTooltip:Show()
  end)
  bar:SetScript("OnLeave", function() GameTooltip:Hide() end)
  bar:Hide()
  return bar
end

local trip                                 -- { from, to, asked, start, secs, how, bad }
local function Tick()
  if not trip or not trip.start then return end
  local gone = GetTime() - trip.start
  local b = Set().flightBar and Bar()
  if not b then if bar then bar:Hide() end return end
  b.text:SetText("To " .. trip.to)
  if trip.secs then
    local left = trip.secs - gone
    b.left:SetText((trip.how == "about" and "about " or "") .. (left > 0 and Fl.Text(left) or "any moment"))
    b.fill:SetWidth(math.max(1, 232 * math.min(1, gone / trip.secs)))
  else
    b.left:SetText(Fl.Text(gone)); b.fill:SetWidth(1)
  end
  b:Show()
end

local function Landed()
  local t = trip
  trip = nil
  if bar then bar:Hide() end
  if not t or not t.start then return end
  local secs = math.floor(GetTime() - t.start + 0.5)
  if t.bad or secs < LOW or secs > HIGH then ns.Log("flights", "not timed: " .. t.from .. " to " .. t.to .. (t.bad and (", " .. t.bad) or "")); return end
  local id = Id(t.from, t.to)
  Mine()[id] = secs
  local o = Bd.Get("flight", id)
  ns.Log("flights", t.from .. " to " .. t.to .. ": " .. secs .. " seconds" .. (o and (" (the guild had " .. o.secs .. ")") or ""))
  if IsInGuild() and (not o or (o.by == ns.Me() and math.abs(o.secs - secs) > 5)) then
    Bd.Write("flight", id, { from = t.from, to = t.to, side = Side(), secs = secs })
  end
end

---------------------------------------------------------------------------
-- Watching the flight master
---------------------------------------------------------------------------
local function Here()
  for i = 1, (NumTaxiNodes and NumTaxiNodes() or 0) do
    if TaxiNodeGetType and TaxiNodeGetType(i) == "CURRENT" then return Town(TaxiNodeName(i)) end
  end
end
local from
ns.On("TAXIMAP_OPENED", function() from = Here() or from end)
local function Took(i)
  local to = TaxiNodeName and Town(TaxiNodeName(i))
  local at = Here() or from
  if not to or not at or to == at then return end
  local secs, how = Fl.Time(at, to)
  trip = { from = at, to = to, asked = GetTime(), secs = secs, how = how }
end
ns.OnReady(function()
  if hooksecurefunc then
    if TakeTaxiNode then pcall(hooksecurefunc, "TakeTaxiNode", function(i) ns.Safe("flight", Took, i) end) end
    if TaxiRequestEarlyLanding then pcall(hooksecurefunc, "TaxiRequestEarlyLanding", function() if trip then trip.bad = "landed early" end end) end
    if TaxiNodeOnButtonEnter then
      pcall(hooksecurefunc, "TaxiNodeOnButtonEnter", function(b)
        ns.Safe("flight tip", function()
          local i = b and b.GetID and b:GetID()
          local secs, how = Fl.Time(Here(), i and TaxiNodeName(i))
          if secs then GameTooltip:AddLine((how == "about" and "About " or "") .. Fl.Text(secs) .. " in the air", 0.83, 0.69, 0.22); GameTooltip:Show() end
        end)
      end)
    end
  end
  C_Timer.NewTicker(0.5, ns.Guard("flight", function()
    if not trip then return end
    local up = UnitOnTaxi and UnitOnTaxi("player")
    if up and not trip.start then trip.start = GetTime()
    elseif not up and trip.start then return Landed()
    elseif not up and GetTime() - trip.asked > 8 then trip = nil; return end        -- not enough gold, or changed their mind
    Tick()
  end))
end)

function Fl.On() return Set().flightBar end
function Fl.SetOn(v) Set().flightBar = v and true or false; if not v and bar then bar:Hide() end end
function Fl.Status()
  local n = 0
  for _ in pairs(Mine()) do n = n + 1 end
  return n .. " timed by you, " .. #Bd.List("flight") .. " by the guild, hooks: " .. tostring(TakeTaxiNode ~= nil) .. "/" .. tostring(TaxiNodeOnButtonEnter ~= nil) .. (trip and (", in the air to " .. trip.to) or "")
end
