# v0.9.1 unified usability and Help candidate

Tested source `5c8f94450bca40ade6e206bf12c87b68e1df6dea`. The v0.9.0 (2) TestFlight archive records `3970600bffbb8945e359a3f69b7e2545e67ccd67`. This candidate includes the contextual New Item default and the consolidated Help experience.

Add New initializes the editable type from the active Field filter. The existing item details disclosure has become a Help link. The one-visible-item Field keeps the familiar quiet message and adds a small Help link under it. Both use the same canonical URL and system browser. Empty and multiple-visible-item states have no contextual link. The obsolete preferences key is no longer read, and no stored preferences need to be rewritten.

## Evidence

- [Production Release Field after in-place upgrade](field.png)
- [Production Flat Field in Light Mode](one-item-help-flat-light.png) and [narrow Dev Diffuse Glass Field in Dark Mode](one-item-help-glass-dark.png)
- [Existing item details placement](details-help-flat-light.png) and [Field settings](field-settings-dark.png)
- [Narrow Field at Accessibility Medium Dynamic Type](field-help-accessibility-text-dark.png)
- [AVOIDs filter opens a new AVOID](new-item-avoid.png)

The Help fixtures use the normal Production and Dev app flows with fictional history. A 14-day marked DO and an 11-day AVOID exercise the one-visible-item state under both filters. Both old preference values give the quiet presentation. Tests check the link in the accessibility tree, tap it using accessibility identifiers, and verify Safari comes to the foreground from both entry points. A separate unit assertion verifies the exact URL. The Dev header identifies the Dev edition. Manual VoiceOver speech and physical-device behavior remain unverified.

## Verification

| Suite | Unit | UI | Failed / skipped |
| --- | ---: | ---: | ---: |
| Production, iPhone 17 Pro Light | 67 passed | 28 passed | 0 / 0 |
| Dev, iPhone 16e Dark | 68 passed | 29 passed | 0 / 0 |

The final exact-source suites passed on iOS 26.2. The existing and new tests cover all Field filters, manual type changes, settings, count and schedule defaults, persistence, landscape corrections, retirement, and recovery. Earlier runs identified a simulator rotation problem and an intermittent Safari-to-app handoff in the browser test. The final run used isolated simulator workers, and the browser test starts the two Help scenarios from clean launches.

## Build and release

Both simulator builds, the unsigned DevRelease device build, and the Production Release archive and App Store Connect IPA export succeeded. The Production bundle identifier remains `com.jimharvey.DoAvoid`. The IPA has a valid Apple Distribution signature, embeds the tested source commit, and uses the regular App Store Connect export. Build number **2** is proposed for version **0.9.1**. The local artifacts are under `DerivedData/TestFlightProduction/0.9.1-2/verified/`. The IPA SHA-256 is `b9b927404622aa139a0ebb05e9e90a28ba09c907a69e36fddec1476fdcc1a4c8`.

The Release simulator update from v0.9.0 retained byte-identical v7 history both before and after launching the unified candidate. The test used synthetic history and did not involve the owner's phone.

[Auth owns the guide](https://github.com/harvj/auth/pull/67). Before external TestFlight distribution, verify anonymous HTTP 200, guide assets, and stable topic anchors at `https://harvj.com/do-avoid/guide` on production ingress. The guide URL still returned 404 during qualification. No phone install, upload, or distribution was performed for this candidate.
