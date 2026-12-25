-- Last Watch: the Guild bank tab and the "Ask for this" window.
--   * Shelves: everything in the guild bank, with search and a shelf picker.
--     Hover an item for its tooltip; click Ask to request it.
--   * Gold log: what the game's guild bank Money Log says, saved for good. Officers can fix an entry.
--   * Gold givers: everyone who has put gold in, added up.
--   * Requests: everyone's bank requests. Officers get Mail it, Sent it and Can't; the asker gets Cancel and Got it.

local _, ns = ...
local BU = {}
ns.BankUI = BU

local GOLD, GREY, GREEN, RED = "|cffd4af37", "|cff9d9d9d", "|cff40ff40", "|cffff6060"
local function U() return ns.UI end
local function B() return ns.Bank end

local page, view, shelf, query = nil, "shelves", false, ""
local askForm, fixForm

local function Label(parent, text, font)
  local fs = parent:CreateFontString(nil, "OVERLAY", font or "GameFontNormal")
  fs:SetText(text or ""); fs:SetJustifyH("LEFT")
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

local function Icon(id)
  local fn = (C_Item and C_Item.GetItemIconByID) or GetItemIcon
  local ok, tex = pcall(function() return fn and id and fn(id) end)
  return (ok and tex) or "Interface\\Icons\\INV_Misc_QuestionMark"
end

local function Info(id)
  local fn = (C_Item and C_Item.GetItemInfo) or GetItemInfo
  if not fn then return end
  local ok, name, _, quality, _, _, itemType = pcall(fn, id)
  if ok and name then return name, quality, itemType end
  if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, id) end
end

local function QColor(q)
  local c = ITEM_QUALITY_COLORS and q and ITEM_QUALITY_COLORS[q]
  return (c and c.hex) or "|cffffffff"
end

local function Money(c)
  c = math.floor(c or 0)
  local g, s, k = math.floor(c / 10000), math.floor(c / 100) % 100, c % 100
  return GOLD .. g .. "g|r |cffc7c7cf" .. s .. "s|r |cffeda55f" .. k .. "c|r"
end

-- Shelves the way the website shows them.
local SHELVES = { "Consumable", "Trade Goods", "Reagent", "Recipe", "Weapon", "Armor", "Container", "Projectile", "Quest", "Miscellaneous" }
local NICE = { ["Trade Goods"] = "Trade goods", Miscellaneous = "Other", Quest = "Quest items", Consumable = "Consumables", Reagent = "Reagents",
  Recipe = "Recipes", Weapon = "Weapons", Armor = "Armor", Container = "Bags", Projectile = "Ammo" }
local function ShelfOf(itemType)
  for _, s in ipairs(SHELVES) do if s == itemType then return s end end
  return "Miscellaneous"
end

---------------------------------------------------------------------------
-- The "Ask for this" window
---------------------------------------------------------------------------
local function MakeAskForm()
  local f = CreateFrame("Frame", "LastWatchBankAsk", UIParent, U().BT)
  f:SetSize(400, 250)
  f:SetPoint("CENTER", 40, 40)
  f:SetFrameStrata("DIALOG"); f:SetToplevel(true)
  U().Skin(f, U().NAVY, U().GOLDC, 16)
  f:SetMovable(true); f:EnableMouse(true); f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", f.StartMoving); f:SetScript("OnDragStop", f.StopMovingOrSizing)
  f:SetClampedToScreen(true)
  tinsert(UISpecialFrames, "LastWatchBankAsk")
  local close = CreateFrame("Button", nil, f, "UIPanelCloseButton"); close:SetPoint("TOPRIGHT", -6, -6)
  f.icon = f:CreateTexture(nil, "ARTWORK"); f.icon:SetSize(40, 40); f.icon:SetPoint("TOPLEFT", 20, -18)
  f.title = Label(f, "", "GameFontNormalLarge"); f.title:SetPoint("TOPLEFT", f.icon, "TOPRIGHT", 12, -2); f.title:SetWidth(300)
  f.sub = Label(f, "", "GameFontDisableSmall"); f.sub:SetPoint("TOPLEFT", f.title, "BOTTOMLEFT", 0, -4)
  U().Divider(f, -70)
  local qtyLabel = Label(f, "How many?"); qtyLabel:SetPoint("TOPLEFT", 22, -88)
  f.qty = Box(f, 70, true); f.qty:SetPoint("TOPLEFT", 140, -82); f.qty:SetMaxLetters(4)
  f.all = U().Button(f, "All of them", 110, function() f.qty:SetText(tostring(f.have or 1)) end)
  f.all:SetPoint("LEFT", f.qty, "RIGHT", 10, 0)
  local noteLabel = Label(f, "Note"); noteLabel:SetPoint("TOPLEFT", 22, -124)
  f.note = Box(f, 236, false); f.note:SetPoint("TOPLEFT", 140, -118); f.note:SetMaxLetters(100)
  local hint = Label(f, "optional, like \"for my alchemy\"", "GameFontDisableSmall"); hint:SetPoint("TOPLEFT", f.note, "BOTTOMLEFT", 2, -4)
  f.err = Label(f, "", "GameFontNormalSmall"); f.err:SetPoint("TOPLEFT", 22, -172); f.err:SetPoint("RIGHT", -22, 0); f.err:SetTextColor(1, 0.4, 0.4)
  local send = U().Button(f, "Ask an officer", 160, function() BU.SendAsk() end)
  send:SetPoint("BOTTOMLEFT", 18, 18)
  send.tip = "Every officer online gets it right away. If none are on, it waits until one logs in."
  local cancel = U().Button(f, "Never mind", 120, function() f:Hide() end)
  cancel:SetPoint("BOTTOMRIGHT", -18, 18)
  f.note:SetScript("OnEnterPressed", function(self) self:ClearFocus(); BU.SendAsk() end)
  return f
