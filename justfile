# Inside the Nix shell or the devcontainer the tools are called directly;
# elsewhere every recipe enters the flake's development shell first.
dev := if env("UTQUEANT_SHELL", "") != "" { "" } else { "nix develop path:. --accept-flake-config --command" }

# list recipes
default:
    @just --list

# run every test
test:
    {{ dev }} tests/all.sh

# run only the pure Lua tests
unit:
    UTQUEANT_ROOT="$PWD" {{ dev }} texlua tests/unit/run.lua

# typeset a document into build/, without shell escape
typeset file:
    {{ dev }} tests/tex.sh {{ file }}

# the preprocessor: just utqueant check file.gabc
[positional-arguments]
utqueant *arguments:
    {{ dev }} texlua scripts/utqueant.lua "$@"

# measure the engine with real syllables; the result is in the log
benchmark:
    {{ dev }} tests/tex.sh benchmarks/real-syllables.tex
    grep -A2 BENCH build/real-syllables.log

# run the formal performance benchmark protocol (1 and 50 pages, 5 runs each)
benchmark-protocol:
    {{ dev }} benchmarks/protocol.sh
