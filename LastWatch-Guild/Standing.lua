-- Last Watch: faction reputation (1.30.0). Stormwind, Timbermaw Hold, the Argent Dawn and the rest: where you stand with each one,
-- on My character and on your page under Members, and Find anything knows who in the guild has the most with a faction.
-- Read straight from the game. It goes to the guild with the rest of your character, and only counts as news when you reach a new
-- standing or a good bit of time has gone by, so killing things doesn't flood anybody.
local _, ns = ...
local St = {}
ns.Standing = St

local WORDS = { "Hated", "Hostile", "Unfriendly", "Neutral", "Friendly", "Honored", "Revered", "Exalted" }
local COLOR = { "|cffcc2222", "|cffff4444", "|cffee6622", "|cffffff66", "|cff40dd40", "|cff40ddaa", "|cff40ccff", "|cffc080ff" }
-- Asked for by number, so they're read even when their heading is folded up on the game's reputation page.
local ASK = { 72, 47, 69, 54, 76, 530, 81, 68, 529, 576, 609, 59, 270, 749, 910, 21, 470, 369, 577, 589, 349, 87, 909, 730, 890, 509, 809, 70 }
local MAX = 60

local function Num(v, lo, hi) if type(v) == "number" and not (issecretvalue and issecretvalue(v)) and v >= lo and v <= hi then return math.floor(v) end end
local function Fact(name, standing, low, high, value)
  if type(name) ~= "string" or (issecretvalue and issecretvalue(name)) then return nil end
  standing, value, low, high = Num(standing, 1, 8), Num(value, -100000, 1000000), Num(low, -100000, 1000000), Num(high, -100000, 1000000)
  if not (standing and value and low and high) then return nil end
  return { n = ns.Line(name):sub(1, 50), s = standing, v = math.max(0, value - low), m = math.max(0, high - low) }
end
local function FromData(d)
  if type(d) ~= "table" or (d.isHeader and not d.isHeaderWithRep) then return nil end
  return d.factionID, Fact(d.name, d.reaction, d.currentReactionThreshold, d.nextReactionThreshold, d.currentStanding), d.currentStanding
end

function St.Read()
  local out, n = {}, 0
  local function Put(id, f, raw, listed)
    if id and f and not out[id] and n < MAX and (listed or (Num(raw, -100000, 1000000) or 0) ~= 0) then out[id] = f; n = n + 1 end
  end
  local R = C_Reputation
  if R and R.GetNumFactions and R.GetFactionDataByIndex then
    for i = 1, math.min(200, R.GetNumFactions() or 0) do
      local ok, d = pcall(R.GetFactionDataByIndex, i)
      if ok then local id, f, raw = FromData(d); Put(id, f, raw, true) end
    end
  elseif GetNumFactions and GetFactionInfo then
    for i = 1, math.min(200, GetNumFactions() or 0) do
      local name, _, standing, low, high, value, _, _, header, _, hasRep, _, _, id = GetFactionInfo(i)
      if not header or hasRep then Put(id, Fact(name, standing, low, high, value), value, true) end
    end
  end
  if R and R.GetFactionDataByID then
    for _, id in ipairs(ASK) do
      local ok, d = pcall(R.GetFactionDataByID, id)
      if ok then local _, f, raw = FromData(d); Put(id, f, raw) end
    end
  end
  return out, n
end

-- What comes in from other people's add-ons.
function St.Clean(t)
  if type(t) ~= "table" then return nil end
  local out, n = {}, 0
  for id, f in pairs(t) do
    if n >= MAX then break end
    if Num(id, 1, 1000000) and type(f) == "table" and type(f.n) == "string" and Num(f.s, 1, 8) then
      out[math.floor(id)] = { n = ns.Line(f.n):sub(1, 50), s = Num(f.s, 1, 8), v = Num(f.v, 0, 1000000) or 0, m = Num(f.m, 0, 1000000) or 0 }; n = n + 1
    end
  end
  return n > 0 and out or nil
end

