-- Last Watch: the game's own lifetime statistics (the Statistics tab of the Achievements window):
-- gold earned and where it came from, gold spent, quests, kills, deaths, professions and the rest.
-- The idea comes from the Forever IRS add-on by wowplayer95 (MIT license); none of its code is used.
-- Instead of a fixed list of statistic numbers, this reads every statistic the game offers, by name,
-- so nothing is guessed and a game patch that adds statistics just shows them.
--
-- Each member's add-on reads only its own character (no inspecting anyone), and the numbers ride along
-- with the rest of the character data to officers' add-ons and on to the website.
-- Saved as s.game = { [statistic id] = number }, money in copper, only the numbers above zero.
-- Names and categories aren't sent: every add-on looks them up from its own game client.

local _, ns = ...
local G = {}
ns.GameStats = G

local MAX_STATS = 500

local function Has()
  return GetStatisticsCategoryList and GetCategoryNumAchievements and GetAchievementInfo and GetStatistic and true or false
end

local function Secret(v) return issecretvalue and issecretvalue(v) end

---------------------------------------------------------------------------
-- Turning what the game shows ("12[gold] 34[silver]", "1,234", "--") into a number
---------------------------------------------------------------------------
local function Plain(v)
  return (v:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("^%s+", ""):gsub("%s+$", ""))
end

-- Returns the number, and true when it's money (in copper). nil when it isn't a number ("--", a name).
function G.Parse(v)
  if type(v) == "number" then return v, false end
  if type(v) ~= "string" or v == "" or Secret(v) then return nil end
  if v:find("|T") then   -- coin icons
    local copper, found = 0, false
    for num, path in v:gmatch("([%d,]+)%s*|T([^|]+)|t") do
      local n = tonumber((num:gsub(",", "")))
      local p = path:lower()
      if n then
        if p:find("gold") then copper = copper + n * 10000; found = true
        elseif p:find("silver") then copper = copper + n * 100; found = true
        elseif p:find("copper") then copper = copper + n; found = true end
      end
    end
    if found then return copper, true end
    return nil
  end
  local t = Plain(v)
  if t:match("^[%d,]+%s*[gsc]") and not t:find("[^%d,%sgsc]") then   -- "12g 34s 5c"
    local function N(x) return tonumber(((x or ""):gsub(",", ""))) or 0 end
    return N(t:match("([%d,]+)%s*g")) * 10000 + N(t:match("([%d,]+)%s*s")) * 100 + N(t:match("([%d,]+)%s*c")), true
  end
  local n = tonumber((t:gsub(",", "")))
  if n then return n, false end
  return nil
end

