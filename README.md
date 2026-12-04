# Pentimo

Pentimo is an iPhone camera app for reshooting the same scene over time.
An earlier photo lies semi-transparently over the live camera image, you line up
the shot and take the picture. Photos of the same scene are grouped into *series*,
for example "the same tree in summer and winter", construction progress or
before/after pictures.

The name comes from *pentimento*: an earlier layer of paint that shows through
the finished painting, just as the reference photo shows through the live image.

> Status: project skeleton only. The app builds and launches into a placeholder
> screen; camera, overlay and series features follow step by step.

## Requirements

- Xcode 27.2 or later
- iOS 27 Simulator runtime (Xcode › Settings › Components)
- [SwiftLint](https://github.com/realm/SwiftLint) (`brew install swiftlint`)

No Apple Developer team is needed to build and run in the Simulator.

## Getting started

```bash
git clone https://github.com/moritzhaist/pentimo-ios.git
cd pentimo-ios
open Pentimo.xcodeproj
```

Select the `Pentimo` scheme and an iPhone Simulator, then run (⌘R).

### Command line

```bash
# Build
xcodebuild build -project Pentimo.xcodeproj -scheme Pentimo \
  -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO

# Unit and UI tests (pick any installed iPhone simulator)
xcodebuild test -project Pentimo.xcodeproj -scheme Pentimo \
  -destination 'platform=iOS Simulator,name=iPhone 17'

# Lint (run before every commit)
swiftlint --strict
```

### Running on your own iPhone

Set your team ID in [`Config/Shared.xcconfig`](Config/Shared.xcconfig)
(`DEVELOPMENT_TEAM`). A free Apple ID works for local installs; iCloud sync,
WeatherKit and TestFlight need a paid Apple Developer Program membership.
The bundle identifier prefix is also set there.

## Project structure

```
Pentimo/                 App target
  App/                   Entry point and composition root (dependency setup)
  Features/              One folder per feature (Camera, later Series, Onboarding …)
  Core/
    Models/              SwiftData models (Series, SeriesPhoto)
    Services/            System access behind protocols (camera, photo library, storage)
  Resources/             Assets, string catalogs, privacy manifest
PentimoTests/            Unit tests (Swift Testing), test doubles
PentimoUITests/          UI tests (XCTest)
Config/                  Shared build settings (bundle ID prefix, team ID)
docs/                    Architecture and decision records
```

The architecture is described in [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md),
individual decisions in [docs/decisions/](docs/decisions/).

## Conventions

- Swift 6 with complete concurrency checking; UI types default to `@MainActor`.
- [Swift API Design Guidelines](https://www.swift.org/documentation/api-design-guidelines/),
  DocC comments (`///`) on types and non-trivial members.
- All user-facing text goes through String Catalogs (`Localizable.xcstrings`,
  `InfoPlist.xcstrings`). Source language is English, German is translated.
- Git: feature branches off `main`, pull requests, commit messages like
  `[FEATURE] Add reference overlay`. Releases are tagged (`v0.1.0` …).
- Changes are recorded in [CHANGELOG.md](CHANGELOG.md).