function St.Say(f) return COLOR[f.s] .. WORDS[f.s] .. "|r" .. ((f.s < 8 and f.m > 0) and ("|cff9d9d9d  " .. f.v .. " / " .. f.m .. "|r") or "") end
-- Best first.
function St.Rows(rep)
  local out = {}
  for id, f in pairs(rep or {}) do if f.s > 1 then out[#out + 1] = { id = id, f = f, label = f.n, value = St.Say(f) } end end
  table.sort(out, function(a, b) if a.f.s ~= b.f.s then return a.f.s > b.f.s end if a.f.v ~= b.f.v then return a.f.v > b.f.v end return a.label < b.label end)
  return out
end

function St.Of(name) return name == ns.Me() and St.live or (ns.db.members[name] or {}).rep end

-- For Milestones: every faction somebody in the guild has got somewhere with, and who's furthest along with one.
local function Everyone()
  local out = {}
  for name in pairs(ns.db.members) do if (name == ns.Me() or ns.Sync.InGuild(name)) and St.Of(name) then out[name] = St.Of(name) end end
  return out
end
function St.Factions()
  local by, exalted = {}, 0
  for _, rep in pairs(Everyone()) do
    for id, f in pairs(rep) do
      if f.s >= 4 and (f.s > 4 or f.v > 0) then
        local b = by[id] or { id = id, label = f.n, best = f, n = 0 }
        by[id] = b
        if f.s > b.best.s or f.s == b.best.s and f.v > b.best.v then b.best = f end
        if f.s == 8 then b.n = b.n + 1; exalted = exalted + 1 end
      end
    end
  end
  local l = {}
  for _, b in pairs(by) do l[#l + 1] = b end
  table.sort(l, function(a, b) if a.n ~= b.n then return a.n > b.n end if a.best.s ~= b.best.s then return a.best.s > b.best.s end if a.best.v ~= b.best.v then return a.best.v > b.best.v end return a.label < b.label end)
  return l, exalted
end
-- All the points someone has with everybody put together, counted up from Neutral, and the guild's total.
local FLOOR = { [4] = 0, [5] = 3000, [6] = 9000, [7] = 21000, [8] = 42000 }
function St.Points(rep)
  local n = 0
  for _, f in pairs(rep or {}) do if FLOOR[f.s] then n = n + FLOOR[f.s] + f.v end end
  return n
end
function St.Total()
  local l, total = {}, 0
  for name, rep in pairs(Everyone()) do
    local n = St.Points(rep)
    if n > 0 then l[#l + 1] = { name = name, n = n, class = (ns.db.members[name] or {}).class }; total = total + n end
  end
  table.sort(l, function(a, b) if a.n ~= b.n then return a.n > b.n end return a.name < b.name end)
  local place = 0
  for i, e in ipairs(l) do if i == 1 or e.n ~= l[i - 1].n then place = i end e.place = place end
  return l, total
end
function St.Board(id)
  local l = {}
  for name, rep in pairs(Everyone()) do
    local f = rep[id]
    if f and f.s > 1 then l[#l + 1] = { name = name, n = f.s * 1000000 + f.v, f = f, class = (ns.db.members[name] or {}).class } end
  end
  table.sort(l, function(a, b) if a.n ~= b.n then return a.n > b.n end return a.name < b.name end)
  local place = 0
  for i, e in ipairs(l) do if i == 1 or e.n ~= l[i - 1].n then place = i end e.place = place end
  return l
end
St.WORDS = WORDS

local toldAt = 0
function St.Update()
  local now, n = St.Read()
  if n == 0 then return end
  local r = ns.Profile.Mine()
  local old, news = r.rep or {}, r.rep == nil
  for id, f in pairs(now) do
    if not old[id] or old[id].s ~= f.s then news = true
    elseif old[id].v ~= f.v and time() - toldAt > 900 then news = true end
  end
  St.live = now                                 -- mine, up to the minute; the guild's copy only changes when there's news
  if news then
    ns.Profile.Touch()                          -- settle whatever else changed first, so this counts as news of its own
    r.rep = now
    toldAt = time()
    ns.Profile.Touch()
    ns.Log("standing", n .. " factions read")
  end
  if ns.RefreshWindow then ns.RefreshWindow() end
end
ns.On("UPDATE_FACTION", function() ns.Debounce("standing", 5, St.Update) end)
ns.OnReady(function() ns.After(12, function() ns.Safe("standing", St.Update) end) end)

-- Find anything: "timbermaw" says who has the most with them.
ns.Find.Add("factions", function(words)
  local best = {}
  for name, r in pairs(ns.db.members) do
    if name == ns.Me() or ns.Sync.InGuild(name) then
      for id, f in pairs(St.Of(name) or {}) do
        local b = best[id]
        if not b or f.s > b.f.s or f.s == b.f.s and f.v > b.f.v then best[id] = { f = f, who = name } end
      end
    end
  end
  local mine, out = St.Of(ns.Me()) or {}, {}
  for id, b in pairs(best) do
    local s = ns.Find.Score(b.f.n, words, "reputation faction standing")
    if s then
      local me = mine[id]
      out[#out + 1] = { title = b.f.n, note = (me and ("You: " .. WORDS[me.s] .. ". ") or "") .. "Most in the guild: " .. (b.who == ns.Me() and "you" or b.who) .. ", " .. WORDS[b.f.s],
        icon = "Interface\\Icons\\INV_Misc_Token_ArgentDawn", score = s + 0.3, go = function() ns.Milestones.Open("rep:" .. id) end }
    end
  end
  return out
end)

function St.Status()
  local n = 0
  for _ in pairs(St.Of(ns.Me()) or {}) do n = n + 1 end
  return n .. " factions read"
end
