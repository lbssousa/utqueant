# Psalmody

> **Status:** design approved by the maintainer on 2026-12-27, for phase 2b. The answers in section 6 are decided (A24 in the [specification](../SPECIFICATION.md)), and so are the names `part`, `function` and `\psalmpart` (A62), revised with Latin psalmody names and the `\utq` prefix in A69.
>
> **Implemented:** section 3, section 4 (all items), section 4.1 (including GABC integration for `r1`, `[ocba:...]`, and `r` with `hollow-notes=ignore|additional`), and section 5 level 2 (reusable tones and pointed verses), with the details in sections 2.1, 2.2, 2.3, 2.4, 4.1, 4.2, 5 and 6.1 of the specification. The preferred distances (A63), the names and measures of section 4.1 (A67), the commands and defaults of section 4.2 (A68), the Latin naming revision (A69), and the GABC psalmody rules (section 6.1) are decided; the minimums and the costs of line breaks await check V5. **Not yet:** the sign of the reciting note in organ scores, and level 3 of section 5 (after version 1.0).

## 1. Goal

A psalm verse should show its structure at a glance: where the intonation ends, where the text is recited, and where each cadence begins. Today the engine knows only the reciting note (`role=recite`), so nothing says which notes form the flex, the mediant or the final cadence.

## 2. Parts of a psalm tone

| Part | Value | Function |
|---|---|---|
| Intonation | `intonatio` | Leads to the reciting tone. Usually only in the first verse; in the Gospel canticles, in every verse |
| Reciting tone | `tenor` | Carries most of the text |
| Flex | `flexa` | A small fall within a long first half, marked `†` |
| Mediant cadence | `mediatio` | Ends the first half, marked `*` |
| Final cadence | `terminatio` | Ends the verse. A tone may have several, chosen to suit the antiphon |

Common order: intonation, tenor, [flex, tenor], mediant, tenor, final. The order is not enforced. The *tonus peregrinus*, for example, has a different reciting tone in each half, so each tenor has its own pitch.

A cadence is built on one or two **accents**, and may have **preparatory** notes before the first. When the text has an extra unaccented syllable, an **additional** note is sung.

## 3. Musical content

Two optional keys on notes. They are independent of `role=recite`, which is already decided (S5) and still means "a note that carries a passage of text".

| Key | Values |
|---|---|
| `part` | `intonatio`, `tenor`, `flexa`, `mediatio`, `terminatio` |
| `function` | `preparatory`, `accent`, `additional` |

```latex
\utqnote[id=n1, part=intonatio]{f'}
\utqnote[id=n2, part=tenor, role=recite]{a'}
\utqnote[id=n3, part=mediatio, function=accent]{bes'}
```

Short form, in which `\psalmpart` applies to the notes that follow, in the current voice:

```latex
\begin{utqueant}
  \key{-1}
  \psalmpart{intonatio} \syl{Di-}{f'} \syl{xit}{g'}
  \psalmpart{tenor}     \syl[role=recite]{Dóminus}{a'}
  \psalmpart{mediatio}  \syl[function=accent]{Dó-}{bes'} \syl[function=additional]{mi-}{a'} \syl{no}{a'}
                        \syl[function=accent]{me-}{g'} \syl{o:}{a'}
  \syl{*}{minor}
\end{utqueant}
```

The melody is only an illustration, of a cadence with two accents. `mi-` is the extra syllable of the first one. Notes without `part` behave as they do now.

## 4. Engraving

1. Notes of the same part stay together, and the space between parts is wider than the space between words. If a part begins inside a word, the space is only that between syllables, so that the word stays readable (P6).
2. The reciting note is a round double whole note by default. In vocal scores the setting `recite-note` can make it a square one, of the usual width or as wide as the text, hollow or filled in black (A64). Its text starts at the left edge of the note.
3. The text of a tenor may be longer than a line. It can then break between words, and the reciting note is repeated on the next line, as many times as needed. With several stanzas, each one breaks between its own words.
4. Lines break preferably after the mediant, then after the flex, and never between the notes of a cadence unless nothing else fits.
5. An `additional` note is drawn in parentheses in a formula, and as a normal note when every stanza sings a syllable on it. If only some stanzas do, it is in parentheses (P7).
6. Optional signs: names of the parts above the staff, and an accent sign over `accent` notes. Both are off by default.
7. `†` and `*` are syllables linked to bars (A41), not marks. The engine does not add them, but warns if a `flexa` or a `mediatio` is not followed by a bar.

### 4.1 Accented notes and epenthesis

Asked for by the maintainer on 2026-12-29, for part 3 of phase 2b. It extends items 5 and 6 above. Implemented in part 3 of phase 2b and confirmed (A67). The sketch is `build/review/recite/accents-1.png`.

