-- Last Watch: the main window (minimap button, or /lw). Who can make this, your character, and officer tools.

local _, ns = ...
local U = {}
ns.UI = U

local GOLD = "|cffd4af37"
local GREY = "|cff9d9d9d"

---------------------------------------------------------------------------
-- Searching everyone's recipes
---------------------------------------------------------------------------
function U.Search(text, onlyProf)
  text = (text or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
  local hits = {}
  if #text < 2 and not onlyProf then return {} end
  for name, r in pairs(ns.db.members) do
    if ns.Sync.InGuild(name) or name == ns.Me() then
      for pname, p in pairs(r.profs or {}) do
        if not onlyProf or onlyProf == pname then
          local profMatch = #text < 2 or pname:lower():find(text, 1, true)
          for rname in pairs(p.recipes or {}) do
            if profMatch or rname:lower():find(text, 1, true) then
              hits[rname] = hits[rname] or { prof = pname, who = {} }
              table.insert(hits[rname].who, { name = name, skill = p.skill, main = r.main })
            end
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

-- Professions anyone in the guild has recipes for, for the drop-down.
function U.KnownProfessions()
  local seen, list = {}, {}
  for name, r in pairs(ns.db.members) do
    if ns.Sync.InGuild(name) or name == ns.Me() then
      for pname, p in pairs(r.profs or {}) do
        if not seen[pname] and next(p.recipes or {}) then seen[pname] = true; list[#list + 1] = pname end
      end
    end
  end
  table.sort(list)
  return list
end

local function WhoText(who)
  local names = {}
  for i = 1, #who do
    names[i] = who[i].name .. (who[i].skill and (GREY .. " (" .. who[i].skill .. ")|r") or "") ..
      (who[i].main and (GREY .. " alt of " .. who[i].main .. "|r") or "")
  end
  return table.concat(names, ", ")
end

local function ResultsText(text, prof)
  if #(text or "") < 2 and not prof then
    return GREY .. "Type what you need made, like \"water breathing\" or \"bag\",\nor pick a profession to see everything the guild can make with it.|r"
  end
  local list = U.Search(text, prof)
  if #list == 0 then return "We don't have that one in the guild yet." end
  local lines = {}
  for i = 1, math.min(#list, 100) do
    local h = list[i]
    lines[#lines + 1] = GOLD .. h.recipe .. "|r " .. GREY .. h.prof .. "|r\n    " .. WhoText(h.who)
  end
  if #list > 100 then lines[#lines + 1] = GREY .. "... and " .. (#list - 100) .. " more. Type a little more to narrow it down.|r" end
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

---------------------------------------------------------------------------
-- Look: deep navy and gold, like the website
---------------------------------------------------------------------------
local BT = BackdropTemplateMixin and "BackdropTemplate" or nil
local NAVY = { 0.03, 0.05, 0.13, 0.96 }
local PANEL = { 0.07, 0.10, 0.24, 0.85 }
local GOLDC = { 0.83, 0.69, 0.22 }
local EDGE = "Interface\\Tooltips\\UI-Tooltip-Border"
local FILL = "Interface\\Buttons\\WHITE8X8"

local function Skin(frame, bg, edge, edgeSize)
  if not frame.SetBackdrop then return end
  frame:SetBackdrop({ bgFile = FILL, edgeFile = EDGE, edgeSize = edgeSize or 14,
                      insets = { left = 3, right = 3, top = 3, bottom = 3 } })
  frame:SetBackdropColor(bg[1], bg[2], bg[3], bg[4])
  local e = edge or GOLDC
  frame:SetBackdropBorderColor(e[1], e[2], e[3], 0.9)
end

local function Divider(parent, y)
  local t = parent:CreateTexture(nil, "ARTWORK")
  t:SetColorTexture(GOLDC[1], GOLDC[2], GOLDC[3], 0.35)
  t:SetHeight(1)
  t:SetPoint("TOPLEFT", 18, y); t:SetPoint("TOPRIGHT", -18, y)
  return t
end

local function Heading(parent, text, x, y)
  local h = parent:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
  h:SetPoint("TOPLEFT", x, y)
  h:SetTextColor(GOLDC[1], GOLDC[2], GOLDC[3])
  h:SetText(text)
  return h
end

-- A navy button with a gold edge that lights up under the mouse.
local function Button(parent, label, width, onClick)
  local b = CreateFrame("Button", nil, parent, BT)
  b:SetSize(width, 26)
  Skin(b, PANEL, GOLDC, 12)
  local fs = b:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  fs:SetPoint("CENTER")
  fs:SetText(label)
  b.label = fs
  local hl = b:CreateTexture(nil, "HIGHLIGHT")
  hl:SetColorTexture(GOLDC[1], GOLDC[2], GOLDC[3], 0.15)
  hl:SetPoint("TOPLEFT", 3, -3); hl:SetPoint("BOTTOMRIGHT", -3, 3)
  b:SetScript("OnClick", function(self) if PlaySound and SOUNDKIT then PlaySound(SOUNDKIT.IG_MAINMENU_OPTION) end onClick(self) end)
  b:SetScript("OnEnter", function(self) if self.tip then GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:SetText(self.tip, 1, 1, 1, 1, true); GameTooltip:Show() end end)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  return b
end

-- A drop-down: a button showing the current choice; click it for the list.
local openList
local function Dropdown(parent, width, getOptions, onPick)
  local b = Button(parent, "", width, function() end)
  b.label:ClearAllPoints(); b.label:SetPoint("LEFT", 10, 0); b.label:SetPoint("RIGHT", -24, 0)
  b.label:SetJustifyH("LEFT")
  local arrow = b:CreateTexture(nil, "OVERLAY")
  arrow:SetTexture("Interface\\ChatFrame\\ChatFrameExpandArrow")
  arrow:SetSize(14, 14); arrow:SetPoint("RIGHT", -8, 0)
  arrow:SetRotation(-math.pi / 2)

  local list = CreateFrame("Frame", nil, b, BT)
  list:SetFrameStrata("FULLSCREEN_DIALOG")
  list:SetPoint("TOPLEFT", b, "BOTTOMLEFT", 0, -2)
  Skin(list, NAVY, GOLDC, 12)
  list:Hide()
  list.rows = {}

  b:SetScript("OnClick", function()
    if list:IsShown() then list:Hide(); return end
    if openList then openList:Hide() end
    local opts = getOptions()
    for i, o in ipairs(opts) do
      local r = list.rows[i]
      if not r then
        r = CreateFrame("Button", nil, list)
        r:SetHeight(20)
        r.text = r:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        r.text:SetPoint("LEFT", 8, 0)
        local hl = r:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints(); hl:SetColorTexture(GOLDC[1], GOLDC[2], GOLDC[3], 0.2)
        list.rows[i] = r
      end
      r:SetPoint("TOPLEFT", 4, -4 - (i - 1) * 20); r:SetPoint("RIGHT", -4, 0)
      r.text:SetText(o.label)
      if o.current then r.text:SetTextColor(GOLDC[1], GOLDC[2], GOLDC[3]) else r.text:SetTextColor(1, 1, 1) end
      r:SetScript("OnClick", function() list:Hide(); openList = nil; onPick(o.value) end)
      r:Show()
    end
    for i = #opts + 1, #list.rows do list.rows[i]:Hide() end
    list:SetSize(width, #opts * 20 + 8)
    list:Show()
    openList = list
  end)
  b.list = list
  return b
end

---------------------------------------------------------------------------
-- The window
---------------------------------------------------------------------------
local profFilter   -- nil = all professions

local function MakeWindow()
  local f = CreateFrame("Frame", "LastWatchFrame", UIParent, BT)
  f:SetSize(540, 600)
  f:SetFrameStrata("HIGH")
  f:SetToplevel(true)
  Skin(f, NAVY, GOLDC, 16)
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
  tinsert(UISpecialFrames, "LastWatchFrame")
  f:SetScript("OnHide", function() if openList then openList:Hide(); openList = nil end end)

  -- Header
  local crest = f:CreateTexture(nil, "ARTWORK")
  crest:SetTexture("Interface\\Icons\\INV_Shield_06")
  crest:SetSize(40, 40); crest:SetPoint("TOPLEFT", 18, -14)
  if crest.SetTexCoord then crest:SetTexCoord(0.07, 0.93, 0.07, 0.93) end
  local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
  title:SetPoint("TOPLEFT", crest, "TOPRIGHT", 12, -2)
  title:SetTextColor(GOLDC[1], GOLDC[2], GOLDC[3])
  title:SetText("Last Watch")
  local sub = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  sub:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 1, -4)
  sub:SetText("Guild add-on  ·  version " .. ns.VERSION)
  local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
  close:SetPoint("TOPRIGHT", -6, -6)
  Divider(f, -68)

  -- Who can make this?
  Heading(f, "Who can make this?", 20, -82)
  local search = CreateFrame("EditBox", nil, f, BT)
  search:SetSize(300, 28)
  search:SetPoint("TOPLEFT", 20, -108)
  Skin(search, { 0, 0, 0, 0.6 }, GOLDC, 12)
  search:SetFontObject(ChatFontNormal)
  search:SetTextInsets(10, 10, 0, 0)
  search:SetAutoFocus(false)
  local hint = search:CreateFontString(nil, "OVERLAY", "GameFontDisable")
  hint:SetPoint("LEFT", 10, 0)
  hint:SetText("Search, like \"water breathing\"")
  local function Hint() if search:GetText() == "" and not search:HasFocus() then hint:Show() else hint:Hide() end end
  search:SetScript("OnEditFocusGained", Hint)
  search:SetScript("OnEditFocusLost", Hint)
  search:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
  search:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
  search:SetScript("OnTextChanged", function() Hint(); U.Refresh() end)
  f.search = search

  local profDrop = Dropdown(f, 190, function()
    local opts = { { label = "All professions", value = false, current = not profFilter } }
    for _, p in ipairs(U.KnownProfessions()) do opts[#opts + 1] = { label = p, value = p, current = profFilter == p } end
    return opts
  end, function(v) profFilter = v or nil; U.Refresh() end)
  profDrop:SetPoint("LEFT", search, "RIGHT", 12, 0)
  f.profDrop = profDrop

  local panel = CreateFrame("Frame", nil, f, BT)
  panel:SetPoint("TOPLEFT", 18, -146); panel:SetPoint("TOPRIGHT", -18, -146)
  panel:SetHeight(210)
  Skin(panel, PANEL, { GOLDC[1], GOLDC[2], GOLDC[3] }, 12)
  local scroll = CreateFrame("ScrollFrame", nil, panel, "UIPanelScrollFrameTemplate")
  scroll:SetPoint("TOPLEFT", 10, -10); scroll:SetPoint("BOTTOMRIGHT", -30, 10)
  local holder = CreateFrame("Frame", nil, scroll)
  holder:SetSize(450, 190)
  local results = holder:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  results:SetPoint("TOPLEFT", 2, -2)
  results:SetWidth(446)
  results:SetJustifyH("LEFT"); results:SetJustifyV("TOP")
  results:SetSpacing(3)
  scroll:SetScrollChild(holder)
  f.results, f.holder, f.scroll = results, holder, scroll
  Divider(f, -372)

  -- Your character
  Heading(f, "Your character", 20, -386)
  local mainLabel = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  local mainDrop = Dropdown(f, 170, function()
    local main = ns.Profile.Main()
    local opts = {}
    for _, n in ipairs(ns.Profile.MyCharacters()) do opts[#opts + 1] = { label = n, value = n, current = n == main } end
    return opts
  end, function(v) ns.Profile.SetMain(v); U.Refresh() end)
  mainDrop:SetPoint("TOPRIGHT", -20, -382)
  mainDrop.tip = "Your other characters in the guild are marked as alts of this one."
  mainLabel:SetPoint("RIGHT", mainDrop, "LEFT", -8, 0)
  mainLabel:SetText("Main character")
  f.mainDrop, f.mainLabel = mainDrop, mainLabel

  local mine = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  mine:SetPoint("TOPLEFT", 22, -416)
  mine:SetPoint("RIGHT", -22, 0)
  mine:SetJustifyH("LEFT"); mine:SetJustifyV("TOP")
  mine:SetSpacing(3)
  f.mine = mine

  -- Bottom
  Divider(f, -540)
  local update = Button(f, "Update my character", 160, function() ns.Profile.UpdateAll(); U.Refresh() end)
  update:SetPoint("BOTTOMLEFT", 18, 16)
  update.tip = "Re-reads your level, gear and professions. Open a profession window to update its recipes."
  local share = Button(f, "Share with guild", 140, function() SlashCmdList.LASTWATCH("sync"); U.Refresh() end)
  share:SetPoint("LEFT", update, "RIGHT", 8, 0)
  share.tip = "Sends your data to everyone online with the add-on and picks up theirs."
  local export = Button(f, "Website export", 150, function() ns.Export.Show() end)
  export:SetPoint("BOTTOMRIGHT", -18, 16)
  export.tip = "Officers: everything the website needs, ready to copy."
  f.exportButton = export

  local status = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  status:SetPoint("BOTTOMLEFT", 20, 50)
  f.status = status

  local mm = CreateFrame("CheckButton", nil, f, "UICheckButtonTemplate")
  mm:SetSize(22, 22)
  mm:SetPoint("BOTTOMRIGHT", -112, 45)
  local mmText = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  mmText:SetPoint("LEFT", mm, "RIGHT", 2, 0)
  mmText:SetText("Minimap button")
  mm:SetScript("OnClick", function(self) ns.db.settings.hideMinimap = not self:GetChecked(); U.UpdateMinimapButton() end)
  f.mmCheck = mm

  f:SetScript("OnShow", function() Hint(); U.Refresh() end)
  return f
end

function U.Refresh()
  if not win or not win:IsShown() then return end
  win.profDrop.label:SetText(profFilter or "All professions")
  win.results:SetText(ResultsText(win.search:GetText(), profFilter))
  win.holder:SetHeight(math.max(190, win.results:GetStringHeight() + 8))
  win.mine:SetText(MineText())
  local chars = ns.Profile.MyCharacters()
  if #chars > 1 then
    win.mainDrop.label:SetText((ns.Profile.Main()))
    win.mainDrop:Show(); win.mainLabel:Show()
  else
    win.mainDrop:Hide(); win.mainLabel:Hide()
  end
  local users = CountUsers()
  win.status:SetText(users .. (users == 1 and " member has" or " members have") .. " the add-on")
  if ns.CanExport() then win.exportButton:Show() else win.exportButton:Hide() end
  win.mmCheck:SetChecked(not ns.db.settings.hideMinimap)
end
ns.RefreshWindow = function() ns.Debounce("refresh", 0.5, U.Refresh) end

function ns.ToggleWindow()
  win = win or MakeWindow()
  if win:IsShown() then win:Hide() else win:Show() end
end

---------------------------------------------------------------------------
-- Minimap button: click to open, drag to move around the minimap
---------------------------------------------------------------------------
local mmButton

local function PlaceButton()
  local a = math.rad(ns.db.settings.minimapAngle or 210)
  mmButton:ClearAllPoints()
  -- Sit on the minimap's rim, whatever size the minimap is.
  local r = ((Minimap:GetWidth() or 140) / 2) + 10
  mmButton:SetPoint("CENTER", Minimap, "CENTER", math.cos(a) * r, math.sin(a) * r)
end

local function MakeMinimapButton()
  local b = CreateFrame("Button", "LastWatchMinimapButton", Minimap)
  b:SetSize(31, 31)
  b:SetFrameStrata("MEDIUM"); b:SetFrameLevel(8)
  b:RegisterForClicks("AnyUp"); b:RegisterForDrag("LeftButton")
  local icon = b:CreateTexture(nil, "BACKGROUND")
  icon:SetTexture("Interface\\Icons\\INV_Shield_06")
  icon:SetSize(20, 20); icon:SetPoint("TOPLEFT", 7, -5)
  local border = b:CreateTexture(nil, "OVERLAY")
  border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
  border:SetSize(53, 53); border:SetPoint("TOPLEFT")
  b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
  b:SetScript("OnClick", function() ns.ToggleWindow() end)
  b:SetScript("OnDragStart", function(self)
    self:SetScript("OnUpdate", function()
      local mx, my = Minimap:GetCenter()
      local px, py = GetCursorPosition()
      local scale = Minimap:GetEffectiveScale()
      ns.db.settings.minimapAngle = math.deg(math.atan2(py / scale - my, px / scale - mx))
      PlaceButton()
    end)
  end)
  b:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
  b:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:AddLine("Last Watch", GOLDC[1], GOLDC[2], GOLDC[3])
    GameTooltip:AddLine("Click to open. Drag to move.", 1, 1, 1)
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  return b
end

function U.UpdateMinimapButton()
  if ns.db.settings.hideMinimap then
    if mmButton then mmButton:Hide() end
    return
  end
  mmButton = mmButton or MakeMinimapButton()
  PlaceButton()
  mmButton:Show()
end

-- Also listed in the game's add-on button by the minimap, where the game has one.
function LastWatch_OnAddonCompartmentClick() ns.ToggleWindow() end

ns.OnReady(function()
  U.UpdateMinimapButton()
  ns.Print("loaded. Click the shield by your minimap to open it.")
end)
