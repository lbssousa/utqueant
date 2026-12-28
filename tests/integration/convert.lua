-- Pairs of scores: by transcribe.feed and from a converted file.
local T = dofile((os.getenv("UTQUEANT_ROOT") or ".") .. "/tests/lib.lua")
local json = require("utqueant.json")
local scores = json.decode(T.read(arg[1])).scores
T.equal(#scores, tonumber(arg[2]), "the number of scores")
for i = 1, #scores, 2 do
  local fed, converted = scores[i], scores[i + 1]
  T.check(#fed.systems > 0, "score " .. i .. " is engraved")
  T.check(json.encode(fed.model) == json.encode(converted.model), "the same elements, score " .. i)
  T.check(json.encode(fed.systems) == json.encode(converted.systems), "the same geometry, score " .. i)
end
T.finish("converted scores")
