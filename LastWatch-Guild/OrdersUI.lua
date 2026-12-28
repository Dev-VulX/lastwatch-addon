-- Last Watch: the crafting order windows.
--   * The order form: opens when you click something on Find a crafter. Shows what it takes
--     (and how much you have), who can make it, and lets you place the order with buttons.
--   * The Orders tab: orders you can make, orders you placed, or everything in the guild,
--     each with the buttons that fit (Take it, Made it, Mail it, Got it, Cancel, Whisper).

local _, ns = ...
local IsInGuild = ns.InGuild              -- Last Watch only (Core.lua)
local GetNumGuildMembers = ns.GuildCount   -- Last Watch only (Core.lua)
local OU = {}
ns.OrdersUI = OU

local GOLD, GREY, GREEN, RED = "|cffd4af37", "|cff9d9d9d", "|cff40ff40", "|cffff6060"

local function U() return ns.UI end
local function O() return ns.Orders end

local function Panel(parent)
  local p = CreateFrame("Frame", nil, parent, U().BT)
  U().Skin(p, U().PANEL, U().GOLDC, 12)
  return p
end

local function Label(parent, text, font)
  local fs = parent:CreateFontString(nil, "OVERLAY", font or "GameFontNormal")
  fs:SetText(text or "")
  fs:SetJustifyH("LEFT")
  return fs
end

local function Box(parent, width, numeric)
  local box = CreateFrame("EditBox", nil, parent, U().BT)
  box:SetSize(width, 26)
  U().Skin(box, { 0, 0, 0, 0.6 }, U().GOLDC, 12)
  box:SetFontObject(ChatFontNormal)
  box:SetTextInsets(8, 8, 0, 0)
  box:SetAutoFocus(false)
  if numeric then box:SetNumeric(true) end
  box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
  box:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
  return box
end

-- 1.29.0: tips under a gold. "0.10" is a tenth of a gold (10 silver); "10s", "1g 50s" and "25c" work too.
-- Returns copper, or nil when it can't be read.
function OU.ReadTip(text)
  local t = (text or ""):lower():gsub("%s+", ""):gsub("gold", "g"):gsub("silver", "s"):gsub("copper", "c")
  if t == "" then return 0 end
  t = t:gsub(",(%d%d%d)$", "%1"):gsub(",", ".")
  local n = t:match("^(%d*%.?%d*)$")
  if n then n = tonumber(n); return n and math.floor(n * 10000 + 0.5) end
  local total, worth, rest = 0, { g = 10000, s = 100, c = 1 }, t
  while rest ~= "" do
    local num, unit, more = rest:match("^(%d*%.?%d*)([gsc])(.*)$")
    num = tonumber(num)
    if not num then return nil end
    total, rest = total + num * worth[unit], more
  end
  return math.floor(total + 0.5)
end

-- The tip box, with what it comes to written next to it as you type.
local function TipBox(f, y, hint)
  local label = Label(f, "Tip (gold)")
  label:SetPoint("TOPLEFT", 22, y - 6)
  f.tip = Box(f, 80)
  f.tip:SetPoint("TOPLEFT", 150, y)
  f.tip:SetMaxLetters(12)
  local says = Label(f, hint, "GameFontDisableSmall")
  says:SetPoint("LEFT", f.tip, "RIGHT", 10, 0)
  f.tip.says = says
  f.tip:SetScript("OnTextChanged", function(self)
    local copper = OU.ReadTip(self:GetText())
    if not copper then says:SetText(RED .. "try 0.10, or 10s|r")
    elseif copper > O().MAX_TIP then says:SetText(RED .. "10,000 gold at most|r")
    elseif copper > 0 then says:SetText(GOLD .. "that's " .. O().Money(copper) .. "|r")
    else says:SetText(hint) end
  end)
end

-- Copper for the order, or nil and why not.
local function TipFrom(f)
  local copper = OU.ReadTip(f.tip:GetText())
  if not copper then return nil, "The tip didn't make sense. Type gold like 0.10 or 2, or silver like 10s." end
  if copper > O().MAX_TIP then return nil, "10,000 gold is the most you can tip." end
  return copper
end

local function ItemColor(itemId)
  local _, quality = ns.ItemInfo(itemId)
  local c = ITEM_QUALITY_COLORS and quality and ITEM_QUALITY_COLORS[quality]
  return c and c.hex or GOLD
end

local function Icon(itemId)
  local fn = (C_Item and C_Item.GetItemIconByID) or GetItemIcon
  local ok, tex = pcall(function() return fn and itemId and fn(itemId) end)
  return (ok and tex) or "Interface\\Icons\\INV_Misc_QuestionMark"
end

local function OnlineSet()
  local set = {}
  if not IsInGuild() then return set end
  for i = 1, (GetNumGuildMembers() or 0) do
    local n, _, _, _, _, _, _, _, online = GetGuildRosterInfo(i)
    if n and online then set[ns.Short(n)] = true end
  end
  return set
