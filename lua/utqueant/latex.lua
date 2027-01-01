-- utqueant/latex.lua: the bridge between utqueant.sty and the engine.
-- Part of uTqueanT. Copyright (C) 2026 Laercio de Sousa.
-- SPDX-License-Identifier: GPL-3.0-or-later

local model = require("utqueant.model")
local bars = require("utqueant.bars")
local smufl = require("utqueant.smufl")
local layout = require("utqueant.layout")
local lyrics = require("utqueant.lyrics")
local signs = require("utqueant.signs")
local symbols = require("utqueant.symbols")
local render = require("utqueant.render")
local json = require("utqueant.json")
local alternative = require("utqueant.alternative")
local sha256 = require("utqueant.sha256")

local M = {}

local score, settings, systems, hyphens, part_names, pending
local upcoming -- the source of the next score, if TeX does not read it from a converted file
local reported = {} -- the sources with warnings that are in the log
local fonts = {}
local report = { version = 1, scores = {} }

local function origin()
  return ("%s:%d"):format((status.filename or "?"):gsub("^%./", ""), tex.inputlineno)
end

local function fail(where, message)
  tex.error("Package utqueant Error: " .. message .. (where and " (" .. where .. ")" or ""), {
    "The score was not typeset. Correct the input and run LuaLaTeX again.",
  })
end

local function warn(where, message)
  texio.write_nl("term and log", "Package utqueant Warning: " .. message .. (where and " (" .. where .. ")" or ""))
  texio.write_nl("term and log", "")
end

-- The place of an element. given: the key origin= of a converted score, with the line
-- and the column in its source.
local function place(given)
  local here = origin()
  if not given then return here end
  local line, column = given:match("^(%d+):(%d+)$")
  if not line then
    score:fail(here, "origin= must be the line and the column in the source, as in 5:10, not '%s'", given)
    return here
  end
  return settings.source and ("%s:%s:%s, in %s"):format(settings.source, line, column, here) or here
end

local function blank_to_nil(t)
  for k, v in pairs(t) do
    if v == "" then t[k] = nil end
  end
  t.origin = place(t.origin)
  return t
end

-- Path of the font's metadata; the font packages are independent.
local function metadata(name)
  if not fonts[name] then
    for _, file in ipairs(smufl.metadata_names(name)) do
      local path = kpse.find_file(file, "tex")
      if path then
        local handle = assert(io.open(path, "rb"))
        fonts[name] = smufl.from_metadata(handle:read("*a"))
        handle:close()
        break
      end
    end
  end
  return fonts[name]
end

