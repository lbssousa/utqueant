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

function M.from_metadata(text)
  local data = json.decode(text)
  local font = setmetatable({ name = data.fontName, version = data.fontVersion, boxes = {}, defaults = {} }, Font)
  for name in pairs(M.codepoints) do
    local box = data.glyphBBoxes[name]
    if box then
      font.boxes[name] = {
        left = box.bBoxSW[1], bottom = box.bBoxSW[2], right = box.bBoxNE[1], top = box.bBoxNE[2],
      }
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
