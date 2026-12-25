-- Last Watch: notes left in the world. (1.30.0)
-- Leave a note where you're standing: a tip, a warning, a place to meet. Guildies see it on their map, and get to read it when they
-- walk by. It joins the places on the map, so the signpost switches it on and off and Find anything can look through it.
-- Everybody can have ten up at a time. A note lasts 30 days, a meeting place one day. Whoever left it, or an officer, takes it down.
local _, ns = ...
local IsInGuild = ns.InGuild              -- Last Watch only (Core.lua)
local GL, Bd, GM = ns.GuildLife, ns.Board, ns.GuildMap
local GOLD, GREY = GL.GOLD, GL.GREY
local N = {}
ns.LeftNotes = N

local DAY, MOST, NEAR = 86400, 10, 0.012
local KINDS = { note = "Note", tip = "Tip", warn = "Careful", meet = "Meet here" }
N.KINDS = KINDS

local function Has(who, not_)
  local n = 0
  for _, o in ipairs(Bd.List("left")) do if o.by == who and o.id ~= not_ then n = n + 1 end end
  return n
end
Bd.Define("left", {
  fields = { text = { "s", 140 }, kind = { "s", 6 }, m = { "n", 1, 100000 }, x = { "n", 0, 10000 }, y = { "n", 0, 10000 } },
  may = function(new, old, who)
    if new.gone then return Bd.IsOfficerName(who) or (old or new).by == who end
    return new.by == who and Bd.OwnId(new) and KINDS[new.kind or ""] ~= nil and new.text ~= nil and new.m ~= nil and new.x ~= nil and new.y ~= nil
      and (old ~= nil or Has(who, new.id) < MOST)
  end,
  expire = function(o) return time() - (o.made or 0) > (o.kind == "meet" and 1 or 30) * DAY end,
  onChange = function() if ns.Places then ns.Places.Changed() end end,
})

function N.List()
  local l = Bd.List("left")
  table.sort(l, function(a, b) return a.made > b.made end)
  return l
end

function N.Leave(kind, text)
  text = ns.Line(text or ""):gsub("^%s+", ""):gsub("%s+$", "")
  if text == "" then return ns.Print("Write something first.") end
  local m, x, y = GM.Where()
  if not m then return ns.Print("You can't leave a note here: " .. tostring(x) .. ".") end
  if Has(ns.Me()) >= MOST then return ns.Print("You have " .. MOST .. " notes up already. Take one down first.") end
  local o, why = Bd.Write("left", Bd.NewId(), { kind = KINDS[kind] and kind or "note", text = text:sub(1, 140), m = m, x = x, y = y })
  if not o then return ns.Print(why or "That didn't work.") end
  ns.db.settings.notesRead = ns.db.settings.notesRead or {}
  ns.db.settings.notesRead[o.id] = time()
  ns.Print("Left it here. Guildies see it on their map, and when they walk by.")
  ns.Log("leftnotes", "left a note on map " .. m)
  return o
end
function N.TakeDown(o)
  local ok, why = Bd.Remove("left", o.id)
  if not ok then ns.Print(why or "That didn't work.") end
end
function N.Place(o) return { kind = "left", m = o.m, x = o.x / 10000, y = o.y / 10000, name = o.text, side = 0, what = "", by = o.by, note = o } end

-- Walking by one: read it once.
local function On() return ns.db.settings.notesNear ~= false end
N.On = On
function N.SetOn(v) ns.db.settings.notesNear = v and true or false end
local function Look()
  if not On() or not IsInGuild() or (InCombatLockdown and InCombatLockdown()) or (UnitOnTaxi and UnitOnTaxi("player")) then return end
  local list = Bd.List("left")
  if #list == 0 then return end
  local m, x, y = GM.Where()
  if not m then return end
  local read = ns.db.settings.notesRead or {}
  ns.db.settings.notesRead = read
  for _, o in ipairs(list) do
    if o.m == m and not read[o.id] and ns.Sync.InGuild(o.by) and math.abs(o.x - x) / 10000 + math.abs(o.y - y) / 10000 < NEAR then
      read[o.id] = time()
      ns.Print(GOLD .. KINDS[o.kind] .. "|r from " .. o.by .. ": \"" .. o.text .. "\"")
      if PlaySound and SOUNDKIT then pcall(PlaySound, SOUNDKIT.MAP_PING or 3175) end
      ns.Log("leftnotes", "walked by a note from " .. o.by)
      return
    end
  end
