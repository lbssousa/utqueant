#!/bin/sh
# \utqscore with a GABC file: names, messages and places. That its scores are those of
# converted files is in convert.tex.
set -eu
root=$(cd "$(dirname "$0")/../.." && pwd)
work="$root/build/direct-test"
rm -rf "$work"
mkdir -p "$work/with space"
count=0
failures=0
fail() { echo "  FAIL: $1"; failures=$((failures + 1)); }
# compiles a document. $status, $log: without its line breaks, $lines: with them
document() { # name, class, body, preamble, what comes before the class
  count=$((count + 1))
  file="$root/build/direct-$1.tex"
  printf '%s\n' "${5:-}\\documentclass{$2}\\usepackage[geometry]{utqueant}${4:-}" \
    '\newcommand\canary{\errmessage{the canary has run}}\begin{document}' "$3" '\end{document}' >"$file"
  status=0
  "$root/tests/tex.sh" "$file" >/dev/null 2>&1 || status=$?
  lines=$(cat "$root/build/direct-$1.log")
  log=$(printf '%s' "$lines" | tr -d '\n')
}
# without -halt-on-error, and with a list of the files read. The output goes to $work
plain_run() (
  cd "$root/build"
  export TEXINPUTS="$root/tex//:$root/data//:" LUAINPUTS="$root/lua//:" TEXMFVAR="$root/build/texmf-var" TEXMFCACHE="$root/build/texmf-var"
  lualatex -no-shell-escape -recorder -interaction=nonstopmode -output-directory="$work" "$1" >/dev/null || true
)
good() { [ "$status" = 0 ] || fail "$1 did not compile: $(printf '%s\n' "$lines" | grep -A5 '^!')"; }
says() { case $log in *"$2"*) ;; *) fail "$1 did not say '$2'" ;; esac; }
silent() { case $log in *"$2"*) fail "$1 said '$2'" ;; esac; }
scores() { # name, number of scores, notes in each
  found=$(UTQUEANT_ROOT="$root" texlua "$root/tests/integration/direct.lua" "$root/build/direct-$1.utqgeom.json") || found=none
  wanted=$(for _ in $(seq "$2"); do printf '%s ' "$3"; done)
  [ "$found" = "$wanted" ] || fail "$1: the notes of the scores are '$found', not '$wanted'"
}

chant='(c4) A(gv.)men,(h.) (,) a(ixi~)men.(h) (::)'
printf 'name: A;\n%%%%\n%s\n' "$chant" >"$work/a.gabc"
cp "$work/a.gabc" "$work/with space/a _&b.x.GABC"
cp "$work/a.gabc" "$work/100% #1 ~^^41 $é.gabc"
printf 'name: A;\n%%%%\n(c4) A(g)men(h) (::)\n' >"$work/clean.gabc"
printf 'name: A;\n%%%%\n(c4) A(gv)men(h) (::)\n' >"$work/info.gabc"
printf 'name: A;\n%%%%\n(c4) \\canary(q)men(g.) (q) (::)\n' >"$work/bad.gabc"
: >"$work/empty.gabc"
printf 'name: A;\n%%%%\n(c4) Strengths(g) (::)\n' >"$work/wide.gabc"
cp "$work/a.gabc" "$work/outside.gabc"

# warnings: one line on the terminal, all places in the log, once for each file
document warnings article '\utqscore{direct-test/a.gabc}\utqscore{direct-test/a.gabc}'
good warnings
scores warnings 2 4
says warnings "Package utqueant Warning: 'direct-test/a.gabc' has 0 errors, 3 warnings, 1 info; the log has the places of the warnings ("
printf '%s\n' "$lines" | grep -A1 -xF '  the mora is not engraved, at' | grep -qxF '    3:10, 3:18' || fail "the places in the log"
[ "$(printf '%s\n' "$lines" | grep -cxF '  the mora is not engraved, at')" = 1 ] || fail "the places are in the log twice"
grep -q 'Package utqueant Warning' "$root/build/direct-warnings.stdout" || fail "no warning on the terminal"
if grep -q 'the mora' "$root/build/direct-warnings.stdout"; then fail "all warnings on the terminal"; fi
silent warnings "info: "
says warnings "Package utqueant Info: 'direct-test/a.gabc' has 0 errors, 3 warnings, 1 info ("
# the same without info entries
printf 'name: A;\n%%%%\n(c4) A(g)men(h.) (::)\n' >"$work/warned.gabc"
document again article '\utqscore{direct-test/warned.gabc}\utqscore{direct-test/warned.gabc}'
good again
says again "Package utqueant Warning: 'direct-test/warned.gabc' has 0 errors, 1 warning, 0 info; "
says again "Package utqueant Info: 'direct-test/warned.gabc' has 0 errors, 1 warning, 0 info ("
# only info, and nothing at all
document info article '\utqscore{direct-test/info.gabc}'
good info
says info "Package utqueant Info: 'direct-test/info.gabc' has 0 errors, 0 warnings, 1 info ("
silent info "utqueant Warning"
document clean article '\utqscore{direct-test/clean.gabc}'
good clean
silent clean "Package utqueant Warning"
silent clean "Package utqueant Info: 'direct"

