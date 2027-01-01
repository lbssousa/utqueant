-- Unit tests for the ties of some notes of a chord (Phase 4b part 5a), in measured music and
-- on the organ staves of free chant. font has the metadata of the tests of measured notes.
local T, font = ...
local chord = require("utqueant.chord")
local keys = require("utqueant.keys")
local layout = require("utqueant.layout")
local model = require("utqueant.model")
local pitch = require("utqueant.pitch")

-- ---- reading ----

local function tied(text)
  local note, message = pitch.parse(text)
  if not note then return message end
  local out = {}
  for i in ipairs(note.pitches) do out[i] = note.tied and note.tied[i] or "-" end
  return table.concat(out, " ") .. (note.tie and " ~" or "") .. (note.count and " *" .. note.count or "")
end
for text, wanted in pairs {
  ["<c' e'~ g'>4"] = "- e' -", ["<g' e'~ c'~>2."] = "c' e' -", ["<c' e'~ g'>*2"] = "- e' - *2", ["<c'~>4"] = "c'",
  ["<f'~ fis'>4"] = "f' -", ["<fis'~ f'>4("] = "- fis'", ["<c' e' g'>4~"] = "- - - ~", ["<a d'>*3~"] = "- - ~ *3",
  ["<c' e'~ g'>4~"] = "'<c' e'~ g'>4~' has '~' inside and after the chord; write it inside to tie some notes, or after the chord to tie those that the next one has too",
  ["<c'~ e'~>*2~"] = "'<c'~ e'~>*2~' has '~' inside and after the chord; write it inside to tie some notes, or after the chord to tie those that the next one has too",
  ["<c'~~ e'>4"] = "duplicate tie marker '~' in '<c'~~ e'>4'",
  ["<c' ~ e'>4"] = "cannot read the pitch '~' in '<c' ~ e'>4'",
  ["<c'~is e'>4"] = "cannot read the pitch 'c'~is' in '<c'~is e'>4'",
} do T.equal(tied(text), wanted, text) end
do
  local list = pitch.parse_list("<c' e'~>4 <c' e'>")
  T.equal(list[1].tied[2], "e'", "a tie inside a chord of \\syl")
  T.equal(list[2].tied, nil, "and not for the next one")
end

-- ---- scores ----

-- notes: as in \utqnote, "|type" for a bar, "/" for a line break, "clef:bass" or "key:2".
-- A table has more keys: { text = "...", tie = "above" }.
local function add(s, voice, notes)
  for i, note in ipairs(notes) do
    local t = type(note) == "table" and note or { text = note }
    local clef, key = t.text:match("^clef:(.*)$"), t.text:match("^key:(.*)$")
    if t.text:sub(1, 1) == "|" then s:add_bar { voice = voice, type = t.text:sub(2) }
    elseif t.text == "/" then s:add_break { voice = voice }
    elseif clef then s:set_clef(clef, { voice = voice })
    elseif key then s:set_key(key, { voice = voice })
    else s:add_note { voice = voice, id = (voice or "") .. "n" .. i, text = t.text, tie = t.tie, origin = "line " .. i } end
  end
end
local function measured(notes, staff)
  local s = model.new { mode = "measured" }
  s:add_staff(staff or {})
  add(s, nil, notes)
  return s
end
local function free(vocal, right, left, mode)
  local s = model.new { mode = mode or "free" }
  s:add_staff { id = "v" }
  s:add_staff { id = "r", group = "organ" }
  s:add_staff { id = "l", group = "organ", clef = "bass" }
  for _, voice in ipairs { { "c", "v" }, { "r", "r" }, { "l", "l" } } do s:add_voice { id = voice[1] .. "voice", staff = voice[2] } end
  add(s, "cvoice", vocal) add(s, "rvoice", right) add(s, "lvoice", left)
  return s
end
local function valid(s, label)
  T.check(s:finish(), label .. ": " .. ((s.errors[1] or {}).message or "valid"))
  return s
end
local function engrave(s, options, label)
  valid(s, label or "valid music")
  local set = { width = 100, font = font, warn = function() end }
  for k, v in pairs(options or {}) do set[k] = v end
  return assert(layout.score(s, set))
