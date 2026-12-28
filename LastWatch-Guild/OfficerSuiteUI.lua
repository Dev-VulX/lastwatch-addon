-- Last Watch: the officer suite screens inside the Officers tab, the member card for officers,
-- the donation prompt and the daily digest.

local _, ns = ...
local U = ns.UI
local GOLD, GREY, GREEN, RED = "|cffd4af37", "|cff9d9d9d", "|cff40ff40", "|cffff6060"
local W = 500
local function O() return ns.Officer end
local function First(n) return tostring(n or ""):match("^(%S+)") or n end

local function Text(parent, font)
  local t = parent:CreateFontString(nil, "OVERLAY", font or "GameFontHighlight")
  t:SetJustifyH("LEFT")
  return t
end
local function Box(parent, width)
  local b = CreateFrame("EditBox", nil, parent, U.BT)
  b:SetSize(width, 24)
  U.Skin(b, { 0, 0, 0, 0.6 }, U.GOLDC, 10)
  b:SetFontObject(ChatFontNormal)
  b:SetTextInsets(8, 8, 0, 0)
  b:SetAutoFocus(false)
  b:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
  b:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
  return b
end
local function ClassHex(file)
  local c = file and RAID_CLASS_COLORS and RAID_CLASS_COLORS[tostring(file):upper()]
  if not c then return "|cffffffff" end
  return string.format("|cff%02x%02x%02x", c.r * 255, c.g * 255, c.b * 255)
end
local function Away(m)
  if m.online then return GREEN .. "online|r" end
  local d = math.floor(m.away or 0)
  if d < 1 then return "today" end
  return d .. (d == 1 and " day" or " days")
end

---------------------------------------------------------------------------
-- The Officers tab: a row of section buttons, each section a scrolling page
---------------------------------------------------------------------------
local SECTIONS = { "Roster", "Ranks & trials", "Donations", "Activity", "Announcements", "Tests", "Blacklist" }
local ORDER = { 1, 2, 3, 4, 7, 5, 6 }   -- how the buttons sit, left to right (Tests last)
local section = 1
local views, subButtons = {}, {}

local function ScrollView(parent)
  local panel = CreateFrame("Frame", nil, parent, U.BT)
  panel:SetPoint("TOPLEFT", 18, -36); panel:SetPoint("BOTTOMRIGHT", -18, 6)
  U.Skin(panel, U.PANEL, U.GOLDC, 12)
  local scroll = CreateFrame("ScrollFrame", nil, panel, "UIPanelScrollFrameTemplate")
  scroll:SetPoint("TOPLEFT", 10, -10); scroll:SetPoint("BOTTOMRIGHT", -30, 10)
  local content = CreateFrame("Frame", nil, scroll)
  content:SetSize(W, 1600)
  scroll:SetScrollChild(content)
  panel.content, panel.scroll = content, scroll
  panel.rows, panel.heads, panel.notes, panel.ctl = {}, {}, {}, {}
  return panel
end

-- Builds the Officers tab. The announcements page keeps its own builder (OfficerUI.lua).
function U.BuildOfficerTab(p)
  for i, label in ipairs(SECTIONS) do
    local b = U.Tab(p, label, i == 2 and 110 or (i == 5 and 118 or (i == 6 and 70 or 84)), function() section = i; U.RefreshOfficerTab() end)
    b:SetHeight(24)
    subButtons[i] = b
  end
  for at, i in ipairs(ORDER) do
    if at == 1 then subButtons[i]:SetPoint("TOPLEFT", 18, -4) else subButtons[i]:SetPoint("LEFT", subButtons[ORDER[at - 1]], "RIGHT", 4, 0) end
  end
  for i = 1, 4 do views[i] = ScrollView(p) end
  local ann = CreateFrame("Frame", nil, p)
  ann:SetPoint("TOPLEFT", 0, -32); ann:SetPoint("BOTTOMRIGHT", 0, 0)
  views[5] = ann
  if U.BuildOfficerPage then U.BuildOfficerPage(ann) end
  views[6] = U.BuildTestsSection(p)
  views[7] = ScrollView(p)
end

