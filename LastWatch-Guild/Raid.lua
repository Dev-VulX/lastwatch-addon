-- Last Watch: raids. Attendance, bosses, loot, bidding and EP/GP standings, following the Loot Rules
-- on lastwatch.gg exactly. The loot master (or raid leader) runs it from the Raid tab.
-- Standings are shared with the other officers' add-ons and a summary goes to everyone's add-on,
-- so each raider can see their own points in game.

local _, ns = ...
local IsInGuild = ns.InGuild              -- Last Watch only (Core.lua)
local GetNumGuildMembers = ns.GuildCount   -- Last Watch only (Core.lua)
local R = {}
ns.Raid = R

---------------------------------------------------------------------------
-- The written rules (lastwatch.gg/loot)
---------------------------------------------------------------------------
R.RULES = {
  notice = "17:00", away = 600, most = 100000,   -- 1.30.0: late notice is due by 5 PM Eastern; gone longer than 10 minutes earns nothing
  baseGP = 100, onTime = 50, stayed = 50, latePenalty = 50, noShowPenalty = 50, progPerHour = 100,
  roleBonus = 0.20, decay = 0.10, cutoff = "17:50", bidSeconds = 20,
  bossEP = { ["Barrow Deeps"] = 75, ["Hyjal Summit"] = 45, ["Onyxia's Lair"] = 200 },
  defaultBossEP = 75,
}

-- GP by slot (main spec). Off spec pays a quarter, rounded up. Alts, fill-ins and greed are free.
local SLOT_GP = {
  INVTYPE_2HWEAPON = 150, INVTYPE_WEAPONMAINHAND = 100, INVTYPE_WEAPON = 100,
  INVTYPE_HEAD = 120, INVTYPE_CHEST = 120, INVTYPE_ROBE = 120, INVTYPE_LEGS = 120, INVTYPE_TRINKET = 120,
  INVTYPE_SHOULDER = 90, INVTYPE_HAND = 90, INVTYPE_WAIST = 90, INVTYPE_FEET = 90,
  INVTYPE_WEAPONOFFHAND = 70, INVTYPE_SHIELD = 70, INVTYPE_HOLDABLE = 70,
  INVTYPE_NECK = 60, INVTYPE_FINGER = 60, INVTYPE_CLOAK = 60, INVTYPE_WRIST = 60,
  INVTYPE_RELIC = 60, INVTYPE_THROWN = 60, INVTYPE_BAG = 30,
}

-- Who gets first call (from the Loot Rules table). Groups are raid roles.
R.ROWS = {
  { key = "tank", label = "Tank gear: main tank, then other tanks", groups = { { "mt" }, { "tank" } } },
  { key = "heal", label = "Healing only: healers", groups = { { "healer" } } },
  { key = "healmp5", label = "Spell power with mana regen: healers, then casters", groups = { { "healer" }, { "caster" } } },
  { key = "shared", label = "Plain spell power: healers and casters together", groups = { { "healer", "caster" } } },
  { key = "caster", label = "Spell hit or crit: casters, then healers", groups = { { "caster" }, { "healer" } } },
  { key = "spelldmg", label = "Spell damage only: casters, then healers", groups = { { "caster" }, { "healer" } } },
  { key = "physical", label = "Melee and hunter stats: melee and hunters, then tanks", groups = { { "melee", "hunter" }, { "mt", "tank" } } },
  { key = "ranged", label = "Bow, gun or crossbow: hunters, then warriors and rogues", groups = { { "hunter" }, { "melee" } } },
  { key = "open", label = "Open to all main spec bids", groups = { { "mt", "tank", "healer", "caster", "melee", "hunter" } } },
}
local ROW = {}
for _, r in ipairs(R.ROWS) do ROW[r.key] = r end

R.SPECS = { "melee", "caster", "hunter", "healer", "tank" }
R.SPEC_LABEL = { melee = "Melee", caster = "Caster", hunter = "Hunter", healer = "Healer", tank = "Tank", mt = "Main tank" }

---------------------------------------------------------------------------
-- Saved data
---------------------------------------------------------------------------
local function DB()
  ns.db.raid = ns.db.raid or {}
  local d = ns.db.raid
  d.rev = d.rev or 0
  if d.rev > 1e9 or d.rev ~= math.floor(d.rev) then d.rev = 1000000 end      -- 1.30.0: a number nobody could get past
  d.standings = d.standings or {}   -- main -> { ep, gp, items }
  d.log = d.log or {}               -- every change: { at, who, ep, gp, why, by }
  d.history = d.history or {}       -- finished raids
  d.killedEver = d.killedEver or {} -- bosses Last Watch has killed (for progression time)
  d.specs = d.specs or {}           -- character -> main spec
  d.swaps = d.swaps or {}           -- name -> { times swapped out }
  return d
end
R.DB = DB

local function Main(name)
  return ns.ClaimedMain(name, true) or name     -- 1.30.0: points only follow an alt when the main's own add-on lists it too
end
R.Main = Main

