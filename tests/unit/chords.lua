-- Unit tests for chords (Phase 4b part 1): several notes on one stem. font has the
-- metadata of the tests of measured notes.
local T, font = ...
local chord = require("utqueant.chord")
local keys = require("utqueant.keys")
local layout = require("utqueant.layout")
local model = require("utqueant.model")
local slur = require("utqueant.slur")
local pitch = require("utqueant.pitch")

local function text(list)
  local out = {}
  for i, value in ipairs(list) do out[i] = value == true and "*" or value == false and "-" or tostring(value) end
  return table.concat(out, " ")
end
local function engrave(notes, options, staff)
  local s = model.new { mode = "measured" }
  if staff then s:add_staff(staff) end
  for i, note in ipairs(notes) do
    if note == "|" then s:add_bar { type = "single" }
    elseif note == "/" then s:add_break {}
    else s:add_note { id = "n" .. i, text = note } end
  end
  T.check(s:finish(), "valid music: " .. table.concat(notes, " "))
  local set = { width = 100, font = font }
  for k, v in pairs(options or {}) do set[k] = v end
  return layout.score(s, set)
end
local function ops(system, role, note)
  local out = {}
  for _, op in ipairs(system.ops) do
    if op.role == role and (not note or op.id == note or op.note == note or op.first == note) then out[#out + 1] = op end
  end
  return out
end
local function field(list, name)
  local out = {}
  for i, op in ipairs(list) do out[i] = op[name] end
  return text(out)
end

-- Seconds alternate from the end where the stem begins.
T.equal(text(chord.displaced({ 0, 0.5 }, 1)), "- *", "a second with its stem up")
T.equal(text(chord.displaced({ 0, 0.5 }, -1)), "* -", "a second with its stem down")
T.equal(text(chord.displaced({ 0, 0.5, 1 }, 1)), "- * -", "a cluster, stem up")
T.equal(text(chord.displaced({ 0, 0.5, 1, 1.5 }, -1)), "* - * -", "a cluster of four, stem down")
T.equal(text(chord.displaced({ -1, 0, 0.5, 2, 2.5 }, 1)), "- - * - *", "each second for itself")
T.equal(text(chord.displaced({ 0, 0 }, 1)), "- *", "two alterations of a step")
T.check(chord.fits { 0, 0.5, 1 } and not chord.fits { 0, 0, 0.5 } and not chord.fits { 0, 0.5, 0.5 }, "three notes within a second")

-- One dot per note, each in a space of its own.
for _, case in ipairs {
  { { 0 }, "0.5" }, { { 0.5 }, "0.5" }, { { -1, 0, 1 }, "-0.5 0.5 1.5" }, { { 0, 0.5 }, "-0.5 0.5" }, { { 0.5, 1 }, "0.5 1.5" },
  { { 0, 0 }, "-0.5 0.5" }, { { 0.5, 1, 1.5 }, "0.5 1.5 2.5", "-0.5 0.5 1.5" }, { { -3, -2.5 }, "-3.5 -2.5" }, { { -4.5, 3 }, "-4.5 3.5" },
} do
  local got = text(chord.dot_heights(case[1]))
  T.check(got == case[2] or got == case[3], "dots of " .. text(case[1]) .. ": " .. got)
end
for n = 1, 5 do -- every chord of up to five notes in a small range
  local function try(positions)
    if #positions == n then
      local seen, before = {}, -math.huge
      for i, y in ipairs(chord.dot_heights(positions)) do
        T.check(y % 1 == 0.5 and y > before and math.abs(y - positions[i]) <= 1.5, "dots of " .. text(positions))
        before = y
      end
      return
    end
    for step = 0, 3 do
      local copy = { table.unpack(positions) }
      copy[#copy + 1] = (copy[#copy] or -1) + step / 2
      if chord.fits(copy) then try(copy) end
    end
  end
  try {}
end

-- Accidentals: the least number of columns, the highest one next to the heads.
local function stack(...)
  local signs, out = {}, {}
  for i, y in ipairs { ... } do signs[i] = { name = tostring(y), top = y + 1.4, bottom = y - 1.4 } end
  for i, column in ipairs(chord.stack(signs)) do
    local names = {}
    for k, sign in ipairs(column) do names[k] = sign.name end
    out[i] = table.concat(names, "+")
  end
  return table.concat(out, " ")
end
T.equal(stack(3, 0), "3+0", "a seventh shares a column")
T.equal(stack(2, 0), "2 0", "a fifth takes two")
T.equal(stack(4, 2.5, 1), "4+1 2.5", "the outer signs share one")
T.equal(stack(2, 1, 0), "2 0 1", "highest, lowest, then the middle")

-- Ties: the upper ones above, the lower ones below.
T.equal(text(chord.tie_sides { 0, 0.5 }), "-1 1", "ties of a second open")
T.equal(text(chord.tie_sides { -2, -1, 0 }), "-1 -1 1", "below the middle line")
T.equal(text(chord.tie_sides { -1, 0, 1 }), "-1 1 1", "on the middle line")
T.equal(text(chord.tie_sides { -1, 0, 0.5, 2 }), "-1 -1 1 1", "divided in halves at the second")
T.equal(text(chord.tie_sides { -1, -0.5, 1, 2 }), "-1 1 1 1", "divided at a second beside the middle")

-- Reading
for source, message in pairs {
  ["< >4"] = "has no notes", ["<g' g'>4"] = "the same note twice", ["<g' a' g'>4"] = "the same note twice",
} do
  local note, err = pitch.parse(source)
  T.check(not note and err:find(message, 1, true), source .. ": " .. message)
end
T.equal(#pitch.parse("<g' ges'>4").pitches, 2, "two alterations are two notes")

-- Signs of a chord hold for each step, and an altered unison leaves its step open.
do
  local s = model.new { mode = "measured" }
  local list = {}
  for i, note in ipairs { "<fis' a'>4", "<fis' ais'>4", "<fis' f'>4", "f'4", "f'4", "ais'4" } do list[i] = s:add_note { text = note } end
  T.check(s:finish(), "valid signs")
  local shown = keys.signs(list, keys.parse("0"), "measured")
  local function sign(i) return text { tostring(shown[list[i]][1]), tostring(shown[list[i]][2]) } end
  T.equal(sign(1), "1 nil", "one sharp")
  T.equal(sign(2), "nil 1", "only the new sharp")
  T.equal(sign(3), "0 1", "both signs of an altered unison")
  T.equal(sign(4), "0 nil", "a sign at the next attack")
  T.equal(sign(5), "nil nil", "and only there")
  T.equal(sign(6), "nil nil", "another step keeps its sharp")
end

-- Direction from the furthest note, one stem from the first to beyond the last note.
do
  local sys = assert(engrave { "<c' e' g'>4", "<g'' e' g'>4", "<g' d''>4", "<g' a'>1", "<c' e'>8" })[1]
  T.equal(field(ops(sys, "stem"), "direction"), "up down down up", "directions: furthest note, and down for a tie")
  T.equal(#ops(sys, "stem", "n4"), 0, "no stem on a whole note")
  T.equal(#ops(sys, "flag", "n5"), 1, "one flag for a chord")
  local stem = ops(sys, "stem", "n1")[1]
  T.near(stem.y2, 2.5, 1e-9, "3.5 spaces beyond the highest note")
  T.near(stem.y1, -2.832, 1e-9, "from the lowest note")
  T.equal(field(ops(sys, "note", "n1"), "y"), "-3.0 -2.0 -1.0", "heads from the lowest")
  T.equal(field(ops(sys, "note", "n1"), "pitch"), "1 2 3", "their numbers")
  local heads = ops(sys, "note", "n4")
  T.near(heads[2].x - heads[1].x, 1.688 - 0.12, 1e-6, "the heads of a whole second share the thickness of a stem")
  T.check(not heads[1].displaced and heads[2].displaced, "the displaced head is in the report")
end

-- Ledger lines: once each, longer under a displaced head
do
  local sys = assert(engrave { "<a c' d'>4" })[1]
  local lines = ops(sys, "leger")
  T.equal(#lines, 2, "two ledger lines for a and c'")
  T.near(lines[1].x2 - lines[1].x1, 1.18 + 0.8, 1e-6, "d' is not on it")
  lines = ops(assert(engrave { "<b c'>4" })[1], "leger")
  T.equal(#lines, 1, "one ledger line for a second")
  T.near(lines[1].x2 - lines[1].x1, 2 * 1.18 - 0.12 + 0.8, 1e-6, "as wide as both heads")
end

-- Ties: one for each note, together at both ends, and halves at a line break with all signs again
do
  local sys = assert(engrave { "<cis' e' g'>2~", "<cis' e' g'>2", "<g' a'>2~", "/", "<g' a'>2" })
  local ties = ops(sys[1], "tie", "n1")
  T.equal(#ties, 3, "three ties")
  for _, tie in ipairs(ties) do
    T.near(tie.x1, ties[1].x1, 0.02, "ties begin together")
    T.near(tie.x2, ties[1].x2, 0.02, "ties end together")
  end
  T.equal(#ops(sys[1], "tie", "n3"), 2, "halves at the end of a line")
  T.equal(#ops(sys[2], "tie", "n3"), 2, "halves at the start of a line")
  T.equal(#ops(sys[1], "accidental", "n2"), 0, "a tied note has no sign")
  sys = assert(engrave { "<cis' e' ais'>2~", "/", "<cis' e' ais'>2" })
  T.equal(field(ops(sys[2], "accidental"), "pitch"), "1 3", "signs again after the break")
end

-- A flag alone, and a beam that a line break divides
do
  local notes = { "<g' a'>8", "<g'' a''>8", "<g' a'>8", "<g' a'>8" }
  local s = model.new { mode = "measured" }
  for i, note in ipairs(notes) do
    s:add_note { id = "n" .. i, text = note, beam = "g" }
    if i == 1 then s:add_break {} end
  end
  T.check(s:finish(), "a beam with a break")
  local sys = assert(layout.score(s, { width = 100, font = font }))
  T.equal(#sys, 2, "two lines")
  T.equal(#ops(sys[1], "flag"), 1, "the note alone has a flag")
  for i, id in ipairs { "n1", "n2", "n3", "n4" } do
    local system = sys[i == 1 and 1 or 2]
    local stem, heads = ops(system, "stem", id)[1], ops(system, "note", id)
    local up = stem.direction == "up"
    local main = heads[up and 1 or 2]
    T.check(not main.displaced and heads[up and 2 or 1].displaced, id .. ": heads for the direction of the stem")
    T.near(up and stem.x2 or stem.x1, up and main.x + 1.18 or main.x, 1e-6, id .. ": stem at the main head")
  end
end

-- A beam with chords keeps its direction when an automatic line break divides it.
-- The width is one that puts three notes on the first line.
local function cut_after(notes, manual)
  for width = 14, 40, 0.5 do
    local s = model.new { mode = "measured" }
    s:add_staff { id = "s", meter = "4/4" }
    for i, note in ipairs(notes) do s:add_note { id = "n" .. i, text = note, beam = manual } end
    T.check(s:finish(), "valid music")
    local sys = layout.score(s, { width = width, font = font })
    if sys and #sys == 2 and #ops(sys[1], "stem") == 3 then return sys end
  end
  error("no width puts three notes on the first line")
end
local function follows(system, id, up)
  local heads, stem = ops(system, "note", id), ops(system, "stem", id)[1]
  T.equal(stem.direction, up and "up" or "down", id .. ": direction")
  T.check(not heads[up and 1 or 2].displaced and heads[up and 2 or 1].displaced, id .. ": the heads follow the beam")
  T.near(up and stem.x2 or stem.x1, heads[up and 1 or 2].x + (up and 1.18 or 0), 1e-6, id .. ": the stem is at the main head")
end
do
  -- The first line alone would have its stems up.
  local sys = cut_after({ "<g' a'>8", "<g' a'>8", "<g' a'>8", "<g'' a''>8", "<g'' a''>8" }, "g")
  for i = 1, 5 do follows(sys[i <= 3 and 1 or 2], "n" .. i, false) end
end

-- The bracket of a tuplet includes a displaced head at its end.
do
  local s = model.new { mode = "measured" }
  s:begin_tuplet("3/2")
  for i, note in ipairs { "<c' e'>4", "<c' e'>4", "<e' f'>4" } do s:add_note { id = "n" .. i, text = note } end
  s:end_tuplet()
  T.check(s:finish(), "a tuplet of chords")
  local sys = assert(layout.score(s, { width = 100, font = font }))[1]
  local right = -math.huge
  for _, op in ipairs(ops(sys, "tuplet-bracket")) do
    for i = 1, #op.points, 2 do right = math.max(right, op.points[i]) end
  end
  T.near(right, ops(sys, "note", "n3")[2].x + 1.18, 1e-6, "the bracket ends at the displaced head")
end
do -- below, with the stems down: the left end, and a slope that follows the lowest notes
  local s = model.new { mode = "measured" }
  s:begin_tuplet("3/2")
  for i, note in ipairs { "<c'' d''>4", "<c'' d''>4", "<g' f''>4" } do s:add_note { id = "n" .. i, text = note } end
  s:end_tuplet()
  T.check(s:finish(), "a tuplet with stems down")
  local sys = assert(layout.score(s, { width = 100, font = font }))[1]
  local left, brackets = math.huge, ops(sys, "tuplet-bracket")
  for _, op in ipairs(brackets) do
    for i = 1, #op.points, 2 do left = math.min(left, op.points[i]) end
  end
  T.near(left, ops(sys, "note", "n1")[1].x, 1e-6, "the bracket begins at the displaced head")
  -- c'' to g' goes down, while d'' to f'' goes up
  table.sort(brackets, function(a, b) return a.x < b.x end)
  T.check(brackets[#brackets].y < brackets[1].y - 0.1, "the bracket follows the lowest notes")
end

do -- above, with the stems up: the slope follows the highest notes
  local s = model.new { mode = "measured" }
  s:begin_tuplet("3/2")
  for i, note in ipairs { "<c' e'>4", "<c' e'>4", "<a g'>4" } do s:add_note { id = "n" .. i, text = note } end
  s:end_tuplet()
  T.check(s:finish(), "a tuplet with stems up")
  local brackets = ops(assert(layout.score(s, { width = 100, font = font }))[1], "tuplet-bracket")
  table.sort(brackets, function(a, b) return a.x < b.x end)
  T.check(brackets[#brackets].y > brackets[1].y + 0.1, "the bracket rises from e' to g', though a is lower")
end

do -- the same at the first chord: its lowest note is far below, and the others are level
  local s = model.new { mode = "measured" }
  s:begin_tuplet("3/2")
  for i, note in ipairs { "<a g'>4", "<c' e'>4", "<c' e'>4" } do s:add_note { id = "n" .. i, text = note } end
  s:end_tuplet()
  T.check(s:finish(), "a tuplet that goes down")
  local brackets = ops(assert(layout.score(s, { width = 100, font = font }))[1], "tuplet-bracket")
  table.sort(brackets, function(a, b) return a.x < b.x end)
  T.check(brackets[#brackets].y < brackets[1].y - 0.1, "the bracket falls from g' to e', though a is lower")
end

-- The ties of a chord stay apart also where a new clef makes them steep.
for _, clefs in ipairs { { "treble", "bass" }, { "bass", "treble" }, { "alto", "treble" }, { "bass", "alto" } } do
  for _, notes in ipairs { "<c' e' g'>", "<g b d' f'>", "<c' d'>", "<a' b' cis''>" } do
    for _, duration in ipairs { "8", "2" } do
      local s = model.new { mode = "measured" }
      s:add_staff { id = "s", clef = clefs[1] }
      s:add_note { id = "a", text = notes .. duration, tie = true }
      s:set_clef(clefs[2])
      s:add_note { id = "b", text = notes .. "2" }
      T.check(s:finish(), "tied chords across a clef change")
      local ties = ops(assert(layout.score(s, { width = 60, font = font }))[1], "tie")
      local label = clefs[1] .. " to " .. clefs[2] .. " " .. notes .. duration
      T.check(#ties > 1, label .. ": ties")
      table.sort(ties, function(a, b) return a.top < b.top end)
      for i = 2, #ties do
        local low, high = ties[i - 1], ties[i]
        if low.below then low, high = high, low end -- from the notes outwards
        T.check(slur.gap(low.outer, high.inner, 0) >= 0.13, label .. ": the ties are apart")
        T.check(high.outer[1] < low.outer[1] - 0.05 and high.outer[7] > low.outer[7] + 0.05,
          label .. ": the outer tie is longer")
        if clefs[1] == "bass" and clefs[2] == "treble" and notes == "<c' e' g'>" and duration == "8" then
          local ends = high.below and math.min(high.outer[2], high.outer[8]) or math.max(high.outer[2], high.outer[8])
          T.check((high.below and ends - high.bottom or high.top - ends) < 1, "the arch leans, so that it stays low")
        end
      end
    end
  end
end

-- Ties across a change of clef: all on one side, passing the clef with a low arch.
do
  local function tied(clef, new, note, side)
    local warnings, s = {}, model.new { mode = "measured" }
    s:add_staff { id = "s", clef = clef }
    s:add_note { id = "a", text = note .. "2", tie = side or true }
    s:set_clef(new)
    s:add_note { id = "b", text = note .. "2" }
    T.check(s:finish(), "a tie across a clef")
    local sys = assert(layout.score(s, { width = 60, font = font, warn = function(_, message) warnings[#warnings + 1] = message end }))[1]
    local list, depth, above = ops(sys, "tie"), 0, 0
    for _, op in ipairs(list) do
      local y1, y2 = op.outer[2], op.outer[8]
      depth = math.max(depth, op.below and math.min(y1, y2) - op.bottom or op.top - math.max(y1, y2))
      above = above + (op.below and 0 or 1)
    end
    return list, depth, above, warnings
  end
  for _, case in ipairs { { "treble", "bass", "<c' e' g'>", 3 }, { "bass", "treble", "<c e g>", 0 }, { "bass", "treble", "<c' e' g'>", 0 } } do
    local list, depth, above, warnings = tied(case[1], case[2], case[3])
    local label = case[3] .. " from " .. case[1] .. " to " .. case[2] .. ": "
    T.equal(#list, 3, label .. "one tie for each note")
    T.equal(above, case[4], label .. "all ties towards the second chord")
    T.check(depth <= 3.5, label .. "a low arch, not " .. depth)
    T.equal(#warnings, 0, label .. "no warning")
  end
  -- A side that the user asks for is always kept, however deep the arch.
  local deep = 0
  for _, clefs in ipairs { { "treble", "bass" }, { "bass", "treble" }, { "treble", "alto" }, { "alto", "treble_8" } } do
    for _, note in ipairs { "<c' e' g'>", "<a' c'' e''>", "<e g c' e' g'>", "c'", "aes''" } do
      for _, side in ipairs { "above", "below" } do
        local list, depth, above, warnings = tied(clefs[1], clefs[2], note, side)
        local label = ("%s from %s to %s, %s: "):format(note, clefs[1], clefs[2], side)
        T.equal(above, side == "above" and #list or 0, label .. "the side asked for")
        if note:sub(1, 1) ~= "<" then
          T.equal(#warnings, 0, label .. "no warning for a note alone")
        elseif depth > 3 then
          deep = deep + 1
          T.equal(#warnings, 1, label .. "one warning for the whole chord")
          T.check(warnings[1] and warnings[1]:find("without tie=" .. side, 1, true), label .. "the warning names the option")
        end
      end
    end
  end
  T.check(deep > 3, "some of these arches are deep")
end

-- The tie of a note alone with a side asked for does not follow the rule of chords: these
-- are the heights from before there were chords. On a shared staff that side replaces the
-- one of the voice. Automatic ties: tests/unit/accidentals.lua.
do
  local function single(clef, new, shared, side)
    local s = model.new { mode = "measured" }
    s:add_staff { id = "s", clef = clef }
    if shared then
      s:add_staff { id = "low", clef = "bass" }
      for _, v in ipairs { "S", "A", "T", "B" } do
        s:add_voice { id = v, staff = (v == "T" or v == "B") and "low" or "s" }
      end
    end
    for _, voice in ipairs(shared and { "S", "A", "T", "B" } or { false }) do
      local v, text = voice or nil, ({ S = "e''2", A = "c'2", T = "e2", B = "c2" })[voice] or "c'2"
      s:add_note { id = "a" .. (v or ""), text = text, tie = (not v or v == shared) and side or nil, voice = v }
      if not v or v == "S" or v == "A" then s:set_clef(new, { voice = v }) end
      s:add_note { id = "b" .. (v or ""), text = text, voice = v }
    end
    T.check(s:finish(), "a tie of one note")
    local warnings = 0
    local result, err = layout.score(s, { width = 60, font = font, warn = function() warnings = warnings + 1 end })
    T.check(result, "a tie of one note: " .. (err and err.message or ""))
    local op = result and ops(result[1], "tie")[1]
    return op, warnings
  end
  for _, case in ipairs {
    { "treble", "bass", false, "above", 3.4161 },
    { "treble", "bass", false, "below", -8.4203 },
    { "treble", "bass", "S", "above", 9.8462 },
    { "treble", "bass", "S", "below", -9.8462 },
    { "treble", "bass", "A", "above", 14.3462 },
    { "treble", "bass", "A", "below", -5.8694 },
    { "treble", "alto", false, "above", 3.0507 },
    { "treble", "alto", false, "below", -4.7193 },
    { "treble", "alto", "S", "above", 4.7855 },
    { "treble", "alto", "S", "below", -6.8655 },
    { "treble", "alto", "A", "above", 8.3655 },
    { "treble", "alto", "A", "below", -4.6645 },
    { "bass", "treble", false, "above", 10.8368 },
    { "bass", "treble", false, "below", -3.8342 },
    { "bass", "treble", "S", "above", 9.8458 },
    { "bass", "treble", "S", "below", -12.8458 },
    { "bass", "treble", "A", "above", 17.3458 },
    { "bass", "treble", "A", "below", -5.3458 },
  } do
    local clef, new, shared, side, height = table.unpack(case)
    local op, warnings = single(clef, new, shared, side)
    local label = ("%s from %s to %s, voice %s: "):format(side, clef, new, shared or "alone")
    T.equal(op.below or false, side == "below", label .. "the side asked for")
    T.near(side == "below" and op.bottom or op.top, height, 1e-3, label .. "the arch as before")
    T.equal(warnings, 0, label .. "no warning")
  end
end

-- The custos shows the highest note.
do
  local sys = assert(engrave({ "<c' e'>2", "/", "<d' f' a'>2" }, { custos = true }))
  T.equal(ops(sys[1], "custos")[1].y, -0.5, "the custos is at the height of a'")
end

-- After a repeat bar at the start of a line, the half of a tie keeps some room.
do
  local seen = 0
  for width = 10, 18, 0.25 do
    local s = model.new { mode = "measured" }
    s:add_note { id = "n1", text = "<c' e'>2~" }
    s:add_break {}
    s:add_bar { type = "repeat-start" }
    for i, note in ipairs { "<c' e'>64", "<d' f'>64", "<c' e'>64", "<d' f'>64", "<c' e'>64", "<d' f'>64" } do
      s:add_note { id = "n" .. i + 1, text = note, beam = "none" }
    end
    T.check(s:finish(), "a tie into a repeat")
    local sys = layout.score(s, { width = width, font = font })
    if sys then
      local bar = -math.huge
      for _, op in ipairs(sys[2].ops) do if op.role == "bar" then bar = math.max(bar, op.x2 or op.x + 0.4) end end
      for _, op in ipairs(ops(sys[2], "tie")) do
        seen = seen + 1
        T.check(op.x2 - op.x1 >= 0.6, "half a tie of " .. op.x2 - op.x1 .. " spaces")
        T.check(op.x1 > bar + 0.1, "the tie is clear of the bar")
      end
    end
  end
  T.check(seen > 4, "tight lines were tried")
end

-- A slur starts and ends at the head on its side, also when that one is displaced.
do
  local sys = assert(engrave { "<g' a'>1(", "<g' a'>1)" })[1]
  local slur = ops(sys, "slur")[1]
  T.check(not slur.below, "a slur above")
  for i, x in ipairs { (slur.outer[1] + slur.inner[1]) / 2, (slur.outer[7] + slur.inner[7]) / 2 } do
    local head = ops(sys, "note", "n" .. i)[2]
    T.check(head.displaced, "a' is displaced")
    T.near(x, head.x + 1.688 / 2, 0.4, "the slur is at a'")
  end
end

-- What is not engraved yet has a message.
do
  local function fails(message, notes, options, staff)
    local result, err = engrave(notes, options, staff)
    T.check(not result and err.message:find(message, 1, true), message .. (err and ": " .. err.message or ""))
  end
  fails("three notes within a second", { "<g' ges' aes'>4" })
  local s = model.new {}
  s:add_note { text = "<g' b'>" }
  s:finish()
  local result, err = layout.score(s, { width = 100, font = font })
  T.check(not result and err.message:find("chords are not supported yet when mode=free", 1, true), "free mode")
  s = model.new { mode = "measured" }
  s:add_note { text = "<g' b'>4", role = "recite" }
  T.check(s:finish(), "a reciting chord")
  result, err = layout.score(s, { width = 100, font = font })
  T.check(not result and err.message:find("a reciting note cannot be a chord yet", 1, true), "reciting note")
  s = model.new { mode = "measured" }
  s:add_note { text = "<g' b'>4", part = "terminatio", ["function"] = "additional" }
  T.check(s:finish(), "an additional chord")
  result, err = layout.score(s, { width = 100, font = font })
  T.check(not result and err.message:find("an additional note in parentheses cannot be a chord yet", 1, true), "additional note")
  s = model.new { mode = "measured" }
  s:add_staff { id = "top" }
  s:add_staff { id = "low", clef = "bass" }
  for _, v in ipairs { "S", "A", "T", "B" } do
    s:add_voice { id = v, staff = (v == "T" or v == "B") and "low" or "top" }
    s:add_note { text = v == "S" and "<c'' e''>4" or "c'4", voice = v }
  end
  T.check(s:finish(), "a chord on a shared staff")
  result, err = layout.score(s, { width = 100, font = font })
  T.check(not result and err.message:find("on a staff shared by two voices", 1, true), "shared staff")
end
