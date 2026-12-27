-- utqueant/layout.lua: turns one free-rhythm voice into systems of positioned objects.
-- Part of UtQueant. Copyright (C) 2026 Laercio de Sousa.
-- SPDX-License-Identifier: GPL-3.0-or-later

--
-- Pure Lua: texts come in as measurements, in staff spaces, and go out as
-- references with a position. y = 0 is the centre line of the staff.

local bars = require("utqueant.bars")
local pitch = require("utqueant.pitch")
local spacing = require("utqueant.spacing")
local breaking = require("utqueant.breaking")

local M = {}

-- Starting values, in staff spaces.
M.defaults = {
  clef_left = 0.5, clef_right = 1.2,
  neume_gap = 0.55, syllable_gap = 1.6, word_gap = 2.4,
  neume_pad = 0.15, note_pad = 0.4,
  bar_before = 1.2, bar_after = 1.4, bar_pad = 0.5,
  hyphen_pad = 0.12, word_pad = 0.9,
  accidental_gap = 0.2,
  mark_gap = 0.6, stack_gap = 0.35,
  lyric_gap = 0.7, stanza_gap = 0.25,
  break_word = 120, break_syllable = 200, break_neume = 2000,
}

local accidentals = {
  [-2] = "accidentalDoubleFlat", [-1] = "accidentalFlat",
  [1] = "accidentalSharp", [2] = "accidentalDoubleSharp",
}

local function note_column(note, font, clef, d)
  local head = note.role == "recite" and "noteheadDoubleWhole" or "noteheadBlack"
  local box = font:box(head)
  local half = (box.right - box.left) / 2
  local column = {
    kind = "note", event = note, glyph = head, half = half, box = box,
    positions = {}, accidentals = {}, lanes = {},
  }
  local left = half
  for i, p in ipairs(note.pitches) do
    column.positions[i] = pitch.position(p, clef)
    local name = accidentals[p.alter]
    if name then
      local sign = font:box(name)
      column.accidentals[i] = { name = name, x = -half - d.accidental_gap - sign.right }
      left = math.max(left, half + d.accidental_gap + sign.right - sign.left)
    end
  end
  column.left = left
  return column
end

-- The syllable's extents around its note. The anchor is the centre of the
-- vowel; a reciting note is aligned with the beginning of its text instead.
local function syllable_extent(syllable, column, options)
  local text = syllable.text
  if syllable.note.role == "recite" then
    return column.half, text.width - column.half
  end
  local center = options.centering == "syllable" and text.width / 2 or text.center or text.width / 2
  return center, text.width - center
end

