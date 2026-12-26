-- Last Watch: who needs what. (1.30.0)
-- The Darkmoon Faire and reputations both take things you'd otherwise sell. Everybody picks what they're after, and then:
--   * pointing at one of those things says what it's for and which guildies want it
--   * picking one up says who you could send it to (or that you should hang on to it)
--   * selling one to a vendor says so, while you can still buy it back
-- Guild life > Faire and reps has the list. Things are matched by item number; the few whose number isn't known yet, by name.
--
-- Everyone has one entry on the shared board (Board.lua, kind "need"), which only they can change:
--   items = { [item number] = how many they still need }, reps = { reputation keys they're working on }
-- What you want is saved in ns.db.wants[your name]; what goes to the guild is that minus what's in your bags and bank.
local _, ns = ...
local IsInGuild = ns.InGuild              -- Last Watch only (Core.lua)
local GL, Bd = ns.GuildLife, ns.Board
local GOLD, GREY, GREEN = GL.GOLD, GL.GREY, GL.GREEN
local Nd = {}
ns.Needs = Nd

---------------------------------------------------------------------------
-- What the Faire takes
---------------------------------------------------------------------------
-- item number, name, how many make a set, tickets for a set, level to hand it in, who takes it
local FAIRE = {
  { 5134, "Small Furry Paw", 5, 1, 1, "Yebb Neblegear" }, { 11407, "Torn Bear Pelt", 5, 4, 10, "Yebb Neblegear" }, { 4582, "Soft Bushy Tail", 5, 8, 20, "Yebb Neblegear" },
  { 5117, "Vibrant Plume", 5, 12, 30, "Yebb Neblegear" }, { 11404, "Evil Bat Eye", 10, 20, 40, "Yebb Neblegear" }, { 19933, "Glowing Scorpid Blood", 10, 20, 40, "Yebb Neblegear" },
  { 3240, "Coarse Weightstone", 10, 1, 1, "Kerri Hicks" }, { 3486, "Heavy Grinding Stone", 7, 4, 10, "Kerri Hicks" }, { 3835, "Green Iron Bracers", 3, 8, 20, "Kerri Hicks" },
  { 7945, "Big Black Mace", 1, 12, 30, "Kerri Hicks" }, { 12644, "Dense Grinding Stone", 8, 20, 40, "Kerri Hicks" },
  { 2309, "Embossed Leather Boots", 3, 1, 1, "Chronos" }, { 2314, "Toughened Leather Armor", 3, 4, 10, "Chronos" }, { 5739, "Barbaric Harness", 3, 8, 20, "Chronos" },
  { 8185, "Turtle Scale Leggings", 1, 12, 30, "Chronos" }, { 15564, "Rugged Armor Kit", 8, 20, 40, "Chronos" },
  { 4363, "Copper Modulator", 5, 1, 1, "Rinling" }, { 4375, "Whirring Bronze Gizmo", 7, 4, 10, "Rinling" }, { 9313, "Green Firework", 36, 8, 20, "Rinling" },
  { 11590, "Mechanical Repair Kit", 6, 12, 30, "Rinling" }, { 15994, "Thorium Widget", 6, 20, 40, "Rinling" },
  { 11325, "Dark Iron Ale Mug", 2, 0, 1, "Morja" },
}
-- The four decks: the Ace, then Two to Eight in a row.
local DECKS = { { "Beasts", 19227, 19230 }, { "Warlords", 19258, 19259 }, { "Elementals", 19268, 19269 }, { "Portals", 19276, 19278 } }
-- 2027's Faires, from the game's own calendar: year, month, first day, last full day, where. Add the next year's here once the game shows them.
local DATES = {
  { 2027, 1, 4, 10, "Elwynn Forest" }, { 2027, 2, 8, 14, "Mulgore" }, { 2027, 3, 8, 14, "Elwynn Forest" }, { 2027, 4, 5, 11, "Mulgore" }, { 2027, 5, 3, 9, "Elwynn Forest" },
  { 2027, 6, 7, 13, "Mulgore" }, { 2027, 7, 5, 11, "Elwynn Forest" }, { 2027, 8, 9, 15, "Mulgore" }, { 2027, 9, 6, 12, "Elwynn Forest" }, { 2027, 10, 4, 10, "Mulgore" },
  { 2027, 11, 8, 14, "Elwynn Forest" }, { 2027, 12, 6, 12, "Mulgore" },
}
local MONTH = { "January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December" }

---------------------------------------------------------------------------
-- What reputations take, over and over
---------------------------------------------------------------------------
-- key, name, { item number (or name, if the number isn't known), name }
local REPS = {
  { "gelkis", "Gelkis Clan", { { 254432, "Carved Centaur Totem" } } },
  { "magram", "Magram Clan", { { 254432, "Carved Centaur Totem" } } },
  { "timbermaw", "Timbermaw Hold", { { 21377, "Deadwood Headdress Feather" }, { 21383, "Winterfall Spirit Beads" } } },
  { "barkskin", "Barkskin Burrow", { { "Deadwood Tribal Beads", "Deadwood Tribal Beads" } } },
  { "argent", "Argent Dawn", { { 12840, "Minion's Scourgestone" }, { 12841, "Invader's Scourgestone" }, { 12843, "Corruptor's Scourgestone" } } },
  { "thorium", "Thorium Brotherhood", { { 18945, "Dark Iron Residue" }, { 18944, "Incendosaur Scale" }, { 11370, "Dark Iron Ore" }, { 11382, "Blood of the Mountain" },
    { 17010, "Fiery Core" }, { 17011, "Lava Core" }, { 17012, "Core Leather" } } },
  { "ravenholdt", "Ravenholdt", { { 17124, "Syndicate Emblem" }, { 16885, "Heavy Junkbox" } } },
  { "high", "High Order", { { 2592, "Wool Cloth" }, { 4306, "Silk Cloth" }, { 14047, "Runecloth" } } },
  { "cities", "the city cloth collectors", { { 14047, "Runecloth" } } },
}
Nd.FAIRE, Nd.REPS, Nd.DECKS = FAIRE, REPS, DECKS

local faireOf, deckOf, repsOf, repByKey, watched = {}, {}, {}, {}, {}   -- by item number (or name)
for _, f in ipairs(FAIRE) do faireOf[f[1]] = f; watched[#watched + 1] = f[1] end
for _, d in ipairs(DECKS) do
  deckOf[d[2]] = d; watched[#watched + 1] = d[2]
  for i = 0, 6 do deckOf[d[3] + i] = d; watched[#watched + 1] = d[3] + i end
end
for _, r in ipairs(REPS) do
  repByKey[r[1]] = r
  for _, it in ipairs(r[3]) do
    if not repsOf[it[1]] then repsOf[it[1]] = {}; watched[#watched + 1] = it[1] end
    table.insert(repsOf[it[1]], r)
  end
end
local function Card(d, i) return i == 1 and d[2] or d[3] + i - 2 end      -- 1 is the Ace

local function Hidden(v) return issecretvalue and issecretvalue(v) end
local function Fighting() return InCombatLockdown and InCombatLockdown() end
local function Set() local s = ns.db.settings; s.needs = s.needs or { tips = true, chat = true }; return s.needs end
function Nd.On(key) return Set()[key] ~= false end
function Nd.SetOn(key, v) Set()[key] = v and true or false end
local function Mine()
  local me = ns.Me() or "?"
  ns.db.wants = ns.db.wants or {}
  ns.db.wants[me] = ns.db.wants[me] or { items = {}, reps = {} }
  return ns.db.wants[me]
end
Nd.Mine = Mine
local function Have(item, bagsOnly)
  local f = (C_Item and C_Item.GetItemCount) or GetItemCount
  local ok, n = pcall(f, item, not bagsOnly)
  return ok and not Hidden(n) and type(n) == "number" and n or 0
end

-- "is in Elwynn Forest until January 10", true / "opens January 4 in Elwynn Forest", false
function Nd.When(now)
  now = now or time()
  for _, d in ipairs(DATES) do
    if now < time({ year = d[1], month = d[2], day = d[4] + 1, hour = 0 }) then
      if now >= time({ year = d[1], month = d[2], day = d[3], hour = 0 }) then return "is in " .. d[5] .. " until " .. MONTH[d[2]] .. " " .. d[4], true end
      return "opens " .. MONTH[d[2]] .. " " .. d[3] .. " in " .. d[5], false
    end
  end
end

---------------------------------------------------------------------------
-- What the guild needs
---------------------------------------------------------------------------
local byItem, byRep, stale = {}, {}, true
local FRESH = 60 * 86400                    -- nobody's list counts once it's two months old
Bd.Define("need", {
  fields = { items = { "map", 60, 4 }, reps = { "list", 20, 20 } },
  may = function(new, old, who) return new.by == who and new.id == who .. "#need" end,
  expire = function(o) return time() - (o.t or 0) > FRESH end,
  onChange = function() stale = true end,
})
local function Index()
  if not stale then return end
  stale = false
  byItem, byRep = {}, {}
  for _, o in ipairs(Bd.List("need")) do
    if ns.Sync.InGuild(o.by) then
      for id, n in pairs(o.items or {}) do
        n = tonumber(n)
        id = tonumber(id) or id
        if n and n > 0 then
          byItem[id] = byItem[id] or {}
          table.insert(byItem[id], { name = o.by, n = math.min(999, math.floor(n)) })
        end
      end
      for _, key in ipairs(o.reps or {}) do
        if repByKey[key] then byRep[key] = byRep[key] or {}; table.insert(byRep[key], { name = o.by }) end
      end
    end
  end
end
ns.On("GUILD_ROSTER_UPDATE", function() stale = true end)

-- People, whoever's online first. Leaves you out unless `me`.
local function People(list, me)
  local out, roster = {}, ns.Announce and ns.Announce.Roster and ns.Announce.Roster() or {}
  for _, p in ipairs(list or {}) do
    if me or p.name ~= ns.Me() then out[#out + 1] = { name = p.name, n = p.n, online = (roster[p.name] or {}).online == true or p.name == ns.Me() } end
  end
  table.sort(out, function(a, b) if a.online ~= b.online then return a.online end return a.name < b.name end)
  return out
end
function Nd.ForFaire(id, me) Index(); return People(byItem[id], me) end
function Nd.ForDeck(suit, me)
  Index()
  local l = People(byItem["deck " .. suit], me)
  for _, p in ipairs(l) do p.n = nil end      -- collecting it or not; there's no number
  return l
end
function Nd.ForRep(key, me) Index(); return People(byRep[key], me) end
-- How many you're still short of yourself.
function Nd.Short(id) local w = Mine().items[id]; return w and math.max(0, w - Have(id)) or 0 end

local function Names(list, max, plain)
  local l = {}
  for i = 1, math.min(max, #list) do
    local p = list[i]
    l[i] = (plain and "" or p.online and GREEN or GREY) .. p.name .. (plain and "" or "|r") .. (p.n and " (" .. p.n .. ")" or "")
  end
  if #list > max then l[#l + 1] = "and " .. (#list - max) .. " more" end
  return table.concat(l, ", ")
end

-- Everything an item is for, or nil: { faire = row, deck = row, reps = { rep, ... } }
function Nd.What(id, name)
  local reps = repsOf[id] or (name and repsOf[name])
  if faireOf[id] or deckOf[id] or reps then return { faire = faireOf[id], deck = deckOf[id], reps = reps } end
end
function Nd.Worth(f)
  if f[4] == 0 then return "2 of them win you a Jubling" end
  return ("%d for %d ticket%s%s"):format(f[3], f[4], f[4] == 1 and "" or "s", f[5] > 1 and ", from level " .. f[5] or "")
end
local Worth = Nd.Worth

---------------------------------------------------------------------------
-- On tooltips. ChatNames.lua calls this from its item tooltip hook.
---------------------------------------------------------------------------
function Nd.OnItem(tooltip, data)
  if not ns.db or not Nd.On("tips") then return end
  local id = data and data.id
  if not id or Hidden(id) or type(id) ~= "number" then return end
  if tooltip.IsForbidden and tooltip:IsForbidden() then return end
  local w = Nd.What(id, ns.ItemInfo(id))
  if not w then return end
  local guild, any = IsInGuild(), false
  local function Line(t) any = true; tooltip:AddLine(t, 1, 1, 1, true) end
  if w.faire then
    Line(GOLD .. "Darkmoon Faire:|r " .. Worth(w.faire) .. ". Hang on to it.")
    local short = Nd.Short(id)
    if short > 0 then Line("You still need " .. short .. ".") end
    local l = guild and Nd.ForFaire(id) or {}
    if #l > 0 then Line(GOLD .. "Needed by:|r " .. Names(l, 4)) end
  elseif w.deck then
    Line(GOLD .. "Darkmoon Faire:|r part of the " .. w.deck[1] .. " Deck. Ace to Eight makes one.")
    local l = guild and Nd.ForDeck(w.deck[1]) or {}
    if #l > 0 then Line(GOLD .. "Collecting this deck:|r " .. Names(l, 4)) end
  end
  for _, r in ipairs(guild and w.reps or {}) do
    local l = Nd.ForRep(r[1])
    if Mine().reps[r[1]] then Line(GOLD .. r[2]:gsub("^%l", string.upper) .. ":|r hang on to it, you're working on this.")
    elseif #l > 0 then Line(GOLD .. r[2]:gsub("^%l", string.upper) .. ":|r wanted by " .. Names(l, 4)) end
  end
  if any and not Nd.toldTip then Nd.toldTip = true; ns.Log("needs", "added to an item tooltip") end
end

---------------------------------------------------------------------------
-- When you pick one up, sell one or open a mailbox
---------------------------------------------------------------------------
local had, told, sold, turnedIn = nil, {}, {}, -100
local function Say(t) ns.Print(t); Nd.last = t end
local function NameOf(id)
  if faireOf[id] then return faireOf[id][2] end
  if type(id) == "string" then return id end
  for _, r in ipairs(repsOf[id] or {}) do for _, x in ipairs(r[3]) do if x[1] == id then return x[2] end end end
  return ns.ItemInfo(id) or "This card"
end
-- What to say about picking this up, or nil to say nothing.
function Nd.Tell(id)
  local w = Nd.What(id)
  if not w then return nil end
  local name, guild = NameOf(id), IsInGuild()
  if w.faire then
    if Nd.Short(id) > 0 then return name .. ": you still need " .. Nd.Short(id) .. " for the Darkmoon Faire." end
    local l = guild and Nd.ForFaire(id) or {}
    if #l > 0 then return name .. " is for the Darkmoon Faire. You could send it to " .. Names(l, 3, true) .. "." end
    local when = Nd.When()
    return "Hang on to " .. name .. ". The Darkmoon Faire takes " .. Worth(w.faire) .. "." .. (when and " It " .. when .. "." or "")
  elseif w.deck then
    local l = guild and not Mine().items["deck " .. w.deck[1]] and Nd.ForDeck(w.deck[1]) or {}
    return name .. " is for the " .. w.deck[1] .. " Deck at the Darkmoon Faire." .. (#l > 0 and " You could send it to " .. Names(l, 3, true) .. "." or " Hang on to it.")
  end
  if not guild then return nil end
  for _, r in ipairs(w.reps) do if Mine().reps[r[1]] then return nil end end      -- you're keeping those already
  for _, r in ipairs(w.reps) do
    local l = Nd.ForRep(r[1])
    if #l > 0 then return name .. " is for " .. r[2] .. ". You could send it to " .. Names(l, 3, true) .. "." end
  end
end

local function Look()
  if not ns.db then return end
  if Fighting() then Nd.later = true; return end
  Nd.later = nil
  local now, changed = {}, false
  for _, id in ipairs(watched) do
    local n = Have(id)
    now[id] = n
    local was = had and had[id] or 0
    if had and n ~= was then
      changed = true
      if n > was then
        local t = Nd.On("chat") and not told[id] and Nd.Tell(id)
        if t then told[id] = true; Say(t); ns.Log("needs", "told you about " .. NameOf(id)) end
      elseif Mine().items[id] and GetTime() - turnedIn < 5 then       -- handed in: that many fewer to find
        local left = Mine().items[id] - (was - n)
        Mine().items[id] = left > 0 and left or nil
        ns.Log("needs", "handed in " .. (was - n) .. " " .. NameOf(id))
      end
    end
  end
  had = now
  if changed then Nd.Share(); GL.Refresh("needs") end
end
Nd._Look = Look
ns.On("BAG_UPDATE_DELAYED", function() ns.Debounce("needs bags", 1, Look) end)
ns.On("PLAYER_REGEN_ENABLED", function() if Nd.later then ns.Debounce("needs bags", 1, Look) end end)
ns.On("QUEST_TURNED_IN", function() turnedIn = GetTime() end)

-- Selling: say so while it can still be bought back. Works whichever add-on or button did the selling.
local function Selling(bag, slot)
  if not (MerchantFrame and MerchantFrame:IsShown()) or not Nd.On("chat") then return end
  local f = (C_Container and C_Container.GetContainerItemID) or GetContainerItemID
  local id = f and f(bag, slot)
  if not id or Hidden(id) or sold[id] or not (faireOf[id] or deckOf[id]) then return end
  sold[id] = true
  Say("You're selling " .. NameOf(id) .. ", and the Darkmoon Faire takes those. You can still get it back on the vendor's Buyback tab.")
  ns.Log("needs", "warned about selling " .. NameOf(id))
end
Nd._Selling = Selling
ns.On("MERCHANT_SHOW", function() wipe(sold) end)

-- What's in your bags that somebody else could use and you don't need: { { id, name, have, people } }
function Nd.Spare()
  local out = {}
  if not IsInGuild() then return out end
  for _, id in ipairs(watched) do
    local n = Have(id, true)
    if n > 0 then
      local w, keep, people = Nd.What(id), false, {}
      for _, r in ipairs(w.reps or {}) do if Mine().reps[r[1]] then keep = true end end
      if w.deck and Mine().items["deck " .. w.deck[1]] then keep = true end
      if w.faire and Mine().items[id] then n = math.min(n, Have(id) - Mine().items[id]) end
      if w.faire then people = Nd.ForFaire(id) elseif w.deck then people = Nd.ForDeck(w.deck[1]) end
      for _, r in ipairs(w.reps or {}) do if #people == 0 then people = Nd.ForRep(r[1]) end end
      if not keep and n > 0 and #people > 0 then out[#out + 1] = { id = id, name = NameOf(id), have = n, people = people } end
    end
  end
  return out
end
local mailTold
ns.On("MAIL_SHOW", function()
  if mailTold or not Nd.On("chat") then return end
  local l = Nd.Spare()
  if #l == 0 then return end
  mailTold = true
  Say("You've got something a guildie needs: " .. l[1].name .. ", for " .. l[1].people[1].name .. (#l > 1 and ", and " .. (#l - 1) .. " more" or "") .. ". Guild life > Faire and reps fills in the letter for you.")
end)

---------------------------------------------------------------------------
-- Telling the guild what you need
---------------------------------------------------------------------------
local function Put()
  if not IsInGuild() or not ns.Me() then return end
  local items, reps, any = {}, {}, false
  for id, want in pairs(Mine().items) do
    local n = type(id) == "string" and 1 or math.max(0, want - Have(id))
    if n > 0 then items[tostring(id)] = math.min(999, n); any = true end
  end
  for key, on in pairs(Mine().reps) do if on and repByKey[key] then reps[#reps + 1] = key; any = true end end
  table.sort(reps)
  local id = ns.Me() .. "#need"
  local old = Bd.Get("need", id)
  if not old and not any then return end
  if old and time() - (old.t or 0) < 14 * 86400 then      -- nothing new to say
    local same = table.concat(old.reps or {}, ",") == table.concat(reps, ",")
    for k, v in pairs(items) do if tonumber((old.items or {})[k]) ~= v then same = false end end
    for k in pairs(old.items or {}) do if not items[k] then same = false end end
    if same then return end
  end
  if Bd.Write("need", id, { items = items, reps = reps }) then ns.Log("needs", "shared what you need") end
end
Nd._Put = Put
function Nd.Share(soon) ns.Debounce("needs share", soon and 3 or 60, Put) end       -- looting a stack is one message, not twenty
function Nd.Want(id, n)
  Mine().items[id] = n and n > 0 and n or nil
  told[id] = nil
  Nd.Share(true)
  ns.Log("needs", "you want " .. tostring(n or 0) .. " " .. NameOf(id))
end
function Nd.WorkOn(key, on)
  Mine().reps[key] = on and true or nil
  Nd.Share(true)
  ns.Log("needs", (on and "working on " or "not working on ") .. repByKey[key][2])
end

ns.OnReady(function()
  if hooksecurefunc then
    if C_Container and C_Container.UseContainerItem then hooksecurefunc(C_Container, "UseContainerItem", function(b, s) ns.Safe("needs sell", Selling, b, s) end)
    elseif UseContainerItem then hooksecurefunc("UseContainerItem", function(b, s) ns.Safe("needs sell", Selling, b, s) end) end
  end
  ns.After(10, function() Look(); Nd.Share() end)
end)

-- For Stashwise, Worthwhile and Handiwork: should this be kept, and what for?
LastWatchAPI = LastWatchAPI or {}
function LastWatchAPI.Keep(id)
  if not ns.db or type(id) ~= "number" then return false end
  if faireOf[id] or deckOf[id] then return true, "Darkmoon Faire" end
  for _, r in ipairs(repsOf[id] or {}) do if Mine().reps[r[1]] then return true, r[2] end end
  return false
end

---------------------------------------------------------------------------
-- Guild life > Faire and reps
---------------------------------------------------------------------------
local ui = {}
local QUESTION = "Interface\\Icons\\INV_Misc_QuestionMark"
local function Icon(id)
  local f = (C_Item and C_Item.GetItemIconByID) or GetItemIcon
  if type(id) ~= "number" or not f then return QUESTION end
  local ok, t = pcall(f, id)
  return ok and t or QUESTION
end
local function FaireRows()
  local rows, level = {}, UnitLevel and UnitLevel("player") or 60
  for i, f in ipairs(FAIRE) do rows[#rows + 1] = { kind = "faire", f = f, id = f[1], can = level >= f[5], pos = i } end
  table.sort(rows, function(a, b)          -- what you can hand in first, best paid at the top
    if a.can ~= b.can then return a.can end
    if a.f[4] ~= b.f[4] then if a.can then return a.f[4] > b.f[4] end return a.f[4] < b.f[4] end
    return a.pos < b.pos
  end)
  for _, d in ipairs(DECKS) do rows[#rows + 1] = { kind = "deck", d = d, id = d[2] } end
  return rows
end
local function RepRows() local rows = {} for _, r in ipairs(REPS) do rows[#rows + 1] = { kind = "rep", r = r, id = r[3][1][1] } end return rows end
Nd._FaireRows, Nd._RepRows = FaireRows, RepRows

local function Who(it) return it.kind == "rep" and Nd.ForRep(it.r[1]) or it.kind == "deck" and Nd.ForDeck(it.d[1]) or it.kind == "faire" and Nd.ForFaire(it.id) or {} end
local function Send(it, who)
  local id, name = it.id, NameOf(it.id)
  if it.kind == "rep" then for _, x in ipairs(it.r[3]) do if Have(x[1], true) > 0 then id, name = x[1], x[2]; break end end end
  if it.kind == "deck" then for i = 1, 8 do local c = Card(it.d, i); if Have(c, true) > 0 then id, name = c, NameOf(c); break end end end
  ns.Orders.FillMail({ id = "needs", qty = 1, recipe = name, subject = it.kind == "rep" and "For " .. it.r[2] or "For the Darkmoon Faire" }, who, id)
end
Nd._Send = Send

GL.Add("needs", "Faire and reps", "Interface\\Icons\\INV_Misc_Ticket_Tarot_Furies_01", function(p)
  local h = GL.Text(p, "GameFontNormalLarge"); h:SetPoint("TOPLEFT", 4, -4); ui.head = h
  ui.pick = ns.UI.Dropdown(p, 170, function()
    local v = ns.db.settings.needsPage or "faire"
    return { { label = "The Darkmoon Faire", value = "faire", current = v == "faire" }, { label = "Reputations", value = "reps", current = v == "reps" } }
  end, function(v) ns.db.settings.needsPage = v; GL.Refresh("needs") end)
  ui.pick:SetPoint("TOPRIGHT", -6, -2)
  ui.sub = GL.Text(p, "GameFontHighlightSmall", 0.85, 0.85, 0.85); ui.sub:SetPoint("TOPLEFT", h, "BOTTOMLEFT", 0, -10); ui.sub:SetPoint("RIGHT", -6, 0)
  ui.tips = GL.Check(p, "Show it when I point at an item", function() return Nd.On("tips") end, function(v) Nd.SetOn("tips", v) end)
  ui.tips:SetPoint("TOPLEFT", ui.sub, "BOTTOMLEFT", -2, -6)
  ui.chat = GL.Check(p, "Tell me when I pick one up or sell one", function() return Nd.On("chat") end, function(v) Nd.SetOn("chat", v) end, "Once for each thing until you log out.")
  ui.chat:SetPoint("LEFT", ui.tips, "RIGHT", 210, 0)
  ui.list = GL.List(p, 46, function(r)
    r.icon = r:CreateTexture(nil, "ARTWORK"); r.icon:SetSize(30, 30); r.icon:SetPoint("LEFT", 6, 0)
    r.name = GL.Text(r, "GameFontHighlight"); r.name:SetPoint("TOPLEFT", 44, -5); r.name:SetPoint("RIGHT", -270, 0); r.name:SetWordWrap(false)
    r.info = GL.Text(r, "GameFontDisableSmall"); r.info:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", 0, -3); r.info:SetPoint("RIGHT", -270, 0); r.info:SetWordWrap(false)
    r:EnableMouse(true)
    r:SetScript("OnEnter", function(self)
      local it = self.item
      if not it then return end
      GameTooltip:SetOwner(self, "ANCHOR_CURSOR")
      if it.kind == "faire" and GameTooltip.SetItemByID then GameTooltip:SetItemByID(it.id)
      elseif it.kind == "rep" then
        GameTooltip:SetText(it.r[2], 1, 0.82, 0)
        for _, x in ipairs(it.r[3]) do local n = Have(x[1], true); GameTooltip:AddLine(x[2] .. (n > 0 and GREEN .. "  you have " .. n .. "|r" or ""), 1, 1, 1) end
      elseif it.kind == "deck" then
        GameTooltip:SetText(it.d[1] .. " Deck", 1, 0.82, 0)
        for i, n in ipairs({ "Ace", "Two", "Three", "Four", "Five", "Six", "Seven", "Eight" }) do
          GameTooltip:AddLine((Have(Card(it.d, i)) > 0 and GREEN or GREY) .. n .. " of " .. it.d[1] .. "|r", 1, 1, 1)
        end
      end
      local l = it.kind == "faire" and {} or Who(it)
      if #l > 0 then GameTooltip:AddLine(GOLD .. (it.kind == "rep" and "Working on it:|r " or "Collecting it:|r ") .. Names(l, 15), 1, 1, 1, true) end
      GameTooltip:Show()
    end)
    r:SetScript("OnLeave", function() GameTooltip:Hide() end)
    r.want = ns.UI.Dropdown(r, 130, function()
      local it, o = r.item, {}
      if it.kind ~= "faire" then return { { label = "Yes", value = 1 }, { label = "No", value = 0 } } end
      local now = Mine().items[it.id]
      o[1] = { label = "None", value = 0, current = not now }
      for _, sets in ipairs(it.f[4] > 0 and { 1, 2, 3, 5, 10, 20 } or { 1 }) do
        local n = sets * it.f[3]
        o[#o + 1] = { label = it.f[4] > 0 and ("%d  (%d ticket%s)"):format(n, sets * it.f[4], sets * it.f[4] == 1 and "" or "s") or tostring(n), value = n, current = now == n }
      end
      return o
    end, function(v)
      local it = r.item
      if it.kind == "rep" then Nd.WorkOn(it.r[1], v > 0) else Nd.Want(it.kind == "deck" and "deck " .. it.d[1] or it.id, v) end
      GL.Refresh("needs")
    end)
    r.want:SetPoint("RIGHT", -132, 0)
    r.send = ns.UI.Dropdown(r, 122, function()
      local o = {}
      for i, m in ipairs(Who(r.item)) do if i <= 15 then o[i] = { label = m.name .. (m.n and "  (" .. m.n .. ")" or "") .. (m.online and "  on now" or ""), value = m.name } end end
      return o
    end, function(who) Send(r.item, who) end)
    r.send:SetPoint("RIGHT", -6, 0)
  end, function(r, it)
    r.icon:SetTexture(Icon(it.id))
    local people = Who(it)
    if it.kind == "faire" then
      local f, have, want = it.f, Have(it.id), Mine().items[it.id]
      r.name:SetText((it.can and "" or GREY) .. f[2] .. (it.can and "" or "|r") .. (have > 0 and GREEN .. "  you have " .. have .. "|r" or ""))
      r.info:SetText(Worth(f) .. ". " .. f[6] .. " takes them.")
      r.want.label:SetText(not want and "I need some..." or have >= want and GREEN .. "Got all " .. want .. "|r" or have .. " of " .. want)
    elseif it.kind == "deck" then
      local n = 0
      for i = 1, 8 do if Have(Card(it.d, i)) > 0 then n = n + 1 end end
      r.name:SetText(it.d[1] .. " Deck" .. (n > 0 and GREEN .. "  you have " .. n .. " of 8|r" or ""))
      r.info:SetText("Ace to Eight. The finished deck gets you a level 60 trinket.")
      r.want.label:SetText(Mine().items["deck " .. it.d[1]] and GREEN .. "Collecting it|r" or "I want it...")
    else
      local l, have = {}, 0
      for _, x in ipairs(it.r[3]) do l[#l + 1] = x[2]; have = have + Have(x[1], true) end
      r.name:SetText(it.r[2]:gsub("^%l", string.upper) .. (have > 0 and GREEN .. "  you have " .. have .. "|r" or ""))
      r.info:SetText(table.concat(l, ", "))
      r.want.label:SetText(Mine().reps[it.r[1]] and GREEN .. "Working on it|r" or "Working on it?")
    end
    r.send:SetShown(#people > 0)
    r.send.label:SetText(#people .. (it.kind == "faire" and (#people == 1 and " needs it" or " need it") or #people == 1 and " wants it" or " want it"))
  end)
  ui.list.panel:SetPoint("TOPLEFT", ui.tips, "BOTTOMLEFT", 2, -6); ui.list.panel:SetPoint("BOTTOMRIGHT", 0, 0)
end, function()
  local reps = ns.db.settings.needsPage == "reps"
  ui.pick.label:SetText(reps and "Reputations" or "The Darkmoon Faire")
  ui.head:SetText(reps and "Reputations" or "The Darkmoon Faire")
  local when = Nd.When()
  ui.sub:SetText(reps and "Say which ones you're working on, and guildies who pick up something for it will see your name. On the right is who wants it: pick someone at a mailbox and the letter is filled in."
    or (when and "It " .. when .. ". " or "") .. "Say what you need and it counts down as you collect. On the right is who else needs it: pick someone at a mailbox and the letter is filled in.")
  ui.tips.Sync(); ui.chat.Sync()
  ui.list:SetData(reps and RepRows() or FaireRows())
end, 3)

---------------------------------------------------------------------------
-- For the website, and for the debugger
---------------------------------------------------------------------------
-- { faire = { { item, name, who = { { name, need } } } }, decks = { { name, who } }, reps = { { name, items, who } } }
function Nd.ForExport(J)
  local out = { faire = J.Array(), decks = J.Array(), reps = J.Array() }
  local function List(l) local a = J.Array(); for _, p in ipairs(l) do a[#a + 1] = { name = p.name, need = p.n } end return a end
  for _, f in ipairs(FAIRE) do local l = Nd.ForFaire(f[1], true); if #l > 0 then out.faire[#out.faire + 1] = { item = f[1], name = f[2], who = List(l) } end end
  for _, d in ipairs(DECKS) do local l = Nd.ForDeck(d[1], true); if #l > 0 then out.decks[#out.decks + 1] = { name = d[1], who = List(l) } end end
  for _, r in ipairs(REPS) do
    local l = Nd.ForRep(r[1], true)
    if #l > 0 then
      local items = J.Array()
      for _, x in ipairs(r[3]) do items[#items + 1] = { item = type(x[1]) == "number" and x[1] or nil, name = x[2] } end
      out.reps[#out.reps + 1] = { name = r[2], items = items, who = List(l) }
    end
  end
  return out
end
function Nd.Status()
  local want, reps = 0, 0
  for _ in pairs(Mine().items) do want = want + 1 end
  for _ in pairs(Mine().reps) do reps = reps + 1 end
  return #watched .. " things watched, " .. #Bd.List("need") .. " lists from the guild, you want " .. want .. " things and work on " .. reps .. " reps; tooltips " .. (Nd.On("tips") and "on" or "off")
    .. ", chat " .. (Nd.On("chat") and "on" or "off") .. "; the Faire " .. tostring(Nd.When()) .. (Nd.last and "; last said: " .. Nd.last or "")
end
