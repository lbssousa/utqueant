-- What joins several staves, repeated lyrics, and the settings of both.
local T, font = ...
local model = require("utqueant.model")
local layout = require("utqueant.layout")
local alternative = require("utqueant.alternative")

local function choir(staves, meter)
  local s = model.new { mode = "measured" }
  for i = 1, staves do s:add_staff { id = "p" .. i, meter = meter } end
  for i, id in ipairs { "S", "A", "T", "B" } do s:add_voice { id = id, staff = "p" .. (staves == 2 and (i + 1) // 2 or i) } end
  return s
end
-- the notes of a voice, named S1, S2 and so on
local function music(s, voice, text)
  local k = 0
  for note in text:gmatch("%S+") do
    k = k + 1
    s:add_note { id = voice .. k, voice = voice, text = note }
  end
end
local function sing(s, voice, stanza, ...)
  for k, word in ipairs { ... } do
    if word ~= "" then
      s:add_syllable { note = voice .. k, stanza = stanza, text = T.text(1, { source = word, plain = word:match("^[^-]*"), continues = word:find("-$") ~= nil }) }
    end
  end
end
local function engrave(s, options)
  if not s.finished then T.check(s:finish(), "valid score"); s.finished = true end
  local warnings = {}
  local all = { width = 90, font = font, hyphens = { T.text(0.4), T.text(0.4) }, melisma_extender = true, warn = function(_, message) warnings[#warnings + 1] = message end }
  for k, v in pairs(options or {}) do all[k] = v end
  local systems, err = layout.score(s, all)
  return systems, err or warnings
end
local function ink(systems, role, voice)
  local found = {}
  for _, system in ipairs(systems) do
    for _, op in ipairs(system.ops) do
      if op.role == role and (not voice or (op.note or op.id or ""):sub(1, 1) == voice) then found[#found + 1] = op end
    end
  end
  return found
end
local function words(systems, voice, stanza)
  local found = {}
  for _, op in ipairs(ink(systems, "syllable", voice)) do
    if (op.stanza or 1) == (stanza or 1) then found[#found + 1] = op.text.source end
  end
  return table.concat(found, " ")
end

-- The sign and the line, on every system, inside the width
for _, staves in ipairs { 2, 4 } do
  local s = choir(staves)
  for _, v in ipairs { "S", "A", "T", "B" } do music(s, v, "g'4 a'4 g'4 a'4") end
  s:add_break { voice = "S" }
  for _, v in ipairs { "S", "A", "T", "B" } do s:add_note { voice = v, text = "g'4" } end
  local left = {}
  for _, sign in ipairs { "auto", "brace", "bracket", "none" } do
    for _, line in ipairs { true, false } do
      local systems = assert(engrave(s, { system_sign = sign, system_line = line }))
      T.equal(#systems, 2, "two systems")
      for _, system in ipairs(systems) do
        local one, x, top, bottom = { system }, math.huge, -math.huge, math.huge
        for _, op in ipairs(ink(one, "staff")) do
          x, top, bottom = math.min(x, op.x1), math.max(top, op.y1, op.y2), math.min(bottom, op.y1, op.y2)
          T.check(op.x2 <= 90 + 1e-6, "the staves end inside the width")
        end
        left[sign] = left[sign] or x
        T.near(x, left[sign], 1e-9, "every system starts at the same place")
        local drawn, strokes = ink(one, "system-sign"), ink(one, "system-line")
        T.equal(#drawn, ({ auto = staves == 2 and 1 or 3, brace = 1, bracket = 3, none = 0 })[sign], sign .. " is drawn")
        if sign == "auto" then T.equal(drawn[1].name == "brace", staves == 2, "a brace on two staves and a bracket on four") end
        T.equal(#strokes, line and 1 or 0, "the line at the beginning")
        if line then
          T.near(strokes[1].x1, x, 1e-9, "the line starts with the staves")
          T.near(strokes[1].x2 - x, 0.16, 1e-9, "as thick as a thin bar")
          T.near(strokes[1].y2, top, 0.1, "up to the first staff")
          T.near(strokes[1].y1, bottom, 0.1, "down to the last staff")
        end
        if sign == "brace" then
          local box = font:box("brace")
          T.near(drawn[1].x + box.left * drawn[1].scale_x, 0, 1e-9, "the brace starts at the margin")
          T.near(drawn[1].x + box.right * drawn[1].scale_x, x - 0.3, 1e-9, "a gap before the staves")
        elseif sign == "bracket" then
          T.near(drawn[1].x1, 0, 1e-9, "the bracket starts at the margin")
          T.near(drawn[1].x2, x - 0.4, 1e-9, "a gap before the staves")
          T.check(system.top >= drawn[2].top - 1e-9 and system.bottom <= drawn[3].bottom + 1e-9, "the system has room for the bracket")
        end
      end
    end
  end
  T.equal(left.auto, staves == 2 and left.brace or left.bracket, "the room of the sign that auto chooses")
  T.equal(left.none, 0, "no room without a sign")
end
do
  local s = model.new { mode = "measured" }
  music(s, "S", "")
  s:add_note { text = "g'4" }
  local systems = assert(engrave(s, { system_sign = "bracket" }))
  T.equal(#ink(systems, "system-sign") + #ink(systems, "system-line"), 0, "nothing before a single staff")
  T.equal(ink(systems, "staff")[1].x1, 0, "a single staff starts at the margin")
end
for field, name in pairs { system_sign = "system-sign", system_line = "system-line", repeat_lyrics = "repeat-lyrics",
  mensurstrich_hides_bars = "mensurstrich-hides-bars", bar_text_distance = "bar-text-distance", voice_seconds = "voice-seconds" } do
  local s = choir(2)
  music(s, "S", "g'4")
  local systems, err = engrave(s, { [field] = "wide" })
  T.check(not systems and err.message:find(name .. " must be", 1, true) and err.message:find("'wide'", 1, true), "wrong " .. name)
end

-- Copies of the lyrics
local function sung(staves, others, options, more)
  local s = choir(staves)
  music(s, "S", "g'4 a'4 g'4 a'4")
  sing(s, "S", 1, "glo-", "ri-", "a", "tu")
  for _, v in ipairs { "A", "T", "B" } do music(s, v, others[v] or "g'4 g'4 g'4 g'4") end
  if more then more(s) end
  return s, engrave(s, options)
end
do
  local s, systems, warnings = sung(4, {})
  for _, v in ipairs { "S", "A", "T", "B" } do T.equal(words(systems, v), "glo- ri- a tu", "lyrics under " .. v) end
  T.equal(#warnings, 0, "no warning")
  for _, v in ipairs { "A", "T", "B" } do
    for _, event in ipairs(s.ids[v].events) do T.check(event.syllables == nil, "the model keeps what the author wrote") end
  end
  T.equal(#s.syllables, 4, "no new syllables in the model")
  T.equal(alternative.text(s, "", ""), "Musical score: gloria tu", "the alternative text does not repeat them")
  T.equal(words((engrave(s, { repeat_lyrics = "false" }))), "glo- ri- a tu", "repeat-lyrics=false")
end
do
  local _, two = sung(2, {})
  T.equal(words(two), "glo- ri- a tu", "one voice on two staves")
  local _, all = sung(2, {}, { repeat_lyrics = "true" })
  T.equal(words(all, "B"), "glo- ri- a tu", "repeat-lyrics=true on two staves")
end
do -- melismas, a tie over a syllable, and both stanzas
  local _, systems, warnings = sung(4, { A = "g'8 a'8 g'4~ g'8 a'8 g'4", T = "g'8 a'8 b'8 a'8 g'4 g'8 a'8" }, nil,
    function(s) sing(s, "S", 2, "lau-", "da", "", "te") end)
  T.equal(#warnings, 0, "melismas are allowed")
  T.equal(words(systems, "A"), "glo- ri- a tu", "a tied note takes the next syllable")
  T.equal(words(systems, "T", 2), "lau- da te", "the second stanza")
  T.equal(#ink(systems, "extender", "A"), 2, "an extender for the end of a word in each stanza")
  T.equal(#ink(systems, "extender", "S"), 0, "and none where the author gave no end")
end
for _, case in ipairs {
  { "g'2 g'4 g'4", "has no note that starts with the syllable 'ri-' of stanza 1, at 1/4" },
  { "g'4 r4 g'4 g'4", "has no note that starts with the syllable 'ri-' of stanza 1, at 1/4" },
  { "g'8 r8 g'4 g'4 g'4", nil },
  { "g'16 r16 g'8 g'4 g'4 g'4", "its note 'A3' at 1/8, after a rest, has no syllable of stanza 1 to sing" },
} do
  local s, systems, warnings = sung(4, { A = case[1] })
  T.equal(words(systems, "A"), case[2] and "" or "glo- ri- a tu", "the alto with " .. case[1])
  T.equal(words(systems, "T"), "glo- ri- a tu", "the other voices still have a copy")
  T.equal(#warnings, case[2] and 1 or 0, "warnings with " .. case[1])
  if case[2] then T.check(warnings[1]:find("'S' are not repeated under the voice 'A'", 1, true) and warnings[1]:find(case[2], 1, true), "message: " .. warnings[1]) end
  T.equal(#s.syllables, 4, "the model after a refusal")
end
do -- a voice that sings before and after the lyrics: before them it has no syllable
  local s = choir(4)
  music(s, "S", "r4 g'4 g'4")
  sing(s, "S", 1, "", "a-", "men")
  music(s, "A", "r4 g'4 g'8 a'8")
  music(s, "T", "g'4 g'4 g'4")
  music(s, "B", "r4 r4 r4")
  local systems, warnings = engrave(s)
  T.equal(words(systems, "A"), "a- men", "after a common rest")
  T.equal(words(systems, "T"), "", "no copy for an earlier entry")
  T.equal(#warnings, 1, "one warning, and none for a voice of rests")
  T.check(warnings[1]:find("its note 'T1' at 0/1, before the first syllable, has no syllable of stanza 1 to sing", 1, true), "message: " .. warnings[1])
end
do -- a syllable without a note is reported first, whatever the stanza
  local _, _, warnings = sung(4, { A = "g'4 g'4 r4 g'4" }, nil, function(s)
    s:add_note { id = "S5", voice = "S", text = "g'4" }
    s:add_note { id = "A5", voice = "A", text = "g'4" }
    for _, v in ipairs { "T", "B" } do s:add_note { voice = v, text = "g'4" } end
  end)
  T.check(#warnings == 1 and warnings[1]:find("syllable 'a' of stanza 1, at 1/2", 1, true), "message: " .. tostring(warnings[1]))
  local s = choir(4)
  music(s, "S", "g'2 a'2 b'2 a'2")
  sing(s, "S", 1, "glo-", "ri-", "", "a")
  sing(s, "S", 2, "laus", "", "Deus")
  music(s, "A", "g'2 g'2 r4 g'4 g'2")
  _, warnings = engrave(s)
  T.check(#warnings == 1 and warnings[1]:find("'A': it has no note that starts with the syllable 'Deus' of stanza 2, at 1/1", 1, true), "message: " .. tostring(warnings[1]))
  s = choir(4)
  music(s, "S", "g'4 a'4 b'4")
  sing(s, "S", 1, "glo-", "ri-", "a")
  sing(s, "S", 2, "laus")
  music(s, "A", "g'8 r8 g'4 g'4")
  _, warnings = engrave(s)
  T.check(#warnings == 1 and warnings[1]:find("its note 'A3' at 1/4, after a rest, has no syllable of stanza 2 to sing", 1, true), "message: " .. tostring(warnings[1]))
end
-- A copy brings no slurs. The author's own stay, and so do those of marked melismas.
for _, staves in ipairs { 2, 4 } do
  for _, own in ipairs { false, true } do
    local s = choir(staves)
    music(s, "S", "g'4 a'4 b'2 a'4 g'4")
    s:add_syllable { note = "S1", last = "S2", text = T.text(1) }
    s:add_syllable { note = "S3", text = T.text(1) }
    s:add_syllable { note = "S4", text = T.text(1) }
    s:add_syllable { note = "S1", stanza = 2, text = T.text(1) }
    s:add_syllable { note = "S2", stanza = 2, text = T.text(1) }
    for _, v in ipairs { "A", "T", "B" } do music(s, v, "g'4 g'4 g'2 g'8 a'8 g'4") end
    if own then s:add_slur { from = "A4", to = "A5" } end
    local systems, warnings = engrave(s, { repeat_lyrics = "true" })
    T.equal(#warnings, 0, "copies in every voice")
    T.check(#ink(systems, "extender", "B") > 0, "the copies have extenders")
    local from = {}
    for _, op in ipairs(ink(systems, "slur")) do from[#from + 1] = (op.note or op.from or "?") end
    T.equal(#from, own and 2 or 1, ("slurs on %d staves, own=%s: %s"):format(staves, tostring(own), table.concat(from, " ")))
  end
end
do -- lyrics of its own
  local own = function(s) sing(s, "B", 1, "ho-", "san-", "na", "in") end
  local _, systems, warnings = sung(4, {}, nil, own)
  T.equal(words(systems, "B"), "ho- san- na in", "a voice keeps its own lyrics")
  T.equal(words(systems, "A") .. words(systems, "T"), "", "no copy when two voices have lyrics")
  T.equal(#warnings, 0, "and no warning by default")
  _, _, warnings = sung(4, {}, { repeat_lyrics = "true" }, own)
  T.check(#warnings == 1 and warnings[1]:find("several voices have lyrics", 1, true), "a warning if copies were asked for")
end

-- The automatic bars of the other staves at a mensurstrich
for _, staves in ipairs { 2, 4 } do
  local count = {}
  for _, hides in ipairs { false, true } do
    local s = choir(staves, "2/4")
    for i, v in ipairs { "S", "A", "T", "B" } do
      s:add_note { voice = v, text = "g'2" }
      if i == 1 then s:add_bar { voice = v, type = "single", span = "mensurstrich" } end
      s:add_note { voice = v, text = "g'2" }
    end
    count[hides] = 0
    for _, op in ipairs(ink(assert(engrave(s, { mensurstrich_hides_bars = hides })), "bar")) do
      if op.y2 - op.y1 < 4.5 and op.x1 < 25 then count[hides] = count[hides] + 1 end
    end
  end
  T.check(count[false] > count[true], ("bars hidden on %d staves: %d, %d"):format(staves, count[false], count[true]))
end

-- A group stroke beside a hyphen. The width of the first word moves the hyphen.
do
  local seen = { near = 0, far = 0, across = 0 }
  for step = 0, 24 do
    local s = choir(4)
    for _, v in ipairs { "S", "A", "T", "B" } do
      s:add_note { id = v .. 1, voice = v, text = "g'2" }
      if v == "S" then s:add_bar { voice = v, type = "single", span = "group" } end
      s:add_note { id = v .. 2, voice = v, text = "g'2" }
    end
    s:add_syllable { note = "S1", text = T.text(2 + step / 5, { continues = true }) }
    s:add_syllable { note = "S2", text = T.text(2) }
    for _, value in ipairs { "default", 0, 0.25, 1 } do
      local systems = assert(engrave(s, { repeat_lyrics = "false", bar_text_distance = value ~= "default" and value or nil }))
      local hyphen = ink(systems, "hyphen")[1]
      local passes, away = false, math.huge
      for _, op in ipairs(ink(systems, "bar")) do
        away = math.max(hyphen.x - op.x2, op.x1 - hyphen.x - hyphen.text.width)
        passes = passes or op.y1 < hyphen.y and op.y2 > hyphen.y
      end
      local limit = value == "default" and 0.25 or value
      if math.abs(away - limit) > 1e-6 then
        T.equal(passes, away > limit, ("a hyphen %.3f from the stroke, bar-text-distance %s"):format(away, value))
      end
      local kind = away < 0 and "across" or away < 0.25 and "near" or "far"
      seen[kind] = seen[kind] + 1
    end
  end
  T.check(seen.near > 0 and seen.far > 0 and seen.across > 0, ("hyphens at every distance: %d, %d, %d"):format(seen.near, seen.far, seen.across))
end