end

---------------------------------------------------------------------------
-- The order form
---------------------------------------------------------------------------
local form
local spec = {}   -- what's being ordered: recipe, prof, qty, to, mats

local function MakeForm()
  local f = CreateFrame("Frame", "LastWatchOrderForm", UIParent, U().BT)
  f:SetSize(460, 560)
  f:SetPoint("CENTER", 40, 0)
  f:SetFrameStrata("DIALOG")
  f:SetToplevel(true)
  U().Skin(f, U().NAVY, U().GOLDC, 16)
  f:SetMovable(true); f:EnableMouse(true); f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", f.StartMoving); f:SetScript("OnDragStop", f.StopMovingOrSizing)
  f:SetClampedToScreen(true)
  tinsert(UISpecialFrames, "LastWatchOrderForm")
  local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
  close:SetPoint("TOPRIGHT", -6, -6)

  -- The item, with its tooltip on hover
  local iconBtn = CreateFrame("Button", nil, f)
  iconBtn:SetSize(40, 40); iconBtn:SetPoint("TOPLEFT", 20, -18)
  f.icon = iconBtn:CreateTexture(nil, "ARTWORK"); f.icon:SetAllPoints()
  iconBtn:SetScript("OnEnter", function(self)
    if not spec.item then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetHyperlink("item:" .. spec.item); GameTooltip:Show()
  end)
  iconBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
  f.title = Label(f, "", "GameFontNormalLarge")
  f.title:SetPoint("TOPLEFT", iconBtn, "TOPRIGHT", 12, -2); f.title:SetPoint("RIGHT", -36, 0)
  f.sub = Label(f, "", "GameFontDisableSmall")
  f.sub:SetPoint("TOPLEFT", f.title, "BOTTOMLEFT", 0, -4)
  U().Divider(f, -70)

  -- How many
  local qtyLabel = Label(f, "How many")
  qtyLabel:SetPoint("TOPLEFT", 22, -86)
  local minus = U().Button(f, "-", 26, function() spec.qty = math.max(1, (spec.qty or 1) - 1); OU.FillForm() end)
  minus:SetPoint("TOPLEFT", 150, -80)
  f.qty = Label(f, "1", "GameFontHighlightLarge")
  f.qty:SetPoint("LEFT", minus, "RIGHT", 10, 0); f.qty:SetWidth(30); f.qty:SetJustifyH("CENTER")
  local plus = U().Button(f, "+", 26, function() spec.qty = math.min(O().MAX_QTY, (spec.qty or 1) + 1); OU.FillForm() end)
  plus:SetPoint("LEFT", f.qty, "RIGHT", 10, 0)

  -- Who makes it
  local whoLabel = Label(f, "Who makes it")
  whoLabel:SetPoint("TOPLEFT", 22, -122)
  f.who = U().Dropdown(f, 270, function()
    local opts = { { label = "Anyone who can make it", value = false, current = not spec.to } }
    local online = OnlineSet()
    for _, c in ipairs(O().CraftersFor(spec.recipe, spec.prof)) do
      if not O().IsMe(c.name) then
        opts[#opts + 1] = { label = (online[c.name] and "|cff40ff40•|r " or "|cff555555•|r ") .. c.name ..
          (c.skill and (GREY .. " (" .. c.skill .. ")|r") or ""), value = c.name, current = spec.to == c.name }
      end
    end
    return opts
  end, function(v) spec.to = v or nil; OU.FillForm() end)
  f.who:SetPoint("TOPLEFT", 150, -116)
  f.who.tip = "Anyone: every crafter who knows it sees the order and the first one to click Take it makes it. Or pick one person. Green dot = online now."

  -- Materials
  local matsLabel = Label(f, "Materials")
  matsLabel:SetPoint("TOPLEFT", 22, -158)
  f.matsDrop = U().Dropdown(f, 270, function()
    return {
      { label = "I'll send the materials", value = "me", current = spec.mats ~= "crafter" },
      { label = "Crafter uses their own", value = "crafter", current = spec.mats == "crafter" },
    }
  end, function(v) spec.mats = v; OU.FillForm() end)
  f.matsDrop:SetPoint("TOPLEFT", 150, -152)
  f.matsDrop.tip = "If the crafter uses their own materials, it's polite to tip enough to cover them."

  -- What it takes
  local needPanel = Panel(f)
  needPanel:SetPoint("TOPLEFT", 18, -190); needPanel:SetPoint("TOPRIGHT", -18, -190); needPanel:SetHeight(170)
  f.needHead = Label(needPanel, "", "GameFontNormal")
  f.needHead:SetPoint("TOPLEFT", 12, -10)
  f.needRows = {}
  for i = 1, 8 do
    local r = CreateFrame("Button", nil, needPanel)
    r:SetSize(396, 16); r:SetPoint("TOPLEFT", 12, -30 - (i - 1) * 16)
    r.text = Label(r, "", "GameFontHighlightSmall"); r.text:SetPoint("LEFT"); r.text:SetWidth(300)
    r.count = Label(r, "", "GameFontHighlightSmall"); r.count:SetPoint("RIGHT"); r.count:SetJustifyH("RIGHT")
    r:SetScript("OnEnter", function(self)
      if not self.item then return end
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetHyperlink("item:" .. self.item); GameTooltip:Show()
    end)
    r:SetScript("OnLeave", function() GameTooltip:Hide() end)
    f.needRows[i] = r
  end
  f.needNote = Label(needPanel, "", "GameFontDisableSmall")
  f.needNote:SetPoint("BOTTOMLEFT", 12, 10); f.needNote:SetPoint("RIGHT", -12, 0)

  -- Tip and note
  TipBox(f, -374, "optional, paid when you get it")
  local noteLabel = Label(f, "Note")
  noteLabel:SetPoint("TOPLEFT", 22, -416)
  f.note = Box(f, 270, false)
  f.note:SetPoint("TOPLEFT", 150, -410)
  f.note:SetMaxLetters(100)

  f.err = Label(f, "", "GameFontNormalSmall")
  f.err:SetPoint("TOPLEFT", 22, -452); f.err:SetPoint("RIGHT", -22, 0)
  f.err:SetTextColor(1, 0.4, 0.4)

  local place = U().Button(f, "Place order", 160, function() OU.PlaceFromForm() end)
  place:SetPoint("BOTTOMLEFT", 18, 18)
  place.tip = "Sends the order to everyone in Last Watch with the add-on. You'll get a message when someone takes it and when it's made."
  local cancel = U().Button(f, "Never mind", 120, function() f:Hide() end)
  cancel:SetPoint("BOTTOMRIGHT", -18, 18)
  f.place = place
  return f
