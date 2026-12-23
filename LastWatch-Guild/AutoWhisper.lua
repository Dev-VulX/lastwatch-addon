-- Last Watch: whispers the add-on sends by itself (the welcome links, the update notice).
-- With messenger-style whisper windows, sending one opens a window on your screen for a conversation you
-- never started. ns.AutoWhisper sends the line and closes that window again. It only ever closes a window
-- that wasn't there before, and never once the person has answered. If they answer later, it opens as usual.
-- Knows the game's own pop-out whisper windows and the WIM add-on's.

local _, ns = ...
local W = {}
ns.Whispers = W

local WATCH = 6            -- seconds after sending in which a new window is ours
local waiting = {}         -- key -> { name, at, had = windows already open for them, closed }

local function Secret(v) return issecretvalue and issecretvalue(v) end
local function Key(name)
  if type(name) ~= "string" or Secret(name) then return nil end
  return (ns.Short(name) or ""):lower()
end
-- The game may use only the first name ("Pip") for someone we whispered by full name, or the reverse.
local function Same(a, b)
  if not a or not b or a == "" or b == "" then return false end
  return a == b or a:match("^%S+") == b or b:match("^%S+") == a
end

-- Every open whisper window with this person: { frame = how to close it }
local function Windows(key)
  local out = {}
  for _, name in ipairs(CHAT_FRAMES or {}) do
    local f = _G[name]
    if f and f.isTemporary and f.chatType == "WHISPER" and Same(Key(f.chatTarget), key) and f.inUse ~= false then
      out[f] = "game"
    end
  end
  for i = 1, 40 do
    local f = _G["WIM3_msgFrame" .. i]
    if not f then break end
    if f.type == "whisper" and Same(Key(f.theUser), key) and f.IsShown and f:IsShown() then out[f] = "WIM" end
  end
  return out
end

-- You've started typing in it: it's your conversation now.
local function Typing(f)
  local box = f.editBox or (f.widgets and f.widgets.msg_box)
  if not box or not box.GetText then return false end
  local text = box:GetText()
  return type(text) == "string" and not Secret(text) and text ~= ""
end

local function Close(w)
  for f, kind in pairs(Windows(w.key)) do
    if not w.had[f] and not Typing(f) then
      local ok, err
      if kind == "game" then
        if FCF_Close then ok, err = pcall(FCF_Close, f) else err = "no FCF_Close" end
      else ok, err = pcall(f.Hide, f) end
      if ok then w.closed = true; ns.Log("whisper", "closed the " .. kind .. " whisper window for " .. w.name)
      else ns.Log("whisper", "couldn't close the " .. kind .. " window for " .. w.name .. ": " .. tostring(err)) end
    end
  end
end

local function Check(key)
  local w = waiting[key]
  if w and GetTime() - w.at <= WATCH then Close(w) end
end

-- Sends a whisper nobody typed. Returns ok, error like ns.Chat.
function ns.AutoWhisper(text, name)
  local key = Key(name)
  if key and key ~= "" then
    local had = {}
    for f in pairs(Windows(key)) do had[f] = true end
    waiting[key] = { key = key, name = name, at = GetTime(), had = had }
  end
  local ok, err = ns.Chat(text, "WHISPER", name)
  if not ok then if key then waiting[key] = nil end return ok, err end
  for _, s in ipairs({ 0.2, 1, 2.5, 5 }) do ns.After(s, function() Check(key) end) end
  ns.After(WATCH + 0.5, function()
    local w = waiting[key]
    if w and GetTime() - w.at >= WATCH then
      waiting[key] = nil
      if not w.closed then
        ns.Log("whisper", "no new window to close for " .. name .. " (whisper windows: " .. tostring(GetCVar and GetCVar("whisperMode")) .. ")")
      end
    end
  end)
  return ok, err
end

-- The game says our whisper went out: that's when the window opens.
ns.On("CHAT_MSG_WHISPER_INFORM", function(_, target)
  local key = Key(target)
  if not key then return end
  for k in pairs(waiting) do if Same(k, key) then ns.After(0, function() Check(k) end) end end
end)
-- They answered: leave everything alone.
ns.On("CHAT_MSG_WHISPER", function(_, sender)
  local key = Key(sender)
  if not key then return end
  for k in pairs(waiting) do if Same(k, key) then waiting[k] = nil end end
end)

W._Windows = Windows
