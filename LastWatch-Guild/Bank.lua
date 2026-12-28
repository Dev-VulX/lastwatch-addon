-- Last Watch: the guild bank, in game, for everyone.
--
--   * An officer opens the guild bank, and their add-on counts it (GuildTabs.lua) and shares it with the
--     whole guild on the add-on channel. Everyone's Guild bank tab shows the same shelves.
--   * Anyone can ask for something on the shelves: pick how many, add a note, send.
--     Every officer online gets a line in chat and a sound; the request waits in the Guild bank tab.
--   * An officer clicks Sent it (or Can't), and the person who asked is told.
--   * Nothing here reads chat. Everything travels on the add-on channel.
--
-- Messages:
--   G  the guild bank shelves (from an officer), sent to the guild
--   Y  "how fresh are your shelves?" sent once after logging in; an officer with newer ones whispers G back
--   U  one bank request (the whole record), sent to the guild whenever it changes
--   Z  "here are the bank requests I know about" (id=rev), sent once after logging in

local _, ns = ...
local IsInGuild = ns.InGuild              -- Last Watch only (Core.lua)
local GetNumGuildMembers = ns.GuildCount   -- Last Watch only (Core.lua)
local B = {}
ns.Bank = B

local S, C = ns.Serialize, ns.Comm
local DAY = 86400
B.MAX_QTY = 1000
B.MAX_OPEN = 10            -- open requests per person
B.OPEN_DAYS = 14           -- an unanswered request ends after this long
B.KEEP_DAYS = 7            -- answered requests stay on the list this long
B.STATES = { open = true, sent = true, declined = true, cancelled = true, done = true }

local GOLD, GREY, GREEN = "|cffd4af37", "|cff9d9d9d", "|cff40ff40"

local function DB()
  ns.db.gbank = ns.db.gbank or {}
  local d = ns.db.gbank
  d.reqs = d.reqs or {}
  return d
end
B.DB = DB

---------------------------------------------------------------------------
-- Who's who
---------------------------------------------------------------------------
local function Mine()
  local set = { [ns.Me()] = true }
  if ns.Profile and ns.Profile.MyCharacters then for _, n in ipairs(ns.Profile.MyCharacters()) do set[n] = true end end
  return set
end
function B.IsMe(name) return name ~= nil and Mine()[name] == true end

local function IsOfficerName(name)
  if B.IsMe(name) then return ns.IsOfficer() end
  return ns.IsOfficerName(name)
end
B.IsOfficerName = IsOfficerName

local function Ding()
  if PlaySound then pcall(PlaySound, (SOUNDKIT and SOUNDKIT.AUCTION_WINDOW_OPEN) or 5274, "Master") end
end

local function Changed()
  if ns.RefreshWindow then ns.RefreshWindow() end
  if ns.BankUI and ns.BankUI.Changed then ns.BankUI.Changed() end
end

---------------------------------------------------------------------------
-- The shelves
---------------------------------------------------------------------------
-- { at, by, name, src, gold, bankRead, items = { {id, n, b (bank), g (bags), m (mail)} } }
-- "at" is when the banker's things were last read, so everyone keeps the freshest copy.

-- Built from Stashwise, if this account has the guild bank character.
-- 1.22.0: "gold" is what's in the real guild bank (MoneyLog.lua), not what the bank character carries.
local function FromStashwise()
  if ns.GuildBank.Real() then return nil end      -- the bank character is retired
  local gb = ns.GuildBank and ns.GuildBank.Status()
  if type(gb) ~= "table" then return nil end
  local items = {}
  for _, e in ipairs(gb.items or {}) do
    items[#items + 1] = { id = e.id, n = e.n, b = e.bank, g = e.bags, m = e.mail }
  end
  local at = math.max(gb.bagsRead or 0, gb.bankRead or 0, gb.mailRead or 0, gb.seen or 0)
  local ledger = {}
  if ns.Ledger then
    for _, e in ipairs(ns.Ledger.Recent(120)) do
      local its = {}
      for _, it in ipairs(e.items or {}) do its[#its + 1] = { id = it.id, n = it.n } end
      ledger[#ledger + 1] = { t = e.t, k = e.kind, v = e.via, w = e.who, i = its, m = e.money, b = e.back }
      at = math.max(at, e.t or 0)
    end
  end
  return { at = at, by = ns.Me(), name = ns.Clean(gb.name), gold = ns.Money.Gold(), bankRead = gb.bankRead, items = items, ledger = ledger }
end

-- 1.28.0: the real guild bank. Ours if we've counted it, or another officer's newer count.
local function FromBank()
  local d, t = DB(), ns.Tabs.DB()
  local s = d.shelves and d.shelves.src == "bank" and d.shelves or nil
  if t.read and (not s or t.read >= s.at) then
    s = { at = t.read, by = t.by or ns.Me(), name = "Guild bank", src = "bank", bankRead = t.read, items = {} }
    for _, e in ipairs(t.items or {}) do s.items[#s.items + 1] = { id = e.id, n = e.n, b = e.n } end
  end
  if not s then return nil end
  local out = { at = s.at, by = s.by, name = s.name, src = "bank", bankRead = s.bankRead, items = s.items, gold = ns.Money.Known() and ns.Money.Gold() or s.gold, ledger = s.ledger or {} }
  if ns.IsOfficer() then
    out.ledger = {}
    for _, e in ipairs(ns.Ledger.Recent(120)) do
      local its = {}
      for _, it in ipairs(e.items or {}) do its[#its + 1] = { id = it.id, n = it.n } end
      out.ledger[#out.ledger + 1] = { t = e.t, k = e.kind, v = e.via, w = e.who, i = its, m = e.money, b = e.back }
    end
  end
  return out
end
-- What we can share: the real bank, or the bank character on an account that still has one.
local function Holdings() return FromBank() or FromStashwise() end

-- Keeps the newest shelves. The old bank character's name is remembered, so it's never thanked as a person.
local function Keep(s)
  local d = DB()
  if s.src == "bank" and d.shelves and d.shelves.src ~= "bank" then d.oldBanker = d.shelves.name end
  d.shelves = s
end

local function Num(v, lo, hi) if type(v) == "number" and v >= lo and v <= hi then return math.floor(v) end end
local function Str(v, max) if type(v) == "string" and v ~= "" then return ns.Clean(v:sub(1, max)) end end

local function CleanShelves(t)
  if type(t) ~= "table" then return nil end
  local s = { at = Num(t.at, 1, 4102444800), by = Str(t.by, 40), name = Str(t.name, 40), src = t.src == "bank" and "bank" or nil, gold = Num(t.gold, 0, 1e11) or 0,
              bankRead = Num(t.bankRead, 1, 4102444800), items = {} }
  if not (s.at and s.by and s.name) then return nil end
  for i, e in ipairs(type(t.items) == "table" and t.items or {}) do
    if i > 2000 then break end
    local id, n = Num(type(e) == "table" and e.id, 1, 99999999), Num(type(e) == "table" and e.n, 1, 10000000)
    if id and n then s.items[#s.items + 1] = { id = id, n = n, b = Num(e.b, 1, 1e7), g = Num(e.g, 1, 1e7), m = Num(e.m, 1, 1e7) } end
  end
  s.ledger = {}
  for i, e in ipairs(type(t.ledger) == "table" and t.ledger or {}) do
    if i > 120 then break end
    if type(e) == "table" and (e.k == "in" or e.k == "out") and Str(e.w, 40) and Num(e.t, 1, 4102444800) then
      local its = {}
      for j, it in ipairs(type(e.i) == "table" and e.i or {}) do
        if j > 12 then break end
        local id, n = Num(type(it) == "table" and it.id, 1, 99999999), Num(type(it) == "table" and it.n, 1, 1e7)
        if id and n then its[#its + 1] = { id = id, n = n } end
      end
      s.ledger[#s.ledger + 1] = { t = e.t, k = e.k, v = Str(e.v, 12) or "mail", w = Str(e.w, 40), i = its, m = Num(e.m, 0, 1e11) or 0, b = Num(e.b, 1, 1e7) }
    end
  end
  return s
end

-- The shelves everyone sees: our own Stashwise copy if we have one, otherwise the shared copy.
function B.Shelves()
  local d = DB()
  local mineNow = (ns.GuildBank.MayShare() or ns.Tabs.Known()) and Holdings()
  if mineNow and (mineNow.src == "bank" or not d.shelves or mineNow.at >= (d.shelves.at or 0)) then Keep(mineNow) end
  return d.shelves
end

-- How many of an item are on the shelves (0 if none).
function B.OnHand(id)
  local s = B.Shelves()
  if not s then return 0 end
  for _, e in ipairs(s.items) do if e.id == id then return e.n end end
  return 0
end

local lastShared = 0
function B.ShareShelves(why)
  if not IsInGuild() or not ns.GuildBank.MayShare() then return end
  local s = Holdings()
  if not s then return end
  Keep(s)
  C.Send("G", S.Encode(s), "GUILD")
  lastShared = GetTime()
  ns.Log("gbank", "shared the shelves with the guild (" .. why .. "): " .. #s.items .. " kinds of items")
end

C.On("G", function(sender, payload)
  local ok, t = pcall(S.Decode, payload)
  local s = ok and CleanShelves(t)
  if not s or s.at > time() + 900 then ns.Log("gbank", "ignored bad shelves from " .. sender); return end
  local d = DB()
  -- From an officer, or from the bank character itself (it must be the bank an officer already told us about).
  local function First(n) return (n or ""):match("^[^%- ]+") or "" end
  local real = d.shelves and d.shelves.src == "bank"
  local fromBank = not real and d.shelves and d.shelves.name and First(sender) == First(d.shelves.name) and First(s.name) == First(d.shelves.name)
  if not (IsOfficerName(sender) or fromBank) then return end
  if real and s.src ~= "bank" then return end      -- an older add-on still sending the old bank character
  -- Officers put the bank's log entries in their own ledger too, so any officer's upload has them all.
  if s.src == "bank" and ns.IsOfficer() then
    local log = {}
    for i = #s.ledger, 1, -1 do
      local e = s.ledger[i]
      if e.v == "bank" and #e.i > 0 then
        for _, it in ipairs(e.i) do it.name = ns.ItemInfo(it.id) end
        log[#log + 1] = { t = e.t, kind = e.k, who = e.w, items = e.i, back = e.b }
      end
    end
    local new = ns.Tabs.Take(log)
    if new > 0 then ns.Log("tabs", new .. " new item log entries from " .. sender) end
  end
  if d.shelves and (d.shelves.at or 0) >= s.at and (real or s.src ~= "bank") then return end
  Keep(s)
  if s.src == "bank" and ns.IsOfficer() and ns.Export and ns.Export.SaveUpload then ns.Debounce("tabsUpload", 10, function() ns.Export.SaveUpload("guild bank items") end) end
  ns.Log("gbank", "got the shelves from " .. sender .. ": " .. #s.items .. " kinds of items")
  Changed()
end)

C.On("Y", function(sender, payload)
  if not ns.GuildBank.MayShare() or C.TooOften(sender, "Y", 3, 300) then return end
  local theirs = tonumber(payload) or 0
  local s = Holdings()
  if not s or s.at <= theirs then return end
  -- Several officers may answer; a short random wait keeps it to one or two.
  ns.After(1 + math.random() * 4, function()
    if GetTime() - lastShared < 30 then return end
    C.Send("G", S.Encode(s), "WHISPER", sender)
    ns.Log("gbank", "sent the shelves to " .. sender)
  end)
end)

---------------------------------------------------------------------------
-- Requests
---------------------------------------------------------------------------
local function CleanReq(r)
  if type(r) ~= "table" then return nil end
  local o = {
    id = Str(r.id, 60), by = Str(r.by, 40), item = Num(r.item, 1, 99999999), name = Str(r.name, 100), qty = Num(r.qty, 1, B.MAX_QTY),
    note = Str(r.note, 100), reply = Str(r.reply, 100), state = Str(r.state, 12), officer = Str(r.officer, 40),
    made = Num(r.made, 0, 4102444800), t = Num(r.t, 0, 4102444800), rev = Num(r.rev, 1, 1e9), last = Str(r.last, 40),
  }
  if not (o.id and o.by and o.item and o.qty and o.state and o.made and o.t and o.rev and o.last) then return nil end
  if not B.STATES[o.state] then return nil end
  if o.id:sub(1, #o.by + 1) ~= o.by .. "#" then return nil end            -- nobody asks in someone else's name
  if not (o.last == o.by or IsOfficerName(o.last)) then return nil end    -- only the asker or an officer changes it
  if (o.state == "sent" or o.state == "declined") and not IsOfficerName(o.last) then return nil end
  return o
end

local function Newer(a, b)
  if not b then return true end
  if a.rev ~= b.rev then return a.rev > b.rev end
  if (a.t or 0) ~= (b.t or 0) then return (a.t or 0) > (b.t or 0) end
  return tostring(a.last) < tostring(b.last)
end

function B.State(r)
  if r.state == "open" and time() - (r.made or 0) > B.OPEN_DAYS * DAY then return "expired" end
  return r.state
end
function B.Finished(r) local s = B.State(r); return s ~= "open" and s ~= "sent" end

local function Gone(r)
  local s = B.State(r)
  if s == "open" then return false end
  if s == "expired" then return time() - (r.made or 0) > (B.OPEN_DAYS + B.KEEP_DAYS) * DAY end
  return time() - (r.t or 0) > B.KEEP_DAYS * DAY
end

function B.Prune()
  local reqs, n = DB().reqs, 0
  for id, r in pairs(reqs) do if Gone(r) then reqs[id] = nil; n = n + 1 end end
  if n > 0 then ns.Log("gbank", "cleared " .. n .. " old bank requests") end
end

function B.All() return DB().reqs end

function B.ItemLabel(r)
  local name = r.name or (ns.ItemInfo(r.item)) or ("item " .. r.item)
  return GOLD .. name .. "|r" .. (r.qty > 1 and (" x" .. r.qty) or "")
end

local quietUntil = 0

local function Tell(r, old)
  if GetTime() < quietUntil and not old then return end
  local s = B.State(r)
  if not old then
    if s == "open" and ns.IsOfficer() and not B.IsMe(r.by) then
      ns.Print("|cff40ff40guild bank request:|r " .. r.by .. " asks for " .. B.ItemLabel(r) ..
        (r.note and (GREY .. " (\"" .. r.note .. "\")|r") or "") .. ". Open the Guild bank tab to send it.")
      Ding()
      ns.Log("gbank", "told you about request " .. r.id)
    end
    return
  end
  if B.IsMe(r.by) and r.last ~= r.by then
    if s == "sent" and old.state ~= "sent" then
      ns.Print((r.officer or "an officer") .. " is sending you " .. B.ItemLabel(r) .. " from the guild bank. Check your mail!" ..
        (r.reply and (GREY .. " \"" .. r.reply .. "\"|r") or ""))
      Ding(); ns.Log("gbank", "told you " .. r.id .. " was sent")
    elseif s == "declined" and old.state ~= "declined" then
      ns.Print((r.officer or "an officer") .. " can't send " .. B.ItemLabel(r) .. " right now." ..
        (r.reply and (GREY .. " \"" .. r.reply .. "\"|r") or " Ask them in guild chat."))
      ns.Log("gbank", "told you " .. r.id .. " was declined")
    end
  end
  if ns.IsOfficer() and r.last ~= ns.Me() and IsOfficerName(r.last) and r.last ~= r.by and old.state == "open" and s ~= "open" then
    ns.Log("gbank", r.last .. " answered " .. r.id)
  end
end

local function Store(r, fromWire)
  local reqs = DB().reqs
  local old = reqs[r.id]
  if old and not Newer(r, old) then return false end
  if Gone(r) then return false end
  reqs[r.id] = r
  if fromWire then Tell(r, old) end
  Changed()
  return true
end

local function Send(r, channel, target) C.Send("U", S.Encode(r), channel or "GUILD", target) end

local function Change(r, fields, what)
  local copy = {}
  for k, v in pairs(r) do copy[k] = v end
  for k, v in pairs(fields) do if v == false then copy[k] = nil else copy[k] = v end end
  copy.rev = (r.rev or 0) + 1
  copy.t = (r.t or 0) < time() + 2 * DAY and math.max(time(), r.t or 0) or time()
  copy.last = ns.Me()
  DB().reqs[copy.id] = copy
  Send(copy)
  ns.Log("gbank", what .. " " .. copy.id)
  Changed()
  return copy
end

function B.OpenCount(name)
  local n = 0
  for _, r in pairs(DB().reqs) do if r.by == name and B.State(r) == "open" then n = n + 1 end end
  return n
end

-- Ask for something on the shelves.
function B.Ask(itemId, qty, note)
  if not IsInGuild() then return nil, "You need to be in Last Watch to ask." end
  qty = math.floor(tonumber(qty) or 0)
  local have = B.OnHand(itemId)
  if have <= 0 then return nil, "That isn't on the shelves anymore." end
  if qty < 1 then return nil, "Ask for at least 1." end
  if qty > have then return nil, "There are only " .. have .. " on the shelves." end
  if B.OpenCount(ns.Me()) >= B.MAX_OPEN then return nil, "You already have " .. B.MAX_OPEN .. " requests waiting. Give the officers a moment." end
  local now = time()
  local r = { id = ns.Me() .. "#" .. now .. "#" .. math.random(100, 999), by = ns.Me(), item = itemId,
              name = ns.Clean((ns.ItemInfo(itemId))), qty = qty, note = Str(note, 100), state = "open",
              made = now, t = now, rev = 1, last = ns.Me() }
  DB().reqs[r.id] = r
  Send(r)
  ns.Log("gbank", "asked for " .. qty .. " of item " .. itemId .. " (" .. r.id .. ")")
  Changed()
  return r
end

function B.CanAnswer(r) return ns.IsOfficer() and B.State(r) == "open" end
function B.Sent(r, reply) if B.CanAnswer(r) then return Change(r, { state = "sent", officer = ns.Me(), reply = Str(reply, 100) or false }, "sent") end end
function B.Decline(r, reply) if B.CanAnswer(r) then return Change(r, { state = "declined", officer = ns.Me(), reply = Str(reply, 100) or false }, "declined") end end
function B.Cancel(r) if B.IsMe(r.by) and B.State(r) == "open" then return Change(r, { state = "cancelled" }, "cancelled") end end
function B.GotIt(r) if B.IsMe(r.by) and B.State(r) == "sent" then return Change(r, { state = "done" }, "got") end end

-- Requests waiting on me: open ones (officers), or sent ones to pick up (askers).
function B.WaitingOnMe()
  local n = 0
  for _, r in pairs(DB().reqs) do
    local s = B.State(r)
    if (s == "open" and ns.IsOfficer() and not B.IsMe(r.by)) then n = n + 1 end
  end
  return n
end

-- Officers: fill in the mail to the asker and attach the item, if it's been taken out of the guild bank into the bags.
function B.Mail(r)
  if not (ns.Orders and ns.Orders.FillMail) then return end
  ns.Orders.FillMail({ id = r.id, by = r.by, qty = r.qty, recipe = r.name, item = r.item,
    subject = "From the Last Watch guild bank: " .. (r.name or "") .. (r.qty > 1 and (" x" .. r.qty) or "") }, r.by, r.item)
end

C.On("U", function(sender, payload)
  if not ns.Sync.InGuild(sender) then return end
  local ok, t = pcall(S.Decode, payload)
  local r = ok and CleanReq(t)
  if not r then ns.Log("gbank", "ignored a bad request from " .. sender); return end
  -- 1.18.3: the name inside has to be whoever sent it, unless an officer is passing it along.
  local who = ns.Short(sender)
  if who ~= r.last and not IsOfficerName(who) then
    ns.Log("gbank", "ignored request " .. r.id .. ": changed by " .. tostring(r.last) .. " but sent by " .. tostring(who)); return
  end
  -- 1.30.0: the same limit everybody's own add-on has, and nothing from the future.
  local old = DB().reqs[r.id]
  if r.t > time() + 2 * DAY or r.made > time() + 2 * DAY or r.rev - (old and old.rev or 0) > 1000 or (not old and r.state == "open" and B.OpenCount(r.by) >= B.MAX_OPEN) then
    ns.Log("gbank", "ignored request " .. r.id .. " from " .. who .. ": too many waiting, or a time that can't be right"); return
  end
  Store(r, true)
end)

-- Catch-up after logging in: say what we know; anyone with something newer whispers it.
C.On("Z", function(sender, payload)
  if not ns.Sync.InGuild(sender) or C.TooOften(sender, "Z", 3, 300) then return end
  local theirs = {}
  for id, rev in tostring(payload):gmatch("([^,=]+)=(%d+)") do theirs[id] = tonumber(rev) end
  local n = 0
  for id, r in pairs(DB().reqs) do
    if n >= 30 then break end
    -- Officers pass on everything; others only their own requests.
    if (ns.IsOfficer() or B.IsMe(r.by)) and not Gone(r) and (theirs[id] or 0) < r.rev then
      n = n + 1
      ns.After(1 + n * 0.5 + math.random() * 2, function() Send(r, "WHISPER", sender) end)
    end
  end
end)

local function MyList(channel, target)
  local parts = {}
  for id, r in pairs(DB().reqs) do parts[#parts + 1] = id .. "=" .. r.rev end
  C.Send("Z", table.concat(parts, ","), channel, target)
  return #parts
end
ns.CatchUp.Register("bank", {
  list = function() local out = {}; for id, r in pairs(DB().reqs) do if not Gone(r) then out[id] = r.rev end end return out end,
  want = function(_, who) MyList("WHISPER", who) end,
  push = function(ids, who)
    for i = 1, math.min(#ids, 60) do local r = DB().reqs[ids[i]]; if r and (ns.IsOfficer() or B.IsMe(r.by)) then Send(r, "WHISPER", who) end end
  end,
  old = function() MyList("GUILD") end,
})
local function CatchUp()
  if not IsInGuild() then return end
  B.Prune()
  local s = DB().shelves
  if not (ns.GuildBank.MayShare() and FromStashwise()) then C.Send("Y", tostring(s and s.at or 0), "GUILD") end
  ns.Log("gbank", "catch-up: shelves from " .. (s and date("%b %d %H:%M", s.at) or "never"))
end

ns.OnReady(function()
  DB()
  B.Prune()
  quietUntil = GetTime() + 90
  ns.After(35 + math.random() * 10, CatchUp)
  ns.After(50, function() if not ns.GuildBank.Real() then B.ShareShelves("after login") end end)   -- the real bank goes out when asked (Y)
  ns.After(110, function()
    local n = B.WaitingOnMe()
    if n > 0 then
      ns.Print(n .. (n == 1 and " guild bank request is" or " guild bank requests are") .. " waiting. Open the Guild bank tab in the Last Watch window.")
      ns.Log("gbank", "told you " .. n .. " requests are waiting")
    end
  end)
  local api = ns.GuildBank and ns.GuildBank.API()
  if api and api.OnGuildBankChanged then
    api.OnGuildBankChanged(function() ns.Debounce("gbankShare", 60, function() B.ShareShelves("bank changed") end) end)
  end
  C_Timer.NewTicker(1800, ns.Guard("gbank prune", B.Prune))
end)

-- For the offline tests.
B._CleanReq, B._CleanShelves, B._Newer = CleanReq, CleanShelves, Newer
