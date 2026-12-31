-- utqueant/timeline.lua: simultaneous events of measured voices.
-- Part of uTqueanT. Copyright (C) 2026 Laercio de Sousa.
-- SPDX-License-Identifier: GPL-3.0-or-later

local M = {}

-- Merge the already timed streams. Each cursor also visits voice.length,
-- even for an empty voice or a last note with no closing bar. At a given
-- time a voice either has events, continues its previous note (or rest),
-- or is finished. Its final column can still contain untimed events.
function M.build(voices)
  local columns, cursor = {}, {}
  for i in ipairs(voices) do cursor[i] = 1 end
  while true do
    local time
    for i, voice in ipairs(voices) do
      if cursor[i] then
        local event = voice.events[cursor[i]]
        local next_time = event and event.time or voice.length
        if not time or next_time < time then time = next_time end
      end
    end
    if not time then return columns end

    local column = { time = time, voices = {} }
    columns[#columns + 1] = column
    for i, voice in ipairs(voices) do
      local cell = { voice = voice, events = {} }
      column.voices[i] = cell
      local j = cursor[i]
      if j then
        local events = voice.events
        while events[j] and events[j].time == time do
          cell.events[#cell.events + 1] = events[j]
          j = j + 1
        end
        if time == voice.length then
          cell.ending = true
          cursor[i] = nil
        else
          if j == cursor[i] then cell.held = events[j - 1] end
          cursor[i] = j
        end
      end
    end
  end
end

-- Retain the per-voice event descriptions in the model. The shared
-- timeline refers back to them by ID and never duplicates their contents.
function M.describe(columns)
  local out = {}
  for k, column in ipairs(columns) do
    local voices = {}
    for i, cell in ipairs(column.voices) do
      local ids = {}
      for j, event in ipairs(cell.events) do ids[j] = event.id end
      voices[i] = { voice = cell.voice.id, events = ids, held = cell.held and cell.held.id, ending = cell.ending }
    end
    out[k] = { time = tostring(column.time), voices = voices }
  end
  return out
end

return M
