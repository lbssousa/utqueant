-- Measures the phrasing slurs in the PDF of phrasing.tex, without the package's
-- own report. Usage: texlua phrasing.lua file.pdf font
local P = dofile((os.getenv("UTQUEANT_ROOT") or ".") .. "/tests/pdf.lua")
local T = dofile(P.root .. "/tests/lib.lua")
local glyph_distance = P.glyph_distance(arg[2])
local tolerance = 0.05 -- pt
local mm = 72.27 / 25.4
local systems = P.systems(arg[1])
local heads = { 0xE0A4, 0xE0A0 }
local thin, thick = 0.1, 0.22
if arg[2] == "Leland" then thin, thick = 0.05, 0.21 end

local function centre(g)
  local x1, x2 = P.ink(g)
  return (x1 + x2) / 2
end
local function ends(curve)
  local o, n = curve.outer, curve.inner
  return (o[1] + n[1]) / 2, (o[2] + n[2]) / 2, (o[7] + n[7]) / 2, (o[8] + n[8]) / 2
end
-- 1 if the curve is above the line between its ends, -1 if it is below
local function direction(curve)
  local _, y1, _, y2 = ends(curve)
  local points = P.points(curve, 2)
  return (points[2].y + points[5].y) / 2 > (y1 + y2) / 2 and 1 or -1
end
local function between(a, b)
  local least = math.huge
  for _, p in ipairs(a) do
    for _, q in ipairs(b) do least = math.min(least, (p.x - q.x) ^ 2 + (p.y - q.y) ^ 2) end
  end
  return math.sqrt(least)
