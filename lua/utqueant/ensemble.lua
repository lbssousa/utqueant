-- utqueant/ensemble.lua: common lines for measured SATB on two or four staves, for two
-- measured voices on one staff, and for a voice with an organ, measured or in free chant.
-- Part of uTqueanT. Copyright (C) 2026 Laercio de Sousa.
-- SPDX-License-Identifier: GPL-3.0-or-later

local bars = require("utqueant.bars")
local organs = require("utqueant.organ")
local breaking = require("utqueant.breaking")
local model = require("utqueant.model")
local spacing = require("utqueant.spacing")
local paired = require("utqueant.paired")
local repeated = require("utqueant.repeated")
local start = require("utqueant.start")
local symbols = require("utqueant.symbols")
local M = {}

-- The first and the last staff that a bar of this one crosses with span=group or
-- span=mensurstrich: all of them, or for a staff of an organ only its two.
local function crossed(organ, row, count)
  if organ and row >= organ.first then return organ.first, organ.last end
  return 1, count
end

-- The first note of each voice from a maior or a finalis inside a measure that goes through
-- all staves: the staves of the other voices repeat their accidentals too. See keys.signs.
local function reminded(timeline)
  local notes, waiting = {}, {}
  for _, tick in ipairs(timeline) do
    for _, cell in ipairs(tick.voices) do
      for _, event in ipairs(cell.events) do
        if event.kind == "bar" and event.span == "group" and event.inside and bars.reminds(event.type) then
          for i = 1, #tick.voices do waiting[i] = true end
        end
      end
    end
    for i, cell in ipairs(tick.voices) do
      for _, event in ipairs(cell.events) do
        if event.kind == "note" and waiting[i] then notes[event], waiting[i] = true, nil end
      end
    end
  end
  return notes
end

local function row_of_organ(organ, row) return organ ~= nil and row >= organ.first end

