# uTqueanT: development plan

> The rules are in [SPECIFICATION.md](SPECIFICATION.md). This document covers the reasons, the roadmap and the results so far.

## 1. Why

GregorioTeX sets Gregorian chant in square notation with editorial quality, inside a LaTeX document. We found no equivalent for modern notation:

| Current option | Limitation |
|---|---|
| MusiXTeX and our fork | Spacing in three passes, its own fonts at fixed sizes, low-level input, collisions solved by hand |
| lyluatex with LilyPond | Good engraving, but by an external program and included ready-made. The text never goes through TeX |
| lilyglyphs, musicography | Isolated symbols, not scores |

The goal is to engrave **inside LuaLaTeX**, with the document's own fonts, and to transcribe chant into modern notation.

## 2. What we take from each project

| Source | Take | Avoid |
|---|---|---|
| **GregorioTeX** | Bar algorithm (`bar_syllable_spacing`), vowel centring, automatic hyphens, *custos*, GABC | Relying on TeX's paragraph builder and on an external executable |
| **LilyPond** | Springs and minimum distances, skylines, scoring of slurs and beams, adjustable objects | External process; the whole syntax |
| **MusiXTeX** | Repertoire of symbols, manual control when needed | Three passes, registers, low-level input |
| **Our MusiXTeX fork** | Vowel rules, elisions, one baseline per stanza, `\bartext`, tests that measure positions | Working around the limits of `musixtex.tex` |

Ported code keeps its credits.

## 3. Main technical choices

- **Our own layout instead of TeX's paragraphs.** Several staves need synchronised columns, and clefs, *custos* and hyphens depend on where the line breaks.
- **One factor per line.** Each distance is a fixed part plus a gap multiplied by *s*, and minimum distances apply between any two columns. The width grows with *s*, so a single value justifies the line and no syllables can overlap.
- **Bars as strokes.** SMuFL's `chantDivisio*` glyphs are meant for four lines: in Bravura, `chantDivisioMaxima` goes from −1.5 to +1.5.
- **The *quilisma* as an outline.** The signs of the music fonts for it differ from one another or go beside a note, so uTqueanT draws its own zigzag, in the place of the head.
- **Vowels found in the shaped text.** A temporary callback numbers the characters before the font shaper runs. Afterwards the numbers tell which characters each glyph stands for, ligatures included.
- **Pure Lua core.** Only `lyrics`, `render` and `latex` call the TeX API. The rest runs in `texlua` and is tested in a few seconds.

### Future work on engraving dimensions

The maintainer decided to make the remaining fixed engraving dimensions configurable. The [inventory of TeX and Lua dimensions](proposals/engraving-dimensions.md) records the current values, units and their sources. It separates existing settings, editorial choices, font metrics and technical constants. This is phase 4f, after the open issues and before version 1.0, with its [own plan](proposals/configurable-values.md). No option names are decided.

Work through related dimensions together. For each family, agree on the public interface and valid ranges, retain the current defaults, then check local overrides, spacing and line breaks in Lua and in both fonts in the PDF. Check the unmodified examples against their existing proofs.

## 4. Repository

```
tex/utqueant.sty            LaTeX interface (expl3)
lua/utqueant/
  latex.lua                 bridge between the interface and the engine
  model.lua pitch.lua       musical content, identifiers and notes
  keys.lua                  key signatures, and which notes show a sign
  changes.lua               clef and key changes, and what carries them
  fraction.lua json.lua     exact time; JSON reader and writer
  smufl.lua                 music font metadata
  lyrics.lua vowels.lua     text measurement and vowel rules
  bars.lua                  bar types and geometry
  signs.lua                 liturgical signs, and the place of their strokes
  gabc.lua                  reader of the syntax of GABC
  transcribe.lua            from that syntax to the elements of a score
  convert.lua sha256.lua    writer of LaTeX code; hashes of the source and of the code
  messages.lua              the messages about a source, in the terminal and in the log
  slur.lua                  the curve of a slur
  spacing.lua breaking.lua  columns and line breaks
  layout.lua render.lua     positioned objects; TeX nodes
  alternative.lua           alternative text for screen readers
scripts/utqueant.lua        the command line: check and convert
data/                       vowel rules per language
examples/corpus/            test pieces
examples/chant/             a converted chant, with its GABC source
tests/ benchmarks/          automatic tests and measurements
flake.nix nix/              Nix environment and font packages
.devcontainer/              container environment for hosts without Nix
```

Still to come: `beam.lua` and `skyline.lua` (phase 3).

## 5. Phase 0 results

| Criterion | Result |
|---|---|
| A system drawn in Lua works on the page, in a `minipage` and in a footnote | Met; also in lists, quotations, `multicols`, `memoir`, `beamer` and next to the `gregoriotex` package |
| Chant and SATB fit in the model | Met: pieces 08 to 10 are read and checked, with measured time, two voices per staff and chords |
| *Minima* with a centred `†` | Met: measured in the PDF within 0.05 pt, with Bravura and Leland at 14, 18 and 22 pt |
| Line breaking measured with real syllables | Met, see below |

**Performance.** `benchmarks/real-syllables.tex`, with `\scores` set to 55, engraves the Magnificat 550 times: 825 systems on 64 pages, with EB Garamond. By default it engraves 100. The best of several runs on an i5-10210U, on 2026-12-27, while other programs were using the machine:

| Step | Time | Per page |
|---|---|---|
| Reading commands, measuring text and PDF output | 9.0 s | 0.14 s |
| Choosing breaks | 5.6 s | 0.09 s |
| Rest of the layout and nodes | 1.6 s | 0.03 s |
| **Total** | **16.1 s** | **0.25 s** |

Keeping the bars in the middle of their notes when they have a text (A41) made the choice of breaks about 1.5 times slower: 3.6 s before it, in the same conditions. An earlier run, before these signs were syllables, took 10.8 s in all.

This is well below the goal of 1 s per page. The earlier synthetic estimate, 0.36 s per page for chant, was dominated by line breaking; with the current method it is no longer the slowest step.

**Formal protocol (`benchmarks/protocol.sh`, `just benchmark-protocol`).** Measured on 2026-12-30 on an Intel Core i5-10210U CPU @ 1.60 GHz (LuaHBTeX 1.24.0, Nix shell, EB Garamond and Bravura, warm font cache), calibrated to exact 1 full page (`\copies=8`, `\scores=1`: 12 systems) and 50 pages (`\copies=10`, `\scores=43`: 645 systems), five runs each:

| Case | Systems | Wall-clock (min / med / max) | Median s/page | Engraving total | Breakdown (break / layout / nodes / TeX & measuring) | Peak RSS (med / max) | Lua heap (med) |
|---|---|---|---|---|---|---|---|
| 1 page | 12 | 1.22 / 1.22 / 1.23 s | 1.22 s | 0.36 s | 0.07 / 0.02 / 0.00 / 0.27 s | 161.9 / 161.9 MiB | 85.2 MiB |
| 50 pages | 645 | 12.90 / 13.16 / 13.23 s | 0.26 s | 12.20 s | 3.95 / 0.98 / 0.20 / 7.06 s | 330.4 / 330.4 MiB | 120.7 MiB |

On 1 page, about 0.86 s of the 1.22 s wall-clock time is fixed LuaLaTeX and `fontspec` startup before the score runs; the engraving itself takes 0.36 s. Across 50 pages, the total wall-clock rate is 0.26 s per page (0.24 s per page inside LuaTeX), well below the 1 s per page goal, with a peak resident set size of 330.4 MiB.

## 6. Completion criteria

| Phase | Criterion |
|---|---|
| **1. Base and bars** | Ends and centres checked in the PDF, on five lines; both fonts correct at three sizes; key signatures correct in every clef; clef and key changes in their places, also at line breaks; notes of a neumatic group closer together than separate groups, measured in the PDF; slurs and phrasing slurs clear of the notes, bars, marks and each other |
| **2a. Chant input** | Both ways of using GABC equivalent; no event lost without a warning |
| **2b. Chant setting** | Chant corpus without manual adjustments; the three widths |
| **2c. Version 0.x** | Transcribers take a GABC file to a score of several pages; decision on our own notation |
| **3. Rhythm** | Measured melodies approved in the visual review |
| **4a. SATB** | One hymn on two and on four staves, with the same content: [piece 24](../examples/corpus/README.md#a-hymn-on-two-and-four-staves), accepted by the maintainer on 2026-12-31 |
| **4b. Organ** | One complete accompaniment of a chant, with chord symbols |
| **Relative octaves** (after 4b) | The same score with relative and with absolute octaves gives the same model and geometry |
| **4c. ABC input** | Both ways of using ABC (`convert` to `.utq.tex` and direct `\utqscore{file.abc}` without shell escape) produce the same model and geometry for single-voice melodies, lyrics, chords, and multi-voice SATB/organ, and no event is lost without a warning |
| **4d. Square notation** | One accompaniment with the chant in square notation, drawn by uTqueanT, its notes aligned with the organ staves on every line, and its neumes like those of GregorioTeX within an agreed tolerance ([plan](proposals/gregorian-notation.md)) |
| **4e. Open issues** | Every item of the issues of phases 1 to 4 has a test or is refused in writing ([plan](proposals/open-issues.md)) |
| **4f. Fixed values** | Every fixed value is configurable or has a written reason, and scores without new options are identical |
| **5. Version 1.0** | Every test passes in a clean installation, and the external review is complete. The [plan of releases](proposals/releases.md) has the versions before it |
| **After 1.0** | The triple notation, then the issues of phases 7 to 11, with the criteria of their own proposals |

## 7. Risks

| Risk | Response |
|---|---|
| Scope of 1.0 too large | Publish 0.x in phase 2c; explicit list of what is left out |
| Collisions and slurs take endless time | Simple scoring first; refine only with cases from the corpus |
| Strict centring pushes notes too far apart | Compare with `flexible` in print; the default can change without touching the scores |
| Generated code out of date or edited by hand | Hash in the header, warning in the package, no overwriting without `--force` |
| Differences between SMuFL fonts | Fallback values when metadata is missing; two fonts tested |
| Different interpretations of chant | Configurable styles, no rhythmic school imposed |
| Accessible PDF | Alternative text per score from phase 1; full tagging after 1.0 |

## 8. Questions for reviewers

- **Chant editors:** checks V1, V3, V4 and V5 of the specification. What do your modern editions show?
- **Transcribers:** are the commands clear enough to correct a score by hand?
- **Engravers and conductors:** check V2 and the printed proofs of A5.
- **Organists:** are divisions on the vocal staff alone enough to follow the chant?
- **Everyone:** which pieces should join the corpus, and are there rights over them?
