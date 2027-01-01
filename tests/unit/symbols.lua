-- Chord symbols: how they are read and spelled, the note that each one belongs to, and
-- what they move on the staff.
local T, font = ...
local symbols = require("utqueant.symbols")
local model = require("utqueant.model")
local layout = require("utqueant.layout")

-- what is written = root, quality, bass
for written, wanted in pairs {
  C = "C||", ["F#m"] = "F#|m|", Bb7M = "Bb|7M|", G7 = "G|7|", ["Am7/C"] = "A|m7|C", ["D7/F#"] = "D|7|F#",
  ["F##"] = "F##||", Ebb = "Ebb||", ["Ebbm/Gbb"] = "Ebb|m|Gbb", ["Cbb5"] = "Cbb|5|", ["C(b5)"] = "C|(b5)|",
  Cmaj7 = "C|7M|", CM7 = "C|7M|", C7M = "C|7M|", ["Cmaj9"] = "C|7M(9)|", ["C7M(9)"] = "C|7M(9)|", ["CM13(#11)"] = "C|7M(#11,13)|",
  Cmin = "C|m|", ["C-"] = "C|m|", ["C-7"] = "C|m7|", Cm7M = "C|m7M|", CmM7 = "C|m7M|", ["Cm(maj7)"] = "C|m7M|", ["C-(7M)"] = "C|m7M|",
  Cdim = "C|dim|", ["C°"] = "C|dim|", Co7 = "C|dim7|", ["C°7"] = "C|dim7|", ["Cø"] = "C|m7(b5)|", ["Cø7"] = "C|m7(b5)|",
  Cm7b5 = "C|m7(b5)|", ["Cm7(b5)"] = "C|m7(b5)|", ["C+"] = "C|aug|", Caug = "C|aug|", ["C+7"] = "C|7(#5)|", ["C7#5"] = "C|7(#5)|",
  Csus = "C|sus4|", Csus2 = "C|sus2|", C7sus4 = "C|7sus4|", ["C7sus4(b9)"] = "C|7sus4(b9)|", C5 = "C|5|",
  C6 = "C|6|", Cm6 = "C|m6|", ["C6/9"] = "C|6/9|", C69 = "C|6/9|", ["C6/9/E"] = "C|6/9|E",
  C9 = "C|9|", Cm11 = "C|m11|", C13 = "C|13|", Cadd9 = "C|add9|", ["C(add9)"] = "C|add9|", ["C(9)"] = "C|(9)|", Cadd11 = "C|add11|", Cadd13 = "C|add13|",
  ["Cm7M(9)"] = "C|m7M(9)|", ["Cm(maj7,9)"] = "C|m7M(9)|", ["Cm(maj7)(9)"] = "C|m7M(9)|", ["C-(M7,#11,9)/Eb"] = "C|m7M(9,#11)|Eb", ["Cm7M(#11)"] = "C|m7M(#11)|", Cm7Madd9 = "C|m7Madd9|",
  ["C7(b9,#11)"] = "C|7(b9,#11)|", ["C7(#11, b9)"] = "C|7(b9,#11)|", ["C7#11b9"] = "C|7(b9,#11)|", ["C7(13)"] = "C|7(13)|",
  [" G7 "] = "G|7|", ["F♯m"] = "F#|m|", ["B♭"] = "Bb||", ["F𝄪"] = "F##||", ["E𝄫"] = "Ebb||",
} do
  local symbol, known = symbols.parse(written)
  T.check(known, "recognised: " .. written)
  T.equal(("%s|%s|%s"):format(symbol.root, symbol.quality, symbol.bass or ""), wanted, written)
  T.equal(symbol.text, written:match("^%s*(.-)%s*$"), "the text of " .. written)
  -- what is printed can be read again, as the same chord
  for _, style in ipairs { "7M", "maj7", "M7", "written" } do
    local text = ""
    for _, piece in ipairs(symbols.pieces(symbol, style)) do
      text = text .. (piece.text or ({ accidentalSharp = "#", accidentalFlat = "b", accidentalDoubleSharp = "##", accidentalDoubleFlat = "bb" })[piece.sign])
    end
    local again, still = symbols.parse(text)
    T.check(still and symbols.equal(symbol, again), ("%s in the style %s, as %s"):format(written, style, text))
  end
end
for _, written in ipairs { "c", "H7", "X", "Cx", "C/9", "C7/9", "C7/", "C/c", "C79", "C7(", "C7()", "C7(b9", "C7(b9,b9)", "C7(7)", "Cm(maj7,)", "Cm(maj7,9", "Cm(maj7,7)", "H♭7", "Cmm", "C M7", "NC", "n.c.", "N.C.7", "N.C", "%", "C4", "C###" } do
  local symbol, known = symbols.parse(written)
  T.check(not known and symbol.text == written and not symbol.root, "not recognised: " .. written)
