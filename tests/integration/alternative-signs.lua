-- What a reader finds of the liturgical signs in alternative-signs.tex. Usage:
-- texlua alternative-signs.lua job gregorio|text|hidden|tagged
local T = dofile((os.getenv("UTQUEANT_ROOT") or ".") .. "/tests/lib.lua")
local job, variant = arg[1], arg[2]
local pdf = T.read(job .. ".pdf")

local function decode(hex)
  return (hex:gsub("%x%x%x%x", function(unit) return utf8.char(tonumber(unit, 16)) end))
end

local before_syllables = "Musical score: ℣. Dómi ℟. stra A/. Ave ℣. Et ℟ o ✠ pax ℣. Et"
local expected = {
  "Musical score: Gloria Patri ij. et Filio f",
  "Musical score: 1. Tu es Pe 2. Domine",
  before_syllables,
  before_syllables,
  "Musical score: ℣. Dómi ℟. stra A/. Ave ℟. o",
  "Musical score: ℣. Et A/. A ℟. o ✠ e ℣ ℟. a",
  "Musical score: a ℣. b ij. c ✠ Allelu iij.",
  "Musical score",
  "Musical score: a b",
  "℣. Ave * A/.",
}
local texts = {}
for hex in pdf:gmatch("/Alt <FEFF(%x+)>") do texts[#texts + 1] = decode(hex) end
T.equal(#texts, #expected, "alternative texts")
for i, text in ipairs(expected) do T.equal(texts[i], text, "text of score " .. i) end

-- the signs were drawn as the variant says
local drawn = pdf:find("greextra", 1, true) ~= nil
T.equal(drawn, variant == "gregorio" or variant == "tagged", "the font greextra is used")

local probe = T.read(job .. ".log"):match("PROBE ([^\n]*)")
T.equal(probe, "before ℣. and A/ after", "plain text around \\utqueantsign")

-- the marked contents of each page: well nested, and a sign has none inside
local outside = {}
for stream in pdf:gmatch("stream\r?\n(.-)endstream") do
  local open = {}
  for start, operator in stream:gmatch("()%f[%w](%u%u%u)%f[%W]") do
    if operator == "BDC" or operator == "BMC" then
      local properties = stream:sub(math.max(1, start - 4000), start - 1):match("([^\n]*)$")
      local sign = properties:match("^/Span <</ActualText <FEFF(%x+)>")
      local parent = open[#open]
      T.check(#open == 0 or sign and #open == 1, "a marked content inside another: " .. properties)
      if variant == "tagged" and sign then
        T.check(parent and parent:find("/MCID", 1, true), "the sign " .. decode(sign) .. " is outside the structure")
        if parent and not parent:find("^/Figure") then outside[#outside + 1] = decode(sign) end
      end
      open[#open + 1] = properties
    elseif operator == "EMC" then
      T.check(#open > 0, "the end of a marked content that is not open")
      open[#open] = nil
    end
  end
  T.equal(#open, 0, "open marked contents at the end of a page")
end
if variant == "tagged" then
  table.sort(outside)
  T.equal(table.concat(outside, " "), "* * A/ † ℟ ℣ ℣ ✠ ✠", "signs outside the scores")
  T.equal(decode(pdf:match("/T <FEFF(%x+)>") or ""), "℣. Title *", "the title of the section in the structure")
end
T.finish("alternative texts, signs, " .. variant)
