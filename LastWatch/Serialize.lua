-- Last Watch: turns tables into text for sending between add-ons, and back.
-- The reader never runs code and rejects anything malformed.
--   string  s<length>:<bytes>     number  n<digits>;
--   true T   false F              table   { key value key value ... }

local _, ns = ...
local S = {}
ns.Serialize = S

local MAX_DEPTH = 12

local function Write(v, out, depth)
  local t = type(v)
  if t == "string" then
    out[#out + 1] = "s" .. #v .. ":" .. v
  elseif t == "number" then
    if v ~= v or v == math.huge or v == -math.huge then v = 0 end
    out[#out + 1] = "n" .. tostring(v) .. ";"
  elseif t == "boolean" then
    out[#out + 1] = v and "T" or "F"
  elseif t == "table" then
    if depth > MAX_DEPTH then error("table too deep") end
    out[#out + 1] = "{"
    -- sorted keys so the same table always gives the same text
    local keys = {}
    for k, val in pairs(v) do
      local kt, vt = type(k), type(val)
      if (kt == "string" or kt == "number") and (vt == "string" or vt == "number" or vt == "boolean" or vt == "table") then
        keys[#keys + 1] = k
      end
    end
    table.sort(keys, function(a, b)
      local ta, tb = type(a), type(b)
      if ta ~= tb then return ta == "number" end
      return a < b
    end)
    for i = 1, #keys do
      Write(keys[i], out, depth + 1)
      Write(v[keys[i]], out, depth + 1)
    end
    out[#out + 1] = "}"
  end
end

function S.Encode(v)
  local out = {}
  Write(v, out, 0)
  return table.concat(out)
end

local function Read(s, pos, depth)
  local c = s:sub(pos, pos)
  if c == "s" then
    local len, colon = s:match("^(%d+)():", pos + 1)
    if not len then return nil, "bad string" end
    len = tonumber(len)
    local first = colon + 1
    if first + len - 1 > #s then return nil, "short string" end
    return s:sub(first, first + len - 1), first + len
  elseif c == "n" then
    local num, after = s:match("^([%-%d%.eE%+]+);()", pos + 1)
    num = num and tonumber(num)
    if not num then return nil, "bad number" end
    return num, after
  elseif c == "T" then return true, pos + 1
  elseif c == "F" then return false, pos + 1
  elseif c == "{" then
    if depth > MAX_DEPTH then return nil, "too deep" end
    local t = {}
    pos = pos + 1
    while true do
      if pos > #s then return nil, "unclosed table" end
      if s:sub(pos, pos) == "}" then return t, pos + 1 end
      local k, v
      k, pos = Read(s, pos, depth + 1)
      if k == nil then return nil, pos end
      if type(k) ~= "string" and type(k) ~= "number" then return nil, "bad key" end
      v, pos = Read(s, pos, depth + 1)
      if v == nil then return nil, pos end
      t[k] = v
    end
  end
  return nil, "unknown type"
end

function S.Decode(s)
  if type(s) ~= "string" or s == "" then return nil end
  local ok, v, after = pcall(Read, s, 1, 0)
  if not ok or v == nil or after ~= #s + 1 then return nil end
  return v
end
