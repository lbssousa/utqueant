-- Measures the liturgical signs in the PDF of signs.tex.
-- Usage: texlua signs.lua file.pdf file.log file.utqgeom.json (greextra|hidden)
local P = dofile((os.getenv("UTQUEANT_ROOT") or ".") .. "/tests/pdf.lua")
local T = dofile(P.root .. "/tests/lib.lua")
local json = require("utqueant.json")
local tolerance = 0.05 -- pt
local hidden = arg[4] == "hidden"
local systems = P.systems(arg[1])
T.equal(#systems, 16, "scores")

local names = { ["†"] = "Dagger", ["*"] = "StarSix", ["✠"] = "Cross" }
local function text_of(g)
  local out = {}
  for i, code in ipairs(g.codes) do out[i] = utf8.char(code) end
  local text = table.concat(out)
  return text == "\u{FFFD}" and "✠" or text -- the text font does not have the cross
end
-- the glyphs of a system that stand for a text, from left to right
local function find(system, text)
  local found = {}
  for _, g in ipairs(system.text) do
    if text_of(g) == text then found[#found + 1] = g end
  end
  table.sort(found, function(a, b) return a.x < b.x end)
  return found
end
local function middle(g)
  local left, right = P.text_edges(g)
  return (left + right) / 2
end

local bars_of = P.bars

-- 1 and 2. each sign on its bar: font, size, centre of the ink, and white of 0.6
-- between the ink and the staff or the bar
local function check_marks(number, wanted)
  local system = systems[number]
  local bars = bars_of(system)
  if not T.equal(#bars, #wanted, "bars of score " .. number) then return end
  for i, pair in ipairs(wanted) do
    for side, text in pairs { above = pair[1], below = pair[2] } do
      local label = ("score %d, bar %d, %s %s"):format(number, i, text, side)
      local bar, found = bars[i], nil
      for _, g in ipairs(find(system, text)) do
        if math.abs(middle(g) - (bar.x1 + bar.x2) / 2) < system.space and (g.y > system.y - system.space) == (side == "above") then found = g end
      end
      if text == "✠" and hidden then goto continue end -- the text font does not have it
      if not T.check(found, label .. " is missing") then goto continue end
      T.near(middle(found), (bar.x1 + bar.x2) / 2, tolerance, label .. ": centred on the bar")
      if hidden then
        T.equal(found.font, "EBGaramond-Regular", label .. ": font")
        T.near(found.size, 10, tolerance, label .. ": size of the text")
      else
        T.equal(found.name, names[text], label .. ": glyph of greextra")
        T.near(found.size, 2.5 * system.space, tolerance, label .. ": size")
        local _, _, low, high = P.ink(found)
        local half = 2 * system.space
        if side == "above" then -- all on one baseline: a cross over the highest bar
          local top = system.y + 2.8 * system.space -- that of a minima
          for _, other in ipairs(bars) do top = math.max(top, other.y2) end
          T.near((low - top) / system.space, 0.6, tolerance / system.space, label .. ": the common height")
        else
          T.near((math.min(system.y - half, bar.y1) - high) / system.space, 0.6, tolerance / system.space, label .. ": white to the staff or the bar")
        end
      end
      ::continue::
    end
  end
end
local both = { "✠", "✠" }
check_marks(1, { { "✠" }, both, both, both, both })
check_marks(2, { both, both, both, both })

-- 3. the lyric line: the size and the baseline of the text
do
  local system, bars = systems[3], bars_of(systems[3])
  local letters = find(system, "a")
  for i, text in ipairs { "†", "*", not hidden and "✠" or nil } do
    local g = find(system, text)[1]
    if T.check(g, "lyric line: " .. text) then
      T.equal(g.name, not hidden and names[text] or nil, "lyric line: glyph of " .. text)
      T.near(g.size, letters[1].size, tolerance, "lyric line: size of " .. text)
      T.near(g.y, letters[1].y, tolerance, "lyric line: baseline of " .. text)
      T.near(middle(g), (bars[i].x1 + bars[i].x2) / 2, tolerance, "lyric line: " .. text .. " centred on the bar")
    end
  end
end

-- The signs with a stroke: the letter of the text font, and the stroke that
-- crosses it. letter: that of the sign; slanted: is the font italic?
local function check_stroke(label, system, g, letter, slanted, text_font_has_it)
  if hidden and text_font_has_it then
    T.check(not g.sign, label .. ": the character of the text font")
    return
  end
  local strokes = {}
  for _, s in ipairs(system.text) do
    if s.sign and #s.codes == 0 and s.x > g.x - 0.3 * g.size and s.x < g.x + g.width and math.abs(s.y - g.y) < 0.01 then strokes[#strokes + 1] = s end
  end
  if not T.equal(#strokes, 1, label .. ": strokes") then return end
  local s = strokes[1]
  -- the middle of the stroke, at its part of the ink of the letter; in a slanted
  -- font, of the letter set upright again, halfway up
  local ink, capital, slant = P.text_font(g)
  T.equal(slant > 0, slanted, label .. ": is the font slanted")
  local shift = (letter == "V" and -1 or 1) * slant * capital / 2
  local part = ({ V = 0.39, R = 0.84, A = 0.64 })[letter]
  local wanted = g.x + (ink[1] + shift + part * (ink[3] - ink[1])) * g.size
  local from, to
  if hidden then
    T.equal(s.font, g.font, label .. ": the slash of the text font")
    T.near(s.size, g.size, tolerance, label .. ": size of the slash")
    local slash = P.text_font(s)
    from, to = s.x + slash[1] * s.size, s.x + slash[3] * s.size
  else
    T.equal(s.name, letter .. "Bar" .. (slanted and "Slant" or ""), label .. ": stroke of greextra")
    T.near(s.size, g.size * capital / 0.647, 0.01, label .. ": size of the stroke")
    from, to = P.ink(s)
  end
  T.near((from + to) / 2, wanted, 0.03, label .. ": the middle of the stroke")
end

-- The full stop after a sign is as far as after the plain letter: the places come
-- from the last line of the document, which has V. R. A. in the font of the scores.
local plain = {}
do
  local line = systems[#systems].text
  for i = 1, #line - 1 do
    local g, dot = line[i], line[i + 1]
    local letter = text_of(g)
    if letter:match("^[VRA]$") and not g.sign and text_of(dot) == "." and math.abs(g.y - dot.y) < 0.01 then
      plain[letter .. " " .. g.font] = (dot.x - g.x) / g.size
    end
  end
end
local function check_stop(label, system, g)
  local letter = ({ ["℣"] = "V", ["℟"] = "R", ["A/"] = "A" })[text_of(g)]
  local dot
  for _, other in ipairs(find(system, ".")) do
    if math.abs(other.y - g.y) < 0.01 and other.x > g.x and not dot then dot = other end
  end
  local wanted = plain[letter .. " " .. g.font]
  if T.check(dot and wanted, label .. ": a full stop and its model") then
    T.near((dot.x - g.x) / g.size, wanted, 0.003, label .. ": place of the full stop")
  end
end

-- 4. before syllables: the vowel stays on the note, the full stop after the sign
do
  local system = systems[4]
  local notes = P.symbols(system, 0xE0A4)
  local line = P.lines(system)[1]
  local text = line.text:gsub("℣", "V/"):gsub("℟", "R/")
  T.equal(text, "V/.Dó-miR/.straA/.A-veV/.EtR/o", "written forms: text")
  local wanted = { { "ó", 1 }, { "i", 2 }, { "r", 3 }, { "A", 4 }, { "e", 5 }, { "E", 6 }, { "o", 7 } }
  local from = 1
  for _, w in ipairs(wanted) do
    local found
    for i = from, #line.chars do
      if utf8.char(line.chars[i].glyph.codes[1]) == w[1] and not line.chars[i].glyph.sign then
        found, from = line.chars[i].glyph, i + 1
        break
      end
    end
    if T.check(found, "written forms: vowel " .. w[1]) then
      local note = notes[w[2]]
      T.near(middle(found), note.x + note.width / 2, tolerance, "written forms: vowel " .. w[1] .. " on its note")
    end
  end
  for text, count in pairs { ["℣"] = 2, ["℟"] = 2, ["A/"] = 1 } do
    local found = find(system, text)
    T.equal(#found, count, "written forms: signs " .. text)
    for _, g in ipairs(found) do
      check_stroke("written forms, " .. text, system, g, text == "℣" and "V" or text == "℟" and "R" or "A", false, text ~= "A/")
      -- without greextra, a character of the text font has its own width
      if g.sign and system.text[1] and not (text == "℟" and g == found[2]) then check_stop("written forms, " .. text, system, g) end
    end
  end
  T.check(find(system, "℣")[1].x > system.x1 - tolerance, "a sign before the line")
end

-- 5 and 6. a reciting text starts at the note, and a whole syllable is centred
-- on it, without the sign
do
  local system = systems[5]
  local note = P.symbols(system, 0xE0A0)[1]
  T.near(find(system, "D")[1].x, note.x, tolerance, "reciting note: the text starts at the note")
  T.check(find(system, "℣")[1].x < note.x, "reciting note: the sign is before the note")
  system = systems[6]
  note = P.symbols(system, 0xE0A4)[2]
  local last = find(system, "s")[1]
  T.near((find(system, "t")[1].x + last.x + last.width) / 2, note.x + note.width / 2, tolerance, "whole syllable: centred without the sign")
end

-- 7. a mark with a sign and a text has the size of the text
do
  local system = systems[7]
  local lines = P.lines(system)
  local all = {}
  for i, line in ipairs(lines) do all[i] = line.text:gsub("\u{FFFD}", "✠") end
  table.sort(all)
  T.equal(table.concat(all, "|"), "aaaa|℣.OraA/.|✠ij.", "marks with a text")
  check_stroke("mark V/.", system, find(system, "℣")[1], "V", false, true)
  check_stroke("mark A/.", system, find(system, "A/")[1], "A", false, false)
  if not hidden then check_stop("mark V/.", system, find(system, "℣")[1]) end
  check_stop("mark A/.", system, find(system, "A/")[1])
  T.equal(find(system, "✠")[1].name == "Cross", not hidden, "\\utqueantsign inside a mark")
  for _, g in ipairs(system.text) do
    if g.name ~= "VBar" and g.name ~= "ABar" then T.near(g.size, 10, tolerance, "marks with a text: size") end
  end
end

-- 8. a dagger, a star or a cross next to other text has the size of the text; other texts,
-- and what is in a box, do not change
do
  local all, plain = {}, 0
  for _, line in ipairs(P.lines(systems[8])) do
    for _, char in ipairs(line.chars) do
      local g = char.glyph
      local text = text_of(g)
      local name = names[text]
      if name and g.sign then
        T.equal(g.name, name, "next to other text: glyph of " .. text)
      else
        T.check(not g.sign and g.font == "EBGaramond-Regular", "a text that must not change: " .. text)
        if name then plain = plain + 1 end
      end
      T.near(g.size, 10, tolerance, "next to other text: size of " .. text)
    end
    all[#all + 1] = line.text:gsub("\u{FFFD}", "✠")
  end
  T.equal(plain, hidden and 11 or 2, "signs of the text font")
  all = table.concat(all, "|")
  for _, text in ipairs { "A/B", "a✠b", "V/x", "(V/.)", "TR/.x", "n✠", "V/", "oR/", "a*", "*ij.", "†f", "a†b", "m✠e✠", "x*", "x✠" } do
    T.check(all:find(text, 1, true), "the text " .. text .. " in " .. all)
  end
  local note = P.symbols(systems[8], 0xE0A4)[7] -- the star does not count for the vowel
  local vowel = find(systems[8], "a")
  for _, g in ipairs(vowel) do -- the one on the seventh note
    if math.abs(g.x - note.x) < math.abs(vowel[1].x - note.x) then vowel[1] = g end
  end
  vowel = vowel[1]
  T.near(vowel.x + vowel.width / 2, note.x + note.width / 2, tolerance, "a syllable with a star")
end

-- 9. colours and fonts inside the text
do
  local system = systems[9]
  T.equal(#find(system, "†"), 2, "daggers with a colour and in bold")
  if not hidden then
    T.near(find(system, "✠")[1].size, 11.25 * system.space / 4.5 * 1.44, tolerance, "a larger cross")
    for _, g in ipairs(find(system, "†")) do T.equal(g.name, "Dagger", "a dagger with a colour or in bold") end
  end
  check_stroke("with a colour", system, find(system, "℣")[1], "V", false, true)
  check_stroke("in italics", system, find(system, "℟")[1], "R", true, true)
end

-- 10. another font for the lyrics, smaller, which has none of the signs
do
  local system = systems[10]
  if not hidden then T.near(find(system, "✠")[1].size, 2.5 * system.space, tolerance, "a sign above does not follow the lyrics") end
  check_stroke("Latin Modern", system, find(system, "℣")[1], "V", false, false)
  check_stroke("Latin Modern, italics", system, find(system, "A/")[1], "A", true, false)
  check_stroke("Latin Modern, bold", system, find(system, "℟")[1], "R", false, false)
end

-- 11 and 12. a phrasing slur below the sign, and places chosen by the user
if not hidden then
  local system = systems[11]
  local g = find(system, "✠")[1]
  local x1, x2, low = P.ink(g)
  local highest = -math.huge
  for _, curve in ipairs(system.curves) do
    for _, p in ipairs(P.points(curve, 400)) do
      if p.x > x1 and p.x < x2 then highest = math.max(highest, p.y) end
    end
  end
  T.check(highest > system.y + 2.9 * system.space, "the slur passes over the bar")
  T.near((low - highest) / system.space, 0.6, 0.05, "white between the slur and the sign")
  system = systems[12]
  T.near((find(system, "✠")[1].y - system.y) / system.space, 5, tolerance / system.space, "place=pitch(5)")
  _, _, low = P.ink(find(system, "✠")[2])
  T.near((low - system.y) / system.space, 2.1, tolerance / system.space, "place=bar-tip")
end

-- 13. sign-font=text
do
  local system = systems[13]
  for _, g in ipairs(system.text) do T.check(g.font ~= "greextra", "sign-font=text: " .. text_of(g)) end
  T.equal(#find(system, "†"), 1, "sign-font=text: the dagger")
end

-- 14. brackets around a sign say that it is the centre, and are not printed
do
  local system = systems[14]
  local notes = P.symbols(system, 0xE0A4)
  T.equal(P.lines(system)[1].text, "℣℟.EtRa", "brackets: text")
  for i, text in ipairs { "℣", "℟" } do
    local g = find(system, text)[1]
    T.near(g.x + g.width / 2, notes[i].x + notes[i].width / 2, tolerance, "brackets: " .. text .. " on its note")
  end
end

-- 15. a shift given by the user: half of 1 em, because the text is centred
if not hidden then
  local system, bars = systems[15], bars_of(systems[15])
  for i, g in ipairs(find(system, "✠")) do
    T.equal(g.name, "Cross", "shifted cross " .. i)
    T.near(middle(g) - (bars[i].x1 + bars[i].x2) / 2, 5, tolerance, "shift of the cross " .. i)
  end
  T.equal(#find(system, "✠"), 3, "shifted crosses")
end

-- 16. the colour that the font has of its own, in the letter and in the stroke
for _, g in ipairs(systems[16].text) do
  if g.y > systems[16].y - 9 * systems[16].space then
    T.equal(g.colour, "1 0 0", "colour of the font: " .. text_of(g) .. " " .. (g.name or ""))
  end
end

-- outside a score, the last lines of the document
do
  local system = systems[16]
  local all = {}
  for _, line in ipairs(P.lines(system)) do
    all[#all + 1] = line.text
    if line.text:find("^C") then
      local red = {}
      for _, g in ipairs(system.text) do
        if g.colour == "1 0 0" and math.abs(g.y - line.chars[1].glyph.y) < 0.01 then red[#red + 1] = g end
      end
      T.equal(#red, hidden and 3 or 4, "\\utqueantsign in a coloured font: letter, stroke, full stop and dagger")
    end
    if line.text:find("^[TM]") then
      for _, char in ipairs(line.chars) do
        local g = char.glyph
        local letter = ({ ["℣"] = "V", ["℟"] = "R", ["A/"] = "A" })[text_of(g)]
        if letter and g.sign and char.index == 1 then
          local label = "\\utqueantsign, " .. letter .. " in " .. g.font
          check_stroke(label, system, g, letter, g.font:find("Italic") ~= nil, letter ~= "A" and g.font:find("EB") ~= nil)
          if g.font:find("EB") then check_stop(label, system, g) end
        end
      end
    end
  end
  all = table.concat(all, "|")
  T.check(all:find("Text:℣.℟.A/.†*", 1, true), "\\utqueantsign outside a score: " .. all)
  if not hidden then
    for text, name in pairs(names) do
      local found = find(system, text)
      local g = found[#found]
      T.equal(g.name, name, "\\utqueantsign: glyph of " .. text)
      T.near(g.size, 10, tolerance, "\\utqueantsign: size of " .. text)
    end
  end
end

-- one message for the whole document, and only without the font
local log, count = T.read(arg[2]):gsub("\n", ""), 0
for _ in log:gmatch("the font greextra was not found") do count = count + 1 end
T.equal(count, hidden and 1 or 0, "messages about the font")
T.check(not log:find("Error", 1, true), "no error in the log")

-- the report names the font of each sign
local report = json.decode(T.read(arg[3])).scores
local function fonts_of(score)
  local out = {}
  for _, object in ipairs(report[score].systems[1].objects) do
    if object.sign_font then out[#out + 1] = object.text .. " " .. object.sign_font end
  end
  return table.concat(out, ", ")
end
local font = hidden and "text" or "greextra"
T.equal(fonts_of(3), ("† %s, * %s, ✠ %s"):format(font, font, font), "report: signs on the lyric line")
T.equal(fonts_of(7), ("℣.Ora %s, ✠ij. greextra, A/. %s"):format(font, font):gsub("✠ij. greextra", "✠ij. " .. font), nil, "report: signs with a text")
T.equal(fonts_of(8), (("a✠b @, n✠ @, a* @, *ij. @, †f @, a†b @, *ij. @, m✠ @, e✠ @"):gsub("@", font)), "report: signs next to other text")
T.equal(fonts_of(13), "† text, * text, ℣.Et text, A/.Et text", "report: sign-font=text")
T.finish("signs " .. arg[4])
