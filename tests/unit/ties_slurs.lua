-- Unit tests for Phase 3 Part 3: ties (with accidental carry-over) and measured slurs.
local T = ...
local pitch = require("utqueant.pitch")
local keys = require("utqueant.keys")
local model = require("utqueant.model")
local layout = require("utqueant.layout")
local slur = require("utqueant.slur")
local smufl = require("utqueant.smufl")
local json = require("utqueant.json")

-- Synthetic SMuFL font with realistic Bravura-like bboxes, anchors, and tie/slur defaults.
local function make_font(extra_defaults)
  local defs = {
    staffLineThickness = 0.13, legerLineThickness = 0.16, legerLineExtension = 0.4,
    stemThickness = 0.12, beamThickness = 0.5, beamSpacing = 0.25,
    thinBarlineThickness = 0.16, thickBarlineThickness = 0.5,
    slurEndpointThickness = 0.1, slurMidpointThickness = 0.22,
    barlineSeparation = 0.4, thinThickBarlineSeparation = 0.4, repeatBarlineDotSeparation = 0.16,
  }
  for k, v in pairs(extra_defaults or {}) do defs[k] = v end
  return smufl.from_metadata(json.encode {
    fontName = "TestTieSlur", fontVersion = 1,
    engravingDefaults = defs,
    glyphBBoxes = {
      gClef = { bBoxSW = { 0, -2.6 }, bBoxNE = { 2.7, 4.4 } },
      gClef8vb = { bBoxSW = { 0, -3.5 }, bBoxNE = { 2.7, 4.4 } },
      gClefChange = { bBoxSW = { 0.1, -1.8 }, bBoxNE = { 1.8, 2.8 } },
      fClef = { bBoxSW = { -0.02, -2.5 }, bBoxNE = { 2.7, 1 } },
      fClefChange = { bBoxSW = { -0.06, -1.6 }, bBoxNE = { 1.8, 0.7 } },
      cClef = { bBoxSW = { 0, -2 }, bBoxNE = { 2.8, 2 } },
      cClefChange = { bBoxSW = { 0, -1.3 }, bBoxNE = { 2, 1.3 } },
      noteheadWhole = { bBoxSW = { 0, -0.5 }, bBoxNE = { 1.688, 0.5 } },
      noteheadHalf = { bBoxSW = { 0, -0.5 }, bBoxNE = { 1.18, 0.5 } },
      noteheadBlack = { bBoxSW = { 0, -0.5 }, bBoxNE = { 1.18, 0.5 } },
      noteheadDoubleWhole = { bBoxSW = { 0, -0.62 }, bBoxNE = { 2.4, 0.62 } },
      noteheadDoubleWholeSquare = { bBoxSW = { 0, -0.76 }, bBoxNE = { 1.66, 0.79 } },
      noteheadParenthesisLeft = { bBoxSW = { 0, -0.724 }, bBoxNE = { 0.436, 0.724 } },
      noteheadParenthesisRight = { bBoxSW = { -0.144, -0.724 }, bBoxNE = { 0.292, 0.724 } },
      augmentationDot = { bBoxSW = { 0, -0.2 }, bBoxNE = { 0.4, 0.2 } },
      restWhole = { bBoxSW = { 0, -0.54 }, bBoxNE = { 1.128, 0.036 } },
      restHalf = { bBoxSW = { 0, -0.008 }, bBoxNE = { 1.128, 0.568 } },
      restQuarter = { bBoxSW = { 0.004, -1.5 }, bBoxNE = { 1.08, 1.492 } },
      rest8th = { bBoxSW = { 0, -1.004 }, bBoxNE = { 0.988, 0.696 } },
      rest16th = { bBoxSW = { 0, -2.0 }, bBoxNE = { 1.28, 0.716 } },
      rest32nd = { bBoxSW = { 0, -2.0 }, bBoxNE = { 1.452, 1.704 } },
      rest64th = { bBoxSW = { 0, -3.012 }, bBoxNE = { 1.692, 1.72 } },
      flag8thUp = { bBoxSW = { 0, -3.24 }, bBoxNE = { 1.056, 0.036 } },
      flag8thDown = { bBoxSW = { 0, -0.056 }, bBoxNE = { 1.224, 3.232 } },
      flag16thUp = { bBoxSW = { 0, -3.252 }, bBoxNE = { 1.116, 0.008 } },
      flag16thDown = { bBoxSW = { 0, -0.036 }, bBoxNE = { 1.164, 3.248 } },
      flag32ndUp = { bBoxSW = { 0, -3.248 }, bBoxNE = { 1.044, 0.596 } },
      flag32ndDown = { bBoxSW = { 0, -0.688 }, bBoxNE = { 1.092, 3.248 } },
      flag64thUp = { bBoxSW = { 0, -3.248 }, bBoxNE = { 1.044, 1.388 } },
      flag64thDown = { bBoxSW = { 0, -1.504 }, bBoxNE = { 1.092, 3.248 } },
      timeSig0 = { bBoxSW = { 0.08, -1.0 }, bBoxNE = { 1.8, 1.0 } },
      timeSig1 = { bBoxSW = { 0.08, -1.0 }, bBoxNE = { 1.256, 1.0 } },
      timeSig2 = { bBoxSW = { 0.08, -1.028 }, bBoxNE = { 1.704, 1.016 } },
      timeSig3 = { bBoxSW = { 0.08, -1.004 }, bBoxNE = { 1.604, 0.996 } },
      timeSig4 = { bBoxSW = { 0.08, -1.0 }, bBoxNE = { 1.8, 1.004 } },
      timeSig5 = { bBoxSW = { 0.08, -1.004 }, bBoxNE = { 1.532, 0.984 } },
      timeSig6 = { bBoxSW = { 0.08, -0.996 }, bBoxNE = { 1.656, 1.004 } },
      timeSig7 = { bBoxSW = { 0.08, -1.0 }, bBoxNE = { 1.684, 0.996 } },
      timeSig8 = { bBoxSW = { 0.08, -1.036 }, bBoxNE = { 1.664, 1.036 } },
      timeSig9 = { bBoxSW = { 0.08, -0.996 }, bBoxNE = { 1.656, 1.004 } },
      timeSigCommon = { bBoxSW = { 0.02, -0.996 }, bBoxNE = { 1.696, 1.004 } },
      timeSigCutCommon = { bBoxSW = { 0, -1.436 }, bBoxNE = { 1.672, 1.444 } },
      accidentalSharp = { bBoxSW = { 0, -1.4 }, bBoxNE = { 1, 1.4 } },
      accidentalFlat = { bBoxSW = { 0, -0.7 }, bBoxNE = { 0.9, 1.75 } },
      accidentalDoubleSharp = { bBoxSW = { 0, -0.5 }, bBoxNE = { 1.0, 0.5 } },
      accidentalDoubleFlat = { bBoxSW = { 0, -0.7 }, bBoxNE = { 1.6, 1.75 } },
      accidentalNatural = { bBoxSW = { 0, -1.35 }, bBoxNE = { 0.7, 1.35 } },
      repeatDot = { bBoxSW = { 0, -0.2 }, bBoxNE = { 0.4, 0.2 } },
      breathMarkComma = { bBoxSW = { 0, 0 }, bBoxNE = { 0.6, 1 } },
    },
    glyphsWithAnchors = {
      noteheadHalf = { stemUpSE = { 1.18, 0.168 }, stemDownNW = { 0, -0.168 } },
      noteheadBlack = { stemUpSE = { 1.18, 0.168 }, stemDownNW = { 0, -0.168 } },
      flag8thUp = { stemUpNW = { 0, -0.04 } },
      flag8thDown = { stemDownSW = { 0, 0.132 } },
      flag16thUp = { stemUpNW = { 0, -0.088 } },
      flag16thDown = { stemDownSW = { 0, 0.128 } },
      flag32ndUp = { stemUpNW = { 0, 0.376 } },
      flag32ndDown = { stemDownSW = { 0, -0.448 } },
      flag64thUp = { stemUpNW = { 0, 1.172 } },
      flag64thDown = { stemDownSW = { 0, -1.244 } },
    },
  })
