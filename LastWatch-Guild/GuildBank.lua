-- Last Watch: the guild bank page on lastwatch.gg.
-- The guild bank has no tab for items yet, so one character looks after the guild's items.
-- The guild's gold is in the real guild bank (MoneyLog.lua), so this character's own gold isn't counted.
-- Stashwise already keeps track of every character's bags, bank and mail;
-- Last Watch asks it what the guild bank character holds and adds that to the
-- officers' website export, so it goes up with the roster and everything else.

local _, ns = ...
local GB = {}
ns.GuildBank = GB

-- Stashwise's read-only door, if Stashwise is installed and new enough.
function GB.API()
  local api = rawget(_G, "StashwiseAPI")
  if type(api) == "table" and (api.VERSION or 0) >= 1 then return api end
end

-- One line for the window: who the bank is and how fresh it is.
function GB.Status()
  local api = GB.API()
  if not api then return nil, "Stashwise isn't installed or is too old. The guild bank page needs Stashwise 0.4 or newer." end
  local ok, b = pcall(api.GuildBank)
  if not ok then ns.LogError("gbank", b); return nil, "Stashwise couldn't read the guild bank (see Debug)." end
  if not b then return nil, "No guild bank character picked yet. Pick one below." end
  return b
end

local function Date(t) return t and date("!%Y-%m-%dT%H:%M:%SZ", t) or nil end

local function Info(id)
  local fn = (C_Item and C_Item.GetItemInfo) or GetItemInfo
  if not fn then return end
  local ok, name, _, quality, ilvl, minLevel, itemType, subType = pcall(fn, id)
  if ok and name then return name, quality, ilvl, minLevel, itemType, subType end
  if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, id) end
end

-- The guild bank, ready for the website export (or nil).
function GB.Export()
  local b = GB.Status()
  if not b then return nil end
  local J = ns.Json
  local items, missing = J.Array(), 0
  for _, e in ipairs(b.items or {}) do
    local name, q, ilvl, minLevel, itemType, subType = Info(e.id)
    if not name then missing = missing + 1 end
    items[#items + 1] = { id = e.id, name = ns.Clean(name or e.name), n = e.n, bags = e.bags, bank = e.bank, mail = e.mail,
                          quality = q, ilvl = ilvl, req = (minLevel and minLevel > 1) and minLevel or nil,
                          type = itemType and ns.Clean(itemType) or nil, sub = subType and ns.Clean(subType) or nil }
  end
  -- Only log it when something changed (the website copy is rebuilt often).
  local line = "export: " .. tostring(b.name) .. ", " .. #items .. " kinds of items" ..
    (missing > 0 and (", " .. missing .. " item details still loading") or "")
  if line ~= GB.lastLine then GB.lastLine = line; ns.Log("gbank", line) end
  local ledger = J.Array()
  if ns.Ledger then
    for _, e in ipairs(ns.Ledger.Recent(300)) do
      local its = J.Array()
      for _, it in ipairs(e.items or {}) do its[#its + 1] = { id = it.id, n = it.n, name = it.name } end
      ledger[#ledger + 1] = { id = e.id, date = Date(e.t), kind = e.kind, via = e.via, who = e.who, by = e.by, items = its, money = e.money or 0, note = e.note }
    end
  end
  return { name = ns.Clean(b.name), class = b.class, level = b.level, items = items, ledger = ledger,
           bagsRead = Date(b.bagsRead), bankRead = Date(b.bankRead), mailRead = Date(b.mailRead), seen = Date(b.seen) }
end

-- Picking the bank from Last Watch's own window (it's the same setting as in Stashwise).
function GB.Choices()
  local api = GB.API()
  if not api or not api.Characters then return {} end
  local ok, list = pcall(api.Characters)
  return ok and list or {}
end

function GB.Pick(key)
  local api = GB.API()
  if not api or not api.SetGuildBank then return end
  local ok, done = pcall(api.SetGuildBank, key)
  ns.Log("gbank", (ok and done) and ("picked " .. tostring(key or "none")) or ("couldn't pick " .. tostring(key)))
end

-- True when you're logged in on the guild bank character itself.
function GB.IsHere()
  local api = GB.API()
  if not (api and api.IsGuildBankHere) then return false end
  local ok, here = pcall(api.IsGuildBankHere)
  return ok and here and true or false
end

-- 1.13.2: the bank character may fill in the guild bank (website copy and shelves), not just officers.
function GB.MayShare()
  return ns.IsOfficer() or GB.IsHere()
end

function GB.PickedKey()
  local api = GB.API()
  return api and api.GuildBankKey and api.GuildBankKey()
end

ns.OnReady(function()
  local api = GB.API()
  if not api then ns.Log("gbank", "Stashwise not found; guild bank page off"); return end
  ns.Log("gbank", "Stashwise found (API " .. tostring(api.VERSION) .. ")")
  if api.OnGuildBankChanged then
    api.OnGuildBankChanged(function(what)
      ns.Log("gbank", "guild bank changed (" .. tostring(what) .. ")")
      if ns.Export and ns.Export.SaveUpload then ns.Debounce("gbankUpload", 10, function() ns.Export.SaveUpload("guild bank changed") end) end
      if ns.RefreshWindow then ns.RefreshWindow() end
    end)
  end
end)
