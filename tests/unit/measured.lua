-- Unit tests for Phase 3 Part 1: measured music foundation (single voice, one staff).
local T = ...
local meter = require("utqueant.meter")
local keys = require("utqueant.keys")
local model = require("utqueant.model")
local layout = require("utqueant.layout")
local smufl = require("utqueant.smufl")
local json = require("utqueant.json")
local pitch = require("utqueant.pitch")

-- Synthetic SMuFL font with realistic Bravura-like bboxes and stem/flag anchors.
local mfont = smufl.from_metadata(json.encode {
  fontName = "TestMeasured", fontVersion = 1,
  engravingDefaults = {
    staffLineThickness = 0.13, legerLineThickness = 0.16, legerLineExtension = 0.4,
    stemThickness = 0.12,
    thinBarlineThickness = 0.16, thickBarlineThickness = 0.5,
    barlineSeparation = 0.4, thinThickBarlineSeparation = 0.4, repeatBarlineDotSeparation = 0.16,
  },
  glyphBBoxes = {
    brace = { bBoxSW = { 0, 0 }, bBoxNE = { 0.25, 4 } },
    bracketTop = { bBoxSW = { 0, 0 }, bBoxNE = { 1.9, 1.2 } },
    bracketBottom = { bBoxSW = { 0, -1.2 }, bBoxNE = { 1.9, 0 } },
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
    tuplet3 = { bBoxSW = { 0, -0.04 }, bBoxNE = { 1.1, 1.5 } },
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

-- 1. Meter parsing and validation
for _, case in ipairs {
  { "4/4", 4, 4, nil, "1/1", "4/4" },
  { " 3/4 ", 3, 4, nil, "3/4", "3/4" },
  { "6/8", 6, 8, nil, "3/4", "6/8" },
  { "12/8", 12, 8, nil, "3/2", "12/8" },
  { "1/1", 1, 1, nil, "1/1", "1/1" },
  { "99/64", 99, 64, nil, "99/64", "99/64" },
  { "5/16", 5, 16, nil, "5/16", "5/16" },
  { "7/32", 7, 32, nil, "7/32", "7/32" },
  { "2/2", 2, 2, nil, "1/1", "2/2" },
  { "C", 4, 4, "common", "1/1", "C" },
  { " C| ", 2, 2, "cut", "1/1", "C|" },
} do
  local parsed, msg = meter.parse(case[1])
  if T.check(parsed, ("meter '%s' accepted: %s"):format(case[1], tostring(msg))) then
    T.equal(parsed.num, case[2], case[1] .. " num")
    T.equal(parsed.den, case[3], case[1] .. " den")
    T.equal(parsed.symbol, case[4], case[1] .. " symbol")
    T.equal(tostring(parsed.duration), case[5], case[1] .. " duration")
    T.equal(parsed.text, case[6], case[1] .. " text")
  end
end

for _, bad in ipairs { "", "   ", "0/4", "100/4", "-3/4", "4/3", "4/0", "4/128", "04/4", "4/04", "c", "C||", "4", "4/4/4", "a/4", "3/4.0" } do
  local parsed, msg = meter.parse(bad)
  T.check(not parsed and msg:find("invalid meter", 1, true), "reject meter '" .. bad .. "'")
end

T.check(meter.equal(meter.parse("4/4"), meter.parse("4/4")), "4/4 == 4/4")
T.check(meter.equal(meter.parse("C"), meter.parse("C")), "C == C")
T.check(not meter.equal(meter.parse("4/4"), meter.parse("C")), "4/4 ~= C")
T.check(not meter.equal(meter.parse("2/2"), meter.parse("C|")), "2/2 ~= C|")
T.check(not meter.equal(meter.parse("3/4"), meter.parse("6/8")), "3/4 ~= 6/8")
T.check(meter.equal(nil, nil), "nil == nil")
T.check(not meter.equal(nil, meter.parse("4/4")), "nil ~= 4/4")

-- 2. Partial duration parsing
for text, expected in pairs { ["4"] = "1/4", ["8"] = "1/8", ["8."] = "3/16", ["2"] = "1/2", ["4.."] = "7/16", [" 16 "] = "1/16", ["64"] = "1/64" } do
  local dur, msg = meter.parse_partial(text)
  T.check(dur and tostring(dur) == expected, ("partial '%s' -> %s (got %s, %s)"):format(text, expected, tostring(dur), tostring(msg)))
end
for _, bad in ipairs { "", "   ", "3", "0", "128", "g'4", "4x", "-4", "." } do
  local dur = meter.parse_partial(bad)
  T.check(not dur, "reject partial '" .. bad .. "'")
end

-- 3. mode=free rejects meter and partial
do
  local s = model.new { mode = "free" }
  s:add_staff { meter = "4/4" }
  T.check(#s.errors == 1 and s.errors[1].message:find("mode=measured", 1, true), "staff meter= rejected in mode=free")

  s = model.new { mode = "free" }
  s:set_meter("4/4")
  T.check(#s.errors == 1 and s.errors[1].message:find("mode=measured", 1, true), "set_meter rejected in mode=free")

  s = model.new { mode = "free" }
  s:set_partial("4")
  T.check(#s.errors == 1 and s.errors[1].message:find("mode=measured", 1, true), "set_partial rejected in mode=free")
end

-- 4. mode=measured partial validation errors
do
  -- no active meter
  local s = model.new { mode = "measured" }
  s:set_partial("4")
  s:add_note { text = "g'4" }
  T.check(not s:finish() and s.errors[1].message:find("active meter", 1, true), "partial without meter is error")

  -- partial == full measure
  s = model.new { mode = "measured" }
  s:set_meter("3/4")
  s:set_partial("2.")
  s:add_note { text = "g'4" }
  T.check(not s:finish() and s.errors[1].message:find("shorter than one full measure", 1, true), "partial == full measure is error")

  -- partial > full measure
  s = model.new { mode = "measured" }
  s:set_meter("3/4")
  s:set_partial("1")
  s:add_note { text = "g'4" }
  T.check(not s:finish() and s.errors[1].message:find("shorter than one full measure", 1, true), "partial > full measure is error")

  -- partial after first note
  s = model.new { mode = "measured" }
  s:set_meter("4/4")
  s:add_note { text = "g'4" }
  s:set_partial("4")
  T.check(not s:finish() and s.errors[1].message:find("before the first note", 1, true), "partial after note is error")

  -- partial before meter (both before first note) is valid
  s = model.new { mode = "measured" }
  s:set_partial("4")
  s:set_meter("4/4")
  s:add_note { text = "g'4" }
  s:add_note { text = "c'1" }
  T.check(s:finish() and #s.warnings == 0, "partial before meter (before first note) is valid")
end

-- 5. Automatic measure barlines, explicit bars, meter changes, and warnings
do
  local function event_kinds(s)
    local out = {}
    for _, ev in ipairs(s.voices[1].events) do
      if ev.kind == "bar" then
        out[#out + 1] = (ev.auto and "auto:" or "bar:") .. ev.type
      elseif ev.kind == "note" then
        out[#out + 1] = ev.rest and ("r" .. ev.head) or ("n" .. ev.head)
      else
        out[#out + 1] = ev.kind
      end
    end
    return table.concat(out, " ")
  end

  -- Exact 4/4 fills insert auto single bars between measures, not at end
  local s = model.new { mode = "measured" }
  s:set_meter("4/4")
  for _, n in ipairs { "c'4", "d'4", "e'4", "f'4", "g'2", "a'2", "b'1" } do s:add_note { text = n } end
  T.check(s:finish() and #s.warnings == 0, "exact 4/4 measures finish cleanly")
  T.equal(event_kinds(s), "n4 n4 n4 n4 auto:single n2 n2 auto:single n1", "auto single bars inserted between measures")

  -- Explicit single, double, final, repeat-both/repeat-end at exact boundaries are not duplicated
  s = model.new { mode = "measured" }
  s:set_meter("2/4")
  s:add_note { text = "c'2" }
  s:add_bar { type = "single" }
  s:add_note { text = "d'2" }
  s:add_bar { type = "double" }
  s:add_note { text = "e'2" }
  s:add_bar { type = "repeat-both" }
  s:add_note { text = "f'2" }
  s:add_bar { type = "repeat-end" }
  s:add_note { text = "g'2" }
  s:add_bar { type = "final" }
  T.check(s:finish() and #s.warnings == 0, "explicit bars at exact boundaries: no warnings")
  T.equal(event_kinds(s), "n2 bar:single n2 bar:double n2 bar:repeat-both n2 bar:repeat-end n2 bar:final", "no duplicate auto bars")

  -- Pickup (\partial{4} in 4/4) with incomplete final measure before final bar
  s = model.new { mode = "measured" }
  s:set_meter("4/4")
  s:set_partial("4")
  s:add_note { text = "g'4" }
  s:add_note { text = "c'2" }
  s:add_note { text = "d'2" }
  s:add_note { text = "e'2." }
  s:add_bar { type = "final" }
  T.check(s:finish() and #s.warnings == 0, "pickup + incomplete final measure before final bar: no warning")
  T.equal(event_kinds(s), "n4 auto:single n2 n2 auto:single n2 bar:final", "auto bar after pickup and measure 1")

  -- Mid-score meter change resets measure length; identical meter is a no-op
  s = model.new { mode = "measured" }
  s:set_meter("4/4")
  s:add_note { text = "c'2" }
  s:set_meter("4/4") -- identical: no-op, does not warn or reset
  s:add_note { text = "d'2" }
  s:set_meter("3/4") -- at measure boundary
  s:add_note { text = "e'2." }
  s:add_note { text = "f'2." }
  T.check(s:finish() and #s.warnings == 0, "meter change at boundary + no-op identical meter")
  T.equal(event_kinds(s), "n2 meter n2 meter auto:single n2 auto:single n2", "new 3/4 measure length applied")

  -- Mid-measure explicit visible bar emits warning and resets measure position
  s = model.new { mode = "measured" }
  s:set_meter("4/4")
  s:add_note { text = "c'2" }
  s:add_bar { id = "early", type = "single" }
  s:add_note { text = "d'1" }
  T.check(s:finish() and #s.warnings == 1 and s.warnings[1].message:find("mid-measure", 1, true), "mid-measure bar emits warning")
  T.equal(event_kinds(s), "n2 bar:single n1", "measure position reset after mid-measure bar")

  -- Overflowing note emits warning and resets cleanly
  s = model.new { mode = "measured" }
  s:set_meter("4/4")
  s:add_note { text = "c'2" }
  s:add_note { text = "d'4" }
  s:add_note { id = "over", text = "e'2" }
  s:add_note { text = "f'1" }
  T.check(s:finish() and #s.warnings == 1 and s.warnings[1].message:find("overflows", 1, true), "overflowing note emits warning")
  T.equal(event_kinds(s), "n2 n4 n2 auto:single n1", "clean reset after overflow")

  -- Invisible bar does not warn or break measure tracking
  s = model.new { mode = "measured" }
  s:set_meter("4/4")
  s:add_note { text = "c'2" }
  s:add_bar { type = "invisible" }
  s:add_note { text = "d'2" }
  s:add_note { text = "e'1" }
  T.check(s:finish() and #s.warnings == 0, "invisible bar mid-measure gives no warning")
  T.equal(event_kinds(s), "n2 bar:invisible n2 auto:single n1", "auto bar still inserted at full measure after invisible bar")

  -- No meter active: no automatic bars inserted
  s = model.new { mode = "measured" }
  for _, n in ipairs { "c'4", "d'4", "e'4", "f'4", "g'1", "a'1" } do s:add_note { text = n } end
  s:add_bar { type = "final" }
  T.check(s:finish() and #s.warnings == 0, "no meter active: no warnings")
  T.equal(event_kinds(s), "n4 n4 n4 n4 n1 n1 bar:final", "no automatic bars without active meter")
end

-- 6. Measure-scoped accidentals (keys.signs in mode=measured)
do
  local function measured_signs(key, tokens)
    local events, out = {}, {}
    for _, tok in ipairs(tokens) do
      if tok == "|" then
        events[#events + 1] = { kind = "bar", type = "single" }
      elseif tok == "inv" then
        events[#events + 1] = { kind = "bar", type = "invisible" }
      elseif tok:match("^k%-?%d+$") then
        events[#events + 1] = { kind = "key", key = tonumber(tok:sub(2)) }
      else
        local p = pitch.parse(tok)
        events[#events + 1] = { kind = "note", pitches = p.pitches, rest = p.rest }
      end
    end
    local shown = keys.signs(events, key, "measured")
    for _, ev in ipairs(events) do
      if ev.kind == "note" and not ev.rest then
        out[#out + 1] = tostring(shown[ev][1] or "-")
      end
    end
    return table.concat(out, " ")
  end

  T.equal(measured_signs(0, { "fis'4", "fis'4", "f'4", "f'4", "|", "fis'4", "fis'4" }),
    "1 - 0 - 1 -", "same-octave accidental persists, cancels, resets at bar")
  T.equal(measured_signs(0, { "fis'4", "fis''4", "f'4", "f''4" }),
    "1 1 0 0", "octave independence of accidentals")
  T.equal(measured_signs(2, { "fis'4", "f'4", "f'4", "fis'4", "|", "fis'4" }),
    "- 0 - 1 -", "key signature cancellation and bar reset")
  T.equal(measured_signs(0, { "fisis'4", "fisis'4", "fis'4", "f'4", "beses'4", "beses'4", "bes'4", "b'4" }),
    "2 - 1 0 -2 - -1 0", "double sharp and double flat progression")
  T.equal(measured_signs(0, { "fis'4", "inv", "fis'4", "r4", "fis'4" }),
    "1 - -", "invisible bar and rest do not reset accidental")
  T.equal(measured_signs(0, { "fis'4", "k2", "fis'4", "bes'4", "k1", "bes'4" }),
    "1 - -1 -1", "key change resets active measure accidentals")
end

-- 7. Layout: time signatures, stems, flags, dots, rests, spacing, line breaking
do
  -- Initial meter only on system 1; mid-score meter change + courtesy meter at break
  local s = model.new { mode = "measured" }
  s:set_meter("4/4")
  for _ = 1, 8 do s:add_note { text = "g'4" } end
  s:set_meter("3/4", { id = "m34" })
  for _ = 1, 6 do s:add_note { text = "a'4" } end
  s:add_bar { type = "final" }
  T.check(s:finish(), "multi-line meter score finishes")

  -- Force a break right at the 3/4 meter change by choosing width ~ 34 spaces (2 measures of 4/4)
  local systems, err = layout.score(s, { width = 34, font = mfont })
  if T.check(systems, "measured layout succeeds: " .. tostring(err and err.message)) then
    T.check(#systems >= 2, "breaks into at least 2 systems")
    -- System 1 has initial meter 4/4
    local s1_meter, s1_courtesy = 0, 0
    for _, op in ipairs(systems[1].ops) do
      if op.role == "meter" and op.meter == "4/4" then s1_meter = s1_meter + 1 end
      if op.role == "meter-change" and op.courtesy and op.meter == "3/4" then s1_courtesy = s1_courtesy + 1 end
    end
    T.equal(s1_meter, 2, "system 1 shows initial 4/4 (2 digit glyphs)")
    -- Check that normal lines without meter change don't repeat meter
    local s2 = model.new { mode = "measured" }
    s2:set_meter("4/4")
    for _ = 1, 16 do s2:add_note { text = "g'4" } end
    s2:finish()
    local sys2 = assert(layout.score(s2, { width = 35, font = mfont }))
    T.check(#sys2 >= 2, "4 measures break across >= 2 lines")
    local line1_m, line2_m = 0, 0
    for _, op in ipairs(sys2[1].ops) do if op.role == "meter" then line1_m = line1_m + 1 end end
    for _, op in ipairs(sys2[2].ops) do if op.role == "meter" then line2_m = line2_m + 1 end end
    T.equal(line1_m, 2, "initial meter printed on system 1")
    T.equal(line2_m, 0, "initial meter NOT repeated on system 2")
  end

  -- Forced break at meter change: courtesy on line 1, normal meter on line 2
  local s3 = model.new { mode = "measured" }
  s3:set_meter("C")
  s3:add_note { text = "g'1" }
  s3:set_meter("C|", { id = "cut" })
  s3:add_break {}
  s3:add_note { text = "a'1" }
  s3:finish()
  local sys3 = assert(layout.score(s3, { width = 60, font = mfont }))
  T.equal(#sys3, 2, "forced break at meter change produces 2 systems")
  local l1_init, l1_court, l2_new = 0, 0, 0
  for _, op in ipairs(sys3[1].ops) do
    if op.role == "meter" and op.name == "timeSigCommon" then l1_init = l1_init + 1 end
    if op.role == "meter-change" and op.courtesy and op.name == "timeSigCutCommon" and op.id == "cut" then l1_court = l1_court + 1 end
  end
  for _, op in ipairs(sys3[2].ops) do
    if op.role == "meter" and op.name == "timeSigCutCommon" and op.id == "cut" then l2_new = l2_new + 1 end
  end
  T.equal(l1_init, 1, "line 1 has initial C")
  T.equal(l1_court, 1, "line 1 ends with courtesy C|")
  T.equal(l2_new, 1, "line 2 starts with normal C|")
end

-- 8. Stem direction, length, ledger reach, flags, dots, and rests
do
  local s = model.new { mode = "measured" }
  s:add_note { id = "w", text = "g'1" }      -- whole: no stem
  s:add_note { id = "up", text = "a'4" }     -- y = -0.5 < 0: stem up
  s:add_note { id = "dn", text = "b'4" }     -- y = 0 >= 0: stem down
  s:add_note { id = "low", text = "c4" }     -- y = -6.5: up stem reaches middle line y = 0
  s:add_note { id = "hi", text = "e'''4" }   -- y = +5.5: down stem reaches middle line y = 0
  s:add_note { id = "n32", text = "g'32" }   -- 32nd: length >= 4.0
  s:add_note { id = "n64", text = "g'64" }   -- 64th: length >= 4.5
  s:add_note { id = "dline", text = "g'4." } -- on line y=-1 -> dot at -0.5
  s:add_note { id = "dspace", text = "a'4." }-- in space y=-0.5 -> dot at -0.5
  s:add_note { id = "rw", text = "r1" }      -- whole rest at y=1
  s:add_note { id = "rh", text = "r2." }     -- half rest at y=0, dot at +0.5
  s:add_note { id = "rq", text = "r4" }      -- quarter rest at y=0
  s:finish()
  local sys = assert(layout.score(s, { width = 200, font = mfont, auto_beam = false }))[1]
  local stems, flags, dots, rests, heads = {}, {}, {}, {}, {}
  for _, op in ipairs(sys.ops) do
    if op.role == "stem" then stems[op.note] = op end
    if op.role == "flag" then flags[op.note] = op end
    if op.role == "dot" then dots[op.note] = op end
    if op.role == "rest" then rests[op.id] = op end
    if op.role == "note" then heads[op.id] = op end
  end
  T.equal(heads.w.name, "noteheadWhole", "whole note uses noteheadWhole")
  T.check(not stems.w, "whole note has no stem")
  T.equal(stems.up.direction, "up", "a' (y=-0.5) has up stem")
  T.equal(stems.dn.direction, "down", "b' (y=0) has down stem")
  T.near(stems.up.x2 - stems.up.x1, 0.12, 1e-6, "stem thickness matches font stemThickness")
  T.near(stems.up.y2, -0.5 + 3.5, 1e-6, "standard up stem reaches y + 3.5")
  T.near(stems.dn.y1, 0 - 3.5, 1e-6, "standard down stem reaches y - 3.5")
  T.near(stems.low.y2, 0, 1e-6, "low ledger note stem reaches middle line y=0")
  T.near(stems.hi.y1, 0, 1e-6, "high ledger note stem reaches middle line y=0")
  T.check(stems.n32.y2 - (-1) >= 4.0 - 1e-6, "32nd note stem length >= 4.0")
  T.check(stems.n64.y2 - (-1) >= 4.5 - 1e-6, "64th note stem length >= 4.5")
  T.equal(flags.n32.name, "flag32ndUp", "32nd flag glyph")
  T.equal(flags.n64.name, "flag64thUp", "64th flag glyph")
  T.near(dots.dline.y, -0.5, 1e-6, "dot on staff line (y=-1) shifts up to -0.5")
  T.near(dots.dspace.y, -0.5, 1e-6, "dot in staff space (y=-0.5) stays at -0.5")
  T.equal(rests.rw.name, "restWhole", "whole rest glyph")
  T.near(rests.rw.y, 1, 1e-6, "whole rest hangs from line 4 (y=+1)")
  T.equal(rests.rh.name, "restHalf", "half rest glyph")
  T.near(rests.rh.y, 0, 1e-6, "half rest sits on line 3 (y=0)")
  T.near(dots.rh.y, 0.5, 1e-6, "rest dot sits in space above centre (+0.5)")
  T.check(not stems.rw and not stems.rh and not stems.rq, "rests have no stems")
end

-- 9. Logarithmic duration spacing monotonicity and stem-direction optical correction
do
  local durs = { "64", "32", "16", "8", "4", "4.", "2", "2.", "1" }
  local gaps = {}
  for i, dur in ipairs(durs) do
    local s = model.new { mode = "measured" }
    s:add_note { id = "a", text = "g'" .. dur }
    s:add_note { id = "b", text = "g'4" }
    s:finish()
    local _, _, cols = layout.score(s, { width = 100, font = mfont })
    gaps[i] = cols[2].gap
    if i > 1 then
      T.check(gaps[i] > gaps[i - 1], ("logarithmic gap grows: %s (%.3f) > %s (%.3f)"):format(dur, gaps[i], durs[i - 1], gaps[i - 1]))
    end
  end

  -- Optical stem-direction correction: up->down > up->up > down->up
  local function pair_gap(n1, n2)
    local s = model.new { mode = "measured" }
    s:add_note { text = n1 }
    s:add_note { text = n2 }
    s:finish()
    local _, _, cols = layout.score(s, { width = 100, font = mfont })
    return cols[2].gap
  end
  local g_uu = pair_gap("g'4", "a'4")
  local g_ud = pair_gap("g'4", "c''4")
  local g_du = pair_gap("c''4", "g'4")
  T.check(g_ud > g_uu and g_uu > g_du, ("optical correction: up->down (%.2f) > up->up (%.2f) > down->up (%.2f)"):format(g_ud, g_uu, g_du))
end

-- 10. Line breaking keeps measures whole when they fit
do
  local s = model.new { mode = "measured" }
  s:set_meter("4/4")
  for i = 1, 12 do s:add_note { id = "n" .. i, text = "g'4" } end
  s:add_bar { type = "final" }
  s:finish()
  -- Width fits 2 measures per line (not 3), so line 1 must break at the barline after n8, not mid-measure
  local systems = assert(layout.score(s, { width = 42, font = mfont }))
  T.equal(#systems, 2, "3 measures at width 42 break into 2 lines")
  local line1_notes = 0
  for _, op in ipairs(systems[1].ops) do if op.role == "note" then line1_notes = line1_notes + 1 end end
  T.equal(line1_notes, 8, "line 1 ends at measure barline (8 notes = 2 full measures)")
end

-- 11. Multi-staff still rejected in mode=measured (chords: tests/unit/chords.lua)
do
  local s = model.new { mode = "measured" }
  s:add_staff { id = "s1" }
  s:add_staff { id = "s2" }
  s:add_voice { id = "v1", staff = "s1" }
  s:add_note { text = "g'4" }
  s:finish()
  local res, err = layout.score(s, { width = 100, font = mfont })
  T.check(not res and err.message:find("two voices per staff", 1, true), "incomplete two-staff formation rejected")
end

-- 12. Regression: repeat-start and repeat-both carrying a meter change at a line break
-- reset post-bar gap and pad (1.25) on the new line to match an initial-meter line.
-- The gap is 1.5 here, because the default would be that of a signature, 2.0.
do
  -- Reference line starting directly with 3/4 + repeat-start + e'2. + repeat-end
  local ref = model.new { mode = "measured" }
  ref:set_meter("3/4")
  ref:add_bar { type = "repeat-start" }
  ref:add_note { id = "n", text = "e'2." }
  ref:add_bar { type = "repeat-end" }
  ref:finish()
  local ref_sys = assert(layout.score(ref, { width = 60, font = mfont, bar_distance_after = 1.5 }))
  local ref_width = ref_sys[1].width
  local function repeat_to_note_gap(sys)
    local dot_right, note_left = -math.huge, nil
    for _, op in ipairs(sys.ops) do
      if op.role == "repeat-dot" and op.variant == "start" then
        local b = mfont:box("repeatDot")
        dot_right = math.max(dot_right, op.x + b.right)
      elseif op.role == "note" and not note_left then
        local b = mfont:box(op.name)
        note_left = op.x + b.left
      end
    end
    return note_left - dot_right
  end
  local ref_gap = repeat_to_note_gap(ref_sys[1])
  T.near(ref_gap, 1.5, 1e-6, "reference repeat-start to note natural gap is 1.5")

  for _, bar_type in ipairs { "repeat-start", "repeat-both" } do
    local s = model.new { mode = "measured" }
    s:set_meter("4/4")
    s:add_note { text = "c'1" }
    s:set_meter("3/4", { id = "m34" })
    s:add_bar { type = bar_type }
    s:add_break {}
    s:add_note { id = "e1", text = "e'2." }
    s:add_bar { type = "repeat-end" }
    T.check(s:finish(), bar_type .. " with meter change finishes")

    -- Natural spacing on line 2 matches reference line exactly
    local sys = assert(layout.score(s, { width = 60, font = mfont, bar_distance_after = 1.5 }))
    T.equal(#sys, 2, bar_type .. " break produces 2 systems")
    T.near(repeat_to_note_gap(sys[2]), ref_gap, 1e-6, bar_type .. " line 2 repeat-start to note gap matches reference (1.5)")
    T.near(sys[2].width, ref_width, 1e-6, bar_type .. " line 2 natural width matches reference")

    -- Tight width (below the minimum of ~16.1 with the wrong pad=2.0) must fit line 2 (pad resets to 1.25)
    local tight_w = bar_type == "repeat-start" and 15.5 or 16
    local tight_ref = assert(layout.score(ref, { width = tight_w, font = mfont, bar_distance_after = 1.5 }))
    T.check(tight_ref ~= nil, "reference fits at tight width " .. tight_w)
    local tight_sys, err = layout.score(s, { width = tight_w, font = mfont, bar_distance_after = 1.5 })
    T.check(tight_sys ~= nil, bar_type .. " with meter change fits at tight width " .. tight_w .. ": " .. tostring(err and err.message))

    -- Without a break (mid-line), meter change stays after the repeat bar with 2.0 gap before e'2.
    local s_mid = model.new { mode = "measured" }
    s_mid:set_meter("4/4")
    s_mid:add_note { text = "c'1" }
    s_mid:set_meter("3/4", { id = "m34" })
    s_mid:add_bar { type = bar_type }
    s_mid:add_note { id = "e1", text = "e'2." }
    s_mid:add_bar { type = "repeat-end" }
    s_mid:finish()
    local mid_sys = assert(layout.score(s_mid, { width = 80, font = mfont }))
    T.equal(#mid_sys, 1, bar_type .. " mid-line stays on 1 system")
    local meter_right, note_left = -math.huge, nil
    for _, op in ipairs(mid_sys[1].ops) do
      if op.role == "meter-change" then
        local b = mfont:box(op.name)
        meter_right = math.max(meter_right, op.x + b.right)
      elseif op.role == "note" and op.id == "e1" then
        local b = mfont:box(op.name)
        note_left = op.x + b.left
      end
    end
    T.near(note_left - meter_right, 2.0, 1e-6, bar_type .. " mid-line keeps 2.0 gap after meter-change")
  end
end

-- Four parts use the same test font as the single voice above.
assert(loadfile(T.root .. "/tests/unit/bar_room.lua"))(T, mfont)
assert(loadfile(T.root .. "/tests/unit/tie_breaks.lua"))(T, mfont)
assert(loadfile(T.root .. "/tests/unit/four_staves.lua"))(T, mfont)
assert(loadfile(T.root .. "/tests/unit/two_staves.lua"))(T, mfont)
assert(loadfile(T.root .. "/tests/unit/shared_staff.lua"))(T, mfont)
assert(loadfile(T.root .. "/tests/unit/shared_chords.lua"))(T, mfont)
assert(loadfile(T.root .. "/tests/unit/organ.lua"))(T, mfont)
assert(loadfile(T.root .. "/tests/unit/organ_chant.lua"))(T, mfont)
assert(loadfile(T.root .. "/tests/unit/symbols.lua"))(T, mfont)
assert(loadfile(T.root .. "/tests/unit/chords.lua"))(T, mfont)
assert(loadfile(T.root .. "/tests/unit/partial_ties.lua"))(T, mfont)
assert(loadfile(T.root .. "/tests/unit/accidentals.lua"))(T, mfont)
assert(loadfile(T.root .. "/tests/unit/choir.lua"))(T, mfont)
