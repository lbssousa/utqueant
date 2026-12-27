local T = dofile((os.getenv("UTQUEANT_ROOT") or ".") .. "/tests/lib.lua")
local json = require("utqueant.json")
local pitch = require("utqueant.pitch")
local bars = require("utqueant.bars")
local model = require("utqueant.model")
local spacing = require("utqueant.spacing")
local breaking = require("utqueant.breaking")
local layout = require("utqueant.layout")
local smufl = require("utqueant.smufl")
local vowels = require("utqueant.vowels")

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
for _, bad in ipairs { "h'", "g'3", "g'4x", "4", "", "g',", "<>" } do
  T.check(not pitch.parse(bad), "'" .. bad .. "' must be rejected")
end

-- bars: both ends, on five and four lines
local defaults = { thinBarlineThickness = 0.16, thickBarlineThickness = 0.5, barlineSeparation = 0.4, thinThickBarlineSeparation = 0.4 }
local function range(name, lines, style)
  local bar, message = bars.resolve(name, { lines = lines, style = style, defaults = defaults })
  return bar and bar.from, bar and bar.to, message
end
local expected = {
  { "minimis", 5, "gregorio", 2.25, 2.75 }, { "minimis", 5, "compact", 1.75, 2.25 },
  { "minima", 5, "gregorio", 1.5, 2.5 }, { "minor", 5, "gregorio", -1.5, 1.5 },
  { "minor", 5, "compact", -1, 1 }, { "maior", 5, "gregorio", -2, 2 }, { "finalis", 5, "gregorio", -2, 2 },
  { "minima", 4, "gregorio", 1, 2 }, { "maior", 4, "gregorio", -1.5, 1.5 },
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
    gClef = { bBoxSW = { 0, -2.6 }, bBoxNE = { 2.7, 4.4 } },
    breathMarkComma = { bBoxSW = { 0, 0 }, bBoxNE = { 0.6, 1 } },
  },
})
local function phrase(mark)
  local m = score()
  for i = 1, 8 do
    m:add_shorthand { notes = "g'", text = T.text(2 + i % 3) }
    if i == 4 then
      m:add_bar { id = "b", type = "minima" }
      if mark then m:add_mark { bar = "b", side = mark, text = T.text(5) } end
    end
  end
  m:finish()
  return m
end
for _, side in ipairs { "above", "lyrics-line(1)" } do
  for _, width in ipairs { 60, 45, 27.5, 24 } do
    local systems, problem = layout.score(phrase(side), { width = width, font = font })
    if T.check(systems, "layout at width " .. width .. ": " .. tostring(problem and problem.message)) then
      local seen = 0
      for _, system in ipairs(systems) do
        local notes, bar, mark = {}, nil, nil
        for _, op in ipairs(system.ops) do
          if op.role == "note" then notes[#notes + 1] = op.center end
          if op.role == "bar" then bar = (op.x1 + op.x2) / 2 end
          if op.role == "mark" then
            mark = op.x + op.text.width / 2
            seen = seen + 1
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
local none, problem = layout.score(phrase(), { width = 6, font = font })
T.check(not none and problem.message:find("staff spaces"), "music that cannot fit is reported")

T.finish("unit")
