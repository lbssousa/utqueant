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
| This commit | Clef and key changes inside a score (A38), including courtesy signs and corpus piece 12 |

## Next step: repeat bars

The second and final review of A38 approved the change. The original numbered findings were unavailable. The reviewer verified the linked example and equivalence, both spacing checks in the PDF and the documentation. No findings were withdrawn or disputed. `just test` passed in Nix. The devcontainer was not run.

Before implementing repeat bars, confirm the names and the variants at line breaks with the maintainer. Section 3.2 specifies mark alignment and affinity.

## Waiting for the maintainer

See `build/review/a38-options.png` for both comparisons. The first row shows the current output.

- Should a new clef at a *virgula* go after the comma instead of before it? The reviewer suggests it, because a breath mark belongs to the note before it.
- Should the distance from a small division, such as the *minima*, to a signature be 1.5 instead of 1.0? The reviewer suggests it.

## Queue

1. **Repeat bars**, with dots, `ink-center` and variants at line breaks. Marks with `affinity` start to matter here.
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
