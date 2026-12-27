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

places() {
  tests/tex.sh tests/integration/places.tex
  texlua tests/integration/check.lua build/places.pdf 8 6 GloriaPatri
}

slides() {
  tests/tex.sh tests/integration/slides.tex
  texlua tests/integration/check.lua build/slides.pdf 1 4 Gloria
}

report() { # also with an output directory, where the report must go too
  tests/tex.sh tests/integration/report.tex
  texlua tests/integration/report.lua build/report.utqgeom.json
  OUTPUT_DIRECTORY=output tests/tex.sh tests/integration/report.tex report-elsewhere
  texlua tests/integration/report.lua build/output/report-elsewhere.utqgeom.json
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
  printf '%s\n' unit widths engraving equivalence determinism places slides report errors
} | xargs -P 4 -I{} sh -c '
  name=$(echo "{}" | tr " " -)
  if "$0" {} >"build/results/$name" 2>&1; then cat "build/results/$name"
  else echo "FAILED: {}"; cat "build/results/$name"; exit 1; fi' "$0" \
  && echo "all tests passed"
