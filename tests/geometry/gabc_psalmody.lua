-- Measures GABC psalmody (r1, [ocba], r with hollow-notes), Ps., ~/<sp>ut</sp> elisions,
-- and custos=false default vs custos=true in the PDF, plus equivalence and pdftotext.
-- Usage: texlua gabc_psalmody.lua file.pdf file.txt file.utqgeom.json font
local P = dofile((os.getenv("UTQUEANT_ROOT") or ".") .. "/tests/pdf.lua")
local T = dofile(P.root .. "/tests/lib.lua")
local json = require("utqueant.json")
local tolerance = 0.05 -- pt

local systems = P.systems(arg[1])
local copied = T.read(arg[2])
local scores = json.decode(T.read(arg[3])).scores
local font_name = arg[4]

T.equal(#scores, 8, font_name .. ": 8 scores")

local leaks = {}
for _, op in ipairs(systems.leaks) do
  if op ~= "g" and op ~= "G" and op ~= "rg" and op ~= "RG" then leaks[#leaks + 1] = op end
end
T.equal(table.concat(leaks, " "), "", font_name .. ": zero graphics-state leaks")

-- Equivalence: feed == converted == direct within each group
local function same_group(label, first, count)
  local base = scores[first]
  T.equal(#base.systems, 2, label .. ": 2 systems")
  for k = 1, count - 1 do
    local other = scores[first + k]
    T.check(json.encode(base.model) == json.encode(other.model), ("%s (%d): same model"):format(label, k))
    T.check(json.encode(base.systems) == json.encode(other.systems), ("%s (%d): same geometry"):format(label, k))
  end
end
same_group(font_name .. " hollow-notes=additional", 1, 3)
same_group(font_name .. " hollow-notes=ignore", 4, 3)
same_group(font_name .. " custos=true", 7, 2)

local function classify_polygons(sys)
  local accents, braces, custodes = {}, {}, {}
  for _, p in ipairs(sys.polygons) do
    if #p.corners == 4 then accents[#accents + 1] = p
    elseif #p.corners > 20 then braces[#braces + 1] = p
    else custodes[#custodes + 1] = p end
  end
  return accents, braces, custodes
end

local function underties(sys)
  local out = {}
  for _, c in ipairs(sys.curves) do
    if c.outer[2] < sys.y - 2 * sys.space then out[#out + 1] = c end
  end
  table.sort(out, function(a, b) return a.outer[1] < b.outer[1] end)
  return out
end

-- Check Group 1 (direct inclusion, score 3 -> PDF systems 5 and 6)
do
  local s1, s2 = systems[5], systems[6]
  local sp = s1.space
  local accents, braces, custodes = classify_polygons(s1)
  T.equal(#braces, 1, font_name .. " add line 1: 1 curly brace for [ocba]")
  T.equal(#accents, 2, font_name .. " add line 1: 2 accents (over brace and over r1)")
  T.equal(#custodes, 0, font_name .. " add line 1: no custos by default (custos=false)")
  local lp, rp = P.symbols(s1, 0xE0F5), P.symbols(s1, 0xE0F6)
  T.equal(#lp .. " " .. #rp, "1 1", font_name .. " add line 1: 1 parenthesized additional note (hr)")
  local l1_text = P.lines(s1)[1].text
  T.check(not l1_text:find("Ps.", 1, true), font_name .. " add line 1: Ps. moved off line 1")

  local a2, b2, c2 = classify_polygons(s2)
  T.equal(#a2 + #b2 + #c2, 0, font_name .. " add line 2: no accents/braces/custodes")
  local l2 = P.lines(s2)[1]
  T.check(l2.text:find("Ps.", 1, true) ~= nil, font_name .. " add line 2: Ps. present on line 2")
  local uts = underties(s2)
  T.equal(#uts, 2, font_name .. " add line 2: 2 elision underties (~ and <sp>ut</sp>, none for <sp>~</sp>)")
  local heads2 = P.symbols(s2, 0xE0A4)
  T.equal(#heads2, 3, font_name .. " add line 2: 3 notes")
  local function head_center(g) local x1, x2 = P.ink(g); return (x1 + x2) / 2 end
  for i = 1, 2 do
    local umid = (uts[i].outer[1] + uts[i].outer[7]) / 2
    T.near(umid, head_center(heads2[i]), tolerance, ("%s add line 2: syllable %d centred on undertie"):format(font_name, i))
  end
  -- JSON center_rule checks on line 2 of score 3
  local rules = {}
  for _, obj in ipairs(scores[3].systems[2].objects) do
    if obj.role == "syllable" then rules[#rules + 1] = obj.center_rule end
  end
  T.equal(table.concat(rules, " "), "elision elision glyphs", font_name .. " add line 2: center_rule values")
end

-- Check Group 2 (direct inclusion with hollow-notes=ignore, score 6 -> PDF systems 11 and 12)
do
  local s1 = systems[11]
  local accents, braces, custodes = classify_polygons(s1)
  T.equal(#braces, 1, font_name .. " ignore line 1: 1 curly brace for [ocba]")
  T.equal(#accents, 2, font_name .. " ignore line 1: 2 accents (over brace and over r1)")
  T.equal(#custodes, 0, font_name .. " ignore line 1: no custos by default")
  local lp, rp = P.symbols(s1, 0xE0F5), P.symbols(s1, 0xE0F6)
  T.equal(#lp .. " " .. #rp, "0 0", font_name .. " ignore line 1: 0 parentheses when hollow-notes=ignore")
end

-- Check Group 3 (direct inclusion with custos=true, score 8 -> PDF systems 15 and 16)
do
  local s1, s2 = systems[15], systems[16]
  local sp = s1.space
  local _, _, c1 = classify_polygons(s1)
  local _, _, c2 = classify_polygons(s2)
  T.equal(#c1, 1, font_name .. " custos=true line 1: 1 custos polygon")
  T.near(c1[1].y1, s1.y + (-1.0 - 0.40) * sp, tolerance, font_name .. " custos=true line 1: custos at g' (-1.0)")
  T.near(c1[1].y2, s1.y + (-1.0 + 1.15) * sp, tolerance, font_name .. " custos=true line 1: upward tail")
  T.equal(#c2, 0, font_name .. " custos=true line 2: no custos on last line")
end

-- Check pdftotext output
T.check(copied:find("Ps. Et\u{203F}in", 1, true) ~= nil, font_name .. ": pdftotext copies moved Ps. and ~ as Ps. Et‿in")
T.check(copied:find("a\u{203F}e", 1, true) ~= nil, font_name .. ": pdftotext copies <sp>ut</sp> as a‿e")
T.check(copied:find("a~b", 1, true) ~= nil, font_name .. ": pdftotext keeps literal <sp>~</sp> as a~b")

T.equal(#systems, 16, font_name .. ": 16 systems total")
T.finish("gabc_psalmody " .. font_name)
