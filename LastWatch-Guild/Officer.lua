-- Last Watch: the officer suite. Join dates and trials, the rank helper, officer notes,
-- the join and leave log, inactivity, add-on versions, donations, play times and the daily digest.
-- Officer data is shared only with Captains and up, by whisper, so it never reaches members' add-ons.

local _, ns = ...
local IsInGuild = ns.InGuild              -- Last Watch only (Core.lua)
local GetNumGuildMembers = ns.GuildCount   -- Last Watch only (Core.lua)
local O = {}
ns.Officer = O

local TRIAL_DAYS, VANGUARD_DAYS, INACTIVE_DAYS, BANK_GOAL = 14, 30, 30, 100 * 10000
O.TRIAL_DAYS, O.INACTIVE_DAYS, O.BANK_GOAL = TRIAL_DAYS, INACTIVE_DAYS, BANK_GOAL
local NOTE_RANKS = 1   -- the Guild Leader and Captains see officer notes

local function DB()
  ns.db.officer = ns.db.officer or {}
  local d = ns.db.officer
  d.people = d.people or {}       -- name -> { joined = "YYYY-MM-DD", jt = when set, notes = { {id, at, by, text} }, reviewed = time }
  d.log = d.log or {}             -- { key, at, kind = join|leave|promote|demote, name, from, to }
  d.donations = d.donations or {} -- { id, at, from, to, copper, items = { {n, id, c} }, thanked }
  d.play = d.play or {}           -- hour of week (0-167) -> { s = samples, n = online total }
  d.rankSeen = d.rankSeen or nil  -- name -> rank index, from the last roster look
  return d
end
O.DB = DB

local function Today() return date("%Y-%m-%d") end
local function DayNumber(ymd)
  local y, m, d = tostring(ymd or ""):match("^(%d%d%d%d)-(%d%d)-(%d%d)$")
  if not y then return nil end
  return math.floor(time({ year = tonumber(y), month = tonumber(m), day = tonumber(d), hour = 12 }) / 86400)
end
local function DaysSince(ymd)
  local n = DayNumber(ymd)
  return n and (math.floor(time() / 86400) - n) or nil
end
O.DaysSince = DaysSince

local function Person(name)
  local d = DB()
  d.people[name] = d.people[name] or {}
  return d.people[name]
end

---------------------------------------------------------------------------
-- The roster, read fresh
---------------------------------------------------------------------------
function O.Roster()
  local out = {}
  for i = 1, (GetNumGuildMembers() or 0) do
    local name, rankName, rankIndex, level, classDisplay, _, _, _, online, _, classFile, _, _, _, _, _, guid = GetGuildRosterInfo(i)
    name = ns.Short(name)
    if name then
      local days = 0
      if not online and GetGuildRosterLastOnline then
        local y, mo, d, h = GetGuildRosterLastOnline(i)
        days = ((y or 0) * 365) + ((mo or 0) * 30) + (d or 0) + ((h or 0) / 24)
      end
      out[#out + 1] = { name = name, rank = rankName, rankIndex = rankIndex, level = level or 0, class = classDisplay,
        file = classFile, online = online and true or false, away = days, index = i, guid = type(guid) == "string" and guid or nil }
    end
  end
  return out
end

function O.Joined(name)
  local p = DB().people[name]
  if p and p.joined then return p.joined, true end
  local m = ns.db.announceMem
  return m and m.firstSeen and m.firstSeen[name], false
end

function O.SetJoined(name, ymd)
  if not DayNumber(ymd) then return false end
  local p = Person(name)
  p.joined, p.jt = ymd, time()
  local m = ns.db.announceMem
  if m and m.firstSeen then m.firstSeen[name] = ymd end   -- anniversaries follow the real date
  O.Changed()
  return true
end

-- Raids attended in the last 4 weeks (from the raid history), for the person or any of their characters.
function O.Attendance(name)
  local main = ns.Raid and ns.Raid.Main(name) or name
  local n, total, cutoff = 0, 0, time() - 28 * 86400
  local hist = ns.Raid and ns.Raid.DB().history or {}
  for _, h in ipairs(hist) do
    if h.started >= cutoff then
      total = total + 1
      for _, p in ipairs(h.people or {}) do
        if p.name == name or (ns.Raid.Main(p.name) == main) then n = n + 1; break end
      end
    end
  end
  return n, total
end

