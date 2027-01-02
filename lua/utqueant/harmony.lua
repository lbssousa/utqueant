-- utqueant/harmony.lua: candidate chord symbols for one sonority.
-- Part of uTqueanT. Copyright (C) 2027 Laercio de Sousa.
-- SPDX-License-Identifier: GPL-3.0-or-later

local symbols = require("utqueant.symbols")
local M = {}

local natural = { [0] = 0, 2, 4, 5, 7, 9, 11 }
local function height(p)
  return 12 * (p.step // 7) + natural[p.step % 7] + p.alter
end

local function name(p)
  local i = p.step % 7 + 1
  return ("CDEFGAB"):sub(i, i) .. (p.alter < 0 and "b" or "#"):rep(math.abs(p.alter))
end

-- Complete chords only. Each interval gives both the degree and the number
-- of semitones above the root, so a diminished seventh is not a major sixth.
local qualities = {
  ["1:0 5:7"] = "5",
  ["1:0 3:4 5:7"] = "",
  ["1:0 3:3 5:7"] = "m",
  ["1:0 3:3 5:6"] = "dim",
  ["1:0 3:4 5:8"] = "aug",
  ["1:0 2:2 5:7"] = "sus2",
  ["1:0 4:5 5:7"] = "sus4",
  ["1:0 3:4 5:7 6:9"] = "6",
  ["1:0 3:3 5:7 6:9"] = "m6",
  ["1:0 3:4 5:7 7:10"] = "7",
  ["1:0 3:3 5:7 7:10"] = "m7",
  ["1:0 3:4 5:7 7:11"] = "7M",
  ["1:0 3:3 5:7 7:11"] = "m7M",
  ["1:0 3:3 5:6 7:9"] = "dim7",
  ["1:0 3:3 5:6 7:10"] = "m7(b5)",
  ["1:0 3:4 5:8 7:10"] = "7(#5)",
  ["1:0 4:5 5:7 7:10"] = "7sus4",
}

-- Supply all sounding pitches, including held notes. Keep competing readings
-- for the phrase analysis. The order of the result implies no preference.
function M.candidates(pitches)
  local notes, bass = {}, nil
  for _, p in ipairs(pitches) do
    notes[name(p)] = p
    if not bass or height(p) < height(bass) then bass = p end
  end
  local result = {}
  for letter, root in pairs(notes) do
    local intervals = {}
    for _, p in pairs(notes) do
      local degree = (p.step - root.step) % 7 + 1
      local distance = (height(p) - height(root)) % 12
      intervals[#intervals + 1] = degree .. ":" .. distance
    end
    table.sort(intervals)
    local quality = qualities[table.concat(intervals, " ")]
    if quality then
      local slash = letter == name(bass) and "" or "/" .. name(bass)
      result[#result + 1] = symbols.parse(letter .. quality .. slash)
    end
  end
  table.sort(result, function(a, b) return a.text < b.text end)
  return result
end

return M
