-- Last Watch: works out whether a line of guild chat is someone asking for a group, and what they need. (1.29.0)
-- Only reads: it's given a line and answers with what it found. Nothing here is saved or sent.
--   RD.Read(text, level) -> nil, or { d = dungeon or nil, needs = { tank = 1, heal = 1, dps = 2 }, more = n, quest = true }
--   RD.Yes(text, seconds) / RD.Done(text): is this line an answer, or the person saying they're sorted?
-- Handles short names (dm, bfd, sfk) and slips of the finger ("deamnines", "tnak", "wanan").
local _, ns = ...
local RD = {}
ns.Reader = RD

-- Every dungeon an Alliance character can walk into on WoW Forever, with its level range there.
-- { name, from, to, size, words that mean it }. "a b" is two words in a row.
RD.DUNGEONS = {
  { "Hall of Thanes", 13, 20, 5, { "thanes", "hot", "hall of thanes" } },
  { "Ruins of Lordaeron", 15, 22, 5, { "lordaeron", "ruins" } },
  { "Wailing Caverns", 15, 24, 5, { "wc", "wailing" } },
  { "The Deadmines", 17, 26, 5, { "dm", "deadmines", "deadmine", "vc", "vancleef", "dead mines" } },
  { "Shadowfang Keep", 20, 30, 5, { "sfk", "shadowfang", "shadow fang" } },
  { "Blackfathom Deeps", 24, 32, 5, { "bfd", "blackfathom", "black fathom" } },
  { "The Stockade", 24, 32, 5, { "stockade", "stockades", "stocks", "stock" } },
  { "Excavation Site", 24, 33, 5, { "excavation", "exc", "wetlands dungeon", "do wetlands", "run wetlands" } },
  { "City of Dalaran", 28, 35, 5, { "dalaran", "dal" } },
  { "Gnomeregan", 29, 38, 5, { "gnomeregan", "gnomer" } },
  { "Razorfen Kraul", 29, 38, 5, { "rfk", "kraul" } },
  { "Scarlet Monastery", 30, 46, 5, { "sm", "scarlet", "monastery", "armory", "cath", "cathedral", "gy", "lib", "library" } },
  { "The Drowned City", 35, 40, 5, { "drowned", "drawned" } },
  { "Razorfen Downs", 37, 46, 5, { "rfd", "razorfen downs" } },
  { "Krol'dok Stronghold", 40, 45, 5, { "kroldok", "krol dok" } },
  { "Uldaman", 41, 51, 5, { "uldaman", "ulda" } },
  { "Zul'Farrak", 44, 54, 5, { "zf", "zulfarrak", "farrak" } },
  { "Maraudon", 46, 55, 5, { "maraudon", "mara" } },
  { "Alcaz Prison", 48, 53, 5, { "alcaz" } },
  { "Sunken Temple", 50, 60, 5, { "sunken", "atal" } },
  { "Blackrock Depths", 52, 60, 5, { "brd", "blackrock depths" } },
  { "Dire Maul", 54, 60, 5, { "dire maul", "diremaul" } },
  { "Lower Blackrock Spire", 55, 60, 5, { "lbrs", "lower blackrock" } },
  { "Blackmaw Hold", 55, 60, 5, { "blackmaw" } },
  { "Scholomance", 58, 60, 5, { "scholo", "scholomance" } },
  { "Stratholme", 58, 60, 5, { "strat", "stratholme" } },
  { "The Shaper's Terrace", 58, 60, 5, { "shapers", "terrace" } },
  { "Upper Blackrock Spire", 59, 60, 10, { "ubrs", "upper blackrock" } },
}
RD.byName = {}
local one, two = {}, {}                -- word -> dungeon, "word word" -> dungeon
for _, d in ipairs(RD.DUNGEONS) do
  RD.byName[d[1]] = d
  for _, w in ipairs(d[5]) do
    if w:find(" ") then two[w] = d else one[w] = d end
  end
end
local three = { ["hall of thanes"] = RD.byName["Hall of Thanes"], ["city of dalaran"] = RD.byName["City of Dalaran"] }

local function Set(s) local t = {}; for w in s:gmatch("%S+") do t[w] = true end; return t end
local ROLE = { tank = "tank", tanks = "tank", tanker = "tank", tanking = "tank", heal = "heal", heals = "heal", healer = "heal", healers = "heal",
  healing = "heal", dps = "dps", deeps = "dps", damage = "dps" }
