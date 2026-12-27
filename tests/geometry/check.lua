-- Measures the bars and the flex in the PDF itself, without the package's own
-- report. Usage: texlua check.lua (bars|widths) file.pdf file.bbox [style] [staff size]
local T = dofile((os.getenv("UTQUEANT_ROOT") or ".") .. "/tests/lib.lua")
local kind, pdf_name, bbox_name, style, size = arg[1], arg[2], arg[3], arg[4] or "gregorio", tonumber(arg[5] or 18)
local tolerance = 0.05 -- pt (TeX points)
local bp = 72.27 / 72

-- Filled rectangles and stroked lines (LuaTeX draws thin rules that way) of
-- every uncompressed page stream, as rectangles in TeX points.
local rules, page = {}, 0
for stream in T.read(pdf_name):gmatch("stream\r?\n(.-)endstream") do
  if stream:find("%sre%s") or stream:find("%sl%s+S%s") then
    page = page + 1
    local x, y, stack, numbers = 0, 0, {}, {}
    local width, from, to = 1
    for token in stream:gmatch("%S+") do
      local value = tonumber(token)
      if value then
        numbers[#numbers + 1] = value
      else
        local n = #numbers
        if token == "q" then stack[#stack + 1] = { x, y }
        elseif token == "Q" then x, y = table.unpack(table.remove(stack))
        elseif token == "cm" then x, y = x + numbers[n - 1], y + numbers[n]
        elseif token == "w" then width = numbers[n]
        elseif token == "m" then from = { numbers[n - 1], numbers[n] }
        elseif token == "l" then to = { numbers[n - 1], numbers[n] }
        elseif token == "S" and from and to then
          local dx = from[1] == to[1] and width / 2 or 0
          local dy = from[2] == to[2] and width / 2 or 0
          rules[#rules + 1] = {
            x1 = (x + math.min(from[1], to[1]) - dx) * bp, x2 = (x + math.max(from[1], to[1]) + dx) * bp,
            y1 = (y + math.min(from[2], to[2]) - dy) * bp, y2 = (y + math.max(from[2], to[2]) + dy) * bp, page = page,
          }
        elseif token == "re" then
          local rx, ry, w, h = numbers[n - 3], numbers[n - 2], numbers[n - 1], numbers[n]
          if h < 0 then ry, h = ry + h, -h end
          rules[#rules + 1] = { x1 = (x + rx) * bp, x2 = (x + rx + w) * bp, y1 = (y + ry) * bp, y2 = (y + ry + h) * bp, page = page }
        end
        numbers = {}
      end
    end
  end
end

local space = size / 4
local lines, uprights = {}, {}
for _, r in ipairs(rules) do
  local w, h = r.x2 - r.x1, r.y2 - r.y1
  if w > 5 * space and h < 0.3 * space then lines[#lines + 1] = r
  elseif h > w or w < 0.7 * space and h > 0.4 * space then uprights[#uprights + 1] = r end
end
T.check(#lines > 0 and #lines % 5 == 0, "the staff lines come in fives: " .. #lines)
table.sort(lines, function(a, b)
  if a.page ~= b.page then return a.page < b.page end
  return a.y1 > b.y1
end)
local staves = {}
for i = 1, #lines, 5 do
  local top, middle, bottom = lines[i], lines[i + 2], lines[i + 4]
  local staff = { y = (middle.y1 + middle.y2) / 2, page = middle.page, strokes = {}, x2 = middle.x2 }
  T.near((top.y1 + top.y2) / 2 - (bottom.y1 + bottom.y2) / 2, size, tolerance, "height of staff " .. #staves + 1)
  staves[#staves + 1] = staff
end
for _, r in ipairs(uprights) do
  for _, staff in ipairs(staves) do
    if staff.page == r.page and math.abs((r.y1 + r.y2) / 2 - staff.y) < 4 * space then
      staff.strokes[#staff.strokes + 1] = r
    end
  end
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
    if f.page == staff.page and f.y > staff.y and f.y - staff.y < 6 * space then found[#found + 1] = f end
  end
  return found
end

local function centre(staff, first, last)
  return (staff.strokes[first or 1].x1 + staff.strokes[last or #staff.strokes].x2) / 2
end

if kind == "bars" then
  local compact = style == "compact"
  local expected = {
    { "minimis", compact and 1.75 or 2.25, compact and 2.25 or 2.75 }, { "minima", 1.5, 2.5 },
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
      if T.equal(#found, 1, "flex signs over " .. e[1]) then
        T.near(found[1].x, centre(staff), tolerance, e[1] .. ": flex centred on the bar")
      end
    end
  end
else
  T.equal(#flexes, 3, "one flex sign per width")
  local places = {}
  for i, staff in ipairs(staves) do
    local found = flex_of(staff)
    if #found == 1 then
      -- the annotated bar is the one closest to the flex
      local best
      for _, stroke in ipairs(staff.strokes) do
        local d = math.abs((stroke.x1 + stroke.x2) / 2 - found[1].x)
        if not best or d < best then best, staff.bar = d, stroke end
      end
      T.near(best, 0, tolerance, "flex centred in staff " .. i)
      T.check(found[1].x < staff.x2, "the flex stays inside the staff")
      staff.number = i
      places[#places + 1] = ("staff %d, %.1f pt from the margin"):format(i, staff.x2 - staff.bar.x2)
    end
  end
  T.equal(#places, 3, "annotated bars found")
  print("  " .. table.concat(places, "; "))
end
T.finish("geometry " .. kind .. " " .. style .. " " .. size .. "pt")
