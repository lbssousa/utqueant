-- Custos, melisma extenders, and elision alternative text.
-- Run by run.lua, which gives the helpers.
local T, font = ...
local model = require("utqueant.model")
local layout = require("utqueant.layout")
local alternative = require("utqueant.alternative")
local d = layout.defaults

local function by_role(system, role)
  local out = {}
  for _, op in ipairs(system.ops) do
    if op.role == role then out[#out + 1] = op end
  end
  return out
end

local function poly_bounds(points)
  local x1, x2, y1, y2 = math.huge, -math.huge, math.huge, -math.huge
  for i = 1, #points, 2 do
    x1, x2 = math.min(x1, points[i]), math.max(x2, points[i])
    y1, y2 = math.min(y1, points[i + 1]), math.max(y2, points[i + 1])
  end
  return x1, x2, y1, y2
end

local function signed_area(points)
  local area = 0
  local n = #points / 2
  for i = 1, n do
    local x1, y1 = points[2 * i - 1], points[2 * i]
    local j = i % n + 1
    local x2, y2 = points[2 * j - 1], points[2 * j]
    area = area + x1 * y2 - x2 * y1
  end
  return area / 2
end

local function find_note(system, id)
  for _, op in ipairs(system.ops) do
    if op.role == "note" and op.id == id then return op end
  end
end

-- ---- 1. Custos ----

-- 1a. Omitted by default and on one-line scores
do
  local s = model.new()
  s:add_note { id = "n1", text = "g'" }
  s:add_break {}
  s:add_note { id = "n2", text = "a'" }
  T.check(s:finish(), "custos default score valid")

  local sys_off = assert(layout.score(s, { width = 40, font = font }))
  T.equal(#sys_off, 2, "default: 2 systems")
  T.equal(#by_role(sys_off[1], "custos"), 0, "default custos=false: no custos on line 1")
  T.equal(#by_role(sys_off[2], "custos"), 0, "default custos=false: no custos on line 2")

  local s1 = model.new()
  s1:add_note { id = "n1", text = "g'" }
  s1:add_note { id = "n2", text = "a'" }
  T.check(s1:finish(), "1-line score valid")
  local sys_one = assert(layout.score(s1, { width = 40, font = font, custos = true }))
  T.equal(#sys_one, 1, "1-line score: 1 system")
  T.equal(#by_role(sys_one[1], "custos"), 0, "1-line score: no custos even with custos=true")
end

-- 1b. Multi-line score: pitch, upward/downward tail, polygon winding, omitted on last line
do
  local s = model.new()
  s:add_note { id = "n1", text = "g'" }
  s:add_break {}
  s:add_note { id = "n2", text = "a'" }   -- y = -0.5 (< 1.5 -> upward tail)
  s:add_break {}
  s:add_note { id = "n3", text = "e''" }  -- y = 1.5 (>= 1.5 -> downward tail)
  s:add_break {}
  s:add_note { id = "n4", text = "c'" }   -- y = -3 (ledger line below)
  s:add_break {}
  s:add_note { id = "n5", text = "c'''" } -- y = 4 (2 ledger lines above, downward tail)
  T.check(s:finish(), "custos pitches score valid")

  local systems = assert(layout.score(s, { width = 40, font = font, custos = true }))
  T.equal(#systems, 5, "custos pitches: 5 systems")
  local expected = {
    { id = "n2", y = -0.5, dir = 1, ledgers = 0 },
    { id = "n3", y = 1.5, dir = -1, ledgers = 0 },
    { id = "n4", y = -3, dir = 1, ledgers = 1 },
    { id = "n5", y = 4, dir = -1, ledgers = 2 },
  }
  for i, exp in ipairs(expected) do
    local sys = systems[i]
    local c = by_role(sys, "custos")
    T.equal(#c, 1, "custos pitches line " .. i .. ": 1 custos")
    local op = c[1]
    T.equal(op.op, "polygon", "custos is a polygon")
    T.equal(op.note, exp.id, "custos line " .. i .. ": note id")
    T.near(op.y, exp.y, 1e-6, "custos line " .. i .. ": pitch y")
    local x1, x2, y1, y2 = poly_bounds(op.points)
    T.near(x2, sys.width - d.sign_end, 1e-6, "custos line " .. i .. ": ends sign_end before width")
    T.near(x2 - x1, 0.92, 1e-6, "custos line " .. i .. ": width")
    T.check(signed_area(op.points) > 0, "custos line " .. i .. ": positive (CCW) area")
    if exp.dir == 1 then
      T.near(y1, exp.y - 0.40, 1e-6, "custos line " .. i .. ": upward tail bottom")
      T.near(y2, exp.y + 1.15, 1e-6, "custos line " .. i .. ": upward tail top")
    else
      T.near(y1, exp.y - 1.15, 1e-6, "custos line " .. i .. ": downward tail bottom")
      T.near(y2, exp.y + 0.40, 1e-6, "custos line " .. i .. ": downward tail top")
    end
    T.check(sys.top >= y2 - 1e-6 and sys.bottom <= y1 + 1e-6, "custos line " .. i .. ": included in top/bottom")
    -- count ledger lines overlapping the custos x range
    local c_ledgers = 0
    for _, l in ipairs(by_role(sys, "leger")) do
      if l.x1 < x2 and l.x2 > x1 then
        c_ledgers = c_ledgers + 1
        T.near(l.x1, x1 - font.defaults.legerLineExtension, 1e-6, "custos ledger left")
        T.near(l.x2, x1 + 0.78 + font.defaults.legerLineExtension, 1e-6, "custos ledger right")
        T.check(l.x2 <= sys.width + 1e-6, "custos ledger stays inside width")
      end
    end
    T.equal(c_ledgers, exp.ledgers, "custos line " .. i .. ": ledger count")
  end
  T.equal(#by_role(systems[5], "custos"), 0, "custos omitted on last line")
end

-- 1c. Accidental shown iff next note alters from next signature, and courtesy clef/key change uses NEW clef/key
do
  local s = model.new()
  s:add_note { id = "n1", text = "g'" }
  s:add_break {}
  s:add_note { id = "n2", text = "fis'" } -- altered in key 0 -> sharp
  s:set_clef("bass")
  s:set_key("1") -- 1 sharp (F#)
  s:add_break {}
  s:add_note { id = "n3", text = "fis" }  -- in bass clef y = 1.0, in key 1 -> NO accidental
  s:add_break {}
  s:add_note { id = "n4", text = "f" }    -- in bass clef y = 1.0, in key 1 -> natural!
  T.check(s:finish(), "custos clef/key change valid")

  local systems = assert(layout.score(s, { width = 45, font = font, custos = true }))
  T.equal(#systems, 4, "custos clef/key: 4 systems")

  -- Line 1: custos for n2 (fis', y = -1.5, with sharp)
  local c1, a1 = by_role(systems[1], "custos")[1], by_role(systems[1], "custos-accidental")
  T.equal(#a1, 1, "line 1: custos has accidental")
  T.equal(a1[1].name, "accidentalSharp", "line 1: sharp")
  T.equal(a1[1].note, "n2", "line 1: accidental note id")
  T.near(a1[1].y, c1.y, 1e-6, "line 1: accidental pitch")
  local abox = font:box("accidentalSharp")
  T.near(c1.x - (a1[1].x + abox.right), d.accidental_gap, 1e-6, "line 1: accidental_gap before custos")

  -- Line 2: courtesy bass clef + courtesy F# key change BEFORE custos for n3 (fis in bass -> y = 1.0, NO accidental!)
  local c2, a2 = by_role(systems[2], "custos")[1], by_role(systems[2], "custos-accidental")
  T.equal(#a2, 0, "line 2: no custos accidental when next note matches new key")
  T.equal(c2.note, "n3", "line 2: custos note id")
  T.near(c2.y, 1.0, 1e-6, "line 2: custos positioned in NEW bass clef (fis = +1.0)")
  local clef_c = by_role(systems[2], "clef-change")[1]
  local key_c = by_role(systems[2], "key-change")[1]
  T.check(clef_c and key_c, "line 2: courtesy clef and key present")
  local kbox = font:box(key_c.name)
  T.check(clef_c.x < key_c.x and key_c.x + kbox.right < c2.x, "line 2: order is clef-change, key-change, custos")
  T.near(c2.x - (key_c.x + kbox.right), d.custos_gap, 1e-6, "line 2: custos_gap after courtesy key change")

  -- Line 3: custos for n4 (f natural in key 1 -> natural accidental)
  local c3, a3 = by_role(systems[3], "custos")[1], by_role(systems[3], "custos-accidental")
  T.equal(#a3, 1, "line 3: custos has natural")
  T.equal(a3[1].name, "accidentalNatural", "line 3: natural")
  T.near(c3.y, 1.0, 1e-6, "line 3: bass clef f = +1.0")
  T.equal(#by_role(systems[4], "custos"), 0, "line 4: no custos on last line")
end

-- 1d. Interaction with bars and repeat bars at breaks
do
  local s = model.new()
  s:add_note { id = "n1", text = "g'" }
  s:add_bar { id = "b1", type = "maior" }
  s:add_break {}
  s:add_note { id = "n2", text = "a'" }
  s:add_bar { id = "b2", type = "repeat-both" }
  s:add_break {}
  s:add_note { id = "n3", text = "b'" }
  s:add_bar { id = "b3", type = "maior" }
  s:add_bar { id = "b4", type = "repeat-start" }
  s:add_break {}
  s:add_note { id = "n4", text = "c''" }
  s:add_bar { id = "b5", type = "repeat-end" }
  T.check(s:finish(), "custos repeat bars valid")

  local systems = assert(layout.score(s, { width = 40, font = font, custos = true }))
  T.equal(#systems, 4, "custos repeats: 4 systems")
  local targets = { { "n2", -0.5 }, { "n3", 0.0 }, { "n4", 0.5 } }
  for i, tgt in ipairs(targets) do
    local sys = systems[i]
    local c = by_role(sys, "custos")[1]
    T.check(c, "custos repeats line " .. i .. ": has custos")
    T.equal(c.note, tgt[1], "custos repeats line " .. i .. ": note id")
    T.near(c.y, tgt[2], 1e-6, "custos repeats line " .. i .. ": pitch")
    local bar_right = -math.huge
    for _, op in ipairs(by_role(sys, "bar")) do bar_right = math.max(bar_right, op.x2) end
    T.check(c.x - bar_right >= d.custos_gap - 1e-5, "custos repeats line " .. i .. ": clears closing bar by custos_gap")
    T.near(c.x + 0.92, sys.width - d.sign_end, 1e-6, "custos repeats line " .. i .. ": inside width")
  end
  T.equal(#by_role(systems[4], "custos"), 0, "custos repeats: omitted on last line")
end

-- 1e. Multi-line reciting notes (double-whole and breve-wide): custos shows repeated reciting note!
do
  local function recited_words(n, w)
    local words, x = {}, 0
    for i = 1, n do
      words[i] = { from = x, to = x + w, source = "word" .. i }
      x = x + w + 0.5
    end
    return T.text(x - 0.5, { words = words })
  end
  for _, style in ipairs { "double-whole", "breve-wide" } do
    local s = model.new()
    s:add_note { id = "r1", text = "bes'", role = "recite" }
    s:add_syllable { note = "r1", text = recited_words(10, 4) }
    s:add_note { id = "n2", text = "g'" }
    s:add_syllable { note = "n2", text = T.text(1) }
    T.check(s:finish(), "custos recite " .. style .. " valid")

    local systems = assert(layout.score(s, { width = 26, font = font, custos = true, recite_note = style }))
    T.check(#systems >= 2, "custos recite " .. style .. ": breaks across lines")
    local c1 = by_role(systems[1], "custos")[1]
    local a1 = by_role(systems[1], "custos-accidental")[1]
    T.check(c1, "custos recite " .. style .. ": line 1 has custos")
    T.equal(c1.note, "r1", "custos recite " .. style .. ": shows repeated reciting note id")
    T.near(c1.y, 0.0, 1e-6, "custos recite " .. style .. ": pitch of bes'")
    T.check(a1 and a1.name == "accidentalFlat", "custos recite " .. style .. ": shows flat of repeated bes'")
    if style == "breve-wide" then
      local n1 = find_note(systems[1], "r1")
      local _, bx2 = poly_bounds(n1.points)
      local abox = font:box(a1.name)
      T.check(a1.x + abox.left - bx2 >= d.custos_gap - 1e-5, "custos breve-wide: wide figure clears custos accidental")
    end
    T.equal(#by_role(systems[#systems], "custos"), 0, "custos recite " .. style .. ": omitted on last line")
  end
end

-- 1f. Line breaking reserves custos width and never overflows target width
do
  local s = model.new()
  for i = 1, 8 do
    s:add_note { id = "n" .. i, text = i % 2 == 1 and "g'" or "fis'" }
    s:add_syllable { note = "n" .. i, text = T.text(1.2) }
  end
  T.check(s:finish(), "custos width score valid")
  for _, w in ipairs { 18, 22, 28 } do
    local systems = assert(layout.score(s, { width = w, font = font, custos = true }))
    T.check(#systems >= 2, "custos width " .. w .. ": multiple lines")
    for i, sys in ipairs(systems) do
      T.check(sys.width <= w + 1e-5, ("custos width %d line %d: width %.2f <= %d"):format(w, i, sys.width, w))
      local c = by_role(sys, "custos")
      if i < #systems then
        T.equal(#c, 1, ("custos width %d line %d: has custos"):format(w, i))
        local _, cx2 = poly_bounds(c[1].points)
        T.check(cx2 <= w - d.sign_end + 1e-5, ("custos width %d line %d: custos inside margin"):format(w, i))
        -- custos (or its accidental) must clear the last note on the line
        local acc = by_role(sys, "custos-accidental")[1]
        local c_left = acc and (acc.x + font:box(acc.name).left) or c[1].x
        local notes = by_role(sys, "note")
        local last_n = notes[#notes]
        local n_right = last_n.center + (font:box("noteheadBlack").right - font:box("noteheadBlack").left) / 2
        T.check(c_left - n_right >= d.custos_gap - 1e-5, ("custos width %d line %d: clears last note"):format(w, i))
      else
        T.equal(#c, 0, ("custos width %d line %d: no custos on last line"):format(w, i))
      end
    end
  end
end

-- ---- 2. Melisma extenders ----

-- 2a. Basic rules: final syllable of 2+ note melisma vs hyphenated, single note, reciting note, disabled
do
  local s = model.new()
  s:add_note { id = "n1", text = "g'" }
  s:add_note { id = "n2", text = "a'" }
  s:add_syllable { note = "n1", last = "n2", text = T.text(1.0, { continues = true }) } -- hyphenated -> NO extender
  s:add_note { id = "n3", text = "b'" }
  s:add_note { id = "n4", text = "a'" }
  s:add_note { id = "n5", text = "g'" }
  s:add_syllable { note = "n3", last = "n5", text = T.text(1.0, { continues = false }) } -- final 3-note -> YES extender
  s:add_note { id = "n6", text = "a'" }
  s:add_syllable { note = "n6", last = "n6", text = T.text(1.0, { continues = false }) } -- single note -> NO extender
  s:add_note { id = "r1", text = "a'", role = "recite" }
  s:add_note { id = "r2", text = "a'", role = "recite" }
  s:add_syllable { note = "r1", last = "r2", text = T.text(1.0, { continues = false }) } -- reciting note -> NO extender
  T.check(s:finish(), "extender basic valid")

  local systems = assert(layout.score(s, { width = 60, font = font, hyphens = { T.text(0.4) } }))
  T.equal(#systems, 1, "extender basic: 1 system")
  local exts = by_role(systems[1], "extender")
  T.equal(#exts, 1, "extender basic: exactly 1 extender")
  local ext = exts[1]
  T.equal(ext.op, "rule", "extender is a rule")
  T.equal(ext.note, "n3", "extender note id")
  T.equal(ext.last, "n5", "extender last id")
  T.equal(ext.stanza, 1, "extender stanza")
  T.near(ext.y2 - ext.y1, d.extender_thickness, 1e-6, "extender thickness")
  -- starts at text_right + extender_pad, ends at right ink edge of n5
  local syl3
  for _, op in ipairs(by_role(systems[1], "syllable")) do
    if op.note == "n3" then syl3 = op end
  end
  local n5 = find_note(systems[1], "n5")
  local head_half = (font:box("noteheadBlack").right - font:box("noteheadBlack").left) / 2
  T.near(ext.y1, syl3.y, 1e-6, "extender sits on stanza baseline")
  T.near(ext.x1, syl3.x + syl3.text.width + d.extender_pad, 1e-6, "extender starts extender_pad after syllable")
  T.near(ext.x2, n5.center + head_half, 1e-6, "extender ends at right ink of last melisma note")

  -- suppressed when melisma_extender = false
  local sys_off = assert(layout.score(s, { width = 60, font = font, hyphens = { T.text(0.4) }, melisma_extender = false }))
  T.equal(#by_role(sys_off[1], "extender"), 0, "melisma_extender=false suppresses all extenders")
end

-- 2b. Omitted when available span < extender_min (wide syllable reaching past last note)
--     and omitted for whitespace-only / spacer syllables (width > 0 but blank plain text)
do
  local s = model.new()
  s:add_note { id = "n1", text = "g'" }
  s:add_note { id = "n2", text = "a'" }
  s:add_syllable { note = "n1", last = "n2", text = T.text(8.0) }
  s:add_note { id = "n3", text = "g'" }
  s:add_note { id = "n4", text = "a'" }
  s:add_note { id = "n5", text = "b'" }
  s:add_syllable { note = "n3", last = "n5", text = T.text(1.0, { plain = "   " }) }
  s:add_note { id = "n6", text = "g'" }
  s:add_note { id = "n7", text = "a'" }
  s:add_note { id = "n8", text = "b'" }
  s:add_syllable { note = "n6", last = "n8", text = T.text(1.0, { plain = "" }) }
  s:add_note { id = "n9", text = "g'" }
  s:add_note { id = "n10", text = "a'" }
  s:add_note { id = "n11", text = "b'" }
  s:add_syllable { note = "n9", last = "n11", text = T.text(1.0, { plain = "x" }) }
  T.check(s:finish(), "wide and blank syllable melisma valid")
  local systems = assert(layout.score(s, { width = 80, font = font }))
  local exts = by_role(systems[1], "extender")
  T.equal(#exts, 1, "only the non-blank syllable gets an extender")
  T.equal(exts[1].note, "n9", "non-blank syllable extender belongs to n9..n11")
end

-- 2c. Across a line break (including a single note on the continuation line!)
do
  local s = model.new()
  s:add_note { id = "n1", text = "g'" }
  s:add_note { id = "n2", text = "a'" }
  s:add_break {}
  s:add_note { id = "n3", text = "b'" } -- only 1 note on line 2!
  s:add_break {}
  s:add_note { id = "n4", text = "a'" }
  s:add_note { id = "n5", text = "g'" }
  s:add_syllable { note = "n1", last = "n5", text = T.text(1.0) }
  T.check(s:finish(), "multi-line melisma valid")

  local systems = assert(layout.score(s, { width = 30, font = font }))
  T.equal(#systems, 3, "multi-line melisma: 3 systems")
  local head_half = (font:box("noteheadBlack").right - font:box("noteheadBlack").left) / 2

  -- Line 1: from text_right + pad to right ink of n2
  local e1 = by_role(systems[1], "extender")
  T.equal(#e1, 1, "multi-line line 1: 1 extender")
  local syl1 = by_role(systems[1], "syllable")[1]
  local n2 = find_note(systems[1], "n2")
  T.near(e1[1].x1, syl1.x + syl1.text.width + d.extender_pad, 1e-6, "line 1 extender start")
  T.near(e1[1].x2, n2.center + head_half, 1e-6, "line 1 extender end")

  -- Line 2 (continuation, 1 note): from left ink of n3 to right ink of n3
  local e2 = by_role(systems[2], "extender")
  T.equal(#e2, 1, "multi-line line 2 (1 note): 1 extender")
  local n3 = find_note(systems[2], "n3")
  T.near(e2[1].x1, n3.center - head_half, 1e-6, "line 2 continuation extender starts at left ink of first melisma note")
  T.near(e2[1].x2, n3.center + head_half, 1e-6, "line 2 continuation extender ends at right ink of last melisma note")

  -- Line 3 (continuation, 2 notes): from left ink of n4 to right ink of n5
  local e3 = by_role(systems[3], "extender")
  T.equal(#e3, 1, "multi-line line 3 (2 notes): 1 extender")
  local n4, n5 = find_note(systems[3], "n4"), find_note(systems[3], "n5")
  T.near(e3[1].x1, n4.center - head_half, 1e-6, "line 3 continuation extender start")
  T.near(e3[1].x2, n5.center + head_half, 1e-6, "line 3 continuation extender end")
end

-- 2d. Bar text inside melisma splits extender cleanly without overlap
do
  local s = model.new()
  s:add_note { id = "n1", text = "g'" }
  s:add_note { id = "n2", text = "a'" }
  s:add_bar { id = "b1", type = "maior" }
  s:add_syllable { bar = "b1", text = T.text(1.5, { source = "ij." }) }
  s:add_note { id = "n3", text = "b'" }
  s:add_note { id = "n4", text = "a'" }
  s:add_syllable { note = "n1", last = "n4", text = T.text(1.0) }
  T.check(s:finish(), "bar text inside melisma valid")

  local systems = assert(layout.score(s, { width = 50, font = font }))
  local exts = by_role(systems[1], "extender")
  T.equal(#exts, 2, "bar text inside melisma splits extender into 2 segments")
  local bar_syl
  for _, op in ipairs(by_role(systems[1], "syllable")) do
    if op.bar == "b1" then bar_syl = op end
  end
  T.near(exts[1].x2, bar_syl.x - d.extender_pad, 1e-6, "first segment stops extender_pad before bar text")
  T.near(exts[2].x1, bar_syl.x + bar_syl.text.width + d.extender_pad, 1e-6, "second segment resumes extender_pad after bar text")
end

-- 2e. Next syllable overhang clamps extender cleanly
do
  local s = model.new()
  s:add_note { id = "n1", text = "g'" }
  s:add_note { id = "n2", text = "a'" }
  s:add_note { id = "n3", text = "b'" }
  s:add_syllable { note = "n1", last = "n3", text = T.text(0.8) }
  s:add_note { id = "n4", text = "a'" }
  -- very wide syllable centered near its right end so its left overhang reaches back under n3!
  s:add_syllable { note = "n4", text = T.text(8.0, { center = 7.0 }) }
  T.check(s:finish(), "next syllable overhang valid")

  local systems = assert(layout.score(s, { width = 45, font = font }))
  local exts = by_role(systems[1], "extender")
  local syl4
  for _, op in ipairs(by_role(systems[1], "syllable")) do
    if op.note == "n4" then syl4 = op end
  end
  T.equal(#exts, 1, "clamped extender still drawn")
  T.check(exts[1].x2 <= syl4.x - d.extender_pad + 1e-6, "extender clamped before overhanging next syllable")
end

-- 2f. Multi-stanza independent extenders and quilisma / parenthesized right ink
do
  local s = model.new()
  s:add_note { id = "n1", text = "g'" }
  s:add_note { id = "n2", text = "a'", shape = "quilisma" }
  s:add_note { id = "n3", text = "b'", ["function"] = "additional" }
  s:add_syllable { note = "n1", last = "n2", stanza = 1, text = T.text(0.8) }
  s:add_syllable { note = "n3", last = "n3", stanza = 1, text = T.text(0.8) }
  s:add_syllable { note = "n1", last = "n1", stanza = 2, text = T.text(0.8) }
  s:add_syllable { note = "n2", last = "n3", stanza = 2, text = T.text(0.8) }
  T.check(s:finish(), "multi-stanza extenders valid")

  local systems = assert(layout.score(s, { width = 50, font = font, additional_notes = "parentheses" }))
  local exts = by_role(systems[1], "extender")
  T.equal(#exts, 2, "2 independent extenders (one per stanza)")
  T.equal(exts[1].stanza, 1, "first extender is stanza 1")
  T.equal(exts[2].stanza, 2, "second extender is stanza 2")
  T.check(exts[1].y1 > exts[2].y1, "stanza 1 extender sits above stanza 2 extender")
  -- stanza 1 ends at quilisma right ink edge
  local n2 = find_note(systems[1], "n2")
  local _, qx2 = poly_bounds(n2.points)
  T.near(exts[1].x2, qx2, 1e-6, "extender ends at quilisma right ink")
  -- stanza 2 ends at right parenthesis right ink edge
  local rp
  for _, op in ipairs(by_role(systems[1], "parenthesis")) do
    if op.note == "n3" and op.name == "noteheadParenthesisRight" then rp = op end
  end
  T.near(exts[2].x2, rp.x + font:box(rp.name).right, 1e-6, "extender ends at right parenthesis ink")
end

-- ---- 3. Alternative text with elisions (U+203F, U+2040, U+2040 U+203F) ----
do
  local function alt(syllables)
    local s = model.new()
    for i, item in ipairs(syllables) do
      s:add_note { id = "n" .. i, text = "g'" }
      local plain, cont = item:gsub("%-$", "")
      s:add_syllable { note = "n" .. i, text = T.text(1, { plain = plain, continues = cont > 0 }) }
    end
    T.check(s:finish(), "alt elision valid")
    return alternative.text(s, "", "Musical score")
  end
  T.equal(alt { "et\u{203F}in", "ter-", "ra" }, "Musical score: et in terra", "undertie becomes a word space")
  T.equal(alt { "et\u{2040}in", "ter-", "ra" }, "Musical score: et in terra", "overtie becomes a word space")
  T.equal(alt { "et\u{2040}\u{203F}in", "ter-", "ra" }, "Musical score: et in terra", "doubletie becomes a single word space")
  T.equal(alt { "et\u{203F}in-", "ter" }, "Musical score: et inter", "undertie with trailing hyphen")
  T.equal(alt { "et\u{2040}in-", "ter" }, "Musical score: et inter", "overtie with trailing hyphen")
  T.equal(alt { "et\u{2040}\u{203F}in-", "ter" }, "Musical score: et inter", "doubletie with trailing hyphen")
  T.equal(alt { "a\u{203F}e\u{2040}i\u{2040}\u{203F}o" }, "Musical score: a e i o", "mixed ties become spaces")
  T.equal(alt { "\u{203F}a", "b\u{2040}", "\u{2040}\u{203F}c" }, "Musical score: a b c", "leading and trailing ties trimmed cleanly")
end
