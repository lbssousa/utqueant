-- Chords in the PDF: which head, stem, flag, dot, accidental, ledger line and tie each
-- note has, and that nothing overlaps.
-- Usage: texlua tests/geometry/chords.lua file.pdf file.utqgeom.json font [study]
-- With study, the file is examples/corpus/chords.tex, else tests/geometry/chords.tex.
local P = dofile((os.getenv("UTQUEANT_ROOT") or ".") .. "/tests/pdf.lua")
local T = dofile(P.root .. "/tests/lib.lua")
local clear = assert(loadfile(P.root .. "/tests/clear.lua"))(P)
local json = require("utqueant.json")
local smufl = require("utqueant.smufl")

local systems, name = P.systems(arg[1]), arg[3]
local scores = json.decode(T.read(arg[2])).scores
kpse.set_program_name("luatex")
local font
for _, file in ipairs(smufl.metadata_names(name)) do
  local path = not font and kpse.find_file(file, "tex")
  if path then font = smufl.from_metadata(T.read(path)) end
end
local stem_width, extension = font.defaults.stemThickness, font.defaults.legerLineExtension
local distance = P.glyph_distance(name)
local tol = 0.012 -- staff spaces, about 0.05 pt

-- What each system must have, written by hand and not taken from the engine. An event is
-- "direction duration notes", with the notes from the lowest to the highest:
--   +  its accidental is printed        *  its head is on the other side of the stem
--   ^  a tie begins here, above it      v  the same, below it
--   { ... }  the heights of the dots, in the same order
-- A whole note has the direction that its stem would have. ties_in: the sides of the ties
-- that come from the system before.
local expected = {
  { clef = "treble", "u 4 c' e' g'", "u 4 g' a'*", "d 4 b'* c''", "u 2 c' d'* e' f'*", "d 2 c'' d''* e''", "d 2 g'' a''* b''",
    "u 1 g' a'*", "d 1 c''* d''", "u 4 g a* c' d'*", "d 4 g''* a'' b''* c'''", "d 4 g' d''", "u 4 e' g' f''" },
  { clef = "treble", bars = 2, "u 4 +fis' +ais' +cis''", "d 4 fis' ais' cis'' +fis''", "d 4 +f' +a' +c'' +f''", "d 4 +cis''* +dis''",
    "u 2 +ees' g' +bes' +des''", "u 2 ees' des''", "u 4 +f' +fis'*", "u 4 +f' a'", "u 4 +fis'", "d 4 c' g' e'' c'''" },
  { clef = "treble", bars = 3, "u 4 +cis' +dis'* +eis'", "u 2 +gis b dis' +fis' +ais'", "u 4 +bis +gisis''",
    "d 4 +bes'* +b'", "u 4 +fis' +fisis'*", "d 4 +ges' +ees''", "d 4 +aeses' +b'* +cisis''",
    "d 1 +ces''* +c''", "d 1 +gis''* +ais'' +bis''* +cisis'''" },
  { clef = "treble", bars = 2, "u 4. c' e' g' { -2.5 -1.5 -0.5 }", "u 4. g' a'* { -1.5 -0.5 }", "u 2.. e' f'* g' a'* { -2.5 -1.5 -0.5 0.5 }",
    "d 4. b'* c'' { -0.5 0.5 }", "u 4. f' g'* a' { -1.5 -0.5 0.5 }", "u 2. +c' +cis'* { -3.5 -2.5 }", "u 2. +f' +fis'* { -1.5 -0.5 }",
    "d 4. c' g' e'' c''' { -2.5 -0.5 1.5 4.5 }" },
  { clef = "treble", "u 8. g' a'* { -1.5 -0.5 }", "u 16. g' a'* { -1.5 -0.5 }", "u 32. g' a'* { -1.5 -0.5 }", "u 64. g' a'* { -1.5 -0.5 }",
    "d 8. c''* d'' { 0.5 1.5 }", "d 16. c''* d'' { 0.5 1.5 }", "d 32. c''* d'' { 0.5 1.5 }", "d 64. c''* d'' { 0.5 1.5 }",
    "u 8 c' e' g'", "u 8 c' +bes' +ces''*" },
  { clef = "treble", bars = 3, slurs = 3, beams = { { 1, 4 }, { 5, 6 }, { 7, 8 } }, beam_polygons = 4, text = "Can-ta-teDo-mi-nocan-ti-cumno-vum",
    "u b c' e'", "u b d' f'", "u b e'", "u b g' a'*", "d b c''* d'' f''", "d b b'", "u b a' +cis''", "u b. g' a'* { -1.5 -0.5 }",
    "u 4 c' e'", "u 4 e' f'*", "u 4 g' c''", "d 4 b' d''", "d 4 c'' e''", "u 1 g' a'* c''" },
  { clef = "treble", bars = 4, "u 2 c'v e'v g'^", "u 2 c'v e'v g'^", "u 2. c' e' g' { -2.5 -1.5 -0.5 }", "u 4 g'v a'*^", "u 4 g' a'*",
    "u 4 e'^ g'^ b'^", "u 4. e' g' b' { -1.5 -0.5 0.5 }", "d 8 c''v e''v", "d 4 c'' e''", "u 4. gv bv d'^ g'^ { -4.5 -3.5 -2.5 -0.5 }",
    "u 8 g b d' g'", "u 4 +cis'v e'v +ais'^" },
  { clef = "treble", bars = 2, ties_in = "vv^", "u 4 +cis' e' +ais'", "u 4 +cis' +ais'", "u 4. +fis'v +a'v b'*^ d''^ { -1.5 -0.5 0.5 1.5 }",
    "u 8 fis' a' b'* d''", "u 1 +f'v +fis'*^" },
  { clef = "treble", ties_in = "v^", "u 4 +f' +fis'*", "d 4. c''v d''*^ e''^ { 0.5 1.5 2.5 }", "d 4. c'' d''* e'' { 0.5 1.5 2.5 }" },
  { clef = "bass", key = 3, bars = 1, slurs = 1, text = "Glo-ri-aPa-tri", "u 4 ees, bes, g", "d 4 c ees g", "d 4 d f +a",
    "d 2. aes,, ees c' aes' { -4.5 0.5 3.5 5.5 }", "u 8 bes, c* d", "d 1 c* d g" },
  { clef = "treble", bars = 1, text = "San-ctus", "d 4 e'' g''", "d 2 c''* d'' f''" },
  { clef = "treble", bars = 1, "u 4 g'v a'*^", "u 2 g' a'*" },
  { clef = "treble_8", bars = 1, "u 2 gv a*^" },
  { clef = "bass", bars = 1, "u 2. c, c { -3.5 -0.5 }" },
  { clef = "treble", text = "Do-mi-nus", "d 4. +cis'' e'' { 0.5 1.5 }", "d 8 b' d''", "d 4 +c''" },
  { clef = "treble", "u 2. e' +ais' { -1.5 -0.5 }" },
  { clef = "treble_8", ties_in = "v^", "u 4 g a*", "u 2 +gis b" },
  { clef = "bass", "u 2. a, b,* +cis e { -2.5 -1.5 -0.5 0.5 }" },
}

