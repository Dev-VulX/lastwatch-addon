-- Last Watch: sharing character data between guild members' add-ons.
--   D  a character's data (sent to the guild when it changes, or to one person who asked)
--   W  "who's got what?"  -- sent once after logging in
--   H  "my data is from <time>"  -- the answer to W
--   R  "please send me your data"
-- Members only ever send their own character. Nothing from chat or whispers is read.

local _, ns = ...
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
    level = Num(r.level, 1, 100), addon = Str(r.addon, 20), main = Str(r.main, 40),
    t = Num(r.t, 0, 4102444800) or 0,
    gear = {}, profs = {},
  }
  if not out.level or not out.class then return nil end
  if type(r.gear) == "table" then
    for slot, item in pairs(r.gear) do
      if Num(slot, 1, 19) and type(item) == "string" and item:match("^%d+:?%d*$") then out.gear[slot] = item end
    end
  end
  if type(r.ready) == "table" then out.ready = { ony = r.ready.ony == true, fr = Num(r.ready.fr, 0, 1000) } end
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
      if type(k) == "string" and #k <= 20 then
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
  if old and old.source ~= "inspect" and (old.t or 0) > r.t then return end
  r.seen = time()
  ns.db.members[sender] = r
  if ns.Announce then ns.Safe("epic check", ns.Announce.CheckEpics, sender, r) end
  ns.Log("sync", "got character data from " .. sender .. " (" .. channel .. ", " .. #payload .. " bytes)")
  if ns.RefreshWindow then ns.RefreshWindow() end
end)

C.On("W", function(sender)
  if not Y.InGuild(sender) then return end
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
