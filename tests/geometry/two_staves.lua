-- Check visible heads, their stems and the shared staff signs in both fonts.
local P = dofile((os.getenv("UTQUEANT_ROOT") or ".") .. "/tests/pdf.lua")
local T = dofile(P.root .. "/tests/lib.lua")
local pdf = P.systems(arg[1])
local scores = require("utqueant.json").decode(T.read(arg[2])).scores
local tol = 0.05
T.equal(#pdf.leaks, 0, "graphics state")
T.equal(#pdf, 34, "seventeen two-staff systems")
local counts = { 7,6, 6,5, 14,8, 7,4, 14,8, 14,8, 14,8, 8,4, 4,4, 2,4, 2,2, 2,2, 3,2, 0,2, 4,2, 8,6, 8,6 }
local function heads(i) return P.symbols(pdf[i], 0xE0A2, 0xE0A3, 0xE0A4) end
local function center(g)
  local l, r = P.ink(g)
  return (l + r) / 2
end
local function full_bars(row)
  local found = {}
  for _, r in ipairs(row.rules) do
    if math.abs(r.y1 - row.y + 2*row.space) < tol and math.abs(r.y2 - row.y - 2*row.space) < tol then
      found[#found+1] = r.x1
    end
  end
  return found
end
local base = 0
for n, score in ipairs(scores) do
  T.equal(#score.systems, ({1,1,2,3,1,1,1,2,2,1,1,1})[n], "common line breaks")
  local up = {}
  for _, v in ipairs(score.model.voices) do
    if not up[v.staff] then up[v.staff] = v.id end
  end
  for _, sys in ipairs(score.systems) do
    local first = pdf[base+1]
    for j, staff in ipairs(score.model.staves) do
      local row = pdf[base+j]
      T.equal(#heads(base+j), counts[base+j], "visible heads on row " .. (base+j))
      T.near(row.x1, first.x1, tol, "common left")
      T.near(row.x2, first.x2, tol, "common right")
      T.equal(#P.symbols(row, j == 1 and base ~= 26 and 0xE050 or 0xE062), 1, "one initial clef")
      local unit = row.space
      local used = {}
      for _, op in ipairs(sys.objects) do
        if op.role == "stem" and op.staff == staff.id then
          local direction = op.voice == up[staff.id] and "up" or "down"
          T.equal(op.direction, direction, "voice order for " .. op.note)
          local x = row.x1 + unit * op.x1
          local y = first.y + unit * (direction == "up" and op.y1 or op.y2)
          local found
          for _, r in ipairs(row.rules) do
            local start = direction == "up" and r.y1 or r.y2
            if not used[r] and math.abs(r.x1 - x) < tol and math.abs(start - y) < tol
              and r.y2 - r.y1 > 2*unit then
              found, used[r] = r, true
              break
            end
          end
          T.check(found, "visible stem of " .. op.note)
        end
      end
    end
    base = base + 2
  end
end

-- In piece 09 the alto alone attacks at 3/8. Compare the ink centres of
-- all thirteen heads to the four distinct onsets.
local columns = {}
for i = 1, 2 do
  for _, g in ipairs(heads(i)) do
    local x = center(g)
    local bucket = x
    for at in pairs(columns) do if math.abs(at - x) < tol then bucket = at end end
    columns[bucket] = (columns[bucket] or 0) + 1
  end
end
local ordered = {}
for at in pairs(columns) do ordered[#ordered+1] = at end
table.sort(ordered)
T.equal(#ordered, 4, "piece 09 onsets")
for i, count in ipairs {4,4,1,4} do T.equal(columns[ordered[i]], count, "piece 09 simultaneous heads") end
T.equal(#pdf[1].polygons, 1, "one alto beam")
T.equal(#P.symbols(pdf[3], 0xE262), 1, "unison has one sharp")
local function separated(a, b, what)
  local _, right = P.ink(a)
  T.check(right < P.ink(b), what)
end
local treble, bass = heads(3), heads(4)
separated(treble[2], treble[3], "unequal unison")
separated(treble[5], treble[6], "crossed voices")
separated(bass[2], bass[3], "second")
local rests = P.symbols(pdf[4], 0xE4E5)
T.equal(#rests, 2, "both rests")
table.sort(rests, function(a,b) return a.y < b.y end)
local _, _, _, bottom_top = P.ink(rests[1])
local _, _, top_bottom = P.ink(rests[2])
T.check(bottom_top < top_bottom, "vertical rest clearance")
T.near(center(rests[1]), center(rests[2]), tol, "aligned rests")

for i = 9, 13, 2 do
  local upper, lower = full_bars(pdf[i]), full_bars(pdf[i+1])
  T.equal(#upper, i == 13 and 1 or 2, "single automatic stroke")
  T.equal(#lower, #upper, "same number of bars")
  for k, x in ipairs(upper) do T.near(lower[k], x, tol, "aligned bars") end
  for j = i, i+1 do
    T.equal(#P.symbols(pdf[j], 0xE262), 1, "shared key signature")
    T.equal(#P.symbols(pdf[j], 0xE084), i == 9 and 2 or 0, "one initial meter")
  end
end
T.equal(#P.symbols(pdf[15], 0xE262), 2, "sharp shared until conflict")
T.equal(#P.symbols(pdf[15], 0xE261), 2, "conflicting natural and later reminder")
T.equal(#P.symbols(pdf[17], 0xE07C, 0xE062), 1, "one clef change")
T.equal(#P.symbols(pdf[17], 0xE260), 1, "one key change")
T.equal(#P.symbols(pdf[17], 0xE083, 0xE084), 2, "one meter change")
T.equal(#P.symbols(pdf[19], 0xE1E7), 2, "one dot for each shared head")
T.equal(#P.symbols(pdf[20], 0xE262), 2, "a group bar resets the other staff")
for i = 19, 20 do
  T.equal(#pdf[i].polygons, 0, "no beam crossing the shared stroke")
  T.equal(#P.symbols(pdf[i], 0xE240, 0xE241), 4, "both voices keep their flags")
end
local reminder = P.symbols(pdf[23], 0xE262)
T.equal(#reminder, 1, "one reminder at the shared break")
separated(heads(23)[1], reminder[1], "alto clears the reprinted sharp")
separated(reminder[1], heads(23)[2], "reminder precedes the tied note")
local change = P.symbols(pdf[25], 0xE07C, 0xE062)
T.equal(#change, 1, "one final clef from the ending part")
local next_head = heads(25)[3]
separated(change[1], next_head, "final clef clears the continuing voice")
T.near(next_head.y - pdf[25].y, 4.5 * pdf[25].space, tol, "continuing voice uses bass clef")
T.equal(#P.symbols(pdf[25], 0xE261), 1, "natural in the new key")
T.equal(#P.symbols(pdf[27], 0xE262), 1, "empty staff inherits the last key")
T.equal(#P.symbols(pdf[29], 0xE07A, 0xE262, 0xE261), 0, "no extra clef or key")
T.equal(#P.symbols(pdf[29], 0xE084), 2, "meter only at the start")
for _, i in ipairs { 31, 33 } do
  local row = pdf[i]
  local notes = P.symbols(row, 0xE0A4)
  local upper, lower = full_bars(row), full_bars(pdf[i+1])
  T.equal(#P.symbols(row, 0xE083), 1, "one 3/4 change")
  T.equal(#upper, 2, "two automatic strokes")
  T.equal(#notes, 6, "six quarter notes")
  T.check(center(notes[3]) < upper[2] and upper[2] < center(notes[4]), "bar after three quarters")
  T.near(lower[2], upper[2], tol, "aligned 3/4 bar on the other staff")
end
T.near(full_bars(pdf[31])[2], full_bars(pdf[33])[2], tol, "identical bar for either meter owner")
T.finish("two staves " .. arg[3])
