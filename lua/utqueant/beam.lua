-- utqueant/beam.lua: automatic and manual beaming for measured music.
-- Part of uTqueanT. Copyright (C) 2026 Laercio de Sousa.
-- SPDX-License-Identifier: GPL-3.0-or-later

-- Pure Lua: no TeX API calls. Uses exact rational offsets from fraction.lua
-- to group beamable notes (8th..64th), then computes stem directions, damped
-- and wedge-avoiding beam slopes, stem lengths, secondary beams, and fractional
-- beamlets from true justified column x-coordinates.

local fraction = require("utqueant.fraction")
local bars = require("utqueant.bars")
local meter = require("utqueant.meter")
local pitch = require("utqueant.pitch")
local chord = require("utqueant.chord")

local M = {}

local ZERO = fraction.new(0, 1)
local HALF = fraction.new(1, 2)
local QUARTER = fraction.new(1, 4)
local EIGHTH = fraction.new(1, 8)
local SIXTEENTH = fraction.new(1, 16)
local THREE_EIGHTHS = fraction.new(3, 8)
local FIVE_EIGHTHS = fraction.new(5, 8)

local LEVEL_MAP = { [8] = 1, [16] = 2, [32] = 3, [64] = 4 }

-- Number of beam levels for a notehead value (8 -> 1, 16 -> 2, 32 -> 3, 64 -> 4, else 0).
function M.levels(head)
  return head and LEVEL_MAP[head] or 0
end

-- Whether an event is eligible to participate in a beam.
function M.is_beamable(event)
  return event ~= nil
    and event.kind == "note"
    and not event.rest
    and event.role ~= "recite"
    and M.levels(event.head) > 0
end

-- Exact integer bucket index floor(offset / span) for non-negative rationals.
local function bucket(offset, span)
  return (offset.n * span.d) // (offset.d * span.n)
end

-- Annotate every note/rest event in a voice with its active meter, measure id,
-- and exact rational measure-relative offset. Pickups (\partial of duration P
-- in a bar of duration M) occupy [M - P, M). A chant division inside a measure (see
-- auto_bars in model.lua) divides beams, but the count goes on. bar_before: per note, a
-- bar of the other voice of the staff: true, or "inside" for such a division. A note of an
-- organ that begins a measure without a bar there (restarts) is like one after such a bar.
function M.annotate(voice, bar_before)
  local info = { measures = {} }
  local active_meter = voice.staff.meter
  local partial = voice.staff.partial
  local measure_id = 1
  local measure_info = { meter = active_meter, half0_16th = false, half1_16th = false }
  info.measures[measure_id] = measure_info
  local pos = (active_meter and partial) and (active_meter.duration - partial.duration) or ZERO
  local seen_note = false

  local function new_measure(m)
    measure_id = measure_id + 1
    measure_info = { meter = m, half0_16th = false, half1_16th = false }
    info.measures[measure_id] = measure_info
    pos = ZERO
  end

  for _, event in ipairs(voice.events) do
    if event.kind == "meter" then
      if not meter.equal(event.meter, active_meter) then
        active_meter = event.meter
        if seen_note then
          new_measure(active_meter)
        else
          measure_info.meter = active_meter
          pos = partial and (active_meter.duration - partial.duration) or ZERO
        end
      end
    elseif event.kind == "bar" then
      if (event.restarts or bars.is_visible(event.type) and not event.inside) and seen_note then
        new_measure(active_meter)
      end
    elseif event.kind == "note" then
      local shared_bar = event.restarts or bar_before and bar_before[event]
      if shared_bar == true and seen_note then new_measure(active_meter) end
      seen_note = true
      info[event] = {
        shared_bar = shared_bar,
        meter = active_meter,
        offset = pos,
        duration = event.duration,
        measure_id = measure_id,
      }
      if not event.rest and event.head and event.head >= 16 then
        if pos < HALF then
          measure_info.half0_16th = true
        else
          measure_info.half1_16th = true
        end
      end
      pos = pos + event.duration
    end
  end
  return info
end

