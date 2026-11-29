# Editable history and pinch zoom

Tested source `14bf8e93c18258db8c698f32cd636dd6f12edf1d`. Screenshots and recording use the real SwiftUI app and isolated simulator fixtures.

## Editing and inspection

The previous calendar filtered out Today and dates with a recorded outcome before adding any tap interaction. The new calendar opens an inspection or editing sheet for every visible date. An open-cycle editor shows the item, civil date, DO or AVOID type, progression level, stored outcome, available replacements, and any pending change.

- In a current, unawarded open cycle, past successes, failures, provisional dates, missing dates, and Today can be corrected. A DO can be completed, unsuccessful, or unrecorded. Past AVOID dates can be confirmed, violated, or provisional. Today’s AVOID supports a violation or returning to provisional avoidance. Its positive outcome follows the existing civil-day confirmation rule after midnight.
- Archived intervals, dates before creation, and expired or closed cycles are read-only. They still open for inspection. A pending Level 7 achievement is also read-only. The inspection directs the user to acknowledge completion in the Field. The app preserves the awarded trophy and does not reopen the completed cycle.
- Reactivation starts a new 30-day cycle on the next eligible civil day. Earlier attempts stay closed. A legacy archive with an unrecoverable closing stamp remains uncertain even after reactivation. Gaps whose historical boundaries were already discarded by older app versions cannot be reconstructed.
- A draft holds the original entry snapshot and cycle identity. Save validates all drafts against the current stored entries and cycle, then commits the whole batch once. Cancel discards it. A stale snapshot, newly closed cycle, or failed persistence leaves the batch unapplied. The viewer uses the production engine for preview and committed replay. Award eligibility is evaluated once per affected item after applying the whole batch.

## Provenance and upgrade

Storage version 4 adds optional per-item correction records. Each contains the cycle start date, civil day, timestamp, and before/after entry snapshots. Item identity comes from the enclosing record. Restoring a previous outcome adds an additional record when saved. Clearing a DO outcome retains its note, count, and entry identity when there is metadata to keep. Older version 3 files gain the new envelope without replaying migration or inferring a trophy. Versions 1 and 2 retain the established 30-day migration. The normal backup and recovery path preserves correction records, including after archiving and returning to practice.

## Zoom and gestures

The grid zooms continuously from 75% to 175%. The default 48 × 44 point pitch corresponds to approximately 36 × 33 at minimum and 84 × 77 at maximum, with Dynamic Type scaling the baseline. The rail, date header typography, toolbar, and three-point gaps keep their own sizes. The pinch converts its focal point to a fractional day and row and restores that location after the native scroll view lays out the new grid. Edges clamp at the calendar bounds. Zoom buttons provide an accessible alternative and announce the current scale.

The grid still renders the visible rectangle and a small buffer. In the 25-row, 1,601-day fixture the default view shows roughly 13 dates, minimum shows about 18, and maximum shows about eight. The interaction suite covers native zoom in and out, horizontal scrolling and date targeting with drafts, default-scale vertical scrolling, and changing type and rotation. No device GPU frame-time measurement was taken.

Native single-finger scrolling and two-finger pinch have distinct touch counts. Pinching cancels a cell interaction. Editable Glass still uses the shared observer, edge-only compression, release timing, and Reduce Motion policy. Read-only tiles open without depression.

## Simulator evidence

| Workflow | Captures |
| --- | --- |
| Editing Today | [DO](today-do-editor.png) · [AVOID](today-avoid-editor.png) |
| Current and previous dates | [Recorded DO](recorded-do-editor.png) · [Unrecorded date](unrecorded-editor.png) · [Closed cycle inspection](closed-cycle.png) |
| Transaction preview | [Two drafts](two-drafts.png) · [Review across types](review-drafts.png) · [Progression before](flat-before.png) · [Progression preview](flat-preview.png) · [Canceled](canceled.png) · [Saved](saved.png) |
| Long timeline | [Minimum](zoom-minimum.png) · [Default](zoom-default.png) · [Maximum](zoom-maximum.png) · [Earlier dates](long-history.png) |
| Glass | [At rest](glass-rest.png) · [Touch-down](glass-pressed.png) |
| End to end | [Workflow recording](history-edit-zoom.mp4) · [Portrait after save](portrait-after-save.png) |

The default and maximum captures show the November 20–22 portion of the timeline still visible after zooming. The pinch test also checks the screen position of the November 20 date directly.

## Device review boundary

The existing in-place wireless installer remains `./scripts/install-dev-iphone.sh`. Use it only after approval. The unsigned build uses the existing Dev bundle identity. Physical-device touch arbitration, haptics, and manual VoiceOver speech remain unverified.

Light Mode passed the same pinch and correction workflow. [Today editor in Light Mode](today-do-light.png) · [Maximum zoom in Light Mode](zoom-maximum-light.png)

The production replay benchmark took about 51 ms for 25 rows across 1,601 dates in both configurations. Ordinary zoom and pan reuse that replay and change visible geometry. Older builds reject version 4 data, so the existing Dev installer should be used for a forward update.

| Verification | Unit tests | Simulator UI tests | Simulator build | Unsigned device build |
| --- | ---: | ---: | --- | --- |
| Production, iPhone 17 Pro | 54 passed | 16 passed | Release passed | Release passed |
| Dev, iPhone 16e | 55 passed | 16 passed | DevRelease passed | DevRelease and DevDebug passed |
