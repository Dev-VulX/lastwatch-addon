-- Last Watch: officer notes. (1.26.0)
-- Reminders for officers, posted in officer chat. Any officer can write one, switch it on or off, or post it now.
-- They're kept apart from the guild's messages (Announce.lua) on purpose: that list goes to every member's add-on,
-- and versions before 1.26.0 would post a kind of note they don't know in guild chat. These only ever go from one
-- officer's add-on to another, by whisper, and are never part of the website copy.
--
-- When they post: the highest guild rank online with 1.26.0 or newer does it, and only if another officer is online.
-- At most one an hour, the same one at most once a day, and once a week after everyone on has seen it enough.
--
-- Message:
--   o  { hi = true when asking for theirs back, l = { notes }, post = id when it was just posted } (whisper)

local _, ns = ...
local IsInGuild = ns.InGuild              -- Last Watch only (Core.lua)
local C, S = ns.Comm, ns.Serialize
local N = {}
ns.OfficerNotes = N

local HOUR, DAY = 3600, 86400
local MAX, MAXLEN = 30, 250
N.MAXLEN = MAXLEN

-- id -> { id, text, on, by, made, t = last change, last = who changed it, p = last posted, gone }
local function DB()
  ns.db.officerNotes = ns.db.officerNotes or {}
  return ns.db.officerNotes
end
N.DB = DB
local function Seen()   -- "id:name" -> times they were online for it
  ns.db.officerNotesSeen = ns.db.officerNotesSeen or {}
  return ns.db.officerNotesSeen
end

local function Str(v, max)
  if type(v) ~= "string" then return nil end
  v = ns.Clean(v):gsub("%c", " "):gsub("^%s+", ""):gsub("%s+$", "")
  return v ~= "" and v:sub(1, max) or nil
end
local function Num(v) return type(v) == "number" and v >= 0 and v <= time() + DAY and math.floor(v) or nil end

