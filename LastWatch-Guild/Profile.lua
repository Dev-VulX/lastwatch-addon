-- Last Watch: your own character. Level, gear, professions and every recipe you know.
-- Recipes are read whenever you open a profession window, so open each one once after installing.

local _, ns = ...
local IsInGuild = ns.InGuild              -- Last Watch only (Core.lua)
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
    if k ~= "t" and k ~= "seen" and k ~= "addon" and k ~= "via" and k ~= "stats" then copy[k] = v end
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
  -- 1.18.3: gender (the game's UnitSex: 2 male, 3 female) for the website's stand-in pictures
  local sex = UnitSex and UnitSex("player")
  r.sex = (sex == 2 or sex == 3) and sex or r.sex
  r.level = UnitLevel("player")
  r.addon = ns.VERSION
  r.main = P.MainFor(r.name)
  -- 1.29.0: a main lists its alts, so nobody else can say they're one of them.
  r.alts = nil
  if not r.main then
    r.alts = {}
    for _, n in ipairs(P.MyCharacters()) do if n ~= r.name and #r.alts < 30 then r.alts[#r.alts + 1] = n end end
    table.sort(r.alts)
  end
  -- Whether a main was actually picked on the My character tab (one character on the account needs no pick).
  local _, picked = P.Main()
  r.mainPicked = (picked or #P.MyCharacters() < 2) and true or false
  -- Raid readiness: Onyxia attunement (Drakefire Amulet) and fire resistance.
  local function Count(id)
    local f = (C_Item and C_Item.GetItemCount) or GetItemCount
    local ok, n = pcall(f, id, true)
    return ok and n or 0
  end
  local okR, _, fr = pcall(UnitResistance, "player", 2)
  r.ready = { ony = Count(16309) > 0, fr = (okR and tonumber(fr)) or nil,
    step = ns.Ready and ns.Ready.OnyStep and ns.Ready.OnyStep() or nil }   -- 1.15.0: Onyxia chain step
  local gear, info = {}, {}
  for slot = 1, 19 do
    local link = GetInventoryItemLink("player", slot)
    local id = ItemId(link)
    if id then
      local enchant = tonumber(link:match("item:%d+:(%d+)")) or 0
      gear[slot] = enchant > 0 and (id .. ":" .. enchant) or tostring(id)
      -- Name, quality and item level straight from the game, for the website's character sheet.
      local name, quality, ilvl = ns.ItemInfo(link)
      if name then
        info[slot] = { n = ns.Clean(name), q = quality, l = ilvl }
      else
        P.waitingForItems = true   -- the game is still loading it; we update again when it arrives
      end
    end
  end
  r.gear, r.gearInfo = gear, info
end

ns.On("GET_ITEM_INFO_RECEIVED", function()
  if P.waitingForItems then
    P.waitingForItems = false
    ns.Debounce("gearinfo", 2, P.UpdateAll)
  end
end)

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
-- Materials for one recipe: { y = how many one craft makes, r = { {id, n = count, nm = name}, ... } }
local function Mat(list, id, count, name)
  if not count or count <= 0 then return end
  if not name and id then name = ns.ItemInfo(id) end
  list[#list + 1] = { id = id, n = count, nm = name and ns.Clean(name) or nil }
end

local function Store(profName, skill, max, recipes, mats)
  if not profName or not PROFESSIONS[profName] then return end
  local profs = P.Mine().profs
  local p = profs[profName] or { recipes = {} }
  p.recipes = p.recipes or {}
  if mats then
    p.mats = p.mats or {}
    for rname, m in pairs(mats) do if m.r and #m.r > 0 then p.mats[rname] = m end end
  end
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

-- What happened the last time each profession window was read, shown on the My character tab,
-- so a problem says what went wrong instead of failing quietly.
P.scanNote = {}
local function ScanNote(prof, text)
  P.scanNote[prof or "?"] = { t = time(), text = text }
  ns.Log("recipes", tostring(prof) .. ": " .. (text or "read fine"))
end

-- "Classic Alchemy", "Alchemy (Forever)" and the like all count as Alchemy.
local function ProfName(n)
  if not n then return nil end
  if PROFESSIONS[n] then return n end
  for k in pairs(PROFESSIONS) do if n:find(k, 1, true) then return k end end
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
  ns.Log("recipes", "window open: base=" .. tostring(base and base.professionName) .. "/" .. tostring(base and base.parentProfessionName) ..
    " child=" .. tostring(child and child.professionName) .. "/" .. tostring(child and child.parentProfessionName))
  local rawName = (base and (base.professionName or base.parentProfessionName)) or (child and (child.parentProfessionName or child.professionName))
  local name = ProfName(base and base.professionName) or ProfName(base and base.parentProfessionName)
            or ProfName(child and child.parentProfessionName) or ProfName(child and child.professionName)
  if not name then ScanNote(rawName, "The game didn't say which profession this window is (it said \"" .. tostring(rawName) .. "\")."); return true end
  local skill = (child and child.skillLevel and child.skillLevel > 0 and child.skillLevel) or (base and base.skillLevel)
  local max = (child and child.maxSkillLevel and child.maxSkillLevel > 0 and child.maxSkillLevel) or (base and base.maxSkillLevel)
  local recipes, mats, count = {}, {}, 0
  local ids = T.GetAllRecipeIDs() or {}
  for _, id in ipairs(ids) do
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
      -- What it takes to make it.
      if T.GetRecipeSchematic then
        local ok, sc = pcall(T.GetRecipeSchematic, id, false)
        if ok and type(sc) == "table" then
          local m = { y = (sc.quantityMin and sc.quantityMin > 0) and sc.quantityMin or 1, r = {} }
          for _, slot in ipairs(sc.reagentSlotSchematics or {}) do
            local basic = slot.required or slot.reagentType == 1 or (Enum and Enum.CraftingReagentType and slot.reagentType == Enum.CraftingReagentType.Basic)
            local first = slot.reagents and slot.reagents[1]
            if basic and first and first.itemID then Mat(m.r, first.itemID, slot.quantityRequired) end
          end
          mats[ns.Clean(info.name)] = m
        end
      end
    end
  end
  ns.Log("recipes", name .. ": " .. #ids .. " recipe ids from the game, " .. count .. " learned")
  if count > 0 then
    Store(name, skill, max, recipes, mats)
    ScanNote(name, nil)
  elseif #ids == 0 then
    ScanNote(name, "The window opened, but the game hadn't loaded the recipe list yet. Close it and open it again.")
  else
    ScanNote(name, "The game listed " .. #ids .. " recipes but marked none as learned.")
  end
  return true
end

-- Classic-style profession window (GetTradeSkillInfo)
local function ScanClassic()
  if not (GetNumTradeSkills and GetTradeSkillInfo and GetTradeSkillLine) then return false end
  if IsTradeSkillLinked and IsTradeSkillLinked() then return true end
  local raw, skill, max = GetTradeSkillLine()
  local name = ProfName(raw)
  if not name then ScanNote(raw, "The game didn't say which profession this window is."); return true end
  local recipes, mats, count = {}, {}, 0
  for i = 1, GetNumTradeSkills() do
    local rName, kind = GetTradeSkillInfo(i)
    if rName and kind ~= "header" and kind ~= "subheader" then
      recipes[ns.Clean(rName)] = (GetTradeSkillItemLink and ItemId(GetTradeSkillItemLink(i))) or 0
      count = count + 1
      if GetTradeSkillNumReagents and GetTradeSkillReagentInfo then
        local m = { y = 1, r = {} }
        if GetTradeSkillNumMade then local lo = GetTradeSkillNumMade(i); if lo and lo > 0 then m.y = lo end end
        for j = 1, (GetTradeSkillNumReagents(i) or 0) do
          local rn, _, need = GetTradeSkillReagentInfo(i, j)
          Mat(m.r, GetTradeSkillReagentItemLink and ItemId(GetTradeSkillReagentItemLink(i, j)), need, rn)
        end
        mats[ns.Clean(rName)] = m
      end
    end
  end
  if count > 0 then Store(name, skill, max, recipes, mats); ScanNote(name, nil)
  else ScanNote(name, "The window was open but showed no recipes. Clear any search or filter in it and open it again.") end
  return true
end

-- Classic Enchanting window (GetCraftInfo)
local function ScanCraft()
  if not (GetNumCrafts and GetCraftInfo) then return end
  local name, skill, max
  if GetCraftDisplaySkillLine then name, skill, max = GetCraftDisplaySkillLine() end
  if not name or not PROFESSIONS[name] then return end   -- skips Beast Training
  local recipes, mats, count = {}, {}, 0
  for i = 1, GetNumCrafts() do
    local rName, _, kind = GetCraftInfo(i)
    if rName and kind ~= "header" then
      recipes[ns.Clean(rName)] = (GetCraftItemLink and ItemId(GetCraftItemLink(i))) or 0
      count = count + 1
      if GetCraftNumReagents and GetCraftReagentInfo then
        local m = { y = 1, r = {} }
        for j = 1, (GetCraftNumReagents(i) or 0) do
          local rn, _, need = GetCraftReagentInfo(i, j)
          Mat(m.r, GetCraftReagentItemLink and ItemId(GetCraftReagentItemLink(i, j)), need, rn)
        end
        mats[ns.Clean(rName)] = m
      end
    end
  end
  if count > 0 then Store(name, skill, max, recipes, mats) end
end

function P.ScanTradeSkill()
  local ok, err = pcall(function() if not ScanModern() then ScanClassic() end end)
  if not ok then ScanNote("_error", "Add-on error while reading a profession window: " .. tostring(err)) end
  P.Touch()
  if ns.RefreshWindow then ns.RefreshWindow() end
end

function P.ScanCraft()
  local ok, err = pcall(ScanCraft)
  if not ok then ScanNote("_error", "Add-on error while reading the Enchanting window: " .. tostring(err)) end
  P.Touch()
  if ns.RefreshWindow then ns.RefreshWindow() end
end

---------------------------------------------------------------------------
-- Mains and alts
-- Saved data is shared by every character on your WoW account, so the add-on
-- knows which characters are yours. You only pick which one is your main.
---------------------------------------------------------------------------
local function AccountChars()
  ns.db.account = ns.db.account or { chars = {} }
  ns.db.account.chars = ns.db.account.chars or {}
  return ns.db.account
end

local function NoteThisCharacter()
  local acct = AccountChars()
  local guild = ns.GuildName()
  if guild then acct.chars[ns.Me()] = guild
  elseif IsInGuild() then acct.chars[ns.Me()] = acct.chars[ns.Me()] or true   -- guild name not loaded yet
  else acct.chars[ns.Me()] = nil end
end

-- Your characters in Last Watch on this account, highest level first.
function P.MyCharacters()
  local acct, list = AccountChars(), {}
  for name, g in pairs(acct.chars) do
    if g == true or g == ns.GUILD then list[#list + 1] = name end
  end
  table.sort(list, function(a, b)
    local la = ns.db.members[a] and ns.db.members[a].level or 0
    local lb = ns.db.members[b] and ns.db.members[b].level or 0
    if la ~= lb then return la > lb end
    return a < b
  end)
  return list
end

function P.IsMine(name)
  local g = AccountChars().chars[name]
  return g == true or (g ~= nil and g == ns.GUILD)
end

-- Who's the main: the one you picked, or else your highest level character.
function P.Main()
  local acct = AccountChars()
  if acct.main and acct.chars[acct.main] then return acct.main, true end
  local list = P.MyCharacters()
  return list[1], false
end

-- The main this character belongs to, or nil if it is the main (or your only character).
function P.MainFor(name)
  local list = P.MyCharacters()
  if #list < 2 then return nil end
  local main = P.Main()
  if not main or main == name then return nil end
  return main
end

-- 1.30.0: your other characters hear about your pick right away, here on your own computer. They used to keep saying "no main picked",
-- or name the old main, until you logged each one in.
function P.SettleMain()
  local main, picked = P.Main()
  if not main or not picked then return end
  for _, n in ipairs(P.MyCharacters()) do
    local r = ns.db.members[n]
    if r then r.mainPicked = true; r.main = n ~= main and main or nil end
  end
end
ns.OnReady(function() P.SettleMain() end)

function P.SetMain(name)
  local acct = AccountChars()
  if not acct.chars[name] then return false end
  acct.main = name
  P.SettleMain()
  P.UpdateAll()
  if ns.RefreshWindow then ns.RefreshWindow() end
  return true
end

ns.Command("main", "make this character your main (or /lw main Name)", function(text)
  local name = ns.Me()
  if text and text ~= "" then
    name = nil
    for _, n in ipairs(P.MyCharacters()) do
      if n:lower() == text:lower() or n:lower():sub(1, #text + 1) == text:lower() .. " " then name = n end
    end
    name = name or text
  end
  if P.SetMain(name) then
    local alts = {}
    for _, n in ipairs(P.MyCharacters()) do if n ~= name then alts[#alts + 1] = n end end
    ns.Print(name .. " is your main." .. (#alts > 0 and (" Alts: " .. table.concat(alts, ", ") .. ".") or ""))
    ns.Print("Your other characters update the next time you log them in.")
  else
    ns.Print("I only know characters you've logged into with the add-on, in the guild. Log " .. name .. " in once first.")
  end
end)

-- Once we know our full name, move what was saved under the first name alone.
ns.OnRename(function(old, new)
  local m = ns.db.members
  if m[old] and m[new] then
    -- Both exist: the full-name record holds everything from earlier sessions (recipes, stats).
    -- Fold in what this session gathered under the first name, without losing anything.
    local o, r = m[old], m[new]
    for _, k in ipairs({ "class", "className", "race", "sex", "level", "addon", "main", "alts", "gear", "gearInfo", "ready", "t" }) do
      if o[k] ~= nil then r[k] = o[k] end
    end
    r.profs = r.profs or {}
    for name, p in pairs(o.profs or {}) do
      local keep = r.profs[name]
      if keep and keep.recipes and next(keep.recipes) and not (p.recipes and next(p.recipes)) then
        keep.skill, keep.max = p.skill, p.max
      else
        r.profs[name] = p
      end
    end
    if o.stats then
      if not r.stats then r.stats = o.stats else
        local a, b = r.stats, o.stats
        local LATEST = { played = true, quests = true, hk = true, wallet = true, gameAt = true }
        if type(b.game) == "table" and (b.gameAt or 0) >= (a.gameAt or 0) then a.game, a.gameMoney = b.game, b.gameMoney end
        local FIRST = { since = true, levelStart = true, hkStart = true, questsStart = true, epicBase = true }
        for k, v in pairs(b) do
          if type(v) == "number" then
            if LATEST[k] then a[k] = v
            elseif FIRST[k] then a[k] = a[k] and math.min(a[k], v) or v
            elseif k == "lastEpicAt" or k == "fullEpic" then a[k] = a[k] or v
            else a[k] = (a[k] or 0) + v end
          elseif k == "game" or k == "gameMoney" then -- handled above
          elseif type(v) == "table" and (k == "mobTypes" or k == "deaths" or k == "miles") then
            a[k] = a[k] or {}
            for kk, vv in pairs(v) do if type(vv) == "number" then a[k][kk] = (a[k][kk] or 0) + vv end end
          elseif a[k] == nil then a[k] = v end
        end
      end
    end
    m[old] = nil
    r.name = new
  elseif m[old] then
    m[new] = m[old]; m[old] = nil
    m[new].name = new
  end
  local acct = ns.db.account
  if acct then
    if acct.chars and acct.chars[old] ~= nil then acct.chars[new] = acct.chars[old]; acct.chars[old] = nil end
    if acct.main == old then acct.main = new end
    if acct.officers and acct.officers[old] then acct.officers[new] = true; acct.officers[old] = nil end
  end
  lastSignature = ""   -- name changed: count it as a change so the guild gets the right name
  ns.Debug("full name is", new)
end)

ns.On("GUILD_ROSTER_UPDATE", function()
  if ns.LearnFullName then
    local before = ns.Me()
    ns.LearnFullName()
    if ns.Me() ~= before then NoteThisCharacter(); P.UpdateAll() end
  end
  if ns.CanExport then ns.CanExport() end   -- remembers whether this character is an officer
end)

function P.UpdateAll()
  P.UpdateBasics()
  P.UpdateSkills()
  P.Touch()
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------
ns.On("PLAYER_GUILD_UPDATE", function() NoteThisCharacter(); ns.Debounce("gear", 3, P.UpdateAll) end)

ns.OnReady(function()
  NoteThisCharacter()
  P.UpdateBasics(); P.UpdateSkills(); P.Touch()   -- quiet first look
  ns.After(5, function() NoteThisCharacter(); P.UpdateAll() end)                          -- the game fills some of this in late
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
