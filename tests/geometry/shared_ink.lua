-- Each voice of a shared staff clears the ink of the other, measured in the PDF.
local P = dofile((os.getenv("UTQUEANT_ROOT") or ".") .. "/tests/pdf.lua")
local T = dofile(P.root .. "/tests/lib.lua")
local pdf = P.systems(arg[1])
T.equal(#pdf.leaks, 0, "graphics state")
T.equal(#pdf, 32, "two rows for each system")

-- The curves of a row in staff spaces from its centre line: { points, side,
-- x1, x2, top, bottom, rise }, with the first voice's first. rise: from the
-- lower end to the furthest point.
local function curves(i)
  local row, found = pdf[i], {}
  for j, c in ipairs(row.curves) do
    local curve = { top = -math.huge, bottom = math.huge, points = {} }
    for k, p in ipairs(P.points(c, 40)) do
      local q = { x = p.x, y = (p.y - row.y) / row.space }
      curve.points[k] = q
      curve.top, curve.bottom = math.max(curve.top, q.y), math.min(curve.bottom, q.y)
      curve.x1, curve.x2 = math.min(curve.x1 or q.x, q.x), math.max(curve.x2 or q.x, q.x)
    end
    local a, b, mid = curve.points[1], curve.points[41], curve.points[21]
    curve.side = mid.y > (a.y + b.y) / 2 and 1 or -1
    curve.ends = { a.y, b.y }
    found[j] = curve
  end
  return found, row
end
-- The boxes of a row that a mark must clear, in the same units.
local function ink(row, l, r)
  local top, bottom = -math.huge, math.huge
  local function add(x1, x2, y1, y2)
    if x1 < r and x2 > l then
      top, bottom = math.max(top, (y2 - row.y) / row.space), math.min(bottom, (y1 - row.y) / row.space)
    end
  end
  for _, g in ipairs(row.music) do add(P.ink(g)) end
  for _, s in ipairs(row.rules) do add(s.x1, s.x2, s.y1, s.y2) end
  for _, c in ipairs(row.curves) do
    for _, p in ipairs(P.points(c, 40)) do add(p.x, p.x, p.y, p.y) end
  end
  return top, bottom
end
-- Vertical strokes of a row from y1 to y2, in staff spaces.
local function strokes(row, y1, y2)
  local found = {}
  for _, s in ipairs(row.rules) do
    if s.x2 - s.x1 < 0.3 * row.space and math.abs((s.y1 - row.y) / row.space - y1) < 0.05
      and math.abs((s.y2 - row.y) / row.space - y2) < 0.05 then found[#found + 1] = s end
  end
  return found
end

-- Heads of the tied notes, by row: the upper and the lower voice
local heads = { { -1.5, -2.5 }, { 3.5, 1.5 } }
for i = 1, 2 do
  local found, row = curves(i)
  local bar = strokes(row, -2, 2)[1]
  T.equal(#found, 2, "one tie for each voice")
  for j, c in ipairs(found) do
    T.equal(c.side, j == 1 and 1 or -1, "ties turn outwards")
    T.check(bar and c.x1 < bar.x1 and c.x2 > bar.x2, "the tie crosses the barline")
    local out = c.side > 0 and c.top - heads[i][j] or heads[i][j] - c.bottom
    T.check(out > 0.3 and out < 1.4, ("the tie does not arch over the barline: %.2f"):format(out))
  end
end
for i = 3, 6 do
  local found, row = curves(i)
  T.equal(#found, 2, "half a tie for each voice")
  for j, c in ipairs(found) do
    local head = heads[(i - 1) % 2 + 1][j]
    for _, y in ipairs(c.ends) do T.check(math.abs(y - head) < 1.1, ("half a tie stays at its head: %.2f"):format(y - head)) end
    T.equal(c.ends[i < 5 and 1 or 2] > head, j == 1, "half a tie on its own side")
    local bar = strokes(row, -2, 2)[1]
    if i < 5 then T.check(bar and c.x2 < bar.x1, "half a tie stops before the barline") end
  end
end
for i = 7, 10 do
  local found, row = curves(i)
  T.equal(#found, 1, "one divided tie")
  local dots = P.symbols(row, 0xE044)
  T.equal(#dots, 2, "repeat dots")
  for _, dot in ipairs(dots) do
    local left, right = P.ink(dot)
    if i < 9 then
      T.check(found[1].x2 < left - 0.09 * row.space, "the tie stops before the bar of the other voice")
    else
      T.check(found[1].x1 > right + 0.1 * row.space, "the tie resumes after the bar of the other voice")
    end
  end
end

do
  local found, row = curves(11)
  local head -- the crossing c'' at 0.5
  for _, g in ipairs(P.symbols(row, 0xE0A4)) do
    if math.abs((g.y - row.y) / row.space - 0.5) < 0.1 then head = g end
  end
  local l, r, _, top = P.ink(head)
  T.equal(#found, 1, "one tie")
  local over = 0
  for _, p in ipairs(found[1].points) do
    if p.x > l and p.x < r then
      over = over + 1
      T.check(p.y > (top - row.y) / row.space, "the tie clears the crossing head")
    end
  end
  T.check(over > 0, "the tie passes over the crossing head")
  found = curves(12)
  T.equal(found[1].side, -1, "tie=below in the first voice")
  T.equal(found[2].side, 1, "tie=above in the second voice")
end

for i = 13, 14 do
  local found = curves(i)
  local side = i == 13 and 1 or -1
  T.equal(#found, 2, "two slurs")
  local compared = 0
  for _, p in ipairs(found[1].points) do
    for _, q in ipairs(found[2].points) do
      if math.abs(p.x - q.x) < 0.15 * pdf[i].space then
        compared = compared + 1
        T.check(side * (q.y - p.y) > 0, "the second voice's slur is outside the first's")
      end
    end
  end
  T.check(compared > 20, "both slurs cover the same notes")
end

do
  local row = pdf[15]
  local l, r, _, top
  for _, g in ipairs(P.symbols(row, 0xE0A4)) do
    if (g.y - row.y) / row.space > 3 then l, r, _, top = P.ink(g) end
  end
  T.equal(#row.polygons, 2, "the two arms of the bracket")
  local covers
  for _, arm in ipairs(row.polygons) do
    if arm.x1 < r and arm.x2 > l then
      covers = true
      T.check(arm.y1 > top + 0.3 * row.space, "the bracket clears the crossing head")
    end
  end
  T.check(covers, "the bracket passes over the crossing head")
  local found
  found, row = curves(17)
  T.equal(#found, 1, "one slur")
  T.equal(#row.polygons, 2, "the bracket is under the slur")
  local over = 0
  for _, arm in ipairs(row.polygons) do
    for _, p in ipairs(found[1].points) do
      if p.x > arm.x1 and p.x < arm.x2 then
        over = over + 1
        T.check(p.y > (arm.y2 - row.y) / row.space, "the slur clears the bracket")
      end
    end
  end
  T.check(over > 0, "the slur passes over the bracket")
end

do
  local row, marks = pdf[19], {}
  for _, g in ipairs(row.text) do
    local last = marks[#marks]
    if not last or math.abs(last.y - g.y) > 0.01 or math.abs(g.x - last.x2) > row.space then
      last = { y = g.y, x1 = g.x, x2 = g.x, size = g.size }
      marks[#marks + 1] = last
    end
    last.x2 = math.max(last.x2, g.x + g.width)
  end
  T.equal(#marks, 4, "two marks from each voice")
  local above, below = {}, {}
  for _, m in ipairs(marks) do
    local top, bottom = ink(row, m.x1, m.x2)
    local y = (m.y - row.y) / row.space
    if y > 0 then
      above[#above + 1] = y
      T.check(y - top > 0.5, ("a mark above clears both voices: %.2f"):format(y - top))
    else
      local gap = bottom - y - 0.7 * m.size / row.space
      T.check(gap > 0.4, ("a mark below clears both voices: %.2f"):format(gap))
      below[#below + 1] = m.y
    end
  end
  T.equal(#above, 2, "one mark above from each voice")
  T.near(above[1], above[2], 0.01, "the marks above are level")
  T.check(#below == 2 and below[1] - below[2] > 0.8 * marks[1].size, "the marks below the same bar are stacked")
end

for i = 21, 25, 2 do
  T.equal(#strokes(pdf[i], -2, 2), 1, "one stroke on the staff " .. i)
  local gap = (pdf[i + 1].y - pdf[i].y) / pdf[i].space + 2
  T.equal(#strokes(pdf[i], gap, -2), 1, "one stroke between the staves " .. i)
end

do
  local row, hyphens = pdf[27], 0
  for _, g in ipairs(row.text) do
    if g.codes[1] == 45 or g.codes[1] == 0x2010 then
      hyphens = hyphens + 1
      for _, s in ipairs(row.rules) do
        if s.x2 - s.x1 < 0.3 * row.space and s.x1 < g.x + g.width + 0.24 * row.space and s.x2 > g.x - 0.24 * row.space then
          -- the ink of a hyphen is about a quarter of an em above its baseline
          local y = g.y + 0.25 * g.size
          T.check(s.y1 > y or s.y2 < y, "the group bar is interrupted at the hyphen")
        end
      end
    end
  end
  T.equal(hyphens, 2, "two hyphens")
  local segments = 0
  for _, s in ipairs(row.rules) do
    if s.x2 - s.x1 < 0.3 * row.space and s.y1 < row.y - 2 * row.space and s.y2 - s.y1 > 0.3 * row.space
      and #P.symbols(row, 0xE0A3) > 0 then
      local stem = false
      for _, h in ipairs(P.symbols(row, 0xE0A3)) do
        local l, r = P.ink(h)
        if s.x1 > l - 0.1 * row.space and s.x2 < r + 0.1 * row.space then stem = true end
      end
      if not stem then segments = segments + 1 end
    end
  end
  T.check(segments >= 2, "the group bar goes on around the hyphens")
end

do
  local found, row = curves(31)
  T.equal(#found, 1, "half a slur")
  local thick
  for _, s in ipairs(row.rules) do
    if s.y2 - s.y1 > 3.9 * row.space and (not thick or s.x1 < thick.x1) then thick = s end
  end
  local under = 0
  for _, p in ipairs(found[1].points) do
    if thick and p.x > thick.x1 and p.x < thick.x2 then
      under = under + 1
      T.check(p.y < -2, "the slur passes under the bar of the other voice")
    end
  end
  T.check(under > 0 or found[1].ends[1] < -2, "half a slur starts below the bar")
end
T.finish("ink of two voices on one staff, " .. arg[2])
