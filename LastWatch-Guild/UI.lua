-- Last Watch: the main window (minimap button, or /lw). Who can make this, your character, and officer tools.

local _, ns = ...
local IsInGuild = ns.InGuild              -- Last Watch only (Core.lua)
local GetNumGuildMembers = ns.GuildCount   -- Last Watch only (Core.lua)
local U = {}
ns.UI = U

-- Only one Last Watch question box (message of the day, recruiting ad, invite, donation,
-- officers' summary) on screen at a time. The rest wait their turn and show once it's answered.
local promptQueue, promptCurrent = {}, nil
function U.ShowPrompt(f)
  if not f then return end
  if promptCurrent == f or not (promptCurrent and promptCurrent:IsShown()) then
    promptCurrent = f
    if not f.lwPrompt then
      f.lwPrompt = true
      f:HookScript("OnHide", function(self)
        if promptCurrent ~= self then return end
        promptCurrent = nil
        C_Timer.After(0.6, function()
          local nextF = table.remove(promptQueue, 1)
          if nextF then U.ShowPrompt(nextF) end
        end)
      end)
    end
    f:Show()
    return
  end
  for _, q in ipairs(promptQueue) do if q == f then return end end
  promptQueue[#promptQueue + 1] = f
  f:Hide()
  ns.Log("ui", "question box waiting its turn: " .. tostring(f:GetName()))
end
function U.PromptsWaiting() return #promptQueue end

local GOLD = "|cffd4af37"
local GREY = "|cff9d9d9d"

---------------------------------------------------------------------------
-- Searching everyone's recipes
---------------------------------------------------------------------------
-- all: with nothing typed and no profession picked, everything anybody can make (1.29.0).
function U.Search(text, onlyProf, all)
  text = (text or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
  local hits = {}
  if #text < 2 and not onlyProf and not all then return {} end
  -- The same search again within a few seconds (the page redraws as news comes in): the same answer.
  local key = text .. "|" .. tostring(onlyProf) .. "|" .. tostring(all)
  if U.lastSearch and U.lastSearch.key == key and GetTime() - U.lastSearch.at < 5 then return U.lastSearch.list end
  for name, r in pairs(ns.db.members) do
    if ns.Sync.InGuild(name) or name == ns.Me() then
      for pname, p in pairs(r.profs or {}) do
        if not onlyProf or onlyProf == pname then
          local profMatch = #text < 2 or pname:lower():find(text, 1, true)
          for rname in pairs(p.recipes or {}) do
            if profMatch or rname:lower():find(text, 1, true) then
              hits[rname] = hits[rname] or { prof = pname, who = {} }
              table.insert(hits[rname].who, { name = name, skill = p.skill, main = ns.MainOf(name) })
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
  U.lastSearch = { key = key, at = GetTime(), list = list }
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
-- 1.20.0: the character sheet numbers, grouped like the game's character panel.
local function SheetLines(lines, r)
  local rows = ns.Sheet and ns.Sheet.Rows(r.sheet) or {}
  if #rows == 0 then return end
  lines[#lines + 1] = " "
  lines[#lines + 1] = GOLD .. "Character sheet|r" .. GREY .. "   read " .. date("%b %d %H:%M", r.sheet.at or time()) .. "|r"
  local group
  for _, row in ipairs(rows) do
    if row.group ~= group then group = row.group; lines[#lines + 1] = GREY .. group .. "|r" end
    lines[#lines + 1] = "   " .. row.label .. ": |cffffffff" .. row.value .. "|r"
  end
end

-- 1.30.0: where someone stands with each faction, best first.
local function StandingLines(lines, name)
  local rows = ns.Standing and ns.Standing.Rows(ns.Standing.Of(name)) or {}
  if #rows == 0 then return end
  lines[#lines + 1] = " "
  lines[#lines + 1] = GOLD .. "Reputation|r"
  for _, row in ipairs(rows) do lines[#lines + 1] = "   " .. row.label .. ": " .. row.value end
end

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
    local note = ns.Profile.scanNote and ns.Profile.scanNote[pname]
    if note and note.text then lines[#lines + 1] = "    |cffffd100" .. note.text .. "|r" end
  end
  if unopened then lines[#lines + 1] = GREY .. "Open each profession window once so the guild can see your recipes.|r" end
  lines[#lines + 1] = GOLD .. "Class trainer|r"
  for _, l in ipairs(ns.Trainer.Lines()) do lines[#lines + 1] = "  " .. l end
  lines[#lines + 1] = " "
  SheetLines(lines, r)
  StandingLines(lines, r.name)
  local rows = ns.Stats and ns.Stats.Rows(r.stats) or {}
  if #rows > 0 then
    lines[#lines + 1] = " "
    lines[#lines + 1] = GOLD .. "Stats|r" .. GREY .. "   counted since " .. date("%b %d", r.stats.since or time()) .. "|r"
    local group
    for _, row in ipairs(rows) do
      if row.group ~= group then group = row.group; lines[#lines + 1] = GREY .. group .. "|r" end
      lines[#lines + 1] = "   " .. row.label .. ": |cffffffff" .. row.value .. "|r"
    end
  end
  local all = ns.GameStats and ns.GameStats.All(r.stats) or {}
  if #all > 0 then
    lines[#lines + 1] = " "
    lines[#lines + 1] = GOLD .. "Game statistics|r" .. GREY .. "   lifetime, from the game's own Statistics page|r"
    local group
    for _, st in ipairs(all) do
      if st.group ~= group then group = st.group; lines[#lines + 1] = GREY .. group .. "|r" end
      lines[#lines + 1] = "   " .. st.label .. ": |cffffffff" .. st.value .. "|r"
    end
  end
  for k, note in pairs(ns.Profile.scanNote or {}) do
    if note.text and not (r.profs or {})[k] then lines[#lines + 1] = "|cffffd100" .. note.text .. "|r" end
  end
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
local LayoutTabs, RefreshResults

---------------------------------------------------------------------------
-- Look: deep navy and gold, like the website
---------------------------------------------------------------------------
local BT = BackdropTemplateMixin and "BackdropTemplate" or nil
local NAVY = { 0.03, 0.05, 0.13, 0.96 }
local PANEL = { 0.07, 0.10, 0.24, 0.85 }
local GOLDC = { 0.83, 0.69, 0.22 }
-- 1.30.0: gold is for titles, the page you're on and the one button that matters. Everything else has a thin pale edge, the same
-- as the rest of our add-ons (Skin.lua), so your eye goes where it should.
local PALE = { 0.52, 0.60, 0.92 }
local CREAM = { 0.95, 0.91, 0.80 }
local FILL = "Interface\\Buttons\\WHITE8X8"

local function Skin(frame, bg, edge, edgeSize)
  if not frame.SetBackdrop then return end
  frame:SetBackdrop({ bgFile = FILL, edgeFile = FILL, edgeSize = 1, insets = { left = 1, right = 1, top = 1, bottom = 1 } })
  frame:SetBackdropColor(bg[1], bg[2], bg[3], bg[4])
  local pale = not edge or edge == GOLDC
  local e = pale and PALE or edge
  frame:SetBackdropBorderColor(e[1], e[2], e[3], pale and 0.38 or 0.9)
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

-- A flat button that lights up under the mouse. U.Main(button) makes it the one that matters on its page.
local BUTTON, HOVER = { 0.11, 0.14, 0.32, 0.95 }, { 0.20, 0.24, 0.50, 0.95 }
local function Paint(b, on)
  if not b.SetBackdropColor or b.flat then return end
  local c, e = on and HOVER or BUTTON, (on or b.main) and GOLDC or PALE
  b:SetBackdropColor(c[1], c[2], c[3], c[4])
  b:SetBackdropBorderColor(e[1], e[2], e[3], (on or b.main) and 0.95 or 0.5)
end
local function Button(parent, label, width, onClick)
  local b = CreateFrame("Button", nil, parent, BT)
  b:SetSize(width, 26)
  Skin(b, PANEL, GOLDC, 12)
  local fs = b:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  fs:SetPoint("CENTER")
  fs:SetText(label)
  fs:SetTextColor(CREAM[1], CREAM[2], CREAM[3])
  b.label = fs
  Paint(b)
  b:SetScript("OnClick", function(self)
    if PlaySound and SOUNDKIT then PlaySound(SOUNDKIT.IG_MAINMENU_OPTION) end
    -- 1.9.4: a button never fails silently. The game hides Lua errors, so say it in chat and save it for the debug report.
    local ok, err = xpcall(onClick, function(e) return tostring(e) .. "\n" .. (debugstack and debugstack(2, 4, 0) or "") end, self)
    if not ok then
      if ns.LogError then ns.LogError("button " .. tostring(label), err) end
      ns.Print("|cffff6060the " .. tostring(label) .. " button hit a problem.|r It's saved in the debug report.")
    end
  end)
  b:SetScript("OnEnter", function(self) Paint(self, true); if self.tip then GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:SetText(self.tip, 1, 1, 1, 1, true); GameTooltip:Show() end end)
  b:SetScript("OnLeave", function(self) Paint(self); GameTooltip:Hide() end)
  return b
end
function U.Main(b) b.main = true; b.label:SetTextColor(GOLDC[1], GOLDC[2], GOLDC[3]); Paint(b); return b end

-- A tab: just the word, with a gold line under the one you're on. on(true or false) after each change.
function U.Tab(parent, label, width, onClick)
  local b = Button(parent, label, width, onClick)
  if b.SetBackdrop then b:SetBackdrop(nil) end
  b.flat = true
  b.sel = b:CreateTexture(nil, "ARTWORK")
  b.sel:SetColorTexture(GOLDC[1], GOLDC[2], GOLDC[3], 1)
  b.sel:SetHeight(2)
  b.sel:SetPoint("BOTTOMLEFT", 8, 0); b.sel:SetPoint("BOTTOMRIGHT", -8, 0)
  local glow = b:CreateTexture(nil, "BACKGROUND")
  glow:SetColorTexture(PALE[1], PALE[2], PALE[3], 0.14); glow:SetPoint("TOPLEFT", 0, 0); glow:SetPoint("BOTTOMRIGHT", 0, 0)
  local hl = b:CreateTexture(nil, "HIGHLIGHT")
  hl:SetColorTexture(PALE[1], PALE[2], PALE[3], 0.16); hl:SetAllPoints()
  function b.On(v)
    b.sel:SetShown(v); glow:SetShown(v)
    local c = v and GOLDC or CREAM
    b.label:SetTextColor(c[1], c[2], c[3])
  end
  b.On(false)
  return b
end

-- Shared with the other windows (like the website export) so everything looks the same.
U.Skin, U.Button, U.Divider, U.BT, U.Heading = Skin, Button, Divider, BT, Heading
U.NAVY, U.PANEL, U.GOLDC = NAVY, PANEL, GOLDC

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

U.Dropdown = Dropdown

---------------------------------------------------------------------------
-- Guild members: the roster plus whatever their add-ons have shared
---------------------------------------------------------------------------
local SLOT_LABELS = {
  [1] = "Head", [2] = "Neck", [3] = "Shoulder", [15] = "Back", [5] = "Chest", [4] = "Shirt", [19] = "Tabard",
  [9] = "Wrist", [10] = "Hands", [6] = "Waist", [7] = "Legs", [8] = "Feet", [11] = "Ring", [12] = "Ring",
  [13] = "Trinket", [14] = "Trinket", [16] = "Main hand", [17] = "Off hand", [18] = "Ranged",
}
local SLOT_ORDER = { 1, 2, 3, 15, 5, 9, 10, 6, 7, 8, 11, 12, 13, 14, 16, 17, 18 }

local function ClassColor(classFile)
  local c = classFile and RAID_CLASS_COLORS and RAID_CLASS_COLORS[classFile]
  if c then return string.format("|cff%02x%02x%02x", c.r * 255, c.g * 255, c.b * 255) end
  return "|cffffffff"
end

function U.Roster()
  local list = {}
  if not IsInGuild() then return list end
  for i = 1, (GetNumGuildMembers() or 0) do
    local name, rank, rankIndex, level, classDisplay, zone, _, _, online, _, classFile = GetGuildRosterInfo(i)
    if name then
      local short = ns.Short(name)
      local days
      if not online and GetGuildRosterLastOnline then
        local y, m, d = GetGuildRosterLastOnline(i)
        if y then days = y * 365 + m * 30 + d end
      end
      list[#list + 1] = { name = short, rank = rank, rankIndex = rankIndex, level = level, className = classDisplay,
                          class = classFile, online = online, zone = zone, days = days, data = ns.db.members[short] }
    end
  end
  table.sort(list, function(a, b)
    if (a.online and 1 or 0) ~= (b.online and 1 or 0) then return a.online end
    if a.rankIndex ~= b.rankIndex then return a.rankIndex < b.rankIndex end
    return a.name < b.name
  end)
  return list
end

local AltsOf = ns.AltsOf

local function Ago(t)
  if not t then return "never" end
  local d = time() - t
  if d < 3600 then return "just now" end
  if d < 86400 then return math.floor(d / 3600) .. " hours ago" end
  local days = math.floor(d / 86400)
  return days == 1 and "yesterday" or (days .. " days ago")
end

-- The text for one member's page (everything but the gear list).
local function MemberText(m)
  local r = m.data
  local lines = {}
  lines[#lines + 1] = ClassColor(m.class or (r and r.class)) .. m.name .. "|r"
  lines[#lines + 1] = "Level " .. (m.level or (r and r.level) or "?") .. " " .. ((r and r.race) and (r.race .. " ") or "") ..
    (m.className or (r and r.className) or "")
  lines[#lines + 1] = GREY .. (m.rank or "") .. "  ·  " ..
    (m.online and ("|cff40ff40online|r" .. GREY .. (m.zone and (" in " .. m.zone) or "")) or ("last on " .. (m.days == 0 and "today" or m.days == 1 and "yesterday" or ((m.days or "?") .. " days ago")))) .. "|r"
  local main = ns.MainOf(m.name)
  if main then lines[#lines + 1] = "Alt of " .. GOLD .. main .. "|r" end
  local alts = AltsOf(m.name)
  if #alts > 0 then lines[#lines + 1] = "Alts: " .. table.concat(alts, ", ") end
  lines[#lines + 1] = " "
  if not r then
    lines[#lines + 1] = GREY .. "Doesn't have the Last Watch add-on yet. Their gear is saved automatically the next time you're close enough to inspect them (in a group, targeted, or nearby).|r"
    local st = ns.Inspect and ns.Inspect.StatusFor(m.name)
    if st then lines[#lines + 1] = " "; lines[#lines + 1] = "|cffffd100" .. st .. "|r" end
    return table.concat(lines, "\n")
  end
  if r.source == "inspect" then
    lines[#lines + 1] = GREY .. "Doesn't have the Last Watch add-on yet, so no professions. Gear from inspecting them " .. Ago(r.t) .. ".|r"
    return table.concat(lines, "\n")
  end
  -- Where this copy came from: their own add-on, or passed along by another officer.
  lines[#lines + 1] = GREY .. "Updated " .. Ago(r.t) .. (r.via and (", passed along by " .. r.via) or "") .. "|r"
  lines[#lines + 1] = " "
  lines[#lines + 1] = GOLD .. "Professions|r"
  local names = {}
  for pname in pairs(r.profs or {}) do names[#names + 1] = pname end
  table.sort(names)
  if #names == 0 then lines[#lines + 1] = GREY .. "None yet|r" end
  for _, pname in ipairs(names) do
    local p = r.profs[pname]
    local n = 0
    for _ in pairs(p.recipes or {}) do n = n + 1 end
    lines[#lines + 1] = pname .. "  " .. (p.skill or "?") .. (p.max and ("/" .. p.max) or "") ..
      (n > 0 and (GREY .. "   " .. n .. (n == 1 and " recipe" or " recipes") .. "|r") or "")
  end
  SheetLines(lines, r)
  StandingLines(lines, m.name)
  local srows = ns.Stats and ns.Stats.Rows(r.stats) or {}
  if #srows > 0 then
    lines[#lines + 1] = " "
    lines[#lines + 1] = GOLD .. "Stats|r"
    for _, row in ipairs(srows) do lines[#lines + 1] = row.label .. ": " .. row.value end
  end
  return table.concat(lines, "\n")
end

---------------------------------------------------------------------------
-- The window: three tabs (Find a crafter, Members, My character)
---------------------------------------------------------------------------
local profFilter        -- nil = all professions
local PAGE = 60          -- results drawn at a time; more come as you scroll down
local showing, showingFor = PAGE, nil
local ordering           -- came from Orders > New order
local currentTab = 1
local selectedMember
local memberFilter = ""

local function SearchBox(parent, width, hintText, onChange)
  local box = CreateFrame("EditBox", nil, parent, BT)
  box:SetSize(width, 28)
  Skin(box, { 0, 0, 0, 0.6 }, GOLDC, 12)
  box:SetFontObject(ChatFontNormal)
  box:SetTextInsets(10, 10, 0, 0)
  box:SetAutoFocus(false)
  local hint = box:CreateFontString(nil, "OVERLAY", "GameFontDisable")
  hint:SetPoint("LEFT", 10, 0)
  hint:SetText(hintText)
  local function Hint() if box:GetText() == "" and not box:HasFocus() then hint:Show() else hint:Hide() end end
  box:SetScript("OnEditFocusGained", Hint)
  box:SetScript("OnEditFocusLost", Hint)
  box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
  box:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
  box:SetScript("OnTextChanged", function(self) Hint(); onChange(self:GetText()) end)
  box.Hint = Hint
  return box
end

U.SearchBox = SearchBox

local function ScrollText(parent, width)
  local scroll = CreateFrame("ScrollFrame", nil, parent, "UIPanelScrollFrameTemplate")
  local holder = CreateFrame("Frame", nil, scroll)
  holder:SetSize(width, 100)
  local text = holder:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  text:SetPoint("TOPLEFT", 2, -2)
  text:SetWidth(width - 4)
  text:SetJustifyH("LEFT"); text:SetJustifyV("TOP")
  text:SetSpacing(3)
  scroll:SetScrollChild(holder)
  return scroll, holder, text
end

local function Panel(parent)
  local p = CreateFrame("Frame", nil, parent, BT)
  Skin(p, PANEL, GOLDC, 12)
  return p
end

local function MakeWindow()
  local f = CreateFrame("Frame", "LastWatchFrame", UIParent, BT)
  f:SetSize(960, 620)   -- 1.15.0: ten tabs now (Guild life added)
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
  ns.SetCrest(crest)
  crest:SetSize(40, 40); crest:SetPoint("TOPLEFT", 18, -14)
  local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
  title:SetPoint("TOPLEFT", crest, "TOPRIGHT", 12, -2)
  title:SetTextColor(GOLDC[1], GOLDC[2], GOLDC[3])
  title:SetText("Last Watch Guild")
  local sub = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  sub:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 1, -4)
  sub:SetText("Guild add-on  ·  version " .. ns.VERSION)
  local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
  close:SetPoint("TOPRIGHT", -6, -6)
  -- 1.12.3: Test all opens the add-on checkup and starts it: every feature of Last Watch, Tendwell and Stashwise, tried one at a time.
  local dbg = Button(f, "Test all", 76, function()
    if DevVulxCheckup then
      DevVulxCheckup.Show()
      if not DevVulxCheckup.Running() then DevVulxCheckup.Start() end
    else U.ShowDebug() end
  end)
  dbg:SetPoint("TOPRIGHT", -40, -14)
  dbg.tip = "Tests every feature of Last Watch, Tendwell and Stashwise, one at a time, spaced out so the game never throttles you. Catches any errors and puts them in one report."
  f.dvxDebug = dbg
  dbg.alert = dbg:CreateTexture(nil, "OVERLAY")
  dbg.alert:SetSize(10, 10); dbg.alert:SetPoint("TOPRIGHT", -3, -3)
  dbg.alert:SetColorTexture(0.9, 0.2, 0.2, 1)
  f.dbg = dbg
  local tst = Button(f, "Tests", 76, function() if ns.Tests then ns.Tests.Show() end end)
  tst:SetPoint("RIGHT", dbg, "LEFT", -6, 0)
  tst.tip = "The test checklist: every feature, whether it's been tried, and whether it worked."
  f.tst = tst
  -- 1.12.8: both moved to Officers > Tests (officers only). Kept hidden here so the shared checkup
  -- doesn't add its own Test all button to this window.
  dbg:Hide(); tst:Hide()

  local fnd = Button(f, "Find anything", 130, function() if ns.Find then ns.Find.Open() end end)
  fnd:SetPoint("TOPRIGHT", -44, -18)
  fnd.tip = "A guildie, something you want made, the nearest mailbox: type it and go straight there."

  -- Tabs
  Divider(f, -94)
  f.tabs, f.pages = {}, {}
  -- Tab numbers stay the same as before (Officers is still 5); Orders is 6 but sits next to Find a crafter.
  local tabNames = { "Find a crafter", "Members", "My character", "Raid", "Officers", "Orders", "Guild bank", "Rules", "Party up", "Guild life" }
  for i, label in ipairs(tabNames) do
    local t = U.Tab(f, label, 90, function() currentTab = i; U.Refresh() end)
    t:SetPoint("TOPLEFT", 18, -68)
    f.tabs[i] = t
    local page = CreateFrame("Frame", nil, f)
    page:SetPoint("TOPLEFT", 0, -104); page:SetPoint("BOTTOMRIGHT", 0, 54)
    f.pages[i] = page
  end

  -- Tab 1: Find a crafter
  local p1 = f.pages[1]
  local search = SearchBox(p1, 330, "What do you need made?", function() U.Refresh() end)
  search:SetPoint("TOPLEFT", 20, -6)
  f.search = search
  local profDrop = Dropdown(p1, 196, function()
    local opts = { { label = "All professions", value = false, current = not profFilter } }
    for _, p in ipairs(U.KnownProfessions()) do opts[#opts + 1] = { label = p, value = p, current = profFilter == p } end
    return opts
  end, function(v) profFilter = v or nil; U.Refresh() end)
  profDrop:SetPoint("LEFT", search, "RIGHT", 12, 0)
  f.profDrop = profDrop
  local panel1 = Panel(p1)
  panel1:SetPoint("TOPLEFT", 18, -44); panel1:SetPoint("BOTTOMRIGHT", -18, 6)
  local s1, h1, t1 = ScrollText(panel1, 884)
  s1:SetPoint("TOPLEFT", 10, -10); s1:SetPoint("BOTTOMRIGHT", -30, 10)
  f.resultScroll = s1
  s1:HookScript("OnVerticalScroll", function(self, at)
    if f.moreResults and (at or 0) + (self:GetHeight() or 0) > (f.holder:GetHeight() or 0) - 200 then
      f.moreResults = nil
      showing = showing + PAGE
      ns.After(0, function() if win and win:IsShown() then U.Refresh() end end)
    end
  end)
  f.results, f.holder, f.resultRows = t1, h1, {}

  -- Tab 2: Members
  local p2 = f.pages[2]
  local find = SearchBox(p2, 214, "Find a member", function(text) memberFilter = (text or ""):lower(); U.Refresh() end)
  find:SetPoint("TOPLEFT", 20, -6)
  f.memberFind = find
  local listPanel = Panel(p2)
  listPanel:SetPoint("TOPLEFT", 18, -44); listPanel:SetPoint("BOTTOMLEFT", 18, 6); listPanel:SetWidth(218)
  local listScroll = CreateFrame("ScrollFrame", nil, listPanel, "UIPanelScrollFrameTemplate")
  listScroll:SetPoint("TOPLEFT", 6, -8); listScroll:SetPoint("BOTTOMRIGHT", -28, 8)
  local listHolder = CreateFrame("Frame", nil, listScroll)
  listHolder:SetSize(180, 100)
  listScroll:SetScrollChild(listHolder)
  f.listHolder, f.memberRows, f.listScroll = listHolder, {}, listScroll
  listScroll:HookScript("OnVerticalScroll", function() if f.DrawList then f.DrawList() end end)

  local detail = Panel(p2)
  detail:SetPoint("TOPLEFT", listPanel, "TOPRIGHT", 8, 0); detail:SetPoint("BOTTOMRIGHT", -18, 6)
  local s2, h2, t2 = ScrollText(detail, 640)
  t2:SetWidth(300)
  s2:SetPoint("TOPLEFT", 12, -10); s2:SetPoint("BOTTOMRIGHT", -30, 10)
  f.detail, f.detailHolder, f.gearRows = t2, h2, {}
  f.gearHead = h2:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  f.gearHead:SetPoint("TOPLEFT", 326, -4)
  local cmp = Button(p2, "Compare with me", 150, function() if selectedMember then U.ShowCompare(selectedMember) end end)
  cmp:SetPoint("TOPRIGHT", -20, -8)
  cmp.tip = "Side by side: what you and they had done after the same number of hours with the add-on."
  f.compareButton = cmp
  local legend = p2:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  legend:SetPoint("LEFT", find, "RIGHT", 14, 0)
  legend:SetText("Green = online now. Members without the add-on show roster info only.")
  legend:SetWidth(460); legend:SetJustifyH("LEFT")

  -- Tab 3: My character
  local p3 = f.pages[3]
  local mainLabel = p3:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  local mainDrop = Dropdown(p3, 180, function()
    local main = ns.Profile.Main()
    local opts = {}
    for _, n in ipairs(ns.Profile.MyCharacters()) do opts[#opts + 1] = { label = n, value = n, current = n == main } end
    return opts
  end, function(v) ns.Profile.SetMain(v); U.Refresh() end)
  mainDrop:SetPoint("TOPRIGHT", -20, -6)
  mainDrop.tip = "Your other characters in the guild are marked as alts of this one."
  mainLabel:SetPoint("RIGHT", mainDrop, "LEFT", -8, 0)
  mainLabel:SetText("Main character")
  f.mainDrop, f.mainLabel = mainDrop, mainLabel
  local update = Button(p3, "Update my character", 170, function() ns.Profile.UpdateAll(); U.Refresh() end)
  update:SetPoint("TOPLEFT", 20, -6)
  update.tip = "Re-reads your level, gear and professions. Open a profession window to update its recipes."
  if ns.ChatNames then ns.ChatNames.BuildChecks(p3, update) end
  local panel3 = Panel(p3)
  panel3:SetPoint("TOPLEFT", 18, -44); panel3:SetPoint("BOTTOMRIGHT", -18, 6)
  local s3, h3, t3 = ScrollText(panel3, 870)
  s3:SetPoint("TOPLEFT", 12, -10); s3:SetPoint("BOTTOMRIGHT", -30, 10)
  f.mine, f.mineHolder = t3, h3

  -- Tab 4: Officers (announcements); built in OfficerUI.lua
  if U.BuildRaidPage then U.BuildRaidPage(f.pages[4]) end
  if U.BuildPartyPage then U.BuildPartyPage(f.pages[9]) end
  if U.BuildGuildLifePage then U.BuildGuildLifePage(f.pages[10]) end
  if U.BuildOfficerTab then U.BuildOfficerTab(f.pages[5]) end
  if ns.OrdersUI then ns.OrdersUI.BuildPage(f.pages[6]) end
  if ns.BankUI then ns.BankUI.BuildPage(f.pages[7]) end
  if ns.RulesUI then ns.RulesUI.BuildPage(f.pages[8]) end

  -- Bottom bar: one line
  Divider(f, -572)
  local status = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  status:SetPoint("BOTTOMLEFT", 182, 22)
  f.status = status
  local share = Button(f, "Share with guild", 150, function() SlashCmdList.LASTWATCH("sync"); U.Refresh() end)
  share:SetPoint("BOTTOMLEFT", 18, 14)
  share.tip = "Sends your data to everyone online with the add-on and picks up theirs."
  local export = Button(f, "Website export", 150, function() ns.Export.Show() end)
  export:SetPoint("BOTTOMRIGHT", -18, 14)
  export.tip = "Officers: the website data as text to copy and paste. Easier: click Export to file, then upload LastWatch-Guild.lua in the Member Hall on lastwatch.gg."
  f.exportButton = export
  -- One click: save the website copy and reload, so LastWatch-Guild.lua is ready to upload right away.
  local save = Button(f, "Export to file", 150, function()
    if ns.Export and ns.Export.SaveUpload then ns.Export.SaveUpload("save button") end
    ReloadUI()
  end)
  save:SetPoint("BOTTOMRIGHT", -174, 14)
  save.tip = "Saves your Last Watch file for lastwatch.gg and reloads your screen (a few seconds). Then upload LastWatch-Guild.lua in the Member Hall."
  f.saveButton = save
  local mm = CreateFrame("CheckButton", nil, f, "UICheckButtonTemplate")
  mm:SetSize(22, 22)
  mm:SetPoint("BOTTOMRIGHT", -112, 45)
  local mmText = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  mmText:SetPoint("LEFT", mm, "RIGHT", 2, 0)
  mmText:SetText("Minimap button")
  mm:SetScript("OnClick", function(self) ns.db.settings.hideMinimap = not self:GetChecked(); U.UpdateMinimapButton() end)
  f.mmCheck = mm
  mm:Hide(); mmText:Hide()      -- 1.30.0: it's with the other switches, under Guild life > Settings

  f:SetScript("OnShow", function() search.Hint(); find.Hint(); ns.RequestRoster(); U.Refresh() end)
  return f
end

-- One clickable name in the member list.
local function MemberRow(i)
  local rows = win.memberRows
  if rows[i] then return rows[i] end
  local r = CreateFrame("Button", nil, win.listHolder)
  r:SetSize(180, 20)
  -- Level on the right in its own column; the name always stays on one line (cut short with ... if needed).
  r.level = r:CreateFontString(nil, "OVERLAY", "GameFontDisable")
  r.level:SetPoint("RIGHT", -4, 0); r.level:SetWidth(24); r.level:SetJustifyH("RIGHT")
  r.text = r:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  r.text:SetPoint("LEFT", 6, 0); r.text:SetPoint("RIGHT", r.level, "LEFT", -4, 0); r.text:SetJustifyH("LEFT")
  r.text:SetHeight(20)
  if r.text.SetWordWrap then r.text:SetWordWrap(false) end
  if r.text.SetMaxLines then r.text:SetMaxLines(1) end
  local hl = r:CreateTexture(nil, "HIGHLIGHT")
  hl:SetAllPoints(); hl:SetColorTexture(GOLDC[1], GOLDC[2], GOLDC[3], 0.18)
  r.sel = r:CreateTexture(nil, "BACKGROUND")
  r.sel:SetAllPoints(); r.sel:SetColorTexture(GOLDC[1], GOLDC[2], GOLDC[3], 0.30)
  r:SetScript("OnClick", function(self) selectedMember = self.name; U.Refresh() end)
  rows[i] = r
  return r
end

-- One gear line in a member's page; hover shows the game's own item tooltip.
local function GearRow(i)
  local rows = win.gearRows
  if rows[i] then return rows[i] end
  local r = CreateFrame("Button", nil, win.detailHolder)
  r:SetSize(310, 20)
  r.slot = r:CreateFontString(nil, "OVERLAY", "GameFontDisable")
  r.slot:SetPoint("LEFT", 2, 0); r.slot:SetWidth(76); r.slot:SetJustifyH("LEFT")
  r.text = r:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  if r.text.SetWordWrap then r.text:SetWordWrap(false) end
  r.text:SetPoint("LEFT", 80, 0); r.text:SetPoint("RIGHT", -2, 0); r.text:SetJustifyH("LEFT")
  r:SetScript("OnEnter", function(self)
    if not self.item then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetHyperlink("item:" .. self.item)
    GameTooltip:Show()
  end)
  r:SetScript("OnLeave", function() GameTooltip:Hide() end)
  rows[i] = r
  return r
end

local function ItemText(itemString, saved)
  local id = tonumber(itemString:match("^(%d+)"))
  local name, quality = ns.ItemInfo(id)
  if not name and saved then name, quality = saved.n, saved.q end
  if not name then return "Item " .. id .. GREY .. " (hover to load)|r" end
  local color = ITEM_QUALITY_COLORS and quality and ITEM_QUALITY_COLORS[quality]
  return (color and color.hex or "|cffffffff") .. name .. "|r"
end

local function RefreshMembers()
  local roster = U.Roster()
  local shown = {}
  for _, m in ipairs(roster) do
    if memberFilter == "" or m.name:lower():find(memberFilter, 1, true) then shown[#shown + 1] = m end
  end
  if not selectedMember and shown[1] then selectedMember = shown[1].name end
  local current
  for _, m in ipairs(shown) do if m.name == selectedMember then current = m; break end end
  -- 1.30.0: only as many rows as fit on the screen, moved along as you scroll, so a thousand names scroll like twenty.
  win.listHolder:SetHeight(math.max(100, #shown * 20))
  win.DrawList = function()
    local at = win.listScroll:GetVerticalScroll() or 0
    local first = math.max(0, math.min(math.floor(at / 20), #shown - 1))
    local fit = math.ceil((win.listScroll:GetHeight() or 400) / 20) + 2
    for k = 1, fit do
      local m, row = shown[first + k], MemberRow(k)
      if m then
        row:ClearAllPoints(); row:SetPoint("TOPLEFT", 0, -(first + k - 1) * 20)
        row.name = m.name
        row.text:SetText((m.online and "|cff40ff40•|r " or "|cff555555•|r ") .. ClassColor(m.class) .. m.name .. "|r")
        row.level:SetText(m.level or "")
        row.sel:SetShown(m.name == selectedMember)
        row:Show()
      else row:Hide() end
    end
    for k = fit + 1, #win.memberRows do win.memberRows[k]:Hide() end
  end
  win.DrawList()

  for _, r in ipairs(win.gearRows) do r:Hide() end
  win.gearHead:SetText("")
  if not current then
    win.detail:SetText(#roster == 0 and (GREY .. "The guild roster is still loading. Give it a moment.|r") or (GREY .. "No one by that name.|r"))
    win.detailHolder:SetHeight(100)
    return
  end
  win.detail:SetText(MemberText(current))
  local theirs = current.data and current.data.stats and current.data.stats.addonPlayed
  if theirs and current.name ~= ns.Me() then win.compareButton:Show() else win.compareButton:Hide() end
  local top = 4                                         -- gear sits beside the rest, so a person fits on one page
  local n = 0
  local gear = current.data and current.data.gear
  if gear then
    for _, slot in ipairs(SLOT_ORDER) do
      if gear[slot] then
        n = n + 1
        local r = GearRow(n)
        r:ClearAllPoints(); r:SetPoint("TOPLEFT", 324, -top - 22 - (n - 1) * 20)
        r.slot:SetText(SLOT_LABELS[slot])
        r.text:SetText(ItemText(gear[slot], current.data.gearInfo and current.data.gearInfo[slot]))
        r.item = gear[slot]
        r:Show()
      end
    end
  end
  win.gearHead:SetText(n > 0 and (GOLD .. "Gear|r" .. GREY .. "   hover for details|r") or "")
  win.detailHolder:SetHeight(math.max(win.detail:GetStringHeight() + 12, top + 22 + n * 20 + 8))
end

-- Tabs left to right: Find a crafter, Orders, Guild bank, Members, Party up, My character, Raid, Rules, Officers (officers only).
local TAB_ORDER = { 1, 6, 7, 2, 9, 10, 3, 4, 8, 5 }
LayoutTabs = function()
  local x = 18
  for _, i in ipairs(TAB_ORDER) do
    local t = win.tabs[i]
    if t:IsShown() then t:ClearAllPoints(); t:SetPoint("TOPLEFT", x, -68); x = x + 93 end
  end
end

-- "Guild bank (2)" when officers have requests waiting.
function U.UpdateBankTab()
  if not win then return end
  local n = ns.Bank and ns.Bank.WaitingOnMe() or 0
  win.tabs[7].label:SetText(n > 0 and ("Guild bank |cff40ff40(" .. n .. ")|r") or "Guild bank")
end

-- "Orders (2)" when something is waiting on you.
function U.UpdateOrdersTab()
  if not win then return end
  local n = ns.Orders and ns.Orders.WaitingOnMe() or 0
  win.tabs[6].label:SetText(n > 0 and ("Orders |cff40ff40(" .. n .. ")|r") or "Orders")
end

-- One clickable result on Find a crafter: click it to see what it takes and order it.
local RESULT_H = 40
local function ResultRow(i)
  local rows = win.resultRows
  if rows[i] then return rows[i] end
  local r = CreateFrame("Button", nil, win.holder)
  r:SetSize(880, RESULT_H - 2)
  r.title = r:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  r.title:SetPoint("TOPLEFT", 6, -3); r.title:SetJustifyH("LEFT")
  r.prof = r:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  r.prof:SetPoint("LEFT", r.title, "RIGHT", 8, 0)
  r.order = r:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  r.order:SetPoint("TOPRIGHT", -6, -4); r.order:SetText("Order it  >")
  r.who = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  r.who:SetPoint("TOPLEFT", 18, -21); r.who:SetPoint("RIGHT", -6, 0); r.who:SetJustifyH("LEFT")
  if r.who.SetWordWrap then r.who:SetWordWrap(false) end
  local hl = r:CreateTexture(nil, "HIGHLIGHT")
  hl:SetAllPoints(); hl:SetColorTexture(GOLDC[1], GOLDC[2], GOLDC[3], 0.15)
  r:SetScript("OnClick", function(self)
    if PlaySound and SOUNDKIT then PlaySound(SOUNDKIT.IG_MAINMENU_OPTION) end
    ordering = nil
    if ns.OrdersUI then ns.OrdersUI.OpenForm(self.recipe, self.profName) end
  end)
  r:SetScript("OnEnter", function(self)
    if not self.item then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetHyperlink("item:" .. self.item)
    GameTooltip:AddLine(" "); GameTooltip:AddLine("Click to see what it takes and order it.", 0.83, 0.69, 0.22)
    GameTooltip:Show()
  end)
  r:SetScript("OnLeave", function() GameTooltip:Hide() end)
  rows[i] = r
  return r
end

RefreshResults = function()
  local text = win.search:GetText()
  for _, r in ipairs(win.resultRows) do r:Hide() end
  local typed = #(text or "") >= 2
  local key = (typed and text or "") .. "|" .. tostring(profFilter)
  if key ~= showingFor then
    showing, showingFor = PAGE, key
    if win.resultScroll.SetVerticalScroll then win.resultScroll:SetVerticalScroll(0) end
  end
  win.moreResults = nil
  local list = U.Search(text, profFilter, true)
  if #list == 0 then
    win.results:SetText((typed or profFilter) and "We don't have that one in the guild yet."
      or (GREY .. "Nobody's recipes are here yet. They show up once people with the add-on open their profession windows.|r")); win.results:Show()
    win.holder:SetHeight(100)
    return
  end
  win.results:SetText(ordering and (GOLD .. "New order:|r |cffffffffclick what you'd like made.|r")
    or typed and (GREY .. "Click anything to see what it takes and order it from a guildie.|r")
    or (GREY .. #list .. (#list == 1 and " thing" or " things") .. " the guild can make" .. (profFilter and (" with " .. profFilter) or "") .. ". Click one to order it.|r"))
  win.results:Show()
  local top = 22
  local n = math.min(#list, showing)
  win.moreResults = #list > n or nil
  for i = 1, n do
    local h = list[i]
    local r = ResultRow(i)
    r:ClearAllPoints(); r:SetPoint("TOPLEFT", 0, -top - (i - 1) * RESULT_H)
    r.recipe, r.profName = h.recipe, h.prof
    r.item = ns.Orders and ns.Orders.ItemFor(h.recipe, h.prof)
    r.title:SetText(GOLD .. h.recipe .. "|r")
    r.prof:SetText(h.prof)
    r.who:SetText(WhoText(h.who))
    r:Show()
  end
  win.holder:SetHeight(top + n * RESULT_H + 8)
end

local Dress
function U.Refresh()
  if not win or not win:IsShown() then return end
  local officer = ns.IsOfficer()
  if officer then win.tabs[5]:Show() else win.tabs[5]:Hide(); if currentTab == 5 then currentTab = 1 end end
  LayoutTabs()
  U.UpdateOrdersTab()
  U.UpdateBankTab()
  for i, page in ipairs(win.pages) do
    if i == currentTab then page:Show() else page:Hide() end
    win.tabs[i].On(i == currentTab)
  end
  if currentTab ~= 1 then ordering = nil end
  if currentTab == 1 then
    win.profDrop.label:SetText(profFilter or "All professions")
    RefreshResults()
  elseif currentTab == 6 then
    if ns.OrdersUI then ns.OrdersUI.Refresh() end
  elseif currentTab == 10 then
    if U.RefreshGuildLife then U.RefreshGuildLife() end
  elseif currentTab == 9 then
    if U.RefreshParty then U.RefreshParty() end
  elseif currentTab == 7 then
    if ns.BankUI then ns.BankUI.Refresh() end
  elseif currentTab == 2 then
    RefreshMembers()
  elseif currentTab == 4 then
    if U.RefreshRaid then U.RefreshRaid() end
  elseif currentTab == 5 then
    if U.RefreshOfficerTab then U.RefreshOfficerTab() end
  else
    win.mine:SetText(MineText())
    if ns.ChatNames and ns.ChatNames.Sync then ns.ChatNames.Sync() end
    win.mineHolder:SetHeight(math.max(100, win.mine:GetStringHeight() + 8))
    if #ns.Profile.MyCharacters() > 1 then
      win.mainDrop.label:SetText((ns.Profile.Main()))
      win.mainDrop:Show(); win.mainLabel:Show()
    else
      win.mainDrop:Hide(); win.mainLabel:Hide()
    end
  end
  Dress()
  local users = CountUsers()
  local people = U.PeopleLine and U.PeopleLine(true)   -- officers: how many people, alts left out
  win.status:SetText((people and (people .. "  ·  ") or "") .. users .. (users == 1 and " member has" or " members have") .. " the add-on")
  if ns.CanExport() then win.exportButton:Show() else win.exportButton:Hide() end
  win.mmCheck:SetChecked(not ns.db.settings.hideMinimap)
  local errs = ns.db.debug and ns.db.debug.errors
  if errs and #errs > 0 then win.dbg.alert:Show() else win.dbg.alert:Hide() end
end
-- Half a second after something changes. Not half a second after the LAST thing: in a big guild something always just came in, and
-- the window would never catch up (1.30.0).
local refreshing
ns.RefreshWindow = function()
  if refreshing then return end
  refreshing = true
  ns.After(0.5, function() refreshing = nil; U.Refresh() end)
end
ns.On("GUILD_ROSTER_UPDATE", function() ns.RefreshWindow() end)
ns.On("GET_ITEM_INFO_RECEIVED", function() if currentTab == 2 then ns.RefreshWindow() end end)

function U.ShowTab(i) currentTab = i; U.Refresh() end
-- Boxes and check marks made the first time a page opens get our look too, not only after closing the window and opening it again (1.30.0).
local dressed = {}
Dress = function()
  if dressed[currentTab] or not win or not _G.DevVulxSkin or not _G.DevVulxSkin.Walk then return end
  dressed[currentTab] = true
  ns.After(0.1, function() _G.DevVulxSkin.Walk(win, "LastWatch-Guild") end)
end
-- The Members tab, on one person.
function U.ShowMember(name)
  if not (win and win:IsShown()) then ns.ToggleWindow() end
  if win then win.memberFind:SetText("") end
  memberFilter, selectedMember = "", name
  U.ShowTab(2)
end

-- Orders > New order: everything the guild can make, ready to pick from or type in.
function U.NewOrder()
  if not win then return end
  profFilter, currentTab, ordering = nil, 1, true
  win.search:SetText("")
  U.Refresh()
  if win.search.SetFocus then win.search:SetFocus() end
  ns.Log("orders", "new order: picking from " .. #U.Search("", nil, true) .. " things")
end

function ns.ToggleWindow()
  if ns.InOtherGuild() then
    ns.Print("this add-on only works for characters in <Last Watch>. Come say hi at lastwatch.gg!")
    return
  end
  -- 1.13.1: a brand-new window starts out showing, so the first click after logging in
  -- used to "close" it straight away. Build it hidden, then open it.
  if not win then win = MakeWindow(); win:Hide() end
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
  local w = Minimap:GetWidth() or 0
  if w < 100 then w = 140 end
  local r = (w / 2) + 14
  mmButton:SetPoint("CENTER", Minimap, "CENTER", math.cos(a) * r, math.sin(a) * r)
end

local function MakeMinimapButton()
  local b = CreateFrame("Button", "LastWatchMinimapButton", Minimap)
  b:SetSize(31, 31)
  b:SetFrameStrata("MEDIUM"); b:SetFrameLevel(8)
  b:RegisterForDrag("LeftButton")
  local icon = b:CreateTexture(nil, "BACKGROUND")
  -- 1.30.0 (test33): just the shield, big enough to read. No gold ring and no blue circle behind it.
  ns.SetCrest(icon)
  icon:SetSize(35, 35); icon:SetPoint("CENTER")
  b.icon = icon
  local glow = b:CreateTexture(nil, "HIGHLIGHT")
  ns.SetCrest(glow)
  glow:SetSize(35, 35); glow:SetPoint("CENTER"); glow:SetBlendMode("ADD"); glow:SetAlpha(0.35)
  -- Right button: the quick menu. Any other button opens the window, every time. We use the plain mouse-up instead of the game's click
  -- handling, which can end up listening to only one button depending on the game's settings.
  b:SetScript("OnMouseUp", function(self, button)
    if self.dragged == true then self.dragged = false; ns.Log("minimap", "drag finished"); return end
    if not self:IsMouseOver() then return end
    if button == "RightButton" and ns.QuickMenu then ns.QuickMenu.Toggle(self); return end
    local was = LastWatchFrame and LastWatchFrame:IsShown()
    ns.ToggleWindow()
    ns.Log("minimap", tostring(button) .. " click: window was " .. (was and "open" or "closed") .. ", now " .. ((LastWatchFrame and LastWatchFrame:IsShown()) and "open" or "closed"))
  end)
  b:SetScript("OnDragStart", function(self)
    self.dragged = true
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
    GameTooltip:AddLine("Last Watch Guild", GOLDC[1], GOLDC[2], GOLDC[3])
    GameTooltip:AddLine("Click: open the window", 1, 1, 1)
    GameTooltip:AddLine("Right-click: help, groups and shortcuts", 1, 1, 1)
    GameTooltip:AddLine("Drag to move", 0.7, 0.7, 0.7)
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
  if not mmButton then
    mmButton = MakeMinimapButton()
    -- The minimap can change size after login (or in Edit Mode); stay on its rim.
    if Minimap.HookScript then Minimap:HookScript("OnSizeChanged", function() if mmButton:IsShown() then PlaceButton() end end) end
    ns.After(3, PlaceButton)
  end
  PlaceButton()
  mmButton:Show()
end

-- Also listed in the game's add-on button by the minimap, where the game has one.
function LastWatch_OnAddonCompartmentClick(_, button)
  if button == "RightButton" and ns.QuickMenu then ns.QuickMenu.Toggle() else ns.ToggleWindow() end
end

ns.OnReady(function()
  U.UpdateMinimapButton()
  ns.Print("loaded. Click the shield by your minimap to open it, or right-click it for help, groups and shortcuts.")
end)

---------------------------------------------------------------------------
-- Debug window: the full report, plus how to send it
---------------------------------------------------------------------------
local dwin

local function MakeDebug()
  local f = CreateFrame("Frame", "LastWatchDebugFrame", UIParent, BT)
  f:SetSize(680, 540)
  f:SetPoint("CENTER")
  f:SetFrameStrata("DIALOG")
  f:SetToplevel(true)
  Skin(f, NAVY, GOLDC, 16)
  f:SetMovable(true); f:EnableMouse(true); f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", f.StartMoving); f:SetScript("OnDragStop", f.StopMovingOrSizing)
  f:SetClampedToScreen(true)
  tinsert(UISpecialFrames, "LastWatchDebugFrame")

  local crest = f:CreateTexture(nil, "ARTWORK")
  ns.SetCrest(crest)
  crest:SetSize(40, 40); crest:SetPoint("TOPLEFT", 18, -14)
  local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
  title:SetPoint("TOPLEFT", crest, "TOPRIGHT", 12, -2)
  title:SetTextColor(GOLDC[1], GOLDC[2], GOLDC[3])
  title:SetText("Debug report")
  local sub = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  sub:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 1, -4)
  f.sub = sub
  local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
  close:SetPoint("TOPRIGHT", -6, -6)
  Divider(f, -68)

  local how = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  how:SetPoint("TOPLEFT", 22, -80); how:SetPoint("RIGHT", -22, 0)
  how:SetJustifyH("LEFT"); how:SetSpacing(3)
  how:SetText("|cffd4af37To send this to Claude:|r type |cffd4af37/reload|r, then attach this file to the chat:\n" ..
    "|cffffffffWorld of Warcraft\\_forever_\\WTF\\Account\\<your account>\\SavedVariables\\LastWatch-Guild.lua|r\n" ..
    "The whole report is saved in it. Or click in the box, press Ctrl+A, then Ctrl+C, and paste it.")

  local panel = CreateFrame("Frame", nil, f, BT)
  panel:SetPoint("TOPLEFT", 18, -140); panel:SetPoint("BOTTOMRIGHT", -18, 60)
  Skin(panel, { 0, 0, 0, 0.55 }, GOLDC, 12)
  local scroll = CreateFrame("ScrollFrame", nil, panel, "UIPanelScrollFrameTemplate")
  scroll:SetPoint("TOPLEFT", 10, -10); scroll:SetPoint("BOTTOMRIGHT", -30, 10)
  local box = CreateFrame("EditBox", nil, scroll)
  box:SetMultiLine(true); box:SetAutoFocus(false); box:SetMaxLetters(0)
  box:SetFontObject(ChatFontSmall or ChatFontNormal)
  box:SetWidth(600)
  box:SetTextColor(0.85, 0.85, 0.85)
  box:SetScript("OnEscapePressed", function() f:Hide() end)
  box:SetScript("OnTextChanged", function(self, user) if user then self:SetText(f.text or "") end end)
  scroll:SetScrollChild(box)
  f.box = box

  local function Fill()
    f.text = ns.DebugLog.Report()
    local errs = (ns.db.debug and ns.db.debug.errors) or {}
    f.sub:SetText("version " .. ns.VERSION .. "  ·  " .. (#errs == 0 and "no errors" or ("|cffff6060" .. #errs .. (#errs == 1 and " error" or " errors") .. "|r")))
    f.box:SetText(f.text)
  end
  f.Fill = Fill

  local run = Button(f, "Run checks again", 160, function() ns.Safe("checks", ns.DebugLog.RunChecks); Fill() end)
  run:SetPoint("BOTTOMLEFT", 18, 18)
  run.tip = "Checks again which game features add-ons can use right now."
  local clear = Button(f, "Clear", 90, function() ns.DebugLog.Clear(); Fill(); U.Refresh() end)
  clear:SetPoint("LEFT", run, "RIGHT", 8, 0)
  clear.tip = "Empties the error list and activity log, so the next report only shows what happens from now on."
  local full = Button(f, "Test all", 150, function() if DevVulxCheckup then DevVulxCheckup.Show(); if not DevVulxCheckup.Running() then DevVulxCheckup.Start() end end end)
  full:SetPoint("LEFT", clear, "RIGHT", 8, 0)
  full.tip = "Opens the add-on checkup and tries every feature of Last Watch, Tendwell and Stashwise, one at a time."
  f.dvxDebug = full
  return f
end

function U.ShowDebug()
  dwin = dwin or MakeDebug()
  dwin.Fill()
  dwin:Show()
end

ns.Command("debugreport", "open the debug report", U.ShowDebug)

---------------------------------------------------------------------------
-- Compare window: you and another member, after the same hours with the add-on
---------------------------------------------------------------------------
local cwin

local function MakeCompare()
  local f = CreateFrame("Frame", "LastWatchCompareFrame", UIParent, BT)
  f:SetSize(560, 560)
  f:SetPoint("CENTER")
  f:SetFrameStrata("DIALOG")
  f:SetToplevel(true)
  Skin(f, NAVY, GOLDC, 16)
  f:SetMovable(true); f:EnableMouse(true); f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", f.StartMoving); f:SetScript("OnDragStop", f.StopMovingOrSizing)
  f:SetClampedToScreen(true)
  tinsert(UISpecialFrames, "LastWatchCompareFrame")
  local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
  title:SetPoint("TOPLEFT", 22, -16)
  title:SetTextColor(GOLDC[1], GOLDC[2], GOLDC[3])
  title:SetText("Compare")
  local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
  close:SetPoint("TOPRIGHT", -6, -6)
  local sub = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  sub:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -6); sub:SetPoint("RIGHT", -22, 0); sub:SetJustifyH("LEFT")
  f.sub = sub
  Divider(f, -76)

  -- The hours slider
  local label = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
  label:SetPoint("TOPLEFT", 22, -90)
  f.label = label
  local slider = CreateFrame("Slider", nil, f, BT)
  slider:SetOrientation("HORIZONTAL")
  slider:SetSize(370, 18)
  slider:SetPoint("TOPLEFT", 22, -120)
  Skin(slider, { 0, 0, 0, 0.6 }, GOLDC, 10)
  slider:SetThumbTexture("Interface\\Buttons\\UI-SliderBar-Button-Horizontal")
  slider:SetValueStep(0.5)
  if slider.SetObeyStepOnDrag then slider:SetObeyStepOnDrag(true) end
  slider:EnableMouseWheel(true)
  slider:SetScript("OnMouseWheel", function(self, d) self:SetValue(self:GetValue() + d * 0.5) end)
  slider:SetScript("OnValueChanged", function(_, v) f.hours = v; f.now = false; U.FillCompare() end)
  f.slider = slider
  local nowB = Button(f, "Right now", 110, function() f.now = true; U.FillCompare() end)
  nowB:SetPoint("LEFT", slider, "RIGHT", 16, 0)
  nowB.tip = "Compare where you each are today, however long you've each had the add-on."
  f.min = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall"); f.min:SetPoint("TOPLEFT", slider, "BOTTOMLEFT", 0, -2)
  f.max = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall"); f.max:SetPoint("TOPRIGHT", slider, "BOTTOMRIGHT", 0, -2)

  -- The table
  local panel = CreateFrame("Frame", nil, f, BT)
  panel:SetPoint("TOPLEFT", 18, -160); panel:SetPoint("BOTTOMRIGHT", -18, 18)
  Skin(panel, PANEL, GOLDC, 12)
  local function Col(x, w, justify, font)
    local fs = panel:CreateFontString(nil, "OVERLAY", font or "GameFontNormal")
    fs:SetPoint("TOPLEFT", x, -12); fs:SetWidth(w); fs:SetJustifyH(justify)
    return fs
  end
  f.h1, f.h2 = Col(250, 120, "RIGHT"), Col(380, 120, "RIGHT")
  f.rows = {}
  for i, c in ipairs(ns.Stats.COMPARE) do
    local y = -14 - i * 24
    local name = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    name:SetPoint("TOPLEFT", 16, y); name:SetWidth(230); name:SetJustifyH("LEFT"); name:SetText(c.label)
    local a = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    a:SetPoint("TOPLEFT", 250, y); a:SetWidth(120); a:SetJustifyH("RIGHT")
    local b = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    b:SetPoint("TOPLEFT", 380, y); b:SetWidth(120); b:SetJustifyH("RIGHT")
    if i % 2 == 0 then
      local bg = panel:CreateTexture(nil, "BACKGROUND")
      bg:SetColorTexture(1, 1, 1, 0.04); bg:SetPoint("TOPLEFT", 8, y + 4); bg:SetPoint("RIGHT", -8, 0); bg:SetHeight(22)
    end
    f.rows[i] = { a = a, b = b }
  end
  f.note = panel:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  f.note:SetPoint("BOTTOMLEFT", 16, 12); f.note:SetPoint("RIGHT", -16, 0); f.note:SetJustifyH("LEFT")
  return f
end

local function HoursText(h)
  if h < 1 then return math.floor(h * 60 + 0.5) .. " min" end
  return string.format(h % 1 == 0 and "%d" or "%.1f", h) .. (h == 1 and " hour" or " hours")
end

function U.FillCompare()
  local f = cwin
  if not f or not f.other then return end
  local mine, theirs = ns.Profile.Mine(), ns.db.members[f.other] or {}
  local S2 = ns.Stats
  local myH, theirH = S2.Hours(mine), S2.Hours(theirs)
  local a, b, aReached, bReached
  if f.now then
    a, b = S2.Now(mine), S2.Now(theirs)
    f.label:SetText("Right now  " .. GREY .. "(you " .. HoursText(myH) .. ", " .. f.other:match("^(%S+)") .. " " .. HoursText(theirH) .. ")|r")
  else
    local h = f.hours or 1
    a, aReached = S2.At(mine, h)
    b, bReached = S2.At(theirs, h)
    f.label:SetText("After " .. HoursText(h) .. " with the add-on")
  end
  f.h1:SetText("You"); f.h2:SetText(f.other:match("^(%S+)"))
  for i, c in ipairs(S2.COMPARE) do
    local va, vb = a[c.key] or 0, b[c.key] or 0
    local ta, tb = S2.Format(c, va), S2.Format(c, vb)
    if va > vb then ta = GOLD .. ta .. "|r" elseif vb > va then tb = GOLD .. tb .. "|r" end
    f.rows[i].a:SetText(ta); f.rows[i].b:SetText(tb)
  end
  local notes = {}
  if not f.now and aReached == false then notes[#notes + 1] = "You've only played " .. HoursText(myH) .. " with the add-on, so yours shows where you are now." end
  if not f.now and bReached == false then notes[#notes + 1] = f.other:match("^(%S+)") .. " has only played " .. HoursText(theirH) .. " with the add-on, so theirs shows where they are now." end
  notes[#notes + 1] = "Counted from the day each of you installed the add-on. Gold means ahead."
  f.note:SetText(table.concat(notes, "\n"))
end

function U.ShowCompare(name)
  cwin = cwin or MakeCompare()
  cwin.other = name
  local myH = ns.Stats.Hours(ns.Profile.Mine())
  local theirH = ns.Stats.Hours(ns.db.members[name] or {})
  local top = math.max(1, math.ceil(math.max(myH, theirH) * 2) / 2)
  cwin.sub:SetText("You (" .. ns.Me() .. ") and " .. name .. ", by hours played with the Last Watch add-on")
  cwin.slider:SetMinMaxValues(0.5, top)
  cwin.min:SetText("30 min"); cwin.max:SetText(HoursText(top))
  cwin.now = false
  cwin.hours = math.max(0.5, math.min(myH, theirH, top))
  cwin.hours = math.floor(cwin.hours * 2) / 2
  if cwin.hours < 0.5 then cwin.hours = 0.5 end
  cwin.slider:SetValue(cwin.hours)
  U.FillCompare()
  cwin:Show()
end