end
T.equal(symbols.parse("  "), nil, "an empty symbol")
T.check(symbols.parse("N.C.").none, "no harmony")

-- the accidentals of Unicode in a symbol that is not recognised
do
  local out = {}
  for i, piece in ipairs(symbols.literal("H♭7b♯♯𝄫#")) do out[i] = piece.text or "<" .. piece.sign:sub(11) .. ">" end
  T.equal(table.concat(out, "|"), "H|<Flat>|7b|<Sharp>|<Sharp>|<DoubleFlat>|#", "every character of an unknown symbol")
end

local function printed(text, style)
  local out = {}
  for i, piece in ipairs(symbols.pieces(symbols.parse(text), style)) do out[i] = piece.text or "<" .. piece.sign:sub(11) .. ">" end
  return table.concat(out)
end
for _, case in ipairs {
  { "F#m", "7M", "F<Sharp>m" }, { "Bbmaj7", "7M", "B<Flat>7M" }, { "Bb7M", "maj7", "B<Flat>maj7" }, { "Bb7M", "M7", "B<Flat>M7" },
  { "Bb7M", "written", "B<Flat>7M" }, { "C-7b5/Bb", "written", "C-7<Flat>5/B<Flat>" }, { "C-7b5/Bb", "7M", "Cm7(<Flat>5)/B<Flat>" },
  { "C7M(9)", "maj7", "Cmaj9" }, { "C7M(9)", "M7", "CM9" }, { "Cmaj9", "7M", "C7M(9)" }, { "C7M(9,#11)", "maj7", "Cmaj9(<Sharp>11)" },
  { "C7M(#11,13)", "maj7", "Cmaj13(<Sharp>11)" }, { "Cm7M", "maj7", "Cm(maj7)" }, { "Cm7M(9)", "maj7", "Cm(maj7,9)" }, { "Cm7M", "M7", "CmM7" },
  { "F##", "7M", "F<DoubleSharp>" }, { "Ebb/Gbb", "7M", "E<DoubleFlat>/G<DoubleFlat>" }, { "N.C.", "maj7", "N.C." },
} do T.equal(printed(case[1], case[2]), case[3], case[1] .. " in the style " .. case[2]) end

-- ---- the notes ----

local function size(width) return { width = width or 2, height = 1.7, depth = 0.1, source = "" } end
local function new(mode)
  local s = model.new { mode = mode }
  s:add_staff { id = "s" }
  return s
end
local function symbol(s, text, t)
  t = t or {}
  return s:add_symbol { text = text, print = t.print or size(), note = t.note, voice = t.voice, origin = t.origin or "here" }
