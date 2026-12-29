-- Checks psalm tone definition/reuse and utqueantverses in the PDF and in pdftotext.
-- Usage: texlua tests/integration/verses.lua build/verses-untagged untagged|tagged|hidden
local P = dofile((os.getenv("UTQUEANT_ROOT") or ".") .. "/tests/pdf.lua")
local T = dofile(P.root .. "/tests/lib.lua")

local base, variant = arg[1], arg[2] or "untagged"
local pdf_path = base .. ".pdf"
local txt_path = base .. ".txt"
local use_greextra = variant ~= "hidden"

local systems = P.systems(pdf_path)
local pages = P.pages(pdf_path)
if variant == "tagged" then
  for _, op in ipairs(pages.leaks) do
    T.equal(op, "gs", "tagged PDF has only tagpdf's page opacity state operator")
  end
else
  T.equal(#systems.leaks, 0, "no PDF graphics state leaks in systems")
  T.equal(#pages.leaks, 0, "no PDF graphics state leaks in pages")
end

-- 1. Tone reuse: full-width Bravura 18pt (system 1), narrow 90mm Leland 14pt (systems 2-3),
--    and tone=formula inside utqueantverses with breve-wide + small epentheses (system 4).
T.check(#systems >= 7, "at least 7 systems across the document")
local s1, s2, s3, s4 = systems[1], systems[2], systems[3], systems[4]
T.near(s1.space, 18 / 4, 0.05, "full-width tone staff space (18pt)")
T.equal(s1.music[1].font, "Bravura", "full-width tone uses Bravura")
T.near(s1.x2 - s1.x1, 160 * 72.27 / 25.4, 1.0, "full-width tone width (160mm)")
local s1_lpar = P.symbols(s1, 0xE0F5)
local s1_rpar = P.symbols(s1, 0xE0F6)
T.equal(#s1_lpar, 2, "full-width tone has two left parentheses on additional notes")
T.equal(#s1_rpar, 2, "full-width tone has two right parentheses on additional notes")
T.near(s1_lpar[1].size, 18, 0.1, "full-width tone parentheses are normal size")
T.check(#s1.polygons >= 5, "full-width tone with accent-signs=true has accent/brace polygons")

T.near(s2.space, 14 / 4, 0.05, "narrow reused tone staff space (14pt)")
T.equal(s2.music[1].font, "Leland", "narrow reused tone uses Leland")
T.near(s2.x2 - s2.x1, 90 * 72.27 / 25.4, 1.0, "narrow reused tone width (90mm)")
local narrow_lpar = {}
for _, s in ipairs { s2, s3 } do
  for _, g in ipairs(P.symbols(s, 0xE0F5)) do narrow_lpar[#narrow_lpar + 1] = g end
end
T.equal(#narrow_lpar, 2, "narrow reused tone has two left parentheses")
T.near(narrow_lpar[1].size, 14 * 0.75, 0.1, "narrow reused tone parentheses are 0.75 scale")

T.near(s4.space, 18 / 4, 0.05, "utqueantverses tone staff space (18pt)")
T.equal(s4.music[1].font, "Bravura", "utqueantverses tone uses Bravura")
local s4_lpar = P.symbols(s4, 0xE0F5)
T.equal(#s4_lpar, 2, "utqueantverses tone has two left parentheses")
T.near(s4_lpar[1].size, 18 * 0.75, 0.1, "utqueantverses tone-options additional-size=small applied")
local wide_breves = 0
for _, poly in ipairs(s4.polygons) do
  if poly.hole then wide_breves = wide_breves + 1 end
end
T.equal(wide_breves, 3, "utqueantverses tone-options recite-note=breve-wide drew 3 hollow wide breves")
T.check(#s4.polygons >= 3 + 5, "utqueantverses tone-options accent-signs=true drew accents and braces")

-- Helper: find the first line on a page matching a plain pattern (ignoring space glyphs added by tagging).
local function compact(s) return (s:gsub(" ", "")) end
local function find_line(lines, pattern, label)
  for i, line in ipairs(lines) do
    if compact(line.text):find(pattern, 1, true) then return line, i end
  end
  error("missing line for " .. label .. " (pattern: " .. pattern .. ")")
end

-- Helper: find glyphs of a substring within a line (by UTF-8 character index, skipping space glyphs).
local function substring_glyphs(line, needle, label)
  local chars, kept = {}, {}
  for _, c in ipairs(line.chars) do
    local ch = utf8.char(c.glyph.codes[c.index])
    if ch ~= " " then
      chars[#chars + 1] = ch
      kept[#kept + 1] = c.glyph
    end
  end
  local joined = table.concat(chars)
  local byte_start = joined:find(needle, 1, true)
  assert(byte_start, "substring '" .. needle .. "' not found in " .. label .. ": " .. joined)
  local char_start = utf8.len(joined, 1, byte_start)
  local char_len = utf8.len(needle)
  local out = {}
  for i = char_start, char_start + char_len - 1 do
    out[#out + 1] = kept[i]
  end
  return out
end

-- 2. Page 1 verses: numbering, bold accents, italic prep, greextra flex/mediant, hanging indent,
--    unnumbered Gloria Patri, custom label 10, counter continuity, and \v{c}.
local p1 = P.lines(pages[1])
local v1 = find_line(p1, "1.DixitDóminus", "verse 1")
local v1_reg = substring_glyphs(v1, "Dixit", "verse 1 regular")[1]
local v1_acc = substring_glyphs(v1, "Dómino", "verse 1 accent")
local v1_prep = substring_glyphs(v1, "dextris", "verse 1 prep+accent")
local v1_star = substring_glyphs(v1, "*", "verse 1 mediant")[1]
T.check(v1_reg.font:find("Regular", 1, true) ~= nil, "verse 1 base font is Regular: " .. v1_reg.font)
T.check(v1_acc[1].font:find("Bold", 1, true) ~= nil, "verse 1 \\acc{Dó} is Bold: " .. v1_acc[1].font)
T.check(v1_acc[3].font:find("Regular", 1, true) ~= nil, "verse 1 rest of word is Regular: " .. v1_acc[3].font)
T.check(v1_prep[1].font:find("Italic", 1, true) ~= nil, "verse 1 \\prep{de} is Italic: " .. v1_prep[1].font)
T.check(v1_prep[3].font:find("Bold", 1, true) ~= nil, "verse 1 \\acc{xtris} is Bold: " .. v1_prep[3].font)
if use_greextra then
  T.equal(v1_star.font, "greextra", "verse 1 \\mediant uses greextra")
  T.equal(v1_star.name, "StarSix", "verse 1 \\mediant glyph is StarSix")
  T.equal(v1_star.sign, true, "verse 1 \\mediant has ActualText")
else
  T.check(v1_star.font ~= "greextra", "hidden greextra falls back to text font for \\mediant")
end

local v2_first, v2_idx = find_line(p1, "2.Donecponam", "verse 2 line 1")
local v2_cont = find_line(p1, "virtútistuæemíttet", "verse 2 continuation")
local v2_dag = substring_glyphs(v2_first, "†", "verse 2 flex")[1]
if use_greextra then
  T.equal(v2_dag.font, "greextra", "verse 2 \\flex uses greextra")
  T.equal(v2_dag.name, "Dagger", "verse 2 \\flex glyph is Dagger")
  T.equal(v2_dag.sign, true, "verse 2 \\flex has ActualText")
else
  T.check(v2_dag.font ~= "greextra", "hidden greextra falls back to text font for \\flex")
end
-- Default hanging indent is 1.5em in the active verse font.
T.near(v2_cont.glyphs[1].x - v2_first.glyphs[1].x, 1.5 * v2_first.glyphs[1].size, 0.05,
  "default 1.5em hanging indent on wrapped verse 2")

local gloria = find_line(p1, "GlóriaPatri", "unnumbered Gloria Patri")
T.check(compact(gloria.text):sub(1, #"Glória") == "Glória", "number={} prints no verse number")
local ws_num = find_line(p1, "Whitespacenumberlabeltrimmed.", "whitespace number={   }")
T.check(compact(ws_num.text):sub(1, #"Whitespace") == "Whitespace", "number={   } prints no verse number")
T.near(ws_num.glyphs[1].x, v1.glyphs[1].x, 0.05, "number={   } starts flush at left margin without blank indent")
local custom10 = find_line(p1, "10Sicuterat", "custom number={ 10 }")
T.check(compact(custom10.text):sub(1, #"10Sicut") == "10Sicut", "number={ 10 } trims spaces and prints label without extra dot")
local v3 = find_line(p1, "3.Tecumprincípium", "verse 3 after custom numbers")
T.check(compact(v3.text):sub(1, #"3.Tecum") == "3.Tecum", "number={}, number={   } and number={ 10 } do not increment auto counter")
local v_vers = find_line(p1, "℣.Cantátecánticumčárum", "versicle label and \\v{c}")
T.check(v_vers ~= nil, "\\v{c} works inside utqueantverses")

-- 3. Page 2: sign-font=text, start=2, custom styles + verse-indent=24pt + verse-skip=12pt + verse-font,
--    and \utqueantsetup inheritance.
local p2 = P.lines(pages[2])
local ts = find_line(p2, "1.Textsignflex†andmediant*final.", "sign-font=text verse")
local ts_dag = substring_glyphs(ts, "†", "sign-font=text dagger")[1]
local ts_star = substring_glyphs(ts, "*", "sign-font=text star")[1]
T.check(ts_dag.font ~= "greextra", "sign-font=text draws \\flex with text font, not greextra")
T.check(ts_star.font ~= "greextra", "sign-font=text draws \\mediant with text font, not greextra")

find_line(p2, "2.Secondverseaftermusic*ending.", "start=2 verse 2")
find_line(p2, "3.Thirdverseaftermusic*ending.", "start=2 verse 3")

local cust1 = find_line(p2, "Unnumberedcustomverse", "custom unnumbered verse line 1")
local cust2 = find_line(p2, "inthePDFwithbolditalicandboldprep.", "custom unnumbered verse line 2")
local cust_next = find_line(p2, "Secondunnumberedcustomverse", "second custom unnumbered verse")
T.check(compact(cust1.text):sub(1, 10) == "Unnumbered", "numbers=false omits verse numbers")
T.near(cust2.glyphs[1].x - cust1.glyphs[1].x, 24.0, 0.05, "explicit verse-indent=24pt")
T.check(cust1.glyphs[1].size < v1_reg.size - 1.0, "verse-font=\\footnotesize is smaller than normal text")
local cust_acc = substring_glyphs(cust2, "bolditalic", "custom accent-style")[1]
local cust_prep = substring_glyphs(cust2, "boldprep", "custom preparatory-style")[1]
T.check(cust_acc.font:find("BoldItalic", 1, true) ~= nil, "custom accent-style=\\bfseries\\itshape: " .. cust_acc.font)
T.check(cust_prep.font:find("Bold", 1, true) ~= nil and not cust_prep.font:find("Italic", 1, true),
  "custom preparatory-style=\\bfseries: " .. cust_prep.font)
local baselineskip = cust1.y - cust2.y
local verse_gap = cust2.y - cust_next.y
T.near(verse_gap - baselineskip, 12.0, 0.1, "verse-skip=12pt between consecutive verses")

local setup1 = find_line(p2, "1.Setupinheritedverse", "setup inherited verse line 1")
local setup2 = find_line(p2, "fontaremeasuredwithitalicandbold†and*.", "setup inherited verse line 2")
T.near(setup2.glyphs[1].x - setup1.glyphs[1].x, 18.0, 0.05, "utqueantsetup verse-indent=18pt")
T.check(setup1.glyphs[1].size < v1_reg.size - 0.5 and setup1.glyphs[1].size > cust1.glyphs[1].size + 0.5,
  "verse-font inherits lyric-font=\\small when unset")
local setup_acc = substring_glyphs(setup2, "italic", "setup accent-style")[1]
local setup_prep = substring_glyphs(setup2, "bold", "setup preparatory-style")[1]
T.check(setup_acc.font:find("Italic", 1, true) ~= nil, "utqueantsetup accent-style=\\itshape: " .. setup_acc.font)
T.check(setup_prep.font:find("Bold", 1, true) ~= nil, "utqueantsetup preparatory-style=\\bfseries: " .. setup_prep.font)

-- 4. Page 3: minipage, multicols, quote, and itemize.
local p3 = P.lines(pages[3])
find_line(p3, "1.Minipageverseone*inside.", "minipage verse 1")
find_line(p3, "2.Minipageversetwo*inside.", "minipage verse 2")
find_line(p3, "1.Firstcolumnverseone†with*secondhalf.", "multicols verse 1")
find_line(p3, "4.Secondcolumnversefour*finalhalf.", "multicols verse 4")
-- Minipage tone system stays within 80mm.
local mini_sys
for _, s in ipairs(systems) do
  if s.page == 3 then mini_sys = s; break end
end
T.check(mini_sys ~= nil, "page 3 has minipage tone system")
T.check(mini_sys.x2 - mini_sys.x1 <= 80 * 72.27 / 25.4 + 1.0, "minipage tone fits within 80mm")
-- Hanging indent inside quote, quotation and itemize (where LaTeX sets \parshape).
local q1, qi = find_line(p3, "1.Quotedwrappedverse", "quote verse line 1")
local q2 = p3[qi + 1]
T.check(q2 ~= nil and compact(q2.text):find("accent.", 1, true) ~= nil, "quote verse wraps to line 2")
T.near(q2.glyphs[1].x - q1.glyphs[1].x, 1.5 * q1.glyphs[1].size, 0.05,
  "hanging indent preserved inside quote")
local qt1, qti = find_line(p3, "1.Quotationwrappedverse", "quotation verse line 1")
local qt2 = p3[qti + 1]
T.check(qt2 ~= nil and compact(qt2.text):find("accent.", 1, true) ~= nil, "quotation verse wraps to line 2")
T.near(qt2.glyphs[1].x - qt1.glyphs[1].x, 1.5 * qt1.glyphs[1].size, 0.05,
  "hanging indent preserved inside quotation")
local it1, iti = find_line(p3, "1.Itemizedwrappedverse", "itemize verse line 1")
local it2 = p3[iti + 1]
T.check(it2 ~= nil and compact(it2.text):find("accent.", 1, true) ~= nil, "itemize verse wraps to line 2")
T.near(it2.glyphs[1].x - it1.glyphs[1].x, 1.5 * it1.glyphs[1].size, 0.05,
  "hanging indent preserved inside itemize")

-- 5. Page 4: corpus piece 18 included twice with Bravura and Leland.
local p4_systems = {}
for _, s in ipairs(systems) do
  if s.page == 4 then p4_systems[#p4_systems + 1] = s end
end
T.equal(#p4_systems, 2, "corpus piece 18 included twice produces 2 tone systems on page 4")
T.equal(p4_systems[1].music[1].font, "Bravura", "first inclusion of corpus piece 18 uses Bravura")
T.equal(p4_systems[2].music[1].font, "Leland", "second inclusion of corpus piece 18 uses Leland")

-- 5. Copied text via pdftotext.
local txt = T.read(txt_path)
for _, wanted in ipairs {
  "1. Dixit Dóminus Dómino meo: * Sede a dextris meis.",
  "† scabéllum pedum tuórum: *",
  "Glória Patri, et Fílio, * et Spirítui Sancto.",
  "10 Sicut erat in princípio, et semper, *",
  "3. Tecum princípium in die virtútis tuæ †",
  "℣. Cantáte cánticum čárum * et laudáte eum.",
  "1. Textsign flex † and mediant * final.",
  "2. Second verse after music * ending.",
  "3. Third verse after music * ending.",
  "† and *.",
} do
  T.check(txt:find(wanted, 1, true) ~= nil, "pdftotext contains: " .. wanted)
end

-- 6. Tagged document checks.
if variant == "tagged" then
  local raw = T.read(pdf_path)
  local figures, paras = 0, 0
  for _ in raw:gmatch("/S /Figure") do figures = figures + 1 end
  for _ in raw:gmatch("/S /text%-block") do paras = paras + 1 end
  for _ in raw:gmatch("/S /P[^a-zA-Z]") do paras = paras + 1 end
  T.equal(figures, 8, "tagged PDF has 8 Figure structures for the 8 scores")
  T.check(paras >= 30, "tagged PDF keeps verses as real paragraph structures")
  T.check(raw:find("/BBox", 1, true) ~= nil, "tagged PDF records Figure BBox on second run")
  T.check(raw:find("/Span <</Alt", 1, true) == nil, "tagged PDF does not emit untagged /Span /Alt")
  -- Check UTF-16BE /Alt texts appear in the structure tree.
  local function utf16be(s)
    local out = { "FEFF" }
    for _, cp in utf8.codes(s) do out[#out + 1] = ("%04X"):format(cp) end
    return table.concat(out)
  end
  for _, alt in ipairs {
    "Formula tone full width",
    "Formula tone narrow",
    "Formula with verses",
    "Verse one under music",
    "Tone in minipage",
    "Tone in multicols",
  } do
    T.check(raw:find(utf16be(alt), 1, true) ~= nil, "tagged PDF has /Alt: " .. alt)
  end
end

T.finish("verses (" .. variant .. ")")