end

function OU.FillForm()
  if not form then return end
  local f = form
  spec.item = spec.item or O().ItemFor(spec.recipe, spec.prof)
  f.icon:SetTexture(Icon(spec.item))
  f.title:SetText((spec.item and ItemColor(spec.item) or GOLD) .. spec.recipe .. "|r")
  local crafters = O().CraftersFor(spec.recipe, spec.prof)
  local others = 0
  for _, c in ipairs(crafters) do if not O().IsMe(c.name) then others = others + 1 end end
  f.sub:SetText(spec.prof .. "  ·  " .. others .. (others == 1 and " guildie can make this" or " guildies can make this"))
  f.qty:SetText(spec.qty or 1)
  f.who.label:SetText(spec.to or "Anyone who can make it")
  f.matsDrop.label:SetText(spec.mats == "crafter" and "Crafter uses their own" or "I'll send the materials")

  local needs, crafts = O().Needs(spec.recipe, spec.prof, spec.qty or 1)
  for _, r in ipairs(f.needRows) do r:Hide() end
  if not needs then
    f.needHead:SetText("What it takes")
    f.needNote:SetText("The materials aren't known yet. They show up once a crafter who knows it opens their profession window with the add-on.")
  else
    f.needHead:SetText("What it takes for " .. (spec.qty or 1) .. GREY .. ((crafts ~= (spec.qty or 1)) and ("  (" .. crafts .. " crafts)") or "") .. "|r")
    local short = 0
    for i, x in ipairs(needs) do
      local r = f.needRows[i]
      if not r then break end
      r.item = x.id
      r.text:SetText((x.id and ItemColor(x.id) or "|cffffffff") .. x.nm .. "|r")
      local enough = x.have >= x.need
      if not enough then short = short + 1 end
      r.count:SetText((enough and GREEN or RED) .. "you have " .. x.have .. "|r  /  " .. x.need)
      r:Show()
    end
    if spec.mats == "crafter" then
      f.needNote:SetText("The crafter will use their own. Counts are your bags and bank, for reference.")
    elseif short == 0 then
      f.needNote:SetText(GREEN .. "You have everything (bags and bank).|r Mail or trade it to the crafter once they take it.")
    else
      f.needNote:SetText("You're short on " .. short .. (short == 1 and " material" or " materials") .. " (red). Gather them before you send, or let the crafter use their own.")
    end
  end
  if others == 0 then
    f.place:Disable(); f.place:SetAlpha(0.4)
    f.err:SetText("Only you know this one. Nobody else in the guild can make it yet.")
  else
    f.place:Enable(); f.place:SetAlpha(1)
    f.err:SetText("")
  end
end

-- Open the order form for a recipe. prof: the profession it's from.
function OU.OpenForm(recipe, prof, to)
  form = form or MakeForm()
  spec = { recipe = recipe, prof = prof, qty = 1, to = to, mats = "me" }
  form.tip:SetText(""); form.note:SetText("")
  OU.FillForm()
  form:Show()
  ns.Log("orders", "opened order window for " .. recipe)
