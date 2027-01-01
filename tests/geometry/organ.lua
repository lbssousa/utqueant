-- A voice and an organ in the PDF: which heads each staff has, what stands together, and
-- where every stroke of a bar begins and ends, against a list written by hand.
-- Usage: texlua tests/geometry/organ.lua file.pdf file.utqgeom.json font [study | chant | chant_study | ties_study]
-- With study, the file is examples/corpus/organ.tex, else tests/geometry/organ.tex. The next
-- two are of free chant: organ_chant.tex in this folder and
-- examples/corpus/organ-chant.tex. The last is examples/corpus/ties.tex. Their lists are in
-- organ_chant_list.lua.
local P = dofile((os.getenv("UTQUEANT_ROOT") or ".") .. "/tests/pdf.lua")
local T = dofile(P.root .. "/tests/lib.lua")
local clear = assert(loadfile(P.root .. "/tests/clear.lua"))(P)
local json = require("utqueant.json")

local pdf, name, study, free = P.systems(arg[1]), arg[3], arg[4] == "study", (arg[4] or ""):find("^chant") ~= nil
local listed = arg[4] and not study -- in organ_chant_list.lua
local scores = json.decode(T.read(arg[2])).scores
local reader = assert(loadfile(P.root .. "/tests/objects.lua"))(P, name)
local kind, defaults = reader.kind, reader.font.defaults
local stem_width = defaults.stemThickness
local tol = 0.02 -- staff spaces

