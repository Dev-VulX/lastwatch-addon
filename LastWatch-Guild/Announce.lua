-- Last Watch: guild announcements.
--   * Rotating message of the day (for ranks allowed to set it)
--   * Calendar reminders ("Raid tonight at 6:00 PM, invites at 5:45")
--   * Rotating guild chat notes with smart timing and hard timers
--   * Welcomes and shout-outs (level 60, first and second epics, fully epicked out, guild anniversaries),
--     on time and bundled, never queued behind the timers
-- Only one add-on posts: the highest guild rank online with the add-on (same rank: alphabetical).
-- Officers' add-ons share the messages, settings and "who has seen what".

local _, ns = ...
local IsInGuild = ns.InGuild              -- Last Watch only (Core.lua)
local GetNumGuildMembers = ns.GuildCount   -- Last Watch only (Core.lua)
local A = {}
ns.Announce = A

---------------------------------------------------------------------------
-- Shared settings (synced between officers by revision number)
---------------------------------------------------------------------------
local DEFAULTS = {
  rev = 0,
  messages = {
    { id = 1, kind = "note", on = true, text = "Last Watch is recruiting all classes! Friends welcome. Details at lastwatch.gg" },
    { id = 2, kind = "note", on = true, text = "Need something crafted? Search the Crafters page on lastwatch.gg, or open the Last Watch add-on." },
    { id = 3, kind = "note", on = true, text = "Get the Last Watch add-on at lastwatch.gg/addon: crafters, stats, character cards and more." },
    { id = 4, kind = "motd", on = true, text = "Welcome to Last Watch! Raids and events start at 6 PM Eastern. lastwatch.gg" },
    { id = 5, kind = "motd", on = true, text = "Last Watch is recruiting! Tell your friends. lastwatch.gg" },
    { id = 6, kind = "ad", on = true, text = "Last Watch (Alliance, WoW Forever) is recruiting all classes! Raids, PvP, dungeons and good company, 18+. lastwatch.gg" },
  },
  nextId = 7,
  set = {
    noteGapMin = 60,        -- rotating notes at least this far apart (hard timer)
    anyGapMin = 5,          -- announcements at least this far from any other add-on post (hard timer)
    seenEnough = 5,         -- after this many times, someone has "seen it enough"
    maxWaitHours = 24,      -- when everyone online has seen it enough, wait this long before repeating it
    settleMin = 3,          -- someone who just logged in gets this long before a message goes out for them
    motdHours = 4,          -- message of the day changes this often
    adMin = 30,             -- after an ad has gone to every channel once, rest this long
    adStepMin = 5,          -- minutes between channels inside one round (General, then Guild Recruitment)
    adGoal = 0,             -- people we want in the guild, alts not counted: at this many, no ad boxes (0 = no limit)
    -- 1.27.0: a brand-new install starts with everything off; officers switch on what they want.
    -- Settings that are already saved are never touched (see KeepSaved).
    ads = false,            -- your own choice: never shared with the other officers
    notes = false, motd = false, calendar = false, welcomes = false, welcomeWhisper = false, shoutouts = false, privateNotes = false,
  },
}
-- What a missing switch meant before 1.27.0. Only used for settings saved by an older version, so nothing
-- that was running quietly stops after an update.
local BEFORE_127 = { ads = true, notes = true, motd = true, calendar = true, welcomes = true, welcomeWhisper = true, shoutouts = true }
local function KeepSaved(a)
  if a.keep127 then return end
  a.keep127 = true
  for k, v in pairs(BEFORE_127) do if a.set[k] == nil then a.set[k] = v end end
end
-- Each officer's own switches. Not sent, and ignored when an older version sends them.
local PERSONAL = { ads = true }

local function Copy(t) if type(t) ~= "table" then return t end local o = {} for k, v in pairs(t) do o[k] = Copy(v) end return o end

local OLD_AD = "Last Watch (Alliance, WoW Forever) is recruiting all classes! Raids, PvP, dungeons and good company, 18+. lastwatch.gg"
local AD_2 = "<Last Watch> is recruiting! Other guilds chase world firsts. We're here for what made classic great: the people. Still friends with folks we met in 2005, and making new ones. Raids, PvP, 18+. Whisper me or visit lastwatch.gg"
local AD_3 = "<Last Watch> is a brand-new guild, recruiting now! Started by friends who met in 2005, built for what made classic great: the people. Join early and help shape it. Raids, PvP, 18+. Whisper me or visit lastwatch.gg"
-- 1.8.2: "a new guild" added so a small roster is no surprise
local AD_4 = "<Last Watch>, a new guild, is recruiting! Other guilds chase world firsts. We're here for what made classic great: the people. Still friends with folks we met in 2005, and making new ones. Raids, PvP, 18+. Whisper me or visit lastwatch.gg"
local AD_5 = "<Last Watch>, a new guild, is recruiting! Other guilds chase world firsts. We're here for what made classic great: the people. Still friends with folks we met in 2005, and making new ones. Raids and PvP. Whisper me or visit lastwatch.gg"
local AD_6 = "<Last Watch> is recruiting! Other guilds chase world firsts. We're here for what made classic great: the people. Friends since 2005, making new ones. 20+ members, raids, PvP. Now's the time to get in on the ground floor! Whisper me or visit lastwatch.gg"
local AD_7 = "<Last Watch> is recruiting! Other guilds chase world firsts. We're here for what made classic great: the people. Friends since 2005, making new ones. Raids, PvP. Get in on the ground floor: 20+ members and growing fast! Whisper me or visit lastwatch.gg"
local AD_8 = "<Last Watch> is recruiting! Other guilds chase world firsts. We chase what made classic great: the people. Friends since 2005, always room for more. 20+ strong and growing fast. Get in on the ground floor! Raids and PvP. Whisper me or visit lastwatch.gg"
-- 1.12.21: a trim of AD_4 (18+ taken out by hand), seen in game Dec 16; it was kept as a custom ad, so it never updated
local AD_4B = "<Last Watch>, a new guild, is recruiting! Other guilds chase world firsts. We're here for what made classic great: the people. Still friends with folks we met in 2005, and making new ones. Raids, PvP, Whisper me or visit lastwatch.gg"
-- 1.12.19: "Raids and PvP" dropped while the guild is still leveling. 238 letters (chat allows 255).
local AD_9 = "<Last Watch> is recruiting! Other guilds chase world firsts. We chase what made classic great: the people. Friends since 2005, always room for more. 20+ strong and growing fast. Get in on the ground floor! Whisper me or visit lastwatch.gg"
-- 1.18.1: no "we chase"; other guilds chase world firsts, we concentrate on the people.
local AD_10 = "<Last Watch> is recruiting! While other guilds are chasing world firsts, we're concentrating on what matters: the people. Friends since 2005, always room for more. 20+ strong and growing fast. Get in on the ground floor! Whisper me or visit lastwatch.gg"
-- 1.18.2: new wording, Dec 20.
local AD_11 = "<Last Watch> is recruiting! While other guilds are chasing world firsts, we're concentrating on what matters: the people. 60+ strong and growing fast. Get in while you can. Whisper me or visit lastwatch.gg"
-- 1.19.1: Dec 20 evening (71 members). 227 letters (chat allows 255).
local AD_TEXT = "<Last Watch> is recruiting! While other guilds are chasing world firsts, we're concentrating on what matters: the people. 70+ strong and still growing. Dungeon runs, world PvP, raids on the way. Whisper me or visit lastwatch.gg"

local function Loose(t) return (tostring(t or ""):lower():gsub("\226\128\153", "'"):gsub("[^%w]", "")) end

local function DB()
  local a = ns.db.announce
  if not a then a = Copy(DEFAULTS); a.keep127 = true; ns.db.announce = a end
  a.set = a.set or {}
  KeepSaved(a)
  -- 1.30.0: recruiting no longer stops at 80. The old built-in number is lifted once; one set by hand after that stays.
  if not a.noGoal130 then a.noGoal130 = true; if a.set.adGoal == 80 then a.set.adGoal = 0 end end
  a.set.adChannels = nil  -- 1.5.13 setting, replaced by rounds
  for k, v in pairs(DEFAULTS.set) do if a.set[k] == nil then a.set[k] = v end end
  a.messages = a.messages or Copy(DEFAULTS.messages)
  -- 1.22.0: the posting order goes by guild rank alone. A list saved by an older version is thrown away, and
  -- "clearOrder" makes a top officer's add-on send everyone an empty one: older versions then go by rank too,
  -- so old and new add-ons always pick the same poster.
  if a.order ~= nil then
    if type(a.order) == "table" and next(a.order) then a.clearOrder = true end
    a.order = nil
  end
  a.nextId = a.nextId or 100
  -- Older settings have no recruiting ad yet: add one.
  local hasAd = false
  for _, msg in ipairs(a.messages) do
    if msg.kind == "ad" then
      hasAd = true
      -- earlier built-in ad texts are replaced (your own edits are kept). Compared loosely, so a
      -- curly apostrophe or an extra space from being copied between officers still matches.
      local t = Loose(msg.text)
      if t == Loose(OLD_AD) or t == Loose(AD_2) or t == Loose(AD_3) or t == Loose(AD_4) or t == Loose(AD_5) or t == Loose(AD_6) or t == Loose(AD_7) or t == Loose(AD_8) or t == Loose(AD_4B) or t == Loose(AD_9) or t == Loose(AD_10) or t == Loose(AD_11) then msg.text = AD_TEXT end
    end
  end
  if not hasAd then
    table.insert(a.messages, { id = a.nextId, kind = "ad", on = true, text = AD_TEXT })
    a.nextId = a.nextId + 1
  end
  return a
end
A.DB = DB

