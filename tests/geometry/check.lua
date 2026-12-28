-- Measures the bars and the flex in the PDF itself, without the package's own
-- report. Usage: texlua check.lua (bars|widths) file.pdf file.bbox [style] [staff size]
local P = dofile((os.getenv("UTQUEANT_ROOT") or ".") .. "/tests/pdf.lua")
local T = dofile(P.root .. "/tests/lib.lua")
local kind, pdf_name, bbox_name, style, size = arg[1], arg[2], arg[3], arg[4] or "gregorio", tonumber(arg[5] or 18)
local tolerance = 0.05 -- pt (TeX points)
local bp = 72.27 / 72

local space = size / 4
local staves = P.systems(pdf_name)
for i, staff in ipairs(staves) do
  staff.strokes = P.strokes(staff)
  T.near(staff.height, size, tolerance, "height of staff " .. i)
end

-- flex signs, from pdftotext -bbox
local height, flexes, text_page = 0, {}, 0
for line in T.read(bbox_name):gmatch("[^\n]+") do
  local h = line:match('<page width="[%d.]+" height="([%d.]+)"')
  if h then height, text_page = tonumber(h), text_page + 1 end
  local x1, y1, x2, y2 = line:match('<word xMin="([%d.]+)" yMin="([%d.]+)" xMax="([%d.]+)" yMax="([%d.]+)">†</word>')
  if x1 then
    flexes[#flexes + 1] = { x = (x1 + x2) / 2 * bp, y = (height - (y1 + y2) / 2) * bp, page = text_page }
  end
end

local function flex_of(staff)
  local found = {}
  for _, f in ipairs(flexes) do
    if f.page == staff.page and f.y < staff.y and staff.y - f.y < 7 * space then found[#found + 1] = f end
  end
  return found
end

local function centre(staff, first, last)
  return (staff.strokes[first or 1].x1 + staff.strokes[last or #staff.strokes].x2) / 2
end

if kind == "bars" then
  local compact = style == "compact"
  local expected = {
    { "minimis", compact and 1.75 or 2.25, compact and 2.25 or 2.75 }, { "minima", 1.2, 2.8 },
    { "minor", compact and -1 or -1.5, compact and 1 or 1.5 }, { "maior", -2, 2 }, { "finalis", -2, 2, 2 },
    { "dominican(1)", -2, -0.5 }, { "dominican(2)", -2.5, -1 }, { "dominican(7)", 1, 2.5 },
    { "dominican(8)", 0.5, 2 }, { "final", -2, 2, 2 },
  }
  T.equal(#staves, #expected, "number of staves")
  T.equal(#flexes, #expected, "number of flex signs")
  for i, e in ipairs(expected) do
    local staff = staves[i]
    if staff and T.equal(#staff.strokes, e[4] or 1, "strokes of " .. e[1]) then
      for _, stroke in ipairs(staff.strokes) do
        T.near(stroke.y1 - staff.y, e[2] * space, tolerance, e[1] .. ": lower end")
        T.near(stroke.y2 - staff.y, e[3] * space, tolerance, e[1] .. ": upper end")
      end
      local found = flex_of(staff)
      if T.equal(#found, 1, "flex signs under " .. e[1]) then
        T.near(found[1].x, centre(staff), tolerance, e[1] .. ": flex centred on the bar")
      end
    end
  end
else
  -- widths.tex sets the phrase in three widths: 3 scores, each ending with a
  -- finalis. What is furthest to the right must end exactly at the margin,
  -- or one space before it if it is a note.
  local widths, score = { 160, 62, 45 }, 1
  local head = 0xE0A4
  T.equal(#flexes, 3, "one flex sign per width")
  local places = {}
  for i, staff in ipairs(staves) do
    local name = ("width %s mm, staff %d"):format(widths[score] or "?", i)
    local strokes, heads = staff.strokes, P.symbols(staff, head)
    local edge = 0
    for _, stroke in ipairs(strokes) do edge = math.max(edge, stroke.x2) end
    for _, g in ipairs(staff.text) do edge = math.max(edge, (select(2, P.text_edges(g)))) end
    -- a line without a bar at its end keeps 1 space after the last note
    if #heads > 0 then
      local right = heads[#heads].x + heads[#heads].width
      if not strokes[1] or strokes[#strokes].x1 < right then edge = math.max(edge, right + space) end
    end
    T.near(edge, staff.x2, tolerance, name .. ": the music ends with the staff")
    local last = strokes[#strokes]
    local finalis = last and #strokes > 1 and last.x1 - strokes[#strokes - 1].x2 < space
    local found = flex_of(staff)
    if #found == 1 then
      -- the annotated bar is the one closest to the flex
      local best
      for _, stroke in ipairs(strokes) do
        local d = math.abs((stroke.x1 + stroke.x2) / 2 - found[1].x)
        if not best or d < best then best, staff.bar = d, stroke end
      end
      T.near(best, 0, tolerance, "flex centred in staff " .. i)
      -- in the middle of the line, at the margin, and in the next system
      local before, after = 0, 0
      for _, h in ipairs(heads) do
        if h.x < staff.bar.x1 then before = before + 1 else after = after + 1 end
      end
      if score == 2 then
        T.equal(after, 0, name .. ": the annotated bar ends the line")
        for _, g in ipairs(staff.text) do
          if g.codes[1] == 0x2020 then
            T.near((select(2, P.text_edges(g))), staff.x2, tolerance, name .. ": the flex ends at the margin")
          end
        end
      else
        T.check(before > 0 and after > 0, name .. ": the annotated bar is inside the line")
        if score == 3 then T.check(i > 4, name .. ": the annotated bar is not on the first system") end
      end
      places[#places + 1] = ("staff %d, %.1f pt from the margin"):format(i, staff.x2 - staff.bar.x2)
    end
    if finalis then
      T.near(last.x2, staff.x2, tolerance, name .. ": the finalis ends the staff")
      score = score + 1
    else
      T.near(staff.x2 - staff.x1, widths[score] * 72.27 / 25.4, tolerance, name .. ": justified")
    end
  end
  T.equal(score, 4, "every score ends with its finalis")
  T.equal(#places, 3, "annotated bars found")
  print("  " .. table.concat(places, "; "))
end
T.finish("geometry " .. kind .. " " .. style .. " " .. size .. "pt")
