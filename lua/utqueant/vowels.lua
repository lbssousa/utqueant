-- utqueant/vowels.lua: find the vowel group of a syllable.
--
-- Part of uTqueanT, ported from the lbssousa/musixtex fork of MusiXTeX.
-- Copyright (C) 2026 Laercio de Sousa
-- The algorithm follows Gregorio's gregorio_find_vowel_group
-- (src/vowel/vowel.c, Copyright (C) 2015-2026 The Gregorio Project).
--
-- This program is free software: you can redistribute it and/or modify it
-- under the terms of the GNU General Public License as published by the
-- Free Software Foundation, either version 3 of the License, or (at your
-- option) any later version.
--


local M = {}

M.rules_file = "utqueant-vowels.dat"
M.default_language = "latin"

local languages -- name -> { vowels = set, prefix = list, suffix = list, secondary = list }
local aliases   -- name -> name

function M.chars(s)
  local t = {}
  for _, c in utf8.codes(s) do t[#t + 1] = utf8.char(c) end
  return t
end

local function new_language()
  return { vowels = {}, prefix = {}, suffix = {}, secondary = {} }
end

-- Parse a rules file in Gregorio's format.
function M.parse(text)
  local langs, als = {}, {}
  local current
  text = text:gsub("#[^\n]*", "")
  for statement in text:gmatch("([^;]*);") do
    statement = statement:gsub("^%s+", ""):gsub("%s+$", "")
    local alias, target = statement:match("^alias%s*%[(.-)%]%s*to%s*%[(.-)%]$")
    local lang = statement:match("^language%s*%[(.-)%]$")
    local keyword, rest = statement:match("^(%a+)%s+(.*)$")
    if alias then
      als[alias] = target
    elseif lang then
      langs[lang] = langs[lang] or new_language()
      current = langs[lang]
    elseif keyword and current then
      if keyword == "vowel" then
        for _, c in ipairs(M.chars((rest:gsub("%s", "")))) do current.vowels[c] = true end
      elseif current[keyword] then
        for word in rest:gmatch("%S+") do
          table.insert(current[keyword], M.chars(word))
        end
      end
    end
  end
  return langs, als
end

function M.load(path)
  local file = assert(io.open(path, "r"))
  languages, aliases = M.parse(file:read("*a"))
  file:close()
end

-- The rules of a language, or nil when it is unknown.
function M.rules(name)
  if not languages then
    local path = kpse and kpse.find_file(M.rules_file, "tex")
    if not path then error("the file " .. M.rules_file .. " was not found", 0) end
    M.load(path)
  end
  local seen = {}
  while aliases[name] and not seen[name] do
    seen[name] = true
    name = aliases[name]
  end
  return languages[name]
end

-- Does t[1..i] end with word?
local function ends_with(t, i, word)
  local n = #word
  if n > i then return false end
  for k = 1, n do
    if t[i - n + k] ~= word[k] then return false end
  end
  return true
end

-- Does t start with word at position i?
local function starts_with(t, i, word)
  for k = 1, #word do
    if t[i + k - 1] ~= word[k] then return false end
  end
  return true
end

local function longest_at(t, i, words)
  local best = 0
  for _, word in ipairs(words) do
    if #word > best and starts_with(t, i, word) then best = #word end
  end
  return best
end

-- Find the centre of a list of characters: returns start, end (1-based,
-- inclusive) or nil.
function M.find_center(t, rules)
  local vowels = rules.vowels
  local n = #t
  for i = 1, n do
    if vowels[t[i]] then
      local in_prefix = false
      if i < n and vowels[t[i + 1]] then
        for _, word in ipairs(rules.prefix) do
          if ends_with(t, i, word) then in_prefix = true break end
        end
      end
      if not in_prefix then
        local last = i
        while last < n and vowels[t[last + 1]] do last = last + 1 end
        last = last + longest_at(t, last + 1, rules.suffix)
        return i, last
      end
    end
  end
  for i = 1, n do
    local len = longest_at(t, i, rules.secondary)
    if len > 0 then return i, i + len - 1 end
  end
  return nil
end

return M
