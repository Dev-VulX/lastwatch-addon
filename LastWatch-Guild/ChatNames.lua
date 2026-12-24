-- Last Watch: whose alt is talking, who's blacklisted, and who can make an item. (1.29.0)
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
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tt, data) ns.Safe("makers", OnItem, tt, data) end)
    ns.Log("makers", "watching item tooltips")
  elseif GameTooltip and GameTooltip.HookScript then
    local ok = pcall(GameTooltip.HookScript, GameTooltip, "OnTooltipSetItem", function(tt)
      local _, link = tt:GetItem()
      ns.Safe("makers", OnItem, tt, { id = link and tonumber(link:match("item:(%d+)")) })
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