-- What this add-on remembers locally (also shared, see below).
local function Mem()
  ns.db.announceMem = ns.db.announceMem or {}
  local m = ns.db.announceMem
  m.seen = m.seen or {}          -- name -> { [msgId] = times }
  m.lastPost = m.lastPost or {}  -- msgId -> time
  m.known = m.known or nil       -- names already on the roster (nil until the first look)
  m.welcomed = m.welcomed or {}
  m.cheered = m.cheered or {}    -- "name:epic1" etc -> time
  m.firstSeen = m.firstSeen or {}
  m.reminded = m.reminded or {}  -- calendar reminder keys
  m.lastAny = m.lastAny or 0
  m.lastNote = m.lastNote or 0
  m.lastMotd = m.lastMotd or 0
  m.motdIndex = m.motdIndex or 0
  m.lastAd = m.lastAd or 0
  m.adIndex = m.adIndex or 0
  return m
end

---------------------------------------------------------------------------
-- The roster, with who's online and since when
---------------------------------------------------------------------------
local roster, onlineSince = {}, {}
local function ReadRoster()
  if not IsInGuild() then return end
  local fresh = {}
  for i = 1, (GetNumGuildMembers() or 0) do
    local name, rankName, rankIndex, level, _, zone, _, _, online, status, class = GetGuildRosterInfo(i)
    name = ns.Short(name)
    if name then
      fresh[name] = { rank = rankName, rankIndex = rankIndex, level = level, online = online and true or false, class = class,
        zone = type(zone) == "string" and not (issecretvalue and issecretvalue(zone)) and zone or nil, away = status == 1 or nil }
      if online and not onlineSince[name] then onlineSince[name] = GetTime() end
      if not online then onlineSince[name] = nil end
      local old = roster[name]
      if old and online and old.level and level and old.level < 60 and level >= 60 then A.QueueCheer(name, "sixty") end
    end
  end
  roster = fresh
  local m = Mem()
  local today = date("%Y-%m-%d")
  if m.known == nil then
    -- First time: everyone already here counts as welcomed.
    m.known = {}
    for name in pairs(fresh) do m.known[name] = true; m.welcomed[name] = true; m.firstSeen[name] = m.firstSeen[name] or today end
    ns.Log("announce", "first roster look: current members marked as already welcomed")
  else
    for name in pairs(fresh) do
      if not m.known[name] then m.known[name] = true; m.firstSeen[name] = today; ns.Log("announce", "new member: " .. name) end
    end
  end
end
A.Roster = function() return roster end

local function OfficerRank(name) local r = roster[name]; return r ~= nil and ns.IsOfficerRank(r.rank, r.rankIndex) end
A.IsOfficerName = OfficerRank

---------------------------------------------------------------------------
-- Who posts: the highest guild rank online with the add-on. Nothing to set up. Same rank: alphabetical by
-- character name, so every add-on picks the same person. When they log off, the next one takes over.
---------------------------------------------------------------------------
local present = {}   -- name -> time we last heard from their add-on

local function Priority(name)
  local r = roster[name]
  return r and r.rankIndex or 99
end

function A.Poster()
  local best, bestP
  local now = GetTime()
  local function Consider(name)
    if not OfficerRank(name) then return end
    local p = Priority(name)
    if not best or p < bestP or (p == bestP and name < best) then best, bestP = name, p end
  end
  Consider(ns.Me())
  for name, t in pairs(present) do
    if now - t < 150 and roster[name] and roster[name].online then Consider(name) end
  end
  return best
end
function A.AmPoster() return A.Poster() == ns.Me() end

-- Every officer in posting order, for the Officers tab: { name, rank, online, addon, posting }
function A.OrderList()
  local out, now, poster = {}, GetTime(), A.Poster()
  for name, r in pairs(roster) do
    if OfficerRank(name) then
      out[#out + 1] = { name = name, rank = r.rank, online = r.online, posting = name == poster,
                        addon = name == ns.Me() or (r.online and present[name] and now - present[name] < 150) or false }
    end
  end
  table.sort(out, function(a, b)
    local pa, pb = Priority(a.name), Priority(b.name)
    if pa ~= pb then return pa < pb end
    return a.name < b.name
  end)
  return out
end

