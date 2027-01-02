#!/bin/sh
# Runs every test, the independent ones side by side. Meant for the
# development shell: just test. TEST_JOBS is the number at a time, 4 by default.
set -eu
root=$(cd "$(dirname "$0")/.." && pwd)
export UTQUEANT_ROOT="$root"
# The Nix shell sets these and the container does not. Each test must find the files of
# this tree by itself, and never those of another one; tests/tex.sh sets them for TeX.
unset LUAINPUTS TEXINPUTS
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
  texlua tests/integration/timeline.lua build/corpus.utqgeom.json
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

quilisma() { # font, size
  job="quilisma-$1-$2"
  printf '\\def\\musicfont{%s}\\def\\staffsize{%spt}\\input{geometry/quilisma.tex}\n' "$1" "$2" >"build/$job.tex"
  tests/tex.sh "build/$job.tex"
  texlua tests/geometry/quilisma.lua "build/$job.pdf" "$1" "$2"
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

breaks() { # font
  job="breaks-$1"
  printf '\\def\\musicfont{%s}\\input{geometry/breaks.tex}\n' "$1" >"build/$job.tex"
  tests/tex.sh "build/$job.tex"
  texlua tests/geometry/breaks.lua "build/$job.pdf" "$1"
}

parts() { # font
  job="parts-$1"
  printf '\\def\\musicfont{%s}\\input{geometry/parts.tex}\n' "$1" >"build/$job.tex"
  tests/tex.sh "build/$job.tex"
  texlua tests/geometry/parts.lua "build/$job.pdf" "$1"
}

recite() { # font
  job="recite-$1"
  printf '\\def\\musicfont{%s}\\input{geometry/recite.tex}\n' "$1" >"build/$job.tex"
  tests/tex.sh "build/$job.tex"
  texlua tests/geometry/recite.lua "build/$job.pdf" "$1"
}

bar_places() { # font
  job="bar_places-$1"
  printf '\\def\\musicfont{%s}\\input{geometry/bar_places.tex}\n' "$1" >"build/$job.tex"
  tests/tex.sh "build/$job.tex"
  texlua tests/geometry/bar_places.lua "build/$job.pdf" "$1"
}

bar_room() { # font
  job="bar_room-$1"
  printf '\\def\\musicfont{%s}\\input{geometry/bar_room.tex}\n' "$1" >"build/$job.tex"
  tests/tex.sh "build/$job.tex"
  if grep -E 'utqueant Warning|Overfull|Missing character' "build/$job.log"; then exit 1; fi
  texlua tests/geometry/bar_room.lua "build/$job.pdf" "build/$job.utqgeom.json" "$1"
}

tie_breaks() { # font
  job="tie_breaks-$1"
  printf '\\def\\musicfont{%s}\\input{geometry/tie_breaks.tex}\n' "$1" >"build/$job.tex"
  tests/tex.sh "build/$job.tex"
  if grep -E 'utqueant Warning|Overfull|Missing character' "build/$job.log"; then exit 1; fi
  texlua tests/geometry/tie_breaks.lua "build/$job.pdf" "build/$job.utqgeom.json" "$1"
}

peregrinus() { # font
  job="peregrinus-$1"
  printf '\\def\\musicfont{%s}\\input{geometry/peregrinus.tex}\n' "$1" >"build/$job.tex"
  tests/tex.sh "build/$job.tex"
  if grep -E 'utqueant Warning|Overfull|Missing character' "build/$job.log"; then exit 1; fi
  texlua tests/geometry/peregrinus.lua "build/$job.pdf" "$1"
}

links() { # font, or tagged; two runs, for the link inside the document
  job="links-$1"
  definition="\\def\\musicfont{$1}"
  if [ "$1" = tagged ]; then definition='\def\tagged{}'; fi
  printf '%s\\input{geometry/links.tex}\n' "$definition" >"build/$job.tex"
  tests/tex.sh "build/$job.tex"
  tests/tex.sh "build/$job.tex"
  if grep -A3 'tagpdf Warning: Parent-Child' "build/$job.log"; then exit 1; fi
  texlua tests/geometry/links.lua "build/$job.pdf" "$1"
}

psalm_signs() { # font
  job="psalm_signs-$1"
  printf '\\def\\musicfont{%s}\\input{geometry/psalm_signs.tex}\n' "$1" >"build/$job.tex"
  tests/tex.sh "build/$job.tex"
  texlua tests/geometry/psalm_signs.lua "build/$job.pdf" "$1"
}

custos_elision_extender() { # font
  job="custos_elision_extender-$1"
  printf '\\def\\musicfont{%s}\\input{geometry/custos_elision_extender.tex}\n' "$1" >"build/$job.tex"
  tests/tex.sh "build/$job.tex"
  pdftotext -layout "build/$job.pdf" "build/$job.txt"
  texlua tests/geometry/custos_elision_extender.lua "build/$job.pdf" "build/$job.txt" "build/$job.utqgeom.json" "$1"
}

gabc_psalmody() { # font
  dir="gabc-psalmody-$1"
  mkdir -p "build/$dir"
  cp tests/integration/gabc_psalmody.gabc "build/$dir/gabc_psalmody.gabc"
  texlua scripts/utqueant.lua convert "build/$dir/gabc_psalmody.gabc" --hollow-notes additional -o "build/$dir/gabc_psalmody-add.utq.tex" --force 2>/dev/null
  texlua scripts/utqueant.lua convert "build/$dir/gabc_psalmody.gabc" -o "build/$dir/gabc_psalmody-ign.utq.tex" --force 2>/dev/null
  job="gabc_psalmody-$1"
  printf '\\def\\musicfont{%s}\\def\\gabcdir{%s}\\input{geometry/gabc_psalmody.tex}\n' "$1" "$dir" >"build/$job.tex"
  tests/tex.sh "build/$job.tex"
  pdftotext -layout "build/$job.pdf" "build/$job.txt"
  texlua tests/geometry/gabc_psalmody.lua "build/$job.pdf" "build/$job.txt" "build/$job.utqgeom.json" "$1"
}

measured() { # font
  job="measured-$1"
  printf '\\def\\musicfont{%s}\\input{geometry/measured.tex}\n' "$1" >"build/$job.tex"
  tests/tex.sh "build/$job.tex"
  texlua tests/geometry/measured.lua "build/$job.pdf" "build/$job.utqgeom.json" "$1"
}

chords() { # font
  job="chords-$1"
  printf '\\def\\musicfont{%s}\\input{geometry/chords.tex}\n' "$1" >"build/$job.tex"
  tests/tex.sh "build/$job.tex"
  texlua tests/geometry/chords.lua "build/$job.pdf" "build/$job.utqgeom.json" "$1"
  texlua tests/geometry/chords_random.lua "$1"
  job="chord_study-$1"
  printf '\\def\\musicfont{%s}\\input{corpus/chords.tex}\n' "$1" >"build/$job.tex"
  tests/tex.sh "build/$job.tex"
  if grep -E 'utqueant Warning|Overfull|Missing character' "build/$job.log"; then exit 1; fi
  texlua tests/geometry/chords.lua "build/$job.pdf" "build/$job.utqgeom.json" "$1" study
}

accidentals() { # font
  job="accidentals-$1"
  printf '\\def\\musicfont{%s}\\input{geometry/accidentals.tex}\n' "$1" >"build/$job.tex"
  tests/tex.sh "build/$job.tex"
  if grep -E 'Overfull|Missing character' "build/$job.log"; then exit 1; fi
  texlua tests/geometry/accidentals.lua "build/$job.pdf" "$1"
}

organ() { # font
  job="organ-$1"
  printf '\\def\\musicfont{%s}\\input{geometry/organ.tex}\n' "$1" >"build/$job.tex"
  tests/tex.sh "build/$job.tex"
  if grep -E 'utqueant Warning|Overfull|Missing character' "build/$job.log"; then exit 1; fi
  texlua tests/geometry/organ.lua "build/$job.pdf" "build/$job.utqgeom.json" "$1"
  job="organ_study-$1"
  printf '\\def\\musicfont{%s}\\input{corpus/organ.tex}\n' "$1" >"build/$job.tex"
  tests/tex.sh "build/$job.tex"
  if grep -E 'utqueant Warning|Overfull|Missing character' "build/$job.log"; then exit 1; fi
  texlua tests/geometry/organ.lua "build/$job.pdf" "build/$job.utqgeom.json" "$1" study
}

organ_chant() { # font
  for size in 10 14 22; do
    job="organ_chant-$1-$size"
    printf '\\def\\musicfont{%s}\\def\\staffsize{%spt}\\input{geometry/organ_chant.tex}\n' "$1" "$size" >"build/$job.tex"
    tests/tex.sh "build/$job.tex"
    if grep -E 'utqueant Warning|Overfull|Missing character' "build/$job.log"; then exit 1; fi
    texlua tests/geometry/organ.lua "build/$job.pdf" "build/$job.utqgeom.json" "$1" chant
  done
  job="organ_chant_room-$1"
  printf '\\def\\musicfont{%s}\\input{geometry/organ_chant_room.tex}\n' "$1" >"build/$job.tex"
  tests/tex.sh "build/$job.tex"
  if grep -E 'utqueant Warning|Overfull|Missing character' "build/$job.log"; then exit 1; fi
  texlua tests/geometry/organ_chant_room.lua "build/$job.pdf" "$1"
  texlua tests/geometry/organ_chant_random.lua "$1"
  job="organ_chant_study-$1"
  printf '\\def\\musicfont{%s}\\input{corpus/organ-chant.tex}\n' "$1" >"build/$job.tex"
  tests/tex.sh "build/$job.tex"
  if grep -E 'utqueant Warning|Overfull|Missing character' "build/$job.log"; then exit 1; fi
  texlua tests/geometry/organ.lua "build/$job.pdf" "build/$job.utqgeom.json" "$1" chant_study
  job="ties_study-$1"
  printf '\\def\\musicfont{%s}\\input{corpus/ties.tex}\n' "$1" >"build/$job.tex"
  tests/tex.sh "build/$job.tex"
  if grep -E 'utqueant Warning|Overfull|Missing character' "build/$job.log"; then exit 1; fi
  texlua tests/geometry/organ.lua "build/$job.pdf" "build/$job.utqgeom.json" "$1" ties_study
}

symbols() { # font
  job="symbols-$1"
  printf '\\def\\musicfont{%s}\\input{geometry/symbols.tex}\n' "$1" >"build/$job.tex"
  tests/tex.sh "build/$job.tex"
  if grep -E 'Overfull|Missing character' "build/$job.log"; then exit 1; fi
  [ "$(grep -c 'utqueant Warning' "build/$job.log")" = 5 ] || { echo "five symbols are not recognised"; exit 1; }
  texlua tests/geometry/symbols.lua "build/$job.pdf" "$1"
  texlua tests/geometry/symbols_random.lua "$1"
  job="symbol_study-$1"
  printf '\\def\\musicfont{%s}\\input{corpus/symbols.tex}\n' "$1" >"build/$job.tex"
  tests/tex.sh "build/$job.tex"
  if grep -E 'utqueant Warning|Overfull|Missing character' "build/$job.log"; then exit 1; fi
  texlua tests/geometry/symbols.lua "build/$job.pdf" "$1" study
}

beams() { # font
  job="beams-$1"
  printf '\\def\\musicfont{%s}\\input{geometry/beams.tex}\n' "$1" >"build/$job.tex"
  tests/tex.sh "build/$job.tex"
  texlua tests/geometry/beams.lua "build/$job.pdf" "build/$job.utqgeom.json" "$1"
}

ties_slurs() { # font
  job="ties_slurs-$1"
  printf '\\def\\musicfont{%s}\\input{geometry/ties_slurs.tex}\n' "$1" >"build/$job.tex"
  tests/tex.sh "build/$job.tex"
  texlua tests/geometry/ties_slurs.lua "build/$job.pdf" "build/$job.utqgeom.json" "$1"
}

studies() { # font, staff size
  job="studies-$1-$2"
  printf '\\def\\musicfont{%s}\\def\\staffsize{%spt}\\input{corpus/measured.tex}\n' "$1" "$2" >"build/$job.tex"
  tests/tex.sh "build/$job.tex"
  if grep -E 'utqueant Warning|Overfull|Missing character' "build/$job.log"; then exit 1; fi
  texlua tests/geometry/studies.lua "build/$job.pdf" "build/$job.utqgeom.json" "$1" "$2"
}

hymn() { # font
  job="hymn-$1"
  printf '\\def\\musicfont{%s}\\input{corpus/hymn.tex}\n' "$1" >"build/$job.tex"
  tests/tex.sh "build/$job.tex"
  if grep -E 'utqueant Warning|Overfull|Missing character' "build/$job.log"; then exit 1; fi
  texlua tests/geometry/hymn.lua "build/$job.pdf" "build/$job.utqgeom.json" "$1"
}

four_staves() { # font
  job="four_staves-$1"
  printf '\\def\\musicfont{%s}\\input{geometry/four_staves.tex}\n' "$1" >"build/$job.tex"
  tests/tex.sh "build/$job.tex"
  texlua tests/geometry/four_staves.lua "build/$job.pdf" "build/$job.utqgeom.json" "$1"
}

satb_lyrics() { # font
  job="satb_lyrics-$1"
  printf '\\def\\musicfont{%s}\\input{geometry/satb_lyrics.tex}\n' "$1" >"build/$job.tex"
  tests/tex.sh "build/$job.tex"
  texlua tests/geometry/satb_lyrics.lua "build/$job.pdf" "build/$job.utqgeom.json" "$1"
}

shared_ink() { # font
  job="shared_ink-$1"
  printf '\\def\\musicfont{%s}\\input{geometry/shared_ink.tex}\n' "$1" >"build/$job.tex"
  tests/tex.sh "build/$job.tex"
  texlua tests/geometry/shared_ink.lua "build/$job.pdf" "$1"
}

shared_staff() { # font
  job="shared_staff-$1"
  printf '\\def\\musicfont{%s}\\input{geometry/shared_staff.tex}\n' "$1" >"build/$job.tex"
  tests/tex.sh "build/$job.tex"
  if grep -E 'utqueant Warning|Overfull|Missing character' "build/$job.log"; then exit 1; fi
  texlua tests/geometry/shared_staff.lua "build/$job.pdf" "$1"
  texlua tests/geometry/shared_staff_random.lua "$1"
}

choir() { # font
  job="choir-$1"
  printf '\\def\\musicfont{%s}\\input{geometry/choir.tex}\n' "$1" >"build/$job.tex"
  tests/tex.sh "build/$job.tex"
  if grep -E 'utqueant Warning|Overfull|Missing character' "build/$job.log"; then exit 1; fi
  texlua tests/geometry/choir.lua "build/$job.pdf" "$1"
}

two_staves() { # font
  job="two_staves-$1"
  printf '\\def\\musicfont{%s}\\input{geometry/two_staves.tex}\n' "$1" >"build/$job.tex"
  tests/tex.sh "build/$job.tex"
  texlua tests/geometry/two_staves.lua "build/$job.pdf" "build/$job.utqgeom.json" "$1"
}

tuplets() { # font
  job="tuplets-$1"
  printf '\\def\\musicfont{%s}\\input{geometry/tuplets.tex}\n' "$1" >"build/$job.tex"
  tests/tex.sh "build/$job.tex"
  texlua tests/geometry/tuplets.lua "build/$job.pdf" "build/$job.utqgeom.json" "$1"
}

verses() { # untagged, hidden, tagged or memoir
  job="verses-$1"
  prefix=
  runs=1
  fonts=${TTFONTS-}
  case $1 in
    hidden) fonts="$root/build/none" ;;
    tagged) prefix='\def\tagged{}'; runs="1 2" ;;
    memoir) prefix='\def\usememoir{}' ;;
  esac
  printf '%s\\input{integration/verses.tex}\n' "$prefix" >"build/$job.tex"
  for run in $runs; do TTFONTS=$fonts tests/tex.sh "build/$job.tex"; done
  if [ "$1" = tagged ] && grep -A3 'tagpdf Warning: Parent-Child' "build/$job.log"; then exit 1; fi
  pdftotext -layout "build/$job.pdf" "build/$job.txt"
  texlua tests/integration/verses.lua "build/$job" "$1"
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

