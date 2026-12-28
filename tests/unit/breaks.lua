-- Line breaks that the user asks for. Run by run.lua, which gives the helpers.
local T, font = ...
local model = require("utqueant.model")
local layout = require("utqueant.layout")
local breaking = require("utqueant.breaking")

-- music: "n" is a note, "n:x" one of the group x, "|name" a bar, "key=1" a change, "z" a
-- line break and "Z" one that does not stretch the line
local function read(music, lyrics)
  local score, count = model.new(), 0
  for item in music:gmatch("%S+") do
    if item:sub(1, 1) == "n" then
      count = count + 1
      score:add_note { id = "n" .. count, text = "g'", neume = item:match(":(.+)") }
      if lyrics then score:add_syllable { note = "n" .. count, text = T.text(lyrics) } end
    elseif item == "z" then score:add_break { origin = "z" }
    elseif item == "Z" then score:add_break { justify = "false" }
    elseif item:sub(1, 1) == "|" then score:add_bar { type = item:sub(2) }
    else score:set_key(item:match("=(.+)"), {}) end
  end
  return score, score:finish()
end

-- The notes of each line; "~" after those of a line that is not stretched
local function lines(music, options)
  options = options or {}
  local lyrics = options.lyrics
  if lyrics == nil then lyrics = 2 end
  local score, good = read(music, lyrics)
  T.check(good, music .. ": " .. tostring(score.errors[1] and score.errors[1].message))
  local width = options.width or 100
  local systems, problem = layout.score(score, { width = width, font = font, hyphens = { T.text(0.5) }, ragged_last = options.ragged_last })
  if not systems then return problem.message end
  local out = {}
  for i, system in ipairs(systems) do
    local notes = 0
    for _, op in ipairs(system.ops) do if op.role == "note" then notes = notes + 1 end end
    out[i] = notes .. (system.width < width - 1e-6 and "~" or "")
  end
  return table.concat(out, " "), systems, score
end
local function check(music, expected, options) return T.equal(lines(music, options), expected, music) end

check("n n n n", "4~")
check("n z n n n", "1 3~")
check("n n z n z n", "2 1 1~")
check("n n Z n n", "2~ 2~")
check("n n Z n n", "2~ 2", { ragged_last = false })
check("n n z z n", "2 1~")
check("n n z Z n", "2~ 1~") -- the last one counts
check("n n Z z n", "2 1~")
-- bars stay with the note before them, whatever the order
for _, music in ipairs { "n n |maior z n", "n n z |maior n", "n n |minima z |maior n", "n n key=1 z |maior n", "n n z key=1 n", "n n |repeat-end z n",
  "n n z |repeat-start n", "n n |repeat-start z n", "n n |maior |repeat-start z n", "n n z |repeat-both n", "n n |invisible z n" } do
  check(music, "2 1~")
end
check("|maior z n n", "2~")
check("n n |maior z", "2~")
check("n:x n:x z n:x", "2 1~", { lyrics = false })
-- the other breaks stay as they are, and a line that is too wide does too
check("n n n n z n n n n", "2 2 2 2", { width = 21, lyrics = 5, ragged_last = false })
do -- a line without notes would be an error of the music between two breaks
  local message = lines("n n z n", { width = 9, lyrics = 8 })
  T.check(message:find("the music from here to the next break needs", 1, true), "a line that does not fit: " .. message)
end

-- the model
local function messages(list)
  local out = {}
  for i, item in ipairs(list) do out[i] = item.message end
  return table.concat(out, "; ")
end
for music, wanted in pairs {
  ["z n n"] = "the line break 'auto-1' has no effect: there is no note before it",
  ["n z"] = "there is no note after it", ["n z |finalis"] = "there is no note after it", ["|maior z n"] = "there is no note before it",
  ["n z n"] = "", ["n |maior z z n"] = "",
} do
  local score, good = read(music)
  local found = messages(score.warnings)
  T.check(good, music .. ": a break without effect is no error")
  if wanted == "" then T.equal(found, "", music) else T.check(found:find(wanted:gsub("^.-has", "has"), 1, true), music .. ": " .. found) end
end
do
  local score = read("n Z n z n")
  local events = score:describe().voices[1].events
  T.equal(events[2].kind .. tostring(events[2].justify) .. events[4].kind .. tostring(events[4].justify), "breakfalsebreaktrue", "breaks in the report")
  for _, case in ipairs {
    { { justify = "maybe" }, "justify= must be true or false in a line break, not 'maybe'" },
    { { id = "a" }, "identifier 'a' is already used" },
    { { voice = "x" }, "there is no voice with the identifier 'x'" },
  } do
    score = model.new()
    score:add_note { id = "a", text = "g'" }
    score:add_break(case[1])
    T.check(messages(score.errors):find(case[2], 1, true), case[2] .. ", got " .. messages(score.errors))
  end
  -- it divides neither a group nor a syllable, unlike a bar
  score = model.new()
  score:add_note { id = "a", text = "g'", neume = "x" }
  score:add_break {}
  score:add_note { id = "b", text = "g'", neume = "x" }
  score:add_syllable { note = "a", last = "b", text = T.text(1) }
  T.check(score:finish(), "a break inside a group")
  -- so a group cannot go on from one syllable to the next over it
  score = model.new()
  score:add_note { id = "a", text = "g'", neume = "x" }
  score:add_break {}
  score:add_note { id = "b", text = "g'", neume = "x" }
  for _, note in ipairs { "a", "b" } do score:add_syllable { note = note, text = T.text(1) } end
  T.check(not score:finish() and messages(score.errors):find("the neume 'x' crosses a syllable", 1, true), "a group that crosses a syllable at a break")
