-- utqueant/layout.lua: turns free-rhythm and measured scores into positioned systems.
-- Part of uTqueanT. Copyright (C) 2026 Laercio de Sousa.
-- SPDX-License-Identifier: GPL-3.0-or-later

--
-- Pure Lua: texts come in as measurements, in staff spaces, and go out as
-- references with a position. y = 0 is the centre line of the staff.

local bars = require("utqueant.bars")
local pitch = require("utqueant.pitch")
local keys = require("utqueant.keys")
local meter = require("utqueant.meter")
local tuplet = require("utqueant.tuplet")
local ensemble = require("utqueant.ensemble")
local start = require("utqueant.start")
local organ = require("utqueant.organ")
local repeated = require("utqueant.repeated")
local beam = require("utqueant.beam")
local changes = require("utqueant.changes")
local spacing = require("utqueant.spacing")
local breaking = require("utqueant.breaking")
local slur = require("utqueant.slur")
local model = require("utqueant.model")
local chord = require("utqueant.chord")
local symbols = require("utqueant.symbols")

local M = {}

-- Starting values, in staff spaces.
M.defaults = {
  -- Room at the ends of a line (decision A36), up to the ink of the notes and
  -- bars, accidentals included. clef_right follows the signature, if there is
  -- one; line_right is only for a line that ends without a visible bar.
  clef_left = 0.5, clef_right = 2, line_right = 1,
  key_left = 0.5, key_gap = 0.1,
  -- Time signatures (mode=measured): gap after clef without key, gap after key,
  -- and gap between digits of multi-digit numbers.
  meter_after_clef = 0.8, meter_after_key = 0.5, meter_digit_gap = 0.05,
  -- Augmentation dots, stems, flags and beams (mode=measured).
  dot_gap = 0.35, flag_dot_gap = 0.15,
  stem_length = 3.5, stem_length_32 = 4.0, stem_length_64 = 4.5,
  beam_max_slope = 0.25, beam_max_rise = 1.5, beamlet_length = 1.0, beam_obstacle_clear = 0.25,
  -- Measured duration spacing (logarithmic scale + stem-direction optical correction).
  measured_base_gap = 0.65, measured_log_slope = 1.85, measured_log_ref = 0.20,
  measured_optical_up_down = 0.25, measured_optical_down_up = -0.15,
  measured_pad_min = 0.5, measured_pad_scale = 0.45,
  -- Before a bar, this part of the distance after a note, and at least bar-distance-before.
  measured_bar_before_scale = 0.75,
  break_mid_measure = 5000,
  -- Measured music: what a line break costs more if it cuts a tie, and what a line costs more
  -- if it begins with a cut tie and no note begins on it.
  break_tie = 100, tie_alone = 2500,
  cut_tie_reach = 6, -- the longest cut tie that goes on to the bar at the end of its line
  -- Clef and key changes, from ink to ink too: from a small clef to the note or
  -- bar after it, and the same inside a group; from a bar to a signature; from a
  -- signature to the music; from the last note to a courtesy sign when no bar
  -- comes between; and from a sign that ends the line to the end of the staff.
  -- Elsewhere the distance before a sign is that of the note or bar after it.
  clef_change_right = 1, clef_change_neume = 0.7, key_change_right = 2,
  bar_key = 1, small_bar_key = 1.5, virgula_clef = 1,
  -- where a repeat starts: from the signs to the bar after them
  sign_repeat = 1,
  courtesy_left = 2, sign_end = 0.5,
  -- Distances between notes, from ink to ink, accidentals included. The gaps
  -- are those of the model edition (decision A33); the pads and the room around
  -- bars are initial values. Gaps and pads must both grow from the inside of a
  -- group (neume) to groups, syllables, words and the parts of a psalm tone: a distance is
  -- max(gap * s, pad), so the order then holds for every stretch s.
  neume_gap = 0.7, neume_pad = 0.35,
  group_gap = 2.7, group_pad = 1.5, -- more than two ledger line extensions
  syllable_gap = 3, syllable_pad = 1.8,
  word_gap = 3.3, new_word_pad = 2.1, -- word_pad is the one between texts
  part_gap = 5, part_pad = 3.2, -- between the notes of two parts of a psalm tone
  part_word_gap = 4, part_word_pad = 2.5, -- and between their texts, which stretches too (decision A63)
  bar_before = 2, bar_after = 2.2, bar_pad = 0.5, -- from ink to ink too
  recite_pad = 1, -- between a bar after a reciting note and the texts on both sides
  -- recite-note=breve-wide and breve-wide-filled: the width of the strokes on both sides,
  -- the height of the body, the scale of the vertical end bars relative to the font's breve,
  -- the thickness of the long ones (hollow only), and the least white between the figure and
  -- what follows it on the staff
  breve_side = 0.13, breve_height = 0.56, breve_bar = 1, breve_stroke = 0.12, breve_pad = 1,
  hyphen_pad = 0.12, word_pad = 0.9,
  accidental_gap = 0.2,
  -- The white from a ledger line to an accidental, and how near in height two objects can
  -- be without counting as side by side, also for a note alone. Chords: the white between
  -- two columns of accidentals; from a flag to a head on its side of the stem; and the
  -- least length of a tie between two chords, and of a part of one between a chord and a bar.
  accidental_column_gap = 0.12, accidental_ledger_gap = 0.1, chord_sign_clear = 0.1,
  flag_head_gap = 0.15, chord_tie_length = 0.9, chord_tie_cut = 0.7, chord_tie_clef = 0.8,
  tie_clef_depth = 3, tie_clef_stagger = 0.1, tie_clef_gap = 0.14, tie_clef_move = 1.5,
  -- The zigzag of a quilisma (decision A54), drawn in the place of the head: the width
  -- and the height of its ink, and the width of a stroke, measured along the staff.
  quilisma_width = 1.75, quilisma_height = 0.84, quilisma_stroke = 0.34,
  -- Additional notes (epenthesis), accent signs/braces, and part names in psalm tones.
  additional_scale = 0.75, paren_gap = 0.08,
  accent_gap = 0.6, brace_accent_gap = 0.18, part_name_gap = 0.6,
  -- Custos at the end of non-final lines (provisional).
  custos_gap = 1,
  -- Melisma extenders on stanza baselines (provisional).
  extender_thickness = 0.07, extender_pad = 0.15, extender_min = 0.4,
  mark_gap = 0.6, stack_gap = 0.35,
  -- the sign at the start of a system: the width of a brace is brace_width and
  -- brace_width_staff for each staff
  brace_width = 1, brace_width_staff = 0.2, brace_gap = 0.3, bracket_gap = 0.4, bracket_overhang = 0.25,
  lyric_gap = 0.7, stanza_gap = 0.25,
  -- Where a line break cuts a slur: the second part begins this far after the
  -- clef or the signature. A cut end is this far above the middle between the
  -- note beside it and the highest one of the group on the line.
  slur_start = 0.8, slur_cut = 0.5,
  -- Phrasing slurs: how high they become, how far their ends reach and how far
  -- their long flat middle stays from the staff lines; see height_limit,
  -- height_slope, indent_limit and top_gap in slur.lua.
  phrase_height = 1.5, phrase_slope = 0.18, phrase_indent = 4, phrase_line_gap = 0.45,
  slur_lyric_gap = 0.4, -- white between a slur and the lyrics under it
  -- A loose line is better than a group cut in two; only a line with next to
  -- nothing in it is worse.
  break_word = 120, break_syllable = 200, break_group = 600, break_neume = 2000,
  -- In a psalm tone: after a mediatio and after a flexa, whatever bar they have; and what
  -- a break costs more between two other parts without a bar, and inside a cadence. The
  -- last one is above any badness, so such a break is only there when nothing else fits.
  break_mediatio = 0, break_flexa = 40, break_part = 300, break_cadence = 1e7,
  -- Between two words of a recited text, where the note is repeated on the next line. If
  -- the line up to there has nothing to stretch, the white at its end counts instead: so
  -- much of it is as bad as a line stretched to twice its natural distances.
  break_recite = 200, recite_white = 10,
}

-- What separates two notes: the preferred distance, the minimum one and the
-- cost of a line break.
local links = {
  neume = { gap = "neume_gap", pad = "neume_pad", penalty = "break_neume" },
  group = { gap = "group_gap", pad = "group_pad", penalty = "break_group" },
  syllable = { gap = "syllable_gap", pad = "syllable_pad", penalty = "break_syllable" },
  word = { gap = "word_gap", pad = "new_word_pad", penalty = "break_word" },
  part = { gap = "part_gap", pad = "part_pad", penalty = "break_word" }, -- the parts of a psalm tone
}

local accidentals = {
  [-2] = "accidentalDoubleFlat", [-1] = "accidentalFlat", [0] = "accidentalNatural",
  [1] = "accidentalSharp", [2] = "accidentalDoubleSharp",
}

local rest_glyphs = {
  [1] = "restWhole", [2] = "restHalf", [4] = "restQuarter",
  [8] = "rest8th", [16] = "rest16th", [32] = "rest32nd", [64] = "rest64th",
}

local flag_glyphs = {
  [8] = { "flag8thUp", "flag8thDown" },
  [16] = { "flag16thUp", "flag16thDown" },
  [32] = { "flag32ndUp", "flag32ndDown" },
  [64] = { "flag64thUp", "flag64thDown" },
}

-- Logarithmic preferred gap after a rhythmic event in mode=measured.
local function duration_gap(event, d)
  local dur = event.duration.n / event.duration.d
  return d.measured_base_gap + d.measured_log_slope * math.log(1 + dur / d.measured_log_ref, 2)
end

-- Preferred ink-to-ink gap between two consecutive rhythmic events in mode=measured,
-- including mild optical stem-direction correction.
local function measured_gap(previous, column, d)
  local gap = duration_gap(previous.event, d)
  local prev_dir = previous.stem and previous.stem.dir or 0
  local curr_dir = column.stem and column.stem.dir or 0
  if prev_dir == 1 and curr_dir == -1 then
    gap = gap + d.measured_optical_up_down
  elseif prev_dir == -1 and curr_dir == 1 then
    gap = gap + d.measured_optical_down_up
  end
  return math.max(d.measured_pad_min, gap)
end

-- The preferred distance from a note to a bar after it in mode=measured.
local function bar_gap(event, options)
  local d = options.metrics
  return math.max(options.bar_distance_before, d.measured_bar_before_scale * duration_gap(event, d))
end

-- The place of a note or a bar in the lane "bar" of spacing.lua.
local function bar_lane(column, pad)
  return { left = spacing.left_edge(column), right = spacing.right_edge(column), first = 0, pad = pad or spacing.free }
end

-- What never stretches between two neighbours in mode=measured. A flag goes over the
-- distance to the next note, but it counts before a bar, and so do ledger lines, also
-- after a bar. Where signs follow the bar, the distance from them has its own rules.
local function body_between(before, column)
  if before.kind == "bar" then
    return before.right + (column.lanes.bar and not before.sign_pad and spacing.left_edge(column) or column.left)
  elseif column.kind == "bar" then
    return (column.lanes.bar and spacing.right_edge(before) or before.right) + column.left
  end
  return before.rhythm_right + column.left
end

-- The clef, key signature and optional time signature that begin a system: the
-- glyphs, with the edges of their ink, the edge of the last one, and the place
-- where the music may start.
local function build_prefix(staff, font, d, shown_meter, meter_id)
  local glyphs = {}
  local function add(name, x, y, role, label) -- x: left edge of the ink, or nil for the clef
    local box = font:box(name)
    x = x and x - box.left or d.clef_left
    glyphs[#glyphs + 1] = {
      name = name, x = x, y = y, role = role, label = label,
      x1 = x + box.left, x2 = x + box.right, top = y + box.top, bottom = y + box.bottom,
    }
    return x + box.right
  end
  local clef = pitch.clefs[staff.clef]
  local edge = add(clef.glyph, nil, clef.line, "clef", "the clef")
  local sig = keys.signature(staff.key, staff.clef)
  for i, sign in ipairs(sig) do
    edge = add(accidentals[sign.alter], edge + (i == 1 and d.key_left or d.key_gap), sign.y, "key", "the key signature")
  end
  if shown_meter then
    local gap = #sig > 0 and d.meter_after_key or d.meter_after_clef
    local start = edge + gap
    local mglyphs, mwidth = meter.glyphs(shown_meter, font, d.meter_digit_gap)
    for _, g in ipairs(mglyphs) do
      glyphs[#glyphs + 1] = {
        name = g.name, x = start + g.x, y = g.y, role = "meter", label = "the meter",
        id = meter_id, meter = shown_meter.text,
        x1 = start + g.x1, x2 = start + g.x2, top = g.top, bottom = g.bottom,
      }
    end
    edge = start + mwidth
  end
  return { glyphs = glyphs, edge = edge, starts = { staff = edge + d.clef_right } }
end

