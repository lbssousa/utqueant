-- What the columns of accidentals of a chord must be, found by trying every way. Used by
-- the tests of chords. A sign is { step, name, top, bottom }, with the diatonic step of its
-- note, and the signs are in any order.
local M = {}

function M.meet(a, b) return a.bottom < b.top - 1e-6 and b.bottom < a.top - 1e-6 end

-- The least number of columns: the most signs that one horizontal line can touch
function M.least(signs)
  local most = 0
  for _, a in ipairs(signs) do
    local n = 0
    for _, b in ipairs(signs) do if b.bottom < a.top - 1e-6 and b.top >= a.top - 1e-6 then n = n + 1 end end
    most = math.max(most, n)
  end
  return most
end

-- The pairs of octaves in one column: 1000 for each with equal signs, and 1 for the others
function M.shared(columns)
  local value = 0
  for _, column in ipairs(columns) do
    for i, a in ipairs(column) do
      for k = 1, i - 1 do
        local b = column[k]
        if a.step ~= b.step and (a.step - b.step) % 7 == 0 then value = value + (a.name == b.name and 1000 or 1) end
      end
    end
  end
  return value
end

-- The most that `count` columns can have of these
function M.best(signs, count)
  local most, place = -1, {}
  local function try(i)
    if i > #signs then
      local columns = {}
      for c = 1, count do columns[c] = {} end
      for k, sign in ipairs(signs) do table.insert(columns[place[k]], sign) end
      most = math.max(most, M.shared(columns))
      return
    end
    for c = 1, count do
      local ok = true
      for k = 1, i - 1 do ok = ok and not (place[k] == c and M.meet(signs[i], signs[k])) end
      if ok then place[i] = c try(i + 1) end
    end
  end
  try(1)
  return most
end

return M
