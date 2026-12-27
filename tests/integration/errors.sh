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
[ "$failures" = 0 ] && echo "errors: 11 cases, 0 failures"
exit "$failures"
