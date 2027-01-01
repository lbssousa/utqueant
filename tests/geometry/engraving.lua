-- Measures notes, accidentals, ledger lines, lyrics and marks in the PDF of
-- engraving.tex, without the package's own report.
local P = dofile((os.getenv("UTQUEANT_ROOT") or ".") .. "/tests/pdf.lua")
local T = dofile(P.root .. "/tests/lib.lua")
local tolerance = 0.05 -- pt
local systems = P.systems(arg[1])
local head, double_whole, clef = 0xE0A4, 0xE0A0, 0xE050
local flat, sharp, double_sharp, double_flat = 0xE260, 0xE262, 0xE263, 0xE264

local function middle(g)
  local left, right = P.text_edges(g)
  return (left + right) / 2
end
local function heads(system) return P.symbols(system, head, double_whole) end

-- positions in staff spaces from the centre line; signs[i] = accidental of note i;
-- beside[i]: a ledger line of the note is at the height of that accidental
local function check_notes(name, system, positions, signs, beside)
  local found, ledgers = heads(system), {}
  signs = signs or {}
  for _, r in ipairs(system.rules) do
    if r.x2 - r.x1 > r.y2 - r.y1 and not P.is_extender(system, r) then ledgers[#ledgers + 1] = r end
  end
  local wanted, accidentals = 0, P.symbols(system, flat, sharp, double_sharp, double_flat)
  local next_sign = 1
  if not T.equal(#found, #positions, name .. ": notes") then return found end
  for i, note in ipairs(found) do
    local label = ("%s, note %d"):format(name, i)
    T.near(note.y - system.y, positions[i] * system.space, tolerance, label .. ": height")
    local lines = {}
    local step = positions[i] > 0 and 1 or -1
    for y = 3 * step, positions[i], step do lines[#lines + 1] = y end
    for _, y in ipairs(lines) do
      wanted = wanted + 1
      local match
      for _, r in ipairs(ledgers) do
        if math.abs((r.x1 + r.x2) / 2 - middle(note)) <= tolerance
          and math.abs((r.y1 + r.y2) / 2 - system.y - y * system.space) <= tolerance then match = r end
      end
      if T.check(match, ("%s: no ledger line at %d"):format(label, y)) then
        T.check(match.x2 - match.x1 > note.width + 0.4 * system.space, label .. ": the ledger line is wider than the head")
      end
    end
    if signs[i] then
      local sign = accidentals[next_sign]
      next_sign = next_sign + 1
      if T.check(sign, label .. ": no accidental") then
        T.equal(sign.codes[1], signs[i], label .. ": accidental")
        T.near(sign.y, note.y, tolerance, label .. ": height of the accidental")
        local gap = (note.x - sign.x - sign.width) / system.space
        -- 0.2 from the head, and 0.1 from a ledger line at its height, which is 0.4 long
        local wanted = beside and beside[i] and 0.5 or 0.2
        T.near(gap, wanted, tolerance, ("%s: spaces between the accidental and the head"):format(label))
      end
    end
  end
  T.equal(#ledgers, wanted, name .. ": ledger lines")
  T.equal(#accidentals, next_sign - 1, name .. ": accidentals")
  return found
end

-- Edges of one character. Inside a ligature, the font's own widths of the
-- characters before and after it are discounted.
local function edges(line, index)
  local char = line.chars[index]
  local left, right = P.text_edges(char.glyph)
  local function width(code)
    for _, c in ipairs(line.chars) do
      if c.count == 1 and c.glyph.codes[1] == code then return c.glyph.width end
    end
    error("the line has no separate glyph for the character " .. utf8.char(code))
  end
  for i = 1, char.index - 1 do left = left + width(char.glyph.codes[i]) end
  for i = char.index + 1, char.count do right = right - width(char.glyph.codes[i]) end
  return left, right
end

-- pieces, in order: "-" is an automatic hyphen; { text, x, first, last } has
-- the characters first..last centred on x (all of them by default), and
-- { text, x, start = true } begins at x
local function check_line(name, line, pieces)
  local text = {}
  for i, piece in ipairs(pieces) do text[i] = piece == "-" and piece or piece[1] end
  if not T.check(line, name .. ": the line of text is missing") then return end
  if not T.equal(line.text, table.concat(text), name .. ": text") then return end
  local index = 1
  for _, piece in ipairs(pieces) do
    if piece == "-" then
      local left, right = edges(line, index)
      local _, before = edges(line, index - 1)
      local after = edges(line, index + 1)
      T.near((left + right) / 2, (before + after) / 2, tolerance, name .. ": a hyphen halfway between its neighbours")
      T.check(left >= before and right <= after, name .. ": a hyphen touches its neighbours")
      index = index + 1
    else
      local length = utf8.len(piece[1])
      local left = edges(line, index + (piece[3] or 1) - 1)
      local _, right = edges(line, index + (piece[4] or piece[3] or length) - 1)
      T.near(piece.start and left or (left + right) / 2, piece[2], tolerance, name .. ": place of '" .. piece[1] .. "'")
      index = index + length
    end
  end
end

-- Lines of text below the staff, or above it, from top to bottom.
local function lines(system, above)
  local found = {}
  for _, line in ipairs(P.lines(system)) do
    if (line.y > system.y) == (above or false) then found[#found + 1] = line end
  end
  return found
end

-- The ink of symbols, in staff spaces, from Bravura's metadata.
local ink = { [flat] = { -0.7, 1.75 }, [clef] = { -2.6, 4.35 }, [head] = { -0.45, 0.45 } }

-- No text touches another text or a symbol. The height of a text is taken as
-- that of a small letter, so this never fails by excess.
local function check_collisions(name, system)
  local boxes = {}
  for _, g in ipairs(system.text) do
    boxes[#boxes + 1] = { x1 = g.x, x2 = g.x + g.width, y1 = g.y, y2 = g.y + 0.4 * g.size, text = true }
  end
  for _, g in ipairs(system.music) do
    local range = ink[g.codes[1]]
    if range then
      boxes[#boxes + 1] = { x1 = g.x, x2 = g.x + g.width, y1 = g.y + range[1] * system.space, y2 = g.y + range[2] * system.space }
    end
  end
  local touching = 0
  for i, a in ipairs(boxes) do
    for j = 1, i - 1 do
      local b = boxes[j]
      local kern = a.text and b.text and a.y1 == b.y1 and 2 or 0.5 -- as between V and e
      if (a.text or b.text) and math.min(a.x2, b.x2) - math.max(a.x1, b.x1) > kern
        and math.min(a.y2, b.y2) - math.max(a.y1, b.y1) > tolerance then touching = touching + 1 end
    end
  end
  T.equal(touching, 0, name .. ": texts and symbols that touch")
end

local function bar_centres(system)
  local centres = {}
  for i, s in ipairs(P.strokes(system)) do centres[i] = (s.x1 + s.x2) / 2 end
  return centres
end

T.check(#systems >= 11, "systems: " .. #systems)

local s = systems[1]
local n = check_notes("vowels", s, { -1, -0.5, 0, -0.5, 0.5, -1, -0.5, -1, -1, -0.5, -1 })
check_line("vowels", lines(s)[1], {
  { "Glo", middle(n[1]), 3 }, "-", { "ri", middle(n[2]), 2 }, "-", { "a", middle(n[4]) },
  { "fun", middle(n[5]), 2 }, { "fi", middle(n[6]), 2 }, { "quam", middle(n[7]), 3 }, { "stra", middle(n[8]), 3 },
  { "Ps-al", middle(n[9]), 4 }, { "officia", middle(n[10]), 6 }, { "fi", middle(n[11]), 2 },
})

s = systems[2]
n = check_notes("whole syllables", s, { -1, -0.5 })
check_line("whole syllables", lines(s)[1], { { "Sanc", middle(n[1]) }, "-", { "tus", middle(n[2]) } })

check_notes("ledger lines", systems[3], { -3, -3.5, -3.5, -5, -1.5, 3.5, 4, 5, 7.5, 0, -1 },
  { [3] = flat, [5] = sharp, [6] = flat, [7] = sharp, [10] = double_flat, [11] = double_sharp }, { [3] = true, [6] = true, [7] = true })

s = systems[4]
n = check_notes("stanzas", s, { -1, -0.5, 0, -2 })
local stanzas = lines(s)
T.equal(#stanzas, 3, "stanzas: one baseline each")
check_line("stanza 1", stanzas[1], { { "Glo", middle(n[1]), 3 }, "-", { "ry", middle(n[4]), 2 } })
check_line("stanza 2", stanzas[2], { { "Pa", middle(n[1]), 2 }, "-", { "tri", middle(n[2]), 3 }, "-", { "que", middle(n[4]), 3 } })
check_line("stanza 3", stanzas[3], { { "et", middle(n[1]), 1 }, { "Fi", middle(n[3]), 2 }, "-", { "li", middle(n[4]), 2 } })

s = systems[5]
n = check_notes("reciting note", s, { -1.5, -0.5, -1 })
T.equal(n[2].codes[1], double_whole, "the reciting note is a double whole note")
check_line("reciting note", lines(s)[1],
  { { "Di", middle(n[1]), 2 }, "-", { "xitDominus", n[2].x, start = true }, { "me", middle(n[3]), 2 } })

s = systems[6]
n = check_notes("last bar", s, { -1, -0.5, -1 })
local strokes = P.strokes(s)
T.equal(#strokes, 2, "last bar: strokes")
T.near(s.x2 - s.x1, 45 * 72.27 / 25.4, tolerance, "last bar: the line is justified")
T.near(strokes[#strokes].x2, s.x2, tolerance, "last bar: it ends at the margin")

s = systems[7]
n = check_notes("texts under bars", s, { -1, -0.5, -1 })
local b = bar_centres(s)
stanzas = lines(s)
T.equal(#stanzas, 2, "texts under bars: two stanzas")
check_line("texts under bars", stanzas[1], {
  { "Glo", middle(n[1]), 3 }, "-", { "AAA", b[1] }, { "ry", middle(n[2]), 2 }, { "VVV", b[2] }, { "me", middle(n[3]), 2 },
})
check_line("texts under bars, second stanza", stanzas[2], {
  { "Pa", middle(n[1]), 2 }, { "*", b[1] }, { "ne", middle(n[2]), 2 }, { "te", middle(n[3]), 2 },
})

s = systems[8]
b = bar_centres(s)
local above, below = lines(s, true), lines(s)
T.equal(#above, 2, "neighbouring marks: heights above")
check_line("neighbouring marks above", above[2], { { "Versiculumlongum", b[1] } })
check_line("neighbouring marks above", above[1], { { "Responsoriumlongum", b[2] } })
T.equal(#below, 3, "neighbouring marks: heights below, and the lyrics")
check_line("neighbouring marks below", below[1], { { "Versiculumlongum", b[1] } })
check_line("neighbouring marks below", below[2], { { "Responsoriumlongum", b[2] } })

check_line("mark over an accidental", lines(systems[9], true)[1], { { "widemark", bar_centres(systems[9])[1] } })
check_line("mark over the clef", lines(systems[10], true)[1], { { "cleftouched", bar_centres(systems[10])[1] } })

local seen = 0
do
  s = systems[11]
  T.check(s.x2 - s.x1 <= 98 * 72.27 / 25.4 + tolerance, "mark near the margin: width of the staff")
  for _, line in ipairs(lines(s, true)) do
    seen = seen + 1
    check_line("mark near the margin", line, { { "Repetiturantiphona", bar_centres(s)[1] } })
    T.check(#heads(s) > 1 and heads(s)[#heads(s)].x > bar_centres(s)[1], "mark near the margin: a note follows its bar")
  end
end
T.equal(seen, 1, "mark near the margin: printed once")

-- Wide marks near the left edge: { system, notes, justified width in mm }. The
-- marks would start before the line if no room were reserved for them.
T.equal(#systems, 18, "number of systems")
for _, case in ipairs { { 12, 3 }, { 13, 6, 57 }, { 15, 3 }, { 17, 6, 57 } } do
  s = systems[case[1]]
  local name = "left edge, system " .. case[1]
  n, b = heads(s), bar_centres(s)
  T.equal(#n, case[2], name .. ": notes")
  T.check(n[1].x < b[1] and n[2].x > b[1], name .. ": the bar comes after the first note")
  if case[3] then T.near(s.x2 - s.x1, case[3] * 72.27 / 25.4, tolerance, name .. ": justified") end
  above, below = lines(s, true), lines(s)
  T.equal(#above, 1, name .. ": marks above")
  for _, line in ipairs { above[1], below[1] } do
    check_line(name, line, { { "Repetiturantiphonam", b[1] } })
    T.near(line.glyphs[1].x, s.x1, tolerance, name .. ": the mark starts where the line does")
  end
end

-- staff-top and staff-bottom: 0.6 beyond the staff, or beyond the bar. The mark
-- is an x, which has next to no depth and is about 0.4 of the size high.
s = systems[18]
local placed = {}
for _, g in ipairs(s.text) do
  if g.codes[1] == 0x78 then placed[#placed + 1] = g end
end
table.sort(placed, function(a, b) return a.x < b.x end)
b = P.strokes(s)
if T.equal(#placed, 5, "presets: marks") and T.equal(#b, 5, "presets: bars") then
  for i, edge in ipairs { 2.8, 2.75, 2, -2.5, -2 } do
    local g, label = placed[i], "presets, mark " .. i
    T.near(g.x + g.width / 2, (b[i].x1 + b[i].x2) / 2, tolerance, label .. ": centred on its bar")
    local at = g.y - s.y + (edge < 0 and 0.4 * g.size or 0)
    T.near(at, (edge + (edge < 0 and -0.6 or 0.6)) * s.space, 0.3, label .. ": height")
  end
end

for i, system in ipairs(systems) do
  local name = "system " .. i
  check_collisions(name, system)
  T.near(system.height, 18, tolerance, name .. ": height of the staff")
  for _, g in ipairs(system.text) do
    T.check(g.x + g.width <= system.x2 + tolerance, name .. ": a text ends after the line")
    T.check(g.x >= system.x1 - tolerance, name .. ": a text starts before the line")
  end
end
T.finish("engraving")
