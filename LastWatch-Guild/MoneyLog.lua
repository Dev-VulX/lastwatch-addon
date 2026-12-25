-- Last Watch: the guild bank's gold, from the game's own guild bank.
--
--   * Open the guild bank's Money Log and the add-on saves how much gold is in the bank and who put in or
--     took out how much. (It also asks the game for the log by itself whenever the guild bank opens.)
--   * The game only keeps the newest entries, so they're saved for good the first time they're seen.
--     Reading the log again never counts the same entry twice.
--   * The game's log says who made the deposit, not whose gold it was. An officer can fix that: change who
--     gets the credit, and say where the gold came from. Fixes stay put when the log is read again.
--   * Officers' add-ons share it with the guild and with each other, and it goes up with the website export.
--
-- Messages:
--   g  the gold in the bank and the newest log entries (from an officer), sent to the guild
--   y  "how fresh is yours?" sent once after logging in; an officer with a newer one whispers g back

local _, ns = ...
local IsInGuild = ns.InGuild              -- Last Watch only (Core.lua)
local GetNumGuildMembers = ns.GuildCount   -- Last Watch only (Core.lua)
local M = {}
ns.Money = M

local S, C = ns.Serialize, ns.Comm
local KEEP, SEND = 1000, 60               -- entries kept, and how many go out in one message
local HOUR, DAY = 3600, 86400
local MAXT = 4102444800

