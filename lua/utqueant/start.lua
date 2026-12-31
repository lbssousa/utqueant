-- utqueant/start.lua: what joins the staves at the beginning of a system.
-- Part of uTqueanT. Copyright (C) 2026 Laercio de Sousa.
-- SPDX-License-Identifier: GPL-3.0-or-later

local M = {}

M.signs = { auto = true, brace = true, bracket = true, none = true }

-- The sign that joins these staves, all those of a system or the two of an organ: auto
-- depends on how many there are.
function M.resolve(sign, staves)
  if sign ~= "auto" then return sign end
  return staves < 4 and "brace" or "bracket"
end

-- The ink width of a brace over this number of staves. It does not follow the
-- height, which changes from system to system, so all systems start at one place.
local function brace_width(staves, d) return d.brace_width + d.brace_width_staff * staves end

-- The room that a sign takes to the left of the staves.
function M.room(sign, staves, options)
  local d = options.metrics
  if sign == "brace" then return brace_width(staves, d) + d.brace_gap end
  if sign == "bracket" then return options.font.defaults.bracketThickness + d.bracket_gap end
  return 0
end

-- A sign from the top line of one staff to the bottom line of another. x: the left
-- end of the staves; top, bottom: the heights of these lines; staves: how many it
-- joins. The staves need not be all those of the system.
function M.sign(sign, x, top, bottom, staves, options)
  local font, d = options.font, options.metrics
  local left = x - M.room(sign, staves, options)
  if sign == "brace" then
    -- the font's own brace, as high as the staves and with a width of its own
    local box = font:box("brace")
    local sx = brace_width(staves, d) / (box.right - box.left)
    local sy = (top - bottom) / (box.top - box.bottom)
    return { { op = "glyph", role = "system-sign", name = "brace", scale_x = sx, scale_y = sy,
      x = left - box.left * sx, y = bottom - box.bottom * sy, top = top, bottom = bottom } }
  elseif sign == "bracket" then
    local thickness = font.defaults.bracketThickness
    local y1, y2 = bottom - d.bracket_overhang, top + d.bracket_overhang
    local seam = 0.1 -- the stroke goes into the ends, so that no white line shows between them
    return {
      { op = "rule", role = "system-sign", x1 = left, x2 = left + thickness, y1 = y1 - seam, y2 = y2 + seam },
      { op = "glyph", role = "system-sign", name = "bracketTop", x = left, y = y2,
        top = y2 + font:box("bracketTop").top, bottom = y2 },
      { op = "glyph", role = "system-sign", name = "bracketBottom", x = left, y = y1,
        top = y1, bottom = y1 + font:box("bracketBottom").bottom },
    }
  end
  return {}
end

-- The vertical line at the left end of the staves. It covers the ends of the staff lines.
function M.line(x, top, bottom, options)
  local defaults = options.font.defaults
  local half = defaults.staffLineThickness / 2
  return { op = "rule", role = "system-line", x1 = x, x2 = x + defaults.thinBarlineThickness, y1 = bottom - half, y2 = top + half }
end

return M
