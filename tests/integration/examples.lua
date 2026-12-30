-- Integration test for examples/chant/:
-- Verifies psalm-tone.gabc report (0 errors, 0 warnings), tagged PDF structure
-- (pages >= 3, exact /S /Figure count with artifact excluded, zero /S /Formula,
-- /BBox and /Alt texts), and clean pdftotext extraction of lyrics, moved Ps.,
-- liturgical signs (†, *), and elision ties (‿, ⁀, ⁀‿) with zero leaked ⌣/⌢.
-- Usage: texlua tests/integration/examples.lua build/chant-booklet build/examples/psalm-tone.json
local T = dofile((os.getenv("UTQUEANT_ROOT") or ".") .. "/tests/lib.lua")
local json = require("utqueant.json")

local base, report_path = arg[1], arg[2]
local pdf_path = base .. ".pdf"
local log_path = base .. ".log"
local layout_txt = T.read(base .. "-layout.txt")
local plain_txt = T.read(base .. "-plain.txt")
local log_txt = T.read(log_path)

-- 1. Check psalm-tone.gabc JSON report: 0 errors, 0 warnings.
local report = json.decode(T.read(report_path))
T.equal(report.counts.error, 0, "psalm-tone.gabc has 0 GABC errors")
T.equal(report.counts.warning, 0, "psalm-tone.gabc has 0 GABC warnings")
T.equal(report.options["hollow-notes"], "additional", "psalm-tone.gabc converted with hollow-notes=additional")

-- 2. Check LaTeX log: zero tagpdf Parent-Child warnings and only the expected
--    populus-sion.gabc warning summary from Package utqueant.
T.check(log_txt:find("tagpdf Warning: Parent-Child", 1, true) == nil,
  "chant-booklet.log has zero tagpdf Parent-Child warnings")
