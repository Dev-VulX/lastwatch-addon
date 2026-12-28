-- Last Watch: class and level at your cursor. (1.30.0)
-- Point your sword at anybody in the world and a line of text over it says who you're looking at. No window and no box, just words.
--   Players: "23 Druid" in their class color. Nothing else (test27, Dave: no guild).
--   Mobs and NPCs: "24 Elite Beast". The game doesn't give those a class worth reading, so it's what kind of creature they are.
--   The level of anything you can fight is in the game's own difficulty color: gray is easy, red will wreck you, ?? is far above you.
-- On to begin with. Both switches (on/off, and hide it while fighting) are under Guild life > Settings.
-- "Hide the game's box" takes away the game's own tooltip for whoever you're pointing at, while our words are up. It starts on for
-- the Guild Leader, who asked for it, and off for everyone else. Boxes on items, buttons and party frames are never touched.
-- Only looks at what you're pointing at. Nothing is saved or shared.
local _, ns = ...
local C = { shown = 0, hidden = 0, boxes = 0 }
ns.CursorInfo = C

local GREY = "|cff9d9d9d"
local RISE, DROP, FLIP = 6, 34, 30       -- how far over the tip, how far under it (the sword is about 32 tall), and how close to the top before it goes under

-- What the game says, or nil if it can't or is hiding it from add-ons.
local function Ask(fn, ...)
  if type(fn) ~= "function" then return nil end
  local ok, a, b = pcall(fn, ...)
  if not ok then return nil end
  if issecretvalue then
    if issecretvalue(a) then a = nil end
    if issecretvalue(b) then b = nil end
  end
  return a, b
end

local function Set()
  local s = ns.db.settings
  s.cursorInfo = s.cursorInfo or {}
  return s.cursorInfo
end
function C.On() return Set().on ~= false end
function C.QuietInFights() return Set().quiet == true end
function C.NoBox()
  local s = Set()
  if s.noBox == nil and Ask(IsGuildLeader) then s.noBox = true end       -- kept, so it holds on alts too
  return s.noBox == true
end

local function Color(c, text)
  if type(c) ~= "table" or not c.r then return text end
  return ("|cff%02x%02x%02x%s|r"):format(math.floor(c.r * 255 + 0.5), math.floor(c.g * 255 + 0.5), math.floor(c.b * 255 + 0.5), text)
end
local WHITE, RED = { r = 1, g = 1, b = 1 }, { r = 1, g = 0.13, b = 0.13 }

-- The level in the right color. mine = the color to use when it's nobody you can fight.
local function Level(unit, mine)
  local level = Ask(UnitLevel, unit)
  if type(level) ~= "number" or level == 0 then return nil end
  if level < 0 then return Color(RED, "??") end
  if Ask(UnitCanAttack, "player", unit) then return Color(Ask(GetQuestDifficultyColor, level) or WHITE, level) end
  return Color(mine or WHITE, level)
end

local KIND = { elite = "Elite", rare = "Rare", rareelite = "Rare Elite", worldboss = "Boss" }
local KINDC = { elite = { r = 1, g = 0.82, b = 0 }, rare = { r = 0.75, g = 0.82, b = 0.9 }, rareelite = { r = 0.75, g = 0.82, b = 0.9 }, worldboss = RED }

