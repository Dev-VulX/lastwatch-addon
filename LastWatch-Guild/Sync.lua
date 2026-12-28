-- Last Watch: sharing character data between guild members' add-ons.
--   D  a character's data (sent to the guild when it changes, or to one person who asked)
--   W  "who's got what?"  -- sent once after logging in
--   H  "my data is from <time>"  -- the answer to W
--   R  "please send me your data"
--   I  officer relay: "here's whose data I have, and how fresh"   (officer to officer)
--   J  officer relay: "send me these people"                       (officer to officer)
--   M  officer relay: one member's data, passed along              (officer to officer)
--   i  only the parts of my character that changed (1.30.0, see "In parts" below)
--   j  officer relay in parts (1.30.0): which members' data differs, and only the parts of it that do
-- Members only ever send their own character. Only officers pass along other people's data,
-- and only to other officers, so whoever uploads to the website has the whole guild.
-- Nothing here reads chat or whispers.

local _, ns = ...
local IsInGuild = ns.InGuild              -- Last Watch only (Core.lua)
local GetNumGuildMembers = ns.GuildCount   -- Last Watch only (Core.lua)
local Y = {}
ns.Sync = Y

local S, C = ns.Serialize, ns.Comm
local lastBroadcast = -9999
local lastAsked = {}            -- who we've asked for data, and when
local guildies = {}             -- names currently on the guild roster

---------------------------------------------------------------------------
-- Guild roster cache
---------------------------------------------------------------------------
local function ReadRoster()
  if not IsInGuild() then return end
  local n = GetNumGuildMembers()
  if not n or n == 0 then return end
  local fresh = {}
  for i = 1, n do
    local name = GetGuildRosterInfo(i)
    if name then fresh[ns.Short(name)] = true end
  end
  guildies = fresh
end
ns.On("GUILD_ROSTER_UPDATE", function() ns.Debounce("roster", 1, ReadRoster) end)

function Y.InGuild(name)
  if not next(guildies) then return true end   -- roster not loaded yet; guild channel is guild-only anyway
  return guildies[name] == true
end

---------------------------------------------------------------------------
-- One recipe book (1.30.0). What a recipe takes is the same whoever makes it, but every crafter's sheet had its own copy, which was
-- most of the memory and the saved file. Now they all point at one, and it's written to the saved file once.
---------------------------------------------------------------------------
local function Book(prof)
  ns.db.book = ns.db.book or {}
  ns.db.book[prof] = ns.db.book[prof] or {}
  return ns.db.book[prof]
end
local function SameMats(a, b)
  if a == b then return true end
  if a.y ~= b.y or #a.r ~= #b.r then return false end
  for i, x in ipairs(a.r) do local z = b.r[i]; if x.id ~= z.id or x.n ~= z.n or x.nm ~= z.nm then return false end end
  return true
end
function Y.InBook(prof, recipe, m)
  local b = Book(prof)
  if not b[recipe] then b[recipe] = m; return m end
  return SameMats(b[recipe], m) and b[recipe] or m
end
-- At logout, after the website copy is made: other people's lists that match the book are left out of the file. Never your own.
function Y.PackBook()
  for name, r in pairs(ns.db.members) do
    if name ~= ns.Me() and not ns.Profile.IsMine(name) then
      for prof, p in pairs(r.profs or {}) do
        if type(p.mats) == "table" and next(p.mats) then
          local all = true
          for recipe, m in pairs(p.mats) do if type(m) ~= "table" or type(m.r) ~= "table" or not SameMats(Y.InBook(prof, recipe, m), m) then all = false; break end end
          if all then p.mats, p.booked = nil, true end
        end
      end
    end
  end
end
-- And back when the add-on loads.
function Y.OpenBook()
  for _, r in pairs(ns.db.members) do
    for prof, p in pairs(type(r) == "table" and r.profs or {}) do
      if p.booked then
        local b = Book(prof)
        p.mats, p.booked = {}, nil
        for recipe in pairs(p.recipes or {}) do p.mats[recipe] = b[recipe] end
      end
    end
  end
end
ns.OnReady(function() ns.Safe("recipe book", Y.OpenBook) end)

---------------------------------------------------------------------------
-- Checking what comes in
---------------------------------------------------------------------------
local function Str(v, max) if type(v) == "string" then return ns.Clean(v:sub(1, max)) end end
local function Num(v, lo, hi) if type(v) == "number" and v >= lo and v <= hi then return math.floor(v) end end

