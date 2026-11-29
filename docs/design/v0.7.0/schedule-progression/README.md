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

The current Dev Lab uses production projections with dated fixtures for ideal runs, single and repeated setbacks, full regression, lower-level resilience, and unconfirmed AVOID history. The new experiment leaves those fixtures available under **Daily engine**. The CLI checks that the experimental 30-opportunity recurrence reproduces production confirmed and conditional positions at every step of each daily scenario.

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

## Opportunity recurrence and endpoints

The experiment substitutes the opportunity goal for the production day target. Regression uses `H = ceil((G/6) × (0.4 + 0.6r))` with a fractional interval before rounding. This avoids truncating an odd goal early. Recovery retains the tapered production gain `1 + (j−1)G/30`, with the same floor and ceiling. Resilience, failures, and recovery runs change only when a scheduled outcome is observed. An unscheduled Tuesday between scheduled outcomes is a neutral row and cannot close an attempt.

The solid plot and displayed level use confirmed position. The dashed plot includes older unconfirmed avoidance as conditional credit. This means an unconfirmed streak cannot advance the displayed level past L0 before the first confirmed success. The current day does not consume a settled opportunity while still provisional. After civil-day finalization, an unattended scheduled day can remain unconfirmed under the existing AVOID rules. Corrections replay the date-ordered evidence.

The experiment tests a fixed budget of `G` opportunities. A settled budget can establish at L7, end below L7, or wait for confirmation if the conditional track could establish. Expiry below L7 is a distinct outcome with no trophy. An existing stored award should remain immutable. Whether below-L7 expiry requires acknowledgment and how long an unconfirmed endpoint can wait are product decisions.

## Scheduling and civil days

- **Daily** starts on the requested enrollment date and repeats every civil day.
- **Every other day** includes the requested date and dates at even civil-day distance from that anchor.
- **Selected weekdays** use a nonempty set of Gregorian weekdays. The first opportunity is the first matching day on or after enrollment. Later opportunities are strictly after the prior scheduled date. Fixtures cover every weekly frequency. They use Monday for weekly, Tuesday/Friday for twice weekly, Monday/Wednesday/Friday for MWF, Monday/Tuesday/Thursday/Saturday for four days, Monday–Friday for five days, and Monday–Saturday for six days. Empty sets and less frequent recurrences are outside this proposal.
- New scheduled cycles should capture the civil anchor, weekday set or interval, and an IANA time-zone identifier at enrollment. Determine today's scheduled civil day in that cycle's zone. Compare and replay stored calendar labels without converting their original timestamps again. Use calendar-day advancement across DST, leap days, and month and year boundaries. On travel, the pinned zone prevents duplicate or skipped opportunities when the device changes time zone. A different zone or schedule takes effect on the next cycle.
- Continuing can choose a new schedule but must begin after the prior cycle's closing civil date. The first matching opportunity can be later than the new start date. Unscheduled dates neither count nor break a run. Existing closed cycles retain their own rule set.

For enrollment on January 1, 2025, the first and last perfect opportunities are Jan 6–Mar 24 weekly, Jan 3–Feb 21 twice weekly, Jan 1–Feb 10 MWF, Jan 1–Feb 8 every other day, and Jan 1–Jan 30 daily. The executable also checks a leap-day interval, a year boundary, a spring DST interval, and an instant with different local dates in two zones.

## Simulation findings

[Native Dev Lab side-by-side plots](lab.png) · [Summary of all 80 runs](simulation-results.md) · [Civil-day table](day-by-day.csv)

