-- utqueant/bars.lua: bar types and their geometry.
-- Part of UtQueant. Copyright (C) 2026 Laercio de Sousa.
-- SPDX-License-Identifier: GPL-3.0-or-later

--
-- Positions are in staff spaces; 0 is the centre line. With N lines,
-- h = (N - 1) / 2 is the position of the top line. The chant heights follow
-- Gregorio's fonts for five lines, rounded, except for the minima, which
-- follows the model edition (see docs/SPECIFICATION.md).

local M = {}

local types = {}

local function define(name, spec)
  spec.name = name
  types[name] = spec
end

-- penalty: cost of a line break after the bar; lower is better
define("single", { strokes = 1, penalty = 0, metrical = true })
define("double", { strokes = 2, penalty = 0, metrical = true })
define("final", { strokes = 2, thick_last = true, penalty = 0, metrical = true })
define("invisible", { strokes = 0, penalty = 0 })
define("finalis", { strokes = 2, penalty = 0 })
define("maior", { strokes = 1, penalty = 0 })
define("maior-dotted", { strokes = 1, style = "dotted", penalty = 0 })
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

-- Does the bar delimit a measure? Chant divisions do not.
function M.is_metrical(name)
  return types[name] ~= nil and types[name].metrical == true
end

local stroke_styles = { solid = true, dotted = true }

-- \utqueantnewbar: overrides is { from, to, strokes, style }, as numbers or as
-- the text the user wrote
function M.new(name, overrides, base)
  if M.exists(name) then return nil, ("the bar type '%s' already exists"):format(name) end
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

-- Resolve a bar for a staff. defaults are the font's engravingDefaults.
-- The result has strokes = { {x1, x2, from, to, style} }, with x relative to
-- the centre of the strokes, and left/right, the outer edges of the ink.
function M.resolve(name, options)
  local lines = options.lines or 5
  local h = (lines - 1) / 2
  local known, message = M.check(name, lines)
  if not known then return nil, message end
  local spec = find(name)

  local from, to = -h, h
  if spec.from then
    from, to = spec.from, spec.to
  elseif spec.dominican then
    from, to = dominican_range(spec.dominican, h, lines)
  elseif spec.range then
    from, to = spec.range(h, options.style or "gregorio")
  end

  local defaults = options.defaults
  local thin, thick = defaults.thinBarlineThickness, defaults.thickBarlineThickness
  local separation = spec.thick_last and defaults.thinThickBarlineSeparation
    or defaults.barlineSeparation
  local strokes, x = {}, 0
  for i = 1, spec.strokes do
    local width = (spec.thick_last and i == spec.strokes) and thick or thin
    strokes[i] = { x1 = x, x2 = x + width, from = from, to = to, style = spec.style or "solid" }
    x = x + width + (separation or defaults.barlineSeparation)
  end
  local total = #strokes > 0 and strokes[#strokes].x2 or 0
  for _, stroke in ipairs(strokes) do
    stroke.x1, stroke.x2 = stroke.x1 - total / 2, stroke.x2 - total / 2
  end
  return {
    name = name, strokes = strokes, glyph = spec.glyph, penalty = spec.penalty,
    metrical = spec.metrical or false, small = spec.small,
    from = from, to = to, left = -total / 2, right = total / 2,
  }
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

-- Horizontal anchor of a mark, relative to the bar's centre.
function M.anchor(bar, align)
  local known, message = M.check_align(bar.name, align)
  if not known then return nil, message end
  if align == "center" or align == "ink-center" then return (bar.left + bar.right) / 2 end
  if align == "left" then return bar.left end
  if align == "right" then return bar.right end
  local stroke = bar.strokes[tonumber(align:match("%d+"))]
  return (stroke.x1 + stroke.x2) / 2
end

return M
