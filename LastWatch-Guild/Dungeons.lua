-- Last Watch: the dungeon guide. (1.30.0)
-- Every dungeon with its levels, where the door is, and what has dropped there. Nobody typed the drops in: when a boss dies and
-- something good comes out of it, every add-on in the group writes down what and who dropped it, and the guild shares one list
-- (kind "drop"). So it fills in as we play, with WoW Forever's own loot.
local _, ns = ...
local IsInGuild = ns.InGuild              -- Last Watch only (Core.lua)
local GL, Bd = ns.GuildLife, ns.Board
local GOLD, GREY = GL.GOLD, GL.GREY
local D = {}
ns.Dungeons = D

local function Plain(v) if type(v) == "string" and not (issecretvalue and issecretvalue(v)) and v ~= "" then return ns.Line(v) end end

Bd.Define("drop", {
  fields = { item = { "n", 1, 9999999 }, name = { "s", 80 }, boss = { "s", 50 }, where = { "s", 40 }, q = { "n", 2, 6 } },
  may = function(new, old, who)
    if new.gone then return Bd.IsOfficerName(who) or (old or new).by == who end
    return (new.by == who or Bd.IsOfficerName(who)) and new.item ~= nil and new.name ~= nil and new.where ~= nil and new.id == "d#" .. new.item
  end,
  onChange = function() D.list = nil end,
})

-- { item, name, boss, where, q }, best quality first.
function D.Drops(where)
  if not D.list then
    D.list = {}
    for _, o in ipairs(Bd.List("drop")) do D.list[o.where] = D.list[o.where] or {}; table.insert(D.list[o.where], o) end
    for _, l in pairs(D.list) do table.sort(l, function(a, b) if a.boss ~= b.boss then return (a.boss or "~") < (b.boss or "~") end return a.name < b.name end) end
  end
  return D.list[where] or {}
end

-- The game's name for the place, as our list has it ("Deadmines" is "The Deadmines").
local function Named(name)
  name = Plain(name)
  if not name then return nil end
  local function Key(s) return (s:lower():gsub("^the ", ""):gsub("[^%a]", "")) end
  local k = Key(name)
  for _, d in ipairs(ns.Reader.DUNGEONS) do if Key(d[1]) == k then return d[1] end end
  for _, r in ipairs(ns.Runs.RAIDS) do if Key(r) == k then return r end end
  for _, d in ipairs(ns.Reader.DUNGEONS) do if k:find(Key(d[1]), 1, true) then return d[1] end end      -- "Scarlet Monastery - Library"
  return name
end
D._Named = Named

---------------------------------------------------------------------------
-- Writing down what drops
---------------------------------------------------------------------------
local boss                                  -- { name, t }
ns.On("ENCOUNTER_END", function(_, name, _, _, success)
  if success == 1 or success == true then boss = { name = Plain(name), t = GetTime() } end
end)
local function Inside()
  local ok, inside, kind = pcall(IsInInstance or function() end)
  if ok and inside and (kind == "party" or kind == "raid") then return Named(GetInstanceInfo and (GetInstanceInfo())) end
end
local function Gear(link)
  local fn = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
  if not fn then return false end
  local ok, _, _, _, loc, _, class = pcall(fn, link)
  return ok and (class == 2 or class == 4) and loc ~= "" and loc ~= "INVTYPE_NON_EQUIP_IGNORE" and loc ~= "INVTYPE_BODY" and loc ~= "INVTYPE_TABARD"
end
function D.Saw(link)
  if type(link) ~= "string" or (issecretvalue and issecretvalue(link)) or not IsInGuild() then return end
  local id = tonumber(link:match("item:(%d+)"))
  if not id or Bd.Get("drop", "d#" .. id) or not Gear(link) then return end
  local where = Inside()
  local from = boss and GetTime() - boss.t < 180 and boss.name or nil
  if not where or not from then return end           -- only what a boss dropped: the rest can fall anywhere
  ns.After(1.5 + math.random() * 6, function()        -- a group of five would all write it down at once
    if Bd.Get("drop", "d#" .. id) then return end
    local name, q = ns.ItemInfo(id)
    if not name or (q or 0) < 2 or name:find(" of the ") and q == 2 then return end
    Bd.Write("drop", "d#" .. id, { item = id, name = name, boss = from, where = where, q = q })
    ns.Log("drops", name .. " from " .. from .. " in " .. where)
  end)
