-- utqueant/bars.lua: bar types and their geometry.
-- Part of uTqueanT. Copyright (C) 2026 Laercio de Sousa.
-- SPDX-License-Identifier: GPL-3.0-or-later

--
-- Positions are in staff spaces; 0 is the centre line. With N lines,
-- h = (N - 1) / 2 is the position of the top line. The chant heights follow
-- Gregorio's fonts for five lines, rounded, except for the minima, which
-- follows the model edition (see docs/SPECIFICATION.md).

local pitch = require("utqueant.pitch")

local M = {}

local types = {}

local function define(name, spec)
  spec.name = name
  types[name] = spec
end

-- penalty: cost of a line break after the bar; lower is better
-- organ: see for_organ; reminds: see reminds
define("single", { strokes = 1, penalty = 0, metrical = true })
define("double", { strokes = 2, penalty = 0, metrical = true })
define("final", { strokes = 2, thick_last = true, penalty = 0, metrical = true })
-- repeats: what the bar ends and starts, and so the sides that have dots
define("repeat-start", { strokes = 2, repeats = "start", penalty = 0, metrical = true })
define("repeat-end", { strokes = 2, repeats = "end", penalty = 0, metrical = true })
define("repeat-both", { strokes = 3, repeats = "both", penalty = 0, metrical = true })
define("invisible", { strokes = 0, penalty = 0 })
define("finalis", { strokes = 2, penalty = 0, organ = "double", reminds = true })
define("maior", { strokes = 1, penalty = 0, reminds = true })
define("maior-dotted", { strokes = 1, style = "dotted", penalty = 0, reminds = true })
define("minor", {
  strokes = 1, penalty = 20,
  range = function(h, style)
    if style == "compact" then return -h / 2, h / 2 end
    return -(h - 0.5), h - 0.5
  end,
})
define("minima", {
  small = true,
  strokes = 1, penalty = 60,
  range = function(h) return h - 0.8, h + 0.8 end,
})
define("minimis", {
  small = true,
  strokes = 1, penalty = 60,
  range = function(h, style)
    if style == "compact" then return h - 0.25, h + 0.25 end
    return h + 0.25, h + 0.75
  end,
})
define("virgula", { strokes = 0, glyph = "breathMarkComma", penalty = 60 })

M.styles = { gregorio = true, compact = true }

-- The type with this name, or nil. A Dominican type keeps its number, because
-- its range depends on the staff.
local function find(name)
  if types[name] then return types[name] end
  local number = name:match("^dominican%((%d+)%)$")
  return number and { strokes = 1, penalty = 60, dominican = tonumber(number) }
end

function M.exists(name) return find(name) ~= nil end

-- Does the bar print anything?
function M.is_visible(name)
  local spec = find(name)
  return spec.strokes > 0 or spec.glyph ~= nil
end

-- Is it one of the short divisions on the top line?
function M.is_small(name) return find(name).small == true end

-- Is it a breath mark, like the virgula and the types based on it?
function M.is_comma(name) return find(name).glyph == "breathMarkComma" end

-- Dominican bars are 1.5 spaces long. Odd ones, 2k-1, rise from line k; even
-- ones, 2k, hang from line k+1. Lines are counted from the bottom.
local function dominican_range(n, h, lines)
  if n < 1 or n > math.min(8, 2 * (lines - 1)) then
    return nil, ("dominican(%d) does not exist on a staff of %d lines"):format(n, lines)
  end
  local k = (n + 1) // 2
  if n % 2 == 1 then
    local from = -h + (k - 1)
    return from, from + 1.5
  end
  local to = -h + k
  return to - 1.5, to
end

-- Lower and upper end of a bar on a staff with its top line at h.
local function reach(spec, h, lines, style)
  if spec.from then return spec.from, spec.to end
  if spec.dominican then return dominican_range(spec.dominican, h, lines) end
  if spec.range then return spec.range(h, style or "gregorio") end
  return -h, h
end

