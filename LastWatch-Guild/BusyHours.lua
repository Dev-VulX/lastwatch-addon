-- Last Watch: busy hours (1.29.0). How many guildies are usually on at each hour of the day, for everybody.
-- It moved here from Officers > Activity. Averages, never names. Every add-on counts for itself every 10 minutes
-- (Officer.lua, SamplePlay), and officers' add-ons, which have counted the longest, answer when somebody opens the page.
-- Message "t": "?" asks the guild, "!" answers with 24 hours in UTC, each hour=samples.total.
-- 1.30.0 (test32): one day at a time too. "#" is the same answer for all 168 hours of the week (0 is Sunday midnight, UTC).
-- Older versions don't know "#" and leave it alone.
local _, ns = ...
local IsInGuild = ns.InGuild              -- Last Watch only (Core.lua)
local GL, C, O = ns.GuildLife, ns.Comm, ns.Officer
local B = {}
ns.BusyHours = B

local ASK_AGAIN, ANSWER_AGAIN, OLD = 1800, 300, 7 * 86400
local WEEK = 168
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
O.PlayByHour = B.Hours

-- My own count for every hour of the week, in UTC.
local function MyWeek()
  local out, total, shift = {}, 0, Shift()
  for key, x in pairs(O.DB().play) do
    out[(key - shift) % WEEK] = x
    total = total + x.s
  end
  return out, total
end

-- One day (0 is Sunday) on this computer's clock: the average for each hour, and how many times each was counted.
function B.Day(day)
  local mine, shift = MyWeek(), Shift()
  local heard = ns.db.busyWeek and ns.db.busyWeek.h or {}
  local hours, counts = {}, {}
  for h = 0, 23 do
    local k = (day * 24 + h - shift) % WEEK
    local a, b = mine[k], heard[k]
    if a and b and b.s > a.s then a = nil end
    local x = a or b
    if x and x.s > 0 then hours[h], counts[h] = x.n / x.s, x.s end
  end
  return hours, counts
end

-- The evening (7 to 11 PM) with the most people on. A day needs two of those hours counted, three times each, to be in it,
-- and it takes three such days before there's anything to compare.
local EVE_FROM, EVE_TO, EVE_HOURS, EVE_COUNTS, EVE_DAYS = 19, 22, 2, 3, 3
function B.BestEvening()
  local best, avg, days = nil, 0, 0
  for day = 0, 6 do
    local hours, counts = B.Day(day)
    local n, sum = 0, 0
    for h = EVE_FROM, EVE_TO do if (counts[h] or 0) >= EVE_COUNTS then n, sum = n + 1, sum + hours[h] end end
    if n >= EVE_HOURS then
      days = days + 1
      if sum / n > avg then best, avg = day, sum / n end
    end
  end
  if days >= EVE_DAYS then return best, avg end
end

