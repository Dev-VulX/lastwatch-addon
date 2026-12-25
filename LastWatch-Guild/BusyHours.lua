-- Last Watch: busy hours (1.29.0). How many guildies are usually on at each hour of the day, for everybody.
-- It used to be on Officers > Activity only. Averages, never names. Every add-on counts for itself every 10 minutes
-- (Officer.lua, SamplePlay), and officers' add-ons, which have counted the longest, answer when somebody opens the page.
-- Message "t": "?" asks the guild, "!" answers with 24 hours in UTC, each hour=samples.total.
local _, ns = ...
local IsInGuild = ns.InGuild              -- Last Watch only (Core.lua)
local GL, C, O = ns.GuildLife, ns.Comm, ns.Officer
local B = {}
ns.BusyHours = B

local ASK_AGAIN, ANSWER_AGAIN, OLD = 1800, 300, 7 * 86400
local askedAt, sentAt, best = nil, nil, nil   -- best: the biggest answer heard since the last question

-- Hours this computer is ahead of UTC, to the nearest hour.
local function Shift()
  local now = time()
  local u = date("!*t", now)
  u.isdst = date("*t", now).isdst
  return math.floor((now - time(u)) / 3600 + 0.5)
end

-- My own count by hour of the day, in UTC, and how many samples in all.
local function Mine()
  local out, total, shift = {}, 0, Shift()
  for key, x in pairs(O.DB().play) do
    local h = (key % 24 - shift) % 24
    out[h] = out[h] or { s = 0, n = 0 }
    out[h].s, out[h].n = out[h].s + x.s, out[h].n + x.n
    total = total + x.s
  end
  return out, total
end

-- Average online for each hour on this computer's clock: my count or the officers', whichever saw that hour more.
function B.Hours()
  local mine, shift = Mine(), Shift()
  local heard = ns.db.busyHours and ns.db.busyHours.h or {}
  local hours = {}
  for h = 0, 23 do
    local a, b = mine[(h - shift) % 24], heard[(h - shift) % 24]
    if a and b and b.s > a.s then a = nil end
    local x = a or b
    hours[h] = x and x.s > 0 and (x.n / x.s) or nil
  end
  return hours
end
O.PlayByHour = B.Hours                     -- Officers > Activity shows the same

