# P0.5 Field navigation

Tested implementation commit `e277635979b233fa07d05fe164f97e97d93ed6fd`. The screenshots come from the production SwiftUI Field on iOS 26.2.

| Screenshot | Scenario |
| --- | --- |
| [All on iPhone 17 Pro](field.png) | DOs above AVOIDs. Gold heads the DO group, followed by descending levels. |
| [All on iPhone 16e](field-iphone-16e.png) | The same sorted Field at a narrower width. |
| [DOs on iPhone 16e](field-dos.png) | Only DOs, with the gold bar still first. |
| [AVOIDs on iPhone 16e](field-avoids.png) | Only AVOIDs, including a provisional item with a dotted clock. |

## Interaction

The three compact buttons above **Add New** switch directly between **All**, **DOs**, and **AVOIDs**. The selected button is shaded and exposed as selected to accessibility. All is the launch default. Selection stays in memory across details, creation, and Timeline.

The swipe grip sits to the left of the buttons. Begin a short vertical swipe on the grip.

| Current filter | Swipe up | Swipe down |
| --- | --- | --- |
| All | AVOIDs | DOs |
| DOs | All | Stays on DOs |
| AVOIDs | Stays on AVOIDs | All |

The first prototype recognized swipes across the button strip. Simulator interaction tests found that drags starting on the buttons were unreliable. The dedicated grip is separate from the buttons and the scrolling surface. The buttons always provide direct selection, including a one-tap return to All.

Each group puts gold first, then orders active items by descending level and ascending estimated successful days. Unavailable estimates sort last within a level. Equal estimates use the recorded creation instant and then the item ID. Ordering uses the live projection even when clocks are hidden. Archived items stay in the Archive. A filter with no matching rows offers **Show All**, and **Add New** remains available.

## Verification

| Check | Result |
| --- | --- |
| Production tests | 34 unit tests and 3 UI tests passed on iPhone 17 Pro |
| Dev tests | 35 unit tests and 3 UI tests passed on iPhone 16e |
| Simulator builds | Production Release and DevRelease passed |
| Unsigned device builds | Production Release, DevRelease, and installer DevDebug passed |
| Interaction | Verified all four gesture transitions, unchanged selection when scrolling, marking while filtered, accessibility labels and selected state, details and Timeline return, and returning from empty results. |
| Progression and persistence | Deterministic tests cover ties, level and clock changes, gold, provisional estimates, archive, and reactivation. A P0.4-to-P0.5 in-place simulator update preserved the version-2 history file byte for byte. |

Filter selection resets to All on cold launch. Swipes begin on the grip. When an item changes rank, it moves to its updated position without an explicit reorder animation or a scroll-to-top command. The physical iPhone was untouched. Physical testing is pending owner review of the simulator evidence.
