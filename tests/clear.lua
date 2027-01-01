-- Compares every pair of objects of one measured staff that could overlap. Used by the
-- tests of chords on the engine's own objects and on those read from the PDF.
--
-- items: { kind, x1, x2, y1, y2 } in staff spaces, from the middle line, with
--   event: the chord or note it belongs to (heads, stems, flags, dots, signs, legers)
--   chord: true if that event has several notes
--   points: a list of { x, y } on the edges of a curve
--   inside: a function (x, y) that says whether a point is on the ink, instead of the box
--   corners: the corners of a beam, as in tests/pdf.lua
-- kinds: head, stem, flag, beam, dot, sign, leger, bar, curve, text, prefix, tuplet
local P = ...
local M = {}

local rules = {}
local function rule(a, b, test)
  rules[a .. " " .. b] = test
  if a ~= b then rules[b .. " " .. a] = function(x, y, t) return test(y, x, t) end end
end

local function apart(margin_x, margin_y)
  return function(a, b)
    return a.x2 + margin_x <= b.x1 + 1e-3 or b.x2 + margin_x <= a.x1 + 1e-3
      or a.y2 + (margin_y or 0) <= b.y1 + 1e-3 or b.y2 + (margin_y or 0) <= a.y1 + 1e-3
  end
end
local touch, near = apart(0, 0), apart(0.1, 0)

-- Two heads of one stem share its thickness, and heads a third apart may meet.
rule("head", "head", function(a, b, stem)
  if a.event ~= b.event then return near(a, b) end
  local over_x = math.min(a.x2, b.x2) - math.max(a.x1, b.x1)
  local over_y = math.min(a.y2, b.y2) - math.max(a.y1, b.y1)
  return over_x <= stem + 0.02 or over_y <= 0.12
end)
-- A stem stands at an edge of its heads, never through one.
rule("head", "stem", function(a, b, stem)
  if a.event ~= b.event then return near(a, b) end
  return b.x1 >= a.x2 - stem - 0.02 or b.x2 <= a.x1 + stem + 0.02 or touch(a, b)
end)
-- The box of a downward flag reaches a little over the box of its own head, but not its ink.
rule("head", "flag", function(a, b)
  if a.event ~= b.event then return near(a, b) end
  return a.x2 <= b.x1 + 0.13 or math.min(a.y2, b.y2) - math.max(a.y1, b.y1) <= (b.down and 0.3 or 0)
end)
local function beam_clear(margin)
  return function(a, b)
    for i = 0, 4 do
      for j = 0, 4 do
        local x, y = a.x1 + (a.x2 - a.x1) * i / 4, a.y1 + (a.y2 - a.y1) * j / 4
        if P.polygon_distance(b, x, y) < margin then return false end
      end
    end
    return true
  end
end
for _, kind in ipairs { "head", "dot", "sign", "leger" } do rule(kind, "beam", beam_clear(0.1)) end
rule("head", "dot", near)
rule("head", "sign", near)
rule("head", "leger", function(a, b) return a.event == b.event or touch(a, b) end)
rule("dot", "dot", near)
for _, kind in ipairs { "stem", "flag", "sign", "leger", "bar" } do rule("dot", kind, touch) end
rule("sign", "sign", touch)
rule("sign", "stem", near)
rule("sign", "flag", touch)
rule("sign", "bar", near)
rule("sign", "leger", function(a, b) return (a.event == b.event and near or touch)(a, b) end)
rule("bar", "leger", touch)
for _, kind in ipairs { "head", "stem", "flag" } do rule("bar", kind, near) end
rule("bar", "beam", beam_clear(0.1))
rule("stem", "stem", near)
rule("stem", "flag", function(a, b) return a.event == b.event or touch(a, b) end)
rule("stem", "leger", function(a, b) return a.event == b.event or touch(a, b) end)
rule("flag", "flag", touch)
rule("flag", "leger", function(a, b) return a.event == b.event or touch(a, b) end)
for _, a in ipairs { "text", "prefix", "tuplet" } do
  for _, b in ipairs { "head", "stem", "flag", "dot", "sign", "leger", "bar" } do rule(a, b, touch) end
  rule(a, "beam", beam_clear(0))
end
rule("text", "prefix", touch)
rule("text", "tuplet", touch)

-- A curve against a box or a beam. It may cross barlines only.
local function curve_clear(a, b)
  for _, p in ipairs(a.points) do
    if b.corners then
      if P.polygon_distance(b, p.x, p.y) < 0.05 then return false end
    elseif b.inside then
      if b.inside(p.x, p.y) then return false end
    elseif p.x > b.x1 + 1e-3 and p.x < b.x2 - 1e-3 and p.y > b.y1 + 1e-3 and p.y < b.y2 - 1e-3 then
      return false
    end
  end
  -- a line so thin that it may lie between two of the points
  if not b.corners and not b.inside and b.y2 - b.y1 < 0.3 then
    local middle = (b.y1 + b.y2) / 2
    for i = 2, #a.points do
      local p, q = a.points[i - 1], a.points[i]
      if p.t < q.t and (p.y - middle) * (q.y - middle) < 0 then
        local x = p.x + (q.x - p.x) * (middle - p.y) / (q.y - p.y)
        if x > b.x1 + 1e-3 and x < b.x2 - 1e-3 then return false end
      end
    end
  end
  return true
end
M.curve_clear = curve_clear
for _, kind in ipairs { "head", "stem", "flag", "beam", "dot", "sign", "leger", "text", "prefix", "tuplet" } do
  rule("curve", kind, curve_clear)
end
rule("curve", "curve", function(a, b)
  for _, p in ipairs(a.points) do
    for _, q in ipairs(b.points) do
      if (p.x - q.x) ^ 2 + (p.y - q.y) ^ 2 < 0.1 ^ 2 then return false end
    end
  end
  return true
end)

-- report(ok, message) is called for each pair with a rule. Returns how many there were.
function M.pairs(items, stem, report)
  local count = 0
  for i, a in ipairs(items) do
    for j = i + 1, #items do
      local b = items[j]
      local test = rules[a.kind .. " " .. b.kind]
      if test then
        count = count + 1
        report(test(a, b, stem), ("%s (%s) and %s (%s) apart, near x = %.2f, y = %.2f")
          :format(a.kind, a.event or "-", b.kind, b.event or "-", math.max(a.x1, b.x1), math.max(a.y1, b.y1)))
      end
    end
  end
  return count
end

M.rules = rules
return M
