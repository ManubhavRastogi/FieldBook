# Comparing the original and refactored Fieldbook

[Project home](../../README.md) · [Architecture](Architecture.md) · [Follow a visit](DataFlow.md)

Open the original `Fieldbook/_prototype/App` beside the refactored `App` directory. The original has two Swift files. The refactor has 19. A whole-folder diff mostly shows moved code, so compare by responsibility. Start with the Save button and follow the same action in both projects.

## Find the replacement

| Original code | Refactored entry point | What to inspect |
| --- | --- | --- |
| `Fieldbook.swift` → `FieldbookApp`, global colors | [FieldbookApp](../App/FieldbookApp.swift) and [AppColors](../App/Core/AppColors.swift) | Dependency setup and light/dark colors |
| `Model.init` | [NetworkMonitor](../App/Data/Network/NetworkMonitor.swift) | Callback lifetime and cancellation |
| `Model.open`, `Model.save` | [SQLiteVisitRepository](../App/Data/SQLiteVisitRepository.swift) | Shared database connection and insert |
| `Model.tick` | [TodayViewModel.refresh](../App/Features/Today/TodayViewModel.swift) | Screen state after a refresh |
| `TodayView.body` | [TodayView](../App/Features/Today/TodayView.swift) | Header, summary, empty state and rows |
| `VisitForm` | [VisitFormView](../App/Features/LogVisit/VisitFormView.swift) and [VisitFormViewModel](../App/Features/LogVisit/VisitFormViewModel.swift) | Dismissal, validation and draft ownership |
| Photo picker task | [PhotoProcessor](../App/Core/PhotoProcessor.swift) | Orientation, thumbnail size and JPEG encoding |
| `Ledger.swift` → `Visit`, `LedgerError` | [Visit](../App/Domain/Visit.swift) and [LedgerError](../App/Data/LedgerError.swift) | Stored values and error messages |
| `Ledger.read`, `statement`, `done` | [Ledger](../App/Data/Ledger.swift) and [SQLiteStatement](../App/Data/SQLiteStatement.swift) | Query intent, row mapping and pointer lifetime |
| `Ledger.syncOne` | [SyncService](../App/Data/SyncService.swift), [RetryPolicy](../App/Domain/RetryPolicy.swift) and Ledger | Selecting a visit, sending it and persisting the result |

## Example 1 · Why is Save disabled?

The original button encoded the rule directly in its modifier.

```swift
.disabled(shop.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || outcome.isEmpty || loading)
```

The view now reads the rule from the draft.

```swift
.disabled(!model.canSave)
```

The view model checks the same rule when saving. A caller that bypasses the button still cannot write an invalid draft.

```swift
var canSave: Bool {
    !trimmedShop.isEmpty && !outcome.isEmpty && !isLoadingPhoto
}
```

Try changing the validation rule in one place and run `VisitFormViewModelTests` in Xcode’s Test navigator (⌘6). The tests capture values passed to the save closure, including whitespace in notes.

## Example 2 · Where did the refresh logic go?

The original `Model.tick()` opened storage, simulated delivery and read the log in one method. This excerpt shows the coupling.

```swift
let store = try open()
if online {
    // Deterministic stub: first transmission fails, retry acknowledges the same visit ID.
    try store.syncOne { if $0.attempts == 0 { throw LedgerError.unavailable } }
}
let rows = try store.today()
```

The new `TodayViewModel.refresh()` handles the result through a narrow repository interface.

```swift
let rows = try repository.refreshToday(online: online)
if rows != visits { visits = rows }
dismissError()
```

The repository still attempts one delivery before reading. The view model now clears a stale alert after a successful refresh. A failed read preserves the previous rows. See [the recovery tests](../FieldbookTests/TodayViewModelTests.swift).

## Example 3 · How long until the next retry?

The original database update calculated the delay inline.

```swift
let delay = min(300, 5 * pow(2, Double(min(visit.attempts, 6))))
```

The new update asks the policy for the delay.

```swift
let delay = retryPolicy.delay(priorAttempts: visit.attempts)
```

The explicit schedule in [RetryPolicy](../App/Domain/RetryPolicy.swift) makes the five-minute cap visible. The ledger still increments attempts and writes the due time together. In the Test navigator, run `RetryPolicyTests` for the schedule and `SyncServiceTests` for the database interaction.

## What changed for users?

The form fields, local database schema, simulated first failure and retry schedule are preserved. Two recovery details are more explicit. A successful refresh clears an earlier storage error. When the user quickly replaces or removes a photo, the form checks both task cancellation and the current selection before applying the result.

The refactor adds files and a repository boundary. To trace a change, follow a single action through the [data flow](DataFlow.md). For screen layout alone, the entry point is the SwiftUI view and its component previews.

## Compare the Today screen

These screenshots cover the SwiftUI file split on the same iPhone 17 simulator.

| State | Before the split | After the split |
| --- | --- | --- |
| Empty log | [Before](Comparison/empty-before.png) | [After](Comparison/empty-after.png) |
| Two visits | [Before](Comparison/rows-before.png) | [After](Comparison/rows-after.png) |
