-- The room that an organ takes under free chant, measured in the PDF of organ_chant_room.tex:
-- ties, chord symbols, a custos, and the lyrics beside long bars and under an organ staff.
-- Also the colours under the four signs of a reciting note.
-- Usage: texlua tests/geometry/organ_chant_room.lua file.pdf font
local P = dofile((os.getenv("UTQUEANT_ROOT") or ".") .. "/tests/pdf.lua")
local T = dofile(P.root .. "/tests/lib.lua")
local pdf, name = P.systems(arg[1]), arg[2]
local reader = assert(loadfile(P.root .. "/tests/objects.lua"))(P, name)
local defaults = require("utqueant.layout").defaults
local distances = require("utqueant.layout").distances
local tol = 0.02

-- The staff `row` of the system `number`, and the white between two of its objects
local function items(number, row, kind) return reader.kind(reader.objects(assert(pdf[3 * (number - 1) + row])), kind) end
local function white(a, b) return b.x1 - a.x2 end
T.equal(#pdf, 3 * 18, name .. ": staves") -- the fifth score has two systems

-- the tie of a single note
for number, wanted in ipairs { distances.organ_tie_separation[2], 2.5 } do
  local heads, sung = items(number, 2, "head"), items(number, 1, "head")
  T.near(white(heads[1], heads[2]), wanted, tol, ("%s: the white of a tie, score %d"):format(name, number))
  T.near(white(sung[2], sung[3]), 0.7, tol, name .. ": the other notes of the group stay as they are")
  T.equal(#items(number, 2, "curve"), 1, name .. ": the tie")
end
do
  local heads, bar = items(3, 2, "head"), items(3, 2, "bar")[1]
  T.check(white(heads[1], bar) >= 4 - tol, ("%s: %.2f between a tied note and a bar"):format(name, white(heads[1], bar)))
end

-- two chord symbols in a voice of the organ: the largest white between their letters
do
  local letters = {}
  for row = 1, 3 do for _, g in ipairs(pdf[3 * 3 + row].text) do if g.font:find("LMSans") then letters[#letters + 1] = g end end end
  table.sort(letters, function(a, b) return a.x < b.x end)
  T.equal(#letters, 5, name .. ": letters of two symbols, G7M and D7")
  local most, space = 0, pdf[10].space
  for i = 2, #letters do most = math.max(most, (letters[i].x - letters[i - 1].x - letters[i - 1].width) / space) end
  T.check(most >= distances.chord_symbol_separation[2] - tol, ("%s: %.2f between two symbols"):format(name, most))
end

-- the accidental of a custos on the right hand
do
  local heads, signs = items(5, 2, "head"), items(5, 2, "sign")
  T.equal(#signs, 1, name .. ": the accidental of the custos")
  T.near(white(heads[#heads], signs[1]), defaults.custos_gap, tol, name .. ": the white before the custos")
end

-- the texts beside the long bars, and those of an organ staff
local function texts(system)
  local words, line = {}, P.lines(system)
  T.equal(#line, 1, name .. ": one line of lyrics")
  for _, item in ipairs(reader.kind(reader.objects(system), "text")) do
    local last = words[#words]
    if last and item.x1 - last.x2 < 0.5 then last.x2 = math.max(last.x2, item.x2) else words[#words + 1] = { x1 = item.x1, x2 = item.x2 } end
  end
  return words
end
do
  local words, strokes = texts(pdf[3 * 6 + 1]), {}
  for row = 1, 3 do
    for _, bar in ipairs(items(7, row, "bar")) do
      local y = (pdf[3 * 6 + row].y - pdf[3 * 6 + 1].y) / pdf[19].space
      if bar.y1 + y < -3 and bar.y2 + y > -9 then strokes[#strokes + 1] = bar end
    end
  end
  T.equal(#words, 3, name .. ": three words")
  T.check(#strokes >= 2, name .. ": two long bars")
  for _, stroke in ipairs(strokes) do
    for _, word in ipairs(words) do
      local between = word.x1 > stroke.x1 and white(stroke, word) or white(word, stroke)
      T.check(between >= defaults.word_pad - tol, ("%s: %.2f between a word and a long bar"):format(name, between))
    end
  end
  words = texts(pdf[3 * 7 + 2])
  T.equal(#words, 2, name .. ": two words under the right hand")
  T.check(white(words[1], words[2]) >= defaults.word_pad - tol, ("%s: %.2f between two words of an organ staff"):format(name, white(words[1], words[2])))
end

-- white (E0A3) under a reciting note, black (E0A4) under the others and with head=black
for number = 9, 12 do
  for row, wanted in pairs { [2] = { 0xE0A4, 0xE0A3, 0xE0A3, 0xE0A4, 0xE0A4, 0xE0A4 }, [3] = { 0xE0A4, 0xE0A3, 0xE0A4 } } do
    local heads, codes, names = items(number, row, "head"), {}, {}
    table.sort(heads, function(a, b) return a.x1 < b.x1 end)
    for i, head in ipairs(heads) do codes[i] = ("%X"):format(head.code) end
    for i, code in ipairs(wanted) do names[i] = ("%X"):format(code) end
    T.equal(table.concat(codes, " "), table.concat(names, " "), ("%s: heads under a recitation, system %d, staff %d"):format(name, number, row))
  end
end
-- several bars of the organ where the chant has one: in order, and after the recited text
for number = 13, 18 do
  local label = ("%s: bars in a row, system %d"):format(name, number)
  local count, place = number % 2 == 1 and 2 or 3, number % 2 == 1 and 1 or 2 -- place: that of the bar of the chant
  local function strokes(row) -- the thin lines of a double bar are one bar
    local out = {}
    local list = items(number, row, "bar")
    table.sort(list, function(a, b) return a.x1 < b.x1 end)
    for _, bar in ipairs(list) do
      local last = out[#out]
      if last and white(last, bar) < 0.6 then last.x2 = math.max(last.x2, bar.x2) else out[#out + 1] = { x1 = bar.x1, x2 = bar.x2 } end
    end
    return out
  end
  local chant = strokes(1)
  T.equal(#items(number, 3, "bar"), 0, label .. ": the strokes of the right hand go through both staves")
  local found = strokes(2)
  T.equal(#found, count + 1, label .. ": bars of the organ, with the last one")
  for i = 2, #found do T.check(white(found[i - 1], found[i]) >= defaults.neume_pad - tol, ("%s: bar %d is near"):format(label, i)) end
  for i = 1, count do
    local double = found[i] and found[i].x2 - found[i].x1 > 0.3
    T.equal(double, (i == place) == false, ("%s: the kind of bar %d"):format(label, i))
  end
  T.near(chant[1].x1, found[place].x1, tol, label .. ": the bar of the chant")
  if number <= 16 then
    local last
    for _, item in ipairs(items(number, 1, "text")) do if item.x1 < found[1].x1 then last = math.max(last or 0, item.x2) end end
    T.check(last and found[1].x1 - last >= defaults.recite_pad - tol, ("%s: %.2f between the text and the bars"):format(label, found[1].x1 - (last or 0)))
    local after = math.huge
    for _, item in ipairs(items(number, 1, "text")) do if item.x1 > last then after = math.min(after, item.x1) end end
    T.check(after > found[count].x2 + defaults.recite_pad - tol, label .. ": the next syllable after the bars")
  end
end
T.finish("room of an organ under free chant, " .. name)