titles() { # the running heads and the bookmarks
  tests/tex.sh tests/integration/titles.tex
  pdftotext -f 2 -l 2 build/titles.pdf - | grep -qF '℣. AND A/ IN A TITLE' \
    || { echo "  FAIL: the running head has no sign"; exit 1; }
  pdftotext -f 4 -l 4 build/titles.pdf - | grep -qF 'ET‿IN ET⁀IN ET⁀‿IN' \
    || { echo "  FAIL: the running head has no ties"; exit 1; }
  grep -qF '{\376\377\041\043\000.\000\040\000a\000n\000d\000\040\000A\000/' build/titles.out \
    || { echo "  FAIL: the bookmark has no sign"; exit 1; }
  grep -qF '\040\077\000i\000n\000\040\000e\000t\040\100\000i\000n\000\040\000e\000t\040\100\040\077' build/titles.out \
    || { echo "  FAIL: the bookmark has no ties"; exit 1; }
  echo "titles: signs and ties in the running heads and in the bookmarks"
}

tagged_ties() { # ties in tagged body text, headings, running heads, utqverses and scores
  tests/tex.sh tests/integration/tagged_ties.tex
  tests/tex.sh tests/integration/tagged_ties.tex
  if grep -A3 'tagpdf Warning: Parent-Child' build/tagged_ties.log; then exit 1; fi
  pdftotext -layout build/tagged_ties.pdf build/tagged_ties-layout.txt
  pdftotext build/tagged_ties.pdf build/tagged_ties-plain.txt
  texlua tests/integration/tagged_ties.lua build/tagged_ties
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

alternative() { # untagged or tagged; two runs, for the limits of the figures
  metadata=
  if [ "$1" = tagged ]; then metadata='\DocumentMetadata{tagging=on,lang=en,uncompress}'; fi
  for settings in alt= artifact; do
    job="alternative-$1-${settings%=}"
    printf '%s\\def\\variant{%s}\\input{integration/alternative.tex}\n' "$metadata" "$settings" >"build/$job.tex"
    tests/tex.sh "build/$job.tex"
    tests/tex.sh "build/$job.tex"
  done
  texlua tests/integration/alternative.lua "build/alternative-$1-alt.pdf" "build/alternative-$1-artifact.pdf" "$1"
}

alternative_columns() {
  rm -f build/alternative-columns.aux
  tests/tex.sh tests/integration/alternative-columns.tex
  # the limits are not known in the first run, and then there are none
  if grep -a -q '/BBox' build/alternative-columns.pdf; then echo "limits in the first run"; exit 1; fi
  tests/tex.sh tests/integration/alternative-columns.tex
  texlua tests/integration/alternative.lua build/alternative-columns.pdf build/alternative-columns.pdf columns
}

alternative_signs() { # gregorio, text, hidden (without the TrueType fonts) or tagged
  job="alternative-signs-$1"
  metadata=
  settings=sign-font=gregorio
  runs=1
  fonts=${TTFONTS-}
  case $1 in
    text) settings=sign-font=text ;;
    hidden) fonts="$root/build/none" ;;
    tagged) metadata='\DocumentMetadata{tagging=on,lang=en,uncompress}'; runs="1 2" ;;
  esac
  printf '%s\\def\\variant{%s}\\input{integration/alternative-signs.tex}\n' "$metadata" "$settings" >"build/$job.tex"
  for run in $runs; do TTFONTS=$fonts tests/tex.sh "build/$job.tex"; done
  if grep -A3 'tagpdf Warning: Parent-Child' "build/$job.log"; then exit 1; fi
  texlua tests/integration/alternative-signs.lua "build/$job" "$1"
}

