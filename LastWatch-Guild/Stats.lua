-- Last Watch: your stats, counted from the day the add-on is installed (a few come from the game's own
-- lifetime totals). Every stat has its own source and fails on its own: if WoW Forever blocks something
-- (the combat log, map position), that stat stays at what it was and the debugger says why.
-- Stats ride along with your character data to officers' add-ons and on to the website.

local _, ns = ...
local St = {}
ns.Stats = St

local function S()
  local r = ns.Profile.Mine()
  r.stats = r.stats or { since = time() }
  local s = r.stats
  s.mobTypes = s.mobTypes or {}
  s.deaths = s.deaths or {}
  s.miles = s.miles or {}
  return s
end
local function Add(key, n) local s = S(); s[key] = (s[key] or 0) + (n or 1); St.dirty = true end
local function AddIn(tbl, key, n) local s = S(); s[tbl][key] = (s[tbl][key] or 0) + (n or 1); St.dirty = true end

St.sources = {}   -- which ways of counting are working, for the debugger
local function Source(name, ok, why) St.sources[name] = ok and "working" or ("off: " .. tostring(why)); ns.Log("stats", name .. " " .. St.sources[name]) end

local me = function() return UnitGUID("player") end

---------------------------------------------------------------------------
-- Combat log: killing blows, mob types, critters, and what killed you
---------------------------------------------------------------------------
local lastHit = { t = 0 }      -- the last thing that hurt you
local ENV = { FALLING = "falling", Falling = "falling", DROWNING = "drowning", Drowning = "drowning",
              LAVA = "lava", Lava = "lava", FIRE = "fire", Fire = "fire", SLIME = "slime", Slime = "slime",
              FATIGUE = "fatigue", Fatigue = "fatigue" }

local function KindOf(guid) if type(guid) ~= "string" then return nil end return guid:match("^(%a+)%-") end

local function MobType(guid)
  for _, u in ipairs({ "target", "mouseover", "focus" }) do
    if UnitGUID(u) == guid then return UnitCreatureType(u) end
  end
  for i = 1, 40 do
    local u = "nameplate" .. i
    if UnitExists(u) and UnitGUID(u) == guid then return UnitCreatureType(u) end
  end
end

local function OnCombatLog()
  local info = CombatLogGetCurrentEventInfo and { CombatLogGetCurrentEventInfo() }
  if not info and C_CombatLog and C_CombatLog.GetCurrentEventInfo then info = { C_CombatLog.GetCurrentEventInfo() } end
  if not info then return end
  local _, sub, _, srcGUID, _, _, _, dstGUID = info[1], info[2], info[3], info[4], info[5], info[6], info[7], info[8]
  if issecretvalue and (issecretvalue(sub) or issecretvalue(srcGUID) or issecretvalue(dstGUID)) then return end
  local player = me()
  if sub == "PARTY_KILL" and srcGUID == player then
    local kind = KindOf(dstGUID)
    if kind == "Player" then Add("pkills")
    else
      local t = MobType(dstGUID)
      if t == "Critter" then Add("critters") else Add("mobKills"); if t then AddIn("mobTypes", t) end end
    end
  elseif dstGUID == player then
    if sub == "ENVIRONMENTAL_DAMAGE" then
      lastHit = { t = GetTime(), cause = ENV[info[12]] or "other" }
    elseif sub == "SWING_DAMAGE" or sub == "SPELL_DAMAGE" or sub == "RANGE_DAMAGE" or sub == "SPELL_PERIODIC_DAMAGE" then
      lastHit = { t = GetTime(), cause = (KindOf(srcGUID) == "Player") and "players" or "mobs" }
    end
  end
end

---------------------------------------------------------------------------
-- Backups when the combat log is blocked: XP messages for kills, clues at the moment of death
---------------------------------------------------------------------------
local clogWorks = false
local falling, fellAt = false, 0

local function BreathRunning()
  if not GetMirrorTimerInfo then return false end
  for i = 1, 3 do
    local timer, _, _, scale, paused = GetMirrorTimerInfo(i)
    if timer == "BREATH" and paused == 0 and scale and scale < 0 then return true end
  end
  return false
end

local function OnDeath()
  local cause
  if lastHit.cause and GetTime() - lastHit.t < 10 then cause = lastHit.cause
  elseif BreathRunning() then cause = "drowning"
  elseif GetTime() - fellAt < 4 then cause = "falling"
  elseif UnitExists("target") and UnitIsPlayer("target") and UnitIsEnemy("player", "target") then cause = "players"
  elseif InCombatLockdown() then cause = "mobs"
  else cause = "other" end
  AddIn("deaths", cause)
  Add("deathsTotal")
  St.dead = true
  ns.Log("stats", "died: " .. cause)
