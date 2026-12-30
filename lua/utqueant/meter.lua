-- utqueant/meter.lua: time signatures, pickup durations, and their glyphs.
-- Part of uTqueanT. Copyright (C) 2026 Laercio de Sousa.
-- SPDX-License-Identifier: GPL-3.0-or-later

local fraction = require("utqueant.fraction")
local pitch = require("utqueant.pitch")

local M = {}

local denominators = { [1] = true, [2] = true, [4] = true, [8] = true, [16] = true, [32] = true, [64] = true }

-- Parse a time signature: "N/D" (N in 1..99, D a power of two in 1..64), "C", or "C|".
-- Returns { num, den, symbol = "common"|"cut"|nil, duration = fraction, text = string }
-- or nil and an error message.
function M.parse(text)
  local s = tostring(text):match("^%s*(.-)%s*$")
  if s == "C" then
    return { num = 4, den = 4, symbol = "common", duration = fraction.new(4, 4), text = "C" }
  elseif s == "C|" then
    return { num = 2, den = 2, symbol = "cut", duration = fraction.new(2, 2), text = "C|" }
  end
  local n_str, d_str = s:match("^(%d+)/(%d+)$")
  if n_str and n_str:sub(1, 1) ~= "0" and d_str:sub(1, 1) ~= "0" then
    local num, den = tonumber(n_str), tonumber(d_str)
    if num and num >= 1 and num <= 99 and denominators[den] then
      return { num = num, den = den, duration = fraction.new(num, den), text = num .. "/" .. den }
    end
  end
  return nil, ("invalid meter '%s'; expected N/D (N from 1 to 99, D a power of two up to 64), C, or C|"):format(text)
end

-- Two meters are identical when they have the same printed form and duration.
function M.equal(a, b)
  if a == nil and b == nil then return true end
  if a == nil or b == nil then return false end
  return a.num == b.num and a.den == b.den and a.symbol == b.symbol
end

-- Parse a pickup (\partial) duration using pitch.lua's duration parser.
function M.parse_partial(text)
  local s = tostring(text):match("^%s*(.-)%s*$")
  if s == "" then
    return nil, "a partial duration cannot be empty; use a duration such as 4, 8, or 4."
  end
  local duration, ok, head, dots = pitch.parse_duration(s)
  if not ok or not duration then
    return nil, ("cannot read the partial duration '%s'; use a duration such as 4, 8, or 4."):format(text)
  end
  return duration, head, dots
end

-- Lay out the SMuFL glyphs of a meter starting with left ink edge at x = 0.
-- Returns list of { name, x, y, x1, x2, top, bottom } and total ink width.
function M.glyphs(spec, font, digit_gap)
  digit_gap = digit_gap or 0.05
  if spec.symbol then
    local name = spec.symbol == "common" and "timeSigCommon" or "timeSigCutCommon"
    local box = font:box(name)
    local w = box.right - box.left
    return { {
      name = name, x = -box.left, y = 0,
      x1 = 0, x2 = w, top = box.top, bottom = box.bottom,
    } }, w
  end
  local function row(number, y)
    local out, edge = {}, 0
    local digits = tostring(number)
    for i = 1, #digits do
      local name = "timeSig" .. digits:sub(i, i)
      local box = font:box(name)
      if i > 1 then edge = edge + digit_gap end
      local x = edge - box.left
      local w = box.right - box.left
      out[#out + 1] = {
        name = name, x = x, y = y,
        x1 = edge, x2 = edge + w, top = y + box.top, bottom = y + box.bottom,
      }
      edge = edge + w
    end
    return out, edge
  end
  local num_glyphs, num_w = row(spec.num, 1)
  local den_glyphs, den_w = row(spec.den, -1)
  local width = math.max(num_w, den_w)
  local out = {}
  local num_shift, den_shift = (width - num_w) / 2, (width - den_w) / 2
  for _, g in ipairs(num_glyphs) do
    g.x, g.x1, g.x2 = g.x + num_shift, g.x1 + num_shift, g.x2 + num_shift
    out[#out + 1] = g
  end
  for _, g in ipairs(den_glyphs) do
    g.x, g.x1, g.x2 = g.x + den_shift, g.x1 + den_shift, g.x2 + den_shift
    out[#out + 1] = g
  end
  return out, width
end

return M