-- Does the bar go at least from the bottom line to the top one?
function M.is_full(name, lines)
  lines = lines or 5
  local spec, h = find(name), (lines - 1) / 2
  if spec.strokes == 0 then return false end
  local from, to = reach(spec, h, lines)
  return from ~= nil and from <= -h and to >= h
end

-- What a repeat bar does: "start", "end" or "both"; nil for the other bars.
function M.repeats(name) return find(name).repeats end

-- Does the bar delimit a measure? Chant divisions do not.
function M.is_metrical(name)
  return types[name] ~= nil and types[name].metrical == true
end

-- Are the accidentals still in force printed again after this division, inside a measure?
-- It looks like a bar that ends them. A new type follows its base.
function M.reminds(name) return M.is_visible(name) and find(name).reminds == true end

-- The bar that the staves of an organ have where the voice has this one (A29): a
-- double bar for a finalis, a single one for any other division, and the same one in
-- measured music. nil for a bar that prints nothing. A new type follows its base.
function M.for_organ(name)
  if not M.is_visible(name) then return nil end
  local spec = find(name)
  return spec.metrical and name or spec.organ or "single"
end

local stroke_styles = { solid = true, dotted = true }

-- \utqnewbar: overrides is { from, to, strokes, style }, as numbers or as
-- the text the user wrote
function M.new(name, overrides, base)
  if M.exists(name) then return nil, ("the bar type '%s' already exists"):format(name) end
  if pitch.parse_list(name) then -- \syl{text}{name} would be ambiguous
    return nil, ("a bar type cannot be called '%s', because that can be read as notes"):format(name)
  end
  local known, message = M.check(base)
  if not known then return nil, ("the bar type '%s' has no valid base: %s"):format(name, message) end
  local spec = {}
  for k, v in pairs(find(base)) do spec[k] = v end
  for _, key in ipairs { "from", "to", "strokes" } do
    local value = overrides[key]
    if value ~= nil then
      spec[key] = tonumber(value)
      if not spec[key] then
        return nil, ("the bar type '%s' needs a number in '%s', not '%s'"):format(name, key, value)
      end
    end
  end
  if overrides.strokes then
    if spec.repeats then
      return nil, ("the bar type '%s' cannot change the strokes of a repeat bar"):format(name)
    end
    spec.strokes = math.tointeger(spec.strokes)
    if not spec.strokes or spec.strokes < 0 then
      return nil, ("the bar type '%s' cannot have '%s' strokes"):format(name, overrides.strokes)
    end
  end
  if overrides.style then
    if not stroke_styles[overrides.style] then
      return nil, ("the bar type '%s' has the unknown style '%s'; use solid or dotted"):format(name, overrides.style)
    end
    spec.style = overrides.style
  end
  if (spec.from == nil) ~= (spec.to == nil) then
    return nil, ("the bar type '%s' needs both 'from' and 'to'"):format(name)
  end
  if spec.from and spec.from >= spec.to then
    return nil, ("the bar type '%s' needs 'from' below 'to'"):format(name)
  end
  define(name, spec)
  return spec
end

-- Does the bar exist on a staff with this many lines? No font is needed.
function M.check(name, lines)
  lines = lines or 5
  local spec = find(name)
  if not spec then return nil, ("unknown bar type '%s'"):format(name) end
  if spec.dominican and not spec.from then
    local from, message = dominican_range(spec.dominican, (lines - 1) / 2, lines)
    if not from then return nil, message end
  end
  return true
end

-- Heights of the repeat dots: the middle of the two spaces next to the centre
-- of the staff. With an even number of lines the centre is itself in a space,
-- which stays empty between the dots.
local function dot_heights(lines)
  local y = lines % 2 == 1 and 0.5 or 1
  return { y, -y }
end

-- The thick stroke of each form of a repeat bar, and the strokes of
-- repeat-both that it has. single: what a repeat-start leaves at the end of the
-- line before it, a plain bar.
local forms = {
  ["end"] = { thick = 2, first = 1, last = 2 },
  start = { thick = 1, first = 2, last = 3 },
  both = { thick = 2, first = 1, last = 3 },
  single = { first = 1, last = 1 },
}

