-- A voice with an organ: which bars the organ gets, where they are drawn, and which
-- formations are refused.
local T, font = ...
local model = require("utqueant.model")
local layout = require("utqueant.layout")
local organ = require("utqueant.organ")
local bars = require("utqueant.bars")
local zero = require("utqueant.fraction").new(0)

-- The bars of A29, in any mode
for type, wanted in pairs {
  finalis = "double", maior = "single", ["maior-dotted"] = "single", minor = "single", minima = "single",
  minimis = "single", virgula = "single", ["dominican(3)"] = "single", single = "single", double = "double",
  final = "final", ["repeat-start"] = "repeat-start", ["repeat-end"] = "repeat-end", ["repeat-both"] = "repeat-both",
} do T.equal(bars.for_organ(type), wanted, "the organ at a " .. type) end
T.equal(bars.for_organ("invisible"), nil, "nothing at an invisible bar")
assert(bars.new("organfinalis", { strokes = 1 }, "finalis"))
assert(bars.new("organminor", { strokes = 2 }, "minor"))
assert(bars.new("organempty", { strokes = 0 }, "maior"))
T.equal(bars.for_organ("organfinalis"), "double", "a new type follows its base, not its strokes")
T.equal(bars.for_organ("organminor"), "single", "a new type follows its base, not its strokes")
T.equal(bars.for_organ("organempty"), nil, "nothing at a new type without strokes")
for row, wanted in pairs {
  ["minima maior"] = "single", ["virgula finalis"] = "double", ["finalis maior"] = "double",
  ["maior repeat-start"] = "repeat-start", ["finalis repeat-start"] = "double repeat-start", ["finalis repeat-both"] = "repeat-both",
  ["minima final"] = "final", ["repeat-end maior"] = "repeat-end", ["repeat-end repeat-start"] = "repeat-end repeat-start",
  ["finalis repeat-end repeat-start"] = "repeat-end repeat-start", invisible = "", ["invisible minor"] = "single",
} do
  local list, names = {}, {}
  for type in row:gmatch("%S+") do list[#list + 1] = { type = type } end
  for i, item in ipairs(organ.counterparts(list)) do names[i] = item.type end
  T.equal(table.concat(names, " "), wanted, "the organ at " .. row)
end

-- text: notes and |bars, as in "g'4 |minima a'4"; |type:span[:id]
local function write(s, voice, text)
  for token in text:gmatch("%S+") do
    if token:sub(1, 1) == "|" then
      local type, span, id = token:match("^|([^:]+):?([^:]*):?(.*)$")
      s:add_bar { voice = voice, type = type, span = span ~= "" and span or nil, id = id ~= "" and id or nil }
    elseif token:sub(1, 6) == "meter:" then
      s:set_meter(token:sub(7), { voice = voice })
    elseif token:sub(1, 4) == "key:" then
      s:set_key(token:sub(5), { voice = voice })
    else
      s:add_note { voice = voice, text = (token:gsub("_", " ")) }
    end
  end
end
local function score(vocal, right, left, meter, mode)
  local s = model.new { mode = mode or "measured" }
  s:add_staff { id = "v", meter = meter }
  s:add_staff { id = "r", meter = meter, group = "organ" }
  s:add_staff { id = "l", meter = meter, group = "organ", clef = "bass" }
  for i, id in ipairs { "chant", "rh", "lh" } do s:add_voice { id = id, staff = ({ "v", "r", "l" })[i] } end
  write(s, "chant", vocal) write(s, "rh", right) write(s, "lh", left)
  return s
end
local function engrave(s, options)
  options = options or {}
  options.width, options.font = options.width or 80, font
  return layout.score(s, options)
end
local function events(voice)
  local out = {}
  for _, event in ipairs(voice.events) do
    if event.kind == "bar" then out[#out + 1] = event.type .. (event.span == "voice" and "" or ":" .. event.span) end
  end
  return table.concat(out, " ")
end
local two = "g4 f4"
for _, case in ipairs {
  { "g'4 |minima a'4", "b4 c'4", two, "single:group", "single:group", "a division" },
  { "g'4 |finalis a'4 |finalis", "b4 c'4", two, "double:group double:group", "double:group double:group", "at the end too" },
  { "g'4 |minima a'4", "b4 |invisible c'4", two, "invisible:group", "invisible:group", "no bar on the organ" },
  { "g'4 |minima a'4", "b4 |double c'4", two, "double:group", "double:group", "another bar on the organ" },
  { "g'4 |minima a'4", "b4 c'4", "g4 |double f4", "double:group", "double:group", "written in the left hand" },
  { "g'4 |minima a'4", "b4 |minima c'4", two, "minima", "single:staff", "a division on one staff" },
  { "g'4 |minima a'4", "b4 |minima c'4", "g4 |minima f4", "minima", "minima", "a division on both" },
  { "g'4 |minima a'4", "b4 |double:staff c'4", two, "double:staff", "single:staff", "a bar on one staff" },
  { "g'4 |maior:mensurstrich a'4", "b4 c'4", two, "", "", "a bar between the staves is on none" },
  { "g'4 a'4", "b4 |single c'4", two, "single:group", "single:group", "a bar of the organ alone" },
  { "g'4 |minima a'4 |finalis", "b2", two, "double:group", "double:group", "a note of the right hand sounds through the division" },
  { "g'4 |minima a'4 |finalis", "b4 c'4", "g2", "double:group", "double:group", "a note of the left hand sounds through the division" },
  { "g'4 a'4 |minima b'4 |finalis", "b4 c'4", "g4", "single:group", "", "after the end of the organ" },
  { "|repeat-start g'4 |repeat-both a'4 |repeat-end", "b4 c'4", two, "repeat-start:group repeat-both:group repeat-end:group",
    "repeat-start:group repeat-both:group repeat-end:group", "repeats" },
} do
  local s = score(case[1], case[2], case[3])
  T.check(s:finish(), "valid: " .. case[6])
  T.equal(events(s.voices[2]), case[4], "right hand, " .. case[6])
  T.equal(events(s.voices[3]), case[5], "left hand, " .. case[6])
  for _, voice in ipairs(s.voices) do
    for i, event in ipairs(voice.events) do T.equal(event.index, i, "the numbers of the events") end
  end
end
do -- the warning, once, and only for a division
  local s = score("g'4 |minima::d a'4", "b2", "g2")
  T.check(s:finish(), "a held note under a division is valid")
  T.equal(#s.warnings, 1, "one warning")
  T.check(s.warnings[1].message:find("the minima 'd' has no bar on the organ staves", 1, true), "it names the division")
  local across = score("g'4 |maior:group a'4", "b2", "g2")
  T.check(across:finish() and #across.warnings == 0, "no warning for a stroke through all the staves")
  local cut = score("g'4 |single::m a'4", "b2", "g4 f4")
  T.check(not cut:finish() and cut.errors[1].message:find("the bar 'm' cuts the note", 1, true), "a bar of a measure cannot cut a note")
end
do -- measures
  local s = score("g'1 |minima a'1 |finalis a'1", "b1 c'1 c'1", "g1 |double:staff f1 g1", "4/4")
  T.check(s:finish(), "measures with divisions")
  T.equal(#s.warnings, 0, "no warnings about them")
  T.equal(events(s.voices[2]), "single:staff double:group", "one bar for a division and a measure, right hand")
  T.equal(events(s.voices[3]), "double:staff double:group", "one bar for a division and a measure, left hand")
  s = score("g'1 a'1 g'1", "b1 |double:staff c'1 |double:group b1", "g1 f1 g1", "4/4")
  T.check(s:finish(), "a bar of its own at a measure")
  T.equal(events(s.voices[2]) .. "/" .. events(s.voices[3]), "double:staff double:group/single:staff double:group", "the bar of the measure stays on the other staff")
  s = score("g'2 |minima meter:3/4 a'2.", "b2 meter:3/4 c'2.", "g2 meter:3/4 f2.", "4/4")
  T.check(s:finish(), "a new meter at a division inside a measure")
  T.equal(#s.warnings, 3, "a warning for each change of meter inside its measure, and none for the division")
  for _, warning in ipairs(s.warnings) do T.check(warning.message:find("meter change", 1, true), warning.message) end
  T.equal(s.voices[2].events[2].kind .. " " .. s.voices[2].events[3].kind, "bar meter", "the bar comes before the change")
  s = score("g'1 a'1", "b1 c'1", "g1 f1", "4/4")
  T.check(s:finish(), "measures")
  T.equal(events(s.voices[1]) .. "/" .. events(s.voices[2]) .. "/" .. events(s.voices[3]), "single/single:group/single:group", "the bars of the measures")
  local d = s:describe()
  T.equal(d.staves[2].group, "organ", "the group in the report")
  T.equal(d.staves[1].group, nil, "a staff without a group")
  -- one repeat without an end is one warning, not three
  s = score("|repeat-start g'1", "b1", "g1")
  T.check(s:finish(), "an open repeat")
  T.equal(#s.warnings, 1, "one warning for the three staves")
  d = s:describe()
  T.equal(d.voices[2].events[1].source, s.voices[1].events[1].id, "the bar it comes from, in the report")
end
do -- accidentals: a bar of the organ ends their validity, and no bar does not
  local function signs(vocal)
    local s, n = score(vocal, "cis'4 cis'4", two), 0
    T.check(s:finish(), "accidentals")
    for _, op in ipairs(assert(engrave(s))[1].ops) do if op.role == "accidental" and op.staff == "r" then n = n + 1 end end
    return n
  end
  T.equal(signs("g'4 a'4"), 1, "one sharp in a measure")
  T.equal(signs("g'4 |minima a'4"), 2, "the sharp again after the bar of a division")
end

-- The strokes: { staff, top, bottom } from the ops of one system
local function strokes(system, role)
  local out = {}
  for _, op in ipairs(system.ops) do if op.role == (role or "bar") and op.op == "rule" then out[#out + 1] = op end end
  table.sort(out, function(a, b) if math.abs(a.x1 - b.x1) > 1e-6 then return a.x1 < b.x1 end return a.y2 > b.y2 end)
  return out
end
local function middles(system)
  local y = {}
  for _, op in ipairs(system.ops) do
    if op.role == "staff" then y[op.staff] = y[op.staff] and { math.max(y[op.staff][1], op.y2), math.min(y[op.staff][2], op.y1) } or { op.y2, op.y1 } end
  end
  for id, ends in pairs(y) do y[id] = (ends[1] + ends[2]) / 2 end
  return y
end
for _, case in ipairs {
  { "g'4 |minima a'4", "b4 c'4", { { "v", 2.8, "v", 1.2 }, { "r", 2, "l", -2 } }, "a division" },
  { "g'4 |maior:group a'4", "b4 c'4", { { "v", 2, "l", -2 } }, "a stroke through all staves takes the place of the automatic one" },
  { "g'4 |minima a'4", "b4 |minor c'4", { { "v", 2.8, "v", 1.2 }, { "r", 1.5, "r", -1.5 }, { "l", 2, "l", -2 } }, "two bars on the organ" },
  { "g'4 a'4", "b4 |single:mensurstrich c'4", { { "r", -2, "l", 2 } }, "between the staves of the organ" },
  { "g'4 |single:mensurstrich a'4", "b4 c'4", { { "v", -2, "r", 2 }, { "r", -2, "l", 2 } }, "between all the staves" },
} do
  local s = score(case[1], case[2], two)
  T.check(s:finish(), "valid: " .. case[4])
  local system = assert(engrave(s))[1]
  local y, found = middles(system), strokes(system)
  T.equal(#found, #case[3], case[4] .. ": strokes")
  for i, want in ipairs(case[3]) do
    if found[i] then
      T.near(found[i].y2, y[want[1]] + want[2], 1e-6, case[4] .. ": top")
      T.near(found[i].y1, y[want[3]] + want[4], 1e-6, case[4] .. ": bottom")
    end
  end
end
do -- the bars written in both hands are one, and a second bar stands under its own
  local s = score("g'4 |final", "b4 |final", "g4 |final")
  T.check(s:finish(), "three final bars")
  T.equal(#strokes(assert(engrave(s))[1]), 4, "two strokes for the voice and two for the organ")
  s = score("g'4 |minima |repeat-start a'4 |repeat-end", "b4 c'4", two)
  T.check(s:finish(), "two bars of the voice in a row")
  local by_type = {}
  for _, op in ipairs(assert(engrave(s))[1].ops) do
    if op.role == "repeat-dot" and op.variant == "start" then
      by_type[op.staff] = by_type[op.staff] or op.x
      T.near(op.x, by_type.v, 1e-6, "the repeat stands at one place on " .. op.staff)
    end
  end
  T.check(by_type.r and by_type.l, "dots on every staff")
end

do -- the left hand's own bar, under the second bar of the voice
  local s = score("g'4 |finalis |repeat-start a'4 |repeat-end", "b4 c'4", "g4 |repeat-start g4")
  T.check(s:finish(), "a bar written in the left hand")
  T.equal(#strokes(assert(engrave(s))[1]), 2 + 2 * 2 + 2 * 2, "the repeat of the organ is drawn once")
  s = score("g'4 a'4", "b4 c'4", "g4 |minima |double g4")
  T.check(s:finish(), "two bars written in the left hand")
  T.equal(#strokes(assert(engrave(s))[1]), 3, "a minima and one double bar")
  s = score("g'4 |minor |maior a'4", "b4 c'4", two)
  T.check(s:finish(), "two divisions of the voice")
  T.equal(s.voices[2].events[2].beside, s.voices[1].events[3], "the bar of the organ stands under the one it comes from")
  s = score("g'2 a'2", "b2 |invisible:staff c'2", "g2 |maior:group f2", "2/4")
  T.check(s:finish(), "a long bar of one hand at a measure")
  T.equal(#strokes(assert(engrave(s))[1]), 2, "it takes the place of the automatic one of the other hand")
  -- a line that ends between a division and a repeat
  for _, case in ipairs { { "minima", 2 }, { "minima:group", 1 }, { "finalis", 4 } } do
    s = score(("g'4 a'4 |%s |repeat-start a'4 a'4 |repeat-end"):format(case[1]), "g4 a4 b4 c4", "g4 a4 b4 c4")
    T.check(s:finish(), "a division before a repeat")
    local systems = assert(engrave(s, { width = 18 }))
    T.equal(#systems, 2, "two lines")
    local all = strokes(systems[1])
    T.equal(#all, case[2], case[1] .. ": strokes at the end of the line")
    T.near(all[#all].x2, systems[1].width, 1e-6, case[1] .. ": the staves end at the bar")
    T.near(all[1].x1, all[math.ceil(#all / 2)].x1, 1e-6, case[1] .. ": the bars of the end stand together")
  end
end
for _, hides in ipairs { false, true } do -- mensurstrich-hides-bars
  for _, type in ipairs { "single", "double" } do
    local s = score(("g'2 |%s:mensurstrich a'2"):format(type), "b2 c'2", "g2 f2", "2/4")
    T.check(s:finish(), "a mensurstrich at a measure")
    local system = assert(engrave(s, { mensurstrich_hides_bars = hides }))[1]
    local y, on, between = middles(system), 0, 0
    for _, op in ipairs(strokes(system)) do
      local inside = false
      for _, id in ipairs { "v", "r", "l" } do inside = inside or op.y1 < y[id] + 1.9 and op.y2 > y[id] - 1.9 end
      if inside then on = on + 1 else between = between + 1 end
    end
    T.equal(on, hides and 0 or 2, ("%s, hidden: %s: strokes on the staves"):format(type, hides))
    T.equal(between, type == "single" and 2 or 4, ("%s, hidden: %s: strokes between them"):format(type, hides))
  end
end
-- Different bars that would be printed one over the other
for _, case in ipairs {
  { "g'4 a'4", "b4 |double::x c'4", "g4 |single::y f4", "the double 'x' of the voice 'rh' and the single 'y' of the voice 'lh' are different bars at one place" },
  { "g'4 a'4", "b4 |repeat-end::w |repeat-start::x c'4", "g4 |repeat-end::y f4", "the repeat-start 'x' of the voice 'rh' and the repeat-end 'y'" },
  { "g'4 a'4", "b4 |invisible::x c'4", "g4 |double::y f4", "the invisible 'x' of the voice 'rh' and the double 'y'" },
  { "g'4 a'4", "b4 |minima::x c'4", "g4 |double::y f4", "write the bar of the organ in one of its voices only" },
  { "g'4 |maior:group:x a'4", "b4 |double::y c'4", two, "or the bar of the voice without span=group" },
  { "g'4 |maior:group a'4", "b4 |single c'4", two },
  { "g'4 a'4", "b4 |double c'4", "g4 |double f4" },
  { "g'4 a'4", "b4 |minima c'4", "g4 |maior f4" },
} do
  local s = score(case[1], case[2], case[3])
  local ok = s:finish()
  if case[4] then
    T.check(not ok and #s.errors == 1 and s.errors[1].message:find(case[4], 1, true),
      ("refused with '%s', not '%s'"):format(case[4], s.errors[1] and s.errors[1].message or "nothing"))
  else
    T.check(ok and engrave(s), "allowed: " .. case[2] .. " / " .. case[3])
  end
end

-- Random scores, with bars written on every staff: those of one place stand together,
-- no stroke is over another one, and the organ has each long bar once.
do
  local seed = 4202
  local function random(n) seed = (seed * 16807) % 2147483647 return seed % n + 1 end
  local types = { "virgula", "minimis", "minima", "minor", "maior", "finalis", "single", "double", "repeat-start", "repeat-end", "invisible" }
  local spans = { "", "", "", "", "", ":group", ":staff", ":mensurstrich" }
  local count = { double = 2, finalis = 2, virgula = 0, final = 2, ["repeat-start"] = 2, ["repeat-end"] = 2, invisible = 0 }
  local function row(durations, pool, one_in)
    local out = {}
    for i, duration in ipairs(durations) do
      out[#out + 1] = pool[random(#pool)] .. duration
      if one_in[i] then
        for _ = 1, random(4) == 1 and 2 or 1 do out[#out + 1] = "|" .. types[random(#types)] .. spans[random(#spans)] end
        if random(5) == 1 then out[#out + 1] = "key:" .. random(5) - 3 end
      end
    end
    return table.concat(out, " ")
  end
  -- The bars of the measures of a voice stand where each one is full. Only a bar of measured
  -- music starts a new one before that, and no division does. Where the voice has a bar, it
  -- says this for the organ too, also under a bar that is written there.
  local inside, between = 0, 0
  local function measured(voice, time) -- does a bar of measured music stand there?
    local any, found = false, false
    for _, event in ipairs(voice.events) do
      if event.kind == "bar" and event.time == time and bars.is_visible(event.type) and not (event.auto and not event.source) then
        any, found = true, found or bars.is_metrical((event.source or event).type)
      end
    end
    if any then return found end
  end
  local function check_measures(voice, vocal, label)
    local full = voice.staff.meter and voice.staff.meter.duration
    local at, before, automatic, place = zero, false, false, nil
    for _, event in ipairs(full and voice.events or {}) do
      if event.kind == "bar" and not bars.is_visible(event.type) then
        -- one of the organ takes the place of that of the voice in the count, too
        if voice ~= vocal and at < full and measured(vocal, event.time) then at, place = zero, event.time end
      elseif event.kind == "bar" then
        before = true
        if event.auto and not event.source then automatic = true
        elseif place ~= event.time then
          place = event.time
          local counts = measured(vocal, place)
          if counts == nil then counts = measured(voice, place) end
          if counts then at = zero elseif at < full and at > zero then inside = inside + 1 end
        end
      elseif event.kind == "note" then
        -- a bar of the voice between the staves counts for the organ, which has none there
        if voice ~= vocal and place ~= event.time and at < full and at > zero and measured(vocal, event.time) then at, between = zero, between + 1 end
        if at >= full then
          T.check(before, "a bar at the end of the measure at " .. tostring(event.time) .. " in " .. voice.id .. ": " .. label)
          at = zero
        else
          T.check(not automatic, "no bar inside the measure at " .. tostring(event.time) .. " in " .. voice.id .. ": " .. label)
        end
        at, before, automatic = at + event.duration, false, false
      end
    end
  end
  local engraved = 0
  for _ = 1, 1000 do
    local rhythm, places = {}, { {}, {}, {} }
    for i = 1, 2 + random(8) do
      rhythm[i] = ({ 4, 4, 2 })[random(3)]
      places[1][i], places[2][i], places[3][i] = random(2) == 1, random(5) == 1, random(5) == 1
    end
    local texts = { row(rhythm, { "g'", "a'", "cis''" }, places[1]), row(rhythm, { "<b_d'_g'>", "<cis'_e'>", "g'" }, places[2]),
      row(rhythm, { "g", "<g,_g>", "<bes,_c>" }, places[3]) }
    local label = table.concat(texts, " / ")
    local s = score(texts[1], texts[2], texts[3], ({ "2/4", "4/4" })[random(4)])
    if s:finish() then
      for _, voice in ipairs(s.voices) do check_measures(voice, s.voices[1], label) end
      local systems, problem = engrave(s, { width = 30 + random(60), mensurstrich_hides_bars = random(2) == 1 })
      if T.check(systems, label .. ": " .. (problem and problem.message or "")) then
        engraved = engraved + 1
        local drawn, seen, cut = {}, {}, {} -- by the time of the bar, the strokes between the staves of the organ
        for index, system in ipairs(systems) do
          local y, all, ends, at = middles(system), strokes(system), {}, {}
          for i, a in ipairs(all) do
            for j = i + 1, #all do
              local b = all[j]
              -- the short strokes above a staff may meet a mensurstrich, as on four staves
              local short = { minima = true, minimis = true }
              T.check(short[s.ids[a.id].type] or short[s.ids[b.id].type] or math.min(a.x2, b.x2) - math.max(a.x1, b.x1) < 1e-6 or math.min(a.y2, b.y2) - math.max(a.y1, b.y1) < 1e-6,
                "one stroke over another at " .. tostring(s.ids[a.id].time) .. " " .. a.id .. " " .. b.id .. ": " .. label)
            end
            local bar = s.ids[a.id]
            local time = tostring(bar.time)
            cut[time] = cut[time] or seen[time] and seen[time] ~= index -- the ends of two lines
            seen[time] = index
            ends[bar] = ends[bar] and { math.min(ends[bar][1], a.x1), math.max(ends[bar][2], a.x2) } or { a.x1, a.x2 }
            local middle = (y.r + y.l) / 2
            if bar.voice.id ~= "chant" and bar.span == "group" and a.y1 < middle and a.y2 > middle then
              drawn[time] = (drawn[time] or 0) + 1
            end
          end
          for bar, x in pairs(ends) do
            if bar.type == "repeat-start" and x[2] - x[1] < 0.3 then goto continue end -- it only closes the line
            local place = tostring(bar.time) .. " " .. bar.slot
            at[place] = at[place] or x[1] + x[2]
            T.near(x[1] + x[2], at[place], 1e-6, "the bars of one place stand together: " .. label)
            ::continue::
          end
        end
        -- both hands have the same long bars, or only one hand has any; under one of the
        -- voice there is none
        local under = {} -- the times of these; at the end of a line, the organ may close alone
        local function long(voice)
          local wanted = {}
          for _, event in ipairs(voice.events) do
            local above = event.kind == "bar" and event.beside
            if above and above.span == "group" then under[tostring(event.time)] = true end
            if event.kind == "bar" and event.span == "group" and not (above and above.span == "group" and above.type ~= "virgula" and above.type ~= "invisible") then
              local time = tostring(event.time)
              wanted[time] = (wanted[time] or 0) + (count[event.type] or 1)
            end
          end
          return wanted
        end
        local wanted = long(s.voices[2])
        for time, n in pairs(long(s.voices[3])) do wanted[time] = math.max(wanted[time] or 0, n) end
        for time, n in pairs(wanted) do T.check(cut[time] or (drawn[time] or 0) == n, "long strokes of the organ at " .. time .. ": " .. label) end
        for time in pairs(drawn) do T.check(wanted[time] or under[time], "a long stroke at " .. time .. " that no bar gives: " .. label) end
      end
    else
      T.check(s.errors[1].message:find("are different bars at one place", 1, true), label .. ": " .. s.errors[1].message)
    end
  end
  T.check(inside > 100, "divisions inside a measure: " .. inside)
  T.check(between > 20, "bars between the staves inside a measure: " .. between)
  T.check(engraved > 500, "most random scores are engraved: " .. engraved)
end

-- What joins the staves
for _, sign in ipairs { "auto", "brace", "bracket", "none" } do
  local s = score("g'4 a'4", "b4 c'4", two)
  T.check(s:finish(), "valid")
  local system = assert(engrave(s, { system_sign = sign }))[1]
  local y, drawn = middles(system), {}
  for _, op in ipairs(system.ops) do if op.role == "system-sign" then drawn[#drawn + 1] = op end end
  T.equal(#drawn, ({ auto = 1, brace = 1, bracket = 3, none = 0 })[sign], "system-sign=" .. sign)
  for _, op in ipairs(drawn) do
    T.check((op.top or op.y2) <= y.r + 2 + 1.5 and (op.bottom or op.y1) >= y.l - 2 - 1.5, sign .. " joins only the staves of the organ")
  end
  local line = strokes(system, "system-line")
  T.equal(#line, 1, "one line")
  T.near(line[1].y2, y.v + 2, 0.1, "it begins at the voice")
  T.near(line[1].y1, y.l - 2, 0.1, "it ends at the left hand")
end

-- Lyrics are not repeated under the organ
for _, value in ipairs { "auto", "true", "false" } do
  local s = score("g'4 a'4", "b4 c'4", two)
  s:add_syllable { note = s.voices[1].events[1].id, text = T.text(1) }
  T.check(s:finish(), "valid")
  local n = 0
  for _, op in ipairs(assert(engrave(s, { repeat_lyrics = value }))[1].ops) do if op.role == "syllable" then n = n + 1 end end
  T.equal(n, 1, "repeat-lyrics=" .. value .. " with an organ")
end

do -- a text of the organ's own gives no warning, and does not stop anything
  local s, warned = score("g'4 a'4", "b4 c'4", two), 0
  s:add_syllable { note = s.voices[1].events[1].id, text = T.text(1) }
  s:add_syllable { note = s.voices[2].events[1].id, text = T.text(1) }
  T.check(s:finish(), "valid")
  assert(engrave(s, { repeat_lyrics = "true", warn = function() warned = warned + 1 end }))
  T.equal(warned, 0, "no warning about lyrics of the organ")
end

-- The formations that are refused. staves: v, a voice; o, an organ; voices: per staff
local function refused(staves, voices, message, mode)
  local s = model.new { mode = mode or "measured" }
  for i = 1, #staves do s:add_staff { id = "s" .. i, group = staves:sub(i, i) == "o" and "organ" or nil } end
  for i = 1, #staves do
    for _ = 1, tonumber(voices:sub(i, i)) do
      local v = s:add_voice { staff = "s" .. i }
      s:add_note { voice = v.id, text = mode == "free" and "g'" or "g'4" }
    end
  end
  T.check(s:finish(), staves .. " " .. voices .. " is read and checked")
  local result, problem = engrave(s)
  T.check(not result and problem.message:find(message, 1, true), ("%s %s refused with '%s', not '%s'"):format(staves, voices, message, problem and problem.message or "nothing"))
end
refused("vvv", "111", "give group=organ to the other two")
refused("vo", "11", "an organ has two staves with group=organ, and this score has 1")
refused("vooo", "1111", "an organ has two staves with group=organ, and this score has 3")
refused("o", "1", "an organ has two staves with group=organ, and this score has 1")
refused("oo", "11", "an organ needs one staff for the voice")
refused("oo", "22", "an organ needs one staff for the voice")
refused("vvoo", "1111", "an organ needs one staff for the voice")
refused("oov", "111", "must be declared before the two staves")
refused("ovo", "111", "must be declared before the two staves")
refused("voo", "121", "two voices on one staff of the organ are engraved only with mode=measured at present; the staff 's2'", "free")
refused("voo", "112", "two voices on one staff of the organ are engraved only with mode=measured at present; the staff 's3'", "free")
refused("voo", "131", "a staff of the organ has one voice or two, and 's2' has more")
refused("voo", "123", "a staff of the organ has one voice or two, and 's3' has more")
refused("voo", "211", "the staff of the voice above an organ needs exactly one voice")
refused("voo", "110", "the staff 's3' has no voice")
do
  local s = model.new { mode = "measured" }
  s:add_staff { group = "piano" }
  T.check(s.errors[1].message:find("unknown group 'piano'", 1, true), "an unknown group")
end
