-- Measures additional notes (parentheses, normal & small, scaled font coexistence),
-- accent signs & curly braces, and part names directly in the PDF of psalm_signs.tex.
-- Usage: texlua psalm_signs.lua file.pdf font
local P = dofile((os.getenv("UTQUEANT_ROOT") or ".") .. "/tests/pdf.lua")
local T = dofile(P.root .. "/tests/lib.lua")
local json = require("utqueant.json")
local tolerance = 0.05 -- pt
local systems = P.systems(arg[1])
local at = 0
local function following(label)
  at = at + 1
  return T.check(systems[at], ("%d, %s: missing"):format(at, label)) and systems[at]
end

local defaults, bboxes
do
  kpse.set_program_name("luatex")
  for _, file in ipairs { arg[2] .. ".json", arg[2]:lower() .. "_metadata.json" } do
    local path = kpse.find_file(file, "tex")
    if path then
      local data = json.decode(T.read(path))
      defaults, bboxes = data.engravingDefaults, data.glyphBBoxes
    end
  end
end

local function polygons_by_kind(system)
  local accents, braces = {}, {}
  for _, p in ipairs(system.polygons) do
    if #p.corners == 4 then accents[#accents + 1] = p
    elseif #p.corners > 20 then braces[#braces + 1] = p end
  end
  table.sort(accents, function(a, b) return a.x1 < b.x1 end)
  table.sort(braces, function(a, b) return a.x1 < b.x1 end)
  return accents, braces
end

