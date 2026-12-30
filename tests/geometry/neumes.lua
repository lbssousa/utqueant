-- Measures the distances between notes and around bars in the PDF of neumes.tex, without the package's own
-- report. Usage: texlua neumes.lua file.pdf font
local P = dofile((os.getenv("UTQUEANT_ROOT") or ".") .. "/tests/pdf.lua")
local T = dofile(P.root .. "/tests/lib.lua")
local tolerance = 0.05 -- pt
local mm = 72.27 / 25.4
local systems = P.systems(arg[1])
local head, flat, sharp, double_flat = 0xE0A4, 0xE260, 0xE262, 0xE264

-- What comes before each note: n = a note of the same group, g = another group
-- of the syllable, s = another syllable, w = another word, b = a bar.
local order = { "n", "g", "s", "w" }
local names = { n = "inside a group", g = "between groups", s = "between syllables", w = "between words" }
local phrase, melisma = "wngnngnsnsgwngnwngn", "wgnnngngnnggnnngngnngnnggnnngngnw"
-- on an unjustified line, in staff spaces, from ink to ink
local natural = { n = 0.7, g = 2.7, s = 3, w = 3.3 } -- decision A33
local minimum = 0.35 -- before an accidental inside a group
-- on a line with hardly any room to spare
local least = { g = 1.5, s = 1.8, w = 2.1 }

local before_bar, after_bar, bar_minimum = 2, 2.2, 0.5

local at, tight, loose = 0, 0, 0
local limited = 0 -- bars that an accidental keeps from the middle

-- A bar between two notes: the room to the next ink does not depend on an
-- accidental, and the bar is halfway between the heads if the accidental
-- leaves it the minimum. All in points. Returns the free room.
local function check_bar(label, system, before, ink, next_head, natural_line)
  local bars = {}
  for _, stroke in ipairs(P.strokes(system)) do
    if stroke.x1 > before and stroke.x2 < next_head then bars[#bars + 1] = stroke end
  end
  if not T.equal(#bars, 1, label .. ": bars before the note") then return end
  local bar, space = bars[1], system.space
  local room = bar.x1 - before + ink - bar.x2
  if natural_line then
    T.near(room, (before_bar + after_bar) * space, tolerance, label .. ": room around the bar")
  end
  T.check(ink - bar.x2 >= bar_minimum * space - tolerance, label .. ": the bar is too near the next ink")
  T.check(bar.x1 - before >= bar_minimum * space - tolerance, label .. ": the bar is too near the note before it")
  if ink - bar.x2 > bar_minimum * space + tolerance then
    T.near(bar.x1 - before, next_head - bar.x2, tolerance, label .. ": the bar is halfway between the heads")
  else
    limited = limited + 1
    T.check(ink < next_head and bar.x1 - before <= next_head - bar.x2 + tolerance, label .. ": the bar is as near the middle as it can be")
  end
  return room
end

-- One score, which may take several lines. full: every distance but those inside
-- a group is the minimum. Returns the places of its notes.
local function check_score(name, kinds, width, least_lines, full)
  local count, line, places = 0, 0, {}
  while count < #kinds do
    at, line = at + 1, line + 1
    local system, label = systems[at], ("%s, line %d"):format(name, line)
    if not T.check(system, label .. ": missing") then return places end
    local space = system.space
    local widest, narrowest = {}, {}
    local edge, sign, ledger
    local syllables = {}
    local room -- around the bars of this line
    local symbols = P.symbols(system, head, flat, sharp, double_flat)
    for _, g in ipairs(symbols) do
      local left, right = P.ink(g)
      if g.codes[1] ~= head then
        sign = left
      else
        count = count + 1
        local kind = kinds:sub(count, count)
        places[#places + 1] = left - system.x1
        if kind == "s" or kind == "w" or kind == "b" then syllables[#syllables + 1] = (left + right) / 2 end
        -- the ledger line of this note, if any
        local own
        for _, r in ipairs(system.rules) do
          if not P.is_extender(system, r) and r.x1 < left and r.x2 > right and r.x2 - r.x1 < 3 * space then own = r end
        end
        if edge and kind == "b" then
          local found = check_bar(("%s, note %d"):format(label, count), system, edge, sign or left, left, not width)
          if room and found then T.near(found, room, tolerance, ("%s, note %d: the same room around every bar"):format(label, count)) end
          room = room or found
        elseif edge then
          local white = ((sign or left) - edge) / space
          widest[kind] = math.max(widest[kind] or 0, white)
          narrowest[kind] = math.min(narrowest[kind] or math.huge, white)
          if not width then
            T.near(white * space, (sign and kind == "n" and minimum or natural[kind]) * space, tolerance,
              ("%s, note %d: distance %s"):format(label, count, names[kind]))
          elseif full and (least[kind] or sign) then
            T.near(white * space, (least[kind] or minimum) * space, tolerance, ("%s, note %d: minimum %s"):format(label, count, names[kind]))
          elseif kind == "n" then
            T.check(white >= minimum - tolerance / space, ("%s, note %d: too near the note before it"):format(label, count))
          end
          if width and kind == "n" and not sign then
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
check_score("tight", phrase, arg[2] == "Leland" and 84.85 or 81.85, 1, true) -- the heads of Leland are wider
check_score("narrow", phrase, 32, 3)
check_score("melisma, 160 mm", melisma, 160, 1)
check_score("melisma, 80 mm", melisma, 80, 2)
check_score("melisma, 34 mm", melisma, 34, 4)
local ungrouped = "wnsnwwwsnnw"
check_score("without groups", ungrouped, nil, 1)
check_score("without groups, 90 mm", ungrouped, 90, 1)
check_score("without groups, 54 mm", ungrouped, 54, 1)
check_score("without groups, 32 mm", ungrouped, 32, 2)
check_score("bars", "wbbbbb", nil, 1)
check_score("bars, 80 mm", "wbbbbb", 80, 1)
check_score("bars, 44.85 mm", "wbbbbb", 44.85, 1)
T.check(limited > 0, "an accidental limits the place of some bar")
T.equal(#systems, at, "number of systems")
T.check(tight > 0 and loose > 0, ("distances narrower and wider than the natural ones: %d and %d"):format(tight, loose))
T.finish("neumes " .. arg[2])