function N.List()
  local out = {}
  for _, n in pairs(DB()) do if not n.gone then out[#out + 1] = n end end
  table.sort(out, function(a, b) if a.made ~= b.made then return a.made < b.made end return a.id < b.id end)
  return out
end

---------------------------------------------------------------------------
-- Sharing, officer to officer
---------------------------------------------------------------------------
local capable = {}   -- officers whose add-on knows about officer notes (we've heard an "o" from them)
local greeted = {}
local function Officers() return ns.Announce and ns.Announce.OfficersOnline and ns.Announce.OfficersOnline() or {} end

local function Send(t, who) C.Send("o", S.Encode(t), "WHISPER", who) end
local function All()
  local l = {}
  for _, n in pairs(DB()) do l[#l + 1] = n end
  table.sort(l, function(a, b) return a.id < b.id end)
  return l
end
local function Tell(n, post)
  for _, o in ipairs(Officers()) do Send({ l = { n }, post = post }, o) end
end
local function Refresh() if ns.RefreshWindow then ns.RefreshWindow() end end

local function Newer(a, b)
  if not b then return true end
  if a.t ~= b.t then return a.t > b.t end
  return tostring(a.last) > tostring(b.last)
end

local function Take(r)
  if type(r) ~= "table" then return false end
  local id, by, last, made, t = Str(r.id, 80), Str(r.by, 40), Str(r.last, 40), Num(r.made), Num(r.t)
  local gone = r.gone == true or nil
  local text = not gone and Str(r.text, MAXLEN) or nil
  if not (id and by and last and made and t) or (not gone and not text) then return false end
  local old, p = DB()[id], Num(r.p)
  if old and p and p > (old.p or 0) then old.p = p end
  if not Newer({ t = t, last = last }, old) then return false end
  if not old then
    local n = 0
    for _ in pairs(DB()) do n = n + 1 end
    if n >= MAX * 5 then return false end
  end
  DB()[id] = { id = id, text = text, on = r.on == true and not gone, by = by, made = made, t = t, last = last, gone = gone,
    p = math.max(p or 0, old and old.p or 0) }
  return true
end

local function CountSeen(id)
  local seen, roster = Seen(), ns.Announce.Roster()
  for name, r in pairs(roster) do
    if r.online and ns.Announce.IsOfficerName(name) then
      local k = id .. ":" .. name
      seen[k] = (seen[k] or 0) + 1
    end
  end
end

C.On("o", function(sender, payload)
  if not ns.IsOfficer() or not ns.IsOfficerName(sender) then return end
  local m = S.Decode(payload)
  if type(m) ~= "table" or type(m.l) ~= "table" then return end
  capable[sender] = GetTime()
  local n = 0
  for i = 1, math.min(#m.l, MAX * 5) do if Take(m.l[i]) then n = n + 1 end end
  if type(m.post) == "string" and DB()[m.post] then
    CountSeen(m.post)
    ns.db.officerNoteLast = time()
    ns.Log("officernotes", sender .. " posted one")
  end
  if m.hi == true then greeted[sender] = true; Send({ l = All() }, sender) end
  if n > 0 then ns.Log("officernotes", "got " .. n .. " from " .. sender); Refresh() end
end)

---------------------------------------------------------------------------
-- Writing them
---------------------------------------------------------------------------
local function Save(n)
  DB()[n.id] = n
  Tell(n)
  Refresh()
end
local function Changed(n, fields)
  local o = {}
  for k, v in pairs(n) do o[k] = v end
  for k, v in pairs(fields) do o[k] = v end
  o.t, o.last = math.max(time(), n.t + 1), ns.Me()
  Save(o)
  return o
end

-- Returns the note, or nil and why not.
function N.Add(text)
  if not ns.IsOfficer() then return nil, "Officer notes are for officers." end
  text = Str(text, MAXLEN)
  if not text then return nil, "Type the note first." end
  if #N.List() >= MAX then return nil, "That's the most there can be (" .. MAX .. "). Delete one first." end
  local n = { id = ns.Me() .. "#" .. time() .. "#" .. math.random(1000, 9999), text = text, on = true, by = ns.Me(),
    made = time(), t = time(), last = ns.Me(), p = 0 }
  Save(n)
  ns.Log("officernotes", "added one")
  return n
end
function N.SetText(id, text)
  local n = DB()[id]
  text = Str(text, MAXLEN)
  if not n or n.gone or not text or text == n.text or not ns.IsOfficer() then return end
  -- New wording: everyone gets to see it again.
  local seen = Seen()
  for k in pairs(seen) do if k:sub(1, #id + 1) == id .. ":" then seen[k] = nil end end
  Changed(n, { text = text })
end
function N.SetOn(id, on)
  local n = DB()[id]
  if n and not n.gone and ns.IsOfficer() then Changed(n, { on = on and true or false }) end
end
function N.Remove(id)
  local n = DB()[id]
  if not n or n.gone or not ns.IsOfficer() then return end
  n = Changed(n, { gone = true, on = false })
  n.text = nil
  local seen = Seen()
  for k in pairs(seen) do if k:sub(1, #id + 1) == id .. ":" then seen[k] = nil end end
  ns.Log("officernotes", "deleted one")
end

---------------------------------------------------------------------------
-- Posting them in officer chat
---------------------------------------------------------------------------
function N.Post(id)
  local n = DB()[id]
  if not n or n.gone or not n.text or not ns.IsOfficer() or not IsInGuild() then return false end
  local ok, err = ns.Chat(n.text, "OFFICER")
  ns.Log("officernotes", (ok and "posted: " or "FAILED to post: ") .. n.text .. (ok and "" or (" (" .. tostring(err) .. ")")))
  if not ok then return false end
  n.p = time()
  ns.db.officerNoteLast = time()
  CountSeen(id)
  Tell(n, id)
  Refresh()
  return true
end

-- Highest rank online whose add-on knows how; same rank, alphabetical. An officer on an older version never counts,
-- or nothing would be posted while they're the highest one on.
function N.Poster()
  local roster = ns.Announce.Roster()
  local best, bestR = ns.Me(), (roster[ns.Me()] or {}).rankIndex or 99
  for _, o in ipairs(Officers()) do
    local r = roster[o] and roster[o].rankIndex or 99
    if capable[o] and (r < bestR or (r == bestR and o < best)) then best, bestR = o, r end
  end
  return best
end

-- Is there an officer besides me to read it? With or without the add-on: it's ordinary officer chat.
local function Readers()
  local out = {}
  for name, r in pairs(ns.Announce.Roster()) do
    if r.online and name ~= ns.Me() and ns.Announce.IsOfficerName(name) then out[#out + 1] = name end
  end
  return out
end

function N.Next()
  local readers = Readers()
  if #readers == 0 then return nil end
  local seen, enough, best, bestFresh = Seen(), ns.Announce.DB().set.seenEnough or 5, nil, nil
  for _, n in ipairs(N.List()) do
    if n.on then
      local fresh = 0
      for _, name in ipairs(readers) do if (seen[n.id .. ":" .. name] or 0) < enough then fresh = fresh + 1 end end
      local wait = fresh > 0 and DAY or 7 * DAY
      if time() - (n.p or 0) >= wait and (not best or fresh > bestFresh or (fresh == bestFresh and (n.p or 0) < (best.p or 0))) then
        best, bestFresh = n, fresh
      end
    end
  end
  return best
end

local readyAt
local function Tick()
  if not IsInGuild() or not ns.IsOfficer() then return end
  local on = {}
  for _, o in ipairs(Officers()) do
    on[o] = true
    if not greeted[o] then greeted[o] = true; Send({ hi = true, l = All() }, o) end
  end
  for o in pairs(greeted) do if not on[o] then greeted[o], capable[o] = nil, nil end end
  if not readyAt or GetTime() < readyAt or (InCombatLockdown and InCombatLockdown()) then return end
  if time() - (ns.db.officerNoteLast or 0) < HOUR or N.Poster() ~= ns.Me() then return end
  local n = N.Next()
  if n then N.Post(n.id) end
end

ns.OnReady(function()
  readyAt = GetTime() + 180     -- hear from the other officers first
  -- Forget who saw what for notes that are gone.
  local seen, db = Seen(), DB()
  for k in pairs(seen) do local n = db[k:match("^(.*):[^:]*$") or ""]; if not n or n.gone then seen[k] = nil end end
  C_Timer.NewTicker(30, ns.Guard("officernotes", Tick))
end)
