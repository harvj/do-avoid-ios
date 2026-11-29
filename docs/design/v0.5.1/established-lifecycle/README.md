# Establish, move on and return

Tested source `af6359b8de2ce9f8ab191e10e5e6607a7d9d48d6`. Actual Production screenshots from iPhone 17 Pro and iPhone 16e simulators on iOS 26.2.

- [Flat Field with gold completion and active practice](field.png)
- [Diffuse Glass](field-glass.png) · [Diffuse Glass on iPhone 16e in Dark Mode](field-glass-dark.png)
- [Established — Move on and Keep practicing](completion.png)
- [Archived details with established and archived dates, practice history, and Practice again](archived-details.png)
- [The same item after reactivation](reactivated.png)

The Field shows current practice. Gold bars carry the completion color and label, and tap to open the choices. Completed bars have no clock or daily mark slot. Active items still use the normal five-column arrangement with applicable controls. The previous trophy display preference has been removed from settings. Individual achievement records, tier consolidation and the storage v3 schema are unchanged. The archive opens the same item details, including its practice history and editable dated records.

**Established — Move on** archives the item. **Keep practicing** starts a fresh 30-day cycle on the next civil day. **Practice again** reactivates the same archived item and retains earlier cycles. If reactivated on the day of archiving, the first eligible day is tomorrow so the same date cannot count twice. The Production screenshot shows this same-day path.

Screenshots with and without prior achievement records had identical pixels in the sampled Field area in both Flat and Glass. Production and Dev UI tests exercised archive and reactivation, Keep practicing, the achievement-free Field accessibility value, the archived and active details entry points, scrolling, and swipe handling.

## Time-lapse

The 365-day replay uses the production store and the actual SwiftUI Field. Both fixed-viewport MP4s run 2:33 at 480 × 1100 and 20 fps.

- [Flat MP4](progression-flat.mp4) · [Diffuse Glass MP4](progression-glass.mp4)
- [Contact sheet](contact-sheet.png) · [Selected frames and timestamps](milestones.md)
- [Replay verification report](verification.md)

Walk at lunch establishes on day 30, remains in the archive through day 179, and returns at Level 1 on day 180. The same item establishes again on day 209 and can move on with both cycles in history. The replay checks the unchanged first-cycle records and same item ID. Read daily deliberately chooses Keep practicing and begins its fresh cycle on the next civil day. The exporter checks two independent engine runs for matching state and reports.

With Xcode, an installed iOS runtime, the iPhone 17 Pro simulator type, and Python 3, use a new output directory. The exporter creates a disposable simulator and an isolated test store.

```sh
./scripts/render-progression-timelapse.sh 365 /tmp/doavoid-established-review
```

## Verification

| Edition | Unit tests | Simulator UI tests | Simulator build | Unsigned device builds |
| --- | ---: | ---: | --- | --- |
| Production | 44 passed | 11 passed on iPhone 17 Pro | Release passed | Release passed |
| Dev | 45 passed | 11 passed on iPhone 16e | DevRelease passed | DevRelease and DevDebug passed |

Both videos decoded in AVFoundation. Storage tests verified v3 migration idempotence, earlier backup restoration and identity and history preservation across a months-later return. [Selected automated results](test-results.txt)

The candidate is ready for owner-approved in-place wireless evaluation. The bundle and storage schema are unchanged. Physical swipe and haptic verification remain pending.
