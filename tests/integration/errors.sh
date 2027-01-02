#!/bin/sh
# Wrong input must stop the score with a clear message and its line.
# Usage: errors.sh [part parts]. With parts, only every nth case runs; the parts can
# run side by side, because each case has a name and files of its own.
set -eu
root=$(cd "$(dirname "$0")/../.." && pwd)
part=${1:-1} parts=${2:-1}
failures=0 errors=0 warnings=0 run=0
# the parts run side by side, so two cases with one name would write the same file
repeated=$(grep -oE '^(expect|warns) [^ ]+' "$0" | sort | uniq -d)
[ -z "$repeated" ] || { echo "  FAIL: two cases have the same name: $repeated"; failures=1; }
mine() { # whether the next case belongs to this part
  [ $(((errors + warnings) % parts + 1)) = "$part" ] || return 1
  run=$((run + 1))
}
expect() { # name, message, body
  errors=$((errors + 1)); mine || return 0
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
  warnings=$((warnings + 1)); mine || return 0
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
expect repeated "identifier 'n' is already used" "$(env "\\utqnote[id=n]{g'}\\utqnote[id=n]{a'}")"
expect missing "no note with the identifier 'x'" "$(env '\utqsyllable[note=x]{a}')"
expect kind "is a note, not a bar" "$(env "\\utqnote[id=n]{g'}\\utqmark[bar=n]{x}")"
expect duration "no duration when mode=free" "$(env "\\syl{a}{g'4}")"
expect noduration "need a duration when mode=measured" "$(env "\\syl{a}{g'}" '[mode=measured]')"
expect shape "unknown note shape 'zigzag'" "$(env "\\utqnote[shape=zigzag]{g'}")"
expect shaperecite "a reciting note cannot have shape=quilisma" "$(env "\\utqnote[role=recite,shape=quilisma]{g'}")"
expect shaperest "a rest cannot have shape=quilisma" "$(env "\\utqnote[shape=quilisma]{r}")"
expect shapechord "a chord cannot have shape=quilisma" "$(env "\\utqnote[shape=quilisma]{<g' b'>}")"
expect shapemeasured "a note with mode=measured cannot have shape=quilisma" "$(env "\\utqnote[shape=quilisma]{g'4}" '[mode=measured]')"
expect shapesyl "utqueant/syl/shape' is unknown" "$(env "\\syl[shape=quilisma]{a}{g'}")"
expect sylrecite "a reciting note cannot have shape=quilisma, written with the letter w in 'a'w' ($root/build/error-sylrecite.tex:3)" "$(env "\\syl[role=recite]{a}{g' a'w}" '[render=false]')"
expect sylrest "a rest cannot have shape=quilisma, written with the letter w in 'rw' ($root/build/error-sylrest.tex:3)" "$(env "\\syl{a}{g' rw}" '[render=false]')"
expect sylchord "a chord cannot have shape=quilisma, written with the letter w in '<g' b'>w' ($root/build/error-sylchord.tex:3)" "$(env "\\utqsyl{a}{<g' b'>w}" '[render=false]')"
expect sylmeasured "a note with mode=measured cannot have shape=quilisma, written with the letter w in 'g'4w' ($root/build/error-sylmeasured.tex:3)" "$(env "\\syl{a}{g'4w}" '[render=false,mode=measured]')"
expect notew "cannot read the note 'g'w'" "$(env "\\utqnote{g'w}")"
known="is intonatio, tenor, flexa, mediatio or terminatio"
expect part "unknown part of a psalm tone 'cadence'; it $known ($root/build/error-part.tex:3)" "$(env "\\utqnote[part=cadence]{g'}" '[render=false]')"
expect partoldintonation "unknown part of a psalm tone 'intonation'; it $known" "$(env "\\utqnote[part=intonation]{g'}" '[render=false]')"
expect partoldflex "unknown part of a psalm tone 'flex'; it $known" "$(env "\\psalmpart{flex}\\syl{a}{g'}" '[render=false]')"
expect partoldmediant "unknown part of a psalm tone 'mediant'; it $known" "$(env "\\utqnote[part=mediant]{g'}" '[render=false]')"
expect partoldfinal "unknown part of a psalm tone 'final'; it $known" "$(env "\\psalmpart{final}\\syl{a}{g'}" '[render=false]')"
expect psalmpart "unknown part of a psalm tone 'Tenor'; it $known ($root/build/error-psalmpart.tex:3)" "$(env "\\psalmpart{Tenor}\\syl{a}{g'}" '[render=false]')"
expect psalmpartlong "unknown part of a psalm tone 'mediation'; it $known" "$(env "\\syl{a}{g'}\\utqpsalmpart{mediation}")"
function="is preparatory, accent or additional"
expect function "unknown note function 'accented'; it $function ($root/build/error-function.tex:3)" "$(env "\\utqnote[function=accented]{g'}" '[render=false]')"
expect functionsyl "unknown note function 'x'; it $function ($root/build/error-functionsyl.tex:3)" "$(env "\\syl[function=x]{a}{g' a'}")"
expect functionbar "function= is for notes, not for the bar 'minima'" "$(env "\\syl{a}{g'}\\syl[function=accent]{†}{minima}")"
expect partoutside "only works inside" '\utqpsalmpart{tenor}'
expect partvoice "there is no voice with the identifier 'x'" "$(env "\\psalmpart[voice=x]{tenor}\\syl{a}{g'}")"
warns flex "the flexa that ends at the note 'n' is not followed by a bar; write one with its sign, as in \\syl{†}{minima} ($root/build/warning-flex.tex:3)" "$(env "\\utqnote[part=flexa]{a'}\\utqnote[id=n,part=flexa]{g'}\\utqnote[part=tenor]{a'}\\scorebar{maior}" '[render=false]')"
warns mediant "the mediatio that ends at the note 'n' is not followed by a bar; write one with its sign, as in \\syl{*}{minor}" "$(env "\\psalmpart{mediatio}\\utqnote[id=n]{a'}")"
warns cadences "" "$(env "\\psalmpart{flexa}\\syl{a}{a' g'}\\key{1}\\scorebreak\\syl{†}{minima}\\psalmpart{mediatio}\\syl{a}{a'}\\scorebar{minor}\\psalmpart{terminatio}\\syl{a}{g'}")"
expect stray "text outside the uTqueanT commands" "$(env "\\syl{a}{g'} oops")"
expect bar "unknown bar type 'minim'" "$(env "\\syl{a}{g'}\\scorebar{minim}")"
expect stanza "points to stanza 3" "$(env "\\utqnote[id=n]{g'}\\utqsyllable[note=n]{a}\\utqbar[id=b]{maior}\\utqsyllable[bar=b,stanza=3]{*}")"
# meter and partial errors (mode=free and mode=measured, also with render=false)
expect meterfree "a meter can only be set when mode=measured" "$(env "\\meter{4/4}\\syl{a}{g'}" '[render=false]')"
expect meterstafffree "a meter can only be set when mode=measured" "$(env "\\utqstaff[meter=4/4]\\syl{a}{g'}" '[render=false]')"
expect partialfree "\\partial can only be used when mode=measured" "$(env "\\partial{4}\\syl{a}{g'}" '[render=false]')"
expect meterbad "invalid meter '4/3'" "$(env "\\meter{4/3}\\syl{a}{g'4}" '[mode=measured,render=false]')"
expect meterzero "invalid meter '0/4'" "$(env "\\utqmeter{0/4}\\syl{a}{g'4}" '[mode=measured,render=false]')"
expect meterhigh "invalid meter '100/4'" "$(env "\\utqstaff[meter=100/4]\\syl{a}{g'4}" '[mode=measured,render=false]')"
expect meteroutside "only works inside" '\utqmeter{4/4}'
expect partialoutside "only works inside" '\utqpartial{4}'
expect partialbad "cannot read the partial duration '3'" "$(env "\\meter{4/4}\\partial{3}\\syl{a}{g'4}" '[mode=measured,render=false]')"
expect partialnometer "\\partial requires an active meter" "$(env "\\partial{4}\\syl{a}{g'4}" '[mode=measured,render=false]')"
expect partialfull "shorter than one full measure" "$(env "\\meter{3/4}\\partial{2.}\\syl{a}{g'4}" '[mode=measured,render=false]')"
expect partiallate "\\partial must come before the first note or rest" "$(env "\\meter{4/4}\\syl{a}{g'4}\\partial{4}" '[mode=measured,render=false]')"
expect chordtwice "the chord '<g' g'>4' has the same note twice" "$(env "\\syl{a}{<g' g'>4}" '[mode=measured,render=false]')"
expect chordempty "the chord '< >4' has no notes" "$(env "\\utqnote{< >4}" '[mode=measured,render=false]')"
expect chordcluster "has three notes within a second" "$(env "\\utqnote{<g' ges' aes'>4}" '[mode=measured]')"
expect measuredmultistaff "two voices per staff" "$(env "\\utqstaff[id=a]\\utqstaff[id=b]\\utqvoice[id=v,staff=a]\\utqnote[voice=v]{g'4}" '[mode=measured]')"
expect threestaves "give group=organ to the other two, as in" "$(env "\\utqstaff[id=a]\\utqstaff[id=b]\\utqstaff[id=c]\\utqvoice[id=v,staff=a]\\utqnote[voice=v]{g'4}" '[mode=measured]')"
expect organgroup "unknown group 'piano' of a staff; the only one is group=organ" "$(env "\\utqstaff[group=piano]\\utqnote{g'4}" '[mode=measured,render=false]')"
expect organcount "last 2 chant notes, but the voice" "$(env "\\utqstaff\\utqnote[id=n1]{g'}\\utqnote[id=n2]{a'}\\scorebar[id=d]{minima}\\utqnote[id=n3]{g'}\\utqstaff[group=organ]\\utqnote{b*2}\\utqstaff[group=organ,clef=bass]\\utqnote{g*3}")"
expect organcountsign "needs a whole number of chant notes" "$(env "\\utqstaff\\utqnote[id=n1]{g'}\\utqnote[id=n2]{a'}\\scorebar[id=d]{minima}\\utqnote[id=n3]{g'}\\utqstaff[group=organ]\\utqnote{b*1/2}\\utqstaff[group=organ,clef=bass]\\utqnote{g*3}")"
expect organat "both begin at the chant note 'n2'" "$(env "\\utqstaff\\utqnote[id=n1]{g'}\\utqnote[id=n2]{a'}\\scorebar[id=d]{minima}\\utqnote[id=n3]{g'}\\utqstaff[group=organ]\\utqnote{b}\\utqnote[at=n2]{b}\\utqnote[at=n2]{b}\\utqstaff[group=organ,clef=bass]\\utqnote{g*3}")"
expect organhead "unknown head 'grey'" "$(env "\\utqstaff\\utqnote[id=n1]{g'}\\utqnote[id=n2]{a'}\\scorebar[id=d]{minima}\\utqnote[id=n3]{g'}\\utqstaff[group=organ]\\utqnote[head=grey]{b*3}\\utqstaff[group=organ,clef=bass]\\utqnote{g*3}")"
expect organties "accepts boolean values only" "$(env "\\utqstaff\\utqnote[id=n1]{g'}\\utqnote[id=n2]{a'}\\scorebar[id=d]{minima}\\utqnote[id=n3]{g'}\\utqstaff[group=organ]\\utqnote{b*3}\\utqstaff[group=organ,clef=bass]\\utqnote{g*3}" '[organ-ties=maybe]')"
expect organroom "organ-note-separation must be a non-negative number" "$(env "\\utqstaff\\utqnote[id=n1]{g'}\\utqnote[id=n2]{a'}\\scorebar[id=d]{minima}\\utqnote[id=n3]{g'}\\utqstaff[group=organ]\\utqnote{b*3}\\utqstaff[group=organ,clef=bass]\\utqnote{g*3}" '[organ-note-separation=wide]')"
expect organtieroom "organ-tie-separation must be a non-negative number" "$(env "\\utqstaff\\utqnote[id=n1]{g'}\\utqnote[id=n2]{a'}\\scorebar[id=d]{minima}\\utqnote[id=n3]{g'}\\utqstaff[group=organ]\\utqnote{b*3}\\utqstaff[group=organ,clef=bass]\\utqnote{g*3}" '[organ-tie-separation=-1]')"
warns organdivision "the minima 'd' is not the end of an organ note" "$(env "\\utqstaff\\utqnote[id=n1]{g'}\\utqnote[id=n2]{a'}\\scorebar[id=d]{minima}\\utqnote[id=n3]{g'}\\utqstaff[group=organ]\\utqnote{b*3}\\utqstaff[group=organ,clef=bass]\\utqnote{g*3}")"
warns organrest "or write two rests instead of one" "$(env "\\utqstaff\\utqnote[id=n1]{g'}\\utqnote[id=n2]{a'}\\scorebar[id=d]{minima}\\utqnote[id=n3]{g'}\\utqstaff[group=organ]\\utqnote{r*3}\\utqstaff[group=organ,clef=bass]\\utqnote{g*2}\\utqnote{g}")"
expect organbars "are different bars at one place" "$(env "\\utqstaff\\utqnote{g'4}\\utqnote{g'4}\\utqstaff[group=organ]\\utqnote{b4}\\utqbar{double}\\utqnote{b4}\\utqstaff[group=organ,clef=bass]\\utqnote{g4}\\utqbar{single}\\utqnote{g4}" '[mode=measured]')"
warns organheld "has no bar on the organ staves" "$(env "\\utqstaff\\utqnote{g'4}\\scorebar{minima}\\utqnote{g'4}\\utqstaff[group=organ]\\utqnote{b2}\\utqstaff[group=organ,clef=bass]\\utqnote{g2}" '[mode=measured]')"
expect organthree "a staff of the organ has one voice or two, and 'r' has more" "$(env "\\utqstaff[id=v]\\utqvoice[id=V,staff=v]\\utqstaff[id=r,group=organ]\\utqvoice[id=R,staff=r]\\utqvoice[id=Q,staff=r]\\utqvoice[id=P,staff=r]\\utqstaff[id=l,group=organ,clef=bass]\\utqvoice[id=L,staff=l]\\utqnote[voice=V]{g'4}\\utqnote[voice=R]{b4}\\utqnote[voice=Q]{b4}\\utqnote[voice=P]{b4}\\utqnote[voice=L]{g4}" '[mode=measured]')"
expect organtwofree "two voices on one staff of the organ are engraved only with mode=measured at present" "$(env "\\utqstaff[id=v]\\utqvoice[id=V,staff=v]\\utqstaff[id=r,group=organ]\\utqvoice[id=R,staff=r]\\utqvoice[id=Q,staff=r]\\utqstaff[id=l,group=organ,clef=bass]\\utqvoice[id=L,staff=l]\\utqnote[voice=V]{g'}\\utqnote[voice=R]{b}\\utqnote[voice=Q]{g}\\utqnote[voice=L]{g}")"
expect organsharedcluster "the chord 'q' has three notes within a second" "$(env "\\utqstaff[id=v]\\utqvoice[id=V,staff=v]\\utqstaff[id=r,group=organ]\\utqvoice[id=R,staff=r]\\utqvoice[id=Q,staff=r]\\utqstaff[id=l,group=organ,clef=bass]\\utqvoice[id=L,staff=l]\\utqnote[voice=V]{g'4}\\utqnote[voice=R]{<b d'>4}\\utqnote[voice=Q,id=q]{<ges g aes>4}\\utqnote[voice=L]{g4}" '[mode=measured]')"
expect organsharedbars "of the voice 'Q' are different bars" "$(env "\\utqstaff[id=v]\\utqvoice[id=V,staff=v]\\utqstaff[id=r,group=organ]\\utqvoice[id=R,staff=r]\\utqvoice[id=Q,staff=r]\\utqstaff[id=l,group=organ,clef=bass]\\utqvoice[id=L,staff=l]\\utqnote[voice=V]{g'4}\\utqnote[voice=V]{g'4}\\utqnote[voice=R]{b4}\\utqbar[voice=R]{double}\\utqnote[voice=R]{b4}\\utqnote[voice=Q]{g4}\\utqbar[voice=Q]{single}\\utqnote[voice=Q]{g4}\\utqnote[voice=L]{g2}" '[mode=measured]')"
expect hymnthree "one staff has at most two voices at present, and this score has 3" "$(env "\\utqstaff[id=s]\\utqvoice[id=S,staff=s]\\utqvoice[id=A,staff=s]\\utqvoice[id=T,staff=s]\\utqnote[voice=S]{g'4}\\utqnote[voice=A]{e'4}\\utqnote[voice=T]{c'4}" '[mode=measured]')"
expect hymnfree "two voices on one staff are engraved only with mode=measured at present" "$(env "\\utqstaff[id=s]\\utqvoice[id=S,staff=s]\\utqvoice[id=A,staff=s]\\utqnote[voice=S]{g'}\\utqnote[voice=A]{e'}")"
expect hymncluster "the chord 'c' has three notes within a second" "$(env "\\utqstaff[id=s]\\utqvoice[id=S,staff=s]\\utqvoice[id=A,staff=s]\\utqnote[voice=S,id=c]{<g' gis' a'>4}\\utqnote[voice=A]{<c' e'>4}" '[mode=measured]')"
expect hymnparenchord "an additional note in parentheses cannot be a chord yet" "$(env "\\utqstaff[id=s]\\utqvoice[id=S,staff=s]\\utqvoice[id=A,staff=s]\\utqnote[voice=S]{g'4}\\utqnote[voice=A,function=additional]{<c' e'>4}" '[mode=measured]')"
expect hymnbreak "would cut a note, rest or tuplet in voice 'A'" "$(env "\\utqstaff[id=s]\\utqvoice[id=S,staff=s]\\utqvoice[id=A,staff=s]\\utqnote[voice=S]{g'4}\\utqbreak[voice=S]\\utqnote[voice=S]{g'4}\\utqnote[voice=A]{e'2}" '[mode=measured]')"
expect hymnkey "both voices of staff 's' need the same key change" "$(env "\\utqstaff[id=s]\\utqvoice[id=S,staff=s]\\utqvoice[id=A,staff=s]\\utqnote[voice=S]{g'4}\\utqkey[voice=S]{1}\\utqnote[voice=S]{g'4}\\utqnote[voice=A]{e'4}\\utqnote[voice=A]{e'4}" '[mode=measured]')"
warns hymnplain "" "$(env "\\utqstaff[id=s]\\utqvoice[id=S,staff=s]\\utqvoice[id=A,staff=s]\\utqnote[voice=S]{g'4}\\utqnote[voice=A]{e'4}" '[mode=measured]')"
warns measuredoverflow "overflows the 1/1 measure" "$(env "\\meter{4/4}\\utqnote{c'2}\\utqnote{d'4}\\utqnote{e'2}\\utqnote{f'1}" '[mode=measured]')"
warns measuredmidbar "falls mid-measure" "$(env "\\meter{4/4}\\utqnote{c'2}\\scorebar{single}\\utqnote{d'1}" '[mode=measured]')"
# beaming errors (also with render=false)
expect autobeambad "Key 'utqueant/auto-beam' accepts boolean values only" "$(env "\\utqnote{g'8}" '[mode=measured,auto-beam=maybe,render=false]')"
expect beamfree "beam=g1 can only be used when mode=measured" "$(env "\\utqnote[beam=g1]{g'}" '[render=false]')"
expect beamrest "a rest cannot have beam=g1" "$(env "\\utqnote[beam=g1]{r8}" '[mode=measured,render=false]')"
expect beamrestnone "a rest cannot have beam=none" "$(env "\\utqnote[beam=none]{r8}" '[mode=measured,render=false]')"
expect beamquarter "only eighth notes and shorter" "$(env "\\utqnote[beam=g1]{g'4}" '[mode=measured,render=false]')"
expect beamhalf "only eighth notes and shorter" "$(env "\\utqnote[beam=none]{g'2}" '[mode=measured,render=false]')"
expect beamwhole "only eighth notes and shorter" "$(env "\\utqnote[beam=g1]{g'1}" '[mode=measured,render=false]')"
expect beamrecite "a reciting note cannot have beam=g1" "$(env "\\utqnote[role=recite,beam=g1]{g'8}" '[mode=measured,render=false]')"
expect beamspace "invalid beam='a b'" "$(env "\\utqnote[beam={a b}]{g'8}" '[mode=measured,render=false]')"
expect beambar "beam= is for notes, not for the bar 'single'" "$(env "\\utqnote{g'4}\\syl[beam=g1]{x}{single}" '[mode=measured,render=false]')"
# tie and measured slur errors (also with render=false)
expect tiefree "ties ('~') can only be used when mode=measured" "$(env "\\utqnote{g'~}\\utqnote{g'}" '[render=false]')"
expect tieoptfree "tie=true can only be used when mode=measured" "$(env "\\utqnote[tie=true]{g'}\\utqnote{g'}" '[render=false]')"
expect tierest "a rest cannot be tied" "$(env "\\utqnote{r4~}\\utqnote{g'4}" '[mode=measured,render=false]')"
expect tierestopt "a rest cannot have tie=true" "$(env "\\utqnote[tie=true]{r4}\\utqnote{g'4}" '[mode=measured,render=false]')"
expect tierecite "a reciting note cannot be tied" "$(env "\\utqnote[role=recite]{g'4~}\\utqnote{g'4}" '[mode=measured,render=false]')"
expect tiebar "tie= is for notes, not for the bar 'single'" "$(env "\\utqnote{g'4}\\syl[tie=true]{x}{single}" '[mode=measured,render=false]')"
expect tieend "has no following note" "$(env "\\utqnote{g'4~}" '[mode=measured,render=false]')"
expect tietorest "cannot connect to the rest" "$(env "\\utqnote{g'4~}\\utqnote{r4}" '[mode=measured,render=false]')"
expect tiepitch "connects notes of different pitches" "$(env "\\utqnote{g'4~}\\utqnote{a'4}" '[mode=measured,render=false]')"
expect tiealter "connects notes of different pitches" "$(env "\\utqnote{fis'4~}\\utqnote{f'4}" '[mode=measured,render=false]')"
expect tieoct "connects notes of different pitches" "$(env "\\utqnote{g'4~}\\utqnote{g''4}" '[mode=measured,render=false]')"
expect tiebad "invalid tie='up'" "$(env "\\utqnote[tie=up]{g'4}\\utqnote{g'4}" '[mode=measured,render=false]')"
expect tieconflict "conflicting tie syntax" "$(env "\\utqnote[tie=false]{g'4~}\\utqnote{g'4}" '[mode=measured,render=false]')"
expect tiedup "duplicate tie marker" "$(env "\\utqnote{g'4~~}\\utqnote{g'4}" '[mode=measured,render=false]')"
# ties of some notes of a chord
expect tieboth "'<c' e'~ g'>4~' has '~' inside and after the chord" "$(env "\\utqnote{<c' e'~ g'>4~}\\utqnote{<c' e' g'>4}" '[mode=measured,render=false]')"
expect tielost "the tie on e' in the chord 'a' finds no e' in 'b'" "$(env "\\utqnote[id=a]{<c' e'~ g'>4}\\utqnote[id=b]{<c' f' g'>4}" '[mode=measured,render=false]')"
expect tielostsyl "the tie on e' in the chord 'auto-3' finds no e' in 'auto-4'" "$(env "\\syl{a}{<c' e'~>4 <c' f'>4}" '[mode=measured,render=false]')"
expect tienone "the tie from 'a' to 'b' finds no note that both have" "$(env "\\utqnote[id=a]{<c' e'>4~}\\utqnote[id=b]{<d' f'>4}" '[mode=measured,render=false]')"
expect tiesideinside "tie=above is the same as '~' after the chord, which cannot be combined with '~' inside it" "$(env "\\utqnote[tie=above]{<c' e'~>4}\\utqnote{<c' e'>4}" '[mode=measured,render=false]')"
expect tielostchant "the tie on d' in the chord 'a' finds no d' in 'b'" "$(env "\\utqstaff\\utqnote{g'}\\utqnote{g'}\\utqstaff[group=organ]\\utqnote[id=a]{<b d'~>}\\utqnote[id=b]{<c' e'>}\\utqstaff[group=organ,clef=bass]\\utqnote{g*2}" '[render=false]')"
warns tiesome "" "$(env "\\syl{a}{<c' e'~ g'>4 <d' e' g'>4~} \\syl{b}{<d' g'>4~ d'4}" '[mode=measured]')"
expect slurfree "slur markers '(' and ')' can only be used when mode=measured" "$(env "\\utqnote{g'(}\\utqnote{a')}" '[render=false]')"
expect slurcmdfree "\\utqslur can only be used when mode=measured" "$(env "\\utqnote[id=a]{g'}\\utqnote[id=b]{a'}\\utqslur[from=a,to=b]" '[render=false]')"
expect sluroutside "only works inside" '\utqslur[from=a,to=b]'
expect slurrest "a rest cannot have a slur marker" "$(env "\\utqnote{r4(}\\utqnote{g'4)}" '[mode=measured,render=false]')"
expect slurunclosed "unclosed slur '('" "$(env "\\utqnote{g'4(}\\utqnote{a'4}" '[mode=measured,render=false]')"
expect slurunmatched "unmatched slur ')'" "$(env "\\utqnote{g'4)}" '[mode=measured,render=false]')"
expect slurnested "nested slur '('" "$(env "\\utqnote{g'4(}\\utqnote{a'4(}\\utqnote{b'4)}" '[mode=measured,render=false]')"
expect slursingle "cannot start and end on the same note" "$(env "\\utqnote{g'4()}" '[mode=measured,render=false]')"
expect slurnofrom "the slur needs from=" "$(env "\\utqnote[id=a]{g'4}\\utqslur[to=a]" '[mode=measured,render=false]')"
expect slurnoto "the slur needs to=" "$(env "\\utqnote[id=a]{g'4}\\utqslur[from=a]" '[mode=measured,render=false]')"
expect slurfrombar "is a bar, not a note" "$(env "\\utqnote[id=a]{g'4}\\utqbar[id=b]{single}\\utqnote[id=c]{a'4}\\utqslur[from=b,to=c]" '[mode=measured,render=false]')"
expect slurtorest "cannot end on the rest" "$(env "\\utqnote[id=a]{g'4}\\utqnote[id=r]{r4}\\utqslur[from=a,to=r]" '[mode=measured,render=false]')"
expect slurorder "must follow its start note" "$(env "\\utqnote[id=a]{g'4}\\utqnote[id=b]{a'4}\\utqslur[from=b,to=a]" '[mode=measured,render=false]')"
expect slursame "must follow its start note" "$(env "\\utqnote[id=a]{g'4}\\utqslur[from=a,to=a]" '[mode=measured,render=false]')"
expect slurside "unknown slur side 'left'" "$(env "\\utqnote[id=a]{g'4}\\utqnote[id=b]{a'4}\\utqslur[from=a,to=b,side=left]" '[mode=measured,render=false]')"
expect slurvoices "crosses voices" "$(env "\\utqstaff[id=s]\\utqvoice[id=v1,staff=s]\\utqnote[id=a]{g'4}\\utqvoice[id=v2,staff=s]\\utqnote[id=b]{a'4}\\utqslur[from=a,to=b]" '[mode=measured,render=false]')"
expect tuplefree "can only be used when mode=measured" "$(env "\\tuplet{3/2}{\\utqnote{c'}\\utqnote{d'}}" '[render=false]')"
expect tupleratio "invalid tuplet ratio" "$(env "\\utqtuplet{3/0}{\\utqnote{c'8}\\utqnote{d'8}}" '[mode=measured,render=false]')"
expect tupleempty "a tuplet needs at least two" "$(env "\\tuplet{3/2}{}" '[mode=measured,render=false]')"
expect tuplesingle "a tuplet needs at least two" "$(env "\\tuplet{3/2}{\\utqnote{c'8}}" '[mode=measured,render=false]')"
expect tuplenested "nested tuplets" "$(env "\\tuplet{3/2}{\\tuplet{3/2}{\\syl{a}{c'8 d' e'}}}" '[mode=measured,render=false]')"
expect tuplebreak "line break is not allowed inside a tuplet" "$(env "\\tuplet{3/2}{\\utqnote{c'8}\\scorebreak\\utqnote{d'4}}" '[mode=measured,render=false]')"
expect tuplerecite "a tuplet cannot contain a reciting note" "$(env "\\tuplet{3/2}{\\utqnote[role=recite]{c'8}\\utqnote{d'4}}" '[mode=measured,render=false]')"
expect tuplevoices "a tuplet cannot cross voices" "$(env "\\utqstaff[id=s]\\utqvoice[id=v1,staff=s]\\utqvoice[id=v2,staff=s]\\tuplet{3/2}{\\utqnote[voice=v1]{c'8}\\utqnote[voice=v2]{d'4}}" '[mode=measured,render=false]')"
expect outside "only works inside" "\\utqnote{g'}"
expect wide "needs" "\\begin{minipage}{5mm}$(env "\\syl{a}{g'}")\\end{minipage}"
expect tuplewide "staff spaces, but the line has" "\\begin{minipage}{28mm}$(env "\\tuplet{9/8}{\\syl{a}{c'8 d' e' f' g' a' b' c'' d''}}" '[mode=measured]')\\end{minipage}"
# the first line has a note, and not only the bar that begins the score
expect firstbar "staff spaces, but the line has" "\\begin{minipage}{19mm}$(env "\\scorebar{maior}\\syl{strengths}{g'}\\syl{a}{g'}")\\end{minipage}"
expect barkey "utqueant/scorebar/lyric' is unknown" "$(env "\\syl{a}{g'}\\scorebar[lyric=x]{maior}")"
expect stanzazero "'0' is not a stanza number" "$(env "\\syl{a}{g'}\\utqbar[id=b]{maior}\\utqsyllable[bar=b,stanza=0]{*}")"
# the forms before the signs were syllables: the message has the new form
expect lyricskey "its bar as \\syl{...}{bar type}" "$(env "\\syl{a}{g'}\\scorebar[lyrics=*]{maior}")"
expect stanzakey "its bar as \\syl{...}{bar type}" "$(env "\\syl{a}{g'}\\scorebar[lyrics-2=*]{maior}")"
expect lyricsline "is written as \\syl{...}{maior} or \\utqsyllable[bar=...]{...}" "$(env "\\syl{a}{g'}\\utqbar[id=b]{maior}\\utqmark[bar=b,side=lyrics-line(1)]{x}")"
# a dagger or a star in a mark, whatever draws it, and also with render=false
sign="cannot be in a mark: it belongs to the lyrics, below the staff; write \\syl{"
expect signabove "the sign '†' $sign†}{minima}" "$(env "\\syl{a}{g'}\\scorebar[above=†]{minima}")"
expect signbelow "the sign '*' $sign*}{minima}" "$(env "\\syl{a}{g'}\\scorebar[below=*]{minima}" '[sign-font=text,render=false]')"
expect signmark "the sign '*' $sign...}{maior}" "$(env "\\syl{a}{g'}\\utqbar[id=b]{maior}\\utqmark[bar=b]{* ij.}")"
expect signcommand "the sign '†' $sign†}{maior}" "$(env "\\syl{a}{g'}\\scorebar[above=\\utqsign{dagger}]{maior}")"
expect signcommandtext "the sign '*' $sign...}{maior}" "$(env "\\syl{a}{g'}\\scorebar[below={Fine \\textit{\\utqsign{star}}}]{maior}" '[sign-font=text]')"
expect signcommandbeside "the sign '*' $sign...}{maior}" "$(env "\\syl{a}{g'}\\scorebar[above={\\utqsign{star} ij.}]{maior}")"
# such a sign ends the word before it
expect signword "the sign '†' ends a word, but the syllable 'mi-' before it in stanza 1 ends with a hyphen" "$(env "\\syl{mi-}{a'}\\syl{†}{minima}\\syl{ne}{g'}" '[render=false]')"
expect signwordtext "the sign '*' ends a word, but the syllable 'mi-' before it in stanza 1 ends with a hyphen" "$(env "\\syl{mi-}{a'}\\syl{\\utqsign{star} ij.}{minima}\\syl{ne}{g'}" '[sign-font=text]')"
expect signmelisma "the syllable 'a' before it in stanza 1 goes on after the bar, to the note 'm'" "$(env "\\utqnote[id=n]{g'}\\syl{†}{minima}\\utqnote[id=m]{g'}\\utqsyllable[note=n,last=m]{a}")"
# under a note, and inside a word under a bar
sign="cannot be in the syllable of a note: it belongs to a bar; write \\syl{"
expect signnote "the sign '*' $sign*}{minima}" "$(env "\\syl{* Tecum}{a'}")"
expect signnotehyphen "the sign '†' $sign†}{minima}" "$(env "\\syl{Dó†-}{g'}\\syl{mi}{g'}" '[render=false]')"
expect signnotelinked "the sign '†' $sign†}{minima}" "$(env "\\utqnote[id=n]{g'}\\utqsyllable[note=n]{Dó\\textit{†}mi}" '[sign-font=text]')"
sign="is inside a word in the text under the bar"
expect signinside "the sign '†' $sign" "$(env "\\syl{a}{g'}\\syl{Dó†mi}{minima}")"
expect signinsidecommand "the sign '*' $sign" "$(env "\\syl{a}{g'}\\syl{a † b\\utqsign{star}c}{maior}")"
expect signinsideletters "the sign '*' $sign" "$(env "\\syl{a}{g'}\\syl{effi*ffo}{minima}")"
expect signinsidehyphen "the sign '†' $sign" "$(env "\\syl{a}{g'}\\syl{Dó-†}{minima}" '[sign-font=text]')"
warns signoutside "" "$(env "\\syl{\\mbox{*} a}{g'}\\syl{ij.†}{minima}\\syl{a}{g'}\\syl{a† b †c (*) *†}{maior}\\syl{a}{g'}\\syl{a\\mbox{†}b}{minor}")"
warns boxedword "" "$(env "\\syl{mi-}{a'}\\syl{\\mbox{†}}{minima}\\syl{ne}{g'}\\scorebar[above=\\mbox{*},below=x \\mbox{†}]{maior}")"
warns crossword "" "$(env "\\syl{mi-}{a'}\\syl{✠}{minima}\\syl{ne}{g'}\\scorebar[above=✠ a]{maior}")"
# texts under bars
expect bothlinks "has both note= and bar=" "$(env "\\utqnote[id=n]{g'}\\utqbar[id=b]{maior}\\utqsyllable[note=n,bar=b]{*}")"
expect barlast "last= is for a syllable with note=" "$(env "\\utqnote[id=n]{g'}\\utqbar[id=b]{maior}\\utqsyllable[bar=b,last=n]{*}")"
expect bartwice "already has a text in stanza 1" "$(env "\\syl{a}{g'}\\syl[id=b]{†}{maior}\\utqsyllable[bar=b]{*}")"
expect barrole "role= is for notes, not for the bar 'maior'" "$(env "\\syl{a}{g'}\\syl[role=recite]{†}{maior}")"
expect sylid "names a bar, and 'g'' is not a bar type" "$(env "\\syl[id=x]{a}{g'}")"
expect syltype "and 'minma' is not a bar type" "$(env "\\syl{a}{g'}\\syl{†}{minma}")"
expect newbarnotes "cannot be called 'fis', because that can be read as notes" '\utqnewbar{fis}{base=maior}'
expect newbarquilisma "cannot be called 'aw', because that can be read as notes" '\utqnewbar{aw}{base=maior}'
expect chord "chords are not supported yet when mode=free" "$(env "\\syl{a}{<g' a'>}")"
expect nonote "the syllable needs note=" "$(env "\\utqnote{g'}\\utqsyllable{a}")"
expect nobar "the mark needs bar=" "$(env "\\syl{a}{g'}\\scorebar{maior}\\utqmark{x}")"
expect empty "the score has no notes" "$(env '')"
# render=false checks the same values
expect align "unknown alignment 'centre'" "$(env "\\syl{a}{g'}\\scorebar[above=x,align=centre]{maior}" '[render=false]')"
expect dominican "dominican(9) does not exist" "$(env "\\syl{a}{g'}\\scorebar{dominican(9)}" '[render=false]')"
expect stroke "has no stroke 2" "$(env "\\syl{a}{g'4}\\scorebar[above=x,align=stroke(2)]{single}" '[render=false,mode=measured]')"
expect strokes "needs a number in 'strokes', not 'two'" '\utqnewbar{odd}{strokes=two}'
expect style "unknown style 'dashed'" '\utqnewbar{odd}{style=dashed}'
expect silent "the score has no notes" "$(env '\utqstaff[id=a]\utqvoice[id=v]')"
expect repeatstrokes "cannot change the strokes of a repeat bar" '\utqnewbar{odd}{base=repeat-both,strokes=1}'
keyrange="the key must be a whole number from -7 (seven flats) to 7 (seven sharps), not"
expect keyhigh "$keyrange '8'" "$(env "\\key{8}\\syl{a}{g'}")"
expect keyword "$keyrange 'd-major'" "$(env "\\utqstaff[key=d-major]\\syl{a}{g'}" '[render=false]')"
expect keyhalf "$keyrange '1.5'" "$(env "\\utqkey{1.5}\\syl{a}{g'}" '[render=false]')"
expect changekey "$keyrange '9'" "$(env "\\syl{a}{g'}\\key{9}\\syl{a}{g'}" '[render=false]')"
expect changeclef "unknown clef 'soprano'" "$(env "\\syl{a}{g'}\\clef{soprano}\\syl{a}{g'}" '[render=false]')"
expect changeid "identifier 'n' is already used" "$(env "\\utqnote[id=n]{g'}\\utqclef[id=n]{bass}\\utqnote{g}")"
expect changevoice "there is no voice with the identifier 'x'" "$(env "\\syl{a}{g'}\\utqkey[voice=x]{1}\\syl{a}{g'}")"
expect changestaff "already has notes in the voice 'v'" "$(env "\\utqstaff[id=s]\\utqvoice[id=v,staff=s]\\syl{a}{g'}\\utqvoice[id=w,staff=s]\\clef{bass}\\syl{a}{g'}" '[render=false]')"
expect changeoutside "only works inside" '\utqclef[id=x]{bass}'
expect changewide "needs" "\\begin{minipage}{24mm}$(env "\\syl{a}{g'}\\key{7}\\syl{a}{gis'}")\\end{minipage}"
expect keystaff "has a key signature, but no voice uses it" "$(env "\\syl{a}{g'}\\utqstaff[key=2]")"
expect keyoutside "only works inside" '\utqkey{2}'
expect keywide "needs" "\\begin{minipage}{20mm}$(env "\\key{7}\\syl{a}{gis'}")\\end{minipage}"
expect breakjustify "justify= must be true or false in a line break, not 'maybe'" "$(env "\\syl{a}{g'}\\scorebreak[justify=maybe]\\syl{a}{g'}" '[render=false]')"
expect breakkey "The key 'utqueant/break/note' is unknown" "$(env "\\syl{a}{g'}\\scorebreak[note=x]\\syl{a}{g'}")"
expect breakoutside "only works inside" '\utqbreak'
expect breakwide "needs" "\\begin{minipage}{20mm}$(env "\\syl{a}{g'}\\scorebreak\\syl{aaaaaaaaaaaaaaaa}{g'}")\\end{minipage}"
expect neumestart "the separator '/' needs a note before it" "$(env "\\syl{a}{/ g'}")"
expect neumeend "the separator '/' needs a note after it" "$(env "\\syl{a}{g' /}" '[render=false]')"
expect neumedouble "two separators '/' without a note between them" "$(env "\\syl{a}{g' // a'}" '[render=false]')"
expect neumechord "cannot be inside the chord '<g' / b'>'" "$(env "\\syl{a}{<g' / b'>}" '[render=false]')"
expect neumeapart "the notes of the neume 'x' are not consecutive" "$(env "\\utqnote[neume=x]{g'}\\utqnote{g'}\\utqnote[neume=x]{g'}" '[render=false]')"
expect neumevoice "the neume 'x' belongs to the voice 'v', not to 'w'" "$(env "\\utqvoice[id=v]\\utqnote[neume=x]{g'}\\utqvoice[id=w]\\utqnote[neume=x]{g'}" '[render=false]')"
expect neumesyllable "the neume 'x' crosses a syllable" "$(env "\\utqnote[id=a,neume=x]{g'}\\utqnote[id=b,neume=x]{g'}\\utqsyllable[note=a]{a}\\utqsyllable[note=b]{a}" '[render=false]')"
expect neumelast "comes after the last note of the syllable in stanza 1" "$(env "\\utqnote[id=a,neume=x]{g'}\\utqnote[neume=x]{g'}\\utqsyllable[note=a]{a}")"
expect barpaddingnegative "bar-text-padding must be a non-negative number, not '-0.1'" "$(env "\\syl{a}{g'}" '[bar-text-padding=-0.1,render=false]')"
expect barpaddingunit "bar-text-padding must be a non-negative number, not '1pt'" "$(env "\\syl{a}{g'}" '[bar-text-padding=1pt]')"
expect bardistancenegative "bar-text-distance must be a non-negative number, not '-1'" "$(env "\\syl{a}{g'}" '[bar-text-distance=-1,render=false]')"
expect bardistanceunit "bar-text-distance must be a non-negative number, not '2pt'" "$(env "\\syl{a}{g'}" '[bar-text-distance=2pt]')"
for option in bar-note-separation bar-distance-before bar-distance-after; do
  for value in -1 2pt nan; do
    expect "$option$value" "$option must be a non-negative number, not '$value'" "$(env "\\syl{a}{g'4}" "[mode=measured,$option=$value]")"
  done
  expect "setup-$option" "$option must be a non-negative number, not '-1'" "\\utqsetup{$option=-1}$(env "\\syl{a}{g'4}" '[mode=measured,render=false]')"
done
for value in -1 2pt; do
  expect "setup-bardistance$value" "bar-text-distance must be a non-negative number, not '$value'" "\\utqsetup{bar-text-distance=$value}$(env "\\syl{a}{g'}")"
  expect "setup-barpadding$value" "bar-text-padding must be a non-negative number, not '$value'" "\\utqsetup{bar-text-padding=$value}$(env "\\syl{a}{g'}")"
done
for pair in system-sign=arrow system-line=thick repeat-lyrics=some mensurstrich-hides-bars=few voice-seconds=left; do
  expect "${pair%=*}" "${pair%=*}" "$(env "\\syl{a}{g'}" "[$pair]")"
  expect "setup-${pair%=*}" "${pair%=*}" "\\utqsetup{$pair}$(env "\\syl{a}{g'}")"
done
expect systemskip "Missing number" "$(env "\\syl{a}{g'}" '[system-skip=wide]')"
choir="\\utqstaff[id=a]\\utqstaff[id=b]\\utqstaff[id=c]\\utqstaff[id=d]\\utqvoice[id=S,staff=a]\\utqvoice[id=A,staff=b]\\utqvoice[id=T,staff=c]\\utqvoice[id=B,staff=d]\\utqnote[id=n,voice=S]{g'4}\\utqnote[id=o,voice=S]{a'4}\\utqsyllable[note=n]{A-}\\utqsyllable[note=o]{men}"
warns copyrhythm "the lyrics of the voice 'S' are not repeated under the voice 'A': it has no note that starts with the syllable 'men' of stanza 1, at 1/4" "$(env "$choir\\utqnote[voice=A]{g'2}" '[mode=measured]')"
warns copystanza "it has no note that starts with the syllable 'Deus' of stanza 2, at 1/2" "$(env "$choir\\utqnote[id=p,voice=S]{b'4}\\utqsyllable[note=n,stanza=2]{laus}\\utqsyllable[note=p,stanza=2]{Deus}\\utqnote[voice=A]{g'4}\\utqnote[voice=A]{g'4}\\utqnote[voice=A]{r4}\\utqnote[voice=A]{g'4}" '[mode=measured]')"
warns copyoff "" "$(env "$choir\\utqnote[voice=A]{g'2}" '[mode=measured,repeat-lyrics=false]')"
warns copyfits "" "$(env "$choir\\utqnote[voice=A]{g'4}\\utqnote[voice=A]{g'4}" '[mode=measured]')"
warns copyseveral "several voices have lyrics of their own" "$(env "$choir\\utqnote[id=p,voice=A]{g'2}\\utqsyllable[note=p]{O}" '[mode=measured,repeat-lyrics=true]')"
expect melismagroups "melisma-groups must be a whole number from 2, not '1'" "$(env "\\syl{a}{g'}" '[melisma-groups=1,render=false]')"
expect melismaword "melisma-groups must be a whole number from 2, not 'three'" "$(env "\\syl{a}{g'}" '[melisma-groups=three]')"
expect melismaslur "Key 'utqueant/melisma-slur' accepts only a fixed set" "$(env "\\syl{a}{g'}" '[melisma-slur=left]')"
warns melismameasured "" "$(env "\\syl{a}{g'4 / a' / g'}" '[mode=measured]')"
warns keywide "" "\\begin{minipage}{20mm}$(env "\\syl{a}{gis'}")\\end{minipage}"
warns keyplace "at the fixed place pitch(1) touches the key signature" "$(env "\\key{7}\\syl{a}{gis'}\\scorebar[above=not the clef,place=pitch(1)]{maior}\\syl{a}{gis'}")"
warns changeplace "at the fixed place pitch(1) touches a clef change" "$(env "\\syl{a}{c'}\\clef{bass}\\scorebar[above=wide mark,place=pitch(1)]{maior}\\syl{a}{c}")"
warns changelast "" "$(env "\\syl{a}{g'}\\clef{bass}\\clef{treble}\\key{0}\\syl{a}{g'}\\key{1}")"
warns wide "but the line has" "\\begin{minipage}{30mm}$(env "\\syl{a}{g'}\\scorebar[above=A mark that is much wider than this line]{maior}\\syl{a}{g'}")\\end{minipage}"
warns left "" "$(env "\\syl{a}{g'}\\scorebar[above=A mark much wider than this]{maior}\\syl{a}{g'}")"
warns pitch "at the fixed place pitch(3) touches" "$(env "\\syl{a}{g'}\\syl{a}{g'}\\scorebar[above=wide mark,place=pitch(3)]{maior}\\syl{a}{bes''}")"
warns slur "at the fixed place pitch(3) touches a slur" "$(env "\\syl{a}{g'}\\syl{a}{g'}\\scorebar[above=wide mark,place=pitch(3)]{maior}\\syl{a}{d'' f''}")"
warns noslur "" "$(env "\\syl{a}{g'}\\syl{a}{g'}\\scorebar[above=wide mark,place=pitch(3)]{maior}\\syl{a}{d'' f''}" '[neume-style=spacing]')"
phrase="\\utqnote[id=a,neume=a]{d'}\\utqnote[neume=b]{d'}\\utqbar[id=x]{maior}\\utqmark[bar=x,side=below,place=pitch(-5)]{wide mark}\\utqnote[id=c,neume=c]{d'}\\utqsyllable[note=a,last=c]{a}"
expect sign "there is no sign called 'flex'" '\utqsign{flex}'
expect signfont "accepts only a fixed set of choices" '\utqsetup{sign-font=gregorian}'
warns phrase "at the fixed place pitch(-5) touches a phrasing slur" "$(env "$phrase")"
warns nophrase "" "$(env "$phrase" '[melisma-slur=none]')"
warns stafftop "" "$(env "\\syl{a}{g' a'}\\scorebar[above=x,place=staff-top]{minima}\\syl{a}{g'}")"
warns stafftopslur "at the fixed place staff-top touches a slur" "$(env "\\syl{a}{g'}\\syl{a}{g'}\\scorebar[above=wide mark,place=staff-top]{maior}\\syl{a}{d'' f''}")"
warns none "" "$(env "\\syl{a}{g'}\\syl{a}{g'}\\scorebar[above=wide mark]{maior}\\syl{a}{bes''}")"
warns base "" "\\utqnewbar{mine}{base=dominican(1)}$(env "\\syl{a}{g'}\\scorebar{mine}")"
warns breaks "" "$(env "\\syl{a}{g'}\\scorebreak\\scorebar{maior}\\scorebreak\\syl{a}{g'}")"
warns breakfirst "the line break 'b' has no effect: there is no note before it" "$(env "\\scorebreak[id=b]\\syl{a}{g'}")"
warns breaklast "the line break 'b' has no effect: there is no note after it" "$(env "\\syl{a}{g'}\\scorebar{maior}\\scorebreak[id=b]" '[render=false]')"
warns repeats "" "$(env "\\syl{a}{g'}\\scorebar{repeat-end}\\syl{a}{g'}\\scorebar{repeat-both}\\syl{a}{g'}\\scorebar[above=x,affinity=start]{repeat-end}")"
warns repeatopen "the repeat that starts at the bar 'b' has no end" "$(env "\\scorebar[id=b]{repeat-start}\\syl{a}{g'}" '[render=false]')"
warns repeatempty "the bar 'b' ends a repeat without any notes" "$(env "\\scorebar[id=b]{repeat-both}\\syl{a}{g'}\\scorebar{repeat-end}")"
warns repeatdots "at the fixed place pitch(-0.2) touches a repeat dot" "$(env "\\utqnewbar{low}{base=repeat-end,from=-2,to=-1}\\syl{a}{g'}\\scorebar[above=wide mark,place=pitch(-0.2)]{low}")"
# reciting notes
expect recitenote "Key 'utqueant/recite-note' accepts only a fixed set" "$(env "\\syl{a}{g'}" '[recite-note=whole]')"
expect recitewide "needs" "\\begin{minipage}{40mm}$(env "\\syl[role=recite]{a mmmmmmmmmmmmmmmmmmmmmmmmmmmmm a}{g'}")\\end{minipage}"
expect recitesign "needs" "\\begin{minipage}{30mm}$(env "\\syl[role=recite]{V/. mmmmmmmmm a}{g'}")\\end{minipage}"
warns recitelong "" "\\begin{minipage}{40mm}$(env "\\syl[role=recite]{a mmmmmm mmmm mmmmm mmmm a}{g'}" '[recite-note=breve-wide]')\\end{minipage}"
warns recitelongfilled "" "\\begin{minipage}{40mm}$(env "\\syl[role=recite]{a mmmmmm mmmm mmmmm mmmm a}{g'}" '[recite-note=breve-wide-filled]')\\end{minipage}"
recited="\\syl[role=recite]{mmmm mmmm}{e'''}\\scorebar[above=mmmmmmm,place=pitch(4)]{minor}\\syl{a}{g'}"
warns recitemark "at the fixed place pitch(4) touches a note" "$(env "$recited" '[recite-note=breve-wide]')"
warns recitemarkfilled "at the fixed place pitch(4) touches a note" "$(env "$recited" '[recite-note=breve-wide-filled]')"
warns recitebreve "" "$(env "$recited" '[recite-note=breve]')"
# additional notes, accent signs, accented groups and part names
expect addnotes "Key 'utqueant/additional-notes' accepts only a fixed set" "$(env "\\syl{a}{g'}" '[additional-notes=hollow]')"
expect addsize "Key 'utqueant/additional-size' accepts only a fixed set" "$(env "\\syl{a}{g'}" '[additional-size=tiny]')"
expect accentsigns "Key 'utqueant/accent-signs' accepts boolean values only" "$(env "\\syl{a}{g'}" '[accent-signs=yes]')"
expect partnames "Key 'utqueant/part-names' accepts boolean values only" "$(env "\\syl{a}{g'}" '[part-names=maybe]')"
expect custosbool "Key 'utqueant/custos' accepts boolean values only" "$(env "\\syl{a}{g'}" '[custos=maybe]')"
expect extenderbool "Key 'utqueant/melisma-extender' accepts boolean values only" "$(env "\\syl{a}{g'}" '[melisma-extender=never]')"
expect lyrictie "Key 'utqueant/lyric-tie' accepts only a fixed set" "$(env "\\syl{a}{g'}" '[lyric-tie=wave]')"
expect agapart "the notes of the accent-group 'x' are not consecutive" "$(env "\\utqnote[accent-group=x]{g'}\\utqnote{a'}\\utqnote[accent-group=x]{b'}" '[render=false]')"
expect agbar "the notes of the accent-group 'x' are not consecutive" "$(env "\\utqnote[accent-group=x]{g'}\\scorebar{minima}\\utqnote[accent-group=x]{a'}" '[render=false]')"
expect agvoice "the accent-group 'x' belongs to the voice 'v', not to 'w'" "$(env "\\utqvoice[id=v]\\utqnote[accent-group=x]{g'}\\utqvoice[id=w]\\utqnote[accent-group=x]{a'}" '[render=false]')"
expect agpart "the notes of the accent-group 'x' must belong to the same part" "$(env "\\utqnote[part=tenor,accent-group=x]{g'}\\utqnote[part=mediatio,accent-group=x]{a'}" '[render=false]')"
expect agpartnone "the notes of the accent-group 'x' must belong to the same part" "$(env "\\utqnote[part=mediatio,accent-group=x]{g'}\\utqnote[accent-group=x]{a'}" '[render=false]')"
expect agsingle "the accent-group 'solo' has only one note" "$(env "\\utqnote[accent-group=solo]{g'}" '[render=false]')"
expect agrest "a rest cannot belong to an accent-group" "$(env "\\utqnote[accent-group=x]{r4}" '[mode=measured,render=false]')"
expect agbarshorthand "accent-group= is for notes, not for the bar 'minima'" "$(env "\\syl{a}{g'}\\syl[accent-group=x]{†}{minima}" '[render=false]')"
# psalm tones and pointed verses
expect toneempty "A psalm tone name cannot be empty" '\utqdefinetonus{}{\syl{a}{g'\''}}'
expect toneblank "A psalm tone name cannot be empty" '\utqdefinetonus{   }{\syl{a}{g'\''}}'
expect tonecallblank "A psalm tone name cannot be empty" '\utqtonus{  }'
expect toneduplicate "The psalm tone 'dup' already exists" '\utqdefinetonus{dup}{\syl{a}{g'\''}}\utqdefinetonus{dup}{\syl{b}{a'\''}}'
expect toneunknown "There is no psalm tone called 'nope'" '\utqtonus{nope}'
expect versestoneunknown "There is no psalm tone called 'nope'" '\begin{utqverses}[tonus=nope]\end{utqverses}'
expect versesoldtone "The key 'utqueant/verses/tone' is unknown" '\begin{utqverses}[tone=nope]\end{utqverses}'
expect versesoldtoneopts "The key 'utqueant/verses/tone-options' is unknown" '\begin{utqverses}[tone-options={}]\end{utqverses}'
expect oldmacro "Undefined control sequence" '\utqueantsetup{}'
expect oldverses "Environment utqueantverses undefined" '\begin{utqueantverses}\end{utqueantverses}'
expect verseoutside "utqverses environment." '\utqverse{a}'
expect accentoutside "utqverses environment." '\utqaccent{a}'
expect prepoutside "utqverses environment." '\utqprep{a}'
expect flexoutside "utqverses environment." '\utqflexa'
expect mediantoutside "utqverses environment." '\utqmediatio'
expect versestartzero "start= must be a whole number from 1, not '0'" '\begin{utqverses}[start=0]\end{utqverses}'
expect versestartneg "start= must be a whole number from 1, not '-2'" '\begin{utqverses}[start=-2]\end{utqverses}'
expect versestartword "start= must be a whole number from 1, not 'abc'" '\begin{utqverses}[start=abc]\end{utqverses}'
expect versestartfloat "start= must be a whole number from 1, not '1.5'" '\begin{utqverses}[start=1.5]\end{utqverses}'
expect versenumbers "Key 'utqueant/verses/numbers' accepts boolean values only" '\begin{utqverses}[numbers=maybe]\end{utqverses}'
expect verseskey "The key 'utqueant/verses/bogus' is unknown" '\begin{utqverses}[bogus=1]\end{utqverses}'
expect versekey "The key 'utqueant/verse/bogus' is unknown" '\begin{utqverses}\psalmverse[bogus=1]{a}\end{utqverses}'
expect versesignfont "Key 'utqueant/verses/sign-font' accepts only a fixed set" '\begin{utqverses}[sign-font=gregorian]\end{utqverses}'
expect versesnested "utqverses environment cannot contain another" '\begin{utqverses}\begin{utqverses}\end{utqverses}\end{utqverses}'
expect versesinscore "utqverses environment cannot be used inside" "$(env '\begin{utqverses}\end{utqverses}')"
# chord symbols
expect chordoutside "only works inside" '\utqchord{C}'
expect symbolempty "the chord symbol is empty; for a passage without harmony, write \\chord{N.C.} ($root/build/error-symbolempty.tex:3)" "$(env "\\chord{ }\\syl{a}{g'}")"
expect symboltwice "the chord symbols 'F#m' and 'G7' are for the same note; write the note twice, with a tie if it sounds once" "$(env "\\chord{F#m}\\chord{G7}\\syl{a}{g'}" '[render=false]')"
expect chordtaken "the note 'n' already has the chord symbol 'C'" "$(env "\\chord{C}\\utqnote[id=n]{g'}\\utqchord[note=n]{G7}")"
expect chordlost "no note follows the chord symbol 'Bb7M' in its voice; write it before its note, or name the note or the voice, as in \\utqchord[note=...]{Bb7M}" "$(env "\\syl{a}{g'}\\chord{Bb7M}")"
expect chordnote "there is no note with the identifier 'x'" "$(env "\\utqchord[note=x]{C}\\syl{a}{g'}")"
expect chordvoice "there is no voice with the identifier 'x'" "$(env "\\utqchord[voice=x]{C}\\syl{a}{g'}")"
expect chordkey "utqueant/chord/id' is unknown" "$(env "\\utqchord[id=x]{C}\\syl{a}{g'}")"
expect chordsametime "the chord symbol 'G' of the note 'b' is at the same time as 'C' of the note 'a', in voice 'v'" "$(env "\\utqstaff\\utqvoice[id=v]\\chord{C}\\utqnote[id=a]{g'4}\\utqstaff\\utqvoice[id=w]\\chord{G}\\utqnote[id=b]{g'4}" '[mode=measured,render=false]')"
expect chordstyle "Key 'utqueant/chord-symbol-style' accepts only a fixed set" "$(env "\\syl{a}{g'}" '[chord-symbol-style=jazz]')"
expect chordsize "chord-symbol-size must be a positive number, not '0'" "$(env "\\chord{C}\\syl{a}{g'}" '[chord-symbol-size=0]')"
expect chorddistance "chord-symbol-distance must be a non-negative number, not '2pt'" "$(env "\\syl{a}{g'}" '[render=false,chord-symbol-distance=2pt]')"
expect chordwide "but the line has 11.1" "\\begin{minipage}{50pt}$(env "\\chord{C7(b9,#11,b13)/Bb}\\syl{a}{g'}")\\end{minipage}"
warns chordunknown "the chord symbol 'H7#' is not recognised; it is printed as it was written ($root/build/warning-chordunknown.tex:3)" "$(env "\\chord{H7#}\\syl{a}{g'}")"
warns chordunknownmodel "the chord symbol 'C7/9' is not recognised" "$(env "\\chord{C7/9}\\syl{a}{g'}" '[render=false]')"
warns chordsigns "the chord symbol 'H♭7' is not recognised; it is printed as it was written" "$(env "\\chord{H♭7}\\syl{a}{g'}")"
warns chordmissing "the chord symbol 'C△7△' is not recognised; the font of the symbols does not have '△', left out on the page" "$(env "\\chord{C△7△}\\syl{a}{g'}")"
warns chordincomplete "the chord symbol 'Cø7' is not complete; the font of the symbols does not have 'C', 'ø', '7', left out on the page" "$(env "\\chord{Cø7}\\syl{a}{g'}" '[chord-symbol-style=written,chord-symbol-font=\font\x{file:Bravura.otf}\x]')"
expect chordseparation "chord-symbol-separation must be a non-negative number, not '-1'" "$(env "\\chord{C}\\syl{a}{g'}" '[chord-symbol-separation=-1]')"
expect chordclearance "chord-symbol-clearance must be a non-negative number, not 'x'" "$(env "\\chord{C}\\syl{a}{g'}" '[chord-symbol-clearance=x]')"
expect chordsignheight "chord-symbol-sign-height must be a positive number, not '0'" "$(env "\\chord{C}\\syl{a}{g'}" '[chord-symbol-sign-height=0]')"
expect chordsignspace "chord-symbol-sign-space must be a non-negative number, not '-1'" "$(env "\\chord{C}\\syl{a}{g'}" '[chord-symbol-sign-space=-1]')"
warns chordknown "" "\\newcommand\\two[1]{\\chord{#1}\\syl{a}{g'}\\chord{F##m/A##}}$(env "\\two{Bb7M}\\syl{b}{a'}\\chord{N.C.}\\syl{c}{a'}\\chord{C\\#}\\syl{d}{a'}")"
# what converted files have
expect origin "origin= must be the line and the column in the source, as in 5:10, not '5'" "$(env "\\utqnote[id=n,origin=5]{g'}")"
expect originplace "'x' is a note, not a bar (a b.gabc:5:10, in " "$(env "\\utqsource{a b.gabc}\\utqnote[id=x]{g'}\\utqsyllable[bar=x,origin=5:10]{a}")"
expect originwide "but the line has 0.0 (a.gabc:5:10, in " "\\begin{minipage}{1sp}$(env "\\utqsource{a.gabc}\\utqnote[origin=5:10]{g'}")\\end{minipage}"
expect sourceformat "this score has the format 2, and this version of uTqueanT reads only format 1" "$(env "\\utqsource[format=2]{a.gabc}\\syl{a}{g'}")"
expect sourceoutside "only works inside" '\utqsource{a.gabc}'
expect sourcename "there is no bar with the identifier 'x' (\\a%b#c  d.gabc:1:2, in " "$(env "\\utqsource{\\\\a\\%b\\#c \\ d.gabc}\\syl{a}{g'}\\utqmark[bar=x,origin=1:2]{a}")"
expect sourceat "(a@b_c:d.gabc:1:2, in " "\\makeatletter$(env "\\utqsource{a\\@b_c\\:d.gabc}\\syl{a}{g'}\\utqmark[bar=x,origin=1:2]{a}")"
warns originnosource "" "$(env "\\utqnote[id=n,origin=5:10]{g'}\\utqsource[format=1,sha256=0]{no such file.gabc}")"
[ "$failures" = 0 ] && echo "errors: part $part of $parts, $run of $errors errors and $warnings warnings, 0 failures"
exit "$failures"