- Every approved ideal checkpoint is exact. The 12-, 18-, and 30-opportunity paths reach L7 on the final successful opportunity. The twice-weekly and every-other-day paths do as well.
- The fixed budget has a hard consequence. Every opportunity adds at most one unit beyond the previous high-water mark, so any confirmed failure in a budget of `G` makes L7 unreachable. One early failure leaves weekly, MWF, and daily at L6. One late failure leaves weekly at L5 and MWF and daily at L6.
- Three failures at mid-cycle leave weekly at L2, MWF at L3, and daily at L5 after remaining practice. The same consecutive run consumes one quarter of a weekly budget and one tenth of a daily budget. A discrete horizon amplifies this difference.
- In the recovery fixture, weekly falls from 6 to 4.94 on opportunity 7 and recovers to 6 by opportunity 9. MWF falls from 9 to 8.42 on opportunity 10 and regains 9 on the next scheduled success. Daily falls from 15 to 12.35 after two failures and regains 15 in two recovery successes. The first loss consumes about 8.8% of the goal for weekly, 3.2% for MWF, and 1.6% for daily. After its second loss, daily has lost about 8.8% of the goal. The intervening unscheduled calendar days do not affect the runs.
- A single failure after a first success can return confirmed practice below the L1 threshold without quite reaching zero. Weekly alternating outcomes can reset to zero repeatedly. The expected effect of rounding and the L0 threshold needs design review.
- A provisional last day remains open with no extra position. If it settles as a confirmed success on a perfect run, establishment is possible. If it settles as a violation, the run expires below L7. The earlier-unconfirmed fixture only reaches the goal in the conditional track. Its endpoint awaits evidence and awards nothing.

## Migration proposal

Version the per-cycle progression rules and schedule definition in the next storage schema. Keep item and entry IDs, civil dates, correction journals, names, notes, counts, closed boundaries, and trophies unchanged. Historical replay uses the cycle's original rule version and level mapping. Existing awards remain earned events even if a hypothetical new replay would differ.

Keep in-flight daily cycles on the v0.6 model through their next closure. Applying the new fixed budget mid-cycle could immediately expire a long-running item. Create a new scheduled cycle only through an explicit start, continuation, or reactivation. New cycles store rule version, schedule, zone, anchor, goal, and opportunity budget. Preserve the v4 backup before an atomic upgrade and test both migration and recovery. A calendar containing old and new attempts must explain the old L1 starting state and the new L0 starting state. No migration step should infer a confirmation, expiry, or award.

## Decisions before implementation

1. **Budget and recovery.** Decide whether the nominal goal is also the exact expiry budget. For a less punishing cycle, test an explicit grace budget while retaining ideal goal and thresholds. Keep that evaluation separate from changing the recurrence. Any added opportunities should be visible to the user.
2. **Short schedules.** Decide whether to adjust the rounded regression horizon or L0 threshold once the weekly sensitivity is acceptable. The experiment keeps the production exponent and recovery increment.
3. **AVOID cutoff.** Decide how long confirmation can remain open after the budget runs out, and whether to offer an explicit close without establishment. Do not infer success from elapsed time.
4. **Experience and storage.** Agree on the L0 visual treatment, scheduled clocks, expiry acknowledgment, and zone choice before exposing controls. Keep schedule edits prospective.
5. **Implementation sequence.** First agree on budget and statuses. Then implement a versioned pure engine and dual replay parity tests. Next build storage migration and schedule editing. Only after that integrate Field and calendar presentation, run simulator and in-place migration verification, and review on hardware.

## Reproduce

```sh
work=$(mktemp -d)
swiftc -module-cache-path "$work/cache" -D DOAVOID_LAB \
  Models/*.swift scripts/simulate-schedule-progression.swift -o "$work/simulate"
"$work/simulate" docs/design/v0.7.0/schedule-progression
```

Open **Progression Lab → Scheduled experiment** in Dev, or launch the simulator app with `--progression-lab --lab-schedule`. The CLI validates the approved thresholds, daily recurrence parity, unscheduled invariance, recovery, expiry, AVOID endpoints, and date boundaries. Repeated runs produced byte-identical CSV and summary files. The v0.6.0 baseline passed 56 Production unit tests and 57 Dev unit tests.
