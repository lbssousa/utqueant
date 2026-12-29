-- Measures the space between the parts of a psalm tone, and the line breaks around them,
-- in the PDF of parts.tex, without the package's own report. Usage: texlua parts.lua file.pdf font
local P = dofile((os.getenv("UTQUEANT_ROOT") or ".") .. "/tests/pdf.lua")
local T = dofile(P.root .. "/tests/lib.lua")
local tolerance = 0.05 -- pt
local mm = 72.27 / 25.4
local systems = P.systems(arg[1])
local at = 0

-- What comes before each note: n = a note of the same syllable, s = another syllable, also
-- where a part begins inside a word, w = another word, p = another part, b = a bar.
local psalm = "-spwsnbwpwwbpwws"
local natural = { n = 0.7, s = 3, w = 3.3, p = 5 }
local least = { n = 0.35, s = 1.8, w = 2.1, p = 3.2 }

-- One line. kinds: its notes. width: in mm if it is justified; full: hardly any room to
-- spare. bars: how many. Every line has its spaces in the same order of size.
local function check(name, kinds, options)
  options = options or {}
  at = at + 1
  local system, label = systems[at], ("%d, %s"):format(at, name)
  if not T.check(system, label .. ": missing") then return end
  local space = system.space
  local notes = P.symbols(system, 0xE0A4, 0xE0A0)
  T.equal(#notes, #kinds, label .. ": notes")
  T.equal(#P.bars(system), options.bars or 0, label .. ": bars")
  if options.width then T.near(system.x2 - system.x1, options.width * mm, tolerance, label .. ": width") end
  local widest, narrowest = {}, {}
  for i = 2, math.min(#notes, #kinds) do
    local kind = kinds:sub(i, i)
    local _, edge = P.ink(notes[i - 1])
    local white = (P.ink(notes[i]) - edge) / space
    if natural[kind] then
      local text = ("%s: distance %s before note %d"):format(label, kind, i)
      if not options.width then T.near(white * space, natural[kind] * space, tolerance, text) end
      if options.full then T.check(white < least[kind] + 0.15, text .. " is near its minimum") end
      T.check(white * space >= least[kind] * space - tolerance, text .. " is not below its minimum")
      widest[kind] = math.max(widest[kind] or 0, white)
      narrowest[kind] = math.min(narrowest[kind] or math.huge, white)
    end
  end
  for i, kind in ipairs { "n", "s", "w" } do
    local wider = ({ "s", "w", "p" })[i]
    if widest[kind] and narrowest[wider] then
      T.check(narrowest[wider] > widest[kind], ("%s: %s is wider than %s"):format(label, wider, kind))
    end
  end
  return system
end

check("natural", psalm, { bars = 3 })
check("stretched", psalm, { bars = 3, width = 200 })
check("tighter", psalm, { bars = 3, width = 104 })
check("without parts", (psalm:gsub("p", "w")), { bars = 3 })
check("hardly any room", "-wpws", { width = arg[2] == "Leland" and 34.6 or 33.7, full = true })
-- the first line ends after the mediant, and in a narrower column after the flex
check("two lines, 1", psalm:sub(1, 11), { bars = 2, width = 90 })
check("two lines, 2", "-pwws", { bars = 1 })
check("three lines, 1", psalm:sub(1, 6), { bars = 1, width = 60 })
check("three lines, 2", "-wpww", { bars = 1, width = 60 })
check("three lines, 3", "-pwws", { bars = 1 })
check("no parts, 1", "-wwwww", { width = 50 })
check("no parts, 2", "-ww")
check("a whole cadence, 1", "-ww", { width = 50 })
check("a whole cadence, 2", "-wwwww")
check("a cadence that does not fit, 1", "-ww", { width = 30 })
check("a cadence that does not fit, 2", "-ww")
-- with the usual costs, the first of these lines would have six notes
check("after the mediant and not after a minor, 1", "-wpww", { bars = 1, width = 54 })
check("after the mediant and not after a minor, 2", "-bwpww", { bars = 1 })
check("after the flex and not after a minima, 1", "-wpww", { bars = 1, width = 54 })
check("after the flex and not after a minima, 2", "-bwpww", { bars = 1 })
check("after the mediant and not after the flex, 1", "-pwww", { bars = 1, width = 54 })
check("after the mediant and not after the flex, 2", "-bwpww", { bars = 1 })

-- After a recited text, in staff spaces from the last of its letters, twelve or count, to the next text
local function after_text(name, wanted, count)
  count = count or 12
  at = at + 1
  local system = systems[at]
  local letters = {}
  for _, g in ipairs(system.text) do if g.codes[1] == 0x61 then letters[#letters + 1] = g end end
  table.sort(letters, function(a, b) return a.x < b.x end)
  if not T.equal(#letters, count + 1, name .. ": letters") then return 0 end
  local _, edge = P.text_edges(letters[count])
  local white = (P.text_edges(letters[count + 1]) - edge) / system.space
  if wanted then T.near(white * system.space, wanted * system.space, tolerance, name) end
  return white
end
after_text("another part after a recited text", 4)
local word = after_text("a word after a recited text", 0.9)
T.check(after_text("another part inside the word of a recited text") < word, "a part that begins inside a word is not told apart by space")
do -- a text held over two notes: the distance inside their group, 0.7, tells how much a line is stretched
  local function apart()
    local notes = P.symbols(systems[at], 0xE0A0)
    if not T.equal(#notes, 2, "a held text: reciting notes") then return 0 end
    return (P.ink(notes[2]) - select(2, P.ink(notes[1]))) / systems[at].space
  end
  after_text("another part after a held text", 4, 24)
  local natural_apart = apart()
  local white = after_text("a held text, stretched", nil, 24)
  local stretch = 1 + (apart() - natural_apart) / 0.7
  T.check(stretch > 2, "a held text, stretched: only " .. stretch)
  T.near(white, 4 * stretch, 0.1, "a held text, stretched") -- in spaces: the errors count six times
end
after_text("the least white between two parts", 2.5)

-- The white between the texts of two parts, on one line: more than between two words, and
-- the same everywhere, because in this verse the texts decide it. wanted: if it is natural.
-- Each place is the text around it without spaces, with a bar where the white is.
local function texts(name, parts, words, wanted)
  at = at + 1
  local system, glyphs, text = systems[at], {}, ""
  for _, g in ipairs(system.text) do glyphs[#glyphs + 1] = g end
  table.sort(glyphs, function(a, b) return a.x < b.x end)
  local starts = {} -- by the place in the text
  for _, g in ipairs(glyphs) do
    starts[#text + 1] = g
    for _, code in ipairs(g.codes) do text = text .. utf8.char(code) end
  end
  local function white(place)
    local before, after = place:match("(.*)|(.*)")
    local from = text:find(before .. after, 1, true)
    if not T.check(from, ("%s: no '%s' in '%s'"):format(name, place, text)) then return 0 end
    local k = from + #before
    local g, last = starts[k], k - 1
    while not starts[last] do last = last - 1 end
    return (P.text_edges(g) - select(2, P.text_edges(starts[last]))) / system.space
  end
  local first = white(parts[1])
  if wanted then T.near(first * system.space, wanted * system.space, tolerance, name) else T.check(first > 4.3, name .. ": stretched") end
  for _, place in ipairs(parts) do T.near(white(place) * system.space, first * system.space, tolerance, name .. ": " .. place) end
  for _, place in ipairs(words) do T.check(white(place) < first - 0.5, ("%s: %s is %.2f, and a part %.2f"):format(name, place, white(place), first)) end
end
local all = { "cum|princ", "tis|tu", "ante|lu" }
texts("a verse, natural", all, { "bus|sanc", "rum|gé", "i|te." }, 4)
texts("a verse, stretched", all, { "bus|sanc", "rum|gé", "i|te." })
texts("a verse, line 1 of 2", { "cum|princ", "tis|tu" }, { "bus|sanc" })
texts("a verse, line 2 of 2", { "ante|lu" }, { "rum|gé", "i|te." }, 4)
T.equal(#systems, at, "systems")

T.finish("parts " .. (arg[2] or ""))
