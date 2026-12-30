# Editing tests for Decision A2

> **Decision A2 ([SPECIFICATION.md](../SPECIFICATION.md#92-planned-evaluations)):**
> "Editing tests (A2), by phase 2c. On ten pieces, reviewers correct a pitch, insert a bar with a mark and add a stanza, using each candidate form in alternating order. Our own notation is adopted only if it lowers the median time without raising the number of errors. In a tie, LaTeX commands and GABC remain."

---

## 1. Purpose and decision criterion

Decision A2 determines whether uTqueanT introduces its own text notation (`.utq`, processed by the `utqueant` command-line preprocessor into `.utq.tex` in Phase 3) or keeps **LaTeX commands** (`\syl` / linked `\utq...` commands) and **GABC** (`.gabc` / converted `.utq.tex`) as its only input formats.

- **Who decides:** the human maintainer, after reviewing the recorded timings, error counts, and reviewer notes.
- **Strict adoption rule:** a candidate `.utq` notation is adopted **only if** both of the following hold relative to the baseline form(s):
  1. It **lowers the median completion time** across the ten pieces; and
  2. It **does not raise the number of errors** (neither total errors across the ten pieces nor median errors per piece).
- **Tie-breaker:** in any tie — including equal median times, lower median time with more errors, or fewer errors without lower median time — LaTeX commands and GABC remain.
- **Baseline-only run:** if no `.utq` candidate specification is put forward for comparison, running this kit on the existing LaTeX/GABC forms still provides quantitative evidence of where current editing is fast or error-prone, so the maintainer can either close A2 in favour of LaTeX + GABC or design a targeted `.utq` candidate.

---

## 2. Candidate forms and alternating-order design

### 2.1 Candidate forms

| Code | Candidate form | Description |
|---|---|---|
| **L** | **Baseline — LaTeX commands and GABC** | The forms implemented in uTqueanT 0.1.0: handwritten shorthand (`\syl`, `\scorebar`, `\clef`, `\key`), linked elements (`\utqnote`, `\utqbar`, `\utqmark`, `\utqsyllable`), and GABC sources (`.gabc`) converted to `.utq.tex` via `utqueant convert`. |
| **U** | **Candidate — proposed `.utq` notation** | Any proposed text notation to be evaluated against **L**. Must have a complete syntax specification and working `utqueant convert` prototype (or equivalent validator/converter) before timed sessions begin, so both forms are verified by the same `lualatex -no-shell-escape` compilation check. |

> **Note on Pieces 9 and 10 (GABC sources):** in uTqueanT 0.1.0, task (a) (*correct a pitch*) can be edited directly in `.gabc` or in `.utq.tex`, whereas task (b) (*insert a bar with a mark above the staff*) and task (c) (*add a stanza*) are not supported in GABC and require editing the converted `.utq.tex` file (see [LIMITS.md](../LIMITS.md#2-gabc-features-not-carried-over)). Under form **L**, reviewers either edit `.utq.tex` directly (record `L-tex`) or start in `.gabc`, convert with `utqueant convert`, and finish in `.utq.tex` (record `L-gabc+tex`, including conversion time).

### 2.2 Warm-up (untimed)

Before starting Piece 1, every reviewer completes one untimed warm-up exercise on [`examples/corpus/02-shorthand.utq.tex`](../../examples/corpus/02-shorthand.utq.tex) (copied to a scratch folder) in each candidate form being tested:

1. Change the note of `ant` from `f'` to `e'`.
2. Insert a `virgula` bar with the mark `Cantor` above the staff between `ant` and `la-`.
3. Compile the copy using the wrapper in [Section 4.1](#41-compilation-wrapper) and inspect the PDF (`build/check.pdf`).

Warm-up timings and errors are not recorded.

### 2.3 Alternating-order schedule

To control for learning and fatigue effects, reviewers alternate candidate forms across the ten pieces using balanced **ABBA / BAAB** blocks, and half of the reviewers start with each form:

| Order group | P01 | P02 | P03 | P04 | P05 | P06 | P07 | P08 | P09 | P10 |
|---|---|---|---|---|---|---|---|---|---|---|
| **Group 1** (odd reviewers) | **L** | **U** | **U** | **L** | **L** | **U** | **U** | **L** | **L** | **U** |
| **Group 2** (even reviewers) | **U** | **L** | **L** | **U** | **U** | **L** | **L** | **U** | **U** | **L** |

Each reviewer completes 5 pieces in **L** and 5 pieces in **U**, and across any even number of reviewers every piece is edited equally often in **L** and **U**.

If a single reviewer runs a **within-subject full crossover** (all 10 pieces in both forms), separate the two sessions by at least 48 hours and invert the order group in Session 2 (Group 1 in Session 1 → Group 2 in Session 2). If three forms are compared (for example, `L-short`, `L-linked`, and `U`), assign reviewers across a 3×3 cyclic Latin square (`A, B, C`, `B, C, A`, `C, A, B`) repeated across the ten pieces.

---

## 3. The 10-piece task suite

All ten pieces are real, already-engravable free-rhythm chant scores in this repository (eight from [`examples/corpus/`](../../examples/corpus/README.md) — excluding measured pieces 08–10 — and two from [`examples/chant/`](../../examples/chant/README.md)).

**Important:** copy the source files into a clean scratch directory (for example `build/a2-test/<reviewer>/`) before editing so tracked repository files stay untouched.

### Summary of pieces

| ID | File(s) | Style / features exercised |
|---|---|---|
| **P01** | [`examples/corpus/01-ut-queant-laxis.utq.tex`](../../examples/corpus/01-ut-queant-laxis.utq.tex) | Handwritten shorthand (`\syl`, `\scorebar`), 1 stanza, 7 phrases |
| **P02** | [`examples/corpus/02-linked-elements.utq.tex`](../../examples/corpus/02-linked-elements.utq.tex) | Linked elements (`\utqnote`, `\utqbar`, `\utqsyllable`), bar text `†`, 1 stanza |
| **P03** | [`examples/corpus/03-psalm-tone.utq.tex`](../../examples/corpus/03-psalm-tone.utq.tex) | Linked psalm tone with `role=recite`, `*` under `minor`, 2 existing stanzas |
| **P04** | [`examples/corpus/04-four-stanzas.utq.tex`](../../examples/corpus/04-four-stanzas.utq.tex) | Linked 8-note hymn phrase with 4 existing stanzas |
| **P05** | [`examples/corpus/11-neumatic-groups.utq.tex`](../../examples/corpus/11-neumatic-groups.utq.tex) | Handwritten shorthand melismas with `/` neumatic groups and phrasing slurs |
| **P06** | [`examples/corpus/12-clef-and-key-changes.utq.tex`](../../examples/corpus/12-clef-and-key-changes.utq.tex) | Mixed shorthand and linked commands, mid-score clef/key changes, `above=℟` marks |
| **P07** | [`examples/corpus/14-quilisma.utq.tex`](../../examples/corpus/14-quilisma.utq.tex) | Mixed linked and shorthand *Alleluia* with `shape=quilisma` and neumatic groups |
| **P08** | [`examples/corpus/17-psalm-cadence.utq.tex`](../../examples/corpus/17-psalm-cadence.utq.tex) | Linked psalmody with `part=`, `function=accent`, `function=additional` (epenthesis), `accent-group=`, `part-names=true`, 2 existing stanzas |
| **P09** | [`examples/chant/populus-sion.utq.tex`](../../examples/chant/populus-sion.utq.tex) ([`.gabc`](../../examples/chant/populus-sion.gabc)) | Converted GABC introit *Pópulus Sion* (quilismas, melismas, `Ps.`, line break) |
| **P10** | [`examples/chant/psalm-tone.utq.tex`](../../examples/chant/psalm-tone.utq.tex) ([`.gabc`](../../examples/chant/psalm-tone.gabc)) | Converted GABC psalmody with `r1` accents, `[ocba:...]` braces, `hollow-notes=additional`, elision ties |

---

### Detailed task instructions

For every piece, complete **(a)**, **(b)**, and **(c)** in order on the same file, preserving all unrelated notes, groups, shapes, bars, marks, and existing stanzas. In LaTeX baseline **L**, a mark above the staff is written with `above=...` on `\scorebar` (e.g. `\scorebar[above=Cantor]{virgula}`) or with `\utqmark[bar=..., side=above]{...}` (`side=above` is the default) attached to a `\utqbar[id=...]`; `side=` is only valid on `\utqmark`, not on `\scorebar`.

#### P01 — `examples/corpus/01-ut-queant-laxis.utq.tex`

- **(a) Correct a pitch:** On the syllable `tu-` (fourth phrase, currently `{g' f' d'}`), change the third note of the neume from `d'` to `e'` (yielding `{g' f' e'}`).
- **(b) Insert a bar with a mark:** Immediately after `\syl{re}{d'}` and before `\syl{fi-}{e'}` (second phrase), insert a `virgula` bar with the mark `Cantor` above the staff.
- **(c) Add a stanza:** Add stanza 2 aligned to the first two phrases (the 11 syllables from `Ut` through `bris`, ending at the first `minor` bar, preserving the two-note melisma on `cel-` matching `la-`):
  - Phrase 1 (5 syllables, matching `Ut`, `que-`, `ant`, `la-` [2 notes], `xis`): `Nún-` / `ti-` / `us` / `cel-` [2 notes] / `so`
  - Phrase 2 (6 syllables, matching `re-`, `so-`, `ná-`, `re`, `fi-`, `bris`): `vé-` / `ni-` / `ens` / `O-` / `lým-` / `po,`

#### P02 — `examples/corpus/02-linked-elements.utq.tex`

- **(a) Correct a pitch:** Change note `n3` (syllable `ant`, currently `f'`) to `e'`.
- **(b) Insert a bar with a mark:** Immediately after `n3` (`ant`) and before `n4` (`la-`), insert a `virgula` bar (e.g. `id=b0`) with the mark `Cantor` above the staff.
- **(c) Add a stanza:** Add `stanza=2` across all six notes (`n1`–`n6`) and the existing `minima` bar `b1`:
  - `n1`: `Nún-` | `n2`: `ti-` | `n3`: `us` | `n4`–`n5` (`last=n5`): `cel-` | `n6`: `so` | `bar=b1`: `†`

#### P03 — `examples/corpus/03-psalm-tone.utq.tex`

- **(a) Correct a pitch:** Change note `m1` (currently `bes'`, carrying `nus` in stanza 1 and `tri,` in stanza 2) to `b'`.
- **(b) Insert a bar with a mark:** Immediately after `i2` (`xit` / `ria`) and before `r1` (`Dómi-` / `Pa-`), insert a `minima` bar (e.g. `id=flex`) with the mark `Omnes` above the staff.
- **(c) Add a stanza:** Add `stanza=3` (*Sicut erat*) across all notes and the `minor` bar `mediant`:
  - `i1`: `Si-` | `i2`: `cut` | `r1`: `erat in princípio, et` | `m1`: `nunc,` | `m2`: `et` | `m3`: `sem-` | `m4`: `per:` | `bar=mediant`: `*`
  - `r2`: `et in sǽcula sæcu-` | `t1`: `ló-` | `t2`: `rum.` | `t3`: `A-` | `t4`: `men.`

#### P04 — `examples/corpus/04-four-stanzas.utq.tex`

- **(a) Correct a pitch:** Change note `n7` (currently `c''`, carrying `ri-` / `cli-` / `ne-` / `si-`) to `b'`.
- **(b) Insert a bar with a mark:** Immediately after `n5` (`tor` / `Pa-` / `mis` / `men`) and before `n6` (`Spí-` / `rá-` / `mú-` / `sén-`), insert a `virgula` bar (e.g. `id=b0`) with the mark `Cantor` above the staff.
- **(c) Add a stanza:** Add `stanza=5` across notes `n1`–`n8`:
  - `n1`: `Ho-` | `n2`: `stem` | `n3`: `re-` | `n4`: `pél-` | `n5`: `las` | `n6`: `lón-` | `n7`: `gi-` | `n8`: `us,`

#### P05 — `examples/corpus/11-neumatic-groups.utq.tex`

- **(a) Correct a pitch:** In the syllable `lú-` (currently `{a' / g' a' bes' / a' g'}`), change the third note of the second neumatic group from `bes'` to `b'` (yielding `{a' / g' a' b' / a' g'}`).
- **(b) Insert a bar with a mark:** Immediately after `\syl{lus}{a' g' / f'}` and before `\syl{e-}{g'}`, insert a `minima` bar with the mark `Omnes` above the staff.
- **(c) Add a stanza:** Add stanza 2 aligned to the first phrase (`Al-le-lú-ia.`, the four syllables before `\scorebar{minor}`), preserving all neumatic group boundaries (`/`) and melisma spans:
  - Notes of `Al-` (`f' g'`): `De-`
  - Notes of `le-` (`g' a' / c'' b' a'`): `o`
  - Notes of `lú-` (`a' / g' a' b' / a' g'`): `grá-`
  - Notes of `ia.` (`f' g' / g'`): `tias.`

#### P06 — `examples/corpus/12-clef-and-key-changes.utq.tex`

- **(a) Correct a pitch:** In the linked melisma `Ha-`, change the third note (`cis''`, first note of `neume=h2`) to `d''`.
- **(b) Insert a bar with a mark:** Immediately after `\syl{nus}{f}` and before `\syl{vo-}{d}` (first phrase `Dóminus vobíscum.`), insert a `minima` bar with the mark `V/.` above the staff.
- **(c) Add a stanza:** Add stanza 2 aligned to the final phrase after `\clef{treble} \key{0}` (`ad Dóminum.`, four syllables / five notes, preserving the two-note melisma on `Dó-`):
  - Note of `ad` (`g'`): `in`
  - Notes of `Dó-` (`a' g'`): `sǽ-`
  - Note of `mi-` (`f'`): `cu-`
  - Note of `num.` (`g'`): `la.`

#### P07 — `examples/corpus/14-quilisma.utq.tex`

- **(a) Correct a pitch:** In the syllable `le-` (currently `\syl{le-}{a' c'' a'}`), change the middle note from `c''` to `b'` (yielding `{a' b' a'}`).
- **(b) Insert a bar with a mark:** Immediately after `\syl{le-}{a' b' a'}` and before note `b1` (start of `lú-`), insert a `minima` bar with the mark `Chorus` above the staff.
- **(c) Add a stanza:** Add stanza 2 across the entire four-syllable score (`Al-le-lú-ia.`), preserving all `shape=quilisma` notes and `neume=` groups:
  - `a1`–`a2`: `Ju-`
  - Notes of `le-` (`a' b' a'`): `bi-`
  - `b1`–`b2`: `lá-`
  - Notes of `ia.` (`g' f'`): `te.`

#### P08 — `examples/corpus/17-psalm-cadence.utq.tex`

- **(a) Correct a pitch:** Change note `f6` (currently `g'`, carrying `semper.` in stanza 1 and `mícos.` in stanza 2) to `f'`.
- **(b) Insert a bar with a mark:** Immediately after `i2` (`xit` / `gam`) and before `t1` (`Dóminus` / `virtútis tuæ emíttet`), insert a `virgula` bar (e.g. `id=b0`) with the mark `Chorus` above the staff.
- **(c) Add a stanza:** Add `stanza=3` (*Sicut erat*, skipping the epenthetic note `m2` and singing `f3`) across the score and `bar=b1`:
  - `i1`: `Si-` | `i2`: `cut` | `t1`: `erat in princípio, et` | `m1`: `nunc,` | *(`m2` omitted)* | `m3`: `et` | `m4`: `sem-` | `m5`: `per:` | `bar=b1`: `*`
  - `t2`: `et in sǽcula` | `f1`: `sæ-` | `f2`: `cu-` | `f3`: `ló-` | `f4`: `rum.` | `f5`: `A-` | `f6`: `men.`

#### P09 — `examples/chant/populus-sion.utq.tex` (source: `examples/chant/populus-sion.gabc`)

- **(a) Correct a pitch:** On the syllable `pu-` (`n5` in `.utq.tex`, currently `c''`; `pu(h)` under `c3` in `.gabc`), change the pitch one step up to `d''` (`i` in GABC).
- **(b) Insert a bar with a mark:** Immediately after `nus` in `Dóminus véniet` (after `n24` and before `n25` in `.utq.tex`), insert a `minima` bar (e.g. `id=b1a`) with the mark `Cantor` above the staff.
- **(c) Add a stanza:** Add `stanza=2` aligned to the closing psalm verse incipit (`Qui regis Israel, inténde`, notes `n117`–`n131`, nine syllables, preserving all `last=` melisma spans):
  - `n117`–`n119`: `Gló-` | `n120`–`n121`: `ri-` | `n122`: `a` | `n123`: `Pa-` | `n124`: `tri,` | `n125`–`n126`: `et` | `n127`: `Fí-` | `n128`–`n129`: `li-` | `n130`–`n131`: `o.`

#### P10 — `examples/chant/psalm-tone.utq.tex` (source: `examples/chant/psalm-tone.gabc`)

- **(a) Correct a pitch:** On the syllable `o-` of the opening antiphon (`n7` in `.utq.tex`, currently `b'`; `o(i)` under `c4` in `.gabc`), change the pitch one step up to `c''` (`j` in GABC).
- **(b) Insert a bar with a mark:** Immediately after `num` in the opening antiphon (after `n6` and before `n7` in `.utq.tex`), insert a `minima` bar (e.g. `id=b0`) with the mark `Omnes` above the staff.
- **(c) Add a stanza:** Add `stanza=2` aligned to the ten notes of the opening antiphon (`n1`–`n10`, before `b1`):
  - `n1`: `Can-` | `n2`: `tá-` | `n3`: `te` | `n4`: `Dó-` | `n5`: `mi-` | `n6`: `no` | `n7`: `hy-` | `n8`: `mnum` | `n9`: `no-` | `n10`: `vum.`

---

## 4. Timing, verification, and error-counting rules

### 4.1 Compilation wrapper

Every edited piece must compile cleanly with `lualatex -no-shell-escape`. Save the following wrapper as `build/a2-test/check.tex` and run `just typeset build/a2-test/check.tex` (output goes to `build/check.pdf`):

```latex
\documentclass[11pt]{article}
\usepackage[margin=20mm]{geometry}
\usepackage{fontspec}
\setmainfont{EB Garamond}
\usepackage{utqueant}
\begin{document}
  \utqscore{./a2-test/R1/02-shorthand.utq.tex}
\end{document}
```

> **Path rule for `just typeset`:** `just typeset` invokes `tests/tex.sh`, which runs LuaLaTeX from `build/` with `examples//` ahead of `.` in `TEXINPUTS`. Always pass an explicit `./`-prefixed path relative to `build/` (such as `./a2-test/R1/02-shorthand.utq.tex`) to `\utqscore`; a bare filename such as `\utqscore{02-shorthand.utq.tex}` would silently compile the unedited file from `examples/corpus/` instead of your scratch copy, and a renamed bare filename in a subdirectory would not be found. Alternatively, inside the development shell (`nix develop` or the devcontainer, where `TEXINPUTS` does not include `examples//`), you may place `check.tex` directly inside `build/a2-test/R1/` with `\utqscore{./02-shorthand.utq.tex}` and run `lualatex -no-shell-escape check.tex` there.

For P10, pass `[accent-signs=true]` to `\utqscore` whether editing `.utq.tex` or `.gabc` (since `psalm-tone.utq.tex` does not hardcode `accent-signs=true`); when starting from `.gabc`, also pass `hollow-notes=additional` (i.e. `\utqscore[hollow-notes=additional, accent-signs=true]{...}`) or convert with `--hollow-notes additional`. Note that editing a converted `.utq.tex` file by hand invalidates its `% body-sha256:` comment, which only prevents `utqueant convert` from overwriting it without `--force`; `lualatex` still compiles it without error or warning.

### 4.2 Timing protocol

1. **Before starting the clock:** copy the piece into the scratch folder and point `check.tex` to it.
2. **Start the clock for task (a)** when the reviewer begins reading/locating the target in the file. Stop when task (a) is saved and confirmed (or time each task continuously and record split timestamps after each compilation).
3. **Repeat for task (b) and task (c).**
4. **Stop the piece clock** only when:
   - `lualatex -no-shell-escape` exits with status `0` and no unexpected `utqueant` errors/warnings (if a candidate `.utq` form uses a preprocessor step, include the conversion command inside the timed interval); and
   - the reviewer has opened the resulting PDF and visually confirmed all three edits.
5. Record `task_a_sec`, `task_b_sec`, `task_c_sec`, and `total_sec` rounded to the nearest whole second.

### 4.3 Error-counting rubric

After the reviewer declares a piece finished, an independent verifier (or a post-session audit against the PDF and diff) counts every distinct error across five categories:

| Category | Column | What counts as 1 error |
|---|---|---|
| **Compile / syntax** | `errors_compile` | Each failed `lualatex -no-shell-escape` or `utqueant convert` invocation caused by a syntax, identifier, or key error in the reviewer's edit (must still be fixed before finishing). |
| **Pitch** | `errors_pitch` | Wrong note changed, wrong pitch name, missing/wrong accidental, or wrong octave in the rendered PDF. |
| **Bar & mark** | `errors_bar` | Wrong bar type, bar placed between the wrong notes, missing mark, wrong mark text, or mark on the wrong side (`below` instead of `above`). |
| **Stanza** | `errors_stanza` | Each missing, extra, or misspelled syllable; wrong stanza number; broken melisma `last=` span; misaligned syllable-to-note attachment; missing bar text (`†` or `*`) in the new stanza; or wrong handling of an omitted epenthetic note (`m2` in P08). |
| **Regression** | `errors_regression` | Each unintended alteration or deletion of an existing note, pitch, `neume=` group, `shape=quilisma`, `part=`/`function=`/`accent-group=`, bar, mark, clef/key change, or existing stanza. |

`errors_total` is the sum of the five error columns for that piece.

---

## 5. Recording sheet and decision procedure

### 5.1 Markdown recording table

Copy this table once per reviewer (and per session, if running a full crossover):

```markdown
| Reviewer | Group | Piece | Form | Task (a) s | Task (b) s | Task (c) s | Total s | Compile err | Pitch err | Bar err | Stanza err | Regr. err | Total err | Notes |
|---|---|---|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---|
| R1 | 1 | P01 | L | | | | | | | | | | | |
| R1 | 1 | P02 | U | | | | | | | | | | | |
| R1 | 1 | P03 | U | | | | | | | | | | | |
| R1 | 1 | P04 | L | | | | | | | | | | | |
| R1 | 1 | P05 | L | | | | | | | | | | | |
| R1 | 1 | P06 | U | | | | | | | | | | | |
| R1 | 1 | P07 | U | | | | | | | | | | | |
| R1 | 1 | P08 | L | | | | | | | | | | | |
| R1 | 1 | P09 | L | | | | | | | | | | | |
| R1 | 1 | P10 | U | | | | | | | | | | | |
```

### 5.2 CSV schema

For automated aggregation, store raw observations in a UTF-8 CSV file (for example `docs/evaluations/a2-results.csv`) with this exact header:

```csv
reviewer_id,order_group,piece_id,form,task_a_sec,task_b_sec,task_c_sec,total_sec,errors_compile,errors_pitch,errors_bar,errors_stanza,errors_regression,errors_total,notes
```

### 5.3 Computing medians and recording the decision

1. **Aggregate per candidate form** across all recorded pieces:
   - `median_total_sec`: median of `total_sec` (plus per-task medians of `task_a_sec`, `task_b_sec`, and `task_c_sec` for diagnostic breakdown);
   - `sum_errors_total`: total sum of `errors_total`, and `median_errors_total`: median of `errors_total` per piece (plus breakdown by error category).
   - When multiple reviewers participate, also compute each reviewer's paired per-form medians to check whether results are consistent across individuals or driven by an outlier.
2. **Apply Decision A2:**
   - Candidate `.utq` (**U**) passes **if and only if** `median_total_sec(U) < median_total_sec(L)` **and** `sum_errors_total(U) <= sum_errors_total(L)` **and** `median_errors_total(U) <= median_errors_total(L)`.
   - Otherwise (including any tie), LaTeX commands and GABC remain.
3. **Record the outcome:**
   - Save the completed tables/CSV and summary report in `docs/evaluations/` (e.g. `docs/evaluations/a2-results.md`).
   - Once the human maintainer makes the decision, record it in [`docs/SPECIFICATION.md`](../SPECIFICATION.md#91-taken) (Section 9.1, referencing A2), update Section 9.2 (marking A2 complete), and update Section 1 and Section 7 if a `.utq` notation is adopted for Phase 3.
