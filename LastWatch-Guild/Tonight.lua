-- Last Watch: tonight. (1.30.0)
-- Which dungeon would help you and the guildies who are on right now? What drops where ships with the add-on (DungeonLoot.lua), and
-- everybody's gear is already shared between members' add-ons. So this works it out right here, for you and for whoever is on: no
-- website, no app, and guildies on an older version count too. When you and somebody else both need the same place, a box says so.
local _, ns = ...
local IsInGuild = ns.InGuild              -- Last Watch only (Core.lua)
local GL = ns.GuildLife
local GOLD, GREY, GREEN = GL.GOLD, GL.GREY, GL.GREEN
local T = { boxes = 0 }
ns.Tonight = T

local ROLE = { tank = "tank", heal = "healer", dps = "damage" }
local ORDER = { tank = 1, heal = 2, dps = 3 }
local GAP, BOX_FOR = 1800, 60                -- at most one box in half an hour, and it leaves by itself after one

local function Set()
  local s = ns.db.settings
  if s.tonight == nil then s.tonight = true end
  return s
end
function T.On() return Set().tonight end
function T.SetOn(v) Set().tonight = v and true or false; ns.Log("tonight", "box " .. (v and "on" or "off")) end

---------------------------------------------------------------------------
-- What the items are. The game only sends an item after it's been asked, so they're asked for a few at a time.
---------------------------------------------------------------------------
local Up = ns.Upgrades
local want, tries, missing = {}, {}, false
local TRIES, BATCH = 4, 25
local function Get(id)
  local i = Up.Raw(id)
  if i ~= nil then return i end
  if (tries[id] or 0) >= TRIES then return false end      -- the game doesn't know it: leave it out
  want[id], missing = true, true
  return nil
end
local function Fetch()
  if not next(want) or (InCombatLockdown and InCombatLockdown()) then return end
  local n = 0
  for id in pairs(want) do
    if n >= BATCH then break end
    n = n + 1
    tries[id] = (tries[id] or 0) + 1
    if Up.Raw(id) ~= nil or tries[id] >= TRIES then want[id] = nil end
  end
  if not next(want) then GL.Refresh("tonight") end
end
function T.Waiting() return next(want) ~= nil end

---------------------------------------------------------------------------
-- What one character still needs, from the gear their add-on shared
---------------------------------------------------------------------------
local known = {}                            -- name -> { gear, level, style, now = {}, [dungeon] = items }
local function Person(name, r, level, style)
  local k = known[name]
  if not k or k.gear ~= r.gear or k.level ~= level or k.style ~= style then k = { gear = r.gear, level = level, style = style, now = {}, ids = {} }; known[name] = k end
  if not next(k.ids) then
    for slot, s in pairs(r.gear) do k.ids[slot] = tonumber(tostring(s):match("^(%d+)")) end
  end
  return k
