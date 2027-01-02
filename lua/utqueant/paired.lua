-- utqueant/paired.lua: two independent measured voices on one staff.
-- Part of uTqueanT. Copyright (C) 2026 Laercio de Sousa.
-- SPDX-License-Identifier: GPL-3.0-or-later

local bars = require("utqueant.bars")
local chord = require("utqueant.chord")
local keys = require("utqueant.keys")
local meter = require("utqueant.meter")
local M = {}

-- The two voices of each staff that has two are neighbours among the parts, the first
-- declared before the other one: for i, up, down in M.pairs(parts) do
function M.pairs(parts)
  return function(_, i)
    for k = i + 1, #parts do
      if parts[k].direction == 1 then return k, parts[k], parts[k + 1] end
    end
  end, nil, 0
end

-- The changes and the note of a cell, whether it has a visible bar, whether that bar ends
-- the measure, whether signs are printed again after it, and whether the accidentals end
-- there. A chant division inside a measure does not end it, but a bar that an organ has
-- there ends the accidentals, and so does a measure that begins without a bar (see
-- organ.restarts).
local function collect(cell)
  local changes, note, printed, reset, reminds, ends = {}
  for _, event in ipairs(cell.events) do
    local kind = event.kind
    if kind == "note" then
      note = event
      ends = ends or event.restarts
    elseif kind == "bar" then
      local visible = bars.is_visible(event.type)
      printed, reset = printed or visible, reset or visible and not event.inside
      reminds = reminds or event.inside and bars.reminds(event.type)
      ends = ends or visible and keys.ends_accidentals(event)
    elseif kind == "clef" or kind == "meter" or kind == "key" then changes[kind] = event end
  end
  return changes, note, printed, reset, reminds, ends
end

-- Read both attacks against the same state. A split alteration leaves
-- the step undecided until its next attack, even if that is a natural. again: see
-- keys.remind.
local function signs_at(note, key, previous, active, again, shown)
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
  if current ~= p.alter or again[p.step] then shown[note][1] = p.alter end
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

-- Resolve what the two voices of each shared staff have in common: changes, accidentals
-- and bars.
function M.prepare(parts, timeline)
  local group_bar, group_reset, group_reminds = {}, {}, {}
  for _, tick in ipairs(timeline) do
    for _, cell in ipairs(tick.voices) do
      for _, event in ipairs(cell.events) do
        if event.kind == "bar" and event.span == "group" and bars.is_visible(event.type) then
          -- an organ has bars of its own under those of the voice
          group_bar[tick] = not parts.organ
          group_reset[tick] = group_reset[tick] or not parts.organ and not event.inside
          group_reminds[tick] = group_reminds[tick] or event.inside and bars.reminds(event.type)
        end
      end
    end
  end
  for _, up, down in M.pairs(parts) do
    local active, again, shown, key = {}, {}, {}, up.staff.key
    local old_a, old_b = key, key
    local state = { clef = up.staff.clef, key = key, meter = up.staff.meter }
    up.final_state, down.final_state = state, state
    up.events, down.events = {}, {}
    up.signs, down.signs = shown, shown
    up.bar_before, down.bar_before = {}, {}
    for _, tick in ipairs(timeline) do
      local ac, a, ap, ar, am, ae = collect(tick.voices[up.index])
      local bc, b, bp, br, bm, be = collect(tick.voices[down.index])
      local ok, problem = staff_changes(up, down, tick, state, ac, bc)
      if not ok then return nil, problem end
      local printed, boundary = ap or bp or group_bar[tick], ar or br or group_reset[tick]
      -- what the other voice brings: the end of a measure, or only a stroke
      local other = boundary and true or "inside"
      if a and (printed and not ap or boundary and not ar) then up.bar_before[a] = other end
      if b and (printed and not bp or boundary and not br) then down.bar_before[b] = other end
      if ae or be or group_reset[tick] or state.key ~= key then active, again = {}, {} end
      key = state.key
      if am or bm or group_reminds[tick] then keys.remind(again, active, key) end
      signs_at(a, key, old_a, active, again, shown)
      signs_at(b, key, old_b, active, again, shown)
      if a then old_a = key end
      if b then old_b = key end
      local p, q = a and a.pitches[1], b and b.pitches[1]
      if p and q and p.step == q.step and p.alter ~= q.alter then
        shown[a][1], shown[b][1], active[p.step] = p.alter, q.alter, false
      else
        if p and shown[a][1] then active[p.step], again[p.step] = p.alter, nil end
        if q and shown[b][1] then active[q.step], again[q.step] = q.alter, nil end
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

