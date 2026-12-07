# Do/Avoid App Store and TestFlight copy

## App information

| Field | Proposed value |
| --- | --- |
| Store name | Do/Avoid, subject to availability |
| Installed name | Do/Avoid |
| Platform | iOS, with iPhone and iPad support |
| Primary language | English (U.S.) |
| Bundle ID | com.jimharvey.DoAvoid |
| SKU | doavoid-ios |
| Primary category | Productivity |
| Subtitle | Track what you do and avoid |
| Keywords | habits,routine,practice,daily,tracker,goals,progress,calendar,checklist,consistency |
| App icon | [Production AppIcon, 1024×1024](../../../Assets.xcassets/AppIcon.appiconset/AppIcon.png) |
| Marketing URL | `https://harvj.com/do-avoid` |
| Support URL | `https://harvj.com/support` · [app-specific reference for Auth](support.md) |
| Privacy policy URL | `https://harvj.com/privacy` · [app-specific reference for Auth](privacy-policy.md) |
| Public support contact | `support@harvj.com` · pending Auth verification |

Use the Production Field captures for [iPhone Dynamic Island medium](field-iphone-medium.png), [iPhone Dynamic Island large](field.png), and [13-inch iPad](field-ipad.png). These are opaque PNGs at native resolutions. Confirm that both URLs resolve publicly over HTTPS without authentication before entering them in App Store Connect. Auth owns the shared URLs and mailbox. Their status is pending Auth verification. Add an accessible in-app privacy link before App Review.

## Description

Do/Avoid helps you keep track of things you want to do and things you want to avoid.

Create a DO for a practice you want to repeat, or an AVOID for a behavior you want to notice. Choose a daily, every-other-day, weekly, or custom weekday schedule. For daily DOs, set a goal of one to four completions and tap the item to record each one.

See your progress as a practice develops, look back at past days, and correct a record when you need to. Archive a practice and resume it later while keeping its earlier history. Choose Flat or Diffuse Glass for the Field.

The app works offline and requires no account.

## App Review notes

The app is available immediately on first launch. There is no login or demo credential. In the Field, select Add New, create a daily DO with a requirement of two, and tap the item twice to complete today. Tap again to return today to zero. Create an AVOID to try marking and clearing a violation. Use the ellipsis for item details and Activity history. On iPhone, rotate to landscape for the calendar and try a correction using Save or Cancel. The app has no ads, subscriptions, or in-app purchases in this build.

## TestFlight beta description

Try Do/Avoid’s Field, schedules, and history using sample items. Create a daily DO with two to four completions, record a partial day, finish it, then tap once more to reset. Try an AVOID, switch between Flat and Glass, and edit a past day. Let us know your device model, iOS version, and what happened if you encounter an issue. Use fictional item names in screenshots and beta feedback.

### What to Test

Create a new DO and AVOID. Complete and reset a two-count DO. Change its requirement and verify past dates keep their original counts. On iPhone, rotate to landscape and try a correction, then use both Save and Cancel. Check Flat and Glass, Light and Dark Mode, and larger text. If you use the separate Dev app, confirm its history still opens independently.

### Beta App Review

Sign-in is unnecessary. Use the App Review notes above as the walkthrough. The Account Holder should provide a reachable reviewer contact in App Store Connect. Use the shared feedback email after Auth verifies it.

## Age rating and privacy

Use Apple's questionnaire to determine the age rating. Expect 4+ in regions using that scale, based on the app's built-in content and features. The app has private item titles and no public user-generated content, chat, advertising, unrestricted browser, gambling, or built-in mature content. Choose the questionnaire answers for the current binary and leave Made for Kids off. [Apple age-rating questionnaire](https://developer.apple.com/help/app-store-connect/manage-app-information/set-an-app-age-rating/)

Select **No, we do not collect data from this app**, based on the audited binary. The app has no accounts, app-operated network service, telemetry, tracking, advertising, or integrated third-party SDKs. Review the disclosure if the app or integrations change. [App Store privacy details](https://developer.apple.com/app-store/app-privacy-details/)
