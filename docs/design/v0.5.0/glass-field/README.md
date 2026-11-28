# v0.5.0 experimental Glass Field

Tested source `cfdb6b9ec9f458bf2064ae6d8f41e3cd56a37127`, based on the published v0.4.1 prerelease. Captures are from the real SwiftUI Field on iOS 26.2.

Choose **Field display settings → Field appearance → Glass**. Flat is the default and the preference persists. The same simulator, fixture, OS, and appearance yielded byte-identical Flat screenshots in v0.4.1 and the candidate.

| Flat | Glass |
| --- | --- |
| ![Flat Field](field-flat.png) | ![Glass Field](field-glass-light.png) |

## Visual review

| Evidence | What to look for |
| --- | --- |
| [Glass in Dark Mode](field-glass-dark.png) | The pane boundaries remain thin. All bars are full-width and square-cornered. |
| [DO palette](field-glass-do-palette.png) · [AVOID palette](field-glass-avoid-palette.png) | Each palette shows six active colors and a gold completion pane. |
| [Narrow iPhone](field-glass-narrow.png) | iPhone 16e retains all five columns, with unchanged clocks, marks and details. |
| [One item](field-glass-single.png) · [Accessibility Extra Large](field-glass-single-accessibility.png) | The existing half-height card and Field tip retain their layout. |
| [At rest](glass-press-rest.png) · [Held](glass-press-held.png) · [Released](glass-press-released.png) | The printed surface and optics move together while held. Release restores their position and records one completion. |
| [Simulator recording](glass-press.mp4) | A held press on Walk before lunch followed by release. |
| [Reduce Motion at rest](glass-reduce-motion-rest.png) · [Reduce Motion held](glass-reduce-motion-held.png) | The edge reflection changes during a press while the text stays in place. |

The treatment draws a low-opacity directional gradient, a one-device-pixel highlight, and a one- or two-pixel bottom edge. It has no blur, outline around the full bar, or spacing between bars. The mean absolute RGB difference between Flat and resting Glass was 1.24 channel levels out of 255 across spaced samples inside the side-by-side Field. This is an optical comparison, not a performance benchmark.

On press, a render offset of 1.3 points moves the pane inside its original clipped bounds. Native SwiftUI button press state drives it. Release uses a 150 ms ease-out with no overshoot. Measured on the 3× simulator, the title moved from pixel 542 to 546 while held and returned to 542 after release. With Reduce Motion enabled in simulator Settings, it stayed at 542 while held. The optical response remained visible and the release still marked the item.

## Verification and remaining checks

- Production passed 39 unit tests and 6 UI tests on iPhone 17 Pro. Dev passed 40 unit tests and 6 UI tests on iPhone 16e.
- Production Release and DevRelease simulator builds passed. Unsigned Production Release, DevRelease, and installer DevDebug device builds passed. Compiled version and source metadata were verified.
- Glass tests switched appearances and compared the row and details frames, confirmed the preference after relaunch, held a press and dragged to cancel, and checked marking, undo, details, scrolling, and quick filtering. The canceled press left the row unmarked. The press style uses the native Button and adds no competing recognizer to the scroll surface. Manual Glass checks also exercised Avoid correction and opening gold acknowledgment.
- A Glass-only native selection haptic is sent after a successful daily change. The simulator demonstrates the visual press and release. Haptic feel and timing on actual hardware still need evaluation.
- The drawing runs on visible rows and animates only on press changes. No frame-rate benchmark or physical-device performance measurement was run. System Dynamic Type and VoiceOver semantics remain in place, with the existing Field title size cap.
- No item storage, progression, or lifecycle schema changes were made. Physical evaluation can follow owner review. This is an experimental candidate without a v0.5.0 GitHub release, final tag, App Store upload, TestFlight upload, or physical-device installation.
