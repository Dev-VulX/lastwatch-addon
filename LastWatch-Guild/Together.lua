-- Last Watch: who ran what with whom, who's saved to which raid, and what people were doing when someone asked for a group. (1.29.0)
--
-- Two kinds of runs, never mixed up:
--   sure    someone with the add-on was in the group, so it knows exactly who was there and for how long. Shared with the guild on the
--           board (kind "ran"), kept for three weeks. One person with the add-on covers the whole group; the others don't write it twice.
--   likely  two or more guildies in the same dungeon at the same time, on two looks at the roster a few minutes apart. Noticed by officers'
--           add-ons only, kept on that computer, and always shown as "probably". A sure run for the same people replaces it.
-- Saved raids: everyone's add-on tells the guild which raids that character is saved to (message m), at login and when it changes.
-- Snapshot: when someone asks for a group, officers' add-ons note where everyone online was. Officers' files only; the site
--           shows it in Officers' Quarters > Group requests.
local _, ns = ...
local IsInGuild = ns.InGuild              -- Last Watch only (Core.lua)
local GetNumGuildMembers = ns.GuildCount   -- Last Watch only (Core.lua)
local Bd, C, S, GL, RD = ns.Board, ns.Comm, ns.Serialize, ns.GuildLife, ns.Reader
local T = {}
ns.Together = T

local DAY = 86400
local KEEP, MIN_TIME = 21 * DAY, 600       -- shorter than ten minutes isn't a run
local function Secret(v) return issecretvalue and issecretvalue(v) end
local function Main(name) return ns.Raid and ns.Raid.Main and ns.Raid.Main(name) or name end
local function Roster() return ns.Announce and ns.Announce.Roster and ns.Announce.Roster() or {} end

Bd.Define("ran", {
  fields = { where = { "s", 40 }, a = { "n", 0, 4102444800 }, z = { "n", 0, 4102444800 }, who = { "list", 40, 40 }, others = { "n", 0, 40 } },
  may = function(new, old, who)                    -- only what your own add-on saw, and only with you in it
    if who ~= new.by or not Bd.OwnId(new) or not new.where or not new.a or not new.z or new.z < new.a or not new.who then return false end
    for _, n in ipairs(new.who) do if n == who then return #new.who >= 2 end end
    return false
  end,
  expire = function(o) return (o.z or 0) + KEEP < time() end,
})

---------------------------------------------------------------------------
-- Putting runs together
---------------------------------------------------------------------------
local function Shares(a, b)                        -- how many are in both
  local in_, n = {}, 0
  for _, x in ipairs(a) do in_[x] = true end
  for _, x in ipairs(b) do if in_[x] then n = n + 1 end end
  return n
