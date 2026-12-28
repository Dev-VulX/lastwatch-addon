-- Last Watch: the group ping. (1.29.0)
-- Someone asks for a group in guild chat, and everyone online with the add-on is told. The person asking doesn't need the add-on.
--   * GroupReader.lua works out what they want. If you fit (level and role) and you're free: a box with a sound that says why.
--     If you don't fit: one quiet line in your own chat.
--   * Busy (a fight, dungeon, raid, battleground, full group, away): it waits, and shows afterwards if they're still looking.
--   * WoW Forever hides chat from add-ons inside dungeons and during fights, so coming out, your add-on asks the others what's open.
--   * It ends when they say so, their group is full, they log off, or after half an hour. Nobody answered in five minutes: once more,
--     only for people who fit and are free.
-- Messages (guild channel):
--   f  how it's going: { w = who asked, n = people in the group, x = finished } from the one who asked, if they have the add-on
--   w  "what's still open?", after coming out of a dungeon or logging in
--   d  the answer: { l = { { w, k (text), t (seconds ago), a (answered) } } }, from one add-on
local _, ns = ...
local IsInGuild = ns.InGuild              -- Last Watch only (Core.lua)
local C, S, RD = ns.Comm, ns.Serialize, ns.Reader
local P = {}
ns.Ping = P

local GOLD, GREY, GREEN = "|cffd4af37", "|cff9d9d9d", "|cff40ff40"
local OPEN_FOR, AGAIN_AFTER, HOLD_FOR, SAME_GAP, BOX_FOR = 1800, 300, 600, 600, 60
local ROLE_WORD = { tank = "a tank", heal = "a healer", dps = "damage" }

local open = {}                            -- who -> request
P.open = open
P.stats = { boxes = 0, lines = 0, held = 0 }

local function Mode()                      -- "sound", "box", "off"
  return ns.db.settings.ping or "sound"
end
P.Mode = Mode
function P.SetMode(m) ns.db.settings.ping = m; ns.Log("ping", "group pings: " .. m) end
local function Secret(v) return issecretvalue and issecretvalue(v) end
local function Roster() return ns.Announce and ns.Announce.Roster and ns.Announce.Roster() or {} end
local function First(name) return name:match("^(%S+)") or name end

---------------------------------------------------------------------------
-- Me: do I fit, and am I free?
---------------------------------------------------------------------------
local function MyRoles()
  local _, class = UnitClass("player")
  return ns.PartyUp.RolesOf(ns.Me(), class)