end
ns.On("CHAT_MSG_LOOT", function(msg)
  if type(msg) ~= "string" or (issecretvalue and issecretvalue(msg)) then return end
  D.Saw(msg:match("(|c.-|Hitem:.-|h%[.-%]|h|r)") or msg:match("(|Hitem:.-|h%[.-%]|h)"))
end)
ns.On("LOOT_READY", function()
  for i = 1, (GetNumLootItems and GetNumLootItems() or 0) do D.Saw(GetLootSlotLink and GetLootSlotLink(i)) end
end)

---------------------------------------------------------------------------
-- The page: dungeons on the left, what's known about the one you picked on the right
---------------------------------------------------------------------------
local ui = {}
local QC = { [2] = "|cff1eff00", [3] = "|cff0070dd", [4] = "|cffa335ee", [5] = "|cffff8000" }
D.QC = QC
function D.All()
  local o = {}
  for _, d in ipairs(ns.Runs.DUNGEONS) do o[#o + 1] = { name = d[1], low = d[2], high = d[3], size = d[4] or 5 } end
  for _, r in ipairs(ns.Runs.RAIDS) do o[#o + 1] = { name = r, low = 60, high = 60, size = 40, raid = true } end
  return o
end
function D.Show(name) ui.pick = name; GL.Show("dungeons") end

GL.Add("dungeons", "Dungeon guide", "Interface\\Icons\\INV_Misc_Book_07", function(p)
  local h = GL.Text(p, "GameFontNormalLarge"); h:SetPoint("TOPLEFT", 4, -4); h:SetText("Dungeon guide")
  ui.left = GL.List(p, 24, function(r)
    r:EnableMouse(true)
    r.name = GL.Text(r, "GameFontHighlightSmall"); r.name:SetPoint("LEFT", 6, 0); r.name:SetPoint("RIGHT", -46, 0); r.name:SetWordWrap(false)
    r.lv = GL.Text(r, "GameFontDisableSmall"); r.lv:SetPoint("RIGHT", -6, 0)
    r:SetScript("OnMouseUp", function() ui.pick = r.item.name; GL.Refresh("dungeons") end)
  end, function(r, d)
    local lvl = UnitLevel("player") or 1
    local fits = lvl >= d.low - 1 and lvl <= d.high + 1
    r.name:SetText((d.name == ui.pick and GOLD or fits and "|cff40ff40" or lvl < d.low and "|cffffffff" or GREY) .. d.name .. "|r")
    r.lv:SetText(d.raid and "raid" or d.low .. "-" .. d.high)
    r.bg:SetColorTexture(1, 1, 1, d.name == ui.pick and 0.14 or 0.04)
  end)
  ui.left.panel:SetPoint("TOPLEFT", h, "BOTTOMLEFT", 0, -8); ui.left.panel:SetPoint("BOTTOMLEFT", 0, 0); ui.left.panel:SetWidth(230)
  ui.title = GL.Text(p, "GameFontNormalLarge"); ui.title:SetPoint("TOPLEFT", ui.left.panel, "TOPRIGHT", 14, -4)
  ui.sub = GL.Text(p, "GameFontHighlightSmall", 0.85, 0.85, 0.85); ui.sub:SetPoint("TOPLEFT", ui.title, "BOTTOMLEFT", 0, -5); ui.sub:SetPoint("RIGHT", -6, 0)
  ui.door = ns.UI.Button(p, "Show the entrance", 140, function() ns.Places.Go(ns.Places.Dungeon(ui.pick)) end)
  ui.door:SetPoint("TOPLEFT", ui.sub, "BOTTOMLEFT", 0, -8); ui.door.tip = "Opens your map on it and marks the spot."
  ui.group = ns.UI.Button(p, "Find me a group", 130, function() ns.Ping.Find() end); ui.group:SetPoint("LEFT", ui.door, "RIGHT", 6, 0)
  ui.runs = ns.UI.Button(p, "Runs", 70, function() GL.Show("runs") end); ui.runs:SetPoint("LEFT", ui.group, "RIGHT", 6, 0); ui.runs.tip = "Sign up for a run, or post one."
  ui.right = GL.List(p, 26, function(r)
    r:EnableMouse(true)
    r.icon = r:CreateTexture(nil, "ARTWORK"); r.icon:SetSize(18, 18); r.icon:SetPoint("LEFT", 4, 0); r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    r.name = GL.Text(r, "GameFontHighlightSmall"); r.name:SetPoint("LEFT", r.icon, "RIGHT", 6, 0); r.name:SetPoint("RIGHT", -130, 0); r.name:SetWordWrap(false)
    r.boss = GL.Text(r, "GameFontDisableSmall"); r.boss:SetPoint("RIGHT", -6, 0); r.boss:SetWidth(122); r.boss:SetJustifyH("RIGHT"); r.boss:SetWordWrap(false)
    r:SetScript("OnEnter", function(self)
      if not self.item then return end
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      if not pcall(GameTooltip.SetHyperlink, GameTooltip, "item:" .. self.item.item) then GameTooltip:SetText(self.item.name) end
      GameTooltip:Show()
    end)
    r:SetScript("OnLeave", function() GameTooltip:Hide() end)
  end, function(r, o)
    r.icon:SetTexture(GetItemIcon and GetItemIcon(o.item) or "Interface\\Icons\\INV_Misc_QuestionMark")
    local up = ns.Upgrades and ns.Upgrades.Better(o.item)
    r.name:SetText((QC[o.q] or "") .. o.name .. "|r" .. (up and "  |cff40ff40upgrade for you|r" or ""))
    r.boss:SetText(o.boss or "")
  end)
  ui.right.panel:SetPoint("TOPLEFT", ui.door, "BOTTOMLEFT", -4, -8); ui.right.panel:SetPoint("BOTTOMRIGHT", 0, 0)
end, function()
  local all, lvl = D.All(), UnitLevel("player") or 1
  if not ui.pick then for _, d in ipairs(all) do if lvl >= d.low and lvl <= d.high then ui.pick = d.name; break end end; ui.pick = ui.pick or all[1].name end
  ui.left:SetData(all)
  for _, d in ipairs(all) do
    if d.name == ui.pick then
      ui.title:SetText(d.name)
      local n = 0
      for _, m in ipairs(ns.UI.Roster()) do if m.online and (m.level or 0) >= d.low and (m.level or 0) <= d.high and m.name ~= ns.Me() then n = n + 1 end end
      ui.sub:SetText((d.raid and "Raid, level 60" or "Levels " .. d.low .. " to " .. d.high) .. " · " .. (n == 0 and "nobody the right level is on" or n .. (n == 1 and " guildie" or " guildies") .. " the right level on now"))
      ui.door:SetEnabled(ns.Places.Dungeon(d.name) ~= nil)
    end
  end
  ui.right:SetData(D.Drops(ui.pick), "Nobody has written down a drop here yet. It fills in when a group with the add-on kills a boss.")
end, 26)

ns.Find.Add("dungeons", function(words)
  local out = {}
  for _, d in ipairs(D.All()) do
    local s = ns.Find.Score(d.name, words, "dungeon guide loot drops")
    if s then out[#out + 1] = { title = d.name .. " guide", note = (d.raid and "Raid" or "Level " .. d.low .. " to " .. d.high) .. ", what drops and where it is", icon = "Interface\\Icons\\INV_Misc_Book_07", score = s + 0.3, go = function() D.Show(d.name) end } end
  end
  for _, o in ipairs(Bd.List("drop")) do
    local s = ns.Find.Score(o.name, words)
    if s then out[#out + 1] = { title = o.name, note = "Drops from " .. (o.boss or "a boss") .. " in " .. o.where, icon = GetItemIcon and GetItemIcon(o.item), score = s + 0.1, tip = o.item, go = function() D.Show(o.where) end } end
  end
  return out
end)
function D.Status() return #Bd.List("drop") .. " drops known" end
