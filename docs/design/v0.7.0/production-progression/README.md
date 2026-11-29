# v0.7.0 production progression and scheduling

This captures the initial production candidate. The [historical timing and retirement correction](../historical-timing/README.md) supersedes its history and automatic-retirement behavior.

New cycles use scheduled opportunities. Daily is the default. Every other day and Weekly repeat from the cycle start, and Custom weekdays begins on the first selected weekday on or after that start. The New Item form displays the first date before creation. Changing a schedule from item details starts a new cycle and retains the old schedule with its history. Resume keeps the schedule and resets position, recovery, and failure runs.

## Palette comparison

The [swatch comparison](palette.png) shows legacy DO, scheduled DO, legacy AVOID, and scheduled AVOID from top to bottom. Columns run from L0 to L7. The empty first swatch in each legacy row indicates that the legacy rule set starts at L1.

| Level | Legacy DO | Scheduled DO | Legacy AVOID | Scheduled AVOID |
| --- | --- | --- | --- | --- |
| L0 | — | `#D5D6D3` | — | `#A64E4E` |
| L1 | `#D5D6D3` | `#C4CFC1` | `#A64E4E` | `#B76455` |
| L2 | `#B5C9AD` | `#B5C9AD` | `#C47861` | `#C47861` |
| L3 | `#90BB91` | `#90BB91` | `#D3A078` | `#D3A078` |
| L4 | `#66A879` | `#66A879` | `#B6B38B` | `#B6B38B` |
| L5 | `#408C63` | `#408C63` | `#8CAE8A` | `#8CAE8A` |
| L6 | `#24764D` | `#24764D` | `#669E80` | `#669E80` |
| L7 | `#D4AF37` | `#D4AF37` | `#D4AF37` | `#D4AF37` |

L1 adds a pale green and a muted brick between the old starting color and L2. This preserves the established higher-level color sequence and creates a separate first-success color. The scheduled label inks use white on DO L6 and AVOID L0 and black on the other colors. Calculated base-surface sRGB contrast ranges from 4.97:1 to 14.39:1. Flat and Diffuse Glass use the same printed surface palette. Legacy history keeps its original colors.

## AVOID and civil days

Today's unmarked AVOID stays provisional and earns no credit during that day. A recorded violation affects the projection immediately. When the civil date advances, a scheduled day without a violation contributes provisionally, using the completed date. An active app refreshes this display on day changes. Opening or foregrounding confirms elapsed scheduled dates in order, preserving any recorded violation. Only confirmed outcomes can earn L7. Records are keyed by civil date, so repeated processing keeps the same entry IDs and cannot award a second trophy.

A finalized miss while already at visible L0 retires the practice, including a new AVOID with a first-day violation. In the owner fixture, M&Ms is L0 on yesterday's date in landscape history and leaves the active Field. Muffins remains on the Field at L1 after its first confirmed avoidance and shows today's provisional daily status. A failed date is never converted into avoidance.

## Migration and installation

Storage v5 persists the schedule, the cycle anchor (its start date), and the automatic-retirement marker. v4 open, unestablished cycles migrate to Daily. Their positions replay from existing evidence. Automatic confirmation and lifecycle closure for migrated cycles begin on the later of the cycle start and the day before migration. Older unresolved evidence remains available without inferred confirmation. Closed and already-awarded cycles preserve the original rules, outcomes, archival boundaries, corrections, and trophies. Older backups remain readable through the legacy migration path. An older restored cycle adopts scheduled rules on its next practice cycle.

The existing wireless Dev installer keeps the Dev bundle identity and may be used for an in-place update after owner review. The candidate uses marketing version 0.7.0 and retains the existing build identity mechanism.

## Simulator evidence

- Muffins at L1 in the Field in [Light](field.png) and [Dark](field-dark.png).
- M&Ms at L0 on its violation date and Muffins at L1 on its confirmed date in the landscape calendar in [Light](avoid-history.png) and [Dark](avoid-history-dark.png). Today's Muffins tile carries a provisional dot.
- The themed weekly New AVOID form and its first opportunity in [Light](new-weekly.png) and [Dark](new-weekly-dark.png).

## Verification

Source `6953d13a0917938716b82dabab5e813fa7df352f`. Production passed 59 unit tests and Dev passed 60. Both simulator and unsigned device builds passed. The first full UI runs passed all existing history tests and exposed stale Field assertions and a simulator rotation issue in the new fixture. The four updated tests passed on both schemes, covering the owner cases, retirement warning, and scheduling form. The 160 Dev Lab cases produced the same results after sharing their schedule and progression math with production. The persisted tests cover v4 migration, archival preservation, backup recovery, correction provenance, elapsed days across DST, and L7 confirmation. Physical iPhone verification remains outstanding.
