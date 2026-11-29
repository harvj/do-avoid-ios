# Glass press feedback

Candidate source `bef42cb9abba7054b7056e62a5c95392999832c1`. Actual iPhone 17 Pro simulator frames from the same 3.5-second XCUITest press sequence on the baseline and candidate.

| Baseline during hold | Fixed at rest | Fixed during hold | Fixed after release |
| --- | --- | --- | --- |
| [Baseline held](baseline-held.png) | [Rest](field.png) | [Compressed](held.png) | [Released](released.png) |

On the baseline, the pane held the same pixels through touch-down and the sustained press. The glass returned to the resting presentation by the time the daily mark appeared. The fixed pane begins compressing on contact and stays compressed while held. The clock and daily mark retain their pre-press state until release.

The short-Field swipe recognizer can defer the button's pressed state while it determines the gesture. Glass now observes touch-down separately within each row's button bounds. The UIKit observer leaves touch delivery and gesture arbitration to the existing button, vertical swipe, and scroll handlers. It clears the visual press on movement, cancellation, or release. The existing compression depth, animation timing and Reduce Motion policy still drive the optics.

The static progression exporter draws the same Field without the UIKit touch observer. That keeps the offline render free of UIKit placeholder layers.

The baseline resting and held frames had zero pixel differences in the sampled pane. On the candidate, the title's pixel bounds matched at rest, during the hold, and after release. The 365-day export report, contact sheet, and milestone PNGs matched the previous candidate byte for byte.

| Edition | Unit tests | Simulator UI tests | Simulator build | Unsigned device builds |
| --- | ---: | ---: | --- | --- |
| Production | 44 passed | 12 passed | Release passed | Release passed |
| Dev | 45 passed | 12 passed | DevRelease passed | DevRelease and DevDebug passed |

The UI suites covered holding and releasing, cancellation without marking, ordinary scrolling, and the existing swipe-filter mapping. Physical touch and haptic behavior remain for an owner-approved device check.
