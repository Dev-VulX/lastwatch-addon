-- Last Watch: Help and the Grudge List (1.15.0).
--
-- Help: one click tells every online guildie with the add-on that you need a hand, with your zone and
--   level, on their screen and in chat with a sound. Three kinds: Need a hand, Elite quest, Getting ganked.
--   It can also say it in guild chat, so people without the add-on see it. Options > Keybindings > Last Watch Guild.
--
-- Grudge List: Horde players who gank us. Add one by targeting them (or with Getting ganked, which adds
--   your target). Everyone's add-on shares the list. When a Grudge is spotted (targeted, moused over or
--   their nameplate shows up), you get a warning and the guild is told where they are.
local _, ns = ...
local IsInGuild = ns.InGuild              -- Last Watch only (Core.lua)
local GL = ns.GuildLife
local Bd = ns.Board
local C, S = ns.Comm, ns.Serialize
local H = {}
ns.Help = H

local GOLD, GREY, GREEN, RED = GL.GOLD, GL.GREY, GL.GREEN, GL.RED

local function Set() ns.db.settings.together = ns.db.settings.together or { helpGuildChat = true, helpAlerts = true, grudgeAlerts = true }; return ns.db.settings.together end

local function Zone()
  local z = (GetRealZoneText and GetRealZoneText()) or ""
  local sub = (GetSubZoneText and GetSubZoneText()) or ""
  if sub ~= "" and sub ~= z then return z .. " (" .. sub .. ")" end
  return z
end

local function Alert(text)
  if RaidNotice_AddMessage and RaidWarningFrame then
    pcall(RaidNotice_AddMessage, RaidWarningFrame, text, (ChatTypeInfo and ChatTypeInfo.RAID_WARNING) or { r = 1, g = 0.3, b = 0.1 })
  end
  if PlaySound and SOUNDKIT then pcall(PlaySound, SOUNDKIT.RAID_WARNING or 8959) end
end

---------------------------------------------------------------------------
-- Help
---------------------------------------------------------------------------
H.KINDS = {
  hand = { label = "Need a hand", say = "needs a hand" },
  elite = { label = "Elite quest", say = "needs help with an elite quest" },
  gank = { label = "Getting ganked!", say = "is getting ganked" },
}
local lastAsk = 0

function H.Ask(kind)
  if not IsInGuild() then return ns.Print("You need to be in the guild to ask for help.") end
  local k = H.KINDS[kind] or H.KINDS.hand
  if GetTime() - lastAsk < 30 then return ns.Print("You just asked. Give the guild a moment.") end
  lastAsk = GetTime()
  local zone, level = Zone(), UnitLevel("player") or 0
  -- Getting ganked: the enemy you have targeted goes on the Grudge List.
  local ganker
  if kind == "gank" and UnitExists("target") and UnitIsPlayer("target") and UnitIsEnemy("player", "target") then
    ganker = H.AddGrudge("target")
  end
  local m, x, y
  if ns.GuildMap then m, x, y = ns.GuildMap.Where() end          -- 1.29.0: for the pin on everyone's map
  if not m then x, y = nil, nil end
  C.Send("a", S.Encode({ k = kind, z = zone, l = level, g = ganker, m = m, x = x, y = y }), "GUILD")
  ns.Log("help", "asked the guild for help: " .. kind .. " in " .. zone)
  if Set().helpGuildChat then
    ns.Chat(("[Last Watch] %s %s in %s (level %d)%s. Whisper me!"):format(ns.Me(), k.say, zone, level, ganker and (", by " .. ganker) or ""), "GUILD")
  end
  H.mine = { t = GetTime(), chat = Set().helpGuildChat and true or false }
  ns.Print(GREEN .. "Asked the guild for help.|r When you don't need it anymore, right-click the shield by your minimap and pick I'm okay now.")
  if ns.RefreshWindow then ns.RefreshWindow() end
end

