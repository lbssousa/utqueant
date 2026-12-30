-- Verifies \utqundertie, \utqovertie, \utqdoubletie in a tagged PDF:
-- zero /Formula elements, strictly balanced BDC/BMC/EMC nesting with every
-- /Span <</ActualText ...>> keeping its CMMI tie glyph(s) inside without
-- premature closure, exact colours, and clean pdftotext extraction.
-- Usage: texlua tests/integration/tagged_ties.lua build/tagged_ties
local P = dofile((os.getenv("UTQUEANT_ROOT") or ".") .. "/tests/pdf.lua")
local T = dofile(P.root .. "/tests/lib.lua")

local base = arg[1]
local raw = T.read(base .. ".pdf")
local layout_txt = T.read(base .. "-layout.txt")
local plain_txt = T.read(base .. "-plain.txt")

-- 1. No /Formula elements in the structure tree (math mode for \smile/\frown must not tag as Formula)
T.check(raw:find("/Formula", 1, true) == nil, "tagged PDF has zero /Formula elements")
T.check(raw:find("/S /Figure", 1, true) ~= nil, "tagged PDF still tags the utqueant score as /Figure")

-- 2. Inspect every page stream for strict BDC/BMC/EMC nesting around /Span <</ActualText ...>>
local objects, streams = {}, {}
for number, body in raw:gmatch("(%d+) 0 obj(.-)endobj") do
  objects[number] = body
  local contents = body:find("/Type /Page ", 1, true) and body:match("/Contents (%d+) 0 R")
  if contents then streams[#streams + 1] = contents end
end
T.equal(#streams, 2, "2 pages in tagged_ties.pdf")

local actual_spans = 0
for p, cid in ipairs(streams) do
  local stream = objects[cid]:match("stream\r?\n(.-)endstream")
  local stack = {}
  local inside_actual
  for start, op, after in stream:gmatch("()%f[%w](%u%u%u)%f[%W]()") do
    if op == "BDC" or op == "BMC" then
      local line = stream:sub(math.max(1, start - 200), start - 1):match("([^\r\n]*)$") or ""
      local is_actual = line:find("^/Span <</ActualText") ~= nil
      T.check(not inside_actual, ("page %d: no nested %s inside /Span /ActualText (%s)"):format(p, op, line))
      stack[#stack + 1] = { op = op, line = line, actual = is_actual, from = after }
      if is_actual then
        inside_actual = stack[#stack]
        actual_spans = actual_spans + 1
      end
    elseif op == "EMC" then
      T.check(#stack > 0, ("page %d: EMC without matching BDC/BMC"):format(p))
      local top = table.remove(stack)
      if top and top.actual then
        local content = stream:sub(top.from, start - 1)
        -- Every tie ActualText span must contain its \smile (^) or \frown (_) glyph inside it
        T.check(content:find("[(^)]TJ", 1, true) ~= nil or content:find("[(_)]TJ", 1, true) ~= nil,
          ("page %d: /Span /ActualText contains CMMI tie glyph"):format(p))
        inside_actual = nil
      end
    end
  end
  T.equal(#stack, 0, ("page %d: all BDC/BMC closed by EMC"):format(p))
end
-- 3 (heading) + 3 (page 1 running head) + 3 (running text) + 4 (para start + 3 coloured) + 3 (utqverses) + 3 (score) + 3 (page 2 running head) = 22
T.equal(actual_spans, 22, "all 22 tie /Span /ActualText blocks cleanly nested across both pages")

-- 3. PDF glyph geometry & colours on page 1 (zero leaks apart from colour/tagpdf ops)
local pages = P.pages(base .. ".pdf")
local allowed_ops = { g = true, G = true, rg = true, RG = true, gs = true }
for _, op in ipairs(pages.leaks) do
  T.check(allowed_ops[op], "no unexpected graphics-state leak: " .. op)
end
local p1_ties = P.ties(pages[1])
-- Count of CMMI glyphs on page 1:
-- heading (1+1+2=4) + running head (4) + running text (4) + para start & red (1+1+1+2=5) + utqverses (4) + score (4) = 25
T.equal(#p1_ties, 25, "page 1 has all 25 CMMI tie glyphs")
local red_ties = 0
for _, g in ipairs(p1_ties) do
  if g.colour == "1 0 0" then red_ties = red_ties + 1 end
end
-- \textcolor{red} undertie (1) + fontspec Node overtie (1) + fontspec HarfBuzz doubletie (2) = 4 red CMMI glyphs
T.equal(red_ties, 4, "all 4 red tie glyphs (\\textcolor, fontspec Node, fontspec HarfBuzz) coloured red")

-- 4. pdftotext extraction (both -layout and raw): zero math \smile (U+2323) or \frown (U+2322)
for label, txt in pairs { layout = layout_txt, plain = plain_txt } do
  T.check(txt:find("\u{2323}", 1, true) == nil, label .. ": zero leaked math smile U+2323")
  T.check(txt:find("\u{2322}", 1, true) == nil, label .. ": zero leaked math frown U+2322")
  for _, wanted in ipairs {
    "HEADING ET\u{203F}IN ET\u{2040}IN ET\u{2040}\u{203F}IN",
    "Heading et\u{203F}in et\u{2040}in et\u{2040}\u{203F}in",
    "Running: et\u{203F}in et\u{2040}in et\u{2040}\u{203F}in after.",
    "\u{203F}start and et\u{203F}in and et\u{2040}in and et\u{2040}\u{203F}in tail.",
    "1. Verse space et\u{203F}in et\u{2040}in et\u{2040}\u{203F}in end.",
    "et\u{203F}in et\u{2040}in et\u{2040}\u{203F}in",
  } do
    T.check(txt:find(wanted, 1, true) ~= nil, label .. " contains: " .. wanted)
  end
end

T.finish("tagged_ties")
