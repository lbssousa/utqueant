-- Compare the visible text, extenders and Béziers in the two arrangements.
local P = dofile((os.getenv("UTQUEANT_ROOT") or ".") .. "/tests/pdf.lua")
local T = dofile(P.root .. "/tests/lib.lua")
local pdf = P.systems(arg[1])
T.equal(#pdf.leaks, 0, "graphics state")
T.equal(#pdf, 14, "rows in both arrangements")
local expected = {
  { "Sing", "Shine", "Dayby" }, { "Ev-", "Morn-ing" },
  { "out", "on", "day" }, { "er-morenow", "hascome" },
  { "Light" }, {},
  { "Sing", "Shine" }, { "Dayby" }, { "Ev-" }, { "Morn-ing" },
  { "out", "on" }, { "day" }, { "er-morenow" }, { "hascome" },
}
local counts = { 2,0,3,0,1,0,2,0,0,0,2,1,0,0 }
local directions = { "+-", "++", "+-", "+", "+-", "+-", "+", "-", "+", "+", "+", "-", "", "+" }
for i, r in ipairs(pdf) do
  local rows, last, ext = {}, nil, 0
  for _, g in ipairs(r.text) do
    -- The headings after rows 4 and 6 belong to the next example.
    if g.y < r.y and g.y > r.y - 14*r.space then
      if not last or math.abs(last-g.y) > 0.05 then
        T.check(not last or last-g.y > 1.5*r.space, "separate lyric lines")
        rows[#rows+1] = ""
        last = g.y
      end
      rows[#rows] = rows[#rows] .. utf8.char(table.unpack(g.codes))
    end
  end
  T.equal(table.concat(rows, "/"), table.concat(expected[i], "/"), "text on staff " .. i)
  for _, rule in ipairs(r.rules) do
    if P.is_extender(r, rule) then
      ext = ext+1
      for _, bar in ipairs(r.rules) do
        if bar.x1 > rule.x1 and bar.x1 < rule.x2 and bar.y2-bar.y1 > 0.2*r.space then
          T.check(bar.y1 > rule.y2 or bar.y2 < rule.y1, "bar clears extender")
        end
      end
    end
  end
  T.equal(ext, counts[i], "extenders on staff " .. i)
  T.equal(#r.curves, #directions[i], "curve count on staff " .. i)
  for j, c in ipairs(r.curves) do
    local pts = P.points(c, 20)
    local sign = directions[i]:sub(j,j) == "+" and 1 or -1
    T.check(sign*(pts[11].y-(pts[1].y+pts[21].y)/2) > 0, "curve side on staff " .. i)
    for _, p in ipairs(pts) do
      if #rows > 0 then T.check(p.y > r.text[1].y + r.space, "curve clears lyrics") end
      if i == 5 then
        for _, head in ipairs(P.symbols(r, 0xE0A3, 0xE0A4)) do
          local l,h,b,t = P.ink(head)
          if p.x >= l and p.x <= h then
            T.check(sign > 0 and p.y > t or sign < 0 and p.y < b, "crossing voices")
          end
        end
      end
    end
  end
end
T.finish("SATB lyrics and curves, " .. arg[3])
