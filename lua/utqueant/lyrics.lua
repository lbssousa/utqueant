-- utqueant/lyrics.lua: measures typeset texts and finds the vowel in the shaped glyphs.
-- Part of UtQueant. Copyright (C) 2026 Laercio de Sousa.
-- SPDX-License-Identifier: GPL-3.0-or-later

--
-- Each text is typeset exactly once, by TeX, in a box. While that box is
-- being built a temporary callback, placed before the font shaper, numbers
-- the characters with an attribute. After shaping, the numbers say which
-- characters each glyph stands for, so kerning and ligatures stay intact.
-- The callback exists only inside the utqueant environment.

local vowels = require("utqueant.vowels")
local M = {}

local glyph_id, glue_id, kern_id = node.id("glyph"), node.id("glue"), node.id("kern")
local disc_id, hlist_id, vlist_id = node.id("disc"), node.id("hlist"), node.id("vlist")
local attribute
local captured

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
  local data = font.getfont(n.font) or font.fonts[n.font]
  local char = data and data.characters and data.characters[n.char]
  local unicode = char and char.tounicode
  if type(unicode) == "string" and #unicode % 4 == 0 and unicode:match("^%x+$") then
    return utf16_text(unicode)
  end
  return n.char < 0x110000 and utf8.char(n.char) or ""
end

-- The text of a list, for the alternative text of the score. Characters from the
-- private areas mean nothing there; some fonts say U+FFFD for them.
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
      if n.head then out[#out + 1] = plain_text(n.head) end
    end
  end
  return table.concat(out)
end

-- Number the glyphs; remove [ ] around a manual centre and a final hyphen,
-- which only says that the word continues.
local function number_characters(head)
  local glyphs = {}
  for n in node.traverse_id(glyph_id, head) do glyphs[#glyphs + 1] = n end
  local list = {}
  local first, last
  local manual_open, manual_close
  if captured.lyric then
    for i, n in ipairs(glyphs) do
      if n.char == 91 and not manual_open then
        manual_open = i
      elseif n.char == 93 and manual_open and i > manual_open + 1 then
        manual_close = i
        break
      end
    end
  end
  for i, n in ipairs(glyphs) do
    local drop = manual_close and (i == manual_open or i == manual_close)
    if captured.lyric and i == #glyphs and i > 1 and n.char == 45 then
      captured.continues, drop = true, true
    end
    if drop then
      head = node.remove(head, n)
      node.free(n)
    else
      list[#list + 1] = { char = n.char, font = n.font }
      node.set_attribute(n, attribute, #list)
      if manual_close and i > manual_open and i < manual_close then
        first, last = first or #list, #list
      end
    end
  end
  captured.chars, captured.first, captured.last = list, first, last
  captured.plain = plain_text(head)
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

function M.begin(lyric)
  captured = { lyric = lyric, chars = {}, level = tex.currentgrouplevel }
end

local function advance(char)
  local data = font.getfont(char.font) or font.fonts[char.font]
  local c = data and data.characters[char.char]
  return c and c.width or 0
end

-- Edges of the characters first..last in the shaped list, in sp.
local function measure(list, count, first, last)
  local glyphs, x = {}, 0
  for n in node.traverse(list.head) do
    local width
    if n.id == glyph_id then
      width = n.width
      local index = node.get_attribute(n, attribute)
      if index then glyphs[#glyphs + 1] = { x = x, width = width, index = index } end
    elseif n.id == kern_id then
      width = n.kern
    elseif n.id == glue_id then
      width = node.effective_glue(n, list)
    else
      width = n.width or 0
    end
    x = x + math.floor(width + 0.5)
  end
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

-- Take over the box and describe it. unit is the staff space in sp.
function M.finish(register, unit, language)
  local box = node.copy_list(tex.box[register])
  local text = {
    box = box, width = box.width / unit, height = box.height / unit, depth = box.depth / unit,
    continues = captured.continues or false,
  }
  local source = {}
  for i, c in ipairs(captured.chars) do source[i] = utf8.char(c.char) end
  text.source = table.concat(source)
  text.plain = captured.plain or ""
  if captured.lyric and #source > 0 then
    local first, last = captured.first, captured.last
    text.rule = "manual"
    if not first then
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
        text.rule = text.rule and (text.rule .. "/" .. rule) or rule
      end
    end
    text.rule = text.center and text.rule or "syllable"
  end
  captured = nil
  return text
end

return M
