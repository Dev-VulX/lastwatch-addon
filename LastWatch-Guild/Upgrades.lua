-- Last Watch: upgrades. (1.30.0)
-- For each thing you're wearing: is there something better you could get through the guild, where it is, and how long it stays the best.
-- It only looks at what we really know: the guild bank's shelves, what guildies can make, and what bosses have dropped for us.
-- "Better" adds up the game's own numbers on the item, counted by what your class and role use. It's a guide, not gospel, and says so.
local _, ns = ...
local GL = ns.GuildLife
local GOLD, GREY, GREEN = GL.GOLD, GL.GREY, GL.GREEN
local Up = {}
ns.Upgrades = Up

local SLOTS = {                             -- equip location -> your slots, and what to call it
  INVTYPE_HEAD = { 1, "Head" }, INVTYPE_NECK = { 2, "Neck" }, INVTYPE_SHOULDER = { 3, "Shoulders" }, INVTYPE_CHEST = { 5, "Chest" }, INVTYPE_ROBE = { 5, "Chest" },
  INVTYPE_WAIST = { 6, "Waist" }, INVTYPE_LEGS = { 7, "Legs" }, INVTYPE_FEET = { 8, "Feet" }, INVTYPE_WRIST = { 9, "Wrist" }, INVTYPE_HAND = { 10, "Hands" },
  INVTYPE_FINGER = { 11, "Ring", 12 }, INVTYPE_CLOAK = { 15, "Back" }, INVTYPE_2HWEAPON = { 16, "Weapon" }, INVTYPE_WEAPON = { 16, "Weapon" }, INVTYPE_WEAPONMAINHAND = { 16, "Weapon" },
  INVTYPE_SHIELD = { 17, "Off hand" }, INVTYPE_HOLDABLE = { 17, "Off hand" }, INVTYPE_WEAPONOFFHAND = { 17, "Off hand" },
  INVTYPE_RANGED = { 18, "Ranged" }, INVTYPE_RANGEDRIGHT = { 18, "Ranged" }, INVTYPE_THROWN = { 18, "Ranged" },
}
local ARMOR = { MAGE = 1, PRIEST = 1, WARLOCK = 1, ROGUE = 2, DRUID = 2, HUNTER = 3, SHAMAN = 3, WARRIOR = 4, PALADIN = 4 }
local function Set(s) local t = {} for n in s:gmatch("%d+") do t[tonumber(n)] = true end return t end
local WEAPON = {
  WARRIOR = Set("0 1 2 3 4 5 6 7 8 10 13 15 16 18"), PALADIN = Set("0 1 4 5 6 7 8"), HUNTER = Set("0 1 2 3 6 7 8 10 13 15 18"), ROGUE = Set("2 3 4 7 13 15 16 18"),
  PRIEST = Set("4 10 15 19"), SHAMAN = Set("0 1 4 5 10 13 15"), MAGE = Set("7 10 15 19"), WARLOCK = Set("7 10 15 19"), DRUID = Set("4 5 10 13 15"),
}
-- What a point is worth, by how you play.
local W = {
  tank   = { sta = 1.5, agi = 0.8, str = 0.6, armor = 0.06, def = 1.2, dodge = 8, parry = 8, block = 4, hit = 3, crit = 3, ap = 0.3, dps = 2 },
  bear   = { sta = 1.5, agi = 1.0, str = 0.8, armor = 0.10, def = 1.0, dodge = 8, hit = 3, crit = 4, ap = 0.4 },
  heal   = { int = 0.9, spi = 0.7, sta = 0.4, heal = 0.6, sp = 0.5, mp5 = 2.2, scrit = 4, armor = 0.005, dps = 0.1 },
  caster = { int = 0.7, spi = 0.3, sta = 0.4, sp = 1.0, heal = 0, mp5 = 1.0, scrit = 7, shit = 8, armor = 0.005, dps = 0.1 },
  str    = { str = 1.6, agi = 0.8, sta = 0.4, ap = 0.7, crit = 12, hit = 12, armor = 0.01, dps = 4 },
  agi    = { agi = 1.6, str = 0.7, sta = 0.4, ap = 0.7, crit = 12, hit = 12, armor = 0.01, dps = 4 },
  cat    = { agi = 1.4, str = 1.4, sta = 0.4, ap = 0.7, crit = 12, hit = 10, armor = 0.01 },
  hunter = { agi = 1.6, int = 0.3, sta = 0.4, ap = 0.6, crit = 12, hit = 12, armor = 0.01, dps = 1, rdps = 4 },
}
local KEY = {
  ITEM_MOD_STRENGTH_SHORT = "str", ITEM_MOD_AGILITY_SHORT = "agi", ITEM_MOD_STAMINA_SHORT = "sta", ITEM_MOD_INTELLECT_SHORT = "int", ITEM_MOD_SPIRIT_SHORT = "spi",
  RESISTANCE0_NAME = "armor", ITEM_MOD_DAMAGE_PER_SECOND_SHORT = "dps", ITEM_MOD_ATTACK_POWER_SHORT = "ap", ITEM_MOD_SPELL_POWER_SHORT = "sp", ITEM_MOD_SPELL_DAMAGE_DONE_SHORT = "sp",
  ITEM_MOD_SPELL_HEALING_DONE_SHORT = "heal", ITEM_MOD_POWER_REGEN0_SHORT = "mp5", ITEM_MOD_MANA_REGENERATION_SHORT = "mp5", ITEM_MOD_DEFENSE_SKILL_RATING_SHORT = "def",
  ITEM_MOD_DODGE_RATING_SHORT = "dodge", ITEM_MOD_PARRY_RATING_SHORT = "parry", ITEM_MOD_BLOCK_VALUE_SHORT = "block",
  ITEM_MOD_CRIT_RATING_SHORT = "crit", ITEM_MOD_HIT_RATING_SHORT = "hit", ITEM_MOD_CRIT_MELEE_RATING_SHORT = "crit", ITEM_MOD_HIT_MELEE_RATING_SHORT = "hit",
  ITEM_MOD_CRIT_SPELL_RATING_SHORT = "scrit", ITEM_MOD_HIT_SPELL_RATING_SHORT = "shit",
}
local STYLE = { tank = "tanking", bear = "bear tanking", heal = "healing", caster = "spell damage", str = "melee damage", agi = "melee damage", cat = "cat damage", hunter = "hunter damage" }

