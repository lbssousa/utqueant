-- utqueant/symbols.lua: chord symbols: how they are read, spelled and placed.
-- Part of uTqueanT. Copyright (C) 2026 Laercio de Sousa.
-- SPDX-License-Identifier: GPL-3.0-or-later

--
-- A symbol is { text, root, quality, bass }, as in Am7/C. The quality has one spelling
-- for all the ways to write it: a base and, in parentheses, the degrees that are altered
-- or added, as in 7(b9,#11). N.C. has only none = true. A symbol that is not recognised has
-- only its text. Here accidentals are # and b; the page has the signs of the music font.

local slur = require("utqueant.slur")
local M = {}

-- The spellings of each base. The ways to write a degree follow, see degrees.
local bases = {
  [""] = { "" },
  m = { "m", "min", "-" },
  dim = { "dim", "°", "o" },
  aug = { "aug", "+" },
  ["5"] = { "5" },
  sus2 = { "sus2" }, sus4 = { "sus4", "sus" },
  ["6"] = { "6" }, m6 = { "m6", "min6", "-6" },
  ["6/9"] = { "6/9", "69" }, ["m6/9"] = { "m6/9", "m69" },
  ["7"] = { "7" }, m7 = { "m7", "min7", "-7" },
  ["7M"] = { "7M", "M7", "maj7" },
  m7M = {}, -- below
  dim7 = { "dim7", "°7", "o7" },
  ["7sus4"] = { "7sus4", "7sus" }, ["9sus4"] = { "9sus4", "9sus" }, ["13sus4"] = { "13sus4", "13sus" },
  ["9"] = { "9" }, m9 = { "m9", "min9", "-9" },
  ["11"] = { "11" }, m11 = { "m11", "min11", "-11" },
  ["13"] = { "13" }, m13 = { "m13", "min13", "-13" },
}
-- Any spelling of a minor triad with any of a major seventh, also in parentheses
for _, minor in ipairs(bases.m) do
  for _, seventh in ipairs(bases["7M"]) do
    table.insert(bases.m7M, minor .. seventh)
    table.insert(bases.m7M, minor .. "(" .. seventh .. ")")
  end
end
-- Spellings of a base together with a degree
local joined = {
  ["ø"] = { "m7", "b5" }, ["ø7"] = { "m7", "b5" },
  ["+7"] = { "7", "#5" }, aug7 = { "7", "#5" },
  maj9 = { "7M", "9" }, M9 = { "7M", "9" }, maj13 = { "7M", "13" }, M13 = { "7M", "13" },
}
-- The degrees, in the order in which they are printed. Without a parenthesis only those
-- that begin with an accidental or with add can follow a base: C79 would be ambiguous.
local degrees = { "b5", "#5", "add2", "add4", "b9", "9", "#9", "add9", "11", "#11", "add11", "b13", "13", "add13" }
local order = {}
for i, name in ipairs(degrees) do order[name] = i end

local spellings = {} -- { written, base, degree }, the longest first
for base, list in pairs(bases) do
  for _, written in ipairs(list) do spellings[#spellings + 1] = { written, base } end
end
for written, pair in pairs(joined) do spellings[#spellings + 1] = { written, pair[1], pair[2] } end
table.sort(spellings, function(a, b) return #a[1] > #b[1] or #a[1] == #b[1] and a[1] < b[1] end)

-- The degrees in a text, added to those of the base; nil if it is anything else.
local function read_degrees(text, first)
  local found, list = {}, {}
  local function add(name)
    if not order[name] or found[name] then return false end
    found[name] = true
    list[#list + 1] = name
    return true
  end
  if first then add(first) end
  while text ~= "" do
    local inside, rest = text:match("^%(([^()]+)%)(.*)$")
    if inside then
      for name in (inside .. ","):gmatch("([^,]*),") do
        if not add(name:match("^%s*(.-)%s*$")) then return nil end
      end
      text = rest
    else
      local best -- add1 is not a degree, but add11 is
      for _, name in ipairs(degrees) do
        if name:find("^%D") and text:sub(1, #name) == name and #name > #(best or "") then best = name end
      end
      if not best or not add(best) then return nil end
      text = text:sub(#best + 1)
    end
  end
  table.sort(list, function(a, b) return order[a] < order[b] end)
  return list
end

-- base and degrees of a written quality, or nil
local function read_quality(text)
  for _, item in ipairs(spellings) do
    local written, base, first = item[1], item[2], item[3]
    if text:sub(1, #written) == written then
      local list = read_degrees(text:sub(#written + 1), first)
      if list then return base, list end
    elseif written:sub(-1) == ")" and text:sub(1, #written) == written:sub(1, -2) .. "," then -- m(maj7,9)
      local list = read_degrees("(" .. text:sub(#written + 1))
      if list then return base, list end
    end
  end
end

local function spell(base, list)
  if #list == 0 then return base end
  if #list == 1 and list[1]:find("^add") then return base .. list[1] end
  return base .. "(" .. table.concat(list, ",") .. ")"
end

local function note_name(text)
  local letter, sign, rest = text:match("^([A-G])([#b]*)(.*)$")
  if not letter then return nil end
  local own = (sign:match("^##") or sign:match("^bb") or sign:sub(1, 1))
  return letter .. own, sign:sub(#own + 1) .. rest
end

-- Returns the symbol, and whether it is recognised; nil for an empty one.
function M.parse(text)
  text = text:match("^%s*(.-)%s*$")
  if text == "" then return nil end
  local symbol = { text = text }
  if text == "N.C." then
    symbol.none = true
    return symbol, true
  end
  local plain = text:gsub("♯", "#"):gsub("♭", "b"):gsub("𝄪", "##"):gsub("𝄫", "bb")
  local root, rest = note_name(plain)
  if not root then return symbol, false end
  local before, after = rest:match("^(.*)/([^/]*)$")
  local bass, left = note_name(after or "")
  if bass and left == "" then rest = before else bass = nil end
  local base, list = read_quality(rest)
  if not base then return symbol, false end
  symbol.root, symbol.quality, symbol.bass = root, spell(base, list), bass
  symbol.base, symbol.degrees, symbol.written = base, list, rest
  return symbol, true
end

-- Do two symbols name the same chord?
function M.equal(a, b)
  if a.none or b.none then return a.none == b.none end
  if not a.root or not b.root then return not a.root and not b.root and a.text == b.text end
  return a.root == b.root and a.quality == b.quality and a.bass == b.bass
end

-- The ways to print a major seventh, which is where the usages differ. written: as the
-- author wrote the quality.
local sevenths = {
  ["7M"] = { major = "7M", minor = "m7M" },
  maj7 = { major = "maj7", minor = "m(maj7)", stacked = "maj" },
  M7 = { major = "M7", minor = "mM7", stacked = "M" },
}
M.styles = { ["7M"] = true, maj7 = true, M7 = true, written = true }

local function quality(symbol, style)
  if style == "written" then return symbol.written end
  local names, base, list = sevenths[style], symbol.base, symbol.degrees
  if base == "m7M" then return spell(names.minor, list):gsub("%)%(", ",") end
  if base ~= "7M" then return symbol.quality end
  if names.stacked then -- maj9 and maj13
    for i = #list, 1, -1 do
      if list[i] == "9" or list[i] == "13" then
        local others = table.move(list, 1, #list, 1, {})
        table.remove(others, i)
        return spell(names.stacked .. list[i], others)
      end
    end
  end
  return spell(names.major, list)
end

local glyphs = {
  ["#"] = "accidentalSharp", b = "accidentalFlat", ["##"] = "accidentalDoubleSharp", bb = "accidentalDoubleFlat",
}

-- What a recognised symbol has on the page: { text } and { sign }, a name of SMuFL.
function M.pieces(symbol, style)
  if symbol.none then return { { text = symbol.text } } end
  local out = {}
  local function add(text)
    while text ~= "" do
      local letters, signs, rest = text:match("^([^#b]*)([#b]?)(.*)$")
      if letters ~= "" then
        local last = out[#out]
        if last and last.text then last.text = last.text .. letters else out[#out + 1] = { text = letters } end
      end
      if signs ~= "" and rest:sub(1, 1) == signs then signs, rest = signs .. signs, rest:sub(2) end
      if signs ~= "" then out[#out + 1] = { sign = glyphs[signs] } end
      text = rest
    end
  end
  add(symbol.root)
  add((quality(symbol, style)))
  if symbol.bass then
    add("/")
    add(symbol.bass)
  end
  return out
end

-- The same for a symbol that is not recognised: every character as it is, with the
-- accidentals of Unicode from the music font, because few text fonts have them.
M.unicode = {
  ["♯"] = "accidentalSharp", ["♭"] = "accidentalFlat", ["𝄪"] = "accidentalDoubleSharp", ["𝄫"] = "accidentalDoubleFlat",
}
function M.literal(text)
  local out = {}
  for _, code in utf8.codes(text) do
    local char, last = utf8.char(code), out[#out]
    if M.unicode[char] then
      out[#out + 1] = { sign = M.unicode[char] }
    elseif last and last.text then
      last.text = last.text .. char
    else
      out[#out + 1] = { text = char }
    end
  end
  return out
end

-- ---- on the page ----

-- The lane of a symbol, whose left edge is that of the head of its note. All the symbols
-- of a system stand in one row, so there is one lane for all staves. separation: the least
-- white between two symbols.
function M.lane(symbol, column, separation)
  return { left = column.head_half, right = symbol.print.width - column.head_half, pad = separation }
end

-- Highest point of a polygon between x1 and x2, or nil.
local function polygon_top(points, x1, x2)
  local top, count = nil, #points
  for i = 1, count, 2 do
    local j = (i + 1) % count + 1 -- the next corner
    local ax, ay, bx, by = points[i], points[i + 1], points[j], points[j + 1]
    if ax > bx then ax, ay, bx, by = bx, by, ax, ay end
    if ax < x2 and bx > x1 then
      local function at(x) return bx > ax and ay + (by - ay) * (x - ax) / (bx - ax) or math.max(ay, by) end
      local high = math.max(at(math.max(ax, x1)), at(math.min(bx, x2)))
      top = math.max(top or high, high)
    end
  end
  return top
end

-- Highest ink of an object of the page between x1 and x2, or nil. space: the white that a
-- text needs at its sides.
local function height(op, x1, x2, font, space)
  local left, right, top
  if op.op == "curve" then return (slur.extent(op, x1, x2)) end
  if op.op == "polygon" then return polygon_top(op.points, x1, x2) end
  if op.op == "rule" then
    left, right, top = op.x1, op.x2, op.y2
  elseif op.op == "text" then
    left, right, top = op.x - space, op.x + op.text.width + space, op.y + op.text.height
  else
    local box, sx, sy = font:box(op.name), op.scale_x or op.scale or 1, op.scale_y or op.scale or 1
    left, right, top = op.x + box.left * sx, op.x + box.right * sx, op.y + box.top * sy
  end
  if left < x2 and right > x1 then return top end
end

-- The depth of the deepest symbol of a score, so that the rows of all its systems have
-- the same distance to the staff when nothing is in the way.
function M.depth(score)
  local depth = 0
  for _, symbol in ipairs(score.symbols) do
    if symbol.print then depth = math.max(depth, symbol.print.depth) end
  end
  return depth
end

-- Add the symbols to a finished system. places: { symbol, note, x }, x being the left edge.
-- They stand in one row above everything that is below any of them, so this comes last.
function M.draw(system, places, options)
  if #places == 0 then return end
  local d, font = options.metrics, options.font
  local edge, side = 2, options.chord_symbol_clearance
  for _, place in ipairs(places) do
    local x1, x2 = place.x - side, place.x + place.symbol.print.width + side
    for _, op in ipairs(system.ops) do
      edge = math.max(edge, height(op, x1, x2, font, math.max(0, d.word_pad - side)) or edge)
    end
  end
  local y = edge + options.chord_symbol_distance + options.symbol_depth
  for _, place in ipairs(places) do
    local text = place.symbol.print
    system.ops[#system.ops + 1] = {
      op = "text", text = text, x = place.x, y = y, role = "chord-symbol", note = place.note.id, staff = options.ensemble and place.note.voice.staff.id or nil,
    }
    system.top = math.max(system.top, y + text.height)
  end
end

-- A symbol wider than the room up to the last bar of a line takes that bar with it, so
-- that the staff does not go on after the bar.
function M.move_bar(columns, first, last, xs)
  local bar = columns[last]
  if bar.kind ~= "bar" or not bar.room then return end
  local right = math.max(bar.reach or 0, bar.room + (bar.ending or 0))
  for _, extent in pairs(bar.lanes) do right = math.max(right, extent.right) end
  for k = last - 1, first, -1 do
    local extent = columns[k].lanes.symbol
    if extent then
      xs[last] = math.max(xs[last], xs[k] + extent.right - right)
      return
    end
  end
end

-- The symbols of one line of columns. indent: the room before the staves
function M.places(columns, first, last, xs, indent, out)
  for k = first, last do
    local column = columns[k]
    local symbol = column.lanes.symbol and column.event.symbol
    if symbol then
      out[#out + 1] = { symbol = symbol, note = column.event, x = xs[k] - column.head_half + indent }
    end
  end
  return out
end

return M
