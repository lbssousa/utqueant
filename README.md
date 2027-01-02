# uTqueanT

[![Tests](https://github.com/lbssousa/utqueant/actions/workflows/tests.yml/badge.svg?branch=main)](https://github.com/lbssousa/utqueant/actions/workflows/tests.yml)

**Modern music notation for LuaLaTeX, at home with chant**

Modern music engraving inside LuaLaTeX, with the care GregorioTeX gives to square notation: syllables centred on their vowels, bars of any size, and symbols aligned with them.

> **Experimental.** Version 0.1.0 engraves one voice of free-rhythm chant. The development branch also engraves measured melodies, two voices on one staff, SATB on two or four staves, and a voice with an organ. Commands may still change before 1.0. See [what works today](docs/SPECIFICATION.md#11-what-works-today), [known limits](docs/LIMITS.md) and the [changelog](CHANGELOG.md).

```latex
\documentclass{article}
\usepackage{fontspec}
\setmainfont{EB Garamond}
\usepackage{utqueant}
\begin{document}
\begin{utqueant}
  \clef{treble}
  \syl{Glo-}{g'} \syl{ri-}{a' b'} \syl{a}{a'}
  \syl{†}{minima}
  \syl{Pa-}{g'} \syl{tri}{a'} \scorebar{finalis}
\end{utqueant}
\end{document}
```

The letter `w` after a note in `\syl` gives the zigzag of a *quilisma*, as in `\syl{a}{g' a'w b'}`. In ordinary sung syllables, `~` draws an elision tie matching GregorioTeX (`lyric-tie=undertie|overtie|doubletie`, `undertie` by default) and centres the syllable on it; `\utqundertie`, `\utqovertie` and `\utqdoubletie` draw each tie explicitly anywhere in the document. Final syllables spanning two or more notes receive melisma extenders by default (`melisma-extender=false` disables them), and `custos=true` (optional and disabled by default) places a *custos* at the end of every line except the last.

In psalmody, `\psalmpart` names the part of the tone that follows: `intonatio`, `tenor`, `flexa`, `mediatio` or `terminatio`. The parts are set apart by space, and lines end preferably after the *mediatio* or the *flexa*:

```latex
\psalmpart{tenor}    \syl[role=recite]{Dixit Dóminus}{a'}
\psalmpart{mediatio} \syl{Dó-}{bes'} \syl{mino}{a'} \syl{me-}{g'} \syl{o:}{a'} \syl{*}{minor}
```

A recited text can be longer than a line: it breaks between words, and the reciting note is repeated. `recite-note` chooses the sign of this note: `double-whole` (the default), `breve`, a square one, or a square one as wide as the text, either hollow (`breve-wide`) or filled (`breve-wide-filled`). Additional notes (`function=additional`) appear in parentheses when unsung or sung by only some stanzas (`additional-notes=parentheses` always shows them, and `additional-size=small` scales them to 0.75). `accent-signs=true` draws acute accents over `function=accent` notes and curly braces over `accent-group=` groups, and `part-names=true` labels each part above the staff. A psalm tone can also be defined once with `\utqdefinetonus`, engraved with `\utqtonus`, and followed by pointed verses in the `utqverses` environment (`\psalmverse`, `\acc`, `\prep`, `\flexa`, `\mediatio`).

Signs such as `†`, `*` and `V/.` are drawn with the font of the Gregorio project if the package `gregoriotex` is installed, and with the text font if it is not.

Compile with `lualatex`. No shell escape or external program is needed, and no second run, except in a [tagged document](#accessibility). A complete multi-page showcase booklet is in [`examples/chant/chant-booklet.tex`](examples/chant/chant-booklet.tex) (precompiled PDF: [`examples/chant/chant-booklet.pdf`](examples/chant/chant-booklet.pdf); see [`examples/chant`](examples/chant)), and more examples are in [`examples/corpus`](examples/corpus).

### Measured melodies

On the development branch, replace the `utqueant` environment in the first example with this [short vocal exercise](examples/corpus/20-pickup.utq.tex).

```latex
\begin{utqueant}[mode=measured]
  \meter{3/4} \partial{4}
  \syl{Da}{d'4}
  \tuplet{3/2}{\syl{no-}{f'8 a' g'}}
  \syl{bis}{e'4} \syl{pa-}{f'4~ f'4}
  \syl{cem.}{d'4} \scorebar{final}
\end{utqueant}
```

The quarter-note pickup on *Da* starts a melody in 3/4. The three eighth notes on *no* take one beat together. The first duration in a syllable carries over until another is written. The tie `~` on *pa* crosses an automatic barline.

- Use `\utqnote{g'4.}` for a dotted quarter without lyrics and `\utqnote{r8}` for an eighth rest.
- A meter enables automatic barlines. Without a meter, supply the bars yourself. In both cases, use `\scorebar{final}` to close the score.
- Beams are automatic by default. Use `beam=none` for a separate flag or the same `beam=` name on consecutive notes to group them.
- Attach `(` and `)` to the first and last notes of a slur. A syllable spanning multiple notes normally gets its own slur. Tie chains alone do not need one.

For [SATB on four staves](examples/corpus/09-satb-four.utq.tex), declare four staves with `\utqstaff` and one `\utqvoice` per staff. Notes and rests starting together line up. A `\scorebreak[voice=...]` in any part breaks the whole system at a common boundary. A `\utqbar[voice=...,span=group]{final}` closes all four staves.

For [SATB on two staves](examples/corpus/09-satb.utq.tex), declare soprano before alto on the upper staff and tenor before bass on the lower one. On each staff the first voice takes upward stems, the second downward. They share accidentals and one head for matching unisons. Enter each mid-score clef, key or meter change in both active voices at the same time.

For a hymn with two voices on one staff, declare one `\utqstaff` and two voices on it, the upper one first. The same rules hold. Write the lyrics, the bars and the chord symbols in either voice, for example `\utqchord[voice=low]{D7}`. See the [tests with such scores](tests/geometry/shared_staff.tex).

Attach lyrics by note ID, for example `\utqsyllable[note=s1,last=s3,stanza=2]{Sing}`. Write shared text once: on four staves it is repeated under every voice whose rhythm allows it (words, hyphens and extenders, but no slurs; `repeat-lyrics=false` turns this off, and `repeat-lyrics=true` also does it on two staves). To give another voice its own words, use that voice’s note IDs; nothing is then repeated. On a shared staff, stanzas follow voice order below the music. Automatic ties and slurs go above the first voice and below the second, even across a break. See the [same sung phrase in both arrangements](tests/geometry/satb_lyrics.tex).

For a [voice with an organ](examples/corpus/26-organ-phrases.utq.tex), declare the staff of the voice first and then the two staves of the organ with `\utqstaff[group=organ]`, with one voice on each, or two in measured music. The brace joins the organ staves. Divisions such as `minima` or `finalis` are written once, in the voice: the organ gets a single bar for each and a double one for a *finalis*, through both staves. Automatic measure bars, `final` and repeats appear on the three. A bar written in an organ voice replaces the one it would get, as in `\utqbar[voice=rh]{double}`, or `{invisible}` for none. Write it in one hand: different bars in the two hands are an error. If an organ note sounds through a division, there is no organ bar, and the log says so.

For [free chant with an organ](examples/corpus/28-free-chant-organ.utq.tex), declare the staves in the same way, without `mode=measured`. The chant has no durations, so write after each organ note or chord how many chant notes it covers: `\utqnote[voice=rh]{<a d' f'>*3}`. Without a number it covers one, and `r*3` is a rest. Instead of counting, you can name the chant note where an organ note begins, as in `\utqnote[voice=rh,at=n7]{<a d' f'>}`, if that note has `id=n7`. Organ heads have no stems. They are white when they last through several chant notes or stand under a reciting note, and black otherwise, unless you write `head=white` or `head=black`. Each hand must cover the whole chant, and a division should be the end of an organ note. The messages help to find a wrong number. `organ-slurs=true` draws the slurs of the organ, which are off by default. `organ-ties=false` hides its ties, **but this changes what is played**: each tied note is then read as a new attack.

Every system of several staves begins with a vertical line and a sign: a brace on two staves, a bracket on four. Use `system-sign=brace`, `bracket` or `none`, and `system-line=false`, to change them. The space between these systems is larger than between those of one staff; a length given to `system-skip` replaces both. In a second between two voices of a staff the upper note stands on the left (`voice-seconds=lower-left` puts it on the right). All these settings work in `\utqsetup` and in one score.

When a group bar or mensurstrich crosses a syllable anchored under a bar, the stroke stops 0.25 staff spaces above the text and resumes the same distance below. Use `\utqsetup{bar-text-padding=0.5}` for half a space on each side. To fit the interruption to the text box in one score, use `\begin{utqueant}[mode=measured,bar-text-padding=0]`. The next score inherits the setup value again. A hyphen or an extender nearer than `bar-text-distance` (0.25) interrupts the stroke too. A mensurstrich leaves the automatic bars of the other voices, unless you set `mensurstrich-hides-bars`.

In measured music, `bar-note-separation=1.25` is the least white between a bar and the notes beside it, in staff spaces. `bar-distance-before=2` and `bar-distance-after=2` are the preferred distances, which change with the line. All three work in `\utqsetup` and in one score.

A chord is written between angle brackets, with one duration: `\syl{A-}{<c' e' g'>4.}` or `\utqnote{<c' e' g'>4~}`. A `~` after the chord ties the notes that the next chord has too. To tie only one of them, write the `~` after that note, as in `<c' e'~ g'>4`. In measured music chords also work in two voices on one staff, where each has the stems of its voice. See the [chord exercise](examples/corpus/25-chords.utq.tex) and the [ties of some notes](examples/corpus/29-tied-notes.utq.tex), also [under free chant](examples/corpus/30-tied-notes-chant.utq.tex).

Write a chord symbol before its note, in chant or measured music: `\chord{F#m}\syl{A-}{fis'4}`, `\chord{Bb7M}`, `\chord{Am7/C}`, or `\chord{N.C.}` for no harmony. `\utqchord[note=n1]{G7}` names the note, and `\utqchord[voice=rh]{G7}` the voice. The symbols stand in one row above the highest staff. `chord-symbol-font` and `chord-symbol-size` change their look, `chord-symbol-distance` and `chord-symbol-separation` the white around them, and `chord-symbol-style=maj7` prints `Fmaj7` instead of `F7M`. See the [exercise with chord symbols](examples/corpus/27-chord-symbols.utq.tex).

The [measured corpus](examples/corpus/README.md#measured-melodies) includes five studies and a printable proof sheet, and [a complete hymn](examples/corpus/README.md#a-hymn-on-two-and-four-staves) on two and on four staves. See [section 2.3](docs/SPECIFICATION.md#23-notes) for the notation and [known limits](docs/LIMITS.md#1-musical-features-not-engraved-yet) for restrictions.

### Accessibility

Each score has an alternative text for screen readers. By default it has the lyrics, here `Musical score: Gloria Patri`. You can write a better one:

```latex
\DocumentMetadata{tagging=on, lang=en}  % before \documentclass
...
\begin{utqueant}[alt={Gloria Patri, first half, on a test melody}]
```

Use a tagged document, as above: without tagging, a reader may ignore the text. A tagged document needs a second run, for the place of each score on the page. `alt-prefix=Partitura` changes the first words of the automatic text, and `artifact` leaves a score without any. The lyrics can still be copied and searched. See [section 2.5](docs/SPECIFICATION.md#25-alternative-text) of the specification.

### Chant from GABC

`\utqscore` engraves a file in the [GABC](https://gregorio-project.github.io/gabc/) notation of the Gregorio project, without shell escape:

```latex
\utqscore{kyrie.gabc}
\utqscore[breaks=auto, lyric-language=portuguese]{kyrie.gabc}
```

- All settings of a score can be used. `breaks=auto` leaves out the line breaks of the source, `hollow-notes=additional` transcribes hollow puncta (`r`) as epenthetic additional notes (`function=additional`), and `custos=true` adds a *custos* at line ends (off by default).
- GABC psalmody accents (`r1`) and accent braces (`[ocba:1{]...[ocba:0}]`), standalone `Ps.` (automatically attached to the next note), and elision ties (`~`, `<sp>ut</sp>`, `<sp>ot</sp>`, `<sp>dt</sp>`) are transcribed automatically.
- If the file has errors, LaTeX lists them all with their lines and columns, and the score is not engraved. For warnings there is one line on the terminal, and the log has their places.

To read or correct the music as LaTeX code, convert the file with the command line `utqueant`. The converted file gives the same score. The command needs only `texlua`, which comes with LuaTeX:

```sh
texlua scripts/utqueant.lua check kyrie.gabc      # what is wrong, or not supported yet
texlua scripts/utqueant.lua convert kyrie.gabc    # writes kyrie.utq.tex
```

```latex
\utqscore{kyrie.utq.tex}
```

- The messages have the form `file:line:column: severity: text`. With errors nothing is written; with warnings the file is. `--info` also shows what makes no difference in modern notation, and `--report kyrie.json` writes everything to a file.
- `-o` gives another name to the result. `--breaks auto` leaves out the line breaks of the source, `--hollow-notes additional` transcribes hollow puncta (`r`) as additional notes, and `--language` chooses the language of the lyrics. `--help` lists all options.
- If you correct the converted file by hand, `convert` does not overwrite it without `--force`. If you change the source, the package reminds you to convert it again.
- The converted file does not need the source or the command.
- The *quilisma* is a zigzag in the place of the note. *Episema*, *mora*, liquescence and other special signs still give ordinary notes, with a warning.

With Nix or in the devcontainer, `just utqueant check kyrie.gabc` does the same, with file names from the root of this repository. With the container alone, for a file in the present folder:

```sh
docker run --rm -v "$PWD:/work" -v /path/to/utqueant:/utqueant:ro -w /work utqueant-dev \
  texlua /utqueant/scripts/utqueant.lua convert kyrie.gabc
```

The section [Development](#development) says how to build the image and what Podman needs. [`examples/chant`](examples/chant) includes GABC sources, converted `.utq.tex` files, and the multi-page booklet [`examples/chant/chant-booklet.tex`](examples/chant/chant-booklet.tex) showing both workflows. See the [transcription guide](docs/TRANSCRIPTION.md) and [section 2.1](docs/SPECIFICATION.md#21-generated-files) of the specification for details.

## Mission

uTqueanT aims to be a solution of excellence for writing scores in modern notation. It draws on the best that LuaLaTeX can offer in graphic quality, as the [Gregorio project](https://gregorio-project.github.io/) does for scores in Gregorian notation.

What sets it apart from other software for modern notation is that **transcriptions of Gregorian chant are first-class citizens**. Among other things, this means:

- **Neumes, without workarounds.** The notes of a neumatic group are engraved close together, and apart from the other groups.
- **Psalmody.** The parts of a psalm tone are told apart: intonation, reciting tone, flex, mediant cadence and final cadence.
- **Organ accompaniment of chant.** Harmonisations are engraved with the same care, following the example of the *Nova Organi Harmonia*.

uTqueanT does not replace Gregorio, which remains the tool for scores of chant in square notation. It serves those who need the same chant, or other music, in modern notation, and later those who need square notation above a modern organ part.

These are goals, and most of the work is still ahead:

| Goal | Today | Planned |
|---|---|---|
| Neumes | Groups shown by distance, as in the [model edition](docs/references/nova-organi-harmonia.md), and by a slur, several in one syllable; a phrasing slur over long melismas; the zigzag of the *quilisma* | Other note shapes |
| Psalmody | Reciting notes, signs such as `†` and `*` aligned with the bars, recitations over several lines, the parts of the tone (with optional names), additional notes in parentheses, accent signs and braces, and reusable tones with pointed verses | Automatic syllable placement, after version 1.0, as [designed](docs/proposals/psalmody.md) |
| Measured music | Melodies, chords, chord symbols, tuplets, two voices on one staff and SATB on two or four staves on the development branch, with [one hymn in both arrangements](examples/corpus/README.md#a-hymn-on-two-and-four-staves) | Chord symbols generated from the harmony, in phase 4b |
| Organ | A voice above two organ staves with chords or, in measured music, two voices on a staff, also with chords, [measured](examples/corpus/README.md#a-voice-with-an-organ) or in [free chant](examples/corpus/README.md#free-chant-with-an-organ), on the development branch | Two voices on an organ staff under free chant, in phase 4b, before version 1.0 |
| ABC notation (`.abc`) | Nothing yet | Phase 4c, before version 1.0 (`check`/`convert` and direct `\utqscore{file.abc}`) |
| Mixed scores: chant in square notation above modern organ staves | Nothing yet | [Phase 4d](docs/proposals/gregorian-notation.md), before version 1.0 |

## AI-assisted development

**This project is developed with the assistance of AI.** It uses a debate model with three AI agents and a human maintainer:

- the **developer** implements each task;
- the **reviewer** critically analyses the developer's work;
- if they disagree, the **human maintainer** makes the final decision, assisted by the **arbiter**, which checks the facts and recommends but does not decide.

The code of phase 0 was also written with AI assistance, before this process existed, and was reviewed through it afterwards. The roles, the rules and the research behind them are in [AI-assisted development](docs/AI_DEVELOPMENT.md). The instructions for the agents, starting with [`AGENTS.md`](AGENTS.md), do not depend on any AI tool.

## Development

Both environments have the same tools and the same versions of the music fonts.

**With Nix:**

```sh
just test                       # or: nix develop path:. --command tests/all.sh
just typeset my-score.tex       # the PDF goes to build/
```

**Without Nix**, use the devcontainer in an editor that supports it, or directly:

```sh
docker build -t utqueant-dev .devcontainer
docker run --rm -v "$PWD:/work" -w /work utqueant-dev just test
```

With rootless Podman, add `--userns=keep-id:uid=1000,gid=1000 --user 1000` to `podman run`, so that the files in `build/` belong to you. On SELinux systems, write the volume as `"$PWD:/work:Z"`.

GitHub runs the full suite in both environments, with these commands, on every push to `main` and every pull request. [Contributing](CONTRIBUTING.md) has the details.

## Documentation

- [Changelog](CHANGELOG.md): release history and highlights of version 0.1.0.
- [Transcription guide](docs/TRANSCRIPTION.md): from GABC to a multi-page modern-notation PDF.
- [Known limits](docs/LIMITS.md): current limits and practical workarounds.
- [Editing tests (A2)](docs/evaluations/a2-editing-tests.md): 10-piece protocol and recording sheet for deciding whether to add a `.utq` notation.
- [Specification](docs/SPECIFICATION.md): commands, settings and rules.
- [Plan](docs/PLAN.md): reasons, roadmap and results.
- [AI-assisted development](docs/AI_DEVELOPMENT.md): agents, review process and references.
- [Contributing](CONTRIBUTING.md).

## Licence

GPL-3.0-or-later. The liturgical signs use the font `greextra` of the [Gregorio project](https://gregorio-project.github.io/), under the SIL Open Font License, if the package `gregoriotex` is installed; uTqueanT does not include it. The way of drawing `℣`, `℟` and the antiphon sign, a stroke over a letter, is Gregorio's too, and the undertie, overtie and doubletie formulas (`\utqundertie`, `\utqovertie`, `\utqdoubletie`) follow GregorioTeX (`tex/gregoriotex-main.tex`, GPL-3.0-or-later). The vowel rules come from [Gregorio](https://gregorio-project.github.io/) through the lbssousa/musixtex fork. Bravura and Leland are separate packages under the SIL Open Font License.
