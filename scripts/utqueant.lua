#!/usr/bin/env texlua
-- utqueant: checks music files and converts them to LaTeX code for the package utqueant.
-- Part of uTqueanT. Copyright (C) 2026 Laercio de Sousa.
-- SPDX-License-Identifier: GPL-3.0-or-later

local windows = os.type == "windows"
local function slashes(path) return windows and path:gsub("\\", "/") or path end

-- The modules are in ../lua, next to this script, or where TeX finds them.
local function folder(path) return path:match("^.*/") or "" end
local function link_target(path) -- where a symbolic link leads, in the end
  for _ = 1, 40 do
    local target = lfs.symlinkattributes(path, "mode") == "link" and lfs.symlinkattributes(path, "target")
    if not target then break end
    path = target:sub(1, 1) == "/" and target or folder(path) .. target
  end
  return path
end
local modules = folder(link_target(slashes(arg[0]))) .. "../lua/"
if lfs.isfile(modules .. "utqueant/convert.lua") then
  package.path = modules .. "?.lua;" .. package.path
else
  kpse.set_program_name("luatex")
  table.insert(package.searchers, 2, function(name)
    local path = kpse.find_file((name:gsub("%.", "/")), "lua")
    return path and loadfile(path) or nil
  end)
end
local gabc = require("utqueant.gabc")
local transcribe = require("utqueant.transcribe")
local convert = require("utqueant.convert")
local json = require("utqueant.json")
local messages = require("utqueant.messages")
local sha256 = require("utqueant.sha256")

local help = [[
Usage: utqueant check FILE [options]
       utqueant convert FILE [-o OUTPUT] [options]

check    reads a music file and says what is wrong or not supported in it
convert  writes it as LaTeX code, for \utqscore of the package utqueant

FILE is a GABC file (.gabc).

Options:
  -o, --output OUTPUT   convert: the file to write; by default FILE with .utq.tex
                        instead of .gabc
  --language LANGUAGE   convert: write lyric-language=LANGUAGE in the score; by default
                        the document decides
  --breaks respect|auto keep the line breaks of the source (the default) or leave them out
  --hollow-notes ignore|additional
                        ignore hollow puncta (the default) or transcribe them as
                        additional notes (function=additional)
  --report REPORT       write a JSON report with all the messages
  --info                show the messages of the severity 'info' too, not only their number
  --force               overwrite an OUTPUT that was changed by hand or that utqueant did
                        not write, or a REPORT that is no report
  -h, --help            show this text
  --version             show the version

A name that begins with '-' goes after '--'.

Exit status: 0 if there are no errors, also with warnings; 1 if the source has errors,
and then nothing is converted; 2 for a wrong command; 3 if a file could not be read or
written, or would be overwritten without --force.
]]

local SOURCE, USAGE, FILES = 1, 2, 3

local clean = messages.printable

local function say(message, ...) io.stderr:write(clean(message:format(...)), "\n") end

local function stop(code, message, ...)
  say("utqueant: " .. message, ...)
  if code == USAGE then io.stderr:write("Try 'utqueant --help'.\n") end
  os.exit(code)
end

---------------------------------------------------------------------------
-- The command line

local options = { -- a value, or true for an option without one; only: the subcommand
  ["--output"] = { "output", "a file name", only = "convert" },
  ["--language"] = { "language", "a language", only = "convert" },
  ["--breaks"] = { "breaks", "'respect' or 'auto'" },
  ["--hollow-notes"] = { "hollow_notes", "'ignore' or 'additional'" },
  ["--report"] = { "report", "a file name" },
  ["--info"] = { "info" },
  ["--force"] = { "force" },
}
options["-o"] = options["--output"]

