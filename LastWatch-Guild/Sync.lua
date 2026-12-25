-- Last Watch: sharing character data between guild members' add-ons.
--   D  a character's data (sent to the guild when it changes, or to one person who asked)
--   W  "who's got what?"  -- sent once after logging in
--   H  "my data is from <time>"  -- the answer to W
--   R  "please send me your data"
--   I  officer relay: "here's whose data I have, and how fresh"   (officer to officer)
--   J  officer relay: "send me these people"                       (officer to officer)
--   M  officer relay: one member's data, passed along              (officer to officer)
-- Members only ever send their own character. Only officers pass along other people's data,
-- and only to other officers, so whoever uploads to the website has the whole guild.
-- Nothing here reads chat or whispers.

local _, ns = ...
local IsInGuild = ns.InGuild              -- Last Watch only (Core.lua)
local GetNumGuildMembers = ns.GuildCount   -- Last Watch only (Core.lua)
local Y = {}
ns.Sync = Y

local S, C = ns.Serialize, ns.Comm
local MIN_BROADCAST_GAP = 120   -- seconds between guild-wide sends of your own data
local lastBroadcast = 0
local lastAnswered = {}         -- who we've sent our data to, and when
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
              if #list > 0 then q.mats[rname] = { y = Num(m.y, 1, 100) or 1, r = list }; mc = mc + 1 end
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
-- Sending
---------------------------------------------------------------------------
local function MyPayload()
  local r = ns.Profile.Mine()
  local copy = {}
  for k, v in pairs(r) do if k ~= "seen" and k ~= "via" then copy[k] = v end end
  return S.Encode(copy)
end

local function BroadcastMine()
  if not IsInGuild() then return end
  lastBroadcast = GetTime()
  C.Send("D", MyPayload(), "GUILD")
  ns.Log("sync", "sent your character data to the guild")
end

Y.BroadcastNow = BroadcastMine   -- for the add-on checkup

function Y.MineChanged()
  ns.Debounce("broadcast", 20, function()
    local wait = MIN_BROADCAST_GAP - (GetTime() - lastBroadcast)
    if wait > 0 then ns.Debounce("broadcast", wait, BroadcastMine) else BroadcastMine() end
  end)
end

