-- Chords in the voices of a shared staff: a hymn, an organ and SATB on two staves. Where a
-- rule treats the two voices by their order, each case is there for both.
local T, font = ...
local model = require("utqueant.model")
local layout = require("utqueant.layout")

-- The music of a voice: notes with _ for the spaces in a chord, |bar, key: and clef: changes,
-- / for a line break.
local function play(s, voice, music)
  local count = 0
  for token in music:gmatch("%S+") do
    local kind, value = token:match("^(%l+):(.*)$")
    if token == "/" then s:add_break { voice = voice }
    elseif token:sub(1, 1) == "|" then s:add_bar { voice = voice, type = token:sub(2) }
    elseif kind then s["set_" .. kind](s, value, { voice = voice })
    else
      count = count + 1
      s:add_note { voice = voice, id = voice .. count, text = (token:gsub("_", " ")) }
    end
  end
end
local function hymn(up, down, staff)
  local s = model.new { mode = "measured" }
  s:add_staff(setmetatable({ id = "st" }, { __index = staff }))
  s:add_voice { id = "S", staff = "st" }
  s:add_voice { id = "A", staff = "st" }
  play(s, "S", up)
  play(s, "A", down)
  return s
end
local function engrave(s, options)
  T.check(s:finish(), "a valid score: " .. tostring(s.errors[1] and s.errors[1].message))
  options = setmetatable({ font = font }, { __index = options or {} })
  options.width = options.width or 100
  local systems, problem = layout.score(s, options)
  return assert(systems, problem and problem.message)