-- I don't need help anymore: takes the pin off everyone's map and tells the people who got the call. (Message h. Its own letter,
-- because an older add-on would take a new kind of "a" for another call for help.)
function H.Asking()
  if H.mine and GetTime() - H.mine.t > 1800 then H.mine = nil end
  return H.mine ~= nil
end
function H.Okay()
  if not H.Asking() then return end
  local chat = H.mine.chat
  H.mine = nil
  C.Send("h", "1", "GUILD")
  if chat then ns.Chat(("[Last Watch] %s is okay now. Thank you!"):format(ns.Me()), "GUILD") end
  ns.Log("help", "told the guild you're okay now")
  ns.Print(GREEN .. "Told the guild you're okay now.|r")
  if ns.RefreshWindow then ns.RefreshWindow() end
end
C.On("h", function(sender)
  if not ns.Sync.InGuild(sender) then return end
  if not (ns.GuildMap and ns.GuildMap.EndCall(sender)) then return end      -- only if we got the call
  ns.Print(GREEN .. sender .. " is okay now.|r No more help needed.")
  ns.Log("help", sender .. " is okay now")
  if ns.RefreshWindow then ns.RefreshWindow() end
end)

C.On("a", function(sender, payload)
  if not ns.Sync.InGuild(sender) or not Set().helpAlerts then return end
  local m = S.Decode(payload)
  if type(m) ~= "table" then return end
  local k = H.KINDS[m.k] or H.KINDS.hand
  local zone = type(m.z) == "string" and ns.Line(m.z:sub(1, 80)) or "?"
  local lvl = tonumber(m.l) or 0
  local g = type(m.g) == "string" and ns.Line(m.g:sub(1, 40)) or nil
  local text = ("%s %s in %s (level %d)%s"):format(sender, k.say, zone, lvl, g and (" by " .. g) or "")
  local px, py, pm = tonumber(m.x), tonumber(m.y), tonumber(m.m)
  if not (pm and px and py and px >= 0 and px <= 10000 and py >= 0 and py <= 10000) then pm = nil end
  if ns.GuildMap then ns.GuildMap.AddCall({ who = sender, k = H.KINDS[m.k] and m.k or "hand", text = text, zone = zone, m = pm, x = pm and px / 10000, y = pm and py / 10000 }) end
  Alert(text)
  ns.Print(GOLD .. "Help!|r " .. text .. ". " .. (pm and "They're on your map. " or "") .. "Whisper them to help.")
  ns.Log("help", "help request from " .. sender .. ": " .. tostring(m.k))
end)

-- Options > Keybindings > Last Watch Guild
BINDING_HEADER_LASTWATCH = "Last Watch Guild"
BINDING_NAME_LASTWATCH_HELP = "Ask the guild for a hand"
BINDING_NAME_LASTWATCH_GANKED = "Getting ganked!"
BINDING_NAME_LASTWATCH_GRUDGE = "Add to the Grudge List"

---------------------------------------------------------------------------
-- The Grudge List
---------------------------------------------------------------------------
local function GrudgeId(name) return "g#" .. name:lower() end

Bd.Define("grudge", {
  fields = { name = { "s", 40 }, class = { "s", 12 }, race = { "s", 20 }, level = { "n", 1, 100 }, guild = { "s", 40 },
             count = { "n", 1, 100000 }, seen = { "n", 0, 4102444800 }, where = { "s", 80 }, seenBy = { "s", 40 },
             note = { "s", 120 } },
  -- Anyone in the guild can add or update one; only whoever added it or an officer can take it off.
  may = function(new, old, who)
    if not new.name or new.id ~= GrudgeId(new.name) then return false end
    if new.gone then return Bd.IsOfficerName(who) or (old and old.by == who) or new.by == who end
    return true
  end,
  keepDays = 7,
  onChange = function(o, old, fromWire)
    -- spotted by someone else in the last few minutes: tell me
    if fromWire and Set().grudgeAlerts and o.seen and (not old or (old.seen or 0) < o.seen)
       and time() - o.seen < 180 and o.seenBy and o.seenBy ~= ns.Me() then
      local cls = o.class and (o.class:sub(1, 1) .. o.class:sub(2):lower()) or ""
      ns.Print(RED .. "Grudge:|r " .. o.name .. (o.level and (" (" .. o.level .. " " .. cls .. ")") or "")
        .. " spotted in " .. (o.where or "?") .. " by " .. o.seenBy .. ".")
    end
  end,
})