-- Join wrapped lines inside utqueant Warning blocks (up to the blank line that follows each).
local utq_warnings = {}
for block in log_txt:gmatch("Package utqueant Warning: (.-)\r?\n\r?\n") do
  utq_warnings[#utq_warnings + 1] = (block:gsub("\r?\n", ""))
end
T.equal(#utq_warnings, 1, "exactly one Package utqueant Warning in chant-booklet.log")
T.check(utq_warnings[1] and utq_warnings[1]:find("populus-sion.gabc' has 0 errors,", 1, true) ~= nil,
  "only Package utqueant Warning is the expected populus-sion.gabc summary")

-- 3. Inspect the compressed tagged PDF via LuaTeX's pdfe library.
local function decode_alt(s)
  if not s then return nil end
  -- pdfe returns hex strings without angle brackets when /Alt is hex-encoded.
  if s:match("^FEFF%x+$") and #s % 4 == 0 then
    local out, i = {}, 5
    while i <= #s do
      local code = tonumber(s:sub(i, i + 3), 16)
      i = i + 4
      if code >= 0xD800 and code < 0xDC00 and i + 3 <= #s then
        local low = tonumber(s:sub(i, i + 3), 16)
        i = i + 4
        code = 0x10000 + (code - 0xD800) * 0x400 + (low - 0xDC00)
      end
      out[#out + 1] = utf8.char(code)
    end
    return table.concat(out)
  end
  if s:sub(1, 2) == "\254\255" then
    local out, i = {}, 3
    while i < #s do
      local code = s:byte(i) * 256 + s:byte(i + 1)
      i = i + 2
      if code >= 0xD800 and code < 0xDC00 and i < #s then
        local low = s:byte(i) * 256 + s:byte(i + 1)
        i = i + 2
        code = 0x10000 + (code - 0xD800) * 0x400 + (low - 0xDC00)
      end
      out[#out + 1] = utf8.char(code)
    end
    return table.concat(out)
  end
  return s
end

local doc = assert(pdfe.open(pdf_path), "cannot open " .. pdf_path)
local npages = pdfe.getnofpages(doc)
T.check(npages >= 3, ("chant-booklet.pdf spans at least 3 pages (got %d)"):format(npages))

local catalog = pdfe.getcatalog(doc)
local root = catalog and catalog.StructTreeRoot
T.check(root ~= nil, "chant-booklet.pdf has a StructTreeRoot (tagged PDF)")

local counts, figures = {}, {}
local function walk(node)
  if type(node) ~= "userdata" then return end
  local kind = pdfe.type(node)
  if kind == "pdfe.array" then
    for i = 1, #node do walk(node[i]) end
  elseif kind == "pdfe.dictionary" then
    local s = node.S
    if s then
      counts[s] = (counts[s] or 0) + 1
      if s == "Figure" then
        local a = node.A
        local has_bbox = false
        if type(a) == "userdata" then
          if pdfe.type(a) == "pdfe.dictionary" and a.BBox then
            has_bbox = true
          elseif pdfe.type(a) == "pdfe.array" then
            for i = 1, #a do
              local item = a[i]
              if type(item) == "userdata" and pdfe.type(item) == "pdfe.dictionary" and item.BBox then
                has_bbox = true
              end
            end
          end
        end
        figures[#figures + 1] = { alt = decode_alt(node.Alt), bbox = has_bbox }
      end
    end
    if node.K then walk(node.K) end
  end
end
walk(root)
pdfe.close(doc)

-- 9 scores in chant-booklet.tex: 8 non-artifact scores + 1 artifact=true score.
T.equal(counts.Figure or 0, 8, "8 /S /Figure elements (all 8 non-artifact scores tagged, artifact score excluded)")
T.equal(counts.Formula or 0, 0, "0 /S /Formula elements in the structure tree")

for i, fig in ipairs(figures) do
  T.check(fig.alt ~= nil and #fig.alt > 0, ("Figure %d has non-empty /Alt"):format(i))
  T.check(fig.bbox, ("Figure %d has /BBox after second pass"):format(i))
end

-- Direct and converted GABC scores produce identical /Alt texts.
T.equal(figures[1].alt, figures[2].alt, "populus-sion.gabc and populus-sion.utq.tex have identical /Alt")
T.check(figures[1].alt:find("Pópulus Sion", 1, true) ~= nil, "Figure 1 /Alt contains Pópulus Sion")
T.check(figures[1].alt:find("Ps. Qui regis Israel", 1, true) ~= nil, "Figure 1 /Alt contains moved Ps. Qui regis Israel")

T.equal(figures[3].alt, figures[4].alt, "psalm-tone.gabc and psalm-tone.utq.tex have identical /Alt")
T.check(figures[3].alt:find("Ps. Laudáte Dóminum", 1, true) ~= nil, "Figure 3 /Alt contains moved Ps. Laudáte Dóminum")
-- Elision ties become word spaces in automatic /Alt text (A71).
T.check(figures[3].alt:find("laudáte eum", 1, true) ~= nil, "Figure 3 /Alt converts ~ elision to word space")
T.check(figures[3].alt:find("confirmáta est", 1, true) ~= nil, "Figure 3 /Alt converts <sp>ut</sp> to word space")
T.check(figures[3].alt:find("misericórdia ejus", 1, true) ~= nil, "Figure 3 /Alt converts <sp>ot</sp> to word space")
T.check(figures[3].alt:find("princípio et nunc", 1, true) ~= nil, "Figure 3 /Alt converts <sp>dt</sp> to word space")

T.check(figures[5].alt:find("Laudáte eum omnes pópuli.", 1, true) ~= nil, "Figure 5 (lyric-tie=overtie) /Alt converts ~ to space")
T.check(figures[6].alt:find("Dónec ponam inimícos", 1, true) ~= nil, "Figure 6 (Level 1 psalmody) /Alt contains lyrics")
T.equal(figures[7].alt, "Musical score", "Figure 7 (textless Level 2 tone) has default 'Musical score' /Alt")
T.equal(figures[8].alt,
  "Illustrative two-stanza Latin chant with custos, elision ties, and melisma extenders",
  "Figure 8 has custom alt= text")

-- 4. Check pdftotext extraction (both -layout and plain):
--    zero leaked math \smile (U+2323) or \frown (U+2322), and presence of key
--    lyrics, moved Ps., liturgical signs (†, *), and elision ties (‿, ⁀, ⁀‿).
for label, txt in pairs { layout = layout_txt, plain = plain_txt } do
  T.check(txt:find("\u{2323}", 1, true) == nil, label .. ": zero leaked math smile U+2323")
  T.check(txt:find("\u{2322}", 1, true) == nil, label .. ": zero leaked math frown U+2322")
  for _, wanted in ipairs {
    "Ps. Qui",
    "Ps. Lau",
    "te\u{203F}e",
    "ta\u{203F}est",
    "tri\u{203F}et",
    "a\u{2040}e",
    "o\u{2040}\u{203F}et",
    "te\u{2040}e",
    "ra\u{203F}in",
    "lo\u{2040}\u{203F}in",
    "†",
    "*",
    "Intonatio",
    "Tenor",
    "Flexa",
    "Mediatio",
    "Terminatio",
    "1. Dixit Dóminus Dómino meo: * Sede a dextris meis.",
    "Glória Patri, et Fílio, * et Spirítui Sancto.",
  } do
    T.check(txt:find(wanted, 1, true) ~= nil, label .. " contains: " .. wanted)
  end
end

T.finish("examples")
