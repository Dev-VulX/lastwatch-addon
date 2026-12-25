-- Last Watch: the Officers tab. Announcements: messages, timers, switches, and who's posting.
-- Changes are shared with the other officers' add-ons straight away.

local _, ns = ...
local U = ns.UI
local GOLD, GREY = "|cffd4af37", "|cff9d9d9d"

local page, content, rows, people, numbers, toggles, status
local ctl = {}   -- the page's buttons
local W = 500

local function A() return ns.Announce end
local function Changed() A().Changed(); U.RefreshOfficer() end

local function Box(parent, width, onCommit)
  local b = CreateFrame("EditBox", nil, parent, U.BT)
  b:SetSize(width, 24)
  U.Skin(b, { 0, 0, 0, 0.6 }, U.GOLDC, 10)
  b:SetFontObject(ChatFontNormal)
  b:SetTextInsets(8, 8, 0, 0)
  b:SetAutoFocus(false)
  b:SetScript("OnEscapePressed", function(self) self:ClearFocus(); U.RefreshOfficer() end)
  b:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
  b:SetScript("OnEditFocusLost", function(self) if self.dirty then self.dirty = false; onCommit(self, self:GetText()) end end)
  b:SetScript("OnTextChanged", function(self, user) if user then self.dirty = true end end)
  return b
end

local function Small(parent, label, onClick, tip)
  local b = U.Button(parent, label, 26, onClick)
  b:SetHeight(24)
  b.tip = tip
  return b
end

local function Check(parent, label, get, set)
  local c = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
  c:SetSize(24, 24)
  local t = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  t:SetPoint("LEFT", c, "RIGHT", 4, 0)
  t:SetText(label)
  c:SetScript("OnClick", function(self) set(self:GetChecked() and true or false); Changed() end)
  c.get = get
  return c
end

---------------------------------------------------------------------------
-- Building the page
---------------------------------------------------------------------------
function U.BuildOfficerPage(p)
  page = p
  local panel = CreateFrame("Frame", nil, p, U.BT)
  panel:SetPoint("TOPLEFT", 18, -4); panel:SetPoint("BOTTOMRIGHT", -18, 6)
  U.Skin(panel, U.PANEL, U.GOLDC, 12)
  local scroll = CreateFrame("ScrollFrame", nil, panel, "UIPanelScrollFrameTemplate")
  scroll:SetPoint("TOPLEFT", 10, -10); scroll:SetPoint("BOTTOMRIGHT", -30, 10)
  content = CreateFrame("Frame", nil, scroll)
  content:SetSize(W, 1200)
  scroll:SetScrollChild(content)

  status = content:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  status:SetPoint("TOPLEFT", 4, -4); status:SetWidth(W - 8); status:SetJustifyH("LEFT"); status:SetSpacing(3)
  rows, people, numbers, toggles = {}, {}, {}, {}
end

local y
local function Place(frame, x, h) frame:ClearAllPoints(); frame:SetPoint("TOPLEFT", content, "TOPLEFT", x, y); y = y - (h or 0) end

local headings = {}
local function H(i, text)
  local h = headings[i]
  if not h then h = U.Heading(content, text, 0, 0); headings[i] = h end
  h:SetText(text); Place(h, 4, 26); h:Show()
end
local notes = {}
local function Note(i, text)
  local n = notes[i]
  if not n then n = content:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall"); n:SetWidth(W - 10); n:SetJustifyH("LEFT"); notes[i] = n end
  n:SetText(text); Place(n, 6, 0); y = y - n:GetStringHeight() - 8; n:Show()
end

