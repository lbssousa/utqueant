-- utqueant/model.lua: the musical content of one score, linked by identifiers.
-- Part of uTqueanT. Copyright (C) 2026 Laercio de Sousa.
-- SPDX-License-Identifier: GPL-3.0-or-later

--
-- No TeX calls and no geometry here. Errors and warnings are collected with
-- their origin; a score with errors is never engraved.

local fraction = require("utqueant.fraction")
local timeline = require("utqueant.timeline")
local pitch = require("utqueant.pitch")
local keys = require("utqueant.keys")
local bars = require("utqueant.bars")
local meter = require("utqueant.meter")
local organ = require("utqueant.organ")
local symbols = require("utqueant.symbols")

local M = {}
local Score = {}
Score.__index = Score

local sides = { above = true, below = true }
local slur_sides = { auto = true, above = true, below = true }
local tie_values = { ["false"] = true, ["true"] = true, above = true, below = true }
local spans = { voice = true, staff = true, group = true, mensurstrich = true }
local affinities = { ["end"] = true, start = true, both = true }
local roles = { note = true, recite = true }
local shapes = { quilisma = true } -- a note without a shape has an ordinary head
local parts = { intonatio = true, tenor = true, flexa = true, mediatio = true, terminatio = true } -- of a psalm tone
local heads = { white = true, black = true } -- of a note of an organ in free chant
local functions = { preparatory = true, accent = true, additional = true } -- of a note in such a part
M.cadences = { flexa = true, mediatio = true, terminatio = true }

function M.new(options)
  options = options or {}
  local mode = options.mode or "free"
  local score = setmetatable({
    mode = mode, staves = {}, voices = {}, syllables = {}, marks = {},
    ties = {}, slurs = {}, symbols = {},
    ids = {}, errors = {}, warnings = {}, auto = 0, stanzas = 0,
    neumes = {}, -- neumatic groups: a list, and "=name" for those named by the user
    accent_groups = {}, -- accented groups: a list, and "=name" for each named group
  }, Score)
  if mode ~= "free" and mode ~= "measured" then
    score:fail(nil, "the mode must be 'free' or 'measured', not '%s'", mode)
    score.mode = "free"
  end
  if options.auto_beam ~= nil and type(options.auto_beam) ~= "boolean" then
    score:fail(nil, "auto-beam must be true or false, not '%s'", tostring(options.auto_beam))
  end
  return score
end

