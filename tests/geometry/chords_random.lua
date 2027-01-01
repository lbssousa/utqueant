-- Random chords with accidentals, dots, flags, beams, ties, slurs, rests, breaks and
-- changes of clef and key, laid out with a real font: no two objects overlap.
-- Also the accidentals of single notes, alone and with another voice on the staff.
-- Usage: texlua tests/geometry/chords_random.lua font [first seed] [count]
-- To repeat a failure, give its seed and 1.
local P = dofile((os.getenv("UTQUEANT_ROOT") or ".") .. "/tests/pdf.lua")
local T = dofile(P.root .. "/tests/lib.lua")
local clear = assert(loadfile(P.root .. "/tests/clear.lua"))(P)
local ways = dofile(P.root .. "/tests/columns.lua")
local smufl = require("utqueant.smufl")
local keys = require("utqueant.keys")
local model = require("utqueant.model")
local layout = require("utqueant.layout")
local name, first, count = arg[1], tonumber(arg[2] or 1), tonumber(arg[3] or 150)
kpse.set_program_name("luatex")
local font
for _, file in ipairs(smufl.metadata_names(name)) do
  local path = not font and kpse.find_file(file, "tex")
  if path then font = smufl.from_metadata(T.read(path)) end
end

local random = math.random
local function pick(list) return list[random(#list)] end
local letters = { "c", "d", "e", "f", "g", "a", "b" }

local function chord(duration)
  local step, notes = random(24, 44), {}
  for _ = 1, random(5) do
    local octave = step // 7 - 3
    local mark = octave > 0 and ("'"):rep(octave) or (","):rep(-octave)
    local alter = pick { "", "", "is", "es", "", "isis", "eses" }
    notes[#notes + 1] = letters[step % 7 + 1] .. alter .. mark
    if alter ~= "is" and random() < 0.08 then notes[#notes + 1] = letters[step % 7 + 1] .. "is" .. mark end
    step = step + pick { 1, 1, 2, 2, 3, 4, 7 }
  end
  return "<" .. table.concat(notes, " ") .. ">" .. duration
end

local kinds = {
  note = "head", rest = "head", stem = "stem", flag = "flag", beam = "beam", dot = "dot", accidental = "sign", leger = "leger",
  bar = "bar", tie = "curve", slur = "curve", clef = "prefix", key = "prefix", meter = "prefix", custos = "prefix",
  ["clef-change"] = "prefix", ["key-change"] = "prefix", ["custos-accidental"] = "prefix",
}

-- Is a point on the ink of a glyph? By the outlines that the engine itself uses.
local function inside(op)
  local scale = op.scale or 1
  return function(x, y)
    local edges = {}
    for _, side in ipairs { 1, -1 } do
      for _, strip in ipairs(font:outline(op.name, side)) do
        if x > op.x + strip.x1 * scale and x < op.x + strip.x2 * scale then edges[side] = op.y + side * strip.top * scale end
      end
    end
    return edges[1] and edges[-1] and y < edges[1] - 1e-3 and y > edges[-1] + 1e-3
  end
end

local function objects(system)
  local items, heads, sizes = {}, {}, {}
  for _, op in ipairs(system.ops) do
    if op.role == "note" then sizes[op.id] = (sizes[op.id] or 0) + 1 end
  end
  for _, op in ipairs(system.ops) do
    local kind = kinds[op.role]
    if kind then
      local item = { kind = kind, event = op.note or kind == "head" and op.id or nil }
      if op.op == "glyph" then
        local box, scale = font:box(op.name), op.scale or 1
        item.x1, item.x2 = op.x + box.left * scale, op.x + box.right * scale
        item.y1, item.y2 = op.y + box.bottom * scale, op.y + box.top * scale
        item.inside, item.down = inside(op), op.name:find("Down") ~= nil
      elseif op.op == "curve" then
        item.points, item.event = P.points(op, 12), op.first or "slur"
        item.pitch, item.tie = op.pitch, op.role == "tie"
        item.slanted = item.tie and not op.cut and math.abs(op.outer[2] - op.outer[8]) > 0.4
        item.x1, item.x2, item.y1, item.y2 = op.x1, op.x2, op.bottom, op.top
      elseif op.op == "polygon" then
        item.x1, item.x2, item.y1, item.y2 = math.huge, -math.huge, math.huge, -math.huge
        item.corners = {}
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
  for _, item in ipairs(items) do
    if item.kind == "sign" and not item.event then -- a note alone: the sign belongs to the next head
      local best
      for _, head in ipairs(heads) do
        if head.x1 > item.x1 and (not best or head.x1 < best.x1) then best = head end
      end
      item.event = best and best.event
    elseif item.kind == "leger" then
      for _, head in ipairs(heads) do
        if head.x1 < item.x2 and head.x2 > item.x1 then item.event = head.event end
      end
      if not item.event then item.kind = "prefix" end -- of the custos
    end
    item.chord = item.event and (sizes[item.event] or 1) > 1
  end
  return items
end

-- The undisplaced heads of a chord have the stem at their edge, on the side of its direction.
local function check_stems(system, label)
  local stems = {}
  for _, op in ipairs(system.ops) do if op.role == "stem" then stems[op.note] = op end end
  for _, op in ipairs(system.ops) do
    local stem = op.role == "note" and op.pitch and stems[op.id]
    if stem then
      local box, up = font:box(op.name), stem.direction == "up"
      local beyond = up and op.x + box.right - stem.x2 or stem.x1 - op.x - box.left
      T.near(beyond, op.displaced and box.right - box.left - (stem.x2 - stem.x1) or 0, 0.02, label .. "side of a head of " .. op.id)
    end
  end
end

-- Octaves in one column when that needs no more columns
local octaves = 0
local function check_columns(system, label)
  local found, order = {}, {}
  for _, op in ipairs(system.ops) do
    if op.role == "accidental" and op.pitch then
      local box, own = font:box(op.name), found[op.note]
      if not own then
        own = { columns = {}, signs = {} }
        found[op.note], order[#order + 1] = own, op.note
      end
      local sign = { step = math.floor(2 * op.y + 0.5), name = op.name, top = op.y + box.top, bottom = op.y + box.bottom }
      local right, place = op.x + box.right, nil
      for _, column in ipairs(own.columns) do if math.abs(column.x - right) < 1e-6 then place = column end end
      if not place then
        place = { x = right }
        own.columns[#own.columns + 1] = place
      end
      table.insert(place, sign)
      table.insert(own.signs, sign)
    end
  end
  for _, id in ipairs(order) do
    local own = found[id]
    T.equal(#own.columns, ways.least(own.signs), label .. "columns of " .. id)
    local best = ways.best(own.signs, #own.columns)
    T.equal(ways.shared(own.columns), best, label .. "octaves of " .. id .. " in one column")
    if best > 0 then octaves = octaves + 1 end
  end
end

-- No tie goes far beyond its two ends, also across a change of clef; that of a note alone
-- hardly more than the 3 spaces from which it looks at the other side.
local over_clef = 0
local function check_depth(system, label, except)
  local height = {}
  for _, op in ipairs(system.ops) do if op.role == "note" then height[op.id] = op.y end end
  for _, op in ipairs(system.ops) do
    if op.role == "tie" and not (except and except[op.first]) then
      local a, b = op.outer[2], op.outer[8]
      local depth = op.below and math.min(a, b) - op.bottom or op.top - math.max(a, b)
      local alone = not op.pitch and op.last and height[op.first] ~= height[op.last]
      if alone then over_clef = over_clef + 1 end
      T.check(depth <= (alone and 3.5 or 5), ("%sdepth of the tie of %s: %.1f"):format(label, op.first, depth))
    end
  end
end

-- Everything about the objects of a piece of music. except: by the ID of the first note, the
-- ties that can be deep, because a new signature is under them.
local function check(systems, label, except)
  for i, system in ipairs(systems) do
    local items = objects(system)
    check_stems(system, label)
    check_columns(system, label)
    check_depth(system, label, except)
    for _, item in ipairs(items) do
      T.check(item.kind == "curve" or item.x2 <= system.width + 1e-3, label .. "system " .. i .. ": a " .. item.kind .. " beyond the line")
    end
    -- The tie of a note alone may touch a ledger line (docs/LIMITS.md), but not across a
    -- change of clef, where its two ends have different heights.
    for _, item in ipairs(items) do
      if item.tie and not item.pitch and not item.slanted then item.event = "tie alone" end
    end
    clear.pairs(items, font.defaults.stemThickness, function(ok, message)
      ok = ok or message:find("leger", 1, true) and message:find("tie alone", 1, true)
      T.check(ok, label .. "system " .. i .. ": " .. message)
    end)
  end
end

local drawn, refused = 0, 0
for seed = first, first + count - 1 do
  math.randomseed(seed)
  local s = model.new { mode = "measured" }
  s:add_staff { id = "s", meter = pick { "4/4", "3/4", "6/8" }, key = tostring(random(-3, 3)) }
  local notes = {}
  for i = 1, random(4, 14) do
    local duration = pick { "1", "2", "2.", "4", "4.", "8", "8.", "16", "32", "64", "8", "8" }
    if i > 1 and random() < 0.35 then
      notes[i] = notes[i - 1]:gsub("%d+%.*$", "") .. duration
      notes[i - 1] = notes[i - 1] .. "~"
    else
      notes[i] = chord(duration)
    end
  end
  local open = false
  for i, note in ipairs(notes) do
    local tied = i > 1 and notes[i - 1]:find("~", 1, true)
    -- Between two tied notes only a clef changes.
    if tied and random() < 0.15 then
      s:set_clef(pick { "bass", "treble", "alto" })
    elseif not tied then
      if random() < 0.12 then s:add_note { id = "r" .. i, text = "r" .. pick { "4", "8.", "16" } } end
      if i > 1 and random() < 0.08 then
        if random() < 0.5 then s:set_clef(pick { "bass", "treble", "alto" }) else s:set_key(tostring(random(-4, 4))) end
      end
    end
    if open and (i == #notes or random() < 0.5) then
      open, note = false, note .. ")"
    elseif not open and i < #notes and random() < 0.15 then
      open, note = true, note .. "("
    end
    s:add_note { id = "n" .. i, text = note }
    if i < #notes and random() < 0.04 then s:add_break {} end
  end
  local label = ("%s, seed %d (%s), "):format(name, seed, table.concat(notes, " "))
  if T.check(s:finish(), label .. "valid music") then
    local systems, err = layout.score(s, { width = random(32, 70), font = font, custos = random() < 0.2 or nil })
    if systems then
      drawn = drawn + 1
      check(systems, label)
    else
      refused = refused + 1
      T.check(err.message:find("three notes within a second", 1, true), label .. err.message)
    end
  end
end
-- Here the first note of a beam does not fit alone at the end of a line. The lines are
-- chosen again, and the chord after it was arranged with its stem up, not for the beam.
do
  local s = model.new { mode = "measured" }
  s:add_staff { id = "s", meter = "3/4", key = "3" }
  for i, note in ipairs {
    "<fisis'' bisis'' c'''>8", "<g''>8", "<f g>8~", "<f g>8", "r16", "<eis'' g'' bis''>16", "<ceses' deses' g'>8.", "<ces''' c'''' disis''''>32",
    "r8.", "<ges g' c''>4~", "<ges g' c''>8.", "<fis' gis' d'' e'' e'''>2.~", "<fis' gis' d'' e'' e'''>16~", "<fis' gis' d'' e'' e'''>64",
  } do s:add_note { id = "n" .. i, text = note } end
  T.check(s:finish(), "valid music")
  local label = name .. ", chord arranged again, "
  local systems = assert(layout.score(s, { width = name == "Leland" and 39.8 or 39.2, font = font }))
  for _, system in ipairs(systems) do
    check_stems(system, label)
    clear.pairs(objects(system), font.defaults.stemThickness, function(ok, message) T.check(ok, label .. message) end)
  end
end

-- Ties of some notes: each chord or note keeps some notes of the one before. Every tie is
-- there once, beside its note, and only the notes that it reaches have no accidental.
-- written: the ties inside the chord; otherwise one ~ after it, for the notes in common.
local joined, alone, kept = 0, 0, 0
for seed = first, first + count - 1 do
  math.randomseed(seed)
  local s, key = model.new { mode = "measured" }, random(-3, 3)
  s:add_staff { id = "s", meter = pick { "4/4", "3/4" }, key = tostring(key) }
  local list = {}
  local function spell(note) return letters[note.step % 7 + 1] .. note.alter .. ("'"):rep(note.step // 7 - 3) .. (","):rep(3 - note.step // 7) end
  for i = 1, random(5, 12) do
    local notes, used = {}, {}
    local function add(step, alter, from)
      if used[step] or used[step - 1] and used[step - 2] or used[step + 1] and used[step + 2] or used[step - 1] and used[step + 1] then return end
      used[step] = true
      notes[#notes + 1] = { step = step, alter = alter, from = from }
    end
    local before = list[i - 1]
    if before and random() < 0.7 then
      for _, note in ipairs(before.notes) do if random() < 0.6 then add(note.step, note.alter, note) end end
    end
    for _ = 1, random(#notes == 0 and 1 or 0, 3) do add(random(26, 42), pick { "", "", "is", "es" }) end
    table.sort(notes, function(a, b) return a.step < b.step end)
    list[i] = { notes = notes, duration = pick { "2", "4", "4.", "8", "16", "1" } }
    -- the ties from the one before: a note can be there again by chance, and is then tied too
    if before then
      before.written = random() < 0.5
      for _, note in ipairs(notes) do
        note.from = nil
        for _, other in ipairs(before.notes) do
          if other.step == note.step and other.alter == note.alter and (not before.written or random() < 0.7) then
            note.from, other.to, before.tied = other, note, true
          end
        end
      end
    end
  end
  local texts, over_key = {}, {}
  for i, item in ipairs(list) do
    local names = {}
    for k, note in ipairs(item.notes) do
      note.pitch = #item.notes > 1 and k or nil
      names[k] = spell(note) .. (note.to and item.written and #item.notes > 1 and "~" or "")
    end
    texts[i] = (#names > 1 and "<" .. table.concat(names, " ") .. ">" or names[1]) .. item.duration
      .. (item.tied and not (item.written and #item.notes > 1) and "~" or "")
    if i > 1 and random() < 0.1 then
      if random() < 0.6 then s:set_clef(pick { "bass", "treble", "alto" }) else
        key = random(-4, 4)
        s:set_key(tostring(key))
      end
    end
    item.key, item.changed = key, i > 1 and key ~= list[i - 1].key
    if item.changed then over_key["n" .. i - 1] = true end
    s:add_note { id = "n" .. i, text = texts[i] }
    if i < #list and random() < 0.08 then s:add_break {} end
  end
  local label = ("%s, some ties, seed %d (%s), "):format(name, seed, table.concat(texts, " "))
  if T.check(s:finish(), label .. "valid music: " .. ((s.errors[1] or {}).message or "")) then
    local systems = assert(layout.score(s, { width = random(36, 70), font = font, custos = random() < 0.2 or nil }))
    check(systems, label, over_key)
    local place, signs, ties = {}, {}, {}
    for n, system in ipairs(systems) do
      local opening
      for _, op in ipairs(system.ops) do
        if op.role == "note" then
          place[op.id] = place[op.id] or { system = n }
          place[op.id][op.pitch or 1] = op.y
          opening = math.min(opening or math.huge, tonumber(op.id:match("%d+")))
        elseif op.role == "accidental" then
          local owner = op.note -- a note alone: the next head
          local nearest = math.huge
          for _, head in ipairs(owner and {} or system.ops) do
            if head.role == "note" and head.x > op.x and head.x < nearest then owner, nearest = head.id, head.x end
          end
          signs[owner .. ":" .. (op.pitch or 1)] = op.name
        elseif op.role == "tie" then
          local id = ("%s:%s:%s"):format(op.first, op.pitch or 1, op.cut or "")
          T.check(not ties[id], label .. "one tie " .. id)
          ties[id] = op
        end
      end
      if opening then list[opening].opens = true end
    end
    local wanted = 0
    for i, item in ipairs(list) do
      for k, note in ipairs(item.notes) do
        local what = ("%snote %d of n%d, "):format(label, k, i)
        if note.to then
          local after = list[i + 1]
          local other = note.to.pitch or 1
          local cut = place["n" .. i].system ~= place["n" .. i + 1].system
          for _, side in ipairs(cut and { "right", "left" } or { "" }) do
            local op = ties[("n%d:%d:%s"):format(i, k, side)]
            wanted, joined = wanted + 1, joined + 1
            if #item.notes == 1 or #after.notes == 1 then alone = alone + 1 end
            if T.check(op, what .. "its tie " .. side) then
              local whole = #item.notes == #after.notes
              for _, one in ipairs(item.notes) do whole = whole and one.to end
              T.equal(op.pitch, note.pitch, what .. "its number in the report")
              T.equal(op.last_pitch, not whole and note.to.pitch or nil, what .. "the number of the second note in the report")
              local y1, y2 = place["n" .. i][k], place["n" .. i + 1][other]
              local away = y1 == y2 and 1.3 or 4 -- across a clef the outer ones move away
              if side ~= "left" then T.check(math.abs(op.outer[2] - y1) < away, what .. "begins at its note") end
              if side ~= "right" then T.check(math.abs(op.outer[8] - y2) < away, what .. "ends at its note") end
              T.check(op.x2 - op.x1 >= (#item.notes + #after.notes > 2 and 0.5 or 0.25), what .. "a tie of a visible length")
            end
          end
        end
        local sign, alter = signs[("n%d:%d"):format(i, k)], ({ [""] = 0, is = 1, es = -1 })[note.alter]
        local differs = alter ~= keys.alteration(item.key, note.step)
        if note.from then
          T.equal(sign ~= nil, differs and (item.opens and i > 1 or item.changed) or false, what .. "the accidental of a tied note")
          if not sign and differs then kept = kept + 1 end
        elseif #item.notes > 1 and item.changed then
          T.equal(sign ~= nil, differs, what .. "the accidental of a note after a change of key")
        end
      end
    end
    local drawn_ties = 0
    for _ in pairs(ties) do drawn_ties = drawn_ties + 1 end
    T.equal(drawn_ties, wanted, label .. "ties and no others")
  end
end
T.check(count < 100 or joined > 200 and alone > 30 and kept > 50, ("%s: ties of some notes: %d, %d with a note alone, %d without their accidental"):format(name, joined, alone, kept))

T.check(count < 100 or over_clef > 5, name .. ": ties of notes alone across a clef change: " .. over_clef)
T.check(count < 100 or octaves > 10, name .. ": octaves in one column: " .. octaves)

-- The automatic tie of a note alone across a change of clef, at every height: it touches no
-- ledger line, and is not too deep.
for _, clefs in ipairs { { "bass", "treble" }, { "treble", "bass" }, { "alto", "bass" }, { "bass", "alto" }, { "tenor", "treble" },
  { "treble", "tenor" }, { "alto", "treble" }, { "treble", "alto" }, { "treble", "treble_8" } } do
  for step = 18, 40 do
    for _, length in ipairs { "4", "2", "1" } do
      local s = model.new { mode = "measured" }
      local text = letters[step % 7 + 1] .. ("'"):rep(step // 7 - 3) .. (","):rep(3 - step // 7) .. length
      s:add_staff { id = "s", clef = clefs[1] }
      s:add_note { text = text, tie = true }
      s:set_clef(clefs[2])
      s:add_note { text = text }
      local label = ("%s, %s from %s to %s: "):format(name, text, clefs[1], clefs[2])
      T.check(s:finish(), label .. "valid music")
      local items = objects(assert(layout.score(s, { width = 60, font = font }))[1])
      for _, tie in ipairs(items) do
        if tie.kind == "curve" then
          local a, b = tie.points[1].y, tie.points[#tie.points / 2].y
          T.check(math.max(tie.y2 - math.max(a, b), math.min(a, b) - tie.y1) <= 5, label .. "depth")
          T.check(math.min(tie.y2 - math.max(a, b), math.min(a, b) - tie.y1) <= 0.3, label .. "on one side")
          for _, line in ipairs(items) do
            T.check(line.kind ~= "leger" or clear.curve_clear(tie, line), label .. "the tie clear of the ledger lines")
          end
        end
      end
    end
  end
end

-- Two voices on one staff: no accidental touches a ledger line of either, or another one.
local beside, met = 0, 0
for seed = first, first + count - 1 do
  math.randomseed(seed)
  local s, texts = model.new { mode = "measured" }, {}
  s:add_staff { id = "top" }
  s:add_staff { id = "low", clef = "bass" }
  for i, v in ipairs { "S", "A", "T", "B" } do s:add_voice { id = v, staff = i < 3 and "top" or "low" } end
  for _ = 1, 5 do
    local step, length = pick { random(22, 29), random(37, 46) }, pick { "1", "2.", "4", "8", "8." }
    for i, v in ipairs { "S", "A" } do
      local at = i == 1 and step + pick { 0, 1, 1, 2, 3, 5, 8, -1 } or step
      local text = letters[at % 7 + 1] .. pick { "", "is", "es", "isis", "eses" } .. ("'"):rep(at // 7 - 3) .. (","):rep(3 - at // 7) .. length
      texts[#texts + 1] = text
      s:add_note { voice = v, text = text }
    end
  end
  s:add_note { voice = "T", text = "c'1" }
  s:add_note { voice = "B", text = "c1" }
  local label = ("%s, two voices, seed %d (%s), "):format(name, seed, table.concat(texts, " "))
  T.check(s:finish(), label .. "valid music")
  for _, system in ipairs(assert(layout.score(s, { width = 100, font = font, voice_seconds = pick { "upper-left", "lower-left" } }))) do
    for _, sign in ipairs(system.ops) do
      if sign.role == "accidental" and sign.staff == "top" then
        local box = font:box(sign.name)
        for _, other in ipairs(system.ops) do
          local also = other.role == "accidental" and other.staff == "top" and other ~= sign and font:box(other.name)
          if also and sign.y + box.bottom < other.y + also.top and other.y + also.bottom < sign.y + box.top then
            met = met + 1
            T.check(sign.x + box.right <= other.x + also.left - 0.2 + 1e-6 or sign.x + box.left >= other.x + also.right + 0.2 - 1e-6,
              label .. ("%s at %.2f and %s at %.2f apart"):format(sign.name, sign.x, other.name, other.x))
          end
        end
        for _, line in ipairs(system.ops) do
          if line.role == "leger" and line.staff == "top" and line.y1 < sign.y + box.top and line.y2 > sign.y + box.bottom then
            beside = beside + 1
            T.check(sign.x + box.right <= line.x1 - 0.1 + 1e-6 or sign.x + box.left >= line.x2 + 0.1 - 1e-6,
              label .. ("an accidental at %.2f and a ledger line from %.2f to %.2f"):format(sign.x, line.x1, line.x2))
          end
        end
      end
    end
  end
end
T.check(beside > 0, name .. ": accidentals beside ledger lines")
T.check(met > 0, name .. ": accidentals beside another one")

T.check(drawn >= count / 2, name .. ": most of the music is drawn")
T.finish(("random chords %s (%d drawn, %d refused)"):format(name, drawn, refused))