-- One message row: [on] [Note/MOTD] [text............] [^] [v] [x]
local function MessageRow(i)
  local r = rows[i]
  if r then return r end
  r = CreateFrame("Frame", nil, content); r:SetSize(W, 28)
  r.on = CreateFrame("CheckButton", nil, r, "UICheckButtonTemplate"); r.on:SetSize(24, 24); r.on:SetPoint("LEFT", 0, 0)
  r.on:SetScript("OnClick", function(self) r.msg.on = self:GetChecked() and true or false; Changed() end)
  r.kind = U.Button(r, "", 58, function() r.msg.kind = (r.msg.kind == "note") and "motd" or (r.msg.kind == "motd") and "ad" or "note"; Changed() end)
  r.kind:SetHeight(24); r.kind:SetPoint("LEFT", 26, 0)
  r.kind.tip = "Click to switch: Note (guild chat), MOTD (message of the day) or Ad (recruiting ad for General and Guild Recruitment)."
  r.text = Box(r, W - 26 - 62 - 92, function(_, text)
    text = ns.Clean(text or ""):gsub("^%s+", ""):gsub("%s+$", "")
    if r.msg.kind == "motd" and #text > 128 then text = text:sub(1, 128); ns.Print("message of the day trimmed to 128 characters (the game's limit).") end
    r.msg.text = text:sub(1, 250); Changed()
  end)
  r.text:SetPoint("LEFT", 88, 0)
  local function Move(d)
    local list = A().DB().messages
    local j = r.index + d
    if j < 1 or j > #list then return end
    list[r.index], list[j] = list[j], list[r.index]; Changed()
  end
  r.up = Small(r, "^", function() Move(-1) end, "Move up"); r.up:SetPoint("LEFT", r.text, "RIGHT", 4, 0)
  r.down = Small(r, "v", function() Move(1) end, "Move down"); r.down:SetPoint("LEFT", r.up, "RIGHT", 2, 0)
  r.del = Small(r, "x", function() table.remove(A().DB().messages, r.index); Changed() end, "Delete this message")
  r.del:SetPoint("LEFT", r.down, "RIGHT", 2, 0)
  rows[i] = r
  return r
end

-- One officer in the posting order, read-only: 1. Name  rank  what they're doing
local function OrderRow(i)
  local r = people[i]
  if r then return r end
  r = CreateFrame("Frame", nil, content); r:SetSize(W, 20)
  local function Col(x, w)
    local t = r:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    t:SetPoint("LEFT", x, 0); t:SetWidth(w); t:SetJustifyH("LEFT")
    if t.SetWordWrap then t:SetWordWrap(false) end
    return t
  end
  r.num, r.name, r.rank, r.state = Col(4, 24), Col(30, 190), Col(224, 120), Col(348, 148)
  people[i] = r
  return r
end

local NUMBERS = {
  { key = "noteGapMin", label = "Notes at least this many minutes apart", min = 15, max = 1440 },
  { key = "anyGapMin", label = "Announcements at least this many minutes after any other post", min = 1, max = 120 },
  { key = "seenEnough", label = "Someone has seen a note enough after this many times", min = 1, max = 50 },
  { key = "maxWaitHours", label = "When everyone online has seen it enough, wait this many hours", min = 1, max = 168 },
  { key = "settleMin", label = "Give someone who just logged in this many minutes first", min = 0, max = 60 },
  { key = "motdHours", label = "Change the message of the day every this many hours", min = 1, max = 168 },
  { key = "adMin", label = "Rest between recruiting ad rounds (minutes)", min = 15, max = 480 },
}
local TOGGLES = {
  { key = "notes", label = "Rotating notes in guild chat" },
  { key = "privateNotes", label = "Send notes as a private pop-up to add-on users instead of guild chat" },
  { key = "motd", label = "Rotate the message of the day" },
  { key = "calendar", label = "Calendar reminders (guild events)" },
  { key = "welcomes", label = "Welcome new members in guild chat (bundled, on time)" },
  { key = "welcomeWhisper", label = "Also whisper new members the Discord and website links, a minute after the welcome" },
  { key = "shoutouts", label = "Shout-outs: level 60, first and second epics, fully epicked out, anniversaries, donation thanks" },
}
local GOAL = { key = "adGoal", label = "people is enough: no ad boxes from there on (0 = always advertise)", min = 0, max = 1000 }

---------------------------------------------------------------------------
-- Officer notes (OfficerNotes.lua): [on] [text............] [Post now] [x]
---------------------------------------------------------------------------
local onRows, onCtl, sureId = {}, {}, nil
local function NoteRow(i)
  local r = onRows[i]
  if r then return r end
  local ON = ns.OfficerNotes
  r = CreateFrame("Frame", nil, content); r:SetSize(W, 28)
  r.on = CreateFrame("CheckButton", nil, r, "UICheckButtonTemplate"); r.on:SetSize(24, 24); r.on:SetPoint("LEFT", 0, 0)
  r.on:SetScript("OnClick", function(self) ON.SetOn(r.id, self:GetChecked()) end)
  r.text = Box(r, W - 26 - 124, function(self, text) ON.SetText(self.noteId or r.id, text); U.RefreshOfficer() end)
  r.text:SetMaxLetters(ON.MAXLEN)
  r.text:SetScript("OnEditFocusGained", function(self) self.noteId = r.id end)   -- the list can move while you type
  r.text:SetPoint("LEFT", 26, 0)
  r.post = U.Button(r, "Post now", 74, function()
    if ON.Post(r.id) then ns.Print("posted in officer chat.") else ns.Print("couldn't post that in officer chat.") end
  end)
  r.post:SetHeight(24); r.post:SetPoint("LEFT", r.text, "RIGHT", 4, 0)
  r.post.tip = "Says it in officer chat right now."
  r.del = Small(r, "x", function()
    if sureId == r.id then sureId = nil; ON.Remove(r.id)
    else
      local id = r.id
      sureId = id
      ns.After(5, function() if sureId == id then sureId = nil; U.RefreshOfficer() end end)
    end
    U.RefreshOfficer()
  end, "Deletes this note for every officer. Click twice.")
  r.del:SetWidth(42); r.del:SetPoint("LEFT", r.post, "RIGHT", 2, 0)
  onRows[i] = r
  return r
