-- Verifies measured music geometry directly in the PDF and JSON report for both Bravura and Leland.
-- Usage: texlua tests/geometry/measured.lua file.pdf file.utqgeom.json font
local P = dofile((os.getenv("UTQUEANT_ROOT") or ".") .. "/tests/pdf.lua")
local T = dofile(P.root .. "/tests/lib.lua")
local json = require("utqueant.json")
local smufl = require("utqueant.smufl")

local pdf_path, json_path, font_name = arg[1], arg[2], arg[3]
local systems = P.systems(pdf_path)
local report = json.decode(T.read(json_path))
local tol = 0.05 -- pt

-- Load actual SMuFL font metadata for exact stemThickness / box checks
kpse.set_program_name("luatex")
local meta_path
for _, fn in ipairs(smufl.metadata_names(font_name)) do
  meta_path = kpse.find_file(fn, "tex")
  if meta_path then break end
end
local font = smufl.from_metadata(T.read(assert(meta_path, font_name)))

-- Zero graphics-state leaks in PDF
T.equal(#systems.leaks, 0, font_name .. ": zero graphics-state leaks in PDF")
T.equal(#report.scores, 10, font_name .. ": 10 scores in JSON report")
-- Score 6 has 3 systems, Score 10 has 2 systems; all other 8 scores have 1 system -> 13 systems total
T.equal(#systems, 13, font_name .. ": 13 systems in PDF")

-- Helper: map JSON score/system index to flat PDF system index
local function pdf_sys(score_idx, sys_idx)
  local idx = 0
  for i = 1, score_idx - 1 do idx = idx + #report.scores[i].systems end
  return systems[idx + (sys_idx or 1)], report.scores[score_idx].systems[sys_idx or 1]
end

-- Helper: find all vertical rules in PDF system matching stem thickness
local function pdf_stems(sys)
  local stem_w = font.defaults.stemThickness * sys.space
  local out = {}
  for _, r in ipairs(sys.rules) do
    local w, h = r.x2 - r.x1, r.y2 - r.y1
    if h > w and math.abs(w - stem_w) <= tol and h >= 2.5 * sys.space then
      out[#out + 1] = r
    end
  end
  table.sort(out, function(a, b) return a.x1 < b.x1 end)
  return out
end

-- Helper: find thin/thick barline strokes in PDF system (spanning -2..+2 with bar thickness)
local function pdf_bar_strokes(sys)
  local thin_w = font.defaults.thinBarlineThickness * sys.space
  local thick_w = font.defaults.thickBarlineThickness * sys.space
  local out = {}
  for _, r in ipairs(sys.rules) do
    local w, h = r.x2 - r.x1, r.y2 - r.y1
    if h > w and (math.abs(w - thin_w) <= tol or math.abs(w - thick_w) <= tol)
      and math.abs(r.y1 - (sys.y - 2 * sys.space)) <= tol
      and math.abs(r.y2 - (sys.y + 2 * sys.space)) <= tol then
      out[#out + 1] = r
    end
  end
  table.sort(out, function(a, b) return a.x1 < b.x1 end)
  return out
end

-- ---------------------------------------------------------------------------
-- Score 1: examples/corpus/08-measured-melody.utq.tex (no meter, explicit bars)
-- ---------------------------------------------------------------------------
do
  local sys, js = pdf_sys(1, 1)
  local space = sys.space
  -- Notes: g'4, a'8, b'8, a'2, g'4., a'8, b'4, a'4 -> 7 black heads + 1 half head
  local blacks = P.symbols(sys, 0xE0A4)
  local halves = P.symbols(sys, 0xE0A3)
  local dots = P.symbols(sys, 0xE1E7)
  local flags_up = P.symbols(sys, 0xE240)
  local flags_dn = P.symbols(sys, 0xE241)
  T.equal(#blacks, 7, "score 1: 7 black noteheads in PDF")
  T.equal(#halves, 1, "score 1: 1 half notehead in PDF")
  T.equal(#dots, 1, "score 1: 1 augmentation dot in PDF")
  T.equal(#flags_up, 1, "score 1: 1 up 8th flag (isolated a'8 in bar 2) in PDF")
  T.equal(#flags_dn, 0, "score 1: 0 down 8th flags (a'8 b'8 in bar 1 are beamed) in PDF")
  T.equal(#sys.polygons, 1, "score 1: 1 beam polygon for a'8 b'8 in PDF")
  T.equal(#pdf_stems(sys), 8, "score 1: 8 stems in PDF")
  -- 1 single bar + 1 final bar (thin + thick) = 3 bar strokes; no auto bars added
  T.equal(#pdf_bar_strokes(sys), 3, "score 1: 3 bar strokes (single + final) in PDF")
  -- 1 automatic vocal melisma slur on \syl{ri-}{a'8 b'} (no phrasing slurs)
  T.equal(#sys.curves, 1, "score 1: 1 measured melisma slur in PDF")
  -- Lyrics present below lowest stem/flag
  local lines = P.lines(sys)
  T.equal(#lines, 1, "score 1: 1 lyric baseline")
  T.check(lines[1].text:find("Glo", 1, true) and lines[1].text:find("sis", 1, true), "score 1: lyrics rendered")
  -- No meter glyphs
  local meters = P.symbols(sys, 0xE080, 0xE081, 0xE082, 0xE083, 0xE084, 0xE085, 0xE086, 0xE087, 0xE088, 0xE089, 0xE08A, 0xE08B)
  T.equal(#meters, 0, "score 1: no meter glyphs")
  local _ = space
end

-- ---------------------------------------------------------------------------
-- Score 2: all noteheads (1..64), stems, flags, and ledger-line reach
-- ---------------------------------------------------------------------------
do
  local sys, js = pdf_sys(2, 1)
  local space = sys.space
  local wholes = P.symbols(sys, 0xE0A2)
  local halves = P.symbols(sys, 0xE0A3)
  local blacks = P.symbols(sys, 0xE0A4)
  T.equal(#wholes, 2, "score 2: 2 whole noteheads in PDF")
  T.equal(#halves, 2, "score 2: 2 half noteheads in PDF")
  T.equal(#blacks, 12, "score 2: 12 black noteheads in PDF")
  -- 14 stems (all except the 2 whole notes)
  local stems = pdf_stems(sys)
  T.equal(#stems, 14, "score 2: 14 stems in PDF (no stems on whole notes)")

  -- Verify all 8 flag glyphs present (8th, 16th, 32nd, 64th up and down)
  for _, pair in ipairs {
    { 0xE240, "flag8thUp" }, { 0xE241, "flag8thDown" },
    { 0xE242, "flag16thUp" }, { 0xE243, "flag16thDown" },
    { 0xE244, "flag32ndUp" }, { 0xE245, "flag32ndDown" },
    { 0xE246, "flag64thUp" }, { 0xE247, "flag64thDown" },
  } do
    local found = P.symbols(sys, pair[1])
    T.equal(#found, 1, "score 2: 1 " .. pair[2] .. " in PDF")
    -- Verify flag attaches to a stem horizontally with zero gap or overhang!
    if found[1] then
      local fg = found[1]
      local anchor = pair[2]:find("Up") and font:anchor(pair[2], "stemUpNW") or font:anchor(pair[2], "stemDownSW")
      local expected_stem_x1 = fg.x + (anchor and anchor[1] or 0) * space
      local expected_stem_tip = fg.y + (anchor and anchor[2] or 0) * space
      local matched = false
      for _, st in ipairs(stems) do
        local tip = pair[2]:find("Up") and st.y2 or st.y1
        if math.abs(st.x1 - expected_stem_x1) <= tol and math.abs(tip - expected_stem_tip) <= tol then
          matched = true
          break
        end
      end
      T.check(matched, "score 2: " .. pair[2] .. " joins stem tip cleanly in PDF (" .. font_name .. ")")
    end
  end

  -- Check stem direction & ledger-line middle-line reach in PDF
  -- Last two stems are low ledger (c4, y=-6.5 -> y2=sys.y) and high ledger (e'''4, y=+5.5 -> y1=sys.y)
  local lo_stem, hi_stem = stems[#stems - 1], stems[#stems]
  T.near(lo_stem.y2, sys.y, tol, "score 2: low ledger note stem reaches middle line y=0 in PDF")
  T.near(hi_stem.y1, sys.y, tol, "score 2: high ledger note stem reaches middle line y=0 in PDF")

  -- Check whole note ledger line width uses noteheadWhole width (wider than black head)
  local legers = {}
  for _, r in ipairs(sys.rules) do
    local w, h = r.x2 - r.x1, r.y2 - r.y1
    if w > h and math.abs(h - font.defaults.legerLineThickness * space) <= tol then
      legers[#legers + 1] = r
    end
  end
  table.sort(legers, function(a, b) return a.x1 < b.x1 end)
  local w_box = font:box("noteheadWhole")
  local expected_w_leger = (w_box.right - w_box.left + 2 * font.defaults.legerLineExtension) * space
  T.near(legers[1].x2 - legers[1].x1, expected_w_leger, tol, "score 2: whole-note ledger line uses noteheadWhole width")

  -- Check JSON stem directions & lengths for a'4 (up) and b'4 (down)
  local jstems = {}
  for _, op in ipairs(js.objects) do
    if op.role == "stem" then jstems[op.note] = op end
  end
  T.equal(jstems.q1.direction, "up", "score 2 JSON: a'4 stem up")
  T.equal(jstems.q2.direction, "down", "score 2 JSON: b'4 stem down")
  T.check(jstems.t1.y2 - (-1) >= 4.0 - 1e-6, "score 2 JSON: 32nd up stem >= 4.0")
  T.check(jstems.x1.y2 - (-1) >= 4.5 - 1e-6, "score 2 JSON: 64th up stem >= 4.5")
end

-- ---------------------------------------------------------------------------
-- Score 3: augmentation dots and all rests (1..64 + dotted)
-- ---------------------------------------------------------------------------
do
  local sys, js = pdf_sys(3, 1)
  local space = sys.space
  local dots = P.symbols(sys, 0xE1E7)
  -- dl(1) + ds(1) + dd(2) + d8u(1) + d16u(1) + d8d(1) + r2d(1) + r4d(1) + r8d(1) = 10 dots
  T.equal(#dots, 10, "score 3: 10 augmentation dots in PDF")

  -- Line-note dot (g'4. at y=-1) shifts up to -0.5; space-note dot (a'4. at y=-0.5) stays at -0.5
  T.near((dots[1].y - sys.y) / space, -0.5, tol / space, "score 3: line-note dot shifts up to -0.5 in PDF")
  T.near((dots[2].y - sys.y) / space, -0.5, tol / space, "score 3: space-note dot stays at -0.5 in PDF")
  -- Double dots on b'2.. (y=0 -> dot_y=+0.5), spaced 0.35 apart ink-to-ink
  T.near((dots[3].y - sys.y) / space, 0.5, tol / space, "score 3: double dot 1 shifts to +0.5")
  T.near((dots[4].y - sys.y) / space, 0.5, tol / space, "score 3: double dot 2 at +0.5")
  local _, d3_x2 = P.ink(dots[3])
  local d4_x1 = P.ink(dots[4])
  T.near((d4_x1 - d3_x2) / space, 0.35, tol / space, "score 3: 0.35 space between double dots in PDF")

  -- Up-stem flagged notes' dots sit clear of their flags in PDF
  local f8u = P.symbols(sys, 0xE240)[1]
  local f16u = P.symbols(sys, 0xE242)[1]
  local _, f8u_x2 = P.ink(f8u)
  local _, f16u_x2 = P.ink(f16u)
  local d5_x1 = P.ink(dots[5])
  local d6_x1 = P.ink(dots[6])
  T.check(d5_x1 >= f8u_x2 + 0.10 * space - tol, "score 3: dotted up-stem 8th dot clears flag8thUp in PDF")
  T.check(d6_x1 >= f16u_x2 + 0.10 * space - tol, "score 3: dotted up-stem 16th dot clears flag16thUp in PDF")

  -- Check all 7 rest glyphs & exact vertical origins in PDF
  local rest_specs = {
    { 0xE4E3, 1, 1, "restWhole" },
    { 0xE4E4, 2, 0, "restHalf" },
    { 0xE4E5, 2, 0, "restQuarter" },
    { 0xE4E6, 2, 0, "rest8th" },
    { 0xE4E7, 1, 0, "rest16th" },
    { 0xE4E8, 1, 0, "rest32nd" },
    { 0xE4E9, 1, 0, "rest64th" },
  }
  for _, spec in ipairs(rest_specs) do
    local found = P.symbols(sys, spec[1])
    T.equal(#found, spec[2], "score 3: count of " .. spec[4] .. " in PDF")
    for _, g in ipairs(found) do
      T.near((g.y - sys.y) / space, spec[3], tol / space, "score 3: vertical origin of " .. spec[4] .. " in PDF")
    end
  end
  -- Rest dots (last 3 dots: r2., r4., r8.) sit at +0.5
  for i = 8, 10 do
    T.near((dots[i].y - sys.y) / space, 0.5, tol / space, "score 3: rest dot " .. i .. " sits at +0.5 in PDF")
  end
end

-- ---------------------------------------------------------------------------
-- Score 4: staff meter=12/8 with key=2 (0.5 after key, 0.05 digit gap, centred, 2.0 before music)
-- ---------------------------------------------------------------------------
do
  local sys = pdf_sys(4, 1)
  local space = sys.space
  local sharps = P.symbols(sys, 0xE262)
  local d1 = P.symbols(sys, 0xE081)[1]
  local d2 = P.symbols(sys, 0xE082)[1]
  local d8 = P.symbols(sys, 0xE088)[1]
  local heads = P.symbols(sys, 0xE0A4)
  T.equal(#sharps, 2, "score 4: 2 sharps in key signature")
  T.check(d1 and d2 and d8, "score 4: digits 1, 2, 8 present in PDF")
  local _, k_x2 = P.ink(sharps[2])
  local d1_x1, d1_x2 = P.ink(d1)
  local d2_x1, d2_x2 = P.ink(d2)
  local d8_x1, d8_x2 = P.ink(d8)
  local h1_x1 = P.ink(heads[1])
  T.near((d1_x1 - k_x2) / space, 0.5, tol / space, "score 4: meter 0.5 after key signature")
  T.near((d2_x1 - d1_x2) / space, 0.05, tol / space, "score 4: 0.05 gap between digits 1 and 2")
  T.near((d1.y - sys.y) / space, 1, tol / space, "score 4: numerator at y=+1")
  T.near((d8.y - sys.y) / space, -1, tol / space, "score 4: denominator at y=-1")
  T.near((d8_x1 + d8_x2) / 2, (d1_x1 + d2_x2) / 2, tol, "score 4: denominator 8 horizontally centred under 12")
  T.near((h1_x1 - d2_x2) / space, 2.0, tol / space, "score 4: 2.0 spaces from meter to first note")
end

-- ---------------------------------------------------------------------------
-- Score 5: C, mid-line C|, mid-line key(-1) + 6/8
-- ---------------------------------------------------------------------------
do
  local sys = pdf_sys(5, 1)
  local space = sys.space
  local clef = P.symbols(sys, 0xE050)[1]
  local c_sig = P.symbols(sys, 0xE08A)[1]
  local cut_sig = P.symbols(sys, 0xE08B)[1]
  local flat = P.symbols(sys, 0xE260)[1]
  local d6 = P.symbols(sys, 0xE086)[1]
  local d8 = P.symbols(sys, 0xE088)[1]
  T.check(c_sig and cut_sig and flat and d6 and d8, "score 5: C, C|, flat, 6, 8 all present in PDF")
  local _, clef_x2 = P.ink(clef)
  local c_x1 = P.ink(c_sig)
  T.near((c_x1 - clef_x2) / space, 0.8, tol / space, "score 5: initial C is 0.8 after clef without key")
  T.near((c_sig.y - sys.y) / space, 0, tol / space, "score 5: C at y=0")
  T.near((cut_sig.y - sys.y) / space, 0, tol / space, "score 5: C| at y=0")
  -- Check order: auto bar1 < C| < auto bar2 < key flat < 6/8
  local bars = pdf_bar_strokes(sys)
  T.check(#bars >= 4, "score 5: auto single bars + final bar")
  local cut_x1 = P.ink(cut_sig)
  local flat_x1, flat_x2 = P.ink(flat)
  local d6_x1, d6_x2 = P.ink(d6)
  local d8_x1, d8_x2 = P.ink(d8)
  T.near((cut_x1 - bars[1].x2) / space, 1.0, tol / space, "score 5: mid-score C| is 1.0 after barline")
  T.near((flat_x1 - bars[2].x2) / space, 1.0, tol / space, "score 5: key change is 1.0 after barline")
  T.near((math.min(d6_x1, d8_x1) - flat_x2) / space, 0.5, tol / space, "score 5: meter change is 0.5 after key change")
  T.near((d6_x1 + d6_x2) / 2, (d8_x1 + d8_x2) / 2, tol, "score 5: numerator 6 horizontally centred over denominator 8")
end

-- ---------------------------------------------------------------------------
-- Score 6: 3-line meter change with courtesy meter at break & no repeat on line 3
-- ---------------------------------------------------------------------------
do
  local s1, j1 = pdf_sys(6, 1)
  local s2, j2 = pdf_sys(6, 2)
  local s3, j3 = pdf_sys(6, 3)
  local space = s1.space
  -- Line 1: initial 4/4 (two timeSig4) AND courtesy 3/4 (timeSig3 + timeSig4) ending 0.5 before staff end
  local l1_3 = P.symbols(s1, 0xE083)
  local l1_4 = P.symbols(s1, 0xE084)
  T.equal(#l1_3, 1, "score 6 line 1: courtesy numerator 3 present")
  T.equal(#l1_4, 3, "score 6 line 1: initial 4/4 (2) + courtesy 4 (1)")
  local _, court_x2 = P.ink(l1_4[3])
  T.near((s1.x2 - court_x2) / space, 0.5, tol / space, "score 6 line 1: courtesy meter ends 0.5 before staff end")
  -- Line 2: normal 3/4 after clef
  local l2_3 = P.symbols(s2, 0xE083)
  local l2_4 = P.symbols(s2, 0xE084)
  T.equal(#l2_3, 1, "score 6 line 2: normal numerator 3 present")
  T.equal(#l2_4, 1, "score 6 line 2: normal denominator 4 present")
  -- Line 3: NO meter glyphs repeated
  local l3_m = P.symbols(s3, 0xE083, 0xE084)
  T.equal(#l3_m, 0, "score 6 line 3: meter not repeated on later system")
  -- Verify JSON roles for courtesy vs normal
  local court_count, norm_count = 0, 0
  for _, op in ipairs(j1.objects) do
    if op.role == "meter-change" and op.courtesy and op.id == "m34" then court_count = court_count + 1 end
  end
  for _, op in ipairs(j2.objects) do
    if op.role == "meter" and not op.courtesy and op.id == "m34" then norm_count = norm_count + 1 end
  end
  T.equal(court_count, 2, "score 6 JSON: courtesy meter-change on line 1")
  T.equal(norm_count, 2, "score 6 JSON: normal meter on line 2")
end

-- ---------------------------------------------------------------------------
-- Score 7: pickup (\partial{4}), auto bars, 2 stanzas + melisma extender
-- ---------------------------------------------------------------------------
do
  local sys = pdf_sys(7, 1)
  local bars = pdf_bar_strokes(sys)
  -- 3 auto single bars (after pickup, m1, m2) + final (2 strokes) = 5 bar strokes
  T.equal(#bars, 5, "score 7: 3 auto single bars + final bar (5 strokes) in PDF")
  local lines = P.lines(sys)
  T.equal(#lines, 2, "score 7: 2 stanza baselines in PDF")
  -- Check extender rule on stanza 1 and 2 for p3..p4 ("ris" / "lud")
  local extenders = 0
  for _, r in ipairs(sys.rules) do if P.is_extender(sys, r) then extenders = extenders + 1 end end
  T.equal(extenders, 2, "score 7: 2 melisma extenders across both stanzas")
  -- Lyrics clear lowest downward stem
  local min_stem_y = math.huge
  for _, st in ipairs(pdf_stems(sys)) do min_stem_y = math.min(min_stem_y, st.y1) end
  T.check(lines[1].y < min_stem_y, "score 7: lyrics sit below lowest downward stem")
end

-- ---------------------------------------------------------------------------
-- Score 8: measure-scoped accidentals in PDF
-- ---------------------------------------------------------------------------
do
  local sys = pdf_sys(8, 1)
  -- Expected printed accidentals AFTER the initial key signature (1 sharp):
  -- m1: f' (natural), fis' (sharp)
  -- m2: cis' (sharp), cis'' (sharp), c' (natural)
  -- m3: fisis' (double sharp), fis' (sharp), f' (natural)
  -- m4: bes' (flat) only (invisible bar and rest do NOT reset)
  local sharps = P.symbols(sys, 0xE262)    -- 1 key + 4 note sharps = 5
  local naturals = P.symbols(sys, 0xE261)  -- 3 naturals
  local dsharps = P.symbols(sys, 0xE263)   -- 1 double sharp
  local flats = P.symbols(sys, 0xE260)     -- 1 flat
  T.equal(#sharps, 5, "score 8: 1 key sharp + 4 measure sharps in PDF")
  T.equal(#naturals, 3, "score 8: 3 cancellation naturals in PDF")
  T.equal(#dsharps, 1, "score 8: 1 double sharp in PDF")
  T.equal(#flats, 1, "score 8: 1 flat (not repeated after invisible bar or rest) in PDF")
end

-- ---------------------------------------------------------------------------
-- Score 9: logarithmic duration spacing in PDF (1 > 2 > 4 > 8 > 16)
-- ---------------------------------------------------------------------------
do
  local sys = pdf_sys(9, 1)
  local heads = P.symbols(sys, 0xE0A2, 0xE0A3, 0xE0A4)
  T.equal(#heads, 6, "score 9: 6 noteheads in PDF")
  local diffs = {}
  for i = 1, 5 do
    local x1_a, x2_a = P.ink(heads[i])
    local x1_b = P.ink(heads[i + 1])
    diffs[i] = x1_b - x2_a
    local _ = x1_a
  end
  -- Note: head[4] (8th) and head[5] (16th) have up-stem flags extending right of head,
  -- so check head-to-head spacing strictly decreases from whole -> half -> quarter -> eighth,
  -- and check JSON/ink spacing too:
  T.check(diffs[1] > diffs[2], ("score 9: whole gap (%.2f) > half gap (%.2f)"):format(diffs[1], diffs[2]))
  T.check(diffs[2] > diffs[3], ("score 9: half gap (%.2f) > quarter gap (%.2f)"):format(diffs[2], diffs[3]))
  T.check(diffs[3] > diffs[4], ("score 9: quarter gap (%.2f) > eighth gap (%.2f)"):format(diffs[3], diffs[4]))
  T.check(diffs[4] > diffs[5], ("score 9: eighth gap (%.2f) > sixteenth gap (%.2f)"):format(diffs[4], diffs[5]))
end

-- ---------------------------------------------------------------------------
-- Score 10: repeat-both with meter change at line break (1.5 gap after repeat-start dots in PDF)
-- ---------------------------------------------------------------------------
do
  local s1 = pdf_sys(10, 1)
  local s2 = pdf_sys(10, 2)
  local space = s2.space
  -- Line 1 ends with courtesy 3/4 (0.5 before staff end)
  local l1_4 = P.symbols(s1, 0xE084)
  T.equal(#l1_4, 3, "score 10 line 1: initial 4/4 + courtesy 4")
  local _, court_x2 = P.ink(l1_4[3])
  T.near((s1.x2 - court_x2) / space, 0.5, tol / space, "score 10 line 1: courtesy 3/4 ends 0.5 before staff end")
  -- Line 2 starts with clef, 3/4, repeat-start (2 dots), then e'2. at 1.5 spaces (not 2.0)
  local l2_dots = P.symbols(s2, 0xE044)
  local l2_half = P.symbols(s2, 0xE0A3)[1]
  T.equal(#l2_dots, 4, "score 10 line 2: 2 repeat-start dots + 2 repeat-end dots")
  local _, start_dot_x2 = P.ink(l2_dots[1])
  local note_x1 = P.ink(l2_half)
  T.near((note_x1 - start_dot_x2) / space, 1.5, tol / space, "score 10 line 2: 1.5 spaces from opening repeat-start dots to note")
end

T.finish("measured " .. font_name)