-- One system: the voice, the right hand and the left hand, column by column. What is in one
-- column stands together. The notes of a chord go from the lowest to the highest:
--   +  its accidental is printed        *  its head is on the other side of the stem
--   ^  a tie goes from it to the same note of the next chord or note, above it; v below it.
--      If one is in the list of a staff, all its ties are, but those that a line break divides
--   o  before a note or chord: white heads, and black ones without it (only free chant)
--   r  a short rest, or a long one; both only in free chant: R
--   -  nothing begins here              .  nothing here, and the voice has ended
--   key:2#  a change of key, with its signs (n: naturals)
--   |name   a bar, in the row of the first staff that it touches. On the organ it goes
--   through both staves; |name:staff is on one staff, |name:gap between the two staves
--   |name:gaps in both spaces, and |name:all on the three. |- : no bar begins on this staff.
-- free: free chant, also if the other systems are not; key: the signs after the clef; sign: what joins the staves of the organ; curves: on
-- each staff; text: the lyrics without hyphens.
local expected = {
  { text = "Avemaria,gratia.", curves = { 0, 0, 0 },
    "g' |virgula a' |minimis b' |minima a' |minor g' |maior a' |dominican b' |maior g' |finalis",
    "<b_d'_g'> |single <c'_e'_a'> |single <d'_g'_b'> |single <c'_+fis'_a'> |single <b_d'_g'> |single <c'_e'_a'> |single <d'_g'_b'> |single <b_d'_g'> |double",
    "g |- a |- g |- d |- <g,_g> |- a |- <g,_d> |- <g,_g> |-" },
  { key = "1#", text = "Salve,Regina,", curves = { 0, 0, 0 },
    "g' a' |minima key:1b f' |finalis |repeat-start g' a' |repeat-end",
    "<b_d'_g'> <d'_fis'_a'> |single key:1b <a_c'_f'> |double |repeat-start <bes_d'_g'> <c'_f'_a'> |repeat-end",
    "g d |- key:1b f |- |- <g,_g> f |-" },
  { key = "1b", text = "matermi.", curves = { 0, 0, 0 },
    "|repeat-start a' g' |repeat-end key:2# fis' |final",
    "|repeat-start <c'_f'_a'> <bes_d'_g'> |repeat-end key:2# <a_d'_fis'> |final",
    "|- f g |- key:2# <d,_d> |-" },
  { text = "Osalutarisho", curves = { 2, 0, 0 },
    "c'' - b' |single a' |minima g' a' b' c'' |single d'' |single key:3#",
    "<e'_g'> - <d'_g'> |single <c'_f'> |single <e'_g'> - <d'_g'> - |single <g'_b'> |single key:3#",
    "c e g |- f |- c - g, - |- g, |- key:3#" },
  { key = "3#", text = "stiasalutis.", curves = { 0, 0, 0 },
    "cis'' b' |single a' gis' |single a' |final",
    "<e'_a'> <d'_gis'> |single <cis'_fis'> <b_e'> |single <cis'_e'> |final",
    "a, e |- . . |- . |-" },
  { sign = "none", text = "TantumergoSacramentum", curves = { 0, 0, 0 },
    "g' |minima a' |minima b' |maior c'' |minor a' |minima b' |maior:all a' |minima g' |final",
    "<d'_g'> |- <e'_a'> |double <g'_b'> |minima <e'_c''> |minor <f'_a'> |single:gap <g'_b'> |- <f'_a'> |- <e'_g'> |final",
    "g |- c |- g, |single c |minor d |single g, |- d |- c |-" },
  { sign = "bracket", text = "Pangelinguagloria.", curves = { 2, 4, 1 },
    "a c' +cis' |minima +dis'' e'' +fis'' +gis'' a'' |maior b +bes a |finalis",
    "<d'_e'*_a'> <+cis'_+dis'*_+gis'> <c''*_d''_g''*_a''> |single <+cis''*_+dis''_+fisis''_a''> - - - <cis''*_dis''_fisis''_a''> |single <+bes''*_c'''_e'''> <g_+bes_+cis'*> <+ges_+aes*_+ees'> |double",
    "<+cis'*_d'_g'> <+c'*_+dis'_g'> <+bes,_+cis*_+fis> |- <+fis*_g_+cis'> - - - <c,_d,*_a,> |- <c'_e'_g'> <+cis_e_g_+bes> <+des,_+aes,> |-" },
  { text = "A", curves = { 0, 0, 0 }, "g' |virgula", "<b_d'> |single", "g |-" },
  { text = "men.", curves = { 0, 0, 0 }, "g' |maior", "<c'_e'> |single", "c |-" },
  { text = "LaudaSion", curves = { 0, 0, 0 },
    "g' |finalis |repeat-start a' |minima |- b' |repeat-end g'",
    "<b_d'> |- |repeat-start <c'_e'> |- |double <d'_g'> |repeat-end <b_d'>",
    "g |- |- a |minima |- g |- g," },
  { text = "Etinpaxest.", curves = { 0, 0, 0 },
    "g' |single:gaps a' |single b' |double:gaps g' |final", "<b_d'> |- <c'_e'> |single <d'_g'> |- <b_d'> |final",
    "g |- a |- g |- g, |-" },
  { text = "Rex", curves = { 0, 0, 0 }, "g' |minima", "<b_d'> |single", "g |-" },
  { text = "pax.", curves = { 0, 0, 0 }, "|repeat-start a' |repeat-end", "|repeat-start <c'_e'> |repeat-end", "|- a |-" },
}
if study then
  expected = {
    { text = "Kyrie", curves = { 2, 0, 0 },
      "g' a' g' |minima f' g' |finalis", "<b_d'_g'> - - |single <a_c'_f'> <b_d'_g'> |double", "g - - |- f <g,_g> |-" },
    { key = "1b", text = "AgnusDei,quitollispeccatamundi:", curves = { 5, 0, 0 },
      "f' g' a' g' f' e' d' |minima d' f' g' a' a' bes' a' g' f' g' f' e' |maior",
      "<a_d'_f'> - - <g_bes_d'> - <a_+cis'_e'> <f_a_d'> |single <f_a_d'> <a_d'_f'> - - <c'_f'_a'> <d'_f'_bes'> <c'_e'_a'> - <a_d'_f'> <bes_d'_g'> - <g_a*_+cis'_e'> |single",
      "d - c bes, - a, <d,_d> |- d d - - f bes, c - d g, - <a,_e> |-" },
    { key = "1b", text = "misererenobis.", curves = { 3, 3, 0 },
      "a' bes' a' g' a' bes' g' a' |minor a' bes' g' f' e' d' |finalis",
      "<c'_f'_a'> <d'_f'_bes'> - <bes_+es'_g'> - - - <c'_f'_a'> |single <c'_f'_a'> - <bes_d'_g'> <a_d'_f'> <a_+cis'_e'> <f_a_d'> |double",
      "f bes, - <+es,_+es> - - - f |- f - g a a, <d,_a,_d> |-" },
  }
