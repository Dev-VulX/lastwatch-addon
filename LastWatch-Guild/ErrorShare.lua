-- Last Watch: errors from other people's computers. (1.30.0)
-- The sending and receiving is in ErrorSharing.lua, the same in every one of our add-ons. It's off unless somebody switches it on,
-- and it goes to one character only. This is where Last Watch shows what came in: Officers > Tests, the debug report and the test list.

local _, ns = ...
local X = {}
ns.ErrorShare = X
local function R() return _G.DevVulxErrors or {} end

function X.On() return R().Sharing and R().Sharing("LastWatch-Guild") or false end
function X.Set(v) if R().SetSharing then R().SetSharing("LastWatch-Guild", v) end end
function X.Mine() return R().IsHome and R().IsHome() or false end        -- do they come to this character?
function X.List() return R().Inbox and R().Inbox() or {} end
function X.People(e) return R().InboxPeople(e) end
function X.Clear() if R().ClearInbox then R().ClearInbox() end end
function X.Report(add)
  add("ERRORS FROM OTHER PEOPLE")
  if R().InboxReport then R().InboxReport(function(line) add("  " .. line) end) end
  if #X.List() == 0 then add("  none") end
end
function X.Status() return (X.On() and "on" or "off") .. ". " .. (R().ShareStatus and R().ShareStatus() or "the shared part didn't load") end

ns.Command("testerror", nil, function()
  if R().TestShare and R().TestShare() then ns.Print("made a test error. " .. X.Status())
  else ns.Print("sending errors is off, so there's nothing to test. The switch is in Options > AddOns > Add-on errors.") end
end)

ns.OnReady(function()
  if not R().Inbox then return end
  R().OnShareLog = function(text) ns.Log("errors", text) end
  R().OnInbox = function() if ns.RefreshWindow then ns.RefreshWindow() end end
  -- What test 30 collected its own way moves over once.
  local old = ns.db.guildErrors
  if type(old) == "table" and R().AddToInbox and X.Mine() then
    for key, e in pairs(old) do
      if type(e) == "table" and e.a and e.v and e.m and type(e.who) == "table" then
        R().AddToInbox({ key = tostring(key), a = e.a, v = e.v, k = e.k, m = e.m, s = e.s, g = e.g, first = e.first or time(), last = e.last or time(), who = e.who })
      end
    end
  end
  ns.db.guildErrors, ns.db.errorsSent, ns.db.settings.shareErrors = nil, nil, nil
end)
