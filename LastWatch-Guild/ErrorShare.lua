-- Last Watch: errors on anybody's computer reach the Guild Leader. (1.30.0)
-- When one of our add-ons breaks for a guildie, their copy quietly tells the Guild Leader's: which add-on and version, the error, where
-- in the code, and how many times. If the Guild Leader isn't on, an officer's add-on holds it and passes it along when he is. Everything
-- ends up in one list, the same error from ten people as one entry, in the debug report and the saved file.
--   * Only errors from our own add-ons, never anybody else's.
--   * The error, the place in the code, the versions and the character's name. No chat, no whispers, nothing else about them.
--   * Each person can switch it off: Guild life > Settings.
--
--   z  { e = { errors } }  one or more errors (whisper to the Guild Leader or an officer)
--      { ok = { keys } }   got them, so they aren't sent again

local _, ns = ...
local IsInGuild = ns.InGuild              -- Last Watch only (Core.lua)
local X = {}
ns.ErrorShare = X

local C, S = ns.Comm, ns.Serialize
local KEEP, PEOPLE, PER_MESSAGE, PER_SESSION = 300, 40, 3, 40
X.stats = { sent = 0, got = 0, passed = 0 }

local function DB()                       -- key -> { key, a = add-on, v = version, k = kind, m = message, s = stack, g = game, first, last, who = { name = times }, to = { name = true } }
  ns.db.guildErrors = ns.db.guildErrors or {}
  return ns.db.guildErrors
end
local function Sent()                     -- key -> how many times it had happened when it was last sent
  ns.db.errorsSent = ns.db.errorsSent or {}
  return ns.db.errorsSent
end
function X.On() return ns.db.settings.shareErrors ~= false end
function X.Set(v) ns.db.settings.shareErrors = v and true or false; ns.Log("errors", "sharing errors " .. (v and "on" or "off")) end

local function AmLeader() local _, _, idx = GetGuildInfo("player"); return IsInGuild() and idx == 0 end
X.AmLeader = AmLeader

