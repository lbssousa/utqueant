-- Random music with chord symbols on one to four staves, laid out with a real font: no
-- symbol touches another one or the music, all stand in one row, and none passes the margin.
-- Usage: texlua tests/geometry/symbols_random.lua font [first seed] [count]
-- To repeat a failure, give its seed and 1.
local P = dofile((os.getenv("UTQUEANT_ROOT") or ".") .. "/tests/pdf.lua")
local T = dofile(P.root .. "/tests/lib.lua")
local smufl = require("utqueant.smufl")
local model = require("utqueant.model")
local layout = require("utqueant.layout")
local distances = layout.distances
local separation, distance, clearance = distances.chord_symbol_separation[2], distances.chord_symbol_distance[2], distances.chord_symbol_clearance[2]
local name, first, count = arg[1], tonumber(arg[2] or 1), tonumber(arg[3] or 300)
kpse.set_program_name("luatex")
local font
for _, file in ipairs(smufl.metadata_names(name)) do
  local path = not font and kpse.find_file(file, "tex")
  if path then font = smufl.from_metadata(T.read(path)) end
end
local random = math.random
local function pick(list) return list[random(#list)] end
local letters = { "c", "d", "e", "f", "g", "a", "b" }
local names = { "C", "F#m", "Bb7M", "G7(b9,#11)", "Am7/C", "N.C.", "what?" }

local function note(low, high, duration)
  local step = random(low, high)
  local octave = step // 7 - 3
  return letters[step % 7 + 1] .. pick { "", "", "", "is", "es" } .. (octave > 0 and ("'"):rep(octave) or (","):rep(-octave)) .. duration
end

-- top edge of an object of the page between x1 and x2, from its points
local function top_of(op, x1, x2)
  local points = {}
  if op.op == "curve" then
    for _, p in ipairs(P.points(op, 400)) do points[#points + 1] = { p.x, p.x, p.y } end
  elseif op.op == "rule" then points[1] = { op.x1, op.x2, op.y2 }
  elseif op.op == "text" then points[1] = { op.x, op.x + op.text.width, op.y + op.text.height }
  elseif op.op == "polygon" then
    local list = op.points
    for i = 1, #list, 2 do -- the edges, point by point
      local j = i + 2 > #list and 1 or i + 2
      for step = 0, 200 do
        local x, y = list[i] + (list[j] - list[i]) * step / 200, list[i + 1] + (list[j + 1] - list[i + 1]) * step / 200
        points[#points + 1] = { x, x, y }
      end
    end
  elseif op.name ~= "brace" then
    local box, scale = font:box(op.name), op.scale or 1
    points[1] = { op.x + box.left * scale, op.x + box.right * scale, op.y + box.top * scale }
  end
  local top
  for _, p in ipairs(points) do if p[1] < x2 and p[2] > x1 then top = math.max(top or p[3], p[3]) end end
  return top
end

local lengths = { { "4", "4" }, { "2" }, { "8", "8", "4" }, { "4.", "8" }, { "8", "8", "8", "8" }, { "16", "16", "8", "4" } }
local drawn, moved, hit = 0, 0, 0
local function build(seed)
  math.randomseed(seed)
  local formation = pick { "chant", "one", "two", "organ", "four" }
  local free = formation == "chant"
  local s = model.new { mode = free and "free" or "measured" }
  local voices = ({
    chant = { { 28, 39 } }, one = { { 28, 42 } }, two = { { 32, 42 }, { 28, 33 }, { 21, 27 }, { 14, 21 } },
    organ = { { 28, 39 }, { 24, 34 }, { 12, 24 } }, four = { { 32, 42 }, { 28, 36 }, { 24, 33 }, { 14, 24 } },
  })[formation]
  local clefs = ({ two = { "treble", "treble", "bass", "bass" }, organ = { "treble", "treble", "bass" }, four = { "treble", "treble", "treble_8", "bass" } })[formation] or { "treble" }
  for i in ipairs(voices) do
    if formation ~= "two" or i % 2 == 1 then
      s:add_staff { id = "s" .. i, clef = clefs[i], group = formation == "organ" and i > 1 and "organ" or nil }
    end
    s:add_voice { id = "v" .. i }
  end
  local measures, symbols = random(2, 6), 0
  local breaks = {}
  for m = 2, measures do breaks[m] = random() < 0.1 end
  for i, range in ipairs(voices) do
    local v = "v" .. i
    for m = 1, measures do
      if breaks[m] and i == 1 then s:add_break { voice = v } end
      local group
      for j, length in ipairs(pick(lengths)) do
        local symbol = random() < 0.5 / #voices and pick(names)
        if symbol and random() < 0.5 then symbol = "C" end
        local rest, text, lyric, width = random() < 0.08, note(range[1], range[2], free and "" or length), i == 1 and random() < 0.6, random() * 8
        local word, id = random() < 0.5, ("n%d-%d-%d"):format(i, m, j)
        if rest and not free then text, lyric = "r" .. length, false end
        if free and j > 1 and not lyric then group = group or s:add_neume() else group = nil end
        s:add_note { voice = v, id = id, text = text, group = group }
        if lyric then s:add_syllable { note = id, stanza = 1, text = T.text(width, { plain = "x", continues = word }) } end
        if symbol then
          symbols = symbols + 1
          local length_of = { C = 1.7, ["N.C."] = 4, ["F#m"] = 4.6 }
          s:add_symbol { note = id, text = symbol, print = { width = length_of[symbol] or 9, height = 1.8, depth = symbol:find("[/(]") and 0.6 or 0, source = symbol } }
        end
      end
      local bar, mark = random(), random() < 0.3
      local side = random() * 6
      if i == 1 and bar < 0.6 then
        local item = s:add_bar { voice = v, type = pick { "minima", "maior", "single", "finalis" } }
        if mark and item then s:add_mark { bar = item.id, text = T.text(1 + side) } end
        if item and random() < 0.3 then -- the note after it gets its place in another way
          s:add_syllable { bar = item.id, stanza = 1, text = T.text(1 + side / 2, { plain = "ij." }) }
        end
      end
    end
  end
  return s, symbols, formation
end

for seed = first, first + count - 1 do
  local s, symbols, formation = build(seed)
  local label = ("%s, seed %d (%s), "):format(name, seed, formation)
  local valid = s:finish()
  if not valid then -- two symbols at one time
    for _, e in ipairs(s.errors) do T.check(e.message:find("is at the same time as", 1, true), label .. e.message) end
  end
  math.randomseed(seed)
  local width = random(35, 80)
  local systems, problem = nil, nil
  if valid then systems, problem = layout.score(s, { width = width, font = font, hyphens = { T.text(0.8, { source = "-" }) } }) end
  if valid and not systems then
    T.check(problem.message:find("staff spaces, but the line has", 1, true), label .. problem.message)
  end
  local printed, deepest = 0, 0
  for _, symbol in ipairs(s.symbols) do deepest = math.max(deepest, symbol.print.depth) end
  for i, system in ipairs(systems or {}) do
    drawn = drawn + 1
    local row, music, here = {}, {}, label .. "system " .. i .. ": "
    for _, op in ipairs(system.ops) do
      if op.role == "chord-symbol" then row[#row + 1] = op else music[#music + 1] = op end
    end
    table.sort(row, function(a, b) return a.x < b.x end)
    printed = printed + #row
    local bar, final, edge = 0, 0, 0 -- the last bar, the last head, and the end of the texts
    for _, op in ipairs(music) do
      if op.role == "bar" then bar = math.max(bar, op.x2 or op.x + font:box(op.name).right) end
      if op.role == "note" or op.role == "rest" then final = math.max(final, op.x) end
      if op.op == "text" then edge = math.max(edge, op.x + op.text.width) end
    end
    if row[1] and bar > final then
      T.check(row[#row].x + row[#row].text.width <= math.max(bar, edge) + 1e-6, here .. "the symbol ends before the last bar")
    end
    local highest = 2 -- what the row stands on
    for k, op in ipairs(row) do
      local x1, x2 = op.x, op.x + op.text.width
      T.equal(op.y, row[1].y, here .. "one baseline")
      T.check(x2 <= system.width + 1e-6 and x1 >= 0, here .. "a symbol inside the line")
      T.check(system.top >= op.y + op.text.height, here .. "the height of the system")
      if row[k + 1] then
        T.check(row[k + 1].x - x2 >= separation - 1e-6, ("%s%.2f between two symbols"):format(here, row[k + 1].x - x2))
        if row[k + 1].x - x2 < separation + 1e-6 then moved = moved + 1 end
      end
      local own
      for _, other in ipairs(music) do
        if (other.role == "note" or other.role == "rest") and other.id == op.note then
          local box = font:box(other.name)
          if not other.displaced then own = math.min(own or math.huge, other.x + box.left) end
        end
        local wide = other.op == "text" and 0.9 or clearance
        local top = top_of(other, x1 - wide, x2 + wide)
        if top then
          highest = math.max(highest, top)
          if top > 2.5 then hit = hit + 1 end
          T.check(op.y - op.text.depth >= top + distance - 1e-3, ("%sa symbol at %.2f and %s (%s) at %.2f"):format(here, op.y, other.role, other.id or other.note or "", top))
        end
      end
      if own then T.near(x1, own, 1e-6, here .. "the symbol over the head of " .. op.note) end
    end
    if row[1] then T.near(row[1].y - highest, distance + deepest, 0.03, here .. "the row as low as it can be") end
  end
  if systems then
    local same = 0
    for _, symbol in ipairs(s.symbols) do if symbol.same_as then same = same + 1 end end
    T.equal(printed, symbols - same, label .. "symbols on the page")
  end
end
T.check(count < 100 or drawn > count / 2, name .. ": systems " .. drawn)
T.check(count < 100 or moved > 20, name .. ": notes moved apart " .. moved)
T.check(count < 100 or hit > 100, name .. ": objects above the staff " .. hit)
T.finish("symbols random " .. name)
