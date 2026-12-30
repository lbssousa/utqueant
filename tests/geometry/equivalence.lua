-- Linked elements and shorthands give the same model and geometry, apart
-- from the identifiers; the same file can be included twice.
local T = dofile((os.getenv("UTQUEANT_ROOT") or ".") .. "/tests/lib.lua")
local json = require("utqueant.json")
local report = json.decode(T.read(arg[1]))
local function normalize(score)
  local names, count = {}, 0
  local function visit(v)
    if type(v) ~= "table" then return end
    local keys = {}
    for k in pairs(v) do keys[#keys + 1] = k end
    table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
    for _, k in ipairs(keys) do
      if k == "id" or k == "bar" or k == "note" or k == "staff" or k == "last" then
        if type(v[k]) == "string" and not names[v[k]] then
          count = count + 1
          names[v[k]] = "#" .. count
        end
        v[k] = names[v[k]] or v[k]
      elseif k == "neume" then -- the names of groups are apart from the identifiers
        local name = "neume " .. v[k]
        if not names[name] then
          count = count + 1
          names[name] = "#" .. count
        end
        v[k] = names[name]
      else
        visit(v[k])
      end
    end
  end
  visit(score)
  return json.encode(score)
end
T.equal(#report.scores, 62, "scores")
local a, b, c = normalize(report.scores[1]), normalize(report.scores[2]), normalize(report.scores[3])
T.check(a == b, "linked elements and shorthand agree")
T.check(a == c, "a second inclusion agrees with the first")
T.equal(report.scores[4].model.staves[1].key, -3, "the key in the report")
T.check(normalize(report.scores[4]) == normalize(report.scores[5]), "key= and \\key agree")
-- the group of each note, in the model and in the engraved objects
local wanted = "x x y y z auto-1 w"
for _, i in ipairs { 7, 9 } do
  local groups = {}
  for j, event in ipairs(report.scores[i].model.voices[1].events) do groups[j] = event.neume end
  T.equal(table.concat(groups, " "), wanted, "groups in the model, score " .. i)
end
local groups = {}
for _, object in ipairs(report.scores[7].systems[1].objects) do
  if object.role == "note" then groups[#groups + 1] = object.neume end
end
T.equal(table.concat(groups, " "), wanted, "groups of the engraved notes")
local slurs = {}
for _, object in ipairs(report.scores[7].systems[1].objects) do
  if object.role == "slur" then
    slurs[#slurs + 1] = ("%s-%s %s %d+%d"):format(object.note, object.last, object.neume, #object.outer, #object.inner)
  end
end
T.equal(table.concat(slurs, ", "), "a-b x 8+8, c-d y 8+8", "slurs in the report")
local phrases = {}
for _, object in ipairs(report.scores[7].systems[1].objects) do
  if object.role == "phrasing-slur" then
    phrases[#phrases + 1] = ("%s-%s %d %s %d+%d"):format(object.note, object.last, object.groups, tostring(object.below), #object.outer, #object.inner)
  end
end
T.equal(table.concat(phrases, ", "), "a-e 3 true 8+8", "phrasing slurs in the report")
T.check(report.scores[1].model.voices[1].events[1].neume == nil, "no groups when none is given")
T.check(normalize(report.scores[6]) == normalize(report.scores[7]), "separators and neume= agree")
T.check(normalize(report.scores[8]) == normalize(report.scores[9]), "separators and neume= agree with render=false")
T.check(normalize(report.scores[10]) == normalize(report.scores[11]), "es, as, eses and ases are ees, aes, eeses and aeses")
T.equal(#report.scores[10].model.voices[1].events, 6, "notes with short names")
-- changes, in the model and among the engraved objects, apart from the first signs
local kinds, signs = {}, {}
for i, event in ipairs(report.scores[13].model.voices[1].events) do kinds[i] = event.clef or event.key or event.kind end
T.equal(table.concat(kinds, " "), "note bass bar 2 note treble_8 note", "changes in the model")
for _, object in ipairs(report.scores[13].systems[1].objects) do
  if object.name and object.role:find("clef") or object.role:find("key") then
    signs[#signs + 1] = ("%s %s %s"):format(object.role, object.id or "-", object.scale and "scaled" or object.name)
  end
end
T.equal(table.concat(signs, ", "), "clef - gClef, clef-change c fClefChange, key-change k accidentalSharp, key-change k accidentalSharp, clef-change d scaled",
  "changes among the objects")
T.check(normalize(report.scores[12]) == normalize(report.scores[13]), "short and long names of the changes agree")
T.check(normalize(report.scores[14]) == normalize(report.scores[15]), "short and long names of the signs agree")
T.check(normalize(report.scores[16]) == normalize(report.scores[17]), "\\syl with a bar type and a syllable with bar= agree")
T.check(normalize(report.scores[18]) == normalize(report.scores[19]), "id= in \\syl names the bar")
for _, i in ipairs { 20, 22, 24 } do
  T.check(normalize(report.scores[i]) == normalize(report.scores[i + 1]), "\\utqsign is the same as the character, score " .. i)
end
T.check(normalize(report.scores[26]) == normalize(report.scores[27]), "short and long names of the line breaks agree")
T.equal(#report.scores[26].systems, 3, "lines of the score with two line breaks")
do
  local hyphens, plain = 0, 0
  for _, object in ipairs(report.scores[28].systems[1].objects) do
    if object.role == "hyphen" then hyphens = hyphens + 1 end
    if object.role == "syllable" and object.text == "-" then plain = plain + 1 end
  end
  T.equal(hyphens .. " " .. plain, "4 1", "hyphens between syllables, also after a box, and one that is text")
end
-- the text is a syllable that points to the bar, in the model and in the engraving
local event = report.scores[17].model.voices[1].events[2]
T.equal(event.kind .. " " .. event.stanza1.text, "bar †", "a text under a bar in the model")
local under = {}
for _, object in ipairs(report.scores[17].systems[1].objects) do
  if object.bar then under[#under + 1] = ("%s %s %s %s"):format(object.role, object.text, tostring(object.note), object.stanza) end
end
T.equal(table.concat(under, ", "), "syllable † nil 1, syllable *ij. nil 1", "texts under bars among the objects")
-- the quilisma: \syl, \utqsyl and the linked elements, in four settings
for i = 29, 38, 3 do
  local short = normalize(report.scores[i])
  T.check(short == normalize(report.scores[i + 1]), "\\syl and \\utqsyl agree on the quilisma, score " .. i)
  T.check(short == normalize(report.scores[i + 2]), "the letter w and shape=quilisma agree, score " .. i)
  local shapes, drawn = {}, 0
  for j, note in ipairs(report.scores[i].model.voices[1].events) do shapes[j] = note.shape and "q" or "-" end
  T.equal(table.concat(shapes), "-q--qqq-q", "quilismas in the model, score " .. i)
  for _, system in ipairs(report.scores[i].systems or {}) do
    for _, object in ipairs(system.objects) do
      if object.role == "note" and object.op == "polygon" and object.shape == "quilisma" then drawn = drawn + 1 end
    end
  end
  T.equal(drawn, i < 38 and 5 or 0, "engraved quilismas, score " .. i)
end
-- the parts of a psalm tone, in the model and in the engraved notes
do
  local wanted = "intonatio -, intonatio -, tenor -, mediatio accent, mediatio accent, mediatio additional, terminatio preparatory, - -"
  local function listed(objects, field)
    local out = {}
    for _, object in ipairs(objects) do
      if object[field] == "note" then out[#out + 1] = (object.part or "-") .. " " .. (object["function"] or "-") end
    end
    return table.concat(out, ", ")
  end
  for i = 41, 43, 2 do
    T.check(normalize(report.scores[i]) == normalize(report.scores[i + 1]), "\\psalmpart and part= agree, score " .. i)
    T.equal(listed(report.scores[i].model.voices[1].events, "kind"), wanted, "parts in the model, score " .. i)
  end
  T.equal(#report.scores[41].systems, 1, "lines of the score with parts")
  T.equal(listed(report.scores[41].systems[1].objects, "role"), wanted, "parts of the engraved notes")
end
-- a recitation over several lines: the note is the same one on each, and says that it is repeated
for i = 45, 51, 2 do
  local notes, texts, name = {}, {}, nil
  for j, system in ipairs(report.scores[i + 1].systems) do
    for _, object in ipairs(system.objects) do
      if object.id == "a" and object.role == "note" then
        notes[j], name = tostring(object.repeated), object.name or object.op
        T.equal(object.hole ~= nil, i == 49, "the hole of a wide breve in the report, score " .. i)
      elseif object.note == "a" and object.role == "syllable" then
        texts[#texts + 1] = object.text .. (object.repeated and "+" or "")
      end
    end
  end
  T.check(#notes > 1 and table.concat(notes, " ") == "nil" .. (" true"):rep(#notes - 1), "a repeated note in the report: " .. table.concat(notes, " "))
  T.equal((table.concat(texts):gsub("+", "")), ("m"):rep(17), "the text of a repeated note in the report")
  T.equal(#texts, #notes, "a text for each repeated note")
  T.check(texts[1]:sub(-1) ~= "+" and texts[2]:sub(-1) == "+", "a repeated text says so")
  T.equal(name, ({ [45] = "noteheadDoubleWhole", [47] = "noteheadDoubleWholeSquare", [49] = "polygon", [51] = "polygon" })[i], "the sign in the report")
  T.equal(report.scores[i].model.voices[1].events[1].stanza1.text, ("m"):rep(17), "the whole text in the model")
  T.check(normalize(report.scores[i]) == normalize(report.scores[i + 1]), "recitations by both ways agree, score " .. i)
end
-- breve-wide-filled agrees with breve-wide in every detail except having no hole
do
  local hollow, filled = report.scores[49], report.scores[51]
  T.equal(#filled.systems, #hollow.systems, "breve-wide-filled: same systems as breve-wide")
  for j, hs in ipairs(hollow.systems) do
    local fs = filled.systems[j]
    T.equal(#fs.objects, #hs.objects, "breve-wide-filled: same objects on system " .. j)
    for k, ho in ipairs(hs.objects) do
      local fo = fs.objects[k]
      if ho.op == "polygon" then
        T.equal(fo.hole, nil, "breve-wide-filled: no hole in report")
        T.check(ho.hole ~= nil, "breve-wide: has hole in report")
        ho.hole = nil
      end
    end
  end
  T.check(normalize(hollow) == normalize(filled), "breve-wide-filled matches breve-wide apart from hole")
end
-- additional notes, accent signs, accented groups and part names, by both ways
do
  for i = 53, 55, 2 do
    T.check(normalize(report.scores[i]) == normalize(report.scores[i + 1]), "psalm signs shorthand and linked agree, score " .. i)
    local ag = {}
    for _, event in ipairs(report.scores[i].model.voices[1].events) do
      if event.kind == "note" then ag[#ag + 1] = event.accent_group or "-" end
    end
    T.equal(table.concat(ag, " "), "- g g -", "accent_group in the model, score " .. i)
  end
  local roles = { parenthesis = 0, accent = 0, ["accent-brace"] = 0, ["part-name"] = 0 }
  local parenthesized_note = false
  for _, object in ipairs(report.scores[53].systems[1].objects) do
    if roles[object.role] then roles[object.role] = roles[object.role] + 1 end
    if object.role == "note" and object.parenthesized then
      parenthesized_note = true
      T.equal(object.scale, 0.75, "small epenthesis scale in report")
    elseif object.role == "parenthesis" then
      T.equal(object.scale, 0.75, "small parenthesis scale in report")
    end
  end
  T.check(parenthesized_note, "parenthesized note in report")
  T.equal(roles.parenthesis, 2, "two parentheses in report")
  T.equal(roles["accent-brace"], 1, "one accent-brace in report")
  T.equal(roles.accent, 2, "two accents in report")
  T.equal(roles["part-name"], 2, "two part-names in report")
end
-- custos, elision ~, and melisma extenders, by both ways
do
  T.check(normalize(report.scores[57]) == normalize(report.scores[58]), "custos/elision/extender shorthand and linked agree")
  local sys1, sys2 = report.scores[57].systems[1], report.scores[57].systems[2]
  local roles1, roles2 = {}, {}
  local elision_rule
  for _, o in ipairs(sys1.objects) do
    roles1[o.role] = (roles1[o.role] or 0) + 1
    if o.role == "syllable" then elision_rule = o.center_rule end
  end
  for _, o in ipairs(sys2.objects) do roles2[o.role] = (roles2[o.role] or 0) + 1 end
  T.equal(roles1.custos, 1, "custos in report on line 1")
  T.equal(roles1["custos-accidental"], 1, "custos-accidental in report on line 1")
  T.equal(roles1.extender, 1, "extender in report on line 1")
  T.equal(elision_rule, "elision", "elision center_rule in report")
  T.equal(roles2.custos or 0, 0, "no custos on last line in report")
  T.equal(roles2.extender, 1, "extender in report on line 2")
  T.check(normalize(report.scores[59]) == normalize(report.scores[60]), "lyric-tie=overtie ~ agrees with \\utqovertie")
  T.check(normalize(report.scores[61]) == normalize(report.scores[62]), "lyric-tie=doubletie ~ agrees with \\utqdoubletie")
end
T.finish("equivalence")
