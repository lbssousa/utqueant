-- Corpus pieces 09 (two versions) and 10 are the last three model-only scores.
local T = dofile((os.getenv("UTQUEANT_ROOT") or ".") .. "/tests/lib.lua")
local json = require("utqueant.json")
local scores = json.decode(T.read(arg[1])).scores
local two, four, organ = scores[#scores - 2], scores[#scores - 1], scores[#scores]
for _, score in ipairs { two, four, organ } do
  T.equal(#score.systems, 0, "no engraving with render=false")
end
local a, b = two.model, four.model
T.equal(#a.staves, 2, "SATB on two staves")
T.equal(#b.staves, 4, "SATB on four staves")
T.equal(b.staves[3].clef, "treble_8", "octave treble clef for tenor")
T.equal(#a.voices, 4, "four parts")
T.equal(#b.voices, 4, "four parts on separate staves")
for i, part in ipairs { "soprano", "alto", "tenor", "bass" } do
  T.equal(a.voices[i].id, part, "two-staff voice order")
  T.equal(b.voices[i].id, part, "four-staff voice order")
  T.equal(a.voices[i].staff, i <= 2 and "upper" or "lower", "two voices per staff")
  T.equal(b.voices[i].staff, b.staves[i].id, "one voice per staff")
  T.equal(json.encode(a.voices[i].events), json.encode(b.voices[i].events), "identical part " .. part)
end
T.equal(json.encode(a.timeline), json.encode(b.timeline), "time columns independent of staff assignment")
T.equal(#a.timeline, 5, "four attacks and the end")
for i, time in ipairs { "0/1", "1/4", "3/8", "1/2", "1/1" } do
  T.equal(a.timeline[i].time, time, "SATB column " .. i)
end
local expected = {
  { "s1", "a1", "t1", "b1" }, { "s2", "a2", "t2", "b2" },
  { "-s2", "a3", "-t2", "-b2" }, { "s3", "a4", "t3", "b3" }, { "end", "", "", "" },
}
for i, row in ipairs(expected) do
  local cells = a.timeline[i].voices
  T.equal(#cells, 4, "four voice slots")
  for j, id in ipairs(row) do
    local cell = cells[j]
    T.equal(cell.voice, a.voices[j].id, "voice identity")
    local hold = cell.held and "-" .. cell.held or ""
    T.equal(hold .. table.concat(cell.events, " "), id, "onsets and holds")
    T.equal(cell.ending, i == 5 and true or nil, "end marker")
  end
end
T.equal(organ.model.timeline[2].voices[2].held, "r1", "right-hand chord sustained")
T.equal(organ.model.timeline[4].voices[1].events[1], "d1", "chant division preserved")
T.finish("measured timeline")
