-- Last Watch: your own character. Level, gear, professions and every recipe you know.
-- Recipes are read whenever you open a profession window, so open each one once after installing.

local _, ns = ...
local P = {}
ns.Profile = P

-- Professions we track (the guild plays in English).
local PROFESSIONS = {
  Alchemy = true, Blacksmithing = true, Enchanting = true, Engineering = true, Herbalism = true,
  Leatherworking = true, Mining = true, Skinning = true, Tailoring = true, Jewelcrafting = true,
  Inscription = true, Cooking = true, ["First Aid"] = true, Fishing = true, Lockpicking = true,
}
P.PROFESSIONS = PROFESSIONS

local lastSignature

function P.Mine()
  local me = ns.Me()
  local r = ns.db.members[me]
  if not r then r = { name = me }; ns.db.members[me] = r end
  r.profs = r.profs or {}
  return r
end

local function ItemId(link)
  return link and tonumber(link:match("item:(%d+)")) or nil
end

-- The parts of a record that matter, without the timestamps, so we can tell when something really changed.
local function Signature(r)
  local copy = {}
  for k, v in pairs(r) do
    if k ~= "t" and k ~= "seen" and k ~= "addon" and k ~= "via" then copy[k] = v end
  end
  return ns.Serialize.Encode(copy)
end

function P.Touch()
  local r = P.Mine()
  local sig = Signature(r)
  if sig == lastSignature then return end
  local first = lastSignature == nil
  lastSignature = sig
  if first and r.t then return end   -- first look after logging in, nothing new
  r.t = time()
  ns.Debug("your character data changed")
  if ns.Sync and ns.Sync.MineChanged then ns.Sync.MineChanged() end
end

---------------------------------------------------------------------------
-- Level, class, race, gear
---------------------------------------------------------------------------
function P.UpdateBasics()
  local r = P.Mine()
  local className, classFile = UnitClass("player")
  local raceName = UnitRace("player")
  r.class, r.className, r.race = classFile, className, raceName
  r.level = UnitLevel("player")
  r.addon = ns.VERSION
  local gear = {}
  for slot = 1, 19 do
    local link = GetInventoryItemLink("player", slot)
    local id = ItemId(link)
    if id then
      local enchant = tonumber(link:match("item:%d+:(%d+)")) or 0
      gear[slot] = enchant > 0 and (id .. ":" .. enchant) or tostring(id)
    end
  end
  r.gear = gear
end

---------------------------------------------------------------------------
-- Profession skill levels (works without opening any window)
---------------------------------------------------------------------------
local function ReadSkillLevels()
  local found = {}
  if GetProfessions and GetProfessionInfo then
    local list = { GetProfessions() }
    for i = 1, 6 do
      local index = list[i]
      if index then
        local name, _, skill, max = GetProfessionInfo(index)
        if name and PROFESSIONS[name] then found[name] = { skill = skill, max = max } end
      end
    end
    if next(found) then return found end
  end
  if GetNumSkillLines and GetSkillLineInfo then
    for i = 1, GetNumSkillLines() do
      local name, isHeader, _, skill, _, _, max = GetSkillLineInfo(i)
      if name and not isHeader and PROFESSIONS[name] then found[name] = { skill = skill, max = max } end
    end
  end
  return found
end

function P.UpdateSkills()
  local found = ReadSkillLevels()
  if not next(found) then return end   -- the game didn't answer; keep what we had
  local profs = P.Mine().profs
  for name, s in pairs(found) do
    local p = profs[name] or { recipes = {} }
    p.skill, p.max = s.skill, s.max
    profs[name] = p
  end
  for name in pairs(profs) do
    if not found[name] then profs[name] = nil end   -- profession was dropped
  end
end

---------------------------------------------------------------------------
-- Recipes: read from the open profession window
---------------------------------------------------------------------------
local function Store(profName, skill, max, recipes)
  if not profName or not PROFESSIONS[profName] then return end
  local profs = P.Mine().profs
  local p = profs[profName] or { recipes = {} }
  p.recipes = p.recipes or {}
  if skill and skill > 0 then p.skill = skill end
  if max and max > 0 then p.max = max end
  local added = 0
  for name, item in pairs(recipes) do
    if p.recipes[name] == nil then added = added + 1 end
    p.recipes[name] = item
  end
  p.scanned = time()
  profs[profName] = p
  return added
end

