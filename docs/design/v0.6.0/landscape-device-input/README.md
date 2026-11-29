# Physical iPhone history interaction investigation

Candidate source `972adb1fa6fbc3fb42b4115fb94506039039d44e`.

The paired iPhone 16 Pro reported iOS 27.2.1 and Do/Avoid Dev `0.6.0 (2524.16.42)` under `com.jimharvey.DoAvoid.dev`. The local installer artifact matched those identifiers and embedded clean commit `6ebd7e998c1a0305b20d42894a0501c44993427b`. That commit is the evidence commit immediately after the editable history source commit `14bf8e93c18258db8c698f32cd636dd6f12edf1d`. The owner reported both failures after installing that build.

The earlier implementation used SwiftUI tile buttons and separate Glass touch observers for each editable tile. It rejected partially visible tiles and configured the scroll pan recognizer with a one-touch maximum. The candidate routes touch-down and touch-up through the calendar's native scroll view, converts to the grid's own coordinates, and cancels the tap on movement, a second touch, or a change of tile before release. Its native pinch recognizer can coexist with the scroll view's native pan recognizer. VoiceOver can still activate a tile separately. The current-cycle model, storage, portrait Field, color and optical rendering rules are unchanged.

Dev builds log under subsystem `com.jimharvey.DoAvoid.dev`, category `HistoryInteraction`, which can be selected for the phone in macOS Console. The trace distinguishes recognizer attachment, the first and second touches, touch cancellation, pinch recognition and final zoom, tile activation, and the draft decision. It includes relative day, kind, and editability without item names or recorded outcomes. Production excludes the logging.

Build `0.6.0 (2524.17.1)` was signed under the existing Personal Team and its provisioning profile was verified against the paired iPhone. Xcode intermittently reported the wireless destination as busy during preparation, so the final artifact used the generic iOS build destination and still passed the specific device provisioning check. The installer checks were stopped before installation and app launch. The physical iPhone still needs the owner's verification. The available simulator uses iOS 26.2, so its results cannot establish the device-specific cause or confirm the repair on iOS 27.2.1.

After installation approval, use the standard in-place update command:

```sh
./scripts/install-dev-iphone.sh
```

Check an open-cycle DO and AVOID yesterday and today in both appearances. Open a closed cycle and verify inspection. Pinch in and out, scroll on both axes, tap again, then preview and cancel a correction. Verify Save with an intended change. If either failure remains, compare that interaction with the Dev trace.

## Simulator review

[Yesterday’s DO editor](yesterday-do.png) · [Flat AVOID calendar](flat-avoid.png) · [Glass at maximum zoom](glass-zoom-max.png) · [Glass at minimum zoom](glass-zoom-min.png)

The focused Dev run observed native tap delivery and activation for yesterday's DO and AVOID. It staged changes to a confirmed AVOID and an unresolved one, then canceled them. The Glass workflow reached both zoom bounds and saved a prior recorded DO correction after switching type and rotating with drafts. These are simulator observations. The captures are from the same app source before the final XCTest-only change that waits for the draft indicator.

[Resting Glass](glass-rest.png) · [Held Glass](glass-held.png). The sampled tile face and failure symbol had zero changes over 6,650 pixels. The top, bottom, and sides changed while the adjacent tile sample stayed fixed.

| Verification | Production | Dev |
| --- | --- | --- |
| Unit tests | 54 passed | 55 passed |
| Simulator UI tests | 16 passed | 16 passed |
| Simulator build | Release passed | DevRelease passed |
| Unsigned device build | Release passed | DevRelease and DevDebug passed |
