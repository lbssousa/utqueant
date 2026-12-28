-- Measures the line breaks of the user in the PDF of breaks.tex, without the package's
-- own report. Usage: texlua breaks.lua file.pdf
local P = dofile((os.getenv("UTQUEANT_ROOT") or ".") .. "/tests/pdf.lua")
local T = dofile(P.root .. "/tests/lib.lua")
local tolerance = 0.05 -- pt
local mm = 72.27 / 25.4
local systems = P.systems(arg[1])
local at = 0

-- wanted: notes, strokes (of bars) and curves (of slurs) of the line; width in mm if it
-- is justified. ends: what is at the end of the staff: a "note" with its room of 1.0, a
-- "bar", or a "sign" with its 0.5. first: what comes first after the clef
local function check(name, wanted)
  at = at + 1
  local system, label = systems[at], ("%d, %s"):format(at, name)
  if not T.check(system, label .. " is missing") then return end
  local space = system.space
  local notes, strokes = P.symbols(system, 0xE0A4), P.strokes(system)
  T.equal(#notes, wanted.notes, label .. ": notes")
  T.equal(#strokes, wanted.strokes or 0, label .. ": strokes")
  T.equal(#system.curves, wanted.curves or 0, label .. ": parts of slurs")
  local width = system.x2 - system.x1
  if wanted.width then T.near(width, wanted.width * mm, tolerance, label .. ": justified")
  else T.check(width < wanted.below * mm - 1, label .. ": not stretched") end
  local _, note_end = P.ink(notes[#notes])
  if wanted.ends == "bar" then
    T.near(strokes[#strokes].x2, system.x2, tolerance, label .. ": the bar ends the staff")
    T.check(strokes[#strokes].x1 > note_end, label .. ": the bar is after the notes")
  elseif wanted.ends == "sign" then
    local last = -math.huge
    for _, g in ipairs(system.music) do last = math.max(last, (select(2, P.ink(g)))) end
    T.check(last > note_end + space, label .. ": a courtesy sign after the notes")
    T.near(system.x2 - last, 0.5 * space, tolerance, label .. ": the room after the sign")
  else
    T.near(system.x2 - note_end, space, tolerance, label .. ": the room after the last note")
  end
  if wanted.first == "bar" then T.check(strokes[1].x2 < P.ink(notes[1]), label .. ": a bar before the first note") end
  -- natural distances where the line is not stretched: 3.3 between words
  if wanted.natural then
    for i = 2, #notes do
      local _, left = P.ink(notes[i - 1])
      T.near((P.ink(notes[i]) - left) / space, 3.3, tolerance / space, label .. ": natural distance before note " .. i)
    end
  end
  return system
end

check("justified", { notes = 3, width = 100 })
check("justify=false", { notes = 4, below = 100, natural = true })
check("the end", { notes = 3, below = 100, natural = true })
check("justify=false, with justify-last", { notes = 3, below = 100, natural = true })
check("justify-last after it", { notes = 3, width = 100 })
check("a bar after the break", { notes = 2, strokes = 1, width = 60, ends = "bar" })
check("a bar before the break", { notes = 2, strokes = 1, width = 60, ends = "bar" })
check("the end", { notes = 2, below = 60, natural = true })
check("before a repeat", { notes = 2, strokes = 1, width = 60, ends = "bar" })
check("a repeat starts", { notes = 2, strokes = 4, width = 60, ends = "bar", first = "bar" })
check("a repeat ends and starts", { notes = 2, strokes = 4, below = 60, ends = "bar", first = "bar" })
check("a courtesy signature", { notes = 2, width = 60, ends = "sign" })
check("a courtesy clef", { notes = 2, width = 60, ends = "sign" })
check("after the clef", { notes = 2, below = 60 })
check("a cut melisma, 1", { notes = 3, width = 60, curves = 3 })
check("a cut melisma, 2", { notes = 3, below = 60, curves = 3 })
do -- the same lines with and without a break where one ends by itself
  local own = {}
  for i = at + 1, #systems do own[#own + 1] = #P.symbols(systems[i], 0xE0A4) .. (" %.2f"):format(systems[i].x2 - systems[i].x1) end
  T.check(#own >= 4 and #own % 2 == 0, "lines of the last two scores: " .. #own)
  T.equal(table.concat(own, ", ", 1, #own // 2), table.concat(own, ", ", #own // 2 + 1), "a break where a line ends by itself")
end

T.finish("breaks " .. (arg[2] or ""))
