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

---------------------------------------------------------------------------
-- Who signed up (1.30.0)
-- The game only tells about one event at a time, and only after opening it. So they're opened one by one, out of sight,
-- and never while the calendar window is up or in a fight.
---------------------------------------------------------------------------
K.GUEST_DAYS = 14
local GOING = { [1] = true, [3] = true, [6] = true }   -- accepted, confirmed, signed up
local MAYBE = { [5] = true, [8] = true }               -- standby, tentative
local queue, opened, lastScan = nil, nil, nil
K.guestNote = nil        -- what the last look came to, for the debug report

local function Seen(v)
  if v == nil or (issecretvalue and issecretvalue(v)) then return nil end
  return v
end
local function Key(e, dateText) return (e.id or e.title) .. "|" .. dateText end
local function WindowUp() return CalendarFrame and CalendarFrame.IsShown and CalendarFrame:IsShown() end

-- The sign-ups of the event that's open. nil if the game won't say.
function K.ReadOpen()
  local n = Seen(C_Calendar.GetNumInvites())
  if type(n) ~= "number" then return nil, "the game hides how many" end
  local g = { at = ServerTime(), going = {}, maybe = {}, goingN = 0, maybeN = 0 }
  for i = 1, n do
    local v = C_Calendar.EventGetInvite(i)
    local st = v and Seen(v.inviteStatus)
    if type(st) ~= "number" then return nil, "the game hides who's going" end
    local to = GOING[st] and "going" or MAYBE[st] and "maybe"
    if to then
      g[to .. "N"] = g[to .. "N"] + 1
      local name = Seen(v.name)
      if type(name) == "string" and name ~= "" then table.insert(g[to], ns.Short(name)) end
    end
  end
  table.sort(g.going); table.sort(g.maybe)
  return g
end

local function GuestSig(g) return g and (g.goingN .. "/" .. g.maybeN .. "|" .. table.concat(g.going, ",") .. "|" .. table.concat(g.maybe, ",")) or "" end

local NextOpen
local function Done(note)
  queue, opened = nil, nil
  K.guestNote = note
end
local function ReadIt(e)
  if opened ~= e then return end
  if WindowUp() then return Done("stopped, the calendar was opened") end   -- that's the player's own event now
  local info = C_Calendar.GetEventInfo and C_Calendar.GetEventInfo()
  local title = info and Seen(info.title)
  local ok, g, why = true, nil, "another event was open"
  if title == nil or title == e.title then ok, g, why = pcall(K.ReadOpen) end
  if not ok then g, why = nil, tostring(g) end
  if C_Calendar.CloseEvent then pcall(C_Calendar.CloseEvent) end
  opened = nil
  if g then
    local db = DB(); db.guests = db.guests or {}
    if GuestSig(db.guests[e.key]) ~= GuestSig(g) then
      ns.Log("gcal", "sign-ups for " .. e.title .. ": " .. g.goingN .. " going, " .. g.maybeN .. " maybe")
      if ns.Export and ns.Export.SaveUpload then ns.Debounce("gcalSave", 5, function() ns.Export.SaveUpload("calendar sign-ups changed") end) end
    end
    db.guests[e.key] = g
    queue.read = queue.read + 1
  else
    queue.why = why
  end
  ns.After(1, NextOpen)
end
NextOpen = function()
  if not queue or opened then return end
  if WindowUp() or (InCombatLockdown and InCombatLockdown()) then return Done("stopped, will look again later") end
  local e = table.remove(queue, 1)
  if not e then return Done(queue.read .. " of " .. queue.total .. " events read" .. (queue.why and ("; " .. queue.why) or "")) end
  opened = e
  local ok, err = pcall(C_Calendar.OpenEvent, e.offset, e.day, e.index)
  if not ok then opened = nil; queue.why = tostring(err); return ns.After(1, NextOpen) end
  ns.After(6, function()                       -- the game never answered
    if opened ~= e then return end
    opened = nil
    if queue then queue.why = "the game didn't open " .. e.title; NextOpen() end
  end)
end
ns.On("CALENDAR_OPEN_EVENT", function()
  local e = opened
  if e and not e.heard then e.heard = true; ns.After(0.5, function() ReadIt(e) end) end
end)

-- `now` skips the two minutes between looks.
function K.LookAtGuests(now)
  if queue or not ns.InGuild() or not ns.IsOfficer() then return end
  if not (C_Calendar and C_Calendar.OpenEvent and C_Calendar.GetNumInvites and C_Calendar.EventGetInvite) then K.guestNote = "the game has no sign-ups for add-ons"; return end
  if WindowUp() or (InCombatLockdown and InCombatLockdown()) then return end
  if not now and lastScan and GetTime() - lastScan < 120 then return end
  local today = C_DateAndTime.GetCurrentCalendarTime()
  if not (today and today.year) then return end
  lastScan = GetTime()
  local q = { read = 0 }
  local y, m, d = today.year, today.month, today.monthDay
  for _ = 0, K.GUEST_DAYS do
    local offset = (y - today.year) * 12 + (m - today.month)
    local list = ns.Announce.ReadCalendar(offset, d)
    if not list then return end
    for _, e in ipairs(list) do
      if e.signUp and #q < 10 then
        q[#q + 1] = { title = e.title, key = Key(e, string.format("%04d-%02d-%02d", y, m, d)), offset = offset, day = d, index = e.index }
      end
    end
    d = d + 1
    if d > DaysIn(y, m) then d = 1; m = m + 1; if m > 12 then m = 1; y = y + 1 end end
  end
  q.total = #q
  queue = q
  NextOpen()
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
  if db.guests then                            -- forget the ones that are over or off the calendar
    local keep = {}
    for _, e in ipairs(new.events) do local k = Key(e, e.date); keep[k] = db.guests[k] end
    if new.hidden == 0 then db.guests = keep end
  end
  K.LookAtGuests()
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
  local list, guests = {}, DB().guests or {}
  for i, e in ipairs(last.events) do
    local g = guests[Key(e, e.date)]
    list[i] = { id = e.id, title = e.title, kind = e.kind, date = e.date, time = e.time,
      guests = g and { at = date("!%Y-%m-%dT%H:%M:%SZ", g.at), goingN = g.goingN, maybeN = g.maybeN, going = ns.Json.Array({ unpack(g.going) }), maybe = ns.Json.Array({ unpack(g.maybe) }) } or nil }
  end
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
  local g = e and (DB().guests or {})[Key(e, e.date)]
  if g then text = text .. ", " .. g.goingN .. " going, " .. g.maybeN .. " maybe" end
  text = text .. "; sign-ups: " .. (K.guestNote or "not looked at yet")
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
