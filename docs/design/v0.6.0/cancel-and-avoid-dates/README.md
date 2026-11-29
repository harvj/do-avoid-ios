# Contextual Cancel and AVOID civil-day rules

Tested source `d635a1ba3b747b08fafc2d1c587e2095ef4943de`. Screenshots are native iPhone simulator captures from isolated test fixtures.

## Interaction

The shared contextual panel places a neutral outlined Cancel below the outcome controls and aligns it trailing. DO and AVOID outcome controls keep their respective accents. Cancel, tapping outside, and the accessibility escape action dismiss the panel. Outcome selections continue to stage landscape edits for a separate Save. The portrait daily editor and archive confirmation use the same dismissal treatment.

An open-cycle AVOID date before today accepts confirmed avoidance or violation. Today accepts a violation or clearing it back to provisional. A successful avoidance cannot be confirmed for today. The same validation applies on draft creation, again for replay and atomic Save, and at the model correction boundary. A draft to clear a violation becomes invalid if the civil day rolls over before saving. Closed cycles and pending achievements retain their existing protection.

Clearing today leaves it eligible for the existing yesterday finalization rule when the date changes. Previously stored explicit unconfirmed entries from older builds, and older gaps that did not qualify for automatic confirmation, remain historical evidence. Backup recovery retains those records. The chart calls them unconfirmed and retains their existing dotted symbol and conditional progression credit. Their presence cannot be selected as a new past correction. The storage format, trophy rules, and progression thresholds and arithmetic are unchanged.

## Simulator evidence

- [Today’s AVOID editor](today-avoid-dark.png) · [Clear today’s violation](today-clear-dark.png)
- [Yesterday’s confirmed AVOID in Light Mode](yesterday-avoid-light.png) · [Dark Mode](yesterday-avoid-dark.png) · [Earlier unconfirmed AVOID](past-avoid-light.png)
- [DO editor](do-dark.png) · [AVOID editor in Light Mode](today-avoid-light.png)
- [Portrait archive confirmation](archive-light.png)

A current outcome is shown in the outcome summary. The editor offers only choices that would change it. The unconfirmed past example shows both valid past outcomes.

## Verification

Unit tests cover local civil-day rollover, a draft crossing midnight, both directions of past correction, and restoring legacy unconfirmed evidence. Simulator tests cover neutral Cancel, Save, closed-cycle inspection, Light and Dark Mode, and Flat and Glass. The normal verification uses disposable simulator storage. The narrow Accessibility Medium check passed. Taller panels scroll, so the trailing Cancel can sit below the initial viewport at that size. The signed Dev build `0.6.0 (2524.18.15)` is prepared for approval via the existing `./scripts/install-dev-iphone.sh` workflow.

| Verification | Production | Dev |
| --- | ---: | ---: |
| Unit tests | 56 passed | 57 passed |
| Simulator UI tests | 17 passed | 17 passed |
| Simulator build | Release passed | DevRelease passed |
| Unsigned device build | Release passed | DevRelease and DevDebug passed |
