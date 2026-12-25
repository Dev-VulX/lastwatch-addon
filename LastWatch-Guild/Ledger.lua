-- Last Watch: the guild bank ledger. Who put what in, and who took what out.
--
-- Things only reach the guild bank by mail, so on the guild bank character:
--   * In:  every item or gold taken out of a letter is a deposit from whoever sent the letter.
--          (Auction House letters are sales, returned letters come back from whoever they went to.)
--   * Out: every letter sent from the bank character is a withdrawal to whoever it's addressed to.
--          A trade counts too, both ways: what they gave is a deposit, what the bank gave is a withdrawal.
-- Each entry is checked before it's written down: a deposit only counts once the item has really left
-- the mailbox, and a letter only counts once the game says it was sent.
-- The ledger is saved with everything else, goes up with the officers' export, and travels with the shelves.

local _, ns = ...
local GetNumGuildMembers = ns.GuildCount   -- Last Watch only (Core.lua)
local L = {}
ns.Ledger = L

local KEEP = 500    -- entries kept in the add-on (the website keeps its own longer history)
local GOLD, GREY, GREEN = "|cffd4af37", "|cff9d9d9d", "|cff40ff40"

local function DB()
  ns.db.gbank = ns.db.gbank or {}
  local d = ns.db.gbank
  d.ledger = d.ledger or {}
  return d.ledger
end
function L.All() return DB() end

-- Only on the guild bank character (as picked in Stashwise or on the Officers tab).
function L.Here()
  local api = ns.GuildBank and ns.GuildBank.API()
  if not (api and api.IsGuildBankHere) then return false end
  local ok, here = pcall(api.IsGuildBankHere)
  return ok and here or false
end

local function ItemName(id, fallback)
  local name = id and ns.ItemInfo(id)
  return ns.Clean(name or fallback or ("item " .. tostring(id)))
end