alternative_traces() { # untagged or tagged
  job="alternative-traces-$1"
  definition=
  if [ "$1" = tagged ]; then definition='\def\tagged{}'; fi
  printf '%s\\input{integration/alternative-traces.tex}\n' "$definition" >"build/$job.tex"
  tests/tex.sh "build/$job.tex"
  if grep -a '^TRACE' "build/$job.log"; then exit 1; fi
  pdftotext -layout "build/$job.pdf" "build/$job.txt"
  texlua tests/integration/alternative-traces.lua "build/$job" "$1"
}

alternative_old() { # a LaTeX that has tagging, but not every command for it
  job=alternative-old
  for command in tag_suspend:n tag_struct_gput:ene property_if_recorded_p:e; do
    printf '\\def\\missing{%s}\\input{integration/alternative-old.tex}\n' "$command" >"build/$job.tex"
    tests/tex.sh "build/$job.tex"
    grep -q 'too old to tag the scores' "build/$job.log" || { echo "no warning without $command"; exit 1; }
  done
  echo "alternative texts: an old LaTeX gives a warning"
}

alternative_places() {
  tests/tex.sh tests/integration/alternative-places.tex
  if grep -A3 'tagpdf Warning: Parent-Child' build/alternative-places.log; then exit 1; fi
  # eleven figures; the score where tagging is suspended has none
  count=$(grep -a -c '/S /Figure' build/alternative-places.pdf)
  [ "$count" = 11 ] || { echo "$count figures instead of 11"; exit 1; }
  if grep -a -q '/Span <</Alt' build/alternative-places.pdf; then echo "a mark for untagged documents"; exit 1; fi
  echo "alternative texts: eleven places in a tagged document"
}