local function Standing(main)
  local d = DB()
  d.standings[main] = d.standings[main] or { ep = 0, gp = R.RULES.baseGP, items = 0 }
  return d.standings[main]
end
R.Standing = Standing

local function Log(who, ep, gp, why)
  local d = DB()
  d.log[#d.log + 1] = { at = time(), who = who, ep = ep, gp = gp, why = why, by = ns.Me() }
  if #d.log > 2000 then table.remove(d.log, 1) end
  ns.Log("raid", who .. ": " .. (ep ~= 0 and ((ep > 0 and "+" or "") .. ep .. " EP ") or "") .. (gp ~= 0 and ((gp > 0 and "+" or "") .. gp .. " GP ") or "") .. why)
end

-- The permanent record (Records.lua): every change, with what it was before and after. e1, g1: before.
local function Keep(main, e1, g1, why)
  local s = Standing(main)
  local e2, g2 = s.ep or 0, s.gp or R.RULES.baseGP
  if ns.Records and (e1 ~= e2 or g1 ~= g2) then
    ns.Records.Note("points", main, { ep = e2 - e1, gp = g2 - g1, e1 = e1, e2 = e2, g1 = g1, g2 = g2, why = why })
  end
end

-- Nobody gives points to themselves, on any of their characters. Returns why not, or nil when it's fine.
function R.CantAdjust(who, ep, gp)
  if not ns.MayRun() then return ns.Trust.WHO end
  if ns.SamePlayer(who, ns.Me()) or (ns.Profile.IsMine and ns.Profile.IsMine(who)) then
    if (ep or 0) > 0 or (gp or 0) < 0 then return "Nobody gives points to themselves. Ask another Captain or the Raid Leader." end
  end
end
function R.Adjust(who, ep, gp, why)
  local no = R.CantAdjust(who, ep, gp)
  if no then ns.Print(no); return false end
  local s = Standing(Main(who))
  local e1, g1 = s.ep or 0, s.gp or R.RULES.baseGP
  s.ep = math.max(0, (s.ep or 0) + (ep or 0))
  s.gp = math.max(R.RULES.baseGP, (s.gp or R.RULES.baseGP) + (gp or 0))
  Log(Main(who), ep or 0, gp or 0, why or "adjustment")
  Keep(Main(who), e1, g1, "by hand: " .. (why or "adjustment"))
  R.Changed()
  return true
end

---------------------------------------------------------------------------
-- The raid group
---------------------------------------------------------------------------
local function GroupNames()
  local out = {}
  if IsInRaid and IsInRaid() then
    for i = 1, (GetNumGroupMembers() or 0) do
      local name, _, _, _, _, class, _, online = GetRaidRosterInfo(i)
      if name then out[#out + 1] = { name = ns.Guildie("raid" .. i) or ns.UnitFull("raid" .. i) or ns.Short(name), class = class, online = online } end
    end
  else
    out[#out + 1] = { name = ns.Me() }
    for i = 1, 4 do local u = "party" .. i; if UnitExists(u) then out[#out + 1] = { name = ns.Guildie(u) or ns.UnitFull(u) or ns.Short(UnitName(u)) or "?", online = not UnitIsConnected or UnitIsConnected(u) and true or false } end end
  end
  return out
end

-- The game gives first names in the raid list; the guild roster has full names.
local function FullName(first)
  if ns.db.members[first] then return first end
  for i = 1, (GetNumGuildMembers() or 0) do
    local n = ns.Short((GetGuildRosterInfo(i)))
    if n == first or (n and n:sub(1, #first + 1) == first .. " ") then return n end
  end
  return first
end
local function InGuild(name)
  for i = 1, (GetNumGuildMembers() or 0) do if ns.Short((GetGuildRosterInfo(i))) == name then return true end end
  return false
end

function R.Current() return DB().current end

local function DefaultSpec(class)
  class = class and class:upper()
  if class == "MAGE" or class == "WARLOCK" then return "caster" end
  if class == "HUNTER" then return "hunter" end
  if class == "ROGUE" or class == "WARRIOR" then return "melee" end
  return "healer"
end

-- Class from the member's own add-on data, else the guild roster, else the raid list.
local function ClassOf(name)
  local r = ns.db.members[name]
  if r and r.class then return r.class end
  for i = 1, (GetNumGuildMembers() or 0) do
    local n, _, _, _, class, _, _, _, _, _, file = GetGuildRosterInfo(i)
    if ns.Short(n) == name then return file or class end
  end
  for i = 1, (GetNumGroupMembers() or 0) do
    local n, _, _, _, class, file = GetRaidRosterInfo(i)
    if n and (ns.Short(n) == name or name:sub(1, #ns.Short(n) + 1) == ns.Short(n) .. " ") then return file or class end
  end
end
R.ClassOf = ClassOf

function R.Spec(name)
  local d = DB()
  if d.specs[name] then return d.specs[name] end
  return DefaultSpec(ClassOf(name))
end

-- Tonight's role: set by the raid leader (main tank, tank, healer), otherwise the main spec.
function R.Role(name)
  local c = R.Current()
  return (c and c.roles[name]) or R.Spec(name)
end

-- 1.30.0: a quick disconnect is fine. Gone for more than 10 minutes isn't being there, the same as in the written rules.
local function Away(c, m, full)
  c.off = c.off or {}
  if m.online ~= false then c.off[full] = nil; return false end
  c.off[full] = c.off[full] or time()
  return time() - c.off[full] > R.RULES.away
end
local function Present(c)
  local list = {}
  for _, m in ipairs(GroupNames()) do
    local n = FullName(m.name)
    if not Away(c, m, n) then list[n] = true end
  end
  for n in pairs(c.standby) do list[n] = true end
  for n in pairs(c.swapped) do list[n] = true end
  return list
end

local function Award(c, name, ep, why)
  if not InGuild(name) then return end   -- fill-ins from outside the guild don't earn EP
  c.ep[name] = (c.ep[name] or 0) + ep
  c.why[name] = c.why[name] or {}
  table.insert(c.why[name], why .. " " .. ep)
end

---------------------------------------------------------------------------
-- Starting, tracking and ending a raid
---------------------------------------------------------------------------
function R.Start()
  local d = DB()
  if d.current then return end
  if not ns.MayRun() then ns.Print("The raid is tracked by a Captain or the Raid Leader."); return end
  R.DecayIfDue()
  local name = GetInstanceInfo and select(1, GetInstanceInfo()) or "Raid"
  d.current = {
    id = time(), instance = name, started = time(), by = ns.Me(),
    roles = {}, status = {}, standby = {}, swapped = {}, joined = {}, left = {}, onTime = {},
    ep = {}, why = {}, bosses = {}, loot = {}, itemsTonight = {}, progression = false, progStart = {}, firstPull = nil,
  }
  for _, m in ipairs(GroupNames()) do d.current.joined[FullName(m.name)] = time() end
  ns.Log("raid", "raid started: " .. name)
  R.Changed()
end

-- The on-time check: everyone in the group at the cutoff (5:50 PM by default) is on time.
local function CheckCutoff(c)
  if c.cutoffDone then return end
  local h, m = R.RULES.cutoff:match("(%d+):(%d+)")
  local east = ns.Eastern()                                  -- 1.30.0: it went by the raid leader's own time zone
  local now = east.h * 60 + east.m
  if now >= tonumber(h) * 60 + tonumber(m) then
    c.cutoffDone = true
    for _, mm in ipairs(GroupNames()) do local n = FullName(mm.name); if not Away(c, mm, n) then c.onTime[n] = true end end
    for n in pairs(c.standby) do c.onTime[n] = true end
    ns.Log("raid", "on-time check done")
  end
end

local function RosterChanged()
  local c = R.Current()
  if not c then return end
  local now = {}
  for _, m in ipairs(GroupNames()) do
    local n = FullName(m.name); now[n] = true
    Away(c, m, n)
    if not c.joined[n] then
      c.joined[n] = time()
      -- Joined after the cutoff: late, without notice unless an officer marks it "warned".
      if c.cutoffDone and not c.onTime[n] and not c.status[n] then
        local told = DB().lateNotes and DB().lateNotes[n] == ns.Eastern().day
        c.status[n] = told and "warned" or "late"
      end
    end
    c.left[n] = nil
  end
  for n in pairs(c.joined) do if not now[n] and not c.left[n] and not c.swapped[n] then c.left[n] = time() end end
end

function R.OnPull(encounterID, bossName)
  local c = R.Current()
  if not c then return end
  CheckCutoff(c)
  if not c.firstPull then
    c.firstPull = time()
    for n in pairs(c.onTime) do Award(c, n, R.RULES.onTime, "on time") end
  end
  local d = DB()
  if c.progression and bossName and not d.killedEver[bossName] and not c.progStart[bossName] then c.progStart[bossName] = time() end
  ns.Log("raid", "pull: " .. tostring(bossName))
end

function R.OnKill(encounterID, bossName)
  local c = R.Current()
  if not c then return end
  local ep = R.RULES.bossEP[c.instance] or R.RULES.defaultBossEP
  local who = {}
  for n in pairs(Present(c)) do Award(c, n, ep, bossName or "boss"); who[#who + 1] = n end
  table.insert(c.bosses, { name = bossName, at = time(), ep = ep, who = who })
  local d = DB()
  if c.progStart[bossName] then
    local hours = math.floor((time() - c.progStart[bossName]) / 3600)
    if hours > 0 then for n in pairs(Present(c)) do Award(c, n, hours * R.RULES.progPerHour, "progression on " .. bossName) end end
    c.progStart[bossName] = nil
  end
  d.killedEver[bossName or "?"] = true
  ns.Log("raid", "kill: " .. tostring(bossName) .. " +" .. ep .. " EP to " .. #who)
  R.Changed()
end

-- What someone has tonight so far, with the tank/healer bonus.
function R.TonightEP(name)
  local c = R.Current()
  if not c then return 0 end
  local ep = c.ep[name] or 0
  local role = c.roles[name]
  if role == "mt" or role == "tank" or role == "healer" then ep = math.ceil(ep * (1 + R.RULES.roleBonus)) end
  return ep
end

-- Live priority during the raid: standings plus tonight's EP.
function R.Priority(name)
  local s = DB().standings[Main(name)] or { ep = 0, gp = R.RULES.baseGP }
  local ep = (s.ep or 0) + R.TonightEP(name)
  return ep / math.max(1, s.gp or R.RULES.baseGP), ep, s.gp
end

function R.End()
  local d, c = DB(), DB().current
  if not c then return end
  for n in pairs(Present(c)) do Award(c, n, R.RULES.stayed, "stayed to the end") end
  -- Progression time still running at the end of the night counts too.
  for boss, started in pairs(c.progStart) do
    local hours = math.floor((time() - started) / 3600)
    if hours > 0 then for n in pairs(Present(c)) do Award(c, n, hours * R.RULES.progPerHour, "progression on " .. boss) end end
  end
  local summary = { id = c.id, instance = c.instance, started = c.started, ended = time(), bosses = {}, loot = c.loot, people = {} }
  for _, b in ipairs(c.bosses) do summary.bosses[#summary.bosses + 1] = b.name end
  local everyone = {}
  for n in pairs(c.ep) do everyone[n] = true end
  for n in pairs(c.status) do everyone[n] = true end
  for n in pairs(everyone) do
    if InGuild(n) then
      local ep = R.TonightEP(n)
      local why = c.why[n] and table.concat(c.why[n], ", ") or ""
      if c.status[n] == "late" then ep = ep - R.RULES.latePenalty; why = why .. ", late without notice -" .. R.RULES.latePenalty end
      if c.status[n] == "noshow" then ep = ep - R.RULES.noShowPenalty; why = "no-show -" .. R.RULES.noShowPenalty end
      local s = Standing(Main(n))
      local before = s.ep or 0
      s.ep = math.max(0, before + ep)
      Log(Main(n), s.ep - before, 0, c.instance .. " " .. date("%m/%d", c.started) .. ": " .. why)
      Keep(Main(n), before, s.gp or R.RULES.baseGP, c.instance .. ": " .. why)
      summary.people[#summary.people + 1] = { name = n, ep = s.ep - before, status = c.status[n] }
    end
  end
  table.insert(d.history, 1, summary)
  while #d.history > 60 do table.remove(d.history) end
  d.current = nil
  ns.Log("raid", "raid ended: " .. summary.instance)
  R.Changed()
  R.Broadcast()
end

---------------------------------------------------------------------------
-- Weekly decay: every Tuesday, EP and GP down 10%, GP never below the base
---------------------------------------------------------------------------
-- 1.30.0: Tuesday in Eastern time by the game's clock, and only ever forward, so it can't come off twice when officers
-- live in different time zones.
local function LastTuesday() return ns.Eastern().tuesday end
function R.DecayDue() local l = DB().lastDecay; return l == nil or l < LastTuesday() end
function R.DecayIfDue()
  local d = DB()
  if not R.DecayDue() then return false end
  for main, s in pairs(d.standings) do
    s.ep = math.floor((s.ep or 0) * (1 - R.RULES.decay) + 0.5)
    s.gp = math.max(R.RULES.baseGP, math.floor((s.gp or R.RULES.baseGP) * (1 - R.RULES.decay) + 0.5))
  end
  d.lastDecay = LastTuesday()
  Log("everyone", 0, 0, "weekly decay (" .. d.lastDecay .. ")")
  if ns.Records and next(d.standings) then
    ns.Records.Note("decay", "Last Watch", { why = "weekly, " .. math.floor(R.RULES.decay * 100 + 0.5) .. "% off everyone's points (" .. d.lastDecay .. ")" })
  end
  R.Changed()
  return true
end

---------------------------------------------------------------------------
-- Item prices and first call
---------------------------------------------------------------------------
local function ItemBits(link)
  local id, equipLoc, classID, subID
  if C_Item and C_Item.GetItemInfoInstant then
    local i, _, _, loc, _, c, sc = C_Item.GetItemInfoInstant(link); id, equipLoc, classID, subID = i, loc, c, sc
  elseif GetItemInfoInstant then
    local i, _, _, loc, _, c, sc = GetItemInfoInstant(link); id, equipLoc, classID, subID = i, loc, c, sc
  end
  local name, quality = ns.ItemInfo(link)
  return id, equipLoc, classID, subID, name, quality
end

-- Price for a main spec bid. Returns nil when it has to be priced by hand (tokens, quest items).
function R.Price(link, bidder, offhand)
  local _, loc, classID, subID, _, quality = ItemBits(link)
  if quality and quality >= 5 then return 300 end
  if loc == "INVTYPE_RANGED" then return (R.Spec(bidder or "") == "hunter") and 150 or 60 end
  if loc == "INVTYPE_RANGEDRIGHT" then
    if classID == 2 and subID == 19 then return 60 end               -- wands
    return (R.Spec(bidder or "") == "hunter") and 150 or 60          -- guns and crossbows
  end
  if loc == "INVTYPE_WEAPON" and offhand then return 70 end
  return SLOT_GP[loc or ""]
end

function R.Cost(link, bidder, bid)
  if bid == "alt" or bid == "greed" then return 0 end
  if not InGuild(bidder) then return 0 end
  local p = R.Price(link, bidder, bid == "msoh")
  if not p then return nil end
  if bid == "os" then return math.ceil(p / 4) end
  return p
end

-- Read the item's tooltip and guess which first-call row it belongs to. The loot master can change it.
local function TooltipText(link)
  local lines = {}
  if C_TooltipInfo and C_TooltipInfo.GetHyperlink then
    local data = C_TooltipInfo.GetHyperlink(link)
    for _, l in ipairs((data and data.lines) or {}) do if l.leftText then lines[#lines + 1] = l.leftText end end
  else
    R.scanTip = R.scanTip or CreateFrame("GameTooltip", "LastWatchScanTip", nil, "GameTooltipTemplate")
    R.scanTip:SetOwner(UIParent, "ANCHOR_NONE"); R.scanTip:ClearLines(); R.scanTip:SetHyperlink(link)
    for i = 1, R.scanTip:NumLines() do local fs = _G["LastWatchScanTipTextLeft" .. i]; if fs and fs:GetText() then lines[#lines + 1] = fs:GetText() end end
  end
  return table.concat(lines, "\n"):lower()
end

function R.GuessRow(link)
  local _, loc, classID, subID = ItemBits(link)
  local ok, t = pcall(TooltipText, link)
  t = ok and t or ""
  if loc == "INVTYPE_SHIELD" or t:find("defense") or t:find("block") or t:find("dodge") or t:find("parry") then return "tank" end
  local heal = t:find("healing") and not t:find("damage and healing")
  local sp = t:find("damage and healing") or t:find("spell power")
  local mp5 = t:find("mana per 5") or t:find("mana every 5")
  local shit = t:find("hit with spells") or t:find("spell hit") or t:find("critical strike with spells") or t:find("spell critical")
  local sdmg = t:find("damage done by") and t:find("spells") and not t:find("healing")
  if heal and not sp then return "heal" end
  if sp and mp5 then return "healmp5" end
  if sp and shit then return "caster" end
  if sp then return "shared" end
  if sdmg then return "spelldmg" end
  if (loc == "INVTYPE_RANGED" and classID == 2 and (subID == 2 or subID == 3 or subID == 18)) or (loc == "INVTYPE_RANGEDRIGHT" and subID ~= 19) then return "ranged" end
  if t:find("agility") or t:find("strength") or t:find("attack power") or t:find("chance to hit") or t:find("critical strike") then return "physical" end
  return "open"
end

---------------------------------------------------------------------------
-- Bidding: one item at a time
---------------------------------------------------------------------------
local BIDS = { ["ms"] = "ms", ["ms oh"] = "msoh", ["msoh"] = "msoh", ["os"] = "os", ["alt"] = "alt" }
R.BID_LABEL = { ms = "MS", msoh = "MS OH", os = "OS", alt = "ALT" }

local function RaidSay(text)
  local chan = (IsInRaid and IsInRaid()) and "RAID" or "PARTY"
  local ok = ns.Chat(text, chan)
  ns.Log("raid", (ok and "said in raid: " or "couldn't say in raid: ") .. text)
end
R.Say = RaidSay

function R.OpenBid(link, rowKey)
  local c = R.Current()
  if not c or R.bid then return end
  R.bid = { link = link, row = rowKey or R.GuessRow(link), bids = {}, ends = GetTime() + R.RULES.bidSeconds }
  local row = ROW[R.bid.row]
  RaidSay(link .. "  " .. row.label .. ". Bid MS, MS OH, OS or ALT in raid chat. " .. R.RULES.bidSeconds .. " seconds.")
  ns.Comm.Send("B", link .. "\t" .. R.bid.row, (IsInRaid and IsInRaid()) and "RAID" or "PARTY")   -- add-on users get bid buttons
  ns.After(R.RULES.bidSeconds, function() if R.bid then R.CloseBid() end end)
  if ns.RefreshWindow then ns.RefreshWindow() end
end

function R.AddBid(name, kind)
  if not R.bid or not kind then return end
  R.bid.bids[FullName(name)] = kind
  ns.Log("raid", "bid: " .. name .. " " .. kind)
  if ns.RefreshWindow then ns.RefreshWindow() end
end

-- Tie-breakers, in order: main tank on tank gear, priority, EP, fewer items tonight, more raids lately, longest in guild.
local function RaidsLately(name)
  local n, cutoff = 0, time() - 28 * 86400
  for _, h in ipairs(DB().history) do
    if h.started >= cutoff then for _, p in ipairs(h.people) do if p.name == name then n = n + 1; break end end end
  end
  return n
end
local function Joined(name)
  local day = ns.db.announceMem and ns.db.announceMem.firstSeen and ns.db.announceMem.firstSeen[name]
  return day or "9999"
end
local function Better(a, b, row)
  local c = R.Current()
  if row == "tank" then
    local am, bm = c.roles[a] == "mt", c.roles[b] == "mt"
    if am ~= bm then return am end
  end
  local pa, ea = R.Priority(a)
  local pb, eb = R.Priority(b)
  if math.abs(pa - pb) > 1e-9 then return pa > pb end
  if ea ~= eb then return ea > eb end
  local ia, ib = c.itemsTonight[a] or 0, c.itemsTonight[b] or 0
  if ia ~= ib then return ia < ib end
  local ra, rb = RaidsLately(a), RaidsLately(b)
  if ra ~= rb then return ra > rb end
  local ja, jb = Joined(a), Joined(b)
  if ja ~= jb then return ja < jb end
  return a < b
end

-- Works out the winner by the written rules. Returns name, bid kind, or nil and what happens next.
function R.Winner(b)
  b = b or R.bid
  if not b then return nil end
  local row = ROW[b.row] or ROW.open
  -- The written rules: one main per person, and alts roll once every main has passed.
  local bids = {}
  for name, kind in pairs(b.bids) do bids[name] = ns.ClaimedMain(name, true) and "alt" or kind end
  b = { row = b.row, bids = bids }
  local function Best(list) table.sort(list, function(x, y) return Better(x, y, b.row) end); return list[1] end
  for _, group in ipairs(row.groups) do
    local inGroup = {}
    for _, g in ipairs(group) do inGroup[g] = true end
    local ms = {}
    for name, kind in pairs(b.bids) do
      if (kind == "ms" or kind == "msoh") and InGuild(name) then
        local role = R.Role(name)
        if inGroup[role] or (inGroup.tank and role == "mt") then ms[#ms + 1] = name end
      end
    end
    if #ms > 0 then local w = Best(ms); return w, b.bids[w] end
  end
  local os = {}
  for name, kind in pairs(b.bids) do if kind == "os" and InGuild(name) then os[#os + 1] = name end end
  if #os > 0 then local w = Best(os); return w, "os" end
  for name, kind in pairs(b.bids) do if not InGuild(name) then return nil, "Fill-ins roll for it" end end
  for name, kind in pairs(b.bids) do if kind == "alt" then return nil, "Alts roll for it" end end
  return nil, "Anyone can roll. If nobody wants it, it gets disenchanted for the guild bank"
end

function R.CloseBid()
  if not R.bid then return end
  R.bid.closed = true
  local w, kind = R.Winner()
  if w then
    local cost = R.Cost(R.bid.link, w, kind)
    R.bid.winner, R.bid.kind, R.bid.cost = w, kind, cost
    RaidSay(R.bid.link .. " goes to " .. w:match("^(%S+)") .. " (" .. R.BID_LABEL[kind] .. ", " .. (cost and (cost .. " GP") or "price set by the loot master") .. ").")
  else
    R.bid.next = kind
    RaidSay(R.bid.link .. ": no main or off spec bids. " .. tostring(kind) .. ".")
  end
  if ns.RefreshWindow then ns.RefreshWindow() end
end

-- Charges the winner and records the item. The loot master confirms with the Award button.
function R.Award(winner, kind, cost, link)
  local c = R.Current()
  link = link or (R.bid and R.bid.link)
  if not c or not winner or not link then return end
  cost = cost or 0
  local s = Standing(Main(winner))
  local e1, g1 = s.ep or 0, s.gp or R.RULES.baseGP
  s.gp = g1 + cost
  s.items = (s.items or 0) + 1
  c.itemsTonight[winner] = (c.itemsTonight[winner] or 0) + 1
  local name = ns.ItemInfo(link) or link
  table.insert(c.loot, { item = ns.Clean(name), id = tonumber(tostring(link):match("item:(%d+)")), winner = winner, bid = kind, gp = cost, at = time() })
  Log(Main(winner), 0, cost, "won " .. ns.Clean(name) .. " (" .. (R.BID_LABEL[kind] or kind or "?") .. ")")
  local why = (winner ~= Main(winner) and (winner .. " ") or "") .. "won " .. ns.Clean(name) .. " (" .. (R.BID_LABEL[kind] or kind or "?") .. ")"
  if cost ~= 0 then Keep(Main(winner), e1, g1, why)
  elseif ns.Records then ns.Records.Note("points", Main(winner), { ep = 0, gp = 0, e1 = e1, e2 = e1, g1 = g1, g2 = g1, why = why .. ", free" }) end
  R.bid = nil
  R.Changed()
end

function R.CancelBid() R.bid = nil; if ns.RefreshWindow then ns.RefreshWindow() end end

-- Raid chat bids, read only while a bid is open and only for the exact bid words.
local function OnRaidChat(msg, sender)
  if not R.bid or R.bid.closed or type(msg) ~= "string" then return end
  if issecretvalue and (issecretvalue(msg) or issecretvalue(sender)) then R.chatHidden = true; return end
  local kind = BIDS[msg:lower():gsub("^%s+", ""):gsub("%s+$", "")]
  if kind then R.AddBid(ns.Short(sender), kind) end
end
for _, e in ipairs({ "CHAT_MSG_RAID", "CHAT_MSG_RAID_LEADER", "CHAT_MSG_PARTY", "CHAT_MSG_PARTY_LEADER" }) do ns.On(e, OnRaidChat) end

-- Raiders with the add-on: a small bid window when the loot master opens bidding.
ns.Comm.On("B", function(sender, payload)
  if not ns.Comm.InMyGroup(sender) then return end            -- 1.30.0: only from your own group
  local link, row = tostring(payload):match("^(.-)\t(%a+)$")
  if link and ns.ShowBidPopup then ns.ShowBidPopup(link, row, sender) end
end)

---------------------------------------------------------------------------
-- Sharing standings
--   E  full standings to officers (newest revision wins)
--   L  everyone's EP/GP for all add-on users, so raiders see their own points
---------------------------------------------------------------------------
local function Everything(d)
  return ns.Serialize.Encode({ rev = d.rev, by = d.revBy, standings = d.standings, lastDecay = d.lastDecay, killedEver = d.killedEver, specs = d.specs })
end
function R.Changed()
  local d = DB()
  d.rev = d.rev + 1
  d.revBy = ns.Me()
  if ns.RefreshWindow then ns.RefreshWindow() end
  ns.Debounce("raid share", 10, function() if IsInGuild() and ns.MayRun() then ns.Comm.Send("E", Everything(d), "GUILD") end end)
end

-- Points that changed without the permanent record saying why get written down too, by one add-on, a few minutes later.
local function Explained(main, was, now)
  for _, e in pairs(ns.Records.DB()) do
    if e.k == "points" and e.n == main and e.e2 == now.ep and e.g2 == now.gp then return true end
  end
  local ep, gp = was.ep, was.gp                                -- the weekly 10%
  for _ = 1, 8 do
    if ep == now.ep and gp == now.gp then return true end
    ep, gp = math.floor(ep * (1 - R.RULES.decay) + 0.5), math.max(R.RULES.baseGP, math.floor(gp * (1 - R.RULES.decay) + 0.5))
  end
  return false
end
local function CheckChange(old, new, sender)
  if not ns.Records or not ns.IsOfficer() then return end
  ns.After(180, function()
    if ns.Records.Poster() ~= ns.Me() then return end
    local n = 0
    local all = {}
    for m in pairs(old) do all[m] = true end
    for m in pairs(new) do all[m] = true end
    for m in pairs(all) do
      local a, b = old[m] or { ep = 0, gp = R.RULES.baseGP }, new[m] or { ep = 0, gp = R.RULES.baseGP }
      if (a.ep ~= b.ep or a.gp ~= b.gp) and n < 60 and not Explained(m, a, b) then
        n = n + 1
        ns.Records.Note("points", m, { ep = b.ep - a.ep, gp = b.gp - a.gp, e1 = a.ep, e2 = b.ep, g1 = a.gp, g2 = b.gp, by = sender, why = "no reason came with it" })
      end
    end
    if n > 0 then
      ns.Print("|cffd4af37Worth a look:|r " .. n .. (n == 1 and " person's loot points" or " people's loot points") .. " changed without a reason, sent by " .. sender .. ". Officers > Activity has the details.")
      ns.Log("raid", n .. " unexplained point changes from " .. sender)
    end
  end)
end

function R.Broadcast()
  local d, out = DB(), {}
  for main, s in pairs(d.standings) do out[main] = { s.ep or 0, s.gp or 100 } end
  ns.Comm.Send("L", ns.Serialize.Encode({ rev = d.rev, s = out }), "GUILD")
end

ns.Comm.On("E", function(sender, payload)
  if payload:sub(1, 1) == "?" then                             -- "I just logged in and have revision 12": send it when ours is newer
    local theirs = tonumber(payload:sub(2)) or 0
    if ns.MayRun() and ns.IsOfficerName(sender) and DB().rev > theirs and not ns.Comm.TooOften(sender, "E", 3, 300) then
      ns.After(1 + math.random() * 6, function() ns.Comm.Send("E", Everything(DB()), "WHISPER", sender) end)
    end
    return
  end
  if not ns.MayRunName(sender) then return end
  local t = ns.Serialize.Decode(payload)
  local d = DB()
  if type(t) ~= "table" or type(t.rev) ~= "number" or t.rev <= d.rev or t.rev > d.rev + R.RULES.most or t.rev ~= math.floor(t.rev) or type(t.standings) ~= "table" then return end
  if d.current then return end   -- never overwrite a raid in progress on this computer
  local st = {}
  for main, s in pairs(t.standings) do
    if type(main) == "string" and type(s) == "table" and type(s.ep) == "number" and type(s.gp) == "number" then
      st[ns.Clean(main):sub(1, 64)] = { ep = math.min(1e6, math.max(0, s.ep)), gp = math.min(1e6, math.max(R.RULES.baseGP, s.gp)), items = tonumber(s.items) or 0 }
    end
  end
  CheckChange(d.standings, st, sender)
  d.standings, d.rev, d.revBy = st, t.rev, sender
  if type(t.lastDecay) == "string" and t.lastDecay:match("^%d%d%d%d%-%d%d%-%d%d$") and t.lastDecay <= ns.Eastern().day then d.lastDecay = t.lastDecay end
  if type(t.killedEver) == "table" then for k, v in pairs(t.killedEver) do if type(k) == "string" and v then d.killedEver[k] = true end end end
  if type(t.specs) == "table" then for k, v in pairs(t.specs) do if type(k) == "string" and R.SPEC_LABEL[v] then d.specs[k] = v end end end
  ns.Log("raid", "got standings revision " .. t.rev .. " from " .. sender)
  if ns.RefreshWindow then ns.RefreshWindow() end
end)

-- "I'll be late tonight" from a member's Raid tab. Counts the same as the website's running-late button.
-- 1.30.0: notice is due by 5:00 PM Eastern, like the written rules say. After that the button says so instead.
function R.NoticeOpen()
  local e = ns.Eastern()
  local h, m = R.RULES.notice:match("(%d+):(%d+)")
  return e.h * 60 + e.m < tonumber(h) * 60 + tonumber(m), e.day
end
function R.TellLate()
  local open, day = R.NoticeOpen()
  if not open then ns.Print("It's past 5:00 PM Eastern, so it's too late to count as notice. Tell the raid leader in guild chat so nobody waits for you."); return end
  ns.db.lateSent = day
  ns.Comm.Send("T", day, "GUILD")
  ns.Log("raid", "told officers I'll be late")
  if ns.RefreshWindow then ns.RefreshWindow() end
end
ns.Comm.On("T", function(sender, payload)
  local open, day = R.NoticeOpen()
  if type(payload) ~= "string" or not (payload == day or payload == date("%Y-%m-%d")) then return end
  if not open then ns.Log("raid", sender .. " said they'd be late, after 5:00 PM Eastern: not counted as notice"); return end
  local d = DB()
  d.lateNotes = d.lateNotes or {}
  d.lateNotes[sender] = day
  ns.Log("raid", sender .. " says they'll be late tonight")
  if ns.RefreshWindow then ns.RefreshWindow() end
end)

ns.Comm.On("L", function(sender, payload)
  if not ns.MayRunName(sender) then return end
  local t = ns.Serialize.Decode(payload)
  if type(t) ~= "table" or type(t.s) ~= "table" then return end
  local had = ns.db.standingsSeen and ns.db.standingsSeen.rev or 0
  if had > 1e9 then had = 0 end
  if type(t.rev) ~= "number" or t.rev <= had or t.rev > 1e9 then return end
  local out = {}
  for main, v in pairs(t.s) do if type(main) == "string" and type(v) == "table" and type(v[1]) == "number" and type(v[2]) == "number" then out[main] = { v[1], v[2] } end end
  ns.db.standingsSeen = { rev = t.rev or 0, s = out, at = time() }
end)

-- My own points, for the My character tab.
function R.Mine()
  local main = Main(ns.Me())
  local d = DB()
  local s = d.standings[main]
  if s then return s.ep or 0, s.gp or 100 end
  local seen = ns.db.standingsSeen and ns.db.standingsSeen.s and ns.db.standingsSeen.s[main]
  if seen then return seen[1], seen[2] end
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------
ns.On("GROUP_ROSTER_UPDATE", function() ns.Debounce("raid roster", 1, RosterChanged) end)
ns.On("ENCOUNTER_START", function(id, name) ns.Safe("pull", R.OnPull, id, name) end)
ns.On("ENCOUNTER_END", function(id, name, _, _, success) if success == 1 or success == true then ns.Safe("kill", R.OnKill, id, name) end end)
ns.On("PLAYER_ENTERING_WORLD", function()
  ns.After(5, function()
    local _, kind = IsInInstance()
    if kind == "raid" and not R.Current() and ns.MayRun() and IsInRaid() and (UnitIsGroupLeader("player") or UnitIsGroupAssistant("player")) then
      R.Start(); ns.Print("started tracking this raid. Open the Raid tab in the Last Watch window.")
    end
  end)
end)
ns.OnReady(function()
  DB()
  ns.After(45 + math.random() * 10, function() if IsInGuild() and ns.IsOfficer() then ns.Comm.Send("E", "?" .. DB().rev, "GUILD") end end)
  C_Timer.NewTicker(30, ns.Guard("raid cutoff", function() local c = R.Current(); if c then CheckCutoff(c); RosterChanged() end end))
end)
