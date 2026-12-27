-- Measures the slurs in the PDF of slurs.tex, without the package's own report.
-- Usage: texlua slurs.lua file.pdf font
local P = dofile((os.getenv("UTQUEANT_ROOT") or ".") .. "/tests/pdf.lua")
local T = dofile(P.root .. "/tests/lib.lua")
local json = require("utqueant.json")
local tolerance = 0.05 -- pt
local mm = 72.27 / 25.4
local systems = P.systems(arg[1])
local head = 0xE0A4
local signs = {
  [0xE260] = "accidentalFlat", [0xE261] = "accidentalNatural", [0xE262] = "accidentalSharp",
  [0xE263] = "accidentalDoubleSharp", [0xE264] = "accidentalDoubleFlat", [head] = "noteheadBlack",
}
-- SMuFL thicknesses, written out here
local thin, thick = 0.1, 0.22
if arg[2] == "Leland" then thin, thick = 0.05, 0.21 end

-- The upper corners that the font declares empty. The rest of the ink comes
-- from the font file.
local anchors
kpse.set_program_name("luatex")
for _, name in ipairs { arg[2] .. ".json", arg[2]:lower() .. "_metadata.json" } do
  local path = kpse.find_file(name, "tex")
  if path then anchors = json.decode(T.read(path)).glyphsWithAnchors end
end