end
-- the baselines under the staff
local function baselines(system)
  local found = {}
  for _, line in ipairs(P.lines(system)) do
    if line.y < system.y then found[#found + 1] = line end
  end
  return found
end

-- wanted: { first, last } notes of each phrasing slur; groups: how many slurs
-- of groups; side: where the phrasing slurs are; cuts: { left, right }
local function check(label, system, wanted, groups, side, cuts)
  cuts = cuts or {}
  local space, notes = system.space, P.symbols(system, table.unpack(heads))
  local phrases, others, symbols = {}, {}, {}
  for _, g in ipairs(system.music) do
    if P.signs[g.codes[1]] then symbols[#symbols + 1] = g end
  end
  for _, curve in ipairs(system.curves) do
    local list = direction(curve) == side and phrases or others
    list[#list + 1] = curve
  end
  table.sort(phrases, function(a, b) return a.outer[1] < b.outer[1] end)
  T.equal(#others, groups, label .. ": slurs of groups")
  if not T.equal(#phrases, #wanted, label .. ": phrasing slurs") then return end
  for i, curve in ipairs(phrases) do
    local name = ("%s, phrasing slur %d"):format(label, i)
    local first, last = notes[wanted[i][1]], notes[wanted[i][2]]
    local x1, y1, x2, y2 = ends(curve)
    if cuts[1] then
      local _, edge = P.ink(P.symbols(system, 0xE050)[1])
      T.near(x1, edge + 0.8 * space, tolerance, name .. ": the later part begins after the clef")
    else
      T.near(x1, centre(first), tolerance, name .. ": it starts at the first note")
    end
    if cuts[2] then T.near(x2, system.x2, tolerance, name .. ": the part goes to the end of the line")
    else T.near(x2, centre(last), tolerance, name .. ": it ends at the last note") end
    for _, y in ipairs { y1, y2 } do
      for line = -2, 2 do
        T.check(math.abs(y - system.y - line * space) > 0.25 * space, name .. ": an end on a staff line")
      end
    end
    local points = P.points(curve, 200)
    local function thickness(k) return math.sqrt((points[k].x - points[201 + k].x) ^ 2 + (points[k].y - points[201 + k].y) ^ 2) end
    T.near(thickness(1), thin * space, tolerance, name .. ": thickness at the start")
    T.near(thickness(201), thin * space, tolerance, name .. ": thickness at the end")
    T.near(thickness(101), thick * space, tolerance, name .. ": thickness in the middle")

    local least = { sign = math.huge, rule = math.huge, text = math.huge, clef = math.huge }
    local furthest, reach = -math.huge, -math.huge
    for _, p in ipairs(points) do
      furthest = math.max(furthest, side * p.y)
      local function to(what, a1, a2, b1, b2)
        least[what] = math.min(least[what], math.sqrt(math.max(a1 - p.x, p.x - a2, 0) ^ 2 + math.max(b1 - p.y, p.y - b2, 0) ^ 2))
      end
      for _, g in ipairs(symbols) do least.sign = math.min(least.sign, glyph_distance(g, space, p.x, p.y)) end
      for _, r in ipairs(system.rules) do
        if P.is_extender(system, r) then to("text", r.x1, r.x2, r.y1, r.y2)
        else to("rule", r.x1, r.x2, r.y1, r.y2) end
      end
      for _, g in ipairs(P.symbols(system, 0xE050)) do to("clef", P.ink(g)) end
      -- the letters of this test: "a" is as high as 0.4 of the size, "b" as 0.72
      for _, g in ipairs(system.text) do
        to("text", g.x, g.x + g.width, g.y, g.y + (g.codes[1] == 97 and 0.4 or 0.72) * g.size)
      end
    end
    T.check(least.sign > 0.1 * space, ("%s: %.2f spaces from a head or an accidental"):format(name, least.sign / space))
    T.check(least.rule > 0.1 * space, ("%s: %.2f spaces from a bar or a ledger line"):format(name, least.rule / space))
    T.check(least.clef > 0.3 * space, ("%s: %.2f spaces from the clef"):format(name, least.clef / space))
    T.check(least.text > 0.35 * space, ("%s: %.2f spaces from a text"):format(name, least.text / space))
    for _, other in ipairs(others) do
      local distance = between(points, P.points(other, 60)) / space
      T.check(distance > 0.3, ("%s: %.2f spaces from the slur of a group"):format(name, distance))
    end
    -- all the notes, bars and ledger lines are on its inner side, and it stays near them
    for k = wanted[i][1], wanted[i][2] do
      local x = centre(notes[k])
      for _, p in ipairs(points) do
        if math.abs(p.x - x) < 0.1 * space then
          T.check(side * (p.y - notes[k].y) > 0.5 * space, name .. ": it is on the wrong side of note " .. k)
        end
      end
      reach = math.max(reach, side * notes[k].y)
    end
    for _, r in ipairs(system.rules) do
      if not P.is_extender(system, r) and r.x1 > x1 and r.x2 < x2 then
        reach = math.max(reach, side > 0 and r.y2 or -r.y1)
        for _, p in ipairs(points) do
          if p.x > r.x1 and p.x < r.x2 then T.check(side > 0 and p.y > r.y2 or side < 0 and p.y < r.y1, name .. ": it crosses a bar or a ledger line") end
        end
      end
    end
    T.check(furthest - reach < (side > 0 and 3.5 or 3) * space, ("%s: it goes %.2f spaces past its notes"):format(name, (furthest - reach) / space))
  end
end
local function same_places(a, b, label)
  local x, y = P.symbols(a, table.unpack(heads)), P.symbols(b, table.unpack(heads))
  T.equal(#x, #y, label .. ": notes")
  for i, g in ipairs(x) do T.near(g.x - a.x1, y[i].x - b.x1, 0.001, label .. ": the phrasing slurs do not move note " .. i) end
  local p, q = P.strokes(a), P.strokes(b)
  T.equal(#p, #q, label .. ": strokes")
  for i, r in ipairs(p) do T.near(r.x1, q[i].x1, 0.001, label .. ": the phrasing slurs do not move a bar") end
end
-- How far the first baseline is under the staff, in spaces, after checking
-- that every text of a stanza is on the same one.
local function depth(system, count, label)
  local lines = baselines(system)
  if not T.equal(#lines, count, label .. ": baselines under the staff") then return 0 end
  return (system.y - lines[1].y) / system.space
end

-- the counts of notes in \counts are 4, 4, 4, 7
check("three groups or more", systems[1], { { 9, 12 }, { 13, 19 } }, 7, -1)
check("none", systems[2], {}, 7, -1)
check("above", systems[3], { { 9, 12 }, { 13, 19 } }, 7, 1)
check("two groups or more", systems[4], { { 5, 8 }, { 9, 12 }, { 13, 19 } }, 7, -1)
check("four groups or more", systems[5], { { 13, 19 } }, 7, -1)
check("spacing only", systems[6], {}, 0, -1)
for i = 2, 6 do same_places(systems[i], systems[1], "settings, system " .. i) end

for i, name in ipairs { "low", "high" } do
  local at = 7 + 3 * (i - 1)
  local wanted = i == 1 and { { 1, 9 }, { 10, 16 }, { 17, 23 } } or { { 1, 6 }, { 7, 12 }, { 13, 16 } }
  local groups = i == 1 and 10 or 5
  check(name .. ", below", systems[at], wanted, groups, -1)
  check(name .. ", above", systems[at + 1], wanted, groups, 1)
  check(name .. ", none", systems[at + 2], {}, groups, -1)
  same_places(systems[at], systems[at + 2], name .. ", below")
  same_places(systems[at + 1], systems[at + 2], name .. ", above")
  local with, without = depth(systems[at], 1, name .. ", below"), depth(systems[at + 2], 1, name .. ", none")
  if name == "low" then T.check(with > without + 0.3 and with < without + 3, ("the lyrics go down from %.2f to %.2f"):format(without, with))
  else T.near(with, without, 0.01, "the lyrics stay where they were under high notes") end
end

check("bars inside", systems[13], { { 1, 9 } }, 4, -1)
check("bars inside, above", systems[14], { { 1, 9 } }, 4, 1)
check("bars inside, none", systems[15], {}, 4, -1)
same_places(systems[13], systems[15], "bars inside")
same_places(systems[14], systems[15], "bars inside, above")
-- three lines under the staff: the mark and two stanzas
for i = 13, 15 do depth(systems[i], 3, "system " .. i) end
check("a deep slur", systems[16], { { 2, 4 } }, 0, -1)
-- the mark on the side of the slur clears it
for i, side in pairs { [13] = -1, [14] = 1, [16] = -1 } do
  local lines = P.lines(systems[i])
  local mark = side > 0 and lines[1] or baselines(systems[i])[1]
  T.equal(mark.text, i == 16 and "awidemarkbelow" or side > 0 and "above" or "below", "the mark")
  local g, h = mark.glyphs[1], mark.glyphs[#mark.glyphs]
  local least = math.huge
  for _, curve in ipairs(systems[i].curves) do
    if direction(curve) == side then
      for _, p in ipairs(P.points(curve, 200)) do
        if p.x > g.x and p.x < h.x + h.width then
          least = math.min(least, side > 0 and mark.y - p.y or p.y - mark.y - 0.72 * g.size)
        end
      end
    end
  end
  -- 0.6 from the box of the text, which reaches a little beyond its letters
  T.check(least > 0.5 * systems[i].space and least < 1.2 * systems[i].space,
    ("the mark is %.2f spaces from the phrasing slur"):format(least / systems[i].space))
end

-- line breaks: one part on each line
local at = 16
for _, case in ipairs { { 80, 44, 42, 2, -1 }, { 50, 44, 42, 4, -1 }, { 50, 44, 42, 4, 1 }, { 45, 10, 9, 2, -1 } } do
  local width, total, last, least, side = table.unpack(case)
  local seen, line, full = 0, 0, 0
  while seen < total and systems[at + 1] do
    at, line = at + 1, line + 1
    local system = systems[at]
    local count = #P.symbols(system, table.unpack(heads))
    local label = ("%g mm, side %d, line %d"):format(width, side, line)
    local groups = 0
    for _, curve in ipairs(system.curves) do
      if direction(curve) == -side then groups = groups + 1 end
    end
    local cut_left, cut_right = seen > 0, seen + count < last
    check(label, system, seen < last and { { 1, math.min(count, last - seen) } } or {}, groups, side, { cut_left, cut_right })
    if cut_left and cut_right then full = full + 1 end
    seen = seen + count
  end
  T.equal(seen, total, width .. " mm: notes")
  T.check(line >= least, ("%g mm: only %d lines"):format(width, line))
  if width == 50 then T.check(full > 0, "a line that the melisma fills") end
end
T.equal(#systems, at, "number of systems")
T.finish("phrasing " .. arg[2])