-- Whether meter `m` is compound (numerator > 3, divisible by 3, denominator >= 4).
local function is_compound(m)
  return m ~= nil and m.num > 3 and m.num % 3 == 0 and m.den >= 4
end

-- Primary automatic beam group bucket for an offset in a measure.
local function primary_bucket(m, offset, m_info)
  if not m then
    return bucket(offset, QUARTER)
  end
  local num, den = m.num, m.den
  if num == 4 and den == 4 then
    local half_idx = offset < HALF and 0 or 1
    local has_16th
    if half_idx == 0 then
      has_16th = m_info.half0_16th
    else
      has_16th = m_info.half1_16th
    end
    if has_16th then
      return half_idx * 10 + bucket(offset, QUARTER)
    end
    return half_idx * 10
  elseif num == 2 and den == 4 then
    if m_info.half0_16th or m_info.half1_16th then
      return bucket(offset, QUARTER)
    end
    return 0
  elseif num == 3 and den == 4 then
    return bucket(offset, QUARTER)
  elseif num == 2 and den == 2 then
    return bucket(offset, HALF)
  elseif (num == 2 or num == 3) and den == 8 then
    return 0
  elseif num == 4 and den == 8 then
    return bucket(offset, QUARTER)
  elseif is_compound(m) then
    return bucket(offset, fraction.new(3, den))
  elseif num == 3 and den == 2 then
    return bucket(offset, HALF)
  elseif num == 5 and den == 4 then
    return bucket(offset, QUARTER)
  elseif num == 5 and den == 8 then
    return offset < THREE_EIGHTHS and 0 or 1
  elseif num == 7 and den == 8 then
    if offset < THREE_EIGHTHS then return 0
    elseif offset < FIVE_EIGHTHS then return 1
    else return 2 end
  elseif den <= 4 then
    return bucket(offset, fraction.new(1, den))
  else
    return bucket(offset, QUARTER)
  end
end

-- Secondary beam subdivision bucket for beam level k >= 2.
-- Compound meters break k > levels(den) at 1/den; simple meters with den == 8
-- break k >= 2 at 1/8; simple meters with den <= 4 (and meterless) break
-- k == 2 at 1/4 and k >= 3 at 1/8.
local function secondary_bucket(m, offset, level)
  if level < 2 then return 0 end
  if not m then
    return bucket(offset, level >= 3 and EIGHTH or QUARTER)
  end
  local num, den = m.num, m.den
  if is_compound(m) then
    local sub_level = M.levels(den)
    if level > sub_level then
      return bucket(offset, fraction.new(1, den))
    end
    return 0
  elseif (num == 2 or num == 3 or num == 4 or num == 5 or num == 7) and den == 8 then
    return bucket(offset, EIGHTH)
  elseif den <= 4 then
    return bucket(offset, level >= 3 and EIGHTH or QUARTER)
  else
    local sub_level = M.levels(den)
    if level > sub_level then
      return bucket(offset, fraction.new(1, den))
    end
    return 0
  end
end

