-- The places of bars after a recited text that goes on over an ordinary note, and of the
-- last bar of a line after the signs of a change. Run by run.lua, which gives the helpers.
local T, font = ...
local model = require("utqueant.model")
local layout = require("utqueant.layout")
local spacing = require("utqueant.spacing")
local d = layout.defaults

local function engrave(score, options)
  T.check(score:finish(), "bar places: " .. tostring(score.errors[1] and score.errors[1].message))
  local all = { font = font, width = 300, hyphens = { T.text(0.5), T.text(0.5), T.text(0.5) } }
  for k, v in pairs(options or {}) do all[k] = v end
  return layout.score(score, all)
end

-- One text from a reciting note to the last of `over` ordinary notes, then bars and a note.
-- wide: the text; under: that of a text under the first bar, in the stanza `stanza`; second: that of a syllable of
-- the last ordinary note in the second stanza; after: that of the next syllable
local function held(wide, options)
  options = options or {}
  local score = model.new()
  score:add_note { id = "r", text = "a'", role = "recite" }
  for i = 1, options.over or 1 do score:add_note { id = "n" .. i, text = "g'" } end
  local last = "n" .. (options.over or 1)
  score:add_syllable { note = "r", last = last, text = T.text(wide) }
  if options.second then
    score:add_syllable { note = "r", stanza = 2, text = T.text(1) }
    score:add_syllable { note = last, stanza = 2, text = T.text(options.second) }
  end
  for i, kind in ipairs(options.bars or { "minor" }) do
    local bar = score:add_bar { type = kind }
    if options.under and i == 1 then score:add_syllable { bar = bar.id, stanza = options.stanza, text = T.text(options.under) } end
  end
  score:add_note { id = "z", text = options.pitch or "g'" }
  score:add_syllable { note = "z", text = T.text(options.after or 1) }
  if options.stanza then score:add_syllable { note = "z", stanza = options.stanza, text = T.text(1) } end
  return select(3, engrave(score))
end

