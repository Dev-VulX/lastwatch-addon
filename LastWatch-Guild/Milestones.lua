-- Last Watch: guild milestones (1.17.0). Running totals for the whole guild, added up from everyone's
-- Last Watch stats. The same numbers go on lastwatch.gg's Hall of Heroes with each officer upload.
-- 1.29.0: click one to see who's done the most. Numbers that jumped more than they should have are marked (Watch.lua).
local _, ns = ...
local GetNumGuildMembers = ns.GuildCount   -- Last Watch only (Core.lua)
local GL = ns.GuildLife
local GOLD, GREY = GL.GOLD, GL.GREY

local ROWS = {
  { "hordeSlain", "Horde slain" }, { "mobKills", "Monsters slain" }, { "quests", "Quests completed" },
  { "dungeonBosses", "Dungeon bosses defeated" }, { "raidBosses", "Raid bosses defeated" }, { "epicsWon", "Epics won" },
  { "level60", "Members at level 60" }, { "maxedProfessions", "Professions mastered" }, { "fish", "Fish caught" },
  { "miles", "Miles traveled" }, { "gold", "Gold looted" }, { "deaths", "Deaths (we got back up)" },
}

local function Big(n)
  n = math.floor(n or 0)
  local s = tostring(n)
  while true do local k; s, k = s:gsub("^(%d+)(%d%d%d)", "%1,%2"); if k == 0 then break end end
  return s
end

