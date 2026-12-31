-- Two measured parts on a shared staff retain their own events.
local T, font = ...
local model = require("utqueant.model")
local layout = require("utqueant.layout")
local function choir(meter)
  local s = model.new { mode = "measured" }
  s:add_staff { id = "top", meter = meter }
  s:add_staff { id = "low", clef = "bass", meter = meter }
  for _, v in ipairs { "T", "S", "B", "A" } do
    s:add_voice { id = v, staff = (v == "T" or v == "B") and "low" or "top" }
  end
  return s
end
local function music(s, v, ...)
  for _, n in ipairs { ... } do s:add_note { text = n, voice = v } end
end
local function engrave(s, seconds)
  T.check(s:finish(), "valid SATB model")
  return layout.score(s, { width = 100, font = font, system_sign = "none", voice_seconds = seconds })
end
local function ink(sys, role, staff)
  local result = {}
  for _, op in ipairs(sys.ops) do
    if op.role == role and (not staff or op.staff == staff) then result[#result+1] = op end
  end
  return result
end
do
  local s = choir("4/4")
  music(s, "S", "fis'4", "a'2", "f'4")
  music(s, "A", "fis'4", "a'4", "g'4", "b'4")
  music(s, "T", "r4", "r4", "c'4", "g4")
  music(s, "B", "r4", "r4", "b4", "g4")
  local sys = assert(engrave(s))[1]
  T.equal(#ink(sys, "staff"), 10, "two staves")
  T.equal(#ink(sys, "clef"), 2, "one clef per staff")
  T.equal(#ink(sys, "meter"), 4, "one 4/4 per staff")
  T.equal(#ink(sys, "accidental"), 2, "one shared sharp then one cancellation")
  for _, op in ipairs(ink(sys, "stem")) do
    local upper = op.voice == "S" or op.voice == "T"
    T.equal(op.direction, upper and "up" or "down", "directions follow staff declaration order")
  end
  local top = ink(sys, "note", "top")
  T.equal(#top, 6, "one shared head, unequal values separate")
  T.check(top[2].center > top[4].center + 1.18, "same pitch but different durations")
  T.check(top[3].center > top[6].center + 1.18, "crossing voices")
  local low = ink(sys, "note", "low")
  T.equal(#low, 3, "aligned second then a shared head")
  T.near(low[3].center - low[1].center, 1.18, 1e-6, "the upper note of a second stands on the left")
  s = choir()
  music(s, "T", "c'4")
  music(s, "B", "b4")
  low = ink(assert(engrave(s, "lower-left"))[1], "note")
  T.check(low[1].center > low[2].center + 1.18, "and on the right with voice-seconds=lower-left")
  local rests = ink(sys, "rest")
  T.equal(#rests, 4, "both voices keep their rests")
  T.check(rests[1].y - rests[3].y > 3, "quarter rests have distinct spaces")
end
do
  local s = choir()
  music(s, "S", "fis'4", "a'4", "fis'4", "f'4")
  music(s, "A", "d'4", "fis'4", "f'4", "d'4")
  local sys = assert(engrave(s))[1]
  local signs = ink(sys, "accidental")
  T.equal(#signs, 4, "shared memory, split alteration and explicit next natural")
  T.equal(signs[1].name, "accidentalSharp", "initial sharp")
  T.equal(signs[2].name, "accidentalSharp", "sharp explicit in conflict")
  T.equal(signs[3].name, "accidentalNatural", "natural after conflict")
  T.equal(signs[4].name, "accidentalNatural", "natural explicit in conflict")
  T.equal(#ink(sys, "note"), 8, "different alterations keep both heads")
end
do
  local s = choir()
  music(s, "S", "gis'4")
  music(s, "A", "eis'4")
  local signs = ink(assert(engrave(s))[1], "accidental")
  T.check(signs[2].x - signs[1].x > 1, "two close accidentals in separate columns")
end
local values = { clef = "bass", key = "1", meter = "3/4" }
for kind, value in pairs(values) do
  for _, paired in ipairs { false, true } do
    local s = choir()
    for _, v in ipairs { "S", "A" } do
      music(s, v, "g'4")
      if paired or v == "S" then s["set_" .. kind](s, value, { voice = v }) end
      music(s, v, v == "S" and "a'4" or "f'4")
    end
    local lines, err = engrave(s)
    if paired then
      T.equal(#ink(lines[1], kind .. "-change"), kind == "meter" and 2 or 1, "a single " .. kind .. " change")
    else
      T.check(not lines and err.message:find("same " .. kind .. " change"), "unmatched " .. kind .. " change")
    end
  end
end
do
  local s = choir()
  music(s, "S", "a'8", "b'8")
  music(s, "A", "e'8", "f'8")
  s:add_break { voice = "A" }
  music(s, "A", "d'8")
  music(s, "S", "g'8")
  music(s, "B", "g,4")
  local lines = assert(engrave(s))
  T.equal(#lines, 2, "common break at the alto request")
  T.equal(#ink(lines[2], "clef"), 2, "one clef on a fully ended staff")
  for _, op in ipairs(ink(lines[1], "stem")) do
    T.equal(op.direction, op.voice == "B" and "down" or op.voice == "S" and "up" or "down", "beamed stems")
  end
  T.equal(#ink(lines[2], "flag"), 2, "opposite flags on the second system")
end
do
  local s = choir()
  music(s, "A", "r2")
  music(s, "T", "c4")
  s:add_break { voice = "T" }
  music(s, "T", "d4")
  local lines, err = engrave(s)
  T.check(not lines and err.message:find("would cut a note, rest or tuplet"), "no cut through a shared staff rest")
end

-- A reminder on the first note of a new line needs room beside the
-- second voice. The previous line has no such displacement.
do
  local s = choir()
  music(s, "S", "fis'4~")
  music(s, "A", "d'4")
  s:add_break { voice = "S" }
  music(s, "S", "fis'4")
  music(s, "A", "g'4")
  local lines = assert(engrave(s))
  local sign = ink(lines[2], "accidental")[1]
  local heads = ink(lines[2], "note")
  T.check(sign.x + font:box(sign.name).left > heads[2].x + font:box(heads[2].name).right,
    "the tied reminder clears the other head")
end
do
  local s = choir()
  music(s, "S", "f'4")
  music(s, "A", "d'4")
  s:set_clef("bass", { voice = "S" })
  s:set_key("1", { voice = "S" })
  music(s, "S", "f4")
  music(s, "T", "f2")
  s:add_break { voice = "T" }
  music(s, "T", "d2")
  local second = assert(engrave(s))[2]
  T.equal(ink(second, "clef", "top")[1].name, "fClef", "empty staff retains the last active clef")
  T.equal(#ink(second, "key", "top"), 1, "empty staff retains the last active key")
end
for _, ending in ipairs { "S", "A" } do
  local s = choir()
  local continuing = ending == "S" and "A" or "S"
  music(s, "S", "f'4")
  music(s, "A", "d'4")
  s:set_clef("bass", { voice = ending })
  s:set_key("1", { voice = ending })
  s:set_meter("3/4", { voice = ending })
  music(s, continuing, "f'4")
  local line = assert(engrave(s))[1]
  T.equal(#ink(line, "clef-change"), 1, "one trailing clef")
  T.equal(#ink(line, "key-change"), 1, "one trailing key")
  T.equal(#ink(line, "meter-change"), 2, "one trailing meter")
  T.equal(#ink(line, "accidental"), 1, "natural in the new key")
  local last
  for _, op in ipairs(ink(line, "note")) do
    if op.voice == continuing then last = op end
  end
  T.equal(last.y, 4.5, "continuing note uses new clef")
  T.equal(#s.ids[continuing].events, 2, "projected changes leave model intact")
end
do
  local s = choir("4/4")
  music(s, "S", "f'4")
  music(s, "A", "d'4")
  s:set_clef("treble", { voice = "S" })
  s:set_key("1", { voice = "A" })
  s:set_key("0", { voice = "A" })
  s:set_meter("4/4", { voice = "S" })
  music(s, "S", "f'4")
  music(s, "A", "d'4")
  local line = assert(engrave(s))[1]
  for _, kind in ipairs { "clef", "key", "meter" } do
    T.equal(#ink(line, kind .. "-change"), 0, "no visible change for a repeated or cancelled " .. kind)
  end
end

-- A single syllable can cover a break. A second stanza over the same
-- notes keeps its own extender but does not double the automatic slur.
do
  local s = choir()
  for _, id in ipairs { "S", "A", "T", "B" } do
    local pitch = ({ S = "f'", A = "c''", T = "a", B = "f" })[id]
    for k = 1, 4 do
      s:add_note { id = id .. k, voice = id, text = pitch .. "4" .. (k == 2 and id == "B" and "~" or "") }
      if k == 2 and id == "T" then s:add_break { voice = id } end
    end
  end
  for _, id in ipairs { "S", "A", "T" } do
    s:add_syllable { note = id .. "1", last = id .. "4", text = T.text(1) }
  end
  s:add_syllable { note = "S1", last = "S4", stanza = 2, text = T.text(1) }
  s:add_slur { from = "T1", to = "T4", side = "below" }
  T.check(s:finish(), "crossing voices with text")
  local systems = assert(layout.score(s, { width = 65, font = font, system_sign = "none", melisma_extender = true }))
  T.equal(#systems, 2, "common break")
  for i, sys in ipairs(systems) do
    local arcs = ink(sys, "slur", "top")
    T.equal(#arcs, 2, "one arc per span")
    T.equal(arcs[1].cut, i == 1 and "right" or "left", "split arc")
    T.equal(#ink(sys, "extender", "top"), 3, "extenders continue")
    local words = ink(sys, "syllable", "top")
    T.equal(#words, i == 1 and 3 or 0, "no copied text")
    if i == 1 then
      T.check(words[1].y > words[2].y and words[2].y > words[3].y, "stanzas by voice")
      T.check(words[1].y + words[1].text.height < arcs[2].bottom, "text clears lower curve")
    end
    for _, note in ipairs(ink(sys, "note", "top")) do
      T.check(arcs[1].bottom > note.y and arcs[2].top < note.y, "both parts clear crossing heads")
    end
    local explicit = ink(sys, "slur", "low")[1]
    local tie = ink(sys, "tie", "low")[1]
    T.check(explicit.outer[4] < explicit.outer[2] or explicit.outer[6] < explicit.outer[8], "explicit lower side")
    T.check(tie.outer[4] < tie.outer[2] or tie.outer[6] < tie.outer[8], "automatic lower tie")
  end
end

-- A change before a second: its signs, the accidentals and the heads, from left to right
do
  local usual -- the space after the signs of the change
  for _, sharp in ipairs { "both", "upper", "lower" } do
    local s = choir()
    music(s, "S", "g'4")
    music(s, "A", "e'4")
    for _, v in ipairs { "S", "A" } do s:set_key("2", { voice = v }) end
    music(s, "S", sharp == "lower" and "a'8." or "ais'8.")
    music(s, "A", sharp == "upper" and "g'8." or "gis'8.")
    local sys = assert(engrave(s))[1]
    local edge = -math.huge
    local function after(op, what)
      local box = font:box(op.name)
      T.check(op.x + box.left > edge, what .. " with sharps in " .. sharp)
      edge = op.x + box.right
    end
    local heads, signs = ink(sys, "note", "top"), ink(sys, "accidental")
    table.sort(signs, function(a, b) return a.x < b.x end)
    table.sort(heads, function(a, b) return a.x < b.x end)
    edge = heads[2].x + font:box(heads[2].name).right
    for _, op in ipairs(ink(sys, "key-change")) do after(op, "a sign of the key") end
    T.equal(#signs, sharp == "both" and 2 or 1, "sharps before the second")
    local room = signs[1].x + font:box(signs[1].name).left - edge
    usual = usual or room
    T.near(room, usual, 1e-6, "the same space after the change with sharps in " .. sharp)
    for _, op in ipairs(signs) do after(op, "a sharp") end
    after(heads[3], "the upper note")
    T.check(heads[3].y > heads[4].y, "the upper note is on the left")
    T.near(heads[4].x - heads[3].x, 1.18, 1e-6, "the heads touch")
    local dots = ink(sys, "dot")
    T.equal(#dots, 2, "a dot for each note")
    for _, op in ipairs(dots) do
      T.check(op.x + font:box("augmentationDot").left > heads[4].x + 1.18 + 0.1, "the dots stand after both heads")
    end
    local flags = ink(sys, "flag")
    T.equal(#flags, 2, "two flags")
  end
end
