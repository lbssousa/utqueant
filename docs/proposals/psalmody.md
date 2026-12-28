# Psalmody

> **Status:** design approved by the maintainer on 2026-12-27, for phase 2b. Nothing here is implemented yet. The answers in section 6 are decided (A24 in the [specification](../SPECIFICATION.md)); the names of commands and keys are still provisional.

## 1. Goal

A psalm verse should show its structure at a glance: where the intonation ends, where the text is recited, and where each cadence begins. Today the engine knows only the reciting note (`role=recite`), so nothing says which notes form the flex, the mediant or the final cadence.

## 2. Parts of a psalm tone

| Part | Value | Function |
|---|---|---|
| Intonation | `intonation` | Leads to the reciting tone. Usually only in the first verse; in the Gospel canticles, in every verse |
| Reciting tone | `tenor` | Carries most of the text |
| Flex | `flex` | A small fall within a long first half, marked `†` |
| Mediant cadence | `mediant` | Ends the first half, marked `*` |
| Final cadence | `final` | Ends the verse. A tone may have several, chosen to suit the antiphon |

Common order: intonation, tenor, [flex, tenor], mediant, tenor, final. The order is not enforced. The *tonus peregrinus*, for example, has a different reciting tone in each half, so each tenor has its own pitch.

A cadence is built on one or two **accents**, and may have **preparatory** notes before the first. When the text has an extra unaccented syllable, an **additional** note is sung.

## 3. Musical content

Two optional keys on notes. They are independent of `role=recite`, which is already decided (S5) and still means "a note that carries a passage of text".

| Key | Values |
|---|---|
| `part` | `intonation`, `tenor`, `flex`, `mediant`, `final` |
| `function` | `preparatory`, `accent`, `additional` |

```latex
\utqueantnote[id=n1, part=intonation]{f'}
\utqueantnote[id=n2, part=tenor, role=recite]{a'}
\utqueantnote[id=n3, part=mediant, function=accent]{bes'}
```

Short form, in which `\psalmpart` applies to the notes that follow, in the current voice:

```latex
\begin{utqueant}
  \key{-1}
  \psalmpart{intonation} \syl{Di-}{f'} \syl{xit}{g'}
  \psalmpart{tenor}      \syl[role=recite]{Dóminus}{a'}
  \psalmpart{mediant}    \syl[function=accent]{Dó-}{bes'} \syl[function=additional]{mi-}{a'} \syl{no}{a'}
                         \syl[function=accent]{me-}{g'} \syl{o:}{a'}
  \syl{*}{minor}
\end{utqueant}
```

The melody is only an illustration, of a cadence with two accents. `mi-` is the extra syllable of the first one. Notes without `part` behave as they do now.

## 4. Engraving

1. Notes of the same part stay together, and the space between parts is wider than the space between words. If a part begins inside a word, the space is only that between syllables, so that the word stays readable (P6).
2. The reciting note keeps the shape of a double whole note. Its text starts at the left edge of the note.
3. The text of a tenor may be longer than a line. It can then break between words, and the reciting note is repeated on the next line.
4. Lines break preferably after the mediant, then after the flex, and never between the notes of a cadence unless nothing else fits.
5. An `additional` note is drawn in parentheses in a formula, and as a normal note when every stanza sings a syllable on it. If only some stanzas do, it is in parentheses (P7).
6. Optional signs: names of the parts above the staff, and an accent sign over `accent` notes. Both are off by default.
7. `†` and `*` are syllables linked to bars (A41), not marks. The engine does not add them, but warns if a `flex` or a `mediant` is not followed by a bar.

## 5. Several verses

| Level | What the user writes | What is engraved |
|---|---|---|
| **1. Verse** | Every syllable with its note | The complete verse. Further verses are stanzas |
| **2. Formula** | The tone once, then verses with accents marked | The formula, followed by the other verses as text, with accents in bold and preparatory syllables in italics |
| **3. Automatic** | The tone and plain text | The program places the syllables by itself |

Level 1 needs only sections 3 and 4. Level 2 needs a command to define a tone and another for the text. Level 3 depends on language rules, and difficult endings would still need an editor.

## 6. Decisions of the maintainer

| | Question | Decision |
|---|---|---|
| P1 | How are parts told apart by default? | By space and by the shape of the reciting note, with names optional |
| P2 | Is there a sign between parts, such as a thin bar? | No, only space: a line could be mistaken for a *divisio* |
| P3 | Which levels enter version 1.0? | Levels 1 and 2; level 3 later |
| P4 | Is the reciting note a double whole note or a whole note? | Double whole note, as now, with a setting for the other |
| P5 | Is an additional note in parentheses, or hollow as in many chant books? | Parentheses, because a hollow head suggests a duration in modern notation |
| P6 | How is a part that begins inside a word told apart? | Not by space; the shape of the reciting note and the optional names show it |
| P7 | With several stanzas on the same notes, how is an additional note shown that only some of them sing? | In parentheses, and the other stanzas leave its place empty |

## 7. Checks

- Space inside a part, between parts and between words, measured in the PDF at three widths.
- A tenor whose text takes more than one line, with two stanzas of different lengths.
- A part that begins inside a word, as in `Dómi-nus`, and an additional note sung by one stanza of two.
- No break inside a cadence when another break is possible.
- A verse with and without flex, a tone with one accent and with two, an additional syllable, and the *tonus peregrinus*.
- A visual comparison with printed editions, chosen by the maintainer.

## Sources

The structure follows common descriptions of the psalm tones, such as [Reciting tone](https://en.wikipedia.org/wiki/Reciting_tone) and [Psalm tones](https://archive.osb.org/gen/topics/psalmtones.html). They were consulted through search summaries, and the details of cadences and additional notes still have to be checked against the rules in the *Liber Usualis* or the *Antiphonale Monasticum*.
