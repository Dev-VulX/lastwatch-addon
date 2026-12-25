-- Last Watch: the bounty board (1.16.0).
-- Officers post jobs for the guild ("20 Thick Hides for the bank", "help Andi through Deadmines").
-- Members click I'll do it. When it's done, an officer marks who did it: they get a thank-you in guild
-- chat and, if the bounty has loot points, the points go on their raid standing.
local _, ns = ...
local GL, Bd = ns.GuildLife, ns.Board
local GOLD, GREY, GREEN, RED = GL.GOLD, GL.GREY, GL.GREEN, GL.RED
local B = {}
ns.Bounty = B

Bd.Define("bounty", {
  fields = { title = { "s", 80 }, details = { "s", 200 }, reward = { "s", 80 }, points = { "n", 0, 500 },
             state = { "s", 10 }, claims = { "map", 40, 10 } },
  -- Officers post and run bounties; members can only add or drop their own claim.
  may = function(new, old, who)
    if not new.gone and not new.title then return false end
    if Bd.IsOfficerName(who) then return Bd.OwnId(new) or old ~= nil end
    return old ~= nil and old.state == "open" and Bd.SameExcept(new, old, "claims", who)
      and (new.claims[who] == nil or new.claims[who] == "on")
  end,
  finished = function(o) return o.state == "done" or o.state == "closed" end,
  keepDays = 7,
  onChange = function(o, old, fromWire)
    if fromWire and not old and o.state == "open" then
      ns.Print(GOLD .. "New bounty:|r " .. o.title .. (o.reward and (" · reward: " .. o.reward) or "") .. ". Guild life > Bounties.")
    end
    if fromWire and old and o.claims then
      for name, v in pairs(o.claims) do
        if v == "done" and old.claims and old.claims[name] ~= "done" and name == ns.Me() then
          ns.Print(GREEN .. "Bounty done:|r " .. o.title .. ". Thanks!" .. ((o.points or 0) > 0 and (" +" .. o.points .. " loot points.") or ""))
        end
      end
    end
  end,
})

function B.List()
  local l = Bd.List("bounty")
  table.sort(l, function(a, b)
    if (a.state == "open") ~= (b.state == "open") then return a.state == "open" end
    return a.made > b.made
  end)
  return l
end

function B.Post(title, reward, points, details)
  if not ns.IsOfficer() then return ns.Print("Only officers post bounties.") end
  title = title and title:gsub("^%s+", ""):gsub("%s+$", "")
  if not title or title == "" then return ns.Print("Give the bounty a title first.") end
  if (points or 0) > 0 and not ns.MayRun() then points = 0; ns.Print("Posted without loot points. " .. ns.Trust.WHO) end
  local o = Bd.Write("bounty", Bd.NewId(), { title = title, reward = (reward ~= "" and reward) or nil, points = points or 0,
    details = (details ~= "" and details) or nil, state = "open", claims = {} })
  if o then ns.Print("Bounty posted: " .. o.title) end
  return o
end

function B.Claim(o, on)
  local claims = {}
  for k, v in pairs(o.claims or {}) do claims[k] = v end
  claims[ns.Me()] = on and "on" or nil
  Bd.Write("bounty", o.id, { claims = claims })
end

function B.MarkDone(o, name)
  local claims = {}
  for k, v in pairs(o.claims or {}) do claims[k] = v end
  if claims[name] == "done" then return end
  if (o.points or 0) > 0 then
    local no = ns.Raid.CantAdjust(name, o.points, 0)
    if no then return ns.Print("This one has loot points on it. " .. no) end
  end
  claims[name] = "done"
  if not Bd.Write("bounty", o.id, { claims = claims }) then return end
  ns.Chat(("[Last Watch] Thanks %s for the bounty: %s!%s"):format(name, o.title, (o.reward and (" Reward: " .. o.reward .. ".")) or ""), "GUILD")
  if (o.points or 0) > 0 and ns.Raid and ns.Raid.Adjust then ns.Raid.Adjust(name, o.points, 0, "Bounty: " .. o.title) end
  ns.Log("bounty", name .. " did " .. o.title)
end

function B.Close(o) Bd.Write("bounty", o.id, { state = "closed" }) end

---------------------------------------------------------------------------
-- Section
---------------------------------------------------------------------------
local ui = {}
local POINTS = { 0, 10, 25, 50, 100 }

