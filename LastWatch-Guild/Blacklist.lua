-- Last Watch: the officers' blacklist. (1.24.0)
-- People who shouldn't be in the guild, with the reason and who added them. Any officer (Corporal and up, by guild
-- rank) can add someone or take them off, and every officer's add-on keeps the same list.
--   * It goes officer to officer by add-on whisper only. Members' add-ons never get it, and it's never part of the
--     website copy (Export.lua doesn't touch it).
--   * If someone on the list joins the guild, or you invite them, officers are told. Nobody is removed automatically.
--   * No names are ever written in the add-on itself: anyone can download it. The list lives in officers' saved files.
--
-- 1.28.0: someone kicked from the guild goes on by themselves (Records.lua notices the kick).
-- 1.25.0: also knows their alts and a changed name (from what the add-on saw while they were in the guild), and when a
-- regular member invites someone, their add-on asks the officers online. Only that one name is ever answered.
--
-- Messages:
--   c  a member's add-on: "I just invited this person", or with a ? in front, "I'm typing an invite for this
--      person" (whisper to officers online)
--   v  an officer's add-on: "that one's on the list" (whisper back to that member, no reason given)
--   k  { all = true when it's the whole list, hi = true when asking for theirs back, l = { entries } } (whisper)

local _, ns = ...
local IsInGuild = ns.InGuild              -- Last Watch only (Core.lua)
local C, S = ns.Comm, ns.Serialize
local B = {}
ns.Blacklist = B

local MAX, BATCH = 500, 60                -- entries kept, entries in one message

-- key -> { name, why, by, at = when added, t = last change, last = who changed it, gone,
--         id = the game's ID for the character, alts = { names } (both only if they were ever seen in the guild) }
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

-- Their other characters, as linked by their own add-on. Officers are never counted.
local function MainOf(name) return ns.MainOf(name) or name end
local function AltsOf(name)
  local out, main = {}, MainOf(name)
  for n in pairs(ns.db.members) do
    if n ~= name and MainOf(n) == main and not ns.IsOfficerName(n) then out[#out + 1] = n end
  end
  if main ~= name and not ns.db.members[main] and not ns.IsOfficerName(main) then out[#out + 1] = main end
  table.sort(out)
  while #out > 15 do table.remove(out) end
  return out
end

-- The entry for this person, whether it's certain, and how we know: "name", "id" (same character, new name),
-- "alt" or "first". An entry with only a first name matches anyone with that first name, but only as a
-- "could be": first names aren't unique in WoW Forever.
function B.Find(name, id)
  local k, shown = Key(name)
  if not k then return nil end
  local e = DB()[k]
  if e and not e.gone then return e, true, "name" end
  local main = MainOf(shown)
  local alt
  for _, x in pairs(DB()) do
    if not x.gone then
      if id and x.id == id then return x, true, "id" end
      for _, a in ipairs(x.alts or {}) do if a:lower() == k then alt = x end end
      if not alt and ns.db.members[shown] and x.name:find(" ") and MainOf(x.name) == main then alt = x end
    end
  end
  if alt and not ns.IsOfficerName(shown) then return alt, true, "alt" end
  local first = k:match("^(%S+) ")
  e = first and DB()[first]
  if e and not e.gone then return e, false, "first" end
end

-- "Pip is" ... the rest of the sentence.
function B.Say(e, how)
  if how == "id" then return "on the blacklist under an old name, " .. e.name end
  if how == "alt" then return "an alt of " .. e.name .. ", who's on the blacklist" end
  if how == "first" then return "maybe " .. e.name .. " from the blacklist (same first name)" end
  return "on the blacklist"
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
  local id = live and live.id or nil
  for _, m in ipairs(ns.Officer.Roster()) do if m.name == shown then id = m.guid or id end end
  local alts = AltsOf(shown)
  if #alts == 0 then alts = live and live.alts or nil end
  Put(k, { name = shown, id = id, alts = alts, why = why, by = live and live.by or ns.Me(), at = live and live.at or time(),
    t = math.max(time(), old and old.t + 1 or 0), last = ns.Me() })
  ns.Log("blacklist", (live and "changed " or "added ") .. shown)
  if ns.Records then ns.Records.Note("black", shown, { why = why, g = id }) end
  Look()
  return true, live and "changed" or "added"
end

-- 1.28.0: someone was kicked from the guild (Records.lua), so they go on by themselves. A reason that's already there
-- stays, and someone an officer took off after that kick stays off.
function B.Kicked(e)
  if not ns.IsOfficer() then return false end
  local k, shown = Key(e.n)
  local at = e.lo or e.t
  if not k or ns.IsOfficerName(shown) then return false end
  local old = DB()[k]
  if old and (not old.gone or old.t >= at) then
    ns.Log("blacklist", shown .. " was kicked: " .. (old.gone and "taken off since, left off" or "already on the list"))
    return false
  end
  local alts = AltsOf(shown)
  local why = "Kicked from the guild" .. (e.by and (" by " .. e.by) or "") .. ", " .. date("%b %d, %Y", e.t)
  Put(k, { name = shown, id = e.g, alts = #alts > 0 and alts or nil, why = why, by = e.by or ns.Me(), at = e.t, t = math.max(at, old and old.t + 1 or 0), last = ns.Me() })
  ns.Log("blacklist", "added by itself: " .. shown)
  if ns.Records then ns.Records._Add("black", shown, e.t, { why = why, g = e.g, by = e.by }, "kicked") end
  Look()
  return true
end

function B.Remove(name)
  if not ns.IsOfficer() then return nil, "The blacklist is for officers." end
  local k = Key(name)
  local e = k and DB()[k]
  if not e or e.gone then return nil, "They aren't on the list." end
  Put(k, { name = e.name, by = e.by, at = e.at, t = math.max(time(), e.t + 1), last = ns.Me(), gone = true })
  ns.Log("blacklist", "took off " .. e.name)
  if ns.Records then ns.Records.Note("unblack", e.name, { g = e.id }) end
  return true
end

---------------------------------------------------------------------------
-- Receiving
---------------------------------------------------------------------------
local function Num(v) return type(v) == "number" and v >= 0 and v <= time() + 86400 and math.floor(v) or nil end
local function Take(r, sender)
  if type(r) ~= "table" then return false end
  local k, name = Key(r.name)
  local at, t, by, last = Num(r.at), Num(r.t), Tidy(r.by, 40), Tidy(r.last, 40)
  if not (k and at and t and by and last) then return false end
  local why = r.gone ~= true and Reason(r.why) or nil
  if not why and r.gone ~= true then return false end   -- no reason, not on the list
  local alts
  if r.gone ~= true and type(r.alts) == "table" then
    for i = 1, math.min(#r.alts, 15) do
      local _, n = Key(r.alts[i])
      if n then alts = alts or {}; alts[#alts + 1] = n end
    end
  end
  local e = { name = name, id = r.gone ~= true and Tidy(r.id, 60) or nil, alts = alts, why = why, by = by, at = at, t = t, last = last, gone = r.gone == true or nil }
  local old = DB()[k]
  if not Newer(e, old) then return false end
  if not e.gone and ns.IsOfficerName(name) then ns.Log("blacklist", "ignored " .. name .. " from " .. sender .. ": an officer"); return false end
  B.Noted(e, old, sender)
  if not old then
    local n = 0
    for _ in pairs(DB()) do n = n + 1 end
    if n >= MAX * 2 then return false end
  end
  DB()[k] = e
  return true
end

-- 1.30.0: anyone put on or taken off without the permanent record knowing gets written down as well, by one add-on.
B.Noted = function(e, old, sender)
  local k = e.gone and "unblack" or "black"
  if not ns.Records or time() - e.t > 86400 or (not e.gone and old and not old.gone) or (e.gone and (not old or old.gone)) then return end
  ns.After(180, function()
    if ns.Records.Poster() ~= ns.Me() then return end
    for _, x in pairs(ns.Records.DB()) do
      if x.k == k and x.n:lower() == e.name:lower() and math.abs(x.t - e.t) < 3600 then return end
    end
    ns.Records.Note(k, e.name, { by = e.last, why = (e.why or "taken off") .. (sender ~= e.last and (" (it came from " .. sender .. "'s add-on)") or ""), g = e.id })
    ns.Log("blacklist", k .. " " .. e.name .. " wasn't on the record: written down, from " .. sender)
  end)
end

local greeted = {}   -- officers we've swapped lists with since they came online
C.On("k", function(sender, payload)
  if not ns.IsOfficer() or not ns.IsOfficerName(sender) then return end
  local m = S.Decode(payload)
  if type(m) ~= "table" or type(m.l) ~= "table" then return end
  local n = 0
  for i = 1, math.min(#m.l, BATCH) do if Take(m.l[i], sender) then n = n + 1 end end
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
    local e, sure, how = B.Find(m.name, m.guid)
    if e then out[#out + 1] = { m = m, e = e, sure = sure, how = how } end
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
    -- Someone put on the list before 1.25.0, or before they joined: note who they are while they're here.
    if x.how == "name" and not x.e.id and x.m.guid then
      local e = {}
      for k, v in pairs(x.e) do e[k] = v end
      e.id, e.t, e.last = x.m.guid, math.max(time(), e.t + 1), ns.Me()
      local alts = AltsOf(x.m.name)
      if #alts > 0 then e.alts = alts end
      Put((Key(e.name)), e)
      x.e = e
    end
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
local asked = {}      -- names I invited and asked the officers about: lower-case name -> GetTime()
local invitedAt = {}  -- when the invite really went out
local toldNo = {}     -- when an officer last answered about them
local checks = {}     -- member -> { times they asked }, so nobody can fish for names on the list
ns.On("CHAT_MSG_SYSTEM", function(msg)
  if type(msg) ~= "string" or (issecretvalue and issecretvalue(msg)) or not IsInGuild() then return end
  local k, who = Key(msg:match(InvitePattern()))
  if not k then return end
  if not ns.IsOfficer() then
    if invitedAt[k] and GetTime() - invitedAt[k] < 60 then return end
    invitedAt[k] = GetTime()
    if not toldNo[k] or GetTime() - toldNo[k] > 120 then asked[k] = GetTime() end   -- already told while typing: no second line
    for i, o in ipairs(Officers()) do if i <= 5 then C.Send("c", who, "WHISPER", o) end end
    return
  end
  local e, _, how = B.Find(who)
  if not e then return end
  ns.Print("|cffff6060Careful:|r you just invited " .. who .. ", " .. B.Say(e, how) .. ": " .. B.Describe(e))
  ns.Log("blacklist", "invited " .. who .. ", who's on the list")
end)

C.On("c", function(sender, payload)
  if not ns.IsOfficer() or not ns.Sync.InGuild(sender) then return end
  local mine = checks[sender] or {}
  checks[sender] = mine
  while mine[1] and GetTime() - mine[1] > 600 do table.remove(mine, 1) end
  if #mine >= 12 then return end
  mine[#mine + 1] = GetTime()
  local typing = tostring(payload):sub(1, 1) == "?"
  local _, who = Key((tostring(payload):gsub("^%?", "")))
  local e, sure, how = B.Find(who)
  if not e then return end
  if typing then   -- not invited yet: just answer
    if sure then C.Send("v", who, "WHISPER", sender) end
    return
  end
  ns.Print("|cffff6060Blacklist:|r " .. sender .. " just invited " .. who .. ", " .. B.Say(e, how) .. ": " .. B.Describe(e))
  ns.Log("blacklist", sender .. " invited " .. who .. ", who's on the list")
  if sure then C.Send("v", who, "WHISPER", sender) end   -- a "could be" stays between officers
end)

C.On("v", function(sender, payload)
  local k, who = Key(payload)
  if not k or not asked[k] or GetTime() - asked[k] > 120 or not ns.IsOfficerName(sender) then return end
  asked[k], toldNo[k] = nil, GetTime()   -- one line, however many officers answer
  ns.Print("|cffff6060Hold on:|r the officers have asked that " .. who .. " not be invited to Last Watch. " .. sender .. " can tell you more.")
  ns.Log("blacklist", "told by " .. sender .. " not to invite " .. who)
end)

---------------------------------------------------------------------------
-- Before the invite: they whisper you, they're in front of you, they join your group, or you're typing /ginvite
---------------------------------------------------------------------------
local AGAIN = 600        -- seconds before the same warning can show again
local warned = {}        -- kind and name -> GetTime()

local function Plain(v)  -- the game hides some names from add-ons in fights and instances
  if type(v) ~= "string" or (issecretvalue and issecretvalue(v)) or v == "" then return nil end
  return v
end

local function Warn(kind, who, what, e, how, always)
  local key = kind .. ":" .. who:lower()
  if not always and warned[key] and GetTime() - warned[key] < AGAIN then return end
  warned[key] = GetTime()
  ns.Print("|cffff6060Blacklist:|r " .. what .. " " .. who .. ", " .. B.Say(e, how) .. ": " .. B.Describe(e))
  if RaidNotice_AddMessage and RaidWarningFrame then
    pcall(RaidNotice_AddMessage, RaidWarningFrame, "Blacklist: " .. (how == "first" and "maybe " or "") .. e.name,
      (ChatTypeInfo and ChatTypeInfo.RAID_WARNING) or { r = 1, g = 0.3, b = 0.1 })
  end
  if PlaySound and SOUNDKIT then pcall(PlaySound, SOUNDKIT.RAID_WARNING or 8959) end
  ns.Log("blacklist", "warned (" .. kind .. "): " .. who)
end

-- Only who it's from. What they wrote is never looked at.
ns.On("CHAT_MSG_WHISPER", function(_, from, _, _, _, _, _, _, _, _, _, id)
  from = Plain(from)
  if not from or not next(DB()) or not ns.IsOfficer() then return end
  local e, _, how = B.Find(from, Plain(id))
  if e then Warn("whisper", ns.Short(from), "that whisper is from", e, how) end
end)

-- Units often give only a first name, so go by the character's ID first, then the full name (the game's
-- tooltip has it when the mouse is on them). With only a first name to go on, it's a "maybe".
local function CheckUnit(unit, kind, what, tip)
  if not next(DB()) or not ns.IsOfficer() then return end
  if not (UnitExists(unit) and UnitIsPlayer(unit)) or (UnitIsEnemy and UnitIsEnemy("player", unit)) then return end
  local name, id = Plain((UnitName(unit))), Plain(UnitGUID and UnitGUID(unit))
  if not name or (id and UnitGUID and id == Plain(UnitGUID("player"))) then return end
  name = ns.Short(name)
  local e, sure, how = B.Find(name, id)
  if not (e and sure) and tip then
    local full = GameTooltipTextLeft1 and Plain(GameTooltipTextLeft1:GetText())
    full = full and full:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):lower()
    if full then
      for _, x in ipairs(B.List()) do
        if x.name:find(" ") and full:find(x.name:lower(), 1, true) then e, how, name = x, "name", x.name; break end
      end
    end
  elseif not e and not name:find(" ") then
    for _, x in ipairs(B.List()) do
      if x.name:lower():match("^(%S+)") == name:lower() then e, how = x, "first"; break end
    end
  end
  if e then Warn(kind, name, what, e, how) end
end
ns.On("PLAYER_TARGET_CHANGED", function() CheckUnit("target", "near", "you've targeted") end)
ns.On("UPDATE_MOUSEOVER_UNIT", function()
  if next(DB()) then ns.After(0.05, function() CheckUnit("mouseover", "near", "that's", true) end) end
end)
ns.On("GROUP_ROSTER_UPDATE", function()
  ns.Debounce("blacklist group", 2, function()
    local raid = IsInRaid and IsInRaid()
    for i = 1, raid and 40 or 4 do CheckUnit((raid and "raid" or "party") .. i, "group", "in your group:") end
  end)
end)

-- Typing "/ginvite Pip Longname" (or shift-clicking the name in): said before you press Enter.
local INVITE = { ["/ginvite"] = true, ["/gi"] = true, ["/ginv"] = true, ["/guildinvite"] = true }
local function TypedName(text)
  local cmd, name = text:match("^(/%S+)%s+(.+)$")
  if not cmd then return nil end
  cmd = cmd:lower()
  local ok = INVITE[cmd]
  for i = 1, 10 do local s = _G["SLASH_GUILD_INVITE" .. i]; if type(s) == "string" and s:lower() == cmd then ok = true end end
  return ok and name or nil
end
local lastTyped
local function Typed(box)
  local text = Plain(box:GetText())
  if not text or text:sub(1, 1) ~= "/" then lastTyped = nil; return end
  local k, who = Key(TypedName(text))
  if not k or not IsInGuild() then return end
  if ns.IsOfficer() then
    local e, sure, how = B.Find(who)
    if not e then lastTyped = nil; return end
    -- "could be" would go off halfway through typing someone else's name, so only the sure ones here
    if sure and lastTyped ~= k then lastTyped = k; Warn("typing", who, "don't press Enter yet. You're about to invite", e, how, true) end
  elseif k:find(" ") then
    -- Members' add-ons don't have the list, so ask an officer's once the name has stopped changing.
    ns.Debounce("blacklist typing", 0.8, function()
      if lastTyped == k then return end
      local _, now = pcall(box.GetText, box)
      if Key(TypedName(Plain(now) or "")) ~= k then return end
      lastTyped = k
      asked[k] = GetTime()
      for i, o in ipairs(Officers()) do if i <= 5 then C.Send("c", "?" .. who, "WHISPER", o) end end
    end)
  end
end
ns.OnReady(function()
  for i = 1, NUM_CHAT_WINDOWS or 10 do
    local box = _G["ChatFrame" .. i .. "EditBox"]
    if box and box.HookScript then box:HookScript("OnTextChanged", function(self) ns.Safe("blacklist typing", Typed, self) end) end
  end
end)

ns.On("GUILD_ROSTER_UPDATE", function() ns.Debounce("blacklist roster", 3, function() Look() end) end)
ns.OnReady(function() C_Timer.NewTicker(30, ns.Guard("blacklist greet", Greet)) end)
B._Greet = Greet
