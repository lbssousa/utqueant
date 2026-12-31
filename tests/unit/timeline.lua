local T = ...
local model = require("utqueant.model")
local fraction = require("utqueant.fraction")
local function measured() return model.new { mode = "measured" } end

-- Three thirds of a beat meet two halves exactly. The short voice ends
-- between those attacks, with no closing bar. An empty voice ends at zero.
local s = measured()
local triplet = s:add_voice { id = "triplet" }
s:begin_tuplet("3/2")
local first = s:add_note { text = "d'8" }
local second = s:add_note { text = "e'8" }
s:add_note { text = "g'8" }
s:end_tuplet()
local bar = s:add_bar { type = "single" }
local clef = s:set_clef("bass")
local key = s:set_key("1")
local meter = s:set_meter("2/4")
local br = s:add_break {}
local final = s:add_note { text = "g2" }
local halves = s:add_voice { id = "halves" }
local rest = s:add_note { text = "r8" }
s:add_note { text = "<d' f'>8" }
local chord = s:add_note { text = "<e' g'>4" }
local short = s:add_voice { id = "short" }
s:add_note { text = "g'16" }
local empty = s:add_voice { id = "empty" }
T.check(s:finish(), "independent rhythms and lengths")
local columns = s.timeline
local times = { "0/1", "1/16", "1/12", "1/8", "1/6", "1/4", "1/2", "3/4" }
T.equal(#columns, #times, "one column per distinct time")
for i, time in ipairs(times) do
  local c = columns[i]
  T.equal(tostring(c.time), time, "ordered rational column " .. i)
  T.equal(#c.voices, 4, "all voices included")
  for j, voice in ipairs(s.voices) do
    T.equal(c.voices[j].voice, voice, "voice declaration order")
  end
end
T.equal(columns[1].voices[1].events[1], first, "reuse original event")
T.check(rawequal(columns[3].time, second.time), "reuse original timestamp")
T.equal(columns[2].voices[1].held, first, "sustained note")
T.equal(columns[3].voices[2].held, rest, "sustained rest")
T.equal(columns[4].voices[1].held, second, "sustained triplet note")
T.equal(columns[6].voices[2].events[1], chord, "chord shares exact quarter boundary")
T.equal(columns[6].voices[2].held, nil, "no carry at the endpoint")
T.equal(columns[1].voices[4].ending, true, "empty voice ends at zero")
T.equal(columns[2].voices[3].ending, true, "short voice ends between attacks")
T.equal(columns[3].voices[3].held, nil, "no carry past end")
T.equal(columns[3].voices[3].ending, nil, "end is emitted once")
T.equal(#columns[3].voices[3].events, 0, "no invented rests")
local at_quarter = columns[6].voices[1].events
T.equal(#at_quarter, 6, "all zero-duration events kept")
for j, event in ipairs { bar, clef, key, meter, br, final } do
  T.equal(at_quarter[j], event, "original order within column")
end
T.equal(columns[8].voices[1].ending, true, "longest voice ends without bar")
T.equal(columns[8].voices[1].held, nil, "no sustained note at score end")
T.check(triplet.length == fraction.new(3, 4) and halves.length == fraction.new(1, 2)
  and short.length == fraction.new(1, 16) and empty.length == fraction.new(0), "voice lengths unchanged")

-- Automatic measure boundaries are simultaneous but remain distinct bars.
local m = measured()
m:add_staff { meter = "1/4" }
for _, name in ipairs { "a", "b" } do
  m:add_voice { id = name }
  m:add_note { text = "g'4~" }
  m:add_note { text = "g'4" }
end
T.check(m:finish(), "two voices with ties and automatic bars")
local shared = m.timeline[2].voices
for _, cell in ipairs(shared) do
  T.check(cell.events[1].auto and cell.events[1].kind == "bar", "automatic bar preserved")
  T.equal(cell.events[2].tie_from, cell.voice.events[1], "tied onset preserved")
end
T.check(shared[1].events[1] ~= shared[2].events[1], "bars are not merged")

-- Metrical bars retain the previous error order, regardless of their times.
local bad = measured()
for _, v in ipairs { { "a", "g'2" }, { "b", "g'4" }, { "c", "r1" } } do
  bad:add_voice { id = v[1] }
  bad:add_note { id = v[1] .. "1", text = v[2] }
  bad:add_bar { id = v[1] .. "bar", type = "single", origin = v[1] }
end
T.check(not bad:finish(), "metrical bars cutting through a rest or note")
T.equal(#bad.errors, 3, "one error per actual cut")
for i, pair in ipairs { { "a", "c" }, { "b", "a" }, { "b", "c" } } do
  local owner, other = pair[1], pair[2]
  T.equal(bad.errors[i].origin, owner, "bar origin")
  T.equal(bad.errors[i].message, ("the bar '%sbar' cuts the note '%s1' of the voice '%s'"):format(owner, other, other),
    "ordered bar diagnostic")
end

local free = model.new()
free:add_note { text = "g'" }
T.check(free:finish() and free.timeline == nil, "chant has no timeline")
local solo = measured()
solo:add_note { text = "g'4" }
T.check(solo:finish() and #solo.timeline == 2 and solo:describe().timeline == nil, "solo report unchanged")
local none = measured()
T.check(none:finish() and #none.timeline == 0, "no voices, no timeline columns")

-- A small number of ordinary tuplet ratios can produce large denominators.
-- The lengths fit in Lua integers, but their cross products do not.
local function long_score(dots)
  local score = measured()
  for i = 1, 2 do
    score:add_voice { id = "voice" .. i }
    for _ = 1, 67 do score:add_note { text = "d'1" } end
    for _, n in ipairs { 16, 13, 11, 9, 7, 5 } do
      score:begin_tuplet(n .. "/1")
      score:add_note { text = "e'64" .. string.rep(".", dots) }
      score:add_note { text = "f'8" }
      score:end_tuplet()
    end
    score:add_note { id = "last" .. i, text = i == 1 and "a'1" or "a'2" }
  end
  T.check(score:finish(), "large rational times accepted")
  return score
end
local large = long_score(3)
T.equal(tostring(large.timeline[81].time), "24947045131/369008640", "shorter voice ends first")
T.equal(tostring(large.timeline[82].time), "25131549451/369008640", "longer voice ends last")
T.equal(large.timeline[81].voices[1].held, large.ids.last1, "long last note still sounding")
T.equal(large.timeline[81].voices[2].ending, true, "short last note has ended")
T.equal(large.timeline[82].voices[2].held, nil, "short voice is silent")
local dotted = long_score(13)
T.equal(tostring(dotted.timeline[80].time), "25357346322811/377864847360", "large exact sum")
T.equal(tostring(dotted.timeline[81].time), "25546278746491/377864847360", "large sum and ordering")
T.equal(tostring(dotted.timeline[82].time), "25735211170171/377864847360", "large final sum")

-- Distinct denominators and times too close to order by floating point.
local d = 1 << 62
local x, y, z = fraction.new(d - 1, d), fraction.new(d, d + 1), fraction.new(3, 2)
T.check(x < y and not (y <= x), "exact comparison of close fractions")
T.check(x < z and x <= z and not (z < x), "distinct denominators with overflowing cross product")
T.check(fraction.new(-3, 2) < x and x <= x and not (x < x), "signed and equal comparisons")
T.equal(tostring(fraction.new(d - 1, d) - fraction.new(d - 3, d)), "1/2305843009213693952",
  "large denominators in subtraction")

-- A meter on the shorter part changes the following automatic measures
-- exactly as if the continuing part had declared it.
for _, owner in ipairs { "S", "A" } do
  local score = measured()
  for _, id in ipairs { "top", "low" } do score:add_staff { id = id, meter = "4/4" } end
  for _, id in ipairs { "S", "A", "T", "B" } do
    local staff = (id == "S" or id == "A") and "top" or "low"
    score:add_voice { id = id, staff = staff }
  end
  score:add_note { text = "c'1", voice = "S" }
  score:add_note { text = "a1", voice = "A" }
  score:set_meter("3/4", { voice = owner, id = "newmeter" })
  for i = 1, 6 do score:add_note { text = "d'4", voice = "S" } end
  T.check(score:finish(), "meter from " .. owner)
  T.equal(#score.warnings, 0, "change at the boundary")
  local at, declarations = {}, 0
  for _, column in ipairs(score.timeline) do
    for _, cell in ipairs(column.voices) do
      for _, event in ipairs(cell.events) do
        if event.auto then
          T.equal(cell.voice.id, "S", "automatic stroke belongs to the continuing part")
          at[#at+1] = tostring(column.time)
        elseif event.kind == "meter" then
          declarations = declarations + 1
          T.equal(cell.voice.id, owner, "original meter event belongs to its source voice")
        end
      end
    end
  end
  T.equal(table.concat(at, ","), "1/1,7/4", "first complete new measure has three quarters")
  T.equal(declarations, 1, "one meter declaration in the model")
end
