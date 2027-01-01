-- utqueant/slur.lua: chooses the curve of a slur.
-- Part of uTqueanT. Copyright (C) 2026 Laercio de Sousa.
-- SPDX-License-Identifier: GPL-3.0-or-later

--
-- Pure geometry, in staff spaces: this module knows nothing of notes, neumes
-- or TeX. fit draws a slur above its obstacles; for one below, change the sign
-- of every y before, and use mirror after.
--
-- The middle of the stroke is one cubic Bézier curve. Its inner control points
-- are straight above the chord between the ends, at a distance `indent` * width
-- from each side and at the heights h1 and h2. So x(t) does not depend on the
-- heights, and y(t) grows with them in a straight line: the lowest curve that
-- clears a point is found by a division. The curve is concave, so an obstacle
-- is clear when both of its upper corners are.

local M = {}

M.defaults = {
  end_gap = 0.3, -- from what is under an end to the middle of the stroke
  end_gap_tight = 0.15, -- the least, when the other would put the end on a line
  clearance = 0.2, -- white between the ink and the obstacles, above and beside
  line_gap = 0.28, -- from a staff line to the middle of the stroke, at an end
  top_gap = 0.28, -- the same at the top, where it is only a preference
  height_limit = 1.4, height_slope = 0.37, -- preferred height: rises with the width up to a limit
  indent = 0.3, indent_limit = 2.6, -- a fraction of the width, up to so many spaces
}

-- how much more one control point rises than the other, as a fraction of the
-- most that keeps the curve concave
local leans = { 0, 0.35, -0.35, 0.7, -0.7, 1, -1 }
-- raised ends: the lower one, as a fraction of the difference, and both, in spaces
local lifts = { { 0, 0 }, { 0.15, 0 }, { 0.3, 0 }, { 0.4, 0 }, { 0, 0.4 }, { 0.15, 0.4 }, { 0, 0.8 } }
local leap = 1.5 -- between ends further apart than this, only the lower one is raised
local good = 0.5 -- cost of a curve so good that no other end or indent is tried
local indents = { 1, 0.7, 0.4 }

local function bezier(p0, p1, p2, p3, t)
  local s = 1 - t
  return s * s * s * p0 + 3 * s * s * t * p1 + 3 * s * t * t * p2 + t * t * t * p3
end

-- The t in 0..1 where a coordinate that never decreases reaches a value.
local function solve(p0, p1, p2, p3, value)
  local low, high = 0, 1
  for _ = 1, 24 do
    local t = (low + high) / 2
    if bezier(p0, p1, p2, p3, t) < value then low = t else high = t end
  end
  return (low + high) / 2
end

-- Greatest value of a coordinate whose ends are its lowest points.
local function peak(p0, p1, p2, p3)
  local best = math.max(p0, p3)
  local a, b, c = p3 - 3 * p2 + 3 * p1 - p0, 2 * (p2 - 2 * p1 + p0), p1 - p0
  local t, u = -1, -1 -- where the derivative is zero
  if math.abs(a) < 1e-9 then
    if math.abs(b) > 1e-9 then t = -c / b end
  else
    local d = b * b - 4 * a * c
    if d >= 0 then
      d = math.sqrt(d)
      t, u = (-b + d) / (2 * a), (-b - d) / (2 * a)
    end
  end
  if t > 0 and t < 1 then best = math.max(best, bezier(p0, p1, p2, p3, t)) end
  if u > 0 and u < 1 then best = math.max(best, bezier(p0, p1, p2, p3, u)) end
  return best
end

-- The staff line that a point is too close to, or nil.
local function near_line(y, lines, gap)
  for _, line in ipairs(lines) do
    if math.abs(y - line) < gap - 1e-9 then return line end
  end
end

-- A raised end, moved off a staff line without going under its lowest place.
local function off_line(y, low, lines, d)
  local line = near_line(y, lines, d.line_gap)
  if not line then return y end
  if y < line and line - d.line_gap >= low then return line - d.line_gap end
  return line + d.line_gap
end

-- Height of an end over something whose top is given.
local function end_height(top, lines, d)
  local y = top + d.end_gap
  local line = near_line(y, lines, d.line_gap)
  if not line then return y end
  if top + d.end_gap_tight <= line - d.line_gap + 1e-9 then return line - d.line_gap end
  return line + d.line_gap
end