end

---------------------------------------------------------------------------
-- Travel: miles on foot, mounted and on flight paths (not in dungeons; teleports ignored)
---------------------------------------------------------------------------
local lastPos, onTaxi = nil, false
local function Travel()
  if IsFalling and IsFalling() then falling = true; fellAt = GetTime() elseif falling then falling = false end
  local taxi = UnitOnTaxi and UnitOnTaxi("player")
  if taxi and not onTaxi then Add("flights") end
  onTaxi = taxi
  if not UnitPosition then return end
  local y, x, _, map = UnitPosition("player")
  if not x or (issecretvalue and issecretvalue(x)) then lastPos = nil; return end
  if lastPos and lastPos.map == map then
    local d = math.sqrt((x - lastPos.x) ^ 2 + (y - lastPos.y) ^ 2)
    local dt = GetTime() - lastPos.t
    -- Anything faster than 80 yards a second is a teleport, a hearthstone or a loading screen.
    if d > 0.5 and dt > 0 and d / dt < 80 then
      local how = taxi and "flight" or ((IsMounted and IsMounted()) and "mounted" or "foot")
      AddIn("miles", how, d / 1760)
    end
  end
  lastPos = { x = x, y = y, map = map, t = GetTime() }
end

---------------------------------------------------------------------------
-- Everything else
---------------------------------------------------------------------------
local looting, lootMoney = false, 0

local function Pattern(fmt)   -- turns a game string like "%1$s has defeated %2$s in a duel" into a search pattern
  if type(fmt) ~= "string" then return nil end
  fmt = fmt:gsub("%%%d?%$?s", "\001"):gsub("%%%d?%$?d", "\002")
  fmt = fmt:gsub("[%(%)%.%+%-%*%?%[%]%^%$%%]", "%%%0")
  fmt = fmt:gsub("\001", "(.+)"):gsub("\002", "(%%d+)")
  return "^" .. fmt .. "$"
end
St.Pattern = Pattern

local function IsPotion(itemID)
  if not itemID then return false end
  local classID, subID
  if C_Item and C_Item.GetItemInfoInstant then local _, _, _, _, _, c, sc = C_Item.GetItemInfoInstant(itemID); classID, subID = c, sc
  elseif GetItemInfoInstant then local _, _, _, _, _, c, sc = GetItemInfoInstant(itemID); classID, subID = c, sc end
  if classID == 0 and subID == 1 then return true end   -- Consumable: Potion
  local name = ns.ItemInfo(itemID)
  return type(name) == "string" and name:find("Potion") ~= nil
end

local function UsedItem(itemID) if IsPotion(itemID) then Add("potions") end end

function St.Refresh()
  local s = S()
  -- Lifetime numbers the game keeps itself.
  if GetPVPLifetimeStats then
    local hk = GetPVPLifetimeStats()
    if type(hk) == "number" then s.hk = hk end
  end
  local done
  if C_QuestLog and C_QuestLog.GetAllCompletedQuestIDs then local ids = C_QuestLog.GetAllCompletedQuestIDs(); done = ids and #ids
  elseif GetQuestsCompleted then local n = 0; for _ in pairs(GetQuestsCompleted() or {}) do n = n + 1 end; done = n end
  if done then s.quests = done end
end