local function build_columns(voice, options)
  local d, font, clef = options.metrics, options.font, voice.staff.clef
  local columns = {}
  local continues = {} -- per stanza: the previous syllable's word goes on
  local open = {}      -- per stanza: event index where the current syllable ends
  for _, event in ipairs(voice.events) do
    local previous = columns[#columns]
    local column
    if event.kind == "note" then
      if event.rest then
        return nil, { origin = event.origin, message = "rests are not supported yet when mode=free" }
      end
      column = note_column(event, font, clef, d)
      local same_syllable, starts_word = false, true
      for stanza, last in pairs(open) do
        if event.index <= last then same_syllable = true end
      end
      for stanza, syllable in pairs(event.syllables or {}) do
        same_syllable = false
        if continues[stanza] then starts_word = false end
      end
      column.same_syllable, column.starts_word = same_syllable, starts_word
      local pad = same_syllable and d.neume_pad or d.note_pad
      if previous and previous.kind == "bar" then pad = d.bar_pad end
      column.lanes.staff = { left = column.left, right = column.half, pad = pad }
      for stanza, syllable in pairs(event.syllables or {}) do
        local left, right = syllable_extent(syllable, column, options)
        local hyphen = options.hyphens and options.hyphens[stanza]
        local hyphen_room = hyphen and hyphen.width + 2 * d.hyphen_pad or 0
        column.lanes[stanza] = {
          left = left, right = right, syllable = syllable,
          pad = continues[stanza] and hyphen_room or d.word_pad,
          tail = syllable.text.continues and hyphen_room - d.hyphen_pad or 0,
        }
        continues[stanza] = syllable.text.continues
        open[stanza] = syllable.last.index
      end
      if previous then
        if previous.kind == "bar" then
          column.gap = d.bar_after
        elseif same_syllable then
          column.gap = d.neume_gap
        else
          column.gap = starts_word and d.word_gap or d.syllable_gap
        end
      end
      column.right = column.half
    else
      local bar, message = bars.resolve(event.type, {
        lines = 5, style = options.bar_style, defaults = font.defaults,
      })
      if not bar then return nil, { origin = event.origin, message = message } end
      column = { kind = "bar", event = event, bar = bar, lanes = {}, marks = {} }
      column.left, column.right = -bar.left, bar.right
      if bar.glyph then
        local box = font:box(bar.glyph)
        column.glyph_box = box
        column.left = (box.right - box.left) / 2
        column.right = column.left
        bar.left, bar.right = -column.left, column.right
        bar.from, bar.to = 2 + box.bottom, 2 + box.top
      end
      column.lanes.staff = { left = column.left, right = column.right, pad = previous and previous.kind == "bar" and d.neume_pad or d.bar_pad }
      column.gap = d.bar_before
      column.margin = column.right -- room needed at the end of a line
      for _, mark in ipairs(event.marks) do
        local anchor, problem = bars.anchor(bar, mark.align)
        if not anchor then return nil, { origin = mark.origin, message = problem } end
        local half = mark.text.width / 2
        column.marks[#column.marks + 1] = { mark = mark, x = anchor, half = half }
        if mark.side == "lyrics" then
          -- strict centring (decision A5): the text never moves off the bar
          local lane = column.lanes[mark.stanza]
          if not lane then
            lane = { left = 0, right = 0, pad = d.word_pad }
            column.lanes[mark.stanza] = lane
          end
          lane.left = math.max(lane.left, half - anchor)
          lane.right = math.max(lane.right, half + anchor)
          continues[mark.stanza] = false
        else
          column.margin = math.max(column.margin, anchor + half)
        end
      end
      -- A wide mark above does not push the notes; it only claims the margin.
      column.lanes.staff.tail = column.margin - column.right
    end
    column.gap = column.gap or 0
    column.body = previous and previous.right + (column.kind == "note" and column.half or column.left) or 0
    columns[#columns + 1] = column
  end

  for k, column in ipairs(columns) do
    local next_column = columns[k + 1]
    if next_column and next_column.kind ~= "bar" then
      if column.kind == "bar" then
        column.penalty = column.bar.penalty
      elseif next_column.same_syllable then
        column.penalty = d.break_neume
      else
        column.penalty = next_column.starts_word and d.break_word or d.break_syllable
      end
    end
  end
  return columns
end

-- Move each bar to the point nearest the middle of the gap between the
-- neighbouring heads that its rods allow. This runs after justification.
local function recentre_bars(columns, first, last, xs, target)
  for k = first, last do
    local column = columns[k]
    if column.kind == "bar" then
      local low, high = -math.huge, math.huge
      for lane, extent in pairs(column.lanes) do
        for p = k - 1, first, -1 do
          local other = columns[p].lanes[lane]
          if other then
            low = math.max(low, xs[p] + other.right + extent.pad + extent.left)
            break
          end
        end
        for n = k + 1, last do
          local other = columns[n].lanes[lane]
          if other then
            high = math.min(high, xs[n] - other.left - other.pad - extent.right)
            break
          end
        end
      end
      local before, after = columns[k - 1], columns[k + 1]
      if k == last then
        if target then
          local edge = column.margin
          for lane, extent in pairs(column.lanes) do edge = math.max(edge, extent.right) end
          xs[k] = math.max(xs[k], target - edge)
        end
      elseif k > first and before.kind == "note" and after.kind == "note" then
        local middle = (xs[k - 1] + before.half + xs[k + 1] - after.half) / 2
        if low <= high then
          xs[k] = math.min(math.max(middle, low), high)
          column.centred = math.abs(xs[k] - middle) < 1e-9
        end
      end
    end
  end
end

local function rule(list, x1, x2, y1, y2, role)
  list[#list + 1] = { op = "rule", x1 = x1, x2 = x2, y1 = y1, y2 = y2, role = role }
end

local function draw_bar(list, column, x)
  local bar = column.bar
  if bar.glyph then
    list[#list + 1] = { op = "glyph", name = bar.glyph, x = x + bar.left - column.glyph_box.left, y = 2, role = "bar", id = column.event.id }
  end
  for _, stroke in ipairs(bar.strokes) do
    if stroke.style == "dotted" then
      local size = stroke.x2 - stroke.x1
      local count = math.max(2, math.floor((stroke.to - stroke.from) / 0.5 + 0.5) + 1)
      for i = 0, count - 1 do
        local y = stroke.from + (stroke.to - stroke.from - size) * i / (count - 1)
        rule(list, x + stroke.x1, x + stroke.x2, y, y + size, "bar")
      end
    else
      rule(list, x + stroke.x1, x + stroke.x2, stroke.from, stroke.to, "bar")
    end
    list[#list].id = column.event.id
  end
end

local function draw_system(columns, first, last, xs, width, options, stanzas)
  local d, font = options.metrics, options.font
  local list = {}
  local top, bottom = 2, -2
  local clef = pitch.clefs[options.clef]
  local clef_box = font:box(clef.glyph)
  local line = font.defaults.staffLineThickness / 2
  for y = -2, 2 do rule(list, 0, width, y - line, y + line, "staff") end
  list[#list + 1] = { op = "glyph", name = clef.glyph, x = d.clef_left, y = clef.line, role = "clef" }
  top = math.max(top, clef.line + clef_box.top)
  bottom = math.min(bottom, clef.line + clef_box.bottom)

  local objects = {} -- ink above and below the staff, for the marks
  for k = first, last do
    local column, x = columns[k], xs[k]
    if column.kind == "note" then
      for i, y in ipairs(column.positions) do
        local head_top, head_bottom = y + column.box.top, y + column.box.bottom
        top, bottom = math.max(top, head_top), math.min(bottom, head_bottom)
        objects[#objects + 1] = { x1 = x - column.half, x2 = x + column.half, top = head_top, bottom = head_bottom }
        local reach, half = column.half + font.defaults.legerLineExtension, font.defaults.legerLineThickness / 2
        for leger = 3, math.floor(y) do rule(list, x - reach, x + reach, leger - half, leger + half, "leger") end
        for leger = -3, math.ceil(y), -1 do rule(list, x - reach, x + reach, leger - half, leger + half, "leger") end
        local sign = column.accidentals[i]
        if sign then
          list[#list + 1] = { op = "glyph", name = sign.name, x = x + sign.x, y = y, role = "accidental" }
          local box = font:box(sign.name)
          top, bottom = math.max(top, y + box.top), math.min(bottom, y + box.bottom)
        end
        list[#list + 1] = {
          op = "glyph", name = column.glyph, x = x - column.half - column.box.left, y = y,
          role = "note", id = column.event.id, center = x,
        }
      end
    else
      draw_bar(list, column, x)
      if #column.bar.strokes > 0 or column.bar.glyph then
        top, bottom = math.max(top, column.bar.to), math.min(bottom, column.bar.from)
      end
    end
  end

  -- marks above and below, stacked in input order
  for k = first, last do
    local column = columns[k]
    if column.kind == "bar" then
      local above, below = {}, {}
      for _, item in ipairs(column.marks) do
        local mark, text = item.mark, item.mark.text
        local x1, x2 = xs[k] + item.x - item.half, xs[k] + item.x + item.half
        if mark.side ~= "lyrics" then
          local up = mark.side == "above"
          local stack = up and above or below
          local edge = up and math.max(2, column.bar.to) or math.min(-2, column.bar.from)
          for _, object in ipairs(objects) do
            if object.x1 < x2 and object.x2 > x1 then
              edge = up and math.max(edge, object.top) or math.min(edge, object.bottom)
            end
          end
          if stack.edge then edge = stack.edge end
          local gap = stack.edge and d.stack_gap or d.mark_gap
          local y
          if mark.height then
            y = mark.height
            for _, object in ipairs(objects) do
              if object.x1 < x2 and object.x2 > x1 and object.top > y - text.depth
                and object.bottom < y + text.height then
                options.warn(mark.origin, ("the mark '%s' at the fixed place pitch(%g) touches a note"):format(mark.id, mark.height))
                break
              end
            end
          elseif up then
            if mark.place == "bar-tip" then edge = stack.edge or column.bar.to end
            if mark.place == "staff-top" then edge = stack.edge or 2 end
            y = edge + gap + text.depth
          else
            if mark.place == "bar-tip" then edge = stack.edge or column.bar.from end
            if mark.place == "staff-bottom" then edge = stack.edge or -2 end
            y = edge - gap - text.height
          end
          if up then
            stack.edge = math.max(stack.edge or -math.huge, y + text.height)
          else
            stack.edge = math.min(stack.edge or math.huge, y - text.depth)
          end
          top, bottom = math.max(top, y + text.height), math.min(bottom, y - text.depth)
          list[#list + 1] = {
            op = "text", text = text, x = x1, y = y, role = "mark", id = mark.id,
            bar = column.event.id, center = xs[k] + item.x,
          }
        end
      end
    end
  end

  -- one baseline per stanza for the whole system
  local edge = bottom - d.lyric_gap
  for stanza = 1, stanzas do
    local extent = options.stanza_extents[stanza] or { height = 0, depth = 0 }
    local y = edge - extent.height
    local previous
    for k = first, last do
      local column = columns[k]
      local lane = column.lanes[stanza]
      if lane and lane.syllable then
        local x1 = xs[k] - lane.left
        if previous then
          local hyphen = options.hyphens[stanza]
          list[#list + 1] = {
            op = "text", text = hyphen, x = (previous + x1 - hyphen.width) / 2, y = y,
            role = "hyphen", stanza = stanza,
          }
        end
        list[#list + 1] = {
          op = "text", text = lane.syllable.text, x = x1, y = y, role = "syllable",
          stanza = stanza, note = column.event.id, center = xs[k],
        }
        previous = lane.syllable.text.continues and xs[k] + lane.right or nil
      end
      for _, item in ipairs(column.marks or {}) do
        if item.mark.side == "lyrics" and item.mark.stanza == stanza then
          list[#list + 1] = {
            op = "text", text = item.mark.text, x = xs[k] + item.x - item.half, y = y,
            role = "mark", id = item.mark.id, bar = column.event.id, center = xs[k] + item.x,
          }
        end
      end
    end
    if previous then -- the word goes on in the next system
      list[#list + 1] = {
        op = "text", text = options.hyphens[stanza], x = previous + d.hyphen_pad, y = y,
        role = "hyphen", stanza = stanza,
      }
    end
    edge = y - extent.depth - d.stanza_gap
    bottom = y - extent.depth
  end
  return { ops = list, top = top, bottom = bottom, width = width }
end

-- options: width, font (smufl), hyphens, bar_style, centering, ragged_last,
-- warn(origin, message). Returns a list of systems, or nil and an error.
function M.score(score, options)
  if score.mode ~= "free" then
    return nil, { message = "mode=measured is read and checked, but not engraved yet" }
  end
  if #score.voices ~= 1 then
    return nil, { message = "only one voice can be engraved at present" }
  end
  local voice = score.voices[1]
  options.metrics = setmetatable(options.metrics or {}, { __index = M.defaults })
  options.warn = options.warn or function() end
  options.hyphens = options.hyphens or {}
  options.clef = voice.staff.clef
  local columns, problem = build_columns(voice, options)
  if not columns then return nil, problem end
  if #columns == 0 then return {} end

  local extents = {}
  local function measure(stanza, text)
    local e = extents[stanza] or { height = 0, depth = 0 }
    e.height, e.depth = math.max(e.height, text.height), math.max(e.depth, text.depth)
    extents[stanza] = e
  end
  for _, syllable in ipairs(score.syllables) do measure(syllable.stanza, syllable.text) end
  for _, mark in ipairs(score.marks) do
    if mark.stanza then measure(mark.stanza, mark.text) end
  end
  options.stanza_extents = extents

  local d = options.metrics
  local clef_box = options.font:box(pitch.clefs[options.clef].glyph)
  local starts = { staff = d.clef_left + clef_box.right + d.clef_right }
  local lines, column, needed = breaking.choose(columns, {
    target = options.width, starts = starts, ragged_last = options.ragged_last,
  })
  if not lines then
    return nil, {
      origin = columns[column].event.origin,
      message = ("the music from here to the next break needs %.1f staff spaces, but the line has %.1f")
        :format(needed or 0, options.width),
    }
  end

  local systems = {}
  for i, line in ipairs(lines) do
    local first, last = line[1], line[2]
    local s = 1
    local xs, width = spacing.place(columns, first, last, s, starts)
    local justified = true
    if i == #lines and options.ragged_last ~= false and width <= options.width then
      justified = false
    else
      xs, s, width = spacing.justify(columns, first, last, options.width, starts)
      width = options.width
    end
    recentre_bars(columns, first, last, xs, justified and options.width)
    local system = draw_system(columns, first, last, xs, width, options, score.stanzas)
    system.stretch, system.first, system.last = s, first, last
    systems[i] = system
  end
  return systems, nil, columns
end

return M
