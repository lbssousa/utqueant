-- Verifies automatic and manual beaming directly in the PDF and JSON report for Bravura and Leland.
-- Usage: texlua tests/geometry/beams.lua file.pdf file.utqgeom.json font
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

-- Zero graphics-state leaks in PDF
T.equal(#systems.leaks, 0, font_name .. ": zero graphics-state leaks in PDF")
T.equal(#report.scores, 12, font_name .. ": 12 scores in JSON report")

-- Helper: map JSON score/system index to PDF system and JSON system
local function pdf_sys(score_idx, sys_idx)
  local idx = 0
  for i = 1, score_idx - 1 do idx = idx + #report.scores[i].systems end
  return systems[idx + (sys_idx or 1)], report.scores[score_idx].systems[sys_idx or 1]
end

-- Helper: find all stems in PDF system
local function pdf_stems(sys)
  local stem_w = font.defaults.stemThickness * sys.space
  local out = {}
  for _, r in ipairs(sys.rules) do
    local w, h = r.x2 - r.x1, r.y2 - r.y1
    if h > w and math.abs(w - stem_w) <= tol and h >= 2.0 * sys.space then
      out[#out + 1] = r
    end
  end
  table.sort(out, function(a, b) return a.x1 < b.x1 end)
  return out
end

-- Helper: find all flags in PDF system
local function pdf_flags(sys)
  return P.symbols(sys, 0xE240, 0xE241, 0xE242, 0xE243, 0xE244, 0xE245, 0xE246, 0xE247)
end

-- Helper: verify every beam polygon in a system:
--  * 4 corners, vertical left and right edges, exact beamThickness
--  * stems intersecting it never overshoot past the slanted outer edge
--  * zero collision with noteheads, dots, accidentals, bar strokes, marks, and lyrics
local function verify_beams_in_pdf(sys, js, label)
  local space = sys.space
  local bt = font.defaults.beamThickness * space
  local stems = pdf_stems(sys)
  local heads = P.symbols(sys, 0xE0A2, 0xE0A3, 0xE0A4)
  local dots = P.symbols(sys, 0xE1E7)
  local accs = P.symbols(sys, 0xE260, 0xE261, 0xE262, 0xE263, 0xE264)

  -- Count JSON beam ops to ensure 1-to-1 match with PDF polygons
  local jbeams = {}
  for _, op in ipairs(js.objects) do
    if op.role == "beam" then jbeams[#jbeams + 1] = op end
  end
  T.equal(#sys.polygons, #jbeams, label .. ": PDF beam polygon count matches JSON")

  for i, poly in ipairs(sys.polygons) do
    local c = poly.corners
    T.equal(#c, 4, label .. " beam " .. i .. ": 4 corners")
    -- Vertical left and right ends: c[1].x == c[4].x and c[2].x == c[3].x
    T.near(c[1][1], c[4][1], tol, label .. " beam " .. i .. ": vertical left end")
    T.near(c[2][1], c[3][1], tol, label .. " beam " .. i .. ": vertical right end")
    -- Exact vertical thickness at both ends
    local t_left = math.abs(c[1][2] - c[4][2])
    local t_right = math.abs(c[2][2] - c[3][2])
    T.near(t_left, bt, tol, label .. " beam " .. i .. ": left vertical thickness == beamThickness")
    T.near(t_right, bt, tol, label .. " beam " .. i .. ": right vertical thickness == beamThickness")
    -- Parallelogram: equal slope on outer and inner edges
    local dx = c[2][1] - c[1][1]
    T.check(dx > 0, label .. " beam " .. i .. ": positive horizontal width")
    local slope_o = (c[2][2] - c[1][2]) / dx
    local slope_i = (c[3][2] - c[4][2]) / dx
    T.near(slope_o, slope_i, 0.005, label .. " beam " .. i .. ": parallel top and bottom edges")

    -- Check stems that join a primary beam (level 1): no overshoot past slanted outer edge
    local jb = jbeams[i]
    if jb and jb.beam_level == 1 then
      local up = jb.direction == "up"
      local y_outer_at = function(x)
        return c[1][2] + slope_o * (x - c[1][1])
      end
      local joined = 0
      for _, st in ipairs(stems) do
        if st.x1 >= poly.x1 - tol and st.x2 <= poly.x2 + tol then
          local yo_l, yo_r = y_outer_at(st.x1), y_outer_at(st.x2)
          if up then
            T.check(st.y2 <= math.min(yo_l, yo_r) + tol, label .. " beam " .. i .. ": up-stem does not overshoot outer edge")
            T.check(st.y2 >= math.min(yo_l, yo_r) - bt - tol, label .. " beam " .. i .. ": up-stem joins inside beam")
          else
            T.check(st.y1 >= math.max(yo_l, yo_r) - tol, label .. " beam " .. i .. ": down-stem does not overshoot outer edge")
            T.check(st.y1 <= math.max(yo_l, yo_r) + bt + tol, label .. " beam " .. i .. ": down-stem joins inside beam")
          end
          joined = joined + 1
        end
      end
      T.check(joined >= 2, label .. " beam " .. i .. ": primary beam joins at least 2 stems (got " .. joined .. ")")
    end

    -- Zero collisions between beam polygon and noteheads, dots, accidentals
    local function check_clear(glyphs, kind)
      for _, g in ipairs(glyphs) do
        local gx1, gx2, gy1, gy2 = P.ink(g)
        if gx2 > poly.x1 - 0.1 and gx1 < poly.x2 + 0.1 then
          -- Sample corners & center of glyph box against polygon
          local pts = {
            { gx1, gy1 }, { gx2, gy1 }, { gx2, gy2 }, { gx1, gy2 },
            { (gx1 + gx2) / 2, (gy1 + gy2) / 2 },
          }
          for _, pt in ipairs(pts) do
            T.check(P.polygon_distance(poly, pt[1], pt[2]) > 0.05,
              label .. " beam " .. i .. ": clears " .. kind)
          end
        end
      end
    end
    check_clear(heads, "notehead")
    check_clear(dots, "dot")
    check_clear(accs, "accidental")

    -- Zero collision with lyrics and marks (text glyphs)
    for _, g in ipairs(sys.text) do
      if #g.codes > 0 then
        local tx1, tx2 = P.text_edges(g)
        if tx2 > poly.x1 and tx1 < poly.x2 then
          T.check(g.y + 0.7 * g.size < poly.y1 or g.y - 0.25 * g.size > poly.y2,
            label .. " beam " .. i .. ": clears text glyph")
        end
      end
    end
  end
  return jbeams
end

-- ---------------------------------------------------------------------------
-- Score 1: 4/4 grouping, slopes, concavity, accidentals, marks, lyrics
-- ---------------------------------------------------------------------------
do
  local sys, js = pdf_sys(1, 1)
  local jbeams = verify_beams_in_pdf(sys, js, "score 1 (4/4)")
  -- Bar 1: 4+4 pure 8ths (2 primary beams).
  -- Bar 2: 4 pure 8ths in [0, 1/2) (1 primary beam, concave -> slope 0),
  --        [1/2, 3/4) has 8+16+16 (1 primary + 1 secondary), [3/4, 1) has 8+8 (1 primary).
  -- Total: 5 primary + 1 secondary = 6 beams, 0 flags!
  T.equal(#pdf_flags(sys), 0, "score 1: 0 flags on beamed notes in PDF")
  T.equal(#jbeams, 6, "score 1: 5 primary + 1 secondary beam in PDF")
  local prim = {}
  for _, b in ipairs(jbeams) do if b.beam_level == 1 then prim[#prim + 1] = b end end
  T.equal(#prim, 5, "score 1: 5 primary beams")
  T.check(prim[1].slope > 0, "score 1: ascending 4-note beam has positive slope")
  T.check(prim[2].slope < 0, "score 1: descending 4-note beam has negative slope")
  T.near(prim[3].slope, 0, 1e-6, "score 1: concave group (e' a' f' g') is horizontal")
  -- Lyrics sit below lowest downward beam
  local lines = P.lines(sys)
  T.check(#lines >= 2, "score 1: mark 'Fine' above and lyric baseline below")
end

-- ---------------------------------------------------------------------------
-- Score 2: 3/4 (2+2+2) vs 6/8 (3+3, six 16ths 2+2+2, interior beamlets)
-- ---------------------------------------------------------------------------
do
  local sys, js = pdf_sys(2, 1)
  local jbeams = verify_beams_in_pdf(sys, js, "score 2 (3/4 vs 6/8)")
  T.equal(#pdf_flags(sys), 0, "score 2: 0 flags in PDF")
  local prim, sec, frac = 0, 0, {}
  for _, b in ipairs(jbeams) do
    if b.beam_level == 1 then prim = prim + 1
    elseif b.fractional then frac[#frac + 1] = b.fractional
    else sec = sec + 1 end
  end
  -- 3/4: 3 primary; 6/8 m1: 2 primary; 6/8 m2: 1 primary (6x16th) + 3 secondary (2+2+2) + 1 primary (8.+16+8) + 1 left frac;
  -- 6/8 m3: 1 primary (8+16+8.) + 1 right frac. Total: 8 primary, 3 secondary, 2 fractional (left, right).
  T.equal(prim, 8, "score 2: 8 primary beams (3 in 3/4 + 5 in 6/8)")
  T.equal(sec, 3, "score 2: 3 secondary beams (2+2+2 for six 16ths in 6/8)")
  T.equal(table.concat(frac, ","), "left,right", "score 2: interior beamlets point left then right")
end

-- ---------------------------------------------------------------------------
-- Score 3: 2/4, C|, 5/8, 7/8
-- ---------------------------------------------------------------------------
do
  local sys, js = pdf_sys(3, 1)
  local jbeams = verify_beams_in_pdf(sys, js, "score 3 (2/4, C|, 5/8, 7/8)")
  T.equal(#pdf_flags(sys), 0, "score 3: 0 flags in PDF")
  local prim, sec = 0, 0
  for _, b in ipairs(jbeams) do
    if b.beam_level == 1 then prim = prim + 1 else sec = sec + 1 end
  end
  -- 2/4: 1 primary (4 eighths); C|: 1 primary (8 sixteenths) + 2 secondary (4+4);
  -- 5/8: 2 primary (3+2); 7/8: 3 primary (3+2+2). Total: 7 primary, 2 secondary.
  T.equal(prim, 7, "score 3: 7 primary beams across 2/4, C|, 5/8, 7/8")
  T.equal(sec, 2, "score 3: 2 secondary beams in C| (4+4)")
end

-- ---------------------------------------------------------------------------
-- Score 4: Pickup (\partial{4.} in 4/4) with marks and lyrics
-- ---------------------------------------------------------------------------
do
  local sys, js = pdf_sys(4, 1)
  local jbeams = verify_beams_in_pdf(sys, js, "score 4 (pickup)")
  T.equal(#pdf_flags(sys), 0, "score 4: 0 flags in PDF")
  -- Pickup: 1 primary (3 eighths); Bar 1: 1 primary (4 eighths) + 1 primary (8.+16) + 1 left frac
  T.equal(#jbeams, 4, "score 4: 3 primary + 1 fractional beamlet")
  T.equal(jbeams[4].fractional, "left", "score 4: 8.+16 beamlet points left")
end

-- ---------------------------------------------------------------------------
-- Score 5: Secondary beams, fractional beamlets, 32nds, 64ths, far-ledger reach
-- ---------------------------------------------------------------------------
do
  local sys, js = pdf_sys(5, 1)
  local jbeams = verify_beams_in_pdf(sys, js, "score 5 (beamlets & 32/64)")
  T.equal(#pdf_flags(sys), 0, "score 5: 0 flags in PDF")
  local levels = { 0, 0, 0, 0 }
  local fracs = {}
  for _, b in ipairs(jbeams) do
    levels[b.beam_level] = levels[b.beam_level] + 1
    if b.fractional then fracs[#fracs + 1] = b.fractional end
  end
  T.check(levels[1] == 8 and levels[2] >= 7 and levels[3] == 3 and levels[4] == 1,
    ("score 5: beam levels 1..4 present (%d,%d,%d,%d)"):format(levels[1], levels[2], levels[3], levels[4]))
  T.equal(table.concat(fracs, ","), "left,right,right,left", "score 5: fractional beamlet directions")

  -- Verify exact vertical spacing between adjacent beam levels in PDF (beamThickness + beamSpacing)
  local step = (font.defaults.beamThickness + font.defaults.beamSpacing) * sys.space
  local lvl4_first
  for _, b in ipairs(jbeams) do
    if b.beam_level == 4 then lvl4_first = b.first end
  end
  local lvl_polys = {}
  for i, b in ipairs(jbeams) do
    if b.first == lvl4_first then lvl_polys[b.beam_level] = sys.polygons[i] end
  end
  T.check(lvl_polys[1] and lvl_polys[2] and lvl_polys[3] and lvl_polys[4],
    "score 5: all 4 beam levels found for 64th group in PDF")
  if lvl_polys[1] and lvl_polys[2] and lvl_polys[3] and lvl_polys[4] then
    for k = 2, 4 do
      local dy = math.abs(lvl_polys[k].corners[1][2] - lvl_polys[k - 1].corners[1][2])
      T.near(dy, step, tol, "score 5: level " .. k .. " offset from level " .. (k - 1) .. " == beamThickness + beamSpacing")
    end
  end

  -- Check low-ledger pair (c8 d8) and high-ledger pair (e'''8 d'''8) reach centre line y=0 in PDF
  local low_idx, high_idx
  local prim_n = 0
  for i, b in ipairs(jbeams) do
    if b.beam_level == 1 then
      prim_n = prim_n + 1
      if prim_n == 6 then low_idx = i end
      if prim_n == 8 then high_idx = i end
    end
  end
  local p_lo, p_hi = sys.polygons[low_idx], sys.polygons[high_idx]
  T.check(p_lo.corners[1][2] >= sys.y - tol and p_lo.corners[2][2] >= sys.y - tol,
    "score 5: low-ledger beam outer edge reaches centre line y=0 in PDF")
  T.check(p_hi.corners[1][2] <= sys.y + tol and p_hi.corners[2][2] <= sys.y + tol,
    "score 5: high-ledger beam outer edge reaches centre line y=0 in PDF")
end

-- ---------------------------------------------------------------------------
-- Score 6: Manual beam=cross + beam=none
-- ---------------------------------------------------------------------------
do
  local sys, js = pdf_sys(6, 1)
  local jbeams = verify_beams_in_pdf(sys, js, "score 6 (manual beam & beam=none)")
  -- cross (3 notes) + auto pair (c''8 b'8) = 2 primary beams; d''8 (beam=none) = 1 flag!
  T.equal(#jbeams, 2, "score 6: 2 beams (manual cross + auto pair)")
  T.equal(jbeams[1].manual, "cross", "score 6: first beam is manual 'cross'")
  T.equal(#pdf_flags(sys), 1, "score 6: 1 flag on beam=none note in PDF")
end

-- ---------------------------------------------------------------------------
-- Score 7: auto-beam=false with selective manual beam=m1
-- ---------------------------------------------------------------------------
do
  local sys, js = pdf_sys(7, 1)
  local jbeams = verify_beams_in_pdf(sys, js, "score 7 (auto-beam=false)")
  T.equal(#jbeams, 1, "score 7: only manual beam=m1 drawn under auto-beam=false")
  T.equal(jbeams[1].manual, "m1", "score 7: beam is manual 'm1'")
  T.equal(#pdf_flags(sys), 3, "score 7: 3 un-beamed eighths have flags in PDF")
end

-- ---------------------------------------------------------------------------
-- Score 8: Line-break beam splits (3+1 with singleton flag, and 2+2 independent beams)
-- ---------------------------------------------------------------------------
do
  local s1, j1 = pdf_sys(8, 1)
  local s2, j2 = pdf_sys(8, 2)
  local s3, j3 = pdf_sys(8, 3)
  verify_beams_in_pdf(s1, j1, "score 8 line 1")
  verify_beams_in_pdf(s2, j2, "score 8 line 2")
  verify_beams_in_pdf(s3, j3, "score 8 line 3")
  -- Line 1: g'8 a'8 b'8 (3 beamed, 0 flags)
  T.equal(#s1.polygons, 1, "score 8 line 1: 1 beam for 3 eighths")
  T.equal(#pdf_flags(s1), 0, "score 8 line 1: 0 flags")
  -- Line 2: c''8 (singleton in [0, 1/2) -> 1 flag!) + d''8 c''8 (first 2 of [1/2, 1) -> 1 beam!)
  T.equal(#s2.polygons, 1, "score 8 line 2: 1 beam for d''8 c''8")
  T.equal(#pdf_flags(s2), 1, "score 8 line 2: 1 flag on line-break singleton c''8 in PDF")
  -- Line 3: b'8 a'8 (remaining 2 of [1/2, 1) -> 1 beam, 0 flags!)
  T.equal(#s3.polygons, 1, "score 8 line 3: 1 beam for b'8 a'8")
  T.equal(#pdf_flags(s3), 0, "score 8 line 3: 0 flags")
end

-- ---------------------------------------------------------------------------
-- Score 9: Sloped beams clearing tall accidentals + 16+16.+32+16 beamlet + manual 2-note 16th across beat
-- ---------------------------------------------------------------------------
do
  local sys, js = pdf_sys(9, 1)
  local jbeams = verify_beams_in_pdf(sys, js, "score 9 (acc clearance, 32nd beamlet, manual 16th)")
  -- Verify 16+16.+32+16 level-3 beamlet points left
  local found_l3_left = false
  for _, b in ipairs(jbeams) do
    if b.beam_level == 3 and b.fractional == "left" then found_l3_left = true end
  end
  T.check(found_l3_left, "score 9: 16+16.+32+16 level-3 fractional beamlet points left")
  -- Verify manual beam 'm2' has full level 1 and full level 2 (0 fractional stubs!)
  local m2_l1, m2_l2, m2_frac = 0, 0, 0
  for _, b in ipairs(jbeams) do
    if b.manual == "m2" then
      if b.beam_level == 1 then m2_l1 = m2_l1 + 1 end
      if b.beam_level == 2 then m2_l2 = m2_l2 + 1 end
      if b.fractional then m2_frac = m2_frac + 1 end
    end
  end
  T.equal(m2_l1, 1, "score 9: manual 2-note 16th has 1 primary beam")
  T.equal(m2_l2, 1, "score 9: manual 2-note 16th has 1 full secondary beam")
  T.equal(m2_frac, 0, "score 9: manual 2-note 16th has 0 fractional stubs")
end

-- ---------------------------------------------------------------------------
-- Score 10: 6/4 compound meter keeps 4 sixteenths connected at level 2 across 1/4
-- ---------------------------------------------------------------------------
do
  local sys, js = pdf_sys(10, 1)
  local jbeams = verify_beams_in_pdf(sys, js, "score 10 (6/4 secondary)")
  local l1, l2 = 0, 0
  for _, b in ipairs(jbeams) do
    if b.beam_level == 1 then l1 = l1 + 1
    elseif b.beam_level == 2 then l2 = l2 + 1 end
  end
  T.equal(l1, 1, "score 10: 6/4 has 1 primary beam")
  T.equal(l2, 1, "score 10: 6/4 has 1 connected level-2 beam across 4 sixteenths (not split 2+2)")
end

-- ---------------------------------------------------------------------------
-- Score 11: Forced-break singleton with custos=true preserves custos_gap >= 1.0 in PDF
-- ---------------------------------------------------------------------------
do
  local s1 = pdf_sys(11, 1)
  local dots = P.symbols(s1, 0xE1E7)
  T.equal(#dots, 1, "score 11 line 1: dotted 8th singleton dot present")
  T.equal(#pdf_flags(s1), 1, "score 11 line 1: forced-break singleton gets flag")
  T.equal(#s1.polygons, 1, "score 11 line 1: 1 custos polygon")
  local _, dot_x2 = P.ink(dots[1])
  local custos_x1 = s1.polygons[1].x1
  T.check(custos_x1 - dot_x2 >= 1.0 * s1.space - tol,
    ("score 11 line 1: custos gap %.3f pt >= 1.0 space (%.3f pt) in PDF"):format(custos_x1 - dot_x2, s1.space))
end

-- ---------------------------------------------------------------------------
-- Score 12: Tight automatic mid-measure break preserves line_right >= 1.0 in PDF
-- ---------------------------------------------------------------------------
do
  local nsys = #report.scores[12].systems
  T.check(nsys >= 2, "score 12: tight width causes automatic mid-measure break")
  for i = 1, nsys do
    local sys, js = pdf_sys(12, i)
    verify_beams_in_pdf(sys, js, "score 12 line " .. i)
    local max_x2 = 0
    for _, g in ipairs(sys.music) do
      local _, gx2 = P.ink(g)
      max_x2 = math.max(max_x2, gx2)
    end
    for _, st in ipairs(pdf_stems(sys)) do
      max_x2 = math.max(max_x2, st.x2)
    end
    T.check(sys.x2 - max_x2 >= 1.0 * sys.space - tol,
      ("score 12 line %d: right margin %.3f pt >= 1.0 space (%.3f pt) in PDF"):format(i, sys.x2 - max_x2, sys.space))
  end
end

T.finish("beams " .. font_name)
