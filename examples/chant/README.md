# Chant examples

This directory contains ready-to-compile chant scores and a multi-page
accessible booklet showcasing uTqueanT 0.x.

## Files

| File | Description |
|---|---|
| `populus-sion.gabc` | GABC source for the introit *Pópulus Sion* (Second Sunday of Advent). |
| `populus-sion.utq.tex` | Preprocessed LaTeX score generated from `populus-sion.gabc`. |
| `psalm-tone.gabc` | GABC psalmody and elision example (*Laudáte Dóminum* and *Glória Patri*) demonstrating `r1` accents, `[ocba:1{]...[ocba:0}]` accent braces, hollow puncta (`r`), standalone `Ps.` before a bar, and elision ties (`~`, `<sp>ut</sp>`, `<sp>ot</sp>`, `<sp>dt</sp>`). |
| `psalm-tone.utq.tex` | Preprocessed LaTeX score generated from `psalm-tone.gabc` with `--hollow-notes additional`. |
| `chant-booklet.tex` | Multi-page tagged PDF (`\DocumentMetadata{tagging=on, lang=en}`) chant booklet demonstrating direct and converted GABC scores (across widths, fonts, and staff sizes), GABC psalmody and elisions, Level 1 fully engraved psalmody, Level 2 reusable tones and pointed verses (`utqverses`), multi-stanza chant with `custos=true`, melisma extenders, and accessibility controls (`alt=`, `artifact=true`). |
| `chant-booklet.pdf` | Precompiled tagged PDF output of `chant-booklet.tex` (4 pages, two LuaLaTeX passes). |

## Compiling the booklet

From the repository root, using `just` (output goes to `build/chant-booklet.pdf`):

```sh
just typeset examples/chant/chant-booklet.tex
just typeset examples/chant/chant-booklet.tex
```

Run twice so tagged PDF `/BBox` attributes and running headers settle.

Or directly with `lualatex` from `examples/chant/` inside the development shell
(Nix or devcontainer, where `TEXINPUTS` and `LUAINPUTS` already include the
package):

```sh
cd examples/chant
lualatex -no-shell-escape chant-booklet.tex
lualatex -no-shell-escape chant-booklet.tex
```

## Regenerating the `.utq.tex` files

The test suite (`just test`) verifies that both generated `.utq.tex` files match
fresh preprocessor output byte for byte. Do not edit them by hand. To
regenerate them from the repository root:

```sh
texlua scripts/utqueant.lua convert examples/chant/populus-sion.gabc --force
texlua scripts/utqueant.lua convert examples/chant/psalm-tone.gabc --hollow-notes additional --force
```

(Or use `just utqueant convert ...` outside the development shell.)

Both a `.gabc` source and its converted `.utq.tex` file give the same score:

```latex
\utqscore{populus-sion.gabc}    % direct inclusion, without conversion
\utqscore{populus-sion.utq.tex} % preprocessed LaTeX, width- and font-independent
```

## Origin and rights

- **`populus-sion.gabc` and `populus-sion.utq.tex`:** The beginning of the
  introit *Pópulus Sion*, of the Second Sunday of Advent: a chant of the
  Gregorian repertory, whose text and melody are in the public domain. The GABC
  file is adapted from `PopulusSion.gabc`, transcribed by Elie Roux, in the
  tests of the [Gregorio project](https://gregorio-project.github.io/),
  Copyright (C) The Gregorio Project, GPL-3.0-or-later. Both files here have
  the same licence. The source names no printed edition, and it has not been
  compared with one.
- **`psalm-tone.gabc`, `psalm-tone.utq.tex`, and handwritten scores in
  `chant-booklet.tex`:** Traditional Latin psalm and liturgical texts (Psalms
  109 and 116, *Glória Patri*, and short Latin refrains) in the public domain,
  set on illustrative melodies written for uTqueanT and not transcribed from any
  printed edition. Licenced under GPL-3.0-or-later.