---------------------------------------------------------------------------
-- The list of statistics this game client has: id -> { name, group, order }
---------------------------------------------------------------------------
local catalog, catalogOrder
function G.Catalog()
  if catalog then return catalog, catalogOrder end
  if not Has() then return {}, {} end
  catalog, catalogOrder = {}, {}
  local cats = GetStatisticsCategoryList() or {}
  local titles = {}
  for _, cat in ipairs(cats) do
    local title, parent = GetCategoryInfo(cat)
    titles[cat] = { title = title, parent = parent }
  end
  local order = 0
  for _, cat in ipairs(cats) do
    local info = titles[cat]
    local group = info.title or "Other"
    local p = info.parent and titles[info.parent]
    if p and p.title then group = p.title .. ": " .. group end
    for i = 1, (GetCategoryNumAchievements(cat) or 0) do
      local id, name = GetAchievementInfo(cat, i)
      if id and name and not catalog[id] then
        order = order + 1
        catalog[id] = { name = ns.Clean(name), group = ns.Clean(group), order = order }
        catalogOrder[#catalogOrder + 1] = id
      end
    end
  end
  ns.Log("gamestats", "the game lists " .. #catalogOrder .. " statistics in " .. #cats .. " categories")
  return catalog, catalogOrder
end

-- What the game calls a statistic (for officers looking at someone else's numbers).
local function Label(id)
  local c = G.Catalog()[id]
  if c then return c.name, c.group end
  if GetAchievementInfo then
    local _, name = GetAchievementInfo(id)
    if type(name) == "string" then return ns.Clean(name), "Other" end
  end
  return "Statistic " .. id, "Other"
end
G.Label = Label

---------------------------------------------------------------------------
-- Reading your own numbers
---------------------------------------------------------------------------
G.status = "not read yet"

function G.Read()
  local r = ns.Profile.Mine()
  r.stats = r.stats or { since = time() }
  local s = r.stats
  if GetMoney then s.wallet = GetMoney() end
  if not Has() then
    G.status = "off: the game doesn't offer its Statistics page to add-ons"
    ns.Log("gamestats", G.status)
    return false
  end
  local _, ids = G.Catalog()
  local game, money, n, unread = {}, {}, 0, 0
  for _, id in ipairs(ids) do
    if n >= MAX_STATS then break end
    local ok, raw = pcall(GetStatistic, id)
    if ok then
      local v, isMoney = G.Parse(raw)
      if v and v > 0 and v < 1e12 then
        game[id] = math.floor(v); n = n + 1
        if isMoney then money[id] = 1 end
      end
    else unread = unread + 1 end
  end
  -- Only mark the data changed when a number actually moved, so nothing is re-sent for nothing.
  local changed = false
  local old = s.game or {}
  for id, v in pairs(game) do if old[id] ~= v then changed = true; break end end
  if not changed then for id in pairs(old) do if game[id] == nil then changed = true; break end end end
  s.game, s.gameMoney, s.gameAt = game, money, time()
  if changed and ns.Stats then ns.Stats.dirty = true end
  G.status = "working: " .. n .. " of " .. #ids .. " statistics have numbers" .. (unread > 0 and (", " .. unread .. " couldn't be read") or "")
  ns.Log("gamestats", G.status)
  return true
end

---------------------------------------------------------------------------
-- Showing them
---------------------------------------------------------------------------
local function Gold(c)
  c = math.floor(c or 0)
  local g, sv, cp = math.floor(c / 10000), math.floor(c % 10000 / 100), c % 100
  if g > 0 then return g .. "g " .. sv .. "s" end
  if sv > 0 then return sv .. "s " .. cp .. "c" end
  return cp .. "c"
end
G.Gold = Gold

local function Commas(n)
  local t = tostring(math.floor(n))
  local out = t:reverse():gsub("(%d%d%d)", "%1,"):reverse()
  return (out:gsub("^,", ""))
end

-- Every statistic with a number, in the game's own order: { group, label, value, n, money }.
function G.All(s)
  local out = {}
  if type(s) ~= "table" or type(s.game) ~= "table" then return out end
  local cat = G.Catalog()
  local money = s.gameMoney or {}
  for id, v in pairs(s.game) do
    if type(id) == "number" and type(v) == "number" then
      local name, group = Label(id)
      local isMoney = money[id] and true or false
      out[#out + 1] = { id = id, group = group, label = name, n = v, money = isMoney,
                        value = isMoney and Gold(v) or Commas(v), order = (cat[id] and cat[id].order) or (100000 + id) }
    end
  end
  table.sort(out, function(a, b) return a.order < b.order end)
  return out
end

-- The gold rows for the Stats list: what you carry, plus every money statistic the game keeps.
function G.GoldRows(s)
  local rows = {}
  if type(s) ~= "table" then return rows end
  if s.wallet and s.wallet > 0 then rows[#rows + 1] = { group = "Gold", label = "Gold carried", value = Gold(s.wallet) } end
  for _, st in ipairs(G.All(s)) do
    if st.money then rows[#rows + 1] = { group = "Gold", label = st.label .. " (lifetime)", value = st.value } end
    if #rows >= 16 then break end
  end
  return rows
end

---------------------------------------------------------------------------
-- When to read: after logging in, every 15 minutes (just before stats are shared), and at logout
---------------------------------------------------------------------------
ns.OnReady(function()
  ns.After(25, function() G.Read() end)
  C_Timer.NewTicker(840, ns.Guard("game stats", function() G.Read() end))
end)
ns.On("PLAYER_LEVEL_UP", function() ns.After(5, G.Read) end)
ns.On("PLAYER_LOGOUT", function() pcall(G.Read) end)
