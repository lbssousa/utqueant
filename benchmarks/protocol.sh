#!/bin/sh
# Formal performance benchmark protocol (docs/SPECIFICATION.md, section 8):
# measures 1 full page and 50 pages of chant, RUNS times each (5 by default),
# recording wall-clock time, LuaTeX breakdown and peak memory use.
#
# Usage: benchmarks/protocol.sh        (or: just benchmark-protocol)
#        RUNS=1 benchmarks/protocol.sh (fast smoke run)
set -eu

root=$(cd "$(dirname "$0")/.." && pwd)
runs=${RUNS:-5}
case $runs in
  ''|*[!0-9]*) echo "RUNS must be a positive integer, not '$runs'" >&2; exit 2 ;;
esac
if [ "$runs" -lt 1 ]; then
  echo "RUNS must be a positive integer, not '$runs'" >&2
  exit 2
fi

work="$root/build/benchmark-protocol"
rm -rf "$work"
mkdir -p "$work" "$root/build/texmf-var"

export TEXINPUTS="$root/tex//:$root/data//:$root/benchmarks//:"
export LUAINPUTS="$root/lua//:"
export TEXMFVAR="$root/build/texmf-var"
export TEXMFCACHE="$root/build/texmf-var"
export SOURCE_DATE_EPOCH=0
export FORCE_SOURCE_DATE=1

cat >"$work/runner.lua" <<'EOF'
-- Timed runner, calibrator and summary reporter for benchmarks/protocol.sh.
local root = assert(arg[1], "missing root")
local work = assert(arg[2], "missing work dir")
local runs = assert(tonumber(arg[3]), "missing runs")

local function read_file(path)
  local f = assert(io.open(path, "rb"))
  local text = f:read("a")
  f:close()
  return text
end

local function write_file(path, text)
  local f = assert(io.open(path, "wb"))
  f:write(text)
  f:close()
end

local function capture(cmd)
  local p = assert(io.popen(cmd, "r"))
  local out = p:read("a") or ""
  p:close()
  return out
end

local function shell_quote(s)
  return "'" .. s:gsub("'", "'\\''") .. "'"
end

local function pdf_pages(pdf)
  local out = capture("pdfinfo " .. shell_quote(pdf))
  local pages = out:match("Pages:%s*(%d+)")
  return pages and tonumber(pages) or nil
end

local function parse_log(log_path)
  local raw = read_file(log_path):gsub("\r\n", "\n")
  -- Reconstruct the BENCH line even when TeX wraps at max_print_line (79 cols).
  local bench_start = raw:find("\nBENCH ") or (raw:sub(1, 6) == "BENCH " and 1)
  if not bench_start then error("BENCH line not found in " .. log_path) end
  local tail = raw:sub(bench_start):gsub("^\n", "")
  local block = tail:match("^(.-)\n\n") or tail:match("^(.-)\n%[") or tail
  local flat = block:gsub("\n", "")
  local systems, total, breaking, rest, nodes, tex_meas = flat:match(
    "^BENCH (%d+) systems, total ([%d%.]+) s: breaking ([%d%.]+), rest of layout ([%d%.]+), nodes ([%d%.]+), TeX and measuring ([%d%.]+)"
  )
  if not systems then
    error("could not parse BENCH line in " .. log_path .. ": " .. flat)
  end

  local rss_kb, lua_kb
  local mem_pos = raw:find("\nBENCHMEM ")
  if mem_pos then
    local mem_tail = raw:sub(mem_pos + 1)
    local mem_block = mem_tail:match("^(.-)\n\n") or mem_tail:match("^(.-)\n") or mem_tail
    local mem_flat = mem_block:gsub("\n", "")
    local r, l = mem_flat:match("^BENCHMEM rss_kb=([%dNA]+) lua_kb=(%d+)")
    rss_kb = tonumber(r)
    lua_kb = tonumber(l)
  end

  return {
    systems = tonumber(systems),
    total = tonumber(total),
    breaking = tonumber(breaking),
    rest = tonumber(rest),
    nodes = tonumber(nodes),
    tex_meas = tonumber(tex_meas),
    rss_kb = rss_kb,
    lua_kb = lua_kb,
  }
end

