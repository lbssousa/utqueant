-- What joins the staves, repeated lyrics and the settings of several staves, in the PDF.
local P = dofile((os.getenv("UTQUEANT_ROOT") or ".") .. "/tests/pdf.lua")
local T = dofile(P.root .. "/tests/lib.lua")
local pdf = P.systems(arg[1])
local leland = arg[2] == "Leland"
T.equal(#pdf.leaks, 0, "graphics state")
local at = 0
local function take(staves)
  local rows = {}
  for i = 1, staves do rows[i] = pdf[at + i] end
  at = at + staves
  return rows
end
local margin = pdf[1] and 16 / 25.4 * 72.27
local width = 210 / 25.4 * 72.27 - 2 * margin
local thin, thick = leland and 0.18 or 0.16, leland and 0.45 or 0.5

-- the sign and the line; both are drawn after the last staff
local function check_start(rows, sign, line, label)
  local last, space = rows[#rows], rows[1].space
  local top, bottom, left = rows[1].y + 2 * space, last.y - 2 * space, rows[1].x1
  for _, row in ipairs(rows) do
    T.near(row.x1, left, 0.01, label .. "the staves start together")
    T.check(row.x2 <= margin + width + 0.02, label .. "the staves end inside the line")
  end
  local braces, ends = P.symbols(last, 0xE000), P.symbols(last, 0xE003, 0xE004)
  T.equal(#braces, sign == "brace" and 1 or 0, label .. "braces")
  T.equal(#ends, sign == "bracket" and 2 or 0, label .. "ends of a bracket")
  local lines, strokes = 0, 0
  for _, r in ipairs(last.rules) do
    if r.y2 - r.y1 > top - bottom - 0.01 and r.x2 < left + 0.5 * space then
      if r.x1 > left - 0.05 * space then
        lines = lines + 1
        T.near((r.x2 - r.x1) / space, thin, 0.01, label .. "thickness of the line")
        T.near((r.y2 - top) / space, 0, 0.08, label .. "top of the line")
        T.near((bottom - r.y1) / space, 0, 0.08, label .. "bottom of the line")
      else
        strokes = strokes + 1
        T.near(r.x1, margin, 0.05, label .. "the bracket starts at the margin")
        T.near((r.x2 - r.x1) / space, thick, 0.01, label .. "thickness of the bracket")
        T.near((left - r.x2) / space, 0.4, 0.02, label .. "the bracket stands off the staves")
        for _, g in ipairs(ends) do
          local _, _, y1, y2 = P.ink(g)
          T.check(y1 < r.y2 and y2 > r.y1, label .. "the ends join the stroke")
          T.check(y1 > top or y2 < bottom, label .. "the ends stand outside the staves")
        end
      end
    end
  end
  T.equal(lines, line and 1 or 0, label .. "lines at the beginning")
  T.equal(strokes, sign == "bracket" and 1 or 0, label .. "strokes of a bracket")
  if sign == "brace" and braces[1] then
    local x1, x2, y1, y2 = P.ink(braces[1])
    local slack = 0.05 -- the outline of Bravura is a little larger than its metadata say
    T.near(x1, margin, slack * space, label .. "the brace starts at the margin")
    T.near((left - x2) / space, 0.3, slack, label .. "the brace stands off the staves")
    T.near(y2, top, 0.003 * (top - bottom), label .. "top of the brace")
    T.near(y1, bottom, 0.003 * (top - bottom), label .. "bottom of the brace")
    T.near((x2 - x1) / space, 1 + 0.2 * #rows, slack, label .. "width of the brace")
  elseif sign == "none" then
    T.near(left, margin, 0.02, label .. "no room without a sign")
  end
end
local verses = {
  { "CantateDo", "Laudatee" }, { "minonovum", "umomnesnunc" },
}
local function heads(row) return P.symbols(row, 0xE0A2, 0xE0A3, 0xE0A4) end
-- which: the staves that have lyrics
local function check_lyrics(rows, n, which, label)
  for i, row in ipairs(rows) do
    local lines = P.lines(row)
    for stanza = 1, 2 do
      local text = lines[stanza] and lines[stanza].text:gsub("[-\u{2010}]", "") or ""
      T.equal(text, which[i] and verses[n][stanza] or "", label .. "stanza " .. stanza .. " under staff " .. i)
    end
    if which[i] then
      -- the first syllable is centred on its vowel, inside the head
      local g, l = lines[1].glyphs, P.ink(heads(row)[1])
      T.check(g[1].x < l + row.space and g[1].x > l - 2 * row.space, label .. "the first syllable is under its note")
      local below = rows[i + 1]
      if below then
        for _, line in ipairs(lines) do T.check(line.y > below.y + 2 * below.space, label .. "above the next staff") end
      end
      for _, r in ipairs(rows[1].rules) do
        for _, glyph in ipairs(row.text) do
          T.check(r.x2 < glyph.x or r.x1 > glyph.x + glyph.width or r.y1 > glyph.y or r.y2 < glyph.y, label .. "group strokes clear the copies")
        end
      end
    end
  end
end
local function score(staves, sign, line, which, label)
  local systems = {}
  for n = 1, 2 do
    local rows = take(staves)
    check_start(rows, sign, line, label .. n .. ": ")
    check_lyrics(rows, n, which, label .. n .. ": ")
    systems[n] = rows
  end
  systems.gap = systems[1][#systems[1]].y - systems[2][1].y
  return systems
end

local first, all = { true }, { true, true, true, true }
score(2, "brace", true, first, "two staves, system ")
local copied = score(4, "bracket", true, all, "four staves, system ")
-- the alto has six heads against the four syllables; the second one is a melisma
do
  local alto = copied[1][2]
  local h, lines = heads(alto), P.lines(alto)
  T.equal(#h, 5, "heads of the alto")
  for i, row in ipairs(copied[1]) do T.equal(#row.curves, i == 2 and 1 or 0, "only the tie of the alto, on staff " .. i) end
  local last = lines[1].glyphs[#lines[1].glyphs]
  T.check(math.abs(last.x - h[5].x) < 3 * alto.space, "the tied note has the fourth syllable")
end
score(2, "bracket", false, first, "two staves with a bracket, system ")
score(4, "bracket", false, first, "four staves with a bracket, system ")
score(2, "none", true, first, "only the line, system ")
do
  -- on a shared staff the lyrics of the second voice stand below those of the first
  for n = 1, 2 do
    local rows = take(2)
    check_start(rows, "none", false, "copies on two staves: ")
    for i, row in ipairs(rows) do
      local lines = P.lines(row)
      T.equal(#lines, 4, "two stanzas for each of two voices")
      for k, line in ipairs(lines) do
        T.equal(line.text:gsub("[-\u{2010}]", ""), verses[n][(k - 1) % 2 + 1], "copies under staff " .. i)
      end
    end
  end
end

-- system-skip
do
  local a = score(2, "brace", true, first, "10pt, system ")
  local b = score(2, "brace", true, first, "24pt, system ")
  T.near(b.gap - a.gap, 14, 0.02, "system-skip between the systems")
  local ab = a[2][2].y - b[1][1].y
  local d = score(2, "brace", true, first, "10pt from the setup, system ")
  local e = score(2, "brace", true, first, "auto in the score, system ")
  T.near(d.gap, a.gap, 0.02, "a setting of the author wins")
  T.near(e.gap, b.gap, 0.02, "24pt by default between systems of several staves")
  local de = d[2][2].y - e[1][1].y
  T.near(ab - de, 14, 0.02, "a given value also surrounds the score, and the default has 10pt there")
  local one, other = { take(1)[1], take(1)[1] }, { take(1)[1], take(1)[1] }
  T.near(one[1].y - one[2].y, other[1].y - other[2].y, 0.02, "the default of one staff is still 10pt")
  for _, row in ipairs { one[1], other[1] } do
    T.near(row.x1, margin, 0.02, "a single staff starts at the margin")
    T.equal(#P.symbols(row, 0xE000, 0xE003, 0xE004), 0, "and has no sign")
  end
end

-- bar-text-distance: whether the stroke passes a hyphen beside it on each of the
-- three gaps between the staves
for _, value in ipairs { 0.25, 0, 3 } do
  local rows = take(4)
  for i = 1, 3 do
    local hyphen
    for _, g in ipairs(rows[i].text) do if g.codes[1] == 0x2D or g.codes[1] == 0x2010 then hyphen = g end end
    local passes, away, near = false, math.huge, 0
    for _, row in ipairs(rows) do
      for _, r in ipairs(row.rules) do
        local gap = math.max(hyphen.x - r.x2, r.x1 - hyphen.x - hyphen.width) / row.space
        if r.x1 > row.x1 + 5 * row.space and r.x2 - r.x1 < 0.3 * row.space and gap < 1.5 and r.y2 - r.y1 > 0.5 * row.space and r.y2 < rows[1].y + 2.1 * row.space and r.y1 > rows[4].y - 2.1 * row.space then
          near, away = near + 1, math.min(away, gap)
          passes = passes or r.y1 < hyphen.y and r.y2 > hyphen.y + hyphen.size / 4
        end
      end
    end
    T.check(near > 0, "strokes beside the hyphen")
    T.equal(passes, away > value, ("bar-text-distance=%s, gap %d, hyphen at %.2f"):format(value, i, away))
  end
end

-- mensurstrich-hides-bars: strokes as high as one staff
do
  local count = {}
  for k, staves in ipairs { 2, 2, 4, 4 } do
    count[k] = 0
    for _, row in ipairs(take(staves)) do
      for _, r in ipairs(row.rules) do
        if math.abs(r.y2 - row.y - 2 * row.space) < 0.1 * row.space and math.abs(row.y - 2 * row.space - r.y1) < 0.1 * row.space
          and r.x2 - r.x1 < 0.3 * row.space and r.x1 > row.x1 + row.space then count[k] = count[k] + 1 end
      end
    end
  end
  T.equal(table.concat(count, " "), "2 0 3 0", "automatic bars at a mensurstrich")
end

-- Seconds: for each value, what stands on each side and that nothing collides
for _, value in ipairs { "upper-left", "lower-left" } do
  local rows = take(2)
  for i, row in ipairs(rows) do
    local label = value .. ", staff " .. i .. ": "
    local s, notes, stems = row.space, heads(row), {}
    for _, r in ipairs(row.rules) do
      if r.x2 - r.x1 < 0.2 * s and r.y2 - r.y1 > 2 * s and r.x1 > row.x1 + s then stems[#stems + 1] = r end
    end
    local function stem_of(g)
      local l, r, b, t = P.ink(g)
      for _, x in ipairs(stems) do
        if math.abs(x.x2 - r) < 0.05 * s and x.y1 > b and x.y1 < t then return "up", x end
        if math.abs(x.x1 - l) < 0.05 * s and x.y2 > b and x.y2 < t then return "down", x end
      end
    end
    -- both voices have the same rhythm: pair their stems in order
    local up, down = {}, {}
    for _, x in ipairs(stems) do
      for _, g in ipairs(notes) do
        local l, r, b, t = P.ink(g)
        if math.abs(x.x2 - r) < 0.05 * s and x.y1 > b and x.y1 < t then up[#up + 1] = { head = g, stem = x } end
        if math.abs(x.x1 - l) < 0.05 * s and x.y2 > b and x.y2 < t then down[#down + 1] = { head = g, stem = x } end
      end
    end
    local function by_x(a, b) return a.stem.x1 < b.stem.x1 end
    table.sort(up, by_x)
    table.sort(down, by_x)
    T.equal(#up .. " " .. #down, i == 1 and "12 12" or "6 6", label .. "stems of both voices")
    for k, high in ipairs(up) do
      local low = down[k] or high
      local left = high.head.x < low.head.x
      if high.head == low.head then
        T.check(i == 1 and k == 12, label .. "only the last unison shares a head")
      elseif high.head.y > low.head.y then
        T.equal(left, value == "upper-left", label .. "the side of the upper note of second " .. k)
        if value == "upper-left" and k ~= 5 then
          T.check(math.abs(high.stem.x1 - low.stem.x1) < 0.25 * s, label .. "the stems of second " .. k .. " nearly align")
        end
      else
        T.check(i == 2 and k == 5 and not left, label .. "crossed voices keep the downward stem on the left")
      end
    end
    for j, g in ipairs(notes) do
      local l, r, b, t = P.ink(g)
      local direction, stem = stem_of(g)
      T.check(direction, label .. "a stem for every head")
      for k, h in ipairs(notes) do
        local l2, r2, b2, t2 = P.ink(h)
        if k > j then
          T.check(l2 > r - 0.02 * s or b2 > t - 0.15 * s or t2 < b + 0.15 * s, label .. "heads apart")
        end
        if k ~= j then
          T.check(stem.x2 < l2 + 0.05 * s or stem.x1 > r2 - 0.05 * s or stem.y1 > t2 - 0.1 * s or stem.y2 < b2 + 0.1 * s, label .. "stems clear the other head")
        end
      end
      local function clear(x1, x2, y1, y2, what)
        T.check(x2 < l + 0.01 or x1 > r - 0.01 or y2 < b or y1 > t, label .. what .. " clear the heads")
      end
      for _, sign in ipairs(P.symbols(row, 0xE260, 0xE261, 0xE262)) do local x1, x2, y1, y2 = P.ink(sign); clear(x1, x2, y1, y2, "accidentals") end
      for _, dot in ipairs(P.symbols(row, 0xE1E7)) do local x1, x2, y1, y2 = P.ink(dot); clear(x1, x2, y1, y2, "dots") end
      for _, flag in ipairs(P.symbols(row, 0xE240)) do
        local x1, x2, y1, y2 = P.ink(flag)
        if math.abs(x1 - r) > 0.2 * s or math.abs(g.y - y1) > s then clear(x1, x2, y1, y2, "flags") end -- not its own head
      end
      for _, curve in ipairs(row.curves) do
        for _, p in ipairs(P.points(curve, 30)) do
          T.check(p.x < l or p.x > r or p.y < b or p.y > t, label .. "curves clear the heads")
        end
      end
    end
    local signs = P.symbols(row, 0xE260, 0xE261, 0xE262)
    T.equal(#signs, i == 1 and 5 or 0, label .. "accidentals")
    for j = 2, #signs do
      local _, r, b, t = P.ink(signs[j - 1])
      local l, _, b2, t2 = P.ink(signs[j])
      T.check(l > r or b > t2 or b2 > t, label .. "accidentals apart")
    end
    for _, sign in ipairs(signs) do
      local near
      for _, g in ipairs(notes) do
        local l = P.ink(g)
        if not near and math.abs(g.y - sign.y) < 0.1 * s and l > sign.x then near = l end
      end
      T.check(near and near - select(2, P.ink(sign)) < 2.7 * s, label .. "an accidental at the height of its note")
    end
    local dots = P.symbols(row, 0xE1E7)
    T.equal(#dots, i == 1 and 4 or 2, label .. "dots")
    for j = 1, #dots, 2 do
      if value == "upper-left" then
        T.check(math.abs(dots[j].y - dots[j + 1].y) > 0.9 * s, label .. "the dots of two voices in different spaces")
        T.near(dots[j].x, dots[j + 1].x, 0.02, label .. "the dots in one column")
      end
    end
  end
end
-- Copies without slurs
for _, case in ipairs { { 4, "0 0 0 0" }, { 2, "0 0" }, { 4, "0 1 0 0" } } do
  local rows, count = take(case[1]), {}
  for i, row in ipairs(rows) do
    count[i] = #row.curves
    T.check(#P.lines(row) >= 2, "the staff has its copies")
  end
  T.equal(table.concat(count, " "), case[2], "curves under copied lyrics")
end
check_start(take(4), "brace", true, "a brace on four staves: ")
check_start(take(2), "brace", true, "auto on two staves: ")
T.equal(at, #pdf, "every row was read")
T.finish("choir, " .. arg[2])
