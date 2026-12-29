-- Reciting notes: texts over several lines, and the sign of the note. Run by run.lua, which
-- gives the helpers.
local T, font = ...
local model = require("utqueant.model")
local layout = require("utqueant.layout")
local spacing = require("utqueant.spacing")
local breaking = require("utqueant.breaking")
local d = layout.defaults
local extension = font.defaults.legerLineExtension

-- A stand-in for a measured text with these words, 0.6 apart. lead: a sign before them.
-- The source is a, b, c...
local function text(widths, options)
  local x, words, source = options and options.lead or 0, {}, {}
  for i, width in ipairs(widths) do
    source[i] = string.char(97 + (i - 1) % 26)
    words[i] = { from = i == 1 and 0 or x, to = x + width, source = source[i], mark = i }
    x = x + width + 0.6
  end
  local out = T.text(x - 0.6, { source = table.concat(source), words = #widths > 1 and words or nil })
  for k, v in pairs(options or {}) do out[k] = v end
  return out
end
local function finish(score) T.check(score:finish(), "reciting: " .. tostring(score.errors[1] and score.errors[1].message)) end
local function engrave(score, options)
  finish(score)
  local all = { font = font, width = 60, hyphens = { T.text(0.5), T.text(0.5), T.text(0.5) } }
  for k, v in pairs(options or {}) do all[k] = v end
  return layout.score(score, all)
end
-- the words of each line, by stanza, as in "ab c / d -"; and the objects with a role
local function lines(systems, stanzas)
  local out = {}
  for i, system in ipairs(systems) do
    local found = {}
    for stanza = 1, stanzas do found[stanza] = "-" end
    for _, op in ipairs(system.ops) do
      if op.role == "syllable" and op.note == "r" then found[op.stanza] = op.text.source .. (op.text.continues and "~" or "") end
    end
    out[i] = table.concat(found, " ")
  end
  return table.concat(out, " / ")
end
local function objects(system, role)
  local found = {}
  for _, op in ipairs(system.ops) do if op.role == role then found[#found + 1] = op end end
  return found
end

-- one reciting note with a text for each stanza, and a note after it
local function recitation(texts, after, options)
  local score = model.new()
  score:add_note { id = "r", text = options and options.pitch or "a'", role = "recite" }
  score:add_note { id = "z", text = "g'" }
  for stanza, item in ipairs(texts) do
    score:add_syllable { note = "r", stanza = stanza, text = item }
    score:add_syllable { note = "z", stanza = stanza, text = T.text(after or 1) }
  end
  return score
end

-- Each stanza has as many words as fit beside the others; a short one leaves its place empty
do
  local clef = recitation({ text { 1 } })
  local first = select(3, engrave(clef))[1].prefix.edge + d.clef_right
  local function at(room, ...) return lines(engrave(recitation { ... }, { width = first + room }), select("#", ...)) end
  local five = { 4, 4, 4, 4, 4 }
  T.equal(at(14, text(five)), "abc / de", "one stanza")
  T.equal(at(9, text(five)), "ab / cd / e", "three lines")
  T.equal(at(14, text(five), text { 6, 6, 6 }), "abc ab / de c", "each stanza between its own words")
  T.equal(at(14, text(five), text { 2 }), "abc a / de -", "a stanza that ends on the first line")
  T.equal(at(14, text(five), text { 6, 6 }), "abc ab / de -", "a stanza that ends with the line")
  T.equal(at(14, text { 5, 5 }, text { 6, 6, 6 }), "ab ab / - c", "the repeated note of the other stanza")
  T.equal(at(14, text { 9, 1 }, text { 1, 13 }), "ab a / - b / - -", "a wide word waits")
  T.equal(at(14, text { 5, 5 }, text({ 3, 3, 3, 2 }, { continues = true })), "ab abc / - d~", "the word that goes on stays with the next note")
  T.equal(at(14, text(five), text({ 6 }, { continues = true })), "abc a~ / de -", "unless it is the only one")
  do
    local score = recitation { text({ 4, 4 }, { continues = true }), text { 4, 4, 4, 4 } }
    local systems = engrave(score, { width = first + 8 })
    T.equal(lines(systems, 2), "a a / - b / - c / b~ d", "a hyphenated last word waits across empty intermediate lines")
    T.equal(#objects(systems[1], "hyphen") + #objects(systems[2], "hyphen") + #objects(systems[3], "hyphen"), 0, "no trailing hyphen on intermediate lines")
    T.equal(#objects(systems[4], "hyphen"), 1, "the hyphen is on the line of the next note")
  end
  T.equal(at(8, text({ 4, 4 }, { continues = true }), text({ 4, 4 }, { continues = true })), "a a / b~ b~", "when every stanza holds back its last word")
  -- a line with only the reciting note takes as many words as fit, whether it starts the
  -- text or continues it
  for _, ragged in ipairs { true, false } do
    local function tone(widths)
      local score = model.new()
      score:add_note { id = "r", text = "a'", role = "recite", part = "tenor" }
      score:add_note { id = "m", text = "g'", part = "mediatio" }
      score:add_bar { id = "b", type = "minor" }
      score:add_break {}
      score:add_note { id = "f", text = "f'", part = "terminatio" }
      score:add_syllable { note = "r", text = text(widths) }
      score:add_syllable { note = "m", text = T.text(1) }
      score:add_syllable { note = "f", text = T.text(1) }
      return engrave(score, { width = first + 24.8, ragged_last = ragged })
    end
    T.equal(lines(tone { 10, 10, 1 }, 1), "ab / c / -", "only the reciting note on line 1 (ragged=" .. tostring(ragged) .. ")")
    T.equal(lines(tone { 24, 10, 10, 1 }, 1), "a / bc / d / -", "same remaining text on line 2 (ragged=" .. tostring(ragged) .. ")")
  end
  -- the accidental of a reciting note is repeated on every line
  do
    local systems = engrave(recitation({ text(five) }, 1, { pitch = "bes'" }), { width = first + 11 })
    T.equal(lines(systems, 1), "ab / cd / e", "a reciting note with an accidental on three lines")
    for i = 1, 3 do
      local signs = objects(systems[i], "accidental")
      T.equal(#signs, 1, "repeated accidental on line " .. i)
      T.equal(signs[1] and signs[1].name, "accidentalFlat", "repeated accidental name on line " .. i)
    end
  end
  -- with a bar, which stands after the text on its line
  local function insert(score, event) -- the last event goes between both notes
    local events = score.voices[1].events
    table.insert(events, 2, table.remove(events))
    for i, item in ipairs(events) do item.index = i end
    return event
  end
  local score = recitation { text(five) }
  insert(score, score:add_bar { id = "b", type = "minor" })
  local systems = engrave(score, { width = first + 14 })
  T.equal(lines(systems, 1), "abc / de", "a bar after a text on two lines")
  local bar, words, after = objects(systems[2], "bar")[1], objects(systems[2], "syllable")[1], objects(systems[2], "note")[2]
  local middle = (bar.x1 + bar.x2) / 2
  T.near(middle - words.x - 8.6, math.min(after.x, objects(systems[2], "syllable")[2].x) - middle, 1e-6, "the bar midway between the text on its line and what follows")
  -- after a divided repeat bar, a word that is alone on its line needs the same width whether
  -- another one follows on the next line or not
  local least = {}
  for i, widths in ipairs { { 12 }, { 12, 12 } } do
    for step = 0, 200 do
      score = model.new()
      score:add_note { id = "a", text = "g'" }
      score:add_bar { id = "b", type = "repeat-both" }
      score:add_break {}
      score:add_note { id = "r", text = "bes'", role = "recite" }
      score:add_syllable { note = "a", text = T.text(1) }
      score:add_syllable { note = "r", text = text(widths) }
      systems = engrave(score, { width = first + 10 + step / 20 })
      if systems then least[i] = step; T.equal(#systems, i + 1, "lines after a divided repeat bar") break end
    end
  end
  T.check(least[1] > 0, "a width too narrow for the word")
  T.equal(least[2], least[1], "the least width after a divided repeat bar")
  -- a change after the recitation: inline on the last line, or courtesy signs only after the whole text
  score = recitation { text(five) }
  insert(score, score:set_clef("bass", { id = "c" }))
  systems = engrave(score, { width = first + 14 })
  T.equal(lines(systems, 1), "abc / de", "a clef change after a text on two lines")
  T.equal(#objects(systems[1], "clef-change") .. " " .. #objects(systems[2], "clef-change"), "0 1", "the sign of a change after a text on two lines")
  T.equal(objects(systems[2], "clef-change")[1].courtesy, nil, "inline clef change is not a courtesy sign")
  score = recitation { text(five) }
  insert(score, score:add_break { id = "br" })
  insert(score, score:set_key(1, { id = "k" }))
  insert(score, score:set_clef("bass", { id = "c" }))
  systems = engrave(score, { width = first + 14 })
  T.equal(lines(systems, 1), "abc / de / -", "courtesy signs after a text on two lines before a break")
  T.equal(#objects(systems[1], "clef-change") .. " " .. #objects(systems[1], "key-change"), "0 0", "no courtesy signs on line 1")
  T.equal(#objects(systems[2], "clef-change") .. " " .. #objects(systems[2], "key-change"), "1 1", "courtesy signs on the last line of the text")
  T.equal(objects(systems[2], "clef-change")[1].courtesy, true, "courtesy clef after a multi-line recitation")
  T.equal(objects(systems[2], "key-change")[1].courtesy, true, "courtesy key after a multi-line recitation")
  T.equal(#objects(systems[3], "clef-change") .. " " .. #objects(systems[3], "key-change"), "0 0", "new clef and key open line 3")
  T.equal(objects(systems[3], "clef")[1].name, "fClef", "new clef on line 3")
  T.equal(#objects(systems[3], "key"), 1, "new key on line 3")
  score = model.new()
  score:add_note { id = "r", text = "a'", role = "recite" }
  score:add_syllable { note = "r", text = text(five) }
  score:set_clef("bass", { id = "c" })
  systems = engrave(score, { width = first + 14 })
  T.equal(lines(systems, 1), "abc / de", "trailing courtesy clef after a multi-line recitation")
  T.equal(#objects(systems[1], "clef-change") .. " " .. #objects(systems[2], "clef-change"), "0 1", "trailing courtesy clef only on the last line")
  T.equal(objects(systems[2], "clef-change")[1].courtesy, true, "trailing clef is a courtesy sign")
end

-- A text that fits is engraved as one that cannot be divided
math.randomseed(16)
local function random_score(options)
  local score, stanzas = model.new(), options.stanzas or math.random(3)
  local held, ends = {}, {} -- per stanza: the last syllable
  score.kinds = {}
  for i = 1, math.random(1, 7) do
    local recite = math.random() < 0.5
    local part = options.parts and ({ "tenor", "mediatio", "terminatio", "flexa" })[math.random(4)] or nil
    score:add_note { id = "n" .. i, part = part, role = recite and "recite" or nil,
      text = ({ "g'", "g'", "ges'", "c'", "a", "b''", "e'''" })[math.random(7)] }
    for stanza = 1, stanzas do
      if held[stanza] and math.random() < 0.15 then
        held[stanza].last = score.ids["n" .. i]
      else
        local widths, sign = {}, math.random() < 0.1
        for k = 1, recite and math.random() < 0.8 and math.random(options.words or 14) or 1 do widths[k] = 0.4 + math.random() * (recite and 5 or 1.5) end
        local item = text(widths, { continues = math.random() < 0.2, lead = sign and 0.8 or nil })
        if options.whole then item.words = nil end
        held[stanza] = score:add_syllable { note = "n" .. i, stanza = stanza, text = item }
      end
    end
    if math.random() < 0.2 then
      score:add_bar { id = "b" .. i, type = ({ "minima", "minor", "invisible", "repeat-start", "repeat-both" })[math.random(5)] }
      if math.random() < 0.3 then score:add_syllable { bar = "b" .. i, text = T.text(0.8) } end
      if math.random() < 0.2 then score:add_mark { bar = "b" .. i, side = "above", text = T.text(math.random() * 9) } end
    end
    if math.random() < 0.05 then score:set_clef(math.random() < 0.5 and "alto" or "treble", {}) end
  end
  return score, stanzas
end
local signs = { "double-whole", "breve", "breve-wide", "breve-wide-filled" }
local function is_wide(sign) return sign == "breve-wide" or sign == "breve-wide-filled" end
do
  local whole = 0
  for trial = 1, 120 do
    local results = {}
    for i, undivided in ipairs { false, true } do
      math.randomseed(1000 + trial)
      local score = random_score { whole = undivided }
      results[i] = engrave(score, { width = 60 + trial, recite_note = signs[trial % #signs + 1] }) or {}
    end
    if #results[1] == 1 and #results[2] == 1 then
      whole = whole + 1
      T.equal(results[1][1].stretch, results[2][1].stretch, "one line: stretch")
      T.equal(#results[1][1].ops, #results[2][1].ops, "one line: objects")
      for i, op in ipairs(results[1][1].ops) do T.equal(op.x or op.x1, (results[2][1].ops[i].x or results[2][1].ops[i].x1), "one line: places") end
    end
  end
  T.check(whole > 25, "scores on one line: " .. whole)
end

-- Random scores: every word is there once, in its order, under the left edge of the note;
-- no line has room for one more word; figures, ledger lines and distances
math.randomseed(2016)
local seen = { broken = 0, thrice = 0, ended = 0, held = 0, accidental = 0, wide = 0, filled = 0, narrow = 0, ledger = 0, near = 0, bars = 0, hyphens = 0, errors = 0, two = 0 }
for trial = 1, 1000 do
  local score, stanzas = random_score { parts = trial % 4 == 0 }
  local width, sign = 10 + math.random() * 60, signs[trial % #signs + 1]
  local systems, problem, columns = engrave(score, { width = width, recite_note = sign, ragged_last = trial % 5 > 0 })
  local label = "reciting, trial " .. trial
  if not systems then
    seen.errors = seen.errors + 1
    T.check(problem.message:find("staff spaces, but the line has", 1, true), label .. ": " .. problem.message)
    systems = {}
  end
  local said, count, first_acc = {}, {}, {} -- by note and stanza
  local last_line = {} -- the line of a note
  for number, system in ipairs(systems) do
    local notes, texts, acc_for, before = {}, {}, {}, nil
    local last_acc
    T.check(system.width <= width + 1e-6, label .. ": the staff passes the margin")
    for _, op in ipairs(system.ops) do
      if op.role == "accidental" then
        last_acc = op.name
      elseif op.role == "note" then
        notes[op.id], notes[#notes + 1], texts[op.id] = op, op, {}
        acc_for[op.id], last_acc = last_acc, nil
        count[op.id] = (count[op.id] or 0) + 1
        if count[op.id] == 1 then
          first_acc[op.id] = acc_for[op.id]
        else
          T.equal(acc_for[op.id], first_acc[op.id], label .. ": a repeated note repeats its accidental")
          if first_acc[op.id] then seen.accidental = seen.accidental + 1 end
        end
        T.equal(op.repeated, count[op.id] > 1 or nil, label .. ": a repeated note says so")
        T.check(count[op.id] == 1 or last_line[op.id] == number - 1 and #notes == 1, label .. ": a repeated note begins the next line")
        last_line[op.id] = number
      elseif op.role == "syllable" then
        T.check(op.x >= -1e-6 and op.x + op.text.width <= width + 1e-6, label .. ": a text passes the margin")
        if op.note then
          texts[op.note][op.stanza] = op
          local key = op.note .. " " .. op.stanza
          said[key] = (said[key] or "") .. op.text.source
          T.equal(op.repeated, notes[op.note].repeated, label .. ": a text of a repeated note says so")
          if score.ids[op.note].role == "recite" then
            T.near(op.x, notes[op.note].x - (op.text.lead or 0), 1e-9, label .. ": the text begins at the left edge of the note")
          end
        end
      elseif op.role == "hyphen" then
        T.check(op.x + op.text.width <= width + 1e-6, label .. ": a hyphen passes the margin")
        seen.hyphens = seen.hyphens + 1
      end
    end
    for i, note in ipairs(notes) do
      local event = score.ids[note.id]
      local widest, single = 0, 0
      for stanza, op in pairs(texts[note.id]) do
        widest = math.max(widest, op.text.width - (op.text.lead or 0))
        if event.syllables[stanza].last == event then single = math.max(single, op.text.width - (op.text.lead or 0)) end
      end
      -- does the text of this note go on?
      local more, room = false, nil
      for stanza, syllable in pairs(event.syllables or {}) do
        local words = syllable.text.words
        local total = words and #words or 1
        local limit = syllable.text.continues and total > 1 and total - 1 or total
        local done = #(said[note.id .. " " .. stanza] or "")
        if done < total then
          more = true
          local op = texts[note.id][stanza]
          if done < limit then
            T.check(op, label .. ": a stanza with words left has one on every line")
            if op then
              local next_word = words[done + 1]
              local first = op.text.first or 1
              local needs = next_word.to - (first == 1 and (syllable.text.lead or 0) or words[first].from)
              T.check(needs > widest - 1e-9, label .. ": one more word fits beside the other stanzas")
              room = math.max(room or 0, needs)
            end
          elseif not op then
            seen.held = seen.held + 1
          end
        elseif not texts[note.id][stanza] then
          seen.ended = seen.ended + 1
        end
      end
      for stanza, op in pairs(more and texts[note.id] or {}) do
        T.check(not op.text.continues or #(event.syllables[stanza].text.words or { 1 }) == 1, label .. ": a word that goes on stays with the next note")
      end
      if more then
        T.equal(i, #notes, label .. ": the line ends inside the text")
        T.equal(event.role, "recite", label .. ": only the text of a reciting note")
        seen.broken = seen.broken + 1
        if stanzas > 1 then seen.two = seen.two + 1 end
        if count[note.id] > 2 then seen.thrice = seen.thrice + 1 end
      end
      -- the figure
      local left, right = note.x, nil
      if event.role == "recite" and is_wide(sign) then
        local box = font:box("noteheadDoubleWholeSquare")
        local least = box.right - box.left
        right = -math.huge
        for k = 1, #note.points, 2 do right = math.max(right, note.points[k]) end
        T.equal(#note.points, 24, label .. ": a wide figure has 12 corners")
        T.equal(note.hole ~= nil, sign == "breve-wide", label .. ": only breve-wide has a hole")
        T.near(right - note.x, math.max(least, single), 1e-9, label .. ": the figure is as wide as its text")
        T.near(note.center - note.x, least / 2, 1e-9, label .. ": the origin of a wide figure")
        if sign == "breve-wide-filled" then seen.filled = seen.filled + 1 end
        if single > least then seen.wide = seen.wide + 1 else seen.narrow = seen.narrow + 1 end
      else
        local box = font:box(note.name)
        left, right = note.x + box.left, note.x + box.right
        if event.role == "recite" then
          T.equal(note.name, sign == "breve" and "noteheadDoubleWholeSquare" or "noteheadDoubleWhole", label .. ": the sign")
        end
      end
      local ledgers = 0
      for _, op in ipairs(objects(system, "leger")) do
        if op.x1 < left and op.x2 > right then
          ledgers = ledgers + 1
          T.near(op.x1, left - extension, 1e-9, label .. ": start of a ledger line")
          T.near(op.x2, right + extension, 1e-9, label .. ": end of a ledger line")
        end
      end
      T.equal(ledgers, math.max(0, math.floor(math.abs(note.y)) - 2), label .. ": ledger lines")
      if ledgers > 0 and right - left > 2 then seen.ledger = seen.ledger + 1 end
      -- what comes before it, and the end of the staff
      if before and is_wide(sign) and before.wide then
        local edge = left
        for _, role in ipairs { "accidental", "clef-change", "key-change" } do
          for _, op in ipairs(objects(system, role)) do
            local x = op.x + font:box(op.name).left * (op.scale or 1)
            if x > before.right and x < edge then edge = x end
          end
        end
        T.check(edge - before.right >= d.breve_pad - 1e-6, label .. ": white after a wide figure")
        if edge - before.right < d.breve_pad + 1e-6 then seen.near = seen.near + 1 end
      end
      before = { right = right, wide = event.role == "recite" and right - left > 2 }
      if i == #notes then
        local bar = #objects(system, "bar") > 0 and objects(system, "bar")[#objects(system, "bar")]
        if not bar or (bar.x2 or bar.x) < note.center then
          T.check(system.width - right >= 1 - 1e-6, label .. ": room after the last note")
        end
      end
      for _, op in ipairs(objects(system, "bar")) do
        local x1 = op.x1 or op.x
        if x1 > left and (not notes[i + 1] or x1 < notes[i + 1].center) and event.role == "recite" and widest > 0 then
          seen.bars = seen.bars + 1
          T.check(x1 >= math.max(right, note.x + widest) + d.recite_pad - 1e-6, label .. ": a bar after the figure and its text")
        end
      end
    end
  end
  for key, source in pairs(said) do
    local note, stanza = key:match("(%S+) (%d+)")
    T.equal(source, score.ids[note].syllables[tonumber(stanza)].text.source, label .. ": the words of a text")
  end
end
for name, number in pairs(seen) do
  T.check(number > 10, ("reciting: only %d %s"):format(number, name))
end

-- The breaks are the best ones. This search knows only the rules: a line with another
-- column before the reciting note can end after any place in its text, and one that has
-- only the reciting note has the most words that fit.
local function badness(s)
  if s < 1 then return 100 * ((1 - s) / 0.8) ^ 3 end
  return math.min(100 * (s - 1) ^ 2, 1e6)
end
local function exhaustive(columns, options)
  local n, target = #columns, options.target
  local memory = {}
  local function widths(line, first, last)
    local w = {}
    for i = 0, 2 do w[i] = select(2, spacing.place(line, first, last, i, columns[first].starts)) end
    return w
  end
  local function bad_of(w, ragged)
    if ragged and w[1] <= target then return 0 end
    if target <= w[1] then return badness(w[1] > w[0] and math.max(0, (target - w[0]) / (w[1] - w[0])) or 1) end
    if w[2] - w[1] <= 1e-9 then return 1e6 end
    return badness(1 + (target - w[1]) / (w[2] - w[1]))
  end
  local best
  -- the least cost from a place on: before the column `first`, or inside its text
  function best(first, from)
    local name = first .. " " .. (from and from.name or "")
    if memory[name] then return memory[name] end
    local cost = math.huge
    for last = first, n do
      local column = columns[last]
      if column.parts then
        local inner = last == first and from or nil
        local fits
        for _, place in ipairs(column.parts.places(inner, 1e9)) do
          local line = setmetatable({ [last] = column.parts.column(inner, place) }, { __index = columns })
          if from and last > first then line[first] = columns[first].parts.column(from) end
          local w = widths(line, first, last)
          if w[0] <= target + 1e-6 then
            local bad = w[2] - w[0] <= 1e-9 and math.min(100 * ((target - w[0]) / 10) ^ 2, 1e6) or bad_of(w)
            local whole = function() return (10 + bad + column.parts.penalty) ^ 2 + best(last, place) end
            if last == first then fits = whole else cost = math.min(cost, whole()) end
          end
        end
        if fits then cost = math.min(cost, fits()) end
      end
      if last == n or column.penalty then
        local line = from and setmetatable({ [first] = columns[first].parts.column(from) }, { __index = columns }) or columns
        local w = widths(line, first, last)
        if w[0] <= target + 1e-6 then
          local own = (10 + bad_of(w, last == n) + (last == n and 0 or column.forced and 0 or column.penalty)) ^ 2
          cost = math.min(cost, own + (last == n and 0 or best(last + 1)))
        end
        if column.forced then break end
      end
    end
    memory[name] = cost
    return cost
  end
  return best(1)
end
do
  local solved, broken, impossible = 0, 0, 0
  for trial = 1, 250 do
    local score = model.new()
    local stanzas = math.random(2)
    for i = 1, math.random(5) do
      score:add_note { id = "n" .. i, text = "g'", role = math.random() < 0.6 and "recite" or nil, part = math.random() < 0.3 and "terminatio" or nil }
      for stanza = 1, stanzas do
        local widths = {}
        for k = 1, score.ids["n" .. i].role == "recite" and math.random(8) or 1 do widths[k] = 0.5 + math.random() * 4 end
        score:add_syllable { note = "n" .. i, stanza = stanza, text = text(widths, { continues = math.random() < 0.2 }) }
      end
      if math.random() < 0.15 then score:add_bar { type = "minima" } end
      if math.random() < 0.1 then score:add_break {} end
    end
    local _, _, columns = engrave(score, { width = 1000 })
    local target = 8.5 + math.random() * 25
    local found, wanted = breaking.choose(columns, { target = target }), exhaustive(columns, { target = target })
    if wanted == math.huge then
      impossible = impossible + 1
      T.check(not found, "best breaks: no lines, trial " .. trial)
    elseif T.check(found, "best breaks: lines, trial " .. trial) then
      solved = solved + 1
      T.near(found.cost, wanted, 1e-6 * wanted, "best breaks, trial " .. trial)
      for _, line in ipairs(found) do if line.opened then broken = broken + 1 end end
    end
  end
  T.check(solved > 150 and broken > 200 and impossible > 3, ("best breaks: %d scores, %d breaks, %d impossible"):format(solved, broken, impossible))
end

-- What a break costs, also inside a cadence; and the user's own breaks
do
  T.check(d.break_word < d.break_recite and d.break_recite < d.break_word + d.break_part,
    "a line ends first between two words, then inside a recitation, and then between a tenor and a cadence")
  local score = model.new()
  score:add_note { id = "r", text = "a'", role = "recite", part = "tenor" }
  score:add_note { id = "s", text = "a'", role = "recite", part = "terminatio" }
  score:add_note { id = "t", text = "a'", role = "recite" }
  score:add_syllable { note = "r", text = text { 1, 1 } }
  score:add_syllable { note = "s", text = text { 1, 1 } }
  score:add_syllable { note = "t", text = text { 1 } }
  local _, _, columns = engrave(score)
  T.equal(columns[1].parts.penalty, d.break_recite, "cost inside a recitation")
  T.equal(columns[2].parts.penalty, d.break_recite + d.break_cadence, "cost inside a recitation in a cadence")
  T.equal(columns[3].parts, nil, "one word has no parts")
  score = recitation { text { 4, 4, 4, 4, 4 } }
  table.insert(score.voices[1].events, 2, { kind = "break", id = "x", voice = score.voices[1], index = 2 })
  score.ids.z.index = 3
  local systems = engrave(score, { width = 20 })
  T.equal(lines(systems, 1), "abc / de / -", "a break of the user after a long recitation")
end

-- A word that is too wide stops the score, with the width that it needs
do
  local systems, problem = engrave(recitation { text { 3, 30, 3 } }, { width = 25 })
  T.check(not systems and problem.message:find("needs %d+%.%d staff spaces, but the line has 25.0"), "a word too wide")
  local needs = tonumber((problem and problem.message or ""):match("needs ([%d.]+)") or 0)
  T.check(engrave(recitation { text { 3, 30, 3 } }, { width = needs + 0.1 }), "with the width that it needs")
  T.check(not engrave(recitation { text { 3, 30, 3 } }, { width = needs - 0.1 }), "with less than that")
end

-- The notes of a wide figure stay where they are with an ordinary breve, except for the
-- white after it
for _, case in ipairs { { 1, true }, { 6, false }, { 0.2, true } } do
  local place = {}
  for _, sign in ipairs { "breve", "breve-wide", "breve-wide-filled" } do
    local systems = engrave(recitation({ text { 9 } }, case[1]), { recite_note = sign })
    local notes = objects(systems[1], "note")
    place[sign] = notes[2].center
    if is_wide(sign) then
      local black = font:box("noteheadBlack")
      local white = notes[2].center - (black.right - black.left) / 2 - notes[1].x - 9
      if case[2] then T.near(white, d.breve_pad, 1e-9, "white after " .. sign) else T.check(white > d.breve_pad, "a wide syllable gives more") end
    end
  end
  T.equal(place["breve-wide"] > place.breve + 1e-9, case[2], "a syllable of " .. case[1] .. " after a wide figure")
  T.near(place["breve-wide-filled"], place["breve-wide"], 1e-9, "breve-wide-filled keeps the spacing of breve-wide for " .. case[1])
end
-- A text that goes on over other notes gives no width to the figure
for _, sign in ipairs { "breve-wide", "breve-wide-filled" } do
  local score = model.new()
  score:add_note { id = "r", text = "a'", role = "recite" }
  score:add_note { id = "s", text = "a'", role = "recite" }
  score:add_syllable { note = "r", last = "s", text = text { 20 } }
  score:add_syllable { note = "r", stanza = 2, text = text { 5 } }
  score:add_syllable { note = "s", stanza = 2, text = text { 1 } }
  local notes = objects(engrave(score, { recite_note = sign })[1], "note")
  T.near(notes[1].points[11] - notes[1].x, 5, 1e-9, sign .. ": a figure beside a text that goes on")
  T.equal(notes[1].hole ~= nil, sign == "breve-wide", sign .. ": hole presence")
end

-- Marks move away from the whole figure, and a chosen place gives the warning
do
  local function marked(place, sign)
    local score, message = recitation({ text { 9 } }, 1, { pitch = "e'''" }), nil
    score:add_bar { id = "b", type = "minor" }
    score:add_mark { bar = "b", side = "above", place = place, text = T.text(14) }
    local bar = table.remove(score.voices[1].events, 3) -- between both notes
    table.insert(score.voices[1].events, 2, bar)
    bar.index, score.ids.z.index = 2, 3
    local systems = engrave(score, { recite_note = sign, warn = function(_, m) message = m end })
    return objects(systems[1], "mark")[1].y, message
  end
  for _, sign in ipairs { "breve-wide", "breve-wide-filled" } do
    T.check(select(2, marked("pitch(4)", sign)):find("touches a note", 1, true), "a mark on " .. sign)
    local auto_y = marked("auto", sign)
    local bar_top = 5 + font:box("noteheadDoubleWholeSquare").top * d.breve_bar
    T.near(auto_y, bar_top + d.mark_gap + T.text(14).depth, 1e-9, "mark clearance uses full breve_bar height for " .. sign)
    T.check(auto_y > marked("auto", "breve") + 1, "a mark above " .. sign)
  end
  T.equal(select(2, marked("pitch(4)", "breve")), nil, "the same mark beside a breve")
  T.near(marked("auto", "breve-wide-filled"), marked("auto", "breve-wide"), 1e-9, "mark clearance matches breve-wide")
end

-- A phrasing slur begins in the middle of a wide figure, and a cut one has a part on every
-- line of the text
do
  local function melisma(width, sign)
    local score = model.new()
    score:add_note { id = "r", text = "g'", role = "recite", neume = "a" }
    for i, name in ipairs { "b", "b", "c", "c" } do score:add_note { id = "m" .. i, text = "a'", neume = name } end
    score:add_syllable { note = "r", last = "m4", text = text { 2, 2, 2, 2, 2, 2 } }
    score:add_syllable { note = "r", last = sign and "r" or "m4", stanza = 2, text = text { 2, 2, 2, 2, 2, 2 } }
    return engrave(score, { width = width, recite_note = sign })
  end
  for _, sign in ipairs { "breve-wide", "breve-wide-filled" } do
    local system = melisma(60, sign)[1]
    local note, curve = objects(system, "note")[1], objects(system, "phrasing-slur")[1]
    T.near((curve.outer[1] + curve.inner[1]) / 2, note.x + (6 * 2 + 5 * 0.6) / 2, 1e-6, sign .. ": a phrasing slur from the middle of the figure")
    T.equal(note.hole ~= nil, sign == "breve-wide", sign .. ": hole on phrasing slur note")
    local bar_bottom = note.y + font:box("noteheadDoubleWholeSquare").bottom * d.breve_bar
    T.check(math.max(curve.outer[2], curve.inner[2]) < bar_bottom - 0.1, sign .. ": phrasing slur clears full breve_bar bottom")
  end
  local systems = melisma(20)
  T.check(#systems > 1, "a melisma whose text goes on")
  local cuts = {}
  for i, line in ipairs(systems) do
    local slurs = objects(line, "phrasing-slur")
    cuts[i] = #slurs == 1 and (slurs[1].cut_left and "<" or "-") .. (slurs[1].cut_right and ">" or "-") or "?"
  end
  T.equal(cuts[1] .. cuts[2]:sub(1, 1), "-><", "a phrasing slur over a text on two lines")
end

-- breve-wide-filled has the exact same geometry, ledger lines, spacing, clearance and
-- outer polygon as breve-wide, differing only by hole == nil
do
  local function build_full()
    local score = model.new()
    -- multi-line, multi-stanza, opening sign, ledger lines below, accidental, bar, mark, short text, ledger lines above
    score:add_note { id = "r1", text = "a", role = "recite" }
    score:add_bar { id = "b1", type = "minor" }
    score:add_mark { bar = "b1", side = "above", text = T.text(8) }
    score:add_note { id = "n1", text = "ges'" }
    score:add_note { id = "r2", text = "c'''", role = "recite" }
    score:add_note { id = "r3", text = "a'", role = "recite" }
    score:add_syllable { note = "r1", stanza = 1, text = text({ 4, 4, 4, 4, 4 }, { lead = 1.2 }) }
    score:add_syllable { note = "r1", stanza = 2, text = text { 6, 5 } }
    score:add_syllable { note = "n1", stanza = 1, text = T.text(1) }
    score:add_syllable { note = "n1", stanza = 2, text = T.text(1) }
    score:add_syllable { note = "r2", stanza = 1, text = text { 0.5 } } -- narrower than breve
    score:add_syllable { note = "r2", stanza = 2, text = text { 0.5 } }
    -- r3 has no syllable: minimum width
    return score
  end
  T.equal(d.breve_height, 0.56, "default breve_height")
  T.equal(d.breve_stroke, 0.12, "default breve_stroke")
  T.equal(d.breve_bar, 1, "default breve_bar")
  T.equal(d.breve_side, 0.13, "default breve_side")
  T.equal(d.breve_pad, 1, "default breve_pad")
  local hollow = engrave(build_full(), { width = 22, recite_note = "breve-wide" })
  local filled = engrave(build_full(), { width = 22, recite_note = "breve-wide-filled" })
  T.equal(#filled, #hollow, "breve-wide-filled: same number of systems")
  T.check(#filled >= 2, "breve-wide-filled: multi-line score")
  local box = font:box("noteheadDoubleWholeSquare")
  local least, side, h = box.right - box.left, d.breve_side, d.breve_height / 2
  local bottom, top, inner = box.bottom * d.breve_bar, box.top * d.breve_bar, h - d.breve_stroke
  local checked = 0
  for s = 1, #hollow do
    local hs, fs = hollow[s], filled[s]
    T.near(fs.width, hs.width, 1e-9, "breve-wide-filled: width of system " .. s)
    T.near(fs.top, hs.top, 1e-9, "breve-wide-filled: top of system " .. s)
    T.near(fs.bottom, hs.bottom, 1e-9, "breve-wide-filled: bottom of system " .. s)
    T.near(fs.stretch, hs.stretch, 1e-9, "breve-wide-filled: stretch of system " .. s)
    T.equal(#fs.ops, #hs.ops, "breve-wide-filled: object count of system " .. s)
    for i, ho in ipairs(hs.ops) do
      local fo = fs.ops[i]
      T.equal(fo.op, ho.op, "breve-wide-filled: op kind")
      T.equal(fo.role, ho.role, "breve-wide-filled: op role")
      for _, field in ipairs { "x", "y", "x1", "x2", "y1", "y2", "center" } do
        if ho[field] then T.near(fo[field], ho[field], 1e-9, "breve-wide-filled: " .. field) end
      end
      if ho.op == "polygon" then
        checked = checked + 1
        T.equal(fo.hole, nil, "breve-wide-filled: no hole")
        T.check(ho.hole ~= nil, "breve-wide: has hole")
        T.equal(#fo.points, 24, "breve-wide-filled: 12 corners")
        for j = 1, #ho.points do
          T.near(fo.points[j], ho.points[j], 1e-9, "breve-wide-filled: corner coordinate " .. j)
        end
        -- verify exact outer polygon structure: end bars (breve_side wide, breve_bar * bottom..top)
        -- and body (-h..h), plus exact inner hole for breve-wide
        local x1, x2, y = fo.points[1], fo.points[11], fo.y
        local expected = {
          x1, y + bottom, x1 + side, y + bottom, x1 + side, y - h, x2 - side, y - h,
          x2 - side, y + bottom, x2, y + bottom, x2, y + top, x2 - side, y + top,
          x2 - side, y + h, x1 + side, y + h, x1 + side, y + top, x1, y + top,
        }
        for j = 1, 24 do
          T.near(fo.points[j], expected[j], 1e-9, "breve-wide-filled: exact corner " .. j)
        end
        local hole_expected = {
          x1 + side, y - inner, x1 + side, y + inner, x2 - side, y + inner, x2 - side, y - inner,
        }
        for j = 1, 8 do
          T.near(ho.hole[j], hole_expected[j], 1e-9, "breve-wide: exact hole coordinate " .. j)
        end
        if fo.id == "r2" or fo.id == "r3" then
          T.near(x2 - x1, least, 1e-9, "breve-wide-filled: minimum width for " .. fo.id)
        end
      end
    end
  end
  T.check(checked >= 4, "breve-wide-filled: checked polygons (" .. checked .. ")")
  -- generous clearance between the body and adjacent staff lines in a space (a' at y = -0.5),
  -- and an open hollow interior when sitting on a staff line (b' at y = 0)
  local half_line = font.defaults.staffLineThickness / 2
  T.check(-half_line - (-0.5 + h) > 0.14, "wide breve body clears upper staff line in a space")
  T.check((-0.5 - h) - (-1 + half_line) > 0.14, "wide breve body clears lower staff line in a space")
  T.check(inner - half_line > 0.08, "breve-wide hollow opening clears staff line on a line")
  -- system top and lyric clearance use the full breve_bar end-bar height
  for _, sign in ipairs { "breve-wide", "breve-wide-filled" } do
    local high_sys = engrave(recitation({ text { 5 } }, 1, { pitch = "e'''" }), { recite_note = sign })[1]
    T.near(high_sys.top, 5 + top, 1e-9, sign .. ": system top matches full breve_bar height")
    local low_sys = engrave(recitation({ text { 5 } }, 1, { pitch = "c'" }), { recite_note = sign })[1]
    local syl = objects(low_sys, "syllable")[1]
    T.near(syl.y + syl.text.height, -3 + bottom - d.lyric_gap, 1e-9, sign .. ": lyrics clear full breve_bar bottom")
  end
  -- breve_bar scales end bars independently from breve_height
  local custom_sys = engrave(recitation({ text { 5 } }, 1, { pitch = "e'''" }), {
    recite_note = "breve-wide", metrics = { breve_bar = 0.8 },
  })[1]
  local custom_note = objects(custom_sys, "note")[1]
  T.near(custom_note.points[2], 5 + box.bottom * 0.8, 1e-9, "custom breve_bar scales end-bar bottom")
  T.near(custom_note.points[14], 5 + box.top * 0.8, 1e-9, "custom breve_bar scales end-bar top")
  T.near(custom_note.points[6], 5 - h, 1e-9, "custom breve_bar keeps body bottom unchanged")
  T.near(custom_note.points[18], 5 + h, 1e-9, "custom breve_bar keeps body top unchanged")
  T.near(custom_sys.top, 5 + box.top * 0.8, 1e-9, "custom breve_bar updates system top")
end

-- Many stanzas with long texts take no long time
do
  local texts = {}
  for stanza = 1, 4 do
    local widths = {}
    for k = 1, 300 do widths[k] = 1 + math.random() * 5 end
    texts[stanza] = text(widths)
  end
  local started = os.clock()
  local systems = engrave(recitation(texts), { width = 60, hyphens = { T.text(0.5), T.text(0.5), T.text(0.5), T.text(0.5) } })
  T.check(#systems > 20 and os.clock() - started < 5, ("four texts of 300 words: %d lines, %.1f s"):format(#systems, os.clock() - started))
end
