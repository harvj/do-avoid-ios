# Schedule simulation results

The experiment starts on January 1, 2025. Each cell shows final level and confirmed position.
Expired and established are final outcomes. Awaiting confirmation means the budget has been reached and qualifying evidence is unresolved. Open means the last civil day is still in progress.

| Pattern | Weekly (12) | Twice weekly (15) | MWF (18) | Every other day (20) | Four days weekly (21) | Weekdays (24) | Six days weekly (27) | Daily (30) |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Perfect practice | L7, 12.00, Established | L7, 15.00, Established | L7, 18.00, Established | L7, 20.00, Established | L7, 21.00, Established | L7, 24.00, Established | L7, 27.00, Established | L7, 30.00, Established |
| One early failure | L6, 10.00, Expired below L7 | L6, 13.00, Expired below L7 | L6, 16.00, Expired below L7 | L6, 18.00, Expired below L7 | L6, 19.00, Expired below L7 | L6, 22.00, Expired below L7 | L6, 25.00, Expired below L7 | L6, 28.00, Expired below L7 |
| One late failure | L5, 9.60, Expired below L7 | L6, 13.00, Expired below L7 | L6, 16.00, Expired below L7 | L6, 18.00, Expired below L7 | L6, 19.00, Expired below L7 | L6, 22.00, Expired below L7 | L6, 25.00, Expired below L7 | L6, 28.00, Expired below L7 |
| Consecutive failures | L2, 3.00, Expired below L7 | L3, 5.00, Expired below L7 | L3, 6.00, Expired below L7 | L3, 7.00, Expired below L7 | L3, 8.00, Expired below L7 | L3, 9.00, Expired below L7 | L5, 20.00, Expired below L7 | L5, 23.00, Expired below L7 |
| Alternating outcomes | L0, 0.00, Expired below L7 | L1, 1.00, Expired below L7 | L0, 0.76, Expired below L7 | L0, 0.76, Expired below L7 | L1, 1.00, Expired below L7 | L0, 0.76, Expired below L7 | L1, 1.00, Expired below L7 | L0, 0.89, Expired below L7 |
| Recovery after regression | L5, 9.00, Expired below L7 | L5, 12.00, Expired below L7 | L6, 16.00, Expired below L7 | L6, 18.00, Expired below L7 | L6, 19.00, Expired below L7 | L5, 19.00, Expired below L7 | L6, 23.00, Expired below L7 | L6, 26.00, Expired below L7 |
| Mostly unsuccessful | L0, 0.00, Expired below L7 | L1, 1.00, Expired below L7 | L0, 0.00, Expired below L7 | L1, 1.00, Expired below L7 | L0, 0.76, Expired below L7 | L0, 0.00, Expired below L7 | L0, 0.00, Expired below L7 | L1, 1.00, Expired below L7 |
| AVOID today provisional | L6, 11.00, Open | L6, 14.00, Open | L6, 17.00, Open | L6, 19.00, Open | L6, 20.00, Open | L6, 23.00, Open | L6, 26.00, Open | L6, 29.00, Open |
| AVOID past unconfirmed | L4, 6.00 (conditional 12.00), Awaiting confirmation | L3, 7.00 (conditional 15.00), Awaiting confirmation | L4, 9.00 (conditional 18.00), Awaiting confirmation | L4, 10.00 (conditional 20.00), Awaiting confirmation | L3, 10.00 (conditional 21.00), Awaiting confirmation | L4, 12.00 (conditional 24.00), Awaiting confirmation | L3, 13.00 (conditional 27.00), Awaiting confirmation | L4, 15.00 (conditional 30.00), Awaiting confirmation |
| Expiration at L0 | L0, 0.00, Expired below L7 | L0, 0.00, Expired below L7 | L0, 0.00, Expired below L7 | L0, 0.00, Expired below L7 | L0, 0.00, Expired below L7 | L0, 0.00, Expired below L7 | L0, 0.00, Expired below L7 | L0, 0.00, Expired below L7 |

The day-by-day CSV includes unscheduled rows, civil dates, failure and recovery runs, and the conditional estimate.
