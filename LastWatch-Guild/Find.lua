-- Last Watch: find anything. (1.30.0)
-- One box that looks through everything the add-on knows: guildies, what the guild can make, the guild bank, places on the map,
-- the Grudge List, runs, and the pages of the window itself. Click a line (or press Enter for the top one) and it takes you
-- straight there. Each kind of thing is a "source" below, so a new feature joins the search by adding one with F.Add.
local _, ns = ...
local IsInGuild = ns.InGuild              -- Last Watch only (Core.lua)
local GL = ns.GuildLife
local F = {}
ns.Find = F

local ICON = "Interface\\Icons\\"
local MAX = 9
local sources = {}
-- key, look(words, text) -> list of { title, note, icon, score, go = function, tip = item id }
function F.Add(key, look) sources[#sources + 1] = { key = key, look = look } end

-- 3 when it starts with what was typed, 2 when a word in it does, 1 when it's in there somewhere, nil when it isn't.
local function Score(name, words, more)
  local low, all, s = name:lower(), (name .. " " .. (more or "")):lower(), 0
  for _, w in ipairs(words) do
    if not all:find(w, 1, true) then return nil end
    local at = low:find(w, 1, true)
    s = s + (at == 1 and 3 or at and low:sub(at - 1, at - 1):find("[%s'%-]") and 2 or 1)
  end
  return s / #words
end
F.Score = Score

local function Tab(i)
  if not (LastWatchFrame and LastWatchFrame:IsShown()) then ns.ToggleWindow() end
  ns.UI.ShowTab(i)
end

-- The window's own pages, with the words people would type for them.
local PAGES = {
  { "Find a crafter", "who can make craft recipe profession", 1 }, { "Orders", "crafting request make ask tip", 6 }, { "Guild bank", "gold shelves ask items ledger gifts", 7 },
  { "Members", "guild roster gear alts inspect", 2 }, { "Party up", "group tank healer damage level lfg", 9 }, { "My character", "main alt stats", 3 },
  { "Raid", "loot points ep gp standings bid", 4 }, { "Rules", "handbook", 8 },
}
local LIFE = {
  help = "hand ganked elite call", grudge = "horde ganker enemy pvp", map = "where guildies share", kills = "skull hotspot pvp", runs = "dungeon sign up group", together = "groups saved lockout",
  mentors = "new recruit teach", onyxia = "attunement drakefire", prep = "raid ready consumables", bounty = "jobs bounties", contests = "race fishing derby scavenger prize",
  dungeons = "loot drops boss guide", upgrades = "gear better best advisor item", needs = "darkmoon faire reputation rep ticket paw pelt tail plume cards deck jubling timbermaw argent dawn thorium keep sell", camp = "campfire buff fire profession", left = "note warning tip meeting place", settings = "switch option turn off helpers tour info bar repair guild bank gold cursor sword mouse class level", milestones = "leaderboard most who", busy = "when online hours",
}
F.Add("pages", function(words)
  local out = {}
  for _, p in ipairs(PAGES) do
    local s = Score(p[1], words, p[2])
    if s then out[#out + 1] = { title = p[1], note = "Open this page", icon = ICON .. "INV_Misc_Note_01", score = s + 0.5, go = function() Tab(p[3]) end } end
  end
  for _, e in ipairs(GL.Sections()) do
    local s = Score(e.label, words, LIFE[e.key])
    if s then out[#out + 1] = { title = e.label, note = "Guild life", icon = e.icon, score = s + 0.5, go = function() GL.Show(e.key) end } end
  end
  return out
end)

F.Add("people", function(words)
  local out = {}
  for _, m in ipairs(ns.UI.Roster()) do
    local s = Score(m.name, words)
    if s then
      out[#out + 1] = { title = GL.ClassColor(m.class) .. m.name .. "|r", note = (m.level and ("Level " .. m.level .. ", ") or "") .. (m.online and "online now" or "not on"),
        icon = ICON .. "INV_Misc_GroupLooking", score = s + (m.online and 0.6 or 0.3), go = function() ns.UI.ShowMember(m.name) end }
    end
  end
  return out
end)

F.Add("recipes", function(words, text)
  local out = {}
  for _, h in ipairs(ns.UI.Search(words[1])) do
    local s = Score(h.recipe, words, h.prof)
    if s then
      local id = ns.Orders.ItemFor(h.recipe, h.prof)
      out[#out + 1] = { title = h.recipe, note = h.prof .. ": " .. h.who[1].name .. (#h.who > 1 and (" and " .. (#h.who - 1) .. " more can make it") or " can make it"),
        icon = id and GetItemIcon and GetItemIcon(id) or ICON .. "INV_Hammer_20", score = s, tip = id, go = function() ns.OrdersUI.OpenForm(h.recipe, h.prof) end }
    end
  end
  return out
end)

F.Add("bank", function(words)
  local out, s = {}, ns.Bank.Shelves()
  for _, e in ipairs(s and s.items or {}) do
    local name = ns.ItemInfo(e.id) or e.name
    local sc = name and (e.n or 0) > 0 and Score(name, words)
    if sc then
      out[#out + 1] = { title = name, note = e.n .. " in the guild bank. Click to ask for it", icon = GetItemIcon and GetItemIcon(e.id) or ICON .. "INV_Misc_Bag_10_Blue",
        score = sc + 0.2, tip = e.id, go = function() ns.BankUI.OpenAsk(e.id) end }
    end
  end
  return out
end)

F.Add("places", function(words)
  local PL, out, seen = ns.Places, {}, {}
  -- "nearest" needs no name: "mailbox", "inn", "mage trainer"
  for _, k in ipairs(PL.KINDS) do
    local s = k[1] ~= "rare" and k[1] ~= "class" and k[1] ~= "prof" and Score("Nearest " .. k[3], words, k[2])
    if s then out[#out + 1] = { title = "Nearest " .. k[3], note = "Puts it on your map", icon = PL.Picture(k[1]), score = s + 0.8, go = function() PL.GoNearest(k[1]) end } end
  end
  for _, p in ipairs(PL.All()) do
    if PL.Fits(p, true) then
      if p.kind == "class" or p.kind == "prof" then
        local t = PL.Title(p)
        if not seen[t] then
          seen[t] = true
          local s = Score("Nearest " .. t, words)
          if s then out[#out + 1] = { title = "Nearest " .. t:sub(1, 1):lower() .. t:sub(2), note = "Puts them on your map", icon = PL.Picture(p.kind), score = s + 0.8, go = function() PL.GoNearest(p.kind, p.what) end } end
        end
      end
      local s = p.name ~= "" and p.kind ~= "forge" and Score(p.name, words)
      if s then
        out[#out + 1] = { title = p.name, note = PL.Title(p) .. (p.what ~= "" and (p.kind == "rare" or p.kind == "dungeon") and (", level " .. p.what) or "") .. (ns.GuildMap.MapName(p.m) and (", " .. ns.GuildMap.MapName(p.m)) or ""),
          icon = PL.Picture(p.kind), score = s + (p.kind == "dungeon" and 0.4 or 0), go = function() PL.Go(p) end }
      end
    end
  end
  return out
end)

F.Add("grudges", function(words)
  local out = {}
  for _, o in ipairs(ns.Board.List("grudge")) do
    local s = Score(o.name or "", words)
    if s then out[#out + 1] = { title = "|cffff6060" .. o.name .. "|r", note = "On the Grudge List", icon = ICON .. "Ability_Rogue_FeignDeath", score = s + 0.4, go = function() GL.Show("grudge") end } end
  end
  return out
end)

F.Add("runs", function(words)
  local out = {}
  for _, o in ipairs(ns.Runs.List()) do
    local s = Score(o.what or "", words, "run")
    if s then out[#out + 1] = { title = o.what .. " run", note = ns.Runs.When(o.at) .. ", by " .. o.by, icon = ICON .. "INV_Misc_Key_03", score = s + 0.9, go = function() GL.Show("runs") end } end
  end
  return out
end)

function F.Look(text)
  local words = {}
  for w in tostring(text or ""):lower():gmatch("%S+") do if #words < 6 then words[#words + 1] = w end end
  if #words == 0 or #table.concat(words) < 2 then return {}, 0 end
  local all = {}
  for _, s in ipairs(sources) do
    ns.Safe("find " .. s.key, function() for _, r in ipairs(s.look(words, text) or {}) do r.n = #all; all[#all + 1] = r end end)
  end
  table.sort(all, function(a, b) if a.score ~= b.score then return a.score > b.score end if #a.title ~= #b.title then return #a.title < #b.title end return a.n < b.n end)
  local out = {}
  for i = 1, math.min(MAX, #all) do out[i] = all[i] end
  return out, #all
end

---------------------------------------------------------------------------
-- The box
---------------------------------------------------------------------------
local f, hits, at = nil, {}, 1
local ROW = 40
local function Lit() for i, r in ipairs(f.rows) do r.sel:SetShown(i == at and hits[i] ~= nil) end end
local function Pick(i)
  local h = hits[i]
  if not h then return end
  f:Hide()
  ns.Log("find", "picked " .. ns.Clean(h.title:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")))
  ns.Safe("find go", h.go)
end
local function Fill()
  local text = f.box:GetText() or ""
  local total
  hits, total = F.Look(text)
  at = 1
  for i, r in ipairs(f.rows) do
    local h = hits[i]
    r:SetShown(h ~= nil)
    if h then
      r.icon:SetTexture(h.icon); r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
      r.title:SetText(h.title); r.note:SetText(h.note)
      r.tip = h.tip
    end
  end
  f.empty:SetText(#hits > 0 and "" or #text < 2 and "Try a name, \"mailbox\", \"bag\", \"Deadmines\" or \"mage trainer\"." or "Nothing by that name. Try another word.")
  f.more:SetText(total > #hits and ("and " .. (total - #hits) .. " more. Keep typing to narrow it down.") or "")
  f:SetHeight(76 + math.max(1, #hits) * ROW + (total > #hits and 20 or 0))
  Lit()
end
local function Make()
  local U = ns.UI
  f = CreateFrame("Frame", "LastWatchFind", UIParent, U.BT)
  f:SetSize(480, 116); f:SetPoint("TOP", UIParent, "CENTER", 0, 230)
  f:SetFrameStrata("DIALOG"); f:SetToplevel(true); f:SetClampedToScreen(true); f:EnableMouse(true)
  f:SetMovable(true); f:RegisterForDrag("LeftButton"); f:SetScript("OnDragStart", f.StartMoving); f:SetScript("OnDragStop", f.StopMovingOrSizing)
  U.Skin(f, U.NAVY, U.GOLDC, 16)
  tinsert(UISpecialFrames, "LastWatchFind")
  local crest = f:CreateTexture(nil, "ARTWORK"); ns.SetCrest(crest); crest:SetSize(24, 24); crest:SetPoint("TOPLEFT", 14, -10)
  local h = GL.Text(f, "GameFontNormalLarge"); h:SetPoint("LEFT", crest, "RIGHT", 8, 0); h:SetText("Find anything")
  local x = CreateFrame("Button", nil, f, "UIPanelCloseButton"); x:SetPoint("TOPRIGHT", -2, -2)
  f.box = U.SearchBox(f, 452, "A guildie, an item, a place...", function() if f.rows then Fill() end end)
  f.box:SetPoint("TOPLEFT", 14, -40)
  f.box:SetScript("OnEnterPressed", function() Pick(at) end)
  f.box:SetScript("OnEscapePressed", function() f:Hide() end)
  f.box:SetScript("OnKeyDown", function(_, key)
    if key == "DOWN" and at < #hits then at = at + 1; Lit() elseif key == "UP" and at > 1 then at = at - 1; Lit() end
  end)
  f.empty = GL.Text(f, "GameFontDisable"); f.empty:SetPoint("TOPLEFT", 20, -82); f.empty:SetPoint("RIGHT", -16, 0)
  f.more = GL.Text(f, "GameFontDisableSmall"); f.more:SetPoint("BOTTOMLEFT", 20, 10)
  f.rows = {}
  for i = 1, MAX do
    local r = CreateFrame("Button", nil, f)
    r:SetSize(452, ROW - 2); r:SetPoint("TOPLEFT", 14, -72 - (i - 1) * ROW)
    r.sel = r:CreateTexture(nil, "BACKGROUND"); r.sel:SetAllPoints(); r.sel:SetColorTexture(U.GOLDC[1], U.GOLDC[2], U.GOLDC[3], 0.2)
    r.icon = r:CreateTexture(nil, "ARTWORK"); r.icon:SetSize(28, 28); r.icon:SetPoint("LEFT", 6, 0)
    r.title = GL.Text(r, "GameFontNormal"); r.title:SetPoint("TOPLEFT", 42, -4); r.title:SetPoint("RIGHT", -6, 0); r.title:SetWordWrap(false)
    r.note = GL.Text(r, "GameFontHighlightSmall"); r.note:SetPoint("TOPLEFT", r.title, "BOTTOMLEFT", 0, -3); r.note:SetPoint("RIGHT", -6, 0); r.note:SetWordWrap(false)
    r:SetScript("OnClick", function() Pick(i) end)
    r:SetScript("OnEnter", function(self)
      at = i; Lit()
      if self.tip then GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); pcall(GameTooltip.SetHyperlink, GameTooltip, "item:" .. self.tip); GameTooltip:Show() end
    end)
    r:SetScript("OnLeave", function() GameTooltip:Hide() end)
    r:Hide()
    f.rows[i] = r
  end
  f:SetScript("OnShow", function() f.box:SetText(""); Fill(); f.box:SetFocus() end)
  f:Hide()
end
function F.Open(text)
  if ns.InOtherGuild() or not IsInGuild() then return ns.ToggleWindow() end      -- that says why
  if not f then Make() end
  if f:IsShown() and not text then return f:Hide() end
  f:Show()
  if text and text ~= "" then f.box:SetText(text); Fill() end
end
F._Hits = function() return hits end
ns.Command("find", "find anything: a guildie, an item, a place, e.g. /lw find mailbox", function(text) F.Open(text or "") end)
BINDING_NAME_LASTWATCH_FIND = "Find anything"
