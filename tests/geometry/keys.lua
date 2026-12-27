-- Measures key signatures in the PDF of keys.tex, without the package's own
-- report. Usage: texlua keys.lua file.pdf font
local P = dofile((os.getenv("UTQUEANT_ROOT") or ".") .. "/tests/pdf.lua")
local T = dofile(P.root .. "/tests/lib.lua")
local tolerance = 0.05 -- pt
local mm = 72.27 / 25.4
local systems = P.systems(arg[1])
local head = 0xE0A4
local flat, natural, sharp, double_sharp, double_flat = 0xE260, 0xE261, 0xE262, 0xE263, 0xE264

-- Distances in staff spaces, between the ink of neighbours.
local clef_gap, sign_gap, music_gap, mark_gap = 0.5, 0.1, 1.2, 0.6

-- The conventional signatures, by the notes that carry the signs, and the note
-- on the centre line. Written out here, apart from the tables of the package.
local clefs = {
  treble = { glyph = 0xE050, y = -1, centre = "B4", sharps = "F5 C5 G5 D5 A4 E5 B4", flats = "B4 E5 A4 D5 G4 C5 F4" },
  treble_8 = { glyph = 0xE052, y = -1, centre = "B3", sharps = "F4 C4 G4 D4 A3 E4 B3", flats = "B3 E4 A3 D4 G3 C4 F3" },
  bass = { glyph = 0xE062, y = 1, centre = "D3", sharps = "F3 C3 G3 D3 A2 E3 B2", flats = "B2 E3 A2 D3 G2 C3 F2" },
  alto = { glyph = 0xE05C, y = 0, centre = "C4", sharps = "F4 C4 G4 D4 A3 E4 B3", flats = "B3 E4 A3 D4 G3 C4 F3" },
  tenor = { glyph = 0xE05C, y = 1, centre = "A3", sharps = "F3 C4 G3 D4 A3 E4 B3", flats = "B3 E4 A3 D4 G3 C4 F3" },
}
local function step(name) return ("CDEFGAB"):find(name:sub(1, 1)) + 7 * tonumber(name:sub(2)) end

