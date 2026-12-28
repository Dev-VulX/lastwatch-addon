-- Last Watch: the permanent record. (1.28.0)
-- Everyone who joined, left or was kicked, every rank change, every change to a guild note or the message of the
-- day, and everyone who went on or came off the blacklist: what, when and, when the game or an add-on knows, who.
--   * Nothing here can be edited or deleted, by anyone. There's no button for it and no message that asks for it.
--     Sharing only ever adds, or fills in something that was missing. If two copies disagree, each keeps its own
--     and the debug log says so.
--   * Officers only (Corporal and up, by guild rank), officer to officer by whisper. Notes that only some ranks can
--     read (the guild's officer notes, and the private notes in our own window) go to Captains and up only.
--   * Someone kicked goes on the blacklist by itself. The Guild Leader is told privately. When someone leaves or
--     is kicked, one officer's add-on says so in officer chat. The website posts those two in the officers' Discord.
--
-- Where it comes from: the game's own lines ("X has been kicked out of the guild by Y."), the guild's event log
-- (for what happened while no officer was on), and comparing the roster with the last time we looked.
--
-- Message:
--   r  { hi = true when asking for theirs back, m = { month = sum }, s = the same for Captains-only entries,
--        l = { entries }, v = 2 from 1.30.0 on, dd/ds = { day = sum } for the months mm that don't add up } (whisper)

local _, ns = ...
local IsInGuild = ns.InGuild              -- Last Watch only (Core.lua)
local C, S = ns.Comm, ns.Serialize
local R = {}
ns.Records = R

local DAY = 86400
local SLACK = 300                          -- two add-ons noticing the same thing this far apart (clocks differ)
local BATCH, MAX = 40, 40000
local KINDS = { join = true, leave = true, kick = true, promote = true, demote = true, rename = true, note = true,
                onote = true, lnote = true, black = true, unblack = true, motd = true,
                points = true, decay = true, gold = true, credit = true }
-- 1.29.0: loot points and the guild bank's gold.
--   points  n = whose, ep/gp = the change, e1 > e2 and g1 > g2 = before and after, why, by
--   decay   the weekly 10% off everyone's (n is the guild), by = whose add-on did it
--   gold    taken out of the guild bank: n = who, what = the game's word (withdraw, repair, buyTab...), m = copper
--   credit  an officer changed who a Money Log entry is credited to: n = who has it now, old > new, wo > why = where it came from
-- One add-on writes each of the first two and the last, so they're the same only when their id is. Gold can be read off the bank by
-- several officers, each with their own guess at the time.
local EXACT = { points = true, decay = true, credit = true }
local NUMS = { ep = { -1e6, 1e6 }, gp = { -1e6, 1e6 }, e1 = { 0, 1e7 }, e2 = { 0, 1e7 }, g1 = { 0, 1e7 }, g2 = { 0, 1e7 }, m = { 1, 1e12 } }
local SECRET = { onote = true, lnote = true }        -- Captains and up only
local TEXT = { by = 64, g = 60, r = 40, from = 40, to = 40, cl = 20, alt = 64, old = 250, new = 250, why = 160, what = 20, wo = 160 }
local GUILD = "Last Watch"                           -- the "name" on message of the day entries

local function Now() return (GetServerTime and GetServerTime()) or time() end

-- id -> { id, k = kind, n = name, t = when, lo = earliest it can have been (when we only know a stretch of time),
--         by, g = character ID, r = rank, from, to, lv, cl = class, d = days in the guild (dm = at least), alt = whose alt,
--         old, new, why, u = left, and we can't tell if they were kicked, was = from the log before 1.28.0,
--         said = posted in officer chat, l = { only for this computer: told = the Guild Leader's been told } }
local function DB()
  ns.db.records = ns.db.records or {}
  return ns.db.records
end
R.DB = DB

local byName                                         -- lower-case name -> { entries }
local function Index()
  if byName then return byName end
  byName = {}
  for _, e in pairs(DB()) do
    local k = e.n:lower()
    byName[k] = byName[k] or {}
    table.insert(byName[k], e)
  end
  return byName
end

local function Captain()
  if not IsInGuild() then return false end
  local _, _, idx = GetGuildInfo("player")
  return type(idx) == "number" and idx <= 1
end
local function CaptainName(name)
  local r = ns.Announce and ns.Announce.Roster()[name]
  return r ~= nil and type(r.rankIndex) == "number" and r.rankIndex <= 1
end
function R.CanSee(e) return not SECRET[e.k] or Captain() end

local function Refresh() if ns.RefreshWindow then ns.RefreshWindow() end end

---------------------------------------------------------------------------
-- The same thing seen twice
---------------------------------------------------------------------------
-- A leave we couldn't explain and a kick can be the same event; a leave the game announced and a kick can't.
local function SameKind(a, b)
  if a.k == b.k then return true end
  return (a.k == "leave" and a.u and b.k == "kick") or (b.k == "leave" and b.u and a.k == "kick")
end
local function Overlap(a, b)
  return (a.lo or a.t) - SLACK <= b.t and (b.lo or b.t) - SLACK <= a.t
end
local function Same(a, b)
  if not SameKind(a, b) or not Overlap(a, b) then return false end
  if (a.k == "promote" or a.k == "demote") and a.to and b.to and a.to ~= b.to then return false end
  if a.k == "note" or a.k == "onote" or a.k == "lnote" or a.k == "motd" then
    return (a.new or "") == (b.new or "") and (a.old or "") == (b.old or "")
  end
  if a.k == "black" and a.why and b.why and a.why ~= b.why then return false end
  return true
end
local function Author(e) return e.id and e.id:match("^%d+:(.+):%d+$") or ns.Me() end
-- The game only says "3 hours ago", in days after that and then in months, so the older it is the wider the guess.
local function GoldClose(t) local age = Now() - t; return age > 30 * DAY and 5 * DAY or age > DAY and 26 * 3600 or 2 * 3600 end
local function Match(e)
  local best
  if EXACT[e.k] then return nil end
  if e.k == "gold" then
    for _, x in ipairs(Index()[e.n:lower()] or {}) do
      if x ~= e and x.k == "gold" and x.what == e.what and x.m == e.m and Author(x) ~= Author(e) and math.abs(x.t - e.t) <= GoldClose(math.min(x.t, e.t))
        and (not best or math.abs(x.t - e.t) < math.abs(best.t - e.t)) then best = x end
    end
    return best
  end
  for _, x in ipairs(Index()[e.n:lower()] or {}) do
    if x ~= e and Same(x, e) and (not best or math.abs(x.t - e.t) < math.abs(best.t - e.t)) then best = x end
  end
  return best
end
R._Match = Match

local OnNew                                          -- what happens when something new is written down (below)

-- Fills in what mine is missing. Mine always stays as it is where both have something.
local disagreed = {}
local function FillIn(mine, e)
  local changed = false
  if mine.k == "leave" and mine.u and (e.k == "kick" or not e.u) then
    mine.k, mine.u = e.k, nil
    changed = true
  end
  if mine.lo and (not e.lo or e.t - e.lo < mine.t - mine.lo) then mine.t, mine.lo = e.t, e.lo; changed = true end
  for f in pairs(TEXT) do
    if e[f] ~= nil and mine[f] == nil then mine[f] = e[f]; changed = true
    elseif e[f] ~= nil and mine[f] ~= e[f] and f == "by" and not disagreed[mine.id] then
      disagreed[mine.id] = true                          -- once a session is enough
      ns.Log("records", "two copies disagree on who (" .. mine.k .. " " .. mine.n .. "): kept " .. tostring(mine.by) .. ", theirs says " .. tostring(e.by))
    end
  end
  for _, f in ipairs({ "lv", "d" }) do if e[f] and not mine[f] then mine[f] = e[f]; changed = true end end
  for f in pairs(NUMS) do if e[f] and mine[f] == nil then mine[f] = e[f]; changed = true end end
  if e.d and e.dm and mine.d == e.d then mine.dm = mine.dm or (changed and true or nil) end
  if e.said and not mine.said then mine.said = true; changed = true end
  -- Every copy settles on the same name for the entry, so the sums match.
  if e.id and e.id < mine.id and not DB()[e.id] then
    DB()[mine.id] = nil
    mine.id = e.id
    DB()[mine.id] = mine
  end
  return changed
end

local count
local function Store(e)
  if not count then count = 0; for _ in pairs(DB()) do count = count + 1 end end
  if count >= MAX then ns.Log("records", "the record is full, not saved: " .. e.k .. " " .. e.n); return false end
  DB()[e.id] = e
  count = count + 1
  local k = e.n:lower()
  local ix = Index()
  ix[k] = ix[k] or {}
  if ix[k][#ix[k]] ~= e then table.insert(ix[k], e) end
  return true
end

local Share
-- Writes something down. If it's already there, only fills in what was missing. Returns the entry and whether it's new.
local function Add(k, name, t, fields, from)
  local e = {}
  for f, v in pairs(fields or {}) do e[f] = v end
  e.k, e.n, e.t = k, name, math.floor(t)
  for f, max in pairs(TEXT) do
    if type(e[f]) == "string" then
      e[f] = ns.Clean(e[f]):gsub("%c", " "):sub(1, max)
      if e[f] == "" and f ~= "old" and f ~= "new" then e[f] = nil end
    end
  end
  local mine = Match(e)
  if mine then
    local was = mine.k
    -- 1.30.0: what the game itself told us about who did it beats what somebody else's add-on said.
    local wire = mine.l and mine.l.wire
    if wire then mine.l.wire = nil end
    if wire and e.by and mine.by and mine.by ~= e.by and (from == "the game's line" or from == "event log") then
      ns.Log("records", "the game says " .. e.by .. ", not " .. mine.by .. " (" .. mine.k .. " " .. mine.n .. "): put right")
      mine.by = nil
    end
    if FillIn(mine, e) then
      ns.Log("records", "filled in " .. mine.k .. " " .. mine.n .. " (" .. from .. ")")
      if was ~= mine.k then OnNew(mine, false) end
      if Share then Share({ mine }) end
      Refresh()
    end
    return mine, false
  end
  e.id = string.format("%d:%s:%d", e.t, ns.Me(), math.random(100000, 999999))
  if not Store(e) then return nil end
  ns.Log("records", k .. ": " .. name .. (e.by and (" by " .. e.by) or "") .. (e.to and (" to " .. e.to) or "") .. " (" .. from .. ")")
  OnNew(e, false)
  if Share then Share({ e }) end
  Refresh()
  return e, true
end
R._Add = Add
-- For the other files: something an officer did in our own window, right now.
function R.Note(k, name, fields)
  if not ns.IsOfficer() or not KINDS[k] then return end
  fields = fields or {}
  fields.by = fields.by or ns.Me()
  return Add(k, name, Now(), fields, "this add-on")
end

---------------------------------------------------------------------------
-- Sharing, officer to officer
---------------------------------------------------------------------------
local function Officers() return ns.Announce and ns.Announce.OfficersOnline and ns.Announce.OfficersOnline() or {} end
local capable, greeted = {}, {}                      -- officers whose add-on keeps the record; swapped with this session

local function Wire(e)
  local o = {}
  for f, v in pairs(e) do if f ~= "l" then o[f] = v end end
  return o
end
local function SendList(list, who)
  local i = 1
  while i <= #list do
    local part = {}
    while i <= #list and #part < BATCH do part[#part + 1] = Wire(list[i]); i = i + 1 end
    C.Send("r", S.Encode({ l = part }), "WHISPER", who)
  end
end
-- Several things in a row (four people kicked, a filled-in name) go out together.
local waiting = {}
Share = function(list)
  for _, e in ipairs(list) do waiting[e] = true end
  ns.Debounce("records share", 3, function()
    local out, secret = {}, {}
    for e in pairs(waiting) do table.insert(SECRET[e.k] and secret or out, e) end
    waiting = {}
    for _, o in ipairs(Officers()) do
      if #out > 0 then SendList(out, o) end
      if #secret > 0 and CaptainName(o) then SendList(secret, o) end
    end
  end)
end

local function Day(e) return date("!%Y%m%d", tonumber(e.id:match("^(%d+)")) or 0) end
local function Month(e) return date("!%Y%m", tonumber(e.id:match("^(%d+)")) or 0) end
local function Hash(s)
  local h = 7
  for i = 1, #s do h = (h * 31 + s:byte(i)) % 2147483647 end
  return h
end
-- One short sum a month, so two add-ons can tell what the other is missing without sending everything.
-- It counts whether an entry says who did it, not the name: when two copies name different people each keeps its own, and with
-- the name in the sum those two would never add up and send each other the whole month at every hello.
local function Sums(secret)
  local n, h = {}, {}
  for id, e in pairs(DB()) do
    if (SECRET[e.k] or false) == secret then
      local m = Month(e)
      n[m] = (n[m] or 0) + 1
      h[m] = ((h[m] or 0) + Hash(id .. e.k .. (e.by and "1" or "") .. (e.said and "1" or ""))) % 2147483647
    end
  end
  local out = {}
  for m in pairs(n) do out[m] = n[m] .. "." .. h[m] end
  return out
end
R._Sums = Sums
local function Hello(who, ask)
  C.Send("r", S.Encode({ v = 2, hi = ask or nil, m = Sums(false), s = (Captain() and CaptainName(who)) and Sums(true) or nil }), "WHISPER", who)
end
-- My entries for the months where theirs doesn't add up to mine.
local function Missing(theirs, secret)
  local mine, out = Sums(secret), {}
  for _, e in pairs(DB()) do
    if (SECRET[e.k] or false) == secret then
      local m = Month(e)
      if theirs[m] ~= mine[m] then out[#out + 1] = e end
    end
  end
  table.sort(out, function(a, b) return a.id < b.id end)
  return out
end

-- 1.30.0: a busy month in a big guild is thousands of lines, and one missing line used to send them all. Now the two compare
-- days inside the months that differ, and only those days are sent.
local function DaySums(months, secret)
  local out = {}
  for id, e in pairs(DB()) do
    if (SECRET[e.k] or false) == secret and months[Month(e)] then
      local d = Day(e)
      out[d] = ((out[d] or 0) + Hash(id .. e.k .. (e.by and "1" or "") .. (e.said and "1" or ""))) % 2147483647
    end
  end
  return out
end
local function Differing(theirs, secret, months)
  for m, sum in pairs(Sums(secret)) do if theirs[m] ~= sum then months[m] = true end end
  for m in pairs(theirs) do if type(m) == "string" and #m == 6 and not Sums(secret)[m] then months[m] = true end end
end
local function MissingDays(theirs, months, secret)
  local mine, out = DaySums(months, secret), {}
  for _, e in pairs(DB()) do
    if (SECRET[e.k] or false) == secret and months[Month(e)] and theirs[Day(e)] ~= mine[Day(e)] then out[#out + 1] = e end
  end
  table.sort(out, function(a, b) return a.id < b.id end)
  return out
end

local function Num(v, lo, hi) return type(v) == "number" and v >= lo and v <= hi and math.floor(v) or nil end
-- Something another officer's add-on sent. Checked field by field; returns true if it was news.
local function Take(r, captain)
  if type(r) ~= "table" or not KINDS[r.k] or type(r.n) ~= "string" or type(r.id) ~= "string" then return false end
  if SECRET[r.k] and not (captain and Captain()) then return false end
  local top = Now() + 3600
  local e = { id = ns.Clean(r.id):sub(1, 90), k = r.k, n = ns.Clean(r.n):gsub("%c", ""):sub(1, 64), t = Num(r.t, 1e9, top) }
  local stamp = tonumber(e.id:match("^(%d+):.+"))
  if not e.t or e.n == "" or not stamp or stamp < 1e9 or stamp > top then return false end
  e.lo = Num(r.lo, 1e9, e.t)
  for f, max in pairs(TEXT) do
    if type(r[f]) == "string" and (r[f] ~= "" or f == "old" or f == "new") then e[f] = ns.Clean(r[f]):gsub("%c", " "):sub(1, max) end
  end
  e.lv, e.d = Num(r.lv, 1, 100), Num(r.d, 0, 20000)
  e.dm = r.dm == true or nil
  for f, lim in pairs(NUMS) do e[f] = Num(r[f], lim[1], lim[2]) end
  e.u, e.was, e.said = r.u == true or nil, r.was == true or nil, r.said == true or nil
  local mine = DB()[e.id] or Match(e)
  if mine then
    if mine.n:lower() ~= e.n:lower() or not SameKind(mine, e) then return false end
    local was = mine.k
    local changed = FillIn(mine, e)
    if was ~= mine.k then OnNew(mine, true) end
    return changed
  end
  e.l = { wire = true }                                -- heard from another add-on, not seen here
  if not Store(e) then return false end
  OnNew(e, true)
  return true
end
R._Take = Take

C.On("r", function(sender, payload)
  if not ns.IsOfficer() or not ns.IsOfficerName(sender) then return end
  local m = S.Decode(payload)
  if type(m) ~= "table" then return end
  capable[sender] = true
  local captain = CaptainName(sender)
  if type(m.dd) == "table" and type(m.mm) == "table" then
    local months = {}
    for i = 1, math.min(#m.mm, 240) do months[tostring(m.mm[i])] = true end
    local out = MissingDays(m.dd, months, false)
    if captain and Captain() and type(m.ds) == "table" then for _, e in ipairs(MissingDays(m.ds, months, true)) do out[#out + 1] = e end end
    if #out > 0 then ns.Log("records", "sending " .. #out .. " to " .. sender); SendList(out, sender) end
    return
  end
  if type(m.l) == "table" then
    local n = 0
    for i = 1, math.min(#m.l, BATCH) do if Take(m.l[i], captain) then n = n + 1 end end
    if n > 0 then ns.Log("records", "got " .. n .. " from " .. sender); Refresh() end
  end
  if type(m.m) == "table" then
    greeted[sender] = true
    if m.hi == true then Hello(sender) end
    if m.v == 2 then
      local both, months, list = captain and Captain() and type(m.s) == "table", {}, {}
      Differing(m.m, false, months)
      if both then Differing(m.s, true, months) end
      for x in pairs(months) do list[#list + 1] = x end
      if #list > 0 then C.Send("r", S.Encode({ mm = list, dd = DaySums(months, false), ds = both and DaySums(months, true) or nil }), "WHISPER", sender) end
      return
    end
    local out = Missing(m.m, false)
    if captain and Captain() and type(m.s) == "table" then for _, e in ipairs(Missing(m.s, true)) do out[#out + 1] = e end end
    if #out > 0 then ns.Log("records", "sending " .. #out .. " to " .. sender); SendList(out, sender) end
  end
end)

---------------------------------------------------------------------------
-- Names. The game's lines may only have a first name; the roster has the whole one.
---------------------------------------------------------------------------
local function Seen()                                -- the roster as we last saw it: name -> { r, i, lv, cl, g, pn, on }
  ns.db.recordSeen = ns.db.recordSeen or { at = 0, who = {} }
  return ns.db.recordSeen
end
local function InGuildNow(name)
  for _, m in ipairs(ns.Officer.Roster()) do if m.name == name then return m end end
end
-- gone: true for someone who should be off the roster by now, false for someone who should be on it. It settles which
-- one is meant when two people share a first name. Returns the name, or nil and true when it still can't tell.
local function Full(name, gone)
  if type(name) ~= "string" then return nil end
  name = ns.Clean((name:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|H.-|h(.-)|h", "%1"))):gsub("^%[", ""):gsub("%]$", "")
  name = ns.Short(name)
  if not name or name == "" then return nil end
  local who = Seen().who
  if who[name] or name:find(" ") then return name end
  local hits, n = {}, 0
  local function Try(x)
    if (x == name or x:match("^(%S+) ") == name) and not hits[x] then hits[x] = true; n = n + 1 end
  end
  for x in pairs(who) do Try(x) end
  for _, m in ipairs(ns.Officer.Roster()) do Try(m.name) end
  if n == 0 or gone then                             -- already gone, but written down
    for _, l in pairs(Index()) do if l[1] and l[1].n ~= GUILD then Try(l[1].n) end end
  end
  if n > 1 and gone ~= nil then
    for x in pairs(hits) do if (InGuildNow(x) ~= nil) == gone then hits[x] = nil; n = n - 1 end end
  end
  if n > 1 then return nil, true end
  return next(hits) or name
end
R._Full = Full

-- What we know about someone, from the last look at the roster.
local function Details(name)
  local x = Seen().who[name] or {}
  local f = { g = x.g, r = x.r, lv = x.lv, cl = x.cl }
  -- When nobody saw them join, all we know is how long ago the add-on first saw them.
  local joined, sure = ns.Officer.Joined(name)
  f.d = joined and math.max(0, ns.Officer.DaysSince(joined) or 0) or nil
  if f.d and not sure then f.dm = f.d > 0 or nil; if f.d == 0 then f.d = nil end end
  local main = ns.Raid and ns.Raid.Main and ns.Raid.Main(name)
  if main and main ~= name then f.alt = main end
  return f
end

---------------------------------------------------------------------------
-- 1. The guild's event log: who did it, and what happened while no officer was on
---------------------------------------------------------------------------
local LOGKIND = { join = "join", quit = "leave", remove = "kick", promote = "promote", demote = "demote" }
local inviters = {}                                  -- lower-case name -> { by, t } from the event log
local function AskLog()
  if not IsInGuild() or not ns.IsOfficer() then return end
  local f = QueryGuildEventLog or (C_GuildInfo and C_GuildInfo.QueryGuildEventLog)
  if f then pcall(f) end
end
R.AskLog = AskLog

local function InviterOf(name, t)
  local x = inviters[name:lower()]
  return x and x.t <= t + 3600 and t - x.t < 7 * DAY and x.by or nil
end

local logSig
local function ReadLog()
  if not IsInGuild() or not ns.IsOfficer() or not GetNumGuildEvents or not GetGuildEventInfo then return end
  if Seen().at == 0 then return end                  -- wait for the first look at the roster, for the full names
  local n, rows, sig = GetNumGuildEvents() or 0, {}, {}
  for i = 1, n do
    local kind, a, b, rank, y, mo, d, h = GetGuildEventInfo(i)
    if type(kind) == "string" and not (issecretvalue and (issecretvalue(kind) or issecretvalue(a) or issecretvalue(b))) then
      local t = Now() - (((y or 0) * 365 + (mo or 0) * 30 + (d or 0)) * 24 + (h or 0)) * 3600
      -- The log only gives whole hours, and months are rough, so leave the old end of it alone.
      if (y or 0) == 0 and (mo or 0) == 0 then
        rows[#rows + 1] = { kind = kind, a = a, b = b, rank = type(rank) == "string" and rank or nil, t = t }
        sig[#sig + 1] = kind .. tostring(a) .. tostring(b)
      end
    end
  end
  sig = table.concat(sig, ";")
  if sig ~= logSig then logSig = sig; ns.Log("records", "read the guild's event log: " .. n .. " lines, " .. #rows .. " from this month") end
  for _, x in ipairs(rows) do
    if x.kind == "invite" then
      local who, by = Full(x.b, false), Full(x.a, false)
      if who and by then
        local old = inviters[who:lower()]
        if not old or x.t > old.t then inviters[who:lower()] = { by = by, t = x.t } end
      end
    end
  end
  for _, x in ipairs(rows) do
    local k = LOGKIND[x.kind]
    if k then
      local who, by
      local off = k == "leave" or k == "kick"
      if k == "join" or k == "leave" then who = Full(x.a, off) else by, who = Full(x.a, false), Full(x.b, off) end
      if who then
        local f = Details(who)
        if k == "join" then f = { g = f.g, lv = f.lv, cl = f.cl, by = InviterOf(who, x.t) }
        elseif k == "promote" or k == "demote" then f = { g = f.g, by = by, to = x.rank }
        else f.by = by end
        f.lo = x.t - 3600
        Add(k, who, x.t, f, "event log")
      end
    end
  end
end
R._ReadLog = ReadLog
ns.On("GUILD_EVENT_LOG_UPDATE", function() ns.Debounce("records log", 1, ReadLog) end)

---------------------------------------------------------------------------
-- 2. The game's own lines, the moment it happens
---------------------------------------------------------------------------
-- "%s has been kicked out of the guild by %s." -> a pattern, and which capture is which (some languages swap them).
local function Pattern(fmt, fallback, parts)
  if type(fmt) ~= "string" or not fmt:find("%%") then return fallback, nil end
  local order, n = {}, 0
  local p = fmt:gsub("([%^%$%(%)%.%[%]%*%+%-%?])", "%%%1")
  p = p:gsub("%%(%d?)%%?%$?s", function(d)
    n = n + 1
    order[n] = tonumber(d) or n
    return "(.-)"
  end)
  if n ~= parts then return fallback, nil end
  return "^" .. p .. "$", order
end
local LINES
local function Lines()
  if LINES then return LINES end
  LINES = {}
  local function L(kind, global, fallback, parts)
    local p, order = Pattern(_G[global], fallback, parts)
    LINES[#LINES + 1] = { kind = kind, p = p, order = order }
  end
  L("kick", "ERR_GUILD_REMOVE_SS", "^(.-) has been kicked out of the guild by (.-)%.?$", 2)
  L("leave", "ERR_GUILD_LEAVE_S", "^(.-) has left the guild%.?$", 1)
  L("join", "ERR_GUILD_JOIN_S", "^(.-) has joined the guild%.?$", 1)
  L("promote", "ERR_GUILD_PROMOTE_SSS", "^(.-) has promoted (.-) to (.-)%.?$", 3)
  L("demote", "ERR_GUILD_DEMOTE_SSS", "^(.-) has demoted (.-) to (.-)%.?$", 3)
  return LINES
end
R._Lines = function() LINES = nil; return Lines() end

ns.On("CHAT_MSG_SYSTEM", function(msg)
  if type(msg) ~= "string" or (issecretvalue and issecretvalue(msg)) or not IsInGuild() or not ns.IsOfficer() then return end
  for _, l in ipairs(Lines()) do
    local c = { msg:match(l.p) }
    if c[1] then
      local v = {}
      for i, x in ipairs(c) do v[l.order and l.order[i] or i] = x end
      if l.kind == "kick" or l.kind == "leave" then
        local t = Now()
        local function Write(gone)
          local who, unsure = Full(v[1], gone)
          if who then local f = Details(who); f.by = l.kind == "kick" and Full(v[2], false) or nil; Add(l.kind, who, t, f, "the game's line") end
          return not unsure
        end
        -- Two people with that first name: once the roster catches up, it's the one who isn't on it.
        if not Write(nil) then ns.RequestRoster(); ns.After(6, function() Write(true) end) end
      elseif l.kind == "join" then
        -- Whole name, level and class come with the roster a moment later (below); the inviter with the event log.
        ns.RequestRoster()
        ns.After(4, AskLog)
      else
        local by, who = Full(v[1], false), Full(v[2], false)
        if who then
          local x = Seen().who[who] or {}
          Add(l.kind, who, Now(), { by = by, from = x.r ~= v[3] and x.r or nil, to = v[3], g = x.g }, "the game's line")
        end
      end
      return
    end
  end
end)

---------------------------------------------------------------------------
-- 3. The roster, compared with the last look
---------------------------------------------------------------------------
-- A note this add-on just changed: the game doesn't say who changes one, so we note our own.
local mineNote = {}
local function Mine(name, kind, text) return mineNote[kind .. (name or ""):lower()] == (text or "") and ns.Me() or nil end
local function Remember(name, kind, text)
  if type(name) == "string" and type(text) == "string" then mineNote[kind .. name:lower()] = ns.Clean(text):sub(1, 250) end
end
if hooksecurefunc then
  local function Hook(tbl, fn, cb)
    local ok, err
    if tbl then
      if type(tbl[fn]) ~= "function" then return end
      ok, err = pcall(hooksecurefunc, tbl, fn, cb)
    else
      if type(_G[fn]) ~= "function" then return end
      ok, err = pcall(hooksecurefunc, fn, cb)
    end
    if not ok and ns.LogError then ns.LogError("records hook " .. fn, err) end
  end
  Hook(nil, "GuildRosterSetPublicNote", function(i, text) ns.Safe("records note", function() Remember(ns.Short((GetGuildRosterInfo(i))), "note", text) end) end)
  Hook(nil, "GuildRosterSetOfficerNote", function(i, text) ns.Safe("records note", function() Remember(ns.Short((GetGuildRosterInfo(i))), "onote", text) end) end)
  Hook(C_GuildInfo, "SetNote", function(guid, text, public)
    ns.Safe("records note", function()
      for _, m in ipairs(ns.Officer.Roster()) do if m.guid == guid then Remember(m.name, public and "note" or "onote", text) end end
    end)
  end)
end
local function CanReadOfficerNotes()
  local f = (C_GuildInfo and C_GuildInfo.CanViewOfficerNote) or CanViewOfficerNote
  local ok, v = pcall(f or function() return false end)
  return ok and v and true or false
end
local function Text(v) return type(v) == "string" and not (issecretvalue and issecretvalue(v)) and ns.Clean(v):gsub("%c", " "):sub(1, 250) or nil end

local missing = {}                                   -- name -> when we first noticed they weren't there
local function Look()
  if not IsInGuild() or not ns.IsOfficer() then return end
  local n = ns.GuildCount()
  if n == 0 then return end
  local read, now, byId, got = CanReadOfficerNotes(), {}, {}, 0
  for i = 1, n do
    local name, rank, idx, lv, cl, _, pn, on, _, _, _, _, _, _, _, _, guid = GetGuildRosterInfo(i)
    name = ns.Short(name)
    if name then
      got = got + 1
      now[name] = { r = rank, i = idx, lv = lv, cl = cl, g = type(guid) == "string" and guid or nil, pn = Text(pn), on = read and Text(on) or nil }
      if now[name].g then byId[now[name].g] = name end
    end
  end
  if got < n then return end                         -- still loading
  local seen, t = Seen(), Now()
  if seen.at == 0 then
    seen.at, seen.who = t, now
    ns.Log("records", "first look at the roster: " .. n .. " members")
    ns.After(2, AskLog)
    return
  end
  local lo = seen.at
  -- Gone from the roster. The game's line or the event log says why; give them a moment to.
  local gone, unexplained, total = {}, 0, 0
  for name, x in pairs(seen.who) do
    total = total + 1
    if not now[name] then
      local new = x.g and byId[x.g]
      if new and not seen.who[new] then
        Add("rename", new, t, { old = name, new = new, g = x.g, lo = lo }, "roster")
        now[new].renamed = true
      else
        missing[name] = missing[name] or GetTime()
        gone[#gone + 1] = name
        local e = Match({ k = "kick", n = name, t = t, lo = lo, u = true }) or Match({ k = "leave", n = name, t = t, lo = lo, u = true })
        if not e then unexplained = unexplained + 1 end
      end
    end
  end
  for name in pairs(missing) do if now[name] then missing[name] = nil end end
  local keep = {}                                    -- still waiting to hear why, so they stay in the last look
  if unexplained > math.max(5, total * 0.15) then
    -- Half a roster missing at once is the game not having it ready, not everyone quitting.
    seen.doubt = seen.doubt or t
    if t - seen.doubt < 1800 then
      ns.Log("records", unexplained .. " of " .. total .. " missing from the roster with no reason: not believed yet")
      ns.Debounce("records retry", 60, function() AskLog(); ns.RequestRoster() end)
      return
    end
  end
  seen.doubt = nil
  local asked
  for _, name in ipairs(gone) do
    local x = seen.who[name]
    local e = Match({ k = "leave", n = name, t = t, lo = lo, u = true })
    if e then missing[name] = nil
    elseif GetTime() - missing[name] < 12 then
      keep[name] = x
      if not asked then asked = true; AskLog(); ns.Debounce("records recheck", 13, Look) end
    else
      local f = Details(name)
      f.u, f.lo = true, x.held or lo
      Add("leave", name, t, f, "roster")
      missing[name] = nil
    end
  end
  for name, x in pairs(now) do
    local was = seen.who[name]
    if x.renamed then x.renamed = nil
    elseif not was then
      Add("join", name, t, { g = x.g, r = x.r, lv = x.lv, cl = x.cl, by = InviterOf(name, t), lo = lo }, "roster")
      asked = asked or (AskLog() or true)
    else
      if was.i and x.i and was.i ~= x.i then
        Add(x.i < was.i and "promote" or "demote", name, t, { from = was.r, to = x.r, g = x.g, lo = lo }, "roster")
      end
      for kind, f in pairs({ note = "pn", onote = "on" }) do
        if was[f] ~= nil and x[f] ~= nil and was[f] ~= x[f] then
          Add(kind, name, t, { old = was[f], new = x[f], g = x.g, by = Mine(name, kind, x[f]), lo = lo }, "roster")
        elseif x[f] == nil then x[f] = was[f] end
      end
    end
  end
  for name, x in pairs(keep) do x.held = x.held or lo; now[name] = x end
  seen.at, seen.who = t, now
end
R.Look = Look

-- The message of the day. The game doesn't say who changed it, unless it was this add-on or you.
local function LookMotd()
  if not IsInGuild() or not ns.IsOfficer() or not ns.motd then return end
  local new, seen = Text(ns.motd), Seen()
  if not new then return end
  if seen.motd == nil then if new ~= "" then seen.motd, seen.motdAt = new, Now() end return end
  if new == seen.motd then seen.motdAt = Now(); return end
  if new == "" and ns.GuildCount() == 0 then return end
  Add("motd", GUILD, Now(), { old = seen.motd, new = new, by = Mine("", "motd", new), lo = seen.motdAt }, "message of the day")
  seen.motd, seen.motdAt = new, Now()
end
if hooksecurefunc then
  local function Set(text) ns.Safe("records motd", Remember, "", "motd", text) end
  if type(GuildSetMOTD) == "function" then pcall(hooksecurefunc, "GuildSetMOTD", Set) end
  if C_GuildInfo and type(C_GuildInfo.SetMOTD) == "function" then pcall(hooksecurefunc, C_GuildInfo, "SetMOTD", Set) end
end
ns.On("GUILD_MOTD", function() ns.Debounce("records motd", 2, LookMotd) end)
ns.On("GUILD_ROSTER_UPDATE", function()
  ns.Debounce("records roster", 3, function() Look(); LookMotd() end)
end)
R._LookMotd = LookMotd

---------------------------------------------------------------------------
-- What happens when something new is written down
---------------------------------------------------------------------------
local function Start() ns.db.recordStart = ns.db.recordStart or Now(); return ns.db.recordStart end
R.Start = Start
local function Fresh(e) return not e.was and (e.lo or e.t) >= Start() - SLACK end   -- since the record began

-- The Guild Leader's own computer, on any of their characters.
local function Boss()
  if IsInGuild() then
    local _, _, idx = GetGuildInfo("player")
    if idx == 0 then ns.db.recordBoss = ns.Me() end
  end
  local b = ns.db.recordBoss
  if not b then return false end
  if b == ns.Me() then return ns.IsOfficer() and select(3, GetGuildInfo("player")) == 0 end
  local r = ns.Announce and ns.Announce.Roster()[b]
  return r ~= nil and r.rankIndex == 0 and ns.IsOfficer()
end
R.Boss = Boss
local function MyCharacter(name)
  local a = ns.db.account and ns.db.account.chars
  return name ~= nil and (name == ns.Me() or (a and a[name] ~= nil) or false)
end

local PINK = "|cffff80ff"
local function TellBoss()
  if not Boss() then return end
  local list = {}
  for _, e in pairs(DB()) do
    if e.k == "kick" and Fresh(e) and not (e.l and e.l.told) then
      e.l = e.l or {}
      e.l.told = true
      if (not MyCharacter(e.by) or e.l.wire) and Now() - e.t < 60 * DAY then list[#list + 1] = e end
    end
  end
  if #list == 0 then return end
  table.sort(list, function(a, b) return a.t < b.t end)
  for i, e in ipairs(list) do
    if i <= 10 then DEFAULT_CHAT_FRAME:AddMessage(PINK .. "[Last Watch] whispers: " .. R.Line(e) .. " (" .. date("%b %d, %I:%M %p", e.t):gsub(" 0", " ") .. ")|r") end
    ns.Log("records", "told the Guild Leader: " .. e.n .. " was kicked")
  end
  if PlaySound and SOUNDKIT then pcall(PlaySound, SOUNDKIT.TELL_MESSAGE or 3081) end
  if ns.ShowKickAlert then ns.ShowKickAlert(list) end
end

-- A box when someone leaves on their own. Each officer's own choice (Officers > Activity), kept on their computer.
-- It starts on for the Guild Leader, who asked for it, and off for everyone else.
function R.LeaveBox()
  if ns.db.leaveBox ~= nil then return ns.db.leaveBox end
  return Boss()
end
function R.SetLeaveBox(on)
  ns.db.leaveBox = on and true or false
  if on then                                         -- only people who leave from now on
    for _, e in pairs(DB()) do if e.k == "leave" then e.l = e.l or {}; e.l.box = true end end
  end
  ns.Log("records", "box when someone leaves: " .. (on and "on" or "off"))
end
local SETTLE = 20                                    -- the event log may still say it was a kick
local TellLeft
TellLeft = function()
  if not IsInGuild() or not ns.IsOfficer() or not R.LeaveBox() then return end
  if InCombatLockdown and InCombatLockdown() then return end   -- the next check shows it
  local list, wait = {}, false
  for _, e in pairs(DB()) do
    if e.k == "leave" and Fresh(e) and not (e.l and e.l.box) then
      if Now() - e.t < SETTLE then wait = true
      else
        e.l = e.l or {}
        e.l.box = true
        if not MyCharacter(e.n) and Now() - e.t < 14 * DAY then list[#list + 1] = e end
      end
    end
  end
  if wait then ns.Debounce("records left", SETTLE + 2, TellLeft) end
  if #list == 0 then return end
  table.sort(list, function(a, b) return a.t < b.t end)
  for _, e in ipairs(list) do ns.Log("records", "box: " .. R.Line(e)) end
  if PlaySound and SOUNDKIT then pcall(PlaySound, SOUNDKIT.TELL_MESSAGE or 3081) end
  if ns.ShowLeftAlert then ns.ShowLeftAlert(list) end
end
R._TellLeft = TellLeft

OnNew = function(e, shared)
  if e.k == "leave" and Fresh(e) then ns.Debounce("records left", SETTLE + 2, TellLeft) end
  if e.k == "kick" and Fresh(e) then
    -- Whoever's add-on saw it puts them on the list; everyone else gets that entry with the list itself.
    if not shared then
      local main = e.alt
      if main and InGuildNow(main) then
        ns.Log("records", e.n .. " was " .. main .. "'s alt, and " .. main .. " is still here: not put on the blacklist")
      elseif ns.Blacklist and ns.Blacklist.Kicked then
        ns.Safe("records blacklist", ns.Blacklist.Kicked, e)
      end
    end
    ns.Debounce("records boss", 5, TellBoss)
  end
end

---------------------------------------------------------------------------
-- Officer chat: someone left. One line, from one add-on.
---------------------------------------------------------------------------
-- Highest rank online whose add-on keeps the record; same rank, alphabetical. (The same rule as the officer notes.)
function R.Poster()
  local roster = ns.Announce.Roster()
  local best, bestR = ns.Me(), (roster[ns.Me()] or {}).rankIndex or 99
  for _, o in ipairs(Officers()) do
    local r = roster[o] and roster[o].rankIndex or 99
    if capable[o] and (r < bestR or (r == bestR and o < best)) then best, bestR = o, r end
  end
  return best
end

local function Days(d, least) return d and (d == 0 and "joined today" or ("with us " .. (least and "at least " or "") .. d .. (d == 1 and " day" or " days"))) or nil end
-- "Pip Longname left the guild. Level 24 Priest, with us 9 days, Recruit."
function R.Line(e, short)
  local s
  if e.k == "kick" then s = e.n .. " was kicked from the guild" .. (e.by and (" by " .. e.by) or "") .. "."
  elseif e.u then s = e.n .. " is no longer in the guild."
  else s = e.n .. " left the guild." end
  if short then return s end
  local p = {}
  if e.lv or e.cl then p[#p + 1] = (e.lv and ("Level " .. e.lv) or "") .. (e.lv and e.cl and " " or "") .. (e.cl or "") end
  if e.alt then p[#p + 1] = e.alt .. "'s alt" end
  if e.d then p[#p + 1] = Days(e.d, e.dm) end
  if e.r then p[#p + 1] = e.r end
  return s .. (#p > 0 and (" " .. table.concat(p, ", ") .. ".") or "")
end

local function Unsaid()
  local out = {}
  for _, e in pairs(DB()) do
    if (e.k == "leave" or e.k == "kick") and not e.said and Fresh(e) and Now() - e.t < 14 * DAY then out[#out + 1] = e end
  end
  table.sort(out, function(a, b) return a.t < b.t end)
  return out
end
R.Unsaid = Unsaid

local function Readers()                             -- an officer besides me, to read it
  for name, r in pairs(ns.Announce.Roster()) do
    if r.online and name ~= ns.Me() and ns.Announce.IsOfficerName(name) then return true end
  end
  return false
end

local readyAt, holdUntil, alone = nil, 0, {}
local onSince                                        -- when this login began
local function Say()
  if not readyAt or GetTime() < readyAt or GetTime() < holdUntil then return end
  if not IsInGuild() or not ns.IsOfficer() or (InCombatLockdown and InCombatLockdown()) then return end
  local list = Unsaid()
  if #list == 0 then return end
  local newest = 0
  for _, e in ipairs(list) do newest = math.max(newest, e.t) end
  if Now() - newest < 20 then return end             -- the event log may still say who, or that it was a kick
  if not Readers() then
    -- Nobody to read it but you: say it here, and in officer chat once another officer is on.
    -- Whoever left while you were away is in the list you get at login (below), once.
    for _, e in ipairs(list) do
      if not alone[e.id] then
        alone[e.id] = true
        if e.k == "leave" and (not R.LeftList() or (e.lo or e.t) >= (onSince or 0)) then ns.Print(R.Line(e)) end
      end
    end
    return
  end
  if R.Poster() ~= ns.Me() then return end
  local lines = {}
  if #list == 1 then lines[1] = "Last Watch: " .. R.Line(list[1])
  else
    local cur = "Last Watch:"
    for _, e in ipairs(list) do
      local add = " " .. R.Line(e, #list > 3)
      if #cur + #add > 250 then lines[#lines + 1] = cur; cur = "Last Watch:" end
      cur = cur .. add
    end
    lines[#lines + 1] = cur
  end
  for i = 1, math.min(#lines, 4) do
    local ok, err = ns.Chat(lines[i]:sub(1, 255), "OFFICER")
    ns.Log("records", (ok and "officer chat: " or "FAILED in officer chat: ") .. lines[i] .. (ok and "" or (" (" .. tostring(err) .. ")")))
    if not ok then holdUntil = GetTime() + 600; return end
  end
  for _, e in ipairs(list) do e.said = true end
  Share(list)
end
R._Say = Say

---------------------------------------------------------------------------
-- Your own chat at login: everyone who left or was kicked since you were last on
---------------------------------------------------------------------------
-- Each officer's own choice (Officers > Activity). It starts on for the Guild Leader, who asked for it, and off for everyone else.
-- e.l.chat: this computer already listed it, or it happened while you were on (the game says those itself).
function R.LeftList()
  if ns.db.leftList ~= nil then return ns.db.leftList end
  return Boss()
end
function R.SetLeftList(on)
  ns.db.leftList = on and true or false
  ns.Log("records", "list of who left, at login: " .. (on and "on" or "off"))
end
local AWAY = 300                                     -- gone less than this is a reload or a change of character
local LISTED = 12
local lastOn, listed = nil, false                    -- the login before this one, and whether the list has been shown
local function LeftSince(peek)
  local out, first = {}, lastOn == nil
  for _, e in pairs(DB()) do
    if (e.k == "leave" or e.k == "kick") and not (e.l and e.l.chat) then
      local from = e.lo or e.t
      -- The first time there's no "last on" to go by, so it's the last day.
      local show = Fresh(e) and from < onSince and not (first and e.t < onSince - DAY) and Now() - e.t < 60 * DAY
        and not MyCharacter(e.n) and not InGuildNow(e.n)
      if not peek then e.l = e.l or {}; e.l.chat = true end
      if show then out[#out + 1] = e end
    end
  end
  table.sort(out, function(a, b) if a.t ~= b.t then return a.t < b.t end return a.n < b.n end)
  return out
end
local function SayLeft()
  if not onSince or not IsInGuild() or not ns.IsOfficer() then return end
  if Seen().at < onSince then return end             -- the roster hasn't been compared yet: the next check does it
  if next(missing) then return end                   -- still finding out why somebody's gone
  local list, on = LeftSince(), R.LeftList()
  local again, away = listed, lastOn and onSince - lastOn or nil
  listed = true
  ns.db.leftOn = Now()
  if not on then return end
  local since = away and "since you were last on" or "in the last day"
  if #list == 0 then
    if not again and (not away or away >= AWAY) then
      ns.Print("Nobody left the guild " .. since .. ".")
      ns.Log("records", "left list: nobody " .. since)
    end
    return
  end
  -- Heard about later, from another officer's add-on: the same list, called what it is.
  ns.Print((again and "Also left the guild " or "Left the guild ") .. since .. " (" .. #list .. "):")
  for i, e in ipairs(list) do
    if i <= LISTED then DEFAULT_CHAT_FRAME:AddMessage("   " .. R.Line(e), 1, 0.82, 0) end
  end
  if #list > LISTED then DEFAULT_CHAT_FRAME:AddMessage("   And " .. (#list - LISTED) .. " more, under Officers > Activity.", 1, 0.82, 0) end
  ns.Log("records", "left list: " .. #list .. " " .. since)
end
R._SayLeft = SayLeft
function R._LeftStart() onSince, lastOn, listed = Now(), ns.db.leftOn, false end
function R.LeftStatus()
  return (R.LeftList() and "on" or "off") .. ", " .. (listed and "shown this login" or "not shown yet") .. ", last on " ..
    (lastOn and date("%b %d, %I:%M %p", lastOn) or "not known yet") .. ", waiting: " .. (onSince and #LeftSince(true) or 0)
end

---------------------------------------------------------------------------
-- Reading it back
---------------------------------------------------------------------------
-- Everything about one person, oldest first: under any name they've had (same character), plus who they brought in.
function R.For(name)
  local names, ids, out, brought = { [name:lower()] = true }, {}, {}, {}
  local more = true
  while more do
    more = false
    for _, e in pairs(DB()) do
      local k = e.n:lower()
      if e.g and names[k] and not ids[e.g] then ids[e.g] = true; more = true end
      if e.g and ids[e.g] and not names[k] then names[k] = true; more = true end
      if e.k == "rename" and names[k] and e.old and not names[e.old:lower()] then names[e.old:lower()] = true; more = true end
    end
  end
  for _, e in pairs(DB()) do
    if R.CanSee(e) then
      if (names[e.n:lower()] and e.k ~= "motd" and e.k ~= "decay") or (e.k == "credit" and e.old and names[e.old:lower()]) then out[#out + 1] = e
      elseif e.k == "join" and e.by and names[e.by:lower()] then brought[#brought + 1] = e end
    end
  end
  local function Old(a, b) if a.t ~= b.t then return a.t < b.t end return a.id < b.id end
  table.sort(out, Old); table.sort(brought, Old)
  return out, brought, names
end

local GROUPS = {
  joins = { join = true }, left = { leave = true, kick = true }, ranks = { promote = true, demote = true },
  notes = { note = true, onote = true, lnote = true, motd = true }, black = { black = true, unblack = true },
  points = { points = true, decay = true }, gold = { gold = true, credit = true },
}
-- Newest first, for the Activity page.
function R.List(group, find, max)
  local out, g = {}, GROUPS[group]
  find = find and find:lower() or ""
  for _, e in pairs(DB()) do
    if (not g or g[e.k]) and R.CanSee(e) and (find == "" or e.n:lower():find(find, 1, true) or (e.by or ""):lower():find(find, 1, true)
      or ((e.k == "rename" or e.k == "credit") and (e.old or ""):lower():find(find, 1, true))) then out[#out + 1] = e end
  end
  table.sort(out, function(a, b) if a.t ~= b.t then return a.t > b.t end return a.id > b.id end)
  local n = #out
  while max and #out > max do table.remove(out) end
  return out, n
end
function R.Count()
  local n = 0
  for _ in pairs(DB()) do n = n + 1 end
  return n
end

---------------------------------------------------------------------------
-- 4. Gold out of the guild bank (from the Money Log, MoneyLog.lua)
---------------------------------------------------------------------------
-- The one who read it off the bank writes it down right away. Everyone else waits a few minutes for that one to arrive, and only writes
-- it themselves if it doesn't (the reader's add-on may be an old one). e.rec: done, on this computer.
local function Gold()
  if not IsInGuild() or not ns.IsOfficer() or not ns.Money then return end
  local n = 0
  for _, e in ipairs(ns.Money.All()) do
    if ns.Money.Kind(e) == "out" and not e.rec and (e.mine or time() - (e.seen or 0) > 600) and n < 200 then
      e.rec, n = true, n + 1
      Add("gold", ns.Money.Raw(e), e.t, { what = e.v, m = e.m }, "Money Log")
    end
  end
end
R.Gold = Gold

-- For the website: who left or was kicked in the last two weeks. Goes in officers' files only, and the site keeps it private.
function R.Departures()
  local out = {}
  for _, e in pairs(DB()) do
    if (e.k == "leave" or e.k == "kick") and Fresh(e) and Now() - e.t < 14 * DAY and (e.k == "kick" or not e.u or Now() - e.t > 60) then out[#out + 1] = e end
  end
  table.sort(out, function(a, b) return a.t < b.t end)
  return out
end

---------------------------------------------------------------------------
-- Starting up
---------------------------------------------------------------------------
-- The join and leave log from before 1.28.0 comes along once. It never said who.
local function BringOldLog()
  if ns.db.recordsFromLog or not ns.IsOfficer() then return end
  ns.db.recordsFromLog = true
  local n = 0
  for _, x in ipairs(ns.Officer.DB().log) do
    if type(x.at) == "number" and x.at > 1e9 and KINDS[x.kind] and type(x.name) == "string" and x.name ~= "" then
      local e = { id = string.format("%d:log:%d", x.at, Hash(x.kind .. x.name) % 1000000), k = x.kind, n = x.name, t = math.floor(x.at),
                  lo = math.floor(x.at) - 2 * DAY, was = true, to = (x.kind == "promote" or x.kind == "demote") and x.to or nil, r = x.kind == "join" and x.to or nil,
                  u = x.kind == "leave" or nil }
      if not DB()[e.id] and not Match(e) and Store(e) then n = n + 1 end
    end
  end
  ns.Log("records", "brought over " .. n .. " lines from the old join and leave log")
end

local function Tick()
  if not IsInGuild() or not ns.IsOfficer() then return end
  BringOldLog()
  local on = {}
  for _, o in ipairs(Officers()) do
    on[o] = true
    if not greeted[o] then greeted[o] = true; Hello(o, true) end
  end
  for o in pairs(greeted) do if not on[o] then greeted[o], capable[o] = nil, nil end end
  if readyAt and GetTime() >= readyAt then ns.Safe("records gold", Gold) end
  ns.Safe("records left list", SayLeft)
  Say()
  if readyAt and GetTime() >= readyAt then ns.Safe("records left", TellLeft) end   -- whoever left while you were away, and after a fight
end
R._Tick = Tick

ns.OnReady(function()
  Start()
  R._LeftStart()
  readyAt = GetTime() + 120                          -- hear from the other officers first
  ns.After(12, function() ns.RequestRoster(); AskLog() end)
  ns.After(45, TellBoss)
  C_Timer.NewTicker(30, ns.Guard("records", Tick))
  C_Timer.NewTicker(600, ns.Guard("records log", AskLog))
end)
