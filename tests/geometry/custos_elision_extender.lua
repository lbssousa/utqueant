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
  -- Note heads: 1: et~in, 2: et~[i]n, 3: a~e~i, 4: \textcolor{red}{et~in}, 5: {\red et~in},
  -- 6: et~in-, 7: ter, 8-10: et~in (melisma), 11: mathsurround et~in, 12: a~b (literal), 13: a b (nobreakspace)
  local heads = P.symbols(sys, 0xE0A4)
  T.equal(#heads, 13, "score 6: 13 notes")
  local ties = P.ties(sys)
  -- Expected: 1 (et~in) + 1 (et~[i]n) + 2 (a~e~i) + 1 (textcolor) + 1 (fontspec red) + 1 (et~in-) + 1 (et~in melisma) + 1 (mathsurround) = 9!
  T.equal(#ties, 9, "score 6: 9 elision undertie glyphs (none for \\textasciitilde or \\nobreakspace)")
  local line = P.lines(sys)[1]
  local em = line.glyphs[1].size -- 10 pt in EB Garamond
  -- Check underties are \smile (0x5E), scaled to 0.7em, shifted -1ex below the lyric baseline
  for i, u in ipairs(ties) do
    T.equal(u.glyph, 0x5E, ("score 6 undertie %d: \\smile glyph"):format(i))
    T.near(u.width, 0.7 * em, tolerance, ("score 6 undertie %d: width 0.7em"):format(i))
    T.check(u.y < line.y - 2.0, ("score 6 undertie %d: shifted below baseline"):format(i))
  end
  -- Check net advance width of undertie between 't' and 'i' in first syllable "et~in" is 0.20em
  local t_glyph, i_glyph = line.glyphs[2], line.glyphs[4] -- e, t, [space=‿], i, n
  T.near(i_glyph.x - (t_glyph.x + t_glyph.width), 0.20 * em, tolerance, "score 6: net advance width of undertie is 0.20em")
  -- 1st syllable (et~in): centered on midpoint of 1st undertie!
  local function head_center(g) local x1, x2 = P.ink(g); return (x1 + x2) / 2 end
  local function tie_mid(g) return g.x + g.width / 2 end
  T.near(tie_mid(ties[1]), head_center(heads[1]), tolerance, "score 6: et~in centered on elision undertie")
  -- 2nd syllable (et~[i]n): manual [i] overrides elision (undertie is LEFT of note center!)
  T.check(tie_mid(ties[2]) < head_center(heads[2]) - 1.0, "score 6: et~[i]n manual [i] overrides elision centering")
  -- 3rd syllable (a~e~i): centered on FIRST elision (ties[3])!
  T.near(tie_mid(ties[3]), head_center(heads[3]), tolerance, "score 6: a~e~i centered on first elision")
  -- 4th & 5th: \textcolor{red}{et~in} and {\red et~in} both draw red undertie!
  T.equal(ties[5].colour, "1 0 0", "score 6: \\textcolor{red} colours elision glyph")
  T.equal(ties[6].colour, "1 0 0", "score 6: fontspec Color=FF0000 colours elision glyph")
  -- 6th: normal black after red (no colour leak!)
  T.check(ties[7].colour ~= "1 0 0", "score 6: colour does not leak after red elision")
  -- 9th: nonzero \mathsurround does not distort width or centering!
  T.near(ties[9].width, 0.7 * em, tolerance, "score 6: nonzero \\mathsurround keeps 0.7em width")
  T.near(tie_mid(ties[9]), head_center(heads[11]), tolerance, "score 6: nonzero \\mathsurround keeps exact centering")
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
  local ties = P.ties(sys)
  T.equal(#ties, 1, "score 7: 1 undertie glyph")
  local umid = ties[1].x + ties[1].width / 2
  -- In "abracadabra~x", the undertie is far to the right of the syllable middle!
  T.check(umid > hmid + 2 * sp, "score 7: lyric-centering=syllable centers whole syllable, not undertie")
end

-- 8. ~ stays non-breaking space on reciting notes, bar texts, and marks
do
  local ss = score_systems(8)
  T.check(#ss >= 2, "score 8: reciting note breaks across lines in narrow minipage")
  for i, sys in ipairs(ss) do
    T.equal(#P.ties(sys), 0, ("score 8 line %d: zero elision glyphs on reciting note, bar text, or mark"):format(i))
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

-- 13. lyric-tie=overtie, explicit \utqundertie and \utqdoubletie, and colour propagation
do
  local ss, rep = score_systems(13)
  local sys = ss[1]
  local heads = P.symbols(sys, 0xE0A4)
  local line = P.lines(sys)[1]
  local em = line.glyphs[1].size
  local ties = P.ties(sys)
  local function head_center(g) local x1, x2 = P.ink(g); return (x1 + x2) / 2 end
  local function tie_mid(g) return g.x + g.width / 2 end
  T.equal(#ties, 6, "score 13: 6 tie glyphs (3 overties + 1 undertie + 2 for doubletie)")
  -- 1..3: overties (\frown, above baseline)
  for i = 1, 3 do
    T.equal(ties[i].glyph, 0x5F, ("score 13 tie %d: \\frown glyph"):format(i))
    T.near(ties[i].width, 0.7 * em, tolerance, ("score 13 tie %d: width 0.7em"):format(i))
    T.check(ties[i].y > line.y + 2.0, ("score 13 tie %d: shifted above baseline"):format(i))
    T.near(tie_mid(ties[i]), head_center(heads[i]), tolerance, ("score 13 tie %d: centered on notehead"):format(i))
  end
  T.equal(ties[2].colour, "1 0 0", "score 13: \\textcolor{red} colours overtie")
  T.equal(ties[3].colour, "1 0 0", "score 13: fontspec Color=FF0000 colours overtie")
  -- 4: explicit \utqundertie (black, below baseline)
  T.equal(ties[4].glyph, 0x5E, "score 13 tie 4: \\utqundertie draws \\smile")
  T.check(ties[4].y < line.y - 2.0, "score 13 tie 4: below baseline")
  T.check(ties[4].colour ~= "1 0 0", "score 13 tie 4: no colour leak after red overtie")
  T.near(tie_mid(ties[4]), head_center(heads[4]), tolerance, "score 13 tie 4: centered on notehead")
  -- 5 & 6: explicit \utqdoubletie (\smile below + \frown above at exact same x)
  T.equal(ties[5].glyph, 0x5E, "score 13 tie 5: doubletie lower \\smile")
  T.equal(ties[6].glyph, 0x5F, "score 13 tie 6: doubletie upper \\frown")
  T.near(ties[5].x, ties[6].x, tolerance, "score 13 doubletie: \\smile and \\frown aligned at same x")
  T.check(ties[5].y < line.y - 2.0 and ties[6].y > line.y + 2.0, "score 13 doubletie: spans below and above baseline")
  T.near(tie_mid(ties[5]), head_center(heads[5]), tolerance, "score 13 doubletie: centered on notehead")
  -- JSON source texts reflect actual tie characters
  local sources = {}
  for _, obj in ipairs(rep.systems[1].objects) do
    if obj.role == "syllable" then
      sources[#sources + 1] = obj.text
      T.equal(obj.center_rule, "elision", "score 13 JSON: center_rule=elision for " .. obj.text)
    end
  end
  T.equal(sources[1], "et\u{2040}in", "score 13 JSON: overtie source is et⁀in")
  T.equal(sources[4], "a\u{203F}e", "score 13 JSON: undertie source is a‿e")
  T.equal(sources[5], "a\u{2040}\u{203F}e", "score 13 JSON: doubletie source is a⁀‿e")
end

-- 14. lyric-tie=doubletie, explicit \utqovertie, and colour propagation
do
  local ss = score_systems(14)
  local sys = ss[1]
  local heads = P.symbols(sys, 0xE0A4)
  local line = P.lines(sys)[1]
  local ties = P.ties(sys)
  local function head_center(g) local x1, x2 = P.ink(g); return (x1 + x2) / 2 end
  local function tie_mid(g) return g.x + g.width / 2 end
  T.equal(#ties, 7, "score 14: 7 tie glyphs (3 doubleties + 1 overtie)")
  -- 1-2: black doubletie; 3-4: \textcolor{red} doubletie; 5-6: fontspec red doubletie; 7: black overtie
  T.equal(ties[3].colour .. "|" .. ties[4].colour, "1 0 0|1 0 0", "score 14: \\textcolor{red} colours both arcs of doubletie")
  T.equal(ties[5].colour .. "|" .. ties[6].colour, "1 0 0|1 0 0", "score 14: fontspec Color=FF0000 colours both arcs of doubletie")
  T.equal(ties[7].glyph, 0x5F, "score 14 tie 7: explicit \\utqovertie draws \\frown")
  T.check(ties[7].colour ~= "1 0 0", "score 14 tie 7: no colour leak after red doubletie")
  T.near(tie_mid(ties[7]), head_center(heads[4]), tolerance, "score 14 tie 7: centered on notehead")
  T.check(copied:find("et\u{2040}in", 1, true) ~= nil, "pdftotext copies overtie as et⁀in")
  T.check(copied:find("et\u{2040}\u{203F}in", 1, true) ~= nil, "pdftotext copies doubletie as et⁀‿in")
end

-- 15. Multi-stanza clearance with overtie, undertie and doubletie
do
  local ss = score_systems(15)
  local sys = ss[1]
  local lines = P.lines(sys)
  T.equal(#lines, 2, "score 15: 2 stanza baselines")
  local ties = P.ties(sys)
  T.equal(#ties, 5, "score 15: 5 tie glyphs across both stanzas")
  -- Stanza 1 undertie y (lowest point of stanza 1) stays above stanza 2 overtie (highest point of stanza 2)
  local s1_low, s2_high = math.huge, -math.huge
  for _, g in ipairs(ties) do
    if math.abs(g.y - lines[1].y) < math.abs(g.y - lines[2].y) then
      s1_low = math.min(s1_low, g.y)
    else
      s2_high = math.max(s2_high, g.y + 0.35 * g.size)
    end
  end
  T.check(s1_low > s2_high, ("score 15: stanza 1 undertie clears stanza 2 overtie (%.2f > %.2f)"):format(s1_low, s2_high))
end

-- 16. Running text and utqverses page: explicit tie commands work, ~ stays non-breaking space
do
  local pages = P.pages(arg[1])
  local last_page = pages[#pages]
  local ties = P.ties(last_page)
  -- Running text: 1 + 1 + 2 = 4; utqverses: 1 + 1 + 2 = 4 (and 0 for Verse~space!)
  T.equal(#ties, 8, "running text + utqverses: 8 tie glyphs (none for ~ in utqverses)")
  T.check(copied:find("Running: et\u{203F}in et\u{2040}in et\u{2040}\u{203F}in", 1, true) ~= nil,
    "pdftotext copies running text ties")
  T.check(copied:find("Verse space et\u{203F}in et\u{2040}in et\u{2040}\u{203F}in.", 1, true) ~= nil,
    "pdftotext copies utqverses ties and keeps ~ as space")
end

T.equal(offset, #systems, "all systems checked")
T.finish("custos_elision_extender " .. font_name)
