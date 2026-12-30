-- The reader of GABC. Run by run.lua, which gives the helpers.
local T = ...
local gabc = require("utqueant.gabc")
local bars = require("utqueant.bars")

local hidden = { type = true, file = true, line = true, column = true, source = true, position = true, marks = true }

-- An element in one line, as in "note(pitch=g shape=punctum)[mora(place=above)]",
-- without its place and its source
local function show(element)
  local fields = {}
  for key, value in pairs(element) do
    if not hidden[key] then
      if type(value) == "table" then
        if value.line then value = show(value) else
          local parts = {}
          for i, part in ipairs(value) do parts[i] = show(part) end
          value = "[" .. table.concat(parts, " ") .. "]"
        end
      end
      fields[#fields + 1] = key .. "=" .. tostring(value)
    end
  end
  table.sort(fields)
  local out = (element.type or "") .. (#fields > 0 and "(" .. table.concat(fields, " ") .. ")" or "")
  if element.marks and #element.marks > 0 then
    local marks = {}
    for i, mark in ipairs(element.marks) do marks[i] = show(mark) end
    out = out .. "[" .. table.concat(marks, " ") .. "]"
  end
  return out
end

local function show_all(list)
  local out = {}
  for i, element in ipairs(list) do out[i] = show(element) end
  return table.concat(out, " ")
end

local header = "name: x;\n%%\n"

local function codes(score)
  local out = {}
  for i, d in ipairs(score.diagnostics) do out[i] = ("%s %d:%d"):format(d.code, d.line, d.column) end
  return table.concat(out, ", ")
end

-- The items in one parenthesis; problems: the codes, with their places
local function notes(source, expected, problems, more)
  local score = gabc.read("name: x;\n" .. (more or "") .. "%%\n(" .. source .. ")", "t.gabc")
  local syllable = score.syllables[1]
  T.equal(syllable and show_all(syllable.notes), expected, "(" .. source .. ")")
  T.equal(codes(score), problems or "", "(" .. source .. "): diagnostics")
  return syllable and syllable.notes or {}, score
end

-- The segments of one syllable
local function text(source, expected, problems)
  local score = gabc.read(header .. source .. "(g)", "t.gabc")
  T.equal(#score.syllables, 1, source .. ": one syllable")
  T.equal(show_all(score.syllables[1].text), expected, source)
  T.equal(codes(score), problems or "", source .. ": diagnostics")
  return score.syllables[1], score
end

-- Header
do
  local score = gabc.read("name: Ut queant;\n\n% one\nmode:2;\nuser-notes: a; b\nc ;;\nstaff-lines: 5;\nannotation:;\n"
    .. "author: me; % two\nannotation: IN.;;\n%%\n(c4) Ut(d)", "ut.gabc")
  T.equal(show_all(score.headers), "(name=name value=Ut queant) (name=mode value=2) (name=user-notes value=a; b\nc )"
    .. " (name=staff-lines value=5) (name=annotation value=) (name=author value=me) (name=annotation value=IN.)", "headers")
  T.equal(codes(score), "", "headers without diagnostics")
  T.equal(show_all(score.comments), "(text= one) (text= two)", "comments of the header")
  T.equal(gabc.where(score.headers[4]), "ut.gabc:7:1", "place of a header")
  T.equal(gabc.where(score.comments[2]), "ut.gabc:9:13", "place of a comment")
  T.equal(score.staff_lines, 5, "staff-lines")
  T.equal(gabc.header(score, "annotation"), "IN.", "the last header counts")
  T.equal(gabc.header(score, "book"), nil, "a header that is not there")
  T.equal(#score.syllables, 2, "syllables after the header")
end
for source, expected in pairs {
  ["%%\n(g)"] = "missing-name 1:1",
  ["name:;\n%%\n(g)"] = "missing-name 1:1",
  ["name: a;\nname: b;\n%%\n(g)"] = "duplicate-header 2:1",
  ["name: a;\nannotation: 1;\nannotation: 2;\nannotation: 3;\n%%\n(g)"] = "duplicate-header 4:1",
  ["name: a;\nmode: 6\nbook: b;\n%%\n(g)"] = "header-continued 2:1",
  ["name: a;\nmode: 6\n%%\n(g) (;)\n"] = "not-closed 2:1",
  ["name: a;\nwhat is this\n%%\n(g)"] = "bad-header 2:1",
  ["name: a;\na--b: c;\n%%\n(g)"] = "bad-header 2:1",
  ["name: a;\nstaff-lines: 6;\n%%\n(g)"] = "bad-header-value 2:1",
  ["name: a;\nnabc-lines: x;\n%%\n(g)"] = "bad-header-value 2:1",
  ["name: a;\ndef-m1: \\bye;\n%%\n(g)"] = "tex-ignored 2:1",
  ["name: a;\n(c4) A(g)"] = "missing-separator 2:1",
  ["name: a;\nmode: 6"] = "missing-separator 2:8, empty-score 2:8, not-closed 2:1",
  ["name: a;\n%%"] = "empty-score 2:3",
  ["name: a;\n%%  \n% only a comment\n"] = "empty-score 4:1",
  [""] = "empty-score 1:1",
  [" \n\n"] = "empty-score 3:1",
  ["\xEF\xBB\xBF"] = "empty-score 1:1",
  ["\xFF\xFEn\0a\0"] = "invalid-utf8 1:1",
} do
  local wanted = {}
  for part in expected:gmatch("[^,]+") do wanted[#wanted + 1] = part:match("^%s*(.*)$") end
  local score = gabc.read(source, "t.gabc")
  local found = {}
  for i, d in ipairs(score.diagnostics) do found[i] = ("%s %d:%d"):format(d.code, d.line, d.column) end
  table.sort(wanted)
  table.sort(found)
  T.equal(table.concat(found, ", "), table.concat(wanted, ", "), ("the file %q"):format(source))
end
T.equal(gabc.header(gabc.read("name: a;\nmode: 6\n%%\n(g) (;)\n"), "mode"), "6", "a header without its end keeps its line")
T.equal(#gabc.read("name: a;\n(c4) A(g)").syllables, 2, "syllables without a separator")

-- A ";" before a "%": the end of the header, or a part of a value of several lines
for source, expected in pairs {
  ["def-m1: \\def\\a{\\b;% c\n \\c}\n\\d;;\n"] = "\\def\\a{\\b;% c\n \\c}\n\\d",
  ["def-m1: \\a; % c\nbook: b\nc;;\n"] = "\\a",
  ["def-m1: \\a; % c\n\n% d\nbook: b\nc;;\n"] = "\\a",
  ["def-m1: \\a;; % c\nb;;\n"] = "\\a",
  ["def-m1: \\a; % c\nbroken\nbook: b;\n"] = "\\a",
} do
  local score = gabc.read("name: x;\n" .. source .. "%%\n(g)")
  T.equal(gabc.header(score, "def-m1"), expected, ("the value in %q"):format(source))
end
T.equal(codes(gabc.read("name: x;\ndef-m1: \\a;% c\n \\b;;\n%%\n(g)")), "tex-ignored 2:1", "a value that goes on after ';%'")

-- TeX code in the headers that Gregorio gives to TeX
for _, name in ipairs { "annotation", "mode", "mode-modifier", "mode-differentia" } do
  local score = gabc.read("name: x;\n" .. name .. ": {\\color{red}IN};\n%%\n(g)")
  T.equal(codes(score), "tex-ignored 2:1", "TeX code in " .. name)
  T.equal(show(score.headers[2]), "(name=" .. name .. " tex=true value={\\color{red}IN})", name .. " says that it has TeX code")
  T.equal(codes(gabc.read("name: x;\n" .. name .. ": VIII G*;\n%%\n(g)")), "", "no TeX code in " .. name)
end
T.equal(codes(gabc.read("name: x;\nannotation: Ad~Magn.;\n%%\n(g)")), "tex-ignored 2:1", "a special character of TeX")
T.equal(codes(gabc.read("name: x;\nuser-notes: c:\\a;\n%%\n(g)")), "", "a header that is not for TeX")

-- Files: BOM, ends of lines, bytes that are not UTF-8
do
  local plain = "name: x;\nmode: 1;\n%%\n(c4) Glo(g)\nri(h) % c\na(i)"
  local wanted = gabc.read(plain, "f")
  for name, other in pairs {
    BOM = "\xEF\xBB\xBF" .. plain, CRLF = plain:gsub("\n", "\r\n"), CR = plain:gsub("\n", "\r"),
  } do
    local score = gabc.read(other, "f")
    T.equal(codes(score), "", name .. ": no diagnostics")
    for i, syllable in ipairs(wanted.syllables) do
      T.equal(show(score.syllables[i]), show(syllable), name .. ": the same syllables")
      T.equal(gabc.where(score.syllables[i].notes[1]), gabc.where(syllable.notes[1]), name .. ": the same places")
    end
  end
  local score = gabc.read(header .. "Gl\xF3\xE3a\xED\xA0\x80(g)", "f")
  T.equal(show_all(score.syllables[1].text), "text(text=Gl\u{FFFD}\u{FFFD}a\u{FFFD}\u{FFFD}\u{FFFD})", "bytes that are not UTF-8")
  T.equal(codes(score), "invalid-utf8 3:3, invalid-utf8 3:6", "one diagnostic for each run of bytes")
  T.equal(gabc.where(score.syllables[1].notes[1]), "f:3:10", "each of these bytes is a column")
  score = gabc.read(header .. "ǽ𝄞e\u{301}\t(g')", "f")
  T.equal(gabc.where(score.syllables[1].notes[1]), "f:3:7", "columns count characters, not bytes")
  T.equal(score.syllables[1].notes[1].marks[1].column, 8, "the place of a mark")
  T.equal(codes(gabc.read(header .. "a\1b(g)")), "control-character 3:2", "a control character")
end

-- Words
do
  local function words(source)
    local score = gabc.read(header .. source)
    local out = {}
    for i, s in ipairs(score.syllables) do
      out[i] = (s.starts_word and "<" or "-") .. (s.text[1] and s.text[1].text or "") .. (s.ends_word and ">" or "-")
    end
    return table.concat(out, " "), codes(score)
  end
  for source, expected in pairs {
    ["(c4) Glo(g)ri(h)a(i) Pa(g)tri(h)"] = "<> <Glo- -ri- -a> <Pa- -tri>",
    ["a(g)\nb(h)\n\n"] = "<a> <b>",
    ["a(g)% c\nb(h) % c\n\n c(i)% c"] = "<a- -b> <c>",
    ["a(g)(h) (i)"] = "<a- -> <>",
    ["a(g) b c(h)"] = "<a> <b c>",
  } do
    local found, problems = words(source)
    T.equal(found, expected, "words of " .. source)
    T.equal(problems, "", "words of " .. source .. ": diagnostics")
  end
  local found, problems = words("a(g)% c\n b(h)")
  T.equal(found, "<a- - b>", "a space that does not follow the parenthesis")
  T.equal(problems, "misplaced-space 4:1", "its diagnostic")
end

-- Text
text("Glo", "text(text=Glo)")
text("a%b\nc\n  d", "text(text=ac d)")
text("$(a$)$$$%$[$~é$é", "text(text=(a)$%[~éé)")
text("<i>Ps.</i> 2<b><sc>x</b></sc>", "open(tag=i) text(text=Ps.) close(tag=i) text(text= 2) open(tag=b) open(tag=sc) text(text=x)"
  .. " close(tag=b) close(tag=sc)")
text("<tt>a</tt><ul>b</ul><c>c</c><e>d</e><eu>e</eu><nlba>f</nlba>", "open(tag=tt) text(text=a) close(tag=tt) open(tag=ul)"
  .. " text(text=b) close(tag=ul) open(tag=c) text(text=c) close(tag=c) open(tag=e) text(text=d) close(tag=e) open(tag=eu)"
  .. " text(text=e) close(tag=eu) open(tag=nlba) text(text=f) close(tag=nlba)")
text("<sp>V/</sp>.", "special(text=V/) text(text=.)")
text("<v>\\input{x} (%) <i>$<</v>", "verbatim(text=\\input{x} (%) <i><)", "tex-ignored 3:1")
text("<alt>rit.</alt>a<alt-c>x</alt-c>", "above(text=rit.) text(text=a) above(align=center text=x)", "repeated-control 3:17")
text("<alt>\\textit{x}</alt>a", "above(tex=true text=\\textit{x}) text(text=a)", "tex-ignored 3:1")
text("a\\b<sp>\\</sp>", "text(text=a\\b) special(text=\\)")
text("<alt-l>x</alt-l>", "above(align=left text=x)")
text("<alt-r>x</alt-r>", "above(align=right text=x)")
text("<clear>a", "clear text(text=a)")
text("<clear />a", "clear text(text=a)")
text("a<pr>,", "text(text=a) protrusion text(text=,)")
text("a<pr:.5/>,", "text(text=a) protrusion(factor=0.5) text(text=,)")
text("gr{<sp>'ae</sp>}s", "text(text=gr) open(tag=center) special(text='ae) close(tag=center) text(text=s)")
text("a~b", "text(text=a) tie text(text=b)")
text("a[an <i>x</i>]", "text(text=a) translation(content=[text(text=an ) open(tag=i) text(text=x) close(tag=i)])")
text("*", "text(text=*)")
T.equal(text("a-", "text(text=a-)").forced_hyphen, true, "a forced hyphen")
T.equal(text("a-[b]", "text(text=a-) translation(content=[text(text=b)])").forced_hyphen, true, "a forced hyphen before a translation")
T.equal(text("a$-", "text(text=a-)").forced_hyphen, nil, "an escaped hyphen")
T.equal(text("a-b", "text(text=a-b)").forced_hyphen, nil, "a hyphen inside")
do
  local score = gabc.read(header .. "<i>a(g)b</i>(h) c[x](g) d[/](h)")
  T.equal(codes(score), "", "a style and a translation that go on")
  T.equal(show_all(score.syllables[2].text), "text(text=b) close(tag=i)", "the end of a style in another syllable")
  T.equal(show_all(score.syllables[4].text), "text(text=d) translation-end", "the end of a translation")
end
-- malformed text
text("a<foo>b", "text(text=a<foo>b)", "unknown-tag 3:2")
text("a<b", "text(text=a<b)", "unknown-tag 3:2")
text("a</i>", "text(text=a)", "not-open 3:2")
text("a</v>", "text(text=a</v>)", "not-open 3:2")
text("<i>a<i>b</i>", "open(tag=i) text(text=ab) close(tag=i)", "already-open 3:5")
text("<i>a", "open(tag=i) text(text=a)", "not-closed 3:1")
text("<e>a", "open(tag=e) text(text=a)", "not-closed 3:1")
text("<v>\\bye", "text(text=<v>\\bye)", "not-closed 3:1")
text("<sp>ae<sp>oe</sp>", "text(text=<sp>ae) special(text=oe)", "not-closed 3:1")
text("<sp>{x}</sp>", "special(text={x})", "misplaced-tag 3:1")
text("a{b", "text(text=a) open(tag=center) text(text=b)", "not-closed 3:2")
text("a}b", "text(text=ab)", "not-open 3:2")
text("{a}{b}", "open(tag=center) text(text=a) close(tag=center) text(text=b)", "bad-center 3:4")
text("<e>{a}</e>", "open(tag=e) text(text=a) close(tag=e)", "bad-center 3:4")
text("{a<pr>b}", "open(tag=center) text(text=a) close(tag=center) protrusion text(text=b)", "bad-center 3:3")
text("a<pr>b<pr>", "text(text=a) protrusion text(text=b) protrusion", "repeated-control 3:7")
text("a)b", "text(text=a)b)", "stray-character 3:2")
text("a]b", "text(text=a]b)", "stray-character 3:2")
text("a[b", "text(text=a) translation(content=[text(text=b)])", "not-closed 3:2")
text("a[b]c", "text(text=a) translation(content=[text(text=b)]) text(text=c)", "misplaced-tag 3:5")
text("a[b<clear>]", "text(text=a) translation(content=[text(text=b) clear])", "misplaced-tag 3:4")
text("a[/]", "text(text=a)", "not-open 3:2")
text("a$\nb", "text(text=a b)", "incomplete-escape 3:2")
do
  local score = gabc.read(header .. "a(g) b")
  T.equal(codes(score), "text-without-notes 3:6", "a text without notes")
  T.equal(codes(gabc.read(header .. "<e>a(g)b</e>(h)")), "not-closed 3:1, not-open 3:9", "an elision does not go on in another syllable")
  T.equal(codes(gabc.read(header .. "a[b](g) c[/](h) d[/](i)")), "not-open 3:18", "one end for each translation")
  T.equal(show_all(score.syllables[2].text), "text(text=b)", "it is kept")
  -- a parenthesis without its end takes the notes, and not the next syllable
  score = gabc.read(header .. "a(gh b(i) c(j")
  T.equal(codes(score), "not-closed 3:2, not-closed 3:12", "two parentheses without an end")
  T.equal(#score.syllables, 3, "syllables after them")
  T.equal(show_all(score.syllables[2].text), "text(text=b)", "the text after an open parenthesis")
  score = gabc.read(header .. "a(ghb(i)")
  T.equal(#score.syllables[1].notes, 3, "an open parenthesis without a space")
  T.equal(show(score.syllables[2].notes[1]), "note(pitch=i shape=punctum)", "the notes after it")
end

-- Clefs
notes("c4", "clef(clef=c flat=false staff_line=4)")
notes("cb3", "clef(clef=c flat=true staff_line=3)")
notes("f3@cb4", "clef(clef=f flat=false linked=(clef=c flat=true staff_line=4) staff_line=3)")
notes("c5", "clef(clef=c flat=false staff_line=5)", "out-of-range 3:2")
notes("c5", "clef(clef=c flat=false staff_line=5)", "", "staff-lines: 5;\n")
notes("g@c4", "note(pitch=g shape=punctum) unknown", "mark-without-note 3:3")
notes("c1@c2@c3", "clef(clef=c flat=false linked=(clef=c flat=false staff_line=2) staff_line=1) unknown", "mark-without-note 3:7")

-- Pitches: the bottom line is 0
do
  local letters, positions = "abcdefghijklmnp", {}
  for i, note in ipairs(notes(letters, letters:gsub(".", "note(pitch=%0 shape=punctum) "):sub(1, -2), "", "staff-lines: 5;\n")) do
    positions[i] = note.position
  end
  T.equal(table.concat(positions, " "), "-3 -2 -1 0 1 2 3 4 5 6 7 8 9 10 11", "positions on the staff")
end
notes("mn", "note(pitch=m shape=punctum) note(pitch=n shape=punctum)", "out-of-range 3:3")

-- Shapes
for source, expected in pairs {
  g = "shape=punctum", G = "shape=punctum-inclinatum", G0 = "lean=descending shape=punctum-inclinatum",
  G1 = "lean=ascending shape=punctum-inclinatum", G2 = "lean=unison shape=punctum-inclinatum",
  gv = "shape=virga", gV = "shape=virga-reversa", gvv = "shape=bivirga", gVV = "shape=bivirga",
  gvvv = "shape=trivirga", gVVV = "shape=trivirga", gs = "shape=stropha", gss = "shape=distropha", gsss = "shape=tristropha",
  go = "shape=oriscus", go0 = "lean=descending shape=oriscus", go1 = "lean=ascending shape=oriscus",
  gO = "shape=oriscus-scapus", gO0 = "lean=descending shape=oriscus-scapus", gO1 = "lean=ascending shape=oriscus-scapus",
  gw = "shape=quilisma", gW = "shape=quilisma-quadratum", gq = "shape=quadratum", ["g="] = "shape=linea",
  gR = "shape=linea-punctum",
} do
  notes(source, "note(" .. expected:gsub("shape=", "pitch=g shape=") .. ")")
end
notes("gr", "note(hollow=true pitch=g shape=punctum)")
notes("gr0", "note(hollow=true pitch=g shape=linea-punctum)")
notes("g~", "note(liquescence=deminutus pitch=g shape=punctum)")
notes("G>", "note(liquescence=auctus-descendens pitch=g shape=punctum-inclinatum)")
notes("gsss<", "note(liquescence=auctus-ascendens pitch=g shape=tristropha)")
notes("-gv", "note(initio_debilis=true pitch=g shape=virga)")
notes("h@g", "note(pitch=h shape=punctum) note(fused=true pitch=g shape=punctum)")
for source, expected in pairs {
  G0v = "note(pitch=g shape=virga)", G1x = "accidental(accidental=flat pitch=g)", ["-G2q"] = "note(initio_debilis=true pitch=g shape=quadratum)",
} do
  notes(source, expected, "conflicting-marks 3:" .. #source + 1)
end
notes("G0r1.", "note(lean=descending pitch=g shape=punctum-inclinatum)[sign(sign=accentus) mora]")
notes("gvw", "note(pitch=g shape=quilisma)", "conflicting-marks 3:4")
notes("g<~", "note(liquescence=deminutus pitch=g shape=punctum)", "conflicting-marks 3:4")

-- Accidentals
for sign, expected in pairs {
  x = "accidental=flat pitch=i", ["#"] = "accidental=sharp pitch=i", y = "accidental=natural pitch=i",
  X = "accidental=flat pitch=i soft=true", ["##"] = "accidental=sharp pitch=i soft=true", Y = "accidental=natural pitch=i soft=true",
  ["x?"] = "accidental=flat parentheses=true pitch=i", ["#?"] = "accidental=sharp parentheses=true pitch=i",
  ["y?"] = "accidental=natural parentheses=true pitch=i",
} do
  local found = notes("i" .. sign .. "h", "accidental(" .. expected .. ") note(pitch=h shape=punctum)")
  T.equal(found[1] and found[1].position, 5, "the place of an accidental")
end

-- Signs
notes("g.", "note(pitch=g shape=punctum)[mora]")
notes("g..", "note(pitch=g shape=punctum)[mora mora]")
notes("g.0'1", "note(pitch=g shape=punctum)[mora(place=below) ictus(place=above)]")
notes("g'_.", "note(pitch=g shape=punctum)[ictus episema mora]")
notes("g_0_1", "note(pitch=g shape=punctum)[episema(place=below) episema(place=above)]")
notes("g_502", "note(pitch=g shape=punctum)[episema(no_bridge=true place=below size=right)]")
notes("g_3h_4", "note(pitch=g shape=punctum)[episema(size=left)] note(pitch=h shape=punctum)[episema(size=center)]")
do
  -- the episemas at the end go back over the notes
  local found = notes("fgh__", "note(pitch=f shape=punctum) note(pitch=g shape=punctum)[episema] note(pitch=h shape=punctum)[episema]")
  T.equal(found[2].marks[1].column, 6, "the place of an episema that goes back")
end
notes("fgh___", "note(pitch=f shape=punctum)[episema] note(pitch=g shape=punctum)[episema] note(pitch=h shape=punctum)[episema]")
notes("g__", "note(pitch=g shape=punctum)[episema] unknown", "bad-episema 3:4")
notes("g/h__", "note(pitch=g shape=punctum) space(space=small) note(pitch=h shape=punctum)[episema] unknown", "bad-episema 3:6")
notes("g__0", "note(pitch=g shape=punctum)[episema] unknown", "bad-episema 3:4")
notes("g_01", "note(pitch=g shape=punctum)[episema(place=above)]", "conflicting-marks 3:3")
notes("g...", "note(pitch=g shape=punctum)[mora mora]", "conflicting-marks 3:5")
notes("g''", "note(pitch=g shape=punctum)[ictus]", "conflicting-marks 3:4")
for i, name in ipairs {
  "accentus", "accentus-reversus", "circulus", "semicirculus", "semicirculus-reversus",
  "musica-ficta-flat", "musica-ficta-natural", "musica-ficta-sharp",
} do notes("gr" .. i, "note(pitch=g shape=punctum)[sign(sign=" .. name .. ")]") end
notes("gr1r3", "note(pitch=g shape=punctum)[sign(sign=circulus)]", "conflicting-marks 3:5")
for _, sign in ipairs { "v", "x", "o0", "r", "r0", "r1", "~", "<", "'", ".", "_", "[cs:a]", "[nv:a]", "[ll:1]", "[oslur:0{]" } do
  notes(sign, "unknown", "mark-without-note 3:2")
end
notes(",v", "bar(bar=minima) unknown", "mark-without-note 3:3")

-- Bars, with the names of bars.lua
for source, expected in pairs {
  ["`"] = "virgula", ["`0"] = "virgula high=true", ["`?"] = "virgula parentheses=true",
  ["`0?"] = "virgula high=true parentheses=true", ["`?0"] = "virgula high=true parentheses=true",
  ["^"] = "minimis", ["^0"] = "minimis high=true", [","] = "minima", [",0"] = "minima high=true",
  [",?"] = "minima parentheses=true", [",0?"] = "minima high=true parentheses=true",
  [",?0"] = "minima high=true parentheses=true", [";"] = "minor", [":"] = "maior", [":?"] = "maior-dotted", ["::"] = "finalis",
  [";1"] = "dominican(1)", [";6"] = "dominican(6)", [",3"] = "dominican(3)",
} do
  local found = notes(source, "bar(bar=" .. expected .. ")")
  T.check(found[1] and bars.exists(found[1].bar), source .. " is a bar of bars.lua")
end
notes(";7", "bar(bar=dominican(7))", "out-of-range 3:2")
notes(";8", "bar(bar=dominican(8))", "", "staff-lines: 5;\n")
notes(",_'", "bar(bar=minima)[episema ictus]")
notes(";;", "bar(bar=minor) bar(bar=minor)")

-- Spaces
for source, expected in pairs {
  ["/"] = "space=small", ["//"] = "space=medium", [" "] = "space=large", ["/0"] = "space=half", ["/!"] = "space=joined",
  ["!"] = "no_break=true space=zero", ["!/"] = "no_break=true space=small", ["!//"] = "no_break=true space=medium",
  ["! "] = "no_break=true space=large", ["!/0"] = "no_break=true space=half", ["!/!"] = "no_break=true space=joined",
  ["/[-.5]"] = "factor=-0.5 space=custom", ["!/[2.5]"] = "factor=2.5 no_break=true space=custom",
} do
  notes("g" .. source .. "h", "note(pitch=g shape=punctum) space(" .. expected .. ") note(pitch=h shape=punctum)")
end
notes("g//[1.5]h", "note(pitch=g shape=punctum) space(space=small) space(factor=1.5 space=custom) note(pitch=h shape=punctum)")
notes("g\n\th", "note(pitch=g shape=punctum) note(pitch=h shape=punctum)")
notes("g!", "note(pitch=g shape=punctum) unknown", "unknown-character 3:3")
do
  local _, score = notes("g%x\nh", "note(pitch=g shape=punctum) note(pitch=h shape=punctum)")
  T.equal(show_all(score.comments), "(text=x)", "a comment in the notes")
end

-- Line breaks and custodes
notes("z", "line-break(ragged=false)")
notes("z+", "line-break(custos=true ragged=false)")
notes("z-", "line-break(custos=false ragged=false)")
notes("Z", "line-break(ragged=true)")
notes("Z+", "line-break(custos=true ragged=true)")
notes("Z-", "line-break(custos=false ragged=true)")
T.equal(notes("z0g+", "custos custos(pitch=g)")[2].position, 3, "the place of a custos")
notes("[nocustos]", "no-custos")

-- Pairs
notes("@[gh]", "open(tag=autofuse) note(pitch=g shape=punctum) note(pitch=h shape=punctum) close(tag=autofuse)")
notes("[[g]]", "open(tag=bracket) note(pitch=g shape=punctum) close(tag=bracket)")
notes("{g}", "open(tag=zero-width) note(pitch=g shape=punctum) close(tag=zero-width)")
notes("<nlba>g</nlba>", "open(tag=nlba) note(pitch=g shape=punctum) close(tag=nlba)")
notes("@[g", "open(tag=autofuse) note(pitch=g shape=punctum)", "not-closed 3:2")
notes("[[g", "open(tag=bracket) note(pitch=g shape=punctum)", "not-closed 3:2")
notes("[[]]", "open(tag=bracket) close(tag=bracket)", "mark-without-note 3:4")
notes("[[g]][[]]", "open(tag=bracket) note(pitch=g shape=punctum) close(tag=bracket) open(tag=bracket) close(tag=bracket)",
  "mark-without-note 3:9")
notes("[[g+]]", "open(tag=bracket) custos(pitch=g) close(tag=bracket)")
notes("g]", "note(pitch=g shape=punctum) unknown", "not-open 3:3")

-- Attributes
notes("g[cs:a$)b]", "note(pitch=g shape=punctum)[attribute(name=cs value=a)b)]")
notes("g[cs:a (b]h", "note(pitch=g shape=punctum)[attribute(name=cs value=a (b)] note(pitch=h shape=punctum)")
notes("g[cs:a][cn:b]", "note(pitch=g shape=punctum)[attribute(name=cn value=b)]", "conflicting-marks 3:9")
notes("[alt-r:rit.]g", "attribute(name=alt-r value=rit.) note(pitch=g shape=punctum)")
notes("g[ob:1;6mm]", "note(pitch=g shape=punctum)[attribute(name=ob value=1;6mm)]")
notes("g[ocba:1{]h[ocba:0}]", "note(pitch=g shape=punctum)[attribute(name=ocba range=open value=1{)]"
  .. " note(pitch=h shape=punctum)[attribute(name=ocba range=close value=0})]")
notes("g[oslur:0;1mm,2mm]", "note(pitch=g shape=punctum)[attribute(name=oslur value=0;1mm,2mm)]")
notes("[oh{]g_[oh}]", "attribute(name=oh range=open value={) note(pitch=g shape=punctum)[episema] attribute(name=oh range=close value=})")
notes("g_[uh:l+1mm]", "note(pitch=g shape=punctum)[episema attribute(name=uh value=l+1mm)]")
notes("g[ll:0][hl:1][oll:1]", "note(pitch=g shape=punctum)[attribute(name=ll value=0) attribute(name=hl value=1) attribute(name=oll value=1)]")
notes("[oll:1;2mm]g[ull:0{1]h[ull:}]", "attribute(name=oll value=1;2mm) note(pitch=g shape=punctum)"
  .. " attribute(name=ull range=open value=0{1) note(pitch=h shape=punctum) attribute(name=ull range=close value=})")
notes("gf[shape:stroke]", "note(pitch=g shape=punctum) note(pitch=f shape=punctum)[attribute(name=shape value=stroke)]")
notes("g[nv:\\bye][gv:\\x][ev:]", "note(pitch=g shape=punctum)[attribute(name=nv tex=true value=\\bye)]"
  .. " attribute(name=gv tex=true value=\\x) attribute(name=ev tex=true value=)", "tex-ignored 3:3, tex-ignored 3:12, tex-ignored 3:19")
notes("g[nm1][em2]", "note(pitch=g shape=punctum)[attribute(name=nm tex=true value=1)] attribute(name=em tex=true value=2)",
  "tex-ignored 2:1, tex-ignored 4:3, undefined-macro 4:8", "def-m1: \\bye;\n")
notes("[alt:\\bye]g[cs:{x}]", "attribute(name=alt tex=true value=\\bye) note(pitch=g shape=punctum)[attribute(name=cs tex=true value={x})]",
  "tex-ignored 3:2, tex-ignored 3:13")
notes("[alt-l:\\a][alt-c:\\a][alt-r:\\a]", "attribute(name=alt-l tex=true value=\\a) attribute(name=alt-c tex=true value=\\a)"
  .. " attribute(name=alt-r tex=true value=\\a)", "tex-ignored 3:2, tex-ignored 3:12, tex-ignored 3:22")
notes("g[cn:\\x]", "note(pitch=g shape=punctum)[attribute(name=cn value=\\x)]")
notes("g[ob:1;\\hsize]", "note(pitch=g shape=punctum)[attribute(name=ob tex=true value=1;\\hsize)]", "tex-ignored 3:3")
notes("g[foo:bar]", "note(pitch=g shape=punctum) unknown", "unknown-attribute 3:3")
notes("g[ob:7]", "note(pitch=g shape=punctum) unknown", "bad-attribute 3:3")
notes("g[oh:]", "note(pitch=g shape=punctum) unknown", "bad-attribute 3:3")
notes("g[cs:a", "note(pitch=g shape=punctum) unknown", "not-closed 3:3")
notes("g[ob:1{]", "note(pitch=g shape=punctum)[attribute(name=ob range=open value=1{)]", "not-closed 3:3")
notes("g[ob:1{]h[ub:1}]", "note(pitch=g shape=punctum)[attribute(name=ob range=open value=1{)] note(pitch=h shape=punctum) unknown",
  "not-closed 3:3, not-open 3:11")
notes("g[ob:1{]h[ocb:1}]", "note(pitch=g shape=punctum)[attribute(name=ob range=open value=1{)] note(pitch=h shape=punctum) unknown",
  "not-closed 3:3, not-open 3:11")

-- NABC
notes("g|vi|h|ta>", "note(pitch=g shape=punctum) nabc(text=vi voice=1) note(pitch=h shape=punctum) nabc(text=ta> voice=1)",
  "nabc-ignored 4:4, nabc-ignored 4:9", "nabc-lines: 1;\n")
notes("g||ta|h", "note(pitch=g shape=punctum) nabc(text=ta voice=2) note(pitch=h shape=punctum)", "nabc-ignored 4:5", "nabc-lines: 2;\n")
notes("g|vi||ta", "note(pitch=g shape=punctum) nabc(text=vi voice=1) empty nabc(text=ta voice=1)",
  "nabc-ignored 4:4, empty-figure 4:7, nabc-ignored 4:8", "nabc-lines: 1;\n")
notes("|vi", "empty nabc(text=vi voice=1)", "empty-figure 4:2, nabc-ignored 4:3", "nabc-lines: 1;\n")
notes("g|vi|", "note(pitch=g shape=punctum) nabc(text=vi voice=1)", "nabc-ignored 4:4", "nabc-lines: 1;\n")
notes("g|vi", "note(pitch=g shape=punctum) nabc(text=vi voice=1)", "nabc-without-header 3:3, nabc-ignored 3:4")
T.equal(gabc.codes["nabc-ignored"], "adiastematic neumes, which uTqueanT does not engrave", "nabc-ignored description")

-- What has no meaning
T.equal(notes("g95é\u{A0}h", "note(pitch=g shape=punctum) unknown note(pitch=h shape=punctum)", "unknown-character 3:3")[2].source,
  "95é\u{A0}", "characters without a meaning are kept")
notes("gt-", "note(pitch=g shape=punctum) unknown unknown", "unknown-character 3:3, unknown-character 3:4")

-- An item keeps what was written, with its signs
do
  local source = "c4@f3 -gv_0'1.[cs:x]/ixi@[fgO1h__];3::z+j+G0~r1/[2]!//g"
  local sources = {}
  for i, item in ipairs(gabc.read(header .. "(" .. source .. ")").syllables[1].notes) do sources[i] = item.source end
  T.equal(table.concat(sources), source, "the sources of all the items")
  T.equal(table.concat({ table.unpack(sources, 1, 3) }, "|"), "c4@f3| |-gv_0'1.[cs:x]", "the source of an item with its signs")
end

-- Severities and messages
do
  local score = gabc.read(header .. "<foo>(g95)", "a.gabc")
  T.equal(score.diagnostics[1].severity, "warning", "severity of a warning")
  T.equal(score.diagnostics[2].severity, "error", "severity of an error")
  T.equal(gabc.where(score.diagnostics[2]) .. ": " .. score.diagnostics[2].message, "a.gabc:3:8: '95' has no meaning in the notes", "a message")
end

-- Nothing makes the reader stop: cut, joined and random files. Every element has
-- its place, every code is known, and what is written is at its place.
do
  local sample = "name: Kyrie;\nstaff-lines: 4;\nnabc-lines: 1;\n%%\n(c4@f3) <i>Ký</i>{ri}<sp>'ae</sp>(-gv_0'1.|vi|h~) % c\r\n"
    .. "e[lord](ixi/[2]@[ghi__]) *(;3) <v>\\x</v>lé(g[ob:1{]h[ob:1}]!/G0z+) <alt>a</alt><e>i</e>$(son.<pr:.5>(g+::)"
  local tokens = { "(", ")", "[", "]", "{", "}", "<", ">", "|", "$", "%", ";", ":", "\n", "\r", " ", "/", "!", "@", "-", "_", ".",
    "'", "g", "G", "c4", "z", "0", "<v>", "</v>", "<i>", "</i>", "<e>", "@[", "[[", "]]", "[cs:", "[oh:{]", "%%\n", "é", "\xE9", "\0" }
  local function sound(source)
    local ok, score = pcall(gabc.read, source, "f")
    if not ok then return false, score end
    local clean = source:gsub("\r\n?", "\n")
    local lines = {}
    for line in (clean .. "\n"):gmatch("([^\n]*)\n") do lines[#lines + 1] = line end
    local valid = utf8.len(clean)
    for _, d in ipairs(score.diagnostics) do
      if not (gabc.codes[d.code] and d.message ~= "" and d.line <= #lines and d.column >= 1) then return false, d.code end
    end
    for _, syllable in ipairs(score.syllables) do
      if not (syllable.line and syllable.starts_word ~= nil and syllable.ends_word ~= nil) then return false, "syllable" end
      for _, item in ipairs(syllable.notes) do
        local line = lines[item.line]
        local from = valid and utf8.offset(line, item.column)
        local first = item.source:match("^[^\n]*")
        if item.source == "" and item.type ~= "empty" or valid and line:sub(from, from + #first - 1) ~= first then return false, item.source end
      end
    end
    return true
  end
  local seed = 1
  local function random(n) -- the same numbers everywhere
    seed = (seed * 16807) % 2147483647
    return seed % n + 1
  end
  local failed
  local function try(source)
    local ok, message = sound(source)
    if not ok and not failed then failed = ("%q: %s"):format(source, tostring(message)) end
  end
  for i = 0, #sample do
    try(sample:sub(1, i))
    try("%%\n" .. sample:sub(i + 1))
    for _ = 1, 5 do try(sample:sub(1, i) .. tokens[random(#tokens)] .. sample:sub(i + random(3))) end
  end
  for _ = 1, 3000 do
    local parts = { random(2) == 1 and "%%\n" or "%%\n(" }
    for i = 2, random(30) + 1 do parts[i] = tokens[random(#tokens)] end
    try(table.concat(parts))
  end
  T.check(not failed, "a broken file: " .. tostring(failed))
end