-- Unit vector to the left of a direction.
local function normal(dx, dy)
  local length = math.sqrt(dx * dx + dy * dy)
  if length < 1e-9 then return 0, 1 end
  return -dy / length, dx / length
end

-- The two edges of the stroke. It has exactly the thickness asked for at the
-- ends and in the middle, measured across the curve.
local function outline(x0, y0, x1, y1, x2, y2, x3, y3, endpoint, midpoint)
  local ax, ay = normal(x1 - x0, y1 - y0)
  local bx, by = normal(x3 - x2, y3 - y2)
  local mx, my = normal(x3 + x2 - x1 - x0, y3 + y2 - y1 - y0)
  ax, ay, bx, by = ax * endpoint / 2, ay * endpoint / 2, bx * endpoint / 2, by * endpoint / 2
  -- c + d and c - d move the control points; d turns them towards their ends
  local cx, cy = (4 * midpoint * mx - ax - bx) / 6, (4 * midpoint * my - ay - by) / 6
  local turn = math.sqrt(cx * cx + cy * cy) / endpoint
  local dx, dy = turn * (ax - bx), turn * (ay - by)
  return { x0 + ax, y0 + ay, x1 + cx + dx, y1 + cy + dy, x2 + cx - dx, y2 + cy - dy, x3 + bx, y3 + by },
    { x0 - ax, y0 - ay, x1 - cx - dx, y1 - cy - dy, x2 - cx + dx, y2 - cy + dy, x3 - bx, y3 - by }
end