-- What each kind of entry means: gold coming in or going out. (The game's own words for them.)
local DIR = { deposit = "in", depositSummary = "in", refundRename = "in",
              withdraw = "out", withdrawForTab = "out", repair = "out", buyTab = "out", buyRename = "out" }
M.DIR = DIR

local function DB()
  ns.db.gbank = ns.db.gbank or {}
  local g = ns.db.gbank
  g.money = g.money or {}
  g.money.log = g.money.log or {}   -- { id, t, v = the game's word, raw = the name in the game's log, m = copper, fix }, oldest first
  return g.money
end
M.DB = DB

local function Secret(v) return issecretvalue and issecretvalue(v) end
local function Num(v, lo, hi) if type(v) == "number" and not Secret(v) and v >= lo and v <= hi then return math.floor(v) end end
local function Str(v, max)
  if type(v) ~= "string" or Secret(v) then return nil end
  v = ns.Clean(v:sub(1, max)):gsub("%c", ""):gsub("^%s+", ""):gsub("%s+$", "")
  return v ~= "" and v or nil
end

-- True once anyone has read the real guild bank: from then on, its gold is the guild's gold.
function M.Known() return DB().read ~= nil end
function M.Gold() return DB().gold or 0 end
function M.All() return DB().log end

---------------------------------------------------------------------------
-- Names
---------------------------------------------------------------------------
-- The full roster name for what someone typed or the game wrote: "pip" -> "Pip Longname". nil if it isn't clear.
function M.FullName(text)
  local s = Str(text, 40)
  if not s then return nil end
  s = (ns.Short(s) or s):lower()
  local first, count
  for i = 1, GetNumGuildMembers() do
    local n = ns.Short((GetGuildRosterInfo(i)))
    if n then
      local low = n:lower()
      if low == s then return n end
      if low:match("^(%S+)") == s then first, count = n, (count or 0) + 1 end
    end
  end
  return count == 1 and first or nil
end

function M.Raw(e) return M.FullName(e.raw) or e.raw or "Someone" end
function M.Who(e) return (e.fix and e.fix.who) or M.Raw(e) end
function M.Note(e) return e.fix and e.fix.note or nil end
function M.Kind(e) return DIR[e.v] or "in" end

-- 1.30.0: gold counts once it's sure: read off the bank by this add-on, or sent by a Captain, the Raid Leader or two different people.
-- Until then it shows in the log as waiting, and nobody is credited or thanked.
function M.Sure(e) return not e.odd and (e.mine or not e.src or e.two or e.fix ~= nil and ns.MayRunName(e.fix.by) or ns.MayRunName(e.src)) and true or false end

local function IsBanker(name)
  local api = ns.GuildBank and ns.GuildBank.API()
  local shelves = ns.db.gbank and ns.db.gbank.shelves
  local b = shelves and shelves.name
  if not b and api then local s = ns.GuildBank.Status(); b = type(s) == "table" and s.name end
  -- The guild's old bank character, retired once the bank had a tab (1.28.0).
  local old = ns.db.gbank and ns.db.gbank.oldBanker or "Lastwatch Bank"
  if name and (name == old or name == old:match("^%S+") or name:match("^%S+") == old) then return true end
  if not b or not name or (shelves and shelves.src == "bank") then return false end
  return name == b or name:match("^%S+") == b
end
M.IsBanker = IsBanker

---------------------------------------------------------------------------
-- Matching entries, so nothing counts twice
---------------------------------------------------------------------------
-- The game gives no ID and no exact time, only "2 days, 5 hours ago". So an entry is the same one when the
-- name, kind and amount agree and the times are close. Each saved entry can match only one, which keeps two
-- equal gifts on the same day as two.
local function Close(age)
  if age > 30 * DAY then return 5 * DAY end   -- the game counts in months by then
  if age > DAY then return 26 * HOUR end
  return 2 * HOUR
end
-- loose: 1.29.0. Now and then the game hands over an entry without its name. A nameless one is the same as a named
-- one when the rest agrees, so it isn't saved again as a gift from "Someone".
local function Match(list, used, x, loose)
  local best, bestD
  local tol = Close(time() - x.t)
  for i = #list, 1, -1 do
    local e = list[i]
    if not used[e] and e.v == x.v and e.m == x.m and (loose and (not e.raw or not x.raw) or not loose and (e.raw or "") == (x.raw or "")) then
      local d = math.abs(e.t - x.t)
      if d <= tol and (not bestD or d < bestD) then best, bestD = e, d end
    end
  end
  if best then used[best] = true end
  return best
end

local function Sort(list)
  table.sort(list, function(a, b) if a.t ~= b.t then return a.t < b.t end return tostring(a.id) < tostring(b.id) end)
end

-- Adds what's new (oldest first). Returns the new entries.
local function Take(entries, own, from)
  local d, used, new, found = DB(), {}, {}, {}
  -- Every exact match first, so a nameless entry never takes one that belongs to somebody.
  for i, x in ipairs(entries) do found[i] = Match(d.log, used, x) end
  for i, x in ipairs(entries) do
    local e = found[i] or Match(d.log, used, x, true)
    if e then
      if own then e.mine, e.odd = true, nil elseif e.src and from and from ~= e.src then e.two = true end
      if x.raw and not e.raw then e.raw = x.raw; new.named = true end
      if x.fix and (not e.fix or (x.fix.t or 0) > (e.fix.t or 0)) then e.fix = x.fix; new.fixed = true end
      if x.thanked and not e.thanked then e.thanked = true end
    else new[#new + 1] = x end
  end
  for _, x in ipairs(new) do
    x.id = "m" .. x.t .. ":" .. math.random(1000, 9999)
    x.seen = time()
    x.src = from
    d.log[#d.log + 1] = x
  end
  if #new > 0 then
    Sort(d.log)
    while #d.log > KEEP do table.remove(d.log, 1) end
  end
  return new
end

-- Takes out nameless copies saved before 1.29.0: one with no name, never fixed, next to a named one that's otherwise the same.
function M.DropCopies()
  local log, used, n = DB().log, {}, 0
  for i = #log, 1, -1 do
    local x = log[i]
    if not x.raw and not x.fix then
      local twin
      for _, e in ipairs(log) do
        if e.raw and not used[e] and e.v == x.v and e.m == x.m and math.abs(e.t - x.t) <= 2 * HOUR then twin = e; break end
      end
      if twin then used[twin] = true; table.remove(log, i); n = n + 1 end
    end
  end
  if n > 0 then ns.Log("money", "took out " .. n .. " nameless " .. (n == 1 and "copy" or "copies") .. " of entries already in the log") end
  return n
end

---------------------------------------------------------------------------
-- Reading the game's guild bank
---------------------------------------------------------------------------
local isOpen = false

local function Read()
  if not IsInGuild() or not isOpen or not GetNumGuildBankMoneyTransactions or not GetGuildBankMoneyTransaction then return end
  local n = GetNumGuildBankMoneyTransactions()
  if Secret(n) then ns.Log("money", "the game hides the Money Log from add-ons"); return end
  n = n or 0
  local now, list = time(), {}
  for i = 1, n do
    local kind, name, amount, y, mo, dd, h = GetGuildBankMoneyTransaction(i)
    if Secret(kind) or Secret(amount) or Secret(name) then ns.Log("money", "the game hides Money Log entries from add-ons"); return end
    if DIR[kind] and Num(amount, 1, 1e12) then
      local ago = (((y or 0) * 365 + (mo or 0) * 30 + (dd or 0)) * 24 + (h or 0)) * HOUR
      list[#list + 1] = { t = now - ago, v = kind, raw = Str(name, 40), m = math.floor(amount) }
    end
  end
  -- Oldest first, whichever way round the game lists them.
  if #list > 1 and list[1].t > list[#list].t then
    local r = {}
    for i = #list, 1, -1 do r[#r + 1] = list[i] end
    list = r
  end
  -- Entries from the same hour keep their order.
  for i, x in ipairs(list) do x.t = math.min(now, x.t + i - #list) end

  local d = DB()
  local gold = GetGuildBankMoney and Num(GetGuildBankMoney(), 0, 1e12)
  local tabs = GetNumGuildBankTabs and Num(GetNumGuildBankTabs(), 0, 20)
  local first, before = not d.read, d.gold
  local new = Take(list, true)
  -- 1.30.0: the bank's own log goes back to its oldest line. Anything newer than that, sent by somebody's add-on, that isn't in it
  -- didn't happen. It stops counting, and officers hear about it once.
  if list[1] then
    for _, e in ipairs(d.log) do
      if not e.mine and e.src and not e.fix and e.t > list[1].t + 27 * HOUR and e.t < now - 2 * HOUR and not e.odd then
        e.odd = true
        if ns.IsOfficer() then ns.Print("|cffd4af37Worth a look:|r the bank's log doesn't show " .. ns.Ledger.MoneyText(e.m) .. " by " .. M.Who(e) .. ". It came from " .. e.src .. "'s add-on, so it isn't counted.") end
        ns.Log("money", "not in the bank's log: " .. tostring(e.raw) .. " " .. e.m .. " from " .. e.src)
      end
    end
  end
  for _, x in ipairs(new) do x.mine = true end       -- read by this add-on, off the bank itself
  if #new > 0 and ns.Records then ns.After(1, function() ns.Records.Gold() end) end
  if gold then d.gold = gold end
  if tabs then d.tabs = tabs end
  if (gold or 0) == 0 and #list == 0 and not d.read then return end   -- nothing has arrived from the game yet
  d.read, d.by = now, ns.Me()
  ns.Log("money", "read the guild bank: " .. tostring(gold) .. " copper, " .. n .. " log entries, " .. #new .. " new, " .. tostring(tabs) .. " tabs")
  if #new > 0 or gold ~= before then
    if ns.IsOfficer() then
      ns.Print("|cff40ff40guild bank:|r " .. ns.Ledger.MoneyText(d.gold or 0) .. " in the bank" ..
        (#new > 0 and (", " .. #new .. (#new == 1 and " new entry" or " new entries") .. " saved from the Money Log") or "") .. ".")
    end
  end
  if first or #new > 0 or gold ~= before then M.Changed("read") end
end
M.Read = Read

local function Ask()
  if not isOpen or not IsInGuild() or not QueryGuildBankLog then return end
  pcall(QueryGuildBankLog, (MAX_GUILDBANK_TABS or 8) + 1)   -- the Money Log sits after the last tab
end

local function Opened()
  if isOpen then return end
  isOpen = true
  ns.Log("money", "guild bank opened")
  ns.After(0.5, Ask)
end
local BANKER = (Enum and Enum.PlayerInteractionType and Enum.PlayerInteractionType.GuildBanker) or 10
ns.On("PLAYER_INTERACTION_MANAGER_FRAME_SHOW", function(kind) if kind == BANKER then Opened() end end)
ns.On("PLAYER_INTERACTION_MANAGER_FRAME_HIDE", function(kind) if kind == BANKER then isOpen = false end end)
ns.On("GUILDBANKFRAME_OPENED", Opened)
ns.On("GUILDBANKFRAME_CLOSED", function() isOpen = false end)
ns.On("GUILDBANKLOG_UPDATE", function() isOpen = true; ns.Debounce("money read", 0.3, Read) end)
-- Someone put gold in or took some out while the bank is open: ask for the log again.
ns.On("GUILDBANK_UPDATE_MONEY", function() if isOpen then ns.Debounce("money ask", 1.5, Ask) end end)

---------------------------------------------------------------------------
-- Fixing an entry (officers)
---------------------------------------------------------------------------
function M.Find(id) for _, e in ipairs(DB().log) do if e.id == id then return e end end end

-- who: the name that gets the credit ("" = whoever the game says). note: where the gold came from ("" = none).
-- Returns true, or nil and what's wrong.
function M.Fix(id, who, note)
  if not ns.IsOfficer() then return nil, "Only officers can fix the Money Log." end
  local e = M.Find(id)
  if not e then return nil, "That entry isn't there anymore." end
  local typed = Str(who, 40)
  local name
  if typed then
    name = M.FullName(typed)
    if not name then return nil, "Nobody in the guild is called " .. typed .. ", or more than one is. Type the full name." end
    if name == M.Raw(e) then name = nil end
  end
  local was, wasFrom = M.Who(e), M.Note(e)
  e.fix = { who = name, note = Str(note, 80), t = math.max(time(), ((e.fix and e.fix.t) or 0) + 1), by = ns.Me() }
  ns.Log("money", "fixed an entry: " .. e.id .. " " .. tostring(e.raw) .. " " .. e.m .. " -> " .. M.Who(e) .. (e.fix.note and (" (" .. e.fix.note .. ")") or ""))
  if ns.Records and (was ~= M.Who(e) or wasFrom ~= M.Note(e)) then
    ns.Records.Note("credit", M.Who(e), { old = was, new = M.Who(e), wo = wasFrom, why = M.Note(e), m = e.m, what = e.v })
  end
  M.Changed("fix", e)
  return true
end
function M.IsFixed(e) return e.fix ~= nil and (e.fix.who ~= nil or e.fix.note ~= nil) end

---------------------------------------------------------------------------
-- Adding it up
---------------------------------------------------------------------------
-- Everyone who has put gold in, most first: { who, m = copper, n = gifts, last }
function M.Givers()
  local by, out = {}, {}
  for _, e in ipairs(DB().log) do
    if e.v == "deposit" and M.Sure(e) then
      local who = M.Who(e)
      local g = by[who]
      if not g then g = { who = who, m = 0, n = 0, last = 0 }; by[who] = g; out[#out + 1] = g end
      g.m, g.n, g.last = g.m + e.m, g.n + 1, math.max(g.last, e.t)
    end
  end
  table.sort(out, function(a, b) if a.m ~= b.m then return a.m > b.m end return a.who < b.who end)
  return out
end

-- The newest first.
function M.Recent(n)
  local list, out = DB().log, {}
  for i = #list, math.max(1, #list - (n or 200) + 1), -1 do out[#out + 1] = list[i] end
  return out
end

-- For the website export.
function M.Export()
  if not M.Known() then return nil end
  local d, J = DB(), ns.Json
  local log = J.Array()
  for _, e in ipairs(M.Recent(500)) do
    if M.Sure(e) then log[#log + 1] = { id = e.id, date = date("!%Y-%m-%dT%H:%M:%SZ", e.t), kind = M.Kind(e), type = e.v, who = M.Who(e),
                      by = M.Who(e) ~= M.Raw(e) and M.Raw(e) or nil, money = e.m, from = M.Note(e) } end
  end
  return { gold = d.gold or 0, read = date("!%Y-%m-%dT%H:%M:%SZ", d.read), tabs = d.tabs or 0, log = log }
end

---------------------------------------------------------------------------
-- Thank-yous: the posting officer's add-on thanks whoever just gave (names only)
---------------------------------------------------------------------------
-- A couple of minutes' wait gives an officer time to fix the name first.
local function Thank()
  local A = ns.Announce
  if not (A and A.AmPoster and A.AmPoster()) then return end
  for _, e in ipairs(M.Recent(25)) do
    local who = M.Who(e)
    local mine = ns.Bank and ns.Bank.IsMe(who) or who == ns.Me()
    if e.v == "deposit" and M.Sure(e) and not e.thanked and time() - e.t < 6 * HOUR and time() - (e.seen or 0) > 150 and not IsBanker(who) and not mine then
      local r = A.Roster()[who]
      if r and r.online then
        e.thanked = true
        -- Already thanked today, for handing it to an officer say? Once is enough.
        local last = ((ns.db.announceMem or {}).cheered or {})[who .. ":thanks"]
        if not last or time() - last > DAY then A.QueueCheer(who, "thanks") end
        M.Changed("thanked")
      end
    end
  end
end

---------------------------------------------------------------------------
-- Sharing
---------------------------------------------------------------------------
local lastShared = 0
local function Payload(also)
  local d, list, has = DB(), {}, false
  for _, e in ipairs(M.Recent(SEND)) do list[#list + 1] = e; if e == also then has = true end end
  if also and not has then list[#list + 1] = also end
  local out = {}
  for i = #list, 1, -1 do
    local e = list[i]
    out[#out + 1] = { t = e.t, v = e.v, r = e.raw, m = e.m, k = e.thanked or nil,
                      f = e.fix and { w = e.fix.who, n = e.fix.note, t = e.fix.t, b = e.fix.by } or nil }
  end
  return S.Encode({ read = d.read, by = d.by, gold = d.gold or 0, tabs = d.tabs, log = out })
end

function M.Share(why, also)
  if not IsInGuild() or not ns.IsOfficer() or not M.Known() then return end
  C.Send("g", Payload(also), "GUILD")
  lastShared = GetTime()
  ns.Log("money", "shared the guild bank's gold with the guild (" .. why .. ")")
end

local alsoSend
function M.Changed(why, e)
  alsoSend = e or alsoSend
  ns.Debounce("money share", 8, function() M.Share(why, alsoSend); alsoSend = nil end)
  -- Buying a tab is what the 100 gold fund is for.
  local od = ns.Officer and ns.Officer.DB()
  if od and (DB().tabs or 0) > 0 and not od.bankBought then
    od.bankBought, od.bt = true, time()
    ns.Log("money", "the guild bank has a tab now: the fund is done")
    ns.Officer.Changed()
  end
  if ns.Export and ns.Export.SaveUpload then ns.Debounce("moneyUpload", 5, function() ns.Export.SaveUpload("guild bank gold") end) end
  if ns.BankUI and ns.BankUI.Changed then ns.BankUI.Changed() end
  if ns.RefreshWindow then ns.RefreshWindow() end
end

local function Clean(t)
  if type(t) ~= "table" then return nil end
  local o = { read = Num(t.read, 1, MAXT), by = Str(t.by, 40), gold = Num(t.gold, 0, 1e12), tabs = Num(t.tabs, 0, 20), log = {} }
  if not (o.read and o.gold) or o.read > time() + 900 then return nil end
  for i, x in ipairs(type(t.log) == "table" and t.log or {}) do
    if i > SEND + 5 then break end
    if type(x) == "table" and DIR[x.v] and Num(x.t, 1, time() + 2 * HOUR) and Num(x.m, 1, 1e12) then
      local f = type(x.f) == "table" and Num(x.f.t, 1, time() + 2 * DAY) and { who = Str(x.f.w, 40), note = Str(x.f.n, 80), t = x.f.t, by = Str(x.f.b, 40) } or nil
      o.log[#o.log + 1] = { t = math.floor(x.t), v = x.v, raw = Str(x.r, 40), m = math.floor(x.m), thanked = x.k == true or nil, fix = f }
    end
  end
  return o
end

C.On("g", function(sender, payload)
  if not ns.IsOfficerName(sender) then return end
  local ok, t = pcall(S.Decode, payload)
  local o = ok and Clean(t)
  if not o then ns.Log("money", "ignored bad guild bank gold from " .. sender); return end
  local d = DB()
  local new = Take(o.log, false, sender)
  if o.read > (d.read or 0) then d.read, d.by, d.gold, d.tabs = o.read, o.by or sender, o.gold, o.tabs or d.tabs end
  ns.Log("money", "got the guild bank's gold from " .. sender .. ": " .. o.gold .. " copper, " .. #new .. " new entries")
  if ns.Export and ns.Export.SaveUpload and ns.IsOfficer() then ns.Debounce("moneyUpload", 10, function() ns.Export.SaveUpload("guild bank gold") end) end
  if ns.BankUI and ns.BankUI.Changed then ns.BankUI.Changed() end
end)

C.On("y", function(sender, payload)
  if not ns.IsOfficer() or not M.Known() or DB().read <= (tonumber(payload) or 0) or C.TooOften(sender, "y", 3, 300) then return end
  ns.After(1 + math.random() * 5, function()
    if GetTime() - lastShared < 30 then return end
    lastShared = GetTime()
    C.Send("g", Payload(), "WHISPER", sender)
  end)
end)

ns.OnReady(function()
  ns.Safe("money copies", M.DropCopies)
  DB()
  ns.After(55 + math.random() * 10, function() if IsInGuild() then C.Send("y", tostring(DB().read or 0), "GUILD") end end)
  C_Timer.NewTicker(30, ns.Guard("thank givers", Thank))
end)

-- For the offline tests.
M._Take, M._Clean, M._Thank = Take, Clean, Thank
