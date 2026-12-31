-- utqueant/paired.lua: two independent measured voices on each staff.
-- Part of uTqueanT. Copyright (C) 2026 Laercio de Sousa.
-- SPDX-License-Identifier: GPL-3.0-or-later

local bars = require("utqueant.bars")
local keys = require("utqueant.keys")
local meter = require("utqueant.meter")
local M = {}

local function collect(cell)
  local changes, note, reset = {}
  for _, event in ipairs(cell.events) do
    local kind = event.kind
    if kind == "note" then note = event
    elseif kind == "bar" then reset = reset or bars.is_visible(event.type)
    elseif kind == "clef" or kind == "meter" or kind == "key" then changes[kind] = event end
  end
  return changes, note, reset
end

-- Read both attacks against the same state. A split alteration leaves
-- the step undecided until its next attack, even if that is a natural.
local function signs_at(note, key, previous, active, shown)
  if not note then return end
  shown[note] = {}
  local p = note.pitches[1]
  if not p then return end
  local current = active[p.step]
  local signature = keys.alteration(key, p.step)
  if note.tie_from and current ~= false then
    if previous == key then return end
    current = signature
  end
  if current == nil then current = signature end
  if current ~= p.alter then shown[note][1] = p.alter end
end

-- Build a view for engraving, leaving the timed voices and event IDs
-- intact. A final change belongs to the staff and travels with the
-- continuing voice, or with the last voice if the staff ends here.
local function project(part, cell, effective, own)
  local events = part.events
  if effective then
    for _, event in ipairs(effective) do events[#events+1] = own[event.kind] or event end
  end
  for _, event in ipairs(cell.events) do
    local kind = event.kind
    if kind ~= "clef" and kind ~= "key" and kind ~= "meter" then
      events[#events+1] = event
    end
  end
end

local function same(kind, x, y)
  if kind == "meter" then return meter.equal(x, y) end
  return x == y
end

local function staff_changes(up, down, tick, state, ac, bc)
  local ca, cb = tick.voices[up.index], tick.voices[down.index]
  local live_a, live_b = tick.time < up.voice.length, tick.time < down.voice.length
  local effective = {}
  for _, kind in ipairs { "clef", "key", "meter" } do
    local x, y = ac[kind], bc[kind]
    local va = x and x[kind] or state[kind]
    local vb = y and y[kind] or state[kind]
    if (live_a and live_b or x and y) and not same(kind, va, vb) then
      return nil, { origin = (x or y).origin, message =
        ("both voices of staff '%s' need the same %s change at %s"):format(up.staff.id, kind, tick.time) }
    end
    local chosen = x or y
    if chosen and not same(kind, state[kind], chosen[kind]) then
      effective[#effective+1] = chosen
      state[kind] = chosen[kind]
    end
  end
  local ended = not live_a and not live_b
  project(up, ca, (live_a or ended and ca.ending) and effective, ac)
  project(down, cb, (live_b or ended and not ca.ending and cb.ending) and effective, bc)
  return true
end

function M.prepare(parts, timeline)
  local group_bar = {}
  for _, tick in ipairs(timeline) do
    for _, cell in ipairs(tick.voices) do
      for _, event in ipairs(cell.events) do
        if event.kind == "bar" and event.span == "group" and bars.is_visible(event.type) then
          group_bar[tick] = true
        end
      end
    end
  end
  for i = 1, #parts, 2 do
    local up, down = parts[i], parts[i + 1]
    local active, shown, key = {}, {}, up.staff.key
    local old_a, old_b = key, key
    local state = { clef = up.staff.clef, key = key, meter = up.staff.meter }
    up.final_state, down.final_state = state, state
    up.events, down.events = {}, {}
    up.signs, down.signs = shown, shown
    up.bar_before, down.bar_before = {}, {}
    for _, tick in ipairs(timeline) do
      local ac, a, ar = collect(tick.voices[up.index])
      local bc, b, br = collect(tick.voices[down.index])
      local ok, problem = staff_changes(up, down, tick, state, ac, bc)
      if not ok then return nil, problem end
      local boundary = ar or br or group_bar[tick]
      if a and boundary and not ar then up.bar_before[a] = true end
      if b and boundary and not br then down.bar_before[b] = true end
      if boundary or state.key ~= key then active = {} end
      key = state.key
      signs_at(a, key, old_a, active, shown)
      signs_at(b, key, old_b, active, shown)
      if a then old_a = key end
      if b then old_b = key end
      local p, q = a and a.pitches[1], b and b.pitches[1]
      if p and q and p.step == q.step and p.alter ~= q.alter then
        shown[a][1], shown[b][1], active[p.step] = p.alter, q.alter, false
      else
        if p and shown[a][1] then active[p.step] = p.alter end
        if q and shown[b][1] then active[q.step] = q.alter end
      end
    end
  end
  return true
end

-- Stay on the line grid, including when both parts rest at the same time.
local function move_rest(col, dir, other)
  local y = col.positions[1]
  local edge = dir == 1 and col.box.bottom or -col.box.top
  local limit = 0
  if other and not other.rest then
    limit = dir * other.positions[1] + (dir == 1 and other.box.top or -other.box.bottom)
  end
  local target = dir * math.max(1, math.ceil(limit + 0.2 - edge))
  for _, dot in ipairs(col.dots or {}) do
    local dy = target - y
    dot.y, dot.top, dot.bottom = dot.y + dy, dot.top + dy, dot.bottom + dy
  end
  col.positions[1] = target
end

-- Keep the lower voice on the time axis and move the upward stem to
-- the outside of colliding heads. Reserve this room before breaking.
local function arrange_notes(a, b, d, font)
  local distance = a.positions[1] - b.positions[1]
  local upper, lower = a.event, b.event
  local unison = distance == 0 and upper.pitches[1].alter == lower.pitches[1].alter
  if unison and upper.duration == lower.duration then
    b.shared_head = upper
    return
  end
  if distance < 1 then
    a.voice_offset = b.right + d.accidental_gap + a.own_left
  elseif a.accidentals[1] and b.accidentals[1] then
    -- Keep the heads aligned when only the accidental boxes overlap.
    local high, low = a.accidentals[1], b.accidentals[1]
    local top, bottom = font:box(high.name), font:box(low.name)
    if distance + top.bottom < bottom.top + d.accidental_gap then
      local move = low.x + bottom.right + d.accidental_gap - high.x - top.left
      a.accidentals = { { name = high.name, x = high.x - move } }
      local lanes = {}
      for lane, extent in pairs(a.lanes) do lanes[lane] = extent end
      lanes.staff = setmetatable({}, { __index = lanes.staff })
      a.lanes = lanes
      a.base_left, a.own_left, a.left = a.base_left + move, a.own_left + move, a.left + move
      a.lanes.staff.left, a.lanes.staff.first = a.left, a.own_left
      if a.signs then
        local shifted = {}
        for j, sign in ipairs(a.signs) do
          shifted[j] = setmetatable({ x = sign.x - move, x1 = sign.x1 - move, x2 = sign.x2 - move },
            { __index = sign })
        end
        a.signs = shifted
      end
    end
  end
end

-- Line-start reminders and singleton flags affect collisions. Work on
-- the candidate's actual columns. No trial may alter a later candidate.
function M.arrange(entries, options)
  local pair = {}
  for _, entry in ipairs(entries) do
    local row, k = entry.line.columns, entry.index
    local col = setmetatable({}, { __index = row[k] })
    row[k], pair[entry.staff] = col, col
    if col.rest then
      col.positions = { col.positions[1] }
      if col.dots then
        local dots = {}
        for j, dot in ipairs(col.dots) do dots[j] = setmetatable({}, { __index = dot }) end
        col.dots = dots
      end
    end
  end
  for i = 1, 4, 2 do
    local a, b = pair[i], pair[i+1]
    if a and a.rest then move_rest(a, 1, b) end
    if b and b.rest then move_rest(b, -1, a) end
    if a and b and not a.rest and not b.rest then arrange_notes(a, b, options.metrics, options.font) end
  end
end

-- Two strokes at the same place are the same ink only if they reach the same
-- staves: a mensurstrich stands between the staves, and other bars on them.
local function common_ink(op, event)
  if op.op == "glyph" and op.role ~= "note" and op.role ~= "rest" then
    return table.concat({ op.role, op.name, op.x, op.y, op.scale or 1 }, ":")
  end
  if op.role == "staff" or op.role == "leger" or op.role == "bar" and op.op == "rule" then
    local span = event and (event.span == "group" or event.span == "mensurstrich") and event.span or "staff"
    return table.concat({ op.role, span, op.x1, op.x2, op.y1, op.y2 }, ":")
  end
end

-- Each part was laid out using its own beams and curves. Use their
-- combined ink bounds for the staff, then stack their text below.
local function overlay(up, down, index, d, translate, ids)
  local a, b = up.systems[index], down.systems[index]
  local result = { width = a.width, stretch = a.stretch, top = math.max(a.top, b.top),
    bottom = math.min(a.bottom, b.bottom), ops = {} }
  local edge = math.min(a.lyric_edge or a.bottom - d.lyric_gap, b.lyric_edge or b.bottom - d.lyric_gap)
  local prefix = up.lines[index][1] <= up.lines[index][2] and up or down
  local seen, positions, explicit, changes = {}, {}, {}, {}
  for _, part in ipairs { up, down } do
    local line = part.lines[index]
    for k = line[1], line[2] do
      local event = line.columns[k].event
      local at = line.positions[k]
      positions[event.id] = at
      if event.kind == "bar" and not event.auto and event.span ~= "mensurstrich" then
        if event.span == "group" or not explicit[at] then explicit[at] = event end
      end
    end
    -- A change can travel with a bar in one voice and with the next
    -- note in the other. Keep the whole leftmost run of glyphs once.
    for _, op in ipairs(part.systems[index].ops) do
      if op.role:match("%-change$") then
        local key = op.role .. tostring(ids[op.id].time)
        if not changes[key] or op.x < changes[key].x then changes[key] = op end
      end
    end
  end
  for _, part in ipairs { up, down } do
    local system = part.systems[index]
    local dy = edge - (system.lyric_edge or edge)
    for _, op in ipairs(system.ops) do
      if op.role == "syllable" or op.role == "hyphen" or op.role == "extender" then translate(op, dy) end
      local event = ids[op.id]
      local token = common_ink(op, op.role == "bar" and event)
      local skip = token and seen[token]
      if op.role == "clef" or op.role == "key" or op.role == "meter" then
        skip = part ~= prefix
      elseif op.role:match("%-change$") then
        skip = changes[op.role .. tostring(event.time)].id ~= op.id
      elseif op.role == "bar" and event then
        local other = explicit[positions[op.id]]
        if other and (event.auto or other.span == "group" and other ~= event) then skip = true end
      elseif op.role == "note" or op.role == "dot" then
        -- The upper flag may push its dot to the right. Keep that
        -- version of the dots with the shared head.
        local col = part.lines[index].columns[part.indices[event or ids[op.note]]]
        if col.shared_head then skip = true end
      end
      if not skip then
        if token then seen[token] = true end
        op.voice = part.voice.id
        result.ops[#result.ops + 1] = op
      end
    end
    if system.lyric_edge and part.stanzas > 0 then
      result.bottom = math.min(result.bottom, system.bottom + dy)
      edge = system.bottom + dy - d.stanza_gap
    end
  end
  return result, positions
end

function M.combine(parts, d, translate, ids)
  local rows = {}
  for i = 1, #parts, 2 do
    local up, down = parts[i], parts[i+1]
    local row = { staff = up.staff, systems = {}, positions = {} }
    rows[#rows+1] = row
    for index in ipairs(up.systems) do
      row.systems[index], row.positions[index] = overlay(up, down, index, d, translate, ids)
    end
  end
  return rows
end

return M
