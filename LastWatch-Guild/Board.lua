-- Last Watch: the shared board. (1.15.0)
-- One small system for every guild-wide list that everybody's add-on keeps a copy of: the Grudge List,
-- mentors, the bounty board, dungeon and raid sign-ups and contests. It works like crafting orders:
--   * every entry has an id, a revision and who changed it last; higher revision wins everywhere
--   * a change goes to the guild at once; after logging in, the add-on lists what it knows and
--     other add-ons fill in what's missing, a few seconds apart, without repeating each other
--   * each kind of list says which fields it has (anything else is dropped) and who may change it
--
-- Messages:
--   b  one entry (kind and record), sent to the guild whenever it changes
--   n  "these are the entries I know" (kind:id=rev,...), once after logging in
--   p  "please send me these" (whisper)
-- (Lower-case letters: the upper-case ones are taken by raids, announcements and the rest.)

local _, ns = ...
local IsInGuild = ns.InGuild              -- Last Watch only (Core.lua)
local GetNumGuildMembers = ns.GuildCount   -- Last Watch only (Core.lua)
local Bd = {}
ns.Board = Bd

local S, C = ns.Serialize, ns.Comm
local DAY = 86400
local kinds = {}
local FUTURE, JUMP = 2 * DAY, 100000    -- 1.30.0: nobody's clock is further ahead, and no entry changes that often, so nothing can be locked for good

local function DB(kind)
  ns.db.board = ns.db.board or {}
  ns.db.board[kind] = ns.db.board[kind] or {}
  return ns.db.board[kind]
end

local function Str(v, max) if type(v) == "string" and v ~= "" then return ns.Clean(v:sub(1, max)) end end
local function Num(v, lo, hi) if type(v) == "number" and v >= lo and v <= hi then return math.floor(v) end end

function Bd.IsOfficerName(name) return ns.IsOfficerName(name) end

