-- utqueant/transcribe.lua: from the syntax of a GABC file to the elements of a score.
-- Part of uTqueanT. Copyright (C) 2026 Laercio de Sousa.
-- SPDX-License-Identifier: GPL-3.0-or-later

--
-- gabc.lua says what the source says; this module says what it means in modern
-- notation. The preprocessor and the direct inclusion both start from its result, so
-- that they cannot differ. No TeX calls here.
--
-- M.read(score, options) takes the score of gabc.read and returns
--
--   elements     list, see below
--   headers      list of { name, value } with their places. Those that Gregorio gives to
--                TeX are left out if they have TeX code. All others are literal, like the
--                texts below: one line each, and a \ in them is only a character
--   diagnostics  those of the reader and of this module, in the order of the file. The
--                codes of this module are in M.codes
--
-- options.breaks: "respect" (the default) or "auto", which leaves out the line breaks
-- of the source.
-- options.hollow_notes: "ignore" (the default) or "additional", which turns a hollow
-- punctum ('r') into an additional note (function="additional").
--
-- The elements are the linked ones of the specification (section 2.2), in an order in
-- which each comes after those it points to. Their fields are the keys of the LaTeX
-- commands and the argument, by `kind`:
--
--   staff { id, clef, key }     key is a number, 0 without a signature
--   voice { id, staff }
--   note { id, pitch, neume, shape, function, accent_group }
--                               pitch as in "bes'"; shape is "quilisma" or nil;
--                               function is "accent", "additional" or nil;
--                               accent_group is "a1", "a2", ... or nil
--   bar { id, type }
--   key { id, key }             a new signature
--   break { id, justify }       justify is false for a line that is not stretched
--   syllable { note, last, stanza, text, continues }   or { bar, stanza, text }
--
-- Every element has the file, line and column of its origin. The identifiers depend
-- only on the source and the options.
--
-- A text is a list of runs, each with `text` and the styles italic, bold, smallcaps
-- and typewriter, true or nil. It is always literal: nothing in it is TeX code, it has
-- no control characters, and only single spaces, none at its ends. Who typesets it
--
--   * escapes every character that is special for TeX, which are \ { } $ & # ^ _ ~ %,
--     and those that the document may have made active, such as the " of babel;
--   * prints a run with `boxed` inside an \mbox, because uTqueanT would otherwise take
--     its characters for a manual centre, a hyphen or a sign that ends a word;
--   * can use the file, line and column that a run has if it comes from another place
--     than its syllable, as a versicle sign or "Ps." does;
--   * puts one pair of brackets around the runs with `centre`, which are consecutive.
--     They are the forced centre, and all other brackets are boxed;
--   * writes \utqsign{sign} for a run with `sign`;
--   * writes raw "~" for a run with `elision` (an elision undertie in a sung syllable);
--   * adds a "-" at the end if the syllable `continues`.

local gabc = require("utqueant.gabc")

local M = {}

-- With "info", nothing that is sung is lost: the source chooses between forms that
-- modern notation does not tell apart, or helps the layout of square notation.
M.codes = {
  ["above-ignored"] = { "warning", "a text above the staff" },
  ["accidental-redundant"] = { "info", "an accidental that repeats what is already valid" },
  ["accidental-unused"] = { "warning", "an accidental that no note takes" },
  ["attribute-ignored"] = { "warning", "braces, slurs, choral signs and other attributes" },
  ["bar-before-break"] = { "info", "a bar after a line break, which ends the line before it" },
  ["bar-form-ignored"] = { "warning", "a bar that is higher or in parentheses" },
  ["break-ignored"] = { "info", "a line break without notes on both sides" },
  ["brackets-ignored"] = { "warning", "brackets around notes" },
  ["centre-ignored"] = { "warning", "a forced centre that cannot be used" },
  ["clef-unused"] = { "info", "a clef with which no note is read" },
  ["custos-ignored"] = { "info", "a custos, or its absence, at a chosen place" },
  ["elision-ignored"] = { "warning", "a letter or a tie of an elision" },
  ["layout-ignored"] = { "info", "a hint for the layout of square notation" },
  ["liquescence-ignored"] = { "warning", "a liquescent note" },
  ["no-clef"] = { "warning", "notes before the first clef" },
  ["no-music"] = { "error", "a score without notes, bars and texts, which the engine cannot engrave" },
  ["note-sign-ignored"] = { "warning", "an episema, a mora or another sign on a note or bar" },
  ["parentheses-ignored"] = { "warning", "an accidental in parentheses" },
  ["second-clef"] = { "warning", "a second clef in the same place" },
  ["shape-ignored"] = { "warning", "a special note, such as an oriscus or a stropha" },
  ["shape-simplified"] = { "info", "a virga or another shape of an ordinary note" },
  ["sign-in-text"] = { "warning", "a dagger or a star inside the text of a note" },
  ["sign-in-word"] = { "warning", "a dagger or a star between two syllables of a word" },
  ["style-ignored"] = { "warning", "a style of the text" },
  ["text-before-break"] = { "warning", "a text without notes after a line break, which stays on the line before it" },
  ["translation-ignored"] = { "warning", "a translation" },
  ["unknown-special"] = { "warning", "a special character that is not in the table" },
}

local Reader = {}
Reader.__index = Reader

function Reader:report(code, element, message, ...)
  self.diagnostics[#self.diagnostics + 1] = {
    severity = M.codes[code][1], code = code, message = message:format(...),
    file = element.file, line = element.line, column = element.column,
  }
