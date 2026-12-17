-- Invite on request: when someone whispers you "inv", "invite" or "join", a box pops up with a sound
-- and three buttons: Invite to group, Invite to guild, Not now. "Invite" in the world often means a
-- dungeon group, so you pick. The game only allows invites from a real click.
local _, ns = ...
local I = {}
ns.Invite = I

local WORDS = { "inv", "invite", "ginv", "ginvite", "join", "invit" }
local queue, asked = {}, {}

local function Wants(text)
  local t = " " .. tostring(text or ""):lower():gsub("[^%a ]", " ") .. " "
  for _, w in ipairs(WORDS) do
    if t:find(" " .. w .. " ", 1, true) then return true end
  end
  return false
end

local function CanGuildInvite_()
  if not IsInGuild() then return false end
  if CanGuildInvite then return CanGuildInvite() and true or false end
  return ns.IsOfficer and ns.IsOfficer() or false
end

-- Already in Last Watch?
local function InGuild(name)
  if not GetNumGuildMembers then return false end
  local short = Ambiguate(name, "none"):lower()
  for i = 1, GetNumGuildMembers() do
    local n = GetGuildRosterInfo(i)
    if n and Ambiguate(n, "none"):lower() == short then return true end
  end
  return false
end

local function Ding()
  if PlaySound then
    local kit = SOUNDKIT and (SOUNDKIT.READY_CHECK or SOUNDKIT.RAID_WARNING)
    pcall(PlaySound, kit or 8960, "Master")
  end
  if FlashClientIcon then pcall(FlashClientIcon) end
end

local ShowNext

-- After a guild invite, watch the game's reply. If the game says nothing (some clients block add-on
-- invites without an error), put "/ginvite Name" in the chat box so one press of Enter sends it.
local watch
local function Fmt(g, name) return (type(g) == "string" and g:find("%%s")) and g:format(name) or nil end
-- 1.13.4: Dave doesn't want /ginvite typed into his chat box. The button invites them itself; if the game
-- doesn't go along, chat says so plainly and the Debug report has every step.
local function Fallback(name, why)
  ns.Log("invite", "guild invite to " .. name .. " didn't go through: " .. why)
  ns.Print("The guild invite to " .. name .. " didn't go through (" .. why .. "). Send me the Debug report and I'll fix it.")
end
local function Watch(name)
  watch = { name = name, until_ = GetTime() + 4 }
  local ok = { Fmt(ERR_GUILD_INVITE_S, name) }
  local bad = { Fmt(ERR_GUILD_PLAYER_NOT_FOUND_S, name), Fmt(ERR_ALREADY_IN_GUILD_S, name), Fmt(ERR_ALREADY_INVITED_TO_GUILD_S, name),
                Fmt(ERR_GUILD_DECLINE_S, name), ERR_GUILD_PERMISSIONS, ERR_GUILD_NOT_ALLIED, ERR_GUILD_PLAYER_NOT_IN_GUILD }
  watch.ok, watch.bad = ok, bad
  C_Timer.After(4, function()
    if watch and watch.name == name then watch = nil; Fallback(name, "the game didn't answer") end
  end)
end
-- 1.13.3: while waiting on an invite, log every line the game says and every red error, so the
-- report always shows the game's answer, whatever wording Forever uses.
ns.On("UI_ERROR_MESSAGE", function(_, text)
  if watch and text then ns.Log("invite", "game error while inviting " .. watch.name .. ": " .. tostring(text)); ns.Print("The game said: " .. tostring(text)) end
end)
ns.On("CHAT_MSG_SYSTEM", function(text)
  if not watch or not text then return end
  ns.Log("invite", "game said while inviting " .. watch.name .. ": " .. tostring(text))
  for _, m in ipairs(watch.ok) do if m and text == m then
    ns.Log("invite", "guild invite confirmed: " .. text); ns.Print(watch.name .. " got your guild invite."); watch = nil; return
  end end
  for _, m in pairs(watch.bad) do if m and text == m then
    ns.Log("invite", "guild invite refused: " .. text); ns.Print("Guild invite: " .. text); watch = nil; return
  end end
  -- Any other line that names them counts as the game's answer (wording differs between clients).
  local first = watch.name:match("^[^%s%-]+") or watch.name
  if text:lower():find(first:lower(), 1, true) then
    ns.Print("Guild invite: " .. text); watch = nil
  end
end)
ns.On("ADDON_ACTION_BLOCKED", function(addon, fn)
  ns.Log("invite", "game blocked an add-on action: " .. tostring(addon) .. " " .. tostring(fn))
  if watch and (addon == "LastWatch-Guild" or tostring(fn or ""):find("Invite")) then
    local name = watch.name; watch = nil; Fallback(name, "the game blocked it")
  end
end)
ns.On("ADDON_ACTION_FORBIDDEN", function(addon, fn)
  ns.Log("invite", "game forbade an add-on action: " .. tostring(addon) .. " " .. tostring(fn))
  if watch and (addon == "LastWatch-Guild" or tostring(fn or ""):find("Invite")) then
    local name = watch.name; watch = nil; Fallback(name, "the game blocked it")
  end
end)

