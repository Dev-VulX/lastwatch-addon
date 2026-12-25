-- Last Watch: talking to other Last Watch add-ons in the guild.
-- Long messages are cut into pieces, sent slowly so the game never throttles us,
-- held during combat, and put back together on the other side.

local _, ns = ...
local IsInGuild = ns.InGuild              -- Last Watch only (Core.lua)
local C = {}
ns.Comm = C

local PREFIX = "LastWatch"
local CHUNK = 220          -- bytes of data per piece (the game allows 255 per message)
local GAP = 0.35           -- seconds between pieces
local MAX_PIECES = 300     -- about 66 KB, far more than any one character needs
local STALE = 120          -- seconds before a half-received message is thrown away

local queue = {}
local handlers = {}
local buffers = {}
local nextId = 0
local pausedUntil = 0

-- People who just logged off. Pieces for them are dropped instead of sent, so the game never
-- answers each one with "<name> is not online." in your chat.
local offline = {}       -- lower-case name -> GetTime() when we learned they'd gone
local lastWhisper = {}   -- lower-case name -> GetTime() we last sent them a piece
local OFFLINE_HOLD = 600 -- forget the mark after 10 minutes even if the roster never says they're back

function C.On(kind, fn) handlers[kind] = fn end

local function Key(name) return name and ns.Short(name):lower() or nil end

-- Drop every piece still waiting for this person (all kinds, or just one kind). Returns how many.
function C.Drop(target, kind)
  local k = Key(target)
  if not k then return 0 end
  local n = 0
  for i = #queue, 1, -1 do
    local it = queue[i]
    if it.channel == "WHISPER" and Key(it.target) == k and (not kind or it.kind == kind) then
      table.remove(queue, i); n = n + 1
    end
  end
  return n
end

-- Pieces still waiting for this person (optionally of one kind).
function C.QueuedFor(target, kind)
  local k, n = Key(target), 0
  for _, it in ipairs(queue) do
    if it.channel == "WHISPER" and Key(it.target) == k and (not kind or it.kind == kind) then n = n + 1 end
  end
  return n
end

function C.IsOffline(target)
  local k = Key(target)
  local at = k and offline[k]
  if not at then return false end
  if GetTime() - at > OFFLINE_HOLD then offline[k] = nil; return false end
  return true
end

local function MarkOffline(name, why)
  local k = Key(name)
  if not k then return 0 end
  local first = not offline[k]
  offline[k] = GetTime()
  local n = C.Drop(name)
  if n > 0 or (first and why ~= "logged off") then ns.Log("comm", ns.Short(name) .. " went offline (" .. why .. "), dropped " .. n .. " pieces still queued for them") end
  return n
end

local function MarkOnline(name)
  local k = Key(name)
  if k and offline[k] then offline[k] = nil; ns.Log("comm", ns.Short(name) .. " is back online, whispers to them allowed again") end
end

local function RawSend(text, channel, target)
  if C_ChatInfo and C_ChatInfo.SendAddonMessage then
    return C_ChatInfo.SendAddonMessage(PREFIX, text, channel, target)
  end
  return SendAddonMessage(PREFIX, text, channel, target)
end

local function Succeeded(result)
  if result == nil or result == true then return true end
  if result == false then return false end
  if type(result) == "number" then return result == 0 end
  return true
end

-- These answer something happening right now (the map, calls for help, the group ping), so they go ahead of the catching up
-- after a login, which can be hundreds of pieces. Each fits in one piece.
local URGENT = { a = true, h = true, l = true, q = true, f = true, w = true, d = true }
C.stats = { sent = 0, held = 0, gaveUp = 0 }

