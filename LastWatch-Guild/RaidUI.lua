-- Last Watch: the Raid tab and the bid pop-up.
-- Everyone sees their own points and the standings. Officers also get the raid controls:
-- start and end, attendance, loot bidding, standby, swaps and point adjustments.

local _, ns = ...
local GetNumGuildMembers = ns.GuildCount   -- Last Watch only (Core.lua)
local U = ns.UI
local GOLD, GREY, GREEN, RED = "|cffd4af37", "|cff9d9d9d", "|cff40ff40", "|cffff6060"
local W = 884

local page, content, status
local ctl, peopleRows, standRows, bidRows, lootButtons = {}, {}, {}, {}, {}
local function R() return ns.Raid end
local function Refresh() if U.RefreshRaid then U.RefreshRaid() end end

local function Box(parent, width, numeric)
  local b = CreateFrame("EditBox", nil, parent, U.BT)
  b:SetSize(width, 24)
  U.Skin(b, { 0, 0, 0, 0.6 }, U.GOLDC, 10)
  b:SetFontObject(ChatFontNormal)
  b:SetTextInsets(8, 8, 0, 0)
  b:SetAutoFocus(false)
  if numeric then b:SetScript("OnChar", function(self) local t = self:GetText(); local c = t:gsub("[^%d%-]", ""); if c ~= t then self:SetText(c) end end) end
  b:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
  b:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
  return b
end

local function Text(parent, font)
  local t = parent:CreateFontString(nil, "OVERLAY", font or "GameFontHighlight")
  t:SetJustifyH("LEFT")
  return t
end

local function First(name) return tostring(name or ""):match("^(%S+)") or name end

---------------------------------------------------------------------------
-- Building the page
---------------------------------------------------------------------------
function U.BuildRaidPage(p)
  page = p
  local panel = CreateFrame("Frame", nil, p, U.BT)
  panel:SetPoint("TOPLEFT", 18, -4); panel:SetPoint("BOTTOMRIGHT", -18, 6)
  U.Skin(panel, U.PANEL, U.GOLDC, 12)
  local scroll = CreateFrame("ScrollFrame", nil, panel, "UIPanelScrollFrameTemplate")
  scroll:SetPoint("TOPLEFT", 10, -10); scroll:SetPoint("BOTTOMRIGHT", -30, 10)
  content = CreateFrame("Frame", nil, scroll)
  content:SetSize(W, 2400)
  scroll:SetScrollChild(content)
  status = Text(content); status:SetPoint("TOPLEFT", 4, -4); status:SetWidth(W - 8); status:SetSpacing(3)
end

local y
local function Place(frame, x, h) frame:ClearAllPoints(); frame:SetPoint("TOPLEFT", content, "TOPLEFT", x, y); y = y - (h or 0); frame:Show() end
local heads, notes = {}, {}
local function H(i, text)
  local h = heads[i] or U.Heading(content, text, 0, 0); heads[i] = h
  h:SetText(text); Place(h, 4, 26)
end
local function Note(i, text)
  local n = notes[i]
  if not n then n = Text(content, "GameFontDisableSmall"); n:SetWidth(W - 10); n:SetSpacing(2); notes[i] = n end
  n:SetText(text); Place(n, 6, 0); y = y - n:GetStringHeight() - 8
end
local function HideFrom(list, from) for i = from, #list do list[i]:Hide() end end

---------------------------------------------------------------------------
-- Rows
---------------------------------------------------------------------------
local ROLE_OPTS = { { "mt", "Main tank" }, { "tank", "Tank" }, { "healer", "Healer" }, { "caster", "Caster" }, { "melee", "Melee" }, { "hunter", "Hunter" } }
local STATUS_OPTS = { { false, "Here" }, { "warned", "Late, told us" }, { "late", "Late, no notice" } }
local STATUS_LABEL = { warned = "Late, told us", late = "Late, no notice", noshow = "No-show" }

