-- utqueant/messages.lua: the messages about a source, for the command line and the package.
-- Part of uTqueanT. Copyright (C) 2026 Laercio de Sousa.
-- SPDX-License-Identifier: GPL-3.0-or-later

local M = {}

-- Names and texts from a source must not control the terminal, nor break the JSON
function M.printable(text)
  if not utf8.len(text) then text = text:gsub("[\x80-\xff]", "\u{FFFD}") end
  return (text:gsub("%c", "?"):gsub("\xC2[\x80-\x9F]", "?"))
end

-- The number of diagnostics of each severity
function M.counts(diagnostics)
  local counts = { error = 0, warning = 0, info = 0 }
  for _, d in ipairs(diagnostics) do counts[d.severity] = counts[d.severity] + 1 end
  return counts
end

-- "2 errors, 1 warning, 3 info"
function M.summary(counts)
  local function plural(n, name) return ("%d %s%s"):format(n, name, n == 1 and "" or "s") end
  return ("%s, %s, %d info"):format(plural(counts.error, "error"), plural(counts.warning, "warning"), counts.info)
end

function M.line(d) return M.printable(("%s:%d:%d: %s: %s"):format(d.file, d.line, d.column, d.severity, d.message)) end

-- The warnings in a few lines for the log of TeX: each message once, with all its places
-- as line:column. TeX divides lines of 79 characters, so those with places are shorter.
function M.grouped(diagnostics)
  local groups, lines = {}, {}
  for _, d in ipairs(diagnostics) do
    if d.severity == "warning" then
      local text = M.printable(d.message)
      if not groups[text] then
        groups[text] = {}
        groups[#groups + 1] = text
      end
      table.insert(groups[text], ("%d:%d"):format(d.line, d.column))
    end
  end
  for _, text in ipairs(groups) do
    lines[#lines + 1] = "  " .. text .. ", at"
    local line = "   "
    for i, place in ipairs(groups[text]) do
      if #line + #place > 74 then
        lines[#lines + 1] = line
        line = "   "
      end
      line = line .. " " .. place .. (groups[text][i + 1] and "," or "")
    end
    lines[#lines + 1] = line
  end
  return lines
end

return M
