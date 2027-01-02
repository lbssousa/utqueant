-- Two voices on the staff of a score with one staff, and on the staves of an organ.
local T, font = ...
local model = require("utqueant.model")
local layout = require("utqueant.layout")

-- staves: a list of { id, group, settings, voice, music, voice, music... }. The music has notes,
-- |bars (|type:span:id, or | alone for a single one), key:, clef: and meter: changes, and / for a line break.
local function score(staves, mode)
  local s = model.new { mode = mode or "measured" }
  for _, staff in ipairs(staves) do
    local settings = { id = staff[1], group = staff[2] or nil }
    for k, v in pairs(staff[3]) do settings[k] = v end
    s:add_staff(settings)
  end
  for _, staff in ipairs(staves) do
    for i = 4, #staff, 2 do s:add_voice { id = staff[i], staff = staff[1] } end
  end
  for _, staff in ipairs(staves) do
    for i = 4, #staff, 2 do
      local voice, count = staff[i], 0
      for token in staff[i + 1]:gmatch("%S+") do
        local kind, value = token:match("^(%l+):(.*)$")
        if token == "/" then s:add_break { voice = voice }
        elseif token:sub(1, 1) == "|" then
          local type, span, id = token:match("^|([^:]*):?([^:]*):?(.*)$")
          s:add_bar { voice = voice, type = type ~= "" and type or "single", span = span ~= "" and span or nil, id = id ~= "" and id or nil }
        elseif kind then s["set_" .. kind](s, value, { voice = voice })
        else
          count = count + 1
          s:add_note { voice = voice, id = voice .. count, text = (token:gsub("_", " ")) }
        end
      end
    end
  end
  return s
end
local function hymn(up, down, settings, mode) return score({ { "st", false, settings or {}, "S", up, "A", down } }, mode) end
local function organ(vocal, right, left, settings, mode) -- right, left: lists of the music of their voices
  local staves = { { "v", false, settings or {}, "V", vocal }, { "r", "organ", settings or {} }, { "l", "organ", settings or {} } }
  for i, hand in ipairs { right, left } do
    for k, music in ipairs(hand) do table.insert(staves[i + 1], (i == 1 and "R" or "L") .. k) table.insert(staves[i + 1], music) end
  end
  return score(staves, mode)
end
local function engrave(s, options)
  T.check(s:finish(), "a valid score: " .. tostring(s.errors[1] and s.errors[1].message))
  options = options or {}
  options.width, options.font = options.width or 100, font
  return layout.score(s, options)
