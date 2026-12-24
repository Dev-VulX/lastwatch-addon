-- Last Watch: the guild calendar, for the website (1.28.0).
-- Reads the guild's events for the next four weeks and keeps a copy that goes out with the website export.
-- The site then adds, moves and cancels its own events to match. Guild events only: personal ones, holidays and
-- raid resets never leave the game.

local _, ns = ...
local K = {}
ns.Calendar = K

K.DAYS = 28   -- never reaches past next month, which is as far as the game is sure to have loaded
local KINDS = { [0] = "raid", [1] = "dungeon", [2] = "pvp", [3] = "other", [4] = "other", [5] = "dungeon" }

local heard = false      -- the game has sent the calendar since login; before that an empty day may just not be loaded
local emptySince = nil   -- when the calendar first looked empty after having events

local function DB()
  ns.db.calendar = ns.db.calendar or {}
  return ns.db.calendar
end
K.DB = DB

-- Days since a fixed date, so months and years never need special care.
local function DayNumber(y, m, d)
  if m <= 2 then y = y - 1; m = m + 12 end
  return 365 * y + math.floor(y / 4) - math.floor(y / 100) + math.floor(y / 400) + math.floor((153 * (m - 3) + 2) / 5) + d
end
K.DayNumber = DayNumber

local function DaysIn(y, m)
  if m == 12 then return 31 end
  return DayNumber(y, m + 1, 1) - DayNumber(y, m, 1)
end

local function ServerTime() return GetServerTime and GetServerTime() or time() end

-- Minutes between the game's calendar clock and UTC, to the nearest quarter hour.
local function Offset(now)
  local u = date("!*t", ServerTime())
  local mins = (DayNumber(now.year, now.month, now.monthDay) - DayNumber(u.year, u.month, u.day)) * 1440
    + (now.hour * 60 + now.minute) - (u.hour * 60 + u.min)
  return math.floor(mins / 15 + 0.5) * 15
end

-- Returns the reading, or nil and why not.
function K.Read()
  if not (C_Calendar and C_Calendar.GetNumDayEvents and C_Calendar.GetDayEvent and C_DateAndTime and C_DateAndTime.GetCurrentCalendarTime) then
    return nil, "no calendar for add-ons"
  end
  local now = C_DateAndTime.GetCurrentCalendarTime()
  if not (now and now.year and now.month and now.monthDay) then return nil, "the game didn't give the date" end
  local out = { read = ServerTime(), days = K.DAYS, offset = Offset(now), hidden = 0, events = {} }
  local y, m, d = now.year, now.month, now.monthDay
  for _ = 0, K.DAYS do
    local offset = (y - now.year) * 12 + (m - now.month)
    local list, hidden = ns.Announce.ReadCalendar(offset, d)
    if not list then return nil, "the calendar is open on another month" end
    out.hidden = out.hidden + hidden
    for _, e in ipairs(list) do
      out.events[#out.events + 1] = {
        id = e.id, title = e.title, kind = KINDS[e.eventType] or "other",
        date = string.format("%04d-%02d-%02d", y, m, d), time = string.format("%02d:%02d", e.startTime.hour, e.startTime.minute),
      }
    end
    d = d + 1
    if d > DaysIn(y, m) then d = 1; m = m + 1; if m > 12 then m = 1; y = y + 1 end end
  end
  return out
end

local function Sig(events)
  local t = {}
  for i, e in ipairs(events or {}) do t[i] = table.concat({ e.id or "", e.title, e.kind, e.date, e.time }, "|") end
  return table.concat(t, "\n")
end

function K.Update(why)
  if not ns.InGuild() or not ns.IsOfficer() then return false, "officers only" end
  if not heard then return false, "waiting for the game to send the calendar" end
  local new, whyNot = K.Read()
  if not new then K.problem = whyNot; return false, whyNot end
  K.problem = nil
  local db = DB()
  local old = db.last
  -- An empty calendar after one with events is only believed when it still looks empty a minute later.
  if #new.events == 0 and new.hidden == 0 and old and #old.events > 0 then
    emptySince = emptySince or GetTime()
    if GetTime() - emptySince < 60 then
      ns.After(65, function() K.Update("empty, second look") end)
      return false, "looks empty, checking again in a minute"
    end
  else
    emptySince = nil
  end
  local changed = not old or Sig(old.events) ~= Sig(new.events)
  db.last = new
  if changed then
    ns.Log("gcal", (why or "read") .. ": " .. #new.events .. " guild events in the next " .. K.DAYS .. " days" .. (new.hidden > 0 and (", " .. new.hidden .. " hidden by the game") or ""))
    if ns.Export and ns.Export.SaveUpload then ns.Debounce("gcalSave", 5, function() ns.Export.SaveUpload("calendar changed") end) end
  end
  return true
end

-- For the website export (officers' files only).
function K.Export()
  local last = DB().last
  if not last then return nil end
  local list = {}
  for i, e in ipairs(last.events) do list[i] = { id = e.id, title = e.title, kind = e.kind, date = e.date, time = e.time } end
  return { read = date("!%Y-%m-%dT%H:%M:%SZ", last.read), days = last.days, offset = last.offset, hidden = last.hidden, events = ns.Json.Array(list) }
end

-- One line for the debug report and the checkup.
function K.Status()
  local last = DB().last
  if not last then return "not read yet (" .. (K.problem or (heard and "nothing saved" or "the game hasn't sent it")) .. ")" end
  local text = #last.events .. " guild events in the next " .. last.days .. " days, read " .. date("%b %d %H:%M", last.read) .. ", game clock is UTC" .. string.format("%+.2f", last.offset / 60)
  if last.hidden > 0 then text = text .. ", " .. last.hidden .. " hidden by the game" end
  local e = last.events[1]
  if e then text = text .. "; first: " .. e.title .. ", " .. e.date .. " " .. e.time .. (e.id and "" or " (no id)") end
  if K.problem then text = text .. "; last try: " .. K.problem end
  return text
end

local function Heard()
  heard = true
  ns.Debounce("gcal", 3, function() K.Update("calendar") end)
end
ns.On("CALENDAR_UPDATE_EVENT_LIST", Heard)
ns.On("CALENDAR_UPDATE_GUILD_EVENTS", Heard)
ns.OnReady(function()
  if C_Timer and C_Timer.NewTicker then
    C_Timer.NewTicker(300, ns.Guard("gcal", function() K.Update("every 5 minutes") end))
  end
end)
