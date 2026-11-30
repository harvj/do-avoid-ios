# Do/Avoid v0.8.0 daily completions

Tested source commit [`76cd7b2982e2f0095aaccff69f72df297f7783ca`](https://github.com/harvj/do-avoid-ios/commit/76cd7b2982e2f0095aaccff69f72df297f7783ca).

Daily DOs accept one to four completions. The Field shows the count beneath the title for requirements above one and marks the day complete after the final required tap. Replay credits one success for a full day, skips a partial day, and treats a finalized zero as a miss. Changing the requirement reevaluates Today and preserves prior dates, the cycle, and any activity above the new requirement.

The calendar prints the recorded completed/required fraction for partial days in the tile’s normal text color. The checkmark, red X, blank pending state, progression fill, and bottom-right level label are visible in the same fixture. A staged correction updates the preview immediately. Save persists the new count and records the before and after entries. Cancel discards the staged changes.

## Simulator captures

The captures come from shipping Field and history views. Dark captures use Dev and show its header. The Progression Lab mode was inactive.

- [Main Field](field.png) shows Drink Water at 2/4 and Take Meds at 1/2.
- [Drink Water at 0/4](field-water-0.png), [1/4](field-water-1.png), [2/4](field-water-2.png), and [4/4](field-water-4.png).
- [Narrow Field](field-narrow-dark.png), [New Item](new-item-three.png), and [item details](details-two.png).
- Flat Light at [75%](history-min-flat-light.png) and [250%](history-max-flat-light.png).
- Diffuse Glass Light at [75%](history-min-glass-light.png) and [250%](history-max-glass-light.png).
- Flat Dark at [75%](history-min-flat-dark.png) and [250%](history-max-flat-dark.png).
- Diffuse Glass Dark at [75%](history-min-glass-dark.png) and [250%](history-max-glass-dark.png).
- [Staged correction](history-correction-preview.png) changes Nov 29 from 2/3 to 1/3 and leaves Save and Cancel available.

`HistoryInteractionTests.testDailyCountEvidenceFlat` and `testDailyCountEvidenceGlass` use date-relative fixtures. For Drink Water, the fixture starts four days before Today with a 4/4 success. It then records 1/4, a miss, and 2/3, and restores the requirement of four for Today. The UI test records Today’s completions through ordinary Field taps. The config test starts with an empty store and creates a three-count DO through New Item. For a repeat capture, set the Simulator system appearance and export the XCTAttachments from the result bundle.

## Migration and installation

Storage v7 reads v6 and earlier snapshots. A legacy marked daily DO contributes one completion against the default requirement of one. Existing notes, generic count fields, entry and item IDs, correction provenance, past cycles, and trophies carry forward. Dates without activity remain absent from the stored entries. The lifecycle’s effective-date settings provide their historical requirement. The migrator retains the previous primary bytes and uses the existing backup recovery path.

The in-place iPhone 16e Simulator upgrade from v0.7.0 Dev to v0.8.0 Dev retained the sandbox contents and original snapshot bytes, wrote a v7 backup, and relaunched successfully. The v7 backup recovery test also restored a partial day and its correction records. A v0.7.0 binary cannot open the v7 primary snapshot.

## Verification

| Simulator tests | Production | Dev |
| --- | ---: | ---: |
| Full regression at `7e251401dcbe247455991d29739b510a60fe65ed` | 66 unit and 25 UI passed | 67 unit and 26 UI passed |
| After the visual refinements at `76cd7b2982e2f0095aaccff69f72df297f7783ca` | 66 unit and 4 targeted UI passed | 67 unit and 4 targeted UI passed |

The final targeted runs included creation and details configuration, canceled Glass presses, Flat and Diffuse Glass history, count editing, and Save and Cancel. The screenshot matrix uses the iPhone 17 Pro in Light Mode and the narrower iPhone 16e in Dark Mode, both on iOS 26.2. At 250% on the narrow Simulator, the final row can extend below the viewport and can be reached by scrolling.

Both schemes built for the Simulator. Unsigned device builds passed for Production Release and DevRelease. DevDebug build `2525.22.47` was signed with the existing Personal Team, and the signature and device provisioning were verified.

The candidate is ready for an in-place Dev install after owner approval. Physical-device haptics and VoiceOver remain unverified. The paired iPhone has received no installation, and the release has not been published.