-- One system: the clef, the signature, then the notes, whose signs are given
-- by the index of the note. Returns the ink of the signature.
local function check_system(name, system, clef_name, key, signs)
  local clef, space = clefs[clef_name], system.space
  local glyphs = {}
  for _, g in ipairs(system.music) do glyphs[#glyphs + 1] = g end
  table.sort(glyphs, function(a, b) return a.x < b.x end)
  local found = table.remove(glyphs, 1)
  if not T.check(found and found.codes[1] == clef.glyph, name .. ": the clef comes first") then return {} end
  T.near(found.y, system.y + clef.y * space, tolerance, name .. ": height of the clef")
  local _, edge = P.ink(found)
  local gap, ink, index = clef_gap, {}, 0
  for note in (key > 0 and clef.sharps or clef.flats):gmatch("%S+") do
    index = index + 1
    if index > math.abs(key) then break end
    local label = ("%s, sign %d of the signature"):format(name, index)
    local sign = table.remove(glyphs, 1)
    if not sign then T.check(false, label .. " is missing") return ink end
    T.equal(sign.codes[1], key > 0 and sharp or flat, label)
    T.near(sign.y - system.y, (step(note) - step(clef.centre)) / 2 * space, tolerance, label .. ": height")
    local x1, x2, y1, y2 = P.ink(sign)
    T.near(x1 - edge, gap * space, tolerance, label .. ": distance from the previous symbol")
    ink[index] = { x1 = x1, x2 = x2, y1 = y1, y2 = y2 }
    edge, gap = x2, sign_gap
  end
  if T.check(glyphs[1], name .. ": there are notes") then
    T.near(P.ink(glyphs[1]) - edge, music_gap * space, tolerance, name .. ": distance from the signature to the music")
  end
  local count, pending = 0, nil
  for _, g in ipairs(glyphs) do
    if g.codes[1] == head then
      count = count + 1
      local wanted = signs and signs[count]
      T.equal(pending and pending.codes[1], wanted, ("%s, note %d: sign"):format(name, count))
      if pending then
        T.near(pending.y, g.y, tolerance, ("%s, note %d: height of the sign"):format(name, count))
        local _, right = P.ink(pending)
        T.near(P.ink(g) - right, 0.2 * space, tolerance, ("%s, note %d: distance of the sign"):format(name, count))
      end
      pending = nil
    else
      T.check(not pending, name .. ": two signs before one note")
      pending = g
    end
    local _, right = P.ink(g)
    T.check(right <= system.x2 + tolerance, name .. ": a symbol after the line")
  end
  T.check(not pending, name .. ": a sign without a note")
  return ink, count
end

local at = 0
local function next_system()
  at = at + 1
  return systems[at]
end

-- A score over several lines: the signature is on each one.
local function check_lines(name, clef, key, width, notes, signs)
  local seen, line = 0, 0
  while seen < notes do
    line = line + 1
    local system = next_system()
    local label = ("%s, line %d"):format(name, line)
    if not T.check(system, label .. ": missing") then return end
    local own = {}
    for i, sign in pairs(signs or {}) do own[i - seen] = sign end
    local _, count = check_system(label, system, clef, key, own)
    if not count or count == 0 then return end
    seen = seen + count
    if seen < notes then T.near(system.x2 - system.x1, width * mm, tolerance, label .. ": justified") end
  end
  T.equal(seen, notes, name .. ": notes")
  T.check(line > 1, name .. ": there is a second line")
end

for _, clef in ipairs { "treble", "treble_8", "bass", "alto", "tenor" } do
  for _, key in ipairs { 7, -7 } do check_lines(("%s %d"):format(clef, key), clef, key, 36, 8) end
end
check_lines("narrow", "treble", 7, 24, 3, { [3] = natural })

check_system("two sharps", next_system(), "treble", 2,
  { [2] = natural, [3] = natural, [5] = natural, [7] = flat, [8] = double_sharp })
check_system("three flats", next_system(), "bass", -3,
  { [1] = natural, [4] = natural, [6] = natural, [7] = double_flat, [8] = sharp })
check_system("no signature", next_system(), "treble", 0, { [2] = sharp, [3] = flat })
check_system("one flat", next_system(), "tenor", -1, { [2] = natural })

-- Marks and lyrics keep away from the signature. 0.65 of the size is less than
-- the height of the tall letters.
for _, case in ipairs { { "treble", 7, 2, 3 }, { "bass", -7, 2, 3 }, { "bass", -7, 1, 1 } } do
  for line = 1, case[3] do
    local system = next_system()
    local name = ("text near the signature, %s, line %d"):format(case[1], line)
    if not T.check(system, name .. ": missing") then break end
    local ink = check_system(name, system, case[1], case[2])
    local lines, touched = P.lines(system), 0
    T.equal(#lines, case[4], name .. ": lines of text")
    for _, text in ipairs(lines) do
      -- the lyrics are on one line; its first word is the one of interest
      local word = text.text:match("^Quemadmodum") or text.text
      local final = text.chars[#word].glyph
      local x1, x2 = text.glyphs[1].x, final.x + final.width
      local limit
      for _, sign in ipairs(ink) do
        if sign.x1 < x2 and sign.x2 > x1 then
          if text.y > system.y then limit = math.max(limit or -math.huge, sign.y2)
          else limit = math.min(limit or math.huge, sign.y1) end
        end
      end
      if T.check(limit, name .. ": '" .. text.text .. "' reaches the signature") then
        if text.y > system.y then
          T.check(text.y >= limit + mark_gap * system.space - tolerance, name .. ": the mark above touches the signature")
        else
          T.check(text.y + 0.65 * text.glyphs[1].size <= limit - mark_gap * system.space + tolerance,
            name .. ": '" .. text.text .. "' below touches the signature")
        end
      end
    end
  end
end
T.equal(#systems, at, "number of systems")
T.finish("keys " .. arg[2])
