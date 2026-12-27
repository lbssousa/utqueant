-- utqueant/keys.lua: key signatures and the signs they leave to the notes.
-- Part of UtQueant. Copyright (C) 2026 Laercio de Sousa.
-- SPDX-License-Identifier: GPL-3.0-or-later

--
-- A key is a whole number: 2 is two sharps, -3 three flats, 0 none. It names
-- no tonic and no mode.

local M = {}

-- Letters in the order in which signatures add them, counted from c = 0; flats
-- come in the opposite order.
local sharp_order = { 3, 0, 4, 1, 5, 2, 6 } -- f c g d a e b

-- Height of each sign in staff spaces from the centre line, in that order.
local treble = {
  sharps = { 2, 0.5, 2.5, 1, -0.5, 1.5, 0 },
  flats = { 0, 1.5, -0.5, 1, -1, 0.5, -1.5 },
}
local heights = {
  treble = treble,
  ["treble_8"] = treble,
  bass = {
    sharps = { 1, -0.5, 1.5, 0, -1.5, 0.5, -1 },
    flats = { -1, 0.5, -1.5, 0, -2, -0.5, -2.5 },
  },
  alto = {
    sharps = { 1.5, 0, 2, 0.5, -1, 1, -0.5 },
    flats = { -0.5, 1, -1, 0.5, -1.5, 0, -2 },
  },
  -- the sharps start low, so that none needs a ledger line
  tenor = {
    sharps = { -1, 1, -0.5, 1.5, 0, 2, 0.5 },
    flats = { 0.5, 2, 0, 1.5, -0.5, 1, -1 },
  },
}

-- The key written as text, or nil and a message.
function M.parse(text)
  local key = tonumber(tostring(text):match("^%s*([+-]?%d+)%s*$"))
  if not key or key < -7 or key > 7 then
    return nil, ("the key must be a whole number from -7 (seven flats) to 7 (seven sharps), not '%s'"):format(text)
  end
  return key
end

-- The signs of a signature from left to right: { { alter = 1 or -1, y }, ... }
function M.signature(key, clef)
  local signs = {}
  local list = heights[clef][key > 0 and "sharps" or "flats"]
  for i = 1, math.abs(key) do signs[i] = { alter = key > 0 and 1 or -1, y = list[i] } end
  return signs
end

-- What the signature does to a note, by its diatonic step: -1, 0 or 1.
function M.alteration(key, step)
  for i = 1, math.abs(key) do
    if step % 7 == sharp_order[key > 0 and i or 8 - i] then return key > 0 and 1 or -1 end
  end
  return 0
end

-- Which notes show a sign. events: those of one voice, in order. Returns, per
-- note event, { [index of the pitch] = alteration to print }, 0 for a natural.
-- For now each note is compared with the signature alone. How long an
-- accidental stays valid is not decided; that rule belongs here, where the
-- notes, syllables and bars before each note are at hand.
function M.signs(events, key)
  local shown = {}
  for _, event in ipairs(events) do
    if event.kind == "note" then
      local signs = {}
      for i, pitch in ipairs(event.pitches) do
        if pitch.alter ~= M.alteration(key, pitch.step) then signs[i] = pitch.alter end
      end
      shown[event] = signs
    end
  end
  return shown
end

return M
