local T = ...
local harmony = require("utqueant.harmony")
local pitch = require("utqueant.pitch")

local function check(input, expected)
  local pitches, names = {}, {}
  for token in input:gmatch("%S+") do
    pitches[#pitches + 1] = assert(pitch.parse(token)).pitches[1]
  end
  for i, symbol in ipairs(harmony.candidates(pitches)) do
    T.check(symbol.root and symbol.quality, "recognised symbol " .. symbol.text)
    names[i] = symbol.text
  end
  T.equal(table.concat(names, " "), expected, "candidates for " .. input)
end

check("", "")
check("c c'", "")
check("c dis g", "")
check("c e g fis", "")
check("c g", "C5")
check("e' c g c' c e", "C")
check("a d' fis,", "D/F#")
check("bes, des f", "Bbm")
check("c es ges", "Cdim")
check("c e gis", "Caug")
check("c d g", "Csus2 Gsus4/C")
check("c e g a", "Am7/C C6")
check("a, c e g", "Am7 C6/A")
check("c es g a", "Am7(b5)/C Cm6")
check("g b d' f'", "G7")
check("c e g b", "C7M")
check("c es g b", "Cm7M")
check("c es ges beses", "Cdim7")
check("c e gis bes", "C7(#5)")
check("c f g bes", "C7sus4")
check("fisis ais cis'", "F##dim")
