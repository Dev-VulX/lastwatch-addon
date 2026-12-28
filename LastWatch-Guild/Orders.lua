-- Last Watch: crafting orders, like the work orders from Dragonflight, but just for Last Watch.
--
--   * Anyone picks something a guildie can make (Find a crafter, click it), sees what it takes,
--     and places an order: how many, who should make it (anyone, or one crafter), who brings the
--     materials, an optional tip and a note.
--   * The order goes out to every guildie with the add-on. Crafters who can make it get a line in
--     chat and a sound; the Orders tab shows it.
--   * A crafter clicks Take it, makes it, clicks Made it, and mails or trades it over.
--     The person who ordered clicks Got it, and the order is done.
--   * Requests ("wanted"): anyone can post a need in their own words, like "pre-raid chest for our
--     new rogue", optionally naming a profession. Crafters with that profession see it and click
--     I can make it, pick one of their recipes (or say they'll handle it another way), and from there
--     it works like any other order.
--   * Nothing here reads chat. Orders travel on the add-on channel like everything else.
--
-- Messages:
--   O  one order (the whole record), sent to the guild whenever it changes
--   C  "here are the orders I know about" (id and revision), sent once after logging in
--   K  "please send me these orders" (whisper)

local _, ns = ...
local IsInGuild = ns.InGuild              -- Last Watch only (Core.lua)
local GetNumGuildMembers = ns.GuildCount   -- Last Watch only (Core.lua)
local O = {}
ns.Orders = O

local S, C = ns.Serialize, ns.Comm

O.MAX_QTY = 20
O.MAX_OPEN_PER_PERSON = 10
O.MAX_TIP = 10000 * 10000         -- 10,000 gold, in copper
O.OPEN_DAYS = 14                  -- an order nobody finishes ends after this long
O.KEEP_DAYS = 7                   -- finished orders stay on the list this long, then go away
local DAY = 86400

-- open -> taken -> made -> done.  Also: cancelled, and expired (worked out from the dates).
O.STATES = { open = true, taken = true, made = true, done = true, cancelled = true }

local function DB()
  ns.db.orders = ns.db.orders or {}
  return ns.db.orders
end

function O.All() return DB() end
function O.Get(id) return DB()[id] end

---------------------------------------------------------------------------
-- Who's who
---------------------------------------------------------------------------
-- All my characters (so an order to my alt still shows up when I'm on my main).
local function Mine()
  local set = { [ns.Me()] = true }
  if ns.Profile and ns.Profile.MyCharacters then
    for _, n in ipairs(ns.Profile.MyCharacters()) do set[n] = true end
  end
  return set
end
O.Mine = Mine

function O.IsMe(name) return name ~= nil and Mine()[name] == true end

local function IsOfficerName(name)
  if O.IsMe(name) then return ns.IsOfficer() end
  return ns.IsOfficerName(name)
end

-- Which of my characters can make this recipe? (Returns the first one found, or nil.)
function O.MyCrafterFor(recipe, prof)
  if not recipe then return nil end
  for name in pairs(Mine()) do
    local r = ns.db.members[name]
    local p = r and r.profs and r.profs[prof]
    if p and p.recipes and p.recipes[recipe] then return name end
  end
end

-- Everyone in the guild who knows a recipe, best skill first.
function O.CraftersFor(recipe, prof)
  local list = {}
  for name, r in pairs(ns.db.members) do
    if ns.Sync.InGuild(name) or O.IsMe(name) then
      local p = r.profs and r.profs[prof]
      if p and p.recipes and p.recipes[recipe] then
        list[#list + 1] = { name = name, skill = p.skill, main = ns.MainOf(name) }
      end
    end
  end
  table.sort(list, function(a, b) if (a.skill or 0) ~= (b.skill or 0) then return (a.skill or 0) > (b.skill or 0) end return a.name < b.name end)
  return list
end

-- What one recipe takes, from whichever crafter's add-on shared it: { y = makes, r = { {id, n, nm} } } or nil.
function O.MaterialsFor(recipe, prof)
  local best
  for _, r in pairs(ns.db.members) do
    local p = r.profs and r.profs[prof]
    local m = p and p.mats and p.mats[recipe]
    if m and m.r and #m.r > 0 then
      if not best or (p.scanned or 0) > best.scanned then best = { m = m, scanned = p.scanned or 0 } end
    end
  end
  return best and best.m
end

-- The item a recipe makes (item id), if any crafter's add-on saved it.
function O.ItemFor(recipe, prof)
  for _, r in pairs(ns.db.members) do
    local p = r.profs and r.profs[prof]
    local id = p and p.recipes and p.recipes[recipe]
    if type(id) == "number" and id > 0 then return id end
  end
end

-- How many of an item you have in your bags and bank.
function O.Have(itemId)
  if not itemId then return 0 end
  local fn = (C_Item and C_Item.GetItemCount) or GetItemCount
  if not fn then return 0 end
  local ok, n = pcall(fn, itemId, true)
  return ok and tonumber(n) or 0
end

-- The materials for `qty` orders, with how many you have of each.
-- Returns a list of { id, nm, need, have }, or nil if no add-on has shared the recipe's materials yet.
function O.Needs(recipe, prof, qty)
  local m = O.MaterialsFor(recipe, prof)
  if not m then return nil end
  local crafts = math.ceil((qty or 1) / math.max(1, m.y or 1))
  local list = {}
  for _, x in ipairs(m.r) do
    local nm = x.nm or (x.id and ns.ItemInfo(x.id)) or ("Item " .. tostring(x.id))
    list[#list + 1] = { id = x.id, nm = nm, need = x.n * crafts, have = O.Have(x.id) }
  end
  return list, crafts
end

---------------------------------------------------------------------------
-- An order's state, with time taken into account
---------------------------------------------------------------------------
function O.State(o)
  local now = time()
  if (o.state == "open" or o.state == "taken") and now - (o.made or 0) > O.OPEN_DAYS * DAY then return "expired" end
  return o.state
end

function O.Finished(o)
  local s = O.State(o)
  return s == "done" or s == "cancelled" or s == "expired"
end

-- When a finished order should disappear from everyone's list.
local function Gone(o)
  local now = time()
  local s = O.State(o)
  if s == "expired" then return now - (o.made or 0) > (O.OPEN_DAYS + O.KEEP_DAYS) * DAY end
  if s == "done" or s == "cancelled" then return now - (o.t or 0) > O.KEEP_DAYS * DAY end
  if s == "made" then return now - (o.t or 0) > O.OPEN_DAYS * DAY end   -- made, but never marked received
  return false
end

function O.Prune()
  local db, n = DB(), 0
  for id, o in pairs(db) do if Gone(o) then db[id] = nil; n = n + 1 end end
  if n > 0 then ns.Log("orders", "cleared " .. n .. " old orders") end
end

---------------------------------------------------------------------------
-- Checking an order that came from someone else
---------------------------------------------------------------------------
local function Str(v, max) if type(v) == "string" and v ~= "" then return ns.Clean(v:sub(1, max)) end end
local function Num(v, lo, hi) if type(v) == "number" and v >= lo and v <= hi then return math.floor(v) end end

local function Clean(r)
  if type(r) ~= "table" then return nil end
  local o = {
    id = Str(r.id, 60), by = Str(r.by, 40), recipe = Str(r.recipe, 80), prof = Str(r.prof, 30), want = Str(r.want, 120),
    qty = Num(r.qty, 1, O.MAX_QTY), to = Str(r.to, 40), mats = (r.mats == "crafter") and "crafter" or "me",
    tip = Num(r.tip, 0, O.MAX_TIP) or 0, note = Str(r.note, 100), item = Num(r.item, 1, 99999999),
    state = Str(r.state, 12), crafter = Str(r.crafter, 40), was = Str(r.was, 40),
    made = Num(r.made, 0, 4102444800), t = Num(r.t, 0, 4102444800), rev = Num(r.rev, 1, 1e9), last = Str(r.last, 40),
  }
  if not (o.id and o.by and o.qty and o.state and o.made and o.t and o.rev and o.last) then return nil end
  -- an order names a recipe and its profession; a request is a need in words (profession optional)
  if not ((o.recipe and o.prof) or o.want) then return nil end
  if (o.prof and not ns.Profile.PROFESSIONS[o.prof]) or not O.STATES[o.state] then return nil end
  if (o.state == "taken" or o.state == "made") and not o.crafter then return nil end
  -- The id always starts with the person who placed it, so nobody can place orders in someone else's name.
  if o.id:sub(1, #o.by + 1) ~= o.by .. "#" then return nil end
  -- Only the person who ordered it, the crafter (or the one who just let it go) or an officer can change it.
  local who = o.last
  if not (who == o.by or who == o.crafter or who == o.was or IsOfficerName(who)) then return nil end
  return o
end

-- 1.30.0: may `who` make this change to this order? The one who asked can change their own, and officers can help out. A crafter can
-- take it, let it go or say it's made, and nothing else on it moves: not the tip, not the note, not who it's for.
local FIXED = { "qty", "to", "mats", "tip", "note", "want" }
local function May(o, old, who)
  if IsOfficerName(who) then return true end
  if not old then return ns.SamePlayer(who, o.by) end                -- a new one comes from whoever asked for it
  if ns.SamePlayer(who, old.by) then return true end
  for _, f in ipairs(FIXED) do if o[f] ~= old[f] then return false end end
  if not old.want and (o.recipe ~= old.recipe or o.prof ~= old.prof or o.item ~= old.item) then return false end
  if o.state == "taken" or o.state == "made" then
    return ns.SamePlayer(o.crafter, who) and (old.state == "open" or ns.SamePlayer(old.crafter, who))
  end
  return o.state == "open" and ns.SamePlayer(old.crafter or o.was, who)
end
O._May = May

-- Is `a` newer than `b`? Everyone's add-on picks the same winner: higher revision, then later time, then name.
local function Newer(a, b)
  if not b then return true end
  if a.rev ~= b.rev then return a.rev > b.rev end
  if (a.t or 0) ~= (b.t or 0) then return (a.t or 0) > (b.t or 0) end
  return tostring(a.last) < tostring(b.last)
end

---------------------------------------------------------------------------
-- Telling you about things
---------------------------------------------------------------------------
local GOLD, GREY = "|cffd4af37", "|cff9d9d9d"

local function Ding()
  if PlaySound then pcall(PlaySound, (SOUNDKIT and SOUNDKIT.AUCTION_WINDOW_OPEN) or 5274, "Master") end
end

local function ItemLabel(o)
  if not o.recipe then return GOLD .. "\"" .. (o.want or "?") .. "\"|r" end
  return GOLD .. o.recipe .. "|r" .. (o.qty > 1 and (" x" .. o.qty) or "")
end
O.ItemLabel = ItemLabel

function O.Money(copper)
  copper = copper or 0
  if copper <= 0 then return nil end
  local g, s = math.floor(copper / 10000), math.floor((copper % 10000) / 100)
  local out = {}
  if g > 0 then out[#out + 1] = g .. "g" end
  if s > 0 then out[#out + 1] = s .. "s" end
  if copper % 100 > 0 then out[#out + 1] = (copper % 100) .. "c" end
  return table.concat(out, " ")
end

local loggedInAt = GetTime and GetTime() or 0
local quietUntil = 0   -- right after logging in, catch-up orders don't each make a sound

-- Something changed on an order; tell this player if it matters to them.
local function Tell(o, old)
  if GetTime() < quietUntil then return end
  local s = O.State(o)
  local tip = O.Money(o.tip)
  if not old and not o.recipe then
    if s ~= "open" or O.IsMe(o.by) then return end
    if O.HasProf(o.prof) then
      ns.Print("|cff40ff40crafting request:|r " .. o.by .. " is looking for " .. ItemLabel(o) ..
        (o.prof and (" (" .. o.prof .. ")") or "") .. (tip and (", tip " .. tip) or "") .. ". Open the Orders tab if you can make it.")
      Ding()
      ns.Log("orders", "told you about request " .. o.id)
    end
    return
  end
  if not old then
    if s ~= "open" or O.IsMe(o.by) then return end
    local maker = O.MyCrafterFor(o.recipe, o.prof)
    if o.to and not O.IsMe(o.to) then return end
    if not maker and not (o.to and O.IsMe(o.to)) then return end
    ns.Print((o.to and "|cff40ff40order for you:|r " or "new crafting order: ") .. o.by .. " wants " .. ItemLabel(o) ..
      (tip and (", tip " .. tip) or "") .. ". Open the Orders tab to take it.")
    Ding()
    ns.Log("orders", "told you about order " .. o.id)
    return
  end
  if O.IsMe(o.by) and o.last ~= o.by then
    if s == "taken" and old.state ~= "taken" and o.want then
      ns.Print(o.crafter .. " can help with your request " .. GOLD .. "\"" .. o.want .. "\"|r" ..
        (o.recipe and (": they'll make " .. GOLD .. o.recipe .. "|r") or "") .. ". Whisper them to sort out the details.")
      Ding(); ns.Log("orders", "told you " .. o.crafter .. " answered request " .. o.id)
    elseif s == "taken" and old.state ~= "taken" then
      ns.Print(o.crafter .. " took your order for " .. ItemLabel(o) .. ".")
      Ding(); ns.Log("orders", "told you " .. o.crafter .. " took " .. o.id)
    elseif s == "made" and old.state ~= "made" then
      ns.Print("your " .. ItemLabel(o) .. " is made! " .. o.crafter .. " will mail or trade it to you. Click Got it on the Orders tab once you have it.")
      Ding(); ns.Log("orders", "told you " .. o.id .. " is made")
    elseif s == "open" and old.state == "taken" then
      ns.Print((o.was or "the crafter") .. " let go of your order for " .. ItemLabel(o) .. ". It's open again for anyone.")
      ns.Log("orders", "told you " .. o.id .. " is open again")
    elseif s == "cancelled" then
      ns.Print("an officer cancelled your order for " .. ItemLabel(o) .. ".")
    end
  end
  if o.crafter and O.IsMe(o.crafter) and o.last ~= o.crafter then
    if s == "cancelled" and old.state ~= "cancelled" then
      ns.Print(o.by .. " cancelled their order for " .. ItemLabel(o) .. ". No need to make it.")
      Ding(); ns.Log("orders", "told you " .. o.id .. " was cancelled")
    elseif s == "done" and old.state ~= "done" then
      ns.Print(o.by .. " got the " .. ItemLabel(o) .. ". Thanks for making it!")
    end
  end
  -- Two crafters clicked Take it at the same moment; this one lost.
  if old.pendingMine and s == "taken" and not O.IsMe(o.crafter) then
    ns.Print(o.crafter .. " took that order for " .. ItemLabel(o) .. " first.")
  end
end

---------------------------------------------------------------------------
-- Storing and sending
---------------------------------------------------------------------------
local heard = {}   -- id -> { rev, when } last heard on the guild channel (so we don't repeat what someone just sent)

-- 1.17.0: every order a crafter finishes is counted for good (the order itself goes away after a week),
-- so the website can show how many orders each crafter has made. Keyed by order id, so nothing counts twice.
function O.Tally(o)
  if not (o and o.id and o.crafter) then return end
  if o.state ~= "made" and o.state ~= "done" then return end
  ns.db.orderTally = ns.db.orderTally or {}
  if not ns.db.orderTally[o.id] then ns.db.orderTally[o.id] = o.crafter end
end

-- { [crafter] = finished orders }
function O.Counts()
  local out = {}
  for _, o in pairs(DB()) do O.Tally(o) end
  for _, who in pairs(ns.db.orderTally or {}) do out[who] = (out[who] or 0) + 1 end
  return out
end

local function Store(o, fromWire)
  local db = DB()
  local old = db[o.id]
  if old and not Newer(o, old) then return false end
  if Gone(o) then return false end
  db[o.id] = o
  O.Tally(o)
  if fromWire then Tell(o, old) end
  if ns.RefreshWindow then ns.RefreshWindow() end
  if ns.OrdersUI and ns.OrdersUI.Changed then ns.OrdersUI.Changed() end
  return true
end

local function Send(o, channel, target)
  local wire = {}
  for k, v in pairs(o) do if k ~= "pendingMine" then wire[k] = v end end
  C.Send("O", S.Encode(wire), channel or "GUILD", target)
  if (channel or "GUILD") == "GUILD" then heard[o.id] = { rev = o.rev, when = GetTime() } end
end

-- Apply a change I made, then send it.
local function Change(o, fields, what)
  local copy = {}
  for k, v in pairs(o) do copy[k] = v end
  for k, v in pairs(fields) do if v == false then copy[k] = nil else copy[k] = v end end
  copy.rev = (o.rev or 0) + 1
  copy.t = (o.t or 0) < time() + 2 * DAY and math.max(time(), o.t or 0) or time()
  copy.last = fields.last or ns.Me()
  DB()[copy.id] = copy
  O.Tally(copy)
  Send(copy)
  ns.Log("orders", what .. " " .. copy.id)
  if ns.RefreshWindow then ns.RefreshWindow() end
  if ns.OrdersUI and ns.OrdersUI.Changed then ns.OrdersUI.Changed() end
  return copy
end

---------------------------------------------------------------------------
-- What you can do
---------------------------------------------------------------------------
function O.OpenCount(name)
  local n = 0
  for _, o in pairs(DB()) do if o.by == name and not O.Finished(o) and O.State(o) ~= "made" then n = n + 1 end end
  return n
end

-- spec: { recipe, prof, qty, to, mats = "me"/"crafter", tip (copper), note }
function O.Place(spec)
  if not IsInGuild() then return nil, "You need to be in Last Watch to place orders." end
  local me = ns.Me()
  if O.OpenCount(me) >= O.MAX_OPEN_PER_PERSON then
    return nil, "You already have " .. O.MAX_OPEN_PER_PERSON .. " open orders. Finish or cancel one first."
  end
  local now = time()
  local o = {
    id = me .. "#" .. now .. "-" .. math.random(100, 999),
    by = me, recipe = ns.Clean(spec.recipe), prof = spec.prof,
    qty = math.max(1, math.min(O.MAX_QTY, math.floor(spec.qty or 1))),
    to = spec.to, mats = spec.mats == "crafter" and "crafter" or "me",
    tip = math.max(0, math.min(O.MAX_TIP, math.floor(spec.tip or 0))),
    note = spec.note and spec.note ~= "" and ns.Clean(spec.note):sub(1, 100) or nil,
    item = O.ItemFor(spec.recipe, spec.prof),
    state = "open", made = now, t = now, rev = 1, last = me,
  }
  DB()[o.id] = o
  Send(o)
  ns.Log("orders", "placed " .. o.id .. ": " .. o.recipe .. " x" .. o.qty .. (o.to and (" for " .. o.to) or " for anyone"))
  if ns.RefreshWindow then ns.RefreshWindow() end
  if ns.OrdersUI and ns.OrdersUI.Changed then ns.OrdersUI.Changed() end
  return o
end

-- Does any of my characters have this profession? (nil prof: any profession at all)
function O.HasProf(prof)
  for name in pairs(Mine()) do
    local r = ns.db.members[name]
    if r and r.profs then
      if prof then
        if r.profs[prof] then return true end
      elseif next(r.profs) then
        return true
      end
    end
  end
  return false
end

-- Every recipe my characters know (in one profession, or all), for answering a request.
function O.MyRecipes(prof)
  local list, seen = {}, {}
  for name in pairs(Mine()) do
    local r = ns.db.members[name]
    for pname, p in pairs(r and r.profs or {}) do
      if (not prof or pname == prof) and p.recipes then
        for recipe, item in pairs(p.recipes) do
          local key = pname .. ":" .. recipe
          if not seen[key] then
            seen[key] = true
            list[#list + 1] = { recipe = recipe, prof = pname, maker = name, item = type(item) == "number" and item or nil }
          end
        end
      end
    end
  end
  table.sort(list, function(a, b) if a.prof ~= b.prof then return a.prof < b.prof end return a.recipe < b.recipe end)
  return list
end

-- Post a request: a need in your own words. spec: { want, prof (optional), mats, tip (copper), note }
function O.Request(spec)
  if not IsInGuild() then return nil, "You need to be in Last Watch to post requests." end
  local want = spec.want and ns.Clean(spec.want):gsub("^%s+", ""):gsub("%s+$", "") or ""
  if #want < 3 then return nil, "Say what you're looking for." end
  local me = ns.Me()
  if O.OpenCount(me) >= O.MAX_OPEN_PER_PERSON then
    return nil, "You already have " .. O.MAX_OPEN_PER_PERSON .. " open orders and requests. Finish or cancel one first."
  end
  local now = time()
  local o = {
    id = me .. "#" .. now .. "-" .. math.random(100, 999),
    by = me, want = want:sub(1, 120), prof = (spec.prof and ns.Profile.PROFESSIONS[spec.prof]) and spec.prof or nil,
    qty = 1, mats = spec.mats == "crafter" and "crafter" or "me",
    tip = math.max(0, math.min(O.MAX_TIP, math.floor(spec.tip or 0))),
    note = spec.note and spec.note ~= "" and ns.Clean(spec.note):sub(1, 100) or nil,
    state = "open", made = now, t = now, rev = 1, last = me,
  }
  DB()[o.id] = o
  Send(o)
  ns.Log("orders", "posted request " .. o.id .. ": " .. o.want .. (o.prof and (" (" .. o.prof .. ")") or ""))
  if ns.RefreshWindow then ns.RefreshWindow() end
  if ns.OrdersUI and ns.OrdersUI.Changed then ns.OrdersUI.Changed() end
  return o
end

-- Answer a request: "I can make it", with the recipe I'll use (or none: I'll handle it another way).
function O.Offer(o, pick)
  if O.State(o) ~= "open" or O.IsMe(o.by) or o.recipe then return end
  local maker = (pick and pick.maker) or ns.Me()
  local fields = { state = "taken", crafter = maker, was = false, last = maker }
  if pick and pick.recipe then
    fields.recipe = pick.recipe
    fields.prof = pick.prof
    fields.item = pick.item or O.ItemFor(pick.recipe, pick.prof) or false
  end
  local n = Change(o, fields, "offered on")
  n.pendingMine = true
end

function O.CanTake(o)
  if O.State(o) ~= "open" or O.IsMe(o.by) then return false end
  if not o.recipe then return o.want ~= nil and O.HasProf(o.prof) end
  if o.to then return O.IsMe(o.to) end   -- asked for you by name
  return O.MyCrafterFor(o.recipe, o.prof) ~= nil
end

function O.Take(o)
  if not O.CanTake(o) then return end
  -- Take it on the character that knows the recipe; it's the same player either way.
  local maker = (o.to and O.IsMe(o.to) and o.to) or O.MyCrafterFor(o.recipe, o.prof) or ns.Me()
  -- The change is signed with the crafter character, so everyone's add-on accepts it.
  local n = Change(o, { state = "taken", crafter = maker, was = false, last = maker }, "took")
  n.pendingMine = true
end

function O.LetGo(o)
  if O.State(o) ~= "taken" or not O.IsMe(o.crafter) then return end
  local fields = { state = "open", was = o.crafter, crafter = false, last = o.crafter }
  if o.want then fields.recipe = false; fields.item = false end   -- an answered request goes back to being a request
  Change(o, fields, "let go of")
end

function O.Made(o)
  local s = O.State(o)
  if not (s == "taken" or s == "expired") or not O.IsMe(o.crafter) then return end
  Change(o, { state = "made", last = o.crafter }, "made")
end

function O.GotIt(o)
  if not O.IsMe(o.by) then return end
  Change(o, { state = "done", last = o.by }, "done")
end

function O.Cancel(o)
  if O.Finished(o) and O.State(o) ~= "expired" then return end
  if not (O.IsMe(o.by) or ns.IsOfficer()) then return end
  Change(o, { state = "cancelled", last = O.IsMe(o.by) and o.by or ns.Me() }, "cancelled")
end

-- Clear finished orders off my own list right away.
function O.ClearFinished()
  local db, n = DB(), 0
  for id, o in pairs(db) do
    if O.Finished(o) and (O.IsMe(o.by) or O.IsMe(o.crafter)) then db[id] = nil; n = n + 1 end
  end
  ns.Log("orders", "cleared " .. n .. " finished orders by hand")
  if ns.OrdersUI and ns.OrdersUI.Changed then ns.OrdersUI.Changed() end
end

-- Orders waiting on me: ones I can take, and ones I've taken but not made.
function O.WaitingOnMe()
  local n = 0
  for _, o in pairs(DB()) do
    local s = O.State(o)
    if O.CanTake(o) or (s == "taken" and O.IsMe(o.crafter)) or (s == "made" and O.IsMe(o.by)) then n = n + 1 end
  end
  return n
end

---------------------------------------------------------------------------
-- Mailbox helpers: fill in the send-mail page for you
---------------------------------------------------------------------------
local mailboxOpen = false
ns.On("MAIL_SHOW", function() mailboxOpen = true; if ns.OrdersUI and ns.OrdersUI.Changed then ns.OrdersUI.Changed() end end)
ns.On("MAIL_CLOSED", function() mailboxOpen = false; if ns.OrdersUI and ns.OrdersUI.Changed then ns.OrdersUI.Changed() end end)
function O.MailboxOpen() return mailboxOpen end

-- Finds a stack of the item in your bags and puts it on the mail.
local function AttachItem(itemId)
  if not itemId or not ClickSendMailItemButton then return false end
  local Num = (C_Container and C_Container.GetContainerNumSlots) or GetContainerNumSlots
  local Id = (C_Container and C_Container.GetContainerItemID) or GetContainerItemID
  local Pick = (C_Container and C_Container.PickupContainerItem) or PickupContainerItem
  if not (Num and Id and Pick) then return false end
  for bag = 0, 4 do
    for slot = 1, (Num(bag) or 0) do
      if Id(bag, slot) == itemId then
        Pick(bag, slot)
        ClickSendMailItemButton()
        if CursorHasItem and CursorHasItem() then ClearCursor() return false end
        return true
      end
    end
  end
  return false
end

-- who: the name to send to. withItem: an item id to attach from your bags, if you have it.
function O.FillMail(o, who, withItem)
  if not mailboxOpen then ns.Print("open a mailbox first, then click this again."); return end
  local ok, err = pcall(function()
    if MailFrameTab_OnClick then MailFrameTab_OnClick(nil, 2)
    elseif MailFrameTab2 then MailFrameTab2:Click() end
    SendMailNameEditBox:SetText(who)
    SendMailSubjectEditBox:SetText(o.subject or ("Last Watch order: " .. (o.recipe or o.want or "") .. (o.qty > 1 and (" x" .. o.qty) or "")))
  end)
  if not ok then ns.LogError("orders mail", err); ns.Print("couldn't fill in the mail. Type it in by hand: " .. who); return end
  local attached = false
  if withItem then
    local ok2, res = pcall(AttachItem, withItem)
    attached = ok2 and res
  end
  ns.Log("orders", "filled mail to " .. who .. " for " .. o.id .. (attached and " (item attached)" or ""))
  if withItem and not attached then
    ns.Print("mail is filled in for " .. who .. ". Put the " .. (o.recipe or "item") .. " in and click Send.")
  elseif withItem then
    ns.Print("mail is filled in for " .. who .. " with one stack attached. Add more if they ordered more, then click Send.")
  else
    ns.Print("mail is filled in for " .. who .. ". Put the materials in and click Send.")
  end
end

function O.Whisper(name)
  if not name then return end
  local ok = pcall(function()
    if ChatFrame_SendTell then ChatFrame_SendTell(name)
    elseif ChatFrameUtil and ChatFrameUtil.SendTell then ChatFrameUtil.SendTell(name) end
  end)
  ns.Log("orders", "whisper box for " .. name .. (ok and "" or " (failed)"))
end

---------------------------------------------------------------------------
-- Receiving
---------------------------------------------------------------------------
C.On("O", function(sender, payload, channel)
  if not ns.Sync.InGuild(sender) then return end
  local o = Clean(S.Decode(payload))
  if not o then ns.Log("orders", "ignored a bad order from " .. sender); return end
  -- 1.18.3: the name inside the message has to be the player who sent it. Copies passed along at
  -- login catch-up are taken only from officers. Stops a tampered add-on changing someone's order.
  local who = ns.Short(sender)
  if not ns.SamePlayer(who, o.last) and not IsOfficerName(who) and who ~= o.by then
    ns.Log("orders", "ignored order " .. o.id .. ": changed by " .. tostring(o.last) .. " but sent by " .. tostring(who)); return
  end
  local old = DB()[o.id]
  if o.t > time() + 2 * DAY or o.made > time() + 2 * DAY or o.rev - (old and old.rev or 0) > 1000 or not May(o, old, who) then
    ns.Log("orders", "ignored order " .. o.id .. " from " .. who .. ": not theirs to change that way"); return
  end
  if old then o.by, o.made = old.by, old.made end
  if channel == "GUILD" then heard[o.id] = { rev = o.rev, when = GetTime() } end
  -- Placing orders in bulk isn't allowed: at most 10 open orders per person.
  if o.state == "open" and not old and O.OpenCount(o.by) >= O.MAX_OPEN_PER_PERSON then
    ns.Log("orders", "ignored order " .. o.id .. ": " .. o.by .. " has too many open"); return
  end
  if Store(o, true) then ns.Log("orders", "got order " .. o.id .. " rev " .. o.rev .. " (" .. O.State(o) .. ") from " .. sender) end
end)

-- Someone logged in and listed what they know. Fill in what they're missing, a few seconds apart, and
-- only if nobody else already has.
C.On("C", function(sender, payload)
  if not ns.Sync.InGuild(sender) or C.TooOften(sender, "C", 3, 300) then return end
  local theirs = {}
  for id, rev in tostring(payload):gmatch("([^,]+)=(%d+)") do theirs[id] = tonumber(rev) end
  local mine = DB()
  local want = {}
  for id, rev in pairs(theirs) do
    if not mine[id] or mine[id].rev < rev then want[#want + 1] = id end
  end
  for id, o in pairs(mine) do
    if not Gone(o) and (not theirs[id] or theirs[id] < o.rev) then
      local rev, asked = o.rev, GetTime()
      ns.After(2 + math.random() * 10, function()
        local now = mine[id]
        if not now or now.rev ~= rev then return end
        local h = heard[id]
        if h and h.rev >= rev and h.when >= asked then return end   -- someone else already sent it since they asked
        Send(now)
      end)
    end
  end
  if #want > 0 then
    local ask = {}
    for i = 1, math.min(#want, 40) do ask[i] = want[i] end
    C.Send("K", table.concat(ask, ","), "WHISPER", sender)
  end
end)

C.On("K", function(sender, payload)
  if not ns.Sync.InGuild(sender) then return end
  local n = 0
  for id in tostring(payload):gmatch("[^,]+") do
    local o = DB()[id]
    if o and n < 40 then Send(o, "WHISPER", sender); n = n + 1 end
  end
end)

local SendDigest
ns.CatchUp.Register("orders", {
  list = function() local out = {}; for id, o in pairs(DB()) do if not Gone(o) then out[id] = o.rev end end return out end,
  want = function(ids, who) for i = 1, #ids, 40 do C.Send("K", table.concat(ids, ",", i, math.min(#ids, i + 39)), "WHISPER", who) end end,
  push = function(ids, who) for i = 1, math.min(#ids, 60) do local o = DB()[ids[i]]; if o then Send(o, "WHISPER", who) end end end,
  old = function() SendDigest() end,
})

function SendDigest()
  if not IsInGuild() then return end
  O.Prune()
  local parts = {}
  for id, o in pairs(DB()) do parts[#parts + 1] = id .. "=" .. o.rev end
  C.Send("C", table.concat(parts, ","), "GUILD")
  ns.Log("orders", "catch-up: told the guild about " .. #parts .. " orders I know")
end

ns.OnReady(function()
  DB()
  O.Prune()
  quietUntil = GetTime() + 90
  -- 1.30.0: catching up is one short sum now (CatchUp.lua); the whole list only goes out when nobody understands that.
  -- A little after catching up, one line if anything is waiting on you.
  ns.After(100, function()
    local n = O.WaitingOnMe()
    if n > 0 then
      ns.Print(n .. (n == 1 and " crafting order needs" or " crafting orders need") .. " you. Open the Orders tab in the Last Watch window.")
      ns.Log("orders", "told you " .. n .. " orders are waiting")
    end
  end)
  C_Timer.NewTicker(1800, ns.Guard("orders prune", O.Prune))
end)

ns.Command("orders", "open your crafting orders", function()
  if not (LastWatchFrame and LastWatchFrame:IsShown()) then ns.ToggleWindow() end
  if ns.UI.ShowTab then ns.UI.ShowTab(6) end
end)

-- For the offline tests.
O._Clean, O._Newer, O._Gone = Clean, Newer, Gone
