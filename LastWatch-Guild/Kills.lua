-- Last Watch: where we've killed Horde, on the world map. (1.29.0)
--
-- Every Horde player a guildie kills out in the world leaves a small skull on everybody's map. Point at it for the name, level,
-- race and class, who got them and when. Kills close together share one skull. The skull button in the corner of the map, and
-- Guild life > Horde kills, turn them on and off.
--
-- How a kill is noticed. WoW Forever doesn't let add-ons read the combat log, so there are two other ways, used together:
--   1. PARTY_KILL: the game says who in your group killed whom.
--   2. The game's own "X dies, honorable kill" line, for when it hides the first one. That can't say who got the last hit.
--   Level, race and class come from the game, or from the last time you had them targeted, moused over or on a nameplate.
-- Nothing from dungeons or battlegrounds: there's no spot on the world map for those.
--
-- Sharing (message x, first letter says what it is):
--   k  kills, a few at a time     d  "this is what I have" (a count and a sum for each day), once after logging in
--   a  "send me these days"       Others fill in what's missing, without repeating each other.
-- Two people in one group both see a kill, so the same Horde within 45 seconds is one kill. Which copy is kept goes by a fixed
-- rule (last hit first, then the lower id), so every add-on ends up with the same list.
local _, ns = ...
local IsInGuild = ns.InGuild              -- Last Watch only (Core.lua)
local C, S, GL, GM = ns.Comm, ns.Serialize, ns.GuildLife, ns.GuildMap
local K = {}
ns.Kills = K

local SAME, KEEP, DAYS, DAY, MAX_REPLY = 45, 2000, 120, 86400, 150
local NEAR = 10                             -- kills closer than this on the screen share one skull
local HOT, HOT_FROM, HOT_FULL = 40, 10, 50   -- a hotspot: this many kills within 40 on the screen. Fully red and biggest at 50.
local SKULL = "Interface\\TargetingFrame\\UI-TargetingFrame-Skull"
K.stats = { partyKill = 0, hiddenKill = 0, honor = 0, saved = 0, heard = 0, noSpot = 0 }

local function Secret(v) return issecretvalue and issecretvalue(v) end
local function Plain(v) if v ~= nil and not Secret(v) then return v end end
local function First(name) return (name:match("^(%S+)") or name):lower() end
local function Set() local s = GM.Settings(); if s.kills == nil then s.kills = true end return s end

---------------------------------------------------------------------------
-- The list
---------------------------------------------------------------------------
local byName, sorted, version          -- first name -> { id = true }; newest first; goes up with every change
version = 0

local function DB() ns.db.kills = ns.db.kills or {}; return ns.db.kills end
local function Id(k) return k.n .. "@" .. k.by .. "@" .. k.t end
local function Index()
  if byName then return byName end
  byName = {}
  for id, k in pairs(DB()) do local f = First(k.n); byName[f] = byName[f] or {}; byName[f][id] = true end
  return byName
end
local function Drop(id)
  local k = DB()[id]
  if not k then return end
  DB()[id] = nil
  local l = Index()[First(k.n)]
  if l then l[id] = nil end
end
local function Changed()
  version, sorted = version + 1, nil
  GM.dirty = true
  ns.Debounce("kills window", 1, function() if ns.RefreshWindow then ns.RefreshWindow() end end)
end

