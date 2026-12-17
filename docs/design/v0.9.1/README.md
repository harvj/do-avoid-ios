# Do/Avoid v0.9.1 contextual New Item default

Tested source `f7f84f7cb2d023c43176e52822018ca46762a733`. Baseline `109e610` (v0.9.0).

Add New initializes the editable type from the active Field filter. All and DOs open as DO. AVOIDs opens as AVOID. The form applies the selected type's existing theme immediately and retains manual selections during the session. Saving or closing returns to the same filter. The existing schedule starts at Daily, the DO completions picker starts at 1, and AVOID omits the picker. Validation and creation use the existing form and store paths.

## Simulator evidence

| State | Production Light, iPhone 17 (402 pt) | Dev Dark, iPhone 16e (390 pt) |
| --- | --- | --- |
| New Item from All | [DO](new-item-from-all-light.png) | [DO](new-item-from-all-dark.png) |
| New Item from DOs | [DO](new-item-from-dos-light.png) | [DO](new-item-from-dos-dark.png) |
| New Item from AVOIDs | [AVOID](new-item-from-avoids-light.png) | [AVOID](new-item-from-avoids-dark.png) |

The captures come from `FieldInteractionTests/testNewItemDefaultsToActiveFieldFilter` on iOS 26.2. Its `shortMixed` fixture contains a 14-day DO with daily marks and an 11-day AVOID. The test covers validation, manual switching, cancel, Save with an override, filter retention, and reopening with fresh defaults. The [Field capture](field.png) shows Production Release after the in-place upgrade on the iPhone 17 Pro simulator using synthetic history. The Dev header identifies the Dev build. The form uses the normal app flow in both editions.

## Verification

| Suite | Unit | Simulator UI | Failed / skipped |
| --- | ---: | ---: | ---: |
| Production on iPhone 17, Light | 66 passed | 27 passed | 0 / 0 |
| Dev on iPhone 16e, Dark | 67 passed | 28 passed | 0 / 0 |

Both simulator builds, the unsigned DevRelease device build, and the signed Production Release archive and local IPA export passed in Xcode 26.2. The v0.9.0 to v0.9.1 Production Release update preserved byte-identical v7 history before and after launch. The upgrade fixture originated from [legacy-history.json](../../../DoAvoidTests/legacy-history.json) and was migrated to v7 by v0.9.0 before the update.

## TestFlight candidate

Production v0.9.1 build 1 uses `com.jimharvey.DoAvoid` and team `522376PKLR`. Strict local signature verification passed. The exported IPA contains the tested source SHA and privacy manifest. Its SHA-256 is `09cf7be3e5a60017c713cd46d756b8c798ede6e0d43c1b531292b8ff9cda09ba`.

The local archive and IPA are under `DerivedData/TestFlightProduction/0.9.1-1/verified/`. App Store Connect processing and external beta review remain pending owner-authorized delivery.

## Physical iPhone

The Personal Team installer updated the existing `com.jimharvey.DoAvoid.dev` app in place to Dev build `2542.19.13`. The phone accepted the install and reported that it was locked when Xcode tried to launch the app. The installed candidate is ready for the owner to open and test on the phone.
