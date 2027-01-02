-- Random music for two voices on one staff, laid out with a real font: on the only staff of a
-- score, and on one or both staves of an organ below a voice.
-- Two voices alone must look like the upper staff of four voices on two staves, if both staves
-- have the same music. In all formations what begins together stands together, the accidentals
-- give every note its pitch, no bar is printed twice, and nothing overlaps.
-- Usage: texlua tests/geometry/shared_staff_random.lua font [first seed] [count]
-- To repeat a failure, give its seed and 1.
local P = dofile((os.getenv("UTQUEANT_ROOT") or ".") .. "/tests/pdf.lua")
local T = dofile(P.root .. "/tests/lib.lua")
local clear = assert(loadfile(P.root .. "/tests/clear.lua"))(P)
local smufl = require("utqueant.smufl")
local keys = require("utqueant.keys")
local bars = require("utqueant.bars")
local model = require("utqueant.model")
local layout = require("utqueant.layout")
local name, first, count = arg[1], tonumber(arg[2] or 1), tonumber(arg[3] or 250)
kpse.set_program_name("luatex")
local font
for _, file in ipairs(smufl.metadata_names(name)) do
  local path = not font and kpse.find_file(file, "tex")
  if path then font = smufl.from_metadata(T.read(path)) end
end
local stem = font.defaults.stemThickness

