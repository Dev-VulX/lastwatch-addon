-- Last Watch: whose alt is talking, who's blacklisted, what level they are, and who can make an item. (1.29.0)
--   * Guild and officer chat: an alt's line starts with their main's name in grey. Known for people with the add-on.
--   * Item tooltips (bags, auction house, chat links): which guildies can make it, online ones first. From the recipes everyone
--     already shares; nothing extra is sent. The list is kept up to date in the background, a person at a time, out of combat.
local _, ns = ...
local IsInGuild = ns.InGuild              -- Last Watch only (Core.lua)
local N = {}
ns.ChatNames = N

local GOLD, GREY, GREEN = "|cffd4af37", "|cff9d9d9d", "|cff40ff40"
local function Secret(v) return issecretvalue and issecretvalue(v) end
local function Set()
  local s = ns.db.settings
  s.names = s.names or { mains = true, makers = true }
  return s.names
end
N.Settings = Set

---------------------------------------------------------------------------
-- Mains in chat
---------------------------------------------------------------------------
local shown = 0
-- The first name is enough, unless two people in the guild share it.
local function ShortMain(main)
  local first = main:match("^(%S+)")
  if not first or first == main then return main end
  for name in pairs(ns.Announce and ns.Announce.Roster and ns.Announce.Roster() or {}) do
    if name ~= main and name:match("^(%S+)") == first then return main end
  end
  return first
end
local tag = {}                             -- name -> what to show, forgotten when the roster changes
function N.TagFor(name)
  if tag[name] == nil then
    local main = ns.MainOf(name, true)               -- only when the main's add-on says so too
    tag[name] = (main and ns.Sync.InGuild(main)) and ShortMain(main) or false
  end
  return tag[name] or nil
end
ns.On("GUILD_ROSTER_UPDATE", function() wipe(tag) end)

local function Filter(_, _, msg, author, ...)
  if Secret(msg) or Secret(author) or type(msg) ~= "string" or type(author) ~= "string" then return false end
  local ok, main = pcall(function() return ns.db and Set().mains and IsInGuild() and N.TagFor(ns.Short(author)) end)
  if not ok or not main then return false end
  if shown == 0 then ns.Log("names", "showing an alt's main in chat") end
  shown = shown + 1
  return false, GREY .. "(" .. main .. ")|r " .. msg, author, ...
end
N._Filter = Filter
for _, e in ipairs({ "CHAT_MSG_GUILD", "CHAT_MSG_OFFICER" }) do ns.ChatFilter(e, Filter) end

