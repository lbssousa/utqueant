-- utqueant/changes.lua: clef and key changes, and the note or bar each one goes with.
-- Part of UtQueant. Copyright (C) 2026 Laercio de Sousa.
-- SPDX-License-Identifier: GPL-3.0-or-later

--
-- No geometry here. Only the outcome of all the changes between two notes is
-- shown: several in a row leave the last one, and one that leaves things as
-- they were prints nothing. The printed signs go with the last visible bar
-- between those notes (the clef follows a virgula and precedes
-- any other bar, the signature follows both) or, without
-- one, before the next note.

local bars = require("utqueant.bars")
local M = {}

-- events: those of one voice, in order; clef, key: those of its staff before
-- them. Returns
--   * per note or bar, { clef, key }: what a line that begins there shows;
--   * per note or visible bar, the change it carries: { clef = new clef or nil,
--     key = new key or nil, old_key, in_clef = the clef in force after it,
--     clef_id, key_id };
--   * the change after the last note, if no visible bar carries it.
function M.resolve(events, clef, key)
  local states, carried = {}, {}
  local state = { clef = clef, key = key }
  local wanted, bar = { clef = clef, key = key }, nil
  local function close(event)
    local change = {
      clef = wanted.clef ~= state.clef and wanted.clef or nil,
      key = wanted.key ~= state.key and wanted.key or nil,
      old_key = state.key, in_clef = wanted.clef,
      clef_id = wanted.clef_id, key_id = wanted.key_id,
    }
    state = { clef = wanted.clef, key = wanted.key }
    if not change.clef and not change.key then return end
    local carrier = bar or event
    bar = nil
    if not carrier then return change end
    carried[carrier] = change
  end
  for _, event in ipairs(events) do
    if event.kind == "clef" then
      wanted.clef, wanted.clef_id = event.clef, event.id
    elseif event.kind == "key" then
      wanted.key, wanted.key_id = event.key, event.id
    elseif event.kind == "bar" then
      if bars.is_visible(event.type) then bar = event end
      states[event] = state
    else
      close(event)
      bar = nil
      states[event] = state
    end
  end
  return states, carried, close()
end

return M
