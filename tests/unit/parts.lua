-- The parts of a psalm tone. Run by run.lua, which gives the helpers.
local T, font = ...
local model = require("utqueant.model")
local layout = require("utqueant.layout")
local d = layout.defaults
local names = { i = "intonatio", t = "tenor", f = "flexa", m = "mediatio", e = "terminatio" }

-- "t" is a note of the tenor with a syllable that ends a word, "t-" one whose word goes on,
-- "t+" a note of the syllable before it, "n" a note without part, "|name" a bar
local function read(music, lyrics)
  local score, last, texts = model.new(), nil, {}
  for item in music:gmatch("%S+") do
    if item:sub(1, 1) == "|" then
      score:add_bar { type = item:sub(2) }
    else
      local note = score:add_note { text = "g'", part = names[item:sub(1, 1)], origin = item }
      if item:sub(2) == "+" then texts[#texts].last = note.id
      else texts[#texts + 1] = { note = note.id, text = T.text(1, { continues = item:sub(2) == "-" }) } end
    end
  end
  for _, text in ipairs(lyrics ~= false and texts or {}) do score:add_syllable(text) end
  return score, score:finish()
end
local function engrave(music, width, lyrics)
  local score, good = read(music, lyrics)
  T.check(good, music .. ": " .. tostring(score.errors[1] and score.errors[1].message))
  return layout.score(score, { width = width or 500, font = font, hyphens = { T.text(0.5) } })
end

-- the space before the last note, and the cost of a break before it
for _, case in ipairs {
  { "i t", d.part_gap, d.break_word + d.break_part }, { "t t", d.word_gap, d.break_word }, { "n n", d.word_gap, d.break_word },
  { "n t", d.word_gap, d.break_word }, { "t n", d.word_gap, d.break_word },
  { "t- m", d.syllable_gap, d.break_syllable + d.break_part }, { "t m+", d.neume_gap, d.break_neume + d.break_part },
  { "m t", d.part_gap, d.break_mediatio }, { "f t", d.part_gap, d.break_flexa }, { "e i", d.part_gap, d.break_word + d.break_part },
  { "m n", d.word_gap, d.break_mediatio }, { "m- t", d.syllable_gap, d.break_syllable + d.break_part },
  { "m m", d.word_gap, d.break_word + d.break_cadence }, { "f- f", d.syllable_gap, d.break_syllable + d.break_cadence },
  { "e e+", d.neume_gap, d.break_neume + d.break_cadence },
  { "m |minor t", d.bar_after, d.break_mediatio }, { "f |minima t", d.bar_after, d.break_flexa }, { "f |maior t", d.bar_after, d.break_flexa },
  { "m |virgula m", d.bar_after, 60 + d.break_cadence }, { "e |finalis i", d.bar_after, 0 }, { "t |minima t", d.bar_after, 60 },
  { "m |minor |repeat-start t", d.bar_after, d.break_mediatio },
} do
  local _, _, columns = engrave(case[1])
  T.equal(columns[#columns].gap, case[2], case[1] .. ": space")
  local cost
  for k = 1, #columns - 1 do cost = cost or columns[k].penalty end
  T.equal(cost, case[3], case[1] .. ": cost of a break")
end
T.equal(select(3, engrave("t m", nil, false))[2].gap, d.part_gap, "parts without lyrics")
T.check(d.break_mediatio < d.break_flexa and d.break_flexa < 60 and d.break_flexa < d.break_word and d.break_part > 0,
  "a line ends first after a mediatio, then after a flexa, and then at a minima or a word")
T.check(d.break_cadence > 1e6, "a break in a cadence costs more than the worst line")

-- With several stanzas, a part has no more space if it begins inside a word of any of them
for _, case in ipairs { { false, d.part_gap, d.part_word_pad }, { true, d.syllable_gap, d.word_pad } } do
  local score = model.new()
  score:add_note { id = "a", text = "g'", part = "tenor" }
  score:add_note { id = "b", text = "g'", part = "terminatio" }
  for stanza = 1, 2 do
    score:add_syllable { note = "a", stanza = stanza, text = T.text(1, { continues = stanza == 2 and case[1] }) }
    score:add_syllable { note = "b", stanza = stanza, text = T.text(1) }
  end
  score:finish()
  local _, _, columns = layout.score(score, { width = 100, font = font, hyphens = { T.text(0.5), T.text(0.5) } })
  T.equal(columns[2].gap, case[2], "two stanzas: space")
  T.equal(columns[2].lanes[1].pad, case[3], "two stanzas: between the texts of the first")
end
do -- nor inside a syllable that another stanza goes on singing
  local score = model.new()
  score:add_note { id = "a", text = "g'", part = "tenor" }
  score:add_note { id = "b", text = "g'", part = "terminatio" }
  score:add_syllable { note = "a", text = T.text(1) }
  score:add_syllable { note = "b", text = T.text(1) }
  score:add_syllable { note = "a", last = "b", stanza = 2, text = T.text(1) }
  score:finish()
  local _, _, columns = layout.score(score, { width = 100, font = font })
  T.equal(columns[2].gap, d.word_gap, "a part inside a syllable of another stanza")
end

-- Between the texts of two parts (decision A63) there are max(2.5, 4 s), with several
-- stanzas, recited texts over several notes, bars and words that go on: each part begins
-- where its notes or one of its texts say, and a justified line ends at the margin
do
  math.randomseed(63)
  local seen = { texts = 0, held = 0, notes = 0, stretched = 0, words = 0, bars = 0, justified = 0 }
  for trial = 1, 1200 do
    local score, stanzas, width = model.new(), math.random(3), 25 + math.random() * 90
    local before, from, wide = nil, {}, math.random() < 0.7
    for i = 1, math.random(4, 14) do
      local part = (i == 1 or math.random() < 0.45) and ("itfme"):sub(math.random(5)):sub(1, 1) or before
      local recite = math.random() < 0.4
      score:add_note { id = "n" .. i, text = math.random() < 0.2 and "ges'" or "g'", part = names[part], role = recite and "recite" or nil }
      for stanza = 1, stanzas do
        if not from[stanza] or part ~= before or math.random() < 0.4 then -- or the text before goes on over this note
          local text = T.text(recite and wide and math.random() * 14 or 0.5 + math.random(), { continues = math.random() < 0.15 })
          from[stanza] = { note = "n" .. i, stanza = stanza, text = text }
          score:add_syllable(from[stanza])
        else
          local syllable = score.ids[from[stanza].note].syllables[stanza]
          syllable.last = score.ids["n" .. i]
        end
      end
      if math.random() < 0.15 then score:add_bar { type = "minima" } end
      before = part
    end
    T.check(score:finish(), "random parts: " .. tostring(score.errors[1] and score.errors[1].message))
    local hyphens = { T.text(0.5), T.text(0.5), T.text(0.5) }
    local systems, _, columns = layout.score(score, { width = width, font = font, hyphens = hyphens, ragged_last = trial % 2 == 0 })
    for _, system in ipairs(systems or {}) do
      local label, s = ("texts of parts, trial %d, line from %d"):format(trial, system.first), system.stretch
      local x, edge, ends = {}, 0, {}
      for _, op in ipairs(system.ops) do
        if op.role == "note" then x[op.id] = op.center end
        if op.op == "text" then edge = math.max(edge, op.x + op.text.width) end
      end
      for k = system.first, system.last do
        local column = columns[k]
        local at, first = x[column.event.id], k == system.first
        if column.kind == "bar" then seen.bars = seen.bars + 1 end
        for stanza = 1, stanzas do
          local lane = column.kind == "note" and column.lanes[stanza]
          if lane and lane.gap then
            T.check(column.link.gap == "part_gap", label .. ": only a part has this white")
          elseif lane and not first and columns[k - 1].event.part ~= column.event.part then seen.words = seen.words + 1 end
        end
        if column.kind == "note" and column.link.gap == "part_gap" and not first then
          local previous = columns[k - 1]
          local head = x[previous.event.id] + previous.half + math.max(d.part_gap * s, d.part_pad) + column.left
          local wanted, held = head, false
          for stanza = 1, stanzas do
            local lane = column.lanes[stanza]
            if lane and ends[stanza] then
              local text = ends[stanza][1] + math.max(4 * s, 2.5) + lane.left
              if text > wanted then wanted, held = text, ends[stanza][2] < k - 1 end
            end
          end
          T.near(at, wanted, 1e-6, label .. ": where the part begins")
          if wanted > head then
            seen.texts = seen.texts + 1
            if held then seen.held = seen.held + 1 end
            if s > 1.2 then seen.stretched = seen.stretched + 1 end
          else seen.notes = seen.notes + 1 end
        end
        for stanza = 1, stanzas do
          if column.kind == "note" and column.lanes[stanza] then ends[stanza] = { at + column.lanes[stanza].right, k } end
        end
        if k == system.last and column.kind == "note" then edge = math.max(edge, at + column.half + 1) end
      end
      if math.abs(system.width - width) < 1e-9 and s > 0 and s < 4096 and columns[system.last].kind == "note" then
        seen.justified = seen.justified + 1
        T.near(edge, width, 1e-5, label .. ": the end of a justified line")
      end
    end
  end
  for name, count in pairs(seen) do T.check(count > 20, ("texts of parts: only %d %s"):format(count, name)) end
end
do -- the white itself, at any stretch: a recited text of 10 on two notes, and the flexa after it
  local score = model.new()
  for i, part in ipairs { "tenor", "tenor", "flexa" } do score:add_note { id = "n" .. i, text = "g'", part = part, role = i < 3 and "recite" or nil } end
  score:add_syllable { note = "n1", last = "n2", text = T.text(10) }
  score:add_syllable { note = "n3", text = T.text(1) }
  score:finish()
  local _, _, columns = layout.score(score, { width = 100, font = font })
  for s, white in pairs { [0] = 2.5, [0.5] = 2.5, [0.7] = 2.8, [1] = 4, [1.3] = 5.2 } do
    local xs = require("utqueant.spacing").place(columns, 1, 3, s, {})
    local first, last = columns[1].lanes[1], columns[3].lanes[1]
    T.near(xs[3] - last.left - xs[1] - first.right, white, 1e-9, "white after a text on two notes, s = " .. s)
  end
end
-- not where a bar comes between, nor inside a word, nor within a part, nor next to a note without one
for music, wanted in pairs { ["t m"] = 4, ["m |minor t"] = false, ["t- m"] = false, ["t t"] = false, ["n t"] = false, ["t n"] = false } do
  local _, _, columns = engrave(music)
  T.equal(columns[#columns].lanes[1].gap or false, wanted, music .. ": white between the texts")
end

-- A line ends inside a cadence only if nothing else fits, at every width
math.randomseed(24)
local cut, whole = 0, 0
for trial = 1, 300 do
  local music, last = {}, nil
  for _ = 1, math.random(3, 6) do
    local part
    repeat part = ("itfme"):sub(math.random(5)):sub(1, 1) until part ~= last
    last = part
    for _ = 1, math.random(1, 7) do music[#music + 1] = part .. (math.random() < 0.3 and "-" or "") end
    if (part == "f" or part == "m") and math.random() < 0.8 then music[#music + 1] = "|minima" end
  end
  local text, width = table.concat(music, " "), 14 + math.random() * 40
  local systems, _, columns = engrave(text, width)
  local function cadence(k) return (columns[k].penalty or 0) >= d.break_cadence end
  local cuts = 0
  for _, system in ipairs(systems) do if cadence(system.last) then cuts = cuts + 1 end end
  if cuts == 0 then
    whole = whole + 1
  else -- then the score has no lines at all without such breaks
    cut = cut + 1
    for k, column in ipairs(columns) do if cadence(k) then column.penalty = nil end end
    T.check(not require("utqueant.breaking").choose(columns, { target = width }), ("trial %d, %.1f: a cadence is cut: %s"):format(trial, width, text))
  end
end
T.check(cut > 30 and whole > 100, ("cadences: %d scores with a cut one, %d without"):format(cut, whole))

-- \psalmpart: for the notes that follow in its voice, unless they have a part of their own
do
  local score = model.new()
  score:add_voice { id = "v" }
  score:set_part("tenor")
  score:add_shorthand { notes = "g' a'", ["function"] = "accent", text = T.text(1) }
  score:add_note { text = "g'", part = "terminatio" }
  score:add_note { text = "g'" }
  score:add_voice { id = "w" }
  score:add_note { text = "g'" }
  score:set_part("flexa", { voice = "v" })
  score:add_note { text = "g'" }
  score:add_note { voice = "v", text = "g'" }
  score:set_part("", { voice = "v" })
  score:add_note { voice = "v", text = "g'" }
  local out = {}
  for i, voice in ipairs(score:describe().voices) do
    out[i] = {}
    for j, event in ipairs(voice.events) do out[i][j] = (event.part or "-") .. (event["function"] and "!" or "") end
    out[i] = table.concat(out[i], " ")
  end
  T.equal(table.concat(out, " / "), "tenor! tenor! terminatio tenor flexa - / - -", "\\psalmpart in two voices")
end

-- Before the first voice, or the next one, is declared, it is for that voice
do
  local score = model.new()
  score:set_part("tenor")
  score:add_voice { id = "v" }
  score:add_note { text = "g'" }
  score:add_staff { id = "s" }
  score:set_part("flexa")
  score:add_voice { id = "w" }
  score:add_note { text = "g'" }
  score:add_voice { id = "x" }
  score:add_note { text = "g'" }
  T.check(score:finish(), "\\psalmpart before a voice")
  T.equal(#score.voices .. " " .. #score.staves, "3 2", "\\psalmpart makes no voice and no staff")
  T.equal(score.voices[1].events[1].part .. " " .. score.voices[2].events[1].part .. " " .. tostring(score.voices[3].events[1].part), "tenor flexa nil", "\\psalmpart before a voice")
  score = model.new() -- the voice that the first note makes
  score:set_part("terminatio")
  T.equal(#score.voices, 0, "\\psalmpart alone")
  T.equal(score:add_note { text = "g'" }.part, "terminatio", "\\psalmpart before the first note")
end

-- the warning about a flexa or a mediatio without a bar
for music, wanted in pairs {
  ["t f f |minima t m |minor e"] = "", ["f"] = "flexa", ["m t"] = "mediatio", ["f t |minima m m"] = "flexa mediatio",
  ["m |minor m t"] = "mediatio", ["f m |minor"] = "flexa", ["m n |minor"] = "mediatio", ["i t e"] = "",
} do
  local score, found = read(music), {}
  for i, warning in ipairs(score.warnings) do found[i] = warning.message:match("^the (%a+) that ends at the note .* is not followed by a bar") end
  T.equal(table.concat(found, " "), wanted, "warnings: " .. music)
end