---------------------------------------------------------------------------
-- Receiving
---------------------------------------------------------------------------
C.On("D", function(sender, payload, channel)
  if channel ~= "GUILD" and not Y.InGuild(sender) then return end
  local r = CleanRecord(sender, S.Decode(payload))
  if not r then return end
  local old = ns.db.members[sender]
  -- Their own add-on always beats gear we saw by inspecting them.
  if old and old.source ~= "inspect" and (old.t or 0) > r.t and old.t < time() + 2 * 86400 then return end
  r.seen = time()
  ns.db.members[sender] = r
  if ns.Update then ns.Update.Saw(sender, r.addon) end
  if ns.Watch then ns.Safe("watch", ns.Watch.Saw, sender, r) end
  if ns.Announce then ns.Safe("epic check", ns.Announce.CheckEpics, sender, r) end
  ns.Log("sync", "got character data from " .. sender .. " (" .. channel .. ", " .. #payload .. " bytes)")
  if ns.RefreshWindow then ns.RefreshWindow() end
end)

C.On("W", function(sender)
  if not Y.InGuild(sender) or C.TooOften(sender, "W", 3, 300) then return end
  local stamp = ns.Profile.Mine().t or 0
  ns.After(1 + math.random() * 7, function() C.Send("H", tostring(stamp), "WHISPER", sender) end)
end)

C.On("H", function(sender, payload)
  if not Y.InGuild(sender) then return end
  local stamp = tonumber(payload) or 0
  local old = ns.db.members[sender]
  if old then old.seen = time() end
  local have = (old and old.source ~= "inspect") and (old.t or 0) or 0
  if stamp > 0 and have < stamp then
    if lastAsked[sender] and GetTime() - lastAsked[sender] < 60 then return end
    lastAsked[sender] = GetTime()
    C.Send("R", "", "WHISPER", sender)
  end
end)

C.On("R", function(sender)
  if not Y.InGuild(sender) then return end
  if lastAnswered[sender] and GetTime() - lastAnswered[sender] < 60 then return end
  lastAnswered[sender] = GetTime()
  C.Send("D", MyPayload(), "WHISPER", sender)
end)

---------------------------------------------------------------------------
-- After logging in: share ours, then catch up on everyone else's
---------------------------------------------------------------------------
ns.OnReady(function()
  ns.RequestRoster()
  ns.After(15 + math.random() * 10, function()
    if not IsInGuild() then return end
    BroadcastMine()
    C.Send("W", "", "GUILD")
  end)
end)

ns.Command("sync", "share your data and catch up with everyone online", function()
  if not IsInGuild() then ns.Print("you're not in a guild."); return end
  lastBroadcast = 0
  BroadcastMine()
  C.Send("W", "", "GUILD")
  ns.Print("sharing your data and asking everyone online for theirs. This takes a minute.")
end)

---------------------------------------------------------------------------
-- Officer relay
-- Officers' add-ons trade everything each has collected, so a member's data reaches
-- whoever uploads, as long as any officer was online with them once.
-- "Officer" goes by guild rank (ns.IsOfficerRank in Core.lua), so it grows with the guild.
---------------------------------------------------------------------------
local RELAY_EVERY = 900     -- seconds between offering our list to the same officer
local BATCH = 6             -- records asked for at a time, so normal messages aren't held up
local relayOffered = {}     -- officer -> GetTime() we last offered our list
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

local function OfferList(officer)
  local list = {}
  for name, r in pairs(ns.db.members) do
    if name ~= officer and Relayable(name, r) then list[name] = r.t end
  end
  relayOffered[officer] = GetTime()
  Y.relay.offered = Y.relay.offered + 1
  C.Send("I", S.Encode(list), "WHISPER", officer)
  local n = 0
  for _ in pairs(list) do n = n + 1 end
  ns.Log("relay", "offered " .. n .. " members' data to " .. officer)
end

local function AskNext(officer)
  local want = relayWant[officer]
  if not want or #want == 0 then relayWant[officer] = nil; relayOut[officer] = nil; return end
  local batch = {}
  while #batch < BATCH and #want > 0 do batch[#batch + 1] = table.remove(want, 1) end
  local out = {}
  for _, n in ipairs(batch) do out[n] = true end
  relayOut[officer] = out
  C.Send("J", S.Encode(batch), "WHISPER", officer)
  -- if some never arrive (they left the guild, the other officer logged off), move on
  ns.After(90, function()
    if relayOut[officer] == out then relayOut[officer] = nil; AskNext(officer) end
  end)
end

C.On("I", function(sender, payload)
  if not RelayAllowed(sender) then return end
  local list = S.Decode(payload)
  if type(list) ~= "table" then return end
  local want = {}
  for name, t in pairs(list) do
    if type(name) == "string" and #name <= 40 and type(t) == "number" and name ~= ns.Me() and Y.InGuild(name) then
      local mine = ns.db.members[name]
      local have = (mine and mine.source ~= "inspect") and (mine.t or 0) or 0
      if t > have then want[#want + 1] = name end
    end
  end
  table.sort(want)
  ns.Log("relay", sender .. " has newer data for " .. #want .. " members")
  -- offer ours back if we haven't lately, so both sides end up with everything
  if not relayOffered[sender] or GetTime() - relayOffered[sender] > 60 then OfferList(sender) end
  if #want > 0 and not relayWant[sender] then relayWant[sender] = want; AskNext(sender) end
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
  local out = relayOut[sender]
  if out then out[name] = nil end
  if name ~= ns.Me() and Y.InGuild(name) then
    local r = CleanRecord(name, m.r)
    if r then
      local old = ns.db.members[name]
      if not (old and old.source ~= "inspect" and (old.t or 0) >= r.t) then
        r.seen = Num(type(m.r) == "table" and m.r.seen, 0, 4102444800) or r.t
        r.via = sender
        ns.db.members[name] = r
        Y.relay.got = Y.relay.got + 1
        ns.Log("relay", "got " .. name .. "'s data from " .. sender)
        if ns.RefreshWindow then ns.RefreshWindow() end
      end
    end
  end
  if out and next(out) == nil then relayOut[sender] = nil; AskNext(sender) end
end)

-- Every minute: offer our list to any officer online with the add-on we haven't offered it to lately.
ns.OnReady(function()
  C_Timer.NewTicker(60, ns.Guard("relay", function()
    if not IsInGuild() or not IAmOfficer() or not (ns.Announce and ns.Announce.OfficersOnline) then return end
    for _, officer in ipairs(ns.Announce.OfficersOnline()) do
      if not relayOffered[officer] or GetTime() - relayOffered[officer] > RELAY_EVERY then OfferList(officer) end
    end
  end))
end)
