-- Last Watch: the officer export for lastwatch.gg.
-- One block of text with the roster, the crafters and everyone's character sheets.
-- Officer notes are never included.

local _, ns = ...
local IsInGuild = ns.InGuild              -- Last Watch only (Core.lua)
local GetNumGuildMembers = ns.GuildCount   -- Last Watch only (Core.lua)
local E = {}
ns.Export = E

local J = ns.Json

local SLOT_NAMES = {
  [1] = "Head", [2] = "Neck", [3] = "Shoulder", [4] = "Shirt", [5] = "Chest", [6] = "Waist", [7] = "Legs",
  [8] = "Feet", [9] = "Wrist", [10] = "Hands", [11] = "Finger1", [12] = "Finger2", [13] = "Trinket1",
  [14] = "Trinket2", [15] = "Back", [16] = "MainHand", [17] = "OffHand", [18] = "Ranged", [19] = "Tabard",
}

local function DaysSince(i)
  if not GetGuildRosterLastOnline then return nil end
  local y, m, d = GetGuildRosterLastOnline(i)
  if not y then return 0 end
  return (y or 0) * 365 + (m or 0) * 30 + (d or 0)
end

local function Roster()
  local list = J.Array()
  local n = GetNumGuildMembers() or 0
  for i = 1, n do
    local name, rankName, rankIndex, level, classDisplay, _, _, _, online = GetGuildRosterInfo(i)
    if name then
      local short = ns.Short(name)
      local known = ns.db.members[short]
      local race, sex
      if ns.Looks then race, sex = ns.Looks.For(short) end   -- 1.23.0: for the website's stand-in pictures
      list[#list + 1] = {
        name = short, rank = rankName, rankIndex = rankIndex, level = level, class = classDisplay,
        online = online and true or false, lastSeenDays = online and 0 or DaysSince(i),
        addon = known and known.addon or nil, altOf = known and ns.ClaimedMain(short) or nil,
        mainPicked = known and known.mainPicked, race = race, gender = sex,
      }
    end
  end
  table.sort(list, function(a, b)
    if a.rankIndex ~= b.rankIndex then return a.rankIndex < b.rankIndex end
    return a.name < b.name
  end)
  return list
end

local function Date(t) return t and date("!%Y-%m-%dT%H:%M:%SZ", t) or nil end

-- 1.30.0: a thousand sheets would make a 60 MB copy, and the website takes 8. The site keeps everybody it already has and only
-- changes who's in the file, so the copy has a size, and the ones the site hasn't had yet go in first. Whoever doesn't fit is in
-- the next one. In a guild where everybody fits, everybody is in it, as before.
-- ns.db.inCopy = { name = { t = which version of the sheet, n = saved files it has been in, at = the last one } }
local ROOM, TWICE = 5500000, 2                 -- in two saved files before it counts as delivered, in case one never got uploaded
local function Count(t) local n = 0; for _ in pairs(t or {}) do n = n + 1 end return n end
local function Weight(r)
  local w = 900 + Count(r.gear) * 130 + 80 * 95
  if r.stats then w = w + Count(r.stats.game) * 110 end
  if r.sheet then w = w + 40 * 95 end
  for _, p in pairs(r.profs or {}) do w = w + 200 + Count(p.recipes) * 75 + Count(p.mats) * 160 end
  return w
