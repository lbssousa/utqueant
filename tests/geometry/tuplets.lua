-- Tuplet geometry in the emitted PDF, in points, for Bravura and Leland.
local P = dofile((os.getenv("UTQUEANT_ROOT") or ".") .. "/tests/pdf.lua")
local T = dofile(P.root .. "/tests/lib.lua")
local json = require("utqueant.json")
local smufl = require("utqueant.smufl")
local pdf = P.systems(arg[1])
local scores = json.decode(T.read(arg[2])).scores
kpse.set_program_name("luatex")
local font
for _, name in ipairs(smufl.metadata_names(arg[3])) do
  local file = kpse.find_file(name, "tex")
  if file then font = smufl.from_metadata(T.read(file)); break end
end

local expected = { "335", "33", "53", "22", "11", "3", "3", "16" }
local arms = { 0, 4, 4, 4, 0, 0, 0, 0 }
local beams = { 4, 0, 5, 0, 2, 1, 1, 4 }
local tol = 0.05
local codes = {}
for i = 0, 9 do codes[i+1] = 0xE880 + i end
T.equal(#pdf.leaks, 0, "no graphics state leaks")
T.equal(#pdf, #expected, "PDF systems")
T.equal(#scores[6].systems, 2, "narrow column breaks between tuplets")
local idx = 0
for _, score in ipairs(scores) do
  for _, js in ipairs(score.systems) do
    idx = idx + 1
    local sys = pdf[idx]
    local unit = sys.space
    local label = "system " .. idx .. " "
    local numbers = P.symbols(sys, table.unpack(codes))
    local digits = ""
    for _, g in ipairs(numbers) do digits = digits .. (g.codes[1] - 0xE880) end
    T.equal(digits, expected[idx], label .. "numerals")
    local brackets, bars = {}, {}
    for _, p in ipairs(sys.polygons) do
      local target = #p.corners == 6 and brackets or bars
      target[#target + 1] = p
    end
    T.equal(#brackets, arms[idx], label .. "bracket arms")
    T.equal(#bars, beams[idx], label .. "beam count")
    local arm, number = 0, 0
    for _, op in ipairs(js.objects) do
      if op.role == "tuplet-bracket" then
        arm = arm + 1
        local c = brackets[arm].corners
        for k, v in ipairs(c) do
          T.near(v[1], sys.x1 + unit * op.points[2*k - 1], tol, label .. "bracket x")
          T.near(v[2], sys.y + unit * op.points[2*k], tol, label .. "bracket y")
        end
        T.near(math.abs(c[2][2] - c[3][2]), unit * font.defaults.tupletBracketThickness, tol, label .. "stroke")
        T.near(math.abs(c[6][2] - c[1][2]), unit * 0.65, tol, label .. "hook")
      elseif op.role == "tuplet-number" then
        number = number + 1
        local g = numbers[number]
        T.near(g.x, sys.x1 + unit * op.x, tol, label .. "digit x")
        T.near(g.y, sys.y + unit * op.y, tol, label .. "digit y")
        local l, r, low, high = P.ink(g)
        T.check(high <= sys.y + unit * js.top + tol and low >= sys.y + unit * js.bottom - tol, label .. "inside system")
        T.check(low >= sys.y + unit * 2.4 - tol or high <= sys.y - unit * 2.4 + tol, label .. "clear staff")
        if #brackets > 0 then
          local a, b = brackets[2*number - 1], brackets[2*number]
          local x1, y1 = table.unpack(a.corners[1])
          local x2, y2 = table.unpack(b.corners[1])
          T.near((l + r) / 2, (x1 + x2) / 2, tol, label .. "number centred")
          T.near(l - a.x2, unit * 0.2, tol, label .. "left gap")
          T.near(b.x1 - r, unit * 0.2, tol, label .. "right gap")
          T.check(math.abs(y2 - y1) <= unit * 1.5 + tol and math.abs(y2 - y1) <= 0.25 * (x2 - x1) + tol,
            label .. "bounded slope")
          if idx == 2 then T.check((y2 - y1) * (number == 1 and 1 or -1) > 0, label .. "follows contour") end
        end
        for _, p in ipairs(bars) do
          if l < p.x2 and r > p.x1 then
            T.check(low >= p.y2 + unit * 0.4 - tol or high <= p.y1 - unit * 0.4 + tol, label .. "beam clearance")
          end
        end
      end
    end
    if idx == 5 or idx == 8 then
      local _, r = P.ink(numbers[1])
      local l = P.ink(numbers[2])
      local scale = numbers[1].size / (4 * unit)
      if idx == 5 then T.near(scale, 1, 0.001, label .. "full-sized numeral") end
      if idx == 8 and arg[3] == "Bravura" then T.check(scale < 0.95, label .. "reduced numeral") end
      T.near(l - r, unit * scale * 0.08, 0.005, label .. "scaled digit gap")
    end
    T.equal(number, #numbers, "JSON number count")
    T.equal(arm, #brackets, "JSON bracket count")
  end
end
T.finish("tuplets " .. arg[3])
