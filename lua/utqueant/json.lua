-- utqueant/json.lua: minimal JSON reader and deterministic writer.
-- Part of uTqueanT. Copyright (C) 2026 Laercio de Sousa.
-- SPDX-License-Identifier: GPL-3.0-or-later

local M = {}

local escapes = { b = "\b", f = "\f", n = "\n", r = "\r", t = "\t" }

local function decode_string(s, i)
  local parts = {}
  while true do
    local j = s:find('["\\]', i)
    if not j then error("unterminated JSON string") end
    parts[#parts + 1] = s:sub(i, j - 1)
    if s:byte(j) == 34 then return table.concat(parts), j + 1 end
    local c = s:sub(j + 1, j + 1)
    if c == "u" then
      local code = tonumber(s:sub(j + 2, j + 5), 16)
      i = j + 6
      if code >= 0xD800 and code < 0xDC00 and s:sub(i, i + 1) == "\\u" then
        local low = tonumber(s:sub(i + 2, i + 5), 16)
        code = 0x10000 + (code - 0xD800) * 0x400 + (low - 0xDC00)
        i = i + 6
      end
      parts[#parts + 1] = utf8.char(code)
    else
      parts[#parts + 1] = escapes[c] or c
      i = j + 2
    end
  end
end

local function skip(s, i) return s:find("%S", i) or #s + 1 end

local function decode_value(s, i)
  i = skip(s, i)
  local c = s:sub(i, i)
  if c == '"' then return decode_string(s, i + 1) end
  if c == "{" or c == "[" then
    local object, close = c == "{", c == "{" and "}" or "]"
    local t = {}
    i = skip(s, i + 1)
    if s:sub(i, i) == close then return t, i + 1 end
    while true do
      local key
      if object then
        key, i = decode_string(s, skip(s, i) + 1)
        i = skip(s, i)
        if s:sub(i, i) ~= ":" then error("JSON: ':' expected at byte " .. i) end
        i = i + 1
      else
        key = #t + 1
      end
      t[key], i = decode_value(s, i)
      i = skip(s, i)
      local d = s:sub(i, i)
      if d == close then return t, i + 1 end
      if d ~= "," then error("JSON: ',' expected at byte " .. i) end
      i = i + 1
    end
  end
  for word, value in pairs { ["true"] = true, ["false"] = false } do
    if s:sub(i, i + #word - 1) == word then return value, i + #word end
  end
  if s:sub(i, i + 3) == "null" then return nil, i + 4 end
  local number = s:match("^-?[%d.eE+-]+", i)
  if not number or not tonumber(number) then error("JSON: unexpected text at byte " .. i) end
  return tonumber(number), i + #number
end

function M.decode(s) return (decode_value(s, 1)) end

local function encode(v, out)
  local kind = type(v)
  if kind == "table" then
    if #v > 0 or next(v) == nil then
      out[#out + 1] = "["
      for i, item in ipairs(v) do
        if i > 1 then out[#out + 1] = "," end
        encode(item, out)
      end
      out[#out + 1] = "]"
    else
      local keys = {}
      for k in pairs(v) do keys[#keys + 1] = k end
      table.sort(keys)
      out[#out + 1] = "{"
      for i, k in ipairs(keys) do
        if i > 1 then out[#out + 1] = "," end
        encode(tostring(k), out)
        out[#out + 1] = ":"
        encode(v[k], out)
      end
      out[#out + 1] = "}"
    end
  elseif kind == "number" then
    if math.type(v) == "integer" then
      out[#out + 1] = tostring(v)
    else
      out[#out + 1] = (("%.6f"):format(v):gsub("0+$", ""):gsub("%.$", ""))
    end
  elseif kind == "string" then
    out[#out + 1] = '"' .. v:gsub('[%c"\\]', function(c)
      return ("\\u%04x"):format(c:byte())
    end) .. '"'
  else
    out[#out + 1] = tostring(v)
  end
end

-- Keys are sorted, so equal tables always give equal text.
function M.encode(v)
  local out = {}
  encode(v, out)
  return table.concat(out)
end

return M