-- Newest first.
function K.List()
  if not sorted then
    sorted = {}
    for id, k in pairs(DB()) do sorted[#sorted + 1] = { id = id, k = k } end
    table.sort(sorted, function(a, b) if a.k.t ~= b.k.t then return a.k.t > b.k.t end return a.id < b.id end)
  end
  return sorted
end

local function Better(a, aid, b, bid)
  if (a.kb or false) ~= (b.kb or false) then return a.kb == true end
  return aid < bid
end
local function FillIn(to, from)
  local did = false
  for _, f in ipairs({ "l", "r", "c" }) do if to[f] == nil and from[f] ~= nil then to[f] = from[f]; did = true end end
  return did
end

-- Returns true when the list changed.
function K.Add(k)
  local id, db = Id(k), DB()
  if db[id] then
    if FillIn(db[id], k) then Changed(); return true end
    return false
  end
  local f = First(k.n)
  local lose = {}
  for other in pairs(Index()[f] or {}) do
    local o = db[other]
    if o and math.abs(o.t - k.t) <= SAME then
      if Better(o, other, k, id) then
        if FillIn(o, k) then Changed() end
        return false
      end
      lose[#lose + 1] = other
    end
  end
  for _, other in ipairs(lose) do FillIn(k, db[other]); Drop(other) end
  db[id] = k
  byName[f] = byName[f] or {}
  byName[f][id] = true
  Changed()
  local l = K.List()
  while #l > KEEP do local old = table.remove(l); Drop(old.id); ns.db.killsFrom = math.floor(old.k.t / DAY) + 1 end
  return true
end

---------------------------------------------------------------------------
-- Who that was
---------------------------------------------------------------------------
local seen, seenGuid, seenCount = {}, {}, 0     -- enemy players we've looked at lately, by first name and by the game's id
local ALLIANCE = { Human = true, Dwarf = true, NightElf = true, Gnome = true }

local function Look(unit)
  local ok, info, guid = pcall(function()
    if not Plain(UnitExists(unit)) or not Plain(UnitIsPlayer(unit)) or not Plain(UnitIsEnemy("player", unit)) then return end
    local side, mine = UnitFactionGroup and Plain((UnitFactionGroup(unit))), UnitFactionGroup and Plain((UnitFactionGroup("player")))
    if side and mine and side == mine then return end
    local name = Plain((UnitName(unit)))
    name = name and ns.Short(name)
    if not name then return end
    local _, class = UnitClass(unit)
    local lvl = Plain(UnitLevel(unit))
    return { n = name, c = Plain(class), r = Plain((UnitRace(unit))), l = lvl and lvl > 0 and lvl or nil, at = GetTime() }, Plain(UnitGUID(unit))
  end)
  if not ok or not info then return nil end
  if seenCount > 400 then seen, seenGuid, seenCount = {}, {}, 0 end
  local key = First(info.n)
  if not seen[key] then seenCount = seenCount + 1 end
  if seen[key] then for _, f in ipairs({ "c", "r", "l" }) do if info[f] == nil then info[f] = seen[key][f] end end end
  seen[key] = info
  if guid then seenGuid[guid] = info end
  return info
end
K._Look = Look
ns.On("PLAYER_TARGET_CHANGED", function() Look("target") end)
ns.On("UPDATE_MOUSEOVER_UNIT", function() Look("mouseover") end)
ns.On("NAME_PLATE_UNIT_ADDED", function(unit) if unit then Look(unit) end end)

-- From the game's id for them. nil when it isn't a player on the other side.
local function FromGuid(guid)
  if type(guid) ~= "string" or guid:sub(1, 7) ~= "Player-" then return nil end
  local out = {}
  local had = seenGuid[guid]
  if had then for k, v in pairs(had) do out[k] = v end end
  if GetPlayerInfoByGUID then
    local ok, _, class, race, raceFile, _, name, _, level = pcall(GetPlayerInfoByGUID, guid)
    if ok then
      if not had and ALLIANCE[Plain(raceFile) or ""] and UnitFactionGroup and Plain((UnitFactionGroup("player"))) == "Alliance" then return nil end
      name = Plain(name)
      out.n = out.n or (type(name) == "string" and name ~= "" and ns.Short(name)) or nil
      out.c, out.r = out.c or Plain(class), out.r or Plain(race)
      level = Plain(level)
      if not out.l and type(level) == "number" and level > 0 then out.l = level end
    end
  end
  return out.n and out or nil
end

-- The guildie behind a name from the group, spelled the way the roster has it.
local function Guildie(name)
  local roster = name and ns.Announce and ns.Announce.Roster and ns.Announce.Roster()
  if not roster then return nil end
  if roster[name] then return name end
  if name:find(" ") then return nil end
  for full in pairs(roster) do if First(full) == name:lower() then return full end end
end

-- Who got them: a guild name, and whether that's sure to be the last hit.
local function Killer(guid)
  if guid == Plain(UnitGUID("player")) or guid == Plain(UnitGUID("pet")) then return ns.Me(), true end
  for _, kind in ipairs({ "raid", "party" }) do
    for i = 1, (kind == "raid" and 40 or 4) do
      if Plain(UnitGUID(kind .. i)) == guid or Plain(UnitGUID(kind .. "pet" .. i)) == guid then
        local name = Plain((UnitName(kind .. i)))
        local g = Guildie(name and ns.Short(name))
        if g then return g, true end
      end
    end
  end
  return ns.Me(), false                    -- someone in the group who isn't in the guild: we were in on it
end

---------------------------------------------------------------------------
-- Noticing a kill
---------------------------------------------------------------------------
-- The two ways arrive a moment apart, so each kill waits a second and a half for the other one.
local waiting = {}
local function Noticed(info, by, kb, how)
  if not IsInGuild() then return end
  local key = First(info.n)
  local w = waiting[key]
  if w then
    if kb and not w.kb then w.by, w.kb = by, true end
    if #info.n > #w.n then w.n = info.n end
    FillIn(w, info)
    w.how = w.how .. " + " .. how
    return
  end
  local m, x, y = GM.Where()
  if not m then
    K.stats.noSpot = K.stats.noSpot + 1
    ns.Log("kills", info.n .. " (" .. how .. ") not put on the map: " .. tostring(x))
    return
  end
  w = { n = info.n, l = info.l, r = info.r, c = info.c, m = m, x = x, y = y, t = time(), by = by, kb = kb or nil, how = how }
  waiting[key] = w
  ns.After(1.5, function()
    waiting[key] = nil
    local from = w.how
    w.how = nil
    if seen[key] then FillIn(w, seen[key]) end
    local new = K.Add(w)
    ns.Log("kills", (new and "saved " or "already had ") .. w.n .. " (" .. tostring(w.l or "?") .. " " .. tostring(w.r) .. " " .. tostring(w.c) .. ") by " .. w.by .. " on map " .. m .. ", from " .. from)
    if new then K.stats.saved = K.stats.saved + 1; C.Send("x", "k" .. S.Encode({ w }), "GUILD") end
  end)
end

ns.On("PARTY_KILL", function(attacker, target)
  if Secret(target) or Secret(attacker) then
    -- The game is hiding who. If your target is a Horde player who's dead right now, that's them.
    K.stats.hiddenKill = K.stats.hiddenKill + 1
    local info = Plain(UnitIsDead and UnitIsDead("target")) and Look("target")
    if info then Noticed(info, ns.Me(), nil, "group kill, names hidden") end
    return
  end
  local info = FromGuid(target)
  if not info then return end               -- a creature, or someone on our own side
  K.stats.partyKill = K.stats.partyKill + 1
  local by, kb = Killer(attacker)
  Noticed(info, by, kb, "group kill")
end)

local honorLines
function K.HonorName(msg)
  if type(msg) ~= "string" then return nil end
  if not honorLines then
    honorLines = {}
    for _, g in ipairs({ "COMBATLOG_HONORGAIN", "COMBATLOG_HONORGAIN_NO_RANK", "COMBATLOG_HONORGAIN_EXHAUSTION1" }) do
      local p = ns.Stats and ns.Stats.Pattern and ns.Stats.Pattern(_G[g])
      if p and p:find("^^%(%.%+%)") then honorLines[#honorLines + 1] = p end        -- only the ones that start with the name
    end
    honorLines[#honorLines + 1] = "^(.-) dies, honorable kill"
  end
  for _, p in ipairs(honorLines) do
    local n = msg:match(p)
    if n and n ~= "" then return ns.Short(ns.Line((n:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")))) end
  end
end
ns.On("CHAT_MSG_COMBAT_HONOR_GAIN", function(msg)
  if Secret(msg) then K.stats.hiddenHonor = (K.stats.hiddenHonor or 0) + 1; return end
  local name = K.HonorName(msg)
  if not name then return end
  K.stats.honor = K.stats.honor + 1
  local info = seen[First(name)]
  local copy = { n = name }
  if info and GetTime() - info.at < 1800 then FillIn(copy, info); if #info.n > #name then copy.n = info.n end end
  Noticed(copy, ns.Me(), nil, "honorable kill")
end)

---------------------------------------------------------------------------
-- Sharing
---------------------------------------------------------------------------
local heardAt = {}                          -- id -> when it last went over the guild channel, so nobody repeats it
local function Text(v, max) if type(v) == "string" and v ~= "" then v = ns.Line(v:sub(1, max)); return v ~= "" and v or nil end end
local function Whole(v, lo, hi) if type(v) == "number" and v >= lo and v <= hi then return math.floor(v) end end
local function Clean(k)
  if type(k) ~= "table" then return nil end
  local o = { n = Text(k.n, 40), by = Text(k.by, 40), r = Text(k.r, 20), c = Text(k.c, 14), l = Whole(k.l, 1, 100),
              m = Whole(k.m, 1, 100000), x = Whole(k.x, 0, 10000), y = Whole(k.y, 0, 10000),
              t = Whole(k.t, 1764547200, time() + 600), kb = k.kb == true or nil }
  if o.c and not o.c:match("^%u+$") then o.c = nil end
  if o.n and o.by and o.m and o.x and o.y and o.t then return o end
end
K._Clean = Clean

-- What I have for each day: how many and a sum of their ids. Two add-ons with the same kills get the same answer.
local function Sum(id) local h = 7; for i = 1, #id do h = (h * 31 + id:byte(i)) % 1000003 end return h end
local function Floor() return math.max(math.floor(time() / DAY) - DAYS, ns.db.killsFrom or 0) end
local function ByDay()
  local d, from = {}, Floor()
  for id, k in pairs(DB()) do
    local day = math.floor(k.t / DAY)
    if day >= from then
      d[day] = d[day] or { n = 0, s = 0 }
      d[day].n, d[day].s = d[day].n + 1, (d[day].s + Sum(id)) % 1000003
    end
  end
  return d
end
local function Mark(d) return d and (d.n .. "." .. d.s) or "0.0" end

local function SendDays(days)
  local out, n = {}, 0
  local function Go() if #out > 0 then C.Send("x", "k" .. S.Encode(out), "GUILD"); out = {} end end
  for _, e in ipairs(K.List()) do
    if n >= MAX_REPLY then break end
    if days[math.floor(e.k.t / DAY)] and GetTime() - (heardAt[e.id] or -999) > 300 then
      heardAt[e.id] = GetTime()
      out[#out + 1] = e.k; n = n + 1
      if #out == 4 then Go() end
    end
  end
  Go()
  if n > 0 then ns.Log("kills", "sent the guild " .. n .. " kills someone was missing") end
end

C.On("x", function(sender, payload, channel)
  if not ns.Sync.InGuild(sender) then return end
  local what, rest = payload:sub(1, 1), payload:sub(2)
  if what == "k" then
    local l = S.Decode(rest)
    if type(l) ~= "table" then return end
    local new = 0
    for i = 1, math.min(#l, 10) do
      local k = Clean(l[i])
      if k then
        if channel == "GUILD" then heardAt[Id(k)] = GetTime() end
        if K.Add(k) then new = new + 1 end
      end
    end
    K.stats.heard = K.stats.heard + new
    if new > 0 then ns.Log("kills", new .. " new from " .. sender) end
  elseif what == "d" then
    local from, list = rest:match("^(%d+);(.*)$")
    from = tonumber(from)
    if not from then return end
    local theirs, mine, send, ask = {}, ByDay(), {}, {}
    for day, mark in list:gmatch("(%d+)=(%d+%.%d+)") do theirs[tonumber(day)] = mark end
    local any = false
    for day, d in pairs(mine) do if day >= from and (theirs[day] or "0.0") ~= Mark(d) then send[day] = true; any = true end end
    if any then ns.After(2 + math.random() * 12, function() SendDays(send) end) end
    local lowest, need = Floor(), false
    for day, mark in pairs(theirs) do if day >= lowest and mark ~= Mark(mine[day]) then need = true end end
    if need then
      ns.After(16 + math.random() * 24, function()
        local now = ByDay()
        for day, mark in pairs(theirs) do if day >= lowest and mark ~= Mark(now[day]) then ask[#ask + 1] = day end end
        if #ask > 0 then C.Send("x", "a" .. table.concat(ask, ","), "WHISPER", sender) end
      end)
    end
  elseif what == "a" then
    local days = {}
    for day in rest:gmatch("%d+") do days[tonumber(day)] = true end
    SendDays(days)
  end
end)

local function Digest()
  if not IsInGuild() then return end
  local parts = {}
  for day, d in pairs(ByDay()) do parts[#parts + 1] = day .. "=" .. Mark(d) end
  C.Send("x", "d" .. Floor() .. ";" .. table.concat(parts, ","), "GUILD")
  ns.Log("kills", "catch-up: told the guild about " .. #K.List() .. " kills over " .. #parts .. " days")
end
K._Digest = Digest
ns.OnReady(function() ns.After(50 + math.random() * 15, Digest) end)

---------------------------------------------------------------------------
-- On the map
---------------------------------------------------------------------------
local function ClassName(c) return c and ((LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[c]) or (c:sub(1, 1) .. c:sub(2):lower())) end
local function About(k)
  local out = { k.l and ("Level " .. k.l) or "Level ??" }
  if k.r then out[#out + 1] = k.r end
  if k.c then out[#out + 1] = ClassName(k.c) end
  return table.concat(out, " ")
end
local function By(k) return k.kb and ("Killed by " .. k.by) or (k.by .. " was in on it") end
K.About, K.By = About, By

-- Where each kill falls on the map being looked at. Only worked out again when the map or the list changes.
local spots, spotsMap, spotsVersion
local function Spots(map)
  if spots and spotsMap == map and spotsVersion == version then return spots end
  spots, spotsMap, spotsVersion = {}, map, version
  for _, e in ipairs(K.List()) do
    local k = e.k
    local x, y = GM.Convert(k.m, k.x / 10000, k.y / 10000, map)
    if x then spots[#spots + 1] = { x = x, y = y, k = k } end
  end
  return spots
end

-- Where a lot of Horde have died, everything around it gathers into one skull (Southshore is a whole town, not one spot).
-- The busiest places go first. Zoom in and a big one comes apart again.
local function Hotspots(list)
  local grid, out = {}, {}
  local function Near(c)
    local l, n, cx, cy = {}, 0, math.floor(c.sx / HOT), math.floor(c.sy / HOT)
    for i = cx - 1, cx + 1 do for j = cy - 1, cy + 1 do
      for _, o in ipairs(grid[i .. ":" .. j] or {}) do
        if not o.taken and (o.sx - c.sx) ^ 2 + (o.sy - c.sy) ^ 2 <= HOT * HOT then l[#l + 1] = o; n = n + #o.kills end
      end
    end end
    return l, n
  end
  for i, c in ipairs(list) do
    local key = math.floor(c.sx / HOT) .. ":" .. math.floor(c.sy / HOT)
    grid[key] = grid[key] or {}; table.insert(grid[key], c)
    c.i = i
  end
  local busy = {}
  for _, c in ipairs(list) do local _, n = Near(c); c.around = n; if n >= HOT_FROM then busy[#busy + 1] = c end end
  table.sort(busy, function(a, b) if a.around ~= b.around then return a.around > b.around end return a.i < b.i end)
  for _, c in ipairs(busy) do
    if not c.taken then
      local l, n = Near(c)
      if n >= HOT_FROM then
        local h = { x = 0, y = 0, kills = {}, hot = true }
        for _, o in ipairs(l) do
          o.taken = true
          h.x, h.y = h.x + o.x * #o.kills / n, h.y + o.y * #o.kills / n
          for _, k in ipairs(o.kills) do h.kills[#h.kills + 1] = k end
        end
        table.sort(h.kills, function(a, b) return a.t > b.t end)
        out[#out + 1] = h
      end
    end
  end
  for _, c in ipairs(list) do if not c.taken then out[#out + 1] = c end end
  return out
end

-- How big and how red, for this many kills: a tiny pale skull for one, growing to a red one.
-- Never bigger than 22 (a guildie is 30) and a little see-through, so it doesn't cover the town it's on. The color says the rest.
function K.Size(n)
  if n < HOT_FROM then return 10 + math.min(3, (n - 1) * 0.4), 1, 1, 1 end
  local f = math.min(1, (n - HOT_FROM) / (HOT_FULL - HOT_FROM))
  return 14 + 8 * f, 1, 0.55 - 0.45 * f, 0.5 - 0.45 * f
end

-- Called by the map (GuildMap.lua) with its own pin maker, so everything shares one set of icons.
function K.Draw(map, w, h, scale, level, Pin, Place)
  K.shown = 0
  if not Set().kills then return end
  local cells, order = {}, {}
  for _, s in ipairs(Spots(map)) do
    local sx, sy = s.x * w * scale, s.y * h * scale
    local cx, cy, c = math.floor(sx / NEAR), math.floor(sy / NEAR), nil
    for i = cx - 1, cx + 1 do for j = cy - 1, cy + 1 do
      local o = not c and cells[i .. ":" .. j]
      if o and math.abs(o.sx - sx) < NEAR and math.abs(o.sy - sy) < NEAR then c = o end
    end end
    if not c then
      c = { x = s.x, y = s.y, sx = sx, sy = sy, kills = {} }
      cells[cx .. ":" .. cy] = c; order[#order + 1] = c
    end
    c.kills[#c.kills + 1] = s.k
  end
  for _, c in ipairs(Hotspots(order)) do
    local n, p = #c.kills, Pin()
    p.who, p.call, p.kills = nil, nil, c.kills
    p.ring:Hide()
    p.icon:SetTexture(SKULL); p.icon:SetTexCoord(0, 1, 0, 1)
    local size, r, g, b = K.Size(n)
    p.icon:SetVertexColor(r, g, b)
    p:SetAlpha(n >= HOT_FROM and 0.8 or 0.95)
    p:SetSize(size, size); p:SetFrameLevel(level)
    p:SetHitRectInsets(-4, -4, -4, -4)                          -- a little room around it, so it's still easy to point at
    Place(p, c.x, c.y, w, h, scale)
    K.shown = K.shown + 1
  end
end

function K.Tip(tip, kills)
  tip:AddLine(#kills == 1 and "Horde killed here" or ((#kills >= HOT_FROM and "Hotspot: " or "") .. #kills .. " Horde killed here"), 1, 0.35, 0.3)
  for i = 1, math.min(#kills, 8) do
    local k = kills[i]
    tip:AddDoubleLine(GL.ClassColor(k.c) .. k.n .. "|r", About(k), 1, 1, 1, 0.9, 0.9, 0.9)
    tip:AddLine(By(k) .. ", " .. GL.Ago(k.t), 0.65, 0.65, 0.65)
  end
  if #kills > 8 then tip:AddLine("and " .. (#kills - 8) .. " more", 0.65, 0.65, 0.65) end
end

local button
function K.Show(on)
  Set().kills = on and true or false
  ns.Log("kills", "skulls on the map: " .. (on and "shown" or "hidden"))
  if button then button.Sync() end
  GM.Draw()
  if ns.RefreshWindow then ns.RefreshWindow() end
end
-- The skull next to the shield in the corner of the map.
function K.MapButton(shield)
  if button then return end
  button = CreateFrame("Button", nil, WorldMapFrame)
  button:SetSize(28, 28)
  button:SetPoint("LEFT", shield, "RIGHT", 6, 0)
  button:SetFrameLevel(shield:GetFrameLevel())
  button.icon = button:CreateTexture(nil, "ARTWORK"); button.icon:SetAllPoints(); button.icon:SetTexture(SKULL)
  button.Sync = function() button.icon:SetDesaturated(not Set().kills); button.icon:SetAlpha(Set().kills and 1 or 0.45) end
  local function Tip(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:AddLine(Set().kills and "Horde kills are on the map" or "Horde kills are hidden", 0.83, 0.69, 0.22)
    GameTooltip:AddLine("Click to " .. (Set().kills and "hide" or "show") .. " them. Point at a skull to see who it was.", 1, 1, 1, true)
    GameTooltip:Show()
  end
  button:SetScript("OnClick", function(self) K.Show(not Set().kills); Tip(self) end)
  button:SetScript("OnEnter", Tip)
  button:SetScript("OnLeave", function() GameTooltip:Hide() end)
  button:SetScript("OnShow", button.Sync)
  button.Sync()
  K.button = button
end

---------------------------------------------------------------------------
-- Guild life > Horde kills
---------------------------------------------------------------------------
local ui = {}
GL.Add("kills", "Horde kills", "Interface\\Icons\\Ability_DualWield", function(p)
  local h = GL.Text(p, "GameFontNormalLarge"); h:SetPoint("TOPLEFT", 4, -4); h:SetText("Horde we've killed")
  local t = GL.Text(p, "GameFontHighlight"); t:SetPoint("TOPLEFT", h, "BOTTOMLEFT", 0, -8); t:SetPoint("RIGHT", -6, 0)
  t:SetText("Every one leaves a skull on the world map where they fell. Point at it to see who it was.")
  ui.show = GL.Check(p, "Show Horde kills on my map", function() return Set().kills end, K.Show, "The skull in the corner of the map does the same thing.")
  ui.show:SetPoint("TOPLEFT", t, "BOTTOMLEFT", -4, -10)
  ui.total = GL.Text(p, "GameFontNormal"); ui.total:SetPoint("LEFT", ui.show.text, "RIGHT", 24, 0)
  ui.list = GL.List(p, 46, function(r)
    r.name = GL.Text(r, "GameFontNormal"); r.name:SetPoint("TOPLEFT", 6, -5); r.name:SetPoint("RIGHT", -110, 0); r.name:SetWordWrap(false)
    r.info = GL.Text(r, "GameFontHighlightSmall"); r.info:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", 0, -4); r.info:SetPoint("RIGHT", -110, 0); r.info:SetWordWrap(false)
    r.go = ns.UI.Button(r, "Show on map", 96, function() if not Set().kills then K.Show(true) end GM.Open(r.item.k.m) end)
    r.go:SetHeight(22); r.go:SetPoint("RIGHT", -6, 0)
  end, function(r, e)
    local k = e.k
    r.name:SetText(GL.ClassColor(k.c) .. k.n .. "|r  " .. GL.GREY .. About(k) .. "|r")
    r.info:SetText(GL.GREY .. By(k) .. (GM.MapName(k.m) and (" in " .. GM.MapName(k.m)) or "") .. ", " .. GL.Ago(k.t) .. "|r")
  end)
  ui.list.panel:SetPoint("TOPLEFT", ui.show, "BOTTOMLEFT", 4, -8)
  ui.list.panel:SetPoint("BOTTOMRIGHT", 0, 0)
end, function()
  ui.show.Sync()
  local all, l = K.List(), {}
  for i = 1, math.min(#all, 100) do l[i] = all[i] end
  ui.total:SetText(#all == 0 and "" or (#all > 100 and (#all .. " so far, newest 100 below") or (#all .. " so far")))
  ui.list:SetData(l, "Nobody yet. Go find some Horde.")
end, 14)

function K.Status()
  local s = K.stats
  return #K.List() .. " saved, " .. (K.shown or 0) .. " skulls drawn last, this session: " .. s.partyKill .. " group kills seen, " .. s.hiddenKill .. " hidden by the game, "
    .. s.honor .. " honorable kill lines (" .. (s.hiddenHonor or 0) .. " hidden), " .. s.saved .. " saved, " .. s.noSpot .. " without a spot, " .. s.heard .. " from guildies"
end
