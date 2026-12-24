-- Last Watch: the items in the real guild bank, tab by tab, and the bank's own item log. (1.28.0)
--
--   * Open the guild bank. The add-on looks through every tab by itself and counts what's there.
--   * It also reads each tab's log: who put what in, and who took what out. The game keeps only the newest
--     entries, so they go in our ledger the first time they're seen. Reading them again adds nothing twice.
--   * A count is only saved when every tab could be read. Half a bank is never passed off as the whole one.
--   * Officers' add-ons share it (Bank.lua, message G) and it goes up with the website export (GuildBank.lua).

local _, ns = ...
local IsInGuild = ns.InGuild              -- Last Watch only (Core.lua)
local T = {}
ns.Tabs = T

local HOUR, DAY = 3600, 86400
local SLOTS = MAX_GUILDBANK_SLOTS_PER_TAB or 98
local WAIT, KEEP = 2.5, 500

local function DB()
  ns.db.gbank = ns.db.gbank or {}
  ns.db.gbank.tabs = ns.db.gbank.tabs or {}
  return ns.db.gbank.tabs     -- { read, by, tabs, items = { {id, n} } }
end
T.DB = DB
function T.Known() return DB().read ~= nil end

local function Secret(v) return issecretvalue and issecretvalue(v) end
local function Num(v) if type(v) == "number" and not Secret(v) then return v end end
local function ItemId(link)
  if type(link) ~= "string" or Secret(link) then return nil end
  return tonumber(link:match("item:(%d+)"))
end

function T.Supported()
  return (GetNumGuildBankTabs and GetGuildBankTabInfo and QueryGuildBankTab and GetGuildBankItemInfo and GetGuildBankItemLink) and true or false
end

---------------------------------------------------------------------------
-- The ledger: entries from the bank's item log
---------------------------------------------------------------------------
-- The game gives no ID and only says how long ago, in hours or days. An entry is the same one when the person, the
-- item, the amount and the direction agree and the times are close. Each saved entry matches only one, so two equal
-- gifts on the same day stay two.
local function Close(age)
  if age > 30 * DAY then return 5 * DAY end
  if age > DAY then return 26 * HOUR end
  return 2 * HOUR