function Score:fail(origin, message, ...)
  self.errors[#self.errors + 1] = { origin = origin, message = message:format(...) }
end

function Score:register(object, kind, id)
  if not id or id == "" then
    repeat
      self.auto = self.auto + 1
      id = "auto-" .. self.auto
    until not self.ids[id]
  elseif self.ids[id] then
    local first = self.ids[id].origin
    self:fail(object.origin, "the identifier '%s' is already used%s", id,
      first and (" at " .. first) or "")
    return nil
  end
  object.id, object.kind = id, kind
  self.ids[id] = object
  return object
end

-- Look up an identifier and check its kind.
function Score:find(id, kind, origin)
  local object = self.ids[id]
  if not object then
    self:fail(origin, "there is no %s with the identifier '%s'", kind, id)
  elseif object.kind ~= kind then
    self:fail(origin, "'%s' is a %s, not a %s", id, object.kind, kind)
  else
    return object
  end
end

function Score:add_staff(t)
  local clef = t.clef or "treble"
  if not pitch.clefs[clef] then
    self:fail(t.origin, "unknown clef '%s'", clef)
    clef = "treble"
  end
  local key, message = keys.parse(t.key or 0)
  if not key then self:fail(t.origin, "%s", message) end
  local staff_meter
  if t.meter then
    if self.mode ~= "measured" then
      self:fail(t.origin, "a meter can only be set when mode=measured")
    elseif type(t.meter) == "table" then
      staff_meter = t.meter
    else
      local parsed, m_msg = meter.parse(t.meter)
      if not parsed then self:fail(t.origin, "%s", m_msg) else staff_meter = parsed end
    end
  end
  if t.group and not organ.groups[t.group] then
    self:fail(t.origin, "unknown group '%s' of a staff; the only one is group=organ, for the two staves of an organ", t.group)
  end
  local staff = self:register({ clef = clef, key = key or 0, meter = staff_meter, group = t.group, origin = t.origin }, "staff", t.id)
  if staff then
    self.staves[#self.staves + 1] = staff
    self.current_staff, self.current_voice = staff, nil
  end
  return staff
end

function Score:add_voice(t)
  local staff = t.staff and self:find(t.staff, "staff", t.origin)
  if t.staff and not staff then return end
  staff = staff or self.current_staff or self:add_staff { origin = t.origin }
  local voice = self:register({ staff = staff, events = {}, origin = t.origin }, "voice", t.id)
  if voice then
    voice.part, self.next_part = self.next_part, nil
    voice.waiting, self.next_symbol = self.next_symbol, nil
    self.voices[#self.voices + 1] = voice
    self.current_voice = voice
  end
  return voice
end

function Score:voice_for(id, origin)
  if id then return self:find(id, "voice", origin) end
  return self.current_voice or self:add_voice { origin = origin }
end

-- \clef and \key. name: "clef" or "key"; t.voice: a voice other than the last
-- one declared. Before the first note they are a property of the staff of that
-- voice, or of a staff declared after it. Later they are an event of the voice,
-- { clef = name } or { key = number }.
function Score:set_on_staff(name, value, t)
  local voice = self.current_voice
  if t.voice then
    voice = self:find(t.voice, "voice", t.origin)
    if not voice then return end
  end
  local later = voice and voice.sounds
  local change = { voice = voice, [name] = value, origin = t.origin }
  if (later or t.id) and not self:register(change, name, t.id) then return end
  if later then
    voice.events[#voice.events + 1] = change
    change.index = #voice.events
    return change
  end
  local staff = voice and voice.staff or self.current_staff
  if not staff then return self:add_staff { [name] = value, origin = t.origin } end
  for _, other in ipairs(self.voices) do
    if other.staff == staff and other.sounds then
      return self:fail(t.origin, "the staff '%s' already has notes in the voice '%s'; give the %s before them, or as a change between the notes of a voice",
        staff.id, other.id, name)
    end
  end
  staff[name] = value
end

function Score:set_clef(clef, t)
  t = t or {}
  if not pitch.clefs[clef] then return self:fail(t.origin, "unknown clef '%s'", clef) end
  return self:set_on_staff("clef", clef, t)
end

function Score:set_key(text, t)
  t = t or {}
  local key, message = keys.parse(text)
  if not key then return self:fail(t.origin, "%s", message) end
  return self:set_on_staff("key", key, t)
end

function Score:set_meter(text, t)
  t = t or {}
  if self.mode ~= "measured" then
    return self:fail(t.origin, "a meter can only be set when mode=measured")
  end
  local parsed, message = meter.parse(text)
  if not parsed then return self:fail(t.origin, "%s", message) end
  return self:set_on_staff("meter", parsed, t)
end

function Score:set_partial(text, t)
  t = t or {}
  if self.mode ~= "measured" then
    return self:fail(t.origin, "\\partial can only be used when mode=measured")
  end
  local duration, message = meter.parse_partial(text)
  if not duration then return self:fail(t.origin, "%s", message) end
  local voice = self.current_voice
  if t.voice then
    voice = self:find(t.voice, "voice", t.origin)
    if not voice then return end
  end
  if voice and voice.sounds then
    return self:fail(t.origin, "\\partial must come before the first note or rest")
  end
  local staff = voice and voice.staff or self.current_staff
  if not staff then
    staff = self:add_staff { origin = t.origin }
  end
  for _, other in ipairs(self.voices) do
    if other.staff == staff and other.sounds then
      return self:fail(t.origin, "the staff '%s' already has notes in the voice '%s'; give \\partial before them",
        staff.id, other.id)
    end
  end
  staff.partial = { duration = duration, origin = t.origin }
end

-- A neumatic group: { name, voice, last = its last note so far }. Groups made
-- by the shorthand get their names in finish, when all the others are known.
function Score:add_neume(name)
  local neume = { name = name }
  self.neumes[#self.neumes + 1] = neume
  if name then self.neumes["=" .. name] = neume end
  return neume
end

-- previous: the note or bar before the note in its voice; a change of clef or
-- key, or a line break, has no sound and divides nothing
function Score:join_neume(note, neume, previous)
  if note.rest then return self:fail(note.origin, "a rest cannot belong to a neume") end
  if neume.voice and neume.voice ~= note.voice then
    return self:fail(note.origin, "the neume '%s' belongs to the voice '%s', not to '%s'",
      neume.name, neume.voice.id, note.voice.id)
  end
  if neume.last and neume.last ~= previous then
    self:fail(note.origin, "the notes of the neume '%s' are not consecutive: something comes between '%s' and '%s'",
      neume.name, neume.last.id, note.id)
  end
  neume.voice, neume.last, note.neume = note.voice, note, neume
end

-- An accented group: { name, voice, first, last, part, count, invalid }.
function Score:add_accent_group(name)
  local group = { name = name, count = 0 }
  self.accent_groups[#self.accent_groups + 1] = group
  self.accent_groups["=" .. name] = group
  return group
end

-- previous: the note or bar before the note in its voice; a change of clef or
-- key, or a line break, has no sound and divides nothing.
function Score:join_accent_group(note, group, previous)
  if note.rest then
    group.invalid = true
    return self:fail(note.origin, "a rest cannot belong to an accent-group")
  end
  if group.voice and group.voice ~= note.voice then
    group.invalid = true
    return self:fail(note.origin, "the accent-group '%s' belongs to the voice '%s', not to '%s'",
      group.name, group.voice.id, note.voice.id)
  end
  if group.last and group.last ~= previous then
    group.invalid = true
    return self:fail(note.origin, "the notes of the accent-group '%s' are not consecutive: something comes between '%s' and '%s'",
      group.name, group.last.id, note.id)
  end
  if group.count > 0 and group.part ~= note.part then
    group.invalid = true
    self:fail(note.origin, "the notes of the accent-group '%s' must belong to the same part: '%s' has %s, but '%s' has %s",
      group.name, group.first.id, group.part and ("part=" .. group.part) or "no part",
      note.id, note.part and ("part=" .. note.part) or "no part")
  end
  group.voice, group.first, group.last = note.voice, group.first or note, note
  group.count = group.count + 1
  if group.count == 1 then group.part = note.part end
  note.accent_group = group
end

function Score:check_part(part, origin)
  if not part or parts[part] then return true end
  self:fail(origin, "unknown part of a psalm tone '%s'; it is intonatio, tenor, flexa, mediatio or terminatio", part)
end

-- \psalmpart: the part of the notes that follow in the voice, if they have none of
-- their own; an empty one ends it. Before a voice is declared, it is for the next one,
-- as \key is.
function Score:set_part(part, t)
  t = t or {}
  if part == "" then part = nil end
  if not self:check_part(part, t.origin) then return end
  if not t.voice and not self.current_voice then
    self.next_part = part
    return
  end
  local voice = self:voice_for(t.voice, t.origin)
  if voice then voice.part = part end
end

-- A tuplet is a span, not a timed event. Preserve the written figure for
-- engraving, and give every consumer of duration the same scaled fraction.
function Score:begin_tuplet(text, origin)
  if self.open_tuplet then
    self.open_tuplet.depth = self.open_tuplet.depth + 1
    return self:fail(origin, "nested tuplets are not supported")
  end
  if self.mode ~= "measured" then
    return self:fail(origin, "\\tuplet can only be used when mode=measured")
  end
  local n, d = text:match("^%s*(%d+)%s*/%s*(%d+)%s*$")
  n, d = tonumber(n), tonumber(d)
  if not n or n < 2 or n > 16 or d < 1 or d > 16 or n == d then
    return self:fail(origin, "invalid tuplet ratio '%s'; expected N/D with N=2..16, D=1..16 and N different from D", text)
  end
  self.open_tuplet = { n = n, scale = fraction.new(d, n), ratio = n .. "/" .. d, depth = 1, origin = origin }
end

function Score:end_tuplet()
  local group = self.open_tuplet
  if not group then return end -- already diagnosed at the opening
  group.depth = group.depth - 1
  if group.depth > 0 then return end
  self.open_tuplet = nil
  if group.first == group.last then
    self:fail(group.origin, "a tuplet needs at least two notes or rests")
  end
end

-- Is it a voice of an organ under free chant? Its notes last a number of chant notes.
local function accompanies(score, voice)
  return score.mode == "free" and voice ~= nil and voice.kind == "voice" and voice.staff.group == "organ"
end

-- What only such a note can have. Returns true if all is well.
function Score:check_organ_note(parsed, t, voice)
  local head = t.head
  if head and not heads[head] then
    return self:fail(t.origin, "unknown head '%s'; it is white or black", head)
  end
  local given = parsed.count and "*" .. parsed.count or t.at and "at=" .. t.at or head and "head=" .. head
  if given and self.mode == "measured" then
    return self:fail(t.origin, "%s is for an organ with mode=free, whose notes have no duration of their own", given)
  elseif given and not accompanies(self, voice) then
    return self:fail(t.origin, "%s is for the notes of an organ, and the staff of the voice '%s' does not have group=organ", given, voice.id)
  elseif head and parsed.rest then
    return self:fail(t.origin, "a rest cannot have head=%s", head)
  end
  return true
end

-- t.neume: the name of a group; t.group: a group made by the shorthand.
-- parsed.written: how the shorthand writes a note with a shape
function Score:append_note(parsed, t)
  local voice = self:voice_for(t.voice, t.origin)
  if not voice then return end
  local role = t.role or "note"
  if not roles[role] then
    return self:fail(t.origin, "unknown note role '%s'", role)
  end
  local part = t.part or voice.part
  if not self:check_part(part, t.origin) then return end
  if t["function"] and not functions[t["function"]] then
    return self:fail(t.origin, "unknown note function '%s'; it is preparatory, accent or additional", t["function"])
  end
  if t.shape then
    if not shapes[t.shape] then return self:fail(t.origin, "unknown note shape '%s'", t.shape) end
    local where = parsed.rest and "a rest" or #parsed.pitches > 1 and "a chord" or role == "recite" and "a reciting note"
      or self.mode == "measured" and "a note with mode=measured"
    if where then
      return self:fail(t.origin, "%s cannot have shape=%s%s", where, t.shape,
        parsed.written and (", written with the letter w in '%s'"):format(parsed.written) or "")
    end
  end
  if self.mode == "free" and parsed.duration then
    return self:fail(t.origin, "notes have no duration when mode=free; remove the number or use mode=measured%s",
      accompanies(self, voice) and "; the number of chant notes that an organ note lasts has a * before it, as in d'*3" or "")
  end
  if self.mode == "measured" and not parsed.duration then
    return self:fail(t.origin, "notes need a duration when mode=measured, as in g'4")
  end
  if not self:check_organ_note(parsed, t, voice) then return end
  local curves = self.mode == "measured" or accompanies(self, voice) -- can it have ties and slurs of its own?
  local beam_val
  if t.beam ~= nil and t.beam ~= "" then
    local trimmed = tostring(t.beam):match("^%s*(.-)%s*$")
    if trimmed == "" or trimmed:find("%s") then
      return self:fail(t.origin, "invalid beam='%s'; expected 'none' or a single identifier without spaces", tostring(t.beam))
    end
    if self.mode ~= "measured" then
      return self:fail(t.origin, "beam=%s can only be used when mode=measured", trimmed)
    end
    if parsed.rest then
      return self:fail(t.origin, "a rest cannot have beam=%s", trimmed)
    end
    if role == "recite" then
      return self:fail(t.origin, "a reciting note cannot have beam=%s", trimmed)
    end
    if not parsed.head or parsed.head < 8 then
      return self:fail(t.origin, "a note with duration %s cannot have beam=%s; only eighth notes and shorter (8, 16, 32, 64) can be beamed",
        tostring(parsed.head or parsed.duration), trimmed)
    end
    beam_val = trimmed
  end
  local tie_val
  if t.tie ~= nil and t.tie ~= "" then
    local trimmed = tostring(t.tie):match("^%s*(.-)%s*$")
    if not tie_values[trimmed] then
      return self:fail(t.origin, "invalid tie='%s'; expected false, true, above, or below", tostring(t.tie))
    end
    if not curves then
      return self:fail(t.origin, "tie=%s can only be used when mode=measured", trimmed)
    end
    if parsed.rest then
      return self:fail(t.origin, "a rest cannot have tie=%s", trimmed)
    end
    if role == "recite" then
      return self:fail(t.origin, "a reciting note cannot have tie=%s", trimmed)
    end
    if trimmed == "false" and (parsed.tie or parsed.tied) then
      return self:fail(t.origin, "conflicting tie syntax: '~' cannot be combined with tie=false")
    end
    if parsed.tied and trimmed ~= "false" then
      return self:fail(t.origin, "tie=%s is the same as '~' after the chord, which cannot be combined with '~' inside it", trimmed)
    end
    if trimmed == "above" or trimmed == "below" then
      tie_val = trimmed
    elseif trimmed == "true" then
      tie_val = "auto"
    end
  end
  if parsed.tie or parsed.tied then
    if not curves then
      return self:fail(t.origin, "ties ('~') can only be used when mode=measured")
    end
    if parsed.rest then
      return self:fail(t.origin, "a rest cannot be tied")
    end
    if role == "recite" then
      return self:fail(t.origin, "a reciting note cannot be tied")
    end
    tie_val = tie_val or "auto"
  end
  if parsed.slur_markers then
    if not curves then
      return self:fail(t.origin, "slur markers '(' and ')' can only be used when mode=measured")
    end
    if parsed.rest then
      return self:fail(t.origin, "a rest cannot have a slur marker '%s'", parsed.slur_markers[1])
    end
    if role == "recite" then
      return self:fail(t.origin, "a reciting note cannot have a slur marker '%s'", parsed.slur_markers[1])
    end
  end
  local note = self:register({
    voice = voice, role = role, shape = t.shape, pitches = parsed.pitches, rest = parsed.rest,
    duration = parsed.duration, head = parsed.head, dots = parsed.dots, origin = t.origin,
    part = part, ["function"] = t["function"], beam = beam_val, tie = tie_val, tied = parsed.tied,
    count = parsed.count, at = t.at, asked_head = t.head,
  }, "note", t.id)
  if note then
    local group = self.open_tuplet
    if group then
      if role == "recite" then return self:fail(t.origin, "a tuplet cannot contain a reciting note") end
      if group.first and group.first.voice ~= voice then return self:fail(t.origin, "a tuplet cannot cross voices") end
      group.first, group.last = group.first or note, note
      note.tuplet, note.duration = group, note.duration * group.scale
    end
    local neume = t.group or t.neume and (self.neumes["=" .. t.neume] or self:add_neume(t.neume))
    if neume then self:join_neume(note, neume, voice.latest) end
    local ag_name = t.accent_group or t["accent-group"]
    if ag_name == "" then ag_name = nil end
    local ag = ag_name and (self.accent_groups["=" .. ag_name] or self:add_accent_group(ag_name))
    if ag then self:join_accent_group(note, ag, voice.latest) end
    voice.events[#voice.events + 1] = note
    note.index = #voice.events
    voice.latest, voice.sounds = note, true
    if voice.waiting then
      self:join_symbol(voice.waiting, note)
      voice.waiting = nil
    end
    for _, marker in ipairs(parsed.slur_markers or {}) do
      if marker == "(" then
        if voice.open_slur then
          self:fail(note.origin, "nested slur '(' on note '%s'; the slur opened at '%s' is not closed yet",
            note.id, voice.open_slur.note.id)
        else
          voice.open_slur = { note = note, origin = note.origin }
        end
      elseif marker == ")" then
        if not voice.open_slur then
          self:fail(note.origin, "unmatched slur ')' on note '%s' with no matching '('", note.id)
        elseif voice.open_slur.note == note then
          self:fail(note.origin, "a slur cannot start and end on the same note '%s'", note.id)
          voice.open_slur = nil
        else
          local item = self:register({
            voice = voice, from = voice.open_slur.note, to = note,
            from_id = voice.open_slur.note.id, to_id = note.id,
            side = "auto", shorthand = true, origin = voice.open_slur.origin,
          }, "slur")
          if item then self.slurs[#self.slurs + 1] = item end
          voice.open_slur = nil
        end
      end
    end
  end
  return note
end

function Score:add_note(t)
  local parsed, message = pitch.parse(t.text)
  if not parsed then return self:fail(t.origin, "%s", message) end
  return self:append_note(parsed, t)
end

-- A chord symbol, for the note with the identifier t.note or for the next one of the
-- voice. Before any voice, as for \psalmpart, it waits for the next one. by: who made it;
-- a symbol of the author prevails over any other.
function Score:add_symbol(t)
  local symbol, known = symbols.parse(t.text)
  if not symbol then return self:fail(t.origin, "the chord symbol is empty; for a passage without harmony, write \\chord{N.C.}") end
  symbol.origin, symbol.print, symbol.by = t.origin, t.print, "author"
  local missing = t.print and t.print.missing or {}
  local lost = #missing > 0 and ("the font of the symbols does not have '%s', left out on the page"):format(table.concat(missing, "', '"))
  if not known or lost then
    self.warnings[#self.warnings + 1] = { origin = t.origin,
      message = ("the chord symbol '%s' %s"):format(symbol.text, known and "is not complete; " .. lost
        or "is not recognised; " .. (lost or "it is printed as it was written")) }
  end
  self.symbols[#self.symbols + 1] = symbol
  local voice
  if t.voice then
    voice = self:find(t.voice, "voice", t.origin)
    if not voice then return end
  end
  if t.note then
    symbol.note_id, symbol.voice = t.note, voice -- the note can come later
    return symbol
  end
  voice = voice or self.current_voice
  local waiting = voice and voice.waiting or not voice and self.next_symbol
  if waiting then
    return self:fail(t.origin, "the chord symbols '%s' and '%s' are for the same note; write the note twice, with a tie if it sounds once",
      waiting.text, symbol.text)
  end
  if voice then voice.waiting = symbol else self.next_symbol = symbol end
  return symbol
end

function Score:join_symbol(symbol, note)
  if note.symbol then
    return self:fail(symbol.origin, "the note '%s' already has the chord symbol '%s'; write the note twice, with a tie if it sounds once",
      note.id, note.symbol.text)
  end
  note.symbol, symbol.note = symbol, note
end

-- Symbols that name their note, and those that no note followed.
function Score:check_symbols()
  for _, symbol in ipairs(self.symbols) do
    if symbol.note_id then
      local note = self:find(symbol.note_id, "note", symbol.origin)
      if note and symbol.voice and note.voice ~= symbol.voice then
        self:fail(symbol.origin, "the note '%s' belongs to voice '%s', not to '%s'", note.id, note.voice.id, symbol.voice.id)
      elseif note then
        self:join_symbol(symbol, note)
      end
    end
  end
  local lost = { self.next_symbol }
  for _, voice in ipairs(self.voices) do lost[#lost + 1] = voice.waiting end
  for _, symbol in ipairs(lost) do
    self:fail(symbol.origin, "no note follows the chord symbol '%s' in its voice; write it before its note, or name the note or the voice, as in \\utqchord[note=...]{%s}",
      symbol.text, symbol.text)
  end
end

-- All the symbols of a system stand in one row, whatever their voice: at one time there
-- can be only one. Equal ones are printed once, over the highest staff that has them.
function Score:check_common_symbols()
  if #self.symbols < 2 or #self.voices < 2 then return end
  local first = {}
  for _, staff in ipairs(self.staves) do
    for _, voice in ipairs(self.voices) do
      for _, event in ipairs(voice.staff == staff and voice.events or {}) do
        local symbol = event.symbol
        local other = symbol and first[tostring(event.time)]
        if other and symbols.equal(other, symbol) then
          symbol.same_as = other
        elseif other then
          self:fail(symbol.origin, "the chord symbol '%s' of the note '%s' is at the same time as '%s' of the note '%s', in voice '%s'",
            symbol.text, event.id, other.text, other.note.id, other.note.voice.id)
        elseif symbol then
          first[tostring(event.time)] = symbol
        end
      end
    end
  end
end

-- A line of music ends between the notes on both sides of the break. It has no sound
-- and divides nothing, like a change of clef or key.
function Score:add_break(t)
  if self.open_tuplet then return self:fail(t.origin, "a line break is not allowed inside a tuplet") end
  local justify = t.justify or "true"
  if justify ~= "true" and justify ~= "false" then
    return self:fail(t.origin, "justify= must be true or false in a line break, not '%s'", justify)
  end
  local voice = self:voice_for(t.voice, t.origin)
  local item = voice and self:register({ voice = voice, ragged = justify == "false" or nil, origin = t.origin }, "break", t.id)
  if item then
    voice.events[#voice.events + 1] = item
    item.index = #voice.events
  end
  return item
end

-- The number of the stanza of a syllable, 1 by default.
function Score:stanza_number(t)
  local stanza = tonumber(t.stanza or 1)
  if not stanza or math.type(stanza) ~= "integer" or stanza < 1 then
    return self:fail(t.origin, "'%s' is not a stanza number", tostring(t.stanza))
  end
  return stanza
end

-- text is an opaque reference to a typeset box with
-- { width, height, depth, center, continues, sign, divided }; sign: the first dagger or
-- star in it; divided: the first one that is inside a word there. A syllable points
-- to its notes, or to a bar.
function Score:add_syllable(t)
  if t.bar then return self:add_bar_syllable(t) end
  if not t.note then
    return self:fail(t.origin, "the syllable needs note=, with the identifier of its first note, or bar=, with that of a bar")
  end
  local first = self:find(t.note, "note", t.origin)
  local last = t.last and self:find(t.last, "note", t.origin) or first
  if not first or not last then return end
  local stanza = self:stanza_number(t)
  if not stanza then return end
  if t.text and t.text.sign then
    return self:fail(t.origin, "the sign '%s' cannot be in the syllable of a note: it belongs to a bar; write \\syl{%s}{minima} or \\utqsyllable[bar=...]{%s}",
      t.text.sign, t.text.sign, t.text.sign)
  end
  if first.rest then return self:fail(t.origin, "a syllable cannot be sung on the rest '%s'", first.id) end
  if first.voice ~= last.voice or last.index < first.index then
    return self:fail(t.origin, "the note '%s' does not follow '%s' in the same voice", last.id, first.id)
  end
  first.syllables = first.syllables or {}
  if first.syllables[stanza] then
    return self:fail(t.origin, "the note '%s' already has a syllable in stanza %d", first.id, stanza)
  end
  local syllable = { note = first, last = last, stanza = stanza, text = t.text, origin = t.origin }
  first.syllables[stanza] = syllable
  self.syllables[#self.syllables + 1] = syllable
  self.stanzas = math.max(self.stanzas, stanza)
  return syllable
end

-- A text of the lyrics under a bar, such as a dagger or a star. The bar takes its
-- place from the notes, and the text follows it.
function Score:add_bar_syllable(t)
  if t.note then return self:fail(t.origin, "the syllable has both note= and bar=; it can point to only one of them") end
  if t.last then return self:fail(t.origin, "last= is for a syllable with note=; a text under a bar has no notes") end
  local bar = self:find(t.bar, "bar", t.origin)
  local stanza = bar and self:stanza_number(t)
  if not stanza then return end
  bar.syllables = bar.syllables or {}
  if bar.syllables[stanza] then
    return self:fail(t.origin, "the bar '%s' already has a text in stanza %d; write both as one text", bar.id, stanza)
  end
  if t.text and t.text.divided then
    return self:fail(t.origin, "the sign '%s' is inside a word in the text under the bar '%s'; it can only stand after the end of a word",
      t.text.divided, bar.id)
  end
  local syllable = { bar = bar, stanza = stanza, text = t.text, origin = t.origin }
  bar.syllables[stanza] = syllable
  self.syllables[#self.syllables + 1] = syllable
  return syllable
end

-- Does a note, or one of a chord, begin with this event? Rests and notes that only go on
-- from a tie do not.
function M.begins(event)
  if event.kind ~= "note" then return false end
  for i in ipairs(event.pitches) do -- none for a rest
    if not (event.held and event.held[i]) then return true end
  end
  return false
end

-- The bar type that the second argument of \syl names, or nil if it has notes.
function M.bar_type(text)
  local name = text:match("^%s*(.-)%s*$")
  return bars.exists(text) and text or bars.exists(name) and name or nil
end

-- \syl: the notes, or the bar, and their first-stanza syllable, with automatic
-- identifiers. Only a bar may get one from the user, for the texts of other stanzas.
function Score:add_shorthand(t)
  local bar_type = M.bar_type(t.notes)
  local ag_name = t.accent_group or t["accent-group"]
  if ag_name == "" then ag_name = nil end
  if bar_type then
    if t.role then return self:fail(t.origin, "role= is for notes, not for the bar '%s'", bar_type) end
    if t["function"] then return self:fail(t.origin, "function= is for notes, not for the bar '%s'", bar_type) end
    if ag_name then return self:fail(t.origin, "accent-group= is for notes, not for the bar '%s'", bar_type) end
    if t.beam then return self:fail(t.origin, "beam= is for notes, not for the bar '%s'", bar_type) end
    if t.tie then return self:fail(t.origin, "tie= is for notes, not for the bar '%s'", bar_type) end
    local bar = self:add_bar { type = bar_type, id = t.id, voice = t.voice, origin = t.origin }
    return bar and self:add_syllable { bar = bar.id, stanza = 1, text = t.text, origin = t.origin }
  end
  if t.id then
    return self:fail(t.origin, "id= in \\syl names a bar, and '%s' is not a bar type; to name a note, use \\utqnote", t.notes)
  end
  local parsed, message = pitch.parse_list(t.notes)
  if not parsed then return self:fail(t.origin, "%s, and '%s' is not a bar type", message, t.notes) end
  local syl_tie
  if t.tie ~= nil and t.tie ~= "" then
    local trimmed = tostring(t.tie):match("^%s*(.-)%s*$")
    if not tie_values[trimmed] then
      return self:fail(t.origin, "invalid tie='%s'; expected false, true, above, or below", tostring(t.tie))
    end
    if self.mode ~= "measured" and not accompanies(self, t.voice and self.ids[t.voice] or self.current_voice) then
      return self:fail(t.origin, "tie=%s can only be used when mode=measured", trimmed)
    end
    if #parsed > 1 and trimmed ~= "false" then
      local has_tilde = false
      for _, item in ipairs(parsed) do if item.tie or item.tied then has_tilde = true end end
      if not has_tilde then
        return self:fail(t.origin, "tie=%s on \\syl applies to a single note; mark individual notes with '~' or use \\utqnote[tie=...]", trimmed)
      end
    end
    syl_tie = trimmed
  end
  local first, last
  local groups = {}
  for _, item in ipairs(parsed) do
    if item.group and not groups[item.group] then groups[item.group] = self:add_neume() end
    local item_tie = syl_tie
    if #parsed > 1 and syl_tie and syl_tie ~= "false" and not (item.tie or item.tied) then item_tie = nil end
    local note = self:append_note(item, {
      voice = t.voice, role = t.role, ["function"] = t["function"], accent_group = ag_name,
      beam = t.beam, tie = item_tie, shape = item.shape, group = groups[item.group], origin = t.origin,
    })
    if not note then return end
    first, last = first or note, note
  end
  return self:add_syllable { note = first.id, last = last.id, stanza = 1, text = t.text, origin = t.origin }
end

function Score:add_bar(t)
  local known, message = bars.check(t.type)
  if not known then return self:fail(t.origin, "%s", message) end
  if t.span and not spans[t.span] then return self:fail(t.origin, "unknown bar span '%s'", t.span) end
  local voice = self:voice_for(t.voice, t.origin)
  if not voice then return end
  local span = t.span or organ.default_span(voice.staff, t.type)
  local bar = self:register({ voice = voice, type = t.type, span = span, marks = {}, origin = t.origin }, "bar", t.id)
  if bar then
    voice.events[#voice.events + 1] = bar
    bar.index = #voice.events
    voice.latest = bar
  end
  return bar
end

-- Explicit slur, in measured music or on an organ: \utqslur[from=<id>, to=<id>, side=auto|above|below].
function Score:add_slur(t)
  local organ_staff = false
  for _, staff in ipairs(self.staves) do organ_staff = organ_staff or staff.group == "organ" end
  if self.mode ~= "measured" and not organ_staff then
    return self:fail(t.origin, "\\utqslur can only be used when mode=measured")
  end
  if not t.from then
    return self:fail(t.origin, "the slur needs from=, with the identifier of its first note")
  end
  if not t.to then
    return self:fail(t.origin, "the slur needs to=, with the identifier of its last note")
  end
  local side = t.side or "auto"
  if not slur_sides[side] then
    return self:fail(t.origin, "unknown slur side '%s'; expected auto, above, or below", side)
  end
  local voice
  if t.voice then
    voice = self:find(t.voice, "voice", t.origin)
    if not voice then return end
  end
  local item = self:register({
    voice = voice, from_id = t.from, to_id = t.to, side = side, origin = t.origin,
  }, "slur", t.id)
  if item then self.slurs[#self.slurs + 1] = item end
  return item
end

function Score:add_mark(t)
  if not t.bar then
    return self:fail(t.origin, "the mark needs bar=, with the identifier of its bar")
  end
  local bar = self:find(t.bar, "bar", t.origin)
  if not bar then return end
  local side = t.side or "above"
  if side:match("^lyrics") then
    return self:fail(t.origin, "a mark is above or below the staff, not at '%s'; a text of the lyrics is written as \\syl{...}{%s} or \\utqsyllable[bar=...]{...}",
      side, bar.type)
  end
  if not sides[side] then return self:fail(t.origin, "unknown side '%s'", side) end
  if t.text and t.text.sign then
    local text = t.text.source == t.text.sign and t.text.sign or "..."
    return self:fail(t.origin, "the sign '%s' cannot be in a mark: it belongs to the lyrics, below the staff; write \\syl{%s}{%s} or \\utqsyllable[bar=...]{%s}",
      t.text.sign, text, bar.type, text)
  end
  local align = t.align or "center"
  local aligned, message = bars.check_align(bar.type, align)
  if not aligned then return self:fail(t.origin, "%s", message) end
  local place = t.place or "auto"
  local height = tonumber(place:match("^pitch%((%-?[%d.]+)%)$"))
  if not height and place ~= "auto" and place ~= "bar-tip"
    and place ~= "staff-top" and place ~= "staff-bottom" then
    return self:fail(t.origin, "unknown place '%s'", place)
  end
  local affinity = t.affinity or "end"
  if not affinities[affinity] then return self:fail(t.origin, "unknown affinity '%s'", affinity) end
  local mark = self:register({
    bar = bar, side = side, place = place, height = height,
    align = align, affinity = affinity, text = t.text, origin = t.origin,
  }, "mark", t.id)
  if mark then
    bar.marks[#bar.marks + 1] = mark
    self.marks[#self.marks + 1] = mark
  end
  return mark
end

-- The notes of a neume are sung on the same syllable, in every stanza.
function Score:check_neumes()
  for _, voice in ipairs(self.voices) do
    local sung = {} -- per stanza: the syllable of the note before
    local previous
    for _, event in ipairs(voice.events) do
      if event.kind == "note" then
        local inside = event.neume and previous == event.neume and event.neume
        for stanza = 1, self.stanzas do
          local before, starts = sung[stanza], event.syllables and event.syllables[stanza]
          local now = starts or before
          if now and event.index > now.last.index then now = nil end
          if inside and now ~= before then
            self:fail(event.origin, starts
              and "the neume '%s' crosses a syllable: another one begins at its note '%s', in stanza %d"
              or "the neume '%s' crosses a syllable: its note '%s' comes after the last note of the syllable in stanza %d; see last=",
              inside.name, event.id, stanza)
            inside = nil -- one message for each note
          end
          sung[stanza] = now
        end
      end
      if event.kind == "note" or event.kind == "bar" then previous = event.neume end
    end
  end
end

-- The stanzas of the texts under bars, and the words before a dagger or a star:
-- such a sign ends the word before it, in its own stanza.
function Score:check_bar_syllables()
  local stanzas = self.stanzas -- those that are sung
  for _, syllable in ipairs(self.syllables) do
    if syllable.bar then
      -- the first line has a place even in a score without lyrics
      if syllable.stanza == 1 then self.stanzas = math.max(self.stanzas, 1) end
      if syllable.stanza > math.max(stanzas, 1) then
        self:fail(syllable.origin, "the text under the bar '%s' points to stanza %d, but the score has %d",
          syllable.bar.id, syllable.stanza, stanzas)
      end
    end
  end
  for _, voice in ipairs(self.voices) do
    local sung = {} -- per stanza: the last syllable with notes
    for _, event in ipairs(voice.events) do
      for stanza, syllable in pairs(event.syllables or {}) do
        local before, sign = sung[stanza], syllable.text and syllable.text.sign
        if event.kind == "note" then
          sung[stanza] = syllable
        elseif sign and before and before.text and before.text.continues then
          self:fail(syllable.origin, "the sign '%s' ends a word, but the syllable '%s-' before it in stanza %d ends with a hyphen",
            sign, before.text.source or "", stanza)
        elseif sign and before and before.last.index > event.index then
          self:fail(syllable.origin, "the sign '%s' ends a word, but the syllable '%s' before it in stanza %d goes on after the bar, to the note '%s'",
            sign, before.text and before.text.source or "", stanza, before.last.id)
        end
      end
    end
  end
end

-- An end without a start is normal: the repeat goes back to the end before it or
-- to the beginning. The other unbalanced repeats are engraved, with a warning.
function Score:check_repeats()
  local function warn(bar, message)
    if bar.source then return end -- a copy on a staff of the organ
    self.warnings[#self.warnings + 1] = { origin = bar.origin, message = message:format(bar.id) }
  end
  for _, voice in ipairs(self.voices) do
    local open -- the bar of the last start, without its end
    local empty = true -- no notes or rests since the last repeat bar
    for _, event in ipairs(voice.events) do
      if event.kind == "note" then
        empty = false
      elseif event.kind == "bar" then
        local repeats = bars.repeats(event.type)
        if repeats and repeats ~= "start" then
          if empty then warn(event, "the bar '%s' ends a repeat without any notes") end
          open = nil
        end
        if repeats and repeats ~= "end" then
          if open then warn(open, "the repeat that starts at the bar '%s' has no end before the next one starts") end
          open = event
        end
        empty = empty or repeats ~= nil
      end
    end
    if open then warn(open, "the repeat that starts at the bar '%s' has no end") end
  end
end

-- A line has notes, so a break needs some on both sides.
function Score:check_breaks()
  for _, voice in ipairs(self.voices) do
    local waiting, sounds = {}, false
    local function warn(where)
      for _, item in ipairs(waiting) do
        self.warnings[#self.warnings + 1] = { origin = item.origin,
          message = ("the line break '%s' has no effect: there is no note %s it"):format(item.id, where) }
      end
      waiting = {}
    end
    for _, event in ipairs(voice.events) do
      if event.kind == "break" then
        waiting[#waiting + 1] = event
        if not sounds then warn("before") end
      elseif event.kind == "note" then
        sounds, waiting = true, {}
      end
    end
    warn("after")
  end
end

-- The sign of a flexa or a mediatio stands under a bar after it.
function Score:check_cadences()
  for _, voice in ipairs(self.voices) do
    local open -- the last note, if it belongs to such a cadence
    local function warn()
      self.warnings[#self.warnings + 1] = { origin = open.origin,
        message = ("the %s that ends at the note '%s' is not followed by a bar; write one with its sign, as in \\syl{%s}{%s}")
          :format(open.part, open.id, open.part == "flexa" and "†" or "*", open.part == "flexa" and "minima" or "minor") }
    end
    for _, event in ipairs(voice.events) do
      if event.kind == "bar" then
        open = nil
      elseif event.kind == "note" then
        if open and event.part ~= open.part then warn() end
        open = (event.part == "flexa" or event.part == "mediatio") and event or nil
      end
    end
    if open then warn() end
  end
end

-- An accented group must cover at least two notes.
function Score:check_accent_groups()
  for _, group in ipairs(self.accent_groups) do
    if not group.invalid and group.count == 1 then
      self:fail(group.first.origin,
        "the accent-group '%s' has only one note ('%s'); an accent-group needs at least two notes (use function=accent for a single note)",
        group.name, group.first.id)
    end
  end
end

-- A final meter declaration in a shorter part governs the remaining
-- part of that staff. Keep the declaration in its original event stream.
local function final_meters(score)
  local changes, pairs_by_staff = {}, {}
  if #score.staves ~= 2 or #score.voices ~= 4 then return changes end
  for _, voice in ipairs(score.voices) do
    local pair = pairs_by_staff[voice.staff] or {}
    pairs_by_staff[voice.staff] = pair
    pair[#pair + 1] = voice
  end
  for _, pair in pairs(pairs_by_staff) do
    if #pair ~= 2 then return {} end
    local short, long = pair[1], pair[2]
    if long.length < short.length then short, long = long, short end
    if short.length < long.length then
      for i = #short.events, 1, -1 do
        local event = short.events[i]
        if event.kind == "note" then break end
        if event.kind == "meter" then
          changes[long] = event
          break
        end
      end
    end
  end
  return changes
end

-- Insert automatic single barlines when a meter is active in mode=measured,
-- and warn on overflowing measures or mid-measure explicit visible bars. A chant
-- division inside a measure does not count: it gets inside=true, and so does the bar that
-- an organ has there. An invisible bar of the organ that starts a new measure, like the bar
-- of the voice above it, gets restarts=true, and so does the first note of the organ after
-- a mensurstrich of the voice that does so. formation: that of an organ, if there is one.
function Score:auto_bars(formation)
  local changes = final_meters(self)
  local zero = fraction.new(0)
  local counted = formation and organ.counted(formation) or {}
  local restarts = formation and organ.restarts(formation) or {}
  for _, voice in ipairs(self.voices) do
    local events = voice.events
    local active_meter = voice.staff.meter
    local partial = voice.staff.partial
    local measure_len = active_meter and (partial and partial.duration or active_meter.duration) or nil
    local pos = zero
    local at_boundary = false
    local new_events = {}
    local divisions = {} -- those inside the measure, since the last note

    local function has_later_note(from_idx)
      for j = from_idx + 1, #events do
        if events[j].kind == "note" then return true end
      end
      return false
    end

    local function apply_meter(event)
      if meter.equal(event.meter, active_meter) then return end
      if active_meter and pos > zero and not at_boundary and event.voice == voice then
        self.warnings[#self.warnings + 1] = {
          origin = event.origin,
          message = ("meter change '%s' falls mid-measure at %s of %s"):format(event.id, tostring(pos), tostring(measure_len)),
        }
      end
      active_meter = event.meter
      if not at_boundary then
        measure_len = active_meter.duration
        pos = zero
        for _, division in ipairs(divisions) do division.inside = nil end -- the measure ends there
      end
    end

    local inherited = changes[voice]
    local above = restarts[voice]
    local started -- at this time a measure starts without a bar of this voice
    for i, event in ipairs(events) do
      if above and above[tostring(event.time)] and active_meter and pos > zero and not at_boundary then
        started, pos, measure_len, divisions = event.time, zero, active_meter.duration, {}
      end
      if inherited and inherited.time <= event.time then
        apply_meter(inherited)
        inherited = nil
      end
      if event.kind == "meter" then
        apply_meter(event)
        new_events[#new_events + 1] = event
      elseif event.kind == "bar" then
        if active_meter and bars.is_visible(event.type) then
          local counts = counted[event]
          if counts == nil then counts = bars.is_metrical(event.type) end
          if at_boundary then
            at_boundary = false
            pos = zero
            measure_len = active_meter.duration
          elseif pos == zero then
            -- bar at measure start (e.g. repeat-start or consecutive bars)
          elseif not counts then
            event.inside = true
            divisions[#divisions + 1] = event
          elseif has_later_note(i) then
            if not event.source then -- the bar it comes from has the warning
              self.warnings[#self.warnings + 1] = {
                origin = event.origin,
                message = ("bar '%s' falls mid-measure at %s of %s"):format(event.id, tostring(pos), tostring(measure_len)),
              }
            end
            pos = zero
            measure_len = active_meter.duration
          else
            -- incomplete final measure before closing bar at the end of the score
            pos = zero
            measure_len = active_meter.duration
          end
        end
        if active_meter and counted[event] and not bars.is_visible(event.type) and pos > zero and not at_boundary then
          -- an invisible bar of the organ under one of the voice, which has the warning
          event.restarts = true
          pos = zero
          measure_len = active_meter.duration
        end
        new_events[#new_events + 1] = event
      elseif event.kind == "note" then
        divisions = {}
        if started then
          event.restarts = started == event.time or nil
          started = nil
        end
        if active_meter then
          if at_boundary then
            local bar = self:register({
              voice = voice, type = "single", span = "voice", marks = {},
              auto = true, origin = event.origin, time = event.time,
            }, "bar")
            if bar then new_events[#new_events + 1] = bar end
            at_boundary = false
            pos = zero
            measure_len = active_meter.duration
          end
          local next_pos = pos + event.duration
          if next_pos > measure_len then
            self.warnings[#self.warnings + 1] = {
              origin = event.origin,
              message = ("%s '%s' (duration %s) overflows the %s measure at %s"):format(
                event.rest and "rest" or "note", event.id, tostring(event.duration),
                tostring(measure_len), tostring(pos)),
            }
            pos = measure_len
            at_boundary = true
          elseif next_pos == measure_len then
            pos = measure_len
            at_boundary = true
          else
            pos = next_pos
          end
        end
        new_events[#new_events + 1] = event
      else
        new_events[#new_events + 1] = event
      end
    end

    for idx, event in ipairs(new_events) do event.index = idx end
    voice.events = new_events
  end
end

-- The notes that a tie joins: a list of { from, to }, the numbers of a note in the first
-- chord and in the second, from the lowest. Only notes of one exact pitch (step and
-- alteration). With event.tied, those notes and no other: then also the name of the
-- first one that the second chord lacks, if any.
local function tied_notes(event, target)
  local list, lost = {}, nil
  for i, p in ipairs(event.pitches) do
    if not event.tied or event.tied[i] then
      local found
      for j, q in ipairs(target.pitches) do
        if p.step == q.step and p.alter == q.alter then found = j end
      end
      if found then list[#list + 1] = { from = i, to = found } elseif event.tied then lost = lost or event.tied[i] end
    end
  end
  return list, lost
end

-- Validate ties: each tied note or chord must connect to the immediately following sounding
-- one of the same voice. held: in the second one, { [number of a note] = true } for those
-- that are tied. whole: the tie joins every note of both.
function Score:check_ties()
  self.ties = {}
  for _, voice in ipairs(self.voices) do
    local events = voice.events
    for i, event in ipairs(events) do
      if event.kind == "note" and event.tie then
        local target
        for j = i + 1, #events do
          if events[j].kind == "note" then
            target = events[j]
            break
          end
        end
        if not target then
          self:fail(event.origin, "the tie on note '%s' has no following note", event.id)
        elseif target.rest then
          self:fail(event.origin, "the tie on note '%s' cannot connect to the rest '%s'", event.id, target.id)
        elseif target.role == "recite" then
          self:fail(event.origin, "the tie on note '%s' cannot connect to the reciting note '%s'", event.id, target.id)
        else
          local notes, lost = tied_notes(event, target)
          if lost then
            self:fail(event.origin, "the tie on %s in the chord '%s' finds no %s in '%s'; a tie joins a note to the same one in the next note or chord",
              lost, event.id, lost, target.id)
          elseif #notes == 0 and #event.pitches == 1 and #target.pitches == 1 then
            self:fail(event.origin, "the tie from note '%s' to '%s' connects notes of different pitches", event.id, target.id)
          elseif #notes == 0 then
            self:fail(event.origin, "the tie from '%s' to '%s' finds no note that both have", event.id, target.id)
          else
            event.tie_to = target
            target.tie_from, target.held = event, {}
            for _, pair in ipairs(notes) do target.held[pair.to] = true end
            self.ties[#self.ties + 1] = { from = event, to = target, side = event.tie, voice = voice, notes = notes,
              whole = #notes == #event.pitches and #notes == #target.pitches }
          end
        end
      end
    end
  end
end

-- Validate explicit measured slurs (both \utqslur and shorthand '(' / ')').
function Score:check_slurs()
  for _, voice in ipairs(self.voices) do
    if voice.open_slur then
      self:fail(voice.open_slur.origin, "unclosed slur '(' opened at note '%s'", voice.open_slur.note.id)
    end
  end
  for _, s in ipairs(self.slurs) do
    local from = s.from or self:find(s.from_id, "note", s.origin)
    local to = s.to or self:find(s.to_id, "note", s.origin)
    if from and to then
      if from.rest then
        self:fail(s.origin, "a slur cannot start on the rest '%s'", from.id)
      elseif to.rest then
        self:fail(s.origin, "a slur cannot end on the rest '%s'", to.id)
      elseif from.role == "recite" then
        self:fail(s.origin, "a slur cannot start on the reciting note '%s'", from.id)
      elseif to.role == "recite" then
        self:fail(s.origin, "a slur cannot end on the reciting note '%s'", to.id)
      elseif from.voice ~= to.voice then
        self:fail(s.origin, "the slur from '%s' to '%s' crosses voices ('%s' and '%s')",
          from.id, to.id, from.voice.id, to.voice.id)
      elseif s.voice and from.voice ~= s.voice then
        self:fail(s.origin, "the note '%s' belongs to voice '%s', not to '%s'",
          from.id, from.voice.id, s.voice.id)
      elseif to.index <= from.index then
        self:fail(s.origin, "the end note '%s' of the slur must follow its start note '%s'", to.id, from.id)
      elseif self.mode ~= "measured" and not accompanies(self, from.voice) then
        self:fail(s.origin, "with mode=free, \\utqslur is only for the notes of an organ, and '%s' belongs to the voice '%s'", from.id, from.voice.id)
      else
        s.from, s.to, s.voice = from, to, from.voice
      end
    end
  end
end

-- Final checks, once every element is known.
function Score:finish()
  if self.open_tuplet then self:fail(self.open_tuplet.origin, "unclosed tuplet") end
  self:check_symbols()
  local count = 0
  for _, neume in ipairs(self.neumes) do
    if not neume.name then
      repeat
        count = count + 1
        neume.name = "auto-" .. count
      until not self.neumes["=" .. neume.name]
    end
  end
  -- such a key, meter or partial would be lost: another staff was declared for the music
  local sung = {}
  for _, voice in ipairs(self.voices) do sung[voice.staff] = true end
  for _, staff in ipairs(self.staves) do
    if staff.key ~= 0 and not sung[staff] then
      self:fail(staff.origin, "the staff '%s' has a key signature, but no voice uses it; give the key to the staff of the music", staff.id)
    end
    if staff.meter and not sung[staff] then
      self:fail(staff.origin, "the staff '%s' has a meter, but no voice uses it; give the meter to the staff of the music", staff.id)
    end
    if staff.partial then
      if not staff.meter then
        self:fail(staff.partial.origin, "\\partial requires an active meter")
      elseif staff.partial.duration >= staff.meter.duration then
        self:fail(staff.partial.origin, "\\partial duration (%s) must be shorter than one full measure (%s)",
          tostring(staff.partial.duration), tostring(staff.meter.duration))
      end
    end
  end
  if self.mode == "measured" then
    -- Automatic bars inherit the time of their following note.
    for _, voice in ipairs(self.voices) do
      local time = fraction.new(0)
      for _, event in ipairs(voice.events) do
        event.time = time
        if event.kind == "note" then time = time + event.duration end
      end
      voice.length = time
    end
    local formation = #self.errors == 0 and organ.formation(self)
    if formation then organ.add_bars(self, formation) end
    if #self.errors == 0 then self:auto_bars(formation) end
    if formation then
      organ.join_measures(formation)
      if #self.errors == 0 then organ.align(self, formation) end
    end
  end
  -- Free chant has no time of its own. Above an organ, its notes are counted instead.
  local accompanied = self.mode == "free" and #self.errors == 0 and organ.formation(self)
  if accompanied then
    organ.count(self, accompanied)
    if #self.errors == 0 then
      organ.check_divisions(self, accompanied)
      organ.add_bars(self, accompanied)
      organ.align(self, accompanied)
    end
  end
  self:check_ties()
  self:check_slurs()
  self:check_neumes()
  self:check_accent_groups()
  self:check_repeats()
  self:check_breaks()
  self:check_cadences()
  self:check_bar_syllables()
  if self.mode == "measured" then
    self.timeline = timeline.build(self.voices)
    self:check_common_bars()
    self:check_common_symbols()
  elseif accompanied and #self.errors == 0 then
    self.timeline = timeline.build(self.voices)
    self:check_common_bars()
    self:check_common_symbols()
  end
  return #self.errors == 0
end

-- A metrical bar must fall between events in every voice that is still sounding.
function Score:check_common_bars()
  if #self.voices < 2 then return end
  -- Keep the original diagnostic order (owner, bar, other voice), even
  -- when an earlier bar occurs in a later voice.
  local at_bar = {}
  for _, column in ipairs(self.timeline) do
    for _, cell in ipairs(column.voices) do
      for _, event in ipairs(cell.events) do
        if event.kind == "bar" and bars.is_metrical(event.type) then at_bar[event] = column end
      end
    end
  end
  for _, owner in ipairs(self.voices) do
    for _, bar in ipairs(owner.events) do
      local column = at_bar[bar]
      if column then
        for _, cell in ipairs(column.voices) do
          if cell.held then
            self:fail(bar.origin, "the bar '%s' cuts the %s '%s' of the voice '%s'%s",
              bar.id, self.mode == "free" and cell.held.rest and "rest" or "note", cell.held.id, cell.voice.id,
              self.mode == "free" and "; correct the numbers of chant notes before it, or " .. organ.division_advice { cell.held } or "")
          end
        end
      end
    end
  end
end

-- A plain description, for tests and diagnostics.
function Score:describe()
  local out = { mode = self.mode, staves = {}, voices = {} }
  for i, staff in ipairs(self.staves) do
    out.staves[i] = {
      id = staff.id, group = staff.group, clef = staff.clef, key = staff.key ~= 0 and staff.key or nil,
      meter = staff.meter and staff.meter.text or nil,
      partial = staff.partial and tostring(staff.partial.duration) or nil,
    }
  end
  for i, voice in ipairs(self.voices) do
    local events = {}
    for j, event in ipairs(voice.events) do
      local item = { id = event.id, kind = event.kind, time = event.time and tostring(event.time) }
      if event.kind == "note" then
        item.role, item.rest, item.shape = event.role, event.rest, event.shape
        item.part, item["function"] = event.part, event["function"]
        item.accent_group = event.accent_group and event.accent_group.name
        item.neume = event.neume and event.neume.name
        if event.tuplet then
          item.tuplet, item.tuplet_first = event.tuplet.ratio, event.tuplet.first.id
        end
        item.beam = event.beam
        item.tie = event.tie
        item.tie_to = event.tie_to and event.tie_to.id or nil
        item.tie_from = event.tie_from and event.tie_from.id or nil
        item.duration = event.duration and tostring(event.duration)
        if event.covers then -- an organ under free chant
          item.covers, item.at = event.covers, event.begins.id
          item.head = not event.rest and (event.white and "white" or "black") or nil
        end
        local symbol = event.symbol
        if symbol then
          item.symbol = { text = symbol.text, root = symbol.root, quality = symbol.quality, bass = symbol.bass, none = symbol.none, origin = symbol.by }
        end
        item.steps, item.alter = {}, {}
        for k, p in ipairs(event.pitches) do item.steps[k], item.alter[k] = p.step, p.alter end
        for stanza, syllable in pairs(event.syllables or {}) do
          item["stanza" .. stanza] = { last = syllable.last.id, text = syllable.text.source }
        end
      elseif event.kind == "bar" then
        item.type, item.span, item.auto = event.type, event.span, event.auto
        item.source = event.source and event.source.id
        for stanza, syllable in pairs(event.syllables or {}) do
          item["stanza" .. stanza] = { text = syllable.text.source }
        end
      elseif event.kind == "break" then
        item.justify = not event.ragged
      elseif event.kind == "meter" then
        item.meter = event.meter.text
      else
        item.clef, item.key = event.clef, event.key
      end
      events[j] = item
    end
    out.voices[i] = { id = voice.id, staff = voice.staff.id, events = events }
  end
  if self.timeline and #self.voices > 1 then out.timeline = timeline.describe(self.timeline) end
  if #self.ties > 0 then
    out.ties = {}
    for i, t in ipairs(self.ties) do
      out.ties[i] = { from = t.from.id, to = t.to.id, side = t.side, voice = t.voice.id }
      if not t.whole then
        out.ties[i].notes = {}
        for k, pair in ipairs(t.notes) do out.ties[i].notes[k] = { from = pair.from, to = pair.to } end
      end
    end
  end
  if #self.slurs > 0 then
    out.slurs = {}
    for i, s in ipairs(self.slurs) do
      if s.from and s.to then
        out.slurs[#out.slurs + 1] = {
          id = s.id, from = s.from.id, to = s.to.id, side = s.side, voice = s.voice.id,
        }
      end
    end
  end
  return out
end

return M
