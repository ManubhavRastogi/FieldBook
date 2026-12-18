# Fieldbook engineering review

[Project home](../../README.md) · [Code comparison](RefactoringGuide.md) · [Data flow](DataFlow.md)

## Scope and verdict

The comparison baseline is the two-file SQLite app in `Fieldbook/_prototype`. The separate SwiftData project in Downloads is outside this comparison. Both source projects remain untouched.

The refactored copy is suitable for learning and local testing. Its delivery endpoint is deliberately simulated. A “Synced” row has no remote backup.

| Measure | SQLite prototype | Refactored copy |
| --- | --- | --- |
| Swift app source | 267 lines across 2 files | 907 lines across 19 files |
| App source lines over 120 characters | 32 | 0 |
| Largest Swift app file | 170 lines | 144 lines |
| Tests | Standalone database check | 40 XCTest cases in FieldbookTests |
| Main screen and draft | Shared Model and view state | TodayViewModel and VisitFormViewModel |
| Persistence | visits.sqlite | Same database and column layout |
| Dependencies | Apple frameworks and SQLite | Same, with no third-party runtime packages |

Line counts include comments, blank lines and previews. The project grew because SQL, error checks and SwiftUI modifiers now have room to read, and the app has separate state owners. The main cost is navigation. Start with [TodayView](../App/Features/Today/TodayView.swift) or [VisitFormView](../App/Features/LogVisit/VisitFormView.swift) and follow one action.

## Findings in priority order

### 1. Photo-heavy refreshes can block the UI

[Ledger.today](../App/Data/Ledger.swift) loads every photo for the day. [TodayViewModel.refresh](../App/Features/Today/TodayViewModel.swift) then compares the complete result against the existing list on the main actor. The active screen repeats this work about every two seconds. The equality check avoids publishing identical rows, but the database read and memory copies have already happened.

In an optimized Mac test, 100 visits with synthetic 256 KiB attachments returned 25 MiB of photo data per refresh. Reading and comparing unchanged rows took about 67–71 ms across two runs, using the median of 11 reads per run. Ten visits took about 1.6 ms. These are local measurements under development load. They exclude JPEG decoding and do not predict iPhone performance.

**Recommendation** — If large daily logs are expected, profile a representative device first. Consider fetching the list without blobs and loading photos only for visible rows. Keep the day-boundary and retry tests when changing the refresh path.

### 2. Retry and delivery are separate from durable saving

A successful insert preserves the draft contents locally. Delivery and recording the acknowledgement happen in separate calls. If a future remote endpoint accepts a request and the app stops before recording success, that request may be repeated. Reuse the existing visit UUID as an idempotency key if a real endpoint is introduced. A new server, background delivery and schema changes are outside this refactor.

### 3. Keep the current dependency boundaries small

The repository protocol gives Today an interface that tests can replace. The form only needs a save function. A second repository hierarchy, a dependency injection framework or a use case for every button would add more navigation without a demonstrated need. The three adjacent String arguments in the save callback are easy to swap. If another field is added, consider passing a named draft value. Current tests check the values sent by the form.

## Concurrency and lifetime

The network callback crosses onto the main actor. The app captures the view model weakly, the monitor ignores obsolete subscriptions, and teardown cancels observation. The photo task checks cancellation and selection identity before updating the draft. SQLite statements finalize on release. A full Instruments leak analysis remains outside these checks.

The review made the network callback and cancellation closure explicitly sendable and read the picker title on the main actor before building the label. It also disabled legacy user header searching in Debug and Release. Strict concurrency builds in the project's Swift 5 language mode now produce no Swift warnings. Xcode still reports skipped App Intents metadata extraction because the app has no App Intents dependency.

## Verification record

| Check | Result |
| --- | --- |
| Xcode | All 40 tests across eight XCTest files passed through the Fieldbook scheme on an iPhone 17 simulator. |
| [Persistence and retry test](../FieldbookTests/VisitStorageTests.swift) | Passed reopening, photo and note persistence, retry timing, duplicate prevention and day filtering. |
| Cross-version SQLite | Each version saved a pending visit, the other retried it and the writer reopened it. Both directions preserved the ID, Unicode shop name, embedded null in the note, attachment and attempt count. |
| Simulator builds | Debug and Release succeeded with complete concurrency checking enabled. |
| Today layout | Empty and populated screenshots matched outside the status bar before and after the SwiftUI file split. This compares the Step 5 builds. |
| Simulator form | Save was disabled on an empty draft. Editing, cancelling, confirming discard, reopening, choosing an outcome, saving, relaunching and observing “Synced” passed on an iPhone 17 simulator running iOS 26.2. |
| Simulator photo picker | Selecting a simulator library thumbnail displayed the remove action. Removing the photo restored the choose action. |

The two simulator journeys used a temporary XCUITest target with the same app sources. They passed in separate runs after adjusting test timing and how XCTest selected a thumbnail. The temporary target is excluded from the distributed project. Press ⌘U in Xcode to run the 40 tests in FieldbookTests.

## Remaining manual checks

- On a test phone, save offline, kill the app, reopen it and reconnect. Check for one row and eventual acknowledgement. The automated offline tests use simulated connectivity.
- Rapidly replace a large photo, then remove it while loading. Confirm no earlier selection reappears and saving becomes available again.
- Check the form with a large Dynamic Type setting and light and dark appearances. The simulator checks covered the default text size.
