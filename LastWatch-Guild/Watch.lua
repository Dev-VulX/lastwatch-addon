-- Last Watch: keeping the milestone competition honest. (1.29.0)
-- Everybody's add-on hears everybody's numbers go by. This one remembers what each person had the last time, and when a
-- number goes up more than anybody could manage in the time they've played since, it says so:
--   * "fast"  more than the time they played allows
--   * "clock" more time played than has gone by for real
--   * "file"  their own add-on found the saved numbers different from what it saved at logout
-- What it finds goes on the shared board, with the name of everyone whose add-on saw it. It's a "worth a look", not proof:
-- the numbers stay up, and an officer can say it's fine. Nobody can clear their own.
local _, ns = ...
local GL, Bd = ns.GuildLife, ns.Board
local W = {}
ns.Watch = W

local GOLD, GREY = GL.GOLD, GL.GREY
local DAY, KEEP_DAYS, SHOW_DAYS = 86400, 30, 60
local function Whole(n) return math.floor((n or 0) + 0.5) end

---------------------------------------------------------------------------
-- The numbers people compete on. value(record, stats); most = the most in an hour of play; extra = what can come all at once.
---------------------------------------------------------------------------
W.KEYS = {
  hordeSlain = { value = function(_, s) return math.max(0, (s.hk or 0) - (s.hkStart or s.hk or 0)) end, most = 600, extra = 60 },
  mobKills = { value = function(_, s) return s.mobKills or 0 end, most = 1500, extra = 60 },
  quests = { value = function(_, s) return math.max(0, (s.quests or 0) - (s.questsStart or s.quests or 0)) end, most = 90, extra = 45 },
  dungeonBosses = { value = function(_, s) return s.dungeonBosses or 0 end, most = 40, extra = 10 },
  raidBosses = { value = function(_, s) return s.raidBosses or 0 end, most = 30, extra = 10 },
  epicsWon = { value = function(_, s) return s.epicWins or 0 end, most = 10, extra = 6 },
  fish = { value = function(_, s) return s.fish or 0 end, most = 500, extra = 40 },
  miles = { value = function(_, s) local m = 0; for _, v in pairs(s.miles or {}) do m = m + (tonumber(v) or 0) end return m end, most = 130, extra = 15 },
  gold = { value = function(_, s) return (s.gold or 0) / 10000 end, most = 300, extra = 100 },
  deaths = { value = function(_, s) return s.deathsTotal or 0 end, most = 90, extra = 15 },
}
W.NAMES = { hordeSlain = "Horde slain", mobKills = "Monsters slain", quests = "Quests completed", dungeonBosses = "Dungeon bosses",
            raidBosses = "Raid bosses", epicsWon = "Epics won", fish = "Fish caught", miles = "Miles traveled", gold = "Gold looted",
            deaths = "Deaths", played = "Time played" }

function W.Numbers(r)
  local v = {}
  if r and type(r.stats) == "table" then for k, d in pairs(W.KEYS) do v[k] = d.value(r, r.stats) end end
  return v
end

