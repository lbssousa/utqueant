-- Unit tests for Phase 3 Part 2: automatic and manual beaming (lua/utqueant/beam.lua).
local T = ...
local beam = require("utqueant.beam")
local model = require("utqueant.model")
local layout = require("utqueant.layout")
local smufl = require("utqueant.smufl")
local json = require("utqueant.json")

-- Synthetic SMuFL font with Bravura-like metrics including beamThickness / beamSpacing.
local bfont = smufl.from_metadata(json.encode {
  fontName = "TestBeam", fontVersion = 1,
  engravingDefaults = {
    staffLineThickness = 0.13, legerLineThickness = 0.16, legerLineExtension = 0.4,
    stemThickness = 0.12, beamThickness = 0.5, beamSpacing = 0.25,
    thinBarlineThickness = 0.16, thickBarlineThickness = 0.5,
    barlineSeparation = 0.4, thinThickBarlineSeparation = 0.4, repeatBarlineDotSeparation = 0.16,
  },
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
    accidentalFlat = { bBoxSW = { 0, -0.7 }, bBoxNE = { 0.9, 1.756 } },
    accidentalDoubleFlat = { bBoxSW = { 0, -0.7 }, bBoxNE = { 1.6, 1.756 } },
    accidentalDoubleSharp = { bBoxSW = { 0, -0.5 }, bBoxNE = { 1.0, 0.5 } },
    accidentalNatural = { bBoxSW = { 0, -1.35 }, bBoxNE = { 0.7, 1.35 } },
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

-- Helper: build a measured score, lay it out, and return primary beam group spans
-- as "n1-n4,n5-n8", plus full systems and beam/flag ops.
local function beam_summary(spec, opts)
  opts = opts or {}
  local s = model.new { mode = "measured" }
  if spec.meter then s:set_meter(spec.meter) end
  if spec.partial then s:set_partial(spec.partial) end
  local idx = 0
  for _, item in ipairs(spec.events) do
    if type(item) == "table" and item.kind == "bar" then
      s:add_bar { type = item.type or "single" }
    elseif type(item) == "table" and item.kind == "clef" then
      s:set_clef(item.clef)
    elseif type(item) == "table" and item.kind == "meter" then
      s:set_meter(item.meter)
    elseif type(item) == "table" and item.kind == "break" then
      s:add_break {}
    else
      idx = idx + 1
      local text = type(item) == "table" and item.text or item
      local beam_tag = type(item) == "table" and item.beam or nil
      local id = type(item) == "table" and item.id or ("n" .. idx)
      s:add_note { id = id, text = text, beam = beam_tag }
    end
  end
  assert(s:finish(), "score errors: " .. (s.errors[1] and s.errors[1].message or ""))
  local systems, err = layout.score(s, {
    width = opts.width or 200, font = bfont, auto_beam = opts.auto_beam,
  })
  assert(systems, tostring(err and err.message))
  local primaries, all_beams, flags, stems = {}, {}, {}, {}
  for sys_i, sys in ipairs(systems) do
    for _, op in ipairs(sys.ops) do
      if op.role == "beam" then
        all_beams[#all_beams + 1] = op
        if op.beam_level == 1 then
          primaries[#primaries + 1] = op.first .. "-" .. op.last
        end
      elseif op.role == "flag" then
        flags[#flags + 1] = op.note
      elseif op.role == "stem" then
        stems[op.note] = op
      end
    end
    local _ = sys_i
  end
  return table.concat(primaries, ","), {
    systems = systems, beams = all_beams, flags = flags, stems = stems, score = s,
  }
end

-- 1. SMuFL fallback defaults for beamThickness and beamSpacing
do
  local bare = smufl.from_metadata(json.encode {
    fontName = "Bare", fontVersion = 1, engravingDefaults = {}, glyphBBoxes = {},
  })
  T.near(bare.defaults.beamThickness, 0.5, 1e-9, "beamThickness fallback is 0.5")
  T.near(bare.defaults.beamSpacing, 0.25, 1e-9, "beamSpacing fallback is 0.25")
  local custom = smufl.from_metadata(json.encode {
    fontName = "Custom", fontVersion = 1,
    engravingDefaults = { beamThickness = 0.48, beamSpacing = 0.22 },
    glyphBBoxes = {},
  })
  T.near(custom.defaults.beamThickness, 0.48, 1e-9, "beamThickness read from engravingDefaults")
  T.near(custom.defaults.beamSpacing, 0.22, 1e-9, "beamSpacing read from engravingDefaults")
end

-- 2. Validation of beam= and auto_beam (including model-only / render=false)
do
  local s = model.new { mode = "measured", auto_beam = "yes" }
  T.check(#s.errors == 1 and s.errors[1].message:find("auto-beam must be true or false", 1, true),
    "invalid auto_beam rejected in model.new")

  s = model.new { mode = "measured" }
  s:add_note { text = "g'8" }
  s:finish()
  local res, err = layout.score(s, { width = 50, font = bfont, auto_beam = "maybe" })
  T.check(not res and err.message:find("auto-beam must be true or false", 1, true),
    "invalid auto_beam rejected in layout.score")

  -- beam= in mode=free
  s = model.new { mode = "free" }
  s:add_note { text = "g'", beam = "g1" }
  T.check(#s.errors == 1 and s.errors[1].message:find("mode=measured", 1, true),
    "beam= rejected in mode=free")

  -- beam= on rest
  s = model.new { mode = "measured" }
  s:add_note { text = "r8", beam = "g1" }
  T.check(#s.errors == 1 and s.errors[1].message:find("rest cannot have beam=", 1, true),
    "beam= rejected on rest")

  s = model.new { mode = "measured" }
  s:add_note { text = "r8", beam = "none" }
  T.check(#s.errors == 1 and s.errors[1].message:find("rest cannot have beam=none", 1, true),
    "beam=none rejected on rest")

  -- beam= on reciting note
  s = model.new { mode = "measured" }
  s:add_note { text = "g'8", role = "recite", beam = "g1" }
  T.check(#s.errors == 1 and s.errors[1].message:find("reciting note cannot have beam=", 1, true),
    "beam= rejected on reciting note")

  -- beam= on whole, half, quarter notes (head < 8)
  for _, dur in ipairs { "g'1", "g'2", "g'4", "g'4." } do
    s = model.new { mode = "measured" }
    s:add_note { text = dur, beam = "g1" }
    T.check(#s.errors == 1 and s.errors[1].message:find("only eighth notes and shorter", 1, true),
      "beam= rejected on " .. dur)
  end

  -- whitespace-only or space-containing beam=
  for _, bad in ipairs { "   ", "a b" } do
    s = model.new { mode = "measured" }
    s:add_note { text = "g'8", beam = bad }
    T.check(#s.errors == 1 and s.errors[1].message:find("invalid beam=", 1, true),
      "invalid beam='" .. bad .. "' rejected")
  end

  -- beam= on \syl bar
  s = model.new { mode = "measured" }
  s:add_shorthand { notes = "single", beam = "g1", text = T.text(1) }
  T.check(#s.errors == 1 and s.errors[1].message:find("beam= is for notes", 1, true),
    "beam= rejected on shorthand bar")

  -- Valid beam= exposed in Score:describe()
  s = model.new { mode = "measured" }
  s:add_note { id = "a", text = "g'8", beam = "b1" }
  s:add_note { id = "b", text = "a'8", beam = "b1" }
  s:add_note { id = "c", text = "b'16", beam = "none" }
  T.check(s:finish(), "valid beam= values accepted")
  local evs = s:describe().voices[1].events
  T.equal(evs[1].beam, "b1", "describe() exposes manual beam name")
  T.equal(evs[3].beam, "none", "describe() exposes beam=none")
end

-- 3. Automatic grouping across meters
do
  local function rep(tok, count)
    local out = {}
    for i = 1, count do out[i] = tok end
    return out
  end

  -- 4/4 and C: pure 8ths beam across half-bar [0, 1/2) and [1/2, 1), never crossing 1/2
  for _, m in ipairs { "4/4", "C" } do
    local g, d = beam_summary { meter = m, events = rep("g'8", 8) }
    T.equal(g, "n1-n4,n5-n8", m .. ": 8 pure eighths group 4+4")
    T.equal(#d.flags, 0, m .. ": 0 flags on beamed eighths")
  end

  -- 4/4 with 16ths in half-bar -> splits into quarter-note beats in that half-bar only
  do
    local g = beam_summary {
      meter = "4/4",
      events = { "g'8", "a'8", "b'8", "c''8", "g'8", "a'16", "b'16", "c''8", "d''8" },
    }
    T.equal(g, "n1-n4,n5-n7,n8-n9", "4/4: pure 8ths in first half (4), 16ths split second half (beat 3 + beat 4)")
    local g2 = beam_summary {
      meter = "4/4",
      events = { "g'8", "a'16", "b'16", "c''8", "d''8", "g'8", "a'8", "b'8", "c''8" },
    }
    T.equal(g2, "n1-n3,n4-n5,n6-n9", "4/4: 16ths in first half (beat 1 + beat 2), pure 8ths in second half (4), never crossing 1/2")
  end

  -- 2/4: pure 8ths across full measure; any 16th splits by quarter beat
  T.equal(beam_summary { meter = "2/4", events = rep("g'8", 4) }, "n1-n4", "2/4: 4 pure eighths across full measure")
  T.equal(beam_summary { meter = "2/4", events = { "g'8", "a'8", "b'16", "c''16", "d''8" } },
    "n1-n2,n3-n5", "2/4: presence of 16th splits into quarter beats")

  -- 3/4 vs 6/8 distinction
  T.equal(beam_summary { meter = "3/4", events = rep("g'8", 6) }, "n1-n2,n3-n4,n5-n6", "3/4: 6 eighths group 2+2+2")
  T.equal(beam_summary { meter = "6/8", events = rep("g'8", 6) }, "n1-n3,n4-n6", "6/8: 6 eighths group 3+3")

  -- 2/2 and C|: group by half-note beat (1/2)
  for _, m in ipairs { "2/2", "C|" } do
    T.equal(beam_summary { meter = m, events = rep("g'8", 8) }, "n1-n4,n5-n8", m .. ": 8 eighths group 4+4")
  end
  -- 2/2 with 8 sixteenths in first half-bar: 1 primary beam of 8, secondary beams broken 4+4 at 1/4
  do
    local g, d = beam_summary { meter = "2/2", events = { "g'16", "a'16", "b'16", "c''16", "d''16", "c''16", "b'16", "a'16", "g'2" } }
    T.equal(g, "n1-n8", "2/2: 8 sixteenths share one primary beam")
    local sec = {}
    for _, op in ipairs(d.beams) do
      if op.beam_level == 2 then sec[#sec + 1] = op.first .. "-" .. op.last end
    end
    T.equal(table.concat(sec, ","), "n1-n4,n5-n8", "2/2: secondary 16th beam breaks at quarter beat (1/4)")
  end

  -- 2/8, 3/8, 4/8
  T.equal(beam_summary { meter = "2/8", events = rep("g'8", 2) }, "n1-n2", "2/8: full measure")
  T.equal(beam_summary { meter = "3/8", events = rep("g'8", 3) }, "n1-n3", "3/8: full measure")
  T.equal(beam_summary { meter = "4/8", events = rep("g'8", 4) }, "n1-n2,n3-n4", "4/8: half-measure 2+2")

  -- Compound meters: 9/8, 12/8, 6/16, 9/16, 12/16, 6/4
  T.equal(beam_summary { meter = "9/8", events = rep("g'8", 9) }, "n1-n3,n4-n6,n7-n9", "9/8: 3+3+3")
  T.equal(beam_summary { meter = "12/8", events = rep("g'8", 12) }, "n1-n3,n4-n6,n7-n9,n10-n12", "12/8: 3+3+3+3")
  do
    local g, d = beam_summary { meter = "6/16", events = rep("g'16", 6) }
    T.equal(g, "n1-n3,n4-n6", "6/16: 3+3 primary beams")
    local sec = {}
    for _, op in ipairs(d.beams) do
      if op.beam_level == 2 then sec[#sec + 1] = op.first .. "-" .. op.last end
    end
    T.equal(table.concat(sec, ","), "n1-n3,n4-n6", "6/16: level 2 stays connected across each 3/16 beat")
  end
  T.equal(beam_summary { meter = "9/16", events = rep("g'16", 9) }, "n1-n3,n4-n6,n7-n9", "9/16: 3+3+3")
  T.equal(beam_summary { meter = "12/16", events = rep("g'16", 12) }, "n1-n3,n4-n6,n7-n9,n10-n12", "12/16: 3+3+3+3")
  T.equal(beam_summary { meter = "6/4", events = rep("g'8", 12) }, "n1-n6,n7-n12", "6/4: dotted-half beat 6+6")

  -- 6/8 with 6 sixteenths in one beat: 1 primary [1..6], 3 secondary [1..2],[3..4],[5..6]
  do
    local g, d = beam_summary { meter = "6/8", events = { "g'16", "a'16", "b'16", "c''16", "b'16", "a'16", "g'4." } }
    T.equal(g, "n1-n6", "6/8: 6 sixteenths share one 3/8 primary beam")
    local sec = {}
    for _, op in ipairs(d.beams) do
      if op.beam_level == 2 then sec[#sec + 1] = op.first .. "-" .. op.last end
    end
    T.equal(table.concat(sec, ","), "n1-n2,n3-n4,n5-n6", "6/8: secondary 16th beam breaks at 1/8 subdivisions")
  end

  -- Other simple / asymmetric meters: 3/2, 5/4, 5/8, 7/8, 7/4 fallback
  T.equal(beam_summary { meter = "3/2", events = rep("g'8", 12) }, "n1-n4,n5-n8,n9-n12", "3/2: 4+4+4")
  T.equal(beam_summary { meter = "5/4", events = rep("g'8", 10) }, "n1-n2,n3-n4,n5-n6,n7-n8,n9-n10", "5/4: five 1/4 beats")
  T.equal(beam_summary { meter = "5/8", events = rep("g'8", 5) }, "n1-n3,n4-n5", "5/8: 3+2")
  T.equal(beam_summary { meter = "7/8", events = rep("g'8", 7) }, "n1-n3,n4-n5,n6-n7", "7/8: 3+2+2")
  T.equal(beam_summary { meter = "7/4", events = { "g'8", "a'8", "b'8", "c''8", "d''4", "e''4", "f''4", "g''2" } },
    "n1-n2,n3-n4", "7/4 fallback: quarter-note beats")
end

-- 4. Pickups (\partial) aligned to [M - P, M)
do
  -- 4/4 with 3/8 pickup ([5/8, 1)): 3 pure eighths beam together
  local g, d = beam_summary {
    meter = "4/4", partial = "4.",
    events = { "g'8", "a'8", "b'8", "c''1" },
  }
  T.equal(g, "n1-n3", "4/4 partial 4.: 3 pure eighths in [5/8, 1) beam together")
  T.equal(#d.flags, 0, "4/4 partial 4.: no flags")

  -- 4/4 with 3/8 pickup containing 16ths: [5/8, 3/4) singleton flag + [3/4, 1) beamed
  g, d = beam_summary {
    meter = "4/4", partial = "4.",
    events = { "g'8", "a'16", "b'16", "c''8", "d''1" },
  }
  T.equal(g, "n2-n4", "4/4 partial 4. with 16ths: beat 3.5 singleton + beat 4 beamed")
  T.equal(table.concat(d.flags, ","), "n1", "4/4 partial 4. with 16ths: first 8th gets flag")

  -- 4/4 with 3/4 pickup ([2/8, 1)): 6 eighths split across middle of bar (1/2) -> 2 + 4
  g = beam_summary {
    meter = "4/4", partial = "2.",
    events = { "g'8", "a'8", "b'8", "c''8", "d''8", "e''8", "c''1" },
  }
  T.equal(g, "n1-n2,n3-n6", "4/4 partial 2.: never beams across half-bar 1/2 (2 + 4)")

  -- 6/8 with 4/8 pickup ([2/8, 6/8)): 1 singleton at 2/8 + 3 beamed on [3/8, 6/8)
  g, d = beam_summary {
    meter = "6/8", partial = "2",
    events = { "g'8", "a'8", "b'8", "c''8", "d''2." },
  }
  T.equal(g, "n2-n4", "6/8 partial 2: 2/8 singleton + [3/8, 6/8) beamed")
  T.equal(table.concat(d.flags, ","), "n1", "6/8 partial 2: first 8th flagged")
end

-- 5. Meterless measured music (corpus piece 08 pattern)
do
  local g, d = beam_summary {
    events = {
      "g'4", "a'8", "b'8", "a'2",
      { kind = "bar", type = "single" },
      "g'4.", "a'8", "b'4", "a'4",
    },
  }
  T.equal(g, "n2-n3", "meterless: a'8 b'8 in [1/4, 1/2) beam together")
  T.equal(table.concat(d.flags, ","), "n6", "meterless: isolated a'8 in bar 2 gets a flag")

  g = beam_summary { events = { "g'8", "a'8", "b'8", "c''8" } }
  T.equal(g, "n1-n2,n3-n4", "meterless: quarter-note windows group 4 eighths as 2+2")
end

-- 6. Boundaries: barlines, rests, clef changes, meter changes, and line breaks
do
  -- Explicit barline, rest, clef change, meter change
  local g, d = beam_summary {
    events = {
      "g'8", { kind = "bar", type = "single" }, "a'8",
      "r8", "b'8",
      { kind = "clef", clef = "bass" }, "a8",
      { kind = "meter", meter = "4/4" }, "g8", "a8",
    },
  }
  T.equal(g, "n6-n7", "beams never cross barline, rest, clef change, or meter change")
  T.equal(table.concat(d.flags, ","), "n1,n2,n4,n5", "isolated notes before/after breaks get flags")

  -- Forced line break splitting a 4-eighth group into 3 + 1 (singleton gets flag!)
  g, d = beam_summary {
    meter = "4/4",
    events = { "g'8", "a'8", "b'8", { kind = "break" }, "c''8", "d''2" },
  }
  T.equal(#d.systems, 2, "forced break produces 2 systems")
  T.equal(g, "n1-n3", "line break splits 4-note beam into 3 beamed + 1 flagged")
  T.equal(table.concat(d.flags, ","), "n4", "singleton created by line break gets a normal flag")

  -- Forced line break splitting 4-eighth group into 2 + 2
  g, d = beam_summary {
    meter = "4/4",
    events = { "g'8", "a'8", { kind = "break" }, "b'8", "c''8", "d''2" },
  }
  T.equal(g, "n1-n2,n3-n4", "line break splits 4-note beam into 2 + 2 independent beams")
  T.equal(#d.flags, 0, "neither 2-note half has flags")

  -- Forced line break leaving 1 + 3 (leading singleton on line 1 gets flag!)
  g, d = beam_summary {
    meter = "4/4",
    events = { "g'8", { kind = "break" }, "a'8", "b'8", "c''8", "d''2" },
  }
  T.equal(g, "n2-n4", "line break 1+3 leaves trailing 3 beamed")
  T.equal(table.concat(d.flags, ","), "n1", "leading singleton on line 1 gets normal flag")

  -- Automatic line break splitting a single measure too wide for the line
  local evs = {}
  for i = 1, 16 do evs[i] = "g'16" end
  g, d = beam_summary({ meter = "4/4", events = evs }, { width = 22 })
  T.check(#d.systems >= 2, "narrow width forces automatic mid-measure break")
  for _, sys in ipairs(d.systems) do
    for _, op in ipairs(sys.ops) do
      if op.role == "beam" then
        T.check(op.x1 >= 0 and op.x2 <= sys.width + 1e-6, "every beam stays within its system margins")
      end
    end
  end
end

-- 7. Manual beaming: auto-beam=false, beam=none, beam=<name>, \syl[beam=...]
do
  -- auto-beam=false disables automatic beaming
  local g, d = beam_summary({ meter = "4/4", events = { "g'8", "a'8", "b'8", "c''8", "d''2" } }, { auto_beam = false })
  T.equal(g, "", "auto-beam=false produces no automatic beams")
  T.equal(table.concat(d.flags, ","), "n1,n2,n3,n4", "auto-beam=false flags every eighth")

  -- auto-beam=false + manual beam=<name>
  g, d = beam_summary({
    meter = "4/4",
    events = {
      "g'8", { text = "a'8", beam = "m1" }, { text = "b'8", beam = "m1" }, { text = "c''8", beam = "m1" },
      "d''2",
    },
  }, { auto_beam = false })
  T.equal(g, "n2-n4", "manual beam=m1 works when auto-beam=false")
  T.equal(table.concat(d.flags, ","), "n1", "unmarked note remains flagged when auto-beam=false")

  -- beam=none breaks surrounding automatic beam
  g, d = beam_summary {
    meter = "4/4",
    events = { "g'8", { text = "a'8", beam = "none" }, "b'8", "c''8", "d''2" },
  }
  T.equal(g, "n3-n4", "beam=none breaks 4-note auto beam into flag, flag, beam(2)")
  T.equal(table.concat(d.flags, ","), "n1,n2", "beam=none and isolated neighbour both flagged")

  -- manual beam crossing beat/half-bar boundary in 4/4, and adjacent distinct names
  g, d = beam_summary {
    meter = "4/4",
    events = {
      "g'4",
      { text = "a'8", beam = "cross" }, { text = "b'8", beam = "cross" },
      { text = "c''8", beam = "cross" }, { text = "d''8", beam = "other" },
      { text = "e''8", beam = "other" }, "f''8",
    },
  }
  T.equal(g, "n2-n4,n5-n6", "manual beams cross beat/half-bar boundaries and separate distinct names")
  T.equal(table.concat(d.flags, ","), "n7", "remaining isolated auto note gets flag")

  -- manual beam never crosses barline, rest, or clef change
  g, d = beam_summary {
    events = {
      { text = "g'8", beam = "x" }, { kind = "bar", type = "single" }, { text = "a'8", beam = "x" },
      "r8", { text = "b'8", beam = "x" }, { kind = "clef", clef = "bass" }, { text = "a8", beam = "x" },
    },
  }
  T.equal(g, "", "manual beam never crosses bar, rest, or clef change")
  T.equal(table.concat(d.flags, ","), "n1,n2,n4,n5", "manual singletons across breaks get flags")

  -- \syl[beam=...] shorthand applies beam to all notes of the syllable
  local s = model.new { mode = "measured" }
  s:set_meter("4/4")
  s:add_shorthand { notes = "g'8 a'8", beam = "none", text = T.text(1) }
  s:add_shorthand { notes = "b'8 c''8", beam = "s1", text = T.text(1) }
  s:add_note { text = "d''2" }
  T.check(s:finish(), "shorthand with beam= finishes cleanly")
  local sys = assert(layout.score(s, { width = 100, font = bfont, auto_beam = false }))[1]
  local nb, nf = 0, 0
  for _, op in ipairs(sys.ops) do
    if op.role == "beam" then nb = nb + 1 elseif op.role == "flag" then nf = nf + 1 end
  end
  T.equal(nb, 1, "shorthand beam=s1 beams syllable notes under auto-beam=false")
  T.equal(nf, 2, "shorthand beam=none flags both syllable notes")
end

-- 8. Group stem direction rules
do
  T.equal(beam.group_direction { -1, -0.5 }, 1, "both below y=0 -> up")
  T.equal(beam.group_direction { 0.5, 1 }, -1, "both above y=0 -> down")
  T.equal(beam.group_direction { -1.5, 1.0 }, 1, "further below (-1.5 vs +1.0) -> up")
  T.equal(beam.group_direction { -1.0, 1.5 }, -1, "further above (+1.5 vs -1.0) -> down")
  T.equal(beam.group_direction { -0.5, -0.5, 0.5 }, 1, "distance tie broken by majority below -> up")
  T.equal(beam.group_direction { -0.5, 0.5, 0.5 }, -1, "distance tie broken by majority above -> down")
  T.equal(beam.group_direction { -0.5, 0.5 }, -1, "exact tie -> down")
  T.equal(beam.group_direction { 0, 0 }, -1, "all on middle line y=0 -> down")
end

-- 9. Slope, concavity, cap, min stem lengths (L=1..4), centre-line reach, no overshoot
do
  -- Same outer pitches -> strictly horizontal
  local _, d1 = beam_summary { meter = "4/4", events = { "g'8", "a'8", "b'8", "g'8", "g'2" } }
  T.near(d1.beams[1].slope, 0, 1e-9, "equal outer pitches -> slope 0")

  -- Concave up-stem (inner peak strictly higher than both outer notes) -> slope 0
  local _, d2 = beam_summary { meter = "4/4", events = { "e'8", "a'8", "f'8", "r8", "g'2" } }
  T.near(d2.beams[1].slope, 0, 1e-9, "concave up-stem group -> slope 0")

  -- Concave down-stem (inner valley strictly lower than both outer notes) -> slope 0
  local _, d3 = beam_summary { meter = "4/4", events = { "e''8", "b'8", "d''8", "r8", "g'2" } }
  T.near(d3.beams[1].slope, 0, 1e-9, "concave down-stem group -> slope 0")

  -- Ascending -> positive slope; descending -> negative slope
  local _, da = beam_summary { meter = "4/4", events = { "d'8", "e'8", "f'8", "g'8", "a'2" } }
  local _, dd = beam_summary { meter = "4/4", events = { "g''8", "f''8", "e''8", "d''8", "c''2" } }
  T.check(da.beams[1].slope > 0, "ascending group has positive slope")
  T.check(dd.beams[1].slope < 0, "descending group has negative slope")

  -- Wide 2-octave leap -> slope capped at <= 0.25 and total vertical rise <= 1.5
  local _, dl = beam_summary { meter = "4/4", events = { "c'8", "c'''8", "r4", "g'2" } }
  local b = dl.beams[1]
  T.check(math.abs(b.slope) <= 0.25 + 1e-9, ("slope cap <= 0.25 (got %.4f)"):format(b.slope))
  T.check(math.abs(b.points[4] - b.points[2]) <= 1.5 + 0.25 * 0.12 + 1e-6, "total vertical rise capped")

  -- Min stem lengths & bare stem clearance for L = 1, 2, 3, 4
  local bt, bs = bfont.defaults.beamThickness, bfont.defaults.beamSpacing
  for _, spec in ipairs {
    { dur = "8",  L = 1, min_req = 2.50 },
    { dur = "16", L = 2, min_req = 3.25 },
    { dur = "32", L = 3, min_req = 4.00 },
    { dur = "64", L = 4, min_req = 4.75 },
  } do
    local _, dm = beam_summary {
      meter = "4/4",
      events = { "e'" .. spec.dur, "g'" .. spec.dur, "b'" .. spec.dur, "a'" .. spec.dur },
    }
    local pbeam = dm.beams[1]
    local dir = pbeam.direction == "up" and 1 or -1
    local sx1 = pbeam.points[1] + bfont.defaults.stemThickness / 2
    local y0 = pbeam.points[2] + pbeam.slope * (bfont.defaults.stemThickness / 2)
    -- Verify every note satisfies minimum stem length AND zero overshoot on both stem edges
    local ys = { -2, -1, 0, -0.5 }
    for i = 1, 4 do
      local st = dm.stems["n" .. i]
      local sx = (st.x1 + st.x2) / 2
      local yo = y0 + pbeam.slope * (sx - sx1)
      local len = dir * (yo - ys[i])
      T.check(len >= spec.min_req - 1e-6, ("L=%d note %d stem len %.3f >= %.2f"):format(spec.L, i, len, spec.min_req))
      local stack = bt + (spec.L - 1) * (bt + bs)
      local bare = len - stack - 0.5
      T.check(bare >= 1.5 - 1e-6, ("L=%d note %d bare stem %.3f >= 1.5"):format(spec.L, i, bare))
      -- No overshoot past slanted outer beam edge at either stem edge (st.x1 or st.x2)
      local yo_l = y0 + pbeam.slope * (st.x1 - sx1)
      local yo_r = y0 + pbeam.slope * (st.x2 - sx1)
      if dir == 1 then
        T.check(st.y2 <= math.min(yo_l, yo_r) + 1e-9, ("L=%d note %d up-stem no overshoot"):format(spec.L, i))
        T.check(st.y2 >= math.min(yo_l, yo_r) - bt, ("L=%d note %d up-stem reaches inside beam"):format(spec.L, i))
      else
        T.check(st.y1 >= math.max(yo_l, yo_r) - 1e-9, ("L=%d note %d down-stem no overshoot"):format(spec.L, i))
        T.check(st.y1 <= math.max(yo_l, yo_r) + bt, ("L=%d note %d down-stem reaches inside beam"):format(spec.L, i))
      end
    end
  end

  -- Centre-line reach for far-outside-staff groups (below and above)
  local _, dlo = beam_summary { meter = "4/4", events = { "c8", "d8", "r4", "g'2" } }
  T.equal(dlo.beams[1].direction, "up", "low ledger pair has up stems")
  T.check(dlo.beams[1].points[2] >= -1e-6 and dlo.beams[1].points[4] >= -1e-6,
    "low ledger beam outer edge reaches at least y=0")

  local _, dhi = beam_summary { meter = "4/4", events = { "e'''8", "d'''8", "r4", "g'2" } }
  T.equal(dhi.beams[1].direction, "down", "high ledger pair has down stems")
  T.check(dhi.beams[1].points[2] <= 1e-6 and dhi.beams[1].points[4] <= 1e-6,
    "high ledger beam outer edge reaches at most y=0")
end

-- 10. Secondary beams and fractional beamlets
do
  -- 8. + 16 -> level 2 left fractional beamlet
  local _, d1 = beam_summary { meter = "4/4", events = { "g'8.", "a'16", "b'4", "c''2" } }
  T.equal(#d1.beams, 2, "8.+16: 1 primary + 1 fractional beamlet")
  T.equal(d1.beams[2].beam_level, 2, "8.+16: beamlet is level 2")
  T.equal(d1.beams[2].fractional, "left", "8.+16: beamlet points left")
  T.check(d1.beams[2].x2 - d1.beams[2].x1 <= 1.0 + 1e-6, "8.+16: beamlet width <= 1.0")

  -- 16 + 8. -> level 2 right fractional beamlet
  local _, d2 = beam_summary { meter = "4/4", events = { "g'16", "a'8.", "b'4", "c''2" } }
  T.equal(#d2.beams, 2, "16+8.: 1 primary + 1 fractional beamlet")
  T.equal(d2.beams[2].fractional, "right", "16+8.: beamlet points right")

  -- 16 + 8 + 16 -> left note right beamlet, right note left beamlet
  local _, d3 = beam_summary { meter = "4/4", events = { "g'16", "a'8", "b'16", "c''4", "d''2" } }
  T.equal(#d3.beams, 3, "16+8+16: 1 primary + 2 beamlets")
  T.equal(d3.beams[2].fractional, "right", "16+8+16: first note beamlet points right")
  T.equal(d3.beams[3].fractional, "left", "16+8+16: last note beamlet points left")

  -- Interior fractional beamlets in 6/8: 8. 16 8 -> left; 8 16 8. -> right
  local _, di1 = beam_summary { meter = "6/8", events = { "g'8.", "a'16", "b'8", "c''4." } }
  T.equal(di1.beams[2].fractional, "left", "6/8 8.+16+8: interior 16th beamlet points left toward dotted 8th")
  local _, di2 = beam_summary { meter = "6/8", events = { "g'8", "a'16", "b'8.", "c''4." } }
  T.equal(di2.beams[2].fractional, "right", "6/8 8+16+8.: interior 16th beamlet points right toward dotted 8th")

  -- Opposing beamlets across a sub-beat break in 6/8: 8. 16 | 16 8. (n2 left, n3 right -> away from each other!)
  -- And test opposing toward same gap via tight width on 16 8 16: beamlets never touch/collide
  local _, dt = beam_summary({ meter = "4/4", events = { "g'16", "a'8", "b'16", "c''4", "d''2" } }, { width = 20 })
  T.check(dt.beams[2].x2 < dt.beams[3].x1, "beamlets in 16+8+16 never touch")

  -- 32nd notes: 8 + 16 + 32 + 32 -> level 1 (1..4), level 2 (2..4), level 3 (3..4)
  local _, d32 = beam_summary { meter = "4/4", events = { "g'8", "a'16", "b'32", "c''32", "d''4", "e''2" } }
  local by_lvl = {}
  for _, b in ipairs(d32.beams) do by_lvl[b.beam_level] = b.first .. "-" .. b.last end
  T.equal(by_lvl[1], "n1-n4", "8+16+32+32: level 1 spans n1-n4")
  T.equal(by_lvl[2], "n2-n4", "8+16+32+32: level 2 spans n2-n4")
  T.equal(by_lvl[3], "n3-n4", "8+16+32+32: level 3 spans n3-n4")
end

-- 11. Phantom flag overhang removed on beamed up-stem notes (and dots stay close to head)
do
  local s_beam = model.new { mode = "measured" }
  s_beam:set_meter("4/4")
  s_beam:add_note { id = "a", text = "g'8." }
  s_beam:add_note { id = "b", text = "a'16" }
  s_beam:add_note { text = "b'2." }
  s_beam:finish()
  local sys_b = assert(layout.score(s_beam, { width = 100, font = bfont, auto_beam = true }))[1]

  local s_flag = model.new { mode = "measured" }
  s_flag:set_meter("4/4")
  s_flag:add_note { id = "a", text = "g'8." }
  s_flag:add_note { id = "b", text = "a'16" }
  s_flag:add_note { text = "b'2." }
  s_flag:finish()
  local sys_f = assert(layout.score(s_flag, { width = 100, font = bfont, auto_beam = false }))[1]

  local function dot_offset(sys)
    local head_x, dot_x
    for _, op in ipairs(sys.ops) do
      if op.role == "note" and op.id == "a" then head_x = op.center end
      if op.role == "dot" and op.note == "a" then dot_x = op.x end
    end
    return dot_x - head_x
  end
  T.check(dot_offset(sys_b) < dot_offset(sys_f) - 0.1,
    "beamed up-stem dotted 8th keeps dot close to notehead without phantom flag shift")
end

-- 12. System extents, marks, and lyrics clear downward/upward beams
do
  local s = model.new { mode = "measured" }
  s:set_meter("4/4")
  s:add_note { id = "n1", text = "f''8" }
  s:add_note { id = "n2", text = "e''8" }
  s:add_note { id = "n3", text = "d''8" }
  s:add_note { id = "n4", text = "c''8" }
  s:add_note { id = "n5", text = "g'2" }
  s:add_bar { id = "b1", type = "final" }
  s:add_syllable { note = "n1", text = T.text(1.5, { height = 0.8, depth = 0.2 }) }
  s:add_syllable { note = "n2", text = T.text(1.5, { height = 0.8, depth = 0.2 }) }
  s:add_mark { bar = "b1", side = "below", text = T.text(2, { height = 0.8, depth = 0.2 }) }
  s:finish()
  local sys = assert(layout.score(s, { width = 60, font = bfont }))[1]
  local beam_bot, syl_top
  for _, op in ipairs(sys.ops) do
    if op.role == "beam" then beam_bot = math.min(beam_bot or math.huge, op.bottom) end
    if op.role == "syllable" then syl_top = math.max(syl_top or -math.huge, op.y + op.text.height) end
  end
  T.check(syl_top <= beam_bot - 0.7 + 1e-6, "lyrics sit at least lyric_gap below downward beam")
  T.check(sys.bottom < beam_bot, "system bottom includes downward beam and lyrics")
end

-- 13. Regression tests for review findings 1-5
do
  -- Finding 1: Sloped beams clear tall accidentals (Bravura & Leland flat/double-flat heights)
  local lfont = smufl.from_metadata(json.encode {
    fontName = "TestLeland", fontVersion = 1,
    engravingDefaults = {
      staffLineThickness = 0.11, legerLineThickness = 0.16, legerLineExtension = 0.4,
      stemThickness = 0.10, beamThickness = 0.5, beamSpacing = 0.25,
      thinBarlineThickness = 0.18, thickBarlineThickness = 0.55,
      barlineSeparation = 0.37, thinThickBarlineSeparation = 0.37, repeatBarlineDotSeparation = 0.37,
    },
    glyphBBoxes = {
      gClef = { bBoxSW = { 0, -2.6 }, bBoxNE = { 2.7, 4.4 } },
      noteheadBlack = { bBoxSW = { 0, -0.5 }, bBoxNE = { 1.212, 0.5 } },
      noteheadHalf = { bBoxSW = { 0, -0.5 }, bBoxNE = { 1.212, 0.5 } },
      augmentationDot = { bBoxSW = { 0, -0.2 }, bBoxNE = { 0.4, 0.2 } },
      restQuarter = { bBoxSW = { 0, -1.5 }, bBoxNE = { 1.08, 1.5 } },
      rest8th = { bBoxSW = { 0, -1.0 }, bBoxNE = { 1.0, 0.7 } },
      rest16th = { bBoxSW = { 0, -2.0 }, bBoxNE = { 1.28, 0.72 } },
      flag8thUp = { bBoxSW = { 0, -3.24 }, bBoxNE = { 1.056, 0.036 } },
      flag8thDown = { bBoxSW = { 0, -0.056 }, bBoxNE = { 1.224, 3.232 } },
      flag16thUp = { bBoxSW = { 0, -3.252 }, bBoxNE = { 1.116, 0.008 } },
      flag16thDown = { bBoxSW = { 0, -0.036 }, bBoxNE = { 1.164, 3.248 } },
      flag32ndUp = { bBoxSW = { 0, -3.248 }, bBoxNE = { 1.044, 0.596 } },
      flag32ndDown = { bBoxSW = { 0, -0.688 }, bBoxNE = { 1.092, 3.248 } },
      flag64thUp = { bBoxSW = { 0, -3.248 }, bBoxNE = { 1.044, 1.388 } },
      flag64thDown = { bBoxSW = { 0, -1.504 }, bBoxNE = { 1.092, 3.248 } },
      timeSig4 = { bBoxSW = { 0.08, -1.0 }, bBoxNE = { 1.8, 1.0 } },
      accidentalFlat = { bBoxSW = { 0, -0.71 }, bBoxNE = { 0.90, 1.812 } },
      accidentalDoubleFlat = { bBoxSW = { 0, -0.71 }, bBoxNE = { 1.65, 1.812 } },
      accidentalSharp = { bBoxSW = { 0, -1.42 }, bBoxNE = { 1.0, 1.42 } },
      accidentalNatural = { bBoxSW = { 0, -1.36 }, bBoxNE = { 0.72, 1.36 } },
    },
    glyphsWithAnchors = {
      noteheadBlack = { stemUpSE = { 1.212, 0.168 }, stemDownNW = { 0, -0.168 } },
      noteheadHalf = { stemUpSE = { 1.212, 0.168 }, stemDownNW = { 0, -0.168 } },
    },
  })

  local acc_cases = {
    { "c'16", "f'16", "bes'16", "c''16", "r4", "g'2" },
    { "c'8", "bes'8", "r4", "g'2" },
    { "d'8", "ces''8", "r4", "g'2" },
    { "d'8", "beses'8", "r4", "g'2" },
    { "c'64", "e'64", "g'64", "bes'64", "r8.", "r4", "g'2" },
    { "g''16", "d''16", "ais'16", "g'16", "r4", "g'2" },
  }
  for _, font_pair in ipairs { { "Bravura-like", bfont }, { "Leland-like", lfont } } do
    local fname, fobj = font_pair[1], font_pair[2]
    for ci, evs in ipairs(acc_cases) do
      local s = model.new { mode = "measured" }
      s:set_meter("4/4")
      for _, tok in ipairs(evs) do s:add_note { text = tok } end
      T.check(s:finish(), fname .. " acc case " .. ci .. " finishes")
      local sys = assert(layout.score(s, { width = 80, font = fobj }))[1]
      local accs, beams = {}, {}
      for _, op in ipairs(sys.ops) do
        if op.role == "accidental" then
          local ab = fobj:box(op.name)
          accs[#accs + 1] = { x1 = op.x + ab.left, x2 = op.x + ab.right, y1 = op.y + ab.bottom, y2 = op.y + ab.top }
        elseif op.role == "beam" then
          beams[#beams + 1] = op
        end
      end
      T.check(#accs >= 1 and #beams >= 1, fname .. " acc case " .. ci .. " has accidental and beam")
      for _, b in ipairs(beams) do
        local p = b.points -- x1,yo1, x2,yo2, x2,yi2, x1,yi1
        local dx = p[3] - p[1]
        for _, a in ipairs(accs) do
          local ox1, ox2 = math.max(a.x1, p[1]), math.min(a.x2, p[3])
          if ox2 > ox1 + 1e-9 then
            for _, x in ipairs { ox1, ox2 } do
              local t = (x - p[1]) / dx
              local yo = p[2] + t * (p[4] - p[2])
              local yi = p[8] + t * (p[6] - p[8])
              local b_lo, b_hi = math.min(yo, yi), math.max(yo, yi)
              if b.direction == "up" then
                T.check(b_lo >= a.y2 + 0.24,
                  ("%s acc case %d lvl %d: up beam bottom (%.3f) clears accidental top (%.3f) by >= 0.24"):format(fname, ci, b.beam_level, b_lo, a.y2))
              else
                T.check(b_hi <= a.y1 - 0.24,
                  ("%s acc case %d lvl %d: down beam top (%.3f) clears accidental bottom (%.3f) by >= 0.24"):format(fname, ci, b.beam_level, b_hi, a.y1))
              end
            end
          end
        end
      end
    end
  end

  -- Finding 2: Compound meters with den=4 (6/4) keep 4 sixteenths connected at level 2
  -- across 1/4, and 6/8 keeps 4 thirty-seconds connected at level 3 across 1/8.
  do
    local g, d = beam_summary {
      meter = "6/4",
      events = { "g'16", "a'16", "b'16", "c''16", "d''8", "c''8", "b'4", "a'2." },
    }
    T.equal(g, "n1-n6", "6/4: primary beam spans [0, 3/4) (n1-n6)")
    local sec = {}
    for _, op in ipairs(d.beams) do
      if op.beam_level == 2 then sec[#sec + 1] = op.first .. "-" .. op.last end
    end
    T.equal(table.concat(sec, ","), "n1-n4", "6/4: four 16ths in one 1/4 subdivision stay connected at level 2")

    local _, d2 = beam_summary {
      meter = "6/4",
      events = { "g'16", "a'16", "b'16", "c''16", "d''16", "c''16", "b'16", "a'16", "g'4", "a'2." },
    }
    local sec2 = {}
    for _, op in ipairs(d2.beams) do
      if op.beam_level == 2 then sec2[#sec2 + 1] = op.first .. "-" .. op.last end
    end
    T.equal(table.concat(sec2, ","), "n1-n4,n5-n8", "6/4: eight 16ths break 4+4 at 1/4")

    local _, d3 = beam_summary {
      meter = "6/8",
      events = { "g'32", "a'32", "b'32", "c''32", "d''8", "e''8", "f''4." },
    }
    local l3 = {}
    for _, op in ipairs(d3.beams) do
      if op.beam_level == 3 then l3[#l3 + 1] = op.first .. "-" .. op.last end
    end
    T.equal(table.concat(l3, ","), "n1-n4", "6/8: four 32nds in one 1/8 subdivision stay connected at level 3")
  end

  -- Finding 3: Forced and automatic line-break singletons preserve line_right >= 1.0 and custos_gap >= 1.0
  do
    local function max_music_x2(sys)
      local mx = 0
      for _, op in ipairs(sys.ops) do
        if op.role == "note" or op.role == "flag" or op.role == "dot" or op.role == "accidental" then
          local b = bfont:box(op.name)
          mx = math.max(mx, op.x + b.right)
        elseif op.role == "stem" then
          mx = math.max(mx, op.x2)
        end
      end
      return mx
    end

    -- Forced \scorebreak on g'8. \scorebreak a'16 b'2.
    local s = model.new { mode = "measured" }
    s:set_meter("4/4")
    s:add_note { id = "n1", text = "g'8." }
    s:add_break {}
    s:add_note { id = "n2", text = "a'16" }
    s:add_note { id = "n3", text = "b'2." }
    T.check(s:finish(), "forced-break singleton score finishes")

    -- At width 10.8 (too narrow for flagged g'8. + line_right = 1.0), must return overflow error
    local res_tight = layout.score(s, { width = 10.8, font = bfont })
    T.check(res_tight == nil, "forced-break flagged singleton refuses width 10.8 instead of violating line_right")

    -- At width 12.0 (fits), right margin >= 1.0
    local sys_ok = assert(layout.score(s, { width = 12.0, font = bfont }))
    T.check(sys_ok[1].width - max_music_x2(sys_ok[1]) >= 1.0 - 1e-6,
      "forced-break flagged singleton keeps line_right >= 1.0")

    -- With custos=true: at width 12.1 (too narrow for flagged g'8. + 1.0 + custos + 0.5), must refuse;
    -- at width 14.0 (fits), custos_gap >= 1.0
    local res_ctight = layout.score(s, { width = 12.1, font = bfont, custos = true })
    T.check(res_ctight == nil, "forced-break flagged singleton with custos refuses width 12.1")
    local sys_c = assert(layout.score(s, { width = 14.0, font = bfont, custos = true }))
    local custos_x1
    for _, op in ipairs(sys_c[1].ops) do if op.role == "custos" then custos_x1 = op.x end end
    T.check(custos_x1 and custos_x1 - max_music_x2(sys_c[1]) >= 1.0 - 1e-6,
      "forced-break flagged singleton with custos keeps custos_gap >= 1.0")

    -- Automatic mid-measure break on g'4 g'8. a'16 g'8. a'16 b'4 at tight widths (including 14.1)
    local sa = model.new { mode = "measured" }
    sa:set_meter("4/4")
    for _, tok in ipairs { "g'4", "g'8.", "a'16", "g'8.", "a'16", "b'4" } do sa:add_note { text = tok } end
    T.check(sa:finish(), "auto mid-measure break score finishes")
    for _, w in ipairs { 13.5, 14.1, 15.0, 16.0 } do
      for _, use_custos in ipairs { false, true } do
        local systems = layout.score(sa, { width = w, font = bfont, custos = use_custos })
        if systems then
          for li, sys in ipairs(systems) do
            local mx = max_music_x2(sys)
            local cx1
            for _, op in ipairs(sys.ops) do if op.role == "custos" then cx1 = op.x end end
            if cx1 then
              T.check(cx1 - mx >= 1.0 - 1e-6,
                ("auto-break w=%.1f custos line %d: gap %.3f >= 1.0"):format(w, li, cx1 - mx))
            else
              T.check(sys.width - mx >= 1.0 - 1e-6,
                ("auto-break w=%.1f line %d: right margin %.3f >= 1.0"):format(w, li, sys.width - mx))
            end
          end
        end
      end
    end
  end

  -- Finding 4: Manual 2-note 16th/32nd beam across sub-beat boundary connects secondary beams
  do
    local g, d = beam_summary {
      meter = "4/4",
      events = { "g'8.", { text = "a'16", beam = "m1" }, { text = "b'16", beam = "m1" }, "c''8.", "r2" },
    }
    T.equal(g, "n2-n3", "manual 2-note 16th across beat: primary spans n2-n3")
    local l2 = {}
    for _, op in ipairs(d.beams) do
      if op.beam_level == 2 then l2[#l2 + 1] = op.first .. "-" .. op.last .. (op.fractional or "") end
    end
    T.equal(table.concat(l2, ","), "n2-n3", "manual 2-note 16th across beat: full level-2 beam, no opposing stubs")

    local _, d32 = beam_summary {
      meter = "4/4",
      events = { "g'8.", { text = "a'32", beam = "m2" }, { text = "b'32", beam = "m2" }, "c''4.", "r4", "r8" },
    }
    local lvls = {}
    for _, op in ipairs(d32.beams) do
      lvls[op.beam_level] = (lvls[op.beam_level] or "") .. op.first .. "-" .. op.last .. (op.fractional or "")
    end
    T.equal(lvls[1] .. "|" .. lvls[2] .. "|" .. lvls[3], "n2-n3|n2-n3|n2-n3",
      "manual 2-note 32nd across beat: all 3 beam levels stay connected")

    -- Manual 8-note 16th beam across beats 1 & 2 still breaks secondary cleanly 4+4
    local ev8 = {}
    for i = 1, 8 do ev8[i] = { text = "g'16", beam = "m8" } end
    ev8[9] = "g'2"
    local _, d8 = beam_summary { meter = "4/4", events = ev8 }
    local s8 = {}
    for _, op in ipairs(d8.beams) do
      if op.beam_level == 2 then s8[#s8 + 1] = op.first .. "-" .. op.last end
    end
    T.equal(table.concat(s8, ","), "n1-n4,n5-n8", "manual 8-sixteenth beam still breaks level 2 cleanly 4+4 at 1/4")
  end

  -- Finding 5: Interior fractional beamlet in 16 + 16. + 32 + 16 points left toward 16.
  do
    local _, d1 = beam_summary {
      meter = "4/4",
      events = { "g'16", "a'16.", "b'32", "c''16", "r4", "g'2" },
    }
    local frac3
    for _, op in ipairs(d1.beams) do
      if op.beam_level == 3 then frac3 = op.fractional end
    end
    T.equal(frac3, "left", "16 + 16. + 32 + 16: 32nd beamlet points left toward dotted 16th")

    local _, d2 = beam_summary {
      meter = "4/4",
      events = { "g'16", "a'32", "b'16.", "c''16", "r4", "g'2" },
    }
    local frac3r
    for _, op in ipairs(d2.beams) do
      if op.beam_level == 3 then frac3r = op.fractional end
    end
    T.equal(frac3r, "right", "16 + 32 + 16. + 16: 32nd beamlet points right toward dotted 16th")
  end
end

