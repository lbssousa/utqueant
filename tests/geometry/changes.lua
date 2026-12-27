-- Measures clef and key changes in the PDF of changes.tex, without the package's
-- own report. Usage: texlua changes.lua file.pdf font
local P = dofile((os.getenv("UTQUEANT_ROOT") or ".") .. "/tests/pdf.lua")
local T = dofile(P.root .. "/tests/lib.lua")
local tolerance = 0.05 -- pt
local mm = 72.27 / 25.4
local systems = P.systems(arg[1])
local head, virgula = 0xE0A4, 0xE4CE
local glyph_distance = P.glyph_distance(arg[2])

-- Written out here, apart from the tables of the package: the glyph of each
-- clef, its small form, its height, the note on the centre line and the notes
-- that carry the signs of a signature.
local clefs = {
  treble = { glyph = 0xE050, small = 0xE07A, y = -1, centre = "b4", sharps = "f5 c5 g5 d5 a4 e5 b4", flats = "b4 e5 a4 d5 g4 c5 f4" },
  treble_8 = { glyph = 0xE052, small = 0xE052, y = -1, centre = "b3", sharps = "f4 c4 g4 d4 a3 e4 b3", flats = "b3 e4 a3 d4 g3 c4 f3" },
  bass = { glyph = 0xE062, small = 0xE07C, y = 1, centre = "d3", sharps = "f3 c3 g3 d3 a2 e3 b2", flats = "b2 e3 a2 d3 g2 c3 f2" },
  alto = { glyph = 0xE05C, small = 0xE07B, y = 0, centre = "c4", sharps = "f4 c4 g4 d4 a3 e4 b3", flats = "b3 e4 a3 d4 g3 c4 f3" },
  tenor = { glyph = 0xE05C, small = 0xE07B, y = 1, centre = "a3", sharps = "f3 c4 g3 d4 a3 e4 b3", flats = "b3 e4 a3 d4 g3 c4 f3" },
}
local printed = { ["#"] = 0xE262, ["~"] = 0xE260, ["="] = 0xE261 }
-- strokes of the bars and their heights; the virgula is a glyph
local bars = { ["^"] = { 1, 2.25, 2.75 }, ["|"] = { 1, -2, 2 }, ["||"] = { 2, -2, 2 }, ["'"] = { 1, 1.2, 2.8 }, [";"] = { 1, -1.5, 1.5 }, [","] = { 0 } }
local function step(name) return ("cdefgab"):find(name:sub(1, 1)) + 7 * tonumber(name:sub(2)) end
local function height(name, clef) return (step(name) - step(clefs[clef].centre)) / 2 end

