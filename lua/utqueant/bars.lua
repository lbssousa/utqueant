-- utqueant/bars.lua: bar types and their geometry.
-- Part of UtQueant. Copyright (C) 2026 Laercio de Sousa.
-- SPDX-License-Identifier: GPL-3.0-or-later

--
-- Positions are in staff spaces; 0 is the centre line. With N lines,
-- h = (N - 1) / 2 is the position of the top line. The chant heights follow
-- Gregorio's fonts for five lines, rounded (see docs/SPECIFICATION.md).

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
  strokes = 1, penalty = 60,
  range = function(h) return h - 0.5, h + 0.5 end,
})
define("minimis", {
  strokes = 1, penalty = 60,
  range = function(h, style)
    if style == "compact" then return h - 0.25, h + 0.25 end
    return h + 0.25, h + 0.75
  end,
})
define("virgula", { strokes = 0, glyph = "breathMarkComma", penalty = 60 })

M.styles = { gregorio = true, compact = true }

function M.exists(name)
  return types[name] ~= nil or name:match("^dominican%(%d+%)$") ~= nil
end

-- Does the bar delimit a measure? Chant divisions do not.
function M.is_metrical(name)
  return types[name] ~= nil and types[name].metrical == true
end

-- \utqueantnewbar: overrides is { from, to, strokes, style, penalty }
function M.new(name, overrides, base)
  if M.exists(name) then return nil, ("the bar type '%s' already exists"):format(name) end
  if not types[base] then return nil, ("unknown base bar type '%s'"):format(base) end
  local spec = {}
  for k, v in pairs(types[base]) do spec[k] = v end
  for k, v in pairs(overrides) do spec[k] = v end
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
local function dominican(n, h, lines)
  if n < 1 or n > math.min(8, 2 * (lines - 1)) then
    return nil, ("dominican(%d) does not exist on a staff of %d lines"):format(n, lines)
  end
  local k = (n + 1) // 2
  if n % 2 == 1 then
    local from = -h + (k - 1)
    return { strokes = 1, penalty = 60, from = from, to = from + 1.5 }
  end
  local to = -h + k
  return { strokes = 1, penalty = 60, from = to - 1.5, to = to }
end

-- Resolve a bar for a staff. defaults are the font's engravingDefaults.
-- The result has strokes = { {x1, x2, from, to, style} }, with x relative to
-- the centre of the strokes, and left/right, the outer edges of the ink.
function M.resolve(name, options)
  local lines = options.lines or 5
  local h = (lines - 1) / 2
  local spec = types[name]
  local number = name:match("^dominican%((%d+)%)$")
  if number then
    local message
    spec, message = dominican(tonumber(number), h, lines)
    if not spec then return nil, message end
  end
  if not spec then return nil, ("unknown bar type '%s'"):format(name) end

  local from, to = -h, h
  if spec.from then
    from, to = spec.from, spec.to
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
    metrical = spec.metrical or false,
    from = from, to = to, left = -total / 2, right = total / 2,
  }
end

-- Horizontal anchor of a mark, relative to the bar's centre.
function M.anchor(bar, align)
  if align == "center" or align == "ink-center" then return (bar.left + bar.right) / 2 end
  if align == "left" then return bar.left end
  if align == "right" then return bar.right end
  local index = tonumber(align:match("^stroke%((%d+)%)$"))
  if not index then return nil, ("unknown alignment '%s'"):format(align) end
  local stroke = bar.strokes[index]
  if not stroke then
    return nil, ("the bar '%s' has no stroke %d"):format(bar.name, index)
  end
  return (stroke.x1 + stroke.x2) / 2
end

return M