benchmark() { # the document of `just benchmark`, in a short version
  printf '\\def\\copies{1}\\def\\scores{1}\\input{%s}\n' "$root/benchmarks/real-syllables.tex" >build/benchmark-short.tex
  tests/tex.sh build/benchmark-short.tex
  grep -q '^BENCH [1-9][0-9]* systems' build/benchmark-short.log || { echo "  FAIL: the benchmark gives no result"; exit 1; }
  echo "benchmark: compiles, with one verse"
}

errors() { tests/integration/errors.sh "$@"; } # part, parts

direct() { tests/integration/direct.sh; }

font_isolation() { tests/integration/font-isolation.sh; }

command_line() { tests/integration/command.sh; }

converted() { # converted files, their sources, and the same elements given to the engine
  mkdir -p build/convert
  cp tests/integration/literal.gabc build/convert/literal.gabc
  cp examples/chant/populus-sion.gabc build/convert/populus.gabc
  cp tests/integration/verses.gabc build/convert/verses.gabc
  for name in literal populus verses; do
    texlua scripts/utqueant.lua convert "build/convert/$name.gabc" --force 2>/dev/null
    texlua scripts/utqueant.lua convert "build/convert/$name.gabc" --breaks auto -o "build/convert/$name-auto.utq.tex" --force 2>/dev/null
  done
  printf '\\def\\sources{literal,populus,verses}\\def\\fonts{Bravura,Leland}\\def\\widths{170mm,80mm}\\input{integration/convert.tex}\n' >build/converted.tex
  tests/tex.sh build/converted.tex
  if grep -a 'utqueant Warning' build/converted.log | grep -v "Warning: 'convert/[a-z]*.gabc' has 0 errors"; then exit 1; fi
  texlua tests/integration/convert.lua build/converted.utqgeom.json 72
  # a copy of the package without the preprocessor
  alone=build/alone
  rm -rf "$alone"
  mkdir -p "$alone/tests" "$alone/build" "$alone/scores" build/texmf-var
  cp -R tex data lua "$alone/"
  rm "$alone/lua/utqueant/gabc.lua" "$alone/lua/utqueant/transcribe.lua" "$alone/lua/utqueant/convert.lua" "$alone/lua/utqueant/messages.lua"
  cp tests/tex.sh "$alone/tests/"
  ln -s ../../texmf-var "$alone/build/texmf-var"
  cp tests/integration/convert-alone.tex "$alone/scores/"
  cp build/convert/literal.utq.tex build/convert/populus.utq.tex "$alone/build/"
  "$alone/tests/tex.sh" "$alone/scores/convert-alone.tex"
  if grep -a 'utqueant Warning' "$alone/build/convert-alone.log"; then exit 1; fi
  pdftotext -layout "$alone/build/convert-alone.pdf" "$alone/build/convert-alone.txt"
  texlua tests/integration/convert-alone.lua "$alone/build/convert-alone.utqgeom.json" "$alone/build/convert-alone.txt"
  # with the source beside it: silent until the source changes
  for change in '' crlf '% changed'; do
    cp build/convert/literal.gabc build/convert/populus.gabc "$alone/build/"
    case $change in
      crlf) sed -i 's/$/\r/' "$alone/build/literal.gabc" "$alone/build/populus.gabc"; change= ;; # changes nothing
      ?*) echo "$change" >>"$alone/build/literal.gabc" ;;
    esac
    "$alone/tests/tex.sh" "$alone/scores/convert-alone.tex"
    count=$(tr -d '\n' <"$alone/build/convert-alone.log" | grep -a -o "the source '[a-z]*.gabc' has changed since" | sort | uniq -c | tr -s ' ')
    wanted=${change:+" 3 the source 'literal.gabc' has changed since"}
    [ "$count" = "$wanted" ] || { echo "  FAIL: warnings about the source: '$count'"; exit 1; }
  done
  echo "converted files: a warning when the source has changed"
}

