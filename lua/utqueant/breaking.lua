-- utqueant/breaking.lua: chooses the line breaks of a whole score.
-- Part of UtQueant. Copyright (C) 2026 Laercio de Sousa.
-- SPDX-License-Identifier: GPL-3.0-or-later

--
-- Dynamic programming over every legal break, in the manner of Knuth and
-- Plass. For each possible line start one sweep at s = 0, 1 and 2 gives the
-- width of every candidate line; the stretch in between is interpolated.

local spacing = require("utqueant.spacing")
local M = {}

local samples = { 0, 1, 2 }

local function stretch_for(target, w0, w1, w2)
  if target <= w1 then
    return w1 > w0 and math.max(0, (target - w0) / (w1 - w0)) or 1
  end
  local slope = w2 - w1
  if slope <= 1e-9 then return math.huge end
  return 1 + (target - w1) / slope
end

local function badness(s)
  if s < 1 then
    local r = (1 - s) / 0.8
    return 100 * r * r * r
  end
  local r = s - 1
  return math.min(100 * r * r, 1e6)
end

-- options: target (width), starts (per lane; a column with starts of its own
-- prevails for the lines that begin with it),
-- ragged_last (default true).
-- columns[k].penalty is the cost of breaking after column k; nil forbids it,
-- and columns[k].forced makes it mandatory.
-- Returns a list of { first, last }, with its total cost, or nil, k, width when column k starts a
-- piece that cannot fit.
function M.choose(columns, options)
  local n = #columns
  local target, starts = options.target, options.starts
  local best = { [0] = { cost = 0 } }
  local farthest = 0
  local too_wide
  for start = 0, n - 1 do
    local origin = best[start]
    if origin then
      local states = {}
      for i, s in ipairs(samples) do states[i] = spacing.start(s, columns[start + 1].starts or starts) end
      for k = start + 1, n do
        for i = 1, 3 do spacing.advance(states[i], columns[k]) end
        local final = k == n
        if final or columns[k].penalty then
          local w0 = spacing.width(states[1])
          if w0 > target + 1e-6 then
            too_wide = too_wide or {}
            too_wide[start] = too_wide[start] or w0
            -- what only ends this line, such as a courtesy sign, is not in a longer one
            if w0 - (columns[k].ending or 0) > target + 1e-6 or columns[k].forced then break end
            goto continue
          end
          local w1, w2 = spacing.width(states[2]), spacing.width(states[3])
          local bad
          if final and options.ragged_last ~= false and w1 <= target then
            bad = 0
          else
            bad = badness(stretch_for(target, w0, w1, w2))
          end
          local penalty = final and 0 or columns[k].forced and 0 or columns[k].penalty
          local cost = origin.cost + (10 + bad + penalty) ^ 2
          if not best[k] or cost < best[k].cost then
            best[k] = { cost = cost, previous = start }
            if k > farthest then farthest = k end
          end
          if columns[k].forced then break end
        end
        ::continue::
      end
    end
  end
  if not best[n] then
    return nil, farthest + 1, too_wide and too_wide[farthest] or nil
  end
  local lines, k = { cost = best[n].cost }, n
  while k > 0 do
    local previous = best[k].previous
    table.insert(lines, 1, { previous + 1, k })
    k = previous
  end
  return lines
end

return M
