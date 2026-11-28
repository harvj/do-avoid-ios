# Glass Field, fifth pass

Tested source `cf821e68ef9134eaa6028c553c0f23c7b77be3f7`. Actual SwiftUI captures from iPhone 17 Pro and iPhone 16e simulators on iOS 26.2.

## Same-color calibration

The four captures use the same five Level 4 DOs. Review the screenshots at roughly phone width.

| Fourth-pass window | Diffuse |
| --- | --- |
| <img src="calibration-map.png" width="370" alt="Fourth-pass window map on five green panes"> | <img src="calibration-diffuse.png" width="370" alt="Diffuse abstract reflection on five green panes"> |

| Streaked | Mixed, selected |
| --- | --- |
| <img src="calibration-streaked.png" width="370" alt="Streaked abstract reflection on five green panes"> | <img src="calibration-mixed.png" width="370" alt="Mixed abstract reflection on five green panes"> |

Diffuse produces broad light with fewer cues to the intervening surface. Streaked adds curved highlights that sometimes draw attention away from the item. Mixed retains soft, visible highlights and variation among the five green panes while the edge depth continues to define the glass. The dark green bar in the mixed fixture shows a fainter effect.

The original maps are generated with `swift scripts/make-abstract-glass-reflections.swift Assets.xcassets`. The generator combines asymmetric warped light lobes and finite curved accents. The streak contributions are zero for Diffuse, strongest for Streaked, and intermediate for Mixed. Dev selects a treatment with `SIMCTL_CHILD_DOAVOID_GLASS_REFLECTION=map|diffuse|streaked|mixed` (one value per launch). The window map remains available through that Dev comparison override.

Each pane draws one oversized 384 × 512 map in its local Canvas. The existing UUID-derived material determines horizontal offset, vertical crop, and opacity. That sample has no dependency on absolute scroll or stack position. A taller pane exposes more of the map with no tiling. Compression shifts the map by about four points and dims it by 28% at full press. Edge compression, gesture recognition, haptics, and the printed content use the existing paths. Flat remains the default.

## Selected treatment

- [Mixed progression colors and gold completion, Light](field.png) · [Dark](field-dark.png) · [Flat reference](field-flat.png)
- Tall single pane on iPhone 16e [at rest](single-rest.png), [held](single-held.png), and [released](single-released.png)
- [Actual held press and release recording](glass-press.mp4)

At normal phone size, the tall pane shows a continuous soft highlight without the window repeat. The title's pixel bounds stayed identical through the press sequence. The accessibility state reported the daily completion after release. The Flat Field region matched the v0.4.1 reference pixel for pixel on the same fixture.

## Verification

| Configuration | Unit tests | Simulator UI tests | Simulator build | Unsigned device build |
| --- | ---: | ---: | --- | --- |
| Production | 40 passed | 6 passed on iPhone 17 Pro | Release passed | Release passed |
| Dev | 41 passed | 6 passed on iPhone 16e | DevRelease passed | DevRelease and DevDebug passed |

The existing suites cover stable pane identity through filtering and reordering, cancellation and daily marking, appearance persistence, scroll and filter interactions, accessible activation, and the Reduce Motion policy.

Two alternating launches per renderer on the same iPhone 17 Pro Dev simulator used 28 synthetic active items. Window Glass settled around 249 MiB resident and Mixed around 250 MiB. The process CPU counter did not advance at 0.01-second resolution during the five-second idle samples for either renderer. Mixed adds one texture draw per pane and its selected source image is about 55 KiB on disk and 0.75 MiB decoded as RGBA. The comparison assets are loaded only when selected. This spot check measures host process memory and idle CPU. Scrolling frame times, GPU timing and physical haptics remain unmeasured.

The candidate is for owner visual review. The abstract light is fixed to the pane and remains softer than the old window on the darkest green. Material realism under physical-device display conditions remains an owner review decision.
