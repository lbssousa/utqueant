-- Line breaks under a tie, and how far a cut tie goes: specification, section 5. font has the
-- metadata of the tests of measured notes.
local T, font = ...
local model = require("utqueant.model")
local layout = require("utqueant.layout")
local breaking = require("utqueant.breaking")
local d = layout.defaults

-- voices: { [id] = "g'4 | a'2~ / a'4" }, where "|" is a bar and "/" a line break; "/-" does
-- not stretch its line. staves: nil, or a list of { id, clef, group, voices }.
local function score(voices, staves, mode)
  local s = model.new { mode = mode or "measured" }
  local order = {}
  for _, staff in ipairs(staves or {}) do
    s:add_staff { id = staff[1], clef = staff[2], group = staff[3] }
    for _, id in ipairs(staff[4]) do
      s:add_voice { id = id, staff = staff[1] }
      order[#order + 1] = id
    end
  end
  for i, id in ipairs(staves and order or { 1 }) do
    local voice = staves and id or nil
    local count = 0
    for token in voices[id]:gmatch("%S+") do
      if token == "|" then s:add_bar { type = "single", voice = voice, span = staves and i == 1 and "group" or nil }
      elseif token:sub(1, 1) == "|" then s:add_bar { type = token:sub(2), voice = voice }
      elseif token == "/" or token == "/-" then s:add_break { voice = voice, justify = token == "/-" and "false" or nil }
      else
        count = count + 1
        s:add_note { id = (voice or "n") .. count, text = (token:gsub("_", " ")), voice = voice }
      end
    end
  end
  T.check(s:finish(), "a valid score: " .. tostring(s.errors[1] and s.errors[1].message))
  return s
end
local free_of_cost = { break_tie = 0, tie_alone = 0 } -- as if ties did not matter
local function engrave(s, width, metrics, extra)
  local options = { width = width, font = font, system_sign = "none", metrics = {} }
  for k, v in pairs(metrics or {}) do options.metrics[k] = v end
  for k, v in pairs(extra or {}) do options[k] = v end
  return layout.score(s, options)
end
-- The system of every note of a score, by the name of the note
local function places(systems)
  local found = {}
  for i, system in ipairs(systems) do
    for _, op in ipairs(system.ops) do
      if (op.role == "note" or op.role == "rest") and op.id then found[op.id] = i end
    end
  end
  return found
end
-- How many lines begin with a cut tie, and on how many of these no note begins
local function count(s, systems)
  local at, cut, begun = places(systems), {}, {}
  for _, voice in ipairs(s.voices) do
    for _, event in ipairs(voice.events) do
      if event.kind == "note" then
        if event.tie_from and at[event.tie_from.id] ~= at[event.id] then cut[at[event.id]] = true end
        if model.begins(event) then begun[at[event.id]] = true end
      end
    end
  end
  local cuts, alone = 0, 0
  for i in pairs(cut) do cuts, alone = cuts + 1, alone + (begun[i] and 0 or 1) end
  return cuts, alone
end
local function lines(s, width, metrics)
  local systems = assert(engrave(s, width, metrics))
  local at, out = places(systems), {}
  for i = 1, #systems do out[i] = 0 end
  for _, i in pairs(at) do out[i] = out[i] + 1 end
  return table.concat(out, " "), systems
end

-- 1. What begins on an event
do
  local s = score { "g'4~ g'4 r4 <c'_e'>4~ | <c'_e'>4 <c'~_e'>4 <c'_g'>4~ <c'_g'_b'>4" }
  local out = {}
  for _, event in ipairs(s.voices[1].events) do out[#out + 1] = model.begins(event) and "x" or "-" end
  T.equal(table.concat(out, " "), "x - - x - - x x x", "notes that begin, and those that only go on")
end

-- 2. The best lines with these costs, against every choice. The costs are added by hand.
do
  local starts, seed = { staff = 4 }, 5
  local function random() seed = (seed * 16807) % 2147483647 return seed / 2147483647 end
  local mattered = 0
  for trial = 1, 40 do
    local cols, n = {}, 9
    for i = 1, n do
      cols[i] = { body = i > 1 and 1.18 or 0, gap = i > 1 and 1.6 or 0, penalty = random() < 0.5 and 0 or random() * 200,
        lanes = { staff = { left = 0.59, right = 0.59, pad = 0.4 } } }
      cols[i].cuts_tie, cols[i].begins = i < n and random() < 0.5, true
      if i > 1 and cols[i - 1].cuts_tie then cols[i].begins = random() < 0.3 end
      if i < n and random() < 0.15 then cols[i].forced, cols[i].ragged = true, random() < 0.5 or nil end
    end
    local function cost_of(mask)
      local first, cost = 1, 0
      for k = 1, n do
        local ends = k == n or (mask >> (k - 1)) & 1 == 1
        if cols[k].forced and not ends then return math.huge end
        if ends then
          local part, begun = {}, false
          for j = first, k do
            part[#part + 1] = setmetatable({ penalty = false, forced = false, cuts_tie = false }, { __index = cols[j] })
            begun = begun or cols[j].begins
          end
          local line = breaking.choose(part, { target = 16, starts = starts, ragged_last = k == n or cols[k].forced and cols[k].ragged or false })
          if not line then return math.huge end
          local more = (k == n or cols[k].forced) and 0 or cols[k].penalty + (cols[k].cuts_tie and 70 or 0)
          if first > 1 and cols[first - 1].cuts_tie and not begun then more = more + 900 end
          cost = cost + (math.sqrt(line.cost) + more) ^ 2
          first = k + 1
        end
      end
      return cost
    end
    local best = math.huge
    for mask = 0, 2 ^ (n - 1) - 1 do best = math.min(best, cost_of(mask)) end
    local options = { target = 16, starts = starts, break_tie = 70, tie_alone = 900 }
    local chosen = breaking.choose(cols, options)
    T.near(chosen.cost, best, 1e-6 * best, "the best lines with ties, trial " .. trial)
    local plain = breaking.choose(cols, { target = 16, starts = starts })
    local same = #plain == #chosen
    for i, line in ipairs(chosen) do same = same and plain[i][2] == line[2] end
    if not same then mattered = mattered + 1 end
  end
  T.check(mattered >= 5, "the costs change some of these lines: " .. mattered)
end

-- 3. No tied note alone on a line, at any width where the breaks leave a choice. Without the
-- costs there would be some: the test would prove nothing otherwise.
local satb = { { "up", nil, nil, { "S", "A" } }, { "low", "bass", nil, { "T", "B" } } }
local four = { { "s", nil, nil, { "S" } }, { "a", nil, nil, { "A" } }, { "t", "treble_8", nil, { "T" } }, { "b", "bass", nil, { "B" } } }
local organ = { { "v", nil, nil, { "S" } }, { "r", nil, "organ", { "A" } }, { "l", "bass", "organ", { "B" } } }
local parts = {
  S = "g'4 a'4 g'4 | a'4 b'4 a'4 | g'4 a'4 b'4 | c''4 b'4 a'4 | g'4 g'2~ | g'2. |final",
  A = "e'4 f'4 e'4 f'4 g'4 f'4 e'4 f'4 g'4 a'4 g'4 f'4 e'4 e'2~ e'2.",
  T = "c'4 c'4 c'4 c'4 d'4 c'4 c'4 c'4 d'4 e'4 d'4 c'4 c'4 c'2~ c'2.",
  B = "c2. f2. c2. a,2. c4 c2~ c2.",
}
local single = { "g'4 a'4 g'4 | a'4 b'4 a'4 | g'4 a'4 b'4 | c''4 b'4 a'4 | g'4 g'2~ | g'2. |final" }
for _, case in ipairs {
  { "one voice", single }, { "two staves", parts, satb }, { "four staves", parts, four }, { "an organ", parts, organ },
  { "a chord", { (single[1]:gsub("g'2%~ | g'2%.", "<e'_g'>2~ | <e'_g'>2.")) } },
  { "a rest after the tied note", { (single[1]:gsub("| g'2%.", "| g'2 r4")) } },
  { "two tied notes", { (single[1]:gsub("| g'2%.", "| g'2.~ | g'2.")) } },
} do
  local s, was, now = score(case[2], case[3]), 0, 0
  for width = 46, 120, case[3] and 5 or 2 do
    local before, after = engrave(s, width, free_of_cost), engrave(s, width)
    T.equal(after ~= nil, before ~= nil, ("%s, width %d: the same errors"):format(case[1], width))
    if before and after then
      local _, alone = count(s, before)
      was = was + alone
      _, alone = count(s, after)
      now = now + alone
    end
  end
  T.check(was > 0, case[1] .. ": a note would be alone without the costs")
  T.equal(now, 0, case[1] .. ": tied notes alone on a line")
end
-- The cost of a cut tie is not enough if the line before would be very loose
do
  local short = { S = "g'2 g'2 | g'8 a'8 b'8 a'8 g'8 a'8 g'4~ | g'1 |final", A = "e'1 e'2 e'4 e'4~ e'1", T = "c'1 c'2 c'4 c'4~ c'1", B = "c1 c2 c4 c4~ c1" }
  for _, case in ipairs { { "one voice", { short.S } }, { "two staves", short, satb }, { "four staves", short, four }, { "an organ", short, organ },
    { "a rest after the note", { (short.S:gsub("g'1 |final", "g'2 r2 |final")) } } } do
    local s, was, now = score(case[2], case[3]), 0, 0
    for width = 28, 60, case[3] and 3 or 1 do
      local before, after = engrave(s, width, { tie_alone = 0 }), engrave(s, width)
      if after then
        was, now = was + select(2, count(s, before)), now + select(2, count(s, after))
      end
    end
    T.check(was > 0, case[1] .. ": a note would be alone without the second cost")
    T.equal(now, 0, case[1] .. ": tied notes alone on a line beside a loose one")
  end
end
-- but not if the right hand of the organ begins a chord there
do
  local s, apart = score({ S = "g'2 g'2 | g'8 a'8 b'8 a'8 g'8 a'8 g'4~ | g'1 |final", A = "e'1 e'1 f'1", B = "c1 c2 c4 c4~ c1" }, organ), 0
  for width = 28, 60, 2 do
    if engrave(s, width) then
      local found = lines(s, width, { tie_alone = 0 })
      T.equal(lines(s, width, { tie_alone = 1e5 }), found, ("an organ that moves, width %d"):format(width))
      if found:match(" 3$") then apart = apart + 1 end
    end
  end
  T.check(apart > 0, "the last measure is alone on some lines")
end

-- 4. A cost and not a prohibition: where only such breaks are possible, or the author asks for
-- them, they are there
do
  local s = score { "g'1~ | g'1~ | g'1 |final" }
  T.equal(lines(s, 12), "1 1 1", "every break is under a tie, and no line has room for two measures")
  s = score { "g'4 g'4 | g'4 g'4~ / g'4 | g'4 g'4 |final" }
  T.equal(lines(s, 100), "4 3", "a manual break under a tie")
  T.equal(lines(score { "g'4 g'4~ | / g'4 | / g'4 g'4 |final" }, 100), "2 1 2", "two manual breaks that leave a tied note alone")
  T.equal(lines(score { "g'4 g'4~ | /- g'4 |final" }, 100), "2 1", "the same on the last line")
  T.equal(lines(score({ S = "g'4 g'4~ | / g'2 |final", A = "e'4 e'4 e'2", T = "c'2 c'2", B = "c2 c2" }, four), 100), "6 4", "a manual break on four staves")
  -- a measure is not divided to keep a tied note in company: that would cost more
  s = score { "g'8 a'8 g'8 a'8 g'8 a'8 g'8 a'8 | g'8 a'8 g'8 a'8 g'8 a'8 g'4~ | g'1 |final" }
  T.equal(lines(s, 24), "8 7 1", "measures stay whole")
end
T.equal(("%d %d %d"):format(d.break_tie, d.tie_alone, d.break_mid_measure), "100 2500 5000", "the costs")
-- so the other lines are as they would be without the tie
for _, case in ipairs {
  { "one voice", { "g'4 a'4 b'4 a'4 | g'2 g'2 | g'8 a'8 b'8 a'8 g'4 g'4 | g'1 | a'2 g'2~ | / g'2 a'2 |final" } },
  { "four staves", { S = "g'4 a'4 b'4 a'4 | g'2 g'2 | g'8 a'8 b'8 a'8 g'4 g'4 | g'1 | a'2 g'2~ | / g'2 a'2 |final", A = "e'1 e'1 e'1 e'1 e'1 e'1",
    T = "c'1 c'1 c'1 c'1 c'1 c'1", B = "c1 c1 c1 c1 c1 c1" }, four },
} do
  local s = score(case[2], case[3])
  for width = 30, 90, case[3] and 4 or 1 do
    if engrave(s, width) then
      T.equal(lines(s, width, { break_tie = 1e5 }), (lines(s, width, { break_tie = 0 })), ("%s, width %d: a manual break costs nothing"):format(case[1], width))
    end
  end
end

-- 5. A tie costs something also where no note is left alone, in any voice, also if another
-- one is not tied there
for _, case in ipairs {
  { "one voice", { "g'4 a'4 g'4 a'4 | g'4 a'4 g'4 a'4~ | a'4 g'4 a'4 g'4 | g'4 a'4 g'4 a'4 |final" } },
  { "the bass of four staves", { S = "g'2 a'2 | g'2 a'2 | g'2 a'2 | g'2 a'2 |final", A = "e'1 e'1 e'1 e'1", T = "c'1 c'1 c'1 c'1",
    B = "c4 d4 c4 d4 c4 d4 c4 d4~ d4 c4 d4 c4 d4 c4 d4 c4" }, four },
  { "the soprano of four staves", { S = "c'4 d'4 c'4 d'4 | c'4 d'4 c'4 d'4~ | d'4 c'4 d'4 c'4 | d'4 c'4 d'4 c'4 |final", A = "e'1 e'1 e'1 e'1", T = "c'1 c'1 c'1 c'1",
    B = "c2 d2 c2 d2 c2 d2 c2 d2" }, four },
  { "some notes of a chord", { "g'4 a'4 g'4 a'4 | g'4 a'4 g'4 <c'~_a'>4 | <c'_g'>4 g'4 a'4 g'4 | g'4 a'4 g'4 a'4 |final" } },
} do
  local s, fewer = score(case[2], case[3]), 0
  for width = 40, 110, case[3] and 5 or 2 do
    local before, after = engrave(s, width, free_of_cost), engrave(s, width)
    if before then
      local cuts, kept = count(s, before), count(s, after)
      T.check(kept <= cuts, ("%s, width %d: not more cut ties"):format(case[1], width))
      if kept < cuts then fewer = fewer + 1 end
      -- notes begin on every line, so the second cost has nothing to do
      T.equal(lines(s, width, { tie_alone = 1e5 }), (lines(s, width, { tie_alone = 0 })), ("%s, width %d: the cost of a note alone"):format(case[1], width))
    end
  end
  T.check(fewer > 0, case[1] .. ": some widths have fewer cut ties")
end

-- A line that begins with a repeat has a copy of the note after it, with its accidental
-- printed again. That note begins as it does elsewhere.
for _, bar in ipairs { "repeat-start", "repeat-both" } do
  for _, case in ipairs { { "<fis'~_a'>2", "<fis'_b'>1" }, { "<f'~_a'>2", "<f'_b'>1" } } do
    local s = score { ("g'4 a'4 g'4 a'4 | b'4 a'4 %s |%s %s |final"):format(case[1], bar, case[2]) }
    for width = 16, 60 do
      if engrave(s, width) then
        T.equal(lines(s, width, { tie_alone = 1e5 }), (lines(s, width, { tie_alone = 0 })), ("%s %s, width %d: a chord that begins"):format(bar, case[2], width))
      end
    end
  end
  local s, was = score { ("g'2 g'2 | g'8 a'8 b'8 a'8 g'8 a'8 fis'4~ |%s fis'1 |final"):format(bar) }, 0
  for width = 32, 60 do -- narrower lines have no room for the last two measures together
    if engrave(s, width) then
      was = was + select(2, count(s, engrave(s, width, { tie_alone = 0 })))
      T.equal(select(2, count(s, engrave(s, width))), 0, ("%s, width %d: a tied note alone"):format(bar, width))
    end
  end
  T.check(was > 0, bar .. ": a note would be alone without the second cost")
  -- the copy also has what comes after it on its line, here the custos
  local custodes = 0
  for _, op in ipairs(assert(engrave(score { ("g'4 a'4 fis'2~ |%s / fis'8 / g'8 a'4 g'2 |final"):format(bar) }, 40, nil, { custos = true }))[2].ops) do
    if op.role == "custos" then custodes = custodes + 1 end
  end
  T.equal(custodes, 1, bar .. ": the custos after a note with its accidental printed again")
  -- a bar after the repeat: the line ends at the repeat, and the cost is there
  local _, _, columns = engrave(score { ("g'2 g'2~ |%s |invisible g'1 |final"):format(bar) }, 60)
  local places = {}
  for k, column in ipairs(columns) do if column.cuts_tie then places[#places + 1] = k .. " " .. tostring(column.penalty) end end
  T.equal(table.concat(places, ", "), "3 0", bar .. ": the place where a break cuts the tie")
end

-- 6. Nothing changes without a tie, or in free chant, where the organ can have ties
do
  local function same(s, what, extra)
    for width = 30, 110, 8 do
      local before, after = engrave(s, width, free_of_cost, extra), engrave(s, width, { break_tie = 1e5, tie_alone = 1e5 }, extra)
      T.equal(after and #after, before and #before, what .. ": lines")
      local a, b = before and places(before) or {}, after and places(after) or {}
      for id, i in pairs(a) do T.equal(b[id], i, ("%s, width %d: the line of %s"):format(what, width, id)) end
    end
  end
  same(score { (single[1]:gsub("~", "")) }, "no tie")
  -- a last line with nothing but rests begins with no tied note
  same(score { "g'2 g'2 | g'8 a'8 b'8 a'8 g'8 a'8 g'4 | r1 |final" }, "a measure of rests")
  same(score({ S = "g'2 g'2 | g'8 a'8 b'8 a'8 g'8 a'8 g'4 | r1 |final", A = "e'1 e'1 r1", T = "c'1 c'1 r1", B = "c1 c1 r1" }, four), "a measure of rests on four staves")
  same(score({ S = "g' a' |maior g' a' |minor b' |minima a' g' a' |finalis g' a' g'", A = "<c'_e'>*2~ <c'_e'>*2~ <c'_e'>~ <c'_e'>*3~ <c'_e'>*3",
    B = "c*4~ c~ c*3~ c*3" }, organ, "free"), "free chant with an organ")
end

-- 7. A cut tie goes on to the bar at the end of the line if it is then at most
-- cut_tie_reach long, 0.1 before the bar. Otherwise it is 1.8 long.
do
  local function tie_at_end(s, width, metrics)
    local system, tie, bar = assert(engrave(s, width, metrics))[1]
    for _, op in ipairs(system.ops) do
      if op.role == "tie" then tie = op elseif op.role == "bar" then bar = op end
    end
    return tie.outer[7] - tie.outer[1], bar.x1 - tie.outer[7]
  end
  T.equal(d.cut_tie_reach, 6, "the longest cut tie that reaches a bar")
  local lengths = { bar = 0, short = 0 }
  for _, case in ipairs {
    { "a note", "a'4 %s~ | / %s", "a'2" }, { "a chord", "a'4 %s~ | / %s", "<f'_a'>2" }, { "a whole note", "%s~ | / %s", "a'1" },
  } do
    local s = score { (case[2]:gsub("%%s", case[3])) }
    for width = 14, 40, 0.5 do
      if engrave(s, width) then
        local length, white = tie_at_end(s, width)
        if white < 0.2 then
          lengths.bar = math.max(lengths.bar, length)
          T.near(white, 0.1, 0.02, ("%s, width %.1f: before the bar"):format(case[1], width))
        else
          lengths.short = lengths.short + 1
          T.near(length, 1.8, 0.03, ("%s, width %.1f: a tie that does not reach the bar"):format(case[1], width))
          T.check(length + white - 0.1 > 6 - 0.02, ("%s, width %.1f: the bar is too far"):format(case[1], width))
        end
      end
    end
  end
  T.check(lengths.bar > 5.4 and lengths.bar <= 6.02, "the longest one: " .. lengths.bar)
  T.check(lengths.short > 5, "some do not reach the bar")
  local s = score { "a'4 a'1~ | /- a'1" }
  local length, white = tie_at_end(s, 60)
  T.check(length > 3.5 and white < 0.12, "a whole note at natural distances reaches its bar")
  length, white = tie_at_end(s, 60, { cut_tie_reach = 2.4 })
  T.check(length < 1.83 and white > 1, "but not with the earlier limit")
  -- the bar can be of another voice of the staff
  s = score({ S = "a'4 a'2~ | /- a'4", A = "e'4 e'2 e'4", T = "c'2. c'4", B = "c2. c4" }, satb)
  length, white = tie_at_end(s, 60)
  T.check(length > 1.9 and white < 0.12, "a half note on a shared staff")
end
