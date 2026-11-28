# Glass Field, fourth pass

Tested source commit `99b5de8e11d704ff3c913fbab585c488bc4273b6`. Captured on iOS 26.2 using disposable iPhone 17 Pro and iPhone 16e simulators.

## Same-color calibration

All four captures use the same five green Level 4 DOs. The thumbnails are shown at about iPhone point width. Open each image for the full simulator capture.

| Flat | Third-pass Combined |
| --- | --- |
| <a href="calibration-flat.png"><img src="calibration-flat.png" width="370" alt="Flat, five green panes"></a> | <a href="calibration-combined.png"><img src="calibration-combined.png" width="370" alt="Third-pass Combined, five green panes"></a> |

| Reflection map, selected | Optical variation |
| --- | --- |
| <a href="calibration-map.png"><img src="calibration-map.png" width="370" alt="Window reflection map, five green panes"></a> | <a href="calibration-optical.png"><img src="calibration-optical.png" width="370" alt="Bent optical returns, five green panes"></a> |

The map makes the window grid apparent at rest. The mullion falls at a different height across the five bars, and some bars receive a broader patch of light. Third-pass Combined reads mainly as edge depth at this size. The optical experiment bends two offset reflected boundaries procedurally. Its curved band was less convincing as an environmental reflection.

Stephen Robeck’s side-by-side glazed and unglazed print shows how window geometry and secondary reflected streaks can remain recognizable over detailed paper. Tru Vue’s museum lighting examples show how strong reflections can obscure artwork, especially over dark backing. The candidate uses an original, localized reflection map with soft edges to retain the progression palette and readable type. [Glazed print comparison](https://stephenrobeckphotographs.com/overview) · [Tru Vue museum lighting examples](https://tru-vue.com/wp-content/uploads/sites/5/2025/11/museum-lighting-poster.pdf)

The map is a 384 × 512 transparent image generated offline with `swift scripts/make-glass-reflection.swift Assets.xcassets/GlassWindowReflection.imageset/window.png`. One SwiftUI Canvas per Glass pane samples it in Field coordinates with a 174-point vertical repeat. Stable UUID parameters vary the sample horizontally and vertically, and vary its strength. The identity parameters survive filtering and reordering. A move within the Field can expose another part of the same lighting pattern. There is no runtime randomness or history write. Repeat geometry is most apparent on a tall single pane, where the window can be seen twice. Lighting is fixed and simulated.

Dev can select the variants with `SIMCTL_CHILD_DOAVOID_GLASS_REFLECTION=combined|map|optical` passed to `xcrun simctl launch` as an environment variable. Each value is used in a separate launch. The installed production build uses the map when Glass is selected. Flat remains the default.

## Production captures

- [Mixed Field, Flat](field-flat.png) and [mixed Field, Glass, Light](field-glass.png) use identical history and include gold, pale and dark green, and both AVOID status symbols.
- [Mixed Field, Glass, Dark](field-glass-dark.png) and [single pane on iPhone 16e](field-glass-narrow.png) show the same treatment at different appearance and layout settings.
- [Rest](glass-press-rest.png), [held](glass-press-held.png), [released](glass-press-released.png), and [simulator recording](glass-press.mp4) show an actual held press. While held, the highlight dims and shifts by approximately four points as the edge depth compresses. The title's pixel bounds stayed fixed through all three frames. The native accessibility value changed to “DO completed today” on release.

## Verification

| Configuration | Unit tests | Simulator UI tests | Simulator build | Unsigned device build |
| --- | ---: | ---: | --- | --- |
| Production | 40 passed | 6 passed on iPhone 17 Pro | Release passed | Release passed |
| Dev | 41 passed | 6 passed on iPhone 16e | DevRelease passed | DevRelease and DevDebug passed |

The existing suites exercised UUID stability under filtering and reordering, press cancellation without a daily mark, scrolling and quick filtering, daily marking and details, appearance persistence, accessible controls, and the Reduce Motion policy. The Flat Field region matched the v0.4.1 reference pixel for pixel on the same fixture. Both Light and Dark captures were reviewed at approximately iPhone size. Haptic output and full VoiceOver navigation were outside this simulator review.

The single reflection asset is 27 KB on disk and about 0.75 MiB as decoded RGBA. Two alternating cold launches per mode on the same iPhone 17 Pro simulator used 28 synthetic active items. Across five-second idle samples, host process CPU time advanced by about 0–0.01 seconds, and resident memory was about 244 MiB for Flat and 249 MiB for Glass. This is a small simulator spot check. It does not measure GPU frame timing or physical iPhone rendering performance.

The candidate is for owner visual review. The window pattern is easy to see on green and gold in the fixture and is fainter on the darkest green. The perceived realism of the fixed pattern and the physical haptic feel remain open for owner review.
