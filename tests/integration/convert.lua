-- Groups of three scores: by transcribe.feed, from a converted file and from the source.
local T = dofile((os.getenv("UTQUEANT_ROOT") or ".") .. "/tests/lib.lua")
local json = require("utqueant.json")
local scores = json.decode(T.read(arg[1])).scores
T.equal(#scores, tonumber(arg[2]), "the number of scores")
local ways = { "converted", "direct" }
for i = 1, #scores, 3 do
  local fed = scores[i]
  T.check(#fed.systems > 0, "score " .. i .. " is engraved")
  for k, way in ipairs(ways) do
    local other = scores[i + k]
    T.check(json.encode(fed.model) == json.encode(other.model), ("the same elements, score %d, %s"):format(i, way))
    T.check(json.encode(fed.systems) == json.encode(other.systems), ("the same geometry, score %d, %s"):format(i, way))
    T.equal(other.font, fed.font, "the music font")
  end
end
T.check(#scores[25].systems > #scores[7].systems, "more systems on shorter lines")
T.finish("converted scores")
