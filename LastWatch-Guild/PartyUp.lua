-- Last Watch: Party up. Guildies who are online and near your level, split into Tanks, Healers and
-- Damage, so you can see at a glance who to group with. (1.14.0)
--   Roles: each player ticks what they can play (Tank, Healer, Damage) on this tab. It's shared with
--          the guild through the add-on. Anyone who hasn't ticked anything is guessed from their class
--          and marked "guess"; a druid or paladin shows up in every group they could fill.
--   Range: within 2 levels by default; pick 1 to 5.
--   Ask:   sends them a short whisper ("Want to group up?"), straight from the button. It never opens
--          your chat box (an add-on touching the chat box can stop a typed /ginvite from working).
--   Invite: a party invite.
--   Chat note: a line in chat when someone near your level comes online (can be turned off).
local _, ns = ...
local IsInGuild = ns.InGuild              -- Last Watch only (Core.lua)
local U = ns.UI
local PU = {}
ns.PartyUp = PU

local GOLD, GREY = "|cffd4af37", "|cff9d9d9d"
local ROLES = { { key = "tank", label = "Tanks" }, { key = "heal", label = "Healers" }, { key = "dps", label = "Damage" } }
local CAN = {
  WARRIOR = { tank = true, dps = true }, PALADIN = { tank = true, heal = true, dps = true },
  DRUID = { tank = true, heal = true, dps = true }, PRIEST = { heal = true, dps = true },
  SHAMAN = { heal = true, dps = true }, ROGUE = { dps = true }, MAGE = { dps = true },
  WARLOCK = { dps = true }, HUNTER = { dps = true },
}

local function S()
  ns.db.settings.party = ns.db.settings.party or { range = 2, note = true }
  return ns.db.settings.party
end

-- What someone can play: their own ticks if they've shared them, else a guess from their class.
function PU.RolesOf(name, classFile)
  local r = ns.db.members[name]
  if r and type(r.roles) == "table" and (r.roles.tank or r.roles.heal or r.roles.dps) then return r.roles, false end
  return CAN[(classFile or ""):upper()] or { dps = true }, true
end

local function Mine()
  local mine = {}
  for _, n in ipairs(ns.Profile.MyCharacters and ns.Profile.MyCharacters() or {}) do mine[n] = true end
  mine[ns.Me()] = true
  return mine
end

-- Online guildies within range, by role: { tank = {...}, heal = {...}, dps = {...} }
function PU.Near()
  local out = { tank = {}, heal = {}, dps = {} }
  local myLevel = UnitLevel("player") or 1
  local range = S().range or 2
  local myZone = GetRealZoneText and GetRealZoneText() or ""
  local mine = Mine()
  for _, m in ipairs(U.Roster()) do
    if m.online and m.level and not mine[m.name] and math.abs(m.level - myLevel) <= range then
      local roles, guess = PU.RolesOf(m.name, m.class)
      local e = { name = m.name, level = m.level, class = m.class, className = m.className, zone = m.zone,
                  here = (m.zone and m.zone == myZone), guess = guess, diff = m.level - myLevel }
      for _, ro in ipairs(ROLES) do if roles[ro.key] then table.insert(out[ro.key], e) end end
    end
  end
  -- You too, under what you've checked, so you can see the whole group. No guessing: only what you picked.
  local r = ns.db.members[ns.Me()]
  if r and type(r.roles) == "table" then
    local className, class = UnitClass("player")
    local e = { name = ns.Me(), level = myLevel, class = class, className = className, zone = myZone ~= "" and myZone or nil, here = true, diff = 0, me = true }
    for _, ro in ipairs(ROLES) do if r.roles[ro.key] then table.insert(out[ro.key], e) end end
  end
  for _, list in pairs(out) do
    table.sort(list, function(a, b)
      if a.me ~= b.me then return a.me == true end
      if a.here ~= b.here then return a.here end
      if math.abs(a.diff) ~= math.abs(b.diff) then return math.abs(a.diff) < math.abs(b.diff) end
      return a.name < b.name
    end)
  end
  return out
end

-- ---------- actions

