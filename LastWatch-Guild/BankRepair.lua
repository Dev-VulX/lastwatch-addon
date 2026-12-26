-- Last Watch: keep guild bank gold out of your own repairs. (1.30.0)
-- The game lets a Guild Leader repair with the guild's gold, and has no way to switch that off for that rank. This is that switch:
-- Guild life > Settings. It starts on for the Guild Leader, who asked for it, and off for everyone else. It only changes your own game.
--
-- The game's guild bank repair button is never touched. A cover sits on top of it and takes the click. Add-ons that repair for you
-- go through RepairAllItems, so that's stopped too when it asks for the guild's gold. Repairing with your own gold works as always.
local _, ns = ...
local BR = {}
ns.BankRepair = BR

function BR.On()
  local v = ns.db.settings.noBankRepair
  if v == nil then return IsGuildLeader and IsGuildLeader() and true or false end
  return v and true or false
end
local function Stops() return ns.InGuild() and BR.On() end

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
      GameTooltip:SetText("Guild bank repairs are off for you", 1, 1, 1)
      GameTooltip:AddLine("Turn them back on under Guild life > Settings in the Last Watch window.", nil, nil, nil, true)
      GameTooltip:Show()
    end)
    cover:SetScript("OnLeave", function() GameTooltip:Hide() end)
  end
  cover:SetFrameLevel(b:GetFrameLevel() + 5)
  cover:SetShown(Stops())
end

function BR.Sync()
  Cover()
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
    .. ", cover " .. (cover and (cover:IsShown() and "on" or "off") or "not made yet") .. ", other add-ons " .. (original and "watched" or "not watched")
end
