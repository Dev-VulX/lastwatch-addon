-- Last Watch: whose alt is talking, and who can make an item. (1.29.0)
--   * Guild and officer chat: an alt's line starts with their main's name in grey. Known for people with the add-on.
--   * Item tooltips (bags, auction house, chat links): which guildies can make it, online ones first. From the recipes everyone
--     already shares; nothing extra is sent. The list is only put together when a tooltip asks, out of combat, at most every few minutes.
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
    local r = ns.db.members[name]
    local main = r and r.main
    tag[name] = (main and main ~= name and ns.Sync.InGuild(main)) and ShortMain(main) or false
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
-- Who can make this
---------------------------------------------------------------------------
local byId, byName, builtAt = nil, nil, 0
local function Build()
  local t0 = debugprofilestop and debugprofilestop() or 0
  byId, byName, builtAt = {}, {}, GetTime()
  local people, things = 0, 0
  for name, r in pairs(ns.db.members) do
    if r.profs and ns.Sync.InGuild(name) then
      local any = false
      for prof, p in pairs(r.profs) do
        for recipe, item in pairs(p.recipes or {}) do
          any = true
          local key = type(item) == "number" and item > 0 and item or nil
          local list
          if key then list = byId[key]; if not list then list = {}; byId[key] = list; things = things + 1 end
          else
            local n = recipe:lower()
            list = byName[n]; if not list then list = {}; byName[n] = list; things = things + 1 end
          end
          list[name] = prof
        end
      end
      if any then people = people + 1 end
    end
  end
  ns.Log("makers", string.format("%d things %d guildies can make (%.0f ms)", things, people, (debugprofilestop and debugprofilestop() or 0) - t0))
end
function N.Forget() builtAt = -999 end

-- Everyone who can make it, online first: { { name, online, prof } }
function N.Makers(id, itemName)
  local fighting = InCombatLockdown and InCombatLockdown()
  if (not byId or GetTime() - builtAt > 180) and not fighting then Build() end
  if not byId then return {} end
  local found = byId[id] or (itemName and byName[itemName:lower()])
  if not found then return {} end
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
  local list = N.Makers(id, not (byId and byId[id]) and ns.ItemInfo(id) or nil)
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
