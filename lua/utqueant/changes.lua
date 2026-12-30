-- utqueant/changes.lua: clef, key and meter changes, and the note or bar each one goes with.
-- Part of uTqueanT. Copyright (C) 2026 Laercio de Sousa.
-- SPDX-License-Identifier: GPL-3.0-or-later

--
-- No geometry here. Only the outcome of all the changes between two notes is
-- shown: several in a row leave the last one, and one that leaves things as
-- they were prints nothing. The printed signs go with the last visible bar
-- between those notes (the clef follows a virgula and precedes
-- any other bar, the signature follows both) or, without
-- one, before the next note.
--
-- Where a repeat starts, the signs go with that bar, both before it, and not with
-- another bar in the row. The exception is a repeat-start after a bar of full
-- height: the signs go with that bar. This is within a line. At a break they go
-- with the bar that ends the line, as anywhere else: see last_visible.

local bars = require("utqueant.bars")
local meter = require("utqueant.meter")
local M = {}

-- Of several bars in a row, the index of the one where a line break falls,
-- because a repeat starts there: the last such bar. nil without any.
function M.opener(row)
  for i = #row, 1, -1 do
    local repeats = bars.repeats(row[i].type)
    if repeats and repeats ~= "end" then return i end
  end
end

-- The index of the last visible bar before the one at `index`, or nil.
function M.last_visible(row, index)
  for i = index - 1, 1, -1 do
    if bars.is_visible(row[i].type) then return i end
  end
end

-- Does a bar before the one at `index` already end the line at a break? A virgula
-- does not. Otherwise a repeat-start has to leave a single bar there.
function M.line_ends(row, index)
  for i = 1, index - 1 do
    if bars.is_visible(row[i].type) and not bars.is_comma(row[i].type) then return true end
  end
  return false
end

-- events: those of one voice, in order; clef, key, initial_meter: those of its
-- staff before them (initial_meter is optional). Returns
--   * per note or bar, { clef, key, meter }: what a line that begins there shows;
--   * per note or visible bar, the change it carries: { clef = new clef or nil,
--     key = new key or nil, meter = new meter or nil, old_key, in_clef = the
--     clef in force after it, clef_id, key_id, meter_id };
--   * the change after the last note, if no visible bar carries it.
function M.resolve(events, clef, key, initial_meter)
  local states, carried = {}, {}
  local state = { clef = clef, key = key, meter = initial_meter }
  local wanted, bar = { clef = clef, key = key, meter = initial_meter }, nil
  local row = {} -- the bars since the last note
  local function close(event)
    local new_meter = not meter.equal(wanted.meter, state.meter) and wanted.meter or nil
    local change = {
      clef = wanted.clef ~= state.clef and wanted.clef or nil,
      key = wanted.key ~= state.key and wanted.key or nil,
      meter = new_meter,
      old_key = state.key, in_clef = wanted.clef,
      clef_id = wanted.clef_id, key_id = wanted.key_id, meter_id = wanted.meter_id,
    }
    state = { clef = wanted.clef, key = wanted.key, meter = wanted.meter }
    if not change.clef and not change.key and not change.meter then return end
    local carrier = bar or event
    local opener = M.opener(row)
    if opener then
      carrier = row[opener]
      local before = bars.repeats(carrier.type) == "start" and row[M.last_visible(row, opener)]
      if before and bars.is_full(before.type) then carrier = before end
    end
    if not carrier then return change end
    carried[carrier] = change
  end
  for _, event in ipairs(events) do
    if event.kind == "clef" then
      wanted.clef, wanted.clef_id = event.clef, event.id
    elseif event.kind == "key" then
      wanted.key, wanted.key_id = event.key, event.id
    elseif event.kind == "meter" then
      wanted.meter, wanted.meter_id = event.meter, event.id
    elseif event.kind == "bar" then
      if bars.is_visible(event.type) then bar = event end
      row[#row + 1] = event
      states[event] = state
    elseif event.kind == "note" then
      close(event)
      bar, row = nil, {}
      states[event] = state
    end
  end
  return states, carried, close()
end

return M
