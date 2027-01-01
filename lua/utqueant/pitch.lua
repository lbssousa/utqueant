-- utqueant/pitch.lua: reads notes such as g'4, bes, r2. and <c' e'>4.
-- Part of uTqueanT. Copyright (C) 2026 Laercio de Sousa.
-- SPDX-License-Identifier: GPL-3.0-or-later

--
-- Octaves follow LilyPond: c is C3, c' is C4 (middle C), c, is C2.
-- The number is the duration, never the octave (decision S1).

local fraction = require("utqueant.fraction")
local M = {}

local letters = { c = 0, d = 1, e = 2, f = 3, g = 4, a = 5, b = 6 }
local alterations = { [""] = 0, is = 1, isis = 2, es = -1, eses = -2 }
local short_flats = { s = -1, ses = -2 } -- es, as, eses, ases: only after e and a
local durations = { [1] = true, [2] = true, [4] = true, [8] = true, [16] = true, [32] = true, [64] = true }

-- step: diatonic distance from C0; alter: semitones
local function parse_pitch(text)
  local letter, alter, octave = text:match("^([a-g])([ies]*)([',]*)$")
  local value = alterations[alter] or (letter == "e" or letter == "a") and short_flats[alter]
  if not letter or not value then return nil end
  if octave:find("'") and octave:find(",") then return nil end
  local shift = octave:sub(1, 1) == "," and -#octave or #octave
  return { step = letters[letter] + 7 * (3 + shift), alter = value }
end

function M.parse_duration(text)
  if text == "" then return nil, true end
  local number, dots = text:match("^(%d+)(%.*)$")
  number = tonumber(number)
  if not number or not durations[number] then return nil, false end
  local base = fraction.new(1, number)
  local total, part = base, base
  for _ = 1, #dots do
    part = part * fraction.new(1, 2)
    total = total + part
  end
  return total, true, number, #dots
end

local parse_duration = M.parse_duration

-- The number of chant notes that a note of an organ lasts, as in d'*3~: returns it, or nil,
-- and the rest of the text without it; or false and a message.
local function take_count(rest, token)
  local before, digits, after = rest:match("^([^*]*)%*(%d*)(.*)$")
  if not before then return nil, rest end
  if before:find("[~()]") or not digits:find("^[1-9]%d?%d?%d?$") or after:find("^[^~()]") then
    return false, ("'%s' needs a whole number of chant notes after the note, as in d'*3 or d'*3~; several organ notes over one chant note are not engraved yet"):format(token)
  end
  return tonumber(digits), before .. after
end

