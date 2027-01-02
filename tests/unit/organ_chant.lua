-- Free chant above an organ: how many chant notes each organ note lasts, the messages that
-- help to find a wrong number, the colours of the heads, and where the notes stand.
local T, font = ...
local model = require("utqueant.model")
local layout = require("utqueant.layout")
local pitch = require("utqueant.pitch")

-- ---- the number after a * ----

for text, wanted in pairs {
  ["d'*3"] = 3, ["d'*1"] = 1, ["<a d' f'>*12"] = 12, ["r*2"] = 2, ["d'*3~"] = 3, ["d'*3(~"] = 3, ["d'"] = "nil", ["<a d'>~"] = "nil",
} do
  local note, message = pitch.parse(text)
  T.equal(note and tostring(note.count) or message, tostring(wanted), "the number of " .. text)
end
do
  local note = pitch.parse("<a d'>*3~)")
  T.check(note.tie and note.slur_markers[1] == ")", "the markers after a number")
end
for _, text in ipairs { "d'*", "d'*0", "d'*03", "d'*-1", "d'*1/2", "d'*1.5", "d'*3*2", "d'*3x", "d'~*3", "*3", "d'*99999" } do
  local note, message = pitch.parse(text)
  T.check(not note and #message > 0, text .. " is not a note")
end
T.check(select(2, pitch.parse("d'*1/2")):find("several organ notes over one chant note are not engraved yet", 1, true), "a part of a chant note")
T.equal(pitch.parse("<a~ d'>*2").tied[1], "a", "a tie inside a chord")
do
  local list = pitch.parse_list("d'*3 e'")
  T.equal(list[2].count, nil, "a number is not for the next note")
end

-- ---- scores ----

-- text: notes, and |bars with an optional id, as in "g' |minima:d a'". A note can have keys
-- after a slash: "g'/id=n1" or "<b_d'>/at=n1/head=white".
local function write(s, voice, text)
  for token in text:gmatch("%S+") do
    if token:sub(1, 1) == "|" then
      local type, id = token:match("^|([^:]+):?(.*)$")
      if type == "break" then s:add_break { voice = voice, id = id } else s:add_bar { voice = voice, type = type, id = id ~= "" and id or nil } end
    elseif token:sub(1, 4) == "key:" then
      s:set_key(token:sub(5), { voice = voice })
    else
      local note = { voice = voice, text = token:match("^[^/]+"):gsub("_", " ") }
      for key, value in token:gmatch("/(%w+)=([^/]+)") do note[key] = value end
      s:add_note(note)
    end
  end
end
local function score(vocal, right, left, mode, order)
  local s = model.new { mode = mode or "free" }
  s:add_staff { id = "v" }
  s:add_staff { id = "r", group = "organ" }
  s:add_staff { id = "l", group = "organ", clef = "bass" }
  for _, id in ipairs(order or { "chant", "rh", "lh" }) do s:add_voice { id = id, staff = ({ chant = "v", rh = "r", lh = "l" })[id] } end
  write(s, "chant", vocal) write(s, "rh", right) write(s, "lh", left)
  return s
end
local function engrave(s, options)
  options = options or {}
  options.width, options.font = options.width or 80, font
  return layout.score(s, options)
end
local function covers(voice)
  local out = {}
  for _, event in ipairs(voice.events) do
    if event.kind == "note" then out[#out + 1] = ("%d:%d%s"):format(event.time.n, event.covers, event.rest and "r" or event.white and "w" or "b") end
  end
  return table.concat(out, " ")
end
local five = "g'/id=n1 a'/id=n2 b'/id=n3 a'/id=n4 g'/id=n5"
for _, case in ipairs {
  { "d'*3 d' d'", "0:3w 3:1b 4:1b", "numbers" },
  { "d'*3/at=n1 d'/at=n4 d'", "0:3w 3:1b 4:1b", "numbers and at=" },
  { "d'/at=n1 d'/at=n4", "0:3w 3:2w", "at= alone" },
  { "d' d'/at=n2", "0:1b 1:4w", "the last at= lasts to the end" },
  { "d'/at=n1 d' d'/at=n3 d'*2", "0:1b 1:1b 2:1b 3:2w", "one note before a note without at=" },
  { "r*2 d'/at=n3", "0:2r 2:3w", "a rest" },
  { "d'*3/head=black d'/head=white d'", "0:3b 3:1w 4:1b", "a colour of the author" },
} do
  local s = score(five, case[1], "g*5")
  T.check(s:finish(), case[3] .. ": " .. ((s.errors[1] or {}).message or ""))
  T.equal(covers(s.voices[2]), case[2], case[3])
end
-- a reciting note still counts as one, and what stands under it is white
for _, case in ipairs {
  { "d'*3", "0:3w", "a reciting note among others" },
  { "d' <b_d'> d'", "0:1b 1:1w 2:1b", "a reciting note alone" },
  { "d' d'/head=black d'", "0:1b 1:1b 2:1b", "head=black under a reciting note" },
  { "d' d'~ d'", "0:1b 1:1w 2:1b", "a tie from a reciting note" },
  { "d' r d'", "0:1b 1:1r 2:1b", "a rest under a reciting note" },
} do
  local s = score("g' a'/role=recite g'", case[1], "g*3")
  T.check(s:finish(), case[3] .. ": " .. ((s.errors[1] or {}).message or ""))
  T.equal(covers(s.voices[2]), case[2], case[3])
  T.equal(s:describe().voices[2].events[1].covers, tonumber(case[2]:match(":(%d)")), case[3] .. ": its count")
end

local function refused(label, wanted, right, left, vocal)
  local s = score(vocal or five, right, left or "g*5")
  local valid = s:finish()
  local message
  if valid then _, message = engrave(s) message = message and message.message else message = s.errors[1].message end
  for _, part in ipairs(type(wanted) == "table" and wanted or { wanted }) do
    T.check(message and message:find(part, 1, true), ("%s refused with '%s', not '%s'"):format(label, part, tostring(message or "nothing")))
  end
end
refused("a short hand", { "the notes of the voice 'rh' last 4 chant notes, but the voice 'chant' has 5", "nothing sounds from its note 5 ('n5') on" }, "d'*3 d'")
refused("a long hand", { "last 6 chant notes, but the voice 'chant' has 5", "the chant ends before the end of 'last'" }, "d'*3 d' d'*2/id=last")
refused("a chant without notes", "the voice 'chant' has no notes", "d'", "g", "|minima")
refused("a hand without notes", "the voice 'rh' of the organ has no notes; write a rest for the 5 notes of the chant, as in r*5", "")
-- the message about a total names the first bar that does not agree, and the last one that does
local phrases = "g' a' |minima:one g' a' g' |minor:two g' a' |finalis:three"
refused("a wrong number in the second phrase", { "the first bar where no note of 'rh' ends is the minor 'two'", "the one before it, which agrees, is the minima 'one'" },
  "d'*2 d'*4 d'*2", "g*7", phrases)
refused("a wrong number in the first phrase", "the first bar where no note of 'rh' ends is the minima 'one'", "d'*3 d'*3 d'*2", "g*7", phrases)
refused("a wrong number at the end", "last 8 chant notes, but the voice 'chant' has 7", "d'*2 d'*3 d'*3", "g*7", phrases)
refused("at= too late", { "the note 'x' begins at the chant note 'n4'", "nothing in the voice 'rh' sounds at 'n3' before it", "r*1" }, "d'*2 d'*2/at=n4/id=x")
refused("at= too early", "the note 'x' begins at the chant note 'n2', but 'w' before it lasts up to 'n3'", "d'*3/id=w d'/at=n2/id=x")
refused("two notes at one place", "both begin at the chant note 'n2'; several organ notes over one chant note are not engraved yet", "d' d'/at=n2 d'/at=n2")
refused("at= with an unknown name", "no note with the identifier 'n9'", "d' d'/at=n9")
refused("at= with a note of the organ", "must name a note of the chant", "d'/id=w d'/at=w")
refused("an unknown head", "unknown head 'grey'; it is white or black", "d'*5/head=grey")
refused("the head of a rest", "a rest cannot have head=white", "r*5/head=white")
refused("a duration", { "notes have no duration when mode=free", "as in d'*3" }, "d'4")
refused("a reciting note", "a reciting note is not engraved yet", "d'*5/role=recite")
refused("a quilisma", "a note with shape=quilisma is not engraved yet", "d'*5/shape=quilisma")
refused("an additional note", "a note with function=additional is not engraved yet", "d'*5/function=additional")
refused("a group", "a neumatic group is not engraved", "d'/neume=x d'*4/neume=x")
refused("a cut note", "the bar 'm' cuts the note", "d'*5", nil, "g' a' |single:m b' a' g'")
refused("a break inside a note", { "the line break 'b' is inside the note 'x' of the voice 'rh', which lasts 3 chant notes from '", "on; divide the note with a tie there" },
  "d' d'*3/id=x d'", "g g g g g", "g' a' |break:b b' a' g'")
refused("a break inside a rest", { "is inside the rest 'x' of the voice 'rh'", "on; write two rests instead of one there" },
  "d' r*3/id=x d'", "g g g g g", "g' a' |break:b b' a' g'")
refused("a cut rest", { "the bar 'm' cuts the rest 'x'", "or write two rests instead of one" }, "r*5/id=x", "g*2 g*3", "g' a' |single:m b' a' g'")
refused("the note that crosses the end of the chant", "the chant ends before the end of 'x'", "d'*3 d'*4/id=x d'/id=y")
-- what only an organ in free chant has
do
  local function message(text, mode, voice)
    local s = score("g'", "d'", "g", "free")
    if mode then s = model.new { mode = mode } s:add_staff { id = "v" } s:add_voice { id = "chant" } end
    write(s, voice or "chant", text)
    s:finish()
    return s.errors[1] and s.errors[1].message or "nothing"
  end
  T.check(message("g'*2"):find("*2 is for the notes of an organ", 1, true), "a number in the chant")
  T.check(message("g'/head=white"):find("head=white is for the notes of an organ", 1, true), "a colour in the chant")
  T.check(message("g'/at=x"):find("at=x is for the notes of an organ", 1, true), "at= in the chant")
  T.check(message("g'4*2", "measured"):find("*2 is for an organ with mode=free", 1, true), "a number in measured music")
  T.check(message("g'~"):find("ties", 1, true), "a tie in the chant")
  T.check(message("g'("):find("slur", 1, true), "a slur marker in the chant")
  local s = score("g'/id=a a'/id=b", "d'*2", "g*2")
  s:add_slur { from = "a", to = "b" }
  T.check(not s:finish() and s.errors[1].message:find("\\utqslur is only for the notes of an organ", 1, true), "\\utqslur in the chant")
end

-- ---- divisions ----

do
  local s = score("g' a' |minima:one g' a' g' |minor:two g' |invisible:three a' |finalis:four", "d'*3 d'*2 d'*2", "g*2 g*5")
  T.check(s:finish(), "divisions inside organ notes are valid")
  T.equal(#s.warnings, 2, "a warning for each of them, and none for an invisible bar")
  T.check(s.warnings[1].message:find("the minima 'one' is not the end of an organ note: '", 1, true), s.warnings[1].message)
  T.check(s.warnings[1].message:find("of the voice 'rh' lasts from note 1 ('", 1, true), s.warnings[1].message)
  T.check(s.warnings[2].message:find("of the voice 'lh' lasts from note 3 ('", 1, true), s.warnings[2].message)
  local bars = 0
  for _, event in ipairs(s.voices[2].events) do if event.kind == "bar" then bars = bars + 1 end end
  T.equal(bars, 1, "only the finalis gives the organ a bar")
  for _, case in ipairs {
    { "r*4", "g*2 g*2", "before it, or write two rests instead of one" },
    { "d'*4", "g*2 g*2", "before it, or divide the note with a tie" },
    { "r*4", "g*4", "before it, or divide the note with a tie, and write two rests instead of one" },
  } do
    s = score("g' a' |minima g' a' |finalis", case[1], case[2])
    T.check(s:finish() and #s.warnings == 1, "one warning")
    local message = s.warnings[1].message
    T.equal(message:sub(-#case[3]), case[3], "what to do about " .. case[1] .. " and " .. case[2])
  end
  s = score("g' a' |minima g' |finalis", "d'*2~ d'", "g*2 g")
  T.check(s:finish() and #s.warnings == 0, "a tie at the division")
  T.equal(s.voices[2].events[2].type, "single", "the bar of the organ")
end

-- ---- the model in the report ----

do
  local s = score(five, "<b_d'>*3 d'/head=white/at=n4 r", "g*5")
  T.check(s:finish(), "a report")
  local d = s:describe()
  local one, two, three = d.voices[2].events[1], d.voices[2].events[2], d.voices[2].events[3]
  T.equal(("%s %s %s %s"):format(one.covers, one.at, one.head, one.time), "3 n1 white 0/1", "a chord")
  T.equal(("%s %s %s %s"):format(two.covers, two.at, two.head, two.time), "1 n4 white 3/1", "a note")
  T.equal(("%s %s %s"):format(three.covers, three.at, three.head), "1 n5 nil", "a rest")
  T.equal(one.duration, nil, "no invented duration")
  T.equal(#d.timeline, 6, "the notes of the chant and the end")
  -- chant alone has no time
  s = model.new { mode = "free" }
  s:add_staff { id = "v" } s:add_voice { id = "chant" }
  write(s, "chant", five)
  T.check(s:finish(), "chant alone")
  d = s:describe()
  T.equal(tostring(d.timeline) .. tostring(d.voices[1].events[1].time), "nilnil", "no time in chant alone")
end

-- ---- on the page ----

local function find(system, staff, role)
  local out = {}
  for _, op in ipairs(system.ops) do if op.staff == staff and op.role == role then out[#out + 1] = op end end
  table.sort(out, function(a, b) return (a.x or a.x1) < (b.x or b.x1) end)
  return out
end
local function systems(s, options)
  T.check(s:finish(), (s.errors[1] or {}).message or "valid")
  local result, problem = engrave(s, options)
  T.check(result, problem and problem.message or "engraved")
  return result
end
do -- colours and rests
  local system = systems(score(five, "<b_d'>*3 d' r", "r*2 g g*2"))[1]
  local names = {}
  for _, role in ipairs { "note", "rest" } do
    for _, staff in ipairs { "r", "l" } do for _, op in ipairs(find(system, staff, role)) do names[#names + 1] = op.name end end
  end
  T.equal(table.concat(names, " "), "noteheadHalf noteheadHalf noteheadBlack noteheadBlack noteheadHalf restQuarter restHalf", "heads and rests")
  -- the rest under a reciting note follows its number, whatever the sign of that note
  for _, sign in ipairs { "double-whole", "breve", "breve-wide", "breve-wide-filled" } do
    system = systems(score("g' a'/role=recite a'/role=recite g'", "d' <b_d'> r d'", "g*4"), { recite_note = sign })[1]
    names = {}
    for _, role in ipairs { "note", "rest" } do for _, op in ipairs(find(system, "r", role)) do names[#names + 1] = op.name end end
    T.equal(table.concat(names, " "), "noteheadBlack noteheadHalf noteheadHalf noteheadBlack restQuarter", "under recite-note=" .. sign)
  end
end
do -- ties and slurs
  local function curves(options, staff)
    local system = systems(score("g' a' b' a'", "<cis'_e'>*2~ <cis'_e'> d'", "g(~ g a b)"), options)[1]
    return #find(system, staff, "tie") .. " " .. #find(system, staff, "slur") .. " " .. #find(system, staff, "accidental")
  end
  T.equal(curves({}, "r"), "2 0 1", "the ties, and one accidental for both chords")
  T.equal(curves({}, "l"), "1 0 0", "a slur is not drawn by default")
  T.equal(curves({ organ_slurs = true }, "l"), "1 1 0", "organ-slurs=true")
  T.equal(curves({ organ_ties = false }, "r"), "0 0 2", "without the ties each chord shows its accidental")
  T.equal(curves({ organ_ties = false, organ_slurs = true }, "l"), "0 1 0", "both options")
  for field, name in pairs { organ_ties = "organ-ties", organ_slurs = "organ-slurs" } do
    local s = score(five, "d'*5", "g*5")
    s:finish()
    local _, problem = engrave(s, { [field] = "maybe" })
    T.check(problem and problem.message:find(name .. " must be true or false", 1, true), name .. " with another value")
  end
end
do -- each note shows its own accidental, as in chant
  local system = systems(score("g' a' b'", "cis' cis' c'", "g*3"))[1]
  T.equal(#find(system, "r", "accidental"), 2, "no accidental goes on to the next note")
  system = systems(score("g' a'", "<c'_cis'> d'", "g*2"))[1]
  T.equal(#find(system, "r", "accidental"), 2, "two alterations of one step show both")
end
do -- the options have no effect in measured music
  local function count(options)
    local system = systems(score("g'4 a'4", "d'4~ d'4", "g4( a4)", "measured"), options)[1]
    return #find(system, "r", "tie") + #find(system, "l", "slur")
  end
  T.equal(count {}, 2, "a tie and a slur in measured music")
  T.equal(count { organ_ties = false }, 2, "organ-ties in measured music")
end
do -- a chord that needs room moves the notes of a group apart, as far as the setting says
  local function white(separation)
    local s = score("g' a'", "<cis'_dis'_gis'> <cis'_dis'_gis'>", "g*2")
    local system = systems(s, { organ_note_separation = separation })[1]
    local right, left = -math.huge, math.huge
    for _, op in ipairs(find(system, "r", "note")) do
      if op.id == s.voices[2].events[1].id then right = math.max(right, op.x + font:box(op.name).right) end
    end
    for _, op in ipairs(find(system, "r", "accidental")) do
      if op.note == s.voices[2].events[2].id then left = math.min(left, op.x + font:box(op.name).left) end
    end
    return left - right
  end
  T.near(white(nil), 0.5, 1e-6, "organ-note-separation by default")
  T.near(white(1.5), 1.5, 1e-6, "organ-note-separation=1.5")
end
do -- a bar that only the organ has: the distances of a bar of the chant
  local function places(vocal, right)
    local system, out = systems(score(vocal, right, "g a", "free"))[1], {}
    for i, op in ipairs(find(system, "v", "note")) do out[i] = op.center end
    return out[2] - out[1]
  end
  T.near(places("g' a'", "d' |single e'"), places("g' |maior a'", "d' e'"), 1e-6, "the room for a bar of the organ")
end
do -- a text under a bar where the left hand goes on: the chords of the right hand keep apart
  local s = score("g' |minima:m a'", "<cis'_dis'_gis'> <ceses'_des'_eses'_ges'>", "g*2")
  s:add_syllable { bar = "m", stanza = 1, text = T.text(0.2, { plain = "i" }) }
  local system = systems(s, { organ_note_separation = 6 })[1]
  local right, left = -math.huge, math.huge
  for _, op in ipairs(find(system, "r", "note")) do
    if op.id == s.voices[2].events[1].id then right = math.max(right, op.x + font:box(op.name).right) end
  end
  for _, op in ipairs(find(system, "r", "accidental")) do
    if op.note ~= s.voices[2].events[1].id then left = math.min(left, op.x + font:box(op.name).left) end
  end
  T.check(left - right >= 0.5 - 1e-6, ("the white of %.2f over a bar with a text"):format(left - right))
end
do -- a line never ends inside an organ note
  local notes = ("g' "):rep(30)
  local list = systems(score(notes, ("d'*3 "):rep(10), ("g*6 "):rep(5)), { width = 40 })
  T.check(#list > 2, "several systems")
  for i, system in ipairs(list) do T.equal(#find(system, "v", "note") % 6, 0, "whole organ notes on the system " .. i) end
  local s = score(notes, "d'*30", "g*30")
  T.check(s:finish(), "one long note")
  local _, problem = engrave(s, { width = 40 })
  T.check(problem and problem.message:find("a line cannot end inside an organ note or rest: divide the note with a tie", 1, true), "a note longer than the line")
  T.check(problem and not problem.message:find("reciting", 1, true), "nothing about a recited text")
  -- each organ note covers one chant note: only the recited text is too long
  s = score("g'/id=a/role=recite a'/id=b", "d' d'", "g g")
  s:add_syllable { note = "a", text = T.text(60) }
  T.check(s:finish(), "a long recited text")
  _, problem = engrave(s, { width = 40 })
  T.check(problem and problem.message:find("the text of a reciting note does not go on to the next line", 1, true), "the recited text is the cause: " .. tostring(problem and problem.message))
  T.check(problem and not problem.message:find("a tie", 1, true), "no advice about a tie")
end
do -- ties that are not drawn take no room: the page is that of the same notes without them
  local high, chord = "<a''_c'''>", "<b_d'>"
  for _, case in ipairs {
    { "at a division", "g' |minima a'", "<c'_d'_g'>%s <c'_d'_g'>", "g g" },
    { "in a group", "g'/neume=x a'/neume=x", "d'%s d'", "g g" },
    { "at the end of a line", "g' ;a'", chord .. "%s " .. chord, "g g" },
    { "before a custos", "g' ;a'", high .. "%s " .. high, "g g", true },
  } do
    local function page(tie, drawn)
      local vocal, rest = case[2]:match("^([^;]*);?(.*)$")
      local s = score(vocal, case[3]:format(tie), case[4])
      if rest ~= "" then
        s:add_break { voice = "chant", justify = "false" }
        write(s, "chant", rest)
      end
      local out = {}
      for _, system in ipairs(systems(s, { organ_ties = drawn, custos = case[5] })) do
        out[#out + 1] = ("%.4f"):format(system.width)
        for _, staff in ipairs { "v", "r", "l" } do
          for _, op in ipairs(find(system, staff, "note")) do out[#out + 1] = ("%.4f"):format(op.x) end
        end
      end
      return table.concat(out, " ")
    end
    T.equal(page("~", false), page("", true), "organ-ties=false " .. case[1])
    T.check(page("~", true) ~= page("", true), "the drawn tie takes room " .. case[1])
  end
end
do -- a syllable over several organ notes brings no slur
  local s = score("g' a'", "d'/id=x e'/id=y", "g g")
  s:add_syllable { note = "x", last = "y", text = T.text(1) }
  T.equal(#find(systems(s, { organ_slurs = true, neume_style = "slur" })[1], "r", "slur"), 0, "no automatic slur on an organ staff")
end
do -- a wide mark on a bar of the organ, at a division of the chant, stays inside the margins, on both sides
  for side, hands in pairs { left = { "d' |single:x d'*4", "g g*4" }, right = { "d'*4 |single:x d'", "g*4 g" } } do
    local s = score(side == "left" and "g' |minima a' g' a' g'" or "g' a' g' a' |minima g'", hands[1], hands[2])
    s:add_mark { bar = "x", text = T.text(30) }
    local system = systems(s, { width = 60, ragged_last = true })[1]
    local found = find(system, "r", "mark")
    T.equal(#found, 1, "the mark of the organ, near the " .. side)
    T.check(found[1].x >= -1e-6 and found[1].x + 30 <= system.width + 1e-6,
      ("the mark goes from %.2f to %.2f on a staff of %.2f"):format(found[1].x, found[1].x + 30, system.width))
  end
end
do -- the voices can be declared in any order: the page and every message stay the same
  local json = require("utqueant.json")
  local notes = ("g' "):rep(40)
  local cases = {
    { "a page", "g'/id=a b' |minima a'/role=recite fis' |maior g' a' |finalis", "<b_d'>*2 <cis'_e'>~ <cis'_e'> r*2", "g*2 a |single a g*2", 80 },
    { "a long note of the right hand", "g'/origin=first " .. notes, "d'*41", ("g "):rep(41), 40, "first", "divide the note with a tie" },
    { "a long note of the left hand", "g'/origin=first " .. notes, ("d' "):rep(41), "g*41", 40, "first", "divide the note with a tie" },
    { "a long rest", "g'/origin=first " .. notes, ("d' "):rep(41), "r*41", 40, "first", "write two rests instead of one" },
    { "a long text", "g' a' g'/id=q/role=recite/origin=text", "d'*2 d'/origin=organ", "g*2 g", 40, "text", "the text of a reciting note" },
    { "a break inside a note", "g' |break:b a'", "d'*2/id=x", "g g", 80, nil, "is inside the note 'x'" },
    { "a division inside a rest", "g' |minima:m a'", "r*2", "g g", 80 },
    { "a wrong total", "g' a' |minima:m a'", "d'*2", "g*3", 80, nil, "nothing sounds from its note 3" },
  }
  for _, case in ipairs(cases) do
    local wanted
    for _, order in ipairs { "chant rh lh", "chant lh rh", "rh chant lh", "lh chant rh", "rh lh chant", "lh rh chant" } do
      local list = {}
      for id in order:gmatch("%S+") do list[#list + 1] = id end
      local s = score(case[2], case[3], case[4], nil, list)
      if case[1] == "a page" then
        s:add_syllable { note = "a", text = T.text(2) }
      end
      if case[1] == "a long text" then s:add_syllable { note = "q", text = T.text(60) } end
      local out, problem = {}, nil
      if s:finish() then
        local page
        page, problem = engrave(s, { width = case[5] })
        for i, system in ipairs(page or {}) do
          for _, op in ipairs(system.ops) do out[#out + 1] = i .. json.encode(op) end
        end
      else
        problem = s.errors[1]
      end
      for _, warning in ipairs(s.warnings) do out[#out + 1] = warning.message end
      table.sort(out)
      out[#out + 1] = problem and tostring(problem.origin) .. ": " .. problem.message
      if case[7] then
        T.check(problem and problem.message:find(case[7], 1, true), ("%s, declared as %s: %s"):format(case[1], order, tostring(problem and problem.message)))
      end
      if case[6] then T.equal(problem and problem.origin, case[6], ("the place of %s, declared as %s"):format(case[1], order)) end
      out = table.concat(out, "\n")
      wanted = wanted or out
      T.check(#out > 0 and out == wanted, ("%s, declared as %s, is the same"):format(case[1], order))
    end
  end
end

-- An organ with more bars than the chant has at one place: also in a row with a text, or after
-- a recited text, the bars stand in order, and the row as a whole after the text
do
  local d = layout.defaults
  local orders = { -- the bars of the organ, and the one under the maior of the chant
    { { "single" }, 1 }, { { "single", "double" }, 1 }, { { "double", "single" }, 2 }, { { "single", "double", "double" }, 1 },
    { { "double", "double", "single" }, 3 }, { { "double", "single", "double" }, 2 },
  }
  local function edges(system, id)
    local x1, x2 = math.huge, -math.huge
    for _, op in ipairs(system.ops) do
      if op.role == "bar" and op.id == id then x1, x2 = math.min(x1, op.x1), math.max(x2, op.x2) end
    end
    return x1, x2
  end
  for _, case in ipairs {
    { "a text over an ordinary note", held = true, wide = 12 }, { "a short text over an ordinary note", held = true, wide = 0.35 },
    { "a text just past an ordinary note", held = true, wide = 4 }, { "a text on a reciting note", wide = 12 }, { "a short text on a reciting note", wide = 1 }, { "a text under the bar", star = true },
    { "a text over an ordinary note and one under the bar", held = true, wide = 12, star = true },
  } do
    for _, order in ipairs(orders) do
      for _, options in ipairs { { width = 300, ragged_last = true }, { width = 60 }, { width = 34 }, { cut = true, width = 60 } } do
        for _, chord in ipairs { "c'", "<c' d' e' f'>" } do
          local label = ("organ %s, %s, %s, width %d%s"):format(table.concat(order[1], " "), case[1], chord, options.width, options.cut and ", a break" or "")
          local score = model.new { mode = "free" }
          score:add_staff { id = "v" }
          score:add_staff { id = "right", group = "organ" }
          score:add_staff { id = "left", group = "organ", clef = "bass" }
          score:add_voice { id = "c", staff = "v" }
          score:add_voice { id = "rh", staff = "right" }
          score:add_voice { id = "lh", staff = "left" }
          score:add_note { voice = "c", id = "first", text = "g'" }
          score:add_note { voice = "c", id = "r", text = "a'", role = case.wide and "recite" or nil }
          if case.held then score:add_note { voice = "c", id = "n", text = "g'" } end
          score:add_bar { voice = "c", id = "m", type = "maior" }
          if options.cut then score:add_break { voice = "c" } end
          score:add_note { voice = "c", id = "z", text = "g'" }
          score:add_syllable { note = "first", text = T.text(1) }
          score:add_syllable { note = "r", last = case.held and "n" or "r", text = T.text(case.wide or 1) }
          if case.star then score:add_syllable { bar = "m", text = T.text(0.6) } end
          score:add_syllable { note = "z", text = T.text(4) }
          for _, voice in ipairs { "rh", "lh" } do
            score:add_note { voice = voice, text = "c" .. (case.held and "*2" or "*1") }
            score:add_note { voice = voice, id = voice .. 1, text = voice == "rh" and chord or "c" } -- under the note before the bars
            for i, kind in ipairs(order[1]) do score:add_bar { voice = voice, id = voice .. "-bar" .. i, type = kind } end
            score:add_note { voice = voice, text = "c" }
          end
          T.check(score:finish(), label .. ": " .. tostring(score.errors[1] and score.errors[1].message))
          local systems, why = layout.score(score, { width = options.width, font = font, ragged_last = options.ragged_last, hyphens = { T.text(0.5) } })
          if T.check(systems, label .. ": " .. tostring(why and why.message)) then
            local system = systems[1]
            local places = {}
            for i = 1, #order[1] do
              places[i] = { edges(system, "rh-bar" .. i) }
              local x1, x2 = edges(system, "lh-bar" .. i)
              if x1 < math.huge then places[i] = { math.min(x1, places[i][1]), math.max(x2, places[i][2]) } end
              T.check(places[i][1] < math.huge, label .. ": an organ bar is missing")
              if i > 1 then T.check(places[i][1] - places[i - 1][2] > d.neume_pad - 1e-6, ("%s: bar %d near the one before"):format(label, i)) end
            end
            local x1, x2 = edges(system, "m")
            T.near((x1 + x2) / 2, (places[order[2]][1] + places[order[2]][2]) / 2, 0.1, label .. ": the maior over its organ bar")
            local text, head, after = 0, 0, math.huge
            for _, op in ipairs(system.ops) do
              if op.role == "syllable" and op.note == "r" then text = op.x + op.text.width end
              if op.role == "syllable" and op.note == "z" then after = math.min(after, op.x) end
              if op.role == "note" and (op.id == "n" or op.id == "r") then head = math.max(head, op.x + font:box(op.name).right) end
              if op.role == "note" and op.id == "rh1" then
                T.check(places[1][1] - op.x - font:box(op.name).right > d.bar_pad - 1e-6, label .. ": a bar near an organ head")
              end
            end
            if case.wide then
              T.check(places[1][1] - text > d.recite_pad - 1e-6, label .. ": a bar near the recited text")
              if case.wide == 12 and not case.star and options.width == 300 then
                T.near(places[1][1] - math.max(text, head), after - places[#places][2], case.held and 2 or 1e-6, label .. ": the row in the middle")
              end
            end
          end
        end
      end
    end
  end
end

-- The first bars of such a row are only those of the organ
do
  local d = layout.defaults
  local function row(text, held, kinds, type, cut, width, ragged)
    local s = score("g'/id=a", "", "")
    s:add_note { voice = "chant", id = "t", text = "a'", role = "recite" }
    if held then s:add_note { voice = "chant", id = "n", text = "g'" } end
    s:add_bar { voice = "chant", id = "m", type = type }
    if cut then s:add_break { voice = "chant" } end
    s:add_note { voice = "chant", id = "z", text = "g'" }
    s:add_syllable { note = "t", last = held and "n" or "t", text = T.text(text) }
    s:add_syllable { note = "z", text = T.text(4) }
    for _, voice in ipairs { "rh", "lh" } do
      s:add_note { voice = voice, text = held and "c'*3" or "c'*2" }
      for i, kind in ipairs(kinds) do s:add_bar { voice = voice, id = voice .. i, type = kind } end
      s:add_note { voice = voice, text = "c'" }
    end
    T.check(s:finish(), "organ bars first: " .. tostring(s.errors[1] and s.errors[1].message))
    local systems = engrave(s, { width = width, ragged_last = ragged, hyphens = { T.text(0.5) } })
    if not systems then return end
    local found = { count = #systems, heads = {}, bars = {}, syllable = {} }
    for _, op in ipairs(systems[1].ops) do
      if op.role == "note" then found.heads[op.id] = { op.x + font:box(op.name).left, op.x + font:box(op.name).right } end
      if op.role == "syllable" then found.syllable[op.note] = { op.x, op.x + op.text.width } end
      if op.role == "bar" then
        local bar = found.bars[op.id] or { math.huge, -math.huge }
        found.bars[op.id] = { math.min(bar[1], op.x1), math.max(bar[2], op.x2) }
      end
    end
    return found
  end
  -- a short text leaves the row between the heads
  local found = row(0.35, true, { "double", "single" }, "maior", false, 300, true)
  T.near(found.bars.rh1[1] - found.heads.n[2], found.heads.z[1] - found.bars.m[2], 0.2 + 1e-6, "a short text: the row between the heads")
  -- the line ends at a divided repeat
  for _, held in ipairs { false, true } do
    found = row(20, held, { "single", "double", "single" }, "repeat-start", true, 60)
    for id, bar in pairs(found.bars) do
      T.check(bar[1] - found.syllable.t[2] > d.recite_pad - 1e-6, ("a divided repeat: %.2f between the text and %s"):format(bar[1] - found.syllable.t[2], id))
    end
  end
  -- the 1.0 is only before the first bar: on the tightest line the others are nearer
  for _, cut in ipairs { false, true } do
    local least, width = math.huge, 50
    repeat
      found = row(13, false, { "double", "single" }, "maior", cut, width, false)
      if found and (cut or found.count == 1) then least = math.min(least, found.bars.m[1] - found.bars.rh1[2]) end
      width = width - 0.1
    until not found or width < 20
    T.near(least, d.bar_pad, 0.15, "the distance to the second bar on the tightest line, " .. (cut and "at its end" or "within it"))
  end
end

-- Rows of every two kinds of bar, and some of three, with and without an organ, after a
-- recited text or with a text under one of them: each row can be engraved, on one line or
-- divided, and its first bar stands after the recited text
do
  local kinds = { "virgula", "minima", "maior", "finalis", "repeat-start", "repeat-end", "repeat-both", "invisible" }
  local rows = {}
  for _, a in ipairs(kinds) do
    rows[#rows + 1] = { a }
    for _, b in ipairs(kinds) do
      rows[#rows + 1] = { a, b }
      if a == "virgula" or a == "invisible" then rows[#rows + 1] = { a, b == "virgula" and "maior" or "invisible", b } end
    end
  end
  local situations = { { "a reciting note", wide = 13 }, { "a held note", wide = 13, held = true }, { "a short text", wide = 0.4, held = true }, { "a text under a bar" } }
  local engraved = 0
  for r, row in ipairs(rows) do
    for k, case in ipairs(situations) do
      for o, organ in ipairs { false, {}, { "single" }, { "double", "single" } } do
        local turn = r + k + o -- the other variants take turns
        local label = ("%s after %s, organ %s, variant %d"):format(table.concat(row, " "), case[1], organ and "with " .. table.concat(organ, " ") or "none", turn % 9)
        local s = model.new { mode = "free" }
        s:add_staff { id = "v" }
        if organ then
          s:add_staff { id = "right", group = "organ" }
          s:add_staff { id = "left", group = "organ", clef = "bass" }
        end
        s:add_voice { id = "c", staff = "v" }
        for voice, staff in pairs(organ and { rh = "right", lh = "left" } or {}) do
          s:add_voice { id = voice, staff = staff }
          s:add_note { voice = voice, text = case.held and "c'*3" or "c'*2" }
          for i, kind in ipairs(organ) do s:add_bar { voice = voice, id = voice .. i, type = kind } end
          s:add_note { voice = voice, text = "c'*2" }
        end
        s:add_note { voice = "c", id = "a", text = "g'" }
        s:add_note { voice = "c", id = "r", text = "a'", role = case.wide and "recite" or nil }
        if case.held then s:add_note { voice = "c", id = "n", text = "g'" } end
        for i, kind in ipairs(row) do
          if i == #row and turn % 3 == 1 then s:set_key(2, { voice = "c" }) elseif i == #row and turn % 3 == 2 then s:set_clef("bass", { voice = "c" }) end
          s:add_bar { voice = "c", id = "b" .. i, type = kind }
        end
        s:add_note { voice = "c", id = "z", text = "g'" }
        s:add_note { voice = "c", id = "y", text = "g'" }
        s:add_bar { voice = "c", id = "end", type = "finalis" }
        s:add_syllable { note = "r", last = case.held and "n" or "r", text = T.text(case.wide or 1) }
        if not case.wide then s:add_syllable { bar = "b" .. turn % #row + 1, text = T.text(turn % 2 == 0 and 0.6 or 6) } end
        s:add_syllable { note = "z", text = T.text(2) }
        T.check(s:finish(), label .. ": " .. tostring(s.errors[1] and s.errors[1].message))
        -- long, tight and divided lines
        local long = case.wide == 13
        local widths = { 300, long and 48 or 38, long and 34 or 24 }
        for _, width in ipairs(row[#row] == "repeat-start" and widths or { widths[(r // 3 + o) % 3 + 1] }) do
          local ok, systems, why = pcall(layout.score, s, { width = width, font = font, ragged_last = width ~= 48 and width ~= 38, hyphens = { T.text(0.5) } })
          T.check(ok, ("%s, width %d: %s"):format(label, width, tostring(systems)))
          T.check(not ok or systems or width < 48 and why.message:find("needs", 1, true), ("%s, width %d: %s"):format(label, width, tostring(why and why.message)))
          for i, system in ipairs(ok and systems or {}) do
            engraved = engraved + 1
            local text, first, last = nil, math.huge, 0
            for _, op in ipairs(system.ops) do
              if op.role == "syllable" and op.note == "r" then text = math.max(text or 0, op.x + op.text.width) end
              if op.role == "bar" and op.id and op.id:match("^b%d") then -- a virgula is a glyph
                first = math.min(first, op.x1 or op.x + font:box(op.name).left)
              end
              if op.role == "bar" and op.x2 then last = math.max(last, op.x2) end
            end
            if table.concat(row, " ") == "virgula repeat-start" and case.wide and i < #systems and first < math.huge and turn % 3 ~= 1 then -- not before a new signature
              T.near(last, system.width, 1e-6, ("%s, width %d: the last bar at the end of the line"):format(label, width))
            end
            if case.wide and text then
              T.check(first - text > layout.defaults.recite_pad - 1e-6, ("%s, width %d: %.2f between the text and the first bar"):format(label, width, first - text))
            end
          end
        end
      end
    end
  end
  T.check(engraved > 1500, "systems of rows of bars: " .. engraved)
end
