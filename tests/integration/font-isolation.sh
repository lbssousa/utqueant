#!/bin/sh
# Single-font isolation tests (docs/SPECIFICATION.md, section 8):
# verifies that a chant score compiles with only Bravura visible (default) and,
# choosing Leland, with only Leland visible — and that requesting the hidden
# font fails cleanly in each isolated environment.
#
# Works identically in Nix (fonts in TEXMFDIST) and the devcontainer (fonts in
# TEXMFLOCAL) by dynamically locating the font/metadata files via kpsewhich and
# building a minimal shadow TDS tree per run.
set -eu

root=$(cd "$(dirname "$0")/../.." && pwd)
work="$root/build/font-isolation"
rm -rf "$work"
mkdir -p "$work"

failures=0
checks=0
pass() { checks=$((checks + 1)); }
fail() { checks=$((checks + 1)); failures=$((failures + 1)); echo "  FAIL: $1"; }

# Helper script to construct a shadow TDS tree omitting specific font files and
# verify geometry JSON and kpathsea visibility.
cat >"$work/helper.lua" <<'EOF'
local lfs = require("lfs")
local mode = assert(arg[1], "missing mode")

if mode == "shadow" then
  -- Usage: helper.lua shadow <out_dir> <exclude_file_1> [<exclude_file_2> ...]
  -- Prints shell export lines for shadowed TEXMFDIST / TEXMFLOCAL.
  kpse.set_program_name("lualatex")
  local out_dir = assert(arg[2], "missing out_dir")
  local excludes = {}
  for i = 3, #arg do
    if arg[i] ~= "" then excludes[#excludes + 1] = arg[i] end
  end

  local function trim_slash(p) return (p:gsub("/+$", "")) end

  local function mkdir_p(path)
    local cur = ""
    if path:sub(1, 1) == "/" then cur = "/" end
    for part in path:gmatch("[^/]+") do
      cur = (cur == "" or cur == "/") and (cur .. part) or (cur .. "/" .. part)
      if not lfs.attributes(cur) then assert(lfs.mkdir(cur)) end
    end
  end

  local function build_shadow(src, dst, rel_excludes)
    local exclude_set, ancestor_set = {}, { [""] = true }
    for _, rel in ipairs(rel_excludes) do
      exclude_set[rel] = true
      local prefix = ""
      for part in rel:gmatch("[^/]+") do
        prefix = prefix == "" and part or (prefix .. "/" .. part)
        if prefix ~= rel then ancestor_set[prefix] = true end
      end
    end

    local function populate(rel_dir)
      local src_dir = rel_dir == "" and src or (src .. "/" .. rel_dir)
      local dst_dir = rel_dir == "" and dst or (dst .. "/" .. rel_dir)
      mkdir_p(dst_dir)
      for entry in lfs.dir(src_dir) do
        if entry ~= "." and entry ~= ".." and not (rel_dir == "" and entry == "ls-R") then
          local rel = rel_dir == "" and entry or (rel_dir .. "/" .. entry)
          if exclude_set[rel] then
            -- Omit the hidden font file.
          elseif ancestor_set[rel] then
            populate(rel)
          else
            assert(lfs.link(src_dir .. "/" .. entry, dst_dir .. "/" .. entry, true))
          end
        end
      end
    end

    populate("")

    -- Filter ls-R if present so kpathsea's !! lookup cannot see excluded files.
    local lsr_in = io.open(src .. "/ls-R", "rb")
    if lsr_in then
      local lsr_out = assert(io.open(dst .. "/ls-R", "wb"))
      local cur_dir = ""
      for line in lsr_in:lines() do
        local header = line:match("^%./(.*):$")
        if header then
          cur_dir = header
          lsr_out:write(line, "\n")
        elseif line == "./:" then
          cur_dir = ""
          lsr_out:write(line, "\n")
        elseif line == "" or line:sub(1, 1) == "%" then
          lsr_out:write(line, "\n")
        else
          local rel = cur_dir == "" and line or (cur_dir .. "/" .. line)
          if not exclude_set[rel] then
            lsr_out:write(line, "\n")
          end
        end
      end
      lsr_in:close()
      lsr_out:close()
    end
  end

  local function shell_quote(s) return "'" .. s:gsub("'", "'\\''") .. "'" end

  local matched = 0
  for _, var in ipairs({ "TEXMFDIST", "TEXMFLOCAL" }) do
    local raw = kpse.var_value(var)
    if raw and raw ~= "" then
      local tree = trim_slash(raw)
      local rels = {}
      for _, path in ipairs(excludes) do
        local prefix = tree .. "/"
        if path:sub(1, #prefix) == prefix then
          rels[#rels + 1] = path:sub(#prefix + 1)
        end
      end
      if #rels > 0 then
        local dst = out_dir .. "/texmf-" .. var:lower()
        build_shadow(tree, dst, rels)
        io.write(string.format("export %s=%s\n", var, shell_quote(dst)))
        matched = matched + #rels
      end
    end
  end
  assert(matched == #excludes,
    ("expected to shadow %d excluded files, matched %d"):format(#excludes, matched))

elseif mode == "check-kpse" then
  -- Usage: helper.lua check-kpse <keep_font> <hide_font>
  kpse.set_program_name("lualatex")
  package.path = (os.getenv("UTQUEANT_ROOT") or ".") .. "/lua/?.lua;" .. package.path
  local smufl = require("utqueant.smufl")
  local keep, hide = assert(arg[2]), assert(arg[3])

  local keep_otf = kpse.find_file(keep .. ".otf", "opentype fonts")
  assert(keep_otf, "expected " .. keep .. ".otf to be visible")

  local keep_meta
  for _, name in ipairs(smufl.metadata_names(keep)) do
    keep_meta = kpse.find_file(name, "tex")
    if keep_meta then break end
  end
  assert(keep_meta, "expected SMuFL metadata for " .. keep .. " to be visible")

  local hide_otf = kpse.find_file(hide .. ".otf", "opentype fonts")
  assert(not hide_otf, "hidden font " .. hide .. ".otf leaked at: " .. tostring(hide_otf))

  for _, name in ipairs(smufl.metadata_names(hide)) do
    local found = kpse.find_file(name, "tex")
    assert(not found, "hidden metadata " .. name .. " leaked at: " .. tostring(found))
  end

elseif mode == "check-geom" then
  -- Usage: helper.lua check-geom <geom.json> <expected_font>
  package.path = (os.getenv("UTQUEANT_ROOT") or ".") .. "/lua/?.lua;" .. package.path
  local json = require("utqueant.json")
  local path, expected_font = assert(arg[2]), assert(arg[3])
  local f = assert(io.open(path, "rb"))
  local data = json.decode(f:read("a"))
  f:close()
  assert(data.scores and #data.scores == 1, "expected 1 score in geometry report")
  local score = data.scores[1]
  assert(score.font == expected_font,
    ("expected font %s, got %s"):format(expected_font, tostring(score.font)))
  assert(score.systems and #score.systems >= 1, "expected at least 1 system")
  local roles = {}
  for _, sys in ipairs(score.systems) do
    for _, obj in ipairs(sys.objects or {}) do
      if obj.role then roles[obj.role] = (roles[obj.role] or 0) + 1 end
    end
  end
  for _, needed in ipairs({ "staff", "clef", "clef-change", "key", "note", "accidental", "slur", "bar", "syllable", "hyphen" }) do
    assert((roles[needed] or 0) > 0,
      ("expected role '%s' in %s geometry report"):format(needed, expected_font))
  end
else
  error("unknown mode: " .. mode)
end
EOF

# Discover the installed font and metadata paths dynamically via kpsewhich,
# ignoring any stray copies in the caller's user TEXMF trees.
mkdir -p "$work/empty"
kpse_find() {
  TEXMFHOME="$work/empty" TEXMFCONFIG="$work/empty" TEXMFVAR="$work/empty" \
    OSFONTDIR="$work/empty" kpsewhich "$1" || true
}
bravura_otf=$(kpse_find Bravura.otf)
bravura_json=$(kpse_find Bravura.json)
[ -n "$bravura_json" ] || bravura_json=$(kpse_find bravura_metadata.json)
[ -n "$bravura_json" ] || bravura_json=$(kpse_find bravura.json)
leland_otf=$(kpse_find Leland.otf)
leland_json=$(kpse_find leland_metadata.json)
[ -n "$leland_json" ] || leland_json=$(kpse_find Leland.json)
[ -n "$leland_json" ] || leland_json=$(kpse_find leland.json)

for pair in "Bravura.otf:$bravura_otf" "Bravura metadata:$bravura_json" "Leland.otf:$leland_otf" "Leland metadata:$leland_json"; do
  label=${pair%%:*}
  val=${pair#*:}
  if [ -z "$val" ]; then
    echo "  FAIL: base environment is missing $label" >&2
    exit 1
  fi
done

run_isolated() { # keep_font, hide_font, keep_opt, hide_opt, hide_otf, hide_json
  keep_font=$1
  hide_font=$2
  keep_opt=$3
  hide_opt=$4
  hide_otf=$5
  hide_json=$6
  tag=$(printf '%s' "$keep_font" | tr '[:upper:]' '[:lower:]')
  dir="$work/$tag"
  mkdir -p "$dir/cache" "$dir/empty" "$dir/out"

  # Build shadow TDS tree(s) omitting the hidden font and its metadata.
  if ! shadow_env=$(UTQUEANT_ROOT="$root" texlua "$work/helper.lua" shadow "$dir" "$hide_otf" "$hide_json" 2>&1); then
    fail "$tag isolation (shadow failed: $shadow_env)"
    return
  fi

  # Write positive test document: real chant score with clef, key signature,
  # notes, accidentals, neume slurs, bars, bar text, and lyrics.
  cat >"$dir/positive.tex" <<EOF
\\documentclass[11pt,a4paper]{article}
\\usepackage[margin=25mm]{geometry}
\\usepackage[${keep_opt}geometry]{utqueant}
\\begin{document}
\\begin{utqueant}
  \\clef{treble} \\key{-1}
  \\syl{Gló-}{g'} \\syl{ri-}{a' b'} \\syl{a}{a'} \\syl{Pa-}{fis' g'} \\syl{tri,}{g'} \\syl{†}{minima}
  \\syl{et}{g'} \\syl{Fí-}{a' bes' / c'' a'} \\syl{li-}{g'} \\syl{o,}{f'} \\scorebar{maior}
  \\syl{et}{f'} \\syl{Spi-}{g' a'} \\syl{rí-}{a'} \\syl{tu-}{g' f'} \\syl{i}{g'} \\clef{treble_8} \\syl{*}{minor}
  \\syl{San-}{a g} \\syl{cto.}{f} \\scorebar{finalis}
\\end{utqueant}
\\end{document}
EOF

  # Write negative test document: requests the hidden font.
  cat >"$dir/negative.tex" <<EOF
\\documentclass{article}
\\usepackage${hide_opt}{utqueant}
\\begin{document}
\\begin{utqueant}
  \\syl{A-}{g'} \\syl{men.}{f'} \\scorebar{finalis}
\\end{utqueant}
\\end{document}
EOF

  # Run all isolated checks inside a subshell with shadowed TEXMF paths and a
  # dedicated font cache so nothing can leak from other tests or user trees.
  (
    eval "$shadow_env"
    export TEXINPUTS="$root/tex//:$root/data//:"
    export LUAINPUTS="$root/lua//:"
    export TEXMFVAR="$dir/cache"
    export TEXMFCACHE="$dir/cache"
    export TEXMFHOME="$dir/empty"
    export TEXMFCONFIG="$dir/empty"
    export OSFONTDIR="$dir/empty"
    export HOME="$dir/empty"
    export XDG_DATA_HOME="$dir/empty"
    export XDG_CONFIG_HOME="$dir/empty"
    export SOURCE_DATE_EPOCH=0
    export FORCE_SOURCE_DATE=1
    export UTQUEANT_ROOT="$root"

    # 1. Verify kpathsea sees only the kept font and hides the other font + metadata.
    if texlua "$work/helper.lua" check-kpse "$keep_font" "$hide_font"; then
      echo "OK kpse"
    else
      echo "FAIL $tag: kpathsea isolation check failed"
      exit 1
    fi

    # Also double-check with the kpsewhich binary itself.
    if [ -z "$(kpsewhich "$keep_font.otf" 2>/dev/null || true)" ]; then
      echo "FAIL $tag: kpsewhich could not find $keep_font.otf"
      exit 1
    fi
    if [ -n "$(kpsewhich "$hide_font.otf" 2>/dev/null || true)" ]; then
      echo "FAIL $tag: kpsewhich leaked $hide_font.otf"
      exit 1
    fi
    hide_meta_base=$(basename "$hide_json")
    if [ -n "$(kpsewhich "$hide_meta_base" 2>/dev/null || true)" ]; then
      echo "FAIL $tag: kpsewhich leaked $hide_meta_base"
      exit 1
    fi

    # 2. Positive compile with -no-shell-escape.
    if ! lualatex -no-shell-escape -halt-on-error -interaction=nonstopmode \
         -output-directory="$dir/out" -jobname=positive "$dir/positive.tex" >"$dir/out/positive.stdout" 2>&1; then
      echo "FAIL $tag: positive document failed to compile"
      grep -A8 '^!' "$dir/out/positive.log" || tail -20 "$dir/out/positive.stdout"
      exit 1
    fi

    if grep -a 'utqueant Warning' "$dir/out/positive.log"; then
      echo "FAIL $tag: unexpected utqueant Warning in positive compile"
      exit 1
    fi

    # Verify embedded fonts via pdffonts.
    fonts_out=$(pdffonts "$dir/out/positive.pdf")
    if ! printf '%s\n' "$fonts_out" | grep -qE "$keep_font.*yes"; then
      echo "FAIL $tag: pdffonts did not list embedded $keep_font"
      printf '%s\n' "$fonts_out"
      exit 1
    fi
    if printf '%s\n' "$fonts_out" | grep -q "$hide_font"; then
      echo "FAIL $tag: pdffonts unexpectedly listed $hide_font"
      printf '%s\n' "$fonts_out"
      exit 1
    fi

    # Verify geometry JSON.
    if ! texlua "$work/helper.lua" check-geom "$dir/out/positive.utqgeom.json" "$keep_font"; then
      echo "FAIL $tag: geometry JSON validation failed"
      exit 1
    fi

    # Verify lyrics in extracted PDF text.
    text_out=$(pdftotext -layout "$dir/out/positive.pdf" -)
    for wanted in 'Gló' 'Pa' 'tri,' 'San' 'cto.'; do
      if ! printf '%s\n' "$text_out" | grep -qF "$wanted"; then
        echo "FAIL $tag: pdftotext missing '$wanted'"
        exit 1
      fi
    done

    # 3. Negative compile: requesting the hidden font MUST fail cleanly.
    if lualatex -no-shell-escape -halt-on-error -interaction=nonstopmode \
       -output-directory="$dir/out" -jobname=negative "$dir/negative.tex" >"$dir/out/negative.stdout" 2>&1; then
      echo "FAIL $tag: requesting hidden font $hide_font unexpectedly succeeded"
      exit 1
    fi

    neg_log=$(tr -d '\n' <"$dir/out/negative.log")
    case $neg_log in
      *"[$hide_font.otf]"*"not loadable"*|*"no SMuFL metadata was found for the music font '$hide_font'"*) ;;
      *)
        echo "FAIL $tag: negative compile failed for an unexpected reason"
        grep -A6 '^!' "$dir/out/negative.log" || tail -20 "$dir/out/negative.stdout"
        exit 1
        ;;
    esac
  ) >"$dir/result.txt" 2>&1 && pass || {
    fail "$tag isolation ($(cat "$dir/result.txt"))"
  }
}

# Bravura-only: default settings (no music-font= option); Leland must fail.
run_isolated Bravura Leland "" "[music-font=Leland]" "$leland_otf" "$leland_json"

# Leland-only: music-font=Leland; default (Bravura) must fail.
run_isolated Leland Bravura "music-font=Leland," "" "$bravura_otf" "$bravura_json"

echo "font isolation: Bravura-only and Leland-only ($checks environments, $failures failures)"
[ "$failures" = 0 ]
