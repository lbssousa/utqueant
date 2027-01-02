-- utqueant/spacing.lua: horizontal positions of the columns of one system.
-- Part of uTqueanT. Copyright (C) 2026 Laercio de Sousa.
-- SPDX-License-Identifier: GPL-3.0-or-later

--
-- A column has an origin x and occupies "lanes": the staff and each stanza.
-- Between two columns there are
--   * a preferred distance, which stretches with the factor s;
--   * rods, minimum distances between consecutive occupants of the same lane,
--     even when other columns lie between them. Between the texts of two parts of a
--     psalm tone they stretch too: max(pad, gap * s).
-- x[k] = max(x[k-1] + body[k] + gap[k] * s, rods). It grows with s, so one
-- factor per line is enough to justify it. s = 1 is the natural spacing.
--
-- column = {
--   lanes = { [lane] = { left, right, tail, pad, gap } },
--     left, right: extents from the origin; first: the one to the left for the
--     first occupant of a line, if it is another; tail: extra room after the last
--     occupant of a line (a hyphen); pad: minimum gap to the previous occupant;
--     gap: the preferred one at s = 1, only in a stanza of a note that directly follows
--     another note
--   body: distance from the previous origin that never stretches
--   gap: preferred gap at s = 1
--   lead, reach: how far the marks above and below the staff extend to the left
--     and to the right of the origin; they take no lane, but the line must have
--     room for them
--   room: the staff goes at least this far to the right of the origin when no
--     later column of the line has a room of its own; lyrics may use it
--   ending: what the staff has after that room when the line ends with this
--     column, such as a courtesy sign
-- }
--
-- The lanes of organ_lanes are the staves of an organ under free chant. The lane "staff" is then
-- that of the chant alone.
--
-- The lane "bar" exists in measured music only, and holds apart a bar and the notes beside
-- it. There the ledger lines of a note count too, so its extents are larger than those of
-- the lane "staff". Between two notes, and between two bars, its pad is free, which asks
-- for nothing.
--
-- The lane "symbol" has the chord symbols, on notes only: the bars pass below them.
--
-- text_row: true for the bars of a row in which one has a text of the lyrics, or
-- that comes after a reciting note.
--
-- The lane "recited" exists where a bar directly follows a reciting note with a text:
-- on that note, up to the edge of the head; on the bars; and on the next note, from
-- its first ink or text. In each stanza the text can come from an earlier reciting
-- note, so it has a lane of its own, "recited 1" and so on, from the note that has the
-- text to the first bar, whose field `recited` lists these lanes. These bars are in the middle of the white of this lane, and
-- not between the heads. The stanzas are the lanes with a number.
--
-- A line that begins with the second part of a divided repeat has no such text before it,
-- and there the lane does not count.
--
-- held: true for an ordinary note over which such a text goes on, and for the bars directly
-- after it. They have this lane too, but it only counts where the text can pass the note,
-- at the least distance between the notes: see plain_column.
--
-- A bar with a text of the lyrics (a stanza lane) keeps the place between its two
-- notes that it would have without the text; what the text needs moves the notes
-- apart. So the bars of such a row get their final places only when the note
-- after them is placed; until then they are where they would end the line.

local M = {}

M.organ_lanes = { "organ 1", "organ 2" } -- upper, lower
local organ_lanes = { ["organ 1"] = true, ["organ 2"] = true }
local rod_lanes = { "organ 1", "organ 2", "bar" } -- beside the staff, between two neighbours

M.free = -math.huge

-- The edges of a note towards a bar after it and before it: with flags, dots and
-- accidentals, which left and right have, and with ledger lines.
function M.right_edge(column) return math.max(column.right, column.ledger_right or 0) end
function M.left_edge(column) return math.max(column.left, column.ledger_left or 0) end

-- A sweep places columns one by one for a fixed s.
function M.start(s, first_lane_start)
  return { s = s, last = {}, x = nil, reach = 0, room = 0, ending = 0, starts = first_lane_start }
end

