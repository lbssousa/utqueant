-- Two voices on the only staff of a score and on the staves of an organ, read from the PDF of
-- shared_staff.tex and compared with a list written by hand.
-- Usage: texlua tests/geometry/shared_staff.lua file.pdf font
local P = dofile((os.getenv("UTQUEANT_ROOT") or ".") .. "/tests/pdf.lua")
local T = dofile(P.root .. "/tests/lib.lua")
local pdf, name = P.systems(arg[1]), arg[2]
local reader = assert(loadfile(P.root .. "/tests/objects.lua"))(P, name)

-- For each staff, from left to right and at one place from top to bottom:
--   a head: its step from the middle line, then u or d for each stem that begins at it, so
--   that the other notes of a chord have none;
--   r: a rest;  #, b, n: an accidental, also of a signature;  |: a stroke of a bar on this staff.
-- curves: how many turn up and how many down. lyrics: the lines of text below the first
-- staff, without spaces and hyphens. symbols: each chord symbol, over a head of a staff
-- (its number there, from left to right and from top to bottom).
-- between: the strokes between the two staves of an organ.
local expected = {
  { "# -5ud | -2u -5d -1u -2d | 0u -2d 1u -4d | 2u -2d -3d -2d | 2u -2d | |", curves = { "1 1" },
    lyrics = { "OcomeandpraisetheName" }, symbols = { "D7 1.1", "G 1.2", "C 1.6", "D7 1.12" } },
  { "b -3u -6d -2u -4d # -1u -3d | r -7d -3d n 0u r -1u | -2u -5d -1u n 0u -2u -4d -1d -3u | |", curves = { "0 0" },
    lyrics = { "HolyGodonhigh", "LambofGodonhigh", "Nowandnowforaye" } },
  { "1u -4d -3d | 0u -2d", curves = { "0 0" }, lyrics = { "Higher", "Deeplylow" } },
  { "-2u -4d -3d -1u -3d |", curves = { "1 1" }, guides = 2 },
  { "-1u -3d 0u -2d # # | | n 1u -1d |", curves = { "1 1" }, guides = 2, dots = 2 },
  { "# # 2u 0d r | |", curves = { "0 0" }, dots = 2 },
  { "b -3u -2u -1u | 0d | |", "b -6u -8d -4u -8d -3u -6d | -3u -5d | |", "b 2u -5d -1d 2ud 2u -2d 3u 5u",
    curves = { "0 0", "1 1", "0 0" }, lyrics = { "Bethoumylight" }, symbols = { "F 1.1", "B 1.4" }, between = 3 },
  { "-2u -1u | 0d | |", "-5u -7d -6d | -2u -5d | |", "7d 3 3 -4u", curves = { "0 0", "0 0", "0 0" }, between = 3 },
  -- the bar of the lower voice of the left hand is the bar of both hands, and not of the voice;
  -- it is drawn from the staff that has it
  { "-2u -1u", "-5 -7u -4 -6u", "3u -4d -2d | | 4u -1d", curves = { "0 0", "0 0", "0 0" }, between = 2 },
  { "-2u -4d | -1u -3d | |", curves = { "0 0" }, lyrics = { "Tenor", "Intonatio", "Fine", "D.C." } },
  { "# 0 -2ud -5 n -2u -1 -3d -5 # -4 3 1u -3d | |", curves = { "0 1" }, lyrics = { "PraisetheLord" }, symbols = { "G 1.1", "C 1.9" } },
  { "-2u -1u | |", "0 -2u -4d -6 0 -2u -3d -5 -2d -4 | |", "7 5u 3d -4 4u 2d -5", curves = { "0 0", "2 0", "0 0" }, lyrics = { "Amen" }, between = 2 },
  { "5 3u 1d -2 4 2u 0d -2 | |", "3 1u -1d -8 3 0u -2d -4", curves = { "0 0", "0 0" }, lyrics = { "Amen" }, between = 2 },
}

