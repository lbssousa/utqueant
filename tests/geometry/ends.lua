-- Measures the room at both ends of the lines in the PDF of ends.tex, without
-- the package's own report. Usage: texlua ends.lua file.pdf font
local P = dofile((os.getenv("UTQUEANT_ROOT") or ".") .. "/tests/pdf.lua")
local T = dofile(P.root .. "/tests/lib.lua")
local tolerance = 0.05 -- pt
local mm = 72.27 / 25.4
local systems = P.systems(arg[1])
local heads, virgula = { 0xE0A4, 0xE0A0 }, 0xE4CE
local before_music, after_music = 2, 1 -- staff spaces

-- White from the clef, or from the last of `signs` signs of a signature, to the
-- first ink, and from the last ink to the end of the staff; the kind of the
-- last ink; how far the texts are from both ends; how many notes there are.
local function measure(system, signs)
  local glyphs, line = {}, {}
  for _, g in ipairs(system.music) do glyphs[#glyphs + 1] = g end
  table.sort(glyphs, function(a, b) return a.x < b.x end)
  local _, edge = P.ink(glyphs[signs + 1])
  local first, last = math.huge, -math.huge
  local function add(x1, x2, kind)
    first = math.min(first, x1)
    if x2 > last then last, line.kind = x2, kind end
  end
  for i = signs + 2, #glyphs do
    local x1, x2 = P.ink(glyphs[i])
    add(x1, x2, glyphs[i].codes[1] == virgula and "bar" or P.signs[glyphs[i].codes[1]] and "note" or "unknown")
  end
  line.ledgers = 0
  for _, r in ipairs(system.rules) do
    if r.x2 - r.x1 > r.y2 - r.y1 and not P.is_extender(system, r) then
      line.ledgers = line.ledgers + 1
      T.check(r.x1 > edge and r.x2 < system.x2 - 0.5 * system.space, "a ledger line outside the room at the ends")
    end
  end
  for _, r in ipairs(P.strokes(system)) do add(r.x1, r.x2, "bar") end
  line.before, line.after = (first - edge) / system.space, (system.x2 - last) / system.space
  line.left, line.right = math.huge, math.huge
  for _, g in ipairs(system.text) do
    line.left, line.right = math.min(line.left, g.x - system.x1), math.min(line.right, system.x2 - g.x - g.width)
  end
  line.notes = #P.symbols(system, table.unpack(heads))
  return line
end

local at = 0
local near = tolerance / systems[1].space
-- case: name, notes, width (mm), justified (the last line too), signs of the
-- signature, kind of the end ("note" by default), least number of lines,
-- ledgers, more (the room after the music may be larger), and the texts that
-- need more room: left, right
local function check(case)
  local seen, count = 0, 0
  while seen < case.notes do
    at, count = at + 1, count + 1
    local system = systems[at]
    local label = ("%s, line %d"):format(case.name, count)
    if not T.check(system, label .. ": missing") then return end
    local line = measure(system, case.signs or 0)
    seen = seen + line.notes
    if not T.check(line.notes > 0, label .. ": notes") then return end
    local width, final = (system.x2 - system.x1) / mm, seen >= case.notes
    if final and not case.justified then T.check(width < case.width - 1, label .. ": it is natural")
    else T.near(width, case.width, tolerance / mm, label .. ": it is justified") end

    if case.left then
      T.check(line.before > before_music + 0.3, ("%s: %.2f before the music, for a wide text"):format(label, line.before))
      T.near(line.left, 0, tolerance, label .. ": the first text starts with the staff")
    else
      T.near(line.before, before_music, near, label .. ": room before the music")
    end
    T.equal(line.kind, case.kind or "note", label .. ": the end")
    if line.kind == "bar" then
      T.near(line.after, 0, near, label .. ": the bar ends the staff")
    elseif case.right and count == 1 then
      T.check(line.after > after_music + 0.3, ("%s: %.2f after the music, for a wide text"):format(label, line.after))
      T.near(line.right, 0, tolerance, label .. ": the last text ends with the staff")
    elseif case.more then
      T.check(line.after > after_music - near, ("%s: %.2f after the music"):format(label, line.after))
    else
      T.near(line.after, case.after or after_music, near, label .. ": room after the music")
    end
    T.check(line.left >= -tolerance and line.right >= -tolerance, label .. ": a text passes the margins")
    if case.ledgers then T.equal(line.ledgers, case.ledgers * line.notes, label .. ": ledger lines") end
  end
  T.equal(seen, case.notes, case.name .. ": notes")
  T.check(count >= (case.lines or 1), ("%s: only %d lines"):format(case.name, count))
end

T.equal(#systems > 0, true, "there are systems")
check { name = "plain", notes = 10, width = 45, lines = 2 }
check { name = "plain, justified", notes = 10, width = 45, lines = 2, justified = true }
check { name = "accidentals", notes = 10, width = 53, lines = 2 }
check { name = "signature", notes = 10, width = 49, lines = 2, signs = 3 }
check { name = "signature and accidentals", notes = 10, width = 45, lines = 2, signs = 3 }
check { name = "signature and accidentals, justified", notes = 10, width = 45, lines = 2, signs = 3, justified = true }
check { name = "ledger lines below", notes = 10, width = 45, lines = 2, ledgers = 1 }
check { name = "ledger lines above", notes = 10, width = 45, lines = 2, ledgers = 2, justified = true }
for _, bar in ipairs { "maior", "finalis", "minima", "minor", "virgula" } do
  check { name = bar, notes = 3, width = 60, kind = "bar" }
  check { name = bar .. ", justified", notes = 3, width = 60, kind = "bar", justified = true }
end
-- the invisible bar has its own preferred distance, 2, but never less than 1
check { name = "invisible bar", notes = 3, width = 60, after = 2 }
check { name = "invisible bar, tight", notes = 3, width = 21.8, lines = 2, justified = true, more = true }
check { name = "wide syllable", notes = 2, width = 60, right = true }
check { name = "wide syllable with a hyphen", notes = 4, width = 40, lines = 2, right = true }
check { name = "recitation", notes = 2, width = 60, right = true, justified = true }
check { name = "first note a recitation", notes = 2, width = 60 }
check { name = "wide first syllable", notes = 2, width = 60, left = true }
T.equal(#systems, at, "number of systems")
T.finish("ends " .. arg[2])