end

if listed then expected = dofile(P.root .. "/tests/geometry/organ_chant_list.lua")[arg[4]] end

local middles, letters = { 34, 34, 22 }, { c = 0, d = 1, e = 2, f = 3, g = 4, a = 5, b = 6 }
local codes = { is = 0xE262, isis = 0xE263, es = 0xE260, s = 0xE260, [""] = 0xE261, ["#"] = 0xE262, b = 0xE260, n = 0xE261 }
local function read_note(text, row)
  local plus, letter, alter, octave, star, tie = text:match("^(%+?)([a-g])([ies]*)([',]*)(%*?)([%^v]?)$")
  local shift = octave:sub(1, 1) == "," and -#octave or #octave
  return { y = (letters[letter] + 7 * (3 + shift) - middles[row]) / 2, sign = plus ~= "" and codes[alter] or nil, displaced = star ~= "",
    name = letter .. alter .. octave, tie = tie ~= "" and tie or nil }
end

-- The ties of one staff that the list has. events: { x1, x2 = of the heads, notes }, in order
local function check_ties(events, curves, label)
  local used, any = {}, false
  for e, event in ipairs(events) do
    for _, note in ipairs(event.notes) do
      if note.tie then
        any = true
        local what, after, target, signed = ("%sthe tie of %s in chord %d, "):format(label, note.name, e), events[e + 1], nil, false
        for _, other in ipairs(after and after.notes or {}) do if other.name == note.name then target = other end signed = signed or other.sign end
        if T.check(target, what .. "the same note follows") then
          local found
          for _, curve in ipairs(curves) do
            local away = curve.start.y - note.head.y
            if not used[curve] and curve.up == (note.tie == "^") and curve.start.x > event.x2 and curve.stop.x < after.x1
              and away * (curve.up and 1 or -1) > 0 and math.abs(away) < 0.75 and math.abs(curve.stop.y - target.head.y) < 0.75 then found = curve end
          end
          if T.check(found, what .. "is there") then
            used[found] = true
            T.check(found.start.x - event.x2 < 1 and after.x1 - found.stop.x < (signed and 2.4 or 1.3), what .. "from chord to chord")
          end
        end
      end
    end
  end
  for _, curve in ipairs(any and curves or {}) do
    local divided = curve.start.x > events[#events].x2 or curve.stop.x < events[1].x1 -- by a line break
    T.check(used[curve] or divided, label .. "no other tie")
  end
end
local function read_row(text, row)
  local out = {}
  for token in text:gmatch("%S+") do
    local item
    if token:sub(1, 1) == "|" then
      local type, reach = token:match("^|([%a%-]+):?(%a*)$")
      item = { bar = type ~= "-" and type or "none", reach = reach }
    elseif token:sub(1, 4) == "key:" then
      item = { key = token:sub(5) }
    elseif token == "-" or token == "." then
      item = { empty = true }
    elseif token == "r" or token == "R" then
      item = { rest = token == "r" and 0xE4E5 or 0xE4E4 }
    else
      local white = token:sub(1, 1) == "o"
      if white then token = token:sub(2) end
      item = { notes = {}, head = free and (white and 0xE0A3 or 0xE0A4) or nil }
      for note in token:gsub("[<>]", ""):gmatch("[^_]+") do item.notes[#item.notes + 1] = read_note(note, row) end
    end
    out[#out + 1] = item
  end
  return out
end

-- Each form of bar: its strokes, thin (1) or thick (2), its place if it is not the whole
-- staff, and its repeat dots on one staff.
local thin, thick = defaults.thinBarlineThickness, defaults.thickBarlineThickness
local forms = {
  single = { 1 }, maior = { 1 }, double = { 1, 1 }, finalis = { 1, 1 }, final = { 1, 2 },
  ["repeat-start"] = { 2, 1, dots = 2 }, ["repeat-end"] = { 1, 2, dots = 2 },
  minima = { 1, from = 1.2, to = 2.8 }, minimis = { 1, from = 2.25, to = 2.75 }, minor = { 1, from = -1.5, to = 1.5 },
  dominican = { 1, from = -1, to = 0.5 }, virgula = {}, none = {},
}

-- Everything in the units of the first staff, so that the three can be compared
local function shift(item, dy)
  item.y1, item.y2 = item.y1 + dy, item.y2 + dy
  if item.y then item.y = item.y + dy end
  for _, corner in ipairs(item.corners or {}) do corner[2] = corner[2] + dy end
  for _, point in ipairs(item.points or {}) do point.y = point.y + dy end
  local inside = item.inside
  if inside then item.inside = function(x, y) return inside(x, y - dy) end end
end

T.equal(#pdf.leaks, 0, "graphics state")
T.equal(#pdf, 3 * #expected, name .. ": staves")
for index, spec in ipairs(expected) do
  if spec.free ~= nil then free = spec.free end
  local sounding = { {}, {}, {} } -- the notes of each staff, for the ties
  local label = ("%s, system %d, "):format(name, index)
  local rows, items, all, bars, ys = {}, {}, {}, {}, {}
  for i = 1, 3 do rows[i] = pdf[3 * (index - 1) + i] end
  local first, unit = rows[1], rows[1].space
  for i, row in ipairs(rows) do
    ys[i] = (row.y - first.y) / unit
    T.near(row.x1, first.x1, 0.01, label .. "left end of staff " .. i)
    T.near(row.x2, first.x2, 0.01, label .. "right end of staff " .. i)
    -- a heading after a score comes after its last staff in the page
    local kept = {}
    for _, g in ipairs(row.text) do
      if g.page == row.page and (i < 3 or g.y > row.y - 2 * unit) then kept[#kept + 1] = g end
    end
    row.text = kept
    items[i] = reader.objects(row)
    for _, item in ipairs(items[i]) do
      shift(item, ys[i])
      item.row, all[#all + 1] = i, item
      if item.kind == "bar" then bars[#bars + 1] = item end
    end
    T.equal(#kind(items[i], "curve"), spec.curves[i], label .. "curves of staff " .. i)
  end
  T.equal(#rows[2].text + #rows[3].text, 0, label .. "no lyrics on the staves of the organ")
  local lines, text = P.lines(rows[1]), ""
  T.equal(#lines, 1, label .. "one line of lyrics")
  for _, line in ipairs(lines) do text = text .. line.text end
  T.equal((text:gsub("[-‐]", "")), spec.text, label .. "lyrics")

  -- the staves stand apart, and so does what is on them
  for i = 2, 3 do
    T.check(ys[i - 1] - ys[i] >= 10 - tol, label .. "distance of staff " .. i)
    local bottom, top = ys[i - 1] - 2, ys[i] + 2
    for _, item in ipairs(all) do
      if item.kind ~= "bar" and item.kind ~= "brace" and item.kind ~= "text" then
        if item.row == i - 1 then bottom = math.min(bottom, item.y1) elseif item.row == i then top = math.max(top, item.y2) end
      end
    end
    if i == 2 then for _, line in ipairs(lines) do bottom = math.min(bottom, (line.y - first.y) / unit) end end
    T.check(bottom - top >= 2 - tol, label .. ("white of %.2f above staff %d"):format(bottom - top, i))
  end

  -- the columns
  local columns, parsed = {}, {}
  for i = 1, 3 do parsed[i] = read_row(spec[i], i) end
  T.equal(#parsed[2], #parsed[1], label .. "columns of the list")
  T.equal(#parsed[3], #parsed[1], label .. "columns of the list")
  table.sort(bars, function(a, b) return a.x1 < b.x1 end)
  local heads, signs, rests, taken, dots = {}, {}, {}, 0, {}
  local virgulas = P.symbols(first, 0xE4CE)
  for i, row in ipairs(rows) do
    heads[i], signs[i], dots[i] = kind(items[i], "head"), kind(items[i], "sign"), 0
    rests[i] = kind(items[i], "rest")
    if free then T.equal(#kind(items[i], "stem"), 0, label .. "no stems on staff " .. i) end
    local count, glyph = (spec.key or "0#"):match("^(%d)(.)$")
    for _ = 1, tonumber(count) do
      local sign = table.remove(signs[i], 1)
      T.equal(sign and sign.code, codes[glyph], label .. "signature of staff " .. i)
      if sign then sign.kind = "prefix" end
    end
    T.equal(#P.symbols(row, i == 3 and 0xE062 or 0xE050), 1, label .. "clef of staff " .. i)
  end
  T.equal(#P.symbols(rows[1], 0xE062) + #P.symbols(rows[2], 0xE062) + #P.symbols(rows[3], 0xE050), 0, label .. "no other clef")

  local edge = 0 -- the right end of the column before
  local edges = { 0, 0, 0 } -- the same on each staff; for the accidentals of free chant, which can be under the note before
  for c = 1, #parsed[1] do
    local where = ("%scolumn %d, "):format(label, c)
    local x, right = nil, edge
    local function stand(at, what)
      if x then T.near(at, x, tol, where .. what) else x = at end
    end
    if parsed[1][c].bar then
      -- the strokes that this column has to have, each with its ends
      local wanted, most = {}, 0
      for i = 1, 3 do
        local item = parsed[i][c]
        local form = assert(forms[item.bar], item.bar)
        local top, bottom = ys[i] + (form.to or 2), ys[i] + (form.from or -2)
        if item.reach == "all" then top, bottom = ys[1] + 2, ys[3] - 2
        elseif item.reach == "gap" then top, bottom = ys[2] - 2, ys[3] + 2
        elseif i == 2 and item.reach == "" and not form.from then bottom = ys[3] - 2 end
        local own = {}
        if item.reach == "gaps" then
          local above = {}
          for k in ipairs(form) do above[k] = { y1 = ys[2] + 2, y2 = ys[1] - 2, width = thin } end
          wanted[#wanted + 1] = above
          top, bottom = ys[2] - 2, ys[3] + 2
        end
        for k, weight in ipairs(form) do own[k] = { y1 = bottom, y2 = top, width = weight == 1 and thin or thick } end
        if #own > 0 then wanted[#wanted + 1] = own end
        most = math.max(most, #own)
        for j = i, item.reach == "" and i == 2 and 3 or i do dots[j] = dots[j] + (form.dots or 0) end
      end
      if parsed[1][c].bar == "virgula" then
        local g = table.remove(virgulas, 1)
        if T.check(g, where .. "a virgula") and c < #parsed[1] then
          local x1, x2 = P.ink(g)
          stand(((x1 + x2) / 2 - first.x1) / unit, "the virgula")
        end
      end
      for _, own in ipairs(wanted) do
        -- each stroke is there once; those of one bar go from left to right
        local x1, x2, last
        for k, stroke in ipairs(own) do
          local found
          for b, bar in ipairs(bars) do
            if not found and not bar.used and math.abs(bar.y1 - stroke.y1) < tol and math.abs(bar.y2 - stroke.y2) < tol
              and math.abs(bar.x2 - bar.x1 - stroke.width) < tol and bar.x1 > (last or edge) and bar.x1 < (last or edge) + (last and 1 or math.huge) then
              found = bar
            end
          end
          if T.check(found, ("%sa stroke from %.2f to %.2f"):format(where, stroke.y1, stroke.y2)) then
            found.used, taken = true, taken + 1
            x1, x2, last = x1 or found.x1, found.x2, found.x2
          end
        end
        if x1 then
          stand((x1 + x2) / 2, "the bars of all staves stand together")
          right = math.max(right, x2)
          if c == #parsed[1] then -- or the lyrics, if they go on after it
            local ending, last = (first.x2 - first.x1) / unit, 0
            for _, text in ipairs(kind(items[1], "text")) do last = math.max(last, text.x2) end
            T.near(math.max(x2, last), ending, last > x2 and 0.1 or tol, where .. "the last bar ends the staves")
          end
        end
      end
      if x then T.check(x > edge, where .. "in order") end
    else
      for i = 1, 3 do
        local item = parsed[i][c]
        if item.key then
          local count, glyph = item.key:match("^(%d)(.)$")
          for k = 1, tonumber(count) do
            local sign = table.remove(signs[i], 1)
            if T.check(sign and sign.code == codes[glyph], where .. "a new signature on staff " .. i) then
              sign.kind = "prefix"
              if k == 1 then stand(sign.x1, "the new signatures") T.check(sign.x1 > edge, where .. "in order") end
              right = math.max(right, sign.x2)
            end
          end
        elseif item.rest then
          local rest = table.remove(rests[i], 1)
          if T.check(rest and rest.code == item.rest, where .. "a rest on staff " .. i) then
            stand((rest.x1 + rest.x2) / 2, "the rest of staff " .. i)
            T.check(rest.x1 > edge, where .. "in order")
            right = math.max(right, rest.x2)
          end
        elseif item.notes then
          local group, own = {}, ("staff %d, column %d"):format(i, c)
          for _ = 1, #item.notes do group[#group + 1] = table.remove(heads[i], 1) end
          if not T.equal(#group, #item.notes, where .. "heads on staff " .. i) then break end
          table.sort(group, function(a, b) return a.y < b.y end)
          for k = 2, #group do -- two heads at one height: the displaced one is further from the column
            local a, b, lower, upper = group[k - 1], group[k], item.notes[k - 1], item.notes[k]
            if x and math.abs(a.y - b.y) < tol and lower.displaced ~= upper.displaced
              and (math.abs((a.x1 + a.x2) / 2 - x) > math.abs((b.x1 + b.x2) / 2 - x)) ~= lower.displaced then
              group[k - 1], group[k] = b, a
            end
          end
          local x1, x2 = math.huge, -math.huge
          for k, note in ipairs(item.notes) do
            local head = group[k]
            head.event, head.chord, note.head = own, #group > 1, head
            if item.head then T.equal(head.code, item.head, where .. "colour of the heads on staff " .. i) end
            T.near(head.y - ys[i], note.y, tol, ("%sheight of note %d on staff %d"):format(where, k, i))
            if not note.displaced then stand((head.x1 + head.x2) / 2, ("note %d of staff %d"):format(k, i)) end
            x1, x2 = math.min(x1, head.x1), math.max(x2, head.x2)
          end
          T.check(x1 > edge, where .. "in order on staff " .. i)
          table.insert(sounding[i], { x1 = x1, x2 = x2, notes = item.notes })
          for k = #item.notes, 1, -1 do
            if item.notes[k].sign then
              local place
              for s, sign in ipairs(signs[i]) do
                if not place and sign.x2 < x2 and sign.code == item.notes[k].sign and math.abs(sign.y - group[k].y) < tol then place = s end
              end
              if T.check(place, ("%sthe accidental of note %d on staff %d"):format(where, k, i)) then
                local sign = table.remove(signs[i], place)
                sign.event, sign.chord = own, #group > 1
                T.check(sign.x1 > (free and edges[i] or edge), where .. "the accidental comes after the column before")
              end
            end
          end
          for _, other in ipairs(items[i]) do
            if (other.kind == "stem" or other.kind == "leger" or other.kind == "flag") and other.x1 < x2 + 0.1 and other.x2 > x1 - 0.1 then
              other.event, other.chord = own, #group > 1
            end
          end
          right, edges[i] = math.max(right, x2), x2
        end
      end
    end
    edge = right
  end
  for i = 1, 3 do check_ties(sounding[i], kind(items[i], "curve"), label .. "staff " .. i .. ", ") end
  T.equal(taken, #bars, label .. "no other strokes of bars")
  T.equal(#virgulas, 0, label .. "no other virgula")
  for i = 1, 3 do
    T.equal(#heads[i], 0, label .. "no other heads on staff " .. i)
    T.equal(#signs[i], 0, label .. "no other accidentals on staff " .. i)
    if free then T.equal(#rests[i], 0, label .. "no other rests on staff " .. i) end
    T.equal(#P.symbols(rows[i], 0xE044), dots[i], label .. "repeat dots of staff " .. i)
  end

  -- what joins the staves: drawn after the last one
  local sign = spec.sign or "brace"
  for i = 1, 2 do T.equal(#P.symbols(rows[i], 0xE000, 0xE003, 0xE004), 0, label .. "no sign before staff " .. i) end
  local brace, ends = P.symbols(rows[3], 0xE000), P.symbols(rows[3], 0xE003, 0xE004)
  T.equal(#brace, sign == "brace" and 1 or 0, label .. "braces")
  T.equal(#ends, sign == "bracket" and 2 or 0, label .. "ends of a bracket")
  local top, bottom = rows[2].y + 2 * unit, rows[3].y - 2 * unit
  if brace[1] then
    local x1, x2, y1, y2 = P.ink(brace[1])
    T.near(y2, top, 0.05 * unit, label .. "the brace begins at the right hand")
    T.near(y1, bottom, 0.05 * unit, label .. "the brace ends at the left hand")
    T.near((x2 - x1) / unit, 1.4, 0.05, label .. "width of the brace, for two staves")
    T.near((first.x1 - x2) / unit, 0.3, 0.05, label .. "the brace is before the staves")
  end
  local line, stroke = 0, 0
  for _, row in ipairs(rows) do
    for _, r in ipairs(row.rules) do
      if r.x1 < first.x1 - 0.1 * unit then
        stroke = stroke + 1
        T.check(math.abs(r.y2 - top) < 0.5 * unit and math.abs(r.y1 - bottom) < 0.5 * unit, label .. "the bracket joins the two staves of the organ")
      elseif r.x1 < first.x1 + 0.1 * unit and r.y2 - r.y1 > unit then
        line = line + 1
        T.near(r.y2, first.y + 2 * unit, 0.1 * unit, label .. "the first line begins at the voice")
        T.near(r.y1, bottom, 0.1 * unit, label .. "the first line ends at the left hand")
      end
    end
  end
  T.equal(line, 1, label .. "one line at the beginning")
  T.equal(stroke, sign == "bracket" and 1 or 0, label .. "strokes before the staves")

  local count = clear.pairs(all, stem_width, function(ok, message) T.check(ok, label .. message) end)
  T.check(count > 40, label .. "pairs compared")
end

-- each syllable is under the note that it belongs to
local syllables = 0
for _, score in ipairs(scores) do
  for _, system in ipairs(score.systems) do
    local centres = {}
    for _, op in ipairs(system.objects) do
      if op.role == "note" and not op.displaced then centres[op.id] = op.center end
      if op.role == "syllable" and not op.bar then
        syllables = syllables + 1
        T.equal(op.staff, "vocal", "the lyrics are under the staff of the voice")
        T.near(op.center, centres[op.note], 1e-6, "a syllable is under its note")
      end
    end
  end
end
T.check(syllables > 5, "syllables compared")
T.finish((listed and arg[4] .. " " or study and "organ study " or "organ ") .. name)