local function Ask(e)
  local name = e.name
  local _, myClass = UnitClass("player")
  local roles = (ns.Profile.Mine().roles) or {}
  local can = {}
  if roles.tank then can[#can + 1] = "tank" end
  if roles.heal then can[#can + 1] = "heal" end
  if roles.dps then can[#can + 1] = "DPS" end
  local zone = GetRealZoneText and GetRealZoneText() or ""
  local msg = ("Hey! Want to group up? I'm level %d%s%s."):format(UnitLevel("player") or 0,
    #can > 0 and (" and can " .. table.concat(can, "/")) or "", zone ~= "" and (", in " .. zone) or "")
  local ok, err = ns.Chat(msg, "WHISPER", name)
  ns.Log("party", (ok and "asked " or "couldn't ask ") .. name .. " to group" .. (ok and "" or (": " .. tostring(err))))
  ns.Print(ok and ("Asked " .. name .. " to group up.") or ("Couldn't whisper " .. name .. ": " .. tostring(err)))
end

local function Invite(e)
  local f = (C_PartyInfo and C_PartyInfo.InviteUnit) or InviteUnit
  local ok, err = false, "no invite function"
  if f then ok, err = pcall(f, e.name) end
  ns.Log("party", (ok and "party invite sent to " or "party invite failed for ") .. e.name .. (ok and "" or (": " .. tostring(err))))
  ns.Print(ok and ("Party invite sent to " .. e.name .. ".") or ("The party invite to " .. e.name .. " didn't work: " .. tostring(err)))
end

-- ---------- the page

local page, cols, top = nil, {}, {}
local COL_W, ROW_H = 302, 46

local function Row(col, i)
  col.rows = col.rows or {}
  if col.rows[i] then return col.rows[i] end
  local r = CreateFrame("Frame", nil, col.holder)
  r:SetSize(COL_W - 34, ROW_H - 4)
  r:SetPoint("TOPLEFT", 0, -(i - 1) * ROW_H)
  r.bg = r:CreateTexture(nil, "BACKGROUND"); r.bg:SetAllPoints(); r.bg:SetColorTexture(1, 1, 1, 0.04)
  r.name = r:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  r.name:SetPoint("TOPLEFT", 6, -5); r.name:SetPoint("RIGHT", -6, 0); r.name:SetJustifyH("LEFT"); r.name:SetWordWrap(false)
  r.info = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  r.info:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", 0, -4); r.info:SetPoint("RIGHT", -100, 0)
  r.info:SetJustifyH("LEFT"); r.info:SetWordWrap(false)
  r.inv = U.Button(r, "Invite", 50, function() if r.e then Invite(r.e) end end)
  r.inv:SetHeight(20); r.inv:SetPoint("BOTTOMRIGHT", -4, 3)
  r.inv.tip = "Invites them to your party."
  r.ask = U.Button(r, "Ask", 42, function() if r.e then Ask(r.e) end end)
  r.ask:SetHeight(20); r.ask:SetPoint("RIGHT", r.inv, "LEFT", -4, 0)
  r.ask.tip = "Whispers them: \"Hey! Want to group up?\" with your level, what you can play and where you are."
  col.rows[i] = r
  return r
end

local function ClassColor(classFile)
  local c = RAID_CLASS_COLORS and classFile and RAID_CLASS_COLORS[classFile]
  return c and (c.colorStr and ("|c" .. c.colorStr) or ("|cff%02x%02x%02x"):format(c.r * 255, c.g * 255, c.b * 255)) or "|cffffffff"
end

function U.BuildPartyPage(p)
  page = p
  -- top line: your level and the range
  top.me = p:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  top.me:SetPoint("TOPLEFT", 22, -10)
  top.range = U.Dropdown(p, 140, function()
    local o = {}
    for n = 1, 5 do o[#o + 1] = { label = "within " .. n .. " level" .. (n > 1 and "s" or ""), value = n, current = S().range == n } end
    return o
  end, function(v) S().range = v; U.Refresh() end)
  top.range:SetPoint("LEFT", top.me, "RIGHT", 10, 0)

  if ns.Ping then ns.Ping.BuildControls(p, U) end

  -- your own roles
  local lab = p:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  lab:SetPoint("TOPLEFT", 22, -42)
  lab:SetText("I can play:")
  local prev = lab
  top.checks = {}
  for _, ro in ipairs({ { "tank", "Tank" }, { "heal", "Healer" }, { "dps", "Damage" } }) do
    local cb = CreateFrame("CheckButton", nil, p, "UICheckButtonTemplate")
    cb:SetSize(24, 24); cb:SetPoint("LEFT", prev, "RIGHT", 10, 0)
    local t = p:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    t:SetPoint("LEFT", cb, "RIGHT", 0, 0); t:SetText(ro[2])
    cb:SetScript("OnClick", function(self)
      local r = ns.Profile.Mine()
      r.roles = r.roles or {}
      r.roles[ro[1]] = self:GetChecked() and true or nil
      ns.Log("party", "you can play: " .. (r.roles.tank and "tank " or "") .. (r.roles.heal and "healer " or "") .. (r.roles.dps and "damage" or ""))
      ns.Profile.Touch()
      U.Refresh()                                       -- you move in or out of the lists right away
    end)
    top.checks[ro[1]] = cb
    prev = t
  end
  local note = CreateFrame("CheckButton", nil, p, "UICheckButtonTemplate")
  note:SetSize(24, 24); note:SetPoint("LEFT", prev, "RIGHT", 30, 0)
  local nt = p:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  nt:SetPoint("LEFT", note, "RIGHT", 0, 0); nt:SetText("Tell me in chat when someone near my level logs in")
  note:SetScript("OnClick", function(self) S().note = self:GetChecked() and true or false end)
  top.note = note

  -- three columns
  for i, ro in ipairs(ROLES) do
    local panel = CreateFrame("Frame", nil, p, U.BT)
    U.Skin(panel, U.PANEL, U.GOLDC, 12)
    panel:SetPoint("TOPLEFT", 18 + (i - 1) * (COL_W + 8), -72)
    panel:SetPoint("BOTTOM", p, "BOTTOM", 0, 24)
    panel:SetWidth(COL_W)
    local h = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    h:SetPoint("TOPLEFT", 10, -8)
    local scroll = CreateFrame("ScrollFrame", nil, panel, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 8, -34); scroll:SetPoint("BOTTOMRIGHT", -28, 8)
    local holder = CreateFrame("Frame", nil, scroll)
    holder:SetSize(COL_W - 34, 100)
    scroll:SetScrollChild(holder)
    local empty = holder:CreateFontString(nil, "OVERLAY", "GameFontDisable")
    empty:SetPoint("TOPLEFT", 4, -4); empty:SetWidth(COL_W - 44); empty:SetJustifyH("LEFT")
    cols[ro.key] = { head = h, holder = holder, empty = empty, label = ro.label }
  end
  local foot = p:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  foot:SetPoint("BOTTOMLEFT", 22, 6)
  foot:SetText("\"guess\" means they haven't ticked their roles yet, so it's from their class. Green zone = same zone as you.")
end

function U.RefreshParty()
  if not page then return end
  local s = S()
  top.me:SetText(("You're level %s%d|r. Showing guildies online"):format(GOLD, UnitLevel("player") or 0))
  top.range.label:SetText("within " .. s.range .. " level" .. (s.range > 1 and "s" or ""))
  local mine = ns.Profile.Mine().roles or {}
  for k, cb in pairs(top.checks) do cb:SetChecked(mine[k] and true or false) end
  top.note:SetChecked(s.note ~= false)
  if ns.Ping then ns.Ping.SyncControls() end
  local near = PU.Near()
  for _, ro in ipairs(ROLES) do
    local col, list = cols[ro.key], near[ro.key]
    col.head:SetText(ro.label .. " " .. GREY .. "(" .. #list .. ")|r")
    for i, e in ipairs(list) do
      local r = Row(col, i)
      r.e = e
      local d = e.diff == 0 and "same level" or (e.diff > 0 and ("+" .. e.diff) or tostring(e.diff))
      r.name:SetText(ClassColor(e.class) .. e.name .. "|r  " .. GREY .. e.level .. " " .. (e.className or "") .. (e.guess and " · guess" or "") .. "|r" .. (e.me and "  |cff40ff40you|r" or ""))
      r.info:SetText((e.here and "|cff40ff40" or GREY) .. (e.zone or "?") .. "|r  " .. (e.me and "" or (GREY .. d .. "|r")))
      r.inv:SetShown(not e.me); r.ask:SetShown(not e.me)            -- nothing to ask yourself
      r:Show()
    end
    for i = #list + 1, #(col.rows or {}) do col.rows[i]:Hide() end
    col.holder:SetHeight(math.max(100, #list * ROW_H))
    col.empty:SetText(#list == 0 and ("Nobody online within " .. s.range .. " level" .. (s.range > 1 and "s" or "") .. " right now.") or "")
  end
end

-- ---------- chat note when someone near your level logs in

local wasOnline, told = nil, {}
ns.On("GUILD_ROSTER_UPDATE", function()
  if not IsInGuild() then return end
  local now, near = {}, {}
  local myLevel = UnitLevel("player") or 1
  local range = S().range or 2
  local mine = Mine()
  for _, m in ipairs(U.Roster()) do
    if m.online then
      now[m.name] = true
      if m.level and not mine[m.name] and math.abs(m.level - myLevel) <= range then near[m.name] = m end
    end
  end
  if wasOnline and S().note ~= false then
    for name, m in pairs(near) do
      if not wasOnline[name] and (not told[name] or GetTime() - told[name] > 600) then
        told[name] = GetTime()
        local roles, guess = PU.RolesOf(name, m.class)
        local r = {}
        if roles.tank then r[#r + 1] = "tank" end
        if roles.heal then r[#r + 1] = "healer" end
        if roles.dps then r[#r + 1] = "damage" end
        ns.Print(("Party up: %s%s|r (%d %s, %s%s) just came online%s."):format(ClassColor(m.class), name, m.level,
          m.className or "", table.concat(r, "/"), guess and "?" or "", m.zone and (" in " .. m.zone) or ""))
        ns.Log("party", name .. " came online near your level")
      end
    end
  end
  wasOnline = now
end)