local function CleanRecord(sender, r)
  if type(r) ~= "table" then return nil end
  local out = {
    name = sender,
    class = Str(r.class, 20), className = Str(r.className, 30), race = Str(r.race, 30),
    sex = (r.sex == 2 or r.sex == 3) and r.sex or nil,
    level = Num(r.level, 1, 100), addon = Str(r.addon, 20), main = Str(r.main, 40),
    mainPicked = (r.mainPicked == true and true) or (r.mainPicked == false and false) or nil,
    t = Num(r.t, 0, 4102444800) or 0,
    gear = {}, profs = {},
  }
  if not out.level or not out.class or out.t > time() + 2 * 86400 then return nil end      -- 1.30.0: from the future, it would never be replaced
  out.v = Y.CleanStamps(r.v)
  if type(r.alts) == "table" then
    out.alts = {}
    for i = 1, math.min(30, #r.alts) do out.alts[#out.alts + 1] = Str(r.alts[i], 40) end
  end
  if type(r.gear) == "table" then
    for slot, item in pairs(r.gear) do
      if Num(slot, 1, 19) and type(item) == "string" and item:match("^%d+:?%d*$") then out.gear[slot] = item end
    end
  end
  -- 1.14.0: what they can play while leveling (Party up tab).
  if type(r.roles) == "table" then
    out.roles = { tank = r.roles.tank == true or nil, heal = r.roles.heal == true or nil, dps = r.roles.dps == true or nil }
  end
  -- 1.20.0: the character sheet numbers (Strength, armor, crit and the rest).
  if type(r.sheet) == "table" and ns.Sheet then out.sheet = ns.Sheet.Clean(r.sheet) end
  if ns.Standing then out.rep = ns.Standing.Clean(r.rep) end          -- 1.30.0: faction reputation
  if type(r.ready) == "table" then out.ready = { ony = r.ready.ony == true, fr = Num(r.ready.fr, 0, 1000), step = Num(r.ready.step, 0, 30) } end
  out.gearInfo = {}
  if type(r.gearInfo) == "table" then
    for slot, g in pairs(r.gearInfo) do
      if Num(slot, 1, 19) and out.gear[slot] and type(g) == "table" and type(g.n) == "string" then
        out.gearInfo[slot] = { n = Str(g.n, 80), q = Num(g.q, 0, 8), l = Num(g.l, 0, 1000) }
      end
    end
  end
  -- Stats: plain numbers, plus three small tables of numbers.
  if type(r.stats) == "table" then
    local st = {}
    for k, v in pairs(r.stats) do
      -- 1.18.0: the game's own statistics, { [statistic id] = number }, and which of them are money.
      if (k == "game" or k == "gameMoney") and type(v) == "table" then
        local sub, n = {}, 0
        for id, num in pairs(v) do
          if n >= 500 then break end
          if Num(id, 1, 1000000) and type(num) == "number" and num >= 0 and num < 1e12 then sub[math.floor(id)] = num; n = n + 1 end
        end
        st[k] = sub
      elseif type(k) == "string" and #k <= 20 then
        if type(v) == "number" and v >= 0 and v < 1e12 then st[k] = v
        elseif type(v) == "string" and k == "lastEpic" then st[k] = ns.Clean(v:sub(1, 80))
        elseif type(v) == "table" and k == "snaps" then
          local list = {}
          for i = 1, math.min(#v, 120) do
            local sn = v[i]
            if type(sn) == "table" and type(sn.h) == "number" and type(sn.v) == "table" then
              local vals = {}
              for k2, v2 in pairs(sn.v) do if type(k2) == "string" and #k2 <= 20 and type(v2) == "number" then vals[k2] = v2 end end
              list[#list + 1] = { h = sn.h, v = vals }
            end
          end
          st.snaps = list
        elseif type(v) == "table" and (k == "mobTypes" or k == "deaths" or k == "miles") then
          local sub, n = {}, 0
          for k2, v2 in pairs(v) do
            if n >= 30 then break end
            if type(k2) == "string" and #k2 <= 30 and type(v2) == "number" and v2 >= 0 and v2 < 1e12 then sub[ns.Clean(k2)] = v2; n = n + 1 end
          end
          st[k] = sub
        end
      end
    end
    out.stats = st
  end
  if type(r.profs) == "table" then
    for pname, p in pairs(r.profs) do
      if ns.Profile.PROFESSIONS[pname] and type(p) == "table" then
        local q = { skill = Num(p.skill, 0, 1000), max = Num(p.max, 0, 1000), scanned = Num(p.scanned, 0, 4102444800), recipes = {} }
        local count = 0
        if type(p.recipes) == "table" then
          for rname, item in pairs(p.recipes) do
            if count >= 1000 then break end
            if type(rname) == "string" and #rname <= 80 and type(item) == "number" then
              q.recipes[ns.Clean(rname)] = math.floor(item); count = count + 1
            end
          end
        end
        -- Materials per recipe.
        if type(p.mats) == "table" then
          q.mats = {}
          local mc = 0
          for rname, m in pairs(p.mats) do
            if mc >= 1000 then break end
            if q.recipes[rname] and type(m) == "table" and type(m.r) == "table" then
              local list = {}
              for i = 1, math.min(10, #m.r) do
                local x = m.r[i]
                if type(x) == "table" and Num(x.n, 1, 1000) then
                  list[#list + 1] = { id = Num(x.id, 1, 99999999), n = Num(x.n, 1, 1000), nm = Str(x.nm, 80) }
                end
              end
              if #list > 0 then q.mats[rname] = Y.InBook(pname, rname, { y = Num(m.y, 1, 100) or 1, r = list }); mc = mc + 1 end
            end
          end
        end
        out.profs[pname] = q
      end
    end
  end
  return out
end

---------------------------------------------------------------------------
-- In parts (1.30.0)
-- One character is 10 to 30 KB, mostly recipes and statistics that hardly ever change. Sending all of it every time
-- somebody's miles went up was fine for ten people and would choke a guild of hundreds. So a character is a set of parts,
-- each with a stamp of when it last changed. What goes out is the stamps and the parts that changed. Whoever is missing a
-- part asks for that one.
--   base  who they are        gear, sheet, rep     st  our own counters   gm  the game's statistics   sn  hourly snapshots
--   p:Name  skill in a profession                  r:Name  its recipes and what they take
---------------------------------------------------------------------------
local BASE = { "class", "className", "race", "sex", "level", "addon", "main", "mainPicked", "alts", "roles", "ready" }
local SLOWLY = { st = true, gm = true, sn = true }      -- change all the time and nobody's waiting for them

function Y.CleanStamps(v)
  if type(v) ~= "table" then return nil end
  local out, n = {}, 0
  for k, t in pairs(v) do
    if n >= 60 then break end
    if type(k) == "string" and #k <= 24 and Num(t, 1, 4102444800) then out[k] = math.floor(t); n = n + 1 end
  end
  return next(out) and out or nil
end

-- A record as its parts.
local function Split(r)
  local out = { base = {}, gear = { gear = r.gear, gearInfo = r.gearInfo }, sheet = { sheet = r.sheet }, rep = { rep = r.rep }, st = {}, gm = {}, sn = {} }
  for _, k in ipairs(BASE) do out.base[k] = r[k] end
  for k, v in pairs(r.stats or {}) do
    local to = (k == "game" or k == "gameMoney") and out.gm or k == "snaps" and out.sn or out.st
    to[k] = v
  end
  for name, p in pairs(r.profs or {}) do
    local a, b = {}, {}
    for k, v in pairs(p) do if k == "recipes" or k == "mats" then b[k] = v else a[k] = v end end
    out["p:" .. name], out["r:" .. name] = a, b
  end
  return out
end
-- And back again.
local function Join(parts)
  local r = { gear = {}, gearInfo = {}, profs = {} }
  for id, part in pairs(parts) do
    local kind, name = id:match("^([pr]):(.+)$")
    if kind then
      r.profs[name] = r.profs[name] or {}
      for k, v in pairs(part) do r.profs[name][k] = v end
    elseif id == "st" or id == "gm" or id == "sn" then
      for k, v in pairs(part) do r.stats = r.stats or {}; r.stats[k] = v end
    else
      for k, v in pairs(part) do r[k] = v end
    end
  end
  return r
end
Y._Split, Y._Join = Split, Join

local function Hash(s)
  local h = 7
  for i = 1, #s do h = (h * 31 + s:byte(i)) % 2147483647 end
  return h
end
Y.Hash = Hash

-- What this character last told the guild: { t, v = { part = stamp }, h = { part = sum of what was in it } }. Saved, so logging in
-- with nothing new says so in one short message.
local function Told()
  ns.db.told = ns.db.told or {}
  local me = ns.Me()
  ns.db.told[me] = ns.db.told[me] or { t = 0, v = {}, h = {} }
  return ns.db.told[me]
end
local before = {}               -- part -> a copy of what was last sent, to send only the lines that changed
local lastSlow = -9999

local PATCHED = { gm = { "game", "gameMoney" }, r = { "recipes", "mats" } }
local function Patches(id) return PATCHED[id] or PATCHED[id:match("^(r):")] end
local function Copy(v)
  if type(v) ~= "table" then return v end
  local o = {}
  for k, x in pairs(v) do o[k] = Copy(x) end
  return o
end
-- Only the lines that are new or different, or nil when it's not worth it (first time, something was taken out, most of it changed).
local function Changes(id, now)
  local subs, was = Patches(id), before[id]
  if not subs or not was then return nil end
  local d, n, all = {}, 0, 0
  for _, sub in ipairs(subs) do
    local a, b = was[sub] or {}, now[sub] or {}
    for k in pairs(a) do if b[k] == nil then return nil end end
    for k, v in pairs(b) do
      all = all + 1
      if a[k] == nil or (type(v) == "table" and S.Encode(v) ~= S.Encode(a[k])) or (type(v) ~= "table" and v ~= a[k]) then
        d[sub] = d[sub] or {}; d[sub][k] = v; n = n + 1
        if sub == "mats" and now.recipes then d.recipes = d.recipes or {}; d.recipes[k] = now.recipes[k] end      -- what it takes only counts with its recipe
      end
    end
  end
  if n == 0 or n > all / 2 then return nil end
  return d
end

-- Looks for parts that changed since the last time and stamps them. Returns what to send, or nil when there's nothing.
local function Fresh(slowToo)
  local me, r = Told(), ns.Profile.Mine()
  local parts, full, patch = Split(r), {}, {}
  local now, any = time(), false
  for id, part in pairs(parts) do
    if next(part) and (slowToo or not SLOWLY[id] or not me.v[id]) then
      local h = Hash(S.Encode(part))
      if h ~= me.h[id] then
        local d = me.v[id] and Changes(id, part)
        if d then patch[id] = { b = me.v[id], d = d } else full[id] = part end
        me.h[id], me.v[id] = h, math.max(now, (me.v[id] or 0) + 1)
        if Patches(id) then before[id] = Copy(part) end
        any = true
      end
    end
  end
  for id in pairs(me.v) do if not parts[id] or not next(parts[id]) then me.v[id], me.h[id], before[id] = nil, nil, nil; any = true end end   -- a profession dropped
  if not any then return nil end
  me.t = math.max(now, me.t + 1)
  return { t = me.t, v = me.v, s = full, p = next(patch) and patch or nil }
end

---------------------------------------------------------------------------
-- Sending
---------------------------------------------------------------------------
-- The more people on, the longer between two sends, so the guild as a whole says about as much with 200 on as with 20.
local function Gap() return math.min(1200, math.max(120, ns.OnlineCount() * 4)) end
local function SlowGap() return math.min(3600, math.max(600, ns.OnlineCount() * 9)) end
Y.Gap, Y.SlowGap = Gap, SlowGap

local function MyPayload()
  local copy, me = {}, Told()
  for k, v in pairs(ns.Profile.Mine()) do if k ~= "seen" and k ~= "via" then copy[k] = v end end
  if me.t > 0 then copy.t, copy.v = me.t, me.v end
  return S.Encode(copy)
end

local function BroadcastMine(all)
  if not IsInGuild() then return end
  if C.Queued("i") or C.Queued("D") then ns.Debounce("broadcast", 30, BroadcastMine); return end    -- the last one hasn't gone out yet
  local slow = all == true or GetTime() - lastSlow >= SlowGap()
  local m = Fresh(slow)
  if slow then lastSlow = GetTime()
  else ns.Debounce("broadcast slowly", SlowGap() - (GetTime() - lastSlow) + 5, BroadcastMine) end       -- the rest, when it's due
  if not m then return end
  lastBroadcast = GetTime()
  local text, n = S.Encode(m), 0
  for _ in pairs(m.s) do n = n + 1 end
  for _ in pairs(m.p or {}) do n = n + 1 end
  C.Send("i", text, "GUILD")
  ns.Log("sync", "sent your character data to the guild: " .. n .. " parts, " .. #text .. " bytes")
end

Y.BroadcastNow = function() BroadcastMine(true) end   -- for the add-on checkup

function Y.MineChanged()
  ns.Debounce("broadcast", 20, function()
    local wait = Gap() - (GetTime() - lastBroadcast)
    if wait > 0 then ns.Debounce("broadcast", wait, BroadcastMine) else BroadcastMine() end
  end)
end

---------------------------------------------------------------------------
-- Receiving
---------------------------------------------------------------------------
local function Learned(name, r, how, bytes)
  if ns.Update then ns.Update.Saw(name, r.addon) end
  if ns.Watch then ns.Safe("watch", ns.Watch.Saw, name, r) end
  if ns.Announce then ns.Safe("epic check", ns.Announce.CheckEpics, name, r) end
  ns.Log("sync", "got character data from " .. name .. " (" .. how .. ", " .. bytes .. " bytes)")
  if ns.RefreshWindow then ns.RefreshWindow() end
end

-- The stamps of what we really have. Only officers keep everybody's page of game statistics (it goes to the website with their
-- upload); for a member it would be megabytes of other people's numbers nobody looks at, so theirs says 1: don't send it.
local function Have(r)
  local out = {}
  if not r or r.source == "inspect" then r = nil end
  for id, stamp in pairs(r and r.v or {}) do out[id] = stamp end
  if not ns.IsOfficer() then out.gm = 1
  elseif not (r and r.stats and r.stats.game) then out.gm = nil end
  return out
end

-- Puts the parts somebody sent on top of what we have. Returns the new record (nil when there's not enough to make one)
-- and whether a part is still missing.
local function Apply(name, m)
  local v = type(m) == "table" and Y.CleanStamps(m.v)
  local t = v and Num(m.t, 1, time() + 2 * 86400)
  if not t then return nil end
  local old = ns.db.members[name]
  if old and old.source == "inspect" then old = nil end
  local have, light = Have(old), not ns.IsOfficer()
  local got = {}
  if light then v.gm = nil end
  for id, part in pairs(type(m.s) == "table" and m.s or {}) do if v[id] and type(part) == "table" then got[id] = part end end
  -- New parts go through the same checks as a whole record. Class and level are filled in only so the check has something to look at.
  local raw = Join(got)
  raw.class, raw.level, raw.t = raw.class or "NONE", raw.level or 1, t
  local clean = CleanRecord(name, raw)
  if not clean then return nil end
  local fresh, parts, stamps, missing = Split(clean), old and Split(old) or {}, {}, false
  local gone = {}
  for id in pairs(parts) do if not v[id] and id:find("^[pr]:") then gone[id] = true end end
  for id in pairs(gone) do parts[id] = nil end
  if light then parts.gm = nil end
  for id, stamp in pairs(v) do
    local p = type(m.p) == "table" and m.p[id]
    if got[id] then parts[id], stamps[id] = fresh[id] or {}, stamp
    elseif have[id] == stamp then stamps[id] = stamp
    elseif type(p) == "table" and p.b == have[id] and have[id] and type(p.d) == "table" and Patches(id) then
      -- the changed lines, checked the same way, laid over the old ones
      local add = { class = "NONE", level = 1, t = t }
      for k, x in pairs(Join({ [id] = p.d })) do add[k] = x end
      if id == "gm" then add.stats = { game = type(p.d.game) == "table" and p.d.game or nil, gameMoney = type(p.d.gameMoney) == "table" and p.d.gameMoney or nil } end
      local c = CleanRecord(name, add)
      local new, mix = c and Split(c)[id] or {}, {}
      for sub, x in pairs(parts[id] or {}) do mix[sub] = {}; for k, y in pairs(type(x) == "table" and x or {}) do mix[sub][k] = y end end
      for sub, x in pairs(new) do mix[sub] = mix[sub] or {}; for k, y in pairs(type(x) == "table" and x or {}) do mix[sub][k] = y end end
      parts[id], stamps[id] = mix, stamp
    else
      missing, stamps[id] = true, have[id]
    end
  end
  if not (parts.base and parts.base.class and parts.base.class ~= "NONE" and parts.base.level) then return nil, true end
  local r = Join(parts)
  r.name, r.v, r.t = name, stamps, (missing and (old and old.t or 0)) or t
  return r, missing, old
end
Y._Apply = Apply

-- want: the stamp we're after. If it still hasn't come a few minutes later (it can be a long wait in their line), ask again, twice at most.
local function AskFor(name, wait, want, again)
  if lastAsked[name] and GetTime() - lastAsked[name] < 60 then return end
  lastAsked[name] = GetTime()
  local function Behind() local r = ns.db.members[name]; return not r or r.source == "inspect" or (r.t or 0) < want end
  ns.After(wait or 0, function()
    if Behind() then C.Send("R", S.Encode(Have(ns.db.members[name])), "WHISPER", name) end
  end)
  if (again or 0) < 2 then
    ns.After((wait or 0) + 240 + math.random() * 120, function()
      if IsInGuild() and Behind() and (ns.RosterMap()[name] or {}).online then lastAsked[name] = nil; AskFor(name, 0, want, (again or 0) + 1) end
    end)
  end
end
-- When a lot of people may be missing the same thing, they don't all ask in the same second.
local function Spread() return 2 + math.random() * math.min(60, 3 + ns.OnlineCount() * 0.3) end

C.On("i", function(sender, payload, channel)
  if channel ~= "GUILD" and not Y.InGuild(sender) then return end
  local m = S.Decode(payload)
  local r, missing, old = Apply(sender, m)
  if r then
    r.seen, r.via = time(), nil
    ns.db.members[sender] = r
    Learned(sender, r, channel, #payload)
  end
  if missing then
    local want = m.t
    AskFor(sender, Spread(), want)                                  -- somebody else's asking may bring it before our turn
  end
end)

C.On("D", function(sender, payload, channel)
  if channel ~= "GUILD" and not Y.InGuild(sender) then return end
  local r = CleanRecord(sender, S.Decode(payload))
  if not r then return end
  local old = ns.db.members[sender]
  -- Their own add-on always beats gear we saw by inspecting them.
  if old and old.source ~= "inspect" and (old.t or 0) > r.t and old.t < time() + 2 * 86400 then return end
  r.seen = time()
  if r.stats and not ns.IsOfficer() then r.stats.game, r.stats.gameMoney = nil, nil end
  ns.db.members[sender] = r
  Learned(sender, r, channel, #payload)
end)

-- "Mine is from then": only once what we're sending has gone out, or everybody would ask for what's already on its way.
local function SayWhen(channel, target)
  if C.Queued("i") or C.Queued("D") then ns.After(15 + math.random() * 10, function() SayWhen(channel, target) end); return end
  C.Send("H", tostring(Told().t), channel, target)
end

C.On("W", function(sender)
  if not Y.InGuild(sender) or C.TooOften(sender, "W", 3, 300) then return end
  ns.After(1 + math.random() * math.max(7, ns.OnlineCount() * 0.2), function() SayWhen("WHISPER", sender) end)
end)

C.On("H", function(sender, payload, channel)
  if not Y.InGuild(sender) then return end
  local stamp = tonumber(payload) or 0
  local old = ns.db.members[sender]
  if old then old.seen = time() end
  local have = (old and old.source ~= "inspect") and (old.t or 0) or 0
  if stamp > 0 and have < stamp then AskFor(sender, channel == "GUILD" and Spread() or 0, stamp) end
end)

-- Somebody wants our data. We wait a few seconds to see who else does: one or two get it whispered, more than that and
-- it goes to the guild once.
local askers, lastAnswered, lastWhole = {}, {}, -9999
local going                                                         -- the parts on their way to the whole guild right now
local function Answer()
  if C.Queued("i") or C.Queued("D") then ns.After(10, Answer); return end      -- one thing at a time: more may ask for the same
  local list = askers
  askers = {}
  if going then                                                     -- whoever asked while it was going out has it now
    for name, v in pairs(list) do
      local all = v ~= true
      for id, stamp in pairs(Told().v) do if all and v[id] ~= stamp and v[id] ~= 1 and going[id] ~= stamp then all = false end end
      if all then list[name] = nil end
    end
    going = nil
  end
  if not next(list) then return end
  local parts, me = Split(ns.Profile.Mine()), Told()
  local old, new, union, n, o = {}, {}, {}, 0, 0
  for name, v in pairs(list) do
    if v == true then old[#old + 1] = name; o = o + 1
    else
      local want = {}
      for id, stamp in pairs(me.v) do if v[id] ~= stamp and v[id] ~= 1 and parts[id] then want[id] = parts[id]; union[id] = parts[id] end end
      new[name] = want; n = n + 1
    end
  end
  if n >= 3 then
    going = {}
    for id in pairs(union) do going[id] = me.v[id] end
    C.Send("i", S.Encode({ t = me.t, v = me.v, s = union }), "GUILD")
  else for name, want in pairs(new) do C.Send("i", S.Encode({ t = me.t, v = me.v, s = want }), "WHISPER", name) end end
  -- Versions before 1.30.0 only know the whole record.
  if o >= 3 and GetTime() - lastWhole > 600 then lastWhole = GetTime(); C.Send("D", MyPayload(), "GUILD")
  else for i = 1, math.min(o, 3) do C.Send("D", MyPayload(), "WHISPER", old[i]) end end
  ns.Log("sync", "answered " .. (n + o) .. " who wanted your data")
end
C.On("R", function(sender, payload)
  if not Y.InGuild(sender) then return end
  if lastAnswered[sender] and GetTime() - lastAnswered[sender] < 60 then return end
  lastAnswered[sender] = GetTime()
  if not next(askers) then ns.After(math.min(20, 3 + ns.OnlineCount() * 0.1), Answer) end
  if payload == "" or Told().t == 0 then askers[sender] = true
  else askers[sender] = Y.CleanStamps(S.Decode(payload)) or {} end
end)

---------------------------------------------------------------------------
-- After logging in: share ours, then catch up on everyone else's
---------------------------------------------------------------------------
local function ShareAndCatchUp()
  BroadcastMine(true)
  C.Send("W", "", "GUILD")
  -- For anyone who missed an earlier change, and for versions before 1.30.0, which only understand this.
  ns.After(45 + math.random() * 30, function() if IsInGuild() then SayWhen("GUILD") end end)
end
ns.OnReady(function()
  ns.RequestRoster()
  ns.After(15 + math.random() * 10, function() if IsInGuild() then ShareAndCatchUp() end end)
end)

ns.Command("sync", "share your data and catch up with everyone online", function()
  if not IsInGuild() then ns.Print("you're not in a guild."); return end
  ShareAndCatchUp()
  ns.Print("sharing your data and asking everyone online for theirs. This takes a minute.")
end)

---------------------------------------------------------------------------
-- People who left (1.30.0). Their sheet stays two months in case they come back, then it goes, so the saved file doesn't
-- grow forever. Only the copy of their gear and stats: the permanent record (Records.lua) is never touched, and the
-- website keeps what it has.
---------------------------------------------------------------------------
local GONE_DAYS = 60
function Y.TidyMembers()
  local n = 0
  for _ in pairs(ns.RosterMap()) do n = n + 1 end
  if not IsInGuild() or n < 5 or n < (ns.db.rosterSize or 0) / 2 then return 0 end      -- the game loads the roster in pieces: don't believe a short one
  ns.db.rosterSize = n
  ns.db.goneSince = ns.db.goneSince or {}
  local gone, out, now, map = ns.db.goneSince, 0, time(), ns.RosterMap()
  for name in pairs(gone) do if map[name] or not ns.db.members[name] then gone[name] = nil end end
  for name in pairs(ns.db.members) do
    if not map[name] and not ns.Profile.IsMine(name) and name ~= ns.Me() then
      gone[name] = gone[name] or now
      if now - gone[name] > GONE_DAYS * 86400 then ns.db.members[name], gone[name] = nil, nil; out = out + 1 end
    end
  end
  if out > 0 then ns.Log("sync", "put away the sheets of " .. out .. " who left over " .. GONE_DAYS .. " days ago") end
  return out
end
ns.OnReady(function() ns.After(90, function() ns.Safe("tidy members", Y.TidyMembers) end) end)

---------------------------------------------------------------------------
-- Officer relay
-- Officers' add-ons trade everything each has collected, so a member's data reaches
-- whoever uploads, as long as any officer was online with them once.
-- "Officer" goes by guild rank (ns.IsOfficerRank in Core.lua), so it grows with the guild.
---------------------------------------------------------------------------
local RELAY_EVERY = 900     -- seconds between comparing notes with the same officer
local BATCH = 6             -- records asked for at a time, so normal messages aren't held up
local BUCKETS = 64          -- 1.30.0: the list of names in this many piles, one short sum each, so only the piles that differ get compared by name
local relayOffered = {}     -- officer -> GetTime() we last compared
local relayWant = {}        -- officer -> { names still to ask for }
local relayOut = {}         -- officer -> records we're waiting on from the current batch
Y.relay = { sent = 0, got = 0, offered = 0 }

local function IsOfficerName(name)
  return ns.Announce and ns.Announce.IsOfficerName and ns.Announce.IsOfficerName(name) and true or false
end
-- Strictly by rank: you and the other side must both hold an officer rank on the guild roster.
local function IAmOfficer()
  if ns.Announce and ns.Announce.Roster and ns.Announce.Roster()[ns.Me()] then return IsOfficerName(ns.Me()) end
  return ns.IsOfficer()
end
local function RelayAllowed(sender)
  return IAmOfficer() and IsOfficerName(sender) and Y.InGuild(sender)
end

-- Only data a member's own add-on sent (never gear we guessed by inspecting).
local function Relayable(name, r)
  return type(r) == "table" and r.source ~= "inspect" and (r.t or 0) > 0 and Y.InGuild(name)
end
local function StampOf(name, r) if name == ns.Me() and Told().t > 0 then return Told().t end return r.t end

local function Pile(name) return Hash(name) % BUCKETS + 1 end
-- Everyone we can pass along: name -> how fresh, and one sum per pile.
local function Everyone()
  local list, sums = {}, {}
  for i = 1, BUCKETS do sums[i] = 0 end
  for name, r in pairs(ns.db.members) do
    if Relayable(name, r) then
      local t = StampOf(name, r)
      list[name] = t
      local p = Pile(name)
      sums[p] = (sums[p] + Hash(name .. ":" .. t)) % 1000003
    end
  end
  return list, sums
end
local function Only(list, piles)
  local out, n = {}, 0
  for name, t in pairs(list) do if piles[Pile(name)] then out[name] = t; n = n + 1 end end
  return out, n
end

-- The whole list, for an officer on a version before 1.30.0.
local function OfferList(officer)
  local list = Everyone()
  list[officer] = nil
  relayOffered[officer] = GetTime()
  Y.relay.offered = Y.relay.offered + 1
  C.Send("I", S.Encode(list), "WHISPER", officer)
  local n = 0
  for _ in pairs(list) do n = n + 1 end
  ns.Log("relay", "offered " .. n .. " members' data to " .. officer)
end
local function Compare(officer)
  relayOffered[officer] = GetTime()
  local _, sums = Everyone()
  C.Send("j", S.Encode({ b = table.concat(sums, ",") }), "WHISPER", officer)
  if C.Modern(officer) then return end
  ns.After(180, function() if not C.Modern(officer) and RelayAllowed(officer) then OfferList(officer) end end)      -- no answer: an older version
end

local asking = {}           -- name -> GetTime() we asked some officer for them. Never the same person from two officers at once.
local function AskNext(officer)
  local want = relayWant[officer]
  if not want or #want == 0 then relayWant[officer] = nil; relayOut[officer] = nil; return end
  local batch, later = {}, {}
  while #batch < BATCH and #want > 0 do
    local w = table.remove(want)
    local r = ns.db.members[w.n]
    if r and r.source ~= "inspect" and (r.t or 0) >= w.t then -- came in some other way meanwhile
    elseif asking[w.n] and GetTime() - asking[w.n] < 400 then later[#later + 1] = w
    else batch[#batch + 1] = w.n end
  end
  for _, w in ipairs(later) do table.insert(want, 1, w) end
  if #batch == 0 then
    if #want == 0 then relayWant[officer] = nil else ns.After(120, function() if relayWant[officer] == want and not relayOut[officer] then AskNext(officer) end end) end
    return
  end
  local out, ask = {}, {}
  for _, n in ipairs(batch) do out[n] = true; asking[n] = GetTime(); ask[n] = Have(ns.db.members[n]) end
  relayOut[officer] = out
  if C.Modern(officer) then C.Send("j", S.Encode({ w = ask }), "WHISPER", officer) else C.Send("J", S.Encode(batch), "WHISPER", officer) end
  -- if some never arrive (they left the guild, the other officer logged off), move on
  ns.After(400, function()
    if relayOut[officer] == out then relayOut[officer] = nil; AskNext(officer) end
  end)
end

-- Their list: whoever they have newer goes on the list to ask for.
local function TheirList(sender, list)
  local want = {}
  for name, t in pairs(list) do
    if type(name) == "string" and #name <= 40 and type(t) == "number" and t < time() + 2 * 86400 and name ~= ns.Me() and Y.InGuild(name) then
      local mine = ns.db.members[name]
      local have = (mine and mine.source ~= "inspect") and (mine.t or 0) or 0
      if t > have then want[#want + 1] = { n = name, t = t } end
    end
  end
  table.sort(want, function(a, b) return a.n > b.n end)
  ns.Log("relay", sender .. " has newer data for " .. #want .. " members")
  if #want > 0 and not relayWant[sender] then relayWant[sender] = want; AskNext(sender) end
end

local function Arrived(sender, name, r)
  local out = relayOut[sender]
  if out then out[name] = nil end
  asking[name] = nil
  if r and name ~= ns.Me() and Y.InGuild(name) then
    r.via = sender
    ns.db.members[name] = r
    Y.relay.got = Y.relay.got + 1
    ns.Log("relay", "got " .. name .. "'s data from " .. sender)
    if ns.RefreshWindow then ns.RefreshWindow() end
  end
  if out and next(out) == nil then relayOut[sender] = nil; AskNext(sender) end
end

-- Officers wait their turn: the next one is served once what's going out is nearly gone, so nothing piles up.
local serving, serveTimer = {}, false
local function Serve(sender, w)
  local n = 0
  for name, v in pairs(w) do
    local r = type(name) == "string" and ns.db.members[name]
    if n < BATCH and r and Relayable(name, r) then
      n = n + 1
      local theirs, parts, send = Y.CleanStamps(v) or {}, Split(r), {}
      local stamps = name == ns.Me() and Told().v or r.v and Have(r)
      if stamps and next(stamps) then
        for id, stamp in pairs(stamps) do if theirs[id] ~= stamp then send[id] = parts[id] end end
        C.Send("j", S.Encode({ n = name, m = { t = StampOf(name, r), v = stamps, s = send }, seen = r.seen }), "WHISPER", sender)
      else                                            -- came from an older version, so it's all or nothing
        local copy = {}
        for k, x in pairs(r) do if k ~= "via" and k ~= "source" then copy[k] = x end end
        C.Send("M", S.Encode({ n = name, r = copy }), "WHISPER", sender)
      end
      Y.relay.sent = Y.relay.sent + 1
    end
  end
end
local function ServeSoon()
  if serveTimer then return end
  local sender, w = next(serving)
  if not sender then return end
  if C.Pending() < 40 then
    serving[sender] = nil
    if RelayAllowed(sender) then Serve(sender, w) end
    if not next(serving) then return end
  end
  serveTimer = true
  ns.After(10, function() serveTimer = false; ServeSoon() end)
end

-- j  { b = "sums" }                      what I have, one sum a pile
--    { l = { name = time }, k = { piles }, back = true when it's the answer to the other's list }
--    { w = { name = stamps } }           send me what's different for these
--    { n = name, m = parts, seen = when }   one member, only the parts asked for
C.On("j", function(sender, payload)
  if not RelayAllowed(sender) then return end
  local m = S.Decode(payload)
  if type(m) ~= "table" then return end
  if type(m.b) == "string" then
    if C.TooOften(sender, "j", 4, 600) then return end
    relayOffered[sender] = GetTime()
    local list, sums = Everyone()
    local piles, k, i = {}, {}, 0
    for x in m.b:gmatch("%d+") do i = i + 1; if i <= BUCKETS and tonumber(x) ~= sums[i] then piles[i] = true; k[#k + 1] = i end end
    if i ~= BUCKETS then return end
    local part, n = Only(list, piles)
    ns.Log("relay", "offered " .. n .. " members' data to " .. sender .. " (" .. #k .. " of " .. BUCKETS .. " piles differ)")
    C.Send("j", S.Encode({ l = part, k = k }), "WHISPER", sender)
  elseif type(m.l) == "table" then
    Y.relay.offered = Y.relay.offered + 1
    TheirList(sender, m.l)
    if not m.back and type(m.k) == "table" and #m.k > 0 then
      local piles = {}
      for _, p in ipairs(m.k) do piles[p] = true end
      local part, n = Only((Everyone()), piles)
      for name, t in pairs(part) do if type(m.l[name]) == "number" and m.l[name] >= t then part[name] = nil; n = n - 1 end end      -- only where ours is newer
      if n > 0 then
        ns.Log("relay", "offered " .. n .. " members' data to " .. sender)
        C.Send("j", S.Encode({ l = part, back = true }), "WHISPER", sender)
      end
    end
  elseif type(m.w) == "table" then
    serving[sender] = m.w
    ServeSoon()
  elseif type(m.n) == "string" and #m.n <= 40 and type(m.m) == "table" then
    local name = ns.Clean(m.n)
    if not (relayOut[sender] and relayOut[sender][name]) then return end       -- only what we asked for
    local old = ns.db.members[name]
    local r, missing = Apply(name, m.m)
    if r and (missing or (old and old.source ~= "inspect" and (old.t or 0) >= r.t)) then r = nil end
    if r then r.seen = Num(m.seen, 0, 4102444800) or r.t end
    Arrived(sender, name, r)
  end
end)

C.On("I", function(sender, payload)
  if not RelayAllowed(sender) or C.Modern(sender) then return end
  local list = S.Decode(payload)
  if type(list) ~= "table" then return end
  -- offer ours back if we haven't lately, so both sides end up with everything
  if not relayOffered[sender] or GetTime() - relayOffered[sender] > 60 then OfferList(sender) end
  TheirList(sender, list)
end)

C.On("J", function(sender, payload)
  if not RelayAllowed(sender) then return end
  local names = S.Decode(payload)
  if type(names) ~= "table" then return end
  for i = 1, math.min(#names, BATCH) do
    local name = names[i]
    local r = type(name) == "string" and ns.db.members[name]
    if r and Relayable(name, r) then
      local copy = {}
      for k, v in pairs(r) do if k ~= "via" and k ~= "source" then copy[k] = v end end
      copy.t = StampOf(name, r)
      C.Send("M", S.Encode({ n = name, r = copy }), "WHISPER", sender)
      Y.relay.sent = Y.relay.sent + 1
    end
  end
end)

C.On("M", function(sender, payload)
  if not RelayAllowed(sender) then return end
  local m = S.Decode(payload)
  if type(m) ~= "table" or type(m.n) ~= "string" or #m.n > 40 then return end
  local name = ns.Clean(m.n)
  local r = CleanRecord(name, m.r)
  local old = ns.db.members[name]
  if r and old and old.source ~= "inspect" and (old.t or 0) >= r.t then r = nil end
  if r then r.seen = Num(type(m.r) == "table" and m.r.seen, 0, 4102444800) or r.t end
  Arrived(sender, name, r)
end)

-- Every minute: compare notes with one officer online we haven't compared with lately. One at a time, so ten officers logging in
-- together don't all start at once.
ns.OnReady(function()
  C_Timer.NewTicker(60, ns.Guard("relay", function()
    if not IsInGuild() or not IAmOfficer() or not (ns.Announce and ns.Announce.OfficersOnline) then return end
    for _, officer in ipairs(ns.Announce.OfficersOnline()) do
      if not relayOffered[officer] or GetTime() - relayOffered[officer] > RELAY_EVERY then Compare(officer); return end
    end
  end))
end)
