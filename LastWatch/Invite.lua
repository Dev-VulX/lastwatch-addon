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
    local name = f.who
    f:Hide()
    if name and fn then
      local ok, err = pcall(fn, name)
      ns.Log("invite", (ok and ("sent " .. kind .. " invite to ") or ("FAILED " .. kind .. " invite to ")) .. name .. (ok and "" or (" (" .. tostring(err) .. ")")))
      if ok then ns.Print(kind .. " invite sent to " .. ns.Short(name) .. ".") end
    end
    ShowNext()
  end
  f.group = U.Button(f, "Invite to group", 128, function()
    Send("group", (C_PartyInfo and C_PartyInfo.InviteUnit) or InviteUnit)
  end)
  f.group:SetPoint("BOTTOMLEFT", 16, 16)
  f.group.tip = "Invites them to your party, for a dungeon or questing."
  f.yes = U.Button(f, "Invite to guild", 128, function()
    Send("guild", (C_GuildInfo and C_GuildInfo.Invite) or GuildInvite)
  end)
  f.yes:SetPoint("LEFT", f.group, "RIGHT", 8, 0)
  f.yes.tip = "Sends them a Last Watch guild invite."
  f.no = U.Button(f, "Not now", 110, function()
    if f.who then ns.Log("invite", "skipped invite for " .. f.who) end
    f:Hide(); ShowNext()
  end)
  f.no:SetPoint("LEFT", f.yes, "RIGHT", 8, 0)
  f.no.tip = "Closes this without inviting them."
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
  local guildOk = CanGuildInvite_() and not InGuild(nxt.name)
  if guildOk then f.yes:Enable(); f.yes:SetAlpha(1) else f.yes:Disable(); f.yes:SetAlpha(0.4) end
  f.who = nxt.name
  f.head:SetText("Invite " .. ns.Short(nxt.name) .. "?")
  f.msg:SetText("|cffaaaaaaThey whispered:|r \"" .. ns.Clean(nxt.text):sub(1, 80) .. "\"")
  ns.UI.ShowPrompt(f)
  Ding()
end

ns.On("CHAT_MSG_WHISPER", function(text, sender)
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
