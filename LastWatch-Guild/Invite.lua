-- Invite on whisper: removed in 1.13.7.
-- WoW Forever blocks add-ons from sending guild invites in every way (direct calls, secure /ginvite
-- buttons, saved macros, text put in the chat box). Only a /ginvite you type yourself works, so the
-- pop-up could never do its job, and Dave asked for it gone. This file now only cleans up the
-- "LW Invite" macro that 1.13.6 made.
local _, ns = ...

local function RemoveMacro()
  if InCombatLockdown() or not (GetMacroIndexByName and DeleteMacro) then return end
  local ok, idx = pcall(GetMacroIndexByName, "LW Invite")
  if ok and idx and idx > 0 then
    local dok = pcall(DeleteMacro, idx)
    ns.Log("invite", dok and "removed the old LW Invite macro" or "couldn't remove the old LW Invite macro")
  end
end

ns.OnReady(function() ns.After(5, RemoveMacro) end)
ns.On("PLAYER_REGEN_ENABLED", RemoveMacro)