end
local function ops(system, role, note, staff)
  local out = {}
  for _, op in ipairs(system.ops) do
    if op.role == role and (not staff or op.staff == staff) and (not note or op.id == note or op.note == note or op.first == note) then out[#out + 1] = op end
  end
  return out
end
-- "1>1^ 2>1v": from each note to each note, and the side, from the lowest note
local function ties(system, first, staff)
  local out = {}
  for _, op in ipairs(ops(system, "tie", first, staff)) do
    out[#out + 1] = ("%s>%s%s"):format(op.pitch or "", op.last_pitch or "", op.below and "v" or "^")
  end
  table.sort(out)
  return table.concat(out, " ")
end

-- ---- which notes are joined, and the errors ----

local function joined(...)
  local s, out = measured { ... }, {}
  if not s:finish() then return s.errors[1].message end
  for _, tie in ipairs(s.ties) do
    local pairs_of = {}
    for i, pair in ipairs(tie.notes) do pairs_of[i] = pair.from .. ">" .. pair.to end
    out[#out + 1] = table.concat(pairs_of, " ") .. (tie.whole and " whole" or "")
  end
  return table.concat(out, ", ")
end
for _, case in ipairs {
  { "2>1", "<c' e'~ g'>4", "<e' a'>4" },
  { "1>1 2>2", "<c' e' g'>4~", "<c' e' a'>4" },
  { "1>1 2>2 3>3 whole", "<c' e' g'>4~", "<c' e' g'>4" },
  { "1>1 2>2 3>3 whole", "<c'~ e'~ g'~>4", "<c' e' g'>4" },
  { "1>1", "<c'~ e' g'>4", "<c' e' g'>4" }, -- the others begin again
  { "1>2", "g'4~", "<e' g'>4" }, { "2>1", "<e' g'>4~", "g'4" }, { "1>1 whole", "g'4~", "g'4" }, { "1>1 whole", "<g'~>4", "g'4" },
  { "2>1, 1>2", "<c' e'~>4", "e'4~", "<d' e'>4" },
  { "2>2, 2>1, 1>1", "<c' e'~ g'>4", "<d' e'~>4", "<e' a'>4~", "e'4" }, -- a chain
  { "2>1", "<fis' a'>4~", "<a' c''>4" }, { "2>1", "<f' fis'>4~", "<fis' a'>4" },
  { "1>1", "<e' g'>4~", "|single", "clef:bass", "key:2", "/", "<e' a'>4" },
  { "the tie on e' in the chord 'n1' finds no e' in 'n2'; a tie joins a note to the same one in the next note or chord", "<c' e'~ g'>4", "<c' f' g'>4" },
  { "the tie on c' in the chord 'n1' finds no c' in 'n2'; a tie joins a note to the same one in the next note or chord", "<c'~ e'~>4", "e'4" },
  { "the tie on fis' in the chord 'n1' finds no fis' in 'n2'; a tie joins a note to the same one in the next note or chord", "<fis'~ a'>4", "<f' a'>4" },
  { "the tie on e' in the chord 'n1' finds no e' in 'n2'; a tie joins a note to the same one in the next note or chord", "<e'~ a'>4", "<e'' a'>4" },
  { "the tie from 'n1' to 'n2' finds no note that both have", "<c' e'>4~", "<d' f'>4" },
  { "the tie from 'n1' to 'n2' finds no note that both have", "c'4~", "<cis' f'>4" },
  { "the tie from 'n1' to 'n2' finds no note that both have", "<c' e'>4~", "e''4" },
  { "the tie from note 'n1' to 'n2' connects notes of different pitches", "c'4~", "d'4" },
  { "the tie on note 'n1' cannot connect to the rest 'n2'", "<c' e'~>4", "r4" },
  { "the tie on note 'n1' has no following note", "<c' e'~>4" },
} do
  local wanted = table.remove(case, 1)
  T.equal(joined(table.unpack(case)), wanted, table.concat(case, " "))
end
for side, wanted in pairs {
  above = "tie=above is the same as '~' after the chord, which cannot be combined with '~' inside it",
  ["true"] = "tie=true is the same as '~' after the chord, which cannot be combined with '~' inside it",
  ["false"] = "conflicting tie syntax: '~' cannot be combined with tie=false",
} do
  T.equal(joined({ text = "<c' e'~>4", tie = side }, "<c' e'>4"), wanted, "tie=" .. side .. " with a tie inside")
  local s = model.new { mode = "measured" }
  s:add_shorthand({ notes = "<c' e'~>4 <c' e'>4 g'4", tie = side, text = T.text(1) })
  T.equal(s.errors[1] and s.errors[1].message, wanted, "the same in \\syl, tie=" .. side)
end
do -- where no voice can have ties
  local s = model.new {}
  s:add_note { text = "<c' e'~>" }
  T.equal(s.errors[1].message, "ties ('~') can only be used when mode=measured", "in chant")
  s = model.new { mode = "measured" }
  s:add_note { text = "<c' e'~>4", role = "recite" }
  T.equal(s.errors[1].message, "a reciting note cannot be tied", "on a reciting note")
end
do -- the report of the model
  local out = valid(measured { "<c' e'~ g'>4", "<e' a'>4~", "<e' a'>4" }, "a report"):describe()
  T.equal(#out.ties, 2, "two ties")
  T.equal(#out.ties[1].notes, 1, "one pair of notes")
  T.equal(out.ties[1].notes[1].from .. ">" .. out.ties[1].notes[1].to, "2>1", "its numbers")
  T.equal(out.ties[2].notes, nil, "nothing more when everything is tied")
  local events = out.voices[1].events
  T.equal(events[1].tie .. events[1].tie_to .. events[2].tie_from, "auton2n1", "the events")
end

-- ---- accidentals ----

-- For each note "# - b": the signs from the lowest note of each chord
local names = { [1] = "#", [0] = "n", [-1] = "b" }
local function signs(notes, mode, drawn)
  local s = measured(notes, { meter = mode == "measured" and "4/4" or nil })
  valid(s, "signs")
  local shown, out = keys.signs(s.voices[1].events, 0, mode, nil, drawn), {}
  for _, event in ipairs(s.voices[1].events) do
    if event.kind == "note" then
      local own = {}
      for i in ipairs(event.pitches) do own[i] = names[shown[event][i]] or "-" end
      out[#out + 1] = table.concat(own)
    end
  end
  return table.concat(out, " ")
end
for _, case in ipairs {
  -- over a bar: only the note that begins again shows its sign
  { "## #-", "<fis' ais'~>1", "<fis' ais'>1" },
  { "## -#", "<fis'~ ais'>1", "<fis' ais'>1" },
  { "## --", "<fis' ais'>1~", "<fis' ais'>1" },
  { "## --", "<fis' ais'>1~", "<fis' a'>1" },
  { "# -#", "fis'1~", "<fis' ais'>1" }, { "## - #", "<fis' ais'>1~", "ais'2", "ais'2" },
  -- a tie does not bring its sign into the measure, and the other note does
  { "## #- -#", "<fis' ais'~>1", "<fis' ais'>2", "<fis' ais'>2" },
  -- inside a measure all is in force
  { "## --", "<fis' ais'~>2", "<fis' ais'>2" },
  -- two alterations of one step: both show their signs if only one is tied, and the step is open
  { "# n# #", "fis'1~", "<f' fis'>2", "fis'2" }, { "# n# n", "fis'1~", "<f' fis'>2", "f'2" },
  { "- n#", "g'4~", "<g' gis'>4" }, { "- n# #", "g'4~", "<g' gis'>4", "gis'4" }, { "- bn", "g'4~", "<ges' g'>4" },
  { "n# n# #", "<f' fis'~>1", "<f' fis'>2", "fis'2" },
  { "-# -n#", "<g' ais'~>1", "<g' a' ais'>1" },
  -- not if both are tied, as it was before; nor for the same step in another octave
  { "n# -- #", "<f' fis'>1~", "<f' fis'>2", "fis'2" }, { "n# -- --", "<f' fis'>2~", "<f' fis'>2~", "<f' fis'>1" },
  { "# --", "fis'1~", "<fis' f''>1" }, { "# -#", "fis'1~", "<fis' fis''>1" },
  -- a new signature: both, as it was before
  { "n# n#", "<f' fis'>1~", "key:1", "<f' fis'>1" },
  { "n# - #", "<f' fis'~>1", "fis'2", "fis'2" },
  -- after a maior inside a measure: the reminder is for the notes that are not tied
  { "## #- -#", "<fis' ais'~>4", "|maior", "<fis' ais'>4", "<fis' ais'>2" },
  -- a change of key: each note against the new signature
  { "## -#", "<fis' ais'>1~", "key:1", "<fis' ais'>1" },
  { "## -# #", "<fis' ais'~>1", "key:1", "<fis' ais'>2", "eis'2" },
} do
  local wanted = table.remove(case, 1)
  T.equal(signs(case, "measured"), wanted, "signs of " .. table.concat(case, " "))
end
-- free chant: each note for itself, and those that a drawn tie reaches show nothing
for _, case in ipairs {
  { "## #-", "## ##", "<fis' ais'~>4", "<fis' ais'>4" },
  { "## - #", "## # #", "<fis' ais'>4~", "ais'4", "ais'4" },
  { "# n# #", "# n# #", "fis'4~", "<f' fis'>4", "fis'4" }, { "- n#", "- n#", "g'4~", "<g' gis'>4" }, -- two alterations of one step
  { "n# --", "n# n#", "<f' fis'>4~", "<f' fis'>4" }, { "n# n#", "n# n#", "<f'~ fis'>4", "<f' fis'>4" },
  { "## -#", "## -#", "<fis' ais'>4~", "key:1", "<fis' ais'>4" },
} do
  local with, without = table.remove(case, 1), table.remove(case, 1)
  T.equal(signs(case, "free", true), with, "signs of the organ, " .. table.concat(case, " "))
  T.equal(signs(case, "free", false), without, "without its ties, " .. table.concat(case, " "))
end

-- ---- curves ----

-- The side is that of the whole chord, whatever notes are tied.
for _, notes in ipairs { { "c'", "e'", "g'" }, { "g'", "b'", "d''" }, { "e'", "f'", "b'", "d''" }, { "a'", "c''", "e''", "g''" }, { "g'", "a'" } } do
  local plain = "<" .. table.concat(notes, " ") .. ">2"
  local whole = {}
  for i, op in ipairs(ops(engrave(measured { plain .. "~", plain })[1], "tie")) do whole[op.pitch] = op end
  T.equal(#whole, #notes, plain .. ": every tie")
  for i = 1, #notes do
    local some = {}
    for k, name in ipairs(notes) do some[k] = name .. (k == i and "~" or "") end
    local list = ops(engrave(measured { "<" .. table.concat(some, " ") .. ">2", plain })[1], "tie")
    local label = plain .. ", only note " .. i
    if T.equal(#list, 1, label) then
      T.equal(list[1].below, whole[i].below, label .. ": side")
      T.equal(list[1].pitch .. ">" .. list[1].last_pitch, i .. ">" .. i, label .. ": numbers")
      T.near(list[1].x1, whole[i].x1, 0.02, label .. ": begins where the others would")
      T.near(list[1].x2, whole[i].x2, 0.02, label .. ": ends where the others would")
      T.near(list[1].outer[2], whole[i].outer[2], 0.2, label .. ": beside its note")
    end
  end
end
for _, case in ipairs {
  { "2>1v", "<c' e'~ g'>4", "<e' a'>4" },
  { "1>1v 3>4^", "<c' e' g'>4~", "<c' d' f' g'>4" },
  { "1>1^ 3>4^", { text = "<c' e' g'>4", tie = "above" }, "<c' d' f' g'>4" },
  { "1>1v 3>4v", { text = "<c' e' g'>4", tie = "below" }, "<c' d' f' g'>4" },
  { ">2v", "g'4~", "<e' g'>4" }, { ">1^", "d''4~", "<d'' f''>4" }, -- as a note alone: away from the stems
  { ">2^", { text = "g'4", tie = "above" }, "<e' g'>4" },
  { "2>^", "<e' g'>4~", "g'4" }, { "1>v", "<e' g'>4~", "e'4" },
  { "1>v", "<e' g'>4~", "/", "e'4" }, { ">2v", "g'4~", "/", "<e' g'>4" },
} do
  local wanted = table.remove(case, 1)
  local texts = {}
  for i, note in ipairs(case) do texts[i] = type(note) == "table" and note.text .. " " .. note.tie or note end
  for _, system in ipairs(engrave(measured(case))) do T.equal(ties(system), wanted, table.concat(texts, " ")) end
end

-- Room: 0.9 between the two ends, beyond every head, also the displaced one of a note that
-- is not tied, and before every accidental.
for _, case in ipairs { { "<g'~ a'>16", "<g' ais'>16" }, { "<g' a'~>16", "<fis' a'>16" }, { "a'16~", "<aeses' a'>16" }, { "<c' g''~>16.", "g''16" }, { "<e''' g'''>16~", "g'''16" }, { "g'''16~", "<e''' g'''>16" } } do
  local label = table.concat(case, " ")
  local system = engrave(measured(case), { auto_beam = false }, label)[1]
  local tie, left, right = ops(system, "tie")[1], -math.huge, math.huge
  for _, op in ipairs(system.ops) do
    local box = op.op == "glyph" and font:box(op.name)
    if op.role == "note" or op.role == "flag" or op.role == "dot" then
      local id = op.id or op.note
      if id == "n1" then left = math.max(left, op.x + box.right) elseif op.role == "note" then right = math.min(right, op.x + box.left) end
    elseif op.role == "accidental" then right = math.min(right, op.x + box.left) end
  end
  for _, op in ipairs(ops(system, "leger")) do
    T.check(op.x2 < tie.x1 or op.x1 > tie.x2, label .. ": clear of the ledger lines")
  end
  T.check(tie.x1 > left + 0.05 and tie.x2 < right - 0.05, ("%s: a tie from %.2f to %.2f, between %.2f and %.2f"):format(label, tie.x1, tie.x2, left, right))
  T.check(tie.x2 - tie.x1 >= 0.9 - 0.02, label .. ": length of the tie")
end
-- The first half at the end of a line, before a bar, and the second one after it
do
  local systems = engrave(measured { "<c' e'~>1", "|single", "/", "<e' g'>1" }, { width = 14 })
  T.equal(ties(systems[1]) .. " " .. ties(systems[2]), "2>1^ 2>1^", "both halves")
  local bar = ops(systems[1], "bar")[1]
  T.check(ops(systems[1], "tie")[1].x2 < bar.x1, "the first half ends before the bar")
  T.check(ops(systems[1], "tie")[1].x2 - ops(systems[1], "tie")[1].x1 >= 0.5, "and has its room")
  T.equal(ops(systems[1], "tie")[1].cut .. ops(systems[2], "tie")[1].cut, "rightleft", "their ends")
  -- a note alone that goes on in a chord has the same room before the bar, down to the
  -- narrowest line that is not refused
  for _, case in ipairs { { "g'1~", "<e' g'>1" }, { "g'''1~", "<e''' g'''>1" }, { "g'16~", "<e' g'>16" } } do
    local tried = 0
    for width = 7, 10, 0.25 do
      local fits, lines = pcall(engrave, measured { case[1], "|single", "/", case[2] }, { width = width, auto_beam = false })
      if fits then
        local tie, stroke = ops(lines[1], "tie")[1], ops(lines[1], "bar")[1]
        tried = tried + 1
        T.check(tie.x2 < stroke.x1 and tie.x2 - tie.x1 >= 0.7 - 0.02, ("%s: room for the half tie before the bar, width %.2f"):format(case[1], width))
      end
    end
    T.check(tried >= 5, case[1] .. ": lines wide enough")
  end
end

-- The ties of a note whose sign is there again, before both signs
do
  local system = engrave(measured { "g'4~", "<g' gis'>4" })[1]
  local list, left = {}, math.huge
  for _, op in ipairs(ops(system, "accidental")) do
    list[#list + 1] = op.pitch .. op.name
    left = math.min(left, op.x + font:box(op.name).left)
  end
  table.sort(list)
  T.equal(table.concat(list, " "), "1accidentalNatural 2accidentalSharp", "both signs beside a tied note")
  T.equal(ties(system), ">1v", "and one tie")
  T.check(ops(system, "tie")[1].x2 < left, "which ends before them")
  local systems = engrave(measured({ "<g' gis'~>1", "/", "<g' gis'>1" }, { meter = "4/4" }))
  T.equal(#ops(systems[2], "accidental"), 2, "both signs at the beginning of a line")
end

-- A note alone tied into a chord, or the other way round, has the places of a chord. Its dot
-- and its ledger lines are no obstacles beside them.
do
  local function after_dot(first, second, side)
    local system = engrave(measured { { text = first, tie = side }, second })[1]
    return ops(system, "tie")[1].x1 - ops(system, "dot")[1].x
  end
  for _, side in ipairs { "above", "below" } do
    for _, note in ipairs { "a'", "g'" } do
      local wanted = after_dot("<" .. note .. " e''>4.", note .. "8", side)
      T.near(after_dot(note .. "4.", "<" .. note .. " e''>8", side), wanted, 0.01, note .. ": after the dot of a note alone as after that of a chord, " .. side)
    end
  end
  for _, case in ipairs { { "eisis2~", "<eisis f'''>4." }, { "e'''2~", "<e' e'''>2" }, { "<e g'>2~", "e2" }, { "<e' e'''>2~", "e'''2" }, { "<c, e'>1", "c,1", "above" }, { "c,1", "<c, e'>1", "above" } } do
    for _, op in ipairs(ops(engrave(measured { { text = case[1], tie = case[3] }, case[2] })[1], "tie")) do
      local depth = 0
      for i = 4, 6, 2 do depth = math.max(depth, math.abs(op.outer[i] - op.outer[2])) end
      T.check(depth < 2, ("%s %s: a flat tie, not %.1f deep"):format(case[1], case[2], depth))
    end
  end
end
-- Room after a new clef or key, 0.8 for the end of the arch, also before a note alone
do
  local function room(first, change, second)
    local system = engrave(measured { first, change, second })[1]
    local last = -math.huge
    for _, op in ipairs(system.ops) do
      if op.role == "clef" or op.role == "key" then last = math.max(last, op.x + font:box(op.name).right) end
    end
    return ops(system, "note", "n3")[1].x - last
  end
  for _, change in ipairs { "clef:bass", "key:2" } do
    T.near(room("<e' g'>2~", change, "g'2") - room("<e' g'>2", change, "g'2"), 0.8, 0.02, change .. ": room before a note alone")
    T.near(room("g'2~", change, "<e' g'>2") - room("g'2", change, "<e' g'>2"), 0.8, 0.02, change .. ": room before a chord")
  end
end
-- The end of a line without a bar, and with a far custos, whose ledger lines are avoided
do
  local system = engrave(measured { "c,1~", "/", "<c, a''>1" }, { width = 11, custos = true })[1]
  local custos, lines = ops(system, "custos")[1], 0
  for _, op in ipairs(system.ops) do
    if op.op == "rule" and op.role == "leger" and op.x1 < custos.x and op.x2 > custos.x then
      lines = lines + 1
      T.check(ops(system, "tie")[1].x2 <= op.x1 - 0.08 + 1e-6, "the half tie of a note alone ends before the ledger lines of the custos")
    end
  end
  T.check(lines > 0, "a custos with ledger lines")
end
for _, case in ipairs { { "g'1~", "<e' g'>1" }, { "e'''1~", "<e' e'''>1" }, { "g'1~", "<g' e'''>1" }, { "g'16~", "<e' g'>16" }, { "<e' e'''>1~", "e'''1" } } do
  for _, custos in ipairs { false, true } do
    local tried, least = 0, math.huge
    for width = 5, 11, 0.1 do
      local fits, lines = pcall(engrave, measured { case[1], "/", case[2] }, { width = width, auto_beam = false, custos = custos })
      if fits then
        tried = tried + 1
        for _, tie in ipairs(ops(lines[1], "tie")) do
          least = math.min(least, tie.x2 - tie.x1)
        end
      end
    end
    T.check(tried > 9 and least >= 0.7 - 0.02, ("%s%s: room for the half tie at the end of a line, %.2f"):format(case[1], custos and " and a custos" or "", least))
  end
end

-- A new line: only tied notes show again a sign that was in force; the others need none.
do
  local systems = engrave(measured({ "<fis' ais'>4", "<fis' ais'~>4", "/", "<fis' ais'>4", "<fis' ais'>4" }, { meter = "4/4" }), { custos = true })
  local function shown(note)
    local out = {}
    for _, op in ipairs(ops(systems[2], "accidental", note)) do out[#out + 1] = op.pitch end
    return table.concat(out, " ")
  end
  T.equal(shown("n4"), "2", "the sign of the tied note, and not of the other one")
  T.equal(shown("n5"), "", "nothing more in the measure")
  T.equal(#ops(systems[1], "custos-accidental"), 1, "the custos shows the sign of the highest note")
  -- a natural that the other note needs stays beside the repeated sharp
  systems = engrave(measured({ "fis'4", "<fis'' ais''~>4", "/", "<f' ais''>4" }, { meter = "4/4" }))
  local list = {}
  for _, op in ipairs(ops(systems[2], "accidental")) do list[#list + 1] = op.pitch .. op.name end
  table.sort(list)
  T.equal(table.concat(list, " "), "1accidentalNatural 2accidentalSharp", "both signs at the beginning of a line")
end

-- Across a clef the tied notes turn to one side, and those that are not tied do not count:
-- with the same clef, chords with other notes below are no such case.
do
  local system = engrave(measured { "<c' g'~ b'~>2", "<g' b' d''>2" })[1]
  T.equal(ties(system), "2>1v 3>2^", "another lowest note is no new clef")
  for _, op in ipairs(ops(system, "tie")) do T.near(op.outer[2], op.outer[8], 1e-6, "level ties") end
  system = engrave(measured { "<c' g'~ b'~>2", "clef:bass", "<g' b' d''>2" })[1]
  T.equal(ties(system), "2>1^ 3>2^", "towards the second chord")
  local y = { ops(system, "note", "n1"), ops(system, "note", "n3") }
  for _, op in ipairs(ops(system, "tie")) do
    T.check(op.outer[2] > y[1][op.pitch].y and op.outer[2] < y[1][op.pitch].y + 1, "from its own note")
    T.check(op.outer[8] > y[2][op.last_pitch].y and op.outer[8] < y[2][op.last_pitch].y + 1, "to its own note")
  end
  system = engrave(measured { "<c' g'~>2", "clef:bass", "<g' b' d''>2" })[1]
  T.equal(ties(system), "2>1^", "one note")
  system = engrave(measured { "<a' b'~>2", "clef:alto", "<a b'>2" })[1]
  T.equal(ties(system), "2>2^", "up with the tied note, although the lowest notes go down")
  system = engrave(measured { { text = "<c' g'>2", tie = "below" }, "clef:bass", "<g' b'>2" })[1]
  T.equal(ties(system), "2>1v", "a side that the author asks for")
end

-- ---- syllables, slurs and symbols ----

do
  local function slurs(notes)
    local s = measured {}
    s:add_shorthand { notes = notes, text = T.text(2, { source = "a" }) }
    local system = engrave(s, {}, notes)[1]
    return #ops(system, "slur") .. " " .. #ops(system, "syllable")
  end
  T.equal(slurs("<c' e'>4~ <c' e'>4"), "0 1", "a chord that only goes on has no slur")
  T.equal(slurs("<c' e'~>4 <c' e'>4"), "1 1", "a note begins again")
  T.equal(slurs("<c' e'>4~ <c' f'>4"), "1 1", "a note moves")
  T.equal(slurs("<c' e'>4~ c'4"), "1 1", "a note ends")
  T.equal(slurs("<c' e'>4~ <c' e'>4~ <c' e'>4"), "0 1", "a longer chain")
end
do -- each of two tied chords can have a symbol
  local s = measured {}
  s:add_symbol { text = "C" } add(s, nil, { "<c' e'~ g'>4" })
  s:add_symbol { text = "Am" } s:add_note { text = "<c' e' a'>4" }
  valid(s, "symbols on both chords")
  T.equal(s.voices[1].events[2].symbol.text, "Am", "the symbol of the second chord")
end

-- ---- free chant with an organ ----

do
  local chant, left = { "g'", "a'", "|minor", "b'", "a'" }, { "g*2", "g*2" }
  local s = free(chant, { "<b d'~ fis'>*2", "<c' d' fis'>", "d'" }, left)
  local system = engrave(s)[1]
  T.equal(#s.warnings, 0, "the division has its place")
  T.equal(ties(system, nil, "r"), "2>2v", "the tie of one note")
  local bars = {}
  for _, op in ipairs(ops(system, "bar", nil, "r")) do bars[#bars + 1] = op end
  T.check(#bars > 0, "the bar of the organ where only some notes are tied")
  T.equal(#ops(system, "accidental", nil, "r"), 2, "the other note shows its accidental")
  local events = s:describe().voices[2].events
  local heads = {}
  for _, event in ipairs(events) do if event.kind == "note" then heads[#heads + 1] = event.head end end
  T.equal(table.concat(heads, " "), "white black black", "each chord has its own colour")

  local function count(right, options)
    local one = engrave(free(chant, right, left), options)[1]
    return #ops(one, "tie", nil, "r") .. " " .. #ops(one, "accidental", nil, "r")
  end
  T.equal(count { "<b d'~ fis'>*2", "<c' d' fis'>*2" }, "1 2", "one tie")
  T.equal(count { "<b d' fis'>*2~", "<c' d' fis'>*2" }, "2 1", "the notes in common")
  T.equal(count({ "<b d' fis'>*2~", "<c' d' fis'>*2" }, { organ_ties = false }), "0 2", "without the ties every note shows its accidental")
  T.equal(count { "fis'*2~", "<d' fis'>*2" }, "1 1", "a note into a chord")
  T.equal(count { "<d' fis'>*2~", "fis'*2" }, "1 1", "a chord into a note")
  s = free(chant, { "<b d'~>*2", "<c' e'>*2" }, left)
  T.check(not s:finish() and s.errors[1].message:find("the tie on d' in the chord 'rvoicen1' finds no d' in 'rvoicen2'", 1, true), "the error in free chant")
end
do -- the room: a note alone keeps organ-tie-separation, and a chord that of its ties
  local function white(right, options)
    local system = engrave(free({ "g'", "a'" }, right, { "g", "g" }), options)[1]
    local first, second = ops(system, "note", "rvoicen1")[1], ops(system, "note", "rvoicen2")[1]
    local box = font:box(first.name)
    return second.x - first.x - (box.right - box.left)
  end
  T.check(white({ "d'~", "<d' f'>" }, { organ_tie_separation = 7 }) >= 7 - 1e-6, "a note alone into a chord")
  T.near(white({ "<d' f'>~", "d'" }, { organ_tie_separation = 7 }), white({ "<d' f'>~", "d'" }), 1e-6, "a chord into a note")
  for _, case in ipairs { { "<d' f'>", "<d' g'>" }, { "<d' f'>", "d'" }, { "d'", "<d' f'>" } } do -- in one neumatic group, where the notes are near
    local function near(tie)
      local s = model.new { mode = "free" }
      s:add_staff { id = "v" } s:add_staff { id = "r", group = "organ" } s:add_staff { id = "l", group = "organ", clef = "bass" }
      for _, voice in ipairs { { "c", "v" }, { "r", "r" }, { "l", "l" } } do s:add_voice { id = voice[1] .. "voice", staff = voice[2] } end
      s:add_shorthand { voice = "cvoice", notes = "g' a'", text = T.text(1) }
      add(s, "rvoice", { case[1] .. tie, case[2] }) add(s, "lvoice", { "g*2" })
      local system = engrave(s, { organ_ties = false })[1]
      return ops(system, "note", "rvoicen2")[1].x - ops(system, "note", "rvoicen1")[1].x
    end
    T.near(near("~"), near(""), 1e-6, case[1] .. ": ties that are not drawn take no room")
  end
end
do -- a tie over a line break: the signs of the tied notes only are printed again
  local s = free({ "g'", "/", "a'" }, { "<cis' fis'>~", "<d' fis'>" }, { "g", "g" })
  local systems = engrave(s)
  T.equal(#systems, 2, "two lines")
  T.equal(ties(systems[1], nil, "r") .. " " .. ties(systems[2], nil, "r"), "2>2^ 2>2^", "both halves")
  T.equal(#ops(systems[2], "accidental", nil, "r"), 1, "the sign of the tied note")
end
