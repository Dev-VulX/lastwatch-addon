-- Last Watch: Mentors, the Onyxia attunement tracker and the raid prep check (1.15.0).
--
-- Mentors: members tick "I'll mentor new members". Officers pair each Recruit (two-week trial) with a
--   mentor. The recruit is told who their mentor is; the mentor hears when their recruit logs in.
-- Onyxia: the Alliance attunement chain, step by step, read from the game's own quest log history.
--   Your step is shared with the guild, so everyone sees who's close.
-- Raid prep: "Check me" lists your potions, flasks, elixirs, protection potions, fire resistance and
--   durability. Officers can check the whole raid: each add-on answers by whisper.
local _, ns = ...
local IsInGuild = ns.InGuild              -- Last Watch only (Core.lua)
local GL = ns.GuildLife
local Bd = ns.Board
local C, S = ns.Comm, ns.Serialize
local Rd = {}
ns.Ready = Rd
local GOLD, GREY, GREEN, RED = GL.GOLD, GL.GREY, GL.GREEN, GL.RED

---------------------------------------------------------------------------
-- Mentors
---------------------------------------------------------------------------
Bd.Define("mentor", {
  fields = { name = { "s", 40 }, on = { "b" }, recruit = { "s", 40 }, mentor = { "s", 40 } },
  -- "v#Name": Name volunteers (only Name changes it). "m#Recruit": a pairing (officers only).
  may = function(new, old, who)
    if new.id:sub(1, 2) == "v#" then return new.id == "v#" .. who and new.name == who end
    if new.id:sub(1, 2) == "m#" then return Bd.IsOfficerName(who) and (new.gone or (new.recruit and new.id == "m#" .. new.recruit)) end
    return false
  end,
  keepDays = 3,
  onChange = function(o, old, fromWire)
    if fromWire and o.id:sub(1, 2) == "m#" and not o.gone and o.mentor and (not old or old.mentor ~= o.mentor) then
      if o.recruit == ns.Me() then ns.Print(GOLD .. "Welcome!|r Your Last Watch mentor is " .. o.mentor .. ". Whisper them anytime with questions.") end
      if o.mentor == ns.Me() then ns.Print(GOLD .. "You're mentoring " .. o.recruit .. ".|r Say hi when you see them online!") end
    end
  end,
})