-- Where the lane "recited" does not count, bars and the next note stand as if nothing were
-- recited:
-- - after an ordinary note that holds a recited text, unless the text goes on beyond that
--   note. The least distance between the notes decides, so that the answer is the same for
--   every s;
-- - on a line that begins with the second part of a divided repeat, where the text and its
--   note are on the line before.
-- Returns the column to use, and whether it is another one.
local function plain_column(state, column)
  local plain, previous = state.plain, state.column
  local recited = column.lanes.recited
  if recited and previous and previous.kind == "bar" and not previous.lanes.recited then
    plain = true
  elseif column.kind == "bar" and column.held and previous and previous.kind == "note" then
    plain = true
    local edge = state.tight + previous.ink + 1e-6
    for _, lane in ipairs(column.recited) do
      local text = state.last[lane] -- it can begin on the line before
      if text and text.tight + text.right > edge then plain = false end
    end
  end
  if not plain or not recited then return column, plain end
  local lanes = {}
  for lane, extent in pairs(column.lanes) do lanes[lane] = extent end
  -- a reciting note still keeps its own edge, for the bars after it
  lanes.recited = column.kind == "note" and { left = -math.huge, right = recited.right, pad = 0 } or nil
  return setmetatable({ lanes = lanes }, { __index = column }), plain
end

-- The place of the next column, if it ends the line.
local function locate(state, column)
  column = plain_column(state, column)
  local x = column.lead or 0
  if state.x then
    x = math.max(x, state.x + column.body + column.gap * state.s)
  end
  for lane, extent in pairs(column.lanes) do
    local previous = state.last[lane]
    local minimum
    if previous then
      minimum = previous.x + previous.right + extent.pad + extent.left
    else
      minimum = (state.starts[lane] or 0) + (extent.first or extent.left)
    end
    if minimum > x then x = minimum end
  end
  return x
end

-- ---- rows of bars with texts ----
--
-- The room must never shrink when s grows, or no single factor would justify a
-- line. A text may be held by a syllable several notes back, and the distance to it
-- grows with s, so the room is computed for the least distance that any s gives.
-- `tight` is a coordinate made of these least distances: for two columns of a line,
-- the difference of their x is never smaller than that of their tight.

-- From a column to the next one, on the staff and beside a recited text. A bar that only an
-- organ has is not on the staff of the chant: beside it, it is enough that nothing overlaps.
local function staff_rod(column, following)
  local from, staff, recited = column.lanes.staff, following.lanes.staff, following.lanes.recited
  local rod = from and staff and from.right + staff.pad + staff.left or (column.right or column.half) + following.left
  local before = column.lanes.recited
  if recited and before then rod = math.max(rod, before.right + recited.pad + recited.left) end
  for _, lane in ipairs(rod_lanes) do
    local one, other = column.lanes[lane], following.lanes[lane]
    if one and other then rod = math.max(rod, one.right + other.pad + other.left) end
  end
  return rod
end

-- How far the note after a bar goes to the left, for the middle.
local function start_of(bar, note)
  return bar.lanes.recited and note.lanes.recited and note.lanes.recited.left or note.half
end

