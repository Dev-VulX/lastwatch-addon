-- Last Watch: the officer export for lastwatch.gg.
-- One block of text with the roster, the crafters and everyone's character sheets.
-- Officer notes are never included.

local _, ns = ...
local E = {}
ns.Export = E

local J = ns.Json

local SLOT_NAMES = {
  [1] = "Head", [2] = "Neck", [3] = "Shoulder", [4] = "Shirt", [5] = "Chest", [6] = "Waist", [7] = "Legs",
  [8] = "Feet", [9] = "Wrist", [10] = "Hands", [11] = "Finger1", [12] = "Finger2", [13] = "Trinket1",
  [14] = "Trinket2", [15] = "Back", [16] = "MainHand", [17] = "OffHand", [18] = "Ranged", [19] = "Tabard",
}

local function DaysSince(i)
  if not GetGuildRosterLastOnline then return nil end
  local y, m, d = GetGuildRosterLastOnline(i)
  if not y then return 0 end
  return (y or 0) * 365 + (m or 0) * 30 + (d or 0)
end

local function Roster()
  local list = J.Array()
  local n = GetNumGuildMembers() or 0
  for i = 1, n do
    local name, rankName, rankIndex, level, classDisplay, _, _, _, online = GetGuildRosterInfo(i)
    if name then
      local short = ns.Short(name)
      local known = ns.db.members[short]
      list[#list + 1] = {
        name = short, rank = rankName, rankIndex = rankIndex, level = level, class = classDisplay,
        online = online and true or false, lastSeenDays = online and 0 or DaysSince(i),
        addon = known and known.addon or nil, altOf = known and known.main or nil,
      }
    end
  end
  table.sort(list, function(a, b)
    if a.rankIndex ~= b.rankIndex then return a.rankIndex < b.rankIndex end
    return a.name < b.name
  end)
  return list
end

local function Date(t) return t and date("!%Y-%m-%dT%H:%M:%SZ", t) or nil end

local function Crafters(inGuild)
  local list = J.Array()
  for name, r in pairs(ns.db.members) do
    if inGuild[name] and r.profs and next(r.profs) then
      local profs = J.Array()
      for pname, p in pairs(r.profs) do
        local recipes, items = J.Array(), {}
        for rname, item in pairs(p.recipes or {}) do
          recipes[#recipes + 1] = rname
          if item and item > 0 then items[rname] = item end
        end
        table.sort(recipes)
        profs[#profs + 1] = { name = pname, skill = p.skill, max = p.max, recipes = recipes,
                              items = next(items) and items or nil, updated = Date(p.scanned) }
      end
      table.sort(profs, function(a, b) return a.name < b.name end)
      list[#list + 1] = { name = name, class = r.className, altOf = r.main, professions = profs }
    end
  end
  table.sort(list, function(a, b) return a.name < b.name end)
  return list
end

local function Characters(inGuild)
  local list = J.Array()
  for name, r in pairs(ns.db.members) do
    if inGuild[name] and r.level then
      local gear = J.Array()
      for slot = 1, 19 do
        local g = r.gear and r.gear[slot]
        if g then
          local id, enchant = g:match("^(%d+):?(%d*)$")
          gear[#gear + 1] = { slot = SLOT_NAMES[slot], item = tonumber(id), enchant = tonumber(enchant) }
        end
      end
      list[#list + 1] = { name = name, class = r.className, race = r.race, level = r.level, altOf = r.main,
                          gear = gear, addon = r.addon, updated = Date(r.t) }
    end
  end
  table.sort(list, function(a, b) return a.name < b.name end)
  return list
end

function E.Build()
  local roster = Roster()
  local inGuild = {}
  for _, m in ipairs(roster) do inGuild[m.name] = true end
  local withAddon = 0
  for _, m in ipairs(roster) do if m.addon then withAddon = withAddon + 1 end end
  local data = {
    addon = "Last Watch", version = ns.VERSION, guild = ns.GuildName(),
    exportedBy = ns.Me(), exported = Date(time()), updated = date("%Y-%m-%d"),
    members = roster, crafters = Crafters(inGuild), characters = Characters(inGuild),
  }
  return J.Encode(data), #roster, withAddon
end

---------------------------------------------------------------------------
-- The export window: text to copy
---------------------------------------------------------------------------
local win

local function MakeWindow()
  local f = CreateFrame("Frame", "LastWatchExportFrame", UIParent, "BasicFrameTemplateWithInset")
  f:SetSize(620, 460)
  f:SetPoint("CENTER")
  f:SetFrameStrata("DIALOG")
  f:SetMovable(true); f:EnableMouse(true); f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", f.StartMoving); f:SetScript("OnDragStop", f.StopMovingOrSizing)
  f:SetClampedToScreen(true)
  if f.TitleText then f.TitleText:SetText("Last Watch: website export") end
  tinsert(UISpecialFrames, "LastWatchExportFrame")

  local help = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  help:SetPoint("TOPLEFT", 16, -34); help:SetPoint("TOPRIGHT", -16, -34)
  help:SetJustifyH("LEFT")
  f.help = help

  local scroll = CreateFrame("ScrollFrame", nil, f, "UIPanelScrollFrameTemplate")
  scroll:SetPoint("TOPLEFT", 16, -78); scroll:SetPoint("BOTTOMRIGHT", -34, 16)
  local box = CreateFrame("EditBox", nil, scroll)
  box:SetMultiLine(true); box:SetAutoFocus(false); box:SetMaxLetters(0)
  box:SetFontObject(ChatFontSmall or ChatFontNormal)
  box:SetWidth(560)
  box:SetScript("OnEscapePressed", function() f:Hide() end)
  box:SetScript("OnTextChanged", function(self, user) if user then self:SetText(f.text or ""); self:HighlightText() end end)
  scroll:SetScrollChild(box)
  f.box = box
  return f
end

function E.Show()
  if not ns.CanExport() then ns.Print("the website export is for officers."); return end
  ns.RequestRoster()
  ns.After(1.5, function()
    local text, total, withAddon = E.Build()
    win = win or MakeWindow()
    win.text = text
    win.help:SetText(total .. " members, " .. withAddon .. " with the add-on. Press |cffffd100Ctrl+C|r to copy everything, " ..
      "then paste it into the website upload (or send it to Claude).")
    win.box:SetText(text)
    win:Show()
    win.box:SetFocus()
    win.box:HighlightText()
  end)
end

ns.Command("export", "officers: the website export", E.Show)
