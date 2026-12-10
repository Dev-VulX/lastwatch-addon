-- Last Watch: the main window (/lw). Who can make this, your character, and officer tools.

local _, ns = ...
local U = {}
ns.UI = U

local GOLD = "|cffd4af37"
local GREY = "|cff9d9d9d"

---------------------------------------------------------------------------
-- Searching everyone's recipes
---------------------------------------------------------------------------
function U.Search(text)
  text = (text or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
  local hits = {}
  if #text < 2 then return hits end
  for name, r in pairs(ns.db.members) do
    if ns.Sync.InGuild(name) or name == ns.Me() then
      for pname, p in pairs(r.profs or {}) do
        local profMatch = pname:lower():find(text, 1, true)
        for rname in pairs(p.recipes or {}) do
          if profMatch or rname:lower():find(text, 1, true) then
            hits[rname] = hits[rname] or { prof = pname, who = {} }
            table.insert(hits[rname].who, { name = name, skill = p.skill })
          end
        end
      end
    end
  end
  local list = {}
  for rname, h in pairs(hits) do
    table.sort(h.who, function(a, b) return (a.skill or 0) > (b.skill or 0) end)
    list[#list + 1] = { recipe = rname, prof = h.prof, who = h.who }
  end
  table.sort(list, function(a, b) return a.recipe < b.recipe end)
  return list
end

local function WhoText(who)
  local names = {}
  for i = 1, #who do
    names[i] = who[i].name .. (who[i].skill and (GREY .. " (" .. who[i].skill .. ")|r") or "")
  end
  return table.concat(names, ", ")
end

local function ResultsText(text)
  if #(text or "") < 2 then
    return GREY .. "Type at least two letters, like \"water\" or \"Alchemy\".|r"
  end
  local list = U.Search(text)
  if #list == 0 then return "We don't have that one in the guild yet." end
  local lines = {}
  for i = 1, math.min(#list, 80) do
    local h = list[i]
    lines[#lines + 1] = GOLD .. h.recipe .. "|r " .. GREY .. h.prof .. "|r\n    " .. WhoText(h.who)
  end
  if #list > 80 then lines[#lines + 1] = GREY .. "... and " .. (#list - 80) .. " more. Try a longer search.|r" end
  return table.concat(lines, "\n")
end

ns.Command("craft", "who can make it, e.g. /lw craft water breathing", function(text)
  if #(text or "") < 2 then ns.Print("type what you're looking for, e.g. /lw craft water breathing"); return end
  local list = U.Search(text)
  if #list == 0 then ns.Print("we don't have that one in the guild yet."); return end
  ns.Print(#list .. (#list == 1 and " match:" or " matches:"))
  for i = 1, math.min(#list, 10) do
    DEFAULT_CHAT_FRAME:AddMessage("  " .. GOLD .. list[i].recipe .. "|r: " .. WhoText(list[i].who))
  end
  if #list > 10 then DEFAULT_CHAT_FRAME:AddMessage("  " .. GREY .. "more in the /lw window|r") end
end)

---------------------------------------------------------------------------
-- Your character summary
---------------------------------------------------------------------------
local function MineText()
  local r = ns.Profile.Mine()
  local lines = { GOLD .. r.name .. "|r, level " .. (r.level or "?") .. " " .. (r.race or "") .. " " .. (r.className or "") }
  local chars = ns.Profile.MyCharacters()
  if #chars > 1 then
    local main, picked = ns.Profile.Main()
    local alts = {}
    for _, n in ipairs(chars) do if n ~= main then alts[#alts + 1] = n end end
    lines[#lines + 1] = "Main: " .. main .. (picked and "" or (GREY .. " (your highest level; /lw main to change)|r")) ..
      GREY .. "   Alts: " .. table.concat(alts, ", ") .. "|r"
  end
  local names = {}
  for pname in pairs(r.profs or {}) do names[#names + 1] = pname end
  table.sort(names)
  if #names == 0 then lines[#lines + 1] = GREY .. "No professions yet.|r" end
  local unopened = false
  for _, pname in ipairs(names) do
    local p = r.profs[pname]
    local n = 0
    for _ in pairs(p.recipes or {}) do n = n + 1 end
    local gathering = pname == "Herbalism" or pname == "Mining" or pname == "Skinning" or pname == "Fishing" or pname == "Lockpicking"
    local detail = gathering and "" or (p.scanned and ("  " .. n .. (n == 1 and " recipe" or " recipes")) or "  |cffff8040open its window once|r")
    if not gathering and not p.scanned then unopened = true end
    lines[#lines + 1] = pname .. " " .. (p.skill or "?") .. (p.max and ("/" .. p.max) or "") .. GREY .. detail .. "|r"
  end
  if unopened then lines[#lines + 1] = GREY .. "Open each profession window once so the guild can see your recipes.|r" end
  return table.concat(lines, "\n")
end

local function CountUsers()
  local n = 0
  for name, r in pairs(ns.db.members) do
    if r.addon and (name == ns.Me() or ns.Sync.InGuild(name)) then n = n + 1 end
  end
  return n
end

---------------------------------------------------------------------------
-- The window
---------------------------------------------------------------------------
local win

local function Button(parent, label, width, onClick)
  local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
  b:SetSize(width, 24)
  b:SetText(label)
  b:SetScript("OnClick", onClick)
  return b
end

local function Heading(parent, text, anchor, x, y)
  local h = parent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  h:SetPoint("TOPLEFT", anchor, "TOPLEFT", x, y)
  h:SetText(text)
  return h
end

local function MakeWindow()
  local f = CreateFrame("Frame", "LastWatchFrame", UIParent, "BasicFrameTemplateWithInset")
  f:SetSize(460, 520)
  f:SetFrameStrata("HIGH")
  f:SetMovable(true); f:EnableMouse(true); f:RegisterForDrag("LeftButton")
  f:SetClampedToScreen(true)
  f:SetScript("OnDragStart", f.StartMoving)
  f:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local point, _, rel, x, y = self:GetPoint()
    ns.db.windowPos = { point, rel, x, y }
  end)
  local pos = ns.db.windowPos
  if pos then f:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4]) else f:SetPoint("CENTER") end
  if f.TitleText then f.TitleText:SetText("Last Watch") end
  tinsert(UISpecialFrames, "LastWatchFrame")

  -- Who can make this?
  Heading(f, "Who can make this?", f, 16, -34)
  local search = CreateFrame("EditBox", nil, f, "InputBoxTemplate")
  search:SetSize(300, 22)
  search:SetPoint("TOPLEFT", 22, -54)
  search:SetAutoFocus(false)
  search:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
  search:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
  search:SetScript("OnTextChanged", function() U.Refresh() end)
  f.search = search

  local scroll = CreateFrame("ScrollFrame", nil, f, "UIPanelScrollFrameTemplate")
  scroll:SetPoint("TOPLEFT", 16, -84)
  scroll:SetSize(400, 200)
  local holder = CreateFrame("Frame", nil, scroll)
  holder:SetSize(400, 200)
  local results = holder:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  results:SetPoint("TOPLEFT", 4, -2)
  results:SetWidth(390)
  results:SetJustifyH("LEFT"); results:SetJustifyV("TOP")
  results:SetSpacing(2)
  scroll:SetScrollChild(holder)
  f.results, f.holder = results, holder

  -- Your character
  Heading(f, "Your character", f, 16, -298)
  local mine = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  mine:SetPoint("TOPLEFT", 22, -318)
  mine:SetWidth(410)
  mine:SetJustifyH("LEFT"); mine:SetJustifyV("TOP")
  mine:SetSpacing(2)
  f.mine = mine

  -- Bottom row
  local status = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  status:SetPoint("BOTTOMLEFT", 18, 44)
  f.status = status

  local sync = Button(f, "Share and catch up", 150, function() SlashCmdList.LASTWATCH("sync"); U.Refresh() end)
  sync:SetPoint("BOTTOMLEFT", 14, 12)
  local export = Button(f, "Website export", 130, function() ns.Export.Show() end)
  export:SetPoint("BOTTOMRIGHT", -14, 12)
  f.exportButton = export

  f:SetScript("OnShow", function() U.Refresh() end)
  return f
end

function U.Refresh()
  if not win or not win:IsShown() then return end
  win.results:SetText(ResultsText(win.search:GetText()))
  win.holder:SetHeight(math.max(200, win.results:GetStringHeight() + 8))
  win.mine:SetText(MineText())
  win.status:SetText("Last Watch " .. ns.VERSION .. "  ·  " .. CountUsers() .. " in the guild have the add-on")
  if ns.IsOfficer() then win.exportButton:Show() else win.exportButton:Hide() end
end
ns.RefreshWindow = function() ns.Debounce("refresh", 0.5, U.Refresh) end

function ns.ToggleWindow()
  win = win or MakeWindow()
  if win:IsShown() then win:Hide() else win:Show() end
end

ns.OnReady(function()
  ns.Print("version " .. ns.VERSION .. " loaded. Type /lw to open it.")
end)