-- One note, rest or chord: { pitches = {...} } or { rest = true }, plus
-- duration (a fraction), head (1, 2, 4...) and dots when a number is given, and count,
-- the number after a *. tie: there is a ~ after it; tied: { [number of a note] = its
-- name } for each ~ inside a chord. Never both.
function M.parse(text)
  local token = text:match("^%s*(.-)%s*$")
  local result = { pitches = {} }
  local names, rest = token:match("^<([^<>]+)>(.*)$")
  if names then
    local tied = {} -- the names of the pitches with a ~ of their own
    for name in names:gmatch("%S+") do
      local plain, ties = name:match("^(.-)(~*)$")
      local pitch = parse_pitch(plain)
      if not pitch then return nil, ("cannot read the pitch '%s' in '%s'"):format(name, token) end
      if #ties > 1 then return nil, ("duplicate tie marker '~' in '%s'"):format(token) end
      result.pitches[#result.pitches + 1] = pitch
      if ties ~= "" then tied[pitch] = plain end
    end
    table.sort(result.pitches, function(a, b)
      return a.step < b.step or (a.step == b.step and a.alter < b.alter)
    end)
    if #result.pitches == 0 then return nil, ("the chord '%s' has no notes"):format(token) end
    for i = 2, #result.pitches do
      local a, b = result.pitches[i - 1], result.pitches[i]
      if a.step == b.step and a.alter == b.alter then
        return nil, ("the chord '%s' has the same note twice"):format(token)
      end
    end
    for i, pitch in ipairs(result.pitches) do
      if tied[pitch] then
        result.tied = result.tied or {}
        result.tied[i] = tied[pitch]
      end
    end
  else
    local name
    name, rest = token:match("^([a-z',]+)(.*)$")
    if name == "r" then
      result.rest = true
    else
      local pitch = name and parse_pitch(name)
      if not pitch then return nil, ("cannot read the note '%s'"):format(token) end
      result.pitches[1] = pitch
    end
  end
  local count
  count, rest = take_count(rest, token)
  if count == false then return nil, rest end
  local dur_part, markers = rest:match("^([^~()]*)(.*)$")
  if markers ~= "" and markers:find("[^~()]") then
    return nil, ("cannot read the duration '%s' in '%s'"):format(rest, token)
  end
  local duration, ok, head, dots = parse_duration(dur_part)
  if not ok then return nil, ("cannot read the duration '%s' in '%s'"):format(rest, token) end
  if markers ~= "" then
    for i = 1, #markers do
      local ch = markers:sub(i, i)
      if ch == "~" then
        if result.tied then
          return nil, ("'%s' has '~' inside and after the chord; write it inside to tie some notes, or after the chord to tie those that the next one has too"):format(token)
        end
        if result.tie then return nil, ("duplicate tie marker '~' in '%s'"):format(token) end
        result.tie = true
      else
        result.slur_markers = result.slur_markers or {}
        result.slur_markers[#result.slur_markers + 1] = ch
      end
    end
  end
  result.duration, result.head, result.dots, result.count = duration, head, dots or 0, count
  return result
end

-- A note of \syl, which may have the letter w of a quilisma after it (decision A56);
-- then the result also has shape, and written, the text of the user for messages.
-- The w can come before or after a duration. Such notes are never valid, but this
-- way the message is about the quilisma.
local function parse_in_list(token)
  local note, message = M.parse(token)
  if note then return note end
  local name, duration = token:match("^(.+)w$"), ""
  if not name then name, duration = token:match("^([^%d]+)w(%d.*)$") end
  note = name and M.parse(name .. duration)
  if not note then return nil, message end
  note.shape, note.written = "quilisma", token
  return note
end

-- Several notes for \syl. A duration carries over to the next notes. A "/"
-- between two notes separates neumatic groups; then each note has the number
-- of its group in `group`.
function M.parse_list(text)
  local notes, last = {}, nil
  local group, separated = 1, false -- separated: the last token was a "/"
  for chord in text:gmatch("<[^<>]*>") do
    if chord:find("/", 1, true) then
      return nil, ("the separator '/' cannot be inside the chord '%s'"):format(chord)
    end
  end
  text = text:gsub("<[^<>]*>", function(chord) return (chord:gsub("%s+", "\1")) end):gsub("/", " / ")
  for token in text:gmatch("%S+") do
    if token == "/" then
      if #notes == 0 then return nil, "the separator '/' needs a note before it" end
      if separated then return nil, "there are two separators '/' without a note between them" end
      group, separated = group + 1, true
      goto continue
    end
    separated = false
    local note, message = parse_in_list((token:gsub("\1", " ")))
    if not note then return nil, message end
    if note.duration then
      last = note
    elseif last then
      note.duration, note.head, note.dots = last.duration, last.head, last.dots
    end
    note.group = group
    notes[#notes + 1] = note
    ::continue::
  end
  if separated then return nil, "the separator '/' needs a note after it" end
  if group == 1 then
    for _, note in ipairs(notes) do note.group = nil end
  end
  if #notes == 0 then return nil, "a syllable needs at least one note" end
  return notes
end

-- Staff position of a clef: the step written on the centre line, plus the
-- SMuFL glyph and the position of its reference line, in staff spaces.
M.clefs = {
  treble = { center = 34, glyph = "gClef", line = -1 },
  ["treble_8"] = { center = 27, glyph = "gClef8vb", line = -1 },
  bass = { center = 22, glyph = "fClef", line = 1 },
  alto = { center = 28, glyph = "cClef", line = 0 },
  tenor = { center = 26, glyph = "cClef", line = 1 },
}

function M.position(pitch, clef) return (pitch.step - M.clefs[clef].center) / 2 end

return M
