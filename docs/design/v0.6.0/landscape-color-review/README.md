# Landscape color and Glass press review

Tested source `ca6c01dfd0bac82aed9187ea1860d983959a8331`, based on the four-sided tile candidate. The screenshots and recording come from the native SwiftUI app on an iPhone 17 Pro simulator.

## What the gray tiles meant

Pale gray `#D5D6D3` is the actual DO Level 1 color. Earlier builds also showed neutral tiles without an explicit distinction between dates before creation and dates in archive gaps. Practice items in the long-history fixture have no recorded successes, so their active historical tiles really are Level 1. Their past unrecorded days are counted as misses by the production engine.

The chart now keeps the progression color on any replayable active day. Blank, faint neutral tiles precede creation. A neutral dash denotes inactivity, a question mark denotes unknown history, and Today is identified in its own date header. Successful days keep their checkmark. A small red X in a white circle denotes an unsuccessful day or a violation, and a corner dot identifies a DO miss inferred from an unrecorded past day. An unmarked DO today is pending and stays blank. A dotted ring denotes provisional avoidance.

The audit found no threshold or palette offset in the replayed fixtures. It did find a presentation error after an award. The chart was applying ordinary empty and provisional daily symbols to a cycle that had already completed. The recorded outcome on the award date stays visible. Later gold dates without a recorded outcome now show an hourglass until the old cycle closes. The history key explains these states.

## Original fixture audit

The simulator date was November 28, 2026.

| Item | Why the colors appear |
| --- | --- |
| Daily reading | Four marks on November 23–26 leave the item in Level 1. The unrecorded November 27 also stays at Level 1. Staging that day as completed gives it the fifth success and previews Level 2. Today is blank and pending. |
| Lunch walk | The original practice reaches Level 6 before earning gold on November 18. The gold period ends with acknowledgment on November 20. November 21–24 are inactive. Practice resumes on November 25 with a fresh Level 1 cycle. |
| Evening sketch | The first uninterrupted stretch reaches Level 3. Recorded misses from November 18–21 reduce the level, and successful days from November 22 eventually restore Level 2. |
| Practice rows | The past unmarked DO days all remain at engine Level 1. Every such date shows the red X and corner dot. |
| Late caffeine | Earlier unconfirmed dates advance the provisional position under the same engine. Confirmed avoidance, violations, and provisional days have separate marks. A provisional streak alone cannot earn gold. |
| Old habit | Its recorded active interval can be replayed. Dates after closure are neutral and read-only. |

## Press correction

SwiftUI's plain button styling could dim the entire tile on touch-down. The calendar button style now presents the label unchanged. The Diffuse face keeps the same sampled reflection and opacity while compression changes all four edges. The existing touch observer, release timing and Reduce Motion behavior are reused. The three-point gaps, full-pitch touch targets, and portrait rendering are unchanged.

[Resting Glass](glass-rest-dark.png) · [Held Glass](glass-pressed-dark.png) · [Matched crop, rest left and held right](press-comparison.png) · [Simulator recording](history-press.mp4)

## Day-by-day replay

The deterministic fixture gives each type 30 successful days, retains gold through acknowledgment, archives it briefly, and reactivates the same item. The second cycle includes two setbacks and a recovery. The unit audit asserts every historical level and palette entry against the production projection or the exact recorded lifecycle boundary.

[DO day-by-day CSV](do-day-by-day.csv) · [AVOID day-by-day CSV](avoid-day-by-day.csv)

The CSV dates use a fixed civil-calendar anchor. The native fixture uses the same offsets from the simulator date so the chart opens naturally at Today. The chart RGB column is the base sRGB fill selected by the view. The screenshot pixel checks below independently test those fills in Flat, where the Diffuse layer does not change observed RGB.

Every calendar date in the fixture was sampled from its native Dark Mode screenshot. All 55 dates matched for each type, including the two inactive dates. Each CSV names the matching capture page and sRGB pixel coordinate. The before-creation sample is model-only, since both items start on the first day of this fixture's shared calendar.

| Date range | DOs | AVOIDs |
| --- | --- | --- |
| Early cycle | [Page 5](do-5-dark.png) | [Page 5](avoid-5-dark.png) |
| Levels 2–4 | [Page 4](do-4-dark.png) | [Page 4](avoid-4-dark.png) |
| Levels 3–6 | [Page 3](do-3-dark.png) | [Page 3](avoid-3-dark.png) |
| Level 7, archive, reactivation | [Page 2](do-2-dark.png) | [Page 2](avoid-2-dark.png) |
| Early second cycle | [Page 1](do-1-dark.png) | [Page 1](avoid-1-dark.png) |
| Setbacks and recovery | [Page 0](do-0-dark.png) | [Page 0](avoid-0-dark.png) |

The matched Glass frames had **zero changed pixels across the 6,650-pixel face sample**, including the white circle and red X. Pixels changed at the top, left, right, and bottom edges. The adjacent tile's sampled pixels were unchanged. Reproduce that check from this directory with the included script.

```sh
swift verify-press.swift glass-rest-dark.png glass-pressed-dark.png
```

## Simulator evidence

- [History key](history-key-dark.png)
- [Original DO fixture](fixture-do-dark.png), [original AVOID fixture](fixture-avoid-dark.png), and [reconciliation preview](reconciliation-dark.png)
- [Light Mode Flat DOs](do-light.png), [Light Mode Flat AVOIDs](avoid-light.png), [Light Mode Glass DOs](glass-do-light.png), and [Light Mode Glass AVOIDs](glass-avoid-light.png)

## Verification

The focused simulator tests passed in both Light and Dark Mode. The UI tests cover the history key, exact date targeting on opposite edges of a gap, both scrolling axes, and draft Save, Cancel, and rotation. The original data rules, five-column portrait Field, and storage format were preserved. Physical haptics and manual VoiceOver speech were outside this simulator verification.

| Configuration | Unit tests | Simulator UI tests | Simulator build | Unsigned device build |
| --- | ---: | ---: | --- | --- |
| Production, iPhone 17 Pro | 53 passed | 15 passed | Release passed | Release passed |
| Dev, iPhone 16e | 54 passed | 15 passed | DevRelease passed | DevRelease and DevDebug passed |