end

function OU.PlaceFromForm()
  local tip, why = TipFrom(form)
  if not tip then form.err:SetText(why); return end
  local o, err = O().Place({
    recipe = spec.recipe, prof = spec.prof, qty = spec.qty, to = spec.to, mats = spec.mats,
    tip = tip, note = form.note:GetText(),
  })
  if not o then form.err:SetText(err or "Couldn't place the order."); return end
  form:Hide()
  ns.Print("order placed: " .. O().ItemLabel(o) .. (o.to and (" for " .. o.to) or " for anyone who can make it") ..
    ". You'll get a message when someone takes it.")
  if ns.UI.ShowTab then ns.UI.ShowTab(6) end
end

---------------------------------------------------------------------------
-- Requests: "what do you need?" in your own words
---------------------------------------------------------------------------
local reqForm
local req = {}
local view   -- the Orders tab's current list: "make", "mine", "all"

local function ProfList()
  local names = {}
  for name in pairs(ns.Profile.PROFESSIONS) do names[#names + 1] = name end
  table.sort(names)
  return names
end

local function MakeRequestForm()
  local f = CreateFrame("Frame", "LastWatchRequestForm", UIParent, U().BT)
  f:SetSize(460, 330)
  f:SetPoint("CENTER", 40, 40)
  f:SetFrameStrata("DIALOG")
  f:SetToplevel(true)
  U().Skin(f, U().NAVY, U().GOLDC, 16)
  f:SetMovable(true); f:EnableMouse(true); f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", f.StartMoving); f:SetScript("OnDragStop", f.StopMovingOrSizing)
  f:SetClampedToScreen(true)
  tinsert(UISpecialFrames, "LastWatchRequestForm")
  local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
  close:SetPoint("TOPRIGHT", -6, -6)
  local title = Label(f, "Post a request", "GameFontNormalLarge")
  title:SetPoint("TOPLEFT", 22, -20)
  local sub = Label(f, "Say what you need. Crafters who might make it see it and offer.", "GameFontDisableSmall")
  sub:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -6)
  U().Divider(f, -60)

  local wantLabel = Label(f, "What do you need?")
  wantLabel:SetPoint("TOPLEFT", 22, -76)
  f.want = Box(f, 416, false)
  f.want:SetPoint("TOPLEFT", 20, -96)
  f.want:SetMaxLetters(120)
  local example = Label(f, "Like: \"pre-raid chest for our new rogue\" or \"fire resistance gear for Molten Core\"", "GameFontDisableSmall")
  example:SetPoint("TOPLEFT", f.want, "BOTTOMLEFT", 2, -4)

  local profLabel = Label(f, "Profession")
  profLabel:SetPoint("TOPLEFT", 22, -150)
  f.prof = U().Dropdown(f, 250, function()
    local opts = { { label = "Not sure / any crafter", value = false, current = not req.prof } }
    for _, name in ipairs(ProfList()) do opts[#opts + 1] = { label = name, value = name, current = req.prof == name } end
    return opts
  end, function(v) req.prof = v or nil; f.prof.label:SetText(req.prof or "Not sure / any crafter") end)
  f.prof:SetPoint("TOPLEFT", 150, -144)
  f.prof.tip = "Pick one and only crafters with it are told. Not sure: everyone with a profession sees it."

  local matsLabel = Label(f, "Materials")
  matsLabel:SetPoint("TOPLEFT", 22, -186)
  f.mats = U().Dropdown(f, 250, function()
    return {
      { label = "I'll send the materials", value = "me", current = req.mats ~= "crafter" },
      { label = "Crafter uses their own", value = "crafter", current = req.mats == "crafter" },
    }
  end, function(v) req.mats = v; f.mats.label:SetText(v == "crafter" and "Crafter uses their own" or "I'll send the materials") end)
  f.mats:SetPoint("TOPLEFT", 150, -180)

  TipBox(f, -216, "optional")

  f.err = Label(f, "", "GameFontNormalSmall")
  f.err:SetPoint("TOPLEFT", 22, -256); f.err:SetPoint("RIGHT", -22, 0)
  f.err:SetTextColor(1, 0.4, 0.4)

  local post = U().Button(f, "Post request", 160, function() OU.PostRequest() end)
  post:SetPoint("BOTTOMLEFT", 18, 18)
  post.tip = "Sends it to everyone in Last Watch with the add-on. You'll get a message when a crafter offers."
  local cancel = U().Button(f, "Never mind", 120, function() f:Hide() end)
  cancel:SetPoint("BOTTOMRIGHT", -18, 18)
  f.want:SetScript("OnEnterPressed", function(self) self:ClearFocus(); OU.PostRequest() end)
  return f
end

function OU.OpenRequest()
  reqForm = reqForm or MakeRequestForm()
  req = { mats = "me" }
  reqForm.want:SetText(""); reqForm.tip:SetText(""); reqForm.err:SetText("")
  reqForm.prof.label:SetText("Not sure / any crafter")
  reqForm.mats.label:SetText("I'll send the materials")
  reqForm:Show()
  reqForm.want:SetFocus()
  ns.Log("orders", "opened request window")
end

function OU.PostRequest()
  local tip, why = TipFrom(reqForm)
  if not tip then reqForm.err:SetText(why); return end
  local o, err = O().Request({
    want = reqForm.want:GetText(), prof = req.prof, mats = req.mats,
    tip = tip,
  })
  if not o then reqForm.err:SetText(err or "Couldn't post it."); return end
  reqForm:Hide()
  ns.Print("request posted: " .. O().ItemLabel(o) .. ". You'll get a message when a crafter offers.")
  view = "mine"
  if ns.UI.ShowTab then ns.UI.ShowTab(6) end
  OU.Refresh()
end

-- "I can make it": pick which of your recipes answers the request.
local picker
local function MakePicker()
  local f = CreateFrame("Frame", "LastWatchOfferPicker", UIParent, U().BT)
  f:SetSize(420, 420)
  f:SetPoint("CENTER", 60, 0)
  f:SetFrameStrata("DIALOG")
  f:SetToplevel(true)
  U().Skin(f, U().NAVY, U().GOLDC, 16)
  f:SetMovable(true); f:EnableMouse(true); f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", f.StartMoving); f:SetScript("OnDragStop", f.StopMovingOrSizing)
  f:SetClampedToScreen(true)
  tinsert(UISpecialFrames, "LastWatchOfferPicker")
  local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
  close:SetPoint("TOPRIGHT", -6, -6)
  f.title = Label(f, "Which one will you make?", "GameFontNormalLarge")
  f.title:SetPoint("TOPLEFT", 20, -18)
  f.want = Label(f, "", "GameFontHighlightSmall")
  f.want:SetPoint("TOPLEFT", f.title, "BOTTOMLEFT", 0, -6); f.want:SetPoint("RIGHT", -36, 0)
  f.search = Box(f, 380, false)
  f.search:SetPoint("TOPLEFT", 20, -66)
  f.search:SetScript("OnTextChanged", function() OU.FillPicker() end)
  f.hint = Label(f.search, "Search your recipes...", "GameFontDisableSmall")
  f.hint:SetPoint("LEFT", 10, 0)
  local panel = Panel(f)
  panel:SetPoint("TOPLEFT", 18, -100); panel:SetPoint("BOTTOMRIGHT", -18, 56)
  local scroll = CreateFrame("ScrollFrame", nil, panel, "UIPanelScrollFrameTemplate")
  scroll:SetPoint("TOPLEFT", 6, -6); scroll:SetPoint("BOTTOMRIGHT", -26, 6)
  f.holder = CreateFrame("Frame", nil, scroll)
  f.holder:SetSize(340, 100)
  scroll:SetScrollChild(f.holder)
  f.rows = {}
  local other = U().Button(f, "Something else / I'll sort it out", 250, function()
    if f.order then O().Offer(f.order, nil) end
    f:Hide()
  end)
  other:SetPoint("BOTTOMLEFT", 18, 18)
  other.tip = "Offer without picking a recipe, like gathering it or making something you'll talk over in a whisper."
  return f
end

function OU.FillPicker()
  local f = picker
  if not f or not f.order then return end
  local text = (f.search:GetText() or ""):lower()
  f.hint:SetShown(text == "")
  local list = {}
  for _, x in ipairs(O().MyRecipes(f.order.prof)) do
    if text == "" or x.recipe:lower():find(text, 1, true) then list[#list + 1] = x end
  end
  for i, x in ipairs(list) do
    local r = f.rows[i]
    if not r then
      r = CreateFrame("Button", nil, f.holder)
      r:SetSize(340, 20)
      r.text = Label(r, "", "GameFontHighlight"); r.text:SetPoint("LEFT", 4, 0); r.text:SetWidth(240)
      if r.text.SetWordWrap then r.text:SetWordWrap(false) end
      r.prof = Label(r, "", "GameFontDisableSmall"); r.prof:SetPoint("RIGHT", -4, 0); r.prof:SetJustifyH("RIGHT")
      local hl = r:CreateTexture(nil, "HIGHLIGHT"); hl:SetAllPoints(); hl:SetColorTexture(1, 0.82, 0, 0.12)
      r:SetScript("OnClick", function(self)
        if f.order and self.pick then O().Offer(f.order, self.pick) end
        f:Hide()
      end)
      r:SetScript("OnEnter", function(self)
        if not (self.pick and self.pick.item) then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetHyperlink("item:" .. self.pick.item); GameTooltip:Show()
      end)
      r:SetScript("OnLeave", function() GameTooltip:Hide() end)
      f.rows[i] = r
    end
    r.pick = x
    r:ClearAllPoints(); r:SetPoint("TOPLEFT", 0, -(i - 1) * 20)
    r.text:SetText((x.item and ItemColor(x.item) or GOLD) .. x.recipe .. "|r")
    r.prof:SetText(x.prof .. (O().IsMe(x.maker) and x.maker ~= ns.Me() and ("  " .. x.maker) or ""))
    r:Show()
  end
  for i = #list + 1, #f.rows do f.rows[i]:Hide() end
  f.holder:SetHeight(math.max(100, #list * 20))
end

function OU.OpenPicker(o)
  picker = picker or MakePicker()
  picker.order = o
  picker.want:SetText(o.by .. " is looking for: " .. GOLD .. "\"" .. (o.want or "") .. "\"|r")
  picker.search:SetText("")
  OU.FillPicker()
  picker:Show()
  ns.Log("orders", "opened the recipe picker for request " .. o.id)
end

---------------------------------------------------------------------------
-- The Orders tab
---------------------------------------------------------------------------
local page
local VIEWS = {
  { value = "make", label = "Orders I can make" },
  { value = "mine", label = "My orders" },
  { value = "all", label = "Everything in the guild" },
}

local function ViewLabel(v) for _, x in ipairs(VIEWS) do if x.value == v then return x.label end end end

local STATE_TEXT = {
  open = "Open", taken = "Being made", made = "Made, on its way", done = "Done",
  cancelled = "Cancelled", expired = "Ran out of time",
}

function OU.BuildPage(p)
  page = p
  p.viewDrop = U().Dropdown(p, 220, function()
    local opts = {}
    for _, x in ipairs(VIEWS) do opts[#opts + 1] = { label = x.label, value = x.value, current = view == x.value } end
    return opts
  end, function(v) view = v; OU.Refresh() end)
  p.viewDrop:SetPoint("TOPLEFT", 20, -6)
  local new = U().Main(U().Button(p, "New order", 110, function() ns.UI.NewOrder() end))
  new:SetPoint("LEFT", p.viewDrop, "RIGHT", 10, 0)
  new.tip = "Know what you want? Pick it from everything the guild can make."
  local ask = U().Button(p, "Post a request", 130, function() OU.OpenRequest() end)
  ask:SetPoint("LEFT", new, "RIGHT", 6, 0)
  ask.tip = "Not sure what to order? Say what you need in your own words, like \"pre-raid chest for our new rogue\", and crafters offer."
  local clear = U().Button(p, "Clear finished", 130, function() O().ClearFinished() end)
  clear:SetPoint("TOPRIGHT", -20, -6)
  clear.tip = "Takes your done, cancelled and ran-out orders off your list now. They go away by themselves after a week."
  local panel = Panel(p)
  panel:SetPoint("TOPLEFT", 18, -44); panel:SetPoint("BOTTOMRIGHT", -18, 6)
  local scroll = CreateFrame("ScrollFrame", nil, panel, "UIPanelScrollFrameTemplate")
  scroll:SetPoint("TOPLEFT", 8, -8); scroll:SetPoint("BOTTOMRIGHT", -28, 8)
  local holder = CreateFrame("Frame", nil, scroll)
  holder:SetSize(888, 100)
  scroll:SetScrollChild(holder)
  p.holder, p.rows = holder, {}
  p.empty = Label(holder, "", "GameFontHighlight")
  p.empty:SetPoint("TOPLEFT", 6, -6); p.empty:SetWidth(860); p.empty:SetSpacing(3)
end

local ROW_H = 64

local function MakeRow(i)
  local holder = page.holder
  local r = CreateFrame("Frame", nil, holder, U().BT)
  r:SetSize(884, ROW_H - 4)
  U().Skin(r, { 0.04, 0.06, 0.16, 0.9 }, { 0.5, 0.42, 0.15 }, 10)
  r:EnableMouse(true)
  r.icon = r:CreateTexture(nil, "ARTWORK")
  r.icon:SetSize(32, 32); r.icon:SetPoint("TOPLEFT", 8, -8)
  r.title = Label(r, "", "GameFontNormal"); r.title:SetPoint("TOPLEFT", 48, -7); r.title:SetWidth(640)
  if r.title.SetWordWrap then r.title:SetWordWrap(false) end
  r.line2 = Label(r, "", "GameFontHighlightSmall"); r.line2:SetPoint("TOPLEFT", 48, -24); r.line2:SetWidth(640)
  r.line3 = Label(r, "", "GameFontDisableSmall"); r.line3:SetPoint("TOPLEFT", 48, -40); r.line3:SetWidth(640)
  if r.line2.SetWordWrap then r.line2:SetWordWrap(false); r.line3:SetWordWrap(false) end
  r.buttons = {}
  for b = 1, 3 do
    local btn = U().Button(r, "", 84, function(self) if self.fn then self.fn() end end)
    btn:SetHeight(22)
    btn:SetPoint("TOPRIGHT", -8, -6 - (b - 1) * 0)
    r.buttons[b] = btn
  end
  -- Buttons sit side by side from the right: top row two, bottom row one.
  r.buttons[1]:ClearAllPoints(); r.buttons[1]:SetPoint("TOPRIGHT", -8, -7)
  r.buttons[2]:ClearAllPoints(); r.buttons[2]:SetPoint("RIGHT", r.buttons[1], "LEFT", -4, 0)
  r.buttons[3]:ClearAllPoints(); r.buttons[3]:SetPoint("TOPRIGHT", r.buttons[1], "BOTTOMRIGHT", 0, -4)
  r:SetScript("OnEnter", function(self)
    local o = self.order
    if not o then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    if o.want then
      GameTooltip:AddLine("Request: \"" .. o.want .. "\"", 0.83, 0.69, 0.22, true)
      if o.recipe then GameTooltip:AddLine(o.crafter .. " will make: " .. o.recipe, 1, 1, 1, true) end
    else
      GameTooltip:AddLine(o.recipe .. (o.qty > 1 and (" x" .. o.qty) or ""), 0.83, 0.69, 0.22)
    end
    local needs = o.recipe and O().Needs(o.recipe, o.prof, o.qty)
    if needs then
      GameTooltip:AddLine(o.mats == "crafter" and "Crafter uses their own materials:" or (o.by .. " sends the materials:"), 1, 1, 1)
      for _, x in ipairs(needs) do GameTooltip:AddDoubleLine("  " .. x.nm, x.need .. "  " .. GREY .. "(you have " .. x.have .. ")|r", 0.9, 0.9, 0.9, 1, 1, 1) end
    elseif o.recipe then
      GameTooltip:AddLine("Materials not known yet.", 0.6, 0.6, 0.6)
    else
      GameTooltip:AddLine("Crafters who can help click I can make it.", 0.6, 0.6, 0.6, true)
    end
    if o.note then GameTooltip:AddLine(" "); GameTooltip:AddLine("\"" .. o.note .. "\"", 1, 1, 1, true) end
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine("Placed " .. date("%b %d, %I:%M %p", o.made), 0.6, 0.6, 0.6)
    GameTooltip:Show()
  end)
  r:SetScript("OnLeave", function() GameTooltip:Hide() end)
  page.rows[i] = r
  return r
end

local function SetButtons(r, list)
  for b = 1, 3 do
    local btn, def = r.buttons[b], list[b]
    if def then
      btn.label:SetText(def[1]); btn.fn = def[2]; btn.tip = def[3]
      if def[4] == false then btn:Disable(); btn:SetAlpha(0.4) else btn:Enable(); btn:SetAlpha(1) end
      btn:Show()
    else
      btn:Hide()
    end
  end
end

-- The buttons that make sense for this order and this player.
local function ButtonsFor(o)
  local Ord = O()
  local s = Ord.State(o)
  local mineAsker = Ord.IsMe(o.by)
  local mineCrafter = o.crafter and Ord.IsMe(o.crafter)
  local mail = Ord.MailboxOpen()
  local list = {}
  if Ord.CanTake(o) and not o.recipe then
    list[#list + 1] = { "I can make it", function() OU.OpenPicker(o) end, "Pick which of your recipes answers it. " .. o.by .. " gets told." }
  elseif Ord.CanTake(o) then
    list[#list + 1] = { "Take it", function() Ord.Take(o) end, "You'll make this one. Everyone else's add-on shows it as taken." }
  end
  if mineCrafter and (s == "taken" or s == "expired") then
    list[#list + 1] = { "Made it", function() Ord.Made(o) end, "Click when it's crafted. " .. o.by .. " gets told it's on its way." }
    list[#list + 1] = { "Let go", function() Ord.LetGo(o) end, "Can't make it after all? It opens up again for other crafters." }
  end
  if mineCrafter and s == "made" then
    list[#list + 1] = { "Mail it", function() Ord.FillMail(o, o.by, o.item) end,
      mail and ("Fills in the mail to " .. o.by .. " and attaches it from your bags.") or "Open a mailbox first. Or just trade it to them.", mail }
  end
  if mineAsker and s == "taken" and o.mats ~= "crafter" then
    list[#list + 1] = { "Mail mats", function() Ord.FillMail(o, o.crafter) end,
      mail and ("Fills in the mail to " .. o.crafter .. ". You put the materials in.") or "Open a mailbox first. Or trade them over.", mail }
  end
  if mineAsker and s == "made" then
    list[#list + 1] = { "Got it", function() Ord.GotIt(o) end, "Click once it's in your bags. Don't forget the tip!" }
  end
  if (mineAsker or ns.IsOfficer()) and (s == "open" or s == "taken" or s == "expired") then
    list[#list + 1] = { "Cancel", function() Ord.Cancel(o) end, mineAsker and "Takes the order back." or "Officers can cancel any order." }
  end
  local other = mineAsker and o.crafter or (not mineAsker and o.by) or nil
  if other and not Ord.Finished(o) and #list < 3 then
    list[#list + 1] = { "Whisper", function() Ord.Whisper(other) end, "Opens a whisper to " .. other .. "." }
  end
  return list
end

local function Wanted(o)
  local Ord = O()
  if view == "mine" then return Ord.IsMe(o.by) end
  if view == "make" then
    if Ord.IsMe(o.by) then return false end
    if o.crafter and Ord.IsMe(o.crafter) then return true end
    return Ord.CanTake(o)
  end
  return true
end

local ORDER = { made = 1, taken = 2, open = 3, expired = 4, done = 5, cancelled = 6 }

function OU.Refresh()
  if not page or not page:IsShown() then return end
  local Ord = O()
  if not view then view = (Ord.WaitingOnMe() > 0) and "make" or "mine" end
  page.viewDrop.label:SetText(ViewLabel(view))
  local list = {}
  for _, o in pairs(Ord.All()) do if Wanted(o) then list[#list + 1] = o end end
  table.sort(list, function(a, b)
    local sa, sb = ORDER[Ord.State(a)] or 9, ORDER[Ord.State(b)] or 9
    if sa ~= sb then return sa < sb end
    return (a.made or 0) > (b.made or 0)
  end)
  local online = OnlineSet()
  for i, o in ipairs(list) do
    local r = page.rows[i] or MakeRow(i)
    r.order = o
    r:ClearAllPoints(); r:SetPoint("TOPLEFT", 0, -(i - 1) * ROW_H)
    r.icon:SetTexture(o.item and Icon(o.item) or (o.want and "Interface\\Icons\\INV_Misc_Note_01") or Icon(nil))
    local s = Ord.State(o)
    if o.want and not o.recipe then
      r.title:SetText(GOLD .. "Wanted:|r |cffffffff" .. o.want .. "|r")
    elseif o.want then
      r.title:SetText((o.item and ItemColor(o.item) or GOLD) .. o.recipe .. "|r" .. GREY .. "  for \"" .. o.want .. "\"|r")
    else
      r.title:SetText((o.item and ItemColor(o.item) or GOLD) .. o.recipe .. "|r" .. (o.qty > 1 and ("|cffffffff x" .. o.qty .. "|r") or ""))
    end
    local dot = function(n) return (online[n] and "|cff40ff40•|r " or "") .. n end
    local tip = Ord.Money(o.tip)
    r.line2:SetText("For " .. dot(o.by) .. GREY .. "  ·  |r" ..
      (o.mats == "crafter" and "crafter's materials" or "they send materials") ..
      (tip and (GREY .. "  ·  |r" .. GOLD .. "tip " .. tip .. "|r") or "") ..
      (o.note and (GREY .. "  ·  \"" .. o.note .. "\"|r") or ""))
    local status = STATE_TEXT[s] or s
    if s == "open" and o.want and not o.recipe then status = "Waiting for a crafter to offer"
    elseif s == "open" then status = status .. (o.to and (", asked " .. o.to) or ", anyone can take it")
    elseif o.crafter then status = status .. " by " .. dot(o.crafter) end
    local color = (s == "made" and GREEN) or ((s == "done" or s == "cancelled" or s == "expired") and GREY) or "|cffffffff"
    r.line3:SetText(color .. status .. "|r" .. GREY .. "  ·  " .. (o.prof or "any crafter") .. "|r")
    SetButtons(r, ButtonsFor(o))
    r:SetAlpha(Ord.Finished(o) and 0.6 or 1)
    r:Show()
  end
  for i = #list + 1, #page.rows do page.rows[i]:Hide(); page.rows[i].order = nil end
  if #list == 0 then
    local msg = {
      make = "No orders waiting for you right now. When a guildie orders something you can make, it shows up here and you'll hear a sound.",
      mine = "You haven't placed any orders.\n\nKnow what you want? Find it on Find a crafter and click it.\nNot sure? Click Post a request and say what you need in your own words.",
      all = "No crafting orders in the guild right now.",
    }
    page.empty:SetText(GREY .. msg[view] .. "|r"); page.empty:Show()
  else
    page.empty:Hide()
  end
  page.holder:SetHeight(math.max(100, #list * ROW_H))
end

-- Something changed: redraw what's open, and update the tab's count.
function OU.Changed()
  ns.Debounce("orders ui", 0.3, function()
    OU.Refresh()
    if form and form:IsShown() then OU.FillForm() end
    if ns.UI.UpdateOrdersTab then ns.UI.UpdateOrdersTab() end
  end)
end

ns.On("BAG_UPDATE_DELAYED", function() if form and form:IsShown() then ns.Debounce("orders form", 0.5, OU.FillForm) end end)
