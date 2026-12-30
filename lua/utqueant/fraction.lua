-- utqueant/fraction.lua: exact rational numbers for musical time.
-- Part of uTqueanT. Copyright (C) 2026 Laercio de Sousa.
-- SPDX-License-Identifier: GPL-3.0-or-later

local M = {}
local mt = {}
mt.__index = mt

local function gcd(a, b)
  while b ~= 0 do a, b = b, a % b end
  return a
end

function M.new(n, d)
  d = d or 1
  local g = gcd(math.abs(n), d)
  if g == 0 then g = 1 end
  return setmetatable({ n = n // g, d = d // g }, mt)
end

function mt.__add(a, b) return M.new(a.n * b.d + b.n * a.d, a.d * b.d) end
function mt.__sub(a, b) return M.new(a.n * b.d - b.n * a.d, a.d * b.d) end
function mt.__mul(a, b) return M.new(a.n * b.n, a.d * b.d) end
function mt.__eq(a, b) return a.n == b.n and a.d == b.d end
function mt.__lt(a, b) return a.n * b.d < b.n * a.d end
function mt.__le(a, b) return a.n * b.d <= b.n * a.d end
function mt.__tostring(a) return a.n .. "/" .. a.d end

return M