examples() { # examples/chant/: byte-for-byte conversion and multi-page accessible booklet
  mkdir -p build/examples
  cp examples/chant/populus-sion.gabc build/examples/populus-sion.gabc
  cp examples/chant/psalm-tone.gabc build/examples/psalm-tone.gabc
  texlua scripts/utqueant.lua convert build/examples/populus-sion.gabc --force 2>/dev/null
  texlua scripts/utqueant.lua convert build/examples/psalm-tone.gabc --hollow-notes additional --report build/examples/psalm-tone.json --force 2>/dev/null
  cmp examples/chant/populus-sion.utq.tex build/examples/populus-sion.utq.tex
  cmp examples/chant/psalm-tone.utq.tex build/examples/psalm-tone.utq.tex
  rm -f build/chant-booklet.aux
  tests/tex.sh examples/chant/chant-booklet.tex
  tests/tex.sh examples/chant/chant-booklet.tex
  if grep -A3 'tagpdf Warning: Parent-Child' build/chant-booklet.log; then exit 1; fi
  pdftotext -layout build/chant-booklet.pdf build/chant-booklet-layout.txt
  pdftotext build/chant-booklet.pdf build/chant-booklet-plain.txt
  texlua tests/integration/examples.lua build/chant-booklet build/examples/psalm-tone.json
}

