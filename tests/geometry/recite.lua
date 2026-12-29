-- Measures long recitations and the sign of the reciting note in the PDF of recite.tex,
-- without the package's own report. Usage: texlua recite.lua file.pdf font
local P = dofile((os.getenv("UTQUEANT_ROOT") or ".") .. "/tests/pdf.lua")
local T = dofile(P.root .. "/tests/lib.lua")
local json = require("utqueant.json")
local tolerance = 0.05 -- pt
local systems = P.systems(arg[1])
local at = 0
local function following(label)
  at = at + 1
  return T.check(systems[at], ("%d, %s: missing"):format(at, label)) and systems[at]
end

-- the thickness and the extension of the ledger lines of this font
local defaults
do
  kpse.set_program_name("luatex")
  for _, file in ipairs { arg[2] .. ".json", arg[2]:lower() .. "_metadata.json" } do
    local path = kpse.find_file(file, "tex")
    if path then defaults = json.decode(T.read(path)).engravingDefaults end
  end
end

-- The heads of a system from left to right, a wide breve among them: { name, x1, x2, y1, y2 }
local function heads(system)
  local found = {}
  for _, g in ipairs(P.symbols(system, 0xE0A0, 0xE0A1, 0xE0A4)) do
    local x1, x2, y1, y2 = P.ink(g)
    found[#found + 1] = { name = P.signs[g.codes[1]], x1 = x1, x2 = x2, y1 = y1, y2 = y2, y = g.y }
  end
  for _, p in ipairs(system.polygons) do
    if T.check(p.hole and #p.corners == 12 and #p.hole.corners == 4, "a wide breve has a hole") then
      found[#found + 1] = { name = "wide", x1 = p.x1, x2 = p.x2, y1 = p.y1, y2 = p.y2, y = (p.hole.y1 + p.hole.y2) / 2, shape = p }
    end
  end
  table.sort(found, function(a, b) return a.x1 < b.x1 end)
  return found
end
local function names(system)
  local out, short = {}, { noteheadDoubleWhole = "round", noteheadDoubleWholeSquare = "square", noteheadBlack = "note", wide = "wide" }
  for i, head in ipairs(heads(system)) do out[i] = short[head.name] end
  return table.concat(out, " ")
end
-- the texts of a line of lyrics that begin or end near a place
local function edges(line)
  return P.text_edges(line.glyphs[1]), select(2, P.text_edges(line.glyphs[#line.glyphs]))
end

-- 1. The letters of the text on several lines are those of the text on one, at the same
-- distances, with their fonts and colours
for _, renderer in ipairs { "luaotfload", "HarfBuzz" } do
  local whole = P.lines(following(renderer .. ", one line"))[1].glyphs
  local k = 0
  for number = 1, 2 do
    local system = following(renderer .. ", line " .. number)
    local glyphs = P.lines(system)[1].glyphs
    local count = number == 1 and #glyphs or #glyphs - 1 -- without the syllable of the last note
    local shift = glyphs[1].x - whole[k + 1].x
    for i = 1, count do
      local a, b = glyphs[i], whole[k + i]
      if not T.check(b, renderer .. ": more letters than in one line") then break end
      T.check(a.font == b.font and a.glyph == b.glyph and a.colour == b.colour and a.size == b.size, ("%s: letter %d of line %d"):format(renderer, i, number))
      T.near(a.x - b.x, shift, 0.01, ("%s: place of the letter %d of line %d"):format(renderer, i, number))
    end
    k = k + count
    local head = heads(system)[1]
    if number == 2 then T.near(glyphs[1].x, head.x1, tolerance, renderer .. ": the text begins at the left edge of the repeated note") end
    T.equal(heads(system)[1].name, "noteheadDoubleWhole", renderer .. ": the note of line " .. number)
    -- the red words are on both lines, and the others are black
    local red, black = 0, 0
    for i = 1, count do if glyphs[i].colour == "1 0 0" then red = red + 1 else black = black + 1 end end
    T.check(red > 0 and black > 3, ("%s, line %d: %d red letters and %d others"):format(renderer, number, red, black))
    T.check(#glyphs == count or glyphs[#glyphs].colour ~= "1 0 0", renderer .. ": the colour ends with its words")
  end
  T.equal(k, #whole - 1, renderer .. ": letters")
end
for i, system in ipairs(systems) do
  for _, g in ipairs(system.music) do T.check(g.colour ~= "1 0 0", "a red note in the system " .. i) end
end

-- 2. where a text can be divided: the letters of the first line. The text begins at the note.
for _, case in ipairs {
  { "a space", 5 }, { "a ~", 3 }, { "a box", 3 }, { "literals of TeX", 3 }, { "literals of Lua", 3 }, { "a formula", 3 },
  { "right to left", 3 }, { "spaces after a break", 5 },
} do
  local letters, line, ended = 0, 0, false
  repeat
    line = line + 1
    local system = following(("%s, line %d"):format(case[1], line))
    if not system then break end
    local glyphs, count = P.lines(system)[1].glyphs, 0
    for _, g in ipairs(glyphs) do if g.codes[1] == 0x6D then count = count + 1 end end
    if line == 1 then T.equal(count, case[2], case[1] .. ": letters on the first line") end
    if count > 0 then T.near((P.text_edges(glyphs[1])), heads(system)[1].x1, tolerance, case[1] .. ": the text begins at the note") end
    letters, ended = letters + count, glyphs[#glyphs].codes[1] == 0x61
  until ended
  T.equal(letters, 8, case[1] .. ": all letters")
end

T.equal(names(following("a sign, line 1")), "note note", "a sign that opens the text does not stay behind")
T.check(P.lines(following("a sign, line 2"))[1].text:find("^℣.mmmm"), "the sign is on the line of its text")

-- 3. The three signs, on one line and on two. The bar stands midway between the end of the
-- text on its line and the next syllable.
local function between(system, label)
  local bar, line = P.bars(system)[1], P.lines(system)[1]
  local before, after
  for _, g in ipairs(line.glyphs) do
    local x1, x2 = P.text_edges(g)
    if g.codes[1] == 0x6D then before = math.max(before or 0, x2) end
    if g.codes[1] == 0x61 and x1 > bar.x1 then after = math.min(after or 1e9, x1) end
  end
  for _, head in ipairs(heads(system)) do if head.x1 > bar.x1 then after = math.min(after, head.x1) end end
  T.near(bar.x1 - before, after - bar.x2, 2 * tolerance, label .. ": the bar in the middle")
  T.check(bar.x1 - before >= system.space - tolerance, label .. ": the bar beside the text")
end
for _, name in ipairs { "round", "square", "wide" } do
  local system = following(name)
  T.equal(names(system), "note " .. name .. " note", name .. ": one line")
  between(system, name .. ", one line")
  system = following(name .. ", line 1")
  T.equal(names(system), "note " .. name, name .. ": line 1")
  local lines, head = P.lines(system), heads(system)[2]
  T.equal(#lines, 2, name .. ": both stanzas on line 1")
  for i, line in ipairs(lines) do
    local left = P.text_edges(line.glyphs[2])
    T.near(left, head.x1, tolerance, ("%s: stanza %d begins at the note"):format(name, i))
  end
  local _, longest = edges(lines[1])
  if name == "wide" then
    T.near(head.x2, longest, tolerance, "wide: as wide as the longest text of line 1")
    T.near(system.x2 - head.x2, system.space, tolerance, "wide: 1.0 up to the end of the staff")
  else
    T.near(longest, system.x2, tolerance, name .. ": the text goes to the margin")
  end
  system = following(name .. ", line 2")
  T.equal(names(system), name .. " note", name .. ": line 2")
  between(system, name .. ", line 2")
  lines, head = P.lines(system), heads(system)[1]
  T.near(edges(lines[1]), head.x1, tolerance, name .. ": the text goes on at the repeated note")
  T.equal(#lines[2].glyphs, 1, name .. ": the text that has ended leaves its place empty")
  if name == "wide" then
    local right = 0
    for _, g in ipairs(lines[1].glyphs) do if g.codes[1] == 0x6D then right = math.max(right, select(2, P.text_edges(g))) end end
    T.near(head.x2, right, tolerance, "wide: as wide as its own text on line 2")
  end
end

-- 4. The figure and its ledger lines
local function figure(label, position, width, before)
  local system = following(label)
  local space, thickness, extension = system.space, defaults.legerLineThickness, defaults.legerLineExtension
  local head = heads(system)[before and 2 or 1]
  if not T.equal(head.name, "wide", label .. ": the figure") then return system end
  local right, left = 0, 1e9
  for _, g in ipairs(P.lines(system)[1].glyphs) do
    if g.codes[1] == 0x6D or not width then
      local x1, x2 = P.text_edges(g)
      if width or x1 > head.x1 - space and x2 < head.x2 + space then left, right = math.min(left, x1), math.max(right, x2) end
    end
  end
  T.near(head.x1, left, tolerance, label .. ": left edge")
  local shape, hole = head.shape, head.shape.hole
  if width then T.near(head.x2, right, tolerance, label .. ": right edge")
  else -- no narrower than the breve of the font, whose edges come from the font file
    local ink = select(2, P.font_ink(arg[2], 0xE0A1))
    T.near(head.x2 - head.x1, (ink[3] - ink[1]) * 4 * space, tolerance, label .. ": the least width")
    T.check(head.x2 - head.x1 > right - left + space / 4, label .. ": wider than its text")
  end
  T.near(head.y, system.y + position * space, tolerance, label .. ": height")
  T.near(hole.x1 - shape.x1, 0.13 * space, 0.01, label .. ": left stroke")
  T.near(shape.x2 - hole.x2, 0.13 * space, 0.01, label .. ": right stroke")
  T.near(hole.y2 - hole.y1, (1 - 2 * 0.18) * space, 0.01, label .. ": between the long strokes")
  local notches = {}
  for _, corner in ipairs(shape.corners) do notches[("%.2f"):format((corner[2] - head.y) / space)] = true end
  T.check(notches["0.50"] and notches["-0.50"], label .. ": the long strokes end at 0.5")
  local ledgers = {}
  for _, r in ipairs(system.rules) do
    if r.x2 - r.x1 > 2 * (r.y2 - r.y1) and r.x1 < head.x2 and r.x2 > head.x1 then ledgers[#ledgers + 1] = r end
  end
  table.sort(ledgers, function(a, b) return math.abs(a.y1 - system.y) < math.abs(b.y1 - system.y) end)
  T.equal(#ledgers, math.max(0, math.floor(math.abs(position)) - 2), label .. ": ledger lines")
  for i, r in ipairs(ledgers) do
    T.near(r.x1, head.x1 - extension * space, tolerance, label .. ": start of a ledger line")
    T.near(r.x2, head.x2 + extension * space, tolerance, label .. ": end of a ledger line")
    T.near((r.y1 + r.y2) / 2, system.y + (position > 0 and 1 or -1) * (2 + i) * space, tolerance, label .. ": height of a ledger line")
    T.near(r.y2 - r.y1, thickness * space, 0.02, label .. ": thickness of a ledger line")
  end
  local top = edges(P.lines(system)[1]) and P.lines(system)[1].y
  T.check(top < math.min(shape.y1, system.y - 2 * space), label .. ": the lyrics are below")
  return system
end
figure("in a space", -0.5, true, true)
figure("on a line", 0, true, true)
figure("on a ledger line below", -3, true, true)
figure("on the second ledger line below", -4, true, true)
figure("under the second ledger line, on the third", -5, true, true)
figure("on a ledger line above", 3, true, true)
figure("on the second ledger line above", 4, true, true)
figure("in the space over it", 5.5, true, true)
figure("a short text", -0.5, false, true)
figure("two lines, 1", -4, true)
figure("two lines, 2", -4, true)

-- 5. The white after the figure
local function after(label, close)
  local function first_ink(system)
    local x = heads(system)[2].x1
    for _, g in ipairs(P.symbols(system, 0xE260)) do x = math.min(x, (P.ink(g))) end
    return x - heads(system)[1].x1, x - heads(system)[1].x2, heads(system)[1]
  end
  local breve, wide = following(label .. ", breve"), following(label .. ", breve-wide")
  local place, _, head = first_ink(breve)
  T.equal(head.name, "noteheadDoubleWholeSquare", label .. ": breve")
  local moved, white = first_ink(wide)
  if close then
    T.near(white, wide.space, tolerance, label .. ": the least white")
    T.check(moved > place + tolerance, label .. ": the note moves away from the figure")
  else
    T.check(white > wide.space, label .. ": more than the least white")
    T.near(moved, place, tolerance, label .. ": the note stays")
  end
  T.near(heads(wide)[1].x1, head.x1, tolerance, label .. ": the figure begins where the breve does")
end
after("a narrow syllable", true)
after("a wide syllable")
after("an accidental", true)

-- 6. The mark over the bar, beside the breve and above the wide figure
do
  local breve, wide = following("a mark beside a breve"), following("a mark above a wide breve")
  local function bottom(system) return P.lines(system)[1].y - system.y end
  local head = heads(wide)[1]
  local mark = P.lines(wide)[1].glyphs[1]
  T.check(mark.x < head.x2, "the mark is over the figure")
  T.check(bottom(wide) > head.y2 - wide.y + 0.5 * wide.space, "the mark clears the figure")
  T.check(bottom(wide) > bottom(breve) + wide.space, "the mark is higher than beside a breve")
end

-- 7. The phrasing slur
do
  local system = following("a phrasing slur")
  local head, curve = heads(system)[1], system.curves[1]
  if T.check(curve, "a phrasing slur over a wide figure") then
    T.near((curve.outer[1] + curve.inner[1]) / 2, (head.x1 + head.x2) / 2, tolerance, "it begins in the middle of the figure")
    T.check(math.max(curve.outer[2], curve.inner[2]) < head.y1, "it begins below the figure")
  end
end

-- 8. Words with divisions: the edges of the text of each line, and the figure over it
for _, renderer in ipairs { "luaotfload", "HarfBuzz" } do
  for _, wide in ipairs { false, true } do
    local name = renderer .. (wide and ", wide" or ", round")
    -- the glyphs of the recited text: without the syllables of the other notes
    local function words(system, first, last)
      local glyphs = P.lines(system)[1].glyphs
      return table.move(glyphs, first and 2 or 1, last and #glyphs - 1 or #glyphs, 1, {})
    end
    local system = following(name .. ", divisions, one line")
    local whole, k, number, ended = words(system, true, true), 0, 0, false
    repeat
      number = number + 1
      local label = ("%s, divisions, line %d"):format(name, number)
      system = following(label)
      if not system then break end
      local notes, middle = heads(system), nil
      ended = notes[#notes].name == "noteheadBlack"
      local glyphs = words(system, number == 1, ended)
      local head, left = notes[number == 1 and 2 or 1], P.text_edges(glyphs[1])
      local right = select(2, P.text_edges(glyphs[#glyphs]))
      for i, g in ipairs(glyphs) do
        middle = whole[k + i]
        if T.check(middle and middle.glyph == g.glyph, label .. ": letters") then
          T.near(g.x - glyphs[1].x, middle.x - whole[k + 1].x, 0.01, label .. ": distances between letters")
        end
      end
      k = k + #glyphs
      T.near(left, head.x1, tolerance, label .. ": left edge")
      T.check(right <= system.x2 + tolerance, label .. ": the text passes the margin")
      if number == 1 then T.near(right, system.x2 - (wide and system.space or 0), tolerance, label .. ": the text goes to the margin") end
      if wide then
        T.near(head.x2, right, tolerance, label .. ": the figure is as wide as its text")
        local ledgers = 0
        for _, r in ipairs(system.rules) do
          if math.abs((r.y1 + r.y2) / 2 - system.y + 3 * system.space) < tolerance then
            ledgers = ledgers + 1
            T.near(r.x1, left - defaults.legerLineExtension * system.space, tolerance, label .. ": start of the ledger line")
            T.near(r.x2, right + defaults.legerLineExtension * system.space, tolerance, label .. ": end of the ledger line")
          end
        end
        T.equal(ledgers, 1, label .. ": ledger lines")
      end
      if ended then
        local x = P.text_edges(P.lines(system)[1].glyphs[#glyphs + 1])
        T.check(x - right < 5 * system.space, label .. ": no false white before the next syllable")
      end
    until ended
    T.check(number > 2, name .. ": lines")
    T.equal(k, #whole, name .. ": all letters")
  end
end

-- 9. Repeated accidental on every line of a multi-line recitation, and courtesy signs only
-- after the whole text
do
  local lines_of = {}
  while true do
    local system = following("accidental and courtesy, line " .. (#lines_of + 1))
    if not system then break end
    lines_of[#lines_of + 1] = system
    if #P.symbols(system, 0xE062) > 0 then break end
  end
  local last = #lines_of - 1
  T.check(last >= 2, "accidental and courtesy: recitation on at least two lines")
  for i = 1, last do
    local system = lines_of[i]
    local head = heads(system)[1]
    local flats = P.symbols(system, 0xE260)
    T.equal(head.name, "noteheadDoubleWhole", "accidental and courtesy: reciting note on line " .. i)
    T.equal(#flats, 1, "accidental and courtesy: flat repeated on line " .. i)
    if flats[1] then
      local _, acc_right = P.ink(flats[1])
      T.check(acc_right < head.x1 and head.x1 - acc_right < system.space, "accidental and courtesy: flat beside the note on line " .. i)
    end
    local left = P.text_edges(P.lines(system)[1].glyphs[1])
    T.near(left, head.x1, tolerance, "accidental and courtesy: text starts at the head on line " .. i)
    local clefs, sharps = P.symbols(system, 0xE07C), P.symbols(system, 0xE262)
    if i < last then
      T.equal(#clefs, 0, "accidental and courtesy: no courtesy clef on line " .. i)
      T.equal(#sharps, 0, "accidental and courtesy: no courtesy key on line " .. i)
    else
      T.equal(#clefs, 1, "accidental and courtesy: courtesy clef on the last line of the text")
      T.equal(#sharps, 1, "accidental and courtesy: courtesy key on the last line of the text")
      if clefs[1] and sharps[1] then
        T.check(clefs[1].x > head.x2 and sharps[1].x > clefs[1].x, "accidental and courtesy: courtesy signs at the end of the line")
      end
    end
  end
  local after = lines_of[#lines_of]
  T.equal(names(after), "note", "accidental and courtesy: note after the break")
  T.equal(#P.symbols(after, 0xE062), 1, "accidental and courtesy: new bass clef on the next line")
  T.equal(#P.symbols(after, 0xE262), 1, "accidental and courtesy: new key signature on the next line")
  T.equal(#P.symbols(after, 0xE07C), 0, "accidental and courtesy: no courtesy clef on the next line")
end

-- 10. A shorter stanza whose last word ends with a hyphen waits across empty intermediate
-- lines so that it stays on the line of the next note
do
  local lines_of = {}
  while true do
    local system = following("hyphenated shorter stanza, line " .. (#lines_of + 1))
    if not system then break end
    lines_of[#lines_of + 1] = system
    local found = heads(system)
    if found[#found].name == "noteheadBlack" then break end
  end
  T.check(#lines_of >= 3, "hyphenated shorter stanza: at least three lines")
  local first_lines = P.lines(lines_of[1])
  T.equal(#first_lines, 2, "hyphenated shorter stanza: both stanzas on line 1")
  T.equal(first_lines[1].text, "sepa", "hyphenated shorter stanza: first word without hyphen on line 1")
  for i = 2, #lines_of - 1 do
    local mid = P.lines(lines_of[i])
    T.equal(#mid, 1, "hyphenated shorter stanza: stanza 1 is empty on line " .. i)
    T.check(mid[1].text:match("^m+$"), "hyphenated shorter stanza: only stanza 2 on line " .. i)
  end
  local last_lines = P.lines(lines_of[#lines_of])
  T.equal(#last_lines, 2, "hyphenated shorter stanza: both stanzas on the last line")
  T.equal(last_lines[1].text, "rán-tes.", "hyphenated shorter stanza: hyphenated last word stays with the next note")
  T.check(last_lines[2].text:match("^m+a$"), "hyphenated shorter stanza: stanza 2 finishes on the last line")
end

T.equal(#systems, at, "systems")

T.finish("recite " .. (arg[2] or ""))
