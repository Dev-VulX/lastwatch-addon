-- A made-up guild. Every name here is invented.
local A = { "Bram", "Sela", "Torvin", "Mirelle", "Oskar", "Fenna", "Dorrik", "Ysolde", "Kellan", "Wren", "Hadley", "Corvin", "Tamsin", "Ulric", "Nella", "Garrow", "Isolde", "Perrin", "Lysa", "Joss" }
local B = { "Ashdown", "Brightwater", "Copperfell", "Duskwood", "Emberlane", "Fairwind", "Greymantle", "Hollowell", "Ironbark", "Juniper", "Kettleby", "Larkspur", "Moorland", "Nightingale", "Oakhart", "Pennywhistle", "Quickstep", "Ravenhill", "Stonebrook", "Thistledown",
  "Underhill", "Valemont", "Westerly", "Yarrow", "Zephyrine", "Alderwick", "Barleycorn", "Cinderford", "Dawnstrider", "Elmsworth", "Foxglove", "Gladewing", "Hawthorn", "Inkwell", "Jackdaw", "Kingsley", "Lowbridge", "Marshwell", "Northway", "Owlswick", "Pinecrest", "Quillon", "Rookwood", "Silverlake", "Tallow", "Umberlight", "Vantage", "Willowby", "Yewdale", "Zinnia" }
local CL = { "WARRIOR", "PRIEST", "DRUID", "MAGE", "ROGUE", "HUNTER", "WARLOCK", "PALADIN" }
local PR = { "Alchemy", "Blacksmithing", "Enchanting", "Tailoring", "Leatherworking", "Engineering" }
function GUILD(n)
  for i = 1, n do
    local a, b = A[(i - 1) % #A + 1], B[math.floor((i - 1) / #A) % #B + 1]
    local idx = i == 1 and 0 or i <= 3 and 1 or i <= 6 and 2 or i <= 10 and 3 or i % 9 == 0 and 6 or i % 4 == 0 and 4 or 5
    G.roster[i] = { name = a .. " " .. b, rank = ({ [0] = "Guild Leader", "Captain", "Sergeant", "Corporal", "Raider", "Member", "Alt" })[idx], rankIndex = idx,
      level = 10 + (i * 7) % 51, class = CL[i % #CL + 1], zone = ({ "Westfall", "Ashenvale", "Stormwind City", "Duskwood" })[i % 4 + 1], guid = ("Player-1-%08X"):format(i), days = i % 12 }
  end
end
-- What one member's add-on knows about them: as big as a real one.
function RECORD(i, t)
  local row = G.roster[i]
  local r = { name = row.name, class = row.class, className = row.class:sub(1, 1) .. row.class:sub(2):lower(), race = "Human", sex = 2 + i % 2, level = row.level, addon = "1.30.0-test29", t = t or (G.base - i * 60), gear = {}, gearInfo = {}, profs = {}, roles = { dps = true } }
  for s = 1, 17 do r.gear[s] = tostring(2000 + s * 13 + i % 50); r.gearInfo[s] = { n = "Sturdy Traveler's Piece " .. s, q = 2 + s % 3, l = 20 + s } end
  for k = 0, 1 do
    local p = { skill = 100 + i % 200, max = 300, scanned = r.t, recipes = {}, mats = {} }
    for j = 1, 60 do local nm = "Recipe " .. PR[(i + k) % #PR + 1] .. " " .. j; p.recipes[nm] = 3000 + j; p.mats[nm] = { y = 1, r = { { id = 2447, n = 2, nm = "Peacebloom" }, { id = 765, n = 1, nm = "Silverleaf" } } } end
    r.profs[PR[(i + k) % #PR + 1]] = p
  end
  local st = { since = G.base - 864000, kills = i * 3, mobKills = i * 40, deathsTotal = i % 30, quests = i * 2, miles = { foot = i * 1.5, flight = 40 }, deaths = { mobs = i % 30 }, mobTypes = { Beast = i * 9, Humanoid = i * 12 }, gold = i * 1000, played = 360000, game = {}, gameMoney = {}, snaps = {} }
  for j = 1, 250 do st.game[j * 7] = (i * j) % 5000 + 1 end
  for j = 1, 40 do st.snaps[j] = { h = j, v = { mobKills = j * 10, quests = j, miles = j * 3, gold = j * 500 } } end
  r.stats = st
  return r
end
function FILL(me, from, to)
  for i = from or 2, to or #G.roster do if i % 3 ~= 0 then me.ns.db.members[G.roster[i].name] = RECORD(i) end end
  for i = 2, #G.roster do if i % 4 == 0 then G.roster[i].online = true end end
end
function KNOW(members, i, n, row)
  for j = 1, n do
    if j ~= i and j % 3 ~= 0 and (i + j) % 10 ~= 0 and (row.rankIndex <= 3 or n <= 300 or j % 5 == 0) then
      members[G.roster[j].name] = SHEET(j)
    end
  end
end
local cache = {}
-- One shared copy per person, to keep the pretend guild small in memory. The add-on never writes into somebody else's sheet.
function SHEET(j) cache[j] = cache[j] or RECORD(j, G.base - 90000); return cache[j] end
