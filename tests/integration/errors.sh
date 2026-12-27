#!/bin/sh
# Wrong input must stop the score with a clear message and its line.
set -eu
root=$(cd "$(dirname "$0")/../.." && pwd)
failures=0
expect() { # name, message, body
  file="$root/build/error-$1.tex"
  printf '%s\n' '\documentclass{article}\usepackage{utqueant}\begin{document}' "$3" '\end{document}' >"$file"
  if output=$("$root/tests/tex.sh" "$file" 2>&1); then
    echo "  FAIL: $1 was accepted"; failures=$((failures + 1))
  elif ! tr -d '\n' <"$root/build/error-$1.log" | grep -qF -- "$2"; then
    echo "  FAIL: $1 gave another message: $output"; failures=$((failures + 1))
  fi
}
# input that compiles, but with a warning; an empty message means no warning
warns() { # name, message, body
  file="$root/build/warning-$1.tex"
  printf '%s\n' '\documentclass{article}\usepackage{utqueant}\begin{document}' "$3" '\end{document}' >"$file"
  if ! output=$("$root/tests/tex.sh" "$file" 2>&1); then
    echo "  FAIL: $1 did not compile: $output"; failures=$((failures + 1))
  elif [ -n "$2" ]; then
    tr -d '\n' <"$root/build/warning-$1.log" | grep -qF -- "$2" \
      || { echo "  FAIL: $1 gave no warning '$2'"; failures=$((failures + 1)); }
  elif grep -q 'utqueant Warning' "$root/build/warning-$1.log"; then
    echo "  FAIL: $1 gave a warning"; failures=$((failures + 1))
  fi
}
env() { printf '\\begin{utqueant}%s\n%s\n\\end{utqueant}' "${2:-}" "$1"; }
expect repeated "identifier 'n' is already used" "$(env "\\utqueantnote[id=n]{g'}\\utqueantnote[id=n]{a'}")"
expect missing "no note with the identifier 'x'" "$(env '\utqueantsyllable[note=x]{a}')"
expect kind "is a note, not a bar" "$(env "\\utqueantnote[id=n]{g'}\\utqueantmark[bar=n]{*}")"
expect duration "no duration when mode=free" "$(env "\\syl{a}{g'4}")"
expect noduration "need a duration when mode=measured" "$(env "\\syl{a}{g'}" '[mode=measured]')"
expect stray "text outside the UtQueant commands" "$(env "\\syl{a}{g'} oops")"
expect bar "unknown bar type 'minim'" "$(env "\\syl{a}{g'}\\scorebar{minim}")"
expect stanza "points to stanza 3" "$(env "\\utqueantnote[id=n]{g'}\\utqueantsyllable[note=n]{a}\\utqueantbar[id=b]{maior}\\utqueantmark[bar=b,side=lyrics-line(3)]{*}")"
expect measured "not engraved yet" "$(env "\\syl{a}{g'4}" '[mode=measured]')"
expect outside "only works inside" "\\utqueantnote{g'}"
expect wide "needs" "\\begin{minipage}{5mm}$(env "\\syl{a}{g'}")\\end{minipage}"
expect stanzazero "stanzas are counted from 1" "$(env "\\syl{a}{g'}\\utqueantbar[id=b]{maior}\\utqueantmark[bar=b,side=lyrics-line(0)]{*}")"
expect chord "chords are not supported yet" "$(env "\\syl{a}{<g' a'>}")"
expect nonote "the syllable needs note=" "$(env "\\utqueantnote{g'}\\utqueantsyllable{a}")"
expect nobar "the mark needs bar=" "$(env "\\syl{a}{g'}\\scorebar{maior}\\utqueantmark{*}")"
expect empty "the score has no notes" "$(env '')"
# render=false checks the same values
expect align "unknown alignment 'centre'" "$(env "\\syl{a}{g'}\\scorebar[above=x,align=centre]{maior}" '[render=false]')"
expect dominican "dominican(9) does not exist" "$(env "\\syl{a}{g'}\\scorebar{dominican(9)}" '[render=false]')"
expect stroke "has no stroke 2" "$(env "\\syl{a}{g'4}\\scorebar[above=x,align=stroke(2)]{single}" '[render=false,mode=measured]')"
expect strokes "needs a number in 'strokes', not 'two'" '\utqueantnewbar{odd}{strokes=two}'
expect style "unknown style 'dashed'" '\utqueantnewbar{odd}{style=dashed}'
expect silent "the score has no notes" "$(env '\utqueantstaff[id=a]\utqueantvoice[id=v]')"
expect repeatstrokes "cannot change the strokes of a repeat bar" '\utqueantnewbar{odd}{base=repeat-both,strokes=1}'
keyrange="the key must be a whole number from -7 (seven flats) to 7 (seven sharps), not"
expect keyhigh "$keyrange '8'" "$(env "\\key{8}\\syl{a}{g'}")"
expect keyword "$keyrange 'd-major'" "$(env "\\utqueantstaff[key=d-major]\\syl{a}{g'}" '[render=false]')"
expect keyhalf "$keyrange '1.5'" "$(env "\\utqueantkey{1.5}\\syl{a}{g'}" '[render=false]')"
expect changekey "$keyrange '9'" "$(env "\\syl{a}{g'}\\key{9}\\syl{a}{g'}" '[render=false]')"
expect changeclef "unknown clef 'soprano'" "$(env "\\syl{a}{g'}\\clef{soprano}\\syl{a}{g'}" '[render=false]')"
expect changeid "identifier 'n' is already used" "$(env "\\utqueantnote[id=n]{g'}\\utqueantclef[id=n]{bass}\\utqueantnote{g}")"
expect changevoice "there is no voice with the identifier 'x'" "$(env "\\syl{a}{g'}\\utqueantkey[voice=x]{1}\\syl{a}{g'}")"
expect changestaff "already has notes in the voice 'v'" "$(env "\\utqueantstaff[id=s]\\utqueantvoice[id=v,staff=s]\\syl{a}{g'}\\utqueantvoice[id=w,staff=s]\\clef{bass}\\syl{a}{g'}" '[render=false]')"
expect changeoutside "only works inside" '\utqueantclef[id=x]{bass}'
expect changewide "needs" "\\begin{minipage}{24mm}$(env "\\syl{a}{g'}\\key{7}\\syl{a}{gis'}")\\end{minipage}"
expect keystaff "has a key signature, but no voice uses it" "$(env "\\syl{a}{g'}\\utqueantstaff[key=2]")"
expect keyoutside "only works inside" '\utqueantkey{2}'
expect keywide "needs" "\\begin{minipage}{20mm}$(env "\\key{7}\\syl{a}{gis'}")\\end{minipage}"
expect neumestart "the separator '/' needs a note before it" "$(env "\\syl{a}{/ g'}")"
expect neumeend "the separator '/' needs a note after it" "$(env "\\syl{a}{g' /}" '[render=false]')"
expect neumedouble "two separators '/' without a note between them" "$(env "\\syl{a}{g' // a'}" '[render=false]')"
expect neumechord "cannot be inside the chord '<g' / b'>'" "$(env "\\syl{a}{<g' / b'>}" '[render=false]')"
expect neumeapart "the notes of the neume 'x' are not consecutive" "$(env "\\utqueantnote[neume=x]{g'}\\utqueantnote{g'}\\utqueantnote[neume=x]{g'}" '[render=false]')"
expect neumevoice "the neume 'x' belongs to the voice 'v', not to 'w'" "$(env "\\utqueantvoice[id=v]\\utqueantnote[neume=x]{g'}\\utqueantvoice[id=w]\\utqueantnote[neume=x]{g'}" '[render=false]')"
expect neumesyllable "the neume 'x' crosses a syllable" "$(env "\\utqueantnote[id=a,neume=x]{g'}\\utqueantnote[id=b,neume=x]{g'}\\utqueantsyllable[note=a]{a}\\utqueantsyllable[note=b]{a}" '[render=false]')"
expect neumelast "comes after the last note of the syllable in stanza 1" "$(env "\\utqueantnote[id=a,neume=x]{g'}\\utqueantnote[neume=x]{g'}\\utqueantsyllable[note=a]{a}")"
expect melismagroups "melisma-groups must be a whole number from 2, not '1'" "$(env "\\syl{a}{g'}" '[melisma-groups=1,render=false]')"
expect melismaword "melisma-groups must be a whole number from 2, not 'three'" "$(env "\\syl{a}{g'}" '[melisma-groups=three]')"
expect melismaslur "Key 'utqueant/melisma-slur' accepts only a fixed set" "$(env "\\syl{a}{g'}" '[melisma-slur=left]')"
expect melismameasured "not engraved yet" "$(env "\\syl{a}{g'4 / a' / g'}" '[mode=measured]')"
warns keywide "" "\\begin{minipage}{20mm}$(env "\\syl{a}{gis'}")\\end{minipage}"
warns keyplace "at the fixed place pitch(1) touches the key signature" "$(env "\\key{7}\\syl{a}{gis'}\\scorebar[above=not the clef,place=pitch(1)]{maior}\\syl{a}{gis'}")"
warns changeplace "at the fixed place pitch(1) touches a clef change" "$(env "\\syl{a}{c'}\\clef{bass}\\scorebar[above=wide mark,place=pitch(1)]{maior}\\syl{a}{c}")"
warns changelast "" "$(env "\\syl{a}{g'}\\clef{bass}\\clef{treble}\\key{0}\\syl{a}{g'}\\key{1}")"
warns wide "but the line has" "\\begin{minipage}{30mm}$(env "\\syl{a}{g'}\\scorebar[above=A mark that is much wider than this line]{maior}\\syl{a}{g'}")\\end{minipage}"
warns left "" "$(env "\\syl{a}{g'}\\scorebar[above=A mark much wider than this]{maior}\\syl{a}{g'}")"
warns pitch "at the fixed place pitch(3) touches" "$(env "\\syl{a}{g'}\\syl{a}{g'}\\scorebar[above=wide mark,place=pitch(3)]{maior}\\syl{a}{bes''}")"
warns slur "at the fixed place pitch(3) touches a slur" "$(env "\\syl{a}{g'}\\syl{a}{g'}\\scorebar[above=wide mark,place=pitch(3)]{maior}\\syl{a}{d'' f''}")"
warns noslur "" "$(env "\\syl{a}{g'}\\syl{a}{g'}\\scorebar[above=wide mark,place=pitch(3)]{maior}\\syl{a}{d'' f''}" '[neume-style=spacing]')"
phrase="\\utqueantnote[id=a,neume=a]{d'}\\utqueantnote[neume=b]{d'}\\utqueantbar[id=x]{maior}\\utqueantmark[bar=x,side=below,place=pitch(-5)]{wide mark}\\utqueantnote[id=c,neume=c]{d'}\\utqueantsyllable[note=a,last=c]{a}"
warns phrase "at the fixed place pitch(-5) touches a phrasing slur" "$(env "$phrase")"
warns nophrase "" "$(env "$phrase" '[melisma-slur=none]')"
warns stafftop "" "$(env "\\syl{a}{g' a'}\\scorebar[above=x,place=staff-top]{minima}\\syl{a}{g'}")"
warns stafftopslur "at the fixed place staff-top touches a slur" "$(env "\\syl{a}{g'}\\syl{a}{g'}\\scorebar[above=wide mark,place=staff-top]{maior}\\syl{a}{d'' f''}")"
warns none "" "$(env "\\syl{a}{g'}\\syl{a}{g'}\\scorebar[above=wide mark]{maior}\\syl{a}{bes''}")"
warns base "" "\\utqueantnewbar{mine}{base=dominican(1)}$(env "\\syl{a}{g'}\\scorebar{mine}")"
warns repeats "" "$(env "\\syl{a}{g'}\\scorebar{repeat-end}\\syl{a}{g'}\\scorebar{repeat-both}\\syl{a}{g'}\\scorebar[above=x,affinity=start]{repeat-end}")"
warns repeatopen "the repeat that starts at the bar 'b' has no end" "$(env "\\scorebar[id=b]{repeat-start}\\syl{a}{g'}" '[render=false]')"
warns repeatempty "the bar 'b' ends a repeat without any notes" "$(env "\\scorebar[id=b]{repeat-both}\\syl{a}{g'}\\scorebar{repeat-end}")"
warns repeatdots "at the fixed place pitch(-0.2) touches a repeat dot" "$(env "\\utqueantnewbar{low}{base=repeat-end,from=-2,to=-1}\\syl{a}{g'}\\scorebar[above=wide mark,place=pitch(-0.2)]{low}")"
[ "$failures" = 0 ] && echo "errors: 48 errors and 19 warnings, 0 failures"
exit "$failures"
