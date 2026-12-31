-- Common breaks, uneven lengths, repeat variants and bar spans.
local T, font = ...
local model = require("utqueant.model")
local layout = require("utqueant.layout")
local function four(meter)
  local s = model.new { mode = "measured" }
  for i = 1, 4 do
    s:add_staff { id = "p" .. i, meter = meter }
    s:add_voice { id = "v" .. i }
  end
  return s
end
local function engrave(s, width)
  T.check(s:finish(), "valid measured voices")
  return layout.score(s, { width = width or 80, font = font, system_sign = "none", repeat_lyrics = "false" })
end
for _, kind in ipairs { "c'2", "r2", "tuplet" } do
  local s = four()
  s:add_note { text = "a'4", voice = "v1" }
  s:add_break { voice = "v1", id = "cut" }
  s:add_note { text = "b'4", voice = "v1" }
  if kind == "tuplet" then
    s:begin_tuplet("2/1")
    for i = 1, 2 do s:add_note { text = "c'2", voice = "v2" } end
    s:end_tuplet()
  else
    s:add_note { text = kind, voice = "v2" }
  end
  local result, err = engrave(s)
  T.check(not result and err.message:find("'cut' at 1/4 would cut a note, rest or tuplet in voice 'v2'", 1, true),
    "manual break refused inside " .. kind)
end
do
  local s = four()
  s:add_voice { id = "extra", staff = "p2" }
  s:add_note { text = "d'4" }
  local res, err = engrave(s)
  T.check(not res and err.message:find("one voice per staff"), "two voices on the same staff refused")
