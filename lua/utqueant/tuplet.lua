-- utqueant/tuplet.lua: measured tuplet numbers and brackets.
-- Part of uTqueanT. Copyright (C) 2026 Laercio de Sousa.
-- SPDX-License-Identifier: GPL-3.0-or-later

local chord = require("utqueant.chord")
local M = {}

-- Work on the final system: the number may replace a bracket only when
-- the primary beam on this line delimits precisely these events.
local function draw_one(group, columns, a, b, xs, options, objects, extent, list)
  local font = options.font
  local beam
  for _, item in ipairs(options.line_beams or {}) do
    if item.beam_level == 1 and item.first == group.first.id and item.last == group.last.id then
      beam = item
      break
    end
  end
  local balance = 0
  for k = a, b do
    local stem = (options.beam_stems and options.beam_stems[k]) or columns[k].stem
    if stem then balance = balance + stem.dir end
  end
  local side = balance < 0 and -1 or 1
  local left, right = xs[a] - columns[a].head_half, xs[b] + columns[b].head_ink
  if columns[a].chord then left = xs[a] - columns[a].half end
  if columns[b].chord then right = xs[b] + columns[b].base_ink end
  if beam then left, right = beam.x1, beam.x2 end
  local mid = (left + right) / 2

  -- Centre on the combined ink, keeping the baselines of the digits aligned.
  local digits, width, hi, lo = {}, 0, 0, 0
  for d in tostring(group.n):gmatch("%d") do
    local name = "tuplet" .. d
    local box = font:box(name)
    if width > 0 then width = width + 0.08 end
    digits[#digits + 1] = { name = name, x = width - box.left }
    width = width + box.right - box.left
    hi, lo = math.max(hi, box.top), math.min(lo, box.bottom)
  end
  local thick, hook = font.defaults.tupletBracketThickness, 0.65
  -- Even a two-event tuplet at minimum spacing needs two visible shoulders.
  local scale = math.min(1, (right - left - (beam and 0 or 1.2)) / width)
  local half, height = width * scale / 2, (hi - lo) * scale / 2
  local dy = chord.tip(columns[b].positions, side) - chord.tip(columns[a].positions, side)
  local rise = math.max(-1.5, math.min(1.5, dy * 0.55))
  local slope = math.max(-0.25, math.min(0.25, rise / (right - left)))
  -- Fit in mirrored coordinates. A high obstacle matters only in the
  -- horizontal interval it occupies, including curves through the group.
  local level = 0
  local function clear(l, r, depth, gradient)
    local function raise(y, x1, x2)
      local delta = math.min(gradient * (x1 - mid), gradient * (x2 - mid))
      level = math.max(level, y + 0.4 + depth - delta)
    end
    raise(2 + font.defaults.staffLineThickness / 2, l, r)
    for _, obj in ipairs(objects) do
      local top, bottom = extent(obj, l, r)
      if top then raise(side > 0 and top or -bottom, math.max(l, obj.x1), math.min(r, obj.x2)) end
    end
  end
  clear(mid - half, mid + half, height, 0)
  if not beam then
    clear(left, right, hook, side * slope)
    local function arm(x, dir)
      local stop = mid - dir * (half + 0.2)
      local inside = x + dir * thick
      local function y(t) return side * level + slope * (t - mid) end
      local h = y(x) - side * hook
      list[#list + 1] = {
        op = "polygon", role = "tuplet-bracket", x = x, y = y(x),
        points = { x, y(x), stop, y(stop), stop, y(stop) - side * thick,
          inside, y(inside) - side * thick, inside, h, x, h },
        first = group.first.id, last = group.last.id, slope = slope,
      }
    end
    arm(left, 1)
    arm(right, -1)
  end
  for _, digit in ipairs(digits) do
    list[#list + 1] = {
      op = "glyph", role = "tuplet-number", name = digit.name,
      x = mid - half + digit.x * scale, y = side * level - scale * (hi + lo) / 2,
      scale = scale < 1 and scale or nil, first = group.first.id, last = group.last.id,
    }
  end
  local inner, outer = level - height, level + height
  if beam then
    left, right = mid - half, mid + half
  else
    local span = math.abs(slope) * (right - left) / 2
    inner, outer = math.min(inner, level - span - hook), math.max(outer, level + span)
  end
  local top, bottom = side > 0 and outer or -inner, side > 0 and inner or -outer
  objects[#objects + 1] = { name = "a tuplet", x1 = left, x2 = right, top = top, bottom = bottom }
  return top, bottom
end

function M.draw(columns, first, last, xs, options, objects, extent, list, top, bottom)
  local start
  for k = first, last do
    local event = columns[k].event
    local group = event.tuplet
    if group and event == group.first then start = k end
    if group and event == group.last then
      local hi, lo = draw_one(group, columns, start, k, xs, options, objects, extent, list)
      top, bottom = math.max(top, hi), math.min(bottom, lo)
    end
  end
  return top, bottom
end

return M