-- The words, or nil when there's nobody there or the game is hiding them.
function C.Read(unit)
  if not Ask(UnitExists, unit) or Ask(UnitIsUnit, unit, "player") then return nil end
  local parts = {}
  local function Add(t) if t then parts[#parts + 1] = t end end
  if Ask(UnitIsPlayer, unit) then
    local class, file = Ask(UnitClass, unit)
    local c = file and (CUSTOM_CLASS_COLORS and CUSTOM_CLASS_COLORS[file] or RAID_CLASS_COLORS and RAID_CLASS_COLORS[file]) or WHITE
    Add(Level(unit, c))
    if type(class) == "string" and class ~= "" then Add(Color(c, class)) end
    if #parts == 0 then return nil end
    return table.concat(parts, " ")
  end
  Add(Level(unit))
  local kind = Ask(UnitClassification, unit)
  if kind and KIND[kind] then Add(Color(KINDC[kind], KIND[kind])) end
  local family = Ask(UnitCreatureType, unit)
  if type(family) == "string" and family ~= "" and family ~= "Not specified" then Add(Color(WHITE, family)) end
  if #parts == 0 then return nil end
  if Ask(UnitPlayerControlled, unit) then Add(GREY .. "pet|r") end
  return table.concat(parts, " ")
end

-- Out in the world, or on somebody's name plate? Party frames and the like already say who they are.
local function InWorld()
  local f
  if GetMouseFoci then
    local l = Ask(GetMouseFoci)
    f = type(l) == "table" and l[1] or nil
  elseif GetMouseFocus then f = Ask(GetMouseFocus) end
  if not f or f == WorldFrame then return true end
  local plate = C_NamePlate and Ask(C_NamePlate.GetNamePlateForUnit, "mouseover")
  if not plate then return false end
  for _ = 1, 8 do                          -- the plate, or a piece of it
    if f == plate then return true end
    f = f and f.GetParent and Ask(f.GetParent, f)
    if not f then return false end
  end
  return false
end
C._InWorld = InWorld

local function Fighting() return Ask(InCombatLockdown) or Ask(UnitAffectingCombat, "player") end

-- The game's own box for somebody in the world hangs off the screen itself; one for an item or a button hangs off that.
local function DropBox()
  local tt = GameTooltip
  if not tt or not C.NoBox() or not Ask(tt.IsShown, tt) then return end
  local owner = Ask(tt.GetOwner, tt)
  if owner ~= UIParent and owner ~= WorldFrame then return end
  tt:Hide()
  C.boxes = C.boxes + 1
  if C.boxes == 1 then ns.Log("cursor", "hid the game's own box") end
end

local box
local function Follow()
  local x, y = GetCursorPosition()
  local s = box:GetEffectiveScale()
  x, y = x / s, y / s
  local wide = UIParent:GetWidth()
  local half = box:GetWidth() / 2
  x = math.max(half + 2, math.min(wide - half - 2, x + 8 / s))
  box:ClearAllPoints()
  if (UIParent:GetHeight() - y) * s < FLIP then box:SetPoint("TOP", UIParent, "BOTTOMLEFT", x, y - DROP / s)
  else box:SetPoint("BOTTOM", UIParent, "BOTTOMLEFT", x, y + RISE / s) end
end

local function Fill()
  local words = C.Read("mouseover")
  if not words then return false end
  if words ~= box.said then
    box.said = words
    box.text:SetText(words)
    box:SetSize(math.max(box.text:GetStringWidth(), 1), math.max(box.text:GetStringHeight(), 1))
  end
  return true
end

local function Build()
  box = CreateFrame("Frame", "LastWatchCursorInfo", UIParent)
  box:SetFrameStrata("TOOLTIP")
  box:EnableMouse(false)                   -- never in the way of a click
  box:SetSize(1, 1)
  local t = box:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  local file = t:GetFont()
  if file then t:SetFont(file, 14, "OUTLINE") end              -- readable over snow and over a cave
  t:SetShadowColor(0, 0, 0, 1); t:SetShadowOffset(1, -1)
  t:SetPoint("CENTER")
  box.text = t
  box:Hide()
  local since = 0
  -- Only runs while there's something on screen.
  box:SetScript("OnUpdate", function(self, dt)
    if not Ask(UnitExists, "mouseover") then self:Hide(); return end
    self:SetAlpha(IsMouselooking and IsMouselooking() and 0 or 1)       -- the sword is gone while you turn the camera
    since = since + dt
    if since > 0.3 then                                                   -- a level up, or something the game sent late
      since = 0
      if not InWorld() or not ns.Safe("cursor info", Fill) then self:Hide(); return end
    end
    ns.Safe("cursor info", DropBox)
    Follow()
  end)
end

function C.Look()
  if not ns.db then return end
  if not C.On() or (C.QuietInFights() and Fighting()) or not Ask(UnitExists, "mouseover") or not InWorld() then
    if box then box:Hide() end
    return
  end
  if not box then Build() end
  if not Fill() then
    box:Hide()
    if not Ask(UnitIsUnit, "mouseover", "player") then
      C.hidden = C.hidden + 1
      if C.hidden == 1 then ns.Log("cursor", "nothing to show: the game gave no level or class" .. (Fighting() and " (in a fight)" or "")) end
    end
    return
  end
  if C.shown == 0 then ns.Log("cursor", "showing " .. box.said:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
  C.shown = C.shown + 1
  Follow()
  box:Show()
end

function C.SetOn(on) Set().on = on and true or false; ns.Log("cursor", "class and level at the cursor " .. (on and "on" or "off")); C.Look() end
function C.SetQuiet(on) Set().quiet = on and true or false; ns.Log("cursor", "while fighting: " .. (on and "hidden" or "shown")); C.Look() end

function C.SetNoBox(on) Set().noBox = on and true or false; ns.Log("cursor", "the game's own box: " .. (on and "hidden" or "left alone")) end

ns.On("UPDATE_MOUSEOVER_UNIT", function() ns.Safe("cursor info", C.Look) end)
ns.On("PLAYER_REGEN_DISABLED", function() if box and C.QuietInFights() then box:Hide() end end)
ns.On("PLAYER_REGEN_ENABLED", function() if C.QuietInFights() then ns.Safe("cursor info", C.Look) end end)

function C.Status()
  return (C.On() and "on" or "off") .. (C.QuietInFights() and ", hidden while fighting" or "") .. ", shown " .. C.shown .. " times, " .. C.hidden ..
    " times the game gave nothing, game's box " .. (C.NoBox() and "hidden " .. C.boxes .. " times" or "left alone") .. (box and box.said and (", last: " .. box.said:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) or "")
end
