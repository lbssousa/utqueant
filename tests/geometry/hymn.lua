-- One hymn on two and on four staves: the same content in the model and in the PDF.
local P = dofile((os.getenv("UTQUEANT_ROOT") or ".") .. "/tests/pdf.lua")
local T = dofile(P.root .. "/tests/lib.lua")
local json = require("utqueant.json")
local pdf = P.systems(arg[1])
local scores = json.decode(T.read(arg[2])).scores
T.equal(#pdf.leaks, 0, "graphics state")
T.equal(#scores, 2, "two arrangements")
T.equal(#pdf, 12, "two systems of two staves and two of four")
local names = { "two staves: ", "four staves: " }
local voices = { "soprano", "alto", "tenor", "bass" }
local verses = {
  { "Telucisanteterminum,rerumCreatorposcimus,", "utprotuaclementiasispraesuletcustodia." },
  { "Proculrecedantsomnia,etnoctiumphantasmata;", "hostemquenostrumcomprime,nepolluanturcorpora." },
}

-- The model. Automatic identifiers may differ, and so may the names of the staves.
local function plain(id) return id and (id:find("^auto") and "auto" or id) or "-" end
local function describe(event)
  local out = { event.kind, plain(event.id), event.time, tostring(event.duration), tostring(event.role), tostring(event.type),
    tostring(event.span), tostring(event.tie), plain(event.tie_to), plain(event.tie_from) }
  for i, step in ipairs(event.steps or {}) do out[#out + 1] = step .. "/" .. event.alter[i] end
  for stanza = 1, 2 do
    local syllable = event["stanza" .. stanza]
    out[#out + 1] = syllable and syllable.text .. ">" .. syllable.last or "-"
  end
  return table.concat(out, " ")
end
local function timeline(model)
  local out = {}
  for _, column in ipairs(model.timeline) do
    local slots = { column.time }
    for _, slot in ipairs(column.voices) do
      local ids = {}
      for i, id in ipairs(slot.events or {}) do ids[i] = plain(id) end
      slots[#slots + 1] = slot.voice .. "=" .. table.concat(ids, ",") .. ";" .. plain(slot.held) .. ";" .. tostring(slot.ending)
    end
    out[#out + 1] = table.concat(slots, " ")
  end
  return out
end
local function links(list)
  local out = {}
  for i, link in ipairs(list or {}) do out[i] = ("%s %s %s %s"):format(link.voice, link.from, link.to, link.side) end
  return out
end
local function same(a, b, what)
  T.equal(#a, #b, what .. ", how many")
  for i = 1, math.max(#a, #b) do T.equal(b[i], a[i], what .. " " .. i) end
end

local first, second = scores[1].model, scores[2].model
T.equal(#first.staves, 2, "two staves")
T.equal(#second.staves, 4, "four staves")
same(timeline(first), timeline(second), "columns of the timeline")
same(links(first.ties), links(second.ties), "ties")
same(links(first.slurs), links(second.slurs), "slurs")
local counts = { soprano = 32, alto = 35, tenor = 33, bass = 34 }
for v, name in ipairs(voices) do
  local a, b = {}, {}
  T.equal(first.voices[v].id, name, "order of the voices")
  T.equal(second.voices[v].id, name, "order of the voices")
  for i, event in ipairs(first.voices[v].events) do a[i] = describe(event) end
  for i, event in ipairs(second.voices[v].events) do b[i] = describe(event) end
  same(a, b, "events of the " .. name)
  local notes, last = 0
  for _, event in ipairs(first.voices[v].events) do
    if event.kind == "note" then notes, last = notes + 1, event end
  end
  T.equal(notes, counts[name], "notes of the " .. name)
  T.equal(last.time .. "+" .. last.duration, "31/4+1/4", "the pickup and the last bar make up one measure")
end
for s, score in ipairs(scores) do
  T.equal(#score.systems, 2, names[s] .. "two systems")
  for stanza = 1, 2 do
    local text, count = {}, 0
    for _, event in ipairs(score.model.voices[1].events) do
      local syllable = event["stanza" .. stanza]
      if syllable then count, text[#text + 1] = count + 1, syllable.text end
    end
    T.equal(count, 32, names[s] .. "syllables of stanza " .. stanza)
    T.equal(table.concat(text), verses[stanza][1] .. verses[stanza][2], names[s] .. "text of stanza " .. stanza)
  end
end

-- The PDF. Each voice is read from heads and stems: on a shared staff an upward
-- stem belongs to the first voice, and a downward one to the second.
local middle = { soprano = 34, alto = 34, tenor = 27, bass = 22 } -- step of the middle line
local function step(row, g, name) return middle[name] + math.floor((g.y - row.y) / (row.space / 2) + 0.5) end
local function heads(row) return P.symbols(row, 0xE0A4) end
local function is_stem(row, r)
  if r.x2 - r.x1 > 0.2 * row.space or r.y2 - r.y1 < 2 * row.space then return end
  for _, g in ipairs(heads(row)) do
    local l, h, b, t = P.ink(g)
    local near = 0.05 * row.space
    if math.abs(r.x2 - h) < near and r.y1 > b and r.y1 < t then return "up", g end
    if math.abs(r.x1 - l) < near and r.y2 > b and r.y2 < t then return "down", g end
  end
end
local function read_row(row, list)
  local found, stems = {}, 0
  for i, name in ipairs(list) do
    found[name] = {}
    for _, r in ipairs(row.rules) do
      local direction, g = is_stem(row, r)
      if direction and (#list == 1 or direction == (i == 1 and "up" or "down")) then
        stems = stems + 1
        -- the bass clef has its middle line on d, and the shared lower staff is a bass staff
        local clef = #list == 2 and (list[1] == "tenor" and "bass" or name) or name
        found[name][#found[name] + 1] = { x = g.x, head = g, step = step(row, g, clef) }
      end
    end
    table.sort(found[name], function(a, b) return a.x < b.x end)
  end
  return found, stems
end
-- Barlines of a row, without the stems: the number of heads to the left of each.
local function barlines(row)
  local others = { rules = {}, music = {}, space = row.space }
  for _, r in ipairs(row.rules) do
    -- the line that joins the staves is drawn with the last one
    if r.x1 > row.x1 + row.space and not is_stem(row, r) and r.y1 < row.y - 1.9 * row.space and r.y2 > row.y + 1.9 * row.space then
      others.rules[#others.rules + 1] = r
    end
  end
  return P.bars(others), others.rules
end

local function text_box(g) return g.x, g.x + g.width, g.y - 0.25 * g.size, g.y + 0.72 * g.size end
local function overlap(l1, r1, b1, t1, l2, r2, b2, t2) return l1 < r2 and l2 < r1 and b1 < t2 and b2 < t1 end

-- What must not touch in the rows of one system
local function check_clear(rows, label)
  local letters, extent = {}, {}
  for i, row in ipairs(rows) do
    for _, g in ipairs(row.text) do letters[#letters + 1] = g end
    extent[i] = { top = row.y + 2 * row.space, bottom = row.y - 2 * row.space }
    local function reach(b, t) extent[i].top, extent[i].bottom = math.max(extent[i].top, t), math.min(extent[i].bottom, b) end
    local music, notes = {}, heads(row)
    for _, g in ipairs(row.music) do
      local sign = g.codes[1] == 0xE000 or g.codes[1] == 0xE003 or g.codes[1] == 0xE004
      if not sign then music[#music + 1] = { P.ink(g) } end -- what joins the staves is beside them all
    end
    for _, r in ipairs(row.rules) do
      if is_stem(row, r) then music[#music + 1] = { r.x1, r.x2, r.y1, r.y2 } end
    end
    for _, box in ipairs(music) do reach(box[3], box[4]) end
    for _, beam in ipairs(row.polygons) do reach(beam.y1, beam.y2) end
    local _, bars = barlines(row)
    local sharps, stems, near = P.symbols(row, 0xE262), {}, 0.1 * row.space
    for _, r in ipairs(row.rules) do
      local direction, owner = is_stem(row, r)
      if direction then stems[#stems + 1] = { x1 = r.x1, x2 = r.x2, y1 = r.y1, y2 = r.y2, owner = owner } end
    end
    local function away(rules, what, l, r, b, t, owner)
      for _, x in ipairs(rules) do
        if not owner or x.owner ~= owner then
          T.check(not overlap(l, r, b, t, x.x1, x.x2, x.y1, x.y2), label .. what)
        end
      end
    end
    for _, sharp in ipairs(sharps) do
      local l, r, b, t = P.ink(sharp)
      away(bars, "barlines clear the sharps", l - near, r + near, b, t)
      away(stems, "stems clear the sharps", l, r, b, t)
    end
    for _, stem in ipairs(stems) do away(bars, "barlines clear the stems", stem.x1 - near, stem.x2 + near, stem.y1, stem.y2) end
    for _, beam in ipairs(row.polygons) do
      away(bars, "barlines clear the beams", beam.x1 - near, beam.x2 + near, beam.y1, beam.y2)
      for _, g in ipairs(notes) do
        local l, r, b, t = P.ink(g)
        for _, p in ipairs { { l, g.y }, { r, g.y }, { (l + r) / 2, b }, { (l + r) / 2, t }, { (l + r) / 2, g.y } } do
          T.check(P.polygon_distance(beam, p[1], p[2]) > near, label .. "beams clear the heads")
        end
      end
    end
    for j, curve in ipairs(row.curves) do
      for k = j + 1, #row.curves do
        local least = math.huge
        for _, p in ipairs(P.points(curve, 40)) do
          for _, q in ipairs(P.points(row.curves[k], 40)) do least = math.min(least, math.sqrt((p.x - q.x) ^ 2 + (p.y - q.y) ^ 2)) end
        end
        T.check(least > 2 * near, label .. "curves apart")
      end
    end
    for j, g in ipairs(notes) do
      local l, r, b, t = P.ink(g)
      away(bars, "barlines clear the heads", l - near, r + near, b, t)
      for _, x in ipairs(stems) do
        local own = math.abs(x.x2 - r) < near and x.y1 > b and x.y1 < t or math.abs(x.x1 - l) < near and x.y2 > b and x.y2 < t
        T.check(own or not overlap(l + near, r - near, b + near, t - near, x.x1, x.x2, x.y1, x.y2), label .. "stems clear the heads")
      end
      local slack = 0.1 * row.space -- two heads a third apart meet, and those of Leland are a little higher than a space
      for k = j + 1, #notes do
        local l2, r2, b2, t2 = P.ink(notes[k])
        T.check(not overlap(l + slack, r - slack, b + slack, t - slack, l2, r2, b2, t2), label .. "heads apart")
      end
      for _, sharp in ipairs(sharps) do
        T.check(not overlap(l, r, b, t, P.ink(sharp)), label .. "sharps clear the heads")
      end
    end
    for _, curve in ipairs(row.curves) do
      for _, p in ipairs(P.points(curve, 40)) do
        reach(p.y, p.y)
        for _, box in ipairs(music) do
          T.check(p.x <= box[1] or p.x >= box[2] or p.y <= box[3] or p.y >= box[4], label .. "curves clear notes and stems")
        end
        for _, beam in ipairs(row.polygons) do
          T.check(P.polygon_distance(beam, p.x, p.y) > 0.1 * row.space, label .. "curves clear the beams")
        end
      end
    end
  end
  for _, g in ipairs(letters) do
    local l, r, b, t = text_box(g)
    for i, row in ipairs(rows) do
      for _, m in ipairs(row.music) do T.check(not overlap(l, r, b, t, P.ink(m)), label .. "lyrics clear the signs") end
      for _, s in ipairs(row.rules) do T.check(not overlap(l, r, b, t, s.x1, s.x2, s.y1, s.y2), label .. "lyrics clear stems, bars and staff lines") end
      for _, p in ipairs(row.polygons) do T.check(not overlap(l, r, b, t, p.x1, p.x2, p.y1, p.y2), label .. "lyrics clear the beams") end
      for _, curve in ipairs(row.curves) do
        for _, p in ipairs(P.points(curve, 40)) do
          T.check(p.x < l or p.x > r or p.y < b or p.y > t, label .. "lyrics clear the curves")
        end
      end
    end
  end
  for i = 2, #rows do T.check(extent[i - 1].bottom > extent[i].top, label .. "staves apart") end
  return extent
end

local layouts = {
  { { "soprano", "alto" }, { "tenor", "bass" } },
  { { "soprano" }, { "alto" }, { "tenor" }, { "bass" } },
}
-- The place of each syllable: the middle of its vowels against the head of its note.
local function check_words(line, words, places, label)
  local at = 1
  local glyphs = {}
  for _, g in ipairs(line.glyphs) do
    if g.codes[1] ~= 0x2D and g.codes[1] ~= 0x2010 then glyphs[#glyphs + 1] = g end
  end
  for _, word in ipairs(words) do
    local letters, l, r = "", nil, nil
    while glyphs[at] and #letters < #word.text do
      local g = glyphs[at]
      local before = letters
      for _, code in ipairs(g.codes) do letters = letters .. utf8.char(code) end
      if letters:sub(#before + 1):find("^[aeiou]") and not (before:find("q$") and letters:find("u$")) and (not r or before:find("[aeiou]$")) then
        l, r = l or g.x, g.x + g.width
      end
      at = at + 1
    end
    T.equal(letters, word.text, label .. "letters of a syllable")
    local place = places[word.event]
    if T.check(place and l, label .. "a note for the syllable " .. word.text) then
      local a, b = P.ink(place.head)
      T.near((l + r) / 2, (a + b) / 2, 0.75 * place.space, label .. "the syllable '" .. word.text .. "' under its note")
    end
  end
end

-- By system: heads, sharing one for each unison of two voices on a staff; curves; beams.
local expected = {
  { heads = { { 31, 30 }, { 16, 16, 16, 16 } }, curves = { { 0, 0 }, { 0, 0, 0, 0 } }, beams = { { 0, 0 }, { 0, 0, 0, 0 } } },
  { heads = { { 33, 34 }, { 16, 19, 17, 18 } }, curves = { { 4, 3 }, { 0, 4, 1, 2 } }, beams = { { 2, 3 }, { 0, 2, 1, 2 } } },
}
local before = { "1 5 9 13", "1 5 9 13 16" } -- soprano notes before each bar
local index, sung = 0, {}
local wide = {} -- by arrangement: the least distance between systems and the largest between staves
for s, layout in ipairs(layouts) do
  sung[s] = {}
  local previous
  for n = 1, 2 do
    local label = names[s] .. "system " .. n .. ", "
    local rows, wanted = {}, expected[n]
    for i, list in ipairs(layout) do
      index = index + 1
      local row = pdf[index]
      rows[i] = row
      T.equal(#heads(row), wanted.heads[s][i], label .. "heads on staff " .. i)
      T.equal(#row.curves, wanted.curves[s][i], label .. "curves on staff " .. i)
      T.equal(#row.polygons, wanted.beams[s][i], label .. "beams on staff " .. i)
      -- the F sharp of the key, and the C sharp of the bass
      T.equal(#P.symbols(row, 0xE262), (n == 2 and i == #layout) and 2 or 1, label .. "sharps on staff " .. i)
      T.equal(#P.symbols(row, 0xE260, 0xE261), 0, label .. "no other accidentals")
      -- on the lower staff the slur of the tenor comes first, and then those of the bass
      if s == 1 then
        for k, curve in ipairs(row.curves) do
          local points = P.points(curve, 2)
          local side = points[2].y - (points[1].y + points[3].y) / 2
          T.check((side > 0) == (i == 2 and k == 1), label .. "curves outside the voices of staff " .. i)
        end
      end
      local found, stems = read_row(row, list)
      local notes = 0
      for _, name in ipairs(list) do
        sung[s][name] = sung[s][name] or {}
        for _, note in ipairs(found[name]) do
          note.system, note.space, note.row = n, row.space, row
          table.insert(sung[s][name], note)
        end
        notes = notes + #found[name]
      end
      T.equal(stems, notes, label .. "a stem for every note")
      local places = {}
      for k, bar in ipairs(barlines(row)) do
        local count = 0
        for _, r in ipairs(rows[1].rules) do
          local direction = is_stem(rows[1], r)
          if (direction == "up" or s == 2 and direction) and r.x1 < bar.x1 then count = count + 1 end
        end
        places[k] = count
      end
      -- the stroke of the final bar starts on the first staff and goes down to the last
      local bars = before[n]
      if n == 2 and i > 1 then bars = "1 5 9 13" end
      T.equal(table.concat(places, " "), bars, label .. "bars on staff " .. i)
      T.equal(#P.symbols(row, 0xE050, 0xE052, 0xE062), 1, label .. "a clef on staff " .. i)
      T.equal(#P.symbols(row, 0xE084), n == 1 and 2 or 0, label .. "4/4 only on the first system")
      for _, g in ipairs(heads(row)) do
        local side = g.y > row.y and 1 or -1
        for k = 3, math.floor(math.abs(g.y - row.y) / row.space + 0.1) do
          local drawn = false
          for _, r in ipairs(row.rules) do
            local l, h = P.ink(g)
            drawn = drawn or r.x1 < l and r.x2 > h and math.abs((r.y1 + r.y2) / 2 - row.y - side * k * row.space) < 0.05 * row.space
          end
          T.check(drawn, label .. "ledger lines")
        end
      end
    end
    for i, row in ipairs(rows) do
      if i == 1 or s == 2 then
        local lines = P.lines(row)
        -- a heading belongs to the row before it in the page stream
        while #lines > 0 and lines[1].y > row.y do table.remove(lines, 1) end
        for stanza = 1, 2 do
          local text = lines[stanza] and lines[stanza].text:gsub("[-\u{2010}]", "") or ""
          T.equal(text, verses[stanza][n], label .. "printed stanza " .. stanza)
          local glyphs = lines[stanza] and lines[stanza].glyphs or {}
          for k = 2, #glyphs do
            T.check(glyphs[k].x > glyphs[k - 1].x + glyphs[k - 1].width - 0.15 * glyphs[k].size, label .. "letters apart, except for kerning")
          end
        end
      end
    end
    -- the heading of the next page comes after the last staff of this one
    local last = rows[#rows]
    local kept = {}
    for _, g in ipairs(last.text) do if g.page == last.page and g.y < last.y then kept[#kept + 1] = g end end
    last.text = kept
    if s == 1 then T.equal(#last.text, 0, label .. "no lyrics below the last staff") end
    T.equal(#P.symbols(last, 0xE000), s == 1 and 1 or 0, label .. "a brace on two staves")
    T.equal(#P.symbols(last, 0xE003, 0xE004), s == 2 and 2 or 0, label .. "a bracket on four")
    local line, stroke = 0, 0
    for _, r in ipairs(last.rules) do
      if r.x1 < last.x1 + 0.1 * last.space and r.y1 < last.y - 1.9 * last.space and r.y2 > rows[1].y + 1.9 * last.space then
        if r.x1 > last.x1 - 0.1 * last.space then line = line + 1 else stroke = stroke + 1 end
      end
    end
    T.equal(line, 1, label .. "a line at the beginning")
    T.equal(stroke, s == 2 and 1 or 0, label .. "the stroke of the bracket")
    wide[s] = wide[s] or { staves = 0 }
    for i = 2, #rows do wide[s].staves = math.max(wide[s].staves, rows[i - 1].y - rows[i].y) end
    if previous then wide[s].systems = previous.last.y - rows[1].y end
    local extent = check_clear(rows, label)
    if previous then T.check(previous[#previous].bottom > extent[1].top, label .. "systems apart") end
    previous = extent
    previous.last = last
  end
end
for v, name in ipairs(voices) do
  local steps = {}
  for _, event in ipairs(first.voices[v].events) do
    if event.kind == "note" then steps[#steps + 1] = event.steps[1] end
  end
  for s = 1, 2 do
    local printed = {}
    for k, note in ipairs(sung[s][name]) do printed[k] = note.step end
    same(steps, printed, "printed " .. name .. " on " .. (s == 1 and "two" or "four") .. " staves")
  end
end
T.check(wide[2].systems > wide[2].staves, "four staves: the systems are farther apart than the staves")

-- What sounds together stands together. The heads of a second on one staff are side
-- by side, with the upper one, that of the first voice, on the left.
local places = { {}, {} } -- by arrangement and voice: from the time to the printed note
for s = 1, 2 do
  for v, name in ipairs(voices) do
    places[s][name] = {}
    local k = 0
    for _, event in ipairs(first.voices[v].events) do
      if event.kind == "note" then
        k = k + 1
        places[s][name][event.time] = sung[s][name][k]
      end
    end
  end
  local seconds = 0
  for time, bass in pairs(places[s].bass) do
    for _, pair in ipairs { { "soprano", "alto" }, { "tenor", "bass" }, { "soprano", "tenor" } } do
      local a, b = places[s][pair[1]][time], places[s][pair[2]][time]
      if a and b then
        T.equal(a.system, b.system, names[s] .. "one system for " .. time)
        local wanted = 0
        if s == 1 and pair[1] ~= "soprano" or s == 1 and pair[2] == "alto" then
          if a.step - b.step == 1 then
            local l, r = P.ink(a.head)
            wanted, seconds = r - l, seconds + 1
          end
        end
        T.near(b.x - a.x, wanted, 0.1 * a.space, names[s] .. pair[1] .. " and " .. pair[2] .. " together at " .. time)
      end
    end
  end
  T.equal(seconds, s == 1 and 1 or 0, names[s] .. "one second, at 'pro'")

  -- each sharp: that of the key on the line of F, or before a head of its own height
  local own = 0
  for n = 1, 2 do
    for _, name in ipairs(voices) do
      for k, note in ipairs(sung[s][name]) do
        if note.system == n and k > 1 and sung[s][name][k - 1].system ~= n or k == 1 and n == 1 then
          local row = note.row
          local key = P.symbols(row, 0xE262)[1]
          T.equal(step(row, key, #layouts[s] == 2 and (name == "tenor" and "bass" or name) or name) % 7, 3, names[s] .. "the sharp of the key is F")
          T.check(select(2, P.ink(key)) < note.x, names[s] .. "the sharp of the key is before the notes")
        end
      end
    end
  end
  for _, note in ipairs { places[s].bass["21/4"] } do
    local sharp = P.symbols(note.row, 0xE262)[2]
    if T.check(sharp, names[s] .. "the C sharp of the bass") then
      own = own + 1
      T.near(sharp.y, note.head.y, 0.05 * note.space, names[s] .. "the C sharp at the height of its head")
      T.equal(step(note.row, sharp, "bass") % 7, 0, names[s] .. "it is a C")
      local gap = (P.ink(note.head) - select(2, P.ink(sharp))) / note.space
      T.check(gap > 0.05 and gap < 0.6, (names[s] .. "the C sharp just before its head: %.2f"):format(gap))
    end
  end
  T.equal(own, 1, names[s] .. "one accidental")
end

-- Ties and slurs go from their first note to their last one.
for s = 1, 2 do
  local used, total = {}, 0
  for _, list in ipairs { first.ties, first.slurs } do
    for _, link in ipairs(list) do
      local times = {}
      for _, voice in ipairs(first.voices) do
        for _, event in ipairs(voice.events) do times[event.id] = event.time end
      end
      local from, to = places[s][link.voice][times[link.from]], places[s][link.voice][times[link.to]]
      local found
      for _, curve in ipairs(from.row.curves) do
        local x1, x2 = curve.outer[1], curve.outer[7]
        local a, b = (x1 - from.x) / from.space, (x2 - to.x) / from.space
        if not used[curve] and not found and a > -0.2 and a < 1.8 and b > -0.8 and b < 1.5 then found = curve end
      end
      total = total + 1
      if T.check(found, ("%sa curve of the %s from %s to %s"):format(names[s], link.voice, link.from, link.to)) then used[found] = true end
    end
  end
  T.equal(total, 7, names[s] .. "ties and slurs")
end

-- The words. On four staves every voice has them, and each syllable is under the
-- note of that voice which starts with it.
for s = 1, 2 do
  for v = 1, s == 1 and 1 or 4 do
    for n = 1, 2 do
      local row
      for _, note in ipairs(sung[s][voices[v]]) do if note.system == n then row = note.row end end
      local lines = P.lines(row)
      while #lines > 0 and lines[1].y > row.y do table.remove(lines, 1) end
      for stanza = 1, 2 do
        local words = {}
        for _, event in ipairs(first.voices[1].events) do
          local syllable = event["stanza" .. stanza]
          if syllable and places[s].soprano[event.time].system == n then words[#words + 1] = { text = syllable.text, event = event.time } end
        end
        if T.check(lines[stanza], names[s] .. "a line of words") then
          check_words(lines[stanza], words, places[s][voices[v]], names[s] .. voices[v] .. ", ")
        end
      end
    end
  end
end
T.finish("hymn on two and on four staves, " .. arg[3])
