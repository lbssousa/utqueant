-- utqueant/render.lua: builds TeX nodes from the positioned objects.
-- Part of UtQueant. Copyright (C) 2026 Laercio de Sousa.
-- SPDX-License-Identifier: GPL-3.0-or-later

local smufl = require("utqueant.smufl")
local M = {}

local function kern(width)
  local n = node.new("kern", 1)
  n.kern = width
  return n
end

-- Every object goes in a box of zero width, moved to its place, so the
-- objects do not depend on each other and rounding errors do not add up.
local function place(content, x, y)
  local box = node.new("hlist")
  box.dir = "TLT"
  box.head = content
  box.width, box.height, box.depth = 0, 0, 0
  box.shift = -y
  local before, after = kern(x), kern(-x)
  before.next, box.prev = box, before
  box.next, after.prev = after, box
  return before, after
end

-- unit: staff space in sp; music_font: font id. Returns an hlist node.
function M.system(system, unit, music_font)
  local function sp(value) return math.floor(value * unit + 0.5) end
  local head, tail
  for _, op in ipairs(system.ops) do
    local content, x, y
    if op.op == "rule" then
      content = node.new("rule")
      content.width = sp(op.x2 - op.x1)
      content.height, content.depth = sp(op.y2 - op.y1), 0
      x, y = sp(op.x1), sp(op.y1)
    elseif op.op == "glyph" then
      content = node.new("glyph")
      content.font, content.char = music_font, smufl.codepoints[op.name]
      content.subtype = 256
      x, y = sp(op.x), sp(op.y)
    else
      content = node.copy_list(op.text.box)
      x, y = sp(op.x), sp(op.y)
    end
    local first, last = place(content, x, y)
    if tail then
      tail.next, first.prev = first, tail
    else
      head = first
    end
    tail = last
  end
  local box = node.new("hlist")
  box.dir = "TLT"
  box.head = head
  box.width = sp(system.width)
  box.height, box.depth = sp(system.top), sp(-system.bottom)
  return box
end

return M