GL.Add("bounty", "Bounties", "Interface\\Icons\\INV_Misc_Note_02", function(p)
  local h = GL.Text(p, "GameFontNormalLarge"); h:SetPoint("TOPLEFT", 4, -4); h:SetText("Bounty board")
  ui.sub = GL.Text(p, "GameFontHighlightSmall", 0.85, 0.85, 0.85); ui.sub:SetPoint("TOPLEFT", h, "BOTTOMLEFT", 0, -6); ui.sub:SetPoint("RIGHT", -6, 0)
  -- officers: post one
  local form = CreateFrame("Frame", nil, p)
  form:SetPoint("TOPLEFT", ui.sub, "BOTTOMLEFT", 0, -8); form:SetPoint("RIGHT", -4, 0); form:SetHeight(66)
  ui.form = form
  ui.title = ns.UI.SearchBox(form, 330, "What needs doing?", function() end); ui.title:SetPoint("TOPLEFT", 0, 0)
  ui.reward = ns.UI.SearchBox(form, 200, "Reward (optional)", function() end); ui.reward:SetPoint("LEFT", ui.title, "RIGHT", 8, 0)
  ui.details = ns.UI.SearchBox(form, 330, "Details (optional)", function() end); ui.details:SetPoint("TOPLEFT", ui.title, "BOTTOMLEFT", 0, -6)
  ui.points = 0
  ui.pts = ns.UI.Dropdown(form, 120, function()
    local o = {}
    for _, n in ipairs(POINTS) do o[#o + 1] = { label = n == 0 and "No points" or (n .. " loot points"), value = n, current = ui.points == n } end
    return o
  end, function(v) ui.points = v; ui.pts.label:SetText(v == 0 and "No points" or (v .. " loot points")) end)
  ui.pts:SetPoint("LEFT", ui.details, "RIGHT", 8, 0)
  ui.pts.label:SetText("No points")
  local post = ns.UI.Button(form, "Post it", 74, function()
    if B.Post(ui.title:GetText(), ui.reward:GetText(), ui.points, ui.details:GetText()) then
      ui.title:SetText(""); ui.reward:SetText(""); ui.details:SetText("")
      ui.title.Hint(); ui.reward.Hint(); ui.details.Hint()
    end
  end)
  post:SetPoint("LEFT", ui.pts, "RIGHT", 8, 0)
  ui.list = GL.List(p, 58, function(r)
    r.title = GL.Text(r, "GameFontNormal"); r.title:SetPoint("TOPLEFT", 6, -5); r.title:SetPoint("RIGHT", -200, 0); r.title:SetWordWrap(false)
    r.det = GL.Text(r, "GameFontHighlightSmall"); r.det:SetPoint("TOPLEFT", r.title, "BOTTOMLEFT", 0, -3); r.det:SetPoint("RIGHT", -200, 0); r.det:SetWordWrap(false)
    r.who = GL.Text(r, "GameFontHighlightSmall"); r.who:SetPoint("TOPLEFT", r.det, "BOTTOMLEFT", 0, -3); r.who:SetPoint("RIGHT", -200, 0); r.who:SetWordWrap(false)
    r.claim = ns.UI.Button(r, "I'll do it", 90, function() B.Claim(r.item, not (r.item.claims and r.item.claims[ns.Me()])) end)
    r.claim:SetHeight(22); r.claim:SetPoint("TOPRIGHT", -6, -6)
    r.done = ns.UI.Dropdown(r, 110, function()
      local o = {}
      for name, v in pairs(r.item.claims or {}) do if v ~= "done" then o[#o + 1] = { label = name, value = name } end end
      table.sort(o, function(a, b) return a.label < b.label end)
      if #o == 0 then o[1] = { label = "Nobody's on it yet", value = false } end
      return o
    end, function(v) if v then B.MarkDone(r.item, v) end end)
    r.done:SetPoint("TOPRIGHT", r.claim, "BOTTOMRIGHT", 0, -4)
    r.done.label:SetText("Mark done...")
    r.close = ns.UI.Button(r, "Close", 60, function() B.Close(r.item) end)
    r.close:SetHeight(22); r.close:SetPoint("RIGHT", r.claim, "LEFT", -4, 0)
    r.close.tip = "Takes the bounty off the board."
  end, function(r, o)
    local open = o.state == "open"
    r.title:SetText((open and "" or GREY) .. o.title .. "|r" .. (o.reward and ("  " .. GOLD .. o.reward .. "|r") or "") ..
      ((o.points or 0) > 0 and ("  " .. GREEN .. "+" .. o.points .. " pts|r") or "") .. (open and "" or (GREY .. "  (closed)|r")))
    r.det:SetText(GREY .. (o.details or "") .. (o.details and " · " or "") .. "posted by " .. o.by .. " " .. GL.Ago(o.made) .. "|r")
    local on, done = {}, {}
    for name, v in pairs(o.claims or {}) do if v == "done" then done[#done + 1] = name else on[#on + 1] = name end end
    table.sort(on); table.sort(done)
    r.who:SetText((#on > 0 and ("On it: " .. table.concat(on, ", ")) or GREY .. "Nobody on it yet|r") ..
      (#done > 0 and ("   " .. GREEN .. "Done: " .. table.concat(done, ", ") .. "|r") or ""))
    local mine = o.claims and o.claims[ns.Me()]
    r.claim:SetShown(open and mine ~= "done")
    r.claim.label:SetText(mine and "Drop it" or "I'll do it")
    local off = ns.IsOfficer()
    r.done:SetShown(off and open); r.done.label:SetText("Mark done...")
    r.close:SetShown(off and open)
  end)
  ui.list.panel:SetPoint("TOPLEFT", form, "BOTTOMLEFT", 0, -6)
  ui.list.panel:SetPoint("BOTTOMRIGHT", 0, 0)
end, function()
  local off = ns.IsOfficer()
  ui.form:SetShown(off)
  ui.list.panel:ClearAllPoints()
  if off then ui.list.panel:SetPoint("TOPLEFT", ui.form, "BOTTOMLEFT", 0, -6) else ui.list.panel:SetPoint("TOPLEFT", ui.sub, "BOTTOMLEFT", 0, -8) end
  ui.list.panel:SetPoint("BOTTOMRIGHT", 0, 0)
  ui.sub:SetText(off and "Post a job for the guild. Members click I'll do it; when it's done, pick who did it for a thank-you in guild chat and any loot points."
    or "Jobs the officers need doing. Click I'll do it to take one; an officer marks it done and thanks you in guild chat.")
  ui.list:SetData(B.List(), "No bounties right now.")
end, 60)
