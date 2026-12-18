# Follow a visit from the form to “Synced”

[Project home](../../README.md) · [Architecture](Architecture.md) · [Compare the original](RefactoringGuide.md)

A shop visit can be saved, visible and pending at the same time. Saving answers whether the visit is on the phone. Today’s query decides whether it appears on screen. Delivery state determines whether the demo will try to send it.

## 1. Prepare the draft

[VisitFormViewModel](../App/Features/LogVisit/VisitFormViewModel.swift) evaluates two independent rules. A note alone requires discard confirmation. Saving requires a shop name after trimming whitespace and newlines, a selected outcome and no photo load in progress.

```text
Choose a photo → load bytes → apply orientation and resize → encode JPEG
      │                                                        │
      └─ replaced or removed → ignore stale result              ▼
                                                        draft.photo
```

[VisitFormView](../App/Features/LogVisit/VisitFormView.swift) ties the loading task to the picker selection. [PhotoProcessor](../App/Core/PhotoProcessor.swift) preserves proportions, limits the longer edge to 960 pixels and encodes at quality 0.75. That setting does not guarantee a file size. If a replacement fails, the previous photo stays in the draft. Remove it explicitly to save without a photo.

## 2. Save locally

```text
Save visit
  └─ VisitFormViewModel.save()
       ├─ Invalid or loading → keep the draft open
       └─ Valid → trim shop name → call the injected save function
            └─ SQLiteVisitRepository.save → Ledger.add → one INSERT
                 ├─ Write fails → show error and retain the draft
                 └─ Write succeeds → request Today refresh → dismiss form
```

[Ledger.add](../App/Data/Ledger.swift) assigns a UUID and timestamp. The new row contains the note, optional JPEG and initial delivery values. A separate queue insert is unnecessary. If the refresh after saving fails, the row remains committed. Use **Retry** on Today to reload it.

## 3. Refresh and deliver

The active screen polls every two seconds. Saving, connectivity changes and tapping **Retry** also trigger refreshes. The periodic task stops when the scene becomes inactive. There is no scheduled background delivery worker.

```text
TodayViewModel.refresh()
  └─ SQLiteVisitRepository.refreshToday(online:)
       ├─ SyncService.syncOne
       │    ├─ Offline or no eligible row → skip the attempt
       │    └─ Oldest eligible row → call sender
       │         ├─ Accepted → mark synced and increment attempts
       │         └─ Failed → increment attempts and store next due time
       └─ Ledger.today → newest first → update the displayed list
```

[SyncService](../App/Data/SyncService.swift) returns true when it attempted delivery, including a failed attempt. The row’s `synced` flag records acknowledgement. A delivery failure still permits a local read. A database failure propagates to [TodayViewModel](../App/Features/Today/TodayViewModel.swift), which keeps the previous list and shows a retry alert. The next successful refresh clears the error.

## 4. Trace one visit across midnight

Assume this is the only pending visit. Times are local. Every row below refers to the same visit ID.

| Time | Event | Stored state | What Today shows |
| --- | --- | --- | --- |
| 23:59:50 | Save offline | Pending, 0 attempts | Pending visit |
| 23:59:58 | Reconnect and try delivery | Demo rejects it, 1 attempt, due at 00:00:03 | Pending visit |
| 00:00:00 | Refresh after midnight | Still pending, too early to retry | Empty log |
| 00:00:04 | Next eligible online refresh in this example | Demo accepts it, 2 attempts, synced | Empty log |

The [two Ledger queries](../App/Data/Ledger.swift) explain the result.

| Query | Eligible rows | Order |
| --- | --- | --- |
| `today` | Timestamp at or after local midnight and before the next local midnight | Newest first |
| `nextPendingVisit` | `synced = 0` and `due <= now`, across all dates | Oldest first, one row |

The next calendar midnight can be more or less than 24 hours away from the previous one. The calendar supplies both boundaries. Changing the device time zone can change which visits appear today.

## 5. Understand retry timing

[RetryPolicy](../App/Domain/RetryPolicy.swift) uses the number of attempts **before** the current failure. Delays in seconds are `5 → 10 → 20 → 40 → 80 → 160 → 300`, then 300 for every further failure. The demo normally exercises only the first delay. [SyncServiceTests](../FieldbookTests/SyncServiceTests.swift) simulate repeated failures.

A due time is the earliest eligible retry. Actual delivery waits for an online refresh. Another eligible visit can proceed while the first waits. Closing the app preserves both the attempt count and the due time in SQLite.

For a pending visit, check connectivity, whether the app is active, and whether the delay has elapsed. For a missing visit, check the local date first. The app has no history screen.