if [ $# -gt 0 ]; then "$@"; exit; fi

{
  # the longest first, so that none is left alone at the end
  printf '%s\n' unit direct converted examples
  for part in 1 2 3 4 5; do echo "errors $part 5"; done
  for font in Bravura Leland; do
    for size in 14 18 22; do echo "bars $font $size gregorio"; echo "quilisma $font $size"; echo "studies $font $size"; done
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
  echo "breaks Bravura"
  echo "breaks Leland"
  echo "parts Bravura"
  echo "parts Leland"
  echo "recite Bravura"
  echo "recite Leland"
  echo "bar_places Bravura"
  echo "bar_places Leland"
  echo "bar_room Bravura"
  echo "bar_room Leland"
  echo "tie_breaks Bravura"
  echo "tie_breaks Leland"
  echo "peregrinus Bravura"
  echo "peregrinus Leland"
  echo "links Bravura"
  echo "links Leland"
  echo "links tagged"
  echo "psalm_signs Bravura"
  echo "psalm_signs Leland"
  echo "custos_elision_extender Bravura"
  echo "custos_elision_extender Leland"
  echo "gabc_psalmody Bravura"
  echo "gabc_psalmody Leland"
  echo "measured Bravura"
  echo "measured Leland"
  echo "chords Bravura"
  echo "chords Leland"
  echo "accidentals Bravura"
  echo "accidentals Leland"
  echo "beams Bravura"
  echo "beams Leland"
  echo "organ Bravura"
  echo "organ Leland"
  echo "organ_chant Bravura"
  echo "organ_chant Leland"
  echo "symbols Bravura"
  echo "symbols Leland"
  echo "ties_slurs Bravura"
  echo "ties_slurs Leland"
  echo "tuplets Bravura"
  echo "tuplets Leland"
  echo "four_staves Bravura"
  echo "four_staves Leland"
  echo "choir Bravura"
  echo "choir Leland"
  echo "hymn Bravura"
  echo "hymn Leland"
  echo "satb_lyrics Bravura"
  echo "satb_lyrics Leland"
  echo "shared_ink Bravura"
  echo "shared_ink Leland"
  echo "shared_staff Bravura"
  echo "shared_staff Leland"
  echo "two_staves Bravura"
  echo "two_staves Leland"
  for variant in untagged hidden tagged memoir; do echo "verses $variant"; done
  echo "ends Bravura"
  echo "ends Leland"
  echo "alternative untagged"
  echo "alternative tagged"
  for variant in gregorio text hidden tagged; do echo "alternative_signs $variant"; done
  echo "alternative_traces untagged"
  echo "alternative_traces tagged"
  printf '%s\n' alternative_columns alternative_places alternative_old
  echo "signs Bravura 18"
  echo "signs Leland 14"
  echo "signs Bravura 22"
  echo hidden_signs
  echo lyric_line
  echo "above Bravura"
  echo "above Leland"
  printf '%s\n' widths engraving equivalence determinism places titles tagged_ties slides report benchmark font_isolation command_line
} | xargs -P "${TEST_JOBS:-4}" -I{} sh -c '
  name=$(echo "{}" | tr " " -)
  if "$0" {} >"build/results/$name" 2>&1; then cat "build/results/$name"
  else echo "FAILED: {}"; cat "build/results/$name"; exit 1; fi' "$0" \
  && echo "all tests passed"
