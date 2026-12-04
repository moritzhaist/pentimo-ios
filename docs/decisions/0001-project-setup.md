# 1. Project setup

Date: 2026-12-04
Status: accepted

## Context

Pentimo starts as a new iPhone app. The code should be easy to understand, testable
and ready for the App Store later, built by one developer with AI assistance.

## Decision

- Native **Swift 6 / SwiftUI**, Xcode project (no generator such as XcodeGen or Tuist),
  using folder-synchronized groups so the project file stays small and merge-friendly.
- Deployment target **iOS 27**, iPhone only, portrait and landscape.
- **MVVM** with `@Observable` view models; all system access behind service protocols,
  wired up in one composition root (`AppDependencies`).
- **SwiftData** for series and photo metadata, CloudKit-compatible from the start;
  sync is enabled once a paid developer team exists.
- **Swift Testing** for unit tests, XCTest for UI tests.
- **SwiftLint**, run from the command line (`swiftlint --strict`). No Xcode build phase
  yet, so building does not depend on SwiftLint being installed.
- **String Catalogs** with English as source and German as translation.
- Shared signing values (bundle ID prefix, team ID) in `Config/Shared.xcconfig`.
- No CI for now; Xcode Cloud later.

## Consequences

- New files only need to be placed in the right folder; Xcode picks them up.
- View models can be tested without hardware or permissions.
- Switching on iCloud sync later needs the iCloud capability and a change to
  `PersistenceController`, but no data migration.
