-- Last Watch: guild contests (1.16.0).
--   Fishing derby: everyone's add-on counts the fish they catch while it runs. Most fish wins.
--   Scavenger hunt: officers list items; your add-on checks your bags and counts how many you've found.
--   Officer-scored: anything else (best screenshot, race to a spot). Officers give points by hand.
-- A leaderboard updates live for everyone; when it ends, an officer announces the winner in guild chat.
local _, ns = ...
local GL, Bd = ns.GuildLife, ns.Board
local GOLD, GREY, GREEN, RED = GL.GOLD, GL.GREY, GL.GREEN, GL.RED
local Ct = {}
ns.Contests = Ct

Ct.KINDS = { fish = "Fishing derby", hunt = "Scavenger hunt", custom = "Officer-scored" }

Bd.Define("contest", {
  fields = { kind = { "s", 10 }, title = { "s", 80 }, prize = { "s", 80 }, starts = { "n", 0, 4102444800 },
             ends = { "n", 0, 4102444800 }, items = { "list", 20, 60 }, scores = { "map", 200, 10 },
             state = { "s", 10 }, winner = { "s", 120 } },
  -- Officers run contests and can set anyone's score; members only post their own (fish and hunt are counted by their add-on).
  may = function(new, old, who)
    if Bd.IsOfficerName(who) then return Bd.OwnId(new) or old ~= nil end
    if not (old and old.state == "open" and (old.kind == "fish" or old.kind == "hunt")) then return false end
    return Bd.SameExcept(new, old, "scores", who)
  end,
  finished = function(o) return o.state == "done" or o.state == "cancelled" end,
  keepDays = 7,
  onChange = function(o, old, fromWire)
    if fromWire and not old and o.state == "open" then
      ns.Print(GOLD .. "New contest:|r " .. o.title .. " (" .. (Ct.KINDS[o.kind] or "") .. ")" .. (o.prize and (" · prize: " .. o.prize) or "") .. ". Guild life > Contests.")
    end
    if fromWire and old and o.state == "done" and old.state ~= "done" and o.winner then
      ns.Print(GOLD .. o.title .. " is over!|r Winner: " .. o.winner .. ".")
    end
  end,
})

function Ct.Running(o) local now = time(); return o.state == "open" and now >= (o.starts or 0) and now < (o.ends or 0) end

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

function Ct.Start(kind, title, prize, hours, items)
  if not ns.IsOfficer() then return ns.Print("Only officers start contests.") end
  title = (title or ""):gsub("^%s+", ""):gsub("%s+$", "")
  if title == "" then title = Ct.KINDS[kind] end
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
    starts = time(), ends = time() + (hours or 2) * 3600, items = list, scores = {}, state = "open" })
  if o then
    ns.Chat(("[Last Watch] Contest! %s%s, for the next %d hours.%s"):format(o.title, o.prize and (" (prize: " .. o.prize .. ")") or "",
      hours or 2, kind == "fish" and " Most fish caught wins!" or kind == "hunt" and (" Find: " .. table.concat(list, ", ") .. ".") or ""), "GUILD")
  end
  return o
end

function Ct.Finish(o)
  local board = Ct.Board(o)
  local top = board[1]
  local winners = {}
  for _, e in ipairs(board) do if top and e.score == top.score and e.score > 0 then winners[#winners + 1] = e.name end end
  local w = #winners > 0 and (table.concat(winners, " and ") .. " with " .. top.score) or "nobody this time"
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
  form:SetPoint("TOPLEFT", ui.sub, "BOTTOMLEFT", 0, -8); form:SetPoint("RIGHT", -4, 0); form:SetHeight(64)
  ui.form = form
  ui.kindDD = ns.UI.Dropdown(form, 160, function()
    local o = {}
    for _, k in ipairs({ "fish", "hunt", "custom" }) do o[#o + 1] = { label = Ct.KINDS[k], value = k, current = ui.kind == k } end
    return o
  end, function(v) ui.kind = v; ui.kindDD.label:SetText(Ct.KINDS[v]); ui.items:SetShown(v == "hunt") end)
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
  local go = ns.UI.Button(form, "Start it", 80, function()
    if Ct.Start(ui.kind, ui.title:GetText(), ui.prize:GetText(), ui.hours, ui.items:GetText()) then
      for _, b in ipairs({ ui.title, ui.prize, ui.items }) do b:SetText(""); b.Hint() end
    end
  end)
  go:SetPoint("TOPRIGHT", 0, -34)

  ui.list = GL.List(p, 120, function(r)
    r.title = GL.Text(r, "GameFontNormal"); r.title:SetPoint("TOPLEFT", 6, -5); r.title:SetPoint("RIGHT", -170, 0); r.title:SetWordWrap(false)
    r.info = GL.Text(r, "GameFontHighlightSmall"); r.info:SetPoint("TOPLEFT", r.title, "BOTTOMLEFT", 0, -3); r.info:SetPoint("RIGHT", -170, 0); r.info:SetWordWrap(false)
    r.board = GL.Text(r, "GameFontHighlightSmall"); r.board:SetPoint("TOPLEFT", r.info, "BOTTOMLEFT", 0, -6); r.board:SetPoint("RIGHT", -170, 0)
    r.board:SetJustifyV("TOP"); r.board:SetHeight(70); r.board:SetSpacing(2)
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
      SetScore(r.item, r.pick, ((r.item.scores or {})[r.pick] or 0) + 1)
    end)
    r.plus:SetHeight(22); r.plus:SetPoint("TOPRIGHT", r.who, "BOTTOMRIGHT", 0, -4)
    r.minus = ns.UI.Button(r, "-1", 40, function()
      if not r.pick then return end
      SetScore(r.item, r.pick, math.max(0, ((r.item.scores or {})[r.pick] or 0) - 1))
    end)
    r.minus:SetHeight(22); r.minus:SetPoint("RIGHT", r.plus, "LEFT", -4, 0)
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
    elseif o.kind == "fish" then
      extra = "  Your fish: " .. ((ns.db.settings.fishCount or {})[o.id] or 0)
    end
    r.info:SetText(status .. GREY .. extra .. "|r")
    local lines = {}
    for i, e in ipairs(Ct.Board(o)) do
      if i > 5 then break end
      lines[#lines + 1] = (i == 1 and GOLD or "|cffffffff") .. i .. ". " .. e.name .. "  " .. e.score .. "|r"
    end
    r.board:SetText(#lines > 0 and table.concat(lines, "\n") or (GREY .. "No scores yet.|r"))
    local off = ns.IsOfficer() and o.state == "open"
    r.finish:SetShown(off); r.cancel:SetShown(off)
    local hand = off and o.kind == "custom"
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
  ui.sub:SetText(off and "Start a fishing derby (fish are counted for everyone automatically), a scavenger hunt (your add-on checks bags) or a contest you score by hand."
    or "Fishing derbies and scavenger hunts count themselves: just play. The leaderboard updates for everyone.")
  ui.list:SetData(Ct.List(), "No contests right now.")
end, 70)
