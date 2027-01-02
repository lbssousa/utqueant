-- Measures the tonus peregrinus of peregrinus.tex in the PDF, without the package's own
-- report. Usage: texlua peregrinus.lua file.pdf font
local P = dofile((os.getenv("UTQUEANT_ROOT") or ".") .. "/tests/pdf.lua")
local T = dofile(P.root .. "/tests/lib.lua")
local tolerance = 0.05 -- pt
local mm = 72.27 / 25.4
local systems = P.systems(arg[1])
local at = 0

-- the heads, from the line below the staff to the third one
local names = { [-5] = "d", [-4] = "e", [-3] = "f", [-2] = "g", [-1] = "a", [0] = "b" }

-- One line. notes: its heads, as in "a b A g", with a capital for a reciting note, () around
-- an additional note, p before a note that begins a part, and | for a bar. text: that of the
-- lyrics; whites: { before, after, kind }, places in this text where a part (p) or another
-- word (w) begins. width: in mm, for a justified line.
local function check(label, notes, options)
  at = at + 1
  label = at .. ", " .. label
  local system = systems[at]
  if not T.check(system, label .. ": missing") then return end
  local space = system.space
  local items = {} -- what stands on the staff: { x1, x2, name }
  for _, g in ipairs(P.symbols(system, 0xE0A4, 0xE0A0)) do
    local x1, x2 = P.ink(g)
    local position = (g.y - system.y) / (space / 2)
    local name = names[math.floor(position + 0.5)] or "?"
    T.near(position, math.floor(position + 0.5), 0.02, label .. ": a head on a line or in a space")
    items[#items + 1] = { x1 = x1, x2 = x2, name = g.codes[1] == 0xE0A0 and name:upper() or name }
  end
  for _, g in ipairs(P.symbols(system, 0xE0F5, 0xE0F6, 0xE260)) do
    local x1, x2 = P.ink(g)
    local middle, nearest = (x1 + x2) / 2, nil
    for _, item in ipairs(items) do
      if not nearest or math.abs(item.x1 + item.x2 - 2 * middle) < math.abs(nearest.x1 + nearest.x2 - 2 * middle) then nearest = item end
    end
    if g.codes[1] == 0xE0F5 then nearest.name = "(" .. nearest.name .. ")" end
    nearest.x1, nearest.x2 = math.min(nearest.x1, x1), math.max(nearest.x2, x2)
  end
  for _, bar in ipairs(P.bars(system)) do items[#items + 1] = { x1 = bar.x1, x2 = bar.x2, name = "|" } end
  table.sort(items, function(a, b) return a.x1 < b.x1 end)
  local found = {}
  for i, item in ipairs(items) do found[i] = item.name end
  T.equal(table.concat(found, " "), (notes:gsub("p", "")), label .. ": notes")
  if options.width then T.near(system.x2 - system.x1, options.width * mm, tolerance, label .. ": width") end

  if not options.text then -- the notes decide the spaces
    local i, part, other = 0, {}, {}
    for token in notes:gmatch("%S+") do
      i = i + 1
      if i > 1 and items[i] and token ~= "|" and items[i - 1].name ~= "|" then
        local list = token:find("^p") and part or other
        list[#list + 1] = (items[i].x1 - items[i - 1].x2) / space
      end
    end
    for _, white in ipairs(part) do
      if not options.width then T.near(white * space, 5 * space, tolerance, label .. ": before a part") end
      T.check(white > 3.2 - 0.01, label .. ": the least distance before a part")
      for _, less in ipairs(other) do T.check(white > less + 0.5, ("%s: %.2f before a part and %.2f inside one"):format(label, white, less)) end
    end
    T.equal(#part, select(2, notes:gsub(" p", "")) - select(2, notes:gsub("| p", "")), label .. ": parts within the line")
    return
  end
  local line = P.lines(system)[1]
  T.equal(line.text, options.text, label .. ": text")
  T.equal(#P.lines(system), 1, label .. ": one line of text")
  local first = {} -- the glyphs, by their place in the text
  local place = 1
  for _, char in ipairs(line.chars) do
    first[place] = char.glyph
    place = place + #utf8.char(char.glyph.codes[char.index])
  end
  local part, word = {}, {}
  for _, white in ipairs(options.whites or {}) do
    local from = line.text:find(white[1] .. white[2], 1, true)
    if T.check(from, ("%s: no '%s%s'"):format(label, white[1], white[2])) then
      local k = from + #white[1]
      local last = k - 1
      while not first[last] do last = last - 1 end
      local size = (P.text_edges(first[k]) - select(2, P.text_edges(first[last]))) / space
      local list = white[3] == "p" and part or word
      list[#list + 1] = size
      if white[3] == "p" and not options.width then T.near(size * space, 4 * space, tolerance, label .. ": between the texts of two parts") end
      if white[3] == "p" then T.check(size > 2.5 - 0.01, label .. ": the least distance between the texts of two parts") end
    end
  end
  for _, more in ipairs(part) do
    for _, less in ipairs(word) do T.check(more > less + 0.1, ("%s: %.2f between parts and %.2f between words"):format(label, more, less)) end
  end
  -- a recited text begins at its note, also where the note is repeated
  for _, item in ipairs(items) do
    if item.name == "A" or item.name == "G" then
      local nearest = math.huge
      for _, glyph in ipairs(line.glyphs) do nearest = math.min(nearest, math.abs(P.text_edges(glyph) - item.x1)) end
      T.near(nearest, 0, tolerance, label .. ": the recited text begins at its note")
    end
  end
  -- the bar over the star is not over the words; the last syllable may pass the finalis
  for _, bar in ipairs(P.bars(system)) do
    for _, glyph in ipairs(bar.x2 - bar.x1 < 0.3 * space and line.glyphs or {}) do
      local x1, x2 = P.text_edges(glyph)
      if glyph.codes[1] ~= 0x2A then T.check(x2 < bar.x1 or x1 > bar.x2, label .. ": a bar over the text") end
    end
  end
end

-- The verse. Each half has its own reciting note, on every line that its text needs, and
-- a line ends after the mediatio.
check("the verse on one line", "a b pA pg b a g f | pG pd f d |", {
  text = "Quidesttibi,ma-re,quodfu-gís-ti:*ettu,Iordánis,quiaconvérsusesre-trór-sum?",
  whites = { { "est", "tibi", "p" }, { "es", "re", "p" }, { "re,", "quod", "w" }, { "quod", "fu", "w" }, { "Quid", "est", "w" } },
})
check("the verse on two lines, 1", "a b pA pg b a g f |", {
  width = 90, text = "Quidesttibi,ma-re,quodfu-gís-ti:*", whites = { { "est", "tibi", "p" }, { "re,", "quod", "w" } },
})
check("the verse on two lines, 2", "pG pd f d |", { text = "ettu,Iordánis,quiaconvérsusesre-trór-sum?", whites = { { "es", "re", "p" } } })
check("the verse in a narrow column, 1", "a b pA", { width = 45, text = "Quidesttibi,", whites = { { "est", "tibi", "p" }, { "Quid", "est", "w" } } })
check("the verse in a narrow column, 2", "A pg b a g f |", { width = 45, text = "ma-re,quodfu-gís-ti:*" })
check("the verse in a narrow column, 3", "pG", { width = 45, text = "ettu,Iordánis,quia" })
check("the verse in a narrow column, 4", "G", { width = 45, text = "convérsus" })
check("the verse in a narrow column, 5", "G pd f d |", { text = "esre-trór-sum?" })
-- The formula, where the additional note is in parentheses
check("the formula on one line", "a b pA pg b a g f | pG pd f (e) d |", {})
check("the formula on two lines, 1", "a b pA pg b a g f |", { width = 70 })
check("the formula on two lines, 2", "pG pd f (e) d |", {})
check("the formula in a narrow column, 1", "a b pA", { width = 45 })
check("the formula in a narrow column, 2", "pg b a g f |", { width = 45 })
check("the formula in a narrow column, 3", "pG pd f (e) d |", { width = 45 })
T.equal(#systems, at, "systems")

T.finish("tonus peregrinus " .. (arg[2] or ""))