local study = arg[4] == "study"
if study then
  expected = {
    { clef = "treble", key = 1, bars = 4, slurs = 2, beams = { { 10, 13 } }, beam_polygons = 1, text = "Al-le-lu-ia,al-le-lu-ia,",
      "u 2 b d' g'", "u 4 c' e' a'", "u 4 d' g' b'", "u 4. e' g' c'' { -1.5 -0.5 0.5 }", "d 8 b'", "u 2 d' fis' a'",
      "u 2 +cis' g' a'*", "u 4 cis' e' a'", "u 4 d' +f' a'", "u b d' g' b'", "u b e' a' c''", "u b e' a' c''", "u b d' g' b'",
      "u 2 d'v fis'v a'^" },
    { clef = "treble", key = 1, bars = 4, slurs = 1, ties_in = "vv^", text = "al-le-lu-ia,al-le-lu-ia.",
      "u 4 d' fis' a'", "u 4 d' g' b'", "u 4 e' g' d''", "d 4 g' b' e''", "d 2. a' c'' e'' g'' { -0.5 0.5 1.5 2.5 }", "d 4 a' c'' fis''",
      "d 4. g' b' d'' { -0.5 0.5 1.5 }", "u 8 e' g' a'* +cis''", "u 2 c' d'* fis' a'", "u 1 b d' g'" },
  }
end

