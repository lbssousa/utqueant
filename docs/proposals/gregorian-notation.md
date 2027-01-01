# Gregorian notation in mixed scores

> **Status:** plan approved by the maintainer on 2027-01-01. Nothing is implemented. No code begins before phase 4c (ABC input) is complete. Names and details that are not listed in section 1 are proposals.

## 1. Goal and decisions

The goal is the chant in square notation, after the look of Gregorio, above an organ in modern notation. uTqueanT does not aim to replace Gregorio, which remains the tool for scores of chant alone.

Decided by the maintainer with this plan:

- uTqueanT draws the neumes itself, with the fonts of the Gregorio project. This replaces the integration with GregorioTeX planned before (A37, A44). GregorioTeX sets a score as a paragraph of TeX, while uTqueanT chooses its own line breaks; with one engine, chant and organ share the same columns and breaks.
- The fonts (`greciliae`, `gregall`, `grelaon`) come from the package `gregoriotex`. Only documents that use this notation need it, and this repository has no copy of them.
- Square notation is phase 4d, after ABC input and before version 1.0. The triple notation, with adiastematic neumes, comes after version 1.0.
- Scores of chant alone in square notation are allowed, without a promise of parity with Gregorio.

## 2. Stage 1: square notation (phase 4d)

1. **Study and prototype.** One system with square chant and organ, beside the same chant set by GregorioTeX. The maintainer approves the image before anything else is built.
2. **Model and GABC.** Keep the shapes that the reader drops or simplifies today: *virga*, *inclinatum*, liquescent notes, *oriscus*, *quilisma*, and the clef with its line.
3. **Staff and neumes.** Four lines, C and F clefs, flats, compound neumes, *episema*, *mora* and *custos*.
4. **Spacing, bars and lyrics.** The distances of Gregorio, divisions on four lines, and syllables centred on the vowel.
5. **Mixed score.** The count `*3`, `at=`, recitation and chord symbols work as with modern chant. The relation between the pitch of the chant clef and the organ is explicit, with transposition.
6. **Corpus and visual review.** One complete accompaniment with square chant, documentation and known limits.

**Input.** GABC, read directly or converted, and an option such as `notation=square` on the staff of the chant. One source can be printed in modern or in square notation.

**Done when** every note of the chant is aligned with the organ on every line, and the neumes of the corpus match those of GregorioTeX within an agreed tolerance.

## 3. Stage 2: triple notation (after version 1.0)

1. Read NABC, which is ignored with a warning today.
2. Draw the neumes of St. Gall and Laon above and below the square staff, as in the *Graduale Triplex*.
3. Keep vertical and horizontal room for them, also with an organ, and review them with a corpus of their own.

## 4. Risks

- There are many compound neumes. Begin with those of the corpus, and give a clear error for the others.
- Names and measures in the fonts can change between versions of `gregoriotex`. Check the version, and say so when it is not a known one.
- Stage 1 delays version 1.0. A version 0.x at its end delivers the result earlier.
