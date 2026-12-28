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
| `0469884` | Repeat bars (A40), with variants at line breaks, `affinity` and `ink-center`; corpus piece 13 |
| The commit after `0469884` | Signs of the Gregorio fonts (A41): `†` and `*` as lyric elements attached to bars, `\utqueantsign`, common height of marks above the staff, bars in the middle of their notes and after recited texts |

## Review notes

The second and final review of A38 approved the change. All the numbered findings of the first round were checked again after the commit: each is fixed, and its test fails when the code is broken. The suite passes with Nix and in the container.

The maintainer chose 1B and 2B in `build/review/a38-small-divisions.png`. The second review approved A39. Both findings were fixed and verified in the PDF, including invisible bars and custom bars derived from the three divisions. No findings were withdrawn or disputed. The full suite passed in Nix and in the devcontainer. The reviewer reran the unit tests separately after an interrupted run. The new proof is in `build/review/a39.png`.

A40 had two review rounds and a check of the last change of a rule, which the reviewer approved. No findings were withdrawn or disputed. The suite passed with Nix and in the container. Rules that no image showed are still [P] in section 3.3.

The design of A41 changed after its first approval, at the maintainer's decision: the signs became lyric elements. The new design had two review rounds and a check of the rule for reciting notes, all approved; the last correction, for several stanzas, was verified by the coordinator with the reviewer's trial (`build/review/a41r5/w.tex`). No findings were withdrawn or disputed. The suite passed with Nix and in the container.

## In progress: alternative text (A42)

Finished on the local branch `alternative-text`, commit `d79b998`, in the Git worktree `../utqueant-alternative-text`, from `0469884`. Two review rounds and one limited check; the coordinator verified the last three corrections with the reviewer's trials. To do:

1. Bring `main` with A41 into the branch and solve the conflicts there.
2. Replace `above=†` in its two test documents and in the `README.md` example.
3. Check what the automatic text reads from signs drawn with `greextra` (`℣`, `†`), which nobody has tested. The texts of bars with `†` and `*` must be left out of it.
4. Full suite in both environments, then bring the branch into `main`. Tell the maintainer before removing the worktree and the branch.

## Planned: move to another computer

The maintainer asked on 2026-12-27 to prepare the move. The maintainer chose the **end of phase 1** for it, with a clean tree and before phase 2a starts:

1. Run the full suite, commit, and move the facts of this file to "Done".
2. Make a Git bundle of the repository and an archive of the local files listed below, in `../utqueant-transfer/`, with short instructions. Nothing is uploaded.
3. Clone the bundle into an empty folder and run the suite there, to prove that nothing depends on this computer.
4. Do not start phase 2a until the maintainer says on which computer the work goes on.

## Queue

1. **Alternative text**, as above.
2. **A score that begins with a bar** can get a first line with only that bar: see the known limits.
3. **End of phase 1:** check the criterion in the [plan](PLAN.md), including four-line staves. `layout.lua` has the staff edge fixed at 2 in several places.
4. **Phase 2a:** GABC reader, `check` and `convert`, *quilisma* as a zigzag sign (A32).
5. **Phase 2b:** psalmody, as [designed](proposals/psalmody.md); *custos*, elisions, melisma extenders.
6. Later phases are in the specification, section 7. The maintainer added phase 6, after version 1.0, on 2026-12-27: the chant in square notation, by a real integration with GregorioTeX, above organ staves in modern notation.

## Known limits, not scheduled

- A slur is a single arch, so wide leaps inside a long melisma, or a full bar beside high notes, can make it deep or lopsided.
- With other random seeds, the unit test of single slurs can draw notes closer than the layout ever sets them, and fail.
- A long melisma without `/` in a narrow column can leave one very loose line (corpus piece 05 at 50 mm).
- In narrow columns, a single syllable can be left alone on the last line. To be looked at when the costs of line breaks are calibrated.
- A score that begins with a bar, such as `repeat-end`, can get a first line with only that bar in a narrow column. `split_row` in `layout.lua` forbids it only when a repeat starts there. The random unit tests use seed 9 to avoid it. In 28 of 76 trials the first note would have fitted beside the bar. To be corrected as a separate change before the end of phase 1.
- A wide mark or text on an earlier bar of a row that ends a line can leave the last bar further from its signs than 1.0, against section 3.3. Also at `0469884`.
- A link (`\href`) inside a syllable stops the score with a message about its width. Reported by the developer of the alternative text, also at `0469884`; not examined yet.
- If a recited text goes on over an ordinary note (`last=`), a bar after that note can stand over the text (score 3 of `build/review/a41r5/w.tex`).
- Two bars in a row share the minimum distance of the notes of a group.
- The costs of line breaks, the minimum distances and the room around bars are initial values (check V5).
- Not checked: ARM processors, and the devcontainer opened in an editor.
- The melody of corpus piece 01 was written from memory and has to be compared with an edition.

## Local files outside the repository

They exist only on the maintainer's computer and may be missing:

- `build/review/`: trial scores and images of the reviews (ignored by Git).
- The folder `utqueant-docs-pt`, next to this repository: the first plans in Portuguese and, in `medicoes/noh/`, the scripts that measured the model edition. The scans can be downloaded again from the address in the [reference document](references/nova-organi-harmonia.md).
