-- Last Watch: trainer costs. (1.30.0)
-- Talk to your class trainer once and the add-on remembers what's still ahead: what you can learn at which level, and what it costs.
-- When you level up it says what's waiting and how much gold to bring. Your own characters only, nothing is shared.
local _, ns = ...
local GL = ns.GuildLife
local T = {}
ns.Trainer = T

local function DB() ns.db.trainer = ns.db.trainer or {}; local d = ns.db.trainer; d[ns.Me()] = d[ns.Me()] or {}; return d[ns.Me()] end
local function Hidden(v) return issecretvalue and issecretvalue(v) end
local function Read()
  if (IsTradeskillTrainer and IsTradeskillTrainer()) or not GetNumTrainerServices or not GetTrainerServiceInfo then return end
  local list = {}
  for i = 1, math.min(400, GetNumTrainerServices() or 0) do
    local name, a, b = GetTrainerServiceInfo(i)
    local kind = (a == "available" or a == "unavailable" or a == "used") and a or b      -- older games put the rank in between
    local rank = kind == b and type(a) == "string" and a ~= "" and a or nil
    if type(name) == "string" and not Hidden(name) and (kind == "available" or kind == "unavailable") then
      local cost = GetTrainerServiceCost and GetTrainerServiceCost(i)
      local lvl = GetTrainerServiceLevelReq and GetTrainerServiceLevelReq(i)
      if type(cost) == "number" and not Hidden(cost) then list[#list + 1] = { n = ns.Line(name) .. (rank and " (" .. ns.Line(rank) .. ")" or ""), c = cost, l = type(lvl) == "number" and not Hidden(lvl) and lvl or 0 } end
    end
  end
  if #list == 0 and next(DB()) then
    if (GetNumTrainerServices() or 0) == 0 then return end           -- the list hasn't arrived
  end
  local d = DB(); d.list, d.t = list, time()
  ns.Log("trainer", #list .. " things still to learn, remembered")
end
ns.On("TRAINER_SHOW", function() ns.After(0.7, function() ns.Safe("trainer", Read) end) end)
ns.On("TRAINER_UPDATE", function() ns.Debounce("trainer", 1, function() ns.Safe("trainer", Read) end) end)

-- What's ready at this level, and what it costs together.
function T.Ready(level)
  level = level or UnitLevel("player") or 1
  local out, sum = {}, 0
  for _, e in ipairs(DB().list or {}) do if e.l <= level then out[#out + 1] = e; sum = sum + e.c end end
  return out, sum
end
function T.Known() return DB().list ~= nil end
-- The next level with something new: level, list, cost.
function T.Next(level)
  level = level or UnitLevel("player") or 1
  local at
  for _, e in ipairs(DB().list or {}) do if e.l > level and (not at or e.l < at) then at = e.l end end
  if not at then return nil end
  local l, sum = {}, 0
  for _, e in ipairs(DB().list) do if e.l == at then l[#l + 1] = e; sum = sum + e.c end end
  return at, l, sum
end
ns.On("PLAYER_LEVEL_UP", function(level)
  if type(level) ~= "number" then return end
  ns.After(4, function()
    local l, sum = T.Ready(level)
    if #l == 0 then return end
    local names = {}
    for i = 1, math.min(4, #l) do names[i] = l[i].n end
    ns.Print("Your trainer has " .. #l .. (#l == 1 and " new thing" or " new things") .. " for you: " .. table.concat(names, ", ") .. (#l > 4 and " and more" or "") .. ". Bring " .. ns.Ledger.MoneyText(sum) .. ".")
  end)
end)
-- Lines for My character.
function T.Lines()
  if not T.Known() then return { "|cff9d9d9dTalk to your class trainer once, and this shows what's next and what it costs.|r" } end
  local o, l, sum = {}, T.Ready()
  if #l > 0 then o[#o + 1] = "Ready now: " .. #l .. ", " .. ns.Ledger.MoneyText(sum) .. " in all" end
  local at, nl, nsum = T.Next()
  if at then
    local names = {}
    for i = 1, math.min(5, #nl) do names[i] = nl[i].n end
    o[#o + 1] = "At level " .. at .. ": " .. table.concat(names, ", ") .. (#nl > 5 and " and " .. (#nl - 5) .. " more" or "") .. " (" .. ns.Ledger.MoneyText(nsum) .. ")"
  end
  if #o == 0 then o[1] = "You've learned everything your trainer had." end
  return o
end
function T.Status() local l, s = T.Ready(); return T.Known() and (#(DB().list) .. " still to learn, " .. #l .. " ready now for " .. s .. " copper") or "no trainer visited yet" end
