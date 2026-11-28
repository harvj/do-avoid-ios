# Field daily status and five columns

Tested implementation `0765f0e81ccb6faf99b31ccc5a175944e30fb906`. Captures are from the production SwiftUI app on iOS 26.2, with synthetic history in disposable simulators.

The Field uses type and level, daily status, title, clock or trophy, and details in that order. The daily status slot remains the same size when a symbol is absent. Hiding clocks leaves their slot empty. Type/level and clock visibility remain independently configurable. On the gold card the status slot is empty and the trophy stays visible.

| Simulator capture | What it shows |
| --- | --- |
| [Before marking](field-before-marking.png) | Unmarked DOs with reserved space, provisional AVOIDs, and a gold card with its trophy on iPhone 16e. |
| [After marking](field.png) | The same Field after marking Read ten pages and recording a violation on Late caffeine. Both titles retain the same position within their bars. |
| [iPhone 17 Pro](field-iphone-17-pro.png) | The five columns in Light Mode at standard text size. |
| [Dark Mode at maximum accessibility size](field-dark-accessibility.png) | Provisional and violated Avoid states with wrapped titles and the selected AVOIDs filter on iPhone 16e. |
| [Type/level labels and clocks hidden](field-hidden-helpers.png) | Daily status and gold trophy remain visible. |

The Do check is green on white, the provisional Avoid check is golden-yellow on white, and the violation uses a white X on red. The contrasting disc outlines separate the circles from the palettes. The symbol-to-disc contrast ratios are 4.99:1, 3.15:1, and 4.94:1, respectively. VoiceOver receives the daily state through the existing bar button, with distinct wording for provisional avoidance and an award awaiting acknowledgment.

Compared the before and after title pixels for both changed items. They match exactly relative to the bars after accounting for a one-point vertical offset of the scroll content between captures. Clearing today's violation in Activity history restored the provisional check and its accessible status.

At the largest sizes, long titles may hyphenate within the available center column. Title scaling is capped at Accessibility Large in the five-column card. The full title remains available to VoiceOver, and controls retain their touch targets. The existing Add New footer can wrap at maximum text size. [Filter accessibility evidence](../field-filter-accessibility-v0.1/)

## Verification

| Check | Result |
| --- | --- |
| Production Debug | 36 unit and 4 UI tests passed |
| Dev Debug | 37 unit and 4 UI tests passed |
| Simulator builds | Production Release and DevRelease passed |
| Unsigned device builds | Production Release, DevRelease, and installer DevDebug passed |

Tests include civil-day status mapping, marking and undo, violations and clearing, the gold acknowledgment entry point, filter gestures, scrolling, accessibility values, and returning from details and Timeline. Inspected Light and Dark Mode, standard size, Accessibility Medium, and larger sizes on iPhone 17 Pro and iPhone 16e. No physical-device installation or release was performed.
