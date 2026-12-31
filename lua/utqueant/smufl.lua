-- utqueant/smufl.lua: music font metadata in staff spaces.
-- Part of uTqueanT. Copyright (C) 2026 Laercio de Sousa.
-- SPDX-License-Identifier: GPL-3.0-or-later

local json = require("utqueant.json")
local M = {}

M.codepoints = {
  brace = 0xE000, bracketTop = 0xE003, bracketBottom = 0xE004,
  gClef = 0xE050, gClef8vb = 0xE052, cClef = 0xE05C, fClef = 0xE062,
  gClefChange = 0xE07A, cClefChange = 0xE07B, fClefChange = 0xE07C,
  timeSig0 = 0xE080, timeSig1 = 0xE081, timeSig2 = 0xE082, timeSig3 = 0xE083, timeSig4 = 0xE084,
  timeSig5 = 0xE085, timeSig6 = 0xE086, timeSig7 = 0xE087, timeSig8 = 0xE088, timeSig9 = 0xE089,
  timeSigCommon = 0xE08A, timeSigCutCommon = 0xE08B,
  noteheadDoubleWhole = 0xE0A0, noteheadDoubleWholeSquare = 0xE0A1,
  noteheadWhole = 0xE0A2, noteheadHalf = 0xE0A3, noteheadBlack = 0xE0A4,
  noteheadParenthesisLeft = 0xE0F5, noteheadParenthesisRight = 0xE0F6,
  augmentationDot = 0xE1E7,
  flag8thUp = 0xE240, flag8thDown = 0xE241, flag16thUp = 0xE242, flag16thDown = 0xE243,
  flag32ndUp = 0xE244, flag32ndDown = 0xE245, flag64thUp = 0xE246, flag64thDown = 0xE247,
  accidentalFlat = 0xE260, accidentalNatural = 0xE261, accidentalSharp = 0xE262,
  accidentalDoubleSharp = 0xE263, accidentalDoubleFlat = 0xE264,
  restWhole = 0xE4E3, restHalf = 0xE4E4, restQuarter = 0xE4E5, rest8th = 0xE4E6,
  rest16th = 0xE4E7, rest32nd = 0xE4E8, rest64th = 0xE4E9,
  repeatDot = 0xE044,
  breathMarkComma = 0xE4CE,
}

for digit = 0, 9 do M.codepoints["tuplet" .. digit] = 0xE880 + digit end

-- Used when a font leaves out an engraving default.
local fallback = {
  staffLineThickness = 0.13, legerLineThickness = 0.16, legerLineExtension = 0.4,
  tupletBracketThickness = 0.1,
  stemThickness = 0.12, beamThickness = 0.5, beamSpacing = 0.25,
  thinBarlineThickness = 0.16, thickBarlineThickness = 0.5,
  slurEndpointThickness = 0.1, slurMidpointThickness = 0.22,
  tieEndpointThickness = 0.1, tieMidpointThickness = 0.22,
  bracketThickness = 0.5,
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

-- Named SMuFL anchor { x, y } for a glyph, or nil if absent.
function Font:anchor(name, anchor_name)
  local anchors = self.anchors[name]
  return anchors and anchors[anchor_name] or nil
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
  local font = setmetatable({ name = data.fontName, version = data.fontVersion, boxes = {}, defaults = {}, anchors = {}, cuts = {}, steps = {} }, Font)
  for name in pairs(M.codepoints) do
    local box = data.glyphBBoxes[name]
    if box then
      font.boxes[name] = {
        left = box.bBoxSW[1], bottom = box.bBoxSW[2], right = box.bBoxNE[1], top = box.bBoxNE[2],
      }
      local anchors = (data.glyphsWithAnchors or {})[name]
      if anchors then
        font.anchors[name] = anchors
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