local numbers = {} -- the settings checked by layout.distance, in a fixed order
for field in pairs(layout.distances) do numbers[#numbers + 1] = field end
table.sort(numbers)

-- The default of one of them, for the key that sets it.
function M.default(field) tex.sprint(-2, tostring(layout.distance(field))) end

function M.begin(options)
  options.source, upcoming = upcoming, nil
  if score then
    fail(origin(), "a utqueant environment cannot contain another one")
    return
  end
  settings = options
  settings.unit = options.staff_size / 4
  score = model.new { mode = options.mode }
  local groups = math.tointeger(tonumber(options.melisma_groups))
  if not groups or groups < 2 then
    score:fail(origin(), "melisma-groups must be a whole number from 2, not '%s'", options.melisma_groups)
  end
  settings.melisma_groups = groups
  for _, field in ipairs(numbers) do
    local value, message = layout.distance(field, options[field])
    if not value then score:fail(origin(), "%s", message) end
    settings[field] = value or layout.distance(field)
  end
  systems, hyphens, part_names = {}, {}, {}
  lyrics.install()
end

-- What a converted score comes from. Without the source, which nobody needs to engrave
-- the score, there is nothing to say. name: relative to the file that TeX is reading.
function M.source(t, name)
  t = blank_to_nil(t)
  if (t.format or "1") ~= "1" then
    score:fail(t.origin, "this score has the format %s, and this version of uTqueanT reads only format 1", t.format)
  end
  name = name:gsub("\\(.)", "%1")
  settings.source = name
  local folder = (status.filename or ""):match("^.*/") or ""
  local file = t.sha256 and io.open(folder .. name, "rb")
  local text = file and file:read("a") -- nil for a folder
  if file then file:close() end
  if text and sha256(text) ~= t.sha256 then
    warn(t.origin, "the source '" .. name .. "' has changed since this score was written; convert it again")
  end
end

-- The file that TeX finds for a name, which can have .tex after it
local function located(name) return lfs.isfile(name) and name or kpse.find_file(name, "tex") or name end

function M.is_gabc(name) tex.sprint(-2, tostring(located(name):lower():find("%.gabc$") ~= nil)) end

-- A source without conversion: \utqscore{kyrie.gabc}. name: as LaTeX has found it.
-- TeX gets the same commands as in a converted file, but not as a file: they have the
-- category codes of plain LaTeX, whatever those of the document are.
function M.include(name, breaks, hollow_notes)
  hollow_notes = hollow_notes or "ignore"
  local convert, messages = require("utqueant.convert"), require("utqueant.messages")
  local gabc, transcribe = require("utqueant.gabc"), require("utqueant.transcribe")
  local path = located(name)
  local file, problem = io.open(path, "rb")
  local text = file and file:read("a")
  if file then file:close() end
  local shown = messages.printable((path:gsub("^%./", "")))
  if not text then return fail(origin(), ("the file '%s' cannot be read: %s"):format(shown, problem or "it is no file")) end
  local result = transcribe.read(gabc.read(text, shown), { breaks = breaks, hollow_notes = hollow_notes })
  local counts = messages.counts(result.diagnostics)
  local summary = ("'%s' has %s"):format(shown, messages.summary(counts))
  local once = shown .. " " .. breaks .. " " .. hollow_notes .. " " .. sha256(text)
  if counts.warning > 0 and not reported[once] then
    reported[once] = true
    warn(origin(), summary .. "; the log has the places of the warnings")
    for _, line in ipairs(messages.grouped(result.diagnostics)) do texio.write_nl("log", line) end
    texio.write_nl("log", "")
  elseif counts.warning + counts.info > 0 then
    texio.write_nl("log", "Package utqueant Info: " .. summary .. " (" .. origin() .. ")")
    texio.write_nl("log", "")
  end
  if counts.error > 0 then
    -- one error of TeX for all, because TeX stops after some errors, or after the first
    for _, d in ipairs(result.diagnostics) do
      if d.severity == "error" then texio.write_nl("term and log", messages.line(d)) end
    end
    texio.write_nl("term and log", "")
    return fail(origin(), summary .. "; the errors are listed above")
  end
  upcoming = shown
  local plain = luatexbase.registernumber("catcodetable@latex")
  tex.print(plain, "\\begin{utqueant}")
  tex.print(plain, convert.commands(result.elements))
  tex.print(plain, "\\end{utqueant}")
end

function M.staff(t) score:add_staff(blank_to_nil(t)) end
function M.voice(t) score:add_voice(blank_to_nil(t)) end
function M.clef(t, name) score:set_clef(name, blank_to_nil(t)) end
function M.key(t, value) score:set_key(value, blank_to_nil(t)) end
function M.meter(t, value) score:set_meter(value, blank_to_nil(t)) end
function M.partial(t, value) score:set_partial(value, blank_to_nil(t)) end
function M.psalm_part(t, part) score:set_part(part, blank_to_nil(t)) end
function M.line_break(t) score:add_break(blank_to_nil(t)) end
function M.note(t) score:add_note(blank_to_nil(t)) end
function M.bar(t) return score:add_bar(blank_to_nil(t)) end
function M.begin_tuplet(ratio) score:begin_tuplet(ratio, origin()) end
function M.end_tuplet() score:end_tuplet() end
function M.slur(t) score:add_slur(blank_to_nil(t)) end

-- The size of the lyrics, taken before a mark.
function M.text_size() settings.text_size = lyrics.current_size() end

-- In a mark, a cross alone follows the size of the staff; everywhere else, a sign has
-- that of the text.
function M.mark_begin()
  lyrics.begin(false, settings.sign_font, signs.staff_em * settings.unit, settings.text_size)
end

-- lyric: a syllable under notes, and not another text
function M.text_begin(lyric) lyrics.begin(lyric, settings.sign_font) end

-- The text of \utqsyllable. Returns through TeX whether ~ draws an elision tie.
function M.syllable_begin(note, bar)
  local lyric = bar == ""
  local target = lyric and note ~= "" and score and score.ids[note]
  local recite = target and target.kind == "note" and target.role == "recite"
  M.text_begin(lyric)
  tex.sprint(-2, tostring(lyric and not recite))
end

-- The text of \syl. notes: its second argument, which may be a bar type.
-- Returns through TeX whether ~ draws an elision tie.
function M.shorthand_begin(notes, role)
  local lyric = not model.bar_type(notes)
  M.text_begin(lyric)
  tex.sprint(-2, tostring(lyric and role ~= "recite"))
end

-- A lyric tie box (undertie, overtie, or doubletie) in the active text font.
function M.elision(register, kind) node.write(lyrics.elision(register, kind)) end
function M.text_end(register)
  pending = lyrics.finish(register, settings.unit, settings.language)
end

local function take()
  local text = pending
  pending = nil
  return text
end

function M.syllable(t)
  t = blank_to_nil(t)
  t.text = take()
  score:add_syllable(t)
end

function M.shorthand(t)
  t = blank_to_nil(t)
  t.text = take()
  score:add_shorthand(t)
end

function M.mark(t)
  t = blank_to_nil(t)
  t.text = take()
  score:add_mark(t)
end

-- \scorebar: the bar comes first, then its marks refer to it.
function M.scorebar(t)
  local bar = M.bar(t)
  M.shortcut_bar = bar and bar.id or nil
end

function M.scorebar_mark(t)
  if not M.shortcut_bar then
    pending = nil
    return
  end
  t.bar = M.shortcut_bar
  M.mark(t)
end

-- A chord symbol. TeX typesets it in pieces: the letters with the font of the symbols, and
-- the accidentals from the music font. Returns through TeX the size of the font in sp, and
-- then how many pieces there are, or 0 for an unrecognised symbol with commands of LaTeX.
local chord_pieces
function M.chord_size() tex.sprint(-2, tostring(math.floor(settings.chord_symbol_size * settings.unit + 0.5))) end
function M.chord_begin(text)
  local symbol, known = symbols.parse(text)
  chord_pieces = symbol and known and symbols.pieces(symbol, settings.chord_symbol_style) or nil
  -- without commands the characters are printed as they are, whatever they mean to TeX
  if symbol and not known and not text:find("\\", 1, true) then chord_pieces = symbols.literal(symbol.text) end
  tex.sprint(-2, tostring(chord_pieces and #chord_pieces or 0))
end

-- An accidental: a name of SMuFL, or the character of Unicode.
function M.chord_sign(name)
  local metrics = metadata(settings.font)
  local box = metrics and lyrics.chord_sign(symbols.unicode[name] or name, settings.font .. ".otf", metrics,
    settings.chord_symbol_sign_height, settings.chord_symbol_sign_space)
  if box then node.write(box) end
end

function M.chord_piece(index)
  local piece = chord_pieces[index]
  if piece.text then tex.sprint(-2, piece.text) else M.chord_sign(piece.sign) end
end

function M.chord_end(register, t, text)
  t = blank_to_nil(t)
  t.text, t.print = text, lyrics.symbol(register, settings.unit, text)
  score:add_symbol(t)
end

function M.hyphen() settings.hyphen = take() end

function M.part_name(name) part_names[name] = take() end

-- One sign, anywhere in the document.
function M.sign(name, sign_font)
  local sign = lyrics.sign(name, sign_font)
  if not sign then
    fail(nil, "there is no sign called '" .. name .. "'")
  elseif type(sign) == "string" then
    tex.sprint(-2, sign)
  else
    node.write(sign)
  end
end

-- After M.sign, if a full stop follows.
function M.sign_kern()
  local kern = lyrics.kern()
  if kern then node.write(kern) end
end

function M.new_bar(name, t, base)
  blank_to_nil(t)
  local ok, message = bars.new(name, t, base)
  if not ok then fail(t.origin, message) end
end

local function describe(columns)
  local out = { model = score:describe(), systems = {}, unit_sp = settings.unit, font = settings.font }
  for i, system in ipairs(systems) do
    local objects = {}
    for j, op in ipairs(system.ops) do
      local item = {}
      for k, v in pairs(op) do
        if k == "text" then
          item.text, item.width = v.source, v.width
          item.center_rule, item.sign_font = v.rule, v.sign_font
        else
          item[k] = v
        end
      end
      objects[j] = item
    end
    out.systems[i] = {
      top = system.top, bottom = system.bottom, width = system.width,
      stretch = system.stretch, objects = objects,
    }
  end
  return out
end

-- Returns, through TeX, the number of systems to place.
function M.finish(width, stray)
  if stray > 0 then
    score:fail(origin(), "there is text outside the uTqueanT commands in the environment")
  end
  local ok = score:finish()
  for _, w in ipairs(ok and score.warnings or {}) do warn(w.origin, w.message) end
  if not ok then
    for _, e in ipairs(score.errors) do fail(e.origin, e.message) end
  elseif settings.render then
    local font = metadata(settings.font)
    if not font then
      fail(nil, "no SMuFL metadata was found for the music font '" .. settings.font
        .. "'; install its font package")
    else
      for stanza = 1, score.stanzas do hyphens[stanza] = settings.hyphen end
      local choices = {
        width = width / settings.unit, font = font, hyphens = hyphens,
        system_sign = settings.system_sign, system_line = settings.system_line,
        voice_seconds = settings.voice_seconds, repeat_lyrics = settings.repeat_lyrics, mensurstrich_hides_bars = settings.mensurstrich_hides_bars,
        bar_style = settings.bar_style, neume_style = settings.neume_style, centering = settings.centering,
        recite_note = settings.recite_note, melisma_slur = settings.melisma_slur, melisma_groups = settings.melisma_groups,
        melisma_extender = settings.melisma_extender, custos = settings.custos, organ_slurs = settings.organ_slurs, organ_ties = settings.organ_ties, auto_beam = settings.auto_beam,
        additional_notes = settings.additional_notes, additional_size = settings.additional_size,
        accent_signs = settings.accent_signs, part_names = settings.part_names and part_names or nil,
        ragged_last = settings.ragged_last, warn = warn,
      }
      for _, field in ipairs(numbers) do choices[field] = settings[field] end
      local result, problem = layout.score(score, choices)
      if result then
        systems = result
      else
        fail(problem.origin, problem.message)
      end
    end
  end
  if settings.geometry then report.scores[#report.scores + 1] = describe() end
  tex.sprint(-2, tostring(#systems))
end

-- The space between the systems depends on whether the score has several staves.
function M.several_staves() tex.sprint(-2, tostring(#score.staves > 1)) end

-- The distinct sizes of the music font needed for scaled glyphs (clef changes,
-- small epentheses, ...), in sp, sorted and separated by commas; empty if none.
function M.scaled_sizes()
  local seen, sizes = {}, {}
  settings.scaled = {}
  for _, system in ipairs(systems) do
    for _, op in ipairs(system.ops) do
      if op.scale and not settings.scaled[op.scale] then
        local size = math.floor(settings.staff_size * op.scale + 0.5)
        settings.scaled[op.scale] = size
        if not seen[size] then
          seen[size] = true
          sizes[#sizes + 1] = size
        end
      end
    end
  end
  table.sort(sizes)
  local out = {}
  for i, size in ipairs(sizes) do out[i] = tostring(size) end
  tex.sprint(-2, table.concat(out, ","))
end

function M.fetch(index, register)
  local scaled_fonts = {}
  for scale, size in pairs(settings.scaled or {}) do
    scaled_fonts[scale] = font.id("l__utqueant_music_font_" .. size)
  end
  tex.box[register] = render.system(systems[index], settings.unit, font.id(settings.music_font), scaled_fonts)
end

-- The alternative text goes back to TeX, which knows whether the document is
-- tagged.
function M.alternative_text(given, prefix)
  tex.sprint(-2, alternative.text(score, given, prefix))
end

-- The symbols that LaTeX declares for Unicode fonts, such as \textdagger. Each is
-- a \chardef with its encoding in the name: \TU\textdagger. TeX gets a list of
-- \textdagger{code}. l3text knows the letters itself, such as \i, \ae and \ss, and
-- must see their names to put an accent on them; all have one or two characters.
function M.text_symbols()
  local found = {}
  for _, name in ipairs(tex.hashtokens()) do
    local symbol = name:match("^TU\\(%a+)$")
    local code = symbol and token.create(name)
    if code and code.cmdname == "char_given" and #symbol > 2 then
      found[#found + 1] = ("\\noexpand\\%s{%d}"):format(symbol, code.index)
    end
  end
  table.sort(found) -- the same order in every run
  tex.sprint(luatexbase.registernumber("catcodetable@latex"), table.concat(found))
end

-- The text belongs to the score, and each system is marked apart because pages
-- may break between them. Only the first one has the text, so that it is read
-- once; the others have an empty one.
function M.mark_content(index, register, text)
  render.mark_content(tex.box[register], alternative.pdf_string(index == 1 and text or ""))
end

function M.close()
  if score then lyrics.uninstall() end
  score, systems, hyphens, part_names, pending = nil, nil, nil, nil, nil
end

-- The report goes next to the other output files. Lua's own io.open does not
-- know about -output-directory.
function M.write_geometry()
  if #report.scores == 0 then return end
  local name, directory = tex.jobname .. ".utqgeom.json", status.output_directory
  if directory and directory ~= "" then name = directory .. "/" .. name end
  local file = assert(io.open(name, "w"))
  file:write(json.encode(report), "\n")
  file:close()
end

return M
