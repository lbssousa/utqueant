-- Measures the heights of the marks of above.tex in its PDF.
-- Usage: texlua above.lua file.pdf font
local P = dofile((os.getenv("UTQUEANT_ROOT") or ".") .. "/tests/pdf.lua")
local T = dofile(P.root .. "/tests/lib.lua")
local systems = P.systems(arg[1])
T.equal(#systems, 3, "scores")
local comma = P.symbols(systems[2], 0xE4CE)[1]
local _, _, _, comma_top = P.ink(comma)
local _, _, _, note_top = P.ink(P.symbols(systems[3], 0xE0A4)[2])
for i, wanted in ipairs {
  { "℣✠Ora℟.ij.℣✠ij.℟a", 2.8 }, -- the top of a minima
  { "ij.℣ij.✠", (comma_top - systems[2].y) / systems[2].space },
  { "℣℣ij.ij.✠", (note_top - systems[3].y) / systems[3].space },
} do
  local system = systems[i]
  local line = P.lines(system)[1]
  T.equal(line.text, wanted[1], ("score %d: all the marks on one baseline"):format(i))
  -- the lowest ink, that of the letter j, is 0.6 spaces beyond it
  local depth = 0
  for _, char in ipairs(line.chars) do
    local g = char.glyph
    if g.codes[1] == 0x6A or g.codes[1] == 0x133 then depth = math.min(depth, P.text_font(g)[2] * g.size) end
  end
  T.check(depth < 0, ("score %d: a letter goes below the baseline"):format(i))
  T.near((line.y + depth - system.y) / system.space - wanted[2], 0.6, 0.03, ("score %d: height"):format(i))
end
T.finish("above " .. arg[2])