end

local font = make_font()

-- ===========================================================================
-- 1. SMuFL tieEndpointThickness and tieMidpointThickness + fallbacks
-- ===========================================================================
do
  T.near(font.defaults.tieEndpointThickness, 0.1, 1e-9, "tieEndpointThickness fallback is 0.1")
  T.near(font.defaults.tieMidpointThickness, 0.22, 1e-9, "tieMidpointThickness fallback is 0.22")
  local leland_like = make_font { tieEndpointThickness = 0.05, tieMidpointThickness = 0.21 }
  T.near(leland_like.defaults.tieEndpointThickness, 0.05, 1e-9, "tieEndpointThickness read from metadata")
  T.near(leland_like.defaults.tieMidpointThickness, 0.21, 1e-9, "tieMidpointThickness read from metadata")
end

-- ===========================================================================
-- 2. Pitch parsing for '~', '(', ')'
-- ===========================================================================
do
  local n = pitch.parse("g'4.~")
  T.check(n and n.tie and n.dots == 1 and tostring(n.duration) == "3/8", "parse g'4.~")
  local n2 = pitch.parse("fis'2(~")
  T.check(n2 and n2.tie and n2.slur_markers and n2.slur_markers[1] == "(", "parse fis'2(~")
  local n3 = pitch.parse("g'4~)")
  T.check(n3 and n3.tie and n3.slur_markers and n3.slur_markers[1] == ")", "parse g'4~)")
  local list = pitch.parse_list("g'4~ g'~ g'2")
  T.check(list and #list == 3 and list[1].tie and list[2].tie and not list[3].tie
    and tostring(list[2].duration) == "1/4", "parse_list carries duration across ~ without leaking tie")
  local slist = pitch.parse_list("g'8( a' b'4)")
  T.check(slist and #slist == 3 and slist[1].slur_markers[1] == "(" and not slist[2].slur_markers
    and slist[3].slur_markers[1] == ")" and tostring(slist[2].duration) == "1/8", "parse_list slur markers")
  local dup, dup_msg = pitch.parse("g'4~~")
  T.check(not dup and dup_msg:find("duplicate tie", 1, true), "reject duplicate ~~")
  local bad_ord = pitch.parse("g'~4")
  T.check(not bad_ord, "reject ~ before duration")
end

