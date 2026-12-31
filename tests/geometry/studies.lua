-- Verify the single-page measured corpus at each music font and staff size.
local P = dofile((os.getenv("UTQUEANT_ROOT") or ".") .. "/tests/pdf.lua")
local T = dofile(P.root .. "/tests/lib.lua")
local json = require("utqueant.json")
local pdf = P.systems(arg[1])
local scores = json.decode(T.read(arg[2])).scores
local font, size = arg[3], tonumber(arg[4])

local bar_times = {
  "1/1 2/1", "1/4 1/1 3/2", "0/1 3/4 3/2 9/4 3/1", "1/1 2/1", "1/1 2/1 11/4 7/2 17/4 5/1",
}
local heads = { 8, 8, 19, 17, 10, 13 }
local curves = { 1, 2, 1, 1, 2, 1 }
local polygons = { 1, 1, 8, 8, 2, 3 } -- beams and bracket arms
local idx = 0
T.equal(#pdf, 6, "six systems")
T.equal(#scores, 5, "five studies")
T.equal(#pdf.leaks, 0, "balanced graphics state")
for i, score in ipairs(scores) do
  T.equal(score.font, font, "selected font")
  T.equal(score.model.mode, "measured", "measured score")
  T.equal(#score.systems, i == 5 and 2 or 1, "line count")
  local times = {}
  for _, e in ipairs(score.model.voices[1].events) do
    if e.kind == "bar" then times[#times + 1] = e.time end
  end
  T.equal(table.concat(times, " "), bar_times[i], "bar positions in study " .. i)
  for _, js in ipairs(score.systems) do
    idx = idx + 1
    local sys = pdf[idx]
    local label = "system " .. idx .. " "
    T.equal(sys.page, 1, label .. "fits the page")
    T.near(sys.height, size, 0.05, label .. "staff height")
    T.near(sys.x2 - sys.x1, js.width * sys.space, 0.05, label .. "staff width")
    local notes = P.symbols(sys, 0xE0A2, 0xE0A3, 0xE0A4)
    T.equal(#notes, heads[idx], label .. "noteheads")
    T.equal(#sys.curves, curves[idx], label .. "ties and slurs")
    T.equal(#sys.polygons, polygons[idx], label .. "beams and brackets")
    for _, g in ipairs(notes) do
      local left, right = P.ink(g)
      T.check(left >= sys.x1 - 0.05 and right <= sys.x2 + 0.05, label .. "head within staff")
    end
    for _, op in ipairs(js.objects) do
      if op.role == "tie" and i == 5 then
        T.equal(op.cut, idx == 5 and "right" or "left", label .. "cut tie")
      end
    end
  end
end
T.equal(scores[2].model.staves[1].partial, "1/4", "quarter pickup")
T.equal(#P.symbols(pdf[2], 0xE883), 1, "triplet in vocal melody")
T.equal(#P.symbols(pdf[3], 0xE044), 4, "repeat dots")
T.equal(#P.symbols(pdf[3], 0xE4E5, 0xE4E6), 2, "quarter and eighth rests")
T.equal(#P.symbols(pdf[4], 0xE883), 3, "three triplets")
T.equal(#P.symbols(pdf[4], 0xE885), 1, "quintuplet")
T.equal(#P.symbols(pdf[5], 0xE083, 0xE084), 2, "courtesy meter")
T.equal(#P.symbols(pdf[6], 0xE083, 0xE084), 2, "new meter")
local sharps = P.symbols(pdf[6], 0xE262)
T.equal(#sharps, 2, "reprinted C sharp and later C sharp")
T.check(sharps[1].x < P.symbols(pdf[6], 0xE0A4)[1].x, "sharp before the tied-to head")
T.finish("measured corpus " .. font .. " " .. size)