local function Class() return select(2, UnitClass("player")) end
-- Picked on the page, or else the first role ticked on Party up, or else what the class usually does.
function Up.Styles(c)
  c = c or Class()
  if c == "DRUID" then return { "bear", "cat", "heal", "caster" } elseif c == "PALADIN" then return { "tank", "heal", "str" } elseif c == "WARRIOR" then return { "tank", "str" }
  elseif c == "PRIEST" then return { "heal", "caster" } elseif c == "SHAMAN" then return { "heal", "caster", "str" } elseif c == "ROGUE" then return { "agi" } elseif c == "HUNTER" then return { "hunter" } end
  return { "caster" }
end
function Up.Style()
  local all, saved = Up.Styles(), (ns.db.settings.upStyle or {})[ns.Me()]
  for _, s in ipairs(all) do if s == saved then return s end end
  return Up.StyleFor(Class(), ns.Profile.Mine().roles)
end
-- The same for anybody: from the roles they ticked, or else what their class usually does.
function Up.StyleFor(class, r)
  local all = Up.Styles(class)
  r = r or {}
  for _, s in ipairs(all) do
    if (r.tank and (s == "tank" or s == "bear")) or (r.heal and s == "heal" and not r.tank) or (r.dps and not r.tank and not r.heal and s ~= "tank" and s ~= "bear" and s ~= "heal") then return s end
  end
  return all[#all]
end

local info = {}                             -- item id -> what we worked out; false when it isn't worn
local waiting = false
-- What an item is, whoever wears it. nil while the game hasn't sent it yet.
local function Raw(id)
  if info[id] ~= nil then return info[id] end
  local fn = (C_Item and C_Item.GetItemInfo) or GetItemInfo
  local stats = (C_Item and C_Item.GetItemStats) or GetItemStats
  if not fn or not stats then return nil end
  local ok, name, link, q, ilvl, req, _, _, _, loc, _, _, class, sub = pcall(fn, id)
  if not ok or not name then return nil end
  local slot = SLOTS[loc or ""]
  if not slot then info[id] = false; return false end
  local ok2, st = pcall(stats, link)
  local s = {}
  for k, v in pairs(ok2 and type(st) == "table" and st or {}) do if KEY[k] and type(v) == "number" then s[KEY[k]] = (s[KEY[k]] or 0) + v end end
  if loc:find("RANGED") or loc == "INVTYPE_THROWN" then s.rdps, s.dps = s.dps, nil end
  info[id] = { id = id, name = name, q = q or 1, req = req or 0, l = ilvl or 0, loc = loc, slot = slot, s = s, class = class, sub = sub }
  return info[id]
end
-- Can this class wear it at this level?
local function Can(i, c, level)
  local sub = i.sub or 0
  if i.class == 4 and sub >= 1 and sub <= 4 and i.loc ~= "INVTYPE_CLOAK" then
    local best = ARMOR[c] or 1
    if best >= 3 and level < 40 then best = best - 1 end
    return sub <= best
  elseif i.class == 4 and i.loc == "INVTYPE_SHIELD" then return c == "WARRIOR" or c == "PALADIN" or c == "SHAMAN"
  elseif i.class == 2 then return (WEAPON[c] or {})[i.sub or -1] == true end
  return true
end
-- The same for this character: false when it can't be used.
local function Info(id)
  local i = Raw(id)
  if i == nil then waiting = true end
  if not i then return i end
  return Can(i, Class(), UnitLevel("player") or 1) and i or false
end
local function Score(i, style)
  local n = 0
  for k, w in pairs(W[style]) do n = n + (i.s[k] or 0) * w end
  return n
end
Up._Info, Up._Score, Up.Raw, Up.Can, Up.Score = Info, Score, Raw, Can, Score

local function Worn(slot) local l = GetInventoryItemLink("player", slot); return l and tonumber(l:match("item:(%d+)")) end
-- What the item would replace, and what that's worth. nil when the game hasn't sent it yet.
-- For somebody else: Worn(slot) is what they have there, Info(id) what it is.
local function Now(i, style, Worn, Info)
  local slots = { i.slot[1], i.slot[3] }
  local low
  for _, sl in ipairs(slots) do
    local id = Worn(sl)
    local w = id and Info(id)
    if id and w == nil then return nil end
    local v = w and Score(w, style) or 0
    if not low or v < low.v then low = { v = v, id = id, name = w and w.name } end
  end
  if i.slot[1] == 16 then
    local main = Worn(16) and Info(Worn(16))
    if i.loc == "INVTYPE_2HWEAPON" then
      local off = Worn(17) and Info(Worn(17))
      if off then low.v = low.v + Score(off, style) end
    elseif main and main.loc == "INVTYPE_2HWEAPON" then return nil end        -- one hand against two isn't a fair fight
  elseif i.slot[1] == 17 then
    local main = Worn(16) and Info(Worn(16))
    if main and main.loc == "INVTYPE_2HWEAPON" then return nil end
  end
  return low
end
Up.Now = Now
-- Is this item better than what I'm wearing, and can I use it now?
function Up.Better(id)
  local i = Info(id)
  if not i or i.req > (UnitLevel("player") or 1) then return false end
  local style = Up.Style()
  local now = Now(i, style, Worn, Info)
  local v = Score(i, style)
  return now ~= nil and v > 0 and v > now.v * 1.03
end

-- Everything the guild knows how to get: { id, from, go }
local function Sources()
  local out, seen = {}, {}
  local function Add(id, from, go) if type(id) == "number" and id > 0 and not seen[id] then seen[id] = true; out[#out + 1] = { id = id, from = from, go = go } end end
  local sh = ns.Bank.Shelves()
  for _, e in ipairs(sh and sh.items or {}) do if (e.n or 0) > 0 then Add(e.id, "In the guild bank", function() ns.BankUI.OpenAsk(e.id) end) end end
  for name, r in pairs(ns.db.members) do
    if ns.Sync.InGuild(name) then
      for prof, p in pairs(r.profs or {}) do
        for recipe, id in pairs(p.recipes or {}) do Add(id, name .. " can make it", function() ns.OrdersUI.OpenForm(recipe, prof) end) end
      end
    end
  end
  for _, o in ipairs(ns.Board.List("drop")) do Add(o.item, (o.boss or "A boss") .. ", " .. o.where, function() ns.Dungeons.Show(o.where) end) end
  return out
end

-- The best three for each slot, now; and when each stops being the best we know of.
function Up.List()
  waiting = false
  local style, lvl = Up.Style(), UnitLevel("player") or 1
  local by = {}
  for _, src in ipairs(Sources()) do
    local i = Info(src.id)
    if i then
      local key = i.slot[2]
      by[key] = by[key] or {}
      table.insert(by[key], { i = i, v = Score(i, style), src = src })
    end
  end
  local out = {}
  for key, l in pairs(by) do
    table.sort(l, function(a, b) if a.v ~= b.v then return a.v > b.v end return a.i.name < b.i.name end)
    local n = 0
    for _, e in ipairs(l) do
      if n < 3 and e.i.req <= lvl and e.v > 0 then
        local now = Now(e.i, style, Worn, Info)
        if now and e.v > now.v * 1.03 then
          n = n + 1
          local nxt
          for _, b in ipairs(l) do if b.v > e.v and b.i.req > lvl and (not nxt or b.i.req < nxt.i.req) then nxt = b end end
          out[#out + 1] = { slot = key, order = e.i.slot[1], i = e.i, src = e.src, now = now, gain = now.v > 0 and math.floor((e.v / now.v - 1) * 100 + 0.5) or nil, nxt = nxt }
        end
      end
    end
  end
  table.sort(out, function(a, b) if a.order ~= b.order then return a.order < b.order end return (a.gain or 9999) > (b.gain or 9999) end)
  return out, waiting
end

local ui = {}
GL.Add("upgrades", "Upgrades", "Interface\\Icons\\INV_Chest_Chain_05", function(p)
  local h = GL.Text(p, "GameFontNormalLarge"); h:SetPoint("TOPLEFT", 4, -4); h:SetText("Upgrades you can get through the guild")
  ui.sub = GL.Text(p, "GameFontHighlightSmall", 0.85, 0.85, 0.85); ui.sub:SetPoint("TOPLEFT", h, "BOTTOMLEFT", 0, -6); ui.sub:SetPoint("RIGHT", -170, 0)
  ui.style = ns.UI.Dropdown(p, 150, function()
    local o = {}
    for _, s in ipairs(Up.Styles()) do o[#o + 1] = { label = STYLE[s], value = s, current = s == Up.Style() } end
    return o
  end, function(v) ns.db.settings.upStyle = ns.db.settings.upStyle or {}; ns.db.settings.upStyle[ns.Me()] = v; GL.Refresh("upgrades") end)
  ui.style:SetPoint("TOPRIGHT", -6, -4)
  ui.list = GL.List(p, 50, function(r)
    r:EnableMouse(true)
    r.icon = r:CreateTexture(nil, "ARTWORK"); r.icon:SetSize(34, 34); r.icon:SetPoint("LEFT", 6, 0); r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    r.name = GL.Text(r, "GameFontHighlight"); r.name:SetPoint("TOPLEFT", r.icon, "TOPRIGHT", 8, 0); r.name:SetPoint("RIGHT", -120, 0); r.name:SetWordWrap(false)
    r.more = GL.Text(r, "GameFontHighlightSmall"); r.more:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", 0, -4); r.more:SetPoint("RIGHT", -120, 0); r.more:SetWordWrap(false)
    r.go = ns.UI.Button(r, "Get it", 100, function() r.item.src.go() end); r.go:SetHeight(24); r.go:SetPoint("RIGHT", -8, 0)
    r:SetScript("OnEnter", function(self)
      GameTooltip:SetOwner(self, "ANCHOR_LEFT")
      if not pcall(GameTooltip.SetHyperlink, GameTooltip, "item:" .. self.item.i.id) then GameTooltip:SetText(self.item.i.name) end
      GameTooltip:Show()
    end)
    r:SetScript("OnLeave", function() GameTooltip:Hide() end)
  end, function(r, u)
    r.icon:SetTexture(GetItemIcon and GetItemIcon(u.i.id) or "Interface\\Icons\\INV_Misc_QuestionMark")
    r.name:SetText(GREY .. u.slot .. ":|r " .. (ns.Dungeons.QC[u.i.q] or "|cffffffff") .. u.i.name .. "|r  " .. GREEN .. (u.gain and "+" .. u.gain .. "%" or "you have nothing there") .. "|r")
    r.more:SetText(u.src.from .. GREY .. " · " .. (u.nxt and "best until level " .. u.nxt.i.req .. " (" .. u.nxt.i.name .. ")" or "nothing better known yet") .. "|r")
  end)
  ui.list.panel:SetPoint("TOPLEFT", ui.sub, "BOTTOMLEFT", 0, -10); ui.list.panel:SetPoint("BOTTOMRIGHT", 0, 0)
end, function()
  ui.style.label:SetText(STYLE[Up.Style()])
  local l, wait = Up.List()
  ui.sub:SetText("The bank, what guildies can make, and what bosses have dropped for us. A guide, not gospel: special effects aren't counted.")
  ui.list:SetData(l, wait and "Looking things up..." or "Nothing better that we know of. Nice gear!")
end, 27)

ns.On("GET_ITEM_INFO_RECEIVED", function() if waiting then ns.Debounce("upgrades", 1.5, function() GL.Refresh("upgrades") end) end end)
function Up.Status() local n = 0 for _, v in pairs(info) do if v then n = n + 1 end end return "as " .. Up.Style() .. ", " .. #Sources() .. " things known, " .. n .. " you can wear" end
