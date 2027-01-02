# uTqueanT: specification

> **Status:** draft 45, 2027-01-02. Phases 0 through 2c (version 0.1.0) are complete. Phase 3 is complete. The maintainer approved the measured corpus on 2026-12-30. The maintainer approved the four-staff presentation of phase 4a on 2026-12-31. The maintainer accepted the hymn that completes phase 4a on the same day, with a bracket on four staves. Phase 4b has begun with chords (section 2.3), whose rules marked [P] await the maintainer; three were decided on 2026-12-31. A measured voice with an organ on three staves follows, with some rules decided on 2026-12-31 and others marked [P]. Four corrections decided on the same day concern the accidentals of single notes, accidentals an octave apart, ties across a clef change and divisions inside a measure. Chord symbols written by the author follow; their font, size, spelling and spacing were decided on 2027-01-01, and the rules marked [P] await the maintainer. Free chant with an organ follows, with its form of input, its heads, its options and its distances decided by the maintainer on 2027-01-01 and the other rules marked [P]. Ties of some notes of a chord follow, in measured music and on the organ staves of free chant; their two written forms, their errors, their sides and their accidentals were decided on 2027-01-01, and the rules marked [P] await the maintainer. Two voices with single notes on the only staff of a score, and on the staves of an organ, follow in measured music. They take the rules decided for shared staves, and the new rules marked [P] await the maintainer. Chords in these voices, and in those of SATB on two staves, were decided on 2027-01-01, and the main rules for their places and signs on 2027-01-02; the rules marked [P] await the maintainer. [Section 11](#11-what-works-today) lists what works.
> **Purpose:** the rules every part of the project follows. If another document disagrees, this one prevails.

It consolidates three design plans, called alfa, beta and gama.

| Mark | Meaning |
|---|---|
| **[D]** | Decided by the project owner |
| **[3]** | Common to the three plans |
| **[2]** | Common to two plans |
| **[P]** | Proposed here, still to be confirmed |

## 1. Foundations

- **[D]** The project is called uTqueanT, after *Ut queant laxis*, the hymn from which Guido of Arezzo took the names of the notes (A70). The package is `utqueant`.
- **[D]** The engraving engine is written in Lua and runs inside LuaLaTeX.
- **[D]** A command-line preprocessor turns music files into LaTeX code.
- **[D]** A notation of our own is optional. It will only be considered after the editing tests (section 9.2) and, if it exists, goes through the preprocessor.
- **[D]** Version 1.0 covers chant, SATB and organ accompaniment, in that order.
- **[D]** Everything in the project is written in English: names, comments, messages and documentation (except established Latin chant and psalmody terms decided in the specification, such as `minima`, `finalis`, and the psalmody names of A69).
- **[D]** Two development environments are kept side by side: a Nix flake and a devcontainer.
- **[3]** LuaLaTeX (LuaHBTeX) in PDF mode is the only engine. Others get a clear error.
- **[3]** The code is GPL-3.0-or-later; the music fonts are under the OFL.
- **[3]** Bravura is the default font and Leland the second one tested.
- **[D]** Each music font is distributed as an independent package, with its metadata and licence. `utqueant` does not include them.
- **[3]** The package leaves no global callback behind and works next to GregorioTeX in one document.

## 2. Architecture

```
.gabc ─┐
       ├─ preprocessor ─> LaTeX code ─> utqueant package ─> Lua engine ─> PDF
.utq  ─┘  (command line)   (editable)    (measures text)     (engraves)
                               ▲
                written by hand ┘
```

A `.gabc` file can also go straight to the package, which then makes the same LaTeX code in memory (item 5).

1. **[D]** The preprocessor generates **LaTeX code**.
2. **[3]** That code describes music, never positions. A new width, font or staff size does not require running the preprocessor again.
3. **[3]** The LaTeX commands are the basic and complete interface.
4. **[D]** The preprocessor is a `texlua` script, so there are no binaries.
5. **[3]** The package can also read a `.gabc` file directly, with the same Lua reader and without shell escape. A `.utq` file, if that notation is ever adopted, always goes through the command line.
6. **[3]** The model keeps musical content, editorial choices and computed geometry apart. Every event has a stable identifier and records its origin. Identifiers are local to each inclusion, so a file can be used more than once.
7. **[3]** Measured time uses exact fractions. Free chant keeps order and groups, with no invented durations.
8. **[3]** TeX typesets each text once. The engine gets measurements and places the finished boxes.
9. **[3]** Each system is one box. TeX breaks the pages.

### 2.1 Generated files

- **Format:** a readable UTF-8 fragment with the extension `.utq.tex` **[D]**, with no preamble and no Lua code. It compiles without the tool and without the source file.
- **Content:** events, lyrics, bars, marks, editorial settings and a format version. No font measurements, coordinates or automatic breaks.
- **Origin:** each event records file, line and column, so errors point to the `.gabc` or `.utq` file. **[D]** The key `origin=5:10` has the line and the column, and `\utqsource` the file, once for the whole score. A message gives both places: `kyrie.gabc:5:10, in kyrie.utq.tex:33`.
- **Text:** always literal. No TeX command from a music file is ever executed.
- **Reproducibility:** the same input, options and version give the same bytes, with no dates or absolute paths.
- **Errors:** if a conversion fails, the last valid output is kept.
- **[D]** The header holds the SHA-256 of the source and of its own body. The package warns when the source has changed, and the preprocessor refuses to overwrite a file edited by hand, or one that it did not write, without `--force`.

**[D]** The form of a generated file:

```latex
% uTqueanT score, format 1, written by utqueant 0.1.0 from kyrie.gabc
% To change the music, change the source and convert it again. If this file is
% changed by hand, 'utqueant convert' overwrites it only with --force.
% body-sha256: 697861ee...
% options: breaks=respect
% header name: Kyrie
\begin{utqueant}
  \utqsource[format=1, sha256=87d934c3...]{kyrie.gabc}
  \utqstaff[id=s1, clef=treble, origin=3:2]
  \utqvoice[id=v1, staff=s1, origin=3:2]
  \utqnote[id=n1, origin=3:9]{g'}
  \utqsyllable[note=n1, origin=3:6]{Ky-}
  ...
\end{utqueant}
```

- The body, for its hash, is the whole file without the line of the hash itself, so any change is noticed.
- Both hashes take every end of a line as LF. A program that changes only them, as Git can do, changes nothing. For a source with LF, the hash is that of the file itself.
- The headers of the source are comments, one line each, as they are in the source. Those with TeX code that Gregorio gives to TeX are left out.
- `\utqsource` has the format version, the SHA-256 of the source and its name. A package that does not know the format stops the score. **[D]** The number changes only when an older package would misread a file without an error. A new key, such as `shape=quilisma`, does not change it: an older package reports the key as an error and, if LaTeX goes on, engraves the note without it. The hash of the source is only here, and not also in a comment.
- The name of the source is its path from the generated file, or only the file name if both have nothing in common but the root of the file system: an absolute path is never written. In `\utqsource`, a `\` comes before every character that could mean something to TeX.
- The package looks for the source from the place of the generated file, without shell escape. If it is there and has another SHA-256, there is a warning; if it is not there, there is no message.
- After `\utqsource`, the rest of the environment is read with the category codes of plain LaTeX, whatever `babel` or the document has made active. A user who edits the file can use macros there, but not shorthands such as `"a`.
- Defaults are not written: `stanza=1`, `justify=true`, `key=0`, and `voice=`, because there is only one. Each element has a line of its own. In `% options:`, `hollow-notes=additional` is included only when non-default (default `ignore` is omitted).

**[D]** The preprocessor has two subcommands: `check` validates the input and writes nothing; `convert` writes the file. Both recognise the input type.

```sh
utqueant check kyrie.gabc
utqueant convert kyrie.gabc -o kyrie.utq.tex --report kyrie.json
```

**The command line.** All these rules are **[D]**.

| Option | Effect |
|---|---|
| `-o`, `--output` | The file that `convert` writes. By default it is beside the source, with `.utq.tex` instead of `.gabc` |
| `--report` | A JSON report, for `check` too |
| `--breaks` | `respect` **[D]**, the default, or `auto` (section 6) |
| `--hollow-notes` | `ignore` **[D]**, the default, or `additional`, to transcribe hollow puncta (`r`) as `function=additional` (section 6.1) |
| `--language` | `convert` writes `lyric-language=` in the score. **[D]** Without it the document decides; the header `language` of the source is never used |
| `--info` | **[D]** Shows the messages of severity `info` too. Without it only their number is shown |
| `--force` | Overwrites a file that was edited by hand or that `utqueant` did not write |
| `-h`, `--help`, `--version` | The help and the version |

- The input type comes from the extension. Only `.gabc` is known today.
- A message has the form `file:line:column: severity: text`. All of them go to the standard error, with the counts on a line at the end. Only the help and the version go to the standard output.
- Exit status: 0 without errors, also with warnings; 1 if the source has errors; 2 for a wrong command; 3 if a file cannot be read or written, or is refused.
- One file at a time. `-` for the standard input or output is not supported. A name that begins with `-` goes after `--`.
- Only the output and the report are written. The text goes first to a new file beside each, `kyrie.utq.tex.new`, which then takes its name, so a write that fails leaves the old file whole. Because the file is a new one, it has the usual permissions and not those of the old one.
- Some files are refused as an output or a report, even with `--force`: a symbolic link, which could stand for a file in another folder; a read-only file; and what is no ordinary file. Links in the path to the folder are allowed.
- The source is never overwritten, not even with `--force`. The output and the report cannot be the same file. An existing file that is no report of `utqueant` is not overwritten by one without `--force`.
- `utqueant` does not check that `--language` is a language with vowel rules: the package warns and uses Latin.

**The JSON report** is one object. New fields may be added; a change of the others gives a new `version`.

| Field | Content |
|---|---|
| `version` | 1, the version of the report |
| `generator` | `utqueant` and its version |
| `command` | `check` or `convert` |
| `source`, `type`, `sha256` | The source as it was named in the command, `gabc`, and its hash, the same as in the generated file |
| `options` | `breaks`, `hollow-notes`, and `language` if it was given |
| `output` | The file that was written. It is absent if none was |
| `counts` | The numbers of `error`, `warning` and `info` |
| `diagnostics` | **[D]** The whole list, also without `--info`. Each has `file`, `line`, `column`, `code`, `severity` and `message`. The codes are stable; the messages may change |

### 2.2 LaTeX commands

**[D]** Elements are linked by identifiers: notes and bars have one, syllables point to notes, and marks point to bars. A text of the lyrics under a bar, such as `†` or `*`, is a syllable that points to the bar. The `utqueant` environment receives LaTeX commands.

```latex
\begin{utqueant}
  \utqstaff[id=st, clef=treble]
  \utqvoice[id=v1, staff=st]
  \utqnote[id=n1, voice=v1]{g'}
  \utqbar[id=b1]{minima}
  \utqsyllable[stanza=1, note=n1]{Est}
  \utqsyllable[stanza=2, note=n1]{Et}
  \utqsyllable[stanza=1, bar=b1]{†}
\end{utqueant}
```

**[D]** Commands have long names with the `\utq` prefix (A69) and short names that exist only inside the environment. The preprocessor writes the long ones. The shorthands create the same linked elements, with automatic identifiers:

```latex
\begin{utqueant}
  \clef{treble}
  \syl{Glo-}{g'} \syl{ri-}{a' b'} \syl{a}{a'}
  \syl{†}{minima}
\end{utqueant}
```

| Command | Keys | Short name |
|---|---|---|
| `\utqstaff[...]` | `id`, `group`, `clef`, `key`, `meter`, `origin` | |
| `\utqvoice[...]` | `id`, `staff`, `origin` | |
| `\utqnote[...]{g'}` | `id`, `voice`, `role`, `part`, `function`, `accent-group`, `beam` **[P]**, `tie` **[P]**, `shape`, `neume`, `at` **[D]**, `head` **[D]**, `origin` | |
| `\utqtuplet{3/2}{...}` **[D]** | none | `\tuplet` |
| `\utqslur[...]` **[P]** | `id`, `voice`, `from`, `to`, `side`, `origin` | `\slur` |
| `\utqsyllable[...]{Glo-}` | `note`, `last`, `stanza`, `origin` | |
| `\utqsyllable[...]{†}` | `bar`, `stanza`, `origin` | |
| `\utqbar[...]{minima}` | `id`, `voice`, `span`, `origin` | |
| `\utqmark[...]{℣}` | `id`, `bar`, `side`, `align`, `place`, `affinity`, `origin` | |
| `\utqclef[...]{treble}` | `id`, `voice`, `origin` | `\clef` |
| `\utqkey[...]{-1}` | `id`, `voice`, `origin` | `\key` |
| `\utqmeter[...]{4/4}` **[D]** | `id`, `voice`, `origin` | `\meter` |
| `\utqpartial[...]{4}` **[D]** | `voice`, `origin` | `\partial` |
| `\utqbreak[...]` | `id`, `voice`, `justify`, `origin` | `\scorebreak` |
| `\utqpsalmpart[...]{tenor}` | `voice` | `\psalmpart` |
| `\utqchord[...]{F#m}` **[D]** | `note`, `voice`, `origin` | `\chord` |
| `\utqsyl[...]{Glo-}{g' a'}` | `voice`, `role`, `function`, `accent-group`, `beam` **[P]**, `tie` **[P]** | `\syl` |
| `\utqsyl[...]{†}{minima}` | `id`, `voice` | `\syl` |
| `\utqscorebar[...]{minima}` | `id`, `voice`, `span`, `above`, `below`, `align`, `place`, `affinity` | `\scorebar` |
| `\utqnewbar{name}{...}` | `from`, `to`, `strokes`, `style`, `base` | |
| `\utqsource[...]{kyrie.gabc}` | `format`, `sha256` | |
| `\utqscore[...]{file}` | the settings below; the file is LaTeX code or, with the extension `.gabc`, a GABC source (section 6) | |
| `\utqsetup{...}` | the settings below | |
| `\utqsign{versicle}` | none; one of the signs of section 3.4 | |
| `\utqundertie`, `\utqovertie`, `\utqdoubletie` **[D]** | none; lyric elision ties matching GregorioTeX (section 4, A71) | |
| `\utqdefinetonus{name}{body}` **[D]** | none; stores a reusable psalm tone globally (section 4.2) | |
| `\utqtonus[...]{name}` **[D]** | the settings of section 2.4; engraves a defined tone (section 4.2) | |
| `\utqverse[...]{text}` **[D]** | `number`; one pointed verse inside `utqverses` (section 4.2) | `\psalmverse` |
| `\utqaccent{text}` **[D]** | none; accented syllable inside `utqverses` | `\acc` |
| `\utqprep{text}` **[D]** | none; preparatory syllable inside `utqverses` | `\prep` |
| `\utqflexa` **[D]** | none; flex sign (`†`) inside `utqverses` | `\flexa` |
| `\utqmediatio` **[D]** | none; mediant sign (`*`) inside `utqverses` | `\mediatio` |

Rules:

- **Without `voice=`**, an element belongs to the last voice declared. Without any declaration, a treble staff with one voice is created.
- **[D] `\clef`** applies to the staff of the last voice declared, or to a staff declared after that voice.
- **[D] `\key`** follows the same rule and does the same as `key=`. Section 2.3 explains the value.
- **[D] `\meter` and `\partial`:** allowed only when `mode=measured` (errors in `mode=free`, also with `render=false`). `\meter` (long `\utqmeter`, or `meter=` on `\utqstaff`; TeX's `\time` primitive is never redefined) sets the initial time signature before the first note or rest, and records a mid-score meter change thereafter. `\partial` (long `\utqpartial`) sets an anacrusis before the first note or rest. Section 2.3 has the rules.
- **[D] Changes:** after the first note of the voice, `\clef`, `\key` and `\meter` change the clef, signature or meter from that point on. Section 2.3 has the details.
- **[D] Line breaks:** `\utqbreak` ends the line of music. `justify=false` leaves that line with its natural distances; the default is `true`. Section 2.3 has the details.
- **[D] Syllables arrive already divided.** A final hyphen, as in `Glo-`, says that the word continues, also after a box, as in `\mbox{*}-`; the engine draws the hyphens itself, after justification. A hyphen that is the whole text is text, and is printed.
- **[D] Melismas:** the syllable points to its first note and `last=` gives the final one. `\syl` does this by itself.
- **Texts under bars.** **[D]** `\syl{†}{minima}` creates the bar and its text in the first stanza; `\utqsyllable[bar=b1, stanza=2]{*}` attaches a text to a bar that exists, in any stanza. Section 3.4 has the rules for `†` and `*`.
  - **[D]** The second argument of `\syl` is a bar if it is the name of a bar type, built in or created. `\utqnewbar` therefore refuses a name that can be read as notes, such as `fis` or, with the *quilisma*, `aw`.
  - **[D]** `\syl[id=b1]{†}{minima}` names the bar, so that other stanzas and marks can point to it. With notes, `id=` is an error.
  - **[D]** `bar=` together with `note=` or `last=` is an error, and so are `role=`, `function=` and `accent-group=` with a bar, two texts on the same bar in one stanza, and a stanza that the score does not have.
  - **[D]** Such a text has no vowel to centre: brackets and a final hyphen are printed as they are written.
- **[D] Neumatic groups:** in `\syl`, a `/` between notes separates groups, as in GABC; in `\utqnote`, `neume=` names the group of the note. Section 2.3 has the details.
- **[D] Quilisma:** in `\syl`, the letter `w` after a note, as in GABC (A56); in `\utqnote`, `shape=quilisma`. Section 2.3 has the details.
- **[D] Parts of a psalm tone:** `\psalmpart` names the part of the notes that follow; in `\utqnote`, `part=` names that of the note. Section 2.3 has the details.
- **[D] Errors:** a repeated identifier, a missing reference or a link to the wrong kind of element stops the score and reports the line.
- **[D] Converted scores:** `\utqsource` and `origin=` say where the elements come from (section 2.1). `origin=` is a line and a column, as in `5:10`; anything else is an error. Without `\utqsource` it has no effect. Neither is meant for scores written by hand.
- Handwritten lyrics accept the user's macros. Text from music files stays literal.

### 2.3 Notes

**[D]** A note is a letter, an octave and a duration: `g'4`. The number is always the duration, never the octave. In free rhythm there is no number, and writing one is an error; in measured rhythm it is required.

**[D]** Details, following LilyPond:

- `c` is the C below middle C, `c'` is middle C and `c,` is an octave below `c`.
- Accidentals are suffixes: `fis` (sharp), `bes` (flat), `fisis`, `beses`.
- **[D]** `es` and `as` are also accepted for `ees` and `aes`, and `eses` and `ases` for `eeses` and `aeses`. Both spellings give the same note.
- Dots follow the number: `g'4.`. Rests are `r4`. Chords are `<c' e'>2`, with the notes in any order. **[P]** A chord without notes, or with the same note twice, is an error, also with `render=false`.
- Inside one `\syl`, a duration carries over to the next notes: `{a'8 b'}`.

**[D]** Neumatic groups. These two forms give the same geometry:

```latex
\syl{a}{g' a' / b' a' g'}

\utqnote[id=n1, neume=x]{g'} \utqnote[id=n2, neume=x]{a'}
\utqnote[id=n3, neume=y]{b'} \utqnote[id=n4, neume=y]{a'} \utqnote[id=n5, neume=y]{g'}
\utqsyllable[note=n1, last=n5]{a}
```

- Consecutive notes of one voice with the same name form a group. In a syllable, neighbouring notes without a name also count as one group.
- Without `/` and without `neume=`, the notes of a syllable are a single group.
- Spaces around `/` are optional. A `/` at the start or at the end, doubled, or inside a chord is an error.
- Names belong to the whole score and are apart from the identifiers. Using a name again after another note or a bar, or in another voice, is an error, and so is a name on a rest.
- A group stays inside one syllable of every stanza. It is an error if a syllable begins after its first note, or ends (`last=`) before its last one. Notes without any syllable can form groups too.
- All of this is also checked with `render=false`.
- The JSON report gives the group of each note as `neume`, both in the model and in the engraved objects. Groups made with `/` get automatic names. Notes without a given group, such as those of a syllable without `/`, have no such field.

**Quilisma.** **[D]** It is a zigzag drawn by uTqueanT in the place of the head, the same with every music font (A54). In `\syl` it is the letter `w` after the note, as in GABC (A56). These two forms give the same geometry:

```latex
\syl{a}{g' a'w b'}

\utqnote[id=n1]{g'} \utqnote[id=n2, shape=quilisma]{a'} \utqnote[id=n3]{b'}
\utqsyllable[note=n1, last=n3]{a}
```

- **[D]** `shape=` says how the note is drawn. `quilisma` is the only value; without the key the note has an ordinary head. Any other value is an error.
- **[D]** It is an error on a reciting note, a rest or a chord, and in measured music, also with `render=false`. The same holds for the short form.
- **[D]** The `w` comes directly after the whole note, with its accidental and octave, as in `bes'w`. It applies only to that note. A `w` alone, doubled, before the octave or inside a chord is an error.
- **[D]** The `w` is only for `\syl` and its long name `\utqsyl`. In the argument of `\utqnote` it is an error.
- **[D]** The zigzag has four strokes: down, up, down and up. It ends with the stroke that goes up. **[P]** It is 1.75 staff spaces wide and 0.84 high, and each stroke measures 0.34 along the staff. Its middle is at the height of the note.
- In everything else it is a note like any other. Its ink takes the place of that of the head for the distances, the ends of the lines, the ledger lines, the accidental, the centring of the vowel, bars, marks, lyrics and slurs.
- **[D]** The JSON report has `shape` with the value `quilisma`, in the model and in the engraved object. This object keeps the role `note`, but is a `polygon` with its corners in `points`, and not a `glyph`. Other notes have no such field.
- The alternative text does not mention it.

**Parts of a psalm tone.** **[D]** Two optional keys say what a note does in a psalm tone (A24, A62, A69). These two forms give the same geometry:

```latex
\psalmpart{tenor} \syl[role=recite]{Dixit}{a'}
\psalmpart{mediatio} \syl[function=accent]{me-}{g'} \syl{o:}{a'} \syl{*}{minor}

\utqnote[id=n1, part=tenor, role=recite]{a'}
\utqnote[id=n2, part=mediatio, function=accent]{g'} \utqnote[id=n3, part=mediatio]{a'}
\utqbar[id=b1]{minor}
\utqsyllable[note=n1]{Dixit} \utqsyllable[note=n2]{me-} \utqsyllable[note=n3]{o:}
\utqsyllable[bar=b1]{*}
```

- **[D]** `part=` is `intonatio`, `tenor`, `flexa`, `mediatio` or `terminatio` (A69). `function=` is `preparatory`, `accent` or `additional`. Any other value is an error, also with `render=false`.
- **[D]** Both are independent of `role=recite` and of each other. The order of the parts is not checked. Notes without `part` are engraved as if the keys did not exist.
- **[D]** `\psalmpart` applies to the notes that follow in its voice, up to the next `\psalmpart`. **[D]** Before that voice is declared, it is for the voice declared next, as `\key` is. **[D]** In `\syl`, `function=` applies to all notes of the syllable.
- **[D]** `part=` in a note prevails over `\psalmpart`. An empty `\psalmpart{}` ends the part: the notes that follow have none.
- **[D]** A part goes on while the notes of the voice have the same value. Bars, changes and line breaks do not divide it.
- **[D]** There is a warning if the last note of a `flexa` or a `mediatio` is not followed by a bar, also with `render=false`. **[D]** Any bar will do, and a change or a line break may come before it.
- The space between the parts and the line breaks around them are in section 5.
- **Additional notes (epenthesis).** **[D]** A note with `function=additional` is drawn as an ordinary black notehead (never hollow, P5) in parentheses (`noteheadParenthesisLeft` and `noteheadParenthesisRight`) when the score has no lyrics, when the note has no syllable in any stanza, or when only some stanzas sing a syllable on it (P7), and as an ordinary note when every stanza sings a syllable on it (starting on it or covering it via `last=`). **[D]** A setting shows it in parentheses all the same (`additional-notes=auto` by default, or `parentheses`, A67). **[D]** `additional-size=small` draws the notehead and its parentheses at `0.75` scale when parenthesized (`normal` is the default, A67). **[D]** Parentheses are ink of the note for every horizontal and vertical distance (spacing, accidentals, ends of lines, bars, slurs, marks, lyrics and accent braces), separated from the head by `0.08` spaces (scaled when small); ledger lines stay centred on the notehead (A67).
- **Accent signs and accented groups.** **[D]** Consecutive notes of one voice with the same `accent-group=` name form a group; reusing a name after another note or a bar, or in another voice, or on a rest is an error (clef/key changes and line breaks have no sound and do not divide a group, as with `neume=`). All notes of an `accent-group` must belong to the same `part`, and a group must have at least two notes (checked also with `render=false`, A67). **[D]** With `accent-signs=true` (`false` by default), a single `function=accent` note outside an `accent-group` gets an acute accent polygon centred above the staff; an `accent-group` gets a horizontal curly brace polygon spanning from the left ink edge of its first note to the right ink edge of its last note (parentheses included), with an acute accent centred over its middle tip, taking the place of individual accent signs of its notes. All accent signs and braces on a line share one height above the staff (at least `0.6` spaces above the staff and above overlapping notes, ledger lines, accidentals, slurs, bars and marks on bars, A67).
- **Names of the parts.** **[D]** With `part-names=true` (`false` by default), each part's name (`Intonatio`, `Tenor`, `Flexa`, `Mediatio`, `Terminatio`) is placed above the staff at the first note of each consecutive run of that part (not repeated when a part continues across a line break), left-aligned with the first note's ink (head or left parenthesis) and clamped inside the margins. All part names on a line share one baseline above notes, slurs, marks on bars and accent signs/braces; if two would overlap horizontally, the second stacks above the first (A67, A69).
- The JSON report has `part`, `function` and `accent_group` in the notes that have them, in the model and in the engraved objects; engraved parenthesized notes add `parenthesized` and `scale` (when small), parentheses have `role="parenthesis"` with `note` and optional `scale`, accents have `role="accent"` (`op="polygon"`, `note`, optional `accent_group`), braces have `role="accent-brace"` (`op="polygon"`, `note`, `last`, `accent_group`), and part names have `role="part-name"` with `part` and `note`. None of these annotations change the automatic alternative text (section 2.5).

**[D]** Key signatures:

- The key is a whole number from −7 to 7: positive for sharps, negative for flats, 0 or absent for none. It names no tonic and no mode, because chant is modal. Any other value is an error, also with `render=false`.
- Before the first note of the staff it is the initial key; later it is a change, as explained below. A key on a staff that no voice uses is an error.
- Every system shows the signature in force after the clef, in the conventional order and octaves of each clef. In the tenor clef, the sharps start on the second line from the bottom.
- The distances are 0.5 staff spaces from the clef, 0.1 between signs and 2.0 before the music, measured on the ink. Marks with `place=auto` and the lyrics clear the signature as they clear the clef.
- Note names stay absolute, as in LilyPond: with `key=2`, F sharp is still written `fis`, and `f` is F natural.
- A note shows a sign when its alteration differs from the signature, and only then: with `key=2`, `f` shows a natural and `fis` shows nothing.

**[D]** Clef and key changes. These two forms give the same geometry:

```latex
\syl{a}{g'} \clef{bass} \scorebar{maior} \key{2} \syl{a}{fis}

\utqnote[id=n1]{g'} \utqclef[id=c1]{bass}
\utqbar[id=b1]{maior} \utqkey[id=k1]{2} \utqnote[id=n2]{fis}
\utqsyllable[note=n1]{a} \utqsyllable[note=n2]{a}
```

- A change is an element of a voice, like a bar, and stands where it is written. Without `voice=` it belongs to the last voice declared, as in A18, and it is valid for the staff of that voice.
- Before the first note of the voice there is nothing to change: the commands give the initial clef and key, even after a bar. Then `id=` is only checked for repetition. If another voice of the same staff already has notes, that is an error, because the staff has begun.
- Between two notes only the outcome counts. Of several changes of the same kind the last one is valid, also when bars come between them. A change to the clef or signature already in force prints nothing and is no error, so that a source may repeat its clef.
- The order in which a change and a bar are written makes no difference: section 5.2 gives the place of the signs.
- A change after the last note prints its signs at the end of the staff. This serves a piece that goes on in another score.
- A change may stand inside a syllable, a melisma or a neumatic group. It has no sound, so it divides none of them, unlike a bar. The notes of one `\syl` are a single argument, so a change between them needs the linked commands.
- From the change on, the places of the notes follow the new clef, and the notes show the signs that differ from the new signature. Note names stay absolute.
- The JSON report has the changes as events of the voice, with `kind` `clef` or `key`. Their signs have the roles `clef-change` and `key-change`, while those at the start of a line keep the roles `clef` and `key`. A courtesy sign also has `courtesy`, a scaled one has `scale`, and each has the `id` of its change.

**[D]** Line breaks. These two forms give the same geometry:

```latex
\syl{a}{g'} \scorebar{maior} \scorebreak \syl{a}{a'}

\utqnote[id=n1]{g'} \utqbar[id=b1]{maior} \utqbreak[id=z1] \utqnote[id=n2]{a'}
\utqsyllable[note=n1]{a} \utqsyllable[note=n2]{a}
```

- A line break is an element of a voice, like a bar, and stands between two notes. It has no sound and divides no syllable, melisma or neumatic group. Without `voice=` it belongs to the last voice declared.
- The line ends at the only place that the other rules allow between these notes: after the bars, or before the part of a bar that starts a repeat (section 3.3). The order of the break, the bars and the changes between them therefore makes no difference.
- Everything else is as at any other line break: courtesy signs, hyphens and the parts of a cut slur.
- `justify=false` leaves the line that ends there unstretched, as the last line of a score usually is. Of several breaks between two notes, the last one is valid.
- The engine still adds the breaks that the width requires. A piece between two breaks that does not fit is the usual error.
- A break before the first note or after the last one has no effect and gives a warning, also with `render=false`.
- The JSON report has it as an event with `kind` `break` and `justify`.

**Time signatures, pickups and automatic barlines** (`mode=measured`):

- **[D] Time signatures:** `\utqmeter` (`\meter`) and `meter=` on `\utqstaff` accept `N/D` (`N` integer `1..99`, `D` a power of two in `{1, 2, 4, 8, 16, 32, 64}`), `C` (common time = `4/4`), and `C|` (cut time = `2/2`). Any other value, or any use when `mode=free`, is an error (also with `render=false`).
  - **[D]** Before the first note or rest, it sets the initial meter of the staff, printed once on system 1 after the clef and key signature and not repeated on later systems. After notes or rests, it records a mid-score meter change (a no-op if identical to the active meter).
  - **[P]** Placement: `0.5` staff spaces after a key signature (`0.8` after a clef without key), `2.0` before the first music ink; numerator centred at `y = +1` and denominator at `y = -1` (multi-digit numbers horizontally centred with `0.05` digit gap); `C` and `C|` at `y = 0`. Mid-score changes stand after the barline (order: clef, bar, key, meter; `1.0` after bar or `0.5` after key, `2.0` before the next music ink), and at a line break print a courtesy meter at the end of the preceding line (`0.5` before the staff end) and a normal meter on the new line after the clef and key signature. JSON roles: `meter` (initial and new-line) and `meter-change` (mid-line and courtesy, with `courtesy = true` at line ends).
- **[D] Pickup / anacrusis (`\utqpartial` / `\partial`):** accepts any note duration (`4`, `8`, `8.`, `2`, `4..`, etc., using the duration parser above). Allowed only when `mode=measured` and before the first note or rest; requires an active meter and must be strictly shorter than one full measure (checked also with `render=false`).
- **[D] Automatic measure barlines:** when a meter is active in `mode=measured`, measure time is tracked with exact fractions (first measure has length `\partial` if given, otherwise the meter duration; mid-score meter changes reset the measure length from that point forward). When a measure fills exactly, an existing explicit visible bar at that boundary is kept without duplicating; otherwise, if another note or rest follows, an automatic `single` bar (`auto = true`) is inserted. An overflowing note or rest, or an explicit visible bar of measured music mid-measure (except an incomplete final measure before a closing bar at the end of the score), emits a warning and resets measure position cleanly. A chant division mid-measure does neither: the measure goes on after it (section 3). A division at the end of a measure takes the place of the automatic bar. When no meter is active, no automatic bars are inserted and explicit bars are engraved as written.
- **[P] Measured noteheads, stems, flags, dots and rests:**
  - Noteheads: `head == 1` uses `noteheadWhole` (no stem), `head == 2` uses `noteheadHalf`, `head >= 4` uses `noteheadBlack`. Ledger lines match the head's ink width.
  - Stems (`head >= 2`): thickness `stemThickness` from the font (`0.12` fallback), direction up (`+1`) for `y < 0` and down (`-1`) for `y >= 0`, attached via SMuFL `stemUpSE`/`stemDownNW` anchors. Standard length `3.5` spaces (reaching at least `y = 0` for far ledger notes; at least `4.0` for 32nd flags and `4.5` for 64th flags, extended further when needed by the font's flag anchors so flags clear the notehead). JSON role: `stem`.
  - Flags (`head >= 8`, on un-beamed notes): placed at the stem tip using SMuFL `stemUpNW`/`stemDownSW` anchors so the flag joins the stem without gap or overhang. Beamed notes suppress individual flag glyphs. JSON role: `flag`.
  - Augmentation dots: `0.35` spaces after the head or rest ink (`0.35` between multiple dots), shifted clear of overlapping up-stem flags by `0.15` spaces (beamed up-stem notes keep dots at `0.35` without phantom flag shift); on notes, sit at `y` in spaces and `y + 0.5` on staff/ledger lines; on rests, sit at `+0.5`. JSON role: `dot`.
  - Rests (`1..64`): `restWhole` hangs from line 4 (`y = +1`), `restHalf` sits on line 3 (`y = 0`), and `restQuarter`..`rest64th` sit at `y = 0`, with no stems, ledger lines, accidentals or lyrics. JSON role: `rest`.
- **[P] Automatic and manual beaming (`mode=measured`):**
  - Controls: score setting `auto-beam=true|false` (default `true`; invalid values rejected, also with `render=false`), and note-level `beam=<value>` on `\utqnote` and `\utqsyl`/`\syl` (`beam=none` forces an individual flagged note and breaks any surrounding automatic beam; `beam=<name>` for any non-empty identifier without whitespace explicitly beams consecutive beamable notes carrying the same `<name>` even when `auto-beam=false`). Using `beam=` in `mode=free`, on a rest, on a reciting note, on a bar shorthand, or on notes with `head < 8` (`1`, `2`, `4`, etc.) is an error (also with `render=false`).
  - Grouping: beamable notes are non-rest, non-reciting notes with `head >= 8` (levels `1..4` for `8`, `16`, `32`, `64`). A beam requires at least two consecutive beamable notes; isolated notes (including singletons left by a line break) receive normal flags. Neither automatic nor manual beams ever cross barlines, rests, clef/key/meter changes, or line breaks.
  - Metrical rules (`auto-beam=true`, using exact rational measure-relative offsets; pickups of duration `P` in a bar of duration `M` occupy `[M - P, M)`):
    - `4/4` (`C`): never beam across `1/2`; pure 8th-note runs in a half-bar span (`[0, 1/2)` or `[1/2, 1)`, no note with `head >= 16` in that half-bar) group across the half-bar; otherwise group by `1/4` beat.
    - `2/4`: pure 8th-note runs group across `[0, 1/2)`; if any note in the measure has `head >= 16`, group by `1/4` beat.
    - `3/4`: group by `1/4` beat (distinct from `6/8`).
    - `2/2` (`C|`): group by `1/2` beat (secondary beams break at `1/4`).
    - `2/8`, `3/8`: full measure; `4/8`: half-measure (`1/4`); secondary beams (`k >= 2`) break at `1/8`.
    - Compound meters (`num > 3`, `num % 3 == 0`, `den >= 4`, e.g. `6/8`, `9/8`, `12/8`, `6/16`, `9/16`, `12/16`, `6/4`): group by dotted beat `3/den`, breaking secondary beams of level `k > levels(den)` at `1/den`.
    - Other meters: `3/2` by `1/2`; `5/4` by `1/4`; `5/8` as `3/8 + 2/8`; `7/8` as `3/8 + 2/8 + 2/8`; general fallback `1/den` for `den <= 4` and `1/4` for `den >= 8`. In simple meters with `den <= 4` (and meterless scores), secondary beams break at `1/4` for `k = 2` and `1/8` for `k >= 3`. Inside manual beams, a secondary-beam boundary is suppressed if splitting would leave a fractional stub pointing across that boundary.
    - A chant division inside a measure divides a beam, but the offsets go on from the start of the measure.
    - Without an active meter: group consecutive beamable notes within `1/4`-note windows from the start of each bar (reset at visible barlines).
  - Geometry: computed per system after horizontal justification using SMuFL `beamThickness` (fallback `0.5`) and `beamSpacing` (fallback `0.25`). Group stem direction follows the note furthest from `y = 0` (ties broken by majority above vs below, then down). Concave groups (an interior note strictly more extreme in the stem direction than both outer notes) and equal outer pitches are horizontal (`slope = 0`); otherwise slope is damped (`0.55 * dy / dx`) and capped (`|slope| <= 0.25`, total vertical rise `<= 1.5`). Every stem meets `min_stem = beam_stack(L) + 2.0` (`>= 1.5` bare stem clearance between notehead edge and innermost beam; `>= 2.5` for `L = 1`), with ideal primary stem `3.5 + max(0, L - 2) * (beamThickness + beamSpacing)`, far-outside-staff groups reach at least `y = 0`, and sloped beams enforce `>= 0.25`-space clearance over accidentals, noteheads and dots overlapping the beam span. Candidate vertical positions and slopes are scored to avoid narrow staff-line slivers and acute wedges. Primary and secondary beam polygons span `x_first - stemThickness / 2` to `x_last + stemThickness / 2` with vertical ends and exact `beamThickness`; stems terminate inside the slanted outer edge (`y_outer(sx) - dir * |slope| * stemThickness / 2`) with zero overshoot. Isolated notes at level `k >= 2` receive fractional beamlets of length `1.0` space (clamped to `<= 0.5` of neighbour stem gap, `<= 0.4` for opposing beamlets), pointing inward (first note right, last note left; interior note aligned by its parent rhythmic unit `1 / 2^(k+1)` before coarse sub-beat buckets so dotted rhythms point toward their partner). JSON report: model notes expose `beam` when set; engraved beam polygons have `op = "polygon"`, `role = "beam"`, `beam_level`, optional `fractional` (`"left"`/`"right"`), `first`, `last`, `direction`, `slope`, and optional `manual`.

- **Tuplets** (`mode=measured`):
  - **[D]** `\utqtuplet{N/D}{...}` (short form `\tuplet`) writes N in the time of D. For example, `\tuplet{3/2}{\syl{Do-}{c'8 d' e'}}` lasts one quarter note. Multiply each written duration by the exact fraction D/N for measure time, spacing and beam offsets. Keep the written noteheads, rests, dots and beam levels.
  - **[D]** Keep the whole group on one line. Always print N, even for a fully beamed group. Omit the bracket only when a primary beam spans precisely the group.
  - **[P]** N and D are distinct integers (N from 2 to 16, D from 1 to 16). Use two or more notes or rests in one voice. Mixed values are allowed, so the event count need not be N. Nesting, reciting notes, forced breaks and use in free rhythm are errors, including with `render=false`. If the group cannot fit, report the minimum line width.
  - **[P]** Automatic beaming uses the tuplet as its own metrical group, without secondary breaks at beat boundaries within it. Rests and explicit beam choices still apply. A manual beam may extend beyond the tuplet.
  - **[P]** Place the number on the majority stem side (above on a tie), centred on the primary beam or between the outer edges of the first and last heads or rests. Use SMuFL `tuplet0`–`tuplet9` (digit gap 0.08 spaces at full size). If room is tight, scale down the digits and their gap together. Leave 0.2 spaces on either side of the number. The bracket follows 55% of the pitch change, with slope limited to ±0.25 and rise to ±1.5 spaces. Use `tupletBracketThickness` (fallback 0.1) and inward hooks 0.65 spaces long. Both number and bracket clear staff and music by 0.4 spaces and contribute to system extents and annotation placement. JSON events give `tuplet` (written ratio) and `tuplet_first` (first event ID). Geometry roles are `tuplet-number` and `tuplet-bracket`, with `first` and `last` IDs.

- **[P] Ties (`mode=measured`):**
  - Input forms: shorthand `~` suffix on a measured note in `\utqnote{g'4~}` and `\utqsyl`/`\syl{a}{g'4~ g'8}` (also after dots: `g'4.~`; safely stringified in the music argument while `~` in the lyric argument stays an elision tie), or option `tie=false|true|above|below` (default `false`) on `\utqnote` and single-note (or `~`-marked) `\utqsyl`/`\syl`.
  - Semantics and validation (also with `render=false`): ties connect a note to the immediately next sounding note of the same voice (across optional barlines, clef/key/meter changes, and line breaks), including chains (`g'4~ g'4~ g'2`). Rejected: ties in `mode=free` except on the notes of an organ, on rests, reciting notes, or bar shorthands; ties with no following note or followed by a rest/reciting note; ties between different exact pitches (`step` and `alter`, e.g. `fis'4~ f'4` or `g'4~ g''4`; for chords see below); invalid `tie=` values; duplicate `~~`; or `~` combined with `tie=false`.
  - Accidental carry-over (Gould, *Behind Bars*, pp. 80–82): a tie across a visible barline on the same system omits the accidental on the tied-to note without extending that accidental to later untied notes in the new measure (`fis'4~ | fis'4 fis'4` prints `#` on bar 1's `fis'4` and bar 2's second untied `fis'4`, omitting it on bar 2's tied `fis'4`). Across a line break (forced or automatic), the tied-to note at the start of the new line reprints its accidental when it differs from the active key signature (reserving its full width in line breaking and justification, and showing it on a preceding *custos* when enabled), while subsequent untied notes keep the measure's carry-over scope (barline+break checks against the key signature; mid-measure break without a barline continues measure scope). A key change between tied notes suppresses the accidental only when the pitch matches the new key signature, and prints it otherwise.
  - Geometry: filled Bézier ribbon using SMuFL `tieEndpointThickness` (fallback `0.1`) and `tieMidpointThickness` (fallback `0.22`). Automatic side: same stem direction on both notes → opposite the stems (up → below, down → above); opposing stems → above; one stemless whole note + one stemmed note → opposite the stemmed note's stem; both stemless whole notes → above for `y >= 0`, below for `y < 0`. Tips attach beside noteheads (starting past interfering augmentation dots), avoid staff lines at endpoints and apex, cross barlines horizontally without arching over them, and split cleanly across line breaks (`cut = "right"` and `cut = "left"`) with monotonic quarter-arch half-ties clearing courtesy signs, *custos*, and reprinted accidentals. JSON report: model exposes `tie`, `tie_to`, `tie_from`, and score-level `ties`; engraved curves have `op = "curve"`, `role = "tie"`, `first`, `last`, optional `below`, optional `cut` (`"right"`/`"left"`), `outer`, `inner`, `top`, `bottom`.
- **[D] Slurs and ties across stanzas in measured music.** Compare the stanzas of the voice automatically. Where one stanza sings two successive notes on one syllable and another sings a separate syllable on each, draw the slur between them with a broken stroke. The same applies to a tie where one stanza holds the note and another repeats it. Ignore stanzas without text there. Where all singing stanzas share the syllable, the curve stays solid. The broken stroke is dashed by default, with dotted and solid alternatives. An option of `\utqslur` can override the stroke for one slur. In free chant a syllable boundary within a neumatic group remains an error.
  - **[D]** With one syllable on notes 1–3 against syllables on 1–2 and 3, draw one continuous arch, solid from 1 to 2 and dashed from 2 to 3 by default.
  - **[D]** When one syllable spans a whole group of three or more notes and another stanza divides that group, draw one continuous arch. Change the stroke at the notes according to the comparison of successive pairs.
  - **[D]** Use `stanza-slur=dashed|dotted|solid` for the score and `stroke=auto|solid|dashed|dotted` on `\utqslur`, with `auto` following the stanza comparison.
  - **[D]** With syllables on notes 1–2 and 3 against syllables on 1 and 2–3, draw two distinct broken arcs, one from 1 to 2 and the other from 2 to 3. Both are dashed by default.
- **[P] Measured slurs (`mode=measured`):**
  - Explicit forms: linked `\utqslur[from=<id>, to=<id>, side=auto|above|below]` (short name `\slur` inside `utqueant`; also accepts `id`, `voice`, `origin`), and shorthand `(` / `)` markers attached to measured notes in `\utqnote` and `\utqsyl`/`\syl` (e.g. `g'4( a'4 b'4)`, across syllables, or combined with ties). Rejected (also with `render=false`): in `mode=free` except on the notes of an organ, on rests, reciting notes, or bar shorthands; unclosed `(`, unmatched `)`, nested `(`, single-note `g'4()`; missing `from`/`to`, references to non-notes/rests/different voices, `to` not strictly after `from`, or invalid `side=`.
  - Automatic vocal melisma slurs: when a syllable spans two or more notes in `mode=measured`, a measured slur is drawn from its first to its last note when `neume-style=slur` and `melisma-slur ~= "none"`, except when the syllable is purely an uninterrupted tie chain of identical pitches (`\syl{a}{g'4~ g'4}`; of chords, only if every note of each one is tied) or an explicit slur already spans the exact same `[first, last]` range (deduplicated across stanzas). Syllables combining tied and untied notes (`\syl{a}{g'4~ g'8 a'8}`) draw both the tie and the melisma slur clearing the tie. Measured music has no phrasing slurs (section 5.1).
  - Geometry: filled Bézier ribbon using SMuFL `slurEndpointThickness` and `slurMidpointThickness`. Automatic side: opposite the stems when all stemmed notes in the span share one stem direction, otherwise above (overridden by `side=above|below`). Attaches over noteheads on the notehead side and over stem tips/beam outer edges on the stem side; clears all interior noteheads, ledger lines, parentheses, accidentals, augmentation dots, rests, stems, flags, sampled sloped beam polygons, tie curves, and clef/key/meter/courtesy/*custos* signs; crosses barlines cleanly and splits across line breaks (`cut = "right"`, `"left"`, or `"both"`, resuming `0.8` spaces after the preamble). Included in system `top`/`bottom` and cleared by marks, accents, part names, and lyrics. JSON report: model exposes `slurs`; engraved curves have `op = "curve"`, `role = "slur"`, `note`, `first`, `last`, optional `id`, `below`, and `cut`.

- **[P] Chords (`mode=measured`, one voice on its staff; phase 4b, part 1):** these rules follow common engraving practice. They were compared with the source code of LilyPond (`stem.cc`, `accidental-placement.cc`, `dot-configuration.cc`), not with a printed manual, and differ from it in one place. LilyPond has no direction of its own for a stem whose outer notes are equally far from the middle line; the majority rule here is that of the beams of this project. The rules marked [D] were decided by the maintainer on 2026-12-31.
  - Stem: one for all notes. Its direction is that of the note furthest from the middle line. If the outer notes are equally far, the majority of notes above or below decides, then down. A beam uses the same rule over all notes of the group. The stem goes from the note at its beginning to 3.5 spaces beyond the note nearest to its tip, with the same minimums as for one note.
  - Seconds: the heads alternate between the two sides of the stem, from the note where the stem begins, which is on the usual side. Without a stem they stand as if there were one. The two columns of heads share the thickness of a stem. Two alterations of one step (`<f' fis'>`) stand side by side in the same way, and only touch when there is no stem.
  - **[D]** Three notes within a second in one chord, such as `<ges' g' aes'>`, are an error, because they need a divided stem.
  - Flags: a flag begins 0.15 spaces beyond a head that is on its side of the stem.
  - **[D]** Accidentals an octave apart share a column when that needs no more columns than the chord needs without this rule. **[D]** This means notes with the same name, any number of octaves apart, also if their signs differ (`bes` and `b'` with a natural), as LilyPond groups them. **[P]** If not all can share, octaves with equal signs come first. The highest accidental stays next to the heads.
  - Accidentals without an octave: each is in the first column, counted from the heads, where it meets no other. They are placed in the order highest, lowest, second highest and so on, or from the top down if that needs fewer columns. The accidentals of a column share their right edge. They keep 0.2 spaces from heads, 0.1 from ledger lines and 0.12 between columns. Two alterations of one step both show their signs, and the next attack of that step shows its sign again.
  - Dots: one for each note, in one column 0.35 spaces after the last head. No two share a space. Each is as near to its note as possible, in the order of the notes. A note on a line has it above, or below if the note above takes that space.
  - Ledger lines: each is as wide as the heads on it or beyond it, with the usual extension.
  - Which notes a tie joins, also on the organ staves of free chant, where the number of chant notes comes before the last `~` (`<c' e'~ g'>*2`, `<c' e' g'>*2~`):
    - **[D]** `<c' e'~ g'>4` ties only that note, and more than one note can have a `~`. The next chord must have each of them, or it is an error.
    - **[D]** `<c' e' g'>4~` ties the notes that the next chord has too, as in LilyPond. If there are none, it is an error.
    - **[D]** `~` inside and after one chord is an error. `tie=above` and `tie=below` mean `~` after the chord, with that side, and cannot be used with a `~` inside it. **[P]** The same holds for `tie=true`. The side of a tie written inside is always automatic.
    - **[D]** With a `~` after the chord, notes that are not in common give no warning: `<fis' a'>4~ <f' a'>4` ties the A alone. **[P]** Only the same pitch is in common, with the same octave and alteration.
    - **[P]** A chord can be tied to a note alone and a note alone to a chord that has it (`<e' g'>4~ g'4`, `g'4~ <e' g'>4`). A `<g'~>` is a note alone.
    - **[P]** Each tie goes from one chord to the next one only. A note that lasts longer has a `~` in each chord, and the notes around it can change. A note cannot be tied over a chord without it, or into a rest, which is the same error as for a note alone.
    - **[P]** A note that is in both chords without a tie is played again. It has its own accidental, and nothing marks it.
    - **[P]** A tie stays in its voice. Slurs do not change. **[D]** A syllable over two chords of which only some notes are tied gets its automatic slur, because something in them moves.
    - **[P]** Chord symbols, lyrics and the organ bars at divisions depend on the chords and not on their ties: the second chord can have a symbol or a syllable, and it makes place for the bar also if only some of its notes are tied.
  - Sides and places of the ties: the upper ones turn up and the lower ones down. They divide at the second nearest to the middle of the chord, or else in halves. The middle one of an odd number turns up if it is on or above the middle line. `above` and `below` apply to all. **[D]** If only some notes are tied, each tie has the side that it has when all are. **[P]** From a chord, the first chord decides this. A note alone tied into a chord has the side of a tie of a note alone. All ties of a chord begin together and end together, clear of every head, dot, accidental and ledger line, with room for at least 0.9 spaces between two chords and 0.7 between a chord and a bar. Ties on the same side are the same curve, moved from note to note, at least 0.5 apart. **[P]** The places and the room are the same if only some notes are tied: the ties begin after a displaced head and end before an accidental also if these belong to other notes. This holds too where one of the two is a note alone.
  - Ties across a clef change on one line: the two chords stand at different heights, and the new clef is between them. All ties of the chord turn to the side towards which the second chord moves, or to the other side if they would go more than 3 spaces beyond both of their ends there and less on the other. An end moved away from its note counts double in this comparison. The ties are at least 0.14 spaces apart along their whole length: each outer one is 0.1 spaces longer at both ends, and moves away from its note where the arch is so steep that this is not enough, by at most 1.5 spaces for each tie. The arch leans so as to pass the clef as low as possible, and the second chord has 0.8 spaces more after the new clef or signature. `above` and `below` are always obeyed; if the arch is deeper than the same limit there, the log has a warning. **[P]** Only the tied notes count, and a tie between a chord and a note alone follows these rules too.
  - **[D]** The automatic tie of a single note across a clef change follows the same rule for its side and its arch, on a staff with one voice. **[P]** It needs no extra room after the clef. Towards the staff, from a note with ledger lines, it begins beyond those lines, like the ties of a chord, and may then be up to about 5.5 spaces deep. With `above` or `below` it stays on that side, however deep, without a warning. On a staff with two voices the automatic tie stays on the side of its voice, and its arch leans in the same way. A tie of a single note leans only as far as it keeps a single bend.
  - Lyrics and marks are centred on the main column of heads, not on the displaced ones. A tuplet bracket includes the displaced heads.
  - **[D]** A *custos* before a chord shows its highest note.
  - A beam that an automatic line break divides keeps the direction of the whole beam if it has chords, and a note left alone is arranged again for its own direction.
  - **[D]** Accidentals of tied notes: each note counts by itself, so only the tied ones lose theirs, by the rules for ties above and for accidentals below.
    - **[D]** Exception: where a chord has two alterations of one step and only one of them is tied, both show their signs, also the tied one: `g'4~ <g' gis'>4` shows a natural and a sharp. This holds in measured music and on the organ staves of free chant.
    - **[P]** If both are tied (`<g' gis'>4~ <g' gis'>4`), neither shows a sign, because neither begins again. The same step in another octave is no such case.
    - **[P]** In measured music the next attack of that step shows its sign, as after any chord with two alterations of it. The sign of the tied note does not change this. Where both are tied over a bar, the new measure follows the ordinary rule instead: the next attack shows a sign only if it differs from the signature, as in `<f' fis'>1~ <f' fis'>2 f'2`.
    - **[P]** At the beginning of a line a tied note shows its sign again. A note that is not tied does so only if its own rule asks for it: inside a measure its sign is still in force.
  - JSON report: heads, accidentals, dots and ties of a chord have `pitch`, the number of their note from the lowest. A displaced head has `displaced = true`. **[P]** Unless the tie joins all the notes of both chords, the score-level `ties` have `notes`, a list of `from` and `to`, the numbers of each tied note in the first chord and in the second, and the engraved tie has `last_pitch`, its number in the second chord, if that is not a note alone.
  - Errors: chords in `mode=free` except on the staves of an organ, on a reciting note or as an additional note in parentheses are not engraved yet.

Place of the accidental of a single note:

- **[D]** It keeps clear of the ledger lines of its note, as in a chord, in chant and in measured music. It stands 0.2 spaces before the head, or before its parenthesis, and at least 0.1 before a ledger line at its height. This includes a sign that is printed again on a new line, small notes and the sign of a *custos*. The distances between notes still count accidentals and not ledger lines (A33).

Validity of accidentals:

- **[D]** In chant, an accidental applies only to its own note. Every note that differs from the signature shows its sign, each time.
- **[P]** In measured music, an accidental applies to the same diatonic step (same pitch and octave) until the end of the measure (reset at every visible barline and at key changes; `invisible` bars do not reset it, nor does a chant division inside a measure when there is a meter; the bar that the organ gets from that division does), with tie carry-over across barlines and line-break reprinting as specified above.
- **[D]** With a meter, after a *maior* or a *finalis* inside a measure, an accidental still in force is printed again on the next note it applies to, as a reminder. It stays valid through the division as before. The other divisions give no reminder, and neither does one at the end of a measure, where the accidentals end, or one in `mode=free` or without a meter.
  - **[D]** Each step in force at the division has one reminder, at its own octave, on its next note in the measure. It is the same sign as the first time, without parentheses. **[P]** In a chord each note has its own.
  - **[D]** It repeats any sign that differs from the signature, also a natural against it. **[P]** A note that the signature alone explains has none. A note with another alteration shows its own sign, and then nothing is left to repeat.
  - **[D]** A note tied over the division has none, and the next note of that step that is not tied shows it. **[P]** This is also so after a line break, where the tied note shows its sign again. A sign that only a tie brought into the measure is not in force after it.
  - **[D]** `maior-dotted` counts as a *maior*. **[P]** A type made with `\utqnewbar` follows its base, whatever its look, unless it prints nothing. The reach of the division makes no difference on its own staff. **[D]** With `span=group` the staves of the other voices have reminders too.

**Simultaneous measured voices** (phase 4a, parts 1 to 4)

- **[D]** Synchronise the measured voices in musical time using the existing staff, voice and event commands. The model uses the same timing for SATB on two and on four staves.
- **[P]** After assigning exact rational times and inserting automatic bars, the model collects all event times and voice ends into one ordered sequence. Every column has a slot for each voice in declaration order. The slot keeps the voice’s own events at that time in input order, including bars, changes and line breaks. A note, chord or rest already in progress is held until its end, exclusive. A tied continuation has its own onset.
- **[P]** Each voice ends at its own length. A voice ending with a bar retains that bar in its final slot. An empty voice ends at zero. No rests are added to shorter voices. A metrical bar cutting a note or rest in another voice remains an error.
- **[P]** For several measured voices the diagnostic JSON includes `model.timeline`, also with `render=false`. Each entry has `time` and `voices`. Each slot gives `voice` and `events` by ID, optional `held` (an earlier event ID) and `ending=true` at the voice end. For example, at `3/8` in [piece 09](../examples/corpus/09-satb.utq.tex) the alto begins `a3` while the other voices hold `s2`, `t2` and `b2`.
- **[D]** In measured music on four staves with one voice per staff, align notes and rests that begin together. All four staves break together. Both automatic breaks and `\scorebreak` require a common boundary that cuts no note, rest or tuplet. Report an error if a requested break in one voice would cut any of these in another voice.
- **[D]** Keep staves in declaration order. Leave at least ten spaces between middle lines and at least two spaces clear between the contents of adjacent staves. Apply the existing rules for lyrics, ties and slurs separately on each staff. A short part retains its staff, clef and key on later systems.
- **[D]** In this formation `span=voice` and `span=staff` have the same reach. Draw `span=group` across all four staves and `span=mensurstrich` only across the three gaps. A group stroke replaces simultaneous automatic single strokes.
- **[D]** Keep group and mensurstrich strokes clear of lyrics between the staves. For a syllable centred under the bar itself or a local bar in the same column, interrupt the stroke with equal clearance above and below its text box. Keep the bar centred as in section 3.1. **[D]** Set this clearance with `bar-text-padding` in `\utqsetup` or locally in the `utqueant` environment. It is a non-negative number in staff spaces, applied separately above and below. The default is `0.25`. With `0` the interruption matches the text box. A gap never extends the stroke.
- **[P]** A bar keeps the distances of section 5 from the notes of every voice, also when it belongs to one voice and a note of another is nearer. Before a group `final` they count from the last attack, even if the voice that declares the bar has a longer last note. **[D]** This replaces the fixed 1.2 spaces of earlier versions, and follows `bar-note-separation` if the author lowers it.
- **[D]** With several staves, every system begins with a sign and a vertical line that join the staves. `system-sign=auto`, the default, is a brace on two staves and a bracket from four staves up; `brace`, `bracket` and `none` are explicit choices. `system-line` turns the line on (the default) or off. A single staff has neither. Both stand inside the line width: the staves are indented to leave room for the sign, and line breaking and justification use what remains.
- **[P]** The line is as thick as a thin barline and covers the ends of the staff lines. The brace is the one of the music font, stretched to go from the top line of the first staff to the bottom line of the last. Its width does not follow its height: 1 staff space and 0.2 more for each staff, so that all the systems of a score have the same indent. It stands 0.3 spaces before the staves. The bracket has the thickness and the ends given by the font, goes 0.25 spaces beyond the staves and stands 0.4 spaces before them.
- **[D]** `repeat-lyrics` repeats the lyrics of one voice under the others: `auto` (the default) does it from four staves up, and `true` and `false` on any number of staves. A voice with lyrics of its own never receives a copy. A copy needs a note that starts with every syllable, and the further notes before the next syllable become a melisma, with its extender or hyphens. A note continued by a tie counts as a start. All the stanzas are copied. If the rhythm of a voice does not allow a copy, it gets none and the log has a warning. A copy brings words, hyphens and extenders, never slurs: only a slur written in the voice itself appears there.
- **[D]** Lyrics are copied only if exactly one voice has them. If several do, none is taken as the source for the rest.
- **[P]** That case gives a warning only if `repeat-lyrics=true` asked for copies. A text under a bar also counts as lyrics of a voice, but is not copied itself. A rest ends a melisma; notes after it and before the next syllable prevent the copy, and so do notes before the first syllable, unless the source voice also sings there. A voice that only rests gets no copy and no warning. Copies are for the engraving only: the model in the report, and the alternative text, have the lyrics once.
- **[D]** The names `system-skip`, `system-sign`, `system-line`, `repeat-lyrics`, `voice-seconds`, `bar-text-distance` and `mensurstrich-hides-bars`. Like `bar-text-padding`, they are given to `\utqsetup` or to one score, and other values are an error.
- **[D]** In SATB on two staves, put exactly two voices on each staff. On any shared staff, also the only one of a score or one of an organ, the first voice declared on that staff takes upward stems and the second takes downward stems, even when they cross. Apply this to beams as well. Separate rests vertically. Share a head for simultaneous unisons with the same pitch, alteration and duration. Separate the other heads.
- **[D]** On a shared staff, require the same clef, key or meter change at the same instant in both voices while both are active. Compare the resulting settings, ignoring repetitions and cancelled changes. Engrave the change once. A change at the end of a part applies to the continuing part on that staff. A final meter change also governs automatic bars in the continuing part, with a single declaration in the source voice. Once both parts end, the staff keeps its last clef and key. The two voices share accidental memory for the measure. Show both alterations when the same diatonic step has different alterations at the same instant, and repeat the sign at its next attack.
- **[D]** A *maior* or a *finalis* of either voice inside a measure gives the reminders of both. **[P]** The first note of either voice has the sign, and both notes if they begin together, as where the sign first stands.
- **[P]** Use the same common breaks and bar spans as on four staves, with a single gap for a mensurstrich in SATB. Engrave coincident automatic bars once on each staff. A shared head retains both stems when the figure has stems.
- **[D]** In a second between the two voices of a shared staff, the upper note stands on the left and the lower one on the right, so that their stems nearly align. This is `voice-seconds=upper-left`, the default. With `lower-left` the lower note stands on the left and the upper one on the right.
- **[P]** With `upper-left` the two heads touch. Accidentals stand before both heads, that of the upper note next to them. The accidentals of both voices keep 0.1 from the ledger lines of either. Dots stand after both, in one column; the dot of a lower note on a line goes to the space below, away from the upper note. A change of clef, key or meter stands before the accidentals. Lyrics stay centred on the note of the voice that sings them.
- **[D]** Two accidentals of a shared staff never overlap, whatever their widths. **[P]** Where the heads stay aligned, that of the lower voice is next to them, and that of the upper voice 0.2 spaces before it if they meet.
- **[D]** Other heads that collide do not depend on this setting: in a unison that cannot share a head, and when the voices cross at a second or a unison, the downward stem stays on the left, and the upward stem and its head go to the right. In a crossed second this also puts the upper note on the left.
- **[D]** Place lyrics below each staff. On a shared staff put all stanzas of the first declared voice together, then all stanzas of the second. Without `repeat-lyrics`, print each syllable only where the author entered it, even on a shared head. Each stanza keeps its own hyphens and melisma extenders across common breaks.
- **[D]** On a shared staff, place automatic ties and slurs above the first declared voice and below the second, including at crossings. An explicit side takes precedence. Keep that side on both sides of a break. On individual staves retain the single-voice rules.
- **[P]** Fit curves against the ink of both voices, except barlines and their dots, which curves cross as in a single voice. Half a tie at a break stops before a bar at the end of the line and resumes after one at its beginning, even if only the other voice has it. For curves on the same side, fit the second voice around the first and its tuplets. Keep lyrics below both parts and their curves.
- **[P]** On a shared staff, tuplet numbers and brackets, marks, accents and part names clear the ink of both voices. The marks above from both voices share the baseline of section 2.4.
- **[D]** On a shared staff, a mensurstrich declared in one voice does not hide the automatic bar of the other voice, as on four staves. To hide it, declare the mensurstrich in both voices, or set `mensurstrich-hides-bars=true` (`false` by default), which hides the simultaneous automatic bars on every staff in both formations.
- **[P]** On a shared staff, a mensurstrich and any other bar of the other voice at the same instant are also both drawn, in either order.
- **[D]** Interrupt a group bar or a mensurstrich that crosses a hyphen or an extender, or passes nearer to one than `bar-text-distance`, a non-negative number of staff spaces (0.25 by default). With zero, only a stroke that crosses it is interrupted.
- **[P]** The interruption at a hyphen or an extender has the same vertical clearance as for a syllable.

Chords in the voices of a shared staff:

- **[D]** In measured music each voice of any shared staff can have chords: two voices on an organ staff, a hymn on one staff, and SATB on two staves. **[P]** The chord of each voice has the stem direction of its voice, and its heads, flag and ledger lines follow the rules of chords above. A single note beside a chord follows the rules of this list, and two single notes those above.
- The place of the two chords depends on the lowest note of the upper voice and the highest note of the lower voice, where the stems begin:
  - **[D]** If they are the same pitch with the same alteration and the durations are equal, they share one head, which has both stems. No head changes side for this. A common note that is not the nearest of both voices is not shared, because one stem would then pass the heads of the other voice. Two equal chords share nothing either, and stand side by side. So does an additional note in parentheses beside a chord with the same note.
  - **[D]** If they form a second, `voice-seconds` decides. **[P]** With `upper-left` the upper chord is on the left, and the heads of the second touch. The displaced heads stay on their side of the stem and need no more room, except with two alterations of one step there.
  - **[D]** In every other case where the voices meet or cross, the whole chord of the downward voice stays and the other moves right until it is clear. **[P]** It then stands 0.2 spaces after the heads, flag and dots of the first. The same holds for a second with `lower-left`.
  - **[P]** Otherwise both chords stand in one line.
- **[D]** The accidentals of both voices are arranged together, in common columns before the heads of both, by the rule of chords above. Different signs of one step stand in the order of their heads, whatever other signs there are: the sign on the right belongs to the head on the right. Two equal notes show one sign. **[P]** It counts for the first of their heads. This holds also if they have two heads, and if only one of them is new and the other one tied. The report names it under the upper voice.
- **[P]** If the two voices have the same step with different alterations at once, every note of that step shows its sign, and so does the next one, as with single notes. Two alterations inside one chord follow the rule of chords, also for the next note, which can be in the other voice.
- **[D]** Only the tied notes of a chord lose their accidental.
- **[D]** If both voices have dots, these stand in one column after the heads of both, in different spaces, as in one chord. If only one has them, no dot stands at the height of a head of the other voice, where it would seem to belong to it. Where a chord moves aside, each voice has its dots after its own heads.
- **[D]** The ties of a chord are all on the side of its voice, also if only some notes are tied. They begin after the heads, flags and dots of both voices, and end before the heads and accidentals of both, with the room of section 5. **[P]** Across a clef change they stay on that side too, without a warning, since nobody chose it. `above` and `below` are obeyed.
- **[P]** A rest of one voice keeps its distance from the nearest note of the chord of the other. Lyrics and chord symbols stand at the main heads of the voice that has them.
- Errors: three notes within a second in one voice, as in any chord. **[D]** They may come from both voices together, as in `<g' a'>4` over `<e' f'>4`.

**Two voices on one staff** (phase 4b, part 5), as in a hymn with one text and chord symbols

```latex
\begin{utqueant}[mode=measured]
  \utqstaff[id=st, meter=4/4]
  \utqvoice[id=up, staff=st]
  \utqvoice[id=low, staff=st]
  ...
```

- **[D]** A score with one staff can have two measured voices. All the rules of a shared staff above hold, among them the sides of stems, ties and slurs, `voice-seconds`, the order of the lyrics and the common breaks. The staff looks like one of the two in SATB with the same music.
- **[D]** One staff has neither the sign nor the line at the beginning of a system, also if `system-sign` or `system-line` ask for them.
- **[D]** Every bar is drawn on the staff, whatever its `span=`, as with one voice. So `span=mensurstrich` is an ordinary bar here, and takes the place of the automatic one only in its own voice. The model in the report keeps the `span` that was written.
- **[P]** Write the bars in one of the two voices, as on any shared staff. If each voice has a different bar at one instant, both are drawn, one over the other. **[D]** This is to become an error, here and in SATB, as on a staff of the organ. A clef, key or meter change at a bar stands as if both voices had written that bar.
- **[D]** `repeat-lyrics=auto` copies nothing here, and `true` copies the lyrics of one voice under those of the other, as on two staves.
- **[D]** A chord symbol can be on a note of either voice, also where only the second one has a note. All symbols stand in the row above the staff.
- Errors: a third voice, and two voices with `mode=free`, are not engraved yet.

**A voice with an organ** (phase 4b, part 2)

```latex
\begin{utqueant}[mode=measured]
  \utqstaff[id=vocal]
  \utqstaff[id=right, group=organ]
  \utqstaff[id=left, group=organ, clef=bass]
  ...
```

- **[D]** `group=organ` in `\utqstaff` declares the staves of the organ. By default it gives them the brace and the organ bars of section 3. The line at the beginning of a system joins all three staves. A staff without `group=` stands alone, so the formations on two and four staves do not change. Three staves without a group are an error, whose message says how to declare the organ.
- **[P]** The formation is one staff for the voice, declared first, and two staves with `group=organ` below it, with exactly one voice on the first. **[D]** In measured music each staff of the organ has one voice or two, independently of the other staff. **[P]** Any other number or order is an error when the score is engraved, and so are three voices on a staff of the organ. With `mode=free` the rules of the next part apply too. With `render=false` such scores are only read and checked. Another value of `group=` is always an error.
- **[P]** Alignment, common breaks, distances between staves, courtesy signs and voices that end early follow the rules of four staves. Each staff declares its own clef, signature and meter. The signs of a change have the same distance after the bar on all three staves, that of the bar of the voice.
- **[P]** `system-sign` means the sign of the two organ staves: `auto` and `brace` give the brace, `bracket` a bracket and `none` nothing. The vocal staff never has one. `system-line` is the line of all three.
- **[D]** Two voices on a staff of the organ follow the rules of a shared staff: the first one declared is the upper one. **[D]** Both can have chords, by the rules of a shared staff above.
- **[D]** Lyrics are never repeated under the organ. **[P]** This holds for `repeat-lyrics=true` too, without a warning, also if the organ has a text of its own. A syllable written for a note of the organ is printed under its staff.
- **Bars of the organ.** Section 3 says which bar each division gives.
  - **[D]** Every division gives one, also a *virgula* or a *minimis* (A29).
  - **[D]** A division gives no organ bar if a note, chord or rest of an organ voice goes on through it, because the bar would cut it. The log has a warning. Two tied notes that meet at that place give the bar. **[P]** So do two chords of which only some notes are tied.
  - **[P]** `single`, `double`, `final` and the repeat bars of the voice are copied as they are. One final bar in the voice therefore closes the three staves, and each staff has its own repeat dots. If such a bar cuts a note, it is an error, as on four staves.
  - **[P]** Several divisions at one instant give one bar: a double one if a *finalis* is among them. Next to a bar of measured music a division gives none, except a *finalis* before a `repeat-start`. An `invisible` bar gives none.
  - **[P]** It is a bar like the others: it stands under the bar of the voice, before a new clef, signature or meter, and the accidentals of the measure end there. At the end of a line, the single stroke that closes it before a `repeat-start` stands under a division of the voice at the same place.
- **[P] Automatic bars of measures** are drawn on the vocal staff, and through both organ staves. The voice never joins them. A division at the end of a measure takes the place of the automatic bar on its own staff, as with one voice, and the organ has one bar there, single or double.
- **Bars written in an organ voice** take the place of those that come from the voice at that instant.
  - **[D]** Without `span=`, a bar of measured music and `invisible` apply to both organ staves (`span=group`), and one bar in either hand is enough. So `\utqbar[voice=rh]{double}` changes the bar of the organ and `\utqbar[voice=rh]{invisible}` removes it. **[P]** `invisible` does not hide the bar of a measure, as elsewhere.
  - **[D]** A bar written in one of the two voices of an organ staff is the bar of the whole staff, whatever its reach: the other voice gets it too. Different bars written in the two voices of one staff at one instant are an error, as in two hands. A mensurstrich is the exception, as on any shared staff: it replaces only the bar of its own voice, and the bar of the other one is drawn too.
  - **[D]** Different bars written in the two hands at one instant are an error, which names both. The same bar in both hands is one bar.
  - **[P]** A division has `span=voice` by default. `span=voice` and `span=staff` stay on their staff, and the other organ staff keeps its bar, alone. A division on both organ staves is written in both voices, and the two may differ.
  - **[P]** Such a bar also takes the place of that of the voice in the count of measures: it starts a new measure if the bar of the voice does, and not under a division inside a measure. This includes `invisible`, which prints nothing and does not end the accidentals. So the bars of the measures stay together on the three staves. The accidentals of its staff end at a single or double bar. Where the voice has no bar, a bar of measured music starts a new measure on the organ staves only, with a warning.
  - **[P]** The accidentals of an organ staff come again after a *maior* or a *finalis* only where the staff has no bar that ends them: under one of its own, or under one of the voice with `span=group` that the organ has no bar for, because its notes go on.
  - **[P]** `span=mensurstrich` is drawn between the two organ staves and counts as a bar on one staff.
  - **[D]** Scope of that error: it concerns bars that reach the staff of the other hand. Two bars with `span=group` must be the same, `invisible` included. A bar with `span=group` cannot meet a different visible bar of the other hand, nor can two different mensurstriche meet. A bar of the organ under a different one of the voice with `span=group` is an error too.
- **Long bars of the vocal staff.**
  - **[D]** `span=group` in the voice crosses the three staves. **[P]** It replaces the automatic strokes of the organ.
  - **[P]** `span=mensurstrich` is drawn in both gaps and gives no organ bar. **[D]** A bar of measured music with this reach inside a measure starts a new measure on the organ staves too, without a bar of their own, so that the staves stay together. **[P]** Their beams are divided and counted again there. **[D]** Their accidentals end, as those of the voice do: the stroke stands between the organ staves. **[P]** As with any bar of measured music, no organ note may go on through it. Without a meter there are no measures to start again, and the accidentals of the organ go on. A bar that the organ has there, `invisible` included, follows its own rules. The automatic bars of the measures then stay on their own staves, and `mensurstrich-hides-bars=true` hides them. If the organ has a bar of its own between its staves, that one is drawn there.
- **[D]** An organ voice that has ended gets no more bars. Where one of the two voices of a staff ends and the other goes on, the bar at that place belongs to the one that goes on. While the other goes on, its bars still cross both staves. After the end of both, the organ has none: write rests up to the final bar.
- **[P]** In the JSON report, the model gives `group` for a staff and, for a bar that comes from another one, `auto=true` and `source`, the ID of that bar.

**Free chant with an organ** (phase 4b, part 4)

```latex
\begin{utqueant}
  \utqstaff[id=vocal]
  \utqstaff[id=right, group=organ]
  \utqstaff[id=left, group=organ, clef=bass]
  \utqvoice[id=lh, staff=left] \utqvoice[id=rh, staff=right] \utqvoice[id=chant, staff=vocal]
  \syl{Ky-}{g' / a' b'} \syl{ri-}{a'} \syl{e}{g'} \scorebar{minima}
  \utqnote[voice=rh]{<b d'>*3} \utqnote[voice=rh]{<c' e'>*2}
  \utqnote[voice=lh]{g*4} \utqnote[voice=lh]{g,}
\end{utqueant}
```

The formation, the bars of the organ, the signs before the staves and the lyrics follow the rules above, except where this part says otherwise. Measured scores do not change.

- **How long an organ note lasts.**
  - **[D]** The notes of the chant have no duration, so an organ note or chord is followed by the number of chant notes that it covers: `<a d' f'>*3`. Without a number it covers one. This is the main form.
  - **[D]** Alternative: `at=n7` in `\utqnote` names the chant note, by its `id`, where the organ note begins.
  - **[P]** The number is a whole number from 1 to 9999. It stands directly after the note, chord or rest (`r*2`), before `~`, `(` and `)`. In a list of notes it is not carried over to the next one.
  - **[D]** A reciting note counts as one, whatever its text. **[P]** So does every other note of the chant: a *quilisma* and an additional note in parentheses too, also where a stanza does not sing it. Bars and breaks do not count.
  - **[P]** `at=` and numbers can be mixed. A note with a number has that number. A note with `at=` and no number lasts up to the next note of its voice, if that one has `at=` too, or to the end of the chant if it is the last one. Any other note covers one.
  - **[P]** `at=` never moves a note: it must name the place where the notes before it end, or the message says what is there. An organ that begins later, or is silent in the middle, has rests. Nothing is filled without being written.
  - **[D]** Both hands must cover the whole chant. A total that differs is an error, whose message helps to find the place. **[P]** The message gives both totals, the chant note from which nothing sounds or the organ note that goes on after the end, and the first bar of the chant where no note of that hand ends, with the one before it that agrees.
  - **[D]** A division of the chant must be the end of an organ note in both hands. Otherwise the log has a warning for that division, which names the organ notes that go on and the chant notes that they cover. This finds a wrong number near its place. The division then gives no organ bar, as in measured music. Two tied notes that meet there are right. **[P]** An `invisible` bar is no division.
  - **[D]** A rest held through a division suppresses the organ bar too, with the same warning. Two rests give the bar. **[P]** A rest cannot be tied, so the warning asks for two rests.
  - **[P]** A bar of measured music, such as `single` or `final`, cannot cut an organ note: that is an error, as in measured music.
- **Heads.**
  - **[D]** They have no stems. The colour is automatic: white if the note or chord lasts through more than one chant note, black otherwise. An explicit choice prevails.
  - **[D]** A note or chord under a reciting note is white too, even if it covers only that note, because a recitation is sustained. Its count does not change, and `head=black` still prevails. **[P]** This depends on `role=recite` alone: it is the same for the four signs of `recite-note`, with or without a text. **[D]** A rest follows its number.
  - **[D]** `head=white` or `head=black` in `\utqnote` is that choice. Two tied notes have each their own colour, by their own number. **[P]** All notes of a chord have one colour, tied or not. White is the half-note head and black the quarter-note one.
  - **[P]** The second head of a second stands on the side where it would be with a stem, and the two heads overlap as on a stem. **[D]** A rest is that of a half note over more than one chant note, or else that of a quarter note, also under a reciting note. **[P]** It stands on the middle line.
- **Two voices on an organ staff in free chant** (step 5c).
  - **[D]** When a voice moves from one organ staff to the other, draw a slanted line between its last note on the first staff and its first note on the other.
  - **[D]** When both voices on the same organ staff have a white head at the same pitch at the same instant, print the two white heads side by side.
- **Ties and slurs of the organ.**
  - **[D]** `organ-slurs` draws the slurs of the organ staves and is off by default. `organ-ties` draws their ties and is on by default. The slurs of the chant are not affected.
  - **[D] Turning the ties off changes what is played:** each note of a tie is then read as a new attack. Use `organ-ties=false` only if the players know it.
  - **[P]** Both are settings of a score and of `\utqsetup`, and neither has an effect in measured music. A slur that is not drawn is still checked.
  - **[P]** They are written as in measured music: `~` or `tie=`, and `(` and `)` or `\utqslur`, only on the notes of the organ. A tie can join some notes of a chord (section on chords above). The organ never gets automatic slurs. A slur without `side=` is drawn above.
- **Accidentals.** **[D]** They follow the rule of the chant (A22): an accidental applies only to its own note, and every note or chord that differs from the signature shows its sign. So no sign depends on a bar. **[P]** Two alterations of one step in a chord both show theirs. **[D]** A note tied to the one before it does not repeat the sign, except at the beginning of a line and after a change of key, where it shows its sign again if it differs from the new signature. In a chord only the tied notes lose theirs, with the exception for two alterations of one step (section on chords above). Without the ties, every note shows it.
- **Spacing.**
  - **[P]** The chant decides the distances, those that it has without an organ. Each organ note stands under the chant note where it begins. **[D]** An organ staff moves two notes apart, also inside a neumatic group, only where its own ink needs room. **[D]** That room is 0.5 between two notes with their accidentals (`organ-note-separation`) and 1.2 for the tie of a single note, also up to a bar (`organ-tie-separation`). **[P]** It is the room of section 2.3 for those of a chord, and the minimum of section 5 beside a bar. **[D]** This is an exception to A33, as for chord symbols.
  - **[P]** A bar that only the organ has takes the room of a bar of the chant. This also holds in a row where a bar of the chant has a text, or comes after a recited text: the whole row is then placed by the rules of section 3.1, and the recited text ends at least 1.0 before its first bar, whichever staff that bar is on, also where the line ends at a divided repeat. **Limit:** if the first bar is one of the chant, the 1.0 is measured to that bar. A wider bar of the organ under it, such as a `double` under a *maior*, or any under an `invisible` one, begins up to 0.36 before it, so it can be less than 1.0 from the text.
  - **[P]** All staves begin their music together, after the widest signature.
- **Line breaks.** **[P]** The notes of the chant give the cost of a break, as without an organ. **[D]** A line never ends inside an organ note of either hand; a long one is divided with a tie. **[P]** A break of the user there is an error, which names the note and asks for a tie, or for two rests. The text of a reciting note does not go on to the next line above an organ. So a very long organ note, or a long recited text, can make a line impossible, and the message says which of them is there.
- **Other signs.** **[P]** Marks, chord symbols, *custodes*, parts of a psalm tone and courtesy signs are as in the other formations. A chord symbol can be on a note of any of the three voices. The alternative text has only the lyrics, as in measured music.
- **[P]** In the JSON report, an organ note has `covers`, the number of chant notes, `at`, the ID of the first of them, and `head`, `white` or `black`. It has no `duration`. The `time` of the events of the three voices is the number of chant notes before them, and the model has a `timeline`. Chant without an organ has none of these.
- **Not engraved yet** (part 5), with an error that says so: two voices on an organ staff, which measured music has, several organ notes over one chant note, and reciting notes on an organ staff. On an organ staff a *quilisma*, an additional note and a neumatic group are errors too.

**Chord symbols** (phase 4b, part 3)

```latex
\chord{F#m}\syl{A-}{fis'4}      % before the note
\utqnote[id=n1]{bes'4}
\utqchord[note=n1]{Bb7M}        % the same with the ID of the note
\chord{N.C.}\utqnote{r2}        % no harmony
```

- **[D]** `\chord{G7}` goes before a note and belongs to the next note of its voice. `\utqchord[note=...]{G7}` names the note, before or after it is written. The source has letters, `#` and `b`. The page has the sharps and flats of the music font.
- **[D]** Symbols are letter names, printed above the highest staff of the system, whatever the voice they are written in. After a slash comes another bass. `N.C.` marks a passage without harmony.
- **[D]** A symbol that is not recognised is printed as it was written, with a warning in the log. **[P]** It is typeset as a text in the same font, where `#` and `b` are ordinary characters. The characters `♯`, `♭`, `𝄪` and `𝄫` still come from the music font, because few text fonts have them. It can contain LaTeX commands. If the font does not have some other character, the warning names it and says that it is left out. This warning also comes for a recognised symbol.
- **The note of a symbol.**
  - **[P]** The next note may come after bars, changes and a line break. A rest counts as a note, and so does a note tied to the one before. In `\syl` the symbol belongs to the first note: for another note of the melisma, write the melisma with `\utqnote` and `\utqsyllable[note=..., last=...]`, and put `\chord` before the note. A reciting note over several lines has its symbol where it begins.
  - **[P]** `\utqchord[voice=...]` means the next note of another voice. Otherwise the voice is the last one declared, even after a `\utqnote[voice=...]`. A symbol written before any voice waits for the next one declared.
  - **[P]** A note has at most one symbol. For two harmonies over one note, write two tied notes. A second symbol, a symbol that no note follows and an empty one are errors.
  - **[D]** Symbols of two voices at the same instant are printed once if they name the same chord, as `C7M` and `Cmaj7` do. Different ones are an error, which names both notes.
  - **[P]** Equal symbols on consecutive notes are all printed: the author decides.
- **[P] Recognised symbols.** After a letter from `A` to `G` in upper case come up to two sharps or two flats, and then one of these qualities. Another bass is a letter with its accidentals.
  - Triads: nothing (major), `m` (also `min` and `-`), `dim` (`°`, `o`), `aug` (`+`), `5`, `sus2` and `sus4` (`sus`).
  - Sixths and sevenths: `6`, `m6`, `6/9` (`69`), `m6/9`, `7`, `m7`, `7M` (`M7`, `maj7`), `m7M` (`mM7`, `m(maj7)`, and with a degree `m(maj7,9)`), `dim7` (`°7`, `o7`), `m7(b5)` (`m7b5`, `ø`, `ø7`), `7(#5)` (`7#5`, `+7`, `aug7`) and `7sus4`.
  - Higher degrees: `9`, `11` and `13`, also after `m`; `9sus4`, `13sus4`, `7M(9)` (`maj9`) and `7M(13)` (`maj13`).
  - Any of them can have altered or added degrees in parentheses, separated by commas, as in `7(b9,#11)`: `b5`, `#5`, `b9`, `9`, `#9`, `11`, `#11`, `b13`, `13`, `add2`, `add4`, `add9`, `add11` and `add13`. Those that begin with an accidental or with `add` need no parentheses.
  - The accidentals of the root are read first: `Cb5` is C flat with a fifth, and C with a flat fifth is `C(b5)`. The characters `♯`, `♭`, `𝄪` and `𝄫`, and `\#` for `#`, are accepted too. Inside `\newcommand` TeX wants `##` for each `#`, as always, or `\#`.
- **Spelling.** **[D]** A recognised symbol is printed in one normal spelling, with `7M` for a major seventh. `chord-symbol-style` changes it, and `written` keeps each quality as the author wrote it. **[P]** The normal spelling is the first of each one above, with the degrees in ascending order. The style `maj7` turns `F7M`, `F7M(9)`, `Fm7M` and `Fm7M(9)` into `Fmaj7`, `Fmaj9`, `Fm(maj7)` and `Fm(maj7,9)`; the style `M7` gives `FM7`, `FM9`, `FmM7` and `FmM7(9)`. Nothing is raised: everything stands on the baseline.
- **Font.** **[D]** The symbols have a font of their own, independent of that of the text: `chord-symbol-font`, by default `\sffamily` in normal weight. `chord-symbol-size` gives its size, by default 2.0 staff spaces. **[P]** A size command in the font prevails. A sharp is a quarter taller than the capital letters (`chord-symbol-sign-height`), and in their middle. A flat has the same scale and stands on the baseline. Each has a white of 0.05 em at its sides (`chord-symbol-sign-space`). They have the colour of the font.
- **[P] Height.** All the symbols of a system have one baseline. It is as low as it can be with `chord-symbol-distance` between the lowest ink of any symbol of the score and the highest ink under a symbol: the staff, notes, stems, beams, slurs, accents, marks and names of parts. What stands between two symbols does not push them up, unless it is nearer than 0.25 (`chord-symbol-clearance`), or 0.9 if it is a text. Under a sloped beam only the part below the symbol counts. The symbols are the outermost things above the staff, and the system grows with them.
- **Width.** **[P]** A symbol begins at the left edge of the head of its note, or of the rest, without its accidental. It may go on over the next notes and bars. If it is wider than the room up to the last bar of a line, that bar moves to its end, so that the staff does not go on after the bar. No symbol passes the margin. Two symbols keep 1.2 between them (`chord-symbol-separation`). **[D]** Where they would be nearer, their notes move apart, also inside a neumatic group. This is an exception to the distances of section 5 (A33), only where symbols need the room.
- **[P]** The alternative text of section 2.5 leaves the symbols out. The text can be copied from the PDF, with `♯` and `♭`; some programs put spaces beside these signs.
- **[P]** In the JSON report, a note of the model has `symbol`, with `text`, `root`, `quality`, `bass` and `none`, and `origin=author`. The quality has the spelling of the style `7M`. On the page the role is `chord-symbol`.
- Symbols generated from the harmony come in a later part. **[D]** One written by the author will always prevail.

### 2.4 Settings

| Setting | Values | Default |
|---|---|---|
| `mode` | `free`, `measured` (single voice, one staff in phase 3) | `free` |
| `auto-beam` **[P]** | `true`, `false`: automatic beaming of 8th–64th notes in `mode=measured`; see section 2.3 | `true` |
| `music-font` | `Bravura`, `Leland` or another SMuFL font | `Bravura` |
| `staff-size` | height of the five-line staff | `18pt` |
| `lyric-font` | font commands | `\normalfont` |
| `sign-font` | `gregorio`, `text`; see section 3.4 | `gregorio` |
| `lyric-language` | `latin`, `portuguese`, `english`... | `latin` |
| `lyric-centering` | `vowel`, `syllable` | `vowel` |
| `lyric-tie` **[D]** | elision tie drawn by `~` in ordinary sung syllables: `undertie`, `overtie`, `doubletie`; see section 4 (A71) | `undertie` |
| `bar-style` | `gregorio`, `compact` | `gregorio` |
| `bar-text-padding` | vertical clearance on each side of text interrupting a bar, in staff spaces (non-negative) | `0.25` |
| `neume-style` | `slur`, `spacing` (no slurs); see section 5.1 | `slur` |
| `recite-note` | sign of the reciting note: `double-whole`, `breve`, `breve-wide`, `breve-wide-filled`; see section 4.1 | `double-whole` |
| `additional-notes` **[D]** | parentheses on `function=additional` notes: `auto` (when unsung or partially sung), `parentheses` (always); see section 2.3 | `auto` |
| `additional-size` **[D]** | size of parenthesized `function=additional` notes: `normal`, `small` (`0.75` scale); see section 2.3 | `normal` |
| `bar-text-distance` **[D]** | distance from a hyphen or an extender at which a group stroke is interrupted, in staff spaces (non-negative) | `0.25` |
| `bar-note-separation` **[D]** | least white between a bar and a note on either side of it, in measured music, in staff spaces (non-negative); see section 5 | `1.25` |
| `bar-distance-before` **[D]** | preferred white before a bar in measured music, in staff spaces (non-negative); a long note before the bar asks for more | `2.0` |
| `bar-distance-after` **[D]** | preferred white after a bar in measured music, in staff spaces (non-negative) | `2.0` |
| `chord-symbol-font` **[D]** | font commands for chord symbols, independent of the text; see section 2.3 | `\sffamily` |
| `chord-symbol-size` **[D]** | size of that font, in staff spaces (positive) | `2.0` |
| `chord-symbol-distance` **[P]** | white between the row of chord symbols and what is below it, in staff spaces (non-negative) | `0.8` |
| `organ-slurs` **[D]** | whether the slurs of the organ staves are drawn under free chant: `true`, `false`; see section 2.3 | `false` |
| `organ-ties` **[D]** | whether their ties are drawn: `true`, `false`. `false` changes what is played | `true` |
| `organ-note-separation` **[D]** | least white between two notes of an organ staff under free chant, in staff spaces (non-negative); nearer ones move the chant apart | `0.5` |
| `organ-tie-separation` **[D]** | the same between a single note with a tie and the next note or bar of its staff, if the tie is drawn; a chord has the room of its own ties. **[P]** A note alone tied into a chord has the larger of the two | `1.2` |
| `chord-symbol-separation` **[P]** | least white between two chord symbols, in staff spaces (non-negative); nearer ones move their notes apart | `1.2` |
| `chord-symbol-clearance` **[P]** | how near to the sides of a chord symbol the music still counts as below it, in staff spaces (non-negative); a text counts from 0.9, or from this value if it is larger | `0.25` |
| `chord-symbol-sign-height` **[P]** | height of a sharp in a chord symbol, in heights of a capital letter of its font (positive); the other accidentals have the same scale | `1.25` |
| `chord-symbol-sign-space` **[P]** | white on each side of an accidental in a chord symbol, in em of its font (non-negative) | `0.05` |
| `chord-symbol-style` **[D]** | how a major seventh is spelled: `7M`, `maj7`, `M7`; `written` keeps every spelling of the author | `7M` |
| `mensurstrich-hides-bars` **[D]** | whether a mensurstrich hides the simultaneous automatic bars: `true`, `false` | `false` |
| `accent-signs` **[D]** | acute accents over `function=accent` notes and curly braces over `accent-group=` groups: `true`, `false`; see section 2.3 | `false` |
| `part-names` **[D]** | names of the parts of a psalm tone above the staff: `true`, `false`; see section 2.3 | `false` |
| `melisma-slur` | place of the phrasing slur of a long melisma: `below`, `above`, `none`; see section 5.1 | `below` |
| `melisma-groups` | how many groups make a melisma long: a whole number from 2 | `3` |
| `melisma-extender` **[D]** | horizontal baseline extender under a final syllable spanning two or more notes: `true`, `false`; see section 4 (A72) | `true` |
| `custos` **[D]** | guide sign at the end of every line except the last showing the next line's first note: `true`, `false` (optional and off by default, also for GABC scores); see section 5.2 (A61, A72) | `false` |
| `bar-text-offset` | `strict`; `flexible` comes in phase 2b | `strict` |
| `breaks` **[D]** | `respect`, `auto`: the line breaks of a GABC source that `\utqscore` reads directly; see section 6. It has no effect on other scores | `respect` |
| `hollow-notes` **[D]** | `ignore`, `additional`: how hollow puncta (`r`) of a GABC source that `\utqscore` reads directly are transcribed; see section 6.1. It has no effect on other scores | `ignore` |
| `system-skip` **[D]** | space between systems. `auto` gives `10pt plus 4pt minus 2pt` with one staff and more with several, `24pt plus 8pt minus 4pt`. A given length always wins. Around the score `auto` always gives the former, and a given length applies there too | `auto` |
| `system-sign` **[D]** | sign before the staves of a system, or before those of the organ: `auto` (brace on two staves, bracket from four up), `brace`, `bracket`, `none`; see section 2.3 | `auto` |
| `system-line` **[D]** | vertical line at the beginning of the staves: `true`, `false` | `true` |
| `repeat-lyrics` **[D]** | lyrics of one voice also under the others: `auto` (from four staves up), `true`, `false` | `auto` |
| `voice-seconds` **[D]** | the note on the left in a second between two voices of a staff: `upper-left`, `lower-left` | `upper-left` |
| `justify-last` | `true`, `false` | `false` |
| `geometry` | writes `.utqgeom.json`, next to the other output files, with the scores that ask for it | `false` |
| `render` | `false` reads and checks without engraving | `true` |
| `alt` | the alternative text of the score; empty for an automatic one. See section 2.5 | empty |
| `alt-prefix` | how the automatic text begins | `Musical score` |
| `artifact` | `true` leaves the score without alternative text | `false` |
| `accent-style` **[D]** | font commands for accented syllables in `utqverses` (section 4.2) | `\bfseries` |
| `preparatory-style` **[D]** | font commands for preparatory syllables in `utqverses` (section 4.2) | `\itshape` |
| `verse-font` **[D]** | base text font for `utqverses`; empty inherits `lyric-font` (section 4.2) | empty |
| `verse-skip` **[D]** | vertical skip between verses in `utqverses` (section 4.2) | `3pt plus 1pt minus 1pt` |
| `verse-indent` **[D]** | hanging indentation of continuation lines in `utqverses` (section 4.2) | `1.5em` |

They can be given to the package, to `\utqsetup`, to `\utqscore` or to one environment. The most local one wins. `utqverses` also accepts its own keys (`tonus`, `tonus-options`, `start`, `numbers`) together with the verse settings above and `sign-font` (section 4.2).

**[D]** Future work will make the remaining fixed engraving dimensions configurable. The [inventory](proposals/engraving-dimensions.md) records the current values and units in TeX and Lua. The [plan](PLAN.md#future-work-on-engraving-dimensions) leaves the public names, ranges and grouping for later decisions. The settings above remain the current interface.

### 2.5 Alternative text

**[D]** Every engraved score has an alternative text, which a screen reader can read instead of the loose signs of the music font (A42). The other rules of this section are **[D]** too (A59).

```latex
\begin{utqueant}[alt={Gloria Patri, first half, on a test melody}]
```

**Settings**

- **[D]** `alt` and `artifact` are the names that LaTeX uses in `\includegraphics`. A text with a comma or a bracket goes in braces. It is for one score: given to `\utqsetup`, it would be the same for all.
- **[D]** `artifact` says that the score is decoration, or that the text around it already describes it. It has no text, and a tagged document leaves it out of its structure. It wins over `alt`: a score with both has no text.

**Automatic text**

- **[D]** Without `alt`, a score has an automatic text by default: a prefix and the lyrics, as in `Musical score: Gloria Patri`. **[D]** The syllables of each word are joined. Several stanzas are numbered, unless the lyrics begin with a number: `Musical score: 1. Tu es 2. Petrus`.
- **[D]** `†` and `*` are left out, as a reader would say "dagger" and "asterisk". **[D]** So is a word that has only punctuation besides them: `* ij.` under a bar gives `ij.`, and `(*)` gives nothing. The text looks at the characters and not at how they are typeset, so the star of `\mbox{*}` is left out too. The notes and the marks above and below the staff (section 3.2) are not in the text either.
- **[D]** The other texts of the lyrics under bars, such as `℣.` or *ij.*, are read at their place among the syllables: `a ℣. b`. If a word goes on over the bar, it stays whole and the text of the bar comes after it: `Al-`, *ij.*, `le-`, `lu` gives `Allelu ij.`.
- **[D]** The liturgical signs of section 3.4 give the text that they have when copied, whatever font draws them: `V/.` gives `℣.`, `R/.` gives `℟.`, `✠` gives `✠` and `A/.` gives `A/.`, because Unicode has no such character. `\utqsign` and `[℣]` do the same. `†` and `*` are left out in all their forms, as above, and the word before one ends there. This includes the rare star that is no sign for the engraving, such as `\mbox{*}` under a bar inside a word: `Al-`, `\mbox{*}`, `lelu` gives `Al lelu`. In another stanza, a word that crosses the bar stays whole.
- **[D]** A score without lyrics has only `Musical score`, without a warning.
- **[D]** `alt-prefix` changes the first words, as in `alt-prefix=Partitura`. They do not follow the language of the document. **[D]** An empty prefix, or one with only punctuation, gives the default one. A colon follows the prefix, unless it ends with punctuation of its own: `alt-prefix={Partition :}`.
- **[D]** Only the punctuation of ASCII counts in these rules: `alt-prefix=Part…` gives `Part…: a`, and `«*»` leaves `«»`.
- **[D]** Characters from the private area of a font mean nothing to a reader and are left out.
- **[D]** Elision ties (`‿`, U+203F; `⁀`, U+2040; and `⁀‿`) are read as word spaces in automatic alternative text, so `et~in`, `et\utqovertie{}in`, and `et\utqdoubletie{}in` all give `et in` (A71). *Custodes* and melisma extenders do not alter the alternative text (A72).

**[D]** **Commands in `alt` and `alt-prefix`** are reduced to plain characters, in the same way with and without `\DocumentMetadata`:

- Accents, the text symbols of LaTeX (`\textdagger`, `\dag`, `\S`, `\textemdash`, `\guillemotleft`...), `\MakeUppercase` and `\MakeLowercase` give their characters. One case command inside another has no effect: `\MakeUppercase{caps \MakeLowercase{LOW}}` gives `CAPS LOW`.
- **[D]** `\utqsign` gives the text of the sign, also `†` and `*`, because here the user asked for them. `\utqundertie`, `\utqovertie` and `\utqdoubletie` give `‿`, `⁀` and `⁀‿` (A71).
- The font commands, `\color` and `\textcolor` leave only their text. Footnotes and `\index` are dropped.
- Any other command may leave its arguments in the text, vanish or be an error. Type the characters themselves when in doubt.
- A score leaves the meaning of all these commands as it was, in the text and in other alternative texts. For this reason it does not use the command that LaTeX has for `\includegraphics`, `\pdf_purify:nN`, which changes `\MakeUppercase` for the rest of the document. **Limit:** after an image with `alt` in a tagged document, a `\MakeUppercase` inside a command of the user no longer changes the letters in the `alt` of a score. Written directly in the `alt`, it does.

The text is written in UTF-16, so no character is special in the PDF.

**[D]** **In the PDF**

| Document | What it has |
|---|---|
| Tagged, as with `\DocumentMetadata{tagging=on}` | One `Figure` for the score, with `Alt`. All systems belong to it, also on several pages, so the text is there once |
| Not tagged | Each system is marked content, `/Span` with `/Alt`. The text is on the first system and the others have an empty one, because marked content cannot go from one page to the next |

- A figure has its limits (`BBox`): one box around all its systems, also when they are in several columns, where it includes what is between them. It has none if the systems are on more than one page. The limits need a second run of LaTeX, which asks for it; the first run writes none.
- The lyrics remain text in the page, so they can be copied and searched as before. This is why the text is `/Alt` and not `/ActualText`, which would replace them.
- The page itself does not change: the same objects are in the same places with any of these settings.
- Where tagging is suspended, a tagged document has no mark for the score. What a syllable contains is never tagged apart.
- **Limit:** this includes links. In a tagged document the link of a syllable works, but it is not in the structure of the score: LaTeX puts it with the links that the structure ignores, so a screen reader may not find it.
- With a LaTeX that has tagging but is too old for this, the scores are not marked and there is a warning.
- **Limit:** without tagging there is no structure, and a reader may ignore the marked content. Only a tagged document can be expected to be accessible.
- **Limit:** the text has the language of the document, although the lyrics may be in another one.

## 3. Bars

- **[3]** The unit is the staff space. The centre line is 0; the outer lines are −2 and +2.
- **[3]** Bars are drawn strokes. Only the *virgula* uses a glyph.

| Bar | GABC | Default on five lines | `bar-style=compact` |
|---|---|---|---|
| `virgula` | `` ` `` | Glyph on the top line | Same |
| `minimis` | `^` | +2.25 to +2.75 | +1.75 to +2.25 |
| `minima` | `,` | +1.2 to +2.8 | Same |
| `minor` | `;` | −1.5 to +1.5 | −1 to +1 |
| `maior` | `:` | −2 to +2 | Same |
| `maior-dotted` | `:?` | −2 to +2, dotted | Same |
| `finalis` | `::` | −2 to +2, double | Same |

Measured music uses `single`, `double` and `final`; `invisible` draws nothing. Repeats have `repeat-start`, `repeat-end` and `repeat-both`; [section 3.3](#33-repeat-bars) has their rules.

- **[3]** The defaults follow Gregorio's fonts for five lines, rounded. They still have to be compared with modern editions.
- **[D]** The *minima* follows the model edition instead: 0.8 to each side of the top line, on four lines too. It crosses the line, while the *minimis* is shorter and, in the default style, stays above it.
- **[3]** `dominican(n)` bars are 1.5 spaces long. Odd ones, 2k−1, rise from line *k*; even ones, 2k, hang from line *k*+1. Lines are counted from the bottom. The limit, 2 × (lines − 1), applies to the source staff, and the line number is kept when going from four to five lines.
- **[3]** `\utqnewbar` creates new types, which can inherit from another one with `base=`, Dominican bars included. `strokes` is a whole number and `style` is `solid` or `dotted`.
- **[3]** A chant division does not count measures. **[D]** With a meter, one inside a measure leaves the count as it is, without a warning: the next automatic bar stands where it would without the division. It does not end accidentals, but after a *maior* or a *finalis* there those in force are printed again (section 2.3). In chant they apply only to their own note (A22).
- **[3]** `span` sets the reach: `voice`, `staff`, `group` or `mensurstrich` (only between staves).
- **[D]** In organ accompaniment, the divisions appear only on the vocal staff by default. The two organ staves have single and double bars instead, drawn through both: a double bar for a *finalis*, and a single one for every other division, from the *maior* to the smallest.
  - **[D]** The *virgula* and the *minimis* count as divisions. **[P]** A type made with `\utqnewbar` follows its base. Section 2.3 has the other rules for measured music.

### 3.1 Horizontal position

**[3]** GregorioTeX's priorities, strongest first:

1. respect the maximum offset between the bar and its text;
2. keep neighbouring syllables from overlapping;
3. use as little space as possible;
4. centre the bar between the neighbouring notes;
5. centre the bar's text between the neighbouring texts.

**[3]** The position is computed before breaking lines and again after justification. With several staves the bar uses the free space common to all of them; if there is none, the minimum width grows and the breaks are chosen again.

**[D]** Text under a bar is **strictly centred** on it (`bar-text-offset=strict`) until the printed evaluation. The limit in priority 1 is zero, so priority 5 has no effect.

- **[D]** The text is attached to the bar, as a syllable is to its note, and not the bar to the text: the bar takes its place from the notes, and the text follows it.
- **[D]** The bar always stays in the middle of its neighbouring notes. Where the text needs room, the notes move further apart, and the bar does not move for it. This holds for every text under a bar, such as `℣.`, and for a text in any stanza. If only one side needs room, the other gets the same.
- **[D]** Directly after a reciting note (`role=recite`), the bar stands after the end of the recited text, midway to the next syllable, with or without a sign. The text of the note decides the place, and the sign follows the bar. Everywhere else the bar stays in the middle of the notes.
  - **[D]** The place is measured from the end of the text to the first thing of the next note: its syllable, its head or its accidental, whichever begins first. With several stanzas, the longest recited text and the first of the next syllables count.
  - **[D]** A text that ends before its note counts up to the edge of the head. A reciting note without a text follows the general rule.
  - **[D]** The bar stays at least 1.0 staff spaces from the end of the text and from what follows it. **[D]** A text under the bar can make this white larger. The 2.0 and 2.2 of section 5 still count from the heads: the 2.0 only matters for a short text, and the 2.2 when the next syllable begins near its head. What they add is shared by both sides, so the white is then 1.6 at the natural distances.
  - **[D]** At the end of a line, the bar is at least 1.0 after the text. This also holds for the part of a divided repeat bar that stays there. On the new line there is no reciting note before the other part, so the distances of section 5 apply.
  - **[D]** Several bars in a row, and a bar with a clef or a signature beside it, are placed as a whole. A comma followed by a clef alone still stays beside the next note, at least 1.0 after the text.
  - **[D]** If one text is sung on several reciting notes, in any stanza, the end of the text is taken at the least distance between these notes. On a loose line the bar can then be a little to the right of the middle.
  - **[D]** A recited text can also go on over an ordinary note (`last=`). If it goes beyond that note, the rules above hold for a bar after the note. Otherwise the bar is in the middle of the notes, as elsewhere, and still at least 1.0 after the text. **[P]** The least distance between the notes decides whether the text goes beyond the note, so the width of the line does not change the answer. **[P]** If the last note of the text is another reciting note, after the ordinary one, a bar after it follows the rules above, whatever the length of the text.
  - A recited text that ends a line without a bar does not change.
  - **[D]** When the text goes on over several lines (section 4.1), the end of the text is that on the line of the bar.
- **[D]** Near the start of a line, a wide mark above or below can hold the bar to the right of its middle, because no mark starts before the line (section 3.2).
- **[D]** Elsewhere, the middle is the place that the bar would have between the same two notes without a text:
  - One bar is in the middle of the white between the two heads, together with its repeat dots and with the signs of a change around it.
  - An accidental of the next note does not count for the middle, but the bar keeps the minimum distance from its ink. If it is in the way, the bar stays nearer to the note before.
  - Several bars in a row keep the distances between them, unless two of their texts would touch. What the texts need goes in equal parts before the first bar and after the last one.
  - A comma followed by a clef alone stays with the clef next to the note after it, as in section 5.2. The room for its text comes before the comma.
  - A bar that begins or ends a line has notes on one side only, so there is no middle. It keeps the distances of section 5, and the note beside it moves away if the text needs room.
- **[D]** The room for a text never gets smaller when a line is stretched, so that every line can be justified. The price is some extra room when the syllable that holds the text is on an earlier note, as with a sign after a melisma: the distance between that syllable and the bar grows with the line, but the next note does not come back by as much. The extra is at most what the notes between them gained from stretching beyond their minimum, about 1 space for one note at the natural distances. It is the same with one stanza or several.

- **[D]** At the end of a line, if the text is wider than the bar, both move back together to stay inside the margin.
- **[3]** `bar-text-offset=flexible` will keep GregorioTeX's limits as an alternative.

### 3.2 Marks on bars

**[3]** Marks are fermatas, versicles, rehearsal marks and any other text above or below the staff. **[D]** `†` and `*` are not marks but texts of the lyrics (section 3.4).

| Key | Values |
|---|---|
| `align` | `center` (default), `ink-center`, `left`, `right`, `stroke(i)` |
| `side` | `above` (default), `below` |
| `place` | `auto` (default), `pitch(y)`, `bar-tip`, `staff-top`, `staff-bottom` |
| `affinity` | `end` (default), `start` (rehearsal and tempo marks), `both` |

- `center` is the middle of the outer edges of the strokes, without repeat dots; `ink-center` includes the dots.
- **[D]** `pitch(3)` is a height in staff spaces from the centre line. If it causes a collision there is a warning, and the mark is not moved silently.
- **[D]** `staff-bottom` for a mark above, and `staff-top` for one below, name the other side of the staff. They mean nothing there and are the same as `auto`.
- **[D]** `staff-top` and `staff-bottom` put the mark 0.6 spaces beyond the staff, or beyond its own bar if the bar goes further, so they never collide with that bar. Unlike `auto`, they look at nothing else. `bar-tip` is 0.6 beyond the end of the bar, even inside the staff.
- **[D]** In `\scorebar`, the keys `above` and `below` give the text of a mark on each side.
- **[D]** A mark is never on a line of the lyrics. A text there, such as `℣.` or *ij.*, is attached to the bar as a syllable (section 2.2). **[D]** `side=lyrics-line(n)` and the keys `lyrics` and `lyrics-n` of `\scorebar`, which earlier drafts had, are errors that name the new form.
- **[D]** A mark with `†` or `*` in its text, alone or next to other text, stops the score with a message that shows the new form, on both sides and whatever draws the sign. `\mbox{*}` is plain text and stays allowed.
- Only `both` may repeat a mark. With a single bar variant it is printed once.
- Several marks stack without changing their horizontal position.
- **[D]** If a bar with a text of the lyrics, other than `†` and `*`, divides a word, the automatic hyphen comes before the text.
- **[D]** With `place=auto`, a mark moves away from the staff, never sideways, until it clears whatever it would touch: notes, slurs, accidentals, the clef, other bars and their marks.
- **[D]** Marks above the staff share one safe height, with the *minima* as its reference, so that they are all level.
- **[D]** This holds for every mark with `side=above` and `place=auto`, whatever its text and its bar:
  - They share a baseline, like the words of a line of text. It is the lowest one that leaves 0.6 spaces between the top of a *minima* and the lowest ink of the marks. The deepest mark of the score decides, so the height is the same on every line of music.
  - **[D]** If a note, a slur, the clef or a higher bar is in the way of one mark, all those of the same line of music go up together. **[D]** A *virgula* is higher than a *minima*, by 0.2 spaces in Bravura and 0.5 in Leland, so a mark on it raises its line by that much.
  - Only the first mark above a bar counts. The others are stacked on it and do not raise the marks of other bars. A mark that would touch that of a neighbouring bar also goes above it, alone.
- **[D]** A mark with a place chosen by the user stays there, with a warning if it collides, as for `pitch(y)`.
- **[D]** A mark above or below never passes the right margin: its bar moves back or the line breaks elsewhere.
- **[D]** A mark above or below never starts before the line, on any line. The spacing and the breaks reserve the room, and the mark stays centred on its bar.
- **[D]** A mark wider than the whole line cannot follow the last two rules: it gets no room and gives a warning.
- **[D]** A `✠` alone is centred on its ink, with the font of section 3.4, and the distances of this section are measured from its ink too.

### 3.3 Repeat bars

All the rules of this section are **[D]** (A40 and A59). The distances are in staff spaces.

| Bar | Drawing, from left to right |
|---|---|
| `repeat-start` | Thick stroke, thin stroke, dots |
| `repeat-end` | Dots, thin stroke, thick stroke |
| `repeat-both` | Dots, thin stroke, thick stroke, thin stroke, dots |

- **Measures** come from the music font: `thickBarlineThickness`, `thinBarlineThickness`, `thinThickBarlineSeparation` and `repeatBarlineDotSeparation`. The strokes are drawn; each dot is the glyph `repeatDot`.
- **[D] One thick stroke in `repeat-both`**, shared by the two repeats. The bar is narrower, its centre is a stroke, and Bravura's own glyph `repeatRightLeft` has the width of this form.
- **Dots** are in the middle of the two spaces next to the centre, so they never touch a line: at ±0.5 on five lines. On four lines the centre is itself a space, which stays empty, and they are at ±1.
- The strokes go from −2 to +2 in both values of `bar-style`. `\utqnewbar` accepts `from`, `to` and `style` with a repeat bar as `base=`, and the new bar divides like its base. With `style=dotted`, the thick stroke looks solid, because its squares are higher than the space between them; the same happens with `final` as the base. The single bar that a `repeat-start` leaves before a line break has the same ends and style. The dots do not move. `strokes` is an error, because the strokes are what tells the three forms apart.
- `span` changes nothing yet. With several staves, the strokes may go through all of them, but each staff has its own dots.

**Distances.** The dots are part of the ink of the bar.

- Within a line, the distances of section 5 apply: 2.0 before the bar and 2.2 after it by preference. The bar is centred between the heads together with its dots. **[D]** The minimum is 0.5 on both sides, also between a note and the dots after it. Measured music has the distances of its own bars, and they too count from the dots.
- Accidentals and ledger lines have no rule of their own. An accidental counts as ink. The ledger lines are never at the height of the dots.
- **[D]** A bar that begins a line is 2.0 after the clef or the signature, like any first ink (A36), and further only if a wide mark or text on it needs the room. The note after it has the same distances as within a line. The first bar of a score is the same case.

**Line breaks.**

- `repeat-end` ends the line, like any bar.
- **[D]** `repeat-start` appears on the new line, after the clef and the signature. If no other bar ends the line before it, or only a *virgula* or an invisible bar, it leaves a single bar there, one thin stroke.
- **[D]** Every other visible bar before the `repeat-start` takes the place of the single bar, however short: a *finalis*, a `repeat-end`, a *minor*, *minima* or *minimis*, a Dominican bar or a custom one. **[D]** One such bar anywhere in the row is enough: with *maior*, *virgula* and `repeat-start`, the line ends with *maior* and *virgula*.
- A type based on the *virgula* counts as one, and a type with `strokes=0` as an invisible bar.
- **[D]** `repeat-both` divides: its end closes the line and its start opens the next one.
- Among several bars in a row, the line breaks at the bar where a repeat starts: what comes before it ends the line, and the rest opens the next one. If more than one starts a repeat, the last one counts.
- **[D]** A score that begins with bars has no break between them and the first note, as in section 5, also where a repeat starts.
- The cost of the break is that of a *finalis* or a *maior*, the lowest. Line breaking knows the real width of each part.
- Two bars in a row are not joined: `repeat-end` followed by `repeat-start` prints both. `repeat-both` is the bar for that place.

**Clef and key changes.** Within a line:

- **[D]** Before a `repeat-start` or a `repeat-both`, both signs come before the bar: clef, signature, bar. A `repeat-end` has the order of section 5.2: clef, bar, signature. **[D]** The naturals of a signature without signs have the place of the signature.
- **[D]** The last sign is 1.0 before the bar, and the clef 0.5 before the signature. Neither distance stretches. The note after the bar follows it as if there were no signs.
- **[D]** If the last visible bar before a `repeat-start` has full height, at least from the bottom line to the top one, the signs go with that bar, in the order of section 5.2: clef, `repeat-end`, signature, `repeat-start`. The signature is 1.0 from the bars on both sides.
- **[D]** In any other case the signs come between the bar before and the one that starts the repeat: *maior*, clef, signature, `repeat-both`; or *minima*, clef, signature, `repeat-start`. They are 1.0 from the bar before them. **[D]** A signature without a clef is 1.5 from a *minima* or *minimis*, as in section 5.2.
- **[D]** A `repeat-start` after the last note of the score is engraved as within a line, with the signs before it. **[D]** So is a `repeat-both`.
- **[D]** These distances also hold where such a bar ends a line and something wide before it reaches the margin: a mark or a text on an earlier bar, or the last syllable. The staff can then go on a little after the last bar. **[P]** The bars and the signs between them move towards the margin together, as far as the mark or the text lets them.
- **Limit:** an invisible bar between the signs and the bar that starts the repeat (`\scorebar{maior}\scorebar{invisible}\key{2}\scorebar{repeat-start}`) keeps the signs away from that bar. At the end of a justified line, the last bar goes alone to the margin, and the white after the signs can be much more than 1.0.

At a line break:

- **[D]** The courtesy signs go around the bar that ends the line, in the order of section 5.2: clef, bar, signature. This bar is the single bar, the end of a `repeat-both` or the last visible bar before a `repeat-start`, small divisions included. The order may thus differ from that within a line: a *minima* before a `repeat-start` ends the line as clef, *minima*, signature.
- **[D]** If a *virgula* comes before the single bar, the order is *virgula*, clef, bar, signature. **[D]** If the *virgula* is the last bar of a line that another bar ends, it precedes both signs, as in section 5.2.
- **[D]** The next line always has clef, signature and bar, in this order.

**Marks.**

- **[D]** `center` leaves out the dots and `ink-center` includes them. **[D]** `left`, `right` and `stroke(i)` leave them out too.
- **[D]** On a divided `repeat-both`, a mark stays at the end of the line. `affinity=start` moves it to the new line and `both` prints it on both, each time in its place on that part. In every other case the mark appears once, whatever its `affinity`. The single bar has no marks: those of the `repeat-start` stay with it on the new line.
- A stroke keeps its number on both parts: `stroke(2)` is always the thick one of a `repeat-both`. If the stroke is on the other line, the mark goes on the thick one.
- The lyrics and the marks with `place=auto` stay outside the staff, where there are no dots. A mark with a chosen place that touches a dot gives a warning.
- A text of the lyrics is centred on its part of the bar. **[D]** On a divided `repeat-both` it stays with the end of the repeat, and `affinity` does not exist for it; under a `repeat-start` it goes with that bar to the new line. The hyphen of a divided word comes before the text, as at any bar. If the text is only on the new line, the hyphen ends the line before it, also under a single bar.

**Slurs.** A repeat bar ends a group, and a phrasing slur passes it, as at any bar. After a break, the next part of the phrasing slur begins 0.8 after the clef or signature, before the bar that opens the line and at least as far from the staff as the end of that bar. It would otherwise turn around the bar like a hook.

**[D] Repeats that are not balanced** are engraved as written.

- An end without a start is normal: the repeat goes back to the end before it or to the beginning.
- A start without an end, before the next start or before the end of the score, gives a warning. **[D]** So does an end without any notes to repeat. They are not errors, because the score may be a fragment.

**JSON report.** Every stroke and dot of a repeat bar has the `id` of the bar and `variant`: `start`, `end`, `both`, or `single` for the bar that a `repeat-start` leaves on the line before it. The dots have the role `repeat-dot`. A mark on the bar has the `variant` too, and a mark printed twice appears twice with the same `id`. A text of the lyrics under a bar has the role `syllable`, with the `id` of the bar as `bar`, its `stanza` and the `variant`; in the model it is in the `bar` event, like the syllables of a note.

### 3.4 Liturgical signs

All the rules of this section are **[D]** (A41 and A59).

| Sign | Written | Name in `\utqsign` | Drawing |
|---|---|---|---|
| Dagger | `†` | `dagger` | `Dagger` of `greextra` |
| Star | `*` | `star` | `StarSix` of `greextra` |
| Cross | `✠` | `cross` | `Cross` of `greextra` |
| Versicle | `V/.`, `℣` | `versicle` | Letter V of the text font with a stroke of `greextra` |
| Response | `R/.`, `℟` | `response` | Letter R, the same way |
| Antiphon | `A/.` | `antiphon` | Letter A, the same way; Unicode has no such character |

- **[D]** The signs preferably come from `greextra`, the font of the Gregorio project, in the package `gregoriotex`. The versicle, response and antiphon signs follow Gregorio's own implementation.
- **[D]** `V/.`, `R/.` and `A/.` include the full stop, which is printed after the sign. Without it the text stays as it is. `℣` and `℟` remain valid, with or without a full stop.

**Where `†` and `*` go.**

- **[D]** They are elements of the lyrics: always below the staff, on the baseline of their stanza and centred on a bar. They can never be above the staff.
- **[D]** Such a sign is attached to its bar as a syllable is to its note: `\syl{†}{minima}`, or `\utqsyllable[bar=b1, stanza=2]{*}` for a bar that exists. Section 2.2 has these forms.
- **[D]** With several stanzas, a sign may be written on the line of any of them, whatever the others have. A line without a sign leaves no room for one.
- **[D]** A sign never stands inside a word: it ends the word before it.
  - **[D]** This holds for each stanza by itself. A word of another stanza may cross the same bar, with its hyphen as usual.
  - **[D]** If the syllable before the sign, in the same stanza, ends with a hyphen, or goes on after the bar with `last=`, the source contradicts itself. This is an error that names the syllable and the sign, also with `render=false`.
  - **[D]** No hyphen or extender is ever printed beside the sign in its stanza, also at a line break.
  - **[D]** The rule covers `†` and `*` alone or with other text, as in `* ij.`, whatever font draws them. It does not cover `\mbox{*}`, `✠` or other texts under a bar.
- **[D]** Without lyrics, in the whole score or in one system, the sign goes where the first line would be. **[D]** The distances from the staff, the notes and the slurs are those of section 4.
- **[D]** The sign is at least 0.9 spaces from the syllables on both sides, like two words. Between long syllables the notes move apart for it, and the bar stays in the middle (section 3.1).
- **[D]** A `†` or `*` in a syllable under a note, as in `\syl{* Tecum}{a'}`, `\syl{Dó†-}{g'}` or `\syl{Dó†mi}{g'}`, stops the score with a message that shows the new form, whatever draws the sign. `\mbox{*}` is plain text and stays allowed.
- **[D]** In a text under a bar, a sign with a letter directly before and after it, as in `Dó†mi`, or with a hyphen directly beside it, as in `Dó-†`, is inside a word and is an error too. `a † b`, `a† b` and `(*)` are allowed.
- **[D]** **Limits.** `\textsuperscript{*}` is a box, like `\mbox{*}`, and `\textasteriskcentered` is another character (U+2217). Neither is a sign for these rules, so both can still be above the staff or under a note.

**Where the signs are recognised**, in marks and in syllables, both by the linked commands and by the shorthands:

- **[D]** `†`, `*` and `✠` anywhere, alone or next to other text, as in `* ij.` or `✠ pax`. `\mbox{*}` and `\mbox{✠}` stay in the text font.
- `V/.`, `R/.` and `A/.` only at the start of the text. `℣` and `℟` anywhere.
- The signs are looked for after TeX has carried out the commands of the text, so `\textcolor{red}{V/.} Dómine` works. A sign inside a box, such as `\mbox{†}`, stays as it is and is no sign for any rule of this section.
- **[D]** `\utqsign` prints one sign, anywhere. Next to other text or outside a score, it has the size and the font of the text around it, and it also works in section titles and in running heads, also in capitals. In the bookmarks of `hyperref` it gives the text of the sign, such as `℣` or `A/`.

**Size and place.**

- **[D]** A cross alone above or below a bar follows the staff: `greextra` has a size of 2.5 staff spaces. A size command inside the text, such as `\large`, enlarges it in proportion.
- **[D]** Above the staff, all marks are at one safe height, with the *minima* as its reference. Section 3.2 has the details.
- **[D]** In the lyrics, and next to other text, a sign has the size of the text.
- A sign that is the whole text is as wide as its ink, so its centre is exactly on the bar. Next to other text, and outside a score, it keeps the advance width of its font.
- A dagger, star or cross written with `\utqsign` is the same as its character, in size, width and distances, alone or next to other text.
- **[D]** At the start of a syllable, the versicle, response or antiphon sign, its full stop and the space after it stay before the note. The vowel, the whole syllable (`lyric-centering=syllable`) or the start of the text (`role=recite`) is aligned with the note as if there were no sign. Gregorio also leaves the sign out when it looks for the vowel. **[D]** The same holds for a `✠` that opens a syllable with other text.
- The stroke is placed by the width of the letter: its middle is at 0.39 of the ink of V, 0.84 of R and 0.64 of A, and its size follows the height of the capitals. This gives Gregorio's places for Libertine, to within 0.05 em, and fits other fonts too. Italic and slanted fonts use the slanted strokes of `greextra`.
- The full stop after such a sign is as far away as after the plain letter: the kerning of the text font is kept, in scores and after `\utqsign`.
- **[D]** The drawings of `greextra` take the colour of the text, both that of `\textcolor` and that of the option `Color` of `fontspec`.
- **[D]** `[℣]` centres the sign itself on the note, and the brackets are not printed. **[D]** The written forms are not recognised after a bracket.
- **[D]** Ordinary spaces around a sign that is the whole text are left out. `\hspace` and `\kern` stay, so that a mark can be moved: `above=\hspace{1em}✠` moves the cross by half of 1 em, because the text is centred.

**[D]** The setting is `sign-font`, with the values `gregorio` and `text`. **[D]** The first is the default.

**Without the font**, or with `sign-font=text`:

- `gregoriotex` is not required. If `greextra` is missing, the text font is used, with one message in the log for the whole document.
- `†`, `*` and `✠` are the characters of the text font, with the size of the text. The written forms are still recognised, and give `℣` and `℟`.
- For the antiphon sign, and for `℣` and `℟` if the text font does not have them, the slash of the text font is drawn over the letter.

**Copied text** has `†`, `*`, `✠`, `℣` and `℟`. **[D]** The antiphon sign gives `A/`, which is how it is written, also in bookmarks.

**JSON report:** a text with a sign has `sign_font`, with the value `greextra` or `text`. For `\utqsign{versicle}`, `{response}` and `{antiphon}` it is not given.

uTqueanT reads the font directly. It does not load `gregoriosyms`, which defines short names such as `\Vbar` for the whole document and needs other packages; the document may load it or `gregoriotex` itself, before or after `utqueant`.

## 4. Lyrics

- **[3]** Syllables are centred on the vowel, with rules per language and `[...]` to mark the centre by hand. The alternative is to centre the whole syllable.
- **[3]** The syllable is typeset whole and the vowel is found in the resulting glyphs, which preserves kerning and ligatures.
- **[3]** If the vowel is inside a ligature such as `fi`, its place comes from the font's own division; without one, the vowel gets the total width minus that of the prefix. The JSON report says which rule was used.
- **[D]** A versicle, response or antiphon sign that opens a syllable does not count for its centre (section 3.4).
- **[3]** Each stanza has a fixed baseline across the system.
- **[D]** The lyrics stay at least 0.7 spaces below the notes and other signs of the system, and 0.4 below its slurs. If a slur needs more room, all the lyrics of that system move down together, just enough for it, with their hyphens and the texts under bars. Other systems do not change.
- **[D]** `role=recite` marks a reciting note, which carries a whole passage of text. **[D]** The text starts at the left edge of the note, which is drawn as a double whole note, unless `recite-note` gives it another sign (A64). A text longer than its line goes on over the next one. Section 4.1 has both rules.
- **[P]** The links of `hyperref` (`\href`, `\url`, `\hyperref[...]`) can be in any text of a score: a syllable or a part of it, a recited text, a text under a bar and a mark. They change neither the centre of the text nor its signs or the alternative text, and the area of the link is that of its letters. A text that is printed more than once, such as a mark with `affinity=both` or lyrics copied to other voices, has its link every time. A link that begins or ends between two letters of a ligature or of a kerning pair divides them, as `\textcolor` does, and the full stop after a sign such as `V/` loses its kerning if a link ends between them. Anywhere else the width of the text is the same as without the link.
- **[3]** Elisions with `~`, automatic hyphens and melisma extenders are supported:
  - **Elision ties (`~`, `\utqundertie`, `\utqovertie`, `\utqdoubletie`)** **[D]** (A71): reproduce GregorioTeX's `\greundertie`, `\greovertie` and `\gredoubletie` (`$\smile$` and `$\frown$` scaled proportionally to width `0.7em`, shifted vertically by `-1ex` and `+1ex`, with `-0.25em` kerns on both sides and `-0.7em` between `\smile` and `\frown` in a double tie, giving a net advance width of `0.20em` whose midpoint `0.10em` is the exact centre of the `0.70em` arc, preserving exact height and depth so notes, slurs and adjacent stanzas clear them). They take the active text colour from both `\textcolor` and `fontspec`'s `Color=`. Copied text gives `‿` (U+203F) for an undertie, `⁀` (U+2040) for an overtie and `⁀‿` (U+2040 U+203F) for a double tie; automatic alternative text turns all of them into word spaces (section 2.5). In a syllable of an ordinary sung note (not `role=recite`, not a text under a bar, not a mark and not `utqverses`), `~` draws the tie chosen by `lyric-tie` (`undertie` by default, or `overtie` or `doubletie`). On reciting notes (`role=recite`), under bars, in marks and in `utqverses`, `~` stays TeX's non-breaking space (preserving section 4.1). `\utqundertie`, `\utqovertie` and `\utqdoubletie` work anywhere in the document as well as inside scores, including in running heads, `alt`/`alt-prefix` and `hyperref` bookmarks. `\textasciitilde` still prints `~` and `\nobreakspace` still gives a non-breaking space everywhere. With `lyric-centering=vowel`, a syllable with an elision tie and no explicit `[...]` is centred on the midpoint of the first tie (JSON `center_rule = "elision"`); explicit `[...]` and `lyric-centering=syllable` override this.
  - **Melisma extenders** **[D]** (A72): when `melisma-extender=true` (the default), any non-empty syllable of an ordinary note (`role ~= "recite"`, not a bar text) that does not end with a hyphen (`not continues`) and spans two or more notes (`last ~= note`) receives a horizontal rule (0.07 staff spaces thick, sitting on the stanza's baseline, JSON `role = "extender"`, `note`, `last`, `stanza`). On the syllable's first line it runs from 0.15 spaces after the end of the text to the right ink edge of the melisma's last note on that line (including parentheses, *quilisma* or wide heads); on each continuation line it runs from the left ink edge of the first melisma note on that line to the right ink edge of the last. Any lyric text in the same stanza (such as *ij.* under a bar inside the melisma, or an overhanging next syllable) cuts out its width padded by 0.15 spaces on each side, and segments shorter than 0.4 spaces are omitted. No extender is ever printed beside `†` or `*` (section 3.4).

### 4.1 Reciting notes

**The sign.** **[D]** `recite-note` chooses it, for vocal scores (A64):

| Value | Sign |
|---|---|
| `double-whole` | The round double whole note of the music font. It is the default |
| `breve` | The square one of the music font, `noteheadDoubleWholeSquare` |
| `breve-wide` | A hollow square one as wide as the recited text, drawn by uTqueanT |
| `breve-wide-filled` | The same variable-width figure with its body filled in black |

- **[D]** There is no whole note. The sign for organ scores is **still open**: the maintainer will choose it later, and it may be another one.
- **[D]** `breve-wide` and `breve-wide-filled` have no greatest width, and are never narrower than the `breve` of the font. With several stanzas, the longest text decides. If the text takes several lines, each piece is as wide as its own text.
- **[D]** Their ledger lines are as long as the figure, with the usual extension beyond both ends. This holds for every ledger line, above and below the staff.
- **[D]** Their vertical bars at the ends have the height of `breve` and are 0.13 staff spaces wide, like a staff line. Their body is 0.56 staff spaces high (from −0.28 to +0.28), leaving clear white to the adjacent staff lines when the note sits in a space; in `breve-wide`, the horizontal strokes are 0.12 thick (leaving a 0.32-space opening that remains clear even on a staff line), and in `breve-wide-filled`, the whole body between −0.28 and +0.28 is filled (A66).
- **[D]** The notes stay where they are with `breve`, unless the figure would come too close to the next one. **[D]** The least white between the figure and the next ink, which may be an accidental or the sign of a change, is 1.0. A bar already keeps 1.0 from the text.
- **[D]** Slurs, marks, lyrics, bars and the warnings about collisions count the whole figure. **[D]** A phrasing slur begins or ends in the middle of it.
- **[D]** At the end of a line, the figure keeps the 1.0 of any last note (section 5), so its text ends there too.
- **[D]** The width does not count a sign that opens the text, such as `℣.`, because it stands before the note (section 3.4). A text that is sung on several notes gives none of them its width.

**A long text.** **[D]** A recited text that does not fit on its line breaks between words, and the reciting note is repeated on the next line, as many times as needed. A text that fits is engraved as before.

- **[D]** With several stanzas, each one breaks between its own words, and all go on from the repeated note. A stanza whose text has ended leaves its place empty.
- **[D]** The width of the line decides: every stanza has as many words on it as fit in the width that the line gives to the text, and at least one. If the next word of a stanza is too wide, the others may still have more.
- **[D]** The text is typeset once and then divided, so its kerning, ligatures, fonts and colours are those of the whole text. Its word spaces are never stretched. The spaces at the break are left out.
- **[D]** There is no break at a `~`, inside a box such as `\mbox`, a formula or text from right to left, between PDF literals that belong together, or after a sign that opens the text. A box around the whole text therefore keeps it on one line.
- **[D]** A link (section 4) does not hold the words together, so a line can end inside it. **[P]** Each line then has a link of its own, around its part of the text.
- **[D]** A last word that goes on with a hyphen stays on the line of the next note, unless it is the only word of the text.
- **[D]** The accidental of the note is repeated with it. The courtesy signs of a change come only after the end of the text.
- **[D]** A line that ends inside the text is justified by its notes before the text, if there are any. A line that has only the reciting note cannot be justified, and its text may end before the margin.
- A single word that is wider than a line is an error, as for any music that does not fit.
- The costs are in section 5. Copied text and the alternative text have the whole text once.

**JSON report:** a repeated note has the same `id` on every line, and `repeated` with the value `true` on each line after the first. The syllables under it have it too, and `text` with the words of their line. The model has the note and its text once. The figure of `breve-wide` has the role `note`, but is a `polygon` with its corners in `points` and those of its opening in `hole`. That of `breve-wide-filled` has the same `points` and no `hole`.

### 4.2 Psalm tones and pointed verses

**[D]** All command names, key names, styles and default measures in this section are confirmed (A68, revised to Latin names and the `\utq` prefix in A69; level 2 of the [psalmody design](proposals/psalmody.md)).

**Defining and engraving a psalm tone.**

- **[D]** `\utqdefinetonus{name}{body}` stores `body` (ordinary `utqueant` commands, including blank lines) globally under `name`, without executing it until the tone is engraved. It works in the preamble and in the document body. Leading and trailing spaces in `name` are trimmed; an empty or whitespace-only `name`, or a `name` that already exists, is an error.
- **[D]** `\utqtonus[score-options]{name}` engraves the stored tone inside a `utqueant` environment with `[score-options]`. Every setting of section 2.4 works (`recite-note`, `accent-signs`, `additional-notes`, `additional-size`, `part-names`, `music-font`, `staff-size`, `alt`, `artifact`, `geometry`, `render=false`...). The same tone can be engraved several times in one document with different widths, fonts or settings. An empty or unknown `name` is an error.
- A tone defined without note lyrics automatically draws its `function=additional` notes in parentheses under `additional-notes=auto` (section 2.3). A tone may also include verse 1 lyrics if desired.

**Pointed verses (`utqverses`).**

```latex
\begin{utqverses}[tonus=mode-1g, tonus-options={accent-signs=true, additional-size=small}]
  \psalmverse{Dixit Dóminus \acc{Dó}mino \acc{me}o: \mediatio\ Sede a \prep{de}\acc{xtris} \acc{me}is.}
  \psalmverse[number={}]{Glória Patri, et \acc{Fí}lio, \mediatio\ et Spirí\prep{tu}i \acc{Sanc}to.}
\end{utqverses}
```

- **[D]** Environment options (also accepting `accent-style`, `preparatory-style`, `verse-font`, `verse-skip`, `verse-indent` and `sign-font` from section 2.4):

  | Key | Effect | Default |
  |---|---|---|
  | `tonus` | optional name of a defined tone; when non-empty, engraves `\utqtonus[<tonus-options>]{<name>}` before the verses. An unknown name is an error | empty |
  | `tonus-options` | score settings forwarded to `\utqtonus` when `tonus=` is given | empty |
  | `start` | starting verse number, a whole number from 1; anything else is an error | `1` |
  | `numbers` | `true` or `false`: whether verses are numbered automatically | `true` |

- **[D]** Commands inside `utqverses` (short names exist only inside the environment and restore any prior meaning on exit; global LaTeX commands such as `\verse` and `\v` are never redefined; using the long commands outside `utqverses` is an error):
  - `\utqverse[number=<text>]{<verse>}` (short: `\psalmverse`): typesets one verse as a real LaTeX paragraph with hanging indentation (`verse-indent`, evaluated in the active verse font, preserved also inside list environments such as `quote` and `itemize`), separated from neighbouring verses by `verse-skip`.
    - Without `number=`: when `numbers=true`, prints `<n>.` followed by a non-breaking space and increments the automatic counter; when `numbers=false`, prints no number.
    - With `number={}` (empty or whitespace-only): prints no number and does not increment the automatic counter (for *Gloria Patri* or unnumbered verses).
    - With non-empty `number=<label>`: trims outer spaces, prints `<label>` as given (without appending a full stop) followed by a non-breaking space, and does not alter the automatic counter.
  - `\utqaccent{<text>}` (short: `\acc`): typesets `<text>` in a group with `accent-style` (default `\bfseries`).
  - `\utqprep{<text>}` (short: `\prep`): typesets `<text>` in a group with `preparatory-style` (default `\itshape`).
  - `\utqflexa` (short: `\flexa`): prints `\utqsign{dagger}` (`†`, respecting `sign-font` and copying as `†`).
  - `\utqmediatio` (short: `\mediatio`): prints `\utqsign{star}` (`*`, respecting `sign-font` and copying as `*`).
- **[D]** `verse-font` defaults to empty, in which case `utqverses` inherits the current `lyric-font` so the verses match the score's lyrics. Setting `verse-font` affects only the verses and not a tone engraved by `tonus=`.
- **[D]** Verses are ordinary LaTeX paragraphs: they break across lines and pages, work in `article`, `memoir`, `multicols`, `minipage`, list environments (`quote`, `itemize`, `enumerate`) and tagged documents (`\DocumentMetadata{tagging=on}`), where the tone score is a `Figure` with its alternative text and the verses stay real text paragraphs. Nesting `utqverses` inside `utqueant` or inside another `utqverses` is an error.

## 5. Spacing and breaking

- **[3]** Free chant is spaced by function: same neume, different neumes, syllables, words.
- **[D]** In every free-rhythm score, with or without neumatic groups, these distances go from ink to ink, up to the accidental if there is one. The zigzag of a *quilisma* and the parentheses of an additional note are ink like a head. A syllable without `/` counts as one group.
- **[D]** The preferred distances are those of the [model edition](references/nova-organi-harmonia.md) (A33), except those between the parts of a psalm tone (A63) and where two chord symbols or the notes of an organ need more room (section 2.3). **[P]** The minimums and the costs are initial values (check V5). Everything is in staff spaces, and ledger lines are not counted:

  | Between | Preferred | Minimum | Cost of a line break |
  |---|---|---|---|
  | Notes of a group | 0.7 | 0.35 | 2000 |
  | Groups of a syllable | 2.7 | 1.5 | 600 |
  | Syllables | 3.0 | 1.8 | 200 |
  | Words | 3.3 | 2.1 | 120 |
  | Parts of a psalm tone | 5.0 | 3.2 | 420, see below |
  | The texts of two parts | 4.0 | 2.5 | |

  - A line is justified by multiplying the preferred distances by one factor, never below the minimum. Both columns grow downwards, so the order holds on every line, at any width.
  - Inside a group, the preferred distance goes from head to head, and an accidental only needs the minimum before it. The group stays tight, but the heads around an accidental are further apart than the others.
  - The minimum between groups keeps their ledger lines apart. Inside a group, ledger lines may join.
  - **Limit:** a wide text pushes its syllable away from its neighbours, so two syllables can be further apart than two words elsewhere on the line. The text never separates the notes or the groups of a syllable.
  - A line only breaks inside a group that does not fit on one line, or when keeping it whole would leave a line almost empty. With the present costs, a line may be stretched up to about 5.5 times before that happens, and the notes of a group are then nearly 4 spaces apart. This needs a long group in a narrow column, such as a long melisma without `/`. In columns of about 35 to 45 mm at the default size, even a group of three or four notes that would fit on a line is cut now and then, when the alternative is a very loose line. The cost is one of the values to calibrate.
- **Parts of a psalm tone** (section 2.3). **[D]** The space between two parts is wider than between two words, and there is no sign between them (P1, P2). A part that begins inside a word has only the space between syllables (P6).
  - **[D]** The preferred distance is 5.0 between the notes of two parts, and 4.0 between their texts. Both stretch with the line, and the larger one decides (A63). After a recited text it is that between the texts. **[P]** The minimums are 3.2 and 2.5.
  - **[D]** The white between the texts begins where the text before it ends, whichever note that text belongs to, as before a bar (section 3.1). So a recited text that is sung on several notes is measured from the note that has it. With several stanzas, the one that needs the most room decides.
  - **[D]** With several stanzas, a part that begins inside a word or a syllable of one of them begins inside a word. If it begins inside a syllable, the distance is that between notes or groups, as without parts.
  - **[D]** Both notes need a part, and different ones. Around a bar, the distances are those of the bar, also between two parts.
  - **Limit:** the texts of two words have no preferred white of their own: it follows from their notes, and at natural distances is 3.3 and the width of a head, less half of each text. Between very narrow syllables, such as *i* and *a*, it can come near the 4.0 of two parts, and on a tight line, where the parts go down to 2.5, it can be larger. The notes themselves keep the order, unless a wide text pushes those of two words apart.
- **[D]** Around a bar of free chant the distances also go from ink to ink, so an accidental after it adds its own room. **[D]** The preferred ones are 2.0 before the bar and 2.2 after it, up to the next ink. **[P]** The minimum is 0.5 on each side, an initial value too. **[D]** The bar is then centred between the neighbouring heads, not counting the accidental, but always keeps the minimum from its ink. A text under it does not change this, but a reciting note before it does (section 3.1).
- **[D]** The ends of a line keep some room, measured on the ink (A36):
  - The white between the clef, or the signature if there is one, and the first ink of the music, accidentals included, is 2.0. **[D]** It is larger when a wide first syllable, or a wide mark on the first bar, would start before the line.
  - The white between the last note of a line and the end of the staff is at least 1.0, when the line ends without a bar. Its ledger lines may use this room. A line that ends with a bar has no such room: the bar ends the staff, unless a text or a courtesy signature reaches further.
  - This room is part of line breaking and justification. A justified line ends exactly 1.0 after its last note. A last line that is not justified has its natural distances, and its staff ends 1.0 after the last note.
  - When courtesy signs end the line, the distances of section 5.2 apply instead: 2.0 between the last note and the signs when there is no bar, and 0.5 after a sign that ends the staff.
  - **[D]** Only the notes need the room at the end. The lyrics, their hyphens and the text of a reciting note may use it up to the margin. If they reach further than that, the text ends with the staff and the last note is further from the end.
  - **[D]** An invisible bar prints nothing, so a line that ends with one also keeps at least 1.0 after its last note. The place of the bar can make it more.
  - **[D]** The room never shrinks, because the notes would then start or end at different places on different lines. A column too narrow for it is an error, as for any music that does not fit. At the default size this happens in columns of about 20 mm or less, in wider ones with a large signature (under seven sharps, one note with its natural already needs 26 mm), and when a single text, such as a long recitation, takes almost the whole line.
  - A justified line with a single note has nothing to stretch, so the note stays at the start.
- **[3]** Measured music uses a logarithmic scale of durations, with optical correction. **[P]** The preferred gap after a rhythmic event of duration `d` (in whole notes) is `0.65 + 1.85 * log2(1 + d / 0.20)` staff spaces (strictly monotonic from 64th to whole), adjusted by `+0.25` when a down-stem follows an up-stem and `-0.15` when an up-stem follows a down-stem, clamped above a minimum pad of `max(0.5, 0.45 * gap)`; up-stem flags still enforce full ink clearance via the staff rod. Mid-line bars are not pulled to the midpoint of neighbouring notes. Line breaking prefers barlines (cost `0`) and penalises mid-measure breaks (`5000`) so measures stay whole unless a single measure exceeds the line width.
- **[D]** **Bars of measured music** (2027-01-01). The white around a bar keeps its stroke from being read as the stem of a note. It goes from ink to ink. The flags, dots, accidentals and ledger lines of a note count as part of it. **[P]** A rest counts like a note.
  - The least white is 1.25 on each side (`bar-note-separation`), on every line, however tight. An accidental after a bar keeps it like a note.
  - The preferred white before a bar is `max(2.0, 0.75 * duration_gap)`. `bar-distance-before` replaces the 2.0. The ratio is not an option. After a bar the preferred white is 2.0 (`bar-distance-after`). **[P]** `duration_gap` is the distance above for the note before the bar, without the corrections for stems.
  - **[P]** As elsewhere, the preferred white shrinks and stretches with the line, and the least one does not. If the least white is the larger of the two, it wins, without a message.
  - **[P]** With several staves, the ink nearest to the bar on any of them counts, and the longest of the notes that begin last before the bar gives its `duration_gap`.
  - **[P]** The dots of a repeat belong to its bar. An invisible bar has the same distances as a visible one.
  - **[P]** A clef before a bar counts as its first ink, so the note before keeps these distances from the clef. The other distances of the signs of a change are those of section 5.2, which are fixed: 1.0 between a small clef and the bar after it, and 2.0 between a new signature or meter and the music. A tie over the bar, or a chord symbol or a text wider than its note, can make the white larger, never smaller.
  - **[D]** A tie that is cut at the end of a line goes on to the bar there, 0.1 before it, only if it is then at most 6 long. Otherwise it is 1.8 long and ends before the bar. So a whole note reaches the bar at its preferred distance, where the tie is about 3.8 long, and most notes do on stretched lines; only on a loose line would the tie be a long flat stroke. The limit was 2.4 before, too short for a half note with these distances. It is the same for the ties of an organ under free chant.
  - The least white is never given up. Music that does not fit with it is divided between more lines, inside a measure if necessary, and if that is not possible the score stops with the usual error.
  - These values replace 1.2, `0.7 * duration_gap` and 1.4, with a minimum of 0.5. **They change the spacing of every measured score**, and can change its line breaks. Free chant, and an organ under it, stay as they were.
- **Line breaks under a tie, in measured music.** **[D]** (2027-01-01) A break that cuts a tie costs more, so that no tied note is left alone on a line. This is a cost and not a prohibition: music that can only be divided there is, and a break of the author costs nothing, as everywhere.
  - **[D]** A break that cuts a tie costs 100 more, at a bar or inside a measure. This is what a line stretched to twice its preferred distances costs, so a tie is cut when the other lines would be looser than that.
  - **[D]** A line that begins with a cut tie and on which no note begins costs 2500 more, also if rests, or other notes tied to the first one, follow. It is half the cost of a break inside a measure, so measures stay whole: in a column too narrow for the last two measures together, the tied note stays alone. It also does if another line would have to be stretched to about 6 times its preferred distances or more.
  - **[D]** With several staves, one voice with a tie at the break is enough for the first cost, and more voices do not raise it. For the second one, no note begins on the line on any staff. So a line whose last chord begins in some voices and is tied in others only has the first cost, like a chord with only some of its notes tied.
  - **[D]** Free chant has neither cost, also with tied notes on the organ staves. There the divisions and the words of the chant decide the lines, and every line has notes that the voice sings.
- **[3]** Consecutive syllables of a stanza keep their minimum distance even with several notes in between.
- **[3]** Collisions are tested with boxes and `cutOut*` anchors first, and with outlines only when the boxes overlap.
- **[3]** Breaks are chosen by dynamic programming over the whole score. **[D]** The breaks of the user (section 2.3) are fixed first, cost nothing, and the best lines are chosen around them.
- **[D]** No line has only bars, if the score has notes. Bars stay on the line of the note before them, except where a repeat starts (section 3.3), and a score that begins with bars has its first note on the line of these bars.
  - If the bars and the first note do not fit on one line together, the score stops with the usual error, which gives the width that the music needs and the width of the line. A bar alone on a line would hide the problem, and this is what happens with any other music that cannot be divided.
  - A score without notes has all its bars on one line.
- **[3]** In chant the order of preference is *finalis* and *maior*, then *minor*, *minima* and *minimis*, then a syllable boundary. The inside of a melisma is the last resort.
- **[D]** A line break after an invisible bar that holds a text of the lyrics costs the same as one between two words, 120, because such a bar is no division (A52). An invisible bar without a text keeps its cost, 0. A break of the user costs nothing here too.
  - **[D]** With a visible bar in the same row, that bar decides: the last bar if it is visible, or else the last visible one before it.
- **[D]** In a psalm tone, lines break preferably after the `mediatio`, then after the `flexa`, and never between the notes of a cadence (`flexa`, `mediatio` or `terminatio`) unless nothing else fits. **[P]** The costs:

  | Place | Cost |
  |---|---|
  | After a `mediatio` | 0, whatever bar follows, or none |
  | After a `flexa` | 40, in the same way |
  | Between two other parts without a bar | The usual cost and 300 more: 420 between words, 500 between syllables |
  | Inside a cadence, also at a bar | The usual cost and 10 000 000 more. This is more than the worst line can cost, so a very loose line comes first |

  - After a `flexa` or a `mediatio` that ends inside a word, without a bar, the third row applies.
  - **[D]** Inside an `accent-group`, a line break has the same extra cost as inside a cadence, even on notes without `part` (A67; the numeric value awaits check V5).
  - A break of the user costs nothing here either.
- **Inside a recited text** (section 4.1). **[P]** A line break between two words of the text costs 200, and 10 000 000 more on a note of a cadence. A line that ends inside the text and has nothing to stretch has another cost, for the white left at its end: 100 for 10 staff spaces, as for a line stretched to twice its distances, and it grows with the square of the white.

### 5.1 Slurs over neumes

**[D]** Each neumatic group of two or more notes has a slur over it, by default. `neume-style=spacing` removes the slurs; the notes stay in the same places.

- The groups are those of section 2.3, so a syllable without `/` counts as one. A bar inside a syllable ends the group.
- A single note has no slur, and neither has a reciting note. **[D]** A reciting note inside a group divides it: only the other notes, two or more together, have a slur.
- The slur is above the notes (below them with `melisma-slur=above`), a filled curve with the thicknesses that the music font declares (`slurEndpointThickness` and `slurMidpointThickness`).
- **[D]** It goes from the middle of the first head to the middle of the last, one arch with no other bend. Each end is 0.15 to 0.3 spaces above the head, or above the ledger lines under the staff. In a leap, the lower end may be up to 0.4 of the difference higher; when a high note or an accidental is next to an end, both may be up to 0.8 higher. Moving away from a staff line can add a little to both.
- **[D]** The curve is designed for a white of 0.2 spaces to the heads, accidentals and ledger lines of its group, using the `cutOut*` anchors, and to the box around the zigzag of a *quilisma*. The tests require at least 0.1 everywhere.
- **[D]** The ends and the top keep 0.28 spaces from the staff lines, measured to the middle of the stroke. This is strict for the ends and a preference for the top.
- **[D]** A group cut by a line break has one part of the slur on each line. The first goes to the end of the staff. A line with a single note of the group has its part too. The slurs are not part of the ink that the room at the ends of a line is measured to.
- **[D]** After a line break, the next part of a cut slur, of a group or a phrasing slur, begins 0.8 spaces after the clef or the signature.
- The height of a system includes its slurs. The JSON report gives each one with its first and last notes and both edges of the curve.

**[D]** In a long melisma of several groups, each group keeps its slur, and a phrasing slur covers the whole melisma. The two kinds curve in opposite directions (A34).

- **[D]** The slurs of the groups stay above the notes. The phrasing slur goes below them, from the first note of the syllable to the last, and below any bar in between.
- **[D]** `melisma-slur=above` exchanges the sides in the whole score: the slurs of all groups go below the notes, also in short syllables. `melisma-slur=none` removes only the phrasing slurs.
- **[D]** A melisma is long when its syllable has three groups or more; `melisma-groups` changes the number. Single notes and reciting notes count, and a bar begins a new group. A syllable without `/` or `neume=` is one group, even with bars inside it, and has no phrasing slur.
- **[D]** With several stanzas, a melisma ends wherever a syllable of any stanza begins. Notes without lyrics have no phrasing slur.
- **[D]** `neume-style=spacing` removes the phrasing slurs too. Alone, one would look like the slur of a single group, which is what a slur means everywhere else.
- **[D]** The phrasing slur follows the rules above for its thicknesses, ends, staff lines and clearance, and it clears bars too. It is flatter for its width, and its long middle prefers to stay 0.45 spaces from the staff lines. Like the other slurs, it is a single arch: a wide leap, or a bar beside notes far from the slur's side (high notes when it is below, low notes when it is above), can still make it deep.
- **[D]** The phrasing slur never moves a note, a bar or a syllable sideways. The lyrics may move down (section 4).
- **[D]** A melisma cut by a line break has one part of the phrasing slur on each line, with the same limits as the parts of a group.
- Marks with `place=auto` clear it. A mark with a chosen place that touches it gives a warning (section 3.2).
- The JSON report gives it the role `phrasing-slur`, while the slur of a group has the role `slur`. It adds `groups`, the number of groups of the melisma. Any slur below the notes has `below`.
- Measured music has no phrasing slurs.
- **[P]** When organ accompaniment is engraved, lower voices on the same staff may need another arrangement, because the space below the notes will not be free.

### 5.2 Clef and key changes

**[D]** These are the rules of decisions A38, A39, A40 and A60. The distances are in staff spaces, from ink to ink.

| Case | Signs |
|---|---|
| New clef | Small, right before the next note, or before the bar if there is one, except after a *virgula* |
| New signature | Of normal size, before the next note, or after the bar if there is one |
| New signature without signs | One natural for each sign of the old one, in the places that the clef in force gives them |
| Before a `repeat-start` or `repeat-both` within a line | Clef, signature, bar (A40, section 3.3) |
| Both | Clef, bar, signature. A *virgula* precedes both signs. Without a bar, clef and signature |
| Line break at a change | The same signs end the line, as a courtesy; the next line begins with the new clef and signature, of normal size and without naturals |

- **Size.** The small clef is the change glyph of the music font, such as `gClefChange`. No font tested has one for `treble_8`, so its normal glyph is scaled as much as the font reduces its G clef: 0.66 in Bravura and 0.75 in Leland. **[D]** Without any change glyph the scale is two thirds.
- **Naturals** appear only when the new signature is empty, because then nothing else would announce the change. Between two signatures with signs, the new one is enough.
- **A new clef does not repeat the signature** in the middle of a line. The next line shows it in the places of the new clef.
- **Bar.** The signs go with a bar as in the table. **[D]** Every visible bar counts, from the *virgula* to the *finalis*; of several in a row, the last one. Where a repeat starts, section 3.3 says which bar has the signs. An invisible bar does not count: it would leave a clef alone, far from its note.

| Between | Distance |
|---|---|
| Note and sign | That of section 5 before the next note or bar, preferred and minimum: 3.0 between syllables, 0.7 inside a group, 2.0 before a bar |
| Clef and note, or clef and bar | 1.0; inside a group 0.7, like its notes |
| Clef and signature | 0.5, as at the start of a line |
| *Virgula* and clef | 1.0, also at a line break |
| Bar and signature | 1.5 after a *minima* or *minimis*, including before naturals. 1.0 after any other bar |
| Signature and music | 2.0, as at the start of a line; after a bar of free chant, at least 2.0 and by preference 2.2, as after any bar |
| Last note and courtesy sign, without a bar | 2.0, the preferred distance before a bar |
| Last sign and end of the staff | 0.5, as before the first clef |

- The distances after a sign do not stretch, so it stays with its note or bar when the line is loose, and whatever the lyrics add goes before it. Only the 2.2 between the signature of a bar and the next note stretches, as after any bar.
- **[D]** A bar with signs around it is centred together with them between the neighbouring heads. A *virgula* followed by a clef alone stays with the clef next to the note. Its marks stay centred on the bar alone.
- **End of a line.** When a courtesy sign ends a line without a bar, the 2.0 between the last note and that sign replaces the 1.0 of A36. **[D]** It is larger only when a text reaches further, when the line has nothing to stretch or when an invisible bar ends it: the sign then stays at the end of the staff. With a bar the order is the same as within a line, except where a repeat starts (section 3.3). A clef alone leaves the bar as the end of the staff, except at a *virgula*, where the clef ends the line. A new signature always comes last.
- **[D]** The 2.0 never shrinks, but the distance before a bar does, down to its own minimum: 0.5 in free chant, `bar-note-separation` in measured music. On a very tight line, a courtesy clef before a bar can therefore be closer to the note than one without a bar.
- **[D]** **Line breaking** knows the real width of both cases: the signs within a line, or the courtesy signs and the start of the next line, whose width depends on the clef and signature in force. A change does not make a break better or worse.
- **Slurs.** A change inside a group does not cut its slur, which passes over the signs (under them with `melisma-slur=above`), and the phrasing slur passes on its own side. **[D]** Both clear the signs like the accidentals of the group. A part that is cut at the end of a line passes the courtesy signs too, and ends beyond them: above them, or below them for a slur under the notes.
- **[D]** Marks with `place=auto` and the lyrics clear the signs as they clear the first clef. A mark with a chosen place that touches one gives a warning.

**Custos** **[D]** (A72). With `custos=true` (`false` by default), every system except the last ends with a *custos* showing the pitch of the next line's first note (including a repeated reciting note on a multi-line recitation). A one-line score and the last line of any score have none (section 6).

- **Shape.** Drawn by uTqueanT as a vector polygon (identical across Bravura, Leland and every music font): a wavy check-shaped head 0.80 staff spaces high centred vertically at the pitch `y` (0.78 spaces wide for ledger lines, 0.92 wide including the slender tail), with the tail pointing upward to `y + 1.15` when `y < 1.5` and downward to `y - 1.15` when `y >= 1.5`.
- **Accidental and ledger lines.** Positioned in the clef of the next line; shows a normal-size accidental (`0.2` spaces before the head, and `0.1` before a ledger line at its height) if and only if the next line's first note prints one (its alteration differs from the next line's key signature). When `|y| >= 3`, ledger lines span the head with `legerLineExtension`.
- **Place and spacing.** Stands at the end of the staff, `0.5` spaces (`sign_end`) before the right margin and at least `1.0` space (`custos_gap`) after the last note, bar or courtesy sign(s). When courtesy clef/key changes appear at the break, they stay in their order above and the *custos* follows them. Line breaking and justification reserve the real width of the *custos* (and its accidental), so it never collides or passes the margin.
- **Clearance and report.** Cut slurs, marks above/below, accents/braces, part names and lyrics clear the *custos* (with its accidental and ledger lines), and system `top`/`bottom` include it. The JSON report gives `role = "custos"` (`op = "polygon"`, `points`, `note = next_first_note_id`) and, when present, `role = "custos-accidental"` (`note = next_first_note_id`). Alternative text ignores it.

## 6. GABC

- **[3]** One reader, with the same options for conversion and direct inclusion. Both ways must give the same geometry.
- **[D]** Default: `neume-style=slur`, as in every score (A28). The alternative is `spacing`: the notes of a neume are only closer.
- **[3]** Default: `breaks=respect`. The alternative is `auto`.
- **[D]** The *custos* is optional and off by default (`custos=false`, section 5.2), also for GABC conversion and direct inclusion, and is omitted on the last line when enabled. Manual/placed *custos* elements in GABC (`g+`, `z0`, `z+`, `z-`, `[nocustos]`) are ignored with an `info` entry.
- **[3]** TeX commands inside GABC are never executed. All special characters of imported text are neutralised, and a fixed table recognises the common liturgical symbols.
- **[3]** Whatever is not supported, NABC included, goes to a report with file, line and column. Nothing is lost silently.
- **[D]** Lines and columns start from 1. A column counts characters (code points of UTF-8), not bytes.
- **[D]** Each entry of the report has a stable code and a severity. An `error` means that the source is malformed and its reading is a guess; a `warning`, that the reading is certain but something in it is ignored or suspicious; an `info`, that nothing sung is lost, because the source only chooses between forms that modern notation does not tell apart, such as a *virga*, or helps the layout of square notation.
- **[D]** `convert` shows all errors, writes nothing if there is one, and keeps the last valid output. Warnings never stop it (A50). A source without anything to engrave is an error too.

**Direct inclusion.** `\utqscore{kyrie.gabc}` engraves the source in one run, without shell escape. The rules here are **[D]**:

- The extension of the file that is found chooses the form, in small or capital letters: `.gabc` is a GABC source and anything else is LaTeX code. LaTeX finds both as it finds any input file, and gives its usual error if there is none. TeX also looks for the name with `.tex` after it: `kyrie.gabc` can find `kyrie.gabc.tex`, which is LaTeX code. If both exist, the exact name wins in the folder given, but on the search path of TeX the one with `.tex` can win.
- TeX takes consecutive spaces in a name as one, so a file whose name has two spaces together is not found.
- The package makes the commands of a converted file in memory and gives them to TeX with the category codes of plain LaTeX. It can therefore be used inside the argument of a macro, and both ways give the same score.
- `breaks` is the option `--breaks` of the command line, `hollow-notes` is `--hollow-notes`, and `lyric-language` is `--language`. All other settings work as with a converted file.
- With an error nothing of that score is engraved, also with `render=false`. All errors go to the terminal and the log as `file:line:column: error: text`, followed by one LaTeX error with the counts.
- Warnings give one LaTeX warning for each file, with the counts of errors, warnings and `info`. The log then has each message once, with all its places as `line:column`. If the same source is used again with the same `breaks` and `hollow-notes`, the log has only the counts.
- If there are only `info` entries, their number goes to the log.
- A message of the engine gives both places: `kyrie.gabc:5:10, in main.tex:12`.

### 6.1 From GABC to modern notation

One module gives the elements of section 2.2, for conversion and for direct inclusion. Each has the file, line and column of its origin, and an identifier that depends only on the source and the options: `n1`, `b1` and so on.

**Pitches and accidentals**

- **[D]** The clef is a treble clef. The C clef of GABC gives `c''` and the F clef `f'`, on any line, without transposition (A45). A change of clef in the source changes how the next positions are read and never the modern clef.
- **[D]** A clef with a flat, such as `cb3`, gives a key signature of one flat (A47). **[D]** It is always B flat. A later clef with or without the flat changes the signature.
- **[D]** Without a clef before the first note the source is read with `c3`, as in Gregorio, with a warning. Of two linked clefs only the first counts, with a warning. A clef with which no note is read, because another one replaces it or nothing follows, gives an `info`.
- **[D]** An accidental in the melody is valid until the end of the word, the next bar or a natural, whichever comes first (A47). Every note that it alters shows its sign, as in A22. **[D]** It is valid only at its own height, and another accidental there replaces it. A natural also cancels the flat of the clef. One that no note takes gives a warning, and one that repeats what is already valid, such as a natural on a natural note or a second flat in the same word, an `info`.

**Notes and groups**

- **[D]** `/`, `//` and a space divide a neume into groups; `!`, `/!` and `/0` do not (A46). **[D]** `/[n]` does if *n* is above 0. A line break, a clef, a bar and a new pair of parentheses also begin a group.
- **[D]** `gss`, `gsss`, `gvv` and the like give that many separate notes in one group, with its slur (A48).
- **[D]** Signs that are not engraved yet, such as the *episema*, the *mora*, the *ictus*, liquescence, the *oriscus* and the *stropha*, give an ordinary note and a warning (A49).
- **[D]** The *quilisma* gives a note with its zigzag (A54). **[D]** So does the *quilisma quadratum* (`W`), with an `info`. Another sign on the same note, such as an *episema*, keeps its warning.
  - **[D]** A file converted before this sign existed has ordinary notes there and is still valid, and the number of its format is the same. To get the zigzag, convert the source again. The package does not ask for it, because the source has not changed.
- **[D]** Psalmody accents and epentheses (section 2.3 and section 4.1 of the [psalmody design](proposals/psalmody.md)):
  - `r1` (*accentus*) on a note gives `function=accent` without warning, unconditionally. On a repeated shape (`bivirga`, `trivirga`, `distropha`, `tristropha`), it attaches only to the first expanded note. On a non-note (such as an accidental), it keeps its `note-sign-ignored` warning.
  - `[ocba:...]` in range form (`[ocba:1{]` to `[ocba:0}]`) collects all consecutive notes from the opening note through the closing note inclusive (expanded notes of repeated shapes included). When it opens and closes on notes, spans at least two notes, does not overlap another `[ocba:...]` on the same note, and has no bar between its first and last note (clef/key changes and line breaks are allowed), it gives every note in the span an automatic `accent-group=` (`a1`, `a2`, ...) without warning, unconditionally. Fixed-width `[ocba:1;6mm]`, unclosed ranges, non-note ends, spans shorter than two notes, spans divided by a bar, and overlapping ranges emit `attribute-ignored` and no `accent-group=`.
  - `r` (*punctum cavum*) is controlled by `hollow-notes=ignore|additional` (`ignore` by default). With `ignore`, hollow notes keep their `shape-ignored` warning. With `additional`, a hollow *punctum* (`r` alone, not `r0`, `G0r`, `gwr`, `gvr` or `ixr`) gives `function=additional` without warning; if the same note also has `r1`, `function=accent` prevails and `shape-ignored` warns about the conflict.
- **[D]** Notes without a text of their own belong to the melisma of the syllable before them, also after a bar, unless `†` or `*` came in between. The latter are notes without lyrics.

**Bars, texts and lyrics**

- **[3]** Bars follow the table of section 3; `;1` to `;8` and `,1` to `,8` are Dominican bars, within the limit for the lines of the source staff. **[D]** A bar that is higher, or in parentheses, has its ordinary form, with a warning.
- **[D]** The text of a syllable that has only a bar goes under this bar, except for the signs of A51 and standalone `Ps.` of A57 below. A text without notes, such as `*()` or `ij.()`, goes under the bar directly before it, or else directly after it, if that bar has no text of its own; otherwise it gets an `invisible` bar. Inside a word, letters without notes join the next syllable that has notes, or else the last one, unless a bar, or a line break with notes after it, comes between: they are then a text without notes, as in `a(gz)b() c(h)`.
- **[D]** A bar separates too (A53): letters without notes directly after a parenthesis with a bar, and without a later note in the word, do not join the syllable before the bar. In `a(g::)<sp>V/</sp>.() Ve(h)` the sign goes under the bar. Letters with a later note in the word still join it, as in `a(g:)b()c(h)`, and after a line break A51 below applies.
- **[D]** `†` and `*` at the beginning or at the end of the text of a note go to a bar in the same way, because they are never in the syllable of a note (section 3.4). In the middle of it they are printed as plain text, with a warning. Under a bar inside a word they end the word, with a warning.
- **[D]** A syllable has the final hyphen of section 2.2 when a later one of the same word has a text. A forced hyphen at the end of a word is printed as text.
- **[D]** The forced centre `{...}` becomes `[...]`. Without a letter in it, or under a bar, it is ignored with a warning. Brackets of the source are printed as text and never centre anything.
- **[D]** Italic, bold, small capitals and typewriter type are kept; colour and underlining are not, with a warning.
- **[D]** Elisions: in a sung note syllable, `~` becomes an elision tie (`~`, respecting `lyric-tie=`, section 4), and `<sp>ut</sp>`, `<sp>ot</sp>` and `<sp>dt</sp>` become `\utqundertie{}`, `\utqovertie{}` and `\utqdoubletie{}` without warning; a forced centre `{...}` accepts an elision tie inside it. Under a bar or in loose text without notes, all four become a space with an `elision-ignored` warning. `<e>...</e>` keeps its `elision-ignored` warning. `<sp>~</sp>` and `$~` stay literal `~` and never draw a tie.
- **[D]** The special characters are `<sp>` with `ae`, `oe`, `'ae`, `'oe`, `V/`, `R/`, `A/`, `*`, `+` (the dagger), `\`, `&`, `#`, `_`, `%` and `~`. `V/.`, `R/.` and `A/.` at the beginning of a text are the signs of section 3.4. An unknown code is printed as text, as in Gregorio, with a warning.

**Line breaks**

- **[D]** With `breaks=respect`, `z` is a line break and `Z` one with `justify=false`. Those before the first note or after the last one are left out with an `info`.
- **[D] Limit:** what comes after a line break and before the next note is printed at the end of the line *before* the break, because bars, with their texts, stay on the line of the note before them (A43). A text there, such as `*` or *ij.*, gives a warning, and a bar without text an `info`. To have a text on the new line, write it in the syllable of the note.
- **[D]** The exception is a versicle, response or antiphon sign that stands alone, without notes, such as the `℣.` of the next verse in `(::Z) <sp>V/</sp>.() b(h)`. It goes to the start of the text of the next note's syllable, as if the source had `V/. b(h)`, and so to the new line (A51). The vowel stays aligned as section 3.4 says.
  - **[D]** This holds for all forms that section 6.1 recognises, with or without the full stop where the form allows it, also for several signs. With any other text beside it, such as `℣. 1.`, the sign stays where other texts do.
  - **[D]** Bars between the break and the note do not stop the sign, not even one in its own parentheses, as in `V/.(::)`; they stay on the line before. A sign written before the break, as in `V/.(z)` or `V/.(::z)`, stays there.
  - **[D]** If the next note has no text of its own, the sign alone is its text, and the melisma before it ends. If its text begins with another sign, both are printed.
  - **[D]** The sign keeps its style, but not a forced centre, which gives a warning. In the elements it keeps its own line and column.
  - **[D]** With no note after it, or with `breaks=auto`, there is no line that begins there, so the sign is treated like any other text without notes.
- **[D]** Standalone `Ps.` without notes (exact letters `Ps.` after trimming whitespace, with any GABC text styles and no other text beside it) always moves to the start of the next note's syllable whenever there is a following note (A57). This holds whether it is written in a bar syllable (`<i>Ps.</i>(::) Qui(ehg)`) or in empty parentheses (`(::) <i>Ps.</i>() Qui(ehg)` or `(::Z) <i>Ps.</i>() Qui(ehg)`), before or after a line break, and under both `breaks=respect` and `breaks=auto`. It keeps its styles and origin, drops any forced centre with a warning, leaves bars in place (with no `text-before-break` warning), combines in source order separated by spaces with A51 signs, and becomes the text of a textless next note (ending any melisma before it). When no note follows, or when other text accompanies it (such as `Ps. 79.` or `Ps`), it stays under the bar.
- **[D]** Other texts without notes after a line break keep the limit above (A61): only A51 signs and standalone `Ps.` move to the next note.
- **[D]** With `breaks=auto` all are left out, without a message.

**What is not carried over**

- **[3]** Everything else has an entry in the report: texts above the staff, translations, braces, slurs, choral signs, ledger lines, *custodes*, hints for the spacing and for line breaks. TeX code is always dropped. **[D]** Only what says nothing in modern notation goes without an entry: comments, the width of a space, the soft form of an accidental (`X`, `Y`, `##`), a clef that repeats the one in force, and a style or a blank around nothing.

**What the writer of LaTeX code escapes.** The texts are literal. `convert`:

- escapes `\ { } $ & # ^ _ ~ %`, and writes `"`, `'` and `` ` `` as the commands of LaTeX for the plain characters, so that they stay as they are in the source. **[D]** `\kern0pt` separates the pairs that the font would join, such as `--`, `,,` and `<<`;
- writes `~` elisions in sung note syllables as raw `~` (respecting `lyric-tie=`), and `<sp>ut</sp>`, `<sp>ot</sp>` and `<sp>dt</sp>` as `\utqundertie{}`, `\utqovertie{}` and `\utqdoubletie{}`, while literal `~` (such as `<sp>~</sp>` or `$~`) is escaped as `\textasciitilde{}`;
- leaves all other characters as they are, because `\utqsource` gives them their usual meaning (section 2.1);
- puts in an `\mbox` the characters marked as plain text, because uTqueanT would read them as a sign, a centre or a hyphen;
- adds the brackets of a centre and the final hyphen itself.
- **[D]** **Limit:** the typography of the document still applies to the texts, as to any other: the French of `babel` puts a space before `;`, `:`, `!` and `?`.

The headers are only in comments, where nothing needs an escape. TeX code is dropped only from those that Gregorio gives to TeX (`annotation`, `mode`, `mode-modifier`, `mode-differentia` and `def-m`); in the others, such as `name` or `book`, a `\` is an ordinary character. **[D]** Each value has one line, so that it can stand in a comment: ends of lines become spaces.

## 7. Phases

| Phase | Delivers |
|---|---|
| **0. Proofs** | LaTeX commands, model, corpus of ten pieces, prototype with staff, lyrics and *minima* |
| **1. Base and bars** | Fonts, staff, clefs, key signatures, notes, accidentals, neumatic groups and their slurs, every bar and its marks |
| **2a. Chant input** | Preprocessor with the GABC reader, report, direct inclusion |
| **2b. Chant setting** | Lyrics, stanzas, recitation and the parts of psalm tones, alignment, spacing, breaking, *custos* |
| **2c. Version 0.x** | Examples, transcription guide, known limits, editing tests |
| **3. Rhythm** | Measures, stems, beams, tuplets, the other slurs |
| **4a. SATB** | Simultaneous voices, on two and on four staves |
| **4b. Organ** | Chords, brace, divisions on the vocal staff only by default, accompaniment of free chant, and chord symbols written by the author or generated from the harmony |
| **Relative octaves** (after 4b) | An optional mode like LilyPond's `\relative`, so that octave marks need not be repeated. The syntax is not decided. Two more small tasks go with it: centred lyric blocks (`lyric-block-align`), and ids for the notes of `\syl`. Release 0.3.0 also has psalm tones without a text, breves and measures of free length in measured music, signs of return (*segno*, *coda*, *Fine*), volta brackets, pickups in the middle of a score, fermatas on notes and tempo marks |
| **4c. ABC input** | Preprocessor (`check` and `convert` to `.utq.tex`) and direct inclusion (`\utqscore{file.abc}`, without shell escape) for modern music in ABC notation (melodies, lyrics, chords, and multi-voice SATB/organ) |
| **4d. Square notation** | The chant in square notation, drawn by uTqueanT with the fonts of the Gregorio project, above organ staves in modern notation |
| **4e. Open issues** | What remains of the issues of phases 1 to 4 ([plan](proposals/open-issues.md)) |
| **4f. Fixed values** | Every value fixed in the code becomes configurable, or has a written reason not to ([plan](proposals/configurable-values.md)) |
| **5. Version 1.0** | Manual, CTAN packages (`utqueant` and one per font), `texlive-nix` integration |
| **After version 1.0** | The triple notation, with adiastematic neumes, then phases 7 to 11 of the issues |

**[3]** A notation of our own, if the editing tests approve it, comes in phase 3.

**[D]** Square notation (phase 4d) serves mixed scores: the chant in square notation above an organ in modern notation. Scores of chant alone are allowed, without a promise of parity with Gregorio, which remains the tool for them. The [plan](proposals/gregorian-notation.md) has the details.

- uTqueanT draws the neumes itself, with the fonts of the Gregorio project. This replaces the integration with GregorioTeX decided before (A37): GregorioTeX sets a score as a TeX paragraph, while uTqueanT chooses its own line breaks, and a mixed system needs one set of columns and one choice of breaks.
- The phase starts with a prototype of one system, for the maintainer to approve.

**[D]** The [plan of releases](proposals/releases.md) says which version has each phase.

## 8. Verification

- **[3]** Geometry is exported as JSON **and** measured in the PDF, with a tolerance of 0.05 pt from the chosen rule.
- **[3]** Both ends of every bar are checked, on four and five lines. **[D]** Only five-line staves are engraved (A44), so the ends on four lines are checked in the computation and not in the PDF.
- **[3]** Three widths: an annotated bar goes from the middle of a line to the margin and then to the next line.
- **[3]** Widening a syllable never reduces a minimum distance.
- **[3]** A canary macro in GABC must not run, also in the generated LaTeX code. **[D]** The test puts it in every field, and reads the file in a document where the digits and most of the punctuation are active and run the canary too.
- **[D]** A converted file, its source included directly and the elements given to the engine give the same model and the same geometry: with both values of `breaks`, at two widths and with both music fonts.
- **[3]** Everything compiles with `-no-shell-escape`.
- **[D]** Shorthands and linked elements give the same geometry; wrong identifiers give errors.
- **[2]** A document compiles with only the Bravura package installed and, choosing that font, with only Leland.
- **[2]** Conversion and engraving are independent: one generated file, without the tool or the source, compiles at two widths and with another font.
- **[3]** Bravura and Leland at 14, 18 and 22 pt; `memoir`, `beamer`, `multicols`, `minipage`, footnotes and GregorioTeX.
- **[3]** Performance is measured with one page and with 50, five times each. The goal is 1 s per page of chant.
- **[3]** Blind review with three pieces: a psalm with four stanzas, a transcription with every division, and an SATB piece with a slur across a break.
- **[3]** Alternative text per score from phase 1 on. **[D]** The tests read it in the PDF, with and without tagging, and check that the page is the same without it.

### 8.1 Measured melodies

The [phase 3 proof sheet](../examples/corpus/measured.tex) brings together [pieces 08 and 20–23](../examples/corpus/README.md#measured-melodies). The tests compile it with Bravura and Leland at 14, 18 and 22 pt. They check bar times in the model and measure the printed staves, notes and signs in the PDF. The maintainer approved the melodies in all six settings on 2026-12-30, meeting the [phase 3 criterion](PLAN.md).

### 8.2 One hymn on two and four staves

The [hymn proof sheet](../examples/corpus/hymn.tex) prints [piece 24](../examples/corpus/README.md#a-hymn-on-two-and-four-staves) on two and on four staves, from a single file of notes and lyrics. The tests compile it with Bravura and Leland at 18 pt. They compare the events, times, pitches, timeline and syllables of both models. In the PDF they read each voice back from its heads and stems, check that what sounds together is aligned, that each syllable is under its note (under every voice on four staves), the accidentals, bars and curves, and that notes, signs, bars, beams, curves and words do not overlap. The maintainer has not reviewed the proof yet.

### 8.3 Chords

The [chord proof sheet](../examples/corpus/chords.tex) prints [piece 25](../examples/corpus/README.md#chords). The tests compile it and a set of [chord tests](../tests/geometry/chords.tex) with Bravura and Leland. In the PDF they compare each chord with a list written by hand: heads and their side of the stem, stem, flag, dots, accidentals and their columns, ledger lines and ties. They check that no two objects overlap, there and in random chords laid out with the metrics of both fonts. The maintainer has not reviewed the proof yet.

Ties of some notes of a chord are in these tests and in those of free chant with an organ (section 8.4), with the notes and the side of each tie written by hand. The [proof sheet of such ties](../examples/corpus/ties.tex) prints [pieces 29 and 30](../examples/corpus/README.md#ties-of-some-notes-of-a-chord). Random chords and random chants in which each chord keeps some notes of the one before check that every tie is there once, beside its notes, and that the tied notes and no others are without their accidental. The maintainer has not reviewed the proof yet.

A set of [tests of accidentals](../tests/geometry/accidentals.tex) covers, in both fonts, accidentals beside ledger lines in chant and measured music and on a shared staff, octaves in one column, ties of single notes across a clef change, divisions inside a measure and the signs printed again after them, accidentals of two voices side by side, and the measures of an organ under a bar of the voice that its staves do not have. The random chords include such ties, compare the columns with every possible arrangement, and are followed by random pairs of voices on one staff, whose accidentals are compared with the ledger lines and with each other.

### 8.4 A voice with an organ

The [organ proof sheet](../examples/corpus/organ.tex) prints [pieces 10 and 26](../examples/corpus/README.md#a-voice-with-an-organ). The tests compile it and a set of [organ tests](../tests/geometry/organ.tex) with Bravura and Leland. In the PDF they compare each staff with a list written by hand: heads and accidentals, what stands together, and the ends of every stroke of every bar. They check the brace, the first line, the distances between staves, the lyrics, and that no two objects of the three staves overlap. The maintainer has not reviewed the proof yet.

The [proof sheet of free chant with an organ](../examples/corpus/organ-chant.tex) prints [piece 28](../examples/corpus/README.md#free-chant-with-an-organ). The tests compare it and a set of [tests of free chant](../tests/geometry/organ_chant.tex) with such lists too, in both fonts, with the colour of each head and no stems, and the second set at three staff sizes. The [tests of its room](../tests/geometry/organ_chant_room.tex) measure the white of a tied note, between two chord symbols, before a *custos*, beside a long bar and under an organ staff, and the heads under each sign of a reciting note. Random chants check that every organ note is under its chant note and that nothing on an organ staff is too near. In half of them the organ needs no room, and every note and bar of the chant has to be where it is without the organ. The maintainer has not reviewed the proof yet.

### 8.5 Chord symbols

The [proof sheet of chord symbols](../examples/corpus/symbols.tex) prints [piece 27](../examples/corpus/README.md#chord-symbols) in two spellings. The tests compile it and a set of [symbol tests](../tests/geometry/symbols.tex) with Bravura and Leland: chant, one voice, two, three and four staves. In the PDF they compare the letters and accidentals of each symbol and the note under it with a list written by hand, and measure the height of each row, the white between symbols and the colour of the accidentals. Random music checks that no symbol touches another one or the music.

### 8.6 Links, bar places and the *tonus peregrinus*

Three sets of tests measure the PDF in both fonts. The [tests of links](../tests/geometry/links.tex) engrave each score without and with links, which must have the same places, and compare the area of each link with its letters; they also run with a tagged document. The [tests of bar places](../tests/geometry/bar_places.tex) cover bars after a recited text that goes on over an ordinary note, the signs before the last bar of a line, and the line after a divided repeat. The [tests of the *tonus peregrinus*](../tests/geometry/peregrinus.tex) check its two reciting notes, its parts, spaces and line breaks at three widths. Its melody was written from memory and not compared with an edition.

### 8.7 The white beside bars

The [tests of this white](../tests/geometry/bar_room.tex) measure in the PDF, in both fonts, the nearest ink on each side of every bar of measured music: one voice at four widths, four voices on two and on four staves, and a voice with an organ. Each kind of ink stands before and after a bar, with the three options, repeat dots and the signs of a change. Texts under bars, lines that begin with a repeat and seconds of two voices are also there, on tight lines. The maintainer has not reviewed the proof yet.

### 8.8 Line breaks under a tie

The [tests of these breaks](../tests/geometry/tie_breaks.tex) count in the PDF, in both fonts, the heads on each line of scores whose last tied note would be alone without the costs of section 5: one voice, two and four staves, a voice with an organ, chords and a rest after the note. Others have manual breaks, a tie between full measures, no other place for a break, and free chant over tied chords. They measure how far a cut tie goes, and its white before the bar. The maintainer has not reviewed the proof yet.

### 8.9 Two voices on one staff

The [tests of two voices on one staff](../tests/geometry/shared_staff.tex) read each staff in the PDF, in both fonts, and compare it with a list written by hand: the heads and their stems, rests, accidentals, bars, curves, lyrics and chord symbols. There are hymns on one staff, with up to three stanzas or with lyrics for both voices, and a voice with an organ that has two voices in one hand or in both. The last ones have chords in the voices, also in SATB on two staves. [Random scores](../tests/geometry/shared_staff_random.lua) of these formations, with single notes and with chords of up to four notes, are laid out with the metrics of both fonts. Notes that begin together must stand together, the accidentals must give each note its pitch, no bar is printed twice, and nothing overlaps except where the voices cross. A hymn must look like the upper staff of SATB with the same music. The maintainer has not reviewed the proof yet.

## 9. Decisions

### 9.1 Taken

On 2026-12-26, unless the decision has another date.

| | Subject | Decision |
|---|---|---|
| A1 | Organ | In 1.0, after SATB |
| A2 | Own notation | Optional, after the editing tests |
| A3 | Engine and preprocessor | Lua engine; preprocessor in `texlua` that generates LaTeX code |
| A4 | Direct reading of `.gabc` | Kept, by consensus of the three plans |
| A5 | Text under a bar | Strictly centred, until the printed evaluation. The bar stays in the middle of its notes, which move apart if the text needs room. After a reciting note it stands after the recited text, midway to the next syllable |
| A6 | Music fonts | Independent packages |
| A7 | Divisions with organ | Only on the vocal staff, by default |
| A8 | Command names | Short inside the environment, with long synonyms (prefix shortened from `\utqueant` to `\utq` in A69) |
| A9 | Generated files | Extension `.utq.tex` |
| A10 | Preprocessor subcommands | `check` and `convert` |
| A11 | Command structure | Elements linked by identifiers; the environment receives LaTeX commands |
| A12 | Marks near the left edge (2026-12-27) | Room is reserved, so that a mark never starts before the line; it stays centred on its bar |
| A13 | Marks at the right margin (2026-12-27) | They never pass it |
| A14 | Several texts on one bar and stanza (2026-12-27) | At first they were marks and stacked downwards. Since A41 a text of the lyrics is a syllable of its bar, so there is one for each bar and stanza: two signs together are one text |
| A15 | Text of the lyrics under a bar inside a word (2026-12-27) | The hyphen comes before the text. `†` and `*` are no such case: they always end the word before them (A41) |
| A16 | Collisions with `place=auto` (2026-12-27) | The mark moves away from the staff, not sideways |
| A17 | Collisions with a place chosen by the user (2026-12-27) | The mark stays there, with a warning |
| A18 | Staff changed by `\clef` (2026-12-27) | That of the last voice declared, or a staff declared after that voice |
| A19 | Mark wider than the whole line (2026-12-27) | It passes the margins, with a warning |
| A20 | Neumatic groups (2026-12-27) | Moved forward from phase 2b to phase 1 |
| A21 | Spacing of chant (2026-12-27) | The distances from ink to ink apply to every score, with or without groups, and after bars too |
| A22 | Validity of an accidental in chant (2026-12-27) | Only its own note: every note that differs from the signature shows its sign |
| A23 | Names of notes (2026-12-27) | `es` and `as` are accepted besides `ees` and `aes` |
| A24 | Psalm tones (2026-12-27) | As in the [design](proposals/psalmody.md), answers P1 to P7 |
| A25 | Subtitle (2026-12-27) | "Modern music notation for LuaLaTeX, at home with chant" |
| A26 | Model edition (2026-12-27) | [*Nova Organi Harmonia*](references/nova-organi-harmonia.md), for spacing and signs |
| A27 | Place of the lyrics (2026-12-27) | Below the singer's staff, unlike the model edition |
| A28 | Sign of a neume (2026-12-27) | A slur over each group of two or more notes, by default; it can be turned off. The notes stay close together in both cases |
| A29 | Bars of the organ staves (2026-12-27) | They do not repeat the divisions of the vocal staff (A7). A *finalis* gives a double bar and every other division a single one, drawn through both organ staves |
| A30 | Distances (2026-12-27) | About ten pages of the model edition are measured first; the maintainer then approves the values |
| A31 | *Minima* (2026-12-27) | From +1.2 to +2.8 on five lines, as in the model edition |
| A32 | *Quilisma* (2026-12-27) | A zigzag sign, in phase 2a |
| A33 | Values of the distances (2026-12-27) | Those of the model edition: white of 0.7 inside a group, 2.7 between groups, 3.0 between syllables and 3.3 between words. Exception of 2027-01-01: two chord symbols that would be too close move their notes apart, also inside a group (section 2.3). The notes of an organ that need more room do the same |
| A34 | Long melismas of several groups (2026-12-27) | Besides the slur of each group, a phrasing slur covers the whole melisma. Groups above the notes, phrasing slur below, from three groups on; section 5.1 has the other rules |
| A35 | Marks at `staff-top` and `staff-bottom` (2026-12-27) | Beyond the staff, or beyond the mark's own bar if it goes further |
| A36 | Room at the ends of a line (2026-12-27) | 2.0 between the clef or signature and the first note; at least 1.0 between the last note and the end of a line without a bar. Section 5 has the details |
| A37 | Mixed systems (2026-12-27) | On the roadmap after version 1.0: Vatican notation above organ staves in modern notation. The aim is a real integration with GregorioTeX for the square notation. **Replaced on 2027-01-01:** uTqueanT draws the square notation itself, in phase 4d, before version 1.0 |
| A38 | Clef and key changes (2026-12-27) | The signs and places of section 5.2. 2.0 between the last note and a courtesy sign without a bar; the full distance of section 5 before a clef within a line |
| A39 | Changes at small divisions (2026-12-27) | A new clef follows the *virgula*, including at a line break. Leave 1.5 spaces between a *minima* or *minimis* and the new signature |
| A40 | Repeat bars (2026-12-27) | One thick stroke in `repeat-both`. At a line break, a `repeat-start` leaves a single bar at the end of the line before it, unless another visible bar, except a *virgula*, ends that line; the courtesy signs go around the bar that ends the line, small divisions included. 2.0 between the clef or signature and a bar that opens the line. Within a line, a new clef and signature both before a `repeat-start` or `repeat-both`, but around a bar of full height before a `repeat-start`; around a `repeat-end`, the order of A38. At least 0.5 between a note and the dots after it. Section 3.3 has the details |
| A41 | Liturgical signs (2026-12-27) | `†`, `*` and similar signs preferably come from `greextra`, the font of the Gregorio project. The versicle, response and antiphon signs preferably follow its implementation: a letter of the text font with a stroke of `greextra`. They are written `V/.`, `R/.` and `A/.`, with the full stop, which is printed; `℣` and `℟` remain valid. `†` and `*` are elements of the lyrics, so they are always below the staff, on the baseline of their stanza, and never above it. Each is attached to its bar as a syllable is to its note, and not the bar to the sign: `\syl{†}{minima}` or `\utqueantsyllable[bar=b1, stanza=2]{*}`. This replaces an earlier version of the decision, in which they were marks that went below by default and above on request. They never stand inside a word, because they mark the end of the one before. They stand only under bars: in the syllable of a note they are an error. They are at least 0.9 spaces from the syllables; the notes move apart for them, and the bar stays in the middle of its notes. Directly after a reciting note, with or without a sign, the bar stands after the end of the recited text instead, midway to the next syllable, and at least 1.0 staff spaces from both. Without lyrics they go where the first line would be. Marks above the staff share one safe height, with the *minima* as its reference, so that they are all level; if something is in the way of one, all those of the line rise together. Next to other text `†`, `*` and `✠` come from `greextra` too, with the size of the text. A sign before a syllable stays before the note, also before a reciting note; `[℣]` centres the sign itself. The signs have the colour of the text. The names are `sign-font` and `\utqueantsign` (prefixed `\utq` since A69); copied text and bookmarks have `A/`. Section 3.4 has the details |
| A42 | Alternative text (2026-12-27) | Every score has an automatic one by default, with the lyrics but without `†` and `*`. `alt-prefix` changes its first words, which do not follow the language of the document. Without lyrics it is only `Musical score`, without a warning. The signs are read as they are copied, with `A/.` for the antiphon sign; other texts under bars are read at their place, after the word if it crosses the bar; `\utqueantsign` (now `\utqsign`, A69) in `alt` gives its sign. Section 2.5 has the details |
| A43 | Lines with only bars (2026-12-27) | No line has only bars, if the score has notes. If the bars that begin a score do not fit on one line with the first note, the score stops with the usual error about the width |
| A44 | Four-line staves (2026-12-27) | Out of the criterion of phase 1. uTqueanT engraves modern notation, on five lines; the square notation on four lines comes in phase 4d (2027-01-01; before, in phase 6, set by GregorioTeX). The computation of the bars for four lines stays, with its tests |
| A45 | Clef and octave of a GABC source (2026-12-28) | A treble clef; the C clef gives `c''` and the F clef `f'`, without transposition |
| A46 | Neumatic groups of a GABC source (2026-12-28) | `/`, `//` and a space divide a neume; `!`, `/!` and `/0` do not |
| A47 | Accidentals of a GABC source (2026-12-28) | Valid until the end of the word, the next bar or a natural, whichever comes first; each altered note shows its sign (A22). A clef with a flat gives a key signature of one flat |
| A48 | Repeated notes of a GABC source (2026-12-28) | `gss`, `gsss`, `gvv` and the like give separate notes in one group, with its slur |
| A49 | Signs of a GABC source that are not engraved yet (2026-12-28) | An ordinary note, and a warning with line and column |
| A50 | Errors in a GABC source (2026-12-28) | `convert` shows them all, writes nothing and keeps the last valid output. Warnings never stop it |
| A51 | Versicle signs after a line break in a GABC source (2026-12-28) | A `℣.`, `℟.` or `A/.` alone, without notes, after a line break and before the next note goes to the start of the text of that note, on the new line. `†`, `*` and other texts stay on the line before, with a warning |
| A52 | Line break at an invisible bar with a text (2026-12-28) | It costs the same as between two words, also in handwritten scores. Without a text the cost does not change |
| A53 | Letters after a bar in a GABC source (2026-12-28) | A bar separates: letters without notes directly after a parenthesis with a bar, and with no later note in the word, are a text without notes and do not join the syllable before the bar |
| A54 | Drawing of the *quilisma* (2026-12-28) | A zigzag drawn by uTqueanT in the place of the note head, the same with every music font. Four strokes: down, up, down and up, so the last one goes up. Section 2.3 has its measures |
| A55 | Generated files and command line (2026-12-29) | All the rules of section 2.1 are confirmed |
| A56 | Short form of the *quilisma* (2026-12-29) | In `\syl`, the letter `w` after the note, as in GABC: `\syl{a}{g' a'w b'}` |
| A57 | *Ps.* without notes in GABC (2026-12-30) | Standalone `Ps.` without notes (exact letters `Ps.` with any GABC text styles and no other text) always moves to the start of the next note's syllable whenever a note follows, in bar syllables or empty parentheses, before or after a line break, and under both `breaks=respect` and `breaks=auto` (section 6.1). Without a following note, or with other text such as `Ps. 79.`, it stays under the bar |
| A58 | Commands and notes (2026-12-29) | The rules of sections 2.2 and 2.3 are confirmed, except two: the measures of the *quilisma*, until they are seen on paper, and accidentals in measured music, until it is engraved |
| A59 | Settings, alternative text, bars and signs (2026-12-29) | The rules of sections 2.4, 2.5 and 3 are confirmed, those of repeat bars after a proof of the cases that no image had shown |
| A60 | Lyrics, spacing, slurs and changes (2026-12-29) | The rules of sections 4 and 5 are confirmed, except three points: the minimum distances and the costs of line breaks, and the minimum around a bar, until they are calibrated (check V5); and slurs with organ accompaniment, until it is engraved |
| A61 | GABC, phase 6 and verification (2026-12-29, confirmed 2026-12-30) | The rules of sections 6, 7 and 8 are confirmed. The limit for other texts without notes after a line break (section 6.1) stays: only A51 signs and standalone `Ps.` (A57) move to the next note. Also confirmed on 2026-12-30 for GABC: `custos` stays optional and `false` by default; `r1` gives `function=accent` and range `[ocba:...]` gives `accent-group=` unconditionally; `hollow-notes=ignore\|additional` (default `ignore`) controls hollow puncta `r`; and in sung note syllables `~`, `<sp>ut</sp>`, `<sp>ot</sp>` and `<sp>dt</sp>` give GregorioTeX-matching elision ties (`~`, `\utqundertie{}`, `\utqovertie{}` and `\utqdoubletie{}`) |
| A62 | Names for the parts of a psalm tone (2026-12-29) | The keys `part` and `function`, and the command `\psalmpart` (the values of `part=` were changed to Latin in A69) |
| A63 | Space between the parts of a psalm tone (2026-12-29) | Preferred: 5.0 between the notes and 4.0 between the texts; both stretch with the line. The minimums and the costs of line breaks wait for check V5 |
| A64 | Long recitations and the sign of the reciting note (2026-12-29) | The text breaks between words and the note is repeated. In vocal scores the sign is the round double whole note by default, the square one, or a square one as wide as the text (hollow or filled in black), without a maximum, whose ledger lines are as long as the figure needs. There is no whole note, which changes P4 of the [design](proposals/psalmody.md). The names `recite-note`, `double-whole`, `breve`, `breve-wide` and `breve-wide-filled` were confirmed in A65. The sign for organ scores is open |
| A65 | Parts of a psalm tone and reciting notes (2026-12-29) | The rules of parts 1 and 2 of phase 2b in sections 2.3, 3.1, 4.1 and 5 are confirmed, including the names in A64, the body height of 0.7, the stroke thickness of 0.18 for `breve-wide` and the minimum white of 1.0 before the next ink (the vertical proportions of `breve-wide` and `breve-wide-filled` were updated in A66). The minimum distances between parts and the costs of line breaks, including breaks inside a recited text, still await check V5 |
| A66 | Proportions of `breve-wide` and `breve-wide-filled` (2026-12-29) | Body height 0.56 staff spaces (−0.28 to +0.28), horizontal stroke thickness 0.12 for `breve-wide`, and vertical end bars with the full height of `breve` and width 0.13 (after `musixlit`, `musixdoc.pdf` p. 135; `build/review/b2/recite-musixlit-1.png` and `recite-musixlit-2.png`) |
| A67 | Epenthesis, accent signs/braces and part names (2026-12-29) | The names (`additional-notes`, `additional-size`, `accent-signs`, `accent-group`, `part-names`), measures (`0.75` scale, `0.08` parenthesis gap, `0.6` accent and part-name gaps, `0.18` brace-to-accent gap, `\footnotesize\itshape` part names) and rules of part 3 of phase 2b in sections 2.3, 2.4 and 5 are confirmed (`build/review/b3/psalm-signs-1.png` and `psalm-signs-2.png`; part-name labels changed to Latin in A69) |
| A68 | Reusable psalm tones and pointed verses (2026-12-29) | The commands (`\utqueantdefinetone`, `\utqueanttone`, `utqueantverses`, `\utqueantverse`/`\psalmverse`, `\utqueantaccent`/`\acc`, `\utqueantprep`/`\prep`, `\utqueantflex`/`\flex`, `\utqueantmediant`/`\mediant`), options (`tone`, `tone-options`, `start`, `numbers`, `accent-style`, `preparatory-style`, `verse-font`, `verse-skip`, `verse-indent`), defaults and rules of part 4 of phase 2b in sections 2.2, 2.4 and 4.2 are confirmed (`build/review/b4/psalm-formula-1.png` and `psalm-formula-2.png`; macro, environment and key names revised in A69) |
| A69 | `\utq` prefix and Latin psalmody names (2026-12-29) | All public LaTeX macros use the `\utq` prefix instead of `\utqueant` (with no legacy aliases): `\utqsetup`, `\utqscore`, `\utqsource`, `\utqstaff`, `\utqvoice`, `\utqnote`, `\utqsyllable`, `\utqbar`, `\utqmark`, `\utqnewbar`, `\utqsign`, `\utqclef`, `\utqkey`, `\utqbreak`, `\utqpsalmpart`, `\utqsyl`, `\utqscorebar`, `\utqverse`, `\utqaccent`, `\utqprep`. The package (`utqueant`), score environment (`utqueant`), Lua modules (`lua/utqueant/`) and CLI (`utqueant`) keep their names; the verses environment is `utqverses`. Psalmody commands, keys, `part=` values and `part-names` labels use Latin liturgical terms (with no legacy aliases): `\utqdefinetonus`, `\utqtonus`, `\utqflexa`/`\flexa`, `\utqmediatio`/`\mediatio`; `tonus`, `tonus-options`; `part=` values `intonatio`, `tenor`, `flexa`, `mediatio`, `terminatio` with labels `Intonatio`, `Tenor`, `Flexa`, `Mediatio`, `Terminatio` |
| A70 | Project name spelling (2026-12-29) | The project name is spelled `uTqueanT` (replacing `UtQueant`) across documentation, comments, messages and generated file headers. No stylized `\uTqueanT` macro is defined for now. The package (`utqueant`), Lua modules (`lua/utqueant/`), CLI (`utqueant`), score environment (`utqueant`), `\utq...` macros and file extensions (`.utq.tex`, `.utqgeom.json`) keep their names |
| A71 | Lyric elision ties matching GregorioTeX (2026-12-30) | The GregorioTeX-matching undertie, overtie and doubletie drawing (`$\smile$`/`$\frown$` scaled to `0.7em`, shifted by `±1ex`, `-0.25em` side kerns and `-0.7em` inter-arc kern), commands `\utqundertie`, `\utqovertie`, `\utqdoubletie`, setting `lyric-tie=undertie\|overtie\|doubletie` (default `undertie`) for `~` in ordinary sung syllables, vowel centring on the first tie midpoint, `/ActualText` (`‿`, `⁀`, `⁀‿`) and automatic alternative text rules are confirmed (`build/review/b5/undertie-overtie-comparison.png` and `custos-elision-extender-1.png`) |
| A72 | *Custos* and melisma extenders (2026-12-30) | The names, defaults, shapes and measures of part 5 of phase 2b are confirmed (`build/review/b5/custos-elision-extender-1.png` and `custos-elision-extender-2.png`): `custos` (`false` by default), vector *custos* shape (`0.80` height, `0.78`/`0.92` width, tail flipping downward from `y >= 1.5`), `custos_gap` (`1.0`), `melisma-extender` (`true` by default), extender measures (`0.07` thickness, `0.15` pad, `0.4` minimum length), and alternative text ignoring both |
| A73 | ABC notation input (2026-12-30) | Support for ABC notation (`.abc`) for modern music is added to the roadmap as **phase 4c** (after phase 4b Organ and before phase 5 Version 1.0), offering both the command-line preprocessor (`utqueant check` / `utqueant convert` generating `.utq.tex`) and direct inclusion via `\utqscore{file.abc}` without shell escape (mirroring the GABC workflow), covering single-voice measured melodies, lyrics, chords, and multi-voice SATB/organ |
| A74 | Staves of the organ (2026-12-31) | Declared with `group=organ` in `\utqstaff`. The group brings the brace and the bars of A29 by default; the first line of a system joins all three staves (section 2.3) |
| A75 | White beside the bars of measured music (2027-01-01) | At least 1.25 on both sides, from ink to ink. Preferred: `max(2.0, 0.75 * duration_gap)` before the bar and 2.0 after it. An accidental after a bar keeps the same minimum as a note. Options `bar-note-separation`, `bar-distance-before` and `bar-distance-after`. Free chant does not change (section 5) |
| S1 | Notes | `{g'4}`: the number is the duration |
| S2 | Syllables | `\utqsyl` is the shorthand, `\utqsyllable` the linked element (prefix updated in A69) |
| S3 | Bar type | Mandatory argument: `{minima}` |
| S4 | Staff, voice and rhythm | `\utqstaff`, `\utqvoice`, `voice=`, `mode=` (prefix updated in A69) |
| S5 | Reciting note | `role=recite` |
| S6 | File names | `.utqgeom.json`; modules in `lua/utqueant/` |
| E1 | Language | English for every string in the project |
| E2 | Environments | Nix flake and devcontainer |

### 9.2 Planned evaluations

**Editing tests (A2)**, by phase 2c. On ten pieces, reviewers correct a pitch, insert a bar with a mark and add a stanza, using each candidate form in alternating order. Our own notation is adopted only if it lowers the median time without raising the number of errors. In a tie, LaTeX commands and GABC remain. See the [editing-test protocol and kit](evaluations/a2-editing-tests.md).

**Printed evaluation (A5)**, in phase 2b. The same phrase in 12 proofs: two bar styles, `strict` and `flexible`, three widths. `strict` stays until a new decision is recorded.

### 9.3 Editorial checks

| | Rule in use | How to validate it |
|---|---|---|
| V1 | *Minor* from −1.5 to +1.5 and *minimis* above the staff, with `compact` as an option. The *minima* is decided (A31) | Compare both styles with modern editions |
| V2 | Vowel inside a ligature: the font's division or an estimate | Compare `fi` with and without the ligature, blind |
| V3 | Dominican bars keep the line number from four to five lines | Opinion of chant editors |
| V4 | Neumes shown by slurs and proximity, with proximity only as an option (A28) | Compare both transcriptions side by side |
| V5 | Minimum distances, distances around bars, repeat bars included, distances between the parts of a psalm tone, and costs of a line break, also inside a recited text (section 5). The preferred distances are decided (A33, A63) | Measure tight lines and bars in the model edition; compare printed proofs in narrow columns |

## 10. Outside 1.0

Tablature, percussion, chord diagrams, part extraction, MIDI, MusicXML and MEI, cross-staff notes, nested tuplets, and adiastematic neumes.

## 11. What works today

> For a user-facing summary of current limits and workarounds, see [LIMITS.md](LIMITS.md).

**Engraved:** measured SATB on two staves with two voices per staff or four staves with one voice per staff (section 2.3), two measured voices on one staff, a voice with an organ on two staves of its own, measured with one or two voices on each or in free chant (section 2.3), and one voice on one staff, in both free-rhythm chant (`mode=free`) and measured notation (`mode=measured`, phase 3): clef, key signature and time signature (`\utqmeter`/`\meter`/`meter=`) and their mid-score and courtesy changes, pickup measures (`\utqpartial`/`\partial`), automatic measure barlines, measured noteheads (`1`–`64`), rests (`1`–`64`), augmentation dots, stems, flags, automatic and manual beaming (`auto-beam=`, `beam=`, secondary beams, fractional beamlets, slope and wedge-avoidance scoring), a brace or bracket and a line at the beginning of systems of several staves, lyrics repeated under other voices, ties (`~`, `tie=`, across barlines and line breaks with accidental carry-over), measured slurs (`\utqslur`/`\slur`, `(`/`)`, and automatic vocal melisma slurs clearing beams and ties), tuplets (`\utqtuplet`/`\tuplet`), chords in any measured voice and on the staves of an organ under free chant (not on reciting notes, nor as additional notes in parentheses), with ties of all or of some of their notes, chord symbols written by the author above any of these formations and chant (`\utqchord`/`\chord`), measure-scoped accidentals, logarithmic duration spacing with optical stem correction, neumatic groups with their slurs and phrasing slurs (in `mode=free`), the *quilisma*, all chant divisions, `single`, `double` and `final` bars, repeat bars, marks on bars, texts of the lyrics under bars, liturgical signs from the Gregorio fonts, several stanzas, vowel centring, elision ties (`~` with `lyric-tie=`, `\utqundertie`, `\utqovertie`, `\utqdoubletie`), hyphens, melisma extenders, optional *custos*, reciting notes with their four signs and with texts over several lines, the space between the parts of a psalm tone, additional notes in parentheses (normal or small), accent signs and curly braces over accented groups, optional names of the parts of a psalm tone, reusable psalm tones (`\utqdefinetonus`, `\utqtonus`) and pointed psalm verses (`utqverses`), justification, global line breaking and line breaks chosen by the user. Every score has an alternative text for screen readers (section 2.5).

**GABC files:** converted with `utqueant check` and `utqueant convert` (section 2.1), or included directly with `\utqscore` (section 6). The result has the elements of section 6.1.

**Read and checked, but not engraved:** other multi-staff formations, more than two voices on a staff, two voices on a staff in `mode=free`, chords in `mode=free` without an organ, and rests in the chant of `mode=free`. Measured voices now share a timeline (section 2.3). Trying to engrave them is an error.

**Not there yet:**

- chord symbols generated from the harmony (phase 4b);
- the structure inside a score, such as its lyrics, in a tagged document (after 1.0);
- *segno*, *coda* and the other signs of return, volta brackets, fermatas on notes and tempo marks (release 0.3.0);
- `bar-text-offset=flexible` (phase 2b);
- in free rhythm, slurs between syllables, liquescence and special note shapes other than the *quilisma*;
- in psalm tones, automatic syllable placement (level 3 of the [design](proposals/psalmody.md), planned after version 1.0);
- the font's own division of ligatures: only the estimate is implemented;
- `span` has no effect in a single-staff score. `affinity` matters only for a `repeat-both` at a line break, and `ink-center` only for repeat bars.
