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

-- Work in the least common denominator. Multiplying both denominators
-- outright can overflow even when adding a short duration to a voice.
local function combine(a, b, sign)
  local g = gcd(a.d, b.d)
  local left, right = b.d // g, a.d // g
  return M.new(a.n * left + sign * b.n * right, a.d * left)
end

function mt.__add(a, b) return combine(a, b, 1) end
function mt.__sub(a, b) return combine(a, b, -1) end
function mt.__mul(a, b) return M.new(a.n * b.n, a.d * b.d) end
function mt.__eq(a, b) return a.n == b.n and a.d == b.d end

-- Compare whole parts and then the proper fractions without cross
-- products. Taking reciprocals reverses the order, so swap the sides
-- at the same time. Each step strictly reduces the denominators.
function mt.__lt(a, b)
  local n, d, m, e = a.n, a.d, b.n, b.d
  while d ~= e do
    local q, r = n // d, m // e
    if q ~= r then return q < r end
    local u, v = n % d, m % e
    if u == 0 or v == 0 then return u < v end
    n, d, m, e = e, v, d, u
  end
  return n < m
end

function mt.__le(a, b) return not (b < a) end
function mt.__tostring(a) return a.n .. "/" .. a.d end

return M
