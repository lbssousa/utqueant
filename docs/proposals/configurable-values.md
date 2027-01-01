# Review of the fixed values

> **Status:** plan approved by the maintainer on 2027-01-01, as phase 4f: after the open issues of phases 1 to 4 (4e) and before version 1.0. Nothing is implemented, and no option names are decided.

## 1. Goal and rules

Find every value that is fixed in the Lua and TeX code, and make configurable those that an editor may want to change.

- Every present value becomes the default. A score without new options stays identical, in the PDF and in the JSON report.
- Names must be stable before version 1.0, because changing one later would break scores.
- Until phase 4f, every new step makes its values configurable or records them in the [inventory](engraving-dimensions.md). The reviewer checks this in each round.

## 2. Steps

1. **Survey.** Read all the code, not only the tables of defaults. Begin with the inventory of 2026-12-31, which is older than most of phase 4b. A test reports new values that the inventory does not have.
2. **Classification**, value by value:
   - *configurable*: distances, thicknesses, heights, slopes, sizes and limits of style;
   - *advanced*: costs of line breaks, and weights of beams and curves, in a group of their own, with a warning in the documentation;
   - *fixed*, with the reason in writing: the five lines, conversion of units, numerical tolerances.
3. **Names and syntax.** One proposal for the maintainer, grouped by family (notes, bars, lyrics, ties and slurs, chords, organ), instead of dozens of loose options. Values that depend on each other stay together.
4. **Implementation by family**, each with its own review and commit. The same value must reach measuring, line breaking, collision checks and drawing.
5. **Tests.** Identity with the version before, a visible effect of each option, a clear error for an invalid value, three staff sizes and both fonts.
6. **Documentation.** One table with name, unit, default and accepted range, which the manual of version 1.0 uses too.

Too many options confuse users and multiply the tests, so classification and grouping come before any code.
