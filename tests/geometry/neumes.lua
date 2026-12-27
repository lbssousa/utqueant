-- Measures neumatic groups in the PDF of neumes.tex, without the package's own
-- report. Usage: texlua neumes.lua file.pdf font
local P = dofile((os.getenv("UTQUEANT_ROOT") or ".") .. "/tests/pdf.lua")
local T = dofile(P.root .. "/tests/lib.lua")
local tolerance = 0.05 -- pt
local mm = 72.27 / 25.4
local systems = P.systems(arg[1])
local head, flat, sharp = 0xE0A4, 0xE260, 0xE262

-- What comes before each note: n = a note of the same group, g = another group
-- of the syllable, s = another syllable, w = another word.
local order = { "n", "g", "s", "w" }
local names = { n = "inside a group", g = "between groups", s = "between syllables", w = "between words" }
local phrase, melisma = "wngnngnsnsgwngnwngn", "wgnnngngnnggnnngngnngnnggnnngngnw"
-- on an unjustified line, in staff spaces, from ink to ink
local natural = { n = 0.35, g = 1.2, s = 1.6, w = 2.4 }
local minimum = 0.15 -- before an accidental inside a group

local at, tight, loose = 0, 0, 0

-- One score, which may take several lines. Returns the places of its notes.
local function check_score(name, kinds, width, least_lines)
  local count, line, places = 0, 0, {}
  while count < #kinds do
    at, line = at + 1, line + 1
    local system, label = systems[at], ("%s, line %d"):format(name, line)
    if not T.check(system, label .. ": missing") then return places end
    local space = system.space
    local widest, narrowest = {}, {}
    local edge, sign, ledger
    local syllables = {}
    local symbols = P.symbols(system, head, flat, sharp)
    for _, g in ipairs(symbols) do
      local left, right = P.ink(g)
      if g.codes[1] ~= head then
        sign = left
      else
        count = count + 1
        local kind = kinds:sub(count, count)
        places[#places + 1] = left - system.x1
        if kind == "s" or kind == "w" then syllables[#syllables + 1] = (left + right) / 2 end
        -- the ledger line of this note, if any
        local own
        for _, r in ipairs(system.rules) do
          if r.x1 < left and r.x2 > right and r.x2 - r.x1 < 3 * space then own = r end
        end
        if edge then
          local white = ((sign or left) - edge) / space
          widest[kind] = math.max(widest[kind] or 0, white)
          narrowest[kind] = math.min(narrowest[kind] or math.huge, white)
          if not width then
            T.near(white * space, (sign and kind == "n" and minimum or natural[kind]) * space, tolerance,
              ("%s, note %d: distance %s"):format(label, count, names[kind]))
          elseif kind == "n" and not sign then
            if white < 0.9 * natural.n then tight = tight + 1 elseif white > 1.5 * natural.n then loose = loose + 1 end
          end
          if ledger and own and kind ~= "n" then
            T.check(own.x1 - ledger.x2 > 0.1 * space, ("%s, note %d: its ledger line touches another group"):format(label, count))
          end
        else
          T.check(kind ~= "n", label .. ": the line begins inside a group")
        end
        edge, sign, ledger = right, nil, own
      end
    end
    T.check(edge, label .. ": there are notes")
    if not edge then return places end
    local reach, last = 0, nil -- the widest distance of the kinds before
    for _, kind in ipairs(order) do
      if widest[kind] then
        T.check(narrowest[kind] >= reach + 0.1, ("%s: %.2f spaces %s, after %.2f %s")
          :format(label, narrowest[kind], names[kind], reach, last and names[last] or "(nothing)"))
        reach, last = widest[kind], kind
      end
    end
    if width then
      T.near(system.x2 - system.x1, width * mm, tolerance, label .. ": justified")
    end
    -- the lyrics: each syllable under its first note, hyphens halfway
    local text = P.lines(system)[1]
    local found = {}
    for i, char in ipairs(text and text.chars or {}) do
      local g = char.glyph
      if g.codes[1] == 0x61 then
        found[#found + 1] = g.x + g.width / 2
      elseif i < #text.chars then
        local before, after = text.chars[i - 1].glyph, text.chars[i + 1].glyph
        T.near(g.x + g.width / 2, (before.x + before.width + after.x) / 2, tolerance, label .. ": a hyphen halfway")
      end
    end
    T.equal(#found, #syllables, label .. ": syllables")
    for i, x in ipairs(syllables) do T.near(found[i], x, tolerance, ("%s: syllable %d under its first note"):format(label, i)) end
  end
  T.equal(count, #kinds, name .. ": notes")
  T.check(line >= least_lines, ("%s: only %d lines"):format(name, line))
  return places
end

local short = check_score("shorthand", phrase, nil, 1)
local long = check_score("linked elements", phrase, nil, 1)
for i, x in ipairs(short) do T.near(long[i], x, 0.001, "both forms: place of note " .. i) end
check_score("wide", phrase, 165, 1)
check_score("tight", phrase, 74, 1)
check_score("narrow", phrase, 32, 3)
check_score("melisma, 160 mm", melisma, 160, 1)
check_score("melisma, 80 mm", melisma, 80, 2)
check_score("melisma, 34 mm", melisma, 34, 4)
T.equal(#systems, at, "number of systems")
T.check(tight > 0 and loose > 0, ("distances narrower and wider than the natural ones: %d and %d"):format(tight, loose))
T.finish("neumes " .. arg[2])
