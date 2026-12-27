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
  tests/tex.sh tests/integration/corpus.tex corpus-again
  cmp build/corpus.utqgeom.json build/corpus-again.utqgeom.json
  echo "corpus: compiled twice, same geometry"
}

places() { tests/tex.sh tests/integration/places.tex && echo "places: compiled"; }
slides() { tests/tex.sh tests/integration/slides.tex && echo "slides: compiled"; }
errors() { tests/integration/errors.sh; }

if [ $# -gt 0 ]; then "$@"; exit; fi

{
  for font in Bravura Leland; do
    for size in 14 18 22; do echo "bars $font $size gregorio"; done
  done
  echo "bars Bravura 18 compact"
  printf '%s\n' unit widths equivalence determinism places slides errors
} | xargs -P 4 -I{} sh -c '
  name=$(echo "{}" | tr " " -)
  if "$0" {} >"build/results/$name" 2>&1; then cat "build/results/$name"
  else echo "FAILED: {}"; cat "build/results/$name"; exit 1; fi' "$0" \
  && echo "all tests passed"
