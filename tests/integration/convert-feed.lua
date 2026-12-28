-- For convert.tex: gives a GABC file to the engine by transcribe.feed. The texts are
-- typeset in another way than that of convert.lua, for a comparison.
local gabc, transcribe = require("utqueant.gabc"), require("utqueant.transcribe")
local latex = luatexbase.registernumber("catcodetable@latex")
local styles = { { "italic", "textit" }, { "bold", "textbf" }, { "smallcaps", "textsc" }, { "typewriter", "texttt" } }

-- the bridge keeps its score and the last text for itself: they are taken on their way
local score, text
local model, lyrics = require("utqueant.model"), require("utqueant.lyrics")
local new, finish = model.new, lyrics.finish
function model.new(...)
  score = new(...)
  return score
end
function lyrics.finish(...)
  text = finish(...)
  return text
end

local function code(...) tex.sprint(latex, ...) end
local function typeset(element)
  tex.runtoks(function()
    code("\\csname __utqueant_text:nn\\endcsname{text_begin(" .. tostring(element.note ~= nil) .. ")}{")
    local before, centre
    for _, run in ipairs(element.text) do
      if centre and not run.centre then code("]") end
      if run.centre and not centre then code("[") end
      centre = run.centre
      for _, style in ipairs(styles) do if run[style[1]] then code("\\" .. style[2] .. "{") end end
      if run.boxed then code("\\hbox{") end
      if run.sign then code("\\utqueantsign{" .. run.sign .. "}") end
      for _, c in utf8.codes(run.sign and "" or run.text) do
        if c == before and ("-,<>"):find(utf8.char(c), 1, true) then code("\\hbox{}") end -- no ligature
        if c == 34 or c == 39 or c == 96 then -- " ' `
          code("{\\addfontfeature{Ligatures=TeXOff}\\char" .. c .. " }")
        else
          tex.sprint(-2, utf8.char(c))
        end
        before = c
      end
      if run.boxed then code("}") end
      for _, style in ipairs(styles) do if run[style[1]] then code("}") end end
    end
    if centre then code("]") end
    code((element.continues and "-" or "") .. "}")
  end)
  return text
end

return function(name, breaks)
  local file = assert(io.open(name, "rb"))
  local result = transcribe.read(gabc.read(file:read("a"), name), { breaks = breaks })
  file:close()
  transcribe.feed(result.elements, score, typeset)
end
