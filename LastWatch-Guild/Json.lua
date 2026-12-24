-- Last Watch: writes JSON for the website export.
-- Tables made with Json.Array() always come out as [ ... ], even when empty.

local _, ns = ...
local J = {}
ns.Json = J

local ARRAY = {}
function J.Array(t) t = t or {}; ARRAY[t] = true; return t end
setmetatable(ARRAY, { __mode = "k" })

local ESC = { ['"'] = '\\"', ["\\"] = "\\\\", ["\b"] = "\\b", ["\f"] = "\\f", ["\n"] = "\\n", ["\r"] = "\\r", ["\t"] = "\\t" }
local function Str(s)
  return '"' .. s:gsub('[%c"\\]', function(c) return ESC[c] or string.format("\\u%04x", c:byte()) end) .. '"'
end

local function IsArray(t)
  if ARRAY[t] then return true end
  local n = #t
  if n == 0 then return false end
  for k in pairs(t) do
    if type(k) ~= "number" or k < 1 or k > n or k % 1 ~= 0 then return false end
  end
  return true
end

-- 1.29.0: J.pause, when it's set, is called between entries so a big export can be spread over many frames (Export.lua).
-- What's written so far is folded into bigger pieces along the way, so the end isn't one long wait either.
local function Between(out)
  if #out > 3000 then
    out.big = out.big or {}
    out.big[#out.big + 1] = table.concat(out)
    for i = #out, 1, -1 do out[i] = nil end
  end
  if J.pause then J.pause() end
end

local function Write(v, out, indent)
  local t = type(v)
  if t == "string" then out[#out + 1] = Str(v)
  elseif t == "number" then
    if v ~= v or v == math.huge or v == -math.huge then out[#out + 1] = "null"
    elseif v % 1 == 0 then out[#out + 1] = string.format("%d", v)
    else out[#out + 1] = tostring(v) end
  elseif t == "boolean" then out[#out + 1] = v and "true" or "false"
  elseif t == "table" then
    local inner = indent .. "  "
    if IsArray(v) then
      if #v == 0 then out[#out + 1] = "[]"; return end
      local simple = true
      for i = 1, #v do if type(v[i]) == "table" then simple = false; break end end
      out[#out + 1] = "["
      for i = 1, #v do
        if i > 1 then out[#out + 1] = "," end
        if not simple then out[#out + 1] = "\n" .. inner end
        Write(v[i], out, inner)
        if not simple then Between(out) end
      end
      out[#out + 1] = simple and "]" or ("\n" .. indent .. "]")
    else
      local keys = {}
      for k, val in pairs(v) do
        if type(val) ~= "function" then keys[#keys + 1] = tostring(k) end
      end
      if #keys == 0 then out[#out + 1] = "{}"; return end
      table.sort(keys)
      out[#out + 1] = "{"
      for i, k in ipairs(keys) do
        if i > 1 then out[#out + 1] = "," end
        out[#out + 1] = "\n" .. inner .. Str(k) .. ": "
        local val = v[k]
        if val == nil then val = v[tonumber(k)] end
        Write(val, out, inner)
      end
      out[#out + 1] = "\n" .. indent .. "}"
    end
  else
    out[#out + 1] = "null"
  end
end

function J.Encode(v)
  local out = {}
  Write(v, out, "")
  local last = table.concat(out)
  if not out.big then return last end
  out.big[#out.big + 1] = last
  return table.concat(out.big)
end