end
local function ink(system, role, test)
  local out = {}
  for _, op in ipairs(system.ops) do if op.role == role and (not test or test(op)) then out[#out + 1] = op end end
  return out
end
local function of(voice) return function(op) return op.voice == voice end end

-- 1. One staff with two voices
do
  local s = hymn("g'4 fis'4 a'4 c''8 b'8 | r2 e'2", "e'4 fis'4 g'4 r4 | d'2 r2", { meter = "4/4", key = "1" })
  s:add_symbol { note = "S1", text = "Em", print = { width = 2, height = 1.5, depth = 0 } }
  s:add_symbol { note = "A5", text = "D7", print = { width = 2, height = 1.5, depth = 0 } } -- only there; a rest above
  s:add_syllable { note = "S1", stanza = 1, text = T.text(3) }
  s:add_syllable { note = "S1", stanza = 2, text = T.text(3) }
  s:add_syllable { note = "A1", stanza = 1, text = T.text(4) }
  s:add_slur { from = "S4", to = "S5" }
  s:add_slur { from = "A1", to = "A3" }
  local systems = assert(engrave(s, { system_sign = "brace" }))
  local one = systems[1]
  T.equal(#systems, 1, "one line")
  T.equal(#ink(one, "staff"), 5, "five staff lines")
  T.equal(#ink(one, "system-sign") + #ink(one, "system-line"), 0, "one staff has no sign and no line before it")
  T.equal(one.ops[1].x1, 0, "and is not indented")
  T.equal(#ink(one, "clef") * 10 + #ink(one, "key"), 11, "one clef and one signature")
  for _, op in ipairs(ink(one, "stem")) do T.equal(op.direction, op.voice == "S" and "up" or "down", "the stem of " .. op.note) end
  T.equal(#ink(one, "note"), 9, "the unison shares a head")
  T.equal(#ink(one, "stem"), 10, "which has both stems")
  T.equal(#ink(one, "bar"), 1, "one bar for both voices")
  local rests = ink(one, "rest")
  T.equal(#rests, 3, "every rest is printed")
  for _, op in ipairs(rests) do T.check(op.voice == "S" and op.y > 0 or op.voice == "A" and op.y < 0, "the rest " .. op.id .. " on the side of its voice") end
  local symbols, heads = ink(one, "chord-symbol"), {}
  for _, op in ipairs(ink(one, "note")) do heads[op.id] = op end
  T.equal(#symbols, 2, "the symbols of both voices")
  T.equal(symbols[1].y, symbols[2].y, "in one row")
  T.near(symbols[2].x, heads.A5.center - font:box("noteheadHalf").right / 2, 0.02, "over the only note of its time")
  local texts = ink(one, "syllable")
  T.check(texts[1].y > texts[2].y and texts[2].y > texts[3].y and texts[3].voice == "A", "the stanzas of the first voice, then those of the second")
  T.check(heads.A3.center > heads.S3.center + 1, "the upper note of a second on the left")
  T.check(heads.A3.center < heads.S3.center + 1.3, "and both heads together")
  for _, op in ipairs(ink(one, "slur")) do
    local middle = (op.outer[4] + op.outer[6]) / 2
    T.equal(middle > (op.outer[2] + op.outer[8]) / 2, op.voice == "S", "the slur of " .. op.voice .. " is outside")
  end
  T.equal(#ink(one, "slur"), 2, "one slur in each voice")
end
do
  local s = hymn("g'4 a'4", "e'4 g'4")
  local sys = assert(engrave(s, { voice_seconds = "lower-left" }))[1]
  local heads = ink(sys, "note")
  T.check(heads[2].center > heads[4].center + 1, "voice-seconds=lower-left on one staff")
end
do -- ties to the next line, and a second voice that holds its note
  local systems = assert(engrave(hymn("g'2 a'2~ / a'2 b'2", "e'1~ / e'1", { meter = "4/4" })))
  T.equal(#systems, 2, "a break under two ties")
  for i, system in ipairs(systems) do
    local ties = ink(system, "tie")
    T.equal(#ties, 2, "half a tie of each voice")
    for _, tie in ipairs(ties) do
      local far = tie.voice == "S" and tie.top or tie.bottom
      T.check(tie.voice == "S" and far > 0 or tie.voice == "A" and far < -2, ("line %d: the tie of %s is outside"):format(i, tie.voice))
    end
  end
  local result, problem = engrave(hymn("g'4 / a'4", "e'2"))
  T.check(not result and problem.message:find("would cut a note, rest or tuplet in voice 'A'", 1, true), "a break under a held note")
end
do -- the reach of a bar means nothing on one staff, and the model keeps it
  for _, span in ipairs { "voice", "staff", "group", "mensurstrich" } do
    local s = hymn("g'4 |double:" .. span .. " a'4", "e'4 f'4", { meter = "1/4" })
    local bars = ink(assert(engrave(s))[1], "bar")
    T.equal(#bars, 2, "a double bar with span=" .. span .. " hides the automatic one")
    for _, op in ipairs(bars) do T.equal(op.y1 * 10 + op.y2, -18, "from the bottom line to the top one") end
    for _, event in ipairs(s.voices[1].events) do if event.kind == "bar" then T.equal(event.span, span, "the reach in the model") end end
  end
  local sys = assert(engrave(hymn("g'4 |maior-dotted:group a'4", "e'4 f'4")))[1]
  T.check(#ink(sys, "bar") > 4, "a dotted bar with span=group keeps its dots")
end
-- A bar that one voice has, with a change that both have: as if both voices had the bar
for _, bar in ipairs { "|repeat-start", "|repeat-end", "|double" } do
  for _, change in ipairs { "meter:3/4", "key:2", "clef:alto" } do
    local function places(up, down)
      local out = {}
      for _, op in ipairs(assert(engrave(hymn("g'2 " .. up .. change .. " g'2", "e'2 " .. down .. change .. " e'2", { meter = "2/4" })))[1].ops) do
        if op.role == "bar" or op.role == "repeat-dot" or op.role:find("-change$") then
          out[#out + 1] = ("%s %.3f"):format(op.role, op.x or op.x1)
        end
      end
      table.sort(out)
      return table.concat(out, ", ")
    end
    local both = places(bar .. " ", bar .. " ")
    T.equal(places(bar .. " ", ""), both, bar .. " of the first voice, " .. change)
    T.equal(places("", bar .. " "), both, bar .. " of the second voice, " .. change)
  end
end
do -- lyrics for both voices
  local s = hymn("g'4 a'4", "e'4 f'4")
  s:add_syllable { note = "S1", stanza = 1, text = T.text(2) }
  s:add_syllable { note = "S2", stanza = 1, text = T.text(2) }
  T.equal(#ink(assert(engrave(s))[1], "syllable"), 2, "the lyrics are written once")
  s = hymn("g'4 a'4", "e'4 f'4")
  s:add_syllable { note = "S1", stanza = 1, text = T.text(2) }
  s:add_syllable { note = "S2", stanza = 1, text = T.text(2) }
  T.equal(#ink(assert(engrave(s, { repeat_lyrics = "true" }))[1], "syllable"), 4, "repeat-lyrics=true copies them")
end
do -- a final change of meter in the shorter voice
  local s = hymn("g'4 a'4 meter:3/4", "e'4 f'4 g'4 a'4 b'4 c''4", { meter = "2/4" })
  T.check(s:finish(), "voices of different lengths")
  local at = {}
  for _, event in ipairs(s.voices[2].events) do if event.kind == "bar" then at[#at + 1] = tostring(event.time) end end
  T.equal(table.concat(at, " "), "1/2 5/4", "the meter of the shorter voice governs the other one")
  assert(layout.score(s, { width = 60, font = font }))
  T.equal(#ink(assert(engrave(hymn("g'4 a'4", "")))[1], "note"), 2, "a second voice without notes")
end

-- 2. An organ with two voices on its staves
-- The bars of each voice: type, span if it is not voice, i inside a measure, r restarts
local function bars(s)
  local out = {}
  for _, voice in ipairs(s.voices) do
    local list = {}
    for _, event in ipairs(voice.events) do
      if event.kind == "bar" then
        list[#list + 1] = event.type .. (event.span == "voice" and "" or ":" .. event.span) .. (event.inside and ":i" or "") .. (event.restarts and ":r" or "")
      end
    end
    out[voice.id] = table.concat(list, " ")
  end
  return out
end
for _, case in ipairs {
  { "g'4 |minima a'4", { "b'4 c''4", "b4 c'4" }, { "g4 f4" }, { R1 = "single:group", R2 = "single:group", L1 = "single:group" }, "a division" },
  { "g'4 |minima a'4", { "b'2", "b4 c'4" }, { "g4 f4" }, { R1 = "", R2 = "", L1 = "" }, "a division over a held note of one voice" },
  { "g'4 |minima a'4", { "b'4 c''4", "d'2" }, { "g4 f4", "g,4 f,4" }, { R1 = "", R2 = "", L1 = "", L2 = "" }, "a division over a held note of the second voice" },
  { "g'4 |minima a'4", { "b'4 c''4", "d'4 e'4" }, { "g2", "g,4 f,4" }, { R1 = "", R2 = "", L1 = "", L2 = "" }, "a division over a held note of the third voice" },
  { "g'4 |minima a'4", { "b'4 c''4", "b4 |double c'4" }, { "g4 f4" }, { R1 = "double:group", R2 = "double:group", L1 = "double:group" }, "a bar in the second voice" },
  { "g'4 |minima a'4", { "b'4 |minima c''4", "b4 c'4" }, { "g4 f4", "g,4 f,4" }, { R1 = "minima", R2 = "minima:staff", L1 = "single:staff", L2 = "single:staff" }, "a division on one staff" },
  { "g'4 |minima a'4", { "b'4 c''4", "b4 c'4" }, { "g4 f4", "g,4 |invisible f,4" }, { R1 = "invisible:group", R2 = "invisible:group", L1 = "invisible:group", L2 = "invisible:group" }, "no bar on the organ" },
  { "g'4 |minima a'4", { "b'4 |double c''4", "b4 |double c'4" }, { "g4 |double f4" }, { R1 = "double:group", R2 = "double:group", L1 = "double:group" }, "the same bar in all voices" },
  { "g'4 |minima a'4", { "b'4 |double:mensurstrich c''4", "b4 c'4" }, { "g4 f4" }, { R1 = "double:mensurstrich", R2 = "single:staff", L1 = "single:staff" }, "a mensurstrich replaces the bar of its own voice only" },
  { "g'4 |minima a'4", { "b'4 |double:staff c''4", "b4 |double:staff c'4" }, { "g4 |minima f4" }, { R1 = "double:staff", R2 = "double:staff", L1 = "minima" }, "one bar on each staff" },
  { "g'4 |finalis |repeat-start a'4", { "b'4 c''4", "b4 c'4" }, { "g4 f4" }, { R1 = "double:group repeat-start:group", R2 = "double:group repeat-start:group", L1 = "double:group repeat-start:group" }, "two bars at one place" },
  { "g'4 a'4 |final", { "b'4", "b4 c'4" }, { "g4" }, { R1 = "", R2 = "final:group", L1 = "" }, "voices that end before" },
  { "g'4 |double a'4", { "b'4", "b4 c'4" }, { "g4" }, { R1 = "", R2 = "double:group", L1 = "double:group" }, "no bar in the voice that ends there if the other one goes on" },
  { "g'4 |double", { "b'4", "b4" }, { "g4" }, { R1 = "double:group", R2 = "double:group", L1 = "double:group" }, "the last bar in all" },
} do
  local s = organ(case[1], case[2], case[3])
  T.check(s:finish(), case[5] .. ": valid")
  local found = bars(s)
  for id, wanted in pairs(case[4]) do T.equal(found[id], wanted, case[5] .. ": the bars of " .. id) end
  local result, problem = layout.score(s, { width = 80, font = font })
  if T.check(result, case[5] .. ": engraved: " .. tostring(problem and problem.message)) then
    local strokes = {} -- no stroke is printed twice
    for _, op in ipairs(ink(result[1], "bar")) do
      for _, other in ipairs(strokes) do
        T.check(math.abs(op.x1 - other.x1) > 0.01 or op.y1 > other.y2 - 1e-6 or other.y1 > op.y2 - 1e-6, case[5] .. ": one stroke at " .. op.x1)
      end
      strokes[#strokes + 1] = op
    end
  end
end
for _, case in ipairs {
  { { "b'4 |double c''4", "b4 |single c'4" }, { "g4 f4" }, "the double 'b1' of the voice 'R1' and the single 'b2' of the voice 'R2' are different bars" },
  { { "b'4 |minima c''4", "b4 |minor c'4" }, { "g4 f4" }, "the minima 'b1' of the voice 'R1' and the minor 'b2' of the voice 'R2' are different bars" },
  { { "b'4 |double:staff c''4", "b4 |double:staff |repeat-start:staff c'4" }, { "g4 f4" }, "the repeat-start 'b3' of the voice 'R2' are different bars" },
  { { "b'4 c''4", "b4 |double c'4" }, { "g4 f4", "g,4 |single f,4" }, "the double 'b1' of the voice 'R2' and the single 'b2' of the voice 'L2' are different bars" },
  -- the bar of R2 stays on its staff, and does not hide that of R1 from that of L1
  { { "b'4 |double:mensurstrich c''4", "d'4 |single:staff e'4" }, { "g4 |single:mensurstrich a4", "g,4 f,4" }, "the double 'b1' of the voice 'R1' and the single 'b3' of the voice 'L1' are different bars" },
} do
  local number = 0
  for _, hand in ipairs { case[1], case[2] } do
    for i, music in ipairs(hand) do hand[i] = music:gsub("|(%S+)", function(text)
      number = number + 1
      return "|" .. text .. (text:find(":") and "" or ":") .. ":b" .. number
    end) end
  end
  local s = organ("g'4 a'4", case[1], case[2])
  T.check(not s:finish() and s.errors[1].message:find(case[3], 1, true), ("refused: %s, not %s"):format(case[3], s.errors[1] and s.errors[1].message))
  T.equal(#s.errors, 1, "one error")
  T.check(s.errors[1] and s.errors[1].message:find("in one of its voices only", 1, true), "and what to do")
end

-- Measures and accidentals. The voice has the bars.
local function accidentals(system, staff)
  local out = {}
  for _, op in ipairs(system.ops) do
    if op.role == "accidental" and op.staff == staff then
      local best
      for _, head in ipairs(system.ops) do
        if head.role == "note" and head.staff == staff and head.y == op.y and head.x > op.x and (not best or head.x < best.x) then best = head end
      end
      out[#out + 1] = best.id .. op.name:sub(11, 11)
    end
  end
  table.sort(out)
  return table.concat(out, " ")
end
for _, case in ipairs {
  { "g'4 g'4 g'4 g'4", { "fis'4 r4 r4 f'4", "d'4 d'4 fis'4 d'4" }, "R11S R14N", "one memory for both voices" },
  { "g'4 g'4 |minima g'4 g'4", { "fis'4 g'4 g'4 g'4", "d'4 d'4 fis'4 d'4" }, "R11S R23S", "the organ bar of a division ends the accidentals" },
  { "g'4 g'4 |minima g'4 g'4", { "fis'4 g'4 g'4 g'4", "d'4 d'4 |invisible fis'4 d'4" }, "R11S", "an invisible bar does not" },
  { "g'4 g'4 |maior:group g'4 g'4", { "fis'4 g'2 g'4", "d'4 d'4 fis'4 d'4" }, "R11S R23S", "a maior through all staves repeats the sign" },
  { "g'4 g'4 |single:mensurstrich g'4 g'4", { "fis'4 g'4 g'4 g'4", "d'4 d'4 fis'4 d'4" }, "R11S R23S", "so does a bar between the staves" },
  { "g'4 g'4 g'4 g'4", { "fis'4 g'4 |single:staff g'4 g'4", "d'4 d'4 fis'4 d'4" }, "R11S R23S", "a bar of one voice ends those of both" },
  { "g'4 g'4 g'4 g'4", { "fis'4 g'4 g'4 g'4", "d'4 f'4 fis'4 d'4" }, "R11S R22N R23S", "every other alteration" },
  { "g'4 g'4 g'4 g'4", { "fis'4 g'4 f'4 g'4", "f'4 f'4 d'4 d'4" }, "R11S R21N R22N", "two alterations at once, then the next note" },
} do
  local s = organ(case[1], case[2], { "r2 r2" }, { meter = "4/4" })
  local systems = assert(engrave(s))
  T.equal(accidentals(systems[1], "r"), case[3], case[4])
end
for _, case in ipairs { -- without a meter, each of the two voices can have the only bar
  { "fis'4 |double fis'4", "d'4 d'4", "S1S S2S", "a bar of the first voice ends the accidentals" },
  { "fis'4 fis'4", "d'4 |double d'4", "S1S S2S", "a bar of the second voice ends the accidentals" },
  { "fis'4 fis'4", "d'4 |invisible d'4", "S1S", "an invisible bar does not" },
} do
  T.equal(accidentals(assert(engrave(hymn(case[1], case[2])))[1], "st"), case[3], case[4])
end
do -- a long bar of the voice over an organ without one: as with one voice on each staff
  for _, hand in ipairs { { "fis'8 |invisible fis'8" }, { "fis'8 |invisible fis'8", "d'8 |invisible d'8" } } do
    local one = assert(engrave(organ("g'8 |double:group g'8", hand, { "r8 |invisible r8" }, { meter = "4/4" })))[1]
    T.equal(accidentals(one, "r"), "R11S", "no bar, no new accidental: " .. #hand)
  end
end
do -- a break under a repeat where one voice ends: the repeat belongs to the next line only
  local s = organ("g'2 |repeat-start / key:2 g'2", { "g'2 key:2 g'2", "e'2" }, { "c'2 key:2 c'2" })
  local systems = assert(engrave(s))
  T.equal(#ink(systems[1], "repeat-dot") * 10 + #ink(systems[2], "repeat-dot"), 6, "repeat dots on the next line only")
end
do -- a bar through two staves that only the first voice has: accidentals and lyrics of the others
  local function satb(voice)
    local s = score { { "u", false, {}, "S", "g'4 |single:group g'4", "A", "e'4 e'4" }, { "l", false, { clef = "bass" }, "T", "cis'4 cis'4", "B", "c4 c4" } }
    for i = 1, 2 do s:add_syllable { note = voice .. i, stanza = 1, text = T.text(9) } end
    return assert(engrave(s, { repeat_lyrics = "false" }))[1]
  end
  T.equal(accidentals(satb("S"), "l"), "T1S T2S", "the bar ends the accidentals of the other staff")
  for _, voice in ipairs { "S", "A" } do
    local one = satb(voice)
    local bar, texts = ink(one, "bar")[1], ink(one, "syllable")
    T.check(texts[1].center + 4.5 < bar.x1 - 0.1 and texts[2].center - 4.5 > bar.x1 + 0.1, "the lyrics of " .. voice .. " are clear of the bar")
  end
end
do -- the left hand keeps its own memory, and the hands count their measures together
  local s = organ("g'4 g'4 |double g'4 g'4 g'4 g'4", { "b'2 b'2 b'2", "g'2 g'2 g'2" }, { "fis'2 fis'2 f'2", "d'2 d'2 d'2" }, { meter = "4/4" })
  local systems = assert(engrave(s))
  T.equal(accidentals(systems[1], "l") .. "/" .. accidentals(systems[1], "r"), "L11S L12S L13N/", "accidentals of the left hand only")
  local found = bars(s)
  for _, id in ipairs { "R1", "R2", "L1", "L2" } do T.equal(found[id], "double:group", "the same measures in " .. id) end
  s = organ("g'4 g'4 |double g'4 g'4 g'4 g'4 g'4", { "b'2 b'2 b'2 b'4", "g'2 |invisible g'2 g'2 g'4" }, { "d'2 d'2 d'2 d'4" }, { meter = "4/4" })
  T.check(s:finish(), "an invisible bar under a double one")
  found = bars(s)
  for _, id in ipairs { "R1", "R2", "L1" } do T.equal(found[id], "invisible:group:r single:group", "a measure begins under it in " .. id) end
end
do -- a staff with one voice and chords beside one with two voices
  local s = organ("g'4 a'4", { "<b_d'>4 <c'_e'>4" }, { "g4 a4", "g4 e4" })
  local one = assert(engrave(s))[1]
  T.equal(#ink(one, "note", function(op) return op.staff == "r" end), 4, "the chords of the right hand")
  T.equal(#ink(one, "note", function(op) return op.staff == "l" end), 3, "a shared head in the left one")
  T.equal(#ink(one, "stem", of("L2")), 2, "both stems of the lower voice")
  for _, stem in ipairs(ink(one, "stem", of("L2"))) do T.equal(stem.direction, "down", "the lower voice") end
  T.equal(#ink(one, "system-sign"), 1, "one brace")
end
do -- a change is written in both voices, and a voice that ended takes it from the other
  local result, problem = engrave(organ("g'4 a'4", { "b'4 key:2 c''4", "b4 c'4" }, { "g4 f4" }))
  T.check(not result and problem.message:find("both voices of staff 'r' need the same key change at 1/4", 1, true), "a change in one voice")
  result = engrave(organ("g'4 a'4", { "b'4 key:2 c''4", "b4" }, { "g4 f4" }))
  T.equal(#ink(assert(result)[1], "key-change"), 2, "a change after the end of the other voice")
end

-- 3. What is refused
local function refused(s, message, origin)
  T.check(s:finish(), "read and checked: " .. message)
  local result, problem = layout.score(s, { width = 80, font = font })
  T.check(not result and problem.message:find(message, 1, true), ("refused with '%s', not '%s'"):format(message, problem and problem.message or "nothing"))
  return problem
end
refused(hymn("g'", "e'", nil, "free"), "two voices on one staff are engraved only with mode=measured at present")
refused(score { { "st", false, {}, "S", "g'4", "A", "e'4", "T", "c'4" } }, "one staff has at most two voices at present, and this score has 3")
refused(hymn("<g'_b'>4", "e'4"), "chords are not supported yet on a staff shared by two voices")
refused(hymn("g'4", "<c'_e'>4"), "chords are not supported yet on a staff shared by two voices")
refused(organ("g'4", { "<g'_b'>4", "e'4" }, { "c4" }), "chords are not supported yet on a staff shared by two voices")
refused(organ("g'4", { "g'4", "e'4", "c'4" }, { "c4" }), "a staff of the organ has one voice or two, and 'r' has more")
refused(organ("g'", { "g'", "e'" }, { "c" }, nil, "free"), "two voices on one staff of the organ are engraved only with mode=measured at present")
