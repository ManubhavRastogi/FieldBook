# Fieldbook

Fieldbook is an offline-first iPhone app for logging shop visits. Record an outcome, add a note or photo, and save the visit even when you have no signal. Today’s log shows which visits are still waiting to sync.

**iOS 17+** · **SwiftUI** · **MVVM** · **SQLite** · **XCTest**

## Screenshots

| Log a visit | Pending sync | Synced visits |
| :---: | :---: | :---: |
| <img src="Fieldbook/Documentation/Screenshots/visit-form.png" width="240" alt="Visit form with shop name, outcome, optional note and photo fields"> | <img src="Fieldbook/Documentation/Screenshots/pending.png" width="240" alt="Today’s log showing a visit saved on the phone and waiting for sync"> | <img src="Fieldbook/Documentation/Comparison/rows-after.png" width="240" alt="Today’s log showing two synced visits and a reminder to return Friday"> |

> [!NOTE]
> **Sync is simulated on the device.** The demo rejects the first delivery attempt for each visit and accepts the next. No visit data leaves the phone. “Synced” means the demo acknowledged the visit.

## What you can do

- **Log a visit offline.** Enter the shop name and select an outcome. SQLite saves the visit, optional photo and pending status together.
- **Attach a shop photo.** Fieldbook corrects orientation, limits the longer edge to 960 pixels and stores a JPEG with the visit.
- **Review today’s visits.** Check the visit count and connection status, then browse visits from newest to oldest. The log follows the phone’s local calendar.
- **Resume after a restart.** Pending visits keep their original IDs and retry times. Yesterday’s visits can still sync after they leave today’s log.

## Run locally

Use a Mac with Xcode and an iPhone simulator running iOS 17 or later. The project uses Apple frameworks and SQLite. No third-party dependencies or API keys are required.

Clone the repository and open the Xcode project from Terminal.

```sh
git clone https://github.com/ManubhavRastogi/FieldBook.git
cd FieldBook
open Fieldbook/Fieldbook.xcodeproj
```

1. Select the **Fieldbook** scheme and an iPhone simulator, then press **⌘R**.
2. Tap **Log a visit**, enter a shop name, select an outcome and tap **Save visit**.

### Watch a retry

Keep the app open and online after saving. The row initially shows **Saved on phone · Pending sync**. The first retry becomes eligible after five seconds. The active screen checks every two seconds, so the label changes to **Synced** on a subsequent refresh.

To try the offline path on a test phone, disable Wi-Fi and cellular data, save a visit, then relaunch the app on the same day. The pending row should still be there. Restore connectivity and keep the app open to see the retry.

## Run the tests

Press **⌘U** in Xcode to run all **40 XCTest cases** in [FieldbookTests](Fieldbook/FieldbookTests). Open the Test navigator with **⌘6** to run an individual test. The suite covers form validation, screen state, image processing, connectivity, SQLite persistence and delivery retries.

<details>
<summary>Run the same scheme from Terminal</summary>

From the repository root, replace the destination with an installed iPhone simulator.

```sh
xcodebuild -project Fieldbook/Fieldbook.xcodeproj \
  -scheme Fieldbook \
  -destination 'platform=iOS Simulator,name=iPhone 17' \
  test
```

</details>

## Explore the code

Start with [FieldbookApp](Fieldbook/App/FieldbookApp.swift) to see how the two screens share one repository. Follow [VisitFormViewModel.save()](Fieldbook/App/Features/LogVisit/VisitFormViewModel.swift) to see how a draft becomes a saved visit, then [SyncService.syncOne()](Fieldbook/App/Data/SyncService.swift) to see how the app retries delivery.

| Guide | What it covers |
| --- | --- |
| [Architecture](Fieldbook/Documentation/Architecture.md) | State ownership, dependencies and where to make changes |
| [Data flow](Fieldbook/Documentation/DataFlow.md) | A visit’s path from the form to SQLite, including a retry across midnight |
| [Refactoring guide](Fieldbook/Documentation/RefactoringGuide.md) | Before-and-after code examples and layout comparisons |
| [Engineering review](Fieldbook/Documentation/FinalReview.md) | Test results, design trade-offs and performance with large photo collections |

For a quick UI tour, open [TodayView](Fieldbook/App/Features/Today/TodayView.swift) in the Xcode canvas. The empty and populated previews use sample data and leave the app database untouched.
