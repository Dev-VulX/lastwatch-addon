-- Last Watch: gear for members who don't have the add-on.
-- When one of them is close enough to inspect (in your group, targeted, under your mouse, or
-- nearby with name plates showing), the add-on quietly inspects them and saves their gear with
-- the date, so the website can show it. Never in combat, never while you're inspecting someone
-- yourself, and at most once every few hours per person. Professions can't be seen this way;
-- those need the member's own add-on.

local _, ns = ...
local I = {}
ns.Inspect = I

local AGAIN_AFTER = 6 * 3600   -- seconds before the same person is inspected again
local pending                  -- { unit, guid, name, started }

-- The game gives a unit's first name only; the roster has the full name.
local function FullName(unit)
  local first = ns.Short(UnitName(unit))
  if not first then return nil end
  local _, classFile = UnitClass(unit)
  local level = UnitLevel(unit)
  local found, matches = nil, 0
  for i = 1, (GetNumGuildMembers() or 0) do
    local name, _, _, rLevel, _, _, _, _, _, _, rClass = GetGuildRosterInfo(i)
    name = ns.Short(name)
    if name and (name == first or name:sub(1, #first + 1) == first .. " ") and rClass == classFile and rLevel == level then
      found, matches = name, matches + 1
    end
  end
  if matches == 1 then return found end
end

local function Wanted(unit)
  if not UnitExists(unit) or not UnitIsPlayer(unit) or UnitIsUnit(unit, "player") then return nil end
  if UnitIsInMyGuild and not UnitIsInMyGuild(unit) then return nil end
  if CanInspect and not CanInspect(unit) then return nil end
  if CheckInteractDistance and not CheckInteractDistance(unit, 1) then return nil end
  local name = FullName(unit)
  if not name then return nil end
  local r = ns.db.members[name]
  if r and r.addon then return nil end                                 -- their own add-on is better
  if r and r.source == "inspect" and time() - (r.t or 0) < AGAIN_AFTER then return nil end
  return name
end

local UNITS = { "target", "mouseover" }
for i = 1, 4 do UNITS[#UNITS + 1] = "party" .. i end
for i = 1, 40 do UNITS[#UNITS + 1] = "raid" .. i end
for i = 1, 40 do UNITS[#UNITS + 1] = "nameplate" .. i end

local function Busy()
  if InCombatLockdown and InCombatLockdown() then return true end
  if InspectFrame and InspectFrame.IsShown and InspectFrame:IsShown() then return true end
  return false
end

function I.Look()
  if not IsInGuild() or Busy() then return end
  if pending and GetTime() - pending.started < 4 then return end
  pending = nil
  for _, unit in ipairs(UNITS) do
    local name = Wanted(unit)
    if name then
      pending = { unit = unit, guid = UnitGUID(unit), name = name, started = GetTime() }
      NotifyInspect(unit)
      return
    end
  end
end

local function Save(unit, name)
  local className, classFile = UnitClass(unit)
  local gear, info = {}, {}
  local count = 0
  for slot = 1, 19 do
    local link = GetInventoryItemLink(unit, slot)
    local id = link and tonumber(link:match("item:(%d+)"))
    if id then
      count = count + 1
      local enchant = tonumber(link:match("item:%d+:(%d+)")) or 0
      gear[slot] = enchant > 0 and (id .. ":" .. enchant) or tostring(id)
      local iname, _, quality, ilvl = GetItemInfo(link)
      if iname then info[slot] = { n = ns.Clean(iname), q = quality, l = ilvl } end
    end
  end
  if count == 0 then return end   -- the game didn't send their gear; try again later
  local old = ns.db.members[name]
  if old and old.addon then return end
  ns.db.members[name] = {
    name = name, class = classFile, className = className, race = (UnitRace(unit)), level = UnitLevel(unit),
    gear = gear, gearInfo = info, profs = {}, t = time(), source = "inspect", inspectedBy = ns.Me(),
  }
  ns.Debug("saved gear for", name, "by inspecting")
  if ns.RefreshWindow then ns.RefreshWindow() end
end

ns.On("INSPECT_READY", function(guid)
  if not pending or (guid and guid ~= pending.guid) then return end
  local p = pending
  pending = nil
  if UnitGUID(p.unit) == p.guid then Save(p.unit, p.name) end
  -- Let go of the inspect only if you didn't open someone's inspect window yourself meanwhile.
  if ClearInspectPlayer and not (InspectFrame and InspectFrame.IsShown and InspectFrame:IsShown()) then ClearInspectPlayer() end
end)

ns.OnReady(function()
  C_Timer.NewTicker(6, I.Look)
end)
ns.On("PLAYER_TARGET_CHANGED", function() ns.Debounce("inspect", 1, I.Look) end)
ns.On("UPDATE_MOUSEOVER_UNIT", function() ns.Debounce("inspect", 1, I.Look) end)
ns.On("GROUP_ROSTER_UPDATE", function() ns.Debounce("inspect", 2, I.Look) end)
