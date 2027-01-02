# Plan for the open issues

> **Status:** plan approved by the maintainer on 2027-01-01, after the plan for [Gregorian notation](gregorian-notation.md). The comparison in section 2 was made on `60d7d71` by reading the code, the specification and the tests, not by running new trials. Issues #4 and #5 were closed on 2027-01-01 at the maintainer's command.

## 1. Decisions

Decided by the maintainer with this plan:

- The two issues on faults, #2 and #3, are corrected before version 0.2.0.
- What remains of the issues of phases 1 to 4 becomes phase 4e, after square notation (4d) and before version 1.0.
- After version 1.0 the triple notation comes first, and then the issues of phases 7 to 11, one version for each phase.
- Phases 9 to 11 keep only what serves the sacred and choral repertoire, such as organ pedals and figured bass. The other items have no commitment.
- An issue is closed when every item has a test or is refused in writing. Closing or editing an issue needs the maintainer's command.

## 2. The issues of phases 1 to 4, item by item

| Issue | Done | Still missing |
|---|---|---|
| #1 Four-line staves, phase 1 | The criterion of phase 1, on five lines. A44 took four lines out of it | Four lines on the page (phase 4d). Piece 01 against an edition |
| #2 `\href` in a syllable | The correction, with tests of the link areas | Nothing |
| #3 Bars at line ends | Both corrections, with tests | Nothing |
| #4 Tests on GitHub | Everything: Nix, container and ARM on every push and pull request | Nothing |
| #5 GABC | Reader, `check`, `convert`, direct inclusion, report, protection of edited files, neutralised TeX, and their tests | Nothing |
| #6 *Quilisma* and special shapes | The *quilisma* | Liquescent notes and other shapes: today they are ordinary notes, with a warning |
| #7 Psalmody | Parts, recitation over several lines, additional notes, accents, names, verses, tones, and a test of the *tonus peregrinus*. A64 decided that there is no whole note | Nothing |
| #8 Chant refinements | *Custos*, elisions, extenders | `bar-text-offset=flexible`, printed evaluation A5, ligature carets (V2), calibration (V5) |
| #9 Version 0.x | Examples, guide, version 0.1.0, the kit of the editing tests | The editing tests themselves (A2), by people |
| #10 Foundations | A timeline with exact fractions, and columns for several staves | A general skyline, a registry of glyphs beyond the present table |
| #11 Measured rhythm | Heads from whole to 64th, stems, flags, dots, rests, meters with courtesy signs, pickup, accidentals of the measure, automatic bars, spacing | Forced (`!`) and cautionary (`?`) accidentals, bar numbers, *longa* (the breve comes in 0.3.0), 128th rests, full-measure and invisible rests in measured music, stacked flags, shorter ledger lines |
| #12 Beams, tuplets, ties, slurs | Beams with slopes and wedges, tuplets, ties and chord ties, slurs between syllables, line breaks | Nested slurs. Dashed and dotted ones come in 0.2.0, after step 5b. Ties of some notes of a chord are in step 5a |
| #13 Polyphony | Chords, two voices on a staff, four staves, brace and bracket, `span=`, repeated lyrics, one hymn on two and four staves | Chords on a shared staff (step 5b), three and four voices on a staff, other formations, names of voices and groups |
| #14 Organ | Brace, organ bars, measured and free chant with organ, authored chord symbols | Steps 5a to 5e, parts 6 and 7 of phase 4b |

Two items of #12 differ from decided rules, so they are to be refused or decided again: a tuplet stays on one line, and its number is always N, never `5:4` or hidden.

**Closed:** #4 and #5. **Ready to close:** #2, #3 and #7, once their corrections are on `main`. #14 closes with phase 4b. #16 closes with phase 4d, once its text says that uTqueanT draws the square notation itself.

## 3. Order of the work

1. **Before version 0.2.0:** #2 and #3, each with a test that fails first, and the test for #7.
2. **Phase 4e, in four parts:** chant (#1, #6, #8); rhythm (#11, #12); voices and staves (#10, #13); evaluations by people (#8, #9). The general skyline comes in only if the corpus needs it; phase 7 requires it in any case.
3. **Phase 4f:** the [review of fixed values](configurable-values.md), which no issue asks for.
4. **Phase 5:** #15, version 1.0.
5. **After version 1.0:** the triple notation, then #17 (marks, dynamics and lines over several notes), #18 (repeats, tremolos and grace notes), and what is kept of #19, #20 and #21. #21 is better divided into four issues, because each serves different users.

Each phase after version 1.0 begins with a proposal and images for the maintainer.
