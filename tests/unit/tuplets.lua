-- Exact time, written durations, group identity, validation and beam offsets.
local T = ...
local model = require("utqueant.model")
local beam = require("utqueant.beam")
local function measured() return model.new { mode = "measured" } end

local score = measured()
score:set_meter("2/4", {})
score:set_partial("4", {})
score:begin_tuplet(" 3 / 2 ")
score:add_shorthand { notes = "c'8 d' e'", text = T.text(2) }
score:end_tuplet()
for i = 1, 2 do
  score:begin_tuplet("5/4")
  for j = 1, 5 do score:add_note { text = j == 3 and "r16" or "c'16" } end
  score:end_tuplet()
end
score:add_note { text = "g'2" }
T.check(score:finish(), "triplet pickup, quintuplets, then half note")
T.equal(#score.warnings, 0, "scaled groups fit measures exactly")
local voice = score.voices[1]
local e = voice.events
local times = beam.annotate(voice)
T.equal(tostring(voice.length), "5/4", "exact total")
T.equal(e[1].head, 8, "written figure preserved")
T.equal(tostring(e[3].duration), "1/12", "duration inherited inside syllable, scaled once")
T.equal(tostring(times[e[3]].offset), "5/12", "triplet pickup offset")
T.check(e[4].auto and e[15].auto, "automatic bars after full pickup and measure")
T.equal(tostring(e[7].duration), "1/20", "scaled rest")
T.equal(tostring(times[e[10]].offset), "1/4", "second quintuplet offset")
T.check(e[9].tuplet ~= e[10].tuplet, "adjacent groups with same ratio remain distinct")
local report = score:describe().voices[1].events
T.equal(report[3].tuplet_first, e[1].id, "tuplet first ID")
T.equal(report[3].tuplet, "3/2", "tuplet ratio")
T.equal(report[16].tuplet, nil, "no leakage after group")

local dotted = measured()
dotted:begin_tuplet("6/4")
local dot = dotted:add_note { text = "c'8." }
dotted:add_note { text = "d'16" }
dotted:end_tuplet()
T.check(dotted:finish(), "mixed, dotted figures")
T.equal(dot.tuplet.n, 6, "unreduced written numerator")
T.equal(dot.dots, 1, "written dot")
T.equal(tostring(dot.duration), "1/8", "scaled dotted duration")

for _, ratio in ipairs { "3", "", "1/2", "3/0", "0/2", "3/-2", "3:2", "2/2", "17/2", "3/17", "3/2x", "2.0/3" } do
  local bad = measured()
  bad:begin_tuplet(ratio)
  bad:end_tuplet()
  T.check(not bad:finish() and bad.errors[1].message:find("invalid tuplet ratio"), "reject '" .. ratio .. "'")
end
local open = measured()
open:begin_tuplet("3/2")
T.check(not open:finish(), "unclosed tuplet")
