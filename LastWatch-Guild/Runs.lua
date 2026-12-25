-- Last Watch: dungeon and raid sign-ups, and the group builder (1.16.0).
-- Anyone posts a run: which dungeon or raid, when, and a note. Guildies sign up as Tank, Healer or Damage
-- (one click each). The run fills its spots (a dungeon is 1 tank, 1 healer, 3 damage); extra people wait
-- as backups. Ten minutes before the start, everyone signed up gets a reminder; the person who posted it
-- gets an Invite everyone button that sends the party invites (and turns the group into a raid if needed).
local _, ns = ...
local GL, Bd = ns.GuildLife, ns.Board
local GOLD, GREY, GREEN, RED = GL.GOLD, GL.GREY, GL.GREEN, GL.RED
local Rn = {}
ns.Runs = Rn

-- 1.29.0: the list lives in GroupReader.lua, with WoW Forever's own dungeons and level ranges.
Rn.DUNGEONS = {}
for _, d in ipairs(ns.Reader.DUNGEONS) do Rn.DUNGEONS[#Rn.DUNGEONS + 1] = { d[1], d[2], d[3], d[4] > 5 and d[4] or nil } end
-- The ones near your level, so the list fits on the screen. all = every one.
function Rn.Choices(all)
  local lvl, o = UnitLevel("player") or 1, {}
  for _, d in ipairs(Rn.DUNGEONS) do if all or (lvl >= d[2] - 6 and lvl <= d[3] + 6) then o[#o + 1] = d end end
  return o
end
Rn.RAIDS = { "Onyxia's Lair", "Barrow Deeps", "Hyjal Summit" }
Rn.SPOTS = { [5] = { tank = 1, heal = 1, dps = 3 }, [10] = { tank = 2, heal = 3, dps = 5 },
             [20] = { tank = 3, heal = 5, dps = 12 }, [40] = { tank = 5, heal = 10, dps = 25 } }
local ROLE_LABEL = { tank = "Tank", heal = "Healer", dps = "Damage" }

Bd.Define("run", {
  fields = { what = { "s", 40 }, size = { "n", 5, 40 }, at = { "n", 0, 4102444800 }, note = { "s", 100 },
             state = { "s", 10 }, signups = { "map", 60, 20 } },   -- name -> "role@time signed up"
  -- The person who posted it (or an officer) runs it; everyone else can only sign themselves up or off.
  may = function(new, old, who)
    if not new.gone and not (new.what and new.size) then return false end
    if who == (old or new).by or Bd.IsOfficerName(who) then return Bd.OwnId(new) or old ~= nil end
    if not (old and old.state == "open" and Bd.SameExcept(new, old, "signups", who)) then return false end
    local v = new.signups[who]
    return v == nil or ROLE_LABEL[Rn.Role(v)] ~= nil
  end,
  finished = function(o) return o.state ~= "open" end,
  expire = function(o) return (o.at or 0) + 6 * 3600 < time() end,
  keepDays = 1,
  onChange = function(o, old, fromWire)
    if fromWire and not old and o.state == "open" then
      ns.Print(GOLD .. "New run:|r " .. o.what .. " " .. Rn.When(o.at) .. " by " .. o.by .. ". Sign up in Guild life > Runs.")
    end
    if not fromWire or not old then return end
    -- tell the person who posted it when someone signs up
    if o.by == ns.Me() then
      for name, v in pairs(o.signups or {}) do
        if not (old.signups or {})[name] then ns.Print(name .. " signed up for " .. o.what .. " as " .. (ROLE_LABEL[Rn.Role(v)] or "?") .. ".") end
      end
    end
    if o.state == "cancelled" and old.state == "open" and (old.signups or {})[ns.Me()] then
      ns.Print(RED .. "Cancelled:|r " .. o.what .. " " .. Rn.When(o.at) .. ".")
    end
  end,
})

-- A sign-up is "role@time": the role, and when they signed up (first come, first served).
function Rn.Role(v) return type(v) == "string" and v:match("^(%a+)") or nil end
local function Stamp(v) return tonumber(type(v) == "string" and v:match("@(%d+)$")) or 0 end

function Rn.When(t)
  if not t then return "" end
  local d = date("*t", t)
  local today = date("*t")
  local day
  if d.yday == today.yday and d.year == today.year then day = "today"
  elseif d.yday == today.yday + 1 and d.year == today.year then day = "tomorrow"
  else day = date("%A", t) end
  return day .. " at " .. date("%I:%M %p", t):gsub("^0", "")
end

function Rn.List()
  local l = {}
  for _, o in ipairs(Bd.List("run")) do if o.state == "open" then l[#l + 1] = o end end
  table.sort(l, function(a, b) return (a.at or 0) < (b.at or 0) end)
  return l
end

-- Who has a spot and who's a backup, by role, in sign-up order (names sorted for a stable answer).
function Rn.Fill(o)
  local spots = Rn.SPOTS[o.size] or Rn.SPOTS[5]
  local by = { tank = {}, heal = {}, dps = {} }
  local names = {}
  for name in pairs(o.signups or {}) do names[#names + 1] = name end
  -- the leader first, then in the order people signed up
  table.sort(names, function(a, b)
    if (a == o.by) ~= (b == o.by) then return a == o.by end
    local sa, sb = Stamp(o.signups[a]), Stamp(o.signups[b])
    if sa ~= sb then return sa < sb end
    return a < b
  end)
  for _, name in ipairs(names) do
    local role = Rn.Role(o.signups[name])
    if by[role] then table.insert(by[role], name) end
  end
  local out = {}
  for role, list in pairs(by) do
    out[role] = { go = {}, wait = {}, need = spots[role] }
    for i, name in ipairs(list) do
      if i <= spots[role] then table.insert(out[role].go, name) else table.insert(out[role].wait, name) end
    end
  end
  return out
end

-- 1.30.0: what each class brings, and what the group doesn't have yet.
local BRINGS = {
  { "Stamina", "PRIEST" }, { "Intellect", "MAGE" }, { "Mark of the Wild", "DRUID" }, { "Blessings", "PALADIN" }, { "Battle Shout", "WARRIOR" },
  { "Healthstones and summons", "WARLOCK" }, { "Rez in a fight", "DRUID" }, { "Traps and Tranquilizing Shot", "HUNTER" }, { "Locks and Sap", "ROGUE" }, { "Totems", "SHAMAN" },
}
local function ClassOf(name)
  local c = (ns.db.members[name] or {}).class or (ns.Announce.Roster()[name] or {}).class
  return type(c) == "string" and c:upper() or nil
end
function Rn.Brings(o)
  local have, got, miss, inGuild = {}, {}, {}, {}
  for _, r in pairs(ns.Announce.Roster()) do if type(r.class) == "string" then inGuild[r.class:upper()] = true end end
  local fill = Rn.Fill(o)
  for _, f in pairs(fill) do for _, n in ipairs(f.go) do local c = ClassOf(n); if c then have[c] = have[c] or {}; table.insert(have[c], n) end end end
  for _, b in ipairs(BRINGS) do
    if have[b[2]] then got[#got + 1] = { b[1], have[b[2]] } elseif inGuild[b[2]] then miss[#miss + 1] = b[1] end          -- only what somebody in the guild could bring
  end
  return got, miss
end
-- Raid groups of five: tanks spread out first, then healers, then everybody else, so no group is without a healer while there are enough.
function Rn.Groups(o)
  local fill, n = Rn.Fill(o), math.max(1, math.ceil(o.size / 5))
  local g = {}
  for i = 1, n do g[i] = {} end
  local at = 0
  for _, role in ipairs({ "tank", "heal", "dps" }) do
    for _, name in ipairs(fill[role].go) do
      for _ = 1, n do at = at % n + 1; if #g[at] < 5 then break end end
      table.insert(g[at], { name = name, role = role })
    end
  end
  return g
end
local function RunTip(self)
  local o = self.item
  GameTooltip:SetOwner(self, "ANCHOR_TOPLEFT"); GameTooltip:ClearLines()
  GameTooltip:AddLine(o.what .. ", " .. Rn.When(o.at), 0.83, 0.69, 0.22)
  local got, miss = Rn.Brings(o)
  for _, b in ipairs(got) do GameTooltip:AddDoubleLine(b[1], table.concat(b[2], ", "), 1, 1, 1, 0.6, 1, 0.6) end
  if #miss > 0 then GameTooltip:AddLine("Nobody yet for: " .. table.concat(miss, ", "), 0.65, 0.65, 0.65, true) end
  if o.size > 5 then
    GameTooltip:AddLine(" "); GameTooltip:AddLine("Groups", 0.83, 0.69, 0.22)
    for i, g in ipairs(Rn.Groups(o)) do
      local l = {}
      for _, m in ipairs(g) do l[#l + 1] = (m.role == "tank" and "|cff66aaff" or m.role == "heal" and GREEN or "|cffffffff") .. (m.name:match("^(%S+)")) .. "|r" end
      if #l > 0 then GameTooltip:AddDoubleLine("Group " .. i, table.concat(l, ", "), 1, 1, 1, 1, 1, 1) end
    end
  end
  GameTooltip:Show()
end

function Rn.Post(what, size, at, note)
  if not what then return ns.Print("Pick a dungeon or raid first.") end
  local o = Bd.Write("run", Bd.NewId(), { what = what, size = size, at = at, note = (note ~= "" and note) or nil, state = "open", signups = {} })
  if o then ns.Print("Posted: " .. o.what .. " " .. Rn.When(o.at) .. ".") end
  return o
end

function Rn.SignUp(o, role)
  local s = {}
  for k, v in pairs(o.signups or {}) do s[k] = v end
  s[ns.Me()] = role and (role .. "@" .. time()) or nil
  Bd.Write("run", o.id, { signups = s })
end

function Rn.Cancel(o) Bd.Write("run", o.id, { state = "cancelled" }) end

-- Party invites for everyone with a spot; a raid if there are more than five.
function Rn.InviteAll(o)
  local fill = Rn.Fill(o)
  local list = {}
  for _, role in ipairs({ "tank", "heal", "dps" }) do for _, n in ipairs(fill[role].go) do if n ~= ns.Me() then list[#list + 1] = n end end end
  if #list == 0 then return ns.Print("Nobody else has a spot yet.") end
  local invite = (C_PartyInfo and C_PartyInfo.InviteUnit) or InviteUnit
  if not invite then return ns.Print("The game won't let add-ons send party invites here.") end
  for i, n in ipairs(list) do
    ns.After((i - 1) * 0.4, function()
      if i == 5 and C_PartyInfo and C_PartyInfo.ConvertToRaid and not (IsInRaid and IsInRaid()) then pcall(C_PartyInfo.ConvertToRaid) end
      local ok, err = pcall(invite, n)
      ns.Log("runs", (ok and "invited " or "couldn't invite ") .. n .. (ok and "" or (": " .. tostring(err))))
    end)
  end
  ns.Print("Inviting " .. #list .. " for " .. o.what .. ".")
end

-- Reminders: 10 minutes before, for everyone signed up; the poster also gets Invite everyone.
ns.OnReady(function()
  C_Timer.NewTicker(30, ns.Guard("run reminders", function()
    ns.db.settings.runTold = ns.db.settings.runTold or {}
    local told = ns.db.settings.runTold
    for _, o in ipairs(Rn.List()) do
      local left = (o.at or 0) - time()
      if left <= 600 and left > -1800 and not told[o.id] and ((o.signups or {})[ns.Me()] or o.by == ns.Me()) then
        told[o.id] = true
        if PlaySound and SOUNDKIT then pcall(PlaySound, SOUNDKIT.READY_CHECK or 8960) end
        ns.Print(GOLD .. o.what .. "|r starts " .. (left > 60 and ("in " .. math.floor(left / 60) .. " minutes") or "now") ..
          (o.by == ns.Me() and ". Guild life > Runs has Invite everyone." or (" (" .. o.by .. " is leading)")))
      end
    end
  end))
end)

---------------------------------------------------------------------------
-- Section
---------------------------------------------------------------------------
local ui = { size = 5 }
local function DayOptions()
  local o = {}
  for d = 0, 6 do
    local t = time() + d * 86400
    o[#o + 1] = { label = d == 0 and "Today" or d == 1 and "Tomorrow" or date("%A", t), value = d, current = ui.day == d }
  end
  return o
end
local function TimeOptions()
  local o = { { label = "Right now", value = -1, current = ui.time == -1 } }
  -- hourly in the day, every half hour in the evening (keeps the list short enough to fit on screen)
  for h = 9, 23 do
    for _, m in ipairs(h >= 17 and { 0, 30 } or { 0 }) do
      local v = h * 60 + m
      local label = ((h % 12 == 0) and 12 or (h % 12)) .. ":" .. (m == 0 and "00" or "30") .. (h < 12 and " AM" or " PM")
      o[#o + 1] = { label = label, value = v, current = ui.time == v }
    end
  end
  return o
end
local function StartTime()
  if ui.time == -1 or ui.time == nil then return time() + 60 end
  local d = date("*t", time() + (ui.day or 0) * 86400)
  d.hour, d.min, d.sec = math.floor(ui.time / 60), ui.time % 60, 0
  return time(d)
end

GL.Add("runs", "Runs", "Interface\\Icons\\INV_Misc_Key_03", function(p)
  local h = GL.Text(p, "GameFontNormalLarge"); h:SetPoint("TOPLEFT", 4, -4); h:SetText("Dungeon and raid sign-ups")
  local form = CreateFrame("Frame", nil, p)
  form:SetPoint("TOPLEFT", h, "BOTTOMLEFT", 0, -8); form:SetPoint("RIGHT", -4, 0); form:SetHeight(64)
  ui.what = ns.UI.Dropdown(form, 210, function()
    local o = {}
    local lvl = UnitLevel("player") or 1
    for _, d in ipairs(Rn.Choices(ui.all)) do
      local fits = lvl >= d[2] - 3 and lvl <= d[3] + 2
      o[#o + 1] = { label = (fits and "" or GREY) .. d[1] .. " (" .. d[2] .. "-" .. d[3] .. ")" .. (fits and "" or "|r"), value = "d:" .. d[1], current = ui.whatKey == "d:" .. d[1] }
    end
    for _, r in ipairs(Rn.RAIDS) do o[#o + 1] = { label = r .. " (raid)", value = "r:" .. r, current = ui.whatKey == "r:" .. r } end
    if not ui.all then o[#o + 1] = { label = GREY .. "Show every dungeon|r", value = "all" } end
    return o
  end, function(v)
    if v == "all" then ui.all = true; ns.After(0, function() ui.what:Click() end); return end
    ui.all = false
    ui.whatKey = v
    ui.whatName = v:sub(3)
    ui.size = v:sub(1, 1) == "r" and 40 or 5
    for _, d in ipairs(Rn.DUNGEONS) do if d[1] == ui.whatName and d[4] then ui.size = d[4] end end
    ui.what.label:SetText(ui.whatName); ui.sizeDD.label:SetText(ui.size .. " players")
  end)
  ui.what:SetPoint("TOPLEFT", 0, 0); ui.what.label:SetText("Pick a dungeon or raid")
  ui.sizeDD = ns.UI.Dropdown(form, 110, function()
    local o = {}
    for _, n in ipairs({ 5, 10, 20, 40 }) do o[#o + 1] = { label = n .. " players", value = n, current = ui.size == n } end
    return o
  end, function(v) ui.size = v; ui.sizeDD.label:SetText(v .. " players") end)
  ui.sizeDD:SetPoint("LEFT", ui.what, "RIGHT", 6, 0); ui.sizeDD.label:SetText("5 players")
  ui.day, ui.time = 0, -1
  ui.dayDD = ns.UI.Dropdown(form, 110, DayOptions, function(v) ui.day = v; ui.dayDD.label:SetText(v == 0 and "Today" or v == 1 and "Tomorrow" or date("%A", time() + v * 86400)) end)
  ui.dayDD:SetPoint("LEFT", ui.sizeDD, "RIGHT", 6, 0); ui.dayDD.label:SetText("Today")
  ui.timeDD = ns.UI.Dropdown(form, 110, TimeOptions, function(v)
    ui.time = v
    for _, o in ipairs(TimeOptions()) do if o.value == v then ui.timeDD.label:SetText(o.label) end end
  end)
  ui.timeDD:SetPoint("LEFT", ui.dayDD, "RIGHT", 6, 0); ui.timeDD.label:SetText("Right now")
  ui.note = ns.UI.SearchBox(form, 330, "Note (optional): 'need a healer', 'quest run'", function() end)
  ui.note:SetPoint("TOPLEFT", ui.what, "BOTTOMLEFT", 0, -6)
  ui.role = nil
  local post = ns.UI.Button(form, "Post the run", 120, function()
    if Rn.Post(ui.whatName, ui.size, StartTime(), ui.note:GetText()) then
      ui.note:SetText(""); ui.note.Hint()
      -- the poster signs up too, as what they can play (first ticked role on Party up)
      local roles = ns.Profile.Mine().roles or {}
      local mine = roles.tank and "tank" or roles.heal and "heal" or "dps"
      local list = Rn.List()
      for _, o in ipairs(list) do if o.by == ns.Me() and not (o.signups or {})[ns.Me()] then Rn.SignUp(o, mine) end end
    end
  end)
  post:SetPoint("LEFT", ui.note, "RIGHT", 8, 0)
  post.tip = "Posts it for the whole guild and signs you up as your first role from Party up."

  ui.list = GL.List(p, 92, function(r)
    r.title = GL.Text(r, "GameFontNormal"); r.title:SetPoint("TOPLEFT", 6, -5); r.title:SetPoint("RIGHT", -240, 0); r.title:SetWordWrap(false)
    r.note = GL.Text(r, "GameFontHighlightSmall"); r.note:SetPoint("TOPLEFT", r.title, "BOTTOMLEFT", 0, -3); r.note:SetPoint("RIGHT", -240, 0); r.note:SetWordWrap(false)
    r.lines = {}
    for i, role in ipairs({ "tank", "heal", "dps" }) do
      local l = GL.Text(r, "GameFontHighlightSmall")
      l:SetPoint("TOPLEFT", r.note, "BOTTOMLEFT", 0, -3 - (i - 1) * 14); l:SetPoint("RIGHT", -240, 0); l:SetWordWrap(false)
      r.lines[role] = l
    end
    r:EnableMouse(true); r:SetScript("OnEnter", RunTip); r:SetScript("OnLeave", function() GameTooltip:Hide() end)
    r.btn = {}
    local prev
    for _, role in ipairs({ "tank", "heal", "dps" }) do
      local b = ns.UI.Button(r, ROLE_LABEL[role], 72, function()   -- click again to sign off
        local cur = Rn.Role((r.item.signups or {})[ns.Me()])
        Rn.SignUp(r.item, cur ~= role and role or nil)
      end)
      b:SetHeight(22)
      if prev then b:SetPoint("RIGHT", prev, "LEFT", -4, 0) else b:SetPoint("TOPRIGHT", -6, -6) end
      prev = b
      r.btn[role] = b
    end
    -- 1.30.0: where's the door?
    r.door = ns.UI.Button(r, "Show the entrance", 130, function() ns.Places.Go(ns.Places.Dungeon(r.item.what)) end)
    r.door:SetHeight(22); r.door:SetPoint("BOTTOMRIGHT", -6, 6)
    r.door.tip = "Opens your map on it and marks the spot."
    r.inv = ns.UI.Button(r, "Invite everyone", 130, function() Rn.InviteAll(r.item) end)
    r.inv:SetHeight(22); r.inv:SetPoint("TOPRIGHT", r.btn.tank, "BOTTOMRIGHT", 0, -6)
    r.cancel = ns.UI.Button(r, "Cancel", 70, function() Rn.Cancel(r.item) end)
    r.cancel:SetHeight(22); r.cancel:SetPoint("RIGHT", r.inv, "LEFT", -4, 0)
  end, function(r, o)
    local fill = Rn.Fill(o)
    local mine = Rn.Role((o.signups or {})[ns.Me()])
    r.title:SetText(GOLD .. o.what .. "|r  " .. Rn.When(o.at) .. GREY .. "  · " .. o.size .. " players · led by " .. o.by .. "|r")
    r.note:SetText(GREY .. (o.note or "") .. "|r")
    for role, l in pairs(r.lines) do
      local f = fill[role]
      local full = #f.go >= f.need
      l:SetText((full and GREEN or "|cffffffff") .. ROLE_LABEL[role] .. " " .. #f.go .. "/" .. f.need .. "|r  " .. table.concat(f.go, ", ") ..
        (#f.wait > 0 and (GREY .. "   backup: " .. table.concat(f.wait, ", ") .. "|r") or ""))
    end
    for role, b in pairs(r.btn) do b.label:SetText((mine == role and GREEN or "") .. ROLE_LABEL[role] .. (mine == role and "|r" or "")) end
    local lead = o.by == ns.Me() or ns.IsOfficer()
    r.inv:SetShown(o.by == ns.Me()); r.cancel:SetShown(lead)
    r.door:SetShown(ns.Places.Dungeon(o.what) ~= nil)
  end)
  ui.list.panel:SetPoint("TOPLEFT", form, "BOTTOMLEFT", 0, -6)
  ui.list.panel:SetPoint("BOTTOMRIGHT", 0, 0)
end, function()
  ui.list:SetData(Rn.List(), "No runs posted. Pick a dungeon or raid above and post one!")
end, 15)
