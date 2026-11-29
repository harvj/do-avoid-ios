# Accumulated trophies in the v0.5.1 Field

Candidate source `b7fa8970282c428c21b6eee206004af47c81c197`.

- [Flat, Light Mode on iPhone 17 Pro](field.png) shows 3, 8, 17, 25 and 87 completed cycles.
- [Diffuse Glass, Dark Mode on iPhone 17 Pro](field-glass-dark.png)
- [Diffuse Glass on iPhone 16e](field-iphone-16e.png) and [Accessibility Extra Large](field-accessibility.png)
- [Full item details for 17 cycles](trophy-details.png) · [Overflow item details for 87 cycles](trophy-details-overflow.png)
- [Flat MP4](progression-flat.mp4) · [Diffuse Glass MP4](progression-glass.mp4) · [750-day contact sheet](contact-sheet.png)

Each acknowledged trophy is represented individually after consolidation. The collection and title form a centered group inside the existing title column. The Field has room for up to five full-size emblems and displays `+N` for the number of hidden consolidated trophies. Narrower columns try a shorter row. VoiceOver reports the complete breakdown. The existing **Previous trophies** preference controls these rows, and details retains the full collection. The Level 7 trophy in the clock column marks the current completion until acknowledgment.

The screenshots use isolated version 3 lifecycle records with stable identifiers. Flat screenshots with the preference on and off had identical pixels in the sampled clock, daily status and details regions. The default and accessibility viewport captures were visually checked for centered collections, fixed side controls, wrapping and overflow.

## Engine-driven milestones

The steady DO completes and continues under the production lifecycle rules. The exporter pauses on these frames **after** Continue so the actual Field collection is visible.

| Simulated day | Completed cycles | Video time | Trophy row |
| ---: | ---: | ---: | --- |
| 30 | 1 | 0:24 | [One yellow](milestones/day-030.png) |
| 120 | 4 | 1:00 | [Four yellow](milestones/day-120.png) |
| 150 | 5 | 1:13 | [One silver](milestones/day-150.png) |
| 240 | 8 | 1:46 | [One silver and three yellow](milestones/day-240.png) |
| 300 | 10 | 2:09 | [One gold](milestones/day-300.png) |
| 365 | 12 | 2:35 | [One gold and two yellow on the year-end Field](milestones/day-365.png) |
| 510 | 17 | 3:27 | [One gold, one silver and two yellow](milestones/day-510.png) |
| 600 | 20 | 4:01 | [Two gold](milestones/day-600.png) |
| 750 | 25 | 4:57 | [Two gold and one silver](milestones/day-750.png) |

[365-day report](verification-365.md) · [750-day report](verification-750.md)

The date header only names the checkpoint. The Field renders each trophy from the item history, using the same control as Production. The replay still records daily marks, AVOID confirmation, setbacks, recovery, Stop and Continue through the production store. Its milestone checks require each expected collection to occur during that timeline.

## Reproduction

From a clean checkout with Xcode, an iOS runtime, the iPhone 17 Pro simulator type and Python 3, run the existing tool. It creates and removes its own simulator and uses an isolated data store. Export output contains both videos, the contact sheet, milestone frames, the manifest and the state report.

```sh
./scripts/render-progression-timelapse.sh 365 /tmp/doavoid-collections-year
./scripts/render-progression-timelapse.sh 750 /tmp/doavoid-collections-extended
```

The updated 750-day pair supersedes the earlier 365-day video for reviewing accumulated trophies. The shorter export remains available through the same command.

Each 750-day video runs 4:59 at 480 × 1100 and 20 fps. The 365-day export runs 2:37.

## Verification

| Edition | Unit tests | Simulator UI tests | Simulator build | Unsigned device builds |
| --- | ---: | ---: | --- | --- |
| Production | 44 passed | 9 passed on iPhone 17 Pro | Release passed | Release passed |
| Dev | 45 passed | 9 passed on iPhone 16e | DevRelease passed | DevRelease and DevDebug passed |

The suites cover consolidation and bounded overflow, preference visibility and persistence, item marking and details, scrolling, swipe filtering, Flat and Glass interaction and history migration. The trophy row derives its state from the existing achievement records and adds no storage changes. [Selected test transcript](test-results.txt)

Two complete 750-day exports matched in their replay digest, frame manifest, contact sheet and all 21 milestone PNGs. AVFoundation decoded both versions successfully and the sampled first and last frames matched across runs. The earlier export used the same app source. The only change before the final export was the UI test's switch interaction.

The candidate is ready for owner-approved physical evaluation. The simulator review leaves physical swipe and haptic verification pending. No device installation or release was performed.

The [established lifecycle review](../established-lifecycle/) records the subsequent decision to keep achievements in practice history and focus the Field on current practice.
