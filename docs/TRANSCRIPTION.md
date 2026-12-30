# Chant transcription guide

> This guide walks through transcribing Gregorian chant into modern notation with **uTqueanT 0.x**, from a GABC source to a finished multi-page PDF.
> The [specification](SPECIFICATION.md) has the exact rules and always prevails. See [known limits](LIMITS.md) for features not implemented yet and practical workarounds.

A complete, ready-to-compile multi-page showcase is in [`examples/chant/`](../examples/chant/README.md):

- [`examples/chant/populus-sion.gabc`](../examples/chant/populus-sion.gabc) — introit *Pópulus Sion* (GABC source) and its preprocessed [`populus-sion.utq.tex`](../examples/chant/populus-sion.utq.tex);
- [`examples/chant/psalm-tone.gabc`](../examples/chant/psalm-tone.gabc) — illustrative psalmody and elision example (*Laudáte Dóminum* and *Glória Patri*) and its preprocessed [`psalm-tone.utq.tex`](../examples/chant/psalm-tone.utq.tex);
- [`examples/chant/chant-booklet.tex`](../examples/chant/chant-booklet.tex) — four-page tagged PDF booklet combining direct GABC, converted `.utq.tex`, Level 1 and Level 2 psalmody, multi-stanza chant, *custos*, elision ties, and accessibility controls.

---

## 1. Choosing a workflow

uTqueanT supports two equivalent ways of engraving a `.gabc` file. Both use the same Lua reader and produce the exact same musical model and PDF geometry.

### Direct inclusion (`\utqscore{file.gabc}`)

Pass a `.gabc` file directly to `\utqscore` in your LuaLaTeX document:

```latex
\utqscore{populus-sion.gabc}
\utqscore[breaks=auto, lyric-language=portuguese]{kyrie.gabc}
```

