# P0.4 progression and lifecycle

## Active positions and levels

The app replays each attempt from its start civil day. `T` is the selected target of 30, 60, or 90 successful days. An active position `p` starts at zero. One ordinary successful day advances it by one, capped at `T`. Each interval has width `W = T / 6`. The active level is `min(6, 1 + floor(p / W))`. Level 7 is a persisted trophy; meeting the numeric boundary without a trophy leaves the Field at Level 6. Completion is possible on Day 30, 60, or 90 with steady success, counting the creation day as Day 1. There is no calendar expiration.

The palette is discrete. The Field keeps the approved six Do and Avoid steps and uses `#D4AF37` for either completed type. Contrast comes from the foreground color. The type, clock, provisional, and previous-trophy layers have independent preferences and default on. The filled trophy and the gold completion state remain visible when the supplementary layers are hidden.

## Setbacks, resilience, and recovery

At the start of a streak of unsuccessful days, record its starting position `s`, and define these terms.

| Term | Equation |
| --- | --- |
| Resilience | `r = s / T` |
| Streak horizon | `H = ceil(W × (0.4 + 0.6r))` |
| Position after `n` consecutive unsuccessful days | `p = s × [1 − min(1, n / H) ^ (2 + r)]` |

The floor at zero is part of the curve. Consecutive losses increase because the sampled exponent is greater than one. Both the horizon and the exponent grow with the starting position, making the first losses smaller for established items. A near-complete Level 6 reaches zero after at most 5, 10, or 15 missed days. Lower positions generally reach zero sooner. Ceiling to civil days can give neighboring starting positions the same horizon. A visible boundary can still be crossed by a small loss if the starting position is just above it.

While above zero and below the recovery ceiling, the `k`th consecutive successful day of recovery adds `1 + (k − 1) × T / 30` units, capped at the ceiling. Overflow on the day the ceiling is reached is discarded. The following successful day adds the ordinary one unit. A renewed setback restarts the acceleration ramp. Zero clears the recovery ceiling; the all-time high-water mark for that attempt remains available for inspection. A later setback uses the new peak earned since zero. The model derives both high-water values and both streak counts from the activity sequence.

For a 60-day attempt starting a setback at 58, the first loss is about 0.06 units. At 11, the comparable loss is about 0.22. The 58-unit case reaches zero on the tenth consecutive setback. A one-day setback recovers with the next success, while a deeper positive-position setback needs several successes. A reset to zero removes acceleration, even if the recorded best was 58. See the generated sequences for shorter targets, longer targets, and intermediate cases. [Day-by-day simulations](day-by-day.md)

## Activity and confirmation

| Daily input | Do | Avoid |
| --- | --- | --- |
| Explicit mark | Successful, with immediate credit | Violation, with immediate regression |
| Unmarked today | Pending, with no penalty | Provisional, with credit posted after the civil day ends |
| Unmarked past day | Unsuccessful | Successful in visible replay, provisional until confirmed |
| Confirmed past date | Explicit completion is already the confirmation | Successful in both visible replay and the confirmed-only check |
| Notes and counts | Kept as history | Kept as history |

The model uses the same position engine for either type. Avoid runs a second replay for achievement eligibility, treating unconfirmed successes as neutral while applying every recorded violation. Both replays must reach the target on the same replay date for an award. An older unresolved date can remain provisional after enough other dates are confirmed, provided the confirmed-only replay also reaches the endpoint. This rule avoids a blanket requirement to reconcile every date in a long history. It also means a long stretch with the app closed can look close to complete while still requiring confirmed behavior.

Opening or returning to the app confirms only yesterday for active, unfinished Avoid attempts. A violation or explicit correction to provisional overrides automatic acknowledgment. The app stores confirmations as dated entry metadata. A date range confirms only unmarked dates, with individual date menus for violations and corrections. The app never assumes the rest of an absence was confirmed. Time and scene changes use civil days with the local Gregorian date at observation; saved dates are never relabeled on travel or daylight-saving changes.

The ring shows progress within the current interval. The number is the count of simulated uninterrupted successes until the next boundary, including available recovery acceleration. Crossing a boundary starts a new interval. The dashed arc and small dotted symbol indicate earlier provisional activity. An Avoid clock aimed at Level 7 is conditional on confirmation, and a full provisional position shows a dash until the required confirmation exists. The pending current day contributes no advancement to the count displayed now. No timers, reminders, or network services run this calculation.

## Trophy, archive, and reactivation

The successful transaction that first finds an eligible date stores the trophy permanently, with the qualifying date from replay. For Avoid that can be yesterday, once confirmed today. Correcting activity after award still changes the underlying history, but does not revoke the trophy. The gold bar stays in the Field until the user selects **Acknowledge and archive**. That records the acknowledgment date, closes the attempt, and moves the item to the Archive.

An incomplete item can be archived without a trophy and restored to its existing attempt. Restore resumes its history, so elapsed dates use ordinary Do and Avoid rules and no Avoid confirmations are filled in. Reactivating a completed item keeps its item ID, moves the closed attempt and entries into its separate history, and starts with an empty attempt at the selected target. It can begin on the same civil day the previous attempt closed because the attempts have separate entry collections. Previous trophies remain visible in attempt history and can be indicated by an optional outlined trophy on the active Field.

## Storage and migration

Version 2 keeps stable item and daily entry IDs, dates, marks, notes, counts, titles, types, and archive flags. It adds a target and start to the current attempt, optional archive and trophy dates, optional Avoid confirmation decisions, and the metadata and entries of closed attempts. Positions, levels, streaks, and forecasts are recalculated. The separate production and Dev bundle IDs and storage directories are unchanged.

Version 1 and older array snapshots retain a byte-for-byte original before conversion. Each existing item gets a 60-day attempt starting on its original civil creation day. Legacy archive dates remain unknown. Existing Do marks are replayed and can qualify for a trophy for a previously achieved goal when the active app evaluates them. A legacy archived item keeps its flag and receives no auto-award. Existing Avoid unmarked dates and notes imply no confirmations. The first foreground session can confirm yesterday through the ordinary opening rule. Older dates remain provisional. Records dated before creation are retained but excluded from progression.

The store retains atomic replacement, previous snapshots, corrupt-file quarantine, duplicate identity checks, and refusal to overwrite a newer storage format. An older binary cannot read the new primary once it is migrated. The simulator upgrade check installed the prior Dev revision, launched it on version 1 history, installed the candidate over the same bundle, and verified all original fields plus the preserved original bytes after migration and relaunch.

## Review points

- Assess whether the deepest setbacks and the capped final recovery day feel right at each target. The coefficients are shared across both types and scale with the target.
- Review whether the provisional indicator is discoverable enough alongside the item details entry point.
- The history editor corrects the daily mark or confirmation and displays any stored notes or counts. It does not edit those optional payloads. The landscape Timeline remains a read-only daily overview.