end
local function First(n) return (n or ""):match("^%S+") or "" end
local function Sig(e)
  local p = {}
  for _, it in ipairs(e.items or {}) do p[#p + 1] = it.id .. "x" .. it.n end
  return table.concat(p, ",")
end

-- Adds what's new, returns how many.
function T.Take(entries)
  local list, used, new = ns.Ledger.All(), {}, {}
  for _, x in ipairs(entries) do
    local best, bestD
    local tol = Close(time() - x.t)
    for i = #list, 1, -1 do
      local e = list[i]
      if e.via == "bank" and not used[e] and e.kind == x.kind and First(e.who) == First(x.who) and Sig(e) == Sig(x) then
        local d = math.abs(e.t - x.t)
        if d <= tol and (not bestD or d < bestD) then best, bestD = e, d end
      end
    end
    if best then
      used[best] = true
      if x.back and not best.back then best.back = x.back end
    else new[#new + 1] = x end
  end
  for _, x in ipairs(new) do
    x.via, x.money = "bank", 0
    x.id = "b" .. x.t .. ":" .. math.random(1000, 9999)
    list[#list + 1] = x
  end
  if #new > 0 then
    table.sort(list, function(a, b) if a.t ~= b.t then return a.t < b.t end return tostring(a.id) < tostring(b.id) end)
    while #list > KEEP do table.remove(list, 1) end
  end
  return #new, new
end

-- The game only keeps the newest lines of each tab. After a big reshuffle the lines for taking things out can be gone already, and
-- putting them back would look like gifts. So the first time the bank is read, the new lines are held against how many there really
-- were last time and are now: whatever doesn't add up was only being moved, by whoever has the most lines for it.
local FULL = 25
function T.Moved(new, before, now)
  local logged = {}
  for _, x in ipairs(new) do for _, it in ipairs(x.items) do logged[it.id] = (logged[it.id] or 0) + (x.kind == "in" and it.n or -it.n) end end
  local marked = 0
  local lines = {}
  for _, x in ipairs(new) do lines[x.kind .. x.who] = (lines[x.kind .. x.who] or 0) + 1 end
  for id, n in pairs(logged) do
    local off = n - ((now[id] or 0) - (before[id] or 0))
    local kind = off > 0 and "in" or "out"
    off = math.abs(off)
    if off > 0 then
      local list = {}
      for _, x in ipairs(new) do if x.kind == kind and x.items[1] and x.items[1].id == id then list[#list + 1] = x end end
      table.sort(list, function(a, b)
        local la, lb = lines[kind .. a.who], lines[kind .. b.who]
        if la ~= lb then return la > lb end
        return a.t > b.t
      end)
      for _, x in ipairs(list) do
        if off <= 0 then break end
        local k = math.min(off, x.items[1].n)
        x.back, off, marked = k, off - k, marked + 1
      end
    end
  end
  if marked > 0 then ns.Log("tabs", marked .. " lines were only things being moved: the rest of the move had dropped off the game's log") end
  return marked
end
local function Map(items) local m = {}; for _, e in ipairs(items or {}) do m[e.id] = (m[e.id] or 0) + e.n end return m end

---------------------------------------------------------------------------
-- Looking through the tabs
---------------------------------------------------------------------------
local open, walk = false, nil     -- walk = { n = tabs, at = tab being asked, got = {}, hidden = {}, done }
local shared = false              -- shared since the bank was opened

local function Changed(why)
  if ns.Export and ns.Export.SaveUpload then ns.Debounce("tabsUpload", 5, function() ns.Export.SaveUpload("guild bank items") end) end
  if ns.IsOfficer() then ns.Debounce("gbankShare", 8, function() ns.Bank.ShareShelves(why) end) end
  if ns.BankUI and ns.BankUI.Changed then ns.BankUI.Changed() end
  if ns.RefreshWindow then ns.RefreshWindow() end
end

-- everyTab: every tab's log has had time to arrive.
local function ReadLogs(everyTab)
  if not open or not walk or not walk.done or not (GetNumGuildBankTransactions and GetGuildBankTransaction) then return end
  local now, all, full = time(), {}, false
  for tab = 1, walk.n do
    local list = {}
    if (Num(GetNumGuildBankTransactions(tab)) or 0) >= FULL then full = true end
    for i = 1, (Num(GetNumGuildBankTransactions(tab)) or 0) do
      local kind, name, link, count, _, _, y, mo, d, h = GetGuildBankTransaction(tab, i)
      if Secret(kind) or Secret(name) or Secret(link) then ns.Log("tabs", "the game hides the item log from add-ons"); return end
      local id = ItemId(link)
      -- What the old bank character put in was only moved over: the people who gave it are in the ledger already.
      if id and (kind == "deposit" or kind == "withdraw") and not ns.Money.IsBanker(ns.Short(name)) then
        local ago = (((y or 0) * 365 + (mo or 0) * 30 + (d or 0)) * 24 + (h or 0)) * HOUR
        list[#list + 1] = { t = now - ago, kind = kind == "deposit" and "in" or "out", who = ns.Money.FullName(name) or ns.Clean(ns.Short(name)) or "Someone",
                            items = { { id = id, n = Num(count) or 1, name = ns.Clean(link:match("%[(.-)%]")) } } }
      end
    end
    if #list > 1 and list[1].t > list[#list].t then      -- oldest first, whichever way the game lists them
      local r = {}
      for i = #list, 1, -1 do r[#r + 1] = list[i] end
      list = r
    end
    for i, x in ipairs(list) do x.t = math.min(now, x.t + i - #list); all[#all + 1] = x end
  end
  local new, fresh = T.Take(all)
  -- Only on the first look, with nothing touched since it was counted: from then on every move is seen as it happens.
  local moved = 0
  if walk.prev then
    walk.fresh = walk.fresh or {}
    for _, x in ipairs(fresh) do walk.fresh[#walk.fresh + 1] = x end
    if everyTab == true then
      if walk.saved and full and not walk.touched and #walk.fresh > 0 then moved = T.Moved(walk.fresh, walk.prev, Map(DB().items)) end
      walk.prev, walk.fresh = nil, nil
    end
  end
  local line = "item log: " .. #all .. " entries, " .. new .. " new"
  if line ~= walk.logLine then walk.logLine = line; ns.Log("tabs", line) end
  if new > 0 or moved > 0 then
    if DB().read and walk.saved then DB().read = now end      -- so everyone takes the newer copy
    Changed("item log")
  end
end

local function AskLogs()
  if not open or not walk or not QueryGuildBankLog then return end
  for tab = 1, walk.n do
    if not walk.hidden[tab] then ns.After((tab - 1) * 0.4, function() if open then pcall(QueryGuildBankLog, tab) end end) end
  end
  ns.After(walk.n * 0.4 + 1.5, function() ReadLogs(true) end)
end

local function Tell(text)
  if walk and not walk.told and ns.IsOfficer() then walk.told = true; ns.Print("|cff40ff40guild bank:|r " .. text) end
end

local function ReadAll()
  if not open or not walk or not walk.done then return end
  local sums, order, total = {}, {}, 0
  for tab = 1, walk.n do
    if walk.hidden[tab] then
      ns.Log("tabs", "tab " .. tab .. " is hidden from this rank, so the count wasn't saved")
      Tell("your rank can't see every tab, so the shelves weren't counted.")
      return
    end
    local found = 0
    for slot = 1, SLOTS do
      local _, count = GetGuildBankItemInfo(tab, slot)
      local link = GetGuildBankItemLink(tab, slot)
      if Secret(count) or Secret(link) then ns.Log("tabs", "the game hides the bank's items from add-ons"); return end
      local id = ItemId(link)
      if id then
        local n = math.max(1, Num(count) or 1)
        if not sums[id] then sums[id] = 0; order[#order + 1] = id end
        sums[id] = sums[id] + n; found = found + 1; total = total + n
      end
    end
    if found == 0 and not walk.got[tab] then
      ns.Log("tabs", "tab " .. tab .. " never arrived from the game, so the count wasn't saved")
      Tell("tab " .. tab .. " didn't load, so the shelves weren't counted. Close the bank and open it again.")
      return
    end
  end
  local d = DB()
  -- A bank that suddenly looks empty gets a second look before we believe it.
  if total == 0 and #(d.items or {}) > 0 and not walk.second then
    walk.second = true
    ns.Log("tabs", "every tab looks empty, looking again")
    ns.After(2, ReadAll)
    return
  end
  table.sort(order)
  local items, sig = {}, {}
  for _, id in ipairs(order) do items[#items + 1] = { id = id, n = sums[id] }; sig[#sig + 1] = id .. "x" .. sums[id] end
  sig = table.concat(sig, ",")
  local new = sig ~= d.sig or not d.read
  d.items, d.sig, d.tabs, d.read, d.by = items, sig, walk.n, time(), ns.Me()
  walk.saved = true
  if new or not shared then
    shared = true
    ns.Log("tabs", "counted the guild bank: " .. walk.n .. " tabs, " .. #items .. " kinds of items, " .. total .. " in all")
    Tell(#items .. " kinds of items counted, " .. total .. " in all. They go on lastwatch.gg with the next upload.")
    Changed("counted")
  end
end

local Next
local function Ask(tab, again)
  walk.at = tab
  local w = walk
  local ok, err = pcall(QueryGuildBankTab, tab)
  if not ok then ns.LogError("tabs", err) end
  ns.After(WAIT, function()
    if not open or walk ~= w or w.at ~= tab or w.got[tab] then return end
    if again then ns.Log("tabs", "tab " .. tab .. ": no answer from the game"); Next(tab + 1) else Ask(tab, true) end
  end)
end

Next = function(tab)
  if not open or not walk then return end
  while tab <= walk.n do
    local name, _, viewable = GetGuildBankTabInfo(tab)
    if Secret(viewable) or viewable then ns.Log("tabs", "asking for tab " .. tab .. " (" .. tostring(not Secret(name) and name or "?") .. ")"); return Ask(tab) end
    walk.hidden[tab] = true
    tab = tab + 1
  end
  walk.at, walk.done = nil, true
  ns.After(0.6, function() ReadAll(); AskLogs() end)
end

local function Start(try)
  if not open or walk or not IsInGuild() then return end
  if not T.Supported() then ns.Log("tabs", "the game doesn't give add-ons the bank's tabs"); return end
  local n = Num(GetNumGuildBankTabs()) or 0
  if n < 1 then
    if try < 5 then ns.After(1, function() Start(try + 1) end) else ns.Log("tabs", "the guild bank has no tabs") end
    return
  end
  walk = { n = n, got = {}, hidden = {} }
  -- How many there were at the last count: mine, or another officer's if theirs is newer.
  local d, s = DB(), ns.db.gbank.shelves
  if s and s.src == "bank" and (s.bankRead or s.at or 0) > (d.read or 0) then walk.prev = Map(s.items) elseif d.read then walk.prev = Map(d.items) end
  Next(1)
end

local function Opened()
  if open then return end
  open, walk, shared = true, nil, false
  ns.After(0.8, function() Start(1) end)
end
local function Closed() open, walk = false, nil end

local BANKER = (Enum and Enum.PlayerInteractionType and Enum.PlayerInteractionType.GuildBanker) or 10
ns.On("PLAYER_INTERACTION_MANAGER_FRAME_SHOW", function(kind) if kind == BANKER then Opened() end end)
ns.On("PLAYER_INTERACTION_MANAGER_FRAME_HIDE", function(kind) if kind == BANKER then Closed() end end)
ns.On("GUILDBANKFRAME_OPENED", Opened)
ns.On("GUILDBANKFRAME_CLOSED", Closed)
ns.On("GUILDBANKBAGSLOTS_CHANGED", function()
  if not open or not walk then return end
  if walk.at then
    local tab = walk.at
    walk.got[tab] = true
    walk.at = nil
    local w = walk
    ns.After(0.3, function() if walk == w and not w.done and not w.at then Next(tab + 1) end end)
  elseif walk.done then
    -- Someone put something in or took something out while the bank is open.
    walk.touched = true
    ns.Debounce("tabs read", 0.6, ReadAll)
    ns.Debounce("tabs log", 2, AskLogs)
  end
end)
ns.On("GUILDBANKLOG_UPDATE", function() ns.Debounce("tabs log read", 0.6, function() ReadLogs() end) end)
