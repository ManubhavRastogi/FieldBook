# Where Fieldbook keeps its state

[Project home](../../README.md) · [Follow a visit](DataFlow.md) · [Compare the original](RefactoringGuide.md)

Start at [FieldbookApp](../App/FieldbookApp.swift). It creates one SQLite repository, one network monitor and one Today view model. The visit form gets a fresh draft each time its sheet opens. Both screens use the same repository, so a saved visit can appear immediately in Today.

## Two ways into the same database

```text
NetworkMonitor ── connectivity change ──┐
                                       ▼
TodayView ── refresh or retry ──► TodayViewModel
                                       │ refreshToday(online:)
                                       ▼
                               TodayVisitRepository
                                       │ implemented by
                                       ▼
VisitFormViewModel ── save ──► SQLiteVisitRepository
                              │                   │
                              │ add / read        │ attempt delivery
                              ▼                   ▼
                            Ledger ◄──────── SyncService
                              │              selects and records
                              ├── RetryPolicy
                              └── SQLiteStatement ──► visits.sqlite
```

The read path uses a [protocol](../App/Domain/TodayVisitRepository.swift) with one operation. A test can return an empty day, a populated day or an error without opening SQLite. The form needs only a write operation, so it receives a throwing closure. [TodayView](../App/Features/Today/TodayView.swift) adds a refresh after the write succeeds.

## Who owns what?

| Lifetime | Owner | Responsibility |
| --- | --- | --- |
| App | [NetworkMonitor](../App/Data/Network/NetworkMonitor.swift) | Reports path status on the main actor. A subscription ID filters queued events after a stop or restart. |
| App | [TodayViewModel](../App/Features/Today/TodayViewModel.swift) | Publishes the current list, online status and read error. It preserves the previous list on failure and accepts an empty list on success. |
| App | [SQLiteVisitRepository](../App/Data/SQLiteVisitRepository.swift) | Opens the ledger on first use. It caches only a successful open so a subsequent refresh can retry. |
| Active screen | [TodayView](../App/Features/Today/TodayView.swift) | Presents the sheet and retry alert. Its scene-phase task refreshes immediately and then every two seconds while active. |
| Presented sheet | [VisitFormView](../App/Features/LogVisit/VisitFormView.swift) | Owns picker selection, cancellation, confirmation and dismissal. |
| Presented sheet | [VisitFormViewModel](../App/Features/LogVisit/VisitFormViewModel.swift) | Holds the draft, validates it and invokes the injected save function. Closing the sheet discards the in-memory draft. |
| One refresh | [SyncService](../App/Data/SyncService.swift) | Attempts at most one eligible visit and asks the ledger to record the outcome. |
| One SQL operation | [SQLiteStatement](../App/Data/SQLiteStatement.swift) | Prepares statements, binds values, reads results and finalizes the statement on release. |

## Where to make a change

| Change | Edit first | Check |
| --- | --- | --- |
| Shop validation or discard rules | [VisitFormViewModel](../App/Features/LogVisit/VisitFormViewModel.swift) | [Form tests](../FieldbookTests/VisitFormViewModelTests.swift) |
| What appears after a read failure | [TodayViewModel](../App/Features/Today/TodayViewModel.swift) | [Today tests](../FieldbookTests/TodayViewModelTests.swift) |
| Image dimensions or JPEG quality | [PhotoProcessor](../App/Core/PhotoProcessor.swift) | [Photo tests](../FieldbookTests/PhotoProcessorTests.swift) |
| Retry intervals | [RetryPolicy](../App/Domain/RetryPolicy.swift) | [Policy tests](../FieldbookTests/RetryPolicyTests.swift) and [delivery tests](../FieldbookTests/SyncServiceTests.swift) |
| Day boundaries or sorting | [Ledger.today](../App/Data/Ledger.swift) | [Ledger tests](../FieldbookTests/LedgerTests.swift) |
| Connection updates | [NetworkMonitor](../App/Data/Network/NetworkMonitor.swift) | [Monitor tests](../FieldbookTests/NetworkMonitorTests.swift) |
| A stored field | [Visit](../App/Domain/Visit.swift), then [Ledger](../App/Data/Ledger.swift) | [Reopen test](../FieldbookTests/VisitStorageTests.swift) and an existing database |

For visual changes, start with [AppColors](../App/Core/AppColors.swift), [VisitSummaryView](../App/Features/Today/Components/VisitSummaryView.swift), [EmptyVisitsView](../App/Features/Today/Components/EmptyVisitsView.swift) or [VisitRowView](../App/Features/Today/Components/VisitRowView.swift). Each component has a preview. Add app source files to the Fieldbook target and test files to FieldbookTests.

## Constraints worth knowing

- **Serial access.** Both view models run on the main actor. The repository and ledger rely on callers to serialize access. Today’s query reads photo bytes for every returned visit, even when the list is unchanged. Large logs can increase refresh work on the UI thread.
- **Local delivery.** The synchronous demo sender can only simulate success or failure. A real endpoint would require decisions about asynchronous delivery, overlapping attempts and server-side handling of duplicate IDs.
- **Schema changes.** The database lives at `Application Support/visits.sqlite` inside the app container. `CREATE TABLE IF NOT EXISTS` leaves existing tables unchanged. A future column change needs an upgrade path for installed databases. Keep the shared SELECT column order aligned with the row decoder.
