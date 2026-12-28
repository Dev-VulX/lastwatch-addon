-- Last Watch: what did I miss? (1.30.0)
-- After logging in, everybody used to read out a list of every order, bank request and board entry they knew, to the whole guild. In a
-- big guild that's most of the talking there is. Now they say one short sum per pile. If it adds up, nobody says a word more than
-- "same here". If a pile doesn't, one person answers with just the names in that pile, and only what's different is sent.
--
--   s  { a = { store = "sums" } }                      after logging in, to the guild
--      { ok = who }                                    "same here", to the guild, so the rest don't all say it
--      { d = who, k = { "store:pile" } }               "I've got these", to the guild, so the rest don't
--      { l = { store = { id = revision } }, k = the piles }   what I have in them (whisper)
--
-- Versions before 1.30.0 don't know this. If nobody answers, the old list goes out after all.

local _, ns = ...
local IsInGuild = ns.InGuild              -- Last Watch only (Core.lua)
local K = {}
ns.CatchUp = K

local C, S = ns.Comm, ns.Serialize
local PILES = 16
local stores, order = {}, {}
K.stats = { asked = 0, same = 0, answered = 0, old = 0 }

-- spec: list() -> { id = revision }; want(ids, who) asks who for these; push(ids, who) sends ours; old() sends the old list.
function K.Register(name, spec) stores[name] = spec; order[#order + 1] = name; table.sort(order) end

local function Hash(s) return ns.Sync.Hash(s) end
local function Pile(id) return Hash(id) % PILES + 1 end
local function Sums(name)
  local out = {}
  for i = 1, PILES do out[i] = 0 end
  for id, rev in pairs(stores[name].list()) do local p = Pile(id); out[p] = (out[p] + Hash(id .. "=" .. rev)) % 1000003 end
  return table.concat(out, ",")
end
K._Sums = Sums

local answered                     -- somebody said something since we asked
local others = {}                  -- who asked -> { ok = true, [pile key] = true }: what others have already told them

local function Ask()
  if not IsInGuild() then return end
  answered = false
  local a = {}
  for _, name in ipairs(order) do a[name] = Sums(name) end
  K.stats.asked = K.stats.asked + 1
  C.Send("s", S.Encode({ a = a }), "GUILD")
  ns.After(60 + ns.OnlineCount() * 0.2, function()
    if answered or not IsInGuild() then return end
    K.stats.old = K.stats.old + 1
    ns.Log("catchup", "nobody with 1.30.0 answered, so the old lists go out")
    for _, name in ipairs(order) do stores[name].old() end
  end)
end
K.Ask = Ask

local function Heard(who) others[who] = others[who] or {}; return others[who] end

C.On("s", function(sender, payload, channel)
  if not ns.Sync.InGuild(sender) then return end
  local m = S.Decode(payload)
  if type(m) ~= "table" then return end
  if type(m.a) == "table" and channel == "GUILD" then
    if C.TooOften(sender, "s", 3, 300) then return end
    others[sender] = {}
    -- Everybody hears this, so each waits a moment of its own and only speaks if nobody has said it yet. Officers go first: they
    -- usually know the most.
    ns.After((ns.IsOfficer() and 1 or 6) + math.random() * math.min(40, 6 + ns.OnlineCount() * 0.2), function()
      local said, keys, list, n = Heard(sender), {}, {}, 0
      local differs = false
      for _, name in ipairs(order) do
        if type(m.a[name]) == "string" then
          local mine, i = {}, 0
          for x in Sums(name):gmatch("%d+") do mine[#mine + 1] = x end
          for x in m.a[name]:gmatch("%d+") do
            i = i + 1
            if i <= PILES and x ~= mine[i] then
              differs = true
              if not said[name .. ":" .. i] then keys[#keys + 1] = name .. ":" .. i end
            end
          end
        end
      end
      if not differs then
        if not said.ok then K.stats.same = K.stats.same + 1; C.Send("s", S.Encode({ ok = sender }), "GUILD") end
        return
      end
      if #keys == 0 then return end
      local open = {}
      for _, k in ipairs(keys) do open[k] = true end
      for _, name in ipairs(order) do
        for id, rev in pairs(stores[name].list()) do
          if open[name .. ":" .. Pile(id)] then list[name] = list[name] or {}; list[name][id] = rev; n = n + 1 end
        end
      end
      K.stats.answered = K.stats.answered + 1
      C.Send("s", S.Encode({ d = sender, k = keys }), "GUILD")
      C.Send("s", S.Encode({ l = list, k = keys }), "WHISPER", sender)
      ns.Log("catchup", "told " .. sender .. " what we have in " .. #keys .. " piles that differ (" .. n .. " things)")
    end)
  elseif type(m.ok) == "string" or type(m.d) == "string" then
    local who = m.ok or m.d
    if who == ns.Me() then answered = true end
    local said = Heard(who)
    if m.ok then said.ok = true end
    if type(m.k) == "table" then for i = 1, math.min(#m.k, 200) do said[tostring(m.k[i])] = true end end
  elseif type(m.l) == "table" and type(m.k) == "table" then
    answered = true
    local open = {}
    for i = 1, math.min(#m.k, 200) do open[tostring(m.k[i])] = true end
    local got, sent = 0, 0
    for _, name in ipairs(order) do
      local theirs, mine = type(m.l[name]) == "table" and m.l[name] or {}, stores[name].list()
      local want, push = {}, {}
      for id, rev in pairs(theirs) do
        if type(id) == "string" and #id <= 90 and type(rev) == "number" and (not mine[id] or mine[id] < rev) then want[#want + 1] = id end
      end
      for id, rev in pairs(mine) do
        if open[name .. ":" .. Pile(id)] and (type(theirs[id]) ~= "number" or theirs[id] < rev) then push[#push + 1] = id end
      end
      table.sort(want); table.sort(push)
      if #want > 0 then stores[name].want(want, sender); got = got + #want end
      if #push > 0 then stores[name].push(push, sender); sent = sent + #push end
    end
    ns.Log("catchup", sender .. " helped us catch up: " .. got .. " things to get, " .. sent .. " they were missing")
  end
end)

function K.Status()
  return "asked " .. K.stats.asked .. ", said same here " .. K.stats.same .. ", helped " .. K.stats.answered .. ", old way " .. K.stats.old
end

ns.OnReady(function()
  ns.After(35 + math.random() * 15, Ask)
  C_Timer.NewTicker(600, function() others = {} end)
end)
