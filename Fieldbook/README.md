# Fieldbook

Fieldbook is an iOS 17+ SwiftUI app for logging shop visits offline. A single SQLite write saves the visit, its optional photo and its pending delivery state.

**“Synced” means the local demo accepted the visit.** The app has no remote server. The demo deliberately fails each visit’s first delivery attempt so you can observe a retry.

## Run the app

1. Open [Fieldbook.xcodeproj](Fieldbook.xcodeproj) in Xcode. Select the Fieldbook scheme and an iPhone simulator running iOS 17 or later.
2. Press **⌘R**, choose **Log a visit**, enter a shop name and choose an outcome. Notes and photos are optional.
3. Tap **Save visit**. Keep the app active and online. The row initially shows **Saved on phone · Pending sync**. The first retry becomes eligible after five seconds. A later refresh should show **Synced**.

The original and refactored apps share a bundle identifier. Use separate simulators to compare them with independent data. A fresh installation starts empty.

## Where to start reading

| Your question | Start here |
| --- | --- |
| What was verified and what remains? | [Final review](Documentation/FinalReview.md) covers the builds, simulator checks, compatibility and performance. |
| Where did the code in the original two files go? | [Refactoring guide](Documentation/RefactoringGuide.md) maps the old methods to their replacements and compares Swift excerpts. |
| Which file should I edit? | [Architecture](Documentation/Architecture.md) explains who owns each piece of state and where the dependencies connect. |
| Why is a saved visit still pending? | [Data flow](Documentation/DataFlow.md) traces a visit through saving, reconnecting, retrying and crossing midnight. |

For a first pass through the Swift code, open [FieldbookApp](App/FieldbookApp.swift), then [TodayView](App/Features/Today/TodayView.swift) and [TodayViewModel](App/Features/Today/TodayViewModel.swift). Follow one call to [refreshToday](App/Data/SQLiteVisitRepository.swift) before diving into SQL.

## Try the offline flow

On a test phone, turn off Wi-Fi and cellular data. Save a visit and relaunch the app on the same local day. Its pending row should still be there. Restore connectivity and keep the app active. The same row should eventually show **Synced**. If the date has changed, see [how the log and delivery queue differ](Documentation/DataFlow.md).

For a quick UI review, open the Xcode canvas in TodayView. The empty and populated previews use sample visits. Saving in a preview does not write to the app database.

## Run the checks

### In Xcode

1. Open [Fieldbook.xcodeproj](Fieldbook.xcodeproj) and select the **Fieldbook** scheme.
2. Select an installed iPhone simulator as the run destination.
3. Press **⌘U** (Product → Test) to run all 40 XCTest cases. Use **⌘6** to open the Test navigator and run an individual suite or test.

The shared scheme runs the **FieldbookTests** unit test target. All tests live in
[FieldbookTests](FieldbookTests). When adding a test file, select only the **FieldbookTests**
target. Each file uses `@testable import Fieldbook` to exercise the app code.

[VisitStorageTests](FieldbookTests/VisitStorageTests.swift) includes the database reopen and retry
check. It runs with the rest of the suite, using a temporary database.

### Optional command-line run

From the project directory, run the same suite with Xcode’s command-line tools.
Replace the simulator name with one installed on your Mac.

```sh
xcodebuild -project Fieldbook.xcodeproj -scheme Fieldbook \
  -destination 'platform=iOS Simulator,name=iPhone 17,OS=latest' test
```

The automated checks do not operate the photo picker, present alerts or change a device’s network settings. Use a simulator or test phone to verify those interactions.
