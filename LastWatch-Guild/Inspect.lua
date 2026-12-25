-- Last Watch: gear for members who don't have the add-on.
-- When one of them is close enough to inspect (in your group, targeted, under your mouse, or
-- nearby with name plates showing). Only names on the Last Watch roster are ever inspected., the add-on quietly inspects them and saves their gear with
-- the date, so the website can show it. Never in combat, never while you're inspecting someone
-- yourself, and at most once every few hours per person. Professions can't be seen this way;
-- those need the member's own add-on.

local _, ns = ...
local IsInGuild = ns.InGuild              -- Last Watch only (Core.lua)
local GetNumGuildMembers = ns.GuildCount   -- Last Watch only (Core.lua)
local I = {}
ns.Inspect = I

local AGAIN_AFTER = 6 * 3600   -- seconds before the same person is inspected again
local pending                  -- { unit, guid, name, started }

-- What happened the last time we tried each person, shown on their Members page.
I.status = {}
local function Note(name, text)
  if name then I.status[name] = { t = GetTime(), text = text } end
  ns.Log("inspect", tostring(name) .. ": " .. tostring(text))
  if ns.RefreshWindow then ns.RefreshWindow() end
end
function I.StatusFor(name)
  local st = I.status[name] or I.status[(name or ""):match("^(%S+)") or ""] or I.status._error
  if st and GetTime() - st.t < 600 then return st.text end
end

local function Safe(fn, ...) if not fn then return nil end local ok, v = pcall(fn, ...) if ok then return v end end

-- 1.30.0: by ID (Core.lua). It went by first name before, so a level 60 stranger with the same first name ended up on a guildie's page.
local FullName = ns.Guildie

local tried = {}   -- name -> when we last asked, so a person who never answers isn't asked nonstop

local function Wanted(unit)
  if not UnitExists(unit) or not UnitIsPlayer(unit) or UnitIsUnit(unit, "player") then return nil end
  local name = FullName(unit)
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
    if GetTime() - pending.started < 7 then return end
    Note(pending.name, "Asked the game for their gear, but the add-on never heard back. Trying again in 30 seconds.")
    pending = nil
  end
  for _, unit in ipairs(UNITS) do
    local name = Wanted(unit)
    if name then
      tried[name] = GetTime()
      pending = { unit = unit, guid = UnitGUID(unit), name = name, started = GetTime() }
      Note(name, "Asking the game for their gear...")
      I.StartChecks(pending)
      local ok, err = pcall(NotifyInspect, unit)
      if not ok then Note(name, "The game refused the inspect request (" .. tostring(err) .. ").") end
      return
    end
  end
end

-- Find whichever unit token points at this person right now (target, party1, a name plate...).
local function UnitFor(guid, hint)
  if hint and UnitGUID(hint) == guid then return hint end
  for _, u in ipairs(UNITS) do if UnitExists(u) and UnitGUID(u) == guid then return u end end
end

-- Read their gear if the game has sent it. Returns true once saved.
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
      local iname, quality, ilvl = ns.ItemInfo(link)
      if iname then info[slot] = { n = ns.Clean(iname), q = quality, l = ilvl } end
    end
  end
  if count == 0 then return false end
  local old = ns.db.members[name]
  if old and old.addon then return true end
  ns.db.members[name] = {
    name = name, class = classFile, className = className, race = (UnitRace(unit)), sex = (UnitSex and UnitSex(unit)), level = UnitLevel(unit),
    gear = gear, gearInfo = info, profs = {}, t = time(), source = "inspect", inspectedBy = ns.Me(),
  }
  I.status[name] = nil
  ns.Log("inspect", "saved " .. count .. " items for " .. name)
  if ns.RefreshWindow then ns.RefreshWindow() end
  return true
end

local function LetGo()
  -- Let go of the inspect only if you didn't open someone's inspect window yourself meanwhile.
  if ClearInspectPlayer and not (InspectFrame and InspectFrame.IsShown and InspectFrame:IsShown()) then ClearInspectPlayer() end