local function Text(v, max) if type(v) == "string" and v ~= "" then return (ns.Clean(v:sub(1, max)):gsub("[%z\1-\8\11-\31]", " ")) end end
-- Two copies of the same mistake can differ in a number (a time, an ID), so long numbers don't count when telling them apart.
-- Line numbers do.
local function Key(a, v, m)
  local plain = (Text(m, 500) or ""):gsub("(:?)(%d+)", function(c, n) if c == "" and #n > 3 then return "0" end end)
  return ns.Sync.Hash(tostring(a) .. "|" .. tostring(v) .. "|" .. plain:sub(1, 300))
end

local function Num(v, lo, hi) if type(v) == "number" and v >= lo and v <= hi then return math.floor(v) end end

-- Add to the list. who = { name = times }. Returns the entry, and whether it's one we hadn't seen.
local function Add(e, who)
  local db, new = DB(), false
  local mine = db[e.key]
  if not mine then
    local n, oldest = 0, nil
    for _, x in pairs(db) do n = n + 1; if not oldest or (x.last or 0) < (oldest.last or 0) then oldest = x end end
    if n >= KEEP then db[oldest.key] = nil end
    mine, new = { key = e.key, a = e.a, v = e.v, k = e.k, m = e.m, s = e.s, g = e.g, first = e.first, last = e.last, who = {} }, true
    db[e.key] = mine
  end
  mine.first, mine.last = math.min(mine.first or e.first, e.first), math.max(mine.last or 0, e.last)
  mine.s = mine.s or e.s
  local n, changed = 0, new
  for _ in pairs(mine.who) do n = n + 1 end
  for name, c in pairs(who) do
    if not mine.who[name] and n < PEOPLE then mine.who[name] = 0; n = n + 1 end
    if mine.who[name] and c > mine.who[name] then mine.who[name] = c; changed = true end
  end
  if changed then mine.to = nil end                        -- there's more to tell
  return mine, new
end

---------------------------------------------------------------------------
-- Mine
---------------------------------------------------------------------------
-- What the error recorder has written down for our add-ons on this computer.
local function Mine()
  local R, out = _G.DevVulxErrors, {}
  if not (R and R.All) then return out end
  local game = GetBuildInfo and select(1, GetBuildInfo()) or "?"
  for _, e in ipairs(R.All()) do
    if not e.notMine and type(e.msg) == "string" then
      local a, v = R.Nice(e.addon), tostring(e.version or "?")
      out[#out + 1] = { key = Key(a, v, e.msg), a = a, v = v, k = e.kind, m = e.msg:sub(1, 500), s = e.stack ~= "" and tostring(e.stack or ""):sub(1, 700) or nil,
        g = game, c = e.count or 1, first = time(), last = time(), when = e.last }
    end
  end
  return out
end

-- Who to tell: the Guild Leader if their add-on is on, or else the highest-ranked officer whose is.
local function Target()
  local best, rank
  local present = ns.Announce and ns.Announce.OfficersOnline and ns.Announce.OfficersOnline() or {}
  local map = ns.RosterMap()
  for _, name in ipairs(present) do
    local r = map[name]
    if r and r.online and name ~= ns.Me() and (not best or r.rankIndex < rank or (r.rankIndex == rank and name < best)) then best, rank = name, r.rankIndex end
  end
  return best, rank == 0
end
X.Target = Target

local waiting, sentNow = {}, 0             -- key -> { at, count } sent and not answered yet
local function Pack(list, who)
  local i = 1
  while i <= #list do
    local part = {}
    while i <= #list and #part < PER_MESSAGE do part[#part + 1] = list[i]; i = i + 1 end
    C.Send("z", S.Encode({ e = part }), "WHISPER", who)
  end
end

function X.Send()
  if not IsInGuild() or not X.On() then return 0 end
  local mine = Mine()
  if AmLeader() then                       -- already where they need to be
    for _, e in ipairs(mine) do if (Sent()[e.key] or 0) < e.c then Add(e, { [ns.Me()] = e.c }); Sent()[e.key] = e.c end end
    return 0
  end
  local who, leader = Target()
  if not who then return 0 end
  local out = {}
  for _, e in ipairs(mine) do
    local before = Sent()[e.key]
    local w = waiting[e.key]
    -- New, or happening ten times as often as when it was last sent.
    if (not before or e.c >= before * 10) and not (w and GetTime() - w.at < 300) and sentNow < PER_SESSION then
      waiting[e.key] = { at = GetTime(), c = e.c }
      sentNow = sentNow + 1
      out[#out + 1] = { a = e.a, v = e.v, k = e.k, m = e.m, s = e.s, g = e.g, t = e.last, w = { [ns.Me()] = e.c } }
    end
  end
  -- What I'm holding for the Guild Leader.
  if leader and ns.IsOfficer() then
    for _, e in pairs(DB()) do
      if not (e.to and e.to[who]) and not (waiting[e.key] and GetTime() - waiting[e.key].at < 300) and #out < 30 then
        waiting[e.key] = { at = GetTime(), held = true }
        out[#out + 1] = { a = e.a, v = e.v, k = e.k, m = e.m, s = e.s, g = e.g, t = e.last, w = e.who }
        X.stats.passed = X.stats.passed + 1
      end
    end
  end
  if #out > 0 then
    Pack(out, who)
    X.stats.sent = X.stats.sent + #out
    ns.Log("errors", "sent " .. #out .. " errors to " .. who)
  end
  return #out
end

---------------------------------------------------------------------------
-- Everybody's, on the Guild Leader's and the officers' computers
---------------------------------------------------------------------------
C.On("z", function(sender, payload, channel)
  if channel ~= "WHISPER" or not ns.Sync.InGuild(sender) then return end
  local m = S.Decode(payload)
  if type(m) ~= "table" then return end
  if type(m.ok) == "table" then
    if not ns.IsOfficerName(sender) then return end
    for i = 1, math.min(#m.ok, 20) do
      local key = m.ok[i]
      local w = waiting[key]
      if w then
        if w.c then Sent()[key] = w.c end
        if DB()[key] then DB()[key].to = DB()[key].to or {}; DB()[key].to[sender] = true end
        waiting[key] = nil
      end
    end
    return
  end
  if type(m.e) ~= "table" or not ns.IsOfficer() then return end
  local ok, officer = {}, ns.IsOfficerName(sender)
  for i = 1, math.min(#m.e, PER_MESSAGE) do
    local r = m.e[i]
    if type(r) == "table" then
      local e = { a = Text(r.a, 40), v = Text(r.v, 24), k = Text(r.k, 12), m = Text(r.m, 500), s = Text(r.s, 700), g = Text(r.g, 16),
        last = math.min(Num(r.t, 1e9, 4102444800) or time(), time()) }
      if e.a and e.v and e.m then
        e.first = e.last
        e.key = Key(e.a, e.v, r.m)
        local who, n = {}, 0
        for name, c in pairs(type(r.w) == "table" and r.w or {}) do
          -- Only an officer passes along somebody else's.
          if type(name) == "string" and #name <= 40 and Num(c, 1, 1e6) and (name == sender or officer) and n < PEOPLE then who[ns.Clean(name)] = Num(c, 1, 1e6); n = n + 1 end
        end
        if n > 0 then
          local mine, new = Add(e, who)
          ok[#ok + 1] = mine.key
          if new then
            X.stats.got = X.stats.got + 1
            ns.Log("errors", "got one from " .. sender .. ": " .. e.a .. " " .. e.v .. ": " .. e.m:sub(1, 120):gsub("\n", " "))
            if AmLeader() then ns.Print(e.a .. " ran into an error for " .. (next(who) or sender) .. ". It's saved with the others under Officers > Tests.") end
          end
        end
      end
    end
  end
  if #ok > 0 then C.Send("z", S.Encode({ ok = ok }), "WHISPER", sender) end
  if ns.RefreshWindow then ns.RefreshWindow() end
end)

-- Newest first.
function X.List()
  local out = {}
  for _, e in pairs(DB()) do out[#out + 1] = e end
  table.sort(out, function(a, b) if a.last ~= b.last then return a.last > b.last end return a.key < b.key end)
  return out
end
function X.People(e)
  local names, total = {}, 0
  for name, c in pairs(e.who) do names[#names + 1] = name; total = total + c end
  table.sort(names, function(a, b) if e.who[a] ~= e.who[b] then return e.who[a] > e.who[b] end return a < b end)
  return names, total
end
function X.Clear() local n = 0; for _ in pairs(DB()) do n = n + 1 end ns.db.guildErrors = {}; ns.Log("errors", "cleared " .. n .. " guild errors") end

function X.Report(add)
  local list = X.List()
  add("ERRORS FROM THE WHOLE GUILD (" .. #list .. ")")
  if #list == 0 then add("  none") end
  for _, e in ipairs(list) do
    local names, total = X.People(e)
    add("  " .. e.a .. " " .. e.v .. "  ·  " .. #names .. (#names == 1 and " person, " or " people, ") .. total .. (total == 1 and " time" or " times") .. "  ·  first " .. date("%m-%d %H:%M", e.first) .. ", last " .. date("%m-%d %H:%M", e.last)
      .. "  ·  " .. table.concat(names, ", ", 1, math.min(5, #names)) .. (#names > 5 and " and more" or "") .. (e.g and ("  ·  game " .. e.g) or ""))
    add("    " .. e.m:gsub("\n", "\n    "))
    if e.s then add("    " .. e.s:gsub("\n", "\n    ")) end
  end
end

function X.Status()
  local n, held = 0, 0
  for _ in pairs(DB()) do n = n + 1 end
  for _ in pairs(waiting) do held = held + 1 end
  local who = Target()
  return (X.On() and "on" or "off") .. ", " .. #Mine() .. " of my own, " .. n .. " from the guild, sent " .. X.stats.sent .. ", waiting for an answer " .. held .. ", " .. (AmLeader() and "they come to me" or ("goes to " .. tostring(who or "nobody on yet")))
end

ns.Command("testerror", nil, function()
  if _G.DevVulxErrors and _G.DevVulxErrors.Record then _G.DevVulxErrors.Record("error", "Interface/AddOns/LastWatch-Guild/ErrorShare.lua:1: a made-up error, to try out the sharing", "", "LastWatch-Guild") end
  ns.Print("made up an error. " .. (AmLeader() and "It's on your list under Officers > Tests." or "It goes to the Guild Leader within a couple of minutes."))
  if AmLeader() then X.Send() end
end)

ns.OnReady(function()
  ns.After(75 + math.random() * 30, function() ns.Safe("share errors", X.Send) end)
  C_Timer.NewTicker(120, ns.Guard("share errors", X.Send))
end)
