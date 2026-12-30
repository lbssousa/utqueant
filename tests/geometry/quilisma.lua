-- Measures the zigzag of the quilisma in the PDF of quilisma.tex, without the package's
-- own report. Usage: texlua quilisma.lua file.pdf font size
local P = dofile((os.getenv("UTQUEANT_ROOT") or ".") .. "/tests/pdf.lua")
local T = dofile(P.root .. "/tests/lib.lua")
local tolerance = 0.05 -- pt
local systems = P.systems(arg[1])
local space = tonumber(arg[3]) / 4
local head, flat, sharp = 0xE0A4, 0xE260, 0xE262
local width, height = 1.75, 0.84 -- decision A54, in staff spaces
local extension = 0.4 -- SMuFL's legerLineExtension, in both fonts
if arg[2] == "Leland" then extension = 0.33 end
local glyph_distance = P.glyph_distance(arg[2])

T.equal(table.concat(systems.leaks, " "), "", "operators that change the graphics state of the page")
T.equal(#systems, 11, "number of systems")

-- The notes of a system, from left to right: { x1, x2, y (its place), sign, q }
local function notes_of(system)
  local found = {}
  for _, g in ipairs(P.symbols(system, head)) do
    local x1, x2 = P.ink(g)
    found[#found + 1] = { x1 = x1, x2 = x2, y = g.y, glyph = g }
  end
  for _, q in ipairs(system.polygons) do
    found[#found + 1] = { x1 = q.x1, x2 = q.x2, y = (q.y1 + q.y2) / 2, q = q }
  end
  table.sort(found, function(a, b) return a.x1 < b.x1 end)
  for _, g in ipairs(P.symbols(system, flat, sharp)) do
    local x1, x2 = P.ink(g)
    for _, note in ipairs(found) do
      if note.x1 > x1 then
        note.sign, note.sign_end, note.accidental = x1, x2, g
        break
      end
    end
  end
  return found
end

-- places: that of each note, in staff spaces from the centre line, with "q" for a quilisma
local function check(index, places)
  local system, label = systems[index], "system " .. index
  T.near(system.space, space, 0.01, label .. ": staff space")
  local notes, count = notes_of(system), 0
  for place, q in places:gmatch("(%-?[%d.]+)(q?)") do
    count = count + 1
    local note, name = notes[count], label .. ", note " .. count
    if T.check(note, name .. ": missing") then
      T.equal(note.q ~= nil, q == "q", name .. ": a zigzag")
      T.near(note.y, system.y + tonumber(place) * space, tolerance, name .. ": height")
      if note.q then
        T.near(note.x2 - note.x1, width * space, tolerance, name .. ": width")
        T.near(note.q.y2 - note.q.y1, height * space, tolerance, name .. ": size")
        -- the shape: ink at the ends of the four strokes, which go down, up, down and up,
        -- and white opposite each end
        local function white(x, y) return P.polygon_distance(note.q, note.x1 + x * space, note.y + y * space) > 0 end
        local step = (width - 0.34) / 4
        local shape = ""
        for _, at in ipairs { { 0.17, 0.3 }, { step + 0.17, -0.3 }, { 2 * step + 0.17, 0.3 }, { 3 * step + 0.17, -0.3 }, { 4 * step + 0.17, 0.3 },
          { 0.17, -0.3 }, { step + 0.17, 0.3 }, { 2 * step + 0.17, -0.3 }, { 3 * step + 0.17, 0.3 }, { 4 * step + 0.17, -0.3 } } do
          shape = shape .. (white(at[1], at[2]) and "." or "#")
        end
        T.equal(shape, "#####.....", name .. ": the zigzag")
        local tops = {} -- the corners at the top: two for each of the three ends
        for _, corner in ipairs(note.q.corners) do
          if corner[2] > note.q.y2 - 0.01 then tops[#tops + 1] = corner[1] end
        end
        table.sort(tops)
        T.equal(#tops, 6, name .. ": corners at the top")
        for i = 1, #tops - 1, 2 do T.near(tops[i + 1] - tops[i], 0.34 * space, tolerance, name .. ": width of a stroke") end
      end
      -- its ledger lines
      local ledgers, y = 0, math.abs(tonumber(place))
      for _, r in ipairs(system.rules) do
        if not P.is_extender(system, r) and r.x1 < note.x1 and r.x2 > note.x2 and r.x2 - r.x1 < 4 * space then
          ledgers = ledgers + 1
          T.near((r.x1 + r.x2) / 2, (note.x1 + note.x2) / 2, tolerance, name .. ": centre of a ledger line")
          T.near(r.x2 - r.x1, note.x2 - note.x1 + 2 * extension * space, tolerance, name .. ": width of a ledger line")
        end
      end
      T.equal(ledgers, y >= 3 and math.floor(y) - 2 or 0, name .. ": ledger lines")
      if note.sign then T.near(note.x1 - note.sign_end, 0.2 * space, tolerance, name .. ": from its accidental") end
    end
  end
  T.equal(#notes, count, label .. ": notes")
  return system, notes
end

-- the white between the notes, with the accidentals, in staff spaces
local function check_gaps(index, notes, gaps)
  local i = 1
  for gap in gaps:gmatch("%S+") do
    local a, b = notes[i], notes[i + 1]
    i = i + 1
    T.near((b.sign or b.x1) - a.x2, tonumber(gap) * space, tolerance, ("system %d: white before note %d"):format(index, i))
  end
  T.equal(i, #notes, "system " .. index .. ": distances")
end

-- groups: "1-3 4-6", the notes of each slur; side: 1 above, -1 below
local function check_slurs(index, system, notes, groups, side, from)
  local all = system.curves
  table.sort(all, function(a, b) return a.outer[1] < b.outer[1] end)
  local curves = {}
  for _, c in ipairs(all) do
    local first = P.points(c, 2)
    local up = first[2].y > (first[1].y + first[3].y) / 2
    if up == (side > 0) and (from or 0) <= c.outer[7] - c.outer[1] then curves[#curves + 1] = c end
  end
  local count = 0
  for first, last in groups:gmatch("(%d+)%-(%d+)") do
    count = count + 1
    local curve, name = curves[count], ("system %d, slur %d on side %d"):format(index, count, side)
    first, last = tonumber(first), tonumber(last)
    if T.check(curve, name .. ": missing") then
      local a, b = notes[first], notes[last]
      T.near((curve.outer[1] + curve.inner[1]) / 2, (a.x1 + a.x2) / 2, tolerance, name .. ": it starts over the middle of its first note")
      T.near((curve.outer[7] + curve.inner[7]) / 2, (b.x1 + b.x2) / 2, tolerance, name .. ": it ends over the middle of its last note")
      for k = first, last do
        local note, least, right = notes[k], math.huge, true
        for _, p in ipairs(P.points(curve, 200)) do
          local d
          if note.q then d = P.polygon_distance(note.q, p.x, p.y) else d = glyph_distance(note.glyph, space, p.x, p.y) end
          least = math.min(least, d)
          if note.accidental then least = math.min(least, glyph_distance(note.accidental, space, p.x, p.y)) end
          if p.x > note.x1 and p.x < note.x2 then right = right and side * (p.y - note.y) > 0 end
        end
        T.check(least > 0.1 * space and right, ("%s: %.2f spaces from note %d"):format(name, least / space, k))
        -- a quilisma inside the group, against its box, as for every other obstacle
        if note.q and k > first and k < last then
          local box = math.huge
          for _, p in ipairs(P.points(curve, 200)) do
            local dx, dy = math.max(note.x1 - p.x, p.x - note.x2, 0), math.max(note.q.y1 - p.y, p.y - note.q.y2, 0)
            box = math.min(box, math.sqrt(dx * dx + dy * dy))
          end
          T.check(box > 0.19 * space, ("%s: %.2f spaces from the box of note %d"):format(name, box / space, k))
        end
      end
    end
  end
  T.equal(#curves, count, ("system %d: slurs on side %d"):format(index, side))
end

local system, notes = check(1, "0q 0.5q 2q -2q -2.5q -3q -3.5q -4q 3q 4q")
check_gaps(1, notes, "3.3 3.3 3.3 3.3 3.3 3.3 3.3 3.3 3.3")
-- the ends of a line: 2.0 after the clef, 1.0 before the end
T.near(notes[1].x1 - select(2, P.ink(P.symbols(system, 0xE050)[1])), 2 * space, tolerance, "from the clef")
T.near(system.x2 - notes[#notes].x2, space, tolerance, "to the end of the line")
_, notes = check(2, "-1 0q -1 0.5q -1 -3q -1")
check_gaps(2, notes, "3.3 3.3 3.3 3.3 3.3 3.3")
system, notes = check(3, "-1 -0.5q 0 -0.5 1.5q -0.5 0.5 -1.5q 0.5 0q 0.5 -1.5 -1q -1q -0.5q 0q")
check_gaps(3, notes, "0.7 0.7 2.7 0.7 0.7 2.7 0.7 0.7 2.7 0.7 2.7 0.7 2.7 0.7 0.7")
check_slurs(3, system, notes, "1-3 4-6 7-9 10-11 12-13 14-16", 1)
system, notes = check(4, "-3.5 -3q -2.5 -4q -3.5 2.5 3q 3.5")
check_gaps(4, notes, "0.7 0.7 2.7 0.7 2.7 0.7 0.7")
check_slurs(4, system, notes, "1-3 4-5 6-8", 1)
system, notes = check(5, "-1 0q -1 -0.5 0q 0.5 -1.5q -1")
check_gaps(5, notes, "3.3 3.3 3.3 0.35 0.7 2.7 0.7")
T.check(notes[2].sign and notes[5].sign and notes[7].sign, "system 5: accidentals")
check_slurs(5, system, notes, "4-6 7-8", 1)
for index = 6, 7 do
  local side = index == 6 and 1 or -1
  system, notes = check(index, "0q 0.5 -1.5q -1 -0.5 -2q -0.5 0 0.5q")
  check_gaps(index, notes, "0.7 2.7 0.7 2.7 0.7 0.7 2.7 0.7")
  check_slurs(index, system, notes, "1-2 3-4 5-7 8-9", side)
  check_slurs(index, system, notes, "1-9", -side)
  local g = system.text[1]
  T.equal(#system.text, 1, "system " .. index .. ": one letter")
  T.near(g.x + g.width / 2, (notes[1].x1 + notes[1].x2) / 2, tolerance, "system " .. index .. ": the vowel is centred under the quilisma")
end
system, notes = check(8, "-1q -1 -1q -1q")
for i, bar in ipairs(P.bars(system)) do
  local before, after = notes[i], notes[i + 1]
  if after then
    T.near(bar.x1 - before.x2, 2.1 * space, tolerance, "white before bar " .. i)
    T.near(after.x1 - bar.x2, 2.1 * space, tolerance, "white after bar " .. i)
  else T.near(bar.x1 - before.x2, 2 * space, tolerance, "white before the last bar") end
end
T.equal(#P.bars(system), 4, "system 8: bars")
system, notes = check(9, "-1 4q")
do
  local letters, over = P.lines(system)[1], false
  for _, g in ipairs(letters.glyphs) do over = over or g.x < notes[2].x2 and g.x + g.width > notes[2].x1 end
  T.check(over, "system 9: the mark is over the quilisma")
  T.check(letters.y - notes[2].q.y2 >= 0.6 * space - tolerance, "system 9: the mark is clear of the quilisma")
end
system, notes = check(10, "-1 -0.5q 0 -0.5q -1 -0.5q")
T.near(system.x2 - system.x1, 120 * 72.27 / 25.4, tolerance, "system 10: justified")
for i = 2, #notes - 1 do
  T.near(notes[i + 1].x1 - notes[i].x2, notes[2].x1 - notes[1].x2, tolerance, "system 10: the same white before note " .. i + 1)
end
T.near(system.x2 - notes[#notes].x2, space, tolerance, "system 10: the end of the line")
system, notes = check(11, "-5q")
do
  local g = system.text[1]
  local ink = P.text_font(g)
  T.check(notes[1].q.y1 - g.y - ink[4] * g.size >= 0.7 * space - tolerance, "system 11: the lyrics are clear of the quilisma")
end
T.finish(("quilisma %s %s"):format(arg[2], arg[3]))
