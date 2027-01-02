# Test corpus

Thirty test pieces. A selection also appears in the [editing tests for decision A2](../../docs/evaluations/a2-editing-tests.md).

- **Melodies are not editorial sources.** Piece 01 was written from memory and has not been compared with an edition. The tune of piece 24 was written from memory too, and has to be compared with an edition. The other melodies are test phrases.
- **Texts** are traditional Latin texts in the public domain.
- The text of piece 24 was also written from memory and has to be compared with an edition.
- Piece 02 has two files with the same music, one with linked elements and one with the shorthand. Both must give the same geometry.
- Piece 11 has melismas of several neumatic groups, three of them long enough for a phrasing slur. Its melody was written for the test and is not a transcription.
- Piece 12 has clef and key changes with and without bars, one of them inside a melisma. Its melody was written for the test too.
- Piece 13 has the three forms of repeat bars, one of them at a clef and key change. Its melody was written for the test too.
- Piece 14 has notes with the zigzag of the *quilisma*, in groups with slurs and in a long melisma. Its melody was written for the test too.
- Piece 15 is a complete psalm verse with the parts of a psalm tone. Its melody is only an illustration of these parts: it is no psalm tone and does not come from an edition.
- Piece 16 has a recitation over several lines, with two stanzas of different lengths. Its melody is only an illustration and does not come from an edition.
- Piece 17 has a psalm cadence with two stanzas where epentheses are sung by only one stanza, with accent signs, accented groups and optional part names. Its melody is only an illustration and does not come from an edition.
- Piece 18 defines a psalm tone formula once and follows it with numbered pointed verses (accents in bold, preparatory syllables in italics, flex and mediant signs) and an unnumbered *Gloria Patri*. Its melody is only an illustration and does not come from an edition.
- Piece 19 demonstrates `custos=true` across line breaks (including an accidental on the *custos*), elisions with `~`, and melisma extenders (including across a line break). Its melody is only an illustration and does not come from an edition.
- Piece 09 has the same SATB phrase on [two staves](09-satb.utq.tex) and [four staves](09-satb-four.utq.tex). Both give the same time columns. At 3/8 only the alto changes notes. Piece 10 combines a vocal line with organ chords. With `geometry` enabled, the JSON report includes their `model.timeline` (see [section 2.3](../../docs/SPECIFICATION.md#23-notes)).

## Measured melodies

Run `just typeset examples/corpus/measured.tex` from the repository root to produce `build/measured.pdf`. The [proof sheet](measured.tex) uses Bravura at 18 pt by default. The suite sets it in both Bravura and Leland at 14, 18 and 22 pt. The four new melodies (20–23) are original exercises written for this corpus.

| Piece | What to check |
|---|---|
| [08 · Gloria in excelsis](08-measured-melody.utq.tex) | Explicit bars without a meter, the slur on *ri*, and the isolated eighth note with a flag. |
| [20 · Da nobis pacem](20-pickup.utq.tex) | The one-beat pickup complements the two-beat final measure. The triplet on *no* has a numeral above the beam and a slur below. The tie on *pa* crosses an automatic barline. |
| [21 · Compound beats](21-compound-beats.utq.tex) | Two dotted beats per measure, secondary and fractional beams, a tie, rests and repeat bars. |
| [22 · Dividing the beat](22-dividing-the-beat.utq.tex) | A manually beamed pair, beamed triplet and quintuplet, a bracketed quarter-note triplet and a triplet with a rest. |
| [23 · Changing register](23-changing-register.utq.tex) | The bass clef gives way to treble, common time to 3/4. Check the courtesy signs and the repeated sharp on the tied C at the start of the second line. |

In every measured piece of this corpus, check that no bar can be read as the stem of a note beside it. The white there is at least 1.25 staff spaces, and 2.0 or more at the natural distances. Proofs made before 2027-01-01 have less, so their spacing differs.

## A hymn on two and four staves

Piece 24 is a complete hymn for four voices, with two stanzas. Run `just typeset examples/corpus/hymn.tex` from the repository root to produce `build/hymn.pdf`. The [proof sheet](hymn.tex) has one page for each arrangement, in Bravura at 18 pt by default.

| File | What it has |
|---|---|
| [24-hymn-content.tex](24-hymn-content.tex) | All the content, written once: notes, pickup, ties, slurs, line break, final bar and lyrics |
| [24-hymn.utq.tex](24-hymn.utq.tex) | Two staves with two voices each |
| [24-hymn-four.utq.tex](24-hymn-four.utq.tex) | Four staves with one voice each |

- **Sources.** The tune is Old Hundredth (Genevan Psalter, 1551). The text is two stanzas of *Te lucis ante terminum*. Both are in the public domain. They were written from memory and have to be compared with an edition, the division of the syllables and the punctuation included (a comma after *Creator*, for example). As far as we remember, the words *pro tua clementia sis praesul et custodia* belong to the text revised under Urban VIII (1632), and the older text has *ut solita clementia sis praesul ad custodiam*. We have not confirmed this in an edition either.
- **Harmony.** It was written for this corpus and comes from no edition.
- **Lyrics.** They belong to the soprano. On two staves they stand between the staves. On four, the engine repeats them under every voice (`repeat-lyrics`), with extenders where a voice has more notes than syllables.
- **Line break.** Each system has two of the four verses, so the break falls inside a measure.

What to check:

- The one-beat pickup complements the three-beat final measure.
- The soprano and the alto share a head at *-tor*, *ut* and *-men-*, and the tenor and the bass at *re-*, *Cre-* and *-sto-*.
- The suspension at *ut pro*: the tie of the alto starts at a shared head, crosses the barline and ends beside the soprano, a second higher. The soprano stands on the left (`voice-seconds`), and the two stems nearly align.
- The brace on two staves, the bracket on four and the vertical line, at the beginning of each system, and whether the systems read apart.
- The passing eighth notes with beams and slurs, in both voices of the lower staff at once at *et*.
- The C sharp of the bass at *-men-*.

## Chords

Piece 25 is an original exercise written for this corpus. Run `just typeset examples/corpus/chords.tex` from the repository root to produce `build/chords.pdf`. The [proof sheet](chords.tex) uses Bravura at 18 pt by default.

What to check in [25 · Alleluia](25-chords.utq.tex):

- One stem for each chord, and a beam with chords only.
- The seconds in measures 3 and 7, with one head on the other side of the stem.
- The accidentals, one for the note that has it, and the dots in one column.
- The tie of a whole chord across the line break, with a curve for each note: the upper one turns up, the others down.
- The syllables under the main heads, also where a head is displaced.

## A voice with an organ

Run `just typeset examples/corpus/organ.tex` from the repository root to produce `build/organ.pdf`. The [proof sheet](organ.tex) uses Bravura at 18 pt by default. Piece 26 is an original exercise written for this corpus. Its text is the beginning of the *Agnus Dei*, and its melody comes from no edition.

What to check in [10 · Kyrie](10-organ.utq.tex) and [26 · Agnus Dei](26-organ-phrases.utq.tex):

- The brace on the two staves of the organ only, and the line at the beginning of the three.
- The *minima*, *minor*, *maior* and *finalis* on the staff of the voice only. Below each, a single or a double bar goes through both organ staves, at the same place.
- Notes and chords that begin together stand together on the three staves.
- The bar at the *minor* has its place because the chord is tied there.
- The accidentals: C sharp in the right hand, also in the chord with a second, and E flat in both hands at *-re-*.
- The lyrics between the voice and the right hand, clear of both.

## Free chant with an organ

Run `just typeset examples/corpus/organ-chant.tex` from the repository root to produce `build/organ-chant.pdf`. The [proof sheet](organ-chant.tex) uses Bravura at 18 pt by default. Piece 28 is an original exercise: **its melody and its harmony were written for this corpus** and come from no edition. Its text is the beginning of *Ave verum corpus*.

What to check in [28 · Ave verum](28-free-chant-organ.utq.tex):

- Each organ note stands under the chant note where it begins. White heads last through several chant notes, black ones through one, and none has a stem.
- The *minima*, *minor*, *maior* and *finalis* on the staff of the voice only, with single and double bars through both organ staves.
- The chords tied at the *minor*, so that the bar of the organ has its place.
- The accidentals: each chord shows its own.
- The groups of the chant as tight as without an organ. In *la-*, two chords stand under one group.
- The last phrase, whose right hand names the chant notes with `at=` instead of counting them.

## Ties of some notes of a chord

Run `just typeset examples/corpus/ties.tex` from the repository root to produce `build/ties.pdf`. The [proof sheet](ties.tex) uses Bravura at 18 pt by default. Pieces 29 and 30 are original exercises: their melodies and harmonies were written for this corpus and come from no edition.

What to check in [29 · Kyrie](29-tied-notes.utq.tex) and [30 · Amen, alleluia](30-tied-notes-chant.utq.tex):

- Only the notes in common have a tie, and the others begin again. In the first chord of both pieces the tie is written for one note, with a `~` inside the chord.
- The F sharp tied over the first bar of piece 29, and over the *minor* of piece 30, has no second accidental.
- In the left hand, a note alone is tied into a chord (D in both pieces). In piece 30 a chord goes on in one note (A).
- In the last measure of piece 29, the ties begin after the displaced head and end before the sharp, which belongs to another note.
- In piece 30 the bar of the organ stands at the *minor*, where only some notes are tied. White and black heads can be tied.

## Chord symbols

Run `just typeset examples/corpus/symbols.tex` from the repository root to produce `build/symbols.pdf`. The [proof sheet](symbols.tex) uses Bravura at 18 pt by default, and prints the piece with two spellings of the major seventh. Piece 27 is an original exercise: its melody and harmony were written for this corpus and come from no edition. Its text is the beginning of the hymn *Veni, Creator Spiritus*.

What to check in [27 · Veni, Creator Spiritus](27-chord-symbols.utq.tex):

- Each symbol begins over the head of its note, and all those of a system have one baseline.
- The flats of the symbols, which come from the music font, beside the letters.
- The slash with another bass, and `N.C.` over the pickup.
- `F7M` in the first version and `Fmaj7` in the second.
