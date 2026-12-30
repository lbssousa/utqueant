-- The writer of LaTeX code. Run by run.lua, which gives the helpers.
local T = ...
local gabc = require("utqueant.gabc")
local transcribe = require("utqueant.transcribe")
local convert = require("utqueant.convert")
local sha256 = require("utqueant.sha256")

T.equal(sha256("abc"), "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad", "SHA-256")
T.equal(sha256("a\r\nb\n"), sha256("a\nb\n"), "the ends of lines")
T.equal(convert.version, T.read(T.root .. "/tex/utqueant.sty"):match("\\ProvidesExplPackage{utqueant}{[^}]*}{([^}]*)}"),
  "the version of the preprocessor and of the package")

local function read(source, options) return transcribe.read(gabc.read(source, "t.gabc"), options) end
local function write(source, options)
  options = options or {}
  local result = read(source, options)
  return convert.write(result, {
    source = options.source or "t.gabc", sha256 = sha256(source),
    breaks = options.breaks or "respect", hollow_notes = options.hollow_notes, language = options.language,
  }), result
end

-- The whole file
do
  local source = "name: Glória;\n%%\n(cb4) Gló(gh/ixi)ri(iv)a.(h) *(:z) (g)\n<i>A</i>(h) (Z) (c4) B(,g)"
  local expected = [[
%% uTqueanT score, format 1, written by utqueant %s from t.gabc
%% To change the music, change the source and convert it again. If this file is
%% changed by hand, 'utqueant convert' overwrites it only with --force.
%% body-sha256: %s
%% options: breaks=respect
%% header name: Glória
\begin{utqueant}
  \utqsource[format=1, sha256=%s]{t.gabc}
  \utqstaff[id=s1, clef=treble, key=-1, origin=3:2]
  \utqvoice[id=v1, staff=s1, origin=3:2]
  \utqnote[id=n1, neume=g1, origin=3:11]{g'}
  \utqnote[id=n2, neume=g1, origin=3:12]{a'}
  \utqnote[id=n3, neume=g2, origin=3:16]{bes'}
  \utqsyllable[note=n1, last=n3, origin=3:7]{Gló-}
  \utqnote[id=n4, origin=3:21]{bes'}
  \utqsyllable[note=n4, origin=3:18]{ri-}
  \utqnote[id=n5, origin=3:27]{a'}
  \utqsyllable[note=n5, origin=3:24]{a.}
  \utqbar[id=b1, origin=3:32]{maior}
  \utqsyllable[bar=b1, origin=3:30]{*}
  \utqbreak[id=z1, origin=3:33]
  \utqnote[id=n6, neume=g3, origin=3:37]{g'}
  \utqnote[id=n7, origin=4:10]{a'}
  \utqsyllable[note=n7, origin=4:1]{\textit{A}}
  \utqbreak[id=z2, justify=false, origin=4:14]
  \utqkey[id=k1, origin=4:18]{0}
  \utqbar[id=b2, origin=4:24]{minima}
  \utqnote[id=n8, origin=4:25]{g'}
  \utqsyllable[note=n8, origin=4:22]{B}
\end{utqueant}
]]
  local code = write(source)
  local hash = code:match("body%-sha256: (%x+)\n")
  T.equal(code, expected:format(convert.version, hash, sha256(source)), "a whole file")
  T.equal(hash, sha256((code:gsub("%% body%-sha256: %x+\n", ""))), "the hash of the body")
  T.equal(write(source), code, "the same bytes")
  T.check(write("%%\n(c4) a(g/hwi)"):find("\n  \\utqnote[id=n2, shape=quilisma, neume=g2, origin=2:10]{a'}\n", 1, true), "a quilisma")
  local psalm = write("%%\n(c4) a(g[ocba:1{]hr[ocba:0}]) b(hr1)", { hollow_notes = "additional" })
  T.check(psalm:find("\n% options: breaks=respect, hollow-notes=additional\n", 1, true), "hollow-notes option in header")
  T.check(psalm:find("\n  \\utqnote[id=n1, accent-group=a1, origin=2:8]{g'}\n", 1, true), "accent-group on note")
  T.check(psalm:find("\n  \\utqnote[id=n2, function=additional, accent-group=a1, origin=2:18]{a'}\n", 1, true), "function=additional and accent-group on note")
  T.check(psalm:find("\n  \\utqnote[id=n3, function=accent, origin=2:33]{a'}\n", 1, true), "function=accent on note")
  local with = write(source, { language = "french", breaks = "auto" })
  T.check(with:find("\n% options: breaks=auto, language=french\n", 1, true) and with:find("\n\\begin{utqueant}[lyric-language=french]\n", 1, true)
    and not with:find("utqbreak"), "options")
  local with_hn = write(source, { language = "latin", breaks = "auto", hollow_notes = "additional" })
  T.check(with_hn:find("\n% options: breaks=auto, hollow-notes=additional, language=latin\n", 1, true), "all options in header")
  T.check(not write(source, { hollow_notes = "ignore" }):find("hollow-notes", 1, true), "default hollow-notes=ignore omitted from header")
  -- edited or not
  T.equal(convert.examine(code), "written", "a file of the preprocessor")
  T.equal(convert.examine((code:gsub("\n", "\r\n"))), "written", "with other ends of lines")
  for what, text in pairs {
    ["a note"] = code:gsub("bes'", "b'", 1), ["a line more"] = code .. "\n", ["the end"] = code:sub(1, -2), ["a comment"] = code:gsub("Glória", "Gloria"),
    ["the first line"] = code:gsub("t.gabc", "u.gabc", 1), ["the hash"] = code:gsub("(sha256: )%x%x%x", "%1000"), ["no hash"] = code:gsub("%% body%-sha256: %x+\n", ""),
    ["a line before the hash"] = code:gsub("%% body", "%% x\n%% body"),
  } do T.equal(convert.examine(text), "changed", what) end
  for _, text in ipairs { "", "x", "% uTqueanT", " " .. code, "\u{FEFF}" .. code } do T.equal(convert.examine(text), "other", "another file") end
end

-- Texts, as the argument of \utqsyllable
local function text(source, expected)
  for _, e in ipairs(read("name: x;\n%%\n(c4) " .. source).elements) do
    if e.kind == "syllable" then return T.equal(convert.text(e), expected, source) end
  end
  T.check(false, "no text in " .. source)
end
text([[$\$$$&$#$_$%$~$^${$}(g)]], [[\textbackslash{}\$\&\#\_\%\textasciitilde{}\textasciicircum{}\{\}]])
text([[$\bye$\input$^$^41(g)]], [[\textbackslash{}bye\textbackslash{}input\textasciicircum{}\textasciicircum{}41]])
text([[a"b'c`d(g)]], [[a\textquotedbl{}b\textquotesingle{}c\textasciigrave{}d]])
text([[a---b,,$<$<$>$>--(g)]], [[a-\kern0pt -\kern0pt -b,\kern0pt ,<\kern0pt <>\kern0pt >-\mbox{\kern0pt -}]])
text([[''``!`?`(g)]], [[\textquotesingle{}\kern0pt \textquotesingle{}\textasciigrave{}\kern0pt \textasciigrave{}!\kern0pt \textasciigrave{}?\kern0pt \textasciigrave{}]])
text([[-<i>-a</i>(g)]], [[-\textit{\kern0pt -a}]])
text("a{e}b(g)c(g)", "a[e]b-")
text("<i>a{<b>e</b>i}b</i>(g)", "\\textit{a}[\\textit{\\textbf{e}}\\textit{i]b}")
text("<i>{<b>a</b>}</i>(g)", "[\\textit{\\textbf{a}}]")
text("$[a$](g)", "\\mbox{[}a\\mbox{]}")
text([[<i>a$[b</i>(g)]], [[\textit{a\mbox{[}b}]])
text([[<sc>a</sc> <tt>b</tt>(g)]], [[\textsc{a} \texttt{b}]])
text([[a <sp>A/</sp>.(g)]], [[a \utqsign{antiphon}.]])
text([[V/. a(g)]], "℣. a")
text([[<sp>+</sp> ij.(:)]], "† ij.")
text([[a†b(g)]], [[a\mbox{†}b]])
text([[et~in(g)]], [[et~in]])
text([[et<sp>ut</sp>in(g)]], [[et\utqundertie{}in]])
text([[et<sp>ot</sp>in(g)]], [[et\utqovertie{}in]])
text([[et<sp>dt</sp>in(g)]], [[et\utqdoubletie{}in]])
text([[<i>et~in</i>(g)]], [[\textit{et~in}]])
text([[<i>et<sp>ot</sp>in</i>(g)]], [[\textit{et\utqovertie{}in}]])
text([[et{~}in(g)]], [[et[~]in]])
text([[et{<sp>dt</sp>}in(g)]], [[et[\utqdoubletie{}]in]])
text([[et<sp>~</sp>in(g)]], [[et\textasciitilde{}in]])
text([[et$~in(g)]], [[et\textasciitilde{}in]])
text([[et~<sp>~</sp>in(g)]], [[et~\textasciitilde{}in]])
text([[et~in(:)]], [[et in]])
text([[et<sp>ot</sp>in(:)]], [[et in]])
text([[et<sp>dt</sp>in(:)]], [[et in]])

-- The names of files: what \tl_to_str:n and utqueant.source make of them
local function printed(name) -- as TeX: spaces after one another are one, but not after a \
  local out, i = {}, 1
  while i <= #name do
    local char = name:sub(i, i)
    if char == "\\" then
      out[#out + 1] = name:sub(i + 1, i + 1)
      T.check(not out[#out]:find("%a"), "a command in the name " .. name)
      i = i + 1
    elseif not (char == " " and (i == 1 or name:sub(i - 1, i - 1) == " " and name:sub(i - 2, i - 2) ~= "\\" or i == #name)) then
      T.check(char:find("[%w%-%./_ \x80-\xff]"), "a character without escape in the name " .. name)
      out[#out + 1] = char
    end
    i = i + 1
  end
  return table.concat(out)
end
for _, name in ipairs { "a.gabc", "../b c/Ký rie.gabc", " a", "  a", "a  b", "a   b", "a    b ", "a  ", "\\bye.gabc", "a%b#c{d$e&f^^41~g}.gabc", "it's \"x\",[y]=.gabc" } do
  T.equal(printed(convert.file_name(name)), name, "the name of a file")
end
T.equal(convert.file_name("a\nb"), "a\\?b", "a line in the name of a file")

-- The code says the same as the elements. A small reader of the code, for what the
-- writer gives; the texts are compared as LaTeX code in the PDF tests.
local function parse(code)
  local elements = {}
  for kind, options, rest in code:gmatch("\n  \\utq(%a+)(%b[])([^\n]*)") do
    if kind ~= "source" then
      local e = { kind = kind }
      for name, value in options:sub(2, -2):gmatch("([%w-]+)=([^,]*)") do e[name] = value end
      e.argument = rest:match("^{(.*)}$") or rest
      elements[#elements + 1] = e
    end
  end
  return elements
end
local function compare(source, options)
  local code, result = write(source, options)
  local found = parse(code)
  if not T.equal(#found, #result.elements, "the number of commands") then return end
  for i, e in ipairs(result.elements) do
    local f = found[i]
    local function same(name, value)
      if (f[name] or "nil") ~= tostring(value) then T.check(false, ("%s of %s %d: %s"):format(name, e.kind, i, source)) end
    end
    same("kind", e.kind)
    for _, name in ipairs { "id", "clef", "staff", "note", "last", "bar", "function", "shape", "neume" } do same(name, e[name]) end
    same("accent-group", e.accent_group)
    same("origin", e.line .. ":" .. e.column)
    if e.kind == "staff" then same("key", e.key ~= 0 and e.key or nil) end
    if e.kind == "break" then same("justify", not e.justify and "false" or nil) end
    same("argument", e.pitch or e.type or e.kind == "key" and e.key or e.kind == "syllable" and convert.text(e) or "")
  end
  T.equal(convert.examine(code), "written", "the hash of " .. source)
end
compare(T.read(T.root .. "/examples/chant/populus-sion.gabc"))
compare(T.read(T.root .. "/examples/chant/populus-sion.gabc"), { breaks = "auto" })
compare("name: Psalm;\n%%\n(c4) Dó(g[ocba:1{])mi(hr)no(h[ocba:0}]) me(gr1)o:(h) <i>Ps.</i>(::) Et~in(g) a<sp>ut</sp>e(h) a<sp>ot</sp>e(i) a<sp>dt</sp>e(h) (::)", { hollow_notes = "additional" })

-- No TeX code of a source is in the code, whatever field it is in: every \ that is left
-- begins a command that the writer knows.
do
  local known = {}
  for name in ("begin end utqsource utqstaff utqvoice utqnote utqbar utqbreak utqkey utqsyllable utqsign "
    .. "utqundertie utqovertie utqdoubletie "
    .. "textbackslash textasciicircum textasciitilde textquotedbl textquotesingle textasciigrave textit textbf textsc texttt mbox kern"):gmatch("%a+") do known[name] = true end
  local fields = { "name", "book", "annotation", "mode", "def-m1", "user-field", "\\canary" }
  local lines = {}
  for i, field in ipairs(fields) do lines[i] = field .. ": \\canary{} ^^5ccanary\n\\canary;;" end
  local source = table.concat(lines, "\n") .. "\n% \\canary\n%%\n(c4) \\canary(g) $\\canary$^^5ccanary(,) <sp>\\canary</sp>(g) <v>\\canary</v>(g) <alt>\\canary</alt>(g) "
    .. "a[\\canary](g) <i>\\canary</i>(g) {\\canary}(g) \\canary() (g[cs:\\canary][alt:\\canary][nv:\\canary]) $%$\n\\canary(g)"
  local code = write(source, { source = "\\canary ^^5ccanary%\n\\canary.gabc" })
  local count = 0
  for line in code:gmatch("[^\n]+") do
    if line:sub(1, 1) ~= "%" then
      for name in line:gsub("\\\\", ""):gmatch("\\(%a+)") do
        count = count + 1
        T.check(known[name], "the command \\" .. name .. " in " .. line)
      end
      T.check(not line:find("^^", 1, true), "^^ in " .. line)
      T.check(not line:gsub("\\%%", ""):find("%", 1, true), "a comment in " .. line)
    end
  end
  T.check(count > 25, "commands in the code of the canary")
end
