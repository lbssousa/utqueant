-- utqueant/render.lua: builds TeX nodes from the positioned objects.
-- Part of uTqueanT. Copyright (C) 2026 Laercio de Sousa.
-- SPDX-License-Identifier: GPL-3.0-or-later

local smufl = require("utqueant.smufl")
local lyrics = require("utqueant.lyrics")
local M = {}

local function kern(width)
  local n = node.new("kern", 1)
  n.kern = width
  return n
end

-- Every object goes in a box of zero width, moved to its place, so the
-- objects do not depend on each other and rounding errors do not add up.
local function place(content, x, y)
  local box = node.new("hlist")
  box.dir = "TLT"
  box.head = content
  box.width, box.height, box.depth = 0, 0, 0
  box.shift = -y
  local before, after = kern(x), kern(-x)
  before.next, box.prev = box, before
  box.next, after.prev = after, box
  return before, after
end

-- Coordinates x, y, x, y... for the PDF, relative to the point x, y.
local function coordinates(list, x, y, unit)
  local bp = unit / 65536 * 72 / 72.27
  local out = {}
  for i, value in ipairs(list) do
    value = math.floor((value - (i % 2 == 1 and x or y)) * bp * 1000 + 0.5)
    out[i] = ("%s%d.%03d"):format(value < 0 and "-" or "", math.abs(value) // 1000, math.abs(value) % 1000)
  end
  return table.concat(out, " ")
end

-- A positive number for the PDF, whatever the decimal sign of the locale.
local function number(value)
  local n = math.floor(value * 100000 + 0.5)
  return ("%d.%05d"):format(n // 100000, n % 100000)
end

-- A filled shape. No operator here may change the graphics state, colour included.
local function literal(data)
  local n = node.new("whatsit", "pdf_literal")
  n.mode, n.data = 0, data -- the current point is the origin
  return n
end

-- The shape between two Bézier curves, relative to the point x, y.
local function shape(outer, inner, x, y, unit)
  local function points(list) return coordinates(list, x, y, unit) end
  return literal(("%s m %s c %s l %s c h f"):format(
    points { outer[1], outer[2] }, points { table.unpack(outer, 3) }, points { inner[7], inner[8] },
    points { inner[5], inner[6], inner[3], inner[4], inner[1], inner[2] }))
end

-- The shape with these corners. hole: the corners of one in it, in the other direction
local function polygon(corners, hole, x, y, unit)
  local function loop(list)
    local out = {}
    for i = 1, #list, 2 do out[#out + 1] = coordinates({ list[i], list[i + 1] }, x, y, unit) end
    return out[1] .. " m " .. table.concat(out, " l ", 2) .. " l h "
  end
  return literal(loop(corners) .. (hole and loop(hole) or "") .. "f")
end

-- A glyph with a scale for each direction, from its origin.
local function stretched(glyph, sx, sy)
  local box = node.new("hlist")
  box.dir, box.head = "TLT", glyph
  box.width, box.height, box.depth = 0, 0, 0
  local save, matrix, restore = node.new("whatsit", "pdf_save"), node.new("whatsit", "pdf_setmatrix"), node.new("whatsit", "pdf_restore")
  matrix.data = ("%s 0 0 %s"):format(number(sx), number(sy))
  save.next, matrix.next, box.next = matrix, box, restore
  return save
end

-- unit: staff space in sp; music_font: font id; scaled_fonts: table of
-- scale -> font id (or a single font id) for scaled glyphs. Returns an hlist node.
function M.system(system, unit, music_font, scaled_fonts)
  local function sp(value) return math.floor(value * unit + 0.5) end
  local head, tail
  for _, op in ipairs(system.ops) do
    local content, x, y
    if op.op == "rule" then
      content = node.new("rule")
      content.width = sp(op.x2 - op.x1)
      content.height, content.depth = sp(op.y2 - op.y1), 0
      x, y = sp(op.x1), sp(op.y1)
    elseif op.op == "glyph" then
      content = node.new("glyph")
      local f = op.scale and (type(scaled_fonts) == "table" and scaled_fonts[op.scale] or scaled_fonts) or music_font
      content.font, content.char = f, smufl.codepoints[op.name]
      content.subtype = 256
      if op.scale_x then content = stretched(content, op.scale_x, op.scale_y) end
      x, y = sp(op.x), sp(op.y)
    elseif op.op == "curve" then
      content = shape(op.outer, op.inner, op.outer[1], op.outer[2], unit)
      x, y = sp(op.outer[1]), sp(op.outer[2])
    elseif op.op == "polygon" then
      content = polygon(op.points, op.hole, op.x, op.y, unit)
      x, y = sp(op.x), sp(op.y)
    else
      content = op.text.whole and lyrics.piece(op.text) or node.copy_list(op.text.box)
      x, y = sp(op.x), sp(op.y)
    end
    local first, last = place(content, x, y)
    if tail then
      tail.next, first.prev = first, tail
    else
      head = first
    end
    tail = last
  end
  local box = node.new("hlist")
  box.dir = "TLT"
  box.head = head
  box.width = sp(system.width)
  box.height, box.depth = sp(system.top), sp(-system.bottom)
  return box
end

-- Marks the contents of a box with an alternative text, a PDF string. Only for
-- documents without tagging: there the marks belong to tagpdf.
function M.mark_content(box, text)
  local function literal(data)
    local n = node.new("whatsit", "pdf_literal")
    n.mode, n.data = 1, data -- outside the text objects
    return n
  end
  local first, last = literal("/Span <</Alt " .. text .. ">> BDC"), literal("EMC")
  box.head = node.insert_before(box.head, box.head, first)
  node.insert_after(box.head, node.tail(box.head), last)
end

return M
