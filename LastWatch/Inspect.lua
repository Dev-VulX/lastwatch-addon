-- Last Watch: gear for members who don't have the add-on.
-- When one of them is close enough to inspect (in your group, targeted, under your mouse, or
-- nearby with name plates showing). Only names on the Last Watch roster are ever inspected., the add-on quietly inspects them and saves their gear with
-- the date, so the website can show it. Never in combat, never while you're inspecting someone
-- yourself, and at most once every few hours per person. Professions can't be seen this way;
-- those need the member's own add-on.

local _, ns = ...
local I = {}
ns.Inspect = I

local AGAIN_AFTER = 6 * 3600   -- seconds before the same person is inspected again
local pending                  -- { unit, guid, name, started }

-- What happened the last time we tried each person, shown on their Members page.
I.status = {}
local function Note(name, text) if name then I.status[name] = { t = GetTime(), text = text } end end
function I.StatusFor(name)
  local st = I.status[name] or I.status[(name or ""):match("^(%S+)") or ""]
  if st and GetTime() - st.t < 600 then return st.text end
end

local function Safe(fn, ...) if not fn then return nil end local ok, v = pcall(fn, ...) if ok then return v end end

-- The game gives a unit's first name only; the roster has the full name.
-- Match on first name and class; use level only if two guild members would otherwise match.
local function FullName(unit)
  local first = ns.Short(UnitName(unit))
  if not first then return nil end
  local _, classFile = UnitClass(unit)
  local level = UnitLevel(unit)
  local hits = {}
  for i = 1, (GetNumGuildMembers() or 0) do
    local name, _, _, rLevel, _, _, _, _, _, _, rClass = GetGuildRosterInfo(i)
    name = ns.Short(name)
    if name and (name == first or name:sub(1, #first + 1) == first .. " ") and (not rClass or not classFile or rClass == classFile) then
      hits[#hits + 1] = { name = name, level = rLevel }
    end
  end
  if #hits == 1 then return hits[1].name, first end
  for _, h in ipairs(hits) do if h.level == level then return h.name, first end end
  return nil, first
end

local tried = {}   -- name -> when we last asked, so a person who never answers isn't asked nonstop

local function Wanted(unit)
  if not UnitExists(unit) or not UnitIsPlayer(unit) or UnitIsUnit(unit, "player") then return nil end
  local name, first = FullName(unit)
  if not name then return nil end                                       -- not in Last Watch: never inspected
  local r = ns.db.members[name]
  if r and r.addon then return nil end                                  -- their own add-on is better
  if r and r.source == "inspect" and time() - (r.t or 0) < AGAIN_AFTER then return nil end
  if tried[name] and GetTime() - tried[name] < 30 then return nil end
  if Safe(CanInspect, unit) == false then Note(name, "The game says they can't be inspected right now."); return nil end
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
  if pending then
    if GetTime() - pending.started < 5 then return end
    Note(pending.name, "Asked the game for their gear, but it didn't answer. They may be too far away. Trying again shortly.")
    pending = nil
  end
  for _, unit in ipairs(UNITS) do
    local name = Wanted(unit)
    if name then
      tried[name] = GetTime()
      pending = { unit = unit, guid = UnitGUID(unit), name = name, started = GetTime() }
      Note(name, "Asking the game for their gear...")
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
  if count == 0 then Note(name, "The game answered but sent no gear. Trying again shortly."); return end
  local old = ns.db.members[name]
  if old and old.addon then return end
  ns.db.members[name] = {
    name = name, class = classFile, className = className, race = (UnitRace(unit)), level = UnitLevel(unit),
    gear = gear, gearInfo = info, profs = {}, t = time(), source = "inspect", inspectedBy = ns.Me(),
  }
  Note(name, nil)
  I.status[name] = nil
  ns.Debug("saved gear for", name, "by inspecting")
  if ns.RefreshWindow then ns.RefreshWindow() end
end

ns.On("INSPECT_READY", function(guid)
  if not pending or (guid and guid ~= pending.guid) then return end
  local p = pending
  pending = nil
  if UnitGUID(p.unit) == p.guid then
    Save(p.unit, p.name)
    if not (ns.db.members[p.name] and ns.db.members[p.name].source == "inspect" and time() - ns.db.members[p.name].t < 5) then
      ns.After(1, function() if UnitGUID(p.unit) == p.guid then Save(p.unit, p.name) end end)
    end
  else
    Note(p.name, "They moved out of reach before the game answered. Trying again shortly.")
  end
  -- Let go of the inspect only if you didn't open someone's inspect window yourself meanwhile.
  if ClearInspectPlayer and not (InspectFrame and InspectFrame.IsShown and InspectFrame:IsShown()) then ClearInspectPlayer() end
end)

ns.OnReady(function()
  C_Timer.NewTicker(6, I.Look)
end)
ns.On("PLAYER_TARGET_CHANGED", function() ns.Debounce("inspect", 1, I.Look) end)
ns.On("UPDATE_MOUSEOVER_UNIT", function() ns.Debounce("inspect", 1, I.Look) end)
ns.On("GROUP_ROSTER_UPDATE", function() ns.Debounce("inspect", 2, I.Look) end)