-- kind: one letter. payload: a string (already encoded).
function C.Send(kind, payload, channel, target)
  if not IsInGuild() then return end      -- only Last Watch members' add-ons talk
  if channel == "WHISPER" then
    if not target or C.IsOffline(target) then return end
    local r = ns.Announce and ns.Announce.Roster and ns.Announce.Roster()[ns.Short(target)]
    if r and r.online == false then return end
  end
  payload = payload or ""
  nextId = (nextId % 999) + 1
  local n = math.max(1, math.ceil(#payload / CHUNK))
  if n > MAX_PIECES then ns.Debug("message too big, not sent", kind, #payload); return end
  for i = 1, n do
    local piece = payload:sub((i - 1) * CHUNK + 1, i * CHUNK)
    local it = { text = kind .. "~" .. nextId .. "~" .. i .. "~" .. n .. "~" .. piece,
                 channel = channel, target = target, kind = kind, tries = 0, urgent = URGENT[kind] }
    if it.urgent then
      local at = 1
      while queue[at] and queue[at].urgent do at = at + 1 end
      table.insert(queue, at, it)
    else queue[#queue + 1] = it end
  end
end

function C.Pending() return #queue end
-- Is one of these still waiting to go out?
function C.Queued(kind) for _, it in ipairs(queue) do if it.kind == kind then return true end end return false end

local function Pump()
  if #queue == 0 then return end
  if not IsInGuild() then wipe(queue); return end   -- left Last Watch with pieces still waiting
  if GetTime() < pausedUntil then return end
  if InCombatLockdown and InCombatLockdown() then return end
  local item = table.remove(queue, 1)
  if item.channel == "WHISPER" then
    if C.IsOffline(item.target) then C.Drop(item.target); return end
    local r = ns.Announce and ns.Announce.Roster and ns.Announce.Roster()[ns.Short(item.target)]
    if r and r.online == false then MarkOffline(item.target, "guild roster"); return end
    lastWhisper[Key(item.target)] = { t = GetTime(), name = item.target }
  end
  local ok, result = pcall(RawSend, item.text, item.channel, item.target)
  if ok and Succeeded(result) then C.stats.sent = C.stats.sent + 1; return end
  C.stats.held, C.stats.last = C.stats.held + 1, tostring(result)
  item.tries = item.tries + 1
  if item.tries < 6 then
    local at = 1                                       -- back in line, behind anything urgent that came in meanwhile
    if not item.urgent then while queue[at] and queue[at].urgent do at = at + 1 end end
    table.insert(queue, at, item)
    pausedUntil = GetTime() + 2 * item.tries
  else
    C.stats.gaveUp = C.stats.gaveUp + 1
    ns.Log("comm", "gave up sending to " .. tostring(item.target or item.channel) .. " after 6 tries (" .. tostring(result) .. ")")
  end
end

-- 1.22.0: only listen to guildies. The guild channel only carries our own guild, but anyone in the game can
-- whisper an add-on message, so those need the sender on the Last Watch roster. People in your own group
-- are allowed for the two things groups use: raid prep (e) and bids (B).
local GROUP_KINDS = { e = true, B = true }
local MAX_HALF = 20        -- half-received messages kept per person
local function OnRoster(name)
  for i = 1, (GetNumGuildMembers() or 0) do
    if ns.Short((GetGuildRosterInfo(i))) == name then return true end
  end
  return false
end
local function InMyGroup(name)
  local first = name:match("^(%S+)")
  for _, kind in ipairs({ "raid", "party" }) do
    for i = 1, (kind == "raid" and 40 or 4) do
      local n = UnitExists(kind .. i) and ns.Short((UnitName(kind .. i)))
      if n and (n == name or n == first) then return true end
    end
  end
  return false
end
C.InMyGroup = InMyGroup
local ignored = 0
function C.Ignored() return ignored end
local toldIgnored = {}
local function Trusted(sender, channel, kind)
  if channel == "GUILD" or channel == "OFFICER" then return true end
  if OnRoster(sender) or (GROUP_KINDS[kind] and InMyGroup(sender)) then return true end
  ignored = ignored + 1
  if not toldIgnored[sender] and ignored <= 50 then
    toldIgnored[sender] = true
    ns.Log("comm", "ignored add-on messages from " .. sender .. " (" .. tostring(channel) .. "): not in Last Watch")
  end
  return false
end

-- 1.29.0: a cap per person on the quick messages (map, help, group pings), well above what the add-on itself ever sends,
-- so nobody's changed copy can flood everyone else. Counted over 30 seconds.
local LIMIT, WINDOW = { a = 2, h = 2, q = 6, l = 14, f = 8, w = 4, d = 4, x = 100, t = 6 }, 30
local MOST = 200                           -- 1.30.0: everything else. The add-on itself can't send more than 86 pieces in that time.
local heard = {}                           -- sender -> { kind -> { since, count } }
local function TooMany(sender, kind)
  local max = LIMIT[kind] or MOST
  heard[sender] = heard[sender] or {}
  local h = heard[sender][kind]
  if not h or GetTime() - h.since > WINDOW then heard[sender][kind] = { since = GetTime(), count = 1 }; return false end
  h.count = h.count + 1
  if h.count <= max then return false end
  if h.count == max + 1 then ns.Log("comm", "too many " .. kind .. " messages from " .. sender .. ", ignoring them for a bit") end
  return true
end

-- 1.30.0: answering a small question can take a lot of sending ("what did I miss?"), so each person gets it answered a few times
-- and then has to wait a bit. True when this one is too often.
local asks = {}
function C.TooOften(sender, what, max, secs)
  local k, now = what .. ":" .. sender, GetTime()
  local l = asks[k] or {}
  asks[k] = l
  while l[1] and now - l[1] > secs do table.remove(l, 1) end
  if #l >= max then return true end
  l[#l + 1] = now
  return false
end

local function Receive(prefix, text, channel, sender)
  if prefix ~= PREFIX or not IsInGuild() then return end
  sender = ns.Short(sender)
  if not sender or sender == ns.Me() then return end
  local kind, id, i, n, piece = text:match("^(%a)~(%d+)~(%d+)~(%d+)~(.*)$")
  if not kind then return end
  i, n = tonumber(i), tonumber(n)
  if n < 1 or n > MAX_PIECES or i < 1 or i > n then return end
  local fn = handlers[kind]
  if not fn or not Trusted(sender, channel, kind) or TooMany(sender, kind) then return end

  if n == 1 then
    fn(sender, piece, channel)
    return
  end
  local key = sender .. ":" .. kind .. ":" .. id
  local b = buffers[key]
  if not b or b.n ~= n then
    local half = 0
    for k in pairs(buffers) do if k:sub(1, #sender + 1) == sender .. ":" then half = half + 1 end end
    if half >= MAX_HALF then return end
    b = { n = n, parts = {}, got = 0 }
    buffers[key] = b
  end
  b.time = GetTime()
  if not b.parts[i] then b.parts[i] = piece; b.got = b.got + 1 end
  if b.got == n then
    buffers[key] = nil
    fn(sender, table.concat(b.parts), channel)
  end
end

local function Sweep()
  local now = GetTime()
  for key, b in pairs(buffers) do
    if now - (b.time or 0) > STALE then buffers[key] = nil end
  end
end

---------------------------------------------------------------------------
-- The game's "not online" answers
---------------------------------------------------------------------------
-- Turn a game message like "%s has gone offline." into a Lua pattern that captures the name.
local function ToPattern(fmt)
  if type(fmt) ~= "string" or not fmt:find("%%s") then return nil end
  fmt = fmt:gsub("|Hplayer:%%s|h%[%%s%]|h", "%%s")          -- "|Hplayer:%s|h[%s]|h has gone offline."
  local p = fmt:gsub("([%^%$%(%)%.%[%]%*%+%-%?])", "%%%1"):gsub("%%%%s", "(.-)")
  return "^" .. p .. "$"
end

local NOT_ONLINE = {}     -- the answer to a whisper that couldn't be delivered
local WENT_OFFLINE = {}   -- "X has gone offline." when a guildie logs off
local CAME_ONLINE = {}    -- "X has come online."
local function AddPat(list, p) if p then list[#list + 1] = p end end
AddPat(NOT_ONLINE, ToPattern(_G.ERR_CHAT_PLAYER_NOT_FOUND_S))
AddPat(NOT_ONLINE, "^(.-) is not online%.?$")
AddPat(NOT_ONLINE, "^No player named '?(.-)'? is currently playing%.?$")
AddPat(WENT_OFFLINE, ToPattern(_G.ERR_FRIEND_OFFLINE_S))
AddPat(WENT_OFFLINE, "^(.-) has gone offline%.?$")
AddPat(CAME_ONLINE, ToPattern(_G.ERR_FRIEND_ONLINE_SS))
AddPat(CAME_ONLINE, "^|Hplayer:[^|]+|h%[(.-)%]|h has come online%.?$")
AddPat(CAME_ONLINE, "^(.-) has come online%.?$")

local function Match(list, msg)
  for _, p in ipairs(list) do
    local name = msg:match(p)
    if name and name ~= "" then return (name:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("^%[", ""):gsub("%]$", "")) end
  end
end

-- If we whispered this person in the last 30 seconds, the "not online" answer is ours:
-- return the name we sent to. The game may give only the first name ("Pip") for
-- "Pip Longname", or the reverse, so first names count as a match too.
local function OurWhisper(name)
  local k = Key(name)
  if not k then return nil end
  local w = lastWhisper[k]
  if w and GetTime() - w.t < 30 then return w.name end
  local first = k:match("^(%S+)")
  for who, x in pairs(lastWhisper) do
    if GetTime() - x.t < 30 and who:match("^(%S+)") == first then return x.name end
  end
  return nil
end

local hidden = 0
local function Filter(_, _, msg, ...)
  if type(msg) ~= "string" or (issecretvalue and issecretvalue(msg)) then return false end
  local ok, hide = pcall(function()
    local name = Match(NOT_ONLINE, msg)
    local ours = name and OurWhisper(name)
    if ours then
      MarkOffline(ours, "the game said not online")
      hidden = hidden + 1
      return true
    end
    return false
  end)
  return ok and hide or false
end
function C.Hidden() return hidden end

-- Not a filter: just watch for guildies logging off and on, and never hide those lines.
ns.On("CHAT_MSG_SYSTEM", function(msg)
  if type(msg) ~= "string" or (issecretvalue and issecretvalue(msg)) then return end -- 1.17.6: secret lines in 1.60.1
  local gone = Match(WENT_OFFLINE, msg)
  if gone then
    MarkOffline(gone, "logged off")
    return
  end
  local back = Match(CAME_ONLINE, msg)
  if back then MarkOnline(back) end
end)

-- When the roster says someone is online again, let whispers to them through.
ns.On("GUILD_ROSTER_UPDATE", function()
  if not next(offline) or not ns.Announce or not ns.Announce.Roster then return end
  local roster = ns.Announce.Roster()
  for k, at in pairs(offline) do
    for name, r in pairs(roster) do
      if name:lower() == k and r.online and GetTime() - at > 20 then MarkOnline(name) end
    end
  end
end)

ns.ChatFilter("CHAT_MSG_SYSTEM", Filter)

ns.OnReady(function()
  if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then C_ChatInfo.RegisterAddonMessagePrefix(PREFIX)
  elseif RegisterAddonMessagePrefix then RegisterAddonMessagePrefix(PREFIX) end
  C_Timer.NewTicker(GAP, ns.Guard("send queue", Pump))
  C_Timer.NewTicker(30, ns.Guard("sweep", Sweep))
end)

ns.On("CHAT_MSG_ADDON", Receive)
