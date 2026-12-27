#!/bin/sh
# Usage: tests/tex.sh file.tex [jobname]. Compiles into build/, without shell escape.
set -eu
root=$(cd "$(dirname "$0")/.." && pwd)
export TEXINPUTS="$root/tex//:$root/data//:$root/examples//:$root/tests//:" LUAINPUTS="$root/lua//:"
# a font cache of its own: the user cache may come from other font versions
export TEXMFVAR="$root/build/texmf-var" TEXMFCACHE="$root/build/texmf-var"
export SOURCE_DATE_EPOCH=0 FORCE_SOURCE_DATE=1
mkdir -p "$root/build"
job=${2:-$(basename "$1" .tex)}
file=$(realpath "$1")
cd "$root/build"
rm -f "$job.utqgeom.json"
if ! lualatex -no-shell-escape -halt-on-error -interaction=nonstopmode -jobname="$job" "$file" >"$job.stdout" 2>&1; then
  grep -A8 '^!' "$job.log" >&2 || tail -30 "$job.stdout" >&2
  exit 1
fi
