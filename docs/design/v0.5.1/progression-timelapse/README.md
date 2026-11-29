# v0.5.1 trophy hierarchy and progression time-lapse

Source `8fefb0ca8c56e84115ed147e737f91c0805000ff`.

## Watch and inspect

Both 365-day MP4s run 2 minutes 38 seconds at 480 × 1100, 20 fps. They use the same simulated state and timing.

- [Flat MP4](progression-flat.mp4) · [Diffuse Glass MP4](progression-glass.mp4)
- [Milestone contact sheet](contact-sheet.png) · [Full-size milestone frames](milestones/) · [Frame index](frames.json)
- [Production Field on iPhone 17 Pro with all three badge tiers](trophy-field.png) · [Production details for 17 cycles](trophy-details.png)
- [Per-item scenario definitions and results](verification.md)

| Milestone | Captured day |
| --- | ---: |
| First daily activity | [1](milestones/day-1-0000.png) |
| Early thresholds | [5](milestones/day-5-0004.png), [10](milestones/day-10-0009.png), [15](milestones/day-15-0014.png), [20](milestones/day-20-0019.png), [25](milestones/day-25-0024.png) |
| Sketch drops to Level 1 after consecutive misses | [24](milestones/day-24-0023.png) |
| Avoid late snacks returns to its pre-setback high-water mark | [26](milestones/day-26-0025.png) |
| First Level 7 and first yellow for Read daily | [30](milestones/day-30-0029.png) |
| Read daily continues and Walk at lunch archives | [30, after acknowledgment](milestones/day-30-0030.png) |
| First silver | [150](milestones/day-150-0151.png) |
| First gold | [300](milestones/day-300-0302.png) |
| One gold and one yellow together | [330](milestones/day-330-0333.png) |
| Final Field | [365](milestones/day-365-0369.png) |

## Trophy release gate

Each existing completion record contributes one cycle to the authoritative count. The display derives gold from complete groups of ten, silver from a remaining group of five, and yellow from the remainder. No trophy records are rewritten. The migration, restore, Continue and Stop paths are the same code exercised in [the v0.5.1 migration review](../README.md).

Details shows the total and each occupied tier. The ring distinguishes silver and gold from yellow. Gold adds a sparkle. The small Field badge shows the highest previously acknowledged tier in the existing helper column. The existing trophy in the clock column still identifies a gold Level 7 cycle awaiting Continue or Stop.

## Reproduce

Requires full Xcode with an available iOS runtime and the iPhone 17 Pro simulator device type, Python 3 for runtime selection, and enough free space for one disposable simulator and Xcode intermediates. AVFoundation encodes the MP4s locally. No FFmpeg is required.

```sh
./scripts/render-progression-timelapse.sh 365 /tmp/doavoid-year-review
./scripts/render-progression-timelapse.sh 750 /tmp/doavoid-multiple-gold-review
```

Use a new output directory. Cold 365-day runs took 2:04 and 2:12 on the review Mac. The command creates a disposable simulator, builds DevRelease, runs the simulated history in a temporary persistence directory, and deletes the simulator when done. The optional 750-day run finished in 3:09 and reached 25 cycles for Read daily. See the [Day 750 frame](day-750.png) and the [750-day report](verification-750.md). Generate the longer MP4s locally with the command above. The output includes a build log, both MP4s, the manifest, milestone images, contact sheet and per-item report.

The clock uses real Gregorian UTC civil days. Every simulated date goes through production foreground confirmation and daily marking on a real isolated versioned store. Continue and Stop use the production acknowledgment method. The exporter captures gold before acknowledgment and selected transitions immediately afterward. Continued cycles become eligible on the following day. The visible nine-item Field after the first Stop reflects the archive action.

The Dev-only exporter renders the production Field at a taller, fixed viewport so ten complete rows fit. Because SwiftUI ImageRenderer cannot rasterize the platform ScrollView, this path draws the exact shared rows and sizing without the scroll container. The date and Read daily collection sit above the Field in an export-only header. The two appearances use the same frame markers, item identities and ordering. The report digest covers all rendered snapshots. The app's physical haptics are outside this simulator review.

## Verification

| Edition | Unit tests | Simulator UI tests | Simulator build | Unsigned device builds |
| --- | ---: | ---: | --- | --- |
| Production | 43 passed | 8 passed on iPhone 17 Pro | Release passed | Release passed |
| Dev | 44 passed | 8 passed on iPhone 16e | DevRelease passed | DevRelease and DevDebug passed |

Trophy consolidation was tested at 0, 1, 4, 5, 6, 9, 10, 17, 25 and 30 cycles. The suites also exercise v3 migration and older backup recovery, ten successive cycles, Filter swipes in both appearances, and cancellation without a daily mark.

Two separate 365-day exports produced identical replay reports, frame manifests, selected PNGs and contact sheets. AVFoundation decoded both videos from each export. The sampled first and last decoded frames matched byte for byte across exports. The encoded MP4 files themselves differed at the byte level.

[Selected test transcript](test-results.txt). The candidate is ready for an owner-approved in-place Dev update with the existing wireless installer. The bundle identity and storage version are unchanged. Physical swipe and haptic confirmation and release approval are still pending.

The [accumulated-trophy review](../accumulated-trophies/) contains the updated 750-day videos and centered trophy rows. This earlier evidence records the initial tier implementation.