end

---------------------------------------------------------------------------
-- Texts
--
-- While it is being put together, a text is a list of characters: { text = one
-- character, sign, centre, boxed, italic, bold, smallcaps, typewriter }. at: the segment it
-- comes from, for the diagnostics.

-- The codes that GregorioTeX knows without a definition of the user. The antiphon sign
-- has no character of its own.
local specials = {
  ae = "æ", oe = "œ", ["'ae"] = "ǽ", ["'oe"] = "œ\u{301}", ["'æ"] = "ǽ", ["'œ"] = "œ\u{301}",
  ["V/"] = "℣", ["R/"] = "℟", ["*"] = "*", ["+"] = "†",
  ["\\"] = "\\", ["&"] = "&", ["#"] = "#", ["_"] = "_", ["%"] = "%", ["~"] = "~",
}
local other_ties = { ot = true, dt = true }
-- the signs written with letters, at the beginning of a text; A/. stays as it is
local written = { V = "℣", R = "℟" }

local styles = { i = "italic", b = "bold", sc = "smallcaps", tt = "typewriter" }
local style_names = { ul = "underlined text", c = "text in colour" }
local run_fields = { "from", "sign", "elision", "centre", "boxed", "italic", "bold", "smallcaps", "typewriter" }

-- †, * and the like, which can only be under a bar
local function is_sign(char) return char and not char.boxed and (char.text == "†" or char.text == "*") end
local function is_space(char) return char.text == " " end

local function is_letter(char)
  if not char or char.boxed or char.sign then return false end
  local code = utf8.codepoint(char.text)
  return char.text:find("^%a$") ~= nil
    or code >= 0xC0 and code ~= 0xD7 and code ~= 0xF7 and not (code >= 0x2000 and code < 0x2C00) and not (code >= 0x3000 and code < 0x3040)
end

local function is_punctuation(char) return not (is_letter(char) or char.sign or char.text:find("^%d$")) end

