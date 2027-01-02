-- Inspect staff groups and onset centres in the PDF, independently of layout.
local P = dofile((os.getenv("UTQUEANT_ROOT") or ".") .. "/tests/pdf.lua")
local T = dofile(P.root .. "/tests/lib.lua")
local json = require("utqueant.json")
local pdf = P.systems(arg[1])
local scores = json.decode(T.read(arg[2])).scores
local tol = 0.05
T.equal(#pdf.leaks, 0, "graphics state")
T.equal(#pdf, 56, "four staves per system")
local base = 0
for n, score in ipairs(scores) do
  T.equal(#score.systems, n > 3 and 1 or n, "number of systems in example " .. n)
  local times = {}
  for _, voice in ipairs(score.model.voices) do
    for _, e in ipairs(voice.events) do times[e.id] = e.time end
  end
  for line, system in ipairs(score.systems) do
    local xs, first, last = {}, pdf[base + 1], pdf[base + 4]
    local unit = first.space
    local alto_bottom = pdf[base + 2].y - 2 * unit
    local tenor_top = pdf[base + 3].y + 2 * unit
    local group, gaps, singles, bars = 0, {}, {}, {}
    for i, staff in ipairs(score.model.staves) do
      local row = pdf[base + i]
      T.near(row.x1, first.x1, tol, "shared left edge")
      T.near(row.x2, first.x2, tol, "shared right edge")
      if i > 1 then
        local prev = pdf[base + i - 1]
        T.check(prev.y - row.y >= 10 * unit - tol, "staff distance")
        local bottom, top = prev.y - 2 * unit, row.y + 2 * unit
        for _, g in ipairs(prev.music) do bottom = math.min(bottom, select(3, P.ink(g))) end
        for _, g in ipairs(row.music) do top = math.max(top, select(4, P.ink(g))) end
        T.check(bottom - top >= 2 * unit - tol, "clearance between symbols")
      end
      local notes = P.symbols(row, 0xE0A2, 0xE0A3, 0xE0A4, 0xE4E5)
      local count = n > 3 and 2 or (n == 1 and ({3,4,3,3}) or ({6,8,6,4}))[i]
      T.equal(#notes, count, "attacks on staff " .. staff.id)
      local k = 0
      for _, op in ipairs(system.objects) do
        if op.staff == staff.id and (op.role == "note" or op.role == "rest") then
          k = k + 1
          local left, right = P.ink(notes[k])
          local center = (left + right) / 2
          local time = times[op.id]
          if xs[time] then T.near(center, xs[time], tol, "onset " .. time) end
          xs[time] = center
        end
      end
      T.equal(k, count, "model attacks on staff " .. staff.id)
      for _, r in ipairs(row.rules) do
        local interrupted = n == 8 and r.y2 - r.y1 > unit
          and (math.abs(r.y2 - alto_bottom) < tol or math.abs(r.y1 - tenor_top) < tol)
        if r.y2 - r.y1 > 3.9 * unit or interrupted then bars[#bars + 1] = r end
        local function spans(top, bottom)
          return math.abs(r.y2 - top) < tol and math.abs(r.y1 - bottom) < tol
        end
        if spans(first.y + 2 * unit, last.y - 2 * unit) then group = group + 1 end
        for j = 1, 3 do
          if spans(pdf[base+j].y - 2*unit, pdf[base+j+1].y + 2*unit) then gaps[j] = (gaps[j] or 0) + 1 end
        end
        if spans(row.y + 2 * unit, row.y - 2 * unit) then singles[#singles+1] = r.x1 end
      end
    end
    T.equal(group, (n <= 2 or line == n) and 2 or 0, "group bar strokes")
    for j = 1, 3 do
      T.equal(gaps[j] or 0, (n == 2 and line == 1 or n == 5 or n == 8 and j ~= 2) and 1 or 0, "mensurstrich in gap " .. j)
    end
    T.equal(#singles, n == 3 and (line < 3 and 8 or 4) or (n == 2 and line == 2 or n >= 6) and 1 or 0, "staff bars")
    if n == 3 then
      table.sort(singles)
      for j = 1, #singles, 4 do T.near(singles[j], singles[j+3], tol, "aligned measure bars") end
    end
    local alto = pdf[base + 2]
    local heads = P.symbols(alto, 0xE0A4)
    if (n == 2 or n == 3) and line == n then
      local edge = math.huge
      for _, bar in ipairs(bars) do
        if bar.y2 - bar.y1 > 20 * unit then edge = math.min(edge, bar.x1) end
      end
      local _, right = P.ink(heads[#heads])
      -- the preferred distance after a quarter note: specification, section 5
      local preferred = 0.75 * (0.65 + 1.85 * math.log(1 + 0.25 / 0.20, 2))
      T.near(edge - right, preferred * unit, tol, "alto quarter note before group final")
    elseif n > 3 then
      T.equal(#bars, ({2, 3, 1, 3, 5, 3, 3, 3})[n-3], "stroke segments")
      local bar = bars[1]
      local center = (bar.x1 + bar.x2) / 2
      local _, left = P.ink(heads[1])
      local right = P.ink(heads[2])
      T.near(center, (left + right) / 2, tol, "bar centred between heads")
      local text = alto.text
      T.equal(#text, n == 5 and 15 or 18, "alto lyric letters")
      local _, edge = P.text_edges(text[11])
      T.check(edge + 0.9 * unit <= bar.x1 + tol, "stroke clears long syllable")
      if n ~= 5 then
        local x1 = P.text_edges(text[12])
        local _, x2 = P.text_edges(text[14])
        T.near((x1 + x2) / 2, center, tol, "text centred on bar")
      end
      if n == 4 or n >= 7 then
        local y = text[12].y
        local top, bottom = math.huge, -math.huge
        for _, stroke in ipairs(bars) do
          T.check(stroke.y2 < y or stroke.y1 > y, "no stroke crosses the lyric baseline")
          if stroke.y2 < y then bottom = math.max(bottom, stroke.y2) end
          if stroke.y1 > y then top = math.min(top, stroke.y1) end
        end
        -- The EB Garamond box of “and” has height 7.709 pt and depth 0.208 pt.
        local padding = n == 10 and 0 or n >= 9 and 0.5 or 0.25
        T.near(top - y - 7.709, padding * unit, tol, "clearance above the word")
        T.near(y - bottom - 0.208, padding * unit, tol, "clearance below the word")
        if n == 8 then
          local above, below
          for _, stroke in ipairs(bars) do
            if stroke.y1 == top then above = stroke.y2 end
            if stroke.y2 == bottom then below = stroke.y1 end
          end
          T.near(above, alto_bottom, tol, "mensurstrich starts on the alto staff")
          T.near(below, tenor_top, tol, "mensurstrich ends on the tenor staff")
        end
      end
    end
    base = base + 4
  end
end
T.finish("four staves " .. arg[3])
