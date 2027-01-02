# Releases up to version 1.0

> **Status:** plan approved by the maintainer on 2027-01-01. A release comes out when its criteria are met, not on a date. The numbers of steps are estimates, to be refined when the work on each release begins.

A step is one change that goes through the developer, the reviewer and a commit.

| Release | Delivers | Steps | Closes |
|---|---|---|---|
| **0.2.0** Rhythm, choir and organ | The end of phase 4b: steps 5a to 5e (5b also with two voices on the staff of a score with one staff), automatic chord symbols, one complete accompaniment. Corrections of #2 and #3, a test of the *tonus peregrinus*, more room between notes and bars in measured music, and broken slurs and ties where the stanzas divide the syllables differently. A default staff as large as that of GregorioTeX, and new drawings of the *quilisma* and of the wide breve | 13 | #2, #3, #7, #14 |
| **0.3.0** Simpler input | Relative octaves, centred lyric blocks (`lyric-block-align`), and ids for the notes of `\syl`, so that `at=` is easy to use. Psalm tones without a text, with rests and with `†` and `*` above the staff. A breve with a duration and measures of free length in measured music. Signs of return: *segno*, *coda*, *Fine*, *Dal segno*, *D.C.* Volta brackets, and a pickup in the middle of a score. Fermatas on notes and tempo marks | 8 | |
| **0.4.0** ABC input | Phase 4c: conversion and direct inclusion of melodies, lyrics, chord symbols and several voices | 5 | |
| **0.5.0** Square chant above an organ | Phase 4d, which begins with a prototype for the maintainer to approve ([plan](gregorian-notation.md)) | 6 | #16, and four lines of #1 |
| **0.6.0** Chant and rhythm | First half of phase 4e: liquescent notes, `bar-text-offset=flexible`, bar numbers, forced and cautionary accidentals ([plan](open-issues.md)) | 6 | #6, #11, #12 |
| **0.7.0** Voices and staves | Second half of phase 4e: names of voices, more formations, more than two voices on a staff | 4 | #10, #13 |
| **0.8.0** Everything configurable | Phase 4f ([plan](configurable-values.md)). Names and defaults are frozen from here on | 7 | |
| **0.9.0** Candidate for 1.0 | Manual, CTAN packages, `texlive-nix`, performance. It goes to CTAN, to test the packages before 1.0, without the transcription from the *Nova Organi Harmonia*, whose harmony the licence of the project does not cover. After it, only corrections | 4 | |
| **1.0** | The external review of three pieces, and every test in a clean installation | | #15 |

## What needs the maintainer

- Before 0.2.0: the chant for the complete accompaniment.
- By 0.6.0: the editing tests (A2), the printed evaluations (A5, V5), and the comparison of piece 01 and the hymn with an edition. They close #1, #8 and #9. The release can come out without them.
- For 0.9.0: the external reviewers.

## Rules for every release

- The suite passes in the three environments on GitHub, `CHANGELOG.md` has its entry, the README and the known limits are reviewed, and the version number is updated.
- Changes that break scores are allowed up to 0.8.0, always with a note in `CHANGELOG.md` and, where possible, with the old name accepted for one more release.
- An urgent correction is released as 0.x.1, without waiting for the next release.
- Tags, releases on GitHub and uploads to CTAN need the maintainer's command.

## Risks

Release 0.5.0 is the least certain. If its prototype shows that the work is larger than expected, 0.6.0 and 0.7.0 can go first.