end
local chosen
local function Choose(inGuild)
  ns.db.inCopy = ns.db.inCopy or {}
  local list, was = {}, ns.db.inCopy
  local names = {}
  for name in pairs(ns.db.members) do names[#names + 1] = name end
  for _, name in ipairs(names) do
    if J.pause then J.pause() end
    local r = ns.db.members[name]
    if r and inGuild[name] and (r.level or (r.profs and next(r.profs))) then
      local w = was[name]
      local new = not w or w.t ~= r.t or w.n < TWICE
      list[#list + 1] = { name = name, w = Weight(r), mine = ns.Profile.IsMine(name), new = new, at = w and w.at or 0 }
    end
  end
  table.sort(list, function(a, b)
    if a.mine ~= b.mine then return a.mine end
    if a.new ~= b.new then return a.new end
    if a.at ~= b.at then return a.at < b.at end
    return a.name < b.name
  end)
  local pick, room, waiting = {}, ROOM, 0
  for _, x in ipairs(list) do
    if room >= x.w or x.mine then pick[#pick + 1] = x.name; room = room - x.w elseif x.new then waiting = waiting + 1 end
  end
  chosen = pick
  E.fits = { inIt = #pick, of = #list, waiting = waiting }
  return pick
end
E._Choose, E._SetRoom = Choose, function(n) ROOM = n end
-- The game writes the file at logout, so that's when who's in it counts.
local function Written()
  local was, now = ns.db.inCopy or {}, time()
  for _, name in ipairs(chosen or {}) do
    local r, w = ns.db.members[name], was[name]
    if r then was[name] = { t = r.t, n = (w and w.t == r.t and w.n or 0) + 1, at = now } end
  end
  for name in pairs(was) do if not ns.db.members[name] then was[name] = nil end end
  ns.db.inCopy = was
end

local function Breathe() if J.pause then J.pause() end end

local function Crafters(inGuild, names)
  local list = J.Array()
  for _, name in ipairs(names) do
    Breathe()
    local r = ns.db.members[name]
    if r and inGuild[name] and r.profs and next(r.profs) then
      local profs = J.Array()
      for pname, p in pairs(r.profs) do
        local recipes, items, mats = J.Array(), {}, {}
        for rname, item in pairs(p.recipes or {}) do
          recipes[#recipes + 1] = rname
          if item and item > 0 then items[rname] = item end
          local m = p.mats and p.mats[rname]
          if m and m.r and #m.r > 0 then
            local list = J.Array()
            for _, x in ipairs(m.r) do
              local nm = x.nm or (x.id and ns.ItemInfo(x.id)) or nil
              list[#list + 1] = { id = x.id, n = x.n, name = nm and ns.Clean(nm) or nil }
            end
            mats[rname] = { makes = m.y or 1, mats = list }
          end
        end
        table.sort(recipes)
        profs[#profs + 1] = { name = pname, skill = p.skill, max = p.max, recipes = recipes,
                              items = next(items) and items or nil, mats = next(mats) and mats or nil, updated = Date(p.scanned) }
      end
      table.sort(profs, function(a, b) return a.name < b.name end)
      list[#list + 1] = { name = name, class = r.className, altOf = ns.ClaimedMain(name), professions = profs }
    end
  end
  table.sort(list, function(a, b) return a.name < b.name end)
  return list
end

-- 1.18.0: every statistic the game keeps for the character, grouped the way the game groups them.
local function GameStats(s)
  if not (s and ns.GameStats) then return nil end
  local all = ns.GameStats.All(s)
  if #all == 0 then return nil end
  local list = J.Array()
  for _, st in ipairs(all) do list[#list + 1] = { group = st.group, label = st.label, value = st.value, n = st.n, money = st.money or nil } end
  return list
end

-- 1.20.0: the character panel's numbers, in the panel's order: [ { group, label, value, key, n } ].
local function Sheet(sh)
  if not (sh and ns.Sheet) then return nil end
  local rows = ns.Sheet.Rows(sh)
  if #rows == 0 then return nil end
  local list = J.Array()
  for _, row in ipairs(rows) do list[#list + 1] = { group = row.group, label = row.label, value = row.value, key = row.key, n = row.n } end
  return list
end

local function Characters(inGuild, names)
  local list = J.Array()
  for _, name in ipairs(names) do
    Breathe()
    local r = ns.db.members[name]
    if r and inGuild[name] and r.level then
      local gear = J.Array()
      for slot = 1, 19 do
        local g = r.gear and r.gear[slot]
        if g then
          local id, enchant = g:match("^(%d+):?(%d*)$")
          local gi = r.gearInfo and r.gearInfo[slot]
          gear[#gear + 1] = { slot = SLOT_NAMES[slot], item = tonumber(id), enchant = tonumber(enchant),
                              name = gi and gi.n, quality = gi and gi.q, ilvl = gi and gi.l }
        end
      end
      list[#list + 1] = { name = name, class = r.className, race = r.race, gender = r.sex, level = r.level, altOf = ns.ClaimedMain(name),
                          gear = gear, addon = r.addon, updated = Date(r.t),
                          source = r.source == "inspect" and "inspect" or nil, inspectedBy = r.inspectedBy,
                          stats = (r.stats and ns.Stats) and J.Array(ns.Stats.Rows(r.stats)) or nil,
                          statsSince = r.stats and Date(r.stats.since) or nil,
                          gameStats = GameStats(r.stats), gameStatsAt = r.stats and Date(r.stats.gameAt) or nil,
                          sheet = Sheet(r.sheet), sheetAt = type(r.sheet) == "table" and Date(r.sheet.at) or nil }
    end
  end
  table.sort(list, function(a, b) return a.name < b.name end)
  return list
end

-- 1.17.0: the guild's running totals, added up from everyone's stats, for the Hall of Heroes.
local function Milestones(roster, inGuild)
  local t = { hordeSlain = 0, quests = 0, mobKills = 0, deaths = 0, miles = 0, gold = 0, dungeonBosses = 0,
              raidBosses = 0, fish = 0, epicsWon = 0, level60 = 0, maxedProfessions = 0, members = #roster, counted = 0 }
  for _, m in ipairs(roster) do if (m.level or 0) >= 60 then t.level60 = t.level60 + 1 end end
  for name, r in pairs(ns.db.members) do
    if inGuild[name] then
      local s = r.stats
      if s then
        t.counted = t.counted + 1
        t.hordeSlain = t.hordeSlain + math.max(0, (s.hk or 0) - (s.hkStart or s.hk or 0))
        t.quests = t.quests + math.max(0, (s.quests or 0) - (s.questsStart or s.quests or 0))
        t.mobKills = t.mobKills + (s.mobKills or 0)
        t.deaths = t.deaths + (s.deathsTotal or 0)
        for _, mi in pairs(s.miles or {}) do t.miles = t.miles + (tonumber(mi) or 0) end
        t.gold = t.gold + (s.gold or 0)
        t.dungeonBosses = t.dungeonBosses + (s.dungeonBosses or 0)
        t.raidBosses = t.raidBosses + (s.raidBosses or 0)
        t.fish = t.fish + (s.fish or 0)
        t.epicsWon = t.epicsWon + (s.epicWins or 0)
      end
      for pname, p in pairs(r.profs or {}) do
        local cap = (pname == "Lockpicking") and nil or 300
        if cap and (p.skill or 0) >= cap then t.maxedProfessions = t.maxedProfessions + 1 end
      end
    end
  end
  t.miles = math.floor(t.miles)
  t.gold = math.floor(t.gold / 10000)   -- whole gold
  return t
end
E.Milestones = Milestones

-- 1.17.0: crafting orders for the website (no private notes), and each crafter's finished-order count.
local function Orders(inGuild)
  local O = ns.Orders
  local list = J.Array()
  for _, o in pairs(O.All()) do
    local s = O.State(o)
    if s ~= "cancelled" and s ~= "expired" then
      list[#list + 1] = { id = o.id, by = o.by, recipe = o.recipe, prof = o.prof, want = o.want, qty = o.qty,
                          item = o.item, crafter = o.crafter, state = s, placed = Date(o.made), changed = Date(o.t),
                          tip = (o.tip or 0) > 0 and math.floor(o.tip / 10000) or nil,
                          tipc = (o.tip or 0) > 0 and o.tip or nil }   -- in copper: tips can be under a gold
    end
  end
  table.sort(list, function(a, b) return (a.placed or "") > (b.placed or "") end)
  local counts = {}
  for who, n in pairs(O.Counts()) do if inGuild[who] then counts[who] = n end end
  return { list = list, made = counts }
end

function E.Build()
  local roster = Roster()
  local inGuild = {}
  for _, m in ipairs(roster) do inGuild[m.name] = true end
  local names = Choose(inGuild)        -- the names first, because the list of members can change while a build is spread over several frames
  local withAddon = 0
  for _, m in ipairs(roster) do if m.addon then withAddon = withAddon + 1 end end
  local data = {
    addon = "Last Watch", version = ns.VERSION, guild = ns.GUILD,   -- only ever built in Last Watch (SaveUpload and Show check)
    exportedBy = ns.Me(), exported = Date(time()), updated = date("%Y-%m-%d"),
    mine = J.Array(ns.Profile.MyCharacters()),   -- the uploader's own characters, for the website upload
    members = roster, crafters = Crafters(inGuild, names), characters = Characters(inGuild, names),
  }
  -- Guild bank fund, donor names (no amounts) and the join and leave log, for the website.
  if ns.Officer and ns.IsOfficer() then
    local od = ns.Officer.DB()
    local donors = ns.Officer.Donors()
    local log = {}
    for i = math.max(1, #od.log - 100), #od.log do local e = od.log[i]; log[#log + 1] = { date = Date(e.at), kind = e.kind, name = e.name, rank = e.to } end
    data.bank = { fund = ns.Officer.BankFund(), goal = ns.Officer.BANK_GOAL, bought = od.bankBought and true or false }
    data.donors = J.Array(donors)
    data.joinLog = J.Array(log)
    -- 1.28.0: who left or was kicked lately, for the officers' Discord channel. The site never shows it.
    if ns.Records then
      local ok, list = pcall(ns.Records.Departures)
      if ok then
        local out = {}
        for _, e in ipairs(list) do
          out[#out + 1] = { date = Date(e.t), kind = e.k, name = e.n, by = e.by, rank = e.r, level = e.lv, class = e.cl, days = e.d, daysAtLeast = e.dm, altOf = e.alt, unsure = e.u }
        end
        data.departures = J.Array(out)
      elseif ns.LogError then ns.LogError("records export", list) end
    end
  end
  -- The guild bank character's bags, bank and mail, from Stashwise. Officers add it, and so does
  -- the bank character itself (1.13.2), so opening the bank on it is enough to put it on the website.
  if ns.GuildBank and ns.GuildBank.MayShare() then
    local ok, gb = pcall(ns.GuildBank.Export)
    if ok then data.guildBank = gb elseif ns.LogError then ns.LogError("gbank", gb) end
  end
  -- 1.22.0: the gold in the real guild bank and its Money Log.
  if ns.Money and ns.IsOfficer() then
    local ok, gm = pcall(ns.Money.Export)
    if ok then data.guildMoney = gm elseif ns.LogError then ns.LogError("money", gm) end
  end
  -- 1.28.0: the guild calendar, for the website's Events page.
  if ns.Calendar and ns.IsOfficer() then
    local ok, c = pcall(ns.Calendar.Export)
    if ok then data.calendar = c elseif ns.LogError then ns.LogError("gcal export", c) end
  end
  -- 1.30.0: who needs what for the Darkmoon Faire and reputations.
  if ns.Needs and ns.IsOfficer() then
    local ok, n = pcall(ns.Needs.ForExport, J)
    if ok then data.needs = n elseif ns.LogError then ns.LogError("needs export", n) end
  end
  -- 1.17.0: guild milestones and crafting orders (officers' files).
  if ns.IsOfficer() then
    local ok, m = pcall(Milestones, roster, inGuild)
    if ok then data.milestones = m elseif ns.LogError then ns.LogError("export", m) end
    if ns.Orders then
      local ok2, o = pcall(Orders, inGuild)
      if ok2 then data.orders = o elseif ns.LogError then ns.LogError("export", o) end
    end
  end
  -- 1.29.0: where everyone was when someone asked for a group, for Officers' Quarters > Group requests. Never on a public page.
  if ns.Together and ns.IsOfficer() then
    local ok, l = pcall(ns.Together.ExportAsked, Date)
    if ok then
      for _, a in ipairs(l) do a.people = J.Array(a.people) end
      data.askZones = J.Array(l)
    elseif ns.LogError then ns.LogError("asked export", l) end
  end
  -- Raid points and past raids (officers' copy), for the website's standings page later.
  if ns.Raid and ns.IsOfficer() then
    local d = ns.Raid.DB()
    local st = {}
    for main, s in pairs(d.standings) do st[#st + 1] = { name = main, ep = s.ep or 0, gp = s.gp or 100, items = s.items or 0 } end
    table.sort(st, function(a, b) return (a.ep / math.max(1, a.gp)) > (b.ep / math.max(1, b.gp)) end)
    local raids = {}
    for i = 1, math.min(30, #d.history) do
      local h = d.history[i]
      local loot = {}
      for _, l in ipairs(h.loot or {}) do loot[#loot + 1] = { item = l.item, id = l.id, winner = l.winner, bid = l.bid, gp = l.gp } end
      local people = {}
      for _, p in ipairs(h.people or {}) do people[#people + 1] = { name = p.name, ep = p.ep, status = p.status } end
      raids[#raids + 1] = { instance = h.instance, date = Date(h.started), bosses = J.Array(h.bosses or {}), loot = J.Array(loot), people = J.Array(people) }
    end
    data.standings = J.Array(st)
    data.raids = J.Array(raids)
    data.lastDecay = d.lastDecay
  end
  return J.Encode(data), #roster, withAddon
end

---------------------------------------------------------------------------
-- The export window: same navy and gold look as the main window
---------------------------------------------------------------------------
local win

local function MakeWindow()
  local U = ns.UI
  local GOLDC = U.GOLDC
  local f = CreateFrame("Frame", "LastWatchExportFrame", UIParent, U.BT)
  f:SetSize(600, 500)
  f:SetPoint("CENTER")
  f:SetFrameStrata("DIALOG")
  f:SetToplevel(true)
  U.Skin(f, U.NAVY, GOLDC, 16)
  f:SetMovable(true); f:EnableMouse(true); f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", f.StartMoving); f:SetScript("OnDragStop", f.StopMovingOrSizing)
  f:SetClampedToScreen(true)
  tinsert(UISpecialFrames, "LastWatchExportFrame")

  local crest = f:CreateTexture(nil, "ARTWORK")
  ns.SetCrest(crest)
  crest:SetSize(40, 40); crest:SetPoint("TOPLEFT", 18, -14)
  local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
  title:SetPoint("TOPLEFT", crest, "TOPRIGHT", 12, -2)
  title:SetTextColor(GOLDC[1], GOLDC[2], GOLDC[3])
  title:SetText("Website export")
  local sub = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  sub:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 1, -4)
  f.sub = sub
  local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
  close:SetPoint("TOPRIGHT", -6, -6)
  U.Divider(f, -68)

  -- Three simple steps
  local steps = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  steps:SetPoint("TOPLEFT", 22, -80); steps:SetPoint("RIGHT", -22, 0)
  steps:SetJustifyH("LEFT"); steps:SetSpacing(4)
  steps:SetText("Everything below is already selected.\n" ..
    "|cffd4af371.|r Press |cffd4af37Ctrl+C|r to copy it.\n" ..
    "|cffd4af372.|r On lastwatch.gg, open |cffd4af37Upload add-on file|r in the Member Hall and paste it with |cffd4af37Ctrl+V|r.")

  local panel = CreateFrame("Frame", nil, f, U.BT)
  panel:SetPoint("TOPLEFT", 18, -146); panel:SetPoint("BOTTOMRIGHT", -18, 64)
  U.Skin(panel, { 0, 0, 0, 0.55 }, GOLDC, 12)
  local scroll = CreateFrame("ScrollFrame", nil, panel, "UIPanelScrollFrameTemplate")
  scroll:SetPoint("TOPLEFT", 10, -10); scroll:SetPoint("BOTTOMRIGHT", -30, 10)
  local box = CreateFrame("EditBox", nil, scroll)
  box:SetMultiLine(true); box:SetAutoFocus(false); box:SetMaxLetters(0)
  box:SetFontObject(ChatFontSmall or ChatFontNormal)
  box:SetWidth(520)
  box:SetTextColor(0.85, 0.85, 0.85)
  box:SetScript("OnEscapePressed", function() f:Hide() end)
  -- Read-only: typing puts the text back the way it was.
  box:SetScript("OnTextChanged", function(self, user) if user then self:SetText(f.text or ""); self:HighlightText() end end)
  -- Clicking in the box keeps everything selected, ready for Ctrl+C.
  box:SetScript("OnEditFocusGained", function(self) self:HighlightText() end)
  box:SetScript("OnMouseUp", function(self) self:HighlightText() end)
  scroll:SetScrollChild(box)
  f.box = box

  local done = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  done:SetPoint("BOTTOM", 0, 30)
  f.done = done

  return f
end

function E.Show()
  if not ns.CanExport() then ns.Print("the website export is for officers."); return end
  ns.RequestRoster()
  ns.After(1.5, function()
    local text, total, withAddon = E.Build()
    win = win or MakeWindow()
    win.text = text
    win.sub:SetText(total .. " members  ·  " .. withAddon .. " with the add-on  ·  " .. string.format("%.0f", #text / 1024) .. " KB")
    win.done:SetText("|cff40ff40Selected.|r Press |cffd4af37Ctrl+C|r now.")
    win.box:SetText(text)
    win:Show()
    win.box:SetFocus()
    win.box:HighlightText()
  end)
end

ns.Command("export", "officers: the website export", E.Show)

-- Every time you log out or /reload, the game saves the add-on's data to a file on your computer.
-- We keep a ready-made copy of the export in it, so the website upload can read the file directly.
-- The copy is refreshed while you play (the game can drop guild info during logout), and again at logout
-- only if the guild roster is still readable then.
-- 1.12.2: the game reports a roster change about once a minute even when nothing changed, and the export
-- carries times that move on their own, so it was rebuilt and saved every minute. Now a roster change only
-- saves when the member count changed or 5 minutes have passed; the 5-minute timer skips if one just ran.
local lastSave, lastCount = 0, nil
local job                                  -- the build going on in the background, if any
local function Keep(why, text, count, members)
  -- The game reports a roster change every minute even when nothing changed. Only save (and log)
  -- when the data really changed; the export time stamp alone doesn't count.
  local old = ns.db.upload
  if why == "roster changed" and type(old) == "string" and #old == #text then
    local function Sig(t) return (t:gsub('"exported": *"[^"]*"', "", 1)) end
    if Sig(old) == Sig(text) then lastSave, lastCount = time(), members; return end
  end
  lastSave, lastCount = time(), members
  ns.db.upload = text
  ns.db.uploadSaved = time()
  ns.db.uploadError = nil
  ns.Log("upload", why .. ": saved website copy, " .. #text .. " bytes, " .. tostring(count) .. " members" .. (E.fits and E.fits.inIt < E.fits.of and (", sheets of " .. E.fits.inIt .. " of " .. E.fits.of .. ", " .. E.fits.waiting .. " new ones wait for the next") or ""))
end
local function Failed(err)
  ns.db.uploadError = tostring(err)
  if ns.LogError then ns.LogError("upload", err) end
end

-- 1.29.0: while you play, the copy is built a sliver at a time (about 1.5 thousandths of a second a frame, never in a
-- fight), so a big guild doesn't make the game stutter every five minutes.
local SLIVER = 1.5
local function Clock() return debugprofilestop and debugprofilestop() or 0 end
local function Background(why, members)
  if job then return end
  local mine = { co = coroutine.create(E.Build), why = why }
  job = mine
  local function Go()
    if job ~= mine then return end                      -- a full save happened meanwhile
    if InCombatLockdown and InCombatLockdown() then ns.After(1, Go); return end
    local till, n = Clock() + SLIVER, 0
    J.pause = function() n = n + 1; if n >= 40 or Clock() > till then coroutine.yield() end end
    local ok, text, count = coroutine.resume(mine.co)
    J.pause = nil
    if not ok then job = nil; Failed(text); return end
    if coroutine.status(mine.co) ~= "dead" then ns.After(0, Go); return end
    job = nil
    Keep(why, text, count, members)
  end
  Go()
end

local SOON = { ["roster changed"] = true, ["every 5 minutes"] = true, ["after login"] = true }
local function SaveUpload(why)
  if not IsInGuild() or (GetNumGuildMembers() or 0) == 0 then
    ns.Log("upload", why .. ": guild roster not readable, kept the copy from earlier")
    return false
  end
  local members = GetNumGuildMembers() or 0
  if why == "roster changed" and members == lastCount and time() - lastSave < 300 then return true end
  if why == "every 5 minutes" and time() - lastSave < 240 then return true end
  if SOON[why] then Background(why, members); return true end
  job = nil
  local ok, text, count = pcall(E.Build)
  if ok and text then
    Keep(why, text, count, members)
    return true
  end
  Failed(text)
  return false
end
E.SaveUpload = SaveUpload

ns.OnReady(function()
  ns.After(20, function() SaveUpload("after login") end)
  if C_Timer and C_Timer.NewTicker then C_Timer.NewTicker(300, ns.Guard("upload", function() SaveUpload("every 5 minutes") end)) end
end)
ns.On("GUILD_ROSTER_UPDATE", function() ns.Debounce("uploadCopy", 15, function() SaveUpload("roster changed") end) end)
ns.On("PLAYER_LOGOUT", function() if SaveUpload("logout") then ns.Safe("website copy", Written) end; ns.Safe("recipe book", ns.Sync.PackBook) end)