end
do
  local s = four()
  s:add_note { text = "e'2", voice = "v2" }
  s:add_note { text = "f'2", voice = "v1" }
  s:add_bar { type = "repeat-both", voice = "v1", span = "group", id = "split" }
  s:add_break { voice = "v1", justify = "false" }
  s:add_note { text = "a'2", voice = "v1" }
  local lines = assert(engrave(s))
  T.equal(#lines, 2, "manual break with two empty parts")
  for i, line in ipairs(lines) do
    local n, clefs, bars = 0, 0, 0
    T.check(line.width < 80, "ragged common line")
    for _, op in ipairs(line.ops) do
      if op.role == "note" then n = n + 1 end
      if op.name == "gClef" then clefs = clefs + 1 end
      if op.id == "split" and op.role == "bar" then bars = bars + 1 end
    end
    T.equal(n, 3 - i, "no padding after a short part")
    T.equal(clefs, 4, "four staff prefixes")
    T.equal(bars, 2, "split repeat strokes")
  end
end
do
  local s = four("4/4")
  for i = 1, 4 do
    local v = "v" .. i
    s:add_note { text = "g'1", voice = v }
    if i == 2 then s:add_bar { type = "double", span = "group", voice = v } end
    s:add_note { text = "f'1", voice = v }
  end
  local n = 0
  for _, op in ipairs(assert(engrave(s))[1].ops) do
    if op.role == "bar" then n = n + 1 end
  end
  T.equal(n, 2, "group bar covers simultaneous automatic strokes")
end
do
  local s = four()
  for i = 1, 16 do s:add_note { text = "e'16", voice = "v1" } end
  s:add_note { text = "r1", voice = "v4" }
  local lines, err = engrave(s, 18)
  T.check(not lines and err.message:find("between common breaks"), "no automatic cut through a sustained rest")
end
-- Use the same wide first text for a local bar, a crossing stroke, and
-- an anchored syllable. The latter consumes only its own height.
for _, span in ipairs { "group", "mensurstrich", "staff" } do
  for _, anchor in ipairs { "none", "direct", "simultaneous" } do
    local anchored = anchor ~= "none"
    local s = four()
    for i = 1, 4 do
      local v = "v" .. i
      s:add_note { id = "n" .. i, text = "a'4", voice = v }
      if i == (anchor == "direct" and 2 or 1) then
        s:add_bar { type = "single", span = span, voice = v, id = "middle" }
      end
      if i == 2 and anchor == "simultaneous" then
        s:add_bar { type = "single", span = "staff", voice = v, id = "localbar" }
      end
      s:add_note { id = "m" .. i, text = "a'4", voice = v }
    end
    s:add_syllable { note = "n2", text = T.text(16) }
    s:add_syllable { note = "m2", text = T.text(2) }
    local id = anchor == "simultaneous" and "localbar" or "middle"
    if anchored then s:add_syllable { bar = id, text = T.text(2) } end
    local bars, letter, left, right = {}
    for _, op in ipairs(assert(engrave(s))[1].ops) do
      if op.role == "bar" then bars[#bars + 1] = op end
      if op.bar == id then letter = op end
      if op.id == "n2" and op.role == "note" then left = op.center end
      if op.id == "m2" and op.role == "note" then right = op.center end
    end
    if anchored or span ~= "staff" then
      T.check(bars[1].x1 >= 16.9 - 1e-6, "clearance after the long syllable")
      T.near(bars[1].x1 + bars[1].x2, left + right, 1e-6, "centred bar")
    end
    if anchored then
      T.near(right, 27.8, 1e-6, "same distance as on one staff")
      T.near(letter.center, 17.9, 1e-6, "text under the bar")
      if span ~= "staff" then
        local upper, lower = math.huge, -math.huge
        for _, r in ipairs(bars) do
          if r.y1 > letter.y then upper = math.min(upper, r.y1) end
          if r.y2 < letter.y then lower = math.max(lower, r.y2) end
        end
        T.near(upper, letter.y + letter.text.height + 0.25, 1e-6, "clearance above bar text")
        T.near(lower, letter.y - letter.text.depth - 0.25, 1e-6, "clearance below bar text")
      end
    end
  end
end

-- A dotted stroke cannot fit a full dot between the staff and the
-- padded box in this deliberately narrow gap.
do
  local s = four()
  s.staves[1].clef = "bass"
  s:add_note { text = "c4", voice = "v1" }
  s:add_bar { type = "maior-dotted", voice = "v1", id = "dots", span = "mensurstrich" }
  s:add_syllable { bar = "dots", text = T.text(2) }
  T.check(s:finish(), "dotted bar with text")
  local line = assert(layout.score(s, { width = 80, font = font, system_sign = "none", repeat_lyrics = "false", metrics = { lyric_gap = 0.3 } }))[1]
  local letter
  for _, op in ipairs(line.ops) do
    if op.bar == "dots" then letter = op end
  end
  local highest = -math.huge
  for _, op in ipairs(line.ops) do
    if op.id == "dots" then highest = math.max(highest, op.y2) end
  end
  T.near(highest, letter.y - letter.text.depth - 0.25, 1e-6, "no dot extends into the padded gap")
end

-- The public setting is in staff spaces. Zero touches the text box,
-- and a sufficiently large gap may consume a complete segment.
do
  local s = four()
  s:add_note { text = "f'4", voice = "v1" }
  s:add_bar { type = "single", voice = "v1", id = "cross", span = "group" }
  s:add_syllable { bar = "cross", text = T.text(2) }
  T.check(s:finish(), "custom bar padding")
  local function render(value)
    return layout.score(s, { width = 80, font = font, system_sign = "none", repeat_lyrics = "false", bar_text_padding = value })
  end
  for _, value in ipairs { 0, 0.375, 100 } do
    local letter, bars = nil, {}
    for _, op in ipairs(assert(render(value))[1].ops) do
      if op.bar == "cross" then letter = op end
      if op.id == "cross" then bars[#bars + 1] = op end
    end
    if value == 100 then
      T.equal(#bars, 0, "a gap covering the entire stroke leaves no reversed segments")
    else
      T.equal(#bars, 2, "two stroke segments")
      T.near(bars[1].y1, letter.y + letter.text.height + value, 1e-6, "upper configurable padding")
      T.near(bars[2].y2, letter.y - letter.text.depth - value, 1e-6, "lower configurable padding")
    end
  end
  for _, invalid in ipairs { -1, "1pt", "", "wide", math.huge, 0/0 } do
    local result, err = render(invalid)
    T.check(not result and err.message:find("bar-text-padding", 1, true), "invalid padding " .. tostring(invalid))
  end
end