local middles = { treble = 34, treble_8 = 27, bass = 22 }
local letters = { c = 0, d = 1, e = 2, f = 3, g = 4, a = 5, b = 6 }
local signs = { [""] = 0xE261, is = 0xE262, isis = 0xE263, es = 0xE260, s = 0xE260, eses = 0xE264 }
local alters = { [""] = 0, is = 1, isis = 2, es = -1, s = -1, eses = -2 }
local flags = { ["8"] = { u = 0xE240, d = 0xE241 }, ["16"] = { u = 0xE242, d = 0xE243 }, ["32"] = { u = 0xE244, d = 0xE245 }, ["64"] = { u = 0xE246, d = 0xE247 } }

local function read(text, clef)
  local dir, length, dots, rest = text:match("^([ud]) (%w+)(%.*) (.*)$")
  local event = { dir = dir, length = length, dots = #dots, notes = {}, text = text }
  local body, heights = rest:match("^(.-) { (.*) }$")
  for token in (body or rest):gmatch("%S+") do
    local plus, letter, alter, octave, star, tie = token:match("^(%+?)([a-g])([ies]*)([',]*)(%*?)([%^v]?)$")
    local shift = octave:sub(1, 1) == "," and -#octave or #octave
    local step = letters[letter] + 7 * (3 + shift)
    event.notes[#event.notes + 1] = {
      y = (step - middles[clef]) / 2, step = step, alter = alters[alter], sign = plus ~= "" and signs[alter] or nil,
      displaced = star ~= "", tie = tie ~= "" and tie or nil,
    }
  end
  event.heights = {}
  for y in (heights or ""):gmatch("%S+") do event.heights[#event.heights + 1] = tonumber(y) end
  return event
end

-- The objects of a system in staff spaces, from its middle line
local function objects(system)
  local items = {}
  local function x_of(x) return (x - system.x1) / system.space end
  local function y_of(y) return (y - system.y) / system.space end
  local function box(kind, x1, x2, y1, y2)
    items[#items + 1] = { kind = kind, x1 = x_of(x1), x2 = x_of(x2), y1 = y_of(y1), y2 = y_of(y2) }
    return items[#items]
  end
  for _, g in ipairs(system.music) do
    local code = g.codes[1]
    local kind = code >= 0xE0A2 and code <= 0xE0A4 and "head" or code == 0xE1E7 and "dot" or code >= 0xE240 and code <= 0xE247 and "flag"
      or code >= 0xE260 and code <= 0xE264 and "sign" or code >= 0xE880 and code <= 0xE889 and "tuplet"
      or code >= 0xE4E3 and code <= 0xE4E9 and "rest" or code >= 0xE000 and code <= 0xE004 and "brace" or "prefix"
    local item = box(kind, P.ink(g))
    item.code, item.y, item.x, item.glyph = code, y_of(g.y), x_of(g.x), g
    item.down = kind == "flag" and code % 2 == 1
    if P.signs[code] then
      item.inside = function(x, y) return distance(g, system.space, system.x1 + x * system.space, system.y + y * system.space) == 0 end
    end
  end
  for _, r in ipairs(system.rules) do
    local w, h = (r.x2 - r.x1) / system.space, (r.y2 - r.y1) / system.space
    if h > w then
      local bar = r.y1 <= system.y - 1.98 * system.space and r.y2 >= system.y + 1.98 * system.space
        and math.abs(w - stem_width) > 0.01
      if r.x1 > system.x1 + 0.5 * system.space then box(bar and "bar" or "stem", r.x1, r.x2, r.y1, r.y2) end
    elseif math.abs(h - font.defaults.legerLineThickness) < 0.02 and w < 6 then
      box("leger", r.x1, r.x2, r.y1, r.y2)
    end
  end
  for _, polygon in ipairs(system.polygons) do
    local corners = {}
    for i, c in ipairs(polygon.corners) do corners[i] = { x_of(c[1]), y_of(c[2]) } end
    -- a beam is a parallelogram with vertical ends, a bracket has more corners
    box(#corners == 4 and "beam" or "bracket", polygon.x1, polygon.x2, polygon.y1, polygon.y2).corners = corners
  end
  for _, curve in ipairs(system.curves) do
    local item = box("curve", 0, 0, 0, 0)
    item.points = P.points(curve, 24)
    item.x1, item.x2, item.y1, item.y2 = math.huge, -math.huge, math.huge, -math.huge
    for _, p in ipairs(item.points) do
      p.x, p.y = x_of(p.x), y_of(p.y)
      item.x1, item.x2, item.y1, item.y2 = math.min(item.x1, p.x), math.max(item.x2, p.x), math.min(item.y1, p.y), math.max(item.y2, p.y)
    end
    local n = #item.points / 2
    local first, middle, last = item.points[1], item.points[(n + 1) / 2], item.points[n]
    item.start, item.stop = first, last
    item.up = middle.y > (first.y + last.y) / 2
  end
  for _, g in ipairs(system.text) do box("text", g.x, g.x + g.width, g.y - 0.22 * g.size, g.y + 0.72 * g.size) end
  return items
end

local function kind(items, wanted)
  local out = {}
  for _, item in ipairs(items) do if item.kind == wanted then out[#out + 1] = item end end
  table.sort(out, function(a, b) return a.x1 < b.x1 end)
  return out
end

local boxes = { [0xE260] = "accidentalFlat", [0xE261] = "accidentalNatural", [0xE262] = "accidentalSharp", [0xE263] = "accidentalDoubleSharp", [0xE264] = "accidentalDoubleFlat" }

-- The least number of columns: the most accidentals that one horizontal line can touch.
-- With the boxes of the font, because some pairs differ by less than the precision of the PDF.
local function least_columns(event)
  local most, list = 0, {}
  for _, note in ipairs(event.notes) do
    if note.sign then
      local box = font:box(boxes[note.sign])
      list[#list + 1] = { y1 = note.y + box.bottom, y2 = note.y + box.top }
    end
  end
  for _, a in ipairs(list) do
    local count = 0
    for _, b in ipairs(list) do
      if b.y1 < a.y2 - 1e-6 and b.y2 >= a.y2 - 1e-6 then count = count + 1 end
    end
    most = math.max(most, count)
  end
  return most
end

local function check_event(event, group, items, label)
  local up, dir = event.dir == "u", event.dir == "u" and 1 or -1
  local code = event.length == "1" and 0xE0A2 or event.length == "2" and 0xE0A3 or 0xE0A4
  table.sort(group, function(a, b) return a.y < b.y - 0.1 or math.abs(a.y - b.y) <= 0.1 and a.x < b.x end)
  local main
  for i, note in ipairs(event.notes) do if not note.displaced then main = group[i] end end
  local width = main.x2 - main.x1
  local shift, clash = width - stem_width, false
  for i = 2, #event.notes do clash = clash or event.notes[i].y == event.notes[i - 1].y end
  if event.length == "1" and clash then shift = width end
  event.x1, event.x2, event.main = math.huge, -math.huge, main
  for i, note in ipairs(event.notes) do
    local head = group[i]
    head.event, head.chord, note.head = label, #event.notes > 1, head
    T.near(head.y, note.y, tol, label .. "height of note " .. i)
    T.equal(head.code, code, label .. "shape of head " .. i)
    T.near(head.x1 - main.x1, note.displaced and dir * shift or 0, 0.03, label .. "side of head " .. i)
    event.x1, event.x2 = math.min(event.x1, head.x1), math.max(event.x2, head.x2)
  end
  local low, high = event.notes[1], event.notes[#event.notes]

  -- one stem, from the note where it begins to well beyond the last one
  local stems = {}
  for _, stem in ipairs(kind(items, "stem")) do
    if stem.x1 > event.x1 - 0.1 and stem.x2 < event.x2 + 0.1 then stems[#stems + 1] = stem end
  end
  T.equal(#stems, event.length == "1" and 0 or 1, label .. "stems")
  local stem = stems[1]
  if stem and event.length ~= "1" then
    stem.event = label
    event.stem = stem
    T.near(up and stem.x2 or stem.x1, up and main.x2 or main.x1, 0.03, label .. "stem at the edge of the main heads")
    local tip, root = up and stem.y2 or stem.y1, up and stem.y1 or stem.y2
    local near, far = up and high or low, up and low or high
    T.near(root, far.y, 0.25, label .. "the stem begins at the note furthest from its tip")
    local length = dir * (tip - near.y)
    if event.length == "2" or event.length == "4" then
      T.near(tip, up and math.max(0, near.y + 3.5) or math.min(0, near.y - 3.5), tol, label .. "length of the stem from the note nearest to its tip")
    else
      T.check(length >= (event.length == "b" and 2.5 or 3.5) - tol, label .. "the stem is long enough")
    end
  end

  local flag_count = 0
  for _, flag in ipairs(kind(items, "flag")) do
    if stem and math.abs(flag.x1 - stem.x1) < 0.2 then
      flag.event, flag_count = label, flag_count + 1
      T.equal(flag.code, flags[event.length] and flags[event.length][event.dir], label .. "flag")
      local anchor = font:anchor(up and flag.code == 0xE240 and "flag8thUp" or "flag8thDown", up and "stemUpNW" or "stemDownSW")
      if flag.code == 0xE240 or flag.code == 0xE241 then
        T.near(flag.y + (anchor and anchor[2] or 0), up and stem.y2 or stem.y1, 0.03, label .. "the flag is at the end of the stem")
      end
    end
  end
  T.equal(flag_count, flags[event.length] and 1 or 0, label .. "flags")

  -- a ledger line at each height, as wide as the heads that need it
  local wanted = {}
  for side = -1, 1, 2 do
    for line = 3, 20 do
      local x1, x2 = math.huge, -math.huge
      for _, note in ipairs(event.notes) do
        if side * note.y >= line then x1, x2 = math.min(x1, note.head.x1), math.max(x2, note.head.x2) end
      end
      if x2 > x1 then wanted[side * line] = { x1 - extension, x2 + extension } end
    end
  end
  for _, leger in ipairs(kind(items, "leger")) do
    if leger.x1 < event.x2 and leger.x2 > event.x1 then
      leger.event, leger.chord = label, #event.notes > 1
      local y = math.floor((leger.y1 + leger.y2) / 2 + 0.5)
      local place = wanted[y]
      if T.check(place, label .. "no ledger line too many at " .. y) then
        T.near(leger.x1, place[1], tol, label .. "left end of the ledger line at " .. y)
        T.near(leger.x2, place[2], tol, label .. "right end of the ledger line at " .. y)
        wanted[y] = nil
      end
    end
  end
  T.check(next(wanted) == nil, label .. "all the ledger lines")
end

-- The accidentals and dots between the chords before and after
local function check_signs(event, found, label)
  local wanted = {}
  for _, note in ipairs(event.notes) do if note.sign then wanted[#wanted + 1] = note end end
  T.equal(#found, #wanted, label .. "accidentals")
  local used = {}
  for _, note in ipairs(wanted) do
    local match
    for _, sign in ipairs(found) do
      if not used[sign] and sign.code == note.sign and math.abs(sign.y - note.y) < tol then match = sign end
    end
    if T.check(match, label .. "the accidental of the note at " .. note.y) then
      used[match], note.mark, match.event, match.chord = true, match, label, #event.notes > 1
    end
  end
  if #found ~= #wanted or #found < 2 then return end
  local edges = {}
  for _, sign in ipairs(found) do
    local seen = false
    for _, x in ipairs(edges) do seen = seen or math.abs(x - sign.x2) < 0.02 end
    if not seen then edges[#edges + 1] = sign.x2 end
  end
  T.equal(#edges, least_columns(event), label .. "columns of accidentals")
  -- the highest one is next to the heads; on one line, they are in the order of the heads
  local nearest = math.max(table.unpack(edges))
  T.near(wanted[#wanted].mark.x2, nearest, 0.02, label .. "the highest accidental is nearest")
  for i = 2, #wanted do
    if wanted[i].y == wanted[i - 1].y then T.check(wanted[i - 1].mark.x2 < wanted[i].mark.x1, label .. "accidentals in the order of the heads") end
  end
end

local function check_dots(event, found, label)
  T.equal(#found, #event.heights * event.dots, label .. "dots")
  T.equal(#event.heights, event.dots > 0 and #event.notes or 0, label .. "a dot for each note")
  if #found ~= #event.heights * event.dots then return end
  local by_height = {}
  for _, dot in ipairs(found) do
    dot.event = label
    local place
    for i, y in ipairs(event.heights) do if math.abs(dot.y - y) < tol then place = i end end
    if T.check(place, label .. "a dot in the right space, not at " .. dot.y) then
      by_height[place] = by_height[place] or {}
      table.insert(by_height[place], dot)
    end
  end
  local first = by_height[1] or {}
  for i in ipairs(event.heights) do
    T.equal(by_height[i] and #by_height[i], event.dots, label .. "dots in space " .. i)
    for k, dot in ipairs(by_height[i] or {}) do
      T.near(dot.x1, first[k] and first[k].x1, tol, label .. "dots in one column")
      T.check(dot.x1 >= event.x2 + 0.35 - tol, label .. "dots beyond every head")
    end
  end
end

local function check_ties(events, items, spec, label, width)
  local curves, used, wanted = kind(items, "curve"), {}, 0
  local function find(near_x, y, side, at_start, what)
    wanted = wanted + 1
    for _, curve in ipairs(curves) do
      local p = at_start and curve.start or curve.stop
      local away = p.y - y
      if not used[curve] and curve.up == (side == "^") and away * (curve.up and 1 or -1) > 0 and math.abs(away) < 0.75 and near_x(p.x) then
        used[curve] = true
        curve.event = what
        return curve
      end
    end
    T.check(false, label .. "a tie " .. (side == "^" and "above" or "below") .. " the note at " .. y .. ", " .. what)
  end
  local places = {}
  for e, event in ipairs(events) do
    local after = events[e + 1]
    for i, note in ipairs(event.notes) do
      if note.tie then
        local limit = after and after.x1 or width
        local curve = find(function(x) return x > event.x2 and x < event.x2 + 2.2 and x < limit end, note.y, note.tie, true, "tie of event " .. e .. " note " .. i)
        if curve then
          T.check(curve.stop.x < limit, label .. "the tie ends before the next head")
          T.check(curve.stop.x - curve.start.x >= 0.5, label .. "a tie of a visible length")
          if after then
            local target = after.notes[i]
            T.equal(target.step .. "/" .. target.alter, note.step .. "/" .. note.alter, label .. "the tie joins the same note")
            T.check(after.x1 - curve.stop.x < 2.2, label .. "the tie reaches the next chord")
            T.check(math.abs(curve.stop.y - target.y) < 0.75, label .. "the tie ends at its note")
          else
            T.check(curve.stop.x - curve.start.x >= 1.7 and curve.stop.x < width - 0.1, label .. "half of the tie is before the end of the line")
          end
          places[e] = places[e] or { curve.start.x, curve.stop.x }
          T.near(curve.start.x, places[e][1], 0.03, label .. "ties of a chord begin together")
          T.near(curve.stop.x, places[e][2], 0.03, label .. "ties of a chord end together")
        end
      end
    end
  end
  for i = 1, #(spec.ties_in or "") do
    local note = events[1].notes[i]
    local curve = find(function(x) return x < events[1].x1 and x > events[1].x1 - 3 end, note.y, spec.ties_in:sub(i, i), false, "tie into note " .. i)
    if curve then T.check(curve.stop.x - curve.start.x >= 0.5, label .. "the second half of a tie is visible") end
  end
  T.equal(#curves, wanted + (spec.slurs or 0), label .. "curves")
end

T.equal(#systems.leaks, 0, "graphics state")
local tight = 0 -- systems of the last two scores, which are compared but not described
for index, system in ipairs(systems) do
  local spec = expected[index]
  local label = name .. ", system " .. index .. ", "
  local items = objects(system)
  if not spec then
    tight = tight + 1
    for _, curve in ipairs(kind(items, "curve")) do -- low arches, also across a change of clef
      local a, b = curve.start.y, curve.stop.y
      T.check(curve.y2 - math.max(a, b) <= 3.6 and math.min(a, b) - curve.y1 <= 3.6, label .. "depth of a tie")
    end
    -- No list of what each chord has: the owner of an object is the nearest chord.
    local heads = kind(items, "head")
    local group, last = 0, -math.huge
    for _, head in ipairs(heads) do
      if head.x1 > last then group = group + 1 end
      head.event, head.chord = "group " .. group, true
      last = math.max(last, head.x2)
    end
    for _, item in ipairs(items) do
      if item.kind == "stem" or item.kind == "leger" or item.kind == "flag" then
        for _, head in ipairs(heads) do
          if item.x1 < head.x2 + 0.1 and item.x2 > head.x1 - 0.1 then item.event, item.chord = head.event, true end
        end
      end
    end
  else
    local events, heads = {}, kind(items, "head")
    local at, total = 1, 0
    for e, text in ipairs(spec) do
      events[e] = read(text, spec.clef)
      total = total + #events[e].notes
    end
    if T.equal(#heads, total, label .. "heads") then
      local marks = kind(items, "sign")
      for _ = 1, spec.key or 0 do table.remove(marks, 1).kind = "prefix" end
      for e, event in ipairs(events) do
        local group = {}
        for _ = 1, #event.notes do group[#group + 1], at = heads[at], at + 1 end
        event.label = ("%schord %d (%s), "):format(label, e, event.text)
        check_event(event, group, items, event.label)
      end
      for e, event in ipairs(events) do
        local before, after = events[e - 1], events[e + 1]
        local own, dots = {}, {}
        for _, sign in ipairs(marks) do
          if sign.x1 < event.x1 and sign.x1 > (before and before.x2 or 0) then own[#own + 1] = sign end
        end
        for _, dot in ipairs(kind(items, "dot")) do
          if dot.x1 > event.x1 and dot.x1 < (after and after.x1 or math.huge) then dots[#dots + 1] = dot end
        end
        check_signs(event, own, event.label)
        check_dots(event, dots, event.label)
      end
      check_ties(events, items, spec, label, (system.x2 - system.x1) / system.space)
      -- beams reach the stems of the chords that they join
      local beams = kind(items, "beam")
      T.equal(#beams, spec.beam_polygons or 0, label .. "beams")
      for _, pair in ipairs(spec.beams or {}) do
        local a, b, found = events[pair[1]].stem, events[pair[2]].stem, false
        for _, beam in ipairs(beams) do
          found = found or math.abs(beam.x1 - a.x1) < tol and math.abs(beam.x2 - b.x2) < tol
        end
        T.check(found, label .. "a beam from chord " .. pair[1] .. " to chord " .. pair[2])
      end
      local bars, edge = 0, -math.huge
      for _, bar in ipairs(kind(items, "bar")) do
        if bar.x1 > edge + 1 then bars = bars + 1 end -- the two strokes of a final bar are one
        edge = bar.x2
      end
      T.equal(bars, spec.bars or 0, label .. "bars")
      -- lyrics: the text, and each syllable near the main heads of a chord
      local lines, text = P.lines(system), ""
      for _, line in ipairs(lines) do text = text .. line.text end
      T.equal((text:gsub("[-‐]", "")), ((spec.text or ""):gsub("-", "")), label .. "lyrics")
    end
  end
  local kinds = {}
  for _, item in ipairs(items) do kinds[item.kind] = true end
  local count = clear.pairs(items, stem_width, function(ok, message) T.check(ok, label .. message) end)
  T.check(count > 20, label .. "pairs compared")
  T.check(kinds.head and kinds.prefix, label .. "heads and signs found")
end
T.equal(#systems - tight, #expected, name .. ": systems described")
T.check(study or tight >= 3, name .. ": systems of the tight score")

-- The report: for a chord, each object has the number of its note, from the lowest.
local objects_seen, chords_seen = {}, 0
for s, score in ipairs(scores) do
  local events = {}
  for _, voice in ipairs(score.model.voices) do
    for _, event in ipairs(voice.events) do if event.kind == "note" then events[event.id] = event end end
  end
  for _, sys in ipairs(score.systems) do
    for _, op in ipairs(sys.objects) do
      local event = events[op.role == "note" and op.id or op.role == "tie" and op.first or op.note]
      if event and (op.role == "note" or op.role == "accidental" or op.role == "dot" or op.role == "tie") then
        local chord = #event.steps > 1
        T.equal(op.pitch ~= nil, chord, ("score %d: 'pitch' of a %s only in chords"):format(s, op.role))
        if chord then
          objects_seen[op.role], chords_seen = true, chords_seen + 1
          T.check(event.steps[op.pitch], "a note of the chord")
        end
      end
    end
  end
end
T.check(chords_seen > 0, "chords in the report")
for _, role in ipairs { "note", "accidental", "dot", "tie" } do T.check(objects_seen[role], "a " .. role .. " of a chord in the report") end
-- Where the lyrics are: the middle of the vowel is on the main heads, not on the whole chord.
do
  local score, centres = scores[study and 1 or 6], {}
  for _, op in ipairs(score.systems[1].objects) do
    if op.role == "note" and not op.displaced then centres[op.id] = op.center end
    if op.role == "syllable" then T.near(centres[op.note], op.center, 1e-6, "a syllable is on the main heads") end
  end
end
T.finish((study and "chord study " or "chords ") .. name)