local function Totals()
  local roster, inGuild = {}, {}
  for i = 1, (GetNumGuildMembers() or 0) do
    local n, _, _, level = GetGuildRosterInfo(i)
    if n then local s = ns.Short(n); roster[#roster + 1] = { name = s, level = level }; inGuild[s] = true end
  end
  if #roster == 0 then inGuild[ns.Me()] = true; roster[1] = { name = ns.Me(), level = UnitLevel("player") } end
  return ns.Export.Milestones(roster, inGuild)
end

-- Everybody's number for one milestone, most first: { name, n, class, odd = what doesn't add up }.
local M = {}
ns.Milestones = M
function M.Board(key)
  local list, inGuild = {}, {}
  for i = 1, (GetNumGuildMembers() or 0) do
    local n, _, _, level, _, _, _, _, _, _, class = GetGuildRosterInfo(i)
    if n then n = ns.Short(n); inGuild[n] = { level = level, class = class } end
  end
  if not next(inGuild) then inGuild[ns.Me()] = { level = UnitLevel("player") } end
  if key == "level60" then
    for name, g in pairs(inGuild) do if (g.level or 0) > 0 then list[#list + 1] = { name = name, n = g.level, class = g.class } end end
  else
    local def = ns.Watch.KEYS[key]
    for name, r in pairs(ns.db.members) do
      if inGuild[name] and r.source ~= "inspect" then
        local n = 0
        if key == "maxedProfessions" then
          for pname, p in pairs(r.profs or {}) do if pname ~= "Lockpicking" and (p.skill or 0) >= 300 then n = n + 1 end end
        elseif def and type(r.stats) == "table" then n = def.value(r, r.stats) end
        n = math.floor(n)
        if n > 0 then list[#list + 1] = { name = name, n = n, class = r.class or inGuild[name].class, odd = def and ns.Watch.About(name, key) or nil } end
      end
    end
  end
  table.sort(list, function(a, b) if a.n ~= b.n then return a.n > b.n end return a.name < b.name end)
  local place = 0
  for i, e in ipairs(list) do if i == 1 or e.n ~= list[i - 1].n then place = i end e.place = place end
  return list
end

local function RepId(key) return type(key) == "string" and tonumber(key:match("^rep:(%d+)$")) end
local function Unit(key, n) return key == "gold" and (Big(n) .. "g") or key == "level60" and ("level " .. n) or Big(n) end
local MEDAL = { "|cffffd700", "|cffc9d1d9", "|cffd08a4e" }

local ms = {}
local function Clickable(r, fn, tip)
  r:EnableMouse(true)
  r.hl = r:CreateTexture(nil, "BORDER"); r.hl:SetAllPoints(); r.hl:SetColorTexture(1, 0.82, 0, 0.08); r.hl:Hide()
  r:SetScript("OnEnter", function(self) self.hl:Show(); if tip then tip(self) end end)
  r:SetScript("OnLeave", function(self) self.hl:Hide(); GameTooltip:Hide() end)
  if fn then r:SetScript("OnMouseUp", function(self) fn(self.item) end) end
end

local function PersonTip(r)
  local e = r.item
  if RepId(ms.open) or ms.open == "reppoints" then return end
  GameTooltip:SetOwner(r, "ANCHOR_CURSOR")
  GameTooltip:SetText(e.name, 1, 0.82, 0)
  local days = ns.Watch.Days(e.name, ms.open, 6)
  if #days > 0 then
    GameTooltip:AddLine("What your add-on has seen:", 0.85, 0.85, 0.85)
    for _, d in ipairs(days) do GameTooltip:AddDoubleLine(date("%b %d", d.day * 86400 + 43200), Unit(ms.open, d.n), 0.7, 0.7, 0.7, 1, 1, 1) end
  elseif e.name ~= ns.Me() and ms.open ~= "level60" and ms.open ~= "maxedProfessions" then
    GameTooltip:AddLine("Your add-on hasn't been on with them yet, so it has nothing of its own to compare.", 0.7, 0.7, 0.7, true)
  end
  for _, o in ipairs(e.odd or {}) do
    local saw = {}
    for name in pairs(o.saw or {}) do saw[#saw + 1] = name end
    table.sort(saw)
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine("Worth a look: " .. ns.Watch.Say(o), 1, 0.6, 0.2, true)
    GameTooltip:AddLine((o.why == "file" and "Noticed by their own add-on" or "Seen by " .. table.concat(saw, ", ", 1, math.min(6, #saw)) .. (#saw > 6 and (" and " .. (#saw - 6) .. " more") or "")) ..
      ", " .. date("%b %d", o.at or 0) .. ". It could be a glitch, so ask first.", 0.7, 0.7, 0.7, true)
  end
  GameTooltip:Show()
end

GL.Add("milestones", "Milestones", "Interface\\Icons\\INV_Misc_Trophy_Argent", function(p)
  ms.h = GL.Text(p, "GameFontNormalLarge"); ms.h:SetPoint("TOPLEFT", 4, -4)
  ms.sub = GL.Text(p, "GameFontHighlightSmall", 0.85, 0.85, 0.85)
  ms.sub:SetPoint("TOPLEFT", ms.h, "BOTTOMLEFT", 0, -6); ms.sub:SetPoint("RIGHT", -100, 0)
  ms.back = ns.UI.Button(p, "Back", 80, function() ms.open = RepId(ms.open) and "rep" or nil; ms.Fill() end); ms.back:SetPoint("TOPRIGHT", -4, -4)
  ms.list = GL.List(p, 26, function(r)
    r.l = GL.Text(r, "GameFontHighlight"); r.l:SetPoint("LEFT", 10, 0)
    r.go = GL.Text(r, "GameFontDisableSmall"); r.go:SetPoint("RIGHT", -12, 0); r.go:SetText("See who >")
    r.v = GL.Text(r, "GameFontNormalLarge"); r.v:SetPoint("RIGHT", -90, 0); r.v:SetJustifyH("RIGHT")
    Clickable(r, function(it) ms.open = it.key; ms.Fill() end)
  end, function(r, it)
    r.l:SetText(it.label); r.v:SetText(GOLD .. it.value .. "|r")
  end)
  ms.board = GL.List(p, 28, function(r)
    r.place = GL.Text(r, "GameFontNormalLarge"); r.place:SetPoint("LEFT", 10, 0); r.place:SetWidth(40)
    r.name = GL.Text(r, "GameFontHighlight"); r.name:SetPoint("LEFT", 54, 0)
    r.n = GL.Text(r, "GameFontNormalLarge"); r.n:SetPoint("RIGHT", -12, 0); r.n:SetJustifyH("RIGHT")
    r.fine = ns.UI.Button(r, "It's fine", 74, function()
      local ok, why = ns.Watch.Fine(r.item.name)
      if not ok then ns.Print(why) end
      ms.Fill()
    end)
    r.fine:SetHeight(20); r.fine:SetPoint("RIGHT", -110, 0)
    r.fine.tip = "Checked, nothing wrong? This takes the mark off for everybody. Officers only, and never your own."
    r.odd = GL.Text(r, "GameFontHighlightSmall", 1, 0.6, 0.2); r.odd:SetPoint("RIGHT", -194, 0); r.odd:SetText("Worth a look")
    Clickable(r, nil, PersonTip)
  end, function(r, e)
    r.place:SetText((MEDAL[e.place] or GREY) .. e.place .. "|r")
    r.name:SetText(GL.ClassColor(e.class) .. e.name .. "|r" .. (e.name == ns.Me() and (GL.GREEN .. "  you|r") or ""))
    r.n:SetText(e.f and ns.Standing.Say(e.f) or (GOLD .. Unit(ms.open, e.n) .. "|r"))
    local odd = e.odd and #e.odd > 0
    r.odd:SetShown(odd and true or false)
    r.fine:SetShown(odd and ns.IsOfficer() and e.name ~= ns.Me() and true or false)
  end)
  for _, l in ipairs({ ms.list, ms.board }) do l.panel:SetPoint("TOPLEFT", ms.sub, "BOTTOMLEFT", 0, -8); l.panel:SetPoint("BOTTOMRIGHT", 0, 0) end
  function ms.Fill()
    local lists = ms.open == nil or ms.open == "rep"
    ms.back:SetShown(ms.open ~= nil); ms.list.panel:SetShown(lists); ms.board.panel:SetShown(not lists)
    if ms.open == "rep" then
      ms.h:SetText("Reputation")
      ms.sub:SetText("How far the guild has got with each faction. Click one to see who's furthest along.")
      local items = {}
      for _, b in ipairs((ns.Standing.Factions())) do
        items[#items + 1] = { key = "rep:" .. b.id, label = b.label, value = b.n > 0 and (b.n .. " exalted") or ns.Standing.WORDS[b.best.s] }
      end
      ms.list:SetData(items, "Nobody's reputation is here yet. It shows up as people log in with this version.")
      return
    end
    if ms.open == "reppoints" then
      ms.h:SetText("Reputation points")
      ms.sub:SetText("Everyone's points with every faction, added together. Most first.")
      ms.board:SetData((ns.Standing.Total()), "Nobody's on the board yet. It could be you.")
      return
    end
    local faction = RepId(ms.open)
    if faction then
      local l, name = ns.Standing.Board(faction), "Reputation"
      if l[1] then name = l[1].f.n end
      ms.h:SetText(name); ms.sub:SetText("Everyone in the guild, furthest along first.")
      ms.board:SetData(l, "Nobody's on the board yet. It could be you.")
      return
    end
    if ms.open then
      local label
      for _, row in ipairs(ROWS) do if row[1] == ms.open then label = row[2] end end
      ms.h:SetText(ms.open == "level60" and "Highest levels" or label)
      ms.sub:SetText(ms.open == "level60" and "Everyone in the guild, highest first." or
        "Who's done the most since installing Last Watch. Everybody's add-on keeps an eye on everybody else's numbers. Point at a name to see what yours has seen.")
      ms.board:SetData(M.Board(ms.open), "Nobody's on the board yet. It could be you.")
      return
    end
    local ok, t = pcall(Totals)
    if not ok then ns.LogError("milestones", t); return end
    ms.h:SetText("Guild milestones")
    ms.sub:SetText("Everything the guild has done together since installing Last Watch, from " .. t.counted ..
      " characters' stats. Click one to see who's done the most. " .. GREY .. "The same totals show on lastwatch.gg's Hall of Heroes.|r")
    local items = {}
    for _, row in ipairs(ROWS) do items[#items + 1] = { key = row[1], label = row[2], value = Big(t[row[1]]) } end
    items[#items + 1] = { key = "reppoints", label = "Reputation points", value = Big((select(2, ns.Standing.Total()))) }
    items[#items + 1] = { key = "rep", label = "Exalted with a faction", value = Big((select(2, ns.Standing.Factions()))) }
    ms.list:SetData(items, "")
  end
end, function() ms.Fill() end, 80)
function M.Open(key) ms.open = key; GL.Show("milestones") end