-- Newer game client (C_TradeSkillUI)
local function ScanModern()
  local T = C_TradeSkillUI
  if not (T and T.GetAllRecipeIDs and T.GetRecipeInfo) then return false end
  if (T.IsTradeSkillLinked and T.IsTradeSkillLinked()) or (T.IsTradeSkillGuild and T.IsTradeSkillGuild())
     or (T.IsNPCCrafting and T.IsNPCCrafting()) then
    return true   -- someone else's list; not ours to record
  end
  local base = T.GetBaseProfessionInfo and T.GetBaseProfessionInfo()
  local child = T.GetChildProfessionInfo and T.GetChildProfessionInfo()
  local name = base and (base.professionName or base.parentProfessionName)
  if (not name or not PROFESSIONS[name]) and child then name = child.parentProfessionName or child.professionName end
  if not name then return true end
  local skill = (child and child.skillLevel and child.skillLevel > 0 and child.skillLevel) or (base and base.skillLevel)
  local max = (child and child.maxSkillLevel and child.maxSkillLevel > 0 and child.maxSkillLevel) or (base and base.maxSkillLevel)
  local recipes, count = {}, 0
  for _, id in ipairs(T.GetAllRecipeIDs() or {}) do
    local info = T.GetRecipeInfo(id)
    if info and info.learned and info.name then
      local item = 0
      if T.GetRecipeOutputItemData then
        local ok, out = pcall(T.GetRecipeOutputItemData, id)
        if ok and type(out) == "table" and out.itemID then item = out.itemID end
      end
      if item == 0 and T.GetRecipeItemLink then
        local ok, link = pcall(T.GetRecipeItemLink, id)
        if ok then item = ItemId(link) or 0 end
      end
      recipes[ns.Clean(info.name)] = item
      count = count + 1
    end
  end
  if count > 0 then Store(name, skill, max, recipes) end
  return true
end

-- Classic-style profession window (GetTradeSkillInfo)
local function ScanClassic()
  if not (GetNumTradeSkills and GetTradeSkillInfo and GetTradeSkillLine) then return false end
  if IsTradeSkillLinked and IsTradeSkillLinked() then return true end
  local name, skill, max = GetTradeSkillLine()
  if not name or name == "UNKNOWN" then return true end
  local recipes, count = {}, 0
  for i = 1, GetNumTradeSkills() do
    local rName, kind = GetTradeSkillInfo(i)
    if rName and kind ~= "header" and kind ~= "subheader" then
      recipes[ns.Clean(rName)] = (GetTradeSkillItemLink and ItemId(GetTradeSkillItemLink(i))) or 0
      count = count + 1
    end
  end
  if count > 0 then Store(name, skill, max, recipes) end
  return true
end

-- Classic Enchanting window (GetCraftInfo)
local function ScanCraft()
  if not (GetNumCrafts and GetCraftInfo) then return end
  local name, skill, max
  if GetCraftDisplaySkillLine then name, skill, max = GetCraftDisplaySkillLine() end
  if not name or not PROFESSIONS[name] then return end   -- skips Beast Training
  local recipes, count = {}, 0
  for i = 1, GetNumCrafts() do
    local rName, _, kind = GetCraftInfo(i)
    if rName and kind ~= "header" then
      recipes[ns.Clean(rName)] = (GetCraftItemLink and ItemId(GetCraftItemLink(i))) or 0
      count = count + 1
    end
  end
  if count > 0 then Store(name, skill, max, recipes) end
end

function P.ScanTradeSkill()
  if not ScanModern() then ScanClassic() end
  P.Touch()
end

function P.ScanCraft()
  ScanCraft()
  P.Touch()
end

function P.UpdateAll()
  P.UpdateBasics()
  P.UpdateSkills()
  P.Touch()
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------
ns.OnReady(function()
  P.UpdateBasics(); P.UpdateSkills(); P.Touch()   -- quiet first look
  ns.After(5, P.UpdateAll)                          -- the game fills some of this in late
end)

ns.On("PLAYER_LEVEL_UP", function() ns.After(1, P.UpdateAll) end)
ns.On("PLAYER_EQUIPMENT_CHANGED", function() ns.Debounce("gear", 3, P.UpdateAll) end)
ns.On("SKILL_LINES_CHANGED", function() ns.Debounce("skills", 3, P.UpdateAll) end)
for _, e in ipairs({ "TRADE_SKILL_SHOW", "TRADE_SKILL_UPDATE", "TRADE_SKILL_LIST_UPDATE", "TRADE_SKILL_DATA_SOURCE_CHANGED" }) do
  ns.On(e, function() ns.Debounce("tradeskill", 0.8, P.ScanTradeSkill) end)
end
for _, e in ipairs({ "CRAFT_SHOW", "CRAFT_UPDATE" }) do
  ns.On(e, function() ns.Debounce("craft", 0.8, P.ScanCraft) end)
end

ns.Command("scan", "re-read your level, gear and professions now", function()
  P.UpdateAll()
  local n = 0
  for _ in pairs(P.Mine().profs) do n = n + 1 end
  ns.Print("updated. " .. n .. " professions on this character. Open each profession window once so its recipes are saved.")
end)