end
local function SameRun(a, b) return a.where == b.where and a.a <= b.z + 600 and b.a <= a.z + 600 and Shares(a.who, b.who) >= 1 end
local function Join(into, r)
  local have = {}
  for _, n in ipairs(into.who) do have[n] = true end
  for _, n in ipairs(r.who) do if not have[n] then into.who[#into.who + 1] = n end end
  into.a, into.z = math.min(into.a, r.a), math.max(into.z, r.z)
end

-- Every run, newest first. Officers also get the likely ones.
function T.Runs()
  local out = {}
  local function Take(r, likely)
    for _, o in ipairs(out) do
      if SameRun(o, r) then
        if likely and not o.likely then return end     -- the sure one says it better
        Join(o, r); return
      end
    end
    local who = {}
    for i, n in ipairs(r.who) do who[i] = n end
    out[#out + 1] = { where = r.where, a = r.a, z = r.z, who = who, others = r.others, likely = likely }
  end
  for _, r in ipairs(Bd.List("ran")) do Take(r, nil) end
  if ns.IsOfficer() then for _, r in ipairs(ns.db.likelyRuns or {}) do Take(r, true) end end
  table.sort(out, function(x, y) return x.z > y.z end)
  for _, r in ipairs(out) do table.sort(r.who) end
  return out
end

---------------------------------------------------------------------------
-- Sure: the group I'm in
---------------------------------------------------------------------------
-- The full name of someone in my group, from the guild roster. UnitName only gives the first name.
local function GuildName(unit)
  local guid = UnitGUID and UnitGUID(unit)
  local first = UnitName(unit)
  if Secret(first) or Secret(guid) or type(first) ~= "string" then return nil end
  first = ns.Short(first)
  local match, n = nil, 0
  for i = 1, GetNumGuildMembers() do
    local info = { GetGuildRosterInfo(i) }
    local name = ns.Short(info[1])
    if name then
      if guid and info[17] == guid then return name end
      if info[9] and (name == first or name:sub(1, #first + 1) == first .. " ") then match, n = name, n + 1 end
    end
  end
  if n == 1 and (not UnitIsInMyGuild or UnitIsInMyGuild(unit)) then return match end
end

local function Look()
  if not IsInGuild() or not IsInInstance then return nil end
  local inside, kind = IsInInstance()
  if not inside or (kind ~= "party" and kind ~= "raid") then return nil end
  local n = GetNumGroupMembers and GetNumGroupMembers() or 0
  if Secret(n) or n < 2 then return nil end
  local where = GetInstanceInfo and GetInstanceInfo()
  if Secret(where) or type(where) ~= "string" or where == "" then return nil end
  local d = RD.Zone(where)
  local who, others = { ns.Me() }, 0
  local raid = IsInRaid and IsInRaid()
  for i = 1, raid and n or n - 1 do
    local unit = (raid and "raid" or "party") .. i
    if UnitExists(unit) and not (UnitIsUnit and UnitIsUnit(unit, "player")) then
      local name = GuildName(unit)
      if name then who[#who + 1] = name else others = others + 1 end
    end
  end
  return d and d[1] or where, who, others
end

local function Finish()
  local r = ns.db.runNow
  ns.db.runNow = nil
  if not r or #r.who < 2 or r.z - r.a < MIN_TIME or r.by ~= ns.Me() then return end
  -- Everyone in the group with the add-on saw the same thing. Whoever's first writes it; the others see it's there.
  ns.After(3 + math.random() * 25, function()
    for _, o in ipairs(Bd.List("ran")) do
      if SameRun(o, r) and Shares(o.who, r.who) >= #r.who then ns.Log("runs", r.where .. " is already written down by " .. o.by); return end
    end
    if Bd.Write("ran", Bd.NewId(), { where = r.where, a = r.a, z = r.z, who = r.who, others = r.others }) then
      ns.Log("runs", "wrote down " .. r.where .. " with " .. (#r.who - 1) .. " guildies")
    end
  end)
end
T._Finish = Finish

function T.Tick()
  local where, who, others = Look()
  local r = ns.db.runNow
  if r and (not where or r.where ~= where) then
    -- a wipe or a trip to town isn't the end of the run
    if (where and r.where ~= where) or time() - r.z > 900 then Finish(); r = nil end
  end
  if not where or #who < 2 then return end
  if not r then
    r = { where = where, a = time(), z = time(), who = {}, others = others, by = ns.Me() }
    ns.db.runNow = r
    ns.Log("runs", "in " .. where .. " with " .. (#who - 1) .. " guildies")
  end
  Join(r, { who = who, a = r.a, z = time() })
  r.others = math.max(r.others or 0, others)
end

---------------------------------------------------------------------------
-- Likely: the roster's zones (officers)
---------------------------------------------------------------------------
local seen = {}                            -- dungeon -> { t, names } from the last look
local function RosterLook()
  if not ns.IsOfficer() then return end
  local by = {}
  for name, r in pairs(Roster()) do
    local d = r.online and r.zone and RD.Zone(r.zone)
    if d then by[d[1]] = by[d[1]] or {}; by[d[1]][#by[d[1]] + 1] = name end
  end
  ns.db.likelyRuns = ns.db.likelyRuns or {}
  local list, now = ns.db.likelyRuns, time()
  for where, names in pairs(by) do
    table.sort(names)
    local old = seen[where]
    if #names >= 2 and old and now - old.t >= 180 and now - old.t < 1500 then
      local both, was = {}, {}
      for _, n in ipairs(old.names) do was[n] = true end
      for _, n in ipairs(names) do if was[n] then both[#both + 1] = n end end
      if #both >= 2 then
        local r = { where = where, a = old.t, z = now, who = both }
        local done
        for _, o in ipairs(list) do if SameRun(o, r) then Join(o, r); done = true; break end end
        if not done then list[#list + 1] = r; ns.Log("runs", "probably together in " .. where .. ": " .. #both .. " guildies") end
      end
    end
    if not old or now - old.t >= 180 then seen[where] = { t = now, names = names } end
  end
  for where, o in pairs(seen) do if now - o.t > 1500 then seen[where] = nil end end
  for i = #list, 1, -1 do if (list[i].z or 0) + KEEP < now then table.remove(list, i) end end
  while #list > 200 do table.remove(list, 1) end
end
T._RosterLook = RosterLook

---------------------------------------------------------------------------
-- What everyone was doing when someone asked for a group (officers)
---------------------------------------------------------------------------
function T.Snapshot(who, text)
  if not ns.IsOfficer() or not IsInGuild() then return end
  local asked = time()
  ns.RequestRoster()
  ns.After(4, function()
    local people, n = {}, 0
    for i = 1, GetNumGuildMembers() do
      local name, _, _, level, _, zone, _, _, online, status = GetGuildRosterInfo(i)
      name = ns.Short(name)
      if name and online and name ~= who and type(zone) == "string" and not Secret(zone) and zone ~= "" then
        people[name] = { z = zone, l = level, w = status == 1 or nil }
        n = n + 1
      end
    end
    ns.db.asked = ns.db.asked or {}
    local l = ns.db.asked
    l[#l + 1] = { t = asked, n = who, p = people }
    while #l > 150 or (l[1] and l[1].t < asked - 14 * DAY) do table.remove(l, 1) end
    ns.Log("asked", "noted where " .. n .. " people were when " .. who .. " asked for a group")
  end)
end
-- For the website copy: { date, name, people = { { name, zone, level, busy, away } } }
function T.ExportAsked(Date)
  local out = {}
  for _, a in ipairs(ns.db.asked or {}) do
    local p = {}
    for name, x in pairs(a.p) do
      p[#p + 1] = { name = name, zone = x.z, level = x.l, busy = RD.Zone(x.z) and true or T.Battleground(x.z) or nil, away = x.w }
    end
    table.sort(p, function(x, y) return x.name < y.name end)
    out[#out + 1] = { date = Date(a.t), name = a.n, people = p }
  end
  return out
end
local BG = { ["Warsong Gulch"] = true, ["Arathi Basin"] = true, ["Alterac Valley"] = true, ["Onyxia's Lair"] = true, ["Barrow Deeps"] = true, ["Hyjal Summit"] = true }
function T.Battleground(z) return BG[z] end

---------------------------------------------------------------------------
-- Saved raids
---------------------------------------------------------------------------
local lastLocks
local function MyLocks()
  if not (GetNumSavedInstances and GetSavedInstanceInfo) then return nil end
  local out = {}
  for i = 1, GetNumSavedInstances() or 0 do
    local name, _, reset, _, locked, extended, _, isRaid = GetSavedInstanceInfo(i)
    if not Secret(name) and type(name) == "string" and (locked or extended) and isRaid and type(reset) == "number" and reset > 0 and #out < 12 then
      out[#out + 1] = { n = ns.Clean(name:sub(1, 40)), r = time() + math.floor(reset) }
    end
  end
  table.sort(out, function(a, b) return a.n < b.n end)
  return out
end
function T.SendLocks(force)
  local l = MyLocks()
  if not l or not IsInGuild() then return end
  local key = {}
  for i, x in ipairs(l) do key[i] = x.n .. math.floor(x.r / 3600 + 0.5) end
  key = table.concat(key, ",")
  if key == lastLocks and not force then return end
  if lastLocks == nil and key == "" then lastLocks = key; return end      -- nothing to say
  lastLocks = key
  ns.db.locks = ns.db.locks or {}
  ns.db.locks[ns.Me()] = l
  C.Send("m", S.Encode({ l = l }), "GUILD")
  ns.Log("locks", "you're saved to " .. #l .. (#l == 1 and " raid" or " raids"))
end
C.On("m", function(sender, payload)
  if not ns.Sync.InGuild(sender) then return end
  local m = S.Decode(payload)
  if type(m) ~= "table" or type(m.l) ~= "table" then return end
  local out = {}
  for i = 1, math.min(#m.l, 12) do
    local x = m.l[i]
    if type(x) == "table" and type(x.n) == "string" and type(x.r) == "number" and x.r > time() and x.r < time() + 30 * DAY then
      out[#out + 1] = { n = ns.Clean(x.n:sub(1, 40)), r = math.floor(x.r) }
    end
  end
  ns.db.locks = ns.db.locks or {}
  ns.db.locks[sender] = #out > 0 and out or nil
  if ns.RefreshWindow then ns.RefreshWindow() end
end)
function T.Locks()                         -- raid -> { reset, names }
  local out = {}
  for name, l in pairs(ns.db.locks or {}) do
    local keep = {}
    for _, x in ipairs(l) do
      if x.r > time() then
        keep[#keep + 1] = x
        out[x.n] = out[x.n] or { where = x.n, r = x.r, who = {} }
        if ns.Sync.InGuild(name) then table.insert(out[x.n].who, name) end
      end
    end
    ns.db.locks[name] = #keep > 0 and keep or nil
  end
  local list = {}
  for _, x in pairs(out) do table.sort(x.who); list[#list + 1] = x end
  table.sort(list, function(a, b) return a.where < b.where end)
  return list
end

---------------------------------------------------------------------------
-- Timers
---------------------------------------------------------------------------
ns.OnReady(function()
  C_Timer.NewTicker(30, ns.Guard("runs", T.Tick))
  C_Timer.NewTicker(300, ns.Guard("roster zones", function() if ns.IsOfficer() then ns.RequestRoster(); ns.After(4, function() RosterLook() end) end end))
  ns.After(20, function() if RequestRaidInfo then pcall(RequestRaidInfo) end end)
  ns.After(50 + math.random() * 20, function() T.SendLocks(true) end)
end)
ns.On("UPDATE_INSTANCE_INFO", function() if lastLocks ~= nil then ns.Debounce("locks", 5, T.SendLocks) end end)
ns.On("GROUP_ROSTER_UPDATE", function() ns.Debounce("runs group", 3, T.Tick) end)

---------------------------------------------------------------------------
-- Guild life > Groups
---------------------------------------------------------------------------
-- Who someone plays with most, their alts counted as them: { { name, n } }
function T.With(me)
  me = Main(me)
  local n = {}
  for _, r in ipairs(T.Runs()) do
    local mains, there = {}, false
    for _, x in ipairs(r.who) do mains[Main(x)] = true end
    there = mains[me]
    if there then for m in pairs(mains) do if m ~= me then n[m] = (n[m] or 0) + 1 end end end
  end
  local out = {}
  for name, c in pairs(n) do out[#out + 1] = { name = name, n = c } end
  table.sort(out, function(a, b) if a.n ~= b.n then return a.n > b.n end return a.name < b.name end)
  return out
end
-- Mains on the roster nobody has seen in a guild group in the last three weeks (officers).
function T.Alone()
  local grouped = {}
  for _, r in ipairs(T.Runs()) do for _, x in ipairs(r.who) do grouped[Main(x)] = true end end
  local out = {}
  for name, r in pairs(Roster()) do
    if Main(name) == name and not grouped[name] and not (r.rank and (r.rank:lower() == "alt")) and not (ns.Money and ns.Money.IsBanker and ns.Money.IsBanker(name)) then
      out[#out + 1] = { name = name, level = r.level, online = r.online, class = r.class }
    end
  end
  table.sort(out, function(a, b) if a.online ~= b.online then return a.online end return a.name < b.name end)
  return out
end

local ui = { view = "runs" }
local VIEWS = { { "runs", "Recent groups" }, { "mine", "Who I play with most" }, { "locks", "Saved to raids" }, { "alone", "No guild group yet", true } }
local function Length(a, z)
  local m = math.floor((z - a) / 60 + 0.5)
  if m < 60 then return m .. " min" end
  return math.floor(m / 60) .. " h" .. (m % 60 > 0 and (" " .. m % 60 .. " min") or "")
end
local function Names(list)
  local o = {}
  for i, n in ipairs(list) do o[i] = GL.ClassColor((Roster()[n] or {}).class) .. n .. "|r" end
  return table.concat(o, ", ")
end
GL.Add("together", "Groups", "Interface\\Icons\\INV_Misc_GroupLooking", function(p)
  local h = GL.Text(p, "GameFontNormalLarge"); h:SetPoint("TOPLEFT", 4, -4); h:SetText("Who's been playing together")
  ui.dd = ns.UI.Dropdown(p, 200, function()
    local o = {}
    for _, v in ipairs(VIEWS) do if not v[3] or ns.IsOfficer() then o[#o + 1] = { label = v[2], value = v[1], current = ui.view == v[1] } end end
    return o
  end, function(v) ui.view = v; if ns.UI.Refresh then ns.UI.Refresh() end end)
  ui.dd:SetPoint("TOPRIGHT", -4, -2)
  ui.sub = GL.Text(p, "GameFontHighlightSmall", 0.85, 0.85, 0.85); ui.sub:SetPoint("TOPLEFT", h, "BOTTOMLEFT", 0, -10); ui.sub:SetPoint("RIGHT", -6, 0)
  ui.list = GL.List(p, 48, function(r)
    r.top = GL.Text(r, "GameFontNormal"); r.top:SetPoint("TOPLEFT", 6, -5); r.top:SetPoint("RIGHT", -6, 0); r.top:SetWordWrap(false)
    r.low = GL.Text(r, "GameFontHighlightSmall"); r.low:SetPoint("TOPLEFT", r.top, "BOTTOMLEFT", 0, -4); r.low:SetPoint("RIGHT", -6, 0); r.low:SetWordWrap(false)
  end, function(r, e) r.top:SetText(e.top); r.low:SetText(e.low) end)
  ui.list.panel:SetPoint("TOPLEFT", ui.sub, "BOTTOMLEFT", 0, -10)
  ui.list.panel:SetPoint("BOTTOMRIGHT", 0, 0)
end, function()
  if ui.view == "alone" and not ns.IsOfficer() then ui.view = "runs" end
  for _, v in ipairs(VIEWS) do if v[1] == ui.view then ui.dd.label:SetText(v[2]) end end
  local rows, empty = {}, ""
  if ui.view == "runs" then
    ui.sub:SetText("Dungeons and raids with two or more guildies in the last three weeks.")
    empty = "Nothing yet. It fills in as people with the add-on run dungeons together."
    for i, r in ipairs(T.Runs()) do
      if i > 60 then break end
      rows[i] = { top = (r.likely and GL.GREY .. "Probably:|r " or "") .. r.where .. GL.GREY .. "  " .. GL.Ago(r.z) .. (r.likely and "" or (", " .. Length(r.a, r.z))) .. "|r",
        low = Names(r.who) .. ((r.others or 0) > 0 and (GL.GREY .. " and " .. r.others .. " from outside the guild|r") or "") }
    end
  elseif ui.view == "mine" then
    ui.sub:SetText("Your characters count as one, and so do theirs.")
    empty = "Nobody yet. Run a dungeon with a guildie and they'll show up here."
    for i, x in ipairs(T.With(ns.Me())) do
      rows[i] = { top = GL.ClassColor((Roster()[x.name] or {}).class) .. x.name .. "|r", low = GL.GREY .. x.n .. (x.n == 1 and " run" or " runs") .. " together|r" }
    end
  elseif ui.view == "locks" then
    ui.sub:SetText("Who can't go again until the raid resets. Only people with the add-on.")
    empty = "Nobody is saved to a raid right now."
    for i, x in ipairs(T.Locks()) do rows[i] = { top = x.where .. GL.GREY .. "  resets " .. date("%A %I:%M %p", x.r):gsub(" 0", " ") .. "|r", low = Names(x.who) } end
  else
    ui.sub:SetText("Mains nobody has seen in a guild group in the last three weeks. Only officers see this.")
    empty = "Everybody has been in a group. Nice."
    for i, x in ipairs(T.Alone()) do
      rows[i] = { top = GL.ClassColor(x.class) .. x.name .. "|r" .. GL.GREY .. "  level " .. (x.level or "?") .. "|r", low = x.online and (GL.GREEN .. "on now|r") or (GL.GREY .. "offline|r") }
    end
  end
  ui.list:SetData(rows, empty)
end, 14)
