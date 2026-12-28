-- The messages about a source. Run by run.lua, which gives the helpers.
local T = ...
local messages = require("utqueant.messages")

T.equal(messages.printable("a\27[31m\nb\u{85}c\u{E9}"), "a?[31m?b?c\u{E9}", "control characters")
T.equal(messages.printable("a\xFFb"), "a\u{FFFD}b", "invalid UTF-8")

local list = {}
local function add(severity, message, line, column)
  list[#list + 1] = { severity = severity, code = "x", message = message, file = "k.gabc", line = line, column = column }
end
T.equal(messages.summary(messages.counts(list)), "0 errors, 0 warnings, 0 info", "nothing to say")
T.equal(#messages.grouped(list), 0, "no lines without warnings")
add("warning", "the mora", 3, 1)
add("error", "bad\27", 3, 2)
add("info", "a virga", 3, 3)
add("warning", "the ictus", 3, 4)
add("warning", "the mora", 4, 1)
T.equal(messages.summary(messages.counts(list)), "1 error, 3 warnings, 1 info", "the counts")
T.equal(messages.line(list[2]), "k.gabc:3:2: error: bad?", "one message")
T.equal(table.concat(messages.grouped(list), "\n"), "  the mora, at\n    3:1, 4:1\n  the ictus, at\n    3:4", "each message once")
for i = 1, 300 do add("warning", "the mora", 1000 + i, i) end
local lines, places = messages.grouped(list), 0
for _, line in ipairs(lines) do
  T.check(#line < 79, "TeX divides no line")
  places = places + select(2, line:gsub("%d+:%d+", ""))
end
T.equal(places, 303, "every place is there")