local codes = { [0xE260] = "b", [0xE261] = "n", [0xE262] = "#" }
-- The list of a staff
local function read(items)
  local found, heads, curves = {}, {}, { 0, 0 }
  local function add(item, text) found[#found + 1] = { x = (item.x1 + item.x2) / 2, x1 = item.x1, y = item.y or item.y1, text = text } end
  for _, item in ipairs(items) do
    if item.kind == "head" then
      local own = {}
      for _, stem in ipairs(items) do
        if stem.kind == "stem" and stem.x1 > item.x1 - 0.03 and stem.x2 < item.x2 + 0.03 then
          if math.abs(stem.y1 - item.y) < 0.3 then own[1] = "u" elseif math.abs(stem.y2 - item.y) < 0.3 then own[#own + 1] = "d" end
        end
      end
      add(item, ("%d%s"):format(math.floor(2 * item.y + 0.5), table.concat(own)))
      heads[#heads + 1] = found[#found]
    elseif item.kind == "rest" then add(item, "r")
    elseif item.kind == "sign" then add(item, codes[item.code])
    elseif item.kind == "bar" and item.y2 > -1.9 and item.y1 < 1.9 then add(item, "|")
    elseif item.kind == "curve" then curves[item.up and 1 or 2] = curves[item.up and 1 or 2] + 1 end
  end
  local function order(a, b)
    if math.abs(a.x - b.x) > 0.05 then return a.x < b.x end
    return a.y > b.y
  end
  table.sort(found, order)
  table.sort(heads, order)
  local text = {}
  for i, item in ipairs(found) do text[i] = item.text end
  return table.concat(text, " "), heads, curves
end

T.equal(#pdf.leaks, 0, "graphics state")
local at = 0
for number, wanted in ipairs(expected) do
  local label = ("%s, system %d, "):format(name, number)
  local top, heads, symbols, lyrics, between, guides, dots = pdf[at + 1], {}, {}, {}, 0, 0, 0
  for i, list in ipairs(wanted) do
    local row = pdf[at + i]
    if not T.check(row, label .. "staff " .. i) then break end
    local items = reader.objects(row)
    local text, own, curves = read(items)
    T.equal(text, list, label .. "staff " .. i)
    T.equal(table.concat(curves, " "), wanted.curves[i], label .. "curves that turn up and down on staff " .. i)
    heads[i] = own
    for _, item in ipairs(items) do
      if item.kind == "bar" and (item.y1 < -4 or item.y2 > 4) then between = between + 1 end
    end
    guides = guides + #row.polygons
    dots = dots + #P.symbols(row, 0xE044)
    local chant = {}
    for _, g in ipairs(row.text) do
      if g.font:find("LMSans") then symbols[#symbols + 1] = g else chant[#chant + 1] = g end
    end
    for _, line in ipairs(P.lines { text = chant }) do lyrics[#lyrics + 1] = line.text:gsub("[-‐]", "") end
  end
  at = at + #wanted
  T.equal(table.concat(lyrics, "/"), table.concat(wanted.lyrics or {}, "/"), label .. "text")
  T.equal(between, wanted.between or 0, label .. "strokes between the staves")
  if wanted.guides then T.equal(guides, wanted.guides, label .. "guides of both voices") end -- the only polygons there
  T.equal(dots, wanted.dots or 0, label .. "repeat dots")
  -- the letters of the symbols, and where each one begins
  table.sort(symbols, function(a, b) return a.x < b.x end)
  local letters = 0
  for _, text in ipairs(wanted.symbols or {}) do
    local symbol, staff, head = text:match("^(%S+) (%d+)%.(%d+)$")
    local first, read_back = symbols[letters + 1], ""
    for k = 1, #symbol do
      local g = symbols[letters + k]
      read_back = read_back .. (g and utf8.char(g.codes[1]) or "?")
    end
    letters = letters + #symbol
    T.equal(read_back, symbol, label .. "a chord symbol")
    local note = heads[tonumber(staff)][tonumber(head)]
    if first and note then
      T.near((first.x - top.x1) / top.space, note.x1, 0.15, label .. "the symbol " .. symbol .. " stands at its note")
      T.near(first.y, symbols[1].y, 0.01, label .. "the symbols are in one row")
    end
  end
  T.equal(#symbols, letters, label .. "letters of symbols")
end
T.equal(at, #pdf, name .. ": staves")
T.finish("shared staff " .. name)
