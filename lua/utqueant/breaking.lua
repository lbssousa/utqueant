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

-- A bar that a line break changes, such as a repeat bar, has
--   split = { closing = nil or { first, last, [index] = column },
--     opening = { [index] = column } }.
-- A break after it ends the line with the columns of `closing`, from the index
-- `first` to `last`, or without the bar if there are none. `last` is the bar
-- itself or the one before it; if `first` is an earlier bar, which has other
-- signs at the end of a line, that bar has keep = true. The next line begins with
-- the columns of `opening`: the bar itself, under its own index, and what follows
-- it at other distances.
local function line_view(columns, before, after)
  local opened, closed = columns[before] and columns[before].split, after and columns[after].split
  local first = opened and before or before + 1
  local closing = closed and closed.closing
  local last = closed and (closing and closing.last or after - 1) or after
  if not opened and not closed then return first, last, columns end
  local view = {}
  for k, column in pairs(opened and opened.opening or {}) do view[k] = column end
  if closing then for k = closing.first, last do view[k] = closing[k] end end
  return first, last, setmetatable(view, { __index = columns })
end

-- The width of a line that ends at a divided bar, which is not placed yet. kept:
-- the state before the first closing column, if other columns came after it.
local function closed_width(state, kept, closing)
  if not closing then return spacing.width(state) end
  local before = kept or state
  for k = closing.first, closing.last - 1 do spacing.advance(before, closing[k]) end
  return spacing.width_with(before, closing[closing.last])
end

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
-- and columns[k].forced makes it mandatory; with ragged too, the line that ends
-- there is not stretched, as the last one.
-- Returns a list of { first, last, columns = those of the line, ragged }, with its
-- total cost, or nil, k, width when column k starts a piece that cannot fit. Two lines
-- share the index of a divided bar, each with its own part of it.
function M.choose(columns, options)
  local n = #columns
  local target, starts = options.target, options.starts
  local function ragged(k)
    if k == n then return options.ragged_last ~= false end
    return columns[k].forced and columns[k].ragged or false
  end
  local best = { [0] = { cost = 0 } }
  local farthest = 0
  local too_wide
  for start = 0, n - 1 do
    local origin = best[start]
    if origin then
      local states, kept = {}, {}
      local first, _, line = line_view(columns, start)
      for i, s in ipairs(samples) do states[i] = spacing.start(s, line[first].starts or starts) end
      for k = first, n do
        local column = line[k]
        local split = column.split
        local w0, w1, w2 -- with only the part of a divided bar that ends the line
        if split then
          local closing = split.closing
          w0, w1, w2 = closed_width(states[1], kept[1], closing), closed_width(states[2], kept[2], closing), closed_width(states[3], kept[3], closing)
          kept = {}
        elseif column.keep then
          for i = 1, 3 do kept[i] = spacing.copy(states[i]) end
        end
        for i = 1, 3 do spacing.advance(states[i], column) end
        local final = k == n
        if final or columns[k].penalty and k > start then
          w0 = w0 or spacing.width(states[1])
          if w0 > target + 1e-6 then
            too_wide = too_wide or {}
            too_wide[start] = too_wide[start] or w0
            -- what only ends this line, such as a courtesy sign, is not in a longer one
            local passed = split and spacing.width(states[1]) or w0
            if passed - (columns[k].ending or 0) > target + 1e-6 or columns[k].forced then break end
            goto continue
          end
          w1, w2 = w1 or spacing.width(states[2]), w2 or spacing.width(states[3])
          local bad
          if ragged(k) and w1 <= target then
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
    local first, last, line = line_view(columns, previous, k)
    table.insert(lines, 1, { first, last, columns = line, ragged = ragged(k) })
    k = previous
  end
  return lines
end

return M
