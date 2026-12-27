# Project status and handover

> **Updated:** 2026-12-27, during phase 1. Update this file at the end of every step, and before stopping for any reason.
> It lets another session, with any AI tool, continue the work. The [specification](SPECIFICATION.md) has the rules and decisions; this file only says where the work stands.

## How to resume

1. Read [`AGENTS.md`](../AGENTS.md), [`CONTRIBUTING.md`](../CONTRIBUTING.md) and the [review process](AI_DEVELOPMENT.md).
2. Run `git log --oneline` and `git status`. **Do not discard uncommitted work:** it belongs to the step in progress.
3. Run `just test`.
4. Continue with the step in progress, or with the first item of the queue. Agents of an earlier session cannot be resumed: start new ones with the role files.

## Working agreements with the maintainer

- Chat in Brazilian Portuguese; every string in the project in English.
- One local commit for each part that the reviewer approves. The maintainer has authorised these commits for phase 1. Nothing is pushed or published, and there is no remote.
- Design choices belong to the maintainer. New rules start as **[P]** and become **[D]** when confirmed. When a choice is visual, show images.
- If the usage limit comes near, stop the tasks and update this file.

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
| "Add repeat bars" | Repeat bars (A40), with variants at line breaks, `affinity` and `ink-center`; corpus piece 13 |

## Review notes

The second and final review of A38 approved the change. All the numbered findings of the first round were checked again after the commit: each is fixed, and its test fails when the code is broken. The suite passes with Nix and in the container.

The maintainer chose 1B and 2B in `build/review/a38-small-divisions.png`. The second review approved A39. Both findings were fixed and verified in the PDF, including invisible bars and custom bars derived from the three divisions. No findings were withdrawn or disputed. The full suite passed in Nix and in the devcontainer. The reviewer reran the unit tests separately after an interrupted run. The new proof is in `build/review/a39.png`.

A40 had two review rounds and a check of the last change of a rule, which the reviewer approved. No findings were withdrawn or disputed. The suite passed with Nix and in the container. Rules that no image showed are still [P] in section 3.3.

## In progress

Nothing is half done at this commit. If `git status` shows changes, they belong to the first item of the queue.

## Planned: move to another computer

The maintainer asked on 2026-12-27 to prepare the move. The maintainer chose the **end of phase 1** for it, with a clean tree and before phase 2a starts:

1. Run the full suite, commit, and move the facts of this file to "Done".
2. Make a Git bundle of the repository and an archive of the local files listed below, in `../utqueant-transfer/`, with short instructions. Nothing is uploaded.
3. Clone the bundle into an empty folder and run the suite there, to prove that nothing depends on this computer.
4. Do not start phase 2a until the maintainer says on which computer the work goes on.

## Queue

1. **Signs from the `greextra` font.** Decided by the maintainer on 2026-12-27: signs such as `†` and `*` preferably use `greextra`, of the Gregorio project (glyphs `Dagger` and `StarSix`, as in Gregorio's `\GreDagger` and `\GreStar`; OFL, in the `gregoriotex` package). See `build/review/a40-gregorio-signs.png`. The details start as [P]: a mark that is only `†`, `*` or `✠` uses the font by itself; without the font, the text font and a message in the log; a setting returns to the text font. **Also decided:** the versicle, response and antiphon signs (`℣`, `℟` and A with a stroke, which has no Unicode code point) preferably use Gregorio's implementation: a letter of the text font with the stroke of `greextra` over it (`\Vbar`, `\Rbar`, `\Abar`, in `gregoriosyms`). Gregorio's places for the stroke were chosen for Libertine, so check them with other text fonts. **Also decided:** they are written `A/.`, `V/.` and `R/.`, with the full stop, which is printed after the sign, as in `℣.`. The coordinator understands that without the full stop the text stays as it is, and has told the maintainer so. `℣` and `℟` remain valid. Still [P]: the conversion happens only at the start of a text, never in the middle of it.
2. **Alternative text** for each score, for accessibility.
3. **End of phase 1:** check the criterion in the [plan](PLAN.md), including four-line staves. `layout.lua` has the staff edge fixed at 2 in several places.
4. **Phase 2a:** GABC reader, `check` and `convert`, *quilisma* as a zigzag sign (A32).
5. **Phase 2b:** psalmody, as [designed](proposals/psalmody.md); *custos*, elisions, melisma extenders.
6. Later phases are in the specification, section 7. The maintainer added phase 6, after version 1.0, on 2026-12-27: the chant in square notation, by a real integration with GregorioTeX, above organ staves in modern notation.

## Known limits, not scheduled

- A slur is a single arch, so wide leaps inside a long melisma, or a full bar beside high notes, can make it deep or lopsided.
- With other random seeds, the unit test of single slurs can draw notes closer than the layout ever sets them, and fail.
- A long melisma without `/` in a narrow column can leave one very loose line (corpus piece 05 at 50 mm).
- In narrow columns, a single syllable can be left alone on the last line. To be looked at when the costs of line breaks are calibrated.
- Two bars in a row share the minimum distance of the notes of a group.
- The costs of line breaks, the minimum distances and the room around bars are initial values (check V5).
- Not checked: ARM processors, and the devcontainer opened in an editor.
- The melody of corpus piece 01 was written from memory and has to be compared with an edition.

## Local files outside the repository

They exist only on the maintainer's computer and may be missing:

- `build/review/`: trial scores and images of the reviews (ignored by Git).
- The folder `utqueant-docs-pt`, next to this repository: the first plans in Portuguese and, in `medicoes/noh/`, the scripts that measured the model edition. The scans can be downloaded again from the address in the [reference document](references/nova-organi-harmonia.md).
