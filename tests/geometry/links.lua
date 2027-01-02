-- Compares each score of links.tex with the same one without its links, and finds the text
-- that each link of the PDF covers. Usage: texlua links.lua file.pdf [tagged]
local P = dofile((os.getenv("UTQUEANT_ROOT") or ".") .. "/tests/pdf.lua")
local T = dofile(P.root .. "/tests/lib.lua")
local bp, margin = 72.27 / 72, 1 -- the \pdflinkmargin of LuaTeX, in pt
local tolerance = 0.05
local systems = P.systems(arg[1])

-- The links: { page, x1, x2, y1, y2, to }, in pt
local links, texts = {}, {}
do
  local objects, page = {}, 0
  for number, body in T.read(arg[1]):gmatch("(%d+) 0 obj(.-)endobj") do objects[number] = body end
  for _, body in T.read(arg[1]):gmatch("(%d+) 0 obj(.-)endobj") do
    if body:find("/Type /Page ", 1, true) then
      page = page + 1
      local list = body:match("/Annots (%d+) 0 R")
      for number in (list and objects[list] or ""):gmatch("(%d+) 0 R") do
        local x1, y1, x2, y2 = objects[number]:match("/Rect %[ *(%S+) (%S+) (%S+) (%S+) *%]")
        local to = objects[number]:match("/URI ?%((.-)%)") or objects[number]:match("/S ?/(GoTo)") or "nothing"
        to = to:gsub("\\(%d%d%d)", function(code) return string.char(tonumber(code, 8)) end)
        links[#links + 1] = { page = page, x1 = x1 * bp, x2 = x2 * bp, y1 = y1 * bp, y2 = y2 * bp, to = to }
      end
    end
    for text in body:gmatch("/Alt ?<FEFF(%x*)>") do if text ~= "" then texts[#texts + 1] = text end end
  end
end

-- The texts of the links of a system, from top to bottom and from left to right. Each link
-- must begin and end with a letter and be as high as its letters.
local seen = 0
local function covered(system, label)
  local found = {}
  for _, line in ipairs(P.lines(system)) do
    for _, link in ipairs(links) do
      if link.page == system.page and link.y1 < line.y + 0.01 and link.y2 > line.y + 1 and not link.used then
        local text, x1, x2 = {}, math.huge, -math.huge
        for _, char in ipairs(line.chars) do
          local g = char.glyph
          local left, right = P.text_edges(g)
          local middle = (left + right) / 2
          if g.codes[1] ~= 0x20 and middle > link.x1 and middle < link.x2 then
            text[#text + 1] = utf8.char(g.codes[char.index])
            x1, x2 = math.min(x1, left), math.max(x2, right)
          end
        end
        if #text > 0 then
          link.used = true
          seen = seen + 1
          local name = ("%s: the link of '%s'"):format(label, table.concat(text))
          found[#found + 1] = table.concat(text)
          -- the ink of a sign can be a little narrower than its box
          local loose = table.concat(text):find("[℣℟†*]") and 1 or 0
          T.check(math.abs(x1 - margin - link.x1) < tolerance + loose, name .. " begins at its text")
          T.check(math.abs(x2 + margin - link.x2) < tolerance + loose, name .. " ends at its text")
          T.check(link.y2 - link.y1 < 3 * system.space and math.min(link.y2 - line.y, line.y - link.y1) > 0, name .. " is as high as its line")
          local wanted = found[#found] == "sanc" and "GoTo" or "https://example.org/~a" .. (found[#found]:find("^http") and "" or "#b_c")
          T.equal(link.to, wanted, name .. ": where it goes")
        end
      end
    end
  end
  return table.concat(found, " | ")
end

-- Everything that a system prints, from its left end and its middle line
local function same(a, b, label)
  T.near(a.x2 - a.x1, b.x2 - b.x1, tolerance, label .. ": width")
  for _, kind in ipairs { "text", "music", "rules", "curves" } do
    if T.equal(#b[kind], #a[kind], ("%s: number of %s"):format(label, kind)) then
      for i, one in ipairs(a[kind]) do
        local other = b[kind][i]
        local x, y = one.x or one.x1 or one.outer[1], one.y or one.y1 or one.outer[2]
        local x_other, y_other = other.x or other.x1 or other.outer[1], other.y or other.y1 or other.outer[2]
        T.near(x_other - b.x1, x - a.x1, tolerance, ("%s: %s %d, across"):format(label, kind, i))
        T.near(y_other - b.y, y - a.y, tolerance, ("%s: %s %d, up"):format(label, kind, i))
        T.equal(other.glyph, one.glyph, ("%s: %s %d, glyph"):format(label, kind, i))
      end
    end
  end
end

local at, scores = 0, 0
-- wanted: the texts of the links in each system
local function check(label, wanted)
  for i, text in ipairs(wanted) do
    local plain, linked = systems[at + i], systems[at + #wanted + i]
    local name = ("%s, system %d"):format(label, i)
    if T.check(plain and linked, name .. ": missing") then
      T.equal(covered(plain, name), "", name .. ": no links without \\href")
      T.equal(covered(linked, name), text, name .. ": links")
      same(plain, linked, name)
    end
  end
  at, scores = at + 2 * #wanted, scores + 1
  if #texts > 0 then T.equal(texts[2 * scores], texts[2 * scores - 1], label .. ": alternative text") end
end

check("whole syllables", { "Gló | strans" })
check("centred syllables", { "Gló | strans" })
check("part of a syllable", { "ax | m" })
check("an address", { "https://example.org/~a" })
check("a link inside the document", { "sanc" })
check("a tie and centres by hand", { "que‿e | strum | o" })
check("signs", { "℣.Dó | ℟. | † | *ij. | *" })
check("two stanzas", { "Pa | ritus" })
check("marks", { "adlibitum | xx" })
check("a mark printed twice", { "bis", "bis" })
check("a recited text", { "mmmmmmmm" })
check("a recited text on three lines", { "mmmmmmmmmmmm", "mmmmmmmmm", "mm | *" })
check("a link with a part of a recited text", { "mmmmmmmmm", "" })
check("copied lyrics", { "Pax", "Pax", "Pax", "Pax" })
T.equal(#systems, at, "systems")
T.equal(seen, #links, "every link covers a text")
T.equal(#texts, 2 * scores, "alternative texts")
if arg[2] ~= "tagged" then T.equal(#systems.leaks, 0, "operators that change the page") end

T.finish("links " .. (arg[2] or ""))
