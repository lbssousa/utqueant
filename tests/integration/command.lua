-- The JSON report of the command line.
local T = dofile((os.getenv("UTQUEANT_ROOT") or ".") .. "/tests/lib.lua")
local json = require("utqueant.json")
local report = json.decode(T.read(arg[1]))
local names = {}
for name in pairs(report) do names[#names + 1] = name end
table.sort(names)
T.equal(table.concat(names, " "), "command counts diagnostics generator options output sha256 source type version", "the fields of the report")
T.equal(report.version .. " " .. report.command .. " " .. report.source .. " " .. report.type .. " " .. report.output, "1 convert a b.gabc gabc out.utq.tex", "the report")
T.equal(report.generator, "utqueant " .. require("utqueant.convert").version, "the version in the report")
T.equal(report.sha256, require("utqueant.sha256")(T.read(arg[2])), "the source in the report")
T.equal(json.encode(report.options), '{"breaks":"respect","hollow-notes":"ignore"}', "the options")
T.equal(json.encode(report.counts), '{"error":0,"info":1,"warning":1}', "the counts")
T.equal(json.encode(report.diagnostics), '[{"code":"shape-simplified","column":8,"file":"a b.gabc","line":3,"message":"the virga is engraved as an ordinary note","severity":"info"},'
  .. '{"code":"note-sign-ignored","column":10,"file":"a b.gabc","line":3,"message":"the mora is not engraved","severity":"warning"}]', "the whole list, also without --info")
T.finish("report of the command line")
