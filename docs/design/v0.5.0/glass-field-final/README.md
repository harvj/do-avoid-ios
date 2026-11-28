# Diffuse Glass release candidate

Tested source commit `a6f6a9845ecf5c21715f8aa4c16d50f42751beab`. Screenshots and recording are actual SwiftUI captures on iPhone 17 Pro and iPhone 16e simulators running iOS 26.2.

## Flat and Diffuse

| Flat, default | Diffuse Glass |
| --- | --- |
| <img src="field-flat.png" width="370" alt="Flat Field with mixed levels and a gold completed item"> | <img src="field.png" width="370" alt="Diffuse Glass Field with mixed levels and a gold completed item"> |

- [Diffuse in Dark Mode](field-dark.png)
- [Five same-color Level 4 panes](diffuse-calibration.png)
- Tall single pane on iPhone 16e [at rest](single-rest.png), [held](single-held.png), and [released](single-released.png)
- [Actual simulator press and release recording](glass-press.mp4)
- [Historical fifth-pass calibration](../glass-field-pass-5/)

## Rendering and verification

Both builds use the owner-selected fifth-pass Diffuse map when Glass is enabled. The map is byte-for-byte the evaluated asset. Each item samples it once using its existing stable identity; the sample depends on pane size and press compression and has no dependency on scroll offset or list order. The balanced edge depth, printed layout and native press path are carried forward. The app bundles one reflection and has no calibration overrides.

The final Dev Field region matched the fifth-pass Diffuse calibration pixel for pixel on the same five-item fixture, even with the former Mixed and Pronounced overrides set. The Flat comparison matched the corresponding v0.4.1 Field region pixel for pixel. The title bounds were identical at rest, during hold and after release, when the accessibility value updated to “DO completed today.”

| Configuration | Unit tests | Simulator UI tests | Simulator build | Unsigned device build |
| --- | ---: | ---: | --- | --- |
| Production | 40 passed | 6 passed on iPhone 17 Pro | Release passed | Release passed |
| Dev | 41 passed | 6 passed on iPhone 16e | DevRelease passed | DevRelease and DevDebug passed |

Coverage includes appearance persistence, the Reduce Motion animation policy, release and cancellation, accessibility labels and activation through native controls, scrolling and quick-filter interactions, and identity stability after filtering and reordering. The iPhone 17 Pro and iPhone 16e captures were inspected at phone size. Physical haptic feel and wireless signing and installation remain for the device cycle.

## In-place iPhone evaluation

After owner approval, use the existing Personal Team installer from a clean checkout. With the paired iPhone reachable over Wi-Fi, run `./scripts/install-dev-iphone.sh`. Add `--device NAME_OR_ID` if needed. The candidate uses the existing Dev bundle identifier `com.jimharvey.DoAvoid.dev` and storage schema so it can update the existing Dev installation in place. Leave the existing app installed to retain local history and preferences.
