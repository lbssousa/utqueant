-- utqueant/alternative.lua: the alternative text of a score, for screen readers.
-- Part of uTqueanT. Copyright (C) 2026 Laercio de Sousa.
-- SPDX-License-Identifier: GPL-3.0-or-later

--
-- No TeX calls here. lyrics.lua gives the words of each syllable, and
-- render.lua and utqueant.sty write the result to the PDF.

local M = {}

-- One line, without spaces at the ends.
local function tidy(text)
  return (text:gsub("%s+", " "):gsub("^ ", ""):gsub(" $", ""))
end

-- Leaves out the daggers and asterisks (also U+2217, the one of
-- \textasteriskcentered). A word that has nothing else but punctuation goes with
-- them: "* ij." gives "ij.", and "(*)" gives nothing. The second value says
-- whether the text begins with one.
local signs = { "†", "∗", "%*" }
local function without_signs(text)
  local out, first = {}, nil
  for word in text:gmatch("%S+") do
    local rest, begins = word, false
    for _, sign in ipairs(signs) do
      begins = begins or word:find("^" .. sign) ~= nil
      rest = rest:gsub(sign, "")
    end
    local kept = rest == word or rest:find("[^%p]")
    if kept then out[#out + 1] = rest end
    if first == nil then first = begins or not kept end
  end
  return table.concat(out, " "), first
end

-- The words of one stanza, from the syllables of notes and of any other event. A
-- syllable that continues joins the next one; one without any text, as under a
-- melisma, changes nothing. A dagger or an asterisk at the beginning of a text ends
-- the word before it; one inside a text or at its end is only left out. The text of
-- a bar is read at its place; if a word crosses the bar, after that word.
local function words(score, stanza)
  local out, joined = {}, true
  local waiting = {} -- texts of bars that a word crosses
  local function release()
    table.move(waiting, 1, #waiting, #out + 1, out)
    waiting = {}
  end
  for _, voice in ipairs(score.voices) do
    for _, event in ipairs(voice.events) do
      local syllable = event.syllables and event.syllables[stanza]
      local plain = syllable and syllable.text and syllable.text.plain or ""
      local text, sign = without_signs((plain:gsub("\u{203F}", " "):gsub("\u{2040}", " ")))
      joined = joined and not sign
      if text ~= "" and event.kind == "bar" and joined and #out > 0 then
        waiting[#waiting + 1] = " " .. text
      elseif text ~= "" then
        if not joined then release() end
        out[#out + 1] = (joined and "" or " ") .. text
        joined = syllable.text.continues
      end
      if not joined then release() end
    end
    release()
    joined = false -- a word does not go on in another voice
  end
  return tidy(table.concat(out))
end

-- The text of the user or, if it is empty, the prefix followed by the lyrics:
-- "Musical score: Gloria Patri". Several stanzas have their numbers, unless the
-- lyrics begin with one. A prefix with its own punctuation gets no colon, and one
-- without anything else is like an empty one.
function M.text(score, given, prefix)
  given, prefix = tidy(given), tidy(prefix)
  if given ~= "" then return given end
  if not prefix:find("[^%p%s]") then prefix = "Musical score" end
  local stanzas = {}
  for stanza = 1, score.stanzas do
    local text = words(score, stanza)
    if text ~= "" then
      local numbered = score.stanzas > 1 and not text:match("^%d")
      stanzas[#stanzas + 1] = numbered and ("%d. %s"):format(stanza, text) or text
    end
  end
  if #stanzas == 0 then return (prefix:gsub(" *:$", "")) end
  return prefix .. (prefix:find("[:;.,!?%-]$") and " " or ": ") .. table.concat(stanzas, " ")
end

-- A PDF string in UTF-16BE, in hexadecimal digits: no character is special.
function M.pdf_string(text)
  local out = { "<FEFF" }
  for _, code in utf8.codes(text) do
    if code >= 0x10000 then
      code = code - 0x10000
      out[#out + 1] = ("%04X%04X"):format(0xD800 + (code >> 10), 0xDC00 + (code & 0x3FF))
    else
      out[#out + 1] = ("%04X"):format(code)
    end
  end
  out[#out + 1] = ">"
  return table.concat(out)
end

return M