end

-- An invisible bar with a text costs what the end of a word costs, a visible one before
-- it decides, and without a text nothing changes. Columns: the cost at the last bar.
do
  local function cost(bars, forced)
    local score = model.new()
    score:add_note { id = "a", text = "g'" }
    score:add_syllable { note = "a", text = T.text(1) }
    for i, name in ipairs(bars) do
      local text = name:match("^(.*)%+$")
      score:add_bar { id = "b" .. i, type = text or name }
      if text then score:add_syllable { bar = "b" .. i, text = T.text(1) } end
    end
    if forced then score:add_break {} end
    score:add_note { id = "z", text = "g'" }
    score:add_syllable { note = "z", text = T.text(1) }
    T.check(score:finish(), table.concat(bars, " "))
    local _, _, columns = layout.score(score, { width = 100, font = font, hyphens = { T.text(0.5) } })
    return columns[#bars + 1].penalty, columns[1].penalty
  end
  local word = layout.defaults.break_word
  for _, case in ipairs {
    { { "invisible+" }, word }, { { "invisible" }, 0 }, { { "maior+" }, 0 }, { { "minima+" }, 60 },
    { { "minima", "invisible+" }, 60 }, { { "maior", "invisible+" }, 0 }, { { "invisible+", "minor" }, 20 }, { { "invisible+", "maior" }, 0 },
    { { "invisible+", "invisible" }, word }, { { "invisible+", "minima", "invisible" }, 60 }, { { "minima", "invisible+", "invisible" }, 60 }, { { "minima+", "invisible" }, 0 }, { { "minima", "invisible" }, 0 },
  } do
    T.equal(cost(case[1]), case[2], "the cost of a break after " .. table.concat(case[1], " "))
  end
  -- so a line that would end at a finalis there does not end at an invisible bar
  local function first_line(bar)
    local score = model.new()
    for i = 1, 8 do
      score:add_shorthand { notes = "g'", text = T.text(2) }
      if i == 3 then score:add_bar { type = "maior" } end
      if i == 4 then
        score:add_bar { id = "t", type = bar }
        score:add_syllable { bar = "t", text = T.text(2) }
      end
    end
    score:finish()
    local count = 0
    for _, op in ipairs(layout.score(score, { width = 30, font = font, hyphens = { T.text(0.5) } })[1].ops) do
      if op.role == "note" then count = count + 1 end
    end
    return count
  end
  T.equal(first_line("finalis"), 4, "a line ends at a finalis")
  T.check(first_line("invisible") ~= 4, "a line does not prefer to end at an invisible bar with a text")
  T.equal(lines("n |invisible z n"), "1 1~", "a forced break at an invisible bar")
end

-- The choice of lines is the best one that has the breaks: all the others are tried
do
  local starts = { staff = 4 }
  local seed = 11
  local function random() seed = (seed * 16807) % 2147483647 return seed / 2147483647 end
  local function cost_of(cols, mask, options)
    local n, first, cost = #cols, 1, 0
    for k = 1, n do
      local ends = (mask >> (k - 1)) & 1 == 1
      if k < n and cols[k].forced and not ends then return math.huge end
      if k == n or ends then
        local part = {}
        for j = first, k do part[#part + 1] = setmetatable({ penalty = false, forced = false }, { __index = cols[j] }) end
        local ragged = k == n or cols[k].forced and cols[k].ragged or false
        local line = breaking.choose(part, { target = options.target, starts = starts, ragged_last = ragged })
        if not line then return math.huge end
        cost = cost + (math.sqrt(line.cost) + ((k == n or cols[k].forced) and 0 or cols[k].penalty)) ^ 2
        first = k + 1
      end
    end
    return cost
  end
  for trial = 1, 40 do
    local cols, forced = {}, {}
    for i = 1, 9 do
      local w = 1 + random() * 5
      cols[i] = { body = i > 1 and 1.18 or 0, gap = i > 1 and 1.6 or 0, penalty = random() * 200,
        lanes = { staff = { left = 0.59, right = 0.59, pad = 0.4 }, { left = w / 2, right = w / 2, pad = 0.5 } } }
      if i < 9 and random() < 0.25 then cols[i].forced, cols[i].ragged, forced[i] = true, random() < 0.5 or nil, true end
    end
    local options = { target = 22, starts = starts }
    local chosen, best = breaking.choose(cols, options), math.huge
    for mask = 0, 2 ^ 8 - 1 do best = math.min(best, cost_of(cols, mask, options)) end
    T.near(chosen.cost, best, 1e-6 * best, "the best lines with forced breaks, trial " .. trial)
    local ends = {}
    for _, line in ipairs(chosen) do ends[line[2]] = line end
    for i in pairs(forced) do T.check(ends[i] and ends[i].ragged == (cols[i].ragged or false), "a forced break is there, trial " .. trial) end
  end
end
