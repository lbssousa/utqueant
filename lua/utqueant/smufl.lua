-- utqueant/smufl.lua: music font metadata in staff spaces.
-- Part of UtQueant. Copyright (C) 2026 Laercio de Sousa.
-- SPDX-License-Identifier: GPL-3.0-or-later

local json = require("utqueant.json")
local M = {}

M.codepoints = {
  gClef = 0xE050, gClef8vb = 0xE052, cClef = 0xE05C, fClef = 0xE062,
  noteheadDoubleWhole = 0xE0A0, noteheadBlack = 0xE0A4,
  accidentalFlat = 0xE260, accidentalNatural = 0xE261, accidentalSharp = 0xE262,
  accidentalDoubleSharp = 0xE263, accidentalDoubleFlat = 0xE264,
  breathMarkComma = 0xE4CE,
}

-- Used when a font leaves out an engraving default.
local fallback = {
  staffLineThickness = 0.13, legerLineThickness = 0.16, legerLineExtension = 0.4,
  thinBarlineThickness = 0.16, thickBarlineThickness = 0.5,
  slurEndpointThickness = 0.1, slurMidpointThickness = 0.22,
  barlineSeparation = 0.4, thinThickBarlineSeparation = 0.4,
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

-- The upper side of a glyph's ink as steps { x1, x2, top }: its box without the
-- upper corners that the font declares empty (cutOutNW and cutOutNE).
function Font:tops(name)
  local steps = self.steps[name]
  if not steps then
    local box, cut = self:box(name), self.cuts[name] or {}
    local x1, x2 = box.left, box.right
    steps = {}
    if cut.nw then
      steps[1] = { x1 = x1, x2 = cut.nw[1], top = cut.nw[2] }
      x1 = cut.nw[1]
    end
    if cut.ne then
      steps[#steps + 1] = { x1 = cut.ne[1], x2 = x2, top = cut.ne[2] }
      x2 = cut.ne[1]
    end
    steps[#steps + 1] = { x1 = x1, x2 = x2, top = box.top }
    self.steps[name] = steps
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
      if anchors then font.cuts[name] = { nw = anchors.cutOutNW, ne = anchors.cutOutNE } end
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