-- A score as text: the clef and the key at its start; notes, each with the sign
-- that must be printed before it; ">bass", a small clef; "k-2", a signature;
-- "k0", the naturals for the one in force; bars, as above; "(" and ")", around
-- the notes of a group. Everything is in the order in which it must be printed.
local function parse(text)
  local score, clef, key, inside = { notes = {}, gaps = { {} } }, nil, nil, false
  for token in text:gmatch("%S+") do
    local gap = score.gaps[#score.notes + 1]
    if not clef then clef = token
    elseif not key then key = tonumber(token)
    elseif token == "(" then gap.opens = true
    elseif token == ")" then inside = false
    elseif clefs[token:sub(2)] then
      clef = token:sub(2)
      gap[#gap + 1] = { kind = "clef", clef = clef }
    elseif token:match("^k%-?%d$") then
      local new = tonumber(token:sub(2))
      gap[#gap + 1] = { kind = "key", clef = clef, key = new, old = key }
      key = new
    elseif bars[token] then gap[#gap + 1] = { kind = "bar", bar = bars[token] }
    else
      gap.inside = inside
      inside = inside or gap.opens
      local sign, name = token:match("^([#~=]?)(%w+)$")
      score.notes[#score.notes + 1] = { clef = clef, key = key, sign = printed[sign], y = height(name, clef) }
      score.gaps[#score.notes + 1] = {}
    end
  end
  return score
end
-- the signs of a signature, or the naturals that cancel the old one
local function signature(key, old, clef)
  local out, shown = {}, key ~= 0 and key or old
  for name in (shown > 0 and clefs[clef].sharps or clefs[clef].flats):gmatch("%S+") do
    if #out == math.abs(shown) then break end
    out[#out + 1] = { code = key == 0 and printed["="] or key > 0 and printed["#"] or printed["~"], y = height(name, clef) }
  end
  return out
end

local seen = {}
local function count(what) seen[what] = (seen[what] or 0) + 1 end
local small -- how much smaller the clefs of the changes are
do
  local sizes = {}
  for _, system in ipairs(systems) do
    for _, g in ipairs(system.music) do
      if g.codes[1] == 0xE050 or g.codes[1] == 0xE07A then
        local _, _, y1, y2 = P.ink(g)
        sizes[g.codes[1]] = y2 - y1
      end
    end
  end
  small = sizes[0xE07A] / sizes[0xE050]
  T.check(small > 0.6 and small < 0.8, ("a clef change has %.2f of the size"):format(small))
end

local at = 0
-- One line, from the note `first` on. Returns the last note and the line's signs.
local function check_line(label, system, score, first)
  local space = system.space
  local items = {}
  for _, g in ipairs(system.music) do
    local x1, x2, y1, y2 = P.ink(g)
    items[#items + 1] = { glyph = g, code = g.codes[1], x1 = x1, x2 = x2, y1 = y1, y2 = y2, y = (g.y - system.y) / space }
  end
  for _, r in ipairs(P.strokes(system)) do
    local last = items[#items]
    if last.strokes and r.x1 - last.x2 < 0.6 * space then
      last.strokes, last.x2 = last.strokes + 1, r.x2
    else
      items[#items + 1] = { strokes = 1, x1 = r.x1, x2 = r.x2, y1 = r.y1, y2 = r.y2 }
    end
  end
  table.sort(items, function(a, b) return a.x1 < b.x1 end)
  local index, signs = 0, {}
  -- before: the white before the item, in spaces; least: it may be more
  local function take(what, code, y, before, least)
    index = index + 1
    local item, name = items[index], ("%s, item %d, %s"):format(label, index, what)
    if not T.check(item, name .. " is missing") then return nil end
    if code then
      T.equal(item.code and ("%X"):format(item.code), ("%X"):format(code), name)
      if item.y then T.near(item.y, y, tolerance / space, name .. ": height") end
    end
    if before then
      local white = (item.x1 - items[index - 1].x2) / space
      if least then T.check(white >= before - tolerance / space, ("%s: %.2f before it, and %.2f are needed"):format(name, white, before))
      else T.near(white, before, tolerance / space, name .. ": white before it") end
    end
    return item
  end
  local function take_signature(list, before, least)
    for i, sign in ipairs(list) do
      signs[#signs + 1] = take("sign of the signature", sign.code, sign.y, i == 1 and before or 0.1, i == 1 and least)
    end
  end
  local start = score.notes[first]
  local clef = take("the clef", clefs[start.clef].glyph, clefs[start.clef].y)
  if not clef then return end
  T.near((clef.glyph.x - system.x1) / space, 0.5, tolerance / space, label .. ": place of the clef")
  T.near(clef.glyph.size, 4 * space, tolerance, label .. ": size of the clef")
  if start.key ~= 0 then take_signature(signature(start.key, 0, start.clef), 0.5) end
  signs = {} -- only those of the changes
  local last = first - 1 + #P.symbols(system, head)
  for i = first, last + 1 do
    local gap, before, least = score.gaps[i], 2, false
    local ending = i == last + 1
    if i > first then
      local inside = gap.inside
      before, least = ending and 2 or inside and 0.35 or 1.5, true
      -- Without a bar the courtesy gap is exact in these examples.
      if ending then least = false end
      local previous, bar_gap
      for j, item in ipairs(gap) do
        local bar_next = gap[j + 1] and gap[j + 1].kind == "bar"
        if previous == "bar" and item.kind == "clef" then
          before, least = 1, false
          count(ending and "courtesy after comma" or "clef after comma")
        end
        if not previous and (item.kind == "bar" or bar_next) then before, least = 0.5, true end
        if not ending and not previous and item.kind == "clef" and not bar_next and score.clef_gap then
          before, least = score.clef_gap, false
        end
        if item.kind == "clef" then
          local found = take("the new clef", clefs[item.clef].small, clefs[item.clef].y, before, least)
          if not found then return end
          signs[#signs + 1] = found
          local size = clefs[item.clef].small == clefs[item.clef].glyph and small or 1
          T.near(found.glyph.size, 4 * space * size, tolerance, label .. ": size of the new clef")
          before, least = 1, false
          if inside then before = 0.7 end
        elseif item.kind == "key" then
          if previous then before, least = previous == "bar" and bar_gap or 0.5, false end
          take_signature(signature(item.key, item.old, item.clef), before, least)
          before, least = 2, bar_gap ~= nil
          count(item.key == 0 and "naturals" or "signature")
        else
          bar_gap = (item.bar == bars["'"] or item.bar == bars["^"]) and 1.5 or 1
          local found = item.bar[1] == 0 and take("the bar", virgula, 2, before, least) or take("the bar", nil, nil, before, least)
          if not found then return end
          T.equal(found.strokes or 0, item.bar[1], label .. ": strokes of the bar")
          if item.bar[1] > 0 then
            T.near((found.y1 - system.y) / space, item.bar[2], tolerance, label .. ": lower end of the bar")
            T.near((found.y2 - system.y) / space, item.bar[3], tolerance, label .. ": upper end of the bar")
          end
          before, least = 0.5, true
        end
        previous = item.kind
        if ending and item.kind ~= "bar" then count("courtesy " .. item.kind) end
      end
    end
    if not ending then
      local note = score.notes[i]
      if note.sign then
        take("accidental", note.sign, note.y, before, least)
        before, least = 0.2, false
      end
      if not take("note " .. i, head, note.y, before, least) then return end
    end
  end
  T.equal(#items, index, label .. ": symbols")
  local final = score.gaps[last + 1]
  local kind = #final > 0 and final[#final].kind or "note"
  local white = (system.x2 - items[#items].x2) / space
  T.near(white, kind == "note" and 1 or kind == "bar" and 0 or 0.5, tolerance / space, label .. ": the end of the staff after a " .. kind)

  -- texts and slurs keep away from the signs
  for _, sign in ipairs(signs) do
    for _, text in ipairs(P.lines(system)) do
      for _, g in ipairs(text.glyphs) do
        if g.x < sign.x2 and g.x + g.width > sign.x1 then
          count(g.y > system.y and "text above" or "text below")
          if g.y > system.y then T.check(g.y >= sign.y2 + 0.6 * space - tolerance, label .. ": a text above touches a sign")
          else T.check(g.y + 0.38 * g.size <= sign.y1 - 0.6 * space + tolerance, label .. ": a text below touches a sign") end
        end
      end
    end
    for _, curve in ipairs(system.curves) do
      local least, up, down = math.huge, false, false
      for _, p in ipairs(P.points(curve, 200)) do
        least = math.min(least, glyph_distance(sign.glyph, space, p.x, p.y))
        if p.x > sign.x1 and p.x < sign.x2 then
          if p.y > (sign.y1 + sign.y2) / 2 then up = true else down = true end
        end
      end
      T.check(least > 0.1 * space, ("%s: a slur is %.2f from a sign"):format(label, least / space))
      T.check(not (up and down), label .. ": a slur crosses a sign")
      -- a slur cut by the line break ends beyond the signs that end the line
      local x, y = (curve.outer[7] + curve.inner[7]) / 2, (curve.outer[8] + curve.inner[8]) / 2
      if kind ~= "bar" and math.abs(x - system.x2) < tolerance and sign.x1 > items[#items - #signs].x2 then
        count("cut slur")
        T.check(up and y > sign.y2 + 0.14 * space or down and y < sign.y1 - 0.14 * space, label .. ": a cut slur falls beside a courtesy sign")
      end
      if up or down then count(up and "slur over a sign" or "slur under a sign") end
    end
  end
  return last
end

-- width: only for lines that must be justified
local function check(name, width, lines, text, justify_last, clef_gap)
  local score, first, line = parse(text), 1, 0
  score.clef_gap = clef_gap
  while first <= #score.notes do
    line, at = line + 1, at + 1
    local label = ("%s, line %d"):format(name, line)
    if not T.check(systems[at], label .. " is missing") then return end
    local last = check_line(label, systems[at], score, first)
    if not last or last < first then return end
    if last < #score.notes or justify_last then
      T.near(systems[at].x2 - systems[at].x1, width * mm, tolerance, label .. ": justified")
    end
    first = last + 1
  end
  T.check(line >= lines, ("%s: %d lines"):format(name, line))
end

check("clefs", 170, 1, "treble 0 g4 b4 >bass c3 #f3 >treble_8 g3 >alto c4 >tenor a3 ~b3 >treble g4", false, 3.3)
check("clefs and bars", 170, 1, "treble 0 g4 >bass | c3 >alto ' ~b3 >treble || g4 , >treble_8 g3")
check("signatures and bars", 170, 1, "treble 0 g4 | k3 c5 =c5 || k-2 b4 =b4 ; k0 ~b4 g4")
check("signatures", 170, 1, "treble 0 g4 k3 c5 =c5 k-2 b4 =b4 k0 ~b4 g4")
check("both", 170, 1, "treble 1 g4 >bass | k-3 c3 e3 >treble k2 f4 >alto k0 #f4")
check("invisible and useless", 170, 1, "treble 0 g4 >bass c3 c3 >treble g4 | g4 | k2 f4")
check("breaks, clefs", 45, 4, "treble 0 g4 g4 g4 g4 g4 >bass c3 c3 c3 c3 c3 >treble_8 g3 g3 g3 g3 g3 >tenor c4 c4 c4 c4 c4", true)
check("breaks, signatures", 47, 4, "treble 0 g4 g4 g4 g4 g4 k3 c5 c5 c5 c5 c5 k-4 g4 g4 g4 g4 g4 k0 g4 g4 g4 g4 g4", true)
check("breaks, both and bars", 52, 3, "treble 0 g4 g4 g4 g4 g4 >bass | k2 d3 d3 d3 d3 d3 >treble ' k0 g4 g4 g4 g4 g4", true)
check("breaks, both", 52, 3, "treble 0 g4 g4 g4 g4 g4 >bass k2 d3 d3 d3 d3 d3 >alto k0 c4 c4 c4 c4 c4")
check("after the last note", 170, 1, "treble -1 g4 >bass k0")
check("after the last note, with a bar", 170, 1, "treble 0 g4 >bass || k-2")
check("melisma", 170, 1, "treble 0 ( g4 a4 >bass c3 ) ( d3 e3 ) k-2 ( d3 e3 ) >treble ( g4 a4 ) g4")
check("melisma, narrow", 40, 2, "treble 0 ( d5 c5 ) ( b4 >bass d3 ) ( c3 d3 k-2 d3 e3 ) >treble ( g4 a4 ) g4")
check("cut group", 42, 2, "treble 0 ( g4 a4 g4 a4 g4 f4 g4 a4 k4 a4 b4 a4 b4 a4 b4 a4 b4 a4 )", true)
check("cut group, slur below", 38, 2, "treble 0 ( e5 d5 e5 d5 e5 d5 e5 d5 >treble_8 e4 d4 e4 d4 e4 d4 e4 d4 e4 )", true)
check("texts", 170, 1, "bass 0 d3 >treble | k5 a4 b4 >treble_8 b3 a3")
check("minima", 170, 1, "treble 0 g4 ' k3 =g4 ' k-2 g4 ' k0 g4")
check("minimis", 170, 1, "treble 0 g4 ^ k3 =g4 ^ k-2 g4 ^ k0 g4")
check("comma", 170, 1, "treble 0 g4 , >bass k2 d3 , k0 d3 , >treble")
check("breaks, comma", 48, 2, "treble 0 g4 g4 g4 g4 g4 , >bass d3 d3 d3 d3 d3 , >treble k2 g4 g4 g4 g4 g4", true)
check("inherited divisions", 100, 1, "treble 0 g4 , >bass d3 ' k2 d3 ^ k0 d3")
check("invisible after comma", 100, 1, "treble 0 g4 , >bass d3", true)
check("final invisible after comma", 100, 1, "treble 0 g4 , >bass", true)
T.equal(#systems, at, "number of systems")
for what, least in pairs {
  ["courtesy after comma"] = 3, ["clef after comma"] = 2, ["courtesy clef"] = 5, ["courtesy key"] = 5, naturals = 5, signature = 8, ["text above"] = 5, ["text below"] = 5,
  ["slur over a sign"] = 2, ["cut slur"] = 5, ["slur under a sign"] = 4,
} do
  T.check((seen[what] or 0) >= least, ("only %d cases of: %s"):format(seen[what] or 0, what))
end
T.finish("changes " .. arg[2])
