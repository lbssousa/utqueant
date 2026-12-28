-- utqueant/sha256.lua: the SHA-256 of a text, in hexadecimal digits.
-- Part of UtQueant. Copyright (C) 2026 Laercio de Sousa.
-- SPDX-License-Identifier: GPL-3.0-or-later

-- The library sha2 is part of LuaTeX and texlua. The ends of lines count as LF: a program
-- that changes only them, as Git can do, does not change a source or a score.
return function(text)
  return (sha2.digest256((text:gsub("\r\n", "\n"))):gsub(".", function(byte) return ("%02x"):format(byte:byte()) end))
end
