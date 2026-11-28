# Field level labels

Tested implementation `54d28a75af4de1953eac07a7250b13326d46def9` on iOS Simulator 26.2.

- [iPhone 17 Pro](field.png) shows low and mid-level DOs, AVOIDs, wrapped titles, and a gold item. The completed row displays **COMPLETE** beneath **DO** and retains its trophy.
- [iPhone 16e](field-iphone-16e.png) shows the same Field at a narrower width.
- [Dark Mode](field-dark-avoid.png) shows all six active AVOID labels, including a provisional L6 awaiting confirmation.
- [Dark Mode with Accessibility Medium](field-dark-accessibility.png) shows the narrow Field with enlarged titles. Corner labels follow the existing size cap and stay clear of the titles. The existing AVOIDs filter wraps at this size.

Labels use the existing progression projection and share the **DO / AVOID labels** setting. The existing black or white ink was checked against every card color. The smallest calculated contrast ratio was 5.15:1.

Production passed 35 unit tests and 3 UI tests. Dev passed 36 unit tests and 3 UI tests. Production Release and DevRelease simulator and unsigned device builds passed, along with unsigned DevDebug for the installer. The new unit test covers L1 through L6, L6 awaiting confirmation, and awarded completion.
