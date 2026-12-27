-- utqueant/spacing.lua: horizontal positions of the columns of one system.
-- Part of UtQueant. Copyright (C) 2026 Laercio de Sousa.
-- SPDX-License-Identifier: GPL-3.0-or-later

--
-- A column has an origin x and occupies "lanes": the staff and each stanza.
-- Between two columns there are
--   * a preferred distance, which stretches with the factor s;
--   * rods, minimum distances between consecutive occupants of the same lane,
--     even when other columns lie between them.
-- x[k] = max(x[k-1] + body[k] + gap[k] * s, rods). It grows with s, so one
-- factor per line is enough to justify it. s = 1 is the natural spacing.
--
-- column = {
--   lanes = { [lane] = { left, right, tail, pad } },
--     left, right: extents from the origin; first: the one to the left for the
--     first occupant of a line, if it is another; tail: extra room after the last
--     occupant of a line (a hyphen); pad: minimum gap to the previous occupant
--   body: distance from the previous origin that never stretches
--   gap: preferred gap at s = 1
--   lead, reach: how far the marks above and below the staff extend to the left
--     and to the right of the origin; they take no lane, but the line must have
--     room for them
--   room: the staff goes at least this far to the right of the origin when no
--     later column of the line has a room of its own; lyrics may use it
--   ending: what the staff has after that room when the line ends with this
--     column, such as a courtesy sign
-- }

local M = {}

-- A sweep places columns one by one for a fixed s.
function M.start(s, first_lane_start)
  return { s = s, last = {}, x = nil, reach = 0, room = 0, ending = 0, starts = first_lane_start }
end

-- The place of the next column.
local function locate(state, column)
  local x = column.lead or 0
  if state.x then
    x = math.max(x, state.x + column.body + column.gap * state.s)
  end
  for lane, extent in pairs(column.lanes) do
    local previous = state.last[lane]
    local minimum
    if previous then
      minimum = previous.x + previous.right + extent.pad + extent.left
    else
      minimum = (state.starts[lane] or 0) + (extent.first or extent.left)
    end
    if minimum > x then x = minimum end
  end
  return x
end

function M.advance(state, column)
  local x = locate(state, column)
  for lane, extent in pairs(column.lanes) do
    local record = state.last[lane]
    if not record then
      record = {}
      state.last[lane] = record
    end
    record.x, record.right, record.tail = x, extent.right, extent.tail or 0
  end
  state.x = x
  state.reach = math.max(state.reach, x + (column.reach or 0))
  if column.room then state.room = x + column.room end
  state.ending = column.ending or 0
  return x
end

-- A state that can go on in another way.
function M.copy(state)
  local copy = {}
  for k, v in pairs(state) do copy[k] = v end
  copy.last = {}
  for lane, record in pairs(state.last) do
    copy.last[lane] = { x = record.x, right = record.right, tail = record.tail }
  end
  return copy
end

-- Width taken by the columns placed so far, as if the line ended here.
function M.width(state)
  local width = math.max(state.reach, state.room + state.ending)
  for _, record in pairs(state.last) do
    local edge = record.x + record.right + record.tail
    if edge > width then width = edge end
  end
  return width
end

-- The same width if the line ended with one more column, which is not placed.
function M.width_with(state, column)
  local x = locate(state, column)
  local width = math.max(state.reach, x + (column.reach or 0),
    (column.room and x + column.room or state.room) + (column.ending or 0))
  for lane, record in pairs(state.last) do
    if not column.lanes[lane] then width = math.max(width, record.x + record.right + record.tail) end
  end
  for _, extent in pairs(column.lanes) do width = math.max(width, x + extent.right + (extent.tail or 0)) end
  return width
end

function M.place(columns, first, last, s, starts)
  local state, xs = M.start(s, starts), {}
  for k = first, last do xs[k] = M.advance(state, columns[k]) end
  return xs, M.width(state)
end

-- Find s so that the line is exactly `target` wide. The width is a convex,
-- piecewise linear function of s, so secants from the right converge fast.
function M.justify(columns, first, last, target, starts)
  local xs, width = M.place(columns, first, last, 0, starts)
  if width >= target - 1e-9 then return xs, 0, width end
  local low, low_width, high = 0, width, 1
  xs, width = M.place(columns, first, last, high, starts)
  while width < target do
    low, low_width = high, width
    high = high * 2
    if high > 4096 then return xs, high, width end
    xs, width = M.place(columns, first, last, high, starts)
  end
  local s = high
  for _ = 1, 60 do
    if math.abs(width - target) < 1e-7 then break end
    if width > target then high = s else low, low_width = s, width end
    local _, high_width = nil, nil
    if width > target then high_width = width end
    if high_width then
      s = low + (high - low) * (target - low_width) / (high_width - low_width)
    else
      s = (low + high) / 2
    end
    xs, width = M.place(columns, first, last, s, starts)
  end
  return xs, s, width
end

return M
