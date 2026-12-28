#!/bin/sh
# Runs every test, the independent ones side by side. Meant for the
# development shell: just test
set -eu
root=$(cd "$(dirname "$0")/.." && pwd)
export UTQUEANT_ROOT="$root"
cd "$root"
mkdir -p build/results

unit() { texlua tests/unit/run.lua; }

bars() { # font, size, style
  job="bars-$1-$2-$3"
  printf '\\def\\musicfont{%s}\\def\\staffsize{%spt}\\def\\barstyle{%s}\\input{geometry/bars.tex}\n' \
    "$1" "$2" "$3" >"build/$job.tex"
  tests/tex.sh "build/$job.tex"
  pdftotext -bbox "build/$job.pdf" "build/$job.bbox"
  echo "$1:"
  texlua tests/geometry/check.lua bars "build/$job.pdf" "build/$job.bbox" "$3" "$2"
}

widths() {
  tests/tex.sh tests/geometry/widths.tex
  pdftotext -bbox build/widths.pdf build/widths.bbox
  texlua tests/geometry/check.lua widths build/widths.pdf build/widths.bbox
}

equivalence() {
  tests/tex.sh tests/geometry/equivalence.tex
  texlua tests/geometry/equivalence.lua build/equivalence.utqgeom.json
}

determinism() {
  tests/tex.sh tests/integration/corpus.tex corpus
  cp build/corpus.pdf build/corpus-first.pdf
  cp build/corpus.utqgeom.json build/corpus-first.utqgeom.json
  tests/tex.sh tests/integration/corpus.tex corpus
  cmp build/corpus.utqgeom.json build/corpus-first.utqgeom.json
  cmp build/corpus.pdf build/corpus-first.pdf
  echo "corpus: compiled twice, same geometry and same PDF"
}

engraving() {
  tests/tex.sh tests/geometry/engraving.tex
  texlua tests/geometry/engraving.lua build/engraving.pdf
}

keys() { # font
  job="keys-$1"
  printf '\\def\\musicfont{%s}\\input{geometry/keys.tex}\n' "$1" >"build/$job.tex"
  tests/tex.sh "build/$job.tex"
  texlua tests/geometry/keys.lua "build/$job.pdf" "$1"
}

neumes() { # font
  job="neumes-$1"
  printf '\\def\\musicfont{%s}\\input{geometry/neumes.tex}\n' "$1" >"build/$job.tex"
  tests/tex.sh "build/$job.tex"
  texlua tests/geometry/neumes.lua "build/$job.pdf" "$1"
}

slurs() { # font
  job="slurs-$1"
  printf '\\def\\musicfont{%s}\\input{geometry/slurs.tex}\n' "$1" >"build/$job.tex"
  tests/tex.sh "build/$job.tex"
  texlua tests/geometry/slurs.lua "build/$job.pdf" "$1"
}

phrasing() { # font
  job="phrasing-$1"
  printf '\\def\\musicfont{%s}\\input{geometry/phrasing.tex}\n' "$1" >"build/$job.tex"
  tests/tex.sh "build/$job.tex"
  texlua tests/geometry/phrasing.lua "build/$job.pdf" "$1"
}

changes() { # font
  job="changes-$1"
  printf '\\def\\musicfont{%s}\\input{geometry/changes.tex}\n' "$1" >"build/$job.tex"
  tests/tex.sh "build/$job.tex"
  texlua tests/geometry/changes.lua "build/$job.pdf" "$1"
}

repeats() { # font
  job="repeats-$1"
  printf '\\def\\musicfont{%s}\\input{geometry/repeats.tex}\n' "$1" >"build/$job.tex"
  tests/tex.sh "build/$job.tex"
  texlua tests/geometry/repeats.lua "build/$job.pdf" "$1"
}

ends() { # font
  job="ends-$1"
  printf '\\def\\musicfont{%s}\\input{geometry/ends.tex}\n' "$1" >"build/$job.tex"
  tests/tex.sh "build/$job.tex"
  texlua tests/geometry/ends.lua "build/$job.pdf" "$1"
}

signs() { # music font, staff size
  job="signs-$1-$2"
  printf '\\def\\musicfont{%s}\\def\\staffsize{%spt}\\input{geometry/signs.tex}\n' "$1" "$2" >"build/$job.tex"
  tests/tex.sh "build/$job.tex"
  texlua tests/geometry/signs.lua "build/$job.pdf" "build/$job.log" "build/$job.utqgeom.json" greextra
  copied "build/$job.pdf"
}