---------------------------------------------------------------------------
-- Rank helper (suggestions only; an officer always decides)
---------------------------------------------------------------------------
local function RankIndexByName(word)
  for i = 1, (GuildControlGetNumRanks and GuildControlGetNumRanks() or 0) do
    local n = GuildControlGetRankName(i)
    if n and n:lower() == word:lower() then return i - 1 end
  end
end

function O.Suggestions()
  local out = { trials = {}, sentinel = {}, vanguard = {}, inactive = {}, outdated = {} }
  local mine = ns.VERSION
  for _, m in ipairs(O.Roster()) do
    local joined = O.Joined(m.name)
    local days = DaysSince(joined)
    local p = DB().people[m.name]
    local rank = (m.rank or ""):lower()
    if rank == "recruit" and days and days >= TRIAL_DAYS and not (p and p.reviewed) then
      table.insert(out.trials, { m = m, days = days })
      table.insert(out.sentinel, { m = m, days = days, why = "trial finished (" .. days .. " days)" })
    end
    if (rank == "member" or rank == "sentinel") and m.level >= 60 and days and days >= VANGUARD_DAYS then
      local a, t = O.Attendance(m.name)
      table.insert(out.vanguard, { m = m, days = days, why = "level 60, " .. days .. " days in the guild, raids " .. a .. " of " .. t .. " (4 weeks)" })
    end
    if not m.online and m.away >= INACTIVE_DAYS then table.insert(out.inactive, { m = m, days = math.floor(m.away) }) end
    local r = ns.db.members[m.name]
    if r and r.addon and r.addon ~= mine and O.Older(r.addon, mine) then table.insert(out.outdated, { m = m, version = r.addon }) end
  end
  table.sort(out.inactive, function(a, b) return a.days > b.days end)
  return out
end

