-- The white between notes and bars in measured music: specification, section 5.
local T, font = ...
local model = require("utqueant.model")
local layout = require("utqueant.layout")

-- text: notes and |bars, as in "g'4 |single a'4". |single+3 has a text of width 3 under it.
-- Other tokens: key:2, meter:3/4, clef:bass, break:line
local function write(s, text, voice, span)
  for at, token in text:gmatch("()(%S+)") do
    local kind, value = token:match("^(%a+):(.+)$")
    local bar, under = token:match("^|([%a-]+)%+?(%d*)$")
    if bar then
      local id = under ~= "" and "bar" .. at or nil
      s:add_bar { id = id, type = bar, voice = voice, span = span }
      if id then s:add_syllable { bar = id, text = T.text(tonumber(under)) } end
    elseif kind == "break" then s:add_break {}
    elseif kind then s["set_" .. kind](s, value, { voice = voice })
    else s:add_note { text = (token:gsub("_", " ")), voice = voice } end
  end
end
local function options(extra, width)
  local o = { width = width or 200, font = font, system_sign = "none" }
  for k, v in pairs(extra or {}) do o[k] = v end
  return o
end
local function one(text, extra, width, mode)
  local s = model.new { mode = mode or "measured" }
  write(s, text)
  T.check(s:finish(), "a valid score: " .. text)
  return layout.score(s, options(extra, width))
end

