-- Last Watch: tells you in chat when there's a newer version of the add-on.
-- Add-ons can't go online, so guildies' add-ons compare versions with each other:
--   A  "I have version <x>"  -- sent to the guild after logging in. If yours is older than
--      somebody's, one of them answers with theirs, and yours prints one line in your own chat.
-- Only you see the line. Once per login, and again only if an even newer version turns up.
--
-- Versions before 1.21.0 can't do that, so one officer's add-on whispers those people instead:
--   F  "I whispered <name> about the update"  -- so no other officer's add-on whispers them too
-- Only the officer who's posting for the guild (highest guild rank online) does it, only to people whose
-- own add-on said this session that it's that old, and at most once every 3 days per person.

local _, ns = ...
local IsInGuild = ns.InGuild              -- Last Watch only (Core.lua)
local U = {}
ns.Update = U

local C = ns.Comm
local told                 -- the newest version we've already told you about since logging in
local replyWaiting = false
local lastHeard = 0        -- GetTime() when someone with our version or newer last told the guild

-- Only plain versions like "1.21.0" count.
local function Valid(v)
  return type(v) == "string" and #v <= 12 and v:match("^%d%d?%d?%.%d%d?%d?%.%d%d?%d?$") ~= nil
end

local function Older(a, b) return ns.Officer.Older(a, b) end

function U.Heard(v, who)
  if not Valid(v) or not Valid(ns.VERSION) or not Older(ns.VERSION, v) then return false end
  if told and not Older(told, v) then return false end
  told = v
  ns.Print("|cff66ff66a new version of the add-on is out: " .. v .. "|r (you have " .. ns.VERSION .. "). Update it in WowUp, or download it at |cfffffffflastwatch.gg/addon|r")
  ns.Log("update", "told you about " .. v .. " (from " .. tostring(who) .. "), you have " .. ns.VERSION)
  return true
end

C.On("A", function(sender, v, channel)
  if not ns.Sync.InGuild(sender) or not Valid(v) or not Valid(ns.VERSION) then return end
  if not Older(v, ns.VERSION) then
    if channel == "GUILD" then lastHeard = GetTime() end
    U.Heard(v, sender)
    return
  end
  -- They're behind. Wait a random moment so only one of us answers, and skip it if somebody did.
  if replyWaiting then return end
  replyWaiting = true
  local asked = GetTime()
  ns.After(3 + math.random() * 17, function()
    replyWaiting = false
    if lastHeard >= asked then return end
    C.Send("A", ns.VERSION, "GUILD")
    ns.Log("update", "told the guild " .. ns.VERSION .. " is out (" .. sender .. " has " .. v .. ")")
  end)
end)

---------------------------------------------------------------------------
-- People whose add-on is too old to tell them itself
---------------------------------------------------------------------------
local FIRST = "1.21.0"            -- the first version with the notice built in
local AGAIN = 3 * 24 * 3600       -- seconds before the same person can be whispered again
local confirmed = {}              -- name -> the version their own add-on sent us this session
local asked = {}                  -- name -> true once we've asked their add-on this session

local function Told() ns.db.updateTold = ns.db.updateTold or {}; return ns.db.updateTold end

-- Called with every record a member's own add-on sends.
function U.Saw(name, v)
  if not Valid(v) then return end
  confirmed[name] = v
  U.Heard(v, name)
end

C.On("F", function(sender, name)
  if not (ns.Announce and ns.Announce.IsOfficerName and ns.Announce.IsOfficerName(sender)) then return end
  if type(name) == "string" and #name <= 40 and ns.Sync.InGuild(name) then Told()[name] = time() end
end)

function U.WhisperNext()
  local A = ns.Announce
  if not IsInGuild() or not A or not A.AmPoster or not A.IsOfficerName(ns.Me()) or not A.AmPoster() then return end
  if InCombatLockdown and InCombatLockdown() then return end
  if IsInInstance and IsInInstance() then return end
  if not Valid(ns.VERSION) then return end
  local mine = {}
  for _, n in ipairs(ns.Profile.MyCharacters()) do mine[type(n) == "table" and n.name or n] = true end
  for name, m in pairs(A.Roster()) do
    local r = ns.db.members[name]
    local v = confirmed[name] or (r and r.addon)
    if m.online and name ~= ns.Me() and not mine[name] and Valid(v) and Older(v, FIRST)
      and time() - (Told()[name] or 0) > AGAIN then
      if not confirmed[name] then
        -- What we saved may be out of date: ask their add-on first, whisper only if it says so itself.
        if not asked[name] then asked[name] = true; C.Send("R", "", "WHISPER", name); return end
      else
        Told()[name] = time()
        local ok = ns.AutoWhisper("Hey! There's a new version of the Last Watch Guild add-on (" .. ns.VERSION .. "). Update it in WowUp or at lastwatch.gg/addon. After this one, it'll tell you about updates by itself.", name)
        ns.Log("update", (ok and "whispered " or "couldn't whisper ") .. name .. " (has " .. v .. ")")
        if ok then C.Send("F", name, "GUILD") end
        return
      end
    end
  end
end

ns.OnReady(function() C_Timer.NewTicker(30, ns.Guard("update whispers", U.WhisperNext)) end)

ns.OnReady(function()
  ns.After(30 + math.random() * 10, function()
    if not IsInGuild() then return end
    -- What guildies' add-ons already told us, in case nobody with the new one is online now.
    local best, who
    for name, r in pairs(ns.db.members) do
      if Valid(r.addon) and ns.Sync.InGuild(name) and (not best or Older(best, r.addon)) then best, who = r.addon, name end
    end
    if best then U.Heard(best, who) end
    if Valid(ns.VERSION) then C.Send("A", ns.VERSION, "GUILD") end
  end)
end)
