-- Chord symbols in the PDF, against a list written by hand: the letters and accidentals of
-- each one, the note it stands over, one row for each system, and white around it.
-- Usage: texlua tests/geometry/symbols.lua file.pdf font [study]
-- With study, the file is examples/corpus/symbols.tex, else tests/geometry/symbols.tex.
local P = dofile((os.getenv("UTQUEANT_ROOT") or ".") .. "/tests/pdf.lua")
local T = dofile(P.root .. "/tests/lib.lua")
local pdf, name, study = P.systems(arg[1]), arg[2], arg[3] == "study"
local defaults = {} -- of the settings, from the only place that has them
for field, setting in pairs(require("utqueant.layout").distances) do defaults[field:match("^chord_symbol_(.*)") or field] = setting[2] end
local reader = assert(loadfile(P.root .. "/tests/objects.lua"))(P, name)

-- staves: 1 by default. Then each symbol, and its note as staff.number, counted from the
-- left among the heads and rests of that staff. The first system states the default size.
-- size, distance and the like: settings that
-- are not the defaults. signs: how many accidentals the music font draws.
-- ends: the last bar ends the staff, and the symbol ends there too.
-- tight: the symbols alone decide the distances, which are the least ones.
-- same: of the same score as the system before, so the rows are at the same height.
local expected = {
  { size = 2.0, "F#m 1.1", "Bb7M 1.2", "G7 1.3", "Am7/C 1.6", "D7/F# 1.7", "Ebm7(b5) 1.8", "C7M(#11) 1.9", "N.C. 1.10", "Fxdim 1.11" },
  { "F7M 1.1", "Bb 1.2", "F7M(9) 1.3", "C/E 1.5", "Dm 1.6", "Gm 1.7", "A#m 1.12" },
  { "F#m7 1.1", "B7 1.2", "B6 1.3" },
  { same = true, "E 1.1", "Gaug 1.2", "C 1.3" },
  { staves = 2, "C 1.2", "G7(b9,#11) 2.2" },
  { staves = 3, "Dm 1.1", "Gm/Bb 2.2", "A 2.3", "Dm 2.4" },
  { staves = 4, "C 4.1", "F 1.2" },
  { "Fmaj7 1.1", "Cmaj9 1.2", "Cm(maj7) 1.3", "G7(#5) 1.4" },
  { "FM7 1.1", "CM13(#11) 1.2", "CmM7 1.3" },
  { "Fmaj7 1.1", "C-7b5/Bb 1.2", "Gmin 1.3" },
  { distance = 0, "H7_#b& 1.1", "Cx# 1.2" },
  { size = 1.8, distance = 1.5, "C#m 1.1", "Bbb 1.3" },
  { "C 1.2" },
  { "F 1.1" }, {},
  { ends = true, "C7M(#11) 1.2" }, { ends = true, staves = 2, "C7M(#11) 1.2" },
  { "C 1.1" },
  { tight = true, staves = 2, "C7(b9,#11) 1.2", "Dm7(b5) 1.3", "C7(b9,#11) 1.6" },
  { signs = 5, "Hb7 1.1", "Hx#b 1.2", "Cbbb 1.3" },
  { separation = 3, clearance = 4, sign_height = 1.5, sign_space = 0.1, "F# 1.1", "Bb 1.3", "D#m 1.4" },
  { colour = "0.8 0 0", "F#m7(b5) 1.1" },
}
if study then
  local function piece(seventh)
    return { "N.C. 1.1", "F 1.2", "F/A 1.4", "Gm7 1.5", "Dm 1.6", "C 1.9" },
      { same = true, "C7 1.1", seventh .. " 1.2", "Bb 1.3", "F/C 1.4", "Bb6 1.5", "C7(b9) 1.6", "F 1.9" }
  end
  local a, b = piece("F7M")
  local c, d = piece("Fmaj7")
  expected = { a, b, c, d }
end

