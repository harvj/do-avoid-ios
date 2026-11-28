# 750-day production replay

Gregorian UTC from January 1, 2024. Two independently seeded runs matched. Rendered state SHA-256 `25daf07f220d76e5590db3b9673e4472b4305a3c061c3a6f4b6b572f08d47c85`.

Successful/unsuccessful counts describe eligible simulated activity. A successful AVOID is provisional until the next foreground confirmation. Regressions count decreases in displayed level within the same cycle.

| Item | Type | Pattern | Eligible days | Success | Miss / violation | Highest | Regressions | Cycles | Yellow | Silver | Gold | Final |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | --- |
| Read daily | DO | Complete every day; continue | 750 | 750 | 0 | 7 | 0 | 25 | 0 | 1 | 2 | Active |
| Skip soda | AVOID | Avoid every day; confirm yesterday; continue | 726 | 726 | 0 | 7 | 0 | 24 | 4 | 0 | 2 | Active |
| Stretch | DO | Miss every thirteenth day | 750 | 693 | 57 | 7 | 0 | 21 | 1 | 0 | 2 | Active |
| Skip late coffee | AVOID | Violate every seventeenth day | 728 | 684 | 44 | 7 | 0 | 22 | 2 | 0 | 2 | Active |
| Practice piano | DO | Three consecutive misses every 27 days | 750 | 666 | 84 | 7 | 36 | 18 | 3 | 1 | 1 | Active |
| Avoid late snacks | AVOID | Two violations on days 22 and 23; then recover | 726 | 724 | 2 | 7 | 1 | 24 | 4 | 0 | 2 | Active |
| Study Spanish | DO | Alternate nine successful and three missed days | 750 | 564 | 186 | 2 | 62 | 0 | 0 | 0 | 0 | Active |
| Walk at lunch | DO | Complete first cycle, then stop | 30 | 30 | 0 | 7 | 0 | 1 | 1 | 0 | 0 | Archived |
| Avoid scrolling | AVOID | Avoid six days, violate one; continue | 733 | 626 | 107 | 7 | 0 | 17 | 2 | 1 | 1 | Active |
| Sketch | DO | Miss days 20 through 24; resume daily | 750 | 745 | 5 | 7 | 2 | 24 | 4 | 0 | 2 | Active |