end

function BU.OpenAsk(id)
  askForm = askForm or MakeAskForm()
  local name, q = Info(id)
  local have = B().OnHand(id)
  askForm.id, askForm.have = id, have
  askForm.icon:SetTexture(Icon(id))
  askForm.title:SetText(QColor(q) .. (name or ("Item " .. id)) .. "|r")
  askForm.sub:SetText(have .. " on the shelves")
  askForm.qty:SetText("1"); askForm.note:SetText(""); askForm.err:SetText("")
  if have > 1 then askForm.all:Show() else askForm.all:Hide() end
  askForm:Show()
  askForm.qty:SetFocus(); askForm.qty:HighlightText()
  ns.Log("gbank", "opened the ask window for item " .. id)
end

function BU.SendAsk()
  local r, err = B().Ask(askForm.id, askForm.qty:GetText(), askForm.note:GetText())
  if not r then askForm.err:SetText(err or "Couldn't send it."); return end
  askForm:Hide()
  ns.Print("asked the officers for " .. B().ItemLabel(r) .. ". You'll get a message when it's on its way.")
  view = "requests"
  BU.Refresh()
end

---------------------------------------------------------------------------
-- Officers: the "Fix this entry" window for the gold log
---------------------------------------------------------------------------
local function MakeFixForm()
  local f = CreateFrame("Frame", "LastWatchMoneyFix", UIParent, U().BT)
  f:SetSize(440, 270)
  f:SetPoint("CENTER", 40, 40)
  f:SetFrameStrata("DIALOG"); f:SetToplevel(true)
  U().Skin(f, U().NAVY, U().GOLDC, 16)
  f:SetMovable(true); f:EnableMouse(true); f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", f.StartMoving); f:SetScript("OnDragStop", f.StopMovingOrSizing)
  f:SetClampedToScreen(true)
  tinsert(UISpecialFrames, "LastWatchMoneyFix")
  local close = CreateFrame("Button", nil, f, "UIPanelCloseButton"); close:SetPoint("TOPRIGHT", -6, -6)
  f.title = Label(f, "Fix this entry", "GameFontNormalLarge"); f.title:SetPoint("TOPLEFT", 20, -18)
  f.sub = Label(f, "", "GameFontHighlightSmall"); f.sub:SetPoint("TOPLEFT", f.title, "BOTTOMLEFT", 0, -6); f.sub:SetWidth(390)
  U().Divider(f, -70)
  f.whoLabel = Label(f, "Whose gold?"); f.whoLabel:SetPoint("TOPLEFT", 22, -88)
  f.who = Box(f, 256, false); f.who:SetPoint("TOPLEFT", 160, -82); f.who:SetMaxLetters(40)
  local h1 = Label(f, "They get the credit. A first name is enough.", "GameFontDisableSmall"); h1:SetPoint("TOPLEFT", f.who, "BOTTOMLEFT", 2, -4)
  local noteLabel = Label(f, "Where it came from"); noteLabel:SetPoint("TOPLEFT", 22, -138)
  f.note = Box(f, 256, false); f.note:SetPoint("TOPLEFT", 160, -132); f.note:SetMaxLetters(80)
  local h2 = Label(f, "Optional. Everyone can see it.", "GameFontDisableSmall"); h2:SetPoint("TOPLEFT", f.note, "BOTTOMLEFT", 2, -4)
  f.err = Label(f, "", "GameFontNormalSmall"); f.err:SetPoint("TOPLEFT", 22, -188); f.err:SetPoint("RIGHT", -22, 0); f.err:SetTextColor(1, 0.4, 0.4)
  local save = U().Button(f, "Save", 120, function() BU.SaveFix() end)
  save:SetPoint("BOTTOMLEFT", 18, 18)
  save.tip = "The fix stays when the Money Log is read again, and goes to the other officers and the website."
  f.undo = U().Button(f, "Undo the fix", 130, function() f.who:SetText(""); f.note:SetText(""); BU.SaveFix() end)
  f.undo:SetPoint("LEFT", save, "RIGHT", 8, 0)
  f.undo.tip = "Goes back to what the game says."
  local cancel = U().Button(f, "Never mind", 120, function() f:Hide() end)
  cancel:SetPoint("BOTTOMRIGHT", -18, 18)
  f.who:SetScript("OnEnterPressed", function() f.note:SetFocus() end)
  f.note:SetScript("OnEnterPressed", function(self) self:ClearFocus(); BU.SaveFix() end)
  return f
