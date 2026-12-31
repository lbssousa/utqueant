# Engraving dimensions in TeX and Lua

**Decision of 2026-12-31.** Make the remaining fixed engraving dimensions configurable in future work. See [settings in the specification](../SPECIFICATION.md#24-settings) and the [development plan](../PLAN.md#future-work-on-engraving-dimensions). This inventory describes the development branch at phase 4a, part 2. It introduces no settings. The identifiers in the Lua tables are source references. The grouping and implementation order below are proposals.

Unless a row says otherwise, a length is in **staff spaces**. One space is a quarter of the height of the five-line staff, or 4.5 pt at the default size. The middle line has height 0, the top line +2 and the bottom line −2. TeX dimensions and glue retain their own units. A ratio or slope has no unit. Negative adjustments, such as optical corrections, are intentional.

## What an editor can set today

| Area | Current control and default | Source |
|---|---|---|
| Staff and systems | `staff-size=18pt` and `system-skip=10pt plus 4pt minus 2pt`. The latter also surrounds the score. The line width comes from `\linewidth`. | [Settings](../../tex/utqueant.sty#L105-L167), [output](../../tex/utqueant.sty#L1003-L1030), [staff space](../../lua/utqueant/latex.lua#L83) |
| Pointed verses | `verse-skip=3pt plus 1pt minus 1pt` and `verse-indent=1.5em`. The font in effect when the verse is set matters for relative units. | [Settings](../../tex/utqueant.sty#L183-L195), [application](../../tex/utqueant.sty#L1192-L1196) |
| Interrupted strokes | `bar-text-padding=0.25` on each side of a text box vertically. Zero gives just the box. Works across simultaneous local and group bars. | [TeX](../../tex/utqueant.sty#L125-L126), [validation](../../lua/utqueant/layout.lua#L2883-L2889), [stroke segments](../../lua/utqueant/ensemble.lua#L301-L360) |
| Bar shapes and marks | `bar-style=gregorio` or `compact`. On five lines, the *minor* runs from −1.5 to 1.5 or −1 to 1, the *minimis* from 2.25 to 2.75 or 1.75 to 2.25. A custom bar can set `from` and `to` together. Marks default to `place=auto` and can use `pitch(y)`. | [Types](../../lua/utqueant/bars.lua#L32-L53), [custom bars](../../lua/utqueant/bars.lua#L117-L159), [marks](../SPECIFICATION.md#32-marks-on-bars) |
| Size and shape choices | `additional-size=normal` or `small` selects a scale. `lyric-tie=undertie`, `recite-note=double-whole` and `sign-font=gregorio` select designs. Their internal dimensions appear below. Text size follows the lyric or verse font. | [Options](../../tex/utqueant.sty#L105-L195) |

## Proposed families from the Lua defaults

[Layout defaults](../../lua/utqueant/layout.lua#L25-L107) feed the internal `options.metrics` table. The LaTeX bridge currently passes [selected settings](../../lua/utqueant/latex.lua#L314-L327). A field in the defaults table alone does not give an editor a LaTeX option.

| Family | Current internal fields and defaults | Relationship to preserve |
|---|---|---|
| System edges | `clef_left=0.5`, `clef_right=2`, `line_right=1` | The right allowance after the clef follows any signature. A visible closing bar can end the staff. |
| Initial signatures | `key_left=0.5`, `key_gap=0.1`, `meter_after_clef=0.8`, `meter_after_key=0.5`, `meter_digit_gap=0.05` | The [meter routine](../../lua/utqueant/meter.lua#L52-L55) also has a 0.05 fallback for the digit gap. |
| Changes and courtesy signs | `clef_change_right=1`, `clef_change_neume=0.7`, `key_change_right=2`, `bar_key=1`, `small_bar_key=1.5`, `virgula_clef=1`, `sign_repeat=1`, `courtesy_left=2`, `sign_end=0.5` | Measure both sides of a break, including split repeats and the *custos*. |
| Chant, preferred gap and minimum | `neume_gap=0.7`, `neume_pad=0.35`, `group_gap=2.7`, `group_pad=1.5`, `syllable_gap=3`, `syllable_pad=1.8`, `word_gap=3.3`, `new_word_pad=2.1`, `part_gap=5`, `part_pad=3.2` | Keep both sequences increasing, including on compressed lines. |
| Bars and recitation | `bar_before=2`, `bar_after=2.2`, `bar_pad=0.5`, `recite_pad=1` | The last distance protects the recited text. |
| Horizontal text spacing | `part_word_gap=4`, `part_word_pad=2.5`, `word_pad=0.9`, `hyphen_pad=0.12` | Text and notes occupy separate lanes. Check long texts, bar syllables and hyphens. |
| Vertical text spacing | `lyric_gap=0.7`, `stanza_gap=0.25`, `slur_lyric_gap=0.4`, `mark_gap=0.6`, `stack_gap=0.35` | Check lyrics below curves, multiple stanzas and stacked marks. |
| Extenders | `extender_thickness=0.07`, `extender_pad=0.15`, `extender_min=0.4` | Check short and broken melismas. |
| Wide reciting figures | `breve_side=0.13`, `breve_height=0.56`, `breve_bar=1` (ratio), `breve_stroke=0.12`, `breve_pad=1` | Keep room for the hole in the [hollow figure](../../lua/utqueant/layout.lua#L619-L636). |
| Chant symbols | `quilisma_width=1.75`, `quilisma_height=0.84`, `quilisma_stroke=0.34`, `custos_gap=1` | The *custos* also takes room at the line end. |
| Psalm tones | `additional_scale=0.75` (ratio), `paren_gap=0.08`, `accent_gap=0.6`, `brace_accent_gap=0.18`, `part_name_gap=0.6` | Scale the parentheses with the head. Check accents with braces. |
| Accidentals and dots | `accidental_gap=0.2`, `dot_gap=0.35`, `flag_dot_gap=0.15` | Include flags and repeated dots when measuring ink. |
| Stems and beams | `stem_length=3.5`, `stem_length_32=4.0`, `stem_length_64=4.5`, `beam_max_slope=0.25` (slope), `beam_max_rise=1.5`, `beamlet_length=1.0`, `beam_obstacle_clear=0.25` | A beamed stem must clear the whole beam stack. |
| Rhythmic spacing | `measured_base_gap=0.65`, `measured_log_slope=1.85` spaces per doubling of the logarithm argument, `measured_log_ref=0.20` whole notes, `measured_optical_up_down=0.25`, `measured_optical_down_up=-0.15` | [Duration formula and opposite stems](../../lua/utqueant/layout.lua#L136-L153). |
| Measured minima and bars | `measured_pad_min=0.5`, `measured_pad_scale=0.45` (ratio), `measured_bar_before_min=1.2`, `measured_bar_before_scale=0.7` (ratio), `measured_bar_after=1.4` | The [four-staff group final](../../lua/utqueant/ensemble.lua#L142-L147) also uses the minimum before a bar. |
| Broken and phrasing slurs | `slur_start=0.8`, `slur_cut=0.5`, `phrase_height=1.5`, `phrase_slope=0.18` (slope), `phrase_indent=4`, `phrase_line_gap=0.45` | Allow the phrasing curve to clear shorter slurs. |

The [slur defaults](../../lua/utqueant/slur.lua#L19-L27) form a separate table. The distance to the stroke centre at an endpoint is `end_gap=0.3` or `end_gap_tight=0.15`. Obstacle clearance is `clearance=0.2`. The line distances are `line_gap=0.28` at an end and `top_gap=0.28` at the apex. Preferred height uses `height_slope=0.37` (slope) and `height_limit=1.4`. The control point indent is `indent=0.3` of the width, capped by `indent_limit=2.6`.

## Dimensions embedded in drawing code

These families need a design decision about which measurements belong together. Changing a drawing also changes the space it occupies. The same measurements must reach line breaking, collision checks and the final drawing.

| Family | Current values and units | Source |
|---|---|---|
| Distance between staves | At least 10 between middle lines and 2 clear between adjacent contents. Both minima apply within one system. TeX's `system-skip` applies between systems. | [Assembly](../../lua/utqueant/ensemble.lua#L292-L300) |
| Dotted bars | Target step 0.5, adjusted to the stroke length. The square's side follows the stroke width. Single-staff and spanning strokes have separate drawing paths. | [Local](../../lua/utqueant/layout.lua#L1365-L1387), [spanning](../../lua/utqueant/ensemble.lua#L320-L342) |
| Chant divisions | The *minima* extends 0.8 on either side of the top line. Dominican divisions are 1.5 long. The two existing bar styles affect only some types. Preserve the line to which the sign belongs. | [Types](../../lua/utqueant/bars.lua#L34-L52), [Dominican divisions](../../lua/utqueant/bars.lua#L77-L90) |
| Elision ties in text | Glyph width 0.7 em, kern −0.25 em on each side, vertical displacement 1 ex up or down. The double form backs up by the glyph width, currently −0.7 em. Keep that offset derived from the width. | [TeX boxes and kerns](../../tex/utqueant.sty#L265-L309) |
| Liturgical signs | A standalone cross in a mark uses a 2.5-space em for `greextra`. Other signs follow the text size. | [Sign scale](../../lua/utqueant/signs.lua#L15-L20), [mark setup](../../lua/utqueant/latex.lua#L176-L183), [text scaling](../../lua/utqueant/lyrics.lua#L345-L353) |
| Custom outlines | The *custos* outline is 0.92 wide with vertical limits −0.40 to 1.15 before reflection. Its head width of 0.78 determines the ledger line span used for drawing and collision checks. Tail direction changes at 1.5. The acute accent spans −0.32 to +0.42 about its centre and rises 0.92. Brace curvature uses a cap of 0.6 and half-thickness from 0.03 to 0.10. Consider a size or proportion control per shape, keeping its vertices together. | [Custos](../../lua/utqueant/layout.lua#L268-L310), [ledger lines](../../lua/utqueant/layout.lua#L2280-L2290), [chant](../../lua/utqueant/layout.lua#L1442-L1451) and [measured slurs](../../lua/utqueant/layout.lua#L1755-L1762), [accent and brace](../../lua/utqueant/layout.lua#L2058-L2097) |
| Beamed stems | Target rise is 0.55 of the pitch difference before limiting. Minimum stem length is stack height plus 2. Beamlets use at most 0.4 of the available interval for opposing beamlets, otherwise 0.5. | [Slope and stem](../../lua/utqueant/beam.lua#L496-L511), [beamlets](../../lua/utqueant/beam.lua#L766-L780) |
| Tuplets | Gap between digits 0.08 before scaling the numeral. Hook 0.65, total bracket room reserved before scaling 1.2, gap beside number 0.2 and clearance 0.4. Rise uses 0.55 of the pitch difference, limited to ±1.5, slope to ±0.25. These values are independent of the similar beam fields. | [Number and bracket](../../lua/utqueant/tuplet.lua#L29-L81) |
| Tie attachment | End height adjustment 0.30 on a line or 0.22 in a space, usual horizontal separation 0.15. The cut end allows 0.08 at the margin, 0.14 before a change or 0.18 before a *custos*. At a right cut, reserve 0.14 beyond the augmentation dot only if at least 0.30 remains for the tie. Without a right cut, reserve 0.18 only if at least 0.55 remains. | [Ends and overrides](../../lua/utqueant/layout.lua#L1554-L1665) |
| Broken ties | For the outgoing piece, target length 1.8 when a nearby bar cannot serve as endpoint. A bar can serve at distances 0.35 to 2.4 with a 0.10 inset. The incoming piece normally reaches back 1.35 after a bar or 1.5 after a prefix. Half-arch rise starts at 0.28 plus 0.10 of width, capped at 0.42. | [Line ends](../../lua/utqueant/layout.lua#L1598-L1651), [half-arch](../../lua/utqueant/slur.lua#L248-L304) |
| Tie curves | Minimum width used for fitting 0.25, preferred apex distance from a line 0.24, obstacle clearance 0.16. Full-arch indent 0.28 of width up to 1.8. Preferred rise starts at 0.34 and adds up to 0.42 with a width scale of 2.2. | [Tie fitting](../../lua/utqueant/slur.lua#L240-L321) |

## Font metrics and fallbacks

[SMuFL metadata](../../lua/utqueant/smufl.lua#L95-L114) supplies glyph ink boxes, anchors and engraving defaults. The following [fallback values](../../lua/utqueant/smufl.lua#L31-L39) in staff spaces apply only when the corresponding metric is missing. Bravura and Leland can give different results. Preserve the active font's values when the editor supplies no override.

| Area | Fallback fields |
|---|---|
| Staff and ledger lines | `staffLineThickness=0.13`, `legerLineThickness=0.16`, `legerLineExtension=0.4` |
| Rhythm | `stemThickness=0.12`, `beamThickness=0.5`, `beamSpacing=0.25`, `tupletBracketThickness=0.1` |
| Bars | `thinBarlineThickness=0.16`, `thickBarlineThickness=0.5`, `barlineSeparation=0.4`, `thinThickBarlineSeparation=0.4`, `repeatBarlineDotSeparation=0.16` |
| Curves | `slurEndpointThickness=0.1`, `slurMidpointThickness=0.22`, `tieEndpointThickness=0.1`, `tieMidpointThickness=0.22` |

- A [small clef](../../lua/utqueant/smufl.lua#L59-L66) uses the change glyph when available. Otherwise the engine scales the regular clef by the ratio of the G clef heights, falling back to two thirds.
- The [liturgical letter strokes](../../lua/utqueant/signs.lua#L59-L83) use fractions 0.39, 0.84 and 0.64 for V, R and A. The reference capital height is 0.647 em. Treat these as calibration of a particular design. [Letter spacing](../../lua/utqueant/lyrics.lua#L245-L251) follows the active text font, with 0.25 of its quad for the special value `max`.

## Technical constants and notation rules

Keep these separate when deciding which dimensions to expose.

- The five staff lines, [key signature positions](../../lua/utqueant/keys.lua#L18-L37), half-space pitch steps, [augmentation dots](../../lua/utqueant/layout.lua#L394-L397) and [repeat dots](../../lua/utqueant/bars.lua#L178-L185) encode musical positions. Changing the size of a staff already scales these positions.
- The [line breaker](../../lua/utqueant/breaking.lua#L136-L145) uses dimensionless costs. The [layout table](../../lua/utqueant/layout.lua#L96-L107) includes `break_word=120`, `break_syllable=200`, `break_group=600`, `break_neume=2000`, `break_mediatio=0`, `break_flexa=40`, `break_part=300`, `break_cadence=1e7`, `break_recite=200` and [`break_mid_measure=5000`](../../lua/utqueant/layout.lua#L44). The exception in units is `recite_white=10` spaces. It calibrates the cost of unused space.
- The [beam collision scores](../../lua/utqueant/beam.lua#L375-L417), [curve search candidates](../../lua/utqueant/slur.lua#L29-L36), [line-fitting tolerances](../../lua/utqueant/spacing.lua#L473-L497) and polygon sample counts guide numerical work. A change to these values needs an algorithm review.
- [PDF conversion](../../lua/utqueant/render.lua#L30-L36) uses 65,536 scaled points per TeX point, 72 PDF points per 72.27 TeX points and rounding to thousandths of a PDF point for paths. The 0.5 in integer rounding is unrelated to spacing.

## Suggested checks for each implementation

1. Start with distances an editor can see independently, such as the two staff minima and lyric clearance. Discuss related dimensions together before choosing names or ranges.
2. Keep an unchanged score visually identical with no override. Compare a local override with an inherited setting before and after it. Test invalid input, permitted zeros and narrow lines. Follow the [existing bar clearance checks](../../tests/geometry/four_staves.lua).
3. Check the same setting through measurement, line breaking, justification and drawing. Include multiple staff sizes, Bravura and Leland, and check the resulting PDF against the requested units.
4. When changing a default, update the corresponding row and the rule in the specification. To refresh coverage, compare both Lua `M.defaults` tables and the SMuFL `fallback` table with this inventory, then inspect inline geometry in the drawing routines and the TeX box operations.
