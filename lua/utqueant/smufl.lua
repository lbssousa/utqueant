-- utqueant/smufl.lua: music font metadata in staff spaces.
-- Part of UtQueant. Copyright (C) 2026 Laercio de Sousa.
-- SPDX-License-Identifier: GPL-3.0-or-later

local json = require("utqueant.json")
local M = {}

M.codepoints = {
  gClef = 0xE050, gClef8vb = 0xE052, cClef = 0xE05C, fClef = 0xE062,
  gClefChange = 0xE07A, cClefChange = 0xE07B, fClefChange = 0xE07C,
  noteheadDoubleWhole = 0xE0A0, noteheadDoubleWholeSquare = 0xE0A1, noteheadBlack = 0xE0A4,
  noteheadParenthesisLeft = 0xE0F5, noteheadParenthesisRight = 0xE0F6,
  accidentalFlat = 0xE260, accidentalNatural = 0xE261, accidentalSharp = 0xE262,
  accidentalDoubleSharp = 0xE263, accidentalDoubleFlat = 0xE264,
  repeatDot = 0xE044,
  breathMarkComma = 0xE4CE,
}

-- Used when a font leaves out an engraving default.
local fallback = {
  staffLineThickness = 0.13, legerLineThickness = 0.16, legerLineExtension = 0.4,
  thinBarlineThickness = 0.16, thickBarlineThickness = 0.5,
  slurEndpointThickness = 0.1, slurMidpointThickness = 0.22,
  barlineSeparation = 0.4, thinThickBarlineSeparation = 0.4, repeatBarlineDotSeparation = 0.16,
}

local Font = {}
Font.__index = Font

-- Ink of a glyph: { left, bottom, right, top }
function Font:box(name)
  local box = self.boxes[name]
  if not box then
    error(("the music font %s has no metrics for the glyph '%s'"):format(self.name, name), 0)
  end
  return box
end

-- The small form of a clef: the font's own change glyph, or the normal one with
-- a scale. The scale is that of the font's G clefs, so that all the clef changes
-- of a font look equally large; without them it is two thirds.
function Font:small_clef(name)
  if self.boxes[name .. "Change"] then return name .. "Change" end
  local normal, change = self.boxes.gClef, self.boxes.gClefChange
  return name, change and (change.top - change.bottom) / (normal.top - normal.bottom) or 2 / 3
end

-- One side of a glyph's ink as steps { x1, x2, top }: its box without the
-- corners that the font declares empty (the cutOut* anchors). side: 1 for the
-- upper side; -1 for the lower one, with the sign of every height changed.
function Font:outline(name, side)
  local key = side .. name
  local steps = self.steps[key]
  if not steps then
    local box, cut = self:box(name), self.cuts[name] or {}
    local west, east = cut.nw, cut.ne
    if side < 0 then west, east = cut.sw, cut.se end
    local x1, x2 = box.left, box.right
    steps = {}
    if west then
      steps[1] = { x1 = x1, x2 = west[1], top = side * west[2] }
      x1 = west[1]
    end
    if east then
      steps[#steps + 1] = { x1 = east[1], x2 = x2, top = side * east[2] }
      x2 = east[1]
    end
    steps[#steps + 1] = { x1 = x1, x2 = x2, top = side > 0 and box.top or -box.bottom }
    self.steps[key] = steps
  end
  return steps
end

function M.from_metadata(text)
  local data = json.decode(text)
  local font = setmetatable({ name = data.fontName, version = data.fontVersion, boxes = {}, defaults = {}, cuts = {}, steps = {} }, Font)
  for name in pairs(M.codepoints) do
    local box = data.glyphBBoxes[name]
    if box then
      font.boxes[name] = {
        left = box.bBoxSW[1], bottom = box.bBoxSW[2], right = box.bBoxNE[1], top = box.bBoxNE[2],
      }
      local anchors = (data.glyphsWithAnchors or {})[name]
      if anchors then
        font.cuts[name] = { nw = anchors.cutOutNW, ne = anchors.cutOutNE, sw = anchors.cutOutSW, se = anchors.cutOutSE }
      end
    end
  end
  for key, value in pairs(fallback) do
    font.defaults[key] = data.engravingDefaults[key] or value
  end
  return font
end

-- Metadata file names tried for a font name, in order.
function M.metadata_names(name)
  return { name .. ".json", name:lower() .. "_metadata.json", name:lower() .. ".json" }
end

return M
