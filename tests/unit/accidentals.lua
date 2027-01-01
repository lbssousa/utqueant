-- Accidentals of single notes and ledger lines, accidentals an octave apart in a chord,
-- ties of single notes across a change of clef, and divisions inside a measure (the
-- corrections between parts 2 and 3 of phase 4b). font has the metadata of the tests of
-- measured notes.
local T, font = ...
local chord = require("utqueant.chord")
local layout = require("utqueant.layout")
local model = require("utqueant.model")
local ways = dofile(T.root .. "/tests/columns.lua")

local extension = font.defaults.legerLineExtension
local function ops(system, role, test)
  local out = {}
  for _, op in ipairs(system.ops) do
    if op.role == role and (not test or test(op)) then out[#out + 1] = op end
  end
  return out
end
local function ink(op)
  local box, size = font:box(op.name), op.scale or 1
  return op.x + box.left * size, op.x + box.right * size, op.y + box.bottom * size, op.y + box.top * size
end
-- The ledger lines at the height of a sign: closer than 0.1 above or below
local function beside(system, sign, origin)
  local _, _, bottom, top = ink(sign)
  return ops(system, "leger", function(op)
    local y = (op.y1 + op.y2) / 2
    return y < top + 0.1 - 1e-6 and y > bottom - 0.1 + 1e-6 and (not origin or math.abs(y - origin) < 20)
  end)
end

-- 1. A note alone. It keeps 0.2 from its head, or from its parenthesis, and 0.1 from its
-- ledger lines, whichever needs more.
local function alone(mode, note, options, settings)
  local s = model.new { mode = mode }
  local item = { text = note }
  for k, v in pairs(options or {}) do item[k] = v end
  s:add_note(item)
  T.check(s:finish(), "a note")
  local set = { width = 60, font = font }
  for k, v in pairs(settings or {}) do set[k] = v end
  return assert(layout.score(s, set))[1]
end
local touched, free = 0, 0
for _, mode in ipairs { "free", "measured" } do
  for step = 21, 48 do -- from three octaves below c' to three above
    for _, alter in ipairs { "is", "es", "isis", "eses" } do
      local octave = step // 7 - 3
      local note = ("cdefgab"):sub(step % 7 + 1, step % 7 + 1) .. alter .. (octave > 0 and ("'"):rep(octave) or (","):rep(-octave))
      local small = { ["function"] = "additional", part = "tenor" }
      for _, case in ipairs { {}, { small }, { small, { additional_size = "small" } } } do
        local system = alone(mode, note .. (mode == "measured" and "4" or ""), case[1], case[2])
        local sign, head = ops(system, "accidental")[1], ops(system, "note")[1]
        local left = ink(head)
        for _, op in ipairs(ops(system, "parenthesis")) do left = math.min(left, (ink(op))) end
        local _, right = ink(sign)
        local wanted = left - 0.2
        local lines = beside(system, sign)
        for _, line in ipairs(lines) do wanted = math.min(wanted, line.x1 - 0.1) end
        T.near(right, wanted, 1e-6, ("%s %s: the place of its accidental"):format(mode, note))
        if #lines > 0 then touched = touched + 1 else free = free + 1 end
      end
    end
  end
end
T.check(touched > 100 and free > 100, "notes with and without ledger lines beside their accidental")
do -- a quilisma, and a sign that is near a ledger line of its note without touching it
  local system = alone("free", "bes", { shape = "quilisma" })
  local _, right = ink(ops(system, "accidental")[1])
  T.near(right, ops(system, "leger")[1].x1 - 0.1, 1e-6, "a quilisma below the staff")
end
do -- a sign that comes back on a new line, and the one of a custos
  for _, mode in ipairs { "free", "measured" } do
    for _, note in ipairs { "ces'", "ais", "bes''", "cis'''", "fis'" } do
      local s, length = model.new { mode = mode }, mode == "measured" and "4" or ""
      s:add_note { text = "g'" .. length }
      if mode == "measured" then s:add_note { text = note .. "4~" } end
      s:add_break {}
      s:add_note { text = note .. length }
      s:add_note { text = "g'" .. length }
      T.check(s:finish(), "a break")
      local systems = assert(layout.score(s, { width = 60, font = font, custos = true }))
      local label = mode .. " " .. note .. ": "
      local again = ops(systems[2], "accidental")[1]
      local lines, _, right = beside(systems[2], again), ink(again)
      local wanted = (ink(ops(systems[2], "note")[1])) - 0.2
      for _, line in ipairs(lines) do wanted = math.min(wanted, line.x1 - 0.1) end
      T.near(right, wanted, 1e-6, label .. "the sign at the start of a line")
      T.equal(#lines > 0, note ~= "fis'", label .. "ledger lines beside it")
      local sign, shape = ops(systems[1], "custos-accidental")[1], ops(systems[1], "custos")[1]
      _, right = ink(sign)
      wanted = shape.x - 0.2
      for _, line in ipairs(beside(systems[1], sign)) do
        if line.x1 > right - 1 then wanted = math.min(wanted, line.x1 - 0.1) end
      end
      T.near(right, wanted, 1e-6, label .. "the sign of a custos")
      -- the custos and its sign have their room
      local last = ops(systems[1], "note")
      local left = ink(sign)
      local _, edge = ink(last[#last])
      T.check(left > edge + 0.9, label .. "the custos is apart from the last note")
    end
  end
end

do -- the slur of a group that a line break cuts keeps its white around the sign of the custos
  local function at(e, t)
    local a, b, c, d = (1 - t) ^ 3, 3 * (1 - t) ^ 2 * t, 3 * (1 - t) * t ^ 2, t ^ 3
    return a * e[1] + b * e[3] + c * e[5] + d * e[7], a * e[2] + b * e[4] + c * e[6] + d * e[8]
  end
  local least, seen = math.huge, 0
  for _, first in ipairs { "b'", "g'", "a''", "d''", "g''", "c'" } do
    for _, note in ipairs { "geses", "beses", "ces'", "disis'", "aes''", "beses''", "feses'''" } do
      for _, side in ipairs { "above", "below" } do
        local s = model.new { mode = "free" }
        for _, text in ipairs { first, "g'" } do s:add_note { text = text, neume = "g" } end
        s:add_break {}
        for _, text in ipairs { note, "g'" } do s:add_note { text = text, neume = "g" } end
        T.check(s:finish(), "a group over a break")
        local system = assert(layout.score(s, { width = 25, font = font, custos = true, melisma_slur = side }))[1]
        local sign = ops(system, "custos-accidental")[1]
        for _, op in ipairs(system.ops) do
          if op.op == "curve" then
            local dir = op.below and -1 or 1
            for _, step in ipairs(font:outline(sign.name, dir)) do
              for i = 0, 400 do
                local x, y = at(op.inner, i / 400)
                if x > sign.x + step.x1 and x < sign.x + step.x2 then
                  seen, least = seen + 1, math.min(least, dir * (y - sign.y) - step.top)
                end
              end
            end
          end
        end
      end
    end
  end
  -- With the sign at a wrong place, 0.3 further to the right, this is 0.21.
  T.check(seen > 300 and least > 0.215, ("the slur is %.2f from the sign of a custos"):format(least))
end

-- Two voices on one staff: every accidental keeps clear of the ledger lines of both, and of
-- the accidental of the other.
do
  local seed = 77
  local function random(n) seed = (seed * 16807) % 2147483647 return seed % n + 1 end
  local function name(step) return ("cdefgab"):sub(step % 7 + 1, step % 7 + 1), ("'"):rep(step // 7) end
  local seen, seconds, pairs_seen = 0, 0, 0
  for trial = 1, 600 do
    local s = model.new { mode = "measured" }
    s:add_staff { id = "top" }
    s:add_staff { id = "low", clef = "bass" }
    for i, v in ipairs { "S", "A", "T", "B" } do s:add_voice { id = v, staff = i < 3 and "top" or "low" } end
    local list = {}
    for _ = 1, 4 do
      -- c' is 7: high or low on the staff of the treble clef
      local low = random(2) == 1 and random(6) or random(6) + 17
      local high = low + ({ 0, 1, 1, 2, 3, 4, 5, 9, -1 })[random(9)]
      local text = {}
      for i, step in ipairs { high, low } do
        local letter, octave = name(math.max(step, 0))
        text[i] = letter .. ({ "is", "es", "isis", "eses", "" })[random(5)] .. octave .. ({ "4", "4", "8", "4." })[random(4)]
      end
      list[#list + 1] = table.concat(text, " ")
      for i, v in ipairs { "S", "A" } do
        -- the same length in both, so that the next notes begin together
        local note = text[i]:gsub("[%d.]+$", "") .. text[1]:match("[%d.]+$")
        s:add_note { voice = v, text = note }
      end
    end
    s:add_note { voice = "T", text = "c'1" }
    s:add_note { voice = "B", text = "c1" }
    local label = table.concat(list, ", ") .. ": "
    if T.check(s:finish(), label .. "valid music") then
      local seconds_side = trial % 2 == 0 and "lower-left" or "upper-left"
      local system = assert(layout.score(s, { width = 90, font = font, voice_seconds = seconds_side }))[1]
      if seconds_side == "upper-left" then seconds = seconds + 1 end
      local signs = ops(system, "accidental", function(op) return op.staff == "top" end)
      for i, sign in ipairs(signs) do
        local x1, x2, y1, y2 = ink(sign)
        for k = 1, i - 1 do
          local u1, u2, v1, v2 = ink(signs[k])
          if y1 < v2 and v1 < y2 then
            pairs_seen = pairs_seen + 1
            T.check(x1 >= u2 + 0.2 - 1e-6 or u1 >= x2 + 0.2 - 1e-6, label .. ("%s, %s and %s apart"):format(seconds_side, sign.name, signs[k].name))
          end
        end
        for _, line in ipairs(beside(system, sign, 0)) do
          if line.staff == "top" then
            seen = seen + 1
            T.check(x2 <= line.x1 - 0.1 + 1e-6 or x1 >= line.x2 + 0.1 - 1e-6,
              label .. ("%s, an accidental at %.2f to %.2f and a ledger line from %.2f to %.2f"):format(seconds_side, x1, x2, line.x1, line.x2))
          end
        end
      end
    end
  end
  T.check(seen > 1000 and seconds > 100, "many signs beside ledger lines: " .. seen)
  T.check(pairs_seen > 1000, "many signs at the height of another: " .. pairs_seen)
end

-- 2. Signs an octave apart share a column, if that needs no more columns. All the ways to
-- place them are tried here, for up to six signs.
do
  local names = { "accidentalFlat", "accidentalNatural", "accidentalSharp" }
  local function signs_of(list)
    local out = {}
    for i, item in ipairs(list) do
      local box = font:box(item[2])
      out[i] = { step = item[1], name = item[2], top = item[1] / 2 + box.top, bottom = item[1] / 2 + box.bottom }
    end
    return out
  end
  local seed, partial, whole = 5, 0, 0
  local function random(n) seed = (seed * 16807) % 2147483647 return seed % n + 1 end
  for _ = 1, 1500 do
    local list, step = {}, 22 + random(6)
    for _ = 1, 1 + random(5) do
      list[#list + 1] = { step, names[random(3)] }
      step = step - ({ 1, 2, 2, 3, 4, 5, 7 })[random(7)]
    end
    local signs = signs_of(list)
    local columns = chord.stack(signs)
    local label = {}
    for i, item in ipairs(list) do label[i] = item[1] .. item[2]:sub(11) end
    label = table.concat(label, " ") .. ": "
    local count = 0
    for _, column in ipairs(columns) do
      count = count + #column
      for i, a in ipairs(column) do
        for k = 1, i - 1 do T.check(not ways.meet(a, column[k]), label .. "no two signs of a column meet") end
      end
    end
    T.equal(count, #signs, label .. "every sign once")
    T.equal(#columns, ways.least(signs), label .. "no extra column")
    local possible = ways.best(signs, #columns)
    T.equal(ways.shared(columns), possible, label .. "octaves in one column")
    if possible > 0 then whole = whole + 1 end
    if possible < ways.best(signs, #columns + 1) then partial = partial + 1 end
    -- without an octave, the order of before: the highest sign is next to the heads
    local first = columns[1][1]
    for _, sign in ipairs(columns[1]) do if sign.top > first.top then first = sign end end
    T.equal(first, signs[1], label .. "the highest sign is in the first column")
  end
  T.check(whole > 200 and partial > 20, ("octaves that share, and some that would need a column more: %d, %d"):format(whole, partial))

  -- in the score: which signs share their right edge
  local function columns_of(notes)
    local system = alone("measured", notes .. "2")
    local edges, out = {}, {}
    for _, sign in ipairs(ops(system, "accidental")) do
      local _, right = ink(sign)
      local key = ("%.3f"):format(right)
      if not edges[key] then edges[key] = { x = right } out[#out + 1] = edges[key] end
      table.insert(edges[key], sign.pitch)
    end
    table.sort(out, function(a, b) return a.x > b.x end)
    for i, column in ipairs(out) do table.sort(column) out[i] = table.concat(column, "+") end
    return table.concat(out, " ")
  end
  for notes, wanted in pairs {
    ["<cis' cis''>"] = "1+2", -- as before
    ["<bes ees' ges' bes'>"] = "1+4 3 2",
    ["<des' ges' ees'' ges''>"] = "2+4 1+3", -- and not 1+4 2+3
    ["<des' aes' bes' aes''>"] = "2+4 1+3",
    ["<des' ges' ees'' gis''>"] = "2+4 1+3", -- also with different signs
  } do T.equal(columns_of(notes), wanted, "columns of " .. notes) end
end

-- 3. The automatic tie of a note alone across a change of clef has a low arch.
local function depth(op)
  local a, b = op.outer[2], op.outer[8]
  return op.below and math.min(a, b) - op.bottom or op.top - math.max(a, b)
end
local function crosses(op, line) -- an edge of the curve and a ledger line
  for _, e in ipairs { op.outer, op.inner } do
    for i = 0, 200 do
      local t = i / 200
      local a, b, c, d = (1 - t) ^ 3, 3 * (1 - t) ^ 2 * t, 3 * (1 - t) * t ^ 2, t ^ 3
      local x, y = a * e[1] + b * e[3] + c * e[5] + d * e[7], a * e[2] + b * e[4] + c * e[6] + d * e[8]
      if x > line.x1 and x < line.x2 and y > line.y1 and y < line.y2 then return true end
    end
  end
  return false
end
-- One bend, and not an S: along the curve it always turns to the same side.
local function one_bend(op)
  local o, side = op.outer, op.below and -1 or 1
  for i = 1, 2 do
    local x, y = 2 * i + 1, 2 * i + 2
    if side * ((o[x] - o[x - 2]) * (o[y + 2] - o[y]) - (o[y] - o[y - 2]) * (o[x + 2] - o[x])) > 1e-6 then return false end
  end
  return true
end
do
  local sides, turned = { [true] = 0, [false] = 0 }, 0
  for _, clefs in ipairs { { "treble", "bass" }, { "bass", "treble" }, { "treble", "alto" }, { "alto", "treble" }, { "bass", "alto" },
    { "alto", "bass" }, { "tenor", "treble" }, { "treble", "treble_8" }, { "treble_8", "bass" } } do
    for _, note in ipairs { "c", "f", "b", "c'", "d'", "e'", "g'", "b'", "e''", "a''" } do
      for _, length in ipairs { "16", "8", "2", "1" } do
        local function engrave(tie)
          local s, warnings = model.new { mode = "measured" }, 0
          s:add_staff { id = "s", clef = clefs[1] }
          s:add_note { id = "a", text = note .. length, tie = tie }
          s:set_clef(clefs[2])
          s:add_note { id = "b", text = note .. length }
          T.check(s:finish(), "a tie")
          local system = assert(layout.score(s, { width = 60, font = font, warn = function() warnings = warnings + 1 end }))[1]
          return ops(system, "tie")[1], warnings, ops(system, "note"), system
        end
        local label = ("%s%s from %s to %s: "):format(note, length, clefs[1], clefs[2])
        local op, warnings, heads, system = engrave(true)
        T.check(depth(op) <= 5, label .. "a low arch, not " .. depth(op))
        T.check(one_bend(op), label .. "one bend")
        T.equal(warnings, 0, label .. "no warning")
        T.equal(op.pitch, nil, label .. "no number of a note in a chord")
        local above, below = engrave("above"), engrave("below")
        sides[not op.below] = sides[not op.below] + 1
        T.check(depth(op) <= math.max(depth(above), depth(below)) + 1e-6, label .. "no deeper than both sides")
        local _, _, asked = engrave("above")
        for i = 1, 2 do T.near(heads[i].x, asked[i].x, 1e-9, label .. "the notes do not move") end
        for _, line in ipairs(ops(system, "leger")) do
          T.check(not crosses(op, line), label .. "clear of the ledger lines")
        end
        -- towards the second note, unless the arch is too deep there, as it may be from
        -- beyond the ledger lines of a note
        local up = heads[2].y > heads[1].y
        if (op.below or false) == up then
          turned = turned + 1
          local beyond = math.min(up and heads[1].y or -heads[1].y, up and heads[2].y or -heads[2].y) < -3
          T.check(beyond or depth(up and above or below) > 3, label .. "towards the second note")
        end
      end
    end
  end
  T.check(sides[true] > 20 and sides[false] > 20, "ties on both sides")
  T.check(turned > 0 and turned < 180, "less than half go to the other side: " .. turned)
end
do -- on a shared staff it stays on the side of its voice, never deeper than one asked for
  local lower = 0
  for _, clefs in ipairs { { "treble", "bass" }, { "bass", "treble" }, { "treble", "alto" }, { "alto", "treble" } } do
    for case = 1, 6 do
      local voice, notes = case % 2 == 1 and "S" or "A", ({ { "g'2", "b2" }, { "c'2", "a2" }, { "e''2", "c''2" } })[(case + 1) // 2]
      local function engrave(tie)
        local s = model.new { mode = "measured" }
        s:add_staff { id = "top", clef = clefs[1] }
        s:add_staff { id = "low", clef = "bass" }
        for i, v in ipairs { "S", "A", "T", "B" } do
          s:add_voice { id = v, staff = i < 3 and "top" or "low" }
          local text = ({ notes[1], notes[2], "e2", "c2" })[i]
          s:add_note { voice = v, text = text, tie = v == voice and tie or nil }
          if i < 3 then s:set_clef(clefs[2], { voice = v }) end
          s:add_note { voice = v, text = text }
        end
        T.check(s:finish(), "a shared staff")
        return ops(assert(layout.score(s, { width = 60, font = font }))[1], "tie")[1]
      end
      local label = ("voice %s (%s) from %s to %s: "):format(voice, table.concat(notes, " "), clefs[1], clefs[2])
      local op, asked = engrave(true), engrave(voice == "S" and "above" or "below")
      T.equal(op.below or false, voice == "A", label .. "the side of the voice")
      T.check(one_bend(op), label .. "one bend")
      T.check(depth(op) <= depth(asked) + 1e-6, label .. "no deeper than before")
      if depth(op) < depth(asked) - 0.5 then lower = lower + 1 end
    end
  end
  T.check(lower >= 3, "some of these arches are lower: " .. lower)
end

-- 4. A division inside a measure does not count: the measures go on from the bar before.
-- text: notes, |bars, meter:N/D and key:N
local function fill(s, voice, text)
  for token in text:gmatch("%S+") do
    local bar, meter, key = token:match("^|(.+)$"), token:match("^meter:(.+)$"), token:match("^key:(.+)$")
    if bar then
      local type, span = bar:match("^([^:]+):?(.*)$")
      s:add_bar { voice = voice, type = type, span = span ~= "" and span or nil }
    elseif meter then s:set_meter(meter, { voice = voice })
    elseif key then s:set_key(key, { voice = voice })
    else s:add_note { voice = voice, text = (token:gsub("_", " ")) } end
  end
end
local function one(text, meter, partial)
  local s = model.new { mode = "measured" }
  s:add_staff { id = "s", meter = meter }
  if partial then s:set_partial(partial) end
  fill(s, nil, text)
  T.check(s:finish(), "valid music: " .. text)
  return s
end
local function automatic(voice)
  local out = {}
  for _, event in ipairs(voice.events) do
    if event.kind == "bar" and event.auto and not event.source then out[#out + 1] = tostring(event.time) end
  end
  return table.concat(out, " ")
end
for _, type in ipairs { "virgula", "minimis", "minima", "minor", "maior", "maior-dotted", "finalis", "dominican(3)" } do
  local s = one("g'2 |" .. type .. " a'2 b'2 c''2 g'1", "4/4")
  T.equal(automatic(s.voices[1]), "1/1 2/1", type .. " inside a measure: the bars of the measures")
  T.equal(#s.warnings, 0, type .. ": no warning")
  s = one("g'2 a'2 |" .. type .. " b'2 c''2 g'1", "4/4")
  T.equal(automatic(s.voices[1]), "2/1", type .. " at the end of a measure takes the place of its bar")
  s = one("g'4 |" .. type .. " a'8 b'8 a'2 b'1", "4/4", "2")
  T.equal(automatic(s.voices[1]), "1/2", type .. " in a pickup")
end
for _, case in ipairs { -- bars of measured music go on as before, and warn; a change of meter too
  { "g'2 |single a'2 b'2 c''1 g'1", "3/2 5/2", 1, "falls mid-measure at 1/2 of 1/1" },
  { "g'2 |double a'2 b'2 c''1 g'1", "3/2 5/2", 1, "falls mid-measure" },
  { "g'2 |repeat-start a'2 b'2 |repeat-end c''1 g'1", "5/2", 1, "falls mid-measure" },
  { "g'2 |minima |single a'2 b'2 c''1 g'1", "3/2 5/2", 1, "falls mid-measure at 1/2 of 1/1" },
  { "g'2 |minima meter:3/4 a'2. g'2.", "5/4", 1, "meter change" },
  { "g'2 meter:3/4 |minima a'2. g'2.", "5/4", 1, "meter change" },
  { "g'2 a'2 |minima meter:3/4 a'2. g'2.", "7/4", 0 },
  { "g'2 |invisible a'2 b'1", "1/1", 0 },
} do
  local s = one(case[1], "4/4")
  T.equal(automatic(s.voices[1]), case[2], case[1] .. ": bars of the measures")
  T.equal(#s.warnings, case[3], case[1] .. ": warnings")
  if case[4] then T.check(s.warnings[1] and s.warnings[1].message:find(case[4], 1, true), case[1] .. ": the warning") end
end
do -- a note too long for the rest of the measure overflows it
  local s = one("g'2. |minima a'2 b'1", "4/4")
  T.check(s.warnings[1] and s.warnings[1].message:find("overflows the 1/1 measure at 3/4", 1, true), "an overflow after a division")
end
do -- without a meter there are no measures, and nothing has changed
  local s = one("g'4 |minima a'4")
  T.equal(automatic(s.voices[1]), "", "no bars without a meter")
  for _, event in ipairs(s.voices[1].events) do T.equal(event.inside, nil, "nothing inside a measure without a meter") end
end
-- beams: the beats go on after the division, which no beam crosses
local function beams(s, staff)
  local out = {}
  for _, op in ipairs(ops(assert(layout.score(s, { width = 200, font = font }))[1], "beam")) do
    if op.beam_level == 1 and (not staff or op.staff == staff) then out[#out + 1] = op.first .. "-" .. op.last end
  end
  table.sort(out)
  return table.concat(out, " ")
end
local function numbered(text) -- the notes n1, n2, ...
  local s, n = model.new { mode = "measured" }, 0
  s:add_staff { id = "s", meter = "3/4" }
  for token in text:gmatch("%S+") do
    if token:sub(1, 1) == "|" then s:add_bar { type = token:sub(2) }
    else n = n + 1 s:add_note { id = "n" .. n, text = token } end
  end
  T.check(s:finish(), "valid music: " .. text)
  return s
end
T.equal(beams(numbered("g'8 |minima g'8 g'8 g'8 g'8 g'8")), "n3-n4 n5-n6", "beats are counted from the start of the measure")
T.equal(beams(numbered("g'8 g'8 g'8 |virgula g'8 g'8 g'8")), "n1-n2 n5-n6", "a division inside a beat")
T.equal(beams(numbered("g'8 |single g'8 g'8 g'8 g'8 g'8")), "n2-n3 n4-n5", "a bar of measured music starts the count again")
T.equal(beams(numbered("g'8 g'8 g'8 g'8 g'8 g'8 |minima g'8 g'8")), "n1-n2 n3-n4 n5-n6 n7-n8", "a division at the end of a measure")
-- accidentals last to the end of the measure, also after a division
local function count_signs(s, staff)
  local n = 0
  for _, op in ipairs(ops(assert(layout.score(s, { width = 200, font = font }))[1], "accidental")) do
    if not staff or op.staff == staff then n = n + 1 end
  end
  return n
end
T.equal(count_signs(one("fis'4 |minima fis'4 g'2", "4/4")), 1, "a sharp lasts after a division")
T.equal(count_signs(one("fis'4 |minima f'4 g'2", "4/4")), 2, "and needs a natural")
T.equal(count_signs(one("fis'4 |single fis'4 g'2", "4/4")), 2, "a bar of measured music ends it")
T.equal(count_signs(one("fis'4 g'2. |minima fis'1", "4/4")), 2, "the end of the measure too, with a division there")
T.equal(count_signs(one("fis'4 |minima meter:3/4 fis'4 g'2", "4/4")), 2, "a new meter begins a measure at the division")
T.equal(count_signs(one("fis'4 meter:3/4 |minima fis'4 g'2", "4/4")), 2, "in both orders")
T.equal(count_signs(one("cis''2 |minima cis''4 meter:3/4 a'2.", "4/4")), 1, "a new meter after another note does not concern the division")
T.equal(count_signs(one("fis'4 |minima fis'4")), 2, "without a meter as before")

-- Two voices on one staff share all this.
local function shared(first, second, meter)
  local s = model.new { mode = "measured" }
  s:add_staff { id = "top", meter = meter }
  s:add_staff { id = "low", clef = "bass", meter = meter }
  for i, v in ipairs { "S", "A", "T", "B" } do s:add_voice { id = v, staff = i < 3 and "top" or "low" } end
  fill(s, "S", first) fill(s, "A", second)
  for _, v in ipairs { "T", "B" } do fill(s, v, "c1 c1") end
  T.check(s:finish(), "valid music: " .. first .. " / " .. second)
  return s
end
T.equal(count_signs(shared("fis''4 |minima fis''4 g''2 g''1", "g'4 g'4 g'2 g'1", "4/4"), "top"), 1, "a sharp lasts after a division of its voice")
T.equal(count_signs(shared("g''4 |minima g''4 g''2 g''1", "fis'4 fis'4 g'2 g'1", "4/4"), "top"), 1, "and of the other voice")
T.equal(count_signs(shared("g''4 |minima:group g''4 g''2 g''1", "fis'4 fis'4 g'2 g'1", "4/4"), "top"), 1, "also one through all staves")
T.equal(count_signs(shared("g''4 |minima g''4", "fis'4 fis'4"), "top"), 2, "without a meter as before")
do
  local rest = " g''4 g''2 g''1"
  local function groups(first)
    local s, ids = shared(first, "g'8 g'8 g'8 g'8 g'16 g'16 g'8 g'4 g'1", "4/4"), {}
    for i, event in ipairs(s.voices[2].events) do if event.kind == "note" then ids[event.id] = #ids + 1 ids[#ids + 1] = event.id end end
    local out = {}
    for _, op in ipairs(ops(assert(layout.score(s, { width = 200, font = font }))[1], "beam", function(op) return op.staff == "top" and op.beam_level == 1 end)) do
      out[#out + 1] = ids[op.first] .. "-" .. ids[op.last]
    end
    table.sort(out)
    return table.concat(out, " ")
  end
  T.equal(groups("g''4" .. rest), "1-4 5-7", "beams without a division")
  local second = shared("g''8 g''8 g''8 g''8 g''2 g''1", "g'8 |minima g'8 g'4 g'2 g'1", "4/4")
  local found = {}
  for _, op in ipairs(ops(assert(layout.score(second, { width = 200, font = font }))[1], "beam", function(op) return op.staff == "top" end)) do found[#found + 1] = op.first end
  T.equal(#found, 1, "a division of the second voice divides a beam of the first")
  T.equal(found[1], second.voices[1].events[2].id, "which begins after it")
  T.equal(groups("g''8 |minima g''8 " .. rest), "2-4 5-7", "a division of the other voice divides a beam, and the beats go on")
end

-- After a maior or a finalis inside a measure the accidentals go on, and the next note of
-- each step that has one shows it again. Per note of a voice: its signs, or "-".
local sign_names = { accidentalSharp = "#", accidentalFlat = "b", accidentalNatural = "n" }
local function printed(s, voice, settings)
  local set, found = { width = 200, font = font }, {}
  for k, v in pairs(settings or {}) do set[k] = v end
  for _, system in ipairs(assert(layout.score(s, set))) do
    local waiting = {} -- by staff and voice, the signs before the next head
    for _, op in ipairs(system.ops) do
      local place = (op.staff or "") .. " " .. (op.voice or "")
      if op.role == "accidental" then
        local sign = sign_names[op.name] or "?"
        if op.note then found[op.note] = (found[op.note] or "") .. sign
        else waiting[place] = (waiting[place] or "") .. sign end
      elseif op.role == "note" and waiting[place] then
        found[op.id], waiting[place] = waiting[place], nil
      end
    end
  end
  local out = {}
  for _, event in ipairs(s.voices[voice or 1].events) do
    if event.kind == "note" then out[#out + 1] = found[event.id] or "-" end
  end
  return table.concat(out, " ")
end
local bars = require("utqueant.bars")
assert(bars.new("accmaior", { style = "dotted" }, "maior"))
assert(bars.new("accfinalis", { strokes = 1 }, "finalis"))
assert(bars.new("accminima", { from = -2, to = 2 }, "minima")) -- it looks like a maior, but is no such division
assert(bars.new("accnothing", { strokes = 0 }, "maior"))
for type, again in pairs { maior = true, finalis = true, ["maior-dotted"] = true, accmaior = true, accfinalis = true, virgula = false,
  minimis = false, minima = false, minor = false, ["dominican(3)"] = false, accminima = false, accnothing = false, invisible = false } do
  T.equal(printed(one("fis'4 |" .. type .. " fis'4 fis'4 g'4", "4/4")), again and "# # - -" or "# - - -", type .. " and a sharp in force")
end
for _, case in ipairs {
  { "fis'4 |maior g'4 fis'4 fis'4", "# - # -", "the next note it applies to, and only that" },
  { "fis'8 |maior fis'8 |finalis fis'4 |minima fis'2", "# # # -", "each such division" },
  { "fis'4 |maior |finalis fis'4 fis'2", "# # -", "two of them at one place" },
  { "fis'8 fis''8 |maior fis''4 fis'4 fis'4", "# # # # -", "each octave, as where the signs first stand" },
  { "fis'4 cis''4 |maior cis''4 fis'4", "# # # #", "each step" },
  { "fis'4 |maior f'4 fis'2", "# n #", "another alteration shows its own sign, and nothing is left to repeat" },
  { "key:1 f'4 |maior f'4 f'2", "n n -", "a natural against the signature" },
  { "key:1 f'4 fis'4 |maior fis'4 f'4", "n # - n", "the accidental of the signature needs no reminder" },
  { "fis'4 f'4 |maior f'4 f'4", "# n - -", "nor does a natural that is in the signature" },
  { "key:1 fis'4 |maior fis'4 fis'2", "- - -", "nor the signature" },
  { "fis'4 |maior key:-1 fis'4 fis'2", "# # -", "a new signature there" },
  { "fis'4 |maior key:1 fis'4 fis'2", "# - -", "a new signature there that has the sharp leaves nothing to repeat" },
  { "fis'4~ |maior fis'4 fis'4 fis'4", "# - # -", "a tied note has none; the next one does" },
  { "fis'4 fis'4~ |maior fis'4~ fis'4 |minima g'1 fis'1", "# - - - - #", "nor do two" },
  { "fis'1~ fis'4 |maior fis'4 fis'2", "# - # -", "a sharp that was only tied into the measure is not in force after it" },
  { "fis'2. fis'4~ |maior fis'4 fis'2.", "# - - #", "at the end of a measure nothing changes" },
  { "fis'2 fis'2 |maior fis'4 fis'2.", "# - # -", "at the end of a measure the division ends it" },
  { "<d'_fis'>4 |maior <d'_fis'>4 <fis'_a'>4 <fis'_a'>4", "# # - -", "a chord" },
  { "<cis'_fis'>4 |maior fis'4 <cis'_fis'>4 <cis'_fis'>4", "## # # -", "one note of a chord at a time" },
  { "<f'_fis'>4 |maior fis'4 fis'2", "n# # -", "two alterations of one step keep their rule" },
  { "fis'4 |maior r4 fis'2", "# - #", "a rest" },
  { "fis'4 |maior meter:3/4 fis'4 fis'2", "# # -", "a new meter" },
  { "fis'4 |single fis'4 fis'4 |maior fis'4 fis'4", "# # - # -", "a bar of measured music" },
} do T.equal(printed(one(case[1], "4/4")), case[2], case[1] .. ": " .. case[3]) end
T.equal(printed(one("fis'4 |maior fis'4 fis'4")), "# # -", "without a meter as before")
do -- in chant as before
  local s = model.new { mode = "free" }
  for i = 1, 3 do s:add_note { text = i == 2 and "g'" or "fis'" } s:add_bar { type = "maior" } end
  T.check(s:finish(), "chant")
  T.equal(printed(s), "# - #", "in chant every note has its own sign")
end
do -- the sign that a tied note shows again on a new line, and the custos before it
  local s = model.new { mode = "measured" }
  s:add_staff { id = "s", meter = "4/4" }
  s:add_note { text = "fis'4", tie = true } s:add_bar { type = "maior" }
  s:add_break {}
  s:add_note { text = "fis'4" } s:add_note { text = "fis'2" }
  T.check(s:finish(), "a tie over a line break")
  T.equal(printed(s), "# # #", "the sign of the new line does not take the place of the reminder")
  s = model.new { mode = "measured" }
  s:add_staff { id = "s", meter = "4/4" }
  s:add_note { text = "fis'4" } s:add_bar { type = "maior" } s:add_break {} s:add_note { text = "fis'2." }
  T.check(s:finish(), "a break at a maior")
  local systems = assert(layout.score(s, { width = 60, font = font, custos = true }))
  T.equal(#ops(systems[1], "custos-accidental"), 1, "the custos shows the reminder of the next line")
  T.equal(#ops(systems[2], "accidental"), 1, "and so does the note")
end
-- Two voices on one staff: one reminder for both, whichever has the division.
for _, case in ipairs {
  { "fis'4 |maior fis'4 g'2", "d'4 d'4 d'2", "# # -", "- - -", "in the voice of the division" },
  { "g'4 |maior g'4 g'2", "fis'4 fis'4 fis'2", "- - -", "# # -", "in the other one" },
  { "g'4 |maior:group g'4 g'2", "fis'4 fis'4 fis'2", "- - -", "# # -", "through all staves" },
  { "g'4 g'4 g'2", "fis'4 |finalis fis'4 fis'2", "- - -", "# # -", "a finalis of the second voice" },
  { "fis'4 |maior fis'4 fis'2", "d'4 d'4 d'2", "# # -", "- - -", "once" },
  { "fis'4 |maior g'4 fis'2", "d'4 fis'4 fis'2", "# - -", "- # -", "the first note of either voice has it" },
  { "fis'4 |maior fis'4 fis'2", "d'4 fis'8 fis'8 fis'2", "# # -", "- # - -", "both, if they begin together" },
  { "fis'4~ |maior fis'4 g'2", "d'4 d'4 fis'2", "# - -", "- - #", "after a tied note" },
  { "fis''4 |maior fis''4 g''2", "fis'4 fis'4 fis'2", "# # -", "# # -", "each octave" },
  { "fis'4 |maior fis'4 fis'2", "f'4 d'4 f'2", "# # #", "n - n", "two alterations at one time keep their rule" },
  { "fis'4 |minima fis'4 g'2", "d'4 d'4 fis'2", "# - -", "- - -", "none after a minima" },
  { "fis'2 |maior fis'2", "d'1", "# #", "-", "under a longer note" },
} do
  local s = shared(case[1], case[2], "4/4")
  local label = case[1] .. " / " .. case[2] .. ": " .. case[5]
  T.equal(printed(s, 1), case[3], label) T.equal(printed(s, 2), case[4], label .. ", second voice")
end
do -- a division of the lower staff through all staves
  local s = model.new { mode = "measured" }
  s:add_staff { id = "top", meter = "4/4" }
  s:add_staff { id = "low", clef = "bass", meter = "4/4" }
  for i, v in ipairs { "S", "A", "T", "B" } do s:add_voice { id = v, staff = i < 3 and "top" or "low" } end
  fill(s, "S", "fis''4 fis''4 fis''2") fill(s, "A", "d'1") fill(s, "T", "c'4 |finalis:group c'2.") fill(s, "B", "c4 c2.")
  T.check(s:finish(), "a finalis through all staves")
  T.equal(printed(s, 1), "# # -", "a finalis of the other staff, through all staves")
end
do -- a shared head has one sign
  local s = shared("fis'4 |maior fis'4 g'2", "d'4 fis'4 d'2", "4/4")
  T.equal(count_signs(s, "top"), 2, "one sign before a shared head")
  -- on four staves a division through all of them concerns each one, and another only its own
  for _, span in ipairs { "", ":group", ":mensurstrich" } do
    local four = model.new { mode = "measured" }
    for i, v in ipairs { "S", "A", "T", "B" } do
      four:add_staff { id = "s" .. i, clef = i > 2 and "bass" or nil, meter = "4/4" }
      four:add_voice { id = v, staff = "s" .. i }
    end
    fill(four, "S", "fis'4 |maior" .. span .. " fis'4 fis'2") fill(four, "A", "fis'4 fis'4 fis'2") fill(four, "T", "fis2 fis2") fill(four, "B", "g,8 fis,8 fis,4 fis,2")
    T.check(four:finish(), "four staves")
    local group = span == ":group"
    T.equal(printed(four, 1), "# # -", "the staff of the division" .. span)
    T.equal(printed(four, 2), group and "# # -" or "# - -", "another staff" .. span)
    T.equal(printed(four, 3), group and "# #" or "# -", "after a longer note" .. span)
    T.equal(printed(four, 4), group and "- # # -" or "- # - -", "the lowest staff" .. span)
  end
end

-- The organ: whole notes under a voice with a division.
local function with_organ(vocal, right, left, meter)
  local s = model.new { mode = "measured" }
  s:add_staff { id = "v", meter = meter }
  s:add_staff { id = "r", meter = meter, group = "organ" }
  s:add_staff { id = "l", meter = meter, group = "organ", clef = "bass" }
  for i, id in ipairs { "chant", "rh", "lh" } do s:add_voice { id = id, staff = ({ "v", "r", "l" })[i] } end
  fill(s, "chant", vocal) fill(s, "rh", right) fill(s, "lh", left)
  return s
end
for _, type in ipairs { "minima", "virgula" } do
  local s = with_organ("g'2 |" .. type .. " a'2 b'2 c''2 g'1 |finalis", "<b_d'>1 <c'_e'>1 <b_d'>1", "g1 a1 g1", "4/4")
  T.check(s:finish(), "whole notes of the organ under a " .. type .. ": " .. (s.errors[1] and s.errors[1].message or ""))
  for i, voice in ipairs(s.voices) do T.equal(automatic(voice), "1/1 2/1", "the bars of voice " .. i) end
  T.equal(#s.warnings, 1, "only the warning that the organ has no bar there")
  T.check(layout.score(s, { width = 90, font = font }), "it is engraved")
  -- with half notes the organ has a bar there, which does not count either
  s = with_organ("g'2 |" .. type .. " a'2 b'2 c''2 g'1 |finalis", "cis'2 cis'2 <c'_e'>1 <b_d'>1", "g2 g2 a1 g1", "4/4")
  T.check(s:finish(), "half notes of the organ")
  for i, voice in ipairs(s.voices) do T.equal(automatic(voice), "1/1 2/1", "the bars of voice " .. i .. ", with a bar of the organ") end
  T.equal(#s.warnings, 0, "no warning")
  T.equal(count_signs(s, "r"), 2, "the bar of the organ ends its accidentals")
end
-- A bar written in the organ takes the place of that of the voice, and counts if that does.
for _, case in ipairs {
  -- bars written in the organ, those of the measures in the voice and in the organ, warnings
  { "cis''2 |finalis cis''2 b'2 c''2 g'1 |finalis", "cis'2 |double cis'2 c'2 c'2 b1", "g2 a2 g2 a2 g1", "1/1 2/1", 0, 2 },
  { "cis''2 |minima cis''2 b'2 c''2 g'1", "cis'2 |single cis'2 c'2 c'2 b1", "g2 a2 g2 a2 g1", "1/1 2/1", 0, 2 },
  { "cis''2 |minima cis''2 b'2 c''2 g'1", "cis'2 cis'2 c'2 c'2 b1", "g2 |double a2 g2 a2 g1", "1/1 2/1", 0, 2 },
  { "cis''2 |minima cis''2 b'2 c''2 g'1", "cis'2 |double:staff cis'2 c'2 c'2 b1", "g2 |single:staff a2 g2 a2 g1", "1/1 2/1", 0, 2 },
  { "cis''2 |minima cis''2 b'2 c''2 g'1", "cis'2 |invisible cis'2 c'2 c'2 b1", "g2 a2 g2 a2 g1", "1/1 2/1", 0, 1 },
  { "cis''2 |minima cis''2 b'2 c''2 g'1", "cis'2 |minor:group cis'2 c'2 c'2 b1", "g2 a2 g2 a2 g1", "1/1 2/1", 0, 1 },
  { "cis''2 |single cis''2 b'2 c''1 g'1", "cis'2 |minor:staff cis'2 c'2 c'1 b1", "g2 a2 g2 a1 g1", "3/2 5/2", 2, 2 },
  { "cis''2 |single cis''2 b'2 c''1 g'1", "cis'2 |invisible cis'2 c'2 c'1 b1", "g2 a2 g2 a1 g1", "3/2 5/2", 1, 1 },
  { "cis''2 |single cis''2 b'2 c''1 g'1", "cis'2 cis'2 c'2 c'1 b1", "g2 |invisible:staff a2 g2 a1 g1", "3/2 5/2", 1, 2 },
  { "cis''2 |minima |single cis''2 b'2 c''1 g'1", "cis'2 |double cis'2 c'2 c'1 b1", "g2 a2 g2 a1 g1", "3/2 5/2", 2, 2 },
} do
  local s = with_organ(case[1], case[2], case[3], "4/4")
  local label = case[1] .. " / " .. case[2] .. " / " .. case[3] .. ": "
  T.check(s:finish(), label .. (s.errors[1] and s.errors[1].message or "valid"))
  for i, voice in ipairs(s.voices) do T.equal(automatic(voice), case[4], label .. "the bars of the measures in voice " .. i) end
  T.equal(#s.warnings, case[5], label .. "warnings")
  local r = 0 -- the signs up to the second note, by whether a bar of the organ ends them
  for _, op in ipairs(ops(assert(layout.score(s, { width = 200, font = font }))[1], "accidental")) do
    if op.staff == "r" and op.name == "accidentalSharp" then r = r + 1 end
  end
  T.equal(r, case[6], label .. "sharps of the right hand")
end
do -- the beats of the organ start again there too, and an invisible bar alone changes nothing
  local function organ_beams(vocal, right, manual)
    local s = with_organ(vocal, right or "b8 |invisible b8 b8 b8 b8 b8 b2. b8", "g8 g8 g8 g8 g8 g8 g2. g8", "3/4")
    if manual then for i, event in ipairs(s.voices[2].events) do if i <= manual then event.beam = "x" end end end
    T.check(s:finish(), "beams of the organ")
    local ids, out = {}, {}
    for _, event in ipairs(s.voices[2].events) do if event.kind == "note" then ids[event.id] = #ids + 1 ids[#ids + 1] = event.id end end
    for _, op in ipairs(ops(assert(layout.score(s, { width = 200, font = font }))[1], "beam")) do
      if op.staff == "r" and op.beam_level == 1 then out[#out + 1] = ids[op.first] .. "-" .. ids[op.last] end
    end
    table.sort(out)
    return table.concat(out, " ")
  end
  T.equal(organ_beams("g'8 |single g'8 g'8 g'8 g'8 g'8 g'2. g'8"), "2-3 4-5", "beams after an invisible bar under a single one")
  T.equal(organ_beams("g'8 g'8 g'8 g'8 g'8 g'8 g'2. g'8"), "3-4 5-6", "and under no bar it only divides the first beat")
  local plain = "b8 b8 b8 b8 b8 b8 b2. b8"
  T.equal(organ_beams("g'8 |single:mensurstrich g'8 g'8 g'8 g'8 g'8 g'2. g'8", plain), "2-3 4-5", "beams after a bar of the voice between the staves")
  T.equal(organ_beams("g'8 |minima:mensurstrich g'8 g'8 g'8 g'8 g'8 g'2. g'8", plain), "1-2 3-4 5-6", "a division there has no bar in the organ")
  T.equal(organ_beams("g'8 g'8 |single:mensurstrich g'8 g'8 g'8 g'8 g'2. g'8", plain, 4), "1-2 3-4 5-6", "a beam of the author does not cross it")
end
-- The organ under a maior or a finalis inside a measure: its own bar ends the accidentals,
-- so a sign comes once. Without that bar a division through all staves gives a reminder.
for _, case in ipairs {
  { "cis''2 |finalis cis''2", "cis'2 cis'4 cis'4", "# #", "# # -", "its own bar" },
  { "cis''2 |maior cis''2", "cis'2 cis'4 cis'4", "# #", "# # -", "its own bar" },
  { "cis''2 |maior:group cis''2", "cis'2 cis'4 cis'4", "# #", "# # -", "the bar through the three staves" },
  { "cis''2 |maior cis''2", "cis'2 |invisible cis'4 cis'4", "# #", "# - -", "no bar" },
  { "cis''2 |minima cis''2", "cis'2 |maior cis'4 cis'4", "# -", "# # -", "a maior of its own" },
  { "cis''4 |maior:group cis''2.", "cis'2 cis'4 cis'4", "# #", "# # -", "the stroke of the voice, while its notes go on" },
  { "cis''4 |maior cis''2.", "cis'2 cis'4 cis'4", "# #", "# - -", "no stroke, while its notes go on" },
} do
  local s = with_organ(case[1], case[2], "g2 g2", "4/4")
  local label = case[1] .. " / " .. case[2] .. ": " .. case[5]
  T.check(s:finish(), label)
  T.equal(printed(s, 1), case[3], label .. ", the voice") T.equal(printed(s, 2), case[4], label .. ", the organ")
end

-- A bar of the voice only between the staves starts the measures of the organ again, which
-- has no bar there. The accidentals of all staves end.
for _, type in ipairs { "single", "double", "repeat-start" } do
  local label = type .. " between the staves: "
  local function engrave(span)
    local s = with_organ("cis''4 |" .. type .. span .. " cis''4 a'2 b'4 c''1 g'1", "cis'4 cis'4 c'2 c'4 c'1 b1", "g4 a4 g2 a4 g1 g1", "4/4")
    T.check(s:finish(), label .. (s.errors[1] and s.errors[1].message or ""))
    return s
  end
  local s, plain = engrave(":mensurstrich"), engrave("")
  for i, voice in ipairs(s.voices) do
    T.equal(automatic(voice), "5/4 9/4", label .. "the measures of voice " .. i)
    T.equal(automatic(voice), automatic(plain.voices[i]), label .. "as with a bar on the staves")
    for _, event in ipairs(voice.events) do
      if i > 1 and event.kind == "bar" then T.check(event.time.n * 4 ~= event.time.d, label .. "no bar of the organ there") end
    end
  end
  T.equal(#s.warnings, type == "repeat-start" and 2 or 1, label .. "the warnings of the voice only") -- the repeat has no end
  T.equal(printed(s, 1), "# # - - - -", label .. "accidentals of the voice")
  T.equal(printed(s, 2), "# # n - - -", label .. "accidentals of the organ")
end
for _, case in ipairs { -- the measures of the organ, its accidentals, warnings
  { "cis''2 |minima:mensurstrich cis''2 a'1", "cis'2 cis'2 c'1", "1/1", "# - -", 0, "a division between the staves does not count" },
  { "cis''2 |maior:mensurstrich cis''2 a'1", "cis'2 cis'2 c'1", "1/1", "# - -", 0, "nor does a maior" },
  { "cis''2 |single:mensurstrich cis''1 a'1", "cis'2 |invisible cis'1 c'1", "3/2", "# - -", 1, "an invisible bar of the organ counts, and ends no accidentals" },
  { "cis''2 |single:mensurstrich cis''1 a'1", "cis'2 |double cis'1 c'1", "3/2", "# # -", 2, "a bar of the organ itself" },
  { "cis''1 |single:mensurstrich cis''1 a'1", "cis'1 cis'1 c'1", "1/1 2/1", "# # -", 0, "at the end of a measure" },
  { "|single:mensurstrich cis''1 a'1", "cis'1 c'1", "1/1", "# -", 0, "at the beginning" },
  { "cis''2 |single:mensurstrich meter:3/4 cis''2. a'2.", "cis'2 meter:3/4 cis'2. c'2.", "5/4", "# # -", 1, "with a new meter" },
  { "cis''2 |single:mensurstrich cis''1 a'1", "cis'2~ cis'1 c'1", "3/2", "# - -", 1, "a tied note" },
} do
  local s = with_organ(case[1], case[2], (case[2]:gsub("[^%s|:]*is'", "g"):gsub("c'", "g"):gsub("|%a+", "")), "4/4")
  local label = case[1] .. " / " .. case[2] .. ": " .. case[6]
  if T.check(s:finish(), label .. (s.errors[1] and s.errors[1].message or "")) then
    for i = 2, 3 do T.equal(automatic(s.voices[i]), case[3], label .. ", voice " .. i) end
    T.equal(printed(s, 2), case[4], label .. ", accidentals")
    T.equal(#s.warnings, case[5], label .. ", warnings")
  end
end
do -- random music with divisions anywhere: the measures are those of the same music without them
  local seed = 911
  local function random(n) seed = (seed * 16807) % 2147483647 return seed % n + 1 end
  local kinds = { "virgula", "minimis", "minima", "minor", "maior", "finalis" }
  local inside, reminders = 0, 0
  for _ = 1, 400 do
    local meter = ({ "4/4", "3/4", "6/8", "2/2" })[random(4)]
    local text, partial = {}, random(3) == 1 and "4" or nil
    for _ = 1, 4 + random(12) do
      text[#text + 1] = ({ "g'", "fis'", "c''" })[random(3)] .. ({ "4", "8", "2", "4", "8", "16" })[random(6)]
      if random(3) == 1 then text[#text + 1] = "|" .. kinds[random(#kinds)] end
    end
    local with = table.concat(text, " ")
    local plain = with:gsub(" |%a+", "")
    local a, b = one(with, meter, partial), one(plain, meter, partial)
    local label = meter .. " " .. with .. ": "
    T.equal(#a.warnings, #b.warnings, label .. "warnings")
    local bars_with = {}
    for _, event in ipairs(a.voices[1].events) do
      if event.kind == "bar" then bars_with[tostring(event.time)] = true end
      if event.inside then inside = inside + 1 end
    end
    for time in automatic(b.voices[1]):gmatch("%S+") do T.check(bars_with[time], label .. "a bar at " .. time) end
    local wanted = {}
    for time in automatic(b.voices[1]):gmatch("%S+") do wanted[time] = true end
    for time in automatic(a.voices[1]):gmatch("%S+") do T.check(wanted[time], label .. "no bar at " .. time) end
    -- the signs: a sharp lasts to the end of the measure; after a maior or a finalis the next f'
    -- repeats it
    local signs, sharp, again = 0, false, false
    for _, event in ipairs(a.voices[1].events) do
      if event.kind == "bar" then
        if wanted[tostring(event.time)] then sharp, again = false, false
        elseif event.type == "maior" or event.type == "finalis" then again = sharp end
      elseif event.pitches[1].alter == 1 then
        if not sharp or again then signs = signs + 1 end
        if again then reminders = reminders + 1 end
        sharp, again = true, false
      end
    end
    T.equal(count_signs(a), signs, label .. "accidentals")
  end
  T.check(inside > 300 and reminders > 50, ("divisions inside measures, and signs repeated after them: %d, %d"):format(inside, reminders))
end
