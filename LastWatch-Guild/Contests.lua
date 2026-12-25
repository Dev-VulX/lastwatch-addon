-- Last Watch: guild contests (1.16.0).
--   Fishing derby: everyone's add-on counts the fish they catch while it runs. Most fish wins.
--   Scavenger hunt: officers list items; your add-on checks your bags and counts how many you've found.
--   Race: put check-ins along the way (stand there and click). Racers' add-ons check them in when they get to each one, in
--   order, and the last one is the finish. An officer can also click people in, for anyone without the add-on. (1.29.0)
--   Other: anything else (best screenshot, costumes). An officer gives the points.
-- Every contest can have rules, which everybody sees. (1.29.0)
-- A leaderboard updates live for everyone; when it ends, an officer announces the winner in guild chat.
local _, ns = ...
local GL, Bd = ns.GuildLife, ns.Board
local GOLD, GREY, GREEN, RED = GL.GOLD, GL.GREY, GL.GREEN, GL.RED
local Ct = {}
ns.Contests = Ct

Ct.KINDS = { fish = "Fishing derby", hunt = "Scavenger hunt", race = "Race", custom = "Other contest" }
Ct.ABOUT = {
  fish = "Most fish wins. Everyone's add-on counts what they catch.",
  hunt = "First to find it all wins. Everyone's add-on checks their bags for the items you list.",
  race = "First to the last check-in wins. Go to each spot, in order, and click Add a check-in here. The clock starts when you click Start it.",
  custom = "Costumes, best screenshot, trivia, anything you like. An officer picks a person and gives them points. Most points wins.",
}
local RULES = 220                          -- longest rules
local LEG, NEAR, MAX_STOPS = 10000000, 25, 12   -- a racer's score is check-ins * LEG - seconds, so further wins, then faster; yards; check-ins
local function Clock() return (GetServerTime and GetServerTime()) or time() end

