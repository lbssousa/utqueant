-- The report has the only score that asked for one.
local T = dofile((os.getenv("UTQUEANT_ROOT") or ".") .. "/tests/lib.lua")
local report = require("utqueant.json").decode(T.read(arg[1]))
T.equal(#report.scores, 1, "scores in the report")
T.equal(report.scores[1].model.voices[1].events[1].id, "reported", "the score in the report")
T.finish("report in " .. arg[1]:match("^(.*)/"))
