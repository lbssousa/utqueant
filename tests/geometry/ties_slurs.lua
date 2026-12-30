-- Verifies ties (with accidental carry-over) and measured slurs directly in the PDF
-- and JSON report for both Bravura and Leland.
-- Usage: texlua tests/geometry/ties_slurs.lua file.pdf file.utqgeom.json font
local P = dofile((os.getenv("UTQUEANT_ROOT") or ".") .. "/tests/pdf.lua")
local T = dofile(P.root .. "/tests/lib.lua")
local json = require("utqueant.json")
local smufl = require("utqueant.smufl")

local pdf_path, json_path, font_name = arg[1], arg[2], arg[3]
local systems = P.systems(pdf_path)
local report = json.decode(T.read(json_path))
local tol = 0.05 -- pt

kpse.set_program_name("luatex")
local meta_path
for _, fn in ipairs(smufl.metadata_names(font_name)) do
  meta_path = kpse.find_file(fn, "tex")
  if meta_path then break end
end
local font = smufl.from_metadata(T.read(assert(meta_path, font_name)))
local glyph_distance = P.glyph_distance(font_name)

-- Zero graphics-state leaks in PDF
T.equal(#systems.leaks, 0, font_name .. ": zero graphics-state leaks in PDF")
T.equal(#report.scores, 11, font_name .. ": 11 scores in JSON report")

local function pdf_sys(score_idx, sys_idx)
  local idx = 0
  for i = 1, score_idx - 1 do idx = idx + #report.scores[i].systems end
  return systems[idx + (sys_idx or 1)], report.scores[score_idx].systems[sys_idx or 1]
end

local function curve_thicknesses(curve)
  local pts = P.points(curve, 100)
  local half = #pts / 2
  local function dist(k)
    return math.sqrt((pts[k].x - pts[half + k].x) ^ 2 + (pts[k].y - pts[half + k].y) ^ 2)
  end
  return dist(1), dist(51), dist(half), pts
end

local function point_to_box_dist(px, py, x1, x2, y1, y2)
  local dx = math.max(x1 - px, px - x2, 0)
  local dy = math.max(y1 - py, py - y2, 0)
  return math.sqrt(dx * dx + dy * dy)
end

local function pdf_stems(sys)
  local stem_w = font.defaults.stemThickness * sys.space
  local out = {}
  for _, r in ipairs(sys.rules) do
    local w, h = r.x2 - r.x1, r.y2 - r.y1
    if h > w and math.abs(w - stem_w) <= tol and h >= 2.0 * sys.space then
      out[#out + 1] = r
    end
  end
  return out
end

-- Check curve thicknesses & operators for every tie/slur in a system, matching JSON order.
local function check_system_curves(sys, js, label)
  local space = sys.space
  local jcurves = {}
  for _, op in ipairs(js.objects) do
    if op.role == "tie" or op.role == "slur" then jcurves[#jcurves + 1] = op end
  end
  T.equal(#sys.curves, #jcurves, label .. ": PDF curve count matches JSON")
  for i, curve in ipairs(sys.curves) do
    local jc = jcurves[i]
    local clabel = ("%s curve %d (%s)"):format(label, i, jc and jc.role or "?")
    T.equal(curve.operators, "m c l c h ", clabel .. ": pure PDF path operators")
    local t1, tm, t2, pts = curve_thicknesses(curve)
    local exp_end = (jc.role == "tie" and font.defaults.tieEndpointThickness or font.defaults.slurEndpointThickness) * space
    local exp_mid = (jc.role == "tie" and font.defaults.tieMidpointThickness or font.defaults.slurMidpointThickness) * space
    T.near(t1, exp_end, tol, clabel .. ": start thickness")
    T.near(t2, exp_end, tol, clabel .. ": end thickness")
    T.near(tm, exp_mid, tol, clabel .. ": midpoint thickness")
    -- Verify curve direction in PDF matches JSON `below`
    local y_ends = ((curve.outer[2] + curve.inner[2]) + (curve.outer[8] + curve.inner[8])) / 4
    local y_mid = (pts[51].y + pts[152].y) / 2
    if jc.below then
      T.check(y_mid < y_ends, clabel .. ": arches downward (below) in PDF")
    else
      T.check(y_mid > y_ends, clabel .. ": arches upward (above) in PDF")
    end
  end
  return jcurves
end

-- Check that a slur curve clears all noteheads, dots, accidentals, stems, flags,
-- beam polygons, and texts in the PDF.
local function check_slur_clearance(sys, curve, label)
  local space = sys.space
  local pts = P.points(curve, 80)
  local heads = P.symbols(sys, 0xE0A2, 0xE0A3, 0xE0A4)
  local dots = P.symbols(sys, 0xE1E7)
  local accs = P.symbols(sys, 0xE260, 0xE261, 0xE262, 0xE263, 0xE264)
  local flags = P.symbols(sys, 0xE240, 0xE241, 0xE242, 0xE243, 0xE244, 0xE245, 0xE246, 0xE247)
  local stems = pdf_stems(sys)

  local min_head, min_dot, min_acc, min_flag, min_stem, min_beam = math.huge, math.huge, math.huge, math.huge, math.huge, math.huge
  for _, p in ipairs(pts) do
    for _, g in ipairs(heads) do min_head = math.min(min_head, glyph_distance(g, space, p.x, p.y)) end
    for _, g in ipairs(dots) do
      local x1, x2, y1, y2 = P.ink(g)
      min_dot = math.min(min_dot, point_to_box_dist(p.x, p.y, x1, x2, y1, y2))
    end
    for _, g in ipairs(accs) do min_acc = math.min(min_acc, glyph_distance(g, space, p.x, p.y)) end
    for _, g in ipairs(flags) do
      local x1, x2, y1, y2 = P.ink(g)
      min_flag = math.min(min_flag, point_to_box_dist(p.x, p.y, x1, x2, y1, y2))
    end
    for _, st in ipairs(stems) do
      min_stem = math.min(min_stem, point_to_box_dist(p.x, p.y, st.x1, st.x2, st.y1, st.y2))
    end
    for _, poly in ipairs(sys.polygons) do
      min_beam = math.min(min_beam, P.polygon_distance(poly, p.x, p.y))
    end
  end
  T.check(min_head > 0.08 * space, ("%s: clears noteheads (%.2f sp)"):format(label, min_head / space))
  T.check(min_dot > 0.08 * space, ("%s: clears dots (%.2f sp)"):format(label, min_dot / space))
  T.check(min_acc > 0.08 * space, ("%s: clears accidentals (%.2f sp)"):format(label, min_acc / space))
  T.check(min_flag > 0.08 * space, ("%s: clears flags (%.2f sp)"):format(label, min_flag / space))
  T.check(min_stem > 0.08 * space, ("%s: clears stems (%.2f sp)"):format(label, min_stem / space))
  T.check(min_beam > 0.08 * space, ("%s: clears beams (%.2f sp)"):format(label, min_beam / space))
end

-- Check that a tie curve clears all noteheads, dots, accidentals, flags, and courtesy clefs in the PDF.
local function check_tie_clearance(sys, curve, label)
  local space = sys.space
  local pts = P.points(curve, 60)
  local heads = P.symbols(sys, 0xE0A2, 0xE0A3, 0xE0A4)
  local dots = P.symbols(sys, 0xE1E7)
  local accs = P.symbols(sys, 0xE260, 0xE261, 0xE262, 0xE263, 0xE264)
  local flags = P.symbols(sys, 0xE240, 0xE241, 0xE242, 0xE243, 0xE244, 0xE245, 0xE246, 0xE247)
  local clefs = P.symbols(sys, 0xE07A, 0xE07B, 0xE07C)
  local min_head, min_dot, min_acc, min_flag, min_clef = math.huge, math.huge, math.huge, math.huge, math.huge
  for _, p in ipairs(pts) do
    for _, g in ipairs(heads) do min_head = math.min(min_head, glyph_distance(g, space, p.x, p.y)) end
    for _, g in ipairs(dots) do
      local x1, x2, y1, y2 = P.ink(g)
      min_dot = math.min(min_dot, point_to_box_dist(p.x, p.y, x1, x2, y1, y2))
    end
    for _, g in ipairs(accs) do min_acc = math.min(min_acc, glyph_distance(g, space, p.x, p.y)) end
    for _, g in ipairs(flags) do
      local x1, x2, y1, y2 = P.ink(g)
      min_flag = math.min(min_flag, point_to_box_dist(p.x, p.y, x1, x2, y1, y2))
    end
    for _, g in ipairs(clefs) do
      local x1, x2, y1, y2 = P.ink(g)
      min_clef = math.min(min_clef, point_to_box_dist(p.x, p.y, x1, x2, y1, y2))
    end
  end
  T.check(min_head > 0.06 * space, ("%s: tie clears noteheads (%.2f sp)"):format(label, min_head / space))
  T.check(min_dot > 0.06 * space, ("%s: tie clears dots (%.2f sp)"):format(label, min_dot / space))
  T.check(min_acc > 0.06 * space, ("%s: tie clears accidentals (%.2f sp)"):format(label, min_acc / space))
  T.check(min_flag > 0.06 * space, ("%s: tie clears flags (%.2f sp)"):format(label, min_flag / space))
  T.check(min_clef > 0.06 * space, ("%s: tie clears clef changes (%.2f sp)"):format(label, min_clef / space))
end

-- ---------------------------------------------------------------------------
-- Score 1: Tie sides, chains, dotted ties, whole notes, explicit override
-- ---------------------------------------------------------------------------
do
  local sys, js = pdf_sys(1, 1)
  local jcurves = check_system_curves(sys, js, "score 1")
  -- 10 ties: u1->u2, d1->d2, op1->op2, ch1->ch2, ch2->ch3, dt1->dt2, dt3->dt4, fa1->fa2, w1->w2, wl1->wl2
  T.equal(#jcurves, 10, "score 1: 10 ties in PDF")
  local by_first = {}
  for i, jc in ipairs(jcurves) do
    by_first[jc.first] = jc
    check_tie_clearance(sys, sys.curves[i], "score 1 tie " .. jc.first)
  end
  T.check(by_first.u1.below == true, "score 1: up-stem tie below")
  T.check(not by_first.d1.below, "score 1: down-stem tie above")
  T.check(not by_first.op1.below, "score 1: opposing-stems tie above")
  T.check(by_first.ch1.below == true and by_first.ch2.below == true, "score 1: 3-note tie chain both below")
  T.check(by_first.dt1.below == true, "score 1: dotted g'4.~ tie below")
  T.check(not by_first.dt3.below, "score 1: dotted b'4.~ tie above")
  T.check(not by_first.fa1.below, "score 1: forced tie=above on up-stem")
  T.check(not by_first.w1.below, "score 1: whole note y=0 tie above")
  T.check(by_first.wl1.below == true, "score 1: whole note y<0 tie below")
end

-- ---------------------------------------------------------------------------
-- Score 2: Ties across barlines (same line accidental carry-over & key change)
-- ---------------------------------------------------------------------------
do
  local sys, js = pdf_sys(2, 1)
  local jcurves = check_system_curves(sys, js, "score 2")
  T.equal(#jcurves, 3, "score 2: 3 cross-barline ties in PDF")
  for i, jc in ipairs(jcurves) do
    check_tie_clearance(sys, sys.curves[i], "score 2 tie " .. jc.first)
  end
  -- Accidentals in PDF:
  -- sharps: 2 (bar 1 fis'4~, omitted on bar 2 tied fis'4, printed on bar 2 untied fis'4)
  -- flats: 3 (bar 2 bes'4~, key-change -1 flat, omitted on bar 3 tied bes'2., printed on bar 4 bes'1 after key 0!)
  -- naturals: 1 (key-change back to 0)
  T.equal(#P.symbols(sys, 0xE262), 2, "score 2: 2 sharps in PDF (omitted on tied fis', printed on untied fis')")
  T.equal(#P.symbols(sys, 0xE260), 3, "score 2: 3 flats in PDF (bes'4~, key-change -1, and bes'1 after key 0)")
  T.equal(#P.symbols(sys, 0xE261), 1, "score 2: 1 natural in PDF (key-change to 0)")
end

-- ---------------------------------------------------------------------------
-- Score 3: Forced line breaks across ties (barline break vs mid-measure break)
-- ---------------------------------------------------------------------------
do
  T.equal(#report.scores[3].systems, 4, "score 3: 4 systems")
  local s1, j1 = pdf_sys(3, 1)
  local s2, j2 = pdf_sys(3, 2)
  local s3, j3 = pdf_sys(3, 3)
  local s4, j4 = pdf_sys(3, 4)

  local jc1 = check_system_curves(s1, j1, "score 3 line 1")
  local jc2 = check_system_curves(s2, j2, "score 3 line 2")
  local jc3 = check_system_curves(s3, j3, "score 3 line 3")
  local jc4 = check_system_curves(s4, j4, "score 3 line 4")

  T.equal(#jc1, 1, "score 3 line 1: 1 outgoing tie")
  T.equal(jc1[1].cut, "right", "score 3 line 1: cut='right'")
  T.equal(#jc2, 1, "score 3 line 2: 1 incoming tie")
  T.equal(jc2[1].cut, "left", "score 3 line 2: cut='left'")
  T.equal(jc1[1].below, jc2[1].below, "score 3 barline-break tie halves share side")

  T.equal(#jc3, 1, "score 3 line 3: 1 outgoing mid-measure tie")
  T.equal(jc3[1].cut, "right", "score 3 line 3: cut='right'")
  T.equal(#jc4, 1, "score 3 line 4: 1 incoming mid-measure tie")
  T.equal(jc4[1].cut, "left", "score 3 line 4: cut='left'")
  T.equal(jc3[1].below, jc4[1].below, "score 3 mid-measure tie halves share side")

  -- Accidental counts in PDF:
  -- Line 1: 1 sharp (fis'4~)
  -- Line 2: 2 sharps (reprinted on tied fis'4 AND printed on untied fis'4!)
  -- Line 3: 1 sharp (cis'4~)
  -- Line 4: 1 sharp (reprinted on tied cis'4; OMITTED on untied cis'4 in same measure!)
  T.equal(#P.symbols(s1, 0xE262), 1, "score 3 line 1: 1 sharp in PDF")
  T.equal(#P.symbols(s2, 0xE262), 2, "score 3 line 2: 2 sharps in PDF (reprinted + untied after barline)")
  T.equal(#P.symbols(s3, 0xE262), 1, "score 3 line 3: 1 sharp in PDF")
  T.equal(#P.symbols(s4, 0xE262), 1, "score 3 line 4: 1 sharp in PDF (reprinted; mid-measure untied omitted)")

  -- Verify reprinted sharp on line 2 starts 2.0 spaces after clef, and incoming tie clears it
  local clef2 = P.symbols(s2, 0xE050)[1]
  local sharp2 = P.symbols(s2, 0xE262)[1]
  local _, clef2_x2 = P.ink(clef2)
  local sharp2_x1 = P.ink(sharp2)
  T.near((sharp2_x1 - clef2_x2) / s2.space, 2.0, tol / s2.space, "score 3 line 2: reprinted sharp 2.0 spaces after clef")
  check_tie_clearance(s2, s2.curves[1], "score 3 line 2 incoming tie")
  check_tie_clearance(s4, s4.curves[1], "score 3 line 4 incoming tie")
end

-- ---------------------------------------------------------------------------
-- Score 4: Automatic line break across tie with reprinted accidental & custos=true
-- ---------------------------------------------------------------------------
do
  local nsys = #report.scores[4].systems
  T.check(nsys >= 2, "score 4: automatic break produces >= 2 systems")
  local found_reprint = false
  for si = 1, nsys do
    local sys, js = pdf_sys(4, si)
    local jcurves = check_system_curves(sys, js, "score 4 line " .. si)
    for ci, jc in ipairs(jcurves) do
      check_tie_clearance(sys, sys.curves[ci], "score 4 line " .. si .. " tie")
      if jc.cut == "left" then
        found_reprint = true
        -- Verify reprinted sharp exists on this line and clears clef by 2.0
        local sharps = P.symbols(sys, 0xE262)
        T.check(#sharps >= 1, "score 4 line " .. si .. ": reprinted sharp in PDF")
        local clef = P.symbols(sys, 0xE050)[1]
        local _, cx2 = P.ink(clef)
        local sx1 = P.ink(sharps[1])
        T.near((sx1 - cx2) / sys.space, 2.0, tol / sys.space, "score 4 line " .. si .. ": reprinted sharp 2.0 after clef")
        -- Previous line must have custos + custos-accidental with custos_gap >= 1.0
        local prev_sys, prev_js = pdf_sys(4, si - 1)
        local has_custos, has_cacc = false, false
        for _, op in ipairs(prev_js.objects) do
          if op.role == "custos" then has_custos = true end
          if op.role == "custos-accidental" then has_cacc = true end
        end
        T.check(has_custos and has_cacc, "score 4 line " .. (si - 1) .. ": custos with sharp accidental")
        -- Outgoing tie on previous line clears custos accidental in PDF
        local prev_sharps = P.symbols(prev_sys, 0xE262)
        if #prev_sharps >= 2 and #prev_sys.curves >= 1 then
          local cacc_x1 = P.ink(prev_sharps[#prev_sharps])
          local tie_right = math.max(prev_sys.curves[#prev_sys.curves].outer[7], prev_sys.curves[#prev_sys.curves].inner[7])
          T.check(tie_right < cacc_x1 - 0.1 * prev_sys.space, "score 4 outgoing tie clears custos accidental")
        end
      end
    end
  end
  T.check(found_reprint, "score 4: found auto-broken tie with reprinted sharp")
end

-- ---------------------------------------------------------------------------
-- Score 5: Measured slurs (sides, sloped beam clearance, flags/dots/accidentals)
-- ---------------------------------------------------------------------------
do
  local sys, js = pdf_sys(5, 1)
  local jcurves = check_system_curves(sys, js, "score 5")
  T.equal(#jcurves, 6, "score 5: 6 measured slurs in PDF")
  local by_first = {}
  for i, jc in ipairs(jcurves) do
    by_first[jc.first] = jc
    check_slur_clearance(sys, sys.curves[i], "score 5 slur " .. jc.first)
  end
  T.check(by_first.su1.below == true, "score 5: all up-stems slur below")
  T.check(not by_first.sd1.below, "score 5: all down-stems slur above")
  T.check(not by_first.sm1.below, "score 5: mixed-stems slur above")
  T.check(not by_first.sb1.below, "score 5: explicit side=above over up-stem beam")
  T.check(by_first.db1.below == true, "score 5: explicit side=below under down-stem beam")
  T.check(not by_first.fl1.below, "score 5: mixed flagged/dotted/accidental slur above")
end

-- ---------------------------------------------------------------------------
-- Score 6: Vocal melisma slurs, tie+melisma clearance, lyric ~ elision, marks & lyrics
-- ---------------------------------------------------------------------------
do
  local sys, js = pdf_sys(6, 1)
  local jcurves = check_system_curves(sys, js, "score 6")
  -- Ties: et~in (g'4~ g'4) + Glo- (g'4~ g'8) = 2 ties
  -- Slurs: Glo- (auto melisma g'4..a'8) + ri- (auto melisma a'8..b'8) + a (explicit g'4..a'4) + la (explicit c'4..f'4) = 4 slurs
  local ties, slurs = {}, {}
  for i, jc in ipairs(jcurves) do
    if jc.role == "tie" then ties[#ties + 1] = { jc = jc, curve = sys.curves[i] }
    else slurs[#slurs + 1] = { jc = jc, curve = sys.curves[i] } end
  end
  T.equal(#ties, 2, "score 6: 2 ties in PDF")
  T.equal(#slurs, 4, "score 6: 4 slurs in PDF (none on pure-tie et~in, no dup on explicit a)")

  -- Verify Glo- melisma slur clears Glo- tie curve in the PDF!
  local glo_tie, glo_slur = ties[2].curve, slurs[1].curve
  local t_pts = P.points(glo_tie, 50)
  local s_pts = P.points(glo_slur, 50)
  local min_ts = math.huge
  for _, tp in ipairs(t_pts) do
    for _, sp in ipairs(s_pts) do
      local d = math.sqrt((tp.x - sp.x) ^ 2 + (tp.y - sp.y) ^ 2)
      if d < min_ts then min_ts = d end
    end
  end
  T.check(min_ts > 0.10 * sys.space, ("score 6: melisma slur clears tie curve in PDF (%.2f sp)"):format(min_ts / sys.space))

  for i, item in ipairs(slurs) do
    check_slur_clearance(sys, item.curve, "score 6 slur " .. i)
  end

  -- Lyrics clear the lowest curve (c'4..f'4 low slur)
  local lines = P.lines(sys)
  local min_curve_y = math.huge
  for _, c in ipairs(sys.curves) do
    for _, pt in ipairs(P.points(c, 40)) do min_curve_y = math.min(min_curve_y, pt.y) end
  end
  local lyric_line = lines[#lines]
  T.check(lyric_line.y + 0.5 * lyric_line.glyphs[1].size < min_curve_y, "score 6: lyrics sit cleanly below lowest curve")
end

-- ---------------------------------------------------------------------------
-- Score 7: Cross-barline & 3-line measured slur with courtesy meter change
-- ---------------------------------------------------------------------------
do
  T.equal(#report.scores[7].systems, 3, "score 7: 3 systems")
  local s1, j1 = pdf_sys(7, 1)
  local s2, j2 = pdf_sys(7, 2)
  local s3, j3 = pdf_sys(7, 3)

  local jc1 = check_system_curves(s1, j1, "score 7 line 1")
  local jc2 = check_system_curves(s2, j2, "score 7 line 2")
  local jc3 = check_system_curves(s3, j3, "score 7 line 3")

  T.equal(jc1[1].cut, "right", "score 7 line 1: cut='right'")
  T.equal(jc2[1].cut, "both", "score 7 line 2: cut='both'")
  T.equal(jc3[1].cut, "left", "score 7 line 3: cut='left'")
  T.check(jc1[1].below and jc2[1].below and jc3[1].below, "score 7: all 3 slur segments curve below")

  -- Line 2 starts 0.8 spaces after clef + meter 3/4; line 3 starts 0.8 spaces after clef
  local m2_4 = P.symbols(s2, 0xE084)[1]
  local _, m2_x2 = P.ink(m2_4)
  local c2_x1 = (s2.curves[1].outer[1] + s2.curves[1].inner[1]) / 2
  T.near((c2_x1 - m2_x2) / s2.space, 0.8, tol / s2.space, "score 7 line 2: cut slur starts 0.8 after meter")

  local clef3 = P.symbols(s3, 0xE050)[1]
  local _, clef3_x2 = P.ink(clef3)
  local c3_x1 = (s3.curves[1].outer[1] + s3.curves[1].inner[1]) / 2
  T.near((c3_x1 - clef3_x2) / s3.space, 0.8, tol / s3.space, "score 7 line 3: cut slur starts 0.8 after clef")

  -- Check clearance on all 3 lines (including line 1 courtesy meter 3/4!)
  check_slur_clearance(s1, s1.curves[1], "score 7 line 1")
  check_slur_clearance(s2, s2.curves[1], "score 7 line 2")
  check_slur_clearance(s3, s3.curves[1], "score 7 line 3")
  local court3 = P.symbols(s1, 0xE083)[1]
  local court4 = P.symbols(s1, 0xE084)[3]
  local cx1, cx2, _, _ = P.ink(court4)
  local _, _, cy1, cy2 = P.ink(court4)
  local _, _, cy3_1, cy3_2 = P.ink(court3)
  local min_court = math.huge
  for _, p in ipairs(P.points(s1.curves[1], 80)) do
    min_court = math.min(min_court, point_to_box_dist(p.x, p.y, cx1, cx2, math.min(cy1, cy3_1), math.max(cy2, cy3_2)))
  end
  T.check(min_court > 0.08 * s1.space, ("score 7 line 1: cut slur clears courtesy meter (%.2f sp)"):format(min_court / s1.space))
end

-- ---------------------------------------------------------------------------
-- Score 8: Flagged-note ties (syncopated auto opposing + explicit tie=above) & net-no-op key change
-- ---------------------------------------------------------------------------
do
  local sys, js = pdf_sys(8, 1)
  local jcurves = check_system_curves(sys, js, "score 8")
  T.equal(#jcurves, 3, "score 8: 3 ties in PDF")
  for i, jc in ipairs(jcurves) do
    check_tie_clearance(sys, sys.curves[i], "score 8 tie " .. jc.first)
  end
  T.check(not jcurves[1].below, "score 8: syncopated opposing-stem tie curves above")
  T.check(not jcurves[2].below, "score 8: explicit tie=above on flagged note curves above")
  -- Net-no-op \key{2} \key{0} emits 0 key-change signs and only 1 sharp (on nk1, omitted on tied nk2)
  T.equal(#P.symbols(sys, 0xE262), 1, "score 8: only 1 sharp in PDF (no spurious sharp after net-no-op key change)")
  T.equal(#P.symbols(sys, 0xE261), 0, "score 8: 0 naturals in PDF (no key-change signs)")
end

-- ---------------------------------------------------------------------------
-- Score 9: repeat-both with tied accidental across break
-- ---------------------------------------------------------------------------
do
  T.equal(#report.scores[9].systems, 2, "score 9: 2 systems")
  local s1, j1 = pdf_sys(9, 1)
  local s2, j2 = pdf_sys(9, 2)
  local jc1 = check_system_curves(s1, j1, "score 9 line 1")
  local jc2 = check_system_curves(s2, j2, "score 9 line 2")
  T.equal(jc1[1].cut, "right", "score 9 line 1: cut='right'")
  T.equal(jc2[1].cut, "left", "score 9 line 2: cut='left'")
  T.equal(#P.symbols(s1, 0xE262), 1, "score 9 line 1: 1 sharp in PDF")
  T.equal(#P.symbols(s2, 0xE262), 1, "score 9 line 2: reprinted sharp after repeat-start in PDF")
  check_tie_clearance(s1, s1.curves[1], "score 9 line 1")
  check_tie_clearance(s2, s2.curves[1], "score 9 line 2")
end

-- ---------------------------------------------------------------------------
-- Score 10: tight-width outgoing half-tie clearing augmentation dot
-- ---------------------------------------------------------------------------
do
  T.equal(#report.scores[10].systems, 2, "score 10: 2 systems")
  local s1, j1 = pdf_sys(10, 1)
  local s2, j2 = pdf_sys(10, 2)
  check_system_curves(s1, j1, "score 10 line 1")
  check_system_curves(s2, j2, "score 10 line 2")
  check_tie_clearance(s1, s1.curves[1], "score 10 line 1 tight dotted tie")
  check_tie_clearance(s2, s2.curves[1], "score 10 line 2")
end

-- ---------------------------------------------------------------------------
-- Score 11: tight-width outgoing half-tie clearing courtesy bass clef
-- ---------------------------------------------------------------------------
do
  T.equal(#report.scores[11].systems, 2, "score 11: 2 systems")
  local s1, j1 = pdf_sys(11, 1)
  local s2, j2 = pdf_sys(11, 2)
  check_system_curves(s1, j1, "score 11 line 1")
  check_system_curves(s2, j2, "score 11 line 2")
  check_tie_clearance(s1, s1.curves[1], "score 11 line 1 tight courtesy-clef tie")
  check_tie_clearance(s2, s2.curves[1], "score 11 line 2")
end

T.finish("ties_slurs " .. font_name)