local function MoneyText(c)
  c = c or 0
  local g, s, k = math.floor(c / 10000), math.floor(c / 100) % 100, c % 100
  local out = {}
  if g > 0 then out[#out + 1] = g .. "g" end
  if s > 0 then out[#out + 1] = s .. "s" end
  if k > 0 or #out == 0 then out[#out + 1] = k .. "c" end
  return table.concat(out, " ")
end
L.MoneyText = MoneyText

function L.Describe(e)
  local parts = {}
  for _, it in ipairs(e.items or {}) do parts[#parts + 1] = (it.n > 1 and (it.n .. " ") or "") .. (it.name or ItemName(it.id)) end
  if (e.money or 0) > 0 then parts[#parts + 1] = MoneyText(e.money) end
  return table.concat(parts, ", ")
end

local function Add(e)
  if (e.money or 0) <= 0 and #(e.items or {}) == 0 then return end
  local list = DB()
  e.t = e.t or time()
  e.id = e.id or (e.t .. ":" .. math.random(1000, 9999))
  list[#list + 1] = e
  while #list > KEEP do table.remove(list, 1) end
  local what = L.Describe(e)
  if e.kind == "in" then
    ns.Print(GREEN .. "guild bank:|r " .. e.who .. " put in " .. what .. (e.by and (" (mailed in by " .. e.by .. ")") or "") .. ".")
  else
    ns.Print(GOLD .. "guild bank:|r " .. what .. " went out to " .. e.who .. ".")
  end
  if e.kind == "in" and e.via ~= "auction" and (e.money or 0) > 0 then
    ns.Print("|cffffb840that gold still has to go in the guild bank.|r After you deposit it, open Guild bank > Gold log, click Fix and credit " .. e.who .. ".")
  end
  ns.Log("ledger", e.kind .. " " .. e.via .. " " .. e.who .. ": " .. what)
  if ns.Export and ns.Export.SaveUpload then ns.Debounce("ledgerUpload", 10, function() ns.Export.SaveUpload("ledger") end) end
  if ns.Bank and ns.Bank.ShareShelves then ns.Debounce("gbankShare", 30, function() ns.Bank.ShareShelves("ledger") end) end
  if ns.BankUI and ns.BankUI.Changed then ns.BankUI.Changed() end
end
L._Add = Add

---------------------------------------------------------------------------
-- In: taking things out of letters
---------------------------------------------------------------------------
-- How many of an item (or how much gold) is still in the whole mailbox.
local function InboxCount(itemId)
  local n = 0
  for i = 1, (GetInboxNumItems and GetInboxNumItems() or 0) do
    for a = 1, (ATTACHMENTS_MAX_RECEIVE or 16) do
      local _, id, _, count = GetInboxItem(i, a)
      if id == itemId then n = n + (count or 1) end
    end
  end
  return n
end
local function InboxMoney()
  local n = 0
  for i = 1, (GetInboxNumItems and GetInboxNumItems() or 0) do
    local _, _, _, _, money = GetInboxHeaderInfo(i)
    n = n + (money or 0)
  end
  return n
end

-- The sender of a letter, as it should read in the ledger.
local function Sender(index)
  local _, _, sender, subject, _, cod, _, _, _, wasReturned, _, _, isGM = GetInboxHeaderInfo(index)
  sender = ns.Short(sender) or "Someone"
  local kind
  if sender == "Auction House" or (subject and subject:find("^Auction ")) then kind = "auction" end
  return sender, subject, wasReturned and true or false, kind, (cod or 0) > 0
end

local pending = {}   -- things being taken from letters, checked on the next mailbox update

local function Watch(index, attach)
  if not L.Here() or not GetInboxHeaderInfo then return end
  local sender, subject, returned, kind = Sender(index)
  local p = { sender = sender, subject = subject, returned = returned, kind = kind, at = GetTime(), index = index, attach = attach or 0 }
  if attach then
    local name, id, _, count = GetInboxItem(index, attach)
    if not id then return end
    p.item = { id = id, n = count or 1, name = ns.Clean(name) }
    p.before = InboxCount(id)
  else
    local _, _, _, _, money = GetInboxHeaderInfo(index)
    if not money or money <= 0 then return end
    p.money = money
    p.before = InboxMoney()
  end
  -- The game can report one take twice (Open All runs through the single-take too): count it once.
  for _, q in ipairs(pending) do
    if q.index == p.index and q.attach == p.attach and q.sender == p.sender and GetTime() - q.at < 3 and
       ((q.item and p.item and q.item.id == p.item.id and q.item.n == p.item.n) or (q.money and p.money and q.money == p.money)) then return end
  end
  pending[#pending + 1] = p
end

-- Taking everything from a letter at once (the Open All button and shift-clicks).
local function WatchAll(index)
  if not L.Here() then return end
  Watch(index, nil)
  for a = 1, (ATTACHMENTS_MAX_RECEIVE or 16) do
    local _, id = GetInboxItem(index, a)
    if id then Watch(index, a) end
  end
end

-- Gold or items handed to an officer for the guild and then mailed to the bank: the officer types the giver's
-- name as the mail's subject, and the giver gets the credit. Only an exact guild member's
-- name counts: "Pip Longname", or just "Pip" when no one else in the guild has that first name
-- ("from Pip" works too). A subject the game filled in by itself is the item's name, like "Light Leather",
-- which is never a member's name, so that mail stays credited to whoever sent it.
local function OnBehalf(subject, sender)
  if type(subject) ~= "string" or not GetNumGuildMembers or not GetGuildRosterInfo then return nil end
  local s = subject:gsub("^%s+", ""):gsub("%s+$", ""):gsub("^[Ff][Rr][Oo][Mm]%s+", ""):gsub("[%.!]+$", "")
  if s == "" or #s > 40 then return nil end
  s = s:lower()
  local exact, byFirst, firstCount = nil, nil, 0
  for i = 1, GetNumGuildMembers() do
    local n = GetGuildRosterInfo(i)
    if n then
      n = ns.Short(n)
      local low = n:lower()
      if low == s then exact = n end
      local first = low:match("^(%S+)")
      if first == s then firstCount = firstCount + 1; byFirst = n end
    end
  end
  local who = exact or (firstCount == 1 and byFirst) or nil
  if who and who ~= sender then return who end
  return nil
end
L.OnBehalf = OnBehalf

-- Group what came from one sender into one ledger line.
local function Confirm()
  if #pending == 0 then return end
  local bySender, keep = {}, {}
  for _, p in ipairs(pending) do
    local gone
    if p.item then gone = InboxCount(p.item.id) <= p.before - p.item.n
    else gone = InboxMoney() <= p.before - p.money end
    if gone then
      local giver = (p.kind ~= "auction" and not p.returned) and OnBehalf(p.subject, p.sender) or nil
      local key = (giver or p.sender) .. "|" .. (p.kind or "") .. "|" .. tostring(p.returned)
      local e = bySender[key]
      if not e then
        e = { kind = "in", via = p.kind == "auction" and "auction" or (p.returned and "returned" or "mail"), who = giver or p.sender,
              by = giver and p.sender or nil,   -- who mailed it in for them
              note = p.subject and ns.Clean(p.subject:sub(1, 80)) or nil, items = {}, money = 0 }
        if giver then ns.Log("ledger", "crediting " .. giver .. " (mailed in by " .. p.sender .. ", subject names them)") end
        bySender[key] = e
      end
      if p.item then
        local merged
        for _, it in ipairs(e.items) do if it.id == p.item.id then it.n = it.n + p.item.n; merged = true end end
        if not merged then e.items[#e.items + 1] = p.item end
      else e.money = e.money + p.money end
    elseif GetTime() - p.at < 15 then
      keep[#keep + 1] = p                         -- not gone yet (the server may still be working on it)
    else
      ns.Log("ledger", "didn't count " .. (p.item and (p.item.n .. " " .. tostring(p.item.name)) or (p.money .. " copper")) ..
        " from " .. p.sender .. ": it never left the mailbox (bags full?)")
    end
  end
  pending = keep
  for _, e in pairs(bySender) do Add(e) end
end

ns.OnReady(function()
  if hooksecurefunc then
    if TakeInboxItem then hooksecurefunc("TakeInboxItem", function(i, a) ns.Safe("ledger", Watch, i, a) end) end
    if TakeInboxMoney then hooksecurefunc("TakeInboxMoney", function(i) ns.Safe("ledger", Watch, i, nil) end) end
    if AutoLootMailItem then hooksecurefunc("AutoLootMailItem", function(i) ns.Safe("ledger", WatchAll, i) end) end
  end
end)
ns.On("MAIL_INBOX_UPDATE", function() ns.Debounce("ledgerConfirm", 0.4, Confirm) end)
ns.On("BAG_UPDATE_DELAYED", function() if #pending > 0 then ns.Debounce("ledgerConfirm", 0.4, Confirm) end end)
ns.On("MAIL_CLOSED", function() Confirm() end)

---------------------------------------------------------------------------
-- Out: letters sent from the bank
---------------------------------------------------------------------------
local outgoing
local function CaptureSend(recipient)
  outgoing = nil
  if not L.Here() or not recipient or recipient == "" then return end
  local items = {}
  for i = 1, (ATTACHMENTS_MAX_SEND or 12) do
    local name, id, _, count = GetSendMailItem(i)
    if name and id then items[#items + 1] = { id = id, n = count or 1, name = ns.Clean(name) } end
  end
  local money = (GetSendMailMoney and GetSendMailMoney()) or 0
  local subject = SendMailSubjectEditBox and SendMailSubjectEditBox:GetText()
  outgoing = { kind = "out", via = "mail", who = ns.Short(recipient), items = items, money = money,
               note = subject and subject ~= "" and ns.Clean(subject:sub(1, 80)) or nil }
end
ns.OnReady(function()
  if hooksecurefunc and SendMail then hooksecurefunc("SendMail", function(r) ns.Safe("ledger", CaptureSend, r) end) end
end)
ns.On("MAIL_SEND_SUCCESS", function()
  if outgoing then local e = outgoing; outgoing = nil; Add(e) end
end)
ns.On("MAIL_FAILED", function() if outgoing then ns.Log("ledger", "a letter from the bank didn't send; not counted"); outgoing = nil end end)

---------------------------------------------------------------------------
-- Trades with the bank character, both ways
---------------------------------------------------------------------------
local trade
local function ReadSide(getInfo, getLink)
  local items = {}
  for i = 1, 6 do
    local name, _, count = getInfo(i)
    if name then
      local link = getLink and getLink(i)
      items[#items + 1] = { id = link and tonumber(link:match("item:(%d+)")), n = count or 1, name = ns.Clean(name) }
    end
  end
  return items
end
local function ReadTrade()
  if not L.Here() or not trade then return end
  trade.gave = ReadSide(GetTradePlayerItemInfo, GetTradePlayerItemLink)
  trade.got = ReadSide(GetTradeTargetItemInfo, GetTradeTargetItemLink)
  trade.gaveMoney = (GetPlayerTradeMoney and GetPlayerTradeMoney()) or 0
  trade.gotMoney = (GetTargetTradeMoney and GetTargetTradeMoney()) or 0
end
ns.On("TRADE_SHOW", function() if L.Here() then trade = { who = ns.Guildie("NPC") or ns.UnitFull("NPC") or "" } end end)
ns.On("TRADE_ACCEPT_UPDATE", function() ReadTrade() end)
ns.On("TRADE_MONEY_CHANGED", function() ReadTrade() end)
ns.On("TRADE_PLAYER_ITEM_CHANGED", function() ReadTrade() end)
ns.On("TRADE_TARGET_ITEM_CHANGED", function() ReadTrade() end)
ns.On("UI_INFO_MESSAGE", function(_, msg)
  if msg ~= ERR_TRADE_COMPLETE or not trade then return end
  local t = trade; trade = nil
  local who = (t.who ~= "" and t.who) or "Someone"
  Add({ kind = "in", via = "trade", who = who, items = t.got or {}, money = t.gotMoney or 0 })
  Add({ kind = "out", via = "trade", who = who, items = t.gave or {}, money = t.gaveMoney or 0 })
end)
ns.On("TRADE_CLOSED", function() ns.After(1, function() trade = nil end) end)

-- The newest entries, for the export and the shelves (newest first).
function L.Recent(n)
  local list, out = DB(), {}
  for i = #list, math.max(1, #list - (n or 100) + 1), -1 do out[#out + 1] = list[i] end
  return out
end

---------------------------------------------------------------------------
-- What really changed (1.29.0)
---------------------------------------------------------------------------
-- Rearranging the guild bank means taking things out and putting them back, and the game logs every bit of it. The ledger keeps
-- the game's lines as they are (that's how the same line is never counted twice), and everything that's shown goes through here:
-- what someone took out and put back within a few hours cancels out, whatever the stacks or tabs, and only the difference is left.
-- A gift keeps its own line: something taken out is matched with what went back in after it, before anything that was there earlier.
-- Rows are in the shared shape { t, k, v, w, i = { {id, n} }, m, b }. b: how many of it are half of a move whose other half the game
-- had already dropped from its log (GuildTabs.lua works that out).
local TOGETHER = 3 * 3600
function L.Net(rows)
  local by, left = {}, {}
  for _, e in ipairs(rows) do
    if e.v == "bank" then
      for j, it in ipairs(e.i or {}) do
        local key = ((e.w or ""):match("^%S+") or "") .. "|" .. it.id
        local u = { t = e.t, k = e.k, n = it.n - (j == 1 and math.min(e.b or 0, it.n) or 0) }
        by[key] = by[key] or {}
        table.insert(by[key], u)
        left[it] = u
      end
    end
  end
  for _, list in pairs(by) do
    table.sort(list, function(a, b) return a.t < b.t end)
    for _, after in ipairs({ true, false }) do                       -- put back afterwards first, then whatever went in just before
      for x = 1, #list do
        local o = list[x]
        if o.k == "out" and o.n > 0 then
          local from, to, step = 1, #list, 1
          if not after then from, to, step = #list, 1, -1 end        -- the closest one first
          for y = from, to, step do
            local p = list[y]
            local d = p.t - o.t
            if p.k == "in" and p.n > 0 and math.abs(d) <= TOGETHER and ((after and d >= 0) or (not after and d < 0)) then
              local n = math.min(o.n, p.n)
              o.n, p.n = o.n - n, p.n - n
              if o.n == 0 then break end
            end
          end
        end
      end
    end
  end
  local out = {}
  for _, e in ipairs(rows) do
    if e.v ~= "bank" then out[#out + 1] = e
    else
      local its = {}
      for _, it in ipairs(e.i or {}) do
        local n = left[it].n
        if n > 0 then its[#its + 1] = n == it.n and it or { id = it.id, n = n } end
      end
      if #its > 0 then out[#out + 1] = { t = e.t, k = e.k, v = e.v, w = e.w, i = its, m = e.m } end
    end
  end
  return out
end
