# Do/Avoid v0.4.1 release candidate

Latest tested application source `3038b2a4eecafc99d2320060e6d4c3374f3d6cb0`, based on the official v0.4.0 tag at `5c016640505026a6c6bee82f6be5ac64543f4095`. All captures are from the native app on iOS 26.2. The candidate is for owner review.

## Simulator captures

| Screenshot | Scenario |
| --- | --- |
| [Multi-item Field](field.png) | iPhone 17 Pro. Type and level, clock or trophy, title, daily status, and details. Shows unmarked and marked DOs, provisional and violated AVOIDs, and gold completion. |
| [One item with a tip](field-one-help-on.png) · [Next tip](field-tip-next.png) | iPhone 16e. One tip is visible underneath the half-height item. Next changes the tip and leaves the item unmarked. |
| [One item without help](field-one-help-off.png) | The heading “One thing at a time.” and supporting line are centered beneath the item. |
| [Filtered one-item view](field-one-filtered.png) | Returning from an empty filter restores the selected tip in the DOs view. |
| [Empty All in Light Mode](field-zero-light.png) · [Empty All in Dark Mode](field-zero-dark.png) | All retains “Do / Avoid” and “Nothing here yet.” |
| [Empty DOs](field-zero-dos.png) · [Empty AVOIDs](field-zero-avoids.png) | Each displays its filter-specific copy while the other type still has a stored item. |
| [Narrow Dark Mode at Accessibility Extra Large](field-dark-accessibility.png) | The tip wraps and both navigation buttons remain available. Previous was exercised at this size. |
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

The **Show help in Field with one item** preference keeps its existing stored value. Tips use the item-details guide entries directly. The full guide remains available in details. Previous and Next cycle through the entries and keep the selection during navigation within the current session. Empty views use the current filter's copy, and two or more visible items use the normal layout. UI tests exercise both preference values, tip navigation in both directions, retaining a tip across filters and details, the full details guide, and the existing filter grip, scrolling, marking, and Timeline return. Creation and existing-target tests continue to pass.

## Known limitations

The five-column Field retains the established title size cap at Accessibility Large. Long titles can hyphenate, and a long tip can require vertical scrolling at larger text sizes. Tips change via labeled Previous and Next buttons. Selection resets when the app relaunches. The icon uses universal iOS artwork in both appearances. Dev is distinguished by its app label and bundle identity. A modified working tree is identified as such in About. Builds from exports without Git show the source as unavailable, and changes detected between the build phases show a changed-source state.

No final v0.4.1 tag or release was created. No device installation, App Store upload, or TestFlight upload was performed.