-- Subdivide a contiguous automatic-beam run of items (each having an event) into
-- beam groups of length >= 2 according to the active meter.
local function split_auto_run(run, metrical, out_groups)
  if #run < 2 then return end
  local cur, cur_key, cur_mid, cur_meter
  local function flush()
    if cur and #cur >= 2 then
      out_groups[#out_groups + 1] = {
        items = cur, manual = nil, meter = cur_meter, measure_id = cur_mid,
      }
    end
    cur, cur_key = nil, nil
  end
  for _, item in ipairs(run) do
    local meta = metrical[item.event]
    local m = meta and meta.meter or nil
    local m_id = meta and meta.measure_id or 1
    local m_info = metrical.measures[m_id] or {}
    -- A tuplet supplies its own grouping even inside a larger metrical bucket.
    local key = item.event.tuplet or primary_bucket(m, meta and meta.offset or ZERO, m_info)
    if cur and cur_mid == m_id and cur_key == key then
      cur[#cur + 1] = item
    else
      flush()
      cur, cur_key, cur_mid, cur_meter = { item }, key, m_id, m
    end
  end
  flush()
end

-- Partition a maximal unbroken run of beamable items (no barlines, rests,
-- non-beamable notes, clef/key/meter changes, or line breaks inside) into
-- manual and automatic beam groups.
local function partition_run(run, metrical, auto_beam, out_groups)
  local i, n = 1, #run
  while i <= n do
    local tag = run[i].event.beam
    if tag == "none" then
      i = i + 1
    elseif tag then
      local j = i
      while j < n and run[j + 1].event.beam == tag do j = j + 1 end
      if j > i then
        local items = {}
        for p = i, j do items[#items + 1] = run[p] end
        local meta = metrical[items[1].event]
        out_groups[#out_groups + 1] = {
          items = items, manual = tag,
          meter = meta and meta.meter or nil,
          measure_id = meta and meta.measure_id or 1,
        }
      end
      i = j + 1
    else
      local j = i
      while j < n and run[j + 1].event.beam == nil do j = j + 1 end
      if auto_beam and j > i then
        local slice = {}
        for p = i, j do slice[#slice + 1] = run[p] end
        split_auto_run(slice, metrical, out_groups)
      end
      i = j + 1
    end
  end
end

-- Group stem direction: furthest note from centre line (y = 0) decides;
-- ties broken by majority of notes above vs below y = 0, then downward (-1).
function M.group_direction(positions)
  local max_above, max_below = 0, 0
  local n_above, n_below = 0, 0
  for _, y in ipairs(positions) do
    if y > 0 then
      if y > max_above then max_above = y end
      n_above = n_above + 1
    elseif y < 0 then
      if -y > max_below then max_below = -y end
      n_below = n_below + 1
    end
  end
  if max_above > max_below + 1e-9 then return -1 end
  if max_below > max_above + 1e-9 then return 1 end
  if n_below > n_above then return 1 end
  return -1
end

-- Score-level beam prediction before line breaking, so columns predicted to be
-- beamed do not reserve phantom flag overhang or shift dots past phantom flags.
-- Explicit line breaks (\scorebreak) flush the run so forced-break singletons
-- reserve their true flag overhang and dot shift during line breaking.
-- skip_events (optional map event -> true): events forced to reserve flagged widths.
-- Returns map event -> { dir = +1|-1, first = bool, last = bool }.
function M.group_events(voice, states, carried, metrical, options, skip_events)
  local auto_beam = options.auto_beam ~= false
  local groups, run = {}, {}
  local function flush()
    if #run >= 2 then partition_run(run, metrical, auto_beam, groups) end
    run = {}
  end
  for _, event in ipairs(voice.events) do
    if event.kind == "bar" or event.kind == "break" then
      flush()
    elseif event.kind == "note" then
      if carried[event] or metrical[event].shared_bar then flush() end
      if M.is_beamable(event) then
        run[#run + 1] = { event = event }
      else
        flush()
      end
    end
  end
  flush()

  local predicted = {}
  for _, group in ipairs(groups) do
    local positions = {}
    for _, item in ipairs(group.items) do
      for _, p in ipairs(item.event.pitches) do
        positions[#positions + 1] = pitch.position(p, states[item.event].clef)
      end
    end
    local dir = options.voice_dir or M.group_direction(positions)
    local count = #group.items
    for i, item in ipairs(group.items) do
      if not (skip_events and skip_events[item.event]) then
        predicted[item.event] = { dir = dir, first = (i == 1), last = (i == count) }
      end
    end
  end
  return predicted
end

-- True beam grouping for one rendered line columns[first..last].
-- Returns groups list (each with indices = { k1, k2, ... }) and map k -> group.
function M.group_line(columns, first, last, metrical, options)
  local auto_beam = options.auto_beam ~= false
  local raw_groups, run = {}, {}
  local function flush()
    if #run >= 2 then partition_run(run, metrical, auto_beam, raw_groups) end
    run = {}
  end
  for k = first, last do
    local col = columns[k]
    if col.kind == "bar" then
      flush()
    elseif col.kind == "note" then
      if k > first and (metrical[col.event].shared_bar or col.signs and #col.signs > 0) then flush() end
      if M.is_beamable(col.event) then
        run[#run + 1] = { k = k, event = col.event }
      else
        flush()
      end
    else
      flush()
    end
  end
  flush()

  local groups, in_group = {}, {}
  for _, g in ipairs(raw_groups) do
    local indices = {}
    for i, item in ipairs(g.items) do
      indices[i] = item.k
      in_group[item.k] = g
    end
    g.indices = indices
    groups[#groups + 1] = g
  end
  return groups, in_group
end

-- Check whether a group is concave (an inner note is strictly more extreme in
-- the stem direction than both outer notes) or has equal outer pitches.
local function is_horizontal(positions, dir)
  local n = #positions
  local y1, yn = positions[1], positions[n]
  if math.abs(yn - y1) < 1e-6 then return true end
  local extreme = math.max(dir * y1, dir * yn)
  for i = 2, n - 1 do
    if dir * positions[i] > extreme + 1e-6 then return true end
  end
  return false
end

-- Staff-line sliver and wedge penalty for a beam segment at outer edge y_o1..y_o2,
-- inner edge y_i1..y_i2, with slope `slope` and staff line half-thickness `slh`.
local function line_collision_cost(y_o1, y_o2, bt, dir, slope, slh, weight)
  local hi1, lo1 = dir == 1 and y_o1 or (y_o1 + bt), dir == 1 and (y_o1 - bt) or y_o1
  local hi2, lo2 = dir == 1 and y_o2 or (y_o2 + bt), dir == 1 and (y_o2 - bt) or y_o2
  local y_min = math.min(lo1, lo2)
  local y_max = math.max(hi1, hi2)
  if y_max < -2.35 or y_min > 2.35 then return 0 end

  local cost = 0
  for line = -2, 2 do
    if math.abs(slope) < 1e-6 then
      -- Horizontal beam: straddling a line, sitting on it, or hanging from it are good;
      -- leaving a narrow white sliver between an edge and a staff line is bad.
      local d_hi = math.abs(hi1 - line)
      local d_lo = math.abs(lo1 - line)
      local sit = math.abs(lo1 - (line - slh)) < 0.03 or math.abs(lo1 - line) < 0.03
      local hang = math.abs(hi1 - (line + slh)) < 0.03 or math.abs(hi1 - line) < 0.03
      local straddle = lo1 <= line - 0.10 and hi1 >= line + 0.10
      if not (sit or hang or straddle) then
        if d_hi > 0.02 and d_hi < 0.23 then
          cost = cost + weight * (1.0 - math.abs(d_hi - 0.125) / 0.11)
        end
        if d_lo > 0.02 and d_lo < 0.23 then
          cost = cost + weight * (1.0 - math.abs(d_lo - 0.125) / 0.11)
        end
      end
    else
      -- Sloped beam: penalise narrow acute wedges and grazing endpoints near staff lines.
      for _, edge in ipairs { { hi1, hi2 }, { lo1, lo2 } } do
        local e1, e2 = edge[1], edge[2]
        local d1, d2 = math.abs(e1 - line), math.abs(e2 - line)
        if d1 > 0.02 and d1 < 0.21 then
          cost = cost + weight * 0.65 * (1.0 - math.abs(d1 - 0.115) / 0.10)
        end
        if d2 > 0.02 and d2 < 0.21 then
          cost = cost + weight * 0.65 * (1.0 - math.abs(d2 - 0.115) / 0.10)
        end
        -- Edge crosses a staff line inside the beam span at a shallow angle
        if (e1 - line) * (e2 - line) < 0 then
          local near = math.min(d1, d2)
          if near < 0.22 then
            cost = cost + weight * 0.8 * (1.0 - near / 0.22)
          end
          if math.abs(slope) < 0.12 then
            cost = cost + weight * 0.5 * (1.0 - math.abs(slope) / 0.12)
          end
        end
      end
    end
  end
  return cost
end

-- Build a 4-corner parallelogram beam polygon from x_left to x_right at level k.
local function make_beam_poly(x_left, x_right, sx1, y0, slope, dir, level, bt, bs, meta)
  local off = (level - 1) * (bt + bs)
  local yo1 = y0 + slope * (x_left - sx1) - dir * off
  local yo2 = y0 + slope * (x_right - sx1) - dir * off
  local yi1 = yo1 - dir * bt
  local yi2 = yo2 - dir * bt
  local points = { x_left, yo1, x_right, yo2, x_right, yi2, x_left, yi1 }
  return {
    op = "polygon",
    x = x_left, y = yo1,
    points = points,
    x1 = x_left, x2 = x_right,
    bottom = math.min(yo1, yo2, yi1, yi2),
    top = math.max(yo1, yo2, yi1, yi2),
    role = "beam",
    beam_level = level,
    fractional = meta.fractional,
    first = meta.first,
    last = meta.last,
    direction = dir == 1 and "up" or "down",
    slope = slope,
    manual = meta.manual,
  }
end

-- The direction of a beam on its line, from all of its notes. The heads of a chord
-- are arranged for the direction of the whole beam before the lines are known,
-- so a beam with chords keeps it when a line break divides it.
function M.line_direction(group, columns)
  local first = columns[group.indices[1]]
  if first.voice_dir then return first.voice_dir end
  local positions, chords, predicted = {}, false, nil
  for _, k in ipairs(group.indices) do
    local col = columns[k]
    for _, y in ipairs(col.positions) do positions[#positions + 1] = y end
    chords = chords or col.chord ~= nil
    predicted = predicted or col.beamed_pred and col.stem.dir
  end
  return chords and predicted or M.group_direction(positions)
end

-- Compute full geometry (direction, slope, y0, stems, primary/secondary/fractional
-- beam polygons) for a single beam group on a justified line.
function M.layout_group(group, columns, xs, metrical, font, d)
  local indices = group.indices
  local n = #indices
  local bt = font.defaults.beamThickness
  local bs = font.defaults.beamSpacing
  local step = bt + bs
  local stem_t = font.defaults.stemThickness
  local slh = font.defaults.staffLineThickness / 2

  local positions, levs, max_L = {}, {}, 1
  local all_outside = true
  local dir = M.line_direction(group, columns)
  for i = 1, n do
    local col = columns[indices[i]]
    positions[i] = chord.tip(col.positions, dir) -- the note nearest to the beam
    levs[i] = M.levels(col.event.head)
    if levs[i] > max_L then max_L = levs[i] end
  end

  for i = 1, n do
    if dir * positions[i] >= -2 then all_outside = false end
  end

  -- Exact stem x coordinates and notehead stem attachment y coordinates.
  local sx, stem_x1, stem_x2, stem_y0 = {}, {}, {}, {}
  for i = 1, n do
    local k = indices[i]
    local col, x_col = columns[k], xs[k]
    local y = chord.root(col.positions, dir)
    local size = col.scale or 1
    local gx = x_col - col.head_half - col.head_box.left
    if dir == 1 then
      local anchor = font:anchor(col.glyph, "stemUpSE") or { col.font_box.right, 0 }
      stem_x2[i] = gx + anchor[1] * size
      stem_x1[i] = stem_x2[i] - stem_t
      stem_y0[i] = y + anchor[2] * size
    else
      local anchor = font:anchor(col.glyph, "stemDownNW") or { col.font_box.left, 0 }
      stem_x1[i] = gx + anchor[1] * size
      stem_x2[i] = stem_x1[i] + stem_t
      stem_y0[i] = y + anchor[2] * size
    end
    sx[i] = (stem_x1[i] + stem_x2[i]) / 2
  end

  local dx = math.max(sx[n] - sx[1], 1e-6)
  local dy = positions[n] - positions[1]
  local max_slope = d.beam_max_slope or 0.25
  local max_rise = d.beam_max_rise or 1.5
  local horizontal = is_horizontal(positions, dir)
  local target_slope = 0
  if not horizontal then
    local sign = dy > 0 and 1 or -1
    local damped_rise = sign * math.min(math.abs(dy) * 0.55, max_rise)
    target_slope = math.max(-max_slope, math.min(max_slope, damped_rise / dx))
  end

  -- Hard minimum and ideal primary stem lengths (measured from notehead center
  -- to primary beam outer edge), guaranteeing >= 1.5 spaces clear bare stem
  -- between notehead edge (0.5) and innermost beam edge, and >= 2.5 for L = 1.
  local beam_stack = bt + (max_L - 1) * step
  local min_stem = beam_stack + 2.0
  local ideal_stem = (d.stem_length or 3.5) + math.max(0, max_L - 2) * step

  -- Candidate slopes: strictly 0 when horizontal; otherwise around target_slope.
  local cand_slopes = {}
  if horizontal then
    cand_slopes[1] = 0
  else
    local sign = target_slope > 0 and 1 or -1
    cand_slopes[#cand_slopes + 1] = target_slope
    for step_idx = -4, 4 do
      if step_idx ~= 0 then
        local s = target_slope + step_idx * 0.025
        if s * sign >= 0 and math.abs(s) <= max_slope + 1e-9 and math.abs(s * dx) <= max_rise + 1e-9 then
          cand_slopes[#cand_slopes + 1] = s
        end
      end
    end
  end

  -- Score candidate (y0, slope) pairs to balance ideal stem length, ideal slope,
  -- and staff-line sliver/wedge avoidance.
  local best_cost, best_y0, best_slope = math.huge, nil, 0
  local bx1, bx2 = stem_x1[1], stem_x2[n]

  -- Collect horizontal/vertical obstacles (accidentals, noteheads, augmentation dots)
  -- overlapping [bx1, bx2] so sloped beams never collide with tall accidentals or dots.
  local obs_clear = d.beam_obstacle_clear or 0.25
  local obstacles = {}
  local function local_beam_stack(ox1, ox2)
    local lvl = 1
    for j = 1, n - 1 do
      if stem_x1[j] <= ox2 and stem_x2[j + 1] >= ox1 then
        local span_l = math.max(levs[j], levs[j + 1])
        if span_l > lvl then lvl = span_l end
      end
    end
    return bt + (lvl - 1) * step
  end
  local function add_obstacle(x1, x2, edge)
    local ox1, ox2 = math.max(x1, bx1), math.min(x2, bx2)
    if ox2 > ox1 + 1e-9 then
      obstacles[#obstacles + 1] = {
        x1 = ox1, x2 = ox2, edge = edge, stack = local_beam_stack(ox1, ox2),
      }
    end
  end
  for i = 1, n do
    local k = indices[i]
    local col, x_col = columns[k], xs[k]
    for p, y in ipairs(col.positions) do
      local edge = dir == 1 and (y + col.box.top) or (y + col.box.bottom)
      -- Notehead (and parentheses if present; in a chord, both sides of the stem)
      add_obstacle(x_col - col.half, x_col + col.base_ink, edge)
      -- Accidental (especially tall flats/double-flats to the left of interior/last notes)
      local sign = col.accidentals[p]
      if sign then
        local abox = font:box(sign.name)
        add_obstacle(x_col + sign.x + abox.left, x_col + sign.x + abox.right,
          dir == 1 and (y + abox.top) or (y + abox.bottom))
      end
    end
    -- Augmentation dots
    for _, dot in ipairs(col.dots or {}) do
      add_obstacle(x_col + dot.x1, x_col + dot.x2, dir == 1 and dot.top or dot.bottom)
    end
  end

  for _, slope in ipairs(cand_slopes) do
    -- Tightest hard-constraint bound for dir * y0.
    local bound = -math.huge
    local ideal_sum = 0
    for i = 1, n do
      local rel = slope * (sx[i] - sx[1])
      local req = dir * (positions[i] - rel) + min_stem
      if req > bound then bound = req end
      if all_outside then
        local center_req = -dir * rel
        if center_req > bound then bound = center_req end
      end
      ideal_sum = ideal_sum + (positions[i] + dir * ideal_stem - rel)
    end
    for _, obs in ipairs(obstacles) do
      local x_worst = (dir * slope >= 0) and obs.x1 or obs.x2
      local req_obs = dir * (obs.edge - slope * (x_worst - sx[1])) + obs.stack + obs_clear
      if req_obs > bound then bound = req_obs end
    end
    local y0_ideal = ideal_sum / n
    local y0_base = dir * math.max(dir * y0_ideal, bound)

    local cand_y0 = { y0_base }
    for _, delta in ipairs { -0.5, -0.375, -0.25, -0.125, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75 } do
      local y = y0_base + dir * delta
      if dir * y >= bound - 1e-9 then
        cand_y0[#cand_y0 + 1] = y
      end
    end
    -- Ross/Gould exact staff-line snaps (straddle, sit, hang) when inside the staff.
    if y0_base >= -3.0 and y0_base <= 3.0 then
      for line = -2, 2 do
        local snaps = dir == 1
          and { line + bt / 2, line - slh + bt, line + slh, line + bt, line }
          or  { line - bt / 2, line + slh - bt, line - slh, line - bt, line }
        for _, y in ipairs(snaps) do
          if math.abs(y - y0_base) <= 0.9 and dir * y >= bound - 1e-9 then
            cand_y0[#cand_y0 + 1] = y
          end
        end
      end
    end

    for _, y0 in ipairs(cand_y0) do
      local rise_err = (slope - target_slope) * dx
      local cost = 8.0 * rise_err * rise_err
      local stem_cost = 0
      for i = 1, n do
        local yo = y0 + slope * (sx[i] - sx[1])
        local len = dir * (yo - positions[i])
        local err = len - ideal_stem
        stem_cost = stem_cost + (err < 0 and 2.0 or 1.0) * err * err
      end
      cost = cost + 4.0 * (stem_cost / n)
      -- Staff-line intersection / wedge cost across all active beam levels.
      for level = 1, max_L do
        local off = (level - 1) * step
        local yo1 = y0 + slope * (bx1 - sx[1]) - dir * off
        local yo2 = y0 + slope * (bx2 - sx[1]) - dir * off
        cost = cost + line_collision_cost(yo1, yo2, bt, dir, slope, slh, level == 1 and 6.0 or 2.0)
      end
      if cost < best_cost - 1e-12 then
        best_cost, best_y0, best_slope = cost, y0, slope
      end
    end
  end

  local y0, slope = best_y0, best_slope

  -- Compute exact stems terminating inside the slanted outer edge (zero overshoot).
  local stems = {}
  local slope_inset = math.abs(slope) * stem_t / 2
  for i = 1, n do
    local k = indices[i]
    local yo = y0 + slope * (sx[i] - sx[1])
    local y_tip = yo - dir * slope_inset
    stems[k] = {
      x1 = stem_x1[i], x2 = stem_x2[i],
      y1 = math.min(stem_y0[i], y_tip),
      y2 = math.max(stem_y0[i], y_tip),
      dir = dir, tip = y_tip,
    }
  end

  -- Build primary beam (level 1), secondary beams (levels 2..max_L), and
  -- fractional beamlets.
  local beams = {}
  local first_id = columns[indices[1]].event.id
  local last_id = columns[indices[n]].event.id
  beams[#beams + 1] = make_beam_poly(bx1, bx2, sx[1], y0, slope, dir, 1, bt, bs, {
    first = first_id, last = last_id, manual = group.manual,
  })

  local beamlet_len = d.beamlet_length or 1.0
  local m_spec = group.meter

  -- Determine fractional beamlet direction (+1 right, -1 left) for an isolated
  -- note at index `idx` and beam `level >= 2`. Grid alignment on the parent
  -- rhythmic unit (1 / 2^(level + 1)) takes precedence over coarse sub-beat
  -- start buckets so notes like b'32 in `16 + 16. + 32 + 16` point toward their
  -- dotted partner.
  local function choose_frac_dir(idx, level, sb_cur)
    if idx == 1 then return 1 end
    if idx == n then return -1 end
    local unit_den = 2 ^ (level + 1)
    local ev = columns[indices[idx]].event
    local meta_cur = metrical[ev]
    local off_cur = meta_cur and meta_cur.offset or ZERO
    local end_cur = off_cur + (ev.duration or ZERO)
    local start_on = (off_cur.n * unit_den) % off_cur.d == 0
    local end_on = (end_cur.n * unit_den) % end_cur.d == 0
    if not start_on and end_on then return -1 end
    if start_on and not end_on then return 1 end
    local meta_l = metrical[columns[indices[idx - 1]].event]
    local meta_r = metrical[columns[indices[idx + 1]].event]
    local sb_l = secondary_bucket(m_spec, meta_l and meta_l.offset or ZERO, level)
    local sb_r = secondary_bucket(m_spec, meta_r and meta_r.offset or ZERO, level)
    local same_l, same_r = (sb_l == sb_cur), (sb_r == sb_cur)
    if same_r and not same_l then return 1 end
    if same_l and not same_r then return -1 end
    return start_on and 1 or -1
  end

  for level = 2, max_L do
    local sbs = {}
    for idx = 1, n do
      local meta_i = metrical[columns[indices[idx]].event]
      sbs[idx] = secondary_bucket(m_spec, meta_i and meta_i.offset or ZERO, level)
    end

    -- Collect maximal contiguous runs of notes with levs[idx] >= level, then
    -- split at secondary sub-beat boundaries. Inside manual beams, suppress any
    -- split that would leave a singleton pointing across that boundary.
    local runs = {}
    local i = 1
    while i <= n do
      if levs[i] >= level then
        local r1 = i
        local r2 = r1
        while r2 < n and levs[r2 + 1] >= level do r2 = r2 + 1 end
        if r1 == r2 then
          runs[#runs + 1] = { a = r1, b = r1, sb = sbs[r1] }
        else
          local splits = {}
          for j = r1, r2 - 1 do
            local group_left = columns[indices[j]].event.tuplet
            if sbs[j] ~= sbs[j + 1] and not (group_left and group_left == columns[indices[j + 1]].event.tuplet) then
              splits[#splits + 1] = j
            end
          end
          local cur_start = r1
          for si, j in ipairs(splits) do
            local next_end = splits[si + 1] or r2
            local keep_split = true
            if group.manual then
              local left_cross = (cur_start == j) and (choose_frac_dir(j, level, sbs[j]) == 1)
              local right_cross = (j + 1 == next_end) and (choose_frac_dir(j + 1, level, sbs[j + 1]) == -1)
              if left_cross or right_cross then keep_split = false end
            end
            if keep_split then
              runs[#runs + 1] = { a = cur_start, b = j, sb = sbs[cur_start] }
              cur_start = j + 1
            end
          end
          runs[#runs + 1] = { a = cur_start, b = r2, sb = sbs[cur_start] }
        end
        i = r2 + 1
      else
        i = i + 1
      end
    end

    -- Determine direction for every fractional beamlet (a == b) so we can detect
    -- opposing beamlets sharing the same inter-stem gap.
    local frac_dir = {}
    for _, r in ipairs(runs) do
      if r.a == r.b then
        frac_dir[r.a] = choose_frac_dir(r.a, level, r.sb)
      end
    end

    for _, r in ipairs(runs) do
      if r.b > r.a then
        beams[#beams + 1] = make_beam_poly(
          stem_x1[r.a], stem_x2[r.b], sx[1], y0, slope, dir, level, bt, bs, {
            first = columns[indices[r.a]].event.id,
            last = columns[indices[r.b]].event.id,
            manual = group.manual,
          }
        )
      else
        local idx = r.a
        local bdir = frac_dir[idx]
        local nb = idx + bdir
        local dx_nb = math.abs(sx[nb] - sx[idx])
        local opposing = (frac_dir[nb] == -bdir)
        local max_ratio = opposing and 0.4 or 0.5
        local len = math.min(beamlet_len, max_ratio * dx_nb)
        local xl, xr
        if bdir == 1 then
          xl = stem_x1[idx]
          xr = xl + len
        else
          xr = stem_x2[idx]
          xl = xr - len
        end
        local nid = columns[indices[idx]].event.id
        beams[#beams + 1] = make_beam_poly(xl, xr, sx[1], y0, slope, dir, level, bt, bs, {
          fractional = bdir == 1 and "right" or "left",
          first = nid, last = nid, manual = group.manual,
        })
      end
    end
  end

  return {
    dir = dir, slope = slope, y0 = y0,
    stems = stems, beams = beams,
  }
end

return M
