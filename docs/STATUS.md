# Project status and handover

> **Updated:** 2027-01-02, after the corrections of issues #2 and #3, with the test of #7, and more room between notes and bars in measured music. Line breaks under a tie cost more. Step 5b, widened (see "What real booklets need"), is done, with single notes and with chords. In progress after it, in a copy outside the tree: two corrections of bars in SATB and two of heads and signs (see the two sections on step 5b). Then: broken slurs where only some stanzas sing a melisma, then a staff as large as that of GregorioTeX, then the new *quilisma*, then the new wide breve. Update this file at the end of every step, and before stopping for any reason.
> It lets another session, with any AI tool, continue the work. The [specification](SPECIFICATION.md) has the rules and decisions; this file only says where the work stands.

## Parallel work started on 2027-01-02

The four corrections after 5b remain first in the queue. These local proofs are in the ignored build directory and may need to be regenerated after cleaning.

- Broken slurs: the maintainer chose C for 3 against 2+1 (one arc with a change of stroke) and B for 2+1 against 1+2 (two separate arcs). See `build/review/stanza/options.png` and `build/review/stanza/crossed.png`.
- Step 5c: the maintainer chose 1B and 2B in `build/review/5c/choices.pdf` (a slanted line at a change of staff and two white heads side by side at a unison).
- Part 6: the reviewer found no issues in `lua/utqueant/harmony.lua` or its unit tests and checked 1,776 additional combinations. The first pass lists possible symbols for a complete sonority, preserving spelling and bass. Phrase analysis and integration remain open.
- Part 7: [draft transcription](../examples/chant/ad-te-levavi.md) from the maintainer's volume I, printed pages 3–4 (PDF pages 11–12). The reviewer confirmed both corrections (the small A in *non* and the slur in *ru-*). The 213 events in eight systems cover the introit, psalm verse and *Gloria Patri*. Check the shared F at *ru-* and the D tie in *Amen* against the scan. Engraving awaits 5c–5e.

## How to resume

1. Read [`AGENTS.md`](../AGENTS.md), [`CONTRIBUTING.md`](../CONTRIBUTING.md) and the [review process](AI_DEVELOPMENT.md).
2. Run `git log --oneline` and `git status`. **Do not discard uncommitted work:** it belongs to the step in progress.
3. Run `just test`.
4. Continue with the step in progress, or with the first item of the queue. Agents of an earlier session cannot be resumed: start new ones with the role files.

## Working agreements with the maintainer

