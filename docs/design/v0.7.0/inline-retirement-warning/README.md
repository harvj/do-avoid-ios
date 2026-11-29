# Inline retirement warning

The Field draws the warning triangle immediately after L0 on the same baseline. It sits inside the existing width reserved for the level label. The indicator uses the row's usual ink beneath Diffuse Glass. The existing type-label preference controls the visual label and triangle together. The accessible bar description still announces an eligible warning when labels are hidden.

Each screenshot uses the same persisted fixture. Read and M&Ms are at L0 after a finalized miss and show the warning. Sketch is at L0 without a qualifying miss and has no triangle.

| Appearance | Light Mode | Dark Mode |
| --- | --- | --- |
| Flat, default text | [iPhone wide](flat-light.png) | [iPhone narrow](flat-dark.png) |
| Diffuse Glass, Accessibility Medium | [iPhone wide](glass-light.png) | [iPhone narrow](glass-dark.png) |

Tested source `e2f2ee251a33eaeb33eb029fa42d847bba66f99b`. Production passed 62 unit tests and Dev passed 63. The two focused Field UI tests passed in each scheme and checked both warning states, VoiceOver descriptions, and a consistent details-button column. Both simulator and unsigned device builds passed.
