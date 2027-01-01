-- In the PDF: accidentals beside ledger lines, octaves in a chord, ties of single notes
-- across a change of clef, and the bars of measures with divisions inside.
-- Usage: texlua tests/geometry/accidentals.lua file.pdf font
local P = dofile((os.getenv("UTQUEANT_ROOT") or ".") .. "/tests/pdf.lua")
local T = dofile(P.root .. "/tests/lib.lua")
local systems, name = P.systems(arg[1]), arg[2]
local read_objects = assert(loadfile(P.root .. "/tests/objects.lua"))(P, name)
local clear = dofile(P.root .. "/tests/clear.lua")
local kind, font = read_objects.kind, read_objects.font
local tol = 0.012 -- staff spaces
T.equal(#systems.leaks, 0, "graphics state")

local objects = {}
for i, system in ipairs(systems) do objects[i] = read_objects.objects(system) end

-- What each system has, written by hand: accidentals, how many of them have a ledger line
-- at their height, and how many ledger lines there are.
local expected = {
  { 10, 7 }, { 1, 1 }, { 2, 0 }, -- chant, with the sign of the custos; its second line; small notes
  { 8, 8 }, { 3, 1 }, -- a note alone in measured music
  { 14, 7 }, { 0, 0 }, -- a shared staff
  { 15, 1 }, -- chords
}
for i, wanted in ipairs(expected) do
  local label = ("%s, system %d: "):format(name, i)
  local signs, legers, beside = kind(objects[i], "sign"), kind(objects[i], "leger"), 0
  T.equal(#signs, wanted[1], label .. "accidentals")
  for _, sign in ipairs(signs) do
    local near = false
    for _, line in ipairs(legers) do
      if line.y1 < sign.y2 and line.y2 > sign.y1 then
        T.check(sign.x2 <= line.x1 - 0.1 + tol or sign.x1 >= line.x2 + 0.1 - tol,
          ("%san accidental from %.2f to %.2f and a ledger line from %.2f to %.2f"):format(label, sign.x1, sign.x2, line.x1, line.x2))
        near = near or line.x1 > sign.x2 and line.x1 < sign.x2 + 0.1 + tol
      end
    end
    if near then beside = beside + 1 end
    for _, other in ipairs(signs) do
      T.check(other == sign or other.x2 <= sign.x1 + tol or other.x1 >= sign.x2 - tol or other.y2 <= sign.y1 + tol or other.y1 >= sign.y2 - tol,
        label .. "two accidentals apart")
    end
    for _, head in ipairs(kind(objects[i], "head")) do
      T.check(head.x2 <= sign.x1 - 0.1 or head.x1 >= sign.x2 + 0.1 or head.y2 <= sign.y1 + tol or head.y1 >= sign.y2 - tol, label .. "an accidental and a head apart")
    end
  end
  T.equal(beside, wanted[2], label .. "accidentals 0.1 from a ledger line")
end

-- Chords: the accidentals in columns from the heads, by their heights
do
  local signs, heads = kind(objects[8], "sign"), kind(objects[8], "head")
  local chords = {}
  for _, head in ipairs(heads) do
    local last = chords[#chords]
    if not last or head.x1 > last.x2 + 1 then
      chords[#chords + 1] = { x1 = head.x1, x2 = head.x2, edges = {} }
    else last.x2 = math.max(last.x2, head.x2) end
  end
  T.equal(#chords, 4, "four chords")
  for _, sign in ipairs(signs) do
    local own
    for _, item in ipairs(chords) do if not own and item.x1 > sign.x2 then own = item end end
    local place
    for _, edge in ipairs(own.edges) do if math.abs(edge.x - sign.x2) < 0.02 then place = edge end end
    if not place then place = { x = sign.x2 } own.edges[#own.edges + 1] = place end
    place[#place + 1] = math.floor(2 * sign.y + 0.5) / 2
  end
  for c, wanted in ipairs {
    "2.5 -1.0 | 1.5 -2.5", -- des' ges' ees'' ges''
    "2.5 -1.0 | 1.5 -2.5", -- des' ges' ees'' gis'': the same step with two signs
    "0.0 -3.5 | -1.0", -- bes d' ges' bes'
    "2.0 -1.5 | 0.5 -3.0", -- cis' fis' cis'' fis''
  } do
    local own, texts = chords[c].edges, {}
    table.sort(own, function(a, b) return a.x > b.x end)
    for i, edge in ipairs(own) do
      table.sort(edge, function(a, b) return a > b end)
      for k, y in ipairs(edge) do edge[k] = ("%.1f"):format(y) end
      texts[i] = table.concat(edge, " ")
    end
    T.equal(table.concat(texts, " | "), wanted, name .. ": columns of chord " .. c)
  end
end

-- Ties across a change of clef: { up, height of the first head, of the second } for each
local function ties(system, wanted, most, lift)
  local curves, heads = kind(objects[system], "curve"), kind(objects[system], "head")
  T.equal(#curves, #wanted, name .. ": ties in system " .. system)
  local used = {}
  for i, item in ipairs(wanted) do
    local label = ("%s, system %d, tie %d: "):format(name, system, i)
    local found
    for _, curve in ipairs(curves) do
      if not used[curve] and curve.up == item[1] and math.abs(curve.start.y - item[2]) < lift and math.abs(curve.stop.y - item[3]) < lift then
        found = found or curve
      end
    end
    if T.check(found, label .. "its side and its ends") then
      used[found] = true
      local high, low = math.max(found.start.y, found.stop.y), math.min(found.start.y, found.stop.y)
      local depth = item[1] and found.y2 - high or low - found.y1
      T.check(depth <= most, ("%sa low arch, not %.2f"):format(label, depth))
      for _, line in ipairs(lift < 1 and kind(objects[system], "leger") or {}) do -- on a staff with one voice
        T.check(clear.curve_clear(found, line), label .. "clear of a ledger line")
      end
      -- the arch passes the ink of everything between the two notes
      for _, other in ipairs(objects[system]) do
        if other.kind == "prefix" and other.inside then
          for _, p in ipairs(found.points) do T.check(not other.inside(p.x, p.y), label .. "clear of the clef") end
        elseif other.kind == "head" or other.kind == "prefix" then
          for _, p in ipairs(found.points) do
            T.check(p.x < other.x1 or p.x > other.x2 or p.y < other.y1 or p.y > other.y2, label .. "clear of a " .. other.kind)
          end
        end
      end
    end
  end
  T.check(#heads > 0, "heads")
end
ties(9, { { true, -3, 3 }, { false, 3, -3 }, { true, -2, 4 }, { false, 1.5, -4.5 } }, 3.05, 0.75)
ties(22, { { false, 3.5, -2.5 }, { true, -3.5, 2.5 } }, 3, 0.75) -- they begin beyond the ledger lines of the first note
ties(10, { { true, 0.5, 3.5 }, { false, -2, 1 } }, 5, 1.5) -- the ends may stand away from the notes of the other voice

-- The automatic bars of the measures, and nothing else but the bars that were written
local function strokes(i)
  local list = {}
  for _, bar in ipairs(kind(objects[i], "bar")) do list[#list + 1] = ("%.1f %.1f"):format(bar.y1, bar.y2) end
  return list
end
for _, first in ipairs { 12, 15 } do
  local label = ("%s, organ in system %d: "):format(name, first)
  local vocal = kind(objects[first], "bar")
  local heads = kind(objects[first], "head")
  T.equal(#heads, 5, label .. "five notes of the voice")
  local measures = {}
  for _, bar in ipairs(vocal) do
    if math.abs(bar.y1 + 2) < tol and math.abs(bar.y2 - 2) < tol then measures[#measures + 1] = bar end
  end
  -- a single bar after two notes and after four, and the two strokes of the finalis
  T.equal(#measures, 4, label .. "bars of the voice: " .. table.concat(strokes(first), ", "))
  T.equal(#vocal, first == 12 and 5 or 4, label .. "and the minima")
  if #measures == 4 and #heads == 5 then
    T.check(measures[1].x1 > heads[2].x2 and measures[1].x2 < heads[3].x1, label .. "the first bar is after the second note")
    T.check(measures[2].x1 > heads[4].x2 and measures[2].x2 < heads[5].x1, label .. "the second bar is after the fourth note")
  end
  local commas = P.symbols(systems[first], 0xE4CE)
  T.equal(#commas, first == 12 and 0 or 1, label .. "the virgula")
  -- the long strokes of the organ are at the same places
  local space = systems[first].space
  local long = {}
  for i = first, first + 2 do
    for _, r in ipairs(systems[i].rules) do
      if r.y2 - r.y1 > 10 * space and r.x2 - r.x1 < 0.5 * space then long[#long + 1] = (r.x1 - systems[first].x1) / space end
    end
  end
  table.sort(long)
  T.equal(#long, 4, label .. "bars of the organ")
  for k, x in ipairs(long) do if measures[k] then T.near(x, measures[k].x1, 0.05, label .. "bar " .. k .. " of the organ under that of the voice") end end
end

-- The beats go on after the division: beams of the third and fourth and of the last two
-- eighth notes; the sharp lasts, so only the natural and the sharp of the next measure follow.
do
  local heads, beams = kind(objects[18], "head"), kind(objects[18], "beam")
  T.equal(#heads, 7, name .. ": notes after a division")
  T.equal(#beams, 2, name .. ": beams after a division")
  for i, pair in ipairs { { 3, 4 }, { 5, 6 } } do
    if beams[i] then
      T.near(beams[i].x1, heads[pair[1]].x2, 0.2, name .. ": a beam begins at note " .. pair[1])
      T.near(beams[i].x2, heads[pair[2]].x2, 0.2, name .. ": a beam ends at note " .. pair[2])
    end
  end
  local codes = {}
  for i, sign in ipairs(kind(objects[18], "sign")) do codes[i] = ("%X"):format(sign.code) end
  T.equal(table.concat(codes, " "), "E262 E261 E262", name .. ": accidentals after a division")
end
-- A double bar written in the organ under a finalis inside a measure does not count either:
-- the strokes through the organ stand under those of the voice.
do
  local space = systems[19].space
  local sung, long = {}, {}
  for _, r in ipairs(kind(objects[19], "bar")) do sung[#sung + 1] = r.x1 end
  for _, r in ipairs(systems[20].rules) do
    if r.y2 - r.y1 > 10 * space and r.x2 - r.x1 < 0.5 * space then long[#long + 1] = (r.x1 - systems[19].x1) / space end
  end
  for _, r in ipairs(systems[21].rules) do
    if r.y2 - r.y1 > 10 * space and r.x2 - r.x1 < 0.5 * space then long[#long + 1] = (r.x1 - systems[19].x1) / space end
  end
  table.sort(sung)
  table.sort(long)
  T.equal(#sung, 6, name .. ": a finalis, two measures and a finalis in the voice")
  T.equal(#long, 6, name .. ": as many strokes through the organ")
  for i, x in ipairs(long) do T.near(x, sung[i] or 0, 0.05, name .. ": stroke " .. i .. " of the organ") end
end
-- After a maior or a finalis inside a measure the signs in force come again. Per system, the
-- signs of each note, by the head that follows them
local glyphs = { [0xE260] = "b", [0xE261] = "n", [0xE262] = "#" }
local function signs_by_note(i)
  local heads, out = {}, {}
  for _, head in ipairs(kind(objects[i], "head")) do heads[#heads + 1] = head end
  table.sort(heads, function(a, b) if math.abs(a.x1 - b.x1) < 0.3 then return a.y > b.y end return a.x1 < b.x1 end)
  for k, head in ipairs(heads) do
    out[k] = "-"
    for _, sign in ipairs(kind(objects[i], "sign")) do
      if math.abs(sign.y - head.y) < tol and sign.x2 < head.x1 and sign.x2 > head.x1 - 1 then out[k] = glyphs[sign.code] or "?" end
    end
  end
  return table.concat(out, " ")
end
for i, wanted in pairs {
  [19] = "# # - - -", -- the voice above the organ: a finalis
  [20] = "# # - - -", -- the right hand: its double bar ends the accidentals, and the sign comes once
  [23] = "n b b n - - - n - n", -- f' natural, b' flat | both again; after the finalis the note after the tied one
  [24] = "# # - # # - -", -- f'' and c' sharp | c' again; then f'', one head of both voices
  [28] = "# # - - - - - -", [29] = "# - - - - - - -", -- an invisible bar of the organ ends no accidentals
  [31] = "# # - - - - - -", [32] = "# # - - - - - -", -- a bar between the staves ends those of all
} do T.equal(signs_by_note(i), wanted, name .. ": signs of system " .. i) end

-- Two signs of a shared staff are 0.2 apart, and no further than they need.
do
  local signs, near = kind(objects[26], "sign"), 0
  T.equal(#signs, 15, name .. ": signs on a shared staff")
  for i, a in ipairs(signs) do
    for k = 1, i - 1 do
      local b = signs[k]
      if a.y1 < b.y2 and b.y1 < a.y2 then
        local gap = math.max(a.x1 - b.x2, b.x1 - a.x2)
        T.check(gap >= 0.2 - tol, ("%s: two signs are %.2f apart"):format(name, gap))
        if gap < 0.2 + tol then near = near + 1 end
      end
    end
  end
  T.check(near >= 5, name .. ": signs side by side: " .. near)
end

-- The measures of the organ start again under a bar of the voice inside one, without a bar
-- of its own there: beams of the second and third notes and of the next two, and the next
-- bar under that of the voice.
for _, first in ipairs { 28, 31 } do
  local label = ("%s, system %d: "):format(name, first)
  local heads, beams = kind(objects[first + 1], "head"), kind(objects[first + 1], "beam")
  T.equal(#heads, 8, label .. "notes of the organ")
  T.equal(#beams, 2, label .. "beams of the organ")
  for i, pair in ipairs { { 2, 3 }, { 4, 5 } } do
    if beams[i] and heads[pair[2]] then
      T.near(beams[i].x1, heads[pair[1]].x2, 0.2, label .. "a beam begins at note " .. pair[1])
      T.near(beams[i].x2, heads[pair[2]].x2, 0.2, label .. "a beam ends at note " .. pair[2])
    end
  end
  local space, sung = systems[first].space, {}
  for _, bar in ipairs(kind(objects[first], "bar")) do
    if math.abs(bar.y1 + 2) < tol and math.abs(bar.y2 - 2) < tol then sung[#sung + 1] = bar.x1 end
  end
  table.sort(sung)
  T.equal(#sung, first == 28 and 2 or 1, label .. "bars of the voice on its staff")
  local long = {}
  for i = first, first + 2 do
    for _, r in ipairs(systems[i].rules) do
      if r.y2 - r.y1 > 10 * space and r.x2 - r.x1 < 0.5 * space then long[#long + 1] = (r.x1 - systems[first].x1) / space end
    end
  end
  T.equal(#long, 1, label .. "one bar through the organ")
  T.near(long[1] or 0, sung[#sung] or 1, 0.05, label .. "under that of the voice")
end
T.equal(#systems, 33, "systems")
T.finish("accidentals " .. name)
