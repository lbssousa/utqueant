-- Measures the daggers, stars and other texts under bars of lyric-line.tex in its PDF.
-- Usage: texlua lyric-line.lua file.pdf (greextra|hidden)
local P = dofile((os.getenv("UTQUEANT_ROOT") or ".") .. "/tests/pdf.lua")
local T = dofile(P.root .. "/tests/lib.lua")
local tolerance = 0.05 -- pt
local hidden = arg[2] == "hidden"
local systems = P.systems(arg[1])
T.equal(#systems, 45, "systems")

local function text_of(g) return g.codes[1] and utf8.char(g.codes[1]) end
local function find(system, text)
  local found = {}
  for _, g in ipairs(system.text) do
    if text_of(g) == text then found[#found + 1] = g end
  end
  table.sort(found, function(a, b) return a.x < b.x end)
  return found
end
-- the texts of a system by baseline, separated by |
local function texts(system)
  local out = {}
  for i, line in ipairs(P.lines(system)) do out[i] = line.text end
  return table.concat(out, "|")
end

-- the signs of a system, from left to right, each centred on a bar, with the size
-- of the text and on the baseline of the first line of lyrics
local function check_signs(number, wanted, options)
  options = options or {}
  local system = systems[number]
  local bars = P.bars(system)
  local first = P.lines(system)[1]
  local found = {}
  for _, g in ipairs(system.text) do
    if text_of(g) == "†" or text_of(g) == "*" then found[#found + 1] = g end
  end
  table.sort(found, function(a, b) return a.x < b.x end)
  local list = {}
  for i, g in ipairs(found) do list[i] = text_of(g) end
  if not T.equal(table.concat(list), wanted, ("score %d: signs"):format(number)) then return end
  for i, g in ipairs(found) do
    local label = ("score %d, sign %d"):format(number, i)
    local bar = bars[options.bar or i]
    local x1, x2 = P.text_edges(g)
    T.near((x1 + x2) / 2, (bar.x1 + bar.x2) / 2, tolerance, label .. ": centred on its bar")
    T.near(g.y, first.y, tolerance, label .. ": on the first line")
    T.check(g.y < system.y - 2 * system.space, label .. ": below the staff")
    T.near(g.size, 10, tolerance, label .. ": size of the text")
    T.equal(g.font == "greextra", not hidden and not options.text_font, label .. ": font")
  end
  return found, system, first
end

check_signs(1, "†*†*†*†")
T.equal(texts(systems[1]), "a†a*a†a*a†a*a†", "every kind of bar")
check_signs(2, "†")
check_signs(3, "*")
check_signs(4, "*")
check_signs(5, "†")
check_signs(6, "†")
check_signs(7, "†", { text_font = true })
for number = 2, 7 do T.equal(#P.lines(systems[number]), 1, ("score %d: one line of texts"):format(number)) end

for number, text in pairs { [8] = "a†ij.a", [9] = "aOraa", [10] = "a℟a", [11] = "a℣a", [12] = "a[a]-a", [13] = "a†a", [14] = "†|*ij.|aa" } do
  local system = systems[number]
  T.equal(texts(system), text, ("score %d: texts under a bar"):format(number))
  if number < 14 then T.check(P.lines(system)[1].y < system.y - 2 * system.space, ("score %d: below the staff"):format(number)) end
  if number ~= 8 then -- the characters that are no sign, or are in a box
    for _, g in ipairs(system.text) do T.check(g.font ~= "greextra" or number == 10 or number == 11, ("score %d: the text font"):format(number)) end
  end
end
T.check(P.lines(systems[14])[1].y > systems[14].y, "a mark with a boxed dagger is above")

-- white between the signs and the lowest note, 0.7 spaces or more
do
  local found, system = check_signs(15, "†*")
  local lowest = math.huge
  for _, g in ipairs(P.symbols(system, 0xE0A4)) do
    local _, _, low = P.ink(g)
    lowest = math.min(lowest, low)
  end
  T.check(lowest < system.y - 4 * system.space, "without lyrics: there are low notes")
  if not hidden then
    for _, g in ipairs(found) do
      local _, _, _, high = P.ink(g)
      T.check((lowest - high) / system.space > 0.69, "without lyrics: white under the notes")
    end
  end
end

check_signs(16, "†")
T.equal(texts(systems[16]), "la†la|papa", "two stanzas")
T.equal(texts(systems[17]), "Dó-℣.mi-ne", "another text inside a word")

-- 0.9 spaces between the texts, on the side that needs the room
do
  local found, system = check_signs(18, "†")
  local g = found[1]
  local before, after = -math.huge, math.huge
  for _, other in ipairs(system.text) do
    if other.x + other.width < g.x + g.width / 2 and other ~= g then before = math.max(before, other.x + other.width) end
    if other.x > g.x + g.width / 2 then after = math.min(after, other.x) end
  end
  local x1, x2 = P.text_edges(g)
  T.near((x1 - before) / system.space, 0.9, 0.03, "white before the sign")
  T.check((after - x2) / system.space > 0.87, "white after the sign, where the bar in the middle leaves more")
end

do -- under the slurs, with the syllables
  local found, system = check_signs(19, "†")
  local lowest = math.huge
  for _, curve in ipairs(system.curves) do
    for _, p in ipairs(P.points(curve, 200)) do lowest = math.min(lowest, p.y) end
  end
  T.check(lowest < system.y - 4 * system.space, "there are slurs below")
  if not hidden then
    local _, _, _, high = P.ink(found[1])
    T.check((lowest - high) / system.space > 0.39, "white under the slurs")
  end
end

check_signs(20, "†")
T.equal(texts(systems[20]), "no†la|Pa-tri", "a sign in one stanza, a word across the bar in the other")

check_signs(21, "†")
check_signs(22, "†", { bar = 2 })
T.equal(texts(systems[21]) .. " " .. texts(systems[22]), "aaaa† aaaa†", "a divided bar")
for _, number in ipairs { 21, 22 } do -- not beyond the staff
  local system = systems[number]
  local found = find(system, "†")
  local _, x2 = P.text_edges(found[#found])
  T.check(x2 < system.x2 + tolerance, ("system %d: the sign passes the margin"):format(number))
end

check_signs(23, "*")
check_signs(24, "†")
T.equal(texts(systems[23]) .. " " .. texts(systems[24]), "aaaaa* †", "a system without lyrics")

-- signs on the lines of other stanzas: each on its own baseline, all with the same
-- centre, and 0.9 spaces or more from the syllables of their own line
for number, wanted in pairs {
  [25] = { "aiamplissimama", "aamplissimamia", "a", signs = { "†", "*" } },
  [26] = { "alalaa", "aGloria", "a", signs = { false, "*" } },
  [27] = { "alastrengthsa", "alalaa", "a", signs = { "*", "†", "†" } },
  [28] = { "strengths", "la", signs = { "†", "*" } },
} do
  local system = systems[number]
  local lines, bar = P.lines(system), P.bars(system)[1]
  T.equal(#lines, #wanted, ("score %d: lines"):format(number))
  for stanza, line in ipairs(lines) do
    local label = ("score %d, stanza %d"):format(number, stanza)
    T.equal((line.text:gsub("[†*]+", "")), wanted[stanza], label .. ": text")
    local sign
    for _, char in ipairs(line.chars) do
      local text = text_of(char.glyph)
      if text == "†" or text == "*" then
        T.check(not sign, label .. ": one sign")
        sign = char.glyph
      end
    end
    T.equal(sign and text_of(sign) or false, wanted.signs[stanza] or false, label .. ": sign")
    if sign then
      local x1, x2 = P.text_edges(sign)
      T.near((x1 + x2) / 2, (bar.x1 + bar.x2) / 2, tolerance, label .. ": centred on the bar")
      T.near(sign.y, line.y, tolerance, label .. ": baseline")
      for _, char in ipairs(line.chars) do
        local g = char.glyph
        if g ~= sign and text_of(g) ~= "-" then
          T.check(math.max(g.x - x2, x1 - g.x - g.width) > 0.87 * system.space, label .. ": white beside the sign")
        end
      end
    end
  end
end
do -- it stays before the note, as the versicle sign does
  local note = P.symbols(systems[29], 0xE0A0)[1]
  T.near(find(systems[29], "T")[1].x, note.x, tolerance, "a cross before a reciting note: the text starts at the note")
  if not hidden then T.check(find(systems[29], "✠")[1].x < note.x, "a cross before a reciting note") end
  local star, notes = find(systems[29], "*")[1], P.symbols(systems[29], 0xE0A4)
  T.check(star.font ~= "greextra", "a boxed star under a note: the text font")
  T.near(star.x + star.width / 2, notes[#notes].x + notes[#notes].width / 2, 2 * tolerance, "a boxed star under a note")
end
do -- a line that ends with a sign, in one stanza, and with a hyphen in the other
  local system = systems[30]
  T.equal(texts(system), "aaaaa†|aaaaa-", "a line break after a sign")
  T.equal(texts(systems[31]), "aa|aa", "the line after it")
end
-- the text moves the notes apart, and the bar stays in the middle of the white
-- between their heads, with its dots
for number = 32, 38 do
  local system = systems[number]
  local label = ("score %d: "):format(number)
  local notes, x1, x2 = P.symbols(system, 0xE0A4), math.huge, -math.huge
  for _, bar in ipairs(P.bars(system)) do x1, x2 = math.min(x1, bar.x1), math.max(x2, bar.x2) end
  for _, dot in ipairs(P.symbols(system, 0xE044)) do
    local left, right = P.ink(dot)
    x1, x2 = math.min(x1, left), math.max(x2, right)
  end
  T.equal(#notes, 4, label .. "notes")
  local before, after = x1 - notes[2].x - notes[2].width, notes[3].x - x2
  T.near(before, after, tolerance, label .. "the bar in the middle of its notes")
  T.check(before > 2.3 * system.space, label .. "the text moves the notes apart")
end
-- a bar after a reciting note: all the texts before it end 0.9 spaces or more before
-- a sign and 1.0 before the bar, which is midway to the first text or ink after it
for number = 39, 45 do
  local system = systems[number]
  local label = ("score %d: "):format(number)
  local bar = P.bars(system)[1]
  local centre, before, after = (bar.x1 + bar.x2) / 2, -math.huge, math.huge
  local function add(x1, x2)
    if (x1 + x2) / 2 < centre then before = math.max(before, x2) else after = math.min(after, x1) end
  end
  for _, g in ipairs(system.text) do
    local x1, x2 = P.text_edges(g)
    if text_of(g) == "†" or text_of(g) == "*" then
      T.near((x1 + x2) / 2, centre, tolerance, label .. "the sign follows the bar")
    else add(g.x, g.x + g.width) end
  end
  for _, code in ipairs { 0xE0A0, 0xE0A4, 0xE260 } do
    for _, g in ipairs(P.symbols(system, code)) do
      local x1, x2 = P.ink(g)
      add(x1, x2)
    end
  end
  local white = (bar.x1 - before) / system.space
  T.check(white > 0.97, label .. "the bar is after the recited text")
  if number < 44 then
    T.near(bar.x1 - before, after - bar.x2, 2 * tolerance, label .. "midway to what follows")
  elseif number == 45 then T.near(white, 1, 0.03, label .. "white at the end of a line") end
  if number == 39 then T.near(white, 1.6, 0.03, label .. "white without a sign") end
end
T.finish("lyric line " .. arg[2])