end

-- For the offline tests.
function BU.SetView(v) view = v; BU.Refresh() end

function BU.OpenFix(e)
  if not ns.IsOfficer() then return end
  fixForm = fixForm or MakeFixForm()
  local M, f = ns.Money, fixForm
  f.id = e.id
  local out = M.Kind(e) == "out"
  f.whoLabel:SetText(out and "Who took it?" or "Whose gold?")
  f.sub:SetText("The game says " .. GOLD .. M.Raw(e) .. "|r " .. (out and "took out " or "put in ") .. Money(e.m) .. " on " .. date("%b %d", e.t) .. ".")
  f.who:SetText(M.Who(e)); f.note:SetText(M.Note(e) or ""); f.err:SetText("")
  if M.IsFixed(e) then f.undo:Show() else f.undo:Hide() end
  f:Show()
  f.who:SetFocus(); f.who:HighlightText()
  ns.Log("money", "opened the fix window for " .. e.id)
end

function BU.SaveFix()
  local ok, err = ns.Money.Fix(fixForm.id, fixForm.who:GetText(), fixForm.note:GetText())
  if not ok then fixForm.err:SetText(err or "Couldn't save it."); return end
  fixForm:Hide()
  BU.Refresh()
end

---------------------------------------------------------------------------
-- The tab
---------------------------------------------------------------------------
local ROW_H = 44

local function MakeRow(i)
  local r = CreateFrame("Frame", nil, page.holder, U().BT)
  r:SetSize(884, ROW_H - 4)
  U().Skin(r, { 0.04, 0.06, 0.16, 0.9 }, { 0.5, 0.42, 0.15 }, 10)
  r:EnableMouse(true)
  r.icon = r:CreateTexture(nil, "ARTWORK"); r.icon:SetSize(30, 30); r.icon:SetPoint("LEFT", 6, 0)
  r.count = Label(r, "", "NumberFontNormal"); r.count:SetPoint("BOTTOMRIGHT", r.icon, "BOTTOMRIGHT", 0, 1)
  r.title = Label(r, "", "GameFontNormal"); r.title:SetPoint("TOPLEFT", 44, -5); r.title:SetWidth(600)
  r.line2 = Label(r, "", "GameFontDisableSmall"); r.line2:SetPoint("TOPLEFT", 44, -22); r.line2:SetWidth(600)
  if r.title.SetWordWrap then r.title:SetWordWrap(false); r.line2:SetWordWrap(false) end
  r.buttons = {}
  for b = 1, 3 do
    local btn = U().Button(r, "", 76, function(self) if self.fn then self.fn() end end)
    btn:SetHeight(24)
    if b == 1 then btn:SetPoint("RIGHT", -8, 0) else btn:SetPoint("RIGHT", r.buttons[b - 1], "LEFT", -4, 0) end
    r.buttons[b] = btn
  end
  r:SetScript("OnEnter", function(self)
    if not self.item then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    if GameTooltip.SetItemByID then GameTooltip:SetItemByID(self.item) else GameTooltip:SetHyperlink("item:" .. self.item) end
    if self.extra then GameTooltip:AddLine(" "); for _, l in ipairs(self.extra) do GameTooltip:AddLine(l, 1, 1, 1, true) end end
    GameTooltip:Show()
  end)
  r:SetScript("OnLeave", function() GameTooltip:Hide() end)
  -- Shift-click links the item in chat, like anywhere else in the game.
  r:SetScript("OnMouseUp", function(self)
    if self.item and IsModifiedClick and IsModifiedClick("CHATLINK") then
      local _, link = ((C_Item and C_Item.GetItemInfo) or GetItemInfo)(self.item)
      if link and ChatEdit_InsertLink then ChatEdit_InsertLink(link) end
    end
  end)
  page.rows[i] = r
  return r
