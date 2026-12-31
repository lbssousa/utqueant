-- utqueant/ensemble.lua: common measured lines for one voice per staff.
-- Part of uTqueanT. Copyright (C) 2026 Laercio de Sousa.
-- SPDX-License-Identifier: GPL-3.0-or-later

local breaking = require("utqueant.breaking")
local spacing = require("utqueant.spacing")
local M = {}

-- Reuse the ordinary engraving of each voice, keeping its event indices,
-- lyrics, ties and slurs local. Staff order is independent of voice order.
local function parts_for(score, options, build_columns, build_prefix)
  local parts, by_staff = {}, {}
  for i, staff in ipairs(score.staves) do
    local part = { staff = staff, syllables = {}, slurs = {}, ties = {}, marks = {}, stanzas = 0, lines = {} }
    parts[i], by_staff[staff] = part, part
  end
  for i, voice in ipairs(score.voices) do
    local part = by_staff[voice.staff]
    if part.voice then
      return nil, { origin = voice.origin, message = "four-staff engraving needs exactly one voice per staff" }
    end
    part.voice, part.index = voice, i
  end
  for _, syl in ipairs(score.syllables) do
    local part = by_staff[(syl.note or syl.bar).voice.staff]
    part.syllables[#part.syllables + 1] = syl
    part.stanzas = math.max(part.stanzas, syl.stanza)
  end
  for _, name in ipairs { "ties", "slurs", "marks" } do
    for _, item in ipairs(score[name]) do
      local list = by_staff[(item.from or item.bar).voice.staff][name]
      list[#list + 1] = item
    end
  end
  for _, part in ipairs(parts) do
    local v = part.voice
    if not v then
      return nil, { origin = part.staff.origin, message = "four-staff engraving needs exactly one voice per staff" }
    end
    local columns, extra, metrical = build_columns(v, options, part.stanzas)
    if not columns then return nil, extra end
    part.columns, part.metrical, part.indices = columns, metrical, {}
    part.ticks, part.melismas = {}, extra
    for k, col in ipairs(columns) do part.indices[col.event] = k end
    -- A shorter voice still has its clef and signature on following systems.
    local state = { clef = v.staff.clef, key = v.staff.key }
    for _, ev in ipairs(v.events) do
      if ev.kind == "clef" or ev.kind == "key" then state[ev.kind] = ev[ev.kind] end
    end
    part.empty_prefix = build_prefix(state, options.font, options.metrics)
  end
  return parts
end

-- A cut stores the last column on each staff. At a repeated section it
-- names the dividing bar, whose two views come from the usual line breaker.
local function boundaries(timeline, parts, options)
  local cuts = {}
  for t, tick in ipairs(timeline) do
    local cut = { tick = t, after = {}, penalty = options.metrics.break_mid_measure }
    local blocked, forced, attack
    for i, part in ipairs(parts) do
      local cell = tick.voices[part.index]
      if cell.held then blocked = cell.held end
      local after = #part.columns
      for _, event in ipairs(cell.events) do
        local k = part.indices[event]
        if k then part.ticks[k] = t end
        if event.kind == "note" then
          attack = true
          if t == 1 then
            after = 0
          else
            after = part.columns[k - 1].break_at or k - 1
            local prev = part.columns[after]
            if not prev.penalty then blocked = event end
            cut.penalty = math.min(cut.penalty, prev.penalty or cut.penalty)
            if prev.forced then
              forced = part.columns[k].line_break
              cut.ragged = cut.ragged or prev.ragged
            end
          end
        end
      end
      cut.after[i] = t == 1 and 0 or after
    end
    if blocked and forced then
      return nil, { origin = forced.origin,
        message = ("the line break '%s' at %s would cut a note, rest or tuplet in voice '%s'")
          :format(forced.id, tostring(tick.time), blocked.voice.id) }
    end
    if not blocked and (attack or t == #timeline) then
      cut.forced = forced ~= nil
      if t == #timeline then cut.ragged = options.ragged_last ~= false end
      if cut.forced or t == #timeline then cut.penalty = 0 end
      cuts[#cuts + 1] = cut
    end
  end
  if #cuts < 2 then return nil, { message = "the score has no notes" } end
  return cuts
end

-- Bars at a given time precede the shared attack. Each vertical slice
-- has a common staff rod and independent lyric lanes for each part.
-- spacing.place treats numeric lanes as stanzas. Interleave them by staff
-- so the ordinary bar-centering rules still apply to every lyric line.
local function lyric_lane(parts, staff, stanza)
  return (stanza - 1) * #parts + staff
end

local function add_slice(slices, entries, d, parts)
  local rod = { left = 0, right = 0, first = 0, pad = 0 }
  local slice = { lanes = { staff = rod }, body = 0, gap = 0, right = 0, rhythm_right = 0, half = 0, left = 0 }
  local prev = slices[#slices]
  for _, entry in ipairs(entries) do
    local line, k = entry.line, entry.index
    local col = line.columns[k]
    line.positions[k] = #slices + 1
    local staff = col.lanes.staff
    rod.left = math.max(rod.left, staff.left)
    rod.first = math.max(rod.first, staff.first or staff.left)
    rod.right = math.max(rod.right, staff.right)
    rod.pad = math.max(rod.pad, staff.pad or 0)
    slice.kind = col.kind
    slice.half = math.max(slice.half, col.half or 0)
    slice.left = math.max(slice.left, col.left)
    slice.right = math.max(slice.right, col.right)
    slice.rhythm_right = math.max(slice.rhythm_right, col.rhythm_right or col.right)
    slice.ends_in_clef = slice.ends_in_clef or col.ends_in_clef
    slice.lead = math.max(slice.lead or 0, col.lead or 0)
    slice.reach = math.max(slice.reach or 0, col.reach or 0)
    if col.room then slice.room = math.max(slice.room or 0, col.room) end
    if k == line[2] then
      local ending = (col.ending or 0) - (col.singleton_extra or 0)
      slice.reach = math.max(slice.reach, (col.room or 0) + ending)
    end
    if prev and line.positions[k - 1] == #slices then slice.gap = math.max(slice.gap, col.gap or 0) end
    for lane, extent in pairs(col.lanes) do
      if type(lane) == "number" then slice.lanes[lyric_lane(parts, entry.staff, lane)] = extent end
    end
    if col.kind == "bar" then
      slice.text_row = slice.text_row or col.text_row
      -- The final attack may be in a different part from the closing
      -- stroke. Preserve the measured minimum even in a compressed system.
      if col.event.type == "final" and col.event.span == "group" and prev and prev.kind == "note" then
        rod.pad = math.max(rod.pad, d.measured_bar_before_min)
      end
      if col.event.span == "group" or col.event.span == "mensurstrich" then
        for _, stroke in ipairs(col.bar.strokes) do
          slice.stroke_left = math.max(slice.stroke_left or 0, -stroke.x1)
          slice.stroke_right = math.max(slice.stroke_right or 0, stroke.x2)
        end
      end
    end
  end
  -- A long stroke crosses all lyric bands except those below the
  -- lowest staff. Keep neighbouring texts clear of the stroke itself.
  if slice.stroke_left then
    for i = 1, #parts - 1 do
      for stanza = 1, parts[i].stanzas do
        local lane = lyric_lane(parts, i, stanza)
        slice.lanes[lane] = slice.lanes[lane] or {
          left = slice.stroke_left, right = slice.stroke_right, pad = d.word_pad,
        }
        slice.text_row = true
      end
    end
  end
  if prev then
    slice.body = prev.rhythm_right + rod.left
    if slice.gap == 0 then slice.gap = d.measured_pad_min end
  end
  slices[#slices + 1] = slice
end

-- Measure a proposed system using the actual line-end variants of signs,
-- flags and accidentals. Keep the mapping back to each part's own columns.
local function candidate(parts, a, b, options, prepare_row)
  local lines, ticks, slices = {}, {}, {}
  local starts = { staff = 0 }
  for i, part in ipairs(parts) do
    local first, last, row = 1, 0, {}
    if a.after[i] < b.after[i] then
      first, last, row = breaking.line_view(part.columns, a.after[i], b.after[i])
    end
    local line = { first, last, positions = {}, columns = row, prefix = part.empty_prefix }
    lines[i] = line
    if first <= last then
      line.columns, line.groups = prepare_row(row, first, last, a.tick > 1, part.metrical, options)
      line.prefix = line.columns[first].prefix
    end
    starts.staff = math.max(starts.staff, line.prefix.starts.staff)
    local prev_tick, ordinal
    for k = first, last do
      local t = part.ticks[k]
      local tick = ticks[t] or { bars = {}, notes = {} }
      ticks[t] = tick
      local entries = tick.notes
      if line.columns[k].kind == "bar" then
        ordinal = t == prev_tick and ordinal + 1 or 1
        prev_tick = t
        tick.bars[ordinal] = tick.bars[ordinal] or {}
        entries = tick.bars[ordinal]
      end
      entries[#entries + 1] = { line = line, index = k, staff = i }
    end
  end
  for t = a.tick, b.tick do
    local tick = ticks[t]
    if tick then
      local first, text = #slices + 1
      for _, bars in ipairs(tick.bars) do
        add_slice(slices, bars, options.metrics, parts)
        text = text or slices[#slices].text_row
      end
      if text then
        for k = first, #slices do slices[k].text_row = true end
      end
      if #tick.notes > 0 then add_slice(slices, tick.notes, options.metrics, parts) end
    end
  end
  return slices, starts, lines
end

-- Dynamic programming over legal common boundaries. Only a chosen system
-- is justified, once, with the same stretch factor for all voices.
local function choose(parts, cuts, options, prepare_row)
  local best, width = { [1] = { cost = 0 } }, options.width
  local needed
  for i = 1, #cuts - 1 do
    if best[i] then
      for j = i + 1, #cuts do
        local cut = cuts[j]
        local slices, starts = candidate(parts, cuts[i], cut, options, prepare_row)
        local _, w0 = spacing.place(slices, 1, #slices, 0, starts)
        if w0 <= width + 1e-6 then
          local _, w1 = spacing.place(slices, 1, #slices, 1, starts)
          local _, w2 = spacing.place(slices, 1, #slices, 2, starts)
          local cost = best[i].cost + breaking.cost(width, w0, w1, w2, cut.ragged, cut.penalty)
          if not best[j] or cost < best[j].cost then best[j] = { cost = cost, before = i } end
        else
          needed = w0
          -- A closing courtesy or a singleton flag may be absent on a
          -- longer candidate. Only the fixed interior is a lower bound.
          if #slices > 3 then
            local _, interior = spacing.place(slices, 1, #slices - 2, 0, starts)
            if interior > width + options.metrics.line_right then break end
          end
        end
        if cut.forced then break end
      end
    end
  end
  if not best[#cuts] then
    return nil, { message = ("the music between common breaks needs %.1f staff spaces, but the line has %.1f")
      :format(needed or 0, width) }
  end
  local j = #cuts
  while j > 1 do
    local i = best[j].before
    local slices, starts, lines = candidate(parts, cuts[i], cuts[j], options, prepare_row)
    local xs, natural = spacing.place(slices, 1, #slices, 1, starts)
    local stretch = 1
    if not cuts[j].ragged or natural > width then
      xs, stretch = spacing.justify(slices, 1, #slices, width, starts)
      natural = width
    end
    for p, line in ipairs(lines) do
      line.xs, line.width, line.stretch = {}, natural, stretch
      for k = line[1], line[2] do line.xs[k] = xs[line.positions[k]] end
      table.insert(parts[p].lines, 1, line)
    end
    j = i
  end
  return true
end

-- Coordinates are local until all staff extents (including lyrics and
-- curves) are known. The first staff's middle line remains at zero.
local function translate(op, dy)
  for _, field in ipairs { "y", "y1", "y2", "top", "bottom" } do
    if op[field] then op[field] = op[field] + dy end
  end
  for _, field in ipairs { "points", "hole", "outer", "inner" } do
    local points = op[field]
    if points then
      for j = 2, #points, 2 do points[j] = points[j] + dy end
    end
  end
end

local function assemble(parts, score, index, padding)
  local first = parts[1].systems[index]
  local system = { ops = {}, width = first.width, stretch = first.stretch, top = first.top }
  local y = { 0 }
  for i, part in ipairs(parts) do
    local staff = part.systems[index]
    if i > 1 then y[i] = math.min(y[i - 1] - 10, system.bottom - 2 - staff.top) end
    system.bottom = y[i] + staff.bottom
  end
  -- Two bars in different voices can share the same slice. A second
  -- bar at the same time on one staff belongs to a different slice.
  local function position(part, id)
    return part.lines[index].positions[part.indices[score.ids[id]]]
  end
  local covered, interruptions = {}, {}
  for i, part in ipairs(parts) do
    for _, op in ipairs(part.systems[index].ops) do
      local bar = op.role == "bar" and score.ids[op.id]
      if bar and bar.span == "group" and op.op == "rule" then covered[tostring(bar.time)] = true end
      if op.bar and op.role == "syllable" then
        local at = position(part, op.bar)
        local gaps = interruptions[at] or {}
        interruptions[at] = gaps
        local baseline = op.y + y[i]
        gaps[#gaps + 1] = {
          top = baseline + op.text.height + padding,
          bottom = baseline - op.text.depth - padding,
        }
      end
    end
  end
  local function append(op) system.ops[#system.ops + 1] = op end
  local function segment(op, bottom, top)
    if top <= bottom then return end
    local size = op.x2 - op.x1
    if op.dotted and top - bottom < size then return end
    local n = op.dotted and math.max(2, math.floor((top - bottom) / 0.5 + 0.5) + 1) or 1
    for j = 1, n do
      local y1 = n == 1 and bottom or bottom + (top - bottom - size) * (j - 1) / (n - 1)
      append { op = "rule", role = "bar", id = op.id, staff = op.staff, variant = op.variant,
        x1 = op.x1, x2 = op.x2, y1 = y1, y2 = n == 1 and top or y1 + size }
    end
  end
  local function span(part, op, bottom, top)
    -- The syllables under this bar are emitted in stanza order, from
    -- the highest to the lowest. Overlapping gaps leave no segment.
    for _, gap in ipairs(interruptions[position(part, op.id)] or {}) do
      if gap.bottom < top and gap.top > bottom then
        segment(op, gap.top, top)
        top = gap.bottom
      end
    end
    segment(op, bottom, top)
  end
  for i, part in ipairs(parts) do
    for _, op in ipairs(part.systems[index].ops) do
      translate(op, y[i])
      op.staff = part.staff.id
      local bar = op.role == "bar" and score.ids[op.id]
      if bar and op.op == "rule" and bar.span == "group" then
        span(part, op, y[#parts] - 2, y[1] + 2)
      elseif bar and op.op == "rule" and bar.span == "mensurstrich" then
        for j = 1, #parts - 1 do
          span(part, op, y[j + 1] + 2, y[j] - 2)
        end
      elseif not (bar and bar.auto and covered[tostring(bar.time)]) then
        append(op)
      end
    end
  end
  return system
end

function M.score(score, options, build_columns, build_prefix, prepare_row, render_lines)
  local parts, problem = parts_for(score, options, build_columns, build_prefix)
  if not parts then return nil, problem end
  local cuts, err = boundaries(score.timeline, parts, options)
  if not cuts then return nil, err end
  local ok, issue = choose(parts, cuts, options, prepare_row)
  if not ok then return nil, issue end
  for _, part in ipairs(parts) do
    options.melismas = part.melismas
    part.systems = render_lines(part, options, part.voice, part.columns, part.metrical, part.lines)
  end
  local systems = {}
  for i in ipairs(parts[1].systems) do systems[i] = assemble(parts, score, i, options.bar_text_padding) end
  return systems
end

return M