-- spec = {
--   fields = { field = { "s", maxLen } | { "n", lo, hi } | { "b" } | { "list", maxItems, maxLen } },
--   may = function(new, old, who) -> true if `who` may write this (new or changed) entry
--   keepDays = how long a deleted or finished entry stays before it's dropped (default 2)
--   merge = the map field where everybody only writes their own part (live = function(rec) -> true while that's allowed)
--   finished = function(rec) -> true when the entry is done (then it's dropped after keepDays)
--   onChange = function(rec, old, fromWire) (optional; tell the player, refresh the window)
-- }
function Bd.Define(kind, spec) kinds[kind] = spec end

local function Clean(kind, r)
  local spec = kinds[kind]
  if not spec or type(r) ~= "table" then return nil end
  local o = { id = Str(r.id, 80), by = Str(r.by, 40), last = Str(r.last, 40),
              rev = Num(r.rev, 1, 1e9), t = Num(r.t, 0, 4102444800), made = Num(r.made, 0, 4102444800),
              gone = r.gone == true or nil }
  if not (o.id and o.by and o.last and o.rev and o.t and o.made) then return nil end
  for f, def in pairs(spec.fields) do
    local v = r[f]
    if def[1] == "s" then o[f] = Str(v, def[2])
    elseif def[1] == "n" then o[f] = Num(v, def[2], def[3])
    elseif def[1] == "b" then o[f] = (v == true) or nil
    elseif def[1] == "list" and type(v) == "table" then
      local l = {}
      for i = 1, math.min(#v, def[2]) do
        local s = Str(v[i], def[3])
        if s then l[#l + 1] = s end
      end
      o[f] = l
    elseif def[1] == "map" and type(v) == "table" then   -- name -> small string (sign-ups, scores)
      local m, n = {}, 0
      for k2, v2 in pairs(v) do
        if n >= def[2] then break end
        local key = Str(k2, 40)
        local val = (type(v2) == "number" and v2 >= -1e9 and v2 <= 1e9) and v2 or Str(v2, def[3])
        if key and val then m[key] = val; n = n + 1 end
      end
      o[f] = m
    end
  end
  return o
end

local function Newer(a, b)
  if not b then return true end
  if a.rev ~= b.rev then return a.rev > b.rev end
  if a.t ~= b.t then return a.t > b.t end
  return tostring(a.last) < tostring(b.last)
end

local function Gone(kind, o)
  local spec = kinds[kind]
  local keep = (spec.keepDays or 2) * DAY
  if (o.gone or (spec.finished and spec.finished(o))) and (time() - (o.t or 0) > keep or (o.t or 0) > time() + FUTURE) then return true end
  if spec.expire and spec.expire(o) then return true end
  return false
end

function Bd.Prune(kind)
  local db = DB(kind)
  for id, o in pairs(db) do if Gone(kind, o) then db[id] = nil end end
end

-- Live entries (not deleted), as a list.
function Bd.List(kind)
  local out = {}
  for _, o in pairs(DB(kind)) do if not o.gone then out[#out + 1] = o end end
  return out
end
function Bd.Get(kind, id)
  local o = DB(kind)[id]
  if o and not o.gone then return o end
end

local heard = {}
local function Send(kind, o, channel, target)
  C.Send("b", S.Encode({ k = kind, r = o }), channel or "GUILD", target)
  if (channel or "GUILD") == "GUILD" then heard[kind .. "\001" .. o.id] = { rev = o.rev, when = GetTime() } end
end

local function Changed(kind, o, old, fromWire)
  local spec = kinds[kind]
  if spec.onChange then ns.Safe("board " .. kind, spec.onChange, o, old, fromWire) end
  if ns.RefreshWindow then ns.RefreshWindow() end
end

-- Write an entry (new or changed) as me, and send it. fields: values to set; false clears a field.
-- Returns the new record, or nil and a reason.
function Bd.Write(kind, id, fields)
  local spec = kinds[kind]
  local old = DB(kind)[id]
  local new = {}
  if old then for k, v in pairs(old) do new[k] = v end end
  for k, v in pairs(fields) do if v == false then new[k] = nil else new[k] = v end end
  new.id = id
  new.by = new.by or ns.Me()
  new.made = new.made or time()
  new.rev = ((old and old.rev) or 0) + 1
  new.t = (old and old.t > time() and old.t < time() + FUTURE) and old.t or time()
  new.last = ns.Me()
  local clean = Clean(kind, new)
  if not clean then return nil, "that entry isn't valid" end
  if not spec.may(clean, old, ns.Me()) then return nil, "you can't change that one" end
  DB(kind)[id] = clean
  Send(kind, clean)
  ns.Log("board", kind .. " " .. id .. " rev " .. clean.rev .. (clean.gone and " (removed)" or ""))
  Changed(kind, clean, old, false)
  return clean
end

function Bd.Remove(kind, id) return Bd.Write(kind, id, { gone = true }) end

-- True when `new` and `old` are the same except for one key of one map field (like signups[name]).
-- Used so a member can sign up or post their own score without being able to change anything else.
local function Same(a, b)
  if type(a) ~= type(b) then return false end
  if type(a) ~= "table" then return a == b end
  for k, v in pairs(a) do if not Same(v, b[k]) then return false end end
  for k in pairs(b) do if a[k] == nil then return false end end
  return true
end
function Bd.SameExcept(new, old, field, key)
  if not old then return false end
  local skip = { rev = true, t = true, last = true }
  for k, v in pairs(new) do
    if not skip[k] and k ~= field and not Same(v, old[k]) then return false end
  end
  for k in pairs(old) do
    if not skip[k] and k ~= field and new[k] == nil then return false end
  end
  local nm, om = new[field] or {}, old[field] or {}
  for k, v in pairs(nm) do if k ~= key and not Same(v, om[k]) then return false end end
  for k in pairs(om) do if k ~= key and nm[k] == nil then return false end end
  return true
end

-- A new id that starts with my name, so nobody can post in someone else's name.
function Bd.NewId()
  return ns.Me() .. "#" .. time() .. "#" .. math.random(100, 999)
end
function Bd.OwnId(o) return o.id:sub(1, #o.by + 1) == o.by .. "#" end

---------------------------------------------------------------------------
-- Receiving
---------------------------------------------------------------------------
-- 1.29.0: two people posting their own score (or their own name) at the same moment both make "revision 5", and each used to
-- turn the other's away. For a list that says merge = "field", what's new in that field is taken over instead: only their
-- own part when it comes from the person themselves, all of it when somebody else passes the entry along.
local function Merge(spec, o, old, direct)
  local f = spec.merge
  if not f or not old or old.gone or o.gone or not direct and o.rev < old.rev then return nil end
  if spec.live and not (spec.live(old) and spec.live(o)) then return nil end
  local map, any = {}, false
  for k, v in pairs(old[f] or {}) do map[k] = v end
  for k, v in pairs(o[f] or {}) do
    if not direct or k == o.last then
      local c = map[k]
      if c == nil or type(c) == "number" and type(v) == "number" and v > c then map[k] = v; any = true end
    end
  end
  if not any then return nil end
  local new = {}
  for k, v in pairs(old) do new[k] = v end
  new[f], new.rev, new.t, new.last = map, math.max(o.rev, old.rev), math.max(o.t, old.t), o.last
  return new
end

local MAX_EACH = 200
local function HowMany(db, who)
  local n = 0
  for _, e in pairs(db) do if e.by == who then n = n + 1 end end
  return n
end

C.On("b", function(sender, payload, channel)
  if not ns.Sync.InGuild(sender) then return end
  local msg = S.Decode(payload)
  local kind = type(msg) == "table" and msg.k
  local spec = kind and kinds[kind]
  if not spec then return end
  local o = Clean(kind, msg.r)
  if not o then ns.Log("board", "ignored a bad " .. tostring(kind) .. " entry from " .. sender); return end
  local db = DB(kind)
  local old = db[o.id]
  if o.t > time() + FUTURE or o.made > time() + FUTURE or o.rev - (old and old.rev or 0) > JUMP then
    ns.Log("board", "ignored " .. kind .. " " .. o.id .. " from " .. sender .. ": its number or its time can't be right"); return
  end
  -- Whose entry it is never changes, whatever the message says.
  if old then o.by, o.made = old.by, old.made end
  -- 1.29.0: a copy passed along counts only from an officer, or from someone who could have written it themselves (the same
  -- rule orders and bank requests have). Otherwise a changed add-on could put any officer's name on an entry.
  local vouched = sender == o.last or Bd.IsOfficerName(sender)
  if not vouched and not spec.may(o, old, sender) then
    ns.Log("board", "ignored " .. kind .. " " .. o.id .. ": changed by " .. o.last .. " but sent by " .. sender); return
  end
  -- Nobody but an officer fills everyone's lists: that many of your own on one list is plenty.
  if not old and not Bd.IsOfficerName(o.by) and HowMany(db, o.by) >= MAX_EACH then
    ns.Log("board", "ignored " .. kind .. " " .. o.id .. ": " .. o.by .. " has too many already"); return
  end
  if channel == "GUILD" then heard[kind .. "\001" .. o.id] = { rev = o.rev, when = GetTime() } end
  if old and not (Newer(o, old) and spec.may(o, old, o.last)) then
    local both = vouched and Merge(spec, o, old, sender == o.last)
    if both then db[o.id] = both; return Changed(kind, both, old, true) end
  end
  if old and not Newer(o, old) then return end
  -- The person named as the last writer must be allowed to write it (checked against the roster).
  if not spec.may(o, old, o.last) then ns.Log("board", "ignored " .. kind .. " " .. o.id .. ": " .. o.last .. " can't change it"); return end
  if Gone(kind, o) then return end
  db[o.id] = o
  Changed(kind, o, old, true)
end)

C.On("n", function(sender, payload)
  if not ns.Sync.InGuild(sender) or C.TooOften(sender, "n", 3, 300) then return end
  local theirs = {}
  for kind, id, rev in tostring(payload):gmatch("([%a]+):([^,=]+)=(%d+)") do theirs[kind .. "\001" .. id] = tonumber(rev) end
  local want = {}
  for key, rev in pairs(theirs) do
    local kind, id = key:match("^(.-)\001(.*)$")
    local mine = kinds[kind] and DB(kind)[id]
    if kinds[kind] and (not mine or mine.rev < rev) then want[#want + 1] = kind .. ":" .. id end
  end
  for kind in pairs(kinds) do
    for id, o in pairs(DB(kind)) do
      local key = kind .. "\001" .. id
      if not Gone(kind, o) and (not theirs[key] or theirs[key] < o.rev) then
        local rev, asked = o.rev, GetTime()
        ns.After(2 + math.random() * 12, function()
          local now = DB(kind)[id]
          if not now or now.rev ~= rev then return end
          local h = heard[key]
          if h and h.rev >= rev and h.when >= asked then return end
          Send(kind, now)
        end)
      end
    end
  end
  if #want > 0 then
    local ask = {}
    for i = 1, math.min(#want, 40) do ask[i] = want[i] end
    C.Send("p", table.concat(ask, ","), "WHISPER", sender)
  end
end)

C.On("p", function(sender, payload)
  if not ns.Sync.InGuild(sender) or C.TooOften(sender, "p", 6, 300) then return end
  local n = 0
  for kind, id in tostring(payload):gmatch("([%a]+):([^,]+)") do
    local o = kinds[kind] and DB(kind)[id]
    if o and n < 40 then Send(kind, o, "WHISPER", sender); n = n + 1 end
  end
end)

local function Digest()                               -- the whole list, for guildies on a version before 1.30.0
  if not IsInGuild() then return end
  local parts = {}
  for kind in pairs(kinds) do
    Bd.Prune(kind)
    for id, o in pairs(DB(kind)) do parts[#parts + 1] = kind .. ":" .. id .. "=" .. o.rev end
  end
  C.Send("n", table.concat(parts, ","), "GUILD")
  ns.Log("board", "catch-up: told the guild about " .. #parts .. " board entries")
end

ns.OnReady(function()
  ns.CatchUp.Register("board", {
    list = function()
      local out = {}
      for kind in pairs(kinds) do
        for id, o in pairs(DB(kind)) do if not Gone(kind, o) then out[kind .. ":" .. id] = o.rev end end
      end
      return out
    end,
    want = function(ids, who) for i = 1, #ids, 40 do C.Send("p", table.concat(ids, ",", i, math.min(#ids, i + 39)), "WHISPER", who) end end,
    push = function(ids, who)
      for i = 1, math.min(#ids, 60) do
        local kind, id = ids[i]:match("^([^:]+):(.+)$")
        local o = kinds[kind] and DB(kind)[id]
        if o then Send(kind, o, "WHISPER", who) end
      end
    end,
    old = Digest,
  })
  C_Timer.NewTicker(1800, ns.Guard("board prune", function() for kind in pairs(kinds) do Bd.Prune(kind) end end))
end)

Bd._Clean, Bd._Newer = Clean, Newer
