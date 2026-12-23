-- Last Watch: the officers' blacklist. (1.24.0)
-- People who shouldn't be in the guild, with the reason and who added them. Any officer (Corporal and up, by guild
-- rank) can add someone or take them off, and every officer's add-on keeps the same list.
--   * It goes officer to officer by add-on whisper only. Members' add-ons never get it, and it's never part of the
--     website copy (Export.lua doesn't touch it).
--   * If someone on the list joins the guild, or you invite them, officers are told. Nobody is removed automatically.
--   * No names are ever written in the add-on itself: anyone can download it. The list lives in officers' saved files.
--
-- Message:
--   k  { all = true when it's the whole list, hi = true when asking for theirs back, l = { entries } } (whisper)

local _, ns = ...
local IsInGuild = ns.InGuild              -- Last Watch only (Core.lua)
local C, S = ns.Comm, ns.Serialize
local B = {}
ns.Blacklist = B

local MAX, BATCH = 500, 60                -- entries kept, entries in one message

-- key -> { name, why, by, at = when added, t = last change, last = who changed it, gone }
-- Entries taken off stay as a marker (gone), so an officer who was away can't bring them back by accident.
local function DB()
  ns.db.blacklist = ns.db.blacklist or {}
  return ns.db.blacklist
end
B.DB = DB

-- A reason is required, always. "x" or "..." doesn't count as one.
local function Reason(v)
  v = ns.Clean(type(v) == "string" and v or ""):gsub("%c", " "):gsub("%s+", " "):gsub("^ ", ""):gsub(" $", ""):sub(1, 160)
  local _, letters = v:gsub("[%w\128-\255]", "")
  return letters >= 3 and v or nil
end

local function Tidy(v, max)
  if type(v) ~= "string" then return nil end
  v = ns.Clean(v):gsub("%c", " "):gsub("%s+", " "):gsub("^ ", ""):gsub(" $", "")
  if v == "" then return nil end
  return v:sub(1, max)
end
-- Extra spaces and capitals don't matter: "  pip   LONGNAME" and "Pip Longname" are the same person.
local function Key(name)
  name = Tidy(name, 40)
  name = name and Tidy(ns.Short(name), 40)
  return name and name:lower(), name
end

---------------------------------------------------------------------------
-- Looking people up
---------------------------------------------------------------------------
function B.List(find)
  local out = {}
  find = find and find:lower() or ""
  for _, e in pairs(DB()) do
    if not e.gone and (find == "" or e.name:lower():find(find, 1, true) or (e.why or ""):lower():find(find, 1, true)) then out[#out + 1] = e end
  end
  table.sort(out, function(a, b) return a.name:lower() < b.name:lower() end)
  return out
end

-- The entry for this person, and whether it's certain. An entry with only a first name matches anyone with
-- that first name, but only as a "could be": first names aren't unique in WoW Forever.
function B.Find(name)
  local k = Key(name)
  if not k then return nil end
  local e = DB()[k]
  if e and not e.gone then return e, true end
  local first = k:match("^(%S+) ")
  e = first and DB()[first]
  if e and not e.gone then return e, false end
end

function B.Describe(e)
  return tostring(e.why) .. " (added by " .. tostring(e.by) .. ", " .. date("%b %d, %Y", e.at) .. ")"
end

---------------------------------------------------------------------------
-- Sharing, officer to officer
---------------------------------------------------------------------------
local function Send(list, who, all, hi)
  local i = 1
  repeat
    local part = {}
    while i <= #list and #part < BATCH do part[#part + 1] = list[i]; i = i + 1 end
    C.Send("k", S.Encode({ all = all or nil, hi = (hi and i > #list) or nil, l = part }), "WHISPER", who)
  until i > #list
end
local function Everything()
  local l = {}
  for _, e in pairs(DB()) do l[#l + 1] = e end
  table.sort(l, function(a, b) return a.name < b.name end)
  return l
end
local function Officers() return ns.Announce and ns.Announce.OfficersOnline and ns.Announce.OfficersOnline() or {} end

local function Newer(a, b)
  if not b then return true end
  if a.t ~= b.t then return a.t > b.t end
  return tostring(a.last) > tostring(b.last)
end

---------------------------------------------------------------------------
-- Changing it
---------------------------------------------------------------------------
local Look   -- checks the roster (below)

local function Put(k, e)
  DB()[k] = e
  local who = Officers()
  for _, o in ipairs(who) do Send({ e }, o) end
  if #who > 0 then ns.Log("blacklist", "told " .. table.concat(who, ", ")) end
  if ns.RefreshWindow then ns.RefreshWindow() end
end

-- Adds someone, or changes the reason if they're already on it. There has to be a reason.
-- Returns true, or nil and what went wrong ("why" as a third value when it's the reason that's missing).
function B.Add(name, why)
  if not ns.IsOfficer() then return nil, "The blacklist is for officers." end
  local k, shown = Key(name)
  if not k then return nil, "Type their name first." end
  if #k < 2 or tostring(name):find("[%d%-]") then return nil, "Character names don't have numbers or dashes. Check the spelling in game." end
  if ns.IsOfficerName(shown) or k == ns.Me():lower() then return nil, shown .. " is a Last Watch officer." end
  for _, m in ipairs(ns.Officer.Roster()) do
    if m.name:lower() == k then
      if ns.IsOfficerRank(m.rank, m.rankIndex) then return nil, m.name .. " is a Last Watch officer." end
      shown = m.name   -- spelled the way the game does
    end
  end
  why = Reason(why)
  if not why then return nil, "Say why. Nobody goes on the blacklist without a reason.", "why" end
  local old = DB()[k]
  local live = old and not old.gone and old or nil
  if not live then
    local n = 0
    for _, e in pairs(DB()) do if not e.gone then n = n + 1 end end
    if n >= MAX then return nil, "The list is full (" .. MAX .. ")." end
  end
  -- As typed; a name typed all in small letters gets its capitals.
  if shown == shown:lower() then shown = shown:gsub("^%l", string.upper):gsub(" %l", string.upper) end
  Put(k, { name = shown, why = why, by = live and live.by or ns.Me(), at = live and live.at or time(),
    t = math.max(time(), old and old.t + 1 or 0), last = ns.Me() })
  ns.Log("blacklist", (live and "changed " or "added ") .. shown)
  Look()
  return true, live and "changed" or "added"
end

function B.Remove(name)
  if not ns.IsOfficer() then return nil, "The blacklist is for officers." end
  local k = Key(name)
  local e = k and DB()[k]
  if not e or e.gone then return nil, "They aren't on the list." end
  Put(k, { name = e.name, by = e.by, at = e.at, t = math.max(time(), e.t + 1), last = ns.Me(), gone = true })
  ns.Log("blacklist", "took off " .. e.name)
  return true
end

---------------------------------------------------------------------------
-- Receiving
---------------------------------------------------------------------------
local function Num(v) return type(v) == "number" and v >= 0 and v <= time() + 86400 and math.floor(v) or nil end
local function Take(r)
  if type(r) ~= "table" then return false end
  local k, name = Key(r.name)
  local at, t, by, last = Num(r.at), Num(r.t), Tidy(r.by, 40), Tidy(r.last, 40)
  if not (k and at and t and by and last) then return false end
  local why = r.gone ~= true and Reason(r.why) or nil
  if not why and r.gone ~= true then return false end   -- no reason, not on the list
  local e = { name = name, why = why, by = by, at = at, t = t, last = last, gone = r.gone == true or nil }
  local old = DB()[k]
  if not Newer(e, old) then return false end
  if not old then
    local n = 0
    for _ in pairs(DB()) do n = n + 1 end
    if n >= MAX * 2 then return false end
  end
  DB()[k] = e
  return true
end

local greeted = {}   -- officers we've swapped lists with since they came online
C.On("k", function(sender, payload)
  if not ns.IsOfficer() or not ns.IsOfficerName(sender) then return end
  local m = S.Decode(payload)
  if type(m) ~= "table" or type(m.l) ~= "table" then return end
  local n = 0
  for i = 1, math.min(#m.l, BATCH) do if Take(m.l[i]) then n = n + 1 end end
  if m.hi == true then greeted[sender] = true; Send(Everything(), sender, true) end
  if n > 0 or m.all then ns.Log("blacklist", "got the list from " .. sender .. " (" .. n .. " new)") end
  if n > 0 then
    Look()
    if ns.RefreshWindow then ns.RefreshWindow() end
  end
end)

-- Swap lists once with each officer who comes online.
local function Greet()
  if not ns.IsOfficer() then return end
  local now = {}
  for _, o in ipairs(Officers()) do
    now[o] = true
    if not greeted[o] then greeted[o] = true; Send(Everything(), o, true, true) end
  end
  for o in pairs(greeted) do if not now[o] then greeted[o] = nil end end
end

---------------------------------------------------------------------------
-- Telling officers
---------------------------------------------------------------------------
-- Everyone on the roster who's on the list: { m = roster row, e = entry, sure = true|false }
function B.InGuild()
  local out = {}
  if not next(DB()) then return out end
  for _, m in ipairs(ns.Officer.Roster()) do
    local e, sure = B.Find(m.name)
    if e then out[#out + 1] = { m = m, e = e, sure = sure } end
  end
  return out
end

-- One box per person per stay in the guild: it won't come back every login for the same person.
Look = function()
  if not IsInGuild() or not ns.IsOfficer() or ns.GuildCount() == 0 then return end
  ns.db.blacklistTold = ns.db.blacklistTold or {}
  local told, here, new = ns.db.blacklistTold, {}, {}
  for _, x in ipairs(B.InGuild()) do
    here[x.m.name] = true
    if not told[x.m.name] then told[x.m.name] = time(); new[#new + 1] = x end
  end
  for name in pairs(told) do if not here[name] then told[name] = nil end end
  if #new == 0 then return end
  for _, x in ipairs(new) do ns.Log("blacklist", "in the guild: " .. x.m.name .. (x.sure and "" or " (first name only)")) end
  if ns.ShowBlacklistAlert then ns.ShowBlacklistAlert(new) end
end
B.Look = function() Look() end

-- "You have invited X to join your guild." is the game's own message, not anyone's chat.
local invited
local function InvitePattern()
  if invited == nil then
    local f = _G.ERR_GUILD_INVITE_S
    invited = type(f) == "string" and f:find("%%s") and
      ("^" .. f:gsub("([%^%$%(%)%.%[%]%*%+%-%?])", "%%%1"):gsub("%%s", "(.-)") .. "$") or "^You have invited (.-) to join your guild%.?$"
  end
  return invited
end
ns.On("CHAT_MSG_SYSTEM", function(msg)
  if type(msg) ~= "string" or (issecretvalue and issecretvalue(msg)) or not ns.IsOfficer() then return end
  local who = msg:match(InvitePattern())
  local e, sure = B.Find(who)
  if not e then return end
  ns.Print("|cffff6060Careful:|r you just invited " .. who .. ", " .. (sure and "who's on the officers' blacklist: " or
    ("and someone called " .. e.name .. " is on the officers' blacklist: ")) .. B.Describe(e))
  ns.Log("blacklist", "invited " .. who .. ", who's on the list")
end)

ns.On("GUILD_ROSTER_UPDATE", function() ns.Debounce("blacklist roster", 3, function() Look() end) end)
ns.OnReady(function() C_Timer.NewTicker(30, ns.Guard("blacklist greet", Greet)) end)
B._Greet = Greet