Bd.Define("contest", {
  fields = { kind = { "s", 10 }, title = { "s", 80 }, prize = { "s", 80 }, starts = { "n", 0, 4102444800 },
             ends = { "n", 0, 4102444800 }, items = { "list", 20, 60 }, scores = { "map", 200, 10 },
             state = { "s", 10 }, winner = { "s", 120 }, rules = { "s", RULES }, stops = { "list", MAX_STOPS, 90 } },
  -- Officers run contests and can set anyone's score; members only post their own (fish and hunt are counted by their add-on).
  may = function(new, old, who)
    if old and new.rules == nil then new.rules, new.stops = old.rules, old.stops end       -- an add-on from before 1.29.0 leaves the rules out
    if not new.gone and not (new.title and new.kind) then return false end
    if Bd.IsOfficerName(who) then return Bd.OwnId(new) or old ~= nil end
    if not (old and old.state == "open" and (old.kind == "fish" or old.kind == "hunt" or old.kind == "race" and #(old.stops or {}) > 0)) then return false end
    return Bd.SameExcept(new, old, "scores", who)
  end,
  merge = "scores", live = function(o) return o.state == "open" and o.kind ~= "custom" end,
  finished = function(o) return o.state == "done" or o.state == "cancelled" end,
  keepDays = 7,
  onChange = function(o, old, fromWire)
    if fromWire and not old and o.state == "open" then
      ns.Print(GOLD .. "New contest:|r " .. o.title .. " (" .. (Ct.KINDS[o.kind] or "") .. ")" .. (o.prize and (" · prize: " .. o.prize) or "") .. ". Guild life > Contests.")
      if o.rules then ns.Print(GOLD .. "Rules:|r " .. o.rules) end
    end
    if o.kind == "race" and o.state == "open" and old then
      for name, v in pairs(o.scores or {}) do
        local n, secs = Ct.Leg(v)
        if n >= Ct.Legs(o) and Ct.Leg((old.scores or {})[name]) < Ct.Legs(o) then ns.Print(GOLD .. name .. "|r finished " .. o.title .. " in " .. Ct.Time(secs) .. "!") end
      end
    end
    if fromWire and old and o.state == "done" and old.state ~= "done" and o.winner then
      ns.Print(GOLD .. o.title .. " is over!|r Winner: " .. o.winner .. ".")
    end
  end,
})

function Ct.Running(o) local now = Clock(); return o.state == "open" and now >= (o.starts or 0) and now < (o.ends or 0) end

function Ct.List()
  local l = Bd.List("contest")
  table.sort(l, function(a, b)
    if (a.state == "open") ~= (b.state == "open") then return a.state == "open" end
    return (a.ends or 0) > (b.ends or 0)
  end)
  return l
end

function Ct.Board(o)
  local out = {}
  for name, v in pairs(o.scores or {}) do if type(v) == "number" then out[#out + 1] = { name = name, score = v } end end
  table.sort(out, function(a, b) if a.score ~= b.score then return a.score > b.score end return a.name < b.name end)
  return out
end

local function SetScore(o, name, score)
  local s = {}
  for k, v in pairs(o.scores or {}) do s[k] = v end
  s[name] = score
  return Bd.Write("contest", o.id, { scores = s })
end
Ct.SetScore = SetScore

---------------------------------------------------------------------------
-- Races
---------------------------------------------------------------------------
function Ct.Legs(o) return math.max(1, #(o.stops or {})) end
-- How far somebody is, and their time there: check-ins, seconds.
function Ct.Leg(score)
  if type(score) ~= "number" or score <= 0 then return 0, 0 end
  local n = math.ceil(score / LEG)
  return n, n * LEG - score
end
function Ct.Time(s)
  s = math.floor(s or 0)
  if s >= 3600 then return ("%d:%02d:%02d"):format(math.floor(s / 3600), math.floor(s % 3600 / 60), s % 60) end
  return ("%d:%02d"):format(math.floor(s / 60), s % 60)
end
-- One check-in: "instance:x:y:map:mapx:mapy:name" (yards for getting there, map numbers for showing it).
function Ct.Stop(text)
  local i, x, y, m, mx, my, name = tostring(text):match("^(%-?%d+):(%-?%d+):(%-?%d+):(%d+):(%d+):(%d+):(.*)$")
  if not i then return nil end
  return { i = tonumber(i), x = tonumber(x), y = tonumber(y), m = tonumber(m), mx = tonumber(mx), my = tonumber(my), name = name }
end
local function Spot()
  if not UnitPosition then return nil end
  local y, x, _, inst = UnitPosition("player")
  if not x or (issecretvalue and issecretvalue(x)) then return nil end
  return inst, x, y
end
function Ct.HereAsStop()
  local inst, x, y = Spot()
  if not inst then return nil end
  local m, mx, my = ns.GuildMap.Where()
  if not m then mx, my = nil, nil end                                       -- then mx says why
  local zone, sub = (GetRealZoneText and GetRealZoneText()) or "", (GetSubZoneText and GetSubZoneText()) or ""
  local name = ns.Line(sub ~= "" and sub or zone ~= "" and zone or "Check-in"):gsub("[:,]", " "):sub(1, 36)
  return ("%d:%d:%d:%d:%d:%d:%s"):format(inst, math.floor(x + 0.5), math.floor(y + 0.5), m or 0, mx or 0, my or 0, name)
end
-- The next check-in for somebody (or the finish, when there are none). Returns false when they're already done.
function Ct.Across(o, name)
  local n = Ct.Leg((o.scores or {})[name])
  if n >= Ct.Legs(o) then return false end
  local score = (n + 1) * LEG - math.max(0, math.min(LEG - 1, math.floor(Clock() - (o.starts or 0))))
  for who, v in pairs(o.scores or {}) do if who ~= name and Ct.Leg(v) == n + 1 and v <= score then score = v - 1 end end   -- in the order they came in
  return SetScore(o, name, score), n + 1
end
function Ct.TakeOut(o, name) if (o.scores or {})[name] then return SetScore(o, name, nil) end end

local mine = {}                              -- contest id -> { score, at }: said again if somebody else's check-in landed on top of ours
local function RaceTick()
  local inst, x, y
  for _, o in ipairs(Bd.List("contest")) do
    if o.kind == "race" and #(o.stops or {}) > 0 and o.state == "open" and Clock() < (o.ends or 0) then
      local score = (o.scores or {})[ns.Me()]
      local m = mine[o.id]
      if m and (score or 0) < m.score and GetTime() - m.at < 120 then
        if GetTime() >= m.again then m.again = GetTime() + 3 + math.random() * 5; SetScore(o, ns.Me(), m.score) end
      else
        local n = Ct.Leg(score)
        local st = n < #o.stops and Ct.Stop(o.stops[n + 1])
        if st and not (UnitOnTaxi and UnitOnTaxi("player")) and not (UnitIsDeadOrGhost and UnitIsDeadOrGhost("player")) then
          if inst == nil then inst, x, y = Spot(); inst = inst or false end
          if inst == st.i and (x - st.x) ^ 2 + (y - st.y) ^ 2 <= NEAR * NEAR then
            local rec, now = Ct.Across(o, ns.Me())
            if rec then
              mine[o.id] = { score = rec.scores[ns.Me()], at = GetTime(), again = GetTime() + 4 }
              local _, secs = Ct.Leg(rec.scores[ns.Me()])
              if now < #o.stops then
                ns.Print(GREEN .. "Check-in " .. now .. " of " .. #o.stops .. "!|r " .. Ct.Time(secs) .. ". Next: " .. Ct.Stop(o.stops[now + 1]).name .. ".")
              else ns.Print(GREEN .. "Finished!|r " .. Ct.Time(secs) .. ".") end
              if PlaySound and SOUNDKIT then pcall(PlaySound, now < #o.stops and SOUNDKIT.MAP_PING or SOUNDKIT.UI_EPICLOOT_TOAST or 31578) end
              ns.Log("contest", "check-in " .. now .. " of " .. #o.stops .. " in " .. o.title .. " at " .. Ct.Time(secs))
            end
          end
        end
      end
    end
  end
end
Ct._RaceTick = RaceTick
ns.OnReady(function() C_Timer.NewTicker(0.5, ns.Guard("race", RaceTick)) end)

-- Puts the game's own map marker on the next check-in.
function Ct.ShowNext(o)
  local n = Ct.Leg((o.scores or {})[ns.Me()])
  local st = Ct.Stop((o.stops or {})[math.min(#o.stops, n + 1)])
  if not st or st.m == 0 then return ns.Print("That one doesn't have a spot on the map.") end
  if C_Map and C_Map.SetUserWaypoint and UiMapPoint and UiMapPoint.CreateFromCoordinates then
    pcall(function()
      C_Map.SetUserWaypoint(UiMapPoint.CreateFromCoordinates(st.m, st.mx / 10000, st.my / 10000))
      if C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then C_SuperTrack.SetSuperTrackedUserWaypoint(true) end
    end)
  end
  ns.Print("Next check-in: " .. GOLD .. st.name .. "|r (" .. math.floor(st.mx / 100) .. ", " .. math.floor(st.my / 100) .. ").")
  ns.GuildMap.Open(st.m)
end

function Ct.Start(kind, title, prize, hours, items, rules, stops)
  if not ns.IsOfficer() then return ns.Print("Only officers start contests.") end
  title = (title or ""):gsub("^%s+", ""):gsub("%s+$", "")
  if title == "" then title = Ct.KINDS[kind] end
  rules = ns.Line(rules or ""):gsub("%s+", " "):gsub("^ ", ""):gsub(" $", ""):sub(1, RULES)
  local list
  if kind == "hunt" then
    list = {}
    for item in (items or ""):gmatch("[^,]+") do
      item = item:gsub("^%s+", ""):gsub("%s+$", "")
      if item ~= "" then list[#list + 1] = item end
    end
    if #list == 0 then return ns.Print("List the items to find, separated by commas.") end
  end
  local o = Bd.Write("contest", Bd.NewId(), { kind = kind, title = title, prize = (prize ~= "" and prize) or nil,
    starts = Clock(), ends = Clock() + (hours or 2) * 3600, stops = kind == "race" and stops and #stops > 0 and stops or nil, items = list, scores = {}, state = "open", rules = rules ~= "" and rules or nil })
  if o then
    ns.Chat(("[Last Watch] Contest! %s%s, for the next %d hours.%s"):format(o.title, o.prize and (" (prize: " .. o.prize .. ")") or "",
      hours or 2, kind == "fish" and " Most fish caught wins!" or kind == "race" and (o.stops and (" Go! " .. #o.stops .. (#o.stops == 1 and " check-in, at " or " check-ins, finishing at ") .. Ct.Stop(o.stops[#o.stops]).name .. ".") or " First one there wins!") or kind == "hunt" and (" Find: " .. table.concat(list, ", ") .. ".") or ""), "GUILD")
    if o.rules then ns.Chat("[Last Watch] Rules: " .. o.rules, "GUILD") end
  end
  return o
end

function Ct.Finish(o)
  local board = Ct.Board(o)
  if o.kind == "race" then for i = #board, 1, -1 do if Ct.Leg(board[i].score) < Ct.Legs(o) then table.remove(board, i) end end end   -- only the ones who finished
  local top = board[1]
  local winners = {}
  for _, e in ipairs(board) do if top and e.score == top.score and e.score > 0 then winners[#winners + 1] = e.name end end
  local w = #winners > 0 and (table.concat(winners, " and ") .. (o.kind == "race" and " in " .. Ct.Time(select(2, Ct.Leg(top.score))) or " with " .. top.score)) or "nobody this time"
  if Bd.Write("contest", o.id, { state = "done", winner = w }) then
    ns.Chat(("[Last Watch] %s is over! Winner: %s.%s"):format(o.title, w, (o.prize and #winners > 0) and (" Prize: " .. o.prize .. ".") or ""), "GUILD")
  end
end

function Ct.Cancel(o) Bd.Write("contest", o.id, { state = "cancelled" }) end

---------------------------------------------------------------------------
-- Counting: fish caught, scavenger items found
---------------------------------------------------------------------------
local fishing = -100
ns.On("UNIT_SPELLCAST_SUCCEEDED", function(unit, _, spellID)
  if unit ~= "player" or not spellID then return end
  local name = (C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(spellID)) or (GetSpellInfo and GetSpellInfo(spellID))
  if name == "Fishing" then fishing = GetTime() end
end)
-- Fishing loot opens right after the bobber is clicked (up to ~30 s after the cast).
ns.On("LOOT_READY", function()
  local isFish
  if IsFishingLoot then isFish = IsFishingLoot() else isFish = GetTime() - fishing < 35 end
  if not isFish then return end
  fishing = -100
  local n = 0
  for i = 1, (GetNumLootItems and GetNumLootItems() or 0) do
    local _, _, qty = GetLootSlotInfo(i)
    n = n + (tonumber(qty) or 1)
  end
  if n == 0 then return end
  for _, o in ipairs(Ct.List()) do
    if o.kind == "fish" and Ct.Running(o) then
      ns.db.settings.fishCount = ns.db.settings.fishCount or {}
      local c = (ns.db.settings.fishCount[o.id] or 0) + n
      ns.db.settings.fishCount[o.id] = c
      ns.Debounce("fish " .. o.id, 20, function()
        local cur = Bd.Get("contest", o.id)
        if cur and Ct.Running(cur) then SetScore(cur, ns.Me(), ns.db.settings.fishCount[o.id]) end
      end)
      ns.Log("contest", "caught " .. n .. " for " .. o.title .. " (" .. c .. " total)")
    end
  end
end)

local function BagNames()
  local have = {}
  local Cn = C_Container
  if not (Cn and Cn.GetContainerNumSlots) then return have end
  for bag = 0, 4 do
    for slot = 1, Cn.GetContainerNumSlots(bag) or 0 do
      local info = Cn.GetContainerItemInfo(bag, slot)
      local name = info and info.hyperlink and info.hyperlink:match("%[(.-)%]")
      if name then have[name:lower()] = true end
    end
  end
  return have
end

function Ct.Found(o)
  local have, n, got = BagNames(), 0, {}
  for _, item in ipairs(o.items or {}) do
    if have[item:lower()] then n = n + 1; got[item] = true end
  end
  return n, got
end

ns.On("BAG_UPDATE_DELAYED", function()
  ns.Debounce("hunt", 5, function()
    for _, o in ipairs(Ct.List()) do
      if o.kind == "hunt" and Ct.Running(o) then
        local n = Ct.Found(o)
        local cur = (o.scores or {})[ns.Me()]
        if n > 0 and n ~= cur then SetScore(o, ns.Me(), n); ns.Log("contest", "found " .. n .. " of " .. #(o.items or {}) .. " for " .. o.title) end
      end
    end
  end)
end)

---------------------------------------------------------------------------
-- Section
---------------------------------------------------------------------------
local ui = { kind = "fish", hours = 2 }
GL.Add("contests", "Contests", "Interface\\Icons\\INV_Misc_Fish_02", function(p)
  local h = GL.Text(p, "GameFontNormalLarge"); h:SetPoint("TOPLEFT", 4, -4); h:SetText("Guild contests")
  ui.sub = GL.Text(p, "GameFontHighlightSmall", 0.85, 0.85, 0.85); ui.sub:SetPoint("TOPLEFT", h, "BOTTOMLEFT", 0, -6); ui.sub:SetPoint("RIGHT", -6, 0)
  local form = CreateFrame("Frame", nil, p)
  form:SetPoint("TOPLEFT", ui.sub, "BOTTOMLEFT", 0, -8); form:SetPoint("RIGHT", -4, 0); form:SetHeight(116)
  ui.form = form
  ui.kindDD = ns.UI.Dropdown(form, 160, function()
    local o = {}
    for _, k in ipairs({ "fish", "hunt", "race", "custom" }) do o[#o + 1] = { label = Ct.KINDS[k], value = k, current = ui.kind == k } end
    return o
  end, function(v) ui.kind = v; ui.kindDD.label:SetText(Ct.KINDS[v]); ui.items:SetShown(v == "hunt"); ui.Race(); ui.about:SetText(Ct.ABOUT[v]) end)
  ui.kindDD:SetPoint("TOPLEFT", 0, 0); ui.kindDD.label:SetText(Ct.KINDS.fish)
  ui.title = ns.UI.SearchBox(form, 220, "Name (optional)", function() end); ui.title:SetPoint("LEFT", ui.kindDD, "RIGHT", 6, 0)
  ui.prize = ns.UI.SearchBox(form, 170, "Prize (optional)", function() end); ui.prize:SetPoint("LEFT", ui.title, "RIGHT", 6, 0)
  ui.hoursDD = ns.UI.Dropdown(form, 100, function()
    local o = {}
    for _, n in ipairs({ 1, 2, 3, 6, 24, 72, 168 }) do o[#o + 1] = { label = n < 24 and (n .. " hours") or ((n / 24) .. " days"), value = n, current = ui.hours == n } end
    return o
  end, function(v) ui.hours = v; ui.hoursDD.label:SetText(v < 24 and (v .. " hours") or ((v / 24) .. " days")) end)
  ui.hoursDD:SetPoint("TOPLEFT", ui.kindDD, "BOTTOMLEFT", 0, -6); ui.hoursDD.label:SetText("2 hours")
  ui.items = ns.UI.SearchBox(form, 380, "Items to find, separated by commas", function() end)
  ui.items:SetPoint("LEFT", ui.hoursDD, "RIGHT", 6, 0); ui.items:Hide()
  -- a race's check-ins, kept until it starts (even over a /reload)
  local function Stops() ns.db.settings.raceStops = ns.db.settings.raceStops or {}; return ns.db.settings.raceStops end
  ui.Stops = Stops
  ui.add = ns.UI.Button(form, "Add a check-in here", 160, function()
    local l = Stops()
    if #l >= MAX_STOPS then return ns.Print("That's the most check-ins a race can have (" .. MAX_STOPS .. ").") end
    local st = Ct.HereAsStop()
    if not st then return ns.Print("The game doesn't say where you are in here. Check-ins have to be out in the world.") end
    l[#l + 1] = st; ui.Race()
    ns.Print("Check-in " .. #l .. ": " .. Ct.Stop(st).name .. ". The last one you add is the finish.")
  end)
  ui.add:SetPoint("LEFT", ui.hoursDD, "RIGHT", 6, 0)
  ui.add.tip = "Stand where racers have to go, then click. Do it at every spot, in order. The last one is the finish."
  ui.undo = ns.UI.Button(form, "Undo", 60, function() table.remove(Stops()); ui.Race() end)
  ui.undo:SetPoint("LEFT", ui.add, "RIGHT", 6, 0)
  ui.undo.tip = "Takes off the last check-in you added."
  ui.route = GL.Text(form, "GameFontHighlightSmall"); ui.route:SetPoint("LEFT", ui.undo, "RIGHT", 8, 0); ui.route:SetPoint("RIGHT", -90, 0); ui.route:SetHeight(26); ui.route:SetJustifyV("MIDDLE")
  function ui.Race()
    local on, l, names = ui.kind == "race", Stops(), {}
    for i, st in ipairs(l) do names[i] = i .. " " .. Ct.Stop(st).name end
    ui.add:SetShown(on); ui.undo:SetShown(on and #l > 0); ui.route:SetShown(on)
    ui.route:SetText(#l == 0 and (GREY .. "No check-ins yet. Without any, you click people in at the finish.|r") or table.concat(names, " > "))
  end
  ui.Race()
  ui.rules = ns.UI.SearchBox(form, 560, "Rules (optional): how to enter, what counts, where to meet", function() end)
  ui.rules:SetPoint("TOPLEFT", ui.hoursDD, "BOTTOMLEFT", 0, -6); ui.rules:SetMaxLetters(RULES)
  ui.about = GL.Text(form, "GameFontDisableSmall"); ui.about:SetPoint("TOPLEFT", ui.rules, "BOTTOMLEFT", 2, -6); ui.about:SetPoint("RIGHT", -4, 0)
  ui.about:SetText(Ct.ABOUT[ui.kind])
  local go = ns.UI.Button(form, "Start it", 80, function()
    if Ct.Start(ui.kind, ui.title:GetText(), ui.prize:GetText(), ui.hours, ui.items:GetText(), ui.rules:GetText(), { unpack(Stops()) }) then
      if ui.kind == "race" then ns.db.settings.raceStops = {}; ui.Race() end
      for _, b in ipairs({ ui.title, ui.prize, ui.items, ui.rules }) do b:SetText(""); b.Hint() end
    end
  end)
  go:SetPoint("TOPRIGHT", 0, -34)

  ui.list = GL.List(p, 120, function(r)
    r.title = GL.Text(r, "GameFontNormal"); r.title:SetPoint("TOPLEFT", 6, -5); r.title:SetPoint("RIGHT", -170, 0); r.title:SetWordWrap(false)
    r.info = GL.Text(r, "GameFontHighlightSmall"); r.info:SetPoint("TOPLEFT", r.title, "BOTTOMLEFT", 0, -3); r.info:SetPoint("RIGHT", -170, 0); r.info:SetWordWrap(false)
    r.board = GL.Text(r, "GameFontHighlightSmall"); r.board:SetPoint("TOPLEFT", r.info, "BOTTOMLEFT", 0, -6); r.board:SetWidth(240)
    r.board:SetJustifyV("TOP"); r.board:SetHeight(70); r.board:SetSpacing(2)
    r.rules = GL.Text(r, "GameFontHighlightSmall"); r.rules:SetPoint("TOPLEFT", r.board, "TOPRIGHT", 10, 0); r.rules:SetPoint("RIGHT", -176, 0)
    r.rules:SetJustifyV("TOP"); r.rules:SetHeight(74); r.rules:SetSpacing(2)
    r.finish = ns.UI.Button(r, "Announce winner", 150, function() Ct.Finish(r.item) end)
    r.finish:SetHeight(22); r.finish:SetPoint("TOPRIGHT", -6, -6)
    r.cancel = ns.UI.Button(r, "Cancel", 70, function() Ct.Cancel(r.item) end)
    r.cancel:SetHeight(22); r.cancel:SetPoint("TOPRIGHT", r.finish, "BOTTOMRIGHT", 0, -4)
    r.who = ns.UI.Dropdown(r, 150, function()
      local o = {}
      for _, m in ipairs(ns.UI.Roster()) do if m.online then o[#o + 1] = { label = m.name, value = m.name } end end
      return o
    end, function(v) r.pick = v; r.who.label:SetText(v) end)
    r.who:SetPoint("TOPRIGHT", r.cancel, "BOTTOMRIGHT", 0, -4); r.who.label:SetText("Pick someone")
    r.plus = ns.UI.Button(r, "+1 point", 72, function()
      if not r.pick then return ns.Print("Pick someone first.") end
      if r.item.kind == "race" then
        if not Ct.Across(r.item, r.pick) then ns.Print(r.pick .. " already finished.") end
        return
      end
      SetScore(r.item, r.pick, ((r.item.scores or {})[r.pick] or 0) + 1)
    end)
    r.plus:SetHeight(22); r.plus:SetPoint("TOPRIGHT", r.who, "BOTTOMRIGHT", 0, -4)
    r.minus = ns.UI.Button(r, "-1", 50, function()
      if not r.pick then return end
      if r.item.kind == "race" then return Ct.TakeOut(r.item, r.pick) end
      SetScore(r.item, r.pick, math.max(0, ((r.item.scores or {})[r.pick] or 0) - 1))
    end)
    r.minus:SetHeight(22); r.minus:SetPoint("RIGHT", r.plus, "LEFT", -4, 0)
    r.next = ns.UI.Button(r, "Show me where", 110, function() Ct.ShowNext(r.item) end)
    r.next:SetHeight(22); r.next:SetPoint("BOTTOMLEFT", r, "BOTTOMLEFT", 256, 6)
    r.next.tip = "Marks your next check-in on the map."
  end, function(r, o)
    local running = Ct.Running(o)
    local ended = o.state == "open" and time() >= (o.ends or 0)
    r.title:SetText(GOLD .. o.title .. "|r  " .. GREY .. (Ct.KINDS[o.kind] or "") .. "|r" .. (o.prize and ("  prize: " .. o.prize) or ""))
    local status = o.state == "done" and (GREEN .. "Winner: " .. (o.winner or "?") .. "|r")
      or o.state == "cancelled" and (GREY .. "cancelled|r")
      or ended and (GOLD .. "Time's up! An officer announces the winner.|r")
      or ("ends in " .. math.max(1, math.floor(((o.ends or 0) - time()) / 60)) .. " min")
    local extra = ""
    if o.kind == "hunt" then
      local n, got = Ct.Found(o)
      local parts = {}
      for _, it in ipairs(o.items or {}) do parts[#parts + 1] = (got[it] and GREEN or GREY) .. it .. "|r" end
      extra = "  You have " .. n .. "/" .. #(o.items or {}) .. ": " .. table.concat(parts, ", ")
    elseif o.kind == "race" and o.stops then
      local names, n = {}, Ct.Leg((o.scores or {})[ns.Me()])
      for i, st in ipairs(o.stops) do names[i] = (i <= n and GREEN or GREY) .. i .. " " .. (Ct.Stop(st) or { name = "?" }).name .. "|r" end
      extra = "  " .. table.concat(names, " > ")
    elseif o.kind == "fish" then
      extra = "  Your fish: " .. ((ns.db.settings.fishCount or {})[o.id] or 0)
    end
    r.info:SetText(status .. GREY .. extra .. "|r")
    local lines = {}
    for i, e in ipairs(Ct.Board(o)) do
      if i > 5 then break end
      local score = "  " .. e.score
      if o.kind == "race" then
        local n, secs = Ct.Leg(e.score)
        score = "  " .. (n >= Ct.Legs(o) and "" or n .. "/" .. Ct.Legs(o) .. " at ") .. Ct.Time(secs)
      end
      lines[#lines + 1] = (i == 1 and GOLD or "|cffffffff") .. i .. ". " .. e.name .. score .. "|r"
    end
    r.board:SetText(#lines > 0 and table.concat(lines, "\n") or (GREY .. (o.kind == "race" and "Nobody's in yet.|r" or "No scores yet.|r")))
    local racing = o.kind == "race" and running and o.stops ~= nil
    r.next:SetShown(racing); r.rules:SetHeight(racing and 44 or 74)
    r.rules:SetText(o.rules and (GOLD .. "Rules:|r " .. o.rules) or "")
    local off = ns.IsOfficer() and o.state == "open"
    r.finish:SetShown(off); r.cancel:SetShown(off)
    local hand = off and (o.kind == "custom" or o.kind == "race")
    r.plus.label:SetText(o.kind == "race" and (o.stops and "Check in" or "Finished") or "+1 point"); r.minus.label:SetText(o.kind == "race" and "Undo" or "-1")
    r.who:SetShown(hand); r.plus:SetShown(hand); r.minus:SetShown(hand)
  end)
  ui.list.panel:SetPoint("TOPLEFT", form, "BOTTOMLEFT", 0, -6)
  ui.list.panel:SetPoint("BOTTOMRIGHT", 0, 0)
end, function()
  local off = ns.IsOfficer()
  ui.form:SetShown(off)
  ui.list.panel:ClearAllPoints()
  if off then ui.list.panel:SetPoint("TOPLEFT", ui.form, "BOTTOMLEFT", 0, -6) else ui.list.panel:SetPoint("TOPLEFT", ui.sub, "BOTTOMLEFT", 0, -8) end
  ui.list.panel:SetPoint("BOTTOMRIGHT", 0, 0)
  ui.sub:SetText(off and "Pick what kind, then give it a name, a prize and some rules. Everyone in the guild hears about it when you start it."
    or "Fishing derbies and scavenger hunts count themselves: just play. An officer keeps score for the rest. The leaderboard updates for everyone.")
  ui.list:SetData(Ct.List(), "No contests right now.")
end, 70)
