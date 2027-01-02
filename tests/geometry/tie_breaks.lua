-- Line breaks under a tie, and how far a cut tie goes, measured in the PDF of
-- tie_breaks.tex. The report only says how many systems each score has.
-- Usage: texlua tests/geometry/tie_breaks.lua file.pdf file.utqgeom.json font
local P = dofile((os.getenv("UTQUEANT_ROOT") or ".") .. "/tests/pdf.lua")
local T = dofile(P.root .. "/tests/lib.lua")
local json = require("utqueant.json")
local pdf, name = P.systems(arg[1]), arg[3]
local report = json.decode(T.read(arg[2])).scores
local reader = assert(loadfile(P.root .. "/tests/objects.lua"))(P, name)

-- Each score: its staves, and the heads on each line of its first staff
local scores = {
  { 1, "16 14 3" }, { 1, "12" }, { 2, "26 6" }, { 4, "6 8 3" }, { 3, "14 3" }, { 1, "30 9" }, { 1, "12 6" },
  { 1, "9 3" }, { 1, "5 1" }, { 1, "12 2" }, { 1, "1 1 1" }, { 1, "2 2 2 4 4" }, { 1, "5 4 3 1" }, { 3, "6 2" },
  { 1, "2 8" }, { 4, "2 8" },
}
T.equal(#report, #scores, name .. ": scores")
local at, lines = 0, {}
for i, score in ipairs(scores) do
  lines[i] = {}
  local heads = {}
  for j in ipairs(report[i].systems) do
    lines[i][j] = {}
    for staff = 1, score[1] do lines[i][j][staff] = reader.objects(pdf[at + staff]) end
    at = at + score[1]
    local count = 0
    for _, item in ipairs(lines[i][j][1]) do if item.kind == "head" then count = count + 1 end end
    heads[j] = count
  end
  T.equal(table.concat(heads, " "), score[2], ("%s, score %d: heads on each line"):format(name, i))
end
T.equal(at, #pdf, name .. ": staves")

-- The cut ties at the end of a line: how long they are, and their white before the bar.
local function endings(staff)
  local bar, out = math.huge, {}
  local last = 0
  for _, item in ipairs(staff) do
    if item.kind == "head" then last = math.max(last, item.x1) end
  end
  for _, item in ipairs(staff) do if item.kind == "bar" and item.x1 > last then bar = math.min(bar, item.x1) end end
  for _, item in ipairs(staff) do
    if item.kind == "curve" and item.x1 > last then out[#out + 1] = { item.x2 - item.x1, bar - item.x2 } end
  end
  return out
end
local function check(i, j, count, reaches)
  local found = endings(lines[i][j][1])
  local where = ("%s, score %d, line %d"):format(name, i, j)
  T.equal(#found, count, where .. ": cut ties")
  for _, tie in ipairs(found) do
    if reaches then
      T.near(tie[2], 0.1, 0.03, where .. ": from the tie to the bar")
      T.check(tie[1] <= 6.03, where .. ": length " .. tie[1])
    else
      T.near(tie[1], 1.8, 0.04, where .. ": a tie that ends before the bar")
      T.check(tie[1] + tie[2] > 6, where .. ": a bar that is near enough")
    end
  end
end
for j, count in ipairs { 1, 1, 1, 3 } do check(12, j, count, true) end
check(13, 1, 1, true) check(13, 2, 1, true) check(13, 3, 1, false)
check(11, 1, 1, true)
T.finish("line breaks under a tie, " .. name)
