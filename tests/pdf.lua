-- Reads rules, glyphs and curved shapes from the pages of an uncompressed PDF made by LuaTeX,
-- so that the tests can measure the result without the package's own report.
-- The document must set \pdfvariable compresslevel=0 and objcompresslevel=0.
-- Positions are in TeX points, from the bottom left corner of the page.
local T = dofile((os.getenv("UTQUEANT_ROOT") or ".") .. "/tests/lib.lua")
local json = require("utqueant.json") -- before kpse changes the search path
local P = { root = T.root }
local bp = 72.27 / 72

local function utf16(hex)
  local out, i = {}, 1
  while i < #hex do
    local code = tonumber(hex:sub(i, i + 3), 16)
    i = i + 4
    if code >= 0xD800 and code < 0xDC00 then
      code = 0x10000 + (code - 0xD800) * 0x400 + tonumber(hex:sub(i, i + 3), 16) - 0xDC00
      i = i + 4
    end
    out[#out + 1] = code
  end
  return out
end

-- The PDF gives no characters for the symbols of a music font, only glyph
-- numbers, so their names come from the font file. ink: { left, bottom, right,
-- top } in ems, also from the font file and not from its metadata.
-- names: those of the glyphs in the font.
local function music_characters(name)
  kpse.set_program_name("luatex")
  local path = name == "greextra" and kpse.find_file("greextra.ttf", "truetype fonts")
    or kpse.find_file(name .. ".otf", "opentype fonts")
  local file = assert(fontloader.open(assert(path)))
  local chars, ink, names = {}, {}, {}
  for unicode, glyph in pairs(file.map.map) do
    if unicode >= 0xE000 and unicode < 0xF400 then
      names[glyph] = file.glyphs[glyph].name
      chars[glyph], ink[glyph] = { unicode }, {}
      for i, value in ipairs(file.glyphs[glyph].boundingbox) do ink[glyph][i] = value / file.units_per_em end
    end
  end
  fontloader.close(file)
  return chars, ink, names
end

-- The character and the ink of a symbol of a music font, by its code: { code }, ink
function P.font_ink(name, code)
  local chars, ink = music_characters(name)
  for glyph, char in pairs(chars) do if char[1] == code then return char, ink[glyph] end end
end

-- Codes and advance widths (in thousandths) of a font with two-byte codes.
local function read_font(objects, number)
  local body = objects[number]
  local name = body:match("/BaseFont /[^+%s]*%+?(%S+)")
  local font = { name = name, chars = {}, widths = {} }
  local map = body:match("/ToUnicode (%d+) 0 R")
  local descendant = body:match("/DescendantFonts %[ *(%d+) 0 R")
  if not map or not descendant then return font end
  for code, text in objects[map]:gmatch("<(%x%x%x%x)> <(%x+)>") do
    font.chars[tonumber(code, 16)] = utf16(text)
  end
  if name == "Bravura" or name == "Leland" then
    font.chars, font.ink = music_characters(name)
    font.music = true
  elseif name == "greextra" then -- the signs, whose codes are private too
    local _
    _, font.ink, font.names = music_characters(name)
    font.chars = {}
  end
  local widths = objects[objects[descendant]:match("/W (%d+) 0 R")]
  for first, list in widths:match("%[(.*)%]"):gmatch("(%d+) %[([^%]]*)%]") do
    local code = tonumber(first)
    for width in list:gmatch("%S+") do
      font.widths[code] = tonumber(width)
      code = code + 1
    end
  end
  return font
end

-- Operators that change the graphics state, or the clipping path.
local state_operators = {}
for operator in ("w J j M d ri i gs CS cs SC SCN sc scn G g RG rg K k W W* Tc Tw Tz TL Tr Ts"):gmatch("%S+") do
  state_operators[operator] = true
end

-- One page: a list of { kind = "rule", x1, x2, y1, y2 } and
-- { kind = "glyph", codes, x, y, width, size, font, name,
-- glyph, colour } and { kind = "curve", outer,
-- inner }, in drawing order. A curve is a filled shape between two Bézier
-- curves, both given from left to right as eight coordinates. A filled shape with
-- straight sides is { kind = "polygon", corners = { { x, y }, ... }, x1, x2, y1, y2 }, with
-- hole = { corners, x1, ... } if there is one in it, drawn in the other direction.
-- items.leaks has
-- the operators that change the state for the rest of the page: those outside
-- every q ... Q, except for the moves of the origin.
local function read_page(stream, fonts, page)
  local items = { leaks = {} }
  local x, y, stack, numbers = 0, 0, {}, {}
  local line_width, from, to, font, size, pen_x, pen_y = 1
  local position = 1
  local path -- since the last "m": { operators, segments }
  local actual -- a text for the glyphs that follow: { text, first }
  local colour -- the last one set for filling, as its numbers
  local function curve()
    local edges = {}
    for i, s in ipairs(path.segments) do
      edges[i] = {}
      for k = 1, 8, 2 do
        local j = i == 1 and k or 8 - k -- the second edge is drawn backwards
        edges[i][k], edges[i][k + 1] = (x + s[j]) * bp, (y + s[j + 1]) * bp
      end
    end
    items[#items + 1] = { kind = "curve", page = page, outer = edges[1], inner = edges[2], operators = path.operators, colour = colour }
  end
  local function polygon()
    local function loop(corners)
      local item = { kind = "polygon", page = page, corners = {}, x1 = math.huge, x2 = -math.huge, y1 = math.huge, y2 = -math.huge }
      local area = 0
      for i, corner in ipairs(corners) do
        local cx, cy = (x + corner[1]) * bp, (y + corner[2]) * bp
        item.corners[i] = { cx, cy }
        item.x1, item.x2, item.y1, item.y2 = math.min(item.x1, cx), math.max(item.x2, cx), math.min(item.y1, cy), math.max(item.y2, cy)
        local after = corners[i + 1] or corners[1]
        area = area + corner[1] * after[2] - after[1] * corner[2]
      end
      return item, area
    end
    local item, area = loop(path.corners)
    if path.hole then
      local other
      item.hole, other = loop(path.hole)
      assert(area * other < 0, "a hole has the direction of its shape, so it would be filled")
    end
    items[#items + 1] = item
  end
  local function rule(x1, x2, y1, y2)
    items[#items + 1] = {
      kind = "rule", page = page,
      x1 = (x + x1) * bp, x2 = (x + x2) * bp, y1 = (y + y1) * bp, y2 = (y + y2) * bp,
    }
  end
  while true do
    position = stream:find("%S", position)
    if not position then break end
    local token = stream:match("^%b[]", position) or stream:match("^[^%s%[]+", position) or stream:sub(position, position)
    position = position + #token
    local value, n = tonumber(token), #numbers
    if value then
      numbers[n + 1] = value
    elseif token:sub(1, 1) == "[" then
      if font and stream:match("^%s*TJ", position) then
        for sign, content in token:gmatch("([<%-%d])([^<>%s%]]*)") do
          if sign == "<" then
            for code in content:gmatch("%x%x%x%x") do
              code = tonumber(code, 16)
              local width = (font.widths[code] or 0) * size / 1000
              items[#items + 1] = {
                kind = "glyph", page = page, music = font.music, codes = font.chars[code] or {}, size = size * bp,
                x = (x + pen_x) * bp, y = (y + pen_y) * bp, width = width * bp, ink = font.ink and font.ink[code],
                font = font.name, name = font.names and font.names[code], glyph = code, colour = colour,
              }
              pen_x = pen_x + width
            end
          else
            pen_x = pen_x - tonumber(sign .. content) * size / 1000
          end
        end
      end
      numbers = {}
    else
      local moved = token == "cm" and table.concat(numbers, " ", n - 5, n - 2) ~= "1 0 0 1"
      if #stack == 0 and (state_operators[token] or moved) then
        items.leaks[#items.leaks + 1] = token
      end
      if token == "q" then stack[#stack + 1] = { x, y, colour }
      elseif token == "Q" then x, y, colour = table.unpack(table.remove(stack))
      elseif token == "cm" then x, y = x + numbers[n - 1], y + numbers[n]
      elseif token == "rg" then colour = table.concat(numbers, " ", n - 2, n)
      elseif token == "g" then colour = tostring(numbers[n])
      elseif token == "w" then line_width = numbers[n]
      elseif token == "m" then
        from = { numbers[n - 1], numbers[n] }
        if path and path.operators:find("^m [l ]+h $") then path.hole, path.last = { from }, from
        else path = { operators = "", segments = {}, corners = { from }, last = from } end
      elseif token == "c" and path then
        local segment = { path.last[1], path.last[2], table.unpack(numbers, n - 5, n) }
        path.segments[#path.segments + 1] = segment
        path.last = { numbers[n - 1], numbers[n] }
      elseif token == "f" and path and #path.segments > 0 then
        curve()
        path = nil
      elseif token == "f" and path and path.operators:find("^m [l ]+h [ml ]*h? ?$") then
        polygon()
        path = nil
      elseif token == "l" then
        to = { numbers[n - 1], numbers[n] }
        if path then
          local corners = path.hole or path.corners
          path.last, corners[#corners + 1] = to, to
        end
      elseif token == "S" and from and to then -- LuaTeX strokes thin rules
        local dx = from[1] == to[1] and line_width / 2 or 0
        local dy = from[2] == to[2] and line_width / 2 or 0
        rule(math.min(from[1], to[1]) - dx, math.max(from[1], to[1]) + dx,
          math.min(from[2], to[2]) - dy, math.max(from[2], to[2]) + dy)
      elseif token == "re" then
        local rx, ry, w, h = numbers[n - 3], numbers[n - 2], numbers[n - 1], numbers[n]
        rule(rx, rx + w, math.min(ry, ry + h), math.max(ry, ry + h))
      elseif token:match("^<%x+>>>$") and stream:match("^%s*BDC", position)
        and stream:sub(math.max(1, position - #token - 30), position - #token - 1):find("/ActualText", 1, true) then -- not /Alt, that of a score
        actual = { text = utf16(token:match("%x+"):sub(5)), first = #items + 1 }
      elseif token == "EMC" and actual then -- the last glyph gets the text, and the others nothing
        for i = actual.first, #items do items[i].codes, items[i].sign = {}, true end
        items[#items].codes = actual.text
        actual = nil
      elseif token:match("^/F%d+$") then font = fonts[token]
      elseif token == "Tf" then size = numbers[n]
      elseif token == "Tm" then pen_x, pen_y = numbers[n - 1], numbers[n]
      end
      if path then path.operators = path.operators .. token .. " " end
      if token:sub(1, 1) ~= "/" then numbers = {} end
    end
  end
  assert(#stack == 0, "the page does not restore its graphics state")
  return items
end

-- The systems of a document, in drawing order. A system starts with its five
-- staff lines; what is drawn up to the next one belongs to it:
-- { page, x1, x2, y (centre line), space, rules, music, text, curves, polygons }. The list
-- has the leaks of all pages too, as in read_page.
function P.systems(name)
  local objects, pages, fonts = {}, {}, {}
  for number, body in T.read(name):gmatch("(%d+) 0 obj(.-)endobj") do
    objects[number] = body
    local contents = body:find("/Type /Page ", 1, true) and body:match("/Contents (%d+) 0 R")
    if contents then pages[#pages + 1] = contents end
  end
  for _, body in pairs(objects) do
    for label, number in body:gmatch("(/F%d+) (%d+) 0 R") do
      if not fonts[label] and objects[number] then fonts[label] = read_font(objects, number) end
    end
  end
  local systems = { leaks = {} }
  for page, contents in ipairs(pages) do
    local items = read_page(objects[contents]:match("stream\r?\n(.-)endstream"), fonts, page)
    table.move(items.leaks, 1, #items.leaks, #systems.leaks + 1, systems.leaks)
    local system
    local i = 1
    while i <= #items do
      local first, count = items[i], 0
      if first.kind == "rule" and first.x2 - first.x1 > 10 * (first.y2 - first.y1) then
        for j = i, i + 4 do
          local r = items[j]
          if not r or r.kind ~= "rule" or math.abs(r.x1 - first.x1) > 0.01 or math.abs(r.x2 - first.x2) > 0.01 then break end
          count = count + 1
        end
      end
      local ys = {}
      if count == 5 then
        for j = 0, 4 do ys[j + 1] = (items[i + j].y1 + items[i + j].y2) / 2 end
        table.sort(ys)
      end
      -- five ledger lines are narrower than they are high
      if ys[5] and first.x2 - first.x1 > ys[5] - ys[1] then
        system = {
          page = page, x1 = first.x1, x2 = first.x2, y = ys[3], height = ys[5] - ys[1], space = (ys[5] - ys[1]) / 4,
          rules = {}, music = {}, text = {}, curves = {}, polygons = {},
        }
        systems[#systems + 1] = system
        i = i + 5
      else
        if system then
          local list = first.kind == "rule" and system.rules or first.kind == "curve" and system.curves or first.kind == "polygon" and system.polygons
            or first.music and system.music or system.text
          list[#list + 1] = first
        end
        i = i + 1
      end
    end
  end
  return systems
end

-- All pages of a document: { page, items, text }, with P.lines(page) usable on each.
function P.pages(name)
  local objects, pages, fonts = {}, {}, {}
  for number, body in T.read(name):gmatch("(%d+) 0 obj(.-)endobj") do
    objects[number] = body
    local contents = body:find("/Type /Page ", 1, true) and body:match("/Contents (%d+) 0 R")
    if contents then pages[#pages + 1] = contents end
  end
  for _, body in pairs(objects) do
    for label, number in body:gmatch("(/F%d+) (%d+) 0 R") do
      if not fonts[label] and objects[number] then fonts[label] = read_font(objects, number) end
    end
  end
  local out = { leaks = {} }
  for page, contents in ipairs(pages) do
    local items = read_page(objects[contents]:match("stream\r?\n(.-)endstream"), fonts, page)
    table.move(items.leaks, 1, #items.leaks, #out.leaks + 1, out.leaks)
    local text = {}
    for _, item in ipairs(items) do
      if item.kind == "glyph" and not item.music then text[#text + 1] = item end
    end
    out[page] = { page = page, items = items, text = text }
  end
  return out
end

-- Melisma extenders: thin horizontal rules on a lyric baseline below the staff.
function P.is_extender(system, r)
  local w, h = r.x2 - r.x1, r.y2 - r.y1
  return w > h and h < 0.11 * system.space and r.y1 < system.y - 2 * system.space
end

-- Bar strokes of a system, from left to right.
function P.strokes(system)
  local found = {}
  for _, r in ipairs(system.rules) do
    local w, h = r.x2 - r.x1, r.y2 - r.y1
    if h > w or w < 0.7 * system.space and h > 0.4 * system.space then found[#found + 1] = r end
  end
  table.sort(found, function(a, b) return a.x1 < b.x1 end)
  return found
end

-- Strokes less than a space apart are one bar; so is a virgula, and dots do not
-- count: { x1, x2, y1, y2 }
function P.bars(system)
  local bars = {}
  local pieces = P.strokes(system)
  for _, g in ipairs(P.symbols(system, 0xE4CE)) do
    local x1, x2, y1, y2 = P.ink(g)
    pieces[#pieces + 1] = { x1 = x1, x2 = x2, y1 = y1, y2 = y2 }
  end
  table.sort(pieces, function(a, b) return a.x1 < b.x1 end)
  for _, r in ipairs(pieces) do
    local last = bars[#bars]
    if last and r.x1 - last.x2 < system.space then
      last.x2 = r.x2
    else
      bars[#bars + 1] = { x1 = r.x1, x2 = r.x2, y1 = r.y1, y2 = r.y2 }
    end
  end
  return bars
end

-- Points along both edges of a curve: { x, y, t }, the outer edge first.
function P.points(curve, count)
  local points = {}
  for _, e in ipairs { curve.outer, curve.inner } do
    for i = 0, count do
      local t = i / count
      local a, b, c, d = (1 - t) ^ 3, 3 * (1 - t) ^ 2 * t, 3 * (1 - t) * t ^ 2, t ^ 3
      points[#points + 1] = { x = a * e[1] + b * e[3] + c * e[5] + d * e[7], y = a * e[2] + b * e[4] + c * e[6] + d * e[8], t = t }
    end
  end
  return points
end

-- The distance from a point to a polygon: 0 inside it.
function P.polygon_distance(polygon, x, y)
  local best, inside = math.huge, false
  for i, a in ipairs(polygon.corners) do
    local b = polygon.corners[i + 1] or polygon.corners[1]
    local dx, dy = b[1] - a[1], b[2] - a[2]
    local t = math.min(math.max(((x - a[1]) * dx + (y - a[2]) * dy) / math.max(dx * dx + dy * dy, 1e-12), 0), 1)
    best = math.min(best, math.sqrt((a[1] + t * dx - x) ^ 2 + (a[2] + t * dy - y) ^ 2))
    if (a[2] > y) ~= (b[2] > y) and x < a[1] + (y - a[2]) / dy * dx then inside = not inside end
  end
  return inside and 0 or best
end

-- Edges of the ink of a music glyph: x1, x2, y1, y2.
function P.ink(g)
  return g.x + g.ink[1] * g.size, g.x + g.ink[3] * g.size, g.y + g.ink[2] * g.size, g.y + g.ink[4] * g.size
end

-- Edges of a glyph of a text: its ink if it is a sign of the font greextra, which
-- is placed by it, or else its advance width.
function P.text_edges(g)
  if g.sign and g.ink then return P.ink(g) end
  return g.x, g.x + g.width
end

-- What the font file of a glyph of a text says, in ems: its ink { left, bottom,
-- right, top }, the height of the capital V, and the slant of the font.
local text_fonts = {}
function P.text_font(g)
  local font = text_fonts[g.font]
  if not font then
    kpse.set_program_name("luatex")
    local path = kpse.find_file(g.font .. ".otf", "opentype fonts") or kpse.find_file(g.font:lower() .. ".otf", "opentype fonts")
    font = assert(fontloader.open(assert(path, g.font)))
    text_fonts[g.font] = font
  end
  local ink = {}
  for i, value in ipairs(font.glyphs[g.glyph].boundingbox) do ink[i] = value / font.units_per_em end
  local capital = font.glyphs[font.map.map[0x56]].boundingbox[4] / font.units_per_em
  return ink, capital, -math.tan(math.rad(font.italicangle or 0))
end

-- Heads, accidentals and the clefs of the changes, with their SMuFL names.
P.signs = {
  [0xE260] = "accidentalFlat", [0xE261] = "accidentalNatural", [0xE262] = "accidentalSharp",
  [0xE263] = "accidentalDoubleSharp", [0xE264] = "accidentalDoubleFlat",
  [0xE0A0] = "noteheadDoubleWhole", [0xE0A1] = "noteheadDoubleWholeSquare", [0xE0A4] = "noteheadBlack",
  [0xE0F5] = "noteheadParenthesisLeft", [0xE0F6] = "noteheadParenthesisRight",
  [0xE07A] = "gClefChange", [0xE07B] = "cClefChange", [0xE07C] = "fClefChange",
}

-- For a music font: a function (glyph, space, x, y) that gives the distance
-- from a point to the ink of one of those signs. The ink is the box from the
-- font file without the corners that the font's metadata declare empty.
function P.glyph_distance(name)
  local anchors
  kpse.set_program_name("luatex")
  for _, file in ipairs { name .. ".json", name:lower() .. "_metadata.json" } do
    local path = kpse.find_file(file, "tex")
    if path then anchors = json.decode(T.read(path)).glyphsWithAnchors end
  end
  return function(g, space, x, y)
    local x1, x2, y1, y2 = P.ink(g)
    local cut = anchors[P.signs[g.codes[1]]] or {}
    local nw, ne, sw, se = cut.cutOutNW, cut.cutOutNE, cut.cutOutSW, cut.cutOutSE
    local places = { x1, x2 }
    for _, corner in pairs { nw = nw, ne = ne, sw = sw, se = se } do places[#places + 1] = g.x + corner[1] * space end
    table.sort(places)
    local best = math.huge
    for i = 1, #places - 1 do -- vertical slices of the ink
      local left, right = places[i], places[i + 1]
      local middle, top, bottom = ((left + right) / 2 - g.x) / space, y2, y1
      if nw and middle < nw[1] then top = math.min(top, g.y + nw[2] * space) end
      if ne and middle > ne[1] then top = math.min(top, g.y + ne[2] * space) end
      if sw and middle < sw[1] then bottom = math.max(bottom, g.y + sw[2] * space) end
      if se and middle > se[1] then bottom = math.max(bottom, g.y + se[2] * space) end
      if right > left then
        local dx, dy = math.max(left - x, x - right, 0), math.max(bottom - y, y - top, 0)
        best = math.min(best, math.sqrt(dx * dx + dy * dy))
      end
    end
    return best
  end
end

-- Music glyphs with one of the given codes, from left to right.
function P.symbols(system, ...)
  local wanted, found = {}, {}
  for _, code in ipairs { ... } do wanted[code] = true end
  for _, g in ipairs(system.music) do
    if wanted[g.codes[1]] then found[#found + 1] = g end
  end
  table.sort(found, function(a, b) return a.x < b.x end)
  return found
end

-- The text of a system by baseline, from top to bottom:
-- { y, text, chars = { { glyph, index, count } } }, without spaces.
function P.lines(system)
  local lines = {}
  for _, g in ipairs(system.text) do
    local line
    for _, l in ipairs(lines) do
      if math.abs(l.y - g.y) < 0.05 then line = l end
    end
    if not line then
      line = { y = g.y, glyphs = {} }
      lines[#lines + 1] = line
    end
    line.glyphs[#line.glyphs + 1] = g
  end
  table.sort(lines, function(a, b) return a.y > b.y end)
  for _, line in ipairs(lines) do
    table.sort(line.glyphs, function(a, b) return a.x < b.x end)
    line.chars = {}
    local text = {}
    for _, g in ipairs(line.glyphs) do
      for i, code in ipairs(g.codes) do
        line.chars[#line.chars + 1] = { glyph = g, index = i, count = #g.codes }
        text[#text + 1] = utf8.char(code)
      end
    end
    line.text = table.concat(text)
  end
  return lines
end

return P