# errors: all are shown, nothing is engraved
document bad article '\utqscore{direct-test/bad.gabc}'
[ "$status" != 0 ] || fail "a file with errors was accepted"
says bad "direct-test/bad.gabc:3:14: error: "
says bad "direct-test/bad.gabc:3:25: error: "
says bad "! Package utqueant Error: 'direct-test/bad.gabc' has 2 errors, 1 warning, 0 info; the errors are listed above ("
says bad "  the mora is not engraved, at"
silent bad "Inserting \`utqueant.number_characters'"
# without -halt-on-error the document goes on, without that score
printf '%s\n' '\documentclass{article}\usepackage[geometry]{utqueant}\begin{document}' \
  '\utqscore{direct-test/a.gabc}\utqscore{direct-test/bad.gabc}\utqscore{direct-test/info.gabc}\end{document}' >"$work/goes-on.tex"
plain_run direct-test/goes-on.tex
cp "$work/goes-on.utqgeom.json" "$root/build/direct-goes-on.utqgeom.json"
scores goes-on 1 "4 2"
document empty article '\utqscore{direct-test/empty.gabc}'
says empty "direct-test/empty.gabc:1:1: error: the file is empty"
document missing article '\utqscore{direct-test/none.gabc}'
[ "$status" != 0 ] || fail "a missing file was accepted"
says missing "direct-test/none.gabc' not found"
# an error of the engine has the place in the source, too
document wide article '\begin{minipage}{5mm}\utqscore{direct-test/wide.gabc}\end{minipage}'
says wide "(direct-test/wide.gabc:3:"
document breaks article '\utqscore[breaks=never]{direct-test/a.gabc}'
says breaks "Key 'utqueant/breaks' accepts only a fixed set of choices"
document hollowbad article '\utqscore[hollow-notes=never]{direct-test/a.gabc}'
says hollowbad "Key 'utqueant/hollow-notes' accepts only a fixed set"
# hollow-notes=ignore vs additional, r1, [ocba], Ps., ~ elisions, and distinct log caching
printf 'name: P;\n%%%%\n(c4) Dó(g[ocba:1{])mi(hr)no(h[ocba:0}]) me(gr1)o(h) <i>Ps.</i>(::Z) Et~in(g) a<sp>ut</sp>e(h) (::)\n' >"$work/psalm.gabc"
document hollow article '\utqscore{direct-test/psalm.gabc}\utqscore[hollow-notes=additional,accent-signs=true]{direct-test/psalm.gabc}\utqscore[hollow-notes=additional]{direct-test/psalm.gabc}'
good hollow
scores hollow 3 7
says hollow "Package utqueant Warning: 'direct-test/psalm.gabc' has 0 errors, 1 warning, 0 info; the log has the places of the warnings ("
printf '%s\n' "$lines" | grep -A1 -xF '  the hollow note is engraved as an ordinary one, at' | grep -qxF '    3:23' || fail "hollow-notes=ignore warning place"
# second and third inclusions with hollow-notes=additional have 0 warnings and 0 info
[ "$(printf '%s\n' "$lines" | grep -c 'Package utqueant Warning')" = 1 ] || fail "hollow-notes=additional should have no warnings"