-- One raider: [name] [role v] [status v] [tonight EP] [Swap out]
local function PersonRow(i)
  local r = peopleRows[i]
  if r then return r end
  r = CreateFrame("Frame", nil, content); r:SetSize(W, 28)
  r.name = Text(r); r.name:SetPoint("LEFT", 4, 0); r.name:SetWidth(120); r.name:SetWordWrap(false)
  r.role = U.Dropdown(r, 104, function()
    local opts = {}
    for _, o in ipairs(ROLE_OPTS) do opts[#opts + 1] = { label = o[2], value = o[1], current = R().Role(r.who) == o[1] } end
    return opts
  end, function(v)
    local c = R().Current()
    if c then c.roles[r.who] = v end
    if v ~= "mt" and v ~= "tank" and v ~= "healer" then R().DB().specs[r.who] = v end
    R().Changed()
  end)
  r.role:SetPoint("LEFT", 126, 0); r.role:SetHeight(24)
  r.role.tip = "Tonight's role. Tanks and healers get 20% more EP. Melee, caster or hunter also sets their main spec."
  r.stat = U.Dropdown(r, 120, function()
    local c, opts = R().Current(), {}
    for _, o in ipairs(STATUS_OPTS) do opts[#opts + 1] = { label = o[2], value = o[1], current = (c and c.status[r.who] or false) == o[1] } end
    return opts
  end, function(v) local c = R().Current(); if c then c.status[r.who] = v or nil end; R().Changed() end)
  r.stat:SetPoint("LEFT", r.role, "RIGHT", 4, 0); r.stat:SetHeight(24)
  r.ep = Text(r); r.ep:SetPoint("LEFT", r.stat, "RIGHT", 6, 0); r.ep:SetWidth(54); r.ep:SetJustifyH("RIGHT")
  r.swap = U.Button(r, "Swap", 60, function()
    local c = R().Current(); if not c then return end
    if c.swapped[r.who] then c.swapped[r.who] = nil elseif c.standby[r.who] then c.standby[r.who] = nil else c.swapped[r.who] = true end
    R().Changed()
  end)
  r.swap:SetHeight(24); r.swap:SetPoint("LEFT", r.ep, "RIGHT", 6, 0)
  peopleRows[i] = r
  return r
end

-- One standing: [rank] [name] [EP] [GP] [PR] [items]
local function StandRow(i)
  local r = standRows[i]
  if r then return r end
  r = CreateFrame("Button", nil, content); r:SetSize(W, 18)
  r.cols = {}
  local xs, ws = { 4, 30, 480, 580, 680, 790 }, { 24, 440, 80, 80, 80, 80 }
  for c = 1, 6 do
    local t = Text(r); t:SetPoint("LEFT", xs[c], 0); t:SetWidth(ws[c]); t:SetWordWrap(false)
    if c >= 3 then t:SetJustifyH("RIGHT") end
    r.cols[c] = t
  end
  local hl = r:CreateTexture(nil, "HIGHLIGHT"); hl:SetAllPoints(); hl:SetColorTexture(U.GOLDC[1], U.GOLDC[2], U.GOLDC[3], 0.12)
  r:SetScript("OnClick", function() if ns.MayRun() then ctl.adjWho = r.who; Refresh() end end)
  standRows[i] = r
  return r
end

-- One bid: [name] [bid] [role] [PR] [items tonight]
local function BidRow(i)
  local r = bidRows[i]
  if r then return r end
  r = CreateFrame("Frame", nil, content); r:SetSize(W, 18)
  r.t = Text(r); r.t:SetPoint("LEFT", 8, 0); r.t:SetWidth(W - 16)
  bidRows[i] = r
  return r
end

---------------------------------------------------------------------------
-- Shift-clicking an item while the item box has focus puts its link there
---------------------------------------------------------------------------
if ChatEdit_InsertLink then
  hooksecurefunc("ChatEdit_InsertLink", function(link)
    if ctl.itemBox and ctl.itemBox:HasFocus() and link then ctl.itemBox:SetText(link); ctl.itemBox:ClearFocus(); ctl.row = nil; Refresh() end
  end)
end

-- Items in the open loot window (master looter), shown as "Put up for bids" buttons.
local lootItems = {}
local function ReadLoot()
  wipe(lootItems)
  for i = 1, (GetNumLootItems and GetNumLootItems() or 0) do
    local link = GetLootSlotLink and GetLootSlotLink(i)
    local _, quality = link and ns.ItemInfo(link)
    if link and quality and quality >= 3 then lootItems[#lootItems + 1] = link end
  end
  Refresh()
end
ns.On("LOOT_OPENED", function() ns.After(0.2, ReadLoot) end)
ns.On("LOOT_CLOSED", function() wipe(lootItems); Refresh() end)

---------------------------------------------------------------------------
-- Filling it in
---------------------------------------------------------------------------
local function GuildOnlineNotInRaid()
  local inRaid = {}
  local c = R().Current()
  for i = 1, (GetNumGroupMembers() or 0) do local n = GetRaidRosterInfo(i); if n then inRaid[ns.Short(n)] = true end end
  local out = {}
  for i = 1, (GetNumGuildMembers() or 0) do
    local name, _, _, _, _, _, _, _, online = GetGuildRosterInfo(i)
    name = ns.Short(name)
    if name and not inRaid[name] and not inRaid[First(name)] and not (c and (c.standby[name] or c.swapped[name])) then
      out[#out + 1] = { name = name, online = online }
    end
  end
  table.sort(out, function(a, b) if a.online ~= b.online then return a.online end return a.name < b.name end)
  return out
end

local function Sorted()
  local d, list = R().DB(), {}
  local src = d.standings
  if not next(src) and ns.db.standingsSeen then
    for main, v in pairs(ns.db.standingsSeen.s or {}) do list[#list + 1] = { name = main, ep = v[1], gp = v[2], items = nil } end
  else
    for main, s in pairs(src) do list[#list + 1] = { name = main, ep = s.ep or 0, gp = s.gp or 100, items = s.items } end
  end
  for _, s in ipairs(list) do s.pr = s.ep / math.max(1, s.gp) end
  table.sort(list, function(a, b) if a.pr ~= b.pr then return a.pr > b.pr end return a.name < b.name end)
  return list
end

function U.RefreshRaid()
  if not content or not page:IsShown() then return end
  local officer = ns.MayRun()                    -- 1.30.0: Captains and up, and the Raid Leader (Trust.lua)
  local c = R().Current()
  local d = R().DB()

  -- Top: my points and the raid's state
  local myEP, myGP = R().Mine()
  local lines = {}
  lines[#lines + 1] = GOLD .. "Your points:|r " .. (myEP and (myEP .. " EP, " .. myGP .. " GP, priority " .. string.format("%.2f", myEP / math.max(1, myGP))) or GREY .. "none yet. They show up after your first raid.|r")
  if c then
    local bosses = {}
    for _, b in ipairs(c.bosses) do bosses[#bosses + 1] = b.name end
    lines[#lines + 1] = GOLD .. "Raid running:|r " .. c.instance .. GREY .. ", started " .. date("%I:%M %p", c.started):gsub("^0", "") .. " by " .. First(c.by) .. "|r"
    lines[#lines + 1] = GREY .. "On-time check (5:50 PM Eastern): |r" .. (c.cutoffDone and GREEN .. "done|r" or "waiting") ..
      GREY .. "   Bosses: |r" .. (#bosses > 0 and table.concat(bosses, ", ") or "none yet") ..
      (c.progression and ("   " .. GOLD .. "Progression night|r") or "")
  elseif officer then
    lines[#lines + 1] = GREY .. "No raid running. It starts on its own when a raid leader or assistant who's an officer zones into a raid, or use Start raid.|r"
  end
  if R().chatHidden then lines[#lines + 1] = RED .. "The game hid raid chat from the add-on during combat, so bids typed then weren't seen. Add them with the buttons below.|r" end
  status:SetText(table.concat(lines, "\n"))
  y = -4 - status:GetStringHeight() - 12
  -- Anyone can let the officers know they'll be late (counts as late with notice).
  if not ctl.late then
    ctl.late = U.Button(content, "I'll be late tonight", 170, function() R().TellLate() end)
    ctl.late.tip = "Lets the officers' add-ons know, so you're marked late with notice (you only miss the on-time EP). It has to be before 5:00 PM Eastern on raid day."
  end
  local told = ns.db.lateSent == ns.Eastern().day
  ctl.late.label:SetText(told and "Officers know you'll be late" or "I'll be late tonight")
  Place(ctl.late, 0, 34)

  -- Who the Raid Leader is. Only the Guild Leader and Captains get the drop-down.
  local lead, captain = ns.Trust.RaidLeader(), ns.Trust.IsCaptain(ns.Me())
  if captain and not ctl.lead then
    ctl.lead = U.Dropdown(content, 270, ns.Trust.Choices, function(v) ns.Trust.SetRaidLeader(v or nil); Refresh() end)
    ctl.lead.tip = "The Raid Leader can change loot points and announcements, like a Captain."
  end
  if ctl.lead then
    ctl.lead:SetShown(captain)
    ctl.lead.label:SetText("Raid Leader: " .. (lead or "pick one"))
    ctl.lead:ClearAllPoints(); ctl.lead:SetPoint("LEFT", ctl.late, "RIGHT", 10, 0)
  end

  local section = 0
  local function Sec(text) section = section + 1; H(section, text) end

  if officer then
    -- Controls
    if not ctl.start then
      ctl.start = U.Button(content, "Start raid", 120, function() if R().Current() then R().End() else R().Start() end; Refresh() end)
      ctl.prog = CreateFrame("CheckButton", nil, content, "UICheckButtonTemplate"); ctl.prog:SetSize(24, 24)
      ctl.progText = Text(content); ctl.progText:SetPoint("LEFT", ctl.prog, "RIGHT", 4, 0); ctl.progText:SetText("Progression night (100 EP per full hour on a boss we've never killed)")
      ctl.prog:SetScript("OnClick", function(self) local cc = R().Current(); if cc then cc.progression = self:GetChecked() and true or false; R().Changed() end end)
    end
    ctl.start.label:SetText(c and "End raid" or "Start raid")
    ctl.start.tip = c and "Gives everyone still here the 50 EP for staying to the end, applies late penalties, and saves the raid to history." or "Starts tracking attendance, bosses and loot."
    Place(ctl.start, 0, 32)
    if c then ctl.prog:SetChecked(c.progression); Place(ctl.prog, 0, 30); ctl.progText:Show() else ctl.prog:Hide(); ctl.progText:Hide() end

    if c then
      -- Loot
      Sec("Loot")
      local b = R().bid
      if not ctl.itemBox then
        ctl.itemBox = Box(content, 300)
        ctl.itemBox:SetScript("OnEditFocusGained", function(self) self:HighlightText() end)
        ctl.itemHint = Text(content, "GameFontDisableSmall"); ctl.itemHint:SetPoint("LEFT", ctl.itemBox, "LEFT", 10, 0)
        ctl.itemBox:SetScript("OnTextChanged", function(self) ctl.itemHint:SetShown(self:GetText() == "") end)
        ctl.itemHint:SetText("Click here, then shift-click an item")
        ctl.rowDrop = U.Dropdown(content, W - 10, function()
          local opts = {}
          for _, row in ipairs(R().ROWS) do opts[#opts + 1] = { label = row.label, value = row.key, current = ctl.row == row.key } end
          return opts
        end, function(v) ctl.row = v; Refresh() end)
        ctl.open = U.Button(content, "Open bids (" .. R().RULES.bidSeconds .. " seconds)", 200, function()
          local link = ctl.itemBox:GetText()
          if link and link:find("|Hitem:") then R().OpenBid(link, ctl.row); ctl.itemBox:SetText("") else ns.Print("put an item in the box first: click the box, then shift-click the item.") end
        end)
        ctl.priceText = Text(content, "GameFontDisableSmall"); ctl.priceText:SetWidth(W - 220)
      end
      if b then
        ctl.itemBox:Hide(); ctl.itemHint:Hide(); ctl.rowDrop:Hide(); ctl.open:Hide(); ctl.priceText:Hide()
        for _, lb in ipairs(lootButtons) do lb:Hide() end
        local left = math.max(0, math.ceil(b.ends - GetTime()))
        Note(1, GOLD .. "Bidding on|r " .. b.link .. "\n" .. GREY .. ((R().ROWS[1] and (function() for _, row in ipairs(R().ROWS) do if row.key == b.row then return row.label end end end)()) or "") .. "|r" ..
          (b.closed and "" or ("\n" .. left .. " seconds left. Raiders type MS, MS OH, OS or ALT in raid chat.")))
        local names = {}
        for n in pairs(b.bids) do names[#names + 1] = n end
        table.sort(names, function(x, z) return (R().Priority(x)) > (R().Priority(z)) end)
        for i, n in ipairs(names) do
          local pr, ep, gp = R().Priority(n)
          local row = BidRow(i)
          row.t:SetText(First(n) .. "  " .. GOLD .. R().BID_LABEL[b.bids[n]] .. "|r  " .. GREY .. (R().SPEC_LABEL[R().Role(n)] or "?") .. "  PR " .. string.format("%.2f", pr) .. "  (" .. ep .. "/" .. gp .. ")|r")
          Place(row, 0, 18)
        end
        HideFrom(bidRows, #names + 1)
        if #names == 0 then Note(2, GREY .. "No bids yet.|r") end
        -- Add a bid by hand (for anyone whose chat the game hid, or who whispered it)
        if not ctl.bidWho then
          ctl.bidWho = U.Dropdown(content, 170, function()
            local opts = {}
            for i = 1, (GetNumGroupMembers() or 0) do local n = GetRaidRosterInfo(i); if n then opts[#opts + 1] = { label = First(n), value = n, current = ctl.bidName == n } end end
            return opts
          end, function(v) ctl.bidName = v; Refresh() end)
          ctl.bidKinds = {}
          for i, k in ipairs({ "ms", "msoh", "os", "alt" }) do
            local kb = U.Button(content, R().BID_LABEL[k], 62, function() if ctl.bidName then R().AddBid(ctl.bidName, k) end end)
            kb:SetHeight(24); kb.tip = "Adds this bid for the person picked on the left."
            ctl.bidKinds[i] = kb
          end
        end
        ctl.bidWho.label:SetText(ctl.bidName and First(ctl.bidName) or "Add a bid for...")
        Place(ctl.bidWho, 0, 0)
        for i, kb in ipairs(ctl.bidKinds) do kb:ClearAllPoints(); kb:SetPoint("LEFT", i == 1 and ctl.bidWho or ctl.bidKinds[i - 1], "RIGHT", 4, 0); kb:Show() end
        y = y - 34
        -- Result and award
        if not ctl.award then
          ctl.close = U.Button(content, "Close bids now", 130, function() R().CloseBid() end)
          ctl.award = U.Button(content, "Award", 170, function()
            local bb = R().bid; if not bb then return end
            local who = ctl.awardTo or bb.winner
            if not who then ns.Print("pick who gets it first."); return end
            local kind = (ctl.awardTo and bb.bids[ctl.awardTo]) or bb.kind or "ms"
            R().Award(who, kind, tonumber(ctl.gpBox:GetText()) or 0); ctl.awardTo = nil
          end)
          ctl.awardWho = U.Dropdown(content, 150, function()
            local opts = {}
            for i = 1, (GetNumGroupMembers() or 0) do local n = GetRaidRosterInfo(i); if n then n = ns.Short(n); opts[#opts + 1] = { label = First(n), value = n, current = ctl.awardTo == n } end end
            return opts
          end, function(v) ctl.awardTo = v; local bb = R().bid; if bb then ctl.gpBox:SetText(tostring(R().Cost(bb.link, v, bb.bids[v] or "ms") or "")) end; Refresh() end)
          ctl.awardWho.tip = "Give it to someone else, for a roll winner or a correction."
          ctl.gpBox = Box(content, 60, true)
          ctl.gpBox:HookScript("OnTextChanged", function(_, user) if user then ctl.gpTouched = true end end)
          ctl.gpLabel = Text(content, "GameFontDisableSmall"); ctl.gpLabel:SetPoint("LEFT", ctl.gpBox, "RIGHT", 4, 0); ctl.gpLabel:SetText("GP")
          ctl.cancel = U.Button(content, "Cancel", 80, function() R().CancelBid(); ctl.awardTo = nil end)
        end
        if not b.closed then
          Place(ctl.close, 0, 34); ctl.award:Hide(); ctl.awardWho:Hide(); ctl.gpBox:Hide(); ctl.gpLabel:Hide()
        else
          ctl.close:Hide()
          local who = ctl.awardTo or b.winner
          if b.winner and not ctl.awardTo then
            Note(3, GREEN .. "Winner by the rules: " .. First(b.winner) .. " (" .. R().BID_LABEL[b.kind] .. ")|r")
          elseif not b.winner then
            Note(3, GOLD .. "No main or off spec bids: " .. tostring(b.next) .. ".|r Pick the roll winner below.")
          end
          if not ctl.gpBox:HasFocus() and not ctl.gpTouched then
            ctl.gpBox:SetText(tostring((who and R().Cost(b.link, who, (b.bids[who]) or "ms")) or (b.cost or 0)))
          end
          ctl.award.label:SetText(who and ("Award to " .. First(who)) or "Award")
          ctl.awardWho.label:SetText(ctl.awardTo and First(ctl.awardTo) or "Someone else...")
          Place(ctl.award, 0, 0)
          ctl.awardWho:ClearAllPoints(); ctl.awardWho:SetPoint("LEFT", ctl.award, "RIGHT", 6, 0); ctl.awardWho:Show()
          ctl.gpBox:ClearAllPoints(); ctl.gpBox:SetPoint("LEFT", ctl.awardWho, "RIGHT", 6, 0); ctl.gpBox:Show(); ctl.gpLabel:Show()
          y = y - 34
        end
        Place(ctl.cancel, 0, 36)
      else
        if ctl.bidWho then ctl.bidWho:Hide(); for _, kb in ipairs(ctl.bidKinds) do kb:Hide() end end
        if ctl.award then ctl.award:Hide(); ctl.awardWho:Hide(); ctl.gpBox:Hide(); ctl.gpLabel:Hide(); ctl.close:Hide(); ctl.cancel:Hide() end
        HideFrom(bidRows, 1)
        ctl.gpTouched = nil
        -- Items in the open loot window
        for i, link in ipairs(lootItems) do
          local lb = lootButtons[i]
          if not lb then
            lb = U.Button(content, "", W - 10, function(self) ctl.itemBox:SetText(self.link); ctl.row = nil; Refresh() end)
            lb:SetHeight(24); lb.tip = "Put this item in the box below."
            lootButtons[i] = lb
          end
          lb.link = link; lb.label:SetText(link)
          Place(lb, 0, 28)
        end
        HideFrom(lootButtons, #lootItems + 1)
        Place(ctl.itemBox, 0, 30)
        ctl.itemHint:SetShown(ctl.itemBox:GetText() == "")
        local link = ctl.itemBox:GetText()
        local has = link:find("|Hitem:")
        if has and not ctl.row then ctl.row = R().GuessRow(link) end
        local rowLabel = "First call: pick an item"
        for _, row in ipairs(R().ROWS) do if row.key == ctl.row then rowLabel = row.label end end
        ctl.rowDrop.label:SetText(rowLabel)
        ctl.rowDrop.tip = "Who gets first call, from the Loot Rules. The add-on guesses from the item's stats; change it if it's wrong."
        Place(ctl.rowDrop, 0, 32)
        local price = has and R().Price(link)
        ctl.priceText:SetText(has and (price and ("Main spec " .. price .. " GP, off spec " .. math.ceil(price / 4) .. " GP") or "No set price. You'll type the GP when you award it.") or "")
        Place(ctl.open, 0, 0)
        ctl.priceText:ClearAllPoints(); ctl.priceText:SetPoint("LEFT", ctl.open, "RIGHT", 10, 0); ctl.priceText:Show()
        y = y - 36
        if #c.loot > 0 then
          local t = {}
          for _, l in ipairs(c.loot) do t[#t + 1] = First(l.winner) .. ": " .. l.item .. GREY .. " (" .. (R().BID_LABEL[l.bid] or l.bid or "") .. ", " .. l.gp .. " GP)|r" end
          Note(4, GOLD .. "Given out tonight|r\n" .. table.concat(t, "\n"))
        end
      end

      -- People
      Sec("Raiders tonight")
      Note(5, "Set tanks and healers so they get their 20%. Anyone who joins after the on-time check is marked late without notice; change it if they told us. Swap moves someone to swapped out (they keep everything).")
      local names = {}
      for i = 1, (GetNumGroupMembers() or 0) do local n = GetRaidRosterInfo(i); if n then names[#names + 1] = ns.Short(n) end end
      if #names == 0 then names[1] = ns.Me() end
      local full = {}
      for _, n in ipairs(names) do
        local f = n
        for i = 1, (GetNumGuildMembers() or 0) do local g = ns.Short((GetGuildRosterInfo(i))); if g == n or (g and g:sub(1, #n + 1) == n .. " ") then f = g; break end end
        full[#full + 1] = f
      end
      for n in pairs(c.standby) do full[#full + 1] = n end
      for n in pairs(c.swapped) do full[#full + 1] = n end
      for n, s in pairs(c.status) do if s == "noshow" then full[#full + 1] = n end end
      local seen = {}
      local i = 0
      for _, n in ipairs(full) do
        if not seen[n] then
          seen[n] = true; i = i + 1
          local r = PersonRow(i)
          r.who = n
          local tag = c.standby[n] and (GREY .. " standby|r") or c.swapped[n] and (GREY .. " swapped|r") or (c.status[n] == "noshow" and (RED .. " no-show|r")) or ""
          r.name:SetText(First(n) .. tag)
          r.role.label:SetText(R().SPEC_LABEL[R().Role(n)] or "?")
          r.stat.label:SetText(STATUS_LABEL[c.status[n]] or (c.onTime[n] and "On time" or "Here"))
          r.ep:SetText(GOLD .. R().TonightEP(n) .. "|r")
          r.swap.label:SetText((c.swapped[n] or c.standby[n]) and "Undo" or "Swap")
          Place(r, 0, 30)
        end
      end
      HideFrom(peopleRows, i + 1)
      if not ctl.standby then
        ctl.standby = U.Dropdown(content, 200, function()
          local opts = {}
          for _, m in ipairs(GuildOnlineNotInRaid()) do if #opts < 30 then opts[#opts + 1] = { label = (m.online and "" or GREY) .. m.name, value = m.name } end end
          return opts
        end, function(v) local cc = R().Current(); if cc then cc.standby[v] = true; cc.onTime[v] = cc.onTime[v] or not cc.cutoffDone; R().Changed() end end)
        ctl.standby.tip = "Someone ready to come in if needed. Standby earns the same EP."
        ctl.noshow = U.Dropdown(content, 200, function()
          local opts = {}
          for _, m in ipairs(GuildOnlineNotInRaid()) do if #opts < 30 then opts[#opts + 1] = { label = m.name, value = m.name } end end
          return opts
        end, function(v) local cc = R().Current(); if cc then cc.status[v] = "noshow"; R().Changed() end end)
        ctl.noshow.tip = "Signed up and didn't come or tell us: -50 EP when the raid ends."
      end
      ctl.standby.label:SetText("Add someone on standby...")
      ctl.noshow.label:SetText("Mark a no-show...")
      Place(ctl.standby, 0, 0)
      ctl.noshow:ClearAllPoints(); ctl.noshow:SetPoint("LEFT", ctl.standby, "RIGHT", 8, 0); ctl.noshow:Show()
      y = y - 36
    else
      for _, k in ipairs({ "itemBox", "itemHint", "rowDrop", "open", "priceText", "bidWho", "award", "awardWho", "gpBox", "gpLabel", "close", "cancel", "standby", "noshow" }) do if ctl[k] then ctl[k]:Hide() end end
      if ctl.bidKinds then for _, kb in ipairs(ctl.bidKinds) do kb:Hide() end end
      HideFrom(peopleRows, 1); HideFrom(bidRows, 1); HideFrom(lootButtons, 1)
    end
  end

  -- Standings (everyone)
  Sec("Standings")
  local list = Sorted()
  local hdr = StandRow(1)
  hdr.who = nil
  for k, v in ipairs({ "#", "Name", "EP", "GP", "PR", "Items" }) do hdr.cols[k]:SetText(GOLD .. v .. "|r") end
  Place(hdr, 0, 20)
  local me = R().Main(ns.Me())
  for i, s in ipairs(list) do
    local r = StandRow(i + 1)
    r.who = s.name
    local hi = (s.name == me) and GREEN or ""
    r.cols[1]:SetText(GREY .. i .. "|r"); r.cols[2]:SetText(hi .. s.name .. (hi ~= "" and "|r" or ""))
    r.cols[3]:SetText(s.ep); r.cols[4]:SetText(s.gp); r.cols[5]:SetText(string.format("%.2f", s.pr)); r.cols[6]:SetText(s.items or "")
    Place(r, 0, 18)
  end
  HideFrom(standRows, #list + 2)
  if #list == 0 then Note(6, GREY .. "Nobody has points yet. They start with the first raid.|r") end
  y = y - 6
  Note(7, GREY .. "Priority (PR) is EP divided by GP. Everyone starts at 100 GP. Every Tuesday, EP and GP drop 10% (GP never below 100)." ..
    (d.lastDecay and (" Last decay: " .. d.lastDecay .. ".") or "") .. "|r")

  -- Adjust (officers)
  if officer then
    Sec("Adjust points")
    Note(8, "Click a name in the standings, or pick one here. Every change is logged with your name and the reason.")
    if not ctl.adj then
      ctl.adj = U.Dropdown(content, 160, function()
        local opts = {}
        for _, s in ipairs(Sorted()) do opts[#opts + 1] = { label = s.name, value = s.name, current = ctl.adjWho == s.name } end
        for i = 1, (GetNumGuildMembers() or 0) do
          local n = ns.Short((GetGuildRosterInfo(i)))
          if n and not R().DB().standings[n] and #opts < 40 then opts[#opts + 1] = { label = GREY .. n, value = n } end
        end
        return opts
      end, function(v) ctl.adjWho = v; Refresh() end)
      ctl.adjEP = Box(content, 60, true); ctl.adjGP = Box(content, 60, true)
      ctl.adjEPl = Text(content, "GameFontDisableSmall"); ctl.adjEPl:SetText("EP"); ctl.adjEPl:SetPoint("BOTTOMLEFT", ctl.adjEP, "TOPLEFT", 4, 1)
      ctl.adjGPl = Text(content, "GameFontDisableSmall"); ctl.adjGPl:SetText("GP"); ctl.adjGPl:SetPoint("BOTTOMLEFT", ctl.adjGP, "TOPLEFT", 4, 1)
      ctl.adjWhy = Box(content, 150)
      ctl.adjWhyl = Text(content, "GameFontDisableSmall"); ctl.adjWhyl:SetText("Reason (attunement help, fix...)"); ctl.adjWhyl:SetPoint("BOTTOMLEFT", ctl.adjWhy, "TOPLEFT", 4, 1)
      ctl.adjGo = U.Button(content, "Apply", 64, function()
        local ep, gp = tonumber(ctl.adjEP:GetText()) or 0, tonumber(ctl.adjGP:GetText()) or 0
        local why = ns.Clean(ctl.adjWhy:GetText() or "")
        if not ctl.adjWho or (ep == 0 and gp == 0) then ns.Print("pick a name and type some EP or GP (use - to take away)."); return end
        if why == "" then ns.Print("add a reason so the log makes sense later."); return end
        if R().Adjust(ctl.adjWho, ep, gp, why) == false then return end
        R().Broadcast()
        ctl.adjEP:SetText(""); ctl.adjGP:SetText(""); ctl.adjWhy:SetText("")
      end)
      ctl.attune = U.Button(content, "+50 EP attunement help", 190, function()
        if not ctl.adjWho then ns.Print("pick a name first."); return end
        if R().Adjust(ctl.adjWho, 50, 0, "attunement help") then R().Broadcast() end
      end)
    end
    y = y - 14
    ctl.adj.label:SetText(ctl.adjWho or "Pick someone...")
    Place(ctl.adj, 0, 0)
    ctl.adjEP:ClearAllPoints(); ctl.adjEP:SetPoint("LEFT", ctl.adj, "RIGHT", 8, 0); ctl.adjEP:Show(); ctl.adjEPl:Show()
    ctl.adjGP:ClearAllPoints(); ctl.adjGP:SetPoint("LEFT", ctl.adjEP, "RIGHT", 6, 0); ctl.adjGP:Show(); ctl.adjGPl:Show()
    ctl.adjWhy:ClearAllPoints(); ctl.adjWhy:SetPoint("LEFT", ctl.adjGP, "RIGHT", 6, 0); ctl.adjWhy:Show(); ctl.adjWhyl:Show()
    ctl.adjGo:ClearAllPoints(); ctl.adjGo:SetPoint("LEFT", ctl.adjWhy, "RIGHT", 6, 0); ctl.adjGo:Show()
    y = y - 32
    Place(ctl.attune, 0, 36)

  else
    for _, k in ipairs({ "adj", "adjEP", "adjGP", "adjEPl", "adjGPl", "adjWhy", "adjWhyl", "adjGo", "attune", "start", "prog", "progText" }) do if ctl[k] then ctl[k]:Hide() end end
  end
  if ns.IsOfficer() then
    -- Change log and history
    local log = {}
    for i = #d.log, math.max(1, #d.log - 14), -1 do
      local e = d.log[i]
      log[#log + 1] = GREY .. date("%m/%d %I:%M%p", e.at) .. "|r " .. First(e.who) .. " " ..
        ((e.ep or 0) ~= 0 and (((e.ep > 0) and "+" or "") .. e.ep .. " EP ") or "") .. ((e.gp or 0) ~= 0 and (((e.gp > 0) and "+" or "") .. e.gp .. " GP ") or "") ..
        GREY .. e.why .. (e.by and (" · " .. First(e.by)) or "") .. "|r"
    end
    Sec("Recent changes")
    Note(9, #log > 0 and table.concat(log, "\n") or (GREY .. "Nothing yet.|r"))
    local hist = {}
    for i = 1, math.min(10, #d.history) do
      local h = d.history[i]
      hist[#hist + 1] = date("%m/%d", h.started) .. "  " .. h.instance .. GREY .. ": " .. #h.people .. " raiders, " .. #h.bosses .. " bosses, " .. #h.loot .. " items|r"
    end
    Sec("Past raids")
    Note(10, #hist > 0 and table.concat(hist, "\n") or (GREY .. "None yet.|r"))
  end
  for i = section + 1, #heads do heads[i]:Hide() end
  content:SetHeight(math.max(200, -y + 20))
end

-- While bidding is open, keep the countdown moving.
C_Timer.NewTicker(1, function() if R() and R().bid and page and page:IsShown() and not R().bid.closed then ns.Guard("raid tick", U.RefreshRaid)() end end)

---------------------------------------------------------------------------
-- The bid pop-up for raiders with the add-on
---------------------------------------------------------------------------
local popup, popupToken = nil, 0
function ns.ShowBidPopup(link, rowKey, from)
  -- 1.29.0: only a real item link, nothing else dressed up as one, since anybody in your group can send this.
  link = type(link) == "string" and link:match("^|c[%w:]+|Hitem:%d[^|]*|h%[[^|%]]+%]|h|r$")
  if not link then return end
  if not popup then
    popup = CreateFrame("Frame", "LastWatchBidPopup", UIParent, U.BT)
    popup:SetSize(330, 132)
    popup:SetPoint("TOP", 0, -160)
    popup:SetFrameStrata("DIALOG")
    U.Skin(popup, U.NAVY, U.GOLDC, 14)
    popup:SetMovable(true); popup:EnableMouse(true); popup:RegisterForDrag("LeftButton")
    popup:SetScript("OnDragStart", popup.StartMoving); popup:SetScript("OnDragStop", popup.StopMovingOrSizing)
    popup.title = Text(popup, "GameFontNormal"); popup.title:SetPoint("TOPLEFT", 14, -12); popup.title:SetText("Last Watch loot")
    popup.item = CreateFrame("Button", nil, popup); popup.item:SetPoint("TOPLEFT", 14, -32); popup.item:SetSize(300, 18)
    popup.itemText = Text(popup.item, "GameFontHighlight"); popup.itemText:SetPoint("LEFT"); popup.itemText:SetWidth(300); popup.itemText:SetWordWrap(false)
    popup.item:SetScript("OnEnter", function(self) GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); pcall(GameTooltip.SetHyperlink, GameTooltip, popup.link); GameTooltip:Show() end)
    popup.item:SetScript("OnLeave", function() GameTooltip:Hide() end)
    popup.row = Text(popup, "GameFontDisableSmall"); popup.row:SetPoint("TOPLEFT", 14, -54); popup.row:SetWidth(300)
    local words = { { "MS", "MS" }, { "MS OH", "MS OH" }, { "OS", "OS" }, { "ALT", "ALT" }, { "Pass", nil } }
    for i, w in ipairs(words) do
      local b = U.Button(popup, w[1], 58, function()
        if w[2] then ns.Raid.Say(w[2]) end
        popup:Hide()
      end)
      b:SetPoint("BOTTOMLEFT", 12 + (i - 1) * 62, 14)
      b.tip = w[2] and ("Says " .. w[2] .. " in raid chat for you.") or "Closes this without bidding."
    end
    popup.close = CreateFrame("Button", nil, popup, "UIPanelCloseButton"); popup.close:SetPoint("TOPRIGHT", -2, -2)
  end
  popup.link = link
  popup.itemText:SetText(link)
  local label = ""
  for _, r in ipairs(ns.Raid.ROWS) do if r.key == rowKey then label = r.label end end
  popup.row:SetText(label)
  popup:Show()
  popupToken = popupToken + 1
  local token = popupToken
  ns.After(ns.Raid.RULES.bidSeconds, function() if popupToken == token then popup:Hide() end end)
end