- Requires **no shell escape** (`lualatex -no-shell-escape`) and no external binary.
- Compiles in a **single LuaLaTeX run** (a second run is only needed for `/BBox` coordinates in a [tagged document](#9-accessible-multi-page-documents) or ordinary LaTeX cross-references).
- Every score setting from [section 2.4 of the specification](SPECIFICATION.md#24-settings) can be passed in `[...]`, including `breaks=respect|auto` and `hollow-notes=ignore|additional`.
- Best when the GABC file is already clean and you do not need to edit the generated modern score by hand.

### Command-line conversion (`utqueant check` and `utqueant convert`)

To inspect diagnostics before typesetting, or to produce a readable, editable `.utq.tex` LaTeX fragment, use the `texlua` preprocessor (`scripts/utqueant.lua`, or `just utqueant` from the repository root):

```sh
texlua scripts/utqueant.lua check examples/chant/populus-sion.gabc
texlua scripts/utqueant.lua convert examples/chant/populus-sion.gabc
```

`convert` writes `populus-sion.utq.tex` beside the source by default. Include it in LaTeX with the same command:

```latex
\utqscore{populus-sion.utq.tex}
```

Key command-line options:

| Option | Subcommand | Effect |
|---|---|---|
| `-o`, `--output FILE` | `convert` | Write to `FILE` instead of `<source>.utq.tex` |
| `--breaks respect\|auto` | `check`, `convert` | Keep GABC line breaks (`respect`, default) or ignore them (`auto`) |
| `--hollow-notes ignore\|additional` | `check`, `convert` | Ignore hollow puncta (`ignore`, default) or transcribe `r` as `function=additional` |
| `--language LANG` | `convert` | Write `lyric-language=LANG` into the generated score (otherwise the document's setting applies; the GABC `language` header is never used) |
| `--info` | `check`, `convert` | Print `info` messages too, not just their count |
| `--report FILE.json` | `check`, `convert` | Write a machine-readable JSON report with every diagnostic (including `info`) |
| `--force` | `check`, `convert` | Overwrite a hand-edited `.utq.tex` file, a file not originally written by `utqueant`, or a `--report` target that is not an existing uTqueanT report |
| `-h`, `--help`, `--version` | either | Print usage help or version |

#### Tamper protection, staleness warnings, and independence

A generated `.utq.tex` file carries two SHA-256 hashes (see [`examples/chant/populus-sion.utq.tex`](../examples/chant/populus-sion.utq.tex)):

- **`% body-sha256: ...`** in the header covers the file itself. If you polish the `.utq.tex` file by hand, `utqueant convert` refuses to overwrite it unless you pass `--force`.
- **`\utqsource[format=1, sha256=...]{populus-sion.gabc}`** records the hash of the `.gabc` source. When LuaLaTeX compiles the `.utq.tex` file and finds the source next to it with a different hash, the package warns that the source has changed so you remember to reconvert. If the `.gabc` file is not present, there is no warning: `.utq.tex` compiles standalone without the source or the CLI tool.
- Because `.utq.tex` describes only musical content — never font metrics, coordinates, or automatic line breaks — you can include the same `.utq.tex` at different column widths, music fonts, or staff sizes without running `convert` again (as [`chant-booklet.tex`](../examples/chant/chant-booklet.tex) does in Section 1).

---

## 2. Reading GABC diagnostics

Nothing in a GABC source is silently dropped. Every diagnostic has the form `file:line:column: severity: message` (1-based line and UTF-8 character column) and one of three severities:

| Severity | Meaning | Effect on `convert` / `\utqscore` |
|---|---|---|
| `error` | Malformed syntax or an empty score with nothing to engrave (`no-music`). | Stops conversion (exit status `1`, keeping any previous `.utq.tex`) and prevents the score from engraving in LaTeX. |
| `warning` | The source is unambiguous, but a sign, attribute, or layout detail cannot be engraved or is suspicious. | Conversion succeeds (exit status `0`) and LaTeX engraves the score. |
| `info` | Nothing sung is lost: the source only selects square-notation shapes (`virga`, `punctum inclinatum`, `W`), redundant accidentals, or square-notation layout hints (`<clear>`, `<pr>`, manual *custos*). | Suppressed by default on stderr (only the count is shown); pass `--info` or `--report` to inspect them. |

CLI exit statuses are `0` (no errors, even with warnings), `1` (source errors), `2` (invalid command-line usage), and `3` (file I/O error or refused overwrite).

### Common warnings in practice

Running `utqueant check` on [`examples/chant/populus-sion.gabc`](../examples/chant/populus-sion.gabc) reports typical warnings for a traditional Solesmes-style GABC file:

```text
examples/chant/populus-sion.gabc:6:37: warning: the mora is not engraved
examples/chant/populus-sion.gabc:6:129: warning: the liquescent note is engraved as an ordinary one
examples/chant/populus-sion.gabc:6:153: warning: the episema is not engraved
examples/chant/populus-sion.gabc:7:85: warning: the ictus is not engraved
...
examples/chant/populus-sion.gabc: 0 errors, 31 warnings, 10 info (--info shows them)
```

Frequent warning codes to recognise (see also [known limits](LIMITS.md#2-gabc-features-not-carried-over)):

- **`note-sign-ignored`:** *mora* (`.`), horizontal *episema* (`_`), vertical *ictus* (`'`), and other note signs not engraved in 0.x.
- **`liquescence-ignored`:** liquescent notes (`~`, `<`, `>`) engraved as ordinary noteheads.
- **`shape-ignored`:** *oriscus*, *stropha*, *initio debilis*, or hollow puncta (`r`) when `hollow-notes=ignore` (the default).
- **`attribute-ignored`:** unsupported brackets/braces/choral signs/slurs (`[ob:...]`, `[cs:...]`, `[oslur:...]`, etc.) or invalid/fixed-width `[ocba:...]`.
- **`text-before-break`:** text without notes written after a line break (`z`/`Z`) other than A51 versicle signs or standalone `Ps.`; it remains at the end of the line *before* the break.
- **`above-ignored` / `translation-ignored` / `tex-ignored`:** `<alt>`, `[translation]`, and `<v>...</v>` TeX code are never executed or engraved.

### Inspecting diagnostics

- **CLI:** add `--info` to list `info` messages on stderr, or `--report score.json` to write a version-1 JSON report containing `counts` and the full `diagnostics` array (each entry has `file`, `line`, `column`, `code`, `severity`, `message`).
- **Direct `\utqscore{file.gabc}`:** errors are printed in full on the terminal and in the `.log` file, followed by one LaTeX error. Warnings produce a single summary warning on the terminal (`0 errors, 31 warnings, 10 info`) and list each distinct warning once in the `.log` file with all of its `line:column` locations.

---

## 3. Pitches, clefs, keys, and neumes

### Clefs and key signatures from GABC

- Every GABC score is transcribed onto a modern five-line **treble clef**.
- Without transposition, a GABC **C clef** (`c1`–`c4`) places `c''` on that staff line, and an **F clef** (`f1`–`f4`) places `f'` on that staff line. Mid-score GABC clef changes adjust how subsequent GABC pitch letters are read without changing the modern treble clef.
- A GABC **flat clef** (`cb3`, `cb4`, …) produces a key signature of **one flat** (`key=-1`, B flat). A later clef without a flat clears the signature (`\utqkey{0}`), and a later flat clef restores it (`\utqkey{-1}`).
- If notes appear before any clef in GABC, uTqueanT assumes `c3` (matching Gregorio) and emits a `no-clef` warning.

### Accidentals

- In a GABC source, an accidental (`x`, `#`, `y`) remains in force at that pitch until the **end of the word**, the **next bar**, or another accidental/natural at that pitch — whichever comes first. A natural cancels a flat clef too.
- In modern chant output, **each note** whose pitch differs from the active key signature prints its own accidental (free-rhythm chant does not carry accidentals across a bar or note automatically).

### Neumatic groups and slurs

Notes belonging to the same neumatic group are engraved closer together (`0.7` staff spaces preferred) than separate groups (`2.7` spaces), syllables (`3.0`), or words (`3.3`).

- **From GABC:** `/`, `//`, spaces, and `/[n]` (for *n* > 0) separate neumatic groups; `!`, `/!`, and `/0` keep notes in the same group. Repeated shapes (`gss`, `gsss`, `gvv`, `gvvv`) expand to separate notes inside one group.
- **In handwritten LaTeX:** separate groups inside `\syl` with `/`, or tag consecutive `\utqnote` commands with `neume=<name>`:

```latex
\begin{utqueant}
  \clef{treble}
  \syl{Al-}{g' a'} \syl{le-}{b' c''} \syl{lú-}{d'' c'' / b' a' / g' a' b'} \syl{ia.}{a'}
  \scorebar{finalis}
\end{utqueant}
```

Relevant settings:

| Setting | Values | Default | Effect |
|---|---|---|---|
| `neume-style` | `slur`, `spacing` | `slur` | `slur` draws a slur over each group of 2+ notes; `spacing` removes all slurs (including phrasing slurs) while keeping group spacing |
| `melisma-slur` | `below`, `above`, `none` | `below` | Phrasing slur across long multi-group melismas (`above` flips group slurs below and phrasing slurs above; `none` removes only phrasing slurs) |
| `melisma-groups` | integer ≥ 2 | `3` | Minimum number of groups in one syllable that triggers a phrasing slur |
| `melisma-extender` | `true`, `false` | `true` | Draws a baseline extender under a final syllable (no trailing `-`) spanning 2+ notes |

### The *quilisma*

A *quilisma* is drawn as a four-stroke zigzag in the place of the notehead, identical across all music fonts:

- **In GABC:** `w` (for example `gwh` in `populus-sion.gabc`) and *quilisma quadratum* `W` (with an `info` diagnostic).
- **In `\syl`:** append `w` directly after the note's pitch, accidental, and octave: `\syl{a}{g' a'w b'}` or `\syl{a}{a' bes'w c''}`.
- **In `\utqnote`:** `shape=quilisma`, as in `\utqnote[id=n19, shape=quilisma]{b'}`.

---

## 4. Bars, liturgical signs, and `Ps.`

### Division bars

| GABC | uTqueanT bar type | Default (`bar-style=gregorio`) | `bar-style=compact` |
|---|---|---|---|
| `` ` `` | `virgula` | Breath-mark comma on top line | Same |
| `^` | `minimis` | Short stroke above top line (+2.25 to +2.75) | Crosses top line (+1.75 to +2.25) |
| `,` | `minima` | Crosses top line (+1.2 to +2.8) | Same |
| `;` | `minor` | Middle three spaces (−1.5 to +1.5) | Inner two spaces (−1 to +1) |
| `:` | `maior` | Full staff (−2 to +2) | Same |
| `:?` | `maior-dotted` | Full staff, dotted | Same |
| `::` | `finalis` | Full staff, double stroke | Same |
| `;1`–`;8`, `,1`–`,8` | `dominican(1)`–`dominican(8)` | 1.5-space Dominican bars (within staff-line limit) | Same |

Handwritten scores can also use `single`, `double`, `final`, `invisible`, `repeat-start`, `repeat-end`, `repeat-both`, and custom bar types defined with `\utqnewbar{name}{from=..., to=..., strokes=..., style=..., base=...}`.

### Dagger (`†`) and star (`*`) under bars

`†` and `*` are **lyric elements attached to a bar**, never marks above the staff and never inside a note's syllable or inside a word:

- In handwritten shorthands, write `\syl{†}{minima}` or `\syl{*}{minor}` (pass `id=b1` if another stanza or a mark refers to that bar).
- In linked elements, attach to a bar by identifier: `\utqsyllable[bar=b1, stanza=1]{*}`.
- Writing `†` or `*` inside a note's syllable (such as `\syl{* Tecum}{a'}`) or as a mark on `\scorebar[above=*]{minor}` is an error. (Use `\mbox{*}` if you genuinely need a literal footnote asterisk.)

### Versicle, response, antiphon, and cross signs

| Sign | Written in score text | `\utqsign` name | Copied text / bookmark |
|---|---|---|---|
| Dagger | `†` | `\utqsign{dagger}` | `†` |
| Star | `*` | `\utqsign{star}` | `*` |
| Cross | `✠` | `\utqsign{cross}` | `✠` |
| Versicle | `V/.`, `℣` | `\utqsign{versicle}` | `℣` |
| Response | `R/.`, `℟` | `\utqsign{response}` | `℟` |
| Antiphon | `A/.` | `\utqsign{antiphon}` | `A/` |

- `V/.`, `R/.`, and `A/.` are recognised at the start of a text (the full stop is printed after the sign); `℣`, `℟`, `†`, `*`, and `✠` are recognised anywhere.
- When `V/.`, `R/.`, `A/.`, or `✠` opens a syllable with following text (e.g. `\syl{V/. Dó-}{g'}`), the sign sits before the note and the following text is centred on its vowel as usual. Use `[℣]` to centre the sign itself on the note.
- `\utqsign{...}` works anywhere in the document — prose, section headings, running heads (including uppercase), `alt=`, and `hyperref` bookmarks.
- **`sign-font=gregorio`** (default) uses Gregorio's `greextra` font when `gregoriotex` is installed (without loading `gregoriosyms`). If `greextra` is not installed, or with **`sign-font=text`**, uTqueanT falls back to the active text font with one informational note in the log.

### Versicle signs after line breaks (A51) and standalone `Ps.` (A57)

In GABC, bars belong to the line of the note before them, so a generic text without notes after a line break (`z`/`Z`) stays at the end of the line *before* the break (with a `text-before-break` warning). Two liturgical patterns are handled automatically instead:

1. **Standalone versicle/response/antiphon signs after a break (A51):** in `(::Z) <sp>V/</sp>.() Dó(h)mi(h)ne`, when `breaks=respect` and a note follows, the sign moves to the start of the next note's syllable on the new line, preserving vowel alignment.
2. **Standalone `Ps.` anywhere (A57):** exact `Ps.` without notes (with any GABC styles such as `<i>Ps.</i>`), whether in a bar syllable (`<i>Ps.</i>(::) Qui(ehg)` in `populus-sion.gabc` and `psalm-tone.gabc`) or in empty parentheses (`(::) <i>Ps.</i>() Qui(ehg)`), before or after a line break, under both `breaks=respect` and `breaks=auto`, always moves to the start of the next note's syllable when a note follows. (With extra text such as `Ps. 79.`, or with no following note, it stays under the bar.)

---

## 5. Lyrics, vowel centring, and elision ties

### Vowel centring and languages

By default (`lyric-centering=vowel`), each syllable is typeset whole (preserving kerning and ligatures) and centred on its vowel group according to `lyric-language` (default `latin`). Built-in rules in `data/utqueant-vowels.dat` cover:

- `latin` (aliases: `la`, `lat`, `Latin`)
- `portuguese` (aliases: `pt`, `por`, `brazil`, `brazilian`, `Portuguese`)
- `english` / `en` (aliases: `English`, `eng`)
- `cu` — Church Slavonic (aliases: `polish`/`pl`, `czech`/`cs`, `slovak`/`sk`, `slavic`, `church slavonic`, etc.)
- `hu` — Hungarian (aliases: `hungarian`, `Hungarian`, `hun`)

Other languages fall back to `latin` with a warning. Note that a GABC `language:` header is never read automatically: pass `lyric-language=...` to `\utqsetup` / `\utqscore`, or `--language` to `utqueant convert`.

- **Manual centring:** wrap the desired centre in `[...]` in LaTeX (`\syl{Q[ua]-}{g'}`), or `{...}` in GABC (transcribed as `[...]`).
- **Whole-syllable centring:** set `lyric-centering=syllable`.
- **Automatic hyphens:** end a non-final syllable with `-` (such as `Glo-`); uTqueanT places and stretches hyphens automatically after line justification.

### Elision ties

uTqueanT reproduces GregorioTeX's undertie, overtie, and doubletie geometry:

| Mechanism | Result | Where it works |
|---|---|---|
| `~` in ordinary sung syllables | Draws the tie selected by `lyric-tie` (`undertie` by default, `overtie`, or `doubletie`) | Ordinary sung notes in LaTeX and GABC (`lau(j)dá(j)te~e(j)um`) |
| `\utqundertie`, `\utqovertie`, `\utqdoubletie` | Always draws undertie, overtie, or doubletie explicitly | Inside scores, prose, headings, `alt=`, `hyperref` bookmarks |
| GABC `<sp>ut</sp>`, `<sp>ot</sp>`, `<sp>dt</sp>` | Transcribed as `\utqundertie{}`, `\utqovertie{}`, `\utqdoubletie{}` in sung note syllables | GABC sung syllables (`psalm-tone.gabc`) |
| GABC `<sp>~</sp>` or `$~` | Literal tilde (`\textasciitilde{}`), never a tie | GABC text |

Important rules for elision ties:

- On **reciting notes** (`role=recite`), **bar texts**, **marks**, and inside **`utqverses`**, `~` stays TeX's non-breaking space (so recited passages never break across lines at a `~`). Use `\nobreakspace` for a non-breaking space inside an ordinary sung syllable, and `\textasciitilde` for a literal `~`.
- Under `lyric-centering=vowel`, a syllable containing an elision tie (and no explicit `[...]`) is centred on the midpoint of the first tie.
- Ties inherit the active text colour (both `\textcolor` and `fontspec`'s `Color=`), copy from the PDF as `‿` (U+203F), `⁀` (U+2040), or `⁀‿`, and are read as word spaces in automatic alternative text (`et~in` → `et in`).

```latex
\begin{utqueant}[lyric-tie=overtie]
  \clef{treble}
  \syl{Lau-}{g'} \syl{dá-}{a'} \syl{te~e-}{c''} \syl{um}{c''}
  \syl{o-}{b'} \syl{mnes}{c''} \syl{pó-}{a'} \syl{pu-}{a'} \syl{li.}{g'}
  \scorebar{finalis}
\end{utqueant}
```

---

## 6. Line breaks and optional *custos*

### Line breaks

- **From GABC:** `breaks=respect` (default) keeps GABC `z` as `\utqbreak` (justified line) and `Z` as `\utqbreak[justify=false]` (unjustified line). Set `breaks=auto` (or `--breaks auto`) to discard all GABC breaks and let uTqueanT choose optimal breaks for your column width.
- **In handwritten scores:** insert `\scorebreak` (or `\utqbreak`) for a justified forced break, or `\scorebreak[justify=false]` (or `\utqbreak[justify=false]`) for an unjustified break.
- The last line of a score is left ragged at its natural spacing by default; set `justify-last=true` to stretch the final line to the right margin.

### Optional *custos*

A *custos* is **disabled by default** (`custos=false`), including for GABC scores. Enable it per score or globally with `custos=true`:

```latex
\utqscore[custos=true]{populus-sion.gabc}
```

When enabled:

- Every system except the last ends with a vector *custos* showing the pitch of the next line's first note (including a repeated reciting note on a multi-line recitation), drawn identically across Bravura, Leland, and any SMuFL font.
- It uses the next line's clef, adds a normal-size accidental if and only if the next line's first note prints one, and follows any courtesy clef or key signature at the break.
- One-line scores and the last system of any score have no *custos*.
- Manual GABC *custos* tokens (`g+`, `z0`, `z+`, `z-`, `[nocustos]`) are ignored with an `info` entry; use `custos=true` instead.

---

## 7. Psalmody

uTqueanT supports three complementary ways to engrave psalmody: directly from GABC, fully engraved verses (Level 1), and reusable tones with pointed verses (Level 2).

### Psalmody from GABC

In GABC sources (see [`examples/chant/psalm-tone.gabc`](../examples/chant/psalm-tone.gabc)):

- **`r1`** (*accentus*) on a note gives `function=accent` unconditionally.
- **`[ocba:1{]...[ocba:0}]`** (range form spanning 2+ notes with no intervening bar) gives `accent-group=` unconditionally.
- **`r`** (*punctum cavum*) is ignored by default (`hollow-notes=ignore`). Enable `hollow-notes=additional` (or CLI `--hollow-notes additional`) to transcribe hollow puncta as `function=additional` (epenthetic additional notes).

Combine with display settings when engraving:

```latex
\utqscore[
  hollow-notes=additional,
  accent-signs=true,
  additional-notes=parentheses,
  additional-size=small,
]{psalm-tone.gabc}
```

### Level 1: fully engraved verses

Use `\psalmpart{...}` (or `part=` on `\utqnote`) to mark the structural parts of a tone: `intonatio`, `tenor`, `flexa`, `mediatio`, and `terminatio`. uTqueanT automatically sets wider space between parts (`5.0` spaces between notes, `4.0` between texts), prefers breaking lines after `mediatio` and then `flexa`, and keeps cadences unbroken whenever possible.

```latex
\begin{utqueant}[
  recite-note=breve-wide,
  part-names=true,
  accent-signs=true,
]
  \clef{treble}
  \psalmpart{intonatio}
    \syl{Dó-}{g'} \syl{nec}{a'}
  \psalmpart{tenor}
    \syl[role=recite]{ponam inimícos tuos in terra vivéntium et in consílio justórum atque in omni congregatióne}{c''}
  \psalmpart{flexa}
    \syl[function=accent]{Dó-}{c''} \syl{mi-}{a'} \syl{ni}{a'}
    \syl{†}{minima}
  \psalmpart{tenor}
    \syl[role=recite]{scabéllum pedum tuórum per ómnia}{c''}
  \psalmpart{mediatio}
    \syl[function=accent]{sǽ-}{d''} \syl{cu-}{c''} \syl{la:}{c''}
    \syl{*}{minor}
  \psalmpart{tenor}
    \syl[role=recite]{virgam virtútis tuæ emíttet Dóminus ex Sion: domináre in médio inimicórum tuórum in sǽcula}{c''}
  \psalmpart{terminatio}
    \syl[function=preparatory]{sæ-}{b'} \syl[function=preparatory]{cu-}{c''}
    \syl[function=accent]{ló-}{a'} \syl{rum.}{g'}
    \scorebar{finalis}
\end{utqueant}
```

Key Level 1 settings and note attributes:

- **`role=recite` and `recite-note=`:** `double-whole` (default), `breve`, `breve-wide` (hollow variable-width square breve matching the recited text), or `breve-wide-filled` (filled variable-width square breve). Recited passages longer than one line break automatically between words while repeating the reciting note (and its accidental).
- **`function=preparatory|accent|additional`:** marks the role of cadence notes.
- **`additional-notes=auto|parentheses` (default `auto`):** under `auto`, `function=additional` notes appear in parentheses when unsung (as in a textless tone formula) or sung by only some stanzas, and as ordinary notes when every stanza sings on them; `parentheses` always shows parentheses. **`additional-size=small`** (default `normal`) scales parenthesised additional notes to `0.75`.
- **`accent-signs=true` (default `false`):** draws acute accents over `function=accent` notes and curly braces with an acute accent over `accent-group=` spans.
- **`part-names=true` (default `false`):** prints `Intonatio`, `Tenor`, `Flexa`, `Mediatio`, `Terminatio` above the first note of each part.

### Level 2: reusable tones and pointed verses

Define a psalm tone once (in the preamble or body) with `\utqdefinetonus{name}{body}`, engrave it anywhere with `\utqtonus[options]{name}`, and follow it with pointed text verses in `utqverses` (see [`examples/chant/chant-booklet.tex`](../examples/chant/chant-booklet.tex), Section 4):

```latex
\utqdefinetonus{tonus-viii}{
  \psalmpart{intonatio}  \utqnote{g'} \utqnote{a'}
  \psalmpart{tenor}      \utqnote[role=recite]{c''}
  \psalmpart{flexa}      \utqnote[function=accent]{c''} \utqnote{a'}
  \syl{†}{minima}
  \psalmpart{tenor}      \utqnote[role=recite]{c''}
  \psalmpart{mediatio}   \utqnote[function=accent, accent-group=med]{d''}
                         \utqnote[function=additional, accent-group=med]{c''}
                         \utqnote[accent-group=med]{c''}
  \syl{*}{minor}
  \psalmpart{tenor}      \utqnote[role=recite]{c''}
  \psalmpart{terminatio} \utqnote[function=preparatory]{b'}
                         \utqnote[function=preparatory]{c''}
                         \utqnote[function=accent, accent-group=fin]{a'}
                         \utqnote[function=additional, accent-group=fin]{a'}
                         \utqnote[accent-group=fin]{g'}
  \scorebar{finalis}
}

\begin{utqverses}[
  tonus=tonus-viii,
  tonus-options={recite-note=breve-wide-filled, accent-signs=true, additional-size=small},
]
  \psalmverse{Dixit Dóminus Dómino \acc{me}o: \mediatio\ Sede a \prep{de}\prep{xtris} \acc{me}is.}
  \psalmverse[number={}]{Glória Patri, et \acc{Fí}lio, \mediatio\ et Spirí\prep{tu}\prep{i} \acc{Sanc}to.}
\end{utqverses}
```

`utqverses` commands and options:

- **Commands inside `utqverses`** (long names `\utqverse`, `\utqaccent`, `\utqprep`, `\utqflexa`, `\utqmediatio` also work): `\psalmverse[number=...]{...}` (`number={}` suppresses numbering without incrementing the counter; `number=2a.` prints a custom label), `\acc{...}` (`accent-style`, default `\bfseries`), `\prep{...}` (`preparatory-style`, default `\itshape`), `\flexa` (`†`), and `\mediatio` (`*`).
- **Options on `utqverses`:** `tonus=`, `tonus-options=`, `start=1`, `numbers=true`, `accent-style=\bfseries`, `preparatory-style=\itshape`, `verse-font=` (empty inherits `lyric-font`), `verse-skip=3pt plus 1pt minus 1pt`, `verse-indent=1.5em`, and `sign-font=gregorio|text`.

---

## 8. Writing or polishing scores by hand

### Shorthands vs linked elements

Inside `utqueant`, every shorthand has a long `\utq...` equivalent and builds the same linked model:

| Task | Shorthand (inside `utqueant`) | Linked command |
|---|---|---|
| Initial/changed clef | `\clef{treble}` | `\utqstaff[id=s1, clef=treble]`, `\utqclef{bass}` |
| Initial/changed key | `\key{-1}` | `\utqstaff[id=s1, key=-1]`, `\utqkey{0}` |
| Notes and syllables | `\syl{Glo-}{g' a'}` | `\utqnote[id=n1]{g'}`, `\utqsyllable[note=n1, last=n2]{Glo-}` |
| Bar with lyric sign | `\syl{†}{minima}` | `\utqbar[id=b1]{minima}`, `\utqsyllable[bar=b1]{†}` |
| Bar with marks | `\scorebar[above=✠]{maior}` | `\utqbar[id=b1]{maior}`, `\utqmark[bar=b1, side=above]{✠}` |
| Forced line break | `\scorebreak[justify=false]` | `\utqbreak[justify=false]` |
| Psalm tone part | `\psalmpart{tenor}` | `\utqnote[part=tenor]{c''}` |

Use **shorthands** for quick single-stanza scores. Use **linked elements** when:

- polishing a converted `.utq.tex` file (which always uses linked elements with `origin=line:col`),
- setting **multiple stanzas** under one melody (attach each stanza with `stanza=1`, `stanza=2`, … and attach per-stanza bar texts via `\utqsyllable[stanza=2, bar=b2]{*}`, as in Section 5 of [`examples/chant/chant-booklet.tex`](../examples/chant/chant-booklet.tex)), or
- placing a mid-score `\utqclef` or `\utqkey` inside a melisma.

Available clefs in handwritten scores are `treble`, `treble_8`, `bass`, `alto`, and `tenor`; key signatures range from `-7` (seven flats) to `7` (seven sharps). Pitches follow LilyPond absolute notation (`c` below middle C, `c'` middle C, `c''` one octave above; sharps `fis`/`fisis`, flats `bes`/`beses`, with `es`/`as` accepted alongside `ees`/`aes`; no duration numbers in free rhythm).

### Fonts, staff sizes, and column widths

Settings can be passed to `\usepackage[...]{utqueant}`, `\utqsetup{...}`, `\utqscore[...]{...}`, or `\begin{utqueant}[...]` — the most local setting wins:

```latex
\utqsetup{
  music-font=Bravura,   % default; Leland is the second tested SMuFL font
  staff-size=18pt,      % default height of the five-line staff
  lyric-font=\normalfont,
}

% Re-engrave an already converted score in a narrower column with Leland:
\begin{minipage}{130mm}
  \utqscore[music-font=Leland, staff-size=16pt]{populus-sion.utq.tex}
\end{minipage}
```

---

## 9. Accessible multi-page documents

Every engraved score includes an alternative text for screen readers while keeping the sung lyrics as real selectable and searchable text on the page (via PDF `/Alt`, not `/ActualText`).

To produce an accessible multi-page PDF booklet (see [`examples/chant/chant-booklet.tex`](../examples/chant/chant-booklet.tex)):

```latex
\DocumentMetadata{tagging=on, lang=en}  % must precede \documentclass
\documentclass[11pt,a4paper]{article}
\usepackage[margin=24mm]{geometry}
\usepackage{fontspec}
\setmainfont{EB Garamond}
\usepackage{utqueant}

\begin{document}
  \utqscore{populus-sion.gabc}

  \begin{utqueant}[alt={Gloria Patri on an illustrative melody}]
    \clef{treble}
    \syl{Gló-}{g'} \syl{ri-}{a'} \syl{a}{c''} \syl{Pa-}{b'} \syl{tri.}{a'}
    \scorebar{finalis}
  \end{utqueant}

  % Purely decorative motif already described in prose:
  \begin{utqueant}[artifact=true, staff-size=15pt]
    \clef{treble}
    \syl{}{g' a' c'' / b' a' g'}
    \scorebar{finalis}
  \end{utqueant}
\end{document}
```

Compile **twice** with LuaLaTeX without shell escape so tagged PDF `/BBox` coordinates (and running headers) settle:

```sh
lualatex -no-shell-escape chant-booklet.tex
lualatex -no-shell-escape chant-booklet.tex
```

(Or `just typeset examples/chant/chant-booklet.tex` twice from the repository root; the PDF goes to `build/`.)

Accessibility settings at a glance:

- **Automatic text (default):** prefixes the joined lyrics with `alt-prefix` (default `Musical score`, giving e.g. `Musical score: Pópulus Sion...`). `†` and `*` are omitted; `V/.`, `R/.`, `A/.`, and `✠` become `℣.`, `℟.`, `A/.`, and `✠`; elision ties become word spaces; *custodes* and melisma extenders do not alter the text.
- **`alt={...}`:** supplies a custom description for one score (put text containing commas or brackets in braces).
- **`alt-prefix=...`:** changes the automatic prefix (for example `alt-prefix=Partitura` or `alt-prefix={Partition :}`). It does not automatically switch with the document language.
- **`artifact=true`:** marks a decorative score as an artifact (omitted from the tagged structure tree; overrides `alt=`).
- **Multi-page scores:** in a tagged document, all systems of a score belong to a single `Figure` structure even across a page break (the `/BBox` attribute is omitted when systems span pages). Without `\DocumentMetadata{tagging=on}`, uTqueanT writes `/Span` marked content with `/Alt`, which screen readers may ignore.
