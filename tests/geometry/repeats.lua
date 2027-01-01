-- Measures the repeat bars in the PDF of repeats.tex, without the package's own
-- report. Usage: texlua repeats.lua file.pdf font
local P = dofile((os.getenv("UTQUEANT_ROOT") or ".") .. "/tests/pdf.lua")
local T = dofile(P.root .. "/tests/lib.lua")
local tolerance = 0.05 -- pt
local mm = 72.27 / 25.4
local systems = P.systems(arg[1])

-- Written out from the metadata of each font: the strokes and the whites
-- between thin and thick, between thin and dots and between two thin ones; l: between an
-- accidental and its head, with 0.1 before the ledger line of the head.
local font = ({
  Bravura = { i = 0.16, I = 0.5, t = 0.4, d = 0.16, f = 0.4, l = 0.5 },
  Leland = { i = 0.18, I = 0.55, t = 0.37, d = 0.37, f = 0.37, l = 0.428 },
})[arg[2]]
local glyphs = {
  [0xE050] = "G", [0xE07A] = "g", [0xE062] = "F", [0xE07C] = "F'", [0xE262] = "#", [0xE260] = "~", [0xE261] = "=",
  [0xE0A4] = "n", [0xE4CE] = ",", [0xE044] = ":",
}
-- What a repeat bar has, as in the lines below.
local shapes = { E = ": d i t I", S = "I t i d :", B = ": d i t I t i d :" }

