#!/bin/sh
# The command line: exit codes, messages, and what is written and what is not.
set -eu
root=$(cd "$(dirname "$0")/../.." && pwd)
work="$root/build/command"
rm -rf "$work"
mkdir -p "$work/with space/sub"
cd "$work/with space"
count=0
failures=0
fail() { echo "  FAIL: $1"; failures=$((failures + 1)); }
utqueant() { texlua "$root/scripts/utqueant.lua" "$@"; }
# runs utqueant with the arguments after the first two. $output: both streams
run() { # exit code, a part of the messages, arguments
  code=$1 wanted=$2
  shift 2
  count=$((count + 1))
  status=0
  output=$(utqueant "$@" 2>&1) || status=$?
  [ "$status" = "$code" ] || fail "'$*' gave $status instead of $code: $output"
  case $output in *"$wanted"*) ;; *) fail "'$*' did not say '$wanted': $output" ;; esac
}
silent_about() { case $output in *"$1"*) fail "it said '$1': $output" ;; esac; }
same() { count=$((count + 1)); cmp -s "$1" "$2" || fail "$3"; }
files() { # the names of all files, to see what was written
  count=$((count + 1))
  found=$(find . -type f | sort | tr '\n' ' ')
  [ "$found" = "$1 " ] || fail "$2: the files are $found"
}

printf 'name: A;\n%%%%\n(c4) A(gv.)men(h) (::)\n' >"a b.gabc"
printf 'name: A;\n%%%%\n(c4) A(g~)men(h) (::)\n' >other.gabc
printf '\n%%%%\n(c4) A(q)men(h) (q) (hq)\n' >bad.gabc
sources="./a b.gabc ./bad.gabc ./other.gabc"

# help and wrong use
run 0 "Usage: utqueant check FILE" --help
run 0 "Usage: utqueant check FILE" convert -h
run 0 "utqueant $(sed -n 's/^\\ProvidesExplPackage{utqueant}{[^}]*}{\([^}]*\)}.*/\1/p' "$root/tex/utqueant.sty")" --version
run 2 "a subcommand is missing"
run 2 "unknown subcommand 'chek'" chek "a b.gabc"
run 2 "the name of the music file is missing" check
run 2 "'other.gabc' is one too many" check "a b.gabc" other.gabc
run 2 "unknown option '--reprot'" check "a b.gabc" --reprot x.json
run 2 "unknown option '-x'" check "a b.gabc" -x
run 2 "the option '-o' needs a file name" convert "a b.gabc" -o
run 2 "the option '--report' needs a file name" convert "a b.gabc" --report --force
run 2 "the option '--report' needs a file name" convert "a b.gabc" --report=
run 2 "the option '--force' takes no value" convert "a b.gabc" --force=yes
run 2 "the option '--output' is given twice" convert "a b.gabc" -o x --output=y
run 2 "the option '-o' is only for convert" check "a b.gabc" -o x
run 2 "the option '--language' is only for convert" check "a b.gabc" --language latin
run 2 "--breaks must be 'respect' or 'auto', not 'never'" check "a b.gabc" --breaks never
run 2 "--hollow-notes must be 'ignore' or 'additional', not 'never'" check "a b.gabc" --hollow-notes never
run 2 "the option '--hollow-notes' needs 'ignore' or 'additional'" convert "a b.gabc" --hollow-notes
run 2 "cannot be the name of a language" convert "a b.gabc" --language 'x]\bye'
run 2 "'-' is not supported" convert -
run 2 "the type of 'x.utq' is not known" check x.utq
run 2 "cannot be the same file" convert "a b.gabc" -o x --report ./sub/../x
run 3 "'none.gabc' cannot be read" check none.gabc
mkdir folder.gabc
run 3 "'folder.gabc' cannot be read" check folder.gabc
rmdir folder.gabc
files "$sources" "a wrong command writes nothing"

# check
run 0 "a b.gabc:3:10: warning: the mora is not engraved" check "a b.gabc"
case $output in *"a b.gabc: 0 errors, 1 warning, 1 info (--info shows them)") ;; *) fail "the counts: $output" ;; esac
silent_about ": info:"
run 0 "a b.gabc:3:8: info: the virga is engraved as an ordinary note" check --info -- "a b.gabc"
run 1 "bad.gabc:3:" check bad.gabc
files "$sources" "check writes nothing"
[ -z "$(utqueant check "a b.gabc" 2>/dev/null)" ] || fail "messages in the standard output"

