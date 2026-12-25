-- Last Watch: the Guild life tab (1.15.0). One tab, a section for each thing the guild does together,
-- picked from buttons down the left. Each feature file adds its own section with GL.Add.
local _, ns = ...
local U = ns.UI
local GL = {}
ns.GuildLife = GL

GL.GOLD, GL.GREY, GL.GREEN, GL.RED = "|cffd4af37", "|cff9d9d9d", "|cff40ff40", "|cffff6060"

local sections, order = {}, {}
local page, current, nav = nil, nil, {}

-- key, label, icon, build(pane), refresh(pane), sort position
function GL.Add(key, label, icon, build, refresh, pos)
  sections[key] = { key = key, label = label, icon = icon, build = build, refresh = refresh, pos = pos or 50 }
  order[#order + 1] = key
  table.sort(order, function(a, b) return sections[a].pos < sections[b].pos end)
end

function GL.ClassColor(classFile)
  local c = RAID_CLASS_COLORS and classFile and RAID_CLASS_COLORS[classFile]
  return c and (c.colorStr and ("|c" .. c.colorStr) or ("|cff%02x%02x%02x"):format(c.r * 255, c.g * 255, c.b * 255)) or "|cffffffff"
end

function GL.Ago(t)
  if not t then return "never" end
  local s = time() - t
  if s < 90 then return "just now" end
  if s < 3600 then return math.floor(s / 60) .. " min ago" end
  if s < 86400 then return math.floor(s / 3600) .. " h ago" end
  return math.floor(s / 86400) .. " days ago"
end

-- A plain text line.
function GL.Text(parent, font, r, g, b)
  local t = parent:CreateFontString(nil, "OVERLAY", font or "GameFontHighlight")
  if r then t:SetTextColor(r, g, b) end
  t:SetJustifyH("LEFT")
  return t
end

-- A checkbox with a label. get() -> bool, set(bool)
function GL.Check(parent, label, get, set, tip)
  local cb = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
  cb:SetSize(24, 24)
  cb.text = GL.Text(cb, "GameFontHighlightSmall")
  cb.text:SetPoint("LEFT", cb, "RIGHT", 0, 0)
  cb.text:SetText(label)
  cb:SetScript("OnClick", function(self) set(self:GetChecked() and true or false); if ns.RefreshWindow then ns.RefreshWindow() end end)
  if tip then
    cb:SetScript("OnEnter", function(self) GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:SetText(tip, 1, 1, 1, 1, true); GameTooltip:Show() end)
    cb:SetScript("OnLeave", function() GameTooltip:Hide() end)
  end
  cb.Sync = function() cb:SetChecked(get() and true or false) end
  return cb
end

-- A skinned panel with a scrolling list of rows. build(row) once per row; fill(row, item) each refresh.
function GL.List(parent, rowH, build, fill)
  local panel = CreateFrame("Frame", nil, parent, U.BT)
  U.Skin(panel, U.PANEL, U.GOLDC, 12)
  local scroll = CreateFrame("ScrollFrame", nil, panel, "UIPanelScrollFrameTemplate")
  scroll:SetPoint("TOPLEFT", 8, -8); scroll:SetPoint("BOTTOMRIGHT", -28, 8)
  local holder = CreateFrame("Frame", nil, scroll)
  holder:SetSize(100, 100)
  scroll:SetScrollChild(holder)
  local empty = GL.Text(holder, "GameFontDisable")
  empty:SetPoint("TOPLEFT", 6, -6)
  local L = { panel = panel, rows = {}, empty = empty }
  function L:SetData(items, emptyText)
    local w = math.max(100, (scroll:GetWidth() or 400))
    holder:SetWidth(w)
    empty:SetWidth(w - 12)
    for i, it in ipairs(items) do
      local r = self.rows[i]
      if not r then
        r = CreateFrame("Frame", nil, holder)
        r.bg = r:CreateTexture(nil, "BACKGROUND"); r.bg:SetAllPoints(); r.bg:SetColorTexture(1, 1, 1, 0.04)
        build(r)
        self.rows[i] = r
      end
      r:ClearAllPoints()
      r:SetPoint("TOPLEFT", 0, -(i - 1) * rowH)
      r:SetSize(w, rowH - 4)
      r.item = it
      fill(r, it)
      r:Show()
    end
    for i = #items + 1, #self.rows do self.rows[i]:Hide() end
    holder:SetHeight(math.max(100, #items * rowH))
    empty:SetText(#items == 0 and (emptyText or "") or "")
  end
  return L
end

function U.BuildGuildLifePage(p)
  page = p
  local step = math.min(38, math.floor(430 / math.max(1, #order)))   -- they all fit, however many there are
  for i, key in ipairs(order) do
    local s = sections[key]
    local b = CreateFrame("Button", nil, p)
    b:SetSize(150, step - 4)
    b:SetPoint("TOPLEFT", 18, -4 - (i - 1) * step)
    b.bg = b:CreateTexture(nil, "BACKGROUND"); b.bg:SetAllPoints(); b.bg:SetColorTexture(1, 1, 1, 0.05)
    b.sel = b:CreateTexture(nil, "BORDER"); b.sel:SetAllPoints(); b.sel:SetColorTexture(U.GOLDC[1], U.GOLDC[2], U.GOLDC[3], 0.25)
    b.icon = b:CreateTexture(nil, "ARTWORK"); b.icon:SetSize(math.min(26, step - 6), math.min(26, step - 6)); b.icon:SetPoint("LEFT", 4, 0); b.icon:SetTexture(s.icon)
    b.label = b:CreateFontString(nil, "OVERLAY", "GameFontNormal"); b.label:SetPoint("LEFT", b.icon, "RIGHT", 6, 0); b.label:SetText(s.label)
    local hl = b:CreateTexture(nil, "HIGHLIGHT"); hl:SetAllPoints(); hl:SetColorTexture(1, 1, 1, 0.08)
    b:SetScript("OnClick", function() GL.Show(key) end)
    nav[key] = b
    local pane = CreateFrame("Frame", nil, p)
    pane:SetPoint("TOPLEFT", 180, 0); pane:SetPoint("BOTTOMRIGHT", -18, 6)
    pane:Hide()
    s.pane = pane
    ns.Safe("build " .. key, s.build, pane)
  end
  current = ns.db.settings.lifeSection
  if not sections[current] then current = order[1] end
end

function GL.Show(key)
  current = key
  ns.db.settings.lifeSection = key
  if not (LastWatchFrame and LastWatchFrame:IsShown()) then ns.ToggleWindow() end
  if U.ShowTab then U.ShowTab(10) else U.Refresh() end
end

-- Every section, for Find anything.
function GL.Sections() local o = {} for i, key in ipairs(order) do o[i] = sections[key] end return o end

function GL.Refresh(key) if current == key and ns.RefreshWindow then ns.RefreshWindow() end end

function U.RefreshGuildLife()
  if not page then return end
  for key, b in pairs(nav) do b.sel:SetShown(key == current) end
  for key, s in pairs(sections) do if s.pane then s.pane:SetShown(key == current) end end
  local s = sections[current]
  if s and s.refresh then ns.Safe("refresh " .. s.key, s.refresh, s.pane) end
end