function B.Pack()
  local mine, total = Mine()
  local t = {}
  for h = 0, 23 do if mine[h] then t[#t + 1] = h .. "=" .. mine[h].s .. "." .. mine[h].n end end
  return "!" .. table.concat(t, ","), total
end

function B.PackWeek()
  local mine, total = MyWeek()
  local t = {}
  for k = 0, WEEK - 1 do if mine[k] then t[#t + 1] = k .. "=" .. mine[k].s .. "." .. mine[k].n end end
  return "#" .. table.concat(t, ","), total
end

function B.Unpack(text, last)
  local h, total = {}, 0
  last = last or 23
  for hour, s, n in text:gmatch("(%d+)=(%d+)%.(%d+)") do
    hour, s, n = tonumber(hour), tonumber(s), tonumber(n)
    if hour <= last and s >= 1 and s <= 1000000 and n <= s * 1000 and not h[hour] then h[hour] = { s = s, n = n }; total = total + s end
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
  C.Send("t", (B.PackWeek()), "GUILD")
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
  elseif payload:sub(1, 1) == "#" and ns.IsOfficerName(sender) then
    local h, total = B.Unpack(payload:sub(2), WEEK - 1)
    local have = ns.db.busyWeek
    if total == 0 or (have and have.total > total and time() - have.at < OLD) then return end
    ns.db.busyWeek = { h = h, total = total, at = time() }
    ns.Log("busy", "days of the week from " .. sender .. " (" .. total .. " counts)")
    GL.Refresh("busy")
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
local ui = { bars = {}, tabs = {} }
local DAYS = { [0] = "Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday" }
local ALL, ORDER = 7, { 7, 1, 2, 3, 4, 5, 6, 0 }      -- all days first, then the week from Monday
local day = ALL
GL.Add("busy", "Busy hours", "Interface\\Icons\\INV_Misc_PocketWatch_01", function(p)
  local h = GL.Text(p, "GameFontNormalLarge"); h:SetPoint("TOPLEFT", 4, -4); h:SetText("When people are online")
  ui.line = GL.Text(p, "GameFontHighlight"); ui.line:SetPoint("TOPLEFT", h, "BOTTOMLEFT", 0, -8); ui.line:SetPoint("RIGHT", -6, 0)
  local panel = CreateFrame("Frame", nil, p, ns.UI.BT)
  ns.UI.Skin(panel, ns.UI.PANEL, ns.UI.GOLDC, 12)
  for i, d in ipairs(ORDER) do
    local b = ns.UI.Tab(p, d == ALL and "All days" or DAYS[d], 90, function() day = d; GL.Refresh("busy") end)
    b:SetPoint("TOPLEFT", ui.line, "BOTTOMLEFT", (i - 1) * 93, -10)
    ui.tabs[d] = b
  end
  panel:SetPoint("TOPLEFT", ui.line, "BOTTOMLEFT", 0, -44); panel:SetPoint("RIGHT", 0, 0); panel:SetHeight(TALL + 56)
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
      GameTooltip:AddLine((day == ALL and "" or DAYS[day] .. ", ") .. Clock(i) .. (self.now and " (now)" or ""))
      GameTooltip:AddLine(self.v and ("Usually " .. People(self.v) .. " on.") or "Nobody has counted this hour yet.", 1, 1, 1)
      if self.v and self.few then GameTooltip:AddLine("Only counted once or twice so far.", 0.7, 0.7, 0.7) end
      GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    ui.bars[i] = b
  end
  local foot = GL.Text(p, "GameFontDisableSmall"); ui.foot = foot; foot:SetPoint("TOPLEFT", panel, "BOTTOMLEFT", 4, -8); foot:SetPoint("RIGHT", -6, 0)
end, function()
  B.Ask()
  local hours, counts
  if day == ALL then hours = B.Hours() else hours, counts = B.Day(day) end
  local max, top, now = 0, nil, tonumber(date("%H"))
  local today = tonumber(date("%w"))
  if day ~= ALL and day ~= today then now = nil end
  for d, b in pairs(ui.tabs) do b.On(d == day) end
  for h = 0, 23 do if hours[h] and hours[h] > max then max, top = hours[h], h end end
  for h = 0, 23 do
    local b, v = ui.bars[h], hours[h]
    b.v, b.now, b.few = v, h == now, counts and (counts[h] or 0) < 3
    b.bar:SetHeight(v and max > 0 and math.max(2, v / max * (TALL - 10)) or 1)
    if not v then b.bar:SetColorTexture(1, 1, 1, 0.15)
    elseif h == now then b.bar:SetColorTexture(0.25, 0.85, 0.35, 0.95)
    else b.bar:SetColorTexture(0.83, 0.69, 0.22, h == top and 1 or 0.65) end
    b.num:SetText(v and tostring(math.floor(v + 0.5)) or "")
  end
  if day == ALL then
    local night, avg = B.BestEvening()
    ui.line:SetText(top and ("Busiest around " .. GL.GOLD .. Clock(top) .. "|r, with " .. People(max) .. " on. " ..
      (night and ("Best evening: " .. GL.GOLD .. DAYS[night] .. "|r, " .. People(avg) .. " from 7 to 11 PM.") or "Good time to get a group together."))
      or "Nothing to show yet. It fills in while you play.")
  else
    ui.line:SetText(top and (DAYS[day] .. "s are busiest around " .. GL.GOLD .. Clock(top) .. "|r, with " .. People(max) .. " on.")
      or ("Nothing for " .. DAYS[day] .. "s yet. It fills in while you play."))
  end
  ui.foot:SetText((day == ALL and "All days together" or DAYS[day] .. "s only") .. ", by your own clock." .. (now and " The green bar is this hour." or ""))
end, 15)

function B.Status()
  local _, total = Mine()
  local have = ns.db.busyHours
  return total .. " counts of my own, " .. (have and (have.total .. " from an officer " .. GL.Ago(have.at)) or "none from an officer yet")
end
