-- utqueant/signs.lua: the signs of liturgical books, how they are written and drawn.
-- Part of UtQueant. Copyright (C) 2026 Laercio de Sousa.
-- SPDX-License-Identifier: GPL-3.0-or-later

--
-- The drawings are those of the font greextra of the Gregorio project (OFL),
-- distributed with GregorioTeX. The versicle, response and antiphon signs are
-- made as Gregorio makes them (\Vbar, \Rbar and \Abar in
-- gregoriotex-symbols.tex, Copyright (C) 2008-2025 The Gregorio Project): a
-- letter of the text font with a stroke of greextra over it.

local M = {}

M.font_file = "greextra.ttf"
M.font_name = "greextra"

-- The size of greextra for a cross alone in a mark, above or below a bar, in staff
-- spaces. Everywhere else a sign has the size of the text.
M.staff_em = 2.5

-- glyph: the name in greextra, because the codes are private and may change.
-- text: what the sign gives when it is copied from the PDF.
-- lyric: the sign belongs to the lyrics. It cannot be in a mark, and it ends the
-- word before it.
M.signs = {
  dagger = { glyph = "Dagger", char = 0x2020, text = "†", lyric = true },
  star = { glyph = "StarSix", char = 0x2A, text = "*", lyric = true },
  cross = { glyph = "Cross", char = 0x2720, text = "✠" },
  versicle = { letter = 0x56, stroke = "VBar", char = 0x2123, text = "℣", place = 0.39 },
  response = { letter = 0x52, stroke = "RBar", char = 0x211F, text = "℟", place = 0.84 },
  antiphon = { letter = 0x41, stroke = "ABar", text = "A/", place = 0.64 }, -- no code point of its own
}

local by_char, by_letter = {}, {}
for name, sign in pairs(M.signs) do
  sign.name = name
  if sign.char then by_char[sign.char] = sign end
  if sign.letter then by_letter[sign.letter] = sign end
end

-- The sign that is drawn whole for this character: the dagger, the star or the
-- cross.
function M.whole(char)
  local sign = by_char[char]
  return sign and sign.glyph and sign
end

-- The versicle or the response, written with its own character.
function M.barred(char)
  local sign = by_char[char]
  return sign and sign.letter and sign
end

-- The sign that a text starts with when these are its first three characters:
-- V/. R/. or A/.
function M.written(first, second, third)
  return second == 0x2F and third == 0x2E and by_letter[first] or nil
end

-- Gregorio gives the place of each stroke for the font Libertine, in ems, one for
-- each shape. Measured on that font, they all put the middle of the stroke at
-- nearly the same part of the width of the letter: 0.39 for V, 0.84 for R and
-- 0.64 for A. This is sign.place. It gives his places back to within 0.03 em (0.05
-- for the bold italic A), and it suits other fonts, whose letters have other
-- widths. In a slanted font the width is that of the letter set upright again,
-- halfway up.
--
-- letter: { left, right, height } of its ink; stroke: { left, right } of its ink,
-- for a size of 1; slant: horizontal shift for each unit of height; size: that of
-- the font of the stroke. Returns the place of the origin of the stroke.
function M.stroke_place(sign, letter, stroke, slant, size)
  local left, right = letter.left, letter.right
  local middle = slant * letter.height / 2
  -- V has its widest part at the top, A and R at the baseline
  local shift = sign.name == "versicle" and -middle or middle
  left, right = left + shift, right + shift
  local x = left + sign.place * (right - left)
  return x - size * (stroke.left + stroke.right) / 2
end

-- The size of greextra for a letter whose capitals have this height, so that the
-- stroke passes them as much as in Libertine, where they are 0.647 high.
function M.stroke_size(height) return height / 0.647 end

return M
