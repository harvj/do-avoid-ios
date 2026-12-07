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

1. In [Apple Developer Certificates, Identifiers & Profiles](https://developer.apple.com/account/resources/identifiers/list), select team `522376PKLR` and confirm that the explicit `com.jimharvey.DoAvoid` App ID is present. Xcode obtained a matching Store profile during export. If the ID is present, reuse it. If access or ownership looks different, resolve that with the Account Holder before proceeding. [Register an App ID](https://developer.apple.com/help/account/identifiers/register-an-app-id/)
2. In [App Store Connect](https://appstoreconnect.apple.com/), select the paid team. The Account Holder should resolve any outstanding agreements. In **Apps**, check for an existing record by bundle ID, including any removed app records. Open the existing record if present. Otherwise use **+ → New App** and enter iOS, Do/Avoid if available, English (U.S.), `com.jimharvey.DoAvoid`, and SKU `doavoid-ios`. Set the category to Productivity. The owner should authenticate and complete prompts directly with Apple. Record existence, name availability, and build-number availability have not been independently confirmed. [Create an app record](https://developer.apple.com/help/app-store-connect/create-an-app-record/add-a-new-app)
3. Confirm build 1 has never been delivered for this version, verify the export-compliance answer, and create a small internal group with manual build assignment. After separate upload approval, open the verified archive in Xcode Organizer, select **Distribute App → TestFlight Internal Only**, verify the Production app, team, version and build, and deliver. This internal-only build cannot go to external testers or App Review. Use a separate, explicitly approved distribution build for those later stages. [Xcode distribution](https://developer.apple.com/documentation/Xcode/distributing-your-app-for-beta-testing-and-releases) · [Add internal testers](https://developer.apple.com/help/app-store-connect/test-a-beta-version/add-internal-testers/)
4. Wait for processing, resolve any compliance prompts, and manually assign the build to the internal group. On the owner’s phone, install only the separately approved Production beta. Verify the Dev install and history are still present, then exercise the Production smoke and accessibility checks below. Keep the current Dev install and its data in place.
5. For v1.0, configure the shared `support@harvj.com` mailbox, publish the [privacy policy](privacy-policy.md) and [support copy](support.md) at the planned URLs on [the Do/Avoid website](https://harvj.com/do-avoid), add an accessible privacy-policy link in the app, complete the App Store disclosures and age-rating questionnaire, and attach the approved store assets. Recheck Apple’s submission requirements at that time. [App Review Guidelines](https://developer.apple.com/app-store/review/guidelines/) · [Build upload requirements](https://developer.apple.com/help/app-store-connect/manage-builds/upload-builds/)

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

The Production Release simulator update from v0.8.1 to v0.9.0 retained the v7 snapshot and its item and entry IDs. A separate v6 fixture migrated to v7 on iPad, keeping the original bytes. On iPhone the Release app recovered a validated backup after intentional corruption of its temporary primary snapshot. No personal app data was used in these checks.

The first internal TestFlight build is locally ready for Apple processing after the owner confirms the app record and authorizes upload. The owner's phone was left untouched. The public landing page is reachable. The support and privacy URLs still need publishing, and the proposed shared mailbox needs setup.