end
local function of(s)
  local out = {}
  for _, voice in ipairs(s.voices) do
    for _, event in ipairs(voice.events) do
      if event.kind == "note" then out[#out + 1] = event.id .. (event.symbol and "=" .. event.symbol.text or "") end
    end
  end
  return table.concat(out, " ")
end
local function fails(s, message, label)
  T.check(not s:finish() and #s.errors == 1 and s.errors[1].message:find(message, 1, true) and s.errors[1].origin == "here",
    label .. ": " .. tostring((s.errors[1] or {}).message) .. (s.errors[2] and " and " .. s.errors[2].message or ""))
end

-- the next note, whatever comes before it, and the named one, written before or after
do
  local s = new("measured")
  symbol(s, "C")
  s:add_note { id = "a", text = "c'4" }
  s:add_note { id = "b", text = "c'4" }
  symbol(s, "D")
  s:add_bar { type = "single" }
  s:add_break {}
  s:set_clef("bass")
  s:add_note { id = "c", text = "r4" }
  symbol(s, "E", { note = "d" })
  symbol(s, "F", { note = "b" })
  s:add_note { id = "d", text = "c'4", tie = "true" }
  symbol(s, "G")
  s:add_note { id = "e", text = "c'4" }
  T.check(s:finish(), "symbols in order")
  T.equal(of(s), "a=C b=F c=D d=E e=G", "the note of each symbol")
  local found = s:describe().voices[1].events[1].symbol
  T.equal(("%s %s %s %s"):format(found.text, found.root, found.quality, found.origin), "C C  author", "the report")
end
-- each voice has its own next note, and \syl gives it to the first one
do
  local s = new("measured")
  s:add_voice { id = "v" }
  s:add_staff { id = "t" }
  symbol(s, "C") -- no voice yet on this staff
  s:add_voice { id = "w" }
  symbol(s, "G", { voice = "v" })
  s:add_note { id = "w1", voice = "w", text = "c'2" }
  s:add_note { id = "v1", voice = "v", text = "r2" }
  symbol(s, "D")
  s:add_shorthand { notes = "d'4 e'4", text = T.text(1, { plain = "a" }), voice = "w" }
  s:add_note { id = "v2", voice = "v", text = "c'2" }
  T.check(not s:finish(), "two symbols at one time")
  T.equal(of(s), "v1=G v2 w1=C auto-1=D auto-2", "the next note of each voice")
end

do
  local s = new("free")
  symbol(s, "C") symbol(s, "G")
  s:add_note { text = "g'" }
  fails(s, "the chord symbols 'C' and 'G' are for the same note", "two symbols before a note")
  s = new("free")
  symbol(s, "C")
  s:add_note { id = "n", text = "g'" }
  symbol(s, "G", { note = "n" })
  fails(s, "the note 'n' already has the chord symbol 'C'", "two symbols on a note")
  s = new("free")
  s:add_note { text = "g'" }
  symbol(s, "G")
  fails(s, "no note follows the chord symbol 'G'", "no note after a symbol")
  s = new("free")
  symbol(s, "G")
  fails(s, "no note follows the chord symbol 'G'", "a symbol without music")
  s = new("free")
  symbol(s, " ")
  s:add_note { text = "g'" }
  fails(s, "the chord symbol is empty", "an empty symbol")
  s = new("free")
  s:add_note { text = "g'" }
  symbol(s, "G", { note = "x" })
  fails(s, "there is no note with the identifier 'x'", "an unknown note")
  s = new("free")
  s:add_note { text = "g'" }
  symbol(s, "G", { voice = "x" })
  fails(s, "there is no voice with the identifier 'x'", "an unknown voice")
  s = new("measured")
  s:add_voice { id = "v" }
  s:add_note { id = "n", text = "g'4" }
  s:add_voice { id = "w" }
  s:add_note { text = "g'4" }
  symbol(s, "G", { voice = "w", note = "n" })
  fails(s, "the note 'n' belongs to voice 'v', not to 'w'", "a note of another voice")
  s = new("free")
  symbol(s, "H7") symbol(s, "N.C.", { note = "n" })
  s:add_note { text = "g'" }
  s:add_note { id = "n", text = "g'" }
  T.check(s:finish() and #s.warnings == 1 and s.warnings[1].origin == "here"
    and s.warnings[1].message == "the chord symbol 'H7' is not recognised; it is printed as it was written", "the warning")
end

-- at one time: equal symbols of two voices are printed once, whatever their spelling
local function pair(a, b)
  local s = model.new { mode = "measured" }
  for i, id in ipairs { "v", "r", "l" } do
    s:add_staff { id = id, group = i > 1 and "organ" or nil }
    s:add_voice { id = id .. "1" }
    if i == 3 then symbol(s, b) end
    if i == 1 then symbol(s, a) end
    s:add_note { id = id .. "n", text = "g'2" }
  end
  return s
end
for a, b in pairs { C7M = "Cmaj7", ["N.C."] = "N.C.", hm = "hm", ["Am7/C"] = "A-7/C" } do
  local s = pair(a, b)
  T.check(s:finish() and not s.ids.vn.symbol.same_as and s.ids.ln.symbol.same_as == s.ids.vn.symbol, a .. " and " .. b .. " are the same")
  local count, x = 0, nil
  for _, op in ipairs(assert(layout.score(s, { width = 60, font = font }))[1].ops) do
    if op.role == "chord-symbol" then count, x = count + 1, op.note end
  end
  T.check(count == 1 and x == "vn", "one symbol, over the highest staff that has it")
end
for a, b in pairs { C = "Cm", ["N.C."] = "C", ["Am7/C"] = "Am7", hm = "ho", G7 = "hm" } do
  fails(pair(a, b), ("the chord symbol '%s' of the note 'ln' is at the same time as '%s' of the note 'vn', in voice 'v1'"):format(b, a), a .. " and " .. b)
end

-- ---- the staff ----

-- mode, widths: of the symbols, false for none. Returns the system and the places of the heads.
local function line(widths, options, write)
  options = options or {}
  local s = model.new { mode = options.mode or "measured" }
  s:add_staff { id = "s" }
  for i, width in ipairs(widths) do
    if write then write(s, i) end
    if width then symbol(s, "C", { print = { width = width, height = 1.7, depth = options.depth or 0, source = "C" } }) end
    s:add_note { id = "n" .. i, text = (options.notes and options.notes[i] or "g'") .. (options.mode and "" or "4") }
  end
  T.check(s:finish(), "the score of a line")
  local systems, problem = layout.score(s, { width = options.width or 100, font = font, chord_symbol_distance = options.distance,
    chord_symbol_separation = (options.options or {}).chord_symbol_separation, chord_symbol_clearance = (options.options or {}).chord_symbol_clearance })
  local xs, rows = {}, {}
  for _, system in ipairs(systems or {}) do
    for _, op in ipairs(system.ops) do
      if op.role == "note" then xs[#xs + 1] = op.center elseif op.role == "chord-symbol" then rows[#rows + 1] = op end
    end
  end
  return systems, xs, rows, problem
end
local _, plain = line { false, false, false }
local _, narrow = line { 1, 1, 1 }
for i, x in ipairs(plain) do T.near(narrow[i], x, 1e-9, "a narrow symbol moves no note") end
local _, wide, row = line { 9, false, 9 }
T.near(wide[2], plain[2], 1e-9, "a symbol may pass over the next note")
T.near(row[2].x - row[1].x, 10.2, 1e-9, "1.2 between two symbols")
T.near(wide[3] - wide[1], 10.2, 1e-9, "the note goes with its symbol")
local _, free = line({ 4, 4 }, { mode = "free" })
T.near(free[2] - free[1], 5.2, 1e-9, "also in chant")
-- a row of bars with a text, which is placed after the note that follows it
do
  local function write(s, i)
    if i == 2 then
      s:add_bar { id = "b", type = "minima" }
      s:add_bar_syllable { bar = "b", stanza = 1, text = T.text(1, { plain = "†", sign = "†" }) }
    end
  end
  local _, xs = line({ 12, 2 }, { mode = "free" }, write)
  T.near(xs[2] - xs[1], 13.2, 1e-9, "also with a text under the bar between them")
end

-- the height of the row
local edge = 2 + font.defaults.staffLineThickness / 2
local _, _, low = line({ 2, 2 }, { depth = 0.5, notes = { "d''", "d''" } })
T.near(low[1].y, edge + 0.8 + 0.5, 1e-9, "above the staff")
_, _, low = line({ 2, 2 }, { distance = 0, notes = { "d''", "d''" } })
T.near(low[1].y, edge, 1e-9, "without a distance")
local systems, _, high = line({ 2, 2, false }, { notes = { "g'", "a'''", "c''''" } })
T.near(high[2].y, 6.5 + font:box("noteheadBlack").top + 0.8, 1e-9, "above the highest head below a symbol")
T.equal(high[1].y, high[2].y, "one row")
T.near(systems[1].top, high[1].y + 1.7, 1e-9, "the height of the system")
_, _, high = line({ 2, false, 2 }, { notes = { "d''", "c''''", "d''" } })
T.near(high[1].y, edge + 0.8, 1e-9, "a high note between two symbols changes nothing")

-- a symbol ends with the line, and makes it break
local broken, _, parts = line({ 9, 9, 9, 9 }, { width = 32 })
T.equal(#broken, 2, "symbols too wide for one line")
for _, op in ipairs(parts) do T.check(op.x + 9 <= 32 + 1e-9, "a symbol inside the line") end
local _, _, _, problem = line({ 40 }, { width = 32 })
T.check(problem and problem.message:find("staff spaces, but the line has 32.0", 1, true), "a symbol wider than the line")

-- settings
T.equal(layout.distance("chord_symbol_size"), 2.0, "the default size, chosen by the maintainer")
for _, case in ipairs {
  { "chord_symbol_distance", "-1", "chord-symbol-distance must be a non-negative number, not '-1'" },
  { "chord_symbol_size", "0", "chord-symbol-size must be a positive number, not '0'" },
  { "chord_symbol_size", "2pt", "chord-symbol-size must be a positive number, not '2pt'" },
} do
  local value, message = layout.distance(case[1], case[2])
  T.check(not value and message == case[3], case[3])
end
T.equal(layout.distance("chord_symbol_distance", "0"), 0, "no distance")
-- the separation and the clearance, in the layout
do
  local _, xs = line({ 9, 9 }, { options = { chord_symbol_separation = 3 } })
  T.near(xs[2] - xs[1], 12, 1e-9, "chord-symbol-separation")
  local notes = { "d''", "c''''", "d''" }
  local _, _, near = line({ 2, false, 2 }, { notes = notes, options = { chord_symbol_clearance = 3 } })
  T.near(near[1].y, 7.5 + font:box("noteheadBlack").top + 0.8, 1e-9, "chord-symbol-clearance")
end
