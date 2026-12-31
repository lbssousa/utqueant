-- The objects of a staff in the PDF, with the kinds of tests/clear.lua. Used by the tests
-- of chords and of an organ. Usage: assert(loadfile(...))(P, font name), with P = tests/pdf.lua.
local P, name = ...
local T = dofile(P.root .. "/tests/lib.lua")
local smufl = require("utqueant.smufl")
local M = {}

kpse.set_program_name("luatex")
local font
for _, file in ipairs(smufl.metadata_names(name)) do
  local path = not font and kpse.find_file(file, "tex")
  if path then font = smufl.from_metadata(T.read(path)) end
end
M.font = font
local stem_width, distance = font.defaults.stemThickness, P.glyph_distance(name)

-- The objects of a system in staff spaces, from its middle line
function M.objects(system)
  local items = {}
  local function x_of(x) return (x - system.x1) / system.space end
  local function y_of(y) return (y - system.y) / system.space end
  local function box(kind, x1, x2, y1, y2)
    items[#items + 1] = { kind = kind, x1 = x_of(x1), x2 = x_of(x2), y1 = y_of(y1), y2 = y_of(y2) }
    return items[#items]
  end
  for _, g in ipairs(system.music) do
    local code = g.codes[1]
    local kind = code >= 0xE0A2 and code <= 0xE0A4 and "head" or code == 0xE1E7 and "dot" or code >= 0xE240 and code <= 0xE247 and "flag"
      or code >= 0xE260 and code <= 0xE264 and "sign" or code >= 0xE880 and code <= 0xE889 and "tuplet"
      or code >= 0xE4E3 and code <= 0xE4E9 and "rest" or code >= 0xE000 and code <= 0xE004 and "brace" or "prefix"
    local item = box(kind, P.ink(g))
    item.code, item.y, item.x, item.glyph = code, y_of(g.y), x_of(g.x), g
    item.down = kind == "flag" and code % 2 == 1
    if P.signs[code] then
      item.inside = function(x, y) return distance(g, system.space, system.x1 + x * system.space, system.y + y * system.space) == 0 end
    end
  end
  for _, r in ipairs(system.rules) do
    local w, h = (r.x2 - r.x1) / system.space, (r.y2 - r.y1) / system.space
    if h > w then
      local bar = math.abs(w - stem_width) > 0.01
      if r.x1 > system.x1 + 0.5 * system.space then box(bar and "bar" or "stem", r.x1, r.x2, r.y1, r.y2) end
    elseif math.abs(h - font.defaults.legerLineThickness) < 0.02 and w < 6 then
      box("leger", r.x1, r.x2, r.y1, r.y2)
    end
  end
  for _, polygon in ipairs(system.polygons) do
    local corners = {}
    for i, c in ipairs(polygon.corners) do corners[i] = { x_of(c[1]), y_of(c[2]) } end
    -- a beam is a parallelogram with vertical ends, a bracket has more corners
    box(#corners == 4 and "beam" or "bracket", polygon.x1, polygon.x2, polygon.y1, polygon.y2).corners = corners
  end
  for _, curve in ipairs(system.curves) do
    local item = box("curve", 0, 0, 0, 0)
    item.points = P.points(curve, 24)
    item.x1, item.x2, item.y1, item.y2 = math.huge, -math.huge, math.huge, -math.huge
    for _, p in ipairs(item.points) do
      p.x, p.y = x_of(p.x), y_of(p.y)
      item.x1, item.x2, item.y1, item.y2 = math.min(item.x1, p.x), math.max(item.x2, p.x), math.min(item.y1, p.y), math.max(item.y2, p.y)
    end
    local n = #item.points / 2
    local first, middle, last = item.points[1], item.points[(n + 1) / 2], item.points[n]
    item.start, item.stop = first, last
    item.up = middle.y > (first.y + last.y) / 2
  end
  for _, g in ipairs(system.text) do box("text", g.x, g.x + g.width, g.y - 0.22 * g.size, g.y + 0.72 * g.size) end
  return items
end

-- Those of one kind, from left to right
function M.kind(items, wanted)
  local out = {}
  for _, item in ipairs(items) do if item.kind == wanted then out[#out + 1] = item end end
  table.sort(out, function(a, b) return a.x1 < b.x1 end)
  return out
end

return M