-- The points that matter: a concave curve from 0, y0 to 1, y3 that clears those
-- on the upper side of their convex hull clears the others too.
local function hull(points, y0, y3)
  table.sort(points, function(a, b) return a.u < b.u or a.u == b.u and a.y > b.y end)
  points[#points + 1] = { u = 1, y = y3 }
  local kept = { { u = 0, y = y0 } }
  for _, p in ipairs(points) do
    while #kept > 1 do
      local a, b = kept[#kept - 1], kept[#kept]
      if (b.y - a.y) * (p.u - a.u) > (p.y - a.y) * (b.u - a.u) then break end
      kept[#kept] = nil
    end
    kept[#kept + 1] = p
  end
  table.remove(kept)
  table.remove(kept, 1)
  return kept
end

-- left, right: the ends, { x, top, cut }, where top is the highest ink under the
-- end. cut: a line break interrupts the slur there, so it should be level.
-- obstacles: a list of { x1, x2, top }; what is under the ends may be there too.
-- options: endpoint, midpoint (thicknesses), lines (heights of the staff lines)
-- and any of the defaults above.
-- Returns { outer, inner, top, bottom, x1, x2 }: the edges of the stroke, both
-- from left to right, as eight coordinates, and the limits of its ink.
function M.fit(left, right, obstacles, options)
  local d = {}
  for key, value in pairs(M.defaults) do d[key] = options[key] or value end
  local lines, midpoint = options.lines or {}, options.midpoint
  local x0, x3 = left.x, right.x
  local width = x3 - x0
  local low0, low3 = end_height(left.top, lines, d), end_height(right.top, lines, d)
  local preferred = d.height_limit * 2 / math.pi * math.atan(math.pi * d.height_slope * width / (2 * d.height_limit))

  -- upper corners: their place u, as a fraction of the width, and the height
  -- they need
  local points = {}
  local vertical, beside = d.clearance + midpoint / 2, d.clearance + options.endpoint / 2
  for _, o in ipairs(obstacles) do
    for _, x in ipairs { o.x1 - beside, o.x2 + beside } do
      if x > x0 and x < x3 then points[#points + 1] = { u = (x - x0) / width, y = o.top + vertical } end
    end
    -- an obstacle around a whole end needs no corner there: the end is above it
  end
  local corners = hull(points, low0, low3)

  local slope = math.abs(low3 - low0) / width
  local level = (right.cut and 0.45 or 0) - (left.cut and 0.45 or 0) -- the best lean

  local best
  local function try(y0, y3, indent, lean, h, cost)
    local h1, h2 = h * (1 + lean), h * (1 - lean)
    local c1, c2 = y0 + (y3 - y0) * indent + h1, y3 - (y3 - y0) * indent + h2
    local top = peak(y0, c1, c2, y3)
    local excess = 0.75 * h - preferred
    -- a slur that is too flat is worse than one that is too high
    cost = cost + (excess > 0 and excess or 2 * -excess) + 0.8 * math.abs(lean - level) / (1 + slope)
    -- steep ends, against a rise of three to one
    local reach = indent * width
    local rise0, rise3 = (c1 - y0) / reach, (c2 - y3) / reach
    cost = cost + 0.15 * (math.max(rise0 - 3, 0) + math.max(rise3 - 3, 0))
    -- after a leap, the slur should not fall much to the higher end
    if slope > 1 then cost = cost + 0.2 * math.max((y0 > y3 and rise0 or rise3) - 1, 0) end
    local line = near_line(top, lines, d.top_gap)
    if line then cost = cost + 1.2 * (1 - math.abs(top - line) / d.top_gap) end
    if not best or cost < best.cost - 1e-9 then
      best = { cost = cost, y0 = y0, y3 = y3, c1 = c1, c2 = c2, reach = reach }
    end
    return top, line
  end

  for _, factor in ipairs(indents) do
    if best and best.cost < good then break end
    local indent = math.min(d.indent, d.indent_limit / width) * factor
    for _, corner in ipairs(corners) do
      local t = solve(0, indent, 1 - indent, 1, corner.u)
      corner.w1, corner.w2 = 3 * (1 - t) ^ 2 * t, 3 * (1 - t) * t ^ 2
    end
    for _, lift in ipairs(lifts) do
      if best and (best.cost < good or lift[2] > 0 and math.abs(low3 - low0) > leap) then break end
      local up = lift[1] * math.abs(low3 - low0)
      local y0 = low0 + lift[2] + (low0 < low3 and up or 0)
      local y3 = low3 + lift[2] + (low0 < low3 and 0 or up)
      if y0 > low0 then y0 = off_line(y0, low0, lines, d) end
      if y3 > low3 then y3 = off_line(y3, low3, lines, d) end
      for _, part in ipairs(leans) do
        local lean = part * (1 - 2 * indent)
        local least = 0
        for _, corner in ipairs(corners) do
          local need = corner.y - (y0 + (y3 - y0) * corner.u)
          least = math.max(least, need / (corner.w1 * (1 + lean) + corner.w2 * (1 - lean)))
        end
        local cost = 0.5 * up + 0.8 * lift[2] + 0.3 * (1 - factor) / (1 + slope)
        local h = math.max(least, preferred / 0.75)
        local top, line = try(y0, y3, indent, lean, h, cost)
        if line then -- the same curve, with its top just above or just below the line
          for _, target in ipairs { line + d.top_gap, line - d.top_gap } do
            local other = h
            for _ = 1, 6 do
              local t = peak(y0, y0 + (y3 - y0) * indent + other * (1 + lean), y3 - (y3 - y0) * indent + other * (1 - lean), y3)
              other = other + (target - t) / 0.75
            end
            if other >= least and other > 0 then try(y0, y3, indent, lean, other, cost) end
          end
        end
      end
    end
  end

  local outer, inner = outline(x0, best.y0, x0 + best.reach, best.c1, x3 - best.reach, best.c2, x3, best.y3,
    options.endpoint, midpoint)
  return {
    outer = outer, inner = inner,
    top = peak(outer[2], outer[4], outer[6], outer[8]), bottom = math.min(inner[2], inner[8], outer[2], outer[8]),
    x1 = math.min(outer[1], inner[1]), x2 = math.max(outer[7], inner[7]),
  }
end

-- Does a curve above its chord always turn to the same side?
local function bends_once(o)
  local function turn(i) -- at the control point i, from the one before to the one after
    local x, y = 2 * i + 1, 2 * i + 2
    return (o[x] - o[x - 2]) * (o[y + 2] - o[y]) - (o[y] - o[y - 2]) * (o[x + 2] - o[x])
  end
  return turn(1) <= 1e-6 and turn(2) <= 1e-6
end

-- Fit a tie curve above the chord from left = { x, y, cut } to right = { x, y, cut }.
-- Mirrors the same way as M.fit for ties below. Keeps tips and apex clear of staff
-- lines and clears any interior obstacles (dots, ledger lines, change signs, etc.).
-- With options.steep, the arch may lean towards an obstacle near one end, if that
-- makes it lower. With options.single_bend, not so far that it bends both ways, like an S.
function M.fit_tie(left, right, obstacles, options)
  if options.steep and left.cut == right.cut then
    local best, lowest
    for _, lean in ipairs { 0, 0.3, -0.3, 0.6, -0.6, 0.85, -0.85 } do
      local set = setmetatable({ steep = false, lean = lean }, { __index = options })
      local curve = M.fit_tie(left, right, obstacles, set)
      local height = curve.top + 0.5 * math.abs(lean)
      local fits = lean == 0 or not options.single_bend or bends_once(curve.outer)
      if not lowest or fits and height < lowest - 1e-6 then best, lowest = curve, height end
    end
    return best
  end
  local lines = options.lines or {}
  local endpoint, midpoint = options.endpoint, options.midpoint
  local x0, x3 = left.x, right.x
  local width = math.max(x3 - x0, 0.25)
  local y0, y3 = left.y, right.y
  local top_gap = options.top_gap or 0.24

  -- Half-tie at a line break: monotonic concave quarter-arch with horizontal
  -- tangent at the cut end and smooth entry/exit at the note end.
  if left.cut ~= right.cut then
    local clearance = options.clearance or 0.16
    local vertical, beside = clearance + midpoint / 2, clearance + endpoint / 2
    local rise = math.min(0.42, 0.28 + 0.10 * width)
    local base = left.cut and y3 or y0
    local y_cut = base + rise
    local reach = 0.38 * width
    -- Lift cleanly over any interior obstacle (e.g. a dot on an ultra-tight line).
    for _, o in ipairs(obstacles or {}) do
      if o.x2 + beside > x0 and o.x1 - beside < x3 then
        local need_y = o.top + vertical
        for _, ox in ipairs { math.max(x0, o.x1 - beside), math.min(x3, o.x2 + beside) } do
          local u = (ox - x0) / width
          local t = solve(0, 0.38, 0.62, 1, u)
          local cur_y
          if left.cut then
            cur_y = bezier(y_cut, y_cut, base + 0.78 * rise, base, t)
          else
            cur_y = bezier(base, base + 0.78 * rise, y_cut, y_cut, t)
          end
          if cur_y < need_y then
            local delta = need_y - cur_y
            base = base + delta
            y_cut = y_cut + delta
          end
        end
      end
    end
    local line = near_line(y_cut, lines, top_gap)
    if line then
      if line - top_gap - base >= 0.26 then
        local cand = line - top_gap
        -- Only lower y_cut if no obstacle blocks the lower height.
        local ok = true
        for _, o in ipairs(obstacles or {}) do
          if o.x2 + beside > x0 and o.x1 - beside < x3 and o.top + vertical > cand then ok = false break end
        end
        y_cut = ok and cand or (line + top_gap)
      else
        y_cut = line + top_gap
      end
      rise = y_cut - base
    end
    local c1, c2
    if left.cut then
      y0, y3 = y_cut, base
      c1 = y_cut
      c2 = base + 0.78 * rise
    else
      y0, y3 = base, y_cut
      c1 = base + 0.78 * rise
      c2 = y_cut
    end
    local outer, inner = outline(x0, y0, x0 + reach, c1, x3 - reach, c2, x3, y3, endpoint, midpoint)
    return {
      outer = outer, inner = inner,
      top = peak(outer[2], outer[4], outer[6], outer[8]),
      bottom = math.min(inner[2], inner[8], outer[2], outer[8]),
      x1 = math.min(outer[1], inner[1]), x2 = math.max(outer[7], inner[7]),
    }
  end

  local indent = math.min(0.28, 1.8 / width)
  local reach = indent * width
  local lean = options.lean or 0
  local preferred = 0.34 + 0.42 * (2 / math.pi) * math.atan(width / 2.2)

  local clearance = options.clearance or 0.16
  local vertical, beside = clearance + midpoint / 2, clearance + endpoint / 2
  local points = {}
  for _, o in ipairs(obstacles or {}) do
    for _, x in ipairs { o.x1 - beside, o.x2 + beside } do
      if x > x0 and x < x3 then
        points[#points + 1] = { u = (x - x0) / width, y = o.top + vertical }
      end
    end
  end
  local corners = hull(points, y0, y3)
  local least = 0
  for _, corner in ipairs(corners) do
    local t = solve(0, indent, 1 - indent, 1, corner.u)
    local w1, w2 = 3 * (1 - t) ^ 2 * t, 3 * (1 - t) * t ^ 2
    local need = corner.y - (y0 + (y3 - y0) * corner.u)
    local denom = w1 * (1 + lean) + w2 * (1 - lean)
    if denom > 1e-6 then least = math.max(least, need / denom) end
  end

  local h = math.max(least, preferred / 0.75)
  local function apex(val)
    return peak(y0, y0 + (y3 - y0) * indent + val * (1 + lean), y3 - (y3 - y0) * indent + val * (1 - lean), y3)
  end
  local top = apex(h)
  local line = near_line(top, lines, top_gap)
  if line then
    local best_h, best_err = h, math.huge
    for _, target in ipairs { line - top_gap, line + top_gap } do
      local cand = h
      for _ = 1, 6 do
        cand = cand + (target - apex(cand)) / 0.75
      end
      if cand >= least and 0.75 * cand >= 0.30 then
        local err = math.abs(0.75 * cand - preferred) + (target > line and 0.05 or 0)
        if err < best_err then best_h, best_err = cand, err end
      end
    end
    h = best_h
  end

  local c1 = y0 + (y3 - y0) * indent + h * (1 + lean)
  local c2 = y3 - (y3 - y0) * indent + h * (1 - lean)
  local outer, inner = outline(x0, y0, x0 + reach, c1, x3 - reach, c2, x3, y3, endpoint, midpoint)
  return {
    outer = outer, inner = inner,
    top = peak(outer[2], outer[4], outer[6], outer[8]),
    bottom = math.min(inner[2], inner[8], outer[2], outer[8]),
    x1 = math.min(outer[1], inner[1]), x2 = math.max(outer[7], inner[7]),
  }
end

-- The least distance between two edges of curves, the second one raised by dy.
function M.gap(a, b, dy)
  local function points(edge, rise)
    local out = {}
    for i = 0, 30 do
      local t = i / 30
      out[i + 1] = { bezier(edge[1], edge[3], edge[5], edge[7], t), bezier(edge[2], edge[4], edge[6], edge[8], t) + rise }
    end
    return out
  end
  local least, first, second = math.huge, points(a, 0), points(b, dy)
  for _, p in ipairs(first) do
    for k = 1, #second - 1 do -- from the point to each short piece of the other curve
      local x, y = second[k][1], second[k][2]
      local dx, dz = second[k + 1][1] - x, second[k + 1][2] - y
      local s = math.max(0, math.min(1, ((p[1] - x) * dx + (p[2] - y) * dz) / math.max(dx * dx + dz * dz, 1e-9)))
      least = math.min(least, math.sqrt((x + s * dx - p[1]) ^ 2 + (y + s * dz - p[2]) ^ 2))
    end
  end
  return least
end

-- The same curve upside down.
function M.mirror(curve)
  local function flip(edge)
    local out = {}
    for i, value in ipairs(edge) do out[i] = i % 2 == 0 and -value or value end
    return out
  end
  return {
    outer = flip(curve.outer), inner = flip(curve.inner), top = -curve.bottom, bottom = -curve.top,
    x1 = curve.x1, x2 = curve.x2, below = not curve.below or nil,
  }
end

-- Highest and lowest ink between x1 and x2, or nil if there is none.
function M.extent(curve, x1, x2)
  if curve.below then
    local top, bottom = M.extent(M.mirror(curve), x1, x2)
    if not top then return nil end
    return -bottom, -top
  end
  if x1 >= curve.x2 or x2 <= curve.x1 then return nil end
  local function ys(edge)
    local values = {}
    for i, x in ipairs { x1, x2 } do
      local t = x <= edge[1] and 0 or x >= edge[7] and 1 or solve(edge[1], edge[3], edge[5], edge[7], x)
      values[i] = bezier(edge[2], edge[4], edge[6], edge[8], t)
      values[i + 2] = t
    end
    return values
  end
  local over, under = ys(curve.outer), ys(curve.inner)
  local top = math.max(over[1], over[2], under[1], under[2])
  -- the curve is concave: its peak is inside if it rises at x1 and falls at x2
  local e = curve.outer
  local function rises(t)
    return bezier(e[2], e[4], e[6], e[8], math.min(t + 1e-4, 1)) > bezier(e[2], e[4], e[6], e[8], math.max(t - 1e-4, 0))
  end
  if rises(over[3]) and not rises(over[4]) then top = curve.top end
  return top, math.min(under[1], under[2], over[1], over[2])
end

return M