-- "1.2.10" < "1.3.0"
function O.Older(a, b)
  local pa, pb = {}, {}
  for n in tostring(a):gmatch("%d+") do pa[#pa + 1] = tonumber(n) end
  for n in tostring(b):gmatch("%d+") do pb[#pb + 1] = tonumber(n) end
  for i = 1, math.max(#pa, #pb) do
    local x, y = pa[i] or 0, pb[i] or 0
    if x ~= y then return x < y end
  end
  return false
end

function O.MarkReviewed(name)
  Person(name).reviewed = time()
  O.AddNote(name, "Trial reviewed.")
end

-- Promote or demote one step. WoW Forever keeps rank changes for Blizzard's own guild window
-- (even a click on an add-on button is refused), so this opens that window and says what to click.
local function OpenGuildWindow()
  -- Get our windows out of the way so the guild window is on top.
  for _, n in ipairs({ "LastWatchOfficerCard", "LastWatchFrame" }) do
    local w = _G[n]
    if w and w:IsShown() then w:Hide() end
  end
  if not (CommunitiesFrame and CommunitiesFrame:IsShown()) and not (GuildFrame and GuildFrame:IsShown()) then
    if ToggleGuildFrame then pcall(ToggleGuildFrame) end
  end
end
-- Same for removing someone: open the guild window and say what to click.
function O.OpenToRemove(name)
  ns.Log("officer", "opened the guild window to remove " .. name)
  OpenGuildWindow()
  ns.Print("to remove them, find |cffd4af37" .. name .. "|r on the roster in the guild window and remove them there. Your rank has to be allowed to.")
end

function O.Promote(name, up)
  local word = up and "Promote" or "Demote"
  ns.Log("officer", "rank change for " .. name .. ": opened the guild window (" .. word .. ")")
  OpenGuildWindow()
  ns.Print("ranks can only be changed in the game's guild window. Right-click |cffd4af37" .. ns.Short(name) .. "|r on the roster and choose |cffd4af37" .. word .. "|r. (The Last Watch window is closed so you can see it; reopen it from the minimap shield.)")
  ns.After(5, ns.RequestRoster)
end

---------------------------------------------------------------------------
-- Officer notes
---------------------------------------------------------------------------
function O.AddNote(name, text)
  text = ns.Clean(tostring(text or "")):gsub("^%s+", ""):gsub("%s+$", "")
  if text == "" then return end
  local p = Person(name)
  p.notes = p.notes or {}
  table.insert(p.notes, { id = ns.Me() .. ":" .. time() .. ":" .. math.random(1000, 9999), at = time(), by = ns.Me(), text = text:sub(1, 200) })
  O.Changed()
end

function O.DeleteNote(name, id)
  local p = DB().people[name]
  if not p or not p.notes then return end
  for _, n in ipairs(p.notes) do
    if n.id == id and not n.gone then
      if ns.Records then ns.Records.Note("lnote", name, { old = n.text, new = "", from = n.by }) end   -- the words stay in the record
      n.gone = true; n.text = ""; n.at = time()
    end
  end
  O.Changed()
end

function O.CanSeeNotes()
  if not IsInGuild() then return false end
  local _, _, idx = GetGuildInfo("player")
  return idx ~= nil and idx <= NOTE_RANKS
end

---------------------------------------------------------------------------
-- Join and leave log, from roster changes
---------------------------------------------------------------------------
local function AddLog(kind, name, from, to)
  local d = DB()
  local base = kind .. ":" .. name .. ":" .. tostring(to or "") .. ":" .. Today()
  -- Once a day each, unless something else happened to them in between: joined, quit and rejoined the same day is
  -- three lines. The number counts up the same way in every officer's add-on, so sharing doesn't double them.
  local key, n, since = base, 1, false
  for _, e in ipairs(d.log) do
    if e.name == name then
      if e.key == key then since = false
      elseif e.kind ~= kind then since = true end
      if since then
        local used
        for _, x in ipairs(d.log) do if x.key == key then used = true; break end end
        if used then n = n + 1; key = base .. ":" .. n; since = false end
      end
    end
  end
  for _, e in ipairs(d.log) do if e.key == key then return end end
  table.insert(d.log, { key = key, at = time(), kind = kind, name = name, from = from, to = to })
  while #d.log > 500 do table.remove(d.log, 1) end
  ns.Log("officer", kind .. ": " .. name .. (to and (" -> " .. to) or ""))
  O.Changed()
end

-- The log without people who quit and came back: a leave drops off once they rejoin (the rejoin still shows).
-- Nothing is deleted, so if they quit for good later, that one shows.
function O.LogShown()
  local d, here, back, out = DB(), {}, {}, {}
  for _, m in ipairs(O.Roster()) do here[m.name] = true end
  for i = #d.log, 1, -1 do
    local e = d.log[i]
    if e.kind == "join" then back[e.name] = true end
    if not (e.kind == "leave" and (here[e.name] or back[e.name])) then table.insert(out, 1, e) end
  end
  return out
end

local function ReadChanges()
  if not IsInGuild() or not ns.IsOfficer() then return end
  local d = DB()
  local now, names = {}, {}
  for _, m in ipairs(O.Roster()) do now[m.name] = m.rankIndex; names[m.name] = m.rank end
  if not next(now) then return end
  if d.rankSeen then
    for name, idx in pairs(now) do
      local before = d.rankSeen[name]
      if before == nil then
        AddLog("join", name, nil, names[name])
        local p = Person(name)
        if not p.joined then p.joined, p.jt = Today(), time() end
      elseif idx < before then AddLog("promote", name, before, names[name])
      elseif idx > before then AddLog("demote", name, before, names[name]) end
    end
    for name in pairs(d.rankSeen) do if now[name] == nil then AddLog("leave", name) end end
  end
  d.rankSeen = now
end

---------------------------------------------------------------------------
-- Donations: trades to an officer, confirmed by the officer
---------------------------------------------------------------------------
local trade
ns.On("TRADE_SHOW", function()
  trade = { who = ns.Short(UnitName("NPC") or "") }
end)
local function ReadTrade()
  if not trade then return end
  trade.copper = (GetTargetTradeMoney and GetTargetTradeMoney()) or 0
  trade.items = {}
  for i = 1, 6 do
    local name, _, count = GetTradeTargetItemInfo(i)
    if name then
      local link = GetTradeTargetItemLink and GetTradeTargetItemLink(i)
      trade.items[#trade.items + 1] = { n = ns.Clean(name), id = link and tonumber(link:match("item:(%d+)")), c = count or 1 }
    end
  end
end
ns.On("TRADE_ACCEPT_UPDATE", function() ReadTrade() end)
ns.On("TRADE_MONEY_CHANGED", function() ReadTrade() end)
ns.On("TRADE_TARGET_ITEM_CHANGED", function() ReadTrade() end)
ns.On("UI_INFO_MESSAGE", function(_, msg)
  if msg ~= ERR_TRADE_COMPLETE or not trade then return end
  local t = trade; trade = nil
  if not ns.IsOfficer() or t.who == "" then return end
  if ns.Ledger and ns.Ledger.Here() then return end   -- the guild bank character writes trades in its ledger instead
  if (t.copper or 0) == 0 and #(t.items or {}) == 0 then return end
  -- Only guild members' trades are offered as donations.
  local full
  for _, m in ipairs(O.Roster()) do if m.name == t.who or m.name:sub(1, #t.who + 1) == t.who .. " " then full = m.name end end
  if not full then return end
  t.who = full
  ns.Log("officer", "trade from " .. full .. ": " .. (t.copper or 0) .. " copper, " .. #t.items .. " items")
  if ns.ShowDonationPrompt then ns.ShowDonationPrompt(t) end
end)
ns.On("TRADE_CLOSED", function() ns.After(1, function() trade = nil end) end)

function O.RecordDonation(t)
  local d = DB()
  table.insert(d.donations, { id = ns.Me() .. ":" .. time() .. ":" .. math.random(1000, 9999), at = time(), from = t.who, to = ns.Me(),
    copper = t.copper or 0, items = t.items or {}, thanked = false })
  ns.Log("officer", "donation recorded from " .. t.who)
  O.Changed()
end

-- The fund is the gold in the real guild bank, once anyone has read it. Before that, what officers wrote down.
-- Never both: gold handed to an officer or mailed to the bank character ends up in the guild bank anyway.
function O.BankFund()
  if ns.Money and ns.Money.Known() then return ns.Money.Gold() end
  local total = 0
  for _, x in ipairs(DB().donations) do if not x.gone and not x.spent then total = total + (x.copper or 0) end end
  return total
end

function O.Money(c)
  c = c or 0
  local g, s, cc = math.floor(c / 10000), math.floor(c / 100) % 100, c % 100
  local t = {}
  if g > 0 then t[#t + 1] = g .. "g" end
  if s > 0 then t[#t + 1] = s .. "s" end
  if cc > 0 or #t == 0 then t[#t + 1] = cc .. "c" end
  return table.concat(t, " ")
end

-- Everyone who has given something, names only: trades to officers and gold in the guild bank.
function O.Donors()
  local names, seen = {}, {}
  local function Add(n) if n and not seen[n] and not (ns.Money and ns.Money.IsBanker(n)) then seen[n] = true; names[#names + 1] = n end end
  for _, x in ipairs(DB().donations) do if not x.gone then Add(x.from) end end
  if ns.Money then for _, g in ipairs(ns.Money.Givers()) do if g.who ~= "Someone" then Add(g.who) end end end
  return names
end

-- Whoever is posting announcements thanks donors (names only, no amounts) while they're online.
local function ThankDonors()
  if not (ns.Announce and ns.Announce.AmPoster()) then return end
  local d, changed = DB(), false
  for _, x in ipairs(d.donations) do
    if not x.thanked and not x.gone and time() - x.at < 6 * 3600 then
      local r = ns.Announce.Roster()[x.from]
      if r and r.online then ns.Announce.QueueCheer(x.from, "thanks"); x.thanked = true; changed = true end
    end
  end
  if changed then O.Changed() end
end

---------------------------------------------------------------------------
-- Play times: how many are online, by hour of the week (sampled every 10 minutes)
---------------------------------------------------------------------------
local function SamplePlay()
  if not IsInGuild() or not ns.IsOfficer() then return end
  local n = 0
  for _, m in ipairs(O.Roster()) do if m.online then n = n + 1 end end
  local key = tonumber(date("%w")) * 24 + tonumber(date("%H"))
  local d = DB()
  local slot = d.play[key] or { s = 0, n = 0 }
  slot.s, slot.n = slot.s + 1, slot.n + n
  d.play[key] = slot
end

-- Average online by hour of day (all days), and by day.
function O.PlayByHour()
  local hours = {}
  for h = 0, 23 do
    local s, n = 0, 0
    for wd = 0, 6 do local x = DB().play[wd * 24 + h]; if x then s, n = s + x.s, n + x.n end end
    hours[h] = s > 0 and (n / s) or nil
  end
  return hours
end

---------------------------------------------------------------------------
-- Sharing between Captains and up, by whisper only
--   V  officer data (merged: newest wins for each person, notes/log/donations joined together)
---------------------------------------------------------------------------
local function OnlineOfficers()
  local out = {}
  for _, m in ipairs(O.Roster()) do
    if m.online and m.rankIndex <= NOTE_RANKS and m.name ~= ns.Me() then out[#out + 1] = m.name end
  end
  return out
end

local function Payload()
  local d = DB()
  local log = {}
  for i = math.max(1, #d.log - 150), #d.log do log[#log + 1] = d.log[i] end
  local don = {}
  for i = math.max(1, #d.donations - 150), #d.donations do don[#don + 1] = d.donations[i] end
  return ns.Serialize.Encode({ people = d.people, log = log, donations = don, bankBought = d.bankBought, bt = d.bt })
end

local lastShare = {}   -- officer -> { payload, at }: what we last sent them
function O.Share(target)
  if not IsInGuild() or not O.CanSeeNotes() then return end
  local list = target and { target } or OnlineOfficers()
  if #list == 0 then return end
  local payload = Payload()
  local sent, skipped = {}, 0
  for _, who in ipairs(list) do
    local last = lastShare[who]
    if last and last.payload == payload and GetTime() - last.at < 300 then
      skipped = skipped + 1   -- they already have exactly this, sent in the last 5 minutes
    else
      -- A newer copy replaces one still going out, so they never get two in a row.
      local dropped = ns.Comm.Drop and ns.Comm.Drop(who, "V") or 0
      if dropped > 0 then ns.Log("officer", "replaced an older copy still going out to " .. who .. " (" .. dropped .. " pieces)") end
      ns.Comm.Send("V", payload, "WHISPER", who)
      lastShare[who] = { payload = payload, at = GetTime() }
      sent[#sent + 1] = who
    end
  end
  if #sent > 0 then ns.Log("officer", "shared officer data with " .. table.concat(sent, ", ")) end
  if skipped > 0 then ns.Log("officer", "skipped " .. skipped .. " officer(s) who already have this data") end
end

function O.Changed()
  if ns.RefreshWindow then ns.RefreshWindow() end
  ns.Debounce("officer share", 20, function() O.Share() end)
end

local function S(v, max) return type(v) == "string" and ns.Clean(v):sub(1, max) or nil end
local function N(v) return type(v) == "number" and v or nil end

local function Merge(t)
  local d = DB()
  local changed = false
  if type(t.people) == "table" then
    for name, p in pairs(t.people) do
      name = S(name, 64)
      if name and type(p) == "table" then
        local mine = Person(name)
        if S(p.joined, 10) and (N(p.jt) or 0) > (mine.jt or 0) and DayNumber(p.joined) then mine.joined, mine.jt = p.joined, p.jt; changed = true end
        if N(p.reviewed) and (mine.reviewed or 0) < p.reviewed then mine.reviewed = p.reviewed; changed = true end
        if type(p.notes) == "table" then
          mine.notes = mine.notes or {}
          local have = {}
          for _, n in ipairs(mine.notes) do have[n.id] = n end
          for _, n in ipairs(p.notes) do
            if type(n) == "table" and S(n.id, 80) then
              local h = have[n.id]
              if not h then
                table.insert(mine.notes, { id = S(n.id, 80), at = N(n.at) or 0, by = S(n.by, 64), text = S(n.text, 200) or "", gone = n.gone == true }); changed = true
              elseif n.gone == true and not h.gone then h.gone, h.text = true, ""; changed = true end
            end
          end
          table.sort(mine.notes, function(a, b) return (a.at or 0) < (b.at or 0) end)
        end
      end
    end
  end
  if type(t.log) == "table" then
    local have = {}
    for _, e in ipairs(d.log) do have[e.key] = true end
    for _, e in ipairs(t.log) do
      if type(e) == "table" and S(e.key, 120) and not have[e.key] and S(e.kind, 10) and S(e.name, 64) then
        table.insert(d.log, { key = e.key, at = N(e.at) or 0, kind = e.kind, name = e.name, from = e.from, to = S(e.to, 40) }); changed = true
      end
    end
    table.sort(d.log, function(a, b) return (a.at or 0) < (b.at or 0) end)
  end
  if type(t.donations) == "table" then
    local have = {}
    for _, x in ipairs(d.donations) do have[x.id] = x end
    for _, x in ipairs(t.donations) do
      if type(x) == "table" and S(x.id, 80) and S(x.from, 64) then
        local h = have[x.id]
        if not h then
          local items = {}
          for _, it in ipairs(type(x.items) == "table" and x.items or {}) do
            if type(it) == "table" and S(it.n, 80) then items[#items + 1] = { n = S(it.n, 80), id = N(it.id), c = N(it.c) or 1 } end
          end
          table.insert(d.donations, { id = x.id, at = N(x.at) or 0, from = x.from, to = S(x.to, 64), copper = N(x.copper) or 0, items = items,
            thanked = x.thanked == true, gone = x.gone == true, spent = x.spent == true }); changed = true
        else
          if x.thanked == true and not h.thanked then h.thanked = true; changed = true end
          if x.gone == true and not h.gone then h.gone = true; changed = true end
          if x.spent == true and not h.spent then h.spent = true; changed = true end
        end
      end
    end
    table.sort(d.donations, function(a, b) return (a.at or 0) < (b.at or 0) end)
  end
  if N(t.bt) and (t.bt > (d.bt or 0)) then d.bankBought, d.bt = t.bankBought == true, t.bt; changed = true end
  return changed
end

ns.Comm.On("V", function(sender, payload, channel)
  if not O.CanSeeNotes() then return end
  local r = ns.Announce and ns.Announce.Roster()[sender]
  if not (r and r.rankIndex and r.rankIndex <= NOTE_RANKS) then return end
  local t = ns.Serialize.Decode(payload)
  if type(t) ~= "table" then return end
  local ok, changed = pcall(Merge, t)
  if not ok then ns.LogError("officer merge", changed); return end
  ns.Log("officer", "officer data from " .. sender .. (changed and " (new things)" or " (nothing new)"))
  if changed and ns.RefreshWindow then ns.RefreshWindow() end
end)

-- Say hello to officers already online, so both sides catch up.
local helloed = {}
local function Hello()
  if not O.CanSeeNotes() then return end
  for _, who in ipairs(OnlineOfficers()) do
    if not helloed[who] then helloed[who] = true; O.Share(who) end
  end
  for who in pairs(helloed) do
    local r = ns.Announce and ns.Announce.Roster()[who]
    if not (r and r.online) then helloed[who] = nil end
  end
end

---------------------------------------------------------------------------
-- The daily digest: only when something needs attention
---------------------------------------------------------------------------
function O.DigestItems()
  local s = O.Suggestions()
  local items = {}
  local function Names(list, n)
    local t = {}
    for i = 1, math.min(n or 5, #list) do t[#t + 1] = list[i].m.name:match("^(%S+)") end
    return table.concat(t, ", ") .. (#list > (n or 5) and (" and " .. (#list - (n or 5)) .. " more") or "")
  end
  if #s.trials > 0 then items[#items + 1] = #s.trials .. (#s.trials == 1 and " trial is" or " trials are") .. " up for review: " .. Names(s.trials) end
  if #s.vanguard > 0 then items[#items + 1] = #s.vanguard .. " could move up to Raider: " .. Names(s.vanguard) end
  if #s.inactive > 0 then items[#items + 1] = #s.inactive .. " haven't logged in for " .. INACTIVE_DAYS .. "+ days: " .. Names(s.inactive) end
  if #s.outdated > 0 then items[#items + 1] = #s.outdated .. " have an older add-on: " .. Names(s.outdated) end
  local motd = GetGuildRosterMOTD and GetGuildRosterMOTD() or ""
  local d = DB()
  if motd ~= d.motdText then d.motdText, d.motdSince = motd, time() end
  local a = ns.Announce and ns.Announce.DB()
  if a and not a.set.motd and d.motdSince and time() - d.motdSince > 7 * 86400 then
    items[#items + 1] = "The message of the day hasn't changed in " .. math.floor((time() - d.motdSince) / 86400) .. " days."
  end
  return items
end

local function MaybeDigest()
  if not ns.IsOfficer() or not IsInGuild() then return end
  local d = DB()
  if d.digestDay == Today() then return end
  local items = O.DigestItems()
  if #items == 0 then ns.Log("officer", "digest: nothing needs attention"); return end
  d.digestDay = Today()
  if ns.ShowDigest then ns.ShowDigest(items) end
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------
ns.On("GUILD_ROSTER_UPDATE", function() ns.Debounce("officer roster", 2, ReadChanges) end)
ns.OnReady(function()
  DB()
  C_Timer.NewTicker(600, ns.Guard("play times", SamplePlay))
  C_Timer.NewTicker(30, ns.Guard("officer hello", Hello))
  C_Timer.NewTicker(30, ns.Guard("thank donors", ThankDonors))
  ns.After(25, function() ns.Safe("digest", MaybeDigest) end)
end)