-- What a system has, from left to right: { sign, x1, x2 }
local function read(system, label, reach) -- reach: height of the strokes, or nil for any
  local items, space, dots = {}, system.space, {}
  for _, g in ipairs(system.music) do
    local x1, x2 = P.ink(g)
    local sign = glyphs[g.codes[1]] or "?"
    if sign == ":" then dots[#dots + 1] = { x1, x2, (g.y - system.y) / space } else items[#items + 1] = { sign, x1, x2 } end
  end
  table.sort(dots, function(a, b) return a[1] < b[1] - 0.01 or math.abs(a[1] - b[1]) <= 0.01 and a[3] < b[3] end)
  T.equal(#dots % 2, 0, label .. ": the dots are pairs")
  for i = 1, #dots - 1, 2 do
    T.near(dots[i][1], dots[i + 1][1], tolerance, label .. ": one dot above the other")
    T.near(dots[i][3], -0.5, tolerance / space, label .. ": the lower dot")
    T.near(dots[i + 1][3], 0.5, tolerance / space, label .. ": the upper dot")
    items[#items + 1] = { ":", dots[i][1], dots[i][2] }
  end
  for _, r in ipairs(P.strokes(system)) do
    items[#items + 1] = { r.x2 - r.x1 > 0.3 * space and "I" or "i", r.x1, r.x2 }
    T.near((r.x2 - r.x1) / space, font[items[#items][1]], tolerance / space, label .. ": thickness")
    if reach then
      T.near((r.y1 - system.y) / space, -reach, tolerance / space, label .. ": lower end of a stroke")
      T.near((r.y2 - system.y) / space, reach, tolerance / space, label .. ": upper end of a stroke")
    end
  end
  table.sort(items, function(a, b) return a[2] < b[2] end)
  items[#items + 1] = { "|", system.x2, system.x2 }
  return items
end

local at = 0
-- text: the signs in order; a number or the letters t, d, f and l between two of
-- them give the exact white in staff spaces, ">" the least one; "|" is the end
-- of the staff; "g" and "F'" are the small clefs. marks: { text, side, align, number of the bar }. A bar is a run
-- of strokes with their dots.
local function check(name, text, options)
  at = at + 1
  options = options or {}
  local system, label = systems[at], ("%d, %s"):format(at, name)
  if not T.check(system, label .. " is missing") then return end
  local space = system.space
  if options.width then T.near(system.x2 - system.x1, options.width * mm, tolerance, label .. ": justified") end
  text = text:gsub("[ESB]", shapes)
  local items, list, wanted, whites = read(system, label, not options.any_height and (options.reach or 2) or nil), {}, {}, {}
  for i, item in ipairs(items) do list[i] = item[1] end
  for token in text:gmatch("%S+") do
    local least = token:match("^>(.+)")
    local white = tonumber(least or token) or token:match("^[tdfl]$") and font[token]
    if white then whites[#wanted + 1] = { white, least }
    else wanted[#wanted + 1] = token end
  end
  if not T.equal(table.concat(list, " "), table.concat(wanted, " "), label .. ": signs") then return end
  for i, white in pairs(whites) do
    local found = (items[i][2] - items[i - 1][3]) / space
    local what = ("%s: white %d, before %s"):format(label, i, items[i][1])
    if white[2] then T.check(found >= white[1] - tolerance / space, ("%s: %.2f, and %.2f are needed"):format(what, found, white[1]))
    else T.near(found, white[1], tolerance / space, what) end
  end
  -- the bars, and the marks on them
  local bars, last = {}, nil
  for i, item in ipairs(items) do
    if item[1]:match("[iI:]") then
      local previous = items[i - 1]
      if not last or previous ~= last.item or item[2] - previous[3] > 0.45 * space then
        last = { ink1 = item[2] }
        bars[#bars + 1] = last
      end
      last.item, last.ink2 = item, item[3]
      if item[1] ~= ":" then last.x1, last.x2 = last.x1 or item[2], item[3] end
      last.third, last.count = item[1] ~= ":" and (last.count or 0) == 2 and (item[2] + item[3]) / 2 or last.third, (last.count or 0) + (item[1] ~= ":" and 1 or 0)
    end
  end
  local count = 0
  for _, g in ipairs(system.text) do
    local sign = g.codes[1] and utf8.char(g.codes[1])
    if sign == "!" or sign == "‡" or sign == "§" then count = count + 1 end
  end
  T.equal(count, #(options.marks or {}), label .. ": number of marks")
  for _, mark in ipairs(options.marks or {}) do
    local bar, found = bars[mark[4]], nil
    for _, g in ipairs(system.text) do
      local middle = g.x + g.width / 2
      if g.codes[1] == utf8.codepoint(mark[1]) and (g.y > system.y) == (mark[2] == "above") and bar
        and math.abs(middle - (bar.x1 + bar.x2) / 2) < 2 * space then found = middle end
    end
    local place = bar and ({ center = (bar.x1 + bar.x2) / 2, ink = (bar.ink1 + bar.ink2) / 2, third = bar.third })[mark[3]]
    if T.check(found and place, ("%s: the mark %s is missing"):format(label, mark[1])) then
      T.near(found, place, tolerance, ("%s: the mark %s at %s"):format(label, mark[1], mark[3]))
    end
  end
  -- slurs keep away from strokes and dots
  for _, curve in ipairs(system.curves) do
    local least = math.huge
    for _, p in ipairs(P.points(curve, 200)) do
      for _, item in ipairs(items) do
        if item[1]:match("[iI:]") then
          local h = item[1] == ":" and 0.7 or 2
          least = math.min(least, math.max(item[2] - p.x, p.x - item[3], math.abs(p.y - system.y) - h * space))
        end
      end
    end
    T.check(least > 0.1 * space, ("%s: a slur is %.2f from a bar"):format(label, least / space))
  end
  return system, items, bars
end

local five = "n >1 n >1 n >1 n >1 n"
local start, stop = "G 2 S >0.5 " .. five, five .. " >0.5 E 0 |"
local line = { width = 52 }
check("each form", "G 2 n >0.5 S >0.5 n >0.5 B >0.5 n >0.5 E >0.5 n >0.5 E >0.35 S >0.5 n >0.5 E 0 |")
check("a small score", "G 0.5 # 2 S >0.5 n >1 n >0.5 E 0 |")
check("both, end", "G 2 " .. stop, { width = 52, marks = { { "!", "above", "center", 1 }, { "§", "below", "ink", 1 } } })
check("both, start", start .. " >0.5 E 0 |", { width = 52, marks = { { "‡", "above", "center", 1 }, { "§", "below", "ink", 1 } } })
check("start, before it", "G 2 " .. five .. " >0.5 i 0 |", line)
check("start", start .. " >0.5 E 0 |", { width = 52, marks = { { "!", "above", "center", 1 }, { "§", "below", "ink", 1 }, { "!", "above", "center", 2 }, { "§", "below", "ink", 2 } } })
check("a short bar, end", "G 2 " .. stop, { width = 52, reach = 1, marks = { { "!", "above", "center", 1 } } })
do -- its other part, and a bar of the usual height
  at = at + 1
  local system = systems[at]
  local heights = {}
  for i, r in ipairs(P.strokes(system)) do heights[i] = ("%.1f"):format((r.y2 - system.y) / system.space) end
  T.equal(table.concat(heights, " "), "1.0 1.0 2.0 2.0", "a short bar, start: heights")
  T.equal(#P.symbols(system, 0xE044), 4, "a short bar, start: dots")
end
check("bars before a start, 1", "G 2 " .. stop, line)
check("bars before a start, 2", start .. " >0.5 i f i 0 |", line)
check("bars before a start, 3", start .. " >0.5 E 0 |", line)
check("changes", "G 2 n >0.5 F' 0.5 # 1 S >0.5 n >0.5 g 0.5 ~ 1 B >0.5 n >0.5 F' 1 E 1 = >2 n 1 |")
check("changes, several bars", "G 2 n >0.5 F' 1 E 1 # 1 S >0.5 n >0.5 , 1 g 1 S >0.5 n >0.5 E 0 |")
check("changes, before a start", "G 2 " .. five .. " >0.5 F' 1 i 1 # 0.5 |", line)
check("changes, start", "F 0.5 # 2 S >0.5 " .. stop, line)
check("changes, both, end", "G 2 " .. five .. " >0.5 F' 1 E 1 # 0.5 |", line)
check("changes, both, start", "F 0.5 # 2 S >0.5 " .. stop, line)
check("changes, end and start, end", "G 2 " .. five .. " >0.5 F' 1 E 1 # 0.5 |", line)
check("changes, end and start, start", "F 0.5 # 2 S >0.5 " .. stop, line)
check("tight", "G 2 n >0.5 B >0.5 # l n >1 n >0.5 E >0.5 ~ l n 1 |", { width = 39 })
check("places of marks", "G 2 n >0.5 S >0.5 n >0.5 B >0.5 n >0.5 E 0 |", { marks = {
  { "!", "above", "ink", 1 }, { "§", "below", "ink", 1 }, { "!", "above", "third", 2 }, { "!", "above", "ink", 3 }, { "§", "below", "ink", 3 },
} })
for part = 1, 2 do
  local system = check("a word, part " .. part, part == 1 and "G 2 " .. five .. " >0.5 E >0 |" or start .. " >0.5 E 0 |", {
    width = 52 })
  if system then
    local lines = P.lines(system)
    T.equal(#lines == 1 and lines[1].text, part == 1 and "aaaaa-V" or "aaaaa", "a word, part " .. part .. ": lyrics")
  end
end
for part = 1, 2 do
  local six = five .. " n"
  six = six:gsub(">1", "")
  local system = check("a phrasing slur, part " .. part, part == 1 and "G 2 " .. six .. " >0.5 E 0 |" or "G 2 S >0.5 " .. six .. " >0.5 E 0 |", { width = 46 })
  if system then
    T.equal(#system.curves, 3, "two slurs and a part of the phrasing slur")
    local widest
    for _, c in ipairs(system.curves) do if not widest or c.outer[7] - c.outer[1] > widest.outer[7] - widest.outer[1] then widest = c end end
    T.check((widest.outer[2] + widest.outer[8]) / 2 < system.y + 0.5 * system.space, "the phrasing slur is below")
    if part == 1 then T.near((widest.outer[7] + widest.inner[7]) / 2, system.x2, tolerance, "it goes to the end of the staff")
    else
      local lowest = math.huge
      for _, p in ipairs(P.points(widest, 200)) do lowest = math.min(lowest, p.y) end
      local begins = (widest.outer[2] + widest.inner[2]) / 2
      T.check(begins < system.y - 2 * system.space, "it begins under the bar that opens the line")
      T.check(begins - lowest < system.space, "it makes no hook around that bar")
    end
  end
end
check("minima before a start", "G 2 " .. five .. " >0.5 i 0 |", { width = 54, any_height = true })
check("minima before a start, new line", start .. " >0.5 E 0 |", { width = 54 })
check("virgula before a start", "G 2 " .. five .. " >0.5 , 1 F' 1 i 1 # 0.5 |", { width = 54 })
check("virgula before a start, new line", "F 0.5 # 2 S >0.5 " .. five .. " >0.5 E 0 |", { width = 54 })
check("changes at a minima before a start", "G 2 " .. five .. " >0.5 F' 1 i 1.5 # 0.5 |", { width = 54, any_height = true })
check("changes at a minima before a start, new line", "F 0.5 # 2 S >0.5 " .. five .. " >0.5 E 0 |", { width = 54 })
check("changes at a minima before a start, in the line", "G 2 n >0.5 i 1 F' 0.5 # 1 S >0.5 n >0.5 E 0 |", { any_height = true })
T.equal(#systems, at, "number of systems")
T.finish("repeats " .. arg[2])
