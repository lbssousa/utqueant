-- Random chords with accidentals, dots, flags, beams, ties, slurs, rests, breaks and
-- changes of clef and key, laid out with a real font: no two objects overlap.
-- Usage: texlua tests/geometry/chords_random.lua font [first seed] [count]
-- To repeat a failure, give its seed and 1.
local P = dofile((os.getenv("UTQUEANT_ROOT") or ".") .. "/tests/pdf.lua")
local T = dofile(P.root .. "/tests/lib.lua")
local clear = assert(loadfile(P.root .. "/tests/clear.lua"))(P)
local smufl = require("utqueant.smufl")
local model = require("utqueant.model")
local layout = require("utqueant.layout")
local name, first, count = arg[1], tonumber(arg[2] or 1), tonumber(arg[3] or 150)
kpse.set_program_name("luatex")
local font
for _, file in ipairs(smufl.metadata_names(name)) do
  local path = not font and kpse.find_file(file, "tex")
  if path then font = smufl.from_metadata(T.read(path)) end
end

local random = math.random
local function pick(list) return list[random(#list)] end
local letters = { "c", "d", "e", "f", "g", "a", "b" }

local function chord(duration)
  local step, notes = random(24, 44), {}
  for _ = 1, random(5) do
    local octave = step // 7 - 3
    local mark = octave > 0 and ("'"):rep(octave) or (","):rep(-octave)
    local alter = pick { "", "", "is", "es", "", "isis", "eses" }
    notes[#notes + 1] = letters[step % 7 + 1] .. alter .. mark
    if alter ~= "is" and random() < 0.08 then notes[#notes + 1] = letters[step % 7 + 1] .. "is" .. mark end
    step = step + pick { 1, 1, 2, 2, 3, 4, 7 }
  end
  return "<" .. table.concat(notes, " ") .. ">" .. duration
end

local kinds = {
  note = "head", rest = "head", stem = "stem", flag = "flag", beam = "beam", dot = "dot", accidental = "sign", leger = "leger",
  bar = "bar", tie = "curve", slur = "curve", clef = "prefix", key = "prefix", meter = "prefix", custos = "prefix",
  ["clef-change"] = "prefix", ["key-change"] = "prefix", ["custos-accidental"] = "prefix",
}

-- Is a point on the ink of a glyph? By the outlines that the engine itself uses.
local function inside(op)
  local scale = op.scale or 1
  return function(x, y)
    local edges = {}
    for _, side in ipairs { 1, -1 } do
      for _, strip in ipairs(font:outline(op.name, side)) do
        if x > op.x + strip.x1 * scale and x < op.x + strip.x2 * scale then edges[side] = op.y + side * strip.top * scale end
      end
    end
    return edges[1] and edges[-1] and y < edges[1] - 1e-3 and y > edges[-1] + 1e-3
  end
end

local function objects(system)
  local items, heads, sizes = {}, {}, {}
  for _, op in ipairs(system.ops) do
    if op.role == "note" then sizes[op.id] = (sizes[op.id] or 0) + 1 end
  end
  for _, op in ipairs(system.ops) do
    local kind = kinds[op.role]
    if kind then
      local item = { kind = kind, event = op.note or kind == "head" and op.id or nil }
      if op.op == "glyph" then
        local box, scale = font:box(op.name), op.scale or 1
        item.x1, item.x2 = op.x + box.left * scale, op.x + box.right * scale
        item.y1, item.y2 = op.y + box.bottom * scale, op.y + box.top * scale
        item.inside, item.down = inside(op), op.name:find("Down") ~= nil
      elseif op.op == "curve" then
        item.points, item.event = P.points(op, 12), op.first or "slur"
        item.pitch, item.tie = op.pitch, op.role == "tie"
        item.x1, item.x2, item.y1, item.y2 = op.x1, op.x2, op.bottom, op.top
      elseif op.op == "polygon" then
        item.x1, item.x2, item.y1, item.y2 = math.huge, -math.huge, math.huge, -math.huge
        item.corners = {}
        for i = 1, #op.points, 2 do
          local x, y = op.points[i], op.points[i + 1]
          item.corners[#item.corners + 1] = { x, y }
          item.x1, item.x2, item.y1, item.y2 = math.min(item.x1, x), math.max(item.x2, x), math.min(item.y1, y), math.max(item.y2, y)
        end
      else
        item.x1, item.x2, item.y1, item.y2 = op.x1, op.x2, op.y1, op.y2
      end
      if op.role == "note" then heads[#heads + 1] = item end
      items[#items + 1] = item
    end
  end
  for _, item in ipairs(items) do
    if item.kind == "sign" and not item.event then -- a note alone: the sign belongs to the next head
      local best
      for _, head in ipairs(heads) do
        if head.x1 > item.x1 and (not best or head.x1 < best.x1) then best = head end
      end
      item.event = best and best.event
    elseif item.kind == "leger" then
      for _, head in ipairs(heads) do
        if head.x1 < item.x2 and head.x2 > item.x1 then item.event = head.event end
      end
      if not item.event then item.kind = "prefix" end -- of the custos
    end
    item.chord = item.event and (sizes[item.event] or 1) > 1
  end
  return items
end

-- The undisplaced heads of a chord have the stem at their edge, on the side of its direction.
local function check_stems(system, label)
  local stems = {}
  for _, op in ipairs(system.ops) do if op.role == "stem" then stems[op.note] = op end end
  for _, op in ipairs(system.ops) do
    local stem = op.role == "note" and op.pitch and stems[op.id]
    if stem then
      local box, up = font:box(op.name), stem.direction == "up"
      local beyond = up and op.x + box.right - stem.x2 or stem.x1 - op.x - box.left
      T.near(beyond, op.displaced and box.right - box.left - (stem.x2 - stem.x1) or 0, 0.02, label .. "side of a head of " .. op.id)
    end
  end
end

-- No tie of a chord goes far beyond its two ends, also across a change of clef.
local function check_depth(system, label)
  for _, op in ipairs(system.ops) do
    if op.role == "tie" and op.pitch then
      local a, b = op.outer[2], op.outer[8]
      local depth = op.below and math.min(a, b) - op.bottom or op.top - math.max(a, b)
      T.check(depth <= 5, ("%sdepth of the tie of %s: %.1f"):format(label, op.first, depth))
    end
  end
end

local drawn, refused = 0, 0
for seed = first, first + count - 1 do
  math.randomseed(seed)
  local s = model.new { mode = "measured" }
  s:add_staff { id = "s", meter = pick { "4/4", "3/4", "6/8" }, key = tostring(random(-3, 3)) }
  local notes = {}
  for i = 1, random(4, 14) do
    local duration = pick { "1", "2", "2.", "4", "4.", "8", "8.", "16", "32", "64", "8", "8" }
    if i > 1 and random() < 0.35 then
      notes[i] = notes[i - 1]:gsub("%d+%.*$", "") .. duration
      notes[i - 1] = notes[i - 1] .. "~"
    else
      notes[i] = chord(duration)
    end
  end
  local open = false
  for i, note in ipairs(notes) do
    local tied = i > 1 and notes[i - 1]:find("~", 1, true)
    -- Between two tied notes only a clef changes, and only for chords (docs/LIMITS.md).
    if tied and note:find(" ", 1, true) and random() < 0.15 then
      s:set_clef(pick { "bass", "treble", "alto" })
    elseif not tied then
      if random() < 0.12 then s:add_note { id = "r" .. i, text = "r" .. pick { "4", "8.", "16" } } end
      if i > 1 and random() < 0.08 then
        if random() < 0.5 then s:set_clef(pick { "bass", "treble", "alto" }) else s:set_key(tostring(random(-4, 4))) end
      end
    end
    if open and (i == #notes or random() < 0.5) then
      open, note = false, note .. ")"
    elseif not open and i < #notes and random() < 0.15 then
      open, note = true, note .. "("
    end
    s:add_note { id = "n" .. i, text = note }
    if i < #notes and random() < 0.04 then s:add_break {} end
  end
  local label = ("%s, seed %d (%s), "):format(name, seed, table.concat(notes, " "))
  if T.check(s:finish(), label .. "valid music") then
    local systems, err = layout.score(s, { width = random(32, 70), font = font, custos = random() < 0.2 or nil })
    if systems then
      drawn = drawn + 1
      for i, system in ipairs(systems) do
        local items = objects(system)
        check_stems(system, label)
        check_depth(system, label)
        for _, item in ipairs(items) do
          T.check(item.kind == "curve" or item.x2 <= system.width + 1e-3, label .. "system " .. i .. ": a " .. item.kind .. " beyond the line")
        end
        -- The tie of a note alone may touch a ledger line (docs/LIMITS.md).
        for _, item in ipairs(items) do
          if item.tie and not item.pitch then item.event = "tie alone" end
        end
        clear.pairs(items, font.defaults.stemThickness, function(ok, message)
          ok = ok or message:find("leger", 1, true) and message:find("tie alone", 1, true)
          T.check(ok, label .. "system " .. i .. ": " .. message)
        end)
      end
    else
      refused = refused + 1
      T.check(err.message:find("three notes within a second", 1, true), label .. err.message)
    end
  end
end
-- Here the first note of a beam does not fit alone at the end of a line. The lines are
-- chosen again, and the chord after it was arranged with its stem up, not for the beam.
do
  local s = model.new { mode = "measured" }
  s:add_staff { id = "s", meter = "3/4", key = "3" }
  for i, note in ipairs {
    "<fisis'' bisis'' c'''>8", "<g''>8", "<f g>8~", "<f g>8", "r16", "<eis'' g'' bis''>16", "<ceses' deses' g'>8.", "<ces''' c'''' disis''''>32",
    "r8.", "<ges g' c''>4~", "<ges g' c''>8.", "<fis' gis' d'' e'' e'''>2.~", "<fis' gis' d'' e'' e'''>16~", "<fis' gis' d'' e'' e'''>64",
  } do s:add_note { id = "n" .. i, text = note } end
  T.check(s:finish(), "valid music")
  local label = name .. ", chord arranged again, "
  local systems = assert(layout.score(s, { width = name == "Leland" and 39.8 or 39.2, font = font }))
  for _, system in ipairs(systems) do
    check_stems(system, label)
    clear.pairs(objects(system), font.defaults.stemThickness, function(ok, message) T.check(ok, label .. message) end)
  end
end

T.check(drawn >= count / 2, name .. ": most of the music is drawn")
T.finish(("random chords %s (%d drawn, %d refused)"):format(name, drawn, refused))
