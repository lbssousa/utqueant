-- From GABC to the elements of a score. Run by run.lua, which gives the helpers.
local T, font = ...
local gabc = require("utqueant.gabc")
local transcribe = require("utqueant.transcribe")
local model = require("utqueant.model")
local layout = require("utqueant.layout")
local pitch = require("utqueant.pitch")

local header = "name: x;\n%%\n"

-- A text in one line: «» around boxed characters, [] around the centre, / before an
-- italic run and ! before a bold one; ‿ for ~, \ut/\ot/\dt for <sp>ut/ot/dt</sp>
local elision_marks = { tie = "‿", undertie = "\\ut", overtie = "\\ot", doubletie = "\\dt" }
local function show_text(element)
  local out, centre = {}, false
  local runs = element.text
  for i, run in ipairs(runs) do
    local body = run.sign and "\\" .. run.sign or run.elision and (elision_marks[run.elision] or "‿"):rep(#run.text) or run.text
    local text = (run.italic and "/" or "") .. (run.bold and "!" or "") .. (run.smallcaps and "^" or "")
      .. (run.typewriter and "=" or "") .. body
    if run.boxed then text = "«" .. text .. "»" end
    if run.centre and not centre then text = "[" .. text end
    if run.centre and not (runs[i + 1] and runs[i + 1].centre) then text = text .. "]" end
    centre = run.centre
    out[i] = text
  end
  return table.concat(out) .. (element.continues and "-" or "")
end

-- Elements in one line. A syllable is "text", with its last note; a group is a name
-- after ":"; function is after "^", accent-group after "@"; the staff is shown only with a signature.
local function show(elements)
  local out = {}
  for _, e in ipairs(elements) do
    local text
    if e.kind == "note" then
      text = e.pitch .. (e.shape == "quilisma" and "~" or "") .. (e["function"] and "^" .. e["function"] or "")
        .. (e.accent_group and "@" .. e.accent_group or "") .. (e.neume and ":" .. e.neume or "")
    elseif e.kind == "bar" then text = "|" .. e.type
    elseif e.kind == "key" then text = "key=" .. e.key
    elseif e.kind == "break" then text = e.justify and "break" or "break-ragged"
    elseif e.kind == "syllable" then text = '"' .. show_text(e) .. '"' .. (e.last and "<" .. e.note .. "-" .. e.last or "") .. (e.bar and "|" or "")
    elseif e.kind == "staff" and e.key ~= 0 then text = "key=" .. e.key end
    out[#out + 1] = text
  end
  return table.concat(out, " ")
end

local function codes(result)
  local out = {}
  for i, d in ipairs(result.diagnostics) do out[i] = ("%s %d:%d"):format(d.code, d.line, d.column) end
  return table.concat(out, ", ")
end

local function read(source, options) return transcribe.read(gabc.read(source, "t.gabc"), options) end

local function check(source, expected, problems, options)
  local result = read(header .. source, options)
  T.equal(show(result.elements), expected, source)
  T.equal(codes(result), problems or "", source .. ": diagnostics")
  return result
end

local elision_texts = { tie = "\u{203F}", undertie = "\u{203F}", overtie = "\u{2040}", doubletie = "\u{2040}\u{203F}" }
-- What the engine sees in a text: see lyrics.lua
local function measured(element)
  local all, plain = {}, ""
  for _, run in ipairs(element.text) do
    all[#all + 1] = run.elision and (elision_texts[run.elision] or "\u{203F}"):rep(#run.text) or run.text
    plain = plain .. ((run.boxed or run.sign or run.elision) and "\1" or run.text)
  end
  local source = table.concat(all)
  local sign = plain:find("†", 1, true) and "†" or plain:find("*", 1, true) and "*" or nil
  local divided
  for before, after in plain:gsub("†", "*"):gmatch("(.?)%*+()") do
    local next_one = plain:gsub("†", "*"):sub(after, after)
    if before:find("%a") and next_one:find("%a") or before == "-" or next_one == "-" then divided = sign end
  end
  -- the writer adds a hyphen, and the engine takes it if there is anything before it
  local continues = element.note ~= nil and (plain .. (element.continues and "-" or "")):find(".%-$") ~= nil
  T.equal(continues, element.note and element.continues or false, source .. ": the final hyphen")
  T.check(not (element.note and plain:find("-$")), source .. ": a hyphen at the end of a syllable must be boxed")
  T.check(not (element.note and plain:find("[%[%]]")), source .. ": brackets in a syllable must be boxed")
  return T.text(0.5 + 0.8 * utf8.len(source), { source = source, plain = source, sign = sign, divided = divided, continues = continues or false })
end

-- The score of the model, engraved. Returns whether both accept it, and a message.
local function engrave(elements, width)
  local score = model.new()
  transcribe.feed(elements, score, measured)
  if not score:finish() then return false, "model: " .. score.errors[1].message end
  for _, warning in ipairs(score.warnings) do return false, "model: " .. warning.message end
  local systems, problem = layout.score(score, { width = width or 60, font = font, hyphens = { T.text(0.5) } })
  if not systems then return false, "layout: " .. problem.message, problem end
  return true, systems, score
end

-- Pitches: the C clef gives c'' and the F clef f', on any line
for line = 1, 4 do
  local at_c, at_f = ("dfhj"):sub(line, line), ("dfhj"):sub(line, line)
  check(("(c%d) a(%s)"):format(line, at_c), "c'' \"a\"")
  check(("(f%d) a(%s)"):format(line, at_f), "f' \"a\"")
end
check("(c4) a(a) b(b) c(c) a(m)", [[a "a" b "b" c' "c" f'' "a"]])
check("(f1) a(a) a(m)", [[c' "a" a'' "a"]])
check("(f3) a(a)", [[f "a"]])
check("a(h) b(g)", [[c'' "a" b' "b"]], "no-clef 3:3")
check("(c4) a(h) (c3) b(h) (f3) c(h)", [[a' "a" c'' "b" f' "c"]])
check("(c4@c2) a(h)", [[a' "a"]], "second-clef 3:4")
for step = 0, 60 do -- the names mean the same for the engine
  local clef, letter = step % 2 == 0 and "c4" or "f3", ("abcdefghijklmnp"):sub(step % 15 + 1, step % 15 + 1)
  local result = read(header .. ("(%s) a(%sx%s) a(%s)"):format(clef, letter, letter, letter))
  local first, second = pitch.parse(result.elements[3].pitch).pitches[1], pitch.parse(result.elements[5].pitch).pitches[1]
  T.check(first.step == second.step and first.alter == -1 and second.alter == 0, "the name of a flat: " .. letter)
end

-- Accidentals: until the end of the word, the next bar or a natural
check("(c4) a(ixi)b(i)c(ih) d(i)", [[bes' "a-" bes' "b-" bes' a' "c"<n3-n4 b' "d"]])
check("(c4) a(ixi)b(,i)", [[bes' "a-" |minima b' "b"]])
check("(c4) a(ixi/iyi/i)", [[bes':g1 b':g2 b':g3 "a"<n1-n3]])
check("(c4) a(i#i) a(ixi!iyi!i#i)", [[bis' "a" bes' b' bis' "a"<n2-n4]])
check("(c4) a(ixib) a(bxbi)", [[bes' b "a"<n1-n2 bes b' "a"<n3-n4]])
check("(c4) a(ixh)b(h) a(i)", [[a' "a-" a' "b" b' "a"]], "accidental-unused 3:8")
check("(c4) a(ixiyi)", [[b' "a"]], "accidental-unused 3:8")
check("(c4) a(iXi)(i) b(ix?i)", [[bes':g1 bes':g2 "a"<n1-n2 bes' "b"]], "parentheses-ignored 3:18")
check("(c4) a(iyi) (cb4) b(ixi) c(iyiyixi)", [[b' "a" key=-1 bes' "b" bes' "c"]],
  "accidental-redundant 3:8, accidental-redundant 3:21, accidental-unused 3:28, accidental-redundant 3:30, accidental-unused 3:30")
check("(c4) a(ixiixi)", [[bes' bes' "a"<n1-n2]], "accidental-redundant 3:11")
check("(cb4) a(iyi)b(iyi)", [[key=-1 b' "a-" b' "b"]], "accidental-redundant 3:15")
check("(c4) a(ixiiyi)", [[bes' b' "a"<n1-n2]])
check("(cb4) a(i) b(iyi)c(i) d(i)", [[key=-1 bes' "a" b' "b-" b' "c" bes' "d"]])
check("(cb4) a(i) (c4) a(i) (fb3) a(k)", [[key=-1 bes' "a" key=0 b' "a" key=-1 bes' "a"]])
check("(c4) (cb4) a(i) (cb3) a(g)", [[key=-1 bes' "a" bes' "a"]], "clef-unused 3:2")

-- Groups: "/", "//" and a space divide; "!", "/!" and "/0" do not
check("(c4) a(gh/gh//gh gh)", [[g':g1 a':g1 g':g2 a':g2 g':g3 a':g3 g':g4 a':g4 "a"<n1-n8]])
check("(c4) a(gh!gh/!gh/0gh)", [[g' a' g' a' g' a' g' a' "a"<n1-n8]])
check("(c4) a(g/[2]h/[-1]g!/h)", [[g':g1 a':g2 g':g2 a':g3 "a"<n1-n4]], "layout-ignored 3:20")
check("(c4) a(gss) a(gsss) a(gvv) a(GVVV)", [[g' g' "a"<n1-n2 g' g' g' "a"<n3-n5 g' g' "a"<n6-n7 g' g' g' "a"<n8-n10]],
  "shape-ignored 3:8, shape-ignored 3:15, shape-simplified 3:23, shape-simplified 3:30")
check("(c4) a(g)(h) b(g)", [[g':g1 a':g2 "a"<n1-n2 g' "b"]])

-- Bars
check("(c4) a(g) (`) a(g) (^) a(g) (,) a(g) (;) a(g) (:) a(g) (:?) a(g) (::)",
  [[g' "a" |virgula g' "a" |minimis g' "a" |minima g' "a" |minor g' "a" |maior g' "a" |maior-dotted g' "a" |finalis]])
check("(c4) a(g) (;1) a(g) (,6)", [[g' "a" |dominican(1) g' "a" |dominican(6)]])
check("(c4) a(g) (,0?) (:')", [[g' "a" |minima |maior]], "bar-form-ignored 3:12, bar-form-ignored 3:12, note-sign-ignored 3:19")
check("(c4) a(g.) (,) (h/ig) (;) b(g)", [[g':g1 |minima a':g2 b':g3 g':g3 "a"<n1-n4 |minor g' "b"]], "note-sign-ignored 3:9")

-- Texts under bars, and signs that never are in the syllable of a note
check("(c4) a(g) *(,) b(g) <i>ij.</i>(:) c(g) <sp>+</sp>(;) V/. d(g)", [[g' "a" |minima "*"| g' "b" |maior "/ij."| g' "c" |minor "†"| g' "℣. d"]])
check("(c4) a(g) *() b(g)", [[g' "a" |invisible "*"| g' "b"]])
check("(c4) a(g) *() (:) b(g) (:) *() c(g)", [[g' "a" |maior "*"| g' "b" |maior "*"| g' "c"]])
check("(c4) a(g) *() Ps.(::)", [[g' "a" |invisible "*"| |finalis "Ps."|]])
check("(c4) * a(g) b *(h) c *(g) (:)", [[|invisible "*"| g' "a" a' "b" |invisible "*"| g' "c" |maior "*"|]])
check("(c4) $(*$) a(g) (:) †b(h;g) c*(g,)", [[|invisible "(*)"| g' "a" |maior "†"| a':g1 |minor g':g2 "b"<n2-n3 g' "c" |minima "*"|]])
check("(c4) a(g) *(h) b(g)", [[g' "a" |invisible "*"| a':g1 g' "b"]])
check("(c4) a(g) *(,) (h/i) b(g)", [[g' "a" |minima "*"| a':g1 b':g2 g' "b"]])
check("(c4) a(g) ij.(,) (h) b(g)", [[g':g1 |minima "ij."| a':g2 "a"<n1-n2 g' "b"]])
check("(c4) a(g)*(,)b(g)", [[g' "a" |minima "*"| g' "b"]], "sign-in-word 3:10")
check("(c4) a(g)*(,) b(g)", [[g' "a" |minima "*"| g' "b"]])
check("(c4) a(g)ij.(,)b(g)", [[g' "a-" |minima "ij."| g' "b"]])
check("(c4) a†b(g) a†(g)b(g) a * b(h) a†b(,) a-*(,)", [[g' "a«†»b" g' "a«†»-" g' "b" a' "a «*» b" |minima "a«†»b"| |minima "a-«*»"|]],
  "sign-in-text 3:6, sign-in-text 3:13, sign-in-text 3:23, sign-in-text 3:32, sign-in-text 3:39")
check("a(c4) b(g)", [[|invisible "a"| g' "b"]])
check("(c4) a(g) b()", [[g' "a" |invisible "b"|]])
check("(c4) Do()mi(g)ne()", [[g' "Domine"]])

-- Texts: special characters, styles, centres, hyphens
check("(c4) <sp>'ae</sp><sp>oe</sp><sp>'oe</sp><sp>\\</sp><sp>&</sp><sp>~</sp><sp>#</sp>(g)", "g' \"ǽœœ\u{301}\\&~#\"")
check("(c4) <sp>V/</sp>. a(g) R/. b(g) <sp>A/</sp>. c(g) A/. d(g) e <sp>A/</sp>.(g) V/ f(g)",
  [[g' "℣. a" g' "℟. b" g' "A/. c" g' "A/. d" g' "e \antiphon." g' "V/ f"]])
check("(c4) <sp>xy</sp>(g)", [[g' "xy"]], "unknown-special 3:6")
check("(c4) a~o(g) a<sp>ut</sp>o(g) <e>e</e>t(g)", [[g' "a‿o" g' "a\uto" g' "et"]], "elision-ignored 3:30")
check("(c4) a<sp>ot</sp>o(g) a<sp>dt</sp>o(g) a<sp>~</sp>o(g) a$~o(g)", [[g' "a\oto" g' "a\dto" g' "a~o" g' "a~o"]])
check("(c4) <i>a~o</i>(g) a{~}o(g) a~{o}(g) a~~o(g) a{<sp>ot</sp>}o(g) a{<sp>dt</sp>}o(g)",
  [[g' "/a/‿/o" g' "a[‿]o" g' "a‿[o]" g' "a‿‿o" g' "a[\ot]o" g' "a[\dt]o"]])
check("(c4) a~o(:) a<sp>ut</sp>o(:) a<sp>ot</sp>o(:) a<sp>dt</sp>o(:) ~(:) a(g) ~() b(h) a(g) ~Ps.(::) b(h)",
  [[|maior "a o"| |maior "a o"| |maior "a o"| |maior "a o"| |maior g' "a" a' "b" g' "a" |finalis "Ps."| a' "b"]],
  "elision-ignored 3:7, elision-ignored 3:14, elision-ignored 3:31, elision-ignored 3:48, elision-ignored 3:64, elision-ignored 3:74, elision-ignored 3:88")
check("(c4) <i>a(g)b</i>c(h) <b>d</b><sc>e</sc><tt>f</tt>(g)", [[g' "/a-" a' "/bc" g' "!d^e=f"]])
check("(c4) <ul>a</ul><c>b</c>(g)", [[g' "ab"]], "style-ignored 3:6, style-ignored 3:16")
check("(c4) a{b}c(g) {<i>a</i>b}(g) a{}(g) <sp>V/</sp>{.}(g) {<sp>A/</sp>}(g) i{j}(,)", [=[g' "a[b]c" g' "[/ab]" g' "a" g' "℣[.]" g' "\antiphon" |minima "ij"|]=],
  "centre-ignored 3:32, centre-ignored 3:55, centre-ignored 3:73")
check("(c4) {a}()b{c}(g)", "g' \"ab[c]\"", "centre-ignored 3:6")
check("(c4) ex-(g) a-(g)b(g) $[a$](g) a$-(g)b(g) -(g)", [[g' "ex«-»" g' "a-" g' "b" g' "«[»a«]»" g' "a«-»-" g' "b" g' "«-»"]])
check("(c4) a(g)-(h)b(g)", [[g':g1 a':g2 "a-"<n1-n2 g' "b"]])
check("(c4) a  $ b (g) c\nd(g)", [[g' "a b" g' "c d"]])
check("(c4) $\\bye{}\\a#&$%(g)\n(h)", [[g':g1 a':g2 "\bye\a#&%"<n1-n2]], "centre-ignored 3:12")
check("(c4) <v>\\bye</v>a<alt>b</alt>[c<sp>zz</sp>](g) d[/](g) <clear>e<pr>(g)", [[g' "a" g' "d" g' "e"]],
  "tex-ignored 3:6, above-ignored 3:18, translation-ignored 3:30, translation-ignored 3:49, layout-ignored 3:56, layout-ignored 3:64")

-- Line breaks
check("(c4z) a(gz) b(g) (:Z) c(gzh) (::Z)", [[g' "a" break g' "b" |maior break-ragged g':g1 break a':g2 "c"<n3-n4 |finalis]],
  "break-ignored 3:4, break-ignored 3:33")
check("(c4) a(gz) b(gz-)c(g+h)", [[g' "a" g' "b-" a' "c"]], "custos-ignored 3:15, custos-ignored 3:20", { breaks = "auto" })
do
  local result = read(header .. "(c4) a(g+hz0i[nocustos])")
  T.equal(codes(result), "custos-ignored 3:8, custos-ignored 3:11, custos-ignored 3:14", "custos-ignored codes")
  for _, d in ipairs(result.diagnostics) do
    T.check(d.message:find("custos=true", 1, true), "custos-ignored mentions custos=true: " .. d.message)
  end
  local bad, message = read(header .. "(c4) a(g)", { breaks = "never" })
  T.check(not bad and message:find("not 'never'", 1, true), "a wrong value of breaks")
  bad, message = read(header .. "(c4) a(g)", { hollow_notes = "never" })
  T.check(not bad and message:find("not 'never'", 1, true), "a wrong value of hollow_notes")
end

check("(c4) a(z)", [[|invisible "a"|]], "clef-unused 3:2, break-ignored 3:8")
check("(c4) (ixz)", "", "no-music 3:2, accidental-unused 3:7")

-- what comes after a break and before the next note is on the line before the break
-- but a versicle sign or the like alone goes to the next note, and so to the new line
for source, expected in pairs {
  ["a(g::Z) <sp>V/</sp>.() b(h)"] = [[g' "a" |finalis break-ragged a' "℣. b"]],
  ["a(gz) V/.() b(h)"] = [[g' "a" break a' "℣. b"]], ["a(gz) R/.(z) b(h)"] = [[g' "a" break break a' "℟. b"]],
  ["a(gz) A/.() b(h)"] = [[g' "a" break a' "A/. b"]], ["a(gz) <sp>A/</sp>.() b(h)"] = [[g' "a" break a' "A/. b"]],
  ["a(gz) <sp>A/</sp>() b(h)"] = [[g' "a" break a' "\antiphon b"]], ["a(gz) <sp>R/</sp>() b(h)"] = [[g' "a" break a' "℟ b"]],
  -- a next syllable without text, with a centre, a style, a hyphen, or a sign of its own
  ["a(gz) V/.() (h) (i)"] = [[g' "a" break a':g1 b':g2 "℣."<n2-n3]],
  ["a(gz) V/.() b{c}d(h)"] = [[g' "a" break a' "℣. b[c]d"]],
  ["a(gz) <i>V/.</i>() <b>b</b>c(h)"] = [[g' "a" break a' "/℣. !bc"]],
  ["a(gz) V/.() Ky(h)ri(h)"] = [[g' "a" break a' "℣. Ky-" a' "ri"]], ["a(gz)V/.()b(h)"] = [[g' "a-" break a' "℣.b"]],
  ["a(gz) V/.() A/. b(h)"] = [[g' "a" break a' "℣. \antiphon. b"]], ["a(gz) V/.() R/. b(h)"] = [[g' "a" break a' "℣. ℟. b"]],
  ["a(gz) A/.() A/.() b(h)"] = [[g' "a" break a' "A/. \antiphon. b"]],
  ["a(gz) <sp>V/</sp>. <sp>R/</sp>.() b(h)"] = [[g' "a" break a' "℣. ℟. b"]],
  -- without a new line, or before the break, it stays under a bar
  ["a(gz) V/.() (::)"] = [[g' "a" |finalis "℣."|]], ["a(g) V/.() b(h)"] = [[g' "a" |invisible "℣."| a' "b"]],
  ["a(g) V/.(z) b(h)"] = [[g' "a" break |invisible "℣."| a' "b"]], ["a(g) V/.(::z) b(h)"] = [[g' "a" |finalis "℣."| break a' "b"]],
} do
  T.equal(show(read(header .. "(c4) " .. source).elements), expected, source)
end
check("(c4) a(gz) V/.() (:) b(h)", [[g' "a" break |maior a' "℣. b"]], "bar-before-break 3:19")
check("(c4) a(gz) V/.(:) b(h)", [[g' "a" break |maior a' "℣. b"]], "bar-before-break 3:16")
check("(c4) a(gz) (:) V/.() b(h)", [[g' "a" break |maior a' "℣. b"]], "bar-before-break 3:13")
check("(c4) a(gz) {V/}.() b(h)", [[g' "a" break a' "℣. b"]], "centre-ignored 3:12")
check("(c4) a(gz) V/.() * b(h)", [[g' "a" break |invisible "*"| a' "℣. b"]], "text-before-break 3:18")
check("(c4) a(gz) V/.() ij.() b(h)", [[g' "a" break |invisible "ij."| a' "℣. b"]], "text-before-break 3:18")
check("(c4) a(gz) <sp>V/</sp>. 1.() b(h)", [[g' "a" break |invisible "℣. 1."| a' "b"]], "text-before-break 3:12")
check("(c4) a(gz) V/() b(h)", [[g' "a" break |invisible "V/"| a' "b"]], "text-before-break 3:12")
check("(c4) a(gz) V/.() b(h)", [[g' "a" |invisible "℣."| a' "b"]], "", { breaks = "auto" })
-- the same without a space after the break, where the sign is in the word before it
for source, expected in pairs {
  ["a(g::Z)<sp>V/</sp>.() Ve(h)"] = { [[g' "a" |finalis break-ragged a' "℣. Ve"]] },
  ["a(gz)(::)V/.() b(h)"] = { [[g' "a" break |finalis a' "℣. b"]], "bar-before-break 3:12" },
  ["a(gz)V/.()A/.() b(h)"] = { [[g' "a" break |invisible "℣.A/."| a' "b"]], "text-before-break 3:11" }, -- letters, not a sign
  ["a(gz)<sp>V/</sp>.()<sp>A/</sp>.() b(h)"] = { [[g' "a" break a' "℣.\antiphon. b"]] },
  ["a(gz)b() c(h)"] = { [[g' "a" break |invisible "b"| a' "c"]], "text-before-break 3:11" },
  ["a(gz)b()d() c(h)"] = { [[g' "a" break |invisible "bd"| a' "c"]], "text-before-break 3:11" },
  ["a(g)b()(z)d() c(h)"] = { [[g' "ab" break |invisible "d"| a' "c"]], "text-before-break 3:16" },
  ["a(g)b(z) c(h)"] = { [[g' "ab" break a' "c"]] }, ["a(g)b()(:z) c(h)"] = { [[g' "ab" |maior break a' "c"]] },
  ["a(gz)b()c(h) d(h)"] = { [[g' "a-" break a' "bc" a' "d"]] }, ["a(gzh)b() c(h)"] = { [[g':g1 break a':g2 "ab"<n1-n2 a' "c"]] },
  ["a(gz)b()"] = { [[g' "ab"]], "break-ignored 3:9" }, -- no line begins there
} do
  check("(c4) " .. source, expected[1], expected[2])
end
check("(c4) a(gz)b() c(h)", [[g' "ab" a' "c"]], "", { breaks = "auto" })
-- a bar separates too (A53)
for source, expected in pairs {
  ["a(g::)<sp>V/</sp>.() Ve(h)"] = [[g' "a" |finalis "℣."| a' "Ve"]],
  ["a(g)(,)b() c(h)"] = [[g' "a" |minima "b"| a' "c"]], ["a(g`)b()"] = [[g' "a" |virgula "b"|]],
  ["a(g:)b()d() c(h)"] = [[g' "a" |maior "bd"| a' "c"]],
  ["a(g:)b()c(h) d(h)"] = [[g' "a-" |maior a' "bc" a' "d"]], -- a later note in the word
  ["a(g:h)b() c(h)"] = [[g':g1 |maior a':g2 "ab"<n1-n2 a' "c"]], ["a(g)b()(:) c(h)"] = [[g' "ab" |maior a' "c"]], -- the bar is not before the letters
  ["a(g:) b() c(h)"] = [[g' "a" |maior "b"| a' "c"]],
  ["a(g)ij.(:)b() c(h)"] = [[g' "a" |maior "ij."| |invisible "b"| a' "c"]], -- the bar has a text of its own
  ["a(g:)*() c(h)"] = [[g' "a" |maior "*"| a' "c"]],
  ["a(g:)b()(;) c(h)"] = [[g' "a" |maior "b"| |minor a' "c"]],
} do
  check("(c4) " .. source, expected)
  check("(c4) " .. source, expected, "", { breaks = "auto" })
end
check("(c4) a(g:z)V/.() Ve(h)", [[g' "a" |maior break a' "℣. Ve"]]) -- A51 after a line break
check("(c4) a(g:z)V/.() Ve(h)", [[g' "a" |maior "℣."| a' "Ve"]], "", { breaks = "auto" })
check("(c4) a(g:z)b() c(h)", [[g' "a" |maior "b"| break a' "c"]], "text-before-break 3:12")
do -- nothing in a text but its runs
  for _, e in ipairs(read(header .. "(c4) a(gz) V/.() b(h) V/.(:) c(h) *(:)").elements) do
    for k in pairs(e.text or {}) do T.check(type(k) == "number", "a text has the field " .. tostring(k)) end
  end
end
do -- the sign has its own place, and the syllable that of its letters
  local result = read(header .. "(c4) a(gz) V/.() b(h) c(hz)\nV/.() (h)")
  local e = result.elements[7]
  local sign = e.text[1]
  T.equal(("%s %d:%d %s %d:%d %s"):format(sign.text, sign.line, sign.column, e.text[2].text, e.line, e.column, tostring(e.text[2].line)),
    "℣.  3:12 b 3:18 nil", "the places of a sign and its syllable")
  e = result.elements[#result.elements]
  T.equal(show_text(e) .. " " .. e.line .. ":" .. e.column, "℣. 4:1", "a sign for a note without text")
end
do -- with the engine: on the second line, and nothing under a bar
  local good, systems = engrave(read(header .. "(c4) a(g::Z) <sp>V/</sp>.() b(h) c(h)").elements)
  if T.check(good, "a versicle sign after a line break") then
    local texts = {}
    for i, system in ipairs(systems) do
      for _, op in ipairs(system.ops) do
        if op.role == "syllable" then texts[#texts + 1] = i .. ":" .. op.text.source .. (op.bar and "|" or "") end
      end
    end
    T.equal(table.concat(texts, " "), "1:a 2:℣. b 2:c", "a versicle sign on the new line")
  end
end
check("(c4) a(gz) *() (::) b(h)", [[g' "a" break |finalis "*"| a' "b"]], "text-before-break 3:12")
check("(c4) a(gz) *() b(h)", [[g' "a" break |invisible "*"| a' "b"]], "text-before-break 3:12")
check("(c4) a(gz) * b(h)", [[g' "a" break |invisible "*"| a' "b"]], "text-before-break 3:12")
check("(c4) a(g::Z) <sp>V/</sp>. b(h)", [[g' "a" |finalis break-ragged a' "℣. b"]]) -- the sign on the new line
check("(c4) a(g) ij.(z:) b(h)", [[g' "a" break |maior "ij."| a' "b"]], "text-before-break 3:11")
check("(c4) a(g) ij.(z:) b(h)", [[g' "a" |maior "ij."| a' "b"]], "", { breaks = "auto" })
check("(c4) a(gz) (:) b(h)", [[g' "a" break |maior a' "b"]], "bar-before-break 3:13")
check("(c4) a(g) *(:z) b(h)", [[g' "a" |maior "*"| break a' "b"]])
check("(c4) a(gz) b(h) *(:)", [[g' "a" break a' "b" |maior "*"|]])
check("(c4) a(gz) *(:)", [[g' "a" |maior "*"|]], "break-ignored 3:9")
check("(c4z) *(:) a(g)", [[|maior "*"| g' "a"]], "break-ignored 3:4")
do -- the engine leaves no other place for it, whatever the bar
  for _, source in ipairs { "(c4) a(gz) *() (::) b(h)", "(c4) a(gz) *() b(h)", "(c4) a(g::z) *() b(h)" } do
    local good, systems = engrave(read(header .. source).elements)
    if T.check(good, source) then
      local place
      for i, system in ipairs(systems) do
        for _, op in ipairs(system.ops) do if op.role == "syllable" and op.bar then place = i end end
      end
      T.equal(#systems .. " " .. tostring(place), "2 1", source .. ": the line of the text")
    end
  end
end

-- Standalone "Ps." without notes always moves to the next note's syllable (A57)
for source, expected in pairs {
  ["a(g) <i>Ps.</i>(::) Qui(ehg)"] = [[g' "a" |finalis e' a' g' "/Ps. Qui"<n2-n4]],
  ["a(g) <b>Ps.</b>(::) Qui(h)"] = [[g' "a" |finalis a' "!Ps. Qui"]],
  ["a(g) <sc>Ps.</sc>(::) Qui(h)"] = [[g' "a" |finalis a' "^Ps. Qui"]],
  ["a(g) <tt>Ps.</tt>(::) Qui(h)"] = [[g' "a" |finalis a' "=Ps. Qui"]],
  ["a(g) (::) <i>Ps.</i>() Qui(h)"] = [[g' "a" |finalis a' "/Ps. Qui"]],
  ["a(g::Z) <i>Ps.</i>() Qui(h)"] = [[g' "a" |finalis break-ragged a' "/Ps. Qui"]],
  ["a(g) <i>Ps.</i>(::Z) Qui(h)"] = [[g' "a" |finalis break-ragged a' "/Ps. Qui"]],
  ["a(g) <i>Ps.</i>(z) Qui(h)"] = [[g' "a" break a' "/Ps. Qui"]],
  ["a(g) <i>Ps.</i>(::) (h) (i)"] = [[g' "a" |finalis a':g1 b':g2 "/Ps."<n2-n3]],
  ["a(g) <i>Ps.</i>(::) (h)"] = [[g' "a" |finalis a' "/Ps."]],
  ["a(g::Z) <sp>V/</sp>.() <i>Ps.</i>() Qui(h)"] = [[g' "a" |finalis break-ragged a' "℣. /Ps. Qui"]],
  ["a(g::Z) <i>Ps.</i>() <sp>V/</sp>.() Qui(h)"] = [[g' "a" |finalis break-ragged a' "/Ps. ℣. Qui"]],
  ["a(g) <i>Ps.</i>(::) A/. Qui(h)"] = [[g' "a" |finalis a' "/Ps. \antiphon. Qui"]],
  ["a(g) *() <i>Ps.</i>(::) Qui(h)"] = [[g' "a" |finalis "*"| a' "/Ps. Qui"]],
  -- no following note: stays under the bar
  ["a(g) <i>Ps.</i>(::)"] = [[g' "a" |finalis "/Ps."|]],
  -- non-standalone texts stay under the bar
  ["a(g) Ps. 79.(::) Qui(h)"] = [[g' "a" |finalis "Ps. 79."| a' "Qui"]],
  ["a(g) Ps(::) Qui(h)"] = [[g' "a" |finalis "Ps"| a' "Qui"]],
  ["a(g) ps.(::) Qui(h)"] = [[g' "a" |finalis "ps."| a' "Qui"]],
  ["a(g) <i>Ps.</i> *(::) Qui(h)"] = [[g' "a" |finalis "/Ps. *"| a' "Qui"]],
} do
  check("(c4) " .. source, expected)
end
check("(c4) a(g) <i>Ps.</i>(::) Qui(h)", [[g' "a" |finalis a' "/Ps. Qui"]], "", { breaks = "auto" })
check("(c4) a(g::Z) <i>Ps.</i>() Qui(h)", [[g' "a" |finalis a' "/Ps. Qui"]], "", { breaks = "auto" })
check("(c4) a(g::Z) <i>Ps.</i>(::) Qui(h)", [[g' "a" |finalis break-ragged |finalis a' "/Ps. Qui"]], "bar-before-break 3:25")
check("(c4) a(g) {Ps.}(::) Qui(h)", [[g' "a" |finalis a' "Ps. Qui"]], "centre-ignored 3:11")
do -- Ps. preserves its origin, and leaves no stray fields on bar texts
  local result = read(header .. "(c4) a(g)\n<i>Ps.</i>(::) Qui(h) (::)\n<i>Ps.</i>(::) (h) Ps.(::)")
  local q = result.elements[7]
  T.equal(("%s %d:%d %s %d:%d %s"):format(q.text[1].text, q.text[1].line, q.text[1].column, q.text[2].text, q.line, q.column, tostring(q.text[2].line)),
    "Ps.  4:1 Qui 4:16 nil", "origin of moved Ps. before syllable")
  local solo = result.elements[11]
  T.equal(show_text(solo) .. " " .. solo.line .. ":" .. solo.column, "/Ps. 5:1", "origin of moved Ps. for note without text")
  for _, e in ipairs(result.elements) do
    for k in pairs(e.text or {}) do T.check(type(k) == "number", "no stray field on text: " .. tostring(k)) end
  end
  local good, systems = engrave(read(header .. "(c4) a(g::Z) <i>Ps.</i>() Qui(h) re(i)").elements)
  if T.check(good, "Ps. after line break engraved") then
    local texts = {}
    for i, system in ipairs(systems) do
      for _, op in ipairs(system.ops) do
        if op.role == "syllable" then texts[#texts + 1] = i .. ":" .. op.text.source .. (op.bar and "|" or "") end
      end
    end
    T.equal(table.concat(texts, " "), "1:a 2:Ps. Qui 2:re", "Ps. on the new line")
  end
end

-- Notes with signs, and what the reader has reported
check("(c4) a(gw) b(gW) c(go) d(g=) e(-g) f(gr) g(g~) h(g_) i(g'0.) j(gr1)",
  [[g'~ "a" g'~ "b" g' "c" g' "d" g' "e" g' "f" g' "g" g' "h" g' "i" g'^accent "j"]],
  "shape-simplified 3:14, shape-ignored 3:20, shape-ignored 3:26, shape-ignored 3:32, shape-ignored 3:38, "
  .. "liquescence-ignored 3:44, note-sign-ignored 3:51, note-sign-ignored 3:57, note-sign-ignored 3:59")
-- r1 (accentus) on repeated notes and non-notes
check("(c4) a(gvvr1) b(gvvvr1) c(gssr1) d(gsssr1) e(ixr1i)",
  [[g'^accent g' "a"<n1-n2 g'^accent g' g' "b"<n3-n5 g'^accent g' "c"<n6-n7 g'^accent g' g' "d"<n8-n10 bes' "e"]],
  "shape-simplified 3:8, shape-simplified 3:17, shape-ignored 3:27, shape-ignored 3:36, note-sign-ignored 3:48")
-- [ocba:...] accented groups: valid spans and invalid spans
check("(c4) a(g[ocba:1{]h[ocba:0}]) b(g[ocba:1{]) c(h) d(i[ocba:0}])",
  [[g'@a1 a'@a1 "a"<n1-n2 g'@a2 "b" a'@a2 "c" b'@a2 "d"]])
check("(c4) a(g[ocba:1{]) (cb4) b(hz) c(i[ocba:0}])",
  [[g'@a1 "a" key=-1 a'@a1 "b" break bes'@a1 "c"]])
check("(c4) a(gss[ocba:1{][ocba:0}]) b(g[ocba:1{]hvv[ocba:0}])",
  [[g'@a1 g'@a1 "a"<n1-n2 g'@a2 a'@a2 a'@a2 "b"<n3-n5]],
  "shape-ignored 3:8, shape-simplified 3:43")
check("(c4) a(g[ocba:1;6mm]) b(g[ocba:1{][ocba:0}]) c(g[ocba:1{],h[ocba:0}]) d(g[ocba:1{]) *() e(h[ocba:0}])",
  [[g' "a" g' "b" g':g1 |minima a':g2 "c"<n3-n4 g' "d" |invisible "*"| a' "e"]],
  "attribute-ignored 3:9, attribute-ignored 3:26, attribute-ignored 3:49, attribute-ignored 3:74")
check("(c4) a(g) (,[ocba:1{]) b(h[ocba:0}]) c(g[ocba:1{]) (,[ocba:0}]) d(ix[ocba:1{]i[ocba:0}]) e(g[ocba:1{]ix[ocba:0}]i)",
  [[g' "a" |minima a' "b" g' "c" |minima bes' "d" g' bes' "e"<n5-n6]],
  "attribute-ignored 3:13, attribute-ignored 3:41, attribute-ignored 3:69, attribute-ignored 3:93")
check("(c4) a(g[ocba:1{]h[ocba:0}][ocba:1{]i[ocba:0}])",
  [[g'@a1 a'@a1 b' "a"<n1-n3]],
  "attribute-ignored 3:28")
check("(c4) a(g[ocba:1{]h)", [[g' a' "a"<n1-n2]], "not-closed 3:9, attribute-ignored 3:9")
-- r (punctum cavum) with hollow_notes=ignore vs additional
check("(c4) a(gr) b(grr1) c(gr1r) d(gr0) e(G0r) f(gwr) g(gvr) h(ixri)",
  [[g' "a" g'^accent "b" g'^accent "c" g' "d" g' "e" g'~ "f" g' "g" bes' "h"]],
  "shape-ignored 3:8, shape-ignored 3:14, shape-ignored 3:22, shape-ignored 3:30, shape-ignored 3:30, "
  .. "shape-simplified 3:37, shape-ignored 3:37, shape-ignored 3:44, shape-simplified 3:51, shape-ignored 3:51, shape-ignored 3:58")
check("(c4) a(gr) b(grr1) c(gr1r) d(gr0) e(G0r) f(gwr) g(gvr) h(ixri)",
  [[g'^additional "a" g'^accent "b" g'^accent "c" g' "d" g' "e" g'~ "f" g' "g" bes' "h"]],
  "shape-ignored 3:14, shape-ignored 3:22, shape-ignored 3:30, shape-ignored 3:30, "
  .. "shape-simplified 3:37, shape-ignored 3:37, shape-ignored 3:44, shape-simplified 3:51, shape-ignored 3:51, shape-ignored 3:58",
  { hollow_notes = "additional" })
check("(c4) a(g[ocba:1{]) b(hr[ocba:0}]) c(hr1)", [[g'@a1 "a" a'^additional@a1 "b" a'^accent "c"]], "", { hollow_notes = "additional" })
do
  local res = read(header .. "(c4) a(g[ocba:1{]) b(hr[ocba:0}]) c(hr1)", { hollow_notes = "additional" })
  local good, systems = engrave(res.elements)
  T.check(good and #systems == 1, "r1, [ocba], and r (additional) engrave cleanly")
end
-- a quilisma keeps the messages about its other signs
check("(c4) a(gh~w/hw'iw_0.) b(ixiw) c(gwr) d(-gw)", [[g':g1 a'~:g1 a'~:g2 b'~:g2 "a"<n1-n4 bes'~ "b" g'~ "c" g'~ "d"]],
  "liquescence-ignored 3:9, note-sign-ignored 3:15, note-sign-ignored 3:18, note-sign-ignored 3:20, shape-ignored 3:33, shape-ignored 3:40")
check("(c4) a(g[cs:x]h[ob:1{]i[ob:1}]) b([[g]]@[hi]) c({g}[alt:x]<nlba>h</nlba>)",
  [[g' a' b' "a"<n1-n3 g' a' b' "b"<n4-n6 g' a' "c"<n7-n8]],
  "attribute-ignored 3:9, attribute-ignored 3:16, brackets-ignored 3:35, layout-ignored 3:40, layout-ignored 3:49, above-ignored 3:52, layout-ignored 3:59")
do
  local result = check("(c4) a(g[nv:\\x][cs:\\y])", [[g' "a"]], "tex-ignored 3:9, tex-ignored 3:16")
  T.equal(result.diagnostics[1].severity, "warning", "the diagnostics of the reader are there too")
end

-- TeX code of the source is in no element and no header, and each piece has a diagnostic
do
  local result = read("name: x;\nannotation: \\canary;\ndef-m1: \\canary;\n%%\n(c4) <v>\\canary</v>a<alt><v>\\canary</v></alt>[<v>\\canary</v>](g[nv:\\canary][gv:\\canary][ev:\\canary][nm1][alt:\\canary])"
    .. " <v>\\canary</v>(,) b(h[cs:\\canary][cn:\\canary])")
  local function clean(value)
    if type(value) == "table" then
      for _, inner in pairs(value) do if not clean(inner) then return false end end
      return true
    end
    return not tostring(value):find("canary")
  end
  T.check(clean(result.elements), "no TeX code in the elements")
  T.check(clean(result.headers), "no TeX code in the headers")
  T.equal(show(result.elements), [[g' "a" |minima a' "b"]], "a source with TeX code")
  local reported = {}
  for _, d in ipairs(result.diagnostics) do reported[d.line] = true end
  T.check(reported[2] and reported[5], "TeX code in a header and in the music is reported: " .. codes(result))
end

-- signs on accidentals, and clefs with which nothing is read
check("(c4) a(ixri)", [[bes' "a"]], "shape-ignored 3:8")
check("(c4) a(-ixi@ixi)", [[bes' bes' "a"<n1-n2]], "shape-ignored 3:8, accidental-redundant 3:12, shape-simplified 3:12")
check("(c4) a(g) (::) (f3)", [[g' "a" |finalis]], "clef-unused 3:17")
check("(c4) (f3) a(g)", [[e' "a"]], "clef-unused 3:2")
check("(c4) a(g) (f3) (c4) a(g) (c4)", [[g' "a" g' "a"]], "clef-unused 3:12")
check("(c4) (::)", "|finalis", "clef-unused 3:2")
check("(c4) (c4) a(g)", [[g' "a"]])

-- a style that begins or ends inside a translation
check("(c4) <i>a[b</i>](f) c(g)", [[f' "/a" g' "c"]], "translation-ignored 3:10")
check("(c4) a[<i>b](g) c</i>(g) d(g)", [[g' "a" g' "/c" g' "d"]], "translation-ignored 3:7")
check("(c4) a[<i>b</i>](f) <i>c[<b>d</b>](g) e</i>(g)", [[f' "a" g' "/c" g' "/e"]], "translation-ignored 3:7, translation-ignored 3:25")

-- Headers are literal and have one line each
do
  local result = read("name: a\n\\input  x\t\1;;\nbook: \\textbf{B};\n%%\n(c4) a(g)")
  T.equal(#result.headers, 2, "headers of a title")
  T.equal(result.headers[1].value .. "|" .. result.headers[2].value, "a \\input x|\\textbf{B}", "literal headers in one line")
  T.equal(result.headers[2].line .. " " .. result.headers[2].name, "3 book", "the place of a header")
end

-- Headers without TeX; places; the same result each time
do
  local source = "name: x;\nannotation: \\bye;\nmode: 3;\n%%\n(c4) Glo(gh)ri(i)\na(h) *(;) (g)"
  local result = read(source)
  T.equal(#result.headers .. result.headers[2].value, "23", "the headers without TeX code")
  local places = {}
  for i, e in ipairs(result.elements) do
    T.equal(e.file, "t.gabc", "the file of an element")
    places[i] = ("%s %s %d:%d"):format(e.kind, e.id or e.note or e.bar, e.line, e.column)
  end
  T.equal(table.concat(places, ", "), "staff s1 5:2, voice v1 5:2, note n1 5:10, note n2 5:11, syllable n1 5:6, note n3 5:16, syllable n3 5:13, "
    .. "note n4 6:3, syllable n4 6:1, bar b1 6:8, syllable b1 6:6, note n5 6:12", "the places of the elements")
  T.equal(show(read(source).elements), show(result.elements), "the same elements")
  local score = model.new()
  transcribe.feed(result.elements, score, measured)
  T.equal(score.staves[1].origin .. " " .. score.voices[1].events[1].origin, "t.gabc:5:2 t.gabc:5:10", "the places in the model")
end

-- Every element of the reader is in the result or in a diagnostic: without it, or
-- without one of its fields, either the elements or the diagnostics are others, or there
-- is a diagnostic at its place. There are samples of every type, and each file of the test takes part.
do
  local function signature(elements)
    local out = {}
    for i, e in ipairs(elements) do
      out[i] = ("%s %s %s %s %s %s %s %s %s %s"):format(e.kind, e.id, e.pitch or e.type or e.key or e.justify, tostring(e.neume), tostring(e.shape),
        tostring(e["function"]), tostring(e.accent_group), tostring(e.note or e.bar), tostring(e.last), e.text and show_text(e))
    end
    return table.concat(out, "\n")
  end
  -- fields that say how something is written, or that others repeat
  local form = { type = true, file = true, line = true, column = true, source = true, position = true, marks = true, pitch = true, tag = true,
    text = true, content = true, value = true, range = true, tex = true, name = true, voice = true, lean = true }
  local neutral = { shape = "punctum", staff_line = 5, clef = "f", accidental = "natural", ragged = false, flat = false, space = "zero", bar = "invisible" }
  local divides = { small = true, medium = true, large = true }
  local seen = {}
  local function lost(score, options)
    local function result()
      local r = transcribe.read(score, options)
      return signature(r.elements) .. "\n" .. codes(r), r
    end
    local before, whole = result()
    local reported = {}
    for _, d in ipairs(whole.diagnostics) do reported[d.line .. ":" .. d.column] = true end
    local function covered(element, what)
      if result() == before and not reported[element.line .. ":" .. element.column] then return ("%s at %s"):format(what, gabc.where(element)) end
    end
    local function try(list, i)
      local element = list[i]
      local kind = element.type
      seen[kind] = true
      if kind == "close" or element.range == "close" then return end -- its beginning counts
      if kind ~= "space" then -- the group that it divides may end there anyway
        table.remove(list, i)
        local message = covered(element, kind)
        table.insert(list, i, element)
        if message then return message end
      end
      local fields = {}
      for field in pairs(element) do fields[#fields + 1] = field end
      for _, field in ipairs(fields) do
        local value = element[field]
        if not form[field] and value ~= neutral[field] and not (kind == "space" and (field ~= "no_break" or not divides[element.space])) and field ~= "soft" then
          element[field] = neutral[field]
          local message = covered(type(value) == "table" and value.line and value or element, kind .. "." .. field)
          element[field] = value
          if message then return message end
        end
      end
      for k = #(element.marks or {}), 1, -1 do
        local message = try(element.marks, k)
        if message then return message end
      end
    end
    for _, syllable in ipairs(score.syllables) do
      for _, list in ipairs { syllable.text, syllable.notes } do
        for i = #list, 1, -1 do
          local message = try(list, i)
          if message then return message end
        end
      end
    end
  end
  local sample = "name: x;\nnabc-lines: 1;\ndef-m1: \\x;\n%%\n(c4@f3) <i>Ký</i>{ri}<sp>'ae</sp><sp>-</sp>(-gv_0'1.|vi|h~) <b>e</b>[lo<sp>rd</sp>](ixi/[2]@[ghi]z+) *(;) "
    .. "<v>\\x</v>lé<clear>i(g[ob:1{]h[ob:1}]!/G0) <alt>a</alt><e>i</e>~o[/](g+hz0i[nocustos]) <c>a</c><ul>b</ul>s<pr:.5>(gr!hr6ih!r0) "
    .. "<eu>a(,0?_)e</eu><nlba>o</nlba>(cb3g<nlba>h</nlba>!i) <sc>a</sc><tt>b</tt>(ix?[cs:x]i~'i) (|vi) x(9g[[h]]{i}[alt:x]g[oh{]h[oh}][nm1][gv:x]) "
    .. "a(g[ll:1]@hz-Goo1iXi##i#iyi) (f3Z) a(gss/hsss//ivv hr0.) (c2) a(-ixr@iyi) <sp>zz</sp>(g[oslur:0;1mm,1mm][shape:stroke][oll:1]) "
    .. "a<sp>ut</sp>o(gr1/g[ocba:1{]hr[ocba:0}]) b<sp>ot</sp>c<sp>dt</sp>d(g) e<sp>ot</sp>f(::')"
  for _, hn in ipairs { "ignore", "additional" } do
    local message = lost(gabc.read(sample, "sample"), { hollow_notes = hn })
    T.check(not message, ("nothing is lost in silence (%s): %s"):format(hn, tostring(message)))
  end
  for _, kind in ipairs { "text", "open", "special", "verbatim", "above", "clear", "tie", "protrusion", "translation", "translation-end", "clef", "note",
    "accidental", "bar", "space", "line-break", "custos", "no-custos", "close", "attribute", "nabc", "empty", "unknown", "ictus", "mora", "episema", "sign" } do
    T.check(seen[kind], "the sample has no " .. kind)
  end
end

-- Real chant, whose melodies are in the public domain: the beginning of an introit and of
-- an alleluia (Graduale Romanum, 1908, by its source), adapted from PopulusSion.gabc and
-- veni.gabc of the Gregorio project. The Kyrie is a melody made up for this test.
local chant = {
  kyrie = [[name: Test melody;
%%
(c4) KY(d)ri(f)e(gh) *(,) e(ixhi)lé(h)i(gf)son.(d.) <i>iij.</i>(::) Chri(h)ste(jh) e(gf)lé(gh)i(gf)son.(d.) <i>iij.</i>(::z)]],
  introit = [[name: Pópulus Sion;
%%
Pó(c3eh/hi)pu(h)lus(h) Si(hi)on,(hgh.) *(;) ec(hihi)ce(e.) Dó(e.f!gwhhi)mi(h)nus(h) vé(hi)ni(ig//ih)et(h.) (,) ad(iv./hig) sal(fe~)ván(ghg)das(fg) gen(e_f_e_)tes(e.) :(:)
et(e) au(eh)dí(hhi)tam(i) fá(kjki)ci(i)et(i) Dó(ij)mi(ihi)nus(iv./hiHF.) (,) gló(h!i'j)ri(ji/kvJI)am(ij~) vo(j.i!jwk)cis(j_i) su(i_j_i_)æ,(i.) (;Z)
in(e) læ(e)tí(e!f'h)ti(h)a(hi!jvji) cor(gh!ijI'~H~)dis(ihhf!gwh) ve(e_f_e_)stri.(e.) <i>Ps.</i>(::) Qui(ehg) re(hi)gis(i) I(i)sra(i)el,(ik) in(j)tén(ji~)de(ij..) (::)]],
  alleluia = [[name: Veni Sancte Spiritus;
%%
(f3) AL(ef~)le(fg/hggf)lú(ef~)ia.(f.) *(,) <i>ij.</i>(;) (ii//gh!ivHG//fhg/eef.) (;) (kxjj//ikJI'/ivHF.//giHG'E/ggf.) <sp>V/</sp>.(::)
Ve(e!fwg/hggf/ef)ni(f.) (,) Sanc(f)te(g!hwi) Spí(iv.//hig/hfg)ri(gef)tus,(f.) (;) re(h)plé(gvFEf/ggf.) (::)]],
}
for name, source in pairs(chant) do
  for _, breaks in ipairs { "respect", "auto" } do
    local result = read(source, { breaks = breaks })
    for _, d in ipairs(result.diagnostics) do T.check(d.severity ~= "error", name .. ": " .. d.message) end
    for _, width in ipairs { 40, 60, 200 } do
      local good, message = engrave(result.elements, width)
      T.check(good, ("%s, breaks=%s, width %d: %s"):format(name, breaks, width, not good and message or ""))
    end
  end
end
do -- the lines that the source wants
  local good, systems = engrave(read(chant.introit).elements, 400)
  T.equal(good and #systems, 2, "one line break in the introit")
  good, systems = engrave(read(chant.introit, { breaks = "auto" }).elements, 400)
  T.equal(good and #systems, 1, "without the line breaks")
end

-- Whatever the reader accepts without errors, the engine accepts or refuses with a
-- message about the width. Random syllables, always the same ones.
do
  local seed = 7
  local function random(n)
    seed = (seed * 16807) % 2147483647
    return seed % n + 1
  end
  local texts = { "a", "Dó", "* ", "†", "-", " ", "(*)", "<i>", "</i>", "V/.", "$[", "$]", "$-", "{e}", "<sp>A/</sp>.", "~", "<sp>ut</sp>", "<sp>ot</sp>", "<sp>dt</sp>", "ij.", "Ps.", "<i>Ps.</i>", "*", "✠", "" }
  local notes = { "g", "h", "ixi", "iyi", "/", "//", " ", "!", "gss", "z", "Z", ",", ";", ":", "::", "`", "c4", "cb3", "f3", "i", "", "gw", "gr", "hr1", "g[ocba:1{]", "h[ocba:0}]", "k", "hz0" }
  local failed, engraved
  for trial = 1, 2500 do
    local parts = { "(c4)" }
    for _ = 1, random(8) do
      for _ = 1, random(4) - 1 do parts[#parts + 1] = texts[random(#texts)]:gsub("^%($", "") end
      parts[#parts] = parts[#parts]:gsub("[()]", "$%0")
      parts[#parts + 1] = "("
      for _ = 1, random(5) - 1 do parts[#parts + 1] = notes[random(#notes)] end
      parts[#parts + 1] = random(2) == 1 and ") " or ")"
    end
    local source = table.concat(parts)
    local result = read(header .. source, { hollow_notes = trial % 2 == 0 and "additional" or "ignore" })
    local bad = false
    for _, d in ipairs(result.diagnostics) do bad = bad or d.severity == "error" end
    if not bad and #result.elements > 0 then
      local ok, good, message = pcall(engrave, result.elements, 60)
      if not ok or not good and not message:find("staff spaces, but the line has", 1, true) then
        failed = failed or ("%s: %s"):format(source, tostring(ok and message or good))
      elseif good then engraved = (engraved or 0) + 1 end
    end
  end
  T.check(not failed, "random chant: " .. tostring(failed))
  T.check((engraved or 0) > 400, "random chant that is engraved: " .. tostring(engraved))
end