function Reader:add_characters(list, text, segment)
  for _, code in utf8.codes((text:gsub("%s", " "):gsub("%c", ""))) do
    local char = { text = utf8.char(code), at = segment, centre = self.centre }
    for _, style in pairs(styles) do char[style] = self.styles[style] end
    list[#list + 1] = char
  end
end

-- The characters of a syllable. The styles can go on in the next ones.
function Reader:read_text(segments)
  local list = {}
  local function read_tag(segment)
    local tag, open = segment.tag, segment.type == "open" or nil
    if tag == "center" then
      self.centre = open and segment
      if not open and (#list == 0 or not list[#list].centre) then
        self:report("centre-ignored", segment, "the forced centre is empty")
      end
    elseif styles[tag] then
      self.styles[styles[tag]] = open
    elseif open then -- the end needs no message of its own
      if tag == "e" then
        self:report("elision-ignored", segment, "the letters of an elision are printed as the others")
      elseif style_names[tag] then
        self:report("style-ignored", segment, "%s is printed as the rest", style_names[tag])
      else
        self:report("layout-ignored", segment, "'<%s>' has no effect on the line breaks", tag)
      end
    end
  end
  for _, segment in ipairs(segments) do
    local kind = segment.type
    if kind == "text" then
      self:add_characters(list, segment.text, segment)
    elseif kind == "special" then
      if segment.text == "A/" then
        self:add_characters(list, "A", segment)
        list[#list].text, list[#list].sign = "A/", "antiphon"
      elseif segment.text == "-" then
        self:report("layout-ignored", segment, "the hyphen without width is left out")
      elseif segment.text == "ut" then
        self:add_characters(list, "~", segment)
        list[#list].elision = true
      elseif other_ties[segment.text] then
        self:report("elision-ignored", segment, "the tie of an elision is not engraved; there is a space in its place")
        self:add_characters(list, " ", segment)
      elseif specials[segment.text] then
        self:add_characters(list, specials[segment.text], segment)
      else -- GregorioTeX prints it too
        self:report("unknown-special", segment, "there is no special character '%s'; it is printed as text", segment.text)
        self:add_characters(list, segment.text, segment)
      end
    elseif kind == "tie" then
      self:add_characters(list, "~", segment)
      list[#list].elision = true
    elseif kind == "open" or kind == "close" then
      read_tag(segment)
    elseif kind == "above" then
      if not segment.tex then self:report("above-ignored", segment, "the text above the staff is not engraved: '%s'", segment.text) end
    elseif kind == "translation" then
      self:report("translation-ignored", segment, "translations are not engraved")
      -- a style can begin or end inside it, for the text outside
      local open = {}
      for _, inner in ipairs(segment.content) do
        if inner.type == "open" then
          open[#open + 1] = inner
        elseif inner.type == "close" then
          local match
          for i, other in ipairs(open) do if other.tag == inner.tag then match = i end end
          if match then table.remove(open, match) else read_tag(inner) end
        end
      end
      for _, inner in ipairs(open) do read_tag(inner) end
    elseif kind == "translation-end" then
      self:report("translation-ignored", segment, "translations are not engraved; the place of one ends here")
    elseif kind == "clear" or kind == "protrusion" then
      self:report("layout-ignored", segment, "'%s' has no effect on the spacing", kind == "clear" and "<clear>" or "<pr>")
    elseif kind ~= "verbatim" then -- the reader has reported the TeX code
      error("unknown segment " .. tostring(kind))
    end
  end
  self.centre = nil
  return list
end

-- Without the spaces at both ends, and with single ones inside
local function trim(list)
  local out = {}
  for _, char in ipairs(list) do
    if not is_space(char) or out[1] and not is_space(out[#out]) then out[#out + 1] = char end
  end
  if out[1] and is_space(out[#out]) then out[#out] = nil end
  return out
end

local function slice(list, first, last) return trim(table.move(list, first, last, 1, {})) end

-- The signs at the beginning and at the end of the text of a note, and the rest of it.
-- With a word of only signs and punctuation, as in "(*) Et", the whole word goes.
local function split_signs(list, at_start, at_end)
  local first, last = 1, #list
  while at_start and first <= last do
    local stop, signs, plain = first, 0, true
    while stop <= last and not is_space(list[stop]) do
      if is_sign(list[stop]) then signs = signs + 1 end
      plain = plain and is_punctuation(list[stop])
      stop = stop + 1
    end
    if signs == 0 then break end
    if not plain then
      stop = first
      while is_sign(list[stop]) do stop = stop + 1 end
      if stop == first then break end
      first = stop
      break
    end
    first = stop + 1
  end
  local lead = slice(list, 1, math.min(first - 1, last))
  while at_end and last >= first do
    local start, signs, plain = last, 0, true
    while start >= first and not is_space(list[start]) do
      if is_sign(list[start]) then signs = signs + 1 end
      plain = plain and is_punctuation(list[start])
      start = start - 1
    end
    if signs == 0 then break end
    if not plain then
      while is_sign(list[last]) do last = last - 1 end
      break
    end
    last = start - 1
  end
  return lead, slice(list, first, last), slice(list, math.max(last, first - 1) + 1, #list)
end

local function has_sign(list)
  for _, char in ipairs(list) do
    if is_sign(char) then return true end
  end
  return false
end

-- The sign of the antiphon is written with letters where the engine reads it so
local function write_antiphon(list)
  local first, second = list[1], list[2]
  if first and first.sign and not first.centre and second and second.text == "." and not second.sign then
    first.sign = nil
  end
end

-- Makes one character of a sign written with letters at the beginning of a text
local function join_sign(list)
  local letter = list[1] and list[1].text
  if (written[letter] or letter == "A") and list[3] and list[2].text == "/" and list[3].text == "." and not (list[1].centre or list[2].centre) then
    list[1].text = written[letter] or "A/"
    table.remove(list, 2)
  end
  if list[1] and list[1].text == "A/" then list[1].sign = "antiphon" end
end

local function write_signs(list)
  join_sign(list)
  write_antiphon(list)
end

function Reader:drop_centre(list, reason)
  local reported = {}
  for _, char in ipairs(list) do
    if char.centre and not reported[char.centre] then
      reported[char.centre] = true
      self:report("centre-ignored", char.centre, "the forced centre is ignored: %s", reason)
    end
    char.centre = nil
  end
end

local function runs_of(list)
  local runs = {}
  for _, char in ipairs(list) do
    local last = runs[#runs]
    local same = last and not char.sign
    for _, field in ipairs(run_fields) do
      local value = char[field]
      if field == "centre" then value = value and true end
      same = same and last[field] == value
    end
    if same then
      last.text = last.text .. char.text
    else
      last = { text = char.text }
      for _, field in ipairs(run_fields) do last[field] = char[field] end
      last.centre = char.centre and true
      runs[#runs + 1] = last
    end
  end
  for _, run in ipairs(runs) do
    local from = run.from
    if from then run.from, run.file, run.line, run.column = nil, from.file, from.line, from.column end
  end
  return runs
end

local function copy(char)
  local out = {}
  for k, v in pairs(char) do out[k] = v end
  return out
end

-- A copy of the characters of a text that has only versicle, response and antiphon
-- signs, with their full stops, or nil. An antiphon sign is one character in it.
local function only_signs(list)
  local out, count = {}, 0
  for i, char in ipairs(list) do out[i] = copy(char) end
  join_sign(out)
  for i, char in ipairs(out) do
    if char.sign or char.text == "℣" or char.text == "℟" then
      count = count + 1
    elseif not (is_space(char) or char.text == "." and i > 1 and not is_space(out[i - 1]) and out[i - 1].text ~= ".") then
      return nil
    end
  end
  return count > 0 and out or nil
end

-- Standalone "Ps." without notes (A57): exact letters "Ps.", with any styles.
local function only_ps(list)
  if #list ~= 3 or list[1].text ~= "P" or list[2].text ~= "s" or list[3].text ~= "." then return nil end
  for i = 1, 3 do
    if list[i].sign or list[i].elision then return nil end
  end
  return { copy(list[1]), copy(list[2]), copy(list[3]) }
end

-- The text of a note. source: its syllable; continues: the word goes on.
function Reader:sung_text(list, source, continues)
  if source.forced_hyphen and continues and list[1] and list[#list].text == "-" then
    list = slice(list, 1, #list - 1) -- the engine draws it
  end
  write_signs(list)
  for i, char in ipairs(list) do
    if is_sign(char) then
      self:report("sign-in-text", char.at, "'%s' is inside the text of a note, and it is printed there as plain text", char.text)
      char.boxed = true
    elseif char.text == "[" or char.text == "]" or char.text == "-" and i == #list then
      char.boxed = true
    end
  end
  -- one centre, with something in it that the engine can find
  local centre, good
  for i = #list, 1, -1 do
    local char = list[i]
    centre = centre or char.centre
    if centre and char.centre == centre and not (char.boxed or char.sign or is_space(char)) then good = true end
  end
  if centre and not good then
    self:drop_centre(list, "it has no letter")
  elseif centre then
    local others = {}
    for _, char in ipairs(list) do
      if char.centre and char.centre ~= centre then others[#others + 1] = char end
    end
    self:drop_centre(others, "the text of the note has another one")
  end
  return runs_of(list)
end

-- The text under a bar. Its field `sign` says whether it has a dagger or a star, which
-- ends a word; `signs` has its characters if there are only versicle signs and the like;
-- `psalm` has its characters if it is standalone "Ps.".
function Reader:bar_text(list)
  self:drop_centre(list, "the text has no note of its own")
  local had_elision = false
  for _, char in ipairs(list) do
    if char.elision then
      had_elision = true
      self:report("elision-ignored", char.at, "the tie of an elision is not engraved; there is a space in its place")
      char.text, char.elision = " ", nil
    end
  end
  if had_elision then list = trim(list) end
  write_signs(list)
  local i = 1
  while i <= #list do
    local first = i
    while is_sign(list[i]) do i = i + 1 end
    if i > first then
      local before, after = list[first - 1], list[i]
      if is_letter(before) and is_letter(after) or before and before.text == "-" or after and after.text == "-" then
        self:report("sign-in-text", list[first].at, "'%s' is inside a word, and it is printed there as plain text", list[first].text)
        for k = first, i - 1 do list[k].boxed = true end
      end
    end
    i = i + 1
  end
  local runs = runs_of(list)
  runs.signs = not had_elision and only_signs(list) or nil
  runs.psalm = not had_elision and only_ps(list) or nil
  runs.sign = has_sign(list)
  return runs
end

---------------------------------------------------------------------------
-- Words

-- What the syllables of a word print. Each gets { source, loose, lead, sung, trail,
-- under, continues }: a text without notes and bars, the signs before its first note
-- and after its last one, the text of its notes and that of its first bar.
function Reader:read_word(syllables)
  local word, list = {}, {}
  for i, syllable in ipairs(syllables) do
    local entry = { source = syllable }
    for _, item in ipairs(syllable.notes) do
      entry.notes = entry.notes or item.type == "note"
      entry.bars = entry.bars or item.type == "bar"
    end
    word[i], list[i] = entry, trim(self:read_text(syllable.text))
  end
  -- letters without notes join those of the next notes in the word, or of the last ones
  -- in the word; but after a bar, or a line break that is respected, they are apart
  -- from those last ones, and so they are a text without notes
  local waiting, last = {}, nil
  local later, place = {}, nil -- what waits after such a bar or break, and the first syllable of it
  local following = self.notes -- the notes after the word: without any, the break has no effect
  for _, syllable in ipairs(syllables) do
    for _, item in ipairs(syllable.notes) do
      if item.type == "note" then following = following - 1 end
    end
  end
  local apart = false -- is there a bar or a line break after the last note?
  local function join(first, second) return trim(table.move(second, 1, #second, #first + 1, first)) end
  for i, entry in ipairs(word) do
    if entry.notes then
      if #waiting + #later > 0 then list[i], waiting, later = join(join(waiting, later), list[i]), {}, {} end
      last = i
    elseif #list[i] > 0 and not entry.bars and not has_sign(list[i]) then
      if last and apart then
        if #later == 0 then place = entry end
        later, list[i] = join(later, list[i]), {}
      else
        waiting, list[i] = join(waiting, list[i]), {}
        entry.waiting = true
      end
    end
    for _, item in ipairs(entry.source.notes) do
      if item.type == "note" then apart = false
      elseif item.type == "bar" then apart = true
      elseif item.type == "line-break" then apart = apart or self.breaks == "respect" and following > 0 end
    end
  end
  if #later > 0 then place.loose = later end
  if #waiting > 0 then
    if last then
      list[last] = join(list[last], waiting)
    else
      for _, entry in ipairs(word) do
        if entry.waiting then entry.loose = waiting break end
      end
    end
  end

  local first, final -- the syllables with letters and notes
  for i, entry in ipairs(word) do
    if entry.notes and #list[i] > 0 then first, final = first or i, i end
  end
  for i, entry in ipairs(word) do
    if entry.notes then
      entry.lead, entry.sung, entry.trail = split_signs(list[i], i == first, i == final)
    elseif #list[i] > 0 then
      entry[entry.bars and "under" or "loose"] = list[i]
    end
  end
  -- where the word goes on: up to the next letters, but not beyond a sign
  local open, sign
  for _, entry in ipairs(word) do
    for _, name in ipairs { "loose", "lead", "under" } do
      if entry[name] and #entry[name] > 0 then
        entry[name] = self:bar_text(entry[name])
        if entry[name].sign then sign = sign or entry.source end
      end
    end
    if entry.sung and #entry.sung > 0 then
      if open and sign then
        self:report("sign-in-word", sign, "a dagger or a star divides a word here; it ends the word before it")
      elseif open then
        open.continues = true
      end
      open, sign = entry, nil
    end
    if entry.trail and #entry.trail > 0 then entry.trail = self:bar_text(entry.trail) end
  end
  for _, entry in ipairs(word) do
    for _, name in ipairs { "loose", "lead", "under", "sung", "trail" } do
      if entry[name] and #entry[name] == 0 then entry[name] = nil end
    end
  end
  return word
end

---------------------------------------------------------------------------
-- Music
--
-- The events are notes, bars, keys and breaks. A lyric is { text, first, last }: the
-- notes on which a syllable is sung. A group is a table shared by its notes.

local letters = { [0] = "c", "d", "e", "f", "g", "a", "b" }
local alterations = { flat = -1, natural = 0, sharp = 1 }
local suffixes = { [-1] = "es", [0] = "", [1] = "is" }
local flat_step = 6 -- a flat clef has its flat on b

local function pitch_name(step, alter)
  local octave = step // 7 - 3
  return letters[step % 7] .. suffixes[alter] .. (octave >= 0 and ("'"):rep(octave) or (","):rep(-octave))
end

-- The C clef gives c'' and the F clef f', wherever they are
local clef_steps = { c = 35, f = 31 }

function Reader:step(item)
  if not self.clef then
    self:report("no-clef", item, "there is no clef before the first note; it is read with 'c3', as in Gregorio")
    self.clef = { clef = "c", staff_line = 3 }
  end
  self.clef_used = true
  return clef_steps[self.clef.clef] + item.position - 2 * (self.clef.staff_line - 1)
end

-- What the signature of a flat clef does to a note
function Reader:signature(step) return self.key ~= 0 and step % 7 == flat_step and -1 or 0 end

function Reader:add_event(kind, element, fields)
  fields = fields or {}
  fields.kind, fields.file, fields.line, fields.column = kind, element.file, element.line, element.column
  self.events[#self.events + 1] = fields
  return fields
end

-- moved: the text comes after a line break, and the bar ends the line before it
function Reader:set_bar_text(bar, text, source, moved)
  bar.text, bar.text_source, bar.text_moved = text, source, moved
  if text.sign then self.lyric = nil end -- the syllable before it is over
end

function Reader:add_bar(kind, element)
  local bar = self:add_event("bar", element, { type = kind, moved = self.broken })
  self.latest, self.divided = bar, true
  return bar
end

-- A text that waits for a bar and did not find one gets an invisible bar.
function Reader:release()
  local waiting = self.waiting
  if not waiting then return end
  self.waiting = nil
  self:set_bar_text(self:add_bar("invisible", waiting.source), waiting.text, waiting.source, waiting.moved)
end

-- A text of the lyrics without a note: under the bar before it or after it, if this
-- has no text of its own.
function Reader:place_text(text, source)
  if not text then return end
  self:release()
  local bar = self.latest
  if bar and bar.kind == "bar" and not bar.text then return self:set_bar_text(bar, text, source, self.broken) end
  self.waiting = { text = text, source = source, moved = self.broken }
end

-- A versicle sign or the like alone after a line break (A51), or standalone "Ps."
-- anywhere (A57), belongs to the next note's syllable. Without a note it stays under the bar.
function Reader:keep_signs(text, source)
  local kept = text and self.notes > 0 and (text.psalm or self.broken and text.signs)
  if not kept then return false end
  local space = copy(kept[#kept])
  space.text, space.sign = " ", nil
  for _, char in ipairs(kept) do self.signs[#self.signs + 1] = char end
  self.signs[#self.signs + 1] = space
  for _, char in ipairs(self.signs) do char.from = char.from or source end
  return true
end

-- The text of the notes of a syllable, after the signs that wait for it
function Reader:note_text(entry)
  local list, source = entry.sung or {}, entry.sung and entry.source
  local signs = self.signs
  if signs[1] then
    source = source or signs[1].from
    join_sign(list) -- it is no longer at the beginning, where the engine reads the letters
    list, self.signs = trim(table.move(list, 1, #list, #signs + 1, signs)), {}
  end
  local runs = self:sung_text(list, entry.source, entry.continues)
  if not runs[1] then return nil end
  return { runs = runs, continues = entry.continues, source = source }
end

function Reader:end_accidentals()
  for _, entry in pairs(self.altered) do self:check_used(entry) end
  self.altered = {}
end

function Reader:check_used(entry)
  if entry and not entry.used then
    self:report("accidental-unused", entry.item, "the %s has no note: it is valid until the end of the word, the next bar or another accidental",
      entry.item.accidental)
  end
end

local sign_names = {
  accentus = "accent", ["accentus-reversus"] = "reversed accent", circulus = "circle", semicirculus = "semicircle",
  ["semicirculus-reversus"] = "reversed semicircle", ["musica-ficta-flat"] = "editorial flat",
  ["musica-ficta-natural"] = "editorial natural", ["musica-ficta-sharp"] = "editorial sharp",
}
local attribute_names = {
  cs = "choral sign", cn = "choral sign in NABC", shape = "special shape", ob = "brace", ocb = "brace", ocba = "brace",
  ub = "brace", oslur = "slur", uslur = "slur", oh = "place of the episema", uh = "place of the episema",
  oll = "ledger line", ull = "ledger line", hl = "ledger line", ll = "ledger line",
}

function Reader:read_ocba(attribute, first_idx, last_idx)
  if attribute.tex then return end
  if not attribute.range then
    return self:report("attribute-ignored", attribute, "the brace '[ocba...]' is not engraved: fixed-width braces are not supported")
  end
  if attribute.range == "open" then
    if not first_idx then
      self:report("attribute-ignored", attribute, "the brace '[ocba...]' is not engraved: it must begin and end on a note")
      self.ocba = { bad = true }
    else
      self.ocba = { mark = attribute, first_idx = first_idx }
    end
    return
  end
  local open = self.ocba
  self.ocba = nil
  if not open or open.bad then return end
  if not last_idx then
    return self:report("attribute-ignored", open.mark, "the brace '[ocba...]' is not engraved: it must begin and end on a note")
  end
  local count, has_bar, has_overlap = 0, false, false
  for i = open.first_idx, last_idx do
    local event = self.events[i]
    if event.kind == "bar" then
      has_bar = true
    elseif event.kind == "note" then
      count = count + 1
      if event.accent_group then has_overlap = true end
    end
  end
  if has_bar then
    self:report("attribute-ignored", open.mark, "the brace '[ocba...]' is not engraved: a bar divides it")
  elseif count < 2 then
    self:report("attribute-ignored", open.mark, "the brace '[ocba...]' is not engraved: it needs at least two notes")
  elseif has_overlap then
    self:report("attribute-ignored", open.mark, "the brace '[ocba...]' is not engraved: it overlaps another brace")
  else
    local group = {}
    for i = open.first_idx, last_idx do
      if self.events[i].kind == "note" then self.events[i].accent_group = group end
    end
  end
end

function Reader:end_ocba()
  if self.ocba and not self.ocba.bad then
    self:report("attribute-ignored", self.ocba.mark, "the brace '[ocba...]' is not engraved: it is not closed")
  end
  self.ocba = nil
end

function Reader:read_attribute(attribute, first_idx, last_idx)
  if attribute.name == "ocba" then return self:read_ocba(attribute, first_idx, last_idx) end
  if attribute.tex or attribute.range == "close" then return end -- reported by the reader, or at its beginning
  if attribute.name:find("^alt") then
    return self:report("above-ignored", attribute, "the text above the staff is not engraved: '%s'", attribute.value)
  end
  self:report("attribute-ignored", attribute, "the %s '[%s...]' is not engraved", attribute_names[attribute.name] or "attribute", attribute.name)
end

-- the signs of any item. first_idx and last_idx are the note events created for a note.
function Reader:read_marks(item, first_idx, last_idx)
  for _, mark in ipairs(item.marks or {}) do
    if mark.type == "attribute" then
      self:read_attribute(mark, first_idx, last_idx)
    elseif first_idx and mark.type == "sign" and mark.sign == "accentus" then
      -- engraved as function=accent on the note
    else
      self:report("note-sign-ignored", mark, "the %s is not engraved", mark.type == "sign" and sign_names[mark.sign] or mark.type)
    end
  end
end

local simple = { punctum = true, virga = true, ["virga-reversa"] = true, ["punctum-inclinatum"] = true, quadratum = true, bivirga = true, trivirga = true }
local repeated = { distropha = 2, tristropha = 3, bivirga = 2, trivirga = 3 }

-- What a note and an accidental can both have
function Reader:read_form(item, name, skip_hollow)
  if item.hollow and not skip_hollow then self:report("shape-ignored", item, "the hollow %s is engraved as an ordinary one", name) end
  if item.fused then self:report("shape-simplified", item, "the %s is not joined to what is before it", name) end
  if item.initio_debilis then self:report("shape-ignored", item, "the '-' before the %s has no effect", name) end
end

function Reader:read_note(item, text)
  self:release()
  self.broken = false -- is there a line break after the last note?
  self.notes = self.notes - 1 -- those that follow
  local step = self:step(item)
  local shape = item.shape
  local quilisma = shape:find("^quilisma") and "quilisma" or nil
  if quilisma then
    if shape ~= "quilisma" then
      self:report("shape-simplified", item, "the %s is engraved as a quilisma", (shape:gsub("%-", " ")))
    end
  elseif not simple[shape] then
    self:report("shape-ignored", item, "the %s is engraved as %s", shape:gsub("%-", " "),
      repeated[shape] and repeated[shape] .. " ordinary notes" or "an ordinary note")
  elseif shape ~= "punctum" then
    self:report("shape-simplified", item, "the %s is engraved as %s", shape:gsub("%-", " "),
      repeated[shape] and repeated[shape] .. " ordinary notes" or "an ordinary note")
  end
  local has_accent = false
  for _, mark in ipairs(item.marks or {}) do
    if mark.type == "sign" and mark.sign == "accentus" then has_accent = true end
  end
  local note_function = has_accent and "accent" or nil
  local skip_hollow = false
  if self.hollow_notes == "additional" and item.hollow and shape == "punctum" then
    skip_hollow = true
    if has_accent then
      self:report("shape-ignored", item, "the hollow note cannot also be an additional note on an accented note")
    else
      note_function = "additional"
    end
  end
  self:read_form(item, quilisma or "note", skip_hollow)
  if item.liquescence then self:report("liquescence-ignored", item, "the liquescent %s is engraved as an ordinary one", quilisma or "note") end

  local altered = self.altered[step]
  if altered then altered.used = true end
  local alter = altered and altered.alter or self:signature(step)
  if text then self.lyric = { text = text.runs, continues = text.continues, origin = text.source, groups = {} } end
  if self.divided then self.group, self.divided = {}, false end
  local first_idx = #self.events + 1
  for k = 1, repeated[shape] or 1 do
    local note = self:add_event("note", item, {
      pitch = pitch_name(step, alter), shape = quilisma, group = self.group,
      ["function"] = k == 1 and note_function or nil,
    })
    local lyric = self.lyric
    note.lyric = lyric
    if lyric then
      lyric.first, lyric.last = lyric.first or note, note
      if lyric.groups[#lyric.groups] ~= self.group then lyric.groups[#lyric.groups + 1] = self.group end
    end
    self.latest = note
  end
  local last_idx = #self.events
  self:read_marks(item, first_idx, last_idx)
  self.sounds = true
end

function Reader:end_clef()
  if self.clef and not self.clef_used then
    self:report("clef-unused", self.clef, "no note is read with the clef '%s'", self.clef.source)
  end
end

function Reader:read_clef(item)
  local before = self.clef
  if not (before and before.clef == item.clef and before.staff_line == item.staff_line and not before.flat == not item.flat) then
    self:end_clef()
    self.clef, self.clef_used = item, false
  end
  self.divided = true
  if item.linked then
    self:report("second-clef", item.linked, "only the first of two clefs in one place is read")
  end
  self:read_marks(item)
  local key = item.flat and -1 or 0
  if not self.sounds then
    self.staff.file, self.staff.line, self.staff.column = item.file, item.line, item.column
    self.staff.key = key
  elseif key ~= self.key then
    self:add_event("key", item, { key = key })
  end
  self.key = key
end

local dividing = { small = true, medium = true, large = true }

-- The items of a syllable without its first note and bar, which have the text
function Reader:read_item(item)
  local kind = item.type
  if kind == "clef" then return self:read_clef(item) end
  self:read_marks(item)
  if kind == "accidental" then
    local step, alter = self:step(item), alterations[item.accidental]
    local before = self.altered[step]
    self:check_used(before)
    if alter == (before and before.alter or self:signature(step)) then
      self:report("accidental-redundant", item, "the %s changes nothing: it is already valid here", item.accidental)
    end
    self.altered[step] = { alter = alter, item = item }
    self:read_form(item, item.accidental)
    if item.parentheses then self:report("parentheses-ignored", item, "the parentheses of the %s are not engraved", item.accidental) end
    if item.liquescence then self:report("liquescence-ignored", item, "the liquescence of an accidental has no meaning here") end
  elseif kind == "space" then
    if dividing[item.space] or item.space == "custom" and item.factor > 0 then
      self.divided = true
      if item.no_break then self:report("layout-ignored", item, "a line can still end at this space") end
    end
  elseif kind == "line-break" then
    self.divided = true
    if self.breaks == "respect" then
      self:add_event("break", item, { justify = not item.ragged })
      self.broken = self.sounds
    end
    if item.custos ~= nil then self:report("custos-ignored", item, "the custos of '%s' is not engraved", item.source) end
  elseif kind == "custos" or kind == "no-custos" then
    self:report("custos-ignored", item, "'%s' has no effect; custodes at chosen places are not engraved (use custos=true for automatic line-end custodes)", item.source)
  elseif kind == "open" then
    if item.tag == "bracket" then self:report("brackets-ignored", item, "the brackets around the notes are not engraved")
    else self:report("layout-ignored", item, "'%s' has no effect", item.source) end
  elseif kind == "attribute" then
    self:read_attribute(item)
  elseif not (kind == "close" or kind == "nabc" or kind == "empty" or kind == "unknown") then -- reported before
    error("unknown item " .. tostring(kind))
  end
end

function Reader:read_syllable(entry)
  local source = entry.source
  local items = source.notes
  if not self:keep_signs(entry.loose, source) then self:place_text(entry.loose, source) end
  self:place_text(entry.lead, source)
  self.divided = true
  local text = entry.notes and self:note_text(entry)
  local under, final = entry.under, nil
  for i, item in ipairs(items) do
    if item.type == "note" then final = i end
  end
  for i, item in ipairs(items) do
    if item.type == "note" then
      self:read_note(item, text)
      text = nil
      if i == final then self:place_text(entry.trail, source) end
    elseif item.type == "bar" then
      if self:keep_signs(under, source) then under = nil end
      if under then self:release() end
      local bar = self:add_bar(item.bar, item)
      self:end_accidentals()
      if under then
        self:set_bar_text(bar, under, source, self.broken)
        under = nil
      elseif self.waiting then
        self:set_bar_text(bar, self.waiting.text, self.waiting.source, self.waiting.moved)
        self.waiting = nil
      end
      if item.high then self:report("bar-form-ignored", item, "the bar '%s' is engraved at its usual height", item.source) end
      if item.parentheses then self:report("bar-form-ignored", item, "the parentheses of the bar '%s' are not engraved", item.source) end
      self:read_marks(item)
    else
      self:read_item(item)
    end
  end
  if source.ends_word then self:end_accidentals() end
end

---------------------------------------------------------------------------
-- The list

-- What a syllable points to comes before it; a syllable has its place after its last
-- note or its bar.
function Reader:write_elements()
  local events, elements = self.events, {}
  local first, last
  for i, event in ipairs(events) do
    if event.kind == "note" then first, last = first or i, i end
  end
  local counts = {}
  local function name(prefix)
    counts[prefix] = (counts[prefix] or 0) + 1
    return prefix .. counts[prefix]
  end
  local function add(kind, origin, fields)
    fields.kind, fields.file, fields.line, fields.column = kind, origin.file, origin.line, origin.column
    elements[#elements + 1] = fields
  end
  if not self.latest then
    self:report("no-music", self.staff, "there are no notes, bars or texts to engrave")
    return elements
  end
  add("staff", self.staff, { id = name("s"), clef = "treble", key = self.staff.key })
  add("voice", self.staff, { id = name("v"), staff = "s1" })
  for i, event in ipairs(events) do
    if event.kind == "note" then
      event.id = name("n")
      local lyric, group = event.lyric, event.group
      -- the notes of a syllable are one group unless they have names
      if not lyric or #lyric.groups > 1 then group.name = group.name or name("g") end
      local ag = event.accent_group
      if ag then ag.name = ag.name or name("a") end
      add("note", event, {
        id = event.id, pitch = event.pitch, neume = group.name, shape = event.shape,
        ["function"] = event["function"], accent_group = ag and ag.name or nil,
      })
      if lyric and event == lyric.last then
        add("syllable", lyric.origin, {
          note = lyric.first.id, last = lyric.last ~= lyric.first and lyric.last.id or nil,
          stanza = 1, text = lyric.text, continues = lyric.continues,
        })
      end
    elseif event.kind == "bar" then
      event.id = name("b")
      if last and i < last then -- otherwise there is no line after it
        if event.text_moved then
          self:report("text-before-break", event.text_source, "the text comes after a line break, but it is printed at the end of the line before it")
        elseif event.moved and event.type ~= "invisible" then
          self:report("bar-before-break", event, "the bar comes after a line break, but it ends the line before it")
        end
      end
      add("bar", event, { id = event.id, type = event.type })
      if event.text then
        event.text.sign, event.text.signs, event.text.psalm = nil, nil, nil
        add("syllable", event.text_source, { bar = event.id, stanza = 1, text = event.text })
      end
    elseif event.kind == "key" then
      add("key", event, { id = name("k"), key = event.key })
    elseif not first or i < first or i > last then
      self:report("break-ignored", event, "there is no note %s this line break", (not first or i < first) and "before" or "after")
    else
      add("break", event, { id = name("z"), justify = event.justify })
    end
  end
  return elements
end

-- A value of several lines would leave the comment in which someone writes it
local function one_line(value) return (value:gsub("%s+", " "):gsub("%c", ""):gsub("^ ", ""):gsub(" $", "")) end

function M.read(score, options)
  local breaks = options and options.breaks or "respect"
  if breaks ~= "respect" and breaks ~= "auto" then
    return nil, ("breaks must be 'respect' or 'auto', not '%s'"):format(tostring(breaks))
  end
  local hollow_notes = options and options.hollow_notes or "ignore"
  if hollow_notes ~= "ignore" and hollow_notes ~= "additional" then
    return nil, ("hollow_notes must be 'ignore' or 'additional', not '%s'"):format(tostring(hollow_notes))
  end
  local origin = score.syllables[1] or { file = score.file, line = 1, column = 1 }
  local reader = setmetatable({
    breaks = breaks, hollow_notes = hollow_notes,
    diagnostics = table.move(score.diagnostics, 1, #score.diagnostics, 1, {}),
    events = {}, styles = {}, altered = {}, key = 0, signs = {}, notes = 0,
    staff = { key = 0, file = origin.file, line = origin.line, column = origin.column },
  }, Reader)
  for _, syllable in ipairs(score.syllables) do
    for _, item in ipairs(syllable.notes) do
      if item.type == "note" then reader.notes = reader.notes + 1 end
    end
  end
  local word = {}
  for i, syllable in ipairs(score.syllables) do
    word[#word + 1] = syllable
    if syllable.ends_word or i == #score.syllables then
      for _, entry in ipairs(reader:read_word(word)) do reader:read_syllable(entry) end
      word = {}
    end
  end
  reader:release()
  reader:end_clef()
  reader:end_ocba()
  local result = { elements = reader:write_elements(), headers = {}, diagnostics = reader.diagnostics }
  for _, header in ipairs(score.headers) do
    if not header.tex then
      result.headers[#result.headers + 1] = {
        name = header.name, value = one_line(header.value), file = header.file, line = header.line, column = header.column,
      }
    end
  end
  for i, diagnostic in ipairs(result.diagnostics) do diagnostic.order = i end
  table.sort(result.diagnostics, function(a, b)
    if a.line ~= b.line then return a.line < b.line end
    if a.column ~= b.column then return a.column < b.column end
    return a.order < b.order
  end)
  for _, diagnostic in ipairs(result.diagnostics) do diagnostic.order = nil end
  return result
end

-- Gives the elements to a score of model.lua, as the LaTeX commands do. typeset: a
-- function that takes a syllable and returns its measured text.
function M.feed(elements, score, typeset)
  for _, element in ipairs(elements) do
    local kind, t = element.kind, { origin = gabc.where(element) }
    for _, field in ipairs { "id", "clef", "staff", "neume", "shape", "function", "type", "note", "last", "bar", "stanza" } do t[field] = element[field] end
    if element.accent_group then t["accent-group"] = element.accent_group end
    if kind == "staff" then
      t.key = element.key
      score:add_staff(t)
    elseif kind == "voice" then
      score:add_voice(t)
    elseif kind == "note" then
      t.text = element.pitch
      score:add_note(t)
    elseif kind == "bar" then
      score:add_bar(t)
    elseif kind == "key" then
      score:set_key(element.key, t)
    elseif kind == "break" then
      t.justify = tostring(element.justify)
      score:add_break(t)
    elseif kind == "syllable" then
      t.text = typeset(element)
      score:add_syllable(t)
    end
  end
end

return M