---------------------------------------------------------------------------
-- What doesn't add up between two looks. a, b = { t, p (seconds played with the add-on), v = numbers }. Returns { key, from, to, mins, why }...
---------------------------------------------------------------------------
function W.Judge(a, b, noExtra)
  local out = {}
  if not (a and b and a.p and b.p) or b.p < a.p then return out end       -- an older add-on, or an older save after a crash
  local played, real = b.p - a.p, math.max(0, b.t - a.t)
  if played > real + 1200 then out[1] = { key = "played", from = a.p / 60, to = b.p / 60, mins = real / 60, why = "clock" } end
  for k, d in pairs(W.KEYS) do
    local from, to = a.v[k] or 0, b.v[k] or 0
    if to - from > (noExtra and 1 or d.extra) + d.most * played / 3600 then
      out[#out + 1] = { key = k, from = from, to = to, mins = played / 60, why = noExtra and "file" or "fast" }
    end
  end
  table.sort(out, function(x, y) return x.key < y.key end)
  return out
end

---------------------------------------------------------------------------
-- The shared list
---------------------------------------------------------------------------
function W.Solid(o)
  if o.why == "file" or (o.saw or {})[ns.Me()] then return true end
  local n = 0
  for name in pairs(o.saw or {}) do n = n + (ns.IsOfficerName(name) and 2 or 1) end
  return n >= 2
end
local function Id(o) return "o#" .. o.who .. "#" .. o.key .. "#" .. o.to end
Bd.Define("oddity", {
  fields = { who = { "s", 40 }, key = { "s", 20 }, from = { "n", 0, 1e12 }, to = { "n", 0, 1e12 }, mins = { "n", 0, 1e9 },
             at = { "n", 0, 4102444800 }, why = { "s", 8 }, saw = { "map", 60, 4 } },
  may = function(new, old, who)
    if new.gone then return old ~= nil and Bd.IsOfficerName(who) and who ~= old.who end      -- nobody clears their own
    if not (new.who and new.to and W.NAMES[new.key or ""] and new.id == Id(new)) then return false end
    if not old then
      if (new.why == "file") ~= (new.who == who) then return false end                        -- only your own add-on reads your file
      for name in pairs(new.saw or {}) do if name ~= who then return false end end
      return true
    end
    return who ~= old.who and Bd.SameExcept(new, old, "saw", who)
  end,
  merge = "saw",
  keepDays = SHOW_DAYS,
  expire = function(o) return time() - (o.at or 0) > SHOW_DAYS * DAY end,
  onChange = function(o, old)
    -- 1.30.0: one add-on on its own proves nothing, so it takes two (or your own) before it's worth anybody's time.
    if not o.gone and W.Solid(o) and not (old and W.Solid(old)) and ns.IsOfficer() and o.who ~= ns.Me() then
      ns.Print(GOLD .. "Worth a look:|r " .. o.who .. ", " .. W.Say(o) .. " Guild life > Milestones.")
    end
  end,
})

local function Commas(n)
  local s = tostring(Whole(n))
  while true do local k; s, k = s:gsub("^(%d+)(%d%d%d)", "%1,%2"); if k == 0 then break end end
  return s
end
W.Commas = Commas
local function Mins(m)
  m = Whole(m)
  if m < 1 then return "no time at all" end
  if m < 120 then return m .. (m == 1 and " minute" or " minutes") end
  return Whole(m / 60) .. " hours"
end
function W.Say(o)
  if o.why == "clock" then return "time played went up by " .. Mins((o.to or 0) - (o.from or 0)) .. " in " .. Mins(o.mins) .. "." end
  local what = W.NAMES[o.key] .. " went from " .. Commas(o.from) .. " to " .. Commas(o.to)
  if o.why == "file" then return what .. " while they were logged out." end
  return what .. " in " .. Mins(o.mins) .. " of play."
end

local function Report(who, x)
  local o = { who = who, key = x.key, from = Whole(x.from), to = Whole(x.to), mins = Whole(x.mins), at = time(), why = x.why }
  local id = Id(o)
  ns.Log("watch", who .. ": " .. W.Say(o))
  -- Everybody notices at the same moment, so wait a little, and add our name if somebody was quicker.
  ns.After(x.why == "file" and 30 or 3 + math.random() * 40, function()
    local all = ns.db.board and ns.db.board.oddity or {}
    local cur = all[id]
    if cur and (cur.gone or (cur.saw or {})[ns.Me()]) then return end
    if cur then
      local saw = {}
      for k, v in pairs(cur.saw or {}) do saw[k] = v end
      saw[ns.Me()] = "1"
      Bd.Write("oddity", id, { saw = saw })
    else
      o.saw = { [ns.Me()] = "1" }
      Bd.Write("oddity", id, o)
    end
  end)
end

-- Everything still open for one person, newest first; key = only that number (and the clock, which counts for all of them).
function W.About(who, key)
  local l = {}
  for _, o in ipairs(Bd.List("oddity")) do if o.who == who and (not key or o.key == key or o.key == "played") and W.Solid(o) then l[#l + 1] = o end end
  table.sort(l, function(a, b) return (a.at or 0) > (b.at or 0) end)
  return l
end
function W.Fine(who)
  for _, o in ipairs(W.About(who)) do
    local ok, why = Bd.Remove("oddity", o.id)
    if not ok then return false, why end
  end
  return true
end

---------------------------------------------------------------------------
-- Watching: called with every record a member's own add-on sends us (Sync.lua)
---------------------------------------------------------------------------
local function DB() ns.db.watch = ns.db.watch or {}; return ns.db.watch end
local function Look(r, t)
  local s = r and r.stats
  if type(s) ~= "table" or not s.addonPlayed then return nil end
  return { t = t or time(), p = Whole(s.addonPlayed), since = s.since, v = W.Numbers(r) }
end
local function Today(t) return math.floor((t or time()) / DAY) end

function W.Saw(who, r)
  local new = Look(r)
  if not new then return end
  local db = DB()
  local w = db[who] or {}
  local was = w.last
  if was and (new.since or 0) > (was.since or 0) + 60 then                 -- started over: from nothing, with the time they've played
    was = { t = new.since, p = 0, v = {} }
    w.days = nil
  end
  if was then for _, x in ipairs(W.Judge(was, new)) do Report(who, x) end end
  for k, v in pairs(new.v) do new.v[k] = v > 0 and Whole(v) or nil end
  w.last = new
  w.days = w.days or {}
  w.days[Today()] = new.v
  for d in pairs(w.days) do if d < Today() - KEEP_DAYS then w.days[d] = nil end end
  db[who] = w
end

-- What this add-on saw them at, newest day first: { day, number }.
function W.Days(who, key, n)
  local l, w = {}, who ~= ns.Me() and DB()[who]
  for d, v in pairs(w and w.days or {}) do l[#l + 1] = { day = d, n = v[key] or 0 } end
  table.sort(l, function(a, b) return a.day > b.day end)
  while #l > (n or 5) do table.remove(l) end
  return l
end

---------------------------------------------------------------------------
-- Your own file: what it said at logout has to be what it says at login
---------------------------------------------------------------------------
local function Sum(look, name)
  local keys, h = {}, 5381
  for k in pairs(look.v) do keys[#keys + 1] = k end
  table.sort(keys)
  local s = name .. "/" .. look.t .. "/" .. look.p
  for _, k in ipairs(keys) do s = s .. "/" .. k .. Whole(look.v[k]) end
  for i = 1, #s do h = (h * 33 + s:byte(i) * (i % 7 + 1)) % 1000000007 end
  return h
end
function W.Seal()
  local r = ns.Profile.Mine()
  local look = Look(r)
  if not look then return end
  for k, v in pairs(look.v) do look.v[k] = Whole(v) end
  look.since, look.h = nil, Sum(look, ns.Me())
  r.stats.seal = look
end
function W.CheckOwn(r, name)
  local seal = r and r.stats and r.stats.seal
  if type(seal) ~= "table" or type(seal.v) ~= "table" or not (seal.t and seal.p and seal.h) then return {} end
  if Sum(seal, name) ~= seal.h then return { { key = "played", from = 0, to = Whole((r.stats.addonPlayed or 0) / 60), mins = 0, why = "file" } } end
  return W.Judge(seal, Look(r), true)
end

ns.On("PLAYER_LOGOUT", function() ns.Safe("seal", W.Seal) end)
ns.OnReady(function()
  -- The game may only know the first name this early, so go by that.
  local first, found = (ns.Me():match("^(%S+)")), {}
  for name, r in pairs(ns.db.members) do
    if type(r.stats) == "table" and r.stats.seal and (name == ns.Me() or name:match("^(%S+)") == first) then
      for _, x in ipairs(W.CheckOwn(r, name)) do found[#found + 1] = x end
      r.stats.seal = nil                                                    -- checked once; saved again at logout
    end
  end
  if #found > 0 then
    ns.Log("watch", #found .. " of your saved numbers changed while you were logged out")
    ns.After(20, function() if ns.InGuild() then for _, x in ipairs(found) do Report(ns.Me(), x) end end end)
  end
  local db = DB()
  for who, w in pairs(db) do if not (w.last and time() - w.last.t < 90 * DAY) then db[who] = nil end end
end)
