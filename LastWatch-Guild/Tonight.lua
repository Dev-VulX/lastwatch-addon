-- Last Watch: tonight. (1.30.0)
-- Which dungeon would help you and the guildies who are on right now? The website works out who has upgrades where, the Last Watch app
-- on the computer writes that down as a tiny add-on of its own (LastWatch-Tonight, the table LastWatchTonight), and this checks it
-- against who's online. When you and somebody else both need the same place, a box says so. Every dungeon, every character of yours.
-- An add-on can't go online itself, so without that app there's no list, and then none of this shows anywhere.
local _, ns = ...
local IsInGuild = ns.InGuild              -- Last Watch only (Core.lua)
local GL = ns.GuildLife
local GOLD, GREY, GREEN = GL.GOLD, GL.GREY, GL.GREEN
local T = { boxes = 0 }
ns.Tonight = T

local ROLE = { tank = "tank", heal = "healer", dps = "damage" }
local ORDER = { tank = 1, heal = 2, dps = 3 }
local GAP, BOX_FOR = 600, 60                -- at most one box in ten minutes, and it leaves by itself after one
local OLD = 3 * 86400                       -- a list older than this gets a word about it

function T.Has() return type(LastWatchTonight) == "table" and type(LastWatchTonight.lines) == "table" end
local function Set()
  local s = ns.db.settings
  if s.tonight == nil then s.tonight = true end
  return s
end
function T.On() return Set().tonight end
function T.SetOn(v) Set().tonight = v and true or false; ns.Log("tonight", "box " .. (v and "on" or "off")) end

