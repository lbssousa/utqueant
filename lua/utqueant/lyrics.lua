-- utqueant/lyrics.lua: measures typeset texts and finds the vowel in the shaped glyphs.
-- Part of uTqueanT. Copyright (C) 2026 Laercio de Sousa.
-- SPDX-License-Identifier: GPL-3.0-or-later

--
-- Each text is typeset exactly once, by TeX, in a box. While that box is
-- being built a temporary callback, placed before the font shaper, numbers
-- the characters with an attribute. After shaping, the numbers say which
-- characters each glyph stands for, so kerning and ligatures stay intact.
-- The callback exists only inside the utqueant environment.
--
-- The same callback replaces the liturgical signs, so that they are recognised
-- after every macro and font change of the text has been carried out. Each sign
-- becomes a box, which the shaper leaves alone.
--
-- A recited text can go on over several lines of music. It is not typeset again: the
-- callback also marks the spaces between its words, and M.piece copies the nodes from
-- one marked space to another. So a piece has the glyphs of the whole text.

local vowels = require("utqueant.vowels")
local signs = require("utqueant.signs")
local smufl = require("utqueant.smufl")
local M = {}

local glyph_id, glue_id, kern_id, disc_id = node.id("glyph"), node.id("glue"), node.id("kern"), node.id("disc")
local penalty_id, whatsit_id = node.id("penalty"), node.id("whatsit")
local hlist_id, vlist_id, rule_id = node.id("hlist"), node.id("vlist"), node.id("rule")
local key = node.direct.todirect -- a number for each node, to use in tables
local attribute
local captured

-- ---- signs ----

local sign_fonts = {} -- size in sp and colour -> { id, data }, or false
local coloured = 0    -- how many of them have a colour
local missing         -- the message about greextra was given

local function without_font(what)
  if missing then return end
  missing = true
  texio.write_nl("log", ("Package utqueant Info: %s; signs such as † come from the text font. "
    .. "The font is part of the package gregoriotex."):format(what))
  texio.write_nl("log", "")
end

-- The ink of a character, in ems: left, bottom, right, top; or nil if the font
-- does not tell.
local function ink(data, char)
  local shared = data.shared and data.shared.rawdata
  local description = shared and shared.descriptions and shared.descriptions[char]
  if description and description.boundingbox then
    local units = data.units_per_em or data.units or 1000
    local box = description.boundingbox
    return box[1] / units, box[2] / units, box[3] / units, box[4] / units
  end
  local hb = data.hb and data.hb.shared -- the HarfBuzz mode of luaotfload
  local glyph = hb and hb.font and hb.font:get_nominal_glyph(char)
  local extents = glyph and hb.font:get_glyph_extents(glyph)
  if extents and hb.upem then
    return extents.x_bearing / hb.upem, (extents.y_bearing + extents.height) / hb.upem,
      (extents.x_bearing + extents.width) / hb.upem, extents.y_bearing / hb.upem
  end
end

local function font_data(id) return font.getfont(id) or font.fonts[id] end

-- The colour that a font has of its own, by the option Color of fontspec: what
-- luaotfload writes to the page for it, and for its transparency.
local function font_colour(data)
  local rgb, alpha = (data.properties or {}).color_rgb, (data.properties or {}).color_a
  if type(rgb) == "table" then rgb = rgb.default end -- one for each glyph
  if type(alpha) == "table" then alpha = alpha.default end
  return rgb, alpha
end

-- A font file at a size in sp, with a colour and an opacity of its own, or nil: id, data
local function instance(file, size, rgb, alpha)
  -- the last option means nothing to luaotfload; it only makes a font of its own
  -- for each colour
  coloured = coloured + (rgb and 1 or 0)
  local data = luaotfload.define_font(("[%s]:mode=base;utqueantsigns=%d"):format(file, rgb and coloured or 0), size)
  local id = data
  if type(data) == "table" then
    id = font.define(data)
    fonts.definers.register(data, id)
  else
    data = id and font.getfont(id)
  end
  if not data then return nil end
  if rgb then data.properties.color_rgb, data.properties.color_a = rgb, alpha end
  return { id = id, data = data }
end

-- greextra at a size in sp, with the colour of a text font, or nil without it.
local function sign_font(size, like)
  size = math.floor(size + 0.5)
  local rgb, alpha = font_colour(like)
  local name = ("%d %s %s"):format(size, rgb or "", alpha or "")
  if sign_fonts[name] == nil then
    sign_fonts[name] = false
    if not kpse.find_file(signs.font_file, "truetype fonts") then
      without_font("the font " .. signs.font_name .. " was not found")
      return nil
    end
    sign_fonts[name] = instance(signs.font_file, size, rgb, alpha) or false
  end
  return sign_fonts[name] or nil
end

-- A glyph of greextra by its name, with its ink in ems, or nil. like: data of the
-- text font whose colour it gets.
local function sign_glyph(name, size, like)
  local found = sign_font(size, like)
  if not found then return nil end
  local char = found.data.resources and found.data.resources.unicodes[name]
  local c = char and found.data.characters[char]
  local left, bottom, right, top
  if c then left, bottom, right, top = ink(found.data, char) end
  if not left then
    without_font(("the font %s has no glyph %s"):format(signs.font_name, name))
    return nil
  end
  return { font = found.id, char = char, width = c.width, left = left, bottom = bottom, right = right, top = top }
