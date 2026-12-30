-- utqueant/convert.lua: writes the elements of a score as LaTeX code.
-- Part of uTqueanT. Copyright (C) 2026 Laercio de Sousa.
-- SPDX-License-Identifier: GPL-3.0-or-later

--
-- The code has the commands of section 2.2 of the specification, and the form of
-- section 2.1. The elements come from transcribe.lua. No TeX calls and no files here:
-- scripts/utqueant.lua reads and writes them. The direct inclusion of a source gives
-- M.commands to TeX, so that both ways are the same.

local sha256 = require("utqueant.sha256")

local M = {}

M.version = "0.1.0" -- that of utqueant.sty
M.format = 1        -- see \utqsource there

---------------------------------------------------------------------------
-- Texts
--
-- A text of a source is literal. These characters are special for TeX, or the TeX
-- ligatures of a font would change them. All others mean themselves, because
-- \utqsource gives them the category codes of plain LaTeX.
local escapes = {
  ["\\"] = "\\textbackslash{}", ["{"] = "\\{", ["}"] = "\\}", ["$"] = "\\$", ["&"] = "\\&", ["#"] = "\\#",
  ["^"] = "\\textasciicircum{}", ["_"] = "\\_", ["~"] = "\\textasciitilde{}", ["%"] = "\\%",
  ['"'] = "\\textquotedbl{}", ["'"] = "\\textquotesingle{}", ["`"] = "\\textasciigrave{}",
}
-- These pairs would become one character. With HarfBuzz this includes the quotes, also
-- by the commands above.
local joined = {}
for _, pair in ipairs { "--", ",,", "<<", ">>", "''", "``", "!`", "?`" } do joined[pair] = true end

local styles = { { "italic", "\\textit{" }, { "bold", "\\textbf{" }, { "smallcaps", "\\textsc{" }, { "typewriter", "\\texttt{" } }
local elisions = {
  tie = "~",
  undertie = "\\utqundertie{}",
  overtie = "\\utqovertie{}",
  doubletie = "\\utqdoubletie{}",
}

