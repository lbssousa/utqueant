-- utqueant/organ.lua: a vocal staff above the two staves of an organ.
-- Part of uTqueanT. Copyright (C) 2026 Laercio de Sousa.
-- SPDX-License-Identifier: GPL-3.0-or-later

--
-- No geometry here. The staves of the organ have group=organ. They do not repeat the
-- divisions of the voice (decisions A7 and A29): counterparts says which bars they
-- have instead, and add_bars puts them in the voices of the organ, in any mode.

local bars = require("utqueant.bars")
local fraction = require("utqueant.fraction")
local M = {}

M.groups = { organ = true } -- the values of group=

-- The staves and voices of a score with an organ: { first, last = the numbers of the
-- organ staves, vocal = the voice, voices = those of the organ, from the upper staff to the
-- lower one }. In measured music an organ staff can have two. Without any organ staff, nil; if
-- they cannot be engraved, nil and the error.
function M.formation(score)
  local found, others = {}, 0
  for i, staff in ipairs(score.staves) do
    if staff.group then found[#found + 1] = i else others = others + 1 end
  end
  if #found == 0 then return end
  local function problem(staff, message, ...)
    return nil, { origin = staff.origin, message = message:format(...) }
  end
  local top = score.staves[found[1]]
  if #found ~= 2 then
    return problem(top, "an organ has two staves with group=organ, and this score has %d", #found)
  end
  if others ~= 1 then
    return problem(top, "an organ needs one staff for the voice, without group=, above its two staves, and this score has %d", others)
  end
  if found[1] ~= 2 then
    return problem(top, "the staff of the voice must be declared before the two staves with group=organ, because it stands above them")
  end
  local formation = { first = 2, last = 3, voices = {} }
  for i, staff in ipairs(score.staves) do
    local count = 0
    for _, voice in ipairs(score.voices) do
      if voice.staff == staff then
        count = count + 1
        if i == 1 and count > 1 then
          return problem(voice, "the staff of the voice above an organ needs exactly one voice, and '%s' has more", staff.id)
        elseif count > 1 and score.mode ~= "measured" then
          return problem(voice, "two voices on one staff of the organ are engraved only with mode=measured at present; the staff '%s' has more than one", staff.id)
        elseif count > 2 then
          return problem(voice, "a staff of the organ has one voice or two, and '%s' has more", staff.id)
        end
        if i == 1 then formation.vocal = voice else table.insert(formation.voices, voice) end
      end
    end
    if count == 0 then return problem(staff, "the staff '%s' has no voice; each staff above or of an organ needs one", staff.id) end
  end
  return formation
end

-- The bars of the organ staves where the voice has these ones, in order: a list of
-- { type, source = the bar of the voice }. A bar of measured music is the same on all
-- staves and leaves no place for that of a division. Several divisions give one bar.
-- Only a double bar stays before a repeat-start, as at the end of a line.
function M.counterparts(row)
  local out, division = {}, nil
  for _, bar in ipairs(row) do
    local kind = bars.for_organ(bar.type)
    if kind and bars.is_metrical(bar.type) then
      out[#out + 1] = { type = kind, source = bar }
    elseif kind and #out == 0 and not (division and division.type == "double") then
      division = { type = kind, source = bar }
    end
  end
  local only = #out == 1 and bars.repeats(out[1].type) == "start"
  if division and (#out == 0 or only and division.type == "double") then table.insert(out, 1, division) end
  return out
end

-- The reach of a bar that says nothing about it. Only a division written on a staff
-- of the organ stays there: the other bars go through both.
function M.default_span(staff, type)
  if staff.group and (bars.is_metrical(type) or not bars.is_visible(type)) then return "group" end
  return "voice"
end

-- ---- free chant ----
--
-- The notes of the chant have no duration. Time is then the number of chant notes before
-- an event, and the notes of the organ last a number of them.

-- A bar for a message, with its place in the source
local function named(bar)
  return ("%s '%s'%s"):format(bar.type, bar.id, bar.origin and " (" .. bar.origin .. ")" or "")
end

-- The note of the voice that goes on through this time, if any.
local function held(voice, time)
  local note
  for _, event in ipairs(voice.events) do
    if event.kind == "note" then
      if event.time >= time then break end
      note = event
    end
  end
  return note and note.time + (note.duration or note.lasts) > time and note
end

-- Where the numbers of a voice stop agreeing with the bars of the chant: a text for the
-- message about its total, and the organ note that sounds through the first of these bars.
local function agreement(voice, chant)
  local agreed
  for _, bar in ipairs(chant.events) do
    if bar.kind == "bar" and bars.is_visible(bar.type) then
      local note = bar.time > voice.length and voice.last_note or held(voice, bar.time)
      if note then
        return ("; the first bar where no note of '%s' ends is the %s%s"):format(voice.id, named(bar),
          agreed and ", and the one before it, which agrees, is the " .. named(agreed) or ""), note
      end
      agreed = bar
    end
  end
  return agreed and ("; its notes agree with every bar of the chant up to the %s"):format(named(agreed)) or ""
end

-- Give every event of the three voices its time, and every note of the organ covers, the
-- number of chant notes that it lasts; begins, the first of them; and white, the colour of
-- its head. A note has the number that the author wrote, or 1. With at= and no number it
-- lasts up to the next note, if that one has at= too, or to the end of the chant.
function M.count(score, organ)
  local chant, number = {}, {} -- number: of each note of the chant, from 1
  for _, event in ipairs(organ.vocal.events) do
    event.time = fraction.new(#chant)
    if event.kind == "note" then
      chant[#chant + 1] = event
      number[event] = #chant
    end
  end
  organ.vocal.length = fraction.new(#chant)
  local total = #chant
  if total == 0 then
    return score:fail(organ.vocal.origin, "the voice '%s' has no notes, so an organ with mode=free has nothing to follow", organ.vocal.id)
  end

  local function begin(note) -- where a note with at= begins
    local target = note.at and score:find(note.at, "note", note.origin)
    if target and not number[target] then
      score:fail(note.origin, "at=%s must name a note of the chant, and '%s' belongs to the voice '%s'", note.at, target.id, target.voice.id)
    end
    return number[target]
  end

  for _, voice in ipairs(organ.voices) do
    local notes, starts = {}, {}
    for _, event in ipairs(voice.events) do
      if event.kind == "note" then
        notes[#notes + 1] = event
        starts[event] = begin(event)
      end
    end
    voice.last_note = notes[#notes]
    local done, k = 0, 0 -- the chant notes and the organ notes so far
    for _, event in ipairs(voice.events) do
      event.time = fraction.new(done)
      if event.kind == "note" then
        k = k + 1
        local start, before, after = starts[event], notes[k - 1], notes[k + 1]
        if start and start ~= done + 1 then
          if before and start == number[before.begins] then
            score:fail(event.origin, "the notes '%s' and '%s' of the voice '%s' both begin at the chant note '%s'; several organ notes over one chant note are not engraved yet",
              before.id, event.id, voice.id, event.at)
          elseif start <= done then
            score:fail(event.origin, "the note '%s' begins at the chant note '%s', but '%s' before it lasts up to '%s'",
              event.id, event.at, before.id, chant[math.min(done, total)].id)
          else
            score:fail(event.origin, "the note '%s' begins at the chant note '%s', but nothing in the voice '%s' sounds at '%s' before it; correct the numbers of chant notes, or write a rest, as in r*%d",
              event.id, event.at, voice.id, chant[done + 1].id, start - done - 1)
          end
          done = start - 1
          event.time = fraction.new(done)
        end
        local covers = event.count or 1
        if not event.count and start then
          if not after then
            covers = total - done
          elseif starts[after] then
            covers = math.max(1, starts[after] - start)
          end
        end
        event.begins = chant[math.min(done + 1, total)]
        event.covers, event.lasts = covers, fraction.new(covers)
        -- a recitation is sustained, although it counts as one note
        event.white = covers > 1 or event.begins.role == "recite" -- no effect on a rest
        if event.asked_head then event.white = event.asked_head == "white" end
        done = done + covers
      end
    end
    voice.length = fraction.new(done)
    if #notes == 0 then
      score:fail(voice.origin, "the voice '%s' of the organ has no notes; write a rest for the %d notes of the chant, as in r*%d", voice.id, total, total)
    elseif done ~= total then
      local where, crossed = agreement(voice, organ.vocal)
      local last = notes[#notes]
      for _, note in ipairs(notes) do
        if note.time + note.lasts > organ.vocal.length then last = note break end
      end
      score:fail((crossed or last).origin, "the notes of the voice '%s' last %d chant notes, but the voice '%s' has %d: %s%s",
        voice.id, done, organ.vocal.id, total,
        done < total and ("nothing sounds from its note %d ('%s') on"):format(done + 1, chant[done + 1].id) or ("the chant ends before the end of '%s'"):format(last.id), where)
    end
  end
end

-- How to divide what sounds through a place: a rest cannot be tied. The list has notes and
-- rests of the organ.
function M.division_advice(list)
  local note, rest
  for _, event in ipairs(list) do if event.rest then rest = true else note = true end end
  if note and rest then return "divide the note with a tie, and write two rests instead of one" end
  return rest and "write two rests instead of one" or "divide the note with a tie"
end

-- A division of the chant is the end of an organ note in both hands. If it is not, a number
-- before it is probably wrong, so the log says where.
function M.check_divisions(score, organ)
  local chant, seen = {}, {}
  for _, event in ipairs(organ.vocal.events) do if event.kind == "note" then chant[#chant + 1] = event end end
  for _, bar in ipairs(organ.vocal.events) do
    local time = bar.kind == "bar" and bars.is_visible(bar.type) and not bars.is_metrical(bar.type) and bar.time
    if time and not seen[time.n] then
      seen[time.n] = true
      local found, through = {}, {}
      for _, voice in ipairs(organ.voices) do
        local note = held(voice, time)
        if note then
          through[#through + 1] = note
          found[#found + 1] = ("'%s' of the voice '%s' lasts from note %d ('%s') to note %d ('%s') of the chant")
            :format(note.id, voice.id, note.time.n + 1, note.begins.id, note.time.n + note.covers, chant[note.time.n + note.covers].id)
        end
      end
      if #found > 0 then
        score.warnings[#score.warnings + 1] = { origin = bar.origin, message =
          ("the %s '%s' is not the end of an organ note: %s; correct the numbers of chant notes before it, or %s")
            :format(bar.type, bar.id, table.concat(found, ", and "), M.division_advice(through)) }
      end
    end
  end
end

-- ---- the bars of the organ ----

-- What a voice has at each time, by the text of the time: { written = bars that the
-- author wrote, at = index of the first event then, or one more than the last event }.
-- So a bar comes before the changes and the line break at its place.
local function places(voice)
  local out = {}
  local function place(time)
    local name = tostring(time)
    out[name] = out[name] or { time = time, written = {} }
    return out[name]
  end
  for i, event in ipairs(voice.events) do
    local here = place(event.time)
    here.at = here.at or i
    if event.kind == "bar" and not event.auto then
      table.insert(here.written, event)
    end
  end
  local last = place(voice.length)
  last.at = last.at or #voice.events + 1
  return out
end

local function any(list, test)
  for _, item in ipairs(list) do if test(item) then return true end end
  return false
end
local function through(bar) return bar.span == "group" end
local function on_staff(bar) return bar.span ~= "group" and bars.is_visible(bar.type) end
local function between(bar) return bar.span == "mensurstrich" and bars.is_visible(bar.type) end
-- a virgula has no stroke that could reach another staff
local function crosses(bar) return through(bar) and bars.is_visible(bar.type) and not bars.is_comma(bar.type) end
local function select(list, test)
  local out = {}
  for _, item in ipairs(list) do if test(item) then out[#out + 1] = item end end
  return out
end

-- Two bars that would be printed one over the other
local function clash(score, a, b, advice)
  score:fail(b.origin, "the %s '%s' of the voice '%s' and the %s '%s' of the voice '%s' are different bars at one place, and one of them reaches the staff of the other; %s",
    a.type, a.id, a.voice.id, b.type, b.id, b.voice.id, advice)
end
local one_hand = "write the bar of the organ in one of its voices only"

-- Report the first difference between two rows of bars that must be the same, if any.
local function compare(score, row, other)
  for k = 1, #row > 0 and #other > 0 and math.max(#row, #other) or 0 do
    local a, b = row[k] or row[#row], other[k] or other[#other]
    if #row < k or #other < k or a.type ~= b.type then return clash(score, a, b, one_hand) end
  end
end

-- Give the organ voices their bars, before the automatic ones of the measures: those of
-- the other voice of their staff, those of the other staff that go through both staves, or
-- else those that stand for the bars of the vocal staff. The bars that the author wrote in an
-- organ voice, one invisible among them, take their place on its staff. A bar that comes from
-- another one has it as source. Those that go through both staves must be the same in all
-- voices, and so must those of one staff. A mensurstrich stands between the staves and
-- replaces only the bar of its own voice, as on any staff that two voices share.
function M.add_bars(score, organ)
  local vocal, voices = places(organ.vocal), organ.voices
  local own, added, given = {}, {}, {} -- added, per voice: { place, bars }; given: by time
  for i, voice in ipairs(voices) do own[i], added[i], given[i] = places(voice), {}, {} end
  local function written(i, name) return own[i][name] and own[i][name].written or {} end

  -- Whether the voice has a note or rest at this time or later
  local function goes_on(voice, time)
    for _, event in ipairs(voice.events) do
      if event.kind == "note" and not (event.time < time) then return true end
    end
  end
  local function add(i, name, list, span)
    local place = own[i][name]
    if given[i][name] or not place or not place.at then return end -- held, or already at its end
    -- Where one voice of a staff has ended, the other one has the bar. At the end of a line
    -- the ended one would keep a bar that belongs to the next line.
    if not goes_on(voices[i], place.time) then
      for _, other in ipairs(voices) do
        if other ~= voices[i] and other.staff == voices[i].staff and goes_on(other, place.time) then return end
      end
    end
    local new = {}
    for _, item in ipairs(list) do
      new[#new + 1] = score:register({ voice = voices[i], type = item.type, span = item.span or span, marks = {}, auto = true,
        source = item.source, origin = item.source.origin, time = place.time }, "bar")
    end
    given[i][name] = true
    added[i][#added[i] + 1] = { at = place.at, bars = new }
  end
  -- The bars of each voice go to the others that have none. shared: to those of its own
  -- staff, or to those of the other one.
  local function copy(shared, test, span)
    for i, voice in ipairs(voices) do
      local seen = {} -- in the order of the events, so that the identifiers are the same in every run
      for _, event in ipairs(voice.events) do
        local name = tostring(event.time)
        if event.kind == "bar" and not seen[name] then
          seen[name] = true
          local row, copies = select(own[i][name].written, test), {}
          for k, bar in ipairs(row) do copies[k] = { type = bar.type, source = bar, span = through(bar) and "group" or span } end
          for j, other in ipairs(voices) do
            if j ~= i and (voice.staff == other.staff) == shared then
              if #copies > 0 and #written(j, name) == 0 then add(j, name, copies) end
              if j > i then compare(score, row, select(written(j, name), test)) end
            end
          end
        end
      end
    end
  end
  copy(true, function(bar) return bar.span ~= "mensurstrich" end, "staff")
  copy(false, through, "group")

  local seen = {}
  for _, event in ipairs(organ.vocal.events) do
    local name = tostring(event.time)
    if event.kind == "bar" and not seen[name] then
      seen[name] = true
      local row = select(vocal[name].written, function(bar) return bar.span ~= "mensurstrich" end)
      local list = M.counterparts(row)
      local crossed -- a note that sounds through this place
      for _, voice in ipairs(voices) do crossed = crossed or held(voice, event.time) or nil end
      if #list > 0 and not crossed then
        for i in ipairs(voices) do
          local others = {}
          for j in ipairs(voices) do
            if j ~= i then table.move(written(j, name), 1, #written(j, name), #others + 1, others) end
          end
          if #written(i, name) == 0 and not any(others, through) then add(i, name, list, #others == 0 and "group" or "staff") end
        end
      elseif #list > 0 and score.mode == "measured" and not any(row, through) and not bars.is_metrical(list[1].source.type) then
        local bar = list[1].source
        score.warnings[#score.warnings + 1] = { origin = bar.origin, message =
          ("the %s '%s' has no bar on the organ staves, because '%s' of the voice '%s' sounds through it; divide that note with a tie to have one")
            :format(bar.type, bar.id, crossed.id, crossed.voice.id) }
      end
    end
  end

  for i, voice in ipairs(voices) do
    table.sort(added[i], function(a, b) return a.at > b.at end) -- from the end, so that the places stay right
    for _, item in ipairs(added[i]) do
      for k = #item.bars, 1, -1 do table.insert(voice.events, item.at, item.bars[k]) end
    end
    for index, event in ipairs(voice.events) do event.index = index end
  end
end

-- Which bars of the organ voices count, that is, start a new measure if they stand
-- inside one: { [bar] = true or false }. A bar of the organ takes the place of those of the
-- voice at that time, so it counts if one of them does, also an invisible one, and the
-- staves stay together. Where the voice has no bar, an invisible one does not count, and
-- another counts by its own type, or by that of the one it comes from.
function M.counted(organ)
  local function rows(voice, all)
    local out = {}
    for _, event in ipairs(voice.events) do
      if event.kind == "bar" and (all or bars.is_visible(event.type)) then
        local name = tostring(event.time)
        out[name] = out[name] or {}
        table.insert(out[name], event)
      end
    end
    return out
  end
  local function measured(bar) return bars.is_visible(bar.type) and bars.is_metrical((bar.source or bar).type) end
  local sung, out = rows(organ.vocal), {}
  for _, voice in ipairs(organ.voices) do
    for name, row in pairs(rows(voice, true)) do
      local above = sung[name]
      local all = above and any(above, measured) and not any(row, measured) -- only others under a measured bar
      for _, bar in ipairs(row) do
        if above and not any(above, measured) then out[bar] = false else out[bar] = all or measured(bar) end
      end
    end
  end
  return out
end

-- Where the vocal staff has a bar of measured music only between the staves, the organ gets
-- none, but its measures start again with those of the voice: { [organ voice] = { [time, as
-- text] = true } }, without the times where that voice has a bar of its own. nil if there are none.
function M.restarts(organ)
  local times = {}
  for _, event in ipairs(organ.vocal.events) do
    if event.kind == "bar" and between(event) and bars.is_metrical(event.type) then times[tostring(event.time)] = true end
  end
  if not next(times) then return end
  local out = {}
  for _, voice in ipairs(organ.voices) do
    local own = {}
    for time in pairs(times) do own[time] = true end
    for _, event in ipairs(voice.events) do
      if event.kind == "bar" then own[tostring(event.time)] = nil end
    end
    out[voice] = own
  end
  return out
end

-- The automatic bars of the measures go through both organ staves, unless the other
-- one has a bar of its own there, or a mensurstrich of the voice fills the space between
-- them.
function M.join_measures(organ)
  local vocal, own = places(organ.vocal), {}
  for i, voice in ipairs(organ.voices) do own[i] = places(voice) end
  for i, voice in ipairs(organ.voices) do
    for _, event in ipairs(voice.events) do
      if event.kind == "bar" and event.auto and not event.source then
        local name = tostring(event.time)
        local alone = vocal[name] and any(vocal[name].written, between)
        for j, other in ipairs(own) do
          alone = alone or j ~= i and other[name] and any(other[name].written, on_staff)
        end
        event.span = alone and "staff" or "group"
      end
    end
  end
end

-- Where the bars of one time stand: the smallest numbers that rise along each row and
-- are equal for linked bars. nil if the links cross.
local function number(rows, links)
  local slot, total = {}, 0
  for _, row in ipairs(rows) do
    total = total + #row
    for _, bar in ipairs(row) do slot[bar] = 1 end
  end
  local changed
  repeat
    changed = false
    local function raise(bar, value)
      if slot[bar] < value then slot[bar], changed = value, true end
      return value <= total
    end
    for _, row in ipairs(rows) do
      for k = 2, #row do if not raise(row[k], slot[row[k - 1]] + 1) then return end end
    end
    for _, link in ipairs(links) do
      raise(link[1], slot[link[2]])
      raise(link[2], slot[link[1]])
    end
  until not changed
  return slot
end

-- The links between the bars of one time, the most important first. rows: those of the
-- voice and those of each voice of the organ.
local function linked(rows)
  local links, tied = {}, {} -- tied: by bar, the rows where it already has a partner
  local slot = number(rows, links)
  local function link(i, a, j, b)
    tied[a], tied[b] = tied[a] or {}, tied[b] or {}
    if tied[a][j] or tied[b][i] then return end
    links[#links + 1] = { a, b }
    local new = number(rows, links)
    if new then
      slot, tied[a][j], tied[b][i] = new, true, true
    else
      links[#links] = nil
    end
  end
  local function match(i, j, test)
    for _, a in ipairs(rows[i]) do
      for _, b in ipairs(rows[j]) do if test(a, b) then link(i, a, j, b) end end
    end
  end
  local function each(f) for i = 2, #rows do f(i) end end
  local function pairs_of(f) each(function(i) for j = i + 1, #rows do f(i, j) end end) end
  -- the strokes through both organ staves are the same in all its rows
  pairs_of(function(i, j)
    local one, other = select(rows[i], crosses), select(rows[j], crosses)
    for k = 1, math.min(#one, #other) do link(i, one[k], j, other[k]) end
  end)
  each(function(i) match(1, i, function(a, b) return b.source == a end) end)
  each(function(i) match(1, i, function(a, b) return b.type == a.type end) end)
  each(function(i) match(1, i, function(a, b) return b.type == bars.for_organ(a.type) end) end)
  pairs_of(function(i, j) match(i, j, function(a, b) return a.type == b.type end) end)
  if #rows[1] == 1 then
    each(function(i) match(1, i, function(_, b) return through(b) end) match(1, i, function() return true end) end)
  end
  return slot
end

-- Once all bars are there: give each one its slot, the number of its place among those
-- of its time, and beside, the bar of the voice at the same place. A bar that the author
-- wrote cannot stand under a different one that crosses its staff.
function M.align(score, organ)
  local times, order = {}, {}
  local voices = { organ.vocal, table.unpack(organ.voices) }
  for i, voice in ipairs(voices) do
    for _, event in ipairs(voice.events) do
      if event.kind == "bar" then
        local name = tostring(event.time)
        if not times[name] then
          times[name] = {}
          for k in ipairs(voices) do times[name][k] = {} end
          order[#order + 1] = times[name]
        end
        table.insert(times[name][i], event)
      end
    end
  end
  for _, rows in ipairs(order) do
    local slot, crossing = linked(rows), {}
    for i, row in ipairs(rows) do
      for _, bar in ipairs(row) do
        bar.slot = slot[bar]
        for _, sung in ipairs(i > 1 and rows[1] or {}) do
          if slot[sung] == slot[bar] then bar.beside = sung end
        end
        local sung = bar.beside
        if i > 1 and not bar.auto and bars.is_visible(bar.type) and sung and crosses(sung)
            and not M.same_stroke(sung, bar) then
          clash(score, sung, bar, "write only one of them, or the bar of the voice without span=group")
        elseif i > 1 and not bar.auto and bars.is_visible(bar.type) then
          crossing[bar.slot] = crossing[bar.slot] or {}
          for _, other in ipairs(crossing[bar.slot]) do
            if other.type ~= bar.type and (crosses(other) or crosses(bar) or between(other) and between(bar)) then
              clash(score, other, bar, one_hand)
              break
            end
          end
          table.insert(crossing[bar.slot], bar)
        end
      end
    end
  end
end

-- Whether a bar under one that crosses its staff adds nothing to it
function M.same_stroke(long, bar)
  return bar.auto or bar.type == long.type or bar.type == bars.for_organ(long.type)
end

return M
