# Converted chant

`populus-sion.gabc` is the source and `populus-sion.utq.tex` the result of

```sh
texlua scripts/utqueant.lua convert examples/chant/populus-sion.gabc
```

The tests check that the result is up to date. Do not change it by hand.

Both files give the same score:

```latex
\utqueantscore{populus-sion.gabc}    % the source, without conversion
\utqueantscore{populus-sion.utq.tex} % the converted file
```

**Origin and rights.** The beginning of the introit *Populus Sion*, of the second Sunday of Advent: a chant of the Gregorian repertory, whose text and melody are in the public domain. The GABC file is adapted from `PopulusSion.gabc`, transcribed by Elie Roux, in the tests of the [Gregorio project](https://gregorio-project.github.io/), Copyright (C) The Gregorio Project, GPL-3.0-or-later. Both files here have the same licence. The source names no printed edition, and it has not been compared with one.
