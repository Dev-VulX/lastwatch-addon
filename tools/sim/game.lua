-- A pretend World of Warcraft: enough of the game to run the add-on outside it, with as many players as you like,
-- the game's own limit on add-on messages, and window positions that can be drawn as a picture.
local G = { now = 0, base = 1798400000, players = {}, roster = {}, timers = {}, stats = {}, errors = {}, chunks = {}, seq = 0 }
local real = _G
local byName = {}

-- timers: a small heap -------------------------------------------------------
local heap = G.timers
local function Less(a, b) return a.at < b.at or (a.at == b.at and a.id < b.id) end
local function Push(t)
  G.seq = G.seq + 1; t.id = G.seq
  local i = #heap + 1; heap[i] = t
  while i > 1 do local p = math.floor(i / 2); if Less(heap[i], heap[p]) then heap[i], heap[p] = heap[p], heap[i]; i = p else break end end
end
local function Pop()
  local top, last = heap[1], table.remove(heap)
  if #heap > 0 then
    heap[1] = last; local i = 1
    while true do
      local l, r, m = 2 * i, 2 * i + 1, i
      if heap[l] and Less(heap[l], heap[m]) then m = l end
      if heap[r] and Less(heap[r], heap[m]) then m = r end
      if m == i then break end
      heap[i], heap[m] = heap[m], heap[i]; i = m
    end
  end
  return top
end
function G.After(s, fn, who) Push({ at = G.now + math.max(s or 0, 0.001), fn = fn, who = who }) end
function G.Fail(who, err)
  local k = tostring(err):sub(1, 400)
  G.errors[k] = (G.errors[k] or 0) + 1
end
local function Run(who, fn, ...)
  G.cur = who
  local ok, err = pcall(fn, ...)
  if not ok then
    local h = who and who.env.__handler
    if h then pcall(h, tostring(err)) end
    G.Fail(who, err)
  end
end
G.Run = Run
function G.Advance(sec)
  local till = G.now + sec
  while heap[1] and heap[1].at <= till do
    local t = Pop(); G.now = t.at
    if not t.dead and not (t.who and not t.who.online) then Run(t.who, t.fn) end
  end
  G.now = till
end

-- widgets --------------------------------------------------------------------
local W, NOOP = {}, function() end
local PARTS = { TOPLEFT = { 0, 0 }, TOP = { .5, 0 }, TOPRIGHT = { 1, 0 }, LEFT = { 0, .5 }, CENTER = { .5, .5 }, RIGHT = { 1, .5 }, BOTTOMLEFT = { 0, 1 }, BOTTOM = { .5, 1 }, BOTTOMRIGHT = { 1, 1 } }
local meta = { __index = function(t, k)
  local v = W[k]; if v then return v end
  if type(k) == "string" and (k:find("^Set%u") or k:find("^Enable%u") or k:find("^Register") or k:find("^Unregister") or k:find("^Start") or k:find("^Stop") or k:find("^Add%u") or k:find("^Clear")) then return NOOP end
end }
local FONT = { GameFontNormalHuge = { 20, 1, .82, 0 }, GameFontNormalLarge = { 16, 1, .82, 0 }, GameFontHighlightLarge = { 16, 1, 1, 1 }, GameFontNormal = { 12, 1, .82, 0 }, GameFontHighlight = { 12, 1, 1, 1 },
  GameFontDisable = { 12, .5, .5, .5 }, GameFontNormalSmall = { 10, 1, .82, 0 }, GameFontHighlightSmall = { 10, 1, 1, 1 }, GameFontDisableSmall = { 10, .5, .5, .5 }, ChatFontNormal = { 13, 1, 1, 1 }, ChatFontSmall = { 11, 1, 1, 1 } }