-- The bars of a system, { left, right }: the white from the nearest ink of any staff. signs:
-- count the signs of a change as ink too
local glyphs = { note = true, rest = true, flag = true, dot = true, accidental = true }
local function whites(system, signs)
  local ink, bars = {}, {}
  for _, op in ipairs(system.ops) do
    if op.role == "bar" or op.role == "repeat-dot" then
      local x1, x2 = op.x1, op.x2
      if not x1 then local box = font:box(op.name); x1, x2 = op.x + box.left, op.x + box.right end
      bars[#bars + 1] = { x1 = x1, x2 = x2 }
    elseif op.role == "stem" or op.role == "leger" then ink[#ink + 1] = { op.x1, op.x2 }
    elseif op.op == "glyph" and (glyphs[op.role] or signs and op.role:match("%-change$")) then
      local box, scale = font:box(op.name), op.scale or 1
      ink[#ink + 1] = { op.x + box.left * scale, op.x + box.right * scale }
    end
  end
  table.sort(bars, function(a, b) return a.x1 < b.x1 end)
  local rows = {}
  for _, bar in ipairs(bars) do
    local last = rows[#rows]
    if last and bar.x1 - last.x2 < 0.6 then last.x2 = math.max(last.x2, bar.x2) else rows[#rows + 1] = { x1 = bar.x1, x2 = bar.x2 } end
  end
  for _, bar in ipairs(rows) do
    for _, item in ipairs(ink) do
      if item[1] + item[2] < bar.x1 + bar.x2 then bar.left = math.min(bar.left or math.huge, bar.x1 - item[2])
      else bar.right = math.min(bar.right or math.huge, item[1] - bar.x2) end
    end
  end
  return rows
end
local function gap(duration) return 0.65 + 1.85 * math.log(1 + duration / 0.20, 2) end
local function near(actual, expected, message) T.near(actual, expected, 1e-6, message) end

-- Each kind of ink, at natural distances
for _, case in ipairs {
  { "g'8", 1 / 8, "a flag" }, { "c''8", 1 / 8, "a flag down" }, { "b'32", 1 / 32, "a short note" }, { "c'4", 1 / 4, "a ledger line" },
  { "g'4.", 3 / 8, "a dot" }, { "g'2", 1 / 2, "a stem" }, { "a''1", 1, "a whole note with a ledger line" }, { "r4", 1 / 4, "a rest" },
  { "<c'_d'>4", 1 / 4, "a chord with a second" }, { "g'8 a'8", 1 / 8, "a beam" },
} do
  local bars = whites(assert(one("g'4 " .. case[1] .. " |single g'4"))[1])
  near(bars[1].left, math.max(2, 0.75 * gap(case[2])), "before a bar: " .. case[3])
end
for text, name in pairs {
  ["g'4"] = "a head", ["c''4"] = "a stem down", ["c'4"] = "a ledger line", ["fis'4"] = "an accidental", ["cis'4"] = "an accidental beside a ledger line",
  ["<cis'_e'>4"] = "a chord", r4 = "a rest",
} do
  near(whites(assert(one("g'4 |single " .. text .. " g'4"))[1])[1].right, 2, "after a bar: " .. name)
end

-- The options, and a least white larger than the preferred ones
do
  local text = "g'4 c'8 |single c'4 g'4 |final"
  local function at(extra) return whites(assert(one(text, extra))[1]) end
  local wide = at { bar_distance_before = 4, bar_distance_after = "3.5" }
  near(wide[1].left, 4, "bar-distance-before")
  near(wide[1].right, 3.5, "bar-distance-after")
  local least = at { bar_note_separation = 5 }
  near(least[1].left, 5, "bar-note-separation before a bar")
  near(least[1].right, 5, "bar-note-separation after a bar")
  local none = at { bar_note_separation = 0, bar_distance_before = 0, bar_distance_after = 0 }
  near(none[1].left, 0.75 * gap(1 / 8), "the part of the duration stays")
  near(none[1].right, 0, "no white at all")
  for field, name in pairs { bar_note_separation = "bar-note-separation", bar_distance_before = "bar-distance-before", bar_distance_after = "bar-distance-after" } do
    for _, value in ipairs { "-1", "2pt", "", "nan", "inf" } do
      local systems, problem = one(text, { [field] = value })
      T.equal(not systems and problem.message, ("%s must be a non-negative number, not '%s'"):format(name, value), "a wrong " .. name)
    end
  end
  T.equal(layout.distance("bar_note_separation"), 1.25, "the default of bar-note-separation")
  T.equal(layout.distance("bar_distance_before"), 2, "the default of bar-distance-before")
  T.equal(layout.distance("bar_distance_after"), 2, "the default of bar-distance-after")
end

-- At any width the white is never less than the least one, and some line reaches it.
-- make: returns the systems for a width, or nil if the music does not fit
local function squeeze(name, from, to, make, least)
  local smallest = math.huge
  for width = from, to, 0.5 do
    for _, system in ipairs(make(width) or {}) do
      for _, bar in ipairs(whites(system)) do smallest = math.min(smallest, bar.left or math.huge, bar.right or math.huge) end
    end
  end
  T.near(smallest, least or 1.25, 1e-6, "the least white at any width: " .. name)
end
for name, text in pairs {
  flags = "g'8 |single g'8 g'8 |single c''8 c''8 |final",
  ledgers = "g'4 c'4 |single c'4 c'4 |single cis'4 a'4 |final",
  dots = "g'4. |single r4. r4 |single <c'_d'>4. |final",
  ties = "g'4 c'4~ |single c'4 <c'_e'>4~ |single <c'_e'>4 |final",
  repeats = "g'8 |repeat-both c'4 g'8 |repeat-end c''4 |final",
  invisible = "g'8 |invisible c'4 g'8 |final",
  meter = "meter:2/4 g'4 c'8 g'8 a'4 c'4 e'4 c'8 d'8 |final",
} do squeeze(name, 10, 60, function(width) return (one(text, nil, width)) end) end
-- A text under a bar moves the bar and its notes as a whole, with a rule of its own.
for name, text in pairs {
  ["a text under a bar"] = "g'4 c'8 |single+1 cis'4 |final", ["a wide text under a bar"] = "g'4 c'8 |single+5 cis'4 |final",
  ["a text under one of two bars"] = "g'4 c'8 |single+1 |double cis'4 |final",
} do squeeze(name, 10, 40, function(width) return (one(text, nil, width)) end) end

-- A repeat with a new meter, divided by a line break: the note after it begins the new line
for _, kind in ipairs { "start", "both" } do
  local text = ("g'1 meter:3/4 |repeat-%s break:line cis'4 g'2 |repeat-end"):format(kind)
  local name = "a line that begins with repeat-" .. kind
  local function second(extra, width)
    local systems = one(text, extra, width)
    return systems and { systems[2] }
  end
  near(whites(second()[1])[1].right, 2, name)
  near(whites(second { bar_distance_after = 1.5 }[1])[1].right, 1.5, name .. ", with bar-distance-after")
  squeeze(name, 10, 40, function(width) return second(nil, width) end)
end

-- Several staves. The bars belong to the soprano alone: the ledger line, the flag and the
-- accidentals of the other voices count all the same, and so does the last note to begin.
-- held: one measure between two bars, where a long bass note keeps the line whole.
local function choir(staves, held)
  local s = model.new { mode = "measured" }
  if staves == 2 then s:add_staff { id = "s" } s:add_staff { id = "b", clef = "bass" }
  else for _, id in ipairs { "s", "a", "t", "b" } do s:add_staff { id = id, clef = id == "b" and "bass" or id == "t" and "treble_8" or nil } end end
  for _, v in ipairs { { "S", "s", "s" }, { "A", "s", "a" }, { "T", "b", "t" }, { "B", "b", "b" } } do
    s:add_voice { id = v[1], staff = staves == 2 and v[2] or v[3] }
  end
  write(s, held and "|repeat-start g'4 g'4 |final" or "g'4 |single g'4 |single g'2 |single g'4 |final", "S", "group")
  write(s, held and "cis'4 b4" or "b4 b4 d'4 b4 cis'4", "A")
  write(s, held and "b4 cis'4" or "b4 d'8 d'8 b4 cis'4 b4", "T")
  write(s, held and "g2" or "g4 g4 g4 e,4 e,4", "B")
  T.check(s:finish(), "a valid choir")
  return s
end
for _, staves in ipairs { 2, 4 } do
  local bars = whites(assert(layout.score(choir(staves), options()))[1])
  T.equal(#bars, 4, "bars of the choir")
  for i, duration in ipairs { 1 / 4, 1 / 8, 1 / 4, 1 / 4 } do
    near(bars[i].left, math.max(2, 0.75 * gap(duration)), ("%d staves, before bar %d"):format(staves, i))
    if i < 4 then near(bars[i].right, 2, ("%d staves, after bar %d"):format(staves, i)) end
  end
  squeeze(staves .. " staves", 10, 30, function(width) return (layout.score(choir(staves, true), options(nil, width))) end)
end
-- Four voices of one measure, { S, A, T, B }
local function four(staves, texts, span)
  local s = model.new { mode = "measured" }
  if staves == 2 then s:add_staff { id = "s" } s:add_staff { id = "b", clef = "bass" } end
  for i, id in ipairs { "S", "A", "T", "B" } do
    if staves == 4 then s:add_staff { id = id:lower() } end
    s:add_voice { id = id, staff = staves == 4 and id:lower() or i < 3 and "s" or "b" }
  end
  for i, id in ipairs { "S", "A", "T", "B" } do write(s, texts[i], id, span or "group") end
  T.check(s:finish(), "four valid voices")
  return s
end
-- In a second one of the two notes moves aside, towards the bar before or after it
for _, pair in ipairs { { "b'4 b'4", "a'4 a'4" }, { "a'4 a'4", "b'4 b'4" } } do
  for _, seconds in ipairs { "upper-left", "lower-left" } do
    local function engrave(width)
      return (layout.score(four(2, { "|double " .. pair[1] .. " |final", pair[2], "b4 b4", "g2" }), options({ voice_seconds = seconds }, width)))
    end
    local bars = whites(assert(engrave(200))[1])
    near(bars[1].right, 2, "after a bar, a second, " .. seconds)
    near(bars[2].left, 0.75 * gap(1 / 4), "before a bar, a second, " .. seconds)
    squeeze("a second, " .. seconds, 10, 30, engrave)
  end
end
-- The accidental of a note that moved aside stands before both heads, and the bar no further
for _, pair in ipairs { { "bes'4", "a'4" }, { "b'4", "ais'4" } } do
  for _, seconds in ipairs { "upper-left", "lower-left" } do
    local texts = { "|double " .. pair[1] .. " |final", pair[2], "b4", "g4" }
    near(whites(assert(layout.score(four(2, texts), options { voice_seconds = seconds }))[1])[1].right, 2, "an accidental in a second after a bar, " .. seconds)
  end
end
-- After a new signature the music is at a fixed distance from it, whatever bar-distance-after says
do
  local function music(extra)
    local part = "e'4 |single key:2 e'4"
    local systems = assert(layout.score(four(4, { part, part, part, part }, "staff"), options(extra)))
    local key, head = -math.huge, math.huge
    for _, op in ipairs(systems[1].ops) do
      if op.role == "key-change" then key = math.max(key, op.x + font:box(op.name).right) end
    end
    for _, op in ipairs(systems[1].ops) do
      if op.role == "note" and op.x > key then head = math.min(head, op.x + font:box(op.name).left) end
    end
    return head - key
  end
  near(music(), 2, "several staves: a new signature and the music")
  near(music { bar_note_separation = 5, bar_distance_after = 5 }, 2, "the same with other distances of the bar")
end
-- Of the notes that begin last, the longest decides, whichever voice has it
for i = 1, 4 do
  local texts = { "g'4", "g'4", "g'4", "g'4" }
  texts[i] = "g'1 |final"
  local bars = whites(assert(layout.score(four(4, texts), options()))[1])
  near(bars[1].left, 0.75 * gap(1), "before a bar, a whole note in voice " .. i)
end
-- The voice of the bar ends there, and the others go on
for extra, expected in pairs { [{}] = 2, [{ bar_distance_after = 3 }] = 3 } do
  local texts = { "g'4 |double", "g'4 g'4", "g'4 g'4", "g'4 g'4" }
  near(whites(assert(layout.score(four(4, texts), options(extra)))[1])[1].right, expected, "after a bar whose voice ends there")
end
do
  local function organ(width)
    local s = model.new { mode = "measured" }
    s:add_staff { id = "v" } s:add_staff { id = "r", group = "organ" } s:add_staff { id = "l", group = "organ", clef = "bass" }
    for _, v in ipairs { { "V", "v" }, { "R", "r" }, { "L", "l" } } do s:add_voice { id = v[1], staff = v[2] } end
    write(s, "g'4 a'4 |single b'4 g'8 |final", "V")
    write(s, "<c'_e'>2 <a_c'>4 g'8", "R")
    write(s, "g4 e,4 e,4 g8", "L")
    T.check(s:finish(), "a valid organ")
    return layout.score(s, options(nil, width))
  end
  local bars = whites(assert(organ(200))[1])
  near(bars[1].left, 0.75 * gap(1 / 4), "an organ: before a bar")
  near(bars[1].right, 2, "an organ: after a bar")
  near(bars[2].left, 2, "an organ: a flag before the last bar")
  squeeze("an organ", 15, 50, function(width) return (organ(width)) end)
end

-- Signs of a change have distances of their own, which never shrink
do
  local bars = whites(assert(one("g'4 clef:bass |single c4 key:2 c4 |single key:1 e4 |final"))[1], true)
  near(bars[1].left, 1, "a clef and its bar")
  near(bars[1].right, 2, "after a bar with a clef before it")
  near(bars[2].right, 1, "a bar and a new signature")
end

-- Free chant has none of this
do
  local text = "g' c' |minima c' g' |maior cis' e' |finalis"
  local function ops(extra)
    local out = {}
    for _, op in ipairs(assert(one(text, extra, 200, "free"))[1].ops) do out[#out + 1] = ("%s %s"):format(op.role, op.x1 or op.x) end
    return table.concat(out, "\n")
  end
  T.equal(ops { bar_note_separation = 9, bar_distance_before = 9, bar_distance_after = 9 }, ops(), "the options do nothing in free chant")
end