-- 1.12.8: Tests live here now, officers only (they used to be two buttons at the top of the window for everyone).
-- One big Run all button for the full add-on test, plus the test checklist.
function U.BuildTestsSection(p)
  local v = CreateFrame("Frame", nil, p, U.BT)
  v:SetPoint("TOPLEFT", 18, -36); v:SetPoint("BOTTOMRIGHT", -18, 6)
  U.Skin(v, U.PANEL, U.GOLDC, 12)
  local head = U.Heading(v, "Test the add-ons", 18, -16)
  local how = Text(v, "GameFontHighlight")
  how:SetPoint("TOPLEFT", 18, -46); how:SetWidth(W - 20); how:SetSpacing(3)
  how:SetText("Run all tries every feature of Last Watch, Tendwell and Stashwise, one at a time, spaced out so the game never " ..
    "throttles you. It takes a couple of minutes and pauses in combat. Your chat, guild and mail are left alone.\n\n" ..
    "When it's done, click Save for Claude in the window that opens. The game reloads and the report goes into your saved files.")
  local run = U.Button(v, "Run all", 180, function()
    if DevVulxCheckup then
      DevVulxCheckup.Show()
      if not DevVulxCheckup.Running() then DevVulxCheckup.Start() end
    elseif U.ShowDebug then U.ShowDebug() end
  end)
  run:SetHeight(34)
  run:SetPoint("TOPLEFT", how, "BOTTOMLEFT", 0, -18)
  run.tip = "Tests every feature of Last Watch, Tendwell and Stashwise and saves one report to send to Claude."
  v.alert = run:CreateTexture(nil, "OVERLAY")
  v.alert:SetSize(10, 10); v.alert:SetPoint("TOPRIGHT", -3, -3)
  v.alert:SetColorTexture(0.9, 0.2, 0.2, 1)
  v.alert:Hide()
  local list = U.Button(v, "Test checklist", 140, function() if ns.Tests then ns.Tests.Show() end end)
  list:SetPoint("LEFT", run, "RIGHT", 10, 0)
  list.tip = "Every feature, whether it's been tried, and whether it worked."
  local dot = Text(v, "GameFontDisableSmall")
  dot:SetPoint("TOPLEFT", run, "BOTTOMLEFT", 0, -10); dot:SetWidth(W - 20)
  v.dotNote = dot
  v:SetScript("OnShow", function(self)
    local errs = ns.db.debug and ns.db.debug.errors
    local n = errs and #errs or 0
    self.alert:SetShown(n > 0)
    U.RefreshErrors()
    self.dotNote:SetText(n > 0 and ("A red dot means the add-ons have " .. n .. (n == 1 and " error" or " errors") ..
      " saved. Clear them from the debug report (/lw debugreport) once they're fixed.") or "")
  end)
  -- 1.30.0: what broke on guildies' computers (ErrorShare.lua).
  U.Main(run)
  local eh = U.Heading(v, "Errors from other people", 18, -262)
  local sum = Text(v, "GameFontHighlight"); sum:SetPoint("TOPLEFT", 18, -286); sum:SetWidth(860)
  local rows = {}
  for i = 1, 6 do
    local t = Text(v, "GameFontHighlightSmall"); t:SetPoint("TOPLEFT", 18, -290 - i * 18); t:SetWidth(860); t:SetWordWrap(false)
    rows[i] = t
  end
  local copy = U.Button(v, "See them all", 140, function() if U.ShowDebug then U.ShowDebug() end end)
  copy:SetPoint("TOPRIGHT", -18, -256); copy.tip = "The debug report, with every error, where it happened and who it happened to. It's in your saved file too."
  local clear = U.Button(v, "Clear", 80, function(self)
    if self.sure then self.sure = nil; self.label:SetText("Clear"); ns.ErrorShare.Clear(); U.RefreshErrors(); return end
    self.sure = true; self.label:SetText("Sure?"); ns.After(4, function() self.sure = nil; self.label:SetText("Clear") end)
  end)
  clear:SetPoint("RIGHT", copy, "LEFT", -6, 0); clear.tip = "Empties this list on your computer, once they're fixed."
  function U.RefreshErrors()
    local all = ns.ErrorShare.List()
    sum:SetText(#all == 0 and (GREEN .. "None.|r " .. GREY .. (ns.ErrorShare.Mine() and "When one of our add-ons breaks for somebody who sends their errors, it shows up here." or "These only go to the person who makes the add-ons.") .. "|r")
      or (#all .. (#all == 1 and " error" or " different errors") .. ", newest first." .. GREY .. "  From people who switched it on.|r"))
    for i, t in ipairs(rows) do
      local e = all[i]
      if e then
        local names, n = ns.ErrorShare.People(e)
        t:SetText(GOLD .. e.a .. " " .. e.v .. "|r  " .. #names .. (#names == 1 and " person, " or " people, ") .. n .. (n == 1 and " time  " or " times  ") .. GREY .. e.m:gsub("\n.*", "") .. "|r")
      end
      t:SetShown(e ~= nil)
    end
    copy:SetShown(#all > 0); clear:SetShown(#all > 0)
  end
  U.testsHead = head
  return v
end

-- Layout helpers for one view
local V, y
local function Place(frame, x, h) frame:ClearAllPoints(); frame:SetPoint("TOPLEFT", V.content, "TOPLEFT", x, y); y = y - (h or 0); frame:Show() end
local hi, ni
local function H(text)
  hi = hi + 1
  local h = V.heads[hi] or U.Heading(V.content, text, 0, 0); V.heads[hi] = h
  h:SetText(text); Place(h, 4, 26)
end
local function Note(text)
  ni = ni + 1
  local n = V.notes[ni]
  if not n then n = Text(V.content, "GameFontHighlightSmall"); n:SetWidth(W - 10); n:SetSpacing(3); V.notes[ni] = n end
  n:SetText(text); Place(n, 6, 0); y = y - n:GetStringHeight() - 10
end
local function Begin(view) V, y, hi, ni = view, -4, 0, 0 end
local function Finish()
  for i = hi + 1, #V.heads do V.heads[i]:Hide() end
  for i = ni + 1, #V.notes do V.notes[i]:Hide() end
  V.content:SetHeight(math.max(200, -y + 20))
end

-- A clickable row of text (opens the member card)
local function Row(i, onClick)
  local r = V.rows[i]
  if not r then
    r = CreateFrame("Button", nil, V.content); r:SetSize(W, 20)
    r.cols = {}
    local hl = r:CreateTexture(nil, "HIGHLIGHT"); hl:SetAllPoints(); hl:SetColorTexture(U.GOLDC[1], U.GOLDC[2], U.GOLDC[3], 0.12)
    V.rows[i] = r
  end
  r:SetScript("OnClick", onClick)
  return r
end
local function Cols(r, specs)
  for i, s in ipairs(specs) do
    local t = r.cols[i]
    if not t then t = Text(r); t:SetWordWrap(false); r.cols[i] = t end
    t:ClearAllPoints(); t:SetPoint("LEFT", s[1], 0); t:SetWidth(s[2]); t:SetJustifyH(s[4] or "LEFT"); t:SetText(s[3]); t:Show()
  end
  for i = #specs + 1, #r.cols do r.cols[i]:Hide() end
end

---------------------------------------------------------------------------
-- Roster
---------------------------------------------------------------------------
-- "74 people in the guild  (12 alts not counted)", plus "6 to go to 90" if a number is set
function U.PeopleLine(short)
  local A = ns.Announce
  if not ns.IsOfficer() or not A or not A.People then return nil end
  local people, alts, bank = A.People()
  if not people then return nil end
  alts = (alts or 0) - (bank or 0)
  local goal = A.DB().set.adGoal or 0
  local text = GOLD .. people .. "|r" .. (people == 1 and " person" or " people") .. (short and "" or " in the guild")
  local more = {}
  if alts > 0 then more[1] = alts .. (alts == 1 and " alt" or " alts") .. " not counted" end
  if goal > 0 and not short then more[#more + 1] = people < goal and ((goal - people) .. " to go to " .. goal) or ("goal of " .. goal .. " reached") end
  return text .. (#more > 0 and (GREY .. "  (" .. table.concat(more, ", ") .. ")|r") or "")
end

local filter = { text = "", rank = nil, class = nil, inactive = false, mains = false, noAddon = false, sort = "rank" }

local function RefreshRoster()
  Begin(views[1])
  local c = V.ctl
  if not c.search then
    c.search = Box(V.content, 150)
    c.search:SetScript("OnTextChanged", function(self) filter.text = self:GetText():lower(); U.RefreshOfficerTab() end)
    c.hint = Text(V.content, "GameFontDisableSmall"); c.hint:SetPoint("LEFT", c.search, "LEFT", 10, 0); c.hint:SetText("Find a name")
    c.rank = U.Dropdown(V.content, 120, function()
      local opts, seen = { { label = "All ranks", value = false, current = not filter.rank } }, {}
      for _, m in ipairs(O().Roster()) do if not seen[m.rankIndex] then seen[m.rankIndex] = m.rank end end
      for i = 0, 9 do if seen[i] then opts[#opts + 1] = { label = seen[i], value = seen[i], current = filter.rank == seen[i] } end end
      return opts
    end, function(v) filter.rank = v or nil; U.RefreshOfficerTab() end)
    c.class = U.Dropdown(V.content, 110, function()
      local opts, seen = { { label = "All classes", value = false, current = not filter.class } }, {}
      for _, m in ipairs(O().Roster()) do if m.class and not seen[m.class] then seen[m.class] = true; opts[#opts + 1] = { label = m.class, value = m.class, current = filter.class == m.class } end end
      return opts
    end, function(v) filter.class = v or nil; U.RefreshOfficerTab() end)
    c.sort = U.Dropdown(V.content, 100, function()
      return { { label = "By rank", value = "rank", current = filter.sort == "rank" }, { label = "By name", value = "name", current = filter.sort == "name" },
               { label = "By level", value = "level", current = filter.sort == "level" }, { label = "Last online", value = "away", current = filter.sort == "away" } }
    end, function(v) filter.sort = v; U.RefreshOfficerTab() end)
    local function Chk(label, key, tip)
      local b = CreateFrame("CheckButton", nil, V.content, "UICheckButtonTemplate"); b:SetSize(22, 22)
      b.text = Text(V.content, "GameFontHighlightSmall"); b.text:SetPoint("LEFT", b, "RIGHT", 2, 0); b.text:SetText(label)
      b:SetScript("OnClick", function(self) filter[key] = self:GetChecked() and true or false; U.RefreshOfficerTab() end)
      return b
    end
    c.inactive = Chk("Away " .. O().INACTIVE_DAYS .. "+ days", "inactive")
    c.mains = Chk("Mains only", "mains")
    c.noAddon = Chk("No add-on", "noAddon")
  end
  -- 1.28.0: people, not characters: someone's alts and the bank character don't count (Announce.lua, A.People).
  c.people = c.people or Text(V.content, "GameFontNormalLarge")
  c.people:SetText(U.PeopleLine() or (GREY .. "Counting...|r"))
  Place(c.people, 4, 26)
  c.hint:SetShown(c.search:GetText() == "")
  Place(c.search, 0, 0)
  c.rank.label:SetText(filter.rank or "All ranks"); c.rank:ClearAllPoints(); c.rank:SetPoint("LEFT", c.search, "RIGHT", 6, 0); c.rank:Show()
  c.class.label:SetText(filter.class or "All classes"); c.class:ClearAllPoints(); c.class:SetPoint("LEFT", c.rank, "RIGHT", 4, 0); c.class:Show()
  local sortNames = { rank = "By rank", name = "By name", level = "By level", away = "Last online" }
  c.sort.label:SetText(sortNames[filter.sort]); c.sort:ClearAllPoints(); c.sort:SetPoint("LEFT", c.class, "RIGHT", 4, 0); c.sort:Show()
  y = y - 30
  c.inactive:SetChecked(filter.inactive); Place(c.inactive, 0, 0)
  c.mains:SetChecked(filter.mains); c.mains:ClearAllPoints(); c.mains:SetPoint("LEFT", c.inactive.text, "RIGHT", 16, 0); c.mains:Show()
  c.noAddon:SetChecked(filter.noAddon); c.noAddon:ClearAllPoints(); c.noAddon:SetPoint("LEFT", c.mains.text, "RIGHT", 16, 0); c.noAddon:Show()
  y = y - 30

  local list = {}
  for _, m in ipairs(O().Roster()) do
    local r = ns.db.members[m.name]
    local ok = true
    if filter.text ~= "" and not m.name:lower():find(filter.text, 1, true) then ok = false end
    if filter.rank and m.rank ~= filter.rank then ok = false end
    if filter.class and m.class ~= filter.class then ok = false end
    if filter.inactive and (m.online or m.away < O().INACTIVE_DAYS) then ok = false end
    if filter.mains and (ns.MainOf(m.name) or (m.rank or ""):lower() == "alt") then ok = false end
    if filter.noAddon and r and r.addon then ok = false end
    if ok then list[#list + 1] = m end
  end
  table.sort(list, function(a, b)
    if filter.sort == "name" then return a.name < b.name end
    if filter.sort == "level" then if a.level ~= b.level then return a.level > b.level end return a.name < b.name end
    if filter.sort == "away" then if a.away ~= b.away then return a.away > b.away end return a.name < b.name end
    if a.rankIndex ~= b.rankIndex then return a.rankIndex < b.rankIndex end
    if a.online ~= b.online then return a.online end
    return a.name < b.name
  end)
  local hdr = Row(1, function() end)
  Cols(hdr, { { 4, 230, GOLD .. "Name|r" }, { 240, 34, GOLD .. "Lvl|r", "RIGHT" }, { 300, 150, GOLD .. "Rank|r" }, { 470, 130, GOLD .. "Last on|r" }, { 620, 200, GOLD .. "Add-on|r" } })
  Place(hdr, 0, 22)
  -- 1.30.0: a hundred at a time, more as you scroll down.
  local key = table.concat({ filter.text, tostring(filter.rank), tostring(filter.class), tostring(filter.inactive), tostring(filter.mains), tostring(filter.noAddon), filter.sort }, "|")
  if V.key ~= key then
    if V.key then V.scroll:SetVerticalScroll(0) end
    V.key, V.showing = key, 100
  end
  local view = V
  if not V.more then
    V.more = true
    V.scroll:HookScript("OnVerticalScroll", function(self, at)
      if view.rest and (at or 0) + (self:GetHeight() or 0) > (view.content:GetHeight() or 0) - 200 then
        view.rest = nil; view.showing = view.showing + 100
        ns.After(0, U.RefreshOfficerTab)
      end
    end)
  end
  local shown = math.min(#list, V.showing)
  V.rest = #list > shown or nil
  for i = 1, shown do
    local m = list[i]
    local r = Row(i + 1, function() U.ShowOfficerCard(m.name) end)
    local rec = ns.db.members[m.name]
    local alt = (ns.MainOf(m.name) or (m.rank or ""):lower() == "alt") and (GREY .. " alt|r") or ""
    local ver = rec and rec.addon or (GREY .. "none|r")
    if rec and rec.addon and O().Older(rec.addon, ns.VERSION) then ver = RED .. rec.addon .. "|r" end
    r:SetWidth(870)
    Cols(r, { { 4, 230, ClassHex(m.file) .. m.name .. "|r" .. alt }, { 240, 34, tostring(m.level), "RIGHT" }, { 300, 150, m.rank or "" }, { 470, 130, Away(m) }, { 620, 200, ver } })
    Place(r, 0, 20)
  end
  for i = shown + 2, #V.rows do V.rows[i]:Hide() end
  y = y - 6
  Note(GREY .. (V.rest and (shown .. " of " .. #list .. ", scroll down for more") or (#list .. " shown")) .. ". Click anyone for their card: join date, trial, attendance, raid readiness and officer notes.|r")
  Finish()
end

---------------------------------------------------------------------------
-- Ranks & trials
---------------------------------------------------------------------------
local function ActionRow(i, m, text, buttons)
  local r = Row(i, function() U.ShowOfficerCard(m.name) end)
  Cols(r, { { 4, 300, ClassHex(m.file) .. First(m.name) .. "|r  " .. GREY .. text .. "|r" } })
  r.btns = rawget(r, "btns") or {}
  for j, b in ipairs(buttons) do
    local btn = r.btns[j]
    if not btn then btn = U.Button(r, "", 90, function(self) self.fn() end); btn:SetHeight(20); r.btns[j] = btn end
    btn.label:SetText(b[1]); btn.fn = b[2]; btn.tip = b[3]
    btn:SetWidth(b[4] or 90)
    btn:ClearAllPoints(); btn:SetPoint("RIGHT", r, "RIGHT", -((j - 1) * 96), 0); btn:Show()
  end
  for j = #buttons + 1, #r.btns do r.btns[j]:Hide() end
  r:SetHeight(24)
  return r
end

local function RefreshRanks()
  Begin(views[2])
  local s = O().Suggestions()
  local n = 0
  local function List(title, items, empty, buttons, explain)
    H(title)
    if explain then Note(GREY .. explain .. "|r") end
    if #items == 0 then Note(GREY .. empty .. "|r"); return end
    for _, it in ipairs(items) do
      n = n + 1
      local r = ActionRow(n, it.m, it.why or it.text or "", buttons(it))
      Place(r, 0, 26)
    end
  end
  List("Trials up for review", s.trials, "No trials due.", function(it)
    return { { "Reviewed", function() O().MarkReviewed(it.m.name) end, "Marks the trial as reviewed and adds an officer note." },
             { "Promote", function() O().Promote(it.m.name, true) end, "Opens the game's guild window: right-click them and choose Promote (Member)." } }
  end, "Recruits who've been here " .. O().TRIAL_DAYS .. " days.")
  for _, it in ipairs(s.trials) do it.why = it.days .. " days in the guild" end
  List("Ready for Raider", s.vanguard, "Nobody right now. Raider needs level 60 and 30 days in the guild.", function(it)
    return { { "Promote", function() O().Promote(it.m.name, true) end, "Opens the game's guild window: right-click them and choose Promote." } }
  end)
  for _, it in ipairs(s.inactive) do it.why = it.days .. " days away" .. (it.m.rank and (", " .. it.m.rank) or "") end
  List("Away " .. O().INACTIVE_DAYS .. "+ days", s.inactive, "Nobody has been away that long.", function(it)
    return { { "Noted", function() O().AddNote(it.m.name, "Followed up about being away.") end, "Adds an officer note that someone followed up. Nobody is moved or removed." } }
  end, "Flag only: nobody is moved or removed automatically.")
  for _, it in ipairs(s.outdated) do it.why = "has " .. it.version .. ", newest is " .. ns.VERSION end
  List("Older add-on", s.outdated, "Everyone with the add-on is up to date.", function(it)
    return { { "Whisper", function()
      local ok = ns.AutoWhisper("hey! there's a newer Last Watch Guild add-on (" .. ns.VERSION .. ") at lastwatch.gg/addon", it.m.name)
      ns.Log("officer", (ok and "nudged " or "couldn't whisper ") .. it.m.name)
    end, "Whispers them where to get the newest version.", 90 } }
  end)
  H("Corporal and up")
  Note(GREY .. "Officers decide those together. Each member's card shows their attendance and time in the guild.|r")
  for i = n + 1, #V.rows do V.rows[i]:Hide() end
  Finish()
end

---------------------------------------------------------------------------
-- Donations
---------------------------------------------------------------------------
local function RefreshDonations()
  Begin(views[3])
  local d = O().DB()
  local c = V.ctl
  local real = ns.GuildBank.Real()
  H(real and "Guild bank" or "Guild bank character")
  local gb, why = ns.GuildBank and ns.GuildBank.Status()
  if real then
    local s = ns.Bank.Shelves()
    Note(#s.items .. " kinds of items on the shelves. " .. GREY .. "Counted " .. date("%b %d, %I:%M %p", s.at) .. " by " .. tostring(s.by) .. ".\n" ..
      "Open the guild bank to count it again. It goes on the Guild Bank page of lastwatch.gg with the next upload.|r")
  elseif gb then
    Note(GOLD .. tostring(gb.name) .. "|r holds " .. #(gb.items or {}) .. " kinds of items. " ..
      (gb.bankRead and (GREY .. "Bank last read " .. date("%b %d, %I:%M %p", gb.bankRead) .. ".|r") or "|cffff8040Its bank hasn't been read yet: log in on it and open the bank once.|r") ..
      GREY .. "\nEverything on it goes on the Guild Bank page of lastwatch.gg with your next upload.|r")
  else
    Note("|cffff8040" .. tostring(why) .. "|r")
  end
  if real and c.gbDrop then c.gbDrop:Hide() end
  if not real and ns.GuildBank and ns.GuildBank.API() then
    if not c.gbDrop then
      c.gbDrop = U.Dropdown(V.content, 200, function()
        local cur = ns.GuildBank.PickedKey()
        local opts = { { label = "None", value = false, current = not cur } }
        for _, ch in ipairs(ns.GuildBank.Choices()) do opts[#opts + 1] = { label = ch.name .. (ch.level and ("  (" .. ch.level .. ")") or ""), value = ch.key, current = ch.key == cur } end
        return opts
      end, function(v) ns.GuildBank.Pick(v or nil); U.RefreshOfficerTab() end)
      c.gbDrop.tip = "Pick which of your characters is the guild bank. It's the same setting as on Stashwise's Settings tab."
    end
    local cur = ns.GuildBank.PickedKey()
    local label = "Pick the guild bank"
    for _, ch in ipairs(ns.GuildBank.Choices()) do if ch.key == cur then label = ch.name end end
    c.gbDrop.label:SetText(label)
    Place(c.gbDrop, 6, 34)
  end
  H("Guild bank fund")
  local fund = O().BankFund()
  if d.bankBought then
    Note("The guild bank has its first tab. " .. GOLD .. O().Money(fund) .. "|r in the bank.")
  else
    local pct = math.min(100, math.floor(fund / O().BANK_GOAL * 100))
    local bars = math.floor(pct / 5)
    Note(GOLD .. O().Money(fund) .. "|r of 100g  " .. GREEN .. string.rep("|", bars) .. "|r" .. GREY .. string.rep("|", 20 - bars) .. "|r  " .. pct .. "%")
  end
  local M = ns.Money
  Note(GREY .. (M.Known() and ("That's the gold in the guild bank, read " .. date("%b %d, %I:%M %p", M.DB().read) .. ". Who gave what is on the Guild bank tab, under Gold log.")
    or "Open the guild bank and click its Money Log once: the fund then shows the gold that's really in the bank.") .. "|r")
  if not c.bought then
    c.bought = CreateFrame("CheckButton", nil, V.content, "UICheckButtonTemplate"); c.bought:SetSize(22, 22)
    c.boughtText = Text(V.content, "GameFontHighlightSmall"); c.boughtText:SetPoint("LEFT", c.bought, "RIGHT", 2, 0)
    c.boughtText:SetText("The first guild bank tab has been bought")
    c.bought:SetScript("OnClick", function(self) local dd = O().DB(); dd.bankBought, dd.bt = self:GetChecked() and true or false, time(); O().Changed() end)
  end
  c.bought:SetChecked(d.bankBought); Place(c.bought, 0, 30)
  H("Donations")
  Note(GREY .. "Recorded when a guild member trades gold or materials to an officer and the officer says it's for the guild. Donors get a thank-you in guild chat (names only, no amounts).|r")
  local n = 0
  for i = #d.donations, 1, -1 do
    local x = d.donations[i]
    if not x.gone then
      n = n + 1
      local items = ns.DonationItemList and ns.DonationItemList(x.items) or {}
      local what = ((x.copper or 0) > 0 and O().Money(x.copper) or "")
      if #items > 0 then what = what .. (what ~= "" and ", " or "") .. table.concat(items, ", ") end
      local r = Row(n, function() end)
      Cols(r, { { 4, 70, GREY .. date("%m/%d", x.at) .. "|r" }, { 74, 100, First(x.from) }, { 176, 250, what }, { 430, 66, GREY .. "to " .. First(x.to) .. "|r" } })
      r.del = rawget(r, "del") or U.Button(r, "x", 20, function(self) local dx = self.x; dx.gone = true; O().Changed() end)
      r.del:SetHeight(18); r.del:SetPoint("RIGHT", 0, 0); r.del.x = x; r.del.tip = "Remove this entry (a mistake or not a donation)."; r.del:Show()
      Place(r, 0, 22)
    end
  end
  for i = n + 1, #V.rows do V.rows[i]:Hide() end
  if n == 0 then Note(GREY .. "None yet.|r") end
  -- Thank-you list (names only)
  local names = {}
  for i, n in ipairs(O().Donors()) do names[i] = First(n) end
  H("Thank-you list")
  Note(#names > 0 and table.concat(names, ", ") or (GREY .. "Empty for now.|r"))
  Finish()
end

---------------------------------------------------------------------------
-- Activity: the permanent record
---------------------------------------------------------------------------
-- 1.28.0: the permanent record (Records.lua). Click anyone for their whole history, past members too.
local function Q(t) return (t == nil or t == "") and (GREY .. "nothing|r") or ("\"" .. t .. "\"") end
local function By(e) return e.by and (GREY .. " by |r" .. e.by) or "" end
-- What happened, without the name in front.
local function What(e)
  local k = e.k
  if k == "join" then return GREEN .. "joined|r" .. (e.by and (GREY .. ", invited by |r" .. e.by) or "")
  elseif k == "leave" then return RED .. (e.u and "gone from the guild|r" .. GREY .. " (left or removed, nobody saw)|r" or "left|r")
  elseif k == "kick" then return RED .. "kicked|r" .. By(e)
  elseif k == "promote" then return GOLD .. "promoted|r" .. (e.to and (" to " .. e.to) or "") .. By(e)
  elseif k == "demote" then return GREY .. "demoted|r" .. (e.to and (" to " .. e.to) or "") .. By(e)
  elseif k == "rename" then return "changed name from " .. tostring(e.old)
  elseif k == "black" then return RED .. "on the blacklist|r" .. By(e) .. (e.why and (": " .. e.why) or "")
  elseif k == "unblack" then return GREEN .. "off the blacklist|r" .. By(e)
  elseif k == "note" or k == "onote" then return (k == "note" and "public note" or "officer note") .. By(e) .. ": " .. Q(e.old) .. GREY .. " is now |r" .. Q(e.new)
  elseif k == "lnote" then return "private note deleted" .. By(e) .. ": " .. Q(e.old) .. (e.from and (GREY .. " (written by |r" .. e.from .. GREY .. ")|r") or "")
  elseif k == "points" then
    local t = {}
    for _, x in ipairs({ { "EP", e.ep, e.e1, e.e2 }, { "GP", e.gp, e.g1, e.g2 } }) do
      if (x[2] or 0) ~= 0 then t[#t + 1] = (x[2] > 0 and "+" or "") .. x[2] .. " " .. x[1] .. GREY .. " (" .. (x[3] or "?") .. " to " .. (x[4] or "?") .. ")|r" end
    end
    return GOLD .. "loot points|r " .. (#t > 0 and table.concat(t, ", ") or "no change") .. (e.why and (": " .. e.why) or "") .. By(e)
  elseif k == "decay" then return GOLD .. "loot points|r " .. (e.why or "weekly decay")
  elseif k == "gold" then
    local for_ = { withdrawForTab = " to buy a tab", buyTab = " on a bank tab", repair = " on repairs", buyRename = " on a rename" }
    return RED .. ((e.what == "withdraw" or e.what == "withdrawForTab") and "took out|r " or "spent|r ") .. O().Money(e.m or 0) .. (for_[e.what] or "") .. GREY .. " (guild bank)|r"
  elseif k == "credit" then
    local s = "credit for " .. O().Money(e.m or 0) .. By(e) .. ": "
    if e.old ~= e.new then s = s .. Q(e.old) .. GREY .. " is now |r" .. Q(e.new) end
    if e.wo ~= e.why then s = s .. (e.old ~= e.new and ", " or "") .. "where it came from: " .. Q(e.wo) .. GREY .. " is now |r" .. Q(e.why) end
    return s
  elseif k == "motd" then return "message of the day changed" .. By(e) .. ": " .. Q(e.old) .. GREY .. " is now |r" .. Q(e.new) end
  return k
end
local SHOWS = { { false, "Everything" }, { "joins", "Joins" }, { "left", "Left and kicked" }, { "ranks", "Rank changes" }, { "notes", "Notes and message of the day" }, { "black", "Blacklist" }, { "points", "Loot points" }, { "gold", "Guild bank gold" } }
local showing = false
local function RefreshActivity()
  Begin(views[4])
  local c, R = V.ctl, ns.Records
  if not c.find then
    c.find = Box(V.content, 200)
    c.hint = Text(V.content, "GameFontDisableSmall"); c.hint:SetPoint("LEFT", c.find, "LEFT", 10, 0); c.hint:SetText("Find anyone, past members too")
    c.find:SetScript("OnTextChanged", function() U.RefreshOfficerTab() end)
    c.show = U.Dropdown(V.content, 210, function()
      local opts = {}
      for i, x in ipairs(SHOWS) do opts[i] = { label = x[2], value = x[1], current = showing == x[1] } end
      return opts
    end, function(v) showing = v; U.RefreshOfficerTab() end)
    c.leaveBox = CreateFrame("CheckButton", nil, V.content, "UICheckButtonTemplate"); c.leaveBox:SetSize(22, 22)
    c.leaveText = Text(V.content, "GameFontHighlightSmall"); c.leaveText:SetPoint("LEFT", c.leaveBox, "RIGHT", 2, 0)
    c.leaveText:SetText("Show me a box when someone leaves the guild")
    c.leaveBox:SetScript("OnClick", function(self) R.SetLeaveBox(self:GetChecked()) end)
    c.leftList = CreateFrame("CheckButton", nil, V.content, "UICheckButtonTemplate"); c.leftList:SetSize(22, 22)
    c.leftText = Text(V.content, "GameFontHighlightSmall"); c.leftText:SetPoint("LEFT", c.leftList, "RIGHT", 2, 0)
    c.leftText:SetText("When I log in, list in my chat everyone who left since I was last on")
    c.leftList:SetScript("OnClick", function(self) R.SetLeftList(self:GetChecked()) end)
  end
  H("What's happened in the guild")
  c.leaveBox:SetChecked(R.LeaveBox() and true or false)
  Place(c.leaveBox, 0, 26); c.leaveText:Show()
  c.leftList:SetChecked(R.LeftList() and true or false)
  Place(c.leftList, 0, 26); c.leftText:Show()
  c.hint:SetShown(c.find:GetText() == "")
  Place(c.find, 0, 0)
  for _, x in ipairs(SHOWS) do if x[1] == showing then c.show.label:SetText(x[2]) end end
  c.show:ClearAllPoints(); c.show:SetPoint("LEFT", c.find, "RIGHT", 8, 0); c.show:Show()
  y = y - 32
  local list, total = R.List(showing, c.find:GetText(), 60)
  for i, e in ipairs(list) do
    local guild = e.k == "motd" or e.k == "decay"
    local r = Row(i, function() if not guild then U.ShowHistory(e.n) end end)
    local line = GREY .. date("%m/%d/%y", e.t) .. "|r  " .. (guild and "" or ("|cffffffff" .. e.n .. "|r ")) .. What(e)
    Cols(r, { { 4, W - 12, line } })
    r:SetScript("OnEnter", function(self)
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      GameTooltip:AddLine(guild and "Last Watch" or e.n)
      GameTooltip:AddLine(date("%A, %b %d, %Y, %I:%M %p", e.t), 0.6, 0.6, 0.6)
      GameTooltip:AddLine(What(e), 1, 1, 1, true)
      if not guild then GameTooltip:AddLine("Click for their whole history.", 0.6, 0.6, 0.6) end
      GameTooltip:Show()
    end)
    r:SetScript("OnLeave", function() GameTooltip:Hide() end)
    Place(r, 0, 20)
  end
  for i = #list + 1, #V.rows do V.rows[i]:Hide() end
  y = y - 6
  if #list == 0 then Note(GREY .. (R.Count() == 0 and "Nothing yet. It fills in by itself from now on." or "Nothing matches that.") .. "|r")
  else Note(GREY .. (total > #list and ("The newest " .. #list .. " of " .. total .. ". Type a name to see older ones. ") or "") .. "Click a line for that person's history. Nobody can change or delete any of this.|r") end
  Note(GREY .. "When people are online is under Guild life > Busy hours now, where everybody can see it.|r")
  Finish()
end

---------------------------------------------------------------------------
-- Blacklist (Blacklist.lua): any officer can add or take off, every officer's add-on has the same list
---------------------------------------------------------------------------
local card       -- the member card (below)
local sureKey   -- the entry whose Remove has been clicked once
function U.RefreshBlacklist()
  Begin(views[7])
  local BL, c = ns.Blacklist, V.ctl
  H("Blacklist")
  Note("People who shouldn't be in Last Watch. Anyone kicked from the guild goes on it by themselves. If one of them joins, or you invite one, officers get told. Nobody is removed automatically.\n" ..
    GREY .. "Only officers see this list. It never goes to members or to the website.|r")
  if not c.name then
    local function Hinted(width, hint, max)
      local b = Box(V.content, width)
      b:SetMaxLetters(max)
      b.hint = Text(V.content, "GameFontDisableSmall"); b.hint:SetPoint("LEFT", b, "LEFT", 10, 0); b.hint:SetText(hint)
      b:SetScript("OnTextChanged", function(self) self.hint:SetShown(self:GetText() == "") end)
      return b
    end
    c.name = Hinted(170, "First and last name", 40)
    c.why = Hinted(236, "Why (required)", 160)
    local function AddThem()
      local ok, what, field = BL.Add(c.name:GetText(), c.why:GetText())
      if not ok then
        c.said = RED .. what .. "|r"
        if field == "why" then c.why:SetFocus() else c.name:SetFocus() end
      else
        c.said = GREEN .. (what == "added" and "Added." or "Already on the list. Reason updated.") .. "|r"
        c.name:SetText(""); c.why:SetText(""); c.name:ClearFocus(); c.why:ClearFocus()
      end
      local said = c.said
      ns.After(8, function() if c.said == said then c.said = nil; if section == 7 then U.RefreshOfficerTab() end end end)
      U.RefreshOfficerTab()
    end
    c.add = U.Button(V.content, "Add", 76, AddThem)
    c.add:SetHeight(24)
    c.add.tip = "Puts them on the list and shares it with every officer online. Officers who are away get it when they're on with one of you."
    c.name:SetScript("OnEnterPressed", function() c.why:SetFocus() end)
    c.name:SetScript("OnTabPressed", function() c.why:SetFocus() end)
    c.why:SetScript("OnTabPressed", function() c.name:SetFocus() end)
    c.why:SetScript("OnEnterPressed", AddThem)
    c.mark = CreateFrame("CheckButton", nil, V.content, "UICheckButtonTemplate"); c.mark:SetSize(22, 22)
    c.markText = Text(V.content, "GameFontHighlightSmall"); c.markText:SetPoint("LEFT", c.mark, "RIGHT", 2, 0)
    c.markText:SetText("Put (Blacklisted) in front of what they say in chat. Only you see it.")
    c.mark:SetScript("OnClick", function(self) ns.ChatNames.SetMark(self:GetChecked() and true or false) end)
    c.find = Hinted(170, "Find on the list", 40)
    c.find:SetScript("OnTextChanged", function(self) self.hint:SetShown(self:GetText() == ""); U.RefreshOfficerTab() end)
  end
  Place(c.name, 0, 0)
  c.why:ClearAllPoints(); c.why:SetPoint("LEFT", c.name, "RIGHT", 6, 0); c.why:Show()
  c.add:ClearAllPoints(); c.add:SetPoint("LEFT", c.why, "RIGHT", 6, 0); c.add:Show()
  y = y - 32
  c.mark:SetChecked(ns.ChatNames.MarkOn())
  Place(c.mark, 0, 26); c.markText:Show()
  Note(c.said or (GREY .. "You need a name and a reason, and every officer sees the reason. Type the whole name: first names aren't unique, so one alone only gives a \"could be\".|r"))

  local all, list = BL.List(), BL.List(c.find:GetText())
  local inGuild = {}
  for _, x in ipairs(BL.InGuild()) do inGuild[x.e.name] = x end
  H("On the list (" .. #all .. ")")
  c.find:SetShown(#all > 5 or c.find:GetText() ~= "")
  c.find.hint:SetShown(c.find:IsShown() and c.find:GetText() == "")
  if c.find:IsShown() then Place(c.find, 0, 32) end
  for i, e in ipairs(list) do
    local r = Row(i, function() c.name:SetText(e.name); c.why:SetText(e.why or "") end)
    r:SetHeight(38)
    r.name = rawget(r, "name") or Text(r, "GameFontNormal")
    r.name:SetPoint("TOPLEFT", 4, -4); r.name:SetWidth(W - 100); r.name:SetWordWrap(false)
    local x = inGuild[e.name]
    r.name:SetText("|cffffffff" .. e.name .. "|r" .. (x and ("  " .. RED .. (x.how == "name" and "in the guild now" or (x.sure and ("in the guild as " .. x.m.name) or ("could be " .. x.m.name))) .. "|r") or "") ..
      "  " .. GREY .. First(e.by) .. ", " .. date("%m/%d/%y", e.at) .. "|r")
    r.why = rawget(r, "why") or Text(r, "GameFontHighlightSmall")
    r.why:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", 0, -3); r.why:SetWidth(W - 100); r.why:SetWordWrap(false)
    r.why:SetText(e.why or "")
    r:SetScript("OnEnter", function(self)
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      GameTooltip:AddLine(e.name)
      GameTooltip:AddLine(e.why or "", 1, 1, 1, true)
      if e.alts and #e.alts > 0 then GameTooltip:AddLine("Alts we know of: " .. table.concat(e.alts, ", "), 1, 0.82, 0, true) end
      GameTooltip:AddLine("Click to change the reason.", 0.6, 0.6, 0.6)
      GameTooltip:Show()
    end)
    r:SetScript("OnLeave", function() GameTooltip:Hide() end)
    r.del = rawget(r, "del") or U.Button(r, "Remove", 80, function(self)
      local n = self.who
      if sureKey ~= n then
        sureKey = n
        ns.After(5, function() if sureKey == n then sureKey = nil; if section == 7 then U.RefreshOfficerTab() end end end)
      else
        sureKey = nil
        local ok, why = BL.Remove(n)
        c.said = ok and (GREEN .. n .. " is off the list.|r") or (RED .. tostring(why) .. "|r")
      end
      U.RefreshOfficerTab()
    end)
    r.del:SetHeight(22); r.del:ClearAllPoints(); r.del:SetPoint("RIGHT", -4, 0)
    r.del.who = e.name
    r.del.label:SetText(sureKey == e.name and "Sure?" or "Remove")
    r.del.tip = "Takes them off every officer's list. Click twice."
    Place(r, 0, 42)
  end
  for i = #list + 1, #V.rows do V.rows[i]:Hide() end
  if #all == 0 then Note(GREY .. "Nobody. Let's keep it that way.|r")
  elseif #list == 0 then Note(GREY .. "Nobody on the list matches that.|r") end
  Finish()
end

-- Opens the page with someone's name filled in (from their member card).
function U.BlacklistPerson(name)
  if card then card:Hide() end
  section = 7
  if not (LastWatchFrame and LastWatchFrame:IsShown()) then ns.ToggleWindow() end
  U.ShowTab(5)
  local c = views[7] and views[7].ctl
  if c and c.name then c.name:SetText(name); c.why:SetText(""); c.why:SetFocus() end
end

function U.OfficerSection(i) section = i; U.RefreshOfficerTab() end

function U.RefreshOfficerTab()
  if not views[1] then return end
  for i, b in ipairs(subButtons) do b.On(i == section) end
  for i, v in ipairs(views) do v:SetShown(i == section) end
  if section == 1 then RefreshRoster()
  elseif section == 2 then RefreshRanks()
  elseif section == 3 then RefreshDonations()
  elseif section == 4 then RefreshActivity()
  elseif section == 7 then U.RefreshBlacklist()
  elseif U.RefreshOfficer then U.RefreshOfficer() end
end

---------------------------------------------------------------------------
-- One person's whole history, here now or long gone
---------------------------------------------------------------------------
local hist
local function MakeHistory()
  local f = CreateFrame("Frame", "LastWatchHistory", UIParent, U.BT)
  f:SetSize(520, 460); f:SetPoint("CENTER", 0, 20); f:SetFrameStrata("DIALOG")
  if f.SetToplevel then f:SetToplevel(true) end
  U.Skin(f, U.NAVY, U.GOLDC, 16)
  f:SetMovable(true); f:EnableMouse(true); f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", f.StartMoving); f:SetScript("OnDragStop", f.StopMovingOrSizing)
  if UISpecialFrames then tinsert(UISpecialFrames, "LastWatchHistory") end
  local close = CreateFrame("Button", nil, f, "UIPanelCloseButton"); close:SetPoint("TOPRIGHT", -4, -4)
  f.title = Text(f, "GameFontNormalLarge"); f.title:SetPoint("TOPLEFT", 16, -16); f.title:SetWidth(460)
  f.info = Text(f, "GameFontHighlight"); f.info:SetPoint("TOPLEFT", 16, -44); f.info:SetWidth(488); f.info:SetSpacing(3)
  local scroll = CreateFrame("ScrollFrame", nil, f, "UIPanelScrollFrameTemplate")
  f.scroll = scroll
  local holder = CreateFrame("Frame", nil, scroll); holder:SetSize(460, 200); scroll:SetScrollChild(holder)
  f.holder = holder
  f.text = Text(holder, "GameFontHighlightSmall"); f.text:SetPoint("TOPLEFT", 0, 0); f.text:SetWidth(456); f.text:SetSpacing(5)
  f.main = U.Button(f, "Their main", 110, function() U.ShowHistory(f.mainName) end); f.main:SetPoint("BOTTOMLEFT", 16, 14)
  f.card = U.Button(f, "Member card", 110, function() local n = f.who; f:Hide(); U.ShowOfficerCard(n) end); f.card:SetPoint("BOTTOMRIGHT", -16, 14)
  return f
end

function U.ShowHistory(name)
  if not ns.IsOfficer() then return end
  hist = hist or MakeHistory()
  local list, brought, names = ns.Records.For(name)
  local here, last
  for _, m in ipairs(O().Roster()) do if names[m.name:lower()] then here = m end end
  if here then name = here.name end
  for _, e in ipairs(list) do if e.k == "leave" or e.k == "kick" then last = e end end
  hist.who = name
  hist.title:SetText(ClassHex(here and here.file) .. name .. "|r")
  local info = {}
  if here then info[1] = "Level " .. here.level .. " " .. (here.class or "") .. GREY .. "  ·  |r" .. (here.rank or "") .. GREY .. "  ·  |r" .. Away(here)
  else info[1] = RED .. "Not in the guild|r" .. (last and (GREY .. " since " .. date("%b %d, %Y", last.t) .. "|r") or "") end
  local bad, _, how = ns.Blacklist.Find(name, here and here.guid)
  if bad then local say = ns.Blacklist.Say(bad, how); info[#info + 1] = RED .. say:sub(1, 1):upper() .. say:sub(2) .. ":|r " .. ns.Blacklist.Describe(bad) end
  local main = ns.MainOf(name) or name
  local alts = ns.AltsOf(main)
  if main ~= name then info[#info + 1] = GOLD .. "Alt of:|r " .. main end
  if main == name and #alts > 0 then info[#info + 1] = GOLD .. "Alts:|r " .. table.concat(alts, ", ") end
  if #brought > 0 then
    local still = 0
    local on = {}
    for _, m in ipairs(O().Roster()) do on[m.name] = true; if m.guid then on[m.guid] = true end end
    local seen, t = {}, {}
    for _, e in ipairs(brought) do
      if not seen[e.n] then seen[e.n] = true; local now = on[e.n] or (e.g and on[e.g]); if now then still = still + 1 end; t[#t + 1] = now and e.n or (GREY .. e.n .. "|r") end
    end
    info[#info + 1] = GOLD .. "Brought in " .. #t .. ", " .. still .. " still here:|r " .. table.concat(t, ", ", 1, math.min(#t, 12)) .. (#t > 12 and (" and " .. (#t - 12) .. " more") or "")
  end
  hist.info:SetText(table.concat(info, "\n"))

  -- The record, plus the officer notes and donations this add-on already keeps (Captains and up).
  local rows = {}
  for _, e in ipairs(list) do rows[#rows + 1] = { e.t, What(e) } end
  if O().CanSeeNotes() then
    local d = O().DB()
    for n, p in pairs(d.people) do
      if names[n:lower()] then
        for _, x in ipairs(p.notes or {}) do if not x.gone then rows[#rows + 1] = { x.at or 0, "private note" .. GREY .. " by |r" .. tostring(x.by) .. ": " .. Q(x.text) } end end
      end
    end
    for _, x in ipairs(d.donations) do
      if not x.gone and x.from and names[x.from:lower()] then
        local items = ns.DonationItemList and ns.DonationItemList(x.items) or {}
        local what = ((x.copper or 0) > 0 and O().Money(x.copper) or "")
        if #items > 0 then what = what .. (what ~= "" and ", " or "") .. table.concat(items, ", ") end
        rows[#rows + 1] = { x.at or 0, GREEN .. "gave the guild|r " .. what }
      end
    end
  end
  table.sort(rows, function(a, b) return a[1] < b[1] end)
  local t = {}
  for i, r in ipairs(rows) do t[i] = GREY .. date("%b %d, %Y", r[1]) .. "|r   " .. r[2] end
  hist.text:SetText(#t > 0 and table.concat(t, "\n") or (GREY .. "Nothing written down yet. Anything that happens from now on shows here.|r"))
  hist.holder:SetHeight(math.max(100, hist.text:GetStringHeight() + 8))
  hist.scroll:ClearAllPoints()
  hist.scroll:SetPoint("TOPLEFT", 18, -44 - hist.info:GetStringHeight() - 16); hist.scroll:SetPoint("BOTTOMRIGHT", -36, 48)
  hist.mainName = main
  hist.main:SetShown(main ~= name); hist.card:SetShown(here ~= nil)
  hist:Show()
  if hist.Raise then hist:Raise() end
end

---------------------------------------------------------------------------
-- The member card for officers
---------------------------------------------------------------------------
local cardName
local function MakeCard()
  local f = CreateFrame("Frame", "LastWatchOfficerCard", UIParent, U.BT)
  f:SetSize(380, 470); f:SetPoint("CENTER", 300, 0); f:SetFrameStrata("DIALOG")
  U.Skin(f, U.NAVY, U.GOLDC, 16)
  f:SetMovable(true); f:EnableMouse(true); f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", f.StartMoving); f:SetScript("OnDragStop", f.StopMovingOrSizing)
  if UISpecialFrames then tinsert(UISpecialFrames, "LastWatchOfficerCard") end
  local close = CreateFrame("Button", nil, f, "UIPanelCloseButton"); close:SetPoint("TOPRIGHT", -4, -4)
  f.title = Text(f, "GameFontNormalLarge"); f.title:SetPoint("TOPLEFT", 16, -16); f.title:SetWidth(320)
  f.info = Text(f, "GameFontHighlight"); f.info:SetPoint("TOPLEFT", 16, -44); f.info:SetWidth(348); f.info:SetSpacing(3)
  f.joinedLabel = Text(f, "GameFontDisableSmall"); f.joinedLabel:SetText("Joined (YYYY-MM-DD)")
  f.joined = Box(f, 110)
  f.joined:SetScript("OnEnterPressed", function(self)
    self:ClearFocus()
    if O().SetJoined(cardName, self:GetText()) then U.ShowOfficerCard(cardName) else ns.Print("use the form 2026-12-10.") end
  end)
  f.up = U.Button(f, "Promote", 70, function() O().Promote(cardName, true) end)
  f.up.tip = "Opens the game's guild window. Right-click them there and choose Promote (the game only allows rank changes there)."
  f.black = U.Button(f, "Blacklist", 76, function() U.BlacklistPerson(cardName) end)
  f.black.tip = "Opens the blacklist with their name filled in. You still have to say why."
  f.down = U.Button(f, "Demote", 70, function() O().Promote(cardName, false) end)
  f.down.tip = "Opens the game's guild window. Right-click them there and choose Demote (the game only allows rank changes there)."
  f.notesHead = U.Heading(f, "Officer notes", 16, 0)
  f.history = U.Button(f, "History", 80, function() U.ShowHistory(cardName) end)
  f.history.tip = "Everything that's happened with them: joining, who invited them, ranks, notes, leaving."
  local scroll = CreateFrame("ScrollFrame", nil, f, "UIPanelScrollFrameTemplate")
  f.notesScroll = scroll
  local holder = CreateFrame("Frame", nil, scroll); holder:SetSize(320, 200); scroll:SetScrollChild(holder)
  f.notesHolder = holder
  f.notesText = Text(holder, "GameFontHighlightSmall")
  f.notesText:SetPoint("TOPLEFT", 0, 0); f.notesText:SetWidth(316); f.notesText:SetSpacing(3)
  f.noteBox = Box(f, 260)
  f.noteHint = Text(f, "GameFontDisableSmall"); f.noteHint:SetPoint("LEFT", f.noteBox, "LEFT", 10, 0); f.noteHint:SetText("Add a note (officers only)")
  f.noteBox:SetScript("OnTextChanged", function(self) f.noteHint:SetShown(self:GetText() == "") end)
  f.noteBox:SetScript("OnEnterPressed", function(self) O().AddNote(cardName, self:GetText()); self:SetText(""); self:ClearFocus(); U.ShowOfficerCard(cardName) end)
  f.addNote = U.Button(f, "Add", 70, function() O().AddNote(cardName, f.noteBox:GetText()); f.noteBox:SetText(""); U.ShowOfficerCard(cardName) end)
  return f
end

function U.ShowOfficerCard(name)
  card = card or MakeCard()
  cardName = name
  local m
  for _, x in ipairs(O().Roster()) do if x.name == name then m = x end end
  local rec = ns.db.members[name] or {}
  card.title:SetText(ClassHex(m and m.file or rec.class) .. name .. "|r")
  local joined, set = O().Joined(name)
  local days = O().DaysSince(joined)
  local a, t = O().Attendance(name)
  local lines = {}
  if m then lines[#lines + 1] = "Level " .. m.level .. " " .. (m.class or "") .. GREY .. "  ·  |r" .. (m.rank or "") .. GREY .. "  ·  |r" .. Away(m) end
  lines[#lines + 1] = GOLD .. "In the guild:|r " .. (days and (days .. " days") or "unknown") .. (set and "" or (GREY .. " (since the add-on first saw them; set the real date below)|r"))
  if m and (m.rank or ""):lower() == "recruit" then
    local p = O().DB().people[name]
    lines[#lines + 1] = GOLD .. "Trial:|r " .. ((p and p.reviewed) and "reviewed" or (days and days >= O().TRIAL_DAYS and (RED .. "due for review|r") or ((days and (O().TRIAL_DAYS - days) .. " days to go") or "?")))
  end
  lines[#lines + 1] = GOLD .. "Raids:|r " .. a .. " of the last " .. t .. " (4 weeks)"
  local main, noted = ns.MainOf(name), ns.AltsOf(name)
  if main then lines[#lines + 1] = GOLD .. "Alt of:|r " .. main
  elseif m and (m.rank or ""):lower() == "alt" then lines[#lines + 1] = GOLD .. "Alt of:|r " .. GREY .. "nobody named yet. Put the main's name in the officer note.|r" end
  if #noted > 0 then lines[#lines + 1] = GOLD .. "Alts:|r " .. table.concat(noted, ", ") end
  lines[#lines + 1] = GOLD .. "Add-on:|r " .. (rec.addon or (GREY .. "not installed|r"))
  if rec.ready then
    lines[#lines + 1] = GOLD .. "Onyxia attunement:|r " .. (rec.ready.ony and (GREEN .. "yes|r") or "no") .. GREY .. "   |r" .. GOLD .. "Fire resistance:|r " .. (rec.ready.fr or "?")
  end
  local bad, _, how = ns.Blacklist.Find(name, m and m.guid)
  if bad and ns.IsOfficer() then
    local say = ns.Blacklist.Say(bad, how)
    lines[#lines + 1] = RED .. say:sub(1, 1):upper() .. say:sub(2) .. ":|r " .. ns.Blacklist.Describe(bad)
  end
  card.info:SetText(table.concat(lines, "\n"))
  local top = -44 - card.info:GetStringHeight() - 22
  card.joinedLabel:ClearAllPoints(); card.joinedLabel:SetPoint("TOPLEFT", 18, top)
  card.joined:ClearAllPoints(); card.joined:SetPoint("TOPLEFT", 16, top - 14)
  if not card.joined:HasFocus() then card.joined:SetText(joined or "") end
  card.up:ClearAllPoints(); card.up:SetPoint("LEFT", card.joined, "RIGHT", 10, 0)
  card.down:ClearAllPoints(); card.down:SetPoint("LEFT", card.up, "RIGHT", 4, 0)
  card.black:ClearAllPoints(); card.black:SetPoint("LEFT", card.down, "RIGHT", 4, 0)
  card.black:SetShown(not (bad and how == "name") and name ~= ns.Me() and not ns.IsOfficerName(name))
  local canNotes = O().CanSeeNotes()
  card.notesHead:ClearAllPoints(); card.notesHead:SetPoint("TOPLEFT", 16, top - 54)
  card.history:ClearAllPoints(); card.history:SetPoint("TOPRIGHT", -16, top - 50); card.history:SetShown(ns.IsOfficer())
  card.notesScroll:ClearAllPoints(); card.notesScroll:SetPoint("TOPLEFT", 18, top - 80); card.notesScroll:SetPoint("BOTTOMRIGHT", -34, 50)
  local nl = {}
  local p = O().DB().people[name]
  for _, n in ipairs((p and p.notes) or {}) do
    if not n.gone then nl[#nl + 1] = GREY .. date("%m/%d/%y", n.at) .. " " .. First(n.by) .. ":|r " .. n.text end
  end
  card.notesText:SetText(canNotes and (#nl > 0 and table.concat(nl, "\n") or (GREY .. "No notes yet.|r")) or (GREY .. "Officer notes are for Captains and up.|r"))
  card.notesHolder:SetHeight(math.max(100, card.notesText:GetStringHeight() + 6))
  card.noteBox:ClearAllPoints(); card.noteBox:SetPoint("BOTTOMLEFT", 16, 16)
  card.addNote:ClearAllPoints(); card.addNote:SetPoint("LEFT", card.noteBox, "RIGHT", 6, 0)
  card.noteBox:SetShown(canNotes); card.addNote:SetShown(canNotes); card.noteHint:SetShown(canNotes and card.noteBox:GetText() == "")
  card:Show()
end

---------------------------------------------------------------------------
-- Donation prompt (after a trade from a guild member) and the daily digest
---------------------------------------------------------------------------
local prompt
-- Adds up stacks of the same item: three stacks of 20 bread read "60 Conjured Bread".
local function ItemList(list)
  local order, total = {}, {}
  for _, it in ipairs(list or {}) do
    local n = it.n or "?"
    if not total[n] then order[#order + 1] = n; total[n] = 0 end
    total[n] = total[n] + (it.c or 1)
  end
  local out = {}
  for _, n in ipairs(order) do out[#out + 1] = (total[n] > 1 and (total[n] .. " ") or "") .. n end
  return out
end
ns.DonationItemList = ItemList
function ns.ShowDonationPrompt(t)
  if not prompt then
    prompt = CreateFrame("Frame", "LastWatchDonation", UIParent, U.BT)
    prompt:SetSize(360, 120); prompt:SetPoint("TOP", 0, -200); prompt:SetFrameStrata("DIALOG")
    U.Skin(prompt, U.NAVY, U.GOLDC, 14)
    prompt.title = Text(prompt, "GameFontNormal"); prompt.title:SetPoint("TOPLEFT", 14, -12); prompt.title:SetText("Last Watch: donation?")
    prompt.text = Text(prompt, "GameFontHighlight"); prompt.text:SetPoint("TOPLEFT", 14, -34); prompt.text:SetWidth(332); prompt.text:SetSpacing(2)
    prompt.yes = U.Button(prompt, "Yes, for the guild", 150, function() O().RecordDonation(prompt.t); prompt:Hide() end)
    prompt.yes:SetPoint("BOTTOMLEFT", 14, 12)
    prompt.no = U.Button(prompt, "No, just a trade", 140, function() prompt:Hide() end)
    prompt.no:SetPoint("LEFT", prompt.yes, "RIGHT", 8, 0)
  end
  prompt.t = t
  local items = ItemList(t.items)
  local what = (t.copper or 0) > 0 and O().Money(t.copper) or ""
  if #items > 0 then what = what .. (what ~= "" and " and " or "") .. table.concat(items, ", ") end
  prompt.text:SetText(First(t.who) .. " gave you " .. what .. ". Record it as a donation to the guild?")
  -- 1.12.14: the box grows to fit the text, so nothing runs under the buttons.
  prompt:SetHeight(math.max(120, math.ceil(prompt.text:GetStringHeight()) + 34 + 12 + 22 + 14))
  ns.UI.ShowPrompt(prompt)
end

local digest
function ns.ShowDigest(items)
  if not digest then
    digest = CreateFrame("Frame", "LastWatchDigest", UIParent, U.BT)
    digest:SetSize(420, 160); digest:SetPoint("TOP", 0, -120); digest:SetFrameStrata("DIALOG")
    U.Skin(digest, U.NAVY, U.GOLDC, 14)
    digest:SetMovable(true); digest:EnableMouse(true); digest:RegisterForDrag("LeftButton")
    digest:SetScript("OnDragStart", digest.StartMoving); digest:SetScript("OnDragStop", digest.StopMovingOrSizing)
    digest.title = Text(digest, "GameFontNormal"); digest.title:SetPoint("TOPLEFT", 14, -12); digest.title:SetText("Last Watch: today for officers")
    digest.text = Text(digest, "GameFontHighlight"); digest.text:SetPoint("TOPLEFT", 14, -34); digest.text:SetWidth(392); digest.text:SetSpacing(4)
    digest.open = U.Button(digest, "Open Ranks & trials", 170, function()
      digest:Hide(); section = 2
      if not (LastWatchFrame and LastWatchFrame:IsShown()) then ns.ToggleWindow() end
      if ns.UI.ShowTab then ns.UI.ShowTab(5) end
    end)
    digest.open:SetPoint("BOTTOMLEFT", 14, 12)
    digest.close = U.Button(digest, "Close", 80, function() digest:Hide() end)
    digest.close:SetPoint("LEFT", digest.open, "RIGHT", 8, 0)
  end
  local t = {}
  for _, s in ipairs(items) do t[#t + 1] = "•  " .. s end
  digest.text:SetText(table.concat(t, "\n"))
  digest:SetHeight(digest.text:GetStringHeight() + 86)
  ns.UI.ShowPrompt(digest)
end

-- Someone on the blacklist is in the guild.
local alertBox
function ns.ShowBlacklistAlert(list)
  if not alertBox then
    local f = CreateFrame("Frame", "LastWatchBlacklistAlert", UIParent, U.BT)
    alertBox = f
    f:SetSize(420, 160); f:SetPoint("TOP", 0, -160); f:SetFrameStrata("DIALOG")
    U.Skin(f, U.NAVY, U.GOLDC, 14)
    f:SetMovable(true); f:EnableMouse(true); f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving); f:SetScript("OnDragStop", f.StopMovingOrSizing)
    f:SetScript("OnHide", function(self) self.list = nil end)
    f.title = Text(f, "GameFontNormal"); f.title:SetPoint("TOPLEFT", 14, -12); f.title:SetText("Last Watch: blacklist")
    f.text = Text(f, "GameFontHighlight"); f.text:SetPoint("TOPLEFT", 14, -34); f.text:SetWidth(392); f.text:SetSpacing(4)
    f.open = U.Button(f, "Open the blacklist", 160, function()
      f:Hide(); section = 7
      if not (LastWatchFrame and LastWatchFrame:IsShown()) then ns.ToggleWindow() end
      U.ShowTab(5)
    end)
    f.open:SetPoint("BOTTOMLEFT", 14, 12)
    f.guild = U.Button(f, "Open guild window", 140, function()
      local n = f.list and f.list[1] and f.list[1].m.name
      f:Hide()
      if n then O().OpenToRemove(n) end
    end)
    f.guild:SetPoint("LEFT", f.open, "RIGHT", 6, 0)
    f.guild.tip = "To remove them. The game only allows that in its own guild window."
    f.close = U.Button(f, "Close", 74, function() f:Hide() end)
    f.close:SetPoint("LEFT", f.guild, "RIGHT", 6, 0)
  end
  -- Another one while the box is still up: show them together.
  alertBox.list = alertBox.list or {}
  for _, x in ipairs(list) do table.insert(alertBox.list, x) end
  local t = {}
  for i = 1, math.min(5, #alertBox.list) do
    local x = alertBox.list[i]
    t[i] = RED .. x.m.name .. "|r is in the guild and is " .. ns.Blacklist.Say(x.e, x.how) .. ": " .. ns.Blacklist.Describe(x.e)
  end
  if #alertBox.list > 5 then t[#t + 1] = "And " .. (#alertBox.list - 5) .. " more." end
  t[#t + 1] = GREY .. "Nobody is removed automatically. That's done in the game's guild window.|r"
  alertBox.text:SetText(table.concat(t, "\n"))
  alertBox:SetHeight(alertBox.text:GetStringHeight() + 86)
  U.ShowPrompt(alertBox)
end

-- 1.28.0: boxes about someone who's gone. Kicked: only for the Guild Leader. Left: any officer who turned it on.
local newsBoxes = {}
local function NewsBox(key, title, list, foot)
  local f = newsBoxes[key]
  if not f then
    f = CreateFrame("Frame", "LastWatch" .. key .. "Alert", UIParent, U.BT)
    newsBoxes[key] = f
    f:SetSize(420, 140); f:SetPoint("TOP", 0, -160); f:SetFrameStrata("DIALOG")
    U.Skin(f, U.NAVY, U.GOLDC, 14)
    f:SetMovable(true); f:EnableMouse(true); f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving); f:SetScript("OnDragStop", f.StopMovingOrSizing)
    f.title = Text(f, "GameFontNormal"); f.title:SetPoint("TOPLEFT", 14, -12); f.title:SetText(title)
    f.text = Text(f, "GameFontHighlight"); f.text:SetPoint("TOPLEFT", 14, -34); f.text:SetWidth(392); f.text:SetSpacing(4)
    -- One person: their history. More than one: the list of everyone who left.
    f.open = U.Button(f, "See their history", 150, function()
      local l = f.list or {}
      f.list = nil; f:Hide()
      if #l == 1 then U.ShowHistory(l[1].n)
      elseif #l > 1 then
        section, showing = 4, "left"
        if not (LastWatchFrame and LastWatchFrame:IsShown()) then ns.ToggleWindow() end
        U.ShowTab(5)
      end
    end)
    f.open:SetPoint("BOTTOMLEFT", 14, 12)
    f.close = U.Button(f, "Close", 80, function() f.list = nil; f:Hide() end)
    f.close:SetPoint("LEFT", f.open, "RIGHT", 8, 0)
  end
  -- Another one while the box is up, or still waiting its turn behind another box: show them together.
  f.list = f.list or {}
  for _, e in ipairs(list) do table.insert(f.list, e) end
  local t = {}
  for i = 1, math.min(6, #f.list) do t[i] = ns.Records.Line(f.list[i]) end
  if #f.list > 6 then t[#t + 1] = "And " .. (#f.list - 6) .. " more, under Officers > Activity." end
  t[#t + 1] = GREY .. foot .. "|r"
  f.text:SetText(table.concat(t, "\n"))
  f.open.label:SetText(#f.list == 1 and "See their history" or "See everyone who left")
  f:SetHeight(f.text:GetStringHeight() + 86)
  U.ShowPrompt(f)
end
function ns.ShowKickAlert(list) NewsBox("Kick", "Last Watch: kicked from the guild", list, "Only you see this.") end
function ns.ShowLeftAlert(list) NewsBox("Left", "Last Watch: left the guild", list, "Turn this box off under Officers > Activity.") end