- Chat in Brazilian Portuguese; every string in the project in English.
- One local commit for each part that the reviewer approves. The maintainer has authorised these commits, and pushing them to `main`, for phases 1, 2a, 2b, 2c and 3 (without creating tags or releases), with the suite passing. On 2026-12-31 the maintainer authorised commits and pushes for parts 3 to 5 of phase 4a. For later parts, ask first. [Remote repository](#remote-repository) says what may be pushed.
- Design choices belong to the maintainer. New rules start as **[P]** and become **[D]** when confirmed. When a choice is visual, show images.
- If the usage limit comes near, stop the tasks and update this file.

> **GitHub Actions** failed from `585e799` to `f368da3`, only in the container job, because some tests found modules through the `LUAINPUTS` of the Nix shell alone. `84afcd2` corrected it, and all three jobs passed on 2027-01-01. The coordinator had noticed it late: check the workflow after every push.

> **Hold on commits.** On 2026-12-31 the maintainer asked for no further commit or push until they give the command. On 2027-01-01 they gave it for the separate task (accidentals, ties and measures). On the same day they also gave it for part 3 of phase 4b (chord symbols), once the reviewer approves it, with the size of 2.0 applied, and the suite passes. They gave it for the correction of the tests too. They gave it for part 4 after its approval. On the same day they gave it for step 5a and the two plans (Gregorian notation, open issues), once the reviewer approves step 5a and the suite passes. The same push may include the plans of the fixed values and of the releases, and the new order of the phases in the documents. The other steps of part 5, and parts 6 and 7, still wait for a command.

## Done

| Commit | Content |
|---|---|
| `d2ee329` | Phase 0: chant engraving, bars and marks, lyrics, tests, both environments, review process |
| `2885a4d` | Corrections from the review of phase 0 |
| `3f0a309` | Key signatures; mission in the README |
| `d5a8d5c` | Neumatic groups (`/` and `neume=`) |
| `96d2836` | One spacing for every chant score; names `es`, `as`; model edition; design of psalmody |
| `9d2a107` | Slurs over neumes; taller *minima*; measurements of the model edition |
| `a733ccb` | Distances of the model edition (A33) |
| `68a58ea` | Phrasing slurs (A34) and this file |
| `635fa63` | Room after the clef and before the end of a line (A36); cut slurs start 0.8 after the clef |
| `c020823` | Clef and key changes inside a score (A38), including courtesy signs and corpus piece 12 |
| `5f3210e` | Clef after a *virgula* and 1.5 spaces from a *minima* or *minimis* to a signature (A39) |
| `0469884` | Repeat bars (A40), with variants at line breaks, `affinity` and `ink-center`; corpus piece 13 |
| `1e15286` | Signs of the Gregorio fonts (A41): `†` and `*` as lyric elements attached to bars, `\utqueantsign`, common height of marks above the staff, bars in the middle of their notes and after recited texts |
| `4dc793f` | Alternative text for scores (A42, `d79b998`), joined with A41 |
| `dbc5848` | No line has only bars (A43) |
| `911600b` | Automatic tests on GitHub; criterion of phase 1 without four-line staves (A44) |
| `daa5490` | Reader of the syntax of GABC (part 1 of phase 2a) |
| `6628763` | From GABC to the elements of a score, and forced line breaks (A45 to A50; part 2 of phase 2a) |
| `42ccb4e` | Versicle signs after a line break, and the cost of a break at an invisible bar with a text (A51, A52) |
| `5e6eab5` | The commands `check` and `convert` (A53; part 3 of phase 2a) |
| `beee143` | GABC files read directly by `\utqueantscore` (part 4 of phase 2a) |
| `be302a9` | *Quilisma* as a zigzag sign (A54; part 5 of phase 2a) |
| `ab1c8f1` | Short form of the *quilisma* in `\syl` (A56); section 2.1 confirmed (A55) |
| `df314b5` | The other [P] rules confirmed (A58 to A61); no change of code |
| `39e2f17` | Parts of a psalm tone (A62, A63; part 1 of phase 2b), together with a faster test suite (`TEST_JOBS`) |
| `78f5806` | Long recitations and `recite-note` (A64; part 2 of phase 2b) |
| `2fa73b2` | Filled wide reciting breve (`breve-wide-filled`) and reduced height (`0.7`) for wide reciting breves |
| `53ee1e8` | Vowel centring after explicit and discretionary hyphens, and confirmation of parts 1 and 2 of phase 2b (A65) |
| `0ada88f` | Refined vertical proportions of `breve-wide` and `breve-wide-filled` (`0.56` body, `0.12` stroke, full `breve` end bars) |
| `81473bf` | Confirm the proportions of `breve-wide` and `breve-wide-filled` (A66); no change of code |
| `adebe0f` | Additional notes in parentheses, accent signs and braces, and part names (part 3 of phase 2b) |
| `a05538c` | Confirm the names, measures and rules of part 3 of phase 2b (A67); no change of code |
| `ea59704` | Reusable psalm tones and pointed verses (part 4 of phase 2b) |
| `ef8dc48` | Confirm the commands, options and rules of part 4 of phase 2b (A68); no change of code |
| `b69f0be` | Rename public macros to `\utq...`, `utqverses` and Latin psalmody terms (A69) |
| `23a3899` | *Custos*, elisions with `~`, and melisma extenders (part 5 of phase 2b) |
| `5632f55` | Project name spelling `uTqueanT` (A70) |
| `eed1b5a` | GABC psalmody (`r1`, `[ocba]`, `r`), standalone *Ps.*, and `~` elisions (A57, A61; part 6 of phase 2b) |
| `7028a4c` | GregorioTeX-matching lyric ties (`\utqundertie`, `\utqovertie`, `\utqdoubletie`, `lyric-tie=`, GABC `<sp>ut/ot/dt</sp>`) |
| `b725a92` | Confirm GregorioTeX-matching lyric ties (A71); no change of code |
| `0cdd266` | Confirm *custos* and melisma extenders (A72); no change of code |
| `c823caa` | Multi-page chant examples and automated booklet test (part 1 of phase 2c) |
| `7dac088` | Transcription guide, known limits, and README update (part 2 of phase 2c) |
| `4992825` | Formal benchmark protocol and single-font isolation tests (part 3 of phase 2c) |
| `ca70ce4` | A2 editing-test kit, `CHANGELOG.md`, and version 0.1.0 (part 4 of phase 2c; tagged and released as `v0.1.0`) |
| `e4d7c14` | Measured music foundation: meters, pickups, auto barlines, noteheads, dots, rests, stems, flags, measure accidentals, logarithmic spacing (part 1 of phase 3) |
| `d9ac702` | Precompiled tagged PDF (`examples/chant/chant-booklet.pdf`) and links in READMEs |
| `c4e580d` | Automatic and manual beaming (`lua/utqueant/beam.lua`), slope/stem-length scoring, secondary and fractional beams (part 2 of phase 3) |
| `58e7ce8` | Ties across barlines and line breaks with accidental carry-over, and measured slurs (part 3 of phase 3) |
| `0adc80d` | Add Phase 4c (ABC notation input) to roadmap (Decision A73); no change of code |
| `c93b57b` | Tuplets with exact timing and sloped brackets (part 4 of phase 3) |
| `2240c9f` | Measured melody studies and visual proofs (part 5 of phase 3) |
| `a808e82` | Synchronise measured voices on a shared timeline (part 1 of phase 4a) |
| `0be681e` | Four aligned staves, shared breaks and configurable bar text clearance (part 2 of phase 4a) |
| `eefc391` | Two voices per staff, with their lyrics and slurs (parts 3 and 4 of phase 4a) |
| `1b7a058` | One hymn on two and four staves, with the signs, spacing and repeated lyrics of several staves (part 5 of phase 4a) |
| `38378f9` | Chords in measured music (part 1 of phase 4b) |
| `585e799` | A voice above two organ staves (part 2 of phase 4b) |
| `54913be` | Corrections of accidentals, ties and measures |
| `f368da3` | Chord symbols written by the author (part 3 of phase 4b) |
| `84afcd2` | Correction of the tests for the container |
| `60d7d71` | Free chant with an organ (part 4 of phase 4b); all three workflow jobs passed |
| `04a268c` | Ties of some notes of a chord (step 5a of phase 4b) |
| `e7a9a85` | Plans of the releases up to version 1.0; all three workflow jobs passed for both commits |
| `f633c36` | Corrections of issues #2 and #3, and the test of the *tonus peregrinus* (#7) |
| `2ff0a1f` | Plan of what real booklets need; all three workflow jobs passed for both commits. Issues #2, #3 and #7 were then closed |
| `0787b84` | More room between notes and bars in measured music. The x86_64 job failed once: two error tests had the same name and wrote the same file at the same time. It passed when run again, and the next commit corrects the names |
| `8e2fd13` | Own names for those two error tests, and a check against repeated names. Only a test changed, so the three roles were skipped. All three workflow jobs passed |
| `83953e7` | Line breaks under a tie cost more, and cut ties reach their bar more often. All three workflow jobs passed |
| `8099737` | Two voices with single notes on one staff (step 5b, first part), and the plans decided on 2027-01-02. All three workflow jobs passed |
| `c2bdeec` | Chords in the voices of a shared staff (step 5b, second part). All three workflow jobs passed |

## Review notes

The second and final review of A38 approved the change. All the numbered findings of the first round were checked again after the commit: each is fixed, and its test fails when the code is broken. The suite passes with Nix and in the container.

The maintainer chose 1B and 2B in `build/review/a38-small-divisions.png`. The second review approved A39. Both findings were fixed and verified in the PDF, including invisible bars and custom bars derived from the three divisions. No findings were withdrawn or disputed. The full suite passed in Nix and in the devcontainer. The reviewer reran the unit tests separately after an interrupted run. The new proof is in `build/review/a39.png`.

A40 had two review rounds and a check of the last change of a rule, which the reviewer approved. No findings were withdrawn or disputed. The suite passed with Nix and in the container. Rules that no image showed were confirmed later, with the proof `build/review/a59/bars-1.png` (A59).

The design of A41 changed after its first approval, at the maintainer's decision: the signs became lyric elements. The new design had two review rounds and a check of the rule for reciting notes, all approved; the last correction, for several stanzas, was verified by the coordinator with the reviewer's trial (`build/review/a41r5/w.tex`). No findings were withdrawn or disputed. The suite passed with Nix and in the container.

A42 had two review rounds, a limited check and a review of the merge with A41, which was approved. No findings were withdrawn or disputed. Not tested: real screen readers, PDF/UA checkers, and a real old LaTeX.

A43 was approved in its first round, with two minor findings that the coordinator corrected as the reviewer had tried them.

The GABC reader (part 1 of phase 2a) was approved in its second review round. The six findings, one of them important, were accepted and resolved; none was withdrawn or disputed. The suite passed in the container. Not run: the `gregorio` program itself, whose behaviour was read from its source.

Part 2 of phase 2a was approved in its second review round. The seven findings, three of them important, were resolved. One remedy that the reviewer had suggested was disputed and withdrawn: a text after a line break cannot reach the new line by going to the next bar (A43). The reviewer read the pitches of 435 files of the Gregorio project with separate code, and all agree; scores without forced breaks are engraved as before. The suite passed in the container. Not checked: the `gregorio` program itself, and a printed modern transcription.

A51 and A52 were approved in their second review round; both findings were accepted and resolved. The suite passed in the container. No file of the Gregorio project has a sign alone after a line break, so the evidence for A51 comes from tests written for it. The maintainer then decided that a bar separates too: in `a(g::)<sp>V/</sp>.()` the sign goes under the bar and not to the syllable before it (A53, with part 3).

Part 3 of phase 2a, the preprocessor, was approved in its second review round. The eight findings, three of them important, were accepted and resolved; the reviewer accepted that one part, the permissions of a rewritten file, is only documented. Of 435 files of the Gregorio project, 386 convert with the same model and geometry as the direct way, and 49 are refused with errors. No source or file name could run TeX. The suite passed in the container. Not checked: Windows, and file systems that ignore case.

Part 4 of phase 2a, direct inclusion, was approved in its second review round. Both findings, minor, were accepted and resolved. All 386 usable files of the Gregorio project give the same model and geometry included directly and converted. The suite passed in the container. Not checked: a score of GregorioTeX beside a direct one, because the container has no `gregorio` program; loading the `gregoriotex` package changes nothing.

Part 5 of phase 2a, the *quilisma*, was approved in its second review round. The only finding, a gap in the documentation, was accepted and resolved. The reviewer also checked the drawing with the last stroke going up, which the maintainer asked for after the first round. No slur touches the sign, and scores without one are engraved as before. The suite passed in the container. Not checked: the sign on paper; its measures do not come from the model edition.

The short form of the *quilisma* (A56) was approved in its first review round. The only finding, an outdated comment in corpus piece 14, was corrected by the coordinator. The reviewer compared both forms in the PDF, with other keys, a narrow column and Leland: the pages are identical. The suite passed with Nix on a new computer. Not run: the container.

Part 1 of phase 2b, the parts of a psalm tone, was approved after two review rounds and a limited check of the last two findings. The five findings, three of them important, were accepted and resolved. In the first version the white after a recited text was smaller than between some words; the maintainer chose the version whose white stretches with the line (A63, `build/review/b1/parts-2-1.png`). Corpus pieces 1 to 14 have the same geometry as before. The faster test suite was approved in the first round. The suite passed with Nix. Not run: the container. Not checked: a printed edition.

Part 2 of phase 2b, long recitations and `recite-note`, was approved in its second review round. The three findings (one blocking, for a hyphenated last word in a shorter stanza; one important, for inconsistent breaking on a line with only the reciting note; and one minor, for direct tests of repeated accidentals and courtesy signs) were accepted and resolved; none was withdrawn or disputed. The suite passed with Nix. Not run: the container. Not checked: a printed edition. The proof is in `build/review/b2/recite-1.png` and `build/review/b2/recite-2.png`.

The follow-up adding `recite-note=breve-wide-filled` and reducing the height of `breve-wide` and `breve-wide-filled` to `0.7` staff spaces was approved in its first review round with one minor finding (an outdated comment in `tests/geometry/recite.lua`), which the coordinator corrected. The suite passed with Nix, and the reviewer inspected rendered PNGs in Bravura and Leland at 14 and 18 pt. Not run: the container. Not checked: a printed edition. The proof is in `build/review/b2/recite-filled-1.png` and `build/review/b2/recite-filled-2.png`.

The fix for hyphens before a vowel and A65 were approved in the first round without findings. All three new PDF cases failed before the fix and passed afterwards. The reviewer also checked two stanzas independently. The full suite passed with Nix. The container was not run.

The refinement of the vertical proportions of `breve-wide` and `breve-wide-filled` (`0.56` body height, `0.12` horizontal stroke, full `breve` end bars via `breve_bar = 1`) was approved in its first review round with one minor finding (noting in A65 that the vertical proportions were reopened as `[P]` in section 4.1), which the coordinator corrected. The suite passed with Nix, and the reviewer checked additional edge cases and rendered PNGs in Bravura and Leland at 14 and 18 pt. Not run: the container. Not checked: a printed edition. The proof is in `build/review/b2/recite-musixlit-1.png` and `build/review/b2/recite-musixlit-2.png`.

Part 3 of phase 2b (additional notes in parentheses, optional smaller size, accent signs and curly braces for accented groups, and optional names of the parts) was approved in its second review round. The three findings (two important — part names not clearing the accent/brace band across the line, and parenthesized wide reciting breves before bars intruding into `recite_pad`; and one minor — an outdated status sentence in `docs/proposals/psalmody.md`) were accepted and resolved; none was withdrawn or disputed. The suite passed with Nix, and the reviewer checked additional edge cases and rendered PNGs in Bravura and Leland. Not run: the container. Not checked: a printed edition. The proof is in `build/review/b3/psalm-signs-1.png` and `build/review/b3/psalm-signs-2.png`.

Part 4 of phase 2b (reusable psalm tones with `\utqueantdefinetone`/`\utqueanttone` and pointed verses in `utqueantverses`, Level 2 of `docs/proposals/psalmody.md`) was approved in its second review round. The three findings (two important — hanging indentation lost inside LaTeX list environments such as `quote`/`itemize` due to `\hangindent` + `\parshape`, and corpus piece 18 failing on repeated inclusion due to an unguarded global tone definition; and one minor — whitespace-only `number={   }` printing spaces) were accepted and resolved; none was withdrawn or disputed. The suite passed with Nix across untagged, hidden (without `greextra`), `memoir`, and tagged PDF variants (zero `tagpdf` warnings), and the reviewer verified additional edge cases (`beamer`, `multicols`, direct `\item`, custom labels, `microtype` + `gregoriotex`) and rendered PNGs. Not run: the container, and `babel` `french`/`ngerman` (not installed in Nix). Not checked: a printed edition. The proof is in `build/review/b4/psalm-formula-1.png` and `build/review/b4/psalm-formula-2.png`.

The naming revision (A69: all public macros prefixed with `\utq`, `utqverses` environment, Latin psalmody macros `\utqdefinetonus`/`\utqtonus`/`\utqflexa`/`\flexa`/`\utqmediatio`/`\mediatio`, `tonus=`/`tonus-options=` keys, Latin `part=` values `intonatio`/`tenor`/`flexa`/`mediatio`/`terminatio` and Latin part-name labels, with no legacy aliases) was approved in its first review round with no findings. The reviewer verified all 24 removed names are undefined, confirmed `examples/chant/populus-sion.utq.tex` matches fresh `convert` output byte for byte with valid SHA-256 hashes, checked `hyperref` bookmarks and `/Alt` with `\utqsign`, visually inspected Latin part names, and ran the full suite with Nix. Not run: the container.

Part 5 of phase 2b (*custos*, elisions with `~`, and melisma extenders) was approved in its first review round with one minor finding (whitespace-only/spacer syllables like `\syl{ }{...}` drawing a floating extender), which the coordinator corrected together with a unit test. The suite passed with Nix, and the reviewer verified extensive edge cases and rendered PNGs across Bravura, Leland, EB Garamond, HarfBuzz, and Latin Modern. Not run: the container. Not checked: a printed edition. The proof is in `build/review/b5/custos-elision-extender-1.png` and `custos-elision-extender-2.png`.

Decision A70 (project name spelling `uTqueanT`, replacing `UtQueant` across documentation, comments, messages, and generated file headers) was approved in its first review round with no findings. The reviewer verified repository-wide naming boundaries, confirmed `examples/chant/populus-sion.utq.tex` matches fresh `convert` output byte for byte, checked the non-LuaLaTeX `pdflatex` error message, confirmed `\uTqueanT` is undefined, verified `convert.examine()` / `--force` / `\utqscore` behaviour with pre-A70 generated files, and ran the full suite with Nix. Not run: the container.

Part 6 of phase 2b (GABC standalone *Ps.* moved to the next note [A57], keeping the limit for other texts after a line break [A61], `r1` → `function=accent`, range `[ocba:...]` → `accent-group=`, `r` → `function=additional` via `hollow-notes=ignore|additional`, `~`/`<sp>ut</sp>` elisions, and keeping `custos=false` by default) was approved in its first review round with one minor finding (`tests/integration/convert-feed.lua` wrapping each run separately in style commands, causing italic correction differences on styled elisions such as `<i>et~in</i>`), which the coordinator corrected and covered by updating `tests/integration/gabc_psalmody.gabc` with `<i>a<sp>ut</sp>e</i>`. The reviewer verified 28 additional Lua edge cases, hostile TeX catcode environments, rendered PNGs (including regenerated `examples/chant/populus-sion.utq.tex`), and ran the full suite with Nix. The developer also checked all 435 Gregorio trial files under both `hollow-notes=ignore` and `hollow-notes=additional` (386 valid, 0 `model.lua` errors). Not run: the container. Not checked: a printed edition.

The follow-up reproducing GregorioTeX's exact undertie, overtie, and doubletie macros (`\kern-0.25em\raisebox{±1ex}{\resizebox{0.7em}{!}{$\smile$/$\frown$}}\kern-0.25em`, exposed as `\utqundertie`, `\utqovertie`, `\utqdoubletie`, `lyric-tie=undertie|overtie|doubletie` for `~`, and GABC `<sp>ut</sp>`, `<sp>ot</sp>`, `<sp>dt</sp>`) was approved in its second review round. The three findings of the first round (one blocking — `\utqundertie`/`\utqovertie`/`\utqdoubletie` outside scores in `\DocumentMetadata{tagging=on}` documents injecting `/Formula` MCIDs inside `/Span <</ActualText ...>>` and corrupting marked-content nesting and `pdftotext` extraction; and two minor — Gregorio copyright end year `2025` → `2026` and outdated "elision undertie" comments) were accepted and resolved, with a new 200-check tagged-PDF regression test (`tests/integration/tagged_ties.tex` / `tagged_ties.lua`). None was withdrawn or disputed. The full suite passed with Nix, and the reviewer verified exact TeX box metrics against GregorioTeX, `unicode-math`, `fontspec` `Color=`/`Opacity=`, coexistence with `gregoriotex`, and rendered comparison PNGs (`build/review/b5/undertie-overtie-comparison.png` and `custos-elision-extender-1.png`). Not run: the container. Not checked: real screen readers and a printed edition.

Part 1 of phase 2c (multi-page accessible chant booklet `examples/chant/chant-booklet.tex`, GABC psalmody/elision example `examples/chant/psalm-tone.gabc` + `psalm-tone.utq.tex`, updated `examples/chant/README.md`, and `tests/integration/examples.lua` / `tests/all.sh examples`) was approved in its second review round. The two findings of the first round (both important — Section 1 prose claiming phrasing slurs in `populus-sion.gabc` when phrasing slurs appear in Section 5, and four Latin paroxytones in Sections 3 and 4 placing psalmody accents on the pre-tonic syllable) were accepted and resolved; none was withdrawn or disputed. The reviewer visually inspected all 4 re-rendered PNGs (`build/review/2c1/chant-booklet-{1..4}.png`), verified direct `lualatex -no-shell-escape` compilation from `examples/chant/`, verified geometry JSON and mutation checks, and ran the full suite with Nix (`examples: 81 checks, 0 failures`). Not run: the container. Not checked: external screen readers or PDF/UA validators.

Part 2 of phase 2c (transcription guide `docs/TRANSCRIPTION.md`, user-facing known limits `docs/LIMITS.md`, cross-link in `docs/SPECIFICATION.md` section 11, and `README.md` update) was approved in its first review round with four minor findings (shortened Latin tenors in `docs/TRANSCRIPTION.md` Level 1 snippet, `--force` table row omitting `--report`, CLI path `examples/chant/populus-sion.gabc` in Section 1, and adding the wide-syllable spacing limit from section 5 of the specification to `docs/LIMITS.md`), all corrected by the coordinator. The reviewer verified every macro/option/default/CLI flag against the codebase, compiled all LaTeX snippets in LuaLaTeX (including the tagged Section 9 document), validated all Markdown links and anchors, and ran the full suite with Nix. Not run: the container.

Part 3 of phase 2c (formal performance benchmark protocol `benchmarks/protocol.sh` + `just benchmark-protocol` + memory reporting in `benchmarks/real-syllables.tex` + updated `docs/PLAN.md` Section 5, and single-font isolation tests `tests/integration/font-isolation.sh` wired into `tests/all.sh`) was approved in its first review round with three minor findings (`RUNS=00` passing the `case` guard in `benchmarks/protocol.sh`, unisolated user `TEXMFHOME` during `kpsewhich` discovery and swallowed `shadow` errors in `font-isolation.sh`, and tightening the negative-compile missing-font log pattern), all corrected by the coordinator and re-verified. The reviewer reproduced the 1-page and 50-page timings (`0.26 s/page` on 50 pages), verified `font-isolation.sh` against simulated `TEXMFLOCAL` (devcontainer layout) and real Nix `#only-bravura`/`#only-leland` shells, and ran the full suite with Nix. Not run: the container.

Part 4 of phase 2c (A2 editing-test protocol and 10-piece kit `docs/evaluations/a2-editing-tests.md`, `CHANGELOG.md`, version bump `0.0.1` → `0.1.0` in `tex/utqueant.sty` and `lua/utqueant/convert.lua`, regenerated `examples/chant/populus-sion.utq.tex` and `psalm-tone.utq.tex`, and updates to `docs/SPECIFICATION.md` and `README.md`) was approved in its second review round. Both findings of the first round (one important — Section 4.1 compilation wrapper using bare filenames under `just typeset`, where `tests/tex.sh` runs in `build/` with `examples//` ahead of `.` in `TEXINPUTS`, causing file-not-found or silent shadowing; and one minor — `(side=above)` on shorthand `\scorebar` tasks and P10 `accent-signs=true` wording) were accepted, resolved, and verified live with `just typeset` and direct `lualatex -no-shell-escape`. None was withdrawn or disputed. The reviewer also executed and compiled all 10 edited pieces plus the warm-up, verified byte-for-byte conversion and `--version`, validated all Markdown links/anchors, and ran the full suite with Nix. Not run: the container.

Part 1 of phase 3 (measured music foundation: `\utqmeter`/`\meter`/`meter=`, `\utqpartial`/`\partial`, automatic measure barlines via `fraction.lua`, SMuFL noteheads/dots/rests/flags/meters/anchors, stems, measure-scoped accidentals, logarithmic duration spacing with optical stem correction, corpus piece 08 engraving) was approved in its second review round. Both findings of the first round (one important — `split_row` in `lua/utqueant/layout.lua` not resetting post-bar `gap`/`pad` on line 2 when a `repeat-start`/`repeat-both` carries a meter change into `bar.prefix`; and one minor — stale header/status lines in `layout.lua`, `changes.lua`, `docs/SPECIFICATION.md`, and `docs/LIMITS.md`) were accepted and resolved with unit and PDF geometry regression tests. None was withdrawn or disputed. The reviewer verified 225 additional edge-case checks in Bravura and Leland, tagged PDF (`ua-2`), `custos=true`, repeat+meter breaks, ledger dots, `\time`/`\partial` macro safety, 400 DPI zoomed crops, and the full suite with Nix (`unit: 546147 checks`, `measured Bravura/Leland: 111 checks each`). Not run: the container. Proofs are in `build/review/3p1/measured-{Bravura,Leland}-1.png`.

Part 2 of phase 3 (automatic and manual beaming in pure-Lua `lua/utqueant/beam.lua`, SMuFL `beamThickness`/`beamSpacing`, `auto-beam=true|false`, `beam=none|<name>`, meter-aware and meterless grouping, slope/stem-length/wedge scoring, obstacle clearance, secondary and fractional beams, and line-break singleton handling) was approved in its second review round. All five findings of the first round (one blocking — sloped beams colliding with tall accidentals on interior/upper notes; three important — compound meters with denominator 4 breaking 16th secondary beams at `1/8`, line-break singleton flag restoration violating `line_right >= 1.0` and `custos_gap >= 1.0`, and 2-note manual beams across a sub-beat boundary breaking into opposing stubs; and one minor — interior fractional beamlet direction in `16 + 16. + 32 + 16`) were accepted and resolved with unit and PDF geometry regression tests. None was withdrawn or disputed. The reviewer verified independent probes, 400 DPI zoomed crops, tagged PDF output, and the full suite with Nix (`unit: 546446 checks`, `beams Bravura: 2129 checks`, `beams Leland: 2123 checks`, `measured Bravura/Leland: 112 checks each`, `errors: 178 errors / 37 warnings`). Not run: the container. Proofs are in `build/review/3p2/beams-{Bravura,Leland}-{1,2}.png`.

Part 3 of phase 3 (ties via `~` and `tie=false|true|above|below` across barlines and line breaks with accidental carry-over and line-break reprinting, explicit measured slurs via `\utqslur`/`\slur` and `(`/`)`, automatic vocal melisma slurs clearing beams and ties, SMuFL `tieEndpointThickness`/`tieMidpointThickness`, and two-pass cross-break side consistency) was approved in its second review round. All five findings of the first round (one blocking — `apply_break_accidental` cloning a metatable proxy column from `split_row` after `repeat-start`/`repeat-both` via `pairs()`; three important — ties above un-beamed up-stem flagged notes colliding with `flag*Up`, tight-line outgoing half-ties colliding with augmentation dots or courtesy signs, and cancelling consecutive key changes `\key{2}\key{0}` between tied notes printing a spurious sharp; and one minor — `docs/LIMITS.md:15` wording and stale proof crops) were accepted and resolved with unit and PDF geometry regression tests. None was withdrawn or disputed. The reviewer verified independent Bravura/Leland probes (including combined tight-width `b'4.~ \clef{bass}`, 8th/16th/32nd flagged ties, and tagged PDF mixing lyric and music `~`), regenerated 400 DPI zoomed crops, and the full suite with Nix (`unit: 546584 checks`, `ties_slurs Bravura/Leland: 512 checks each`, `measured: 112 each`, `beams: 2129/2123`, `errors: 208 errors / 37 warnings`). Not run: the container. Proofs are in `build/review/3p3/ties_slurs-{Bravura,Leland}-1.png`.

Part 4 of phase 3 (tuplets) was approved in the second review round. The one minor finding was accepted and resolved. The specification now explains that the digit gap scales with the numeral, and the PDF tests measure it at both sizes. No findings were withdrawn or disputed. The reviewer verified 30 unit checks, 9 error cases, a tagged PDF and 320 Bravura / 319 Leland geometry checks. Proofs are in `build/review/3p4/tuplets-{Bravura,Leland}-1.png`. All 90 groups passed with Nix (546614 unit checks). After the 300-second limit interrupted just test, the remaining 66 groups ran separately with tests/all.sh. The container was not run.

Part 5 of phase 3 (original studies 20–23, proof sheet including piece 08, regression tests and documentation) was approved in the first review round with no findings, withdrawals or disputes. The maintainer approved all six settings in `build/review/3p5/measured-review.pdf` on 2026-12-30. After interrupted runs and overlapping conversions in a review copy, a fresh isolated Nix run of `TEST_JOBS=6 just test` passed all 96 groups, including 546614 unit checks and 876 measured corpus checks. The container was not run.

Part 1 of phase 4a (shared measured timeline, corpus piece 09 on two and four staves) was approved in the second review round. The one blocking finding was accepted and resolved. Cross products overflowed when comparing some rational times, reversing the order of the last two columns in a long score with tuplets. Comparisons now use quotients and remainders, and sums and differences use a common denominator based on the least common multiple. Lua integer limits still apply. The reviewer reproduced the fix and checked 5000 fraction pairs independently. No findings were withdrawn or disputed. After interrupted runs in temporary copies, the full Nix suite passed in the workspace (`TEST_JOBS=6 just test`, 546717 unit checks, 102 timeline integration checks). The container was not run. Multi-staff engraving is still pending.

Part 2 of phase 4a (four measured staves) went through two review rounds. Both findings were accepted. The second round confirmed the centring fix but found a remaining collision with lyrics on a simultaneous local bar. The developer corrected it and the coordinator reran the reviewer’s probe. Independent reviews of the added clearance and the configurable setting approved both, including simultaneous bars. No findings were withdrawn or disputed. The maintainer approved the adjusted final bar spacing and chose 0.25 staff spaces as the default text clearance. Proofs are in `build/review/4a2/configurable/satb.pdf`. After interrupted runs, the complete suite passed with the TeX and Poppler packages from Nix (546800 unit checks and 597 four-staff PDF checks per font). The container was not run.

Part 3 of phase 4a (two voices per staff) had two review rounds. The developer accepted all four findings. The second round confirmed the reprinted accidental clearance at a crossing, the final shared clef and key on empty systems and the handling of redundant changes. It left one case open when a meter change in a departing part was printed but did not govern the continuing part's automatic bars. The developer corrected the timing before bar insertion. The coordinator reran the reviewer's probe and verified the identical bar position after three quarters in both cases. No findings were withdrawn or disputed. After interrupted runs, the full suite passed using the Nix packages (546892 unit checks, 606 two-staff and 597 four-staff PDF checks per font). The container was not run. See `build/review/4a3/paired.pdf`.

Part 4 of phase 4a (lyrics and slurs of the voices) was approved in the second review round. The developer accepted all five findings: one blocking (ties on a shared staff arched over the other voice's barlines), two important (rules without a test; marks and tuplets that ignored the other voice) and two minor (one of two simultaneous bars with different spans lost; a hyphen touching a group stroke). No findings were withdrawn or disputed. The new test group `shared_ink` fails under each mutation the reviewer tried. The full suite passed with Nix (546916 unit checks; 821 `satb_lyrics` checks per font; 678 `shared_ink` checks in Bravura and 565 in Leland), and the geometry of five earlier test documents is identical to that of `0be681e`. The container was not run. Accents and part names on shared staves have no automatic test; the reviewer only looked at them in a probe. Proofs are in `build/review/4a4/`.

The maintainer confirmed these points of part 4 on 2026-12-31:

- **[D]** A group stroke is interrupted within 0.25 staff spaces of a hyphen or extender.
- **[D]** On a shared staff, a mensurstrich declared in one voice does not hide the other voice's automatic bar, as on four staves. To hide it, declare the mensurstrich in both voices.
- With explicit sides turned inwards in both voices, simultaneous ties pass beyond the other voice's notes and look exchanged. This stays as a documented limit.

## Phase 1 is complete

Every point of its criterion in the [plan](PLAN.md) has a test in the suite; four-line staves left the criterion (A44).

## Phase 2a is complete

Its criterion in the [plan](PLAN.md) is met: both ways of using GABC are equivalent, and no event is lost without a warning. The decisions are A45 to A54 in the specification, and A55 to A57 came after it.

**The [P] rules** were confirmed on 2026-12-29 (A55 and A58 to A61). These stay [P] on purpose:

- the measures of the *quilisma*, until they are seen on paper;
- the minimum distances, the minimum around a bar and the costs of line breaks, until check V5;
- accidentals in measured music, until it is engraved;
- slurs with organ accompaniment, until it is engraved.

Decided on 2026-12-29: the short form of the *quilisma* is `\syl{a}{g' a'w b'}` (A56), and *Ps.* under a bar at the end of a line waits for phase 2b (A57).

## Phase 2b is complete

The maintainer approved this division on 2026-12-29, and the names `part`, `function` and `\psalmpart`. Each part went through the roles and got its own commit.

1. Parts of a psalm tone: `part=`, `function=`, `\psalmpart`, the space between parts and the preferred breaks. **Done** (A62, A63).
2. Long recitations and `recite-note` (`double-whole`, `breve`, `breve-wide`, `breve-wide-filled` with full-width ledger lines). **Done** (A64, A65, A66).
   - The maintainer confirmed the names and the rules of parts 1 and 2 on 2026-12-29 (A65), and the `musixlit`-based vertical proportions (`0.56` body, `0.12` stroke, full `breve` end bars) on 2026-12-29 (A66).
   - The sign in organ scores stays open for phase 4b.
3. Additional notes (epenthesis) in parentheses, optionally smaller; accent signs over a note, or over a brace for a group; optional names of the parts. **Done** (A67; section 4.1 of the [design](proposals/psalmody.md)).
4. Formula with verses: the tone once, then the other verses as text. **Done** (A68; Level 2 of the [design](proposals/psalmody.md)).
5. *Custos*, elisions with `~`, melisma extenders. **Done** (A61, A71, A72).
   - Confirmed on 2026-12-30: `custos` optional and `false` by default (A61), GregorioTeX-matching lyric elision ties (`\utqundertie`, `\utqovertie`, `\utqdoubletie`, `lyric-tie=`, A71), and *custos* vector shape/measures and `melisma-extender` defaults/measures (A72).
6. GABC: standalone *Ps.* moved to the next note (A57), limit kept for other texts after a line break (A61), `r1`/`[ocba]`/`r` (`hollow-notes=ignore|additional`, section 4.1), and `~`/`<sp>ut</sp>` elisions. **Done** (A57, A61).

**Still [P] until check V5:** the minimums between parts (3.2 and 2.5) and the costs of breaks, including inside a recited text. Printed evaluation of `bar-text-offset=flexible` (A5) is deferred past version 0.1.0.

## Phase 2c (Version 0.1.0) is complete

The maintainer approved this 4-part division on 2026-12-30 (with commit/push authorisation to `main` without creating tags or releases; `bar-text-offset=flexible` deferred past 0.1.0; A2 editing-test kit prepared for later human evaluation):

1. Multi-page chant examples (`examples/chant/chant-booklet.tex`, `psalm-tone.gabc`/`.utq.tex`, `README.md`) with automated verification (`tests/integration/examples.lua`). **Done.**
2. Transcription guide (`docs/TRANSCRIPTION.md`), user-facing known limits (`docs/LIMITS.md`), and `README.md` update. **Done.**
3. Formal performance benchmark protocol (1 and 50 pages, 5 runs each + memory use) and single-font isolation tests (Bravura-only and Leland-only). **Done.**
4. Editing-test protocol and 10-piece kit for Decision A2 (`docs/evaluations/a2-editing-tests.md`), `CHANGELOG.md`, and version bump `0.0.1` → `0.1.0`. **Done** (tagged and published as GitHub release `v0.1.0` on 2026-12-30 at the maintainer's request).

## Phase 3 (Rhythm) is complete

The maintainer approved this 5-part division on 2026-12-30 (with commit/push authorisation to `main` without tags/releases; `\utqmeter`/`\meter`/`meter=`, `\utqpartial`/`\partial`, and automatic measure barlines when a meter is active):

1. Time signatures, pickups, automatic barlines, noteheads (whole/half/black), augmentation dots, rests, stems, flags, measure-scoped accidentals, and logarithmic spacing with optical correction. **Done.**
2. Automatic and manual beaming (`lua/utqueant/beam.lua`) with slope/stem-length scoring and secondary/fractional beams. **Done.**
3. Ties (including across barlines and line breaks, with accidental carry-over) and measured slurs. **Done.**
4. Tuplets (`\utqtuplet`/`\tuplet`, exact rational scaling, numerals and sloped brackets). **Done.** The maintainer confirmed `\tuplet{3/2}{...}` (same arguments for the long form), keeping the group on one line, always showing the numeral and omitting the bracket only when a beam delimits the group exactly.
5. Measured-music corpus, visual proofs for maintainer approval, and updated documentation (`SPECIFICATION.md`, `LIMITS.md`, `README.md`). **Done.** The maintainer approved the six visual proofs on 2026-12-30.

## Phase 4a (SATB) is complete

The maintainer approved the following sequence on 2026-12-30, using the existing commands.

1. Synchronise measured voices in musical time. **Done.**
2. Engrave four staves with common line breaks. **Done.** On 2026-12-31 the maintainer approved common breaks that do not cut notes, rests or tuplets, with an error for incompatible manual breaks. The maintainer approved declaration order, at least 10 spaces between staff centres and 2 between ink extents, no brace or initial vertical line, declared bar spans and existing per-staff lyric and slur rules. The group final bar clears the last note by at least 1.2 spaces. Interrupt strokes for centred lyrics, including text on a simultaneous local bar. The maintainer chose `bar-text-padding` in `\utqsetup` and the score options for the additional space above and below the text (default 0.25 staff spaces, zero allowed).
3. Engrave two voices on each of two staves. **Done.** The maintainer chose upward stems for the first voice declared on each staff and downward stems for the second, including crossings. Separate rests vertically. Share unison heads only when pitch, alteration and duration agree. While both voices are active, require identical simultaneous clef, key and meter changes and draw each once. Share accidental memory on each staff and print the accidental again after a conflict.
4. Set lyrics and slurs for the voices. **Done.** The maintainer chose lyric blocks below each staff in voice declaration order, without duplicating text entered once. On a shared staff, automatic ties and slurs go above the first voice and below the second. Honour explicit sides and preserve the side across breaks.
5. Present the same hymn on two and four staves for visual review. **Done.** Corpus piece 24 has the content in one file for both arrangements. After seeing the first proofs on 2026-12-31 the maintainer asked for the following, each configurable in `\utqsetup` and per score, and accepted the option names. The defaults are **[D]**:
   - `system-skip=auto`: 24pt between systems of several staves, 10pt with one staff;
   - `system-sign=auto`: a brace on two staves and a bracket from four up (or `brace`, `bracket`, `none`);
   - `system-line=true`: an initial vertical line;
   - `repeat-lyrics=auto`: the lyrics repeated under every voice from four staves up. A voice with lyrics of its own receives no copy, and nothing is copied when several voices have their own;
   - `bar-text-distance=0.25`;
   - `mensurstrich-hides-bars=false`;
   - `voice-seconds=upper-left`: the upper note of a second on the left. Crossed seconds and unisons that cannot share a head keep the earlier placement.

   The maintainer also confirmed that copied lyrics bring no slurs and that the space around a score stays at 10pt. The rules still marked **[P]** in sections 2.3 and 2.4 wait for the maintainer. Tune, text, comma and syllable division of the hymn have to be compared with an edition.

   The review found six defects in all, two of them in the hymn's tests and one important in the engine (copied lyrics added slurs that nobody wrote). All were accepted and resolved or, for the text of the hymn, left to an edition; none was disputed. The last check approved with two minor points in the documents, both corrected. The full suite passed with Nix (547902 unit checks; 15719 `choir` and 546200 `hymn` checks per font), and single-voice documents are identical to those of `eefc391`. The container was not run. Proofs are in `build/review/4a5/`. The maintainer authorised the commit of this part and its push to `main`.

## Phase 4b (organ), in progress

The maintainer approved this division into seven parts on 2026-12-31. Criterion: one complete accompaniment of a chant.

1. Engrave chords: several notes on one stem, with accidentals, dots and seconds. **Done** for one voice per staff in measured music (`chord.lua`, test group `chords`, corpus piece 25). Chords in free chant (part 4) and on a staff shared by two voices (part 5) remain errors.

   The first review found one important defect (chord ties across a clef change became huge loops) and four minor ones; all were accepted and corrected. The second round approved with three minor points. The coordinator sent one back, because the new code overrode an explicit `tie=above` or `tie=below` against a **[D]** rule; the reviewer then approved. Nothing was disputed. The full suite passed with Nix (552556 unit checks), and the reviewer compared scores without chords with `1b7a058` and found them identical. The container was not run, and no engraving manual was consulted. Proofs are in `build/review/4b1/`.

   Decided on 2026-12-31 (**[D]**): three notes within a second in one chord are an error, and the *custos* before a chord shows its highest note. The other new rules stay **[P]**. Two more decisions belong to the separate task below.
2. Engrave three staves in measured music: a vocal staff and two organ staves, aligned, with the brace on the organ staves only (corpus piece 10). **Done** (`organ.lua`, test group `organ`, corpus pieces 10 and 26). The first review asked for changes: one blocking finding (a bar written in the left hand can be drawn twice), two important and four minor. All were accepted and corrected; the second round approved, with nothing disputed. The full suite passed with Nix (625726 unit checks, with 1000 random organ scores), and the reviewer found scores on one, two and four staves identical to `38378f9`. The container was not run, and no engraving manual was consulted. Proofs are in `build/review/4b2/`. On 2026-12-31 the maintainer confirmed these rules (**[D]**):
   - a division through which an organ note sounds gives no organ bar, and the log warns; two tied notes give the bar;
   - `span=group` on a bar of the voice crosses all three staves;
   - a measured or `invisible` bar written in an organ voice replaces the automatic one and applies to both organ staves;
   - different bars written in the two hands at the same instant are an error; the same bar in both is one bar. The error covers every bar that would be printed over another one, such as a division in one hand under a long bar of the other;
   - a *virgula* or *minimis* also gives a single organ bar, as A29 says. To be judged again with the complete accompaniment of part 7.
   Decided on 2026-12-31 (**[D]**): the organ staves are declared with `group=organ` in `\utqstaff`. The group brings the brace on those staves and the organ bars by default, and the initial line joins all three staves. A staff without `group=` stands alone, so scores on two and four staves do not change. Three staves without a group remain an error, whose message explains how to declare the organ.
3. Engrave chord symbols written by the author. **Done** (`symbols.lua`, test group `symbols`, corpus piece 27); the full suite passed with Nix. The first review asked for changes; all were accepted and corrected, the full suite passed again, and the second round approved with one leftover comment to remove. The size of 2.0 and that correction were then applied, the full suite passed with Nix (672958 unit checks), and the reviewer approved. The container was not run. The first round had found two important findings (an unrecognised symbol with a Unicode sharp or flat loses the sign; the room between symbols has no setting) and four minor. Sheets for the choice of the font and the cases are in `build/review/4b3/`. On 2027-01-01 the maintainer decided (**[D]**, to be marked in the specification):
   - the default font is `\sffamily`, in normal weight;
   - two symbols that would be too close move their notes apart, inside a neume too: an exception to A33 only where symbols need the room;
   - recognised symbols are printed in one normal spelling, `7M` by default; `chord-symbol-style` changes it and `written` keeps the source;
   - different symbols at one instant in two voices are an error; equal ones are printed once;
   - the default size is 2.0 staff spaces, chosen from `build/review/4b3/sizes/`.
4. Engrave free chant with organ: align the chords with chant notes that have no measured duration, and draw the organ bars (A7, A29). **Done** (`organ_chant` tests, corpus piece 28, proofs in `build/review/4b4/`). The first review asked for changes (two important findings, on missing tests and on a fixed distance, and four minor), all accepted and corrected; the second round left one defect in an error message and one mark to split, both corrected (full suite passed with Nix, 673301 unit checks); the reviewer then approved, with nothing disputed. The maintainer authorised the commit and push on 2027-01-01. The container job passed on GitHub after the push; no engraving manual was consulted. The smaller choices of the developer stay **[P]** in the specification, section 2.3.
5. Engrave several voices, ties, slurs and reciting notes on the organ staves. The maintainer chooses the reciting sign from images.
   Decided on 2026-12-31 (**[D]**): `<c' e'~ g'>4` ties only that note, and `<c' e' g'>4~` ties the notes common to the next chord, as in LilyPond.
   Decided on 2027-01-01 from the images and the proposal in `build/review/4b5/` (`proposal.md`, not in the repository) (**[D]**; the smaller details of the proposal start as **[P]**):
   - the organ under a recitation keeps its white heads; `organ-recite-note=white` (default) or `whole` chooses the sign. The author writes nothing on the organ note;
   - when the harmony changes during a recitation, `\here{h1}` (long form `\utqhere`) marks the place in the text and prints nothing, and the organ note names it with `at=h1`. The heads stand under the marked letter, all white;
   - a recited text that goes on to the next line repeats the organ chord there, tied, by itself. This is the only exception to the rule that a line never ends inside an organ note;
   - several organ notes over an ordinary chant note are fractions, `c'*1/2`, which must complete that note;
   - two voices on an organ staff in free chant have no stems: the colour of each note and the side of the ties tell them apart. Two voices of one colour may look like a chord;
   - a second between two such voices has the lower note on the left, as in a chord. This is an exception to `voice-seconds`, which still holds in measured music;
   - `s*5` is a silence in free chant that counts and prints nothing;
   - in measured music, each voice of a shared staff may have chords, also in SATB on two staves;
   - a tie of one note whose next chord lacks that note is an error, and so is a final `~` without a common note.
   Decided on 2027-01-01 for step 5a (**[D]**):
   - `~` inside and after one chord is an error; `tie=above` and `tie=below` mean `~` after the chord and cannot be combined with one inside it;
   - each tie has the side it would have if the whole chord were tied, and only the tied notes lose their accidental;
   - a final `~` ties the notes in common, without a warning about the others;
   - the automatic slur of a syllable is drawn together with ties of some notes only;
   - where a chord has two alterations of one step and one is tied, both show their sign, an exception to the rule on tied notes.
   Five steps, each with its own review and commit: 5a ties of some notes of a chord; 5b two voices on an organ staff in measured music, then with chords; 5c two voices in free chant; 5d the option of the sign, and recited texts over several lines; 5e several organ notes over one chant note.
6. Generate chord symbols automatically from the harmony in the staves.
7. Present one complete accompaniment, with chord symbols, for visual review. The maintainer chooses the chant and says whether the harmony is written for the corpus.
   On 2027-01-01 the maintainer chose the introit *Ad te levavi* (first Sunday of Advent), as published in the *Nova Organi Harmonia* (**[D]**): pages 3 and 4 of the first volume, images 10 and 11 of the [scan](references/nova-organi-harmonia.md), with psalm verse and *Gloria Patri*. What the coordinator saw there:
   - the edition has two staves. The melody is the upper voice of the right hand, with its neumatic slurs, a *quilisma*, small liquescent notes and *mora* dots; a second voice is below it, and two voices are in the left hand. So steps 5c and 5e need two voices in free chant, and a neumatic group or a *quilisma* on an organ staff is an error today;
   - a black and a white head on one pitch stand side by side, and so do two white heads on one pitch;
   - a slanted line shows a voice that moves into the other staff or into a unison.

   Decided by the maintainer on 2027-01-01 (**[D]**):
   - **rights:** the harmony of the edition is of the 1940s and may still be protected. The coordinator first proposed to keep its transcription out of the repository; informed of this, the maintainer decided that **the transcription goes into the repository, with credit to the authors**, and takes the risk of a complaint. The page names no author, so the credit goes to the edition and to the teachers of the Lemmens Institute under Jules Van Nuffel, without attributing the piece to one of them. The transcription stays in a file of its own, with a note that the licence of the project does not cover the harmony, so that it is easy to remove. The scan and its images stay out. The file is left out of the CTAN package, as the maintainer decided on the same day;
   - **layout:** three staves, with the melody on the vocal staff and also in the right hand, as the organist reads it in the edition. So step 5c must allow neumatic groups with their slurs, and the *quilisma*, in an organ voice. Two staves as in the edition are left for a later version.

   **[D]** For step 5c the maintainer chose a slanted line when a voice changes staff and two white heads side by side on one pitch. This supersedes the earlier proposal to share a white head in free chant. The decision on the line does not cover a move into a unison on the same staff.

Decided by the maintainer on 2026-12-31 for the accompaniment of chant and psalmody (parts 4 and 5), after the model of the *Nova Organi Harmonia*: the organ is written basically with white and black heads, white for sustained notes and black for quick movement. Approved on the same day (**[D]**, for `mode=free` with an organ; measured scores do not change):

- the heads of the organ have no stems;
- the colour is automatic: white when the note or chord lasts through more than one chant note, black otherwise. An explicit choice prevails;
- one option for the slurs of the organ staves, off by default, and one for their ties, on by default. Turning the ties off changes what is played, so the documentation must say so. The slurs of the chant are not affected.

The colour assumes that each organ note begins with a chant note and lasts until the next one of its voice. On 2027-01-01 the maintainer accepted the count as the main form and `at=` as the alternative (**[D]**). The maintainer confirmed the other points of the proposal on the same day, after part 4 was engraved:

- an organ note in `mode=free` is followed by the number of chant notes that it covers, `<a d' f'>*3`; without a number it covers one (**[D]**);
- alternatively `at=n7` names the chant note, by its id, where the organ note begins (**[D]**);
- a division of the chant must be the end of an organ note, or the log warns, so that a wrong count is found near its place; a total that differs from the chant is an error;
- a reciting note counts as one (**[D]**, settled by the decision on its colour below); several organ notes over one chant note belong to part 5;
- `head=white` or `head=black` prevails over the automatic colour;
- the options are `organ-slurs=false` and `organ-ties=true`.

Decided by the maintainer on 2027-01-01, after seeing the proofs of part 4 (**[D]**):

- an organ note that covers a reciting note is white automatically, though the reciting note still counts as one;
- accidentals of the organ in free chant follow the chant rule: each note shows its own sign;
- organ chords may move the notes of a neumatic group apart, only where they need the room (an exception to A33, as for chord symbols);
- a rest of the organ held through a division suppresses the organ bar, with a warning; two rests give the bar;
- a tied note does not repeat its accidental, except at the beginning of a line, after a change of key and with `organ-ties=false`;
- each of two tied notes has the colour of its own number;
- a rest over several chant notes is a half rest, over one a quarter rest, also under a reciting note;
- a line never ends inside an organ note, so a long one is divided with a tie;
- the default distances are 0.5 between organ notes and 1.2 for the tie of a single note.

Left for later, as the coordinator proposed: the text of a reciting note does not continue on the next line above an organ (part 5); `at=` needs an `id`, and `\syl` gives none to its notes (a separate task after part 4).

Rules approved for chord symbols (every value is a configurable default):

- Written by the author with `\chord{G7}`, which goes before a note and applies to the next one of the voice, or with the long form `\utqchord[note=s1]{G7}`, which names the note. Source with letters, `#` and `b` (`F#m`, `Bb7M`, `Am7/C`), printed with the sharps and flats of the music font. A symbol that the package does not recognise is printed as written, with a warning in the log. `\chord{N.C.}` marks a passage without harmony.
- Letter names (`C`, `Dm`, `G7`, `F7M`) above the highest staff of the system; other forms, such as `Fmaj7`, are configurable.
- A font of their own, independent of the text and sans serif, as in LilyPond. Proposed, to be confirmed with images in part 3: `\sffamily` of the document by default, options for font and size, accidentals from the music font.
- Automatic generation is off by default, and a symbol written by the author always prevails.
- It considers the notes sounding together, held ones included, and their spelling. A bass other than the root gives a slash symbol (`D/F#`).
- When the same notes allow two or more symbols, the function of the chord in the phrase decides (the maintainer revised the earlier rule of the simplest symbol on 2026-12-31). The maintainer approved this method; its weights are to be judged in part 6 with examples: compare whole sequences of candidates over a phrase, weighing the cadence, the motion of the roots, the key and the bass; between readings of equal function take the simplest (no slash, fewest added or altered notes, shortest symbol). Phrases end at divisions, double and final bars. An option sets the kind of analysis: modal chant has weights of its own, with the cadence on the *finalis* and no dominant assumed. The log lists the places where two readings were nearly equal.
- A symbol is repeated only when the chord changes. Notes that form no known chord give no symbol and a warning in the log.
- One option sets the rhythm of the analysis (every attack, beat or measure) and another the staves it reads.

ABC input (phase 4c) can reuse the authored symbols.

The maintainer authorised one commit for part 1 and one for part 2, and their push to `main`, once the reviewer approves each and the suite passes. After the push of part 1, start part 2. On the same day the maintainer also authorised the commit and push of part 3, on the same conditions; its font is to be chosen from images first. Commits of parts 5 to 7 still need authorisation.

## Remote repository

Created on 2026-12-27 at the maintainer's request, before the end of phase 1: <https://github.com/lbssousa/utqueant>, with the branch `main`. The maintainer made it **public** on the same day. The maintainer authorised pushing `main` after each commit that the reviewer approved. Nothing else is published without asking.
**Automatic tests:** `.github/workflows/tests.yml` runs the suite with Nix and in the container on every push to `main` and every pull request, and an ARM job that may fail. Approved in one review round, with two minor findings corrected. Look at the runs with `gh run list`. The first run passed in all three jobs, ARM included, in less than 3 minutes.

## Moving to another computer

The work moved again after phase 2a, on 2026-12-29. For another move, the repository is cloned from the remote. The files that are not in it, listed at the end, are in an archive with instructions in Portuguese, in a folder `utqueant-transfer` that the maintainer copies by hand. On a computer without Nix the suite runs in the container, as the README explains.

## Queue

1. **Phase 4b (organ):** part 5 of phase 4b above (several voices, ties, slurs and reciting notes on organ staves). The maintainer accepted the proposal on 2027-01-01 (see the decisions of part 5 above). Step 5a, ties of some notes of a chord, is **done** (corpus pieces 29 and 30, proofs in `build/review/4b5a/`) and the first review asked for changes (marks wider than the decisions, and missing tests; no wrong engraving), all accepted and corrected; the second round approved, with nothing disputed, after one sentence of the specification was made exact. The full suite passed with Nix (674415 unit checks). The container job passed on GitHub after the push; no engraving manual was consulted.
2. **Human evaluations (when convenient):** editing tests for Decision A2 ([`docs/evaluations/a2-editing-tests.md`](evaluations/a2-editing-tests.md)), printed evaluation A5 (`bar-text-offset=flexible`), and editorial checks V1–V5.
3. **Version 0.2.0, at the end of phase 4b**, decided by the maintainer on 2027-01-01 (**[D]**). Before it, correct issues #2 (`\href` in a syllable) and #3 (bars at line ends), and add a test of the *tonus peregrinus* (#7); none touches the organ, so they can come between two steps of part 5. After part 7: write its entry in `CHANGELOG.md` (rhythm, SATB and organ), update the version number in `tex/utqueant.sty` and `lua/utqueant/convert.lua` with the files that carry it, and review the README and `docs/LIMITS.md`. The tag and the GitHub release need the maintainer's command.
4. **Releases 0.2.0 to 1.0** follow [`docs/proposals/releases.md`](proposals/releases.md) (**[D]**, 2027-01-01). After 0.2.0 comes 0.3.0: relative octaves, centred lyric blocks, ids for the notes of `\syl`, and what two kinds of real booklets need (see "What real booklets need").
5. Later phases are in the specification, section 7 (4b Organ, then relative octaves and centred lyric blocks as described below, 4c ABC input [A73], 4d square notation as described below, 4e what remains of the open issues, 4f the review of fixed values ([plan](proposals/configurable-values.md)), 5 Version 1.0, and after it the triple notation and phases 7 to 11). The plan for the open issues (19, after #4 and #5 were closed), with what is missing in each, is in [`docs/proposals/open-issues.md`](proposals/open-issues.md) (**[D]**, 2027-01-01). Issues are closed or edited only at the maintainer's command.

## Separate task, between parts 2 and 3 of phase 4b: accidentals, ties and measures, done

Decided by the maintainer on 2026-12-31 (**[D]**):

1. The accidental of a single note keeps clear of its ledger line, as in chords.
2. Accidentals an octave apart in a chord share a column when that needs no extra column.
3. Automatic ties of single notes across a clef change follow the rule of chords, instead of reaching up to 12.6 spaces. An explicit side is still always honoured.

4. With a meter, a chant division inside a measure no longer restarts the measure count of its voice, as the specification already says ("A chant division does not count measures").

All four are implemented, the full suite passed with Nix. The first review asked for changes; all were accepted and corrected, the full suite passed again, and the second round approved with two minor findings. Both are corrected and the full suite passed again, and the third review confirmed them together with the decisions below (the findings: an `invisible` bar in the organ under a measured bar of the voice inside a measure, and the depth of ties given in the documents). The first round had found: one blocking finding (a bar written in the organ under a division inside a measure puts the measures of the staves out of step), one important (some automatic ties of single notes cross the ledger line of their own note) and three minor. Sheets before and after are in `build/review/acc/`.
Decided by the maintainer on 2026-12-31 (**[D]**), the first, fourth and fifth implemented, with the full suite passing:

- after a *maior* or *finalis* inside a measure, an accidental still in force is printed again as a reminder;
- in a chord, accidentals of the same note name in any octave may share a column, different signs too;
- S-shaped ties of chords across a clef change stay as they are;
- two accidentals of different widths on a shared staff no longer overlap;
- after a measured bar of the voice with `span=mensurstrich` inside a measure, the organ follows the count of the voice, without a printed bar.

The third review approved, with nothing disputed: the full suite passed with Nix, and 1200 random scores agreed with an independent model of the reminders. Its three minor findings, one missing test and two points in the documents, are corrected; the engine did not change after the full suite, and the `unit` group passed again. On 2027-01-01 the maintainer confirmed six details (**[D]**; the developer of part 3 changes their marks in section 2.3, to go with the commit of part 3):

- the reminder is a plain sign without parentheses, once per step at its own octave, a natural against the signature included;
- a note tied over the division gets none, and the next untied one does;
- on a shared staff, a division in either voice counts for both;
- `maior-dotted` also gives the reminder;
- with `span=group` it also appears on the other staves;
- under a bar of the voice with `span=mensurstrich` inside a measure, the accidentals of the organ end.

 The maintainer authorised the commit and push on 2027-01-01.

Points 1, 3 and 4 change scores that exist today, so the task has its own review and commit, with images before and after for the maintainer. The maintainer authorised its commit and push to `main`, once the reviewer approves it and the suite passes.

## Issues #2, #3 and #7, corrected

Decided by the maintainer on 2027-01-01 (**[D]**):

- a recited text may break inside a link, with a link area on each line, although scores with a link on part of a long recited text can then get other line breaks;
- after an ordinary note, the rule for bars after a recited text holds only if the text goes beyond that note; otherwise the bar stays between the heads, at least 1.0 from the text;
- at the end of a line, the staff can go on a little after the last bar when a wide mark or text reaches the margin, to keep the 1.0 of section 3.3.

Four reviews, the last of which approved. They found two crashes in scores with an organ, which came from combinations of bars that nobody had listed, so a sweep of such combinations is now part of the unit tests. The full suite passed with Nix. Proofs are in `build/review/issues/`.

In free chant with an organ, on a narrow line that one recited text almost fills, some scores now stop because the line is too narrow. Before, a bar stood over the text or nearer to it than 1.0. The message says how to divide the text or the organ note.

On 2027-01-01 the maintainer authorised the commit of the corrections and of the planning documents, the push to `main` and the closing of the three issues, once the reviewer approves and the full suite passes.

## More room between notes and bars in measured music, done

On 2027-01-01 the maintainer reported, from real booklets, that some notes stand too near the barlines, so that a bar can be taken for a stem. The minimum distance between notes and bars is to be reviewed. The maintainer placed this task before step 5b (**[D]**). The values were chosen from proofs; see below.

Measured by the coordinator at `e7a9a85`, in five scores of those booklets (17 pt, Bravura), in staff spaces from ink to ink:

- before a bar: 0.51 after a flag, 0.96 after a ledger line, 1.36 after the stem of an eighth note; the median of 88 bars is 2.4;
- after a bar: 1.4 at least; the median of 76 bars is 2.1.

All of the smallest distances are on lines that are not stretched: the last line of a score, or its only one. So the preferred distances are too small there, and not only the minimum ones. They are `measured_bar_before_min`, `measured_bar_before_scale`, `measured_bar_after` and `bar_pad` in `lua/utqueant/layout.lua` (specification, section 5, **[P]**; check V5). The task should bring proofs with several values, count flags and ledger lines as ink before a bar, and make the values configurable. It changes the spacing of every measured score.

The proposal and the proofs are in `build/review/barroom/` (three sets of values; the prototype is `prototype.diff`, not ready for review). On 2027-01-01 the maintainer decided (**[D]**):

- **Set B:** at least 1.25 on both sides of a bar; preferred before it `max(2.0, 0.75 g)`, where `g` is the gap of the duration; preferred after it 2.0. Flags, dots, accidentals and ledger lines count as part of the note.
- Three options: `bar-note-separation` (1.25), `bar-distance-before` (2.0) and `bar-distance-after` (2.0). The ratio 0.75 stays internal.
- An accidental after a bar keeps the same minimum as a note.
- Free chant, and the organ under it, stay as they are.
- A line break under a tie is to cost more, so that no tied note is left alone on a line: a **separate task, after this one**.

On the same day the maintainer authorised the commit and the push of this task, without the separate one, once the reviewer approves it and the full suite passes. The reviewer approved in the second round, and the suite passed with Nix.

On 2027-01-02 the maintainer decided (**[D]**) that the general rule replaces the older fixed 1.2 before a group `final` on four staves (section 2.3), and that the next task, line breaks under a tie, also reviews the limit of 2.4 for a tie cut at the end of a line. With the new distances such a tie reaches its bar less often.

## Two voices with single notes on one staff (step 5b, first part)

Approved by the reviewer in the second round on 2027-01-02; the maintainer authorised the commit and the push on the same day. The full suite passed with Nix on the final tree. In measured music: two voices on either organ staff or on both, and two voices on the staff of a score with one staff, with chord symbols, lyrics and curves of each voice (specification, sections 2.3 and 8.9). Scores that were valid before are identical. Proofs: `build/review/5b/`. Chords in a voice of a shared staff are the second part.

On 2027-01-02 the maintainer accepted (**[D]**): no sign or line at the start of a system on one staff; `span=` makes no difference there, except that a mensurstrich replaces the automatic bar only in its own voice; a bar written in one voice of an organ staff is that of the staff, and two different ones are an error; `repeat-lyrics=auto` copies nothing on one staff; chord symbols of both voices in one row.

Two older points, found by this step, are to be corrected together in a small task right after the chords (**[D]**): in SATB on two and four staves, a wide bar that only some voices have touches, or stands too near, a change that follows it (`docs/LIMITS.md` has the workaround: the same bar in all the voices); and different bars in two voices of a hymn or of a shared SATB staff are drawn one over the other, and are to be an error.

## Chords in the voices of a shared staff (step 5b, second part)

Approved by the reviewer in the second round on 2027-01-02; the maintainer authorised the commit and the push on the same day. The full suite passed with Nix for the developer and for the reviewer (712070 unit checks); only documents changed after it. In measured music each voice of an organ staff, of a hymn on one staff and of SATB on two staves can have chords (specification, section 2.3). Scores that were valid before are identical. No new engraving value was needed. Proofs: `build/review/5b2/`.

The first round had one blocking finding (two different signs on one step could stand in the wrong order), one on marks of decisions and two minor ones; all were accepted and corrected. The second round added one minor point, written in `docs/LIMITS.md`: the parentheses of an additional note can touch a whole note a third above, also in a chord. `shared_staff_random.lua` fails for that reason at seed 31171, outside the default seeds. Not checked: the container, paper, an engraving manual, tagged PDF with these chords.

On 2027-01-02 the maintainer accepted (**[D]**): one head only for the nearest note of both voices, with equal durations; the chord of the downward voice stays and the other moves right as a whole; accidentals of both voices together, one sign for equal notes, different signs in the order of the heads; one column of dots, and dots of its own for a chord that moved; ties on the side of the voice, clear of the other; three notes within a second only from both voices together; an additional note in parentheses never shares a head with a note of a chord.

The maintainer also accepted that two older faults are corrected in the small task that follows, with the two corrections of bars above, although some valid scores change:

- a chord of one voice with two alterations of one step can have their signs in the opposite order of the heads (`<g' gis' bis'>`);
- where two single notes begin together and one is an additional note in parentheses, a unison can lose a head or show its accidental twice, and the parentheses can touch the other note. They can also touch a whole note of a chord a third above.

## Line breaks under a tie

Done and approved by the reviewer in the second round on 2027-01-02; the maintainer authorised the commit and the push on the same day. The full suite passed with Nix for the developer and for the reviewer. Measured music only (specification, sections 5 and 8.8; proofs in `build/review/tiebreak/`, made before the corrections of the first round):

- a break that cuts a tie costs 100 more (`break_tie`);
- a line that begins with a cut tie and on which no note begins costs 2500 more (`tie_alone`), half of a break inside a measure. So the note still stays alone if the other choice is to divide a measure, to ask for a very loose line (about 6 times its preferred distances), or if the author breaks there;
- a cut tie goes on to the bar if it is then at most 6 long (`cut_tie_reach`, 2.4 before), also on an organ under free chant;
- free chant has neither cost.

On 2027-01-02 the maintainer accepted (**[D]**) the two costs, measures that stay whole, what counts as alone on several staves, the limit of 6, free chant without costs, and no options for the author: the three values stay internal, for the later review of fixed values.

The same change corrects an older fault, to be named in the commit message: with `custos=true`, the automatic *custos* was missing when the first note after a repeat had its accidental reprinted and was the last of its line.

## What real booklets need

On 2027-01-01 the maintainer approved a plan (**[D]**) so that two real booklets of Vespers, partly engraved with LilyPond, can be engraved with uTqueanT alone. The coordinator tried each element at `e7a9a85` and compared the scores with the printed originals. Three things are missing:

1. **Two voices on the staff of a score with one staff**, with chord symbols above, one text, and slurs of each voice. Today: "only one voice can be engraved at present". It joins step 5b (release 0.2.0), because the problem is that of two voices on an organ staff.
2. **Psalm tones without a text** (release 0.3.0): a rest in `mode=free` (today an error), and `†` and `*` above the staff at the end of a part. An option puts these signs above; below stays the default. This is an exception to the rule that they are always texts of the lyrics (specification, section 3.2).
3. **Signs of return** (release 0.3.0): a *segno* over a note inside a measure, *Fine*, *Dal segno* and *D.C. al Fine* beside the bars, and *coda*.

Chord symbols over reciting notes without a text already work, and so does a line break between the parts of a tone. No filled square sign is needed: the originals have the double whole note, the default of `recite-note`.

The scores of the booklets have living or recent authors: tests use music written for them, and nothing of the booklets enters the repository. At the end of 0.3.0 the coordinator engraves a copy of the booklets with uTqueanT alone; the maintainer's own files change only if asked.

The known limits and the specification (sections 7 and 11) name release 0.3.0 for the signs of return.

On 2027-01-02 the maintainer approved a second plan (**[D]**), so that a booklet of the Mass can be engraved with uTqueanT alone too. Two of its scores are not transcribed yet, a song with a refrain and a *Gloria* for four voices. The coordinator tried parts of both at `83953e7` with the first part of step 5b. SATB with chord symbols, `C`, a bracket, repeats, a first pickup and elisions work. Missing, all for release 0.3.0, which grows from 5 to 8 steps:

1. **Volta brackets**, with a line and a number above the staff, and **a pickup in the middle of a score**: after a double bar inside a measure, the next note counts as the beginning of a measure, so the bars and beams after it are wrong. One step, right after the signs of return.
2. **Fermatas on notes**, above and below the staff, one for each voice (today only bars have marks), **a tempo mark** with a note and a number, and the chord symbol `A4`, which is printed with a warning today. One step.
3. **Recitation in measured music for four voices:** a breve with a duration, and a measure of free length whose meter is not printed. Today the breve is an error and the change of meter is printed. One step, right after the psalm tones without a text.

Decided with it: bar numbers stay in release 0.6.0; `ø` is still printed as `m7(b5)` by default, and `chord-symbol-style=written` keeps the written form. At the end of 0.3.0 the coordinator engraves a copy of this booklet too, and compares it with the originals. The rules above on authors and on the maintainer's files hold for it.

## Staff as large as that of GregorioTeX

Decided by the maintainer on 2027-01-02 (**[D]**): a test document has a Gregorian score engraved by GregorioTeX and its transcription by uTqueanT on one page. The default staff of uTqueanT (total height and thickness of the lines) is adjusted to agree with GregorioTeX for the same scale factor.

Measured by the coordinator with GregorioTeX 6.1.0 and Bravura (`build/review/staffsize/`, from a prototype outside the tree):

| | GregorioTeX, factor 17 (default) | uTqueanT today | For the same height and lines |
|---|---|---|---|
| Height, between the centres of the outer lines | 24.51pt (four lines) | 18pt (five lines) | `staff-size` of 24.51pt |
| Thickness of a line | 0.389pt | 0.585pt (0.13 spaces, from the font) | 0.0635 spaces |
| Distance between two lines | 8.17pt | 4.5pt | 6.13pt |

Both grow in proportion to the factor in GregorioTeX, so a factor `f` is a `staff-size` of `f * 1.442pt`. The thickness of the lines has no option yet. Nothing is implemented.

On the same day the maintainer accepted (**[D]**):

- the default height is that of GregorioTeX at factor 17, 24.51pt, for every score;
- a new option `staff-line-thickness`, which follows the size of the staff. At the default size a line is 0.389pt thick;
- ledger lines become thinner in the same proportion. Stems and bars keep the design of the font;
- a new option `staff-factor` with the scale of GregorioTeX: `staff-factor=17` gives the height that factor 17 has there;
- the comparison joins the suite, and measures both staves in the PDF;
- the task comes after step 5b and the broken slurs, in release 0.2.0, with a commit of its own, because it changes almost every score.

## A new drawing of the *quilisma*

Decided by the maintainer on 2027-01-02 (**[D]**): the *quilisma* is to look more like a small handwritten w, inspired by the signs of the notation of St. Gall in the fonts gregall (GregorioTeX) and grehartker (GitHub). This replaces the zigzag of A54; the rest of section 2.3 of the specification stays.

The outline must be our own. gregall has the SIL Open Font License, and the tracings of grehartker do not allow commercial use, so no outline of either font enters the project. The coordinator looked at both and drew three candidates with a pen of variable width (`build/review/quilisma/`; the script is `cand.py`): A, two bowls; B, two bowls and a rising stroke; C, three bowls and a rising stroke. Nothing is implemented.

On the same day the maintainer decided (**[D]**):

- C is the default, and an option of the score and of `\utqsetup` chooses B. Its name is still to be proposed (**[P]**);
- the outline must be smooth, without the corners that the candidates still have where the bowls meet and along the curves;
- the strokes become a little heavier, because beside the heads the candidates look light at 18pt. The maintainer sees the final version;
- the zigzag disappears, without an option for it. The input (`w` and `shape=quilisma`) does not change;
- the task comes with the staff of GregorioTeX, after it and in a commit of its own, so that the weight is chosen at the final size of the staff.

## A new drawing of the wide breve

Decided by the maintainer on 2027-01-02 (**[D]**), after a comparison with traditional breves: in `recite-note=breve-wide` the rectangle is as high as the distance between two staff lines, as it was before 0.7 and 0.56 (A65, A66), and its horizontal strokes are thicker than the staff lines, so that a breve on a line is easily told apart from the staff.

Measured by the coordinator, in staff spaces (`build/review/breve/`, from a prototype outside the tree). No printed edition was compared, and a search of the web found no rule.

| Square breve | Height, outer edges | Horizontal strokes |
|---|---|---|
| Bravura | 1.0 | 0.30 |
| Leland | 1.12 | 0.27 |
| LilyPond (Emmentaler, mensural and neomensural) | 1.1 | 0.35 |
| uTqueanT today | 0.56 | 0.12 (a staff line has 0.13) |

Candidates, with the lines of GregorioTeX (0.0635): 1, height 1.0 between the outer edges and strokes of 0.20; 2, the same with 0.25; 3, height 1.0 between the middles of the strokes, as a staff is measured, and strokes of 0.25. Nothing is implemented.

On the same day the maintainer accepted (**[D]**): candidate 3; `breve-wide-filled` stays as it is; the task comes with the staff of GregorioTeX and the *quilisma*, after them and in a commit of its own.

## Slurs that only some stanzas sing

Decided by the maintainer on 2027-01-02 (**[D]**): with several stanzas, where a slur joins two notes that one stanza sings on a single syllable and another stanza on two syllables, one for each note, the slur is drawn broken (dotted or dashed). Today it is solid.

On the same day the maintainer accepted (**[D]**):

- the package compares the stanzas by itself. The slur stays solid where every stanza that sings there has one syllable; a stanza without text there does not count;
- dashed by default, with an option for dotted or solid;
- an option of `\utqslur` changes the stroke of one slur;
- a tie follows the same rule, where one stanza holds the note and another repeats it on a new syllable;
- for a melisma of three notes against a division of 2+1, draw one arc, solid between the first two notes and broken between the last two (proof C);
- measured music only. In free chant a neumatic group that a syllable of any stanza divides stays an error (specification, section 2.3); to accept it would be a task of its own, because it changes the spacing of the groups;
- the task comes right after step 5b, in release 0.2.0.

**[D]** For 2+1 against 1+2, draw two separate arcs, one from note 1 to 2 and one from note 2 to 3, both dashed by default (proof B).

**[D]** Apply C whenever one syllable spans the full group of three or more notes and another stanza divides it. Keep one arc and choose the stroke for each successive pair of notes. The score option is `stanza-slur=dashed|dotted|solid`. For one `\utqslur`, use `stroke=auto|solid|dashed|dotted`. With `auto`, follow the stanza comparison. See section 2.3. Implementation is pending.

## Future lyrics: a block with fewer lines, centred

Decided by the maintainer on 2027-01-01 (**[D]**): with several stanzas, where a block of text has fewer lines than the others, such as a refrain common to all stanzas, offer an option that centres it vertically in relation to the largest block of stanzas. Today each stanza has a fixed baseline across the system (specification, section 4), so a refrain in the first stanza stands on the first line.

Accepted by the maintainer on the same day (**[D]**):

- the option is `lyric-block-align`, with `top` (as today, the default) or `center`;
- a block is delimited automatically, at the bars where the number of stanzas that sing changes, so that one missing syllable never makes a block; an explicit form serves a refrain that begins elsewhere (its syntax is still to be proposed);
- it is a separate task after phase 4b, beside relative octaves and before phase 4c.

## Future input: relative octaves

On 2026-12-31 the maintainer decided that the project will have a mechanism like LilyPond's `\relative`, so that octave marks need not be repeated on every note. It comes between phases 4b and 4c. Absolute octaves remain valid. Proposed: the rules of LilyPond (nearest octave to the previous note, accidentals ignored; in a chord, the first note follows the first of the previous chord), an optional mode, and a model that keeps only absolute pitches. The syntax is not decided: bring the maintainer a proposal first, for the shorthand and the long commands.

## Future notation: square chant above an organ

On 2027-01-01 the maintainer approved the plan in [`docs/proposals/gregorian-notation.md`](proposals/gregorian-notation.md) (**[D]**): uTqueanT draws the square notation itself, with the fonts of the Gregorio project, as phase 4d, after ABC input and before version 1.0; the adiastematic neumes of the triple notation come after 1.0. This replaces the integration with GregorioTeX of phase 6 (A37, A44). It begins with a prototype of one system for the maintainer to approve, and no code starts before phase 4c is complete.

The specification (sections 7 and 10, A37, A44), `docs/PLAN.md`, `docs/LIMITS.md` and `README.md` describe this order.

## Future engraving settings

The maintainer requested configurable engraving dimensions on 2026-12-31. See the [inventory](proposals/engraving-dimensions.md) before adding settings. On 2027-01-01 they made it phase 4f, after 4e and before version 1.0, with the plan in [`docs/proposals/configurable-values.md`](proposals/configurable-values.md) (**[D]**): all the code is surveyed, each value is classified as configurable, advanced or fixed with a reason, and the present values stay the defaults. Until then, every new step makes its values configurable or records them in the inventory, and the reviewer checks it: say so in each task. The second review approved the inventory after corrections to the custos head width and the conditions for tie clearance after dots. Neither finding was withdrawn or disputed.

## Known limits, not scheduled

- A slur is a single arch, so wide leaps inside a long melisma, or a full bar beside high notes, can make it deep or lopsided.
- With other random seeds, the unit test of single slurs can draw notes closer than the layout ever sets them, and fail.
- A long melisma without `/` in a narrow column can leave one very loose line (corpus piece 05 at 50 mm).
- In narrow columns, a single syllable can be left alone on the last line. To be looked at when the costs of line breaks are calibrated.
- Two bars in a row share the minimum distance of the notes of a group.
- The costs of line breaks, the minimum distances and the room around bars are initial values (check V5).
- Not checked: the devcontainer opened in an editor. ARM is checked only by the automatic tests on GitHub.
- The melody of corpus piece 01 was written from memory and has to be compared with an edition.

## Local files outside the repository

They exist only on the maintainer's computer and may be missing:

- `build/review/`: trial scores and images of the reviews (ignored by Git).
- `build/gabc-trial/files/`: 435 GABC files of the public repositories `gregorio` and `gregorio-test` of the Gregorio project, for trials.
- `build/trials-2a/`: the scripts and small sources of the trials of phase 2a, without their results.
- The folder `utqueant-docs-pt`, next to this repository: the first plans in Portuguese and, in `medicoes/noh/`, the scripts that measured the model edition. The scans can be downloaded again from the address in the [reference document](references/nova-organi-harmonia.md).
