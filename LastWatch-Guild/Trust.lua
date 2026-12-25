-- Last Watch: who changes the loot points and the guild's announcements. (1.30.0)
-- Captains and up, plus the Raid Leader, whichever rank they hold. The Guild Leader or a Captain picks the Raid Leader once, from a
-- drop-down on the Raid tab. Everybody's add-on checks it, so a change from anyone else is turned away wherever it comes from.
-- No names in here: the pick lives on the shared board (kind "seat").
local _, ns = ...
local Bd = ns.Board
local Tr = {}
ns.Trust = Tr

local SEAT = "s#raidleader"
local function Index(name)
  for i = 1, ns.GuildCount() do
    local n, _, idx = GetGuildRosterInfo(i)
    if n and ns.Short(n) == name then return idx end
  end
end
-- Guild Leader and Captains.
function Tr.IsCaptain(name)
  local idx = name and Index(name)
  return type(idx) == "number" and idx <= 1
end

Bd.Define("seat", {
  fields = { who = { "s", 40 } },
  may = function(new, old, who) return new.id == SEAT and Tr.IsCaptain(who) end,
  onChange = function(o, old)
    if o.who and (not old or old.who ~= o.who) and o.who == ns.Me() then ns.Print("you're the guild's |cffd4af37Raid Leader|r now: loot points and announcements are yours to look after.") end
    if ns.UI and ns.UI.RefreshOfficer then ns.Safe("seat", ns.UI.RefreshOfficer) end
  end,
})

function Tr.RaidLeader() local o = Bd.Get("seat", SEAT); return o and o.who or nil end
function Tr.SetRaidLeader(name)
  if not Tr.IsCaptain(ns.Me()) then return ns.Print("Only the Guild Leader and Captains pick the Raid Leader.") end
  local ok, why
  if name then ok, why = Bd.Write("seat", SEAT, { who = name, gone = false }) else ok, why = Bd.Remove("seat", SEAT) end
  if not ok then return ns.Print(why or "That didn't work.") end
  ns.Log("trust", "raid leader: " .. (name or "nobody"))
  ns.Print(name and (name .. " is the Raid Leader now, and can change loot points and announcements.") or "Nobody is set as the Raid Leader now.")
end

-- May this person change loot points and announcements?
function ns.MayRunName(name)
  if not name then return false end
  return Tr.IsCaptain(name) or (Tr.RaidLeader() == name and ns.IsOfficerName(name))
end
function ns.MayRun() return ns.InGuild() and ns.MayRunName(ns.Me()) end
Tr.WHO = "Captains and the Raid Leader look after this one."

-- The drop-down: officers to pick from.
function Tr.Choices()
  local l, cur = {}, Tr.RaidLeader()
  for i = 1, ns.GuildCount() do
    local n, rank, idx = GetGuildRosterInfo(i)
    n = ns.Short(n)
    if n and ns.IsOfficerRank(rank, idx) then l[#l + 1] = { label = n .. "  |cff9d9d9d" .. (rank or "") .. "|r", value = n, current = n == cur } end
  end
  table.sort(l, function(a, b) return a.value < b.value end)
  table.insert(l, 1, { label = "Nobody", value = false, current = cur == nil })
  return l
end