end

local function OfficerNotesSection()
  local ON = ns.OfficerNotes
  H(5, "Officer notes")
  Note(5, "Reminders for officers. These go in officer chat, never guild chat, and only officers' add-ons have them. Ticked ones post by themselves when another officer is on: one an hour at most, and the same one once a day at most. Edit a line and press Enter.")
  if not onCtl.box then
    local function AddIt()
      local ok, why = ON.Add(onCtl.box:GetText())
      if ok then onCtl.box:SetText(""); onCtl.box:ClearFocus() else ns.Print(why) end
      U.RefreshOfficer()
    end
    onCtl.box = CreateFrame("EditBox", nil, content, U.BT)
    local b = onCtl.box
    b:SetSize(W - 154, 24)
    U.Skin(b, { 0, 0, 0, 0.6 }, U.GOLDC, 10)
    b:SetFontObject(ChatFontNormal); b:SetTextInsets(8, 8, 0, 0); b:SetAutoFocus(false); b:SetMaxLetters(ON.MAXLEN)
    b.hint = content:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    b.hint:SetPoint("LEFT", b, "LEFT", 10, 0); b.hint:SetText("Type or paste a note for the officers")
    b:SetScript("OnTextChanged", function(self) self.hint:SetShown(self:GetText() == "") end)
    b:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    b:SetScript("OnEnterPressed", AddIt)
    onCtl.add = U.Button(content, "Add officer note", 146, AddIt)
    onCtl.add:SetHeight(24)
    onCtl.add.tip = "Adds it to every officer's list, switched on. To say it right away too, click Post now next to it."
  end
  Place(onCtl.box, 0, 0)
  onCtl.add:ClearAllPoints(); onCtl.add:SetPoint("LEFT", onCtl.box, "RIGHT", 6, 0)
  y = y - 32
  local list = ON.List()
  for i, n in ipairs(list) do
    local r = NoteRow(i)
    r.id = n.id
    r.on:SetChecked(n.on)
    if not r.text:HasFocus() then r.text:SetText(n.text or ""); r.text:SetCursorPosition(0) end
    r.del.label:SetText(sureId == n.id and "Sure?" or "x")
    Place(r, 0, 30); r:Show()
  end
  for i = #list + 1, #onRows do onRows[i]:Hide() end
  if #list == 0 then Note(6, "None yet.") elseif notes[6] then notes[6]:Hide() end
  y = y - 10
end

---------------------------------------------------------------------------
-- Filling it in
---------------------------------------------------------------------------
-- [number] what it does
local function NumberRow(i, n, value)
  local row = numbers[i]
  if not row then
    row = CreateFrame("Frame", nil, content); row:SetSize(W, 28)
    row.box = Box(row, 60, function(self, t)
      local v = tonumber(t)
      if v then A().DB().set[n.key] = math.max(n.min, math.min(n.max, math.floor(v))) end
      Changed()
    end)
    row.box:SetPoint("LEFT", 0, 0); row.box:SetNumeric(true)
    row.label = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    row.label:SetPoint("LEFT", row.box, "RIGHT", 8, 0); row.label:SetWidth(W - 70); row.label:SetJustifyH("LEFT")
    row.label:SetText(n.label)
    numbers[i] = row
  end
  if not row.box:HasFocus() then row.box:SetText(tostring(value)) end
  Place(row, 0, 30); row:Show()
end

