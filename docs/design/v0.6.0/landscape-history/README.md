# Landscape history and reconciliation

Tested source commit `9eab165ac11c34e2f8b8126ae1faf10ec7190ee6`, based on published v0.5.1. The screenshots and recording are from the native app on an iPhone 17 Pro simulator using isolated fixtures. PNG orientation was normalized for viewing.

## Simulator evidence

| Capture | What to inspect |
| --- | --- |
| [Flat DO history](field.png) | Recent dates open at Today. Daily reading has a missing mark at the end, Lunch walk reaches gold and later returns after an archive gap, and Evening sketch regresses and recovers. |
| [Flat AVOID history](flat-avoid.png) | Same date range and viewport, with confirmed, violated, and provisional days. |
| [Reconciliation preview](flat-preview.png) and [saved history](flat-saved.png) | A previously unmarked reading day advances the item to Level 2. The pencil identifies the unsaved cell. |
| [Diffuse Glass at rest](glass-do.png) and [held](glass-pressed.png) | Adjacent panes use separate reflections. The held pane compresses while its printed surface stays in place. |
| [Glass pending edit](glass-pending.png) | A change is still staged and can be saved or canceled. |
| [Older DOs](glass-older.png), [older AVOIDs](glass-avoid-older.png), and [vertical scroll](glass-vertical.png) | Both type selections stay aligned in the same multi-year calendar. Date and name rails stay visible in their respective axes. |
| [Interaction recording](interactions.mp4) | Holds and releases a Glass cell, stages an edit, cancels it, scrolls both axes, and switches type at an older date. |

## Behavior

Landscape opens a single local civil-day calendar from the earliest surviving item creation date through Today. The range and viewed date are shared by DOs and AVOIDs. A row includes the item's retained practice periods, including earned gold and later reactivation. Inactive dates are neutral. Missing DO marks show an empty symbol even though the production engine applies its usual missed-day rule. Provisional AVOID days retain their provisional color contribution and have a distinct symbol. When historical bounds cannot be established, the chart shows uncertainty and prevents editing those cells.

Past unresolved cells can be staged through the cell action. Existing confirmed records and Today are read-only in this workspace. The chart replays the affected item immediately. Save validates the draft and commits it as one batch. Cancel drops the batch. Changing type or rotating to portrait preserves the draft in the current session. The work uses the existing storage schema and does not rewrite previously earned achievements.

Glass shares the portrait Diffuse resource, compression optics, and Reduce Motion policy. The item ID and civil date determine optical variation. Interactive cells respond to a held touch and cancel when the interaction turns into a scroll. Only changes to a pending value request haptic feedback.

## Verification

The Production suite ran on iPhone 17 Pro and the Dev suite on iPhone 16e. The unit suite covers long civil-day ranges, month and year boundaries, daylight saving, leap day, historical replay, archive and reactivation, and atomic draft validation. The UI suite covers initial position, both scroll axes, selector alignment, shared drafts, rotation, Save, Cancel, and Glass held touch.

| Configuration | Unit tests | Simulator UI tests | Simulator build | Unsigned device build |
| --- | ---: | ---: | --- | --- |
| Production | 52 passed | 14 passed | Release passed | Release passed |
| Dev | 53 passed | 14 passed | DevRelease passed | DevRelease and DevDebug passed |

The 25-row, 1,601-date replay fixture took approximately 54 ms in Production and 55 ms in Dev in the unit run. These are model replay measurements. The long-history UI test scrolled the actual chart, which instantiates only the visible rows and columns plus a buffer and shares one reflection asset across panes. No device GPU frame-time measurements were taken.

Some older incomplete archive and restore operations did not retain both date boundaries. Where the store still has an ambiguous boundary, the chart marks it unavailable. A gap whose date boundaries were already discarded cannot be recovered from the remaining records. Physical haptics and manual VoiceOver speech remain unverified. The simulator tests exercise accessibility labels and activation.

### Reproduce the history UI tests

Run from the repository root with Xcode 26.2 and an iPhone 17 Pro simulator installed. The test fixtures use isolated app storage.

```sh
xcodebuild -project DoAvoid.xcodeproj -scheme DoAvoid -configuration Debug \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro' \
  -parallel-testing-enabled NO -only-testing:DoAvoidUITests/HistoryInteractionTests \
  -resultBundlePath /tmp/doavoid-history-review.xcresult test
xcrun xcresulttool export attachments --path /tmp/doavoid-history-review.xcresult \
  --output-path /tmp/doavoid-history-review-attachments
```

Use a fresh result bundle path on repeated runs. For Dev, use scheme `DoAvoid Dev` and configuration `DevDebug`.