local function run_once(job, copies, scores)
  local tex_file = work .. "/" .. job .. ".tex"
  local pdf_file = work .. "/" .. job .. ".pdf"
  local log_file = work .. "/" .. job .. ".log"
  local out_file = work .. "/" .. job .. ".stdout"
  write_file(tex_file, string.format(
    "\\def\\copies{%d}\\def\\scores{%d}\\input{real-syllables.tex}\n",
    copies, scores
  ))
  local cmd = string.format(
    "lualatex -no-shell-escape -halt-on-error -interaction=nonstopmode -output-directory=%s -jobname=%s %s >%s 2>&1",
    shell_quote(work), shell_quote(job), shell_quote(tex_file), shell_quote(out_file)
  )
  local t0 = os.gettimeofday()
  local ok = os.execute(cmd)
  local wall = os.gettimeofday() - t0
  if not ok or ok == false or (type(ok) == "number" and ok ~= 0) then
    local msg = io.open(log_file, "rb")
    local err = msg and msg:read("a"):sub(-1500) or "no log"
    if msg then msg:close() end
    error(("lualatex failed for %s (copies=%d, scores=%d):\n%s"):format(job, copies, scores, err))
  end
  local pages = assert(pdf_pages(pdf_file), "pdfinfo could not read pages of " .. pdf_file)
  local info = parse_log(log_file)
  info.wall = wall
  info.pages = pages
  return info
end

local function calibrate_one_page()
  local copies = 8
  local r = run_once("cal-1p", copies, 1)
  while r.pages > 1 and copies > 1 do
    copies = copies - 1
    r = run_once("cal-1p", copies, 1)
  end
  if r.pages ~= 1 then
    error("could not calibrate 1-page document (got " .. r.pages .. " pages at copies=1)")
  end
  -- Find the maximum copies that still fit on 1 page so the page is full.
  while true do
    local next_r = run_once("cal-1p-check", copies + 1, 1)
    if next_r.pages == 1 then
      copies, r = copies + 1, next_r
    else
      break
    end
  end
  return copies, 1, r
end

local function calibrate_fifty_pages()
  local copies, scores = 10, 43
  local seen = {}
  local r = run_once("cal-50p", copies, scores)
  local tries = 0
  while r.pages ~= 50 and tries < 15 do
    tries = tries + 1
    seen[copies .. ":" .. scores] = true
    local next_scores
    if r.pages < 50 then
      local step = math.max(1, math.floor((50 - r.pages) * scores / math.max(1, r.pages) + 0.5))
      next_scores = scores + step
    else
      local step = math.max(1, math.floor((r.pages - 50) * scores / math.max(1, r.pages) + 0.5))
      next_scores = math.max(1, scores - step)
    end
    if seen[copies .. ":" .. next_scores] and copies > 1 then
      -- Score granularity stepped over 50 pages; reduce copies per score.
      copies = copies - 1
      scores = math.max(1, math.floor(scores * (copies + 1) / copies + 0.5))
    else
      scores = next_scores
    end
    r = run_once("cal-50p", copies, scores)
  end
  if r.pages ~= 50 then
    error(("could not calibrate 50-page document (copies=%d, scores=%d gave %d pages)"):format(
      copies, scores, r.pages))
  end
  return copies, scores, r
end

