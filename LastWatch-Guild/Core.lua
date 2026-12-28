-- Last Watch: core. Saved data, events, timers, slash commands and small helpers.

local ADDON, ns = ...
_G.LastWatch = ns

local function Meta(field)
  if C_AddOns and C_AddOns.GetAddOnMetadata then return C_AddOns.GetAddOnMetadata(ADDON, field) end
  if GetAddOnMetadata then return GetAddOnMetadata(ADDON, field) end
end
ns.VERSION = Meta("Version") or "?"

-- 1.23.1: the guild's own emblem (Media folder) instead of one of the game's stock shields.
-- New picture files only load after the game restarts, so until then the old shield stands in.
local MEDIA = "Interface\\AddOns\\" .. ADDON .. "\\Media\\"
function ns.SetCrest(tex, round)
  local ok, loaded = pcall(tex.SetTexture, tex, MEDIA .. (round and "CrestRound.tga" or "Crest.tga"))
  if not ok or loaded == false then
    tex:SetTexture("Interface\\Icons\\INV_Shield_06")
    if ns.Log then ns.Log("emblem", "guild emblem not loaded yet, restart the game to see it") end
    return false
  end
  return true
end

---------------------------------------------------------------------------
-- Printing
---------------------------------------------------------------------------
local TAG = "|cffd4af37Last Watch Guild:|r "
function ns.Print(...)
  local parts = {}
  for i = 1, select("#", ...) do parts[#parts + 1] = tostring((select(i, ...))) end
  DEFAULT_CHAT_FRAME:AddMessage(TAG .. table.concat(parts, " "))
end

function ns.Debug(...)
  if ns.Log then ns.Log("note", ...) end
end

---------------------------------------------------------------------------
-- Names
---------------------------------------------------------------------------
-- "Terren-RealmName" -> "Terren". Everyone in Last Watch is on one realm.
function ns.Short(name)
  if not name then return nil end
  return (name:match("^([^%-]+)")) or name
end

-- Anyone's first and last name. (1.29.0) In WoW Forever the second thing UnitName gives is the last name, not the realm.
-- nil when the game is hiding the name from add-ons.
function ns.UnitFull(unit)
  local first, last = UnitName(unit)
  local function Seen(v) return type(v) == "string" and not (issecretvalue and issecretvalue(v)) and v ~= "" and v or nil end
  first = Seen(first)
  if not first then return nil end
  first, last = ns.Short(first), Seen(last)
  local realm = GetNormalizedRealmName and GetNormalizedRealmName()
  if last and last ~= realm and not first:find(" ") then return first .. " " .. last end
  return first
end

-- 1.30.0: which guildie is this? By their ID, so a stranger who shares a first name is never taken for one of ours.
-- Without an ID (the game is hiding it) only the whole name will do. nil when it isn't a guildie.
function ns.Guildie(unit)
  local guid = UnitGUID and UnitGUID(unit)
  if type(guid) ~= "string" or (issecretvalue and issecretvalue(guid)) then guid = nil end
  local full, ids = ns.UnitFull(unit), false
  for i = 1, ns.GuildCount() do
    local info = { GetGuildRosterInfo(i) }
    local name, id = ns.Short(info[1]), info[17]
    if type(id) == "string" and not (issecretvalue and issecretvalue(id)) and id ~= "" then
      ids = true
      if guid and id == guid then return name end
    elseif full and name == full then return name end
  end
  if guid and ids then return nil end
  for i = 1, ns.GuildCount() do local name = ns.Short((GetGuildRosterInfo(i))); if full and name == full then return name end end
end

-- WoW Forever characters can have a surname ("Pip Longname"). The game's UnitName gives
-- only the first part, but the guild roster and add-on messages use the full name, so we learn
-- ours from the roster and use that everywhere.
local fullName
function ns.Me()
  return fullName or ns.Short(UnitName("player"))
end

local renameHooks = {}
function ns.OnRename(fn) table.insert(renameHooks, fn) end

function ns.LearnFullName()
  if fullName or not IsInGuild() then return end
  local first = ns.Short(UnitName("player"))
  local guid = UnitGUID and UnitGUID("player")
  local level, classFile = UnitLevel("player"), select(2, UnitClass("player"))
  local found, matches = nil, 0
  local n = GetNumGuildMembers() or 0
  -- First try the character's unique ID, if the roster gives one.
  if guid then
    for i = 1, n do
      local info = { GetGuildRosterInfo(i) }
      if info[17] == guid and info[1] then found, matches = ns.Short(info[1]), 1; break end
    end
  end
  -- Otherwise match the first name, class and level.
  if not found then
    for i = 1, n do
      local name, _, _, rLevel, _, _, _, _, _, _, rClass = GetGuildRosterInfo(i)
      name = ns.Short(name)
      if name and (name == first or name:sub(1, #first + 1) == first .. " ") and rClass == classFile and rLevel == level then
        found, matches = name, matches + 1
      end
    end
  end
  if not found or matches ~= 1 then if ns.Log then ns.Log("name", "couldn't match " .. tostring(first) .. " on the roster (" .. matches .. " matches)") end return end
  fullName = found
  if ns.Log then ns.Log("name", "full name is " .. found) end
  if found ~= first then
    for i = 1, #renameHooks do pcall(renameHooks[i], first, found) end
  end
end

-- Send a chat line. WoW Forever only has C_ChatInfo.SendChatMessage (the old global is gone),
-- so every chat line goes through here. Returns ok, error.
function ns.Chat(text, chatType, target)
  local f = (C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
  if not f then return false, "no chat function" end
  return pcall(f, text, chatType, nil, target)
end

-- Look at chat lines before they show. WoW Forever keeps this in ChatFrameUtil; older games have the plain function.
function ns.ChatFilter(event, fn)
  if ChatFrameUtil and ChatFrameUtil.AddMessageEventFilter then return pcall(ChatFrameUtil.AddMessageEventFilter, event, fn) end
  if ChatFrame_AddMessageEventFilter then return pcall(ChatFrame_AddMessageEventFilter, event, fn) end
  return false
end

-- Strings we store or send never contain "|" (the chat escape character).
function ns.Clean(s)
  if type(s) ~= "string" then return s end
  return (s:gsub("|", ""))
end

-- The same, on one line: a line break in something sent could be used to fake a second line of chat.
function ns.Line(s) return type(s) == "string" and (ns.Clean(s):gsub("%c", " ")) or s end

-- Whose alt this is. Everyone's own add-on says whose alt they are, so the main's add-on has to say the same before it's
-- believed. sure: only when both do. Otherwise also when the main's add-on is too old to say.
function ns.ClaimedMain(name, sure)
  local r = ns.db.members[name]
  local main = r and r.main
  if not main or main == name then return nil end
  if ns.Profile and ns.Profile.IsMine and ns.Profile.IsMine(name) then return main end
  local m = ns.db.members[main]
  if not m or not m.alts then return not sure and main or nil end
  for _, n in ipairs(m.alts) do if n == name then return main end end
  return nil
end

-- The same player on two characters? Only when the main's add-on and the alt's add-on both say so.
function ns.SamePlayer(a, b)
  if not a or not b then return false end
  return a == b or (ns.ClaimedMain(a, true) or a) == (ns.ClaimedMain(b, true) or b)
end

---------------------------------------------------------------------------
-- 1.30.0: who's whose alt, from the guild's notes (officer notes and guild notes). The website reads them the same way.
--   A name by itself ("Pip Longname"), "Pip's alt", "Alt of Pip", "Main: Pip", or "Alts: Pip, Pop" on the main.
--   Officer notes come first. Only people whose rank can read officer notes get anything from those.
--   Used for showing and counting people. Loot points and orders still go by ClaimedMain.
---------------------------------------------------------------------------
local noteAlts, noteWhy, noteStale, noteAt = {}, {}, true, 0

local function OneOff(a, b)                       -- the same, or one letter changed, missing or extra
  if a == b then return true end
  local la, lb = #a, #b
  if la > lb then a, b, la, lb = b, a, lb, la end
  if lb - la > 1 then return false end
  local i = 1
  while i <= la and a:byte(i) == b:byte(i) do i = i + 1 end
  return a:sub(la == lb and i + 1 or i) == b:sub(i + 1)
end

-- list: { { name, level, index = rank index, alt = has the Alt rank, on = officer note, pn = guild note } }. Returns alt -> main, alt -> why.
function ns.ReadNoteAlts(list)
  local by, sure, maybe, why = {}, {}, {}, {}
  for _, m in ipairs(list) do
    by[m.name] = m
    m.low = m.name:lower(); m.first = m.low:match("^(%S+)")
  end
  local function Better(a, b)                     -- which is more likely the main
    if (a.alt and 1 or 0) ~= (b.alt and 1 or 0) then return not a.alt end
    if (a.level or 0) ~= (b.level or 0) then return (a.level or 0) > (b.level or 0) end
    return a.name < b.name
  end
  local function Who(words, me)
    local w = words:gsub("^%s+", ""):gsub("%s+$", "")
    if w == "" then return nil end
    local near, nears, best = nil, 0, nil
    for _, m in ipairs(list) do
      if m.name ~= me then
        if m.low == w then return m.name end
        if m.first == w and (not best or Better(m, best)) then best = m end
        if w:find(" ", 1, true) and OneOff(m.low, w) then near, nears = m.name, nears + 1 end
      end
    end
    if best then return best.name end
    return nears == 1 and near or nil
  end
  local function Set(to, alt, main, note)
    if not main or main == alt or not by[alt] or not by[main] or to[alt] or by[alt].index == 0 then return end
    to[alt] = main; why[alt] = why[alt] or note
  end
  for _, m in ipairs(list) do
    local n, bare = m.name, m.alt
    for _, note in ipairs({ m.on or "", m.pn or "" }) do
      local t = note:gsub("\226\128[\152\153]", "'"):gsub("`", "'"):lower():gsub("%s+", " "):gsub("^ ", ""):gsub(" $", "")
      if t ~= "" then
        if t == "alt" then bare = true end
        local mine = t:match("%f[%a]alts ?[:=%-] ?(.+)$") or t:match("%f[%a]alts are (.+)$")
        if mine then
          for a in mine:gsub(" and ", ","):gmatch("[^,/;&+]+") do Set(sure, Who(a, n) or "", n, note) end
        else
          local w = {}
          for x in t:gmatch("[%a\128-\255']+") do w[#w + 1] = x end
          for i = 1, #w do
            if w[i] == "alt" then
              if w[i - 1] then
                local x = w[i - 1]:gsub("'s$", ""):gsub("'$", "")
                Set(sure, n, w[i - 2] and Who(w[i - 2] .. " " .. x, n) or Who(x, n), note)
              end
              if (w[i + 1] == "of" or w[i + 1] == "to" or w[i + 1] == "for") and w[i + 2] then
                Set(sure, n, w[i + 3] and Who(w[i + 2] .. " " .. w[i + 3], n) or Who(w[i + 2], n), note)
              end
            end
          end
          local after = t:match("%f[%a]main ?[:=%-] ?(.+)$") or t:match("%f[%a]main is (.+)$")
          if after then
            local a, b = after:match("^([%a\128-\255']+) ?([%a\128-\255']*)")
            if a then Set(sure, n, b ~= "" and Who(a .. " " .. b, n) or Who(a, n), note) end
          end
          -- Just another character's name. The Alt rank says which one is the alt; otherwise the higher level is the main.
          for p in t:gmatch("[^,/|;()%-:]+") do
            p = p:gsub("^ ", ""):gsub(" $", "")
            local o = (p:find(" ", 1, true) or (m.alt and p == t)) and Who(p, n)
            if o then
              if Better(by[o], m) then Set(maybe, n, o, note) else Set(maybe, o, n, note) end
            end
          end
        end
      end
    end
    if bare then                                  -- only "Alt": the one other person with that first name
      local same, count = nil, 0
      for _, x in ipairs(list) do if x.name ~= n and x.first == m.first and not x.alt then same, count = x.name, count + 1 end end
      if count == 1 then Set(maybe, n, same, "same first name") end
    end
  end
  local all, out = {}, {}
  for a, x in pairs(maybe) do all[a] = x end
  for a, x in pairs(sure) do all[a] = x end
  for alt in pairs(all) do                        -- an alt of an alt belongs to the main at the end of the line
    local seen, ring, t, loop = { [alt] = true }, { by[alt] }, all[alt], false
    while true do
      if seen[t] then loop = true; break end
      seen[t] = true; ring[#ring + 1] = by[t]
      if not all[t] then break end
      t = all[t]
    end
    if loop then table.sort(ring, Better); t = ring[1].name end
    if t ~= alt then out[alt] = t end
  end
  return out, why
end

local function NoteText(v) return type(v) == "string" and not (issecretvalue and issecretvalue(v)) and v or "" end
function ns.NoteAlts()
  if noteStale and IsInGuild() and GetTime() - noteAt > 5 then
    local list = {}
    for i = 1, GetNumGuildMembers() or 0 do
      local name, rank, index, level, _, _, pn, on = GetGuildRosterInfo(i)
      name = ns.Short(name)
      if name then
        rank = type(rank) == "string" and rank:lower() or ""
        list[#list + 1] = { name = name, level = level, index = index, alt = rank == "alt" or rank == "reserve", on = NoteText(on), pn = NoteText(pn) }
      end
    end
    if #list > 0 then
      noteStale, noteAt = false, GetTime()
      local had, n = 0, 0
      for _ in pairs(noteAlts) do had = had + 1 end
      noteAlts, noteWhy = ns.ReadNoteAlts(list)
      for _ in pairs(noteAlts) do n = n + 1 end
      if n ~= had and ns.Log then ns.Log("alts", n .. " alts known from the guild's notes") end
    end
  end
  return noteAlts, noteWhy
end

-- Whose alt this is, for showing and counting: their add-on's word first, then the guild's notes.
function ns.MainOf(name, sure)
  local main = ns.ClaimedMain(name, sure)
  if main or not name then return main end
  if ns.Profile and ns.Profile.IsMine and ns.Profile.IsMine(name) then return nil end
  return ns.NoteAlts()[name]
end

-- Everybody listed as this character's alts, from both places, sorted.
function ns.AltsOf(main)
  local out, seen = {}, {}
  local function Look(n)
    if not seen[n] and n ~= main and ns.Sync.InGuild(n) and ns.MainOf(n) == main then seen[n] = true; out[#out + 1] = n end
  end
  for n in pairs(ns.db.members) do Look(n) end
  for n in pairs(ns.NoteAlts()) do Look(n) end
  table.sort(out)
  return out
end

-- 1.30.0: raid night goes by Eastern time wherever you are. { h, m, day = "2026-12-25", tuesday = the day of the last Tuesday }
-- US daylight time runs from the second Sunday in March to the first Sunday in November, 2 AM.
local function Sunday(day1, nth) return (7 - day1) % 7 + 1 + (nth - 1) * 7 end
function ns.Eastern(at)
  at = at or (GetServerTime and GetServerTime()) or time()
  local std = at - 5 * 3600
  local mo, d, h, w = date("!%m %d %H %w", std):match("(%d+) (%d+) (%d+) (%d+)")
  mo, d, h, w = tonumber(mo), tonumber(d), tonumber(h), tonumber(w)
  local day1 = (w - (d - 1)) % 7                                            -- which weekday the 1st was
  local summer = mo > 3 and mo < 11
  if mo == 3 then local s = Sunday(day1, 2); summer = d > s or (d == s and h >= 2)
  elseif mo == 11 then local s = Sunday(day1, 1); summer = d < s or (d == s and h < 1) end
  local t = at - (summer and 4 or 5) * 3600
  local back = (tonumber(date("!%w", t)) - 2) % 7
  return { h = tonumber(date("!%H", t)), m = tonumber(date("!%M", t)), day = date("!%Y-%m-%d", t), tuesday = date("!%Y-%m-%d", t - back * 86400) }
end

-- Item name, quality and level. WoW Forever has C_Item.GetItemInfo; older games have GetItemInfo.
function ns.ItemInfo(item)
  local fn = (C_Item and C_Item.GetItemInfo) or GetItemInfo
  if not fn or not item then return nil end
  local ok, name, _, quality, ilvl = pcall(fn, item)
  if ok then return name, quality, ilvl end
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------
local frame = CreateFrame("Frame")
local handlers = {}
ns.frame = frame

function ns.On(event, fn)
  if not handlers[event] then
    handlers[event] = {}
    local ok = pcall(frame.RegisterEvent, frame, event)
    if not ok then ns.Debug("event not available:", event) end
  end
  table.insert(handlers[event], fn)
end
ns.On("GUILD_ROSTER_UPDATE", function() noteStale = true end)

-- The message of the day, as the game last sent it, or nil if it hasn't yet. Never ask the game for it: the game blocks
-- add-ons that do ("blocked GetGuildRosterMOTD()"), but it sends the text by itself at login and whenever it changes.
ns.On("GUILD_MOTD", function(text)
  if type(text) ~= "string" or (issecretvalue and issecretvalue(text)) then return end
  ns.motd = text
end)

frame:SetScript("OnEvent", function(_, event, ...)
  local list = handlers[event]
  if not list then return end
  for i = 1, #list do
    local ok, err = pcall(list[i], ...)
    if not ok and ns.LogError then ns.LogError(event, err) end
  end
end)

---------------------------------------------------------------------------
-- Timers
---------------------------------------------------------------------------
-- Timers run safely: an error is recorded by the debugger instead of being lost.
local function Guard(where, fn) return function(...) if ns.Safe then return ns.Safe(where, fn, ...) end return fn(...) end end
ns.Guard = Guard
function ns.After(seconds, fn) C_Timer.After(seconds, Guard("timer", fn)) end

-- Run fn once, `delay` seconds after the last call for this key.
local pending = {}
function ns.Debounce(key, delay, fn)
  if pending[key] then pending[key]:Cancel() end
  pending[key] = C_Timer.NewTimer(delay, Guard(key, function() pending[key] = nil; fn() end))
end

---------------------------------------------------------------------------
-- Saved data
---------------------------------------------------------------------------
local DEFAULTS = {
  members = {},   -- everything we know about guild members' characters, by name
  settings = { debug = false },
  windowPos = nil,
}

local function Fill(t, d)
  for k, v in pairs(d) do
    if t[k] == nil then
      if type(v) == "table" then t[k] = {}; Fill(t[k], v) else t[k] = v end
    elseif type(v) == "table" and type(t[k]) == "table" then
      Fill(t[k], v)
    end
  end
end

local readyList = {}
function ns.OnReady(fn) table.insert(readyList, fn) end

-- 1.13.0: the add-on's folder is now LastWatch-Guild and its data LastWatchGuildDB, so another
-- add-on that happens to be called "Last Watch" can never overwrite ours. Since 1.22.0 it's called Last Watch Guild.
-- The old data (LastWatchDB) is brought over once, if it's ours, and then dropped.
local function OldDataIsOurs(t)
  return type(t) == "table" and type(t.members) == "table" and type(t.settings) == "table"
end

ns.On("ADDON_LOADED", function(name)
  if name ~= ADDON then return end
  local empty = type(LastWatchGuildDB) ~= "table" or next(LastWatchGuildDB) == nil
  if empty and OldDataIsOurs(LastWatchDB) then
    LastWatchGuildDB = LastWatchDB
    ns.movedOldData = true
  elseif empty then
    ns.freshStart = true
  end
  if OldDataIsOurs(LastWatchDB) then LastWatchDB = nil end  -- ours, already moved: stop saving a second copy
  LastWatchGuildDB = LastWatchGuildDB or {}
  Fill(LastWatchGuildDB, DEFAULTS)
  ns.db = LastWatchGuildDB
end)

-- After the move to the LastWatch-Guild folder: turn off an old copy left in AddOns\LastWatch,
-- and tell anyone starting fresh how to bring their old file over. Only ever touches OUR old copy
-- (checked by its Author and Notes), never someone else's add-on that's also called Last Watch.
local function OldCopyLoaded()
  local loaded = (C_AddOns and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded
  local meta = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
  if not loaded or not meta then return false end
  local okL, isLoaded = pcall(loaded, "LastWatch")
  if not okL or not isLoaded then return false end
  local okA, author = pcall(meta, "LastWatch", "Author")
  local okN, notes = pcall(meta, "LastWatch", "Notes")
  return okA and author == "Last Watch" and okN and type(notes) == "string" and notes:find("Last Watch guild add%-on") ~= nil
end

StaticPopupDialogs["LASTWATCH_OLD_COPY"] = {
  text = "|cffd4af37Last Watch|r has moved to a new folder, |cffffffffAddOns\\LastWatch-Guild|r, so no other add-on can ever overwrite it.\n\nThe old copy in |cffffffffAddOns\\LastWatch|r is still running. Your data has already been moved over.\n\nTurn the old copy off now?",
  button1 = "Turn it off and reload",
  button2 = "Not now",
  OnAccept = function()
    local off = (C_AddOns and C_AddOns.DisableAddOn) or DisableAddOn
    if off then pcall(off, "LastWatch") end
    ReloadUI()
  end,
  timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
}

StaticPopupDialogs["LASTWATCH_FRESH_START"] = {
  text = "|cffd4af37Last Watch|r now lives in the |cffffffffAddOns\\LastWatch-Guild|r folder.\n\nIf you used Last Watch before and your settings are gone, you can bring them back:\n\n1. Close WoW.\n2. Open |cffffffffWTF\\Account\\<your account>\\SavedVariables|r.\n3. Rename |cffffffffLastWatch.lua|r to |cffffffffLastWatch-Guild.lua|r.\n\nNew to Last Watch? Nothing to do.",
  button1 = "Got it",
  timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
}

ns.OnReady(function()
  if ns.movedOldData and ns.Log then ns.Log("startup", "moved the old Last Watch data (LastWatchDB) into LastWatchGuildDB") end
  if OldCopyLoaded() then
    if ns.Log then ns.Log("startup", "old copy in AddOns\\LastWatch is loaded; asking to turn it off") end
    StaticPopup_Show("LASTWATCH_OLD_COPY")
  elseif ns.freshStart and not ns.db.freshNoticeShown then
    ns.db.freshNoticeShown = true
    StaticPopup_Show("LASTWATCH_FRESH_START")
  end
end)

ns.On("PLAYER_LOGIN", function()
  for i = 1, #readyList do
    local ok, err = pcall(readyList[i])
    if not ok then if ns.LogError then ns.LogError("startup", err) end ns.Print("|cffff5555error while starting:|r", err, "(see Debug in the Last Watch window)") end
  end
end)

---------------------------------------------------------------------------
-- Guild helpers
---------------------------------------------------------------------------
-- 1.22.0: anyone can download this add-on, so everything that touches a guild (sharing, recruiting ads,
-- the message of the day, raid points, the website copy) only works on characters in Last Watch itself.
-- In any other guild it stays quiet: it sends nothing, listens to nothing and saves nothing for the website.
ns.GUILD = "Last Watch"
local lastGuild          -- the game can drop the guild's name for a moment (at logout, for one)
function ns.InGuild()
  if not IsInGuild() then lastGuild = nil; return false end
  local g = GetGuildInfo("player")
  if type(g) == "string" and g ~= "" then lastGuild = g end
  return lastGuild == ns.GUILD
end
-- True only when we know for sure this character is in some other guild.
function ns.InOtherGuild() return not ns.InGuild() and IsInGuild() and lastGuild ~= nil end
-- How many are on the Last Watch roster. 0 anywhere else, so another guild's roster is never read.
function ns.GuildCount() return ns.InGuild() and (GetNumGuildMembers() or 0) or 0 end

ns.OnReady(function()
  ns.After(20, function()
    if ns.InOtherGuild() then
      if ns.Log then ns.Log("startup", "in another guild: guild features are off") end
      if not ns.db.otherGuildTold then
        ns.db.otherGuildTold = true
        ns.Print("this is the guild add-on for <Last Watch> (lastwatch.gg). Your character is in another guild, so its guild features are off here.")
      end
    end
  end)
end)

function ns.GuildName()
  local g = GetGuildInfo("player")
  return g
end

function ns.RequestRoster()
  if C_GuildInfo and C_GuildInfo.GuildRoster then C_GuildInfo.GuildRoster()
  elseif GuildRoster then GuildRoster() end
end

-- Who counts as an officer: Guild Leader, Captain, Sergeant and Corporal. One rule for everything, by guild
-- rank alone, so your own add-on and everyone else's always agree. (It used to be "can read officer notes" for
-- yourself but the top two ranks for others, so what a Sergeant did in the Officers tab stayed on their computer.)
-- Officer notes, join dates and donation amounts still go to Captains and up only (Officer.lua).
local OFFICER_RANKS = { ["guild leader"] = true, ["watch commander"] = true, captain = true, sergeant = true, corporal = true }
function ns.IsOfficerRank(rankName, rankIndex)
  if type(rankIndex) == "number" and rankIndex <= 1 then return true end
  return type(rankName) == "string" and OFFICER_RANKS[rankName:lower()] == true
end
function ns.IsOfficer()
  if not ns.InGuild() then return false end
  local _, rankName, rankIndex = GetGuildInfo("player")
  return ns.IsOfficerRank(rankName, rankIndex)
end
-- 1.30.0: the roster by name, read once each time the game says it changed. Looking someone up used to walk the whole
-- roster for every message that came in, which a guild of a thousand would feel.
local rosterMap, rosterCount, rosterOnline, rosterStale, rosterAt = {}, -1, 0, true, 0
ns.On("GUILD_ROSTER_UPDATE", function() rosterStale = true end)
function ns.RosterMap()
  local n = ns.GuildCount()
  if n == rosterCount and not rosterStale and GetTime() - rosterAt < 60 then return rosterMap, rosterOnline end
  local map, online = {}, 0
  for i = 1, n do
    local name, rankName, rankIndex, _, _, _, _, _, on = GetGuildRosterInfo(i)
    name = ns.Short(name)
    if name then
      map[name] = { rank = rankName, rankIndex = rankIndex, online = on and true or false }
      if on then online = online + 1 end
    end
  end
  rosterMap, rosterCount, rosterOnline, rosterStale, rosterAt = map, n, online, false, GetTime()
  return map, online
end
-- How many guildies are on right now. The busier the guild, the slower everybody's add-on talks (Sync.lua, CatchUp.lua).
function ns.OnlineCount() local _, on = ns.RosterMap(); return on end

-- The same rule for anyone else, from the guild roster.
function ns.IsOfficerName(name)
  if not name then return false end
  if name == ns.Me() then return ns.IsOfficer() end
  local r = ns.RosterMap()[name]
  return r ~= nil and ns.IsOfficerRank(r.rank, r.rankIndex)
end

-- Officers can export from any of their characters, alts included.
-- The add-on remembers which of your characters are officers.
function ns.CanExport()
  ns.db.account = ns.db.account or { chars = {} }
  local acct = ns.db.account
  acct.officers = acct.officers or {}
  local me = ns.Me()
  if ns.IsOfficer() then acct.officers[me] = true; return true end
  acct.officers[me] = nil
  if not ns.InGuild() then return false end
  for name in pairs(acct.officers) do
    if acct.chars and acct.chars[name] then return true end
  end
  return false
end

---------------------------------------------------------------------------
-- Slash commands
---------------------------------------------------------------------------
local commands, helpLines = {}, {}
function ns.Command(word, help, fn)
  commands[word] = fn
  if help then table.insert(helpLines, "/lw " .. word .. " - " .. help) end
end

local function Help()
  ns.Print("version " .. ns.VERSION)
  DEFAULT_CHAT_FRAME:AddMessage("  /lw - open the Last Watch window")
  for i = 1, #helpLines do DEFAULT_CHAT_FRAME:AddMessage("  " .. helpLines[i]) end
end

ns.Command("help", nil, Help)
ns.Command("version", "which version you have", function() ns.Print("version " .. ns.VERSION) end)
ns.Command("debug", "switch debug messages on or off", function()
  ns.db.settings.debug = not ns.db.settings.debug
  ns.Print("debug messages " .. (ns.db.settings.debug and "on" or "off"))
end)

SLASH_LASTWATCH1 = "/lw"
SLASH_LASTWATCH2 = "/lastwatch"
SlashCmdList.LASTWATCH = function(msg)
  msg = (msg or ""):gsub("^%s+", ""):gsub("%s+$", "")
  local word, rest = msg:match("^(%S+)%s*(.*)$")
  word = word and word:lower()
  if not word then
    if ns.ToggleWindow then ns.ToggleWindow() else Help() end
    return
  end
  local fn = commands[word]
  if fn then ns.Safe("command " .. word, fn, rest) else Help() end
end