end

-- After asking, keep checking for a few seconds: some game versions never send the
-- "ready" signal, but the gear still shows up.
local function Check(p, final)
  if pending ~= p then return end
  local unit = UnitFor(p.guid, p.unit)
  if unit and Save(unit, p.name) then pending = nil; LetGo(); return end
  if final then
    pending = nil
    LetGo()
    if not unit then Note(p.name, "They moved out of reach before their gear arrived. Trying again in 30 seconds.")
    elseif p.ready then Note(p.name, "The game answered but sent no gear. Trying again in 30 seconds.")
    else Note(p.name, "Asked the game for their gear, but nothing came back. Trying again in 30 seconds.") end
  end
end

I.StartChecks = function(p)
  local function Run(final)
    local ok, err = pcall(Check, p, final)
    if not ok then
      if pending == p then pending = nil end
      Note(p.name, "Add-on error while reading their gear: " .. tostring(err))
    end
  end
  for _, t in ipairs({ 0.5, 1, 1.5, 2.5, 3.5 }) do ns.After(t, function() Run(false) end) end
  ns.After(5, function() Run(true) end)
end

-- If the game blocks add-ons from inspecting, say so instead of failing quietly.
local function Blocked(addon, fn)
  if pending and (addon == "LastWatch-Guild" or addon == nil) and (not fn or tostring(fn):find("Inspect")) then
    Note(pending.name, "The game blocked the add-on from inspecting (" .. tostring(fn or "?") .. ").")
  end
end
ns.On("ADDON_ACTION_BLOCKED", Blocked)
ns.On("ADDON_ACTION_FORBIDDEN", Blocked)

ns.On("INSPECT_READY", function(guid)
  if not pending or (guid and guid ~= pending.guid) then return end
  pending.ready = true
  Check(pending)
end)

ns.OnReady(function()
  C_Timer.NewTicker(6, function()
    local ok, err = pcall(I.Look)
    if not ok then I.status._error = { t = GetTime(), text = "Add-on error while looking for people to inspect: " .. tostring(err) } end
  end)
end)
-- Sheets saved from the wrong person before 1.30.0: a higher level than the guildie has ever been, or another class. They're looked at again
-- the next time they're near.
function I.DropWrong()
  local n = 0
  for i = 1, GetNumGuildMembers() do
    local name, _, _, level, _, _, _, _, _, _, class = GetGuildRosterInfo(i)
    name = ns.Short(name)
    local r = name and ns.db.members[name]
    if r and r.source == "inspect" and ((r.level or 0) > (level or 100) or (r.class and class and r.class ~= class)) then
      ns.db.members[name] = nil; n = n + 1
      ns.Log("inspect", "threw out the sheet saved for " .. name .. ": level " .. tostring(r.level) .. ", but they're " .. tostring(level))
    end
  end
  return n
end
ns.OnReady(function() ns.After(20, function() if IsInGuild() then ns.Safe("inspect tidy", I.DropWrong) end end) end)
ns.On("PLAYER_TARGET_CHANGED", function() ns.Debounce("inspect", 1, function() pcall(I.Look) end) end)
ns.On("UPDATE_MOUSEOVER_UNIT", function() ns.Debounce("inspect", 1, function() pcall(I.Look) end) end)
ns.On("GROUP_ROSTER_UPDATE", function() ns.Debounce("inspect", 2, function() pcall(I.Look) end) end)

-- If we inspected someone before learning our own full name, fix the "seen by" name.
ns.OnRename(function(old, new)
  for _, r in pairs(ns.db.members) do
    if r.inspectedBy == old then r.inspectedBy = new end
  end
end)

---------------------------------------------------------------------------
-- 1.23.0: race and gender for everyone on the roster, for the website's stand-in pictures.
-- Two ways, both silent: the roster gives each member's ID and the game turns that into a race and
-- gender for anyone it has seen lately, and anyone standing nearby can simply be looked at.
-- Kept apart from people's own saved sheets, so nothing a member sent about themselves is changed.
---------------------------------------------------------------------------
local K = { found = 0, noId = 0, unseen = 0, known = 0, total = 0 }
ns.Looks = K
local FRESH = 7 * 86400        -- look someone up again after a week (barber shops exist)
local lastRead = 0
local seenUnit = {}            -- IDs already looked at this session

