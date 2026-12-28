-- The quilisma. Run by run.lua, which gives the helpers.
local T, font = ...
local model = require("utqueant.model")
local layout = require("utqueant.layout")
local slur = require("utqueant.slur")
local alternative = require("utqueant.alternative")

-- The model
do
  local score = model.new()
  score:add_note { id = "a", text = "bes'", shape = "quilisma", neume = "p", origin = "1:2" }
  score:add_note { id = "b", text = "g'", neume = "p" }
  score:add_syllable { note = "a", last = "b", text = T.text(1, { plain = "Do" }) }
  T.check(score:finish(), "a score with a quilisma")
  local events = score:describe().voices[1].events
  T.equal(events[1].shape, "quilisma", "the shape in the report")
  T.equal(events[2].shape, nil, "an ordinary note has no shape")
  T.equal(events[1].role .. events[1].neume .. events[1].steps[1] .. events[1].alter[1], "notep34-1", "the rest of the note")
  T.equal(alternative.text(score, "", "Musical score"), "Musical score: Do", "the alternative text")
  local ops = layout.score(score, { width = 60, font = font })[1].ops
  local notes = {}
  for _, op in ipairs(ops) do if op.role == "note" then notes[#notes + 1] = op end end
  T.equal(notes[1].op .. " " .. notes[1].shape .. " " .. notes[1].id .. " " .. notes[1].neume, "polygon quilisma a p", "the object of a quilisma")
  T.equal(notes[2].op .. " " .. tostring(notes[2].shape), "glyph nil", "the object of an ordinary note")
end

-- Random melodies: the zigzag has the distances of any other note, at every width
math.randomseed(54)
local seen = { lines = 0, slurs = 0, justified = 0 }
for trial = 1, 400 do
  local score, total, shapes, kinds = model.new(), math.random(3, 25), {}, {}
  local group, first = 0, 1
  for i = 1, total do
    local starts = i == 1 or math.random() < 0.25
    local groups = starts or math.random() < 0.3
    if groups then group = group + 1 end
    if starts and i > 1 then
      score:add_syllable { note = "n" .. first, last = "n" .. (i - 1), text = T.text(0.8) }
      first = i
    end
    shapes[i], kinds[i] = math.random() < 0.4, starts and "word" or groups and "group" or "neume"
    local letter, octave = ("cdefgab"):sub(math.random(7)):sub(1, 1), ({ "", "'", "'", "'", "''" })[math.random(5)]
    score:add_note { id = "n" .. i, text = letter .. (math.random() < 0.15 and "is" or "") .. octave, neume = "g" .. group, shape = shapes[i] and "quilisma" or nil }
  end
  score:add_syllable { note = "n" .. first, last = "n" .. total, text = T.text(0.8) }
  T.check(score:finish(), "random quilismas: " .. tostring(score.errors[1] and score.errors[1].message))
  local width = trial % 4 == 0 and 500 or 14 + math.random() * 50
  local systems, problem = layout.score(score, { width = width, font = font, ragged_last = trial % 2 == 0, melisma_slur = trial % 3 == 0 and "above" or "below" })
  local label = "quilisma, trial " .. trial
  T.check(systems or problem.message:find("staff spaces, but the line has"), label .. ": " .. tostring(problem and problem.message))
  local count = 0
  for _, system in ipairs(systems or {}) do
    seen.lines = seen.lines + 1
    local before, sign, last
    local boxes = {}
    for _, op in ipairs(system.ops) do
      if op.role == "accidental" then sign = op.x
      elseif op.role == "note" then
        count = count + 1
        local x1, x2, half = op.x, op.x + 1.18, 0.5
        if shapes[count] then
          x1, x2, half = math.huge, -math.huge, 0.42
          for i = 1, #op.points, 2 do x1, x2 = math.min(x1, op.points[i]), math.max(x2, op.points[i]) end
          T.near(x2 - x1, 1.75, 1e-9, label .. ": width")
        end
        T.near((x1 + x2) / 2, op.center, 1e-9, label .. ": centre")
        if before then
          local least = ({ word = 2.1, group = 1.5, neume = 0.35 })[kinds[count]]
          T.check((sign or x1) - before >= least - 1e-6, ("%s: %.2f spaces before note %d"):format(label, (sign or x1) - before, count))
        end
        boxes[#boxes + 1] = { x1 = x1, x2 = x2, y1 = op.y - half, y2 = op.y + half, q = shapes[count] }
        before, sign, last = x2, nil, x2
      end
    end
    T.check(system.width - last >= 1 - 1e-6, label .. ": room at the end of the line")
    if width < 500 and math.abs(system.width - width) < 1e-6 then seen.justified = seen.justified + 1 end
    for _, op in ipairs(system.ops) do
      if op.op == "curve" then
        for _, box in ipairs(boxes) do
          if box.q then
            local top, bottom = slur.extent(op, box.x1, box.x2)
            if top then
              seen.slurs = seen.slurs + 1
              T.check(op.below and top < box.y1 - 0.05 or not op.below and bottom > box.y2 + 0.05, label .. ": a slur touches a quilisma")
            end
          end
        end
      end
    end
  end
  T.equal(count, systems and total or 0, label .. ": notes")
end
for name, count in pairs(seen) do T.check(count > 100, ("random quilismas: only %d %s"):format(count, name)) end