-- what a program copies for each accidental, and what is drawn
local copied = { ["♭"] = "b", ["♯"] = "#", ["♯♯"] = "x", ["♭♭"] = "bb" }
local drawn = { b = 0xE260, ["#"] = 0xE262, x = 0xE263, bb = 0xE264 }
local tol, at, seen, rows = 0.02, 0, 0, {}
for number, wanted in ipairs(expected) do
  local label = "system " .. number
  setmetatable(wanted, { __index = defaults })
  local staves, items, letters, signs = {}, {}, {}, {}
  for i = 1, wanted.staves or 1 do staves[i] = assert(pdf[at + i], label) end
  at = at + #staves
  local top = staves[1]
  local space = top.space
  local function add(system)
    for _, item in ipairs(reader.objects(system)) do
      -- to the coordinates of the highest staff
      local dx, dy = (system.x1 - top.x1) / space, (system.y - top.y) / space
      item.x1, item.x2, item.y1, item.y2 = item.x1 + dx, item.x2 + dx, item.y1 + dy, item.y2 + dy
      for _, p in ipairs(item.points or {}) do p.x, p.y = p.x + dx, p.y + dy end
      items[#items + 1] = item
      local sign = item.glyph and copied[utf8.char(table.unpack(item.glyph.codes))]
      if sign then
        item.kind, item.sign, signs[#signs + 1] = "symbol", sign, item
        local _, ink = P.font_ink(name, drawn[sign])
        for side = 1, 4 do T.near(item.glyph.ink[side], ink[side], 1e-6, label .. ": the glyph of " .. sign) end
      end
    end
    for _, g in ipairs(system.text) do
      if g.font:find("LMSans") then letters[#letters + 1] = g end
    end
  end
  local heads = {}
  for i, system in ipairs(staves) do
    local before = #items
    add(system)
    heads[i] = {}
    for k = before + 1, #items do
      if items[k].kind == "head" or items[k].kind == "rest" or items[k].code == 0xE0A0 then table.insert(heads[i], items[k]) end
    end
    table.sort(heads[i], function(a, b) return a.x1 < b.x1 end)
    for k = #heads[i], 2, -1 do -- the notes of a chord, and a shared head
      if heads[i][k].x1 - heads[i][k - 1].x1 < 0.1 then table.remove(heads[i], k) end
    end
  end

  -- the symbols: what stands together
  local size, distance = wanted.size * space, wanted.distance
  local parts, baseline, lowest = {}, nil, 0
  for _, g in ipairs(letters) do
    local x, y = (g.x - top.x1) / space, (g.y - top.y) / space
    baseline = baseline or y
    T.near(y, baseline, tol, label .. ": one baseline")
    T.near(g.size, size, 0.02, label .. ": size of the letters")
    local ink = P.text_font(g)
    lowest = math.min(lowest, ink[2] * g.size / space)
    parts[#parts + 1] = { x1 = x, x2 = x + g.width / space, text = utf8.char(table.unpack(g.codes)) }
  end
  local capital = 0.694 * size / space -- of Latin Modern Sans
  for _, sign in ipairs(signs) do
    local flat = sign.sign:sub(1, 1) == "b"
    if flat then
      T.near(sign.y1, baseline, 0.03, label .. ": a flat stands on the baseline")
    else
      T.near((sign.y1 + sign.y2) / 2, baseline + capital / 2, 0.03, label .. ": a sharp is in the middle")
    end
    if sign.sign == "#" then T.near(sign.y2 - sign.y1, wanted.sign_height * capital, 0.04, label .. ": the height of a sharp") end
    lowest = math.min(lowest, sign.y1 - baseline)
    parts[#parts + 1] = { x1 = sign.x1, x2 = sign.x2, text = sign.sign, sign = true }
  end
  table.sort(parts, function(a, b) return a.x1 < b.x1 end)
  for i = 2, #parts do
    local gap = parts[i].x1 - parts[i - 1].x2
    if parts[i].sign and not parts[i - 1].sign and gap < 1 then parts[i - 1].sign_gap = gap end
  end
  local found = {}
  for _, part in ipairs(parts) do
    local last = found[#found]
    if last and part.x1 - last.x2 < 0.7 then
      last.text, last.x2 = last.text .. part.text, part.x2
    else
      found[#found + 1] = part
    end
  end

  T.equal(#found, #wanted, label .. ": symbols")
  if wanted.signs then T.equal(#signs, wanted.signs, label .. ": accidentals of the music font") end
  if wanted.colour then
    for _, g in ipairs(letters) do T.equal(g.colour, wanted.colour, label .. ": the colour of a letter") end
    for _, sign in ipairs(signs) do T.equal(sign.glyph.colour, wanted.colour, label .. ": the colour of an accidental") end
  end
  if wanted.sign_space then
    for _, part in ipairs(parts) do -- a sharp at the end of its letter
      if part.sign_gap then T.near(part.sign_gap, wanted.sign_space * wanted.size, 0.02, label .. ": white before an accidental") end
    end
  end
  local edge = 2 + reader.font.defaults.staffLineThickness / 2
  for i, symbol in ipairs(found) do
    seen = seen + 1
    local text, staff, note = (wanted[i] or "? 1.1"):match("^(%S+) (%d+)%.(%d+)$")
    T.equal(symbol.text, text, ("%s, symbol %d"):format(label, i))
    local head = heads[tonumber(staff)][tonumber(note)]
    if T.check(head, label .. ": the note of " .. text) then
      T.near(symbol.x1, head.x1, 0.03, label .. ": " .. text .. " begins over its note")
    end
    T.check(symbol.x2 <= (top.x2 - top.x1) / space + tol, label .. ": " .. text .. " inside the line")
    if found[i + 1] then T.check(found[i + 1].x1 - symbol.x2 >= wanted.separation - tol, label .. ": white after " .. text) end
    if wanted.tight and found[i + 1] then T.near(found[i + 1].x1 - symbol.x2, wanted.separation, 0.15, label .. ": no more white than needed after " .. text) end
    for _, item in ipairs(items) do
      if item.kind ~= "symbol" and item.kind ~= "text" then
        local side = wanted.clearance
        if item.corners then -- the highest point of its edges over the symbol
          for k, a in ipairs(item.corners) do
            local b = item.corners[k % #item.corners + 1]
            for step = 0, 400 do
              local x, y = a[1] + (b[1] - a[1]) * step / 400, a[2] + (b[2] - a[2]) * step / 400
              if x > symbol.x1 - side and x < symbol.x2 + side then edge = math.max(edge, y) end
            end
          end
          goto next
        end
        for _, p in ipairs(item.points or { { x = item.x1, y = item.y2 }, { x = item.x2, y = item.y2 } }) do
          if item.points and p.x > symbol.x1 - side and p.x < symbol.x2 + side
            or not item.points and item.x1 < symbol.x2 + side and item.x2 > symbol.x1 - side then
            edge = math.max(edge, p.y)
          end
        end
        ::next::
      end
    end
    for _, system in ipairs(staves) do -- the other texts, which need more room at their sides
      for _, g in ipairs(system.text) do
        local x1, x2 = (g.x - top.x1) / space, (g.x + g.width - top.x1) / space
        if not g.font:find("LMSans") and g.y > top.y and x1 < symbol.x2 + 0.9 and x2 > symbol.x1 - 0.9 then
          edge = math.max(edge, (g.y - top.y + P.text_font(g)[4] * g.size) / space)
        end
      end
    end
  end
  if wanted.ends then
    local right = 0
    for _, item in ipairs(items) do
      if item.kind == "bar" then right = math.max(right, item.x2) end
    end
    T.near(right, (top.x2 - top.x1) / space, tol, label .. ": the bar ends the staff")
    T.near(found[#found].x2, right, 0.15, label .. ": the symbol ends at the bar")
  end
  if not baseline then goto continue end
  -- the row is as low as the music allows
  local row = { label = label, lowest = lowest, height = baseline - edge, distance = distance }
  if wanted.same then
    local before = rows[#rows]
    before.lowest = math.min(before.lowest, row.lowest)
    row.lowest, before.next = before.lowest, row
  end
  rows[#rows + 1] = row
  ::continue::
end
for _, row in ipairs(rows) do
  local lowest = row.next and row.next.lowest or row.lowest
  T.near(row.height + lowest, row.distance, 0.06, row.label .. ": the white below the row")
end
T.equal(at, #pdf, "staves in the PDF")
T.check(seen > (study and 10 or 40), "symbols: " .. seen)
T.finish("symbols " .. name)
