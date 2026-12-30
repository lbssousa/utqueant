-- Alternative texts, read in the PDF. Usage:
-- texlua alternative.lua file.pdf reference.pdf untagged|tagged|columns
-- The reference is the same document with every score marked as an artifact, or the file
-- itself for columns.
local P = dofile((os.getenv("UTQUEANT_ROOT") or ".") .. "/tests/pdf.lua")
local T = dofile(P.root .. "/tests/lib.lua")
local name, reference, variant = arg[1], arg[2], arg[3]

-- the scores in order: their text and how many systems they have, on one page or
-- more; no text for an artifact
local scores
if variant == "columns" then
  scores = { { "Split", 4, columns = true }, { "Inside", 1 } }
else
  scores = {
    { "Musical score: Glória Patri", 1 },
    { "Partitura: ℣. Dixit Dóminus fiat", 1 },
    { "Musical score: officium Dóminus x abc", 1 },
    { "Musical score: officium Dóminus x abc", 1 },
    { "Musical score: 1. Tu es 2. Petrus", 1 },
    { "Musical score", 1 },
    { "A test, 100% (é é ℣ 𝄞) \\ & # {x} LaTeX, red red CAPS †‡§¶… † — it’s «x» * |", 1 },
    { "María í ï ĵ ıȷæøßœ ǽǿīǰ GLORIA patri", 1 },
    { false, 1 },
    { "Two", 2 },
    { "Long", 4, pages = true },
    { "Musical score: autem cathólica hæc est: ut unum Deum in Trinitáte, et Trinitátem in unitáte", 2 },
    { "Musical score: Dóminus Dómino meo", 1 },
    { "Musical score: Dóminus Dómino meo", 1 },
    { "Musical score: et in et in et in", 2 },
    { "Musical score: et in et in et in", 2 },
    { "Ties: a\u{203F}e \u{2040} \u{2040}\u{203F}", 1 },
  }
end

