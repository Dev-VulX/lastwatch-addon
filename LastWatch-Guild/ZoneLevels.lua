-- Last Watch: zone levels on the world map. (1.30.0)
-- Point at a zone and its levels show under its name at the top of the map, in the game's own difficulty color for your level.
-- The game has a spot for this but Forever leaves it empty, so the numbers are ours: Wowhead's Forever map, except that the
-- starting zones begin at 1. Shen'dralas and Mount Hyjal aren't on Wowhead's list; those two are from other Forever guides.
-- Only reads the name the game is already showing. Nothing of the game's is changed.
local _, ns = ...
local ZL = {}
ns.ZoneLevels = ZL

ZL.LEVELS = {
  ["Dun Morogh"] = { 1, 12 }, ["Elwynn Forest"] = { 1, 10 }, ["Tirisfal Glades"] = { 1, 12 }, ["Durotar"] = { 1, 10 },
  ["Mulgore"] = { 1, 10 }, ["Teldrassil"] = { 1, 11 }, ["Zephras Isle"] = { 1, 12 },
  ["Westfall"] = { 9, 18 }, ["Loch Modan"] = { 10, 18 }, ["Silverpine Forest"] = { 10, 20 }, ["Redridge Mountains"] = { 15, 25 },
  ["Duskwood"] = { 19, 30 }, ["Wetlands"] = { 20, 30 }, ["Hillsbrad Foothills"] = { 20, 31 }, ["Alterac Mountains"] = { 27, 39 },
  ["Arathi Highlands"] = { 30, 40 }, ["Stranglethorn Vale"] = { 30, 44 }, ["Swamp of Sorrows"] = { 36, 43 }, ["Riverglades"] = { 36, 44 },
  ["Badlands"] = { 36, 45 }, ["The Hinterlands"] = { 41, 49 }, ["Searing Gorge"] = { 43, 48 }, ["Blasted Lands"] = { 46, 55 },
  ["Western Plaguelands"] = { 46, 57 }, ["Burning Steppes"] = { 50, 59 }, ["Deadwind Pass"] = { 50, 60 }, ["Eastern Plaguelands"] = { 54, 59 },
  ["The Barrens"] = { 10, 25 }, ["Darkshore"] = { 11, 19 }, ["Stonetalon Mountains"] = { 15, 25 }, ["Ashenvale"] = { 19, 30 },
  ["Thousand Needles"] = { 24, 35 }, ["Desolace"] = { 30, 39 }, ["Dustwallow Marsh"] = { 36, 43 }, ["Feralas"] = { 40, 50 },
  ["Tanaris"] = { 40, 50 }, ["Shen'dralas"] = { 40, 45 }, ["Azshara"] = { 42, 55 }, ["Felwood"] = { 47, 54 },
  ["Un'Goro Crater"] = { 48, 55 }, ["Silithus"] = { 55, 59 }, ["Winterspring"] = { 55, 60 }, ["Mount Hyjal"] = { 55, 60 },
}
local function Key(s) return (s:lower():gsub("\226\128\153", "'"):gsub("^the ", ""):gsub("^%s+", ""):gsub("%s+$", "")) end
local byKey = {}
for name, l in pairs(ZL.LEVELS) do byKey[Key(name)] = l end

-- "Level 20 to 30" and its color, or nil for anything that isn't a zone we know (cities, towns, a name that already has levels).
function ZL.For(name)
  if (issecretvalue and issecretvalue(name)) or type(name) ~= "string" then return nil end
  local l = byKey[Key(name)]
  if not l then return nil end
  local me, c = UnitLevel and UnitLevel("player") or 0, nil
  if type(me) == "number" and not (issecretvalue and issecretvalue(me)) and me > 0 and GetQuestDifficultyColor then
    -- the same rule the game uses: yellow while you're in the range
    if me < l[1] then c = GetQuestDifficultyColor(l[1]) elseif me > l[2] then c = GetQuestDifficultyColor(l[2] - 2) end
  end
  if not c then c = { r = 1, g = 0.82, b = 0 } end
  return "Level " .. l[1] .. " to " .. l[2], c.r, c.g, c.b
end

-- The game's own label at the top of the map.
local function Label()
  for dp in pairs(WorldMapFrame and WorldMapFrame.dataProviders or {}) do
    local l = type(dp) == "table" and rawget(dp, "Label")
    if type(l) == "table" and l.Name and l.Name.GetText and l.Description then return l end
  end
end

local line, watch, label, last
local function Update()
  local name = label.Name:GetText()
  if issecretvalue and issecretvalue(name) then name = nil end
  if name == last then return end
  last = name
  local text, r, g, b = ZL.For(name)
  line:SetText(text or "")
  if text then line:SetTextColor(r, g, b); ZL.shown = name .. ": " .. text end
end
function ZL.Build()
  if watch then return true end
  label = Label()
  if not label then return false end
  watch = CreateFrame("Frame", nil, label)
  watch:SetAllPoints(label)
  line = watch:CreateFontString(nil, "OVERLAY", "SubZoneTextFont")
  line:SetPoint("TOP", label.Name, "BOTTOM", 0, -6)
  watch:SetScript("OnUpdate", function() ns.Safe("zone levels", Update) end)
  ns.Log("map", "zone levels ready")
  return true
end
function ZL.Status()
  local n = 0
  for _ in pairs(ZL.LEVELS) do n = n + 1 end
  return n .. " zones known, last shown: " .. (ZL.shown or "none yet")
end
