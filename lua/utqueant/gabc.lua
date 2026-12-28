-- utqueant/gabc.lua: reads the syntax of GABC, the chant notation of the Gregorio project.
-- Part of UtQueant. Copyright (C) 2026 Laercio de Sousa.
-- SPDX-License-Identifier: GPL-3.0-or-later

--
-- The syntax follows the scanners and the manual of Gregorio 6.2.0, in its
-- development version of 2026-12-15 (commit f86779d0): the files
-- src/gabc/gabc-score-determination.l and .y, src/gabc/gabc-notes-determination.l
-- and doc/Gabc.tex, Copyright (C) 2006-2026 The Gregorio Project, GPL-3.0-or-later.
-- No code comes from there. This reader accepts a little more than Gregorio in the
-- header, and the macro 0; comments there say so.
--
-- This module only says what the source says. It gives no names of notes, octaves
-- or modern clefs, and it never runs or interprets TeX.
--
-- M.read(text, file) always returns a score, also for a broken file:
--
--   file         the name given
--   headers      list of { name, value, tex }
--   staff_lines  2 to 5; 4 without a header
--   nabc_lines   0 without a header
--   syllables    list, see below
--   comments     list of { text }
--   diagnostics  list of { severity, code, message }, in the order of the file
--
-- Every element, comment and diagnostic also has file, line and column. Both
-- numbers start from 1. A column counts characters, that is, code points of
-- UTF-8 and not bytes: a letter with a separate combining accent has two, a tab
-- has one and a byte that is not UTF-8 has one. A BOM has none. CRLF, LF and CR
-- all end a line, and are "\n" in the values.
--
-- Severities: with an "error" the source is malformed and the reading is a guess;
-- with a "warning" the reading is certain, but something in it is ignored or
-- suspicious. The codes are in M.codes. Only the syntax, TeX and NABC give
-- diagnostics here. All the rest is in the score, and who uses it must report
-- what it does not engrave.
--
-- TeX code is never executed. Besides <v>, the macros and [nv:], [gv:] and [ev:],
-- Gregorio gives TeX some values as they are: the headers annotation, mode,
-- mode-modifier and mode-differentia, <alt>, [alt:] and [cs:], and the lengths in
-- the other attributes. If there is TeX code in one of them, it has `tex` = true
-- and a warning, and its text still contains the code. In all other texts a "\" is
-- only a character, as in Gregorio.
--
-- A syllable is the text up to a parenthesis and the notes in it:
--
--   starts_word, ends_word  a word ends where a space follows the ")"
--   forced_hyphen           the text ends with a "-", not escaped as "$-"
--   text                    list of segments, by type:
--     text { text }           literal, with the escapes ($) resolved; the end of a
--                             line, with the spaces that follow it, is one space
--     open, close { tag }     i b sc tt ul c e eu nlba; "center" for { and }. They
--                             can overlap, and all but e and center can go on in
--                             other syllables. No tag opens or closes twice
--     special { text }        <sp>
--     verbatim { text }       <v>: TeX code
--     above { text, align, tex }  <alt>; align is left, center, right or nil
--     clear, tie              <clear> and ~
--     protrusion { factor }   <pr>; factor is a number or nil
--     translation { content } [...], a list of segments
--     translation-end         [/]
--   notes                   list of items, by type. Tabs and ends of lines between
--                           them mean nothing:
--     clef { clef, staff_line, flat, linked }  clef is "c" or "f"; staff_line
--                             counts from the bottom; linked is the clef after "@"
--     note { pitch, position, shape, lean, liquescence, hollow, initio_debilis, fused }
--                             pitch is the letter, in lower case. position counts
--                             lines and spaces from the bottom line, which is 0,
--                             so line n is at 2(n - 1). shape: see `shapes` below;
--                             lean (descending, ascending, unison) and liquescence
--                             (deminutus, auctus-ascendens, auctus-descendens) are
--                             those written, nil if none is
--     accidental { pitch, position, accidental, soft, parentheses }
--                             accidental is flat, sharp or natural
--     bar { bar, high, parentheses }  bar is a name of bars.lua
--     space { space, factor, no_break }  half (/0), joined (/!), small (/), medium
--                             (//), large (a space), zero (!) and custom (/[...])
--     line-break { ragged, custos }  z and Z; custos is true (+), false (-) or nil
--     custos { pitch, position }  g+; without a pitch for z0
--     no-custos               [nocustos]
--     open, close { tag }     nlba; autofuse for @[ ]; bracket for [[ ]];
--                             zero-width for { }
--     attribute { name, value, range, tex }  what is written in [name:value]; range
--                             is open or close for a pair such as [ob:1{] [ob:1}]
--     nabc { voice, text }    after the item to which it belongs
--     empty                   the place of neumes without notes, as in (|vi); its
--                             source is empty
--     unknown                 what could not be read; there is a diagnostic
--
-- An item has its `source`, as written, with the signs after it. `marks` lists the
-- signs, on every note, accidental and bar, and on any other item that has some:
--
--   ictus { place }, mora { place }, episema { place, no_bridge, size }, sign { sign }
--   and attribute, as above. place is above, below or nil; size is left, center,
--   right or nil. In "ab__" the second episema belongs to a, and is there.

local M = {}

local Reader = {}
Reader.__index = Reader

M.codes = {
  ["already-open"] = "a tag or a range begins again before its end",
  ["bad-attribute"] = "a known attribute with a value that cannot be read",
  ["bad-center"] = "a forced centre that is not possible there",
  ["bad-episema"] = "an episema that belongs to no note",
  ["bad-header"] = "a line of the header that is not a header",
  ["bad-header-value"] = "a header with a value that cannot be read",
  ["conflicting-marks"] = "signs that exclude each other; one of them is ignored",
  ["control-character"] = "a control character in the file",
  ["duplicate-header"] = "a header given more than once; the last one counts",
  ["empty-figure"] = "neumes of NABC without notes",
  ["empty-score"] = "there is nothing to engrave",
  ["header-continued"] = "a value of several lines without ';;'",
  ["incomplete-escape"] = "a '$' without a character after it",
  ["invalid-utf8"] = "bytes that are not UTF-8; they become U+FFFD",
  ["mark-without-note"] = "a sign without something to carry it",
  ["misplaced-space"] = "a space that does not end a word",
  ["misplaced-tag"] = "a tag or a text where it cannot be",
  ["missing-name"] = "the header 'name' is missing or empty",
  ["missing-separator"] = "there is no line with '%%'",
  ["nabc-ignored"] = "adiastematic neumes, which UtQueant does not engrave",
  ["nabc-without-header"] = "a '|' in the notes without the header 'nabc-lines'",
  ["not-closed"] = "something that begins and does not end",
  ["not-open"] = "something that ends and did not begin",
  ["out-of-range"] = "a note, clef or bar that the staff does not have",
  ["repeated-control"] = "a control given twice in one syllable",
  ["stray-character"] = "a ')', '[' or ']' alone in the text",
  ["tex-ignored"] = "TeX code, which is never executed",
  ["text-without-notes"] = "a text at the end without its parentheses",
  ["undefined-macro"] = "a macro without its header 'def-m'",
  ["unknown-attribute"] = "an attribute that GABC does not have",
  ["unknown-character"] = "a character without a meaning in the notes",
  ["unknown-tag"] = "a '<' that begins no tag; it is read as text",
}

-- the element's place, for a message
function M.where(element)
  return ("%s:%d:%d"):format(element.file, element.line, element.column)
end

-- The value of a header, or nil. If it is there several times, the last one counts.
function M.header(score, name)
  for i = #score.headers, 1, -1 do
    if score.headers[i].name == name then return score.headers[i].value end
  end
end

-- Text for a message: one line, not too long.
local function quote(text)
  text = text:gsub("%c+", " ")
  local cut = utf8.offset(text, 41)
  if cut and cut <= #text then text = text:sub(1, cut - 1) .. "..." end
  return "'" .. text .. "'"
end

-- A "$" takes away the special meaning of the next character.
local function unescape(text) return (text:gsub("%$(.?)", "%1")) end

-- The first character of the set from i on, without those after a "$"
local function find_unescaped(text, set, i)
  local pattern = "[$" .. set .. "]"
  while true do
    i = text:find(pattern, i)
    if not i then return nil end
    if text:byte(i) ~= 36 then return i end
    i = i + 2
  end
end

-- Has a value for TeX some code in it? Every character that is special for TeX counts.
local function has_tex(text) return text:find("[\\{}$^_~#&%%]") ~= nil or nil end

---------------------------------------------------------------------------
-- Places and diagnostics

-- Line and column of a byte. Most questions come in order, so the last answer
-- helps to count the characters of a long line only once.
function Reader:place(pos)
  local low, high = 1, #self.lines
  while low < high do
    local middle = (low + high + 1) // 2
    if self.lines[middle] <= pos then low = middle else high = middle - 1 end
  end
  local from, count = self.lines[low], 0
  local seen = self.seen
  if seen and seen.line == low and seen.pos <= pos then from, count = seen.pos, seen.count end
  if pos > from then count = count + utf8.len(self.text, from, pos - 1) end
  self.seen = { line = low, pos = pos, count = count }
  return low, count + 1
end

function Reader:at(element, pos)
  element.file = self.file
  element.line, element.column = self:place(pos)
  return element
end

function Reader:report(severity, code, pos, message, ...)
  assert(M.codes[code], code)
  local diagnostic = self:at({ severity = severity, code = code, message = message:format(...) }, pos)
  diagnostic.order = #self.diagnostics
  self.diagnostics[#self.diagnostics + 1] = diagnostic
  return diagnostic
end

function Reader:fail(...) return self:report("error", ...) end
function Reader:warn(...) return self:report("warning", ...) end

-- What opens and closes. `key` is what cannot be open twice, `name` how it is
-- written. Returns whether the element is good.
function Reader:open(key, name, pos)
  if self.opened[key] then
    self:fail("already-open", pos, "%s begins again before its end", quote(name))
    return false
  end
  self.opened[key] = { name = name, pos = pos }
  return true
end

function Reader:close(key, name, pos)
  local first = self.opened[key]
  if not first then
    self:fail("not-open", pos, "%s ends here, but it did not begin", quote(name))
    return false
  elseif first.name ~= name then
    self:fail("not-open", pos, "%s ends here, but %s began", quote(name), quote(first.name))
    return false
  end
  self.opened[key] = nil
  return true
end

function Reader:not_closed(key)
  local first = self.opened[key]
  if not first then return end
  self:fail("not-closed", first.pos, "%s begins here and does not end", quote(first.name))
  self.opened[key] = nil
end

-- A comment goes on until the end of the line and takes this with it.
function Reader:comment(pos, last)
  local stop = self.text:find("\n", pos, true) or #self.text + 1
  if last and stop > last then stop = last + 1 end
  self.comments[#self.comments + 1] = self:at({ text = self.text:sub(pos + 1, stop - 1) }, pos)
  local after = self.text:match("^\n*()", stop)
  return last and math.min(after, last + 1) or after
end

---------------------------------------------------------------------------
-- The file as text

local sequences = { -- UTF-8, without surrogates and overlong forms
  "^[\xC2-\xDF][\x80-\xBF]()", "^\xE0[\xA0-\xBF][\x80-\xBF]()", "^[\xE1-\xEC\xEE\xEF][\x80-\xBF][\x80-\xBF]()",
  "^\xED[\x80-\x9F][\x80-\xBF]()", "^\xF0[\x90-\xBF][\x80-\xBF][\x80-\xBF]()",
  "^[\xF1-\xF3][\x80-\xBF][\x80-\xBF][\x80-\xBF]()", "^\xF4[\x80-\x8F][\x80-\xBF][\x80-\xBF]()",
}

local function sequence_end(text, i)
  for _, pattern in ipairs(sequences) do
    local after = text:match(pattern, i)
    if after then return after end
  end
end

-- Replaces the bytes that are not UTF-8. Returns the text and the runs of such
-- bytes, with their places in it.
local function repair(text)
  local parts, runs, size = {}, {}, 0
  local from, i = 1, 1
  local function add(part)
    parts[#parts + 1] = part
    size = size + #part
  end
  while true do
    i = text:find("[\x80-\xFF]", i)
    if not i then break end
    local after = sequence_end(text, i)
    if after then
      i = after
    else
      add(text:sub(from, i - 1))
      local run = runs[#runs]
      if run and run.stop == size then run.count = run.count + 1
      else
        run = { pos = size + 1, count = 1 }
        runs[#runs + 1] = run
      end
      add("\u{FFFD}")
      run.stop = size
      i = i + 1
      from = i
    end
  end
  add(text:sub(from))
  return table.concat(parts), runs
end

function Reader:load(text)
  local utf16 = text:find("^\xFF\xFE") or text:find("^\xFE\xFF")
  if utf16 then text = "" end
  text = text:gsub("^\xEF\xBB\xBF", ""):gsub("\r\n?", "\n")
  local runs
  text, runs = repair(text)
  self.text, self.lines = text, { 1 }
  for after in text:gmatch("\n()") do self.lines[#self.lines + 1] = after end
  if utf16 then
    self:fail("invalid-utf8", 1, "the file is in UTF-16; it must be in UTF-8")
  end
  for _, run in ipairs(runs) do
    self:fail("invalid-utf8", run.pos, "%d byte%s not valid in UTF-8", run.count, run.count == 1 and " is" or "s are")
  end
  for pos, char in text:gmatch("()([\0-\8\11-\31\127])") do
    self:warn("control-character", pos, "there is a control character, U+%04X", char:byte())
  end
  return not utf16
end

---------------------------------------------------------------------------
-- Header

-- The headers that Gregorio takes only once. An annotation can be there twice.
local single = {}
for _, name in ipairs {
  "name", "language", "gabc-copyright", "score-copyright", "mode", "mode-modifier", "mode-differentia",
  "staff-lines", "nabc-lines", "author", "oriscus-orientation",
} do single[name] = 1 end
single.annotation = 2

-- The line with only "%%", and what comes after it. Gregorio does not take one
-- with spaces at its end or without an end of line.
function Reader:separator()
  local text, i = self.text, 1
  while i do
    local after = text:match("^%%%%+[ \t]*()", i)
    if after and (after > #text or text:byte(after) == 10) then return i, after + 1 end
    i = text:find("\n%%", i, true)
    i = i and i + 1
  end
end

local function header_name(text, i)
  local name, colon = text:match("^([%w_%-]+)[ \t]*():", i)
  if name and not (name:find("^%-") or name:find("%-%-") or name:find("%-$")) then return name, colon end
end

-- The next ";" or ";;" at the end of a line, or an empty table
function Reader:line_end(from)
  local found = self.line_stop
  if found and (not found.pos or found.pos >= from) then return found end
  local text, i = self.text, from
  found = {}
  repeat
    i = text:find(";", i, true)
    local after = i and text:match("^;?[ \t]*()", i + 1)
    if after and (after > #text or text:byte(after) == 10) then
      found = { pos = i, double = text:byte(i + 1) == 59, after = after }
    end
    i = i and i + 1
  until not i or found.pos
  self.line_stop = found
  return found
end

-- Does the line after this one begin a header, a comment or the separator? The
-- answer is the same for all the places of a line.
function Reader:header_follows(pos)
  local known = self.follows
  if not (known and known.from <= pos and pos <= known.to) then
    local text = self.text
    local to = text:find("\n", pos, true) or #text + 1
    local after = text:match("^%s*()", to)
    known = { from = pos, to = to, answer = after > #text or text:find("^[%%#]", after) or header_name(text, after) }
    self.follows = known
  end
  return known.answer
end

-- The ";" or ";;" that ends the value: nothing but spaces or a comment follows it
-- on its line. Gregorio's manual allows the comment, its scanner does not. So a ";"
-- before a "%" belongs to the value if this goes on: it ends with ";;" on another
-- line, and the next line is no header.
function Reader:value_end(from, limit)
  local text, i = self.text, from
  local plain = self:line_end(from)
  while true do
    i = text:find(";", i, true)
    if not i or i == plain.pos then return plain end
    local after = text:match("^;?[ \t]*()", i + 1)
    if text:byte(after) == 37 then
      local double = text:byte(i + 1) == 59
      if double or not (plain.double and plain.pos < limit) or self:header_follows(after) then
        return { pos = i, double = double, after = after }
      end
    end
    i = i + 1
  end
end

-- Returns where the syllables begin. Unlike Gregorio, it accepts spaces before a
-- header, a comment or a colon.
function Reader:read_headers()
  local text = self.text
  local separator, body = self:separator()
  local limit = separator or #text + 1
  local pos = 1
  local count = {}
  while pos < limit do
    local stop = text:find("\n", pos, true) or #text + 1
    local start = text:match("^[ \t]*()", pos)
    local name, colon = header_name(text, start)
    if start >= stop then
      pos = stop + 1
    elseif text:find("^[%%#]", start) then
      pos = self:comment(start)
    elseif name then
      local from = text:match("^ ?()", colon + 1)
      local ending = self:value_end(from, limit)
      local value
      if not ending.pos or ending.pos >= limit then
        value = text:sub(from, stop - 1)
        self:fail("not-closed", start, "the header '%s' does not end with ';'", name)
        pos = stop + 1
      else
        value = text:sub(from, ending.pos - 1)
        if not ending.double and value:find("\n", 1, true) then
          self:warn("header-continued", start,
            "the header '%s' goes on for several lines and ends with ';' instead of ';;'; a ';' may be missing", name)
        end
        pos = ending.after
        pos = text:byte(pos) == 37 and self:comment(pos) or pos + 1
      end
      count[name] = (count[name] or 0) + 1
      self:header(name, value, start, count[name])
    elseif separator then
      self:fail("bad-header", start, "%s is not a header", quote(text:sub(start, stop - 1)))
      pos = stop + 1
    else
      break -- without a separator, the syllables begin at the first line that is no header
    end
  end
  if not separator then
    self:fail("missing-separator", math.min(pos, #text + 1), "there is no line with '%%%%' between the header and the syllables")
    body = pos
  end
  if (M.header(self.score, "name") or "") == "" then
    self:warn("missing-name", 1, "the header 'name' is missing or empty")
  end
  return body
end

-- the headers that Gregorio gives to TeX
local for_tex = { annotation = true, mode = true, ["mode-modifier"] = true, ["mode-differentia"] = true }

function Reader:header(name, value, pos, count)
  local headers = self.score.headers
  local macro = name:match("^def%-m(%d)$")
  local tex = macro and true or for_tex[name] and has_tex(value)
  headers[#headers + 1] = self:at({ name = name, value = value, tex = tex }, pos)
  if single[name] and count > single[name] then
    self:warn("duplicate-header", pos, "the header '%s' is here for the %s time", name,
      count == 2 and "second" or count == 3 and "third" or count .. "th")
  end
  if name == "staff-lines" then
    local lines = value:match("^%s*([2-5])%s*$")
    if lines then self.score.staff_lines = math.tointeger(tonumber(lines))
    else self:fail("bad-header-value", pos, "'staff-lines' must be a number from 2 to 5, not %s", quote(value)) end
  elseif name == "nabc-lines" then
    local lines = value:match("^%s*(%d%d?)%s*$")
    if lines then self.score.nabc_lines = math.tointeger(tonumber(lines))
    else self:fail("bad-header-value", pos, "'nabc-lines' must be a number, not %s", quote(value)) end
  end
  if macro then self.macros[macro] = true end
  if tex then self:warn("tex-ignored", pos, "the TeX code of '%s' is not executed", name) end
end

---------------------------------------------------------------------------
-- Text of the syllables

local styles = { i = true, b = true, sc = true, tt = true, ul = true, c = true, e = true, eu = true, nlba = true }
local contents = {
  v = { type = "verbatim" }, sp = { type = "special" }, alt = { type = "above" },
  ["alt-l"] = { type = "above", align = "left" }, ["alt-c"] = { type = "above", align = "center" },
  ["alt-r"] = { type = "above", align = "right" },
}
-- what a translation can have, besides plain text
local in_translation = { i = true, b = true, sc = true, tt = true, ul = true, c = true, v = true, sp = true }

-- Plain text joins the text before it. The parts are put together at the end.
function Reader:add_text(syllable, pos, text)
  local list = syllable.target
  local last = list[#list]
  if not last or last.type ~= "text" then
    last = self:at({ type = "text", parts = {} }, pos)
    list[#list + 1] = last
  end
  last.parts[#last.parts + 1] = text
end

function Reader:add_segment(syllable, pos, segment)
  syllable.target[#syllable.target + 1] = self:at(segment, pos)
end

-- One control of each kind in a syllable
function Reader:once(syllable, kind, name, pos)
  if syllable.controls[kind] then
    self:warn("repeated-control", pos, "this syllable already has %s", quote(name))
  end
  syllable.controls[kind] = true
end

-- Where the content of <v>, <sp> or <alt> ends, or nil. Another tag of the same
-- name before the end means that this one was left open.
function Reader:content_end(name, from)
  local text, i = self.text, from
  while true do
    i = find_unescaped(text, "<", i)
    if not i then return nil end
    if text:sub(i, i + #name + 2) == "</" .. name .. ">" then return i end
    if text:sub(i, i + #name + 1) == "<" .. name .. ">" then return nil end
    i = i + 1
  end
end

-- Reads a tag, or a "<" that is only text. Returns the place after it.
function Reader:read_tag(syllable, pos)
  local text = self.text
  local inner, after = text:match("^<([^<>]*)>()", pos)
  local name = inner or ""
  local plain = #name < 64 and name:match("^%s*(.-)%s*/?%s*$") or "" -- <clear> and <pr> can have spaces and a "/"
  local closing = name:match("^/(.*)$")
  local factor = plain:match("^pr%s*:%s*(%d*%.?%d*)$")

  local function misplaced(tag)
    if syllable.translation and not in_translation[tag] then
      self:fail("misplaced-tag", pos, "a translation cannot have the tag %s", quote("<" .. tag .. ">"))
    end
  end

  if contents[name] then
    local stop = self:content_end(name, after)
    if stop then
      misplaced(name)
      local content = unescape(text:sub(after, stop - 1))
      local kind = contents[name]
      local tex
      if name == "sp" then
        content = content:gsub("\n[ \t\n]*", " ")
        if content == "" or content:find("[<{}]") then
          self:fail("misplaced-tag", pos, "%s is not a special character", quote(content))
        end
      elseif name == "v" then
        self:warn("tex-ignored", pos, "the TeX code %s is not executed", quote(content))
      else
        self:once(syllable, "alt", "<alt>", pos)
        tex = has_tex(content)
        if tex then self:warn("tex-ignored", pos, "the TeX code in %s is not executed", quote(content)) end
      end
      self:add_segment(syllable, pos, { type = kind.type, align = kind.align, text = content, tex = tex })
      return stop + #name + 3
    end
    self:fail("not-closed", pos, "%s begins here and does not end; it is read as text", quote("<" .. name .. ">"))
    self:add_text(syllable, pos, "<")
    return pos + 1
  elseif styles[name] or styles[closing] then
    local tag = styles[name] and name or closing
    misplaced(tag)
    if closing then
      if self:close(tag, "<" .. tag .. ">", pos) then self:add_segment(syllable, pos, { type = "close", tag = tag }) end
    elseif self:open(tag, "<" .. tag .. ">", pos) then
      self:add_segment(syllable, pos, { type = "open", tag = tag })
    end
    return after
  elseif plain == "clear" then
    misplaced("clear")
    self:add_segment(syllable, pos, { type = "clear" })
    return after
  elseif plain == "pr" or factor and factor:find("%d") then
    misplaced("pr")
    self:once(syllable, "protrusion", "<pr>", pos)
    if self.opened.center then
      self:warn("bad-center", pos, "the forced centre ends here, because <pr> begins")
      self:read_center(syllable, pos, "}")
      syllable.ignored_center = true -- its own end has no meaning now
    end
    self:add_segment(syllable, pos, { type = "protrusion", factor = tonumber(factor) })
    return after
  end
  if contents[closing] then
    self:fail("not-open", pos, "%s ends here, but it did not begin; it is read as text", quote("<" .. closing .. ">"))
  elseif name:find("^/?%a") then
    self:warn("unknown-tag", pos, "there is no tag %s; it is read as text", quote("<" .. name .. ">"))
  else
    self:warn("unknown-tag", pos, "this '<' begins no tag; it is read as text")
  end
  self:add_text(syllable, pos, "<")
  return pos + 1
end

-- { and }: one centre in a syllable, not in an elision, in a translation or after
-- <pr>. A centre that is not possible is left out.
function Reader:read_center(syllable, pos, char)
  if char == "}" then
    if syllable.ignored_center then
      syllable.ignored_center = nil
    elseif self:close("center", "{", pos) then
      self:add_segment(syllable, pos, { type = "close", tag = "center" })
    end
    return
  end
  local reason = syllable.controls.center and "the syllable already has one"
    or syllable.controls.protrusion and "it comes after <pr>"
    or syllable.translation and "it is in a translation"
    or self.opened.e and "it is in an elision"
  if reason then
    self:warn("bad-center", pos, "the forced centre is ignored: %s", reason)
    syllable.ignored_center = true
    return
  end
  syllable.controls.center = true
  self:open("center", "{", pos)
  self:add_segment(syllable, pos, { type = "open", tag = "center" })
end

-- [ ] and [/]. The translation is the last thing before the parenthesis.
function Reader:read_translation(syllable, pos, char)
  local text = self.text
  if char == "]" then
    if syllable.translation then
      syllable.target, syllable.translation = syllable.text, nil
    else
      self:fail("stray-character", pos, "there is a ']' without its '['")
      self:add_text(syllable, pos, char)
    end
    return pos + 1
  elseif syllable.translation then
    self:fail("stray-character", pos, "there is a '[' inside a translation")
    self:add_text(syllable, pos, char)
    return pos + 1
  end
  self:once(syllable, "translation", "[", pos)
  if text:find("^%[/%]", pos) then
    if not self.translated then
      self:fail("not-open", pos, "'[/]' ends the place of a translation, but there is none before it")
      return pos + 3
    end
    self.translated = false
    self:add_segment(syllable, pos, { type = "translation-end" })
    return pos + 3
  end
  self.translated = true
  local segment = { type = "translation", content = {} }
  self:add_segment(syllable, pos, segment)
  syllable.target, syllable.translation = segment.content, pos
  return pos + 1
end

local function join(list)
  for _, segment in ipairs(list) do
    if segment.parts then segment.text, segment.parts = table.concat(segment.parts), nil end
    if segment.content then join(segment.content) end
  end
end

-- One syllable: its text and its parentheses. Returns the place after it.
-- new_word: a space came before it.
function Reader:read_syllable(pos, new_word)
  local text = self.text
  local syllable = { text = {}, notes = {}, starts_word = new_word }
  local start
  syllable.target, syllable.controls = syllable.text, {}
  local hyphen = false
  while pos <= #text do
    local char = text:sub(pos, pos)
    if char == "%" then
      pos = self:comment(pos)
      goto continue
    elseif new_word and #syllable.text == 0 and char:find("%s") then
      pos = text:match("^%s*()", pos)
      goto continue
    elseif char == "(" then
      break
    end
    start = start or pos
    if syllable.controls.translation and not syllable.translation and not syllable.after_translation and char:find("%S") then
      syllable.after_translation = true
      if char ~= "[" then self:fail("misplaced-tag", pos, "a translation must be the last thing before the notes") end
    end
    if not syllable.translation and char ~= "[" then hyphen = char == "-" end
    if char == "<" then
      pos = self:read_tag(syllable, pos)
    elseif char == "{" or char == "}" then
      self:read_center(syllable, pos, char)
      pos = pos + 1
    elseif char == "[" or char == "]" then
      pos = self:read_translation(syllable, pos, char)
    elseif char == "~" then
      if syllable.translation then self:fail("misplaced-tag", pos, "a translation cannot have a '~'") end
      self:add_segment(syllable, pos, { type = "tie" })
      pos = pos + 1
    elseif char == "\n" then
      self:add_text(syllable, pos, " ")
      pos = text:match("^%s*()", pos)
    elseif char == "$" then
      local escaped, after = text:match("^([^\n\x80-\xBF][\x80-\xBF]*)()", pos + 1)
      if escaped then
        self:add_text(syllable, pos, escaped)
      else
        self:fail("incomplete-escape", pos, "there is no character after the '$'")
      end
      pos = after or pos + 1
    else
      if char == ")" then
        self:warn("stray-character", pos, "there is a ')' without its '('; it is read as text")
      end
      local after = text:match("^.[^$%%<>{}%[%]()~\n%-]*()", pos)
      self:add_text(syllable, pos, text:sub(pos, after - 1))
      if after > pos + 1 then hyphen = false end
      pos = after
    end
    ::continue::
  end

  if syllable.translation then
    self:fail("not-closed", syllable.translation, "'[' begins here and does not end")
  end
  self:not_closed("center")
  self:not_closed("e")
  join(syllable.text)
  local first = syllable.text[1]
  local has_notes = pos <= #text
  local blank = #syllable.text == 0 or #syllable.text == 1 and first.type == "text" and not first.text:find("%S")
  if not has_notes and blank then return pos end
  self:at(syllable, start or pos)
  if not new_word and first and first.type == "text" and first.text:find("^%s") then
    self:warn("misplaced-space", start, "this space does not end the word before it, because it does not follow the ')'")
  end
  if hyphen then syllable.forced_hyphen = true end
  if has_notes then
    pos, syllable.ends_word = self:read_notes(syllable.notes, pos)
  else
    self:fail("text-without-notes", start, "the text at the end has no parentheses after it")
    syllable.ends_word = true
  end
  syllable.target, syllable.controls, syllable.translation = nil, nil, nil
  syllable.after_translation, syllable.ignored_center = nil, nil
  self.score.syllables[#self.score.syllables + 1] = syllable
  return pos, syllable.ends_word
end

---------------------------------------------------------------------------
-- Notes

-- Where the notes of a parenthesis end. Returns the place of the ")", or nil and
-- the place of the next "(", if this comes first.
function Reader:notes_end(from)
  local text, i = self.text, from
  while true do
    i = text:find("[$%%()%[]", i)
    if not i then return nil end
    local char = text:sub(i, i)
    if char == ")" then return i
    elseif char == "(" then return nil, i
    elseif char == "$" then i = i + 2
    elseif char == "%" then
      i = text:find("[\n)]", i)
      if not i then return nil end
    else
      -- a value can have a "(", but not a ")"
      local value = not self.unclosed and text:match("^%[%a[%a%-]*:()", i)
      local stop = value and find_unescaped(text, "%])", value)
      if value and not stop then self.unclosed = true end -- there is none until the end of the file
      i = stop or i + 1
    end
  end
end

-- Reads "(...)" into the list. Returns the place after it and whether a word ends.
function Reader:read_notes(list, pos)
  local text = self.text
  local stop, other = self:notes_end(pos + 1)
  if stop then
    self:split_notes(list, pos + 1, stop - 1)
    local after = text:match("^%s*()", stop + 1)
    return after, after > stop + 1 or after > #text
  end
  self:fail("not-closed", pos, "the '(' has no ')'")
  -- the notes go until the last space before the next "(", or the end of the line
  local last = other and (text:sub(pos + 1, other - 1):match("^.*()%s") or other - pos)
    or (text:find("\n", pos, true) or #text + 1) - pos
  stop = pos + last -- the first character that does not belong to the notes
  local notes = text:sub(pos + 1, stop - 1):match("^.*%S") or ""
  self:split_notes(list, pos + 1, pos + #notes)
  local after = text:match("^%s*()", stop)
  return after, after > stop or after > #text
end

-- "|" separates the notes and the lines of NABC, in turn.
function Reader:split_notes(list, from, last)
  local s, base = self.text:sub(from, last), from - 1
  local lines = self.score.nabc_lines
  local turn = 0
  while true do
    local stop = find_unescaped(s, "|", from - base)
    stop = stop and stop + base or last + 1
    if stop <= last and lines == 0 then
      self:fail("nabc-without-header", stop, "there is a '|' in the notes, but no header 'nabc-lines'")
      self.score.nabc_lines, lines = 1, 1
    end
    if turn == 0 then
      local count = #list
      self:read_figures(list, from, stop - 1)
      if #list == count and stop <= last then
        self:warn("empty-figure", stop, "there are no notes before this '|'; its neumes have an empty place of their own")
        list[#list + 1] = self:at({ type = "empty", source = "" }, stop)
      end
    elseif stop > from then
      local nabc = self.text:sub(from, stop - 1)
      self:warn("nabc-ignored", from, "the neumes %s of NABC are not engraved", quote(nabc))
      list[#list + 1] = self:at({ type = "nabc", voice = turn, text = nabc, source = nabc }, from)
    end
    if stop > last then break end
    turn = (turn + 1) % (lines + 1)
    from = stop + 1
  end
  self:not_closed("autofuse")
end

local shapes = {
  v = "virga", V = "virga-reversa", s = "stropha", o = "oriscus", O = "oriscus-scapus", w = "quilisma",
  W = "quilisma-quadratum", q = "quadratum", ["="] = "linea", R = "linea-punctum",
  -- only right after the letter; without a modifier: punctum and punctum-inclinatum
  vv = "bivirga", VV = "bivirga", vvv = "trivirga", VVV = "trivirga", ss = "distropha", sss = "tristropha",
}
local accidentals = { x = "flat", X = "flat", ["#"] = "sharp", y = "natural", Y = "natural" }
local liquescences = { ["~"] = "deminutus", ["<"] = "auctus-ascendens", [">"] = "auctus-descendens" }
local signs = {
  ["1"] = "accentus", ["2"] = "accentus-reversus", ["3"] = "circulus", ["4"] = "semicirculus",
  ["5"] = "semicirculus-reversus", ["6"] = "musica-ficta-flat", ["7"] = "musica-ficta-natural",
  ["8"] = "musica-ficta-sharp",
}
local leans = { ["0"] = "descending", ["1"] = "ascending", ["2"] = "unison" }
local places = { ["0"] = "below", ["1"] = "above" }
local sizes = { ["3"] = "left", ["4"] = "center", ["5"] = "right" }
local spaces = { { "/0", "half" }, { "/!", "joined" }, { "//", "medium" }, { "/", "small" }, { " ", "large" } }

-- The attributes. attach: the sign belongs to what comes before it ("note": only
-- to a note); without it, the attribute is an item. group: only one of them for each
-- item. key: what cannot be open twice.
-- values: patterns; no list means any text. tex: true if the value is TeX code,
-- "text" if it is a text for TeX, false if TeX never sees it. Without tex, the value
-- has lengths, which can have TeX commands.
local shift = { "^[01];", "^[01]{$", "^[01]}$" }
local slur = { "^[012];[^,]+,.+$", "^[012]{$", "^[012]}$" }
local position = { "^:?{$", "^:?}$", "^:m?{?$", "^:[ou]?[lh]{?$", "^:m?[+-][^{]+{?$", "^:[ou]?[lh][+-][^{]+{?$" }
local ledger = { "^[01]$", "^}$", "^[^;{]+;.+$", "^[^;{]+{.+$" }
local attributes = {
  cs = { attach = true, group = "choral", tex = "text" }, cn = { attach = true, group = "choral", tex = false },
  shape = { attach = true, group = "shape", tex = false }, nv = { attach = true, tex = true },
  gv = { tex = true }, ev = { tex = true },
  alt = { tex = "text" }, ["alt-l"] = { tex = "text" }, ["alt-c"] = { tex = "text" }, ["alt-r"] = { tex = "text" },
  ob = { attach = true, values = shift, key = "overbrace" }, ocb = { attach = true, values = shift, key = "overbrace" },
  ocba = { attach = true, values = shift, key = "overbrace" }, ub = { attach = true, values = shift, key = "ub" },
  oslur = { attach = "note", values = slur, key = "oslur" }, uslur = { attach = "note", values = slur, key = "uslur" },
  oh = { attach = "note", values = position, key = "oh" }, uh = { attach = "note", values = position, key = "uh" },
  oll = { attach = true, values = ledger, key = "oll" }, ull = { attach = true, values = ledger, key = "ull" },
  hl = { attach = true, values = { "^[01]$" } }, ll = { attach = true, values = { "^[01]$" } },
}
-- The macros, with a digit, and whether they belong to a note. The manual has the
-- digits 0 to 9; the scanner does not take 0.
local macros = { nm = true, gm = false, em = false, altm = false }

local pitched = { note = true, accidental = true }
local marked = { note = true, accidental = true, bar = true }

-- Steps from the bottom line, which is d. There is no letter o.
local function staff_position(letter)
  return letter == "p" and 11 or letter:byte() - 100
end

-- The figures between two "|": clefs, notes, bars and so on.
function Reader:read_figures(list, from, last)
  local s = self.text:sub(from, last)
  local base = from - 1
  local i = 1
  local current -- the item that takes the signs
  local first, final -- where it begins, and ends with its signs
  local row = {} -- the notes without anything between them, up to the current one
  local isolated = 0 -- how many free episemas follow the current note
  local shaped = {} -- how the shape of a note was given
  local top = 2 * (self.score.staff_lines - 1)

  local function set_source()
    if final then current.source, final = s:sub(first, final), nil end
  end

  -- a new item; loose: the signs after it still belong to the item before
  local function push(item, size, loose)
    set_source()
    item.source = s:sub(i, i + size - 1)
    self:at(item, base + i)
    if marked[item.type] then item.marks = {} end
    list[#list + 1] = item
    if not loose then
      if item.type == "note" then row[#row + 1] = item else row = {} end
      if item.type == "note" or item.type == "bar" then isolated = 0 end
      current, first = item, i
    end
    i = i + size
    return item
  end

  -- goes on after a sign of the current item
  local function advance(size)
    i = i + size
    if current and list[#list] == current then final = i - 1 end
  end

  -- something that cannot be used, with its own diagnostic
  local function reject(size, code, message, ...)
    self:fail(code, base + i, message, ...)
    push({ type = "unknown" }, size, true)
  end

  -- Can the current item have this sign? If not, reports it.
  local function carries(size, kinds, what)
    if current and (not kinds or kinds[current.type]) then return true end
    reject(size, "mark-without-note", "%s has no %s before it", quote(s:sub(i, i + size - 1)), what or "note")
  end

  local function mark(target, sign, size)
    sign.source = s:sub(i, i + size - 1)
    target.marks = target.marks or {}
    target.marks[#target.marks + 1] = self:at(sign, base + i)
  end

  local function conflict(message, ...) self:warn("conflicting-marks", base + i, message, ...) end

  -- how many marks of this type the current item has
  local function count_marks(kind)
    local count = 0
    for _, sign in ipairs(current.marks) do
      if sign.type == kind then count = count + 1 end
    end
    return count
  end

  -- The new sign takes the place of those that the test finds.
  local function replace(source, test)
    for k = #(current.marks or {}), 1, -1 do
      if test(current.marks[k]) then
        conflict("%s takes the place of %s", quote(source), quote(current.marks[k].source))
        table.remove(current.marks, k)
      end
    end
  end

  local function check_range(name, value)
    if value > top + 3 then
      self:fail("out-of-range", base + i, "a staff of %d lines has no note '%s'", self.score.staff_lines, name)
    end
  end

  local function read_note()
    local prefix, letter = s:match("^([-@]?)(%a)", i)
    local after = i + #prefix + 1
    local item = { type = "note", pitch = letter:lower(), shape = "punctum" }
    item.position = staff_position(item.pitch)
    if prefix == "-" then item.initio_debilis = true elseif prefix == "@" then item.fused = true end
    if letter ~= item.pitch then
      item.shape = "punctum-inclinatum"
      item.lean = leans[s:sub(after, after)]
    end
    if item.lean then
      shaped[item] = s:sub(after - 1, after)
      after = after + 1
    elseif prefix == "" then
      local double = s:match("^vvv?", after) or s:match("^VVV?", after) or s:match("^sss?", after)
      if double then
        item.shape, shaped[item] = shapes[double], double
        after = after + #double
      end
    end
    check_range(letter, item.position)
    self.noted = true -- since the last "[["
    push(item, after - i)
  end

  local function read_clef(prefix, letter, flat, line)
    local size = #prefix + #letter + #flat + 1
    line = math.tointeger(tonumber(line))
    if line > self.score.staff_lines then
      self:fail("out-of-range", base + i, "a staff of %d lines has no line %d for a clef", self.score.staff_lines, line)
    end
    local clef = { type = "clef", clef = letter, staff_line = line, flat = flat ~= "" }
    if prefix == "" then
      push(clef, size)
    elseif current and current.type == "clef" and not current.linked then
      clef.type = nil
      current.linked = self:at(clef, base + i)
      advance(size)
    else
      reject(size, "mark-without-note", "%s must follow one other clef", quote(s:sub(i, i + size - 1)))
    end
  end

  -- Returns whether the character begins a bar.
  local function read_bar(char)
    local item, size = { type = "bar" }, 1
    if char == "`" or char == "," then
      local number = char == "," and s:match("^[1-8]", i + 1)
      local options = number or s:match("^0%?", i + 1) or s:match("^%?0", i + 1) or s:match("^[0?]", i + 1) or ""
      item.bar = number and "dominican(" .. number .. ")" or char == "," and "minima" or "virgula"
      item.high, item.parentheses = options:find("0", 1, true) and true, options:find("?", 1, true) and true
      size = 1 + #options
    elseif char == "^" then
      item.bar, item.high = "minimis", s:sub(i + 1, i + 1) == "0" or nil
      size = item.high and 2 or 1
    elseif char == ";" then
      local number = s:match("^[1-8]", i + 1)
      item.bar = number and "dominican(" .. number .. ")" or "minor"
      size = number and 2 or 1
    elseif char == ":" then
      local second = s:match("^[:?]", i + 1)
      item.bar = second == ":" and "finalis" or second and "maior-dotted" or "maior"
      size = second and 2 or 1
    else
      return false
    end
    local number = tonumber(item.bar:match("%d"))
    if number and number > top then
      self:fail("out-of-range", base + i, "a staff of %d lines has no Dominican bar %d", self.score.staff_lines, number)
    end
    push(item, size)
    return true
  end

  local function read_space()
    local size = s:sub(i, i) == "!" and 1 or 0
    local no_break = size == 1 or nil
    local factor, after = s:match("^/%[(%-?[%d.]+)%]()", i + size)
    if factor and tonumber(factor) then
      push({ type = "space", space = "custom", factor = tonumber(factor), no_break = no_break }, after - i)
      return true
    end
    for _, entry in ipairs(spaces) do
      local text, name = entry[1], entry[2]
      if s:sub(i + size, i + size + #text - 1) == text then
        -- "//[2]" is a "/" and a space of its own size
        if name == "medium" and s:find("^%[", i + size + 2) then text, name = "/", "small" end
        push({ type = "space", space = name, no_break = no_break }, size + #text)
        return true
      end
    end
    if no_break and i < #s then
      push({ type = "space", space = "zero", no_break = true }, 1)
      return true
    end
    return false
  end

  -- An accidental and the shapes of notes take the place of each other.
  local function set_shape(size, source, fields)
    if not carries(size, pitched) then return end
    if shaped[current] then
      conflict("%s takes the place of %s", quote(source), quote(shaped[current]))
    end
    shaped[current] = source
    current.shape, current.lean, current.accidental, current.soft, current.parentheses = nil, nil, nil, nil, nil
    for key, value in pairs(fields) do current[key] = value end
    advance(size)
  end

  local function set_liquescence(char)
    if not carries(1, pitched) then return end
    if current.liquescence then conflict("'%s' takes the place of another liquescence", char) end
    current.liquescence = liquescences[char]
    advance(1)
  end

  local function read_episema()
    local digits = s:match("^_([0-5]*)", i)
    local size = 1 + #digits
    if not carries(size, marked, "note or bar") then return end
    local sign = { type = "episema" }
    for digit in digits:gmatch(".") do
      local field = places[digit] and "place" or sizes[digit] and "size" or "no_bridge"
      local value = places[digit] or sizes[digit] or true
      if sign[field] and sign[field] ~= value then
        conflict("in %s only the last '%s' counts", quote("_" .. digits), field)
      end
      sign[field] = value
    end
    local target = current
    if sign.place then
      if isolated > 0 then
        return reject(size, "bad-episema", "%s cannot follow an episema without a place", quote("_" .. digits))
      end
    else
      if isolated > 0 then
        -- in "ab__" the second one belongs to a. Only notes in a row count.
        target = row[#row - isolated]
        if not target then
          return reject(size, "bad-episema", "there are more episemas than notes for them")
        end
      end
      isolated = isolated + 1
    end
    mark(target, sign, size)
    advance(size)
  end

  -- ' and . with a place, and r1 to r8
  local function read_sign(char)
    local digit = s:match(char == "r" and "^[1-8]" or "^[01]", i + 1)
    local size = digit and 2 or 1
    if not carries(size, char == "r" and pitched or marked, char ~= "r" and "note or bar") then return end
    if char == "r" then
      replace("r" .. digit, function(sign) return sign.type == "sign" end)
      mark(current, { type = "sign", sign = signs[digit] }, size)
    else
      local kind, limit = "ictus", 1
      if char == "." then kind, limit = "mora", 2 end
      if count_marks(kind) == limit then
        conflict("%s is ignored: a note has no more than %d", quote(s:sub(i, i + size - 1)), limit)
      else
        mark(current, { type = kind, place = places[digit] }, size)
      end
    end
    advance(size)
  end

  local function read_line_break(char)
    local sign = s:match("^[+-]", i + 1)
    local item = { type = "line-break", ragged = char == "Z" }
    if sign then item.custos = sign == "+" end
    push(item, sign and 2 or 1)
  end

  -- Pairs that are items themselves
  local function pair(kind, tag, name, size)
    if self[kind](self, tag, name, base + i) then
      push({ type = kind, tag = tag }, size)
    else
      push({ type = "unknown" }, size, true)
    end
  end

  local function read_attribute()
    local stop = find_unescaped(s, "%]", i + 1)
    if not stop then
      return reject(#s - i + 1, "not-closed", "the '[' in the notes has no ']'")
    end
    local size = stop - i + 1
    local source = s:sub(i, stop)
    local body = source:sub(2, -2)
    if body == "nocustos" then return push({ type = "no-custos" }, size) end

    local macro, number = body:match("^(%a+)(%d)$")
    if macro and macros[macro] ~= nil then
      if macros[macro] and not carries(size) then return end
      if self.macros[number] then
        self:warn("tex-ignored", base + i, "the TeX code of the macro %s is not executed", quote(source))
      else
        self:fail("undefined-macro", base + i, "there is no header 'def-m%s' for %s", number, quote(source))
      end
      local attribute = { type = "attribute", name = macro, value = number, tex = true }
      if not macros[macro] then return push(attribute, size) end
      mark(current, attribute, size)
      return advance(size)
    end

    local name, value = body:match("^(%a[%a%-]*)(.*)$")
    local spec = attributes[name]
    -- [oh{] and [oh}] need no colon
    if not spec or value:sub(1, 1) ~= ":" and spec.values ~= position then
      return reject(size, "unknown-attribute", "there is no attribute %s", quote(source))
    end
    if spec.values then
      local tested = spec.values == position and value or value:sub(2)
      local good = tested ~= ":"
      if good then
        good = false
        for _, pattern in ipairs(spec.values) do good = good or tested:find(pattern) ~= nil end
      end
      if not good then
        return reject(size, "bad-attribute", "the value of %s cannot be read", quote(source))
      end
    end
    value = value:gsub("^:", "")
    local range
    if spec.key then
      -- the long form of a ledger line has the "{" in the middle
      if value:find("}$") then range = "close"
      elseif value:find("{$") or spec.values == ledger and value:find("^[^;{]+{") then range = "open" end
    end
    -- the pairs of [oh:...] and all long ledger lines stand between the notes
    local loose = spec.values == position and range ~= nil
    local attach = spec.attach and not loose and not (spec.values == ledger and not value:find("^[01]$"))
    if attach and not carries(size, spec.attach == "note" and pitched, spec.attach == "note" and "note" or "note or other sign") then
      return
    end
    if range and not self[range](self, spec.key, "[" .. name .. "]", base + i) then
      return push({ type = "unknown" }, size, true)
    end
    value = unescape(value)
    local tex = spec.tex
    if tex == "text" then tex = has_tex(value)
    elseif tex == nil then tex = value:find("\\", 1, true) and true end
    if tex then
      self:warn("tex-ignored", base + i, "the TeX code in %s is not executed", quote(source))
    end
    local attribute = { type = "attribute", name = name, value = value, range = range, tex = tex or nil }
    if not attach then return push(attribute, size, loose) end
    if spec.group then
      replace(source, function(sign) return sign.type == "attribute" and (attributes[sign.name] or {}).group == spec.group end)
    end
    mark(current, attribute, size)
    advance(size)
  end

  -- One diagnostic for all the characters in a row that begin nothing
  local function read_unknown()
    local after = s:match("^.[^\n\t a-sv-zA-PRV-Z@`^,;:/!<>%[%]{}'._~=#%%%-]*()", i)
    reject(after - i, "unknown-character", "%s has no meaning in the notes", quote(s:sub(i, after - 1)))
  end

  while i <= #s do
    local char = s:sub(i, i)
    local two = s:sub(i, i + 1)
    local prefix, letter, flat, line = s:match("^(@?)([cf])(b?)([1-5])", i)
    if char == "\n" or char == "\t" then
      i = i + 1
    elseif char == "%" then
      i = self:comment(base + i, last) - base
    elseif line then
      read_clef(prefix, letter, flat, line)
    elseif s:find("^[a-np]%+", i) then
      local item = { type = "custos", pitch = char, position = staff_position(char) }
      check_range(char, item.position)
      self.noted = true -- a custos has a height, as Gregorio needs for the brackets
      push(item, 2)
    elseif s:find("^[-@]?[a-npA-NP]", i) then
      read_note()
    elseif two == "z0" then
      push({ type = "custos" }, 2)
    elseif char == "z" or char == "Z" then
      read_line_break(char)
    elseif read_bar(char) or (char == "/" or char == "!" or char == " ") and read_space() then
      goto continue -- they have read it
    elseif s:find("^<nlba>", i) then
      pair("open", "nlba", "<nlba>", 6)
    elseif s:find("^</nlba>", i) then
      pair("close", "nlba", "<nlba>", 7)
    elseif two == "@[" then
      pair("open", "autofuse", "@[", 2)
    elseif two == "[[" then
      pair("open", "bracket", "[[", 2)
      self.noted = false
    elseif two == "]]" and (self.opened.bracket or not self.opened.autofuse) then
      if self.opened.bracket and not self.noted then
        self:fail("mark-without-note", base + i, "there is no note between '[[' and ']]'")
      end
      pair("close", "bracket", "[[", 2)
    elseif char == "]" then
      pair("close", "autofuse", "@[", 1)
    elseif char == "{" then
      pair("open", "zero-width", "{", 1)
    elseif char == "}" then
      pair("close", "zero-width", "{", 1)
    elseif char == "[" then
      read_attribute()
    elseif two == "r0" then
      if current and pitched[current.type] then current.hollow = true end
      set_shape(2, two, { type = "note", shape = "linea-punctum" })
    elseif char == "r" and not s:find("^[1-8]", i + 1) then
      if carries(1, pitched) then
        current.hollow = true
        advance(1)
      end
    elseif char == "r" or char == "'" or char == "." then
      read_sign(char)
    elseif char == "_" then
      read_episema()
    elseif liquescences[char] then
      set_liquescence(char)
    elseif accidentals[char] then
      local source = s:match("^##", i) or s:match("^[x#y]%?", i) or char
      set_shape(#source, source, {
        type = "accidental", accidental = accidentals[char],
        soft = (source == "##" or char == "X" or char == "Y") or nil, parentheses = source:sub(2) == "?" or nil,
      })
    elseif shapes[char] then
      local source = s:match("^[oO][01]", i) or char
      set_shape(#source, source, { type = "note", shape = shapes[char], lean = leans[source:sub(2)] })
    else
      read_unknown()
    end
    ::continue::
  end
  set_source()
end

---------------------------------------------------------------------------

-- text: the content of a .gabc file. file: its name, for the places.
function M.read(text, file)
  local score = {
    file = file or "?", headers = {}, staff_lines = 4, nabc_lines = 0, syllables = {}, comments = {}, diagnostics = {},
  }
  local reader = setmetatable({
    score = score, file = score.file, comments = score.comments, diagnostics = score.diagnostics,
    opened = {}, macros = {},
  }, Reader)
  if reader:load(text) then
    local blank = not reader.text:find("%S")
    if not blank then
      local pos, new_word = reader:read_headers(), true
      while pos <= #reader.text do pos, new_word = reader:read_syllable(pos, new_word) end
    end
    local keys = {}
    for key in pairs(reader.opened) do keys[#keys + 1] = key end
    for _, key in ipairs(keys) do reader:not_closed(key) end
    local last = score.syllables[#score.syllables]
    if last then
      last.ends_word = true
    else
      reader:fail("empty-score", #reader.text + 1, blank and "the file is empty" or "there are no syllables after the header")
    end
  end
  table.sort(score.diagnostics, function(a, b)
    if a.line ~= b.line then return a.line < b.line end
    if a.column ~= b.column then return a.column < b.column end
    return a.order < b.order
  end)
  for _, diagnostic in ipairs(score.diagnostics) do diagnostic.order = nil end
  return score
end

return M