local GENERIC = Set("dungeon dungeons dung dungs dungeoning elite elites instance instances")
local ANY = Set("anyone anybody any1 someone some1 somebody anyine any")
local NUM = { ["a"] = 1, ["one"] = 1, ["two"] = 2, ["three"] = 3, ["four"] = 4, ["1"] = 1, ["2"] = 2, ["3"] = 3, ["4"] = 4 }
local WANT = Set("wanna want wants wanting up down able free interested trying willing tryna can care")
local DO = Set("help join run group heal tank come do go")
-- Words worth recognizing even when they're misspelled.
local FIX = {}
for w in ("deadmines stockade stockades shadowfang blackfathom wailing gnomeregan excavation uldaman maraudon monastery scarlet dalaran " ..
          "lordaeron stratholme scholomance drowned anyone anybody someone somebody healer healers tank tanks wanna dungeon dungeons looking"):gmatch("%S+") do
  FIX[#FIX + 1] = w
end
local REAL = Set("thanks thank walking waiting waling watching wanting talking taking looting locking booking cooking hooking header heater hearing heard " ..
  "sometime sometimes something stocked done down downed drown want wants wand warning wailed task talk talks scar wander wonder anymore anyway dungeoneer " ..
  "tack leaking linking lookin booming healed helper helpers health dealer drawn driven crowned drowning king making")

-- How many slips between two words (a swapped pair counts as one). Stops caring past `max`.
local function Slips(a, b, max)
  local la, lb = #a, #b
  if math.abs(la - lb) > max then return max + 1 end
  local prev2, prev, cur = nil, {}, {}
  for j = 0, lb do prev[j] = j end
  for i = 1, la do
    cur = { [0] = i }
    local ca = a:byte(i)
    for j = 1, lb do
      local cost = ca == b:byte(j) and 0 or 1
      local v = math.min(prev[j] + 1, cur[j - 1] + 1, prev[j - 1] + cost)
      if i > 1 and j > 1 and ca == b:byte(j - 1) and a:byte(i - 1) == b:byte(j) then v = math.min(v, prev2[j - 2] + 1) end
      cur[j] = v
    end
    prev2, prev = prev, cur
  end
  return prev[lb]
end
local known = {}                       -- word -> what it was fixed to (or itself)
local function Fix(w)
  if known[w] then return known[w] end
  local out = w
  if #w >= 4 and not one[w] and not ROLE[w] and not GENERIC[w] and not ANY[w] and not WANT[w] and not REAL[w] and not w:find("%d") then
    local best, bestN
    for _, f in ipairs(FIX) do
      if f:byte(1) == w:byte(1) then
        local max = #f >= 8 and 2 or 1
        local n = Slips(w, f, max)
        if n <= max and (not best or n < bestN) then best, bestN = f, n end
      end
    end
    -- short words only for swapped letters, or "talk" would turn into "tank"
    if best and #best <= 5 and #w ~= #best then best = nil end
    if best and #best <= 5 then
      local x, y = {}, {}
      for c in w:gmatch(".") do x[#x + 1] = c end
      for c in best:gmatch(".") do y[#y + 1] = c end
      table.sort(x); table.sort(y)
      if table.concat(x) ~= table.concat(y) then best = nil end
    end
    if best then out = best end
  end
  known[w] = out
  return out
end

-- A line of chat as plain words.
function RD.Words(text)
  local s = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|cn.-:", ""):gsub("|r", ""):gsub("|H.-|h", ""):gsub("|h", ""):gsub("|T.-|t", ""):gsub("|A.-|a", "")
  s = s:lower():gsub("['\226\128\153]", ""):gsub("[^%w%?]+", " "):gsub("%?", " ? ")
  local w = {}
  for x in s:gmatch("%S+") do
    local n = x:match("^lf(%d)m?$")
    if n then w[#w + 1] = "lf"; w[#w + 1] = n
    elseif x == "lfm" or x == "lfg" then w[#w + 1] = "lf"
    else w[#w + 1] = Fix(x) end
  end
  -- "any one" -> anyone, "looking for" -> lf
  local o, i = {}, 1
  while i <= #w do
    local a, b = w[i], w[i + 1]
    if a == "any" and (b == "one" or b == "1" or b == "body") then o[#o + 1] = "anyone"; i = i + 2
    elseif (a == "looking" or a == "lookin") and (b == "for" or b == "to") then o[#o + 1] = "lf"; i = i + 2
    elseif a == "trying" and b == "to" and w[i + 2] == "find" then o[#o + 1] = "lf"; i = i + 3
    elseif a == "want" and b == "to" then o[#o + 1] = "wanna"; i = i + 2
    else o[#o + 1] = a; i = i + 1 end
  end
  return o
end

local function DungeonAt(w, i, level)
  local d = three[(w[i] or "") .. " " .. (w[i + 1] or "") .. " " .. (w[i + 2] or "")] or two[(w[i] or "") .. " " .. (w[i + 1] or "")] or one[w[i]]
  -- "dm" is the Deadmines until you've outgrown it by a long way, then Dire Maul.
  if d and w[i] == "dm" and (level or 0) >= 50 then d = RD.byName["Dire Maul"] end
  return d
end

local STOP = {                         -- lines that look like asking but aren't
  "lastwatch%.gg", "%[last watch%]", "recruit", "https?:", "guild runs?%f[%A]", "guild bank", "^%s*%[", "let me know if ya", "what i hear", "poor tank",
  "in guild%f[%A]", "more info%f[%A]", "did someone", "should i dm", "dungeon groups go", "say your level",
}
local function Near(w, i, n, fn) for j = i + 1, math.min(#w, i + n) do if fn(j) then return j end end end

function RD.Read(text, level)
  if type(text) ~= "string" or #text > 220 or #text < 6 then return nil end
  local low = text:lower()
  for _, p in ipairs(STOP) do if low:find(p) then return nil end end
  local w = RD.Words(text)
  local dun, at
  local function What(j) return DungeonAt(w, j, level) ~= nil or GENERIC[w[j]] or (w[j] == "group" and w[j + 1] == "quest") end
  local function Role(j) return ROLE[w[j]] ~= nil and not (w[j] == "deeps" and w[j - 1] == "blackfathom") end
  for j = 1, #w do local d = DungeonAt(w, j, level); if d and not dun then dun, at = d, j end end

  -- "do you need", "if you need", "we need tanks", "everyone needs": talking about it, not asking
  for j = 1, #w do
    if w[j]:find("^needs?$") then
      local a, b, c = w[j - 1], w[j - 2], w[j - 3]
      if a == "you" or a == "ya" or a == "u" or a == "yall" or a == "we" or a == "everyone" or a == "dont" or a == "ever" or a == "they" or a == "guys" or a == "always" or a == "will" then return nil end
      if (b == "you" or b == "we") or (c == "if" and b == "you") then return nil end
      local n = w[j + 1]
      if n == "my" or n == "some" or n == "more" or n == "to" or n == "something" then return nil end
    end
  end

  local ask = false
  for j = 1, #w do
    local x = w[j]
    if ANY[x] or x == "who" then
      if x ~= "any" and Near(w, j, 10, function(k) return What(k) or ((w[k] == "run" or w[k] == "do") and w[k + 1] == "anything") end) then ask = true end
      if x ~= "any" and WANT[w[j + 1]] and Near(w, j, 7, function(k) return DO[w[k]] and w[k] ~= "do" and w[k] ~= "go" end) then ask = true end
      if x == "any" and Near(w, j, 3, Role) then ask = true end
      -- "deadmines anyone?"
      if x ~= "any" and x ~= "who" then
        for k = math.max(1, j - 4), j - 1 do if What(k) then ask = true end end
        if w[j - 1] == "if" then
          for k = math.max(1, j - 14), j - 1 do if What(k) then ask = true end end
          if Near(w, j, 8, function(k) return w[k] == "running" or WANT[w[k]] or w[k]:find("^needs?$") or w[k]:find("^feels?$") end)
            and Near(w, j, 12, function(k) return What(k) or w[k] == "anything" or w[k] == "something" or w[k] == "help" or Role(k) end) then ask = true end
        end
      end
    end
    if x == "need" or x == "needs" or x == "lf" then
      if Near(w, j, 3, Role) then ask = true end
      if x == "lf" and Near(w, j, 6, What) then ask = true end
      if x == "need" and NUM[w[j + 1]] and w[j + 2] == "more" then ask = true end
      if x == "lf" and Near(w, j, 4, function(k) return ANY[w[k]] end) and Near(w, j, 6, function(k) return w[k] == "help" end) then ask = true end
    end
    if x == "help" and (w[j + 1] == "me" or w[j + 1] == "us") and Near(w, j, 7, What) then ask = true end
    if x == "tryna" and DO[w[j + 1]] and Near(w, j, 4, What) then ask = true end
    if (x == "room" or x == "spot" or x == "space") and Near(w, j, 4, What) then ask = true end
  end
  if not ask then return nil end
  -- questions about a place, not for a group
  if low:find("what l[ev]*l") or low:find("how long") or low:find("how do ") or low:find("ever ran") or low:find("ever run") or low:find("ever done")
    or low:find("anyone ran") or low:find("anyone done") or low:find("anyone know") or low:find("anyone else") or low:find("is anyone in ") or low:find("is anyone at ")
    or low:find("anyone more") or low:find("ing gear") or low:find("someone needs") or low:find("somebody needs") then return nil end

  -- What they're short of. "wanna tank" and "healer" both count; "I can heal" is what they bring.
  local needs, more = {}, nil
  for j = 1, #w do
    local r = Role(j) and ROLE[w[j]]
    if r then
      -- "have tank and heals, need two dps": what they have already
      local have = false
      for k = j - 1, math.max(1, j - 5), -1 do
        if w[k] == "need" or w[k] == "needs" or w[k] == "lf" then break end
        if w[k] == "have" or w[k] == "got" then have = w[1] ~= "anyone"; break end
      end
      -- "and can tank/heal": what they bring
      local first = j
      while first > 1 and (ROLE[w[first - 1]] or w[first - 1] == "or" or w[first - 1] == "and") and w[first - 1] ~= nil do first = first - 1 end
      if w[first - 1] == "can" or w[first - 1] == "ill" then have = true end
      local mineTo = have or w[j - 1] == "can" or w[j - 1] == "ill" or w[j - 1] == "im" or w[j - 2] == "im" or (w[j - 1] == "i" )
      if not mineTo then
        local n = NUM[w[j - 1]] or 1
        needs[r] = math.max(needs[r] or 0, n)
      end
    end
    if w[j] == "need" and NUM[w[j + 1]] and w[j + 2] == "more" then more = NUM[w[j + 1]] end
    if w[j] == "lf" and tonumber(w[j + 1] or "") and not ROLE[w[j + 2]] then more = tonumber(w[j + 1]) end
  end
  return { d = dun and dun[1] or nil, needs = needs, more = more, quest = (low:find("quest") or low:find("elite")) and true or nil }
end

-- An answer to someone's request? A bare "sure" only counts right after the question.
function RD.Yes(text, seconds)
  if type(text) ~= "string" then return false end
  local low = " " .. text:lower():gsub("['\226\128\153]", ""):gsub("[^%w%?]+", " ") .. " "
  for _, no in ipairs({ " cant ", " cannot ", " too low", " too high", " sorry ", " wish ", " maybe later", " busy ", " not tonight", " not right now", " no thanks" }) do
    if low:find(no, 1, true) then return false end
  end
  if (seconds or 999) <= 45 and not low:find("?", 1, true) and #low < 32 then
    local f = low:match("^ (%w+)")
    if f == "me" or f == "sure" or f == "yes" or f == "yep" or f == "yeah" or f == "yea" or f == "ya" or f == "down" then return true end
  end
  for _, y in ipairs({ " omw ", " inv me ", " invite me ", " on my way ", " i can heal ", " i can tank ", " i can dps ", " i can help ", " i can come ", " i can go ", " i can join ",
    " ill heal ", " ill tank ", " ill dps ", " ill come ", " ill go ", " ill join ", " ill help ", " im down ", " im in ", " im up for ", " i would love " }) do
    if low:find(y, 1, true) and not low:find("?", 1, true) then return true end
  end
  return false
end

-- The person who asked says they're sorted.
function RD.Done(text)
  if type(text) ~= "string" then return false end
  local low = " " .. text:lower():gsub("['\226\128\153]", ""):gsub("[^%w]+", " ") .. " "
  for _, p in ipairs({ " nvm ", " nevermind ", " never mind ", " got a group ", " got one ", " got a tank ", " got a healer ", " were full ", " we are full ", " full now ", " group is full ", " group full ",
    " all set ", " were good ", " we good ", " found a group ", " found one ", " found a tank ", " found a healer ", " got it filled " }) do
    if low:find(p, 1, true) then return true end
  end
  return low:match("^ full $") ~= nil
end

-- The dungeon a zone name belongs to, or nil.
function RD.Zone(zone)
  if type(zone) ~= "string" or zone == "" then return nil end
  if RD.byName[zone] then return RD.byName[zone] end
  local z = zone:lower():gsub("^the ", "")
  if z:find("stockade", 1, true) then return RD.byName["The Stockade"] end
  for _, d in ipairs(RD.DUNGEONS) do
    local n = d[1]:lower():gsub("^the ", "")
    if z:sub(1, #n) == n or n:sub(1, #z) == z and #z > 6 then return d end
  end
end
