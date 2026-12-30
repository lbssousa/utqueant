# Changelog

All notable changes to uTqueanT are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html)
(pre-1.0 releases may still adjust commands and defaults).

## [0.1.0] - 2026-12-30

First experimental release delivering free-rhythm chant engraving in LuaLaTeX
across phases 0, 1, 2a, 2b, and 2c of the [development plan](docs/PLAN.md).

### Added

- **Core LuaLaTeX chant engraving engine (`utqueant`):**
  - `utqueant` score environment with linked element commands (`\utqstaff`, `\utqvoice`, `\utqnote`, `\utqsyllable`, `\utqbar`, `\utqmark`, `\utqclef`, `\utqkey`, `\utqbreak`, `\utqpsalmpart`) and short forms (`\syl`, `\scorebar`, `\clef`, `\key`, `\scorebreak`, `\psalmpart`), plus `\utqsetup`, `\utqscore`, and `\utqnewbar`.
  - SMuFL music font support for **Bravura** (default) and **Leland**, verified at 14, 18, and 22 pt and in single-font isolation.
  - Clefs, key signatures (`-7` to `7`), and mid-score clef/key changes with courtesy signs and cancellation naturals.
  - Neumatic groups (`/` and `neume=`) with group slurs (`neume-style=slur|spacing`), phrasing slurs over long melismas (`melisma-slur=below|above|none`, `melisma-groups=`), and font-independent vector *quilisma* (`w` in `\syl`, `shape=quilisma` in `\utqnote`).
  - Complete chant division bars (`virgula`, `minimis`, `minima`, `minor`, `maior`, `maior-dotted`, `finalis`, `dominican(1..8)`), structural/measured bars (`single`, `double`, `final`, `invisible`), repeat bars (`repeat-start`, `repeat-end`, `repeat-both`), custom bars (`\utqnewbar`), bar marks (`\utqmark`, `above=`, `below=`), and liturgical signs (`†`, `*`, `✠`, `V/.`, `R/.`, `A/.`, `℣`, `℟`, `\utqsign`) from Gregorio's `greextra` with automatic text-font fallback (`sign-font=gregorio|text`).
  - Multi-stanza lyrics with language-specific vowel centring (`lyric-language=`, `lyric-centering=`, explicit `[...]`), automatic hyphens, global dynamic-programming line breaking, and manual line breaks (`\utqbreak` / `\scorebreak`, `justify=`).
  - GregorioTeX-matching elision ties (`~` with `lyric-tie=undertie|overtie|doubletie`, plus `\utqundertie`, `\utqovertie`, `\utqdoubletie` anywhere in the document), baseline melisma extenders (`melisma-extender=`), and optional vector *custos* (`custos=true`, off by default).
- **GABC input (CLI preprocessor and direct inclusion):**
  - Pure `texlua` CLI (`scripts/utqueant.lua`) with `check` and `convert` subcommands producing editable `.utq.tex` fragments with SHA-256 tamper/staleness protection (`--force`), `--breaks`, `--hollow-notes`, `--language`, `--info`, and `--report` JSON diagnostics.
  - Direct `\utqscore{file.gabc}` inclusion without shell escape, sharing the same Lua reader/transcriber and producing identical geometry to converted `.utq.tex` files.
  - GABC transcription for *quilisma*, versicle/response/antiphon signs after line breaks (A51), standalone `Ps.` movement (A57), psalmody accents (`r1`), range accent braces (`[ocba:1{]...[ocba:0}]`), epenthetic hollow puncta (`r` via `hollow-notes=additional`), and elision ties (`~`, `<sp>ut</sp>`, `<sp>ot</sp>`, `<sp>dt</sp>`).
- **Psalmody (Levels 1 and 2):**
  - Level 1 psalm-tone parts (`intonatio`, `tenor`, `flexa`, `mediatio`, `terminatio`), reciting notes (`role=recite`) with four figures (`recite-note=double-whole|breve|breve-wide|breve-wide-filled`) and multi-line text breaking, parenthesised additional notes (`function=additional`, `additional-notes=`, `additional-size=`), accent signs and curly braces (`function=accent`, `accent-group=`, `accent-signs=`), and optional part-name labels (`part-names=`).
  - Level 2 reusable psalm tones (`\utqdefinetonus`, `\utqtonus`) and pointed psalm verses (`utqverses`, `\psalmverse`/`\utqverse`, `\acc`/`\utqaccent`, `\prep`/`\utqprep`, `\flexa`/`\utqflexa`, `\mediatio`/`\utqmediatio`).
- **Accessibility:**
  - Tagged PDF `Figure` structures with `/Alt` and `/BBox` (and `/Span` `/Alt` in untagged documents), automatic and custom alternative text (`alt=`, `alt-prefix=`), `artifact=true`, and `/ActualText` copying for liturgical signs and elision ties while keeping lyrics searchable and copyable.
- **Documentation, examples, and verification:**
  - Multi-page tagged PDF showcase booklet (`examples/chant/chant-booklet.tex`), GABC/converted examples (`examples/chant/`), and 19-piece corpus (`examples/corpus/`).
  - [Transcription guide](docs/TRANSCRIPTION.md), [known limits](docs/LIMITS.md), [specification](docs/SPECIFICATION.md), and [Decision A2 editing-test protocol and 10-piece kit](docs/evaluations/a2-editing-tests.md).
  - Automated pure-Lua, PDF geometry, integration, single-font isolation (`tests/all.sh`), and formal 1-page / 50-page benchmark protocol (`benchmarks/protocol.sh`).

### Known limits

- Engraves one voice of free-rhythm chant on a five-line staff; measured rhythm, multiple staves, polyphony, and organ accompaniment are validated with `render=false` and planned for Phases 3–4. See [docs/LIMITS.md](docs/LIMITS.md) and [docs/SPECIFICATION.md](docs/SPECIFICATION.md#11-what-works-today) for the full list and workarounds.
