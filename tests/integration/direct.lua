-- The number of notes in each score of a report, for direct.sh.
local T = dofile((os.getenv("UTQUEANT_ROOT") or ".") .. "/tests/lib.lua")
for _, score in ipairs(require("utqueant.json").decode(T.read(arg[1])).scores) do
  local notes = 0
  for _, event in ipairs(score.model.voices[1].events) do notes = notes + (event.kind == "note" and 1 or 0) end
  io.write(notes, " ")
end