-- Your own ad boxes, and how many people the guild has
local function Lock(w, may) if w and w.SetEnabled then pcall(w.SetEnabled, w, may) end end
local function RecruitingSection(a)
  H(6, "Recruiting ads")
  Note(7, "The box is your own choice: ticking it changes nothing for the other officers. It only comes up while we have fewer people than the number below. Alts we know of don't count.")
  if not ctl.ads then
    ctl.ads = CreateFrame("CheckButton", nil, content, "UICheckButtonTemplate"); ctl.ads:SetSize(24, 24)
    local t = content:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    t:SetPoint("LEFT", ctl.ads, "RIGHT", 4, 0); t:SetText("Show me the ad box: General, then Guild Recruitment, 5 minutes apart")
    ctl.ads:SetScript("OnClick", function(self)
      A().DB().set.ads = self:GetChecked() and true or false   -- not shared, so no new settings revision
      ns.Log("announce", "your ad boxes switched " .. (self:GetChecked() and "on" or "off"))
      U.RefreshOfficer()
    end)
  end
  ctl.ads:SetChecked(a.set.ads and true or false); Place(ctl.ads, 0, 30)
  NumberRow("goal", GOAL, a.set.adGoal); Lock(numbers.goal.box, ns.MayRun())
  local need, people, goal, alts = A().NeedPeople()
  local line = not people and (GREY .. "Counting: the guild roster is still loading.|r")
    or (GOLD .. people .. " people|r right now, not counting " .. alts .. (alts == 1 and " alt" or " alts") .. ". " ..
        (goal <= 0 and "No limit set." or need and ((goal - people) .. " to go, so the ad box comes up.") or "That's enough, so the ad box stays away."))
  if people and not a.set.ads then line = line .. " " .. GREY .. "(Your ad box is off.)|r" end
  Note(8, line)
  y = y - 8
end