hidden_signs() { # the same document without the TrueType fonts, greextra among them
  TTFONTS="$root/build/none" tests/tex.sh tests/geometry/signs.tex signs-hidden
  texlua tests/geometry/signs.lua build/signs-hidden.pdf build/signs-hidden.log build/signs-hidden.utqgeom.json hidden
  copied build/signs-hidden.pdf
}

above() { # music font
  job="above-$1"
  printf '\\def\\musicfont{%s}\\input{geometry/above.tex}\n' "$1" >"build/$job.tex"
  tests/tex.sh "build/$job.tex"
  texlua tests/geometry/above.lua "build/$job.pdf" "$1"
}

lyric_line() { # daggers, stars and other texts of the lyrics under bars
  tests/tex.sh tests/geometry/lyric-line.tex
  texlua tests/geometry/lyric-line.lua build/lyric-line.pdf greextra
  TTFONTS="$root/build/none" tests/tex.sh tests/geometry/lyric-line.tex lyric-line-hidden
  texlua tests/geometry/lyric-line.lua build/lyric-line-hidden.pdf hidden
}

copied() { # what another program reads in the signs of a PDF
  text=$(pdftotext -layout "$1" -)
  for wanted in '℣. Dó' '℟. stra' 'A/. A' 'Text: ℣. ℟. A/. † *'; do
    echo "$text" | grep -qF "$wanted" || { echo "  FAIL: pdftotext does not give '$wanted'"; exit 1; }
  done
}

titles() { # the running head of the second page, and the bookmark
  tests/tex.sh tests/integration/titles.tex
  pdftotext -f 2 -l 2 build/titles.pdf - | grep -qF '℣. AND A/ IN A TITLE' \
    || { echo "  FAIL: the running head has no sign"; exit 1; }
  grep -qF '{\376\377\041\043\000.\000\040\000a\000n\000d\000\040\000A\000/' build/titles.out \
    || { echo "  FAIL: the bookmark has no sign"; exit 1; }
  echo "titles: signs in the running head and in the bookmark"
}

places() {
  tests/tex.sh tests/integration/places.tex
  texlua tests/integration/check.lua build/places.pdf 8 6 'Gloria†Patri'
}

slides() {
  tests/tex.sh tests/integration/slides.tex
  texlua tests/integration/check.lua build/slides.pdf 1 4 'Gloria*'
}

report() { # also with an output directory, where the report must go too
  tests/tex.sh tests/integration/report.tex
  texlua tests/integration/report.lua build/report.utqgeom.json
  OUTPUT_DIRECTORY=output tests/tex.sh tests/integration/report.tex report-elsewhere
  texlua tests/integration/report.lua build/output/report-elsewhere.utqgeom.json
}

benchmark() { # the document of `just benchmark`, in a short version
  printf '\\def\\copies{1}\\def\\scores{1}\\input{%s}\n' "$root/benchmarks/real-syllables.tex" >build/benchmark-short.tex
  tests/tex.sh build/benchmark-short.tex
  grep -q '^BENCH [1-9][0-9]* systems' build/benchmark-short.log || { echo "  FAIL: the benchmark gives no result"; exit 1; }
  echo "benchmark: compiles, with one verse"
}

errors() { tests/integration/errors.sh; }

if [ $# -gt 0 ]; then "$@"; exit; fi

{
  for font in Bravura Leland; do
    for size in 14 18 22; do echo "bars $font $size gregorio"; done
  done
  echo "bars Bravura 18 compact"
  echo "keys Bravura"
  echo "keys Leland"
  echo "neumes Bravura"
  echo "neumes Leland"
  echo "slurs Bravura"
  echo "slurs Leland"
  echo "phrasing Bravura"
  echo "phrasing Leland"
  echo "changes Bravura"
  echo "changes Leland"
  echo "repeats Bravura"
  echo "repeats Leland"
  echo "ends Bravura"
  echo "ends Leland"
  echo "signs Bravura 18"
  echo "signs Leland 14"
  echo "signs Bravura 22"
  echo hidden_signs
  echo lyric_line
  echo "above Bravura"
  echo "above Leland"
  printf '%s\n' unit widths engraving equivalence determinism places titles slides report benchmark errors
} | xargs -P 4 -I{} sh -c '
  name=$(echo "{}" | tr " " -)
  if "$0" {} >"build/results/$name" 2>&1; then cat "build/results/$name"
  else echo "FAILED: {}"; cat "build/results/$name"; exit 1; fi' "$0" \
  && echo "all tests passed"