-- Before 1.29.0 the list only had first names, and other people can share one. So the same first name only counts as the
-- same person when the class and race agree too.
local function Like(a, class, race) return (not a.class or not class or a.class == class) and (not a.race or not race or a.race == race) end
function H.FullOf(g)
  for _, o in ipairs(Bd.List("grudge")) do
    if o.name:sub(1, #g.name + 1):lower() == g.name:lower() .. " " and Like(o, g.class, g.race) then return o end
  end
end
-- Their entry, and whether it's one that only has the first name.
local function Find(name, class, race)
  local g = Bd.Get("grudge", GrudgeId(name))
  if g then return g end
  local first = name:match("^(%S+) ")
  g = first and Bd.Get("grudge", GrudgeId(first))
  if g and Like(g, class, race) then return g, true end
end
-- Saves them, and moves an entry with only the first name over to the full one.
local function Save(name, old, short, fields)
  if short then
    for _, f in ipairs({ "class", "race", "level", "guild", "count", "note" }) do if fields[f] == nil then fields[f] = old[f] end end
  end
  local rec = Bd.Write("grudge", GrudgeId(name), fields)
  if rec and short then Bd.Remove("grudge", old.id); ns.Log("grudge", "now has the full name of " .. name) end
  return rec
end

-- Edit name: whoever added them, or an officer. The new name takes over everything that was saved.
function H.MayEdit(g) return Bd.IsOfficerName(ns.Me()) or g.by == ns.Me() end
function H.Rename(g, text)
  local cur = Bd.Get("grudge", g.id)
  if not cur then return false, "They're not on the list anymore." end
  if not H.MayEdit(cur) then return false, "Only whoever added them, or an officer, can change that." end
  local name = (ns.Line(text or ""):gsub("%s+", " "):gsub("^ ", ""):gsub(" $", ""))
  if name == "" then return false, "Type their name first." end
  if #name > 40 or name:find("[%d<>|#:;,]") then return false, "That doesn't look like a name." end
  name = name:gsub("^%l", string.upper):gsub(" %l", string.upper)
  if name == cur.name then return true end
  local same = GrudgeId(name) == cur.id
  local twin = not same and Bd.Get("grudge", GrudgeId(name)) or nil
  local f = { name = name, count = (cur.count or 1) + (twin and twin.count or 0) }
  for _, k in ipairs({ "class", "race", "level", "guild", "seen", "where", "seenBy", "note" }) do f[k] = cur[k] end
  local rec, why = Bd.Write("grudge", GrudgeId(name), f)
  if not rec then return false, why end
  if not same then Bd.Remove("grudge", cur.id) end
  ns.Log("grudge", "name changed: " .. cur.name .. " is now " .. name)
  ns.Print("Changed to " .. RED .. name .. "|r.")
  return true
end

function H.Grudges()
  local l = {}
  for _, g in ipairs(Bd.List("grudge")) do if g.name:find(" ") or not H.FullOf(g) then l[#l + 1] = g end end
  table.sort(l, function(a, b) return (a.seen or a.made or 0) > (b.seen or b.made or 0) end)
  return l
end

local function UnitInfo(unit)
  local name = ns.UnitFull(unit)
  if not name then return nil end
  local _, classFile = UnitClass(unit)
  local race = UnitRace(unit)
  local lvl = UnitLevel(unit)
  local guild = GetGuildInfo and GetGuildInfo(unit)
  return name, classFile, race, (lvl and lvl > 0) and lvl or nil, guild
end

-- Add (or count again) the enemy player on `unit`. Returns their name.
local added = {}
function H.AddGrudge(unit, note)
  if not (UnitExists(unit) and UnitIsPlayer(unit) and UnitIsEnemy("player", unit)) then
    ns.Print("Target an enemy player first.")
    return nil
  end
  local name, class, race, lvl, guild = UnitInfo(unit)
  if not name then ns.Print("The game is hiding their name right now. Try again after the fight."); return nil end
  if added[name] and GetTime() - added[name] < 10 then ns.Print(RED .. name .. "|r is already on the Grudge List."); return name end
  added[name] = GetTime()
  local old, short = Find(name, class, race)
  local rec = Save(name, old, short, { name = name, class = class, race = race, level = lvl or (old and old.level),
    guild = guild or (old and old.guild), count = ((old and old.count) or 0) + 1, seen = time(), where = Zone(),
    seenBy = ns.Me(), note = note or (old and old.note) })
  if rec then ns.Print(RED .. name .. "|r is on the Grudge List" .. (rec.count > 1 and (" (" .. rec.count .. " times now)") or "") .. ".") end
  return name
end

-- The key: whoever you have targeted, or whoever you're pointing at.
function H.GrudgeKey()
  if not IsInGuild() then return ns.Print("The Grudge List is for people in the guild.") end
  for _, unit in ipairs({ "target", "mouseover" }) do
    if UnitExists(unit) and UnitIsPlayer(unit) and UnitIsEnemy("player", unit) then return H.AddGrudge(unit) end
  end
  ns.Print("Target an enemy player, or point at one, then press the key.")
end

-- Spotting: target, mouseover, nameplates. One warning per Grudge every 5 minutes.
local warned = {}
local function Check(unit)
  if not (UnitExists(unit) and UnitIsPlayer(unit) and UnitIsEnemy("player", unit)) then return end
  local name, class, race, lvl, guild = UnitInfo(unit)
  if not name then return end
  local g, short = Find(name, class, race)
  if not g then return end
  if warned[name] and GetTime() - warned[name] < 300 then return end
  warned[name] = GetTime()
  if Set().grudgeAlerts then
    Alert("Grudge nearby: " .. name .. (lvl and (" (" .. lvl .. ")") or ""))
    ns.Print(RED .. "Grudge nearby:|r " .. name .. " · on the list " .. (g.count or 1) .. "x" .. (g.note and (" · " .. g.note) or "") .. ". The guild's been told.")
  end
  Save(name, g, short, { name = name, guild = guild or g.guild, seen = time(), where = Zone(), seenBy = ns.Me(), level = lvl or g.level, class = class or g.class })
  ns.Log("grudge", "spotted " .. name .. " in " .. Zone())
end
ns.On("PLAYER_TARGET_CHANGED", function() Check("target") end)
ns.On("UPDATE_MOUSEOVER_UNIT", function() Check("mouseover") end)
ns.On("NAME_PLATE_UNIT_ADDED", function(unit) if unit then Check(unit) end end)

---------------------------------------------------------------------------
-- Sections
---------------------------------------------------------------------------
local help = {}
GL.Add("help", "Help", "Interface\\Icons\\Ability_Warrior_BattleShout", function(p)
  local h = GL.Text(p, "GameFontNormalLarge"); h:SetPoint("TOPLEFT", 4, -4); h:SetText("Ask the guild for help")
  local t = GL.Text(p, "GameFontHighlight"); t:SetPoint("TOPLEFT", h, "BOTTOMLEFT", 0, -8); t:SetPoint("RIGHT", -6, 0)
  t:SetText("One click tells every guildie online with the add-on where you are and what you need, on their screen with a sound. They whisper you to help.")
  local prev
  for i, key in ipairs({ "hand", "elite", "gank" }) do
    local b = ns.UI.Button(p, H.KINDS[key].label, 170, function() H.Ask(key) end)
    b:SetHeight(34)
    if prev then b:SetPoint("LEFT", prev, "RIGHT", 12, 0) else b:SetPoint("TOPLEFT", t, "BOTTOMLEFT", 0, -16) end
    prev = b
  end
  help.okay = ns.UI.Button(p, "I'm okay now", 130, H.Okay)
  help.okay:SetPoint("TOPRIGHT", -4, -2)
  help.okay.tip = "Takes your pin off everyone's map and tells the guild you don't need help anymore."
  local gk = GL.Text(p, "GameFontHighlightSmall", 0.75, 0.75, 0.75)
  gk:SetPoint("TOPLEFT", t, "BOTTOMLEFT", 0, -60); gk:SetPoint("RIGHT", -6, 0)
  gk:SetText("Getting ganked also puts the enemy you have targeted on the Grudge List. You can put these on keys: Options > Keybindings > Last Watch Guild.")
  help.chat = GL.Check(p, "Also say it in guild chat (for guildies without the add-on)", function() return Set().helpGuildChat end, function(v) Set().helpGuildChat = v end)
  help.chat:SetPoint("TOPLEFT", gk, "BOTTOMLEFT", -4, -14)
  help.alerts = GL.Check(p, "Show me when a guildie asks for help", function() return Set().helpAlerts end, function(v) Set().helpAlerts = v end)
  help.alerts:SetPoint("TOPLEFT", help.chat, "BOTTOMLEFT", 0, -4)
  local ch = GL.Text(p, "GameFontNormal"); ch:SetPoint("TOPLEFT", help.alerts, "BOTTOMLEFT", 4, -12); ch:SetText("Calls in the last half hour")
  help.list = GL.List(p, 34, function(r)
    r.text = GL.Text(r, "GameFontHighlightSmall"); r.text:SetPoint("LEFT", 6, 0); r.text:SetPoint("RIGHT", -110, 0); r.text:SetWordWrap(false)
    r.go = ns.UI.Button(r, "Show on map", 96, function() ns.GuildMap.Open(r.item.m) end)
    r.go:SetHeight(22); r.go:SetPoint("RIGHT", -6, 0)
  end, function(r, c)
    r.text:SetText(c.text .. "  " .. GREY .. math.floor((GetTime() - c.t) / 60) .. " min ago|r")
    r.go:SetShown(c.m ~= nil)
  end)
  help.list.panel:SetPoint("TOPLEFT", ch, "BOTTOMLEFT", 0, -6); help.list.panel:SetPoint("BOTTOMRIGHT", 0, 0)
end, function() help.okay:SetShown(H.Asking()); help.chat.Sync(); help.alerts.Sync(); help.list:SetData(ns.GuildMap and ns.GuildMap.Calls() or {}, "Nobody has called for help.") end, 10)

local gr = { none = "Nobody yet. Target a Horde player who ganked you and click Add my target." }
GL.Add("grudge", "Grudge List", "Interface\\Icons\\Ability_Rogue_FeignDeath", function(p)
  local h = GL.Text(p, "GameFontNormalLarge"); h:SetPoint("TOPLEFT", 4, -4); h:SetText("The Grudge List")
  local t = GL.Text(p, "GameFontHighlightSmall", 0.85, 0.85, 0.85); t:SetPoint("TOPLEFT", h, "BOTTOMLEFT", 0, -6); t:SetPoint("RIGHT", -6, 0)
  t:SetText("Horde who've ganked us. When one shows up near any of us, the whole guild hears where. The Horde are fair game.")
  local add = ns.UI.Button(p, "Add my target", 140, function() H.AddGrudge("target") end)
  add:SetPoint("TOPLEFT", t, "BOTTOMLEFT", 0, -10)
  add.tip = "Target the Horde player who ganked you, then click. Already on the list? It counts them again."
  gr.alerts = GL.Check(p, "Warn me when a Grudge is near me or spotted by the guild", function() return Set().grudgeAlerts end, function(v) Set().grudgeAlerts = v end)
  gr.alerts:SetPoint("LEFT", add, "RIGHT", 14, 0)
  gr.list = GL.List(p, 46, function(r)
    r.name = GL.Text(r, "GameFontNormal"); r.name:SetPoint("TOPLEFT", 6, -5); r.name:SetPoint("RIGHT", -90, 0); r.name:SetWordWrap(false)
    r.info = GL.Text(r, "GameFontHighlightSmall"); r.info:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", 0, -4); r.info:SetPoint("RIGHT", -90, 0); r.info:SetWordWrap(false)
    r.del = ns.UI.Button(r, "Remove", 74, function()
      local ok, why = Bd.Remove("grudge", r.item.id)
      if not ok then ns.Print(why) end
    end)
    r.del:SetHeight(22); r.del:SetPoint("RIGHT", -6, 0)
    r.del.tip = "Takes them off the list (whoever added them, or an officer)."
    local function Done()
      local ok, why = H.Rename(r.item, r.box:GetText())
      if not ok then return ns.Print(why) end
      gr.typing = nil; r.box:ClearFocus(); gr.Fill()
    end
    r.edit = ns.UI.Button(r, "Edit name", 90, function()
      if gr.typing == r.item.id then return Done() end
      gr.typing = r.item.id; r.box:SetText(r.item.name); gr.Fill(); r.box:SetFocus()
    end)
    r.edit:SetHeight(22); r.edit:SetPoint("RIGHT", r.del, "LEFT", -6, 0)
    r.edit.tip = "Change the name, then click Save or press Enter. Escape leaves it alone. (Whoever added them, or an officer.)"
    r.box = CreateFrame("EditBox", nil, r, ns.UI.BT); ns.UI.Skin(r.box, { 0, 0, 0, 0.6 }, ns.UI.GOLDC, 10)
    r.box:SetFontObject(ChatFontNormal); r.box:SetAutoFocus(false); r.box:SetMaxLetters(40); r.box:SetTextInsets(8, 8, 0, 0)
    r.box:SetSize(230, 24); r.box:SetPoint("RIGHT", r.edit, "LEFT", -6, 0)
    r.box:SetScript("OnEnterPressed", Done)
    r.box:SetScript("OnEscapePressed", function(b) gr.typing = nil; b:ClearFocus(); gr.Fill() end)
  end, function(r, g)
    r.name:SetText(GL.ClassColor(g.class) .. g.name .. "|r  " .. GREY .. (g.level and (g.level .. " ") or "") .. (g.race or "") ..
      (g.guild and (" <" .. g.guild .. ">") or "") .. "|r  " .. RED .. "x" .. (g.count or 1) .. "|r")
    r.info:SetText(GREY .. "last seen " .. GL.Ago(g.seen) .. (g.where and (" in " .. g.where) or "") .. (g.seenBy and (" by " .. g.seenBy) or "") ..
      (g.note and (" · " .. g.note) or "") .. "|r")
    local mine = H.MayEdit(g)
    local typing = mine and gr.typing == g.id
    r.del:SetShown(mine); r.edit:SetShown(mine); r.box:SetShown(typing)
    r.edit.label:SetText(typing and "Save" or "Edit name")
    r.name:SetPoint("RIGHT", mine and (typing and -420 or -184) or -10, 0)
    r.info:SetPoint("RIGHT", mine and (typing and -420 or -184) or -10, 0)
  end)
  gr.list.panel:SetPoint("TOPLEFT", add, "BOTTOMLEFT", 0, -10)
  gr.list.panel:SetPoint("BOTTOMRIGHT", 0, 0)
  function gr.Fill() gr.list:SetData(H.Grudges(), gr.none) end
end, function()
  gr.alerts.Sync()
  gr.list:SetData(H.Grudges(), gr.none)
end, 20)
