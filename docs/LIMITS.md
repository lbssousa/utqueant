# Known limits

> This page consolidates the user-facing limits of **uTqueanT 0.x** across music engraving, GABC transcription, layout, and TeX/PDF accessibility.
> The [specification](SPECIFICATION.md) is authoritative for every rule and roadmap phase; see also the [transcription guide](TRANSCRIPTION.md) and [what works today](SPECIFICATION.md#11-what-works-today).

---

## 1. Musical features not engraved yet

The development branch engraves a single voice on a five-line staff, in both free-rhythm chant (`mode=free`) and [measured notation](../examples/corpus/README.md#measured-melodies) (`mode=measured`). It also engraves measured SATB on [two staves](../examples/corpus/09-satb.utq.tex) with two voices per staff or [four measured staves](../examples/corpus/09-satb-four.utq.tex) with one voice per staff, two measured voices on the only staff of a score, and a voice with an organ on three staves, [measured](../examples/corpus/26-organ-phrases.utq.tex) or in [free chant](../examples/corpus/28-free-chant-organ.utq.tex). Version 0.1.0 supports chant engraving only.

With several staves, `bar-text-padding` controls only the vertical clearance where text interrupts a group bar or mensurstrich. Use a non-negative number in staff spaces without a unit. The default is `0.25`, and `0` leaves only the text box clear. A large value can hide a whole stroke segment without changing the distance between staves.

`bar-text-distance` controls how near a hyphen or an extender may stand to such a stroke without interrupting it. It takes the same kind of number.

`bar-note-separation` (1.25), `bar-distance-before` (2.0) and `bar-distance-after` (2.0) take the same kind of number, and only affect measured music. The first is the least white between a bar and a note, the others the preferred white on each side. The least white is never given up, so a measure in a narrow column may be divided, or stop with an error, where it fitted before. Write a smaller `bar-note-separation` there. The small clef before a bar is always 1.0 from it, and not `bar-note-separation`. A tie cut at the end of a line goes up to the bar only if it is then at most 6 long, so on a loose line it ends before the bar.

| Feature | Current state | Planned phase | Workaround |
|---|---|---|---|
| **Tuplets across systems** | `\tuplet{N/D}{...}` (long form `\utqtuplet`) fits on one line. Use distinct integers N (2–16) and D (1–16), and at least two notes or rests in one voice. | No split planned | Widen the column or reduce the staff size. |
| **Other formations**, and rests of the chant in `mode=free` | Read and validated with `render=false`. Measured voices share a timeline in the model. Engraving supports a single voice, two measured voices on one staff, the two SATB formations and the voice with an organ above. | None | Use one staff for two voices, two or four for SATB, or three with `group=organ` on the lower two. |
| **Chords** | Engraved in `mode=measured`, also in two voices on one staff, and on the staves of an organ under free chant. Elsewhere (chant itself, reciting notes, additional notes in parentheses) the error says so. | Not decided | Write the single notes. |
| **Three notes within a second** | A chord such as `<ges' g' aes'>` needs a divided stem and stops with an error. | None | Respell a note, or leave one out. |
| **Side of a tie inside a chord** | In `<c' e'~ g'>4` the tie has the side that it would have with the whole chord tied. `tie=above` and `tie=below` belong to a `~` after the chord, and are an error here. A note cannot be tied over a chord that does not have it. | None | Write the `~` after the chord if the other notes change: it ties only those that both chords have. |
| **More than four staves** | Not engraved: the error says which formations are. `repeat-lyrics=auto` speaks of four staves or more, but only four can be tried today. | None | Use two or four staves. |
| **Repeated choral lyrics** | A voice gets a copy only if a note of its own starts with every syllable of every stanza. Polyphony with a rhythm of its own gets a warning instead. When several voices have lyrics of their own, nothing is copied. Texts under bars are not copied. A copy never adds slurs. | None | Write the slurs of each voice with its notes. Enter the lyrics of the voice with the IDs of its notes, or use `repeat-lyrics=false`. |
| **SATB breaks** | A break in one voice ends the whole system. It cannot cut a note, rest or tuplet in another voice. | Phase 4a | Choose a common onset or allow more width. |
| **Shared staves** | At most two voices, and only in measured music. While both voices are active, simultaneous clef, key and meter changes must match. Lyrics stack by voice below the staff. Automatic ties and slurs face outwards. Dense crossings and explicit curves on the same side may need more room. A tie turned towards the other voice passes beyond that voice's notes when they sound together. With `custos=true` the two *custodes* touch if the next notes are near each other. Different bars of the two voices at one instant are drawn one over the other. If two single notes begin together and one is an additional note in parentheses, a unison can lose a head or show its accidental twice, and the parentheses can touch the other note. They can also touch a whole note of a chord a third above. | Phase 4a | Repeat each change in both active voices, and write a bar in one of them only, except beside a change (next row). Use one staff for each voice in crowded passages. |
| **A wide bar with a change, on two and four staves of SATB** | If only some voices have a wide bar, such as `repeat-both`, `repeat-start` or `double`, a clef, key or meter change at the same place can touch its strokes or dots, or stand too near them. With `span=group` this can happen on every staff. | None | Write the same bar, with the same `span=`, in all the voices. |
| **Organ accompaniment** | One voice, measured or in free chant, above two organ staves (`group=organ`) with one voice on each, which may have chords. In measured music each of them can have two voices instead, also with chords. Two voices on an organ staff under free chant, an organ without a voice and chord symbols generated from the harmony are not engraved yet, and the reciting-note sign for organ scores is still open. | Phase 4b | Under free chant, write both voices as chords. |
| **Organ under free chant** | An organ note covers whole chant notes: several organ notes over one chant note, reciting notes on an organ staff, *quilismas*, additional notes and neumatic groups there give an error. Every note and chord shows its own accidentals, as in chant. A line cannot end inside an organ note, and the text of a reciting note does not go on to the next line. A tie that a line break divides is drawn only near its note, also if the note is held up to the end of the line. | Phase 4b, in part | Divide a long organ note with a tie where a line may end, and a long recited text between two reciting notes. |
| **`at=` with `\syl`** | `at=` needs the `id` of a chant note, and `\syl` gives none to its notes. | None | Write the numbers (`*3`), or enter those chant notes with `\utqnote[id=...]` and `\utqsyllable`. |
| **Chord symbols** | Written by the author with `\chord{G7}`, one for each note, in one row above the highest staff. A note needs an attack of its own for each symbol. Everything stands on the baseline: no raised degrees, and no stacked ones. A spelling that the package does not know is printed as written, with a warning. A character that the font does not have, such as `△` in the default one, is left out, and the warning names it. | Generation in phase 4b | Write two tied notes for two harmonies over one note. |
| **Chord symbols in chant** | Two symbols nearer than `chord-symbol-separation` (1.2 staff spaces) move their notes apart, also inside a neumatic group. | None | Write fewer symbols over a melisma, or use a smaller `chord-symbol-separation` or `chord-symbol-size`. |
| **Divisions over held organ notes** | A division gives no bar on the organ staves if an organ note or rest goes on through it. The log has a warning. | None | Divide the note with a tie at that place, or write two rests. |
| **A bar of measured music between the staves over held organ notes** | With `span=mensurstrich` in the voice, such a bar is an error if an organ note goes on through it, as with any other reach: it would cut the note. A division there is accepted. | None | Divide the note with a tie at that place. |
| **Bars between the staves without a meter** | A visible bar of the voice with `span=mensurstrich` ends the accidentals of the voice, but not those of the organ staves. | None | Write the same bar in both organ voices too. |
| **A *virgula* with a new clef** | The clef follows the *virgula* on the vocal staff and precedes the single bar on the organ staves, so the two clefs do not line up. | None | Write the change at another bar. |
| **Volta brackets, *segno*, and *coda*** | Not implemented (`repeat-start`, `repeat-end`, and `repeat-both` bars are supported). | *Segno*, *coda*, *Fine*, *Dal segno* and *D.C.*, then volta brackets, in release 0.3.0 ([plan](proposals/releases.md)) | Use bar marks (`\scorebar[above=...]{...}`) for simple labels. |
| **Fermatas on notes, and tempo marks** | Not implemented. Only bars have marks. | Release 0.3.0 ([plan](proposals/releases.md)) | Write the tempo as text above the score. |
| **A pickup in the middle of a score** | After a double bar inside a measure, the next note begins a new measure, so the automatic bars and beams after it are wrong. | Release 0.3.0 | Engrave the two sections as two scores, the second with `\partial`. |
| **Breves and measures of free length in measured music** | A breve is an error, and every change of meter is printed. | Release 0.3.0 | None for a recitation in measured music. |
| **Chant slurs between syllables, liquescence, and special note shapes other than *quilisma*** | In `mode=free`, only neumatic group slurs, phrasing slurs within a syllable, and `shape=quilisma` are engraved (in `mode=measured`, cross-syllable slurs are supported via `\utqslur`/`\slur` and `(`/`)`). | Later phase | Use `/` for groups within a syllable and `shape=quilisma` / `w` for *quilismas*. |
| **Automatic psalm syllable placement (Level 3)** | Only Level 1 (fully engraved verses) and Level 2 (reusable tones + pointed `utqverses`) are implemented. | After 1.0 ([psalmody design](proposals/psalmody.md)) | Use Level 1 (`\psalmpart`, `role=recite`) or Level 2 (`\utqdefinetonus` + `utqverses`). |
| **Mixed scores** (square notation above modern organ staves) | Not implemented (ordinary `gregoriotex` and `utqueant` scores already coexist in the same document). | Phase 4d (before 1.0) | Place `gregoriotex` and `utqueant` scores separately in the same document. |
| **Outside version 1.0** | Tablature, percussion, chord diagrams, part extraction, MIDI, MusicXML, MEI, cross-staff notes, nested tuplets, and adiastematic neumes. | Outside 1.0 | — |

---

## 2. GABC features not carried over

All unsupported GABC items are reported with file, line, and column (`warning` or `info`); nothing is dropped silently.

| GABC feature | Current behaviour | Workaround |
|---|---|---|
| **Rhythmic and expressive note signs** (*episema* `_`, *mora* `.`, *ictus* `'`, *circulus*, *semicirculus*, *musica ficta*, etc.) | Engraved as ordinary notes with a `note-sign-ignored` warning. | Polish the converted `.utq.tex` if you want editorial marks on bars. |
| **Liquescence, *oriscus*, *stropha*, *initio debilis*, and special hollow shapes** (`r0`, `G0r`, `gwr`, `gvr`, `ixr`) | Engraved as ordinary notes (or repeated ordinary notes for *distropha*/*tristropha*) with `liquescence-ignored` or `shape-ignored`. | For epenthetic hollow puncta (`r`), enable `hollow-notes=additional` (or CLI `--hollow-notes additional`). |
| **NABC, translations (`[...]`), above-staff text (`<alt>`, `[alt:...]`), choral signs (`[cs:...]`), GABC slurs/ledger lines, non-`ocba` braces** | Ignored with warnings (`nabc-ignored`, `translation-ignored`, `above-ignored`, `attribute-ignored`). | Convert to `.utq.tex` and add bar marks (`\utqmark`) or surrounding LaTeX text where needed. |
| **Fixed-width `[ocba:1;6mm]` and malformed `[ocba:...]` ranges** | Only valid range forms (`[ocba:1{]...[ocba:0}]` covering ≥ 2 consecutive notes without a bar between them) produce `accent-group=`; all others emit `attribute-ignored`. | Convert `[ocba:1;...]` to range form `[ocba:1{]...[ocba:0}]` in the GABC source, or set `accent-group=` in `.utq.tex`. |
| **Text colour (`<c>`) and underlining (`<ul>`)** | Ignored with `style-ignored` (italic, bold, small caps, and typewriter are kept). | Convert to `.utq.tex` and wrap syllables in `\textcolor{...}{...}` or `\underline{...}` by hand. |
| **Elision tag `<e>...</e>`** | Letters are printed as ordinary text with `elision-ignored`. | Use `~` or `<sp>ut</sp>`, `<sp>ot</sp>`, `<sp>dt</sp>` in sung syllables for GregorioTeX-matching elision ties. |
| **Manual/placed *custodes*** (`g+`, `z0`, `z+`, `z-`, `[nocustos]`) | Ignored with `custos-ignored` (`info`). | Enable `custos=true` on `\utqscore` (or `\utqsetup`) for automatic line-end *custodes*. |
| **Texts without notes after a line break** (other than A51 versicle signs `V/.`/`R/.`/`A/.`/`℣`/`℟` and A57 standalone `Ps.`) | Stay at the end of the line *before* the break with `text-before-break`, because bars stay with the note before them (A43, A61). | Write the text in the syllable of the next note, or edit the converted `.utq.tex`. |
| **TeX verbatim (`<v>...</v>`), GABC macros (`[nv:]`, `[gv:]`, `[ev:]`, `def-m`), and TeX in Gregorio headers** | Always dropped (`tex-ignored`) and never executed, for security and reproducibility. | Convert to `.utq.tex` and add LaTeX commands by hand in the converted file. |
| **GABC `language:` header** | Never used automatically to choose vowel rules. | Pass `lyric-language=...` to `\utqscore` / `\utqsetup`, or `--language` to `utqueant convert`. |

---

## 3. Engraving, spacing, and layout limits

- **Measure boundaries:** without `\meter` or `meter=`, the package leaves bar placement to the author. With a meter, an event that overflows a measure raises a warning. The package does not split the event into tied notes. Write the two durations and their tie explicitly, as in [piece 20](../examples/corpus/20-pickup.utq.tex).
- **Tied notes alone on a line:** in measured music, line breaks avoid a line with nothing but a note tied from the line before. Such a line remains if the only other choice is to divide a measure or to make another line very loose (stretched to about 6 times its preferred distances or more), or if the breaks of the author ask for it.
  *Workaround:* put a line break earlier, also inside the measure before.
- **Measured beams and line breaks:** a beam stops at a system break, even if grouped manually. A note left alone gets its flag back. A tuplet stays together, including when it contains rests.
- **`bar-text-offset=flexible` deferred past 0.1.0:** bar texts currently always use `bar-text-offset=strict` (the bar stays strictly centred between its neighbouring notes, pushing the notes apart when the text needs room). Printed evaluation of `flexible` (decision A5) comes after 0.1.0.
- **Ties towards ledger lines:** a tie that turns towards the staff from a note with ledger lines, such as one below a note above the staff, clears those lines with a deep, U-shaped arch. This also happens on a staff with one voice.
  *Workaround:* set `tie=above` or `tie=below` on the first note to turn the tie away from the staff.
- **Chord symbols and high notes:** all the symbols of a system stand in one row, so one very high note under a symbol raises all of them.
  *Workaround:* move that symbol to a neighbouring note, or put a line break there.
- **Short ties near ledger lines:** a very short tie of a single note can touch the ledger line of the next note. The ties of a chord do not.
  *Workaround:* widen the line.
- **Ties across a clef change** join two different heights. Those of a chord all pass the clef on the same side, and are steep. Many of them bend twice, like an S. Those of a wide chord can be deep on either side: 7 spaces beyond their ends for `<e g c' e' g'>64~` from `alto` to `treble_8`, and more than 8 for some chords with many accidentals. So can those of a chord with `tie=above` or `tie=below`, which is always obeyed; the log then has a warning. So can those of a chord on a staff with two voices, which stay on the side of their voice, without a warning. After a short chord of four notes, a tie may end more than one space from its note. The automatic tie of a single note turns to the better side too. Beside ledger lines it may go about 5.5 spaces beyond its ends. It can be much deeper, without a warning, with `tie=above` or `tie=below`, and on a staff with two voices, where it stays on the side of its voice: up to about 11 spaces with notes on the staff or a few ledger lines away, and up to about 18 with notes far outside the staff. There it can also touch the ledger line of its note.
  *Workaround:* ask for the other side with `tie=above` or `tie=below`, move the clef change, or put a line break there.
- **Ties of a chord across a change of key** pass over or under the new signature, and can be more than 10 spaces deep if their notes are far from the signs, for example `<a cis' ais'' b''>4.~` in the bass clef.
  *Workaround:* ask for the other side with `tie=above` or `tie=below`, or put the change of key at a line break.
- **Single-arch slurs and phrasing slurs:** every slur is a single arch, so wide melodic leaps inside a long melisma — or a full-height bar next to high notes (when a phrasing slur is below) or low notes (when above) — can produce a deep or lopsided curve.
  *Workaround:* split long melismas into smaller groups with `/`, try `melisma-slur=above` or `melisma-slur=none`, or use `neume-style=spacing`.
- **Narrow columns (long unsplit melismas and single-syllable last lines):** in narrow columns (for example 35–50 mm at 18 pt), a long melisma without `/` can leave one very loose line (or break inside a group), and a single syllable can occasionally be left alone on the last line. Very narrow columns (~20 mm or less at 18 pt, or ~26 mm under seven sharps, or where leading bars plus the first note do not fit) stop with a width-overflow error rather than shrinking margins or setting a bar-only line.
  *Workaround:* divide long melismas with `/`, lower `staff-size`, or place a manual `\scorebreak`.
- **Invisible bar between signs and a repeat:** in `\scorebar{maior}\scorebar{invisible}\key{2}\scorebar{repeat-start}`, the signature is further from the last bar than the `1.0` of [section 3.3](SPECIFICATION.md#33-repeat-bars), and much further at the end of a justified line.
  *Workaround:* leave out the invisible bar.
- **Wide organ bar under a bar of the chant after a recited text:** the `1.0` after the text is measured to the bar of the chant. An organ bar that is wider than that bar can begin up to `0.36` nearer: a `double` is at least `0.72` from the text under a *maior*, and `0.64` under an `invisible` bar, where a `single` is at least `0.92` from it.
- **Two consecutive bars:** two bars written back-to-back share the intra-group minimum distance (`0.35` spaces).
- **Bars after a recited text over several notes:** the end of a text that is sung on more than one note is taken at the least distance between these notes. On a loose line, a bar after it stands a little to the right of the middle.
- **Wide syllables vs inter-word spacing:** a wide syllable text pushes its note away from neighbouring notes, so two syllables can sit further apart than two words elsewhere on the line (the text never separates notes or neumatic groups inside a syllable).
- **Very narrow syllables between words vs psalmody parts:** inter-word text whitespace is derived from note spacing; between very narrow syllables (such as *i* and *a*) on tight lines, it can approach or exceed the minimum inter-part text distance (`2.5` spaces).
- **Ligature vowel division:** uTqueanT does not read OpenType ligature-caret tables yet; when a vowel falls inside a ligature such as `fi`, it uses a prefix-subtraction width estimate (check V2).
  *Workaround:* if a ligature's alignment looks slightly off in a particular font, mark the centre explicitly with `[...]`.
- **Uncalibrated provisional measures:** minimum distances, minimum room around bars, inter-part minimums, and line-break costs (including breaks inside recited text) are initial values awaiting printed calibration (check V5). The zigzag dimensions of the *quilisma* also await print evaluation.
- **Single-staff bar keys:** `affinity` only affects a `repeat-both` bar split at a line break, and `ink-center` only differs from `center` on repeat bars.

---

## 4. TeX, typography, and accessibility limits

- **Links inside a score:** `\href`, `\url` and `\hyperref[...]{...}` work in syllables, recited texts, texts under bars and marks. In a tagged document, such a link is not part of the structure of the score, so a screen reader may not find it.
  *Workaround:* repeat the link in the text around the score.
- **A link that begins or ends inside a ligature or a kerning pair** divides it, as a change of colour does: in `of\href{...}{fi}` the font cannot join the three letters, and in `A\href{...}{V}` they are further apart.
  *Workaround:* put the whole ligature or pair inside the link, or the whole syllable.
- **Document typography and `babel` punctuation rules:** converted texts are read with standard LaTeX category codes, but active typographic rules of the document language still apply — for example, `babel`'s French option inserts spaces before `;`, `:`, `!`, and `?`.
  *Workaround:* switch the active language around Latin scores (e.g. `\foreignlanguage{latin}{...}` or `\selectlanguage{latin}`).
- **Boxed/alternate asterisk forms:** `\textsuperscript{*}` (a box, like `\mbox{*}`) and `\textasteriskcentered` (U+2217) are not recognised as liturgical `*` signs by the bar-text rules, so they remain allowed in marks or under notes.
- **`\MakeUppercase` inside a user macro in `alt=`:** in a tagged document, after an `\includegraphics[alt=...]` image, `\MakeUppercase` hidden inside a user-defined macro no longer uppercases letters inside a score's `alt=` (LaTeX's `\pdf_purify:nN` alters `\MakeUppercase` globally).
  *Workaround:* write `\MakeUppercase{...}` directly inside `alt=`, or type the uppercase letters directly.
- **Untagged PDFs and screen readers:** without `\DocumentMetadata{tagging=on}`, uTqueanT writes marked content (`/Span` with `/Alt`), which lacks a PDF structure tree and may be ignored by screen readers.
  *Workaround:* enable `\DocumentMetadata{tagging=on, lang=...}` before `\documentclass` and compile twice.
- **Alternative text language:** `/Alt` inherits the document language (`lang=...`) even when `lyric-language` is another language, and `alt-prefix` does not translate automatically.
  *Workaround:* set `alt-prefix=` for the document's language, or provide a custom `alt={...}` description.
- **Internal score tagging:** each tagged score is currently exposed as a single `Figure` structure with `/Alt` (while keeping lyrics selectable/searchable as page text). Fine-grained internal structure tagging of scores is planned after version 1.0.
- **Older LaTeX tagging engines:** on LaTeX releases that support tagging but lack the newer `tagpdf` interfaces required by `utqueant.sty`, scores are left untagged with a warning.
- **TeX filename lookup quirks:** `\utqscore{foo.gabc}` resolves through TeX's file search, where `foo.gabc.tex` on `TEXINPUTS` can shadow `foo.gabc` (and TeX collapses consecutive spaces in filenames).
  *Workaround:* avoid naming files `<name>.gabc.tex` or using consecutive spaces in filenames.
- **CLI on Windows / case-insensitive filesystems:** the command-line preprocessor (`scripts/utqueant.lua`) has been tested on Linux (Nix and devcontainer); Windows and case-insensitive filesystems have not been verified yet.
