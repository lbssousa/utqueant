# Model edition: *Nova Organi Harmonia*

The maintainer chose the *Nova Organi Harmonia ad Graduale* (Lemmens Institute, Mechelen, 1940s) as the model edition on 2026-12-27.

**Exception:** the edition prints the lyrics above the staves, which is obsolete. uTqueanT prints them below the singer's staff.

The edition guides spacing and signs. What follows are **observations, not rules**: none is adopted until the [specification](../SPECIFICATION.md) says so. For the organ staves, decision A29 differs from the edition on purpose.

No page of it is part of this repository, because its copyright status has not been checked.

## Measurements

Taken on 2026-12-27 from the [scan at the Internet Archive](https://archive.org/details/NovaOrganiHarmonia), on a grid of about 9.6 pixels per staff space. Expect an error of about 0.1 space for each distance.

**Horizontal distances.** A script looked for the note heads on the upper staff of 14 pages (images 60, 150, 300, 400, 550, 700, 850, 1000, 1150, 1300, 1450, 1700, 1850 and 2000). It took two notes as one group if a slur passed over both, and read the beginning of syllables from the text above them. It left out pairs with a bar, an accidental or another sign between them. The values are in staff spaces, on justified lines; a head is about 1.2 wide.

| Between | Pairs | Centre to centre, median | Middle half | White, median | uTqueanT now, white |
|---|---|---|---|---|---|
| Notes of a group | 807 | 1.9 | 1.7 to 2.1 | 0.7 | 0.7 |
| Groups of a syllable | 291 | 3.95 | 3.5 to 4.6 | 2.75 | 2.7 |
| Syllables | 168 | 4.3 | 3.7 to 4.9 | 3.1 | 3.0 |
| Words | 190 | 4.4 | 3.9 to 5.2 | 3.2 | 3.3 |

- Notes of a group stand clearly apart from everything else. Groups, syllables and words differ little: the slurs show the groups, and the lyrics show the syllables and words.
- uTqueanT has used these distances since decision A33, within 0.1 space of the medians. The last column is for a line that is not justified. The words are a little further apart than in the edition, and the syllables a little closer, so that the two stay distinct.
- The density varies from page to page. On the pages with at least 10 pairs of groups, the median between them goes from 3.4 to 4.75.

**Reliability.** The median of the first row is solid. The script makes mistakes, seen when a few systems were compared with the page:

- It sometimes misses the end of a slur, and reads notes of one group as two groups. For this reason, the row of groups leaves out every pair closer than 2.6. These are 134 of 425 pairs, or 32%. Without this filter the median would be 3.5 instead of 3.95, and the lower quartile 2.3 instead of 3.5. The filter also sets the lower limit of the row by itself. The true median is probably between 3.5 and 3.95.
- It also makes the opposite mistake, and reads two groups as one, for example when a tie joins them. Up to 50 of the 807 pairs of the first row, those wider than 2.6, may be such cases.
- It does not always see a hyphen, so some syllables are counted as words. The difference between these two rows should not be trusted.

**Bars**, on the upper staff of images 400 and 1000, with the centre line at 0 and the outer lines at −2 and +2:

| Bar | Measured | From | To |
|---|---|---|---|
| *Minima* | 5 | +1.1 to +1.25 | +2.7 to +2.9 |
| *Minor* | 7 | −1.85 to −1.6 | +1.4 to +1.7 |
| *Maior* | 1, and 2 more seen | Through the whole system | |

One more *minima* touched another sign and was left out.

## Conventions observed

| Subject | In the edition |
|---|---|
| Notes of the chant | Black heads without stems |
| Neumes | A slur over each group, besides the proximity |
| Dotted notes | A dot for the *mora vocis* |
| *Quilisma* | A small zigzag sign in the place of the note. uTqueanT draws its own (decision A54); its measures were not taken from the edition |
| Repeated note between two groups | A tie joins the last note of a group to the first of the next |
| Lower voices | White heads without stems for held notes, black heads for short ones, with ties and slurs |
| Divisions | *Minima* and *minor* appear on **both** staves, at the same place; the *maior* crosses the system |
| Repeated text on one note | Each syllable has its own note; the pages seen have no reciting note |
| Key | A signature on every system, on both staves |
| Marks | `*` on the line of the lyrics |