-- Resolve a bar for a staff. defaults are the font's engravingDefaults; dot is
-- the box of the repeat dot, for a repeat bar. variant: the part
-- that a line break leaves on one line, "end" or "start" of a repeat-both and
-- "single" of a repeat-start.
-- The result has strokes = { {x1, x2, from, to, style} }, with x relative to
-- the centre of the strokes; left and right, the outer edges of the strokes;
-- dots = { {x, y} }, the origins of the glyphs; and ink_left and ink_right, the
-- outer edges with the dots.
function M.resolve(name, options)
  local lines = options.lines or 5
  local h = (lines - 1) / 2
  local known, message = M.check(name, lines)
  if not known then return nil, message end
  local spec = find(name)

  local from, to = reach(spec, h, lines, options.style)

  local defaults = options.defaults
  local thin, thick = defaults.thinBarlineThickness, defaults.thickBarlineThickness
  local variant = spec.repeats and (options.variant or spec.repeats)
  local form = forms[variant]
  local count = form and form.last - form.first + 1 or spec.strokes
  local thick_one = form and form.thick or spec.thick_last and count
  local separation = thick_one and defaults.thinThickBarlineSeparation or defaults.barlineSeparation
  local strokes, x = {}, 0
  for i = 1, count do
    local width = i == thick_one and thick or thin
    strokes[i] = { x1 = x, x2 = x + width, from = from, to = to, style = spec.style or "solid" }
    x = x + width + (separation or defaults.barlineSeparation)
  end
  local total = #strokes > 0 and strokes[#strokes].x2 or 0
  for _, stroke in ipairs(strokes) do
    stroke.x1, stroke.x2 = stroke.x1 - total / 2, stroke.x2 - total / 2
  end
  local bar = {
    name = name, strokes = strokes, glyph = spec.glyph, penalty = spec.penalty,
    metrical = spec.metrical or false, small = spec.small,
    from = from, to = to, left = -total / 2, right = total / 2,
    dots = {}, variant = variant,
    -- a stroke keeps its number on both parts of a divided bar
    first_stroke = form and spec.repeats == "both" and form.first or 1,
  }
  bar.ink_left, bar.ink_right = bar.left, bar.right
  if form and variant ~= "single" then
    local dot, gap = options.dot, defaults.repeatBarlineDotSeparation
    local function add(x) -- x: left edge of the dots
      for _, y in ipairs(dot_heights(lines)) do bar.dots[#bar.dots + 1] = { x = x - dot.left, y = y } end
    end
    if variant ~= "start" then
      bar.ink_left = bar.left - gap - (dot.right - dot.left)
      add(bar.ink_left)
    end
    if variant ~= "end" then
      add(bar.right + gap)
      bar.ink_right = bar.right + gap + (dot.right - dot.left)
    end
  end
  return bar
end

-- Can a mark be aligned like this with a bar of this type? No font is needed.
function M.check_align(name, align)
  local index = align:match("^stroke%((%d+)%)$")
  if index then
    index = tonumber(index)
    if index >= 1 and index <= find(name).strokes then return true end
    return nil, ("the bar '%s' has no stroke %d"):format(name, index)
  end
  if align == "center" or align == "ink-center" or align == "left" or align == "right" then return true end
  return nil, ("unknown alignment '%s'"):format(align)
end

-- Horizontal anchor of a mark, relative to the bar's centre. Only ink-center
-- counts the repeat dots. On a divided bar, a stroke that is on the other line
-- gives way to the thick one, the nearest that this part has.
function M.anchor(bar, align)
  local known, message = M.check_align(bar.name, align)
  if not known then return nil, message end
  if align == "center" then return (bar.left + bar.right) / 2 end
  if align == "ink-center" then return (bar.ink_left + bar.ink_right) / 2 end
  if align == "left" then return bar.left end
  if align == "right" then return bar.right end
  local index = tonumber(align:match("%d+")) - bar.first_stroke + 1
  local stroke = bar.strokes[math.max(1, math.min(index, #bar.strokes))]
  return (stroke.x1 + stroke.x2) / 2
end

return M
