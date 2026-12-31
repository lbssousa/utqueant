-- utqueant/repeated.lua: the lyrics of one voice under the others.
-- Part of uTqueanT. Copyright (C) 2026 Laercio de Sousa.
-- SPDX-License-Identifier: GPL-3.0-or-later

local M = {}

M.values = { auto = true, ["true"] = true, ["false"] = true }

local function sings(event) return event.kind == "note" and not event.rest end

-- The first of these syllables, in order, that no note of the voice starts with.
local function without_note(source, voice)
  local attacks = {}
  for _, event in ipairs(voice.events) do
    if sings(event) then attacks[tostring(event.time)] = true end
  end
  for _, syllable in ipairs(source) do
    if not attacks[tostring(syllable.note.time)] then return syllable end
  end
end

-- The copies of the syllables of one stanza for a voice with a note for each one, or
-- nil and a note without a syllable. source: the syllables with notes, in order.
-- sounding(time): whether the voice of the lyrics has a note then.
local function fit(source, voice, sounding)
  local copies, starts = {}, {}
  for _, syllable in ipairs(source) do starts[tostring(syllable.note.time)] = syllable end
  local current, rested
  for _, event in ipairs(voice.events) do
    if event.kind == "note" and event.rest then
      rested = true
    elseif sings(event) then
      local syllable = starts[tostring(event.time)]
      if syllable then
        rested = false
        -- copied: it brings no slur, unlike a melisma that the author marked
        current = { note = event, last = event, stanza = syllable.stanza, text = syllable.text, origin = syllable.origin, copied = true }
        copies[#copies + 1] = current
      elseif current and not rested then
        current.last = event -- a melisma, up to the next syllable
      elseif current or not sounding(event.time) then
        return nil, event, current and "after a rest" or "before the first syllable"
      end
    end
  end
  return copies
end

-- The copies of all the stanzas for a voice, or nil and what prevents them. A syllable
-- without a note, in any stanza, is reported before a note without a syllable.
local function fit_all(stanzas, count, voice, sounding)
  for stanza = 1, count do
    local missing = stanzas[stanza] and without_note(stanzas[stanza], voice)
    if missing then
      return nil, ("it has no note that starts with the syllable '%s' of stanza %d, at %s")
        :format(missing.text and missing.text.source or "", stanza, tostring(missing.note.time))
    end
  end
  local all = {}
  for stanza = 1, count do
    if stanzas[stanza] then
      local copies, event, where = fit(stanzas[stanza], voice, sounding)
      if not copies then
        return nil, ("its note '%s' at %s, %s, has no syllable of stanza %d to sing"):format(event.id, tostring(event.time), where, stanza)
      end
      table.move(copies, 1, #copies, #all + 1, all)
    end
  end
  return all
end

-- Adds the copies to the notes, for the engraving only, and returns them as a list
-- together with a function that takes them away. The staves of an organ get none, and
-- a text of their own changes nothing. The model, its report and the alternative text
-- have what the author wrote. value: auto, true or false.
function M.add(score, value, warn)
  local added = {}
  local function remove()
    for _, copy in ipairs(added) do
      copy.note.syllables[copy.stanza] = nil
      if not next(copy.note.syllables) then copy.note.syllables = nil end
    end
  end
  if value == "false" or value == "auto" and #score.staves < 4 then return added, remove end
  local own, stanzas, source = {}, {}, nil
  local several = false
  for _, syllable in ipairs(score.syllables) do
    local voice = (syllable.note or syllable.bar).voice
    own[voice] = true
    if syllable.note and not voice.staff.group then
      several = several or source and source ~= voice
      source = source or voice
      stanzas[syllable.stanza] = stanzas[syllable.stanza] or {}
      table.insert(stanzas[syllable.stanza], syllable)
    end
  end
  if several then
    if value == "true" then
      warn(nil, "the lyrics are not repeated: several voices have lyrics of their own, and none is the source for the others")
    end
    return added, remove
  end
  if not source then return added, remove end
  local function sounding(time)
    for _, event in ipairs(source.events) do
      if sings(event) and event.time <= time and time < event.time + event.duration then return true end
    end
    return false
  end
  for _, voice in ipairs(score.voices) do
    local active = false
    for _, event in ipairs(voice.events) do active = active or sings(event) end
    if not own[voice] and active and not voice.staff.group then
      local copies, problem = fit_all(stanzas, score.stanzas, voice, sounding)
      if not copies then
        warn(voice.origin, ("the lyrics of the voice '%s' are not repeated under the voice '%s': %s"):format(source.id, voice.id, problem))
      else
        for _, copy in ipairs(copies) do
          copy.note.syllables = copy.note.syllables or {}
          copy.note.syllables[copy.stanza] = copy
          added[#added + 1] = copy
        end
      end
    end
  end
  return added, remove
end

return M
