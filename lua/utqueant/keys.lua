-- utqueant/keys.lua: key signatures and the signs they leave to the notes.
-- Part of uTqueanT. Copyright (C) 2026 Laercio de Sousa.
-- SPDX-License-Identifier: GPL-3.0-or-later

--
-- A key is a whole number: 2 is two sharps, -3 three flats, 0 none. It names
-- no tonic and no mode.

local bars = require("utqueant.bars")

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

-- The signs that announce a new key: its signature or, when it has none, a
-- natural for each sign of the old one.
function M.change(old, new, clef)
  if new ~= 0 then return M.signature(new, clef) end
  local signs = M.signature(old, clef)
  for _, sign in ipairs(signs) do sign.alter = 0 end
  return signs
end

-- What the signature does to a note, by its diatonic step: -1, 0 or 1.
function M.alteration(key, step)
  for i = 1, math.abs(key) do
    if step % 7 == sharp_order[key > 0 and i or 8 - i] then return key > 0 and 1 or -1 end
  end
  return 0
end

-- Does another note of the chord have the same step as note i, with another alteration?
function M.altered_unison(pitches, i)
  local function same(other) return other and other.step == pitches[i].step end
  return same(pitches[i - 1]) or same(pitches[i + 1]) or false
end

-- Is such a note beside one that is not tied, as in g'4~ <g' gis'>4? Then it shows its sign
-- even if it is tied itself. If both are tied, nothing begins and neither shows one.
local function beside_new(event, i)
  local held = event.held or {}
  local function new(k)
    local other = event.pitches[k]
    return other and other.step == event.pitches[i].step and not held[k]
  end
  return new(i - 1) or new(i + 1) or false
end

-- Does a visible bar end the accidentals of the measure? Not a division inside it. A
-- single or double bar that an organ has there is an ordinary one, and does.
function M.ends_accidentals(bar) return not bar.inside or bars.is_metrical(bar.type) end

-- Mark in again the steps whose accidental, in active, is not that of the signature.
function M.remind(again, active, key)
  for step, alter in pairs(active) do
    if alter and alter ~= M.alteration(key, step) then again[step] = true end
  end
end

local split = "split" -- in active: the two voices of a staff had different alterations at once

-- The signs of the measured notes that begin together on one staff. struck: for each voice
-- { event, changed = whether the key is new since its note before }. active: by step, the
-- alteration in force, false after a chord with two different ones, or split; again: the
-- steps whose next note repeats its sign. Adds to shown, by event, { [index] = alteration }.
-- All notes are read against the same state, which is changed after that.
function M.strike(struck, key, active, again, shown)
  local notes, order = {}, {} -- by step
  for _, item in ipairs(struck) do
    local event = item.event
    shown[event] = {}
    for i, pitch in ipairs(event.rest and {} or event.pitches) do
      if not notes[pitch.step] then
        notes[pitch.step] = {}
        order[#order + 1] = pitch.step
      end
      table.insert(notes[pitch.step], { event = event, i = i, alter = pitch.alter, changed = item.changed, held = event.held and event.held[i] })
    end
  end
  for _, step in ipairs(order) do
    local usual, before = M.alteration(key, step), active[step]
    local crossed, repeated = false, again[step]
    for _, a in ipairs(notes[step]) do
      for _, b in ipairs(notes[step]) do crossed = crossed or a.event ~= b.event and a.alter ~= b.alter end
    end
    for _, note in ipairs(notes[step]) do
      local sign
      if crossed then -- both voices show theirs, also if they are tied
        sign, active[step] = true, split
      elseif M.altered_unison(note.event.pitches, note.i) then
        sign = not note.held or note.changed or before == split or beside_new(note.event, note.i)
        if sign then active[step] = false end
      else
        local current = before
        if note.held and before ~= split then
          current = note.changed and usual or note.alter -- it goes on, or is compared with the new key
        elseif current == nil then
          current = usual
        end
        sign = note.alter ~= current or repeated and not note.held
        if sign then active[step], again[step] = note.alter, nil end
      end
      if sign then shown[note.event][note.i] = note.alter end
    end
  end
end

-- Which notes show a sign. events: those of one voice, in order; key: the one
-- in force before them, up to the first event that changes it; mode: "free"
-- (default) or "measured"; reminded: the notes that follow a division through all staves,
-- written in another voice, after which signs are printed again. Returns, per note event, { [index of the pitch] =
-- alteration to print }, 0 for a natural.
-- In chant an accidental applies only to its own note (decision A22), so each
-- note is compared with the signature alone. In measured music an accidental
-- applies to the same diatonic step (same pitch and octave) until the next
-- visible barline or key change; invisible bars do not reset it, nor does a chant
-- division inside a measure (but the bar that an organ has there does). A note tied
-- across a barline on the same line carries its accidental without reprinting
-- it, and does not extend that accidental to later untied notes in the new
-- measure; a key change between tied notes prints the accidental if and only
-- if the pitch differs from the new key signature. In a chord with two
-- alterations of one step both show their signs, and so does the next note there.
-- After a maior or a finalis inside a measure the signs in force go on, and the next note
-- of each step that has one shows it again, if it is not tied to the note before.
-- tied: an organ under free chant, with its ties drawn. Each of its notes is compared with
-- the signature alone too, but one tied to the note before does not repeat the sign, and
-- two alterations of one step in a chord both show theirs.
-- In a chord each note counts by itself: event.held says which ones are tied. The
-- exception is a tied note beside another alteration of its step: see beside_new.
function M.signs(events, key, mode, reminded, tied)
  local shown = {}
  local measured = mode == "measured"
  local active = measured and {} or nil
  local again = {} -- the steps whose next note repeats its sign
  local prev_note_key = key
  for _, event in ipairs(events) do
    if event.kind == "key" then
      key = event.key
    elseif measured and event.kind == "bar" then
      if not event.type or bars.is_visible(event.type) and M.ends_accidentals(event) then active, again = {}, {}
      elseif bars.reminds(event.type) then M.remind(again, active, key) end
    elseif event.kind == "note" then
      local key_changed = key ~= prev_note_key
      if measured and (key_changed or event.restarts) then active, again = {}, {} end
      if measured and reminded and reminded[event] then M.remind(again, active, key) end
      if measured then
        M.strike({ { event = event, changed = key_changed } }, key, active, again, shown)
      else
        local signs = {}
        for i, pitch in ipairs(event.rest and {} or event.pitches) do
          local held = event.held and event.held[i]
          if not (tied and held) or key_changed or beside_new(event, i) then
            if pitch.alter ~= M.alteration(key, pitch.step) or M.altered_unison(event.pitches, i) then signs[i] = pitch.alter end
          end
        end
        shown[event] = signs
      end
      prev_note_key = key
    end
  end
  return shown
end

return M
