# Historical levels and L0 retirement

History now reads the replay state before it applies each date's outcome. The outcome symbol remains on that date. Progression gained or lost carries into subsequent dates, including unscheduled days where the level stays steady. An earned trophy becomes gold on subsequent historical dates while its stored award date stays intact. The Field and item details continue displaying the current effective level.

| Practice | November 28 | November 29 |
| --- | --- | --- |
| Code | L0, completed DO | L1, pending DO |
| Muffins | L0, confirmed avoidance | L1, provisional avoidance |
| M&Ms | L0, violation | Active L0 with tomorrow's warning |

The previous candidate drew history after applying the date's outcome and retired immediately on the first finalized failure at L0. A second consecutive finalized miss entering L0 now closes the cycle. A success clears the sequence. A failure that drops the practice into L0 comes before that sequence. Provisional and unscheduled dates do not add misses. The Field and item details warn only when the practice is active at L0, has one qualifying miss, and tomorrow is scheduled.

## Safe in-place upgrade

Storage v6 replays only the current automatically retired cycles in a v5 snapshot that have a stored schedule, a known closing date, and no trophy. It reopens a cycle only if the corrected replay finds no qualifying retirement through the saved closing date. Manual archives, completed cycles, and cycles already archived into history by Resume stay closed. Item and entry IDs, outcomes, corrections, achievements, and closed historical boundaries remain intact. Dates without evidence while the practice was inaccessible remain unrecorded and do not count toward progression or retirement. The same migration applies on backup recovery.

The existing in-place Dev installer remains `./scripts/install-dev-iphone.sh`. Physical iPhone verification requires owner review and approval.

## Simulator evidence

- [Field](field.png) with Code and Muffins at L1 and M&Ms active at L0 with its warning.
- [Landscape DO history](do-history.png) with Code's L0 checkmark on November 28 and pending L1 on November 29.
- [Landscape AVOID history](avoid-history.png) with Muffins' L0 checkmark and M&Ms' L0 violation on November 28.
- [M&Ms details](details.png) showing its effective L0. The UI test also checks the warning text in details.

The screenshots are from the production simulator build of source `3b947d332ff584cb05cb17dfc20e19c34118e28e`.

## Verification

The full Production and Dev simulator UI suites passed 20 and 21 tests respectively. After adding the late-upgrade evidence gap safeguard, Production passed 62 unit tests and Dev passed 63. The owner fixtures passed again on both schemes at the committed source. Final unsigned Production and Dev device builds passed. The 160 deterministic Lab runs reproduced the checked-in results.