-- The signs of a change, from left to right: a small clef, a signature, a meter,
-- or any combination. x, x1 and x2 count from the left edge of the first one.
-- Returns them and their width, or nil if there are none.
local function change_signs(change, clef, key, meter_val, font, d)
  local signs, edge = {}, 0
  local function add(name, scale, y, role, label, id)
    local box = font:box(name)
    local size = scale or 1
    signs[#signs + 1] = {
      name = name, scale = scale, x = edge - box.left * size, y = y, role = role, label = label, id = id,
      x1 = edge, x2 = edge + (box.right - box.left) * size, top = y + box.top * size, bottom = y + box.bottom * size,
    }
    edge = signs[#signs].x2
  end
  if clef then
    local info = pitch.clefs[clef]
    local name, scale = font:small_clef(info.glyph)
    add(name, scale, info.line, "clef-change", "a clef change", change.clef_id)
  end
  if key then
    for i, sign in ipairs(keys.change(change.old_key, key, change.in_clef)) do
      if edge > 0 then edge = edge + (i == 1 and d.key_left or d.key_gap) end
      add(accidentals[sign.alter], nil, sign.y, "key-change", "a key change", change.key_id)
    end
  end
  if meter_val then
    if edge > 0 then edge = edge + (key and d.meter_after_key or d.meter_after_clef) end
    local mglyphs, mwidth = meter.glyphs(meter_val, font, d.meter_digit_gap)
    for _, g in ipairs(mglyphs) do
      signs[#signs + 1] = {
        name = g.name, x = edge + g.x, y = g.y, role = "meter-change", label = "a meter change",
        id = change.meter_id, meter = meter_val.text,
        x1 = edge + g.x1, x2 = edge + g.x2, top = g.top, bottom = g.bottom,
      }
    end
    edge = edge + mwidth
  end
  if edge > 0 then return signs, edge end
end

-- Put signs with their first edge at x, relative to the origin of a column or
-- to the end of the line.
local function add_signs(list, signs, x)
  for _, sign in ipairs(signs) do
    local placed = setmetatable({ x = sign.x + x, x1 = sign.x1 + x, x2 = sign.x2 + x }, { __index = sign })
    list[#list + 1] = placed
  end
end

-- The change before a note: its signs, when the note does not begin the line,
-- with their width up to the ink of the note, and the courtesy signs that end the
-- line before it, with the room they add there. inside: it divides a group.
local function change_before(change, options, inside)
  local d = options.metrics
  local signs, width = change_signs(change, change.clef, change.key, change.meter, options.font, d)
  local gap = (change.key or change.meter) and d.key_change_right or inside and d.clef_change_neume or d.clef_change_right
  local courtesy = {}
  add_signs(courtesy, signs, -d.sign_end - width)
  return signs, width + gap, courtesy, d.courtesy_left - d.line_right + width + d.sign_end
end

-- The zigzag of a quilisma, as x, y, x, y... around its centre: four strokes, down,
-- up, down and up, joined in one outline. Returns also the box of its ink.
local function quilisma(d, size)
  size = size or 1
  local w, h, t = d.quilisma_width / 2 * size, d.quilisma_height / 2 * size, d.quilisma_stroke * size
  local step = (2 * w - t) / 4 -- from one end of a stroke to the other
  local notch = t * h / step -- from an edge to the corner where two strokes meet
  local function at(k) return k * step - w end
  return {
    at(0), h, at(1), -h, at(1) + t, -h, at(2) + t / 2, h - notch, at(3), -h, at(3) + t, -h, w, h, -- below
    at(4), h, at(3) + t / 2, notch - h, at(2) + t, h, at(2), h, at(1) + t / 2, notch - h, at(0) + t, h, -- and back
  }, { left = -w, right = w, bottom = -h, top = h }
end

-- Classic wavy/check-shaped custos polygon around (0, 0) (head left at x = 0,
-- centered vertically at y = 0). Tail points up when y < 1.5 and down when y >= 1.5.
-- Returns counter-clockwise points, total width, head width (for ledger lines), bottom, top.
local function custos_polygon(y)
  local dir = y >= 1.5 and -1 or 1
  local raw = {
    { 0.00, -0.06 },
    { 0.08, -0.24 },
    { 0.25,  0.08 },
    { 0.54, -0.40 },
    { 0.64, -0.40 },
    { 0.92,  1.15 },
    { 0.84,  1.15 },
    { 0.56, -0.04 },
    { 0.26,  0.40 },
  }
  local points = {}
  if dir == 1 then
    for _, v in ipairs(raw) do points[#points + 1], points[#points + 2] = v[1], v[2] end
    return points, 0.92, 0.78, -0.40, 1.15
  else
    for i = #raw, 1, -1 do points[#points + 1], points[#points + 2] = raw[i][1], -raw[i][2] end
    return points, 0.92, 0.78, -1.15, 0.40
  end
end

-- The custos showing the pitch (and accidental, if any) of the next line's first note.
local function build_custos(next_note, font, d)
  local highest = #next_note.positions -- the highest note of a chord
  local y = next_note.positions[highest]
  local points, shape_width, head_width, bottom, top = custos_polygon(y)
  local sign = next_note.accidentals[highest] or next_note.break_accidentals and next_note.break_accidentals[highest]
  local acc_name, width, accidental_x = sign and sign.name or nil, shape_width, nil
  if acc_name then
    local box = font:box(acc_name)
    local lines = chord.ledgers({ y }, { 0 }, 0, font.defaults.legerLineExtension) -- from the left edge of the shape
    local edge = chord.before_ledgers({ top = y + box.top, bottom = y + box.bottom }, lines, -d.accidental_gap, d)
    width, accidental_x = (box.right - box.left) - edge + shape_width, edge - box.right
  end
  return {
    note = next_note.event.id, y = y, points = points,
    shape_width = shape_width, head_width = head_width, width = width,
    bottom = bottom, top = top, accidental = acc_name, accidental_x = accidental_x,
  }
end

-- A tie that is drawn from this column to the next note, or to it from the one before, if
-- one of its ends is a chord: both ends then have the places of the ties of a chord.
local function chord_tie_from(column)
  local to = column.event.tie_to
  return to and not column.untied and (column.chord or #to.pitches > 1)
end
local function chord_tie_to(column)
  local from = column.event.tie_from
  return from and not column.untied and (column.chord or #from.pitches > 1)
end

-- Where such ties begin after a column and end before it. A note alone has the ledger
-- lines of a chord of one note.
local function as_chord(column, font)
  if column.chord then return column end
  local lines = chord.ledgers(column.positions, { 0 }, column.head_half, font.defaults.legerLineExtension)
  return setmetatable({ chord = { ledgers = lines } }, { __index = column })
end
local function tie_start(column, font) return chord.tie_start(as_chord(column, font)) end
local function tie_end(column, font) return chord.tie_end(as_chord(column, font)) end

-- Additional ending room needed to reserve space for a custos at the end of `column`.
local function custos_extra_ending(column, custos, d, extension)
  if column.courtesy or (column.ending and column.ending > 0) then
    return d.custos_gap + custos.width
  elseif column.kind == "bar" and column.after then
    return d.custos_gap + custos.width + d.sign_end
  else
    local ledger = chord_tie_from(column) and math.abs(custos.y) >= 3 and extension + 0.1 or 0 -- see fit_measured_tie
    return (d.custos_gap - d.line_right) + custos.width + d.sign_end + ledger
  end
end

local recite_notes = {
  ["double-whole"] = "noteheadDoubleWhole", breve = "noteheadDoubleWholeSquare",
  ["breve-wide"] = "noteheadDoubleWholeSquare", -- its least width, and its height
  ["breve-wide-filled"] = "noteheadDoubleWholeSquare",
}
local wide_recite = { ["breve-wide"] = true, ["breve-wide-filled"] = true }

-- Compute stem, optional flag, augmentation dots, and ink/rhythm extents for a
-- measured non-rest note column. beamed_info is { dir = +1|-1 } when the note is
-- predicted to be beamed (no flag overhang or flag-dot shift), or nil otherwise.
local function apply_measured_parts(column, font, d, beamed_info)
  local note = column.event
  local head, raw_box, head_box = column.glyph, column.font_box, column.head_box
  local head_half = column.head_half
  local size = column.scale or 1
  local dir = column.voice_dir or beamed_info and beamed_info.dir or beam.group_direction(column.positions)
  if #column.positions > 1 then
    -- Heads on the other side of the stem share its thickness with the main ones. Without
    -- a stem they overlap as much, but two heads at one height only touch.
    local width = head_box.right - head_box.left
    local shift = width - font.defaults.stemThickness
    if note.head and note.head >= 2 then
      local anchor = font:anchor(head, dir == 1 and "stemUpSE" or "stemDownNW")
      if anchor then shift = shift - (dir == 1 and raw_box.right - anchor[1] or anchor[1] - raw_box.left) end
    else
      for i = 2, #column.positions do
        if column.positions[i] == column.positions[i - 1] then shift = width end
      end
    end
    chord.arrange(column, dir, dir * shift, font, d)
  end
  local base_ink, base_left = column.base_ink, column.base_left
  local right_ink, left = base_ink, base_left
  column.rhythm_right = base_ink
  column.stem, column.flag, column.dots = nil, nil, nil
  if note.role ~= "recite" and note.head and note.head >= 2 then
    local y, root = chord.tip(column.positions, dir), chord.root(column.positions, dir)
    local thickness = font.defaults.stemThickness
    local gx = -head_half - head_box.left
    local stem_x1, stem_x2, stem_y_start
    if dir == 1 then
      local anchor = font:anchor(head, "stemUpSE") or { raw_box.right, 0 }
      stem_x2 = gx + anchor[1] * size
      stem_x1 = stem_x2 - thickness
      stem_y_start = root + anchor[2] * size
    else
      local anchor = font:anchor(head, "stemDownNW") or { raw_box.left, 0 }
      stem_x1 = gx + anchor[1] * size
      stem_x2 = stem_x1 + thickness
      stem_y_start = root + anchor[2] * size
    end
    local flag_name, flag_anchor
    if not beamed_info then
      local pair = flag_glyphs[note.head]
      flag_name = pair and pair[dir == 1 and 1 or 2] or nil
      if flag_name then
        flag_anchor = dir == 1
          and (font:anchor(flag_name, "stemUpNW") or { 0, 0 })
          or (font:anchor(flag_name, "stemDownSW") or { 0, 0 })
      end
    end
    local base_len = (not beamed_info and note.head == 64) and d.stem_length_64
      or (not beamed_info and note.head == 32) and d.stem_length_32
      or d.stem_length
    local stem_len = flag_anchor and math.max(base_len, d.stem_length + dir * flag_anchor[2]) or base_len
    local y_tip = dir == 1 and math.max(0, y + stem_len) or math.min(0, y - stem_len)
    if flag_name and dir == 1 and column.chord then -- the flag ends above the heads on its side
      for i, position in ipairs(column.positions) do
        if column.chord.displaced[i] then
          y_tip = math.max(y_tip, position + head_box.top + d.flag_head_gap + flag_anchor[2] - font:box(flag_name).bottom)
        end
      end
    end
    column.stem = {
      x1 = stem_x1, x2 = stem_x2,
      y1 = math.min(stem_y_start, y_tip), y2 = math.max(stem_y_start, y_tip),
      dir = dir, tip = y_tip,
    }
    right_ink = math.max(right_ink, stem_x2)
    column.rhythm_right = math.max(column.rhythm_right, stem_x2)
    left = math.max(left, -stem_x1)
    if flag_name then
      local flag_x = stem_x1 - flag_anchor[1]
      local flag_y = y_tip - flag_anchor[2]
      local fbox = font:box(flag_name)
      column.flag = {
        name = flag_name, x = flag_x, y = flag_y,
        x1 = flag_x + fbox.left, x2 = flag_x + fbox.right,
        bottom = flag_y + fbox.bottom, top = flag_y + fbox.top,
      }
      right_ink = math.max(right_ink, column.flag.x2)
      left = math.max(left, -column.flag.x1)
    end
  end
  if note.dots and note.dots > 0 then
    local dot_box = font:box("augmentationDot")
    local dot_w = dot_box.right - dot_box.left
    local dot_start = base_ink + d.dot_gap
    local heights = chord.dot_heights(column.positions)
    if column.flag and column.stem.dir == 1 then
      for _, dot_y in ipairs(heights) do
        local dot_bottom, dot_top = dot_y + dot_box.bottom, dot_y + dot_box.top
        if column.flag.bottom < dot_top + d.flag_dot_gap and column.flag.top > dot_bottom - d.flag_dot_gap then
          dot_start = math.max(dot_start, column.flag.x2 + d.flag_dot_gap)
        end
      end
    end
    column.dots = {}
    for p, dot_y in ipairs(heights) do
      local x_dot = dot_start
      for _ = 1, note.dots do
        column.dots[#column.dots + 1] = {
          x = x_dot - dot_box.left, y = dot_y, pitch = column.chord and p or nil,
          x1 = x_dot, x2 = x_dot + dot_w,
          bottom = dot_y + dot_box.bottom, top = dot_y + dot_box.top,
        }
        x_dot = x_dot + dot_w + d.dot_gap
      end
    end
    right_ink = math.max(right_ink, column.dots[#column.dots].x2)
    column.rhythm_right = math.max(column.rhythm_right, column.dots[#column.dots].x2)
  end
  column.ink, column.right = right_ink, right_ink
  column.left = left
  column.ledger_left, column.ledger_right = nil, nil
  if not note.rest then
    local lines = column.chord and column.chord.ledgers
      or chord.ledgers(column.positions, { 0 }, head_half, font.defaults.legerLineExtension)
    for _, line in ipairs(lines) do
      column.ledger_left = math.max(column.ledger_left or 0, -line.x1)
      column.ledger_right = math.max(column.ledger_right or 0, line.x2)
    end
  end
end

-- Shallow-copy a column while flattening any __index metatable proxy chain
-- (such as those created by split_row).
local function clone_column(orig)
  local col = {}
  local mt = getmetatable(orig)
  if mt and type(mt.__index) == "table" then
    for k, v in pairs(clone_column(mt.__index)) do col[k] = v end
  end
  for k, v in pairs(orig) do col[k] = v end
  return col
end

-- Materialize a reprinted accidental on a tied-to note that starts a new line.
local function apply_break_accidental(orig)
  if not orig or not orig.break_accidentals then return orig end
  -- what build_columns gives the original later, such as its room at the end of a line, is
  -- also that of the copy
  local col = setmetatable(clone_column(orig), { __index = orig })
  col.accidentals, col.break_accidentals = orig.break_accidentals, false
  local sign_room = orig.signs and (orig.left - orig.own_left) or 0
  col.base_left = math.max(orig.base_left or orig.half, orig.break_left)
  col.own_left = math.max(orig.own_left or orig.half, orig.break_left)
  col.left = col.own_left + sign_room
  local lanes = {}
  for lane, extent in pairs(orig.lanes) do lanes[lane] = extent end
  lanes.staff = {
    left = col.left, first = col.own_left, right = orig.lanes.staff.right,
    pad = orig.lanes.staff.pad,
  }
  lanes.bar = lanes.bar and bar_lane(col, lanes.bar.pad)
  col.lanes = lanes
  return col
end

-- The room that a note needs up to the end of the staff.
local function note_room(column, font, d)
  local room = column.right + d.line_right
  if chord_tie_from(column) then room = math.max(room, tie_start(column, font) + d.chord_tie_cut + 0.08) end
  return room
end

-- Restore a predicted-beamed note column to a normal un-beamed flagged note when
-- a line break splits its beam group into a singleton.
-- beamed: the column goes on in a beam, whose direction is not the predicted one.
local function restore_flagged_column(orig, font, d, beamed)
  local col = clone_column(orig)
  local sign_room = orig.signs and (orig.left - orig.own_left) or 0
  apply_measured_parts(col, font, d, beamed)
  col.beamed_pred = beamed ~= nil
  col.beamed_first = nil
  col.own_left = col.left
  if sign_room > 0 then col.left = col.own_left + sign_room end
  if col.chord and col.signs then -- the signs of a change stay before the accidentals
    col.signs = {}
    add_signs(col.signs, orig.signs, orig.own_left - col.own_left)
  end
  col.room = note_room(col, font, d)
  if orig.singleton_extra then
    local rest = (orig.ending or 0) - orig.singleton_extra
    col.ending = rest > 1e-9 and rest or nil
    col.singleton_extra = nil
  end
  local lanes = {}
  for lane, extent in pairs(orig.lanes) do lanes[lane] = extent end
  lanes.staff = {
    left = col.left, first = col.own_left, right = col.right,
    pad = orig.lanes.staff.pad,
  }
  lanes.bar = lanes.bar and bar_lane(col, lanes.bar.pad)
  col.lanes = lanes
  return col
end

-- The place of the accidental of a note alone, from the middle of its head, and how far
-- it reaches to the left. half: up to the left edge of the head or its parenthesis.
local function lone_accidental(name, y, half, head_half, font, d)
  local sign = font:box(name)
  local lines = chord.ledgers({ y }, { 0 }, head_half, font.defaults.legerLineExtension)
  local edge = chord.before_ledgers({ top = y + sign.top, bottom = y + sign.bottom }, lines, -half - d.accidental_gap, d)
  return edge - sign.right, -edge + sign.right - sign.left
end

-- signs: alteration to print before each pitch, from keys.signs
-- parenthesized: true when an additional note (epenthesis) is drawn in parentheses
local function note_column(note, signs, font, clef, options, parenthesized, beamed_info)
  local d = options.metrics
  local measured = options.mode == "measured"
  if note.rest then
    local head = rest_glyphs[note.head or note.covers > 1 and 2 or 4] -- without a duration: of an organ under free chant
    local raw_box = font:box(head)
    local head_box = { left = raw_box.left, right = raw_box.right, bottom = raw_box.bottom, top = raw_box.top }
    local head_half = (head_box.right - head_box.left) / 2
    local y = note.head == 1 and 1 or 0
    local column = {
      kind = "note", rest = true, event = note, glyph = head,
      head_half = head_half, head_ink = head_half, head_box = head_box, font_box = raw_box,
      half = head_half, ink = head_half, right = head_half, box = head_box,
      positions = { y }, accidentals = {}, lanes = {}, left = head_half,
    }
    if note.dots and note.dots > 0 then
      local dot_box = font:box("augmentationDot")
      local dot_w = dot_box.right - dot_box.left
      local dot_y = 0.5
      local x_dot = head_half + d.dot_gap
      column.dots = {}
      for i = 1, note.dots do
        column.dots[i] = {
          x = x_dot - dot_box.left, y = dot_y,
          x1 = x_dot, x2 = x_dot + dot_w,
          bottom = dot_y + dot_box.bottom, top = dot_y + dot_box.top,
        }
        x_dot = x_dot + dot_w + d.dot_gap
      end
      local right_ink = column.dots[#column.dots].x2
      column.ink, column.right = right_ink, right_ink
    end
    column.rhythm_right = column.right
    return column
  end
  local scale = (parenthesized and options.additional_size == "small") and d.additional_scale or nil
  local size = scale or 1
  local head
  if note.role == "recite" then
    head = recite_notes[options.recite_note or "double-whole"]
  elseif measured and note.head == 1 then
    head = "noteheadWhole"
  elseif measured and note.head == 2 then
    head = "noteheadHalf"
  elseif options.accompaniment then
    head = note.white and "noteheadHalf" or "noteheadBlack"
  else
    head = "noteheadBlack"
  end
  local points, raw_box, head_box = nil, nil, nil
  if note.shape == "quilisma" then
    head, points, head_box = nil, quilisma(d, size)
  else
    raw_box = font:box(head)
    head_box = {
      left = raw_box.left * size, right = raw_box.right * size,
      bottom = raw_box.bottom * size, top = raw_box.top * size,
    }
  end
  local head_half = (head_box.right - head_box.left) / 2
  local half, ink, box = head_half, head_half, head_box
  local paren_left, paren_right
  if parenthesized then
    local lp_box, rp_box = font:box("noteheadParenthesisLeft"), font:box("noteheadParenthesisRight")
    local gap = d.paren_gap * size
    local lp_w, rp_w = (lp_box.right - lp_box.left) * size, (rp_box.right - rp_box.left) * size
    paren_left = {
      x = -head_half - gap - lp_box.right * size, x1 = -head_half - gap - lp_w, x2 = -head_half - gap,
      bottom = lp_box.bottom * size, top = lp_box.top * size,
    }
    paren_right = {
      x = head_half + gap - rp_box.left * size, x1 = head_half + gap, x2 = head_half + gap + rp_w,
      bottom = rp_box.bottom * size, top = rp_box.top * size,
    }
    half, ink = -paren_left.x1, paren_right.x2
    box = {
      left = -half, right = ink,
      bottom = math.min(head_box.bottom, paren_left.bottom, paren_right.bottom),
      top = math.max(head_box.top, paren_left.top, paren_right.top),
    }
  end
  local column = {
    kind = "note", event = note, glyph = head, points = points, scale = scale,
    parenthesized = parenthesized or nil, paren_left = paren_left, paren_right = paren_right,
    head_half = head_half, head_ink = head_half, head_box = head_box, font_box = raw_box,
    half = half, ink = ink, right = ink, box = box, -- half/right/ink include parentheses; ink also grows for wide breve, flags, dots
    positions = {}, accidentals = {}, lanes = {},
  }
  if options.accompaniment then
    column.untied = not options.organ_ties -- its ties are not drawn
    column.tie_room = not column.untied and #note.pitches == 1 and note.tie_to and options.organ_tie_separation or nil
  end
  local left = half
  for i, p in ipairs(note.pitches) do
    column.positions[i] = pitch.position(p, clef)
    local name = accidentals[signs[i]]
    if name then
      local x, reach = lone_accidental(name, column.positions[i], half, head_half, font, d)
      column.accidentals[i] = { name = name, x = x }
      left = math.max(left, reach)
    end
  end
  column.base_ink, column.base_left = ink, left
  column.rhythm_right = ink
  column.left = left
  if measured or options.accompaniment then
    if #note.pitches > 1 then
      for i in ipairs(note.pitches) do
        local name = accidentals[signs[i]]
        column.accidentals[i] = name and { name = name } or nil
      end
    end
    column.voice_dir = options.voice_dir
    column.beamed_pred = beamed_info ~= nil
    column.beamed_first = beamed_info and beamed_info.first or nil
    apply_measured_parts(column, font, d, beamed_info)
  end
  return column
end

-- The syllable's extents around its note. The anchor is the centre of the
-- vowel; a reciting note is aligned with the beginning of its text instead. A
-- versicle, response or antiphon sign that opens the text (text.lead is the place
-- of what follows it) always stays before that.
local function syllable_extent(syllable, text, column, options)
  if syllable.note.role == "recite" then
    local left = column.half + (text.lead or 0)
    return left, text.width - left
  end
  local middle = (text.width + (text.lead or 0)) / 2
  local center = options.centering == "syllable" and middle or text.center or middle
  return center, text.width - center
end

-- The words from first to last of a recited text, which is not typeset again
local function text_piece(text, first, last)
  local words = text.words
  if first == 1 and last == (words and #words or 1) then return text end
  local source = {}
  for i = first, last do source[#source + 1] = words[i].source end
  return {
    whole = text, first = first, last = last, width = words[last].to - words[first].from,
    height = text.height, depth = text.depth, source = table.concat(source), sign_font = text.sign_font, rule = text.rule,
    lead = first == 1 and text.lead or nil, continues = last == #words and text.continues or false,
  }
end

-- A square breve as wide as the text (recite-note=breve-wide or breve-wide-filled), around
-- the origin of the note in x, which is the middle of an ordinary breve, and around its
-- centre in y. The texts that go on over other notes do not count. texts: those of the
-- note, by stanza. filled: true for a solid figure with no hole.
local function widen(column, texts, d, filled, font)
  local size = column.scale or 1
  local box, head_half, head_ink = column.font_box, column.head_half, column.head_half
  for stanza, text in pairs(texts) do
    if column.event.syllables[stanza].last == column.event then
      head_ink = math.max(head_ink, text.width - (text.lead or 0) - column.half)
    end
  end
  local side, h = d.breve_side * size, d.breve_height / 2 * size
  local bottom, top, inner = box.bottom * d.breve_bar * size, box.top * d.breve_bar * size, h - d.breve_stroke * size
  column.glyph, column.head_ink = nil, head_ink
  column.head_box = { left = -head_half, right = head_ink, bottom = bottom, top = top }
  column.points = {
    -head_half, bottom, side - head_half, bottom, side - head_half, -h, head_ink - side, -h, head_ink - side, bottom, head_ink, bottom,
    head_ink, top, head_ink - side, top, head_ink - side, h, side - head_half, h, side - head_half, top, -head_half, top,
  }
  column.hole = not filled and { side - head_half, -inner, side - head_half, inner, head_ink - side, inner, head_ink - side, -inner } or nil
  local ink = head_ink
  if column.paren_right then
    local rp_box = font:box("noteheadParenthesisRight")
    local gap = d.paren_gap * size
    local rp_w = (rp_box.right - rp_box.left) * size
    column.paren_right = {
      x = head_ink + gap - rp_box.left * size, x1 = head_ink + gap, x2 = head_ink + gap + rp_w,
      bottom = rp_box.bottom * size, top = rp_box.top * size,
    }
    ink = head_ink + gap + rp_w
    column.box = {
      left = -column.half, right = ink,
      bottom = math.min(bottom, column.paren_left.bottom, column.paren_right.bottom),
      top = math.max(top, column.paren_left.top, column.paren_right.top),
    }
  else
    column.box = column.head_box
  end
  column.ink = ink
  column.room = ink + d.line_right
  -- the preferred distances do not change; only this white comes before the next thing
  local wide, after = ink > column.right + 1e-6, column.after_wide
  column.lanes.figure = (wide or after) and {
    left = after and column.left or 0, first = 0, right = wide and ink or -column.half, pad = after and d.breve_pad or 0,
  } or nil
end

-- What a line has of a reciting note whose text goes on over several lines. from, to: for
-- each stanza, how many of its words come before the line and before its end; to is nil on
-- the last line. See parts in breaking.lua.
local function recite_piece(column, from, to, base, options)
  local piece = setmetatable({ lanes = {}, repeated = from ~= nil or nil }, { __index = base or column })
  local texts = {}
  for lane, extent in pairs(column.lanes) do piece.lanes[lane] = extent end
  if from then piece.lanes.symbol = nil end -- the chord symbol stands where the recitation begins
  for stanza, syllable in pairs(column.event.syllables) do
    local count = syllable.text.words and #syllable.text.words or 1
    local first, last = (from and from[stanza] or 0) + 1, to and to[stanza] or count
    local recited = "recited " .. stanza -- see follow_bar
    if first > last then -- this text has ended
      piece.lanes[stanza], piece.lanes[recited] = nil, nil
    else
      local text, whole = text_piece(syllable.text, first, last), column.lanes[stanza]
      local left, right = syllable_extent(syllable, text, column, options)
      texts[stanza] = text
      piece.lanes[stanza] = {
        left = left, right = right, syllable = syllable, text = text, pad = whole.pad, gap = whole.gap, tail = last == count and whole.tail or 0,
      }
      if piece.lanes[recited] then piece.lanes[recited] = { left = 0, right = right, pad = 0 } end
    end
  end
  if wide_recite[options.recite_note] then
    widen(piece, texts, options.metrics, options.recite_note == "breve-wide-filled", options.font)
    if piece.lanes.recited then piece.lanes.recited = { left = 0, right = piece.ink, pad = 0 } end
    for stanza in pairs(column.event.syllables) do
      local recited = "recited " .. stanza
      if piece.lanes[recited] then
        piece.lanes[recited] = { left = 0, right = math.max(piece.lanes[recited].right, piece.ink), pad = 0 }
      end
    end
  end
  if to then
    piece.courtesy = false -- courtesy signs come after the whole text
    if options.custos then
      local d = options.metrics
      local custos = build_custos(column, options.font, d)
      piece.custos = custos
      piece.ending = (d.custos_gap - d.line_right) + custos.width + d.sign_end
    else
      piece.ending = false
    end
  end
  return piece
end

-- Where the lines can end inside the text of a reciting note; nil if they cannot. Returns
-- a function that gives, for a line that begins after the words `from`, the places where
-- it can end, from the narrowest one: for each width of a text up to the end of a word,
-- the most words that fit in it in every stanza. Texts wider than room are left out, but
-- not the narrowest place. Every stanza has at least one word, or its text has ended, or
-- only its hyphenated last word remains. The last word, if it goes on over the next note,
-- stays with that note.
local function recite_places(column)
  local counts, limits, divisible = {}, {}, false
  for stanza, syllable in pairs(column.event.syllables or {}) do
    local words = syllable.text.words
    counts[stanza] = words and #words or 1
    limits[stanza] = syllable.text.continues and counts[stanza] > 1 and counts[stanza] - 1 or counts[stanza]
    divisible = divisible or counts[stanza] > 1
  end
  if not divisible then return nil end
  local stanzas = {}
  for stanza in pairs(counts) do stanzas[#stanzas + 1] = stanza end
  table.sort(stanzas)
  return function(from, room)
    local function done(stanza) return from and from[stanza] or 0 end
    local function width(stanza, last) -- from the left edge of the note
      local text = column.event.syllables[stanza].text
      if not text.words then return text.width - (text.lead or 0) end
      local first = done(stanza)
      return text.words[last].to - (first == 0 and (text.lead or 0) or text.words[first + 1].from)
    end
    local least, widths, has_more = 0, {}, false
    for _, stanza in ipairs(stanzas) do
      local first, max = done(stanza) + 1, limits[stanza]
      if first <= max then
        has_more = true
        least = math.max(least, width(stanza, first))
      end
      for last = first, max do
        local w = width(stanza, last)
        if w > room then break end
        widths[#widths + 1] = w
      end
    end
    if not has_more then return {} end
    widths[#widths + 1] = least
    table.sort(widths)
    local places = {}
    for _, limit in ipairs(widths) do
      if limit >= least then
        local place, names, words, rest = {}, {}, 0, false
        for i, stanza in ipairs(stanzas) do
          local last, max = done(stanza), limits[stanza]
          if last < max then
            last = last + 1
            while last < max and width(stanza, last + 1) <= limit do last = last + 1 end
          end
          place[stanza], names[i], words, rest = last, last, words + last, rest or last < counts[stanza]
        end
        place.words, place.name = words, table.concat(names, " ")
        if rest and (not places[1] or places[#places].words < words) then places[#places + 1] = place end
      end
    end
    return places
  end
end

-- One bar with its signs and its marks. change: the clef and key change that it
-- carries. lyric_pad: a function that gives the room before a syllable under the bar,
-- for each stanza. variant: only this part of a repeat bar: "end" or "start" of a
-- repeat-both, with the marks whose affinity puts them there, or "single", what a
-- repeat-start leaves on the line before it, without marks.
local function bar_column(event, change, options, lyric_pad, variant)
  local d, font = options.metrics, options.font
  local bar, message = bars.resolve(event.type, {
    lines = 5, style = options.bar_style, defaults = font.defaults, variant = variant,
    dot = bars.repeats(event.type) and font:box("repeatDot"),
  })
  if not bar then return nil, { origin = event.origin, message = message } end
  local column = { kind = "bar", event = event, bar = bar, lanes = {}, marks = {} }
  column.left, column.right = -bar.ink_left, bar.ink_right
  if bar.glyph then
    local box = font:box(bar.glyph)
    column.glyph_box = box
    column.left = (box.right - box.left) / 2
    column.right = column.left
    bar.left, bar.right = -column.left, column.right
    bar.from, bar.to = 2 + box.bottom, 2 + box.top
  end
  if change then
    column.signs = {}
    -- A breath mark belongs to the preceding note, so it comes first.
    local comma = bar.glyph == "breathMarkComma"
    -- A bar that starts a repeat has clef and key before it; meter follows the bar.
    local starts = bar.variant == "start" or bar.variant == "both"
    local list, room = change_signs(change, not comma and change.clef, starts and change.key, nil, font, d)
    if list then
      local gap = starts and d.sign_repeat or d.clef_change_right
      add_signs(column.signs, list, -column.left - gap - room)
      column.left = column.left + gap + room
      column.begins = list[1].role
    end
    local clef_after = comma and change.clef
    list, room = change_signs(change, clef_after, not starts and change.key, change.meter, font, d)
    if list then
      local small = bar.small
      if event.beside then small = bars.is_small(event.beside.type) end -- an organ: the signs stand under those of the voice
      local gap = clef_after and d.virgula_clef or small and d.small_bar_key or d.bar_key
      add_signs(column.signs, list, column.right + gap)
      column.right = column.right + gap + room
      column.ending = d.sign_end
      column.ends_in_clef = not change.key and not change.meter
      column.sign_pad = (change.key or change.meter) and d.key_change_right or d.clef_change_right
    end
  end
  column.lead, column.reach = column.left, column.right -- room needed inside the margins
  -- a visible bar may end the staff; an invisible one leaves the room to the note before it
  if #bar.strokes > 0 or bar.glyph then column.room = column.right end
  for _, mark in ipairs(event.marks) do
    if variant == "single" or variant and mark.affinity ~= variant and mark.affinity ~= "both" then goto continue end
    local anchor, problem = bars.anchor(bar, mark.align)
    if not anchor then return nil, { origin = mark.origin, message = problem } end
    local half = mark.text.width / 2
    local item = { mark = mark, x = anchor, half = half }
    column.marks[#column.marks + 1] = item
    if mark.text.width <= options.width + 1e-6 then -- a wider one gets no room
      column.lead = math.max(column.lead, half - anchor)
      column.reach = math.max(column.reach, anchor + half)
    end
    ::continue::
  end
  -- The syllables under the bar are strictly centred on it (decision A5): they take
  -- room on their own line and follow the bar. On a divided repeat-both they stay
  -- with the first part.
  if not variant or variant == "end" then
    for stanza, syllable in pairs(event.syllables or {}) do
      column.has_text = true
      local half = syllable.text.width / 2
      column.lanes[stanza] = { left = half, right = half, pad = lyric_pad(stanza), syllable = syllable }
    end
  end
  return column
end

-- The distances between a bar and what comes before it on its line.
local function follow_bar(column, previous, options)
  local font, d, measured = options.font, options.metrics, options.mode == "measured"
  local bar = column.bar
  local visible = #bar.strokes > 0 or bar.glyph
  -- in measured music the lane "bar" keeps the least white from a note
  local pad = previous and previous.kind == "bar" and d.neume_pad or measured and 0 or d.bar_pad
  if measured and previous and previous.kind == "note" then
    column.gap = bar_gap(previous.event, options)
  else
    column.gap = d.bar_before
  end
  column.after = visible and bar or previous and previous.after -- the last visible bar in the row
  if previous and previous.sign_pad and visible then
    pad, column.gap = d.sign_repeat, 0 -- a repeat starts after the signs of another bar
    column.beside_signs = true
  elseif previous and previous.sign_pad then -- keep room even across an invisible bar
    column.ending, column.sign_pad = previous.ending, previous.sign_pad
    if previous.ends_in_clef then
      -- The invisible bar sits at the right edge of the clef.
      column.ends_in_clef, pad, column.gap = true, 0, 0
    end
  elseif column.begins and previous and previous.after and changes.opener { column.event } then
    -- the signs of a bar that starts a repeat come after another bar
    local clef, before = column.begins == "clef-change", previous.after
    pad, column.gap = clef and d.virgula_clef or before.small and d.small_bar_key or d.bar_key, 0
    column.beside_signs = true
  end
  if previous and previous.tie_room then pad = math.max(pad, previous.tie_room) end
  if previous and previous.kind == "note" and chord_tie_from(previous) then -- half of each tie can end the line here
    pad = math.max(pad, tie_start(previous, font) - previous.right + d.chord_tie_cut + 0.1)
  end
  column.lanes.staff = { left = column.left, right = column.right, pad = pad }
  if measured then
    column.lanes.bar = bar_lane(column, previous and previous.kind == "note" and options.bar_note_separation)
  end
  -- After a recited text, see spacing.lua
  local recited = previous and previous.kind == "note" and previous.recited
  if recited then
    pad = d.recite_pad
    previous.lanes.recited = previous.lanes.recited or { left = 0, pad = 0 }
    previous.lanes.recited.right = previous.ink
    column.recited = {}
    for stanza, note in pairs(recited) do
      local lane = "recited " .. stanza
      note.lanes[lane] = { left = 0, right = math.max(note.lanes[stanza].right, note.ink), pad = 0 }
      column.lanes[lane] = { left = column.left, right = column.right, pad = pad }
      column.recited[#column.recited + 1] = lane
    end
  end
  column.held = previous and previous.held
  if recited or previous and previous.kind == "bar" and previous.lanes.recited then
    column.lanes.recited = { left = column.left, right = column.right, pad = pad }
  end
  column.body = previous and body_between(previous, column) or 0
end

-- The last column is the first note after one or more bars. If the music begins with
-- these bars, the line does not break after them. If a repeat starts
-- there, a line break divides these bars at it: see split in breaking.lua. The
-- line that ends there may have the signs of a change at another bar, and the
-- line that begins with the repeat has only the second part of the bar, without
-- signs, so the next column is at another distance from its origin.
local function split_row(columns, prefix, options)
  local d, last = options.metrics, #columns
  local measured = options.mode == "measured"
  local first = last - 1
  while first > 1 and columns[first - 1].kind == "bar" do first = first - 1 end
  if first == 1 then -- nothing comes before these bars, and no line has only bars
    columns[last - 1].break_at = false
    return
  end
  local row = {}
  for k = first, last - 1 do row[#row + 1] = columns[k].event end
  local opener = changes.opener(row)
  if not opener then return end
  local index = first + opener - 1
  columns[last - 1].break_at = index
  local column, following = columns[index], columns[index + 1]
  local closing
  if column.closing then
    closing = { first = index, last = index, [index] = column.closing }
  elseif not changes.line_ends(row, opener) then
    closing = { first = index, last = index, [index] = bar_column(column.event, column.change, options, nil, "single") }
    follow_bar(closing[index], columns[index - 1], options)
  elseif column.change then
    -- a small division ends the line: there, and not within a line, it has the signs
    local carrier = first + changes.last_visible(row, opener) - 1
    closing = { first = carrier, last = index - 1 }
    columns[carrier].keep = true
    for k = carrier, index - 1 do
      local function pad(stanza) return columns[k].lanes[stanza].pad end
      closing[k] = bar_column(columns[k].event, k == carrier and column.change, options, pad)
      follow_bar(closing[k], closing[k - 1] or columns[k - 1], options)
    end
  end
  local bar = bar_column(column.event, nil, options, function() return 0 end, column.closing and "start")
  follow_bar(bar, nil, options)
  bar.gap, bar.prefix, bar.starts = 0, prefix, prefix.starts
  local opening = { [index] = bar }
  local next_col = { body = body_between(bar, following) }
  if column.sign_pad then
    -- On the new line, the signs moved into bar.prefix, so the note after the
    -- repeat bar uses the normal post-bar gap and pad rather than sign_pad.
    for k = index + 1, last do
      local target = k == index + 1 and next_col or {}
      local orig = columns[k]
      if orig.kind == "note" then
        target.gap = measured and options.bar_distance_after or d.bar_after
        local lanes = {}
        for lane, extent in pairs(orig.lanes) do lanes[lane] = extent end
        lanes.staff = setmetatable({ pad = measured and 0 or d.bar_pad }, { __index = orig.lanes.staff })
        lanes.bar = lanes.bar and bar_lane(orig, options.bar_note_separation)
        target.lanes = lanes
      else
        target.sign_pad, target.ending = false, false
      end
      opening[k] = setmetatable(target, { __index = orig })
    end
  else
    opening[index + 1] = setmetatable(next_col, { __index = following })
  end
  if columns[last].break_accidentals then
    local base_note = opening[last] or columns[last]
    local with_acc = apply_break_accidental(base_note)
    local prev_col = opening[last - 1] or columns[last - 1]
    with_acc.body = body_between(prev_col, with_acc)
    opening[last] = with_acc
  end
  column.split = { closing = closing, opening = opening }
end

-- The cost of a line break after the bar in column k. An invisible bar with a text of
-- the lyrics is no division, also with another invisible bar after it: the last visible
-- bar of the row decides, or else it is like the end of a word.
local function bar_penalty(columns, k, d)
  local column = columns[k]
  local function visible(bar) return #bar.strokes > 0 or bar.glyph end
  if not visible(column.bar) then
    for i = k, 1, -1 do
      if columns[i].kind ~= "bar" then break end
      if columns[i].has_text and not visible(columns[i].bar) then
        return column.after and column.after.penalty or d.break_word
      end
    end
  end
  return column.bar.penalty
end

-- The cost of a line break after the column k, the only place for one between two notes.
-- usual: without the parts of a psalm tone. They are those of the notes on both sides.
local function break_penalty(columns, k, usual, d)
  local before, after = k, k + 1
  while before > 0 and columns[before].kind == "bar" do before = before - 1 end
  while columns[after].kind == "bar" do after = after + 1 end
  local part, link = before > 0 and columns[before].event.part, columns[after].link
  local following, direct = columns[after].event.part, after == before + 1
  local same_accent = before > 0 and columns[before].event.accent_group ~= nil
    and columns[before].event.accent_group == columns[after].event.accent_group
  if not part then return same_accent and usual + d.break_cadence or usual end
  if part == following then return (model.cadences[part] or same_accent) and usual + d.break_cadence or usual end
  if not direct or link == links.part or link == links.word then -- not inside a word
    if part == "mediatio" then return d.break_mediatio elseif part == "flexa" then return d.break_flexa end
  end
  return direct and following and usual + d.break_part or usual
end

-- What the staves of an organ under free chant cannot have yet, for the message of an
-- error, or nil.
local function beyond_accompaniment(event)
  return event.role == "recite" and "a reciting note is not engraved yet"
    or event["function"] == "additional" and "a note with function=additional is not engraved yet"
    or event.shape and event.shape ~= "normal" and ("a note with shape=%s is not engraved yet"):format(event.shape)
    or event.neume and "a neumatic group is not engraved; write a slur with ( and ), which organ-slurs=true shows"
end

-- Returns the columns and the melismas: for each stretch of notes without a new
-- syllable in any stanza, { first, last = columns, groups = how many, named }.
-- Without separators or names the notes are one group, whatever bars divide them.
local function build_columns(voice, options, stanzas, skip_beams)
  local d, font, measured = options.metrics, options.font, options.mode == "measured"
  local accompaniment = options.accompaniment -- a voice of an organ under free chant
  local ties = measured or accompaniment and options.organ_ties -- are they drawn?
  local columns, melismas, melisma = {}, {}, nil
  local states, carried, trailing = changes.resolve(voice.events, voice.staff.clef, voice.staff.key, voice.staff.meter)
  local metrical = measured and beam.annotate(voice, options.bar_before) or nil
  local predicted_beams = measured and beam.group_events(voice, states, carried, metrical, options, skip_beams) or nil
  local prefixes = {} -- what begins a line, by clef, key and optional meter
  local function prefix_for(state, shown_meter, meter_id)
    local name = state.clef .. " " .. state.key .. " " .. (shown_meter and shown_meter.text or "-") .. " " .. (meter_id or "")
    prefixes[name] = prefixes[name] or build_prefix(state, font, d, shown_meter, meter_id)
    return prefixes[name]
  end
  local signs = options.staff_signs or keys.signs(voice.events, voice.staff.key, options.mode, options.reminded, ties)
  local function hyphen_room(stanza)
    local hyphen = options.hyphens[stanza]
    return hyphen and hyphen.width + 2 * d.hyphen_pad or 0
  end
  local recited = {} -- per stanza: the reciting note that has the text of the present one
  local continues -- see below
  -- Before a syllable under a bar. A dagger or a star ends the word before it; any
  -- other text may be in the middle of a word, whose hyphen comes first.
  local function lyric_pad(stanza)
    return continues[stanza] and hyphen_room(stanza) or d.word_pad
  end
  continues = {} -- per stanza: the previous syllable's word goes on
  local open = {}      -- per stanza: event index where the current syllable ends
  local wanted         -- the last line break since the note before
  local prev_part      -- the part of the previous note in this voice
  local row_meter, row_meter_id -- meter change carried by a bar before the next note
  for _, event in ipairs(voice.events) do
    if event.kind == "break" then wanted = event end
    if event.kind ~= "note" and event.kind ~= "bar" then goto continue end -- see states and carried
    local previous = columns[#columns]
    local column
    if event.kind == "note" then
      local beyond = accompaniment and beyond_accompaniment(event)
      if beyond then return nil, { origin = event.origin, message = ("the note '%s': on the staves of an organ under free chant, %s"):format(event.id, beyond) } end
      if event.rest and not measured and not accompaniment then
        return nil, { origin = event.origin, message = "rests are not supported yet when mode=free" }
      end
      if #event.pitches > 1 then
        local problem = not measured and not accompaniment and "chords are not supported yet when mode=free"
          or options.voice_dir and "chords are not supported yet on a staff shared by two voices"
          or event.role == "recite" and "a reciting note cannot be a chord yet"
        if problem then return nil, { origin = event.origin, message = problem } end
        local positions = {}
        for i, p in ipairs(event.pitches) do positions[i] = pitch.position(p, states[event].clef) end
        if not chord.fits(positions) then
          return nil, { origin = event.origin, message =
            ("the chord '%s' has three notes within a second, which do not fit on the two sides of one stem"):format(event.id) }
        end
      end
      local parenthesized = false
      if event["function"] == "additional" then
        if options.additional_notes == "parentheses" or stanzas == 0 then
          parenthesized = true
        else
          for stanza = 1, stanzas do
            local covered = (event.syllables and event.syllables[stanza] ~= nil)
              or (open[stanza] ~= nil and event.index <= open[stanza])
            if not covered then
              parenthesized = true
              break
            end
          end
        end
      end
      if parenthesized and #event.pitches > 1 then
        return nil, { origin = event.origin, message = "an additional note in parentheses cannot be a chord yet" }
      end
      column = note_column(event, signs[event], font, states[event].clef, options, parenthesized, predicted_beams and predicted_beams[event] or nil)
      if event.part and event.part ~= prev_part then column.starts_part = event.part end
      prev_part = event.part
      local same_syllable, starts_word = false, true
      for stanza, last in pairs(open) do
        if event.index <= last then same_syllable = true end
      end
      for stanza, syllable in pairs(event.syllables or {}) do
        same_syllable = false
        if continues[stanza] then starts_word = false end
      end
      -- what comes between the previous note and this one
      local neume, before = event.neume, previous and previous.kind == "note" and previous.event.neume
      local held = recited
      recited = {}
      if not event.rest then
        for stanza, note in pairs(held) do
          if event.index <= open[stanza] then recited[stanza] = note end
        end
        if event.role == "recite" then
          for stanza in pairs(event.syllables or {}) do recited[stanza] = column end
        end
      end
      column.recited = next(recited) and recited or nil
      column.held = column.recited and event.role ~= "recite" or nil
      local link
      if not measured then
        link = starts_word and "word" or "syllable"
        if same_syllable then
          link = previous and previous.kind == "note" and neume ~= before and "group" or "neume"
        elseif neume and before and not event.syllables then -- groups without lyrics
          link = neume == before and "neume" or "group"
        end
        -- a part of a psalm tone has more space before it, but not inside a word (P6)
        local part, part_before = event.part, previous and previous.kind == "note" and previous.event.part
        if part and part_before and part ~= part_before and (link == "word" or link == "group" and not same_syllable) then
          local inside = false
          for stanza, last in pairs(open) do
            local sung = event.index <= last and not (event.syllables and event.syllables[stanza])
            if sung or continues[stanza] then inside = true end
          end
          if not inside then link = "part" end
        end
        column.link = links[link]
        local index = #columns + 1
        if not same_syllable then
          melisma = nil
          if event.syllables then
            melisma = { first = index, last = index, groups = 1 }
            melismas[#melismas + 1] = melisma
          end
        elseif melisma then
          melisma.last = index
          if link == "group" or previous.kind == "bar" then melisma.groups = melisma.groups + 1 end
        end
        if melisma and neume then melisma.named = true end
        -- one slur covers a note and the one before it; a reciting note has none
        column.slurred = link == "neume"
          and previous ~= nil and previous.kind == "note" and previous.event.role ~= "recite" and event.role ~= "recite"
      end
      local gap, pad
      if measured then
        if previous and previous.kind == "bar" then
          gap = previous.ends_in_clef and 0 or (previous.sign_pad or options.bar_distance_after)
          pad = previous.sign_pad or 0 -- see bar_lane
        elseif previous then
          gap = measured_gap(previous, column, d)
          pad = math.max(d.measured_pad_min, gap * d.measured_pad_scale)
        else
          gap, pad = 0, d.measured_pad_min
        end
      else
        pad = accompaniment and options.organ_note_separation or d[column.link.pad]
        if previous and previous.kind == "bar" then pad = d.bar_pad end
        if previous and previous.kind == "note" and previous.tie_room then pad = math.max(pad, previous.tie_room) end
      end
      local own_left = column.left
      column.own_left = own_left
      if ties and event.tie_from then
        local missing, reminders = false, {}
        for i, p in ipairs(event.pitches) do
          local name = accidentals[p.alter]
          if not event.held[i] then reminders[i] = column.accidentals[i] and { name = column.accidentals[i].name }
          elseif name and (p.alter ~= keys.alteration(states[event].key, p.step) or keys.altered_unison(event.pitches, i)) then
            reminders[i], missing = { name = name }, missing or not column.accidentals[i]
          end
        end
        if missing then
          if column.chord then
            local again = clone_column(column)
            again.accidentals = reminders
            apply_measured_parts(again, font, d, predicted_beams and predicted_beams[event])
            column.break_accidentals, column.break_left = again.accidentals, again.left
          else
            local x, reach = lone_accidental(reminders[1].name, column.positions[1], column.half, column.head_half, font, d)
            reminders[1].x = x
            column.break_accidentals = reminders
            column.break_left = math.max(own_left, reach)
          end
        end
      end
      if chord_tie_to(column) and previous then -- room for the ties
        local after = tie_end(column, font) + column.left
        if previous.kind == "bar" then
          pad = math.max(pad, d.chord_tie_cut + 0.15 - after)
        else
          pad = math.max(pad, tie_start(previous, font) - previous.right + d.chord_tie_length - after)
        end
      end
      if carried[event] then
        local list, room
        list, room, previous.courtesy, previous.ending = change_before(carried[event], options, not measured and link == "neume" and previous.kind == "note")
        local beside = own_left
        if chord_tie_to(column) then beside = beside + d.chord_tie_clef end -- for the end of the arch
        column.signs = {}
        add_signs(column.signs, list, -beside - room)
        column.left = beside + room
      elseif not measured and previous and previous.sign_pad then
        pad = previous.sign_pad
      end
      column.lanes.staff = { left = column.left, first = column.break_left or own_left, right = column.right, pad = pad }
      if measured then
        local beside = previous and previous.kind == "bar" and not previous.sign_pad
        column.lanes.bar = bar_lane(column, beside and options.bar_note_separation)
        column.bar_gap = bar_gap(event, options) -- for several staves
      end
      for stanza, syllable in pairs(event.syllables or {}) do
        local left, right = syllable_extent(syllable, syllable.text, column, options)
        column.lanes[stanza] = {
          left = left, right = right, syllable = syllable,
          pad = continues[stanza] and hyphen_room(stanza) or link == "part" and d.part_word_pad or d.word_pad,
          gap = link == "part" and d.part_word_gap or nil,
          tail = syllable.text.continues and hyphen_room(stanza) - d.hyphen_pad or 0,
        }
        continues[stanza] = syllable.text.continues
        open[stanza] = syllable.last.index
      end
      if event.symbol and event.symbol.print and not event.symbol.same_as then
        column.lanes.symbol = symbols.lane(event.symbol, column, options.chord_symbol_separation)
      end
      if previous and previous.kind == "bar" and previous.lanes.recited and not previous.ends_in_clef then
        local left = column.left -- the first thing of this note
        for stanza in pairs(event.syllables or {}) do left = math.max(left, column.lanes[stanza].left) end
        column.lanes.recited = { left = left, right = 0, pad = d.recite_pad }
      end
      if previous then
        if measured then
          column.gap = gap
        elseif previous.kind == "bar" then
          column.gap = previous.ends_in_clef and 0 or d.bar_after
        else
          column.gap = d[column.link.gap]
        end
      end
      if previous and previous.kind == "note" and previous.ink > previous.right + 1e-6 then -- see widen
        column.after_wide = true
        column.lanes.figure = { left = column.left, first = 0, right = -column.half, pad = d.breve_pad }
      end
      column.room = note_room(column, font, d)
      if not event.rest and event.role == "recite" and wide_recite[options.recite_note] then
        local texts = {}
        for stanza, syllable in pairs(event.syllables or {}) do texts[stanza] = syllable.text end
        widen(column, texts, d, options.recite_note == "breve-wide-filled", font)
      end
      local places = not event.rest and event.role == "recite" and recite_places(column)
      if places then
        column.parts = { places = places, white = d.recite_white, column = function(from, to, base) return recite_piece(column, from, to, base, options) end }
        column.parts.penalty = d.break_recite + ((model.cadences[event.part] or event.accent_group) and d.break_cadence or 0)
      end
      column.line_break, wanted = wanted, nil
    else
      local problem
      column, problem = bar_column(event, carried[event], options, lyric_pad)
      if not column then return nil, problem end
      column.change = carried[event]
      if carried[event] and carried[event].meter then
        row_meter, row_meter_id = carried[event].meter, carried[event].meter_id
      end
      follow_bar(column, previous, options)
      if bars.repeats(event.type) == "both" then
        column.closing = bar_column(event, carried[event], options, lyric_pad, "end")
        follow_bar(column.closing, previous, options)
      end
      for stanza in pairs(event.syllables or {}) do continues[stanza] = false end
      for _, mark in ipairs(event.marks) do
        if mark.text.width > options.width + 1e-6 then
          options.warn(mark.origin, ("the mark '%s' is %.1f staff spaces wide, but the line has %.1f; it will pass the margins")
            :format(mark.id, mark.text.width, options.width))
        end
      end
    end
    column.gap = column.gap or 0
    local left = column.left -- with its accidental, which must not hide the space before it
    if previous and previous.kind == "note" and column.link == links.neume and not column.signs then
      left = column.half -- a group stays tight: only the pad comes before its accidentals
    end
    column.body = previous and (measured and body_between(previous, column) or previous.right + left) or 0
    if #columns == 0 then
      column.prefix = prefix_for(states[event], voice.staff.meter, nil)
    elseif event.kind == "note" then
      local line_meter = (carried[event] and carried[event].meter) or row_meter
      local line_meter_id = (carried[event] and carried[event].meter and carried[event].meter_id) or row_meter_id
      column.prefix = prefix_for(states[event], line_meter, line_meter_id)
      row_meter, row_meter_id = nil, nil
    else
      column.prefix = prefix_for(states[event])
    end
    column.starts = column.prefix.starts
    columns[#columns + 1] = column
    if column.kind == "note" and previous and previous.kind == "bar" then
      split_row(columns, column.prefix, options)
    end
    ::continue::
  end
  if trailing then -- as at a line break
    local last = columns[#columns]
    local _
    _, _, last.courtesy, last.ending = change_before(trailing, options)
  end

  for k, column in ipairs(columns) do
    column.begins = measured and model.begins(column.event)
    local next_column = columns[k + 1]
    local group = next_column and next_column.event.tuplet
    if next_column and next_column.kind ~= "bar" and (not group or next_column.event == group.first) then
      local at = k -- the only place between two notes where a line may end
      if column.kind == "bar" then
        if column.break_at ~= nil then at = column.break_at end
        if at then columns[at].penalty = break_penalty(columns, at, bar_penalty(columns, at, d), d) end
      elseif measured then
        column.penalty = break_penalty(columns, k, d.break_mid_measure, d)
      else
        column.penalty = break_penalty(columns, k, d[next_column.link.penalty], d)
      end
      if at then columns[at].cuts_tie = measured and next_column.event.tie_from ~= nil end
      local line_break = next_column.line_break
      if at and line_break then columns[at].forced, columns[at].ragged = true, line_break.ragged end
      if at and options.custos and not next_column.rest then
        local split = columns[at].split
        local target
        if split then
          target = split.closing and split.closing[split.closing.last] or columns[at - 1]
        else
          target = columns[at]
        end
        if target then
          local custos = build_custos(next_column, font, d)
          target.custos = custos
          target.ending = (target.ending or 0) + custos_extra_ending(target, custos, d, font.defaults.legerLineExtension)
        end
      end
    end
  end
  -- If a line break ends right after the first note of a predicted beam group,
  -- that note becomes an isolated flagged singleton. Reserve the extra room in
  -- `ending` (used only when a line ends there, after custos_extra_ending has
  -- run) so breaking.choose preserves line_right and custos_gap.
  if measured then
    for _, column in ipairs(columns) do
      if column.kind == "note" and column.beamed_first then
        local flagged = restore_flagged_column(column, font, d)
        local extra = flagged.room - column.room
        if column.chord then extra = extra + math.max(0, flagged.left - column.left) end
        if extra > 1e-9 then
          column.singleton_extra = extra
          column.ending = (column.ending or 0) + extra
        end
      end
    end
  end
  local row, has_text = {}, false
  for _, column in ipairs(columns) do
    if column.kind == "bar" then
      row[#row + 1], has_text = column, has_text or column.has_text or column.lanes.recited
      for _, bar in ipairs(has_text and row or {}) do bar.text_row = true end
    else row, has_text = {}, false end
  end
  for _, item in ipairs(melismas) do
    if not item.named then item.groups = 1 end
  end
  return columns, melismas, metrical
end

-- Move each bar to the point nearest the middle of the gap between the
-- neighbouring heads that its rods and the edges of the line allow. An
-- accidental limits the room but does not move the middle. This runs after
-- justification. The bars with a text between two notes are already there: the
-- spacing moves the notes apart for the text, and not the bar.
local function recentre_bars(columns, first, last, xs, width, justified, measured)
  -- Work backwards so an invisible bar after a clef follows the note
  -- before the clef itself moves up to that bar.
  for k = last, first, -1 do
    local column = columns[k]
    if column.kind == "bar" and not xs.placed[k] then
      local low, high = column.lead, width - column.reach
      local function lanes(i) return (xs.plain[i] or columns[i]).lanes end
      for lane, extent in pairs(lanes(k)) do
        local lane_low, lane_high = extent.left, width - extent.right
        for p = k - 1, first, -1 do
          local other = lanes(p)[lane]
          if other then
            lane_low = xs[p] + other.right + extent.pad + extent.left
            break
          end
        end
        for n = k + 1, last do
          local other = lanes(n)[lane]
          if other then
            lane_high = xs[n] - other.left - other.pad - extent.right
            break
          end
        end
        low, high = math.max(low, lane_low), math.min(high, lane_high)
      end
      local before, after = columns[k - 1], columns[k + 1]
      if k == last then
        if justified then
          local function room(i, edge) -- how far this bar can go to the right
            for _, extent in pairs(columns[i].lanes) do edge = math.max(edge, extent.right) end
            return width - edge - xs[i]
          end
          local shift = math.max(0, room(k, math.max(column.reach, (column.room or 0) + (column.ending or 0))))
          -- a bar with the signs of a change before it goes with the bar before them, if there is one
          local from = k
          while from > first and columns[from - 1].kind == "bar" and columns[from].beside_signs do
            from = from - 1
            shift = math.min(shift, math.max(0, room(from, columns[from].reach)))
          end
          for i = from, k do xs[i] = xs[i] + shift end
        end
      elseif column.ends_in_clef then
        -- Keep the small clef beside the note even when the lyrics push it away.
        if low <= high then xs[k] = high end
      elseif not measured and k > first and before.kind == "note" and after.kind == "note" then
        local middle = (xs[k - 1] + before.right + xs[k + 1] - after.half) / 2
        -- a bar is centred together with its repeat dots and the signs of a change around it
        middle = middle + (column.left - column.right) / 2
        if low <= high then
          xs[k] = math.min(math.max(middle, low), high)
        end
      end
    end
  end
end

local function rule(list, x1, x2, y1, y2, role)
  list[#list + 1] = { op = "rule", x1 = x1, x2 = x2, y1 = y1, y2 = y2, role = role }
end

local function draw_bar(list, column, x, ensemble_bar)
  local bar, before = column.bar, #list
  if bar.glyph then
    list[#list + 1] = { op = "glyph", name = bar.glyph, x = x + bar.left - column.glyph_box.left, y = 2, role = "bar", id = column.event.id }
  end
  for _, stroke in ipairs(bar.strokes) do
    if ensemble_bar and stroke.style == "dotted" and
      (column.event.span == "group" or column.event.span == "mensurstrich") then
      rule(list, x + stroke.x1, x + stroke.x2, stroke.from, stroke.to, "bar")
      list[#list].dotted = true
    elseif stroke.style == "dotted" then
      local size = stroke.x2 - stroke.x1
      local count = math.max(2, math.floor((stroke.to - stroke.from) / 0.5 + 0.5) + 1)
      for i = 0, count - 1 do
        local y = stroke.from + (stroke.to - stroke.from - size) * i / (count - 1)
        rule(list, x + stroke.x1, x + stroke.x2, y, y + size, "bar")
      end
    else
      rule(list, x + stroke.x1, x + stroke.x2, stroke.from, stroke.to, "bar")
    end
    list[#list].id = column.event.id
  end
  for _, dot in ipairs(bar.dots) do
    list[#list + 1] = { op = "glyph", name = "repeatDot", x = x + dot.x, y = dot.y, role = "repeat-dot" }
  end
  if bar.variant then -- a repeat bar can have pieces on two lines
    for i = before + 1, #list do list[i].id, list[i].variant = column.event.id, bar.variant end
  end
end

-- The signs of the changes around the column k of a line, with their places. At
-- the end of the line they are courtesy signs; those before the first note are
-- not needed, because the line begins with the new clef and signature.
local function signs_at(columns, k, first, last, x, width, d)
  local found, column = {}, columns[k]
  if column.signs and (k > first or column.kind == "bar") then add_signs(found, column.signs, x) end
  if column.kind == "bar" and #found > 0 then
    local ends = true -- only invisible bars may follow it
    for after = k + 1, last do ends = ends and columns[after].kind == "bar" end
    for _, sign in ipairs(found) do sign.courtesy = ends or nil end
  end
  if k == last and column.courtesy then
    local before = #found
    local shift = column.custos and (d.custos_gap + column.custos.width) or 0
    add_signs(found, column.courtesy, width - shift)
    for i = before + 1, #found do found[i].courtesy = true end
  end
  return found
end

-- One slur, or the part of one on this line, from the column `from` to the
-- column `to`. side: 1 above the notes, -1 below them. Everything here is
-- measured away from the notes, so that both sides follow the same rules.
local function fit_slur(columns, from, to, xs, width, side, cut_left, cut_right, shape, options)
  local line = options.line
  local d, font = options.metrics, options.font
  local extension, thickness = font.defaults.legerLineExtension, font.defaults.legerLineThickness / 2
  local obstacles, highest = {}, -math.huge
  local first, last -- the columns of the first and last notes
  local opening = -math.huge -- the highest end of the bars before the first note
  local tops, middles = {}, {}
  local courtesy = -math.huge -- the highest courtesy sign after the last note
  for k = from, to do
    local column, x = columns[k], xs[k]
    for _, sign in ipairs(signs_at(columns, k, line.first, line.last, x, width, d)) do
      local size = sign.scale or 1
      for _, step in ipairs(font:outline(sign.name, side)) do
        obstacles[#obstacles + 1] = {
          x1 = sign.x + step.x1 * size, x2 = sign.x + step.x2 * size, top = side * sign.y + step.top * size,
        }
      end
      if sign.courtesy and sign.x1 > x then courtesy = math.max(courtesy, side > 0 and sign.top or -sign.bottom) end
    end
    if k == line.last and column.custos then
      local c = column.custos
      local cx2 = width - d.sign_end
      local cx1 = cx2 - c.shape_width
      local cy = side * c.y
      local c_top = cy + (side > 0 and c.top or -c.bottom)
      obstacles[#obstacles + 1] = { x1 = cx1, x2 = cx2, top = c_top }
      courtesy = math.max(courtesy, c_top)
      if math.abs(c.y) >= 3 then
        local ledger = (cy > 0 and math.floor(cy) or -3) + thickness
        obstacles[#obstacles + 1] = { x1 = cx1 - extension, x2 = cx1 + c.head_width + extension, top = ledger }
        courtesy = math.max(courtesy, ledger)
      end
      if c.accidental then
        local abox = font:box(c.accidental)
        local ax = cx1 + c.accidental_x
        for _, step in ipairs(font:outline(c.accidental, side)) do
          obstacles[#obstacles + 1] = { x1 = ax + step.x1, x2 = ax + step.x2, top = cy + step.top }
        end
        courtesy = math.max(courtesy, cy + (side > 0 and abox.top or -abox.bottom))
      end
    end
    if column.kind == "note" then
      first, last = first or k, k
      local position = column.positions[1]
      local y = side * position
      local size = column.scale or 1
      local top = y + (side > 0 and column.box.top or -column.box.bottom)
      middles[k] = x + (column.head_ink - column.head_half) / 2 -- of the head
      local function add(glyph, at, scale) -- at: origin of the glyph
        local s = scale or 1
        for _, step in ipairs(font:outline(glyph, side)) do
          obstacles[#obstacles + 1] = { x1 = at + step.x1 * s, x2 = at + step.x2 * s, top = y + step.top * s }
        end
      end
      if column.glyph then
        add(column.glyph, x - column.head_half - column.head_box.left, size)
      else
        obstacles[#obstacles + 1] = {
          x1 = x - column.head_half, x2 = x + column.head_ink,
          top = y + (side > 0 and column.head_box.top or -column.head_box.bottom),
        }
      end
      if column.paren_left then
        add("noteheadParenthesisLeft", x + column.paren_left.x, size)
        add("noteheadParenthesisRight", x + column.paren_right.x, size)
      end
      if math.abs(y) >= 3 then -- the outermost ledger line
        local ledger = (y > 0 and math.floor(y) or -3) + thickness
        obstacles[#obstacles + 1] = { x1 = x - column.head_half - extension, x2 = x + column.head_ink + extension, top = ledger }
        top = math.max(top, ledger)
      end
      local sign = column.accidentals[1]
      if sign then add(sign.name, x + sign.x) end
      tops[k], highest = top, math.max(highest, top)
    elseif #column.bar.strokes > 0 or column.bar.glyph then
      local bar = column.bar
      for _, dot in ipairs(bar.dots) do -- before the strokes, which must be the last obstacle
        local box = font:box("repeatDot")
        obstacles[#obstacles + 1] = { x1 = x + dot.x + box.left, x2 = x + dot.x + box.right, top = side * dot.y + box.top }
      end
      obstacles[#obstacles + 1] = { x1 = x + bar.left, x2 = x + bar.right, top = side > 0 and bar.to or -bar.from }
      if not first then opening = math.max(opening, obstacles[#obstacles].top) end
    end
  end
  local left = { x = middles[first], top = tops[first] }
  local right = { x = middles[last], top = tops[last] }
  if cut_left then
    -- it begins beyond the bars that open the line, instead of diving around them
    left = { x = options.prefix.edge + d.slur_start, top = math.max((tops[first] + highest) / 2 + d.slur_cut, opening), cut = true }
  end
  if cut_right then
    right = { x = width, top = (tops[last] + highest) / 2 + d.slur_cut, cut = true }
    -- a bar at the end of the line is under the end of the slur
    if last < to and #obstacles > 0 then right.top = math.max(right.top, obstacles[#obstacles].top) end
    -- it ends beyond the courtesy signs, and does not fall to the note after them
    right.top = math.max(right.top, courtesy)
  end
  local curve = slur.fit(left, right, obstacles, shape)
  if side < 0 then curve = slur.mirror(curve) end
  curve.op = "curve"
  curve.note, curve.last = columns[first].event.id, columns[last].event.id
  curve.cut_left, curve.cut_right = cut_left or nil, cut_right or nil
  return curve
end

-- Resolve absolute stem bounds { x1, x2, y1, y2, dir, tip } for column k on a line.
local function resolved_stem(columns, k, xs, options)
  local bstem = options.beam_stems and options.beam_stems[k]
  if bstem then return bstem end
  local st = columns[k].stem
  if not st then return nil end
  local x = xs[k]
  return { x1 = x + st.x1, x2 = x + st.x2, y1 = st.y1, y2 = st.y2, dir = st.dir, tip = st.tip }
end

-- Exact outer edge of a beam polygon facing `side` (+1 above, -1 below) in mirrored
-- coordinates at horizontal coordinate x (assuming x lies in [b.x1, b.x2]).
local function beam_edge_at(b, x, side)
  local p = b.points
  local xl, yo1, xr, yo2, yi2, yi1 = p[1], p[2], p[3], p[4], p[6], p[8]
  local t = math.max(0, math.min(1, (x - xl) / math.max(xr - xl, 1e-6)))
  local yo = yo1 + t * (yo2 - yo1)
  local yi = yi1 + t * (yi2 - yi1)
  return math.max(side * yo, side * yi)
end

-- Is this recorded ink a barline or its dots? A curve crosses these.
local function is_bar(object) return object.name == "a bar" or object.name == "a repeat dot" end

-- Both voices use the same staff coordinates. Reuse the ink recorded
-- for mark placement, projecting it onto the side of the current arc.
local function companion_ink(options, obstacles, side, left, right)
  for _, o in ipairs(options.companion or {}) do
    if not is_bar(o) and o.x2 > left - 0.25 and o.x1 < right + 0.25 then
      local top = o.curve and o.curve.top or o.top
      local bottom = o.curve and o.curve.bottom or o.bottom
      obstacles[#obstacles+1] = { x1 = o.x1, x2 = o.x2, top = side > 0 and top or -bottom, companion = true }
    end
  end
end

-- Fit one tie (or half-tie at a line break) in mode=measured. tie.i and tie.j are the
-- numbers of the note in the first chord and in the second; tie.chord: one of the two is a
-- chord, and both ends have the places of its ties.
local function fit_measured_tie(tie, columns, first, last, xs, width, event_col, options)
  local d, font = options.metrics, options.font
  local defaults = font.defaults
  local k1, k2 = event_col[tie.from], event_col[tie.to]
  if not k1 and not k2 then return nil end
  local side = tie.side_dir
  local cut_left, cut_right = (k1 == nil), (k2 == nil)
  local extension, lhalf = defaults.legerLineExtension, defaults.legerLineThickness / 2

  local function end_y(y_eff)
    local on_line = math.abs(y_eff - math.floor(y_eff + 0.5)) < 1e-6
    return y_eff + (on_line and 0.30 or 0.22)
  end

  local tx1, y0, tx2, y3, dot_right
  if k1 then
    local col1, x1_col = columns[k1], xs[k1]
    local y1_eff = side * col1.positions[tie.i]
    y0 = end_y(y1_eff)
    tx1 = x1_col + (tie.chord and tie_start(col1, font) or col1.head_ink + 0.15)
    local st1 = resolved_stem(columns, k1, xs, options)
    if st1 and st1.dir == side and st1.x2 + 0.15 > tx1 then tx1 = st1.x2 + 0.15 end
    -- Un-beamed flag on the tie side: start cleanly past the flag ink.
    if col1.flag and not (options.beam_stems and options.beam_stems[k1]) and st1 and st1.dir == side then
      local flag_near = side > 0 and col1.flag.bottom or -col1.flag.top
      if flag_near <= y0 + 0.85 then
        tx1 = math.max(tx1, x1_col + col1.flag.x2 + 0.15)
      end
    end
    for _, dot in ipairs(not tie.chord and col1.dots or {}) do
      if side * dot.y >= y1_eff - 0.15 then
        dot_right = math.max(dot_right or -math.huge, x1_col + dot.x2)
      end
    end
  end

  if k2 then
    local col2, x2_col = columns[k2], xs[k2]
    local y2_eff = side * col2.positions[tie.j]
    y3 = end_y(y2_eff)
    local sign2 = col2.accidentals[1]
    if tie.chord then
      tx2 = x2_col + tie_end(col2, font)
    elseif sign2 then
      local abox = font:box(sign2.name)
      tx2 = x2_col + sign2.x + abox.left - 0.15
    else
      tx2 = x2_col - col2.head_half - 0.15
      local st2 = resolved_stem(columns, k2, xs, options)
      if st2 and st2.dir == side and st2.x1 - 0.15 < tx2 then tx2 = st2.x1 - 0.15 end
    end
  else
    -- Outgoing half-tie at the end of the line: stop cleanly before courtesy signs,
    -- custos, or the closing barline while never bypassing `limit`.
    local limit = width - 0.08
    for k = k1, last do
      for _, sign in ipairs(signs_at(columns, k, first, last, xs[k], width, d)) do
        if sign.x1 > tx1 - 0.15 then limit = math.min(limit, sign.x1 - 0.14) end
      end
    end
    local custos = columns[last].custos
    if custos then
      limit = math.min(limit, width - d.sign_end - custos.width - 0.18)
      if tie.chord and math.abs(custos.y) >= 3 then -- the ties of a chord are at any height
        limit = math.min(limit, width - d.sign_end - custos.shape_width - extension - 0.08)
      end
    end
    local bar_x1
    for k = k1 + 1, last do
      local col = columns[k]
      if col.kind == "bar" and (#col.bar.strokes > 0 or col.bar.glyph) then
        bar_x1 = xs[k] + col.bar.ink_left
        break
      end
    end
    if not bar_x1 then -- the bar may be written only in the other voice
      for _, o in ipairs(options.companion or {}) do
        if is_bar(o) and o.x1 > tx1 then bar_x1 = math.min(bar_x1 or math.huge, o.x1) end
      end
      if bar_x1 then limit = math.min(limit, bar_x1 - 0.10) end
    end
    local start_for_dot = (dot_right and limit - (dot_right + 0.14) >= 0.30) and math.max(tx1, dot_right + 0.14) or tx1
    if bar_x1 and bar_x1 - 0.10 <= limit and bar_x1 - 0.10 - start_for_dot >= 0.35 and bar_x1 - 0.10 - start_for_dot <= d.cut_tie_reach then
      tx2 = bar_x1 - 0.10
    else
      tx2 = math.min(limit, start_for_dot + 1.8)
    end
    -- On ultra-tight lines before a courtesy sign, nudge tx1 slightly closer to the
    -- head (never less than +0.10) rather than crossing `limit`.
    if tx2 - tx1 < 0.35 and not dot_right and not tie.chord and not (columns[k1].flag and not (options.beam_stems and options.beam_stems[k1])) then
      tx1 = math.min(tx1, xs[k1] + columns[k1].head_ink + 0.10)
    end
    tx2 = math.min(limit, math.max(tx2, tx1 + 0.28))
    y3 = y0
  end

  if cut_left then
    local bar_right
    for k = first, k2 - 1 do
      local col = columns[k]
      if col.kind == "bar" and (#col.bar.strokes > 0 or col.bar.glyph) then
        bar_right = math.max(bar_right or -math.huge, xs[k] + col.bar.ink_right)
      end
    end
    if not bar_right then
      for _, o in ipairs(options.companion or {}) do
        if is_bar(o) and o.x2 < tx2 then bar_right = math.max(bar_right or -math.huge, o.x2) end
      end
    end
    if bar_right then
      tx1 = math.max(bar_right + 0.18, tx2 - 1.35)
    else
      tx1 = math.max(options.prefix.edge + d.slur_start, tx2 - 1.5)
    end
    if tx1 > tx2 - 0.55 then
      tx1 = math.max((bar_right or options.prefix.edge) + 0.15, tx2 - 0.60)
    end
    y0 = y3
  end

  local dot_pad = cut_right and 0.14 or 0.18
  local dot_min_span = cut_right and 0.30 or 0.55
  if dot_right and tx2 - (dot_right + dot_pad) >= dot_min_span then
    tx1 = math.max(tx1, dot_right + dot_pad)
  end

  -- From a note with ledger lines towards the staff, across a new clef: beyond those lines,
  -- like the ties of a chord. Ties with a side asked for stay as they are, and so do those
  -- on a shared staff, which cannot change sides and would be far too deep.
  if tie.over_clef and not tie.chord and not tie.voiced then
    local out = extension + 0.08
    if side * columns[k1].positions[1] < -3 - 1e-6 then tx1 = math.max(tx1, xs[k1] + columns[k1].head_ink + out) end
    if side * columns[k2].positions[1] < -3 - 1e-6 then tx2 = math.min(tx2, xs[k2] - columns[k2].head_half - out) end
  end

  if tie.inset then tx1, tx2 = tx1 + tie.inset, tx2 - tie.inset end

  local obstacles = {}
  if k1 and not tie.chord then
    local col1, x1_col = columns[k1], xs[k1]
    for _, dot in ipairs(col1.dots or {}) do
      if x1_col + dot.x2 > tx1 - 0.05 then
        obstacles[#obstacles + 1] = {
          x1 = x1_col + dot.x1, x2 = x1_col + dot.x2,
          top = side > 0 and dot.top or -dot.bottom,
        }
      end
    end
    local y1_eff = side * col1.positions[1]
    if math.abs(y1_eff) >= 3 then
      local ledger = (y1_eff > 0 and math.floor(y1_eff) or -3) + lhalf
      obstacles[#obstacles + 1] = { x1 = x1_col - col1.head_half - extension, x2 = x1_col + col1.head_ink + extension, top = ledger }
    end
  end
  if k2 and not tie.chord then
    local col2, x2_col = columns[k2], xs[k2]
    local y2_eff = side * col2.positions[1]
    if math.abs(y2_eff) >= 3 then
      local ledger = (y2_eff > 0 and math.floor(y2_eff) or -3) + lhalf
      obstacles[#obstacles + 1] = { x1 = x2_col - col2.head_half - extension, x2 = x2_col + col2.head_ink + extension, top = ledger }
    end
  end
  if k1 and k2 then
    for k = k1 + 1, k2 do
      for _, sign in ipairs(signs_at(columns, k, first, last, xs[k], width, d)) do
        local size = sign.scale or 1
        for _, step in ipairs(font:outline(sign.name, side)) do
          obstacles[#obstacles + 1] = {
            x1 = sign.x + step.x1 * size, x2 = sign.x + step.x2 * size, top = side * sign.y + step.top * size,
          }
        end
      end
    end
  end

  local own = #obstacles
  companion_ink(options, obstacles, side, tx1, tx2)
  -- A crossing part can occupy the endpoint itself. Full ties normally
  -- have fixed ends, so lift both ends before fitting the arch.
  if k1 and k2 then
    for i = own + 1, #obstacles do
      local o = obstacles[i]
      if o.x1 < tx1 + 0.35 or o.x2 > tx2 - 0.35 then
        local rise = math.max(0, o.top + 0.30 - math.min(y0, y3))
        y0, y3 = y0 + rise, y3 + rise
      end
    end
  end
  local curve = slur.fit_tie({ x = tx1, y = y0, cut = cut_left }, { x = tx2, y = y3, cut = cut_right }, obstacles, {
    endpoint = defaults.tieEndpointThickness,
    midpoint = defaults.tieMidpointThickness,
    lines = { -2, -1, 0, 1, 2 }, steep = tie.over_clef, single_bend = not tie.chord,
  })
  if side < 0 then curve = slur.mirror(curve) end
  curve.op = "curve"
  curve.role = "tie"
  curve.first = tie.from.id
  curve.last = tie.to.id
  curve.cut = cut_right and "right" or cut_left and "left" or nil
  curve.pitch, curve.last_pitch = tie.pitch, tie.last_pitch
  return curve
end

-- Fit one measured slur (or the part of one on this line), clearing noteheads,
-- ledger lines, parentheses, accidentals, augmentation dots, rests, stems, flags,
-- sloped beam polygons, tie curves, and clef/key/meter/courtesy/custos signs.
local function fit_measured_slur(mslur, columns, first, last, xs, width, line_ties, options)
  local d, font = options.metrics, options.font
  local defaults = font.defaults
  local extension, lhalf = defaults.legerLineExtension, defaults.legerLineThickness / 2
  local from_idx, to_idx = mslur.from.index, mslur.to.index
  local k_first, k_last
  for k = first, last do
    local col = columns[k]
    if col.kind == "note" and not col.rest and col.event.index >= from_idx and col.event.index <= to_idx then
      k_first = k_first or k
      k_last = k
    end
  end
  if not k_first then return nil end

  local side = mslur.side_dir
  local cut_left = columns[k_first].event.index > from_idx
  local cut_right = columns[k_last].event.index < to_idx
  local obs_from = cut_left and first or k_first
  local obs_to = cut_right and last or k_last

  local obstacles, anchors, highest = {}, {}, -math.huge
  local opening, courtesy = -math.huge, -math.huge

  local function add_glyph_outline(glyph, at, y_eff, scale)
    local s = scale or 1
    for _, step in ipairs(font:outline(glyph, side)) do
      obstacles[#obstacles + 1] = { x1 = at + step.x1 * s, x2 = at + step.x2 * s, top = y_eff + step.top * s }
    end
  end

  for k = obs_from, obs_to do
    local col, x = columns[k], xs[k]
    for _, sign in ipairs(signs_at(columns, k, first, last, x, width, d)) do
      add_glyph_outline(sign.name, sign.x, side * sign.y, sign.scale)
      if sign.courtesy and sign.x1 > x then
        courtesy = math.max(courtesy, side > 0 and sign.top or -sign.bottom)
      end
    end
    if k == last and cut_right and col.custos then
      local c = col.custos
      local cx2 = width - d.sign_end
      local cx1 = cx2 - c.shape_width
      local cy = side * c.y
      local c_top = cy + (side > 0 and c.top or -c.bottom)
      obstacles[#obstacles + 1] = { x1 = cx1, x2 = cx2, top = c_top }
      courtesy = math.max(courtesy, c_top)
      if math.abs(c.y) >= 3 then
        local ledger = (cy > 0 and math.floor(cy) or -3) + lhalf
        obstacles[#obstacles + 1] = { x1 = cx1 - extension, x2 = cx1 + c.head_width + extension, top = ledger }
        courtesy = math.max(courtesy, ledger)
      end
      if c.accidental then
        local abox = font:box(c.accidental)
        local ax = cx1 + c.accidental_x
        add_glyph_outline(c.accidental, ax, cy)
        courtesy = math.max(courtesy, cy + (side > 0 and abox.top or -abox.bottom))
      end
    end
    if col.kind == "note" and col.rest then
      local y_eff = side * col.positions[1]
      add_glyph_outline(col.glyph, x - col.head_half - col.head_box.left, y_eff)
      for _, dot in ipairs(col.dots or {}) do
        obstacles[#obstacles + 1] = { x1 = x + dot.x1, x2 = x + dot.x2, top = side > 0 and dot.top or -dot.bottom }
      end
    elseif col.kind == "note" then
      local y_eff = side * chord.tip(col.positions, side)
      local size = col.scale or 1
      local head_top = y_eff + (side > 0 and col.box.top or -col.box.bottom)
      if col.chord then
        local gx = x - col.head_half - col.head_box.left
        for i, position in ipairs(col.positions) do
          add_glyph_outline(col.glyph, gx + col.chord.dx[i], side * position)
          local sign = col.accidentals[i]
          if sign then add_glyph_outline(sign.name, x + sign.x, side * position) end
        end
        for _, line in ipairs(col.chord.ledgers) do
          obstacles[#obstacles + 1] = { x1 = x + line.x1, x2 = x + line.x2, top = side * line.y + lhalf }
          if math.abs(side * line.y + lhalf - head_top) < 0.5 then head_top = math.max(head_top, side * line.y + lhalf) end
        end
      elseif col.glyph then
        add_glyph_outline(col.glyph, x - col.head_half - col.head_box.left, y_eff, size)
      else
        obstacles[#obstacles + 1] = {
          x1 = x - col.head_half, x2 = x + col.head_ink,
          top = y_eff + (side > 0 and col.head_box.top or -col.head_box.bottom),
        }
      end
      if col.paren_left then
        add_glyph_outline("noteheadParenthesisLeft", x + col.paren_left.x, y_eff, size)
        add_glyph_outline("noteheadParenthesisRight", x + col.paren_right.x, y_eff, size)
      end
      if math.abs(y_eff) >= 3 and not col.chord then
        local ledger = (y_eff > 0 and math.floor(y_eff) or -3) + lhalf
        obstacles[#obstacles + 1] = { x1 = x - col.head_half - extension, x2 = x + col.head_ink + extension, top = ledger }
        head_top = math.max(head_top, ledger)
      end
      local sign = not col.chord and col.accidentals[1]
      if sign then add_glyph_outline(sign.name, x + sign.x, y_eff) end
      for _, dot in ipairs(col.dots or {}) do
        obstacles[#obstacles + 1] = { x1 = x + dot.x1, x2 = x + dot.x2, top = side > 0 and dot.top or -dot.bottom }
      end
      local st = resolved_stem(columns, k, xs, options)
      local stem_top
      if st then
        stem_top = side > 0 and st.y2 or -st.y1
        obstacles[#obstacles + 1] = { x1 = st.x1, x2 = st.x2, top = stem_top }
      end
      local flag_top
      if col.flag and not (options.beam_stems and options.beam_stems[k]) then
        flag_top = side > 0 and col.flag.top or -col.flag.bottom
        obstacles[#obstacles + 1] = { x1 = x + col.flag.x1, x2 = x + col.flag.x2, top = flag_top }
      end
      local ax, atop
      if st and st.dir == side then
        ax = (st.x1 + st.x2) / 2
        atop = stem_top
        if flag_top then atop = math.max(atop, flag_top) end
        for _, b in ipairs(options.line_beams or {}) do
          if ax >= b.x1 - 0.05 and ax <= b.x2 + 0.05 then
            atop = math.max(atop, beam_edge_at(b, ax, side))
          end
        end
      else
        ax = x + (col.head_ink - col.head_half) / 2
        if col.chord then ax = ax + chord.tip(col.chord.dx, side) end
        atop = head_top
      end
      anchors[k] = { x = ax, top = atop }
      highest = math.max(highest, atop)
    elseif col.kind == "bar" and k < k_first and (#col.bar.strokes > 0 or col.bar.glyph) then
      opening = math.max(opening, side > 0 and col.bar.to or -col.bar.from)
    end
  end

  local left = { x = anchors[k_first].x, top = anchors[k_first].top }
  local right = { x = anchors[k_last].x, top = anchors[k_last].top }
  if cut_left then
    for _, o in ipairs(options.companion or {}) do
      if o.name == "a bar" and o.x2 < left.x then opening = math.max(opening, side > 0 and o.top or -o.bottom) end
    end
    left = {
      x = options.prefix.edge + d.slur_start,
      top = math.max((anchors[k_first].top + highest) / 2 + d.slur_cut, opening),
      cut = true,
    }
  end
  if cut_right then
    right = {
      x = width,
      top = math.max((anchors[k_last].top + highest) / 2 + d.slur_cut, courtesy),
      cut = true,
    }
  end

  -- Sample sloped beam polygons across their horizontal span inside the slur.
  for _, b in ipairs(options.line_beams or {}) do
    local bx1 = math.max(b.x1, left.x - 0.1)
    local bx2 = math.min(b.x2, right.x + 0.1)
    if bx2 > bx1 + 1e-6 then
      local steps = math.max(4, math.ceil((bx2 - bx1) / 0.5))
      for s = 0, steps - 1 do
        local xa = bx1 + (bx2 - bx1) * s / steps
        local xb = bx1 + (bx2 - bx1) * (s + 1) / steps
        local btop = math.max(beam_edge_at(b, xa, side), beam_edge_at(b, xb, side))
        obstacles[#obstacles + 1] = { x1 = xa, x2 = xb, top = btop }
      end
    end
  end

  -- Sample tie curves overlapping this slur so slurs cleanly clear ties.
  for _, tc in ipairs(line_ties or {}) do
    local tx1 = math.max(tc.x1, left.x - 0.2)
    local tx2 = math.min(tc.x2, right.x + 0.2)
    if tx2 > tx1 + 1e-6 then
      local steps = 10
      for s = 0, steps - 1 do
        local xa = tx1 + (tx2 - tx1) * s / steps
        local xb = tx1 + (tx2 - tx1) * (s + 1) / steps
        local t_hi, t_lo = slur.extent(tc, xa, xb)
        if t_hi then
          local t_eff = side > 0 and t_hi or -t_lo
          obstacles[#obstacles + 1] = { x1 = xa, x2 = xb, top = t_eff }
        end
      end
    end
  end

  companion_ink(options, obstacles, side, left.x, right.x)
  -- Ensure endpoints themselves clear any obstacle directly under them (e.g. beam or tie).
  for _, o in ipairs(obstacles) do
    -- A displaced second can put a companion stem just beyond the
    -- endpoint. Raise that end instead of forcing a very steep arch.
    local reach = o.companion and 1.5 or 0.05
    if (not cut_left or o.companion) and o.x1 - reach <= left.x and o.x2 + 0.05 >= left.x then
      left.top = math.max(left.top, o.top)
    end
    if (not cut_right or o.companion) and o.x1 - 0.05 <= right.x and o.x2 + reach >= right.x then
      right.top = math.max(right.top, o.top)
    end
  end

  local shape = {
    endpoint = defaults.slurEndpointThickness,
    midpoint = defaults.slurMidpointThickness,
    lines = { -2, -1, 0, 1, 2 },
  }
  local curve = slur.fit(left, right, obstacles, shape)
  if side < 0 then curve = slur.mirror(curve) end
  curve.op = "curve"
  curve.role = "slur"
  curve.note = columns[k_first].event.id
  curve.first = mslur.from.id
  curve.last = mslur.to.id
  curve.id = mslur.id
  curve.cut = (cut_left and cut_right) and "both" or cut_right and "right" or cut_left and "left" or nil
  curve.cut_left = cut_left or nil
  curve.cut_right = cut_right or nil
  return curve
end

-- The next tie of a chord on the same side: the same curve, moved from note to note. So
-- they stay apart, however short. Two notes at one height count as a second. before: the
-- item of the tie inside it, whose curve is inner; column: that of the first chord or of the
-- second, number "i" or "j".
local function parallel_tie(inner, before, tie, column, number)
  local side = tie.side_dir
  local away = math.abs(column.positions[tie[number]] - column.positions[before[number]])
  local dy = side * math.max(0.5, away - (inner.moved or 0))
  local function moved(edge)
    local out = {}
    for i, value in ipairs(edge) do out[i] = i % 2 == 0 and value + dy or value end
    return out
  end
  local curve = {}
  for field, value in pairs(inner) do curve[field] = value end
  curve.outer, curve.inner = moved(inner.outer), moved(inner.inner)
  curve.top, curve.bottom, curve.pitch = inner.top + dy, inner.bottom + dy, tie.pitch
  curve.last_pitch = tie.last_pitch
  -- how far the tie is from the usual place beside its note
  curve.moved = math.abs(dy) + (inner.moved or 0) - away
  return curve
end

-- The same for a tie that passes a new clef. Where the arch is steep, curves that are
-- apart in height still come close, so the outer one is also wider at both ends, and it
-- moves on until the free space between them is enough.
local function wider_tie(inner, before, tie, column, d)
  local curve = parallel_tie(inner, before, tie, column, "i")
  local function widen_edge(edge)
    edge[1], edge[3] = edge[1] - d.tie_clef_stagger, edge[3] - d.tie_clef_stagger
    edge[5], edge[7] = edge[5] + d.tie_clef_stagger, edge[7] + d.tie_clef_stagger
  end
  widen_edge(curve.outer)
  widen_edge(curve.inner)
  curve.x1, curve.x2 = curve.x1 - d.tie_clef_stagger, curve.x2 + d.tie_clef_stagger
  local missing = 0
  while missing < d.tie_clef_move and slur.gap(inner.outer, curve.inner, missing * tie.side_dir) < d.tie_clef_gap do
    missing = missing + 0.05
  end
  local dy = missing * tie.side_dir
  for _, edge in ipairs { curve.outer, curve.inner } do
    for i = 2, 8, 2 do edge[i] = edge[i] + dy end
  end
  curve.top, curve.bottom, curve.moved = curve.top + dy, curve.bottom + dy, curve.moved + missing
  return curve
end

-- How far a tie goes beyond the further one of its two ends.
local function tie_depth(curve, side)
  local y1, y2 = side * curve.outer[2], side * curve.outer[8]
  return (side > 0 and curve.top or -curve.bottom) - math.max(y1, y2)
end

-- A change of clef between two tied chords gives them different heights, and the new clef
-- stands beside the second one. All ties of the chord then turn to the same side: the one
-- that the user asks for, always, or else the one towards the second chord, unless the
-- arch is too deep there and less on the other side. The automatic tie of a note alone
-- follows the same rule.
local function fit_ties_over_clef(tie, columns, from, to, fit, options)
  local count = #tie.all
  local function build(side)
    local list, depth, before = {}, 0, nil
    for k = side == 1 and 1 or count, side == 1 and count or 1, side do
      local item = setmetatable({ side_dir = side, over_clef = true, inset = (count - 1) * options.metrics.tie_clef_stagger }, { __index = tie.all[k] })
      local curve = before and wider_tie(list[#list], before, item, columns[from], options.metrics) or fit(item)
      list[#list + 1], before = curve, item
      depth = math.max(depth, tie_depth(curve, side), 2 * (curve.moved or 0))
    end
    return list, depth
  end
  local wanted = tie.explicit or columns[to].positions[tie.j] > columns[from].positions[tie.i] and 1 or -1
  local list, depth = build(wanted)
  if depth <= options.metrics.tie_clef_depth then return list end
  if tie.explicit then
    local name = wanted == 1 and "above" or "below"
    options.warn(tie.from.origin, ("the ties from '%s' to '%s' pass the new clef with a deep arch; without tie=%s, the side is chosen automatically")
      :format(tie.from.id, tie.to.id, name))
    return list
  end
  local other, other_depth = build(-wanted)
  return other_depth < depth - 1e-6 and other or list
end

-- Ties and measured slurs for one system in mode=measured.
local function find_measured_curves(columns, first, last, xs, width, options)
  local event_col = {}
  for k = first, last do
    if columns[k].kind == "note" then event_col[columns[k].event] = k end
  end
  local ties, curves = {}, {}
  for _, tie in ipairs(options.score_ties or {}) do
    local from, to = event_col[tie.from], event_col[tie.to]
    local at, list = from or to, nil
    local moved = from and to and columns[from].positions[tie.i] ~= columns[to].positions[tie.j] -- across a new clef
    local function fit(item) return fit_measured_tie(item, columns, first, last, xs, width, event_col, options) end
    if moved and tie.leading ~= nil then
      list = tie.leading and fit_ties_over_clef(tie, columns, from, to, fit, options) or {}
    elseif moved and tie.voiced then
      -- on the side of the voice, with the lowest arch there
      list = { fit(setmetatable({ over_clef = true }, { __index = tie })) }
    elseif tie.nested and at then
      list = { parallel_tie(ties[#ties], tie.nested, tie, columns[at], from and "i" or "j") }
    else
      list = { fit(tie) }
    end
    for _, curve in ipairs(list) do
      ties[#ties + 1] = curve
      curves[#curves + 1] = curve
    end
  end
  for _, curve in ipairs(ties) do curve.moved = nil end
  for _, mslur in ipairs(options.score_measured_slurs or {}) do
    local curve = fit_measured_slur(mslur, columns, first, last, xs, width, ties, options)
    if curve then curves[#curves + 1] = curve end
  end
  return curves
end

-- The slurs of a system. Each group of two or more notes has one, or the part
-- of it on this line: a cut group has a note on another line, so even a single
-- note may have a part of a slur here. A long melisma has a phrasing slur on
-- the other side of the notes.
local function find_slurs(columns, first, last, xs, width, options)
  local d, defaults = options.metrics, options.font.defaults
  local found = {}
  if options.mode == "measured" or options.accompaniment then
    return find_measured_curves(columns, first, last, xs, width, options)
  end
  if options.neume_style == "spacing" then return found end
  local shape = {
    endpoint = defaults.slurEndpointThickness, midpoint = defaults.slurMidpointThickness, lines = { -2, -1, 0, 1, 2 },
  }
  local phrasing = options.melisma_slur == "above" and 1 or -1
  local from = first
  while from <= last do
    local to = from
    while to < last and columns[to + 1].slurred do to = to + 1 end
    local cut_left = columns[from].slurred -- only the first column can be
    local cut_right = to == last and columns[to + 1] and columns[to + 1].slurred
    if to > from or cut_left or cut_right then
      local curve = fit_slur(columns, from, to, xs, width, -phrasing, cut_left, cut_right, shape, options)
      curve.role = "slur"
      curve.neume = columns[from].event.neume and columns[from].event.neume.name
      found[#found + 1] = curve
    end
    from = to + 1
  end
  if options.melisma_slur == "none" then return found end
  shape = setmetatable({
    height_limit = d.phrase_height, height_slope = d.phrase_slope, indent_limit = d.phrase_indent,
    top_gap = d.phrase_line_gap,
  }, { __index = shape })
  for _, melisma in ipairs(options.melismas) do
    from = math.max(first, melisma.first)
    local to = math.min(last, melisma.last)
    if from <= to and melisma.groups >= options.melisma_groups then
      local curve = fit_slur(columns, from, to, xs, width, phrasing, from > melisma.first or from == first and options.line.opened, to < melisma.last, shape, options)
      curve.role, curve.groups = "phrasing-slur", melisma.groups
      found[#found + 1] = curve
    end
  end
  return found
end

-- Did the user choose the height of a mark? The place at the other side of the staff
-- means nothing for it, and is the same as auto.
local function placed(mark)
  return mark.height or mark.place == "bar-tip" or mark.place == (mark.side == "above" and "staff-top" or "staff-bottom")
end

-- The baseline that the marks above the staff share in the whole score, unless
-- something is in their way: the lowest ink of the deepest one is mark_gap beyond
-- the top of a minima. The other marks on the same bar are stacked on the first.
local function mark_baseline(score, options)
  local minima = assert(bars.resolve("minima", { lines = 5, style = options.bar_style, defaults = options.font.defaults }))
  local depth
  for _, mark in ipairs(score.staff_marks or score.marks) do
    local first
    for _, other in ipairs(mark.bar.marks) do
      if other.side == "above" then
        first = other
        break
      end
    end
    if mark == first and not placed(mark) then depth = math.max(depth or -math.huge, mark.text.depth) end
  end
  return minima.to + options.metrics.mark_gap + (depth or 0)
end

-- Give the marks above of one line their common baseline. It is higher than that of
-- the score if one of them would touch something: then all move together. Only a
-- mark that would touch another one of the row stays out of it, and goes above.
-- reach(object, x1, x2) gives the highest ink of an object there. Returns the
-- baseline by item, and adds the marks to the objects. views: the columns of each
-- voice on the staff, as { columns, first, last, xs }.
local function level_marks(views, options, objects, reach)
  local d = options.metrics
  local row, fixed, baseline = {}, {}, options.mark_baseline
  for _, view in ipairs(views) do
    local columns, xs = view.columns, view.xs
    for k = view.first, view.last do
      local started = false
      for _, item in ipairs(columns[k].marks or {}) do
        local mark = item.mark
        if mark.side == "above" and not started then
          started = true
          local entry = { item = item, x1 = xs[k] + item.x - item.half, x2 = xs[k] + item.x + item.half }
          if not placed(mark) then
            local free = true
            for _, other in ipairs(row) do
              if entry.x1 - d.word_pad < other.x2 and entry.x2 + d.word_pad > other.x1 then free = false end
            end
            if free then row[#row + 1] = entry end
          else -- in the place that the user chose
            local tip = columns[k].bar.to
            entry.y = mark.height or (mark.place == "bar-tip" and tip or math.max(2, tip)) + d.mark_gap + mark.text.depth
            fixed[#fixed + 1] = entry
          end
        end
      end
    end
  end
  for _, entry in ipairs(row) do
    local depth = entry.item.mark.text.depth
    for _, object in ipairs(objects) do
      local high = reach(object, entry.x1, entry.x2)
      if high then baseline = math.max(baseline, high + d.mark_gap + depth) end
    end
    for _, other in ipairs(fixed) do
      if entry.x1 - d.word_pad < other.x2 and entry.x2 + d.word_pad > other.x1 then
        baseline = math.max(baseline, other.y + other.item.mark.text.height + d.stack_gap + depth)
      end
    end
  end
  local places = {}
  for _, entry in ipairs(row) do
    local text = entry.item.mark.text
    places[entry.item] = baseline
    objects[#objects + 1] = {
      name = "another mark", x1 = entry.x1, x2 = entry.x2, top = baseline + text.height, bottom = baseline - text.depth,
      gap = d.stack_gap, space = d.word_pad,
    }
  end
  return places
end

-- Acute accent polygon centered at cx, with lowest ink at y_min.
local function acute_polygon(cx, y_min)
  local base = y_min + 0.06
  local points = {
    cx - 0.32, base, cx - 0.18, base - 0.06, cx + 0.42, base + 0.72, cx + 0.12, base + 0.86,
  }
  return points, cx - 0.32, cx + 0.42, y_min, base + 0.86
end

-- Horizontal curly brace polygon from l to r, with lowest ink at y_min.
local function brace_polygon(l, r, y_min)
  local b = y_min + 0.03
  local q = (r - l) / 2
  local curve = math.min(0.6, math.max(q / 2, 1e-6))
  local function at(t) -- 0 at an end, 1 at the tip
    local a = math.min(1, t * q / curve)
    local e = math.max(0, 1 - (1 - t) * q / curve)
    return 0.32 * math.sin(a * math.pi / 2) + 0.36 * (1 - math.cos(e * math.pi / 2))
  end
  local up, low = {}, {}
  local min_y, max_y = math.huge, -math.huge
  for i = 0, 60 do
    local t = i / 30
    local u = t <= 1 and t or 2 - t
    local px, py, w = l + q * t, b + at(u), 0.03 + 0.07 * math.sin(math.pi * u)
    up[#up + 1] = { px, py + w }
    low[#low + 1] = { px, py - w }
    min_y, max_y = math.min(min_y, py - w), math.max(max_y, py + w)
  end
  local points = {}
  for _, v in ipairs(up) do points[#points + 1], points[#points + 2] = v[1], v[2] end
  for i = #low, 1, -1 do points[#points + 1], points[#points + 2] = low[i][1], low[i][2] end
  return points, l, r, min_y, max_y
end

-- Subtract [a, b] from a list of horizontal intervals { { x1, x2 }, ... }.
local function subtract_interval(segments, a, b)
  local out = {}
  for _, seg in ipairs(segments) do
    if b <= seg[1] or a >= seg[2] then
      out[#out + 1] = seg
    else
      if a > seg[1] then out[#out + 1] = { seg[1], a } end
      if b < seg[2] then out[#out + 1] = { b, seg[2] } end
    end
  end
  return out
end

-- An explicit bar replaces the automatic one of the other voice on its staff.
local function hidden_bar(object, columns, first, last)
  if not object.bar or not object.bar.auto then return false end
  for k = first, last do
    local event = columns[k].event
    if event.kind == "bar" and not event.auto and event.span ~= "mensurstrich" and event.time == object.bar.time then return true end
  end
  return false
end

local function draw_system(columns, first, last, xs, width, options, stanzas)
  local d, font = options.metrics, options.font
  local list = {}
  local top, bottom = 2, -2
  local line = font.defaults.staffLineThickness / 2
  for y = -2, 2 do rule(list, 0, width, y - line, y + line, "staff") end

  -- ink the marks must not touch; gap and space keep two marks apart
  local objects = {}
  for _, g in ipairs(options.prefix.glyphs) do
    list[#list + 1] = { op = "glyph", name = g.name, x = g.x, y = g.y, role = g.role, id = g.id, meter = g.meter }
    top, bottom = math.max(top, g.top), math.min(bottom, g.bottom)
    objects[#objects + 1] = { name = g.label, x1 = g.x1, x2 = g.x2, top = g.top, bottom = g.bottom }
  end
  if first > last then return { ops = list, top = top, bottom = bottom, width = width } end
  for k = first, last do
    local column, x = columns[k], xs[k]
    for _, sign in ipairs(signs_at(columns, k, first, last, x, width, d)) do
      list[#list + 1] = {
        op = "glyph", name = sign.name, scale = sign.scale, x = sign.x, y = sign.y,
        role = sign.role, id = sign.id, courtesy = sign.courtesy, meter = sign.meter,
      }
      top, bottom = math.max(top, sign.top), math.min(bottom, sign.bottom)
      objects[#objects + 1] = { name = sign.label, x1 = sign.x1, x2 = sign.x2, top = sign.top, bottom = sign.bottom }
    end
    if column.kind == "note" and column.rest then
      local y = column.positions[1]
      local rest_top, rest_bottom = y + column.head_box.top, y + column.head_box.bottom
      top, bottom = math.max(top, rest_top), math.min(bottom, rest_bottom)
      objects[#objects + 1] = {
        name = "a rest", x1 = x - column.head_half, x2 = x + column.head_ink,
        top = rest_top, bottom = rest_bottom,
      }
      list[#list + 1] = {
        op = "glyph", name = column.glyph,
        x = x - column.head_half - column.head_box.left, y = y,
        role = "rest", id = column.event.id, center = x,
      }
      for _, dot in ipairs(column.dots or {}) do
        list[#list + 1] = {
          op = "glyph", name = "augmentationDot",
          x = x + dot.x, y = dot.y, role = "dot", note = column.event.id,
        }
        top, bottom = math.max(top, dot.top), math.min(bottom, dot.bottom)
        objects[#objects + 1] = {
          name = "a dot", x1 = x + dot.x1, x2 = x + dot.x2, top = dot.top, bottom = dot.bottom,
        }
      end
    elseif column.kind == "note" then
      local arranged = column.chord
      for _, l in ipairs(arranged and arranged.ledgers or {}) do
        local half = font.defaults.legerLineThickness / 2
        rule(list, x + l.x1, x + l.x2, l.y - half, l.y + half, "leger")
        objects[#objects + 1] = { name = "a note", x1 = x + l.x1, x2 = x + l.x2, top = l.y + half, bottom = l.y - half }
      end
      for i, y in ipairs(column.positions) do
        local column_x = x
        local x = arranged and x + arranged.dx[i] or x -- of this head
        local head_top, head_bottom = y + column.head_box.top, y + column.head_box.bottom
        local note_top, note_bottom = y + column.box.top, y + column.box.bottom
        top, bottom = math.max(top, note_top), math.min(bottom, note_bottom)
        local extension, half = font.defaults.legerLineExtension, font.defaults.legerLineThickness / 2
        local x1, x2 = x - column.head_half - extension, x + column.head_ink + extension -- as long as the figure needs
        if not arranged then
          for leger = 3, math.floor(y) do rule(list, x1, x2, leger - half, leger + half, "leger") end
          for leger = -3, math.ceil(y), -1 do rule(list, x1, x2, leger - half, leger + half, "leger") end
        end
        if math.abs(y) < 3 or arranged then x1, x2 = x1 + extension, x2 - extension end
        objects[#objects + 1] = { name = "a note", x1 = x1, x2 = x2, top = head_top, bottom = head_bottom }
        if column.paren_left then
          local lp, rp = column.paren_left, column.paren_right
          objects[#objects + 1] = { name = "a note", x1 = x + lp.x1, x2 = x + lp.x2, top = y + lp.top, bottom = y + lp.bottom }
          objects[#objects + 1] = { name = "a note", x1 = x + rp.x1, x2 = x + rp.x2, top = y + rp.top, bottom = y + rp.bottom }
        end
        local sign = column.accidentals[i]
        if sign then
          list[#list + 1] = {
            op = "glyph", name = sign.name, x = column_x + sign.x, y = y, role = "accidental",
            note = arranged and column.event.id or nil, pitch = arranged and i or nil,
          }
          local box = font:box(sign.name)
          top, bottom = math.max(top, y + box.top), math.min(bottom, y + box.bottom)
          objects[#objects + 1] = {
            name = "an accidental", x1 = column_x + sign.x + box.left, x2 = column_x + sign.x + box.right,
            top = y + box.top, bottom = y + box.bottom,
          }
        end
        if column.paren_left then
          list[#list + 1] = {
            op = "glyph", name = "noteheadParenthesisLeft", scale = column.scale,
            x = x + column.paren_left.x, y = y, role = "parenthesis", note = column.event.id,
          }
        end
        local note = {
          op = "glyph", name = column.glyph, scale = column.scale,
          x = x - column.head_half - column.head_box.left, y = y,
          role = "note", id = column.event.id, center = x, shape = column.event.shape,
          neume = column.event.neume and column.event.neume.name,
          part = column.event.part, ["function"] = column.event["function"],
          accent_group = column.event.accent_group and column.event.accent_group.name,
          parenthesized = column.parenthesized, repeated = column.repeated,
          pitch = arranged and i or nil, displaced = arranged and arranged.displaced[i] or nil,
        }
        if column.points then
          local function moved(points)
            local out = {}
            for j, value in ipairs(points or {}) do out[j] = value + (j % 2 == 1 and x or y) end
            return points and out
          end
          note.op, note.x, note.points, note.hole = "polygon", x - column.head_half, moved(column.points), moved(column.hole)
        end
        list[#list + 1] = note
        if column.paren_right then
          list[#list + 1] = {
            op = "glyph", name = "noteheadParenthesisRight", scale = column.scale,
            x = x + column.paren_right.x, y = y, role = "parenthesis", note = column.event.id,
          }
        end
      end
      local stem = (options.beam_stems and options.beam_stems[k]) or column.stem
      if stem then
        local sx1, sx2 = stem.x1, stem.x2
        if not (options.beam_stems and options.beam_stems[k]) then
          sx1, sx2 = x + stem.x1, x + stem.x2
        end
        list[#list + 1] = {
          op = "rule", x1 = sx1, x2 = sx2, y1 = stem.y1, y2 = stem.y2,
          role = "stem", note = column.event.id, direction = stem.dir > 0 and "up" or "down",
        }
        top, bottom = math.max(top, stem.y2), math.min(bottom, stem.y1)
        objects[#objects + 1] = {
          name = "a stem", x1 = sx1, x2 = sx2, top = stem.y2, bottom = stem.y1,
        }
      end
      if column.flag and not (options.beam_stems and options.beam_stems[k]) then
        local flag = column.flag
        list[#list + 1] = {
          op = "glyph", name = flag.name, x = x + flag.x, y = flag.y,
          role = "flag", note = column.event.id,
        }
        top, bottom = math.max(top, flag.top), math.min(bottom, flag.bottom)
        objects[#objects + 1] = {
          name = "a flag", x1 = x + flag.x1, x2 = x + flag.x2, top = flag.top, bottom = flag.bottom,
        }
      end
      for _, dot in ipairs(column.dots or {}) do
        list[#list + 1] = {
          op = "glyph", name = "augmentationDot",
          x = x + dot.x, y = dot.y, role = "dot", note = column.event.id, pitch = dot.pitch,
        }
        top, bottom = math.max(top, dot.top), math.min(bottom, dot.bottom)
        objects[#objects + 1] = {
          name = "a dot", x1 = x + dot.x1, x2 = x + dot.x2, top = dot.top, bottom = dot.bottom,
        }
      end
    else
      draw_bar(list, column, x, options.ensemble)
      if #column.bar.strokes > 0 or column.bar.glyph then
        top, bottom = math.max(top, column.bar.to), math.min(bottom, column.bar.from)
        objects[#objects + 1] = {
          name = "a bar", x1 = x + column.bar.left, x2 = x + column.bar.right,
          top = column.bar.to, bottom = column.bar.from, bar = column.event,
        }
        for _, dot in ipairs(column.bar.dots) do
          local box = font:box("repeatDot")
          objects[#objects + 1] = {
            name = "a repeat dot", x1 = x + dot.x + box.left, x2 = x + dot.x + box.right,
            top = dot.y + box.top, bottom = dot.y + box.bottom,
          }
        end
      end
    end
  end

  -- Beam polygons (mode=measured), added before marks, accents, part names, and
  -- lyrics so every annotation and system extent clears all beams cleanly.
  for _, b in ipairs(options.line_beams or {}) do
    list[#list + 1] = b
    top, bottom = math.max(top, b.top), math.min(bottom, b.bottom)
    objects[#objects + 1] = {
      name = "a beam", x1 = b.x1, x2 = b.x2, top = b.top, bottom = b.bottom,
    }
  end

  -- Optional custos at the end of a non-final system.
  local custos = columns[last].custos
  if custos then
    local cx2 = width - d.sign_end
    local cx1 = cx2 - custos.shape_width
    local cy = custos.y
    local extension, half = font.defaults.legerLineExtension, font.defaults.legerLineThickness / 2
    if math.abs(cy) >= 3 then
      local lx1, lx2 = cx1 - extension, cx1 + custos.head_width + extension
      for leger = 3, math.floor(cy) do
        rule(list, lx1, lx2, leger - half, leger + half, "leger")
        top = math.max(top, leger + half)
        objects[#objects + 1] = { name = "a custos", x1 = lx1, x2 = lx2, top = leger + half, bottom = leger - half }
      end
      for leger = -3, math.ceil(cy), -1 do
        rule(list, lx1, lx2, leger - half, leger + half, "leger")
        bottom = math.min(bottom, leger - half)
        objects[#objects + 1] = { name = "a custos", x1 = lx1, x2 = lx2, top = leger + half, bottom = leger - half }
      end
    end
    if custos.accidental then
      local box = font:box(custos.accidental)
      local ax = cx1 + custos.accidental_x
      list[#list + 1] = {
        op = "glyph", name = custos.accidental, x = ax, y = cy,
        role = "custos-accidental", note = custos.note,
      }
      top, bottom = math.max(top, cy + box.top), math.min(bottom, cy + box.bottom)
      objects[#objects + 1] = {
        name = "a custos", x1 = ax + box.left, x2 = ax + box.right,
        top = cy + box.top, bottom = cy + box.bottom,
      }
    end
    local moved = {}
    for j, value in ipairs(custos.points) do moved[j] = value + (j % 2 == 1 and cx1 or cy) end
    list[#list + 1] = {
      op = "polygon", x = cx1, y = cy, points = moved,
      role = "custos", note = custos.note,
    }
    top, bottom = math.max(top, cy + custos.top), math.min(bottom, cy + custos.bottom)
    objects[#objects + 1] = {
      name = "a custos", x1 = cx1, x2 = cx2, top = cy + custos.top, bottom = cy + custos.bottom,
    }
  end

  local view = { columns = columns, first = first, last = last, xs = xs }
  if options.stage == "notes" then return { ink = objects, view = view } end
  local slur_bottom = math.huge
  for _, curve in ipairs(find_slurs(columns, first, last, xs, width, options)) do
    list[#list + 1] = curve
    top, slur_bottom = math.max(top, curve.top), math.min(slur_bottom, curve.bottom)
    objects[#objects + 1] = {
      name = curve.role == "tie" and "a tie" or curve.role == "slur" and "a slur" or "a phrasing slur",
      x1 = curve.x1, x2 = curve.x2, curve = curve,
    }
  end
  -- highest and lowest ink of an object from x1 to x2
  local function extent(object, x1, x2)
    if object.curve then return slur.extent(object.curve, x1, x2) end
    if object.x1 < x2 and object.x2 > x1 then return object.top, object.bottom end
  end

  if options.mode == "measured" then
    local around, own = objects, #objects
    if options.companion then
      around = table.move(objects, 1, own, 1, {})
      table.move(options.companion, 1, #options.companion, own + 1, around)
    end
    local before = #around
    top, bottom = tuplet.draw(columns, first, last, xs, options, around, extent, list, top, bottom)
    if around ~= objects then table.move(around, before + 1, #around, own + 1, objects) end
  end
  if options.stage == "curves" then return { ink = objects, view = view } end

  -- On a shared staff, everything below also clears the other voice. Both voices
  -- see the same ink here, so their marks above get the same baseline.
  local partner = options.partner_line
  if partner and partner.ink then
    objects = table.move(objects, 1, #objects, 1, {})
    for _, o in ipairs(partner.ink) do
      if not hidden_bar(o, columns, first, last) then objects[#objects + 1] = o end
    end
  end

  -- Marks above and below, stacked in input order. With place=auto, those above
  -- share a baseline, and any other goes beyond everything it would touch; a place
  -- chosen by the user is kept, with a warning.
  local views = { view }
  if partner and partner.view then table.insert(views, options.voice_dir > 0 and 2 or 1, partner.view) end
  local level = level_marks(views, options, objects, extent)
  -- The marks, accents and names that the first voice added after that.
  table.move(partner and partner.extras or {}, 1, #(partner and partner.extras or {}), #objects + 1, objects)
  local shared = #objects
  for k = first, last do
    local column = columns[k]
    if column.kind == "bar" then
      local above, below = {}, {}
      for _, item in ipairs(column.marks) do
        local mark, text = item.mark, item.mark.text
        local x1, x2 = xs[k] + item.x - item.half, xs[k] + item.x + item.half
        local up = mark.side == "above"
        local stack = up and above or below
        local direction = up and 1 or -1
        local tip = up and column.bar.to or column.bar.from
        local fixed = placed(mark)
        -- edge: where the mark's own box may begin, going away from the staff
        local edge
        if stack.edge then
          edge = stack.edge + direction * d.stack_gap
        elseif mark.place == "bar-tip" then
          edge = tip + direction * d.mark_gap
        else -- beyond the staff and the mark's own bar; auto may go further
          edge = direction * (math.max(2, direction * tip) + d.mark_gap)
        end
        if not fixed and not level[item] then
          for _, object in ipairs(objects) do
            local space = object.space or 0
            local high, low = extent(object, x1 - space, x2 + space)
            if high then
              local limit = (up and high or low) + direction * (object.gap or d.mark_gap)
              edge = direction * math.max(direction * edge, direction * limit)
            end
          end
        end
        local y = level[item] or mark.height or (up and edge + text.depth or edge - text.height)
        if fixed then
          for _, object in ipairs(objects) do
            local high, low = extent(object, x1, x2)
            if high and high > y - text.depth and low < y + text.height then
              options.warn(mark.origin, ("the mark '%s' at the fixed place %s touches %s")
                :format(mark.id, mark.place, object.name))
              break
            end
          end
        end
        if up then
          stack.edge = math.max(stack.edge or -math.huge, y + text.height)
        else
          stack.edge = math.min(stack.edge or math.huge, y - text.depth)
        end
        if not level[item] then -- the others are there already
          objects[#objects + 1] = {
            name = "another mark", x1 = x1, x2 = x2, top = y + text.height, bottom = y - text.depth,
            gap = d.stack_gap, space = d.word_pad,
          }
        end
        top, bottom = math.max(top, y + text.height), math.min(bottom, y - text.depth)
        list[#list + 1] = {
          op = "text", text = text, x = x1, y = y, role = "mark", id = mark.id,
          bar = column.event.id, center = xs[k] + item.x, variant = column.bar.variant,
        }
      end
    end
  end

  -- Accent signs and accented groups above the staff: all on this line share one
  -- common height and clear notes, ledger lines, accidentals, slurs, bars and marks.
  local accent_top = -math.huge
  if options.accent_signs then
    local items = {}
    local k = first
    while k <= last do
      local column = columns[k]
      if column.kind == "note" then
        local group = column.event.accent_group
        if group then
          local to = k
          while to < last and columns[to + 1].kind == "note" and columns[to + 1].event.accent_group == group do
            to = to + 1
          end
          local l, r = xs[k] - column.half, xs[to] + columns[to].ink
          local cx = (l + r) / 2
          items[#items + 1] = {
            kind = "brace", group = group.name,
            first_id = column.event.id, last_id = columns[to].event.id,
            l = l, r = r, cx = cx,
            x1 = math.min(l, cx - 0.32), x2 = math.max(r, cx + 0.42),
          }
          k = to + 1
        elseif column.event["function"] == "accent" then
          local cx = xs[k] + (column.head_ink - column.head_half) / 2
          items[#items + 1] = {
            kind = "accent", note_id = column.event.id, cx = cx,
            x1 = cx - 0.32, x2 = cx + 0.42,
          }
          k = k + 1
        else
          k = k + 1
        end
      else
        k = k + 1
      end
    end
    if #items > 0 then
      local y_min = 2 + d.accent_gap
      for _, item in ipairs(items) do
        for _, object in ipairs(objects) do
          local high = extent(object, item.x1, item.x2)
          if high then y_min = math.max(y_min, high + d.accent_gap) end
        end
      end
      for _, item in ipairs(items) do
        if item.kind == "brace" then
          local bp, bx1, bx2, by1, by2 = brace_polygon(item.l, item.r, y_min)
          list[#list + 1] = {
            op = "polygon", x = bp[1], y = bp[2], points = bp,
            role = "accent-brace", note = item.first_id, last = item.last_id,
            accent_group = item.group,
          }
          objects[#objects + 1] = { name = "an accent brace", x1 = bx1, x2 = bx2, top = by2, bottom = by1 }
          local ap, ax1, ax2, ay1, ay2 = acute_polygon(item.cx, by2 + d.brace_accent_gap)
          list[#list + 1] = {
            op = "polygon", x = ap[1], y = ap[2], points = ap,
            role = "accent", note = item.first_id, accent_group = item.group,
          }
          objects[#objects + 1] = { name = "an accent", x1 = ax1, x2 = ax2, top = ay2, bottom = ay1 }
          accent_top = math.max(accent_top, ay2)
          top = math.max(top, ay2)
        else
          local ap, ax1, ax2, ay1, ay2 = acute_polygon(item.cx, y_min)
          list[#list + 1] = {
            op = "polygon", x = ap[1], y = ap[2], points = ap,
            role = "accent", note = item.note_id,
          }
          objects[#objects + 1] = { name = "an accent", x1 = ax1, x2 = ax2, top = ay2, bottom = ay1 }
          accent_top = math.max(accent_top, ay2)
          top = math.max(top, ay2)
        end
      end
    end
  end

  -- Optional names of the parts of a psalm tone, above everything else on the line.
  if type(options.part_names) == "table" then
    local entries = {}
    local max_depth = 0
    for _, text in pairs(options.part_names) do
      max_depth = math.max(max_depth, text.depth or 0)
    end
    for k = first, last do
      local column = columns[k]
      if column.kind == "note" and column.starts_part and not column.repeated then
        local part = column.starts_part
        local text = options.part_names[part]
        if text then
          local x_note = xs[k] - column.half
          local x1
          if text.width > width + 1e-6 then
            options.warn(column.event.origin, ("the part name '%s' is %.1f staff spaces wide, but the line has %.1f; it will pass the margins")
              :format(text.source or part, text.width, width))
            x1 = 0
          else
            x1 = math.max(0, math.min(x_note, width - text.width))
          end
          entries[#entries + 1] = {
            part = part, text = text, note = column.event.id,
            x1 = x1, x2 = x1 + text.width,
          }
        end
      end
    end
    if #entries > 0 then
      local row, stacked = {}, {}
      for _, entry in ipairs(entries) do
        local free = true
        for _, other in ipairs(row) do
          if entry.x1 - d.word_pad < other.x2 and entry.x2 + d.word_pad > other.x1 then
            free = false
            break
          end
        end
        if free then row[#row + 1] = entry else stacked[#stacked + 1] = entry end
      end
      local baseline = 2 + d.part_name_gap + max_depth
      if accent_top > -math.huge then
        baseline = math.max(baseline, accent_top + d.part_name_gap + max_depth)
      end
      for _, entry in ipairs(row) do
        for _, object in ipairs(objects) do
          local space = object.space or 0
          local high = extent(object, entry.x1 - space, entry.x2 + space)
          if high then baseline = math.max(baseline, high + (object.gap or d.part_name_gap) + entry.text.depth) end
        end
      end
      for _, entry in ipairs(row) do
        entry.y = baseline
        objects[#objects + 1] = {
          name = "a part name", x1 = entry.x1, x2 = entry.x2,
          top = baseline + entry.text.height, bottom = baseline - entry.text.depth,
          gap = d.stack_gap, space = d.word_pad,
        }
        top = math.max(top, baseline + entry.text.height)
      end
      for _, entry in ipairs(stacked) do
        local edge = baseline - entry.text.depth
        for _, object in ipairs(objects) do
          local space = object.space or 0
          local high = extent(object, entry.x1 - space, entry.x2 + space)
          if high then edge = math.max(edge, high + (object.gap or d.part_name_gap)) end
        end
        entry.y = edge + entry.text.depth
        objects[#objects + 1] = {
          name = "a part name", x1 = entry.x1, x2 = entry.x2,
          top = entry.y + entry.text.height, bottom = entry.y - entry.text.depth,
          gap = d.stack_gap, space = d.word_pad,
        }
        top = math.max(top, entry.y + entry.text.height)
      end
      for _, entry in ipairs(entries) do
        list[#list + 1] = {
          op = "text", text = entry.text, x = entry.x1, y = entry.y,
          role = "part-name", part = entry.part, note = entry.note,
        }
      end
    end
  end

  -- one baseline per stanza for the whole system
  local edge = math.min(bottom - d.lyric_gap, slur_bottom - d.slur_lyric_gap)
  bottom = math.min(bottom, slur_bottom)
  local lyric_edge = edge
  for stanza = 1, stanzas do
    local extent = options.stanza_extents[stanza] or { height = 0, depth = 0 }
    local y = edge - extent.height
    local previous
    local boxes = {}
    for k = first, last do
      local column = columns[k]
      local lane = column.lanes[stanza]
      if lane then
        local x1 = xs[k] - lane.left
        if previous then -- up to the next syllable, under a note or a bar
          local hyphen = options.hyphens[stanza]
          list[#list + 1] = {
            op = "text", text = hyphen, x = (previous + x1 - hyphen.width) / 2, y = y,
            role = "hyphen", stanza = stanza,
          }
          previous = nil
        end
        local bar = column.kind == "bar" and column.event.id or nil
        local text = lane.text or lane.syllable.text -- of a recitation over several lines, the words on this one
        list[#list + 1] = {
          op = "text", text = text, x = x1, y = y, role = "syllable", stanza = stanza,
          note = not bar and column.event.id or nil, bar = bar, center = xs[k], variant = bar and column.bar.variant,
          repeated = column.repeated,
        }
        boxes[#boxes + 1] = { x1 = x1, x2 = xs[k] + lane.right, syllable = lane.syllable }
        if text.continues then previous = xs[k] + lane.right end
      end
    end
    if previous then -- the word goes on in the next system
      list[#list + 1] = {
        op = "text", text = options.hyphens[stanza], x = previous + d.hyphen_pad, y = y,
        role = "hyphen", stanza = stanza,
      }
    end
    if options.melisma_extender and options.extenders and options.extenders[stanza] then
      for _, ext in ipairs(options.extenders[stanza]) do
        local k_first, k_last
        for k = first, last do
          local col = columns[k]
          if col.kind == "note" and col.event.index >= ext.first and col.event.index <= ext.last then
            k_first = k_first or k
            k_last = k
          end
        end
        if k_first then
          local raw_x1
          if columns[k_first].event == ext.syllable.note then
            raw_x1 = xs[k_first] + columns[k_first].lanes[stanza].right + d.extender_pad
          else
            raw_x1 = xs[k_first] - columns[k_first].half
          end
          local raw_x2 = xs[k_last] + columns[k_last].ink
          if raw_x2 - raw_x1 >= d.extender_min then
            local segments = { { raw_x1, raw_x2 } }
            for _, b in ipairs(boxes) do
              if b.syllable ~= ext.syllable then
                segments = subtract_interval(segments, b.x1 - d.extender_pad, b.x2 + d.extender_pad)
              end
            end
            for _, seg in ipairs(segments) do
              if seg[2] - seg[1] >= d.extender_min then
                list[#list + 1] = {
                  op = "rule", x1 = seg[1], x2 = seg[2], y1 = y, y2 = y + d.extender_thickness,
                  role = "extender", note = ext.syllable.note.id, last = ext.syllable.last.id, stanza = stanza,
                }
              end
            end
          end
        end
      end
    end
    edge = y - extent.depth - d.stanza_gap
    bottom = y - extent.depth
  end
  return { ops = list, top = top, bottom = bottom, width = width,
    extras = table.move(objects, shared + 1, #objects, 1, {}), lyric_edge = options.ensemble and lyric_edge or nil }
end

local function restore_line_singletons(row, first, last, in_group, options)
  local cloned, singletons = nil, {}
  for k = first, last do
    local col = row[k]
    if col.kind == "note" and col.beamed_pred and not in_group[k] then
      if not cloned then
        cloned = {}
        for idx = first, last do cloned[idx] = row[idx] end
      end
      cloned[k] = restore_flagged_column(col, options.font, options.metrics)
      singletons[#singletons + 1] = col.event
      if k > first then
        cloned[k].body = body_between(cloned[k - 1], cloned[k])
      end
      if k < last then
        local nxt = clone_column(cloned[k + 1])
        nxt.body = body_between(cloned[k], nxt)
        cloned[k + 1] = nxt
      end
    end
  end
  return cloned or row, singletons
end

local function apply_line_break_accidental(row, first, last, line_idx)
  if line_idx <= 1 then return row end
  for k = first, last do
    local col = row[k]
    if col.kind == "note" then
      if col.break_accidentals then
        local cloned = {}
        for idx = first, last do cloned[idx] = row[idx] end
        cloned[k] = apply_break_accidental(col)
        if k > first then
          cloned[k].body = body_between(cloned[k - 1], cloned[k])
        end
        return cloned
      end
      break
    end
  end
  return row
end


-- The heads of a chord follow the stem. When a beam on this line has another direction than
-- the one its chords were arranged for, arrange them again.
local function turn_chords(row, first, last, groups, options)
  local turned
  for _, group in ipairs(groups) do
    local dir = beam.line_direction(group, row)
    for _, k in ipairs(group.indices) do
      if row[k].chord and row[k].stem.dir ~= dir then
        if not turned then
          turned = {}
          for i = first, last do turned[i] = row[i] end
        end
        turned[k] = restore_flagged_column(row[k], options.font, options.metrics, { dir = dir })
      end
    end
  end
  for k = first, turned and last or 0 do
    local before = turned[k - 1]
    if before and (turned[k] ~= row[k] or before ~= row[k - 1]) then
      if turned[k] == row[k] then turned[k] = clone_column(row[k]) end
      turned[k].body = body_between(before, turned[k])
    end
  end
  return turned or row
end

-- Each common break can change the flags and accidentals on a given staff.
-- Prepare these before taking the maximum spacing requirements of all parts.
local function prepare_row(row, first, last, continuation, metrical, options)
  row = apply_line_break_accidental(row, first, last, continuation and 2 or 1)
  if options.mode ~= "measured" then return row end
  local groups, in_group = beam.group_line(row, first, last, metrical, options)
  row = restore_line_singletons(row, first, last, in_group, options)
  return turn_chords(row, first, last, groups, options), groups
end

local function render_lines(score, options, voice, columns, metrical, lines)
  local extents, extenders = {}, {}
  local function measure(stanza, text)
    local e = extents[stanza] or { height = 0, depth = 0 }
    e.height, e.depth = math.max(e.height, text.height), math.max(e.depth, text.depth)
    extents[stanza] = e
  end
  for _, syllable in ipairs(score.syllables) do
    measure(syllable.stanza, syllable.text)
    if syllable.note and syllable.note.role ~= "recite" and syllable.last ~= syllable.note
      and not syllable.text.continues and syllable.text.width > 0
      and (syllable.text.plain == nil or syllable.text.plain:match("%S") ~= nil) then
      local list = extenders[syllable.stanza]
      if not list then list = {}; extenders[syllable.stanza] = list end
      list[#list + 1] = { syllable = syllable, first = syllable.note.index, last = syllable.last.index }
    end
  end
  options.stanza_extents = extents
  options.extenders = extenders
  options.mark_baseline = mark_baseline(score, options)
  local measured = options.mode == "measured"
  local curves = measured or options.accompaniment -- ties, and slurs that the author wrote

  -- Pass 1: justify every system, compute beams and final stem directions across
  -- the whole score so ties and measured slurs split across line breaks choose one
  -- consistent side on every system.
  local prepared, note_stem_dir, note_y = {}, {}, {}
  for i, line in ipairs(lines) do
    local first, last, row = line[1], line[2], line.columns
    local groups, in_group
    if line.xs then
      groups = line.groups
    elseif options.mode == "measured" then
      row = apply_line_break_accidental(row, first, last, i)
      groups, in_group = beam.group_line(row, first, last, metrical, options)
      row = restore_line_singletons(row, first, last, in_group, options)
      row = turn_chords(row, first, last, groups, options)
    end
    local xs, width, s = line.xs, line.width, line.stretch
    if not xs then
      local starts = row[first].starts
      s = 1
      xs, width = spacing.place(row, first, last, s, starts)
      local justified = not line.ragged or width > options.width
      if justified then
        xs, s, width = spacing.justify(row, first, last, options.width, starts)
        width = options.width
      end
      recentre_bars(row, first, last, xs, width, justified, options.mode == "measured")
      symbols.move_bar(row, first, last, xs)
    end
    local beam_stems, line_beams
    if groups and #groups > 0 then
      beam_stems, line_beams = {}, {}
      for _, g in ipairs(groups) do
        local res = beam.layout_group(g, row, xs, metrical, options.font, options.metrics)
        for k, st in pairs(res.stems) do beam_stems[k] = st end
        for _, b in ipairs(res.beams) do line_beams[#line_beams + 1] = b end
      end
    end
    if curves then
      for k = first, last do
        local col = row[k]
        if col.kind == "note" and not col.rest then
          local st = (beam_stems and beam_stems[k]) or col.stem
          note_stem_dir[col.event] = st and st.dir or 0
          note_y[col.event] = #col.positions > 1 and col.positions or col.positions[1]
        end
      end
    end
    prepared[i] = {
      first = first, last = last, row = row, xs = xs, width = width, s = s,
      prefix = line.prefix or row[first].prefix, opened = line.opened,
      beam_stems = beam_stems, line_beams = line_beams,
    }
  end

  -- Precompute tie and measured-slur side directions once across the whole score.
  if curves then
    local score_ties = {}
    for _, t in ipairs((measured or options.organ_ties) and score.ties or {}) do
      local dir
      if t.side == "above" then
        dir = 1
      elseif t.side == "below" then
        dir = -1
      elseif score.direction then
        dir = score.direction
      else
        local d1 = note_stem_dir[t.from] or 0
        local d2 = note_stem_dir[t.to] or 0
        if d1 ~= 0 and d1 == d2 then
          dir = -d1
        elseif d1 ~= 0 and d2 ~= 0 then
          dir = 1
        elseif d1 ~= 0 or d2 ~= 0 then
          dir = -(d1 + d2)
        else
          local y = #t.from.pitches == 1 and note_y[t.from] or 0 -- a chord has a rule of its own, below
          dir = y >= 0 and 1 or -1
        end
      end
      local asked = (t.side == "above" or t.side == "below") and dir or nil
      if #t.from.pitches == 1 and #t.to.pitches == 1 then
        -- voiced: on the side of its voice on a shared staff. A side that the user asks for
        -- is neither, and its arch does not lean.
        local item = { from = t.from, to = t.to, side_dir = dir, i = 1, j = 1 }
        item.all = { item }
        item.voiced, item.leading = not asked and score.direction ~= nil, not asked and not score.direction or nil
        score_ties[#score_ties + 1] = item
      else
        -- One for each tied note, on both sides of the chord, from the inside to the outside.
        -- Each has the side that it has when all notes are tied; a note alone that goes on
        -- in a chord has that of a note alone. nested: the item inside it on that side.
        local sides = #t.from.pitches > 1 and chord.tie_sides(note_y[t.from]) or { dir }
        local explicit = asked or score.direction
        local all = {}
        for k, pair in ipairs(t.notes) do
          all[k] = { from = t.from, to = t.to, i = pair.from, j = pair.to, chord = true, all = all, explicit = asked, leading = false,
            side_dir = explicit or sides[pair.from],
            pitch = #t.from.pitches > 1 and pair.from or nil, last_pitch = not t.whole and #t.to.pitches > 1 and pair.to or nil }
        end
        local leading = true -- the first of the chord
        for _, side in ipairs { -1, 1 } do
          local nested
          for k = side == 1 and 1 or #all, side == 1 and #all or 1, side do
            local item = all[k]
            if item.side_dir == side then
              item.nested, item.leading = nested, leading
              score_ties[#score_ties + 1] = item
              nested, leading = item, false
            end
          end
        end
      end
    end

    local function slur_side_for(from_ev, to_ev, explicit_side)
      if explicit_side == "above" then return 1 end
      if explicit_side == "below" then return -1 end
      if score.direction then return score.direction end
      local common
      for idx = from_ev.index, to_ev.index do
        local ev = voice.events[idx]
        if ev and ev.kind == "note" and not ev.rest then
          local sd = note_stem_dir[ev] or 0
          if sd ~= 0 then
            if common == nil then common = sd
            elseif common ~= sd then return 1 end
          end
        end
      end
      if common then return -common end
      return 1
    end

    local score_slurs, covered = {}, {}
    for _, s in ipairs((measured or options.organ_slurs) and score.slurs or {}) do
      if s.from and s.to then
        local key = s.from.index .. ":" .. s.to.index
        covered[key] = true
        score_slurs[#score_slurs + 1] = {
          id = not s.shorthand and s.id or nil,
          from = s.from, to = s.to,
          side_dir = slur_side_for(s.from, s.to, s.side),
        }
      end
    end

    -- Automatic vocal melisma slurs in mode=measured (when neume-style=slur and
    -- melisma-slur ~= "none"), skipping pure tie chains, where
    -- every note of each chord is tied, and spans already covered by an explicit slur.
    -- Repeated lyrics (repeated.lua) bring none: nobody wrote it.
    if measured and options.neume_style ~= "spacing" and options.melisma_slur ~= "none" then
      local whole = {} -- the notes that go on with every note of them, and with no other
      for _, t in ipairs(score.ties or {}) do whole[t.from] = t.whole end
      local function is_pure_tie_chain(a, b)
        local cur = a
        while cur and cur ~= b do
          if not cur.tie_to or not whole[cur] then return false end
          cur = cur.tie_to
        end
        return cur == b
      end
      for _, syl in ipairs(score.syllables or {}) do
        if syl.note and syl.last and syl.last ~= syl.note and not syl.copied
          and not syl.note.rest and not syl.last.rest
          and syl.note.role ~= "recite" and syl.last.role ~= "recite" then
          local key = syl.note.index .. ":" .. syl.last.index
          if not covered[key] and not is_pure_tie_chain(syl.note, syl.last) then
            covered[key] = true
            score_slurs[#score_slurs + 1] = {
              from = syl.note, to = syl.last,
              side_dir = slur_side_for(syl.note, syl.last, "auto"),
            }
          end
        end
      end
    end
    options.score_ties = score_ties
    options.score_measured_slurs = score_slurs
  end

  -- Pass 2: render every system.
  local systems = {}
  for i, p in ipairs(prepared) do
    options.companion = options.around and options.around[i].ink
    options.partner_line = options.partner and options.partner[i]
    options.prefix, options.line = p.prefix, { first = p.first, last = p.last, opened = p.opened }
    options.beam_stems, options.line_beams = p.beam_stems, p.line_beams
    local system = draw_system(p.row, p.first, p.last, p.xs, p.width, options, score.stanzas)
    system.stretch, system.first, system.last = p.s, p.first, p.last
    if not options.ensemble then symbols.draw(system, symbols.places(p.row, p.first, p.last, p.xs, 0, {}), options) end
    systems[i] = system
  end
  options.beam_stems, options.line_beams = nil, nil
  options.score_ties, options.score_measured_slurs = nil, nil
  return systems, nil, columns
end

-- The settings that are a number, with their defaults: a length in staff spaces, except the
-- two of the signs, which count in heights of a capital and in em. Also used by the LaTeX
-- bridge, which takes the defaults of the chord symbols from here.
M.distances = {
  bar_text_padding = { "bar-text-padding", 0.25 }, bar_text_distance = { "bar-text-distance", 0.25 },
  chord_symbol_distance = { "chord-symbol-distance", 0.8 }, chord_symbol_size = { "chord-symbol-size", 2.0, positive = true },
  -- the least white between two symbols, and how far beside one the music still counts as
  -- below it; a text beside it needs word_pad
  chord_symbol_separation = { "chord-symbol-separation", 1.2 }, chord_symbol_clearance = { "chord-symbol-clearance", 0.25 },
  chord_symbol_sign_height = { "chord-symbol-sign-height", 1.25, positive = true },
  chord_symbol_sign_space = { "chord-symbol-sign-space", 0.05 },
  -- the least white between two notes of an organ staff under free chant
  organ_note_separation = { "organ-note-separation", 0.5 },
  -- measured music: the least white between a bar and a note, and the preferred one on each side
  bar_note_separation = { "bar-note-separation", 1.25 },
  bar_distance_before = { "bar-distance-before", 2.0 }, bar_distance_after = { "bar-distance-after", 2.0 },
  -- the same between two tied notes, and between a tied note and a bar; chords have their own
  organ_tie_separation = { "organ-tie-separation", 1.2 },
}
function M.distance(field, value)
  local setting = M.distances[field]
  if value == nil then return setting[2] end
  local n = tonumber(value)
  if n and n >= 0 and n < math.huge and not (setting.positive and n == 0) then return n end
  return nil, ("%s must be a %s number, not '%s'"):format(setting[1], setting.positive and "positive" or "non-negative", tostring(value))
end

-- The settings of several staves: the default and the check of each one.
local function staff_settings(options)
  if options.system_sign == nil then options.system_sign = "auto" end
  if options.voice_seconds == nil then options.voice_seconds = "upper-left" end
  if options.system_line == nil then options.system_line = true end
  if options.repeat_lyrics == nil then options.repeat_lyrics = "auto" end
  if options.mensurstrich_hides_bars == nil then options.mensurstrich_hides_bars = false end
  if options.organ_slurs == nil then options.organ_slurs = false end
  if options.organ_ties == nil then options.organ_ties = true end
  if not start.signs[options.system_sign] then
    return ("system-sign must be auto, brace, bracket or none, not '%s'"):format(tostring(options.system_sign))
  end
  if not repeated.values[options.repeat_lyrics] then
    return ("repeat-lyrics must be auto, true or false, not '%s'"):format(tostring(options.repeat_lyrics))
  end
  if options.voice_seconds ~= "upper-left" and options.voice_seconds ~= "lower-left" then
    return ("voice-seconds must be upper-left or lower-left, not '%s'"):format(tostring(options.voice_seconds))
  end
  for field, name in pairs { system_line = "system-line", mensurstrich_hides_bars = "mensurstrich-hides-bars",
    organ_slurs = "organ-slurs", organ_ties = "organ-ties" } do
    if type(options[field]) ~= "boolean" then
      return ("%s must be true or false, not '%s'"):format(name, tostring(options[field]))
    end
  end
end

-- options: width, font (smufl), hyphens, bar_style, bar_text_padding (0.25), bar_text_distance (0.25), neume_style, recite_note
-- (double-whole by default), melisma_slur
-- (below by default), melisma_groups (3), centering, ragged_last,
-- warn(origin, message); for several staves, those of staff_settings. Returns a list of systems, or nil and an error.
function M.score(score, options)
  local empty = true
  for _, voice in ipairs(score.voices) do
    if #voice.events > 0 then empty = false end
  end
  if empty then return nil, { message = "the score has no notes" } end
  local formation, wrong_organ = organ.formation(score)
  if wrong_organ then return nil, wrong_organ end
  local hymn = #score.staves == 1 and #score.voices > 1 -- two voices on the only staff
  if hymn and score.mode ~= "measured" then
    return nil, { origin = score.voices[2].origin, message = "two voices on one staff are engraved only with mode=measured at present" }
  elseif hymn and #score.voices > 2 then
    return nil, { origin = score.voices[3].origin, message = ("one staff has at most two voices at present, and this score has %d"):format(#score.voices) }
  end
  local multiple = formation or score.mode == "measured" and (hymn or #score.staves == 2 or #score.staves == 4)
  if not multiple and #score.staves == 3 then
    return nil, { origin = score.staves[2].origin, message = "three staves are engraved only as a voice with an organ: "
      .. "declare the staff of the voice first, and give group=organ to the other two, as in \\utqstaff[group=organ, clef=bass]" }
  elseif not multiple and #score.staves > 1 then
    return nil, { message = "engraving needs one staff with one voice or two, four measured voices on two or four staves, or a voice with an organ (group=organ)" }
  end
  local voice = score.voices[1]
  options.mode = score.mode
  options.metrics = setmetatable(options.metrics or {}, { __index = M.defaults })
  options.warn = options.warn or function() end
  options.hyphens = options.hyphens or {}
  options.melisma_groups = options.melisma_groups or 3
  if options.melisma_extender == nil then options.melisma_extender = true end
  if options.auto_beam == nil then options.auto_beam = true end
  if type(options.auto_beam) ~= "boolean" then
    return nil, { message = ("auto-beam must be true or false, not '%s'"):format(tostring(options.auto_beam)) }
  end
  for field in pairs(M.distances) do
    local value, message = M.distance(field, options[field])
    if not value then return nil, { message = message } end
    options[field] = value
  end
  local wrong = staff_settings(options)
  if wrong then return nil, { message = wrong } end
  options.ensemble, options.organ = multiple and true, formation
  options.symbol_depth = symbols.depth(score)
  if multiple then
    return ensemble.score(score, options, build_columns, build_prefix, prepare_row, render_lines, recentre_bars)
  end
  local columns, extra, metrical = build_columns(voice, options, score.stanzas)
  if not columns then return nil, extra end
  options.melismas = extra

  local forced_unbeamed = {}
  local lines, column, needed
  for _ = 1, 8 do
    lines, column, needed = breaking.choose(columns, {
      target = options.width, ragged_last = options.ragged_last,
      break_tie = options.metrics.break_tie, tie_alone = options.metrics.tie_alone,
    })
    if not lines or options.mode ~= "measured" then break end
    local widened = false
    for li, line in ipairs(lines) do
      local first, last, row = line[1], line[2], line.columns
      row = apply_line_break_accidental(row, first, last, li)
      local _, in_group = beam.group_line(row, first, last, metrical, options)
      local updated_row, singletons = restore_line_singletons(row, first, last, in_group, options)
      if #singletons > 0 then
        local _, min_w = spacing.place(updated_row, first, last, 0, updated_row[first].starts)
        if min_w > options.width + 1e-6 then
          for _, ev in ipairs(singletons) do
            if not forced_unbeamed[ev] then
              forced_unbeamed[ev] = true
              widened = true
            end
          end
        end
      end
    end
    if not widened then break end
    columns, extra, metrical = build_columns(voice, options, score.stanzas, forced_unbeamed)
    if not columns then return nil, extra end
    options.melismas = extra
  end
  if not lines then
    return nil, {
      origin = columns[column].event.origin,
      message = ("the music from here to the next break needs %.1f staff spaces, but the line has %.1f")
        :format(needed or 0, options.width),
    }
  end

  return render_lines(score, options, voice, columns, metrical, lines)
end

return M