-- Other officers (by guild rank, so new officers count automatically)
-- who are online with the add-on right now.
function A.OfficersOnline()
  local out, now = {}, GetTime()
  for name, t in pairs(present) do
    if name ~= ns.Me() and now - t < 150 and roster[name] and roster[name].online and OfficerRank(name) then
      out[#out + 1] = name
    end
  end
  table.sort(out)
  return out
end

---------------------------------------------------------------------------
-- Posting
---------------------------------------------------------------------------
local function Chat(text)
  if C_ChatInfo and C_ChatInfo.SendChatMessage then return pcall(C_ChatInfo.SendChatMessage, text, "GUILD") end
  return pcall(SendChatMessage, text, "GUILD")
end

-- Tell the other officers' add-ons what was posted, so seen counts and timers stay in step.
local function Shout(kind, id, names)
  ns.Comm.Send("X", kind .. ":" .. tostring(id or 0) .. ":" .. table.concat(names or {}, ","), "GUILD")
end

local function CountSeen(msgId)
  local m = Mem()
  for name, r in pairs(roster) do
    if r.online then
      m.seen[name] = m.seen[name] or {}
      m.seen[name][msgId] = (m.seen[name][msgId] or 0) + 1
    end
  end
end

function A.Post(text, kind, msgId, names)
  local m = Mem()
  local ok, err = Chat(text)
  ns.Log("announce", (ok and "posted " or "FAILED to post ") .. kind .. ": " .. text .. (ok and "" or (" (" .. tostring(err) .. ")")))
  if not ok then return false end
  m.lastAny = time()
  if kind == "note" then m.lastNote = time(); m.lastPost[msgId] = time(); CountSeen(msgId) end
  Shout(kind, msgId, names)
  return true
end

-- Test mode: post the switched-on notes to guild chat every 5 seconds, one after another,
-- until it's stopped (or 2 minutes pass). It skips every timer and doesn't touch the real
-- timers, seen counts or the other officers' add-ons, so stopping it leaves everything as it was.
local TEST_EVERY, TEST_LIMIT = 5, 120
local testTicker, testStarted, testIndex = nil, 0, 0
function A.Testing() return testTicker ~= nil end
function A.StopTest(why)
  if not testTicker then return end
  testTicker:Cancel(); testTicker = nil
  ns.Log("announce", "test mode stopped (" .. (why or "button") .. ")")
  ns.Print("test posting stopped. Normal timers are back in charge.")
  if ns.UI and ns.UI.RefreshOfficer then ns.UI.RefreshOfficer() end
end
function A.StartTest()
  if testTicker then return end
  local notes = {}
  for _, msg in ipairs(DB().messages) do if msg.on and msg.kind == "note" and msg.text and msg.text ~= "" then notes[#notes + 1] = msg end end
  if #notes == 0 then ns.Print("no notes are switched on, so there's nothing to test with."); return end
  testStarted, testIndex = GetTime(), 0
  local function Fire()
    if GetTime() - testStarted > TEST_LIMIT then A.StopTest("2 minutes passed"); return end
    local list = {}
    for _, msg in ipairs(DB().messages) do if msg.on and msg.kind == "note" and msg.text and msg.text ~= "" then list[#list + 1] = msg end end
    if #list == 0 then A.StopTest("no notes left switched on"); return end
    testIndex = (testIndex % #list) + 1
    local ok, err = Chat(list[testIndex].text)
    ns.Log("announce", (ok and "TEST posted: " or "TEST FAILED to post: ") .. list[testIndex].text .. (ok and "" or (" (" .. tostring(err) .. ")")))
  end
  ns.Log("announce", "test mode started: a note every " .. TEST_EVERY .. " seconds")
  ns.Print("test posting started: a note goes to guild chat every 5 seconds. Click Stop test to end it.")
  Fire()
  testTicker = C_Timer.NewTicker(TEST_EVERY, ns.Guard("announce test", Fire))
  if ns.UI and ns.UI.RefreshOfficer then ns.UI.RefreshOfficer() end
end

-- Members with the add-on can get notes as a private pop-up instead of guild chat.
local toast
local function ShowToast(text)
  if not toast then
    local U = ns.UI
    toast = CreateFrame("Frame", nil, UIParent, U.BT)
    toast:SetSize(460, 64); toast:SetPoint("TOP", 0, -140); toast:SetFrameStrata("HIGH")
    U.Skin(toast, U.NAVY, U.GOLDC, 14)
    toast.text = toast:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    toast.text:SetPoint("TOPLEFT", 14, -10); toast.text:SetPoint("BOTTOMRIGHT", -14, 10)
    toast:EnableMouse(true); toast:SetScript("OnMouseUp", function(self) self:Hide() end)
  end
  toast.text:SetText("|cffd4af37Last Watch:|r " .. text)
  toast:Show()
  ns.After(10, function() toast:Hide() end)
end
ns.Comm.On("N", function(sender, text) if OfficerRank(sender) and type(text) == "string" then ShowToast(ns.Clean(text):sub(1, 250)) end end)

---------------------------------------------------------------------------
-- Rotating notes with smart timing
---------------------------------------------------------------------------
local function OnlineSettled()
  local list, settle = {}, DB().set.settleMin * 60
  for name, r in pairs(roster) do
    if r.online and onlineSince[name] and GetTime() - onlineSince[name] >= settle then list[#list + 1] = name end
  end
  return list
end

-- How long this note should wait since it was last posted, given who's online right now.
function A.WaitFor(msg)
  local set, m = DB().set, Mem()
  local people = OnlineSettled()
  if #people == 0 then return nil, 0 end
  local fresh = 0
  for _, name in ipairs(people) do
    local n = (m.seen[name] and m.seen[name][msg.id]) or 0
    if n < set.seenEnough then fresh = fresh + 1 end
  end
  if fresh == 0 then return set.maxWaitHours * 3600, 0 end
  -- More people who haven't seen it enough -> repeat sooner, but never sooner than the hard note timer.
  local share = fresh / #people
  local wait = set.maxWaitHours * 3600 * (1 - share)
  return math.max(set.noteGapMin * 60, wait), fresh
end

local function TryNote()
  local set, m = DB().set, Mem()
  if not set.notes then return end
  local now = time()
  if now - m.lastNote < set.noteGapMin * 60 or now - m.lastAny < set.anyGapMin * 60 then return end
  local best, bestFresh
  for _, msg in ipairs(DB().messages) do
    if msg.on and msg.kind == "note" and msg.text and msg.text ~= "" then
      local wait, fresh = A.WaitFor(msg)
      -- Post when it's been long enough. If everyone online has already seen it plenty, it still goes out
      -- once the long wait has passed (it used to stay silent forever in that case).
      if wait and now - (m.lastPost[msg.id] or 0) >= wait then
        if not best or fresh > bestFresh or (fresh == bestFresh and (m.lastPost[msg.id] or 0) < (m.lastPost[best.id] or 0)) then best, bestFresh = msg, fresh end
      end
    end
  end
  if not best then return end
  if set.privateNotes then
    ns.Comm.Send("N", best.text, "GUILD")
    m.lastAny, m.lastNote, m.lastPost[best.id] = now, now, now
    CountSeen(best.id); Shout("note", best.id)
    ShowToast(best.text)
    ns.Log("announce", "sent private note: " .. best.text)
  else
    A.Post(best.text, "note", best.id)
  end
end

---------------------------------------------------------------------------
-- Message of the day
---------------------------------------------------------------------------
local function CanSetMotd() return (CanEditMOTD and CanEditMOTD()) and true or false end
local function SetMotd(text)
  if C_GuildInfo and C_GuildInfo.SetMOTD then return pcall(C_GuildInfo.SetMOTD, text) end
  if GuildSetMOTD then return pcall(GuildSetMOTD, text) end
  return false, "no way to set it"
end

-- 1.12.2: the game can forbid add-ons from setting the message of the day even from a click (seen Dec 15).
-- Then the add-on types /gmotd with the text into your chat box: press Enter and it's set, as you.
-- Once the game has said no, it goes straight to the chat box after that, so the game isn't asked again.
local function MotdByChat(text)
  local box = ChatEdit_ChooseBoxForSend and ChatEdit_ChooseBoxForSend() or (DEFAULT_CHAT_FRAME and DEFAULT_CHAT_FRAME.editBox)
  if box and ChatEdit_ActivateChat then
    ChatEdit_ActivateChat(box)
    box:SetText("/gmotd " .. text)
    box:SetCursorPosition(#box:GetText())
    ns.Print("press |cffd4af37Enter|r to set the message of the day (the game only lets you do this one yourself).")
    ns.Log("announce", "message of the day typed into chat for you: " .. text)
    return true
  end
  ns.Print("type |cffd4af37/gmotd " .. text .. "|r to set the message of the day.")
  return false
end
function A.SetMotdNow(text)
  local d = DB()
  if d.motdByChat then return MotdByChat(text) end
  local before = ns.lastBlocked and ns.lastBlocked.t
  local ok, err = SetMotd(text)
  local blocked = ns.lastBlocked and ns.lastBlocked.t ~= before
  if blocked or not ok then
    if blocked then d.motdByChat = true end
    ns.Log("announce", "the game wouldn't let the add-on set the message of the day (" .. (blocked and "blocked" or tostring(err)) .. "), using chat instead")
    return MotdByChat(text)
  end
  ns.Log("announce", "set message of the day: " .. text)
  return true
end

local function TryMotd()
  local set, m = DB().set, Mem()
  if not set.motd or not CanSetMotd() then return end
  if time() - m.lastMotd < set.motdHours * 3600 then return end
  local list = {}
  for _, msg in ipairs(DB().messages) do if msg.on and msg.kind == "motd" and msg.text ~= "" then list[#list + 1] = msg end end
  if #list == 0 then return end
  if A.motdAsk and A.motdAsk:IsShown() then return end
  if InCombatLockdown and InCombatLockdown() then return end  -- secure button can't be changed mid-fight; asks again after
  local nextIndex = (m.motdIndex % #list) + 1
  local msg = list[nextIndex]
  -- WoW Forever only lets the message of the day change from a real click, so ask instead of setting it.
  -- 1.12.20: the Set it click itself runs /gmotd (secure button), so onYes only keeps the books.
  A.AskMotd(msg.text:sub(1, 128), function()
    m.motdIndex = nextIndex
    ns.Log("announce", "set message of the day: " .. msg.text:sub(1, 128))
    m.lastMotd = time()
    Shout("motd", msg.id)
  end, function()
    m.lastMotd = time()
    ns.Log("announce", "message of the day skipped for now")
  end)
end

-- A small gold-edged box: "Time for a new message of the day" with Set it / Not now.
function A.AskMotd(text, onYes, onNo)
  local U = ns.UI
  if not (U and U.Button and U.Skin) then return end
  local f = A.motdAsk
  if not f then
    f = CreateFrame("Frame", "LastWatchMotdAsk", UIParent, U.BT)
    f:SetSize(380, 150); f:SetPoint("TOP", 0, -120); f:SetFrameStrata("DIALOG")
    U.Skin(f, U.NAVY, U.GOLDC, 14)
    f:SetMovable(true); f:EnableMouse(true); f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving); f:SetScript("OnDragStop", f.StopMovingOrSizing)
    local h = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    h:SetPoint("TOP", 0, -16); h:SetText("Last Watch: new message of the day?")
    h:SetTextColor(U.GOLDC[1], U.GOLDC[2], U.GOLDC[3])
    f.msg = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    f.msg:SetPoint("TOP", 0, -46); f.msg:SetWidth(340); f.msg:SetJustifyH("CENTER")
    -- 1.12.20: the game now blocks add-ons from setting the message of the day, even from a click (Dec 16).
    -- So Set it is a secure button that runs "/gmotd text" for you, exactly as if you typed it,
    -- the same way Invite to guild runs /ginvite. One click, no chat box, nothing for the game to block.
    local yes = CreateFrame("Button", "LastWatchMotdSetButton", f, "SecureActionButtonTemplate" .. (U.BT and ("," .. U.BT) or ""))
    yes:SetSize(120, 26)
    U.Skin(yes, U.PANEL, U.GOLDC, 12)
    yes.label = yes:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    yes.label:SetPoint("CENTER"); yes.label:SetText("Set it")
    local hl = yes:CreateTexture(nil, "HIGHLIGHT")
    hl:SetColorTexture(U.GOLDC[1], U.GOLDC[2], U.GOLDC[3], 0.15)
    hl:SetPoint("TOPLEFT", 3, -3); hl:SetPoint("BOTTOMRIGHT", -3, 3)
    yes:RegisterForClicks((GetCVarBool and GetCVarBool("ActionButtonUseKeyDown")) and "LeftButtonDown" or "LeftButtonUp")
    yes:SetAttribute("type", "macro")
    yes:SetScript("PreClick", function(self)
      ns.Log("announce", "Set it clicked (macro: " .. tostring(self:GetAttribute("macrotext")) .. ")")
    end)
    yes:SetScript("PostClick", function(self)
      if self.lwDone then return end   -- act once per question
      self.lwDone = true
      if not InCombatLockdown() then f:Hide() end
      if f.onYes then local ok, err = pcall(f.onYes); if not ok and ns.LogError then ns.LogError("motd", err) end end
    end)
    yes:SetScript("OnEnter", function(self) GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:SetText("Sets the guild message of the day to this text.", 1, 1, 1, 1, true); GameTooltip:Show() end)
    yes:SetScript("OnLeave", function() GameTooltip:Hide() end)
    f.yes = yes
    f.yes:SetPoint("BOTTOMRIGHT", f, "BOTTOM", -6, 16)
    f.no = U.Button(f, "Not now", 120, function() f:Hide(); if f.onNo then f.onNo() end end)
    f.no:SetPoint("BOTTOMLEFT", f, "BOTTOM", 6, 16)
    f.no.tip = "Leaves it as it is. It'll ask again later."
    A.motdAsk = f
  end
  f.msg:SetText("|cffd4af37\"|r" .. text .. "|cffd4af37\"|r")
  f.onYes, f.onNo = onYes, onNo
  if InCombatLockdown and InCombatLockdown() then return end
  f.yes.lwDone = nil
  f.yes:SetAttribute("macrotext", "/gmotd " .. text)
  U.ShowPrompt(f)
end

---------------------------------------------------------------------------
-- Calendar reminders
---------------------------------------------------------------------------
local function TimeText(h, mi)
  local ap = h >= 12 and "PM" or "AM"
  local h12 = h % 12; if h12 == 0 then h12 = 12 end
  return h12 .. ":" .. string.format("%02d", mi) .. " " .. ap
end

-- 1.12.2: WoW Forever hides some calendar details from add-ons ("secret" values). Comparing one is an
-- error, so every field is checked first. An event whose type is hidden is left out: without the type
-- there's no telling a guild event from someone's personal one, and personal ones never go to guild chat.
local function Readable(v)
  if v == nil then return nil end
  if issecretvalue and issecretvalue(v) then return nil end
  return v
end
A.calendarHidden = 0
-- `offset` is months from this one. The game counts from the month the calendar window is showing, so while
-- someone is looking at another month nothing is read: the first result is nil.
-- Returns the events and how many the game kept hidden (ones it says aren't guild events don't count).
function A.ReadCalendar(offset, day)
  local out, hidden = {}, 0
  if not (C_Calendar and C_Calendar.GetNumDayEvents and C_Calendar.GetDayEvent) then return out, 0 end
  local shown = C_Calendar.GetMonthInfo and C_Calendar.GetMonthInfo(0)
  local now = C_DateAndTime and C_DateAndTime.GetCurrentCalendarTime and C_DateAndTime.GetCurrentCalendarTime()
  if shown and shown.year and shown.month and now and now.year then
    if shown.year ~= now.year or shown.month ~= now.month then return nil, 0 end
  end
  local n = C_Calendar.GetNumDayEvents(offset, day) or 0
  if not Readable(n) then n = 0; hidden = 1; A.calendarHidden = A.calendarHidden + 1 end
  for i = 1, n do
    local e = C_Calendar.GetDayEvent(offset, day, i)
    if e then
      local kind, title, st = Readable(e.calendarType), Readable(e.title), Readable(e.startTime)
      local hour, minute = st and Readable(st.hour), st and Readable(st.minute)
      local guild = kind == "GUILD_EVENT" or kind == "GUILD_ANNOUNCEMENT"
      if not kind or (guild and not (title and type(hour) == "number" and type(minute) == "number")) then
        A.calendarHidden = A.calendarHidden + 1; hidden = hidden + 1
      elseif guild then
        local id = Readable(e.eventID)
        out[#out + 1] = { title = title, startTime = { hour = hour, minute = minute }, id = id and tostring(id) or nil, eventType = Readable(e.eventType),
          signUp = kind == "GUILD_EVENT", index = i }
      end
    end
  end
  return out, hidden
end

local function TryCalendar()
  local set, m = DB().set, Mem()
  if not set.calendar or not (C_Calendar and C_Calendar.GetNumDayEvents and C_DateAndTime and C_DateAndTime.GetCurrentCalendarTime) then return end
  if time() - m.lastAny < set.anyGapMin * 60 then return end
  local now = C_DateAndTime.GetCurrentCalendarTime()
  local nowMin = now.hour * 60 + now.minute
  local days = (C_Calendar.GetMonthInfo and C_Calendar.GetMonthInfo(0) or {}).numDays or 31
  local Events = A.ReadCalendar
  -- Tonight: three hours ahead and half an hour ahead.
  for _, e in ipairs(Events(0, now.monthDay) or {}) do
    local start = e.startTime.hour * 60 + e.startTime.minute
    local left = start - nowMin
    local key = (now.year .. now.month .. now.monthDay .. e.title .. start):gsub("[,:]", "")
    local when = TimeText(e.startTime.hour, e.startTime.minute)
    local inv = start - 15
    if left > 0 and left <= 30 and not m.reminded[key .. "soon"] then
      m.reminded[key .. "soon"] = true; m.reminded[key .. "today"] = true
      A.Post(e.title .. " starts at " .. when .. ", invites going out at " .. TimeText(math.floor(inv / 60), inv % 60) .. ". See you there!", "calendar", 0, { key .. "soon", key .. "today" })
      return
    elseif left > 30 and left <= 180 and not m.reminded[key .. "today"] then
      m.reminded[key .. "today"] = true
      A.Post(e.title .. " tonight at " .. when .. ", invites at " .. TimeText(math.floor(inv / 60), inv % 60) .. ". Sign up on Discord or the calendar.", "calendar", 0, { key .. "today" })
      return
    end
  end
  -- Tomorrow: once, in the afternoon or evening the day before.
  if now.hour >= 12 then
    local offset, day = 0, now.monthDay + 1
    if day > days then offset, day = 1, 1 end
    for _, e in ipairs(Events(offset, day) or {}) do
      local key = ("tomorrow" .. offset .. day .. e.title):gsub("[,:]", "")
      if not m.reminded[key] then
        m.reminded[key] = true
        A.Post(e.title .. " tomorrow at " .. TimeText(e.startTime.hour, e.startTime.minute) .. ". Don't forget!", "calendar", 0, { key })
        return
      end
    end
  end
end

---------------------------------------------------------------------------
-- Welcomes and shout-outs: on time, bundled, never twice
---------------------------------------------------------------------------
local WELCOME_NAMES = {
  "hey {names}, welcome in! holler if you need anything", "welcome to the family {names} :)", "{names}! glad you found us",
  "oh hey, new faces. welcome {names}", "welcome aboard {names}, grab a seat by the fire", "{names} welcome! don't be shy in here",
  "hey hey, welcome {names}! good to have you", "welcome {names}! ask us anything, we don't bite (much)", "glad you're here {names}",
  "{names}, welcome! we're a chatty bunch, jump in", "welcome in {names}, you picked a good one ;)", "look who's here. welcome {names}!",
}
local WELCOME_MANY = {
  "hey, I see we've got some new members. welcome!", "lots of new faces tonight. welcome everybody!", "welcome to all our new folks, say hi in here",
  "hey new people! glad you're here", "big welcome to everyone who just joined :)", "whole bunch of new names on the roster. welcome all!",
  "welcome everyone, don't be strangers", "the guild's growing! welcome in, all of you", "hi new friends, holler if you need anything",
}
local CHEERS = {
  sixty = { "DING 60! huge grats {names}!", "{names} just hit 60! welcome to the top", "grats on 60 {names}, the real game starts now ;)" },
  epic1 = { "grats on your first epic {names}! purple looks good on you", "first epic for {names}! nice", "{names} got their first epic, grats!!" },
  epic2 = { "epic number two for {names}, grats!", "another epic for {names}! you're on a roll", "grats {names}, two purples now" },
  fullepic = { "{names} is officially epicked out! every slot purple. massive grats", "fully epic! {names} is decked out in purple, grats!!" },
  anniversary = { "happy guild anniversary {names}! a whole year with us", "it's been a year since {names} joined. thanks for sticking with us!" },
  thanks = { "big thanks to {names} for the donation to the guild!", "{names}, thank you for helping out the guild :)", "shout out to {names} for chipping in for the guild. thanks!" },
}
local lastLine = {}

local function Names(list)
  local firsts = {}
  for i, n in ipairs(list) do firsts[i] = n:match("^(%S+)") or n end
  if #firsts == 1 then return firsts[1] end
  if #firsts == 2 then return firsts[1] .. " and " .. firsts[2] end
  return table.concat(firsts, ", ", 1, #firsts - 1) .. " and " .. firsts[#firsts]
end

local function Pick(pool, key)
  local i
  repeat i = math.random(#pool) until #pool < 2 or i ~= lastLine[key]
  lastLine[key] = i
  return pool[i]
end

local pending = {}   -- kind -> { names..., started }
function A.QueueCheer(name, kind)
  local set, m = DB().set, Mem()
  if kind ~= "welcome" and not set.shoutouts then return end
  if kind == "welcome" and not set.welcomes then return end
  local key = name .. ":" .. kind
  if m.cheered[key] and kind ~= "thanks" then return end
  pending[kind] = pending[kind] or { names = {}, started = GetTime() }
  for _, n in ipairs(pending[kind].names) do if n == name then return end end
  table.insert(pending[kind].names, name)
  ns.Log("announce", "queued " .. kind .. " for " .. name)
end

local function FlushCheers()
  local m = Mem()
  for kind, p in pairs(pending) do
    if GetTime() - p.started >= 90 then   -- wait a minute and a half to collect anyone else
      pending[kind] = nil
      local online = {}
      for _, n in ipairs(p.names) do if roster[n] and roster[n].online then online[#online + 1] = n end end
      if #online > 0 then
        local line
        if kind == "welcome" then
          line = #online > 3 and Pick(WELCOME_MANY, "many") or Pick(WELCOME_NAMES, "welcome"):gsub("{names}", Names(online))
        else
          line = Pick(CHEERS[kind], kind):gsub("{names}", Names(online))
        end
        if A.Post(line, kind, 0, online) then
          for _, n in ipairs(online) do m.cheered[n .. ":" .. kind] = time(); if kind == "welcome" then m.welcomed[n] = true end end
          -- 1.12.5: the whisper has its own switch (welcomeWhisper), separate from the guild chat welcome.
          if kind == "welcome" and DB().set.welcomeWhisper ~= false then
            ns.After(60, function()
              for _, n in ipairs(online) do
                local ok = ns.AutoWhisper("Welcome to Last Watch! Discord: lastwatch.gg/discord · Website and handbook: lastwatch.gg · Raids and events start 6 PM Eastern.", n)
                ns.Log("announce", (ok and "whispered welcome kit to " or "couldn't whisper ") .. n)
              end
            end)
          end
        end
      end
    end
  end
end

-- New members waiting for a welcome (only once they're online).
local function CheckWelcomes()
  local m = Mem()
  for name, r in pairs(roster) do
    if r.online and not m.welcomed[name] and onlineSince[name] and GetTime() - onlineSince[name] > 20 then A.QueueCheer(name, "welcome") end
  end
  -- Guild anniversaries: a year since the add-on first saw them on the roster.
  local md = date("%m-%d")
  for name, day in pairs(m.firstSeen) do
    if roster[name] and roster[name].online and day:sub(6) == md and day:sub(1, 4) ~= date("%Y") then
      local key = name .. ":anniversary" .. date("%Y")
      if not m.cheered[key] then m.cheered[key] = time(); A.QueueCheer(name, "anniversary"); m.cheered[name .. ":anniversary"] = nil end
    end
  end
end

-- Epic cheers come from members' add-on data as it arrives.
function A.CheckEpics(name, r)
  local s = r and r.stats
  if not s or s.epicBase == nil then return end
  local count = (s.epicBase or 0) + (s.epicWins or 0)
  local m = Mem()
  m.epicSeen = m.epicSeen or {}
  local before = m.epicSeen[name]
  m.epicSeen[name] = count
  if before and count > before and (s.epicWins or 0) > 0 then
    if count == 1 then A.QueueCheer(name, "epic1") elseif count == 2 then A.QueueCheer(name, "epic2") end
  end
  if s.fullEpic and not m.cheered[name .. ":fullepic"] and time() - s.fullEpic < 86400 then A.QueueCheer(name, "fullepic") end
end

---------------------------------------------------------------------------
-- Sharing between officers
--   P  "I'm here" (every minute)
--   X  "I just posted kind:id"
--   S  the shared settings (messages, switches, timers), newest revision wins
---------------------------------------------------------------------------
ns.Comm.On("P", function(sender) present[sender] = GetTime() end)
ns.Comm.On("X", function(sender, payload)
  if not OfficerRank(sender) then return end
  local kind, id, names = tostring(payload):match("^(%a+):(%d+):?(.*)$")
  if not kind then return end
  local m = Mem()
  m.lastAny = time()
  -- Another officer already cheered these people: never do it twice.
  for n in tostring(kind == "ad" and "" or names or ""):gmatch("[^,]+") do
    if kind == "calendar" then m.reminded[n] = true end
    m.cheered[n .. ":" .. kind] = time()
    if kind == "welcome" then m.welcomed[n] = true end
    if pending[kind] then
      for i = #pending[kind].names, 1, -1 do if pending[kind].names[i] == n then table.remove(pending[kind].names, i) end end
    end
  end
  if kind == "note" then m.lastNote = time(); m.lastPost[tonumber(id)] = time(); CountSeen(tonumber(id)) end
  if kind == "motd" then m.lastMotd = time() end
  if kind == "ad" then
    local i = tonumber(id)
    local c = i and A.Channels and A.Channels[i]
    if c then
      local key = A.KeyFor(i, names)
      A.MarkPosted(key, sender)
      local where = (c.key == "General" and names ~= "") and names or c.label
      ns.Log("announce", sender .. " posted the ad in " .. where .. ", so you skip it for now")
      -- Your box for the same channel is open: close it, someone beat you to it.
      local mine = A.adAsk and A.adAsk:IsShown() and A.adAsk.step == i
      if mine then local _, n = A.ChannelIdFor(i); mine = A.KeyFor(i, n) == key end
      if mine then
        A.adAsk:Hide()
        ns.Print(ns.Short(sender) .. " just posted the ad in " .. where .. ", so you don't need to.")
        A.AdSkipped()
      end
    end
  end
end)

-- What goes to the other officers. The empty order is for versions before 1.22.0 (see DB above).
function A.Payload()
  local a = DB()
  local set = {}
  for k, v in pairs(a.set) do if not PERSONAL[k] then set[k] = v end end
  return ns.Serialize.Encode({ rev = a.rev, by = a.by, messages = a.messages, order = {}, set = set, nextId = a.nextId })
end

-- An older version still had (or just sent) a posting order with names in it: send everyone an empty one.
-- Only the top two ranks do it, because that's who older versions listen to.
function A.ClearOldOrder()
  local a = DB()
  local _, _, rank = GetGuildInfo("player")
  if not a.clearOrder or not IsInGuild() or type(rank) ~= "number" or rank > 1 then return end
  a.clearOrder = nil
  ns.Log("announce", "told older add-ons to go by guild rank too")
  A.Changed()
end

function A.Changed()
  if not ns.MayRun() then ns.Print(ns.Trust.WHO); return end
  local a = DB()
  a.rev = (a.rev or 0) + 1
  a.by = ns.Me()
  ns.Comm.Send("S", A.Payload(), "GUILD")
  ns.Log("announce", "shared settings revision " .. a.rev)
end

ns.Comm.On("S", function(sender, payload)
  if not ns.MayRunName(sender) then return end          -- 1.30.0: Captains and up, and the Raid Leader
  local t = ns.Serialize.Decode(payload)
  if type(t) ~= "table" or type(t.rev) ~= "number" or type(t.messages) ~= "table" then return end
  local a = DB()
  if (a.rev or 0) > 1e9 then a.rev = 1000000 end
  if t.rev <= (a.rev or 0) or t.rev > (a.rev or 0) + 100000 or t.rev ~= math.floor(t.rev) then return end
  local msgs = {}
  for _, msg in ipairs(t.messages) do
    if type(msg) == "table" and type(msg.text) == "string" and type(msg.id) == "number" then
      msgs[#msgs + 1] = { id = msg.id, kind = (msg.kind == "motd" or msg.kind == "ad") and msg.kind or "note", on = msg.on and true or false, text = ns.Clean(msg.text):sub(1, 250) }
    end
  end
  a.messages, a.rev, a.by = msgs, t.rev, sender
  if type(t.nextId) == "number" then a.nextId = math.max(a.nextId or 0, t.nextId) end
  if type(t.set) == "table" then
    for k, v in pairs(DEFAULTS.set) do if not PERSONAL[k] and type(t.set[k]) == type(v) then a.set[k] = t.set[k] end end
  end
  ns.Log("announce", "got settings revision " .. t.rev .. " from " .. sender)
  if type(t.order) == "table" and next(t.order) then
    a.clearOrder = true
    ns.After(5 + math.random() * 20, A.ClearOldOrder)
  end
  if ns.RefreshWindow then ns.RefreshWindow() end
end)

-- Ask for the latest settings after logging in (the answer is an S from whoever has a newer one).
ns.Comm.On("Q", function(sender, payload)
  if not ns.MayRun() or ns.Comm.TooOften(sender, "Q", 3, 300) then return end
  local theirs = tonumber(payload) or 0
  if (DB().rev or 0) > theirs then
    ns.After(math.random() * 5, function()
      ns.Comm.Send("S", A.Payload(), "WHISPER", sender)
    end)
  end
end)

---------------------------------------------------------------------------
-- Recruiting ads in public chat (General, Guild Recruitment). 1.12.13: no more ads in Trade.
-- The game only allows add-ons to post in public channels from a real click, so a box pops up
-- with the ad and a Post it button. Every officer who has ads switched on gets their own reminder.
---------------------------------------------------------------------------
-- One round: General, then Guild Recruitment five minutes later.
-- Channels you're not in right now (Guild Recruitment outside a city) are skipped.
-- Once the round is over, no more ads for adMin minutes.
local CHANNELS = {
  { key = "General", label = "General", names = { "general" } },
  { key = "Guild", label = "Guild Recruitment", names = { "guildrecruitment", "guild recruitment", "lookingforguild", "lookingforgroup" } },
}

-- Finds the channel number by looking through the channels you're in, so "Trade - City" still counts as Trade.
local function ChannelId(c)
  local list = { GetChannelList() }
  local listed = false
  for _, want in ipairs(c.names) do
    for i = 1, #list, 3 do
      local id, name, disabled = list[i], list[i + 1], list[i + 2]
      if type(id) == "number" and type(name) == "string" then
        local n = name:lower()
        if n == want or n:sub(1, #want + 1) == want .. " " then
          -- Outside the cities the game keeps Trade (and Guild Recruitment) on your list but
          -- greys it out: you can't talk in it there, so it doesn't count.
          if disabled then listed = true else return id, name end
        end
      end
    end
  end
  if listed then return nil end
  for _, want in ipairs(c.names) do
    local id, name = GetChannelName(want)
    if id and id > 0 then return id, name end
  end
  return nil
end

-- The next midnight, your own clock.
function A.Midnight()
  local t = date("*t")
  t.hour, t.min, t.sec = 0, 0, 0
  t.day = t.day + 1
  return time(t)
end
local LONG_BREAK = 6 * 3600   -- logged off this long counts as a new day
-- 1.17.7: at login, a "Done for today" from before midnight, or from before a long break, is over.
function A.FreshDay()
  local m = Mem()
  local away = m.lastSeen and (time() - m.lastSeen) or 0
  local quiet = (m.zoneQuietUntil or 0) > time() or (m.lastAd or 0) > time()
  -- clicked on an earlier day (or by an older version, which kept no day): it's over too
  local today = date("%Y-%m-%d")
  if quiet and m.quietDay ~= today then away = LONG_BREAK end
  if quiet and away >= LONG_BREAK then
    m.zoneQuietUntil = nil
    if (m.lastAd or 0) > time() then m.lastAd = 0 end
    m.quietDay, m.askedStillDone = nil, nil
    ns.Log("announce", "new day: Done for today is over, ads are back on")
  end
  m.lastSeen = time()
end

-- Is Done for today on right now?
function A.QuietToday()
  local m = Mem()
  return (m.zoneQuietUntil or 0) > time() or (m.lastAd or 0) > time()
end

-- 1.17.7: you clicked Done for today, then advertised anyway. Asked once per Done for today, never otherwise.
function A.AskStillDone()
  if not A.QuietToday() or Mem().askedStillDone then return end
  Mem().askedStillDone = true
  local U = ns.UI
  if not (U and U.Button and U.Skin) then return end
  local f = A.stillDone
  if not f then
    f = CreateFrame("Frame", "LastWatchStillDone", UIParent, U.BT)
    f:SetSize(400, 140); f:SetPoint("TOP", 0, -120); f:SetFrameStrata("DIALOG")
    U.Skin(f, U.NAVY, U.GOLDC, 14)
    f:SetMovable(true); f:EnableMouse(true); f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving); f:SetScript("OnDragStop", f.StopMovingOrSizing)
    f.head = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    f.head:SetPoint("TOP", 0, -14)
    f.head:SetTextColor(U.GOLDC[1], U.GOLDC[2], U.GOLDC[3])
    f.head:SetText("Still done for today?")
    f.msg = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    f.msg:SetPoint("TOP", 0, -42); f.msg:SetWidth(364); f.msg:SetJustifyH("CENTER")
    f.msg:SetText("You clicked Done for today earlier, then advertised again.\nTurn the ad reminders back on?")
    f.on = U.Button(f, "Turn ads back on", 150, function()
      f:Hide()
      local m = Mem()
      m.zoneQuietUntil, m.quietDay = nil, nil
      if (m.lastAd or 0) > time() then m.lastAd = time() end
      ns.Log("announce", "ads back on (after Done for today)")
      ns.Print("ad reminders are back on.")
    end)
    f.on:SetPoint("BOTTOMRIGHT", f, "BOTTOM", -4, 16)
    f.on.tip = "The ad boxes come back as usual, starting with the next zone or the next timer."
    f.done = U.Button(f, "Still done", 150, function()
      f:Hide()
      ns.Log("announce", "still done for today")
    end)
    f.done:SetPoint("BOTTOMLEFT", f, "BOTTOM", 4, 16)
    f.done.tip = "Keeps the ad reminders off until midnight. You won't be asked again today."
    A.stillDone = f
  end
  U.ShowPrompt(f)
end

local function NextAd()
  local list = {}
  for _, msg in ipairs(DB().messages) do if msg.on and msg.kind == "ad" and msg.text and msg.text ~= "" then list[#list + 1] = msg end end
  if #list == 0 then return nil end
  local m = Mem()
  m.adIndex = (m.adIndex % #list) + 1
  return list[m.adIndex]
end

-- The next channel in the current round that you're actually in, starting at step i.

-- When anyone's add-on posted the ad in each channel (yours or another officer's).
-- A channel someone posted in during the last adMin minutes is skipped, so two officers never double up.
local function Recent(key)
  local t = (Mem().adIn or {})[key]
  return t and time() - t < (DB().set.adMin or 30) * 60
end
local function MarkPosted(key, who)
  local m = Mem()
  m.adIn = m.adIn or {}
  m.adIn[key] = time()
  m.adBy = m.adBy or {}
  m.adBy[key] = who
end
-- General is a different channel in every zone ("General - Stormwind City", "General - Ironforge"),
-- so each zone's General gets its own timer. Trade and Guild Recruitment are shared by all cities.
-- The game calls every zone's channel plain "General", so General's timer goes by the zone
-- you're in (Westfall, Duskwood...), not the channel name. Older messages sent "General - Westfall".
local function ZoneKey(z)
  z = tostring(z or ""):lower():gsub("^general %- ", ""):gsub("^general$", "")
  return z
end
local function Here() return (GetZoneText and GetZoneText()) or "" end
-- 1.9.3: the zone name on screen changes a few seconds before the game moves General over
-- ("Changed Channel: [1. General - Elwynn Forest]"). GetChannelName only says "General" here,
-- so the add-on reads those Changed Channel notices to know which zone General really is in.
local genZone
local function ZoneFromChannel(str)
  if type(str) ~= "string" or (issecretvalue and issecretvalue(str)) then return nil end
  return str:match("^%d*%.?%s*[Gg]eneral %- (.+)$")
end
local function GeneralZone()
  if genZone then return genZone end
  if GetChannelName then
    local _, full = GetChannelName("General")
    return ZoneFromChannel(full)
  end
end
A.GeneralZone = GeneralZone
ns.On("CHAT_MSG_CHANNEL_NOTICE", function(what, _, _, chan)
  local z = ZoneFromChannel(chan)
  if not z then return end
  if what == "YOU_LEFT" then
    if genZone == z then genZone = "" end
  else
    genZone = z
    ns.Log("announce", "General is now " .. z)
    if A.OnGeneralMoved then ns.Safe("general moved", A.OnGeneralMoved) end
  end
end)
local function KeyFor(i, zone)
  local c = CHANNELS[i]
  if c.key == "General" then return "General:" .. ZoneKey(zone or Here()) end
  return c.key
end
-- After you cross into a new zone (above all on a flight), the game takes a moment to move your
-- General chat over. Until GetChannelName shows this zone, a post would go nowhere.
local function GeneralReady(id)
  if not id then return true end
  local zone, gz = Here(), GeneralZone()
  if zone == "" or not gz then return true end   -- the game didn't say; trust it
  return gz:lower() == zone:lower()
end
A.GeneralReady = GeneralReady

-- 1.9.3: only advertise in zones where the guild can play with whoever reads it.
-- A zone is skipped when its lowest level is more than 5 above the guild's highest-level member
-- (highest 27: Stranglethorn at 30 still gets the ad, Searing Gorge at 43 and Burning Steppes at 50 don't).
-- Cities and zones not listed always count. The guild's top level is read live from the roster.
local ZONE_MIN = {
  ["Elwynn Forest"] = 1, ["Dun Morogh"] = 1, ["Teldrassil"] = 1, ["Durotar"] = 1, ["Mulgore"] = 1, ["Tirisfal Glades"] = 1,
  ["Westfall"] = 10, ["Loch Modan"] = 10, ["Darkshore"] = 10, ["Silverpine Forest"] = 10, ["The Barrens"] = 10,
  ["Redridge Mountains"] = 15, ["Stonetalon Mountains"] = 15, ["Ashenvale"] = 18, ["Duskwood"] = 18,
  ["Wetlands"] = 20, ["Hillsbrad Foothills"] = 20, ["Thousand Needles"] = 25,
  ["Alterac Mountains"] = 30, ["Arathi Highlands"] = 30, ["Desolace"] = 30, ["Stranglethorn Vale"] = 30,
  ["Dustwallow Marsh"] = 35, ["Badlands"] = 35, ["Swamp of Sorrows"] = 35,
  ["Feralas"] = 40, ["The Hinterlands"] = 40, ["Tanaris"] = 40, ["Searing Gorge"] = 43,
  ["Azshara"] = 45, ["Blasted Lands"] = 45, ["Un'Goro Crater"] = 48, ["Felwood"] = 48,
  ["Burning Steppes"] = 50, ["Western Plaguelands"] = 51, ["Eastern Plaguelands"] = 53,
  ["Winterspring"] = 55, ["Deadwind Pass"] = 55, ["Silithus"] = 55,
}
local LEVEL_REACH = 5
local topCache, topAt
local function GuildTopLevel()
  if topCache and GetTime() - topAt < 60 then return topCache end
  local top = UnitLevel and UnitLevel("player") or 1
  local n = GetNumGuildMembers and GetNumGuildMembers() or 0
  for i = 1, n do
    local lvl = select(4, GetGuildRosterInfo(i))
    if type(lvl) == "number" and lvl > top then top = lvl end
  end
  topCache, topAt = top, GetTime()
  return top
end
local function TooHigh(zone)
  local min = ZONE_MIN[zone or ""]
  if not min then return false end
  local top = GuildTopLevel()
  return min > top + LEVEL_REACH, min, top
end
A.TooHigh = TooHigh

local function Usable(i, force)
  local id = ChannelId(CHANNELS[i])
  if id and not force and CHANNELS[i].key == "General" and TooHigh(Here()) then return false end
  return id and (force or not Recent(KeyFor(i, Here())))
end

local function NextStep(i, force)
  while i <= #CHANNELS do
    if Usable(i, force) then return i end
    i = i + 1
  end
  return nil
end

local function EndRound(why)
  local m = Mem()
  m.adRound = nil
  m.lastAd = time()
  if why then ns.Log("announce", "ad round over: " .. why) end
end

-- Moves the round on to the next channel, adStepMin minutes from now.
local function Advance()
  local m, r = Mem(), Mem().adRound
  if not r then return end
  r.step = r.step + 1
  if r.step > #CHANNELS then EndRound("posted in every channel"); return end
  r.at = time() + (DB().set.adStepMin or 5) * 60
end

function A.AskAd(step)
  local U = ns.UI
  local r = Mem().adRound
  if not (U and U.Button and U.Skin) or not r then return end
  local c = CHANNELS[step]
  local f = A.adAsk
  if not f then
    f = CreateFrame("Frame", "LastWatchAdAsk", UIParent, U.BT)
    f:SetSize(420, 176); f:SetPoint("TOP", 0, -120); f:SetFrameStrata("DIALOG")
    U.Skin(f, U.NAVY, U.GOLDC, 14)
    f:SetMovable(true); f:EnableMouse(true); f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving); f:SetScript("OnDragStop", f.StopMovingOrSizing)
    f.head = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    f.head:SetPoint("TOP", 0, -14)
    f.head:SetTextColor(U.GOLDC[1], U.GOLDC[2], U.GOLDC[3])
    f.msg = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    f.msg:SetPoint("TOP", 0, -42); f.msg:SetWidth(384); f.msg:SetJustifyH("CENTER")
    f.post = U.Button(f, "Post it", 110, function()
      local rr = Mem().adRound
      if not rr then f:Hide(); return end
      local cc = CHANNELS[f.step]
      local id, chanName = ChannelId(cc)
      if id and cc.key == "General" and not GeneralReady(id) and not f.waitedOut then
        A.WaitForGeneral(f)
        return   -- keep the box up; the button wakes up once General has moved
      end
      if not id then
        ns.Print("you're not in " .. cc.label .. " here anymore, so it was skipped.")
      else
        local ok, err
        if C_ChatInfo and C_ChatInfo.SendChatMessage then ok, err = pcall(C_ChatInfo.SendChatMessage, rr.text, "CHANNEL", nil, id)
        else ok, err = pcall(SendChatMessage, rr.text, "CHANNEL", nil, id) end
        ns.Log("announce", (ok and "posted ad in " or "FAILED to post ad in ") .. cc.label .. ": " .. rr.text .. (ok and "" or (" (" .. tostring(err) .. ")")))
        if ok then
          local step = f.step
          local zone = (cc.key == "General" and GeneralZone()) or Here()
          if zone == "" then zone = Here() end
          local function Count()
            MarkPosted(KeyFor(step, zone), ns.Me())
            ns.Comm.Send("X", "ad:" .. step .. ":" .. zone:gsub("[,:]", ""), "GUILD")  -- tell the other officers so they skip this channel (and zone)
          end
          -- 1.9.3: the zone only counts as advertised once the ad really shows up in chat
          A.ExpectAd(rr.text, cc.label .. (cc.key == "General" and (" (" .. zone .. ")") or ""), Count, function()
            A.OfferAgain(rr.text, step, zone)
          end)
          -- 1.17.7: advertising again after Done for today: ask once whether you're still done
          if A.QuietToday() and not Mem().askedStillDone then ns.After(1, A.AskStillDone) end
        end
      end
      f:Hide()
      if rr.flight then Mem().adRound = nil else Advance() end
    end)
    f.post:SetPoint("BOTTOMRIGHT", f, "BOTTOM", -62, 16)
    f.post.tip = "Posts the ad in this one channel. The next channel comes up in 5 minutes."
    f.skip = U.Button(f, "Skip this one", 110, function()
      f:Hide()
      local rr = Mem().adRound
      if rr and rr.flight then
        Mem().zoneSkipped = Mem().zoneSkipped or {}
        Mem().zoneSkipped[KeyFor(1, Here())] = time()
        Mem().adRound = nil
      else Advance() end
    end)
    f.skip:SetPoint("LEFT", f.post, "RIGHT", 6, 0)
    f.skip.tip = "Skips this channel. The next one still comes up in 5 minutes."
    f.today = U.Button(f, "Done for today", 120, function()
      f:Hide()
      local rr = Mem().adRound
      if rr and rr.flight and rr.taxi then
        Mem().adRound = nil
        A.quietFlight = true
        ns.Print("no more ads this flight.")
        return
      end
      if rr and rr.flight then Mem().adRound = nil end
      -- 1.17.7: "today" ends at midnight (it used to last 20 hours, so a late-night click kept ads off
      -- until the next evening). Logging off for 6 hours or more also starts a fresh day.
      local untilAt = A.Midnight()
      Mem().zoneQuietUntil = untilAt
      Mem().quietDay = date("%Y-%m-%d")
      Mem().askedStillDone = nil
      EndRound("done for today"); Mem().lastAd = untilAt
      ns.Log("announce", "done for today: ads off until midnight")
      ns.Print("no more ad reminders today. They start again at midnight, or when you come back after a long break.")
    end)
    f.today:SetPoint("LEFT", f.skip, "RIGHT", 6, 0)
    f.today.tip = "No more ad reminders until midnight (or until you come back after 6 hours or more away)."
    A.adAsk = f
  end
  f.step = step
  f.waitedOut = nil
  f.post:Enable(); if f.post.label then f.post.label:SetText("Post it") end
  if r.retry then
    f.head:SetText("The ad didn't go through. Try again?")
    f.msg:SetText("|cffd4af37\"|r" .. r.text .. "|cffd4af37\"|r" ..
      "\n\n|cffaaaaaaThe game dropped it in " .. r.retry .. ". This zone hasn't been counted, so nobody skips it.|r")
    f.today.label:SetText("Done for today")
    f.post.tip = "Posts the ad again."
    f.skip.tip = "Leaves it for now."
    U.ShowPrompt(f)
    return
  end
  if r.flight then
    local zone = (GetZoneText and GetZoneText()) or ""
    zone = zone ~= "" and zone or "a new zone"
    f.head:SetText((r.taxi and "Flying over " or "Entering ") .. zone .. ": advertise?")
    f.msg:SetText("|cffd4af37\"|r" .. r.text .. "|cffd4af37\"|r" ..
      "\n\n|cffaaaaaaGoes to this zone's General chat. Not asked again here for 30 minutes.|r")
    f.today.label:SetText(r.taxi and "Not this flight" or "Done for today")
    f.today.tip = r.taxi and "No more ad boxes until you land." or "No more zone ad boxes until midnight (or until you come back after 6 hours or more away)."
    f.post.tip = "Posts the ad in this zone's General chat. Every officer's add-on then skips this zone for 30 minutes."
    f.skip.tip = "Skips this zone for 30 minutes. The next zone you go into asks again."
    U.ShowPrompt(f)
    return
  end
  f.today.label:SetText("Done for today")
  f.today.tip = "No more ad reminders until midnight (or until you come back after 6 hours or more away)."
  f.post.tip = "Posts the ad in this one channel. The next channel comes up in 5 minutes."
  f.skip.tip = "Skips this channel. The next one still comes up in 5 minutes."
  local left = 0
  for i = step + 1, #CHANNELS do if Usable(i, r.force) then left = left + 1 end end
  local ago = ""
  local key = KeyFor(step, Here())
  if r.force and Recent(key) then
    local mins = math.floor((time() - Mem().adIn[key]) / 60)
    local by = Mem().adBy and Mem().adBy[key]
    ago = "\n|cffaaaaaaHeads up: it went out here " .. (mins < 1 and "just now" or (mins .. " min ago")) .. ((by and by ~= ns.Me()) and (" (" .. by .. ")") or "") .. ".|r"
  end
  f.head:SetText("Advertise in " .. c.label .. "?")
  f.msg:SetText("|cffd4af37\"|r" .. r.text .. "|cffd4af37\"|r" .. ago ..
    (left > 0 and ("\n\n|cffaaaaaaNext: " .. left .. " more channel" .. (left > 1 and "s" or "") .. ", 5 minutes apart.|r") or ("\n\n|cffaaaaaaLast channel. The ad comes up again in " .. (DB().set.adMin or 30) .. " minutes.|r")))
  U.ShowPrompt(f)
end

---------------------------------------------------------------------------
-- 1.27.0: how many people are in the guild. Someone's alts don't count: every character that belongs to the
-- same player is one person (from their own add-on, see Profile.lua), and the guild's bank character is nobody.
-- Anyone with the guild rank Alt (Reserve, before it was renamed) is left out too, so it works for people without the add-on.
-- An alt with neither can't be told apart, so it still counts as a person.
-- Returns people, characters left out (and how many of those are the bank character); or nil while the roster is still loading.
---------------------------------------------------------------------------
function A.People()
  local total = GetNumGuildMembers() or 0
  if total == 0 then return nil end
  local mine, myMain = {}, ns.Profile.Main()
  for _, n in ipairs(ns.Profile.MyCharacters()) do mine[n] = true end
  local seen, people, unread, bank = {}, 0, 0, 0
  for i = 1, total do
    local name, rank = GetGuildRosterInfo(i)
    name = ns.Short(name)
    rank = type(rank) == "string" and rank:lower() or ""
    if not name then unread = unread + 1   -- the game didn't give this one: count it as a person
    elseif ns.Money and ns.Money.IsBanker(name) then bank = bank + 1
    elseif rank == "alt" or rank == "reserve" then -- somebody's alt: their main is the person
    else
      local r = ns.db.members[name]
      local who = mine[name] and myMain or r and r.main or ns.MainOf(name) or name
      if not seen[who] then seen[who] = true; people = people + 1 end
    end
  end
  if unread == total then return nil end
  people = people + unread
  return people, total - people, bank
end

-- Do we need people? True only when the count is known and under the goal. Also returns the count and the goal.
local lastNeed
function A.NeedPeople()
  local goal = DB().set.adGoal or 0
  local people, alts = A.People()
  if goal <= 0 then return true, people, goal, alts end
  if not people then return false, nil, goal end
  local need = people < goal
  if need ~= lastNeed then
    lastNeed = need
    ns.Log("announce", "guild has " .. people .. " people (" .. alts .. " alts not counted), goal " .. goal .. ": " .. (need and "ad boxes on" or "ad boxes hold off"))
  end
  return need, people, goal, alts
end

local function StartRound(force)
  local msg = NextAd()
  if not msg then return false end
  local first = NextStep(1, force)
  if not first then return false end
  Mem().adRound = { text = msg.text:sub(1, 255), step = first, at = time(), force = force or nil }
  return true
end

-- Post it pressed while General is still moving to the new zone: the button waits, then wakes up.
function A.WaitForGeneral(f)
  f.post:Disable()
  if f.post.label then f.post.label:SetText("Wait...") end
  ns.Log("announce", "General not moved to " .. Here() .. " yet (still " .. tostring(GeneralZone()) .. ")")
  local tries = 0
  local function Check()
    if not f:IsShown() then return end
    tries = tries + 1
    if GeneralReady(ChannelId(CHANNELS[1])) or tries >= 8 then
      if tries >= 8 then f.waitedOut = true; ns.Log("announce", "General never showed " .. Here() .. "; letting the post go to " .. tostring(GeneralZone())) end
      f.post:Enable()
      if f.post.label then f.post.label:SetText("Post it") end
      if PlaySound and SOUNDKIT and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON then PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON) end
      return
    end
    ns.After(1, Check)
  end
  ns.After(1, Check)
end

-- The ad was dropped: the box comes straight back for that channel.
function A.OfferAgain(text, step, zone)
  local c = CHANNELS[step]
  local where = c.label .. (c.key == "General" and (" (" .. zone .. ")") or "")
  if InCombatLockdown() or (A.adAsk and A.adAsk:IsShown()) or (c.key == "General" and Here() ~= zone) then
    ns.Print("|cffff6060the ad didn't show up in " .. where .. ".|r That zone wasn't counted, so Advertise now can post it again.")
    return
  end
  Mem().adRound = { text = text, step = step, at = time(), flight = true, retry = where }
  A.AskAd(step)
end

-- The Advertise now button: starts a round right away.
function A.AdvertiseNow()
  if not NextAd() then ns.Print("no recruiting ad is switched on. Add one in the Officers tab (Add a recruiting ad)."); return end
  Mem().adIndex = math.max(0, (Mem().adIndex or 1) - 1)  -- NextAd above moved it on; put it back
  if A.adAsk and A.adAsk:IsShown() then return end
  -- Advertise now is a deliberate click, so the 30-minute rule doesn't block it (the box says when it last went out).
  if not StartRound(true) then ns.Print("nothing to post: you're not in General or Guild Recruitment here."); return end
  local need, people, goal = A.NeedPeople()
  if not need and people then ns.Print("we already have " .. people .. " people (the goal is " .. goal .. "), but you asked, so here it is.") end
  local r = Mem().adRound
  A.AskAd(r.step)
end

local function TryAd()
  local set, m = DB().set, Mem()
  -- Anywhere, any zone. Only waits until a fight is over.
  if not set.ads or InCombatLockdown() then return end
  if UnitOnTaxi and UnitOnTaxi("player") then return end   -- while flying, the zone-by-zone boxes take over
  if A.adAsk and A.adAsk:IsShown() then return end
  if (A.motdAsk and A.motdAsk:IsShown()) then return end
  local r = m.adRound
  -- Enough people already: no box. (A round you started with Advertise now carries on.)
  if not (r and r.force) and not A.NeedPeople() then
    if r and A.People() then EndRound("the guild has enough people") end
    return
  end
  if not r then
    if time() - m.lastAd < (set.adMin or 30) * 60 then return end
    if not StartRound() then return end
    r = m.adRound
  end
  if time() < (r.at or 0) then return end
  local step = NextStep(r.step, r.force)
  if not step then EndRound("no more channels here"); return end
  r.step = step
  A.AskAd(step)
end
A.TryAd = TryAd
A.AdSkipped = function() Advance() end
A.Channels = CHANNELS
A.MarkPosted = MarkPosted
A.KeyFor = KeyFor
A.ChannelIdFor = function(i) return ChannelId(CHANNELS[i]) end

---------------------------------------------------------------------------
-- The loop
---------------------------------------------------------------------------
local readyAt
local function Tick()
  if not IsInGuild() or not ns.IsOfficer() then return end
  -- After logging in, listen for a minute and a half first, so we know which other officers are on.
  if not readyAt or GetTime() < readyAt then return end
  if not A.AmPoster() then return end
  if InCombatLockdown() then return end
  ns.Safe("own epics", function() A.CheckEpics(ns.Me(), ns.Profile.Mine()) end)
  ns.Safe("cheers", FlushCheers)
  ns.Safe("welcomes", CheckWelcomes)
  ns.Safe("calendar", TryCalendar)
  ns.Safe("motd", TryMotd)
  ns.Safe("notes", TryNote)
end

ns.On("GUILD_ROSTER_UPDATE", function() ns.Debounce("announce roster", 1, ReadRoster) end)
ns.On("PLAYER_LOGOUT", function() Mem().lastSeen = time() end)

-- After Post it: watch chat for our own ad. If it doesn't show up, say so instead of failing quietly.
-- The match is loose (case, spaces, punctuation and color codes ignored), and if the game hides chat
-- text from add-ons, there's no way to check, so it stays quiet instead of warning wrongly.
local expect
local function Norm(s)
  s = tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|H.-|h(.-)|h", "%1")
  return (s:lower():gsub("[^%w]", ""))
end
local function Secret(v) return issecretvalue and issecretvalue(v) end
function A.ExpectAd(text, where, onSeen, onMissing)
  local e = { text = text, key = Norm(text):sub(1, 30), where = where, at = GetTime(), onSeen = onSeen }
  expect = e
  ns.After(8, function()
    if expect ~= e then return end
    expect = nil
    if e.unreadable then
      ns.Log("announce", "posted in " .. where .. "; the game hides chat text from add-ons, so it can't be checked")
      if onSeen then onSeen() end
    else
      ns.Log("announce", "ad NOT seen in chat after posting in " .. where .. (e.lastOther and (" (last line from you: " .. e.lastOther .. ")") or ""))
      if onMissing then onMissing()
      else ns.Print("|cffff6060the ad didn't show up in " .. where .. ".|r The game may have dropped it. Try Advertise now.") end
    end
  end)
end
ns.On("CHAT_MSG_CHANNEL", function(text, sender, ...)
  if not expect then return end
  if type(text) ~= "string" or Secret(text) or Secret(sender) then expect.unreadable = true; return end
  do local z = ZoneFromChannel(select(4, ...)); if z then genZone = z end end
  local me = Norm(UnitName("player"))
  if sender and sender ~= "" and Norm(Ambiguate and Ambiguate(sender, "none") or sender):sub(1, #me) ~= me then return end
  if Norm(text):sub(1, 30) == expect.key then
    ns.Log("announce", "ad seen in chat: " .. expect.where)
    local cb = expect.onSeen
    expect = nil
    if cb then cb() end
  else
    expect.lastOther = text:sub(1, 60)
  end
end)

---------------------------------------------------------------------------
-- On a flight path: the usual ad timers wait, and each new zone you fly into
-- offers the ad for that zone's General chat (one click posts it). A zone you or
-- another officer advertised in during the last adMin minutes isn't offered again.
---------------------------------------------------------------------------
local zonePending
local function FlightAd(tries)
  if not (IsInGuild() and ns.IsOfficer() and DB().set.ads) then return end
  if not A.NeedPeople() then return end
  local taxi = UnitOnTaxi and UnitOnTaxi("player")
  if taxi and A.quietFlight then return end
  if not taxi and (Mem().zoneQuietUntil or 0) > time() then return end
  if IsInInstance and IsInInstance() then return end
  if InCombatLockdown() then zonePending = true; return end   -- ask once the fight is over
  local id = ChannelId(CHANNELS[1])
  local name = Here()
  if id and not GeneralReady(id) then id = nil end   -- still switching: wait for it
  if not id then
    -- the new zone's General can take a moment to join; the Changed Channel notice wakes this up
    zonePending = "general"
    if (tries or 0) < 10 then ns.After(2, function() if zonePending == "general" then FlightAd((tries or 0) + 1) end end) end
    return
  end
  local high, min, top = TooHigh(name)
  if high then ns.Log("announce", "entering " .. name .. ": a level " .. min .. "+ zone, too high for us (top level " .. top .. "), not asking"); return end
  local key = KeyFor(1, name)
  if Recent(key) then ns.Log("announce", "entering " .. tostring(name) .. ": advertised there in the last 30 minutes, not asking"); return end
  local skipped = Mem().zoneSkipped and Mem().zoneSkipped[key]
  if skipped and time() - skipped < (DB().set.adMin or 30) * 60 then return end
  local msg = NextAd()
  if not msg then return end
  -- a box still up for the last zone just switches to this one
  Mem().adRound = { text = msg.text:sub(1, 255), step = 1, at = time(), flight = true, taxi = taxi or nil }
  ns.Log("announce", (taxi and "flying over " or "entering ") .. tostring(name) .. ": offering the ad")
  A.AskAd(1)
end
-- General just moved: a zone box still waiting for it goes now.
function A.OnGeneralMoved()
  if zonePending == "general" then zonePending = nil; ns.After(0.5, function() ns.Safe("zone ad", FlightAd) end) end
end
-- Every new zone, on foot, mounted or flying.
ns.On("ZONE_CHANGED_NEW_AREA", function()
  zonePending = nil
  ns.After(2, function() ns.Safe("zone ad", FlightAd) end)
end)
-- Porting (hearthstone, portals, summons) goes through a loading screen: ask once you're in.
ns.On("PLAYER_ENTERING_WORLD", function(isLogin, isReload)
  if isLogin or isReload then return end   -- logging in isn't "entering a zone"
  ns.After(4, function() ns.Safe("zone ad", FlightAd) end)
end)
ns.On("PLAYER_REGEN_ENABLED", function()
  if zonePending == true then zonePending = nil; ns.After(2, function() ns.Safe("zone ad", FlightAd) end) end
end)
-- Landing: back to normal, and an unanswered flight box goes away.
ns.On("PLAYER_CONTROL_GAINED", function()
  ns.After(1, function()
    if UnitOnTaxi and UnitOnTaxi("player") then return end
    A.quietFlight = nil
    local r = Mem().adRound
    if r and r.flight and r.taxi then
      Mem().adRound = nil
      if A.adAsk and A.adAsk:IsShown() then A.adAsk:Hide() end
    end
  end)
end)

ns.OnReady(function()
  DB(); Mem()
  ns.Safe("fresh day", A.FreshDay)
  -- remember when you were last on, for the long-break check above
  C_Timer.NewTicker(60, ns.Guard("last seen", function() Mem().lastSeen = time() end))
  readyAt = GetTime() + 90
  C_Timer.NewTicker(60, ns.Guard("roster refresh", function() ns.RequestRoster() end))
  C_Timer.NewTicker(60, ns.Guard("presence", function() if ns.IsOfficer() and IsInGuild() then ns.Comm.Send("P", "", "GUILD") end end))
  C_Timer.NewTicker(15, ns.Guard("announce", Tick))
  -- Ad reminders belong to each officer, not just the one posting in guild chat.
  C_Timer.NewTicker(30, ns.Guard("ads", function()
    if IsInGuild() and ns.IsOfficer() and readyAt and GetTime() >= readyAt then ns.Safe("ads", TryAd) end
  end))
  ns.After(20, function()
    if IsInGuild() then
      if ns.IsOfficer() then ns.Comm.Send("P", "", "GUILD") end
      ns.Comm.Send("Q", tostring(DB().rev or 0), "GUILD")
      ns.After(30 + math.random() * 20, A.ClearOldOrder)   -- after any newer settings have come in
    end
    if C_Calendar and C_Calendar.OpenCalendar then pcall(C_Calendar.OpenCalendar) end
  end)
end)