end

local function has(data, char) return data.characters and data.characters[char] end

local function utf16(text)
  local out = {}
  for _, code in utf8.codes(text) do out[#out + 1] = ("%04X"):format(code) end
  return table.concat(out)
end

-- A box with glyphs at given places, that gives a text of its own when copied.
-- parts: { font, char, x }, x in sp.
local function sign_box(sign, parts, width, attributes)
  local head, tail
  local function add(n)
    n.attr = attributes
    if tail then head, tail = node.insert_after(head, tail, n) else head, tail = n, n end
  end
  local function literal(data)
    local n = node.new("whatsit", "pdf_literal")
    n.mode, n.data = 1, data -- outside the text objects of the page
    add(n)
  end
  local x = 0
  local function move(target)
    local kern = node.new("kern", 1)
    kern.kern = target - x
    x = target
    add(kern)
  end
  local height, depth = 0, 0
  literal("/Span <</ActualText <FEFF" .. utf16(sign.text) .. ">>> BDC")
  for _, part in ipairs(parts) do
    move(part.x)
    local n = node.new("glyph")
    n.font, n.char, n.subtype = part.font, part.char, 256
    add(n)
    local c = has(font_data(part.font), part.char)
    height, depth = math.max(height, c.height or 0), math.max(depth, c.depth or 0)
    x = x + n.width
  end
  move(width)
  literal("EMC")
  local box = node.new("hlist")
  box.attr, box.dir, box.head = attributes, "TLT", head
  box.width, box.height, box.depth = width, height, depth
  node.setproperty(box, { utqueant_text = sign.text }) -- see plain_text
  return box
end

-- A dagger, star or cross of greextra, with its ink centred in its width, and the
-- top and the bottom of the ink in sp. tight: as wide as the ink, so that a sign
-- narrower than its bar never makes the staff longer. like: data of the text font.
-- Returns nil without the font.
local function whole_sign(sign, size, like, attributes, tight)
  local glyph = sign_glyph(sign.glyph, size, like)
  if not glyph then return nil end
  local width = tight and math.floor((glyph.right - glyph.left) * size + 0.5) or glyph.width
  local x = math.floor((width - (glyph.left + glyph.right) * size) / 2 + 0.5)
  local part = { font = glyph.font, char = glyph.char, x = x }
  return sign_box(sign, { part }, width, attributes), glyph.top * size, glyph.bottom * size
end

-- The letter of a sign in the text font, with a stroke over it if there is one.
local function barred_sign(sign, text_font, stroke, attributes)
  -- the letter comes last: programs that copy text take its end for that of the sign
  local parts = { stroke, { font = text_font, char = sign.letter, x = 0 } }
  if not stroke then parts = { parts[2] } end
  return sign_box(sign, parts, has(font_data(text_font), sign.letter).width, attributes)
end

-- Horizontal ink of a character of the text font, in ems.
local function edges(data, char)
  local left, _, right = ink(data, char)
  if left then return left, right end
  return 0, has(data, char).width / data.size
end

-- What the place of a stroke depends on, for a letter of the text font.
local function letter_shape(sign, data)
  local left, right = edges(data, sign.letter)
  local capital = has(data, 0x56) or has(data, sign.letter) -- V: plain height, which A may pass
  local slant = (data.parameters and data.parameters.slant or 0) / 65536
  return { left = left, right = right, height = capital.height / data.size }, slant
end

-- The stroke of greextra for a letter of the text font, or nil.
local function gregorio_stroke(sign, text_font)
  local data = font_data(text_font)
  local letter, slant = letter_shape(sign, data)
  local size = signs.stroke_size(letter.height)
  local glyph = sign_glyph(sign.stroke .. (slant > 0 and "Slant" or ""), size * data.size, data)
  if not glyph then return nil end
  local x = signs.stroke_place(sign, letter, glyph, slant, size)
  return { font = glyph.font, char = glyph.char, x = math.floor(x * data.size + 0.5) }
end

-- Without greextra: the slash of the text font, or nil.
local function slash_stroke(sign, text_font)
  local data = font_data(text_font)
  if not has(data, 0x2F) then return nil end
  local letter, slant = letter_shape(sign, data)
  local left, right = edges(data, 0x2F)
  local x = signs.stroke_place(sign, letter, { left = left, right = right }, slant, 1)
  return { font = text_font, char = 0x2F, x = math.floor(x * data.size + 0.5) }
end

-- The letter of a sign is in a box, where the font cannot kern it with the full
-- stop. This is the kern that the font gives to both, in sp. The handler is that of
-- luaotfload, which does the same for the texts that TeX sets.
local kerns = {}
local function full_stop_kern(sign, text_font)
  local name = text_font .. sign.name
  if not kerns[name] then
    local function width(...)
      local head, tail
      for _, char in ipairs { ... } do
        local n = node.new("glyph", 1)
        n.font, n.char, n.lang = text_font, char, tex.language
        head, tail = node.insert_after(head, tail, n)
      end
      head = luaotfload.fontloader.nodes.simple_font_handler(head, "hbox", nil, nil, 0)
      local found = node.dimensions(head)
      node.flush_list(head)
      return found
    end
    -- the option LetterSpace of fontspec, which luaotfload adds in another step
    local data = font_data(text_font)
    local space = (data.properties or {}).kerncharacters or 0
    if space == "max" then space = 0.25 end
    kerns[name] = width(sign.letter, 0x2E) - width(sign.letter) - width(0x2E)
      + math.floor(space * (data.parameters and data.parameters.quad or 0) + 0.5)
  end
  local kern = node.new("kern", 3) -- a subtype that the step for LetterSpace leaves alone
  kern.kern = kerns[name]
  return kern
end

-- Replace the nodes of a sign with its box.
local function put(head, first, box, others)
  head = node.insert_before(head, first, box)
  for _, n in ipairs { first, table.unpack(others or {}) } do
    head = node.remove(head, n)
    node.free(n)
  end
  return head
end

-- ---- chord symbols ----

local accidentals = {
  accidentalSharp = { text = "♯", place = 0.5 }, accidentalDoubleSharp = { text = "♯♯", place = 0.5 },
  accidentalFlat = { text = "♭" }, accidentalDoubleFlat = { text = "♭♭" },
}
local music_fonts = {} -- file, size in sp and colour -> { id, data }, or false

-- An accidental of the music font in a chord symbol, in the current font: a box. Its size
-- follows the height of the capitals: a sharp is a little taller than they are, in their
-- middle; a flat stands on the baseline. name: of SMuFL; file: of the music font; metrics:
-- see smufl.lua; tall: the height of a sharp in capitals; space: the white at its sides in em.
function M.chord_sign(name, file, metrics, tall, space)
  local id, attributes = font.current(), node.current_attr()
  local data = font_data(id)
  local capital = has(data, 0x48) -- H
  local height = capital and capital.height or 0.7 * data.size
  local sharp, box, sign = metrics:box("accidentalSharp"), metrics:box(name), accidentals[name]
  local unit = tall * height / (sharp.top - sharp.bottom) -- a staff space at this size
  local size = math.floor(4 * unit + 0.5)
  local rgb, alpha = font_colour(data)
  local key = ("%s %d %s %s"):format(file, size, rgb or "", alpha or "")
  if music_fonts[key] == nil then music_fonts[key] = instance(file, size, rgb, alpha) or false end
  local found = music_fonts[key]
  if not found then return nil end
  local function sp(value) return math.floor(value + 0.5) end
  local side = space * data.size
  local y = sp(sign.place and sign.place * height - (box.top + box.bottom) / 2 * unit or -box.bottom * unit)
  local width = sp((box.right - box.left) * unit + 2 * side)
  local inner = sign_box(sign, { { font = found.id, char = smufl.codepoints[name], x = sp(side - box.left * unit) } }, width, attributes)
  inner.shift = -y
  local outer = node.new("hlist")
  outer.attr, outer.dir, outer.head = attributes, "TLT", inner
  outer.width, outer.height, outer.depth = width, math.max(0, sp(box.top * unit) + y), math.max(0, -sp(box.bottom * unit) - y)
  return outer
end

-- The characters in a list that their fonts do not have, each one once.
local function missing(head, found)
  for n in node.traverse(head) do
    if n.id == glyph_id then
      if not has(font_data(n.font), n.char) and not found[n.char] then
        found[n.char] = true
        found[#found + 1] = utf8.char(n.char)
      end
    elseif n.head then
      missing(n.head, found)
    end
  end
  return found
end

-- Take over the box of a chord symbol, which needs no more than its size. missing: what
-- its fonts cannot print.
function M.symbol(register, unit, source)
  local box = node.copy_list(tex.box[register])
  return { box = box, missing = missing(box.head, {}), width = box.width / unit, height = box.height / unit, depth = box.depth / unit, source = source }
end

-- The dagger, star or cross that a node is, as a character or already as the box of
-- \utqsign, and the font of the text; or nil.
local function whole(n)
  if n.id == glyph_id then
    local sign = signs.whole(n.char)
    if sign then return sign, n.font end
  elseif n.id == hlist_id then
    local made = (node.getproperty(n) or {}).utqueant_sign
    if made then return made.sign, made.font, true end
  end
end

-- A text that is only a dagger, a star or a cross: the sign, its node, the nodes to
-- remove and the font of the text; or nil. Spaces around it and the correction after
-- an italic do not count; other glue, as that of \hspace, is a shift that the user
-- wants, and stays like a \kern.
local function alone(head)
  local found, sign, text_font
  local removable = {}
  for n in node.traverse(head) do
    local here, its_font = whole(n)
    if n.id == glyph_id or here then
      if found then return nil end
      found, sign, text_font = n, here, its_font
    elseif n.id == glue_id and n.subtype ~= 0 or n.id == kern_id and n.subtype == 3 then
      removable[#removable + 1] = n
    elseif n.id == hlist_id or n.id == vlist_id or n.id == rule_id and n.width ~= 0 then
      return nil
    end
  end
  if sign then return sign, found, removable, text_font end
end

local function letter(char) return char ~= nil and tex.getlccode(char) ~= 0 end

-- V/. R/. or A/. at the beginning of a text: the sign and its first two nodes.
local function written(head)
  local found = {}
  for n in node.traverse(head) do
    if n.id == glyph_id then
      found[#found + 1] = n
      if #found == 3 then break end
    elseif #found > 0 and n.id == glue_id
      or (n.id == hlist_id or n.id == vlist_id or n.id == rule_id) and n.width ~= 0 then
      return nil
    end
  end
  if not found[3] then return nil end
  return signs.written(found[1].char, found[2].char, found[3].char), found[1], found[2]
end

-- Replace the signs of a text. captured gets what the rest needs to know:
-- signs[key(n)] is the text of a sign, for a node n that stands for it.
local function place_signs(head)
  local gregorio = captured.sign_font == "gregorio"
  captured.signs = {}
  -- whatever the font of the signs. before: the character directly before a node;
  -- after: the sign directly before it, and if a letter was before that
  local before, after
  for n in node.traverse(head) do
    local found = whole(n)
    if found and found.lyric then
      captured.lyric_sign = captured.lyric_sign or found.text
      if before == 45 then captured.divided = captured.divided or found.text end
      after, before = after or { found.text, letter(before) }, nil
    elseif n.id == glyph_id or n.id == disc_id and n.replace then
      -- a hyphen and the letters next to a possible break are in a discretionary
      local first = n.id == disc_id and n.replace or n
      local last = n.id == disc_id and node.tail(first) or n
      if after and first.id == glyph_id and (first.char == 45 or after[2] and letter(first.char)) then
        captured.divided = captured.divided or after[1]
      end
      before, after = last.id == glyph_id and last.char or nil, nil
    elseif n.id == glue_id or n.id == hlist_id or n.id == vlist_id or n.id == rule_id then
      before, after = nil, nil -- a kern or a colour divides nothing
    end
  end
  local sign, first, others, text_font = alone(head)
  if sign then
    captured.used = "text"
    if not gregorio then return head end
    local data = font_data(text_font)
    local size = data.size
    if captured.sign_size then size = captured.sign_size * size / captured.text_size end
    local box, high, low = whole_sign(sign, size, data, first.attr, true)
    if not box then return head end
    head = put(head, first, box, others)
    captured.used, captured.signs[key(box)] = signs.font_name, sign.text
    captured.high, captured.low = high, low
    return head
  end
  -- at: the letter, or the character of the sign; slash: the one after the letter
  local function replace(found, at, slash)
    local data = font_data(at.font)
    if not has(data, found.letter) then return end
    local stroke = gregorio and gregorio_stroke(found, at.font)
    captured.used = stroke and signs.font_name or captured.used or "text"
    if not stroke and found.char and has(data, found.char) then -- the text font has the sign
      at.char = found.char
      captured.signs[key(at)] = found.text
      if slash then
        head = node.remove(head, slash)
        node.free(slash)
      end
      return
    end
    local text_font = at.font
    local box = barred_sign(found, text_font, stroke or slash_stroke(found, text_font), at.attr)
    head = put(head, at, box, { slash })
    captured.signs[key(box)] = found.text
    local after = box.next
    if after and after.id == glyph_id and after.char == 0x2E and after.font == text_font then
      head = node.insert_after(head, box, full_stop_kern(found, text_font))
    end
  end
  -- a dagger, a star or a cross next to other text; made: \utqsign drew it
  local function draw(found, at, made)
    if made then
      captured.used, captured.signs[key(at)] = signs.font_name, found.text
      return
    end
    local data = font_data(at.font)
    local box = gregorio and whole_sign(found, data.size, data, at.attr)
    captured.used = box and signs.font_name or captured.used or "text"
    if box then head = put(head, at, box) end
    captured.signs[key(box or at)] = found.text
  end
  local found, at, slash = written(head)
  if found then replace(found, at, slash) end
  local n = head
  while n do
    local after = n.next
    found = n.id == glyph_id and not captured.signs[key(n)] and signs.barred(n.char)
    if found then
      replace(found, n)
    else
      local other, _, made = whole(n)
      if other then draw(other, n, made) end
    end
    n = after
  end
  return head
end

-- ---- texts ----

-- UTF-16 in hexadecimal digits, as fonts give it, to UTF-8.
local function utf16_text(hex)
  local out, high = {}, nil
  for unit in hex:gmatch("%x%x%x%x") do
    unit = tonumber(unit, 16)
    if unit >= 0xD800 and unit < 0xDC00 then
      high = unit
    else
      if high then unit, high = 0x10000 + ((high - 0xD800) << 10) + unit - 0xDC00, nil end
      out[#out + 1] = utf8.char(unit)
    end
  end
  return table.concat(out)
end

-- The characters that a glyph stands for. Those of the text are not shaped yet
-- when it is read, but those of a box inside it are. Then HarfBuzz leaves the
-- characters of each cluster with its first glyph, and with the other renderer
-- the font knows them.
local function glyph_text(n)
  local properties = node.getproperty(n)
  local info = properties and properties.glyph_info
  if type(info) == "string" then return info end
  local data = font_data(n.font)
  local char = data and data.characters and data.characters[n.char]
  local unicode = char and char.tounicode
  if type(unicode) == "string" and #unicode % 4 == 0 and unicode:match("^%x+$") then
    return utf16_text(unicode)
  end
  return n.char < 0x110000 and utf8.char(n.char) or ""
end

-- The text of a list, for the alternative text of the score. Characters from the
-- private areas mean nothing there; some fonts say U+FFFD for them. The box of a
-- sign knows its text, and what it contains is only a drawing.
local function plain_text(head)
  local out = {}
  for n in node.traverse(head) do
    if n.id == glyph_id then
      for _, code in utf8.codes(glyph_text(n)) do
        if code < 0xE000 or code > 0xF8FF and code < 0xF0000 and code ~= 0xFFFD then out[#out + 1] = utf8.char(code) end
      end
    elseif n.id == glue_id then
      if n.width > 0 then out[#out + 1] = " " end
    elseif n.id == disc_id then
      if n.replace then out[#out + 1] = plain_text(n.replace) end
    elseif n.id == hlist_id or n.id == vlist_id then
      local sign = (node.getproperty(n) or {}).utqueant_text
      if sign or n.head then out[#out + 1] = sign or plain_text(n.head) end
    end
  end
  return table.concat(out)
end

-- Is there a box with something in it before the node, such as an \mbox?
local function box_before(n)
  n = n.prev
  while n and not ((n.id == hlist_id or n.id == vlist_id) and n.width ~= 0) do n = n.prev end
  return n ~= nil
end

-- Colours are a stack of the page, and a piece of a text must leave it as it was. A link
-- must end in the box where it begins, so each piece has a link of its own.
local colour_type = node.subtype("pdf_colorstack")
local link_start, link_end = node.subtype("pdf_start_link"), node.subtype("pdf_end_link")
local levels = { -- what else a break may not divide: 1 opens it, -1 closes it
  [node.subtype("pdf_save")] = 1, [node.subtype("pdf_restore")] = -1,
}
local literal_type = node.subtype("pdf_literal")
local operators = { BDC = 1, BMC = 1, EMC = -1, q = 1, Q = -1 }
-- LuaTeX does not tell what the literals of its own primitive contain: their field gives
-- only its name. Between the first and the last of these there is no break.
local function hidden(n) return n.id == whatsit_id and n.subtype == literal_type and n.data == "data" end
local pairs_of_nodes = { [node.id("math")] = true, [node.id("dir")] = true } -- 0 opens, 1 closes
local function level_change(n)
  if pairs_of_nodes[n.id] then return n.subtype == 0 and 1 or -1 end
  if n.id ~= whatsit_id then return 0 end
  if n.subtype ~= literal_type then return levels[n.subtype] or 0 end
  local change = 0
  for token in tostring(n.data):gmatch("%a+") do change = change + (operators[token] or 0) end
  return change
end

-- What TeX drops at a line break: spaces, penalties and the kerns of the user
local function discardable(n)
  return n.id == glue_id or n.id == penalty_id or n.id == kern_id and n.subtype == 1
end

-- Mark the spaces where a recited text can go on in another line of music, with the
-- numbers 1, 2...: those where TeX could end a line, so not a ~, nor one inside a box
-- such as \mbox. first: the first character after a sign that opens the text; the sign
-- stays with it. said: the characters of a node. Returns those of each word.
local function mark_words(head, first, said)
  local words, ready = { "" }, not first
  local level, unknown = 0, 0
  for n in node.traverse(head) do if hidden(n) then unknown = unknown + 1 end end
  local total = unknown
  local space, blocked -- since the last thing that is printed
  local printed = false
  for n in node.traverse(head) do
    if n.id == whatsit_id then
      if hidden(n) then unknown = unknown - 1 else level = level + level_change(n) end
    elseif discardable(n) then
      if n.id == penalty_id and n.penalty >= 10000 and not space then blocked = true end
      if n.id == glue_id and n.width > 0 and printed and ready and level == 0 and (unknown == 0 or unknown == total) and not blocked then space = space or n end
    elseif n.id ~= kern_id then
      if space then
        node.set_attribute(space, attribute, #words)
        words[#words + 1] = ""
      end
      space, blocked, printed = nil, false, true
      level = level + level_change(n)
      local number = n.id == glyph_id and node.get_attribute(n, attribute)
      ready = ready or number and number >= first
      words[#words] = words[#words] .. (said[key(n)] or "")
    end
  end
  return words
end

-- Number the glyphs; remove [ ] around a manual centre and a final hyphen,
-- which only says that the word continues. A hyphen that is the whole text is text.
local function number_characters(head)
  head = place_signs(head)
  local items = {} -- the glyphs, signs and elisions: { node, sign, elision }
  for n in node.traverse(head) do
    local sign = captured.signs[key(n)]
    local props = n.id == hlist_id and node.getproperty(n)
    local elision = props and props.utqueant_elision and props.utqueant_text or nil
    if sign or elision or n.id == glyph_id then items[#items + 1] = { n, sign, elision } end
  end
  local list, source = {}, {}
  local first, last
  local manual_open, manual_close
  if captured.lyric then
    for i, item in ipairs(items) do
      local char = not item[2] and not item[3] and item[1].char
      if char == 91 and not manual_open then
        manual_open = i
      elseif char == 93 and manual_open and i > manual_open + 1 then
        manual_close = i
        break
      end
    end
  end
  local said = {}
  -- opening: "sign" after a sign that opens the text, "stop" after its full stop
  local opening
  for i, item in ipairs(items) do
    local n, sign, elision = item[1], item[2], item[3]
    local char = not sign and not elision and n.char
    local drop = manual_close and (i == manual_open or i == manual_close)
    local inside = manual_close and i > manual_open and i < manual_close
    if captured.lyric and i == #items and char == 45 and (i > 1 or box_before(n)) then
      captured.continues, drop = true, true
    end
    if drop then
      head = node.remove(head, n)
      node.free(n)
    else
      source[#source + 1] = sign or elision or utf8.char(char)
      said[key(n)] = source[#source]
      -- a sign has a number only if the user marked it as the centre
      if not sign or inside then
        list[#list + 1] = { char = elision and utf8.codepoint(elision) or char or 0xFFFC, font = not elision and n.font or nil }
        node.set_attribute(n, attribute, #list)
        if elision and not captured.elision then captured.elision = #list end
        if inside then first, last = first or #list, #list end
      end
      if sign and #source == 1 then
        opening = "sign"
      elseif opening == "sign" and char == 46 then
        opening = "stop"
      elseif opening and not sign then
        captured.body, opening = #list, nil -- the first character after both
      end
    end
  end
  captured.chars, captured.first, captured.last = list, first, last
  captured.source = table.concat(source)
  captured.plain = plain_text(head)
  if captured.lyric then
    local signed = #items > 0 and items[1][2] -- without anything after the sign, no word begins
    captured.words = mark_words(head, signed and (captured.body or math.huge) or nil, said)
  end
  return head
end

local callback_name = "utqueant.number_characters"

-- The callback is installed for the duration of one environment.
function M.install()
  attribute = attribute or luatexbase.new_attribute("utqueant_character")
  luatexbase.add_to_callback("hpack_filter", function(head)
    -- TeX has already closed the group of the box being packed, so the text's
    -- own box is back at the initial level; boxes inside it are left alone
    if captured and tex.currentgrouplevel == captured.level then return number_characters(head) end
    return true
  end, callback_name)
  luatexbase.declare_callback_rule("hpack_filter", callback_name, "before", "luaotfload.node_processor")
end

function M.uninstall()
  captured = nil
  luatexbase.remove_from_callback("hpack_filter", callback_name)
end

-- lyric: a syllable under notes. sign_font: "gregorio" or "text". sign_size, for a
-- mark: the size of greextra in sp for a cross alone, when it has the size
-- text_size, that of the lyrics.
function M.begin(lyric, sign_font, sign_size, text_size)
  captured = {
    lyric = lyric, chars = {}, source = "", signs = {}, level = tex.currentgrouplevel,
    sign_font = sign_font, sign_size = sign_size, text_size = text_size,
  }
end

-- The size of the current font, in sp.
function M.current_size() return font_data(font.current()).size end

-- One sign by its name, in the current font: a box, or a text that TeX typesets;
-- nil if there is no such sign. last keeps what M.kern needs.
local last
function M.sign(name, sign_font)
  last = nil
  local sign = signs.signs[name]
  if not sign then return nil end
  local id, attributes = font.current(), node.current_attr()
  local data = font_data(id)
  if sign.glyph then
    local box = sign_font == "gregorio" and whole_sign(sign, data.size, data, attributes)
    if not box then return sign.text end
    node.getproperty(box).utqueant_sign = { sign = sign, font = id } -- see alone
    return box
  end
  if not has(data, sign.letter) then return sign.text end
  local stroke = sign_font == "gregorio" and gregorio_stroke(sign, id)
  if not stroke and sign.char and has(data, sign.char) then return sign.text end
  last = { sign, id }
  return barred_sign(sign, id, stroke or slash_stroke(sign, id), attributes)
end

-- The kern between the box of the last M.sign and a full stop after it, or nil.
function M.kern() return last and full_stop_kern(last[1], last[2]) end

local tie_texts = {
  undertie = "\u{203F}",
  overtie = "\u{2040}",
  doubletie = "\u{2040}\u{203F}",
}

local plain_fonts = {}

-- An uncoloured instance of the active text font (without fontspec's Color=),
-- used for the invisible baseline 0x20 glyph inside /ActualText so luaotfload
-- does not inject untagged colour literals inside the span in tagged PDFs.
local function uncoloured_font(id, data)
  if not font_colour(data) then return id, data end
  local file = data.specification and data.specification.filename
    or data.filename and data.filename:gsub("^harfloaded:", "")
  if not file then return id, data end
  local name = file .. " " .. data.size
  if plain_fonts[name] == nil then
    plain_fonts[name] = false
    local def = luaotfload.define_font(("[%s]:mode=base;utqueantplain=1"):format(file), data.size)
    local fid = def
    if type(def) == "table" then
      fid = font.define(def)
      fonts.definers.register(def, fid)
    else
      def = fid and font.getfont(fid)
    end
    if def then
      if def.properties then def.properties.color_rgb, def.properties.color_a = nil, nil end
      plain_fonts[name] = { id = fid, data = def }
    end
  end
  local found = plain_fonts[name]
  if found then return found.id, found.data end
  return id, data
end

-- Wrap a constructed lyric tie box (undertie, overtie, or doubletie, matching
-- GregorioTeX's \greundertie, \greovertie and \gredoubletie) with fontspec Color=
-- propagation and /ActualText so pdftotext copies U+203F, U+2040, or U+2040 U+203F.
function M.elision(register, kind)
  local text = tie_texts[kind or "undertie"]
  local inner = node.copy_list(tex.box[register])
  local id, attributes = font.current(), node.current_attr()
  local data = font_data(id)
  local rgb, alpha = font_colour(data)
  local space_id, space_data = uncoloured_font(id, data)
  local head, tail
  local function add(n)
    n.attr = attributes
    if tail then head, tail = node.insert_after(head, tail, n) else head, tail = n, n end
  end
  local function lit(s)
    local n = node.new("whatsit", "pdf_literal")
    n.mode, n.data = 1, s
    add(n)
  end
  local function kern(amount)
    local k = node.new("kern", 1)
    k.kern = amount
    add(k)
  end
  local width = inner.width
  local space_char = has(space_data, 0x20)
  local has_space = space_char and space_char.width and space_char.width > 0
  local function space_glyph()
    local g = node.new("glyph")
    g.font, g.char, g.subtype = space_id, 0x20, 256
    add(g)
    return g.width
  end
  lit("/Span <</ActualText <FEFF" .. utf16(text) .. ">>> BDC")
  if has_space then
    local sw = space_glyph()
    kern(-sw)
  end
  if rgb then
    add(node.new("whatsit", "pdf_save"))
    lit(rgb .. (alpha and (" " .. alpha) or ""))
  end
  add(inner)
  kern(-width)
  if rgb then
    add(node.new("whatsit", "pdf_restore"))
  end
  if has_space then
    local sw = space_glyph()
    kern(width - sw)
  else
    kern(width)
  end
  lit("EMC")
  local box = node.new("hlist")
  box.attr, box.dir, box.head = attributes, "TLT", head
  box.width, box.height, box.depth = width, inner.height, inner.depth
  node.setproperty(box, { utqueant_text = text, utqueant_elision = true })
  return box
end

local function advance(char)
  local data = font.getfont(char.font) or font.fonts[char.font]
  local c = data and data.characters[char.char]
  return c and c.width or 0
end

-- Edges of the characters first..last in the shaped list, in sp.
local function measure(list, count, first, last)
  local glyphs, x = {}, 0
  -- The box never breaks at a discretionary. Its replacement can contain
  -- the hyphen itself or a ligature that includes the vowel.
  local function scan(head)
    for n in node.traverse(head) do
      local width
      local index = node.get_attribute(n, attribute)
      if n.id == disc_id then
        if n.replace then scan(n.replace) end
        width = 0
      elseif index and (n.id == glyph_id or n.id == hlist_id) then
        width = n.width
        glyphs[#glyphs + 1] = { x = x, width = width, index = index }
      elseif n.id == kern_id then
        width = n.kern
      elseif n.id == glue_id then
        width = node.effective_glue(n, list)
      elseif n.id == whatsit_id then
        width = 0 -- that of a link only says that it has the height of its box
      else
        width = n.width or 0
      end
      x = x + math.floor(width + 0.5)
    end
  end
  scan(list.head)
  local left, right
  local rule = "glyphs"
  for i, g in ipairs(glyphs) do
    local stop = count
    for j = i + 1, #glyphs do
      if glyphs[j].index > g.index then
        stop = glyphs[j].index - 1
        break
      end
    end
    if first >= g.index and first <= stop and not left then
      left = g.x
      if first > g.index then -- inside a ligature: discount the prefix
        rule = "estimate"
        for c = g.index, first - 1 do left = left + advance(captured.chars[c]) end
        if left >= g.x + g.width then left, rule = g.x, "glyph" end
      end
    end
    if last >= g.index and last <= stop then
      right = g.x + g.width
      if last < stop then
        local limit = right
        for c = last + 1, stop do right = right - advance(captured.chars[c]) end
        if rule == "glyphs" then rule = "estimate" end
        if right <= (left or g.x) then right, rule = limit, "glyph" end
      end
    end
  end
  return left, right, rule
end

-- The number of a marked space, see mark_words
local function mark_of(n) return n.id == glue_id and node.get_attribute(n, attribute) end

-- The words of the shaped list: { from, to, source, mark }, where mark is that of the
-- space after the word. If the shaper took a space away, two words are one. TeX gives the
-- places: many nodes, such as a ligature that hyphenation can divide, have no width of
-- their own.
local function find_words(list, sources, unit)
  local words = { { from = 0, source = sources[1] } }
  local last, inside = 1, false
  local function place(n) return node.rangedimensions(list, list.head, n) / unit end
  for n in node.traverse(list.head) do
    local mark = mark_of(n)
    if mark then
      for k = last + 1, mark do words[#words].source = words[#words].source .. sources[k] end
      words[#words].to, words[#words].mark, last = place(n), mark, mark + 1
      words[#words + 1], inside = { source = sources[last] }, true
    elseif inside and n.id ~= whatsit_id and not discardable(n) then
      words[#words].from, inside = place(n), false
    end
  end
  for k = last + 1, #sources do words[#words].source = words[#words].source .. sources[k] end
  words[#words].to = list.width / unit
  return words
end

-- Take out the links with nothing in them: a break can leave only the space of a link on
-- one of the lines.
local function without_empty_links(head)
  local start -- the last link that began, if nothing came after it
  local n = head
  while n do
    local after = n.next
    if n.id == whatsit_id and n.subtype == link_start then
      start = n
    elseif n.id == whatsit_id and n.subtype == link_end and start then
      for _, empty in ipairs { start, n } do
        head = node.remove(head, empty)
        node.free(empty)
      end
      start = nil
    elseif n.id ~= whatsit_id and not discardable(n) then
      start = nil
    end
    n = after
  end
  return head
end

-- A new box with the words from text.first to text.last of text.whole
function M.piece(text)
  local list, words = text.whole.box, text.whole.words
  local first, stop = list.head, nil
  local from = text.first > 1 and words[text.first - 1].mark
  local to = words[text.last].mark
  local open = {} -- the colours in force: { stack, data }, and the link: { link = node }
  local function colour(n)
    if n.id ~= whatsit_id then return end
    if n.subtype == link_start then
      open[#open + 1] = { link = n }
    elseif n.subtype == link_end then
      for i = #open, 1, -1 do
        if open[i].link then table.remove(open, i) break end
      end
    end
    if n.subtype ~= colour_type then return end
    if n.command == 1 then
      open[#open + 1] = { n.stack, n.data }
    else
      for i = #open, 1, -1 do
        if open[i][1] == n.stack then
          if n.command == 2 then table.remove(open, i) elseif n.command == 0 then open[i][2] = n.data end
          break
        end
      end
    end
  end
  for n in node.traverse(list.head) do
    local mark = mark_of(n)
    if mark and mark == from then first = n.next break end
    if from then colour(n) end
  end
  local function change(item, command)
    if item.link then return command == 1 and node.copy(item.link) or node.new("whatsit", link_end) end
    local n = node.new("whatsit", "pdf_colorstack")
    n.stack, n.command, n.data = item[1], command, command == 1 and item[2] or ""
    return n
  end
  local before = { table.unpack(open) }
  for n in node.traverse(first) do
    if to and mark_of(n) == to then stop = n break end
    colour(n)
  end
  local head = node.copy_list(first, stop)
  local n = from and head
  while n and (n.id == whatsit_id or discardable(n)) do
    local after = n.next
    if n.id ~= whatsit_id then
      head = node.remove(head, n)
      node.free(n)
    end
    n = after
  end
  for i = #before, 1, -1 do head = node.insert_before(head, head, change(before[i], 1)) end
  for i = #open, 1, -1 do head = node.insert_after(head, node.tail(head), change(open[i], 2)) end
  head = without_empty_links(head)
  local box = node.new("hlist")
  box.dir, box.head = "TLT", head
  box.width, box.height, box.depth = node.dimensions(head), list.height, list.depth
  return box
end

-- Take over the box and describe it. unit is the staff space in sp.
function M.finish(register, unit, language)
  local box = node.copy_list(tex.box[register])
  local text = {
    box = box, width = box.width / unit, height = box.height / unit, depth = box.depth / unit,
    continues = captured.continues or false, sign = captured.lyric_sign, divided = captured.divided,
  }
  text.source, text.sign_font = captured.source, captured.used
  if captured.high then -- a sign alone keeps its distances from the ink
    text.height, text.depth = captured.high / unit, -captured.low / unit
  end
  local source = {}
  for i, c in ipairs(captured.chars) do source[i] = utf8.char(c.char) end
  text.plain = captured.plain or ""
  if captured.lyric and text.source ~= "" then
    local first, last = captured.first, captured.last
    text.rule = "manual"
    if not first and captured.elision then
      first, last = captured.elision, captured.elision
      text.rule = "elision"
    elseif not first then
      local rules = vowels.rules(language)
      if not rules then
        texio.write_nl("term and log", "Package utqueant Warning: no vowel rules for the language '"
          .. language .. "'; using Latin")
        rules = vowels.rules(vowels.default_language)
      end
      first, last = vowels.find_center(source, rules)
      text.rule = nil
    end
    if first then
      local left, right, rule = measure(box, #source, first, last)
      if left and right then
        text.center = (left + right) / 2 / unit
        text.rule = text.rule == "elision" and "elision"
          or text.rule and (text.rule .. "/" .. rule) or rule
      end
    end
    text.rule = text.center and text.rule or "syllable"
    if #captured.words > 1 then text.words = find_words(box, captured.words, unit) end
    if captured.body then
      local left = measure(box, #source, captured.body, captured.body)
      text.lead = left and left / unit
    end
  end
  captured = nil
  return text
end

return M
