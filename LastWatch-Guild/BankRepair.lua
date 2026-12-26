-- Last Watch: keep guild bank gold out of your own repairs. (1.30.0)
-- The game lets a Guild Leader repair with the guild's gold, and has no way to switch that off for that rank. This is that switch:
-- Guild life > Settings. It starts on for the Guild Leader, who asked for it, and off for everyone else. It only changes your own game.
--
-- The game's guild bank repair button is never touched. A cover sits on top of it and takes the click. Add-ons that repair for you
-- go through RepairAllItems, so that's stopped too when it asks for the guild's gold. Repairing with your own gold works as always.
--
-- BetterBags puts its own window in front of the vendor's, with its own two hammers (the one with a shield pays with the guild's gold).
-- That one is grayed the same way BetterBags grays a button itself, and its tooltip says why. (test22)
local _, ns = ...
local BR = {}
ns.BankRepair = BR

function BR.On()
  local v = ns.db.settings.noBankRepair
  if v == nil then return IsGuildLeader and IsGuildLeader() and true or false end
  return v and true or false
end
local function Stops() return ns.InGuild() and BR.On() end

local WHY = "Guild bank repairs are off for you"
local last
local function Refused(how)
  ns.Log("bankrepair", "stopped: " .. how)
  if last and GetTime() - last < 5 then return end
  last = GetTime()
  ns.Print("Not repaired with guild bank gold: you've switched that off. Your own gold still works. (Guild life > Settings)")
end

local cover, original
local function Cover()
  local b = MerchantGuildBankRepairButton
  if not b then return end
  if not cover then
    cover = CreateFrame("Button", nil, b)
    cover:SetAllPoints(b); cover:RegisterForClicks("AnyUp")
    local t = cover:CreateTexture(nil, "OVERLAY"); t:SetAllPoints(); t:SetColorTexture(0, 0, 0, 0.7)
    cover:SetScript("OnClick", function() Refused("the guild bank repair button") end)
    cover:SetScript("OnEnter", function(self)
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      GameTooltip:SetText(WHY, 1, 1, 1)
      GameTooltip:AddLine("Turn them back on under Guild life > Settings in the Last Watch window.", nil, nil, nil, true)
      GameTooltip:Show()
    end)
    cover:SetScript("OnLeave", function() GameTooltip:Hide() end)
  end
  cover:SetFrameLevel(b:GetFrameLevel() + 5)
  cover:SetShown(Stops())
end

-- BetterBags' vendor window, when it's there. Everything is asked for politely: if a BetterBags update moves things, the gold is still
-- stopped by RepairAllItems below, only the gray is missing, and the debugger says so.
local bags
local function BetterBags()
  if bags then return bags end
  if not LibStub then return nil end
  local ace = LibStub("AceAddon-3.0", true)
  local bb = ace and ace:GetAddon("BetterBags", true)
  local v = bb and bb:GetModule("NextVendor", true)
  local p = v and v.panel
  if not (p and p.guildRepairButton and p.SetHeaderButtonEnabled and p.UpdateHeader) then return nil end
  local update, repair, lines = p.UpdateHeader, p.RepairAll, p.RepairLines
  p.UpdateHeader = function(self, ...)
    update(self, ...)
    if Stops() then self:SetHeaderButtonEnabled(self.guildRepairButton, false) end
  end
  if repair then
    p.RepairAll = function(self, guild, ...)
      if guild and Stops() then return Refused("the guild repair button in BetterBags") end
      return repair(self, guild, ...)
    end
  end
  if lines then      -- its tooltip, on the button and in the bag button's menu
    p.RepairLines = function(self, guild, ...)
      if guild and Stops() then return { { WHY, 1, 1, 1 }, { "Turn them back on in Last Watch: Guild life > Settings.", 0.8, 0.8, 0.8 } } end
      return lines(self, guild, ...)
    end
  end
  local b = p.guildRepairButton
  if b.SetMotionScriptsWhileDisabled then b:SetMotionScriptsWhileDisabled(true) end      -- so the gray one still says why
  bags = p
  ns.Log("bankrepair", "found the BetterBags vendor window")
  return p
end
local function Gray()
  local p = BetterBags()
  if p and p.atMerchant then p:UpdateHeader() end
end

function BR.Sync()
  Cover()
  ns.Safe("BetterBags vendor", Gray)
  if original or not Stops() or type(RepairAllItems) ~= "function" then return end
  original = RepairAllItems
  RepairAllItems = function(guild, ...)
    if guild and guild ~= 0 and Stops() then return Refused("a repair with guild bank gold") end
    return original(guild, ...)
  end
end

function BR.SetOn(v)
  ns.db.settings.noBankRepair = v and true or false
  ns.Log("bankrepair", v and "switched off guild bank repairs" or "guild bank repairs allowed again")
  BR.Sync()
end

ns.On("MERCHANT_SHOW", function()
  BR.Sync()
  if Stops() then ns.Log("bankrepair", "at a vendor: guild bank repairs are off" .. (MerchantGuildBankRepairButton and "" or " (the game has no guild repair button here)")) end
end)
ns.OnReady(function() ns.After(5, BR.Sync) end)      -- before the first vendor, so other add-ons can't get there first

function BR.Status()
  return (BR.On() and "guild bank gold is off for your repairs" or "guild bank gold allowed") .. ", button " .. (MerchantGuildBankRepairButton and "found" or "not found")
    .. ", cover " .. (cover and (cover:IsShown() and "on" or "off") or "not made yet") .. ", BetterBags vendor window " .. (bags and "found" or "not found") .. ", other add-ons " .. (original and "watched" or "not watched")
end
