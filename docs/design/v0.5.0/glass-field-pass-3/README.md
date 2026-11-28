# v0.5.0 Glass Field, third pass

Tested source `11baf9b1ea5ada2a4d106432f451be8df0bcd4ad` on iOS 26.2. The second-pass Balanced edges now enclose a **Combined** surface reflection. Flat is still the default. These are actual simulator captures.

| Flat | Selected Glass |
| --- | --- |
| ![Flat Field](field-flat.png) | ![Combined Glass Field](field-glass.png) |

## Calibration at iPhone size

The Dev comparison uses the same iPhone 17 Pro viewport, Light Mode, and five DOs with 35 successive marks on 60-day targets. Each bar is Level 4 and has the same paper color. The fixtures were created with the deterministic helper in [the progression review](../../progression-v0.1/make-fixture.py), using the titles shown in the screenshots.

| Second-pass edges | A. Environment | B. Individual | C. Combined |
| --- | --- | --- | --- |
| ![Second-pass Balanced edges](glass-edges.png) | ![Shared environment](glass-environment.png) | ![Individual panes](glass-individual.png) | ![Combined panes](glass-combined.png) |

The shared light alone appeared as a continuous wash. Individual reflections differentiated the panes, but the isolated highlights looked less related. Combined gave the stack a continuous lighting direction with smaller changes in where each pane catches the light. The final effect remains deliberately restrained. A small pane or pale paper makes the surface reflection less obvious than on the five green bars.

For Dev calibration, set `SIMCTL_CHILD_DOAVOID_GLASS_REFLECTION` to `edges`, `environment`, `individual`, or `combined` when using `xcrun simctl launch`, with Glass selected. Production always uses Combined.

## Optical model

Two soft elongated highlights are sampled in the named Field content coordinates. Their centers are at 79% and 56% of the width and 250 and 290 points down the stack. The primary highlight uses 15% peak opacity before pane and contrast adjustments. The secondary uses 40% of that intensity. Scrolling moves the stack and its light together. When a pane changes position through sorting or filtering, it samples a different part of that shared light.

Each pane derives the location, spread, and intensity of two local highlights plus up to half a point of edge-depth variation from its existing UUID. The UUID bytes go through fixed integer mixing. There is no runtime randomness or texture storage. Pane parameters follow the item across reorder, filter, marking, details, and relaunch. The acceptance fixture's five right-interior samples showed mean RGB channel changes of 11.10, 15.65, 15.11, 16.98, and 4.79 out of 255 against the edges-only capture.

The existing edge compression also lowers highlight intensity by 24% and settles the reflection by two points at full press. The paper and its content keep their original geometry. White-ink bars reduce surface reflection strength to 45% of the normal amount to protect the print. The Canvas is clipped to the bar. It uses up to four soft surface gradients plus the existing edge optics, with no blur, shader, or continuous animation.

## Press and accessibility

[Rest](glass-press-rest.png) · [Held](glass-press-held.png) · [Released](glass-press-released.png) · [Simulator recording](glass-press.mp4)

The hold changed the interior reflection, and the sampled title bounds remained stationary. The daily check appears after release. The Flat Field region matched the v0.4.1 reference pixel for pixel on the same fixture. Reduce Motion applies the optical change without interpolation, and the existing haptic remains gated on a successful daily change.

[Dark Mode with mixed colors and gold](field-glass-dark.png) · [iPhone 16e at Accessibility Extra Large](field-glass-accessibility.png)

## Verification and limits

- Production passed 40 unit tests and 6 UI tests. Dev passed 41 unit tests and 6 UI tests. Tests cover deterministic pane identity after filtering and reorder, plus the existing press cancellation, motion, scrolling, quick filtering, marking, and details checks.
- Production Release and DevRelease simulator builds passed. Unsigned Production Release, DevRelease, and installer DevDebug device builds passed.
- The visual review covered Light and Dark Mode, iPhone 17 Pro, and iPhone 16e at standard and accessibility text sizes. No frame-rate benchmark or physical haptic assessment was performed.
- No v0.5.0 tag or release was created. The physical iPhone was untouched. Hardware evaluation can follow owner review.
