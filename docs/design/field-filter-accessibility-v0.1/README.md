# Field filter accessibility

Tested implementation `0765f0e81ccb6faf99b31ccc5a175944e30fb906`. The filter strip measures the labels at the selected Dynamic Type size. It expands at accessibility sizes and uses two rows when the three choices and swipe grip need more width. The visible labels keep their full text and the selected state remains available to VoiceOver. The swipe grip keeps its original transitions and stays separate from Field scrolling.

| Simulator capture | What it shows |
| --- | --- |
| [Before on iPhone 16e](../field-level-labels-v0.1/field-dark-accessibility.png) | AVOIDs wraps at Accessibility Medium in Dark Mode. |
| [After on iPhone 16e](field-iphone-16e-accessibility-medium.png) | All three labels fit on one line at Accessibility Medium in Dark Mode. |
| [Large text on iPhone 17 Pro](field-iphone-17-pro-accessibility-xl.png) | Two-row fallback at Accessibility Extra Extra Large in Light Mode. |
| [Maximum size on iPhone 16e](field-iphone-16e-accessibility-max.png) | Two-row fallback with full labels in Dark Mode. |
| [AVOIDs selected at maximum](../field-daily-status-v0.1/field-dark-accessibility.png) | The narrow two-row filter responds to selection at the maximum size. |
| [Default size](../field-daily-status-v0.1/field-iphone-17-pro.png) | Compact single row at the standard text size. |

Verified production and Dev XCTest suites, simulator builds, and unsigned device builds. The same candidate and full results are recorded with the [Field daily-status evidence](../field-daily-status-v0.1/). Physical-device testing remains pending owner review.
