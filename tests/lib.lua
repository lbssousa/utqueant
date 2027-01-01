-- Small helpers shared by the tests, which run with texlua.
local T = { count = 0, failures = 0 }

local root = os.getenv("UTQUEANT_ROOT") or "."
-- The modules of this tree, before any other place. package.path is not enough: require
-- ignores it after kpse.set_program_name, and then looks only where LUAINPUTS says.
table.insert(package.searchers, 2, function(name)
  local path = root .. "/lua/" .. name:gsub("%.", "/") .. ".lua"
  if lfs.isfile(path) then return assert(loadfile(path)), path end
end)
T.root = root

function T.check(condition, message)
  T.count = T.count + 1
  if not condition then
    T.failures = T.failures + 1
    io.write("  FAIL: ", message, "\n")
  end
  return condition
end

function T.equal(actual, expected, message)
  return T.check(actual == expected, ("%s: expected %s, got %s"):format(message, tostring(expected), tostring(actual)))
end

function T.near(actual, expected, tolerance, message)
  return T.check(actual and math.abs(actual - expected) <= tolerance,
    ("%s: expected %.4f, got %s"):format(message, expected, tostring(actual)))
end

function T.read(path)
  local file = assert(io.open(path, "rb"))
  local text = file:read("*a")
  file:close()
  return text
end

function T.finish(name)
  print(("%s: %d checks, %d failures"):format(name, T.count, T.failures))
  os.exit(T.failures == 0 and 0 or 1)
end

-- A stand-in for a measured text, in staff spaces.
function T.text(width, options)
  local text = { width = width, height = 1.5, depth = 0.5, center = width / 2, source = "x" }
  for k, v in pairs(options or {}) do text[k] = v end
  return text
end

return T