function U.RefreshOfficer()
  if not content or not page:IsShown() then return end
  local a = A().DB()
  local poster = A().Poster()
  local canMotd = CanEditMOTD and CanEditMOTD()
  local may = ns.MayRun()                          -- 1.30.0: everyone here can read it; Captains and the Raid Leader change it (Trust.lua)
  status:SetText(GOLD .. "Posting now:|r " .. (poster and (poster .. (poster == ns.Me() and GREY .. " (you)|r" or "")) or GREY .. "nobody|r") ..
    "\n" .. GREY .. "Settings revision " .. (a.rev or 0) .. (a.by and (" by " .. a.by) or "") .. ". Changes go to the other officers right away.|r" ..
    (canMotd and "" or ("\n|cffff8040This character can't set the message of the day, so it won't rotate it.|r")))
  if not may then status:SetText(status:GetText() .. "\n|cffff8040You can read these. Captains and the Raid Leader change them.|r") end
  y = -4 - status:GetStringHeight() - 14

  -- Messages
  H(1, "Messages for the guild")
  Note(1, "Notes go in guild chat with smart timing. Messages of the day rotate on their own timer (128 characters at most). Ads are recruiting posts for public chat: a box pops up and you click Post it. Edit a line and press Enter.")
  for i, msg in ipairs(a.messages) do
    local r = MessageRow(i)
    r.index, r.msg = i, msg
    r.on:SetChecked(msg.on)
    r.kind.label:SetText(msg.kind == "motd" and "MOTD" or msg.kind == "ad" and "Ad" or "Note")
    if not r.text:HasFocus() then r.text:SetText(msg.text or "") end
    for _, w in ipairs({ r.on, r.kind, r.text, r.up, r.down, r.del }) do Lock(w, may) end
    Place(r, 0, 30); r:Show()
  end
  for i = #a.messages + 1, #rows do rows[i]:Hide() end
  if not ctl.addNote then
    ctl.addNote = U.Button(content, "Add a note", 120, function()
      local d = A().DB(); table.insert(d.messages, { id = d.nextId, kind = "note", on = false, text = "New note (switch it on when it's ready)" }); d.nextId = d.nextId + 1; Changed()
    end)
    ctl.addMotd = U.Button(content, "Add a message of the day", 200, function()
      local d = A().DB(); table.insert(d.messages, { id = d.nextId, kind = "motd", on = false, text = "New message of the day" }); d.nextId = d.nextId + 1; Changed()
    end)
    ctl.postNow = U.Button(content, "Post a note now", 140, function()
      local d, m = A().DB(), ns.db.announceMem or {}
      for _, msg in ipairs(d.messages) do
        if msg.on and msg.kind == "note" then
          local best = msg
          for _, x in ipairs(d.messages) do if x.on and x.kind == "note" and (m.lastPost and (m.lastPost[x.id] or 0) < (m.lastPost[best.id] or 0)) then best = x end end
          A().Post(best.text, "note", best.id); break
        end
      end
    end)
    ctl.postNow.tip = "Posts the note that's been waiting longest, right now, skipping the timers. Handy for testing."
    ctl.addAd = U.Button(content, "Add a recruiting ad", 170, function()
      local d = A().DB(); table.insert(d.messages, { id = d.nextId, kind = "ad", on = false, text = "New recruiting ad (switch it on when it's ready)" }); d.nextId = d.nextId + 1; Changed()
    end)
    ctl.advertise = U.Button(content, "Advertise now", 140, function() A().AdvertiseNow() end)
    ctl.advertise.tip = "Starts a round now: General first, then Guild Recruitment 5 minutes later (in a city)."
    ctl.test = U.Button(content, "Test: post every 5 seconds", 220, function()
      if A().Testing() then A().StopTest() else A().StartTest() end
    end)
    ctl.test.tip = "Posts your switched-on notes to guild chat every 5 seconds so you can watch it work. Click again to stop (it also stops by itself after 2 minutes). Your real timers aren't changed."
    ctl.testNote = content:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  end
  for _, w in ipairs({ ctl.addNote, ctl.addMotd, ctl.postNow, ctl.addAd, ctl.test }) do Lock(w, may) end
  Place(ctl.addNote, 0, 0); ctl.addMotd:ClearAllPoints(); ctl.addMotd:SetPoint("LEFT", ctl.addNote, "RIGHT", 8, 0)
  ctl.postNow:ClearAllPoints(); ctl.postNow:SetPoint("LEFT", ctl.addMotd, "RIGHT", 8, 0)
  y = y - 34
  Place(ctl.addAd, 0, 0); ctl.advertise:ClearAllPoints(); ctl.advertise:SetPoint("LEFT", ctl.addAd, "RIGHT", 8, 0)
  y = y - 34
  local testing = A().Testing()
  if ctl.test.label then ctl.test.label:SetText(testing and "Stop test" or "Test: post every 5 seconds")
  elseif ctl.test.SetText then ctl.test:SetText(testing and "Stop test" or "Test: post every 5 seconds") end
  Place(ctl.test, 0, 0)
  ctl.testNote:ClearAllPoints(); ctl.testNote:SetPoint("LEFT", ctl.test, "RIGHT", 10, 0)
  ctl.testNote:SetText(testing and "|cffff8040Testing: a note every 5 seconds|r" or (GREY .. "Real timers stay as they are.|r"))
  y = y - 40

  OfficerNotesSection()

  RecruitingSection(a)

  -- Switches
  H(2, "Switches")
  Note(9, "These are for the whole guild, so they're shared by all officers. On a new install they all start off.")
  for i, t in ipairs(TOGGLES) do
    local c = toggles[i]
    if not c then c = Check(content, t.label, nil, function(v) A().DB().set[t.key] = v end); toggles[i] = c end
    c:SetChecked(a.set[t.key] and true or false)
    Lock(c, may)
    Place(c, 0, 26); c:Show()
  end
  y = y - 8

  -- Timers
  H(3, "Timers")
  Note(2, "These are hard limits: nothing posts sooner, whatever the smart timing would like. Welcomes and shout-outs aren't held up by them; they're bundled instead.")
  for i, n in ipairs(NUMBERS) do
    NumberRow(i, n, a.set[n.key]); Lock(numbers[i].box, may)
  end
  y = y - 8

  -- Posting order: worked out from guild ranks, nothing to set up
  H(4, "Posting order")
  Note(3, "Goes by guild rank by itself. The highest rank online with the add-on does the posting, and the next one takes over when they log off. Same rank: alphabetical by name. To change who posts, change ranks in the guild.")
  local list = A().OrderList()
  local shown = math.min(#list, 25)
  for i = 1, shown do
    local p, r = list[i], OrderRow(i)
    r.num:SetText(GREY .. i .. ".|r")
    r.name:SetText((p.online and "" or GREY) .. p.name .. (p.online and "" or "|r"))
    r.rank:SetText(GREY .. (p.rank or "") .. "|r")
    r.state:SetText(p.posting and "|cff40ff40posting now|r" or p.addon and (GOLD .. "ready to take over|r") or p.online and (GREY .. "online, no add-on|r") or (GREY .. "offline|r"))
    Place(r, 0, 20); r:Show()
  end
  for i = shown + 1, #people do people[i]:Hide() end
  if shown == 0 then Note(4, GREY .. "The guild roster is still loading.|r") elseif notes[4] then notes[4]:Hide() end

  content:SetHeight(-y + 20)
end
