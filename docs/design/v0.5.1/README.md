# Do/Avoid v0.5.1 candidate

Tested source `56eb8370103c383d910bfaec675820671b78d960`. These are actual production SwiftUI screenshots captured on the iPhone 17 Pro simulator, iOS 26.2. Production UI tests ran on iPhone 17 Pro and Dev UI tests on iPhone 16e.

## Simulator review

- [New Item](new-item.png) has the same DO and AVOID creation controls and no duration selector.
- [Diffuse Field](field.png) and [Flat Field](regression-flat.png) show the same active, provisional and gold states. For the same fixture with 30-day histories, both compared Field regions matched v0.5.0 pixel for pixel.
- [Gold completion with one trophy and Continue/Stop](completion-choice.png).
- [The same item at Level 1 after Continue](continued.png).
- [An active Level 4 cycle with two lifetime trophies](two-trophies.png).
- [AVOIDs after an upward swipe from the three-item Glass Field](swipe-avoids.png). The daily marks were unchanged when the reverse swipe brought the DOs back.

## Cycles and migration

New and continuing items use the existing 30-day rules. The six progression thresholds remain 5, 10, 15, 20, 25 and 30 successful progression days under ideal conditions. Setback, recovery and AVOID confirmation rules remain in effect. A gold item holds until acknowledgment. Continue closes the earned cycle, keeps its trophy and entries on the same item, and shows Level 1. The next civil day is the first eligible day of the new cycle so acknowledgment day cannot count twice. Stop archives the same item. The optional previous-trophy icon stays in its existing Field column. Details shows the cumulative count.

Storage advances from version 2 to version 3. Unfinished 60- and 90-day lifecycles retain their original target as audit metadata and replay their dated entries with 30-day parameters. IDs, creation data, notes, counts, marks, confirmations, archive flags and earlier lifecycle records are retained. The earliest replayed day meeting existing award rules can earn one trophy on migration. Excess entries remain with that cycle. There is no retroactive award for additional cycles because there was no intervening acknowledgment. An incomplete archived item stays archived and gains no trophy during migration. Earned trophies and their original historical targets remain intact, including legacy gold items awaiting acknowledgment. Their next cycle uses 30 days.

Missing marks and confirmations are interpreted by the existing daily rules. In particular, elapsed time and provisional AVOID days alone cannot earn a trophy. Pre-lifecycle formats remain recoverable and use 30 days when no original target was recorded. The history view exposes recorded original targets. A version 2 source is retained before the atomic version 3 write. The normal backup recovery path accepts older snapshots and migrates them on restore. Reopening version 3 leaves the migrated snapshot unchanged. Older binaries cannot read a version 3 primary.

### In-place simulator upgrade examples

| v0.5.0 | v0.5.1, same simulator container |
| --- | --- |
| [Before migration](migration-before.png) | [After migration](migration-after.png) |
| Read a chapter, 30 logged DO successes under a 60-day target, Level 4 | Level 7 pending acknowledgment, one trophy |
| Walk at lunch, 16 logged DO successes under a 90-day target, Level 2 | Level 4, four successful days forecast to Level 5 |

[Fixture generator](make-fixtures.py) produces synthetic version 2 records for disposable simulators.

## Swipe filters

The v0.5.0 recognizer was attached only to the 44-point grip. A swipe beginning on a bar did not have a filter recognizer, and longer Fields used those touches for scrolling. The same synthesized single-bar swipe failed on the v0.5.0 baseline. In the candidate, a vertical drag beginning inside a Field that fits its viewport gets recognition priority when it crosses the existing 24-point threshold. This cancels the bar tap. If the content overflows, the Field surface scrolls and a swipe beginning on the dedicated grip still filters. Taps, details and explicit filter buttons remain available. The selected filter stays in memory across navigation.

| Current | Swipe up | Swipe down |
| --- | --- | --- |
| All | AVOIDs | DOs |
| DOs | All | DOs |
| AVOIDs | AVOIDs | All |

The candidate passes the same synthesized single-bar transitions in Flat and Glass. A separate multi-bar test asserts that the filter changes without a DO completion or AVOID violation, then checks marking and opening details still work. Scrollable Field and cancelled Glass press coverage ran in both schemes. The reported physical-device behavior still needs confirmation on the owner’s iPhone.

## Verification

| Configuration | Unit tests | Simulator UI tests | Simulator build | Unsigned device build |
| --- | ---: | ---: | --- | --- |
| Production | 42 passed | 8 passed | Release passed | Release passed |
| Dev | 43 passed | 8 passed | DevRelease passed | DevRelease and DevDebug passed |

[Selected automated test results](verification.txt) include migration, old backup restoration, ten-cycle trophy accumulation, and the baseline and candidate swipe results.

After owner approval, the existing in-place `./scripts/install-dev-iphone.sh` can update the paired Dev installation on the same bundle ID. Verify the preserved history and the gestures on the physical iPhone before publishing. No physical installation or release occurred during this cycle.
