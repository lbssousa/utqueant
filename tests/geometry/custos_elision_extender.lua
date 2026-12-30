-- Measures custos, elisions with ~, and melisma extenders in the PDF of
-- custos_elision_extender.tex, plus pdftotext and JSON checks.
-- Usage: texlua custos_elision_extender.lua file.pdf file.txt file.utqgeom.json font
local P = dofile((os.getenv("UTQUEANT_ROOT") or ".") .. "/tests/pdf.lua")
local T = dofile(P.root .. "/tests/lib.lua")
local json = require("utqueant.json")
local tolerance = 0.05 -- pt
local systems = P.systems(arg[1])
local copied = T.read(arg[2])
local report = json.decode(T.read(arg[3]))
local font_name = arg[4]

local leaks = {}
for _, op in ipairs(systems.leaks) do
  if op ~= "g" and op ~= "G" and op ~= "rg" and op ~= "RG" then leaks[#leaks + 1] = op end
end
T.equal(table.concat(leaks, " "), "", font_name .. ": zero graphics-state leaks")

local function extenders(sys)
  local out = {}
  for _, r in ipairs(sys.rules) do
    if P.is_extender(sys, r) then out[#out + 1] = r end
  end
  table.sort(out, function(a, b)
    if math.abs(a.y1 - b.y1) > 0.5 then return a.y1 > b.y1 end
    return a.x1 < b.x1
  end)
  return out
end

local function ledgers(sys)
  local out = {}
  for _, r in ipairs(sys.rules) do
    if r.x2 - r.x1 > r.y2 - r.y1 and not P.is_extender(sys, r) then out[#out + 1] = r end
  end
  return out
end

-- Map scores in report to consecutive slices of PDF systems
local offset = 0
local function score_systems(idx)
  local n = #report.scores[idx].systems
  local slice = {}
  for i = 1, n do slice[i] = systems[offset + i] end
  offset = offset + n
  return slice, report.scores[idx]
end

-- 1. Custos pitches, tails, accidentals, ledger lines, omitted on last line
do
  local ss = score_systems(1)
  T.equal(#ss, 6, "score 1: 6 systems")
  local cases = {
    { y = -0.5, dir = 1, acc = nil, ledgers = 0 },
    { y = 1.5, dir = -1, acc = nil, ledgers = 0 },
    { y = -1.5, dir = 1, acc = 0xE262, ledgers = 0 }, -- sharp
    { y = -3.0, dir = 1, acc = nil, ledgers = 1 },
    { y = 4.0, dir = -1, acc = nil, ledgers = 2 },
  }
  for i, c in ipairs(cases) do
    local sys = ss[i]
    local sp = sys.space
    T.equal(#sys.polygons, 1, ("score 1 line %d: 1 custos polygon"):format(i))
    local p = sys.polygons[1]
    T.near(p.x2, sys.x2 - 0.5 * sp, tolerance, ("score 1 line %d: custos right edge"):format(i))
    T.near(p.x2 - p.x1, 0.92 * sp, tolerance, ("score 1 line %d: custos width"):format(i))
    T.check(p.x2 <= sys.x2 + tolerance, ("score 1 line %d: inside x2"):format(i))
    if c.dir == 1 then
      T.near(p.y1, sys.y + (c.y - 0.40) * sp, tolerance, ("score 1 line %d: upward bottom"):format(i))
      T.near(p.y2, sys.y + (c.y + 1.15) * sp, tolerance, ("score 1 line %d: upward top"):format(i))
    else
      T.near(p.y1, sys.y + (c.y - 1.15) * sp, tolerance, ("score 1 line %d: downward bottom"):format(i))
      T.near(p.y2, sys.y + (c.y + 0.40) * sp, tolerance, ("score 1 line %d: downward top"):format(i))
    end
    -- accidental before custos
    local accs = P.symbols(sys, 0xE260, 0xE261, 0xE262)
    local near_custos = {}
    for _, g in ipairs(accs) do
      if g.x > p.x1 - 2.5 * sp then near_custos[#near_custos + 1] = g end
    end
    if c.acc then
      T.equal(#near_custos, 1, ("score 1 line %d: custos accidental present"):format(i))
      T.equal(near_custos[1].codes[1], c.acc, ("score 1 line %d: accidental code"):format(i))
      local _, ax2 = P.ink(near_custos[1])
      T.near(p.x1 - ax2, 0.2 * sp, tolerance, ("score 1 line %d: accidental gap"):format(i))
      T.near(near_custos[1].y, sys.y + c.y * sp, tolerance, ("score 1 line %d: accidental height"):format(i))
    else
      T.equal(#near_custos, 0, ("score 1 line %d: no custos accidental"):format(i))
    end
    -- ledger lines at custos
    local cl = 0
    for _, r in ipairs(ledgers(sys)) do
      if r.x1 < p.x2 and r.x2 > p.x1 then cl = cl + 1 end
    end
    T.equal(cl, c.ledgers, ("score 1 line %d: custos ledger count"):format(i))
  end
  T.equal(#ss[6].polygons, 0, "score 1 line 6: no custos on last line")
end

-- 2. One-line score with custos=true: no custos
do
  local ss = score_systems(2)
  T.equal(#ss, 1, "score 2: 1 system")
  T.equal(#ss[1].polygons, 0, "score 2: no custos on one-line score")
end

-- 3. Courtesy clef/key change + repeat-both with custos
do
  local ss = score_systems(3)
  T.equal(#ss, 3, "score 3: 3 systems")
  -- Line 1: bass clef change + F# key change + custos at bass fis (y = +1.0, NO accidental!)
  local s1 = ss[1]
  local sp = s1.space
  T.equal(#s1.polygons, 1, "score 3 line 1: 1 custos")
  local p1 = s1.polygons[1]
  T.near(p1.y1, s1.y + (1.0 - 0.40) * sp, tolerance, "score 3 line 1: custos in NEW bass clef (fis = +1.0)")
  local fclef = P.symbols(s1, 0xE07C)[1]
  local sharps = P.symbols(s1, 0xE262)
  T.check(fclef and #sharps == 1, "score 3 line 1: courtesy bass clef and F# key change (no custos accidental)")
  local _, kx2 = P.ink(sharps[1])
  T.near(p1.x1 - kx2, 1.0 * sp, tolerance, "score 3 line 1: custos 1.0 space after courtesy key change")
  -- Line 2: repeat-end closing part + natural custos for bass f (y = +1.0)
  local s2 = ss[2]
  T.equal(#s2.polygons, 1, "score 3 line 2: 1 custos")
  local p2 = s2.polygons[1]
  local nats = P.symbols(s2, 0xE261)
  T.equal(#nats, 1, "score 3 line 2: natural before custos for f in key 1")
  local ax1, ax2 = P.ink(nats[1])
  T.near(p2.x1 - ax2, 0.2 * sp, tolerance, "score 3 line 2: natural gap before custos")
  local bars2 = P.bars(s2)
  T.check(ax1 - bars2[#bars2].x2 >= 1.0 * sp - tolerance, "score 3 line 2: repeat bar clears custos accidental")
  T.equal(#ss[3].polygons, 0, "score 3 line 3: no custos on last line")
end

-- 4. Multi-line reciting note with custos
do
  local ss = score_systems(4)
  T.check(#ss >= 2, "score 4: multi-line recitation")
  local s1 = ss[1]
  local sp = s1.space
  T.equal(#s1.polygons, 1, "score 4 line 1: custos present")
  local p1 = s1.polygons[1]
  T.near(p1.y1, s1.y + (0.0 - 0.40) * sp, tolerance, "score 4 line 1: custos at repeated bes' pitch")
  local flats = P.symbols(s1, 0xE260)
  T.equal(#flats, 2, "score 4 line 1: flat on reciting note AND flat on custos")
  local _, ax2 = P.ink(flats[2])
  T.near(p1.x1 - ax2, 0.2 * sp, tolerance, "score 4 line 1: flat before custos")
  T.equal(#ss[#ss].polygons, 0, "score 4 last line: no custos")
end

-- 5. Cut slur clears custos at end of line
do
  local ss = score_systems(5)
  T.equal(#ss, 2, "score 5: 2 systems")
  local s1 = ss[1]
  local sp = s1.space
  T.equal(#s1.polygons, 1, "score 5 line 1: 1 custos")
  T.equal(#s1.curves, 1, "score 5 line 1: 1 cut slur")
  local min_dist = math.huge
  for _, pt in ipairs(P.points(s1.curves[1], 100)) do
    min_dist = math.min(min_dist, P.polygon_distance(s1.polygons[1], pt.x, pt.y))
  end
  T.check(min_dist > 0.1 * sp, ("score 5: cut slur clears custos (%.2f spaces)"):format(min_dist / sp))
  T.equal(#ss[2].polygons, 0, "score 5 line 2: no custos on last line")
end

-- 6. Elisions in ordinary syllables
do
  local ss, rep = score_systems(6)
  T.equal(#ss, 1, "score 6: 1 system")
  local sys = ss[1]
  local sp = sys.space
  -- Note heads: 1: et~in, 2: et~[i]n, 3: a~e~i, 4: \textcolor{red}{et~in}, 5: {\red et~in},
  -- 6: et~in-, 7: ter, 8-10: et~in (melisma), 11: a~b (literal), 12: a b (nobreakspace)
  local heads = P.symbols(sys, 0xE0A4)
  T.equal(#heads, 12, "score 6: 12 notes")
  -- Elision curves are below the staff (distinguished from the melisma neume slur above notes 8-10)
  local underties = {}
  for _, c in ipairs(sys.curves) do
    if c.outer[2] < sys.y - 2 * sp then underties[#underties + 1] = c end
  end
  table.sort(underties, function(a, b) return a.outer[1] < b.outer[1] end)
  -- Expected: 1 (et~in) + 1 (et~[i]n) + 2 (a~e~i) + 1 (textcolor) + 1 (fontspec red) + 1 (et~in-) + 1 (et~in melisma) = 8!
  T.equal(#underties, 8, "score 6: 8 elision undertie curves (none for \\textasciitilde or \\nobreakspace)")
  local line = P.lines(sys)[1]
  -- Check underties sit below the lyric baseline
  for i, u in ipairs(underties) do
    T.check(u.outer[2] <= line.y + 0.05 and u.outer[4] < line.y, ("score 6 undertie %d: curves below baseline"):format(i))
  end
  -- 1st syllable (et~in): centered on midpoint of 1st undertie!
  local function head_center(g) local x1, x2 = P.ink(g); return (x1 + x2) / 2 end
  local u1_mid = (underties[1].outer[1] + underties[1].outer[7]) / 2
  T.near(u1_mid, head_center(heads[1]), tolerance, "score 6: et~in centered on elision undertie")
  -- 2nd syllable (et~[i]n): manual [i] overrides elision (undertie is LEFT of note center!)
  local u2_mid = (underties[2].outer[1] + underties[2].outer[7]) / 2
  T.check(u2_mid < head_center(heads[2]) - 1.0, "score 6: et~[i]n manual [i] overrides elision centering")
  -- 3rd syllable (a~e~i): centered on FIRST elision (underties[3])!
  local u3_mid = (underties[3].outer[1] + underties[3].outer[7]) / 2
  T.near(u3_mid, head_center(heads[3]), tolerance, "score 6: a~e~i centered on first elision")
  -- 4th & 5th: \textcolor{red}{et~in} and {\red et~in} both draw red undertie!
  T.equal(underties[5].colour, "1 0 0", "score 6: \\textcolor{red} colours elision curve")
  T.equal(underties[6].colour, "1 0 0", "score 6: fontspec Color=FF0000 colours elision curve")
  -- 6th: normal black after red (no colour leak!)
  T.check(underties[7].colour ~= "1 0 0", "score 6: colour does not leak after red elision")
  -- JSON center_rule checks
  local syl_rules = {}
  for _, obj in ipairs(rep.systems[1].objects) do
    if obj.role == "syllable" then syl_rules[#syl_rules + 1] = obj.center_rule end
  end
  T.equal(syl_rules[1], "elision", "score 6 JSON: et~in has center_rule=elision")
  T.equal(syl_rules[2], "manual/glyphs", "score 6 JSON: et~[i]n has center_rule=manual/glyphs")
  T.equal(syl_rules[3], "elision", "score 6 JSON: a~e~i has center_rule=elision")
  -- Melisma extender on et~in (notes 8-10)
  local exts6 = extenders(sys)
  T.equal(#exts6, 1, "score 6: et~in over 3 notes gets melisma extender")
  -- pdftotext copies U+203F cleanly as et‿in
  T.check(copied:find("et\u{203F}in", 1, true) ~= nil, "pdftotext copies elision as et‿in")
  T.check(copied:find("a\u{203F}e\u{203F}i", 1, true) ~= nil, "pdftotext copies multiple elisions as a‿e‿i")
  T.check(copied:find("a~b", 1, true) ~= nil, "pdftotext keeps literal \\textasciitilde as a~b")
end

-- 7. Elision with lyric-centering=syllable
do
  local ss = score_systems(7)
  local sys = ss[1]
  local sp = sys.space
  local head = P.symbols(sys, 0xE0A4)[1]
  local hx1, hx2 = P.ink(head)
  local hmid = (hx1 + hx2) / 2
  local u = sys.curves[1]
  local umid = (u.outer[1] + u.outer[7]) / 2
  -- In "abracadabra~x", the undertie is far to the right of the syllable middle!
  T.check(umid > hmid + 2 * sp, "score 7: lyric-centering=syllable centers whole syllable, not undertie")
end

-- 8. ~ stays non-breaking space on reciting notes, bar texts, and marks
do
  local ss = score_systems(8)
  T.check(#ss >= 2, "score 8: reciting note breaks across lines in narrow minipage")
  for i, sys in ipairs(ss) do
    local underties = 0
    for _, c in ipairs(sys.curves) do
      if c.outer[2] < sys.y - 2 * sys.space then underties = underties + 1 end
    end
    T.equal(underties, 0, ("score 8 line %d: zero elision curves on reciting note, bar text, or mark"):format(i))
  end
  -- Verify no line broke inside "Dóminus~Dómino" (both words stay on line 1)
  local l1_text = P.lines(ss[1])[1].text
  T.check(l1_text:find("DóminusDómino", 1, true) ~= nil, "score 8: ~ prevents break between Dóminus and Dómino")
end

-- 9. Melisma extenders: basic, hyphenated, wide omitted, bar text split
do
  local ss = score_systems(9)
  local sys = ss[1]
  local sp = sys.space
  local exts = extenders(sys)
  -- 1 for "a" (notes 1-3) + 0 for "Ky-" + 0 for "strengths" + 2 for "a" split by "ij." = 3 extenders!
  T.equal(#exts, 3, "score 9: 3 extender segments (1 for a, 2 split around ij.)")
  local line = P.lines(sys)[1]
  for i, e in ipairs(exts) do
    T.near(e.y1, line.y, tolerance, ("score 9 ext %d: sits on baseline"):format(i))
    T.near(e.y2 - e.y1, 0.07 * sp, tolerance, ("score 9 ext %d: thickness 0.07 spaces"):format(i))
  end
  -- First extender ends at right ink of 3rd note
  local heads = P.symbols(sys, 0xE0A4)
  local _, n3x2 = P.ink(heads[3])
  T.near(exts[1].x2, n3x2, tolerance, "score 9 ext 1: ends at right ink of note 3")
  -- Split extenders around "ij." clear "ij." by 0.15 spaces on both sides
  local ij_pos = line.text:find("ij.", 1, true)
  T.check(ij_pos ~= nil, "score 9: ij. present on baseline")
  local ij_left = line.chars[ij_pos].glyph.x
  local ij_last = line.chars[ij_pos + 2].glyph
  local ij_right = ij_last.x + ij_last.width
  T.near(exts[2].x2, ij_left - 0.15 * sp, tolerance, "score 9 ext 2: stops 0.15 spaces before ij.")
  T.near(exts[3].x1, ij_right + 0.15 * sp, tolerance, "score 9 ext 3: resumes 0.15 spaces after ij.")
end

-- 10. Multi-line melisma extender across breaks
do
  local ss = score_systems(10)
  T.equal(#ss, 3, "score 10: 3 systems")
  local sp = ss[1].space
  for i = 1, 3 do
    local exts = extenders(ss[i])
    T.equal(#exts, 1, ("score 10 line %d: 1 extender"):format(i))
    local heads = P.symbols(ss[i], 0xE0A4)
    local h1x1 = P.ink(heads[1])
    local _, hnx2 = P.ink(heads[#heads])
    T.near(exts[1].x2, hnx2, tolerance, ("score 10 line %d: ends at last note right ink"):format(i))
    if i > 1 then
      T.near(exts[1].x1, h1x1, tolerance, ("score 10 line %d: continuation starts at first note left ink"):format(i))
    end
  end
end

-- 11. Multi-stanza independent extenders
do
  local ss = score_systems(11)
  local sys = ss[1]
  local exts = extenders(sys)
  local lines = P.lines(sys)
  T.equal(#lines, 2, "score 11: 2 stanza baselines")
  T.equal(#exts, 2, "score 11: 2 extenders (one per stanza)")
  T.near(exts[1].y1, lines[1].y, tolerance, "score 11: stanza 1 extender on baseline 1")
  T.near(exts[2].y1, lines[2].y, tolerance, "score 11: stanza 2 extender on baseline 2")
end

-- 12. melisma-extender=false suppresses all extenders
do
  local ss = score_systems(12)
  T.equal(#extenders(ss[1]), 0, "score 12: melisma-extender=false draws zero extenders")
end

T.equal(offset, #systems, "all systems checked")
T.finish("custos_elision_extender " .. font_name)
