-- Checks that every score of a document was really printed, whole and inside
-- its line. Usage: texlua check.lua file.pdf scores notes lyrics (no hyphens)
local P = dofile((os.getenv("UTQUEANT_ROOT") or ".") .. "/tests/pdf.lua")
local T = dofile(P.root .. "/tests/lib.lua")
local name, scores, notes, lyrics = arg[1], tonumber(arg[2]), tonumber(arg[3]), arg[4]
local systems = P.systems(name)
local heads, text = 0, {}
for i, system in ipairs(systems) do
  heads = heads + #P.symbols(system, 0xE0A4)
  T.equal(#P.symbols(system, 0xE050), 1, "clefs of system " .. i)
  for _, list in ipairs { system.music, P.strokes(system) } do
    for _, item in ipairs(list) do
      T.check((item.x1 or item.x) >= system.x1 - 0.05, "system " .. i .. ": a symbol before the line")
      T.check((item.x2 or item.x + item.width) <= system.x2 + 0.05, "system " .. i .. ": a symbol after the line")
    end
  end
  -- the first line of text below the staff; the document's own text comes later
  local best
  for _, line in ipairs(P.lines(system)) do
    if line.y < system.y and (not best or line.y > best.y) then best = line end
  end
  text[#text + 1] = best and best.text:gsub("-", "") or "?"
end
T.equal(heads, scores * notes, "notes in all scores")
T.equal(table.concat(text), lyrics:rep(scores), "lyrics of all scores")
T.finish(name:match("([^/]+)%.pdf$") .. ": " .. #systems .. " systems")
