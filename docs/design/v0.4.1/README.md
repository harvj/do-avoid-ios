# Do/Avoid v0.4.1 release candidate

Latest tested application source `4b9519bb9205a940c796b56c358fb54e2aa1506e`, based on the official v0.4.0 tag at `5c016640505026a6c6bee82f6be5ac64543f4095`. All captures are from the native app on iOS 26.2. The candidate is for owner review.

## Simulator captures

| Screenshot | Scenario |
| --- | --- |
| [Multi-item Field](field.png) | iPhone 17 Pro. Type and level, clock or trophy, title, daily status, and details. Shows unmarked and marked DOs, provisional and violated AVOIDs, and gold completion. |
| [One item with help](field-one-help-on.png) · [One item without help](field-one-help-off.png) | iPhone 16e. The item occupies the upper half. The lower half contains the guide or “One thing at a time.” |
| [Zero items in Light Mode](field-zero-light.png) · [Zero items in Dark Mode](field-zero-dark.png) | The original “Do / Avoid” and “Nothing here yet.” empty state on iPhone 16e. Light was captured with help on and Dark with help off. |
| [Narrow Dark Mode with Accessibility Medium](field-dark-accessibility.png) | A wrapped title, visible level and clock, and the scrollable Field guide. |
| [New DO](new-do.png) · [New AVOID](new-avoid.png) | Green and burgundy forms on iPhone 16e, each with the new 30-day default. |
| [Home Screen Light Mode](home-light.png) · [Home Screen Dark Mode](home-dark.png) | The original icon geometry with green and burgundy panels and white marks. Production and Dev are separate apps with their own catalog entries, names, and bundle IDs. |
| [About in Field display settings](about-dev.png) | Initial candidate capture. Dev shows version 0.4.1, source revision `e49b817a`, and timestamp build `2523.21.17`. Version details can be copied. |

## Verification

| Check | Result |
| --- | --- |
| Production and Dev unit tests | 38 production and 39 Dev passed |
| Production and Dev UI tests | 5 in each configuration passed on the iPhone 17 Pro and iPhone 16e simulators, respectively |
| Simulator builds | Production Release and DevRelease passed |
| Unsigned device builds | Production Release, DevRelease, and installer DevDebug passed |
| Data preservation | For the initial candidate, installed v0.4.0 Dev and updated in place on a disposable simulator. The version-2 snapshot stayed byte-identical and existing type/level and clock preferences remained set. Seed history included old targets, daily entries, notes, counts, Avoid confirmations, and archived completion. |
| Build identity | Both editions used the expected existing bundle ID, marketing version 0.4.1, and a bundled clean source record matching the tested commit. Verified dirty, changed-during-build, and Git-unavailable cases separately. The Build field uses the compiled bundle version. |
| Release housekeeping | GitHub v0.4.0 is now a prerelease. Its tag and release notes matched before and after the edit. |

The **Show help in Field with one item** preference keeps its existing stored value and defaults on. The guide uses the same content as item details. An empty Field, including an empty filtered result, always uses the original empty state. Two or more visible items use the normal layout. UI tests cover all three counts with both preference values. New one-item captures matched the previous PNGs byte for byte in both help modes. Creation tests cover disabled submission, a 30-day default, keeping a 90-day selection through a theme switch, and retaining existing targets. Changes to daily status leave the reserved status width intact.

## Known limitations

The five-column Field retains the established title size cap at Accessibility Large. Long titles can hyphenate, and help can require vertical scrolling, especially with one item and larger text. The icon uses universal iOS artwork in both appearances. Dev is distinguished by its app label and bundle identity. A modified working tree is identified as such in About. Builds from exports without Git show the source as unavailable, and changes detected between the build phases show a changed-source state.

No final v0.4.1 tag or release was created. No device installation, App Store upload, or TestFlight upload was performed.