# convert: the default name, and the same bytes from another folder
run 0 "'a b.utq.tex' is written" convert "a b.gabc"
files "./a b.gabc ./a b.utq.tex ./bad.gabc ./other.gabc" "convert writes one file"
cp "a b.utq.tex" ../first
run 0 "is written" convert "a b.gabc"
same "a b.utq.tex" ../first "the same bytes again"
(cd / && texlua "$root/scripts/utqueant.lua" convert "$work/with space/a b.gabc") 2>/dev/null || fail "an absolute path"
same "a b.utq.tex" ../first "the same bytes from another folder"
if grep -q "$root" "a b.utq.tex"; then fail "an absolute path in the file"; fi
ln -s "$root/scripts/utqueant.lua" ../link.lua
(texlua ../link.lua convert "a b.gabc") 2>/dev/null || fail "the script through a link"
rm ../link.lua

# where the source is, seen from the output
run 0 "is written" convert "a b.gabc" -o sub/x.tex --language french --breaks=auto
grep -qF ']{../a b.gabc}' sub/x.tex || fail "the path to the source"
grep -qxF '\begin{utqueant}[lyric-language=french]' sub/x.tex || fail "the language"
grep -qxF '% options: breaks=auto, language=french' sub/x.tex || fail "the options"
rm sub/x.tex

# the same score from a source with other ends of lines
sed 's/$/\r/' "a b.gabc" >"sub/a b.gabc"
run 0 "is written" convert "sub/a b.gabc"
same "sub/a b.utq.tex" "a b.utq.tex" "a source with CRLF"
rm sub/a*

# errors: all of them, nothing written, and the last valid output stays
rm "a b.utq.tex"
run 1 "'bad.utq.tex' is not written: the source has errors" convert bad.gabc --report r.json
[ "$(echo "$output" | grep -c ': error: ')" -ge 2 ] || fail "not all the errors: $output"
[ ! -e bad.utq.tex ] || fail "an output in spite of errors"
if grep -q '"output"' r.json; then fail "an output in the report of a failure"; fi
run 0 "is written" convert other.gabc -o out.utq.tex
cp out.utq.tex ../kept
run 1 "is not written" convert bad.gabc -o out.utq.tex --force
same out.utq.tex ../kept "the last valid output stays"

# files changed by hand, and files of others
run 0 "is written" convert "a b.gabc" -o out.utq.tex
echo '% a note of mine' >>out.utq.tex
cp out.utq.tex ../kept
run 3 "'out.utq.tex' is not written: it was changed by hand; use --force" convert "a b.gabc" -o out.utq.tex
same out.utq.tex ../kept "a file changed by hand"
run 0 "is written" convert "a b.gabc" -o out.utq.tex --force
grep -q 'of mine' out.utq.tex && fail "--force did not write"
echo mine >mine.tex
run 3 "utqueant did not write it" convert "a b.gabc" -o mine.tex --report r.json
[ "$(cat mine.tex)" = mine ] || fail "the file of somebody else"
if grep -q '"output"' r.json; then fail "an output in the report of a refusal"; fi
run 3 "the report 'mine.tex' is not written: it is not a report" check "a b.gabc" --report mine.tex
run 0 "" check "a b.gabc" --report mine.tex --force
cp "a b.gabc" ../kept
run 3 "it is the source" convert "a b.gabc" -o "./sub/../a b.gabc" --force
run 3 "it is the source" check "a b.gabc" --report "a b.gabc" --force
ln "a b.gabc" hard.tex
run 3 "it is the source" convert "a b.gabc" -o hard.tex --force
rm hard.tex
same "a b.gabc" ../kept "the source"
run 3 "it is not an ordinary file" convert "a b.gabc" -o sub --force
run 3 "'none/x.tex' is not written: there is no folder 'none/'" convert "a b.gabc" -o none/x.tex
run 3 "there is no folder 'none/'" convert "a b.gabc" -o new.tex --report none/x.json
[ ! -e new.tex ] || fail "an output although the report is impossible"
# links: refused as an output or a report, also those that lead nowhere or in a circle
cp out.utq.tex ../kept
ln -s out.utq.tex link.tex
ln -s nothing dangling.tex
ln -s circle2.tex circle.tex
ln -s circle.tex circle2.tex
for link in link.tex dangling.tex circle.tex; do
  run 3 "it is a symbolic link" convert other.gabc -o "$link" --force
  run 3 "it is a symbolic link" check other.gabc --report "$link" --force
  [ -L "$link" ] || fail "the link $link was replaced"