local function stats(values)
  local copy = {}
  for i = 1, #values do copy[i] = values[i] end
  table.sort(copy)
  local n = #copy
  local med
  if n % 2 == 1 then
    med = copy[(n + 1) // 2]
  else
    med = (copy[n // 2] + copy[n // 2 + 1]) / 2
  end
  return { min = copy[1], median = med, max = copy[n] }
end

local function collect(list, field)
  local out = {}
  for i = 1, #list do
    if list[i][field] ~= nil then out[#out + 1] = list[i][field] end
  end
  return out
end

local function mib(kb) return kb and (kb / 1024) or nil end

local function fmt_mib(val) return val and string.format("%.1f MiB", val) or "N/A" end

local function detect_cpu()
  local f = io.open("/proc/cpuinfo", "r")
  if not f then return "unknown" end
  local text = f:read("a") or ""
  f:close()
  return text:match("model name%s*:%s*([^\n]+)") or "unknown"
end

local function benchmark_case(label, target_pages, copies, scores)
  io.write(string.format("\n=== %s (\\copies=%d, \\scores=%d) ===\n", label, copies, scores))
  io.write(string.format("  %-3s  %5s  %7s  %7s  %7s  %6s  %6s  %5s  %7s  %9s  %9s\n",
    "Run", "Pages", "Systems", "Wall(s)", "Lua(s)", "Break", "Layout", "Nodes", "TeX/Ms", "Peak RSS", "Lua heap"))
  local results = {}
  for i = 1, runs do
    local r = run_once(string.format("run-%dp-%d", target_pages, i), copies, scores)
    if r.pages ~= target_pages then
      error(string.format("%s run %d produced %d pages instead of %d", label, i, r.pages, target_pages))
    end
    results[i] = r
    io.write(string.format("  %-3d  %5d  %7d  %7.2f  %7.2f  %6.2f  %6.2f  %5.2f  %7.2f  %9s  %9s\n",
      i, r.pages, r.systems, r.wall, r.total, r.breaking, r.rest, r.nodes, r.tex_meas,
      fmt_mib(mib(r.rss_kb)), fmt_mib(mib(r.lua_kb))))
    io.flush()
  end
  local wall_s = stats(collect(results, "wall"))
  local total_s = stats(collect(results, "total"))
  local break_s = stats(collect(results, "breaking"))
  local rest_s = stats(collect(results, "rest"))
  local nodes_s = stats(collect(results, "nodes"))
  local tex_s = stats(collect(results, "tex_meas"))
  local rss_vals = collect(results, "rss_kb")
  local lua_vals = collect(results, "lua_kb")
  local rss_s = #rss_vals > 0 and stats(rss_vals) or nil
  local lua_s = #lua_vals > 0 and stats(lua_vals) or nil
  return {
    label = label,
    pages = target_pages,
    copies = copies,
    scores = scores,
    systems = results[1].systems,
    wall = wall_s,
    per_page = wall_s.median / target_pages,
    total = total_s,
    breaking = break_s,
    rest = rest_s,
    nodes = nodes_s,
    tex_meas = tex_s,
    rss = rss_s,
    lua = lua_s,
  }
end

local luatex_ver = capture("lualatex --version"):match("^([^\n]+)") or "unknown"
local shell_env = os.getenv("UTQUEANT_SHELL") or "host"
io.write("uTqueanT formal performance benchmark protocol\n")
io.write(string.format("Date:        %s\n", os.date("%Y-%m-%d")))
io.write(string.format("CPU:         %s\n", detect_cpu()))
io.write(string.format("Engine:      %s\n", luatex_ver))
io.write(string.format("Environment: %s\n", shell_env))
io.write(string.format("Runs/size:   %d\n", runs))
io.flush()

io.write("\nCalibrating and warming font cache...\n")
io.flush()
local c1, s1, cal1 = calibrate_one_page()
io.write(string.format("  1-page calibration:  \\copies=%d, \\scores=%d -> %d page (%d systems)\n",
  c1, s1, cal1.pages, cal1.systems))
io.flush()
local c50, s50, cal50 = calibrate_fifty_pages()
io.write(string.format("  50-page calibration: \\copies=%d, \\scores=%d -> %d pages (%d systems)\n",
  c50, s50, cal50.pages, cal50.systems))
io.flush()

local sum1 = benchmark_case("1 page", 1, c1, s1)
local sum50 = benchmark_case("50 pages", 50, c50, s50)

io.write("\n=== Summary ===\n")
io.write(string.format("%-9s  %7s  %21s  %9s  %33s  %19s  %9s\n",
  "Case", "Systems", "Wall min / med / max", "Med s/pg", "Med breakdown (brk/lay/nod/TeX)", "Peak RSS med / max", "Lua med"))
for _, s in ipairs({ sum1, sum50 }) do
  local rss_str = s.rss and string.format("%5.1f / %5.1f MiB", mib(s.rss.median), mib(s.rss.max)) or "N/A"
  local lua_str = s.lua and string.format("%5.1f MiB", mib(s.lua.median)) or "N/A"
  io.write(string.format("%-9s  %7d  %5.2f / %5.2f / %5.2f s  %7.2f s  %6.2f / %6.2f / %5.2f / %6.2f s  %19s  %9s\n",
    s.label, s.systems, s.wall.min, s.wall.median, s.wall.max, s.per_page,
    s.breaking.median, s.rest.median, s.nodes.median, s.tex_meas.median, rss_str, lua_str))
end

local goal = 1.0
local status1 = sum1.per_page <= goal and "PASS" or "OVER GOAL"
local status50 = sum50.per_page <= goal and "PASS" or "OVER GOAL"
io.write(string.format("\nGoal (<= 1.00 s/page): 1 page = %.2f s/page [%s], 50 pages = %.2f s/page [%s]\n",
  sum1.per_page, status1, sum50.per_page, status50))
EOF

exec texlua "$work/runner.lua" "$root" "$work" "$runs"