end
-- fits, and one sentence on why or why not
function P.Fit(a)
  local lvl = UnitLevel("player") or 1
  local d = a.r.d and RD.byName[a.r.d]
  if d then
    if lvl < d[2] - 1 then return false, "You're " .. (d[2] - lvl) .. (d[2] - lvl == 1 and " level" or " levels") .. " too low for it." end
    if lvl > d[3] + 3 then return false, "You've outgrown it, but you could still help." end
  elseif a.level and math.abs(a.level - lvl) > 5 then
    return false, a.level > lvl and "They're quite a bit higher than you." or "You're quite a bit higher, but you could still help."
  end
  local want = {}
  for role in pairs(a.r.needs) do want[#want + 1] = role end
  table.sort(want, function(x, y) local o = { tank = 1, heal = 2, dps = 3 }; return o[x] < o[y] end)
  if #want == 0 then return true, d and "You're the right level for it." or "You're close to their level." end
  local mine = MyRoles()
  for _, role in ipairs(want) do
    if mine[role] then return true, "They need " .. ROLE_WORD[role] .. ", and you're " .. (d and "the right level." or "close to their level.") end
  end
  local words = {}
  for i, role in ipairs(want) do words[i] = ROLE_WORD[role] end
  return false, "They need " .. table.concat(words, " or ") .. "."
end
function P.Busy()
  if InCombatLockdown and InCombatLockdown() then return "in a fight" end
  if IsInInstance and IsInInstance() then return "in a dungeon, raid or battleground" end
  local afk = UnitIsAFK and UnitIsAFK("player")
  if afk and not Secret(afk) then return "away" end
  local n = GetNumGroupMembers and GetNumGroupMembers() or 0
  if not Secret(n) and n >= 5 then return "in a full group" end
  return nil
end

---------------------------------------------------------------------------
-- The box
---------------------------------------------------------------------------
local box, queue = nil, {}
local function Needs(a)
  local out = {}
  for _, role in ipairs({ "tank", "heal", "dps" }) do
    local n = a.r.needs[role]
    if n then out[#out + 1] = role == "dps" and (n > 1 and (n .. " damage") or "damage") or (role == "tank" and "tank" or "healer") end
  end
  if a.r.more then out[#out + 1] = a.r.more .. " more" end
  return #out > 0 and ("Looking for: " .. table.concat(out, ", ")) or nil
end
P.Needs = Needs

local function Close(why)
  if not box or not box:IsShown() then return end
  box.a = nil
  box:Hide()
  if why then ns.Log("ping", "box closed: " .. why) end
end
local function NextBox()
  while #queue > 0 do
    local a = table.remove(queue, 1)
    if a.test or (open[a.who] == a and not a.mineDone) then P.ShowBox(a); return end
  end
end

local function ComeText(a)
  local roles, guess = MyRoles()
  local can = {}
  if not guess then
    if roles.tank then can[#can + 1] = "tank" end
    if roles.heal then can[#can + 1] = "heal" end
    if roles.dps then can[#can + 1] = "DPS" end
  end
  local _, class = UnitClass("player")
  local zone = GetRealZoneText and GetRealZoneText() or ""
  return ("I'll come%s! I'm a level %d %s%s%s."):format(a.r.d and (" to " .. a.r.d) or "", UnitLevel("player") or 0, (UnitClass("player")) or class or "",
    #can > 0 and (" and can " .. table.concat(can, "/")) or "", zone ~= "" and (", in " .. zone) or "")
end
P._ComeText = ComeText

local function MakeBox()
  local U = ns.UI
  local f = CreateFrame("Frame", "LastWatchPingFrame", UIParent, U.BT)
  f:SetSize(430, 172)
  f:SetPoint("TOP", 0, -150)
  f:SetFrameStrata("HIGH")
  U.Skin(f, U.NAVY, U.GOLDC, 16)
  f:SetMovable(true); f:EnableMouse(true); f:RegisterForDrag("LeftButton"); f:SetClampedToScreen(true)
  f:SetScript("OnDragStart", f.StartMoving); f:SetScript("OnDragStop", f.StopMovingOrSizing)
  local crest = f:CreateTexture(nil, "ARTWORK"); ns.SetCrest(crest); crest:SetSize(36, 36); crest:SetPoint("TOPLEFT", 14, -12)
  f.title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
  f.title:SetPoint("TOPLEFT", crest, "TOPRIGHT", 10, -2); f.title:SetPoint("RIGHT", -36, 0); f.title:SetJustifyH("LEFT"); f.title:SetWordWrap(false)
  f.who = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  f.who:SetPoint("TOPLEFT", f.title, "BOTTOMLEFT", 0, -4); f.who:SetPoint("RIGHT", -16, 0); f.who:SetJustifyH("LEFT"); f.who:SetWordWrap(false)
  f.text = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  f.text:SetPoint("TOPLEFT", crest, "BOTTOMLEFT", 2, -10); f.text:SetPoint("RIGHT", -16, 0); f.text:SetJustifyH("LEFT"); f.text:SetMaxLines(2)
  f.why = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  f.why:SetPoint("TOPLEFT", f.text, "BOTTOMLEFT", 0, -6); f.why:SetPoint("RIGHT", -16, 0); f.why:SetJustifyH("LEFT")
  local x = CreateFrame("Button", nil, f, "UIPanelCloseButton"); x:SetPoint("TOPRIGHT", -4, -4)
  local come = U.Button(f, "I'll come", 100, function()
    local a = f.a
    if not a then return end
    a.mineDone = true
    if a.test then ns.Print("This was only a test, so nobody was whispered. For real it would say: \"" .. ComeText(a) .. "\"")
    else
      local ok, err = ns.Chat(ComeText(a), "WHISPER", a.who)
      ns.Log("ping", (ok and "told " or "couldn't whisper ") .. a.who .. " I'll come" .. (ok and "" or (": " .. tostring(err))))
      ns.Print(ok and ("Told " .. a.who .. " you'll come.") or ("Couldn't whisper " .. a.who .. "."))
    end
    f:Hide()
  end)
  come:SetPoint("BOTTOMLEFT", 14, 12)
  come.tip = "Whispers them your level, what you can play and where you are."
  local inv = U.Button(f, "Invite", 76, function()
    local a = f.a
    if not a then return end
    a.mineDone = true
    if a.test then ns.Print("This was only a test, so nobody was invited.")
    else
      local fn = (C_PartyInfo and C_PartyInfo.InviteUnit) or InviteUnit
      local ok, err = false, "no invite function"
      if fn then ok, err = pcall(fn, a.who) end
      ns.Log("ping", (ok and "party invite sent to " or "party invite failed for ") .. a.who .. (ok and "" or (": " .. tostring(err))))
      ns.Print(ok and ("Party invite sent to " .. a.who .. ".") or ("The party invite to " .. a.who .. " didn't work."))
    end
    f:Hide()
  end)
  inv:SetPoint("LEFT", come, "RIGHT", 6, 0)
  inv.tip = "Invites them to your party."
  local no = U.Button(f, "Not now", 80, function() if f.a then f.a.mineDone = true end f:Hide() end)
  no:SetPoint("LEFT", inv, "RIGHT", 6, 0)
  local wrong = U.Button(f, "Not a request", 116, function() if f.a then P.Wrong(f.a) end f:Hide() end)
  wrong:SetPoint("BOTTOMRIGHT", -14, 12)
  wrong.tip = "They weren't asking for a group. It's written in the debug report so the guessing gets better."
  f:SetScript("OnHide", function() f.a = nil; ns.After(0.8, NextBox) end)
  local t = 0
  f:SetScript("OnUpdate", function(_, dt)
    t = t + dt
    if t < 0.5 then return end
    t = 0
    if f.a and GetTime() > (f.till or 0) and not (f.IsMouseOver and f:IsMouseOver()) then Close("nobody clicked it") end
  end)
  f:Hide()
  return f
end

-- quiet: it's already on screen, only the words changed.
function P.ShowBox(a, quiet)
  box = box or MakeBox()
  if box:IsShown() and box.a ~= a then
    for _, q in ipairs(queue) do if q == a then return end end
    queue[#queue + 1] = a
    return
  end
  local r = Roster()[a.who] or {}
  local class = r.class or a.class
  box.a = a
  if not quiet then box.till = GetTime() + BOX_FOR end
  box.title:SetText(a.r.d and ("A group for " .. a.r.d) or (a.r.quest and "Someone needs a hand with a quest" or "Someone wants a group"))
  box.who:SetText(ns.GuildLife.ClassColor(class) .. a.who .. "|r" .. (a.level and (GREY .. "  level " .. a.level .. "|r") or "") ..
    (a.size and a.size > 1 and (GREY .. "  " .. a.size .. " of 5 so far|r") or "") .. (a.via and (GREY .. "  passed along by " .. First(a.via) .. "|r") or ""))
  box.text:SetText("\"" .. ns.Clean(a.text) .. "\"")
  local _, why = P.Fit(a)
  local needs = Needs(a)
  box.why:SetText((a.again and "Nobody has answered yet. " or "") .. (needs and (needs .. ". ") or "") .. why .. (a.also and (" " .. a.also) or ""))
  box:Show()
  if quiet then return end
  if Mode() == "sound" and PlaySound and SOUNDKIT then pcall(PlaySound, SOUNDKIT.READY_CHECK or 8960) end
  P.stats.boxes = P.stats.boxes + 1
  ns.Log("ping", "box: " .. a.who .. " wants " .. (a.r.d or "a group") .. (a.again and " (second time)" or "") .. ". " .. why)
end

function P.Wrong(a)
  a.mineDone, a.wrong = true, true
  local d = ns.db
  d.pingWrong = d.pingWrong or {}
  table.insert(d.pingWrong, { t = time(), x = a.text:sub(1, 200) })
  while #d.pingWrong > 40 do table.remove(d.pingWrong, 1) end
  ns.Log("ping", "marked as not a request: " .. a.text)
end

---------------------------------------------------------------------------
-- Telling me
---------------------------------------------------------------------------
local function Tell(a)
  if Mode() == "off" or a.mineDone then return end
  local fit, why = P.Fit(a)
  if not fit then
    if not a.lined then
      a.lined = true
      P.stats.lines = P.stats.lines + 1
      ns.Print(a.who .. (a.level and (" (" .. a.level .. ")") or "") .. " is looking for a group" .. (a.r.d and (" for " .. a.r.d) or "") .. ". " .. GREY .. why .. "|r")
      ns.Log("ping", "line: " .. a.who .. ", " .. (a.r.d or "a group") .. ". " .. why)
    end
    return
  end
  local busy = P.Busy()
  if busy then
    if not a.held then a.held = GetTime(); P.stats.held = P.stats.held + 1; ns.Log("ping", "held " .. a.who .. ": " .. busy) end
    return
  end
  a.held, a.shown = nil, true
  P.ShowBox(a)
end
P._Tell = Tell

local function Finish(who, why)
  local a = open[who]
  if not a then return end
  open[who] = nil
  if box and box:IsShown() and box.a == a then Close(why) end
  ns.Log("ping", who .. "'s request is over: " .. why)
  if ns.RefreshWindow then ns.RefreshWindow() end
end
P.Finish = Finish

-- Two people after the same thing: tell each about the other.
local function Pair(a)
  for who, b in pairs(open) do
    if who ~= a.who and a.r.d and b.r.d == a.r.d then
      a.also = who .. " asked for it too, " .. math.max(1, math.floor((GetTime() - b.at) / 60)) .. " min ago."
      if (a.who == ns.Me() or who == ns.Me()) and not a.paired then
        a.paired = true
        local other = a.who == ns.Me() and who or a.who
        ns.Print(GREEN .. other .. "|r wants " .. a.r.d .. " too. You could go together.")
        ns.Log("ping", "same dungeon as " .. other)
      end
    end
  end
end

-- A request, heard in chat or passed along by someone else's add-on.
local function New(who, text, r, ago, answered, via)
  local info = Roster()[who] or {}
  local a = { who = who, text = text, r = r, at = GetTime() - (ago or 0), level = info.level, class = info.class, answered = answered, via = via }
  -- the reader judges "dm" by level, so read again now that we know theirs
  if info.level then a.r = RD.Read(text, info.level) or r end
  open[who] = a
  Pair(a)
  if who == ns.Me() then
    a.mine = true
    P.sentSize = nil
    ns.Print(GREEN .. "Asked.|r Guildies with the add-on get a ping, and it tells them when your group is full.")
    ns.Log("ping", "your own request: " .. (a.r.d or "a group"))
    P.SendProgress()
  else
    Tell(a)
  end
  return a
end
P._New = New

---------------------------------------------------------------------------
-- Guild chat
---------------------------------------------------------------------------
local function Heard(text, author)
  if Secret(text) or Secret(author) or type(text) ~= "string" or type(author) ~= "string" then P.hidden = (P.hidden or 0) + 1; return end
  if not IsInGuild() then return end
  local who = ns.Short(author)
  local a = open[who]
  if a then
    if RD.Done(text) then return Finish(who, "they said they're sorted") end
    local r = RD.Read(text, a.level)
    if r then                                              -- asking again: newer words, no second box
      a.text, a.r, a.asks = text, r.d and r or { d = a.r.d, needs = r.needs, more = r.more, quest = r.quest }, (a.asks or 1) + 1
      if GetTime() - (a.lastAsk or a.at) > SAME_GAP and not a.mine then a.lastAsk = GetTime(); a.answered = nil; Tell(a) end
      return
    end
    return
  end
  -- an answer to somebody else's request
  for w, b in pairs(open) do
    if w ~= who and not b.answered and RD.Yes(text, GetTime() - b.at) then
      b.answered = who
      ns.Log("ping", who .. " answered " .. w)
    end
  end
  local r = RD.Read(text, (Roster()[who] or {}).level)
  if r then
    if P.last and P.last[who] and GetTime() - P.last[who] < SAME_GAP then ns.Log("ping", who .. " asked again so soon: not pinged twice"); return end
    P.last = P.last or {}
    P.last[who] = GetTime()
    New(who, text, r)
    if ns.Together and ns.Together.Snapshot then ns.Safe("snapshot", ns.Together.Snapshot, who, text) end
  end
end
P._Heard = Heard
ns.On("CHAT_MSG_GUILD", Heard)

---------------------------------------------------------------------------
-- How it's going
---------------------------------------------------------------------------
function P.SendProgress()
  local a = open[ns.Me()]
  if not a then return end
  local n = GetNumGroupMembers and GetNumGroupMembers() or 0
  if Secret(n) then return end
  n = math.max(1, n)
  local d = a.r.d and RD.byName[a.r.d]
  local full = d and d[4] or 5
  local inside = IsInInstance and IsInInstance()
  if n >= full or (inside and n > 1) then
    C.Send("f", S.Encode({ w = ns.Me(), n = n, x = true }), "GUILD")
    return Finish(ns.Me(), inside and "you went in" or "your group is full")
  end
  if P.sentSize ~= n then
    P.sentSize, a.size = n, n
    if n > 1 then C.Send("f", S.Encode({ w = ns.Me(), n = n }), "GUILD") end
  end
end
ns.On("GROUP_ROSTER_UPDATE", function() ns.Debounce("ping group", 2, P.SendProgress) end)

C.On("f", function(sender, payload)
  local m = S.Decode(payload)
  if type(m) ~= "table" or m.w ~= sender then return end          -- only about your own request
  local a = open[sender]
  if not a then return end
  if m.x == true then return Finish(sender, "their group is full") end
  if type(m.n) == "number" and m.n >= 1 and m.n <= 40 then
    a.size = math.floor(m.n)
    if a.size > 1 then a.answered = a.answered or "someone" end
    if box and box:IsShown() and box.a == a then P.ShowBox(a, true) end
  end
end)

-- "LFG The Deadmines, need a tank"
function P.InShort(r)
  local need = {}
  for _, x in ipairs({ { "tank", "a tank" }, { "heal", "a healer" }, { "dps", "DPS" } }) do if r.needs and r.needs[x[1]] then need[#need + 1] = x[2] end end
  return (r.quest and not r.d and "LF help with a quest" or "LFG " .. (r.d or "a dungeon")) .. (#need > 0 and (", need " .. table.concat(need, " and ")) or "")
end

-- What's still open? One add-on answers; the rest hear it and stay quiet.
local answeredAt = -999
local function Ask() if IsInGuild() and Mode() ~= "off" then C.Send("w", "1", "GUILD") end end
C.On("w", function(sender)
  if not ns.Sync.InGuild(sender) or not next(open) then return end
  local asked = GetTime()
  ns.After(1 + math.random() * 5, function()
    if answeredAt >= asked then return end
    local l = {}
    for who, a in pairs(open) do
      if #l < 6 and GetTime() - a.at < HOLD_FOR and not a.wrong then
        l[#l + 1] = { w = who, k = a.text:sub(1, 220), t = math.floor(GetTime() - a.at), a = a.answered and true or nil }
      end
    end
    if #l > 0 then answeredAt = GetTime(); C.Send("d", S.Encode({ l = l }), "GUILD") end
  end)
end)
C.On("d", function(sender, payload)
  answeredAt = GetTime()
  if not ns.Sync.InGuild(sender) then return end
  local m = S.Decode(payload)
  if type(m) ~= "table" or type(m.l) ~= "table" then return end
  for i = 1, math.min(#m.l, 6) do
    local e = m.l[i]
    if type(e) == "table" and type(e.w) == "string" and type(e.k) == "string" and type(e.t) == "number" and e.t >= 0 and e.t < HOLD_FOR
      and ns.Sync.InGuild(e.w) and not open[e.w] and e.w ~= ns.Me() and not (P.last and P.last[e.w] and GetTime() - P.last[e.w] < SAME_GAP) then
      local text = ns.Line(e.k:sub(1, 220))
      local r = RD.Read(text, (Roster()[e.w] or {}).level)
      if r then
        text = P.InShort(r)                                    -- 1.30.0: what they're after, never "their words" from somebody else
        P.last = P.last or {}
        P.last[e.w] = GetTime() - e.t
        ns.Log("ping", "heard about " .. e.w .. "'s request from " .. sender)
        New(e.w, text, r, e.t, e.a and "someone" or nil, sender)
      end
    end
  end
end)

---------------------------------------------------------------------------
-- Keeping up
---------------------------------------------------------------------------
local wasIn = false
local function Tick()
  local now, busy = GetTime(), P.Busy()
  local roster = Roster()
  for who, a in pairs(open) do
    if now - a.at > OPEN_FOR then Finish(who, "half an hour went by")
    elseif not a.mine and roster[who] and roster[who].online == false then Finish(who, "they logged off")
    elseif not a.mine then
      if a.held and now - a.at > HOLD_FOR then
        a.held, a.mineDone = nil, true
        ns.Log("ping", "let go of " .. who .. ": you were busy for too long")
      elseif a.held and not busy and not a.answered then Tell(a)
      elseif a.held and a.answered then a.held, a.mineDone = nil, true; ns.Log("ping", "let go of " .. who .. ": someone answered while you were busy")
      elseif not a.again and not a.answered and not a.mineDone and now - a.at > AGAIN_AFTER and not busy and P.Fit(a) then
        a.again = true
        Tell(a)
      end
    end
  end
end
P._Tick = Tick
ns.OnReady(function()
  C_Timer.NewTicker(5, ns.Guard("ping", Tick))
  ns.After(30 + math.random() * 10, Ask)
end)
ns.On("PLAYER_ENTERING_WORLD", function()
  local inside = IsInInstance and IsInInstance() or false
  if wasIn and not inside then ns.After(6, Ask) end
  wasIn = inside
end)

---------------------------------------------------------------------------
-- A pretend one, for the switch and the checkup
---------------------------------------------------------------------------
function P.Test()
  local lvl = UnitLevel("player") or 25
  local pick
  for _, d in ipairs(RD.DUNGEONS) do if lvl >= d[2] - 1 and lvl <= d[3] + 3 then pick = d end end
  local text = "anyone up for " .. (pick and pick[1] or "a dungeon") .. "?"
  P.ShowBox({ who = "Test Guildie", text = text, r = RD.Read(text, lvl) or { needs = {} }, at = GetTime(), level = lvl, class = "WARRIOR", test = true })
end

---------------------------------------------------------------------------
-- Party up: Find me a group, and the switch
---------------------------------------------------------------------------
local find
local pick = { need = {} }
function P.AskText()
  local need = {}
  for _, r in ipairs({ { "tank", "a tank" }, { "heal", "a healer" }, { "dps", "DPS" } }) do if pick.need[r[1]] then need[#need + 1] = r[2] end end
  local roles, guess = MyRoles()
  local can = {}
  if not guess then
    if roles.tank then can[#can + 1] = "tank" end
    if roles.heal then can[#can + 1] = "heal" end
    if roles.dps then can[#can + 1] = "DPS" end
  end
  return ("Anyone up for %s?%s I'm level %d%s."):format(pick.d or "a dungeon", #need > 0 and (" Need " .. table.concat(need, " and ") .. ".") or "",
    UnitLevel("player") or 0, #can > 0 and (" and can " .. table.concat(can, "/")) or "")
end
P.pick = pick
local function MakeFind()
  local U, GL = ns.UI, ns.GuildLife
  local f = CreateFrame("Frame", "LastWatchFindGroupFrame", UIParent, U.BT)
  f:SetSize(440, 236); f:SetPoint("CENTER"); f:SetFrameStrata("DIALOG"); f:SetToplevel(true)
  U.Skin(f, U.NAVY, U.GOLDC, 16)
  f:SetMovable(true); f:EnableMouse(true); f:RegisterForDrag("LeftButton"); f:SetClampedToScreen(true)
  f:SetScript("OnDragStart", f.StartMoving); f:SetScript("OnDragStop", f.StopMovingOrSizing)
  tinsert(UISpecialFrames, "LastWatchFindGroupFrame")
  local h = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge"); h:SetPoint("TOPLEFT", 18, -16); h:SetText("Find me a group")
  local x = CreateFrame("Button", nil, f, "UIPanelCloseButton"); x:SetPoint("TOPRIGHT", -4, -4)
  local preview
  local function Show() preview:SetText(GREY .. "Guild chat will say:|r " .. P.AskText()) end
  f.what = U.Dropdown(f, 270, function()
    local o = { { label = "Any dungeon", value = false, current = not pick.d } }
    for _, d in ipairs(ns.Runs.Choices(f.all)) do o[#o + 1] = { label = d[1] .. " (" .. d[2] .. "-" .. d[3] .. ")", value = d[1], current = pick.d == d[1] } end
    if not f.all then o[#o + 1] = { label = GREY .. "Show every dungeon|r", value = "all" } end
    return o
  end, function(v)
    if v == "all" then f.all = true; ns.After(0, function() f.what:Click() end); return end
    pick.d = v or nil
    f.what.label:SetText(pick.d or "Any dungeon"); Show()
  end)
  f.what:SetPoint("TOPLEFT", h, "BOTTOMLEFT", 0, -14)
  local l = f:CreateFontString(nil, "OVERLAY", "GameFontNormal"); l:SetPoint("TOPLEFT", f.what, "BOTTOMLEFT", 2, -16); l:SetText("We still need:")
  local prev = l
  f.checks = {}
  for i, r in ipairs({ { "tank", "Tank" }, { "heal", "Healer" }, { "dps", "Damage" } }) do
    local c = GL.Check(f, r[2], function() return pick.need[r[1]] end, function(v) pick.need[r[1]] = v or nil; Show() end)
    c:SetPoint("LEFT", i == 1 and l or prev, "RIGHT", i == 1 and 10 or 56, 0)
    f.checks[i] = c; prev = c
  end
  preview = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight"); preview:SetPoint("TOPLEFT", l, "BOTTOMLEFT", 0, -18); preview:SetPoint("RIGHT", -18, 0); preview:SetJustifyH("LEFT")
  local go = U.Button(f, "Ask the guild", 140, function()
    if open[ns.Me()] then return ns.Print("You've already asked. Give the guild a few minutes.") end
    local ok, err = ns.Chat(P.AskText(), "GUILD")
    ns.Log("ping", ok and "asked in guild chat" or ("couldn't post in guild chat: " .. tostring(err)))
    if not ok then ns.Print("The game didn't let the add-on post that. Type it in guild chat and it works the same.") end
    f:Hide()
  end)
  go:SetPoint("BOTTOMLEFT", 16, 14)
  f:SetScript("OnShow", function() f.all = false; f.what.label:SetText(pick.d or "Any dungeon"); for _, c in ipairs(f.checks) do c.Sync() end; Show() end)
  f:Hide()
  return f
end
function P.Find()
  find = find or MakeFind()
  find:Show()
end

local MODES = { { "sound", "Group pings: box and sound" }, { "box", "Group pings: box only" }, { "off", "Group pings: off" } }
function P.BuildControls(p, U)
  local b = U.Main(U.Button(p, "Find me a group", 140, P.Find))
  b:SetPoint("TOPRIGHT", -18, -4)
  b.tip = "Asks in guild chat for you, and everyone with the add-on gets a ping."
  local t = U.Button(p, "Test", 54, P.Test)
  t:SetPoint("RIGHT", b, "LEFT", -6, 0)
  t.tip = "Shows you what a group ping looks like. Nobody else sees it."
  local d = U.Dropdown(p, 218, function()
    local o = {}
    for _, m in ipairs(MODES) do o[#o + 1] = { label = m[2], value = m[1], current = Mode() == m[1] } end
    return o
  end, function(v) P.SetMode(v); P.SyncControls() end)
  d:SetPoint("RIGHT", t, "LEFT", -6, 0)
  P.SyncControls = function() for _, m in ipairs(MODES) do if m[1] == Mode() then d.label:SetText(m[2]) end end end
  P.SyncControls()
end