-- The argument of \utqsyllable. A style that goes on is opened only once, so that
-- the centre and the boxes in it do not divide it. The brackets of the centre are outside
-- a style that begins or ends there, because LaTeX looks at the last letter in it.
function M.text(element)
  local out, before = {}, nil
  local opened, closing = "", ""
  local centre = false
  for _, run in ipairs(element.text) do
    local commands, count = {}, 0
    for _, style in ipairs(styles) do
      if run[style[1]] then
        count = count + 1
        commands[count] = style[2]
      end
    end
    local wanted = table.concat(commands)
    local changed = wanted ~= opened
    if changed then out[#out + 1] = closing end
    if centre and not run.centre then out[#out + 1] = "]" end
    if run.centre and not centre then out[#out + 1] = "[" end
    centre = run.centre
    if changed then
      out[#out + 1] = wanted
      opened, closing = wanted, ("}"):rep(count)
    end
    if run.sign then
      out[#out + 1] = "\\utqsign{" .. run.sign .. "}"
      before = nil
    elseif run.elision then
      out[#out + 1] = (elisions[run.elision] or "~"):rep(#run.text)
      before = nil
    else
      if run.boxed then out[#out + 1] = "\\mbox{" end
      for _, code in utf8.codes(run.text) do
        local char = utf8.char(code)
        if before and joined[before .. char] then out[#out + 1] = "\\kern0pt " end
        out[#out + 1] = escapes[char] or char
        before = char
      end
      if run.boxed then out[#out + 1] = "}" end
    end
  end
  out[#out + 1] = closing
  if centre then out[#out + 1] = "]" end
  if element.continues then out[#out + 1] = "-" end
  return table.concat(out)
end

-- The name of a file, for \utqsource: a \ before every character that is not a
-- letter, a digit or harmless, and before a space that TeX would leave out.
function M.file_name(name)
  name = name:gsub("%c", "?"):gsub("[^%w%-./_ \x80-\xff]", "\\%0")
  return (name:gsub("^ ", "\\ "):gsub("  ", " \\ "):gsub("  ", " \\ "):gsub("([^\\]) $", "%1\\ "))
end

---------------------------------------------------------------------------
-- The file

-- The fields of the elements that are keys, in the order in which they are written, and
-- the one that is the argument
local keys = { "id", "clef", "staff", "note", "last", "bar", "function", "accent-group", "shape", "neume" }
local arguments = { note = "pitch", bar = "type", key = "key" }

local function command(element)
  local list = {}
  local function add(name, value) list[#list + 1] = name .. "=" .. value end
  for _, name in ipairs(keys) do
    local value = element[name] or name == "accent-group" and element.accent_group
    if value then add(name, value) end
  end
  if element.kind == "staff" and element.key ~= 0 then add("key", element.key) end
  if (element.stanza or 1) ~= 1 then add("stanza", element.stanza) end
  if element.justify == false then add("justify", "false") end
  add("origin", element.line .. ":" .. element.column)
  local argument = element.kind == "syllable" and M.text(element) or element[arguments[element.kind]]
  return ("  \\utq%s[%s]%s"):format(element.kind, table.concat(list, ", "), argument and "{" .. argument .. "}" or "")
end

-- The elements as commands, one in each line. They are for the category codes of plain
-- LaTeX.
function M.commands(elements)
  local lines = {}
  for i, element in ipairs(elements) do lines[i] = command(element) end
  return lines
end

local first_line = "%% uTqueanT score, format %d, written by utqueant %s from %s"
local hash_line = "%% body-sha256: %s"

-- A line that a comment can hold, whatever is in it
local function one_line(text) return (text:gsub("%c", " ")) end

-- result: that of transcribe.read. options:
--   source        the name of the source, relative to the file that is written
--   sha256        the SHA-256 of the source
--   breaks        the option of transcribe.read; for the reader of the file
--   hollow_notes  the hollow_notes option of transcribe.read, or nil for "ignore"
--   language      the lyric-language of the score, or nil for that of the document
function M.write(result, options)
  local head = {
    first_line:format(M.format, M.version, one_line(options.source)),
    "% To change the music, change the source and convert it again. If this file is",
    "% changed by hand, 'utqueant convert' overwrites it only with --force.",
  }
  local body = { ("%% options: breaks=%s"):format(options.breaks) }
  if options.hollow_notes and options.hollow_notes ~= "ignore" then
    body[1] = body[1] .. ", hollow-notes=" .. options.hollow_notes
  end
  if options.language then body[1] = body[1] .. ", language=" .. options.language end
  for _, header in ipairs(result.headers) do
    body[#body + 1] = ("%% header %s: %s"):format(one_line(header.name), one_line(header.value))
  end
  body[#body + 1] = "\\begin{utqueant}" .. (options.language and "[lyric-language=" .. options.language .. "]" or "")
  body[#body + 1] = ("  \\utqsource[format=%d, sha256=%s]{%s}"):format(M.format, options.sha256, M.file_name(options.source))
  table.move(M.commands(result.elements), 1, #result.elements, #body + 1, body)
  body[#body + 1] = "\\end{utqueant}\n"
  local before, after = table.concat(head, "\n") .. "\n", table.concat(body, "\n")
  return before .. hash_line:format(sha256(before .. after)) .. "\n" .. after
end

-- What a file is: "written" if M.write made it and nobody has changed it, "changed" if
-- somebody has, and "other" for any other file. The hash is that of everything but its
-- own line, with any ends of lines: see sha256.lua.
function M.examine(text)
  text = text:gsub("\r\n", "\n")
  if not text:find("^%% uTqueanT score, format %d+, written by utqueant ") then return "other" end
  local before, hash, after = text:match("^(.-\n)%% body%-sha256: (%x+)\n(.*)$")
  return hash and sha256(before .. after) == hash and "written" or "changed"
end

return M
