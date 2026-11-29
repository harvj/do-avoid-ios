# Landscape history level labels

Each history tile with a known replayed level prints it in the bottom-right corner, beneath the Diffuse Glass optics. A small dot beside the label distinguishes provisional avoidance or progression. VoiceOver announces the level and provisional status as part of the existing cell description. Tiles without a known level leave the corner empty.

The label uses the same `HistoryCell.level` as the progression color. During reconciliation it updates with the draft replay. Completed cycles continue to use their recorded lifecycle and trophy boundaries. Pending corrections retain their pencil mark in the top-right corner. Tile sizes, gaps, and daily symbols retain their existing geometry.

The label scales with tile height between 6 and 15 points. At 75% zoom it is intentionally compact. Zoom in or use VoiceOver to inspect a specific level. The current production history engine supplies L1–L7. L0 evidence depends on production integration of scheduled progression.

## Simulator evidence

- Dark Diffuse Glass at [75%](glass-75.png), [100%](glass-100.png), [175%](glass-175.png), and [250%](glass-250.png). The 250% capture includes a closed gold L7 period and an inactive interval.
- [Dark Glass AVOID at 250%](glass-avoid-250.png) includes the current-day provisional dot.
- Light Flat shows [ideal DO progression](flat-do-ideal.png), [ideal AVOID progression](flat-avoid-ideal.png), and [DO regression and recovery](flat-do-regression-recovery.png).
- The same DO tile moves from [L1 before correction](flat-before-correction.png) to [L2 in the unsaved draft](flat-draft.png) and [L2 after Save](flat-saved.png).

## Verification

Source `cb1c143fd422a0629201a27bf4e726a27c14edfb`. The Production and Dev simulator unit suites passed 56 and 57 tests. Three focused simulator UI tests passed for zoom and accessibility, palette history, and draft replay through Save and Cancel. Both unsigned iOS device builds passed. Production progression, midnight AVOID confirmation, and the storage schema were outside this landscape change.