-- Time played, without the game printing it in your chat. The chat windows stop listening for the
-- answer for a few seconds. We never replace any of the game's own functions (that "taints" the game's
-- code and gets add-ons blocked).
local function AskPlayed()
  if not RequestTimePlayed then return end
  local muted = {}
  for i = 1, (NUM_CHAT_WINDOWS or 10) do
    local f = _G["ChatFrame" .. i]
    if f and f.IsEventRegistered and f:IsEventRegistered("TIME_PLAYED_MSG") then f:UnregisterEvent("TIME_PLAYED_MSG"); muted[#muted + 1] = f end
  end
  RequestTimePlayed()
  ns.After(5, function() for _, f in ipairs(muted) do f:RegisterEvent("TIME_PLAYED_MSG") end end)
end

---------------------------------------------------------------------------
-- Start up
---------------------------------------------------------------------------
ns.OnReady(function()
  S()
  -- WoW Forever doesn't let add-ons read the combat log: even asking for it pops up the
  -- "blocked from an action" window. Only listen when the game has the combat log functions.
  local ok, err = false, "the game doesn't let add-ons read the combat log"
  if CombatLogGetCurrentEventInfo or (C_CombatLog and C_CombatLog.GetCurrentEventInfo) then
    local probe = CreateFrame("Frame")
    ok = pcall(probe.RegisterEvent, probe, "COMBAT_LOG_EVENT_UNFILTERED")
    if ok then
      probe:SetScript("OnEvent", function() ns.Safe("combat log", OnCombatLog) end)
      clogWorks = true
    end
  end
  Source("combat log (kills, death causes)", ok, err)
  if not ok then
    -- Backup for mob kills: the game's own "X dies, you gain N experience" message.
    ns.On("CHAT_MSG_COMBAT_XP_GAIN", function(msg) if type(msg) == "string" and msg:find(" dies") then Add("mobKills") end end)
  end
  Source("map position (miles)", UnitPosition ~= nil and UnitPosition("player") ~= nil, "no position outside instances")
  C_Timer.NewTicker(1, ns.Guard("travel", Travel))
  ns.After(20, function() St.Refresh(); AskPlayed() end)

  -- Potions: watch items used from bags and action bars.
  if C_Container and C_Container.UseContainerItem then
    hooksecurefunc(C_Container, "UseContainerItem", function(bag, slot)
      ns.Safe("potion", function() local i = C_Container.GetContainerItemInfo(bag, slot); UsedItem(i and i.itemID) end)
    end)
  elseif UseContainerItem then
    hooksecurefunc("UseContainerItem", function(bag, slot)
      ns.Safe("potion", function() UsedItem(GetContainerItemID and GetContainerItemID(bag, slot)) end)
    end)
  end
  if UseAction then
    hooksecurefunc("UseAction", function(slot)
      ns.Safe("potion", function() local kind, id = GetActionInfo(slot); if kind == "item" then UsedItem(id) end end)
    end)
  end
  -- Jumps.
  if JumpOrAscendStart then hooksecurefunc("JumpOrAscendStart", function() if not IsFalling() then Add("jumps") end end) end

  -- Share stats with officers every 15 minutes if they've changed (they change too often to send each time).
  C_Timer.NewTicker(900, ns.Guard("stats share", function()
    if St.dirty then St.dirty = false; ns.Profile.Mine().t = time(); if ns.Sync then ns.Sync.MineChanged() end end
  end))
end)

ns.On("PLAYER_DEAD", OnDeath)
ns.On("PLAYER_UNGHOST", function() if St.dead then Add("rezzes"); St.dead = false end end)
ns.On("PLAYER_ALIVE", function() if St.dead and not UnitIsGhost("player") then Add("rezzes"); St.dead = false end end)
ns.On("QUEST_TURNED_IN", function() ns.After(2, St.Refresh) end)
ns.On("PLAYER_PVP_KILLS_CHANGED", function() St.Refresh() end)
ns.On("TIME_PLAYED_MSG", function(total) if type(total) == "number" then S().played = total; Source("time played", true) end end)
ns.On("LOOT_OPENED", function()
  looting, lootMoney = true, GetMoney()
  if IsFishingLoot and IsFishingLoot() then
    local n = 0
    for i = 1, (GetNumLootItems() or 0) do if not (LootSlotHasItem and not LootSlotHasItem(i)) then n = n + 1 end end
    Add("fish", math.max(1, n))
  end
end)
ns.On("PLAYER_MONEY", function()
  if not looting then return end
  local now = GetMoney()
  if now > lootMoney then Add("gold", now - lootMoney) end
  lootMoney = now
end)
ns.On("LOOT_CLOSED", function() ns.After(0.5, function() looting = false end) end)
ns.On("UNIT_SPELLCAST_SUCCEEDED", function(unit, _, spellID)
  if unit == "player" and (spellID == 8690 or spellID == 556) then Add(spellID == 8690 and "hearths" or "recalls") end
end)
ns.On("ENCOUNTER_END", function(_, _, _, _, success)
  if success ~= 1 and success ~= true then return end
  local _, kind = IsInInstance()
  if kind == "raid" then Add("raidBosses") elseif kind == "party" then Add("dungeonBosses") end
end)
-- In these messages %1$s is the winner and %2$s the loser, but some languages put the loser first.
local function DuelPattern(fmt)
  local pat = Pattern(fmt)
  if not pat then return nil end
  local p1, p2 = fmt:find("%1$s", 1, true), fmt:find("%2$s", 1, true)
  return { pat = pat, swap = (p1 and p2 and p2 < p1) or false }
end
local DUELS = { DuelPattern(DUEL_WINNER_KNOCKOUT) or false, DuelPattern(DUEL_WINNER_RETREAT) or false }
ns.On("CHAT_MSG_SYSTEM", function(msg)
  if type(msg) ~= "string" or (issecretvalue and issecretvalue(msg)) then return end -- 1.17.6: secret lines in 1.60.1
  for _, dp in ipairs(DUELS) do
    if dp then
      local a, b = msg:match(dp.pat)
      if a and dp.swap then a, b = b, a end
      if a then
        local mine = ns.Short(UnitName("player"))
        if a == mine or (ns.Me() and a == ns.Me()) then Add("duelsWon") elseif b == mine or (ns.Me() and b == ns.Me()) then Add("duelsLost") end
        return
      end
    end
  end
end)

---------------------------------------------------------------------------
-- Showing them: one list used by the window, the export and the website
---------------------------------------------------------------------------
local function Miles(n) return string.format("%.1f", n or 0) end
local function Played(sec)
  if not sec then return nil end
  local d, h, m = math.floor(sec / 86400), math.floor(sec % 86400 / 3600), math.floor(sec % 3600 / 60)
  if d > 0 then return d .. "d " .. h .. "h" end
  return h .. "h " .. string.format("%02d", m) .. "m"
end
local function Gold(c)
  if not c or c == 0 then return "0g" end
  return math.floor(c / 10000) .. "g " .. math.floor(c % 10000 / 100) .. "s"
end

-- { group, label, value } rows, in a sensible order.
function St.Rows(s)
  if type(s) ~= "table" then return {} end
  local rows = {}
  local function R(group, label, value) if value ~= nil and value ~= 0 and value ~= "0.0" then rows[#rows + 1] = { group = group, label = label, value = value } end end
  R("Kills", "Mobs killed", s.mobKills)
  local types = {}
  for t, n in pairs(s.mobTypes or {}) do types[#types + 1] = { t = t, n = n } end
  table.sort(types, function(a, b) return a.n > b.n end)
  for i = 1, math.min(#types, 4) do R("Kills", types[i].t .. "s", types[i].n) end
  R("Kills", "Critters", s.critters)
  R("Kills", "Players (killing blows)", s.pkills)
  R("PvP", "Honorable kills (lifetime)", s.hk)
  R("PvP", "Duels won", s.duelsWon)
  R("PvP", "Duels lost", s.duelsLost)
  R("Deaths", "Deaths", s.deathsTotal)
  local d = s.deaths or {}
  R("Deaths", "To players", d.players); R("Deaths", "To mobs", d.mobs); R("Deaths", "Falling", d.falling)
  R("Deaths", "Drowning", d.drowning); R("Deaths", "Lava", d.lava); R("Deaths", "Fire", d.fire)
  R("Travel", "Miles on foot", s.miles and s.miles.foot and Miles(s.miles.foot))
  R("Travel", "Miles mounted", s.miles and s.miles.mounted and Miles(s.miles.mounted))
  R("Travel", "Miles by flight path", s.miles and s.miles.flight and Miles(s.miles.flight))
  R("Travel", "Flight paths taken", s.flights)
  R("Travel", "Hearthstones", s.hearths)
  R("Life", "Time played", Played(s.played))
  R("Life", "Played with the add-on", s.addonPlayed and s.addonPlayed >= 60 and Played(s.addonPlayed) or nil)
  R("Life", "Quests completed (lifetime)", s.quests)
  R("Life", "Gold looted", s.gold and Gold(s.gold))
  R("Life", "Potions drunk", s.potions)
  R("Life", "Fish caught", s.fish)
  R("Life", "Jumps", s.jumps)
  R("Life", "Times resurrected", s.rezzes)
  R("Life", "Dungeon bosses", s.dungeonBosses)
  R("Life", "Raid bosses", s.raidBosses)
  if ns.GameStats then for _, g in ipairs(ns.GameStats.GoldRows(s)) do rows[#rows + 1] = g end end
  R("Loot", "Epics won", s.epicWins)
  R("Loot", "Latest epic", s.lastEpic)
  R("Loot", "Fully epicked out", s.fullEpic and date("%b %d, %Y", s.fullEpic) or nil)
  return rows
end

---------------------------------------------------------------------------
-- Comparing with other members by hours played with the add-on.
-- Each character keeps a snapshot of what it had done at set points (every hour for the first day,
-- then less often), so "what had they done after 1 hour?" can be answered even after 50 hours.
---------------------------------------------------------------------------
local COMPARE = {
  { key = "levels", label = "Levels gained" },
  { key = "mobKills", label = "Mobs killed" },
  { key = "pkills", label = "Players killed" },
  { key = "hk", label = "Honorable kills" },
  { key = "quests", label = "Quests completed" },
  { key = "deathsTotal", label = "Deaths" },
  { key = "miles", label = "Miles traveled", decimals = 1 },
  { key = "gold", label = "Gold looted", gold = true },
  { key = "dungeonBosses", label = "Dungeon bosses" },
  { key = "fish", label = "Fish caught" },
  { key = "potions", label = "Potions drunk" },
  { key = "flights", label = "Flight paths" },
  { key = "jumps", label = "Jumps" },
}
St.COMPARE = COMPARE

-- The numbers we compare, counted from the day the add-on was installed.
function St.Now(r)
  local s = r and r.stats
  if not s then return {} end
  local miles = 0
  for _, m in pairs(s.miles or {}) do miles = miles + m end
  return {
    levels = math.max(0, (r.level or 0) - (s.levelStart or r.level or 0)),
    mobKills = s.mobKills or 0, pkills = s.pkills or 0,
    hk = math.max(0, (s.hk or 0) - (s.hkStart or s.hk or 0)),
    quests = math.max(0, (s.quests or 0) - (s.questsStart or s.quests or 0)),
    deathsTotal = s.deathsTotal or 0, miles = miles, gold = s.gold or 0, dungeonBosses = s.dungeonBosses or 0,
    fish = s.fish or 0, potions = s.potions or 0, flights = s.flights or 0, jumps = s.jumps or 0,
  }
end

-- Hours at which a snapshot is saved.
local MARKS = {}
for h = 1, 24 do MARKS[#MARKS + 1] = h end
for h = 30, 100, 5 do MARKS[#MARKS + 1] = h end
for h = 125, 1000, 25 do MARKS[#MARKS + 1] = h end

function St.Hours(r) return ((r and r.stats and r.stats.addonPlayed) or 0) / 3600 end

local lastTick
local function PlayClock()
  local now = GetTime()
  if lastTick then
    local dt = now - lastTick
    if dt > 0 and dt < 10 then   -- a long gap means a loading screen or the game was paused
      local r = ns.Profile.Mine()
      local s = S()
      local before = (s.addonPlayed or 0) / 3600
      s.addonPlayed = (s.addonPlayed or 0) + dt
      local after = s.addonPlayed / 3600
      for _, h in ipairs(MARKS) do
        if before < h and after >= h then
          s.snaps = s.snaps or {}
          s.snaps[#s.snaps + 1] = { h = h, v = St.Now(r) }
          ns.Log("stats", "snapshot at " .. h .. " hours with the add-on")
          St.dirty = true
        end
      end
    end
  end
  lastTick = now
end

-- Starting points for "since install", set once.
ns.OnReady(function()
  ns.After(25, function()
    local r, s = ns.Profile.Mine(), S()
    if not s.levelStart then s.levelStart = r.level end
    if not s.hkStart and s.hk then s.hkStart = s.hk end
    if not s.questsStart and s.quests then s.questsStart = s.quests end
  end)
  C_Timer.NewTicker(1, ns.Guard("play clock", PlayClock))
end)

-- What a character had done after `hours` with the add-on. Returns values and whether they've reached it.
function St.At(r, hours)
  local now, played = St.Now(r), St.Hours(r)
  if hours >= played then return now, false end
  local snaps = (r.stats and r.stats.snaps) or {}
  local prev = { h = 0, v = {} }
  local nextS = { h = played, v = now }
  for _, sn in ipairs(snaps) do
    if sn.h <= hours then prev = sn elseif sn.h < nextS.h then nextS = sn; break end
  end
  local out, span = {}, (nextS.h - prev.h)
  local f = span > 0 and (hours - prev.h) / span or 1
  for _, c in ipairs(COMPARE) do
    local a, b = prev.v[c.key] or 0, nextS.v[c.key] or 0
    out[c.key] = a + (b - a) * f
  end
  return out, true
end

function St.Format(c, v)
  v = v or 0
  if c.gold then return math.floor(v / 10000) .. "g " .. math.floor(v % 10000 / 100) .. "s" end
  if c.decimals then return string.format("%." .. c.decimals .. "f", v) end
  return tostring(math.floor(v + 0.5))
end

---------------------------------------------------------------------------
-- Epics: what you already owned when you installed, epics you win after that,
-- and the day every slot turns purple. Announcements use these for the cheers.
---------------------------------------------------------------------------
local NON_GEAR = { [""] = true, INVTYPE_BAG = true, INVTYPE_QUIVER = true, INVTYPE_AMMO = true, INVTYPE_NON_EQUIP = true,
                   INVTYPE_NON_EQUIP_IGNORE = true, INVTYPE_BODY = true, INVTYPE_TABARD = true }

local function GearInfo(item)
  local equipLoc
  if C_Item and C_Item.GetItemInfoInstant then equipLoc = select(4, C_Item.GetItemInfoInstant(item))
  elseif GetItemInfoInstant then equipLoc = select(4, GetItemInfoInstant(item)) end
  local _, quality = ns.ItemInfo(item)
  return quality, equipLoc
end
local function IsEpicGear(item)
  local q, loc = GearInfo(item)
  return q and q >= 4 and loc and not NON_GEAR[loc]
end

local function CountOwnedEpics()
  local n = 0
  for slot = 1, 19 do local link = GetInventoryItemLink("player", slot); if link and IsEpicGear(link) then n = n + 1 end end
  if C_Container and C_Container.GetContainerNumSlots then
    for bag = 0, 4 do
      for slot = 1, (C_Container.GetContainerNumSlots(bag) or 0) do
        local i = C_Container.GetContainerItemInfo(bag, slot)
        if i and i.hyperlink and IsEpicGear(i.hyperlink) then n = n + 1 end
      end
    end
  end
  return n
end

-- Every armor, jewelry and weapon slot purple. A two-hander covers the off hand; ranged counts for hunters only.
local REQUIRED = { 1, 2, 3, 15, 5, 9, 10, 6, 7, 8, 11, 12, 13, 14, 16, 17 }
local function FullyEpic()
  local _, class = UnitClass("player")
  local main = GetInventoryItemLink("player", 16)
  local twoHand = main and select(2, GearInfo(main)) == "INVTYPE_2HWEAPON"
  for _, slot in ipairs(REQUIRED) do
    if not (slot == 17 and twoHand) then
      local link = GetInventoryItemLink("player", slot)
      if not link then return false end
      local q = GearInfo(link)
      if not q then return nil end          -- not loaded yet; check again later
      if q < 4 then return false end
    end
  end
  if class == "HUNTER" then
    local link = GetInventoryItemLink("player", 18)
    local q = link and GearInfo(link)
    if not q or q < 4 then return false end
  end
  return true
end

local function CheckFullEpic()
  local s = S()
  if s.fullEpic then return end
  if FullyEpic() then
    s.fullEpic = time(); St.dirty = true
    ns.Log("stats", "fully epicked out!")
    ns.Profile.Mine().t = time(); if ns.Sync then ns.Sync.MineChanged() end
  end
end

ns.OnReady(function()
  ns.After(30, function()
    local s = S()
    if s.epicBase == nil then s.epicBase = CountOwnedEpics(); s.epicWins = s.epicWins or 0; ns.Log("stats", "epics owned at install: " .. s.epicBase) end
    CheckFullEpic()
  end)
end)
ns.On("PLAYER_EQUIPMENT_CHANGED", function() ns.Debounce("fullepic", 4, CheckFullEpic) end)

local LOOT_SELF, LOOT_SELF_MULTI = Pattern(LOOT_ITEM_SELF), Pattern(LOOT_ITEM_SELF_MULTIPLE)
ns.On("CHAT_MSG_LOOT", function(msg)
  if type(msg) ~= "string" then return end
  local link = (LOOT_SELF and msg:match(LOOT_SELF)) or (LOOT_SELF_MULTI and msg:match(LOOT_SELF_MULTI))
  if not link then return end
  ns.After(1, function()   -- give the game a moment to load the item's details
    if IsEpicGear(link) then
      local s = S()
      s.epicWins = (s.epicWins or 0) + 1
      s.lastEpic = ns.Clean((ns.ItemInfo(link)))
      s.lastEpicAt = time()
      ns.Log("stats", "won an epic: " .. tostring(s.lastEpic))
      St.dirty = true
      ns.Profile.Mine().t = time(); if ns.Sync then ns.Sync.MineChanged() end
    end
  end)
end)
