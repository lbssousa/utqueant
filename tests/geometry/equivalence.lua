-- Linked elements and shorthands give the same model and geometry, apart
-- from the identifiers; the same file can be included twice.
local T = dofile((os.getenv("UTQUEANT_ROOT") or ".") .. "/tests/lib.lua")
local json = require("utqueant.json")
local report = json.decode(T.read(arg[1]))
local function normalize(score)
  local names, count = {}, 0
  local function visit(v)
    if type(v) ~= "table" then return end
    local keys = {}
    for k in pairs(v) do keys[#keys + 1] = k end
    table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
    for _, k in ipairs(keys) do
      if k == "id" or k == "bar" or k == "note" or k == "staff" or k == "last" then
        if type(v[k]) == "string" and not names[v[k]] then
          count = count + 1
          names[v[k]] = "#" .. count
        end
        v[k] = names[v[k]] or v[k]
      else
        visit(v[k])
      end
    end
  end
  visit(score)
  return json.encode(score)
end
T.equal(#report.scores, 5, "five scores")
local a, b, c = normalize(report.scores[1]), normalize(report.scores[2]), normalize(report.scores[3])
T.check(a == b, "linked elements and shorthand agree")
T.check(a == c, "a second inclusion agrees with the first")
T.equal(report.scores[4].model.staves[1].key, -3, "the key in the report")
T.check(normalize(report.scores[4]) == normalize(report.scores[5]), "key= and \\key agree")
T.finish("equivalence")
