-- The white between notes and bars in measured music, measured in the PDF of bar_room.tex
-- from ink to ink: what the music font draws comes from its font file. The report only
-- says how many systems each score has.
-- Usage: texlua tests/geometry/bar_room.lua file.pdf file.utqgeom.json font
local P = dofile((os.getenv("UTQUEANT_ROOT") or ".") .. "/tests/pdf.lua")
local T = dofile(P.root .. "/tests/lib.lua")
local json = require("utqueant.json")
local pdf, name = P.systems(arg[1]), arg[3]
local report = json.decode(T.read(arg[2])).scores
local reader = assert(loadfile(P.root .. "/tests/objects.lua"))(P, name)
local tol = 0.02

-- The rule of the specification, section 5: what comes before a bar after a note that
-- lasts `duration` whole notes
local function wanted_before(duration, floor)
  return math.max(floor, 0.75 * (0.65 + 1.85 * math.log(1 + duration / 0.20, 2)))
end

local note_ink = { head = true, stem = true, flag = true, dot = true, leger = true, sign = true, rest = true }
-- The bars of a system with what stands nearest to them on any staff. Strokes and repeat
-- dots at one place are one bar.
local function bars_of(staves)
  local ink, pieces = {}, {}
  for _, staff in ipairs(staves) do
    for _, item in ipairs(reader.objects(staff)) do
      if item.kind == "bar" or item.code == 0xE044 then pieces[#pieces + 1] = item
      elseif note_ink[item.kind] or item.code and item.code >= 0xE07A and item.code <= 0xE07C then ink[#ink + 1] = item end
    end
  end
  table.sort(pieces, function(a, b) return a.x1 < b.x1 end)
  local bars = {}
  for _, piece in ipairs(pieces) do
    local last = bars[#bars]
    if last and piece.x1 - last.x2 < 0.8 then last.x2 = math.max(last.x2, piece.x2)
    else bars[#bars + 1] = { x1 = piece.x1, x2 = piece.x2 } end
  end
  for _, bar in ipairs(bars) do
    for _, item in ipairs(ink) do
      if item.x1 + item.x2 < bar.x1 + bar.x2 then
        if not bar.before or item.x2 > bar.before.x2 + 1e-3 then bar.before = item end
      elseif not bar.after or item.x1 < bar.after.x1 - 1e-3 then bar.after = item end
    end
    bar.left = bar.before and bar.x1 - bar.before.x2
    bar.right = bar.after and bar.after.x1 - bar.x2
  end
  return bars
end

local staves = { 1, 1, 1, 1, 1, 1, 1, 1, 2, 2, 4, 4, 3, 3, 1, 1, 1, 1, 1, 1, 2, 2, 4, 4 }
T.equal(#report, #staves, name .. ": scores")
local scores, at = {}, 0
for i, count in ipairs(staves) do
  scores[i] = {}
  for j in ipairs(report[i].systems) do
    scores[i][j] = bars_of(table.move(pdf, at + 1, at + count, 1, {}))
    at = at + count
  end
end
T.equal(at, #pdf, name .. ": staves")
local function single(i)
  T.equal(#scores[i], 1, ("%s, score %d: one system"):format(name, i))
  return scores[i][1]
end

-- The last note of each measure: how long it is, and its ink nearest to the bar. The first
-- thing of the next measure.
local kinds = {
  { 1 / 8, "stem", "head" }, { 1 / 8, "flag", "sign" }, { 1 / 8, "flag", "leger" }, { 1 / 4, "leger", "sign" }, { 1 / 4, "leger", "leger" },
  { 3 / 8, "dot", "rest" }, { 1 / 2, "stem", "leger" }, { 1, "head", "sign" }, { 1 / 4, "rest", "head" }, { 1 / 4, "head", "leger" },
  { 1 / 4, "stem", "head" }, { 1 / 4, "leger", "leger" }, { 1 / 8, "flag" },
}
local function natural(i, floor, after)
  local bars = single(i)
  T.equal(#bars, #kinds, ("%s, score %d: bars"):format(name, i))
  for n, kind in ipairs(kinds) do
    local bar, where = bars[n], ("%s, score %d, bar %d"):format(name, i, n)
    T.near(bar.left, wanted_before(kind[1], floor), tol, where .. ": before it, after a " .. kind[2])
    -- the downward flag of Leland does not reach beyond its head
    T.check(bar.before.kind == kind[2] or (kind[2] == "stem" or n == 3) and bar.before.kind == "head", ("%s: a %s before it, not a %s"):format(where, kind[2], bar.before.kind))
    if kind[3] then
      -- a chord that is tied over the bar keeps the room of its ties
      if after > 0 or n ~= 12 then T.near(bar.right, after, tol, where .. ": after it, before a " .. kind[3]) end
      T.check(bar.after.kind == kind[3] or kind[3] == "head" and bar.after.kind == "stem", ("%s: a %s after it, not a %s"):format(where, kind[3], bar.after.kind))
    end
  end
end
natural(1, 2, 2)
natural(5, 3, 3.5)
natural(7, 0, 0)

-- Lines of any width: never less than the least white, and the tight ones reach it
local function least(i, separation, reached)
  local smallest = math.huge
  for j, bars in ipairs(scores[i]) do
    T.check(#bars > 0, ("%s, score %d, system %d: no bars"):format(name, i, j))
    for n, bar in ipairs(bars) do
      for side, white in pairs { before = bar.left or math.huge, after = bar.right or math.huge } do
        smallest = math.min(smallest, white)
        T.check(white >= separation - tol, ("%s, score %d, system %d, bar %d: %.3f %s it"):format(name, i, j, n, white, side))
      end
    end
  end
  if reached then T.near(smallest, separation, tol, ("%s, score %d: the tightest line"):format(name, i)) end
end
least(2, 1.25) least(3, 1.25) least(4, 1.25) least(6, 2.5, true)
least(10, 1.25, true) least(12, 1.25, true) least(14, 1.25, true)

-- Repeat dots belong to the bar. A change keeps its own distances from the bar, and the
-- clef before a bar stands where the bar would.
do
  local bars = single(8)
  T.equal(#bars, 6, name .. ", score 8: bars")
  for n, sides in ipairs { { 2, 2 }, { 2, 2 }, { wanted_before(1 / 4, 2), 2 }, { 1, 2 }, { wanted_before(1 / 4, 2), 1 }, { wanted_before(1 / 4, 2) } } do
    T.near(bars[n].left, sides[1], tol, ("%s, score 8, bar %d: before it"):format(name, n))
    if sides[2] then T.near(bars[n].right, sides[2], tol, ("%s, score 8, bar %d: after it"):format(name, n)) end
  end
end

-- Several staves: the nearest ink of any voice decides, whichever voice has the bar
for _, i in ipairs { 9, 11 } do
  local bars = single(i)
  T.equal(#bars, 4, ("%s, score %d: bars"):format(name, i))
  for n, duration in ipairs { 1 / 4, 1 / 8, 1 / 8, 1 / 4 } do -- of the last notes to begin
    local bar, where = bars[n], ("%s, score %d, bar %d"):format(name, i, n)
    T.near(bar.left, wanted_before(duration, 2), tol, where .. ": before it")
    if bar.right then T.near(bar.right, 2, tol, where .. ": after it") end
  end
end
do
  local bars = single(13)
  T.equal(#bars, 2, name .. ", score 13: bars")
  T.near(bars[1].right, 2, tol, name .. ", score 13: after the bar")
  T.near(bars[2].left, wanted_before(1 / 4, 2), tol, name .. ", score 13: before the last bar")
end

-- A text under a bar, and seconds beside one
least(15, 1.25) least(16, 1.25, true) least(17, 1.25)
least(21, 1.25) least(22, 1.25, true)
-- A line that begins with a repeat, after a change at the break
for i, after in pairs { [18] = 2, [19] = 1.5 } do
  T.equal(#scores[i], 2, ("%s, score %d: two systems"):format(name, i))
  T.near(scores[i][2][1].right, after, tol, ("%s, score %d: after the repeat at the start of a line"):format(name, i))
end
least(20, 1.25) T.near(scores[20][2][1].right, 1.25, tol, name .. ", score 20: the same on a tight line")
T.near(single(21)[1].right, 2, tol, name .. ", score 21: a second after a bar")
T.near(single(21)[2].left, wanted_before(1 / 4, 2), tol, name .. ", score 21: a second before a bar")
T.near(single(23)[1].left, wanted_before(1, 2), tol, name .. ", score 23: the longest of the last notes")
T.near(single(24)[1].right, 2, tol, name .. ", score 24: a bar whose voice ends there")
T.finish("white beside the bars, " .. name)
