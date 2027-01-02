-- utqueant/breaking.lua: chooses the line breaks of a whole score.
-- Part of uTqueanT. Copyright (C) 2026 Laercio de Sousa.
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
--
-- A reciting note whose text can go on over several lines has
--   parts = { places = function(from, room), column = function(from, to, base), penalty, white }.
-- places gives the places inside the text where the line can end, from the narrowest one,
-- if it begins after the place `from`; nil is the beginning of the text. Each has a name
-- and a number of words. column gives what a line has of the note, up to the place `to`, or
-- to the end if it is nil; base: the column of the note on this line, if it is another. A
-- line that ends or begins inside the text has the note, under the same index. white: how
-- much white at the end of a line that nothing stretches is as bad as twice the natural
-- distances.
--
-- The line has the columns after `before` up to `after`. from: it begins at this place in
-- the text of the column before + 1; to: it ends at this one in that of the column after.
local function line_view(columns, before, after, from, to)
  local opened, closed = not from and columns[before] and columns[before].split, after and columns[after].split
  if from or to then
    local view = {}
    for k, column in pairs(opened and opened.opening or {}) do view[k] = column end
    if from then view[before + 1] = columns[before + 1].parts.column(from, after == before + 1 and to or nil) end
    if to and not (from and after == before + 1) then view[after] = columns[after].parts.column(nil, to, view[after]) end
    local closing = closed and closed.closing
    if closing then for k = closing.first, closing.last do view[k] = closing[k] end end
    return opened and before or before + 1, closed and (closing and closing.last or after - 1) or after, setmetatable(view, { __index = columns })
  end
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

-- Shared by single-staff and synchronised line breaking.
M.line_view = line_view

function M.cost(target, w0, w1, w2, ragged, penalty)
  local bad = ragged and w1 <= target and 0 or badness(stretch_for(target, w0, w1, w2))
  return (10 + bad + penalty) ^ 2
end

-- options: target (width), starts (per lane; a column with starts of its own
-- prevails for the lines that begin with it),
-- ragged_last (default true).
-- columns[k].penalty is the cost of breaking after column k; nil forbids it,
-- and columns[k].forced makes it mandatory; with ragged too, the line that ends
-- there is not stretched, as the last one.
-- cuts_tie: a break after this column cuts a tie, which costs options.break_tie more. begins:
-- a note begins here, and does not only go on from a tie. A line after such a break on which
-- no note begins costs options.tie_alone more.
-- Returns a list of { first, last, columns = those of the line, ragged, opened }, with
-- its total cost, or nil, k, width when column k starts a piece that cannot fit. Two lines
-- share the index of a divided bar, each with its own part of it, and so do lines
-- with the text of one reciting note: opened says that a line begins inside such a text.
function M.choose(columns, options)
  local n = #columns
  local target, starts = options.target, options.starts
  local function ragged(k)
    if k == n then return options.ragged_last ~= false end
    return columns[k].forced and columns[k].ragged or false
  end
  -- The best way to every place where a line can begin: { cost, start, at, previous }, after
  -- the column `start` or, with `at`, at this place in the text of the column after it.
  local best = { [0] = { cost = 0, start = 0 } }
  local inside = {} -- the places in the text of a column: by name, and as a list
  local last -- the last one from which lines were tried
  local function reach(found, name, cost, start, at, previous)
    local state = found[name]
    if not state then
      state = { cost = math.huge }
      found[name] = state
      if at then found[#found + 1] = state end
    end
    if cost < state.cost then state.cost, state.start, state.at, state.previous = cost, start, at, previous end
  end

  -- The lines that end inside the text of the column k. from: they begin in it too.
  -- only: no other column comes before k on this line.
  local function end_inside(origin, k, column, states, from, only)
    local parts = column.parts
    local places = parts.places(from, target)
    inside[k] = inside[k] or {}
    -- When only the text is on the line, more words are always better.
    local first, final, step = 1, #places, 1
    if only then first, final, step = #places, 1, -1 end
    for i = first, final, step do
      local piece = parts.column(from, places[i], not from and column or nil)
      local w0 = spacing.width_with_note(states[1], piece)
      if w0 > target + 1e-6 then
        if i == 1 then origin.needed = origin.needed or w0 end
        if not only then break end
      else
        local w1, w2 = spacing.width_with_note(states[2], piece), spacing.width_with_note(states[3], piece)
        local bad
        if w2 - w0 <= 1e-9 then bad = math.min(100 * ((target - w0) / parts.white) ^ 2, 1e6)
        else bad = badness(stretch_for(target, w0, w1, w2)) end
        reach(inside[k], places[i].name, origin.cost + (10 + bad + parts.penalty) ^ 2, k - 1, places[i], origin)
        if only then break end
      end
    end
  end

  local function try(origin)
    last = origin
    local start = origin.start
    local states, kept = {}, {}
    local first, _, line = line_view(columns, start, nil, origin.at)
    local alone = not origin.at and start > 0 and columns[start].cuts_tie and options.tie_alone or 0
    for i, s in ipairs(samples) do states[i] = spacing.start(s, line[first].starts or starts) end
    for k = first, n do
      local column = line[k]
      local split = column.split
      if column.begins then alone = 0 end
      if column.parts then end_inside(origin, k, column, states, k == start + 1 and origin.at or nil, k == first) end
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
          origin.needed = origin.needed or w0
          -- what only ends this line, such as a courtesy sign, is not in a longer one
          local passed = split and spacing.width(states[1]) or w0
          if passed - (columns[k].ending or 0) > target + 1e-6 or columns[k].forced then break end
          goto continue
        end
        w1, w2 = w1 or spacing.width(states[2]), w2 or spacing.width(states[3])
        local penalty = final and 0 or columns[k].forced and 0 or columns[k].penalty + (columns[k].cuts_tie and options.break_tie or 0)
        reach(best, k, origin.cost + M.cost(target, w0, w1, w2, ragged(k), penalty + alone), k, nil, origin)
        if columns[k].forced then break end
      end
      ::continue::
    end
  end

  for start = 0, n - 1 do
    if best[start] then try(best[start]) end
    local waiting = inside[start + 1] or {}
    while #waiting > 0 do -- a line goes from fewer words to more
      local fewest = 1
      for i, state in ipairs(waiting) do
        if state.at.words < waiting[fewest].at.words then fewest = i end
      end
      try(table.remove(waiting, fewest))
    end
  end
  if not best[n] then return nil, last.start + 1, last.needed end

  local lines, state = { cost = best[n].cost }, best[n]
  while state.previous do
    local previous = state.previous
    local ending = state.at and state.start + 1 or state.start
    local first, final, line = line_view(columns, previous.start, ending, previous.at, state.at)
    table.insert(lines, 1, {
      first, final, columns = line, ragged = not state.at and ragged(ending), opened = previous.at and true,
    })
    state = previous
  end
  return lines
end

return M