done
[ ! -e nothing ] || fail "the file behind a link was written"
same out.utq.tex ../kept "the file behind a link"
rm link.tex dangling.tex circle.tex circle2.tex
# two names for one file that does not exist yet
mkdir -p sub/real/deep
ln -s real sub/alias
run 2 "cannot be the same file" convert "a b.gabc" -o sub/real/x --report sub/alias/x
[ ! -e sub/real/x ] || fail "a file with two names was written"
# a folder that is a link: the source is where the system finds it
ln -s real/deep sub/far
run 0 "is written" convert "a b.gabc" -o sub/far/x.tex
grep -qF ']{../../../a b.gabc}' sub/far/x.tex || fail "the source from a folder that is a link: $(grep source sub/far/x.tex)"
rm -r sub/real sub/alias sub/far
# only the root in common: no absolute path in disguise
other=/tmp
case $root in /tmp/*) other=/var/tmp ;; esac
other=$(mktemp -d "$other/utqueant.XXXXXX")
run 0 "is written" convert "a b.gabc" -o "$other/x.tex"
grep -qF ']{a b.gabc}' "$other/x.tex" || fail "a path from the root: $(grep source "$other/x.tex")"
rm -r "$other"
# a file that is read-only; the permissions count also for root
chmod 444 out.utq.tex
run 3 "it is read-only" convert "a b.gabc" -o out.utq.tex --force
same out.utq.tex ../kept "a file that is read-only"
chmod 644 out.utq.tex
# a file of the user with the name that the new text would get first
echo mine >out.utq.tex.new
run 0 "is written" convert "a b.gabc" -o out.utq.tex
[ "$(cat out.utq.tex.new)" = mine ] || fail "a file with the name of the temporary one"
rm out.utq.tex.new

# a write that fails leaves the old file, and nothing else: no file can grow here
cp out.utq.tex ../kept
count=$((count + 1))
status=0
output=$(trap '' XFSZ; ulimit -f 0; utqueant convert "a b.gabc" -o out.utq.tex 2>&1) || status=$?
[ "$status" = 3 ] || fail "a write that fails gave $status: $output"
same out.utq.tex ../kept "the output after a write that failed"
files "./a b.gabc ./bad.gabc ./mine.tex ./other.gabc ./out.utq.tex ./r.json" "after everything"

# the report
run 0 "" convert "a b.gabc" -o out.utq.tex --report "the report.json"
texlua "$root/tests/integration/command.lua" "the report.json" "a b.gabc" || failures=$((failures + 1))
cp "the report.json" ../first
run 0 "" convert "a b.gabc" -o out.utq.tex --report "the report.json" --info
same "the report.json" ../first "the same report"

# --hollow-notes ignore|additional for both check and convert
printf 'name: H;\n%%%%\n(c4) Dó(gr1)mi(hr)no(h) (::)\n' >hollow.gabc
run 0 "hollow.gabc: 0 errors, 1 warning, 0 info" check hollow.gabc
run 0 "hollow.gabc: 0 errors, 0 warnings, 0 info" check hollow.gabc --hollow-notes additional
run 0 "is written" convert hollow.gabc -o hollow-add.utq.tex --hollow-notes=additional --report hollow-add.json
grep -qxF '% options: breaks=respect, hollow-notes=additional' hollow-add.utq.tex || fail "hollow-notes option in header"
grep -qF 'function=additional' hollow-add.utq.tex || fail "function=additional in converted file"
grep -qF 'function=accent' hollow-add.utq.tex || fail "function=accent in converted file"
grep -qF '"hollow-notes":"additional"' hollow-add.json || fail "hollow-notes in JSON report"
rm hollow.gabc hollow-add.utq.tex hollow-add.json

# the example is up to date
cp "$root/examples/chant/populus-sion.gabc" .
run 0 "" convert populus-sion.gabc
same populus-sion.utq.tex "$root/examples/chant/populus-sion.utq.tex" "examples/chant/populus-sion.utq.tex is out of date: convert it again"

echo "command line: $count checks, $failures failures"
[ "$failures" = 0 ]
