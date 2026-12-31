# Test corpus

Twenty-three test pieces. A selection also appears in the [editing tests for decision A2](../../docs/evaluations/a2-editing-tests.md).

- **Melodies are not editorial sources.** Piece 01 was written from memory and has not been compared with an edition. The other melodies are test phrases.
- **Texts** are traditional Latin texts in the public domain.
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
- Piece 09 has the same SATB phrase on [two staves](09-satb.utq.tex) and [four staves](09-satb-four.utq.tex). Both give the same time columns. At 3/8 only the alto changes notes. Piece 10 combines a vocal line with organ chords. The four-staff version of 09 is engraved. Use `render=false` for the two-staff version and piece 10. With `geometry` enabled, the JSON report includes their `model.timeline` (see [section 2.3](../../docs/SPECIFICATION.md#23-notes)).

## Measured melodies

Run `just typeset examples/corpus/measured.tex` from the repository root to produce `build/measured.pdf`. The [proof sheet](measured.tex) uses Bravura at 18 pt by default. The suite sets it in both Bravura and Leland at 14, 18 and 22 pt. The four new melodies (20–23) are original exercises written for this corpus.

| Piece | What to check |
|---|---|
| [08 · Gloria in excelsis](08-measured-melody.utq.tex) | Explicit bars without a meter, the slur on *ri*, and the isolated eighth note with a flag. |
| [20 · Da nobis pacem](20-pickup.utq.tex) | The one-beat pickup complements the two-beat final measure. The triplet on *no* has a numeral above the beam and a slur below. The tie on *pa* crosses an automatic barline. |
| [21 · Compound beats](21-compound-beats.utq.tex) | Two dotted beats per measure, secondary and fractional beams, a tie, rests and repeat bars. |
| [22 · Dividing the beat](22-dividing-the-beat.utq.tex) | A manually beamed pair, beamed triplet and quintuplet, a bracketed quarter-note triplet and a triplet with a rest. |
| [23 · Changing register](23-changing-register.utq.tex) | The bass clef gives way to treble, common time to 3/4. Check the courtesy signs and the repeated sharp on the tied C at the start of the second line. |