-- What lies around the note of a column, before it is changed for one candidate.
local function own_lanes(col)
  local lanes = {}
  for lane, extent in pairs(col.lanes) do lanes[lane] = extent end
  lanes.staff = setmetatable({}, { __index = lanes.staff })
  col.lanes = lanes
end

-- Move the accidental of a column, and the signs before it, to the left.
local function move_accidental(col, move)
  local sign = col.accidentals[1]
  col.accidentals = { { name = sign.name, x = sign.x - move } }
  own_lanes(col)
  col.base_left, col.own_left = col.base_left + move, col.own_left + move
  col.left = col.left + move
  col.lanes.staff.left, col.lanes.staff.first = col.left, col.own_left
  if col.signs then
    local shifted = {}
    for j, item in ipairs(col.signs) do
      shifted[j] = setmetatable({ x = item.x - move, x1 = item.x1 - move, x2 = item.x2 - move },
        { __index = item })
    end
    col.signs = shifted
  end
end

local function move_dots(col, dx, dy)
  local dots = {}
  for j, dot in ipairs(col.dots) do
    dots[j] = { x = dot.x + dx, x1 = dot.x1 + dx, x2 = dot.x2 + dx, y = dot.y + dy, top = dot.top + dy, bottom = dot.bottom + dy }
  end
  col.dots = dots
  if dx > 0 then
    own_lanes(col)
    local right = dots[#dots].x2
    if col.room then col.room = col.room + math.max(0, right - col.right) end
    col.ink, col.right, col.rhythm_right = math.max(col.ink, right), math.max(col.right, right), math.max(col.rhythm_right, right)
    col.lanes.staff.right = math.max(col.lanes.staff.right, right)
  end
end

-- The ledger lines of a note, from its origin. Every line that is tried asks for them again,
-- and the copies of a column share the table of its positions, so they are kept with it.
local known = setmetatable({}, { __mode = "k" })
local function ledgers(col, font)
  local lines = known[col.positions]
  if not lines then
    lines = chord.ledgers(col.positions, { 0 }, col.head_half, font.defaults.legerLineExtension)
    known[col.positions] = lines
  end
  return lines
end

-- The accidental of a column, on the staff, with the place of its right edge
local function sign_ink(col, font)
  local sign, y = col.accidentals[1], col.positions[1]
  local box = font:box(sign.name)
  return { top = y + box.top, bottom = y + box.bottom, right = sign.x + box.right, left = sign.x + box.left }
end

-- A second with the upper note, whose stem goes up, on the left. The heads touch,
-- so the two stems stand side by side. a: the upper note, b: the lower one. The flag
-- of the upper note ends above the other head, since the stem has the room for it.
local function arrange_second(a, b, d, font)
  local dx = a.base_ink + b.half
  b.voice_offset = dx
  -- the accidentals stand before both heads, that of the upper note next to them, and
  -- before the ledger lines of the upper note, which begin further to the left
  if b.accidentals[1] then
    local sign = sign_ink(b, font)
    local edge = chord.before_ledgers(sign, ledgers(a, font), -a.own_left - d.accidental_gap, d)
    move_accidental(b, sign.right + dx - edge)
  end
  -- the dots stand after both heads, and never between the two notes
  if b.dots and math.abs(b.dots[1].y - a.positions[1]) < 1e-6 then move_dots(b, 0, -1) end
  if a.dots then move_dots(a, math.max(0, dx + b.base_ink + d.dot_gap - a.dots[1].x1), 0) end
end

-- Keep the lower voice on the time axis and move the upward stem to
-- the outside of colliding heads. Reserve this room before breaking.
local function arrange_notes(a, b, options)
  local d, font = options.metrics, options.font
  local distance = a.positions[1] - b.positions[1]
  local upper, lower = a.event, b.event
  local unison = distance == 0 and upper.pitches[1].alter == lower.pitches[1].alter
  if unison and upper.duration == lower.duration then
    b.shared_head = upper
    return
  end
  if distance == 0.5 and options.voice_seconds ~= "lower-left" then
    arrange_second(a, b, d, font)
  elseif distance < 1 then
    a.voice_offset = b.right + d.accidental_gap + a.own_left
    if a.accidentals[1] then -- after the ledger lines of the other note
      for _, line in ipairs(chord.met(sign_ink(a, font), ledgers(b, font), d)) do
        a.voice_offset = math.max(a.voice_offset, line.x2 + d.accidental_ledger_gap + a.own_left)
      end
    end
  else
    -- An accidental also keeps clear of the ledger lines of the other voice.
    local high, low = a.accidentals[1], b.accidentals[1]
    if not high and not low then return end
    local beyond = math.max(math.abs(a.positions[1]), math.abs(b.positions[1])) >= 3
    for turn = 1, beyond and 2 or 0 do
      local col, other = a, b
      if turn == 2 then col, other = b, a end
      if col.accidentals[1] then
        local sign = sign_ink(col, font)
        local edge = math.abs(other.positions[1]) < 3 and sign.right or chord.before_ledgers(sign, ledgers(other, font), sign.right, d)
        if edge < sign.right - 1e-6 then move_accidental(col, sign.right - edge) end
      end
    end
    if not (high and low) then return end
    -- Keep the heads aligned when only the accidental boxes overlap.
    high, low = sign_ink(a, font), sign_ink(b, font)
    local move = high.right - low.left + d.accidental_gap
    if move > 0 and high.bottom < low.top + d.accidental_gap then move_accidental(a, move) end
  end
end

-- Line-start reminders and singleton flags affect collisions. Work on
-- the candidate's actual columns. No trial may alter a later candidate.
function M.arrange(parts, entries, options)
  local found = {}
  for _, entry in ipairs(entries) do
    local row, k = entry.line.columns, entry.index
    local col = parts[entry.staff].direction and setmetatable({}, { __index = row[k] })
    if col then row[k], found[entry.staff] = col, col end
    if col and col.rest then
      col.positions = { col.positions[1] }
      if col.dots then
        local dots = {}
        for j, dot in ipairs(col.dots) do dots[j] = setmetatable({}, { __index = dot }) end
        col.dots = dots
      end
    end
  end
  for i in M.pairs(parts) do
    local a, b = found[i], found[i + 1]
    if a and a.rest then move_rest(a, 1, b) end
    if b and b.rest then move_rest(b, -1, a) end
    if a and b and not a.rest and not b.rest then arrange_notes(a, b, options) end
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
-- alone: the only staff of the score. There a change stands after the bar that is printed. On
-- two staves it stands where the narrowest bar would leave it, also if that one is hidden.
local function overlay(up, down, index, d, translate, ids, alone)
  local a, b = up.systems[index], down.systems[index]
  local result = { width = a.width, stretch = a.stretch, top = math.max(a.top, b.top),
    bottom = math.min(a.bottom, b.bottom), ops = {} }
  local edge = math.min(a.lyric_edge or a.bottom - d.lyric_gap, b.lyric_edge or b.bottom - d.lyric_gap)
  local prefix = up.lines[index][1] <= up.lines[index][2] and up or down
  local seen, positions, explicit, changes = {}, {}, {}, {}
  local written = { [up] = {}, [down] = {} } -- by time, whether the author wrote a bar there
  for _, part in ipairs { up, down } do
    local line = part.lines[index]
    for k = line[1], line[2] do
      local event = line.columns[k].event
      local at = line.positions[k]
      positions[event.id] = at
      if event.kind == "bar" and not event.auto and event.span ~= "mensurstrich" then
        if event.span == "group" or not explicit[at] then explicit[at] = event end
        written[part][tostring(event.time)] = alone
      end
    end
  end
  for _, part in ipairs { up, down } do
    -- A change can travel with a bar in one voice and with the next
    -- note in the other. Keep the whole leftmost run of glyphs once.
    -- hidden: the change does not stand at a bar that its own voice wrote.
    for _, op in ipairs(part.systems[index].ops) do
      if op.role:match("%-change$") then
        local time = tostring(ids[op.id].time)
        local key, hidden = op.role .. time, not written[part][time]
        local last = changes[key]
        if not last or last.hidden and not hidden or last.hidden == hidden and op.x < last.op.x then
          changes[key] = { op = op, hidden = hidden }
        end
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
        skip = changes[op.role .. tostring(event.time)].op.id ~= op.id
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

-- One part for each staff: that of its only voice, or both of a shared staff together.
function M.combine(parts, d, translate, ids)
  local rows = {}
  for _, part in ipairs(parts) do
    if not part.direction then rows[part.row] = part end
  end
  for _, up, down in M.pairs(parts) do
    local row = { staff = up.staff, systems = {}, positions = {} }
    rows[up.row] = row
    for index in ipairs(up.systems) do
      row.systems[index], row.positions[index] = overlay(up, down, index, d, translate, ids, parts.rows == 1)
    end
  end
  return rows
end

return M