end
local function Items(name, r, class, level, style, d)
  local k = Person(name, r, level, style)
  if k[d] then return k[d] end
  local wearing = {}
  for _, id in pairs(k.ids) do wearing[id] = true end
  local out = {}
  missing = false
  for _, id in ipairs(d[4]) do
    local i = not wearing[id] and Get(id)
    if i and i.q >= 2 and i.req <= level and Up.Can(i, class, level) then
      i.score = i.score or {}
      local v = i.score[style]
      if not v then v = Up.Score(i, style); i.score[style] = v end
      local now = k.now[i.loc]
      if now == nil then
        local gap = missing
        missing = false
        now = Up.Now(i, style, function(sl) return k.ids[sl] end, Get) or false
        -- "of the Bear" and the like: the game only tells the plain item's numbers, so then a higher item level has to do.
        if now and now.id then
          for slot, wid in pairs(k.ids) do
            local gi, w = (r.gearInfo or {})[slot], wid == now.id and Get(wid)
            if w and gi and gi.n and gi.n ~= w.name and gi.n:find(w.name, 1, true) then now.l = gi.l or w.l end
          end
        end
        if not missing then k.now[i.loc] = now end
        missing = missing or gap
      end
      if now and v > 0 and v > now.v * 1.03 and i.l > (now.l or 0) then out[#out + 1] = { id = id, name = i.name, gain = v - now.v } end
    end
  end
  table.sort(out, function(a, b) if a.gain ~= b.gain then return a.gain > b.gain end return a.id < b.id end)
  if not missing then k[d] = out end
  return out
end
local function Enough(r)                    -- a sheet with hardly any gear on it isn't a sheet yet
  local n = 0
  for _ in pairs(type(r) == "table" and r.gear or {}) do n = n + 1 end
  return n >= 5 and r.class ~= nil
end
local function Fits(d, level) return level >= d[2] and level <= d[3] + 3 end
local function Role(class, roles, style)     -- only when they ticked one, or when the class can't do anything else
  if #Up.Styles(class) > 1 and not (roles and next(roles)) then return nil end
  return (style == "tank" or style == "bear") and "tank" or style == "heal" and "heal" or "dps"
end

-- What's left for me there: something that's already in my bags or bank doesn't count.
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
  local name, level, mine = ns.Me(), UnitLevel("player") or 1, ns.Profile.Mine()
  if not mine.class or not Enough(mine) then return out end
  for _, d in ipairs(ns.DungeonLoot) do
    local items = Fits(d, level) and Left({ items = Items(name, mine, mine.class, level, Up.Style(), d) }) or {}
    if #items > 0 then
      local e = { d = { name = d[1], lo = d[2], hi = d[3] }, items = items, on = {}, off = 0 }
      for who, r in pairs(ns.db.members) do
        local m = roster[who]
        local lv = m and (m.level or r.level) or 0
        if m and who ~= name and not ns.Profile.IsMine(who) and Fits(d, lv) and Enough(r) then
          if m.online then
            local style = Up.StyleFor(r.class, r.roles)
            local theirs = Items(who, r, r.class, lv, style, d)
            if #theirs > 0 then e.on[#e.on + 1] = { name = who, level = lv, class = r.class, role = Role(r.class, r.roles, style), n = #theirs, items = theirs } end
          else e.off = e.off + 1 end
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
  if not T.On() then why = "switched off"; return end
  if not IsInGuild() then why = "not in the guild"; return end
  if GetTime() - lastBox < GAP then why = "said something a little while ago"; return end
  local busy = ns.Ping.Busy()
  if busy then why = busy; return end
  if LastWatchPingFrame and LastWatchPingFrame:IsShown() then why = "another box is up"; return end
  local list = T.List()
  if T.Waiting() then why = "still looking items up"; return end
  local told, good, rest = Told(), nil, {}
  for _, e in ipairs(list) do
    local new = false
    for _, p in ipairs(e.on) do if not told[Key(e, p)] then new = true end end
    if new and not good then good = e else rest[#rest + 1] = e end
  end
  if not good then why = "nobody new on who needs a dungeon you need"; return end
  for _, e in ipairs(list) do for _, p in ipairs(e.on) do told[Key(e, p)] = true end end      -- the box mentions the others too, so they're said
  lastBox, why = GetTime(), "said " .. good.d.name
  table.insert(rest, 1, good)
  T.ShowBox(rest)
end
ns.OnReady(function()
  C_Timer.NewTicker(2, ns.Guard("tonight items", Fetch))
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
  local l, n, w = T.List(), 0, 0
  for _, e in ipairs(l) do if #e.on > 0 then n = n + 1 end end
  for _ in pairs(want) do w = w + 1 end
  return #ns.DungeonLoot .. " dungeons, " .. #l .. " with something for " .. ns.Me() .. " as " .. Up.Style() .. ", " .. n .. " with somebody on, " .. w .. " items still being looked up, "
    .. T.boxes .. " boxes shown, box " .. (T.On() and "on" or "off") .. ", last check: " .. why
end

---------------------------------------------------------------------------
-- The page
---------------------------------------------------------------------------
local ui = {}
GL.Add("tonight", "Tonight", "Interface\\Icons\\INV_Misc_GroupLooking", function(p)
  local U = ns.UI
  local h = GL.Text(p, "GameFontNormalLarge"); h:SetPoint("TOPLEFT", 4, -4); h:SetText("Where to go tonight")
  ui.sub = GL.Text(p, "GameFontHighlightSmall", 0.85, 0.85, 0.85); ui.sub:SetPoint("TOPLEFT", h, "BOTTOMLEFT", 0, -6); ui.sub:SetPoint("RIGHT", -120, 0)
  ui.on = GL.Check(p, "Tell me when somebody's on who needs the same dungeon", T.On, T.SetOn, "A small box, at most one every half hour. Never in a fight or inside a dungeon.")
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
        for i = 1, math.min(4, #x.items) do o[i] = x.items[i].name end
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
      or (GREY .. (e.off > 0 and e.off .. (e.off == 1 and " guildie the right level, not on now" or " guildies the right level, none on now") or "Nobody else is the right level") .. "|r"))
    r.inv:SetShown(#e.on > 0)
  end)
  ui.list.panel:SetPoint("TOPLEFT", ui.on, "BOTTOMLEFT", 4, -6); ui.list.panel:SetPoint("BOTTOMRIGHT", 0, 0)
end, function()
  local l = T.List()
  ui.sub:SetText("Every dungeon with something in it for " .. ns.Me() .. ", best one first. The number after a name is how many upgrades they'd get. A guide, not gospel: special effects aren't counted.")
  ui.on.Sync()
  ui.list:SetData(l, T.Waiting() and "Looking things up..." or "Nothing in a dungeon your level beats what you're wearing right now.")
end, 1)
