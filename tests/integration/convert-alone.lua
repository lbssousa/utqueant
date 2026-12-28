-- Six scores: two files, each on wide lines, on narrow ones and with other fonts.
local T = dofile((os.getenv("UTQUEANT_ROOT") or ".") .. "/tests/lib.lua")
local json = require("utqueant.json")
local scores = json.decode(T.read(arg[1])).scores
T.equal(#scores, 6, "six scores")
for i = 1, 4, 3 do
  local wide, narrow, other = scores[i], scores[i + 1], scores[i + 2]
  T.check(json.encode(wide.model) == json.encode(narrow.model), "the same music at two widths")
  T.check(json.encode(wide.model) == json.encode(other.model), "the same music with other fonts")
  T.check(#narrow.systems > #wide.systems, "more lines on the narrow page")
  T.equal(wide.font .. " " .. other.font, "Bravura Leland", "the music fonts")
end
-- what a reader copies: no character has become another one
local text = T.read(arg[2])
for _, wanted in ipairs { "\\canary", "^^5ccanary", "|canary", "/canary", "é†é", "a--b", "a---b", '"a"b"', "''a'", "``a`", "!`a", "?`a", "a,,b", "<<a>>",
  "a--b", "#1", "%a", "&a", "a_b", "~a", "a$b", "$a", "[a]", "a;b:c!d?", "(a=b)+c/d@e", "~\\", "℣. a", "A/. b", "c A/.", "℣. Al" } do
  local count, from = 0, 1
  while true do
    local first, last = text:find(wanted, from, true)
    if not first then break end
    count, from = count + 1, last + 1
  end
  T.check(count >= 3, ("'%s' is %d times in the PDF"):format(wanted, count))
end
T.finish("converted files alone")
