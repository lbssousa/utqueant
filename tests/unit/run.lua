local T = dofile((os.getenv("UTQUEANT_ROOT") or ".") .. "/tests/lib.lua")
local json = require("utqueant.json")
local pitch = require("utqueant.pitch")
local keys = require("utqueant.keys")
local bars = require("utqueant.bars")
local model = require("utqueant.model")
local spacing = require("utqueant.spacing")
local breaking = require("utqueant.breaking")
local layout = require("utqueant.layout")
local slur = require("utqueant.slur")
local changes = require("utqueant.changes")
local smufl = require("utqueant.smufl")
local vowels = require("utqueant.vowels")
local signs = require("utqueant.signs")

-- JSON
T.equal(json.encode(json.decode('{"b":[1,2.5,"\\u00e9\\n"],"a":{"x":true}}')),
  '{"a":{"x":true},"b":[1,2.5,"é\\u000a"]}', "JSON round trip")

-- pitches (S1: the number is the duration)
local n = pitch.parse("g'4.")
T.equal(n.pitches[1].step, 32, "g' is G4")
T.equal(tostring(n.duration), "3/8", "g'4. lasts three eighths")
T.equal(pitch.position(n.pitches[1], "treble"), -1, "g' sits on the second line")
T.equal(pitch.position(pitch.parse("f").pitches[1], "bass"), 1, "f sits on the fourth line in bass")
T.equal(pitch.position(pitch.parse("c'").pitches[1], "alto"), 0, "c' is the centre in alto")
T.equal(pitch.parse("bes").pitches[1].alter, -1, "bes is flat")
T.equal(#pitch.parse("<g c' e'>2").pitches, 3, "chord of three notes")
T.equal(#pitch.parse_list("<g b> a'"), 2, "a chord with spaces is one note")
local function groups(text)
  local notes, message = pitch.parse_list(text)
  if not notes then return message end
  local out = {}
  for i, note in ipairs(notes) do out[i] = note.group or "-" end
  return table.concat(out, " ")
end
T.equal(groups("g' a' b'"), "- - -", "notes without a separator have no group")
T.equal(groups("g' a' / b' / a' g'"), "1 1 2 3 3", "groups of a syllable")
T.equal(groups("g'/a' b'/<c' e'>"), "1 2 2 3", "separators without spaces")
T.equal(tostring(pitch.parse_list("g'8 / a'")[2].duration), "1/8", "a duration carries over a separator")
for text, message in pairs {
  ["/ g'"] = "needs a note before it", ["g' /"] = "needs a note after it", ["/"] = "needs a note before it",
  ["g' // a'"] = "two separators", ["g' / / a'"] = "two separators", ["<g' / b'>"] = "inside the chord",
} do
  T.check(groups(text):find(message, 1, true), ("'%s' must be rejected: %s"):format(text, groups(text)))
end
for short, long in pairs {
  ["es"] = "ees", ["as"] = "aes", ["eses"] = "eeses", ["ases"] = "aeses", ["es''"] = "ees''", ["as,"] = "aes,",
} do
  local a, b = pitch.parse(short), pitch.parse(long)
  if T.check(a and b, short .. " and " .. long .. " are notes") then
    T.equal(a.pitches[1].step, b.pitches[1].step, short .. ": step")
    T.equal(a.pitches[1].alter, b.pitches[1].alter, short .. ": alteration")
  end
end
do
  local list, out = pitch.parse_list("es' as'4./eses' <as, es ases'>8 e a es"), {}
  for i, note in ipairs(list or {}) do
    local names = {}
    for k, p in ipairs(note.pitches) do names[k] = p.step .. ":" .. p.alter end
    out[i] = table.concat(names, "+") .. "/" .. note.group .. "/" .. tostring(note.duration)
  end
  T.equal(table.concat(out, " "), "30:-1/1/nil 33:-1/1/3/8 30:-2/2/3/8 19:-1+23:-1+33:-2/2/1/8 23:0/2/1/8 26:0/2/1/8 23:-1/2/1/8",
    "short names in a list")
end
for _, bad in ipairs { "bs'", "ds", "bses", "ass", "esis", "esses", "asas", "eeseses", "s", "h'", "g'3", "g'4x", "4", "", "g',", "<>" } do
  T.check(not pitch.parse(bad), "'" .. bad .. "' must be rejected")
end

-- key signatures
for text, key in pairs { ["0"] = 0, ["7"] = 7, ["-7"] = -7, [" +3 "] = 3, ["-0"] = 0 } do
  T.equal(keys.parse(text), key, "the key '" .. text .. "'")
end
for _, bad in ipairs { "", "8", "-8", "1.5", "2.0", "0x2", "1e0", "d", "2 sharps", "--1", "99999999999999999999" } do
  local key, message = keys.parse(bad)
  T.check(not key and message:find("not '" .. bad .. "'", 1, true), "the key '" .. bad .. "' must be rejected")
end
local sharps, flats = "fcgdaeb", "beadgcf"
for clef, info in pairs(pitch.clefs) do
  T.equal(#keys.signature(0, clef), 0, clef .. ": no signature")
  for key = -7, 7 do
    local signs, letters = keys.signature(key, clef), ""
    for _, sign in ipairs(signs) do
      letters = letters .. ("cdefgab"):sub((info.center + 2 * sign.y) % 7 + 1):sub(1, 1)
      T.equal(sign.alter, key > 0 and 1 or -1, clef .. ": kind of sign")
      T.check(math.abs(sign.y) <= 2.5, clef .. ": a sign off the staff")
    end
    T.equal(letters, (key > 0 and sharps or flats):sub(1, math.abs(key)), ("%s: order for %d"):format(clef, key))
  end
end
-- which notes show a sign: only those that differ from the signature, each time
local function shown(key, text)
  local events, out = {}, {}
  for i, note in ipairs(pitch.parse_list(text)) do
    events[i] = { kind = "note", pitches = note.pitches }
  end
  table.insert(events, 2, { kind = "bar" })
  local signs = keys.signs(events, key)
  for _, event in ipairs(events) do
    for i in ipairs(event.pitches or {}) do out[#out + 1] = tostring(signs[event][i] or "-") end
  end
  return table.concat(out, " ")
end
T.equal(shown(0, "f fis bes b beses"), "- 1 -1 - -2", "signs without a signature")
T.equal(shown(2, "fis f f' fis' cis c g gis fisis fes"), "- 0 0 - - 0 - 1 2 -1", "signs with two sharps")
T.equal(shown(-3, "bes b ees' e' aes a beses d"), "- 0 - 0 - 0 -2 -", "signs with three flats")
T.equal(shown(7, "c cis b bis"), "0 - 0 -", "signs with seven sharps")
T.equal(shown(-7, "c ces f fes"), "0 - 0 -", "signs with seven flats")
T.equal(shown(1, "<d f> <d fis>"), "- 0 - -", "signs of chords")

-- bars: both ends, on five and four lines
local defaults = { thinBarlineThickness = 0.16, thickBarlineThickness = 0.5, barlineSeparation = 0.4, thinThickBarlineSeparation = 0.4 }
local function range(name, lines, style)
  local bar, message = bars.resolve(name, { lines = lines, style = style, defaults = defaults })
  return bar and bar.from, bar and bar.to, message
end
local expected = {
  { "minimis", 5, "gregorio", 2.25, 2.75 }, { "minimis", 5, "compact", 1.75, 2.25 },
  { "minima", 5, "gregorio", 1.2, 2.8 }, { "minima", 5, "compact", 1.2, 2.8 }, { "minor", 5, "gregorio", -1.5, 1.5 },
  { "minor", 5, "compact", -1, 1 }, { "maior", 5, "gregorio", -2, 2 }, { "finalis", 5, "gregorio", -2, 2 },
  { "minima", 4, "gregorio", 0.7, 2.3 }, { "maior", 4, "gregorio", -1.5, 1.5 },
  { "dominican(1)", 5, "gregorio", -2, -0.5 }, { "dominican(2)", 5, "gregorio", -2.5, -1 },
  { "dominican(7)", 5, "gregorio", 1, 2.5 }, { "dominican(8)", 5, "gregorio", 0.5, 2 },
}
for _, e in ipairs(expected) do
  local from, to = range(e[1], e[2], e[3])
  T.near(from, e[4], 1e-9, e[1] .. " bottom on " .. e[2] .. " lines")
  T.near(to, e[5], 1e-9, e[1] .. " top on " .. e[2] .. " lines")
end
T.check(not range("dominican(7)", 4), "dominican(7) does not exist on four lines")
T.check(not range("dominican(9)", 5), "dominican(9) does not exist")
local final = bars.resolve("final", { defaults = defaults })
T.near(bars.anchor(final, "center"), 0, 1e-9, "centre of the final bar")
T.near(final.right - final.left, 0.16 + 0.4 + 0.5, 1e-9, "width of the final bar")
T.near(bars.anchor(final, "stroke(2)"), final.right - 0.25, 1e-9, "stroke(2) of the final bar")
T.check(not bars.anchor(final, "stroke(3)"), "stroke(3) does not exist")
T.check(bars.new("inner", { from = 1, to = 2 }, "minima"), "a new bar type")
T.equal(select(2, range("inner", 5)), 2, "top of the new bar")
T.check(not bars.new("minima", {}, "maior"), "a type cannot be redefined")
T.check(bars.new("from-dominican", { style = "dotted" }, "dominican(7)"), "a Dominican bar as the base")
T.near(range("from-dominican", 5), 1, 1e-9, "bottom of the bar based on dominican(7)")
T.near(select(2, range("from-dominican", 5)), 2.5, 1e-9, "top of the bar based on dominican(7)")
T.check(not range("from-dominican", 4), "a bar based on dominican(7) does not exist on four lines")
for _, bad in ipairs {
  { { strokes = "two" }, "maior", "needs a number in 'strokes'" }, { { strokes = "1.5" }, "maior", "cannot have '1.5' strokes" },
  { { strokes = "-1" }, "maior", "cannot have" }, { { from = "x", to = "1" }, "maior", "needs a number in 'from'" },
  { { style = "dashed" }, "maior", "unknown style" }, { { from = "1" }, "maior", "needs both" },
  { {}, "dominican(9)", "does not exist" }, { {}, "nothing", "unknown bar type" },
} do
  local new, message = bars.new("bad", bad[1], bad[2])
  T.check(not new and message:find(bad[3], 1, true), "a bad bar type: expected '" .. bad[3] .. "', got " .. tostring(message))
end

-- vowels
vowels.load(T.root .. "/data/utqueant-vowels.dat")
local function centre(word, language)
  local first, last = vowels.find_center(vowels.chars(word), vowels.rules(language))
  return first and (first .. "-" .. last)
end
T.equal(centre("quam", "latin"), "3-3", "quam: the u of qu is not a vowel")
T.equal(centre("glo", "la"), "3-3", "glo, through an alias")
T.equal(vowels.rules("klingon"), nil, "unknown language")

-- model: identifiers
local function score(mode) return model.new { mode = mode or "free" } end
local s = score()
s:add_note { id = "n1", text = "g'" }
s:add_note { id = "n1", text = "a'", origin = "x.tex:2" }
T.check(#s.errors == 1 and s.errors[1].origin == "x.tex:2", "a repeated identifier reports its origin")
s = score()
s:add_syllable { note = "ghost", text = T.text(1) }
T.equal(#s.errors, 1, "a missing reference")
s = score()
s:add_note { id = "n1", text = "g'" }
s:add_mark { bar = "n1", text = T.text(1) }
T.check(#s.errors == 1 and s.errors[1].message:find("is a note, not a bar"), "a link to the wrong kind")
-- the clef goes to the staff of the last voice, or to a staff declared later
s = score()
s:add_staff { id = "a" }
s:add_staff { id = "b" }
s:add_voice { id = "v", staff = "a" }
s:set_clef("bass")
T.equal(s.ids.a.clef .. " " .. s.ids.b.clef, "bass treble", "the clef of the last voice's staff")
s:add_staff { id = "c" }
s:set_clef("alto")
T.equal(s.ids.a.clef .. " " .. s.ids.c.clef, "bass alto", "the clef of a staff declared after the voice")
-- the key follows the same rule, and is never lost
s = score()
s:add_staff { id = "a", key = "1" }
s:add_staff { id = "b" }
s:add_voice { id = "v", staff = "a" }
s:set_key("-2")
T.equal(s.ids.a.key .. " " .. s.ids.b.key, "-2 0", "the key of the last voice's staff")
s:add_staff { id = "c" }
s:set_key("3")
T.equal(s.ids.a.key .. " " .. s.ids.c.key, "-2 3", "the key of a staff declared after the voice")
s:set_key("9")
T.check(#s.errors == 1 and s.ids.c.key == 3, "a wrong key is an error")
s:set_key("0")
T.check(s:finish() == false and #s.errors == 1, "a staff without a voice and without a key is accepted")
s = score()
s:set_key("2")
s:add_staff { id = "music" }
s:add_note { text = "g'" }
T.check(not s:finish() and s.errors[1].message:find("no voice uses it", 1, true), "a key on a staff without music")
s = score()
s:set_key("0")
s:add_note { text = "g'" }
T.check(s:finish() and s:describe().staves[1].key == nil, "a key of 0 is no key")
s = score()
s:add_note { text = "g'4" }
T.equal(#s.errors, 1, "a duration in free rhythm is an error")
s = score("measured")
s:add_note { text = "g'" }
T.equal(#s.errors, 1, "a missing duration in measured rhythm is an error")
s = score("measured")
s:add_voice { id = "a" }
s:add_note { text = "g'4" }
s:add_bar { type = "single", id = "bar" }
s:add_note { text = "g'4" }
s:add_voice { id = "b" }
s:add_note { text = "c'2" }
T.check(not s:finish() and s.errors[1].message:find("cuts the note"), "a bar cannot cut a note of another voice")

-- neumatic groups. notes: "name" or "name:neume"; syllables: "first last stanza";
-- returns the first error, or the group of each note.
local function neumes(notes, syllables)
  local m = score()
  for item in notes:gmatch("%S+") do
    local id, name = item:match("^(%w+):?(.*)$")
    if id == "bar" then m:add_bar { type = "minima" }
    elseif id == "voice" then m:add_voice { id = name }
    elseif id == "clef" then m:set_clef(name)
    else m:add_note { id = id, text = "g'", neume = name ~= "" and name or nil } end
  end
  for _, item in ipairs(syllables or {}) do
    local first, last, stanza = item:match("(%w+) (%w+) (%d)")
    m:add_syllable { note = first, last = last, stanza = stanza, text = T.text(1) }
  end
  if not m:finish() then return m.errors[1].message, #m.errors end
  local out = {}
  for _, voice in ipairs(m:describe().voices) do
    for _, event in ipairs(voice.events) do out[#out + 1] = event.neume or "-" end
  end
  return table.concat(out, " ")
end
T.equal(neumes("a:x b:x c:y d e:z", { "a e 1" }), "x x y - z", "named groups")
T.equal(neumes("a:x b:x c:y"), "x x y", "groups without lyrics")
T.equal(neumes("a:x clef:bass b:x", { "a b 1" }), "x - x", "a clef inside a group")
T.equal(neumes("a:x b:x c:y", { "a c 1", "a b 2", "c c 2" }), "x x y", "a syllable of another stanza begins with a group")
for _, case in ipairs {
  { "a:x b c:x", {}, "not consecutive" }, { "a:x b:y c:x", {}, "not consecutive" }, { "a:x bar b:x", {}, "not consecutive" },
  { "voice:v a:x voice:w b:x", {}, "belongs to the voice 'v', not to 'w'" },
  { "a:x b:x", { "a a 1", "b b 1" }, "another one begins at its note 'b', in stanza 1" },
  { "a:x b:x c:x", { "a c 1", "a a 2", "b c 2" }, "another one begins at its note 'b', in stanza 2" },
  { "a:x b:x", { "a a 1" }, "comes after the last note of the syllable in stanza 1" },
  { "a:x b:x c", { "b c 1" }, "another one begins" },
  { "a:x clef:bass b:x", { "a a 1", "b b 1" }, "another one begins at its note 'b', in stanza 1" }, -- a change hides nothing
} do
  local message, count = neumes(case[1], case[2])
  T.check(message:find(case[3], 1, true) and count == 1, ("%s: expected '%s', got '%s'"):format(case[1], case[3], message))
end
s = score()
s:add_shorthand { notes = "g' / a' b'", text = T.text(1) }
s:add_note { text = "g'", neume = "auto-1" }
T.check(s:finish(), "groups of the shorthand")
local names = {}
for i, event in ipairs(s:describe().voices[1].events) do names[i] = event.neume end
T.check(names[1] ~= names[2] and names[2] == names[3] and names[1] ~= names[4] and names[2] ~= names[4],
  "automatic names differ from those of the user: " .. table.concat(names, " "))
s = score("measured")
s:add_note { text = "r4", neume = "x" }
T.check(not s:finish() and s.errors[1].message:find("a rest cannot"), "a rest in a neume")

-- spacing: widening a syllable never reduces a minimum; far rods count
local function columns(widths)
  local list = {}
  for i, w in ipairs(widths) do
    list[i] = { body = i > 1 and 1.18 or 0, gap = i > 1 and 1.6 or 0, penalty = 100,
      lanes = { staff = { left = 0.59, right = 0.59, pad = 0.4 } } }
    if w > 0 then list[i].lanes[1] = { left = w / 2, right = w / 2, pad = 0.5 } end
  end
  return list
end
local starts = { staff = 4 }
local previous = 0
for w = 0.5, 12, 0.5 do
  local _, width = spacing.place(columns { 2, w, 0, 0, 3 }, 1, 5, 0, starts)
  T.check(width >= previous - 1e-9, "the minimum width is monotonic")
  previous = width
end
local xs = spacing.place(columns { 10, 0, 0, 10 }, 1, 4, 0, starts)
T.check(xs[4] - xs[1] >= 10.5 - 1e-9, "a rod between distant columns holds")
math.randomseed(7)
for _ = 1, 200 do
  local widths = {}
  for i = 1, 20 do widths[i] = math.random() < 0.3 and 0 or math.random() * 6 end
  local cols = columns(widths)
  local _, minimum = spacing.place(cols, 1, 20, 0, starts)
  local target = minimum + math.random() * 60
  local placed, _, width = spacing.justify(cols, 1, 20, target, starts)
  T.near(width, target, 1e-6, "a justified line")
  local last
  for i = 1, 20 do
    if cols[i].lanes[1] then
      if last then
        T.check(placed[i] - placed[last] >= cols[last].lanes[1].right + 0.5 + cols[i].lanes[1].left - 1e-6, "lyrics never overlap")
      end
      last = i
    end
  end
end

-- breaking: compare with an exhaustive search on short inputs. Forced breaks
-- fix one set of lines at a time; the break penalties are added by hand.
local function exhaustive(cols, options)
  local best, n = math.huge, #cols
  for mask = 0, 2 ^ (n - 1) - 1 do
    local first, cost = 1, 0
    for k = 1, n do
      if k == n or (mask >> (k - 1)) & 1 == 1 then
        local part = {}
        for j = first, k do part[#part + 1] = setmetatable({ penalty = false }, { __index = cols[j] }) end
        local line = breaking.choose(part, { target = options.target, starts = options.starts, ragged_last = k == n })
        if not line then cost = math.huge break end
        cost = cost + (math.sqrt(line.cost) + (k == n and 0 or cols[k].penalty)) ^ 2
        first = k + 1
      end
    end
    best = math.min(best, cost)
  end
  return best
end
for trial = 1, 30 do
  local widths = {}
  for i = 1, 9 do widths[i] = 1 + math.random() * 5 end
  local cols = columns(widths)
  for _, c in ipairs(cols) do c.penalty = math.random(0, 200) end
  local options = { target = 22, starts = starts, ragged_last = true }
  local lines = breaking.choose(cols, options)
  local cost = exhaustive(cols, options)
  T.near(lines.cost, cost, 1e-6 * cost, "optimal breaks, trial " .. trial)
end

-- layout: bars between notes, on every justified width
local font = smufl.from_metadata(json.encode {
  fontName = "Test", fontVersion = 1, engravingDefaults = defaults,
  glyphBBoxes = {
    noteheadBlack = { bBoxSW = { 0, -0.5 }, bBoxNE = { 1.18, 0.5 } },
    noteheadDoubleWhole = { bBoxSW = { 0, -0.62 }, bBoxNE = { 2.4, 0.62 } },
    noteheadDoubleWholeSquare = { bBoxSW = { 0, -0.76 }, bBoxNE = { 1.66, 0.79 } },
    noteheadParenthesisLeft = { bBoxSW = { 0, -0.724 }, bBoxNE = { 0.436, 0.724 } },
    noteheadParenthesisRight = { bBoxSW = { -0.144, -0.724 }, bBoxNE = { 0.292, 0.724 } },
    gClef = { bBoxSW = { 0, -2.6 }, bBoxNE = { 2.7, 4.4 } },
    gClef8vb = { bBoxSW = { 0, -3.5 }, bBoxNE = { 2.7, 4.4 } },
    gClefChange = { bBoxSW = { 0.1, -1.8 }, bBoxNE = { 1.8, 2.8 } },
    fClef = { bBoxSW = { -0.02, -2.5 }, bBoxNE = { 2.7, 1 } }, fClefChange = { bBoxSW = { -0.06, -1.6 }, bBoxNE = { 1.8, 0.7 } },
    cClef = { bBoxSW = { 0, -2 }, bBoxNE = { 2.8, 2 } }, cClefChange = { bBoxSW = { 0, -1.3 }, bBoxNE = { 2, 1.3 } },
    accidentalSharp = { bBoxSW = { 0, -1.4 }, bBoxNE = { 1, 1.4 } },
    accidentalFlat = { bBoxSW = { 0, -0.7 }, bBoxNE = { 0.9, 1.75 } },
    accidentalDoubleFlat = { bBoxSW = { 0, -0.7 }, bBoxNE = { 1.6, 1.75 } },
    accidentalNatural = { bBoxSW = { 0, -1.35 }, bBoxNE = { 0.7, 1.35 } },
    repeatDot = { bBoxSW = { 0, -0.2 }, bBoxNE = { 0.4, 0.2 } },
    breathMarkComma = { bBoxSW = { 0, 0 }, bBoxNE = { 0.6, 1 } },
  },
})
local function phrase(mark)
  local m = score()
  for i = 1, 8 do
    m:add_shorthand { notes = "g'", text = T.text(2 + i % 3) }
    if i == 4 then
      m:add_bar { id = "b", type = "minima" }
      if mark == "lyrics" then m:add_syllable { bar = "b", text = T.text(5) }
      elseif mark then m:add_mark { bar = "b", side = mark, text = T.text(5) } end
    end
  end
  m:finish()
  return m
end
for _, side in ipairs { "above", "lyrics" } do
  for _, width in ipairs { 60, 45, 27.5, 24 } do
    local systems, problem = layout.score(phrase(side), { width = width, font = font })
    if T.check(systems, "layout at width " .. width .. ": " .. tostring(problem and problem.message)) then
      local seen = 0
      for _, system in ipairs(systems) do
        local notes, bar, mark = {}, nil, nil
        for _, op in ipairs(system.ops) do
          if op.role == "note" then notes[#notes + 1] = op.center end
          if op.role == "bar" then bar = (op.x1 + op.x2) / 2 end
          if op.role == (side == "above" and "mark" or "syllable") and op.bar then
            mark = op.x + op.text.width / 2
            seen = seen + 1
            T.equal(op.y > 0, side == "above", "the side of the staff")
            T.check(op.x + op.text.width <= width + 1e-6, "the mark stays inside the margin")
          end
        end
        if mark then T.near(mark, bar, 1e-9, side .. " mark centred on its bar at width " .. width) end
        if bar then
          local left, right = -math.huge, math.huge
          for _, x in ipairs(notes) do
            if x < bar then left = math.max(left, x) else right = math.min(right, x) end
          end
          if side == "above" and right < math.huge then
            T.near(bar, (left + right) / 2, 1e-6, "bar centred between the notes at width " .. width)
          end
        end
      end
      T.equal(seen, 1, "the mark appears once at width " .. width)
    end
  end
end
-- texts on the lyric line keep inside the line even when the bar is recentred
local m = score()
m:add_note { text = "g'" }
m:add_bar { id = "b", type = "maior" }
m:add_syllable { bar = "b", text = T.text(20) }
m:add_note { text = "g'" } -- close to the bar, which would be centred too far left
m:add_shorthand { notes = "g'", text = T.text(2) }
m:finish()
for _, op in ipairs(layout.score(m, { width = 60, font = font })[1].ops) do
  if op.role == "syllable" and op.bar then T.check(op.x >= -1e-9, "a text under a bar begins inside the line") end
end
-- a wide mark on any bar stays before the right margin, on every width
for width = 24, 60, 1.5 do
  for _, system in ipairs(layout.score(phrase("above"), { width = width, font = font })) do
    for _, op in ipairs(system.ops) do
      if op.role == "mark" then T.check(op.x + op.text.width <= system.width + 1e-6, "a mark ends before the margin at width " .. width) end
    end
  end
end
-- and inside the left edge, on every line, natural or justified, still centred
-- on its bar; a mark wider than the line only gives a warning
local function marked(mark_width, side)
  local m = score()
  for i = 1, 12 do
    m:add_shorthand { notes = "g'", text = T.text(2) }
    if i % 4 == 1 then
      local bar = m:add_bar { type = "maior" }
      m:add_mark { bar = bar.id, side = side, text = T.text(mark_width) }
    end
  end
  m:finish()
  return m
end
-- a text under a bar is a syllable of the bar. music: "n" is a note, "n-" one whose
-- word goes on, "n2-" the same in stanza 2, "|" a bar and "|†", "|2†" the text under
-- it; returns the messages, or the text under each bar by stanza
do
  local function sung(music, change)
    local m = score()
    local count = 0
    for item in music:gmatch("%S+") do
      if item:sub(1, 1) == "n" then
        count = count + 1
        m:add_note { id = "n" .. count, text = "g'" }
        for stanza = 1, item:find("2") and 2 or 1 do
          m:add_syllable { note = "n" .. count, stanza = stanza, text = T.text(1, { continues = item:find(stanza == 2 and "2%-" or "^n%-") ~= nil }) }
        end
      elseif item:sub(1, 1) == "|" then
        local bar = m:add_bar { type = "minima" }
        local stanza, text = item:match("^|(%d?)(.*)$")
        if text ~= "" then
          m:add_syllable { bar = bar.id, stanza = stanza ~= "" and stanza or nil, text = T.text(1, { source = text, sign = text:match("†") or text:match("%*") }) }
        end
      else
        m:add_note { id = item, text = "g'" }
      end
    end
    if change then change(m) end
    local ok = m:finish()
    local out = {}
    if not ok then
      for i, e in ipairs(m.errors) do out[i] = e.message end
    else
      for _, event in ipairs(m:describe().voices[1].events) do
        if event.kind == "bar" then
          for stanza = 1, 3 do
            if event["stanza" .. stanza] then out[#out + 1] = stanza .. event["stanza" .. stanza].text end
          end
        end
      end
    end
    return table.concat(out, " + "), m
  end
  T.equal(sung("n | n"), "", "a bar without a text")
  T.equal(sung("n |† n"), "1†", "a text under a bar, in the first stanza")
  T.equal(sung("n2 |2* n2"), "2*", "a text under a bar, in the second stanza")
  local text, m = sung("a |† b")
  T.equal(text .. " " .. m.stanzas .. " " .. #m.marks, "1† 1 0", "the first line without lyrics")
  -- the end of a word
  T.equal(sung("n- |℣. n"), "1℣.", "another text inside a word")
  T.equal(sung("n2- |† n2"), "1†", "a word of another stanza across the bar")
  local function pad_after(music) -- before the syllable that follows the bar
    local _, m = sung(music)
    local _, _, cols = layout.score(m, { width = 100, font = font, hyphens = { T.text(3) } })
    return cols[#cols].lanes[1].pad
  end
  T.equal(pad_after("n- |℣. n"), pad_after("n |℣. n"), "the hyphen comes before the text under a bar, and not after it")
  T.check(pad_after("n- | n") > pad_after("n | n") + 1, "without a text the hyphen needs room")
  local function fails(wanted, music, change)
    local message, m = sung(music, change)
    T.check(message:find(wanted, 1, true) and #m.errors == 1, ("%s: '%s' instead of '%s'"):format(music, message, wanted))
  end
  fails("the sign '†' ends a word, but the syllable 'x-' before it in stanza 1 ends with a hyphen", "n- |† n")
  fails("the sign '*' ends a word, but the syllable 'x-' before it in stanza 1 ends with a hyphen", "n- |*ij. n")
  fails("the syllable 'x-' before it in stanza 2 ends with a hyphen", "n2- |2† n2")
  fails("the syllable 'x-' before it in stanza 1 ends with a hyphen", "n- |℣. |† n")
  fails("the syllable 'x-' before it in stanza 1 ends with a hyphen", "n- a |† n")
  local function long(stanza)
    return function(m) m:add_syllable { note = "a", last = "b", stanza = stanza, text = T.text(1) } end
  end
  fails("the syllable 'x' before it in stanza 1 goes on after the bar, to the note 'b'", "a |† b n", long(1))
  T.equal(sung("n2 a |† b n", long(2)), "1†", "a melisma of another stanza across the bar")
  T.equal(sung("a |℣. b n", long(1)), "1℣.", "another text inside a melisma")
  -- what cannot be linked
  local function add(t)
    return function(m)
      m:add_bar { id = "bar", type = "maior" }
      t.text = T.text(1)
      m:add_syllable(t)
    end
  end
  fails("points to stanza 2, but the score has 1", "n |2† n")
  -- no such sign under a note, and none inside a word
  for _, sign in ipairs { "†", "*" } do
    fails("the sign '" .. sign .. "' cannot be in the syllable of a note: it belongs to a bar; write \\syl{" .. sign .. "}{minima}", "n",
      function(m) m:add_shorthand { notes = "g'", text = T.text(1, { source = sign .. "Tecum", sign = sign }) } end)
  end
  fails("the sign '†' is inside a word in the text under the bar", "n",
    function(m) m:add_shorthand { notes = "minima", text = T.text(1, { sign = "†", divided = "†" }) } end)
  fails("points to stanza 2, but the score has 0", "a |2† b")
  fails("both note= and bar=", "n", add { note = "n1", bar = "bar" })
  fails("last= is for a syllable with note=", "n", add { last = "n1", bar = "bar" })
  fails("'0' is not a stanza number", "n", add { bar = "bar", stanza = "0" })
  fails("'n1' is a note, not a bar", "n", add { bar = "n1" })
  fails("there is no bar with the identifier 'x'", "n", add { bar = "x" })
  fails("already has a text in stanza 1", "n", function(m)
    add { bar = "bar" } (m)
    m:add_syllable { bar = "bar", stanza = 1, text = T.text(1) }
  end)
  -- the shorthand: the second argument is a bar type or notes
  local function short(t)
    return function(m)
      t.text = t.text or T.text(1, { source = "†", sign = "†" })
      m:add_shorthand(t)
    end
  end
  T.equal(sung("n", short { notes = "minima" }), "1†", "\\syl with a bar")
  T.equal(sung("n", short { notes = " dominican(2) " }), "1†", "\\syl with a bar between spaces")
  T.equal(sung("n2", function(m)
    short { notes = "maior", id = "m" } (m)
    m:add_syllable { bar = "m", stanza = 2, text = T.text(1, { source = "*", sign = "*" }) }
  end), "1† + 2*", "\\syl with a bar that has a name")
  fails("cannot read the note 'minma', and 'minma' is not a bar type", "n", short { notes = "minma" })
  fails("role= is for notes", "n", short { notes = "minima", role = "recite" })
  fails("id= in \\syl names a bar", "n", short { notes = "g'", id = "x" })
  fails("already used", "n", short { notes = "minima", id = "n1" })
  for _, name in ipairs { "single", "double", "final", "repeat-start", "repeat-end", "repeat-both", "invisible", "finalis",
    "maior", "maior-dotted", "minor", "minima", "minimis", "virgula", "dominican(1)" } do
    T.check(model.bar_type(name) == name and not pitch.parse_list(name), name .. " cannot be read as notes")
  end
  for _, name in ipairs { "g'", "a b", "fis", "r", "c4", "g/a", "<c e>", " d ", "aw", "g'w", "besw", "g aw", "rw", "aw4", "a4w" } do
    local new, message = bars.new(name, {}, "maior")
    T.check(not new and message:find("can be read as notes", 1, true), ("a bar type called '%s'"):format(name))
  end
  -- a mark is above or below the staff and has none of the signs of the lyrics
  local function mark(t)
    return function(m)
      m:add_bar { id = "bar", type = "minor" }
      t.bar = "bar"
      m:add_mark(t)
    end
  end
  for _, side in ipairs { "above", "below" } do
    fails("the sign '†' cannot be in a mark: it belongs to the lyrics, below the staff; write \\syl{†}{minor} or \\utqsyllable[bar=...]{†}",
      "n", mark { side = side, text = T.text(1, { source = "†", sign = "†" }) })
    fails("write \\syl{...}{minor}", "n", mark { side = side, text = T.text(1, { source = "*ij.", sign = "*" }) })
  end
  fails("not at 'lyrics-line(2)'; a text of the lyrics is written as \\syl{...}{minor} or \\utqsyllable[bar=...]{...}", "n", mark { side = "lyrics-line(2)", text = T.text(1) })
  fails("unknown side 'left'", "n", mark { side = "left", text = T.text(1) })
  local _, plain = sung("n", mark { text = T.text(1) })
  T.equal(#plain.errors .. " " .. plain.marks[1].side, "0 above", "the default side")

  -- one stanza has a sign and in the other a word crosses the bar: only that word
  -- has its hyphen, also at a line break
  for _, width in ipairs { 100, 22 } do
    local _, m = sung("n2 n2 n2 n2- |† n2 n2 n2")
    local lines = assert(layout.score(m, { width = width, font = font, hyphens = { T.text(0.5), T.text(0.5) } }))
    local hyphens, signs = {}, 0
    for _, system in ipairs(lines) do
      for _, op in ipairs(system.ops) do
        if op.role == "hyphen" then hyphens[#hyphens + 1] = op.stanza end
        if op.role == "syllable" and op.bar then signs = signs + 1 end
      end
    end
    T.equal(#lines > 1, width == 22, "lines at width " .. width)
    T.equal(table.concat(hyphens, " ") .. ", " .. signs, "2, 1", "hyphens beside a sign at width " .. width)
  end
end
local later_lines = 0
for _, side in ipairs { "above", "below" } do
  for width = 24, 60, 1.5 do
    for _, ragged in ipairs { true, false } do
      local warnings = 0
      local lines = layout.score(marked(20, side),
        { width = width, font = font, ragged_last = ragged, warn = function() warnings = warnings + 1 end })
      if T.check(lines, "wide marks at width " .. width) then
        for i, system in ipairs(lines) do
          local bar_at = {}
          for _, op in ipairs(system.ops) do
            if op.role == "bar" then bar_at[op.id] = (op.x1 + op.x2) / 2 end
          end
          for _, op in ipairs(system.ops) do
            if op.role == "mark" then
              if i > 1 then later_lines = later_lines + 1 end
              T.check(op.x >= -1e-6 and op.x + 20 <= system.width + 1e-6, ("a mark %s inside line %d at width %g"):format(side, i, width))
              T.near(op.x + 10, bar_at[op.bar], 1e-9, "a wide mark centred on its bar")
            end
          end
        end
      end
      T.equal(warnings, 0, "warnings for marks that fit")
    end
  end
end
T.check(later_lines > 0, "some of the wide marks are on later lines")
-- marks above share a baseline: 0.6 beyond a minima, for the deepest of the score
do
  -- entries: { bar type, { width, depth, height, side, place }..., note = }; the
  -- heights of the marks in the order of the entries, and the number of lines
  local function heights(entries, options)
    local m = model.new { mode = "free" }
    for _, entry in ipairs(entries) do
      m:add_shorthand { notes = entry.note or "g'", text = T.text(1) }
      local bar = m:add_bar { type = entry[1] }
      for i = 2, #entry do
        local mark = entry[i]
        m:add_mark {
          bar = bar.id, side = mark.side or "above", place = mark.place, affinity = mark.affinity,
          text = T.text(mark[1], { depth = mark[2], height = mark[3] or 1 }),
        }
      end
    end
    m:finish()
    local settings = { width = 200, font = font }
    for k, v in pairs(options or {}) do settings[k] = v end
    local systems, found = assert(layout.score(m, settings)), {}
    for _, system in ipairs(systems) do
      for _, op in ipairs(system.ops) do
        if op.role == "mark" then found[#found + 1] = ("%.2f"):format(op.y) end
      end
    end
    return table.concat(found, " "), #systems
  end
  -- every built-in bar, one by one and in a row
  local names = { "single", "double", "final", "repeat-start", "repeat-end", "repeat-both", "invisible", "finalis", "maior", "maior-dotted", "minor", "minima", "minimis" }
  for i = 1, 8 do names[#names + 1] = ("dominican(%d)"):format(i) end
  for _, style in ipairs { "gregorio", "compact" } do
    local row, wanted = {}, {}
    for i, name in ipairs(names) do
      T.equal(heights({ { name, { 1, 0.5 } } }, { bar_style = style }), "3.90", ("a mark above a %s, %s"):format(name, style))
      row[i], wanted[i] = { name, { 1, 0.5 } }, "3.90"
    end
    T.equal(heights(row, { bar_style = style }), table.concat(wanted, " "), "marks above every bar, " .. style)
  end
  -- the comma of this font has its top at 3: its line goes up by 0.2
  T.equal(heights { { "maior", { 1, 0.5 } }, { "virgula", { 1, 0.5 } }, { "minima", { 1, 0.5 } } }, "4.10 4.10 4.10", "marks above a comma")
  T.equal(heights { { "maior", { 1, 0.5 } }, { "virgula" }, { "minima", { 1, 0.5 } } }, "3.90 3.90", "a comma without a mark")
  -- one baseline for texts of any depth, the same on every line of the score
  T.equal(heights { { "maior", { 1, 0.5 } }, { "maior", { 1, -0.5 } }, { "minima", { 1, 1 } } }, "4.40 4.40 4.40", "marks of several depths")
  local text, count = heights({ { "maior", { 1, 0.5 } }, { "maior", { 1, -0.5 } }, { "maior", { 1, 1 } }, { "maior", { 1, 0 } } }, { width = 16 })
  T.check(count > 1 and text == "4.40 4.40 4.40 4.40", "the same height on every line: " .. text)
  -- a high note under one mark moves those of its line, and no others
  local high = { { "maior", { 1, 0.5 } }, { "maior", { 6, 0.5 }, note = "c'''" }, { "maior", { 1, 0.5 } } }
  T.equal(heights(high), "5.60 5.60 5.60", "a high note moves all the marks of the line")
  high[2][2][1] = 1
  T.equal(heights(high), "3.90 3.90 3.90", "a high note that no mark touches")
  text, count = heights({ { "maior", { 1, 0.5 } }, { "maior", { 1, 0.5 } }, { "maior", { 1, 0.5 } }, { "maior", { 6, 0.5 }, note = "c'''" } }, { width = 18 })
  T.check(count > 1 and text:find("^3.90") and text:find("5.60$"), "a high note on another line: " .. text)
  -- a second mark on a bar, or one that touches its neighbour, goes above alone
  T.equal(heights { { "maior", { 1, 0.5 }, { 1, 2 } }, { "minima", { 1, 0.5 } } }, "3.90 7.25 3.90", "a second mark on a bar")
  T.equal(heights { { "maior", { 1, 0.5, place = "staff-top" }, { 1, 0.5 } }, { "minima", { 1, 0.5 } } }, "3.10 4.95 3.90", "a second mark after a chosen place")
  T.equal(heights { { "maior", { 9, 0.5 } }, { "maior", { 9, 0.5 } }, { "maior", { 9, 0.5 } } }, "3.90 5.75 3.90", "wide marks side by side")
  -- places chosen by the user, and marks below
  T.equal(heights { { "maior", { 1, 0.5, place = "pitch(7)" } }, { "maior", { 1, 0.5, place = "staff-top" } }, { "maior", { 1, 0.5, place = "bar-tip" } }, { "maior", { 1, 0.5 } } },
    "7.00 3.10 3.10 3.90", "chosen places stay")
  T.equal(heights { { "maior", { 1, 3, place = "staff-top" } }, { "maior", { 1, 2, place = "pitch(7)" } }, { "maior", { 1, 0.5 } } }, "5.60 7.00 3.90", "a chosen place has no part in the common height")
  -- the other side of the staff is no place for a mark: the same as auto
  for _, place in ipairs { "auto", "staff-bottom" } do
    T.equal(heights { { "maior", { 6, 0.5, place = place }, note = "c'''" }, { "minima", { 1, 0.5 } } }, "5.60 5.60", "above, place=" .. place)
  end
  for _, place in ipairs { "auto", "staff-top" } do
    T.equal(heights { { "maior", { 1, 0.5, side = "below", place = place } } }, "-3.60", "below, place=" .. place)
  end
  T.equal(heights { { "maior", { 9, 0.5, place = "staff-top" } }, { "maior", { 3, 0.5 } }, { "minima", { 1, 0.5 } } }, "3.10 4.95 4.95", "a chosen place in the way")
  T.equal(heights { { "maior", { 1, 0.5, side = "below" } }, { "minima", { 1, 0.5, side = "below" } }, { "dominican(2)", { 1, 0.5, side = "below" } } }, "-3.60 -3.60 -4.10", "marks below")
  -- a bar of the user that goes higher
  bars.new("towering", { from = "-2", to = "4" }, "maior")
  T.equal(heights { { "maior", { 1, 0.5 } }, { "towering", { 1, 0.5 } }, { "minima", { 1, 0.5 } } }, "5.10 5.10 5.10", "a higher bar of the user")
end
local messages = {}
local lines = layout.score(marked(40, "above"),
  { width = 30, font = font, warn = function(_, message) messages[#messages + 1] = message end })
T.check(lines, "marks wider than the line are engraved")
T.check(#messages == 3 and messages[1]:find("40.0 staff spaces wide", 1, true), "one warning for each mark wider than the line")

-- Neumatic groups: the white between two notes, up to the accidental if there is
-- one, grows from the inside of a group to groups, syllables and words, at
-- every stretch. The syllables are narrow, so the lyrics push nothing apart.
local pool = { "g'", "a'", "bes'", "c'", "fis'", "b'", "beses'", "a" }
local stretched, compressed = 0, 0
for trial = 1, 300 do
  local m, kinds = score(), {}
  local starts_word = true
  for _ = 1, 8 do
    local list = {}
    for i = 1, trial % 3 == 0 and 1 or math.random(1, 5) do -- also scores without groups
      local notes = {}
      for j = 1, math.random(1, 4) do
        notes[j] = pool[math.random(#pool)]
        kinds[#kinds + 1] = j > 1 and 1 or i > 1 and 2 or starts_word and 4 or 3
      end
      list[i] = table.concat(notes, " ")
    end
    starts_word = math.random() < 0.5
    m:add_shorthand { notes = table.concat(list, " / "), text = T.text(0.8, { continues = not starts_word }) }
  end
  m:finish()
  -- From 26 spaces on: in narrower lines even a short group may have to be cut.
  local width = 26 + math.random() * 50
  local lines, why = layout.score(m, { width = width, font = font, hyphens = { T.text(0.5) }, ragged_last = trial % 2 == 0 })
  if T.check(lines, "groups at width " .. width .. ": " .. tostring(why and why.message)) then
    local count = 0
    for i, system in ipairs(lines) do
      if system.stretch > 1.5 then stretched = stretched + 1 elseif system.stretch < 0.7 then compressed = compressed + 1 end
      local widest, narrowest = { 0, 0, 0, 0 }, { math.huge, math.huge, math.huge, math.huge }
      local edge, sign
      for _, op in ipairs(system.ops) do
        if op.role == "accidental" then sign = op.x end
        if op.role == "note" then
          count = count + 1
          local kind = kinds[count]
          if edge then
            local white = (sign or op.x) - edge
            widest[kind], narrowest[kind] = math.max(widest[kind], white), math.min(narrowest[kind], white)
          elseif i > 1 then -- every group fits on a line here
            T.check(kind > 1, ("a line cuts a group at width %.1f"):format(width))
          end
          edge, sign = op.x + 1.18, nil
        end
      end
      local reach = 0
      for kind = 1, 4 do
        if widest[kind] > 0 then
          T.check(narrowest[kind] > reach + 0.1, ("trial %d, line %d, stretch %.2f: distance of kind %d is %.2f after %.2f")
            :format(trial, i, system.stretch, kind, narrowest[kind], reach))
          reach = widest[kind]
        end
      end
    end
    T.equal(count, #kinds, "notes in the groups")
  end
end
T.check(stretched > 20 and compressed > 20, ("loose and tight lines: %d and %d"):format(stretched, compressed))
-- a break between groups costs more than one between syllables
do
  local m = score()
  m:add_shorthand { notes = "g' a' / g' a'", text = T.text(0.8, { continues = true }) }
  m:add_shorthand { notes = "g'", text = T.text(0.8) }
  m:add_shorthand { notes = "g'", text = T.text(0.8) }
  m:finish()
  local _, _, list = layout.score(m, { width = 60, font = font, hyphens = { T.text(0.5) } })
  T.check(list[1].penalty > list[2].penalty and list[2].penalty > list[4].penalty and list[4].penalty > list[5].penalty,
    "cost of a break inside a group, between groups, syllables and words")
end
-- a long group is cut before the line above it gets very loose, but a line that
-- is only loose is kept
do
  local function first_line(width)
    local m = score()
    m:add_shorthand { notes = "d' f' g'", text = T.text(1.5, { continues = true }) }
    m:add_shorthand { notes = "a'", text = T.text(1, { continues = true }) }
    m:add_shorthand { notes = "a' c'' a' g' a' f' g' e' d' f' g' a' g' f' e' d'", text = T.text(0.8) }
    m:finish()
    local lines = layout.score(m, { width = width, font = font, hyphens = { T.text(0.5) } })
    local notes = 0
    for _, op in ipairs(lines[1].ops) do if op.role == "note" then notes = notes + 1 end end
    return notes, lines[1].stretch
  end
  local notes, stretch = first_line(35)
  T.check(notes > 4 and stretch < 2, ("a long group is cut: %d notes, stretch %.2f"):format(notes, stretch))
  notes, stretch = first_line(31)
  T.check(notes == 4 and stretch > 3, ("a long group is kept: %d notes, stretch %.2f"):format(notes, stretch))
end
-- The white between the accidental of a note alone and its head: 0.2, or 0.1 from the
-- ledger lines of the note (0.4 long) if one of them is at the height of the sign.
local function sign_white(name, y)
  local box = font:box(name)
  for line = 3, math.floor(math.abs(y)) do
    local at = y > 0 and line or -line
    if y + box.top > at - 0.1 and y + box.bottom < at + 0.1 then return 0.5 end
  end
  return 0.2
end

-- without groups too, the distances go from ink to ink
do
  local m = score()
  m:add_shorthand { notes = "g' bes'", text = T.text(0.8) }
  m:add_shorthand { notes = "bes'", text = T.text(0.8) }
  m:finish()
  local xs = {}
  for _, op in ipairs(layout.score(m, { width = 60, font = font })[1].ops) do
    if op.role == "note" then xs[#xs + 1] = op.x end
  end
  T.near(xs[2] - xs[1], 1.18 + 0.35 + 0.9 + 0.2, 1e-9, "one syllable, with an accidental")
  T.near(xs[3] - xs[2], 1.18 + 3.3 + 0.9 + 0.2, 1e-9, "two words, with an accidental")
end

-- slurs: the curve alone, in random contours. The heads and accidentals are
-- steps, as smufl.lua gives them; the distances are sampled along both edges.
local function edge(e, t)
  local a, b, c, d = (1 - t) ^ 3, 3 * (1 - t) ^ 2 * t, 3 * (1 - t) * t ^ 2, t ^ 3
  return a * e[1] + b * e[3] + c * e[5] + d * e[7], a * e[2] + b * e[4] + c * e[6] + d * e[8]
end
local function outside(o, x, y) -- distance from a point to an obstacle, which goes down for ever
  local dx, dy = math.max(o.x1 - x, x - o.x2, 0), math.max(y - o.top, 0)
  return math.sqrt(dx * dx + dy * dy)
end
local head_steps = { { 0, 0.21, 0.3 }, { 0.21, 1.18, 0.5 } }
local sign_steps = { { { 0, 0.25, 1.75 }, { 0.25, 0.9, 0.65 } }, { { 0, 0.15, 0.55 }, { 0.15, 0.85, 1.4 }, { 0.85, 1, 0.9 } } }
local staff_lines = { -2, -1, 0, 1, 2 }
-- notes: { { y, sign = 1 or 2 }, ... }; gap: white between two notes
local function contour(notes, gap, thin, thick)
  local obstacles, x = {}, 0
  local function add(steps, at, y)
    for _, s in ipairs(steps) do obstacles[#obstacles + 1] = { x1 = at + s[1], x2 = at + s[2], top = y + s[3] } end
  end
  for i, note in ipairs(notes) do
    if note.sign and i > 1 then
      add(sign_steps[note.sign], x, note.y)
      x = x + (note.sign == 1 and 0.9 or 1) + 0.2
    end
    add(head_steps, x, note.y)
    note.top = note.y + 0.5
    if math.abs(note.y) >= 3 then
      local line = (note.y > 0 and math.floor(note.y) or -3) + 0.08
      obstacles[#obstacles + 1] = { x1 = x - 0.4, x2 = x + 1.58, top = line }
      note.top = math.max(note.top, line)
    end
    note.x = x + 0.59
    x = x + 1.18 + gap
  end
  local a, b = notes[1], notes[#notes]
  return slur.fit({ x = a.x, top = a.top, cut = notes.cut_left }, { x = b.x, top = b.top, cut = notes.cut_right }, obstacles,
    { endpoint = thin, midpoint = thick, lines = staff_lines }), obstacles
end
local closest, on_line = math.huge, 0
for trial = 1, 300 do
  local notes, y = {}, math.random(-8, 8) / 2
  local wide = trial % 5 == 0 -- wide leaps
  for i = 1, trial % 3 == 0 and 2 or math.random(2, 18) do
    y = math.max(-5, math.min(5, y + math.random(wide and -8 or -3, wide and 8 or 3) / 2))
    notes[i] = { y = y, sign = math.random() < 0.15 and math.random(2) or nil }
  end
  local thin, thick = trial % 2 == 0 and 0.1 or 0.05, trial % 2 == 0 and 0.22 or 0.21
  local curve, obstacles = contour(notes, trial % 4 == 0 and math.random() * 3 or trial % 4 == 1 and 0.35 or 0.7, thin, thick)
  local o, n = curve.outer, curve.inner
  local label = "slur " .. trial
  local first, last = notes[1], notes[#notes]
  T.near((o[1] + n[1]) / 2, first.x, 1e-9, label .. ": it starts over the first head")
  T.near((o[7] + n[7]) / 2, last.x, 1e-9, label .. ": it ends over the last head")
  local low, high = (o[2] + n[2]) / 2 - first.top, (o[8] + n[8]) / 2 - last.top
  local limit = 0.3 + 0.8 + 0.4 * math.abs(first.top - last.top) + 0.28
  T.check(low >= 0.15 - 1e-9 and high >= 0.15 - 1e-9 and low <= limit and high <= limit,
    ("%s: its ends are %.2f and %.2f above the heads"):format(label, low, high))
  for _, end_y in ipairs { (o[2] + n[2]) / 2, (o[8] + n[8]) / 2 } do
    for _, line in ipairs(staff_lines) do T.check(math.abs(end_y - line) >= 0.28 - 1e-6, label .. ": an end on a staff line") end
  end
  T.near(math.sqrt((o[1] - n[1]) ^ 2 + (o[2] - n[2]) ^ 2), thin, 1e-9, label .. ": thickness at the start")
  T.near(math.sqrt((o[7] - n[7]) ^ 2 + (o[8] - n[8]) ^ 2), thin, 1e-9, label .. ": thickness at the end")
  local ox, oy = edge(o, 0.5)
  local ix, iy = edge(n, 0.5)
  T.near(math.sqrt((ox - ix) ^ 2 + (oy - iy) ^ 2), thick, 1e-9, label .. ": thickness in the middle")
  local least, top, bottom, thinnest, thickest = math.huge, -math.huge, math.huge, math.huge, 0
  local before, before_slope
  for i = 0, 60 do
    local t = i / 60
    local x1, y1 = edge(o, t)
    local x2, y2 = edge(n, t)
    top, bottom = math.max(top, y1, y2), math.min(bottom, y1, y2)
    local thickness = math.sqrt((x1 - x2) ^ 2 + (y1 - y2) ^ 2)
    thinnest, thickest = math.min(thinnest, thickness), math.max(thickest, thickness)
    for _, item in ipairs(obstacles) do least = math.min(least, outside(item, x1, y1), outside(item, x2, y2)) end
    local x, y = (x1 + x2) / 2, (y1 + y2) / 2
    if before then
      T.check(x > before[1], label .. ": it goes back")
      local slope = (y - before[2]) / (x - before[1])
      if before_slope then T.check(slope <= before_slope + 1e-6, label .. ": it is not one arch") end
      before_slope = slope
    end
    before = { x, y }
  end
  closest = math.min(closest, least)
  T.check(least > 0.1, ("%s: %.3f from a head, an accidental or a ledger line"):format(label, least))
  T.near(curve.top, top, 0.02, label .. ": its top")
  T.near(curve.bottom, bottom, 1e-9, label .. ": its bottom")
  T.check(thinnest > 0.55 * thin and thickest < 1.4 * thick, ("%s: thickness from %.3f to %.3f"):format(label, thinnest, thickest))
  if curve.top < 2.3 then
    for _, line in ipairs(staff_lines) do
      if math.abs(curve.top - thick / 2 - line) < 0.15 then on_line = on_line + 1 end
    end
  end
  -- the ink between two places
  local x1 = curve.x1 - 0.5 + math.random() * (curve.x2 - curve.x1)
  local x2 = x1 + math.random() * 3
  local high_part, low_part = slur.extent(curve, x1, x2)
  local real_high, real_low = -math.huge, math.huge
  for i = 0, 100 do
    for _, e in ipairs { o, n } do
      local x, y = edge(e, i / 100)
      if x >= x1 and x <= x2 then real_high, real_low = math.max(real_high, y), math.min(real_low, y) end
    end
  end
  if real_high > -math.huge then
    T.check(high_part and high_part >= real_high - 1e-6 and low_part <= real_low + 1e-6, label .. ": the ink between two places")
    local high_below, low_below = slur.extent(slur.mirror(curve), x1, x2)
    T.check(high_below and high_below >= -real_low - 1e-6 and low_below <= -real_high + 1e-6,
      label .. ": the ink between two places, upside down")
  end
end
T.check(on_line < 6, "slurs with the top on a staff line: " .. on_line)
T.check(closest < 0.3, "the slurs stay near the notes")
-- flat over long groups, and a higher slur is not needed
do
  local notes = {}
  for i = 1, 16 do notes[i] = { y = i % 2 / 2 } end
  local curve = contour(notes, 0.7, 0.1, 0.22)
  T.check(curve.top < 3, ("a long slur stays flat: %.2f"):format(curve.top))
  local pair = contour({ { y = -0.5 }, { y = -0.5 } }, 0.7, 0.1, 0.22)
  T.check(pair.top - 0 < 1.1 and pair.top > 0.4, ("a short slur is an arch: %.2f"):format(pair.top))
end
T.check(not slur.extent({ x1 = 1, x2 = 2 }, 3, 4), "no ink beside a slur")

-- slurs of a score: which groups have one, and the parts at a line break
local function slurred(build, width, style)
  local m = score()
  build(m)
  T.check(m:finish(), "a score with slurs")
  local lines, why = layout.score(m, { width = width, font = font, neume_style = style, hyphens = { T.text(0.5) } })
  T.check(lines, tostring(why and why.message))
  local slurs, xs = {}, {}
  for i, system in ipairs(lines) do
    slurs[i] = {}
    for _, op in ipairs(system.ops) do
      if op.role == "slur" then
        slurs[i][#slurs[i] + 1] = (op.cut_left and "<" or "") .. op.note .. "-" .. op.last .. (op.cut_right and ">" or "")
        T.check(system.top >= op.top and system.bottom <= op.bottom, "the height of the system includes the slurs")
      elseif op.role == "note" then xs[#xs + 1] = op.x end
    end
    slurs[i] = table.concat(slurs[i], " ")
  end
  return slurs, xs, lines
end
local function mixed(m)
  m:add_shorthand { notes = "g' a' / b' / a' g' f'", text = T.text(1) } -- auto-3 and later
  m:add_shorthand { notes = "g'", text = T.text(1) }
  m:add_shorthand { notes = "g' b'", text = T.text(1) }
  m:add_shorthand { notes = "a' a'", role = "recite", text = T.text(1) }
  m:add_note { id = "p", text = "g'", neume = "x" }
  m:add_note { id = "q", text = "a'", neume = "x" }
  m:add_note { id = "r", text = "a'" }
  m:add_note { id = "s", text = "a'" }
end
do
  local slurs, xs = slurred(mixed, 90)
  local plain, plain_xs = slurred(mixed, 90, "spacing")
  T.equal(slurs[1], "auto-3-auto-4 auto-6-auto-8 auto-10-auto-11 p-q", "groups with a slur")
  T.equal(plain[1], "", "no slurs with spacing only")
  T.equal(table.concat(xs, " "), table.concat(plain_xs, " "), "the slurs do not move the notes")
end
do -- a group over several lines
  local function long(m)
    for i = 1, 20 do m:add_note { id = "n" .. i, text = i % 3 == 0 and "c''" or "g'", neume = "x" } end
  end
  local slurs, _, lines = slurred(long, 16)
  T.check(#slurs > 2, "the group takes three lines")
  for i, text in ipairs(slurs) do
    T.check(text:match("^(<?)") == (i > 1 and "<" or "") and (text:match("(>?)$") == (i < #slurs and ">" or "")) and not text:find(" "),
      ("line %d of a cut group: %s"):format(i, text))
    for _, op in ipairs(lines[i].ops) do
      if op.role == "slur" then
        if op.cut_right then T.near((op.outer[7] + op.inner[7]) / 2, 16, 1e-9, "a cut slur goes to the end of the line") end
        if op.cut_left then T.near((op.outer[1] + op.inner[1]) / 2, 0.5 + 2.7 + 0.8, 1e-9, "a cut slur begins after the clef") end
      end
    end
  end
  -- a bar inside a syllable is not covered
  slurs = slurred(function(m)
    for i = 1, 3 do m:add_note { id = "a" .. i, text = "g'" } end
    m:add_bar { type = "minima" }
    m:add_note { id = "b1", text = "g'" }
    m:add_syllable { note = "a1", last = "b1", text = T.text(1) }
  end, 60)
  T.equal(slurs[1], "a1-a3", "a slur stops at a bar")
end
-- phrasing slurs: which melismas have one, their kind and side
local function phrased(build, options)
  local m = score()
  build(m)
  T.check(m:finish(), "a score with phrasing slurs: " .. tostring(m.errors[1] and m.errors[1].message))
  local settings = { width = 90, font = font, hyphens = { T.text(0.5), T.text(0.5) } }
  for k, v in pairs(options or {}) do settings[k] = v end
  local lines, why = layout.score(m, settings)
  T.check(lines, tostring(why and why.message))
  local found = {}
  for i, system in ipairs(lines) do
    found[i] = {}
    for _, op in ipairs(system.ops) do
      if op.role == "phrasing-slur" then
        found[i][#found[i] + 1] = ("%s%s-%s%s %s"):format(op.cut_left and "<" or "", op.note, op.last, op.cut_right and ">" or "",
          op.below and "below" or "above")
      end
    end
    found[i] = table.concat(found[i], ", ")
  end
  return found, lines
end
local function notes_of(text, first) -- { id = first .. number, neume = letter } for each letter; "|" is a bar
  return function(m)
    local count = 0
    for letter in text:gmatch("%S") do
      if letter == "|" then
        m:add_bar { type = "minor" }
      else
        count = count + 1
        m:add_note { id = first .. count, text = count % 2 == 0 and "a'" or "g'", neume = letter ~= "-" and letter or nil }
      end
    end
    m:add_syllable { note = first .. 1, last = first .. count, text = T.text(1) }
  end
end
for _, case in ipairs {
  { "x x y y", {}, "" }, { "x x y y z", {}, "n1-n5 below" }, { "x y z", {}, "n1-n3 below" }, { "x", {}, "" },
  { "- - -", {}, "" }, { "- - | - | -", {}, "" }, { "x x | y y | z", {}, "n1-n5 below" }, { "x x | y", {}, "" },
  { "x x - y", {}, "n1-n4 below" }, { "x x y y", { melisma_groups = 2 }, "n1-n4 below" }, { "x y z", { melisma_groups = 4 }, "" },
  { "w x y z", { melisma_groups = 4 }, "n1-n4 below" }, { "x x y z", { melisma_slur = "none" }, "" },
  { "x x y z", { melisma_slur = "above" }, "n1-n4 above" }, { "x x y z", { neume_style = "spacing" }, "" },
} do
  local found, lines = phrased(notes_of(case[1], "n"), case[2])
  T.equal(found[1], case[3], "phrasing slur over " .. case[1])
  for _, op in ipairs(lines[1].ops) do
    if op.role == "slur" then
      T.equal(op.below or false, case[2].melisma_slur == "above", "the slurs of the groups are on the other side: " .. case[1])
    end
  end
end
-- a syllable of any stanza ends the melisma; notes without lyrics have none
T.equal(phrased(function(m)
  for i, name in ipairs { "p", "q", "r", "s", "t", "u" } do m:add_note { id = "n" .. i, text = "g'", neume = name } end
  m:add_syllable { note = "n1", last = "n6", text = T.text(1) }
  m:add_syllable { note = "n1", last = "n2", stanza = 2, text = T.text(1) }
  m:add_syllable { note = "n3", last = "n6", stanza = 2, text = T.text(1) }
end)[1], "n3-n6 below", "the melismas of two stanzas")
T.equal(phrased(function(m)
  for i, name in ipairs { "p", "q", "r", "s" } do m:add_note { id = "n" .. i, text = "g'", neume = name } end
end)[1], "", "groups without lyrics")

-- random melismas: both kinds of slur against everything near them
local function pieces(op) -- boxes of an object
  if op.op == "glyph" then
    local box = font:box(op.name)
    return { x1 = op.x + box.left, x2 = op.x + box.right, y1 = op.y + box.bottom, y2 = op.y + box.top }
  elseif op.op == "text" then
    return { x1 = op.x, x2 = op.x + op.text.width, y1 = op.y - op.text.depth, y2 = op.y + op.text.height }
  end
  return op
end
local function sample(curve)
  local points = {}
  for _, e in ipairs { curve.outer, curve.inner } do
    for i = 0, 60 do points[#points + 1] = { edge(e, i / 60) } end
  end
  return points
end
local deep_cases, shallow_cases = 0, 0
local phrases, parts, moved_lyrics = 0, 0, 0
for trial = 1, 150 do
  local seed = {}
  local low = trial % 3 == 0 and -8 or trial % 3 == 1 and -4 or -1
  local y = math.random(low, 5)
  for i = 1, math.random(4, 22) do
    y = math.max(low, math.min(9, y + math.random(-3, 3) * (trial % 5 == 0 and 3 or 1)))
    seed[i] = {
      step = y + (trial % 4 == 3 and 9 or 0), sign = math.random() < 0.1, recite = math.random() < 0.06,
      neume = (i == 1 or math.random() < 0.45) and "new" or "same", bar = i > 1 and math.random() < 0.08,
    }
  end
  local function build(m)
    m:add_shorthand { notes = "g'", text = T.text(2) }
    local group, count = 0, 0
    for i, n in ipairs(seed) do
      if n.neume == "new" or n.bar then group = group + 1 end
      if n.bar then
        local bar = m:add_bar { type = ({ "maior", "minima", "finalis", "virgula" })[i % 4 + 1] }
        m:add_mark { bar = bar.id, side = i % 2 == 0 and "below" or "above", text = T.text(3) }
      end
      local letter = ("c d e f g a b"):gsub(" ", ""):sub(n.step % 7 + 1, n.step % 7 + 1)
      local octave = n.step // 7 + 1 -- 0 is c'
      m:add_note {
        id = "n" .. i, role = n.recite and "recite" or nil, neume = "g" .. group,
        text = letter .. (n.sign and "is" or "") .. (octave > 0 and ("'"):rep(octave) or (","):rep(-octave)),
      }
      count = i
    end
    m:add_syllable { note = "n1", last = "n" .. count, text = T.text(2, { continues = true }) }
    m:add_syllable { note = "n1", last = "n" .. count, stanza = 2, text = T.text(1) }
    m:add_shorthand { notes = "g' a'", text = T.text(2) }
  end
  local width = trial % 2 == 0 and 24 or 300
  local _, plain = phrased(build, { width = width, melisma_slur = "none" })
  for _, side in ipairs { "below", "above" } do
    local _, lines = phrased(build, { width = width, melisma_slur = side })
    local label = ("melisma %d, %s"):format(trial, side)
    T.equal(#lines, #plain, label .. ": lines")
    local on_lines, cut_before = 0, nil
    for i, system in ipairs(lines) do
      local phrase, others, curves, lyrics = nil, {}, {}, {}
      for j, op in ipairs(system.ops) do
        if op.role == "phrasing-slur" then
          T.check(not phrase, label .. ": two phrasing slurs on one line")
          phrase = op
        elseif op.role == "slur" then curves[#curves + 1] = op
        elseif op.role ~= "staff" then
          others[#others + 1] = op
          if op.role == "syllable" or op.role == "hyphen" then
            lyrics[op.stanza] = lyrics[op.stanza] or op.y
            T.equal(op.y, lyrics[op.stanza], label .. ": one baseline for each stanza")
          end
        end
      end
      local place = 0 -- the slurs never move anything sideways
      for _, op in ipairs(plain[i].ops) do
        if op.role == "note" or op.role == "syllable" or op.role == "mark" or op.role == "bar" then
          place = place + (op.x or op.x1)
        end
      end
      for _, op in ipairs(others) do
        if op.role == "note" or op.role == "syllable" or op.role == "mark" or op.role == "bar" then
          place = place - (op.x or op.x1)
        end
      end
      T.near(place, 0, 1e-6, label .. ": horizontal places")
      if phrase then
        phrases, on_lines = phrases + (phrase.cut_left and 0 or 1), on_lines + 1
        parts = parts + (phrase.cut_left and 1 or 0)
        T.equal(phrase.cut_left or false, cut_before or false, label .. ": the parts follow each other")
        cut_before = phrase.cut_right
        T.equal(phrase.below or false, side == "below", label .. ": side")
        T.check(system.top >= phrase.top and system.bottom <= phrase.bottom, label .. ": the system includes its phrasing slur")
        if phrase.cut_right then T.near((phrase.outer[7] + phrase.inner[7]) / 2, width, 1e-9, label .. ": to the end of the line") end
        if phrase.cut_left then T.near((phrase.outer[1] + phrase.inner[1]) / 2, 0.5 + 2.7 + 0.8, 1e-9, label .. ": after the clef") end
        local points = sample(phrase)
        for _, op in ipairs(others) do
          local box, least = pieces(op), math.huge
          for _, p in ipairs(points) do
            least = math.min(least, math.sqrt(math.max(box.x1 - p[1], p[1] - box.x2, 0) ^ 2 + math.max(box.y1 - p[2], p[2] - box.y2, 0) ^ 2))
          end
          T.check(least > 0.1, ("%s: %.3f from %s %s"):format(label, least, op.role, op.name or op.id or ""))
        end
        for _, curve in ipairs(curves) do
          T.check(curve.below ~= phrase.below, label .. ": both kinds on one side")
          local least = math.huge
          for _, q in ipairs(sample(curve)) do
            for _, p in ipairs(points) do least = math.min(least, (p[1] - q[1]) ^ 2 + (p[2] - q[2]) ^ 2) end
          end
          T.check(least > 0.3 ^ 2, ("%s: %.3f from the slur of a group"):format(label, math.sqrt(least)))
        end
        -- shallow: not much further than its furthest note, bar or ledger line.
        -- A single arch can be deep after a wide leap or next to a bar, so only
        -- the share of deep slurs is limited, below.
        local furthest = 0
        for _, op in ipairs(others) do
          if op.role == "note" or op.role == "bar" or op.role == "accidental" then
            local box = pieces(op)
            if box.x2 > phrase.x1 and box.x1 < phrase.x2 then
              furthest = math.max(furthest, side == "below" and -box.y1 or box.y2)
            end
          end
        end
        -- a high bar next to low notes makes a slur above them higher
        local belly = (side == "below" and -phrase.bottom or phrase.top) - furthest
        shallow_cases = shallow_cases + 1
        if belly > (side == "below" and 2.5 or 4.5) then deep_cases = deep_cases + 1 end
      end
      -- the lyrics move down just enough for the slurs
      local lowest, slurs = -2, math.huge
      for _, op in ipairs(others) do
        if op.role == "note" or op.role == "bar" or op.role == "accidental" or op.role == "clef" or op.role == "mark" then
          lowest = math.min(lowest, pieces(op).y1)
        end
      end
      for _, op in ipairs(curves) do slurs = math.min(slurs, op.bottom) end
      if phrase then slurs = math.min(slurs, phrase.bottom) end
      if lyrics[1] then
        T.near(lyrics[1], math.min(lowest - 0.7, slurs - 0.4) - 1.5, 1e-6, label .. ": the first baseline")
        if slurs - 0.4 < lowest - 0.7 then moved_lyrics = moved_lyrics + 1 end
      end
      if lyrics[2] then T.near(lyrics[2], lyrics[1] - 0.5 - 0.25 - 1.5, 1e-6, label .. ": the second baseline") end
    end
    T.check(not cut_before, label .. ": the last part is missing")
  end
end
T.check(deep_cases <= 0.05 * shallow_cases, ("%d of %d phrasing slurs are deep"):format(deep_cases, shallow_cases))
T.check(phrases > 100 and parts > 100 and moved_lyrics > 20,
  ("too few cases: %d slurs, %d later parts, %d lines with lower lyrics"):format(phrases, parts, moved_lyrics))
-- calm: over quiet notes the slur stays shallow, whatever its width
for _, count in ipairs { 2, 6, 15, 30 } do
  local _, lines = phrased(function(m)
    m:add_shorthand { notes = "g'" .. (" a' / g'"):rep(count), text = T.text(1) }
  end, { width = 400 })
  for _, op in ipairs(lines[1].ops) do
    if op.role == "phrasing-slur" then
      T.check(op.bottom > -1.5 - 2.4 and op.bottom < -1.5 - 1, ("%d groups: the slur goes down to %.2f"):format(count + 1, op.bottom))
    end
  end
end
-- a mark below clears the phrasing slur; one with a chosen place warns
do
  local function marked_phrase(place, slur_side)
    local warnings, mark, phrase = {}, nil, nil
    local _, lines = phrased(function(m)
      for i = 1, 3 do m:add_note { id = "n" .. i, text = "d'", neume = "x" .. i } end
      m:add_bar { id = "b", type = "maior" }
      m:add_mark { bar = "b", side = "below", place = place, text = T.text(4) }
      for i = 4, 6 do m:add_note { id = "n" .. i, text = "d'", neume = "x" .. i } end
      m:add_syllable { note = "n1", last = "n6", text = T.text(1) }
    end, { melisma_slur = slur_side, warn = function(_, text) warnings[#warnings + 1] = text end })
    for _, op in ipairs(lines[1].ops) do
      if op.role == "mark" then mark = op elseif op.role == "phrasing-slur" then phrase = op end
    end
    return mark, phrase, table.concat(warnings, " ")
  end
  local mark, phrase, warnings = marked_phrase()
  local _, low = slur.extent(phrase, mark.x, mark.x + 4)
  T.near(mark.y + 1.5, low - 0.6, 1e-9, "the mark clears the phrasing slur")
  T.equal(warnings, "", "no warning for a mark that moves")
  _, _, warnings = marked_phrase("pitch(-5)")
  T.check(warnings:find("touches a phrasing slur"), "a mark in the way of a phrasing slur: " .. warnings)
  _, _, warnings = marked_phrase("pitch(-5)", "above")
  T.equal(warnings, "", "the phrasing slur is above")
end
-- a mark wider than the bend of a deep slur clears its lowest point, which is
-- measured on the curve itself
do
  local _, lines = phrased(function(m)
    m:add_shorthand { notes = "g'", text = T.text(1) }
    m:add_note { id = "n1", text = "g'", neume = "x" }
    m:add_bar { id = "b", type = "maior" }
    m:add_mark { bar = "b", side = "below", text = T.text(12) }
    m:add_note { id = "n2", text = "c'", neume = "y" }
    m:add_note { id = "n3", text = "g'", neume = "z" }
    m:add_syllable { note = "n1", last = "n3", text = T.text(1) }
    m:add_shorthand { notes = "g'", text = T.text(1) }
  end)
  local mark, phrase
  for _, op in ipairs(lines[1].ops) do
    if op.role == "mark" then mark = op elseif op.role == "phrasing-slur" then phrase = op end
  end
  local lowest, side_ends = math.huge, -math.huge
  for i = 0, 1000 do
    local x, y = edge(phrase.outer, i / 1000)
    if x > mark.x and x < mark.x + 12 then
      lowest, side_ends = math.min(lowest, y), math.max(side_ends, y)
    end
  end
  T.check(side_ends - lowest > 1, "the slur bends over the mark")
  T.near(lowest - (mark.y + 1.5), 0.6, 1e-3, "the mark clears the lowest point of the slur")
end
-- the long middle of the slur stays off the staff lines
for _, side in ipairs { "below", "above" } do
  local count, close = 0, 0
  for _ = 1, 200 do
    local _, lines = phrased(function(m)
      local step, group, total = math.random(2, 8), 1, math.random(4, 20)
      for i = 1, total do
        step = math.max(0, math.min(10, step + math.random(-2, 2)))
        if math.random() < 0.4 then group = group + 1 end
        local letter = ("cdefgab"):sub(step % 7 + 1, step % 7 + 1)
        m:add_note { id = "n" .. i, text = letter .. ("'"):rep(step // 7 + 1), neume = "g" .. group }
      end
      m:add_syllable { note = "n1", last = "n" .. total, text = T.text(2) }
    end, { width = 300, melisma_slur = side })
    for _, op in ipairs(lines[1].ops) do
      if op.role == "phrasing-slur" then
        count = count + 1
        local middle = side == "below" and op.bottom + 0.11 or op.top - 0.11
        for _, line in ipairs(staff_lines) do
          if math.abs(middle - line) < 0.28 then close = close + 1 end
        end
      end
    end
  end
  T.check(count > 100 and close <= 0.02 * count, ("%s: %d of %d phrasing slurs run along a staff line"):format(side, close, count))
end
-- without lyrics, the height of the system still includes a slur below
do
  local _, lines = phrased(function(m)
    for i, text in ipairs { "c'", "a", "c'" } do m:add_note { id = "n" .. i, text = text, neume = "x" } end
  end, { melisma_slur = "above" })
  local lowest = math.huge
  for _, op in ipairs(lines[1].ops) do
    if op.role == "slur" then
      for i = 0, 1000 do lowest = math.min(lowest, (select(2, edge(op.outer, i / 1000)))) end
    end
  end
  T.check(lowest < -4.6, "the slur is the lowest object")
  T.near(lines[1].bottom, lowest, 1e-3, "the height of a system without lyrics includes the slur below")
end

-- a mark clears the slurs it would touch, but only the part under it
do
  local function marked_slur(notes, style)
    local m = score()
    m:add_shorthand { notes = "g'", text = T.text(1) }
    local bar = m:add_bar { type = "maior" }
    m:add_mark { bar = bar.id, side = "above", text = T.text(7) }
    m:add_shorthand { notes = notes, text = T.text(1) }
    m:finish()
    local mark, curve
    for _, op in ipairs(layout.score(m, { width = 60, font = font, neume_style = style })[1].ops) do
      if op.role == "mark" then mark = op elseif op.role == "slur" then curve = op end
    end
    return mark, curve
  end
  local mark, curve = marked_slur("e'' f'' e''")
  T.check(mark.x + 7 > curve.x1, "the mark is above a part of the slur")
  T.near(mark.y - 0.5, slur.extent(curve, mark.x, mark.x + 7) + 0.6, 1e-9, "the mark clears the slur")
  T.check(mark.y > marked_slur("e'' f'' e''", "spacing").y, "the slur moves the mark")
end

-- staff-top and staff-bottom: beyond the staff and the mark's own bar, whatever
-- its type, and blind to everything else
bars.new("tall", { from = -4, to = 4 }, "maior")
for _, style in ipairs { "gregorio", "compact" } do
  for _, case in ipairs {
    { "virgula", 3 }, { "minimis", style == "compact" and 2.25 or 2.75 }, { "minima", 2.8 }, { "minor", 2 }, { "maior", 2 },
    { "finalis", 2 }, { "dominican(7)", 2.5 }, { "dominican(1)", 2 }, { "dominican(2)", 2, -2.5 }, { "tall", 4, -4 },
  } do
    for _, side in ipairs { "above", "below" } do
      local m, warnings = score(), 0
      m:add_shorthand { notes = "g'", text = T.text(1) }
      m:add_shorthand { notes = "g'", text = T.text(1) }
      local bar = m:add_bar { type = case[1] }
      m:add_mark { bar = bar.id, side = side, place = side == "above" and "staff-top" or "staff-bottom", text = T.text(1) }
      m:add_shorthand { notes = "g'", text = T.text(1) }
      m:finish()
      local systems = layout.score(m, { width = 60, font = font, bar_style = style, warn = function() warnings = warnings + 1 end })
      local label = ("%s, %s, mark %s the staff"):format(case[1], style, side)
      T.equal(warnings, 0, label .. ": warnings")
      for _, op in ipairs(systems[1].ops) do
        if op.role == "mark" and side == "above" then
          T.near(op.y - 0.5, case[2] + 0.6, 1e-9, label)
        elseif op.role == "mark" then
          T.near(op.y + 1.5, (case[3] or -2) - 0.6, 1e-9, label)
        end
      end
    end
  end
end

-- the signature is on every line and takes its room from the music
local function keyed(key, width)
  local m = score()
  m:set_key(key)
  for _ = 1, 12 do m:add_shorthand { notes = key > 0 and "fis'" or "g'", text = T.text(1) } end
  m:finish()
  return layout.score(m, { width = width, font = font })
end
for width = 16, 40, 2 do -- the narrowest line has 15.5 spaces: signature, a note and the room at both ends
  for i, system in ipairs(T.check(keyed(7, width), "seven sharps fit at width " .. width) and keyed(7, width) or {}) do
    local signs, first = 0, nil
    for _, op in ipairs(system.ops) do
      if op.role == "key" then signs = signs + 1 end
      if op.role == "accidental" then T.check(false, "fis' needs no sign with seven sharps") end
      if op.role == "note" then first = first or op.x end
    end
    T.equal(signs, 7, ("signature of line %d at width %g"):format(i, width))
    -- the clef, seven sharps of one space with their gaps, and the usual room
    T.near(first, 0.5 + 2.7 + 0.5 + 7 + 6 * 0.1 + 2, 1e-9, ("first note of line %d at width %g"):format(i, width))
  end
end
for width = 20, 40, 2 do
  local room = {}
  for i, key in ipairs { 0, 7 } do
    room[i] = 0
    for _, op in ipairs(keyed(key, width)[1].ops) do
      if op.role == "note" then room[i] = room[i] + 1 end
    end
  end
  T.check(room[2] < room[1], ("a signature leaves less room for the music at width %g: %d and %d notes"):format(width, room[2], room[1]))
end
T.check(keyed(0, 12) and not keyed(7, 12), "the minimum width includes the signature")

-- Room at the ends of a line: 2 from the clef or the signature to the first ink,
-- and 1 from the last note to the end, unless the line ends with a visible bar.
-- More only when something else needs it: a text at the margin, or a line with
-- nothing to stretch.
do
  local bar_types = { "maior", "minima", "finalis", "virgula", "invisible" }
  local seen = {}
  local function count(what) seen[what] = (seen[what] or 0) + 1 end
  for trial = 1, 400 do
    local m = score()
    local key = ({ 0, 0, 2, -3, 7 })[math.random(5)]
    m:set_key(key)
    if math.random() < 0.1 then m:add_bar { type = "maior" } end
    for i = 1, math.random(3, 14) do
      local wide, continues = math.random() < 0.3, math.random() < 0.5
      local notes = {}
      for j = 1, math.random(1, 4) do notes[j] = pool[math.random(#pool)] end
      m:add_shorthand {
        notes = table.concat(notes, trial % 2 == 0 and " " or " / "), role = math.random() < 0.1 and "recite" or nil,
        text = T.text(wide and 3 + math.random() * 7 or 0.8, { continues = continues }),
      }
      if math.random() < 0.3 then
        local bar = m:add_bar { type = bar_types[math.random(#bar_types)] }
        if math.random() < 0.3 then m:add_mark { bar = bar.id, side = "above", text = T.text(math.random(1, 8)) } end
      end
    end
    m:finish()
    local ragged, width = math.random() < 0.7, 26 + math.random() * 50
    local lines, why, columns = layout.score(m, { width = width, font = font, hyphens = { T.text(0.5) }, ragged_last = ragged })
    for i, system in ipairs(T.check(lines, "ends of a line: " .. tostring(why and why.message)) and lines or {}) do
      local label = ("ends, trial %d, line %d"):format(trial, i)
      local prefix, first, last, last_kind, at_left, at_right, notes = 0, math.huge, -math.huge, nil, false, false, 0
      for _, op in ipairs(system.ops) do
        local box
        if op.op == "glyph" then
          local ink = font:box(op.name)
          box = { op.x + ink.left, op.x + ink.right }
        elseif op.op == "rule" then box = { op.x1, op.x2 } end
        if op.role == "clef" or op.role == "key" then prefix = math.max(prefix, box[2])
        elseif op.role == "note" or op.role == "accidental" or op.role == "bar" then
          first = math.min(first, box[1])
          if box[2] > last then last, last_kind = box[2], op.role end
          if op.role == "note" then notes = notes + 1 end
        elseif op.role == "leger" then T.check(box[2] < system.width - 0.5, label .. ": a ledger line at the end of the staff")
        elseif op.op == "text" then
          T.check(op.x >= -1e-6 and op.x + op.text.width <= system.width + 1e-6, label .. ": a text passes the margin")
          if op.x < 1e-6 then at_left = true end
          if op.x + op.text.width > system.width - 1e-6 then at_right = true end
        end
      end
      local before, after = first - prefix, system.width - last
      T.check(before >= 2 - 1e-6, ("%s: %.3f before the music"):format(label, before))
      T.check(at_left or before < 2 + 1e-6, ("%s: %.3f before the music, without a reason"):format(label, before))
      local natural = i == #lines and system.width < width - 1e-6
      T.check(natural and ragged or math.abs(system.width - width) < 1e-6, label .. ": width of the staff")
      if last_kind == "bar" then
        T.check(at_right or after < 1e-6, ("%s: %.3f after the last bar"):format(label, after))
        count("bar")
      else
        T.check(after >= 1 - 1e-6, ("%s: %.3f after the last note"):format(label, after))
        -- an invisible bar takes its own place on a loose or natural line
        local hidden = columns[system.last].kind == "bar"
        if hidden then count("invisible bar") end
        T.check(at_right or after < 1 + 1e-6 or system.stretch > 1000 or hidden, ("%s: %.3f after the last note, without a reason"):format(label, after))
        count(natural and "natural" or "justified")
        if after < 1 + 1e-6 then count("exact") end
      end
      if key ~= 0 then count("signature") end
      if at_right then count("text at the end") end
    end
  end
  for _, what in ipairs { "bar", "natural", "justified", "exact", "signature", "text at the end", "invisible bar" } do
    T.check((seen[what] or 0) > 30, ("too few lines with this end: %s, %d"):format(what, seen[what] or 0))
  end
end

-- a visible bar ends the staff even on the tightest line: a note and a bar need
-- the clef, 2, the head, the minimum of 0.5 and the bar, and nothing after it
for _, case in ipairs { { "maior", 0.16 }, { "finalis", 0.72 }, { "virgula", 0.6 }, { "invisible", 0.5 } } do
  local m = score()
  m:add_shorthand { notes = "g'", text = T.text(0.8) }
  m:add_bar { type = case[1] }
  m:finish()
  -- an invisible bar leaves the note its room of 1, which is 0.5 more than the minimum
  local least = 0.5 + 2.7 + 2 + 1.18 + 0.5 + case[2]
  T.check(layout.score(m, { width = least + 0.01, font = font }), ("a note and a bar fit in %.2f spaces: %s"):format(least, case[1]))
  T.check(not layout.score(m, { width = least - 0.01, font = font }), ("a note and a bar need %.2f spaces: %s"):format(least, case[1]))
end

-- nothing to engrave is an error, with or without a declared voice
for _, voice in ipairs { false, true } do
  local empty = score()
  if voice then empty:add_voice { id = "v" } end
  empty:finish()
  local result, why = layout.score(empty, { width = 30, font = font })
  T.check(not result and why.message == "the score has no notes", "an empty score is an error")
end
local none, problem = layout.score(phrase(), { width = 6, font = font })
T.check(not none and problem.message:find("staff spaces"), "music that cannot fit is reported")

-- clef and key changes: which ones are shown, and what carries them
do
  -- tokens: "n" a note, "|" a bar, "i" an invisible bar, "alto" a clef, "3" a key
  local function resolved(text)
    local events = {}
    for token in text:gmatch("%S+") do
      local event = { kind = "note", id = token .. #events + 1 }
      if token == "|" or token == "i" then event.kind, event.type = "bar", token == "|" and "maior" or "invisible"
      elseif tonumber(token) then event.kind, event.key = "key", tonumber(token)
      elseif token ~= "n" then event.kind, event.clef = "clef", token end
      events[#events + 1] = event
    end
    local states, carried, trailing = changes.resolve(events, "treble", 0)
    local out = {}
    local function show(change) return ("%s,%s"):format(change.clef or "-", change.key or "-") end
    for i, event in ipairs(events) do
      if carried[event] then out[#out + 1] = i .. "=" .. show(carried[event]) end
    end
    if trailing then out[#out + 1] = "end=" .. show(trailing) end
    local last = states[events[#events]]
    return table.concat(out, " "), last and last.clef .. "," .. last.key
  end
  for _, case in ipairs {
    { "n alto n", "3=alto,-", "alto,0" }, { "n 3 n", "3=-,3", "treble,3" }, { "n 3 alto n", "4=alto,3", "alto,3" },
    { "n alto | n", "3=alto,-", "alto,0" }, { "n | alto n", "2=alto,-", "alto,0" }, { "n 2 | alto n", "3=alto,2", "alto,2" },
    { "n alto bass n", "4=bass,-", "bass,0" }, { "n 1 | 2 n", "3=-,2", "treble,2" }, { "n alto | treble n", "", "treble,0" },
    { "n treble 0 n", "", "treble,0" }, { "n alto n alto n", "3=alto,-", "alto,0" }, { "n 2 n 0 n", "3=-,2 5=-,0", "treble,0" },
    { "n alto | | n", "4=alto,-", "alto,0" }, { "n alto i n", "4=alto,-", "alto,0" }, { "n | i 1 n", "2=-,1", "treble,1" },
    { "n alto", "end=alto,-" }, { "n 2 |", "3=-,2", "treble,0" }, { "n i 2", "end=-,2" }, { "n alto treble", "" },
    { "| n | n 1 n", "6=-,1", "treble,1" },
  } do
    local shown, last = resolved(case[1])
    T.equal(shown, case[2], "changes carried in: " .. case[1])
    if case[3] then T.equal(last, case[3], "in force at the end of: " .. case[1]) end
  end
  local function cancel(old, new)
    local out = {}
    for i, sign in ipairs(keys.change(old, new, "alto")) do out[i] = ("%d@%g"):format(sign.alter, sign.y) end
    return table.concat(out, " ")
  end
  T.equal(cancel(2, 0), "0@1.5 0@0", "naturals cancel two sharps, in the new clef")
  T.equal(cancel(-1, 0), "0@-0.5", "a natural cancels a flat")
  T.equal(cancel(3, 1), "1@1.5", "no natural when the new signature has signs")
  T.equal(cancel(2, -1), "-1@-0.5", "no natural from sharps to flats")
end

-- the small form of a clef: its change glyph, the scale of the G clefs of the
-- font, or two thirds
do
  local function small(name, boxes)
    local font = smufl.from_metadata(json.encode { fontName = "Test", fontVersion = 1, engravingDefaults = {}, glyphBBoxes = boxes })
    local glyph, scale = font:small_clef(name)
    return ("%s %s"):format(glyph, scale and ("%.4f"):format(scale) or "-")
  end
  local function box(height) return { bBoxSW = { 0, 0 }, bBoxNE = { 1, height } } end
  T.equal(small("fClef", { gClef = box(8), gClefChange = box(6), fClef = box(4), fClefChange = box(1) }), "fClefChange -", "a change glyph")
  T.equal(small("gClef8vb", { gClef = box(8), gClefChange = box(6), gClef8vb = box(9) }), "gClef8vb 0.7500", "the scale of the G clefs")
  T.equal(small("gClef", { gClef = box(8) }), "gClef 0.6667", "a font without change glyphs")
end

-- the model of the changes
s = score()
s:set_clef("bass")
s:add_bar { type = "maior" }
s:set_key("1")
s:set_clef("alto", { id = "first" })
s:add_note { id = "n1", text = "c'", neume = "x" }
s:set_clef("tenor", { id = "c1" })
s:set_key("-2")
s:add_note { id = "n2", text = "c'", neume = "x" }
s:add_syllable { note = "n1", last = "n2", text = T.text(1) }
T.check(s:finish(), "changes inside a group are accepted: " .. tostring(s.errors[1] and s.errors[1].message))
do
  local d = s:describe()
  T.equal(d.staves[1].clef .. " " .. d.staves[1].key, "alto 1", "before the first note, even after a bar, they belong to the staff")
  local out = {}
  for i, event in ipairs(d.voices[1].events) do out[i] = event.kind .. ":" .. tostring(event.clef or event.key or "") end
  T.equal(table.concat(out, " "), "bar: note: clef:tenor key:-2 note:", "later they are events of the voice")
  T.equal(d.voices[1].events[3].id, "c1", "the identifier of a change")
end
s = score()
s:add_note { id = "n1", text = "c'" }
s:set_clef("alto", { id = "n1", origin = "x.tex:4" })
T.check(#s.errors == 1 and s.errors[1].origin == "x.tex:4", "a change with a repeated identifier")
s:set_key("9")
s:set_clef("soprano")
T.equal(#s.errors, 3, "changes to a wrong key and to an unknown clef")
s = score()
s:add_note { id = "n1", text = "c'", neume = "x" }
s:set_clef("alto")
s:add_bar { type = "maior" }
s:add_note { id = "n2", text = "c'", neume = "x" }
T.check(not s:finish() and s.errors[1].message:find("not consecutive", 1, true), "a bar next to a change still divides the group")
-- voices: the change goes to the last one or to that of voice=
s = score()
s:add_staff { id = "a" }
s:add_staff { id = "b" }
s:add_voice { id = "v", staff = "a" }
s:add_note { text = "c'" }
s:add_voice { id = "w", staff = "b" }
s:set_clef("bass")
s:set_clef("alto", { voice = "v" })
T.equal(s.ids.b.clef .. " " .. s.ids.a.clef .. " " .. tostring(s.ids.v.events[2].clef), "bass treble alto", "the voice of a change")
s:add_voice { id = "u", staff = "a" }
s:set_key("1")
T.check(#s.errors == 1 and s.errors[1].message:find("already has notes in the voice 'v'", 1, true), "the staff is no longer at its start")
s:set_key("1", { voice = "ghost" })
T.equal(#s.errors, 2, "a change in an unknown voice")

-- random scores with changes, against an account kept here: the signs of every
-- line, in order, with their distances
do
  local wide = { -- sizes of the glyphs of the clefs, and of their small forms
    treble = { "gClef", -1, "gClefChange" }, treble_8 = { "gClef8vb", -1, "gClef8vb", true }, bass = { "fClef", 1, "fClefChange" },
    alto = { "cClef", 0, "cClefChange" }, tenor = { "cClef", 1, "cClefChange" },
  }
  local names = { "treble", "treble_8", "bass", "alto", "tenor" }
  local bar_types = { "maior", "minima", "virgula", "finalis", "invisible" }
  local seen = {}
  local function count(what) seen[what] = (seen[what] or 0) + 1 end
  local function signature(key, clef, old)
    local out = {}
    for i, sign in ipairs(keys.signature(key ~= 0 and key or old, clef)) do
      out[i] = ("%s@%g"):format(key == 0 and "accidentalNatural" or key > 0 and "accidentalSharp" or "accidentalFlat", sign.y)
    end
    return out
  end
  for trial = 1, 600 do
    local m = score()
    local clef, key = names[math.random(5)], math.random(-7, 7)
    m:set_clef(clef)
    m:set_key(key)
    local gaps, notes = {}, {} -- gaps[i] comes before the note i
    local groups, total = 0, math.random(3, 16)
    local first_of_syllable, syllables = 1, {}
    local old_clef, old_key = clef, key
    for i = 1, total + 1 do
      local gap = { bars = {} }
      if i > 1 then
        -- a rare case is forced: a visible bar, a signature and an invisible bar
        local rare = trial % 6 == 0 and i == 3
        for turn = 1, rare and 3 or math.random(0, 3) do
          local kind = rare and ({ 3, 2, 3 })[turn] or math.random(4)
          if kind == 1 then
            clef = names[math.random(5)]
            m:set_clef(clef)
          elseif kind == 2 then
            key = math.random() < 0.3 and 0 or math.random(-7, 7)
            m:set_key(key)
          elseif kind == 3 and (rare or math.random() < 0.6) then
            local name = rare and (turn == 1 and "maior" or "invisible") or bar_types[math.random(#bar_types)]
            local bar = m:add_bar { type = name }
            if math.random() < 0.5 then
              m:add_mark { bar = bar.id, side = math.random() < 0.5 and "above" or "below", text = T.text(math.random(1, 9)) }
            end
            gap.any, gap.hidden = true, name == "invisible" and #gap.bars > 0
            if name ~= "invisible" then gap.bars[#gap.bars + 1], gap.bar_type = bar.id, name end
          end
        end
      end
      if clef ~= old_clef then
        gap.clef = ("%s@%g"):format(wide[clef][3], wide[clef][2])
        gap.small = wide[clef][4]
      end
      if key ~= old_key then gap.signs = signature(key, clef, old_key) end
      old_clef, old_key = clef, key
      gaps[i] = gap
      if i <= total then
        local y, alter = math.random(-8, 8), math.random(-1, 1)
        local step = pitch.clefs[clef].center + y
        local octave = step // 7 - 3
        local starts = i == 1 or math.random() < 0.5
        gap.inside = not starts and not gap.any and math.random() < 0.6
        if not gap.inside then groups = groups + 1 end
        if starts and i > 1 then syllables[#syllables + 1] = { first_of_syllable, i - 1 } first_of_syllable = i end
        m:add_note {
          id = "n" .. i, neume = "g" .. groups,
          text = ("cdefgab"):sub(step % 7 + 1, step % 7 + 1) .. ({ [-1] = "es", [0] = "", [1] = "is" })[alter]
            .. (octave > 0 and ("'"):rep(octave) or (","):rep(-octave)),
        }
        notes[i] = {
          y = y / 2, clef = clef, key = key,
          sign = alter ~= keys.alteration(key, step) and ({ [-1] = "accidentalFlat", [0] = "accidentalNatural", [1] = "accidentalSharp" })[alter],
        }
      end
    end
    syllables[#syllables + 1] = { first_of_syllable, total }
    for _, item in ipairs(syllables) do m:add_syllable { note = "n" .. item[1], last = "n" .. item[2], text = T.text(0.8) } end
    T.check(m:finish(), "random changes: " .. tostring(m.errors[1] and m.errors[1].message))
    local width = trial % 7 == 0 and 400 or 40 + math.random() * 40
    local systems, why = layout.score(m, { width = width, font = font, hyphens = { T.text(0.5) }, ragged_last = trial % 2 == 0 })
    local at = 0
    for number, system in ipairs(T.check(systems, "changes: " .. tostring(why and why.message)) and systems or {}) do
      local label = ("changes, trial %d, line %d"):format(trial, number)
      -- what is there, from left to right
      local found, bar_items, slurs, marks, baseline = {}, {}, {}, {}, nil
      for _, op in ipairs(system.ops) do
        if op.op == "glyph" then
          local box, size = font:box(op.name), op.scale or 1
          local item = {
            text = op.role == "note" and op.id or op.role == "bar" and "bar" or ("%s@%g"):format(op.name, op.y), role = op.role, courtesy = op.courtesy,
            x1 = op.x + box.left * size, x2 = op.x + box.right * size, y1 = op.y + box.bottom * size, y2 = op.y + box.top * size,
            y = op.y, scale = op.scale,
          }
          if op.role == "bar" then item.y, item.text = 0, "bar " .. op.id end
          found[#found + 1] = item
        elseif op.role == "bar" then
          local item = bar_items[op.id]
          if not item then
            item = { text = "bar " .. op.id, role = "bar", x1 = op.x1, x2 = op.x2 }
            bar_items[op.id], found[#found + 1] = item, item
          end
          item.x1, item.x2 = math.min(item.x1, op.x1), math.max(item.x2, op.x2)
        elseif op.op == "curve" then slurs[#slurs + 1] = op
        elseif op.role == "mark" then marks[#marks + 1] = op
        elseif op.role == "syllable" then baseline = op.y end
      end
      table.sort(found, function(a, b) return a.x1 < b.x1 end)
      -- what should be there; before: the white before the item, exact or least
      local wanted, last = {}, at
      for _, item in ipairs(found) do if item.role == "note" then last = last + 1 end end
      local function want(text, role, before, least, more)
        wanted[#wanted + 1] = { text = text, role = role, before = before, least = least, scaled = more }
      end
      local function want_change(gap, before, least, courtesy)
        local comma = gap.bar_type == "virgula"
        if comma then
          want("bar " .. gap.bars[#gap.bars], "bar", before, least)
          before, least = 1, false
        end
        if gap.clef then
          want(gap.clef, "clef-change", before, least, gap.small)
          wanted[#wanted].courtesy = courtesy
          before, least = 0.5, false
        end
        if #gap.bars > 0 and not comma then
          want("bar " .. gap.bars[#gap.bars], "bar", gap.clef and 1 or before, least)
          before, least = gap.bar_type == "minima" and 1.5 or 1, false
        end
        for i, sign in ipairs(gap.signs or {}) do
          want(sign, "key-change", i == 1 and before or 0.1, i == 1 and least)
          wanted[#wanted].courtesy = courtesy
        end
      end
      local start = notes[at + 1]
      want(("%s@%g"):format(wide[start.clef][1], wide[start.clef][2]), "clef", nil)
      if start.key ~= 0 then
        for i, sign in ipairs(signature(start.key, start.clef)) do want(sign, "key", i == 1 and 0.5 or 0.1) end
      end
      for i = at + 1, last + 1 do
        local gap, ending = gaps[i], i == last + 1
        local before, least = 2, false
        if i > at + 1 then
          for b = 1, #gap.bars - 1 do want("bar " .. gap.bars[b], "bar", 0.35, true) end
          local changed = gap.clef or gap.signs
          -- the least white before a sign; 2 before a courtesy sign without a bar
          if #gap.bars > 0 then before = 0.35 elseif ending then before = 2 else before = gap.inside and 0.35 or gap.any and 1 or 1.5 end
          if changed or #gap.bars > 0 then want_change(gap, before, true, ending) end
          if changed then
            count(ending and "courtesy" or "in the line")
            if ending and i == total + 1 then count("at the end of the score") end
            if gap.clef and gap.signs then count("both") end
            if gap.inside then count("inside a group") end
            if gap.hidden then count("before an invisible bar") end
          end
          if gap.signs then before, least = 2, #gap.bars > 0
          elseif gap.clef and (#gap.bars == 0 or gap.bar_type == "virgula") then
            before, least = gap.inside and 0.7 or 1, false
          else least = true before = #gap.bars > 0 and 0.5 or before end
        end
        if not ending then
          local note = notes[i]
          if note.sign then
            want(("%s@%g"):format(note.sign, note.y), "accidental", before, least)
            before, least = sign_white(note.sign, note.y), false
          end
          want("n" .. i, "note", before, least)
          wanted[#wanted].y = note.y
        end
      end
      local list, expected = {}, {}
      for i, item in ipairs(found) do list[i] = item.role .. " " .. item.text end
      for i, item in ipairs(wanted) do expected[i] = item.role .. " " .. item.text end
      if T.equal(table.concat(list, ", "), table.concat(expected, ", "), label .. ": the signs") then
        for i, item in ipairs(wanted) do
          local here, there = found[i], label .. ": " .. item.text
          if item.y then T.equal(here.y, item.y, there .. ": height in the clef in force") end
          T.equal(here.courtesy or false, item.courtesy or false, there .. ": courtesy")
          T.equal(here.scale ~= nil, item.scaled or false, there .. ": scaled")
          if item.before then
            local white = here.x1 - found[i - 1].x2
            if item.least then T.check(white >= item.before - 1e-6, ("%s: %.3f before it, and at least %.2f are needed"):format(there, white, item.before))
            else T.near(white, item.before, 1e-6, there .. ": white before it") end
          end
        end
        local final = found[#found]
        local white = system.width - final.x2
        local reached = false -- a mark may reach the margin
        for _, mark in ipairs(marks) do if mark.x + mark.text.width > system.width - 1e-6 then reached = true end end
        if final.role == "clef-change" or final.role == "key-change" then
          if not reached and (not gaps[last + 1].hidden or final.role == "clef-change") or #gaps[last + 1].bars == 0 then T.near(white, 0.5, 1e-6, label .. ": from the last sign to the end of the staff") end
        elseif final.role == "bar" then T.check(reached or gaps[last + 1].hidden or math.abs(white) < 1e-6, label .. ": the bar ends the staff")
        else T.check(white >= 1 - 1e-6, label .. ": room after the last note") end
        if number < #systems or trial % 2 == 1 then T.near(system.width, width, 1e-6, label .. ": justified") end
      end
      -- a slur cut by the line break ends beyond the courtesy signs, on its side
      for i = #found, 1, -1 do
        local sign = found[i]
        if not sign.courtesy then break end
        for _, curve in ipairs(slurs) do
          if curve.cut_right then
            local y = (curve.outer[8] + curve.inner[8]) / 2
            count("end of a slur")
            T.check(curve.below and y < sign.y1 - 0.14 or not curve.below and y > sign.y2 + 0.14,
              ("%s: the cut slur ends at %.2f, and %s goes from %.2f to %.2f"):format(label, y, sign.text, sign.y1, sign.y2))
          end
        end
      end
      -- slurs, marks and lyrics keep away from the signs
      for _, item in ipairs(found) do
        if item.role == "clef-change" or item.role == "key-change" then
          for _, curve in ipairs(slurs) do
            if curve.x1 < item.x1 and curve.x2 > item.x2 then count("under a slur") end
            local least = math.huge
            for _, p in ipairs(sample(curve)) do
              least = math.min(least, math.max(item.x1 - p[1], p[1] - item.x2, item.y1 - p[2], p[2] - item.y2))
            end
            T.check(least > 0.1, ("%s: a slur is %.3f from %s"):format(label, least, item.text))
          end
          for _, mark in ipairs(marks) do
            if mark.x < item.x2 - 1e-6 and mark.x + mark.text.width > item.x1 + 1e-6 then
              count("beside a mark")
              T.check(mark.y - 0.5 >= item.y2 + 0.6 - 1e-6 or mark.y + 1.5 <= item.y1 - 0.6 + 1e-6, label .. ": a mark clears " .. item.text)
            end
          end
          if baseline then T.check(baseline + 1.5 <= item.y1 - 0.7 + 1e-6, label .. ": the lyrics clear " .. item.text) end
          T.check(system.top >= item.y2 and system.bottom <= item.y1, label .. ": the height of the system includes " .. item.text)
        end
      end
      at = last
    end
    T.equal(at, total, ("changes, trial %d: notes"):format(trial))
  end
  for _, what in ipairs { "end of a slur", "courtesy", "in the line", "at the end of the score", "both", "inside a group", "under a slur", "beside a mark", "before an invisible bar" } do
    T.check((seen[what] or 0) > 40, ("too few changes of this kind: %s, %d"):format(what, seen[what] or 0))
  end
end

-- a group cut at a change: its slur ends beyond the courtesy signs, on its side,
-- and does not fall to the note after them
for _, side in ipairs { "above", "below" } do
  local cut = 0
  for width = 18, 45, 0.5 do
    for _, change in ipairs { "alto", "treble_8", "4", "-6" } do
      local m = score()
      for i = 1, 20 do
        if i == 9 and tonumber(change) then m:set_key(change) elseif i == 9 then m:set_clef(change) end
        m:add_note { text = (side == "above" and { "g'", "a'" } or { "e''", "d''" })[i % 2 + 1], neume = "x" }
      end
      m:finish()
      local lines = layout.score(m, { width = width, font = font, melisma_slur = side == "below" and "above" or "below" })
      for _, system in ipairs(lines or {}) do
        local low, high, curve = math.huge, -math.huge, nil
        for _, op in ipairs(system.ops) do
          if op.courtesy then
            local box, size = font:box(op.name), op.scale or 1
            low, high = math.min(low, op.y + box.bottom * size), math.max(high, op.y + box.top * size)
          elseif op.role == "slur" then curve = op end
        end
        if high > low then
          cut = cut + 1
          local y = (curve.outer[8] + curve.inner[8]) / 2
          T.check(curve.cut_right and (side == "above" and y > high + 0.14 or side == "below" and y < low - 0.14),
            ("%s, width %g: the slur %s ends at %.2f, and the courtesy signs go from %.2f to %.2f"):format(change, width, side, y, low, high))
        end
      end
    end
  end
  T.check(cut > 10, ("only %d groups are cut at a change, %s"):format(cut, side))
end

-- the preferred distances around the signs, on a line that is not stretched, and
-- a bar centred together with its signs when the lyrics push the notes apart
do
  local function whites(text_width, continues, fill, group)
    local m = score()
    if group then -- both notes in one group
      m:add_note { id = "a", text = "g'", neume = "x" }
      fill(m)
      m:add_note { id = "b", text = "g", neume = "x" }
      m:add_syllable { note = "a", last = "b", text = T.text(text_width) }
    else
      m:add_shorthand { notes = "g'", text = T.text(text_width, { continues = continues }) }
      fill(m)
      m:add_shorthand { notes = "g", text = T.text(text_width) }
    end
    m:finish()
    local edges, out = {}, {}
    for _, op in ipairs(layout.score(m, { width = 90, font = font, hyphens = { T.text(0.5) } })[1].ops) do
      if op.op == "glyph" and op.role ~= "clef" then
        local box = font:box(op.name)
        edges[#edges + 1] = { op.x + box.left, op.x + box.right }
      elseif op.role == "bar" then edges[#edges + 1] = { op.x1, op.x2 } end
    end
    table.sort(edges, function(a, b) return a[1] < b[1] end)
    for i = 2, #edges do out[i - 1] = ("%.2f"):format(edges[i][1] - edges[i - 1][2]) end
    return table.concat(out, " ")
  end
  local function clef(m) m:set_clef("bass") end
  local function key(m) m:set_key("1") end
  local function both(m) clef(m) key(m) end
  local function barred(m) both(m) m:add_bar { type = "maior" } end
  T.equal(whites(0.8, true, clef), "3.00 1.00", "a clef between syllables")
  T.equal(whites(0.8, false, clef), "3.30 1.00", "a clef between words")
  T.equal(whites(0.8, true, key), "3.00 2.00", "a signature between syllables")
  T.equal(whites(0.8, true, both), "3.00 0.50 2.00", "both between syllables")
  T.equal(whites(0.8, true, barred), "2.10 1.00 1.00 2.10", "both around a bar, which is centred")
  T.equal(whites(0.8, false, clef, true), "0.70 0.70", "a clef inside a group")
  T.equal(whites(0.8, false, key, true), "0.70 2.00", "a signature inside a group")
  T.equal(whites(0.8, false, both, true), "0.70 0.50 2.00", "both inside a group")
  local before, inside, after = whites(20, false, barred):match("^(%S+) (1.00 1.00) (%S+)$")
  T.check(inside and before == after and tonumber(before) > 4, ("a bar centred together with its signs: %s and %s"):format(before, after))
end

-- the breaks are the best ones when the beginnings and the ends of the lines
-- have different widths
for trial = 1, 30 do
  local widths = {}
  for i = 1, 9 do widths[i] = 1 + math.random() * 5 end
  local cols = columns(widths)
  for _, c in ipairs(cols) do
    c.penalty, c.room, c.ending = math.random(0, 200), 1.5, math.random() < 0.4 and math.random() * 7 or nil
    c.starts = { staff = 2 + math.random() * 7 }
  end
  local options = { target = 24, ragged_last = true }
  local lines, cost = breaking.choose(cols, options), exhaustive(cols, options)
  if T.check(lines, "breaks with changes, trial " .. trial) then
    T.near(lines.cost, cost, 1e-6 * cost, "optimal breaks with changes, trial " .. trial)
  end
end

-- a text under a bar moves the notes apart and never the bar: in random music with
-- three stanzas, melismas, accidentals and changes, for each factor of the spaces
do
  local names = { "minima", "maior", "minor", "virgula", "finalis", "repeat-both", "invisible" }
  local rows, held, tight, bends, commas, recited, recited_rows, marked_rows, recited_twice = 0, 0, 0, 0, 0, 0, 0, 0, 0
  local passed, kept = 0, 0 -- bars after an ordinary note that a recited text passes, and that it does not
  for trial = 1, 400 do
    local m = score()
    local total, stanzas = math.random(4, 9), math.random(3)
    local changing = trial % 3 == 0
    local under = {}
    local starts = {}
    local reciting = false
    for i = 1, total do
      if i > 1 and math.random() < 0.45 then
        for _ = 1, math.random() < 0.75 and 1 or 2 do
          local bar = m:add_bar { type = names[math.random(#names)] }
          under[#under + 1] = bar.id
          if trial % 4 == 0 and math.random() < 0.4 then m:add_mark { bar = bar.id, side = "above", text = T.text(math.random(30)) } end
        end
        if changing and math.random() < 0.5 then m:set_clef(math.random() < 0.5 and "treble" or "bass") end
        if changing and math.random() < 0.4 then m:set_key(math.random(0, 2)) end
      end
      reciting = trial % 2 == 0 and math.random() < (reciting and 0.6 or 0.4)
      m:add_note { id = "n" .. i, text = math.random() < 0.2 and "ges'" or "g'", role = reciting and "recite" or nil }
    end
    for stanza = 1, stanzas do
      local first = 1
      while first <= total do
        local last = math.min(total, first + (math.random() < 0.7 and 0 or math.random(3)))
        m:add_syllable { note = "n" .. first, last = "n" .. last, stanza = stanza,
          text = T.text(math.random() < 0.3 and math.random(3, 14) or 0.8, { continues = math.random() < 0.4 }) }
        first = last + 1
      end
      for _, id in ipairs(under) do
        if math.random() < 0.6 then m:add_syllable { bar = id, stanza = stanza, text = T.text(math.random() < 0.7 and 0.5 or math.random(9)) } end
      end
    end
    T.check(m:finish(), "random texts under bars: " .. tostring(m.errors[1] and m.errors[1].message))
    local _, why, cols = layout.score(m, { width = 2000, font = font, hyphens = { T.text(0.5), T.text(0.5), T.text(0.5) } })
    if T.check(cols, "random texts under bars: " .. tostring(why and why.message)) then
      local before
      local function wide(s) return select(2, spacing.place(cols, 1, #cols, s, cols[1].starts)) end
      for s = 0.25, 3, 0.25 do bends = math.max(bends, 2 * wide(s) - wide(s - 0.25) - wide(s + 0.25)) end
      for _, s in ipairs { 0, 0.5, 1, 2, 7 } do
        local label = ("texts under bars, trial %d, s = %.1f"):format(trial, s)
        local xs, width = spacing.place(cols, 1, #cols, s, cols[1].starts)
        T.check(not before or width >= before - 1e-9, label .. ": a line gets narrower")
        before = width
        local lanes = {}
        for k, column in ipairs(cols) do
          T.check(xs[k] >= (column.lead or 0) - 1e-6 and xs[k] + (column.reach or 0) <= width + 1e-6, ("%s: a mark of column %d outside the line"):format(label, k))
        end
        for last = 2, #cols do -- a line is as wide as what it has in the end
          if last == #cols or cols[last].kind == "note" and cols[last - 1].kind == "bar" then
            local xs, width = spacing.place(cols, 1, last, s, cols[1].starts)
            local wide, room, edges = 0, 0, {}
            for k = 1, last do
              local column = cols[k]
              wide = math.max(wide, xs[k] + (column.reach or 0))
              if column.room then room = xs[k] + column.room end
              for lane, extent in pairs(column.lanes) do edges[lane] = xs[k] + extent.right + (extent.tail or 0) end
            end
            wide = math.max(wide, room + (cols[last].ending or 0))
            for _, edge in pairs(edges) do wide = math.max(wide, edge) end
            T.near(width, wide, 1e-6, label .. ": width up to column " .. last)
          end
        end
        for k, column in ipairs(cols) do -- all keep their distances
          for lane, extent in pairs((xs.plain[k] or column).lanes) do
            local other = lanes[lane]
            if other then
              local white = xs[k] - extent.left - extent.pad - xs[other] - cols[other].lanes[lane].right
              T.check(white >= -1e-6, ("%s: column %d is %.3f too near in %s"):format(label, k, -white, lane))
            end
            lanes[lane] = k
          end
        end
        for k = 2, #cols - 1 do
          local a, bar, b = cols[k - 1], cols[k], cols[k + 1]
          if xs.placed[k] and b.kind == "note" and bar.ends_in_clef then -- a comma and its clef stay beside the note
            local least = math.huge
            for lane, extent in pairs(bar.lanes) do
              local o = b.lanes[lane]
              if o then least = math.min(least, xs[k + 1] - o.left - o.pad - xs[k] - extent.right) end
            end
            T.near(least, 0, 1e-6, label .. ": a comma with a clef is beside the note")
            commas = commas + 1
          end
          -- after a recited text, the row is in the middle between its end and the next note
          local ends, several = nil, false -- the end of the texts that begin on a reciting note
          local ordinary = a.kind == "note" and a.event.role ~= "recite" -- a recited text can go on over it
          if a.kind == "note" and bar.kind == "bar" then
            for j = k - 1, 1, -1 do
              local note = cols[j]
              if note.kind ~= "note" or note.event.role ~= "recite" and not ordinary then break end
              for _, syllable in pairs(note.event.role == "recite" and note.event.syllables or {}) do
                if syllable.last.index >= a.event.index then
                  ends = math.max(ends or a.half, xs[j] - xs[k - 1] + syllable.text.width - note.half)
                  several = several or j < k - 1
                end
              end
            end
          end
          if ends and ordinary then
            local white = xs[k] - bar.left - xs[k - 1] - ends
            T.check(white > 1 - 1e-6 or ends == a.half, ("%s: white of %.3f after a text that goes on over a note"):format(label, white))
            if xs.plain[k] then
              T.equal(ends, a.half, label .. ": a text that passes its last note")
              ends, kept = nil, kept + 1
            else
              passed = passed + 1
            end
          end
          if ends then
            local last = k
            while cols[last + 1].kind == "bar" and last + 1 < #cols do last = last + 1 end
            local final, after = cols[last], cols[last + 1]
            if after.kind == "note" and not final.ends_in_clef then
              local starts = after.left
              for stanza in pairs(after.event.syllables or {}) do starts = math.max(starts, after.lanes[stanza].left) end
              local left, right = xs[k] - bar.left - xs[k - 1] - ends, xs[last + 1] - starts - xs[last] - final.right
              T.check(left > 1 - 1e-6 and right > 1 - 1e-6, ("%s: white of %.3f and %.3f after a recited text"):format(label, left, right))
              local ink = xs[last + 1] - after.lanes.staff.left - after.lanes.staff.pad - xs[last] - final.right
              local held_by_mark = false -- a wide mark must not start before the line
              for j = k, last do held_by_mark = held_by_mark or math.abs(xs[j] - cols[j].lead) < 1e-6 end
              if held_by_mark then marked_rows = marked_rows + 1 end
              T.check(math.abs(left - right) < 1e-6 or left < right and math.abs(ink) < 1e-6 or left > right and (held_by_mark or several),
                ("%s: not in the middle after a recited text: %.3f and %.3f"):format(label, left, right))
              if several then recited_twice = recited_twice + 1 end
              if last > k then recited_rows = recited_rows + 1 else recited = recited + 1 end
            end
          end
          if a.kind == "note" and bar.has_text and b.kind == "note" and not bar.ends_in_clef and not (xs.plain[k] or bar).lanes.recited then
            T.check(xs.placed[k], label .. ": the bar has its place")
            local left = xs[k] - bar.left - xs[k - 1] - a.half
            local right = xs[k + 1] - b.half - xs[k] - bar.right
            local least_left, least_right = bar.lanes.staff.pad, b.lanes.staff.pad + b.lanes.staff.left - b.half
            local centred = math.abs(left - right) < 1e-6 or left < right and math.abs(right - least_right) < 1e-6
              or left > right and (math.abs(left - least_left) < 1e-6 or math.abs(xs[k] - bar.lead) < 1e-6) -- a wide mark
            T.check(centred, ("%s: white of %.3f before the bar and %.3f after it"):format(label, left, right))
            rows = rows + 1
            if xs[k + 1] - xs[k - 1] > a.half + b.half + 9 then held = held + 1 end
          end
          -- the notes move no more than the texts ask for; with several stanzas the room
          -- can be larger, because it must be enough for every factor
          if s == 0 and stanzas == 1 and trial % 2 == 1 and a.kind == "note" and bar.has_text and b.kind == "note" and not bar.ends_in_clef then
            local alone = setmetatable({}, { __index = cols })
            local plain = {}
            for name, value in pairs(bar) do plain[name] = value end
            plain.lanes, plain.has_text = { staff = bar.lanes.staff }, nil
            alone[k] = plain
            local others = spacing.place(alone, 1, k + 1, 0, cols[1].starts)
            if xs[k + 1] - xs[k - 1] > others[k + 1] - others[k - 1] + 1e-6 then
              local least = math.huge
              for lane, extent in pairs(bar.lanes) do
                if lane ~= "staff" then
                  for j = k - 1, 1, -1 do
                    local o = cols[j].lanes[lane]
                    if o then least = math.min(least, xs[k] - extent.left - extent.pad - xs[j] - o.right) break end
                    if j == 1 then least = math.min(least, xs[k] - extent.left - cols[1].starts[lane]) end
                  end
                  local o = b.lanes[lane]
                  if o then least = math.min(least, xs[k + 1] - o.left - o.pad - xs[k] - extent.right) end
                end
              end
              T.near(least, 0, 1e-6, label .. ": the texts need all the room")
              tight = tight + 1
            end
          end
        end
      end
    end
  end
  T.check(marked_rows < 20, "marks that hold a bar at the start of the line: " .. marked_rows)
  T.check(recited_twice > 40, "texts on several reciting notes: " .. recited_twice)
  T.check(passed > 5 and kept > 20, ("texts that go on over an ordinary note: %d pass it and %d do not"):format(passed, kept))
  T.check(commas > 40 and recited > 200 and recited_rows > 40, ("commas: %d, after recited texts: %d, rows: %d"):format(commas, recited, recited_rows))
  -- a syllable that holds a text behind other notes can bend the width slightly
  T.check(bends < 0.5, "the width of a line is far from convex: " .. bends)
  T.check(rows > 500 and held > 100 and tight > 20, ("bars in the middle: %d, far notes: %d, tight: %d"):format(rows, held, tight))
  -- The next blocks get the same random scores whatever this one uses.
  math.randomseed(9)
end

-- a score that begins with bars: no line has only bars, at any width, and a score is
-- refused only if these bars and the first note do not fit on one line
do
  local function has_notes(system)
    for _, op in ipairs(system.ops) do if op.role == "note" then return true end end
    return false
  end
  local openings = {
    { "virgula" }, { "minima" }, { "maior" }, { "repeat-end" }, { "repeat-start" }, { "repeat-both" }, { "invisible" },
    { "minor", "maior" }, { "virgula", "repeat-start" }, { "maior", "invisible" }, { "repeat-end", "minima", "virgula" },
  }
  local refused, several = 0, 0
  for _, opening in ipairs(openings) do
    for _, extra in ipairs { "none", "text", "mark", "clef", "key" } do
      for _, first_width in ipairs { 0.8, 9 } do
        local function build(notes, without)
          local m = score()
          for i, kind in ipairs(without and {} or opening) do
            local bar = m:add_bar { type = kind }
            if i == #opening and extra == "text" then m:add_syllable { bar = bar.id, text = T.text(4) } end
            if i == 1 and extra == "mark" then m:add_mark { bar = bar.id, side = "above", text = T.text(9) } end
          end
          if extra == "clef" then m:set_clef("bass") elseif extra == "key" then m:set_key(2) end
          for i = 1, notes do m:add_shorthand { notes = "g'", text = T.text(i == 1 and first_width or 1) } end
          if notes > 1 then -- the bars at the end stay with the last note
            m:add_bar { type = "minima" }
            m:add_bar { type = "finalis" }
          end
          assert(m:finish())
          return m
        end
        for width = 8, 40, 2 do
          for _, ragged in ipairs { true, false } do
            local label = ("%s, %s, first text %.1f, width %d"):format(table.concat(opening, " "), extra, first_width, width)
            local options = { width = width, font = font, ragged_last = ragged }
            local lines, why = layout.score(build(6), options)
            if lines then
              if #lines > 1 then several = several + 1 end
              for i, system in ipairs(lines) do T.check(has_notes(system), ("a line with only bars: %s, line %d"):format(label, i)) end
            else
              refused = refused + 1
              T.check(why.message:find("needs %d+%.%d staff spaces, but the line has"), "the message for a full line: " .. label)
              T.check(not layout.score(build(1), options) or not layout.score(build(6, true), options),
                "refused, but the first note fits: " .. label)
            end
          end
        end
      end
    end
  end
  T.check(refused > 100 and several > 500, ("scores that begin with bars: %d refused, %d with several lines"):format(refused, several))
  -- only bars, without any note
  for _, opening in ipairs(openings) do
    local m = model.new { mode = "free" }
    for _, kind in ipairs(opening) do m:add_bar { type = kind } end
    local lines = m:finish() and layout.score(m, { width = 30, font = font })
    T.equal(lines and #lines, 1, "a score with only bars: " .. table.concat(opening, " "))
  end
end

-- a bar after a reciting note, in special cases
do
  local function sung(recited, under, width) -- recited: the widths of the texts; notes: how many reciting notes
    local m = score()
    for i = 1, recited.notes or 1 do m:add_note { id = "r" .. i, text = "g'", role = "recite" } end
    for stanza, wide in ipairs(recited) do
      m:add_syllable { note = "r1", last = "r" .. (recited.notes or 1), stanza = stanza, text = T.text(wide) }
    end
    local bar = m:add_bar { type = "minor" }
    if under then m:add_syllable { bar = bar.id, text = T.text(under) } end
    if width then
      m:add_note { id = "b", text = "g'" }
      m:add_syllable { note = "b", text = T.text(width) }
    end
    assert(m:finish())
    local _, _, cols = layout.score(m, { width = 300, font = font })
    return function(s)
      local xs = spacing.place(cols, 1, #cols, s, cols[1].starts)
      return xs, cols
    end
  end
  -- a text shorter than its head, at the end of a tight line
  local xs, cols = sung({ 0.4 })(0)
  T.near(xs[2] - cols[2].left - xs[1] - cols[1].half, 1, 1e-6, "a bar after a short recited text")
  xs, cols = sung({ 20, 9 })(1)
  T.near(xs[2] - cols[2].left - xs[1] + cols[1].half - 20, 1, 1e-6, "a bar after a long recited text, at the end of a line")
  -- one text on two reciting notes: also after its end, and in the middle when s = 0
  local place = sung({ 20, notes = 2 }, nil, 5)
  for _, s in ipairs { 0, 1, 3 } do
    xs, cols = place(s)
    local before = xs[3] - cols[3].left - math.max(xs[1] - cols[1].half + 20, xs[2] + cols[2].half)
    local after = xs[4] - 2.5 - xs[3] - cols[3].right
    T.check(before > 1 - 1e-6 and after > 1 - 1e-6, ("a text on two reciting notes: %.3f and %.3f"):format(before, after))
    if s == 0 then T.near(before, after, 1e-6, "a text on two reciting notes, in the middle") end
  end
  -- in the other stanza each reciting note has its own text: the longest one counts
  for _, first in ipairs { 1, 2 } do
    local m = score()
    m:add_note { id = "a", text = "g'", role = "recite" }
    m:add_note { id = "b", text = "g'", role = "recite" }
    m:add_bar { type = "maior" }
    m:add_note { id = "c", text = "g'" }
    m:add_syllable { note = "a", last = "b", stanza = first, text = T.text(20) }
    m:add_syllable { note = "a", stanza = 3 - first, text = T.text(2) }
    m:add_syllable { note = "b", stanza = 3 - first, text = T.text(1) }
    for stanza = 1, 2 do m:add_syllable { note = "c", stanza = stanza, text = T.text(5) } end
    assert(m:finish())
    local _, _, cols = layout.score(m, { width = 300, font = font })
    for _, s in ipairs { 0, 1, 3 } do
      for last = 3, 4 do -- the bar ends the line, or not
        local xs = spacing.place(cols, 1, last, s, cols[1].starts)
        local white = xs[3] - cols[3].left - math.max(xs[1] - cols[1].half + 20, xs[2] + cols[2].half)
        T.check(white > 1 - 1e-6, ("long text in stanza %d on two reciting notes, up to column %d, s = %d: %.3f"):format(first, last, s, white))
      end
    end
    local xs = spacing.place(cols, 1, 4, 0, cols[1].starts)
    T.near(xs[3] - cols[3].left - xs[1] + cols[1].half - 20, xs[4] - 2.5 - xs[3] - cols[3].right, 1e-6, "the longest text decides the middle")
  end
  -- without a text, the reciting note is as any note
  xs, cols = sung({}, nil, 9)(1)
  T.check(not cols[2].lanes.recited and not xs.placed[2], "a reciting note without a text")
end

-- a sign after a melisma: the note after it stays at the same distance from the
-- syllable that holds the sign when the notes between them move apart
do
  local m = score()
  m:add_shorthand { notes = "g'", text = T.text(1) }
  m:add_shorthand { notes = "g' / a'", text = T.text(14) }
  local bar = m:add_bar { type = "minima" }
  m:add_syllable { bar = bar.id, text = T.text(0.9) }
  m:add_shorthand { notes = "a'", text = T.text(1) }
  assert(m:finish())
  local _, _, cols = layout.score(m, { width = 300, font = font })
  local tight = spacing.place(cols, 1, 5, 0, cols[1].starts)
  local natural = spacing.place(cols, 1, 5, 1, cols[1].starts)
  T.check(natural[3] - natural[2] > tight[3] - tight[2] + 0.5, "the notes of the melisma move apart")
  T.near(natural[5] - natural[2], tight[5] - tight[2], 1e-6, "the note after a sign that a melisma holds")
end

-- the best breaks for signs between syllables of unequal width, on one and two
-- lines of lyrics, and lines that end exactly at the margin
do
  local moved = 0
  for trial = 1, 40 do
    local m = score()
    local after = { [math.random(1, 3)] = true, [math.random(4, 6)] = true }
    for i = 1, 7 do
      m:add_note { id = "n" .. i, text = "g'", role = trial > 20 and after[i] and "recite" or nil }
      for stanza = 1, 1 + trial % 2 do
        m:add_syllable { note = "n" .. i, stanza = stanza, text = T.text(math.random() < 0.5 and 1 or math.random(4, 12)) }
      end
      if after[i] then
        local bar = m:add_bar { type = "minima" }
        if trial <= 30 then m:add_syllable { bar = bar.id, stanza = 1 + trial % 2, text = T.text(0.8, { source = "†", sign = "†" }) } end
      end
    end
    T.check(m:finish(), "signs between unequal syllables")
    local options = { width = 2000, font = font, hyphens = { T.text(0.5), T.text(0.5) } }
    local _, _, cols = layout.score(m, options)
    for _, column in ipairs(cols) do column.penalty = column.kind == "note" and math.random(0, 200) or 0 end
    local choice = { target = 34, starts = cols[1].starts, ragged_last = true }
    local lines, cost = breaking.choose(cols, choice), exhaustive(cols, choice)
    if T.check(lines, "signs between unequal syllables: breaks") then
      T.near(lines.cost, cost, 1e-6 * cost, "optimal breaks with signs, trial " .. trial)
      for i, line in ipairs(lines) do
        local xs, _, width = spacing.justify(cols, line[1], line[2], 34, cols[1].starts)
        if i < #lines and width > 34 + 1e-6 then T.check(false, "a line with signs passes the margin, trial " .. trial) end
        if i < #lines and line[2] > line[1] then T.near(width, 34, 1e-6, "a justified line with signs, trial " .. trial) end
        for k in pairs(xs.placed) do moved = moved + 1 T.check(k > line[1] and k < line[2], "a bar at the edge of a line has no middle") end
      end
    end
  end
  T.check(moved > 20, "bars with signs within a line: " .. moved)
end

-- repeat bars: the strokes and dots of each form, on five and four lines
do
  local dot = { left = 0.1, right = 0.5, top = 0.2, bottom = -0.2 }
  local wide = { thinBarlineThickness = 0.2, thickBarlineThickness = 0.6, barlineSeparation = 9, thinThickBarlineSeparation = 0.3, repeatBarlineDotSeparation = 0.1 }
  local function shape(name, options)
    options = options or {}
    options.defaults, options.dot = wide, dot
    local bar = T.check(bars.resolve(name, options), name)
    local list = {}
    for _, d in ipairs(bar.dots) do
      if d.y > 0 then list[#list + 1] = { d.x + dot.left, d.x + dot.right, ".5" } end
      local h = options.lines == 4 and 1 or 0.5
      T.near(math.abs(d.y), h, 1e-9, name .. ": the dots are in the spaces next to the centre")
    end
    for _, k in ipairs(bar.strokes) do list[#list + 1] = { k.x1, k.x2 } end
    table.sort(list, function(a, b) return a[1] < b[1] end)
    local out = {}
    for i, k in ipairs(list) do
      out[i] = (i > 1 and ("%.1f "):format(k[1] - list[i - 1][2]) or "") .. (k[3] and "o" or ("%.1f"):format(k[2] - k[1]))
    end
    T.near(bar.strokes[1].x1 + bar.strokes[#bar.strokes].x2, 0, 1e-9, name .. ": the strokes are centred")
    T.near(bar.ink_left, list[1][1], 1e-9, name .. ": left edge")
    T.near(bar.ink_right, list[#list][2], 1e-9, name .. ": right edge")
    return table.concat(out, " "), bar
  end
  T.equal(shape("repeat-end"), "o 0.1 0.2 0.3 0.6", "the end of a repeat")
  T.equal(shape("repeat-start"), "0.6 0.3 0.2 0.1 o", "the start of a repeat")
  T.equal(shape("repeat-both"), "o 0.1 0.2 0.3 0.6 0.3 0.2 0.1 o", "both")
  T.equal(shape("repeat-both", { variant = "end" }), "o 0.1 0.2 0.3 0.6", "the end of a divided bar")
  T.equal(shape("repeat-both", { variant = "start", lines = 4 }), "0.6 0.3 0.2 0.1 o", "the start of a divided bar")
  T.equal(shape("repeat-end", { lines = 4 }), "o 0.1 0.2 0.3 0.6", "four lines")
  local _, last = shape("repeat-end")
  T.near(bars.anchor(last, "center"), 0, 1e-9, "center leaves out the dots")
  T.near(bars.anchor(last, "ink-center"), -0.25, 1e-9, "ink-center includes the dots")
  T.near(bars.anchor(last, "left"), last.left, 1e-9, "left leaves out the dots")
  local _, first = shape("repeat-both", { variant = "start" })
  local _, both = shape("repeat-both")
  T.near(bars.anchor(both, "stroke(2)"), 0, 1e-9, "stroke(2) of repeat-both is the thick one")
  T.near(bars.anchor(first, "stroke(2)"), first.left + 0.3, 1e-9, "it keeps its number on the next line")
  T.near(bars.anchor(first, "stroke(3)"), first.right - 0.1, 1e-9, "and so does the thin one after it")
  T.near(bars.anchor(first, "stroke(1)"), first.left + 0.3, 1e-9, "a stroke of the other line gives way to the thick one")
  T.check(bars.new("short-repeat", { from = "-1", to = "1", style = "dotted" }, "repeat-both"), "a new repeat bar")
  local text, short = shape("short-repeat", { variant = "end" })
  T.equal(text .. " " .. short.from .. " " .. short.to .. " " .. short.strokes[1].style, "o 0.1 0.2 0.3 0.6 -1 1 dotted", "a new repeat bar divides too")
  local _, message = bars.new("bad", { strokes = "1" }, "repeat-end")
  T.check(message and message:find("cannot change the strokes of a repeat bar", 1, true), "the strokes of a repeat bar are fixed")
end

-- repeats that are not balanced
for text, expected in pairs {
  ["n E"] = "", ["n E n E"] = "", ["S n E n S n E"] = "", ["S n B n E"] = "", ["n B n E"] = "", ["n S n E | S n E"] = "",
  ["n S n"] = "b1 has no end", ["n S n S n E"] = "b1 has no end before", ["S n B n"] = "b2 has no end",
  ["n B"] = "b1 has no end", ["n S"] = "b1 has no end", ["E n"] = "b1 ends a repeat without", ["n S | E n"] = "b3 ends a repeat without",
  ["n S n B n"] = "b2 has no end", ["B n E"] = "b1 ends a repeat without", ["n E n S n"] = "b2 has no end",
} do
  local m, count = score(), 0
  for token in text:gmatch("%S") do
    if token == "n" then m:add_note { text = "g'" } else
      count = count + 1
      m:add_bar { id = "b" .. count, type = ({ S = "repeat-start", E = "repeat-end", B = "repeat-both", ["|"] = "maior" })[token] }
    end
  end
  T.check(m:finish(), "repeats that are not balanced are no error: " .. text)
  T.equal(#m.warnings, expected == "" and 0 or 1, "warnings for " .. text)
  if m.warnings[1] then
    local id, rest = expected:match("^(%S+) (.*)$")
    local message = m.warnings[1].message
    T.check(message:find("'" .. id .. "'", 1, true) and message:find(rest, 1, true), text .. ": " .. message)
  end
end

-- preferred distances: the ink of a repeat bar, with its dots, is centred between
-- the notes, also when the lyrics push them apart; at the start of a line, 2
-- before the bar and 2.2 after it. A break there costs as much as at a finalis.
do
  local function whites(build, width) -- of the last line
    local m = score()
    build(m)
    m:finish()
    local lines, _, cols = layout.score(m, { width = width or 90, font = font })
    local edges, out = {}, {}
    for _, op in ipairs(lines[#lines].ops) do
      if op.op == "glyph" then
        local box = font:box(op.name)
        edges[#edges + 1] = { op.x + box.left, op.x + box.right }
      elseif op.role == "bar" then edges[#edges + 1] = { op.x1, op.x2 } end
    end
    table.sort(edges, function(a, b) return a[1] < b[1] end)
    for i = 2, #edges do
      local white = edges[i][1] - edges[i - 1][2]
      if white > 0.45 then out[#out + 1] = ("%.2f"):format(white) end
    end
    return table.concat(out, " "), cols
  end
  for _, name in ipairs { "repeat-start", "repeat-end", "repeat-both", "finalis" } do
    for _, width in ipairs { 0.8, 20 } do
      local text, cols = whites(function(m)
        m:add_shorthand { notes = "g'", text = T.text(width) }
        m:add_bar { type = name }
        m:add_shorthand { notes = "g'", text = T.text(width) }
      end)
      local _, before, after = text:match("^(%S+) (%S+) (%S+)$")
      T.check(before == after and (width > 1 and tonumber(before) > 4 or before == "2.10"), name .. " is centred with its dots: " .. text)
      T.equal(cols[2].penalty, 0, "the cost of a break at " .. name)
    end
  end
  T.equal((whites(function(m)
    m:add_bar { type = "repeat-start" }
    m:add_shorthand { notes = "g'", text = T.text(0.8) }
  end)), "2.00 2.20", "a repeat at the start of a score")
  for _, name in ipairs { "repeat-start", "repeat-both" } do
    for _, key in ipairs { 0, 1 } do
      local text = whites(function(m)
        for _ = 1, 8 do m:add_shorthand { notes = "g'", text = T.text(0.8) } end
        if key ~= 0 then m:set_key(key) end
        m:add_bar { type = name }
        m:add_shorthand { notes = "g'", text = T.text(0.8) }
      end, 38)
      T.equal(text, key == 0 and "2.00 2.20" or "0.50 2.00 2.20", name .. " at the start of a new line")
    end
    -- another bar after the one that opens the line
    T.equal((whites(function(m)
      for _ = 1, 8 do m:add_shorthand { notes = "g'", text = T.text(0.8) } end
      m:add_bar { type = name }
      m:add_bar { type = "maior" }
      m:add_shorthand { notes = "g'", text = T.text(0.8) }
    end, 38)), "2.00 2.00 2.20", name .. " and another bar at the start of a new line")
  end
  -- clef and signature: both before a bar that starts a repeat, around the others
  for text, expected in pairs {
    ["repeat-start"] = "2.10 0.50 1.00 2.10", ["repeat-both"] = "2.10 0.50 1.00 2.10", ["repeat-end"] = "2.10 1.00 1.00 2.10",
    ["repeat-end repeat-start"] = "2.00 1.00 1.00 1.00 2.20", ["maior repeat-both"] = "2.00 1.00 0.50 1.00 2.20",
    ["minima repeat-start"] = "2.00 1.00 0.50 1.00 2.20", ["virgula repeat-start"] = "2.00 1.00 0.50 1.00 2.20",
  } do
    for _, written_first in ipairs { true, false } do
      T.equal((whites(function(m)
        m:add_shorthand { notes = "g'", text = T.text(0.8) }
        if written_first then m:set_clef("bass") m:set_key("1") end
        for name in text:gmatch("%S+") do m:add_bar { type = name } end
        if not written_first then m:set_clef("bass") m:set_key("1") end
        m:add_shorthand { notes = "d", text = T.text(0.8) }
      end)), "2.00 " .. expected, "clef and signature at " .. text)
    end
  end
  for before, expected in pairs { minima = "1.50", minimis = "1.50", virgula = "1.00", maior = "1.00" } do
    T.equal((whites(function(m)
      m:add_shorthand { notes = "g'", text = T.text(0.8) }
      m:add_bar { type = before }
      m:set_key("1")
      m:add_bar { type = "repeat-both" }
      m:add_shorthand { notes = "g'", text = T.text(0.8) }
    end)), "2.00 2.00 " .. expected .. " 1.00 2.20", "a signature between " .. before .. " and repeat-both")
  end
  -- naturals too: flats before, no signs after
  for _, name in ipairs { "repeat-both", "repeat-start", "repeat-end" } do
    local m = score()
    m:set_key("-2")
    m:add_shorthand { notes = "g'", text = T.text(0.8) }
    m:set_key("0")
    m:add_bar { type = name }
    m:add_shorthand { notes = "g'", text = T.text(0.8) }
    m:finish()
    local order = {}
    for _, op in ipairs(layout.score(m, { width = 200, font = font })[1].ops) do
      if op.role == "key-change" then T.equal(op.name, "accidentalNatural", "a natural at " .. name) order[#order + 1] = { op.x, "natural" }
      elseif op.role == "bar" then order[#order + 1] = { op.x1, "stroke" } end
    end
    table.sort(order, function(a, b) return a[1] < b[1] end)
    for i, item in ipairs(order) do order[i] = item[2] end
    local strokes = ("stroke "):rep(name == "repeat-both" and 3 or 2)
    T.equal(table.concat(order, " ") .. " ", name == "repeat-end" and strokes .. "natural natural " or "natural natural " .. strokes, "naturals at " .. name)
  end
  -- on the tightest line that holds it all, 0.5 before the dots
  local low, high, white = 5, 30, nil
  for _ = 1, 30 do
    local m = score()
    m:add_shorthand { notes = "g' a' b'", text = T.text(0.8) }
    m:add_bar { type = "repeat-end" }
    m:finish()
    local width = (low + high) / 2
    local lines = layout.score(m, { width = width, font = font, ragged_last = false })
    if lines and #lines == 1 then
      high = width
      local note, dot = 0, nil
      for _, op in ipairs(lines[1].ops) do
        if op.role == "note" then note = math.max(note, op.x + 1.18) elseif op.role == "repeat-dot" then dot = op.x end
      end
      white = dot - note
    else low = width end
  end
  T.near(white, 0.5, 1e-3, "before the dots on the tightest line")
end

-- the ends of the lines at a repeat
do
  -- a single bar unless a visible bar, and not only a virgula, ends the line already
  bars.new("full-custom", { from = "-3", to = "2" }, "minima")
  bars.new("short-custom", { from = "-1", to = "1" }, "maior")
  bars.new("own-virgula", {}, "virgula")
  bars.new("nothing", { strokes = "0" }, "minima")
  bars.new("short-start", { from = "-1", to = "1.5", style = "dotted" }, "repeat-start")
  for before, single in pairs {
    [""] = true, maior = false, finalis = false, ["maior-dotted"] = false, final = false, ["repeat-end"] = false, ["full-custom"] = false,
    minor = false, minima = false, minimis = false, ["dominican(2)"] = false, ["short-custom"] = false, ["short-start"] = false,
    virgula = true, ["own-virgula"] = true, invisible = true, nothing = true, ["virgula invisible"] = true, ["virgula virgula"] = true,
    ["maior invisible"] = false, ["finalis minima"] = false, ["maior virgula"] = false, ["minima virgula"] = false, ["virgula minima"] = false,
  } do
    local m = score()
    for _ = 1, 8 do m:add_shorthand { notes = "g'", text = T.text(0.8) } end
    for name in before:gmatch("%S+") do m:add_bar { type = name } end
    local bar = m:add_bar { type = "repeat-start" }
    m:add_mark { bar = bar.id, affinity = "end", side = "above", text = T.text(1) }
    m:add_mark { bar = bar.id, affinity = "start", side = "below", text = T.text(1) }
    m:add_syllable { bar = bar.id, text = T.text(1) }
    m:add_shorthand { notes = "g'", text = T.text(0.8) }
    m:finish()
    local lines = layout.score(m, { width = 40, font = font })
    T.equal(#lines, 2, "a repeat-start after '" .. before .. "' begins a line")
    local variants, marks = {}, { 0, 0 }
    for i, system in ipairs(lines) do
      for _, op in ipairs(system.ops) do
        if op.role == "mark" or op.role == "syllable" and op.bar then marks[i] = marks[i] + 1 end
        if op.role == "bar" and op.id == bar.id then
          variants[#variants + 1] = i .. op.variant
          if op.variant == "single" then
            T.near(op.x2 - op.x1, defaults.thinBarlineThickness, 1e-9, "the single bar is thin")
            T.near(op.x2, system.width, 1e-9, "the single bar ends the staff")
          end
        end
      end
    end
    T.equal(table.concat(variants, " "), (single and "1single " or "") .. "2start 2start", "the bars at a line break, after '" .. before .. "'")
    T.equal(marks[1] .. " " .. marks[2], "0 3", "the marks and the text of a repeat-start stay with it")
  end
  -- the single bar has the ends and the style of its type
  local short = bars.resolve("short-start", { defaults = defaults, variant = "single" })
  T.equal(#short.strokes .. " " .. short.from .. " " .. short.to .. " " .. short.strokes[1].style .. " " .. #short.dots, "1 -1 1.5 dotted 0", "a custom single bar")

  -- texts that reach further than the bar that ends the line, or than its start
  for _, name in ipairs { "repeat-start", "repeat-both" } do
    local reached = 0
    for width = 24, 60, 0.5 do
      local m = score()
      for i = 1, 10 do
        m:add_shorthand { notes = "g'", text = T.text(i % 5 == 0 and 12 or 1, { continues = i == 5 }) }
        if i % 5 == 0 then m:add_bar { type = name } end
      end
      m:add_shorthand { notes = "g'", text = T.text(1) }
      m:finish()
      for i, system in ipairs(layout.score(m, { width = width, font = font, hyphens = { T.text(0.5) } }) or {}) do
        for _, op in ipairs(system.ops) do
          if op.role == "syllable" or op.role == "hyphen" then
            T.check(op.x + op.text.width <= system.width + 1e-6, ("%s, width %g, line %d: a text ends inside the line"):format(name, width, i))
            if op.role == "hyphen" and op.x + op.text.width > system.width - 0.2 then reached = reached + 1 end
          end
        end
      end
    end
    T.check(reached > 0, "a hyphen of a divided word ends the line before " .. name)
  end

  -- an invisible bar after the small division that ends the line: it is 2.0 from
  -- the courtesy signs, or from the division if they are before it, as the division
  -- is from the last note, and the staff ends there. One factor stretches these
  -- distances and the 3.3 between words; those around the signs do not stretch
  for change, expected in pairs {
    clef = { 2, "1.00", 2 }, key = { 2, "1.50", 2 }, both = { 2, "1.00", "1.50", 2 },
  } do
    for width = 34, 46, 4 do
      local m = score()
      for _ = 1, 6 do m:add_shorthand { notes = "g'", text = T.text(0.8) } end
      if change ~= "key" then m:set_clef("bass") end
      if change ~= "clef" then m:set_key("1") end
      for _, name in ipairs { "minima", "invisible", "repeat-start" } do m:add_bar { type = name } end
      for _ = 1, 6 do m:add_shorthand { notes = "d", text = T.text(0.8) } end
      m:finish()
      local label = ("minima, invisible, repeat-start, change: %s, width %g"):format(change, width)
      local lines = layout.score(m, { width = width, font = font, ragged_last = false })
      if T.equal(lines and #lines, 2, label .. ": lines") then
        local ink = {}
        for _, op in ipairs(lines[1].ops) do
          if op.role == "bar" then ink[#ink + 1] = { op.x1, op.x2 }
          elseif op.role == "note" or op.role == "clef-change" or op.role == "key-change" then
            local box, size = font:box(op.name), op.scale or 1
            ink[#ink + 1] = { op.x + box.left * size, op.x + box.right * size }
          end
        end
        table.sort(ink, function(a, b) return a[1] < b[1] end)
        ink[#ink + 1] = { width, width }
        local stretched, fixed = { 3.3, 3.3, 3.3, 3.3, 3.3 }, {}
        for i, white in ipairs(expected) do
          if type(white) == "string" then fixed[5 + i] = tonumber(white) else stretched[5 + i] = white end
        end
        T.equal(#ink, 7 + #expected - 1, label .. ": what the line has")
        -- the factor is what the line leaves for the whites that stretch
        local room, total = width - ink[1][1], 0
        for i = 1, #ink - 1 do
          room = room - (ink[i][2] - ink[i][1]) - (fixed[i] or 0)
          total = total + (stretched[i] or 0)
        end
        for i = 1, #ink - 1 do
          T.near(ink[i + 1][1] - ink[i][2], fixed[i] or stretched[i] * room / total, 1e-5, ("%s: white %d"):format(label, i))
        end
      end
    end
  end

  -- a text under the small division that ends the line keeps room for the hyphen
  -- before it: its width and 0.12 on both sides, and not the 0.9 between two words
  for _, hyphen_width in ipairs { 0.5, 1.5 } do
    local seen, least = 0, math.huge
    for width = 24, 40, 0.5 do
      local m = score()
      for i = 1, 4 do m:add_shorthand { notes = "g'", text = T.text(i == 4 and 12 or 1, { continues = i == 4 }) } end
      m:set_key("2")
      m:add_bar { id = "b", type = "minima" }
      m:add_syllable { bar = "b", text = T.text(6) }
      m:add_bar { type = "repeat-start" }
      for _ = 1, 4 do m:add_shorthand { notes = "g'", text = T.text(1) } end
      m:finish()
      for _, system in ipairs(layout.score(m, { width = width, font = font, hyphens = { T.text(hyphen_width) } }) or {}) do
        local hyphen, mark, courtesy, syllable
        for _, op in ipairs(system.ops) do
          if op.role == "syllable" and op.bar then mark = op elseif op.role == "syllable" then syllable = op elseif op.role == "hyphen" then hyphen = op elseif op.role == "key-change" then courtesy = op.courtesy end
        end
        if hyphen and mark and courtesy then
          seen = seen + 1
          local label, ends = ("width %g, hyphen %g: "):format(width, hyphen_width), syllable.x + 12
          least = math.min(least, mark.x - ends)
          T.near(hyphen.x - ends, mark.x - hyphen.x - hyphen_width, 1e-6, label .. "the hyphen is in the middle")
        end
      end
    end
    T.check(seen > 0, "a text under a minima that ends the line")
    T.near(least, hyphen_width + 0.24, 1e-6, ("the least white before a text under a minima, with a hyphen of %g"):format(hyphen_width))
  end

  -- a text under a divided repeat-both stays with its end, and both lines leave it
  -- the same room
  do
    local m = score()
    for _ = 1, 8 do m:add_shorthand { notes = "g'", text = T.text(0.8) } end
    m:add_shorthand { notes = "repeat-both", text = T.text(1, { height = 6 }) }
    m:add_shorthand { notes = "g'", text = T.text(0.8) }
    m:finish()
    local lines = layout.score(m, { width = 38, font = font })
    local found = {}
    for number, system in ipairs(lines) do
      for _, op in ipairs(system.ops) do
        if op.role == "syllable" then
          T.check(op.y + 6 <= -2.7 + 1e-6, "a tall text stays under the staff")
          if op.bar then found[#found + 1] = number .. " " .. op.variant end
        end
      end
    end
    T.equal(#lines .. ": " .. table.concat(found, ", "), "2: 1 end", "the text under a divided repeat-both")
  end

  -- a line never has only the end of a repeat, even if the music fits in no other way
  local m = score()
  m:add_bar { type = "repeat-both" }
  m:add_shorthand { notes = "g'", text = T.text(0.8) }
  m:finish()
  T.check(layout.score(m, { width = 10.7, font = font }) and not layout.score(m, { width = 9.8, font = font }), "no line break before the first note")
end

-- the part of a phrasing slur after a break begins beyond the bar that opens the
-- line and goes on from there without a hook around it
for _, side in ipairs { "below", "above" } do
  for _, name in ipairs { "repeat-start", "repeat-both", "repeat-start minima", "repeat-both maior" } do
    for _, notes in ipairs { "d'' e'' d'' / e'' d'' e''", "b' c'' b' / c'' b' c''", "g' a' g' / a' g' a'", "d' e' d' / e' d' e'" } do
      local m, count = score(), 0
      local function add(text)
        for group in (text .. "/"):gmatch("(.-)/") do
          for note in group:gmatch("%S+") do
            count = count + 1
            m:add_note { id = "n" .. count, text = note, neume = text .. group }
          end
        end
      end
      add("g' a' g' / a' b' c''")
      for bar in name:gmatch("%S+") do m:add_bar { type = bar } end
      add(notes)
      m:add_syllable { note = "n1", last = "n" .. count, text = T.text(1) }
      m:add_bar { type = "repeat-end" }
      T.check(m:finish(), "a melisma over a repeat")
      local lines = layout.score(m, { width = 28, font = font, melisma_slur = side, ragged_last = false })
      local label = ("the slur %s after %s, %s"):format(side, name, notes)
      T.equal(#lines, 2, label .. ": lines")
      local sign = side == "below" and -1 or 1
      for _, op in ipairs(lines[2].ops) do
        if op.role == "phrasing-slur" then
          local start, finish = sign * (op.outer[2] + op.inner[2]) / 2, sign * (op.outer[8] + op.inner[8]) / 2
          local furthest = side == "below" and -op.bottom or op.top
          T.check(op.cut_left and start >= 2, ("%s: it begins at %.2f"):format(label, start))
          T.check(furthest - math.max(start, finish) < 1.5, ("%s: it goes %.2f beyond its ends"):format(label, furthest - math.max(start, finish)))
        end
      end
    end
  end
end

-- the width with one more column is the width after placing it
for _ = 1, 300 do
  local function column()
    local out = { lanes = {}, body = math.random() * 2, gap = math.random() * 3, room = math.random() < 0.5 and math.random() * 3 or nil,
      ending = math.random() < 0.5 and math.random() * 3 or nil, lead = math.random(), reach = math.random() * 6 }
    for lane = 1, 3 do
      if math.random() < 0.6 then out.lanes[lane] = { left = math.random() * 4, right = math.random() * 9, tail = math.random(), pad = 0.4 } end
    end
    return out
  end
  local state = spacing.start(math.random() * 2, { 1 })
  for _ = 1, math.random(4) do spacing.advance(state, column()) end
  local extra = column()
  local width = spacing.width_with(state, extra)
  spacing.advance(state, extra)
  T.near(width, spacing.width(state), 1e-9, "the width with one more column")
end

-- a part that ends a line may be too wide where the whole bar, and more music after it, fits
do
  local cols = columns { 0, 0, 0 }
  local wide = setmetatable({ lanes = { staff = { left = 0.59, right = 20, pad = 0.4 } } }, { __index = cols[2] })
  cols[2].split = { closing = { first = 2, last = 2, [2] = wide }, opening = { [2] = cols[2] } }
  local lines = breaking.choose(cols, { target = 12, starts = { staff = 4 }, ragged_last = true })
  T.check(lines and #lines == 1 and lines[1][2] == 3, "a longer line fits where the break does not")
end

-- a line that ends with other columns before the divided bar: its width counts
-- from the first of them
do
  local cols = columns { 0, 0, 0, 0 }
  local wide = setmetatable({ lanes = { staff = { left = 0.59, right = 3, pad = 0.4 } }, room = 3 }, { __index = cols[2] })
  cols[2].penalty, cols[2].keep = nil, true
  cols[3].split = { closing = { first = 2, last = 2, [2] = wide }, opening = { [3] = cols[3] } }
  local first = select(2, spacing.place({ cols[1], wide }, 1, 2, 0, { staff = 4 }))
  local second = select(2, spacing.place(cols, 3, 4, 0, { staff = 4 }))
  local least = math.max(first, second)
  T.check(first > second, "the case has a wide first line")
  local lines = breaking.choose(cols, { target = least + 1e-3, starts = { staff = 4 }, ragged_last = true })
  T.check(lines and lines[1][2] == 2 and lines[1].columns[2] == wide, "the line fits with its own columns")
  lines = breaking.choose(cols, { target = least - 1e-2, starts = { staff = 4 }, ragged_last = true })
  T.check(not lines or lines[1][2] ~= 2, "and not when they are too wide")
end

-- random scores with repeats, against an account kept here: what each line has,
-- in order, with the white before it, and the marks
do
  local thin, thick, apart, dots = "thin", "thick", 0.4, "dots"
  local forms = {
    ["end"] = { dots, thin, thick }, start = { thick, thin, dots }, both = { dots, thin, thick, thin, dots }, single = { thin },
    maior = { thin }, finalis = { thin, thin }, minima = { thin }, minimis = { thin }, minor = { thin }, ["dominican(2)"] = { thin },
    ["short-custom"] = { thin }, invisible = {}, nothing = {}, virgula = { "comma" }, ["own-virgula"] = { "comma" },
  }
  local widths = { thin = 0.16, thick = 0.5 }
  local others = { "maior", "finalis", "minima", "minimis", "minor", "dominican(2)", "short-custom", "invisible", "nothing", "virgula", "own-virgula" }
  local comma, small = { virgula = true, ["own-virgula"] = true }, { minima = true, minimis = true }
  local hidden_bar = { invisible = true, nothing = true }
  local full = { maior = true, finalis = true, ["end"] = true, start = true, both = true }
  -- after the random ones: every small division before the start of a repeat, with
  -- every change, within a line and at a break
  local plans = {}
  for _, division in ipairs { "minimis", "minima", "minor", "dominican(2)", "short-custom", "virgula", "own-virgula", "invisible", "nothing" } do
    for _, tail in ipairs { "none", "virgula", "own-virgula", "invisible" } do
      for _, change in ipairs { "none", "clef", "key", "both", "naturals" } do
        for _, opener in ipairs { "start", "both" } do
          for _, breaks in ipairs { true, false } do
            for _, written_first in ipairs { true, false } do
              if change ~= "none" or written_first then
                plans[#plans + 1] = {
                  bars = tail == "none" and { division, opener } or { division, tail, opener }, breaks = breaks, change = change,
                  written = written_first and 1 or tail == "none" and 2 or 3,
                }
              end
            end
          end
        end
      end
    end
  end
  local clefs = { treble = "gClef", bass = "fClef", alto = "cClef" }
  local seen = {}
  local function count(what) seen[what] = (seen[what] or 0) + 1 end
  -- one set of breaks, each line as a list of columns of its own
  local function best_cost(cols, target, ragged)
    local places, note = {}, false
    for k = 1, #cols - 1 do
      note = note or cols[k].kind == "note" -- no line has only bars
      if cols[k].penalty and note then places[#places + 1] = k end
    end
    if #places > 7 then return nil end
    local best = math.huge
    for mask = 0, 2 ^ #places - 1 do
      local cost, line, starts = 0, {}, cols[1].starts
      local opening = {}
      local place = 1
      for k = 1, #cols do
        local ends = k == #cols
        if places[place] == k then
          ends = (mask >> (place - 1)) & 1 == 1
          place = place + 1
        end
        local column = opening[k] or cols[k]
        if ends and cols[k].split then
          column = nil
          local closing = cols[k].split.closing
          for j = closing and closing.first or k, closing and closing.last or k - 1 do
            line[#line + 1 - math.max(k - j, 0)] = setmetatable({ penalty = false, split = false, keep = false }, { __index = closing[j] })
          end
        end
        if column then line[#line + 1] = setmetatable({ penalty = false, split = false, keep = false }, { __index = column }) end
        if ends then
          line[1].starts = starts
          local found = breaking.choose(line, { target = target, ragged_last = k == #cols and ragged })
          if not found then cost = math.huge break end
          cost = cost + (math.sqrt(found.cost) + (k == #cols and 0 or cols[k].penalty)) ^ 2
          line, opening = {}, {}
          if k < #cols then
            if cols[k].split then
              opening = cols[k].split.opening
              line[1] = setmetatable({ penalty = false }, { __index = opening[k] })
              starts = opening[k].starts
            else starts = cols[k + 1].starts end
          end
        end
      end
      best = math.min(best, cost)
    end
    return best
  end

  for trial = 1, 500 + #plans do
    local plan = plans[trial - 500]
    local m, total = score(), plan and 6 or math.random(3, 14)
    local gaps, notes, clef, key = {}, {}, "treble", 0
    local groups = 0
    local first_of_syllable, syllables = 1, {}
    for i = 1, total + 1 do
      local gap = { bars = {} }
      local before_clef, before_key = clef, key
      local kinds = {}
      if plan then
        kinds = i == 4 and plan.bars or i == 2 and plan.change == "naturals" and { "maior" } or {}
      elseif (i > 1 or trial % 4 == 0) and math.random() < 0.6 then
        for turn = 1, math.random() < 0.6 and 1 or math.random(2, 3) do
          kinds[turn] = math.random() < 0.7 and ({ "start", "end", "both" })[math.random(3)] or others[math.random(#others)]
        end
      end
      if #kinds > 0 then
        for turn, kind in ipairs(kinds) do
          local bar = m:add_bar { type = (kind == "start" or kind == "end" or kind == "both") and "repeat-" .. kind or kind }
          bar.shape, bar.expected = kind, {}
          gap.bars[turn] = bar
          for _ = 1, not plan and math.random() < 0.5 and math.random(2) or 0 do
            local side = ({ "above", "below", "lyrics" })[math.random(3)]
            local text, mark = T.text(math.random(1, 9)), nil
            if side == "lyrics" and not bar.syllables then
              m:add_syllable { bar = bar.id, text = text }
              mark = { side = side, affinity = "end", align = "center", text = text }
            else
              mark = m:add_mark {
                bar = bar.id, side = side == "lyrics" and "above" or side, affinity = ({ "end", "start", "both" })[math.random(3)],
                align = ({ "center", "ink-center", "left", "right" })[math.random(4)], text = text,
              }
            end
            bar.expected[#bar.expected + 1] = mark
          end
          if plan and i == 2 then key = 2 m:set_key(key) end
          if plan and i == 4 and turn == plan.written then
            if plan.change == "clef" or plan.change == "both" then clef = "bass" m:set_clef(clef) end
            if plan.change == "key" or plan.change == "both" then key = 1 m:set_key(key) end
            if plan.change == "naturals" then key = 0 m:set_key(key) end
          end
          if not plan and i > 1 and math.random() < 0.3 then clef = ({ "treble", "bass", "alto" })[math.random(3)] m:set_clef(clef) end
          if not plan and i > 1 and math.random() < 0.3 then key = math.random(0, 3) m:set_key(key) end
        end
      end
      if clef ~= before_clef then gap.clef = clef end
      if key ~= before_key then gap.key = key end
      -- where a line break falls, and the bar that the signs go with
      local at
      for j, bar in ipairs(gap.bars) do if bar.shape == "start" or bar.shape == "both" then at = j end end
      local visible -- the last one, before the start of a repeat if there is one
      for j, bar in ipairs(gap.bars) do
        if not hidden_bar[bar.shape] and (not at or j < at) then
          visible = j
          gap.ended = gap.ended or not comma[bar.shape]
        end
      end
      gap.at, gap.carrier = i > 1 and i <= total and at or nil, visible
      if at then
        -- any bar but a virgula ends the line before a repeat-start; else a single bar does
        local both = gap.bars[at].shape == "both"
        gap.single = not both and not gap.ended
        gap.last_carrier = (both or gap.single) and at or visible
        -- within the line, the signs stay at a bar of full height
        if both or not (visible and full[gap.bars[visible].shape]) then gap.carrier = at end
      end
      gap.last_carrier = gap.last_carrier or gap.carrier
      gaps[i] = gap
      if i <= total then
        local starts = i == 1 or math.random() < 0.6
        if starts and i > 1 then syllables[#syllables + 1] = { first_of_syllable, i - 1 } first_of_syllable = i end
        if starts or #gap.bars > 0 or math.random() < 0.4 then groups = groups + 1 end
        local y = math.random(-8, 8)
        local step = pitch.clefs[clef].center + y
        local octave, sign = step // 7 - 3, math.random() < 0.3
        m:add_note {
          id = "n" .. i, neume = "g" .. groups, text = ("cdefgab"):sub(step % 7 + 1, step % 7 + 1) .. (sign and "eses" or "")
            .. (octave > 0 and ("'"):rep(octave) or (","):rep(-octave)),
        }
        notes[i] = { clef = clef, key = key, y = y / 2 }
      end
    end
    syllables[#syllables + 1] = { first_of_syllable, total }
    for _, item in ipairs(syllables) do
      m:add_syllable { note = "n" .. item[1], last = "n" .. item[2], text = T.text(math.random() < 0.2 and 7 or 0.8, { continues = math.random() < 0.5 }) }
    end
    T.check(m:finish(), "random repeats: " .. tostring(m.errors[1] and m.errors[1].message))
    local width = trial % 7 == 0 and 500 or trial % 5 == 0 and 13 + math.random() * 12 or 30 + math.random() * 45
    local ragged = trial % 2 == 0
    local options = { font = font, hyphens = { T.text(0.5) }, ragged_last = ragged, melisma_groups = 2 }
    local function engrave(w)
      return layout.score(m, setmetatable({ width = w }, { __index = options }))
    end
    local systems, why, cols = engrave(width)
    if plan then
      options.ragged_last, ragged = plan.breaks, plan.breaks
      local function divided()
        for number, system in ipairs(systems or {}) do
          for _, op in ipairs(system.ops) do
            if op.role == "note" then
              if number > 1 and op.id == "n4" then return true end
              break
            end
          end
        end
        return false
      end
      width = plan.breaks and 16 or 100
      repeat
        width = width + 0.7
        systems, why, cols = engrave(width)
      until divided() or not plan.breaks or width > 60
      T.equal(divided(), plan.breaks, ("%s, change: %s: a break"):format(table.concat(plan.bars, " "), plan.change))
      count(plan.breaks and "a small division at a break" or "a small division in the line")
    end
    local all = cols or select(3, engrave(2000))
    local cost = best_cost(all, width, ragged)
    if cost then
      T.equal(systems ~= nil, cost < math.huge, ("repeats, trial %d: only music that does not fit is refused"):format(trial))
      if systems then
        count("optimal")
        T.near(breaking.choose(cols, { target = width, ragged_last = ragged }).cost, cost, 1e-6 * cost, "optimal breaks with repeats, trial " .. trial)
      else count("refused") end
    end
    local done = systems and 0 or total
    for number, system in ipairs(systems or {}) do
      local label = ("repeats, trial %d, line %d"):format(trial, number)
      local found, marks, curves, heads, hyphens, texts = {}, {}, {}, 0, 0, {}
      for _, op in ipairs(system.ops) do
        local box = op.op == "glyph" and font:box(op.name)
        local size = op.scale or 1
        local item = box and { x1 = op.x + box.left * size, x2 = op.x + box.right * size, y1 = op.y + box.bottom * size, y2 = op.y + box.top * size } or op
        if op.role == "bar" then
          found[#found + 1] = { text = (box and "comma" or op.x2 - op.x1 > 0.3 and thick or thin) .. " " .. op.id, x1 = item.x1, x2 = item.x2, y1 = item.y1, y2 = item.y2, variant = op.variant, bar = true }
        elseif op.role == "repeat-dot" then
          T.equal(math.abs(op.y), 0.5, label .. ": height of a dot")
          if op.y > 0 then found[#found + 1] = { text = dots .. " " .. op.id, x1 = item.x1, x2 = item.x2, y1 = -0.7, y2 = 0.7, variant = op.variant, bar = true } end
        elseif op.role == "note" then
          heads = heads + 1
          found[#found + 1] = { text = "note " .. op.id, x1 = item.x1, x2 = item.x2 }
        elseif op.op == "glyph" then
          local last = found[#found]
          if op.role == "accidental" then found[#found + 1] = { text = "accidental", name = op.name, y = op.y, x1 = item.x1, x2 = item.x2 }
          elseif last and last.text == op.role then last.x1, last.x2 = math.min(last.x1, item.x1), math.max(last.x2, item.x2)
          else found[#found + 1] = { text = op.role, x1 = item.x1, x2 = item.x2, y1 = item.y1, y2 = item.y2 } end
          found[#found].glyph = op.name
        elseif op.op == "curve" then curves[#curves + 1] = op
        elseif op.role == "mark" or op.role == "syllable" and op.bar then marks[#marks + 1] = op
        elseif op.role == "hyphen" or op.role == "syllable" then texts[#texts + 1] = op end
      end
      table.sort(found, function(a, b) return a.x1 < b.x1 end)

      local wanted, wanted_marks = {}, {}
      local function want(text, before, least) wanted[#wanted + 1] = { text = text, before = before, least = least } end
      -- one bar, or a part of it; before: the least white before it
      local function want_bar(bar, before, exact, form)
        for j, piece in ipairs(forms[form or bar.shape]) do
          local inner = (piece == dots or wanted[#wanted].text:find(dots)) and 0.16 or apart
          if j == 1 then want(piece .. " " .. bar.id, before, not exact) else want(piece .. " " .. bar.id, inner) end
          wanted[#wanted].variant = form == "single" and form or (bar.shape == "start" or bar.shape == "end" or bar.shape == "both") and (form or bar.shape) or nil
        end
        for _, mark in ipairs(bar.expected) do
          if not form or form ~= "single" and mark.affinity == form or form ~= "single" and mark.affinity == "both" then wanted_marks[#wanted_marks + 1] = { mark = mark, bar = bar } end
        end
      end
      local first, last = done + 1, done + heads
      want("clef", nil)
      if notes[first].key ~= 0 then want("key", 0.5) end
      local shown = notes[first]
      local function gap_items(gap, from, to, position) -- position: "start", "end" or nil in the line
        local opens = position == "start" or #wanted > 0 and not wanted[#wanted].text:find("^note")
        local before, exact = opens and 2, opens -- what the last item asks for
        local after, near -- the shape of the last visible bar, and if nothing pushes the next one away
        local texts_under = 0 -- wide texts on the lyric line keep two bars apart
        for j = from, to do
          for _, mark in ipairs(gap.bars[j].expected) do
            if mark.side == "lyrics" then texts_under = texts_under + 1 end
          end
          local bar = gap.bars[j]
          local form = j == gap.at and (position == "start" and bar.shape == "both" and "start"
            or position == "end" and (bar.shape == "both" and "end" or bar.shape == "start" and "single")) or nil
          local shape = form or bar.shape
          local change = j == (position == "end" and gap.last_carrier or gap.carrier) and position ~= "start" and gap or {}
          local starts = shape == "start" or shape == "both"
          local white = after and 0.35 or 0.5
          if hidden_bar[shape] then
            want_bar(bar)
            exact, near = false, false
          else
            local clef, key = change.clef, change.key
            local first_sign = not comma[shape] and clef or starts and key
            if before == 2 and not opens then before, exact = 1, exact and texts_under < 2 end -- a signature, and the start of a repeat
            if first_sign then
              if after and (bar.shape == "start" or bar.shape == "both") then
                before, exact = not clef and small[after] and 1.5 or 1, near and texts_under < 2
              end
              if clef then
                want("clef-change", before or white, not exact)
                before, exact = 0.5, true
              end
              if key and starts then want("key-change", before or white, not exact) end
              before, exact = 1, true
            end
            want_bar(bar, before or white, exact, form)
            before, exact = nil, false
            if comma[shape] and clef then
              want("clef-change", 1)
              before, exact = 1, true
            end
            if key and not starts then
              want("key-change", before and 0.5 or small[shape] and 1.5 or 1)
              before, exact = 2, true
            end
            after, near, opens = shape, true, false
          end
        end
        if after then return before or 0.5 end
      end
      for i = first, last + 1 do
        local gap = gaps[i]
        local before, exact = 2, true
        local opens, ends = i == first, i == last + 1
        if opens and i > 1 then
          if gap.at then
            count("a line begins with a repeat")
            if gap.bars[gap.at].shape == "both" then count("divided") end
            if gap.single then count(gap.clef and gap.key and "single bar and both signs" or "single bar") end
            gap_items(gap, gap.at, #gap.bars, "start")
            before, exact = 0.5, false
          end
        elseif opens then
          if #gap.bars > 0 then
            gap_items(gap, 1, #gap.bars)
            for _, bar in ipairs(gap.bars) do if not hidden_bar[bar.shape] then before = 0.5 end end
            exact = false
          end
        elseif ends then
          local to = last < total and gap.at or #gap.bars
          if to == gap.at and gap.bars[to].shape == "start" and not gap.single then to = to - 1 end
          gap_items(gap, 1, to, last < total and "end")
          if not gap.carrier then -- only invisible bars
            if gap.clef then want("clef-change", 2, true) end
            if gap.key then want("key-change", gap.clef and 0.5 or 2, not gap.clef) end
          end
        elseif #gap.bars > 0 then
          before = gap_items(gap, 1, #gap.bars) or 0.5
          exact = false
          if not gap.carrier and (gap.clef or gap.key) then -- only invisible bars
            if gap.clef then want("clef-change", 0.35, true) end
            if gap.key then want("key-change", gap.clef and 0.5 or 0.35, not gap.clef) end
            before, exact = gap.key and 2 or 1, true
          end
          if gap.at then count("a repeat in the line") end
          if #gap.bars > 1 and gap.at then count("several bars") end
        else before, exact = 0.3, false end
        if not ends then
          local here = found[#wanted + 1]
          if here and here.text == "accidental" then
            want("accidental", before, not exact)
            before, exact = sign_white(here.name, here.y), true
          end
          want("note n" .. i, before, not exact)
        end
      end
      local list, expected = {}, {}
      for i, item in ipairs(found) do list[i] = item.text end
      for i, item in ipairs(wanted) do expected[i] = item.text end
      if T.equal(table.concat(list, ", "), table.concat(expected, ", "), label .. ": what the line has") then
        for i, item in ipairs(wanted) do
          T.equal(found[i].variant, item.variant, label .. ": the variant of " .. item.text)
          if item.before then
            local white = found[i].x1 - found[i - 1].x2
            -- a wide mark or text moves the first note or bar
            local at_start = found[i - 1].text == "clef" or found[i - 1].text == "key"
            if item.least or at_start and item.text ~= "key" then T.check(white >= item.before - 1e-6, ("%s: %.3f before %s, and at least %.2f are needed"):format(label, white, item.text, item.before))
            else T.near(white, item.before, 1e-6, label .. ": white before " .. item.text) end
          end
        end
      end
      -- the end of the line
      local edge, white = found[#found], nil
      white = system.width - edge.x2
      local reached = false
      for _, op in ipairs(marks) do reached = reached or op.x + op.text.width > system.width - 1e-6 end
      for _, op in ipairs(texts) do reached = reached or op.x + op.text.width > system.width - 0.13 end
      local final, hidden = gaps[last + 1], nil
      hidden = final.bars[last < total and final.at and (final.bars[final.at].shape == "both" or final.single) and final.at
        or last < total and final.at and final.at - 1 or #final.bars]
      hidden = hidden and hidden_bar[hidden.shape]
      if edge.text:find("^note") then
        T.check(white >= 1 - 1e-6, label .. ": room after the last note")
      elseif not reached and not hidden then
        T.near(white, edge.bar and 0 or 0.5, 1e-6, label .. ": the end of the staff after " .. edge.text)
      end
      if number < #systems or not ragged then T.near(system.width, width, 1e-6, label .. ": justified") end
      -- each mark once on each part it belongs to, in its place on the bar
      T.equal(#marks, #wanted_marks, label .. ": marks")
      for _, op in ipairs(marks) do
        local x1, x2, ink1, ink2 = math.huge, -math.huge, math.huge, -math.huge
        for _, item in ipairs(found) do
          if item.bar and item.text:match("%S+$") == op.bar then
            ink1, ink2 = math.min(ink1, item.x1), math.max(ink2, item.x2)
            if not item.text:find(dots) then x1, x2 = math.min(x1, item.x1), math.max(x2, item.x2) end
          end
        end
        local mark
        for _, item in ipairs(wanted_marks) do if item.mark.text == op.text then mark = item.mark end end
        T.check(op.x >= -1e-6 and op.x + op.text.width <= system.width + 1e-6, label .. ": a mark is inside the line")
        if T.check(mark, label .. ": the mark belongs to this part") and x2 > x1 then
          local place = ({ center = (x1 + x2) / 2, ["ink-center"] = (ink1 + ink2) / 2, left = x1, right = x2 })[mark.align]
          T.near(op.x + op.text.width / 2, place, 1e-6, label .. ": a mark at " .. mark.align)
          count(mark.align .. " " .. mark.affinity)
        end
      end
      -- slurs keep away from strokes and dots
      for _, curve in ipairs(curves) do
        local least = math.huge
        for _, p in ipairs(sample(curve)) do
          for _, item in ipairs(found) do
            if item.bar then
              least = math.min(least, math.max(item.x1 - p[1], p[1] - item.x2, item.y1 - p[2], p[2] - item.y2))
            end
          end
        end
        if least < 0.5 then count("a slur near a bar") end
        T.check(least > 0.1, ("%s: a slur is %.3f from a bar"):format(label, least))
      end
      done = last
    end
    T.equal(done, total, ("repeats, trial %d: notes"):format(trial))
  end
  for what, least in pairs {
    optimal = 150, refused = 5, divided = 100, ["a line begins with a repeat"] = 200, ["single bar"] = 40, ["single bar and both signs"] = 5, ["a small division at a break"] = 600, ["a small division in the line"] = 600, ["a repeat in the line"] = 200,
    ["several bars"] = 50, ["ink-center start"] = 20, ["center both"] = 20, ["left end"] = 20,
  } do
    T.check((seen[what] or 0) >= least, ("too few cases with repeats: %s, %d"):format(what, seen[what] or 0))
  end
end

-- the liturgical signs: how they are recognised
for text, name in pairs { ["†"] = "dagger", ["*"] = "star", ["✠"] = "cross" } do
  T.equal((signs.whole(utf8.codepoint(text)) or {}).name, name, "a text that is only " .. text)
end
for _, text in ipairs { "℣", "+", "V", "‡" } do
  T.check(not signs.whole(utf8.codepoint(text)), text .. " is not a sign of one character")
end
for text, name in pairs {
  ["V/."] = "versicle", ["R/."] = "response", ["A/."] = "antiphon",
  ["A/B"] = false, ["V/,"] = false, ["v/."] = false, ["B/."] = false, ["V.."] = false,
} do
  local sign = signs.written(utf8.codepoint(text, 1, -1))
  T.equal(sign and sign.name or false, name, "the written form " .. text)
end
T.check(signs.signs.star.lyric and signs.signs.dagger.lyric and not signs.signs.cross.lyric, "the dagger and the star belong to the lyrics")
T.equal(signs.barred(0x2123).name, "versicle", "the character of the versicle")
T.equal(signs.barred(0x211F).name, "response", "the character of the response")
T.check(not signs.barred(0x2A), "the star has no stroke")
-- Gregorio's own places for Libertine, in ems, from gregoriotex-symbols.tex, with
-- the ink of the letters and of the strokes as measured in both fonts
local upright, slanted = { left = 0, right = 0.307 }, { left = -0.077, right = 0.371 }
for _, case in ipairs {
  { "versicle", 0.10, -0.001, 0.651, 0 }, { "response", 0.35, 0.011, 0.591, 0 }, { "antiphon", 0.30, 0.001, 0.691, 0 },
  { "versicle", 0.12, 0.108, 0.727, 0.2126 }, { "response", 0.38, 0.016, 0.574, 0.2126 }, { "antiphon", 0.35, 0.003, 0.667, 0.2126 },
  { "versicle", 0.14, 0, 0.700, 0 }, { "response", 0.45, 0.021, 0.711, 0 }, { "antiphon", 0.30, 0.001, 0.736, 0 },
  { "versicle", 0.18, 0.120, 0.797, 0.2126 }, { "response", 0.48, 0.025, 0.685, 0.2126 }, { "antiphon", 0.33, 0.001, 0.712, 0.2126 },
} do
  local name, wanted, left, right, slant = table.unpack(case)
  local place = signs.stroke_place(signs.signs[name], { left = left, right = right, height = 0.647 },
    slant > 0 and slanted or upright, slant, signs.stroke_size(0.647))
  T.near(place, wanted, 0.05, ("the stroke of the %s in Libertine, slant %.2f, width %.3f"):format(name, slant, right - left))
end
T.near(signs.stroke_size(0.683), 1.0556, 0.001, "the stroke grows with the capitals")
-- a sign that opens a text stays before the note
do
  local function place(options, role)
    local score = model.new { mode = "free" }
    score:add_note { id = "a", text = "g'", role = role }
    score:add_syllable { note = "a", text = T.text(8, { center = options.center, lead = options.lead }) }
    score:finish()
    local systems = assert(layout.score(score, {
      width = 100, font = font, centering = options.centering, bar_style = "gregorio", neume_style = "slur",
    }))
    for _, op in ipairs(systems[1].ops) do
      if op.role == "syllable" then return op.x, op.center end
    end
  end
  local x, note = place({ center = 5, lead = 3 })
  T.near(x, note - 5, 1e-6, "a sign before a syllable centred on its vowel")
  x, note = place({ center = 5, lead = 3, centering = "syllable" })
  T.near(x, note - 5.5, 1e-6, "a sign before a syllable centred as a whole")
  local plain, recited = place({ center = 5 }, "recite")
  x, note = place({ center = 5, lead = 3 }, "recite")
  T.near(note - x, recited - plain + 3, 1e-6, "a sign before the text of a reciting note")
end

-- alternative texts
do
  local alternative = require("utqueant.alternative")
  -- the syllables of each stanza, with a hyphen if the word continues; "|" is before the
  -- text of a bar. What a drawn sign gives is tested in alternative-signs.tex.
  local function sung(stanzas)
    local score = model.new {}
    for i, first in ipairs(stanzas[1] or { "a", "b" }) do
      if first:sub(1, 1) == "|" then
        score:add_bar { id = "e" .. i, type = "minima" }
      else
        score:add_note { id = "e" .. i, text = "g'" }
      end
    end
    for stanza, syllables in ipairs(stanzas) do
      for i, plain in ipairs(syllables) do
        if plain:sub(1, 1) == "|" then
          plain = plain:sub(2)
          if plain ~= "" then
            local sign = plain:match("†") or plain:match("%*")
            score:add_syllable { bar = "e" .. i, stanza = stanza, text = { plain = plain, sign = sign } }
          end
        else
          score:add_syllable { note = "e" .. i, stanza = stanza, text = { plain = plain:gsub("%-$", ""), continues = plain:sub(-1) == "-" } }
        end
      end
    end
    T.check(score:finish(), "the score of an alternative text: " .. ((score.errors[1] or {}).message or ""))
    return function(given, prefix) return alternative.text(score, given or "", prefix or "") end
  end
  T.equal(sung { { "Ky-", "", "ri-", "e" } }(), "Musical score: Kyrie", "a word with an empty syllable")
  T.equal(sung { { " a ", "b  c", "d-" } }("", "Score"), "Score: a b c d", "spaces in an alternative text")
  T.equal(sung { { "a-", "b", "c" }, {}, { "d", "e" } }(), "Musical score: 1. ab c 3. d e", "stanzas")
  T.equal(sung { { "1. a" }, { "2. b" } }(), "Musical score: 1. a 2. b", "stanzas with their own numbers")
  T.equal(sung {}(), "Musical score", "no lyrics")
  T.equal(sung { { "a" } }("", "Part :"), "Part : a", "a prefix with its own colon")
  T.equal(sung {}("", "Part :"), "Part", "a prefix with a colon and no lyrics")
  T.equal(sung {}("", ":"), "Musical score", "a prefix with only a colon")
  T.equal(sung { { "a" } }("", " :"), "Musical score: a", "a prefix with only a colon, and lyrics")
  T.equal(sung { { "a" } }("", "Score (organ)"), "Score (organ): a", "a prefix that ends with a bracket")
  -- in the syllable of a note, a star can only be in a box, as in \mbox{*}
  T.equal(sung { { "me-", "o,*", "**", "∗a" } }(), "Musical score: meo, a", "asterisks next to other text")
  T.equal(sung { { "a-", "*", "b", "?" } }(), "Musical score: a b ?", "an asterisk ends a word")
  -- the texts of bars
  T.equal(sung { { "fi-", "at", "|(*)", "Do", "|* ij.", "|†", "mi" } }(), "Musical score: fiat Do ij. mi", "daggers and asterisks under bars")
  T.equal(sung { { "a", "|℣.", "b", "|ij." } }(), "Musical score: a ℣. b ij.", "other texts under bars")
  T.equal(sung { { "a-", "|ij.", "|✠", "b-", "|iij.", "c", "d" } }(), "Musical score: abc ij. ✠ iij. d", "texts under bars that a word crosses")
  T.equal(sung { { "a-", "|ij." } }(), "Musical score: a ij.", "a text under a bar after an open word")
  T.equal(sung { { "|℣.", "a" } }(), "Musical score: ℣. a", "a text under a bar at the beginning")
  T.equal(sung { { "Tu", "|†", "es" }, { "Do-", "|", "mi" }, { "a", "|*", "b" } }(), "Musical score: 1. Tu es 2. Domi 3. a b", "a word that crosses the sign of another stanza")
  T.equal(sung { { "a" } }("  my\n text "), "my text", "the text of the user")
  T.equal(alternative.pdf_string("é)\\𝄞"), "<FEFF00E90029005CD834DD1E>", "PDF string")
  T.equal(alternative.pdf_string(""), "<FEFF>", "empty PDF string")
end

assert(loadfile(T.root .. "/tests/unit/breaks.lua"))(T, font)
assert(loadfile(T.root .. "/tests/unit/quilisma.lua"))(T, font)
assert(loadfile(T.root .. "/tests/unit/parts.lua"))(T, font)
assert(loadfile(T.root .. "/tests/unit/recite.lua"))(T, font)
assert(loadfile(T.root .. "/tests/unit/bar_places.lua"))(T, font)
assert(loadfile(T.root .. "/tests/unit/psalm_signs.lua"))(T, font)
assert(loadfile(T.root .. "/tests/unit/custos_extender.lua"))(T, font)
assert(loadfile(T.root .. "/tests/unit/measured.lua"))(T)
assert(loadfile(T.root .. "/tests/unit/beam.lua"))(T)
assert(loadfile(T.root .. "/tests/unit/ties_slurs.lua"))(T)
assert(loadfile(T.root .. "/tests/unit/tuplets.lua"))(T)
assert(loadfile(T.root .. "/tests/unit/timeline.lua"))(T)
assert(loadfile(T.root .. "/tests/unit/harmony.lua"))(T)

-- GABC
assert(loadfile(T.root .. "/tests/unit/gabc.lua"))(T)
assert(loadfile(T.root .. "/tests/unit/transcribe.lua"))(T, font)
assert(loadfile(T.root .. "/tests/unit/convert.lua"))(T)
assert(loadfile(T.root .. "/tests/unit/messages.lua"))(T)

T.finish("unit")
