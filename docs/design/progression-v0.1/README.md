# Do/Avoid P0.4 simulator review

Tested source commit `bfa8e174445e26d47f9d2adf39e6655bb1be09e2` against baseline `bcbf140569cb0eaa7c576fcd85e205d1266a4237`. These are actual SwiftUI captures from iOS 26.2 on iPhone 17 Pro and iPhone 16e simulators.

P0.4 implements selectable 30-, 60-, and 90-day attempts, shared progression math, discrete Field colors, conditional clocks, date-based Avoid confirmation, and permanent trophies. The Field bar remains the daily mark control. Its ellipsis opens details, activity edits, and reconciliation. The archive and display controls live beside **Add New**. The Dev Lab uses the same engine on in-memory fixtures.

## Screenshots

| Evidence | Scenario |
| --- | --- |
| [Field, iPhone 17 Pro](field.png) | Mixed Do and Avoid palette, all six active levels, clocks, provisional indicator, and gold Do awaiting acknowledgment. |
| [Field, iPhone 16e](field-iphone-16e.png) | Six Avoid colors, wrapped titles, and an Avoid with a full provisional position still at Level 6. |
| [Avoid completion](avoid-completion.png) | The same Avoid after confirming the missing dates through the app. |
| [Target lifetime](target-lifetime.png) | Creation with 30, 60, and 90 days, defaulting to 60. |
| [Item details](item-details.png) · [Icon guide](icon-guide.png) | Current level, conditional estimate, provisional history, and explanations of the Field indicators. |
| [Avoid reconciliation](avoid-reconciliation.png) · [Historical correction](history-correction.png) | Inclusive date range for confirmation and the menu for editing one historical day. |
| [Acknowledge completion](completion-acknowledgment.png) · [Archived trophy](archived-trophy.png) | The gold item remains in the Field until acknowledgment. The Archive shows its retained trophy. |
| [Reactivated item](reactivated-field.png) | A fresh 90-day attempt, Level 1, with an outlined badge for its previous completion. |
| [Field display settings](display-settings.png) | Four independent optional indicators, all enabled by default. |
| [Lab regression](lab-regression.png) · [Lab recovery](lab-recovery.png) | The same 60-day fixture after five misses and after two successes. The position moves from 48.67 at Level 5 to 52.67 at Level 6. |

## Verification

| Check | Result |
| --- | --- |
| Production `Debug` XCTest | 29 passed on iPhone 17 Pro simulator |
| Dev `DevDebug` XCTest | 30 passed on iPhone 16e simulator |
| Production `Release` and Dev `DevRelease` simulator builds | Passed |
| Production `Release`, Dev `DevRelease`, and installer `DevDebug` unsigned device builds | Passed |
| App separation | Existing production and Dev bundle identifiers verified. Lab fixture and launch symbols present only in Dev. |
| Simulator interaction | Verified the gold gate before and after Avoid reconciliation, corrected an individual historical violation, acknowledged a trophy, and reactivated at a different target. Inspected the indicator controls, narrow Field, and accessibility labels. |
| In-place Dev update | Installed the exact baseline Dev revision and then the candidate over the same identity. Version 1 migrated to version 2 with all original fields and a byte-for-byte retained original. Relaunch preserved the migrated snapshot. |
| Raw legacy upgrade and recovery | `scripts/test-simulator-upgrade.sh` passed migration, relaunch, backup recovery, and preservation of corrupt inputs. |

The simulator acceptance cycle passed. Physical-device testing is pending owner review of the screenshots and simulations. The physical iPhone was untouched.

## Model and limitations

- A clock estimates the number of uninterrupted successful days to a boundary. An Avoid trophy also requires confirmed history, even if the displayed position is full.
- Date-range confirmation leaves recorded violations in place. Use the daily history menu to correct a specific record. Notes and counts are preserved and visible there. The landscape Timeline stays read-only.
- The legacy migration defaults existing attempts to 60 days. Older Avoid confirmations and archive dates are unknown. Backup recovery and the retained original remain available. The prior app version does not read a version-2 primary.
- Review the strength of long setbacks and how easily people discover the provisional indicator and reconciliation.

[Equations, semantics, and migration policy](model.md) · [Generated day-by-day tables](day-by-day.md)

## Reproduce

For screenshots, use a disposable simulator and let the Mac and simulator agree on the current civil date. Install the production `Release` simulator build without launching it yet. Use `wide` for the mixed Field or `narrow` for the Avoid confirmation example.

```sh
bundle=com.jimharvey.DoAvoid
container=$(xcrun simctl get_app_container "$device" "$bundle" data)
history_dir="$container/Library/Application Support/$bundle"
mkdir -p "$history_dir"
python3 docs/design/progression-v0.1/make-fixture.py narrow > "$history_dir/doavoid.json"
xcrun simctl launch "$device" "$bundle"
```

In Dev, pass `--progression-lab --lab-setback` or `--progression-lab --lab-recovered` after the bundle ID. After the screen settles, capture it with `xcrun simctl io "$device" screenshot FILE.png`.

Rebuild the day-by-day tables with the production model sources and Dev fixtures.

```sh
work=$(mktemp -d)
swiftc -module-cache-path "$work/cache" -D DOAVOID_LAB \
  Models/*.swift scripts/simulate-progression.swift -o "$work/simulate"
"$work/simulate" > docs/design/progression-v0.1/day-by-day.md
```