end
local function ink(system, role, voice)
  local out = {}
  for _, op in ipairs(system.ops) do
    if op.role == role and (not voice or op.voice == voice) then out[#out + 1] = op end
  end
  return out
end
local head = font:box("noteheadBlack")
local width = head.right - head.left
-- The middle of the main heads of a note
local function main(system, id)
  for _, op in ipairs(ink(system, "note")) do if op.id == id and not op.displaced then return op.center end end
end

-- 1. Where the two chords stand. The last number: how far the upward chord is to the right of
-- the downward one, in heads; 0.2 spaces are between them if it goes aside.
for _, case in ipairs {
  { "<g'_b'>4", "<c'_e'>4", 4, 0, "apart" },
  { "<g'_b'>4", "<c'_e'_g'>4", 4, 0, "a unison of two chords" },
  { "g'4", "<c'_g'>4", 2, 0, "a unison with a note of the upper voice" },
  { "<g'_b'>4", "g'4", 2, 0, "a unison with a note of the lower voice" },
  { "<g'_a'>4", "<f'_g'>4", 3, 0, "a unison with a second above and one below" },
  { "<gis'_b'>4", "<e'_g'_gis'>4", 4, 0, "a unison beside another alteration in the lower voice" },
  { "<g'_gis'_b'>4", "<e'_g'>4", 4, 0, "a unison beside another alteration in the upper voice" },
  { "<g'_b'>2", "<c'_g'>4", 4, "aside", "a longer note above" },
  { "<g'_b'>4", "<c'_g'>2", 4, "aside", "a longer note below" },
  { "<gis'_b'>4", "<c'_g'>4", 4, "aside", "another alteration above" },
  { "<g'_b'>4", "<c'_gis'>4", 4, "aside", "another alteration below" },
  { "<c'_e'>4", "<c'_e'>4", 4, "aside", "two equal chords" },
  { "<e'_g'>4", "<c'_e'_b'>4", 5, "aside", "a common note that is not the nearest" },
  { "<g'_b'>4", "a'4", 3, "aside", "a note of the lower voice inside the chord above" },
  { "a'4", "<g'_b'>4", 3, "aside", "a note of the upper voice inside the chord below" },
  { "<c'_e'>4", "<a'_c''>4", 4, "aside", "voices that cross far apart" },
  { "<g'_b'>4", "<d'_f'>4", 4, -1, "a second" },
  { "g'4", "<d'_f'>4", 3, -1, "a second under a note" },
  { "<g'_b'>4", "f'4", 3, -1, "a second over a note" },
  { "<g'_a'>4", "<e'_f'>4", 4, -1, "a second between two seconds" },
  { "<g'_gis'>4", "<d'_f'>4", 4, -2, "a second under two alterations of one step" },
  { "<g'_b'>4", "<f'_fis'>4", 4, -2, "a second over two alterations of one step" },
  { "<g'_b'>4", "<d'_f'>4", 4, "aside", "a second with the lower note on the left", "lower-left" },
  { "<g'_a'>4", "<e'_f'>4", 4, "aside", "two seconds with the lower note on the left", "lower-left" },
} do
  local system = engrave(hymn(case[1], case[2]), { voice_seconds = case[6] })[1]
  local heads = ink(system, "note")
  T.equal(#heads, case[3], case[5] .. ": the number of heads")
  T.equal(#ink(system, "stem"), 2, case[5] .. ": two stems")
  for _, stem in ipairs(ink(system, "stem")) do T.equal(stem.direction, stem.voice == "S" and "up" or "down", case[5] .. ": the stem of " .. stem.voice) end
  local a, b = main(system, "S1"), main(system, "A1")
  local offset = b and a - b or 0 -- a single note that is shared has no head of its own
  if case[4] == "aside" then
    local half = heads[1].name == "noteheadHalf" and font:box("noteheadHalf").right / 2 or width / 2
    local other = ink(system, "note", "A")[1].name == "noteheadHalf" and font:box("noteheadHalf").right / 2 or width / 2
    T.near(offset, half + other + 0.2, 1e-6, case[5] .. ": the upward chord is clear on the right")
  else
    -- two alterations of one step stand on both sides of a stem, which they share
    T.near(offset, case[4] * width + (case[4] == -2 and font.defaults.stemThickness or 0), 1e-6, case[5] .. ": the place of the chords")
  end
end

-- 2. Accidentals, as voice and number of the note, number in the chord, sign
local function signs(systems)
  local list = {}
  for n, system in ipairs(systems) do
    for _, op in ipairs(ink(system, "accidental")) do
      T.check(op.note ~= nil, "a sign says to which note it belongs")
      list[#list + 1] = (n > 1 and n .. ":" or "") .. op.note .. "." .. (op.pitch or 1) .. op.name:sub(11, 11)
    end
  end
  table.sort(list)
  return table.concat(list, " ")
end
for _, case in ipairs {
  { "<gis'_b'>4 <g'_b'>4", "<c'_e'>4 <c'_e'>4", "S1.1S S2.1N", "the upper voice alone" },
  { "<g'_b'>4 <g'_b'>4", "<cis'_e'>4 <c'_e'>4", "A1.1S A2.1N", "the lower voice alone" },
  { "<fis'_b'>4 <g'_b'>4", "<c'_e'>4 <d'_f'>4", "A2.2N S1.1S", "a sign of the upper voice counts for the lower one" },
  { "<g'_b'>4 <f'_b'>4", "<d'_fis'>4 <c'_e'>4", "A1.2S S2.1N", "a sign of the lower voice counts for the upper one" },
  { "<gis'_b'>4", "<c'_gis'>4", "S1.1S", "a shared note has one sign" },
  { "<gis'_b'>2", "<c'_gis'>4 c'4", "S1.1S", "so has a unison with two heads" },
  { "gis'4", "<c'_gis'>4", "S1.1S", "a shared note alone above" },
  { "<gis'_b'>4", "gis'4", "S1.1S", "a shared note alone below" },
  { "<cis''_gis''>4", "<cis'_gis'>4", "A1.1S A1.2S S1.1S S1.2S", "octaves are no unisons" },
  { "<gis'_b'>4 <g'_b'>4", "<e'_g'>4 <c'_e'>4", "A1.2N S1.1S S2.1N", "two alterations of one step, then the upper voice" },
  { "<g'_b'>4 <a'_b'>4", "<e'_gis'>4 <c'_gis'>4", "A1.2S A2.2S S1.1N", "two alterations of one step, then the lower voice" },
  { "<g'_gis'>4 <g'_b'>4", "<c'_e'>4 <c'_e'>4", "S1.1N S1.2S S2.1N", "two alterations in the chord above" },
  { "<b'_d''>4 <b'_d''>4", "<g'_gis'>4 <c'_gis'>4", "A1.1N A1.2S A2.2S", "two alterations in the chord below" },
  { "<g'_gis'>4~ <g'_gis'>4", "<c'_e'>4 <d'_e'>4", "S1.1N S1.2S", "both tied, above" },
  { "<b'_d''>4 <b'_e''>4", "<g'_gis'>4~ <g'_gis'>4", "A1.1N A1.2S", "both tied, below" },
  { "<gis'~_b'>4 <gis'_cis''>4", "<c'_e'>4 <c'_e'>4", "S1.1S S2.2S", "only the tied note above loses its sign" },
  { "<g'_b'>4 |double <g'_b'>4", "<cis'~_eis'>4 |double <cis'_eis'>4", "A1.1S A1.2S A2.2S", "only the tied note below loses its sign" },
  { "<gis'_b'>4~ |double <gis'_b'>4", "<c'_e'>4 |double <c'_gis'>4", "A2.2S S1.1S", "a unison that is tied above and new below" },
  { "<g'_b'>4 |double <gis'_b'>4", "<c'_gis'>4~ |double <c'_gis'>4", "A1.2S S1.1N S2.1S", "a unison that is tied below and new above" },
  { "<gis'~_b'>4 <gis'_b'>4", "<e'_g'>4 <e'_f'>4", "A1.2N S1.1S S2.1S", "tied after two alterations, above" },
  { "<g'_b'>4 <a'_b'>4", "<e'_gis'~>4 <e'_gis'>4", "A1.2S A2.2S S1.1N", "tied after two alterations, below" },
  { "<g'_gis'>4~ <g'_gis'>4", "<c'_ges'>4 <c'_e'>4", "A1.2F S1.1N S1.2S S2.1N S2.2S", "tied alterations above, after one of the other voice" },
  { "<ges'_b'>4 <a'_b'>4", "<g'_gis'>4~ <g'_gis'>4", "A1.1N A1.2S A2.1N A2.2S S1.1F", "tied alterations below, after one of the other voice" },
  { "<gis'_b'>4~ |maior <gis'_b'>4 <gis'_b'>4", "<c'_e'>4 <c'_e'>4 <c'_e'>4", "S1.1S S3.1S", "a maior under a tie above", "4/4" },
  { "<g'_b'>4 |maior <g'_b'>4 <g'_b'>4", "<cis'_e'>4~ <cis'_e'>4 <cis'_e'>4", "A1.1S A3.1S", "a maior over a tie below", "4/4" },
  { "<gis'_b'>4 |maior <gis'_b'>4 <gis'_b'>4", "<c'_e'>4 <c'_e'>4 <c'_e'>4", "S1.1S S2.1S", "a maior of the upper voice repeats its sign", "4/4" },
  { "<g'_b'>4 |maior <g'_b'>4 <g'_b'>4", "<cis'_e'>4 <cis'_e'>4 <cis'_e'>4", "A1.1S A2.1S", "and that of the other voice", "4/4" },
  { "<gis'_b'>4~ / <gis'_b'>4", "<cis'~_eis'>4 / <cis'_eis'>4", "2:A2.1S 2:S2.1S A1.1S A1.2S S1.1S", "tied notes have their signs again on a new line" },
  { "<g'_b'>4 key:2 <f'_b'>4", "<cis'_e'>4~ key:2 <cis'_e'>4", "A1.1S S2.1N", "a new key under a tie below" },
  { "<cis''_e''>4~ key:-1 <cis''_e''>4", "<c'_e'>4 key:-1 <b_d'>4", "A2.1N S1.1S S2.1S", "a new key under a tie above" },
} do
  T.equal(signs(engrave(hymn(case[1], case[2], { meter = case[5] }))), case[3], case[4])
end

-- The ink of the signs of a system: no two overlap, and all are before the heads of both voices.
for _, case in ipairs {
  { "<gis'_bis'_dis''>4", "<cis'_eis'_fisis'>4", 6 }, { "<aes'_ces''>4", "<ees'_ges'>4", 4 }, { "<gis'_b'>2", "<cis'_gis'>4 d'4", 2 },
  { "<ais''_cis'''>4", "<dis''_fis''>4", 4 }, { "<cis'_e'>4", "<gis_ais>4", 3 }, { "gis'4", "<dis'_fis'>4", 3 }, { "<gis'_b'>4", "fis'4", 2 },
  { "<cis'_eis'>4", "<ais'_cis''>4", 4 },
} do
  for _, seconds in ipairs { "upper-left", "lower-left" } do
    local label = case[1] .. " over " .. case[2] .. " " .. seconds
    local system = engrave(hymn(case[1], case[2]), { voice_seconds = seconds })[1]
    local found, first = ink(system, "accidental"), math.huge
    T.equal(#found, case[3], label .. ": the number of signs")
    for _, op in ipairs(ink(system, "note")) do if op.id == "S1" or op.id == "A1" then first = math.min(first, op.center) end end
    for i, op in ipairs(found) do
      local box = font:box(op.name)
      T.check(op.x + box.right < first, label .. ": a sign before the heads of both")
      for _, line in ipairs(ink(system, "leger")) do
        local apart = op.x + box.right <= line.x1 - 0.1 + 1e-6 or line.y1 >= op.y + box.top or line.y2 <= op.y + box.bottom
        T.check(apart, label .. ": a sign clear of the ledger lines")
      end
      for k = 1, i - 1 do
        local other = found[k]
        local b = font:box(other.name)
        T.check(op.x + box.right <= other.x + b.left + 1e-6 or other.x + b.right <= op.x + box.left + 1e-6
          or op.y + box.top <= other.y + b.bottom + 1e-6 or other.y + b.top <= op.y + box.bottom + 1e-6, label .. ": two signs apart")
      end
    end
  end
end

-- Different signs of one step stand in the order of the heads, whatever other signs there are.
-- Both are read by their places, and not by the note that the report names.
local value = { accidentalSharp = "s", accidentalFlat = "f", accidentalNatural = "n" }
for _, case in ipairs {
  { "<gis'_b'>4", "<d'_g'>4", "n s" }, { "<gis'_bis'>4", "<d'_g'>4", "n s" }, { "<gis'_bis'>4", "<dis'_g'>4", "n s" }, { "<gis'_b'>4", "<dis'_g'>4", "n s" },
  { "<g'_b'>4", "<d'_gis'>4", "s n" }, { "<g'_bes'>4", "<d'_gis'>4", "s n" }, { "<g'_bes'>4", "<dis'_gis'>4", "s n" }, { "<g'_bes'>4", "<bes_ees'_gis'>4", "s n" },
  { "<ges'_bes'>4", "g'4", "n f" }, { "<ges'_b'>4", "g'4", "n f" }, { "ges'4", "<d'_g'>4", "n f" }, { "ges'4", "<dis'_g'>4", "n f" },
  { "g'4", "<ees'_ges'>4", "f n" }, { "<g'_gis'_bis'>4", "<c'_e'>4", "n s" }, { "<b'_dis''>4", "<dis'_g'_gis'>4", "n s" },
  { "<gis'_ais'_cis''>4", "<dis'_eis'_g'>4", "n s" }, { "<g'_gis'_bes'>4", "<d'_ges'>4", "f n s" },
  { "<g'_gis'>4", "<e'_gis'>4", "s n" }, { "<g'_gis'_b'>4", "<dis'_gis'>4", "s n" }, -- the sharp counts for the first head
} do
  for _, duration in ipairs { "4", "2" } do -- the longer note above changes only the distance
    local label = case[1] .. duration .. " over " .. case[2]
    local system = engrave(hymn((case[1]:gsub("4$", duration)), case[2]))[1]
    local found, y = {}, -1 -- the height of g'
    for _, op in ipairs(ink(system, "accidental")) do if op.y == y then found[#found + 1] = op end end
    table.sort(found, function(p, q) return p.x < q.x end)
    for i, op in ipairs(found) do found[i] = value[op.name] end
    T.equal(table.concat(found, " "), case[3], "signs in the order of the heads: " .. label)
  end
end

-- Chords in one line have the signs of one chord with all their notes, also in their places.
for _, case in ipairs { { "<gis'_bis'_dis''>", "<cis'_eis'>", "<cis'_eis'_gis'_bis'_dis''>" }, { "<ais'_fis''>", "<cis'_eis'>", "<cis'_eis'_ais'_fis''>" }, { "gis'", "<ais_dis'>", "<ais_dis'_gis'>" } } do
  local function places(system)
    local out, x = {}, main(system, "S1")
    for _, op in ipairs(ink(system, "accidental")) do out[#out + 1] = ("%5.2f %.4f"):format(op.y, op.x - x) end
    table.sort(out)
    return table.concat(out, ", ")
  end
  local one = model.new { mode = "measured" }
  one:add_staff { id = "st" }
  one:add_voice { id = "S", staff = "st" }
  play(one, "S", case[3] .. "4")
  T.equal(places(engrave(hymn(case[1] .. "4", case[2] .. "4"))[1]), places(engrave(one)[1]), "signs as in one chord: " .. case[3])
end
-- A ledger line of the chord on the right does not send a sign away from the one on the left.
for _, case in ipairs { { "<c'_e'>4", "<gis_b>4", "S1" }, { "<c''_gis''>4", "<d''_f''>4", "A1" } } do
  local system = engrave(hymn(case[1], case[2]))[1]
  local sign = ink(system, "accidental")[1]
  T.near(main(system, case[3]) - width / 2 - sign.x - font:box(sign.name).right, 0.2, 1e-6, "the sign of " .. sign.note .. " is beside the heads")
end

-- 3. Dots, from the highest to the lowest
local function dots(system)
  local list = ink(system, "dot")
  table.sort(list, function(a, b) return a.y > b.y end)
  local heights = {}
  for i, op in ipairs(list) do heights[i] = ("%g"):format(op.y) end
  return list, table.concat(heights, " ")
end
for _, case in ipairs {
  { "<g'_b'>4.", "<c'_e'>4.", "0.5 -0.5 -1.5 -2.5", "apart" },
  { "<g'_b'>4.", "<c'_g'>4.", "0.5 -0.5 -2.5", "a shared note has one dot" },
  { "<g'_b'>4.", "<f'_g'>4.", "0.5 -0.5 -1.5", "a shared note over a second" },
  { "<g'_gis'>4.", "<c'_e'>4.", "-0.5 -1.5 -2.5 -3.5", "two alterations of one step above" },
  { "<g'_b'>4.", "<d'_dis'>4.", "0.5 -0.5 -1.5 -2.5", "two alterations of one step below" },
  { "<b'_c''>4.", "<e'_g'>4.", "0.5 -0.5 -1.5 -2.5", "a dot that a second above sends down takes the place of one below" },
  { "<g'_b'>4.", "<d'_f'>4.", "0.5 -0.5 -1.5 -2.5", "a second" },
  { "g'4.", "<d'_f'>4.", "-0.5 -1.5 -2.5", "a second under a note" },
  { "<a'_c''>4.", "g'4.", "0.5 -0.5 -1.5", "a second over a note" },
  { "<a'_c''>4 e''8", "<e'_g'>4.", "-1.5 -2.5", "only below: not at the height of the upper note" },
  { "<g'_b'>4.", "<d'_f'>4 d'8", "0.5 -0.5", "only above" },
  { "<d'_ees'_g'>8", "<g_a_bes>4.", "-3.5 -4.5 -5.5", "only below, in one line: not at the height of the notes above" },
  { "<f'_g'_a''>4.", "d'4 d'8", "3.5 -0.5 -1.5", "only above, in one line" },
  { "<b'_c''>4.", "a'4 d'8", "1.5 0.5", "only above: not at the height of the lower note" },
} do
  local system = engrave(hymn(case[1], case[2]))[1]
  local list, heights = dots(system)
  T.equal(heights, case[3], "dots, " .. case[4])
  local right = -math.huge
  for _, op in ipairs(ink(system, "note")) do
    -- in one line the displaced heads of the other voice are higher than the dots
    local counts = not (op.displaced and case[4]:find("in one line"))
    if counts and (op.id == "S1" or op.id == "A1") then right = math.max(right, op.center + width / 2) end
  end
  for _, op in ipairs(list) do
    T.near(op.x, list[1].x, 1e-6, "dots, " .. case[4] .. ": one column")
    T.check(op.x > right, "dots, " .. case[4] .. ": after all heads")
  end
end
do -- in one line, the dots of the lower voice stand beside its heads, under a displaced one
  local system = engrave(hymn("<g'_a'>4 g'8", "<c'_e'>4."))[1]
  local list, displaced = ink(system, "dot"), nil
  for _, op in ipairs(ink(system, "note", "S")) do displaced = displaced or op.displaced and op end
  T.equal(#list, 2, "two dots under a displaced head")
  for _, op in ipairs(list) do T.check(op.x < displaced.center + width / 2, "the dots are not moved for a displaced head") end
end
do -- two voices aside: each has its dots after its own heads
  local list = dots(engrave(hymn("<g'_b'>2.", "<c'_g'>4. d'4."))[1])
  local at = { S = {}, A = {} }
  for _, op in ipairs(list) do table.insert(at[op.voice], op.x) end
  T.check(at.A[1] < at.S[1], "the dots of the chord on the left are between the chords")
  local system = engrave(hymn("<g'_b'>2.", "<c'_g'>4. d'4."))[1]
  T.check(main(system, "S1") - font:box("noteheadHalf").right / 2 >= at.A[1] + font:box("augmentationDot").right + 0.2 - 1e-6, "and clear of the second")
end
for _, case in ipairs { { "<g'_b'>8.", "<d'_f'>8." }, { "<a'_b'>8.", "<d'_g'>8." }, { "<c''_d''>8.", "<e'_a'>8." }, { "<a'_d''>8.", "<d'_f'>8." } } do -- the flag above
  local system = engrave(hymn(case[1], case[2]))[1]
  local flag, dot = ink(system, "flag", "S")[1], font:box("augmentationDot")
  local box = font:box(flag.name)
  for _, op in ipairs(ink(system, "dot")) do
    T.check(op.x + dot.left >= flag.x + box.right or op.y + dot.top <= flag.y + box.bottom, "a dot clear of the flag: " .. case[1] .. " over " .. case[2])
  end
end
for _, case in ipairs { { "<g'_b'>4.", "<d'_f'>4." }, { "<g'_b'>4.", "<d'_f'>4 d'8" }, { "<c''_d''>4.", "<e'_a'>4." }, { "<g'_b'>4 e''8", "<d'_f'>4." } } do -- room for the dots
  local function gap(up, down)
    local system = engrave(hymn(up .. " <g'_b'>4", down .. " <c'_e'>4"), { width = 1000 })[1]
    local right, next_head = -math.huge, math.huge
    for _, op in ipairs(system.ops) do
      if (op.role == "dot" or op.role == "note") and (op.note or op.id):sub(2) == "1" then
        right = math.max(right, op.x + font:box(op.name).right)
      elseif op.role == "note" or op.role == "stem" and op.note:sub(2) ~= "1" then next_head = math.min(next_head, op.x or op.x1) end
    end
    return next_head - right
  end
  T.check(gap(case[1], case[2]) > 0.5, "white after the dots: " .. case[1] .. " over " .. case[2])
  -- the lower voice ends there, so that the bar follows the dots
  local system = engrave(hymn(case[1] .. " |double <g'_b'>4", case[2]:match("%S+")))[1]
  local right = -math.huge
  for _, op in ipairs(ink(system, "dot")) do right = math.max(right, op.x + font:box(op.name).right) end
  local bar = ink(system, "bar")[1]
  if case[1]:find("%.") then T.check(bar.x1 - right > 2.5, "white before a bar: " .. bar.x1 - right) end
end

-- 4. A rest keeps clear of all notes of the other voice
for _, case in ipairs { { "r4", "<c'_c''>4", "S", 1 }, { "r4", "<c'_c''_g''>4", "S", 1 }, { "<g_c''>4", "r4", "A", -1 }, { "<c'_g'_c''>4", "r4", "A", -1 } } do
  local system = engrave(hymn(case[1], case[2]))[1]
  local rest = ink(system, "rest")[1]
  local box = font:box(rest.name)
  T.equal(rest.voice, case[3], "the rest of " .. case[3])
  for _, op in ipairs(ink(system, "note")) do
    local clear = case[4] == 1 and rest.y + box.bottom - op.y - head.top or op.y + head.bottom - rest.y - box.top
    T.check(clear >= 0.2 - 1e-6, "the rest of " .. case[3] .. " clear of every head: " .. clear)
  end
end

-- 5. Ties: on the side of the voice, after the ink of both voices and before it
for _, case in ipairs {
  { "<g'_b'>2~ <g'_b'>2", "<c'_e'>2 <d'_f'>2", "S", 2, "both notes above" },
  { "<g'_b'>2 <g'_b'>2", "<c'_e'>2~ <c'_e'>2", "A", 2, "both notes below" },
  { "<g'~_b'>2 <g'_cis''>2", "<c'_e'>2 <d'_fis'>2", "S", 1, "one note above" },
  { "<g'_b'>2 <gis'_b'>2", "<c'_e'~>2 <cis'_e'>2", "A", 1, "one note below" },
  { "<g'_b'>2.~ <g'_b'>2", "<d'_f'>2. <ees'_g'>2", "S", 2, "over dots and a shared note" },
  { "<g'_b'>2 <ges'_b'>4", "<c'_g'>4~ <c'_g'>4 <c'_g'>4", "A", 2, "from a chord beside another one" },
  { "<g'_b'>4 <g'_b'>2", "<c'_g'>4~ <c'_g'>4", "A", 2, "to a chord beside another one" },
  { "<g'_b'>8~ <g'_b'>8", "<c'_f'>8 <d'_f'>8", "S", 2, "with flags" },
  { "b'2~ <g'_b'>2", "<c'_e'>2 <d'_fis'>2", "S", 1, "from a note alone into a chord" },
  { "<g'_b'>2 a'2", "<c'_e'>2~ e'2", "A", 1, "from a chord into a note alone" },
} do
  local system = engrave(hymn(case[1], case[2], { meter = "4/4" }))[1]
  local ties = ink(system, "tie")
  T.equal(#ties, case[4], "ties of " .. case[5])
  for _, tie in ipairs(ties) do
    T.equal(tie.voice, case[3], "the voice of " .. case[5])
    local middle = (tie.outer[4] + tie.outer[6]) / 2
    T.equal(middle > math.max(tie.outer[2], tie.outer[8]), case[3] == "S", "the side of ties, " .. case[5])
    T.check(tie.x2 - tie.x1 > 0.6, "room for ties, " .. case[5])
    for _, op in ipairs(system.ops) do
      if op.role == "note" and op.id:sub(2) == "1" then T.check(tie.x1 > op.center + width / 2, "after the heads of both voices, " .. case[5])
      elseif op.role == "note" and op.id == tie.last then T.check(tie.x2 < op.center - width / 2, "before the heads, " .. case[5])
      elseif op.role == "dot" and (op.note == "S1" or op.note == "A1") then T.check(tie.x1 > op.x, "after the dots, " .. case[5])
      elseif op.role == "accidental" and op.note:sub(2) == "2" and #ties == 2 then T.check(tie.x2 < op.x, "before the signs of both voices, " .. case[5]) end
    end
  end
end
for _, case in ipairs { { "<g'_b'>4~ clef:alto <g'_b'>4", "<c'_e'>4 clef:alto <c'_e'>4", 1 }, { "<g'_b'>4 clef:alto <g'_b'>4", "<c'_e'>4~ clef:alto <c'_e'>4", -1 },
  { "<g'_b'>4~ clef:bass <g'_b'>4", "<c'_e'>4 clef:bass <c'_e'>4", 1 }, { "<a''_c'''>4 clef:treble <g'_b'>4", "<c'_e'>4~ clef:treble <c'_e'>4", -1, "bass" },
  -- with a deep arch
  { "<e_g_c'_e'_g'>64~ clef:treble_8 <e_g_c'_e'_g'>64", "c64 clef:treble_8 c64", 1, "alto" }, { "b'64 clef:treble_8 b'64", "<e_g_c'_e'_g'>64~ clef:treble_8 <e_g_c'_e'_g'>64", -1, "alto" } } do
  local warnings = {}
  local s = hymn(case[1], case[2], { clef = case[4] })
  local system = engrave(s, { warn = function(_, message) warnings[#warnings + 1] = message end })[1]
  local ties = ink(system, "tie")
  T.equal(#ties, case[4] == "alto" and 5 or 2, "ties across a clef")
  for _, tie in ipairs(ties) do T.equal(tie.below and true or false, case[3] < 0, "across a clef a tie stays on the side of its voice") end
  for _, op in ipairs(warnings) do T.check(not op:find("deep arch", 1, true), "no warning for a side that nobody chose: " .. op) end
end
for _, case in ipairs { { "<g'_b'>2 / <g'_b'>2", "<c'_gis'>2~ / <c'_gis'>2" }, { "<gis'_b'>2~ / <gis'_b'>2", "<c'_g'>2 / <c'_g'>2" } } do
  local first = engrave(hymn(case[1], case[2]), { width = 30 })[1] -- at the end of a line, beside another chord
  for _, tie in ipairs(ink(first, "tie")) do
    T.check(tie.x2 - tie.x1 > 0.69 and tie.x2 < first.width, "room for half a tie: " .. tie.x2 - tie.x1)
  end
end
do -- a side that the author asks for
  for _, case in ipairs { { "S", "below" }, { "A", "above" } } do
    local s = hymn("", "")
    for _, voice in ipairs { "S", "A" } do
      for i = 1, 2 do
        s:add_note { voice = voice, id = voice .. i, text = voice == "S" and "<g' b'>4" or "<c' e'>4", tie = i == 1 and voice == case[1] and case[2] or nil }
      end
    end
    for _, tie in ipairs(ink(engrave(s)[1], "tie")) do T.equal(tie.below and "below" or "above", case[2], "tie=" .. case[2] .. " in the voice " .. case[1]) end
  end
end

-- 6. What stands around: a new key before the signs of both voices, lyrics and symbols
for _, case in ipairs { { "<gis'_b'>4", "<c'_e'>4" }, { "<g'_b'>4", "<cis'_e'>4" }, { "<g'_bes'>4", "<dis'_f'>4" }, { "<gis'_cis''>4", "<dis'_fis'>4" } } do
  local system = engrave(hymn("<g'_b'>4 key:-1 " .. case[1], "<c'_e'>4 key:-1 " .. case[2]))[1]
  local change, left = ink(system, "key-change"), math.huge
  T.equal(#change, 1, "one new key")
  for _, op in ipairs(ink(system, "accidental")) do left = math.min(left, op.x + font:box(op.name).left) end
  T.check(change[1].x + font:box(change[1].name).right < left - 1.9, "the new key before the signs of " .. case[1] .. " and " .. case[2])
end
for _, voice in ipairs { "S", "A" } do
  local s = hymn("<g'_a'>4", "<e'_f'>4")
  s:add_syllable { note = voice .. "1", stanza = 1, text = T.text(3) }
  s:add_symbol { note = voice .. "1", text = "C", print = { width = 1.7, height = 1.8, depth = 0 } }
  local system = engrave(s)[1]
  T.near(ink(system, "syllable")[1].center, main(system, voice .. "1"), 1e-6, "a syllable under the main heads of " .. voice)
  T.near(ink(system, "chord-symbol")[1].x, main(system, voice .. "1") - width / 2, 0.02, "a symbol over the main heads of " .. voice)
end
-- Nor do they share a head, whichever voice has the additional note, and of any size.
for _, size in ipairs { "normal", "small" } do
  for _, case in ipairs { { "S", "gis'4", "<c'_gis'>4" }, { "A", "<gis'_b'>4", "gis'4" } } do
    local label = "an additional note of the voice " .. case[1] .. ", " .. size
    local s = hymn(case[1] == "S" and "" or case[2], case[1] == "A" and "" or case[3])
    s:add_note { voice = case[1], id = case[1] .. "1", text = case[1] == "S" and case[2] or case[3], ["function"] = "additional" }
    local system = engrave(s, { additional_size = size })[1]
    T.equal(#ink(system, "note"), 3, label .. ": every head")
    T.equal(#ink(system, "accidental"), 1, label .. ": one sign")
    T.check(main(system, "S1") > main(system, "A1") + width, label .. ": the upper voice on the right")
    for _, op in ipairs(ink(system, "parenthesis")) do
      local box, scale = font:box(op.name), op.scale or 1
      for _, other in ipairs(ink(system, "note", case[1] == "S" and "A" or "S")) do
        T.check(op.x + box.left * scale >= other.center + width / 2 - 1e-6 or op.x + box.right * scale <= other.center - width / 2 + 1e-6,
          label .. ": parentheses clear of the chord")
      end
    end
  end
end
do -- an additional note in parentheses beside a chord, on either side of a second
  for _, case in ipairs { { "S", "f'4", "<c'_e'>4" }, { "A", "<g'_b'>4", "f'4" }, { "A", "<g'_a'>4", "f'4" } } do
    local s = hymn(case[1] == "S" and "" or case[2], case[1] == "A" and "" or case[3])
    s:add_note { voice = case[1], id = case[1] .. "1", text = case[1] == "S" and case[2] or case[3], ["function"] = "additional" }
    local system = engrave(s)[1]
    local parens = ink(system, "parenthesis")
    T.equal(#parens, 2, "two parentheses")
    for _, op in ipairs(parens) do
      local box = font:box(op.name)
      for _, other in ipairs(ink(system, "note", case[1] == "S" and "A" or "S")) do
        T.check(op.x + box.left >= other.center + width / 2 - 1e-6 or op.x + box.right <= other.center - width / 2 + 1e-6
          or op.y + box.top <= other.y + head.bottom or op.y + box.bottom >= other.y + head.top, "parentheses clear of the chord")
      end
    end
  end
end

for _, case in ipairs { { "S", "<c'_e'>4.", "g'4" }, { "A", "<g'_b'>4.", "e'4" } } do -- the dots of a chord under or over one
  local s = hymn(case[1] == "A" and case[2] or "", case[1] == "S" and case[2] or "")
  s:add_note { voice = case[1], text = case[3], ["function"] = "additional" }
  local system, right = engrave(s)[1], -math.huge
  for _, op in ipairs(ink(system, "parenthesis")) do right = math.max(right, op.x + font:box(op.name).right) end
  for _, op in ipairs(ink(system, "dot")) do T.check(op.x > right, "a dot after the parentheses of the voice " .. case[1]) end
end

-- 7. The same music in SATB on two staves, and under a voice in the two hands of an organ
do
  local up, down = "<gis'_b'>4. <g'_a'>8~ <g'_a'>4 <c''_e''>4", "<cis'_g'>4. <e'_f'>8 <cis'~_g'>4 <cis'_b'>4"
  local function places(system, staff)
    local out, x = {}, nil
    for _, op in ipairs(system.ops) do
      if op.staff == staff and (op.role == "note" or op.role == "accidental" or op.role == "dot" or op.role == "stem" or op.role == "tie") then
        x = x or op.x or op.x1
        out[#out + 1] = ("%s %s %.4f"):format(op.role, op.name or "", (op.x or op.x1) - x)
      end
    end
    return table.concat(out, "\n")
  end
  local alone = places(engrave(hymn(up, down, { meter = "4/4" }))[1], "st")
  for _, kind in ipairs { "satb", "organ" } do
    local s = model.new { mode = "measured" }
    if kind == "organ" then
      s:add_staff { id = "v", meter = "4/4" }
      s:add_voice { id = "V", staff = "v" }
    end
    for _, id in ipairs { "u", "l" } do
      s:add_staff { id = id, meter = "4/4", group = kind == "organ" and "organ" or nil }
      for _, voice in ipairs { "1", "2" } do s:add_voice { id = id .. voice, staff = id } end
    end
    if kind == "organ" then play(s, "V", "g'4. g'8 g'4 g'4") end
    for _, id in ipairs { "u", "l" } do
      play(s, id .. "1", up)
      play(s, id .. "2", down)
    end
    local system = engrave(s)[1]
    T.equal(places(system, "u"), alone, kind .. ": the upper staff")
    T.equal(places(system, "l"), alone, kind .. ": the lower staff")
  end
end
do -- two hands, one with chords in the voices: the other staff makes way for them
  local s = model.new { mode = "measured" }
  s:add_staff { id = "v" }
  s:add_voice { id = "V", staff = "v" }
  s:add_staff { id = "r", group = "organ" }
  s:add_staff { id = "l", group = "organ" }
  for _, voice in ipairs { "R1", "R2" } do s:add_voice { id = voice, staff = "r" } end
  s:add_voice { id = "L1", staff = "l" }
  play(s, "V", "g'4 a'4")
  play(s, "R1", "<g'_b'>4 <a'_c''>4")
  play(s, "R2", "<d'_f'>4 <c'_e'>4")
  play(s, "L1", "<c'_e'>4 <d'_f'>4")
  local system = engrave(s)[1]
  T.near(main(system, "V1"), main(system, "R11"), 1e-6, "the main heads of all staves stand together")
  T.near(main(system, "L11"), main(system, "R11"), 1e-6, "also of the other hand")
end
