-- Measures the bars of bar_places.tex in the PDF, without the package's own report.
-- Usage: texlua bar_places.lua file.pdf font
local P = dofile((os.getenv("UTQUEANT_ROOT") or ".") .. "/tests/pdf.lua")
local T = dofile(P.root .. "/tests/lib.lua")
local tolerance = 0.05 -- pt
local systems = P.systems(arg[1])
local at = 0
local function following(label)
  at = at + 1
  return T.check(systems[at], ("%d, %s: missing"):format(at, label)) and systems[at]
end

-- The first and last edges of what belongs to a bar, with the dots, in pt
local function bars(system)
  local first, last = math.huge, -math.huge
  for _, bar in ipairs(P.bars(system)) do first, last = math.min(first, bar.x1), math.max(last, bar.x2) end
  for _, dot in ipairs(P.symbols(system, 0xE044)) do
    local x1, x2 = P.ink(dot)
    first, last = math.min(first, x1), math.max(last, x2)
  end
  return first, last
end
-- the edges of the letters with this code
local function letters(system, code)
  local first, last = math.huge, -math.huge
  for _, g in ipairs(system.text) do
    if g.codes[1] == code then
      local x1, x2 = P.text_edges(g)
      first, last = math.min(first, x1), math.max(last, x2)
    end
  end
  return first, last
end
local m, a = 0x6D, 0x61

-- 1. midway between the end of the recited text and the first thing of the next note
for _, case in ipairs {
  { "a narrow syllable" }, { "a wide syllable" }, { "a star" }, { "two bars" }, { "a stretched line" },
} do
  local system = following(case[1])
  local first, last = bars(system)
  local _, finish = letters(system, m)
  local heads = P.symbols(system, 0xE0A4)
  local start = math.min(letters(system, a), (P.ink(heads[#heads])))
  -- the end of the text counts at the least distance between its notes, 0.35; here it is more
  local right = (first - finish) - (start - last)
  local more = (P.ink(heads[1]) - select(2, P.ink(P.symbols(system, 0xE0A0)[1]))) - 0.35 * system.space
  T.near(right, more, 2 * tolerance, case[1] .. ": the bar in the middle")
  T.check(first - finish > system.space - tolerance, case[1] .. ": 1.0 after the text")
end
do
  local system = following("the end of a line")
  local first, last = bars(system)
  T.check(first - select(2, letters(system, m)) > system.space - tolerance, "the end of a line: 1.0 after the text")
  T.near(last, system.x2, tolerance, "the end of a line: the bar at the margin")
  following("the next line")
  following("a text on two lines, 1")
  system = following("a text on two lines, 2")
  T.check(bars(system) - select(2, letters(system, m)) > system.space - tolerance, "a text on two lines: 1.0 after its end")
  system = following("a short text")
  local heads = P.symbols(system, 0xE0A4)
  first, last = bars(system)
  T.near(first - select(2, P.ink(heads[1])), P.ink(heads[2]) - last, 2 * tolerance, "a short text: between the heads")
end

-- 2. the signature is 1.0 from the bars on both sides, but 1.5 from a minima before it
for _, label in ipairs {
  "nothing wide", "a wide mark", "a wide text", "a wide syllable",
  "a maior", "a mark over a maior", "a wider mark over a maior", "a text under a maior", "a mark over a minima",
} do
  local system = following(label)
  local sharps, strokes = P.symbols(system, 0xE262), P.bars(system)
  if T.equal(#sharps, 2, label .. ": sharps") and T.equal(#strokes, 2, label .. ": bars") then
    T.near(P.ink(sharps[1]) - strokes[1].x2, (label:find("minima") and 1.5 or 1) * system.space, tolerance, label .. ": before the signature")
    T.near(strokes[2].x1 - select(2, P.ink(sharps[2])), system.space, tolerance, label .. ": after the signature")
  end
  local _, last = bars(system)
  local _, edge = letters(system, m)
  T.near(math.max(last, edge), system.x2, tolerance, label .. ": up to the margin")
end
-- 3. the line after a divided repeat is the same, whatever was recited before the bars
for _, bar in ipairs { "minimis, repeat-start, minimis", "repeat-both, virgula", "repeat-start", "repeat-end, signature, repeat-start, minimis" } do
  local wanted
  for _, label in ipairs { "nothing recited", "a text over two notes", "a text on a reciting note" } do
    label = bar .. ", " .. label
    following(label)
    local system = following(label)
    local places = { system.x2 - system.x1 }
    for _, g in ipairs(P.symbols(system, 0xE0A4)) do places[#places + 1] = P.ink(g) - system.x1 end
    for _, stroke in ipairs(P.bars(system)) do places[#places + 1] = stroke.x1 - system.x1 end
    places[#places + 1] = letters(system, a) - system.x1
    wanted = wanted or places
    T.equal(#places, #wanted, label .. ": objects")
    for i, x in ipairs(places) do T.near(x, wanted[i] or 0, tolerance, ("%s: place %d"):format(label, i)) end
  end
end
T.equal(#systems, at, "systems")

T.finish("bar places " .. (arg[2] or ""))
