# Contextual editors and extended landscape zoom

Tested source `bb41d9d35b20d169ab33a0bae04c0b2d03e635ea`. The captures come from the native app on disposable iPhone 17 Pro and iPhone 16e simulators.

The New Item palette now supplies the shared DO green and AVOID muted red accents. The existing New Item appearance is preserved. The landscape editor and read-only inspection use a centered arrowless panel with a tinted outcome section and contextual actions. The same treatment appears in the portrait daily editor and archive confirmation. Grouped details, completion actions, avoidance-date review and reactivation use targeted accents. App-level settings and navigation continue to use their neutral styling.

The panel fits its content and scrolls when larger text requires extra room. Cancel, outside dismissal, and the accessibility escape action close the panel. Landscape actions continue to stage corrections for explicit Save or Cancel above the chart. Closed cycles retain read-only inspection. Progression, storage, and the portrait Field are unchanged.

The calendar pinches continuously from 75% to 250% using the existing focal-date geometry. Accessible zoom buttons step between 25 percentage-point stops and announce the scale. The native grid uses the same square tiles, 3-point gaps, symbol alignment, and four-sided Glass at each scale. The selector, toolbar, and item-name rail retain their original sizing.

## Native simulator evidence

| Review | Captures |
| --- | --- |
| Before and after | [Arrowed AVOID editor](avoid-editor-before.png) · [Arrowless AVOID editor](avoid-editor-dark.png) |
| DO treatment | [New Item](portrait-new-do-light.png) · [Landscape editor](do-editor-light.png) · [Portrait details](portrait-do-details-light.png) |
| AVOID treatment | [New Item](portrait-new-avoid-light.png) · [Landscape editor](avoid-editor-light.png) · [Portrait details](portrait-avoid-details-light.png) |
| Dark Mode | [DO editor](do-editor-dark.png) · [AVOID editor](avoid-editor-dark.png) · [AVOID details](portrait-avoid-details-dark.png) |
| Historical inspection and archiving | [Closed cycle](closed-inspection-dark.png) · [Archive confirmation](portrait-archive-dark.png) |
| Zoom | [75%](zoom-75.png) · [100%](zoom-100.png) · [175%](zoom-175.png) · [250%](zoom-250.png) |
| Narrow accessibility layout | [Accessibility Medium](accessibility-medium.png) |
| Interaction | [Simulator recording](zoom-to-250.mp4) |

## Verification and device review

The automated gesture workflow pinches to both bounds, checks focal-date anchoring, scrolls vertically at maximum zoom, switches type, and opens cells at both limits. It also rotates with staged edits and verifies Save. The Flat workflow covers yesterday and Cancel. The Glass workflow covers closed-cycle inspection. The existing Reduce Motion policy has unit coverage. Manual VoiceOver and touch behavior on the physical iPhone remain to be checked for this refinement.

The signed Dev candidate used the existing application identity and passed provisioning checks for the paired iPhone. The in-place installer remains `./scripts/install-dev-iphone.sh`. The physical installation was left untouched.

| Verification | Production | Dev |
| --- | --- | --- |
| Unit tests | 54 passed | 55 passed |
| Simulator UI tests | 17 passed | 17 passed |
| Simulator build | Release passed | DevRelease passed |
| Unsigned device build | Release passed | DevRelease and DevDebug passed |

The focused Light and Dark Mode suites and narrow Accessibility Medium check passed. The prepared signed build is `0.6.0 (2524.17.46)`.
