-- The text around the scores of alternative-traces.tex. Usage:
-- texlua alternative-traces.lua job untagged|tagged
local T = dofile((os.getenv("UTQUEANT_ROOT") or ".") .. "/tests/lib.lua")
local job, variant = arg[1], arg[2]

local probes, lines, texts, others = {}, {}, {}, {}
for line in T.read(job .. ".log"):gmatch("PROBE ([^\n]*)") do probes[#probes + 1] = line end
for line in T.read(job .. ".txt"):gmatch("[^\n]*PSALM[^\n]*") do lines[#lines + 1] = line:gsub("^%s+", "") end
for hex in T.read(job .. ".pdf"):gmatch("/Alt <FEFF(%x+)>") do
  local text = hex:gsub("%x%x%x%x", function(unit) return utf8.char(tonumber(unit, 16)) end)
  local list = text:sub(1, 2) == "A " and text:find(" b$") and others or texts
  list[#list + 1] = text
end

T.equal(#probes, 4, "probes")
T.equal(#lines, 4, "lines of text")
for i = 1, 4 do
  T.equal(probes[i], probes[1], "plain text of commands, probe " .. i)
  T.equal(lines[i], "PSALM iv A psalm IV a", "text around the scores, line " .. i)
end
T.equal(table.concat(texts, "|"), "Musical score: a|A ††§¶x|After CAPS low ¶¶$†", "texts of the scores")
T.equal(#others, variant == "tagged" and 2 or 0, "other alternative texts")
T.equal(others[2], others[1], "another alternative text after a score")
T.finish("alternative texts, traces of a score, " .. variant)