function Rd.Volunteers()
  local out = {}
  for _, o in ipairs(Bd.List("mentor")) do if o.id:sub(1, 2) == "v#" and o.on then out[#out + 1] = o.name end end
  table.sort(out)
  return out
end
function Rd.MentorOf(recruit) local o = Bd.Get("mentor", "m#" .. recruit); return o and o.mentor end
function Rd.SetVolunteer(on) Bd.Write("mentor", "v#" .. ns.Me(), { name = ns.Me(), on = on and true or false }) end
function Rd.Pair(recruit, mentor)
  if mentor then return Bd.Write("mentor", "m#" .. recruit, { recruit = recruit, mentor = mentor, gone = false }) end
  return Bd.Remove("mentor", "m#" .. recruit)
end

-- Recruits: the Recruit rank on the roster.
function Rd.Recruits()
  local out = {}
  for _, m in ipairs(ns.UI.Roster()) do
    if (m.rank or ""):lower() == "recruit" then out[#out + 1] = m end
  end
  table.sort(out, function(a, b) return a.name < b.name end)
  return out
end

-- Tell a mentor when their recruit logs in, and remind a recruit who their mentor is (once a day).
local wasOn
ns.On("GUILD_ROSTER_UPDATE", function()
  if not IsInGuild() then return end
  local now = {}
  for _, m in ipairs(ns.UI.Roster()) do if m.online then now[m.name] = m end end
  if wasOn then
    for name, m in pairs(now) do
      if not wasOn[name] and Rd.MentorOf(name) == ns.Me() then
        ns.Print(GOLD .. "Your recruit " .. name .. " just logged in|r" .. (m.zone and (" (" .. m.zone .. ", level " .. (m.level or "?") .. ")") or "") .. ". Say hi!")
      end
    end
  end
  wasOn = now
end)
ns.OnReady(function()
  ns.After(60, function()
    local m = Rd.MentorOf(ns.Me())
    local day = date("%Y-%m-%d")
    if m and ns.db.settings.mentorTold ~= day then
      ns.db.settings.mentorTold = day
      ns.Print("Your mentor is " .. GOLD .. m .. "|r. They're happy to help with anything.")
    end
  end)
end)

---------------------------------------------------------------------------
-- Onyxia attunement (Alliance)
---------------------------------------------------------------------------
Rd.ONY = {
  { 4182, "Dragonkin Menace", "Helendis Riverhorn, Morgan's Vigil (Burning Steppes). Kill the black dragonkin." },
  { 4183, "The True Masters", "Magistrate Solomon in Lakeshire (Redridge)." },
  { 4184, "The True Masters", "Highlord Bolvar Fordragon, Stormwind Keep." },
  { 4185, "The True Masters", "Lady Katrana Prestor, Stormwind Keep." },
  { 4186, "The True Masters", "Back to Magistrate Solomon in Lakeshire." },
  { 4223, "The True Masters", "Marshal Maxwell, Morgan's Vigil (Burning Steppes)." },
  { 4224, "The True Masters", "Ragged John, north Burning Steppes. Listen to his story." },
  { 4241, "Marshal Windsor", "Marshal Windsor, Blackrock Mountain (by Blackrock Depths)." },
  { 4242, "Abandoned Hope", "Back to Marshal Maxwell." },
  { 4264, "A Crumpled Up Note", "Drops from Dark Iron dwarves in Blackrock Depths." },
  { 4282, "A Shred of Hope", "Marshal Windsor's lost notes, in Blackrock Depths." },
  { 4322, "Jail Break!", "Break Marshal Windsor out of Blackrock Depths' prison (group)." },
  { 6402, "Stormwind Rendezvous", "Squire Rowe at the Stormwind gates." },
  { 6403, "The Great Masquerade", "Walk with Windsor to Stormwind Keep." },
  { 6501, "The Dragon's Eye", "Haleh in Mazthoril (Winterspring)." },
  { 6502, "Drakefire Amulet", "Back to Haleh for the Drakefire Amulet." },
}
local AMULET = 16309

local function QuestDone(id)
  if C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted then
    local ok, done = pcall(C_QuestLog.IsQuestFlaggedCompleted, id)
    return ok and done and true or false
  end
  return false
end
local function HasAmulet()
  local f = (C_Item and C_Item.GetItemCount) or GetItemCount
  local ok, n = pcall(f, AMULET, true)
  return ok and n and n > 0
end

-- How many steps are done (a later step done means the earlier ones are too).
function Rd.OnyStep()
  if HasAmulet() then return #Rd.ONY end
  local step = 0
  for i = #Rd.ONY, 1, -1 do if QuestDone(Rd.ONY[i][1]) then step = i; break end end
  return step
end

function Rd.GuildOny()
  local out = {}
  for _, m in ipairs(ns.UI.Roster()) do
    local r = m.data
    local step = r and r.ready and (r.ready.ony and #Rd.ONY or r.ready.step)
    if (m.level or 0) >= 50 or (step and step > 0) then out[#out + 1] = { m = m, step = step } end
  end
  table.sort(out, function(a, b)
    if (a.step or -1) ~= (b.step or -1) then return (a.step or -1) > (b.step or -1) end
    return a.m.name < b.m.name
  end)
  return out
end

---------------------------------------------------------------------------
-- Raid prep
---------------------------------------------------------------------------
Rd.PREP = {
  { key = "hp", label = "Healing potions", ids = { 13446, 3928, 1710, 929, 858, 118 } },
  { key = "hs", label = "Healthstones", ids = { 9421, 19012, 19013, 5510, 19010, 19011, 5509, 19008, 19009, 5511, 19006, 19007, 5512, 19004, 19005 } },
  { key = "mp", label = "Mana potions", ids = { 13444, 13443, 6149, 3827, 3385, 2455 }, mana = true },
  { key = "fl", label = "Flasks", ids = { 13510, 13511, 13512, 13513, 13506 } },
  { key = "el", label = "Elixirs", ids = { 13452, 9206, 13454, 9264, 9155, 3825, 13445, 8951, 9187, 13447, 13453, 9088, 9179, 9233 } },
  { key = "pr", label = "Protection potions", ids = { 13457, 6049, 13456, 6050, 13458, 6052, 13459, 6048, 13461 } },
}

local function Count(id)
  local f = (C_Item and C_Item.GetItemCount) or GetItemCount
  local ok, n = pcall(f, id)
  return ok and n or 0
end

function Rd.MyPrep()
  local out = { lvl = UnitLevel("player") or 0 }
  for _, c in ipairs(Rd.PREP) do
    local n = 0
    for _, id in ipairs(c.ids) do n = n + Count(id) end
    out[c.key] = n
  end
  local res = {}
  for school, k in pairs({ [2] = "fire", [3] = "nature", [4] = "frost", [5] = "shadow" }) do
    local ok, _, total = pcall(UnitResistance, "player", school)
    res[k] = ok and tonumber(total) or nil
  end
  out.res = res
  local low = 100
  for slot = 1, 19 do
    local cur, max = GetInventoryItemDurability(slot)
    if cur and max and max > 0 then low = math.min(low, math.floor(cur / max * 100)) end
  end
  out.dur = low
  out.mana = (UnitPowerType and UnitPowerType("player") == 0) and true or nil
  return out
end

Rd.answers = {}          -- name -> prep table, from the last check
Rd.checkedAt = nil

function Rd.CheckRaid()
  if not ns.IsOfficer() then return ns.Print("Only officers can check the whole raid.") end
  Rd.answers, Rd.checkedAt = { [ns.Me()] = Rd.MyPrep() }, time()
  local ch = (IsInRaid and IsInRaid()) and "RAID" or ((IsInGroup and IsInGroup()) and "PARTY") or nil
  if not ch then ns.Print("Join a raid or group first; for now it shows just you."); GL.Refresh("prep"); return end
  C.Send("e", "?", ch)
  ns.Log("prep", "asked the " .. ch:lower() .. " for a raid prep check")
  ns.Print("Raid prep check sent. Answers come in over the next few seconds.")
  ns.After(6, function() GL.Refresh("prep") end)
end

C.On("e", function(sender, payload, channel)
  if payload == "?" then
    -- an officer in my group asked: answer by whisper, after a short random wait
    ns.After(0.5 + math.random() * 3, function() C.Send("e", S.Encode(Rd.MyPrep()), "WHISPER", sender) end)
    return
  end
  local t = S.Decode(payload)
  if type(t) == "table" and Rd.checkedAt then
    local clean = { res = {} }
    for _, c in ipairs(Rd.PREP) do clean[c.key] = tonumber(t[c.key]) or 0 end
    if type(t.res) == "table" then for k, v in pairs(t.res) do if type(v) == "number" then clean.res[k] = v end end end
    clean.dur, clean.lvl, clean.mana = tonumber(t.dur), tonumber(t.lvl), t.mana == true or nil
    Rd.answers[sender] = clean
    GL.Refresh("prep")
  end
end)

local function PrepLine(p)
  local bits = {}
  for _, c in ipairs(Rd.PREP) do
    if not (c.mana and not p.mana) then
      local n = p[c.key] or 0
      local col = n > 0 and GREEN or ((c.key == "hp" or c.key == "mp") and RED or GREY)
      bits[#bits + 1] = col .. c.label .. " " .. n .. "|r"
    end
  end
  return table.concat(bits, "  ")
end

---------------------------------------------------------------------------
-- Sections
---------------------------------------------------------------------------
local mt = {}
GL.Add("mentors", "Mentors", "Interface\\Icons\\INV_Misc_Book_09", function(p)
  local h = GL.Text(p, "GameFontNormalLarge"); h:SetPoint("TOPLEFT", 4, -4); h:SetText("Mentors for new members")
  local t = GL.Text(p, "GameFontHighlightSmall", 0.85, 0.85, 0.85); t:SetPoint("TOPLEFT", h, "BOTTOMLEFT", 0, -6); t:SetPoint("RIGHT", -6, 0)
  t:SetText("Every Recruit gets a friendly face for their two-week trial. Volunteer below; officers pick a mentor for each Recruit.")
  mt.vol = GL.Check(p, "I'll mentor new members", function() local o = Bd.Get("mentor", "v#" .. ns.Me()); return o and o.on end, function(v) Rd.SetVolunteer(v) end)
  mt.vol:SetPoint("TOPLEFT", t, "BOTTOMLEFT", -4, -8)
  mt.vols = GL.Text(p, "GameFontHighlightSmall"); mt.vols:SetPoint("TOPLEFT", mt.vol, "BOTTOMLEFT", 4, -6); mt.vols:SetPoint("RIGHT", -6, 0)
  mt.list = GL.List(p, 40, function(r)
    r.name = GL.Text(r, "GameFontNormal"); r.name:SetPoint("LEFT", 8, 0); r.name:SetWidth(260); r.name:SetWordWrap(false)
    r.pick = ns.UI.Dropdown(r, 180, function()
      local o = { { label = "No mentor yet", value = false, current = not Rd.MentorOf(r.item.name) } }
      for _, v in ipairs(Rd.Volunteers()) do o[#o + 1] = { label = v, value = v, current = Rd.MentorOf(r.item.name) == v } end
      return o
    end, function(v) Rd.Pair(r.item.name, v or nil) end)
    r.pick:SetPoint("RIGHT", -8, 0)
    r.who = GL.Text(r, "GameFontHighlight"); r.who:SetPoint("RIGHT", -12, 0)
  end, function(r, m)
    r.name:SetText((m.online and GREEN .. "• |r" or GREY .. "• |r") .. GL.ClassColor(m.class) .. m.name .. "|r " .. GREY .. (m.level or "") .. "|r")
    local mentor = Rd.MentorOf(m.name)
    if ns.IsOfficer() then
      r.pick:Show(); r.who:Hide()
      r.pick.label:SetText(mentor or "Pick a mentor")
    else
      r.pick:Hide(); r.who:Show()
      r.who:SetText(mentor and ("mentor: " .. GOLD .. mentor .. "|r") or (GREY .. "no mentor yet|r"))
    end
  end)
  mt.list.panel:SetPoint("TOPLEFT", mt.vols, "BOTTOMLEFT", -4, -10)
  mt.list.panel:SetPoint("BOTTOMRIGHT", 0, 0)
end, function()
  mt.vol.Sync()
  local v = Rd.Volunteers()
  mt.vols:SetText("Mentors: " .. (#v > 0 and (GOLD .. table.concat(v, ", ") .. "|r") or (GREY .. "nobody has volunteered yet|r")))
  mt.list:SetData(Rd.Recruits(), "No Recruits right now.")
end, 30)

local ony = {}
GL.Add("onyxia", "Onyxia", "Interface\\Icons\\INV_Misc_Head_Dragon_01", function(p)
  local h = GL.Text(p, "GameFontNormalLarge"); h:SetPoint("TOPLEFT", 4, -4); h:SetText("Onyxia attunement")
  ony.me = GL.Text(p, "GameFontHighlight"); ony.me:SetPoint("TOPLEFT", h, "BOTTOMLEFT", 0, -6); ony.me:SetPoint("RIGHT", -6, 0)
  ony.steps = GL.List(p, 22, function(r)
    r.t = GL.Text(r, "GameFontHighlightSmall"); r.t:SetPoint("LEFT", 6, 0); r.t:SetPoint("RIGHT", -6, 0); r.t:SetWordWrap(false)
  end, function(r, s)
    local col = s.done and GREEN or (s.next and GOLD or GREY)
    r.t:SetText(col .. s.i .. ". " .. s.q[2] .. "|r  " .. (s.next and "|cffffffff" or GREY) .. s.q[3] .. "|r")
  end)
  ony.steps.panel:SetPoint("TOPLEFT", ony.me, "BOTTOMLEFT", 0, -8)
  ony.steps.panel:SetPoint("RIGHT", p, "CENTER", 90, 0)
  ony.steps.panel:SetPoint("BOTTOM", 0, 0)
  local gh = GL.Text(p, "GameFontNormal"); gh:SetPoint("TOPLEFT", ony.steps.panel, "TOPRIGHT", 10, 0); gh:SetText("The guild (50+)")
  ony.guild = GL.List(p, 24, function(r)
    r.t = GL.Text(r, "GameFontHighlightSmall"); r.t:SetPoint("LEFT", 6, 0); r.t:SetPoint("RIGHT", -6, 0); r.t:SetWordWrap(false)
  end, function(r, e)
    local s = e.step
    local txt = (s == nil) and (GREY .. "no add-on data|r") or (s >= #Rd.ONY and (GREEN .. "attuned|r") or (s .. " of " .. #Rd.ONY))
    r.t:SetText(GL.ClassColor(e.m.class) .. e.m.name .. "|r " .. GREY .. e.m.level .. "|r  " .. txt)
  end)
  ony.guild.panel:SetPoint("TOPLEFT", gh, "BOTTOMLEFT", 0, -4)
  ony.guild.panel:SetPoint("BOTTOMRIGHT", 0, 0)
end, function()
  local step = Rd.OnyStep()
  local items = {}
  for i, q in ipairs(Rd.ONY) do items[i] = { i = i, q = q, done = i <= step, next = i == step + 1 } end
  ony.me:SetText(step >= #Rd.ONY and (GREEN .. "You're attuned. Onyxia awaits.|r")
    or ("You're on step " .. GOLD .. (step + 1) .. "|r of " .. #Rd.ONY .. ((UnitLevel("player") or 0) < 50 and (GREY .. "  (the chain starts around level 50)|r") or "") .. ". Full guide: lastwatch.gg/onyxia"))
  ony.steps:SetData(items)
  ony.guild:SetData(Rd.GuildOny(), "Nobody level 50 or up yet.")
end, 40)

local pr = {}
GL.Add("prep", "Raid prep", "Interface\\Icons\\INV_Potion_54", function(p)
  local h = GL.Text(p, "GameFontNormalLarge"); h:SetPoint("TOPLEFT", 4, -4); h:SetText("Raid prep check")
  pr.me = GL.Text(p, "GameFontHighlightSmall"); pr.me:SetPoint("TOPLEFT", h, "BOTTOMLEFT", 0, -8); pr.me:SetPoint("RIGHT", -6, 0)
  pr.me:SetSpacing(3)
  pr.check = ns.UI.Button(p, "Check the raid", 140, function() Rd.CheckRaid() end)
  pr.check:SetPoint("TOPLEFT", pr.me, "BOTTOMLEFT", 0, -10)
  pr.check.tip = "Officers: asks everyone in your raid or group with the add-on for their potions, flasks, resistances and durability."
  pr.when = GL.Text(p, "GameFontHighlightSmall", 0.7, 0.7, 0.7); pr.when:SetPoint("LEFT", pr.check, "RIGHT", 10, 0)
  pr.list = GL.List(p, 40, function(r)
    r.name = GL.Text(r, "GameFontNormal"); r.name:SetPoint("TOPLEFT", 6, -4)
    r.line = GL.Text(r, "GameFontHighlightSmall"); r.line:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", 0, -3); r.line:SetPoint("RIGHT", -6, 0); r.line:SetWordWrap(false)
  end, function(r, e)
    local p2 = e.p
    if not p2 then r.name:SetText(e.name .. "  " .. RED .. "no answer (no add-on?)|r"); r.line:SetText(""); return end
    local res = p2.res or {}
    r.name:SetText(e.name .. "  " .. GREY .. "fire res " .. (res.fire or "?") .. " · durability " ..
      ((p2.dur or 100) < 50 and RED or GREY) .. (p2.dur or "?") .. "%|r")
    r.line:SetText(PrepLine(p2))
  end)
  pr.list.panel:SetPoint("TOPLEFT", pr.check, "BOTTOMLEFT", 0, -10)
  pr.list.panel:SetPoint("BOTTOMRIGHT", 0, 0)
end, function()
  local me = Rd.MyPrep()
  local res = me.res or {}
  pr.me:SetText("You: " .. PrepLine(me) .. "\nResistance: fire " .. (res.fire or "?") .. ", nature " .. (res.nature or "?") ..
    ", frost " .. (res.frost or "?") .. ", shadow " .. (res.shadow or "?") .. "   Lowest durability: " .. ((me.dur or 100) < 50 and RED or "") .. (me.dur or "?") .. "%|r")
  pr.check:SetShown(ns.IsOfficer())
  pr.when:SetText(Rd.checkedAt and ("checked " .. GL.Ago(Rd.checkedAt)) or "")
  local items = {}
  if Rd.checkedAt then
    local names = {}
    for n in pairs(Rd.answers) do names[n] = true end
    if IsInRaid and IsInRaid() then
      -- the raid list has first names; answers come in under full names
      for i = 1, (GetNumGroupMembers() or 0) do
        local n = GetRaidRosterInfo(i)
        n = n and ns.Short(n)
        if n then
          local known = names[n] ~= nil
          for full in pairs(Rd.answers) do if full:sub(1, #n + 1) == n .. " " then known = true end end
          if not known then names[n] = false end
        end
      end
    end
    for n in pairs(names) do items[#items + 1] = { name = n, p = Rd.answers[n] } end
    table.sort(items, function(a, b) if (a.p ~= nil) ~= (b.p ~= nil) then return a.p == nil end return a.name < b.name end)
  end
  pr.list:SetData(items, ns.IsOfficer() and "Click Check the raid while in a raid or group." or "Officers can check the whole raid from here.")
end, 50)

-- Turning in a quest can move you along the Onyxia chain: update what the guild sees.
ns.On("QUEST_TURNED_IN", function()
  ns.Debounce("ony step", 3, function()
    if ns.Profile and ns.Profile.UpdateBasics then ns.Profile.UpdateBasics(); ns.Profile.Touch() end
    GL.Refresh("onyxia")
  end)
end)