end

local function SetButtons(r, list)
  for b = 1, 3 do
    local btn, def = r.buttons[b], list[b]
    if def then
      btn.label:SetText(def[1]); btn.fn = def[2]; btn.tip = def[3]; btn:SetWidth(def[4] or 76)
      btn:Show()
    else btn:Hide() end
  end
end

function BU.BuildPage(p)
  page = p
  p.viewDrop = U().Dropdown(p, 150, function()
    return { { label = "Shelves", value = "shelves", current = view == "shelves" }, { label = "Requests", value = "requests", current = view == "requests" },
             { label = "Gold log", value = "gold", current = view == "gold" }, { label = "Gold givers", value = "givers", current = view == "givers" },
             { label = ns.IsOfficer() and "Ledger" or "Gifts", value = "ledger", current = view == "ledger" } }
  end, function(v) view = v; BU.Refresh() end)
  p.viewDrop:SetPoint("TOPLEFT", 20, -6)
  p.viewDrop.tip = "Shelves: what's in the guild bank. Requests: what people have asked for. Gold log: gold in and out of the guild bank. Gold givers: who has given how much. Ledger: who put which items in and what went out."
  p.search = U().SearchBox(p, 200, "Search the shelves", function(text) query = (text or ""):lower(); BU.Refresh() end)
  p.search:SetPoint("LEFT", p.viewDrop, "RIGHT", 10, 0)
  p.shelfDrop = U().Dropdown(p, 150, function()
    local opts = { { label = "Every shelf", value = false, current = not shelf } }
    for _, s in ipairs(SHELVES) do opts[#opts + 1] = { label = NICE[s] or s, value = s, current = shelf == s } end
    return opts
  end, function(v) shelf = v or false; BU.Refresh() end)
  p.shelfDrop:SetPoint("LEFT", p.search, "RIGHT", 10, 0)
  p.info = Label(p, "", "GameFontHighlightSmall")
  p.info:SetPoint("TOPLEFT", 22, -42); p.info:SetPoint("RIGHT", -22, 0)
  local panel = CreateFrame("Frame", nil, p, U().BT)
  U().Skin(panel, U().PANEL, U().GOLDC, 12)
  panel:SetPoint("TOPLEFT", 18, -60); panel:SetPoint("BOTTOMRIGHT", -18, 6)
  local scroll = CreateFrame("ScrollFrame", nil, panel, "UIPanelScrollFrameTemplate")
  scroll:SetPoint("TOPLEFT", 8, -8); scroll:SetPoint("BOTTOMRIGHT", -28, 8)
  local holder = CreateFrame("Frame", nil, scroll)
  holder:SetSize(888, 100)
  scroll:SetScrollChild(holder)
  p.holder, p.rows = holder, {}
  p.empty = Label(holder, "", "GameFontHighlight")
  p.empty:SetPoint("TOPLEFT", 6, -6); p.empty:SetWidth(860); p.empty:SetSpacing(3)
end

local STATE = { open = "Waiting for an officer", sent = "On its way", declined = "Can't right now", cancelled = "Cancelled", done = "Got it", expired = "Ran out of time" }
local ORDER = { open = 1, sent = 2, declined = 3, done = 4, cancelled = 5, expired = 6 }

local function ShelvesRows()
  local s = B().Shelves()
  local list = {}
  if not s then return list, nil end
  for _, e in ipairs(s.items) do
    local name, q, itemType = Info(e.id)
    local sh = ShelfOf(itemType)
    if (not shelf or shelf == sh) and (query == "" or (name or ""):lower():find(query, 1, true)) then
      list[#list + 1] = { e = e, name = name, q = q, shelf = sh }
    end
  end
  table.sort(list, function(a, b)
    if a.shelf ~= b.shelf then return (a.shelf or "") < (b.shelf or "") end
    if (a.q or 0) ~= (b.q or 0) then return (a.q or 0) > (b.q or 0) end
    return (a.name or "") < (b.name or "")
  end)
  return list, s
end

local function Where(e)
  local w = {}
  if e.b then w[#w + 1] = e.b .. " in the vault" end
  if e.g then w[#w + 1] = e.g .. " in the bags" end
  if e.m then w[#w + 1] = e.m .. " in the mail" end
  return table.concat(w, "  ·  ")
end

local function RequestButtons(r)
  local Bk, list = B(), {}
  local s = Bk.State(r)
  if Bk.CanAnswer(r) then
    list[#list + 1] = { "Sent it", function() Bk.Sent(r) end, "Click once it's in the mail or traded. " .. r.by .. " gets told.", 70 }
    list[#list + 1] = { "Can't", function() Bk.Decline(r) end, "Not this time. " .. r.by .. " gets told to ask in guild chat.", 60 }
    list[#list + 1] = { "Mail it", function() Bk.Mail(r) end, "Take it out of the guild bank first. Then, at a mailbox, this fills in the mail to " .. r.by .. " and attaches a stack.", 70 }
  elseif Bk.IsMe(r.by) and s == "open" then
    list[#list + 1] = { "Cancel", function() Bk.Cancel(r) end, "Takes the request back." }
  elseif Bk.IsMe(r.by) and s == "sent" then
    list[#list + 1] = { "Got it", function() Bk.GotIt(r) end, "Click once it's in your bags." }
  end
  return list
end

function BU.Refresh()
  if not page or not page:IsShown() then return end
  local Bk = B()
  page.viewDrop.label:SetText(view == "requests" and "Requests" or view == "gold" and "Gold log" or view == "givers" and "Gold givers" or (view == "ledger" and (ns.IsOfficer() and "Ledger" or "Gifts")) or "Shelves")
  page.shelfDrop.label:SetText(shelf and (NICE[shelf] or shelf) or "Every shelf")
  local n = 0
  if view == "shelves" then
    page.search:Show(); page.shelfDrop:Show()
    local list, s = ShelvesRows()
    if s then
      page.info:SetText((s.src == "bank" and "" or ("Banker " .. GOLD .. s.name .. "|r  ·  ")) .. #s.items .. " kinds of items" ..
        GREY .. "  ·  counted " .. date("%b %d, %I:%M %p", s.at) .. "|r" .. (ns.Money.Known() and ("  ·  " .. Money(ns.Money.Gold()) .. GREY .. " in the guild bank|r") or ""))
    else
      page.info:SetText(GREY .. "The shelves haven't reached you yet. They come from an officer who has the add-on and has opened the guild bank.|r")
    end
    for i, x in ipairs(list) do
      local r = page.rows[i] or MakeRow(i)
      r.item, r.extra = x.e.id, { GREY .. Where(x.e) .. "|r" }
      r:ClearAllPoints(); r:SetPoint("TOPLEFT", 0, -(i - 1) * ROW_H)
      r.icon:SetTexture(Icon(x.e.id))
      r.count:SetText(x.e.n > 1 and x.e.n or "")
      r.title:SetText(QColor(x.q) .. (x.name or ("Item " .. x.e.id)) .. "|r")
      r.line2:SetText((NICE[x.shelf] or x.shelf) .. GREY .. "  ·  " .. x.e.n .. " on hand|r")
      SetButtons(r, { { "Ask", function() BU.OpenAsk(x.e.id) end, "Ask an officer to send you some.", 64 } })
      r:SetAlpha(1); r:Show()
      n = i
    end
    if n == 0 then
      page.empty:SetText(GREY .. (s and "Nothing on the shelves matches that." or "Nothing to show yet.") .. "|r"); page.empty:Show()
    else page.empty:Hide() end
  elseif view == "gold" or view == "givers" then
    n = BU.GoldRows()
  elseif view == "ledger" then
    page.search:Hide(); page.shelfDrop:Hide()
    local officer = ns.IsOfficer()
    local list = BU.LedgerEntries()
    page.info:SetText(GREY .. (officer and "Every item that went into the guild bank and everything that came out, newest first. Things that were only moved around aren't listed."
      or "Everyone who has given items to the guild bank. Thank you!") .. "|r")
    for _, e in ipairs(list) do
      -- Gold is in the guild bank now, so its log is the one that counts (Gold log). Gold that only passed
      -- through the bank character isn't shown twice.
      local gold = not ns.Money.Known() and (e.m or 0) or 0
      if (officer or e.k == "in") and (#e.i > 0 or gold > 0) then
        n = n + 1
        local r = page.rows[n] or MakeRow(n)
        local first = e.i[1]
        r.item = first and first.id or nil
        r:ClearAllPoints(); r:SetPoint("TOPLEFT", 0, -(n - 1) * ROW_H)
        r.icon:SetTexture(first and Icon(first.id) or "Interface\\Icons\\INV_Misc_Coin_01")
        r.count:SetText("")
        local parts = {}
        for _, it in ipairs(e.i) do
          local name, q = Info(it.id)
          parts[#parts + 1] = (it.n > 1 and ("|cffffffff" .. it.n .. "|r ") or "") .. QColor(q) .. (name or ("item " .. it.id)) .. "|r"
        end
        if gold > 0 then parts[#parts + 1] = officer and Money(gold) or (GOLD .. "gold|r") end
        local what = table.concat(parts, ", ")
        r.title:SetText(e.k == "in" and (GREEN .. e.w .. "|r put in " .. what) or (what .. " went out to " .. GOLD .. e.w .. "|r"))
        local via = ({ mail = "by mail", trade = "in a trade", auction = "Auction House sale", returned = "returned mail", bank = "guild bank" })[e.v] or e.v
        r.line2:SetText(GREY .. date("%b %d, %I:%M %p", e.t) .. "  ·  " .. via .. "|r")
        r.extra = nil
        SetButtons(r, {})
        r:SetAlpha(1); r:Show()
      end
    end
    if n == 0 then
      page.empty:SetText(GREY .. "Nothing written in the ledger yet. It fills in once an officer with the add-on opens the guild bank.|r"); page.empty:Show()
    else page.empty:Hide() end
  else
    page.search:Hide(); page.shelfDrop:Hide()
    local list = {}
    for _, r in pairs(Bk.All()) do if ns.IsOfficer() or Bk.IsMe(r.by) then list[#list + 1] = r end end
    table.sort(list, function(a, b)
      local sa, sb = ORDER[Bk.State(a)] or 9, ORDER[Bk.State(b)] or 9
      if sa ~= sb then return sa < sb end
      return (a.made or 0) > (b.made or 0)
    end)
    page.info:SetText(ns.IsOfficer() and (GREY .. "Everyone's requests. Click Sent it once it's in the mail.|r")
      or (GREY .. "Your requests. You'll get a message in chat when one is on its way.|r"))
    for i, rq in ipairs(list) do
      local r = page.rows[i] or MakeRow(i)
      local name, q = Info(rq.item)
      r.item, r.extra = rq.item, rq.note and { "\"" .. rq.note .. "\"" } or nil
      r:ClearAllPoints(); r:SetPoint("TOPLEFT", 0, -(i - 1) * ROW_H)
      r.icon:SetTexture(Icon(rq.item))
      r.count:SetText(rq.qty > 1 and rq.qty or "")
      r.title:SetText(QColor(q) .. (name or rq.name or ("Item " .. rq.item)) .. "|r" .. (rq.qty > 1 and ("|cffffffff x" .. rq.qty .. "|r") or ""))
      local s = Bk.State(rq)
      local color = (s == "open" and "|cffffffff") or (s == "sent" and GREEN) or GREY
      r.line2:SetText("For " .. rq.by .. GREY .. "  ·  |r" .. color .. (STATE[s] or s) .. "|r" ..
        (rq.officer and (GREY .. " (" .. rq.officer .. ")|r") or "") .. (rq.note and (GREY .. "  ·  \"" .. rq.note .. "\"|r") or ""))
      SetButtons(r, RequestButtons(rq))
      r:SetAlpha(Bk.Finished(rq) and 0.6 or 1); r:Show()
      n = i
    end
    if n == 0 then
      page.empty:SetText(GREY .. (ns.IsOfficer() and "No bank requests right now." or "You haven't asked for anything. Pick Shelves, find what you need and click Ask.") .. "|r")
      page.empty:Show()
    else page.empty:Hide() end
  end
  for i = n + 1, #page.rows do page.rows[i]:Hide(); page.rows[i].item = nil end
  page.holder:SetHeight(math.max(100, n * ROW_H))
end

-- The gold log, or everyone who gave gold added up. Returns how many rows it used.
local COIN = "Interface\\Icons\\INV_Misc_Coin_01"
local WHAT = { withdraw = "took out", withdrawForTab = "took out", repair = "used for repairs", buyTab = "bought a guild bank tab for",
               buyRename = "paid for a guild rename:", refundRename = "got a guild rename refunded:", depositSummary = "put in", deposit = "put in" }
function BU.GoldRows()
  local M, officer, n = ns.Money, ns.IsOfficer(), 0
  page.search:Hide(); page.shelfDrop:Hide()
  if M.Known() then
    page.info:SetText(Money(M.Gold()) .. " in the guild bank" .. GREY .. "  ·  read " .. date("%b %d, %I:%M %p", M.DB().read) ..
      (view == "gold" and (officer and "  ·  wrong name? Click Fix" or "") or "  ·  thank you, everyone!") .. "|r")
  else
    page.info:SetText(GREY .. "The gold in the guild bank.|r")
  end
  local function Put(title, line2)
    n = n + 1
    local r = page.rows[n] or MakeRow(n)
    r.item, r.extra = nil, nil
    r:ClearAllPoints(); r:SetPoint("TOPLEFT", 0, -(n - 1) * ROW_H)
    r.icon:SetTexture(COIN); r.count:SetText("")
    r.title:SetText(title); r.line2:SetText(GREY .. line2 .. "|r")
    SetButtons(r, {}); r:SetAlpha(1); r:Show()
    return r
  end
  if view == "gold" then
    for _, e in ipairs(M.Recent(200)) do
      local out, who, raw, note = M.Kind(e) == "out", M.Who(e), M.Raw(e), M.Note(e)
      local r = Put((out and GOLD or GREEN) .. who .. "|r " .. (WHAT[e.v] or (out and "took out" or "put in")) .. " " .. Money(e.m),
        date("%b %d, %I %p", e.t) .. (who ~= raw and ("  ·  " .. (out and "taken out" or "handed in") .. " by " .. raw) or "") .. (note and ("  ·  " .. note) or "") .. (e.odd and "  ·  not in the bank's own log, so it isn't counted" or not M.Sure(e) and "  ·  waiting for the bank's own log" or ""))
      if officer then SetButtons(r, { { "Fix", function() BU.OpenFix(e) end, "Wrong name, or worth saying where the gold came from? Fix it here.", 60 } }) end
    end
  else
    for _, g in ipairs(M.Givers()) do
      Put(GREEN .. g.who .. "|r has given " .. Money(g.m), (g.n == 1 and "once" or (g.n .. " times")) .. "  ·  last on " .. date("%b %d", g.last))
    end
  end
  if n == 0 then
    page.empty:SetText(GREY .. "Nothing here yet. It fills in once an officer with the add-on opens the guild bank and its Money Log.|r"); page.empty:Show()
  else page.empty:Hide() end
  return n
end

-- The ledger, newest first, in the shared shape { t, k, v, w, i = { {id, n} }, m }.
-- On the bank's own account the full ledger is right here; everyone else has what came with the shelves.
function BU.LedgerEntries()
  if ns.Ledger and #ns.Ledger.All() > 0 then
    local out = {}
    for _, e in ipairs(ns.Ledger.Recent(400)) do
      local its = {}
      for _, it in ipairs(e.items or {}) do if it.id then its[#its + 1] = { id = it.id, n = it.n } end end
      out[#out + 1] = { t = e.t, k = e.kind, v = e.via, w = e.who, i = its, m = e.money, b = e.back }
    end
    return ns.Ledger.Net(out)
  end
  local sh = B().Shelves()
  return ns.Ledger.Net((sh and sh.ledger) or {})
end

function BU.Changed()
  ns.Debounce("bank ui", 0.3, function()
    BU.Refresh()
    if ns.UI.UpdateBankTab then ns.UI.UpdateBankTab() end
  end)
end

ns.On("GET_ITEM_INFO_RECEIVED", function() if page and page:IsShown() then ns.Debounce("bank ui items", 0.5, BU.Refresh) end end)
