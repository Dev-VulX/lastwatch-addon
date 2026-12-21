-- Last Watch: your character sheet (1.20.0). The numbers on the game's own character panel:
-- Strength, Agility, Stamina, Intellect, Spirit, armor, health and mana, attack power, crit, spell
-- damage and healing, defense, dodge, parry, block and resistances.
--
-- Read straight from the game for your own character only (inspecting can't see these), at login,
-- whenever your gear, level or talents change, and every few minutes. Saved as
-- r.sheet = { v = { [key] = number }, at = time, buffs = how many buffs you had, sig = gear and level }
-- and sent with the rest of your character to officers and on to the website's character sheet.
--
-- Buffs change the numbers (Mark of the Wild, Blessing of Kings and the like), so a new reading only
-- replaces the saved one when your gear, level or talents changed, or when you have the same number of
-- buffs or fewer. Over time the sheet settles on your least-buffed numbers, so it doesn't jump around.
-- Druid forms, combat and being dead skip the reading and it tries again later.

local _, ns = ...
local S = {}
ns.Sheet = S

-- Everything the sheet can hold, in the order the website and the window show it.
-- fmt: "n" whole number, "pct" percent, "dec" two decimals, "range" handled by its pair.
S.FIELDS = {
  { k = "str", g = "Base stats", l = "Strength" },
  { k = "agi", g = "Base stats", l = "Agility" },
  { k = "sta", g = "Base stats", l = "Stamina" },
  { k = "int", g = "Base stats", l = "Intellect" },
  { k = "spi", g = "Base stats", l = "Spirit" },
  { k = "armor", g = "Base stats", l = "Armor" },
  { k = "hp", g = "Health and mana", l = "Health" },
  { k = "mana", g = "Health and mana", l = "Mana" },
  { k = "mp5", g = "Health and mana", l = "Mana regen (per 5 sec)" },
  { k = "mp5c", g = "Health and mana", l = "Mana regen while casting" },
  { k = "dmgMin", g = "Melee", l = "Damage" },          -- shown as "min - max" with dmgMax
  { k = "dmgMax", g = "Melee", l = "Damage", hide = true },
  { k = "speed", g = "Melee", l = "Speed", fmt = "dec" },
  { k = "ap", g = "Melee", l = "Attack power" },
  { k = "hit", g = "Melee", l = "Hit chance bonus", fmt = "pct" },
  { k = "crit", g = "Melee", l = "Crit chance", fmt = "pct" },
  { k = "rap", g = "Ranged", l = "Attack power" },
  { k = "rcrit", g = "Ranged", l = "Crit chance", fmt = "pct" },
  { k = "sdmg", g = "Spell", l = "Bonus damage" },
  { k = "heal", g = "Spell", l = "Bonus healing" },
  { k = "shit", g = "Spell", l = "Hit chance bonus", fmt = "pct" },
  { k = "scrit", g = "Spell", l = "Crit chance", fmt = "pct" },
  { k = "def", g = "Defense", l = "Defense" },
  { k = "dodge", g = "Defense", l = "Dodge", fmt = "pct" },
  { k = "parry", g = "Defense", l = "Parry", fmt = "pct" },
  { k = "block", g = "Defense", l = "Block", fmt = "pct" },
  { k = "fire", g = "Resistances", l = "Fire" },
  { k = "nature", g = "Resistances", l = "Nature" },
  { k = "frost", g = "Resistances", l = "Frost" },
  { k = "shadow", g = "Resistances", l = "Shadow" },
  { k = "arcane", g = "Resistances", l = "Arcane" },
}
S.KEYS = {}
for _, f in ipairs(S.FIELDS) do S.KEYS[f.k] = f end

S.status = "not read yet"

---------------------------------------------------------------------------
-- Reading the game, one number at a time, so one blocked function never stops the rest
---------------------------------------------------------------------------
local function Secret(v) return issecretvalue and issecretvalue(v) end

-- Calls fn safely and returns all its results, or nothing.
local function Try(fn, ...)
  if type(fn) ~= "function" then return end
  local res = { pcall(fn, ...) }
  if not res[1] then return end
  return select(2, unpack(res))
end

local function Num(v)
  if v == nil or Secret(v) then return nil end
  v = tonumber(v)
  if not v or v ~= v or v < 0 or v > 1e7 then return nil end
  return v
end

local function Whole(v) v = Num(v); return v and math.floor(v + 0.5) or nil end
local function Two(v) v = Num(v); return v and math.floor(v * 100 + 0.5) / 100 or nil end

local missing = {}
local function Put(out, key, v)
  if v == nil then missing[#missing + 1] = key; return end
  out[key] = v
end

local function Buffs()
  local n = 0
  for i = 1, 40 do
    local found
    if C_UnitAuras and C_UnitAuras.GetAuraDataByIndex then
      found = Try(C_UnitAuras.GetAuraDataByIndex, "player", i, "HELPFUL")
    elseif UnitBuff then
      found = Try(UnitBuff, "player", i)
    end
    if not found then break end
    n = n + 1
  end
  return n
end

-- Why the numbers can't be trusted right now (or nil when they can).
local function NotNow()
  if UnitAffectingCombat and Try(UnitAffectingCombat, "player") then return "in combat" end
  if UnitIsDeadOrGhost and Try(UnitIsDeadOrGhost, "player") then return "dead" end
  local _, classFile = UnitClass("player")
  if classFile == "DRUID" then
    local form = Try(GetShapeshiftForm)
    if form and form ~= 0 and not Secret(form) then return "in a druid form" end
  end
end

-- Gear, level and talent points: when these change, a new reading always wins.
local function Signature()
  local parts = { tostring(UnitLevel("player")) }
  for slot = 1, 18 do
    local link = GetInventoryItemLink("player", slot)
    parts[#parts + 1] = link and (link:match("item:([%d:]+)") or "?") or ""
  end
  local free = Try(UnitCharacterPoints, "player")
  parts[#parts + 1] = tostring(Num(free) or "")
  return table.concat(parts, ",")
end
S.Signature = Signature

function S.ReadNow()
  missing = {}
  local v = {}
  local keys = { "str", "agi", "sta", "int", "spi" }
  for i, key in ipairs(keys) do
    local _, stat = Try(UnitStat, "player", i)
    Put(v, key, Whole(stat))
  end
  local _, armor = Try(UnitArmor, "player")
  Put(v, "armor", Whole(armor))
  Put(v, "hp", Whole(Try(UnitHealthMax, "player")))
  local ptype = Try(UnitPowerType, "player")
  if ptype == 0 then
    Put(v, "mana", Whole(Try(UnitPowerMax, "player", 0)))
    local base, casting = Try(GetManaRegen)
    if Num(base) then v.mp5 = Whole(base * 5) end
    if Num(casting) then v.mp5c = Whole(casting * 5) end
  end
  local lo, hi = Try(UnitDamage, "player")
  if Num(lo) and Num(hi) then v.dmgMin, v.dmgMax = Whole(lo), Whole(hi) else missing[#missing + 1] = "damage" end
  Put(v, "speed", Two((Try(UnitAttackSpeed, "player"))))
  local base, pos, neg = Try(UnitAttackPower, "player")
  if tonumber(base) and not Secret(base) then Put(v, "ap", Whole(math.max(0, base + (tonumber(pos) or 0) + (tonumber(neg) or 0)))) else missing[#missing + 1] = "ap" end
  local hit = Num(Try(GetHitModifier)); if hit and hit > 0 then v.hit = Two(hit) end
  Put(v, "crit", Two(Try(GetCritChance)))
  -- Ranged only when something is in the ranged slot.
  if GetInventoryItemLink("player", 18) then
    local rb, rp, rn = Try(UnitRangedAttackPower, "player")
    if tonumber(rb) and not Secret(rb) then v.rap = Whole(math.max(0, rb + (tonumber(rp) or 0) + (tonumber(rn) or 0))) end
    local rc = Num(Try(GetRangedCritChance)); if rc then v.rcrit = Two(rc) end
  end
  -- Spells: the best school, like the game's own panel shows by default.
  local sdmg, scrit
  for school = 2, 7 do
    local d = Num(Try(GetSpellBonusDamage, school)); if d and (not sdmg or d > sdmg) then sdmg = d end
    local c = Num(Try(GetSpellCritChance, school)); if c and (not scrit or c > scrit) then scrit = c end
  end
  Put(v, "sdmg", Whole(sdmg))
  Put(v, "heal", Whole(Try(GetSpellBonusHealing)))
  local shit = Num(Try(GetSpellHitModifier)); if shit and shit > 0 and shit < 100 then v.shit = Two(shit) end
  Put(v, "scrit", Two(scrit))
  local db, dm = Try(UnitDefense, "player")
  if tonumber(db) and not Secret(db) then Put(v, "def", Whole(db + (tonumber(dm) or 0))) else missing[#missing + 1] = "def" end
  Put(v, "dodge", Two(Try(GetDodgeChance)))
  local parry = Num(Try(GetParryChance)); if parry and parry > 0 then v.parry = Two(parry) end
  local block = Num(Try(GetBlockChance)); if block and block > 0 then v.block = Two(block) end
  local schools = { [2] = "fire", [3] = "nature", [4] = "frost", [5] = "shadow", [6] = "arcane" }
  for i, key in pairs(schools) do
    local _, total = Try(UnitResistance, "player", i)
    Put(v, key, Whole(total))
  end
  return v, missing
end

local function Same(a, b)
  for k, x in pairs(a) do if b[k] ~= x then return false end end
  for k in pairs(b) do if a[k] == nil then return false end end
  return true
end

-- Reads the sheet and saves it when it should replace the saved one. why: what asked for the read.
function S.Read(why)
  local r = ns.Profile.Mine()
  local reason = NotNow()
  if reason then
    S.pending = true
    S.status = "waiting: " .. reason .. " (" .. tostring(why) .. ")"
    ns.Log("sheet", S.status)
    return false, reason
  end
  S.pending = false
  local v, miss = S.ReadNow()
  local n = 0
  for _ in pairs(v) do n = n + 1 end
  if n == 0 then
    S.status = "off: the game didn't give any character sheet numbers"
    ns.Log("sheet", S.status)
    return false, S.status
  end
  local sig, buffs = Signature(), Buffs()
  local old = r.sheet
  local keep = type(old) == "table" and type(old.v) == "table" and old.sig == sig and (old.buffs or 0) < buffs
               and (time() - (old.at or 0)) < 3 * 86400
  local missText = (#miss > 0) and (", couldn't read " .. table.concat(miss, " ")) or ""
  if keep then
    S.status = "read " .. n .. " numbers; kept the earlier reading (it had fewer buffs: " .. (old.buffs or 0) .. " vs " .. buffs .. ")" .. missText
    ns.Log("sheet", S.status)
    return true
  end
  if type(old) == "table" and type(old.v) == "table" and Same(old.v, v) and old.sig == sig then
    old.buffs = math.min(old.buffs or buffs, buffs)
    S.status = "read " .. n .. " numbers, nothing changed" .. missText
    ns.Log("sheet", S.status)
    return true
  end
  r.sheet = { v = v, at = time(), buffs = buffs, sig = sig }
  S.status = "read " .. n .. " numbers with " .. buffs .. (buffs == 1 and " buff" or " buffs") .. " (" .. tostring(why) .. ")" .. missText
  ns.Log("sheet", S.status)
  if ns.Profile.Touch then ns.Profile.Touch() end
  if ns.RefreshWindow then ns.RefreshWindow() end
  return true
end

---------------------------------------------------------------------------
-- Showing it: rows of { group, label, value } in the panel's order
---------------------------------------------------------------------------
local function Commas(n)
  local t = tostring(math.floor(n))
  local out = t:reverse():gsub("(%d%d%d)", "%1,"):reverse()
  return (out:gsub("^,", ""))
end

function S.Rows(sheet)
  local rows = {}
  local v = type(sheet) == "table" and sheet.v
  if type(v) ~= "table" then return rows end
  for _, f in ipairs(S.FIELDS) do
    local x = v[f.k]
    if type(x) == "number" and not f.hide then
      local text
      if f.k == "dmgMin" then
        text = Commas(x) .. " - " .. Commas(v.dmgMax or x)
      elseif f.fmt == "pct" then
        text = string.format("%.2f%%", x)
      elseif f.fmt == "dec" then
        text = string.format("%.2f", x)
      else
        text = Commas(x)
      end
      rows[#rows + 1] = { group = f.g, label = f.l, value = text, key = f.k, n = x }
    end
  end
  return rows
end

-- Cleans a sheet that came from another add-on: known keys, plain numbers only.
function S.Clean(sh)
  if type(sh) ~= "table" or type(sh.v) ~= "table" then return nil end
  local v, n = {}, 0
  for k, x in pairs(sh.v) do
    if S.KEYS[k] and type(x) == "number" and x == x and x >= 0 and x < 1e7 then v[k] = x; n = n + 1 end
  end
  if n == 0 then return nil end
  local at = tonumber(sh.at)
  return { v = v, at = (at and at > 0 and at < 4102444800) and at or nil, buffs = tonumber(sh.buffs) and math.min(40, math.max(0, math.floor(sh.buffs))) or nil }
end

---------------------------------------------------------------------------
-- When to read
---------------------------------------------------------------------------
ns.OnReady(function()
  ns.After(8, function() S.Read("login") end)
  C_Timer.NewTicker(300, ns.Guard("character sheet", function() S.Read("every 5 minutes") end))
end)
ns.On("PLAYER_EQUIPMENT_CHANGED", function() ns.Debounce("sheet", 4, function() S.Read("gear changed") end) end)
ns.On("PLAYER_LEVEL_UP", function() ns.After(3, function() S.Read("level up") end) end)
ns.On("CHARACTER_POINTS_CHANGED", function() ns.Debounce("sheet", 4, function() S.Read("talents changed") end) end)
ns.On("PLAYER_REGEN_ENABLED", function() if S.pending then ns.Debounce("sheet", 6, function() S.Read("after combat") end) end end)
ns.On("UPDATE_SHAPESHIFT_FORM", function() if S.pending then ns.Debounce("sheet", 4, function() S.Read("left a form") end) end end)
ns.On("PLAYER_UNGHOST", function() if S.pending then ns.After(5, function() S.Read("back alive") end) end end)
ns.On("PLAYER_ALIVE", function() if S.pending then ns.After(5, function() S.Read("back alive") end) end end)