local function read_arguments()
  local given, names, plain = {}, {}, false
  local i = 1
  while arg[i] do
    local item = arg[i]
    if plain or item:sub(1, 1) ~= "-" then
      names[#names + 1] = item
    elseif item == "--" then
      plain = true
    elseif item == "-" then
      stop(USAGE, "'-' is not supported: give the names of the files")
    elseif item == "-h" or item == "--help" then
      io.write(help)
      os.exit(0)
    elseif item == "--version" then
      io.write("utqueant ", convert.version, "\n")
      os.exit(0)
    else
      local name, value = item:match("^(%-%-[^=]*)=(.*)$")
      name = name or item
      local option = options[name] or stop(USAGE, "unknown option '%s'", name)
      local field, what = option[1], option[2]
      if given[field] then stop(USAGE, "the option '%s' is given twice", name) end
      if not what then
        if value then stop(USAGE, "the option '%s' takes no value", name) end
        value = true
      elseif not value then
        i = i + 1
        value = arg[i]
        if value and value:sub(1, 1) == "-" then value = nil end
      end
      if not value or value == "" then stop(USAGE, "the option '%s' needs %s", name, what) end
      given[field] = value
      given[#given + 1] = { name, option.only }
    end
    i = i + 1
  end
  local command = table.remove(names, 1)
  if not command then stop(USAGE, "a subcommand is missing: check or convert") end
  if command ~= "check" and command ~= "convert" then
    stop(USAGE, "unknown subcommand '%s': it must be check or convert", command)
  end
  for _, option in ipairs(given) do
    if option[2] and option[2] ~= command then stop(USAGE, "the option '%s' is only for %s", option[1], option[2]) end
  end
  if not names[1] then stop(USAGE, "the name of the music file is missing") end
  if names[2] then stop(USAGE, "one file at a time: '%s' is one too many", names[2]) end
  if given.breaks and given.breaks ~= "respect" and given.breaks ~= "auto" then
    stop(USAGE, "--breaks must be 'respect' or 'auto', not '%s'", given.breaks)
  end
  if given.hollow_notes and given.hollow_notes ~= "ignore" and given.hollow_notes ~= "additional" then
    stop(USAGE, "--hollow-notes must be 'ignore' or 'additional', not '%s'", given.hollow_notes)
  end
  if given.language and not given.language:find("^%a[%w-]*$") then
    stop(USAGE, "'%s' cannot be the name of a language", given.language)
  end
  given.breaks = given.breaks or "respect"
  given.hollow_notes = given.hollow_notes or "ignore"
  for _, field in ipairs { "output", "report" } do given[field] = given[field] and slashes(given[field]) end
  return command, slashes(names[1]), given
end

---------------------------------------------------------------------------
-- Files

local function read_file(path)
  local file, message = io.open(path, "rb")
  if not file then return nil, message end
  local text
  text, message = file:read("a") -- nil for a folder
  file:close()
  return text, message
end

-- The place of a file without any link in the path to its folder, or nil if there is no
-- such folder. The name is the last part, as it was given.
local function place(path)
  local here = lfs.currentdir()
  local name = path:match("[^/]*$")
  if name ~= path and not lfs.chdir(folder(path)) then return nil end
  local found = slashes(lfs.currentdir())
  lfs.chdir(here)
  return found:gsub("/$", "") .. "/" .. name
end

local function same_file(first, second)
  local a, b = place(first), place(second)
  if a and a == b then return true end
  a, b = lfs.attributes(first), lfs.attributes(second)
  return a and b and a.ino ~= 0 and a.ino == b.ino and a.dev == b.dev
end

-- The path from the folder of a file to another file; both folders exist. If they have
-- nothing in common but the root, it would be an absolute path in disguise, so only the
-- name is given.
local function relative(from, to)
  local lists = { {}, {} }
  for i, path in ipairs { from, to } do
    for part in place(path):gmatch("[^/]+") do lists[i][#lists[i] + 1] = part end
  end
  from, to = lists[1], lists[2]
  local common = 0
  while common < #from - 1 and common < #to - 1 and from[common + 1] == to[common + 1] do common = common + 1 end
  if common == 0 then return to[#to] end
  return ("../"):rep(#from - 1 - common) .. table.concat(to, "/", common + 1)
end

-- Writes a file as a whole or not at all: a failure leaves the file that is there. For
-- this the text goes first to a new file beside it. Returns true, or nil and a message.
local function write_file(path, text)
  local new, count = path .. ".new", 0
  while lfs.symlinkattributes(new, "mode") do
    count = count + 1
    new = path .. ".new" .. count
  end
  local file, message = io.open(new, "wb")
  if not file then return nil, message end
  local good, problem = file:write(text)
  local closed, second = file:close() -- what is still in memory is written here
  if good and closed then
    good, problem = os.rename(new, path)
    if good then return true end
  end
  os.remove(new)
  return nil, problem or second
end

-- Why a file must not be written, or nil. examine(text) says what is against writing
-- over a file with this text.
local function refusal(path, source, force, examine)
  if same_file(path, source) then return "it is the source" end
  if not place(path) then return "there is no folder '" .. folder(path) .. "'" end
  local mode = lfs.symlinkattributes(path, "mode")
  if not mode then return end
  if mode == "link" then return "it is a symbolic link; give the name of the file itself" end
  if mode ~= "file" then return "it is not an ordinary file" end
  if not lfs.attributes(path, "permissions"):find("w") then return "it is read-only" end
  local file = io.open(path, "r+b") -- nothing is written, but it must be possible
  if not file then return "it cannot be changed" end
  file:close()
  if force then return end
  local text, message = read_file(path)
  local reason = message
  if text then reason = examine(text) end
  return reason and reason .. "; use --force to overwrite it, or give another name"
end

local states = { changed = "it was changed by hand", other = "utqueant did not write it" }
local function output_kind(text) return states[convert.examine(text)] end
local function report_kind(text)
  if not (text:find("^{") and text:find('"generator":"utqueant ', 1, true)) then return "it is not a report of utqueant" end
end

---------------------------------------------------------------------------

local command, source, given = read_arguments()

local extension = source:match("%.([^./]+)$") or ""
if extension:lower() ~= "gabc" then
  stop(USAGE, "the type of '%s' is not known: only GABC files, with the extension .gabc, are supported", source)
end
local text, problem = read_file(source)
if not text then stop(FILES, "'%s' cannot be read: %s", source, problem) end

local output = command == "convert" and (given.output or source:sub(1, -#extension - 2) .. ".utq.tex")
if output and given.report and same_file(output, given.report) then
  stop(USAGE, "the output and the report cannot be the same file, '%s'", output)
end
local reason = given.report and refusal(given.report, source, given.force, report_kind)
if reason then stop(FILES, "the report '%s' is not written: %s", given.report, reason) end

local result = transcribe.read(gabc.read(text, clean(source)), {
  breaks = given.breaks, hollow_notes = given.hollow_notes,
})
local counts = messages.counts(result.diagnostics)
for _, d in ipairs(result.diagnostics) do
  if d.severity ~= "info" or given.info then say("%s", messages.line(d)) end
end
say("%s: %s%s", source, messages.summary(counts), counts.info > 0 and not given.info and " (--info shows them)" or "")

local hash = sha256(text)
local status = counts.error > 0 and SOURCE or 0
local written = false
if output then
  reason = "the source has errors"
  if status == 0 then
    reason = refusal(output, source, given.force, output_kind)
    if not reason then
      written, reason = write_file(output, convert.write(result, {
        source = clean(relative(output, source)), sha256 = hash,
        breaks = given.breaks, hollow_notes = given.hollow_notes, language = given.language,
      }))
    end
    if not written then status = FILES end
  end
  if written then say("utqueant: '%s' is written", output) else say("utqueant: '%s' is not written: %s", output, reason) end
end

-- The report comes last, because it says whether the output was written
if given.report then
  local good, problem = write_file(given.report, json.encode {
    version = 1, generator = "utqueant " .. convert.version, command = command,
    source = clean(source), type = "gabc", sha256 = hash,
    options = { breaks = given.breaks, ["hollow-notes"] = given.hollow_notes, language = given.language },
    output = written and clean(output) or nil, counts = counts, diagnostics = result.diagnostics,
  } .. "\n")
  if not good then stop(FILES, "the report '%s' is not written: %s", given.report, problem) end
end
os.exit(status)