-- 1. Two stanzas: auto normal, auto small, parentheses small
do
  -- 1a: auto, normal -> 1 pair of parentheses (on note 2), all notes normal size
  local s1 = following("auto normal")
  local heads = P.symbols(s1, 0xE0A4)
  local lp, rp = P.symbols(s1, 0xE0F5), P.symbols(s1, 0xE0F6)
  local staff_size = 4 * s1.space
  T.equal(#heads, 4, "auto normal: 4 noteheads")
  T.equal(#lp .. " " .. #rp, "1 1", "auto normal: 1 parenthesized note (partial stanza)")
  T.near(heads[2].size, staff_size, tolerance, "auto normal: additional note has normal size")
  T.near(lp[1].size, staff_size, tolerance, "auto normal: left paren has normal size")
  T.near(rp[1].size, staff_size, tolerance, "auto normal: right paren has normal size")
  local _, lp_x2 = P.ink(lp[1])
  local h_x1, h_x2 = P.ink(heads[2])
  local rp_x1 = P.ink(rp[1])
  T.near(h_x1 - lp_x2, 0.08 * s1.space, tolerance, "auto normal: left paren gap")
  T.near(rp_x1 - h_x2, 0.08 * s1.space, tolerance, "auto normal: right paren gap")

  -- 1b: auto, small -> note 2 parenthesized at 0.75, note 3 ordinary at 1.0
  local s2 = following("auto small")
  heads = P.symbols(s2, 0xE0A4)
  lp, rp = P.symbols(s2, 0xE0F5), P.symbols(s2, 0xE0F6)
  T.equal(#lp .. " " .. #rp, "1 1", "auto small: only partial note is parenthesized")
  T.near(heads[2].size, 0.75 * staff_size, tolerance, "auto small: parenthesized note at 0.75")
  T.near(lp[1].size, 0.75 * staff_size, tolerance, "auto small: left paren at 0.75")
  T.near(rp[1].size, 0.75 * staff_size, tolerance, "auto small: right paren at 0.75")
  T.near(heads[3].size, staff_size, tolerance, "auto small: fully-sung additional note stays normal size")

  -- 1c: parentheses, small -> both note 2 and note 3 parenthesized at 0.75
  local s3 = following("parentheses small")
  heads = P.symbols(s3, 0xE0A4)
  lp, rp = P.symbols(s3, 0xE0F5), P.symbols(s3, 0xE0F6)
  T.equal(#lp .. " " .. #rp, "2 2", "parentheses small: both additional notes parenthesized")
  T.near(heads[2].size, 0.75 * staff_size, tolerance, "parentheses small: note 2 at 0.75")
  T.near(heads[3].size, 0.75 * staff_size, tolerance, "parentheses small: note 3 at 0.75")
  T.near(heads[1].size, staff_size, tolerance, "parentheses small: ordinary note 1 at 1.0")
end

-- 2. Parentheses ink spacing: clef_right, accidental gap, word_gap, line_right
do
  local sys = following("parentheses ink spacing")
  local clef = P.symbols(sys, 0xE050)[1]
  local lp, rp = P.symbols(sys, 0xE0F5), P.symbols(sys, 0xE0F6)
  local sharp = P.symbols(sys, 0xE262)[1]
  local _, clef_x2 = P.ink(clef)
  local lp1_x1 = P.ink(lp[1])
  local _, rp1_x2 = P.ink(rp[1])
  local acc_x1, acc_x2 = P.ink(sharp)
  local lp2_x1 = P.ink(lp[2])
  local _, rp2_x2 = P.ink(rp[2])
  local lp3_x1 = P.ink(lp[3])
  local _, rp3_x2 = P.ink(rp[3])
  T.near(lp1_x1 - clef_x2, 2.0 * sys.space, tolerance, "clef_right to left parenthesis")
  T.near(acc_x1 - rp1_x2, 3.3 * sys.space, tolerance, "word_gap from right paren to next accidental")
  T.near(lp2_x1 - acc_x2, 0.2 * sys.space, tolerance, "accidental sits 0.2 spaces left of left parenthesis")
  T.near(lp3_x1 - rp2_x2, 3.3 * sys.space, tolerance, "word_gap from right paren to next left paren")
  T.near(sys.x2 - rp3_x2, 1.0 * sys.space, tolerance, "line_right from right paren to end of staff")
end

-- 3. Ledger lines on normal and small parenthesized notes (above and below staff)
for _, case in ipairs { { "ledger normal", 1 }, { "ledger small", 0.75 } } do
  local sys = following(case[1])
  local heads = P.symbols(sys, 0xE0A4)
  local ext = defaults.legerLineExtension * sys.space
  for i, h in ipairs(heads) do
    local hx1, hx2 = P.ink(h)
    local ledgers = {}
    for _, r in ipairs(sys.rules) do
      if not P.is_extender(sys, r) and r.x2 - r.x1 > 2 * (r.y2 - r.y1) and r.x1 < hx2 and r.x2 > hx1 then ledgers[#ledgers + 1] = r end
    end
    T.equal(#ledgers, 1, case[1] .. ": note " .. i .. " has 1 ledger line")
    if ledgers[1] then
      T.near(ledgers[1].x1, hx1 - ext, tolerance, case[1] .. ": note " .. i .. " ledger left")
      T.near(ledgers[1].x2, hx2 + ext, tolerance, case[1] .. ": note " .. i .. " ledger right")
    end
  end
end

-- 4. Coexistence of treble_8 clef change and small (0.75) epenthesis in one score
do
  local sys = following("treble_8 + small epenthesis")
  local staff_size = 4 * sys.space
  local clef_change = P.symbols(sys, 0xE052)[1]
  local heads = P.symbols(sys, 0xE0A4)
  local lp = P.symbols(sys, 0xE0F5)[1]
  local normal_h = bboxes.gClef.bBoxNE[2] - bboxes.gClef.bBoxSW[2]
  local change_h = bboxes.gClefChange.bBoxNE[2] - bboxes.gClefChange.bBoxSW[2]
  local expected_clef_size = staff_size * (change_h / normal_h)
  T.check(clef_change ~= nil, "treble_8 clef change glyph present")
  T.near(clef_change.size, expected_clef_size, tolerance, "treble_8 clef change keeps its own scale")
  T.near(heads[2].size, 0.75 * staff_size, tolerance, "small epenthesis keeps 0.75 scale alongside treble_8")
  T.near(lp.size, 0.75 * staff_size, tolerance, "small parenthesis keeps 0.75 scale alongside treble_8")
  T.near(heads[1].size, staff_size, tolerance, "ordinary note keeps 1.0 scale")
  T.near(heads[3].size, staff_size, tolerance, "ordinary note after change keeps 1.0 scale")
end

-- 5. Single accent and curly brace spanning parentheses at both ends
do
  local sys = following("accent and brace")
  local accents, braces = polygons_by_kind(sys)
  local heads = P.symbols(sys, 0xE0A4)
  local lp, rp = P.symbols(sys, 0xE0F5), P.symbols(sys, 0xE0F6)
  T.equal(#braces, 1, "one curly brace")
  T.equal(#accents, 2, "two accents (one single, one over brace; none inside brace)")
  local h1_x1, h1_x2 = P.ink(heads[1])
  local lp_x1 = P.ink(lp[1])
  local _, rp_x2 = P.ink(rp[2])
  -- brace spans left paren of note 2 to right paren of note 4
  T.near(braces[1].x1, lp_x1, tolerance, "brace starts at left parenthesis ink")
  T.near(braces[1].x2, rp_x2, tolerance, "brace ends at right parenthesis ink")
  -- shared bottom level of single accent and brace
  T.near(accents[1].y1, braces[1].y1, tolerance, "single accent and brace share bottom height")
  -- single accent centered over note 1; brace accent centered over brace
  T.near((accents[1].x1 + accents[1].x2) / 2, (h1_x1 + h1_x2) / 2 + 0.05 * sys.space, tolerance, "single accent centered over note 1")
  T.near((accents[2].x1 + accents[2].x2) / 2, (braces[1].x1 + braces[1].x2) / 2 + 0.05 * sys.space, tolerance, "brace accent centered over brace")
  T.check(accents[2].y1 > braces[1].y2 + 0.1 * sys.space, "brace accent clears brace tip")
end

-- 6. Shared height clearing high note with ledger lines
do
  local sys = following("high note clearance")
  local accents = polygons_by_kind(sys)
  local heads = P.symbols(sys, 0xE0A4)
  local _, _, _, h2_y2 = P.ink(heads[2])
  T.equal(#accents, 2, "two accents on high-note line")
  T.near(accents[1].y1, accents[2].y1, tolerance, "both accents share raised height")
  T.check(accents[2].y1 >= h2_y2 + 0.6 * sys.space - tolerance, "accents clear high note c'''")
end

-- 7. Clearing neume slur above and phrasing slur above
for _, label in ipairs { "neume slur above", "phrasing slur above" } do
  local sys = following(label)
  local _, braces = polygons_by_kind(sys)
  T.equal(#braces, 1, label .. ": brace present")
  local slur_top = -math.huge
  for _, curve in ipairs(sys.curves) do
    for _, pt in ipairs(P.points(curve, 32)) do
      if pt.x >= braces[1].x1 and pt.x <= braces[1].x2 and pt.y > sys.y + 2 * sys.space then
        slur_top = math.max(slur_top, pt.y)
      end
    end
  end
  T.check(slur_top > sys.y + 2 * sys.space, label .. ": slur is above staff")
  T.check(braces[1].y1 >= slur_top + 0.6 * sys.space - tolerance, label .. ": brace clears slur above")
end

-- 8. Clearing a wide mark on a bar
do
  local sys = following("mark on bar clearance")
  local accents = polygons_by_kind(sys)
  local mark_line = P.lines(sys)[1] -- highest text line (above staff)
  local mark_top = mark_line.y
  for _, g in ipairs(mark_line.glyphs) do
    local ink = P.text_font(g)
    mark_top = math.max(mark_top, g.y + ink[4] * g.size)
  end
  T.equal(#accents, 2, "two accents beside wide mark")
  T.near(accents[1].y1, accents[2].y1, tolerance, "accents share height above wide mark")
  T.check(accents[1].y1 >= mark_top + 0.4 * sys.space, "accents clear wide mark above bar")
end

-- 9. Forced line break inside an accent-group renders cleanly on both lines
do
  local s1 = following("split accent-group line 1")
  local s2 = following("split accent-group line 2")
  local a1, b1 = polygons_by_kind(s1)
  local a2, b2 = polygons_by_kind(s2)
  T.equal(#b1 .. " " .. #a1, "1 1", "split line 1 has brace + accent")
  T.equal(#b2 .. " " .. #a2, "1 1", "split line 2 has brace + accent")
end

-- 10. Part names on full psalm verse with accents and braces
do
  local sys = following("part names full verse")
  local lines = P.lines(sys)
  -- highest text line is the shared part-name baseline
  local top_line = lines[1]
  T.equal(top_line.text, "IntonatioTenorFlexaMediatioTerminatio", "all five part names share one baseline")
  local accents, braces = polygons_by_kind(sys)
  local max_poly = -math.huge
  for _, p in ipairs(accents) do max_poly = math.max(max_poly, p.y2) end
  for _, p in ipairs(braces) do max_poly = math.max(max_poly, p.y2) end
  local min_pn_bottom = math.huge
  for _, g in ipairs(top_line.glyphs) do
    local ink = P.text_font(g)
    min_pn_bottom = math.min(min_pn_bottom, g.y + ink[2] * g.size)
    local gx1, gx2 = P.text_edges(g)
    T.check(gx1 >= sys.x1 - tolerance and gx2 <= sys.x2 + tolerance, "part name glyph inside margins")
  end
  T.check(min_pn_bottom >= max_poly + 0.3 * sys.space, "part names clear accents and braces")
  -- verify 'Intonatio' left-aligns with first note head, and 'Terminatio' left-aligns with left parenthesis of terminatio's first note
  local heads = P.symbols(sys, 0xE0A4)
  local lp = P.symbols(sys, 0xE0F5)
  local h1_x1 = P.ink(heads[1])
  local term_lp_x1 = P.ink(lp[#lp])
  local into_x1 = P.text_edges(top_line.glyphs[1])
  -- find the 'T' of 'Terminatio' (last capital 'T' in top_line)
  local term_glyph
  for i = #top_line.glyphs, 1, -1 do
    if top_line.glyphs[i].codes[1] == string.byte("T") then term_glyph = top_line.glyphs[i]; break end
  end
  local term_x1 = P.text_edges(term_glyph)
  T.near(into_x1, h1_x1, tolerance, "Intonatio left-aligned with first note ink")
  T.near(term_x1, term_lp_x1, tolerance, "Terminatio left-aligned with left parenthesis ink")
end

-- 11. Part continuing across line break is not repeated; new part on line 2 gets its label
do
  local s1 = following("part break line 1")
  local s2 = following("part break line 2")
  T.equal(P.lines(s1)[1].text, "Tenor", "Tenor on line 1")
  T.equal(P.lines(s2)[1].text, "Terminatio", "only Terminatio on line 2 (no repeated Tenor)")
end

-- 12. Overlapping part names stack without colliding, and right-edge name is clamped inside margin
do
  local sys = following("overlapping and clamped part names")
  local above = {}
  for _, line in ipairs(P.lines(sys)) do
    if line.y > sys.y + 2 * sys.space then above[#above + 1] = line end
  end
  T.check(#above >= 2, "overlapping part names stack onto multiple levels")
  for _, line in ipairs(above) do
    local x1 = P.text_edges(line.glyphs[1])
    local _, x2 = P.text_edges(line.glyphs[#line.glyphs])
    T.check(x1 >= sys.x1 - tolerance, "stacked part name inside left margin")
    T.check(x2 <= sys.x2 + tolerance, "stacked part name clamped inside right margin")
  end
  -- any two stacked levels that overlap horizontally must be cleanly separated vertically
  local stacked_pairs = 0
  for i = 1, #above do
    local ax1, ax2 = P.text_edges(above[i].glyphs[1]), select(2, P.text_edges(above[i].glyphs[#above[i].glyphs]))
    for j = i + 1, #above do
      local bx1, bx2 = P.text_edges(above[j].glyphs[1]), select(2, P.text_edges(above[j].glyphs[#above[j].glyphs]))
      if ax1 < bx2 and ax2 > bx1 then
        stacked_pairs = stacked_pairs + 1
        T.check(above[i].y - above[j].y >= sys.space, "vertical separation between horizontally overlapping part names")
      end
    end
  end
  T.check(stacked_pairs >= 1, "at least one horizontally overlapping pair was stacked")
end

-- 13. Part names clear the entire accent/brace layer (preparatory note before brace, and wide 4-note brace)
for _, case in ipairs {
  { "preparatory note before brace", "Terminatio" },
  { "wide 4-note accent-group", "Mediatio" },
} do
  local sys = following(case[1])
  local top_line = P.lines(sys)[1]
  T.equal(top_line.text, case[2], case[1] .. ": part name text")
  local accents, braces = polygons_by_kind(sys)
  local max_poly = -math.huge
  for _, p in ipairs(accents) do max_poly = math.max(max_poly, p.y2) end
  for _, p in ipairs(braces) do max_poly = math.max(max_poly, p.y2) end
  local min_pn_bottom = math.huge
  for _, g in ipairs(top_line.glyphs) do
    local ink = P.text_font(g)
    min_pn_bottom = math.min(min_pn_bottom, g.y + ink[2] * g.size)
  end
  T.check(min_pn_bottom >= max_poly + 0.5 * sys.space, case[1] .. ": part name clears entire accent/brace layer")
end

-- 14. Parenthesized breve-wide and breve-wide-filled reciting notes followed by bars
for _, label in ipairs {
  "breve-wide finalis", "breve-wide mid-line star",
  "breve-wide-filled finalis", "breve-wide-filled mid-line bar",
} do
  local sys = following(label)
  local rp = P.symbols(sys, 0xE0F6)[1]
  local bar = P.bars(sys)[1]
  T.check(rp ~= nil and bar ~= nil, label .. ": right parenthesis and bar exist")
  if rp and bar then
    local _, rp_x2 = P.ink(rp)
    T.check(bar.x1 - rp_x2 >= 1.0 * sys.space - tolerance, label .. ": bar clears right parenthesis by at least 1.0 space")
  end
end

T.equal(#systems, at, "systems")
T.equal(table.concat(systems.leaks, " "), "", "operators that change the graphics state of the page")
T.finish("psalm_signs " .. (arg[2] or ""))