local function New(kind, name, parent, env)
  local f = setmetatable({ _k = kind, _n = name, _p = parent, _pts = {}, _shown = true, _s = {}, _hooks = {}, _ch = {}, _rg = {}, _w = 0, _h = 0, _env = env, _a = 1,
    _lvl = parent and (parent._lvl or 0) + 1 or 0 }, meta)
  if parent then local l = (kind == "Texture" or kind == "FontString") and parent._rg or parent._ch; l[#l + 1] = f end
  return f
end
G.New = New
local function Fire(f, ev, ...)
  local s, who = f._s[ev], G.cur
  if s then Run(who, s, f, ...) end
  for _, h in ipairs(f._hooks[ev] or {}) do Run(who, h, f, ...) end
end
G.Fire = Fire
function W:GetObjectType() return self._k end
function W:GetName() return self._n end
function W:GetParent() return self._p end
function W:SetParent(p) self._p = p end
function W:SetScript(e, fn) self._s[e] = fn end
function W:GetScript(e) return self._s[e] end
function W:HookScript(e, fn) self._hooks[e] = self._hooks[e] or {}; table.insert(self._hooks[e], fn) end
function W:RegisterEvent(e) local ev = self._env.__events; ev[e] = ev[e] or {}; ev[e][self] = true; return true end
function W:UnregisterEvent(e) local ev = self._env.__events; if ev[e] then ev[e][self] = nil end end
function W:IsEventRegistered(e) local ev = self._env.__events; return ev[e] and ev[e][self] or false end
function W:IsShown() return self._shown end
function W:IsVisible() local f = self; while f do if not f._shown then return false end; f = f._p end; return true end
local function Kids(f, ev) for _, c in ipairs(f._ch) do if c._shown then Fire(c, ev); Kids(c, ev) end end end
function W:Show() if not self._shown then self._shown = true; if W.IsVisible(self) then Fire(self, "OnShow"); Kids(self, "OnShow") end end end
function W:Hide() if self._shown then local v = W.IsVisible(self); self._shown = false; if v then Fire(self, "OnHide"); Kids(self, "OnHide") end end end
function W:SetShown(v) if v then self:Show() else self:Hide() end end
function W:SetPoint(p, a, b, c, d)
  local rel, rp, x, y
  if type(a) == "table" then rel = a; if type(b) == "string" then rp, x, y = b, c, d else rp, x, y = p, b, c end
  elseif type(a) == "string" and PARTS[a] then rp, x, y = a, b, c
  else rp, x, y = p, a, b end
  if type(p) ~= "string" or not PARTS[p] then error("SetPoint: bad point " .. tostring(p), 2) end
  self._pts[p] = { rel or self._p or self._env.UIParent, rp, x or 0, y or 0 }; self._last = p
end
function W:SetAllPoints(o) self._pts = {}; self:SetPoint("TOPLEFT", o or self._p, "TOPLEFT", 0, 0); self:SetPoint("BOTTOMRIGHT", o or self._p, "BOTTOMRIGHT", 0, 0) end
function W:ClearAllPoints() self._pts = {} end
function W:GetPoint() local p = self._last; if p and self._pts[p] then local q = self._pts[p]; return p, q[1], q[2], q[3], q[4] end end
function W:GetNumPoints() local n = 0; for _ in pairs(self._pts) do n = n + 1 end return n end
function W:SetSize(w, h) self._w, self._h = w, h or w end
function W:SetWidth(w) self._w = w end
function W:SetHeight(h) self._h = h end
function W:SetFrameLevel(l) if l < 0 then error("frame level below 0", 2) end self._lvl = l end
function W:GetFrameLevel() return self._lvl end
function W:SetFrameStrata(s) self._strata = s end
function W:GetFrameStrata() local f = self; while f do if f._strata then return f._strata end; f = f._p end; return "MEDIUM" end
function W:GetEffectiveScale() return 1 end
function W:GetScale() return 1 end
function W:SetAlpha(a) self._a = a end
function W:GetAlpha() return self._a end
local function Plain(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|H.-|h", ""):gsub("|h", ""):gsub("|T.-|t", "##"):gsub("||", "|")) end
local function CharW(sz) return sz * 0.5 end
local function U8(s) local _, n = s:gsub("[^\128-\191]", ""); return n end
local function Wrap(f, w)
  local out, cw = 0, CharW(f._size or 12)
  for line in (Plain(f._text) .. "\n"):gmatch("(.-)\n") do
    local n = U8(line)
    out = out + ((w and w > 0 and f._wrap ~= false) and math.max(1, math.ceil(n * cw / w)) or 1)
  end
  return out
end
local function Rect(f, seen)
  if f._root then return 0, 0, f._w, f._h end
  seen = (seen or 0) + 1
  if seen > 60 then return 0, 0, f._w, f._h end
  local L, R, T, B, CX, CY
  local w, h = f._w, f._h
  for p, q in pairs(f._pts) do
    local x0, y0, rw, rh = Rect(q[1], seen)
    local px, py = PARTS[q[2]], PARTS[p]
    local x, y = x0 + rw * px[1] + q[3], y0 + rh * px[2] - q[4]
    if py[1] == 0 then L = x elseif py[1] == 1 then R = x else CX = x end
    if py[2] == 0 then T = y elseif py[2] == 1 then B = y else CY = y end
  end
  if L and R then w = R - L end
  if T and B then h = B - T end
  if f._k == "FontString" then
    local max = 0; for line in (Plain(f._text) .. "\n"):gmatch("(.-)\n") do max = math.max(max, U8(line)) end
    if not (w > 0) then w = max * CharW(f._size or 12) end
    if not (h > 0) then h = Wrap(f, w) * ((f._size or 12) * 1.2 + (f._sp or 0)) end
  end
  local x = L or (R and R - w) or (CX and CX - w / 2) or 0
  local y = T or (B and B - h) or (CY and CY - h / 2) or 0
  if not next(f._pts) and f._p and f._k ~= "FontString" then
    if f._scrollIn then local a, b = Rect(f._scrollIn, seen); x, y = a, b - (f._scrollIn._at or 0) else x, y = -5000, -5000 end
  end
  return x, y, w, h
end
G.Rect = Rect
function W:GetWidth() local _, _, w = Rect(self); return w end
function W:GetHeight() local _, _, _, h = Rect(self); return h end
function W:GetSize() local _, _, w, h = Rect(self); return w, h end
function W:GetRect() local x, y, w, h = Rect(self); return x, 768 - y - h, w, h end
function W:GetCenter() local x, y, w, h = Rect(self); return x + w / 2, 768 - y - h / 2 end
function W:GetLeft() return (Rect(self)) end
function W:GetRight() local x, _, w = Rect(self); return x + w end
function W:GetTop() local _, y = Rect(self); return 768 - y end
function W:GetBottom() local _, y, _, h = Rect(self); return 768 - y - h end
function W:GetChildren() return unpack(self._ch) end
function W:GetRegions() return unpack(self._rg) end
function W:CreateTexture(n, layer, _, sub) local t = New("Texture", n, self, self._env); t._layer, t._sub = layer or "ARTWORK", sub or 0; return t end
function W:CreateFontString(n, layer, font) local t = New("FontString", n, self, self._env); t._layer, t._sub = layer or "ARTWORK", 0; t:SetFontObject(font or "GameFontNormal"); t._text = ""; return t end
function W:SetFontObject(o) local d = FONT[type(o) == "table" and o._n or o] or FONT.GameFontNormal; self._size = d[1]; self._col = { d[2], d[3], d[4], 1 } end
function W:SetFont(_, size) self._size = size end
function W:GetFont() return "Fonts\\FRIZQT__.TTF", self._size or 12, "" end
function W:SetText(s, r, g, b) if self._k == "Button" and self._fs then self._fs:SetText(s); return end self._text = s ~= nil and tostring(s) or ""; if self._k == "EditBox" then Fire(self, "OnTextChanged", false) end end
function W:GetText() if self._k == "Button" and self._fs then return self._fs._text end return self._text or "" end
function W:SetFormattedText(f, ...) self:SetText(f:format(...)) end
function W:GetStringHeight() local w = self._w; if self._pts.LEFT or self._pts.TOPLEFT then w = select(3, Rect(self)) end; return Wrap(self, w) * ((self._size or 12) * 1.2 + (self._sp or 0)) end
function W:GetStringWidth() local m = 0; for l in (Plain(self._text) .. "\n"):gmatch("(.-)\n") do m = math.max(m, U8(l)) end return m * CharW(self._size or 12) end
function W:GetUnboundedStringWidth() return W.GetStringWidth(self) end
function W:SetSpacing(s) self._sp = s end
function W:SetJustifyH(j) self._jh = j end
function W:SetJustifyV(j) self._jv = j end
function W:SetWordWrap(v) self._wrap = v and true or false end
function W:SetTextColor(r, g, b, a) self._col = { r, g, b, a or 1 } end
function W:SetColorTexture(r, g, b, a) self._fill = { r, g, b, a or 1 }; self._tex = nil end
function W:SetTexture(t) self._tex = t; if type(t) == "string" and t:lower():find("white8x8") then self._fill = self._fill or { 1, 1, 1, 1 } else self._fill = nil end return true end
function W:GetTexture() return self._tex end
function W:SetVertexColor(r, g, b, a) self._fill = self._tex and tostring(self._tex):lower():find("white8x8") and { r, g, b, a or 1 } or self._fill; self._vc = { r, g, b, a or 1 } end
function W:SetGradient(_, a, b) self._grad = { a, b } end
function W:SetBackdrop(b) self._bd = b end
function W:SetBackdropColor(r, g, b, a) self._bdc = { r, g, b, a or 1 } end
function W:SetBackdropBorderColor(r, g, b, a) self._bde = { r, g, b, a or 1 } end
function W:SetScrollChild(c) self._child = c; c._scrollIn = self end
function W:GetScrollChild() return self._child end
function W:SetVerticalScroll(v) self._at = v; Fire(self, "OnVerticalScroll", v) end
function W:GetVerticalScroll() return self._at or 0 end
function W:GetVerticalScrollRange() return math.max(0, (self._child and self._child:GetHeight() or 0) - self:GetHeight()) end
function W:SetChecked(v) self._on = v and true or false end
function W:GetChecked() return self._on or false end
function W:Enable() self._dis = nil; Fire(self, "OnEnable") end
function W:Disable() self._dis = true; Fire(self, "OnDisable") end
function W:SetEnabled(v) if v then self:Enable() else self:Disable() end end
function W:IsEnabled() return not self._dis end
function W:Click(b) Fire(self, "OnClick", b or "LeftButton") end
function W:HasFocus() return self._focus or false end
function W:SetFocus() self._focus = true; Fire(self, "OnEditFocusGained") end
function W:ClearFocus() self._focus = nil; Fire(self, "OnEditFocusLost") end
function W:IsProtected() return false end
function W:IsForbidden() return false end
function W:IsMouseOver() return false end
function W:SetValue(v) self._val = v; Fire(self, "OnValueChanged", v) end
function W:GetValue() return self._val or 0 end
function W:SetAttribute(k, v) self._at_ = self._at_ or {}; self._at_[k] = v end
function W:GetAttribute(k) return self._at_ and self._at_[k] end
function W:GetID() return self._id or 0 end
function W:AddMessage(t) local c = self._env.__chat; c[#c + 1] = tostring(t) end
function W:NumLines() return self._nl or 0 end
function W:GetItem() end
function W:GetFontString() return self._fs end
function W:GetNormalTexture() return self._nt end
function W:GetPushedTexture() end
function W:GetHighlightTexture() end
function W:GetDisabledTexture() end
function W:GetCheckedTexture() return self._ct end
function W:GetDisabledCheckedTexture() end
function W:GetThumbTexture() end
function W:SetOwner() end
function W:GetUnit() end
W.raw = NOOP
W.raw = nil

-- one player -----------------------------------------------------------------
local BASE = {}
for _, k in ipairs({ "string", "table", "math", "coroutine", "pairs", "ipairs", "next", "type", "tostring", "tonumber", "select", "unpack", "pcall", "xpcall", "error", "assert", "setmetatable", "getmetatable", "rawget", "rawset", "rawequal", "loadstring" }) do BASE[k] = real[k] end
BASE.strsplit = function(sep, s) local o = {}; for p in (s .. sep):gmatch("(.-)%" .. sep) do o[#o + 1] = p end return unpack(o) end
BASE.strtrim = function(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
BASE.tinsert, BASE.tremove, BASE.format, BASE.strlower, BASE.strupper, BASE.strfind, BASE.strmatch, BASE.gsub, BASE.floor, BASE.max, BASE.min = table.insert, table.remove, string.format, string.lower, string.upper, string.find, string.match, string.gsub, math.floor, math.max, math.min
BASE.wipe = function(t) for k in pairs(t) do t[k] = nil end return t end
BASE.CopyTable = function(t) local o = {}; for k, v in pairs(t) do o[k] = type(v) == "table" and BASE.CopyTable(v) or v end return o end
BASE.bit = { band = function(a, b) local r, p = 0, 1; while a > 0 and b > 0 do if a % 2 == 1 and b % 2 == 1 then r = r + p end; a, b, p = math.floor(a / 2), math.floor(b / 2), p * 2 end return r end }
BASE.RAID_CLASS_COLORS = { WARRIOR = { r = .78, g = .61, b = .43 }, PRIEST = { r = 1, g = 1, b = 1 }, DRUID = { r = 1, g = .49, b = .04 }, MAGE = { r = .25, g = .78, b = .92 }, ROGUE = { r = 1, g = .96, b = .41 }, HUNTER = { r = .67, g = .83, b = .45 }, WARLOCK = { r = .53, g = .53, b = .93 }, PALADIN = { r = .96, g = .55, b = .73 } }
BASE.ITEM_QUALITY_COLORS = { [0] = { hex = "|cff9d9d9d" }, { hex = "|cffffffff" }, { hex = "|cff1eff00" }, { hex = "|cff0070dd" }, { hex = "|cffa335ee" } }
BASE.STANDARD_TEXT_FONT = "f"
BASE.BackdropTemplateMixin = {}
BASE.CreateColor = function(r, g, b, a) return { r, g, b, a } end
BASE.SOUNDKIT = setmetatable({}, { __index = function() return 1 end })
BASE.PlaySound, BASE.PlaySoundFile = NOOP, NOOP
BASE.ERR_GUILD_LEAVE_S, BASE.ERR_GUILD_JOIN_S, BASE.ERR_GUILD_REMOVE_SS = "%s has left the guild.", "%s has joined the guild.", "%s has been kicked out of the guild by %s."
BASE.ERR_CHAT_PLAYER_NOT_FOUND_S, BASE.ERR_FRIEND_OFFLINE_S = "No player named '%s' is currently playing.", "%s has gone offline."
BASE.LE_PARTY_CATEGORY_HOME = 1
BASE.GetBuildInfo = function() return "1.60.1", "60001", "Dec 1 2026", 16001 end
BASE.GetTime = function() return G.now end
BASE.time = function(t) if t then return os.time(t) end return math.floor(G.base + G.now) end
BASE.GetServerTime = BASE.time
BASE.date = function(f, t) return os.date(f or "%c", math.floor(t or (G.base + G.now))) end
BASE.debugprofilestop = function() return os.clock() * 1000 end
BASE.debugstack = function() return debug and debug.traceback and debug.traceback() or "" end
BASE.InCombatLockdown = function() return G.combat or false end
BASE.CLASS_ICON_TCOORDS = {}
BASE.GetRealmName = function() return "Forever" end
BASE.GetLocale = function() return "enUS" end
for _, k in ipairs({ "IsInRaid", "IsInInstance", "IsFlying", "UnitOnTaxi", "IsMounted", "IsSwimming", "UnitExists", "UnitIsUnit", "UnitIsPlayer", "UnitIsDeadOrGhost", "IsShiftKeyDown", "IsControlKeyDown", "CanInspect", "UnitAffectingCombat", "IsAltKeyDown", "IsInGroup" }) do BASE[k] = function() return false end end
for _, k in ipairs({ "GetNumGroupMembers", "GetNumSkillLines", "GetMoney", "GetNumSavedInstances", "GetNumGuildEvents", "GetPVPLifetimeStats", "GetScreenWidth", "GetProfessions", "GetNumQuestLogEntries" }) do BASE[k] = function() return 0 end end
for _, k in ipairs({ "GetInventoryItemID", "GetGuildRosterMOTD" }) do BASE[k] = NOOP end
BASE.UnitStat = function() return 50, 50, 0, 0 end
BASE.GetCursorPosition = function() return 0, 0 end
BASE.GetScreenWidth, BASE.GetScreenHeight = function() return 1366 end, function() return 768 end

local OnMessage
function G.Player(p)                       -- p: a roster row { name, rank, rankIndex, level, class, ... }
  local env = setmetatable({}, { __index = BASE })
  env._G, env.__events, env.__chat = env, {}, {}
  local me = { env = env, row = p, online = true, tokens = 10, at = G.now, out = 0, got = 0, gotBytes = 0, refused = 0, byKind = {} }
  local first, family = p.name:match("^(%S+)%s*(.*)$")
  env.UIParent = New("Frame", "UIParent", nil, env); env.UIParent._root = true; env.UIParent._w, env.UIParent._h = 1366, 768
  for f in pairs(FONT) do env[f] = setmetatable({ _n = f, _k = "Font", _size = FONT[f][1] }, meta) end
  for _, n in ipairs({ "DEFAULT_CHAT_FRAME", "GameTooltip", "ItemRefTooltip", "Minimap", "WorldFrame", "ChatFrame1" }) do env[n] = New("Frame", n, env.UIParent, env) end
  env.UISpecialFrames, env.StaticPopupDialogs, env.SlashCmdList = {}, {}, {}
  env.StaticPopup_Show = function(n) env.__popup = n end
  env.StaticPopup_Hide = NOOP
  env.CreateFrame = function(kind, name, parent, template)
    local f = New(kind, name, parent, env)
    if type(template) == "string" then
      if template:find("UIPanelButton") then f.Left, f.Middle, f.Right = f:CreateTexture(), f:CreateTexture(), f:CreateTexture(); f._fs = f:CreateFontString(nil, "OVERLAY", "GameFontNormal"); f._fs:SetPoint("CENTER") end
      if template:find("CheckButton") then f._ct = f:CreateTexture(nil, "OVERLAY"); f._ct._check = true end
      if template:find("CloseButton") then f:SetSize(28, 28); f._close = true end
      if template:find("ScrollFrame") then f.ScrollBar = New("Slider", nil, f, env); f._scroll = true end
    end
    if name then env[name] = f end
    for _, h in ipairs(env.__cfhooks or {}) do pcall(h, kind, name, parent, template) end
    return f
  end
  env.hooksecurefunc = function(a, b, c)
    if type(a) == "table" then local o = a[b]; if not o then return end; a[b] = function(...) local r = { o(...) }; c(...); return unpack(r) end
    elseif a == "CreateFrame" then env.__cfhooks = env.__cfhooks or {}; table.insert(env.__cfhooks, b)
    else local o = env[a]; env[a] = function(...) local r = o and { o(...) } or {}; b(...); return unpack(r) end end
  end
  env.C_Timer = {
    After = function(s, fn) G.After(s, fn, me) end,
    NewTimer = function(s, fn) local t = { at = G.now + math.max(s, .001), fn = fn, who = me }; Push(t); t.Cancel = function() t.dead = true end; return t end,
    NewTicker = function(s, fn, n) local h = {}; local function Go() if h.dead then return end; fn(); if n then n = n - 1; if n <= 0 then return end end; G.After(s, Go, me) end; h.Cancel = function() h.dead = true end; G.After(s, Go, me); return h end,
  }
  env.geterrorhandler = function() return env.__handler or function(m) end end
  env.seterrorhandler = function(h) env.__handler = h end
  env.UnitName = function(u) if u == "player" then return first, family ~= "" and family or nil end end
  env.UnitGUID = function(u) if u == "player" then return p.guid end end
  env.UnitLevel = function() return p.level end
  env.UnitClass = function() return p.class:sub(1, 1) .. p.class:sub(2):lower(), p.class end
  env.UnitRace = function() return "Night Elf", "NightElf" end
  me.gear = {}                             -- slot -> item number, what they're wearing
  env.GetInventoryItemLink = function(u, slot) local id = me.gear[slot]; if id then return "|cffffffff|Hitem:" .. id .. "::::::::|h[Item " .. id .. "]|h|r" end end
  env.UnitSex = function() return 2 end
  env.UnitFactionGroup = function() return "Alliance", "Alliance" end
  env.IsInGuild = function() return true end
  env.GetGuildInfo = function() return "Last Watch", p.rank, p.rankIndex end
  env.GetNumGuildMembers = function() return #G.roster, 0, 0 end
  env.GetGuildRosterInfo = function(i) local r = G.roster[i]; if not r then return end
    return r.name, r.rank, r.rankIndex, r.level, r.class:sub(1, 1) .. r.class:sub(2):lower(), r.zone, r.note or "", p.rankIndex <= 1 and (r.onote or "") or "", r.online and true or false, 0, r.class, 0, 0, false, false, 0, r.guid end
  env.GetGuildRosterLastOnline = function(i) local r = G.roster[i]; if r.online then return nil end; return 0, 0, r.days or 1, 0 end
  env.C_GuildInfo = { GuildRoster = NOOP, CanViewOfficerNote = function() return p.rankIndex <= 1 end }
  env.C_AddOns = { GetAddOnMetadata = function(a, f) if a == "LastWatch-Guild" then return me.meta and me.meta[f] end end, IsAddOnLoaded = function(a) return a == "LastWatch-Guild" end }
  env.C_ChatInfo = { RegisterAddonMessagePrefix = function() return 0 end, SendChatMessage = NOOP,
    SendAddonMessage = function(prefix, text, channel, target) return OnMessage(me, prefix, text, channel, target) end }
  env.C_Item = { GetItemInfo = function(id) id = tonumber(id) or tonumber(tostring(id):match("item:(%d+)")); if id then return "Item of Testing " .. id % 97, nil, 2 + id % 3, 20 end end }
  env.C_Map = { GetBestMapForUnit = function() end }
  env.ReloadUI = function() me.reloads = (me.reloads or 0) + 1 end
  G.players[#G.players + 1] = me
  byName[p.name] = me
  p.online = true
  return me
end
function G.Event(me, ev, ...)
  local l = {}
  for f in pairs(me.env.__events[ev] or {}) do l[#l + 1] = f end
  for _, f in ipairs(l) do G.cur = me; if f._s.OnEvent then Run(me, f._s.OnEvent, f, ev, ...) end end
end

-- the game's limit: ten messages at once, then one a second, for each player
G.BURST, G.RATE = 10, 1
OnMessage = function(me, prefix, text, channel, target)
  if #text > 255 then error("message over 255 bytes: " .. #text) end
  me.tokens = math.min(G.BURST, me.tokens + (G.now - me.at) * G.RATE); me.at = G.now
  if me.tokens < 1 then me.refused = me.refused + 1; return 3 end
  me.tokens = me.tokens - 1
  me.out = me.out + 1
  local kind = text:sub(1, 1)
  local s = G.stats[kind] or { n = 0, bytes = 0, del = 0 }; G.stats[kind] = s
  s.n, s.bytes = s.n + 1, s.bytes + #text
  me.byKind[kind] = (me.byKind[kind] or 0) + 1
  local function Give(to)
    if not to or not to.online then return end
    s.del = s.del + 1; to.got = to.got + 1; to.gotBytes = to.gotBytes + #text
    if to.light then to.light(text, channel, me.row.name) else G.Event(to, "CHAT_MSG_ADDON", prefix, text, channel, me.row.name .. "-Forever") end
  end
  if channel == "GUILD" or (channel == "OFFICER") then
    G.After(.1, function() for _, to in ipairs(G.players) do if channel == "GUILD" or to.row.rankIndex <= 3 then Give(to) end end end)
  elseif channel == "WHISPER" then
    local to = byName[(target:gsub("%-.*", ""))]
    G.After(.1, function() Give(to) end)
  end
  return 0
end

-- load an add-on folder into a player. The files are compiled once and shared.
function G.Load(me, dir, read, saved)
  local set = G.chunks[dir]
  if not set then
    set = { files = {}, meta = {} }
    for line in read(dir .. "/LastWatch-Guild.toc"):gmatch("[^\r\n]+") do
      local k, v = line:match("^## ([%w]+): (.*)$")
      if k then set.meta[k] = v
      elseif line:match("%.lua$") then set.files[#set.files + 1] = { line, assert(loadstring(read(dir .. "/" .. line), "@Interface/AddOns/LastWatch-Guild/" .. line)) } end
    end
    G.chunks[dir] = set
  end
  me.meta, me.ns = set.meta, {}
  for k, v in pairs(saved or {}) do me.env[k] = v end
  for _, f in ipairs(set.files) do
    G.cur = me; setfenv(f[2], me.env)
    local ok, err = xpcall(function() f[2]("LastWatch-Guild", me.ns) end, function(e) return tostring(e) .. "\n" .. debug.traceback() end)
    if not ok then G.Fail(me, "loading " .. f[1] .. ": " .. err) end
  end
  G.Event(me, "ADDON_LOADED", "LastWatch-Guild")
  G.Event(me, "PLAYER_LOGIN")
  G.Event(me, "PLAYER_ENTERING_WORLD")
end
function G.RosterChanged() for _, me in ipairs(G.players) do if me.online and not me.light then G.Event(me, "GUILD_ROSTER_UPDATE") end end end

-- a picture: every visible thing in a window, in drawing order
function G.Draw(root)
  local out, LAYER = {}, { BACKGROUND = 1, BORDER = 2, ARTWORK = 3, OVERLAY = 4 }
  local ST = { BACKGROUND = 0, LOW = 1, MEDIUM = 2, HIGH = 3, DIALOG = 4, FULLSCREEN = 5, FULLSCREEN_DIALOG = 6, TOOLTIP = 7 }
  local n = 0
  local function Emit(f, t, clip, alpha)
    n = n + 1
    local x, y, w, h = Rect(f); t.x, t.y, t.w, t.h, t.a = x, y, w, h, alpha
    t.z = ST[f:GetFrameStrata()] * 1e7 + ((f._k == "Texture" or f._k == "FontString") and f._p._lvl or f._lvl) * 1e4 + (LAYER[f._layer or "BACKGROUND"] or 0) * 1e3 + (f._sub or 0) + (f._k == "FontString" and 500 or 0)
    t.n = n; t.clip = clip; out[#out + 1] = t
  end
  local function Go(f, clip, alpha)
    if not f._shown then return end
    alpha = alpha * (f._a or 1); if alpha <= 0 then return end
    if f._bd and not f.__dvSkin then Emit(f, { t = "box", bg = f._bdc, edge = f._bde }, clip, alpha) end
    if f._close and not f.__dvSkin then Emit(f, { t = "x" }, clip, alpha) end
    if f._scroll then local x, y, w, h = Rect(f); clip = { x, y, w, h } end
    for _, r in ipairs(f._rg) do
      if r._shown and (r._a or 1) > 0 and r._layer ~= "HIGHLIGHT" then
        if r._k == "FontString" then if r._text ~= "" then Emit(r, { t = "text", s = r._text, size = r._size or 12, col = r._col, al = (r._pts.LEFT or r._pts.TOPLEFT or r._pts.BOTTOMLEFT) and "LEFT" or (r._pts.RIGHT or r._pts.TOPRIGHT) and "RIGHT" or "CENTER", jh = r._w > 0 and r._jh or nil, jv = r._jv, wrap = r._wrap, sp = r._sp, fixed = (r._w > 0 or (r._pts.LEFT or r._pts.TOPLEFT) and (r._pts.RIGHT or r._pts.TOPRIGHT or r._pts.BOTTOMRIGHT)) and true or false }, clip, alpha) end
        elseif r._check then if f._on then Emit(r, { t = "tex", fill = { 1, .82, .36, 1 } }, clip, alpha) end
        elseif r._fill then Emit(r, { t = "tex", fill = r._fill, grad = r._grad }, clip, alpha)
        elseif r._tex then Emit(r, { t = "img", tex = tostring(r._tex) }, clip, alpha) end
      end
    end
    if f._k == "EditBox" and f._text and f._text ~= "" then Emit(f, { t = "text", s = f._text, size = f._size or 12, col = { 1, 1, 1, 1 }, jh = "LEFT", fixed = true, pad = 10 }, clip, alpha) end
    for _, c in ipairs(f._ch) do Go(c, clip, alpha) end
  end
  Go(root, nil, 1)
  table.sort(out, function(a, b) if a.z ~= b.z then return a.z < b.z end return a.n < b.n end)
  return out
end
return G