-- Reuse the ordinary engraving of each voice, keeping its event indices,
-- lyrics, ties and slurs local. Staff order is independent of voice order.
-- Parts stand in the order of the staves, and the two of a shared staff have a direction.
-- first: by staff, its first part.
local function parts_for(score, options, copies, build_columns, build_prefix)
  local parts, by_voice = { organ = options.organ, first = {}, rows = #score.staves }, {}
  for row, staff in ipairs(score.staves) do
    local count = 0
    parts.first[row] = #parts + 1
    for i, voice in ipairs(score.voices) do
      if voice.staff == staff then
        count = count + 1
        local part = {
          staff = staff, row = row, voice = voice, index = i,
          syllables = {}, slurs = {}, ties = {}, marks = {}, stanzas = 0, lines = {},
        }
        parts[#parts + 1], by_voice[voice] = part, part
      end
    end
    -- the formations of an organ and of one staff are checked before
    if #score.staves == 2 and count ~= 2 or #score.staves == 4 and count ~= 1 then
      return nil, { origin = staff.origin, message = #score.staves == 2
        and "two-staff engraving needs exactly two voices per staff"
        or "four-staff engraving needs exactly one voice per staff" }
    end
    if count == 2 then parts[#parts - 1].direction, parts[#parts].direction = 1, -1 end
  end
  local ok, problem = paired.prepare(parts, score.timeline)
  if not ok then return nil, problem end
  local after = reminded(score.timeline)
  for _, list in ipairs { score.syllables, copies } do
    for _, syl in ipairs(list) do
      local part = by_voice[(syl.note or syl.bar).voice]
      part.syllables[#part.syllables + 1] = syl
      part.stanzas = math.max(part.stanzas, syl.stanza)
    end
  end
  for _, name in ipairs { "ties", "slurs", "marks" } do
    for _, item in ipairs(score[name]) do
      local list = by_voice[(item.from or item.bar).voice][name]
      list[#list + 1] = item
    end
  end
  for _, part in ipairs(parts) do
    local v = part.voice
    part.accompaniment = options.mode == "free" and row_of_organ(options.organ, part.row) or nil
    local policy = setmetatable({ accompaniment = part.accompaniment, voice_dir = part.direction, staff_signs = part.signs, bar_before = part.bar_before, reminded = after }, { __index = options })
    local view = part.events and setmetatable({ events = part.events }, { __index = v }) or v
    local columns, extra, metrical = build_columns(view, policy, part.stanzas)
    if not columns then return nil, extra end
    part.columns, part.metrical, part.indices = columns, metrical, {}
    part.ticks, part.melismas = {}, extra
    for k, col in ipairs(columns) do part.indices[col.event] = k end
    -- A shorter voice still has its clef and signature on following systems.
    local state = { clef = v.staff.clef, key = v.staff.key }
    for _, ev in ipairs(v.events) do
      if ev.kind == "clef" or ev.kind == "key" then state[ev.kind] = ev[ev.kind] end
    end
    part.empty_prefix = build_prefix(part.final_state or state, options.font, options.metrics)
  end
  return parts
end

-- A cut stores the last column on each staff. At a repeated section it
-- names the dividing bar, whose two views come from the usual line breaker.
local function boundaries(timeline, parts, options)
  local cuts, begun = {}, 0
  for t, tick in ipairs(timeline) do
    -- In free chant the notes of the voice decide the cost of a break.
    local cut = { tick = t, after = {}, penalty = options.mode == "measured" and options.metrics.break_mid_measure or math.huge }
    local blocked, forced, attack
    cut.begun = begun -- how many notes begin before it, without those that go on from a tie
    for i, part in ipairs(parts) do
      local cell = tick.voices[part.index]
      if cell.held then blocked = cell.held end
      local after = #part.columns
      for _, event in ipairs(cell.events) do
        local k = part.indices[event]
        if k then part.ticks[k] = t end
        if event.kind == "note" then
          attack = true
          if model.begins(event) then begun = begun + 1 end
          if t == 1 then
            after = 0
          else
            after = part.columns[k - 1].break_at or k - 1
            local prev = part.columns[after]
            if not prev.penalty then blocked = event end
            if not part.accompaniment then cut.penalty = math.min(cut.penalty, prev.penalty or cut.penalty) end
            cut.cuts_tie = cut.cuts_tie or prev.cuts_tie
            if prev.forced then
              forced = part.columns[k].line_break
              cut.ragged = cut.ragged or prev.ragged
            end
          end
        end
      end
      cut.after[i] = t == 1 and 0 or after
    end
    if blocked and forced and blocked.covers then
      return nil, { origin = forced.origin,
        message = ("the line break '%s' is inside the %s '%s' of the voice '%s', which lasts %d chant notes from '%s' on; %s there")
          :format(forced.id, blocked.rest and "rest" or "note", blocked.id, blocked.voice.id, blocked.covers, blocked.begins.id, organs.division_advice { blocked }) }
    end
    if blocked and forced then
      return nil, { origin = forced.origin,
        message = ("the line break '%s' at %s would cut a note, rest or tuplet in voice '%s'")
          :format(forced.id, tostring(tick.time), blocked.voice.id) }
    end
    if not blocked and (attack or t == #timeline) then
      cut.forced = forced ~= nil
      if t == #timeline then cut.ragged = options.ragged_last ~= false end
      if cut.cuts_tie then cut.penalty = cut.penalty + options.metrics.break_tie end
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

-- The long strokes of a bar, and the staves that they cross.
local function add_strokes(slice, col, staff, parts)
  slice.text_row = slice.text_row or col.text_row
  if col.event.span ~= "group" and col.event.span ~= "mensurstrich" then return end
  -- as numbers of parts; not crossed: the lyrics below the last staff that the stroke reaches
  local top, last = crossed(parts.organ, parts[staff].row, parts.rows)
  top, last = parts.first[top], parts.first[last]
  for _, stroke in ipairs(col.bar.strokes) do
    slice.stroke_left = math.max(slice.stroke_left or 0, -stroke.x1)
    slice.stroke_right = math.max(slice.stroke_right or 0, stroke.x2)
    slice.stroke_top, slice.stroke_last = math.min(slice.stroke_top or top, top), math.max(slice.stroke_last or last, last)
  end
end

-- A long stroke crosses all lyric bands except those below its
-- lowest staff. Keep neighbouring texts clear of the stroke itself.
local function clear_strokes(slice, parts, d)
  if not slice.stroke_left then return end
  for i = slice.stroke_top, slice.stroke_last - 1 do
    for stanza = 1, parts[i].stanzas do
      local lane = lyric_lane(parts, i, stanza)
      slice.lanes[lane] = slice.lanes[lane] or {
        left = slice.stroke_left, right = slice.stroke_right, pad = d.word_pad,
      }
      slice.text_row = true
    end
  end
end

local function add_slice(slices, entries, options, parts)
  local d = options.metrics
  local rod = { left = 0, right = 0, first = 0, pad = 0 }
  local edge = { left = 0, right = 0, first = 0, pad = spacing.free } -- towards a bar
  local slice = { lanes = { staff = rod, bar = edge }, body = 0, gap = 0, right = 0, rhythm_right = 0, half = 0, left = 0 }
  local prev = slices[#slices]
  for _, entry in ipairs(entries) do
    local line, k = entry.line, entry.index
    local col = line.columns[k]
    line.positions[k] = #slices + 1
    local dx = col.voice_offset or 0
    local staff = col.lanes.staff
    rod.left = math.max(rod.left, staff.left - dx)
    rod.first = math.max(rod.first, (staff.first or staff.left) - dx)
    rod.right = math.max(rod.right, staff.right + dx)
    rod.pad = math.max(rod.pad, staff.pad or 0)
    edge.left = math.max(edge.left, spacing.left_edge(col) - dx)
    edge.right = math.max(edge.right, spacing.right_edge(col) + dx)
    slice.kind = col.kind
    slice.bar_gap = math.max(slice.bar_gap or 0, col.bar_gap or 0)
    slice.sign_pad = slice.sign_pad or col.sign_pad
    slice.half = math.max(slice.half, col.half or 0)
    slice.left = math.max(slice.left, col.left - dx)
    slice.right = math.max(slice.right, col.right + dx)
    slice.rhythm_right = math.max(slice.rhythm_right, (col.rhythm_right or col.right) + dx)
    slice.ends_in_clef = slice.ends_in_clef or col.ends_in_clef
    slice.lead = math.max(slice.lead or 0, col.lead or 0)
    slice.reach = math.max(slice.reach or 0, (col.reach or 0) + dx)
    if col.room then slice.room = math.max(slice.room or 0, col.room + dx) end
    if k == line[2] then
      local ending = (col.ending or 0) - (col.singleton_extra or 0)
      slice.reach = math.max(slice.reach, (col.room or 0) + ending + dx)
    end
    if prev and line.positions[k - 1] == #slices then slice.gap = math.max(slice.gap, col.gap or 0) end
    for lane, extent in pairs(col.lanes) do
      if type(lane) == "number" or lane == "symbol" then
        local shifted = dx ~= 0 and setmetatable({
          left = extent.left - dx, right = extent.right + dx,
        }, { __index = extent }) or extent
        slice.lanes[lane == "symbol" and lane or lyric_lane(parts, entry.staff, lane)] = shifted
      end
    end
    if col.kind == "bar" then
      add_strokes(slice, col, entry.staff, parts)
    end
  end
  clear_strokes(slice, parts, d)
  if prev then
    slice.body = prev.rhythm_right + rod.left
    -- A bar can belong to one part only, and the notes beside it to the others. So its
    -- distances come from all the notes of the two slices, and not from its own part.
    if slice.kind == "bar" and prev.kind == "note" then
      slice.body, slice.gap = prev.lanes.bar.right + rod.left, prev.bar_gap
      edge.pad = options.bar_note_separation
    elseif slice.kind == "note" and prev.kind == "bar" and not prev.sign_pad then
      slice.body, edge.pad = prev.right + edge.left, options.bar_note_separation
      if slice.gap == 0 then slice.gap = options.bar_distance_after end
    elseif slice.gap == 0 then slice.gap = d.measured_pad_min end
  end
  slices[#slices + 1] = slice
end

-- In free chant a slice is the column of the voice, with the distances that it has without
-- an organ. Each staff of the organ adds a lane of its own, which moves the notes apart only
-- where a chord needs more room. A bar that only the organ has stands like one of the voice.
local function add_chant_slice(slices, entries, options, parts)
  local d = options.metrics
  local sung, lanes, slice
  for _, entry in ipairs(entries) do
    entry.line.positions[entry.index] = #slices + 1
    if entry.staff == 1 then sung = entry end
  end
  local own = (sung or entries[1]).line.columns[(sung or entries[1]).index]
  local prev = slices[#slices]
  lanes = {}
  slice = setmetatable({ lanes = lanes }, { __index = own })
  if sung then
    for lane, extent in pairs(own.lanes) do
      lanes[type(lane) == "number" and lyric_lane(parts, 1, lane) or lane] = extent
    end
    if prev and prev.added then
      slice.body, slice.gap = prev.right + own.left, d.bar_after
    end
    -- At the end of a line, a repeat can stand with the division before it. If a recited text
    -- ends before the division, it ends before both.
    for _, entry in ipairs(entries) do
      local before = entry.staff == 1 and entry ~= sung and entry.line.columns[entry.index]
      if before and before.recited then
        slice.recited = before.recited
        lanes.recited = { left = math.max(before.left, own.left), right = own.right, pad = d.recite_pad }
        for _, lane in ipairs(before.recited) do lanes[lane] = lanes.recited end
      end
    end
  else
    slice.added = true
    slice.body, slice.gap = prev and prev.right + own.left or 0, prev and d.bar_before or 0
  end
  for _, entry in ipairs(entries) do
    local col = entry.line.columns[entry.index]
    if entry.staff > 1 then
      lanes[spacing.organ_lanes[entry.staff - 1]] = col.lanes.staff
      for lane, extent in pairs(col.lanes) do
        if type(lane) == "number" then lanes[lyric_lane(parts, entry.staff, lane)] = extent end
      end
      lanes.symbol = lanes.symbol or col.lanes.symbol
      -- a wide mark on a bar of the organ stays inside the margins
      slice.lead = math.max(slice.lead or 0, col.lead or 0)
      slice.reach = math.max(slice.reach or 0, col.reach or 0)
      if entry.index == entry.line[2] then
        slice.reach = math.max(slice.reach, (col.room or 0) + (col.ending or 0))
      end
    end
    if col.kind == "bar" then add_strokes(slice, col, entry.staff, parts) end
  end
  clear_strokes(slice, parts, d)
  slices[#slices + 1] = slice
end

-- The bars from the slice `first` on are a row in which one has a text, or that comes after
-- a recited text, so they are placed as a whole, with those that only the organ has. If one
-- of these is the first, the recited text ends before it.
local function join_row(slices, first, d)
  local sung -- the first bar after a recited text, in the voice
  for k = first, #slices do
    slices[k].text_row = true
    if slices[k].recited then sung = slices[k] end
  end
  if not sung then return end
  local function extent(bar, pad) return { left = bar.left, right = bar.right, pad = pad } end
  for k = first, #slices do
    if slices[k].added then slices[k].lanes.recited = extent(slices[k], 0) end
  end
  local bar = slices[first]
  if bar.added then
    bar.lanes.recited = extent(bar, d.recite_pad)
    for _, lane in ipairs(sung.recited) do bar.lanes[lane], sung.lanes[lane] = bar.lanes.recited, nil end
    bar.recited, bar.held, sung.recited = sung.recited, sung.held, false
    sung.lanes.recited = extent(sung, 0)
  end
end

-- Measure a proposed system using the actual line-end variants of signs,
-- flags and accidentals. Keep the mapping back to each part's own columns.
local function candidate(parts, a, b, options, prepare_row)
  local lines, ticks, slices = {}, {}, {}
  local starts = { staff = 0 }
  local closing, division = {}, nil
  local function add(list)
    if options.mode == "free" then return add_chant_slice(slices, list, options, parts) end
    return add_slice(slices, list, options, parts)
  end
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
      if part.direction then line.columns = setmetatable({}, { __index = line.columns }) end
    end
    local prev_tick, ordinal
    for k = first, last do
      local t = part.ticks[k]
      local tick = ticks[t] or { bars = {}, notes = {} }
      ticks[t] = tick
      local entries = tick.notes
      if line.columns[k].kind == "bar" then
        ordinal = t == prev_tick and ordinal + 1 or 1
        prev_tick = t
        -- With an organ, the model says which bars stand together.
        local event = line.columns[k].event
        ordinal = event.slot or ordinal
        tick.last = math.max(tick.last or 0, ordinal)
        local ends = parts.organ and t == b.tick and bars.is_visible(event.type)
        if ends and bars.repeats(event.type) == "start" and row[k] ~= part.columns[k] then
          entries = closing
        else
          if ends then division = math.max(division or 0, ordinal) end
          tick.bars[ordinal] = tick.bars[ordinal] or {}
          entries = tick.bars[ordinal]
        end
      end
      entries[#entries + 1] = { line = line, index = k, staff = i }
    end
  end
  -- A repeat that starts on the next line closes this one with a single stroke. On a
  -- staff with a division before it the division does that: they stand together.
  for _, entry in ipairs(closing) do
    local slot = division or entry.line.columns[entry.index].event.slot
    local row = ticks[b.tick].bars
    row[slot] = row[slot] or {}
    table.insert(row[slot], entry)
  end
  for i, line in ipairs(lines) do
    if parts[i].direction and line[1] > line[2] then
      -- A silent part shares the current prefix of its active partner.
      -- Both use the final staff state once the whole staff has ended.
      line.prefix = lines[i + parts[i].direction].prefix
    end
    if parts[i].accompaniment then
      starts[spacing.organ_lanes[i - 1]] = line.prefix.starts.staff
    else
      for lane, place in pairs(line.prefix.starts) do starts[lane] = math.max(starts[lane] or 0, place) end
    end
  end
  for t = a.tick, b.tick do
    local tick = ticks[t]
    if tick then
      local first, text = #slices + 1
      for place = 1, tick.last or 0 do
        if tick.bars[place] then
          add(tick.bars[place])
          text = text or slices[#slices].text_row or slices[#slices].recited
        end
      end
      if text then join_row(slices, first, options.metrics) end
      if #tick.notes > 0 then
        paired.arrange(parts, tick.notes, options)
        add(tick.notes)
      end
    end
  end
  return slices, starts, lines
end

-- Why the chant between two neighbouring cuts, which does not fit on a line, cannot be
-- divided, and what to do about it. vocal: the voice of the chant. The voices of the timeline
-- are in the order of their declaration, so it can be any of them.
local function undivided(timeline, from, to, vocal)
  local held, seen, recited = {}, {}, false
  for t = from, to - 1 do
    for _, cell in ipairs(timeline[t].voices) do
      if t > from and cell.voice ~= vocal and cell.held and not seen[cell.held] then
        seen[cell.held] = true
        held[#held + 1] = cell.held
      end
      for _, event in ipairs(cell.events) do
        if event.kind == "note" and event.role == "recite" and next(event.syllables or {}) then recited = true end
      end
    end
  end
  return (#held > 0 and "; a line cannot end inside an organ note or rest: " .. organs.division_advice(held) or "")
    .. (recited and "; above an organ the text of a reciting note does not go on to the next line, so divide it between two reciting notes" or "")
end

-- Dynamic programming over legal common boundaries. Only a chosen system
-- is justified, once, with the same stretch factor for all voices.
local function choose(timeline, parts, cuts, options, prepare_row, recentre_bars)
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
          local alone = cuts[i].cuts_tie and cuts[i].begun == cut.begun and options.metrics.tie_alone or 0
          local cost = best[i].cost + breaking.cost(width, w0, w1, w2, cut.ragged, cut.penalty + alone)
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
  if not best[#cuts] and options.mode == "free" then
    local i = #cuts -- the last place that can be reached; what follows it is too wide
    while not best[i] do i = i - 1 end
    local from, to = cuts[i].tick, cuts[i + 1].tick
    local slices, starts = candidate(parts, cuts[i], cuts[i + 1], options, prepare_row)
    local _, width_needed = spacing.place(slices, 1, #slices, 0, starts)
    local vocal, origin = options.organ.vocal, nil
    for _, cell in ipairs(timeline[from].voices) do
      for _, event in ipairs(cell.voice == vocal and cell.events or {}) do
        if event.kind == "note" then origin = event.origin end
      end
    end
    return nil, { origin = origin, message = ("the music from here to the next place where a line can end needs %.1f staff spaces, but the line has %.1f%s")
      :format(width_needed, width, undivided(timeline, from, to, vocal)) }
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
    if options.mode == "free" then
      recentre_bars(slices, 1, #slices, xs, natural, natural == width and stretch ~= 1, false)
    end
    symbols.move_bar(slices, 1, #slices, xs)
    -- A virgula is wider than the bar that an organ has at the same place. At the end of
    -- a line all of them end with the staves.
    local right, comma = 0, false -- of the last bars of the organ there
    if parts.organ then
      local sung = lines[1].columns[lines[1][2]]
      comma = sung and sung.kind == "bar" and bars.is_comma(sung.event.type) and lines[1].positions[lines[1][2]] == #slices
    end
    for p = parts.organ and parts.organ.first or #lines + 1, #lines do
      local line = lines[p]
      local last = line.columns[line[2]]
      if last and last.kind == "bar" and line.positions[line[2]] == #slices then
        right = math.max(right, last.ending and math.huge or last.right)
      end
    end
    for p, line in ipairs(lines) do
      line.xs, line.width, line.stretch = {}, natural, stretch
      for k = line[1], line[2] do line.xs[k] = xs[line.positions[k]] + (line.columns[k].voice_offset or 0) end
      if comma and right < math.huge and p >= parts.organ.first and line.positions[line[2]] == #slices then
        line.xs[line[2]] = natural - right
      end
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

local function move_right(op, dx)
  for _, field in ipairs { "x", "x1", "x2", "center" } do
    if op[field] then op[field] = op[field] + dx end
  end
  for _, field in ipairs { "points", "hole", "outer", "inner" } do
    local points = op[field]
    if points then
      for j = 1, #points, 2 do points[j] = points[j] + dx end
    end
  end
end

-- indent: the room for the sign, to the left of the staves
local function assemble(parts, score, index, options, indent)
  -- near: a stroke this close to a hyphen or an extender is interrupted as if it crossed it
  local padding, near = options.bar_text_padding, options.bar_text_distance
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
    if part.positions then return part.positions[index][id] end
    return part.lines[index].positions[part.indices[score.ids[id]]]
  end
  local organ = options.organ
  -- With an organ: at each place, the bar whose strokes go through its staves. That of the
  -- voice comes first, then one that the author wrote. The automatic ones there, and the
  -- same bar in another voice, add nothing to it.
  local through = {}
  local filled = {} -- at each place without such a bar, the mensurstrich between the staves of the organ
  local function repeats_stroke(i, part, op, bar)
    local long = organ and i >= organ.first and bar.span ~= "mensurstrich" and through[position(part, op.id)]
    return long and long ~= bar and (organs.same_stroke(long, bar) or long.slot ~= bar.slot)
  end
  local covered, interruptions = {}, {} -- covered: by time, the staves that a longer bar crosses
  for i, part in ipairs(parts) do
    for _, op in ipairs(part.systems[index].ops) do
      local bar = op.role == "bar" and score.ids[op.id]
      if bar and op.op == "rule" and (bar.span == "group" or bar.span == "mensurstrich" and options.mensurstrich_hides_bars) then
        local time, top, last = tostring(bar.time), crossed(organ, i, #parts)
        covered[time] = covered[time] or {}
        for j = top, last do covered[time][j] = true end
      end
      if organ and bar and op.op == "rule" and bar.span == "group" then
        local at = position(part, op.id)
        local long = through[at]
        if not long or long.auto and not bar.auto then through[at] = bar end
      end
      if organ and bar and op.op == "rule" and i >= organ.first and bar.span == "mensurstrich" then
        local at = position(part, op.id)
        filled[at] = filled[at] or bar
      end
      if op.role == "syllable" or op.role == "hyphen" then
        local baseline = op.y + y[i]
        interruptions[#interruptions+1] = {
          at = op.bar and position(part, op.bar), x1 = op.x, x2 = op.x + op.text.width,
          top = baseline + op.text.height + padding, bottom = baseline - op.text.depth - padding,
        }
      elseif op.role == "extender" then
        interruptions[#interruptions+1] = { x1 = op.x1, x2 = op.x2,
          top = y[i] + op.y2 + padding, bottom = y[i] + op.y1 - padding }
      end
    end
  end
  table.sort(interruptions, function(a, b) return a.top > b.top end)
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
    -- Always clear text anchored in this column. A hyphen or extender
    -- can also cross the stroke, or almost touch it, without being
    -- attached to a bar.
    local at = position(part, op.id)
    for _, gap in ipairs(interruptions) do
      if (gap.at == at or gap.x1 < op.x2 + near and gap.x2 > op.x1 - near)
          and gap.bottom < top and gap.top > bottom then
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
      local top, last = crossed(organ, i, #parts)
      if bar and op.op == "rule" and repeats_stroke(i, part, op, bar) then
        -- already drawn
      elseif bar and op.op == "rule" and bar.span == "group" then
        span(part, op, y[last] - 2, y[top] + 2)
      elseif bar and op.op == "rule" and bar.span == "mensurstrich" then
        for j = top, last - 1 do
          -- only one bar has the space between the staves of the organ
          local at = position(part, op.id)
          local there = organ and j >= organ.first and (through[at] or filled[at])
          if not there or there == bar then
            span(part, op, y[j + 1] + 2, y[j] - 2)
          end
        end
      elseif not (bar and bar.auto and not bar.source and covered[tostring(bar.time)] and covered[tostring(bar.time)][i]) then
        append(op)
      end
    end
  end
  for _, op in ipairs(system.ops) do move_right(op, indent) end
  system.width = system.width + indent
  local top, bottom = y[1] + 2, y[#parts] - 2
  if options.system_line then append(start.line(indent, top, bottom, options)) end
  if organ then top, bottom = y[organ.first] + 2, y[organ.last] - 2 end
  for _, op in ipairs(start.sign(options.system_sign, indent, top, bottom, organ and organ.last - organ.first + 1 or #parts, options)) do
    append(op)
    system.top, system.bottom = math.max(system.top, op.top or top), math.min(system.bottom, op.bottom or bottom)
  end
  return system
end

local function engrave(score, options, copies, build_columns, build_prefix, prepare_row, render_lines, recentre_bars)
  local organ = options.organ
  local joined = organ and organ.last - organ.first + 1 or #score.staves -- by the sign
  local alone = #score.staves == 1 -- nothing to join
  local sign = alone and "none" or start.resolve(options.system_sign, joined)
  local indent = start.room(sign, joined, options)
  options = setmetatable({ width = options.width - indent, system_sign = sign, system_line = options.system_line and not alone }, { __index = options })
  local parts, problem = parts_for(score, options, copies, build_columns, build_prefix)
  if not parts then return nil, problem end
  local voices = parts -- below, two voices of a staff become one part
  local cuts, err = boundaries(score.timeline, parts, options)
  if not cuts then return nil, err end
  local ok, issue = choose(score.timeline, parts, cuts, options, prepare_row, recentre_bars)
  if not ok then return nil, issue end
  -- stage: "notes" or "curves" gives only the ink up to there. around is what
  -- the curves and tuplets avoid, and partner what the marks avoid as well.
  local function render(part, stage, around, partner)
    local policy = setmetatable({ melismas = part.melismas, accompaniment = part.accompaniment, voice_dir = part.direction,
      stage = stage, around = around, partner = partner }, { __index = options })
    return render_lines(part, policy, part.voice, part.columns, part.metrical, part.lines)
  end
  for _, part in ipairs(parts) do
    if not part.direction then part.systems = render(part) end
  end
  -- Fit the first voice's curves and tuplets around the second's music. Then
  -- fit those of the second voice around both the first's music and its curves.
  -- The marks come last, when all the other ink of the staff is known.
  for _, a, b in paired.pairs(parts) do
    a.staff_marks = table.move(b.marks, 1, #b.marks, #a.marks + 1, table.move(a.marks, 1, #a.marks, 1, {}))
    b.staff_marks = a.staff_marks
    local notes = render(b, "notes")
    local upper = render(a, "curves", notes)
    local lower = render(b, "curves", upper)
    a.systems = render(a, nil, notes, lower)
    for j, system in ipairs(a.systems) do upper[j].extras = system.extras end
    b.systems = render(b, nil, upper, upper)
  end
  parts = paired.combine(parts, options.metrics, translate, score.ids)
  local systems = {}
  for i in ipairs(parts[1].systems) do
    systems[i] = assemble(parts, score, i, options, indent)
    local places = {}
    for _, part in ipairs(voices) do
      local line = part.lines[i]
      symbols.places(line.columns, line[1], line[2], line.xs, indent, places)
    end
    symbols.draw(systems[i], places, options)
  end
  return systems
end

-- With one staff every bar is drawn on it, whatever its reach, as for one voice. This is for
-- the engraving only: returns a function that gives the bars their reach again.
local function shorten_bars(score)
  local reaches = {}
  for _, voice in ipairs(#score.staves == 1 and score.voices or {}) do
    for _, event in ipairs(voice.events) do
      if event.kind == "bar" then reaches[event], event.span = event.span, "staff" end
    end
  end
  return function() for bar, span in pairs(reaches) do bar.span = span end end
end

function M.score(score, options, ...)
  local copies, remove = repeated.add(score, options.repeat_lyrics, options.warn)
  local restore = shorten_bars(score)
  local systems, problem = engrave(score, options, copies, ...)
  restore()
  remove()
  return systems, problem
end

return M