local random = math.random
local function pick(list) return list[random(#list)] end
local function chance(p) return random() < p end
local letters = { "c", "d", "e", "f", "g", "a", "b" }
local function spell(step, alter) return letters[step % 7 + 1] .. alter .. ("'"):rep(step // 7 - 3) .. (","):rep(3 - step // 7) end

-- The rhythms of a measure; t begins a triplet of three notes, r is a rest
local rhythms = {
  ["4/4"] = { "1", "2 2", "4 4 4 4", "2. 4", "4. 8 2", "8 8 4 4 8 8", "r4 4 2", "r1", "2 r2", "4 2 4", "t4 4 4 2", "8. 16 8 8 r4 4", "r2 r4 4", "2 8 r8 4" },
  ["3/4"] = { "2.", "2 4", "4 4 4", "4. 8 4", "8 8 8 8 8 8", "r2.", "4 r2", "t8 8 8 2", "r4 2", "8 4. 4" },
  ["6/8"] = { "2.", "4. 4.", "4 8 4 8", "8 8 8 8 8 8", "r4. 4.", "r2.", "4. r8 8 8", "16 16 8 8 4." },
}
local pickups = { ["4/4"] = { "4", "r4", "8 8" }, ["3/4"] = { "4", "r4", "8 8" }, ["6/8"] = { "8", "r8", "16 16" } }

-- What all voices have in common: per measure, its meter, and a change or a break before it
local function plan(formation)
  local kinds = { "4/4", "3/4", "6/8" }
  local out = { meter = pick(kinds), key = random(-4, 4), pickup = chance(0.3), formation = formation }
  local current = out.meter
  for m = 1, random(2, 6) do
    local measure = {}
    if m > 1 then
      if chance(0.08) then measure.key = random(-4, 4) end
      if chance(0.06) then current, measure.meter = pick(kinds), true end
      if chance(0.05) then measure.clef = pick { "treble", "alto", "bass" } end
      measure.shut = chance(0.1) and pick { "double", "minima", "finalis", "maior", "repeat-end", "repeat-start" } or nil
      measure.broken = chance(0.08)
      -- a bar that one voice of the organ has instead of the one it would get
      measure.hand = chance(0.06) and { pick { "right1", "right2", "left1", "left2" }, pick { "double", "minima", "invisible", "single" }, pick { "group", "staff", "mensurstrich" } } or nil
    end
    measure.signature = current
    out[m] = measure
  end
  return out
end

-- One voice: a list of calls of the model. low, high: its range; closes: whether it has the
-- bars and line breaks that the author writes; id: of a voice of the organ.
local function part(music, low, high, closes, id)
  local list, step, tied = {}, random(low, high), nil
  local function add(item) list[#list + 1] = item end
  local function measure(rhythm)
    local left, notes = 0, {}
    for token in rhythm:gmatch("%S+") do
      local rest, length = token:sub(1, 1) == "r", token:gsub("^[rt]", "")
      if token:sub(1, 1) == "t" then add { "open" } left = 4 end
      local text = "r" .. length
      if not rest then
        if not tied then step = math.max(low, math.min(high, step + pick { 0, 0, 1, -1, 1, -1, 2, -2, 3, -4, 5, -5 })) end
        local alter = tied or pick { "", "", "", "", "", "is", "es" }
        tied = nil
        text = spell(step, alter) .. length
        if chance(0.15) then tied = alter end
      end
      local item = { "note", text = text, rest = rest, tie = tied ~= nil and not rest, side = not rest and tied and chance(0.05) and pick { "above", "below" } or nil }
      if rest and notes[#notes] then notes[#notes].tie = false end
      if rest then tied = nil end
      notes[#notes + 1] = item
      add(item)
      if left > 1 then left = left - 1 if left == 1 then add { "close" } left = 0 end end
    end
  end
  if music.pickup then measure(pick(pickups[music.meter])) end
  local ends = not closes and chance(0.1) and random(#music) -- a voice that ends before the others
  for m, item in ipairs(music) do
    if ends and m > ends then break end
    if closes and item.shut then add { "bar", item.shut, mark = chance(0.3) and random() * 5 + 1, text = chance(0.2) and random() * 4 + 1 } end
    if item.hand and item.hand[1] == id then add { "bar", item.hand[2], span = item.hand[3] } end
    if item.clef then add { "clef", item.clef } end
    if item.key then add { "key", tostring(item.key) } end
    if item.meter then add { "meter", item.signature } end
    if item.broken and closes then add { "break" } end
    measure(pick(rhythms[item.signature]))
  end
  -- a tie needs a note after it
  for i = #list, 1, -1 do
    if list[i][1] == "note" then list[i].tie = false break end
  end
  for i, item in ipairs(list) do
    if item[1] == "note" and item.tie then
      for j = i + 1, #list do
        if list[j][1] == "note" then if list[j].rest then item.tie = false end break end
      end
    end
  end
  if closes then add { "bar", "final" } end
  return list
end

-- The notes of a list with syllables, and the slurs and symbols of its voice
local function decorate(list, stanzas, symbols)
  local sung, previous = {}, nil
  for _, item in ipairs(list) do
    if item[1] == "note" and not item.rest then
      if stanzas > 0 and chance(0.75) then
        previous, item.syllables = item, {}
        for stanza = 1, stanzas do
          if chance(0.95) then item.syllables[stanza] = { width = random() * 5 + 0.5, goes_on = chance(0.4) } end
        end
        item.melisma = chance(0.4)
      elseif previous and previous.melisma then previous.last = item end
      if symbols and chance(0.3) then item.symbol = "C" end
      sung[#sung + 1] = item
    elseif item[1] == "note" then previous = nil
    end
  end
  for k = 1, #sung - 2 do
    if chance(0.05) then sung[k].slur, sung[k].slur_side = sung[k + random(1, 2)], chance(0.1) and pick { "above", "below" } or nil end
  end
end

local function play(s, voice, list, prefix)
  local number = 0
  for _, item in ipairs(list) do
    local kind = item[1]
    if kind == "note" then
      number = number + 1
      item.id = prefix .. number
      s:add_note { voice = voice, id = item.id, text = item.text, tie = item.tie and (item.side or "true") or nil }
    elseif kind == "open" then s:begin_tuplet("3/2")
    elseif kind == "close" then s:end_tuplet()
    elseif kind == "bar" then
      local bar = s:add_bar { voice = voice, type = item[2], span = item.span }
      if item.mark then s:add_mark { bar = bar.id, text = T.text(item.mark) } end
      if item.text then s:add_syllable { bar = bar.id, stanza = 1, text = T.text(item.text, { plain = "ij." }) } end
    elseif kind == "break" then s:add_break { voice = voice }
    elseif kind == "clef" then s:set_clef(item[2], { voice = voice })
    elseif kind == "key" then s:set_key(item[2], { voice = voice })
    elseif kind == "meter" then s:set_meter(item[2], { voice = voice }) end
  end
  for _, item in ipairs(list) do
    for stanza, text in pairs(item.syllables or {}) do
      s:add_syllable { note = item.id, last = (item.last or item).id, stanza = stanza, text = T.text(text.width, { continues = text.goes_on, plain = "x" }) }
    end
    if item.slur then s:add_slur { from = item.id, to = item.slur.id, side = item.slur_side } end
    if item.symbol then s:add_symbol { note = item.id, text = item.symbol, print = { width = 1.7, height = 1.8, depth = 0, source = item.symbol } } end
  end
end

local function staff(s, id, music, clef, group)
  s:add_staff { id = id, clef = clef, key = music.key ~= 0 and tostring(music.key) or nil, meter = music.meter, group = group }
  if music.pickup then s:set_partial(music.meter == "6/8" and "8" or "4") end
end

-- ---- checks ----

local kinds = {
  note = "head", rest = "head", stem = "stem", flag = "flag", beam = "beam", dot = "dot", accidental = "sign", leger = "leger",
  bar = "bar", ["repeat-dot"] = "bar", tie = "curve", slur = "curve", clef = "prefix", key = "prefix", meter = "prefix",
  ["clef-change"] = "prefix", ["key-change"] = "prefix", ["meter-change"] = "prefix", syllable = "text", hyphen = "text", extender = "text", ["chord-symbol"] = "text",
  ["tuplet-number"] = "tuplet", ["tuplet-bracket"] = "tuplet", custos = "prefix", ["custos-accidental"] = "prefix", mark = "text",
}
-- What is printed, by staff, for tests/clear.lua
local function objects(system, s)
  local items, heads = {}, {}
  for _, op in ipairs(system.ops) do
    local kind = kinds[op.role]
    if kind then
      local item = { kind = kind, staff = op.staff, voice = op.voice, role = op.role, op = op, event = op.note or (kind == "head" and op.id) or nil }
      if op.op == "text" then
        item.x1, item.x2, item.y1, item.y2 = op.x, op.x + op.text.width, op.y - op.text.depth, op.y + op.text.height
      elseif op.op == "glyph" then
        local box, scale = font:box(op.name), op.scale or 1
        item.x1, item.x2, item.y1, item.y2 = op.x + box.left * scale, op.x + box.right * scale, op.y + box.bottom * scale, op.y + box.top * scale
        item.down = op.name:find("Down") ~= nil
        item.inside = function(x, y)
          local edges = {}
          for _, side in ipairs { 1, -1 } do
            for _, strip in ipairs(font:outline(op.name, side)) do
              if x > op.x + strip.x1 * scale and x < op.x + strip.x2 * scale then edges[side] = op.y + side * strip.top * scale end
            end
          end
          return edges[1] and edges[-1] and y < edges[1] - 1e-3 and y > edges[-1] + 1e-3
        end
      elseif op.op == "curve" then
        item.points, item.event = P.points(op, 12), nil
        item.x1, item.x2, item.y1, item.y2 = op.x1, op.x2, op.bottom, op.top
      elseif op.op == "polygon" then
        item.x1, item.x2, item.y1, item.y2, item.corners = math.huge, -math.huge, math.huge, -math.huge, {}
        for i = 1, #op.points, 2 do
          local x, y = op.points[i], op.points[i + 1]
          item.corners[#item.corners + 1] = { x, y }
          item.x1, item.x2, item.y1, item.y2 = math.min(item.x1, x), math.max(item.x2, x), math.min(item.y1, y), math.max(item.y2, y)
        end
      else
        item.x1, item.x2, item.y1, item.y2 = op.x1, op.x2, op.y1, op.y2
      end
      if op.role == "note" then heads[#heads + 1] = item end
      items[#items + 1] = item
    end
  end
  local sums, middles = {}, {}
  for _, op in ipairs(system.ops) do
    if op.role == "staff" then
      local sum = sums[op.staff] or { 0, 0 }
      sums[op.staff] = { sum[1] + (op.y1 + op.y2) / 2, sum[2] + 1 }
      middles[op.staff] = sums[op.staff][1] / sums[op.staff][2]
    end
  end
  local printed = {}
  for _, head in ipairs(heads) do printed[head.event] = head end
  for _, item in ipairs(items) do
    if (item.kind == "stem" or item.kind == "flag" or item.kind == "dot") and not printed[item.event] and s.ids[item.event].kind == "note" and not s.ids[item.event].rest then
      -- the second voice of a shared head
      local note = s.ids[item.event]
      for _, head in ipairs(heads) do
        local other = s.ids[head.event]
        if head.staff == item.staff and other.time == note.time and other.pitches[1].step == note.pitches[1].step then item.event = head.event end
      end
    elseif item.kind == "sign" then
      local best
      for _, head in ipairs(heads) do
        if head.staff == item.staff and math.abs(head.op.y - item.op.y) < 1e-6 and head.x1 > item.x1 and (not best or head.x1 < best.x1) then best = head end
      end
      item.event = best and best.event
      if best then best.sign = item.op.name end
    elseif item.kind == "leger" then
      for _, head in ipairs(heads) do
        local middle = middles[item.staff]
        local y, line = head.op.y - middle, (item.y1 + item.y2) / 2 - middle
        local own = y * line > 0 and math.abs(y) > math.abs(line) - 0.1 -- on the line or beyond it
        if own and head.staff == item.staff and head.x1 < item.x2 and head.x2 > item.x1 then item.event = head.event end
      end
      if not item.event then item.kind = "prefix" end -- of a custos
    end
  end
  return items, heads, printed
end

-- Two voices that cross, or that move close to each other, can still touch in these ways, on
-- two staves as on one (docs/LIMITS.md). Nothing else may, and never on two staves.
local crossing = {}
for what in ("head leger, leger stem, flag leger, beam head, beam sign, beam dot, beam curve, beam leger, curve leger, curve flag, curve head, curve stem, curve dot, curve sign, curve curve, head sign, stem tuplet, head stem"):gmatch("[^,]+") do
  crossing[what:match("^%s*(.-)$")] = true
end
local found = {} -- how many pairs of each kind touch
local function check_ink(items, label)
  local touching = 0
  for i, a in ipairs(items) do
    for j = i + 1, #items do
      local b = items[j]
      local ok, what = true, a.kind < b.kind and a.kind .. " " .. b.kind or b.kind .. " " .. a.kind
      if a.x1 < b.x2 - 1e-3 and b.x1 < a.x2 - 1e-3 and a.y1 < b.y2 - 1e-3 and b.y1 < a.y2 - 1e-3 then
        local test = clear.rules[a.kind .. " " .. b.kind]
        if a.kind == "text" and b.kind == "text" then ok = a.role == "extender" or b.role == "extender"
        elseif a.kind == "curve" and b.kind == "curve" then ok = test(a, b, stem)
        elseif what == "head head" then ok = math.min(a.y2, b.y2) - math.max(a.y1, b.y1) <= 0.12 -- a third apart
        elseif a.kind == "bar" and b.kind == "bar" or a.event and a.event == b.event then ok = true
        elseif test then ok = test(a, b, stem) end
      end
      -- a custos only has room after the notes of its own voice
      local guide = not ok and a.staff == b.staff and a.voice ~= b.voice and (a.role:find("^custos") or b.role:find("^custos"))
      if guide then what = "custos of the other voice" end
      if not ok then
        found[what], touching = (found[what] or 0) + 1, touching + 1
        T.check((crossing[what] or guide) and a.staff == b.staff, ("%s%s (%s) and %s (%s) apart, near %.2f, %.2f")
          :format(label, a.role, a.event or a.op.id or "-", b.role, b.event or b.op.id or "-", math.max(a.x1, b.x1), math.max(a.y1, b.y1)))
      end
    end
  end
  return touching
end

-- Two strokes of bars at one place are never printed one over the other.
local function check_bars(items, label)
  for i, a in ipairs(items) do
    for j = i + 1, a.kind == "bar" and #items or 0 do
      local b = items[j]
      if b.kind == "bar" and a.x1 < b.x2 - 1e-3 and b.x1 < a.x2 - 1e-3 then
        T.check(a.y1 >= b.y2 - 1e-3 or b.y1 >= a.y2 - 1e-3, ("%stwo bars at %.2f"):format(label, a.x1))
      end
    end
  end
end

-- What begins together stands together: on each staff one of the notes and rests of a time is
-- on the common line, and the other one is to the right of it.
local function check_columns(system, s, label)
  local times = {}
  for _, op in ipairs(system.ops) do
    if op.role == "note" or op.role == "rest" then
      local at = tostring(s.ids[op.id].time)
      times[at] = times[at] or {}
      times[at][op.staff] = math.min(times[at][op.staff] or math.huge, op.center)
    end
  end
  for at, staves in pairs(times) do
    local x
    for id, center in pairs(staves) do
      x = x or center
      T.near(center, x, 1e-6, ("%sthe column of %s on the staff %s"):format(label, at, id))
    end
  end
end

-- Read the signs of each staff from left to right: every note gets its own pitch.
local function check_signs(s, signs, opening, label)
  local value = { accidentalSharp = 1, accidentalFlat = -1, accidentalNatural = 0 }
  for _, line in ipairs(s.staves) do
    local voices = {}
    for i, v in ipairs(s.voices) do if v.staff == line then voices[#voices + 1] = i end end
    local key, heard = line.key, {}
    for _, tick in ipairs(s.timeline) do
      local notes, ends, key_before = {}, false, key
      for _, i in ipairs(voices) do
        for _, event in ipairs(tick.voices[i].events) do
          if event.kind == "key" then key, ends = event.key, ends or event.key ~= key
          elseif event.kind == "bar" and bars.is_visible(event.type) and keys.ends_accidentals(event) then ends = true
          elseif event.kind == "note" then
            ends = ends or event.restarts
            if not event.rest then notes[#notes + 1] = event end
          end
        end
      end
      if ends then heard = {} end
      local now = {}
      for _, note in ipairs(notes) do
        local p, sign = note.pitches[1], signs[note.id]
        -- the sign of a tied note that is printed again on a new line is for that note alone
        if sign and not (note.tie_from and opening[note.id] and key_before == key) then now[p.step] = now[p.step] and now[p.step] ~= value[sign] and "both" or value[sign] end
      end
      for _, note in ipairs(notes) do
        local p, sign = note.pitches[1], value[signs[note.id]]
        -- a tied note without a sign has the pitch of the one before
        if sign or not note.tie_from then
          local read = sign or now[p.step] or heard[p.step] or keys.alteration(key, p.step)
          T.equal(read, p.alter, ("%sthe alteration of %s, a note of the staff %s"):format(label, note.id, line.id))
        end
      end
      for step, alter in pairs(now) do heard[step] = alter ~= "both" and alter or nil end
    end
  end
end

local numbers = { "x", "y", "x1", "x2", "y1", "y2", "center" }
local function same_ops(one, other, label)
  if not T.equal(#one, #other, label .. "the same objects") then return end
  for i, a in ipairs(one) do
    local b, same = other[i], true
    same = a.role == b.role and a.name == b.name and a.op == b.op and a.direction == b.direction
    for _, field in ipairs(numbers) do same = same and (a[field] == b[field] or a[field] and b[field] and math.abs(a[field] - b[field]) < 1e-6) end
    for k, value in ipairs(a.points or a.outer or {}) do
      local against = (b.points or b.outer or {})[k]
      same = same and against and math.abs(value - against) < 1e-6
    end
    if not T.check(same, ("%s%s %d at %.2f is the same"):format(label, a.role, i, a.x or a.x1 or 0)) then return end
  end
end

local engraved, refused, touching, compared = {}, 0, 0, 0
for seed = first, first + count - 1 do
  math.randomseed(seed)
  local formation = pick { "hymn", "hymn", "right", "left", "both" }
  local music = plan(formation)
  local stanzas = pick { 0, 1, 1, 2, 3 }
  local singer = pick { 1, 1, 2 } -- which of two voices has the text
  local settings = { width = random(38, 90), font = font, voice_seconds = pick { "upper-left", "upper-left", "lower-left" }, hyphens = {}, custos = chance(0.2) }
  for stanza = 1, 3 do settings.hyphens[stanza] = T.text(0.8, { source = "-" }) end
  -- without a sign before the staves, the line has the same width in all formations
  local function options() return setmetatable({ system_sign = formation == "hymn" and "none" or nil }, { __index = settings }) end
  local label = ("%s, seed %d (%s): "):format(name, seed, formation)
  local scores = {}
  if formation == "hymn" then
    music.closing = random(3) -- one voice has the bars, or both
    local upper, lower = part(music, 30, 42, music.closing < 3), part(music, 25, 36, music.closing > 1)
    decorate(upper, singer == 1 and stanzas or 0, true)
    decorate(lower, singer == 2 and stanzas or 0, true)
    for k, staves in ipairs { { "top" }, { "top", "low" } } do
      local s = model.new { mode = "measured" }
      for _, id in ipairs(staves) do staff(s, id, music) end
      for _, id in ipairs(staves) do
        s:add_voice { id = id .. "1", staff = id }
        s:add_voice { id = id .. "2", staff = id }
      end
      for _, id in ipairs(staves) do play(s, id .. "1", upper, id .. "a") play(s, id .. "2", lower, id .. "b") end
      scores[k] = s
    end
  else
    local s = model.new { mode = "measured" }
    staff(s, "vocal", music)
    staff(s, "right", music, nil, "organ")
    staff(s, "left", music, "bass", "organ")
    local lists = {}
    for _, hand in ipairs { "right", "left" } do
      local base = hand == "right" and 0 or -12
      local two = formation == hand or formation == "both"
      s:add_voice { id = hand .. "1", staff = hand }
      if two then s:add_voice { id = hand .. "2", staff = hand } end
      lists[hand .. "1"] = part(music, 29 + base, 40 + base, false, hand .. "1")
      if two then lists[hand .. "2"] = part(music, 24 + base, 34 + base, false, hand .. "2") end
    end
    s:add_voice { id = "chant", staff = "vocal" }
    lists.chant = part(music, 30, 41, true)
    decorate(lists.chant, stanzas, true)
    for _, v in ipairs(s.voices) do
      if v.id ~= "chant" then decorate(lists[v.id], 0, chance(0.3)) end
      play(s, v.id, lists[v.id], v.id .. "n")
    end
    scores[1] = s
  end
  local results = {}
  for k, s in ipairs(scores) do
    local valid = s:finish()
    T.check(valid, label .. "valid music: " .. ((s.errors[1] or {}).message or ""))
    local systems, problem
    if valid then systems, problem = layout.score(s, options()) end
    if valid and not systems then
      T.check(problem.message:find("staff spaces, but the line has", 1, true), label .. problem.message)
      if k == 1 then refused = refused + 1 end
    end
    results[k] = systems or false
  end
  if results[1] then
    engraved[formation] = (engraved[formation] or 0) + 1
    local signs, opening = {}, {} -- opening: the notes that a line begins with
    for n, system in ipairs(results[1]) do
      local here = label .. "system " .. n .. ", "
      local items, heads = objects(system, scores[1])
      check_columns(system, scores[1], here)
      check_bars(items, here)
      local start
      for _, head in ipairs(heads) do
        local time = scores[1].ids[head.event].time
        if not start or time < start then start = time end
      end
      for _, head in ipairs(heads) do
        if scores[1].ids[head.event].time == start then opening[head.event] = true end
        for _, v in ipairs(scores[1].voices) do -- also the other voice of a shared head
          for _, event in ipairs(v.events) do
            local one = scores[1].ids[head.event]
            if v.staff.id == head.staff and event.kind == "note" and not event.rest and event.time == one.time
              and event.pitches[1].step == one.pitches[1].step and event.pitches[1].alter == one.pitches[1].alter then
              signs[event.id] = signs[event.id] or head.sign
              opening[event.id] = opening[event.id] or opening[head.event]
            end
          end
        end
      end
      touching = touching + check_ink(items, here)
    end
    check_signs(scores[1], signs, opening, label)
  end
  if formation == "hymn" then
    T.equal(results[1] == false, results[2] == false, label .. "both fit, or none")
    if results[1] and results[2] then
      compared = compared + 1
      local wide = false
      for _, measure in ipairs(music) do wide = wide or measure.shut and (measure.key or measure.meter or measure.clef) end
      if T.equal(#results[1], #results[2], label .. "the same lines") then
        for n, system in ipairs(results[1]) do
          local upper, alone = {}, {}
          -- on two staves a change stands too near a wide bar that one voice has
          local function same(op) return not (wide and op.role:find("%-change$")) end
          for _, op in ipairs(results[2][n].ops) do if op.staff == "top" and same(op) then upper[#upper + 1] = op end end
          for _, op in ipairs(system.ops) do if same(op) then alone[#alone + 1] = op end end
          same_ops(alone, upper, label .. "system " .. n .. ", ")
          T.near(system.top, results[2][n].top, 1e-6, label .. "the height")
        end
      end
    end
  end
end
local list = {}
for what, n in pairs(found) do list[#list + 1] = n .. " " .. what end
table.sort(list)
print(("  %s: %d too wide, %d compared with two staves, %d pairs touch where voices cross: %s"):format(name, refused, compared, touching, table.concat(list, ", ")))
for _, formation in ipairs { "hymn", "right", "left", "both" } do
  T.check(count < 100 or (engraved[formation] or 0) > count / 20, ("%s: %s engraved %d times"):format(name, formation, engraved[formation] or 0))
end
T.finish("shared staff random " .. name)