-- ===========================================================================
-- 3. Tie model validation (including render=false checks) and describe()
-- ===========================================================================
do
  -- Valid tie chain with ~ and tie=above/below/true + describe()
  local s = model.new { mode = "measured" }
  s:set_meter("4/4")
  s:add_note { id = "n1", text = "g'2~" }
  s:add_note { id = "n2", text = "g'2", tie = "above" }
  s:add_note { id = "n3", text = "g'2", tie = "below" }
  s:add_note { id = "n4", text = "g'2" }
  T.check(s:finish(), "tie chain finishes cleanly: " .. tostring(s.errors[1] and s.errors[1].message))
  local desc = s:describe()
  T.equal(#desc.ties, 3, "describe() exposes 3 ties")
  T.equal(desc.ties[1].from .. "->" .. desc.ties[1].to .. ":" .. desc.ties[1].side, "n1->n2:auto", "tie 1 metadata")
  T.equal(desc.ties[2].from .. "->" .. desc.ties[2].to .. ":" .. desc.ties[2].side, "n2->n3:above", "tie 2 metadata")
  T.equal(desc.ties[3].from .. "->" .. desc.ties[3].to .. ":" .. desc.ties[3].side, "n3->n4:below", "tie 3 metadata")
  local ev_by_id = {}
  for _, ev in ipairs(desc.voices[1].events) do ev_by_id[ev.id] = ev end
  T.equal(ev_by_id.n1.tie_to, "n2", "n1.tie_to == n2")
  T.equal(ev_by_id.n2.tie_from, "n1", "n2.tie_from == n1")
  T.equal(ev_by_id.n2.tie_to, "n3", "n2.tie_to == n3")
  T.equal(ev_by_id.n4.tie_from, "n3", "n4.tie_from == n3")
  T.check(ev_by_id.n4.tie_to == nil, "n4.tie_to is nil")

  -- Negative tie validation cases
  local function expect_fail(label, mode, fn, pattern)
    local sc = model.new { mode = mode }
    fn(sc)
    local ok = sc:finish()
    local msg = sc.errors[1] and sc.errors[1].message or "(no error)"
    T.check(not ok and msg:find(pattern, 1, true), ("%s: expected '%s', got '%s'"):format(label, pattern, msg))
  end

  expect_fail("tie ~ in mode=free", "free", function(sc)
    sc:add_note { text = "g'~" }
    sc:add_note { text = "g'" }
  end, "mode=measured")
  expect_fail("tie=true in mode=free", "free", function(sc)
    sc:add_note { text = "g'", tie = "true" }
    sc:add_note { text = "g'" }
  end, "mode=measured")
  expect_fail("tie ~ on rest", "measured", function(sc)
    sc:add_note { text = "r4~" }
    sc:add_note { text = "g'4" }
  end, "rest cannot be tied")
  expect_fail("tie=true on rest", "measured", function(sc)
    sc:add_note { text = "r4", tie = "true" }
  end, "rest cannot have tie=true")
  expect_fail("tie on reciting note", "measured", function(sc)
    sc:add_note { text = "g'4~", role = "recite" }
    sc:add_note { text = "g'4" }
  end, "reciting note cannot be tied")
  expect_fail("tie= on bar shorthand", "measured", function(sc)
    sc:add_note { text = "g'4" }
    sc:add_shorthand { notes = "single", tie = "true", text = T.text(1) }
  end, "tie= is for notes")
  expect_fail("tie at end of voice", "measured", function(sc)
    sc:add_note { id = "end1", text = "g'4~" }
  end, "no following note")
  expect_fail("tie followed by rest", "measured", function(sc)
    sc:add_note { id = "t1", text = "g'4~" }
    sc:add_note { id = "r1", text = "r4" }
  end, "cannot connect to the rest")
  expect_fail("tie pitch step mismatch", "measured", function(sc)
    sc:add_note { text = "g'4~" }
    sc:add_note { text = "a'4" }
  end, "different pitches")
  expect_fail("tie pitch alteration mismatch", "measured", function(sc)
    sc:add_note { text = "fis'4~" }
    sc:add_note { text = "f'4" }
  end, "different pitches")
  expect_fail("tie octave mismatch", "measured", function(sc)
    sc:add_note { text = "g'4~" }
    sc:add_note { text = "g''4" }
  end, "different pitches")
  expect_fail("invalid tie= value", "measured", function(sc)
    sc:add_note { text = "g'4", tie = "up" }
    sc:add_note { text = "g'4" }
  end, "invalid tie='up'")
  expect_fail("conflicting ~ and tie=false", "measured", function(sc)
    sc:add_note { text = "g'4~", tie = "false" }
    sc:add_note { text = "g'4" }
  end, "conflicting tie syntax")
  expect_fail("multi-note \\syl with tie=above and no ~", "measured", function(sc)
    sc:add_shorthand { notes = "g'4 g'4", tie = "above", text = T.text(1) }
  end, "applies to a single note")
end

-- ===========================================================================
-- 4. Explicit slurs and melisma slur validation
-- ===========================================================================
do
  local function expect_fail(label, mode, fn, pattern)
    local sc = model.new { mode = mode }
    fn(sc)
    local ok = sc:finish()
    local msg = sc.errors[1] and sc.errors[1].message or "(no error)"
    T.check(not ok and msg:find(pattern, 1, true), ("%s: expected '%s', got '%s'"):format(label, pattern, msg))
  end

  -- Valid linked \utqslur and shorthand () slurs + describe()
  local s = model.new { mode = "measured" }
  s:add_note { id = "a", text = "g'4(" }
  s:add_note { id = "b", text = "a'4" }
  s:add_note { id = "c", text = "b'4)" }
  s:add_note { id = "d", text = "c''4" }
  s:add_slur { id = "sl1", from = "c", to = "d", side = "below" }
  T.check(s:finish(), "explicit slurs finish cleanly")
  local desc = s:describe()
  T.equal(#desc.slurs, 2, "describe() exposes 2 explicit slurs")
  T.equal(desc.slurs[1].from .. "->" .. desc.slurs[1].to .. ":" .. desc.slurs[1].side, "a->c:auto", "shorthand slur")
  T.equal(desc.slurs[2].id .. ":" .. desc.slurs[2].from .. "->" .. desc.slurs[2].to .. ":" .. desc.slurs[2].side, "sl1:c->d:below", "linked slur")

  -- Elided phrasing g'4( a'4)( b'4) works cleanly
  local se = model.new { mode = "measured" }
  se:add_note { id = "e1", text = "g'4(" }
  se:add_note { id = "e2", text = "a'4)(" }
  se:add_note { id = "e3", text = "b'4)" }
  T.check(se:finish() and #se.slurs == 2, "elided phrasing )( creates two slurs")

  -- Negative slur validation cases
  expect_fail("shorthand ( in mode=free", "free", function(sc)
    sc:add_note { text = "g'(" }
    sc:add_note { text = "a')" }
  end, "mode=measured")
  expect_fail("\\utqslur in mode=free", "free", function(sc)
    sc:add_note { id = "n1", text = "g'" }
    sc:add_note { id = "n2", text = "a'" }
    sc:add_slur { from = "n1", to = "n2" }
  end, "mode=measured")
  expect_fail("shorthand ( on rest", "measured", function(sc)
    sc:add_note { text = "r4(" }
    sc:add_note { text = "a'4)" }
  end, "rest cannot have a slur marker")
  expect_fail("unclosed (", "measured", function(sc)
    sc:add_note { id = "o1", text = "g'4(" }
    sc:add_note { text = "a'4" }
  end, "unclosed slur '('")
  expect_fail("unmatched )", "measured", function(sc)
    sc:add_note { text = "g'4)" }
  end, "unmatched slur ')'")
  expect_fail("nested (", "measured", function(sc)
    sc:add_note { text = "g'4(" }
    sc:add_note { text = "a'4(" }
    sc:add_note { text = "b'4)" }
  end, "nested slur '('")
  expect_fail("single-note g'4()", "measured", function(sc)
    sc:add_note { text = "g'4()" }
  end, "same note")
  expect_fail("missing from=", "measured", function(sc)
    sc:add_note { id = "n1", text = "g'4" }
    sc:add_slur { to = "n1" }
  end, "needs from=")
  expect_fail("missing to=", "measured", function(sc)
    sc:add_note { id = "n1", text = "g'4" }
    sc:add_slur { from = "n1" }
  end, "needs to=")
  expect_fail("from= points to bar", "measured", function(sc)
    sc:add_note { id = "n1", text = "g'4" }
    sc:add_bar { id = "b1", type = "single" }
    sc:add_note { id = "n2", text = "a'4" }
    sc:add_slur { from = "b1", to = "n2" }
  end, "is a bar, not a note")
  expect_fail("to= points to rest", "measured", function(sc)
    sc:add_note { id = "n1", text = "g'4" }
    sc:add_note { id = "r1", text = "r4" }
    sc:add_slur { from = "n1", to = "r1" }
  end, "cannot end on the rest")
  expect_fail("to= not strictly after from= (same)", "measured", function(sc)
    sc:add_note { id = "n1", text = "g'4" }
    sc:add_slur { from = "n1", to = "n1" }
  end, "must follow its start note")
  expect_fail("to= before from=", "measured", function(sc)
    sc:add_note { id = "n1", text = "g'4" }
    sc:add_note { id = "n2", text = "a'4" }
    sc:add_slur { from = "n2", to = "n1" }
  end, "must follow its start note")
  expect_fail("cross-voice slur", "measured", function(sc)
    sc:add_staff { id = "st" }
    sc:add_voice { id = "v1", staff = "st" }
    sc:add_note { id = "n1", text = "g'4" }
    sc:add_voice { id = "v2", staff = "st" }
    sc:add_note { id = "n2", text = "a'4" }
    sc:add_slur { from = "n1", to = "n2" }
  end, "crosses voices")
  expect_fail("invalid slur side=", "measured", function(sc)
    sc:add_note { id = "n1", text = "g'4" }
    sc:add_note { id = "n2", text = "a'4" }
    sc:add_slur { from = "n1", to = "n2", side = "left" }
  end, "unknown slur side")
end

-- ===========================================================================
-- 5. Accidental carry-over across ties (same line, barlines, breaks, key change)
-- ===========================================================================
do
  local function count_accs(sys)
    local out = {}
    for _, op in ipairs(sys.ops) do
      if op.role == "accidental" then out[#out + 1] = op end
    end
    return out
  end

  -- 5a. Same line across barline: fis'4~ | fis'4 fis'4 -> '#' on 1, none on 2, '#' on 3
  local s = model.new { mode = "measured" }
  s:set_meter("4/4")
  s:add_note { id = "n0", text = "c'2." }
  s:add_note { id = "n1", text = "fis'4~" }
  s:add_note { id = "n2", text = "fis'4" }
  s:add_note { id = "n3", text = "fis'4" }
  s:add_note { id = "n4", text = "g'2" }
  T.check(s:finish(), "same-line barline tie finishes")
  local sys = assert(layout.score(s, { width = 100, font = font }))
  T.equal(#sys, 1, "fits on 1 line")
  local accs = count_accs(sys[1])
  T.equal(#accs, 2, "same-line tie across barline: 2 sharps (bar 1 tied-from + bar 2 untied), omitted on tied-to")
  local note_x = {}
  for _, op in ipairs(sys[1].ops) do if op.role == "note" then note_x[op.id] = op.center end end
  T.check(accs[1].x < note_x.n1 and accs[2].x > note_x.n2 and accs[2].x < note_x.n3,
    "sharps sit before n1 and n3, not before n2")

  -- 5b. 3-note tie chain across barline + subsequent untied note
  local sc = model.new { mode = "measured" }
  sc:set_meter("4/4")
  sc:add_note { text = "c'2." }
  sc:add_note { id = "c1", text = "fis'4~" }
  sc:add_note { id = "c2", text = "fis'4~" }
  sc:add_note { id = "c3", text = "fis'4" }
  sc:add_note { id = "c4", text = "fis'2" }
  sc:finish()
  local sysc = assert(layout.score(sc, { width = 100, font = font }))
  T.equal(#count_accs(sysc[1]), 2, "chain across barline: sharp on c1 and untied c4 only")

  -- 5c. Forced line break across barline: reprints '#' on line 2 note 1 AND prints '#' on untied note 2
  local sb = model.new { mode = "measured" }
  sb:set_meter("4/4")
  sb:add_note { text = "c'2." }
  sb:add_note { id = "b1", text = "fis'4~" }
  sb:add_break {}
  sb:add_note { id = "b2", text = "fis'4" }
  sb:add_note { id = "b3", text = "fis'4" }
  sb:add_note { text = "g'2" }
  sb:finish()
  local sysb = assert(layout.score(sb, { width = 80, font = font }))
  T.equal(#sysb, 2, "forced break gives 2 systems")
  T.equal(#count_accs(sysb[1]), 1, "line 1 has sharp on b1")
  T.equal(#count_accs(sysb[2]), 2, "line 2 reprints sharp on tied b2 AND prints sharp on untied b3")
  -- Check line 2 reprinted sharp clears clef by exact 2.0 spaces
  local clef_r, acc1_l
  for _, op in ipairs(sysb[2].ops) do
    if op.role == "clef" then clef_r = op.x + font:box(op.name).right end
    if op.role == "accidental" and not acc1_l then acc1_l = op.x + font:box(op.name).left end
  end
  T.near(acc1_l - clef_r, 2.0, 1e-5, "reprinted accidental starts 2.0 spaces after clef on line 2")

  -- 5d. Forced MID-MEASURE line break (no barline): reprints '#' on line 2 note 1, omits on untied note 2
  local sm = model.new { mode = "measured" }
  sm:set_meter("4/4")
  sm:add_note { id = "m1", text = "fis'4~" }
  sm:add_break {}
  sm:add_note { id = "m2", text = "fis'4" }
  sm:add_note { id = "m3", text = "fis'4" }
  sm:add_note { text = "g'4" }
  sm:finish()
  local sysm = assert(layout.score(sm, { width = 80, font = font }))
  T.equal(#sysm, 2, "mid-measure forced break gives 2 systems")
  T.equal(#count_accs(sysm[1]), 1, "mid-measure line 1 prints sharp on m1")
  T.equal(#count_accs(sysm[2]), 1, "mid-measure line 2 reprints sharp on m2 and keeps measure scope (omits on m3)")

  -- 5e. Automatic line break at tight width with custos=true preserves line_right >= 1.0 and custos_gap >= 1.0
  local sa = model.new { mode = "measured" }
  sa:set_meter("4/4")
  sa:add_note { text = "c'2." }
  sa:add_note { id = "a1", text = "fis'4~" }
  sa:add_note { id = "a2", text = "fis'2" }
  sa:add_note { text = "g'2" }
  sa:add_note { text = "a'1" }
  sa:finish()
  local sysa = assert(layout.score(sa, { width = 22, font = font, custos = true }))
  T.check(#sysa >= 2, "auto break across barline tie at tight width")
  -- Find which system starts with a2 and verify reprinted accidental + custos accidental on previous line
  for i = 2, #sysa do
    local first_note
    for _, op in ipairs(sysa[i].ops) do
      if op.role == "note" then first_note = op; break end
    end
    if first_note and first_note.id == "a2" then
      local l2_accs = count_accs(sysa[i])
      T.check(#l2_accs >= 1, "auto-broken line starting with tied fis' reprints accidental")
      local prev_custos_acc = false
      for _, op in ipairs(sysa[i - 1].ops) do
        if op.role == "custos-accidental" then prev_custos_acc = true end
      end
      T.check(prev_custos_acc, "custos on preceding line shows accidental of tied note")
    end
  end

  -- 5f. Tie matching key signature across break does NOT reprint; natural cancelling key sig DOES reprint
  local sk = model.new { mode = "measured" }
  sk:set_key("2")
  sk:set_meter("4/4")
  sk:add_note { text = "d'2." }
  sk:add_note { text = "fis'4~" }
  sk:add_break {}
  sk:add_note { text = "fis'2." }
  sk:add_note { text = "f'4~" }
  sk:add_break {}
  sk:add_note { text = "f'1" }
  sk:finish()
  local sysk = assert(layout.score(sk, { width = 80, font = font }))
  T.equal(#sysk, 3, "3 systems for key-sig tie break check")
  T.equal(#count_accs(sysk[2]), 1, "line 2: no sharp reprinted on fis' (matches key=2); only natural on f'4~")
  T.equal(#count_accs(sysk[3]), 1, "line 3: natural reprinted on tied f'1 (differs from key=2)")
  T.equal(count_accs(sysk[3])[1].name, "accidentalNatural", "line 3 accidental is natural")

  -- 5g. Key change between tied notes: suppress if matches new key, print if differs
  local skc = model.new { mode = "measured" }
  skc:set_key("0")
  skc:set_meter("4/4")
  skc:add_note { text = "c'2." }
  skc:add_note { id = "k1", text = "fis'4~" }
  skc:set_key("2")
  skc:add_note { id = "k2", text = "fis'2." }
  skc:add_note { id = "k3", text = "fis'4~" }
  skc:set_key("0")
  skc:add_note { id = "k4", text = "fis'1" }
  skc:finish()
  local syskc = assert(layout.score(skc, { width = 120, font = font }))
  local kc_accs = count_accs(syskc[1])
  T.equal(#kc_accs, 2, "key change under tie: sharp on k1, suppressed on k2 (matches key=2), printed on k4 (differs from key=0)")
end

-- ===========================================================================
-- 6. Tie geometry: sides, dots, chains, line-break cuts, barlines
-- ===========================================================================
do
  local s = model.new { mode = "measured" }
  s:set_meter("4/4")
  s:add_note { id = "u1", text = "g'2~" }      -- stems up -> below
  s:add_note { id = "u2", text = "g'2" }
  s:add_note { id = "d1", text = "c''2~" }     -- stems down -> above
  s:add_note { id = "d2", text = "c''2" }
  s:add_note { id = "w1", text = "b'1~" }      -- whole y=0 >= 0 -> above
  s:add_note { id = "w2", text = "b'1" }
  s:add_note { id = "wl1", text = "g'1~" }     -- whole y=-1 < 0 -> below
  s:add_note { id = "wl2", text = "g'1" }
  s:add_note { id = "fa1", text = "g'2", tie = "above" } -- forced above on up-stem
  s:add_note { id = "fa2", text = "g'2" }
  s:add_note { id = "fb1", text = "c''2", tie = "below" } -- forced below on down-stem
  s:add_note { id = "fb2", text = "c''2" }
  s:finish()
  local sys = assert(layout.score(s, { width = 200, font = font }))[1]
  local ties = {}
  for _, op in ipairs(sys.ops) do
    if op.role == "tie" then ties[op.first] = op end
  end
  T.check(ties.u1 and ties.u1.below == true, "up-stem tie curves below")
  T.check(ties.d1 and not ties.d1.below, "down-stem tie curves above")
  T.check(ties.w1 and not ties.w1.below, "whole note y=0 tie curves above")
  T.check(ties.wl1 and ties.wl1.below == true, "whole note y<0 tie curves below")
  T.check(ties.fa1 and not ties.fa1.below, "explicit tie=above overrides automatic side")
  T.check(ties.fb1 and ties.fb1.below == true, "explicit tie=below overrides automatic side")

  -- Opposing stems (beamed up-stem b'8 tied to down-stem b'4) -> above
  local sopp = model.new { mode = "measured" }
  sopp:set_meter("4/4")
  sopp:add_note { text = "c'8" }
  sopp:add_note { id = "op1", text = "b'8~" }  -- beamed with c'8 -> stem UP
  sopp:add_note { id = "op2", text = "b'4" }   -- standalone b'4 -> stem DOWN
  sopp:add_note { text = "g'2" }
  sopp:finish()
  local sys_opp = assert(layout.score(sopp, { width = 100, font = font }))[1]
  local opp_tie
  for _, op in ipairs(sys_opp.ops) do if op.role == "tie" then opp_tie = op end end
  T.check(opp_tie and not opp_tie.below, "opposing stems tie curves above")

  -- Tie split across line break has cut="right" on line 1, cut="left" on line 2, same side
  local ssplit = model.new { mode = "measured" }
  ssplit:set_meter("4/4")
  ssplit:add_note { text = "c'2." }
  ssplit:add_note { id = "sp1", text = "fis'4~" }
  ssplit:add_break {}
  ssplit:add_note { id = "sp2", text = "fis'1" }
  ssplit:finish()
  local sys_sp = assert(layout.score(ssplit, { width = 80, font = font }))
  local t1, t2
  for _, op in ipairs(sys_sp[1].ops) do if op.role == "tie" then t1 = op end end
  for _, op in ipairs(sys_sp[2].ops) do if op.role == "tie" then t2 = op end end
  T.check(t1 and t1.cut == "right" and t1.first == "sp1" and t1.last == "sp2", "line 1 outgoing cut='right'")
  T.check(t2 and t2.cut == "left" and t2.first == "sp1" and t2.last == "sp2", "line 2 incoming cut='left'")
  T.equal(t1.below, t2.below, "both halves of split tie share the same side")
  -- Incoming half-tie stops cleanly before the reprinted accidental on line 2
  local acc2
  for _, op in ipairs(sys_sp[2].ops) do if op.role == "accidental" then acc2 = op end end
  T.check(t2.x2 < acc2.x + font:box(acc2.name).left - 0.1, "incoming tie clears reprinted accidental horizontally")
end

-- ===========================================================================
-- 7. Measured slurs: automatic melismas, side rules, beam/tie clearance, breaks
-- ===========================================================================
do
  -- 7a. Automatic vocal melisma slur vs pure tie suppression vs explicit dedup vs tie+untied
  local s = model.new { mode = "measured" }
  s:set_meter("4/4")
  -- Syllable 1: 2 untied notes -> gets 1 auto melisma slur
  s:add_shorthand { notes = "g'8 a'8", text = T.text(1) }
  -- Syllable 2: pure tie chain -> NO duplicate melisma slur (only 1 tie)
  s:add_shorthand { notes = "a'4~ a'4", text = T.text(1) }
  -- Syllable 3: explicit slur covering same [first, last] -> NO duplicate melisma slur
  s:add_shorthand { notes = "g'8( a'8)", text = T.text(1) }
  -- Syllable 4: tie + untied note -> BOTH 1 tie AND 1 melisma slur clearing the tie!
  s:add_shorthand { notes = "g'4~ g'8 a'8", text = T.text(1) }
  s:finish()
  local sys = assert(layout.score(s, { width = 120, font = font }))[1]
  local ties, slurs, phrasing = {}, {}, 0
  for _, op in ipairs(sys.ops) do
    if op.role == "tie" then ties[#ties + 1] = op
    elseif op.role == "slur" then slurs[#slurs + 1] = op
    elseif op.role == "phrasing-slur" then phrasing = phrasing + 1 end
  end
  T.equal(phrasing, 0, "no phrasing slurs in measured mode")
  T.equal(#ties, 2, "2 ties (syl 2 and syl 4)")
  T.equal(#slurs, 3, "3 slurs (syl 1 auto, syl 3 explicit, syl 4 auto; none on pure-tie syl 2)")

  -- Verify syl 4's slur clears syl 4's tie (both are below -> slur sits strictly below tie!)
  local tie4, slur4 = ties[2], slurs[3]
  T.check(tie4.below and slur4.below, "both tie and melisma slur on up-stem syl 4 curve below")
  local t_hi, t_lo = slur.extent(tie4, tie4.x1, tie4.x2)
  local s_hi, s_lo = slur.extent(slur4, tie4.x1, tie4.x2)
  T.check(s_hi < t_lo - 0.05, ("melisma slur clears tie below: slur top %.2f < tie bottom %.2f"):format(s_hi, t_lo))
  local _ = t_hi

  -- neume-style=spacing and melisma-slur=none suppress automatic melisma slurs (but keep explicit slurs)
  local sys_sp = assert(layout.score(s, { width = 120, font = font, neume_style = "spacing" }))[1]
  local sp_slurs = 0
  for _, op in ipairs(sys_sp.ops) do if op.role == "slur" then sp_slurs = sp_slurs + 1 end end
  T.equal(sp_slurs, 1, "neume-style=spacing suppresses auto melisma slurs, keeps explicit slur")

  local sys_mn = assert(layout.score(s, { width = 120, font = font, melisma_slur = "none" }))[1]
  local mn_slurs = 0
  for _, op in ipairs(sys_mn.ops) do if op.role == "slur" then mn_slurs = mn_slurs + 1 end end
  T.equal(mn_slurs, 1, "melisma-slur=none suppresses auto melisma slurs, keeps explicit slur")

  -- 7b. Measured slur side selection & sloped beam clearance (forced side=above over up-stem beam!)
  local sb = model.new { mode = "measured" }
  sb:set_meter("4/4")
  sb:add_note { id = "b1", text = "e'8" }
  sb:add_note { id = "b2", text = "f'8" }
  sb:add_note { id = "b3", text = "g'8" }
  sb:add_note { id = "b4", text = "a'8" }
  sb:add_slur { id = "sb_up", from = "b1", to = "b4", side = "above" }
  sb:add_note { id = "m1", text = "g'4(" }  -- mixed stems: up + down -> above
  sb:add_note { id = "m2", text = "d''4)" }
  sb:finish()
  local sysb = assert(layout.score(sb, { width = 120, font = font }))[1]
  local beams, slur_by_id, mixed_slur = {}, {}, nil
  for _, op in ipairs(sysb.ops) do
    if op.role == "beam" then beams[#beams + 1] = op end
    if op.role == "slur" then
      if op.id then slur_by_id[op.id] = op else mixed_slur = op end
    end
  end
  T.check(slur_by_id.sb_up and not slur_by_id.sb_up.below, "explicit side=above over up-stem beam")
  T.check(mixed_slur and not mixed_slur.below, "mixed-stem slur curves above")
  -- Check slur clears every point along the sloped beam
  local bm = beams[1]
  local p = bm.points
  for s_i = 0, 10 do
    local t = s_i / 10
    local x = p[1] + t * (p[3] - p[1])
    local beam_top = math.max(p[2] + t * (p[4] - p[2]), p[8] + t * (p[6] - p[8]))
    local _, s_low = slur.extent(slur_by_id.sb_up, math.max(x - 0.05, p[1]), math.min(x + 0.05, p[3]))
    if s_low then
      T.check(s_low > beam_top + 0.05, ("slur clears sloped beam at t=%.1f: %.2f > %.2f"):format(t, s_low, beam_top))
    end
  end

  -- 7c. 3-line measured slur produces cut="right", cut="both", cut="left" on same side,
  -- resuming 0.8 spaces after clef on lines 2 & 3
  local s3 = model.new { mode = "measured" }
  s3:set_meter("4/4")
  s3:add_note { id = "x1", text = "g'2(" }
  s3:add_note { text = "a'2" }
  s3:add_break {}
  s3:add_note { text = "a'2" }
  s3:add_note { text = "g'2" }
  s3:add_break {}
  s3:add_note { text = "f'2" }
  s3:add_note { id = "x6", text = "g'2)" }
  s3:finish()
  local sys3 = assert(layout.score(s3, { width = 70, font = font }))
  T.equal(#sys3, 3, "3-line slur produces 3 systems")
  local c1, c2, c3
  for _, op in ipairs(sys3[1].ops) do if op.role == "slur" then c1 = op end end
  for _, op in ipairs(sys3[2].ops) do if op.role == "slur" then c2 = op end end
  for _, op in ipairs(sys3[3].ops) do if op.role == "slur" then c3 = op end end
  T.check(c1 and c1.cut == "right" and c1.below, "line 1 slur cut='right' below")
  T.check(c2 and c2.cut == "both" and c2.below, "line 2 slur cut='both' below")
  T.check(c3 and c3.cut == "left" and c3.below, "line 3 slur cut='left' below")
  -- Check line 2 and line 3 start 0.8 spaces after clef
  for li, curve in ipairs { c2, c3 } do
    local clef_r
    for _, op in ipairs(sys3[li + 1].ops) do
      if op.role == "clef" then clef_r = op.x + font:box(op.name).right end
    end
    local x_start = (curve.outer[1] + curve.inner[1]) / 2
    T.near(x_start - clef_r, 0.8, 0.02, "line " .. (li + 1) .. " cut slur starts 0.8 after clef")
  end

  -- 7d. Lyrics clear low slurs and ties by >= 0.4 spaces, and system bottom/top include curves
  local sl = model.new { mode = "measured" }
  sl:set_meter("4/4")
  sl:add_shorthand { notes = "c'4~ c'4", text = T.text(1.5, { height = 0.8, depth = 0.2 }) }
  sl:add_shorthand { notes = "d'4( c'4)", text = T.text(1.5, { height = 0.8, depth = 0.2 }) }
  sl:finish()
  local sysl = assert(layout.score(sl, { width = 100, font = font }))[1]
  local min_curve_y, max_lyric_top = math.huge, -math.huge
  for _, op in ipairs(sysl.ops) do
    if op.role == "tie" or op.role == "slur" then
      min_curve_y = math.min(min_curve_y, op.bottom)
      T.check(sysl.top >= op.top - 1e-6 and sysl.bottom <= op.bottom + 1e-6, "system bounds include curve")
    elseif op.role == "syllable" then
      max_lyric_top = math.max(max_lyric_top, op.y + op.text.height)
    end
  end
  T.check(min_curve_y - max_lyric_top >= 0.4 - 1e-6,
    ("lyrics clear low ties/slurs by >= 0.4 (got %.2f)"):format(min_curve_y - max_lyric_top))
end

-- ===========================================================================
-- 8. Review regressions (repeat+break_accidental, flagged ties, tight half-ties, net-no-op key)
-- ===========================================================================
do
  -- 8a. Tied note with break_accidental after repeat-start / repeat-both (single-line & broken)
  for _, case in ipairs {
    { "repeat-start", false, 100, 1, 1 },
    { "repeat-start", true,  50,  2, 2 },
    { "repeat-both",  true,  50,  2, 2 },
  } do
    local s = model.new { mode = "measured" }
    s:set_meter("4/4")
    s:add_note { text = "c'2." }
    s:add_note { id = "rp1", text = "fis'4~" }
    s:add_bar { type = case[1] }
    if case[2] then s:add_break {} end
    s:add_note { id = "rp2", text = "fis'1" }
    T.check(s:finish(), case[1] .. " tie finishes")
    local sys = assert(layout.score(s, { width = case[3], font = font }))
    T.equal(#sys, case[4], case[1] .. " (break=" .. tostring(case[2]) .. "): system count")
    local sharps = 0
    for _, line in ipairs(sys) do
      for _, op in ipairs(line.ops) do
        if op.role == "accidental" then sharps = sharps + 1 end
      end
    end
    T.equal(sharps, case[5], case[1] .. " (break=" .. tostring(case[2]) .. "): sharp count")
  end

  -- Repeat-both carrying a meter change AND a tied note with break_accidental
  do
    local s = model.new { mode = "measured" }
    s:set_meter("4/4")
    s:add_note { text = "c'2." }
    s:add_note { text = "fis'4~" }
    s:set_meter("3/4")
    s:add_bar { type = "repeat-both" }
    s:add_break {}
    s:add_note { text = "fis'2." }
    s:finish()
    local sys = assert(layout.score(s, { width = 50, font = font }))
    T.equal(#sys, 2, "repeat-both + meter change + tied accidental breaks cleanly")
    local l2_accs = 0
    for _, op in ipairs(sys[2].ops) do if op.role == "accidental" then l2_accs = l2_accs + 1 end end
    T.equal(l2_accs, 1, "reprinted sharp present on line 2 after opening repeat-start + meter")
  end

  -- 8b. Tie curving above an un-beamed up-stem flagged note clears flag8thUp
  for _, case in ipairs {
    { "syncopated auto opposing", function(sc)
      sc:set_meter("4/4")
      sc:add_note { text = "c'4." }
      sc:add_note { id = "f1", text = "a'8~" }
      sc:add_note { id = "f2", text = "a'8" }
      sc:add_note { text = "f''8" }
      sc:add_note { text = "g'4" }
    end },
    { "explicit tie=above flagged", function(sc)
      sc:set_meter("4/4")
      sc:add_note { id = "f1", text = "g'8", beam = "none", tie = "above" }
      sc:add_note { id = "f2", text = "g'8", beam = "none" }
      sc:add_note { text = "g'2." }
    end },
  } do
    local s = model.new { mode = "measured" }
    case[2](s)
    s:finish()
    local sys = assert(layout.score(s, { width = 60, font = font }))[1]
    local flag_op, tie_op
    for _, op in ipairs(sys.ops) do
      if op.role == "flag" and op.note == "f1" then flag_op = op end
      if op.role == "tie" and op.first == "f1" then tie_op = op end
    end
    T.check(flag_op and tie_op and not tie_op.below, case[1] .. ": flag and tie-above present")
    local fbox = font:box(flag_op.name)
    local flag_x2 = flag_op.x + fbox.right
    T.check(tie_op.x1 >= flag_x2 + 0.08,
      ("%s: tie x1 (%.2f) clears flag8thUp x2 (%.2f)"):format(case[1], tie_op.x1, flag_x2))
  end

  -- 8c. Tight line outgoing half-tie clears augmentation dot AND courtesy bass clef
  do
    local sd = model.new { mode = "measured" }
    sd:set_meter("4/4")
    sd:add_note { text = "c'4" }
    sd:add_note { text = "d'4" }
    sd:add_note { text = "e'8" }
    sd:add_note { id = "bd1", text = "b'4.~" }
    sd:add_break {}
    sd:add_note { id = "bd2", text = "b'1" }
    sd:finish()
    local sysd = assert(layout.score(sd, { width = 19.25, font = font }))
    local dot_op, tie_op
    for _, op in ipairs(sysd[1].ops) do
      if op.role == "dot" and op.note == "bd1" then dot_op = op end
      if op.role == "tie" and op.first == "bd1" then tie_op = op end
    end
    T.check(dot_op and tie_op and tie_op.cut == "right", "tight dotted outgoing tie present")
    local dbox = font:box("augmentationDot")
    local dot_x1, dot_x2 = dot_op.x + dbox.left, dot_op.x + dbox.right
    local dot_y2 = dot_op.y + dbox.top
    local hit_dot = false
    if tie_op.x1 < dot_x2 + 0.05 and tie_op.x2 > dot_x1 - 0.05 then
      local _, t_lo = slur.extent(tie_op, math.max(tie_op.x1, dot_x1), math.min(tie_op.x2, dot_x2))
      if t_lo and t_lo < dot_y2 + 0.05 then hit_dot = true end
    end
    T.check(not hit_dot, ("tight dotted outgoing tie [%.2f..%.2f] clears dot [%.2f..%.2f]"):format(tie_op.x1, tie_op.x2, dot_x1, dot_x2))
  end

  for _, w in ipairs { 20.75, 20.95 } do
    local sc = model.new { mode = "measured" }
    sc:set_meter("4/4")
    sc:add_note { text = "c'4" }
    sc:add_note { text = "d'4" }
    sc:add_note { text = "e'4" }
    sc:add_note { id = "dc1", text = "d''4~" }
    sc:set_clef("bass")
    sc:add_break {}
    sc:add_note { id = "dc2", text = "d''1" }
    sc:finish()
    local sysc = assert(layout.score(sc, { width = w, font = font }))
    local clef_op, tie_op
    for _, op in ipairs(sysc[1].ops) do
      if op.role == "clef-change" and op.courtesy then clef_op = op end
      if op.role == "tie" and op.first == "dc1" then tie_op = op end
    end
    T.check(clef_op and tie_op and tie_op.cut == "right", "tight courtesy clef + outgoing tie at width " .. w)
    local cbox = font:box(clef_op.name)
    local clef_x1 = clef_op.x + cbox.left * (clef_op.scale or 1)
    T.check(tie_op.x2 <= clef_x1 - 0.10,
      ("tight outgoing tie x2 (%.2f) clears courtesy bass clef x1 (%.2f) at width %.1f"):format(tie_op.x2, clef_x1, w))
  end

  -- 8d. Consecutive key changes with zero net change (\key{2} \key{0}) between tied notes
  do
    local sk = model.new { mode = "measured" }
    sk:set_meter("4/4")
    sk:add_note { text = "c'2." }
    sk:add_note { id = "nk1", text = "fis'4~" }
    sk:set_key("2")
    sk:set_key("0")
    sk:add_note { id = "nk2", text = "fis'1" }
    sk:finish()
    local sysk = assert(layout.score(sk, { width = 80, font = font }))[1]
    local kchanges, accs = 0, 0
    for _, op in ipairs(sysk.ops) do
      if op.role == "key-change" then kchanges = kchanges + 1 end
      if op.role == "accidental" then accs = accs + 1 end
    end
    T.equal(kchanges, 0, "net-no-op key changes emit 0 key-change signs")
    T.equal(accs, 1, "net-no-op key changes between tied notes emit no spurious accidental on nk2")
  end
end
