# Do/Avoid v0.8.1 daily reset

Tested application source [`034a82562d0b021eeba9a4df001b88afe746ffdc`](https://github.com/harvj/do-avoid-ios/commit/034a82562d0b021eeba9a4df001b88afe746ffdc).

The Field cycles through zero to the daily requirement and back to zero. A reset records the before and after counts as correction evidence and replays the day as pending. An unacknowledged trophy earned on that date can be reversed and earned again. Prior dates, acknowledged trophies, and closed cycles retain their existing behavior.

## Simulator captures

Drink Water starts four days before Today with a full completion, a partial day, a miss, and another partial day. The test then taps the live Field to reach 4/4, captures the completed state, and taps once more to reset it to 0/4. Take Meds remains at 1/2 during the captures as a comparison. The test completes Drink Water again after the reset.

| Appearance | Complete | Reset |
| --- | --- | --- |
| Flat Light, iPhone 17 Pro | [4/4](field-complete-flat-light.png) | [0/4](field-reset-flat-light.png) |
| Diffuse Glass Light, iPhone 17 Pro | [4/4](field-complete-glass-light.png) | [0/4](field.png) |
| Flat Dark, iPhone 16e | [4/4](field-complete-flat-dark.png) | [0/4](field-reset-flat-dark.png) |
| Diffuse Glass Dark, iPhone 16e | [4/4](field-complete-glass-dark.png) | [0/4](field-reset-glass-dark.png) |

The captures use the normal Field on iOS 26.2. The Dev header is visible in Dark Mode and Progression Lab is inactive. Reproduce the captures with `HistoryInteractionTests.testDailyCountEvidenceFlat` and `testDailyCountEvidenceGlass`. The capture tests let the existing Field transition settle before attaching the images.

## Verification

| Complete suite | Unit | Simulator UI | Failed or skipped |
| --- | ---: | ---: | ---: |
| Production | 66 passed | 26 passed | 0 |
| Dev | 67 passed | 27 passed | 0 |

The two capture tests passed again in each system appearance. Tests cover all four counts, replay at L0 and on a trophy-earning day, correction provenance, restart persistence, backup restoration, and activation and count values through the native accessibility button. The simulator in-place upgrade from v0.7.0 Dev preserved the app data and wrote a v7 backup. The patch continues using storage v7.

Both simulator builds and both unsigned device builds passed. Dev build `2526.18.12` was signed with the existing Personal Team, and its signature and provisioning for the paired iPhone were verified. Spoken VoiceOver output and haptics still need physical-device verification. The patch was prepared for in-place installation and awaits approval to install or publish.