do
  local passing, short = 0, 0
  for _, options in ipairs {
    {}, { after = 7 }, { pitch = "ges'" }, { under = 0.6 }, { under = 6, after = 7 }, { over = 3 },
    { bars = { "repeat-end", "repeat-start" } }, { bars = { "minor", "virgula" }, under = 0.6, after = 5 }, { second = 1 },
    { under = 0.6, stanza = 2 }, { bars = { "minor", "virgula" }, under = 0.6, stanza = 2 },
  } do
    for wide = 0.5, 24, 0.5 do
      local cols = held(wide, options)
      local n = (options.over or 1) + 1 -- the last ordinary note; then the bars and the next note
      local bare = {} -- the same columns as if nothing was recited
      for k, column in ipairs(cols) do
        local lanes = {}
        for lane, extent in pairs(column.lanes) do if type(lane) == "number" or not lane:find("recited", 1, true) then lanes[lane] = extent end end
        bare[k] = setmetatable({ lanes = lanes, recited = false, held = false }, { __index = column })
      end
      local first, final, after = cols[n + 1], cols[#cols - 1], cols[#cols]
      local before, decided
      for _, s in ipairs { 0, 0.3, 1, 2, 6 } do
        local label = ("a text of %.1f over %d ordinary notes, s = %.1f"):format(wide, n - 1, s)
        local xs, width = spacing.place(cols, 1, #cols, s, cols[1].starts)
        T.check(not before or width >= before - 1e-9, label .. ": a line gets narrower")
        before = width
        local finish = xs[1] - cols[1].half + wide
        local edge = xs[n] + cols[n].ink
        local left = xs[n + 1] - first.left - math.max(finish, edge)
        T.check(xs[n + 1] - first.left - finish > 1 - 1e-6, label .. ": the bar is near the text or over it")
        if s == 0 then decided = finish > edge + 1e-6 end -- at the least distance between the notes
        if decided then
          passing = passing + 1
          T.check(xs.placed[n + 1], label .. ": the bar has its place")
          local starts = math.max(after.left, after.lanes[1].left)
          local right = xs[#cols] - starts - xs[#cols - 1] - final.right
          T.check(right > 1 - 1e-6, label .. ": the bar is near the next syllable")
          if s == 0 then T.near(left, right, 1e-6, label .. ": in the middle") end
          T.check(left > right - 1e-6, label .. ": nearer to the text than to what follows")
        else
          short = short + 1
          if finish <= edge - 0.5 then -- nothing changes
            local others = spacing.place(bare, 1, #bare, s, cols[1].starts)
            for k = 1, #cols do
              local wanted = others[k]
              if first == final and xs.placed[k] and not others.placed[k] then -- where layout.lua puts it at the end
                wanted = (others[n] + cols[n].right + others[n + 2] - after.half + first.left - first.right) / 2
              end
              T.near(xs[k], wanted, 1e-9, ("%s: a short text moves column %d"):format(label, k))
            end
          end
        end
        -- the bar ends the line, and the width is known before the bar is placed
        local state = spacing.start(s, cols[1].starts)
        for k = 1, n do spacing.advance(state, cols[k]) end
        local expected = spacing.width_with(state, first)
        xs, width = spacing.place(cols, 1, n + 1, s, cols[1].starts)
        T.near(expected, width, 1e-9, label .. ": the width of a line that ends with the bar")
        T.check(xs[n + 1] - first.left - (xs[1] - cols[1].half + wide) > 1 - 1e-6, label .. ": the bar at the end of a line")
      end
    end
  end
  T.check(passing > 500 and short > 200, ("texts over ordinary notes: %d pass the note and %d do not"):format(passing, short))
end

-- Where a short text leaves the bar between the heads, the next note can be a reciting note
-- too, still of that text: a bar that ends the line keeps its distance from the edge of that note
do
  local score = model.new()
  score:add_note { id = "r", text = "a'", role = "recite" }
  score:add_note { id = "n", text = "g'" }
  score:add_bar { type = "minor" }
  score:add_note { id = "z", text = "g'", role = "recite" }
  score:add_syllable { note = "r", last = "z", text = T.text(1) }
  score:add_bar { type = "minor" }
  score:add_note { id = "y", text = "g'" }
  local cols = select(3, engrave(score))
  for _, s in ipairs { 0, 0.3, 1 } do
    local xs = spacing.place(cols, 1, 5, s, cols[1].starts)
    T.check(xs[5] - cols[5].left - xs[4] - cols[4].ink > d.recite_pad - 1e-6, ("s = %.1f: the bar after the edge of a second reciting note"):format(s))
  end
end

-- A text over a reciting note, an ordinary one and a second reciting note: the bar after it
-- is in the middle between the end of the text, or the edge of the last note, and the next note
for _, wide in ipairs { 1, 5, 12, 20 } do
  local score = model.new()
  score:add_note { id = "r", text = "a'", role = "recite" }
  score:add_note { id = "n", text = "g'" }
  score:add_note { id = "z", text = "g'", role = "recite" }
  score:add_syllable { note = "r", last = "z", text = T.text(wide) }
  score:add_bar { type = "minor" }
  score:add_note { id = "y", text = "g'" }
  score:add_syllable { note = "y", text = T.text(7) }
  local cols = select(3, engrave(score))
  local xs = spacing.place(cols, 1, 5, 0, cols[1].starts)
  local finish = math.max(xs[1] - cols[1].half + wide, xs[3] + cols[3].ink)
  local left, right = xs[4] - cols[4].left - finish, xs[5] - cols[5].lanes[1].left - xs[4] - cols[4].right
  T.near(left, right, 1e-6, ("a text of %d up to a second reciting note: the bar in the middle"):format(wide))
  T.check(left > d.recite_pad - 1e-6, ("a text of %d up to a second reciting note: 1.0 after it"):format(wide))
end

-- The last bar of a line is 1.0 from the signs before it, also where a wide mark or text on
-- an earlier bar, or the syllable before the bars, reaches the margin
for _, case in ipairs {
  { "a mark", mark = 14 }, { "a text", text = 14 }, { "a syllable", syllable = 12 }, { "a wide syllable", syllable = 24 }, { "nothing wide" },
  { "a mark over a maior", kind = "maior", mark = 14 }, { "a wider mark over a maior", kind = "maior", mark = 22 },
  { "a text under a maior", kind = "maior", text = 14 }, { "a maior", kind = "maior" }, { "a mark over a minima", kind = "minima", mark = 14 },
  { "a mark, with a clef too", mark = 14, clef = true }, { "a mark of the last bar", last = 14 },
} do
  for _, options in ipairs { { ragged_last = false }, { ragged_last = true } } do
    for width = 30, 60, 5 do
      local score = model.new()
      score:add_shorthand { notes = "g'", text = T.text(1) }
      score:add_shorthand { notes = "g'", text = T.text(case.syllable or 1) }
      score:add_bar { id = "a", type = case.kind or "repeat-end" }
      if case.mark then score:add_mark { bar = "a", side = "above", text = T.text(case.mark) } end
      if case.text then score:add_syllable { bar = "a", text = T.text(case.text) } end
      if case.clef then score:set_clef("bass") end
      score:set_key(2)
      score:add_bar { id = "b", type = "repeat-start" }
      if case.last then score:add_mark { bar = "b", side = "above", text = T.text(case.last) } end
      local systems = engrave(score, { width = width, ragged_last = options.ragged_last })
      local system = systems[#systems]
      local name = ("%s, width %d, ragged %s"):format(case[1], width, tostring(options.ragged_last))
      local stroke, signs, first, before, edge = math.huge, 0, math.huge, 0, 0
      for _, op in ipairs(system.ops) do
        if op.id == "b" and op.role == "bar" then stroke = math.min(stroke, op.x1) end
        if op.id == "a" and op.role == "bar" then before = math.max(before, op.x2) end
        if op.role == "key-change" then
          first, signs = math.min(first, op.x + font:box(op.name).left), math.max(signs, op.x + font:box(op.name).right)
        end
        if op.x2 then edge = math.max(edge, op.x2) end
        if op.role == "mark" or op.role == "syllable" then edge = math.max(edge, op.x + op.text.width) end
      end
      T.near(stroke - signs, d.sign_repeat, 1e-6, name .. ": the last bar after the signs")
      T.near(first - before, case.kind == "minima" and d.small_bar_key or d.bar_key, 1e-6, name .. ": the signs after the bar before them")
      T.check(edge <= system.width + 1e-6, name .. ": inside the margin")
      if not case.mark and not case.text and not case.last and not options.ragged_last then
        local last = 0
        for _, op in ipairs(system.ops) do if op.id == "b" and op.role == "repeat-dot" then last = math.max(last, op.x + font:box(op.name).right) end end
        T.near(last, system.width, 1e-6, name .. ": the last bar at the margin")
      end
    end
  end
end

-- On a line that begins with the second part of a divided repeat, nothing is recited before
-- it: the line is the same as if the text before the bars were that of an ordinary note.
do
  local lines = 0
  local function second_line(role, over, wide, bars, options)
    local score = model.new()
    score:add_note { id = "r", text = "a'", role = role }
    if over then score:add_note { id = "n", text = "g'" } end
    score:add_syllable { note = "r", last = over and "n" or "r", text = T.text(wide) }
    for i, kind in ipairs(bars) do
      if kind == "key" then
        score:set_key(2)
      else
        local bar = score:add_bar { type = kind }
        if options.under and i == #bars then score:add_syllable { bar = bar.id, text = T.text(0.6) } end
      end
    end
    score:add_break {}
    score:add_note { id = "z", text = "g'", role = options.next }
    score:add_syllable { note = "z", text = T.text(options.after) }
    if options.final then score:add_bar { type = "maior" } end
    score:add_note { id = "y", text = "g'" }
    score:add_syllable { note = "y", text = T.text(1) }
    local systems = engrave(score, { width = 60, ragged_last = not options.justified })
    if not T.check(systems and #systems == 2, "divided repeat: two lines") then return {} end
    return systems[2].ops
  end
  for _, bars in ipairs {
    { "repeat-start" }, { "repeat-both" }, { "minimis", "repeat-start", "minimis" }, { "repeat-both", "virgula" },
    { "repeat-start", "invisible" }, { "repeat-start", "minimis", "minima" }, { "repeat-end", "key", "repeat-start", "minimis" },
  } do
    for _, options in ipairs {
      { after = 1 }, { after = 7 }, { after = 7, justified = true }, { after = 7, under = true },
      { after = 1, next = "recite", final = true }, { after = 9, next = "recite", final = true },
    } do
      for _, over in ipairs { false, true } do
        for _, wide in ipairs { 1, 12 } do
          local label = ("after a divided %s, next syllable %d, over %s, text %d"):format(table.concat(bars, ", "), options.after, tostring(over), wide)
          local found, wanted = second_line("recite", over, wide, bars, options), second_line(nil, over, wide, bars, options)
          T.equal(#found, #wanted, label .. ": objects")
          for i, op in ipairs(found) do
            for _, key in ipairs { "x", "x1", "x2" } do
              if op[key] then T.near(op[key], (wanted[i] or {})[key] or math.huge, 1e-9, ("%s: %s of a %s"):format(label, key, tostring(op.role))) end
            end
          end
          lines = lines + 1
        end
      end
    end
  end
  T.equal(lines, 168, "lines after a divided repeat")
end