-- Distance in points from a point to the ink of a glyph; 0 inside its box
-- without the empty corners.
local function glyph_distance(g, space, x, y)
  local x1, x2, y1, y2 = P.ink(g)
  local cut = anchors[signs[g.codes[1]]] or {}
  local parts = { { x1, x2, y1, y2 } }
  local function split(corner, left)
    if not corner then return end
    local cx, cy = g.x + corner[1] * space, g.y + corner[2] * space
    local whole = parts[#parts]
    parts[#parts] = left and { whole[1], cx, y1, cy } or { cx, whole[2], y1, cy }
    parts[#parts + 1] = left and { cx, whole[2], y1, y2 } or { whole[1], cx, y1, y2 }
  end
  split(cut.cutOutNW, true)
  split(cut.cutOutNE, false)
  local best = math.huge
  for _, p in ipairs(parts) do
    local dx, dy = math.max(p[1] - x, x - p[2], 0), math.max(p[3] - y, y - p[4], 0)
    best = math.min(best, math.sqrt(dx * dx + dy * dy))
  end
  return best
end

local function ends(curve)
  local o, n = curve.outer, curve.inner
  return (o[1] + n[1]) / 2, (o[2] + n[2]) / 2, (o[7] + n[7]) / 2, (o[8] + n[8]) / 2
end
local function centre(g)
  local x1, x2 = P.ink(g)
  return (x1 + x2) / 2
end

local closest = math.huge
-- wanted: { first, last } note of each slur; cut_left and cut_right for the
-- parts of a group on several lines
local function check_slurs(name, system, wanted, cut_left, cut_right)
  local space, notes = system.space, P.symbols(system, head)
  local symbols = {}
  for _, g in ipairs(system.music) do
    if signs[g.codes[1]] then symbols[#symbols + 1] = g end
  end
  table.sort(system.curves, function(a, b) return a.outer[1] < b.outer[1] end)
  if not T.equal(#system.curves, #wanted, name .. ": slurs") then return end
  for i, curve in ipairs(system.curves) do
    local label = ("%s, slur %d"):format(name, i)
    T.equal(curve.operators, "m c l c h ", label .. ": operators, none of them for the graphics state")
    local first, last = notes[wanted[i][1]], notes[wanted[i][2]]
    local x1, y1, x2, y2 = ends(curve)
    local function check_end(x, y, note, other, what)
      T.near(x, centre(note), tolerance, label .. ": it " .. what)
      local _, _, _, top = P.ink(note)
      -- the end may be higher in a leap, or over the ledger lines under the staff
      local above = (y - math.max(top, note.y < system.y - 2.9 * space and system.y - 2.92 * space or top)) / space
      local limit = 1.4 + 0.4 * math.abs(note.y - other.y) / space
      T.check(above > 0.1 and above < limit, ("%s: it %s %.2f spaces above"):format(label, what, above))
    end
    if not cut_left then
      if cut_right and first == last then
        T.check(x1 < centre(first) and x1 > P.ink(first), label .. ": the part begins over its only head")
      else
        check_end(x1, y1, first, last, "starts over the first head")
      end
    else
      local edge = 0
      for _, g in ipairs(P.symbols(system, 0xE050)) do edge = select(2, P.ink(g)) end
      T.near(x1, edge + 0.4 * space, tolerance, label .. ": the later part begins after the clef")
    end
    if cut_right then T.near(x2, system.x2, tolerance, label .. ": the part goes to the end of the line")
    else check_end(x2, y2, last, first, "ends over the last head") end
    for _, y in ipairs { y1, y2 } do
      for line = -2, 2 do
        T.check(math.abs(y - system.y - line * space) > 0.25 * space, label .. ": an end on a staff line")
      end
    end

    local points = P.points(curve, 100)
    local half = #points / 2
    local function thickness(k) return math.sqrt((points[k].x - points[half + k].x) ^ 2 + (points[k].y - points[half + k].y) ^ 2) end
    T.near(thickness(1), thin * space, tolerance, label .. ": thickness at the start")
    T.near(thickness(half), thin * space, tolerance, label .. ": thickness at the end")
    T.near(thickness(51), thick * space, tolerance, label .. ": thickness in the middle")

    local least, ledger, bars, texts = math.huge, math.huge, math.huge, math.huge
    local top = -math.huge
    for _, p in ipairs(points) do
      top = math.max(top, p.y)
      for _, g in ipairs(symbols) do least = math.min(least, glyph_distance(g, space, p.x, p.y)) end
      local function to(r) return math.sqrt(math.max(r.x1 - p.x, p.x - r.x2, 0) ^ 2 + math.max(r.y1 - p.y, p.y - r.y2, 0) ^ 2) end
      for _, r in ipairs(system.rules) do
        if r.x2 - r.x1 > r.y2 - r.y1 then ledger = math.min(ledger, to(r)) else bars = math.min(bars, to(r)) end
      end
      for _, g in ipairs(system.text) do
        texts = math.min(texts, to { x1 = g.x, x2 = g.x + g.width, y1 = g.y, y2 = g.y + 0.4 * g.size })
      end
    end
    closest = math.min(closest, least / space)
    T.check(least > 0.1 * space, ("%s: %.2f spaces from a head or an accidental"):format(label, least / space))
    T.check(ledger > 0.1 * space, ("%s: %.2f spaces from a ledger line"):format(label, ledger / space))
    T.check(bars > 0.3 * space, ("%s: %.2f spaces from a bar"):format(label, bars / space))
    T.check(texts > 0.3 * space, ("%s: %.2f spaces from a text"):format(label, texts / space))
    -- the slur stays near the highest of its notes
    local highest = -math.huge
    for k = wanted[i][1], wanted[i][2] do highest = math.max(highest, notes[k].y) end
    T.check(top - highest < 3.5 * space, ("%s: its top is %.2f spaces above the highest note"):format(label, (top - highest) / space))
  end
end

T.equal(table.concat(systems.leaks, " "), "", "operators that change the graphics state of the page")

local groups = { { 1, 2 }, { 3, 5 }, { 8, 9 }, { 10, 11 }, { 12, 13 } }
check_slurs("separators", systems[1], groups)
check_slurs("names", systems[2], groups)
check_slurs("spacing only", systems[3], {})
local with, without = P.symbols(systems[1], head), P.symbols(systems[3], head)
T.equal(#without, #with, "spacing only: notes")
for i, g in ipairs(with) do T.near(without[i].x, g.x, 0.001, "the slurs do not move note " .. i) end
check_slurs("no groups", systems[4], {})
local function sizes(...)
  local list, at = {}, 1
  for _, size in ipairs { ... } do
    list[#list + 1] = { at, at + size - 1 }
    at = at + size
  end
  return list
end
check_slurs("two notes", systems[5], sizes(2, 2, 2, 2, 2, 2, 2, 2))
check_slurs("leaps", systems[6], sizes(2, 2, 2, 2, 3, 3, 3))
check_slurs("contours", systems[7], sizes(3, 3, 3, 3, 5, 5))
check_slurs("accidentals", systems[8], sizes(2, 2, 3, 3, 3, 3))
check_slurs("ledger lines", systems[9], sizes(2, 3, 3, 3, 3, 3))
check_slurs("long groups", systems[10], sizes(16, 11))

local at = 10
for _, case in ipairs { { 26, 26, 3 }, { 17, 7, 2 }, { 11.5, 4, 3 } } do
  local seen, line = 0, 0
  while seen < case[2] and systems[at + 1] do
    at, line = at + 1, line + 1
    local system = systems[at]
    local count = #P.symbols(system, head)
    seen = seen + count
    local label = ("%g mm, line %d"):format(case[1], line)
    check_slurs(label, system, { { 1, count } }, line > 1, seen < case[2])
    if seen < case[2] then T.near(system.x2 - system.x1, case[1] * mm, tolerance, label .. ": justified") end
  end
  T.equal(seen, case[2], case[1] .. " mm: notes")
  T.check(line >= case[3], case[1] .. " mm: only " .. line .. " lines")
end

check_slurs("mark beside a slur", systems[at + 1], { { 2, 4 } })
check_slurs("bars between slurs", systems[at + 2], sizes(3, 3, 2, 2))
check_slurs("mark below", systems[at + 3], { { 2, 3 } })
-- the mark above really covers a part of the slur, and is over it
do
  local system = systems[at + 1]
  local mark = P.lines(system)[1]
  local right = mark.glyphs[#mark.glyphs].x + mark.glyphs[#mark.glyphs].width
  local curve, part = system.curves[1], -math.huge
  T.check(curve and right > curve.outer[1] + system.space, "the mark reaches over the slur")
  for _, p in ipairs(curve and P.points(curve, 100) or {}) do
    if p.x < right then part = math.max(part, p.y) end
  end
  T.check(mark.y - part >= 0.55 * system.space, "the mark clears the slur under it")
end
-- the slurs of a system stay under the lyrics of the one above
do
  local above, system = systems[at + 4], systems[at + 5]
  check_slurs("high slurs", system, sizes(3, 3))
  local lyrics, top = P.lines(above), -math.huge
  for _, curve in ipairs(system.curves) do
    for _, p in ipairs(P.points(curve, 100)) do top = math.max(top, p.y) end
  end
  T.equal(above.page, system.page, "both systems are on one page")
  T.check(top > system.y + 4.5 * system.space, "the slur is higher than the clef")
  -- 0.2 of the size is less than the depth of "p", "g" and "q"
  local line = lyrics[#lyrics]
  T.check(top <= line.y - 0.2 * line.glyphs[1].size + tolerance, "a slur touches the lyrics above")
end
T.equal(#systems, at + 5, "number of systems")
T.check(closest < 0.4, "the slurs stay near the notes")
T.finish("slurs " .. arg[2])
