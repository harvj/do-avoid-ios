# Do/Avoid v0.9.0 TestFlight readiness

Application source [`3970600bffbb8945e359a3f69b7e2545e67ccd67`](https://github.com/harvj/do-avoid-ios/commit/3970600bffbb8945e359a3f69b7e2545e67ccd67). Baseline [v0.8.1](https://github.com/harvj/do-avoid-ios/releases/tag/v0.8.1).

The patch sets Production’s installed name to Do/Avoid, adds its encryption declaration, bundles a required-reason privacy manifest, and increments the marketing version to 0.9.0. App behavior, schema v7, app identities, capabilities, and automatic signing are unchanged. The owner confirmed that the paid team is `522376PKLR`, matching the project.

## Release package

| Detail | Verified value |
| --- | --- |
| Production | `DoAvoid` scheme, `Release`, `com.jimharvey.DoAvoid`, Do/Avoid |
| Dev | `DoAvoid Dev` scheme, `DevDebug` and `DevRelease`, `com.jimharvey.DoAvoid.dev`, Do/Avoid Dev |
| Version / build | 0.9.0 / 1 |
| Device families and minimum OS | iPhone and iPad, iOS/iPadOS 16.2 |
| Toolchain | Xcode 26.2 with iOS 26.2 SDK |
| Archive | Xcode automatic signing on the paid team |
| IPA export | Local **TestFlight Internal Only** export, Cloud Managed Apple Distribution and matching Production App Store provisioning profile |
| Entitlements | Production application identity, paid team, beta reporting, and debug attach disabled. The binary has no app-group or iCloud entitlements. |
| Production icon | Opaque 1024×1024 source, compiled Production icons for iPhone and iPad |
| IPA SHA-256 | `5c6568f527d6f21df3d69ca1a913b4c273d1acbd0429a81de87a92466ef37453` |

The archive and IPA are stored locally under `DerivedData/TestFlightProduction/0.9.0-1/`, ignored by Git. The archive uses Apple Development signing and Xcode re-signed the exported IPA for App Store distribution. Local validation checked the exported signature, profile, entitlements, icon assets, minimum OS, build metadata, and the bundled privacy manifest. Apple-side processing and acceptance await an authorized delivery.

Production and Dev use separate app sandboxes and derive their Application Support paths from their own bundle IDs. The Production build excludes Progression Lab and the debug simulator fixture hook. On the same phone, the Production beta can coexist with Do/Avoid Dev. Its first launch opens its own history, so a Dev-only history will remain in Dev.

## App Store Connect and first upload

On December 7, 2026, the signed-in App Store Connect Apps page showed **No Apps**. Apple Developer membership showed team `522376PKLR`. The locally exported IPA contains an Apple-issued explicit Store profile for `522376PKLR.com.jimharvey.DoAvoid`, so the Production App ID already exists. No app record or identifier was created during this check.

1. In [App Store Connect → Apps](https://appstoreconnect.apple.com/apps), recheck the app list on the paid team. Reuse any record that already has `com.jimharvey.DoAvoid`. If the list is still empty, choose **+ → New App**, select iOS, enter **Do/Avoid** subject to name availability, select **English (U.S.)**, choose the existing **`com.jimharvey.DoAvoid`** from the bundle ID dropdown, and enter SKU **`doavoid-ios`**. Select **Full Access** if the individual account should give its team users access, or restrict access to the intended testers and administrators. Set the primary category to Productivity under App Information. If the exact bundle ID is absent from the dropdown, verify the selected team before making any changes in Apple Developer. [Create an app record](https://developer.apple.com/help/app-store-connect/create-an-app-record/add-a-new-app)
2. Confirm that version 0.9.0 build 1 is unused. The Account Holder handles any outstanding agreements and Apple sign-in or two-factor prompts. Use the existing Xcode account for team `522376PKLR`. Complete any export-compliance prompts for the actual build. Create an internal group with manual build assignment. [Build upload requirements](https://developer.apple.com/help/app-store-connect/manage-builds/upload-builds/)
3. After explicit upload approval, open the verified archive in Xcode Organizer and choose **Distribute App → TestFlight Internal Only**. Confirm **Do/Avoid**, `com.jimharvey.DoAvoid`, team `522376PKLR`, and **0.9.0 (1)** before delivering. Wait for processing, then assign the build manually to the approved internal testers. Check Production first launch and verify the existing Dev install and data are still present. [Xcode distribution](https://developer.apple.com/documentation/Xcode/distributing-your-app-for-beta-testing-and-releases) · [Internal testers](https://developer.apple.com/help/app-store-connect/test-a-beta-version/add-internal-testers/)

### External beta and Auth dependencies

Build 1 is internal-only. After internal qualification and separate authorization, archive the approved Production source with the next unused build number and use Organizer’s **App Store Connect** upload route without opting into **TestFlight Internal Only**. Use the same app record. Under **TestFlight → Test Information**, enter the [beta copy and test instructions](store-metadata.md), verified feedback email, and the owner’s beta-review contact. There is no sign-in requirement for the app. Create an external group, attach the new build, enter **What to Test**, and submit it to TestFlight App Review after approval to proceed. Invite testers after Apple approves the build and the owner authorizes distribution. [External testers](https://developer.apple.com/help/app-store-connect/test-a-beta-version/invite-external-testers/) · [Test information](https://developer.apple.com/help/app-store-connect/test-a-beta-version/provide-test-information/)

| Auth dependency | When needed |
| --- | --- |
| `support@harvj.com` | Auth must verify the shared inbox before it is used as the external TestFlight feedback and invite reply-to address. Internal upload can proceed without it. |
| `https://harvj.com/support` | Verify before entering the support URL for App Store submission or sharing it with testers. |
| `https://harvj.com/privacy` | Verify before publishing it as a beta privacy link or using it for App Store submission. Add an accessible in-app privacy link to the verified page before App Review. |

Auth owns the mailbox and shared pages. Their status is pending Auth verification. For the App Store submission, also complete the disclosures, age-rating questionnaire and any required territory compliance. [App Review Guidelines](https://developer.apple.com/app-store/review/guidelines/)

## Production audit

| Area | Evidence and disposition |
| --- | --- |
| First run and item creation | Release first-run capture and Production UI coverage of Field help, empty filters, DO and AVOID creation, weekly schedule, and daily requirement changes. |
| Daily counts and history | Native UI coverage for cyclic daily counts, Flat/Glass, editable history previews, Save/Cancel, and read-only closed history. Unit tests exercise partial, pending, finalized and changed-requirement days. |
| Progression and lifecycle | Store regression tests cover progression, regression, recovery, retirement and Resume. Field UI exercises warnings, establishment and starting another cycle. Progression Lab is Dev-only. |
| Appearance and accessibility | Release captures use both system themes. Automated UI coverage checks button semantics, values, larger Dynamic Type and native gestures. Manual spoken VoiceOver, haptics and real-device behavior remain to be qualified. Avoid declaring App Store accessibility support based only on automation. |
| Persistence | The primary snapshot and previous valid backup are in bundle-specific Application Support. Storage tests exercise migration, backup restore, corrupt evidence retention and write failures. There is no standalone export or cross-edition import. |
| iPad and older OS | The app declares iPad and a 16.2 minimum, but the test hosts run iOS 26.2. On regular-height iPad windows the portrait Field remains active after rotation because calendar routing uses a compact vertical size class. Activity history is available from item details. Qualify supported iPad layouts and representative minimum-OS devices before v1.0. |
| Privacy | Source and binary inspection found no app network path, tracking, accounts, analytics, ads, StoreKit integration, third-party packages, or embedded SDKs. The app uses `@AppStorage` for first-party preferences, declared as UserDefaults reason `CA92.1`. Local app data may be included in device backup or transfer depending on Apple settings. [Required-reason APIs](https://developer.apple.com/documentation/bundleresources/describing-use-of-required-reason-api) |

See [store metadata and review copy](store-metadata.md) for the owner-ready registration values, listing, screenshot plan, review notes, and beta description. Optional copy and polish do not gate internal TestFlight. The App Store Connect record and separate upload authorization gate first delivery. The public URLs, in-app privacy link, platform qualification, and App Store compliance metadata are v1.0 gates.


## Simulator evidence

| Capture | What it shows |
| --- | --- |
| [Field](field.png) | iPhone 17 Pro Max, Light and Diffuse Glass, 1320×2868 |
| [Medium iPhone Field](field-iphone-medium.png) | iPhone 17 Pro, Light and Diffuse Glass, 1206×2622 |
| [iPad Field](field-ipad.png) | 13-inch iPad Pro, Dark and Flat, 2064×2752 |
| [First-run iPhone](first-run-iphone.png) and [first-run iPad](first-run-ipad.png) | Real empty Production Release interface in Light and Dark |
| [Recovery notice](backup-restored.png) | Production Release detects an invalid primary and restores the valid backup |

The filled Field examples use fictional dates relative to capture day. The iPhone sample includes a six-day reading practice, a four-count DO with full, missed, and partial days, and an AVOID with a violation and recovery. The iPad sample uses a six-day walking practice that recovered after missing a day, a newer sketching practice, and an AVOID with a prior violation. All images show the Production Release app. Store PNGs preserve their native dimensions with the alpha channel removed. [Apple screenshot specifications](https://developer.apple.com/help/app-store-connect/reference/app-information/screenshot-specifications/)

The [calendar](history-calendar.png) and [narrow Field](field-narrow-dev.png) are additional regression captures from the Production Debug and Dev Debug UI suites. They are verification evidence. Use the three Release Field PNGs for the store listing.

## Verification results

| Suite | Unit | Simulator UI | Failed / skipped |
| --- | ---: | ---: | ---: |
| Production on iPhone 17 Pro, iOS 26.2 | 66 passed | 26 passed | 0 / 0 |
| Dev on iPhone 16e, iOS 26.2 | 67 passed | 27 passed | 0 / 0 |

Both simulator builds, the Production Release device archive, the unsigned Production build and unsigned DevRelease device build passed. The exact signed IPA also passed strict local signature and payload checks. The repo has no configured GitHub Actions workflow. These are local Xcode results.

The handoff reran both complete suites at `004799ad04439cafbc8394637ab960b7ecd46224` with the same totals above and revalidated the existing signed archive and IPA. That verification commit differs from the application source commit only in readiness documentation and screenshots. The handoff changes only the runbook and store metadata. The tested application source and IPA digest are unchanged.

The Production Release simulator update from v0.8.1 to v0.9.0 retained the v7 snapshot and its item and entry IDs. A separate v6 fixture migrated to v7 on iPad, keeping the original bytes. On iPhone the Release app recovered a validated backup after intentional corruption of its temporary primary snapshot. No personal app data was used in these checks.

The first internal TestFlight build is locally ready for Apple processing after the owner creates or confirms the App Store Connect record and authorizes upload. The owner's phone was left untouched.
