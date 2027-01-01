-- Random free chant above an organ, laid out with a real font. Every organ note stands under
-- the chant note where it begins, nothing on a staff of the organ touches its neighbours, and
-- an organ that needs no room leaves the chant as it is alone.
-- Usage: texlua tests/geometry/organ_chant_random.lua font [first seed] [count]
-- To repeat a failure, give its seed and 1.
local P = dofile((os.getenv("UTQUEANT_ROOT") or ".") .. "/tests/pdf.lua")
local T = dofile(P.root .. "/tests/lib.lua")
local smufl = require("utqueant.smufl")
local model = require("utqueant.model")
local layout = require("utqueant.layout")
local name, first, count = arg[1], tonumber(arg[2] or 1), tonumber(arg[3] or 400)
kpse.set_program_name("luatex")
local font
for _, file in ipairs(smufl.metadata_names(name)) do
  local path = not font and kpse.find_file(file, "tex")
  if path then font = smufl.from_metadata(T.read(path)) end
end
local separation = layout.distances.organ_note_separation[2]
local random = math.random
local function pick(list) return list[random(#list)] end
local letters = { "c", "d", "e", "f", "g", "a", "b" }
local function spell(step, alter)
  local octave = step // 7 - 3
  return letters[step % 7 + 1] .. alter .. (octave > 0 and ("'"):rep(octave) or (","):rep(-octave))
end

-- The chant: { text, neume, role, shape, syllables = { stanza = { width, continues } }, bar, bar_text }
local function chant_of(plain)
  local notes, stanzas = {}, random(1, 2)
  local part = random() < 0.4 and "intonatio"
  for _ = 1, random(4, 16) do
    local size, recite = random(4), random() < 0.07
    local syllables = {}
    if part and random() < 0.4 then part = pick { "tenor", "flexa", "mediatio", "terminatio" } end
    for stanza = 1, stanzas do
      if random() < 0.85 then syllables[stanza] = { random() * (recite and not plain and 14 or 6) + 0.2, random() < 0.6 } end
    end
    for i = 1, recite and 1 or size do
      local note = { text = spell(random(28, 38), pick { "", "", "", "", "es", "is" }), neume = not recite and i > 1 }
      if i == 1 then note.syllables = syllables end
      if recite then note.role = "recite" elseif random() < 0.08 then note.shape = "quilisma" end
      note.part = part or nil
      notes[#notes + 1] = note
    end
    if random() < 0.35 then
      notes[#notes].bar = pick { "minima", "minor", "maior", "finalis", "virgula", "minimis", "invisible" }
      if random() < 0.25 then notes[#notes].bar_text = random() * 4 end
    end
  end
  return notes, stanzas
end

-- One hand: a list of { text, covers, tie, names, held }. names: the notes from the lowest;
-- held: { [name] = true } for those tied to the note before. tie: all its notes go on; or
-- those in tie_some, which the text has with a ~ inside the chord. plain: one head without
-- accidental for each note
local function hand(total, low, high, plain)
  local out, left = {}, total
  while left > 0 do
    local covers = plain and 1 or math.min(left, pick { 1, 1, 1, 2, 3, 5 })
    left = left - covers
    local before = out[#out]
    local names, text, rest, held = nil, nil, nil, {}
    if before and before.tie then
      names = before.names
      for _, name in ipairs(names) do held[name] = true end
      if #names > 1 and random() < 0.5 then -- only some of them, by leaving one out or by a ~ inside
        local gone = random(#names)
        held[names[gone]] = nil
        if random() < 0.5 then
          names = {}
          for i, name in ipairs(before.names) do if i ~= gone then names[#names + 1] = name end end
        else
          before.tie_some = held
        end
      end
    elseif not plain and random() < 0.07 then text, rest = "r", true
    else
      local steps, used = {}, {}
      for _ = 1, plain and 1 or random(4) do
        local step = random(low, high)
        if not (used[step] or used[step - 1] and used[step - 2] or used[step + 1] and used[step + 2] or used[step - 1] and used[step + 1]) then
          used[step] = true
          steps[#steps + 1] = { step = step, name = spell(step, plain and "" or pick { "", "", "is", "es" }) }
        end
      end
      table.sort(steps, function(a, b) return a.step < b.step end)
      names = {}
      for i, item in ipairs(steps) do names[i] = item.name end
    end
    out[#out + 1] = { text = text, names = names or {}, held = held, covers = covers, tie = not rest and not plain and left > 0 and random() < 0.3 }
  end
  for _, note in ipairs(out) do
    local marked = {}
    for i, name in ipairs(note.names) do marked[i] = name .. (note.tie_some and note.tie_some[name] and "~" or "") end
    note.text = note.text or #marked == 1 and marked[1] or "<" .. table.concat(marked, " ") .. ">"
  end
  return out
end

-- Bars that the author writes in the right hand, where no note of the left one goes on
local function add_bars(hands)
  local free, at = {}, 0
  for _, note in ipairs(hands[2]) do at = at + note.covers free[at] = true end
  at = 0
  for _, note in ipairs(hands[1]) do
    at = at + note.covers
    if free[at] and random() < 0.15 then note.bar = pick { "single", "double" } end
  end
end

local function write(notes, hands, plain)
  local s = model.new { mode = "free" }
  s:add_staff { id = "v" }
  s:add_voice { id = "chant" }
  local group
  for k, note in ipairs(notes) do
    if note.neume then group = group or s:add_neume() else group = nil end
    -- a group begins at the note before the first one that belongs to it
    local following = notes[k + 1]
    if not group and following and following.neume then group = s:add_neume() end
    s:add_note { voice = "chant", id = "c" .. k, text = note.text, group = group, role = note.role, shape = note.shape, part = note.part }
    if note.bar then
      local bar = s:add_bar { voice = "chant", id = "b" .. k, type = note.bar }
      if note.bar_text then s:add_syllable { bar = bar.id, stanza = 1, text = T.text(note.bar_text, { plain = "ij." }) } end
    end
  end
  for k, note in ipairs(notes) do
    for stanza, item in pairs(note.syllables or {}) do
      local last = k
      while notes[last + 1] and notes[last + 1].neume do last = last + 1 end
      s:add_syllable { note = "c" .. k, last = "c" .. last, stanza = stanza, text = T.text(item[1], { plain = "x", continues = item[2] }) }
    end
  end
  for i, list in ipairs(hands or {}) do
    local voice = "o" .. i
    s:add_staff { id = "staff " .. i, group = "organ", clef = i == 2 and not plain and "bass" or nil }
    s:add_voice { id = voice, staff = "staff " .. i }
    for k, note in ipairs(list) do
      s:add_note { voice = voice, id = voice .. "-" .. k, text = ("%s*%d%s"):format(note.text, note.covers, note.tie and not note.tie_some and "~" or "") }
      if note.bar then s:add_bar { voice = voice, type = note.bar } end
    end
  end
  return s
end

local compared, paired, some = 0, 0, 0
for seed = first, first + count - 1 do
  math.randomseed(seed)
  local plain = seed % 2 == 0
  local label = ("%s, seed %d, "):format(name, seed)
  local notes, stanzas = chant_of(plain)
  local hands = { hand(#notes, 24, 36, plain), hand(#notes, plain and 24 or 12, plain and 36 or 26, plain) }
  if not plain then add_bars(hands) end
  local width, custos, ragged = random(45, 90), random() < 0.3, random() < 0.5
  local function engrave(s, room)
    local valid = s:finish()
    T.check(valid, label .. "a valid score: " .. ((s.errors[1] or {}).message or ""))
    if not valid then return end
    local hyphens = {}
    for i = 1, stanzas do hyphens[i] = T.text(0.8, { source = "-" }) end
    return layout.score(s, { width = room, font = font, hyphens = hyphens, custos = custos, ragged_last = ragged,
      organ_note_separation = plain and 0 or nil })
  end
  local s = write(notes, hands, plain)
  local systems, problem = engrave(s, width)
  if not systems then
    T.check((problem and problem.message or ""):find("needs %d+%.%d staff spaces"), label .. "an unexpected error: " .. tostring(problem and problem.message))
  else
    local indent = math.huge
    for _, op in ipairs(systems[1].ops) do if op.role == "staff" then indent = math.min(indent, op.x1) end end
    local seen = 0
    local ties = { 0, 0 } -- of each hand; those that a line break divides count twice
    for n, system in ipairs(systems) do
      local centres, ink = {}, { ["staff 1"] = {}, ["staff 2"] = {} }
      local bars = {} -- those of the organ go through both staves
      for _, op in ipairs(system.ops) do
        T.check(op.role ~= "stem" and op.role ~= "flag", label .. "no stems")
        if (op.role == "note" or op.role == "rest") and not op.displaced then centres[op.id] = op.center end
        -- the ink of the organ by event: notes with their accidentals, and bars
        local list = ink[op.staff]
        local owner = list and (op.role == "note" or op.role == "rest") and op.id
        if owner then
          local box = font:box(op.name)
          local item = list[owner] or { x1 = math.huge, x2 = -math.huge, y = {} }
          list[owner] = item
          item.x1, item.x2 = math.min(item.x1, op.x + box.left), math.max(item.x2, op.x + box.right)
        elseif op.role == "bar" then
          if op.op == "rule" and op.staff ~= "v" then bars["bar " .. op.id .. op.x1] = { x1 = op.x1, x2 = op.x2, bar = true } end
        end
      end
      for _, voice in ipairs { s.ids.o1, s.ids.o2 } do
        for _, event in ipairs(voice.events) do
          if event.kind == "note" and centres[event.id] then
            seen = seen + 1
            T.near(centres[event.id], centres[event.begins.id] or -1, 1e-6, label .. event.id .. " is under " .. event.begins.id)
          end
        end
      end
      -- each note shows its accidental, and a tied one only at the beginning of a line
      for h, hand in ipairs(hands) do
        local staff, shown, wanted, opens = "staff " .. h, {}, {}, true
        local low, high = math.huge, -math.huge -- the lines of the staff
        for _, op in ipairs(system.ops) do
          if op.staff == staff and op.role == "staff" then low, high = math.min(low, op.y1), math.max(high, op.y2) end
        end
        for _, op in ipairs(system.ops) do
          if op.staff == staff and op.role == "accidental" then shown[#shown + 1] = ("%.2f"):format(op.y - (low + high) / 2 + 0) end
          if op.staff == staff and op.role == "tie" then ties[h] = ties[h] + 1 end
        end
        for k, note in ipairs(hand) do
          local event = s.ids[("o%d-%d"):format(h, k)]
          if centres[event.id] then
            for i, name in ipairs(note.names) do
              if event.pitches[i].alter ~= 0 and (opens or not note.held[name]) then
                wanted[#wanted + 1] = ("%.2f"):format((event.pitches[i].step - (h == 2 and not plain and 22 or 34)) / 2)
              end
              if note.held[name] and not opens then some = some + 1 end
              if note.held[name] and opens then ties[h] = ties[h] - 1 end
            end
            opens = false
          end
        end
        table.sort(shown) table.sort(wanted)
        T.equal(table.concat(shown, " "), table.concat(wanted, " "), ("%ssystem %d: accidentals of the hand %d"):format(label, n, h))
      end
      for staff, list in pairs(ink) do
        for id, item in pairs(bars) do list[id] = item end
        local row = {}
        for _, item in pairs(list) do row[#row + 1] = item end
        -- the accidentals belong to the ink too, but only the heads are tied to their events here
        for _, op in ipairs(system.ops) do
          if op.staff == staff and op.role == "accidental" then
            local box = font:box(op.name)
            local owner = list[op.note] -- only chords have it
            for _, item in ipairs(owner and {} or row) do
              if not item.bar and item.x1 > op.x and (not owner or item.x1 < owner.x1) then owner = item end
            end
            if T.check(owner, label .. "an accidental has its note") then owner.low = math.min(owner.low or math.huge, op.x + box.left) end
          end
        end
        for _, item in ipairs(row) do item.x1 = math.min(item.x1, item.low or math.huge) end
        table.sort(row, function(a, b) return a.x1 < b.x1 end)
        for i = 2, #row do
          local white, both = row[i].x1 - row[i - 1].x2, row[i].bar and row[i - 1].bar
          if not both then
            paired = paired + 1
            T.check(white >= (plain and 0 or separation) - 1e-6, ("%ssystem %d: white of %.3f on the staff %s"):format(label, n, white, staff))
          end
        end
      end
      T.check(system.width <= width + 1e-6, label .. "the system fits")
    end
    T.equal(seen, #hands[1] + #hands[2], label .. "organ notes in the systems")
    for h, hand in ipairs(hands) do
      local wanted = 0
      for _, note in ipairs(hand) do for _ in pairs(note.held) do wanted = wanted + 1 end end
      T.equal(ties[h], wanted, label .. "one tie for each note that goes on, in the hand " .. h)
    end
    if plain then
      local alone = engrave(write(notes), width - indent)
      if T.check(alone, label .. "the chant alone fits too") and T.equal(#systems, #alone, label .. "systems with and without the organ") then
        for n, system in ipairs(alone) do
          -- the left edge of each note and bar of the chant
          local function places(list, staff)
            local out = {}
            for _, op in ipairs(list) do
              if op.staff == staff and (op.role == "note" or op.role == "bar") then out[op.id] = math.min(out[op.id] or math.huge, op.x or op.x1) end
            end
            return out
          end
          local with = places(systems[n].ops, "v")
          for id, x in pairs(places(system.ops)) do
            compared = compared + 1
            T.near((with[id] or math.huge) - indent, x, 1e-6, label .. "the place of " .. id)
          end
        end
      end
    end
  end
end
T.check(compared > 20 * count / 4 and paired > count and some > count / 4, "enough compared")
T.finish("random chant with an organ, " .. name)