function B.Pack()
  local mine, total = Mine()
  local t = {}
  for h = 0, 23 do if mine[h] then t[#t + 1] = h .. "=" .. mine[h].s .. "." .. mine[h].n end end
  return "!" .. table.concat(t, ","), total
end

function B.Unpack(text)
  local h, total = {}, 0
  for hour, s, n in text:gmatch("(%d+)=(%d+)%.(%d+)") do
    hour, s, n = tonumber(hour), tonumber(s), tonumber(n)
    if hour <= 23 and s >= 1 and s <= 1000000 and n <= s * 1000 and not h[hour] then h[hour] = { s = s, n = n }; total = total + s end
  end
  return h, total
end

function B.Ask()
  if not IsInGuild() or (askedAt and GetTime() - askedAt < ASK_AGAIN) then return end
  askedAt = GetTime()
  C.Send("t", "?", "GUILD")
end

local function Answer()
  if not IsInGuild() or not ns.IsOfficer() then return end
  local text, total = B.Pack()
  if total == 0 or (best and best >= total) or (sentAt and GetTime() - sentAt < ANSWER_AGAIN) then return end
  sentAt = GetTime()
  C.Send("t", text, "GUILD")
  ns.Log("busy", "told the guild the busy hours (" .. total .. " counts)")
end

C.On("t", function(sender, payload, channel)
  if channel ~= "GUILD" then return end
  if payload == "?" then
    if not ns.IsOfficer() then return end
    best = nil
    ns.Debounce("busy answer", 2 + math.random() * 12, Answer)   -- the first with the most speaks; the rest stay quiet
  elseif payload:sub(1, 1) == "!" and ns.IsOfficerName(sender) then
    local h, total = B.Unpack(payload:sub(2))
    if total == 0 then return end
    best = math.max(best or 0, total)
    local have = ns.db.busyHours
    if have and have.total > total and time() - have.at < OLD then return end
    ns.db.busyHours = { h = h, total = total, at = time() }
    ns.Log("busy", "busy hours from " .. sender .. " (" .. total .. " counts)")
    GL.Refresh("busy")
    if ns.IsOfficer() and ns.RefreshWindow then ns.RefreshWindow() end
  end
end)

---------------------------------------------------------------------------
-- Guild life > Busy hours
---------------------------------------------------------------------------
local function Clock(h) return (h % 12 == 0 and 12 or h % 12) .. (h < 12 and " AM" or " PM") end
B.Clock = Clock
local function People(v)
  if v < 0.5 then return "hardly anybody" end
  local n = math.floor(v + 0.5)
  return "about " .. n .. (n == 1 and " person" or " people")
end

local TALL = 250
local ui = { bars = {} }
GL.Add("busy", "Busy hours", "Interface\\Icons\\INV_Misc_PocketWatch_01", function(p)
  local h = GL.Text(p, "GameFontNormalLarge"); h:SetPoint("TOPLEFT", 4, -4); h:SetText("When people are online")
  ui.line = GL.Text(p, "GameFontHighlight"); ui.line:SetPoint("TOPLEFT", h, "BOTTOMLEFT", 0, -8); ui.line:SetPoint("RIGHT", -6, 0)
  local panel = CreateFrame("Frame", nil, p, ns.UI.BT)
  ns.UI.Skin(panel, ns.UI.PANEL, ns.UI.GOLDC, 12)
  panel:SetPoint("TOPLEFT", ui.line, "BOTTOMLEFT", 0, -12); panel:SetPoint("RIGHT", 0, 0); panel:SetHeight(TALL + 56)
  ui.panel = panel
  for i = 0, 23 do
    local b = CreateFrame("Frame", nil, panel)
    b:SetSize(30, TALL + 40); b:SetPoint("BOTTOMLEFT", 16 + i * 30, 8)
    b.bar = b:CreateTexture(nil, "ARTWORK"); b.bar:SetPoint("BOTTOM", 0, 20); b.bar:SetSize(22, 1)
    b.num = GL.Text(b, "GameFontHighlightSmall"); b.num:SetPoint("BOTTOM", b.bar, "TOP", 0, 2)
    b.lab = GL.Text(b, "GameFontDisableSmall"); b.lab:SetPoint("BOTTOM", 0, 4)
    if i % 3 == 0 then b.lab:SetText((Clock(i):gsub(" ", ""))) end
    b:EnableMouse(true)
    b:SetScript("OnEnter", function(self)
      GameTooltip:SetOwner(self, "ANCHOR_TOP")
      GameTooltip:AddLine(Clock(i) .. (self.now and " (now)" or ""))
      GameTooltip:AddLine(self.v and ("Usually " .. People(self.v) .. " on.") or "Nobody has counted this hour yet.", 1, 1, 1)
      GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    ui.bars[i] = b
  end
  local foot = GL.Text(p, "GameFontDisableSmall"); foot:SetPoint("TOPLEFT", panel, "BOTTOMLEFT", 4, -8); foot:SetPoint("RIGHT", -6, 0)
  foot:SetText("All days together, by your own clock. The green bar is this hour.")
end, function()
  B.Ask()
  local hours, max, top, now = B.Hours(), 0, nil, tonumber(date("%H"))
  for h = 0, 23 do if hours[h] and hours[h] > max then max, top = hours[h], h end end
  for h = 0, 23 do
    local b, v = ui.bars[h], hours[h]
    b.v, b.now = v, h == now
    b.bar:SetHeight(v and max > 0 and math.max(2, v / max * (TALL - 10)) or 1)
    if not v then b.bar:SetColorTexture(1, 1, 1, 0.15)
    elseif h == now then b.bar:SetColorTexture(0.25, 0.85, 0.35, 0.95)
    else b.bar:SetColorTexture(0.83, 0.69, 0.22, h == top and 1 or 0.65) end
    b.num:SetText(v and tostring(math.floor(v + 0.5)) or "")
  end
  ui.line:SetText(top and ("Busiest around " .. GL.GOLD .. Clock(top) .. "|r, with " .. People(max) .. " on. Good time to get a group together.")
    or "Nothing to show yet. It fills in while you play.")
end, 15)

function B.Status()
  local _, total = Mine()
  local have = ns.db.busyHours
  return total .. " counts of my own, " .. (have and (have.total .. " from an officer " .. GL.Ago(have.at)) or "none from an officer yet")
end
