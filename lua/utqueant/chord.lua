-- utqueant/chord.lua: several notes on one stem.
-- Part of uTqueanT. Copyright (C) 2026 Laercio de Sousa.
-- SPDX-License-Identifier: GPL-3.0-or-later

--
-- Everything is in staff spaces, relative to the origin of the column: the middle
-- of the main heads. Positions go from the lowest note to the highest, as the
-- pitches of an event do. The direction of the stem always comes from outside.

local M = {}

-- The notes at the two ends of the stem.
function M.tip(positions, dir) return dir == 1 and positions[#positions] or positions[1] end
function M.root(positions, dir) return dir == 1 and positions[1] or positions[#positions] end

-- Can the heads stand on the two sides of one stem? Three notes need a third.
function M.fits(positions)
  for i = 3, #positions do
    if positions[i] - positions[i - 2] < 1 - 1e-6 then return false end
  end
  return true
end

-- Which heads stand on the other side of the stem. In a run of seconds they
-- alternate, from the end where the stem begins, so the first is on the usual side.
function M.displaced(positions, dir)
  local out, n = {}, #positions
  local first, last = 1, n
  if dir ~= 1 then first, last = n, 1 end
  for i = first, last, dir do
    local before = positions[i - dir]
    local close = i ~= first and math.abs(positions[i] - before) < 1 - 1e-6
    out[i] = close and not out[i - dir]
  end
  return out
end

-- The heights of the augmentation dots, one per note, in different spaces and in the
-- order of the notes, as near to them as possible. A note on a line prefers the space
-- above; the note of a second that finds it taken uses the one below.
-- taken: heights where no dot may stand, as a set (optional).
function M.dot_heights(positions, taken)
  local n = #positions
  local best -- the cheapest way to give a dot to each note so far, by the place of the last dot
  for i = 1, n do
    local y, now = positions[i], {}
    for k = -n - 1, n + 1 do
      local dot = math.floor(y + 1e-6) + 0.5 + k -- from the space of the note, or the one above its line
      local away = dot - y
      local cost = away * away + (away < 0 and 0.01 or 0)
      local from
      for _, item in ipairs(best or { { cost = 0 } }) do
        if not (taken and taken[dot]) and (not item.dot or item.dot < dot - 1e-6) and (not from or item.cost < from.cost - 1e-9) then from = item end
      end
      if from then now[#now + 1] = { cost = from.cost + cost, dot = dot, before = from.dot and from } end
    end
    best = now
  end
  local last = best[1]
  for _, item in ipairs(best) do if item.cost < last.cost - 1e-9 then last = item end end
  local heights = {}
  for i = n, 1, -1 do heights[i], last = last.dot, last.before end
  return heights
end

-- Where dots at these heights can begin: at start, or after the flag of a stem that goes up.
function M.dots_start(column, heights, start, font, d)
  local flag, box = column.flag, font:box("augmentationDot")
  if flag and column.stem.dir == 1 then
    for _, y in ipairs(heights) do
      if flag.bottom < y + box.top + d.flag_dot_gap and flag.top > y + box.bottom - d.flag_dot_gap then
        start = math.max(start, flag.x2 + d.flag_dot_gap)
      end
    end
  end
  return start
end

-- The dots of all notes of a column, from the place `start` on.
function M.dots(column, heights, start, font, d)
  local out, box = {}, font:box("augmentationDot")
  local width = box.right - box.left
  for p, y in ipairs(heights) do
    local x = start
    for _ = 1, column.event.dots do
      out[#out + 1] = {
        x = x - box.left, y = y, pitch = column.chord and p or nil,
        x1 = x, x2 = x + width, bottom = y + box.bottom, top = y + box.top,
      }
      x = x + width + d.dot_gap
    end
  end
  return out
end

local function meet(a, b, clear) return a.bottom < b.top + clear - 1e-6 and b.bottom < a.top + clear - 1e-6 end

-- Put each sign, in the given order, in the first column with room for it.
local function first_fit(order)
  local columns = {}
  for _, sign in ipairs(order) do
    local place
    for c, column in ipairs(columns) do
      local free = true
      for _, other in ipairs(column) do free = free and not meet(sign, other, 0) end
      if free then place = c break end
    end
    place = place or #columns + 1
    columns[place] = columns[place] or {}
    table.insert(columns[place], sign)
  end
  return columns
end

-- Signs of one step in different octaves share a column, when the same number of columns
-- allows it. As in LilyPond, the signs may be different, but equal ones come first. order:
-- the signs as they were placed; columns: the result, which stays if nothing is better.
-- Otherwise each sign, in that order, is as near to the heads as the best result allows.
local function share_octaves(order, columns)
  local function worth(a, b)
    if not a.step or a.step == b.step or (a.step - b.step) % 7 ~= 0 then return 0 end
    return a.name == b.name and 1000 or 1
  end
  local total, now, place = 0, 0, {}
  for c, column in ipairs(columns) do
    for _, sign in ipairs(column) do place[sign] = c end
  end
  for i, a in ipairs(order) do
    for k = 1, i - 1 do
      local value = worth(a, order[k])
      total = total + value
      if place[a] == place[order[k]] then now = now + value end
    end
  end
  if now == total then return columns end
  local best, found, try = now, nil, {}
  local function search(i, lost) -- lost: what the signs placed so far do not share
    if total - lost <= best then return end
    if i > #order then
      best, found = total - lost, { table.unpack(try) }
      return
    end
    for c = 1, #columns do
      local free, more = true, 0
      for k = 1, i - 1 do
        if try[k] ~= c then more = more + worth(order[i], order[k])
        elseif meet(order[i], order[k], 0) then free = false break end
      end
      if free then
        try[i] = c
        search(i + 1, lost + more)
      end
    end
  end
  search(1, 0)
  if not found then return columns end
  local out = {}
  for c = 1, #columns do out[c] = {} end
  for i, sign in ipairs(order) do table.insert(out[found[i]], sign) end
  return out
end

-- Distribute the accidentals over columns, the first one next to the heads. signs:
-- { top, bottom, ... } from the highest to the lowest. The highest goes first, then
-- the lowest, and so on towards the middle. If going down the chord needs fewer
-- columns, that is used: for intervals it always gives the least number.
function M.stack(signs)
  local order, a, b = {}, 1, #signs
  while a <= b do
    order[#order + 1] = signs[a]
    if b > a then order[#order + 1] = signs[b] end
    a, b = a + 1, b - 1
  end
  local usual, least = first_fit(order), first_fit(signs)
  if #least < #usual then return share_octaves(signs, least) end
  return share_octaves(order, usual)
end

-- Ledger lines, as { y, x1, x2 }: each is as wide as the heads on or beyond it. dx: the
-- place of each head; half: half the width of a head.
function M.ledgers(positions, dx, half, extension)
  local out = {}
  for side = -1, 1, 2 do
    for line = 3, math.floor(math.max(side * positions[1], side * positions[#positions]) + 1e-6) do
      local x1, x2 = math.huge, -math.huge
      for i, y in ipairs(positions) do
        if side * y >= line - 1e-6 then x1, x2 = math.min(x1, dx[i]), math.max(x2, dx[i]) end
      end
      out[#out + 1] = { y = side * line, x1 = x1 - half - extension, x2 = x2 + half + extension }
    end
  end
  return out
end

-- The ledger lines at the height of an accidental
function M.met(sign, lines, d)
  local out = {}
  for _, line in ipairs(lines) do
    if meet(sign, { top = line.y, bottom = line.y }, d.chord_sign_clear) then out[#out + 1] = line end
  end
  return out
end

-- The right edge of an accidental that would end at x: there, or before the ledger lines
-- that it meets. sign: { top, bottom }, on the staff. Also for a note alone.
function M.before_ledgers(sign, lines, x, d)
  for _, line in ipairs(M.met(sign, lines, d)) do x = math.min(x, line.x1 - d.accidental_ledger_gap) end
  return x
end

-- Different signs at one height stand in the order of their heads, whatever the other signs
-- are. Only signs that have `head`, the place of their head, are moved; columns: from
-- M.stack, the first one next to the heads.
local function in_head_order(signs, columns)
  local groups, heights = {}, {}
  for _, sign in ipairs(signs) do
    if sign.head then
      if not groups[sign.y] then groups[sign.y], heights[#heights + 1] = {}, sign.y end
      table.insert(groups[sign.y], sign)
    end
  end
  for _, y in ipairs(heights) do
    local group, place, right = groups[y], {}, true
    table.sort(group, function(p, q) return p.head > q.head end)
    for c, column in ipairs(columns) do
      for _, sign in ipairs(column) do place[sign] = c end
    end
    for k = 2, #group do right = right and place[group[k - 1]] < place[group[k]] end
    if not right then
      for _, sign in ipairs(group) do
        local column = columns[place[sign]]
        for i, other in ipairs(column) do if other == sign then table.remove(column, i) break end end
      end
      local c = 0
      for _, sign in ipairs(group) do -- each in the next column with room for it
        local free
        repeat
          c, free = c + 1, true
          for _, other in ipairs(columns[c] or {}) do free = free and not meet(sign, other, 0) end
        until free
        columns[c] = columns[c] or {}
        table.insert(columns[c], sign)
      end
    end
  end
  return columns
end

-- Place accidentals before the heads that begin at -half and the other ones. signs: { name, y,
-- ... } from the highest to the lowest; each gets x, for its glyph. heads: { x1, top, bottom };
-- x1 is the left edge. For head, see in_head_order. Returns how far the signs reach to the left, if there are any.
function M.place_signs(signs, heads, lines, half, font, d)
  for _, sign in ipairs(signs) do
    sign.ink, sign.step = font:box(sign.name), math.floor(2 * sign.y + 0.5)
    sign.top, sign.bottom = sign.y + sign.ink.top, sign.y + sign.ink.bottom
  end
  local placed, edge = {}, nil
  for _, group in ipairs(in_head_order(signs, M.stack(signs))) do
    local x = -half - d.accidental_gap -- the right edge that all signs of the column share
    for _, sign in ipairs(group) do
      for _, head in ipairs(heads) do
        if meet(sign, head, d.chord_sign_clear) then x = math.min(x, head.x1 - d.accidental_gap) end
      end
      x = M.before_ledgers(sign, lines, x, d)
      for _, other in ipairs(placed) do
        if meet(sign, other, d.chord_sign_clear) then x = math.min(x, other.x1 - d.accidental_column_gap) end
      end
    end
    for _, sign in ipairs(group) do
      sign.x, sign.x1 = x - sign.ink.right, x - (sign.ink.right - sign.ink.left)
      placed[#placed + 1] = sign
      edge = math.max(edge or -sign.x1, -sign.x1)
    end
  end
  return edge
end

-- Arrange heads, ledger lines and accidentals of a column for a stem direction. The
-- names of the accidentals are in column.accidentals. The tables of the column are
-- replaced and not changed, because copies of the column share them.
-- shift: how far the displaced heads are from the others, to the right if positive.
function M.arrange(column, dir, shift, font, d)
  local positions, half, box = column.positions, column.head_half, column.head_box
  local displaced, dx, left, right = M.displaced(positions, dir), {}, half, half
  for i in ipairs(positions) do
    dx[i] = displaced[i] and shift or 0
    left, right = math.max(left, half - dx[i]), math.max(right, half + dx[i])
  end
  local lines = M.ledgers(positions, dx, half, font.defaults.legerLineExtension)
  column.chord = { dx = dx, dir = dir, displaced = displaced, ledgers = lines }
  column.half, column.base_ink = left, right

  local signs, heads = {}, {}
  for i = #positions, 1, -1 do
    local sign, y = column.accidentals[i], positions[i]
    if sign then signs[#signs + 1] = { i = i, name = sign.name, y = y } end
    heads[i] = { x1 = dx[i] - half, top = y + box.top, bottom = y + box.bottom }
  end
  column.base_left = math.max(left, M.place_signs(signs, heads, lines, half, font, d) or 0)
  column.accidentals = {}
  for _, sign in ipairs(signs) do column.accidentals[sign.i] = { name = sign.name, x = sign.x } end
end

-- Where the ties of a chord begin and end. All of them share these places, beyond
-- every head, ledger line, flag, dot and accidental. beside: how far those of the other
-- voice on the staff reach.
function M.tie_start(column)
  local x = math.max(column.base_ink, column.beside or 0) + 0.15
  if column.flag then x = math.max(x, column.flag.x2 + 0.15) end
  for _, line in ipairs(column.chord.ledgers) do x = math.max(x, line.x2 + 0.08) end
  for _, dot in ipairs(column.dots or {}) do x = math.max(x, dot.x2 + 0.14) end
  return x
end

function M.tie_end(column)
  local x = -column.base_left - 0.15
  for _, line in ipairs(column.chord.ledgers) do x = math.min(x, line.x1 - 0.08) end
  return x
end

-- The side of the tie of each note: the upper ones above and the lower ones below,
-- divided at the second nearest to the middle, or else in halves. The middle
-- note of an odd number goes above if it is on or above the middle line.
function M.tie_sides(positions)
  local n, best, split = #positions, math.huge, nil
  for s = 1, n - 1 do -- the lowest s notes have their ties below
    local close = positions[s + 1] - positions[s] < 1 - 1e-6
    local cost = math.abs(s - n / 2) + (close and 0 or n)
    local middle = positions[math.ceil(n / 2)]
    if cost < best - 1e-6 or cost < best + 1e-6 and middle < 0 then best, split = cost, s end
  end
  local sides = {}
  for i = 1, n do sides[i] = i > split and 1 or -1 end
  return sides
end

return M
