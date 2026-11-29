# Schedule-aware progression specification

This is a v0.7.0 investigation based on published [v0.6.0](https://github.com/harvj/do-avoid-ios/releases/tag/v0.6.0). The experimental model is available in Dev Progression Lab. It has no connection to the production Field, storage, or award path.

## Existing engine

| Rule | Production behavior in v0.6.0 |
| --- | --- |
| Advancement | An ordinary success adds one unit to position `p`. Current cycles use goal 30. Older completed attempts can retain a legacy 60- or 90-day goal. The engine maps zero to L1, uses six equal goal intervals, and exposes L7 only when a trophy has been awarded. |
| Regression | On the first failure, capture setback start `s`. With goal `G`, resilience is `r = s/G`. Let `H = ceil(floor(G/6) × (0.4 + 0.6r))`. After `k` consecutive failures, `p = s × (1 − min(1,k/H)^(2+r))`. A higher starting position can increase the failure horizon. The exponent makes early losses smaller and later losses larger. |
| Recovery | If position is positive and below its recovery ceiling, the `j`th recovery success adds `1 + (j−1)G/30`, capped at that ceiling. An ordinary success resumes beyond the ceiling. At zero, the recovery ceiling is cleared. The diagnostic high-water mark can still retain the earlier peak. |
| Floors and ceilings | Position stays between zero and `G`. A failure breaks the recovery run, and a success clears the failure run. High water and the recovery ceiling are separate state. |
| Daily evidence | Replay currently visits each local civil day. A past unmarked DO counts as a failure. An unfinished DO grants no progress today. AVOID violations count as failures. Today's unmarked AVOID grants no credit. Earlier unconfirmed avoidance contributes to the conditional projection only. Confirmed avoidance contributes to both tracks. The existing foreground finalizer can confirm an eligible unmarked yesterday. |
| Completion and closure | Both tracks must reach the goal for eligibility. An established item waits for acknowledgment. Archive closes a cycle. Continuing starts a fresh cycle on the following civil day, and reactivation opens a fresh cycle after its previous boundary. Production has no automatic expiry after 30 days or 30 attempts. |
| Historical replay | The engine replays effective dated evidence within a lifecycle. Landscape history shows the level calculated for each day and uses stored trophy dates for completed cycles. Storage v4 keeps correction provenance. Open cycles alone can be corrected. Previous cycles and pending achievements remain protected. |

The recurrence takes a success, failure, or conditional success. Its inputs do not inherently require elapsed days. The production replay loop, today's cutoff, confirmation finalizer, closure dates, and forecast units do depend on civil days. The daily forecast advances a copy of position under ideal outcomes. A scheduled forecast would instead simulate future opportunities and optionally translate them to dates.

The current Dev Lab uses production projections with dated fixtures for ideal runs, single and repeated setbacks, full regression, lower-level resilience, and unconfirmed AVOID history. The new experiment leaves those fixtures available under **Daily engine**. The experiment now uses a different recurrence. Production comparisons below describe the existing v0.6 engine and identify the rules that would change after migration.

## Proposed milestones

Let `f` be opportunities per week. Choose nearest integer, with positive half ties rounded up, for `G = round(9 + 3f)`. Every other day uses `f = 3.5`, so its ideal goal is 20.

The experiment displays L0 for confirmed position below 1, including a residual fraction after a failure. Confirmed position 1 establishes L1. For L2 through L7, the thresholds are `ceil(k × G/6)` for `k = 1…6`.

| Level | 1/wk | 2/wk | 3/wk (MWF) | Every other day | 4/wk | 5/wk | 6/wk | 7/wk |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| L0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| L1 | 1 | 1 | 1 | 1 | 1 | 1 | 1 | 1 |
| L2 | 2 | 3 | 3 | 4 | 4 | 4 | 5 | 5 |
| L3 | 4 | 5 | 6 | 7 | 7 | 8 | 9 | 10 |
| L4 | 6 | 8 | 9 | 10 | 11 | 12 | 14 | 15 |
| L5 | 8 | 10 | 12 | 14 | 14 | 16 | 18 | 20 |
| L6 | 10 | 13 | 15 | 17 | 18 | 20 | 23 | 25 |
| L7 | 12 | 15 | 18 | 20 | 21 | 24 | 27 | 30 |

## Proposed regression, recovery, and retirement

Use continuous position `p`, per-cycle confirmed high-water mark `h`, and ideal goal `G`. Both positions start at zero. The ideal milestone count defines the scale and has no expiration effect.

**Regression.** Freeze the pre-setback position `s` on the first confirmed failure in a run. Use the continuous horizon `H = 4 + 2s/G`. On the `k`th consecutive confirmed failure set `p = s × [1 − min(1, k/H)²]`. Before the floor, successive losses grow with the differences of consecutive squares. The final loss is clipped to zero. At equivalent relative progress, the same fraction is lost after the same number of misses across schedules. The two-opportunity resilience span gives higher positions more resistance.

**L0 warning and retirement.** The prototype uses the existing milestone mapping, so any confirmed position below 1 displays L0. Once `h ≥ 1`, a failure that enters L0 arms the warning and leaves the cycle open. A failure whose pre-opportunity state is already in that warning closes the cycle on that failure's civil date. Before the first confirmed success, `h = 0` and repeated failures never arm retirement. A confirmed success at L0 restores at least L1, including from exact zero. Retirement awards nothing and freezes the cycle. Archive remains an explicit independent closure. Unscheduled days have no effect on either run or the retirement warning.

**Recovery.** On a confirmed success with gap `d = h − p > 0`, add `min(d, max(1, d/2))`. This recovers half the lost position while the gap is large, then uses the ordinary one-unit rate until the remainder fits inside a single success. When the previous high-water mark is reached, the next success earns one unit of new progress up to `G`. Recovery never overshoots the previous peak or adds new progress on the opportunity that reaches it. Failures reset recovery-run length. Keep the historical peak even at exact zero. The Lab's next success at zero can therefore recover faster than a restarted cycle can.

**AVOID evidence.** Confirmed avoidance is a success and a recorded violation is a failure. Today's provisional and older unconfirmed opportunities change neither authoritative progress, failure or recovery momentum, nor retirement. The dashed trace is a counterfactual that treats older unconfirmed evidence as successful. Only the confirmed trace can establish or retire a practice. Reconciliation replays outcomes in civil-date order. The default report observes 365 days and leaves any undecided cycle open.

**Restart.** A retired behavior remains available for restart. It keeps the same identity and evidence, opens a fresh cycle at L0, and resets the peak and both runs. The experiment restarts 14 civil days after retirement, beginning eligible practice on the next civil day and anchoring alternate-day schedules there. The waiting period is specific to the fixture. The prior cycle remains closed and read-only.

## Scheduling and civil days

- **Daily** starts on the requested enrollment date and repeats every civil day.
- **Every other day** includes the requested date and dates at even civil-day distance from that anchor.
- **Selected weekdays** use a nonempty set of Gregorian weekdays. The first opportunity is the first matching day on or after enrollment. Later opportunities are strictly after the prior scheduled date. Fixtures cover every weekly frequency. They use Monday for weekly, Tuesday/Friday for twice weekly, Monday/Wednesday/Friday for MWF, Monday/Tuesday/Thursday/Saturday for four days, Monday–Friday for five days, and Monday–Saturday for six days. Empty sets and less frequent recurrences are outside this proposal.
- New scheduled cycles should capture the civil anchor, weekday set or interval, and an IANA time-zone identifier at enrollment. Determine today's scheduled civil day in that cycle's zone. Compare and replay stored calendar labels without converting their original timestamps again. Use calendar-day advancement across DST, leap days, and month and year boundaries. On travel, the pinned zone prevents duplicate or skipped opportunities when the device changes time zone. A different zone or schedule takes effect on the next cycle.
- Continuing can choose a new schedule but must begin after the prior cycle's closing civil date. The first matching opportunity can be later than the new start date. Unscheduled dates neither count nor break a run. Existing closed cycles retain their own rule set.

For enrollment on January 1, 2025, the first and last perfect opportunities are Jan 6–Mar 24 weekly, Jan 3–Feb 21 twice weekly, Jan 1–Feb 10 MWF, Jan 1–Feb 8 every other day, and Jan 1–Jan 30 daily. The executable also checks a leap-day interval, a year boundary, a spring DST interval, and an instant with different local dates in two zones.

## Simulation findings

[Recovery from zero](lab.png) · [Retirement](lab-retirement.png) · [Restart](lab-restart.png) · [All trajectories and parameter comparisons](simulation-results.md) · [Civil-day evidence](day-by-day.csv)

The table gives settled scheduled opportunities from enrollment and inclusive calendar days at the endpoint. Restart counts both cycles and excludes the inactive interval from the opportunity count.

| Scenario | Weekly | MWF | Daily |
| --- | ---: | ---: | ---: |
| Perfect establishment | 12 / 83 | 18 / 41 | 30 / 30 |
| Sustained failures after half the ideal path, retires | 12 / 83 | 15 / 34 | 21 / 21 |
| Recovery starting at exact zero, establishes | 21 / 146 | 28 / 64 | 40 / 40 |
| Restart after retirement, establishes in cycle 2 | 24 / 181 | 33 / 90 | 51 / 65 |

The mid-cycle regression sequence leaves **96%, 84%, 64%, 36%, then 0%** of the peak after successive misses. The sixth miss retires the item on all three schedules. Under the previous curve used as a counterfactual, weekly and daily would enter visible L0 on misses two and four respectively at the half-goal peak. With the selected curve they both get five misses before the warning threshold. Base 3 and base 5 give four and six respectively. Near L7 the selected curve gives six misses to visible L0 across all three schedules. The previous curve would reach visible L0 in two weekly misses versus five daily misses.

Recovery from exact zero at the half-goal peak takes four weekly, five MWF, and five daily successes. The first gains are 3, 4.5, and 7.5 units respectively. The comparison also measures one-third and two-thirds of the gap. Half restored the peak more quickly across all three schedules than one-third while preserving more than three recovery opportunities in the shorter schedules. The tempo is proportional in opportunities. Weekly practice naturally takes longer in calendar time.

Initial L0 remains open after 730 days of all failures. The alternating fixture repeatedly drops below L1 before recovering with each next success. Unconfirmed AVOID evidence never advances the authoritative position. No scenario establishes merely by consuming the ideal opportunity count.

## Migration proposal

Keep storage v4 and production progression untouched during calibration. For implementation, add a rule version and schedule snapshot to each new cycle. Keep existing open daily cycles on their original engine until their next closure. Keep all closed historical cycles on their original rules so their colors, dates, trophies, and correction provenance replay identically. Preserve existing IDs, notes, counts, and effective daily records. Migration must be idempotent and preserve the v4 pre-upgrade backup for recovery. It must never synthesize a retirement, correction, or trophy from legacy history.

Persist retirement as an explicit closure reason and date alongside the cycle boundary, using the production archive transition as the starting point. Commit the closure and effective evidence in one save. A second replay, restore, or launch must not create a second closure. Preserve the failure that triggered retirement, including its civil date. Correction APIs must validate against the stored boundary and reject writes to retired cycles, even when a hypothetical replay would otherwise reopen them. Restart must be a distinct transition on the same item identifier, with new anchored schedule metadata and no inherited recovery. Verify restoration from both old and new backup formats before enabling runtime writes.

## Decisions before production

1. **Fractional L0.** The visible level rule warns after even a small loss from the first success. From that peak, two consecutive failures retire on all schedules. Requiring exact zero would make L0 visually ambiguous unless the app introduced a distinct warning state or changed its level mapping. The experiment uses visible L0 and exposes this consequence in the calibration.
2. **Unconfirmed AVOID before retirement.** Confirm whether to defer committing an irreversible retirement while older unresolved opportunities could change the outcome through replay. If retirement is deferred, the UI needs a way to reconcile the evidence or deliberately close the item. The Lab applies the prototype confirmed-only rule without persisting any lifecycle state.
3. **Corrections that newly trigger retirement.** Decide whether Save should ask the owner to confirm a retirement when a correction produces it in preview. Once committed, the cycle is read-only.
4. **Restart boundary.** The prototype uses the next civil day. Confirm whether an explicit restart long after retirement may instead include the current civil day if scheduled.

## Reproduce

```sh
work=$(mktemp -d)
swiftc -module-cache-path "$work/cache" -D DOAVOID_LAB \
  Models/*.swift scripts/simulate-schedule-progression.swift -o "$work/simulate"
"$work/simulate" docs/design/v0.7.0/schedule-progression
```

Open **Progression Lab → Scheduled experiment** in Dev, or launch the simulator app with `--progression-lab --lab-schedule`. The CLI verifies milestones, unscheduled invariance, accelerating loss, tapering recovery, initial L0 immunity, retirement, restart, AVOID evidence, and civil boundaries.

## Verification

Tested source `a04684b937cffe8f8a8bfe05bc3d54a223ebe3c1`. All 136 schedule/scenario combinations generated byte-identical CSV and summary output on two runs. Production passed 56 simulator unit tests and Dev passed 57. The focused Dev UI test changed the Lab scenario from recovery to retirement to restart and captured all three states on the narrow simulator. Production and Dev simulator test builds and unsigned iOS device builds succeeded. The experiment has no access to persisted practice state. No physical installation or release was performed.
