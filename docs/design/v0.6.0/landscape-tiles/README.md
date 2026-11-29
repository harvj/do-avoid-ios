# Four-sided landscape calendar tiles

Tested source commit `d8ad42717010cd06817019c51bab5500c96713c7`. Captures are from the native app on an iPhone 17 Pro simulator using the history UI test fixtures. The baseline came from commit `ab011395c70454e7083aa7a1873c23a213c64813` with the same fixture and viewport.

## Review at iPhone size

| Capture | What to compare |
| --- | --- |
| [Previous Glass chart](before-glass.png) and [spaced Glass chart](glass-rest-dark.png) | The Dark Mode gap separates each pane at normal landscape viewing size. The history still shows progression, regression, gold, an archive interval, and resumed practice. |
| [Flat in Dark Mode](flat-do-dark.png) and [Flat in Light Mode](flat-do-light.png) | Compare the spacing in both appearances. The system background shows through the gaps. |
| [Glass DOs in Light Mode](glass-do-light.png) | Inspect the outline and daily symbols on pale, green, and gold tiles. |
| [Glass AVOIDs in Dark Mode](glass-avoid-dark.png) and [Light Mode](glass-avoid-light.png) | Inspect the provisional symbols and glass boundaries against burgundy and orange levels. |
| [Held tile](glass-pressed-dark.png) and the four-edge close-ups [at rest](four-edges-rest.png) and [pressed](four-edges-pressed.png) | Daily reading on November 27 compresses in place. The adjoining tiles retain their resting edges. The close-ups are crops of the corresponding native frames. |
| [Pending edit](glass-pending-dark.png) | The draft pencil and Save and Cancel remain available. |
| [Interaction recording](tile-interactions.mp4) | A held touch opens reconciliation on release. The next two presses target opposite sides of the same visual gap. The recording then scrolls dates horizontally, switches type, and scrolls items vertically. |

## Geometry and optics

The grid pitch is unchanged and defaults to 48 points horizontally and 44 vertically. A 1.5-point inset on each tile edge creates a 3-point gap. Flat and Glass share that geometry. Interactive tiles retain the full pitch as their rectangular target, so each neighboring tile owns its half of the gap. Calendar headers, item names, and pinned behavior keep their previous alignment.

The existing Diffuse map, per-item and civil-day sampling, and shared press timing are reused. Calendar top and bottom depth is 72% of the portrait optical depth, about 2.74 points at rest and 0.98 points at full compression. The left highlight and right refracted shadow span 65% of that depth, with a two-device-pixel minimum. Compression reduces the side depth, highlight, and shadow while the colored surface and status symbol stay in place. Reduce Motion skips interpolation. Historical read-only tiles can show resting optics and remain noninteractive.

## Verification

The history UI test presses the left and right halves of the same gap, checks the selected date, stages and cancels each change, and verifies that both scroll axes leave no draft or edit dialog. It also checks that recorded cells remain read-only. The existing history reconciliation test covers type switching, rotation with a draft, Save, and Cancel. Both focused tests passed separately in Light and Dark Mode.

The close-ups demonstrate the optics. The full-size captures and video were also inspected at normal iPhone landscape size. Physical haptics and manual VoiceOver speech remain unverified. The simulator suite exercises accessibility labels and native control activation.

| Configuration | Unit tests | Simulator UI tests | Simulator build | Unsigned device build |
| --- | ---: | ---: | --- | --- |
| Production on iPhone 17 Pro | 52 passed | 14 passed | Release passed | Release passed |
| Dev on iPhone 16e | 53 passed | 14 passed | DevRelease passed | DevRelease and DevDebug passed |
