-- Last Watch: talking to other Last Watch add-ons in the guild.
-- Long messages are cut into pieces, sent slowly so the game never throttles us,
-- held during combat, and put back together on the other side.

local _, ns = ...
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

function C.On(kind, fn) handlers[kind] = fn end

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

-- kind: one letter. payload: a string (already encoded).
function C.Send(kind, payload, channel, target)
  if channel == "GUILD" and not IsInGuild() then return end
  payload = payload or ""
  nextId = (nextId % 999) + 1
  local n = math.max(1, math.ceil(#payload / CHUNK))
  if n > MAX_PIECES then ns.Debug("message too big, not sent", kind, #payload); return end
  for i = 1, n do
    local piece = payload:sub((i - 1) * CHUNK + 1, i * CHUNK)
    queue[#queue + 1] = { text = kind .. "~" .. nextId .. "~" .. i .. "~" .. n .. "~" .. piece,
                          channel = channel, target = target, tries = 0 }
  end
end

function C.Pending() return #queue end

local function Pump()
  if #queue == 0 then return end
  if GetTime() < pausedUntil then return end
  if InCombatLockdown and InCombatLockdown() then return end
  local item = table.remove(queue, 1)
  local ok, result = pcall(RawSend, item.text, item.channel, item.target)
  if ok and Succeeded(result) then return end
  item.tries = item.tries + 1
  if item.tries < 6 then
    table.insert(queue, 1, item)
    pausedUntil = GetTime() + 2 * item.tries
  else
    ns.Log("comm", "gave up sending to " .. tostring(item.target or item.channel) .. " after 6 tries (" .. tostring(result) .. ")")
  end
end

local function Receive(prefix, text, channel, sender)
  if prefix ~= PREFIX then return end
  sender = ns.Short(sender)
  if not sender or sender == ns.Me() then return end
  local kind, id, i, n, piece = text:match("^(%a)~(%d+)~(%d+)~(%d+)~(.*)$")
  if not kind then return end
  i, n = tonumber(i), tonumber(n)
  if n < 1 or n > MAX_PIECES or i < 1 or i > n then return end
  local fn = handlers[kind]
  if not fn then return end

  if n == 1 then
    fn(sender, piece, channel)
    return
  end
  local key = sender .. ":" .. kind .. ":" .. id
  local b = buffers[key]
  if not b or b.n ~= n then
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

ns.OnReady(function()
  if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then C_ChatInfo.RegisterAddonMessagePrefix(PREFIX)
  elseif RegisterAddonMessagePrefix then RegisterAddonMessagePrefix(PREFIX) end
  C_Timer.NewTicker(GAP, ns.Guard("send queue", Pump))
  C_Timer.NewTicker(30, ns.Guard("sweep", Sweep))
end)

ns.On("CHAT_MSG_ADDON", Receive)