---------------------------------------------------------------------------
-- The list from the website
---------------------------------------------------------------------------
local function Split(s, sep) local o = {}; for x in (s .. sep):gmatch("(.-)" .. sep) do o[#o + 1] = x end return o end
local read, bad
-- { { name, lo, hi, people = { [name] = { name, level, class, role, n, items = { { id, name } } } } } }
function T.Read()
  if read then return read end
  local out, d = {}, nil
  bad = 0
  for _, line in ipairs(T.Has() and LastWatchTonight.lines or {}) do
    local p = type(line) == "string" and Split(line, "\t") or {}
    if p[1] == "D" and p[2] and tonumber(p[3]) and tonumber(p[4]) then
      d = { name = ns.Line(p[2]), lo = tonumber(p[3]), hi = tonumber(p[4]), people = {} }
      out[#out + 1] = d
    elseif p[1] == "P" and d and p[2] and p[2] ~= "" and tonumber(p[6]) then
      local e = { name = ns.Line(p[2]), level = tonumber(p[3]) or 0, class = (p[4] or ""):upper():gsub("%s", ""), role = ROLE[p[5]] and p[5] or nil, n = tonumber(p[6]), items = {} }
      for id, name in ((p[7] or "") .. ";"):gmatch("(%d+)=([^;]*);") do e.items[#e.items + 1] = { id = tonumber(id), name = ns.Line(name) } end
      d.people[e.name] = e
    else bad = bad + 1 end
  end
  read = out
  return out
end
function T.Age() local at = T.Has() and tonumber(LastWatchTonight.at); return at and math.max(0, time() - at) or nil end

-- What's left for me there: something I've picked up since the website looked doesn't count any more.
local function Owned(id)
  local fn = (C_Item and C_Item.GetItemCount) or GetItemCount
  local ok, n = pcall(fn or function() return 0 end, id, true)
  if ok and type(n) == "number" and not (issecretvalue and issecretvalue(n)) then return n > 0 end
  return false
end
local function Left(me)
  local o = {}
  for _, it in ipairs(me.items) do if not Owned(it.id) then o[#o + 1] = it end end
  return o
end

-- Dungeons with something in them for me: { d, items, on = who needs it and is on, off = how many more need it }. Most people on first.
function T.List()
  local out, roster = {}, ns.Announce.Roster()
  local name, level = ns.Me(), UnitLevel("player") or 1
  for _, d in ipairs(T.Read()) do
    local me = d.people[name]
    local items = me and level <= d.hi + 3 and Left(me) or {}
    if #items > 0 then
      local e = { d = d, items = items, on = {}, off = 0 }
      for who, p in pairs(d.people) do
        local r = roster[who]
        if who ~= name and r and not (ns.Profile.IsMine and ns.Profile.IsMine(who)) and (r.level or p.level) <= d.hi + 3 then
          if r.online then e.on[#e.on + 1] = p else e.off = e.off + 1 end
        end
      end
      table.sort(e.on, function(a, b)
        local x, y = ORDER[a.role] or 4, ORDER[b.role] or 4
        if x ~= y then return x < y end
        if a.n ~= b.n then return a.n > b.n end
        return a.name < b.name
      end)
      out[#out + 1] = e
    end
  end
  table.sort(out, function(a, b)
    local x, y = math.min(4, #a.on), math.min(4, #b.on)      -- past a full group, more people don't make it better
    if x ~= y then return x > y end
    if #a.items ~= #b.items then return #a.items > #b.items end
    return a.d.name < b.d.name
  end)
  return out
end

local function Things(n) return n .. (n == 1 and " upgrade" or " upgrades") end
local function Who(p) return GL.ClassColor(p.class) .. p.name .. "|r" .. GREY .. " (" .. (p.role and ROLE[p.role] .. ", " or "") .. p.n .. ")|r" end
T._Who = Who

---------------------------------------------------------------------------
-- What the buttons do
---------------------------------------------------------------------------
-- Up to a full group: whoever is on, tanks and healers first. People already with me aren't asked again.
function T.Invite(e, test)
  local room = 5 - math.max(1, GetNumGroupMembers and GetNumGroupMembers() or 1)
  local fn, asked = (C_PartyInfo and C_PartyInfo.InviteUnit) or InviteUnit, {}
  for _, p in ipairs(e.on) do
    if #asked >= room then break end
    if not (UnitInParty and UnitInParty(p.name)) then
      if test or (fn and pcall(fn, p.name)) then asked[#asked + 1] = p.name end
    end
  end
  ns.Log("tonight", "invited to " .. e.d.name .. ": " .. (#asked > 0 and table.concat(asked, ", ") or "nobody") .. (test and " (test)" or ""))
  ns.Print(#asked > 0 and ((test and "This was only a test. For real it would invite " or "Invited ") .. table.concat(asked, ", ") .. (test and "." or " to your party."))
    or (room < 1 and "Your group is full." or "There was nobody to invite."))
  return asked
end
function T.Words(e)
  local names = {}
  for i = 1, math.min(4, #e.on) do names[i] = e.on[i].name:match("^(%S+)") end
  return "Anyone up for " .. e.d.name .. "?" .. (#names > 0 and (" There's something in there for me and " .. (#names > 1 and table.concat(names, ", ", 1, #names - 1) .. " and " or "") .. names[#names] .. ".") or "")
end
-- Puts the words in the chat box. Nothing is sent until you press Enter.
function T.Ask(e)
  local text = "/g " .. T.Words(e)
  local fn = (ChatFrameUtil and ChatFrameUtil.OpenChat) or ChatFrame_OpenChat
  if fn then pcall(fn, text) else ns.Print(T.Words(e)) end
end

---------------------------------------------------------------------------
-- The box
---------------------------------------------------------------------------
local box
local function MakeBox()
  local U = ns.UI
  local f = CreateFrame("Frame", "LastWatchTonightFrame", UIParent, U.BT)
  f:SetSize(430, 230); f:SetPoint("TOP", 0, -150); f:SetFrameStrata("HIGH")
  U.Skin(f, U.NAVY, U.GOLDC, 16)
  f:SetMovable(true); f:EnableMouse(true); f:RegisterForDrag("LeftButton"); f:SetClampedToScreen(true)
  f:SetScript("OnDragStart", f.StartMoving); f:SetScript("OnDragStop", f.StopMovingOrSizing)
  local crest = f:CreateTexture(nil, "ARTWORK"); ns.SetCrest(crest); crest:SetSize(36, 36); crest:SetPoint("TOPLEFT", 14, -12)
  f.title = GL.Text(f, "GameFontNormalLarge"); f.title:SetPoint("TOPLEFT", crest, "TOPRIGHT", 10, -2); f.title:SetPoint("RIGHT", -36, 0); f.title:SetWordWrap(false)
  f.mine = GL.Text(f, "GameFontHighlight"); f.mine:SetPoint("TOPLEFT", f.title, "BOTTOMLEFT", 0, -4); f.mine:SetPoint("RIGHT", -16, 0); f.mine:SetWordWrap(false)
  f.also = GL.Text(f, "GameFontHighlight"); f.also:SetPoint("TOPLEFT", crest, "BOTTOMLEFT", 2, -10); f.also:SetPoint("RIGHT", -16, 0); f.also:SetText("These guildies are on, and need something there too:")
  f.rows = {}
  for i = 1, 4 do
    local r = {}
    r.who = GL.Text(f, "GameFontHighlight"); r.who:SetPoint("TOPLEFT", f.also, "BOTTOMLEFT", 10, -6 - (i - 1) * 18); r.who:SetWidth(200); r.who:SetWordWrap(false)
    r.role = GL.Text(f, "GameFontHighlightSmall", 0.85, 0.85, 0.85); r.role:SetPoint("LEFT", r.who, "RIGHT", 8, 0); r.role:SetWidth(70)
    r.n = GL.Text(f, "GameFontNormalSmall"); r.n:SetPoint("LEFT", r.role, "RIGHT", 8, 0)
    f.rows[i] = r
  end
  f.more = GL.Text(f, "GameFontDisableSmall"); f.more:SetPoint("BOTTOMLEFT", 16, 44); f.more:SetPoint("RIGHT", -16, 0); f.more:SetWordWrap(false)
  local x = CreateFrame("Button", nil, f, "UIPanelCloseButton"); x:SetPoint("TOPRIGHT", -4, -4)
  local inv = U.Button(f, "Invite them", 104, function() local e, test = f.e, f.test; f:Hide(); if e then T.Invite(e, test) end end)
  inv:SetPoint("BOTTOMLEFT", 14, 12); inv.tip = "Invites them to your party, tanks and healers first, until it's full."
  local ask = U.Button(f, "Ask in guild chat", 128, function() local e = f.e; f:Hide(); if e then T.Ask(e) end end)
  ask:SetPoint("LEFT", inv, "RIGHT", 6, 0); ask.tip = "Writes it in your chat box. Nothing is sent until you press Enter."
  local see = U.Button(f, "Show me", 76, function() f:Hide(); GL.Show("tonight") end)
  see:SetPoint("LEFT", ask, "RIGHT", 6, 0); see.tip = "Every dungeon, who's on for it, and what's in there for you."
  local no = U.Button(f, "Not now", 74, function() f:Hide() end)
  no:SetPoint("BOTTOMRIGHT", -14, 12)
  local t = 0
  f:SetScript("OnUpdate", function(_, dt)
    t = t + dt
    if t < 0.5 then return end
    t = 0
    if GetTime() > (f.till or 0) and not (f.IsMouseOver and f:IsMouseOver()) then f:Hide() end
  end)
  f:Hide()
  return f
end
function T.ShowBox(list, test)
  local e = list[1]
  if not e then return end
  box = box or MakeBox()
  box.e, box.test, box.till = e, test, GetTime() + BOX_FOR
  box.title:SetText(e.d.name .. "?")
  local first = {}
  for i = 1, math.min(2, #e.items) do first[i] = e.items[i].name end
  box.mine:SetText(GREEN .. Things(#e.items) .. " for you|r" .. GREY .. ": " .. table.concat(first, ", ") .. (#e.items > 2 and " and more" or "") .. "|r")
  for i, r in ipairs(box.rows) do
    local p = e.on[i]
    r.who:SetText(p and (GL.ClassColor(p.class) .. p.name .. "|r") or ""); r.role:SetText(p and p.role and ROLE[p.role] or ""); r.n:SetText(p and Things(p.n) or "")
  end
  local more = {}
  if #e.on > 4 then more[1] = "and " .. (#e.on - 4) .. " more" end
  local n = 0
  for i = 2, #list do if #list[i].on > 0 then n = n + 1 end end
  if n > 0 then more[#more + 1] = n == 1 and ("Also good right now: " .. list[2].d.name) or (n .. " more dungeons are good right now") end
  box.more:SetText(table.concat(more, ". "))
  box:Show()
  if ns.Ping.Mode() ~= "box" and PlaySound and SOUNDKIT then pcall(PlaySound, SOUNDKIT.READY_CHECK or 8960) end
  T.boxes = T.boxes + 1
  ns.Log("tonight", "box: " .. e.d.name .. ", " .. #e.on .. " on, " .. #e.items .. " for me" .. (test and " (test)" or ""))
end

---------------------------------------------------------------------------
-- When to say something: somebody is on for a dungeon we haven't been told about together today
---------------------------------------------------------------------------
local lastBox, why = -GAP, "nothing checked yet"
local function Told()
  local day = date("%Y-%m-%d")
  local t = ns.db.tonightTold
  if type(t) ~= "table" or t.day ~= day then t = { day = day, k = {} }; ns.db.tonightTold = t end      -- kept, so a /reload doesn't say it all again
  return t.k
end
local function Key(e, p) return ns.Me() .. "#" .. e.d.name .. "#" .. p.name end
function T.Check()
  if not T.Has() then why = "no list from the website"; return end
  if not T.On() then why = "switched off"; return end
  if not IsInGuild() then why = "not in the guild"; return end
  if GetTime() - lastBox < GAP then why = "said something a little while ago"; return end
  local busy = ns.Ping.Busy()
  if busy then why = busy; return end
  if LastWatchPingFrame and LastWatchPingFrame:IsShown() then why = "another box is up"; return end
  local told, good, rest = Told(), nil, {}
  for _, e in ipairs(T.List()) do
    local new = false
    for _, p in ipairs(e.on) do if not told[Key(e, p)] then new = true end end
    if new and not good then good = e else rest[#rest + 1] = e end
  end
  if not good then why = "nobody new on who needs a dungeon you need"; return end
  for _, p in ipairs(good.on) do told[Key(good, p)] = true end
  lastBox, why = GetTime(), "said " .. good.d.name
  table.insert(rest, 1, good)
  T.ShowBox(rest)
end
ns.OnReady(function()
  if not T.Has() then return end
  ns.Log("tonight", T.Status())
  C_Timer.NewTicker(60, ns.Guard("tonight", T.Check))      -- the first look is a minute in, once the roster is there
end)

-- For the Tests page: the real box with what's true right now, or a made-up one when nobody's on.
function T.Test()
  local l = T.List()
  if not l[1] or #l[1].on == 0 then
    l = { { d = { name = "Gnomeregan", lo = 29, hi = 38 }, items = { { id = 1, name = "Something shiny" }, { id = 2, name = "Something sharp" } }, off = 0,
      on = { { name = "Test Tank", class = "WARRIOR", role = "tank", n = 3, items = {} }, { name = "Test Healer", class = "PRIEST", role = "heal", n = 2, items = {} } } } }
  end
  T.ShowBox(l, true)
end

function T.Status()
  if not T.Has() then return "no list: the Last Watch app hasn't written one on this computer (or WoW hasn't been restarted since it first did)" end
  local age, l, n = T.Age(), T.List(), 0
  for _, e in ipairs(l) do if #e.on > 0 then n = n + 1 end end
  return #T.Read() .. " dungeons, list is " .. (age and math.floor(age / 3600) .. " h old" or "undated") .. ", " .. #l .. " with something for " .. ns.Me() .. ", " .. n .. " with somebody on, "
    .. T.boxes .. " boxes shown, box " .. (T.On() and "on" or "off") .. ", last check: " .. why .. (bad and bad > 0 and (", " .. bad .. " lines couldn't be read") or "")
end

---------------------------------------------------------------------------
-- The page
---------------------------------------------------------------------------
if not T.Has() then return end
local ui = {}
GL.Add("tonight", "Tonight", "Interface\\Icons\\INV_Misc_GroupLooking", function(p)
  local U = ns.UI
  local h = GL.Text(p, "GameFontNormalLarge"); h:SetPoint("TOPLEFT", 4, -4); h:SetText("Where to go tonight")
  ui.sub = GL.Text(p, "GameFontHighlightSmall", 0.85, 0.85, 0.85); ui.sub:SetPoint("TOPLEFT", h, "BOTTOMLEFT", 0, -6); ui.sub:SetPoint("RIGHT", -6, 0)
  ui.on = GL.Check(p, "Tell me when somebody's on who needs the same dungeon", T.On, T.SetOn, "A small box, at most one every ten minutes. Never in a fight or inside a dungeon.")
  ui.on:SetPoint("TOPLEFT", ui.sub, "BOTTOMLEFT", -4, -4)
  local test = U.Button(p, "Test the box", 96, T.Test); test:SetPoint("TOPRIGHT", -6, -2); test.tip = "Shows the box now. Its Invite button invites nobody."
  ui.list = GL.List(p, 56, function(r)
    r.name = GL.Text(r, "GameFontNormal"); r.name:SetPoint("TOPLEFT", 8, -6); r.name:SetWidth(230); r.name:SetWordWrap(false)
    r.mine = GL.Text(r, "GameFontHighlightSmall"); r.mine:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", 0, -4); r.mine:SetWidth(230); r.mine:SetWordWrap(false)
    r.ask = U.Button(r, "Ask", 54, function() T.Ask(r.item) end); r.ask:SetPoint("RIGHT", -8, 0); r.ask.tip = "Writes it in your chat box. Nothing is sent until you press Enter."
    r.inv = U.Button(r, "Invite", 62, function() T.Invite(r.item) end); r.inv:SetPoint("RIGHT", r.ask, "LEFT", -4, 0); r.inv.tip = "Invites whoever is on and needs it, tanks and healers first."
    r.who = GL.Text(r, "GameFontHighlightSmall"); r.who:SetPoint("LEFT", 246, 0); r.who:SetPoint("RIGHT", r.inv, "LEFT", -8, 0); r.who:SetMaxLines(3)
    r:EnableMouse(true)
    r:SetScript("OnEnter", function(self)
      local e = self.item
      GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:SetText(e.d.name, 1, 0.82, 0)
      GameTooltip:AddLine("For you: " .. (function() local o = {}; for i, it in ipairs(e.items) do o[i] = it.name end return table.concat(o, ", ") end)(), 1, 1, 1, true)
      for _, x in ipairs(e.on) do
        local o = {}
        for i, it in ipairs(x.items) do o[i] = it.name end
        GameTooltip:AddLine(GL.ClassColor(x.class) .. x.name .. "|r: " .. table.concat(o, ", ") .. (x.n > #o and " and " .. (x.n - #o) .. " more" or ""), 0.85, 0.85, 0.85, true)
      end
      GameTooltip:Show()
    end)
    r:SetScript("OnLeave", function() GameTooltip:Hide() end)
  end, function(r, e)
    r.name:SetText(GOLD .. e.d.name .. "|r " .. GREY .. e.d.lo .. "-" .. e.d.hi .. "|r")
    r.mine:SetText(Things(#e.items) .. " for you")
    local o = {}
    for i = 1, math.min(4, #e.on) do o[i] = Who(e.on[i]) end
    r.who:SetText(#o > 0 and ("On now: " .. table.concat(o, ", ") .. (#e.on > 4 and " and " .. (#e.on - 4) .. " more" or ""))
      or (GREY .. (e.off > 0 and e.off .. (e.off == 1 and " guildie needs it, not on now" or " guildies need it, none on now") or "Nobody else needs it") .. "|r"))
    r.inv:SetShown(#e.on > 0)
  end)
  ui.list.panel:SetPoint("TOPLEFT", ui.on, "BOTTOMLEFT", 4, -6); ui.list.panel:SetPoint("BOTTOMRIGHT", 0, 0)
end, function()
  local age = T.Age()
  ui.sub:SetText("Every dungeon with something in it for " .. ns.Me() .. ", best one first. The number after a name is how many upgrades they'd get." ..
    (age and age > OLD and "\n" .. GREY .. "This list is " .. math.floor(age / 86400) .. " days old. Is the Last Watch app running?|r" or ""))
  ui.on.Sync()
  ui.list:SetData(T.List(), "Nothing in a dungeon beats what you're wearing right now.")
end, 1)