-- One more bar after a note. at: its place after that note if no syllable held a
-- text; least: the same for s = 0; body, gap: the sums of these fields. before: the
-- state without the row.
local function extend_row(state, column)
  local row = state.row
  if not row then
    local before = {} -- the bars change the records of the state
    for lane, record in pairs(state.last) do
      before[lane] = { x = record.x, right = record.right, tail = record.tail, tight = record.tight, column = record.column }
    end
    row = { bars = {}, texts = {}, before = before, reach = state.reach }
    state.row, state.note = row, { x = state.x, tight = state.tight, column = state.column, real = state.column }
    if column.lanes.recited then -- the text goes on to its end, as if the note were so wide
      local note = state.column
      local right = note.ink or note.right or note.half
      for _, lane in ipairs(column.recited or {}) do
        local text = before[lane] -- with several reciting notes it can begin on the line before
        if text then right = math.max(right, text.tight + text.right - state.tight) end
      end
      state.note.column = { half = right, lanes = setmetatable({ recited = { right = right } }, { __index = note.lanes }) }
      row.has_text = true
    end
  end
  local previous = row.bars[#row.bars] or { at = 0, least = 0, body = 0, gap = 0, column = state.note.column }
  local rod = staff_rod(previous.column, column)
  -- how far from the note the text before the bar on this lane, or the start of the line, keeps it
  local function needed(lane, extent)
    local record, note = row.before[lane], state.note
    return {
      extent.left - note.tight + (record and record.tight + record.right + extent.pad or state.starts[lane] or 0),
      slack = (not record or record.column ~= note.real) and note.x - note.tight - (record and record.x - record.tight or 0),
    }
  end
  local item = {
    column = column, body = previous.body + column.body, gap = previous.gap + column.gap,
    at = previous.at + math.max(column.body + column.gap * state.s, rod),
    least = previous.least + math.max(column.body, rod),
  }
  for lane, extent in pairs(column.lanes) do
    if type(lane) == "number" then
      local other = row.texts[lane] -- the text of another bar of the row
      if other then
        local between = other.column.lanes[lane].right + extent.pad + extent.left
        item.at, item.least = math.max(item.at, other.at + between), math.max(item.least, other.least + between)
      else
        item.needs = item.needs or {}
        table.insert(item.needs, needed(lane, extent))
      end
      row.texts[lane] = item
      row.has_text = true
    end
  end
  -- a recited text that ends before the edge of the note, but too near to the bar
  for _, lane in ipairs(not column.lanes.recited and column.recited or {}) do
    local need = row.before[lane] and needed(lane, column.lanes[lane])
    if need and need[1] > staff_rod(state.note.column, column) + 1e-6 then
      item.needs = item.needs or {}
      table.insert(item.needs, need)
      row.has_text = true
    end
  end
  row.bars[#row.bars + 1] = item
end

-- The place of one bar between two notes at a distance d: in the middle of the white
-- between their heads, together with its dots and signs, but no nearer to their ink
-- than the staff lane allows. All from the first note. nearest: where the line lets
-- the bar begin.
local function middle(note, bar, following, d, nearest)
  local x = ((note.right or note.half) + d - start_of(bar, following) + bar.left - bar.right) / 2
  return math.min(math.max(x, staff_rod(note, bar), nearest), d - staff_rod(bar, following))
end

-- Each of the next functions takes the row, the note after it, s, and the distances
-- between both notes without the texts, for s and for s = 0. They return the
-- distance that the texts need, the least one that any s gives, and a function that
-- gives the place of a bar for the distance chosen in the end.
--
-- needs: for each text without another one before it in the row, how far the syllable
-- before it keeps the bar from the note, at the least distance between that syllable
-- and the note. slack: how much larger this distance is now. The next note is then at
-- a fixed distance from that syllable, and not from the note, so it takes back the
-- slack; it cannot take back twice as much, which the middle would allow, because
-- the line would get narrower. slack is false if that syllable is on the note.

-- One bar. room: what its text needs before the next syllable.
local function centre_bar(note, row, column, _, _, _, nearest)
  local item = row.bars[1]
  local bar, d, late = item.column, 0, nearest
  local shift = (note.right or note.half) - start_of(bar, column) + bar.left - bar.right
  local rod = staff_rod(bar, column)
  local held = 0 -- the part that gets smaller when s grows
  for _, need in ipairs(item.needs or {}) do
    if need[1] > staff_rod(note, bar) then
      local distance = math.max(2 * need[1] - shift, need[1] + rod)
      if need.slack then held = math.max(held, distance - need.slack) else d = math.max(d, distance) end
    end
  end
  for lane, extent in pairs(column.lanes) do
    if row.texts[lane] then
      local room = bar.lanes[lane].right + extent.pad + extent.left
      if room > rod then d = math.max(d, 2 * room + shift, staff_rod(note, bar) + room) end
      late = math.max(late, nearest + room)
    end
  end
  return math.max(d, held, late, nearest + rod), d, function(_, chosen) return middle(note, bar, column, chosen, nearest) end
end

-- Several bars. They keep their distances, and what the texts need goes in equal
-- parts before the first one and after the last one.
local function centre_row(_, row, column, s, natural, least)
  local count = #row.bars
  local d, d0 = 0, 0
  local body, gap = row.bars[count].body + column.body, row.bars[count].gap + column.gap
  -- need: from the note before to the bar, or from the bar to the note after
  local function reserve(need, near_least, near_body, near_gap, far_least, slack)
    if need <= near_least then return end
    local fixed = 2 * need + far_least - near_body
    d = math.max(d, fixed + math.max(0, gap - 2 * near_gap) * s - (slack or 0))
    if not slack then d0 = math.max(d0, fixed) end
  end
  for _, item in ipairs(row.bars) do
    for _, need in ipairs(item.needs or {}) do reserve(need[1], item.least, item.body, item.gap, least - item.least, need.slack) end
  end
  for lane, item in pairs(row.texts) do
    local extent = column.lanes[lane]
    if extent then
      reserve(item.column.lanes[lane].right + extent.pad + extent.left,
        least - item.least, body - item.body, gap - item.gap, item.least)
    end
  end
  local extra = math.max(0, d - natural) / 2
  return d, d0, function(i) return row.bars[i].at + extra end
end

-- Several bars after a recited text. They keep their distances, and the whole row is in
-- the middle between the end of the text and the next note.
local function centre_block(note, row, column, _, _, _)
  local bars = row.bars
  local first, final = bars[1], bars[#bars]
  local rod, before = staff_rod(final.column, column), staff_rod(note, first.column)
  local note_right = note.right or note.half
  local ends = start_of(final.column, column) + final.column.right + note_right + first.column.left
  local d, d0 = 0, 0
  -- need: from the note before to a bar; room: from a bar to the note after. What
  -- would get smaller when s grows counts with its least value.
  local function reserve(item, need, room)
    local after, before_it = final.at - item.at, item.least - first.least
    local after0, before0 = final.least - item.least, item.at - first.at
    if need then
      local centred = 2 * (need[1] - note_right - first.column.left) + ends - before_it
      d = math.max(d, math.max(centred + after, need[1] + after + rod) - (need.slack or 0))
      if not need.slack then d0 = math.max(d0, centred + after0, need[1] + after0 + rod) end
    else
      local fixed = 2 * room - 2 * final.column.right - 2 * start_of(final.column, column) + ends
      d = math.max(d, fixed + before0 - after0, before + before0 + room)
      d0 = math.max(d0, fixed + before_it - after0, before + before_it + room)
    end
  end
  for _, item in ipairs(bars) do
    for _, need in ipairs(item.needs or {}) do reserve(item, need) end
  end
  for lane, item in pairs(row.texts) do
    local extent = column.lanes[lane]
    if extent then reserve(item, nil, item.column.lanes[lane].right + extent.pad + extent.left) end
  end
  return d, d0, function(i, chosen)
    local inside = final.at - first.at
    local at = (note_right + first.column.left + chosen - start_of(final.column, column) - final.column.right - inside) / 2
    at = math.min(math.max(at, before), chosen - rod - inside)
    return bars[i].at - first.at + at
  end
end

-- A row whose last bar is a comma with a clef after it: both stay beside the next
-- note, and what the texts need comes before the comma.
local function hold_row(note, row, column)
  local bars, places = row.bars, {}
  local first = #bars -- the first bar that stays beside the note
  while first > 1 and bars[first - 1].column.ends_in_clef do first = first - 1 end
  -- places from the next note, backwards; they are not positive
  local texts = {}
  for lane, extent in pairs(column.lanes) do texts[lane] = { 0, extent } end
  local following, at = column, 0
  for i = #bars, first, -1 do
    local bar = bars[i].column
    at = at - staff_rod(bar, following)
    for lane, extent in pairs(bar.lanes) do
      local after = type(lane) == "number" and texts[lane]
      if after then at = math.min(at, after[1] - after[2].left - after[2].pad - extent.right) end
    end
    for lane, extent in pairs(bar.lanes) do texts[lane] = { at, extent } end
    places[i], following = at, bar
  end
  local d, d0, extra = 0, 0, 0
  if first == 1 then d = staff_rod(note, bars[1].column) - places[1] end
  d0 = d
  for i = 1, first - 1 do
    for _, need in ipairs(bars[i].needs or {}) do extra = math.max(extra, need[1] - bars[i].at) end
  end
  for i = first, #bars do
    for _, need in ipairs(bars[i].needs or {}) do
      d = math.max(d, need[1] - places[i] - (need.slack or 0))
      if not need.slack then d0 = math.max(d0, need[1] - places[i]) end
    end
  end
  local before = {} -- the last occupants among the bars that do not stay beside the note
  for i = 1, first - 1 do
    for lane, extent in pairs(bars[i].column.lanes) do before[lane] = { bars[i].at + extra, extent.right } end
  end
  for lane, item in pairs(before) do
    local after = texts[lane]
    if after then d = math.max(d, item[1] + item[2] + after[2].pad + after[2].left - after[1]) end
  end
  return d, d0, function(i, chosen) return places[i] and chosen + places[i] or bars[i].at + extra end
end

-- The note after a row with texts. Returns its place and those of the bars.
local function close_row(state, column)
  local row, note, s = state.row, state.note, state.s
  local final = row.bars[#row.bars]
  local rod = staff_rod(final.column, column)
  local natural = final.at + math.max(column.body + column.gap * s, rod)
  local shortest = final.least + math.max(column.body, rod)
  local nearest = 0 -- a mark above or below may keep a bar away from the start of the line
  for _, item in ipairs(row.bars) do nearest = math.max(nearest, (item.column.lead or 0) - note.x) end
  local single = #row.bars == 1
  local arrange = final.column.ends_in_clef and hold_row or single and centre_bar
    or final.column.lanes.recited and centre_block or centre_row
  local d, d0, place = arrange(note.column, row, column, s, natural, shortest, nearest)

  local least = math.max(shortest, d0)
  local last = row.before
  local x = math.max(column.lead or 0, note.x + math.max(natural, d))
  for lane, extent in pairs(column.lanes) do
    if (type(lane) == "number" or lane == "symbol" or organ_lanes[lane]) and not row.texts[lane] then
      local record = last[lane]
      x = math.max(x, record and record.x + record.right + extent.pad + extent.left
        or not record and (state.starts[lane] or 0) + (extent.first or extent.left))
      if record and record.column == note.real then
        least = math.max(least, record.right + extent.pad + extent.left)
      end
    end
  end
  local places, late = {}, 0
  for i, item in ipairs(row.bars) do
    places[i] = note.x + place(i, x - note.x)
    late = math.max(late, (item.column.lead or 0) - places[i])
  end
  if arrange ~= centre_bar and late > 0 then -- the whole row moves away from the start of the line
    for i in ipairs(places) do places[i] = places[i] + late end
    x = x + late
  end

  local tight = note.tight + least
  state.reach = row.reach
  for i, item in ipairs(row.bars) do
    local bar = item.column
    state.reach = math.max(state.reach, places[i] + (bar.reach or 0))
    -- the least distance from this bar to the note
    local after = shortest - item.least
    if arrange == centre_bar and (bar.lead or 0) <= bar.left then after = least - middle(note.column, bar, column, least, 0) end
    for lane, extent in pairs(bar.lanes) do
      if type(lane) == "number" then
        last[lane] = { x = places[i], right = extent.right, tail = 0, tight = tight - after }
      end
    end
  end
  state.last = last
  return x, tight, places
end

-- Returns the place of the column and, if it is a note after bars with texts, the
-- final places of these bars; and the column that it used, if it is another one.
function M.advance(state, column)
  local given = column
  column, state.plain = plain_column(state, column)
  local x, tight, places
  if column.text_row and (state.row or state.column and state.column.kind == "note") then
    extend_row(state, column)
  elseif column.kind == "note" and state.row then
    if state.row.has_text then x, tight, places = close_row(state, column) end
    state.row = nil
  end
  local last, previous = state.last, state.column
  if not x then
    x, tight = column.lead or 0, 0
    if previous then
      x, tight = math.max(x, state.x + column.body + column.gap * state.s), column.body
    end
    for lane, extent in pairs(column.lanes) do
      local record = last[lane]
      local minimum
      if record then
        local rod = record.right + extent.pad + extent.left
        minimum = record.x + rod + (extent.gap and math.max(0, extent.gap * state.s - extent.pad) or 0)
        if record.column == previous and rod > tight then tight = rod end
      else
        minimum = (state.starts[lane] or 0) + (extent.first or extent.left)
      end
      if minimum > x then x = minimum end
    end
    tight = previous and state.tight + tight or x
  end
  for lane, extent in pairs(column.lanes) do
    local record = last[lane]
    if not record then
      record = {}
      last[lane] = record
    end
    record.x, record.right, record.tail, record.tight, record.column = x, extent.right, extent.tail or 0, tight, column
  end
  state.tight, state.column = tight, column
  state.x = x
  state.reach = math.max(state.reach, x + (column.reach or 0))
  if column.room then state.room = x + column.room end
  state.ending = column.ending or 0
  if column.kind == "note" then state.plain = nil end
  return x, places, column ~= given and column or nil
end

local function copy_records(records)
  local copy = {}
  for lane, record in pairs(records) do
    copy[lane] = {}
    for k, v in pairs(record) do copy[lane][k] = v end
  end
  return copy
end

-- A state that can go on in another way, with the bars that end the line. No note
-- comes after them, so a row of bars is not needed.
function M.copy(state)
  local copy = {}
  for k, v in pairs(state) do copy[k] = v end
  copy.row, copy.last = nil, copy_records(state.last)
  return copy
end

-- Width taken by the columns placed so far, as if the line ended here.
function M.width(state)
  local width = math.max(state.reach, state.room + state.ending)
  for _, record in pairs(state.last) do
    local edge = record.x + record.right + record.tail
    if edge > width then width = edge end
  end
  return width
end

-- The same width if the line ended with one more column, which is not placed.
function M.width_with(state, column)
  local x = locate(state, column)
  local width = math.max(state.reach, x + (column.reach or 0),
    (column.room and x + column.room or state.room) + (column.ending or 0))
  for lane, record in pairs(state.last) do
    if not column.lanes[lane] then width = math.max(width, record.x + record.right + record.tail) end
  end
  for _, extent in pairs(column.lanes) do width = math.max(width, x + extent.right + (extent.tail or 0)) end
  return width
end

-- The same width if the line ended with one more column that is a note, which may come
-- after a row of bars. The state does not change.
function M.width_with_note(state, column)
  local copy = M.copy(state)
  if state.row then
    copy.row = {}
    for k, v in pairs(state.row) do copy.row[k] = v end
    copy.row.before = copy_records(state.row.before)
  end
  M.advance(copy, column)
  return M.width(copy)
end

-- xs.placed: the bars that are already in their final places. xs.plain: see plain_column
function M.place(columns, first, last, s, starts)
  local state, xs = M.start(s, starts), { placed = {}, plain = {} }
  for k = first, last do
    local places
    xs[k], places, xs.plain[k] = M.advance(state, columns[k])
    for i, x in ipairs(places or {}) do
      local bar = k - #places + i - 1
      xs[bar], xs.placed[bar] = x, true
    end
  end
  return xs, M.width(state)
end

-- Find s so that the line is exactly `target` wide. The width is a
-- piecewise linear function of s that never falls, and it is nearly always convex, so
-- secants from the right converge fast. A few rows of bars with texts bend it slightly
-- the other way; the bounds below keep the search safe.
function M.justify(columns, first, last, target, starts)
  local xs, width = M.place(columns, first, last, 0, starts)
  if width >= target - 1e-9 then return xs, 0, width end
  local low, low_width, high = 0, width, 1
  xs, width = M.place(columns, first, last, high, starts)
  while width < target do
    low, low_width = high, width
    high = high * 2
    if high > 4096 then return xs, high, width end
    xs, width = M.place(columns, first, last, high, starts)
  end
  local s = high
  for _ = 1, 60 do
    if math.abs(width - target) < 1e-7 then break end
    if width > target then high = s else low, low_width = s, width end
    local _, high_width = nil, nil
    if width > target then high_width = width end
    if high_width then
      s = low + (high - low) * (target - low_width) / (high_width - low_width)
    else
      s = (low + high) / 2
    end
    xs, width = M.place(columns, first, last, s, starts)
  end
  return xs, s, width
end

return M