---------------------------------------------------------------------------
-- Blacklisted people in chat (officers only: nobody else's add-on has the list)
---------------------------------------------------------------------------
-- Any chat they talk in. By full name, the character itself after a name change, or an alt we know of. An entry with only a first name
-- gets a question mark, because first names aren't unique.
local BLACK, MAYBE = "|cffff4040(Blacklisted)|r ", "|cffff9040(Blacklisted?)|r "
local marks, markedAt, marked = {}, 0, 0           -- who -> tag or false, looked up again every 20 seconds
function N.MarkOn() return Set().black ~= false end
function N.SetMark(on) Set().black = on and true or false; wipe(marks); ns.Log("names", "blacklisted people in chat: " .. (on and "marked" or "not marked")) end
function N.MarkFor(name, guid)
  if GetTime() - markedAt > 20 then wipe(marks); markedAt = GetTime() end
  local key = name .. (guid or "")
  if marks[key] == nil then
    local e, sure = nil, nil
    if name ~= ns.Me() and not ns.IsOfficerName(name) then e, sure = ns.Blacklist.Find(name, guid) end
    marks[key] = e and (sure and BLACK or MAYBE) or false
  end
  return marks[key] or nil
end
local function Mark(_, _, msg, author, ...)
  if not ns.db or not ns.Blacklist or Secret(msg) or Secret(author) or type(msg) ~= "string" or type(author) ~= "string" or author == "" then return false end
  local guid = select(10, ...)
  if Secret(guid) or type(guid) ~= "string" or guid == "" then guid = nil end
  local ok, tag = pcall(function() return next(ns.Blacklist.DB()) and N.MarkOn() and IsInGuild() and ns.IsOfficer() and N.MarkFor(ns.Short(author), guid) end)
  if not ok or not tag then return false end
  if marked == 0 then ns.Log("names", "marked someone on the blacklist in chat") end
  marked = marked + 1
  return false, tag .. msg, author, ...
end
N._Mark = Mark
for _, e in ipairs({ "SAY", "YELL", "CHANNEL", "WHISPER", "GUILD", "OFFICER", "PARTY", "PARTY_LEADER", "RAID", "RAID_LEADER", "RAID_WARNING",
  "INSTANCE_CHAT", "INSTANCE_CHAT_LEADER" }) do ns.ChatFilter("CHAT_MSG_" .. e, Mark) end

---------------------------------------------------------------------------
-- What level and class they are (1.30.0; off until you turn it on under Guild life > Settings)
---------------------------------------------------------------------------
-- Guildies come from the roster and your group from the game. Anyone else only once you've come across them since logging in: targeted,
-- pointed at, or in a /who. The game doesn't tell add-ons a stranger's level, so until then there's no number. Never a guess.
-- The class is in words and in its class color, which is also a way to learn the colors. The game knows it for everyone who talks.
local met, metCount, levelled, told = {}, 0, 0, false         -- met: full name -> level
function N.LevelsOn() return Set().levels == true end
function N.SetLevels(on) Set().levels = on and true or false; ns.Log("chatlevel", "level and class in chat " .. (on and "on" or "off")) end
local function Level(v) return not Secret(v) and type(v) == "number" and v > 0 and v or nil end
local function Met(name, level)
  level = Level(level)
  if not level or Secret(name) or type(name) ~= "string" or name == "" then return end
  name = ns.Short(name)
  if not met[name] then
    if metCount >= 2000 then wipe(met); metCount = 0 end      -- a long day in a city
    metCount = metCount + 1
  end
  met[name] = level
end
local function LookAt(unit)
  if not ns.db or not N.LevelsOn() then return end
  local there, player = UnitExists(unit), UnitIsPlayer(unit)
  if Secret(there) or Secret(player) or not there or not player then return end
  Met(ns.UnitFull(unit), UnitLevel(unit))
end
local function LookAtGroup()
  if not ns.db or not N.LevelsOn() then return end
  local raid = IsInRaid and IsInRaid()
  for i = 1, raid and 40 or 4 do LookAt((raid and "raid" or "party") .. i) end
end
N._LookAt, N._LookAtGroup = LookAt, LookAtGroup
ns.On("PLAYER_TARGET_CHANGED", function() LookAt("target") end)
ns.On("UPDATE_MOUSEOVER_UNIT", function() LookAt("mouseover") end)
ns.On("GROUP_ROSTER_UPDATE", function() ns.Debounce("chat levels", 1, LookAtGroup) end)
ns.On("WHO_LIST_UPDATE", function()
  if not ns.db or not N.LevelsOn() or not (C_FriendList and C_FriendList.GetNumWhoResults and C_FriendList.GetWhoInfo) then return end
  local n = C_FriendList.GetNumWhoResults()
  for i = 1, Level(n) and math.min(n, 100) or 0 do
    local w = C_FriendList.GetWhoInfo(i)
    if type(w) == "table" then Met(w.fullName, w.level) end
  end
end)

function N.LevelFor(name)
  if name == ns.Me() then return Level(UnitLevel("player")) end
  local r = ns.Announce and ns.Announce.Roster and ns.Announce.Roster()[name]
  return r and Level(r.level) or met[name]
end
-- Their class in words, and the game's own name for it ("PALADIN"), which the class colors go by.
local SHORT = { PALADIN = "Pally" }
function N.ClassFor(name, guid)
  local word, file
  if guid and GetPlayerInfoByGUID then
    local ok, w, c = pcall(GetPlayerInfoByGUID, guid)
    if ok and not Secret(w) and not Secret(c) and type(c) == "string" and c ~= "" then word, file = w, c end
  end
  if not file and name == ns.Me() then word, file = UnitClass("player") end
  if not file then
    local r = ns.Announce and ns.Announce.Roster and ns.Announce.Roster()[name]
    file = r and r.class
  end
  if type(file) ~= "string" or Secret(file) or file == "" then return nil end
  if type(word) ~= "string" or Secret(word) or word == "" then
    word = LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[file] or file:sub(1, 1):upper() .. file:sub(2):lower()
  end
  if word == "Paladin" then word = SHORT[file] or word end
  return word, file
end
local function ClassColor(file)
  local c = file and ((CUSTOM_CLASS_COLORS and CUSTOM_CLASS_COLORS[file]) or (RAID_CLASS_COLORS and RAID_CLASS_COLORS[file]))
  if type(c) ~= "table" or type(c.r) ~= "number" or type(c.g) ~= "number" or type(c.b) ~= "number" then return "|cffffffff" end
  return ("|cff%02x%02x%02x"):format(math.floor(c.r * 255 + 0.5), math.floor(c.g * 255 + 0.5), math.floor(c.b * 255 + 0.5))
end
local function AddLevel(_, _, msg, author, ...)
  if not ns.db or not N.LevelsOn() then return false end
  if Secret(msg) or Secret(author) or type(msg) ~= "string" or type(author) ~= "string" or author == "" then return false end
  local guid = select(10, ...)
  if Secret(guid) or type(guid) ~= "string" or guid == "" then guid = nil end
  local ok, level, class, file = pcall(function()
    if not IsInGuild() then return nil end
    local name = ns.Short(author)
    return N.LevelFor(name), N.ClassFor(name, guid)
  end)
  if not ok or not (level or class) then return false end
  if not told then told = true; ns.Log("chatlevel", "showing level and class in chat") end
  levelled = levelled + 1
  return false, ClassColor(file) .. "[" .. (level or "") .. (level and class and " " or "") .. (class or "") .. "]|r " .. msg, author, ...
end
N._AddLevel = AddLevel
for _, e in ipairs({ "SAY", "YELL", "CHANNEL", "WHISPER", "GUILD", "OFFICER", "PARTY", "PARTY_LEADER", "RAID", "RAID_LEADER", "RAID_WARNING",
  "INSTANCE_CHAT", "INSTANCE_CHAT_LEADER" }) do ns.ChatFilter("CHAT_MSG_" .. e, AddLevel) end
function N.LevelStatus() return (N.LevelsOn() and "on" or "off") .. ", " .. metCount .. " people met, " .. levelled .. " lines marked" end

---------------------------------------------------------------------------
-- Who can make this
---------------------------------------------------------------------------
-- The list is kept up to date a person at a time in the background, never all at once and never in a fight, so pointing at
-- an item never has to wait for it.
local byId, byName, have, todo = {}, {}, {}, {}       -- have: name -> { sig, lists they're on }
local function Sig(r)                      -- changes whenever their recipes do
  local n = 0
  for _, p in pairs(r.profs) do n = n + (p.scanned or 0) + (p.skill or 0) end
  return tostring(r.profs) .. n
end
local function Forget(name)
  local h = have[name]
  if not h then return end
  for list in pairs(h.on) do list[name] = nil end
  have[name] = nil
end
local function Learn(name)
  Forget(name)
  local r = ns.db.members[name]
  if not (r and r.profs) or not ns.Sync.InGuild(name) then return end
  local h = { sig = Sig(r), on = {} }
  have[name] = h
  for prof, p in pairs(r.profs) do
    for recipe, item in pairs(p.recipes or {}) do
      local at, key = byId, item
      if type(item) ~= "number" or item <= 0 then at, key = byName, recipe:lower() end
      local list = at[key]
      if not list then list = {}; at[key] = list end
      list[name] = prof
      h.on[list] = true
    end
  end
end
local function Changed()                   -- who's new, gone or has learned something
  wipe(todo)
  for name, r in pairs(ns.db.members) do
    if r.profs and ns.Sync.InGuild(name) and (not have[name] or have[name].sig ~= Sig(r)) then todo[#todo + 1] = name end
  end
  for name in pairs(have) do if not ns.db.members[name] or not ns.Sync.InGuild(name) then todo[#todo + 1] = name end end
end
local function Some()
  if #todo == 0 or (InCombatLockdown and InCombatLockdown()) then return end
  Learn(table.remove(todo))
  if #todo == 0 then ns.Log("makers", "who can make what is up to date") end
end
-- Everything right now, for the checkup and tests.
function N.Forget() Changed(); while #todo > 0 do Learn(table.remove(todo)) end end
N._Changed, N._Some = Changed, Some
ns.OnReady(function()
  C_Timer.NewTicker(0.25, ns.Guard("makers", Some))
  C_Timer.NewTicker(60, ns.Guard("makers look", function() if #todo == 0 and IsInGuild() and Set().makers then Changed() end end))
  ns.After(12, function() if IsInGuild() and Set().makers then Changed() end end)
end)

-- Everyone who can make it, online first: { { name, online, prof } }
function N.Makers(id, itemName)
  local found = byId[id] or (itemName and byName[itemName:lower()])
  if not found or not next(found) then return {} end
  local roster, out = ns.Announce and ns.Announce.Roster and ns.Announce.Roster() or {}, {}
  for name, prof in pairs(found) do out[#out + 1] = { name = name, prof = prof, online = (roster[name] or {}).online == true or name == ns.Me() } end
  table.sort(out, function(a, b) if a.online ~= b.online then return a.online end return a.name < b.name end)
  return out
end

local MAX = 4
local function OnItem(tooltip, data)
  if not ns.db or not IsInGuild() or not Set().makers then return end
  local id = data and data.id
  if not id or Secret(id) or type(id) ~= "number" then return end
  if tooltip.IsForbidden and tooltip:IsForbidden() then return end
  local list = N.Makers(id, not byId[id] and ns.ItemInfo(id) or nil)
  if #list == 0 then return end
  local names = {}
  for i = 1, math.min(MAX, #list) do
    local m = list[i]
    names[i] = (m.online and GREEN or GREY) .. (m.name == ns.Me() and "you" or m.name) .. "|r"
  end
  if #list > MAX then names[#names + 1] = GREY .. "and " .. (#list - MAX) .. " more|r" end
  tooltip:AddLine(GOLD .. "Can make this:|r " .. table.concat(names, ", "), 1, 1, 1, true)
  if not N.toldTip then N.toldTip = true; ns.Log("makers", "added to an item tooltip") end
end
N._OnItem = OnItem

ns.OnReady(function()
  if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tt, data) ns.Safe("needs", ns.Needs.OnItem, tt, data); ns.Safe("makers", OnItem, tt, data) end)
    ns.Log("makers", "watching item tooltips")
  elseif GameTooltip and GameTooltip.HookScript then
    local ok = pcall(GameTooltip.HookScript, GameTooltip, "OnTooltipSetItem", function(tt)
      local _, link = tt:GetItem()
      local data = { id = link and tonumber(link:match("item:(%d+)")) }
      ns.Safe("needs", ns.Needs.OnItem, tt, data); ns.Safe("makers", OnItem, tt, data)
    end)
    ns.Log("makers", "watching item tooltips the old way: " .. tostring(ok))
  end
end)

-- The two switches, on My character.
function N.BuildChecks(parent, anchor)
  local GL = ns.GuildLife
  local a = GL.Check(parent, "Show whose alt is talking", function() return Set().mains end, function(v) Set().mains = v end,
    "In guild and officer chat, an alt's line starts with their main's name. Only for people with the add-on.")
  a:SetPoint("LEFT", anchor, "RIGHT", 12, 0)
  local b = GL.Check(parent, "Show who can make an item", function() return Set().makers end, function(v) Set().makers = v end,
    "Adds a line to item tooltips with the guildies who can make it. Green means they're on now.")
  b:SetPoint("LEFT", a, "RIGHT", 160, 0)
  N.Sync = function() a.Sync(); b.Sync() end
end
