# v0.5.0 Glass Field, second pass

Tested source `509dbf3e1e01a0b102d9b1188625debd91f00fc2` on iOS 26.2. These are actual simulator captures. Flat remains the default. The optional Glass appearance now uses **Balanced** optics.

| Flat | Balanced Glass |
| --- | --- |
| ![Flat](field-flat.png) | ![Balanced Glass](field-glass.png) |

## Calibration on iPhone 17 Pro

The same Dev app, fixture, Light appearance, and text size were used for all three captures. The calibration selector exists only in Dev builds. Pass the environment variable `SIMCTL_CHILD_DOAVOID_GLASS_PROFILE` to `xcrun simctl launch` with a value of `subtle`, `balanced`, or `pronounced`. Select Glass in Field display settings.

| Subtle | Balanced | Pronounced |
| --- | --- | --- |
| ![Subtle Glass](glass-subtle.png) | ![Balanced Glass](glass-balanced.png) | ![Pronounced Glass](glass-pronounced.png) |

At iPhone size, Subtle tended to read as a thin seam. Balanced made the bright face, refracted lip, and darker shadow visibly separate from the printed area. Pronounced began to look like trim. Balanced is the shallowest treatment of the three that consistently produced the intended depth across the fixture.

The printed color, text, and symbols stay on the original pane. The new Canvas draws only within narrow strips near the upper and lower edges. A directional reflection sits inside the upper edge, with a separate inner shadow below it. The center receives no tint, blur, or reflection. No gap, outline around the full bar, rounded corner, or floating shadow was added.

## Press evidence

[At rest](glass-press-rest.png) · [Held](glass-press-held.png) · [Released](glass-press-released.png) · [Simulator recording](glass-press.mp4)

A held press compresses the Balanced edge depth from 3.8 to about 1.4 points. Changes in edge reflection and shadow suggest movement toward the paper. Only the optical layer animates. The print underneath is stationary. Release restores the edge depth and the existing button handles the daily state change. The native button cancels when a hold becomes a scroll. Reduce Motion applies the same optical response without interpolation.

In the iPhone 16e press capture, 15,805 pixels changed in the sampled top-edge rectangle while held. The sampled title rectangle had zero changed pixels both while held and after release. The daily check appears after release. Compared with the verified v0.4.1 reference on the same fixture, the Flat Field region had zero changed pixels.

[Dark Mode](field-glass-dark.png) · [iPhone 16e at Accessibility Extra Large](field-glass-accessibility.png)

## Verification and remaining checks

- Production and Dev passed 39 and 40 unit tests respectively, plus 6 UI tests each. The optical-depth test covers all three profiles and Reduce Motion. UI checks cover appearance persistence, frames, hold-and-drag cancellation, scrolling, quick filters, marking and undo, and details.
- Production Release and DevRelease simulator builds passed, as did unsigned Production Release, DevRelease, and installer DevDebug device builds.
- Existing Glass-only native selection haptics remain tied to successful daily changes. Simulator evidence shows the visual response and release. The haptic feel and timing still need physical-device evaluation.
- The drawing runs on visible rows, with animation only for active press changes. No frame-rate benchmark or physical performance measurement was run.
- Storage, progression, gold completion, and Field layout retain their previous behavior. No v0.5.0 tag or release was published and no physical iPhone installation was performed.
