-- Additional notes (epenthesis), accent signs and braces, and part names.
-- Run by run.lua, which gives the helpers.
local T, font = ...
local model = require("utqueant.model")
local layout = require("utqueant.layout")
local d = layout.defaults

local function part_labels(w)
  w = w or 4
  return {
    intonatio = T.text(w, { height = 1.1, depth = 0.2, source = "Intonatio" }),
    tenor = T.text(w * 0.7, { height = 1.1, depth = 0.2, source = "Tenor" }),
    flexa = T.text(w * 0.6, { height = 1.1, depth = 0.25, source = "Flexa" }),
    mediatio = T.text(w * 0.9, { height = 1.1, depth = 0.2, source = "Mediatio" }),
    terminatio = T.text(w * 0.6, { height = 1.1, depth = 0.2, source = "Terminatio" }),
  }
end

local function poly_bounds(points)
  local x1, x2, y1, y2 = math.huge, -math.huge, math.huge, -math.huge
  for i = 1, #points, 2 do
    x1, x2 = math.min(x1, points[i]), math.max(x2, points[i])
    y1, y2 = math.min(y1, points[i + 1]), math.max(y2, points[i + 1])
  end
  return x1, x2, y1, y2
end

local function by_role(system, role)
  local out = {}
  for _, op in ipairs(system.ops) do
    if op.role == role then out[#out + 1] = op end
  end
  return out
end

-- 1. Model validation for accent-group=
do
  -- valid: consecutive notes in one voice and same part (or no part), even across clef/key/break,
  -- and independent from neume= namespace
  local m = model.new()
  m:add_note { id = "a", text = "g'", part = "mediatio", ["function"] = "accent", accent_group = "x", neume = "x" }
  m:set_clef("alto")
  m:set_key("1")
  m:add_break {}
  m:add_note { id = "b", text = "a'", part = "mediatio", ["function"] = "additional", accent_group = "x", neume = "x" }
  m:add_note { id = "c", text = "b'", accent_group = "y" }
  m:add_note { id = "d", text = "a'", accent_group = "y" }
  T.check(m:finish(), "valid accent-groups: " .. tostring(m.errors[1] and m.errors[1].message))
  local desc = m:describe().voices[1].events
  T.equal(desc[1].accent_group, "x", "describe has accent_group on note a")
  T.equal(desc[1].neume, "x", "accent_group and neume have separate namespaces")
  T.equal(desc[5].accent_group, "x", "describe has accent_group on note b across clef/key/break")
  T.equal(desc[6].accent_group, "y", "describe has accent_group on note c")
  T.equal(desc[7].accent_group, "y", "describe has accent_group on note d")

  -- shorthand \syl with accent-group= across notes and single syllable with 2 notes
  local m2 = model.new()
  m2:add_shorthand { notes = "g' a'", ["function"] = "accent", ["accent-group"] = "g", text = T.text(1) }
  T.check(m2:finish(), "shorthand with two notes in one accent-group")
  T.equal(m2:describe().voices[1].events[1].accent_group, "g", "shorthand sets accent_group on first note")
  T.equal(m2:describe().voices[1].events[2].accent_group, "g", "shorthand sets accent_group on second note")

  -- errors
  local function fail_case(label, build, wanted)
    local s = model.new()
    build(s)
    local ok = s:finish()
    T.check(not ok, label .. ": must fail")
    T.equal(#s.errors, 1, label .. ": exactly one error (" .. tostring(s.errors[1] and s.errors[1].message) .. ")")
    if s.errors[1] then
      T.check(s.errors[1].message:find(wanted, 1, true),
        ("%s: expected '%s', got '%s'"):format(label, wanted, s.errors[1].message))
    end
  end
  fail_case("non-consecutive after note", function(s)
    s:add_note { id = "a", text = "g'", accent_group = "x" }
    s:add_note { id = "b", text = "a'" }
    s:add_note { id = "c", text = "b'", accent_group = "x" }
  end, "not consecutive")
  fail_case("non-consecutive after bar", function(s)
    s:add_note { id = "a", text = "g'", accent_group = "x" }
    s:add_bar { type = "minima" }
    s:add_note { id = "b", text = "a'", accent_group = "x" }
  end, "not consecutive")
  fail_case("cross-voice", function(s)
    s:add_voice { id = "v" }
    s:add_note { id = "a", text = "g'", accent_group = "x" }
    s:add_voice { id = "w" }
    s:add_note { id = "b", text = "a'", accent_group = "x" }
  end, "belongs to the voice 'v', not to 'w'")
  fail_case("cross-part different parts", function(s)
    s:add_note { id = "a", text = "g'", part = "tenor", accent_group = "x" }
    s:add_note { id = "b", text = "a'", part = "mediatio", accent_group = "x" }
  end, "must belong to the same part")
  fail_case("cross-part part vs none", function(s)
    s:add_note { id = "a", text = "g'", part = "mediatio", accent_group = "x" }
    s:add_note { id = "b", text = "a'", accent_group = "x" }
  end, "must belong to the same part")
  fail_case("cross-part none vs part", function(s)
    s:add_note { id = "a", text = "g'", accent_group = "x" }
    s:add_note { id = "b", text = "a'", part = "terminatio", accent_group = "x" }
  end, "must belong to the same part")
  fail_case("single note accent-group", function(s)
    s:add_note { id = "a", text = "g'", accent_group = "solo" }
  end, "function=accent")
  fail_case("accent-group on bar in shorthand", function(s)
    s:add_note { id = "a", text = "g'" }
    s:add_shorthand { notes = "minima", accent_group = "x", text = T.text(1) }
  end, "accent-group= is for notes, not for the bar")

  local sm = model.new { mode = "measured" }
  sm:add_note { text = "r4", accent_group = "x" }
  T.check(not sm:finish() and #sm.errors == 1 and sm.errors[1].message:find("a rest cannot", 1, true),
    "rest in accent-group")
end

-- 2. Additional notes: auto vs parentheses, normal vs small
do
  local function check_additional(label, build, options, want_paren, want_scale)
    local m = model.new()
    build(m)
    T.check(m:finish(), label .. ": finish")
    local opts = { width = 100, font = font }
    for k, v in pairs(options or {}) do opts[k] = v end
    local systems = assert(layout.score(m, opts))
    local note, parens = nil, {}
    for _, op in ipairs(systems[1].ops) do
      if op.role == "note" and op.id == "add" then note = op end
      if op.role == "parenthesis" and op.note == "add" then parens[#parens + 1] = op end
    end
    T.check(note ~= nil, label .. ": note exists")
    T.equal(note["function"], "additional", label .. ": function=additional")
    T.equal(note.parenthesized or false, want_paren, label .. ": parenthesized")
    T.equal(#parens, want_paren and 2 or 0, label .. ": parenthesis count")
    T.equal(note.scale, want_scale, label .. ": note scale")
    for _, p in ipairs(parens) do T.equal(p.scale, want_scale, label .. ": paren scale") end
    return systems[1]
  end

  -- 0 stanzas (no lyrics)
  check_additional("no lyrics, auto", function(m)
    m:add_note { id = "add", text = "g'", ["function"] = "additional" }
  end, { additional_notes = "auto" }, true, nil)

  -- 1 stanza, no syllable on additional note
  check_additional("1 stanza, unsung, auto", function(m)
    m:add_note { id = "n1", text = "g'" }
    m:add_note { id = "add", text = "a'", ["function"] = "additional" }
    m:add_syllable { note = "n1", stanza = 1, text = T.text(1) }
  end, { additional_notes = "auto" }, true, nil)

  -- 1 stanza, sung on additional note
  check_additional("1 stanza, sung, auto", function(m)
    m:add_note { id = "add", text = "a'", ["function"] = "additional" }
    m:add_syllable { note = "add", stanza = 1, text = T.text(1) }
  end, { additional_notes = "auto", additional_size = "small" }, false, nil)

  check_additional("1 stanza, sung, parentheses + small", function(m)
    m:add_note { id = "add", text = "a'", ["function"] = "additional" }
    m:add_syllable { note = "add", stanza = 1, text = T.text(1) }
  end, { additional_notes = "parentheses", additional_size = "small" }, true, 0.75)

  -- 1 stanza, covered by melisma (last=)
  check_additional("1 stanza, melisma, auto", function(m)
    m:add_note { id = "n1", text = "g'" }
    m:add_note { id = "add", text = "a'", ["function"] = "additional" }
    m:add_syllable { note = "n1", last = "add", stanza = 1, text = T.text(1) }
  end, { additional_notes = "auto" }, false, nil)

  -- 2 stanzas, only stanza 1 sings on additional note -> parenthesized in auto
  check_additional("2 stanzas, partial, auto", function(m)
    m:add_note { id = "n1", text = "g'" }
    m:add_note { id = "add", text = "a'", ["function"] = "additional" }
    m:add_note { id = "n3", text = "a'" }
    m:add_syllable { note = "n1", stanza = 1, text = T.text(1) }
    m:add_syllable { note = "add", stanza = 1, text = T.text(1) }
    m:add_syllable { note = "n3", stanza = 1, text = T.text(1) }
    m:add_syllable { note = "n1", stanza = 2, text = T.text(1) }
    m:add_syllable { note = "n3", stanza = 2, text = T.text(1) }
  end, { additional_notes = "auto", additional_size = "small" }, true, 0.75)

  -- 2 stanzas, stanza 1 starts on additional note, stanza 2 covers via last= -> ordinary in auto
  check_additional("2 stanzas, melisma coverage, auto", function(m)
    m:add_note { id = "n1", text = "g'" }
    m:add_note { id = "add", text = "a'", ["function"] = "additional" }
    m:add_syllable { note = "n1", stanza = 1, text = T.text(1) }
    m:add_syllable { note = "add", stanza = 1, text = T.text(1) }
    m:add_syllable { note = "n1", last = "add", stanza = 2, text = T.text(1) }
  end, { additional_notes = "auto", additional_size = "small" }, false, nil)

  -- score with only bar text (†) -> note has no syllable -> parenthesized
  check_additional("only bar text, auto", function(m)
    m:add_note { id = "add", text = "a'", ["function"] = "additional" }
    local b = m:add_bar { type = "minima" }
    m:add_syllable { bar = b.id, stanza = 1, text = T.text(1, { source = "†", sign = "†" }) }
  end, { additional_notes = "auto" }, true, nil)

  -- edge cases: additional on reciting note (all 4 recite-note forms) and quilisma, normal & small
  for _, size in ipairs { "normal", "small" } do
    for _, rn in ipairs { "double-whole", "breve", "breve-wide", "breve-wide-filled" } do
      check_additional("additional recite " .. rn .. " " .. size, function(m)
        m:add_note { id = "add", text = "a'", role = "recite", ["function"] = "additional" }
        m:add_syllable { note = "add", stanza = 1, text = T.text(6) }
        m:add_note { id = "n2", text = "g'" }
        m:add_syllable { note = "n2", stanza = 1, text = T.text(1) }
      end, { additional_notes = "parentheses", additional_size = size, recite_note = rn }, true, size == "small" and 0.75 or nil)
    end
    check_additional("additional quilisma " .. size, function(m)
      m:add_note { id = "add", text = "a'", shape = "quilisma", ["function"] = "additional" }
      m:add_syllable { note = "add", stanza = 1, text = T.text(1) }
    end, { additional_notes = "parentheses", additional_size = size }, true, size == "small" and 0.75 or nil)
  end
end

-- 3. Parentheses are ink of the note: spacing, accidentals, ends of lines, bars, slurs
do
  local lp_box, rp_box = font:box("noteheadParenthesisLeft"), font:box("noteheadParenthesisRight")
  local head_box = font:box("noteheadBlack")
  local sharp_box = font:box("accidentalSharp")
  local clef_box = font:box("gClef")

  local m = model.new()
  m:add_note { id = "a", text = "fis'", ["function"] = "additional" }
  m:add_note { id = "b", text = "g'", ["function"] = "additional" }
  m:finish()
  local systems = assert(layout.score(m, { width = 100, font = font, additional_notes = "parentheses", ragged_last = true }))
  local sys = systems[1]
  local parens, notes, acc = by_role(sys, "parenthesis"), by_role(sys, "note"), by_role(sys, "accidental")[1]
  T.equal(#parens, 4, "two parenthesized notes give 4 parentheses")
  -- accidental sits accidental_gap to the left of left parenthesis
  local lp1_x1 = parens[1].x + lp_box.left
  local acc_x1, acc_x2 = acc.x + sharp_box.left, acc.x + sharp_box.right
  T.near(lp1_x1 - acc_x2, d.accidental_gap, 1e-6, "accidental gap before left parenthesis")
  -- clef_right = 2.0 from clef ink to accidental ink
  T.near(acc_x1 - (d.clef_left + clef_box.right), d.clef_right, 1e-6, "clef_right to accidental of parenthesized note")
  -- word_gap = 3.3 from right parenthesis of note a to left parenthesis of note b
  local rp1_x2 = parens[2].x + rp_box.right
  local lp2_x1 = parens[3].x + lp_box.left
  T.near(lp2_x1 - rp1_x2, d.word_gap, 1e-6, "word_gap measured from right paren to left paren")
  -- line_right = 1.0 from right parenthesis of last note to end of staff
  local rp2_x2 = parens[4].x + rp_box.right
  T.near(sys.width - rp2_x2, d.line_right, 1e-6, "line_right measured from right paren")

  -- without accidental on first note: clef_right goes to left parenthesis
  local m2 = model.new()
  m2:add_note { id = "a", text = "g'", ["function"] = "additional" }
  m2:finish()
  local s2 = assert(layout.score(m2, { width = 100, font = font, additional_notes = "parentheses", ragged_last = true }))[1]
  local p2 = by_role(s2, "parenthesis")
  T.near((p2[1].x + lp_box.left) - (d.clef_left + clef_box.right), d.clef_right, 1e-6, "clef_right to left paren")

  -- slurs above and below clear parentheses; lyrics clear low parentheses
  local m3 = model.new()
  m3:add_note { id = "a", text = "g'", neume = "x" }
  m3:add_note { id = "b", text = "b'", ["function"] = "additional", neume = "x" }
  m3:add_note { id = "c", text = "g'", neume = "x" }
  m3:add_syllable { note = "a", last = "c", text = T.text(1) }
  m3:finish()
  local s3 = assert(layout.score(m3, { width = 100, font = font, additional_notes = "parentheses" }))[1]
  local slur3 = by_role(s3, "slur")[1]
  local p3 = by_role(s3, "parenthesis")
  T.check(slur3.top >= p3[1].y + lp_box.top + 0.1, "slur above clears parenthesis top")

  local m4 = model.new()
  m4:add_note { id = "a", text = "d'", ["function"] = "additional" }
  m4:add_syllable { note = "a", text = T.text(1, { height = 1.5, depth = 0.5 }) }
  m4:finish()
  local s4 = assert(layout.score(m4, { width = 100, font = font, additional_notes = "parentheses" }))[1]
  local p4, syl4 = by_role(s4, "parenthesis")[1], by_role(s4, "syllable")[1]
  T.check(syl4.y + syl4.text.height <= p4.y + lp_box.bottom - d.lyric_gap + 1e-6, "lyrics clear low parenthesis bottom")
end

-- 4. Accent signs, curly braces, shared height, clearance, and line-break penalty
do
  -- accent-signs=false produces no accent or accent-brace objects
  local m = model.new()
  m:add_note { id = "a", text = "g'", ["function"] = "accent", accent_group = "g" }
  m:add_note { id = "b", text = "a'", ["function"] = "additional", accent_group = "g" }
  m:add_note { id = "c", text = "g'", ["function"] = "accent" }
  m:finish()
  local off = assert(layout.score(m, { width = 100, font = font, accent_signs = false }))[1]
  T.equal(#by_role(off, "accent"), 0, "no accents when accent-signs=false")
  T.equal(#by_role(off, "accent-brace"), 0, "no braces when accent-signs=false")

  -- accent-signs=true: brace replaces individual accent on a, spans left head of a to right paren of b;
  -- single accent on c shares same y_min as brace
  local on = assert(layout.score(m, { width = 100, font = font, accent_signs = true }))[1]
  local braces, accents = by_role(on, "accent-brace"), by_role(on, "accent")
  T.equal(#braces, 1, "one brace")
  T.equal(#accents, 2, "two accents (one over brace, one over single note c)")
  T.equal(braces[1].note, "a", "brace starts on a")
  T.equal(braces[1].last, "b", "brace ends on b")
  T.equal(braces[1].accent_group, "g", "brace reports accent_group")
  T.equal(accents[1].accent_group, "g", "brace accent reports accent_group")
  T.equal(accents[2].note, "c", "single accent is on c")
  T.equal(accents[2].accent_group, nil, "single accent has no accent_group")

  local bx1, bx2, by1, by2 = poly_bounds(braces[1].points)
  local ax1, ax2, ay1, ay2 = poly_bounds(accents[1].points)
  local sx1, sx2, sy1, sy2 = poly_bounds(accents[2].points)
  local notes, parens = by_role(on, "note"), by_role(on, "parenthesis")
  local head_box, rp_box = font:box("noteheadBlack"), font:box("noteheadParenthesisRight")
  T.near(bx1, notes[1].x + head_box.left, 1e-6, "brace left edge matches note a left ink")
  T.near(bx2, parens[2].x + rp_box.right, 1e-6, "brace right edge matches note b right parenthesis ink")
  T.near(by1, sy1, 1e-6, "brace and single accent share the same bottom level")
  T.check(ay1 > by2 + 0.1, "brace accent sits cleanly above brace tip")
  T.check(on.top >= ay2 - 1e-6, "system top includes brace accent")

  -- clearance over a high note, slur above, and mark on bar; shared height on the line
  local m_high = model.new()
  m_high:add_note { id = "n1", text = "g'", ["function"] = "accent" }
  m_high:add_note { id = "n2", text = "c'''", ["function"] = "accent" }
  m_high:finish()
  local s_high = assert(layout.score(m_high, { width = 100, font = font, accent_signs = true }))[1]
  local ha = by_role(s_high, "accent")
  local _, _, y1_a, _ = poly_bounds(ha[1].points)
  local _, _, y1_b, y2_b = poly_bounds(ha[2].points)
  T.near(y1_a, y1_b, 1e-6, "high note raises all accents on the line together")
  T.check(y1_b >= 4.5 + d.accent_gap - 1e-6, "accent clears high note c''' (y=4 + 0.5)")
  T.check(s_high.top >= y2_b - 1e-6, "system top includes raised accent")

  -- clearance over a wide mark on a bar, neume slur above, and phrasing slur above
  local m_mark = model.new()
  m_mark:add_note { id = "n1", text = "g'", ["function"] = "accent" }
  local b = m_mark:add_bar { type = "minima" }
  m_mark:add_mark { bar = b.id, side = "above", text = T.text(10, { height = 2, depth = 0.5 }) }
  m_mark:add_note { id = "n2", text = "g'", ["function"] = "accent" }
  m_mark:finish()
  local s_mark = assert(layout.score(m_mark, { width = 100, font = font, accent_signs = true }))[1]
  local mk = by_role(s_mark, "mark")[1]
  local ma = by_role(s_mark, "accent")
  local _, _, my1, _ = poly_bounds(ma[1].points)
  local _, _, my2, _ = poly_bounds(ma[2].points)
  T.near(my1, my2, 1e-6, "accents share height when clearing a wide mark")
  T.check(my1 >= mk.y + mk.text.height + d.accent_gap - 1e-6, "accents clear the mark above the bar")

  local slur = require("utqueant.slur")
  local m_slur = model.new()
  m_slur:add_note { id = "s1", text = "f''", neume = "n1", accent_group = "ag" }
  m_slur:add_note { id = "s2", text = "g''", neume = "n1", accent_group = "ag" }
  m_slur:add_note { id = "s3", text = "f''", neume = "n2" }
  m_slur:add_note { id = "s4", text = "e''", neume = "n3" }
  m_slur:add_syllable { note = "s1", last = "s4", text = T.text(1) }
  m_slur:finish()
  for _, ms in ipairs { "below", "above" } do
    local ss = assert(layout.score(m_slur, { width = 100, font = font, accent_signs = true, melisma_slur = ms }))[1]
    local br = by_role(ss, "accent-brace")[1]
    local bx1, bx2, by1 = poly_bounds(br.points)
    local top_slur = -math.huge
    for _, op in ipairs(ss.ops) do
      if (op.role == "slur" or op.role == "phrasing-slur") and not op.below then
        local high = slur.extent(op, bx1, bx2)
        if high then top_slur = math.max(top_slur, high) end
      end
    end
    T.check(top_slur > 2 and by1 >= top_slur + d.accent_gap - 1e-6,
      "brace clears slur above with melisma-slur=" .. ms)
  end

  -- accent-group break penalty (even without part) and forced split across line break
  local m_brk = model.new()
  for i = 1, 6 do
    m_brk:add_note { id = "n" .. i, text = "g'", accent_group = (i == 4 or i == 5) and "grp" or nil }
    m_brk:add_syllable { note = "n" .. i, text = T.text(1) }
  end
  m_brk:finish()
  local _, _, cols = layout.score(m_brk, { width = 100, font = font })
  T.check(cols[4].penalty >= d.break_cadence, "accent-group gets break_cadence penalty even without part")
  T.check(cols[3].penalty < d.break_cadence and cols[5].penalty < d.break_cadence, "outside accent-group keeps normal penalty")

  -- forced break inside an accent-group renders cleanly on both lines
  local m_split = model.new()
  m_split:add_note { id = "n1", text = "g'", accent_group = "split" }
  m_split:add_break {}
  m_split:add_note { id = "n2", text = "a'", accent_group = "split" }
  m_split:finish()
  local split_sys = assert(layout.score(m_split, { width = 40, font = font, accent_signs = true }))
  T.equal(#split_sys, 2, "forced break inside accent-group produces 2 systems")
  T.equal(#by_role(split_sys[1], "accent-brace"), 1, "first half of split accent-group has a brace")
  T.equal(#by_role(split_sys[2], "accent-brace"), 1, "second half of split accent-group has a brace")
end

-- 5. Part names: placement, no repetition across break, clamping, baseline, overlap stacking
do
  local labels = part_labels(4)
  local m = model.new()
  m:add_note { id = "n1", text = "f'", part = "intonatio" }
  m:add_note { id = "n2", text = "g'", part = "intonatio" }
  m:add_note { id = "n3", text = "a'", part = "tenor", role = "recite" }
  m:add_break {}
  m:add_note { id = "n4", text = "a'", part = "tenor" }
  m:add_note { id = "n5", text = "bes'", part = "mediatio", ["function"] = "accent" }
  m:add_note { id = "n6", text = "a'", part = "mediatio" }
  m:add_bar { type = "minor" }
  m:add_note { id = "n7", text = "g'", part = "terminatio" }
  m:finish()
  local systems = assert(layout.score(m, { width = 60, font = font, accent_signs = true, part_names = labels }))
  T.equal(#systems, 2, "part names score has 2 lines")
  local p1, p2 = by_role(systems[1], "part-name"), by_role(systems[2], "part-name")
  T.equal(#p1, 2, "line 1 has Intonatio and Tenor")
  T.equal(p1[1].part .. " " .. p1[2].part, "intonatio tenor", "line 1 part names")
  T.equal(p1[1].note .. " " .. p1[2].note, "n1 n3", "line 1 part name note ids")
  T.near(p1[1].y, p1[2].y, 1e-6, "line 1 part names share one baseline")
  T.equal(#p2, 2, "line 2 has Mediatio and Terminatio (no repeated Tenor)")
  T.equal(p2[1].part .. " " .. p2[2].part, "mediatio terminatio", "line 2 part names")
  T.equal(p2[1].note .. " " .. p2[2].note, "n5 n7", "line 2 part name note ids")
  T.near(p2[1].y, p2[2].y, 1e-6, "line 2 part names share one baseline")
  -- line 2 part names clear the acute accent on n5
  local acc2 = by_role(systems[2], "accent")[1]
  local _, _, _, ay2 = poly_bounds(acc2.points)
  T.check(p2[1].y - p2[1].text.depth >= ay2 + d.part_name_gap - 1e-6, "part names clear accent sign")
  T.check(systems[2].top >= p2[1].y + p2[1].text.height - 1e-6, "system top includes part names")

  -- clamping to right margin and stacking when two part names overlap horizontally
  local m_ov = model.new()
  m_ov:add_note { id = "n1", text = "g'", part = "intonatio" }
  m_ov:add_note { id = "n2", text = "a'", part = "tenor" }
  m_ov:add_note { id = "n3", text = "g'", part = "terminatio" }
  m_ov:add_syllable { note = "n1", text = T.text(1, { continues = true }) }
  m_ov:add_syllable { note = "n2", text = T.text(1, { continues = true }) }
  m_ov:add_syllable { note = "n3", text = T.text(1) }
  m_ov:finish()
  local wide_labels = part_labels(12)
  local s_ov = assert(layout.score(m_ov, { width = 30, font = font, hyphens = { T.text(0.5) }, part_names = wide_labels }))[1]
  local pn = by_role(s_ov, "part-name")
  T.equal(#pn, 3, "three overlapping part names")
  for _, p in ipairs(pn) do
    T.check(p.x >= -1e-6 and p.x + p.text.width <= s_ov.width + 1e-6, p.part .. ": clamped inside margins")
  end
  T.check(pn[2].y - pn[2].text.depth >= pn[1].y + pn[1].text.height + d.stack_gap - 1e-6,
    "overlapping second part name stacks cleanly above the first")
  T.check(s_ov.top >= pn[2].y + pn[2].text.height - 1e-6, "system top includes stacked part name")

  -- warning when a part name is wider than the whole line
  local warned = 0
  local m_huge = model.new()
  m_huge:add_note { id = "n1", text = "g'", part = "intonatio" }
  m_huge:finish()
  assert(layout.score(m_huge, {
    width = 15, font = font, part_names = part_labels(20),
    warn = function() warned = warned + 1 end,
  }))
  T.equal(warned, 1, "part name wider than line gives one warning")

  -- part name left-aligned with left parenthesis when first note of part is parenthesized
  local m_lp = model.new()
  m_lp:add_note { id = "n1", text = "g'", part = "mediatio", ["function"] = "additional" }
  m_lp:add_note { id = "n2", text = "a'", part = "mediatio" }
  m_lp:finish()
  local s_lp = assert(layout.score(m_lp, { width = 60, font = font, additional_notes = "parentheses", part_names = labels }))[1]
  local lp = by_role(s_lp, "parenthesis")[1]
  local pn_lp = by_role(s_lp, "part-name")[1]
  T.near(pn_lp.x, lp.x + font:box("noteheadParenthesisLeft").left, 1e-6, "part name left-aligns with left parenthesis")

  -- part name not repeated on continuation line of a multi-line reciting note
  local m_rec = model.new()
  m_rec:add_note { id = "r1", text = "a'", part = "tenor", role = "recite" }
  m_rec:add_syllable {
    note = "r1",
    text = T.text(30, { words = { { from = 0, to = 14, source = "first" }, { from = 15, to = 30, source = "second" } } }),
  }
  m_rec:finish()
  local s_rec = assert(layout.score(m_rec, { width = 25, font = font, part_names = labels }))
  T.equal(#s_rec, 2, "multi-line recitation produces 2 lines")
  T.equal(#by_role(s_rec[1], "part-name"), 1, "Tenor label appears on first line of recitation")
  T.equal(#by_role(s_rec[2], "part-name"), 0, "Tenor label does not repeat on continuation line of recitation")

  -- part name clears the entire accent/brace layer even when horizontally beside a brace
  -- (preparatory note before accent-group) or left of a wide 4-note brace's midpoint
  local m_prep = model.new()
  m_prep:add_note { id = "p1", text = "g'", part = "terminatio", ["function"] = "preparatory" }
  m_prep:add_note { id = "p2", text = "a'", part = "terminatio", ["function"] = "accent", accent_group = "fg" }
  m_prep:add_note { id = "p3", text = "g'", part = "terminatio", ["function"] = "additional", accent_group = "fg" }
  m_prep:finish()
  local s_prep = assert(layout.score(m_prep, { width = 80, font = font, accent_signs = true, part_names = labels }))[1]
  local pn_prep = by_role(s_prep, "part-name")[1]
  local acc_prep = by_role(s_prep, "accent")[1]
  local _, _, _, acc_prep_top = poly_bounds(acc_prep.points)
  T.check(pn_prep.y - pn_prep.text.depth >= acc_prep_top + d.part_name_gap - 1e-6,
    "part name on preparatory note clears brace and acute accent on the line")

  local m_wide_ag = model.new()
  for i = 1, 4 do
    m_wide_ag:add_note { id = "w" .. i, text = "a'", part = "mediatio", accent_group = "wg" }
    m_wide_ag:add_syllable { note = "w" .. i, text = T.text(1) }
  end
  m_wide_ag:finish()
  local s_wag = assert(layout.score(m_wide_ag, { width = 80, font = font, accent_signs = true, part_names = labels }))[1]
  local pn_wag = by_role(s_wag, "part-name")[1]
  local acc_wag = by_role(s_wag, "accent")[1]
  local _, _, _, acc_wag_top = poly_bounds(acc_wag.points)
  T.check(pn_wag.y - pn_wag.text.depth >= acc_wag_top + d.part_name_gap - 1e-6,
    "part name over wide 4-note accent-group clears the brace's acute accent")
end

-- 6. Parenthesized wide reciting note (breve-wide / breve-wide-filled) followed by a bar:
-- right parenthesis counts as ink of the note, keeping at least recite_pad (1.0) before the bar
do
  local rp_box = font:box("noteheadParenthesisRight")
  for _, rn in ipairs { "breve-wide", "breve-wide-filled" } do
    -- end-of-line bar
    local m1 = model.new()
    m1:add_note { id = "r1", text = "a'", role = "recite", ["function"] = "additional" }
    m1:add_syllable { note = "r1", text = T.text(12) }
    m1:add_bar { id = "b1", type = "finalis" }
    m1:finish()
    local s1 = assert(layout.score(m1, { width = 80, font = font, additional_notes = "parentheses", recite_note = rn }))[1]
    local rp1 = by_role(s1, "parenthesis")[2]
    local bar1 = by_role(s1, "bar")[1]
    T.check(bar1.x1 - (rp1.x + rp_box.right) >= d.recite_pad - 1e-6,
      rn .. " end bar clears right parenthesis by recite_pad")

    -- mid-line bar with text under it, followed by another note
    local m2 = model.new()
    m2:add_note { id = "r1", text = "a'", role = "recite", ["function"] = "additional" }
    m2:add_syllable { note = "r1", text = T.text(12) }
    local b2 = m2:add_bar { id = "b1", type = "minor" }
    m2:add_syllable { bar = b2.id, text = T.text(1, { source = "*", sign = "*" }) }
    m2:add_note { id = "n2", text = "g'" }
    m2:add_syllable { note = "n2", text = T.text(2) }
    m2:finish()
    local s2 = assert(layout.score(m2, { width = 80, font = font, additional_notes = "parentheses", recite_note = rn }))[1]
    local rp2 = by_role(s2, "parenthesis")[2]
    local bar2 = by_role(s2, "bar")[1]
    T.check(bar2.x1 - (rp2.x + rp_box.right) >= d.recite_pad - 1e-6,
      rn .. " mid-line bar clears right parenthesis by recite_pad")

    -- multi-line parenthesized wide recitation ending with a bar on line 2
    local m3 = model.new()
    m3:add_note { id = "r1", text = "a'", role = "recite", ["function"] = "additional" }
    m3:add_syllable {
      note = "r1",
      text = T.text(30, { words = { { from = 0, to = 14, source = "first" }, { from = 15, to = 30, source = "second" } } }),
    }
    m3:add_bar { id = "b1", type = "finalis" }
    m3:finish()
    local s3 = assert(layout.score(m3, { width = 26, font = font, additional_notes = "parentheses", recite_note = rn }))
    T.equal(#s3, 2, rn .. " multi-line parenthesized recitation produces 2 lines")
    local rp3 = by_role(s3[2], "parenthesis")[2]
    local bar3 = by_role(s3[2], "bar")[1]
    T.check(bar3.x1 - (rp3.x + rp_box.right) >= d.recite_pad - 1e-6,
      rn .. " multi-line final bar clears right parenthesis by recite_pad")
  end
end

-- 6. Coexistence of treble_8 clef change + small epenthesis (two distinct op.scale values)
do
  local m = model.new()
  m:add_note { id = "n1", text = "g'" }
  m:set_clef("treble_8")
  m:add_note { id = "n2", text = "a'", ["function"] = "additional" }
  m:finish()
  local sys = assert(layout.score(m, {
    width = 60, font = font, additional_notes = "parentheses", additional_size = "small",
  }))[1]
  local scales = {}
  for _, op in ipairs(sys.ops) do
    if op.scale then scales[op.role] = op.scale end
  end
  T.check(scales["clef-change"] ~= nil and scales["note"] == 0.75 and scales["parenthesis"] == 0.75,
    "clef change and small epenthesis both carry scale")
  T.check(math.abs(scales["clef-change"] - scales["note"]) > 0.01,
    "treble_8 clef change and small epenthesis have distinct scales")
end