-- WoW Forever can hand add-ons "secret" values in some places. Treat those as unknown.
local function Plain(v)
  if issecretvalue and issecretvalue(v) then return nil end
  return v
end

local function Store() ns.db.looks = ns.db.looks or {}; return ns.db.looks end

local function Keep(name, race, sex)
  race, sex = Plain(race), Plain(sex)
  if type(name) ~= "string" or type(race) ~= "string" or race == "" or (sex ~= 2 and sex ~= 3) then return false end
  local db, old = Store(), Store()[name]
  if not old or old.race ~= race or old.sex ~= sex then K.found = K.found + 1 end
  db[name] = { race = ns.Clean(race), sex = sex, t = time() }
  return true
end

-- What we know about someone: their own sheet first, then what the game told us.
function K.For(name)
  local r, l = ns.db.members[name], Store()[name]
  return (r and r.race) or (l and l.race), (r and (r.sex == 2 or r.sex == 3) and r.sex) or (l and l.sex)
end

function K.ReadRoster()
  if not IsInGuild() or (InCombatLockdown and InCombatLockdown()) then return end
  local n = GetNumGuildMembers() or 0
  if n == 0 then return end
  lastRead = GetTime()
  local before, db = K.found, Store()
  local noId, unseen, known = 0, 0, 0
  for i = 1, n do
    local name, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, guid = GetGuildRosterInfo(i)
    name = ns.Short(Plain(name))
    if name then
      local l = db[name]
      if not l or time() - (l.t or 0) > FRESH then
        guid = Plain(guid)
        if type(guid) ~= "string" or guid == "" then noId = noId + 1
        else
          -- class, CLASS, race (as shown), RACE, gender, name, realm. Empty until the game has seen them;
          -- asking makes it fetch them, so the next pass gets more.
          local ok, _, _, race, _, sex = pcall(GetPlayerInfoByGUID, guid)
          if not (ok and Keep(name, race, sex)) then unseen = unseen + 1 end
        end
      end
      local race, sex = K.For(name)
      if race and sex then known = known + 1 end
    end
  end
  local changed = known ~= K.known or noId ~= K.noId or n ~= K.total
  K.noId, K.unseen, K.known, K.total = noId, unseen, known, n
  if changed or K.found ~= before then
    ns.Log("looks", ("race and gender known for %d of %d guildies (%d new, %d without an ID, %d the game hasn't seen yet)")
      :format(known, n, K.found - before, noId, unseen))
  end
end

function K.LookAround()
  if not IsInGuild() or (InCombatLockdown and InCombatLockdown()) or not UnitSex then return end
  for _, unit in ipairs(UNITS) do
    if UnitExists(unit) and UnitIsPlayer(unit) then
      local guid = Plain(UnitGUID(unit))
      if guid and not seenUnit[guid] and (not UnitIsInMyGuild or UnitIsInMyGuild(unit)) then
        seenUnit[guid] = true
        local name = FullName(unit)
        if name then Keep(name, (UnitRace(unit)), UnitSex(unit)) end
      end
    end
  end
end

ns.On("GUILD_ROSTER_UPDATE", function()
  if GetTime() - lastRead > 30 then ns.Debounce("looks", 3, K.ReadRoster) end
end)
ns.OnReady(function()
  for _, t in ipairs({ 15, 30 }) do ns.After(t, K.ReadRoster) end
  C_Timer.NewTicker(10, function()
    if ns.Safe then ns.Safe("looks", K.LookAround) else pcall(K.LookAround) end
    if K.known < K.total and GetTime() - lastRead > 120 then if ns.Safe then ns.Safe("looks", K.ReadRoster) else pcall(K.ReadRoster) end end
  end)
end)