-- 1.13.6: the button runs a real macro, "LW Invite", that the add-on rewrites for each person.
-- The game quietly drops an invite whose text came straight from an add-on (the button's macrotext),
-- but trusts a saved macro the same as one you typed: Dave's typed /ginvite worked, the button didn't.
local MACRO = "LW Invite"
local function PrepMacro(name)
  if InCombatLockdown() or not (GetMacroIndexByName and CreateMacro and EditMacro) then return false end
  local body = "/ginvite " .. name
  local ok, idx = pcall(GetMacroIndexByName, MACRO)
  idx = ok and idx or 0
  if idx and idx > 0 then
    local eok, err = pcall(EditMacro, idx, MACRO, 134400, body)
    if not eok then ns.Log("invite", "couldn't update the LW Invite macro: " .. tostring(err)); return false end
  else
    local acct, char = GetNumMacros()
    local perChar = (acct or 0) >= 120
    if perChar and (char or 0) >= 30 then
      ns.Log("invite", "no free macro slot for LW Invite (account and character macros are full)")
      return false
    end
    local cok, res = pcall(CreateMacro, MACRO, 134400, body, perChar or nil)
    if not cok or not res or res == 0 then ns.Log("invite", "couldn't make the LW Invite macro: " .. tostring(res)); return false end
    ns.Log("invite", "made the LW Invite macro (" .. (perChar and "character" or "general") .. " macros)")
  end
  return true
end

local function Box()
  local U = ns.UI
  if I.box then return I.box end
  local f = CreateFrame("Frame", "LastWatchInviteAsk", UIParent, U.BT)
  f:SetSize(420, 132); f:SetPoint("TOP", 0, -260); f:SetFrameStrata("DIALOG")
  U.Skin(f, U.NAVY, U.GOLDC, 14)
  f:SetMovable(true); f:EnableMouse(true); f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", f.StartMoving); f:SetScript("OnDragStop", f.StopMovingOrSizing)
  f.head = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
  f.head:SetPoint("TOP", 0, -14)
  f.head:SetTextColor(U.GOLDC[1], U.GOLDC[2], U.GOLDC[3])
  f.msg = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  f.msg:SetPoint("TOP", 0, -42); f.msg:SetWidth(390); f.msg:SetJustifyH("CENTER")
  local function Send(kind, fn)
    -- Same-realm names go without the realm part: some clients won't find "Name-Realm".
    local who = f.who
    local name = who and ((Ambiguate and Ambiguate(who, "none")) or who)
    -- 1.9.4: the invite goes first, straight from the click, before anything else can get in its way.
    local ok, err = false, "no name"
    if name and fn then ok, err = pcall(fn, name) end
    f:Hide()
    if not name then ns.Print("couldn't read who asked, so no invite was sent."); ShowNext(); return end
    ns.Log("invite", (ok and ("sent " .. kind .. " invite to ") or ("FAILED " .. kind .. " invite to ")) .. tostring(name) .. (ok and "" or (" (" .. tostring(err) .. ")")))
    if kind == "group" then
      if ok then ns.Print("Group invite sent to " .. tostring(name) .. ".")
      else ns.Print("The group invite to " .. tostring(name) .. " didn't work: " .. tostring(err)) end
    elseif ok then
      ns.Print("Guild invite sent to " .. tostring(name) .. "... waiting for the game to confirm.")
      pcall(function()
        ns.Log("invite", "guild invite: can invite=" .. tostring(CanGuildInvite and CanGuildInvite()) .. ", using " .. ((C_GuildInfo and C_GuildInfo.Invite) and "C_GuildInfo.Invite" or "GuildInvite"))
      end)
      local wok, werr = pcall(Watch, name)
      if not wok then
        ns.LogError("invite watch", werr)
        C_Timer.After(4, function() Fallback(name, "couldn't check the game's answer") end)
      end
    else
      Fallback(name, tostring(err))
    end
    ShowNext()
  end
  f.group = U.Button(f, "Invite to group", 128, function()
    Send("group", (C_PartyInfo and C_PartyInfo.InviteUnit) or InviteUnit)
  end)
  f.group:SetPoint("BOTTOMLEFT", 16, 16)
  f.group.tip = "Invites them to your party, for a dungeon or questing."
  -- 1.12.7: the guild invite is a secure button that runs "/ginvite Name" for you, exactly as if you typed
  -- it. The game no longer lets add-ons call the invite directly, and a plain button's click could vanish.
  local yes = CreateFrame("Button", "LastWatchGuildInviteButton", f, "SecureActionButtonTemplate" .. (U.BT and ("," .. U.BT) or ""))
  yes:SetSize(128, 26)
  U.Skin(yes, U.PANEL, U.GOLDC, 12)
  yes.label = yes:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  yes.label:SetPoint("CENTER"); yes.label:SetText("Invite to guild")
  local hl = yes:CreateTexture(nil, "HIGHLIGHT")
  hl:SetColorTexture(U.GOLDC[1], U.GOLDC[2], U.GOLDC[3], 0.15)
  hl:SetPoint("TOPLEFT", 3, -3); hl:SetPoint("BOTTOMRIGHT", -3, 3)
  -- Same rule as Tendwell's buttons: with "cast on key down" on (the default), secure buttons act on the press.
  yes:RegisterForClicks((GetCVarBool and GetCVarBool("ActionButtonUseKeyDown")) and "LeftButtonDown" or "LeftButtonUp")
  yes:SetAttribute("type", "macro")
  yes:SetScript("PreClick", function(self)
    local m = self:GetAttribute("macro")
    local body = m and GetMacroBody and GetMacroBody(m)
    ns.Log("invite", "Invite to guild clicked for " .. tostring(f.who) .. " (" .. (m and ("macro " .. tostring(m) .. ": " .. tostring(body)) or ("text: " .. tostring(self:GetAttribute("macrotext")))) .. ")")
  end)
  -- 1.13.3: log the raw mouse press, so the report shows whether your click reached the button at all.
  -- If the button's own click never runs, put /ginvite in the chat box so one Enter sends it.
  yes:HookScript("OnMouseDown", function(self, button)
    ns.Log("invite", "mouse down on Invite to guild (" .. tostring(button) .. ", enabled " .. tostring(self:IsEnabled()) .. ")")
    self.lwFired = false
  end)
  yes:HookScript("OnMouseUp", function(self, button)
    ns.Log("invite", "mouse up on Invite to guild (" .. tostring(button) .. ")")
    local who = f.who
    C_Timer.After(1.5, function()
      if self.lwFired == false and who then
        self.lwFired = nil
        local name = (Ambiguate and Ambiguate(who, "none")) or who
        ns.Log("invite", "the button's click never ran for " .. name)
        Fallback(name, "the button didn't fire")
        if not InCombatLockdown() then f:Hide() end
        ShowNext()
      end
    end)
  end)
  yes:SetScript("PostClick", function(self, button, down)
    self.lwFired = true
    ns.Log("invite", "Invite to guild ran (" .. tostring(button) .. (down and ", on press" or ", on release") .. ")")
    if self.lwDone == f.who then return end   -- act once per person
    self.lwDone = f.who
    local name = f.who and ((Ambiguate and Ambiguate(f.who, "none")) or f.who)
    if not name then return end
    if PlaySound and SOUNDKIT then pcall(PlaySound, SOUNDKIT.IG_MAINMENU_OPTION) end
    ns.Print("Guild invite sent to " .. name .. "... waiting for the game to confirm.")
    local wok, werr = pcall(Watch, name)
    if not wok then ns.LogError("invite watch", werr) end
    if not InCombatLockdown() then f:Hide() end
    ShowNext()
  end)
  yes:SetScript("OnEnter", function(self) GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:SetText("Sends them a Last Watch guild invite.", 1, 1, 1, 1, true); GameTooltip:Show() end)
  yes:SetScript("OnLeave", function() GameTooltip:Hide() end)
  f.yes = yes
  f.yes:SetPoint("LEFT", f.group, "RIGHT", 8, 0)
  f.no = U.Button(f, "Not now", 110, function()
    if f.who then ns.Log("invite", "skipped invite for " .. f.who) end
    f:Hide(); ShowNext()
  end)
  f.no:SetPoint("LEFT", f.yes, "RIGHT", 8, 0)
  f.why = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  f.why:SetPoint("BOTTOM", 0, 2); f.why:SetWidth(390); f.why:SetJustifyH("CENTER")
  f.no.tip = "Closes this without inviting them."
  -- 1.13.5: a new frame starts out showing, so the first whisper after logging in got a blank box
  -- (no name, no invite behind the button) and ShowNext thought one was already up. Start hidden.
  f:Hide()
  I.box = f
  return f
end

ShowNext = function()
  if InCombatLockdown() then return end  -- try again when the fight ends
  local f = Box()
  if f:IsShown() then return end
  local nxt = table.remove(queue, 1)
  if not nxt then return end
  -- Guild invite only for people outside Last Watch, and only if your rank can invite.
  -- 1.12.6: the guild button is only grayed out when your rank can't invite. "Already a member" used to gray it
  -- out too, and that check was wrong for people who weren't in the guild, so it only shows as a note now:
  -- if they really are in, the game just says so.
  local member, rankOk = InGuild(nxt.name), CanGuildInvite_()
  local guildOk = rankOk
  if guildOk then f.yes:Enable(); f.yes:SetAlpha(1) else f.yes:Disable(); f.yes:SetAlpha(0.4) end
  f.why:SetText(not rankOk and "Your guild rank can't send guild invites. Ask Teren to turn it on."
    or (member and "Looks like they may already be in Last Watch." or ""))
  ns.Log("invite", "box for " .. nxt.name .. ": guild button " .. (guildOk and "on" or "off (rank can't invite)") .. (member and ", roster match found" or ""))
  f.who = nxt.name
  f.yes.lwDone = nil
  local invName = (Ambiguate and Ambiguate(nxt.name, "none")) or nxt.name
  if PrepMacro(invName) then
    f.yes:SetAttribute("macrotext", nil)
    f.yes:SetAttribute("macro", MACRO)
    ns.Log("invite", "Invite to guild will run the LW Invite macro: /ginvite " .. invName)
  else
    f.yes:SetAttribute("macro", nil)
    f.yes:SetAttribute("macrotext", "/ginvite " .. invName)
    ns.Log("invite", "Invite to guild falls back to the button's own text (no macro)")
  end
  f.head:SetText("Invite " .. ns.Short(nxt.name) .. "?")
  f.msg:SetText("|cffaaaaaaThey whispered:|r \"" .. ns.Clean(nxt.text):sub(1, 80) .. "\"")
  ns.UI.ShowPrompt(f)
  ns.Log("invite", "invite box shown for " .. nxt.name .. (f:IsShown() and "" or " (but it didn't appear)"))
  Ding()
end

ns.On("CHAT_MSG_WHISPER", function(text, sender)
  if sender and sender ~= "" then
    ns.Log("invite", "whisper from " .. sender .. (Wants(text) and " asks for an invite" or " (not an invite request)"))
  end
  if not sender or sender == "" or not Wants(text) then return end
  if asked[sender] and GetTime() - asked[sender] < 60 then return end  -- same person twice in a minute
  asked[sender] = GetTime()
  ns.Log("invite", sender .. " asked for an invite: " .. ns.Clean(text):sub(1, 80))
  for _, q in ipairs(queue) do if q.name == sender then return end end
  queue[#queue + 1] = { name = sender, text = text }
  ShowNext()
end)

ns.On("PLAYER_REGEN_ENABLED", function() if #queue > 0 then ShowNext() end end)

I.Wants = Wants