# names: spaces, special characters, capitals, a macro, and a file that only TeX finds
document names article '\utqscore{direct-test/with space/a \string_\string&b.x.GABC}
{\catcode`\%=12 \catcode`\#=12 \catcode`\~=12 \catcode`\^=12 \catcode`\$=12 \utqscore{direct-test/100% #1 ~^^41 $é.gabc}}
\newcommand\name{direct-test/a}\utqscore{\name.gabc}'
good names
scores names 3 4
document names2 article '\utqscore{chant/populus-sion.gabc}\makeatletter\def\input@path{{direct-test/}}\makeatother\utqscore{outside.gabc}'
good names2
says names2 "examples/chant/populus-sion.gabc' has 0 errors"

# the file found decides: TeX also looks for the name with .tex after it. In a folder
# that the document names, and in one of \input@path
mkdir -p "$work/path"
for folder in direct-test direct-test/path; do
  printf '%s\n' '\begin{utqueant}\utqstaff[id=s,clef=treble]\utqvoice[id=v,staff=s]\utqnote[id=n]{g}\end{utqueant}' >"$root/build/$folder/code.gabc.tex"
  cp "$root/build/$folder/code.gabc.tex" "$root/build/$folder/both.gabc.tex"
  cp "$work/a.gabc" "$root/build/$folder/both.gabc"
done
document found article '\utqscore{direct-test/code.gabc}\utqscore{direct-test/both.gabc}'
good found
scores found 1 "1 4"
document found2 article '\makeatletter\def\input@path{{direct-test/path/}}\makeatother\utqscore{code.gabc}\utqscore{both.gabc}'
good found2
scores found2 1 "1 4"

# the source is a file that TeX has read, for latexmk and similar tools
plain_run direct-warnings.tex
grep -q '^INPUT direct-test/a.gabc' "$work/direct-warnings.fls" || fail "the source is not in the .fls file"

# places: an argument, boxes, a list, columns, a float
places='\newcommand\phrase{\utqscore{direct-test/a.gabc}}
\phrase In a footnote.\footnote{The same: \phrase}
\begin{minipage}{.45\textwidth}\phrase\end{minipage} \parbox{.45\textwidth}{\utqscore{direct-test/a.gabc}}
\begin{multicols}{2}\phrase\phrase\end{multicols}
\begin{itemize}\item A list.\phrase\end{itemize}
\begin{figure}\phrase\end{figure}
\begin{tabular}{p{6cm}}\phrase\end{tabular}'
document places article "$places" '\usepackage{multicol}'
good places
scores places 9 4
document memoir memoir "$places" '\usepackage{multicol}'
good memoir
scores memoir 9 4
document tagged article "$places" '\usepackage{multicol}' '\DocumentMetadata{tagging=on,lang=en,uncompress}'
good tagged
scores tagged 9 4
[ "$(grep -a -c '/S /Figure' "$root/build/direct-tagged.pdf")" = 9 ] || fail "figures in a tagged document"
document beamer beamer '\begin{frame}{A slide}\utqscore{direct-test/a.gabc}\end{frame}'
good beamer
scores beamer 1 4

# settings: those of the score win; render=false checks and reports too
document settings article '\utqsetup{breaks=auto,staff-size=12pt}\utqscore[alt={My text}]{direct-test/a.gabc}
\utqscore[artifact,render=false]{direct-test/a.gabc}\utqscore[render=false]{direct-test/bad.gabc}' '' '\DocumentMetadata{uncompress}'
[ "$status" != 0 ] || fail "render=false accepted a file with errors"
document alt article '\utqscore[alt={My text}]{direct-test/a.gabc}\utqscore{direct-test/a.gabc}\utqscore[artifact]{direct-test/a.gabc}
\utqscore[render=false]{direct-test/a.gabc}' '\pdfvariable compresslevel=0 \pdfvariable objcompresslevel=0'
good alt
scores alt 4 4
[ "$(grep -a -c '/Span <</Alt' "$root/build/direct-alt.pdf")" = 2 ] || fail "alternative texts"
# other files as before, also in the same document
document both article '\utqscore{direct-test/a.gabc}\utqscore{corpus/01-ut-queant-laxis.utq.tex}\utqscore{direct-test/a.gabc}'
good both

echo "direct inclusion: $count documents, $failures failures"
[ "$failures" = 0 ]