end
N._Look = Look
ns.OnReady(function()
  C_Timer.NewTicker(3, ns.Guard("left notes", Look))
  local read = ns.db.settings.notesRead or {}
  for id, t in pairs(read) do if time() - t > 40 * DAY then read[id] = nil end end
end)

local ui = { kind = "note" }
GL.Add("left", "Notes", "Interface\\Icons\\INV_Misc_Note_01", function(p)
  local h = GL.Text(p, "GameFontNormalLarge"); h:SetPoint("TOPLEFT", 4, -4); h:SetText("Notes left in the world")
  local sub = GL.Text(p, "GameFontHighlightSmall", 0.85, 0.85, 0.85); sub:SetPoint("TOPLEFT", h, "BOTTOMLEFT", 0, -6); sub:SetPoint("RIGHT", -6, 0)
  sub:SetText("Found a good spot, a nasty surprise, or a place to meet? Leave a note where you're standing.")
  ui.what = ns.UI.Dropdown(p, 120, function()
    local o = {}
    for _, k in ipairs({ "note", "tip", "warn", "meet" }) do o[#o + 1] = { label = KINDS[k] .. (k == "meet" and GREY .. " (one day)|r" or ""), value = k, current = ui.kind == k } end
    return o
  end, function(v) ui.kind = v; ui.what.label:SetText(KINDS[v]) end)
  ui.what:SetPoint("TOPLEFT", sub, "BOTTOMLEFT", 0, -10); ui.what.label:SetText(KINDS.note)
  ui.text = ns.UI.SearchBox(p, 380, "What should they know?", function() end); ui.text:SetPoint("LEFT", ui.what, "RIGHT", 8, 0)
  if ui.text.SetMaxLetters then ui.text:SetMaxLetters(140) end
  local go = ns.UI.Button(p, "Leave it here", 120, function() if N.Leave(ui.kind, ui.text:GetText()) then ui.text:SetText(""); ui.text.Hint() end end)
  go:SetPoint("LEFT", ui.text, "RIGHT", 8, 0)
  ui.near = GL.Check(p, "Read them to me when I walk by", On, N.SetOn, "One line in your chat, once for each note.")
  ui.near:SetPoint("TOPLEFT", ui.what, "BOTTOMLEFT", -4, -6)
  ui.list = GL.List(p, 46, function(r)
    r.text = GL.Text(r, "GameFontHighlight"); r.text:SetPoint("TOPLEFT", 6, -5); r.text:SetPoint("RIGHT", -220, 0); r.text:SetWordWrap(false)
    r.who = GL.Text(r, "GameFontHighlightSmall"); r.who:SetPoint("TOPLEFT", r.text, "BOTTOMLEFT", 0, -3); r.who:SetPoint("RIGHT", -220, 0); r.who:SetWordWrap(false)
    r.go = ns.UI.Button(r, "Take me there", 110, function() ns.Places.Go(N.Place(r.item)) end); r.go:SetHeight(22); r.go:SetPoint("RIGHT", -6, 0)
    r.down = ns.UI.Button(r, "Take down", 90, function() N.TakeDown(r.item) end); r.down:SetHeight(22); r.down:SetPoint("RIGHT", r.go, "LEFT", -4, 0)
  end, function(r, o)
    r.text:SetText(GOLD .. KINDS[o.kind] .. ":|r " .. o.text)
    r.who:SetText(GREY .. o.by .. " · " .. (GM.MapName(o.m) or "somewhere") .. " · " .. GL.Ago(o.made) .. "|r")
    r.down:SetShown(o.by == ns.Me() or ns.IsOfficer())
  end)
  ui.list.panel:SetPoint("TOPLEFT", ui.near, "BOTTOMLEFT", 4, -6); ui.list.panel:SetPoint("BOTTOMRIGHT", 0, 0)
end, function()
  ui.near.Sync()
  ui.list:SetData(N.List(), "No notes yet. Be the first.")
end, 46)
function N.Status() return #Bd.List("left") .. " up, reading them when you walk by: " .. tostring(On()) end