An **epenthesis** is the extra syllable of a cadence, sung on what this document calls an additional note.

| Sign | Drawing | Like, in GABC | Written |
|---|---|---|---|
| Accented note | An acute accent above the staff, over the note | `r1` | `function=accent`, with `accent-signs=true` |
| Accented group | A curly brace above the staff, from the first note to the last, with an acute accent over its middle | `[ocba:1{]` to `[ocba:0}]` | The same `accent-group=` on neighbouring notes, as with `neume=` |
| Epenthesis | An ordinary black note in parentheses | `r` (*punctum cavum*) | `function=additional` |
| Small epenthesis | The same, note and parentheses, at about 0.75 of the size | | `additional-size=small`; `normal` is the default |

```latex
\psalmpart{mediatio}
\utqnote[id=n1, function=accent, accent-group=x]{bes'}
\utqnote[id=n2, function=additional, accent-group=x]{a'}
\utqnote[id=n3]{a'}
```

- The note of an epenthesis is not hollow, as in GABC, but in parentheses (P5).
- The accents and the braces of a line share one height above the staff and move up together, like the marks on bars. They clear notes, slurs and marks.
- The brace includes the parentheses of an epenthesis at its ends. It takes the place of the accent signs of its notes.
- The parentheses are ink of the note, for every distance.
- A group stays inside one part, and no line breaks inside it unless nothing else fits, as in any cadence.
- **Decided on 2026-12-29:** a note that every stanza sings has an ordinary head by default, as in item 5 and P7. A setting shows it in parentheses all the same, for example to print the formula of a tone. Provisional name: `additional-notes=auto` (the default) or `parentheses`.
- **Decided on 2026-12-29 and implemented in part 6:** in GABC, `r1` gives `function=accent` and range `[ocba:...]` gives an `accent-group=` without any option. `r` (*punctum cavum*) also has other uses there, so it gives `function=additional` only with `hollow-notes=additional` (`--hollow-notes additional` on the command line; `ignore` is the default, section 6.1).

## 5. Several verses

| Level | What the user writes | What is engraved |
|---|---|---|
| **1. Verse** | Every syllable with its note | The complete verse. Further verses are stanzas |
| **2. Formula** | The tone once, then verses with accents marked | The formula, followed by the other verses as text, with accents in bold and preparatory syllables in italics |
| **3. Automatic** | The tone and plain text | The program places the syllables by itself |

Level 1 needs only sections 3 and 4. Level 2 is implemented (A68, A69) with `\utqdefinetonus`, `\utqtonus` and the `utqverses` environment (section 4.2 of the specification). Level 3 depends on language rules, and difficult endings would still need an editor.

## 6. Decisions of the maintainer

| | Question | Decision |
|---|---|---|
| P1 | How are parts told apart by default? | By space and by the shape of the reciting note, with names optional |
| P2 | Is there a sign between parts, such as a thin bar? | No, only space: a line could be mistaken for a *divisio* |
| P3 | Which levels enter version 1.0? | Levels 1 and 2; level 3 later |
| P4 | Is the reciting note a double whole note or a whole note? | Double whole note, as now. Changed on 2026-12-29 (A64): there is no whole note. A setting chooses between the round double whole note, the square one and a square one as wide as the text (hollow or filled in black), for vocal scores. Organ scores are still open |
| P5 | Is an additional note in parentheses, or hollow as in many chant books? | Parentheses, because a hollow head suggests a duration in modern notation |
| P6 | How is a part that begins inside a word told apart? | Not by space; the shape of the reciting note and the optional names show it |
| P7 | With several stanzas on the same notes, how is an additional note shown that only some of them sing? | In parentheses, and the other stanzas leave its place empty |

## 7. Checks

- Space inside a part, between parts and between words, measured in the PDF at three widths.
- A tenor whose text takes more than one line, with two stanzas of different lengths.
- A part that begins inside a word, as in `Dómi-nus`, and an additional note sung by one stanza of two.
- No break inside a cadence when another break is possible.
- A verse with and without flex, a tone with one accent and with two, an additional syllable, and the *tonus peregrinus*. The last one has a [test of its own](../../tests/geometry/peregrinus.tex), whose melody was written from memory and not compared with an edition.
- A visual comparison with printed editions, chosen by the maintainer.

## Sources

The structure follows common descriptions of the psalm tones, such as [Reciting tone](https://en.wikipedia.org/wiki/Reciting_tone) and [Psalm tones](https://archive.osb.org/gen/topics/psalmtones.html). They were consulted through search summaries, and the details of cadences and additional notes still have to be checked against the rules in the *Liber Usualis* or the *Antiphonale Monasticum*.