local function decode(hex)
  local out, high = {}, nil
  T.equal(hex:sub(1, 4), "FEFF", "byte order mark")
  for unit in hex:sub(5):gmatch("%x%x%x%x") do
    unit = tonumber(unit, 16)
    if unit >= 0xD800 and unit < 0xDC00 then
      high = unit
    elseif high then
      out[#out + 1], high = utf8.char(0x10000 + (high - 0xD800) * 0x400 + unit - 0xDC00), nil
    else
      out[#out + 1] = utf8.char(unit)
    end
  end
  return table.concat(out)
end

-- The drawing orders of the pages, and the structure elements that are figures.
local function read(file)
  local objects, order, pages, figures = {}, {}, {}, {}
  for number, body in T.read(file):gmatch("(%d+) 0 obj(.-)endobj") do
    objects[number] = body
    order[#order + 1] = number
  end
  for _, number in ipairs(order) do
    local body = objects[number]
    local contents = body:find("/Type /Page ", 1, true) and body:match("/Contents (%d+) 0 R")
    if contents then
      pages[#pages + 1] = { number = number, stream = objects[contents]:match("stream\r?\n(.-)endstream") }
    end
    if body:find("/Type /StructElem", 1, true) and body:find("/S /Figure", 1, true) then
      figures[#figures + 1] = body
    end
  end
  return pages, figures, objects
end

-- Marked contents of a page, none inside another except the text of a sign: { properties, content }.
local function marks(stream)
  local list, depth, from, sign = {}, 0, nil, false
  for start, operator, after in stream:gmatch("()%f[%w](%u%u%u)%f[%W]()") do
    local properties = stream:sub(math.max(1, start - 4000), start - 1):match("([^\n]*)$")
    if properties:find("^/Span <</ActualText") and not sign then
      sign = true
    elseif sign then
      T.equal(operator, "EMC", "the end of a sign")
      sign = false
    elseif operator == "BDC" or operator == "BMC" then
      depth = depth + 1
      T.equal(depth, 1, "a marked content inside another")
      list[#list + 1] = { properties = properties }
      from = after
    elseif operator == "EMC" then
      depth = depth - 1
      list[#list].content = stream:sub(from, start - 1)
    end
  end
  T.equal(depth, 0, "open marked contents")
  return list
end

-- A system has five long lines, and its texts are written with TJ.
local function lines(content)
  local count = 0
  for w, length in content:gmatch("([%d.]+) w 0 0 m ([%d.]+) 0 l S") do
    if tonumber(w) > 0.45 and tonumber(length) > 20 then count = count + 1 end
  end
  return count
end

local pages, figures, objects = read(name)
local systems, same = P.systems(name), P.systems(reference)
local report = require("utqueant.json").decode(T.read((name:gsub("%.pdf$", ".utqgeom.json"))))

-- the reach of each system above and below its centre line, in points
local heights = {}
for _, score in ipairs(report.scores) do
  for _, system in ipairs(score.systems) do
    heights[#heights + 1] = { top = system.top * score.unit_sp / 65536, bottom = system.bottom * score.unit_sp / 65536 }
  end
end

-- which systems each score has
local total = 0
for i, score in ipairs(scores) do
  score.first, total = total + 1, total + score[2]
  local first, last = systems[score.first], systems[total]
  if not T.check(last, "score " .. i .. " is not complete") then T.finish("alternative texts, " .. variant) end
  T.equal(last.page > first.page, score.pages or false, ("score %d goes on to another page"):format(i))
  if score.columns then T.check(last.x1 > first.x2, ("score %d should go on in the next column"):format(i)) end
end
T.equal(#systems, total, "systems")
T.equal(#heights, total, "systems in the report")

-- the page does not change: every system has the same objects in the same places
T.equal(#same, total, "systems without any text")
for i, system in ipairs(systems) do
  T.equal(system.page, same[i].page, "page of system " .. i)
  for _, list in ipairs { "rules", "music", "text", "curves" } do
    T.equal(#system[list], #same[i][list], ("%s of system %d"):format(list, i))
    for j, item in ipairs(system[list]) do
      local other = same[i][list][j] or {}
      for _, key in ipairs { "x", "y", "x1", "x2", "y1", "y2", "width" } do
        if item[key] then T.near(other[key], item[key], 0.002, ("%s %d of system %d, %s"):format(list, j, i, key)) end
      end
      for k, code in ipairs(item.codes or {}) do T.equal((other.codes or {})[k], code, "a character of system " .. i) end
    end
  end
end

if variant ~= "columns" then
  -- the lyrics can still be copied and searched
  for i, text in ipairs { "Gló-ri-a†Pa-tri", "℣.DixitDóminusfi-at(*)" } do
    local found
    for _, line in ipairs(P.lines(systems[i])) do found = found or line.text:gsub(" ", "") == text end
    T.check(found, ("the lyrics of system %d are not in the PDF as text: %s"):format(i, text))
  end
  -- nothing is added before or after a score: only the 10 pt of system-skip
  local rule
  for _, r in ipairs(systems[1].rules) do
    if r.x2 - r.x1 > 100 and r.y2 - r.y1 > 0.9 then rule = r end
  end
  if T.check(rule, "no rule between the first two scores") then
    T.near(systems[1].y + heights[1].bottom - rule.y2, 10, 0.05, "distance after a score")
    T.near(rule.y1 - systems[2].y - heights[2].top, 10, 0.05, "distance before a score")
  end
end

if variant == "untagged" then
  local texts = {}
  for _, page in ipairs(pages) do
    for _, mark in ipairs(marks(page.stream)) do
      local hex = mark.properties:match("^/Span <</Alt <(%x+)>>>")
      if T.check(hex, "a marked content without a text: " .. mark.properties) then
        texts[#texts + 1] = decode(hex)
        T.equal(lines(mark.content), 5, "staff lines with the text " .. texts[#texts])
        T.check(mark.content:find("TJ", 1, true), "no glyphs with the text " .. texts[#texts])
      end
    end
  end
  local index = 0
  for i, score in ipairs(scores) do
    for k = 1, score[1] and score[2] or 0 do
      index = index + 1
      T.equal(texts[index], k == 1 and score[1] or "", ("text of score %d, system %d"):format(i, k))
    end
  end
  T.equal(#texts, index, "marked systems")
  for _, page in ipairs((read(reference))) do T.equal(#marks(page.stream), 0, "marks without any text") end
else
  local contents = {} -- by page object and MCID
  local artifacts, paragraphs = 0, 0
  for _, page in ipairs(pages) do
    for _, mark in ipairs(marks(page.stream)) do
      local id = mark.properties:match("/MCID (%d+)")
      if id then
        contents[page.number .. "/" .. id] = mark.content
      elseif lines(mark.content) >= 5 then
        artifacts = artifacts + 1
        T.check(mark.properties:find("^/Artifact"), "a score outside the structure is not an artifact")
      end
      if mark.properties:find("^/P<<") then paragraphs = paragraphs + 1 end
      T.check(not mark.properties:find("/Alt", 1, true), "the text is also in the page")
    end
  end
  local index, expected = 0, 0
  for i, score in ipairs(scores) do
    if not score[1] then
      expected = expected + 1
    else
      index = index + 1
      local body = figures[index] or ""
      T.equal(decode(body:match("/Alt <(%x+)>") or ""), score[1], "text of score " .. i)
      local count = 0
      for page, id in body:gmatch("/Pg (%d+) 0 R%s*/MCID (%d+)") do
        count = count + 1
        T.equal(lines(contents[page .. "/" .. id] or ""), 5, ("staff lines of score %d, system %d"):format(i, count))
      end
      T.equal(count, score[2], "systems in the figure of score " .. i)
      -- the limits: around all the systems, or none on several pages
      local attribute, box = body:match("/A (%d+) 0 R"), {}
      for value in ((attribute and objects[attribute] or body):match("/BBox%s*%[([^%]]*)%]") or ""):gmatch("%S+") do
        box[#box + 1] = tonumber(value) * 72.27 / 72
      end
      T.equal(#box, score.pages and 0 or 4, "numbers in the limits of score " .. i)
      if box[4] then
        local left, bottom, right, top = math.huge, math.huge, -math.huge, -math.huge
        for k = score.first, score.first + score[2] - 1 do
          local system = systems[k]
          left, right = math.min(left, system.x1), math.max(right, system.x2)
          bottom, top = math.min(bottom, system.y + heights[k].bottom), math.max(top, system.y + heights[k].top)
        end
        T.near(box[1], left, 0.05, "left limit of score " .. i)
        T.near(box[2], bottom, 0.05, "lower limit of score " .. i)
        T.near(box[3], right, 0.05, "right limit of score " .. i)
        T.near(box[4], top, 0.05, "upper limit of score " .. i)
      end
    end
  end
  T.equal(#figures, index, "figures")
  T.equal(artifacts, expected, "scores marked as artifacts")
  if variant == "columns" then
    T.equal(paragraphs, 2, "parts of the paragraph around a score")
  else
    local _, none = read(reference)
    T.equal(#none, 0, "figures without any text")
  end
end
T.finish("alternative texts, " .. variant)
